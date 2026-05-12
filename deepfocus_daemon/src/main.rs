mod hosts;
mod firewall;
mod store;
mod session;
mod routes;

use axum::{
    routing::{get, post, delete},
    Router,
};
use std::sync::Arc;
use tokio::sync::Mutex;
use tower_http::cors::{Any, CorsLayer};
use tracing::info;
use tracing_subscriber;

pub use store::AppState;

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    tracing_subscriber::fmt::init();

    let state = Arc::new(Mutex::new(AppState::load().await?));

    // If a session was active before shutdown, check if it should still be active
    {
        let mut s = state.lock().await;
        s.restore_session_state();
    }

    let cors = CorsLayer::new()
        .allow_origin(Any)
        .allow_methods(Any)
        .allow_headers(Any);

    let app = Router::new()
        .route("/status",          get(routes::get_status))
        .route("/sites",           get(routes::get_sites))
        .route("/sites",           post(routes::add_site))
        .route("/sites/:domain",   delete(routes::remove_site))
        .route("/session/start",   post(routes::start_session))
        .route("/session/stop",    post(routes::stop_session))
        .route("/revert",          post(routes::emergency_revert))
        .layer(cors)
        .with_state(state.clone());

    // Background ticker for session expiry
    let state_bg = state.clone();
    tokio::spawn(async move {
        let mut interval = tokio::time::interval(tokio::time::Duration::from_secs(5));
        loop {
            interval.tick().await;
            let mut s = state_bg.lock().await;
            if let Err(e) = s.tick_session().await {
                tracing::error!("Session tick error: {e}");
            }
        }
    });

    info!("DeepFocus daemon listening on http://127.0.0.1:27463");
    let listener = tokio::net::TcpListener::bind("127.0.0.1:27463").await?;
    axum::serve(listener, app).await?;
    Ok(())
}
