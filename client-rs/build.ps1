# Build aplikasi pemain: client-rs\dist\CloudGamingIndonesia (siap dibungkus installer) dan, bila -Installer,
# CloudGamingIndonesia-Setup.exe lewat Inno Setup 6 (harus terpasang; ISCC.exe).
#   powershell -ExecutionPolicy Bypass -File E:\cloudpc\client-rs\build.ps1
#   ... build.ps1 -Installer                       # + installer
#   ... build.ps1 -Installer -Version 2026.10.30.7 # versi manual (format angka bertitik, maks 4 bagian)
#   ... build.ps1 -SkipBuild                       # hanya susun folder dari exe release yang sudah ada (untuk uji skrip;
#                                                  # versi di exe TIDAK diganti, jadi jangan dipakai untuk rilis)
# Versi ditanam ke exe lewat CGI_RS_VERSION; tanpa -Version dipakai tanggal + menit hari ini (selalu naik dalam sehari).
# Build lokal TANPA versi dianggap "0.0.0" (paling lama) oleh server, jadi ditawari update dari rilis mana pun.
param([string]$Version = '', [switch]$Installer, [string]$ApiHost = 'server.example', [switch]$SkipBuild, [switch]$WithRustStream)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $here
Set-Location $root
if (-not $Version) { $Version = '{0}.{1}' -f (Get-Date -Format 'yyyy.M.d'), [int](Get-Date).TimeOfDay.TotalMinutes }
if ($Version -notmatch '^\d+(\.\d+){1,3}$') { throw "Format versi tidak valid: $Version (contoh 2026.10.30.7)" }
$env:CGI_RS_VERSION = $Version

if ($SkipBuild) {
    Write-Warning "-SkipBuild: memakai exe release yang sudah ada apa adanya (versi di dalam exe tidak diubah)."
} else {
    Write-Host "1/3 Build release $Version..."
    cargo build --release -p cgi-client
    if ($LASTEXITCODE -ne 0) { throw "cargo build gagal" }
}

Write-Host "2/3 Menyusun client-rs\dist\CloudGamingIndonesia..."
$dist = Join-Path $here 'dist\CloudGamingIndonesia'
Remove-Item -Recurse -Force $dist -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $dist | Out-Null
Copy-Item (Join-Path $root 'target\release\cgi-client.exe') (Join-Path $dist 'CloudGamingIndonesia.exe')
Copy-Item (Join-Path $root 'deploy\server.pem') (Join-Path $dist 'server.pem')
$cfg = [ordered]@{ api_url = "https://$ApiHost"; ca_file = 'server.pem'; brand_name = 'Cloud Gaming Indonesia'; moonlight_app = 'Desktop' }
[IO.File]::WriteAllText((Join-Path $dist 'client_config.json'), ($cfg | ConvertTo-Json))
# Client stream = HANYA buatan sendiri versi Rust (keputusan pemilik 1 Des 2026: Moonlight bermerek tidak dibundel lagi).
# Sumbernya terbuka (GPL-3.0, github.com/HusniHeartnet/cgi-stream-rs): terbitkan sumber versi yang sama lewat
# tools\teman\terbitkan-stream-rs.ps1 SEBELUM menerbitkan installer-nya. -WithRustStream masih diterima (tidak berpengaruh).
$streamRs = Join-Path $root 'stream-rs\target\package\stream-rs'
if (-not (Test-Path (Join-Path $streamRs 'cgi-stream-client.exe'))) { throw "stream-rs\target\package\stream-rs tidak ada (jalankan stream-rs\tools\package-client.ps1)" }
Copy-Item $streamRs (Join-Path $dist 'stream-rs') -Recurse
Set-Content (Join-Path $here 'dist\version.txt') $Version -Encoding ascii
"{0:N1} MB (exe)" -f ((Get-Item (Join-Path $dist 'CloudGamingIndonesia.exe')).Length / 1MB)

if ($Installer) {
    Write-Host "3/3 Membuat installer..."
    $iscc = @("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe", "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe") |
        Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $iscc) { throw "Inno Setup 6 belum terpasang (ISCC.exe). Pasang dari jrsoftware.org/isinfo.php atau pakai CI (client-rs\ci\build.yml)." }
    & $iscc /Q "/DAppVersion=$Version" (Join-Path $here 'installer\CloudGamingIndonesia.iss')
    if ($LASTEXITCODE -ne 0) { throw "ISCC gagal ($LASTEXITCODE)" }
    "Installer: {0} ({1:N1} MB)" -f (Join-Path $here 'dist\CloudGamingIndonesia-Setup.exe'), ((Get-Item (Join-Path $here 'dist\CloudGamingIndonesia-Setup.exe')).Length / 1MB)
} else {
    Write-Host "3/3 Dilewati (tambahkan -Installer untuk membuat CloudGamingIndonesia-Setup.exe)."
}
Write-Host "Versi $Version selesai." -ForegroundColor Green
