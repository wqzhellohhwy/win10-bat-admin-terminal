[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
Write-Output '=== 删除常驻任务 ==='
schtasks /delete /tn "QoderWTPersist" /f 2>&1
Write-Output '=== 关闭常驻/遗留 WT 实例 ==='
$wts = Get-Process WindowsTerminal -ErrorAction SilentlyContinue
if ($wts) {
    $wts | Select-Object Id,StartTime | Format-Table -AutoSize
    $wts | Stop-Process -Force
    Start-Sleep 1
} else {
    Write-Output '无 WT 实例'
}
Write-Output '=== 最终确认 ==='
$left = Get-Process WindowsTerminal -ErrorAction SilentlyContinue
if ($left) { $left | Select-Object Id } else { Write-Output '无 WT 进程残留' }
Write-Output '=== runas 注册表现状 (方案1) ==='
reg query "HKLM\SOFTWARE\Classes\batfile\shell\runas\command" /ve 2>&1
reg query "HKLM\SOFTWARE\Classes\cmdfile\shell\runas\command" /ve 2>&1
