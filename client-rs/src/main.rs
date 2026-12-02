//! Program desktop aplikasi pemain CGI. Semua logika ada di pustaka (`lib.rs`), yang juga dimuat aplikasi Android.
#![cfg_attr(all(not(debug_assertions), target_os = "windows"), windows_subsystem = "windows")]

fn main() {
    #[cfg(not(any(target_os = "android", target_os = "ios")))]
    cgi_client_lib::desktop_main();
}
