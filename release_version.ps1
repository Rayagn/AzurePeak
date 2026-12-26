# SPDX-License-Identifier: LicenseRef-MITNC-1.1
param(
    [ValidateSet('', 'patch', 'minor', 'major')]
    [string]$Bump = '',
    [string]$Version = '',
    [string]$Notes = '常规功能更新与体验优化',
    [switch]$CommitAndTag,
    [switch]$SkipBuild
)

$ErrorActionPreference = 'Stop'
$devDir     = Split-Path -Parent $MyInvocation.MyCommand.Path
$verFile    = Join-Path $devDir 'VERSION'
$projFile   = Join-Path $devDir 'project.godot'
$presetFile = Join-Path $devDir 'export_presets.cfg'
$chlogFile  = Join-Path $devDir 'CHANGELOG.md'

$curVer = (Get-Content -LiteralPath $verFile -Raw).Trim()
if ($curVer -notmatch '^(\d+)\.(\d+)\.(\d+)$') {
    throw "Current VERSION '$curVer' is not valid SemVer (X.Y.Z)."
}
$maj = [int]$Matches[1]; $min = [int]$Matches[2]; $pat = [int]$Matches[3]

if ($Version -ne '') {
    if ($Version -notmatch '^\d+\.\d+\.\d+$') {
        throw "Provided -Version '$Version' must be SemVer format X.Y.Z (e.g. 1.1.0)."
    }
    $newVer = $Version
} elseif ($Bump -ne '') {
    switch ($Bump) {
        'patch' { $pat += 1 }
        'minor' { $min += 1; $pat = 0 }
        'major' { $maj += 1; $min = 0; $pat = 0 }
    }
    $newVer = "$maj.$min.$pat"
} else {
    Write-Host "Current version: v$curVer"
    Write-Host "Usage examples:"
    Write-Host "  .\release_version.ps1 -Bump patch -Notes `"修复某关卡判定`" -CommitAndTag"
    Write-Host "  .\release_version.ps1 -Bump minor -Notes `"新增第 9 关与新机制`" -CommitAndTag"
    Write-Host "  .\release_version.ps1 -Version 1.2.0 -Notes `"自定义版本号`" -CommitAndTag"
    exit 0
}

$winVer = "$newVer.0"
$today  = Get-Date -Format 'yyyy-MM-dd'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

Write-Host ("Bumping Azure Peak version: v{0} -> v{1}" -f $curVer, $newVer)

# 1. Update VERSION
[System.IO.File]::WriteAllText($verFile, "$newVer`n", $utf8NoBom)

# 2. Sync project.godot config/version
$projTxt = [System.IO.File]::ReadAllText($projFile, [System.Text.Encoding]::UTF8)
$projTxt = $projTxt -replace 'config/version="[^"]*"', "config/version=`"$newVer`""
[System.IO.File]::WriteAllText($projFile, $projTxt, $utf8NoBom)

# 3. Sync export_presets.cfg file_version & product_version
$preTxt = [System.IO.File]::ReadAllText($presetFile, [System.Text.Encoding]::UTF8)
$preTxt = $preTxt -replace 'application/file_version="[^"]*"', "application/file_version=`"$winVer`""
$preTxt = $preTxt -replace 'application/product_version="[^"]*"', "application/product_version=`"$winVer`""
[System.IO.File]::WriteAllText($presetFile, $preTxt, $utf8NoBom)

# 4. Prepend new entry into CHANGELOG.md if not already present
$clTxt = [System.IO.File]::ReadAllText($chlogFile, [System.Text.Encoding]::UTF8)
if ($clTxt -notmatch ("## \[" + [regex]::Escape($newVer) + "\]")) {
    $entry = "## [$newVer] - $today`n`n### Changed`n- $Notes`n`n"
    $idx = $clTxt.IndexOf('## [')
    if ($idx -ge 0) {
        $clTxt = $clTxt.Insert($idx, $entry)
    } else {
        $clTxt = $clTxt + "`n" + $entry
    }
    [System.IO.File]::WriteAllText($chlogFile, $clTxt, $utf8NoBom)
}

# 5. Build Release & run 30-test gate
if (-not $SkipBuild) {
    & (Join-Path $devDir 'build_release.ps1')
    if ($LASTEXITCODE -ne 0) {
        throw "Release build failed!"
    }
}

# 6. Optional Git commit + annotated SemVer tag
if ($CommitAndTag) {
    Push-Location $devDir
    try {
        $safeDir = $devDir -replace '\\', '/'
        git -c "safe.directory=$safeDir" add VERSION project.godot export_presets.cfg CHANGELOG.md
        git -c "safe.directory=$safeDir" commit -m "release: v$newVer — $Notes"
        git -c "safe.directory=$safeDir" tag -a "v$newVer" -m "Release v$newVer — $Notes"
        Write-Host ""
        Write-Host ("Git commit & tag v{0} created! Push to GitHub to publish Release:" -f $newVer)
        Write-Host ("  git push origin main --tags")
    } finally {
        Pop-Location
    }
}
