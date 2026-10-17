# Win10 管理员运行 Bat/Cmd 直达 Windows Terminal

在 Windows 10 22H2 上，右键 **"以管理员身份运行"** `.bat` / `.cmd` 时强制绑定经典 cmd 黑框（conhost），而普通权限运行却进入 Windows Terminal。本项目提供**根因级修复方案**：通过注册表 runas 动词直连 `wt.exe`，使管理员运行的批处理直接显示在管理员版 Windows Terminal 中——无中转脚本、无 cmd 闪窗、含空格路径安全。

> **另有一个独立但相关的场景**：让**双击 `.ps1`** 也稳定进终端。
> 这件事**不能靠"默认终端委托"**（它的成立条件脆弱，见下文实测矩阵）。
> 本项目提供 `test-delegation/apply-wt-direct.ps1`，改用 wt.exe 直连，多实例下同样有效。

## 项目背景

### 问题现象

| 场景 | 实际行为（本机实测） | 是否可修复 |
|---|---|---|
| 右键 → 以管理员身份运行 `.bat` / `.cmd` | 经典 cmd 黑框 | ✅ 本项目方案修复为管理员版终端 |
| 双击 `.bat` / `.cmd`（普通权限） | **取决于系统里当前有没有已存在的 WT 实例**：没有 → 进终端；有 → 经典黑框 | ✅ 可改用 wt 直连（见 `apply-wt-direct.ps1` 思路） |
| 双击 `.ps1`（普通权限） | 同上：没有已存在的 WT 实例 → 进终端；有 → 经典 pwsh 窗口 | ✅ `apply-wt-direct.ps1` |

### 根因链（全部经本机实测验证）

1. **默认终端委托的配置位置与生效规则**
   - 真正生效的位置**只有一处**：`HKCU\Console\%%Startup` 的 `DelegationConsole` / `DelegationTerminal`。
   - `HKCU\Console`（根）下的同名值**不参与决策**。实测：把根下这两个值删掉、或写成无效 GUID，结果都不变（照样能进终端）。
   - 值必须是 Windows Terminal 包清单里注册的 COM 类。WT 1.24 为：
     `{2EACA947-7F5F-4CFA-BA87-8F7FBEEFBE69}`（console）与 `{E12CFF52-A866-4C77-9A90-F570A7AA2C6B}`（terminal）。
     写成其他 GUID（例如 `{574e775e-4f2a-5b96-ac1e-5d41440e5ad2}`——那属于 WT 的 *profile* GUID 命名空间，不是委托类）→ 委托直接失败。
   - 这两个值通常由 Windows Terminal 自己正确写入，**正常无需手工补写**；手工补写请认准上面对应的两个 GUID。
2. **提权（高完整性）请求一律不委托**
   实测：提权 pwsh + 无任何 WT 实例 → 仍得到经典窗口（`管理员: …\pwsh.exe`）。
   与官方 issue [microsoft/terminal#15546](https://github.com/microsoft/terminal/issues/15546)（标记 Duplicate，未修复）一致。
3. **只要系统里已存在任意一个 `WindowsTerminal.exe` 进程，普通权限的委托也失败**（关键，容易踩）
   实测差异（同一探针、同一配置，只差"有没有已存在的实例"）：

   | 已存在的 WT 实例 | 委托链实际发生了什么 | 窗口 |
   |---|---|---|
   | 无 | 激活 `OpenConsole.exe -Embedding` **和** `WindowsTerminal.exe -Embedding`（父进程均为 `svchost.exe`，DCOM 激活） | **Windows Terminal** |
   | 有 | 只激活 `OpenConsole.exe -Embedding`，**不再激活 `WindowsTerminal.exe -Embedding`** | **经典 conhost 窗口** |

   推论：**任何"终端常驻"方案都会永久废掉默认终端委托**（含本项目下方的"可选常驻管理员实例"）。
4. **`.cmd` 文件关联劫持风险**
   ShellExecute 直接执行 `.cmd` 中转文件时走文件关联；若关联被第三方编辑器（如 Notepad++）劫持，脚本会被编辑器打开而非运行——这否决了"中转脚本"路线，最终采用 wt.exe 直连（`.exe` 不经文件关联，天然免疫）。

### 实测矩阵（判定规则的原始依据）

| # | `%%Startup` 值 | 根键 `Console\` 值 | WT 实例 | 请求身份 | 结果 |
|---|---|---|---|---|---|
| A | 正确 | **无效 GUID** | 无 | 普通 | **终端** |
| A2 | 正确 | **不存在** | 无 | 普通 | **终端** |
| A3 | **无效 GUID** | 正确 | 无 | 普通 | **经典窗口** |
| B | 正确 | 正确 | 无 | **提权** | **经典窗口** |
| C | 正确 | 正确 | **有** | 普通 | **经典窗口** |
| D | 正确 | 正确 | 无 | 普通 | **终端** |

结论三条：
- **生效位置是 `%%Startup`，根键值无关**（A / A2 / A3 对照）
- **提权请求不委托**（B）
- **有已存在实例即失效**（C）

### 方案演进

| 方案 | 内容 | 结论 |
|---|---|---|
| 中转脚本（已废弃） | runas → `%ComSpec% /c call 脚本` → `wt.exe -d "%~dp1." cmd /c "%~f1"` | 可用但产生 cmd 一闪、依赖脚本文件 |
| **wt.exe 直连（最终）** | runas 动词直接 = `"…\WindowsApps\wt.exe" cmd /c "%1"` | 无中转、无闪窗、注册表单点部署 |
| **wt 直连（`.ps1` 场景）** | `Applications\pwsh.exe` 的 open 命令 = `"…\wt.exe" -w -1 "…\pwsh.exe" -NoProfile -ExecutionPolicy Bypass -File "%1"` | 多实例下照样进终端；见 `apply-wt-direct.ps1` |

## 核心功能

- **runas 动词直连**：`batfile` / `cmdfile` 两个 `shell\runas\command` 直接指向 `wt.exe cmd /c "%1"`（.exe 不经文件关联，天然免疫关联劫持）
- **自动提升**：依赖 Windows Terminal `profiles.defaults.elevate: true`（settings.json），配合 UAC 从不通知（`ConsentPromptBehaviorAdmin=0`）实现无感自动提权
- **含空格路径安全**：`cmd /c "%1"` 引号传递经含空格路径实测验证
- **一键部署 / 回滚**：部署脚本 + 注册表备份（.reg）
- **诊断脚本**：`diagnose-delegation.ps1` 一句话告知"你的双击会不会进终端、为什么"
- **`.ps1` 双击进终端**：`apply-wt-direct.ps1` 绕开脆弱的委托机制，多实例下稳定生效
- **批处理运行后自动收尾**：bat 执行完标签关闭、WT 无进程残留

## 技术栈

- Windows 10 22H2 及以上（委托机制前提：2023-05-23 的 KB5026435，OS build ≥ 19045.3031）
- Windows Terminal 1.24+（Store 版，`elevate` profile 机制）
- PowerShell 7（pwsh，脚本/测试）、cmd/bat（测试载体）
- 注册表：`HKLM\SOFTWARE\Classes\batfile|cmdfile\shell\runas\command`、`HKCU\Console\%%Startup`、`HKCU\Software\Classes\Applications\pwsh.exe\shell\open\command`
- Windows 任务计划程序（schtasks，仅用于可选常驻方案）

## 快速开始

### 场景一：管理员运行 .bat / .cmd 直达终端（管理员 PowerShell）

```powershell
# 1. 确认前置条件
#    - Windows Terminal settings.json 含 "elevate": true（profiles.defaults）
#    - UAC 为"从不通知"（ConsentPromptBehaviorAdmin=0），否则每次提权会弹确认框

# 2. 写入注册表（脚本已含导出备份）
pwsh -NoProfile -File .\test-delegation\apply-plan1.ps1

# 3. 读回验证
reg query "HKLM\SOFTWARE\Classes\batfile\shell\runas\command" /ve
reg query "HKLM\SOFTWARE\Classes\cmdfile\shell\runas\command" /ve
# 期望值: "%LOCALAPPDATA%\Microsoft\WindowsApps\wt.exe" cmd /c "%1"（脚本自动解析实际路径）

# 4. 实测：右键任意 .bat → 以管理员身份运行 → 应直接弹出管理员版 Windows Terminal
```

### 场景二：双击 .ps1 稳定进终端（当前用户，无需管理员）

```powershell
# 0. 先诊断（只读）：看当前会走委托还是直连、能不能稳
pwsh -NoProfile -File .\test-delegation\diagnose-delegation.ps1 -Test

# 1. 部署（自动导出备份 + 部署后自测）
pwsh -NoProfile -File .\test-delegation\apply-wt-direct.ps1

# 2. 回滚
pwsh -NoProfile -File .\test-delegation\apply-wt-direct.ps1 -Rollback
```

> 副作用：该 ProgId 的**所有**「打开」调用都会经由 Windows Terminal（不只是双击 `.ps1`）。
> 只写 `HKCU`，仅影响当前用户，可完整回滚。

### 场景三：给 .ps1 的右键菜单加「以管理员身份运行」（当前用户，无需管理员）

```powershell
# 部署（写 HKCU 的 runas 动词；-Test 会弹一次提权窗口做实测）
pwsh -NoProfile -File .\test-delegation\add-ps1-runas.ps1 -Test

# 回滚（右键项随之消失）
pwsh -NoProfile -File .\test-delegation\add-ps1-runas.ps1 -Rollback
```

背景：`.ps1` 的关联 ProgId 是 `Applications\pwsh.exe`，它**默认只有 `open` 动词**。
缺 `runas` 动词时，用 RunAs 调用 `.ps1` 会**静默失败**——实测返回一个 `cmd` 进程、1 秒内退出、
脚本既不执行也不报错（极难排查），右键菜单里也没有这一项。
补齐后右键出现带 UAC 盾牌的「以管理员身份运行」，实测脚本被执行且内部 `elevated=True`。

注意两点：

- 动词加在**当前 `.ps1` 关联所指向的 ProgId** 上。若以后把 `.ps1` 关联改成别的程序，
  需要把动词加到新 ProgId（或改用 `SystemFileAssociations\.ps1`）。
- 提权启动的进程**工作目录不是脚本目录**，脚本内请自行 `Set-Location $PSScriptRoot`。

### 回滚（场景一）

双击导入任一备份 .reg 即可还原对应状态：

| 备份文件 | 还原目标 |
|---|---|
| `batfile-runas-pre-wt-backup.reg` | batfile runas 部署前状态（部署脚本每次自动生成） |
| `cmdfile-runas-pre-wt-backup.reg` | cmdfile runas 部署前状态（部署脚本每次自动生成） |
| `HKCU-Console-backup-20260816.reg` | 早期 HKCU\Console 全键快照（**注**：其中 `%%Startup` 已含正确委托值，见下） |

> 说明：`HKCU-Console-backup-20260816.reg` 展示了一个重要事实——**部署前 `%%Startup` 里就已经有正确的委托值**，
> 而 `HKCU\Console` 根下当时没有任何 Delegation 值。也就是说，"委托未启用"这一前提并不成立，
> 根下补写的值也不会生效（实测矩阵 A / A2 / A3）。
>
> 仓库内其余 `*-backup-20260816.reg` 为开发过程的历史状态备份，仅存档保留。

## 使用方法与验证

### 委托机制检测（判断某控制台是否进 WT）

```powershell
# 启动前后快照对比：新增 WindowsTerminal.exe = 委托成功；仅新增 conhost/OpenConsole -Embedding = 委托失败
function Snap { Get-Process conhost,WindowsTerminal,OpenConsole -ErrorAction SilentlyContinue | ForEach-Object { "$($_.ProcessName)|$($_.Id)" } }
$before = Snap
Start-Process explorer.exe -ArgumentList 'C:\path\to\probe.ps1'   # 用 explorer 起 = 等价真实双击（普通权限）
Start-Sleep 6
Compare-Object $before (Snap) -PassThru | Where-Object { $_.SideIndicator -eq '=>' }
```

判定要点：

- 出现 `WindowsTerminal` → 委托成功（窗口是终端）
- 只出现 `conhost` → 委托失败（经典窗口）
- 只出现 `OpenConsole ... -Embedding` 而没有 `WindowsTerminal` → **正是"已有实例阻断委托"的特征**

> 注意：**用 `Start-Process` 直接起探针会继承调用方的提权身份**，而提权请求的委托必定失败，
> 测出来的结论是假的。务必用 `explorer.exe` 或真实双击。

### 链路模拟测试（ShellExecute 等价，无 GUI）

```powershell
pwsh -NoProfile -File .\test-delegation\test-plan1.ps1   # 无空格 + 含空格路径双用例
pwsh -NoProfile -File .\test-delegation\test-reuse.ps1   # 常驻实例复用计时（可选）
pwsh -NoProfile -File .\test-delegation\diagnose-delegation.ps1 -Test   # 诊断 + 实测
```

### 可选：常驻管理员实例（秒开新标签）

> ⚠️ **重要**：Windows Terminal 为"进程=窗口"架构，**不支持无窗口后台常驻**；常驻必然在任务栏保留窗口。
> ⚠️ **更重要**：由根因 3，**任何已存在的 WT 实例都会让"普通权限双击"退回经典窗口**。
> 也就是说"常驻实例"与"依赖默认终端委托"**互斥**——想要常驻，就请用 `apply-wt-direct.ps1`
> 把双击改成 wt 直连，否则你的双击会一直落在经典窗口里。

```powershell
# 启用（开机 10 秒后自动拉起管理员 WT；%LOCALAPPDATA% 由部署脚本 setup-persist.ps1 自动解析）
# 推荐直接运行: pwsh -NoProfile -File .\test-delegation\setup-persist.ps1
# 停用（默认停用）
pwsh -NoProfile -File .\test-delegation\rollback-persist.ps1
```

## 项目结构

```
├── README.md
├── *.reg                              # 注册表备份（*-pre-wt-backup / *-command-backup 由部署脚本动态生成，其余为历史存档）
└── test-delegation/
    ├── apply-plan1.ps1                # 场景一：batfile/cmdfile runas 直连 wt（动态解析 wt 路径 + 导出备份 + 写入 + 读回验证）
    ├── apply-wt-direct.ps1            # 场景二：.ps1 打开动作改 wt 直连（导出备份 + 部署自测 + -Rollback）
    ├── diagnose-delegation.ps1        # 诊断：委托生效位置/GUID 有效性/实例数 → 预测并可选实测（只读）
    ├── add-ps1-runas.ps1              # 场景三：给 .ps1 补 runas 动词（右键「以管理员身份运行」）-Rollback/-WhatIf/-Test
    ├── delegation-test.bat            # 测试载体：写证据文件 + whoami + 保活（%~dp0 相对自身）
    ├── evidence.txt                   # 测试证据日志（含机器信息，不入库）
    ├── test-plan1.ps1                 # 回归测试：无空格/含空格路径双用例（含空格用例自生成）
    ├── test-reuse.ps1                 # 常驻实例复用检测 + 计时
    ├── setup-persist.ps1              # 常驻任务创建（动态解析 wt 路径）与验证
    └── rollback-persist.ps1           # 常驻任务回滚
```

## 委托 vs 直连：怎么选

| 需求 | 走委托 | 走 wt 直连 |
|---|---|---|
| 双击 `.ps1` 进终端 | 仅在"无任何 WT 实例 + 非提权"时成立 | ✅ 始终成立（多实例同样有效） |
| 双击 `.bat`/`.cmd` 进终端 | 同上（脆弱） | 可自行改 `batfile`/`cmdfile` 的 `shell\open\command`（HKLM，影响全机） |
| 管理员运行 `.bat`/`.cmd` 进终端 | ❌ 提权不委托 | ✅ `apply-plan1.ps1` |
| 终端常驻（秒开新窗口/标签） | ❌ 与委托互斥 | ✅ 兼容 |

## 已知限制

- **提升控制台原生委托**为 Windows 10 平台限制，本方案以文件关联直连绕行；升级 Windows 11 可获原生支持
- **已存在任意 WT 实例会阻断普通权限委托**（本仓库实测确认），因此"终端常驻"与"依赖委托"互斥
- **无窗口常驻**不存在：WT 进程生命周期与窗口绑定
- 部署场景一要求 `elevate: true` 与 UAC 从不通知协同，缺任一则出现提权确认弹窗
- **`elevate: true` 的连带效应**：WT 起的每个窗口都是管理员；对"委托"没有帮助（提权请求不委托），
  但对 wt 直连方案无害（wt 会自行并入/新建实例）
- 场景二改的是 ProgId 的 open 动作，属**当前用户全局**行为；批处理的工作目录为 Windows Terminal 默认值
  （非 bat 所在目录），依赖工作目录的脚本请自行 `cd /d %~dp0`
