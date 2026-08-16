[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$bat = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\delegation-test.bat'
function Snap { Get-Process conhost,WindowsTerminal,cmd -ErrorAction SilentlyContinue | ForEach-Object { "$($_.ProcessName)|$($_.Id)" } }

Write-Output '=== TEST B: 低IL起点 (schtasks LIMITED) ==='
schtasks /create /tn "QoderDelegTestB" /tr "cmd.exe /c $bat" /sc once /st 00:00 /rl LIMITED /f 2>&1 | Out-Null
$b1 = Snap
schtasks /run /tn "QoderDelegTestB" 2>&1 | Out-Null
Start-Sleep 4
$a1 = Snap
Write-Output '新增进程:'
Compare-Object $b1 $a1 -PassThru | Where-Object { $_.SideIndicator -eq '=>' }
schtasks /delete /tn "QoderDelegTestB" /f 2>&1 | Out-Null

Write-Output '=== TEST C: 高IL启动 wt.exe 后再次高IL启动cmd ==='
$b2 = Snap
Start-Process wt.exe -ArgumentList 'cmd','/c',$bat
Start-Sleep 6
$a2 = Snap
Write-Output 'TEST C 第一步(wt启动) 新增进程:'
Compare-Object $b2 $a2 -PassThru | Where-Object { $_.SideIndicator -eq '=>' }
$b3 = Snap
Start-Process cmd.exe -ArgumentList '/c',$bat
Start-Sleep 4
$a3 = Snap
Write-Output 'TEST C 第二步(高IL cmd, WT已提升运行) 新增进程:'
Compare-Object $b3 $a3 -PassThru | Where-Object { $_.SideIndicator -eq '=>' }
