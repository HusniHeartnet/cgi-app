//! Telemetri langkah aplikasi (server: `POST /telemetry`, api/telemetry.rs) untuk menemukan bagian yang paling lama
//! antara membuka aplikasi dan stream berjalan. Isinya hanya nama kejadian + angka waktu (milidetik) + pengenal perangkat
//! yang di-hash (device.rs); tanpa IP, tanpa isi file, tanpa nama proses. Dikirim di thread sendiri dan kegagalan diabaikan,
//! jadi tidak pernah menahan atau merusak aplikasi. Disebut di kebijakan privasi (website/susun-halaman.py).
//! Matikan dengan variabel lingkungan `CGI_NO_TELEMETRY=1`.
use std::path::PathBuf;
use std::sync::{Arc, OnceLock};

use reqwest::Method;
use serde_json::{json, Value};

use crate::http::Http;

pub struct Telemetry {
    http: Arc<Http>,
    dir: PathBuf,
    device: OnceLock<String>,
    off: bool,
}

fn platform() -> &'static str {
    if cfg!(target_os = "android") {
        "android"
    } else if cfg!(windows) {
        "windows"
    } else if cfg!(target_os = "macos") {
        "macos"
    } else {
        "lain"
    }
}

impl Telemetry {
    pub fn new(http: Arc<Http>, dir: PathBuf) -> Arc<Telemetry> {
        let off = std::env::var("CGI_NO_TELEMETRY").map(|v| !v.is_empty() && v != "0").unwrap_or(false);
        Arc::new(Telemetry { http, dir, device: OnceLock::new(), off })
    }

    /// Kirim satu kejadian (di latar belakang). `name` harus ada di daftar server (`EVENTS` di api/telemetry.rs).
    pub fn emit(self: &Arc<Self>, name: &'static str, data: Value) {
        if self.off {
            return;
        }
        let me = Arc::clone(self);
        std::thread::spawn(move || {
            let device = me.device.get_or_init(|| crate::device::device_id(&me.dir)).clone();
            let body = json!({
                "device": device, "platform": platform(), "version": crate::updater::BUILD_VERSION,
                "events": [{"name": name, "data": data}],
            });
            let _ = me.http.call(Method::POST, "/telemetry", Some(&body));
        });
    }
}
