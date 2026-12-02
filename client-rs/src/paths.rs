//! Lokasi folder data aplikasi per sistem operasi.
use std::path::{Path, PathBuf};
use std::sync::Once;

/// Nama folder data sejak ganti merek (1 Des 2026) dan nama lamanya. Berkas kecil milik pemain (login tersimpan,
/// preferensi, antrean unggahan) dipindahkan sekali dari folder lama supaya pemain tidak perlu masuk ulang.
const DIR: &str = "CloudGamingIndonesia";
const OLD_DIR: &str = "CloudPC";
const CARRY_OVER: [&str; 3] = ["login-rs.dat", "prefs.json", "uploads.json"];

pub fn app_data_dir() -> PathBuf {
    // Untuk tes: jangan menyentuh preferensi aplikasi yang sebenarnya.
    if let Some(p) = std::env::var_os("CGI_APP_DATA") {
        return PathBuf::from(p);
    }
    let base = data_base();
    let dir = base.join(DIR);
    static MOVED: Once = Once::new();
    MOVED.call_once(|| carry_over(&base.join(OLD_DIR), &dir));
    dir
}

fn data_base() -> PathBuf {
    if cfg!(target_os = "macos") {
        return home().join("Library").join("Application Support");
    }
    if cfg!(windows) {
        return std::env::var_os("APPDATA").map(PathBuf::from).unwrap_or_else(home);
    }
    std::env::var_os("XDG_DATA_HOME").map(PathBuf::from).unwrap_or_else(|| home().join(".local").join("share"))
}

/// Salin berkas pemain dari folder data lama, hanya bila folder baru belum ada. Folder lama dibiarkan (aplikasi lama yang
/// belum dicopot masih memakainya); gagal menyalin tidak fatal: pemain cukup masuk lagi.
fn carry_over(old: &Path, new: &Path) {
    if new.exists() || !old.is_dir() {
        return;
    }
    if std::fs::create_dir_all(new).is_err() {
        return;
    }
    for name in CARRY_OVER {
        let _ = std::fs::copy(old.join(name), new.join(name));
    }
}

fn home() -> PathBuf {
    std::env::var_os(if cfg!(windows) { "USERPROFILE" } else { "HOME" }).map(PathBuf::from).unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn old_folder_is_copied_once_and_only_player_files() {
        let t = tempfile::tempdir().unwrap();
        let (old, new) = (t.path().join("CGI"), t.path().join("CloudGamingIndonesia"));
        std::fs::create_dir_all(old.join("updates")).unwrap();
        std::fs::write(old.join("login-rs.dat"), b"rahasia").unwrap();
        std::fs::write(old.join("prefs.json"), b"{}").unwrap();
        std::fs::write(old.join("updates").join("besar.exe"), b"x").unwrap();
        carry_over(&old, &new);
        assert_eq!(std::fs::read(new.join("login-rs.dat")).unwrap(), b"rahasia");
        assert!(new.join("prefs.json").is_file() && !new.join("updates").exists() && !new.join("uploads.json").exists());
        assert!(old.join("login-rs.dat").is_file(), "folder lama tidak disentuh");
        // Folder baru sudah ada: tidak menimpa apa pun lagi.
        std::fs::write(new.join("prefs.json"), b"baru").unwrap();
        carry_over(&old, &new);
        assert_eq!(std::fs::read(new.join("prefs.json")).unwrap(), b"baru");
    }
}
