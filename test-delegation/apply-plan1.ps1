[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
reg export "HKLM\SOFTWARE\Classes\batfile\shell\runas" "c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\batfile-runas-relay-backup-20260816.reg" /y
reg export "HKLM\SOFTWARE\Classes\cmdfile\shell\runas" "c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\cmdfile-runas-relay-backup-20260816.reg" /y
$v = '"C:\Users\53518\AppData\Local\Microsoft\WindowsApps\wt.exe" cmd /c "%1"'
Set-ItemProperty -Path 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Classes\batfile\shell\runas\command' -Name '(Default)' -Value $v -Type String
Set-ItemProperty -Path 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Classes\cmdfile\shell\runas\command' -Name '(Default)' -Value $v -Type String
Write-Output '=== 读回验证 ==='
reg query "HKLM\SOFTWARE\Classes\batfile\shell\runas\command" /ve 2>&1
reg query "HKLM\SOFTWARE\Classes\cmdfile\shell\runas\command" /ve 2>&1
