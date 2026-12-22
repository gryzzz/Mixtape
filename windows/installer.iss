; Installateur Windows de Mixtape (Inno Setup) — fabriqué par GitHub Actions
#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif

[Setup]
AppId={{8F2C7A31-5B6E-4D0A-9C1E-6D3B2F7A9E41}
AppName=Mixtape
AppVersion={#MyAppVersion}
AppPublisher=Mixtape
AppPublisherURL=https://github.com/gryzzz/mixtape
DefaultDirName={localappdata}\Programs\Mixtape
DefaultGroupName=Mixtape
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=dist
OutputBaseFilename=Mixtape-Windows-Setup
SetupIconFile=Mixtape\mixtape.ico
UninstallDisplayIcon={app}\Mixtape.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "dutch"; MessagesFile: "compiler:Languages\Dutch.isl"

[Files]
Source: "publish\Mixtape.exe"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\Mixtape"; Filename: "{app}\Mixtape.exe"
Name: "{userdesktop}\Mixtape"; Filename: "{app}\Mixtape.exe"; Tasks: desktopicon

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Run]
Filename: "{app}\Mixtape.exe"; Description: "{cm:LaunchProgram,Mixtape}"; Flags: nowait postinstall skipifsilent
; Mise à jour en 1 clic (installation silencieuse) : on relance Mixtape tout de suite
Filename: "{app}\Mixtape.exe"; Flags: nowait; Check: WizardSilent

[UninstallRun]
Filename: "{cmd}"; Parameters: "/c taskkill /im Mixtape.exe /f"; Flags: runhidden; RunOnceId: "KillMixtape"

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueName: "Mixtape"; Flags: uninsdeletevalue dontcreatekey

[UninstallDelete]
Type: files; Name: "{app}\Mixtape.scr"
Type: filesandordirs; Name: "{userappdata}\Mixtape"
