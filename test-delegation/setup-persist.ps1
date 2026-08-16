[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
Write-Output '=== 创建开机常驻任务 (HIGHEST) ==='
schtasks /create /tn "QoderWTPersist" /tr "C:\Users\53518\AppData\Local\Microsoft\WindowsApps\wt.exe" /sc onstart /delay 0000:10 /rl HIGHEST /f 2>&1
Write-Output '=== 手动触发 ==='
schtasks /run /tn "QoderWTPersist" 2>&1
Start-Sleep 8
Write-Output '=== 常驻实例状态 ==='
Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Select-Object Id,StartTime | Format-Table -AutoSize
Write-Output '=== WT 进程的 cmd 子进程 (确认管理员标签已开) ==='
$wts = Get-Process WindowsTerminal -ErrorAction SilentlyContinue
foreach ($w in $wts) {
    Get-CimInstance Win32_Process -Filter "ParentProcessId=$($w.Id)" | Select-Object ProcessId,Name,CommandLine | Format-List
}
