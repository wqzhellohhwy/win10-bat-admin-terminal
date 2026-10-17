[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$root = Split-Path $PSScriptRoot -Parent
$wtPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\wt.exe'
if (-not (Test-Path $wtPath)) {
    Write-Error "wt.exe 未找到: $wtPath （请确认 Windows Terminal 已从 Microsoft Store 安装）"
    exit 1
}
# 注意：reg.exe 的 export 不认 HKCU/HKLM 简写，必须写完整 hive 名，否则报
# "The system was unable to find the specified registry key or value" 且不产出备份文件。
$bf = Join-Path $root 'batfile-runas-pre-wt-backup.reg'
$cf = Join-Path $root 'cmdfile-runas-pre-wt-backup.reg'
reg export "HKEY_LOCAL_MACHINE\SOFTWARE\Classes\batfile\shell\runas" "$bf" /y
reg export "HKEY_LOCAL_MACHINE\SOFTWARE\Classes\cmdfile\shell\runas" "$cf" /y
foreach ($f in @($bf, $cf)) {
    if (-not (Test-Path -LiteralPath $f)) {
        Write-Error "备份导出失败: $f —— 已中止，未写注册表"
        exit 1
    }
}
Write-Output "已导出备份: $bf | $cf"
$v = '"' + $wtPath + '" cmd /c "%1"'
Set-ItemProperty -Path 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Classes\batfile\shell\runas\command' -Name '(Default)' -Value $v -Type String
Set-ItemProperty -Path 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Classes\cmdfile\shell\runas\command' -Name '(Default)' -Value $v -Type String
Write-Output '=== 读回验证 ==='
reg query "HKLM\SOFTWARE\Classes\batfile\shell\runas\command" /ve 2>&1
reg query "HKLM\SOFTWARE\Classes\cmdfile\shell\runas\command" /ve 2>&1
