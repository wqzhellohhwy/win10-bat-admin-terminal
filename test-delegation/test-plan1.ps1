[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$wt = 'C:\Users\53518\AppData\Local\Microsoft\WindowsApps\wt.exe'
$ev = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\evidence.txt'
$bat1 = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\delegation-test.bat'
$bat2 = 'C:\Users\53518\AppData\Local\Temp\test delegation\space-test.bat'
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
