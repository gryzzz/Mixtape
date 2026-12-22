; Installateur Windows de Mixtape (Inno Setup) — fabriqué par GitHub Actions
; Le plus court possible : on l'ouvre, il installe, on clique sur « Terminer ». Aucune question.
; (fichier en UTF-8 avec BOM : Inno Setup en a besoin pour les accents)
#ifndef MyAppVersion
  #define MyAppVersion "0.0.0"
#endif
#define AppKey "8F2C7A31-5B6E-4D0A-9C1E-6D3B2F7A9E41"

[Setup]
AppId={{{#AppKey}}
AppName=Mixtape
AppVersion={#MyAppVersion}
AppVerName=Mixtape {#MyAppVersion}
AppPublisher=Mixtape (gryzzz)
AppPublisherURL=https://github.com/gryzzz/mixtape
AppSupportURL=https://github.com/gryzzz/mixtape/issues
AppUpdatesURL=https://github.com/gryzzz/mixtape/releases
AppCopyright=© 2026 gryzzz et contributeurs, licence MIT
; Toujours le même dossier, jamais le Bureau. Une ancienne installation ailleurs est rangée (voir [Code]).
DefaultDirName={localappdata}\Programs\Mixtape
UsePreviousAppDir=no
DisableWelcomePage=yes
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
ShowLanguageDialog=no
PrivilegesRequired=lowest
MinVersion=10.0.19041
OutputDir=dist
OutputBaseFilename=Mixtape-Windows-Setup
SetupIconFile=Mixtape\mixtape.ico
WizardStyle=modern
WizardImageFile=installer\wizard-164.bmp,installer\wizard-328.bmp
WizardSmallImageFile=installer\small-55.bmp,installer\small-138.bmp
UninstallDisplayName=Mixtape
UninstallDisplayIcon={app}\Mixtape.exe
VersionInfoVersion={#MyAppVersion}
VersionInfoCompany=Mixtape (gryzzz)
VersionInfoProductName=Mixtape
VersionInfoDescription=Installation de Mixtape
VersionInfoCopyright=© 2026 gryzzz et contributeurs, licence MIT
Compression=lzma2
SolidCompression=yes
; Mixtape est fermée par [Code] ; ceci reste en secours. Pas de relance par Windows : [Run] s'en charge.
CloseApplications=yes
RestartApplications=no

; La langue de Windows est choisie toute seule ; l'anglais sert pour toutes les autres
[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "french"; MessagesFile: "compiler:Languages\French.isl"
Name: "dutch"; MessagesFile: "compiler:Languages\Dutch.isl"

[Messages]
english.FinishedHeadingLabel=Mixtape is ready
english.FinishedLabel=Play some music: your desktop comes alive.%n%nMixtape lives next to the Windows clock. Right-click its icon for settings, full screen, or to quit.
english.ConfirmUninstall=Uninstall %1?%n%nThe app, the screen saver and your settings will be removed. Your own videos (Videos\Mixtape) stay where they are.
french.FinishedHeadingLabel=Mixtape est prête
french.FinishedLabel=Lance ta musique : ton bureau s'anime.%n%nMixtape se trouve près de l'horloge de Windows. Clic droit sur son icône pour les réglages, le plein écran ou quitter.
french.ConfirmUninstall=Désinstaller %1 ?%n%nL'app, l'économiseur d'écran et tes réglages seront supprimés. Tes vidéos (Vidéos\Mixtape) restent à leur place.
dutch.FinishedHeadingLabel=Mixtape is klaar
dutch.FinishedLabel=Zet muziek op: je bureaublad komt tot leven.%n%nMixtape staat naast de klok van Windows. Klik met rechts op het icoon voor de instellingen, volledig scherm of om af te sluiten.
dutch.ConfirmUninstall=%1 verwijderen?%n%nDe app, de schermbeveiliging en je instellingen worden verwijderd. Je eigen video's (Video's\Mixtape) blijven staan.

[Files]
Source: "publish\Mixtape.exe"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\Mixtape"; Filename: "{app}\Mixtape.exe"
Name: "{userdesktop}\Mixtape"; Filename: "{app}\Mixtape.exe"; Check: WantsDesktopIcon

[Run]
Filename: "{app}\Mixtape.exe"; Description: "{cm:LaunchProgram,Mixtape}"; Flags: nowait postinstall skipifsilent
; Mise à jour en 1 clic (installation silencieuse) : on relance Mixtape tout de suite
Filename: "{app}\Mixtape.exe"; Flags: nowait; Check: WizardSilent

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueName: "Mixtape"; Flags: uninsdeletevalue dontcreatekey

; Tout ce que Mixtape a créé. Jamais Vidéos\Mixtape : ce sont les fichiers de l'utilisateur.
[UninstallDelete]
Type: files; Name: "{app}\Mixtape.scr"
Type: filesandordirs; Name: "{userappdata}\Mixtape"
Type: filesandordirs; Name: "{localappdata}\Mixtape"
Type: dirifempty; Name: "{app}"

[Code]
const
  UninstallKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{{#AppKey}}_is1';
  RunKey = 'Software\Microsoft\Windows\CurrentVersion\Run';
  DesktopKey = 'Control Panel\Desktop';
  EVENT_MODIFY_STATE = 2;

var
  OldDir: String;

function OpenEvent(Access: LongWord; Inherit: BOOL; Name: String): LongWord;
  external 'OpenEventW@kernel32.dll stdcall';
function SetEvent(Handle: LongWord): BOOL;
  external 'SetEvent@kernel32.dll stdcall';
function CloseHandle(Handle: LongWord): BOOL;
  external 'CloseHandle@kernel32.dll stdcall';

{ Versions d'avant la 4.2 (elles ne connaissent pas « Mixtape.Quit ») ou app bloquée : fin par WMI, sans console. }
procedure EndLeftovers;
var
  Locator, Service, Items, Item: Variant;
  I: Integer;
begin
  try
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Service := Locator.ConnectServer('.', 'root\CIMV2');
    Items := Service.ExecQuery('SELECT * FROM Win32_Process WHERE Name = "Mixtape.exe" OR Name = "Mixtape.scr"');
    for I := 0 to Items.Count - 1 do
    begin
      Item := Items.ItemIndex(I);
      Item.Terminate();
    end;
  except
    Log('WMI : ' + GetExceptionMessage);
  end;
end;

{ Demande à Mixtape de se fermer elle-même, puis attend 6 secondes au plus. }
procedure CloseMixtape;
var
  Quit: LongWord;
  I: Integer;
begin
  Quit := OpenEvent(EVENT_MODIFY_STATE, False, 'Mixtape.Quit');
  if Quit <> 0 then
  begin
    SetEvent(Quit);
    for I := 1 to 60 do
    begin
      if not CheckForMutexes('Mixtape.SingleInstance') then Break;
      Sleep(100);
    end;
    Sleep(400);
    CloseHandle(Quit);
  end;
  EndLeftovers;
  Sleep(300);
end;

{ Mise à jour silencieuse : un raccourci que l'utilisateur a supprimé du Bureau ne revient pas. }
function WantsDesktopIcon: Boolean;
begin
  Result := (not WizardSilent) or FileExists(ExpandConstant('{userdesktop}\Mixtape.lnk'));
end;

function InitializeSetup: Boolean;
begin
  { lu maintenant : l'installation va remplacer cette clé }
  if not RegQueryStringValue(HKCU, UninstallKey, 'Inno Setup: App Path', OldDir) then
    OldDir := '';
  Result := True;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  CloseMixtape;
  Result := '';
end;

{ Ancienne installation dans un autre dossier (le Bureau, par exemple) : seulement les fichiers de Mixtape,
  puis le dossier s'il est vide. Rien d'autre n'est jamais supprimé dans un dossier choisi par l'utilisateur. }
procedure RemoveOldCopy(Dir: String);
var
  Value: String;
begin
  Dir := RemoveBackslashUnlessRoot(Dir);
  if (Dir = '') or (CompareText(Dir, RemoveBackslashUnlessRoot(ExpandConstant('{app}'))) = 0) then Exit;
  if not FileExists(ExpandConstant('{app}\Mixtape.exe')) then Exit;

  DeleteFile(AddBackslash(Dir) + 'Mixtape.exe');
  DeleteFile(AddBackslash(Dir) + 'Mixtape.scr');
  DeleteFile(AddBackslash(Dir) + 'unins000.exe');
  DeleteFile(AddBackslash(Dir) + 'unins000.dat');
  DeleteFile(AddBackslash(Dir) + 'unins000.msg');
  { RemoveDir refuse un dossier qui n'est pas vide ; et jamais le Bureau lui-même }
  if CompareText(ExtractFileName(Dir), 'Mixtape') = 0 then RemoveDir(Dir);

  { « Ouvrir au démarrage » pointait vers l'ancien dossier }
  if RegQueryStringValue(HKCU, RunKey, 'Mixtape', Value) then
    RegWriteStringValue(HKCU, RunKey, 'Mixtape', '"' + ExpandConstant('{app}\Mixtape.exe') + '"');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then RemoveOldCopy(OldDir);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Value: String;
begin
  if CurUninstallStep <> usUninstall then Exit;
  CloseMixtape;
  { économiseur d'écran : seulement si c'est encore celui de Mixtape }
  if RegQueryStringValue(HKCU, DesktopKey, 'SCRNSAVE.EXE', Value) then
    if Pos('MIXTAPE.SCR', Uppercase(Value)) > 0 then
      RegDeleteValue(HKCU, DesktopKey, 'SCRNSAVE.EXE');
end;
