param(
    [switch]$SkipTests,
    [switch]$SkipLocalSign
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$devDir     = Split-Path -Parent $MyInvocation.MyCommand.Path
$rootDir    = Split-Path -Parent $devDir
$releaseDir = Join-Path $rootDir 'AzurePeak_Release'
$distDir    = Join-Path $releaseDir 'dist'
$toolsDir   = Join-Path $rootDir 'tools\godot'
$certDir    = Join-Path $toolsDir 'certs'

$verFile    = Join-Path $devDir 'VERSION'
$version    = if (Test-Path $verFile) { (Get-Content -LiteralPath $verFile -Raw).Trim() } else { '1.0.0' }
if ($version -notmatch '^\d+\.\d+\.\d+$') {
    throw "Invalid SemVer in VERSION file: '$version' (expected X.Y.Z)"
}
$winVersion = "$version.0"

$godotCli   = Join-Path $toolsDir 'Godot_v4.8-stable_win64_console.exe'
$rcedit     = Join-Path $toolsDir 'rcedit-x64.exe'
$rawTpl     = Join-Path $toolsDir 'export_templates\4.8.stable\windows_release_x86_64.exe'
$brandedTpl = Join-Path $toolsDir 'export_templates\4.8.stable\windows_release_x86_64_branded.exe'
$icoPath    = Join-Path $devDir 'assets\branding\app_icon.ico'
$presetPath = Join-Path $devDir 'export_presets.cfg'
$outExe     = Join-Path $releaseDir 'AzurePeak.exe'
$outPck     = Join-Path $releaseDir 'AzurePeak.pck'
$pfxPath    = Join-Path $certDir 'AzurePeakStudio.pfx'
$cerPath    = Join-Path $releaseDir 'AzurePeakStudio.cer'

foreach ($req in @($godotCli, $rcedit, $rawTpl, $icoPath, $presetPath)) {
    if (-not (Test-Path $req)) {
        throw "Missing required build dependency: $req"
    }
}

Write-Host '========================================================'
Write-Host ("  AZURE PEAK v{0} - Release Packaging Pipeline (Win64)" -f $version)
Write-Host '========================================================'

# 1. Import latest assets into .godot cache
Write-Host '[1/7] Importing latest 3D models, branding & game assets...'
& $godotCli --headless --path $devDir --import | Out-Null

# 2. Run automated regression suite before building Release
if (-not $SkipTests) {
    Write-Host '[2/7] Running automated verification suite (verify_all.gd)...'
    & $godotCli --headless --path $devDir --script res://tests/verify_all.gd
    if ($LASTEXITCODE -ne 0) {
        throw "Verification failed (exit code $LASTEXITCODE); aborting Release build."
    }
} else {
    Write-Host '[2/7] Skipping automated tests (-SkipTests).'
}

# 3. Brand the Windows release template via rcedit with dynamic VERSION
Write-Host ("[3/7] Stamping custom icon & PE version v{0} via rcedit..." -f $winVersion)
Copy-Item -LiteralPath $rawTpl -Destination $brandedTpl -Force
& $rcedit $brandedTpl `
    --set-icon $icoPath `
    --set-file-version $winVersion `
    --set-product-version $winVersion `
    --set-version-string 'ProductName' 'Azure Peak' `
    --set-version-string 'FileDescription' "Azure Peak v$version (蔚蓝山巅 · 第一章《遗忘都市》)" `
    --set-version-string 'CompanyName' 'Azure Peak Studio' `
    --set-version-string 'LegalCopyright' 'Unofficial non-commercial fan project; includes EXOK/Celeste64 non-commercial assets.' `
    --set-version-string 'OriginalFilename' 'AzurePeak.exe' `
    --set-version-string 'InternalName' 'AzurePeak'
if ($LASTEXITCODE -ne 0) {
    throw "rcedit failed with exit code $LASTEXITCODE"
}

# 4. Export AzurePeak.exe + AzurePeak.pck (temporarily inject local template path, always restore clean Git file!)
Write-Host '[4/7] Exporting standalone Release build (AzurePeak.exe + AzurePeak.pck)...'
New-Item -ItemType Directory -Force -Path $releaseDir | Out-Null
New-Item -ItemType Directory -Force -Path $distDir | Out-Null
if (Test-Path $outExe) { Remove-Item -LiteralPath $outExe -Force }
if (Test-Path $outPck) { Remove-Item -LiteralPath $outPck -Force }

$origPreset = [System.IO.File]::ReadAllText($presetPath, [System.Text.Encoding]::UTF8)
try {
    $tplSlash = $brandedTpl -replace '\\', '/'
    $patchedPreset = $origPreset -replace 'custom_template/release="[^"]*"', "custom_template/release=`"$tplSlash`""
    [System.IO.File]::WriteAllText($presetPath, $patchedPreset, (New-Object System.Text.UTF8Encoding($false)))

    & $godotCli --headless --path $devDir --export-release 'Windows Desktop' $outExe
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $outExe) -or -not (Test-Path $outPck)) {
        throw "Godot export failed (exit code $LASTEXITCODE)"
    }
} finally {
    [System.IO.File]::WriteAllText($presetPath, $origPreset, (New-Object System.Text.UTF8Encoding($false)))
}

# 5. Write clean player docs & attribution notice
Write-Host '[5/7] Writing player documentation & non-commercial attribution notice...'
$readmePublic = @"
============================================================
  AZURE PEAK — 蔚蓝山巅 · 第一章《遗忘都市》 (Release v$version)
============================================================

【运行方式】
解压后双击本目录下的 AzurePeak.exe 即可启动游戏（请保持 AzurePeak.exe 与 AzurePeak.pck 同目录）。
无需安装任何引擎或运行库；玩家存档自动保存于：
  %APPDATA%\AzurePeak\azure_peak_save.json

注：本项目为免费开源非商业同人软件，未购买商业代码签名证书。
首次启动若遇到 Windows SmartScreen 提示，点击「更多信息」->「仍要运行」即可。

【基础操作（支持键盘与 Xbox/PS 手柄及手柄震动）】
• 方向键 / WASD / 左摇杆      ：移动与 8 向冲刺瞄准
• C / J / 空格 / 手柄 A        ：跳跃 / 蹬墙跳 / 确认对话
• X / K / Shift / 手柄 X/B     ：8 向冲刺
• Z / L / Ctrl / 手柄 LB/RB    ：抓墙攀爬（可在暂停菜单切换为按键模式）
• E / F / 回车 / 手柄 Y        ：与路牌交互（绝不误触跳跃/上键）
• R / 手柄 Back                ：极速重试当前房间
• F11 / Alt+Enter              ：全屏切换（支持 2K 精确整数像素缩放）
• F1                           ：打开/关闭「手感实验室」与判定箱调试
• M / Esc                      ：静音 / 暂停菜单

【免责与版权声明】
详见同目录 NOTICE.txt。
"@

$noticeContent = @"
AZURE PEAK — 非官方非商业同人作品声明 (NOTICE)
============================================================

1. 本软件为个人非商业同人学习与娱乐作品，与《Celeste（蔚蓝）》官方开发团队
   （Maddy Makes Games / Extremely OK Games）无关，未获其官方认可或背书。

2. 本软件包含的部分 2D 贴图、3D 模型（.glb）、字体（Renogare）、立绘、明信片与
   48kHz 原声音效/配乐源自官方公开发布的 EXOK/Celeste64 仓库之 Content/ 目录，
   其版权归 Maddy Makes Games, Inc. 所有，仅严格用于非商业同人用途，请勿用于任何商业分发。

3. 引擎基础：Godot Engine 4.8 (MIT License)。
"@

$readmePath = Join-Path $releaseDir '使用说明.txt'
$noticePath = Join-Path $releaseDir 'NOTICE.txt'
[System.IO.File]::WriteAllText($readmePath, $readmePublic, (New-Object System.Text.UTF8Encoding($true)))
[System.IO.File]::WriteAllText($noticePath, $noticeContent, (New-Object System.Text.UTF8Encoding($true)))

# 6. Build clean public GitHub Releases archive BEFORE applying personal local self-signature!
Write-Host ("[6/7] Packaging clean GitHub Releases archive -> dist\AzurePeak-v{0}-win64.zip..." -f $version)
$zipPath = Join-Path $distDir ("AzurePeak-v{0}-win64.zip" -f $version)
if (Test-Path $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
$stageDir = Join-Path $distDir "_stage_v$version"
if (Test-Path $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stageDir | Out-Null
Copy-Item -LiteralPath $outExe, $outPck, $readmePath, $noticePath -Destination $stageDir
[System.IO.Compression.ZipFile]::CreateFromDirectory($stageDir, $zipPath, [System.IO.Compression.CompressionLevel]::Optimal, $false)
Remove-Item -LiteralPath $stageDir -Recurse -Force

$zipHash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLower()
$shaFile = Join-Path $distDir ("SHA256SUMS-v{0}.txt" -f $version)
[System.IO.File]::WriteAllText($shaFile, ("{0}  AzurePeak-v{1}-win64.zip`n" -f $zipHash, $version), (New-Object System.Text.UTF8Encoding($false)))

# 7. Sign local copy in AzurePeak_Release\ with personal Authenticode certificate (Azure Peak Studio)
if (-not $SkipLocalSign) {
    Write-Host '[7/7] Signing local AzurePeak.exe with SHA-256 Authenticode certificate (Azure Peak Studio)...'
    New-Item -ItemType Directory -Force -Path $certDir | Out-Null
    $pfxPwd = 'AzurePeakLocalSign2026!'
    if (-not (Test-Path $pfxPath)) {
        $rsa = [System.Security.Cryptography.RSA]::Create(2048)
        $dn  = New-Object System.Security.Cryptography.X509Certificates.X500DistinguishedName('CN=Azure Peak Studio, O=Azure Peak Fan Project')
        $req = New-Object System.Security.Cryptography.X509Certificates.CertificateRequest(
            $dn, $rsa,
            [System.Security.Cryptography.HashAlgorithmName]::SHA256,
            [System.Security.Cryptography.RSASignaturePadding]::Pkcs1
        )
        $req.CertificateExtensions.Add(
            (New-Object System.Security.Cryptography.X509Certificates.X509KeyUsageExtension(
                [System.Security.Cryptography.X509Certificates.X509KeyUsageFlags]::DigitalSignature, $true))
        )
        $ekuOids = New-Object System.Security.Cryptography.OidCollection
        $ekuOids.Add((New-Object System.Security.Cryptography.Oid('1.3.6.1.5.5.7.3.3'))) | Out-Null
        $req.CertificateExtensions.Add(
            (New-Object System.Security.Cryptography.X509Certificates.X509EnhancedKeyUsageExtension($ekuOids, $true))
        )
        $now = [DateTimeOffset]::UtcNow
        $createdCert = $req.CreateSelfSigned($now.AddMinutes(-5), $now.AddYears(10))
        [System.IO.File]::WriteAllBytes($pfxPath, $createdCert.Export([System.Security.Cryptography.X509Certificates.X509ContentType]::Pfx, $pfxPwd))
        $createdCert.Dispose()
        $rsa.Dispose()
    }
    $flags = [System.Security.Cryptography.X509Certificates.X509KeyStorageFlags]::Exportable
    $signCert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($pfxPath, $pfxPwd, $flags)
    [System.IO.File]::WriteAllBytes($cerPath, $signCert.Export([System.Security.Cryptography.X509Certificates.X509ContentType]::Cert))
    $sig = Set-AuthenticodeSignature -FilePath $outExe -Certificate $signCert -HashAlgorithm SHA256
    if ($null -eq $sig -or $null -eq $sig.SignerCertificate) {
        throw "Authenticode signing failed! Status: $($sig.Status)"
    }
    $trustBat = @"
@echo off
chcp 65001 >nul
echo ====================================================================
echo   Azure Peak Studio — 可选：在本机信任自签名发行商证书
echo ====================================================================
echo.
echo 将同目录公钥 AzurePeakStudio.cer 导入当前用户受信任证书库，
echo 本机即可把「未知发布者」变为「发行商：Azure Peak Studio」（随时可在 certmgr.msc 删除）。
echo.
pause
certutil -user -addstore Root "%~dp0AzurePeakStudio.cer"
certutil -user -addstore TrustedPublisher "%~dp0AzurePeakStudio.cer"
echo.
echo 完成！
pause
"@
    [System.IO.File]::WriteAllText((Join-Path $releaseDir '可选_信任本机发行商证书.bat'), $trustBat, (New-Object System.Text.UTF8Encoding($false)))
} else {
    Write-Host '[7/7] Skipping local self-signing (-SkipLocalSign).'
}

$exeInfo = Get-Item $outExe
$pckInfo = Get-Item $outPck
$zipInfo = Get-Item $zipPath
Write-Host '========================================================'
Write-Host ("  RELEASE v{0} COMPLETE!" -f $version)
Write-Host ("  Local EXE  : {0} ({1:N2} MB)" -f $exeInfo.FullName, ($exeInfo.Length / 1MB))
Write-Host ("  Local PCK  : {0} ({1:N2} MB)" -f $pckInfo.FullName, ($pckInfo.Length / 1MB))
Write-Host ("  GitHub ZIP : {0} ({1:N2} MB)" -f $zipInfo.FullName, ($zipInfo.Length / 1MB))
Write-Host ("  SHA-256    : {0}" -f $zipHash)
Write-Host '========================================================'
