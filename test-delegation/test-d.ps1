[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new()
$bat = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\delegation-test.bat'
$dir = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation'
$ev = 'c:\Users\53518\Documents\Qoder\2026-08-16\chat-1\test-delegation\evidence.txt'
function Snap { Get-Process WindowsTerminal -ErrorAction SilentlyContinue | ForEach-Object { "$($_.ProcessName)|$($_.Id)" } }

Write-Output '=== A: wt -d dir cmd /c bat ==='
$n = (Get-Content $ev).Count
$b = Snap
Start-Process wt.exe -ArgumentList '-d', $dir, 'cmd', '/c', $bat
Start-Sleep 8
Write-Output ("新增WT: " + ((Compare-Object $b (Snap) -PassThru | Where-Object { $_.SideIndicator -eq '=>' }) -join ' '))
$lines = Get-Content $ev
Write-Output ("evidence 新增行: " + ($lines.Count - $n))
$lines | Select-Object -Skip $n

Write-Output '=== B: wt cmd /c bat (无 -d) ==='
$n2 = $lines.Count
$b2 = Snap
Start-Process wt.exe -ArgumentList 'cmd', '/c', $bat
Start-Sleep 8
Write-Output ("新增WT: " + ((Compare-Object $b2 (Snap) -PassThru | Where-Object { $_.SideIndicator -eq '=>' }) -join ' '))
$lines2 = Get-Content $ev
Write-Output ("evidence 新增行: " + ($lines2.Count - $n2))
$lines2 | Select-Object -Skip $n2
