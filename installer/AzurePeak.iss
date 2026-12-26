; =============================================================================
; SPDX-License-Identifier: LicenseRef-MITNC-1.1
; AZURE PEAK (蔚蓝山巅) — Windows Installer & Surgical Clean Uninstaller
; Inno Setup 7 Script
; - Remembers user-chosen install directory automatically on version upgrades
; - Never touches unrelated files (Uninstall only deletes its own exact files)
; - Preserves %APPDATA%\AzurePeak saves during upgrades; offers 1-shot full
;   zero-residue cleanup (saves + shader cache + updater temp) on uninstall!
; =============================================================================

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#ifndef AppWinVersion
  #define AppWinVersion AppVersion + ".0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\AzurePeak_Release\stage_installer"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\AzurePeak_Release\dist"
#endif
#ifndef IconPath
  #define IconPath "..\assets\branding\app_icon.ico"
#endif

#define AppName "Azure Peak"
#define AppDisplayName "Azure Peak · 蔚蓝山巅"
#define AppPublisher "Azure Peak Studio"
#define AppExeName "AzurePeak.exe"

[Setup]
; 固定唯一 AppId：确保未来所有 v1.1.0 / v2.0.0 更新安装包自动识别并沿用用户上次选好的安装路径！
AppId={{8C7E2F4A-5B19-4D63-A82E-9F1C3B6D4E01}
AppName={#AppDisplayName}
AppVersion={#AppVersion}
AppVerName={#AppDisplayName} v{#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL=https://github.com/Rayagn/AzurePeak
AppSupportURL=https://github.com/Rayagn/AzurePeak/issues
AppUpdatesURL=https://github.com/Rayagn/AzurePeak/releases
VersionInfoVersion={#AppWinVersion}
VersionInfoProductName={#AppName}
VersionInfoCompany={#AppPublisher}
VersionInfoDescription=Azure Peak v{#AppVersion} Installer (Chapter 1: Forsaken City)

; 仅当前用户默认安装（无需 UAC 弹窗，确保普通账户与管理员账户的游戏内静默更新 100% 畅通；高阶用户仍可通过 /ALLUSERS 参数切换）
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=commandline
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

; 默认安装路径（用户可自由修改；升级时自动沿用上次选好的路径！）
DefaultDirName={autopf}\AzurePeak
DefaultGroupName={#AppDisplayName}
UsePreviousAppDir=yes
UsePreviousGroup=yes
UsePreviousTasks=yes
DisableProgramGroupPage=yes
DirExistsWarning=no

; 升级时自动平滑关闭旧版并重启新版
CloseApplications=force
CloseApplicationsFilter=AzurePeak.exe
RestartApplications=yes

; 输出配置与现代界面
OutputDir={#OutputDir}
OutputBaseFilename=AzurePeak-Setup-v{#AppVersion}
SetupIconFile={#IconPath}
UninstallDisplayIcon={app}\{#AppExeName}
UninstallDisplayName={#AppDisplayName}
WizardStyle=modern
Compression=lzma2/normal
SolidCompression=yes

[Languages]
#if FileExists(CompilerPath + "Languages\ChineseSimplified.isl")
Name: "chinesesimplified"; MessagesFile: "compiler:Languages\ChineseSimplified.isl"
#endif
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
#if FileExists(CompilerPath + "Languages\ChineseSimplified.isl")
chinesesimplified.CreateDesktopIcon=创建桌面快捷方式
chinesesimplified.LaunchAfterInstall=安装完成后立即启动 Azure Peak
chinesesimplified.UninstallLink=卸载 Azure Peak
#endif
english.CreateDesktopIcon=Create a desktop shortcut
english.LaunchAfterInstall=Launch Azure Peak now
english.UninstallLink=Uninstall Azure Peak

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
; 严格只列出本软件自身文件，卸载器也严格只删除这些明确登记的文件，绝不误删目录里其他任何文件！
Source: "{#SourceDir}\AzurePeak.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\AzurePeak.pck"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\使用说明.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\LICENSE.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\NOTICE.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\.azurepeak_installed"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#AppDisplayName}"; Filename: "{app}\{#AppExeName}"; IconFilename: "{app}\{#AppExeName}"
Name: "{group}\{cm:UninstallLink}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; IconFilename: "{app}\{#AppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExeName}"; Description: "{cm:LaunchAfterInstall}"; Flags: nowait postinstall skipifsilent
Filename: "{app}\{#AppExeName}"; Flags: nowait; Check: HasCommandLineParam('/RELAUNCH')

[Code]
function HasCommandLineParam(const ParamName: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
  begin
    if CompareText(ParamStr(I), ParamName) = 0 then
    begin
      Result := True;
      Exit;
    end;
  end;
end;

procedure CleanupTempUpdaterCache();
var
  TempBase: String;
  TempUpdDir: String;
begin
  { 仅精准清理本游戏专属的 %TEMP%\AzurePeakUpdate，绝不碰 Temp 中其他文件 }
  TempBase := Trim(GetEnv('TEMP'));
  if TempBase = '' then
    TempBase := ExtractFileDir(RemoveBackslashUnlessRoot(ExpandConstant('{tmp}')));
  if TempBase <> '' then
  begin
    TempUpdDir := AddBackslash(RemoveBackslashUnlessRoot(TempBase)) + 'AzurePeakUpdate';
    if DirExists(TempUpdDir) then
      DelTree(TempUpdDir, True, True, True);
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  SaveDir: String;
  AppDir: String;
  PromptMsg: String;
  ShouldPurge: Boolean;
begin
  if CurUninstallStep = usPostUninstall then
  begin
    { 1. 始终清理专属更新临时缓存 }
    CleanupTempUpdaterCache();

    { 2. 若安装目录此时已完全为空则一并移除（若用户曾往里放过其他个人文件则自动安全保留） }
    AppDir := ExpandConstant('{app}');
    if DirExists(AppDir) then
      RemoveDir(AppDir);

    { 3. 检查专属玩家存档与着色器缓存目录 (%APPDATA%\AzurePeak) }
    SaveDir := ExpandConstant('{userappdata}\AzurePeak');
    if DirExists(SaveDir) then
    begin
      ShouldPurge := HasCommandLineParam('/PURGEDATA');
      if (not ShouldPurge) and (not UninstallSilent) then
      begin
        PromptMsg :=
          'Azure Peak 程序本体、快捷方式与卸载注册表项已全部清理完成。' + #13#10 + #13#10 +
          '是否同时彻底删除您的专属存档与着色器缓存以实现「零残留」卸载？' + #13#10 +
          '目录：' + SaveDir + #13#10 + #13#10 +
          '• 点「是」：一口气彻底卸干净，不留任何残留（绝不影响其他软件或文件）' + #13#10 +
          '• 点「否」：保留草莓与速通存档，方便以后重装直接续玩';
        ShouldPurge := (MsgBox(PromptMsg, mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES);
      end;

      if ShouldPurge then
        DelTree(SaveDir, True, True, True);
    end;
  end;
end;
