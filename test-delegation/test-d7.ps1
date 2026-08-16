[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
Write-Output '=== 2576 进程树 (低IL提升后的WT) ==='
Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -eq 2576 -or $_.ParentProcessId -eq 2576 } | Select-Object ProcessId,ParentProcessId,Name,CommandLine | Format-List
Write-Output '=== 全部 WindowsTerminal 实例 ==='
Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Select-Object Id,StartTime | Format-Table -AutoSize
Write-Output '=== 关闭测试遗留 WT 实例 (5592 2576) ==='
Stop-Process -Id 5592,2576 -Force -ErrorAction SilentlyContinue
Start-Sleep 1
Write-Output '=== 关闭后剩余 ==='
$left = Get-Process WindowsTerminal -ErrorAction SilentlyContinue
if ($left) { $left | Select-Object Id,StartTime | Format-Table -AutoSize } else { Write-Output '无 WindowsTerminal 进程' }
