#!/bin/bash
# Membuat "Cloud Gaming Indonesia.app" dan CloudGamingIndonesia.dmg (universal: Apple Silicon + Intel) dari aplikasi Rust. HARUS di Mac (atau runner macOS di CI).
# BELUM pernah dijalankan di Mac sungguhan (ditulis di Windows). Jalankan dari akar repo:
#   CGI_RS_VERSION=2026.11.2.1 bash client-rs/build-mac.sh
# Prasyarat: Rust (rustup) + Xcode command line tools. Penampil layar diambil dari hasil CI stream-rs-mac (STREAM_RS_DIR).
# Tanda tangan ad-hoc: penerima sekali "Open Anyway" di System Settings > Privacy & Security (belum ada notarisasi Apple).
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${CGI_RS_VERSION:-0.0.0}"
export CGI_RS_VERSION="$VERSION"
API_HOST="${API_HOST:-server.example}"
OUT=client-rs/dist/mac
APP="$OUT/Cloud Gaming Indonesia.app"

echo "1/4 Build release $VERSION (universal: Apple Silicon + Intel)..."
rustup target add aarch64-apple-darwin x86_64-apple-darwin
cargo build --release -p cgi-client --target aarch64-apple-darwin
cargo build --release -p cgi-client --target x86_64-apple-darwin

echo "2/4 Menyusun bundel..."
rm -rf "$OUT"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create -output "$APP/Contents/MacOS/CloudGamingIndonesia" \
    target/aarch64-apple-darwin/release/cgi-client target/x86_64-apple-darwin/release/cgi-client
cp assets/cgi.icns "$APP/Contents/Resources/ikon.icns"
cp deploy/server.pem "$APP/Contents/Resources/server.pem"
printf '{\n  "api_url": "https://%s",\n  "ca_file": "server.pem",\n  "brand_name": "Cloud Gaming Indonesia",\n  "moonlight_app": "Desktop"\n}\n' \
    "$API_HOST" > "$APP/Contents/Resources/client_config.json"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>CloudGamingIndonesia</string>
  <key>CFBundleIdentifier</key><string>id.cloudgamingindonesia.app</string>
  <key>CFBundleName</key><string>CGI</string>
  <key>CFBundleDisplayName</key><string>Cloud Gaming Indonesia</string>
  <key>CFBundleIconFile</key><string>ikon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

# Client stream = HANYA buatan sendiri versi Rust (keputusan pemilik 1 Des 2026): Moonlight bermerek tidak diunduh/dibundel lagi.
if [ -z "${STREAM_RS_DIR:-}" ] || [ ! -x "$STREAM_RS_DIR/cgi-stream-client" ]; then
  echo "STREAM_RS_DIR wajib diisi: folder hasil CI stream-rs-mac (isi stream-rs-mac.zip)" >&2; exit 1
fi
# Folder hasil CI stream-rs-mac (isi stream-rs-mac.zip). Dylib di sampingnya dicari lewat @executable_path.
# Dibungkus sebagai aplikasi Mac sendiri ("CGI Stream", bundle id id.cloudgamingindonesia.stream): program lepas tanpa bundel TIDAK
# muncul di daftar "Select program" Window Capture TikTok LIVE (temuan tester 20 Nov 2026), yang hanya menampilkan aplikasi.
if [ -n "${STREAM_RS_DIR:-}" ] && [ -x "$STREAM_RS_DIR/cgi-stream-client" ]; then
  RSAPP="$APP/Contents/Resources/stream-rs/CGI Stream.app"
  mkdir -p "$RSAPP/Contents/MacOS" "$RSAPP/Contents/Resources"
  for f in "$STREAM_RS_DIR"/*; do
    # Mach-O (program + dylib) di MacOS/ (dicari lewat @executable_path); berkas lain (lisensi) di Resources/.
    if file -b "$f" | grep -q Mach-O; then cp "$f" "$RSAPP/Contents/MacOS/"; else cp -R "$f" "$RSAPP/Contents/Resources/"; fi
  done
  cp assets/cgi.icns "$RSAPP/Contents/Resources/ikon.icns"
  cat > "$RSAPP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>id.cloudgamingindonesia.stream</string>
  <key>CFBundleName</key><string>CGI Stream</string>
  <key>CFBundleDisplayName</key><string>CGI Stream</string>
  <key>CFBundleExecutable</key><string>cgi-stream-client</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleIconFile</key><string>ikon</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSLocalNetworkUsageDescription</key><string>CGI Stream menyambung ke PC cloud kamu.</string>
</dict></plist>
PLIST
  codesign --force --sign - "$RSAPP"
  echo "Client stream Rust dibundel sebagai aplikasi dari $STREAM_RS_DIR"
fi

echo "3/4 Tanda tangan ad-hoc..."
codesign --force --deep --sign - "$APP"

echo "4/4 Membuat DMG..."
stage=$(mktemp -d)
cp -R "$APP" "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -volname "Cloud Gaming Indonesia" -srcfolder "$stage" -ov -format UDZO "$OUT/CloudGamingIndonesia.dmg"
rm -rf "$stage"
echo "$VERSION" > "$OUT/version.txt"
echo "Selesai: $OUT/CloudGamingIndonesia.dmg"
