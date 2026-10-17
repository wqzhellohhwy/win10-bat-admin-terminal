<#
.SYNOPSIS
    让 .ps1 的「打开」动作直接经 wt.exe 启动 —— 已有任意数量 WT 实例时照样开出终端窗口。

.DESCRIPTION
    为什么需要这个脚本（实测依据，Windows 10 22H2 / WT 1.24）：

    conhost 的「默认终端委托」有两条硬限制，都不可配置修复：
      1) 请求进程为高完整性（提权）时，委托一律失败；
      2) 只要系统里已存在任意一个 WindowsTerminal.exe 进程，委托失败
         （不再拉起 WindowsTerminal.exe -Embedding，直接回退经典 conhost 窗口）。
    因此「双击 .ps1 进终端」这件事本身是脆弱的：一旦你开了/常驻了任何终端，它就失效。

    本脚本绕开委托机制：把 .ps1 当前关联的 ProgId（Applications\pwsh.exe）的 open 命令
    改成 wt.exe 直连。wt.exe 自己管理实例复用（-w -1 = 强制新窗口），
    所以无论已经开了多少个终端，都稳定开在 Windows Terminal 里。

    与 apply-plan1.ps1 的分工：
      apply-plan1.ps1      -> .bat/.cmd 的 runas（管理员运行）直连 wt.exe   [HKLM]
      本脚本               -> .ps1 的 open（双击）直连 wt.exe               [HKCU]

    副作用（务必知悉）：
      该 ProgId 的所有「打开」调用都会经由 Windows Terminal；不只是双击 .ps1。
      只写 HKCU，仅影响当前用户，可用 -Rollback 完整还原。

.PARAMETER Rollback
    还原为原命令（首次部署时会自动导出 .reg 备份到仓库根目录）。

.PARAMETER WhatIf
    只显示将要写入的内容与备份路径，不写注册表。
#>
[CmdletBinding()]
param(
    [switch] $Rollback,
    [switch] $WhatIf
)

[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$ErrorActionPreference = 'Stop'

$root = Split-Path $PSScriptRoot -Parent
$key  = 'HKCU:\Software\Classes\Applications\pwsh.exe\shell\open\command'
$backupFile = Join-Path $root 'pwsh-open-command-backup.reg'

# --- 解析依赖路径（不硬编码） ------------------------------------------------
$wt = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\wt.exe'
$pwshCmd = Get-Command pwsh -ErrorAction SilentlyContinue
$pwshPath = if ($pwshCmd) { $pwshCmd.Source } else { $null }

if (-not (Test-Path -LiteralPath $wt)) {
    Write-Error "未找到 wt.exe：$wt  （请先从 Microsoft Store 安装 Windows Terminal）"
    exit 1
}
if (-not $pwshPath) {
    Write-Error "未找到 pwsh.exe（PowerShell 7）。本方案需要一个明确的目标解释器。"
    exit 1
}

$prev = $null
if (Test-Path $key) {
    $prev = (Get-ItemProperty -Path $key -ErrorAction SilentlyContinue).'(default)'
}

if ($Rollback) {
    if (-not (Test-Path $key)) { Write-Output "键不存在，无需还原：$key"; exit 0 }
    if (Test-Path -LiteralPath $backupFile) {
        Write-Output "从备份还原：$backupFile"
        & reg import $backupFile | Out-Null
    }
    else {
        # 无备份：还原为 pwsh 的原生形态
        $default = '"' + $pwshPath + '" "%1"'
        if ($WhatIf) { Write-Output "[WhatIf] 将写入: $default" }
        else { Set-ItemProperty -Path $key -Name '(default)' -Value $default -Type String }
    }
    if (-not $WhatIf) {
        Write-Output "还原后: $((Get-ItemProperty -Path $key).'(default)')"
    }
    exit 0
}

$new = '"' + $wt + '" -w -1 "' + $pwshPath + '" -NoProfile -ExecutionPolicy Bypass -File "%1"'

Write-Output "wt.exe   : $wt"
Write-Output "pwsh.exe : $pwshPath"
Write-Output "目标键   : $key"
Write-Output "原值     : $(if ($prev) { $prev } else { '(不存在)' })"
Write-Output "新值     : $new"

if ($WhatIf) {
    Write-Output "[WhatIf] 不写注册表。首次部署会导出备份到: $backupFile"
    exit 0
}

$regKeyPath = 'HKEY_CURRENT_USER\Software\Classes\Applications\pwsh.exe\shell\open\command'
if (-not (Test-Path -LiteralPath $backupFile)) {
    if ($prev) {
        # 自己构造 .reg（UTF-16LE + BOM）：
        # reg.exe 的 export 不认 HKCU/HKLM 简写，必须完整 hive 名；这里直接写值，最可靠。
        $esc = $prev -replace '\\', '\\' -replace '"', '\"'
        $txt = "Windows Registry Editor Version 5.00`r`n`r`n[$regKeyPath]`r`n@=`"$esc`"`r`n"
        [IO.File]::WriteAllText($backupFile, $txt, [Text.UnicodeEncoding]::new($false, $true))
        if (Test-Path -LiteralPath $backupFile) {
            Write-Output "已导出备份: $backupFile"
        }
        else {
            Write-Error "备份写入失败: $backupFile —— 已中止，未改注册表"
            exit 1
        }
    }
    else {
        [IO.File]::WriteAllText($backupFile, "Windows Registry Editor Version 5.00`r`n`r`n; 部署前该键不存在，回滚请删除它`r`n",
            [Text.UTF8Encoding]::new($false))
        Write-Output "部署前该键不存在；已写占位备份（回滚将改为写入 pwsh 原生命令）: $backupFile"
    }
}

if (-not (Test-Path $key)) { $null = New-Item -Path $key -Force }
Set-ItemProperty -Path $key -Name '(default)' -Value $new -Type String

Write-Output ''
Write-Output '=== 读回验证 ==='
reg query 'HKCU\Software\Classes\Applications\pwsh.exe\shell\open\command' /ve

Write-Output ''
Write-Output '=== 实测（验证「已有 WT 实例时仍开终端」）==='
$before = @(Get-Process WindowsTerminal -ErrorAction SilentlyContinue).Count
Write-Output "当前 WT 实例数: $before"
$tmp = Join-Path $PSScriptRoot 'evidence.txt'
$probe = Join-Path $PSScriptRoot 'wt-direct-probe.ps1'
$probeBody = @'
$out = Join-Path $PSScriptRoot 'evidence.txt'
"probe pid=$PID parent=$((Get-CimInstance Win32_Process -Filter "ProcessId=$PID").ParentProcessId) WT_SESSION=[$env:WT_SESSION] at=$(Get-Date -Format HH:mm:ss)" |
    Add-Content -LiteralPath $out -Encoding utf8
Start-Sleep -Seconds 4
'@
[IO.File]::WriteAllText($probe, $probeBody, [Text.UTF8Encoding]::new($true))
Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
Start-Process -FilePath $probe
Start-Sleep -Seconds 6
if (Test-Path -LiteralPath $tmp) {
    Get-Content -LiteralPath $tmp | ForEach-Object { Write-Output "  证据: $_" }
    Write-Output '  判定: 探针父进程为 WindowsTerminal.exe 且 WT_SESSION 非空 => 走了 wt 直连（终端）'
}
else {
    Write-Output '  证据: 未产生，请重试一次（首次改关联后 Explorer/ShellExecute 可能有缓存）'
}
Remove-Item -LiteralPath $probe -ErrorAction SilentlyContinue
Write-Output ''
Write-Output "回滚: pwsh -NoProfile -File $($MyInvocation.MyCommand.Path) -Rollback"
