[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$wt = 'C:\Users\53518\AppData\Local\Microsoft\WindowsApps\wt.exe'
$ev = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\evidence.txt'
$bat1 = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\delegation-test.bat'
function SnapCount { (Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Measure-Object).Count }
$beforeCount = SnapCount
$n = (Get-Content $ev).Count
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$psi = [System.Diagnostics.ProcessStartInfo]::new()
$psi.FileName = $wt
$psi.Arguments = 'cmd /c "' + $bat1 + '"'
$psi.UseShellExecute = $true
[System.Diagnostics.Process]::Start($psi) | Out-Null
$started = $sw.ElapsedMilliseconds
$deadline = (Get-Date).AddSeconds(10)
$newLines = 0
while ((Get-Date) -lt $deadline) {
    $c = (Get-Content $ev).Count
    if ($c -gt $n) { $newLines = $c - $n; break }
    Start-Sleep -Milliseconds 200
}
$sw.Stop()
Write-Output ("WT 进程数: 前=$beforeCount 后=" + (SnapCount))
Write-Output ("evidence 出现新行耗时: " + $sw.ElapsedMilliseconds + " ms (新行数=$newLines)")
$lines = Get-Content $ev
$lines | Select-Object -Skip $n
