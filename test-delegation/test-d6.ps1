[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
Write-Output '=== UAC 配置 ==='
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v EnableLUA 2>&1
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v ConsentPromptBehaviorAdmin 2>&1
reg query "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" /v PromptOnSecureDesktop 2>&1
Write-Output '=== 低IL直测 wt (不经中转脚本) ==='
schtasks /create /tn "QoderDelegTestF" /tr "C:\Users\53518\AppData\Local\Microsoft\WindowsApps\wt.exe -d c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation cmd /c c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\delegation-test.bat" /sc once /st 00:00 /rl LIMITED /f 2>&1
schtasks /run /tn "QoderDelegTestF" 2>&1
Start-Sleep 10
Write-Output '=== evidence 尾部 ==='
Get-Content 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\evidence.txt' -Tail 3
Write-Output '=== WindowsTerminal 进程 ==='
Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Select-Object Id,StartTime | Format-Table -AutoSize
schtasks /delete /tn "QoderDelegTestF" /f 2>&1
