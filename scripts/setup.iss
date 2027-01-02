[Setup]
AppId=it.studiomobile.percorsi
AppName=Percorsi
AppVersion=0.1.0-beta.2
DefaultDirName={localappdata}\Programs\Percorsi
DefaultGroupName=Percorsi
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=Percorsi-Windows-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\percorsi.exe
WizardStyle=modern
Compression=lzma
[Languages]
Name: "italian"; MessagesFile: "compiler:Languages\Italian.isl"
[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
[Icons]
Name: "{group}\Percorsi"; Filename: "{app}\percorsi.exe"
Name: "{userdesktop}\Percorsi"; Filename: "{app}\percorsi.exe"
[Run]
Filename: "{app}\percorsi.exe"; Description: "Avvia Percorsi"; Flags: nowait postinstall skipifsilent
Filename: "{app}\percorsi.exe"; Flags: nowait; Check: IsUpdate
[Code]
function IsUpdate: Boolean;
begin
  Result := ExpandConstant('{param:AUTOSTART|0}') = '1';
end;
