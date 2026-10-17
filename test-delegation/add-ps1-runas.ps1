<#
.SYNOPSIS
    给 .ps1 的右键菜单补上「以管理员身份运行」（补齐缺失的 runas 动词）。

.DESCRIPTION
    背景（本机实测）：
      .ps1 的关联 ProgId 是 Applications\pwsh.exe，而它默认只有 open 动词。
      没有 runas 动词时：
        - 右键菜单里没有「以管理员身份运行」；
        - 用 RunAs 调用 .ps1 会**静默失败** —— 实测返回一个 cmd 进程、1 秒内退出、
          脚本根本不执行、也不报错（很难查）。
      补齐 runas 动词后，右键出现带 UAC 盾牌的「以管理员身份运行」，
      实测 start 到的是 pwsh 进程且脚本内 elevated=True。

    写 HKCU，只影响当前用户。用 -Rollback 完整还原。

    注意：动词加在**当前 .ps1 关联所指向的 ProgId** 上。若以后把 .ps1 关联改成别的程序，
    需把动词加到新 ProgId 上（或改用 SystemFileAssociations\.ps1）。

.PARAMETER Rollback
    删除该 runas 动词（右键项随之消失）。

.PARAMETER WhatIf
    只显示将写入的内容，不动注册表。

.PARAMETER Test
    部署后用探针实测一次（会弹一个提权窗口，约 5 秒）。
#>
[CmdletBinding()]
param(
    [switch] $Rollback,
    [switch] $WhatIf,
    [switch] $Test
)

[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$ErrorActionPreference = 'Stop'

$progId = 'Applications\pwsh.exe'
$key = "HKCU:\Software\Classes\$progId\shell\runas"
$cmdKey = "$key\command"
$menuName = '以管理员身份运行'

# 目标解释器：优先 PowerShell 7（PATH / 默认安装位），回退 Windows PowerShell 5.1
$pwshExe = $null
$c = Get-Command pwsh -ErrorAction SilentlyContinue
if ($c) { $pwshExe = $c.Source }
if (-not $pwshExe) {
    $guess = Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'
    if (Test-Path -LiteralPath $guess) { $pwshExe = $guess }
}
if (-not $pwshExe) {
    $winps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (Test-Path -LiteralPath $winps) { $pwshExe = $winps }
}
if (-not $pwshExe) { Write-Error '找不到任何 PowerShell 解释器'; exit 1 }

if ($Rollback) {
    if (Test-Path $key) {
        if ($WhatIf) { Write-Output "[WhatIf] 将删除注册表键: $key" }
        else { Remove-Item -Path $key -Recurse -Force; Write-Output "已删除: $key" }
    }
    else { Write-Output "不存在，无需回滚: $key" }
    if (-not $WhatIf) {
        $verbs = @(Get-ChildItem "HKCU:\Software\Classes\$progId\shell" -ErrorAction SilentlyContinue | ForEach-Object { $_.PSChildName })
        Write-Output ("$progId 现有动词: " + ($verbs -join ', '))
    }
    exit 0
}

$command = '"' + $pwshExe + '" -ExecutionPolicy Bypass -File "%1"'

Write-Output "解释器  : $pwshExe"
Write-Output "目标键  : $key"
Write-Output "菜单名  : $menuName  (附带 UAC 盾牌 HasLUAShield)"
Write-Output "命令    : $command"

if ($WhatIf) { Write-Output '[WhatIf] 未写注册表。'; exit 0 }

New-Item -Path $cmdKey -Force | Out-Null
Set-ItemProperty -Path $key -Name '(default)' -Value $menuName
New-ItemProperty -Path $key -Name 'HasLUAShield' -Value '' -PropertyType String -Force | Out-Null
Set-ItemProperty -Path $cmdKey -Name '(default)' -Value $command

Write-Output ''
Write-Output '=== 读回验证 ==='
reg query "HKCU\Software\Classes\$progId\shell\runas" /ve
reg query "HKCU\Software\Classes\$progId\shell\runas\command" /ve
$verbs = @(Get-ChildItem "HKCU:\Software\Classes\$progId\shell" -ErrorAction SilentlyContinue | ForEach-Object { $_.PSChildName })
Write-Output ("$progId 现有动词: " + ($verbs -join ', '))

if ($Test) {
    Write-Output ''
    Write-Output '=== 实测（等价于右键「以管理员身份运行」）==='
    $probe = Join-Path $PSScriptRoot '_runas_probe.ps1'
    $log = Join-Path $PSScriptRoot '_runas_probe.log'
    $body = @'
$l = Join-Path $PSScriptRoot '_runas_probe.log'
$e = (New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
"elevated=$e pid=$PID at=$(Get-Date -Format HH:mm:ss)" | Add-Content -LiteralPath $l -Encoding utf8
Start-Sleep -Seconds 4
'@
    [IO.File]::WriteAllText($probe, $body, [Text.UTF8Encoding]::new($true))
    Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
    $p = Start-Process -FilePath $probe -Verb RunAs -PassThru
    Start-Sleep -Seconds 5
    if (Test-Path -LiteralPath $log) {
        Get-Content -LiteralPath $log | ForEach-Object { Write-Output "  $_" }
        Write-Output '  => runas 动词生效：脚本被执行且已提权'
    }
    else { Write-Output '  => 未产生证据：动词可能未生效，请重试或检查注册表' }
    Remove-Item -LiteralPath $probe, $log -ErrorAction SilentlyContinue
}

Write-Output ''
Write-Output "回滚: pwsh -NoProfile -File $($MyInvocation.MyCommand.Path) -Rollback"
