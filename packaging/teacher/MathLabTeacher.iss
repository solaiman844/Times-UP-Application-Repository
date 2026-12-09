#ifndef ReleaseDir
  #error Supply /DReleaseDir=<the staged Teacher release folder>
#endif
#ifndef InstallerDir
  #define InstallerDir "."
#endif
[Setup]
AppId={{4AB49A6F-B204-4C3E-9C11-33E31CBC5D10}
AppName=Times UP Teacher
AppVersion=1.0.0
AppPublisher=Times UP
DefaultDirName={localappdata}\Programs\TimesUPTeacher
DefaultGroupName=Times UP Teacher
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#InstallerDir}
OutputBaseFilename=TimesUPTeacher-Setup-x64
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\TimesUPTeacher.exe

[Files]
Source: "{#ReleaseDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Times UP Teacher"; Filename: "{app}\TimesUPTeacher.exe"
Name: "{autodesktop}\Times UP Teacher"; Filename: "{app}\TimesUPTeacher.exe"

[Run]
Filename: "{app}\TimesUPTeacher.exe"; Description: "Open Times UP Teacher"; Flags: nowait postinstall skipifsilent

; Do not remove the teacher's offline data under LocalAppData\MathLabTeacher
; during an upgrade or uninstall. It is separate from the installed binaries.
