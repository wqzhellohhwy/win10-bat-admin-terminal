[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
Write-Output '=== 创建并触发低IL任务 (UAC将弹出) ==='
schtasks /create /tn "QoderDelegTestE" /tr "C:\Windows\system32\cmd.exe /c call C:\Users\53518\AppData\Local\QoderScripts\run-as-admin-in-wt.cmd c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\delegation-test.bat" /sc once /st 00:00 /rl LIMITED /f 2>&1
schtasks /run /tn "QoderDelegTestE" 2>&1
Write-Output 'UAC triggered, waiting for user confirmation...'
