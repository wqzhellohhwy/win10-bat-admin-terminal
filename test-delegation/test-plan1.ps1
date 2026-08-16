[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$wt = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\wt.exe'
$ev = Join-Path $PSScriptRoot 'evidence.txt'
$bat1 = Join-Path $PSScriptRoot 'delegation-test.bat'
# 含空格路径用例：临时目录自生成（不依赖仓库外文件）
$spDir = Join-Path $env:TEMP 'test delegation'
$bat2 = Join-Path $spDir 'space-test.bat'
New-Item -ItemType Directory -Path $spDir -Force | Out-Null
$spLines = @(
    '@echo off',
    "echo [%date% %time%] SPACE-START user=%USERNAME% >> `"$ev`"",
    "whoami >> `"$ev`"",
    'timeout /t 10 /nobreak >nul',
    "echo [%date% %time%] SPACE-END >> `"$ev`"",
    'exit /b 0'
)
Set-Content -Path $bat2 -Value ($spLines -join "`r`n") -Encoding ASCII
function SnapWT { (Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Measure-Object).Count }

Write-Output ("WT 实例数(前): " + (SnapWT))
Write-Output '=== 用例1: 无空格路径 ==='
$n = (Get-Content $ev).Count
$psi = [System.Diagnostics.ProcessStartInfo]::new()
$psi.FileName = $wt
$psi.Arguments = 'cmd /c "' + $bat1 + '"'
$psi.UseShellExecute = $true
[System.Diagnostics.Process]::Start($psi) | Out-Null
Start-Sleep 12
$lines = Get-Content $ev
Write-Output ("evidence 新增行: " + ($lines.Count - $n))
$lines | Select-Object -Skip $n

Write-Output '=== 用例2: 含空格路径 ==='
$n2 = (Get-Content $ev).Count
$psi2 = [System.Diagnostics.ProcessStartInfo]::new()
$psi2.FileName = $wt
$psi2.Arguments = 'cmd /c "' + $bat2 + '"'
$psi2.UseShellExecute = $true
[System.Diagnostics.Process]::Start($psi2) | Out-Null
Start-Sleep 12
$lines2 = Get-Content $ev
Write-Output ("evidence 新增行: " + ($lines2.Count - $n2))
$lines2 | Select-Object -Skip $n2
Write-Output ("WT 实例数(后): " + (SnapWT))
