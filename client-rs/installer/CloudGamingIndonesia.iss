; Installer Windows aplikasi pemain Cloud Gaming Indonesia (Inno Setup 6): CloudGamingIndonesia-Setup.exe.
; Membungkus folder client-rs\dist\CloudGamingIndonesia hasil client-rs\build.ps1 (CloudGamingIndonesia.exe +
; client_config.json + server.pem + penampil layar di folder stream-rs). UI sudah tertanam di dalam exe.
;   "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" /DAppVersion=2026.12.1.7 client-rs\installer\CloudGamingIndonesia.iss
; Dipasang per-user (tanpa hak Administrator) di %LOCALAPPDATA%\Programs\CloudGamingIndonesia. Data pemain (login, antrean
; unggahan, log, pembaruan) ada di %APPDATA%\CloudGamingIndonesia dan TIDAK dihapus saat uninstall.
; Prasyarat: runtime WebView2 (sudah ada di Windows 11 dan Windows 10 yang diperbarui).
;
; GANTI MEREK 1 Des 2026: AppId, nama program, dan folder ini BARU. Aplikasi bernama lama ("CloudPC (Rust)" dan aplikasi
; Python "CloudPC") dicopot otomatis oleh installer ini (lihat [Code]), jadi pembaruan dari dalam aplikasi lama tetap
; berujung di aplikasi baru dan pemain tidak perlu mencopot apa pun sendiri. Login tersimpan dibawa aplikasi baru dari
; folder data lama saat pertama dibuka (client-rs\src\paths.rs).

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#define AppName "Cloud Gaming Indonesia"
#define ExeName "CloudGamingIndonesia.exe"
; Bisa ditimpa dari baris perintah (uji): /DSourceDir=... /DOutDir=... /DOutName=...
#ifndef SourceDir
  #define SourceDir "..\dist\CloudGamingIndonesia"
#endif
#ifndef OutDir
  #define OutDir "..\dist"
#endif
#ifndef OutName
  #define OutName "CloudGamingIndonesia-Setup"
#endif

[Setup]
; AppId tetap selamanya: dipakai Windows untuk mengenali pembaruan dan uninstall aplikasi yang sama.
AppId={{C6A1E0B2-3F4D-4E7A-9B58-1D2C7F6A90E3}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppName}
DefaultDirName={localappdata}\Programs\CloudGamingIndonesia
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir={#OutDir}
OutputBaseFilename={#OutName}
SetupIconFile=..\icons\icon.ico
UninstallDisplayIcon={app}\{#ExeName}
UninstallDisplayName={#AppName}
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Tutup aplikasi dan penampil layar yang sedang berjalan sebelum file diganti (pembaruan).
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
english.DesktopIcon=Buat ikon {#AppName} di Desktop
english.LaunchNow=Buka {#AppName} sekarang

[Tasks]
Name: "desktopicon"; Description: "{cm:DesktopIcon}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#ExeName}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#ExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#ExeName}"; Description: "{cm:LaunchNow}"; Flags: nowait postinstall skipifsilent
; Pembaruan dari dalam aplikasi (/VERYSILENT /RELAUNCH, tanpa jendela installer): buka lagi aplikasi setelah selesai. Uji
; otomatis memakai /VERYSILENT tanpa /RELAUNCH, jadi aplikasi tidak dibuka di sana.
Filename: "{app}\{#ExeName}"; Flags: nowait; Check: WizardSilent and (HasParam('/RELAUNCH') or not HasParam('/VERYSILENT'))

[Code]
const
  UninstallRoot = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\';
  // AppId aplikasi bernama lama (sebelum ganti merek): versi Rust dan versi Python.
  OldRustApp = '{9F3A6D1E-4B72-4E8A-8C15-6A2D7E90B3C4}_is1';
  OldPythonApp = '{5B1E8C2A-7D4F-4C61-9E3A-2F6D8B0C4A17}_is1';

function HasParam(Name: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if CompareText(ParamStr(I), Name) = 0 then
      Result := True;
end;

// Copot satu aplikasi lama bila terpasang (per-user, jadi tanpa hak Administrator). Gagal mencopot tidak menggagalkan
// pemasangan: aplikasi lama tinggal saja dan bisa dicopot pemain dari Settings > Apps.
procedure RemoveOldApp(Key: String);
var
  Uninstaller: String;
  Code: Integer;
begin
  if not RegQueryStringValue(HKCU, UninstallRoot + Key, 'UninstallString', Uninstaller) then
    Exit;
  Uninstaller := RemoveQuotes(Uninstaller);
  if FileExists(Uninstaller) then
    Exec(Uninstaller, '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART', '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

procedure StopOldProcess(Name: String);
var
  Code: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM ' + Name, '', SW_HIDE, ewWaitUntilTerminated, Code);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep <> ssInstall then
    Exit;
  // Program bernama lama yang masih berjalan menahan berkasnya sendiri, jadi dihentikan dulu.
  StopOldProcess('CloudPCRust.exe');
  StopOldProcess('CloudPC.exe');
  StopOldProcess('cloudpc-stream-client.exe');
  StopOldProcess('CloudPCStream.exe');
  RemoveOldApp(OldRustApp);
  RemoveOldApp(OldPythonApp);
end;
