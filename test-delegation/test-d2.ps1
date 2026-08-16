[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$bat = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\delegation-test.bat'
$relay = 'C:\Users\53518\AppData\Local\QoderScripts\run-as-admin-in-wt.cmd'
$log = 'C:\Users\53518\AppData\Local\QoderScripts\relay-log.txt'
$ev = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\evidence.txt'
function SnapAll { Get-Process WindowsTerminal,notepad,notepad++ -ErrorAction SilentlyContinue | ForEach-Object { "$($_.ProcessName)|$($_.Id)" } }

Write-Output '=== TEST D: ShellExecute 直接执行中转脚本（模拟右键runas command）==='
$n = (Get-Content $ev).Count
$b = SnapAll
$psi = [System.Diagnostics.ProcessStartInfo]::new()
$psi.FileName = $relay
$psi.Arguments = '"' + $bat + '"'
$psi.UseShellExecute = $true
try { $p = [System.Diagnostics.Process]::Start($psi) } catch { Write-Output ("StartError: " + $_.Exception.Message) }
Start-Sleep 8
Write-Output ("新增进程: " + ((Compare-Object $b (SnapAll) -PassThru | Where-Object { $_.SideIndicator -eq '=>' }) -join ' '))
Write-Output '=== relay-log ==='
if (Test-Path $log) { Get-Content $log -Tail 3 } else { Write-Output 'relay-log 不存在' }
$lines = Get-Content $ev
Write-Output ("evidence 新增行: " + ($lines.Count - $n))
$lines | Select-Object -Skip $n
