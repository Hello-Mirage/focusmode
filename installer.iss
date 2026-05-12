; DeepFocus Inno Setup Script
; This script generates a native, professional Windows installer with a wizard GUI,
; uninstaller, auto-startup registry, process killing, and browser extension launching.

[Setup]
AppName=DeepFocus
AppVersion=1.0.0
AppPublisher=Hello-Mirage
AppPublisherURL=https://hello-mirage.github.io/deepfocus/
AppSupportURL=https://hello-mirage.github.io/deepfocus/
AppUpdatesURL=https://hello-mirage.github.io/deepfocus/
DefaultDirName={commonpf}\DeepFocus
DefaultGroupName=DeepFocus
DisableProgramGroupPage=yes
LicenseFile=
OutputDir=D:\Codes\focusmode
OutputBaseFilename=deepfocus_installer
SetupIconFile=D:\Codes\focusmode\deepfocus_flutter\windows\runner\resources\app_icon.ico
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64
CloseApplications=yes
AppMutex=deepfocus_flutter_mutex,deepfocus_daemon_mutex
PrivilegesRequired=admin

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked
Name: "startupdaemon"; Description: "Start DeepFocus Daemon on system startup"; GroupDescription: "Additional settings:"

[Files]
; Flutter Frontend files
Source: "D:\Codes\focusmode\deepfocus_flutter\build\windows\x64\runner\Release\*"; DestDir: "{app}\app"; Flags: ignoreversion recursesubdirs createallsubdirs
; Rust Background Daemon
Source: "D:\Codes\focusmode\deepfocus_daemon\target\release\deepfocus_daemon.exe"; DestDir: "{app}\daemon"; Flags: ignoreversion
; Chrome Extension files
Source: "D:\Codes\focusmode\deepfocus_extension\*"; DestDir: "{app}\extension"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\DeepFocus"; Filename: "{app}\app\deepfocus_flutter.exe"; WorkingDir: "{app}\app"
Name: "{group}\{cm:UninstallProgram,DeepFocus}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\DeepFocus"; Filename: "{app}\app\deepfocus_flutter.exe"; WorkingDir: "{app}\app"; Tasks: desktopicon

[Registry]
; Auto-startup for Rust daemon on Logon
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "DeepFocusDaemon"; ValueData: """{app}\daemon\deepfocus_daemon.exe"""; Flags: uninsdeletevalue; Tasks: startupdaemon

; Google Chrome Extension silent registration
Root: HKCU; Subkey: "Software\Google\Chrome\Extensions\aglikidegpeomlbpbhohkooegmhgicjc"; ValueType: string; ValueName: "path"; ValueData: "{app}\extension"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Google\Chrome\Extensions\aglikidegpeomlbpbhohkooegmhgicjc"; ValueType: string; ValueName: "version"; ValueData: "1.0.0"; Flags: uninsdeletekey

; Microsoft Edge Extension silent registration
Root: HKCU; Subkey: "Software\Microsoft\Edge\Extensions\aglikidegpeomlbpbhohkooegmhgicjc"; ValueType: string; ValueName: "path"; ValueData: "{app}\extension"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Microsoft\Edge\Extensions\aglikidegpeomlbpbhohkooegmhgicjc"; ValueType: string; ValueName: "version"; ValueData: "1.0.0"; Flags: uninsdeletekey

[Run]
; Launch background daemon silently
Filename: "{app}\daemon\deepfocus_daemon.exe"; Description: "Launching DeepFocus background daemon..."; Flags: nowait runhidden
; Launch Flutter app (optional checkbox at the end of setup)
Filename: "{app}\app\deepfocus_flutter.exe"; Description: "Launch DeepFocus App"; Flags: nowait postinstall skipifsilent; WorkingDir: "{app}\app"

[UninstallRun]
; Stop background processes on uninstall
Filename: "taskkill"; Parameters: "/F /IM deepfocus_flutter.exe"; RunOnceId: "StopApp"; Flags: runhidden
Filename: "taskkill"; Parameters: "/F /IM deepfocus_daemon.exe"; RunOnceId: "StopDaemon"; Flags: runhidden

[Code]
// Pascal Script to kill active processes before install begins and show chrome instruction on finish
function InitializeSetup(): Boolean;
var
  ResultCode: Integer;
begin
  Result := True;
  // Silently terminate running processes
  Exec('taskkill', '/F /IM deepfocus_flutter.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('taskkill', '/F /IM deepfocus_daemon.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
begin
  if CurStep = ssPostInstall then
  begin
    // Open Chrome to Chrome Extensions Page on successful install
    Exec('cmd.exe', '/c start chrome chrome://extensions/', '', SW_HIDE, ewNoWait, ResultCode);
    
    // Show a helpful graphical popup detailing how to load the extension
    MsgBox(
      'DeepFocus setup has been successfully completed!' + #13#10 + #13#10 +
      'The companion browser extension has been automatically registered for Google Chrome and Microsoft Edge.' + #13#10 +
      'Chrome has been opened to help you load it.' + #13#10#13#10 +
      'If you see a popup, simply click "Enable Extension" to activate web blocking!' + #13#10#13#10 +
      'Enjoy your distraction-free deep work!', 
      mbInformation, MB_OK
    );
  end;
end;
