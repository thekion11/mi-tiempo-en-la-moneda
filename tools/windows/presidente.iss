; Instalador de Mis Años en La Moneda para Windows (Inno Setup 6).
; Uso (lo hace el CI):  ISCC /DAppVersion=0.9.0-prueba1 /DAppVersionInfo=0.9.0.0 /DOrigen=build\windows tools\windows\presidente.iss
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef AppVersionInfo
  #define AppVersionInfo "0.0.0.0"
#endif
#ifndef Origen
  #define Origen "..\..\build\windows"
#endif
#define AppNombre "Mis Años en La Moneda"
#define AppEditor "The Kion"
#define AppExe "mi-tiempo-en-la-moneda.exe"

[Setup]
AppId={{6F1B5A3E-9C47-4E0B-8B1D-2C7A5D0E4F11}
AppName={#AppNombre}
AppVersion={#AppVersion}
AppVerName={#AppNombre} {#AppVersion}
AppPublisher={#AppEditor}
DefaultDirName={autopf}\{#AppNombre}
DefaultGroupName={#AppNombre}
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppNombre}
SetupIconFile=..\..\game\arte\marca\icono.ico
OutputDir=..\..\build
OutputBaseFilename=Mi-Tiempo-en-La-Moneda-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
InfoBeforeFile=aviso.txt
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
CloseApplications=yes
RestartApplications=no
PrivilegesRequiredOverridesAllowed=dialog
VersionInfoVersion={#AppVersionInfo}
VersionInfoProductName={#AppNombre}
VersionInfoDescription=Instalador de {#AppNombre}

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "escritorio"; Description: "Crear un acceso directo en el escritorio"; GroupDescription: "Accesos directos:"

[Files]
Source: "{#Origen}\{#AppExe}"; DestDir: "{app}"; Flags: ignoreversion
; extensión nativa de la simulación (docs/NATIVO.md): solo si el CI la compiló; sin ella el juego usa la ruta GDScript
Source: "{#Origen}\*.dll"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist

[Icons]
Name: "{autoprograms}\{#AppNombre}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppNombre}"; Filename: "{app}\{#AppExe}"; Tasks: escritorio

[Run]
Filename: "{app}\{#AppExe}"; Description: "Abrir {#AppNombre}"; Flags: nowait postinstall skipifsilent
