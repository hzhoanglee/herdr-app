[Setup]
AppId=HerdrRemoteARM64
AppName=Herdr Remote
AppVersion={#AppVersion}
DefaultDirName={localappdata}\Programs\Herdr Remote
PrivilegesRequired=lowest
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
UninstallDisplayIcon={app}\herdr-app.exe
DisableProgramGroupPage=yes
OutputDir=..\..\dist
OutputBaseFilename=Herdr-Remote-Windows-ARM64-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Files]
Source: "..\..\target\aarch64-pc-windows-msvc\release\herdr-app.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\target\aarch64-pc-windows-msvc\release\hc.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\..\LICENSE"; DestDir: "{app}"
Source: "..\..\THIRD-PARTY-NOTICES"; DestDir: "{app}"
Source: "README.md"; DestDir: "{app}"

[Icons]
Name: "{userprograms}\Herdr Remote"; Filename: "{app}\hc.exe"; Parameters: "--herdr-launch {code:RemoteHost}"; IconFilename: "{app}\herdr-app.exe"; WorkingDir: "{app}"

[Code]
var
  HostPage: TInputQueryWizardPage;

procedure InitializeWizard;
begin
  HostPage := CreateInputQueryPage(wpSelectDir, 'Remote machine',
    'Where is your Herdr core running?',
    'Enter an SSH alias or user@host. Test ssh HOST hc --version in PowerShell first. ' +
    'Use a trusted host key and key-based login. Configure custom ports in your SSH config.');
  HostPage.Add('SSH destination:', False);
  HostPage.Values[0] := ExpandConstant('{param:HOST|' + GetPreviousData('Host', '') + '}');
end;

function RemoteHost(Param: String): String;
begin
  Result := Trim(HostPage.Values[0]);
end;

function ValidHost: Boolean;
var
  S: String;
  I: Integer;
begin
  Result := False;
  S := RemoteHost('');
  if S = '' then Exit;
  if S[1] = '-' then Exit;
  for I := 1 to Length(S) do
    if Pos(S[I], 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@.-_:') = 0 then Exit;
  Result := True;
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if CurPageID = HostPage.ID then begin
    Result := ValidHost;
    if not Result then
      SuppressibleMsgBox('Enter one SSH alias or user@host without options or spaces.', mbError, MB_OK, IDOK);
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if not ValidHost then Result := 'Provide a valid SSH destination with /HOST=user@host.';
end;

procedure RegisterPreviousData(PreviousDataKey: Integer);
begin
  SetPreviousData(PreviousDataKey, 'Host', RemoteHost(''));
end;
