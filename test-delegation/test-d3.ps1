[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$bat = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\delegation-test.bat'
$ev = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\evidence.txt'
$log = 'C:\Users\53518\AppData\Local\QoderScripts\relay-log.txt'
$n = (Get-Content $ev).Count

Write-Output '=== TEST E: ShellExecute 执行 runas command 等价串 ==='
$psi = [System.Diagnostics.ProcessStartInfo]::new()
$psi.FileName = $env:ComSpec
$psi.Arguments = '/c call "C:\Users\53518\AppData\Local\QoderScripts\run-as-admin-in-wt.cmd" "' + $bat + '"'
$psi.UseShellExecute = $true
try { $p = [System.Diagnostics.Process]::Start($psi); Write-Output ("cmd pid=" + $p.Id) } catch { Write-Output ("StartError: " + $_.Exception.Message) }
Start-Sleep 12
Write-Output '=== relay-log ==='
if (Test-Path $log) { Get-Content $log -Tail 3 } else { Write-Output 'relay-log 不存在(中转脚本未执行)' }
$lines = Get-Content $ev
Write-Output ("evidence 新增行: " + ($lines.Count - $n))
$lines | Select-Object -Skip $n
