use anyhow::Result;
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use std::path::PathBuf;

use crate::{firewall, hosts};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BlockedSite {
    pub domain: String,
    pub added_at: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub enum SessionStatus {
    Idle,
    Active,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Session {
    pub status: SessionStatus,
    pub start_time: Option<DateTime<Utc>>,
    pub end_time: Option<DateTime<Utc>>,
    pub duration_secs: Option<u64>,
}

impl Default for Session {
    fn default() -> Self {
        Session {
            status: SessionStatus::Idle,
            start_time: None,
            end_time: None,
            duration_secs: None,
        }
    }
}

#[derive(Debug, Serialize, Deserialize)]
pub struct AppState {
    pub blocked_sites: Vec<BlockedSite>,
    pub session: Session,

    #[serde(skip)]
    pub data_path: PathBuf,
}

impl AppState {
    pub async fn load() -> Result<Self> {
        let data_dir = get_data_dir()?;
        std::fs::create_dir_all(&data_dir)?;
        let data_path = data_dir.join("state.json");

        let mut state = if data_path.exists() {
            let content = std::fs::read_to_string(&data_path)?;
            serde_json::from_str::<AppState>(&content).unwrap_or_else(|_| AppState {
                blocked_sites: vec![],
                session: Session::default(),
                data_path: data_path.clone(),
            })
        } else {
            AppState {
                blocked_sites: vec![],
                session: Session::default(),
                data_path: data_path.clone(),
            }
        };

        state.data_path = data_path;
        Ok(state)
    }

    pub fn save(&self) -> Result<()> {
        let json = serde_json::to_string_pretty(self)?;
        std::fs::write(&self.data_path, json)?;
        Ok(())
    }

    /// Called on startup — if a session was active and its end_time has passed, clean up.
    pub fn restore_session_state(&mut self) {
        if self.session.status == SessionStatus::Active {
            if let Some(end_time) = self.session.end_time {
                if Utc::now() >= end_time {
                    // Session expired while app was not running — deactivate silently
                    tracing::info!("Session expired during downtime, reverting...");
                    let _ = self.deactivate_blocking();
                    self.session.status = SessionStatus::Idle;
                    let _ = self.save();
                } else {
                    // Session still valid — ensure hosts/firewall are applied
                    tracing::info!("Resuming active session from saved state");
                    let _ = self.activate_blocking();
                }
            }
        }
    }

    pub async fn tick_session(&mut self) -> Result<()> {
        if self.session.status == SessionStatus::Active {
            if let Some(end_time) = self.session.end_time {
                if Utc::now() >= end_time {
                    tracing::info!("Focus session ended — reverting blocks");
                    self.deactivate_blocking()?;
                    self.session.status = SessionStatus::Idle;
                    self.save()?;
                }
            }
        }
        Ok(())
    }

    pub fn activate_blocking(&mut self) -> Result<()> {
        for site in &self.blocked_sites {
            hosts::add_domain(&site.domain)?;
            let _ = firewall::block_domain(&site.domain);
        }
        Ok(())
    }

    pub fn deactivate_blocking(&mut self) -> Result<()> {
        for site in &self.blocked_sites {
            let _ = hosts::remove_domain(&site.domain);
            let _ = firewall::unblock_domain(&site.domain);
        }
        Ok(())
    }

    pub fn emergency_revert(&mut self) -> Result<()> {
        // Nuclear option — remove everything
        hosts::remove_all_deepfocus_entries()?;
        firewall::remove_all_deepfocus_rules()?;
        self.session.status = SessionStatus::Idle;
        self.save()?;
        tracing::info!("Emergency revert complete — all DeepFocus changes removed");
        Ok(())
    }
}

pub fn get_data_dir() -> Result<PathBuf> {
    let app_data = dirs::data_local_dir()
        .or_else(|| Some(PathBuf::from(r"C:\Users\Public")))
        .unwrap();
    Ok(app_data.join("DeepFocus"))
}
