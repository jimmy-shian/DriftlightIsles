<#
.SYNOPSIS
  Parse-check 全部 GDScript（game/scripts 與 game/tests）——使用 Godot console build。
.DESCRIPTION
  任一腳本 parse 失敗 → 結束碼 1；報告輸出至 tools/verification/reports/。
#>
$ErrorActionPreference = 'Stop'
$Godot = "D:\Godot\4.7.2-stable\Godot_v4.7.2-stable_win64_console.exe"
$ProjectRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$GameDir = Join-Path $ProjectRoot "game"
$ReportDir = Join-Path $PSScriptRoot "reports"
New-Item -ItemType Directory -Force $ReportDir | Out-Null

$ignoredDirs = @(Get-ChildItem -Path $GameDir -Recurse -Filter '.gdignore' -File -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.DirectoryName.TrimEnd('\') + '\' })
$scripts = Get-ChildItem -Path $GameDir -Recurse -Filter *.gd -File | Where-Object {
    $full = $_.FullName
    -not ($ignoredDirs | Where-Object { $full.StartsWith($_, [System.StringComparison]::OrdinalIgnoreCase) })
} | Sort-Object FullName
if (-not $scripts) { Write-Output "NO_SCRIPTS: 找不到任何 .gd，通過（無項目）"; exit 0 }

$failed = 0
$log = foreach ($s in $scripts) {
    $rel = $s.FullName.Substring($GameDir.Length + 1).Replace('\', '/')
    $ErrorActionPreference = 'Continue'
    $output = @(& $Godot --headless --path $GameDir --check-only --script "res://$rel" 2>&1 | ForEach-Object { $_.ToString() })
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output = @($output | Where-Object { $_ -notmatch 'leaked at exit|still in use at exit' })
    if ($code -ne 0 -or ($output -match 'ERROR|Parse Error|SCRIPT ERROR')) {
        $failed++
        "FAIL res://$rel"
        $output | Where-Object { $_ -match 'ERROR|Parse Error|SCRIPT ERROR|error' } | Select-Object -First 5
    } else {
        "OK   res://$rel"
    }
}
$log | Tee-Object (Join-Path $ReportDir "verify-scripts-latest.txt") | Out-Host
if ($failed -gt 0) {
    Write-Output "SCRIPT_CHECK_FAILED: $failed / $($scripts.Count)"
    exit 1
}
Write-Output "SCRIPT_CHECK_PASSED: $($scripts.Count) scripts"