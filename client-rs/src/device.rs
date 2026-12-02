//! Pengenal perangkat untuk "coba gratis sekali per perangkat" (server: api/signup.rs, `POST /me/trial`).
//!
//! Yang dikirim ke server BUKAN pengenal aslinya, melainkan SHA-256-nya (dan server meng-hash sekali lagi sebelum
//! menyimpan), jadi tidak bisa dipakai mengenali perangkat di luar layanan ini. Sumbernya:
//! - Windows: `MachineGuid` (dibuat Windows saat dipasang; tetap sama walau aplikasi dipasang ulang);
//! - macOS: `IOPlatformUUID` (pengenal perangkat keras);
//! - lainnya (Android, atau bila dua di atas tidak terbaca): berkas acak `device.id` di folder data aplikasi. Ini hilang
//!   bila data aplikasi dihapus, jadi di Android pencegahannya lebih lemah (ANDROID_ID lewat Kotlin belum dibuat).
//! Dipakai hanya saat pemain mengaktifkan coba gratis; disebut di kebijakan privasi.
use std::path::Path;
use std::time::{SystemTime, UNIX_EPOCH};

use sha2::{Digest, Sha256};

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

#[cfg(windows)]
fn hardware_id() -> Option<String> {
    let mut cmd = std::process::Command::new("reg");
    cmd.args(["query", r"HKLM\SOFTWARE\Microsoft\Cryptography", "/v", "MachineGuid"]);
    crate::no_window(&mut cmd);
    let out = cmd.output().ok().filter(|o| o.status.success())?;
    parse_reg(&String::from_utf8_lossy(&out.stdout))
}

#[cfg(target_os = "macos")]
fn hardware_id() -> Option<String> {
    let out = std::process::Command::new("ioreg").args(["-rd1", "-c", "IOPlatformExpertDevice"]).output().ok().filter(|o| o.status.success())?;
    parse_ioreg(&String::from_utf8_lossy(&out.stdout))
}

#[cfg(not(any(windows, target_os = "macos")))]
fn hardware_id() -> Option<String> {
    None
}

/// Baris `    MachineGuid    REG_SZ    xxxxxxxx-....` dari `reg query`.
#[cfg_attr(not(windows), allow(dead_code))]
fn parse_reg(text: &str) -> Option<String> {
    let line = text.lines().find(|l| l.contains("MachineGuid"))?;
    let id = line.split_whitespace().last()?.trim();
    (id.len() >= 16 && id != "MachineGuid" && id != "REG_SZ").then(|| id.to_lowercase())
}

/// Baris `"IOPlatformUUID" = "XXXXXXXX-...."` dari `ioreg`.
#[cfg_attr(not(target_os = "macos"), allow(dead_code))]
fn parse_ioreg(text: &str) -> Option<String> {
    let line = text.lines().find(|l| l.contains("IOPlatformUUID"))?;
    let id = line.split('"').nth(3)?.trim();
    (id.len() >= 16).then(|| id.to_lowercase())
}

/// Pengenal cadangan: dibuat sekali, disimpan di folder data aplikasi.
fn stored_id(data_dir: &Path) -> String {
    let path = data_dir.join("device.id");
    if let Ok(s) = std::fs::read_to_string(&path) {
        let s = s.trim().to_string();
        if s.len() >= 32 && s.bytes().all(|b| b.is_ascii_hexdigit()) {
            return s;
        }
    }
    // Tidak perlu acak kriptografis: cukup berbeda antar perangkat dan sulit ditebak orang lain.
    let nanos = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_nanos()).unwrap_or(0);
    let marker = &nanos as *const u128 as usize;
    let id = hex(&Sha256::digest(format!("{nanos}:{}:{marker}:{:?}", std::process::id(), std::thread::current().id()).as_bytes()));
    if let Some(dir) = path.parent() {
        let _ = std::fs::create_dir_all(dir);
    }
    let _ = std::fs::write(&path, &id);
    id
}

/// Pengenal perangkat yang dikirim ke server (64 karakter heksadesimal).
pub fn device_id(data_dir: &Path) -> String {
    let raw = match hardware_id() {
        Some(id) => format!("hw:{id}"),
        None => format!("app:{}", stored_id(data_dir)),
    };
    hex(&Sha256::digest(format!("cgi-device:{raw}").as_bytes()))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_machine_guid_from_reg_output() {
        let out = "\r\nHKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Cryptography\r\n    MachineGuid    REG_SZ    1A2B3C4D-0000-1111-2222-333344445555\r\n\r\n";
        assert_eq!(parse_reg(out).as_deref(), Some("1a2b3c4d-0000-1111-2222-333344445555"));
        assert_eq!(parse_reg("ERROR: The system was unable to find the specified registry key or value."), None);
    }

    #[test]
    fn reads_platform_uuid_from_ioreg_output() {
        let out = "    | {\n      \"IOPlatformSerialNumber\" = \"C02XXXXXXX\"\n      \"IOPlatformUUID\" = \"ABCDEF01-2345-6789-ABCD-EF0123456789\"\n    }";
        assert_eq!(parse_ioreg(out).as_deref(), Some("abcdef01-2345-6789-abcd-ef0123456789"));
        assert_eq!(parse_ioreg("tidak ada"), None);
    }

    #[test]
    fn device_id_is_a_stable_hash() {
        let dir = std::env::temp_dir().join(format!("cgi-device-test-{}", std::process::id()));
        let (a, b) = (device_id(&dir), device_id(&dir));
        let _ = std::fs::remove_dir_all(&dir);
        assert_eq!(a, b);
        assert_eq!(a.len(), 64);
        assert!(a.bytes().all(|c| c.is_ascii_hexdigit()));
    }
}
