; PocketHarness Desktop installer (Inno Setup 6).
; Build from the repository root:
;   iscc /DAppVersion=2.6.0 installer\pocketharness.iss
; The result is build\installer\PocketHarness-Setup-<version>.exe.
; The installer bundles the Flutter Windows build, the Node gateway (bridge\)
; and the Bionic debug script, so the installed folder is self-contained
; (findRepoDir looks for bridge\bridge.mjs next to pocket_harness.exe).

#ifndef AppVersion
  #define AppVersion "2.6.0"
#endif
#define AppName "PocketHarness"
#define AppExe "pocket_harness.exe"

[Setup]
AppId={{8E1B0E53-6B0E-4E33-9D7D-6E4B7C2A5F10}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=PocketHarness
AppPublisherURL=https://github.com/Dar1ingg4/PocketHarness
AppSupportURL=https://github.com/Dar1ingg4/PocketHarness/issues
AppUpdatesURL=https://github.com/Dar1ingg4/PocketHarness/releases
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\build\installer
OutputBaseFilename={#AppName}-Setup-{#AppVersion}
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
LicenseFile=..\LICENSE

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "*.pdb"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\bridge\*"; DestDir: "{app}\bridge"; Excludes: "test,test\*,node_modules,node_modules\*,*.test.mjs"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\scripts\bionic-debug.ps1"; DestDir: "{app}\scripts"; Flags: ignoreversion
Source: "..\scripts\start-bionic-debug.cmd"; DestDir: "{app}\scripts"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}\docs"; Flags: ignoreversion
Source: "..\README.ru.md"; DestDir: "{app}\docs"; Flags: ignoreversion
Source: "..\docs\GUIDE.md"; DestDir: "{app}\docs"; Flags: ignoreversion
Source: "..\docs\GUIDE.ru.md"; DestDir: "{app}\docs"; Flags: ignoreversion
Source: "..\docs\phone-host.md"; DestDir: "{app}\docs"; Flags: ignoreversion
Source: "..\docs\phone-host.ru.md"; DestDir: "{app}\docs"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon
Name: "{autoprograms}\Uninstall {#AppName}"; Filename: "{uninstallexe}"

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[Code]
function NodeOnPath(): Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec('cmd.exe', '/C where node >nul 2>&1', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and (ResultCode = 0);
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ErrorCode: Integer;
begin
  if CurStep = ssPostInstall then
  begin
    if not NodeOnPath() then
    begin
      if MsgBox('Node.js was not found on this PC.' + #13#10#13#10 +
        'PocketHarness Desktop starts the gateway with Node.js (bridge\bridge.mjs). ' +
        'Install Node.js 20 LTS or newer from https://nodejs.org, then start PocketHarness.' + #13#10#13#10 +
        'Open the Node.js download page now?', mbConfirmation, MB_YESNO) = IDYES then
        ShellExec('open', 'https://nodejs.org/', '', '', SW_SHOWNORMAL, ewNoWait, ErrorCode);
    end;
  end;
end;
