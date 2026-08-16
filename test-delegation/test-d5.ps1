[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$ev = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\evidence.txt'
$log = 'C:\Users\53518\AppData\Local\QoderScripts\relay-log.txt'
Write-Output '=== relay-log 尾部 ==='
if (Test-Path $log) { Get-Content $log -Tail 2 } else { Write-Output '不存在' }
Write-Output '=== evidence 尾部 ==='
Get-Content $ev -Tail 4
Write-Output '=== WindowsTerminal 进程 ==='
Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Select-Object Id,StartTime | Format-Table -AutoSize
Write-Output '=== 清理测试任务 ==='
schtasks /delete /tn "QoderDelegTestE" /f 2>&1
