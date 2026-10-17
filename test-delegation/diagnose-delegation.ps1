<#
.SYNOPSIS
    诊断「双击 .ps1 / .bat 会不会进 Windows Terminal」—— 一句话给出结论与原因。

.DESCRIPTION
    实测（Windows 10 22H2 + WT 1.24）得出的判定规则：

      A. 生效的委托配置只有一处：HKCU\Console\%%Startup
         （HKCU\Console 根下的同名值【不参与决策】，写错也无影响 —— 已实测）
      B. 委托成功的充分条件是【三件事同时成立】：
           1) %%Startup 里的 DelegationConsole/DelegationTerminal 是 WT 真正注册的 COM 类
           2) 系统里当前没有任何 WindowsTerminal.exe 进程
           3) 发起进程不是提权的（高完整性）
         缺任一条 => conhost 回退经典控制台窗口（就是"黑框/cmd 那种"）
      C. 只要 .ps1 的「打开」动作被换成 wt.exe 直连，上述限制全部无关
        （wt.exe 自己管实例复用，多实例照样开终端）

    本脚本只读不写。

.PARAMETER Test
    追加一次真实启动测试（起 pwsh 探针，观察宿主）。

.PARAMETER SkipManifest
    跳过从 Windows Terminal 包清单提取已注册 COM 类（读 WindowsApps 需要权限）。
#>
[CmdletBinding()]
param(
    [switch] $Test,
    [switch] $SkipManifest
)

[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$ErrorActionPreference = 'Continue'

function Section([string]$t) { Write-Output ''; Write-Output "=== $t ===" }

$issues = New-Object System.Collections.ArrayList
function Add-Issue([string]$t) { [void]$issues.Add($t) }

# --- 1. 委托配置（生效位置 vs 根键对照） -------------------------------------
Section '默认终端委托配置'
$startupKey = 'HKCU:\Console\%%Startup'
$rootKey    = 'HKCU:\Console'
$sC = $sT = $rC = $rT = $null
if (Test-Path $startupKey) {
    $sC = (Get-ItemProperty $startupKey -Name DelegationConsole  -ErrorAction SilentlyContinue).DelegationConsole
    $sT = (Get-ItemProperty $startupKey -Name DelegationTerminal -ErrorAction SilentlyContinue).DelegationTerminal
}
$rC = (Get-ItemProperty $rootKey -Name DelegationConsole  -ErrorAction SilentlyContinue).DelegationConsole
$rT = (Get-ItemProperty $rootKey -Name DelegationTerminal -ErrorAction SilentlyContinue).DelegationTerminal

Write-Output ("  生效位置 (%%Startup\\DelegationConsole)  : {0}" -f $(if ($sC) { $sC } else { '(缺失)' }))
Write-Output ("  生效位置 (%%Startup\\DelegationTerminal) : {0}" -f $(if ($sT) { $sT } else { '(缺失)' }))
Write-Output ("  对照 (Console\\DelegationConsole)        : {0}   <- 不参与决策" -f $(if ($rC) { $rC } else { '(缺失)' }))
Write-Output ("  对照 (Console\\DelegationTerminal)       : {0}   <- 不参与决策" -f $(if ($rT) { $rT } else { '(缺失)' }))
if (-not $sC -or -not $sT) { Add-Issue '%%Startup 委托值缺失 => 委托不可用' }

# --- 2. WT 包清单里真正注册的委托 COM 类 --------------------------------------
$registered = @()
if (-not $SkipManifest) {
    Section 'Windows Terminal 注册的 COM 服务器类（来自包清单）'
    $candidates = @()
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $base) { continue }
        $wa = Join-Path $base 'WindowsApps'
        if (-not (Test-Path $wa)) { continue }
        $candidates += Get-ChildItem $wa -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like 'Microsoft.WindowsTerminal_*_x64*' } |
            Sort-Object Name -Descending
    }
    $pkg = $candidates | Select-Object -First 1
    if ($pkg) {
        $mf = Join-Path $pkg.FullName 'AppxManifest.xml'
        if (Test-Path $mf) {
            $txt = Get-Content -LiteralPath $mf -Raw
            $registered = [regex]::Matches($txt, '<com:Class\s+Id="([^"]+)"') | ForEach-Object { '{' + $_.Groups[1].Value + '}' }
            Write-Output "  包: $($pkg.Name)"
            $registered | ForEach-Object { Write-Output "    $_" }
        }
    }
    if (-not $registered) {
        Write-Output '  (读不到包清单：需要管理员权限，或用 -SkipManifest 跳过)。'
        Write-Output '  参考：WT 1.24 的委托类为 {2EACA947-7F5F-4CFA-BA87-8F7FBEEFBE69} / {E12CFF52-A866-4C77-9A90-F570A7AA2C6B}'
    }
}
if ($registered.Count -gt 0) {
    $okC = $registered -contains $sC
    $okT = $registered -contains $sT
    Write-Output ("  %%Startup 的 DelegationConsole 是否命中已注册类: {0}" -f $okC)
    Write-Output ("  %%Startup 的 DelegationTerminal 是否命中已注册类: {0}" -f $okT)
    if (-not ($okC -and $okT)) { Add-Issue '%%Startup 的委托 GUID 不是 WT 注册的 COM 类 => 委托不可用' }
}

# --- 3. 当前 WT 实例（委托的硬阻断条件） --------------------------------------
Section '当前 Windows Terminal 实例'
$wtProcs = @(Get-CimInstance Win32_Process -Filter "Name='WindowsTerminal.exe'" -ErrorAction SilentlyContinue)
Write-Output ("  实例数: {0}" -f $wtProcs.Count)
foreach ($p in $wtProcs) { Write-Output ("    pid={0} ppid={1} created={2}" -f $p.ProcessId, $p.ParentProcessId, $p.CreationDate) }
if ($wtProcs.Count -gt 0) { Add-Issue '已有 WT 实例 => 普通权限的委托会失败（回退经典窗口）' }

# --- 4. .ps1 的「打开」动作 ----------------------------------------------------
Section '.ps1 的打开动作'
$openKey = 'HKCU:\Software\Classes\Applications\pwsh.exe\shell\open\command'
$openCmd = if (Test-Path $openKey) { (Get-ItemProperty $openKey -ErrorAction SilentlyContinue).'(default)' } else { $null }
$userChoice = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.ps1\UserChoice' -ErrorAction SilentlyContinue).ProgId
Write-Output ("  .ps1 UserChoice            : {0}" -f $(if ($userChoice) { $userChoice } else { '(未设置)' }))
Write-Output ("  Applications\pwsh.exe open : {0}" -f $(if ($openCmd) { $openCmd } else { '(未设置)' }))
$direct = $openCmd -and ($openCmd -match 'wt\.exe')
Write-Output ("  是否 wt 直连               : {0}" -f $direct)

# --- 5. 结论 -------------------------------------------------------------------
Section '结论'
if ($direct) {
    Write-Output '  双击 .ps1 => Windows Terminal（wt.exe 直连，多实例同样有效）'
}
elseif ($issues.Count -eq 0) {
    Write-Output '  双击 .ps1 => Windows Terminal（走 conhost 默认终端委托）'
    Write-Output '  注意：这是脆弱状态 —— 只要再开任意一个终端（或被别的程序常驻），就会退回经典窗口。'
}
else {
    Write-Output '  双击 .ps1 => 经典控制台窗口（conhost），原因：'
    foreach ($i in $issues) { Write-Output "    - $i" }
    Write-Output '  想稳定进终端：改走 wt 直连 ——  test-delegation\apply-wt-direct.ps1'
}

# --- 6. 可选：真实启动测试 -----------------------------------------------------
if ($Test) {
    Section '实测（起一个普通权限 pwsh 探针）'
    $probe = Join-Path $PSScriptRoot '_diag_probe.ps1'
    $body = @'
$log = Join-Path $PSScriptRoot '_diag_probe.log'
$me = Get-CimInstance Win32_Process -Filter "ProcessId=$PID"
$par = Get-CimInstance Win32_Process -Filter "ProcessId=$($me.ParentProcessId)" -ErrorAction SilentlyContinue
"pid=$PID parent=$($par.Name) WT_SESSION=[$env:WT_SESSION]" | Add-Content -LiteralPath $log -Encoding utf8
Start-Sleep -Seconds 5
'@
    [IO.File]::WriteAllText($probe, $body, [Text.UTF8Encoding]::new($true))
    $log = Join-Path $PSScriptRoot '_diag_probe.log'
    Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
    $wtBefore = @(Get-CimInstance Win32_Process -Filter "Name='WindowsTerminal.exe'" -ErrorAction SilentlyContinue).Count
    # 走 explorer（普通权限）拉起，等价于真实双击；直接用 Start-Process 会继承本会话的提权身份，
    # 而提权请求的委托必定失败，测出来的结论是假的。
    Start-Process explorer.exe -ArgumentList ('"' + $probe + '"')
    Start-Sleep -Seconds 6
    $wtAfter = @(Get-CimInstance Win32_Process -Filter "Name='WindowsTerminal.exe'" -ErrorAction SilentlyContinue).Count
    if (Test-Path -LiteralPath $log) {
        $line = (Get-Content -LiteralPath $log -Raw).Trim()
        Write-Output "  $line"
        if ($line -match 'parent=WindowsTerminal') { Write-Output '  => wt 直连：探针是终端的子进程（WT_SESSION 应为非空）' }
        elseif ($wtAfter -gt $wtBefore) { Write-Output '  => 默认终端委托成功：本次拉起了一个新的 WindowsTerminal.exe' }
        else { Write-Output '  => 经典 conhost 窗口（委托未生效）' }
    }
    else { Write-Output '  未产生探针证据（可能被安全策略拦截）' }
    Remove-Item -LiteralPath $probe, $log -ErrorAction SilentlyContinue
}
