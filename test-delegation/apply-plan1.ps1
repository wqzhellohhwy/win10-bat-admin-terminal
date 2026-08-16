[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$root = Split-Path $PSScriptRoot -Parent
$wtPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\wt.exe'
if (-not (Test-Path $wtPath)) {
    Write-Error "wt.exe 未找到: $wtPath （请确认 Windows Terminal 已从 Microsoft Store 安装）"
    exit 1
}
reg export "HKLM\SOFTWARE\Classes\batfile\shell\runas" (Join-Path $root 'batfile-runas-pre-wt-backup.reg') /y
reg export "HKLM\SOFTWARE\Classes\cmdfile\shell\runas" (Join-Path $root 'cmdfile-runas-pre-wt-backup.reg') /y
$v = '"' + $wtPath + '" cmd /c "%1"'
Set-ItemProperty -Path 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Classes\batfile\shell\runas\command' -Name '(Default)' -Value $v -Type String
Set-ItemProperty -Path 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Classes\cmdfile\shell\runas\command' -Name '(Default)' -Value $v -Type String
Write-Output '=== 读回验证 ==='
reg query "HKLM\SOFTWARE\Classes\batfile\shell\runas\command" /ve 2>&1
reg query "HKLM\SOFTWARE\Classes\cmdfile\shell\runas\command" /ve 2>&1
