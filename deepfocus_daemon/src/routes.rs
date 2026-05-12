use axum::{
    extract::{Path, State},
    http::StatusCode,
    response::Json,
};
use chrono::Utc;
use serde::{Deserialize, Serialize};
use std::sync::Arc;
use tokio::sync::Mutex;

use crate::store::{AppState, BlockedSite, SessionStatus};

pub type SharedState = Arc<Mutex<AppState>>;

// ─── Response types ──────────────────────────────────────────────────────────

#[derive(Serialize)]
pub struct StatusResponse {
    pub session_active: bool,
    pub session_end_time: Option<String>,
    pub seconds_remaining: Option<i64>,
    pub blocked_sites: Vec<String>,
    pub is_elevated: bool,
}

#[derive(Serialize)]
pub struct ApiResponse {
    pub success: bool,
    pub message: String,
}

#[derive(Deserialize)]
pub struct AddSiteBody {
    pub domain: String,
}

#[derive(Deserialize)]
pub struct StartSessionBody {
    pub duration_secs: u64,
}

// ─── Handlers ────────────────────────────────────────────────────────────────

pub async fn get_status(State(state): State<SharedState>) -> Json<StatusResponse> {
    let s = state.lock().await;
    let session_active = s.session.status == SessionStatus::Active;
    let seconds_remaining = s
        .session
        .end_time
        .map(|et| (et - Utc::now()).num_seconds().max(0));

    let is_elevated = std::fs::OpenOptions::new()
        .write(true)
        .open(r"C:\Windows\System32\drivers\etc\hosts")
        .is_ok();

    Json(StatusResponse {
        session_active,
        session_end_time: s.session.end_time.map(|t| t.to_rfc3339()),
        seconds_remaining,
        blocked_sites: s.blocked_sites.iter().map(|b| b.domain.clone()).collect(),
        is_elevated,
    })
}

pub async fn get_sites(State(state): State<SharedState>) -> Json<Vec<BlockedSite>> {
    let s = state.lock().await;
    Json(s.blocked_sites.clone())
}

pub async fn add_site(
    State(state): State<SharedState>,
    Json(body): Json<AddSiteBody>,
) -> (StatusCode, Json<ApiResponse>) {
    let domain = normalize_domain(&body.domain);

    let mut s = state.lock().await;

    // Check duplicate
    if s.blocked_sites.iter().any(|b| b.domain == domain) {
        return (
            StatusCode::CONFLICT,
            Json(ApiResponse {
                success: false,
                message: format!("{domain} is already in the blocked list"),
            }),
        );
    }

    // Add to list
    s.blocked_sites.push(BlockedSite {
        domain: domain.clone(),
        added_at: Utc::now(),
    });

    // If session is active, apply blocking immediately
    if s.session.status == SessionStatus::Active {
        if let Err(e) = crate::hosts::add_domain(&domain) {
            return (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(ApiResponse {
                    success: false,
                    message: format!("Failed to update hosts file: {e}"),
                }),
            );
        }
        let _ = crate::firewall::block_domain(&domain);
    }

    let _ = s.save();

    (
        StatusCode::OK,
        Json(ApiResponse {
            success: true,
            message: format!("{domain} added to blocked list"),
        }),
    )
}

pub async fn remove_site(
    State(state): State<SharedState>,
    Path(domain): Path<String>,
) -> (StatusCode, Json<ApiResponse>) {
    let domain = normalize_domain(&domain);
    let mut s = state.lock().await;

    let before = s.blocked_sites.len();
    s.blocked_sites.retain(|b| b.domain != domain);

    if s.blocked_sites.len() == before {
        return (
            StatusCode::NOT_FOUND,
            Json(ApiResponse {
                success: false,
                message: format!("{domain} not found in blocked list"),
            }),
        );
    }

    // Remove from hosts + firewall regardless of session state
    let _ = crate::hosts::remove_domain(&domain);
    let _ = crate::firewall::unblock_domain(&domain);
    let _ = s.save();

    (
        StatusCode::OK,
        Json(ApiResponse {
            success: true,
            message: format!("{domain} removed from blocked list"),
        }),
    )
}

pub async fn start_session(
    State(state): State<SharedState>,
    Json(body): Json<StartSessionBody>,
) -> (StatusCode, Json<ApiResponse>) {
    let mut s = state.lock().await;

    if s.session.status == SessionStatus::Active {
        return (
            StatusCode::CONFLICT,
            Json(ApiResponse {
                success: false,
                message: "A focus session is already active".into(),
            }),
        );
    }

    let now = Utc::now();
    let end = now + chrono::Duration::seconds(body.duration_secs as i64);

    s.session = crate::store::Session {
        status: SessionStatus::Active,
        start_time: Some(now),
        end_time: Some(end),
        duration_secs: Some(body.duration_secs),
    };

    if let Err(e) = s.activate_blocking() {
        s.session.status = SessionStatus::Idle;
        return (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(ApiResponse {
                success: false,
                message: format!("Failed to activate blocking: {e}"),
            }),
        );
    }

    let _ = s.save();

    (
        StatusCode::OK,
        Json(ApiResponse {
            success: true,
            message: format!(
                "Focus session started for {} minutes",
                body.duration_secs / 60
            ),
        }),
    )
}

pub async fn stop_session(State(state): State<SharedState>) -> (StatusCode, Json<ApiResponse>) {
    let mut s = state.lock().await;

    if s.session.status != SessionStatus::Active {
        return (
            StatusCode::CONFLICT,
            Json(ApiResponse {
                success: false,
                message: "No active session".into(),
            }),
        );
    }

    if let Err(e) = s.deactivate_blocking() {
        return (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(ApiResponse {
                success: false,
                message: format!("Failed to deactivate blocking: {e}"),
            }),
        );
    }

    s.session.status = SessionStatus::Idle;
    let _ = s.save();

    (
        StatusCode::OK,
        Json(ApiResponse {
            success: true,
            message: "Focus session stopped".into(),
        }),
    )
}

pub async fn emergency_revert(
    State(state): State<SharedState>,
) -> (StatusCode, Json<ApiResponse>) {
    let mut s = state.lock().await;

    match s.emergency_revert() {
        Ok(_) => (
            StatusCode::OK,
            Json(ApiResponse {
                success: true,
                message: "Emergency revert complete — all DeepFocus changes removed".into(),
            }),
        ),
        Err(e) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(ApiResponse {
                success: false,
                message: format!("Revert failed: {e}"),
            }),
        ),
    }
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

fn normalize_domain(input: &str) -> String {
    input
        .trim()
        .trim_start_matches("https://")
        .trim_start_matches("http://")
        .trim_start_matches("www.")
        .trim_end_matches('/')
        .to_lowercase()
}
