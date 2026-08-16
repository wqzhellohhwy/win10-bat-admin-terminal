# Win10 管理员运行 Bat/Cmd 直达 Windows Terminal

在 Windows 10 22H2 上，右键 **"以管理员身份运行"** `.bat` / `.cmd` 时强制绑定经典 cmd 黑框（conhost），而普通权限运行却进入 Windows Terminal。本项目提供**根因级修复方案**：通过注册表 runas 动词直连 `wt.exe`，使管理员运行的批处理直接显示在管理员版 Windows Terminal 中——无中转脚本、无 cmd 闪窗、含空格路径安全。

## 项目背景

### 问题现象

| 场景 | 修复前 | 修复后 |
|---|---|---|
| 双击 .bat（普通权限） | Windows Terminal | Windows Terminal |
| 右键 → 以管理员身份运行 .bat | **cmd 黑框** | 管理员版 Windows Terminal |

### 根因链（全部经实测验证）

1. **默认终端委托未启用**：`HKCU\Console\DelegationConsole` / `DelegationTerminal` 缺失，conhost 不委托任何控制台给 Windows Terminal（补写 `{574e775e-4f2a-5b96-ac1e-5d41440e5ad2}` 修复普通权限场景）。
2. **Windows 10 平台限制（不可配置修复）**：conhost 委托机制对 UAC 提升（高完整性）的控制台**不生效**——实测高 IL 启动 cmd 仅产生 conhost、无 WindowsTerminal 进程；仅内置 Administrator 且关闭 Admin Approval Mode 时原生委托生效（官方 issue [microsoft/terminal#15546](https://github.com/microsoft/terminal/issues/15546)，标记 Duplicate 未修复）。与注册表委托值、WT 是否已提升运行均无关。
3. **`.cmd` 文件关联被劫持**：本机 `.cmd` 关联为 Notepad++，ShellExecute 直接执行 `.cmd` 中转文件会被编辑器打开而非运行——这否决了"中转脚本"路线，最终采用 wt.exe 直连。

### 方案演进

| 方案 | 内容 | 结论 |
|---|---|---|
| 中转脚本（已废弃） | runas → `%ComSpec% /c call 脚本` → `wt.exe -d "%~dp1." cmd /c "%~f1"` | 可用但产生 cmd 一闪、依赖脚本文件 |
| **wt.exe 直连（最终）** | runas 动词直接 = `"…\WindowsApps\wt.exe" cmd /c "%1"` | 无中转、无闪窗、注册表单点部署 |

## 核心功能

- **runas 动词直连**：`batfile` / `cmdfile` 两个 `shell\runas\command` 直接指向 `wt.exe cmd /c "%1"`（.exe 不经文件关联，天然免疫关联劫持）
- **自动提升**：依赖 Windows Terminal `profiles.defaults.elevate: true`（settings.json），配合 UAC 从不通知（`ConsentPromptBehaviorAdmin=0`）实现无感自动提权
- **含空格路径安全**：`cmd /c "%1"` 引号传递经含空格路径实测验证
- **一键部署 / 回滚**：部署脚本 + 四份注册表备份（.reg）
- **完整测试脚本族**：委托检测（进程快照对比）、低 IL 对照、ShellExecute 链路模拟、复用检测、含空格回归
- **批处理运行后自动收尾**：bat 执行完标签关闭、WT 无进程残留

## 技术栈

- Windows 10 22H2（build 19045.6456，Home China）
- Windows Terminal 1.24（Store 版，`elevate` profile 机制）
- PowerShell 7（pwsh，脚本/测试）、cmd/bat（测试载体）
- 注册表：`HKLM\SOFTWARE\Classes\batfile|cmdfile\shell\runas\command`
- Windows 任务计划程序（schtasks，仅用于低 IL 对照测试）

## 快速开始

### 部署（管理员 PowerShell）

```powershell
# 1. 确认前置条件
#    - Windows Terminal settings.json 含 "elevate": true（profiles.defaults）
#    - UAC 为"从不通知"（ConsentPromptBehaviorAdmin=0），否则每次提权会弹确认框

# 2. 写入注册表（脚本已含导出备份）
pwsh -NoProfile -File .\test-delegation\apply-plan1.ps1

# 3. 读回验证
reg query "HKLM\SOFTWARE\Classes\batfile\shell\runas\command" /ve
reg query "HKLM\SOFTWARE\Classes\cmdfile\shell\runas\command" /ve
# 期望值: "C:\Users\<用户>\AppData\Local\Microsoft\WindowsApps\wt.exe" cmd /c "%1"

# 4. 实测：右键任意 .bat → 以管理员身份运行 → 应直接弹出管理员版 Windows Terminal
```

### 回滚

双击导入任一备份 .reg 即可还原对应状态：

| 备份文件 | 还原目标 |
|---|---|
| `batfile-runas-backup-20260816.reg` | batfile runas 原始状态（第三方 cmd /C 覆盖版） |
| `cmdfile-runas-backup-20260816.reg` | cmdfile runas 原始状态 |
| `batfile-runas-relay-backup-20260816.reg` | batfile 中转脚本版（已废弃方案的中间态） |
| `cmdfile-runas-relay-backup-20260816.reg` | cmdfile 中转脚本版 |
| `HKCU-Console-backup-20260816.reg` | 默认终端委托值写入前的 HKCU\Console 全键 |

## 使用方法与验证

### 委托机制检测（判断某控制台是否进 WT）

```powershell
# 启动前后快照对比：新增 WindowsTerminal.exe = 委托成功；仅新增 conhost = 委托失败
function Snap { Get-Process conhost,WindowsTerminal,cmd -ErrorAction SilentlyContinue | ForEach-Object { "$($_.ProcessName)|$($_.Id)" } }
$before = Snap
Start-Process cmd.exe -ArgumentList '/c','C:\path\test.bat'   # 高 IL 场景
Start-Sleep 4
Compare-Object $before (Snap) -PassThru | Where-Object { $_.SideIndicator -eq '=>' }
```

### 链路模拟测试（ShellExecute 等价，无 GUI）

```powershell
pwsh -NoProfile -File .\test-delegation\test-plan1.ps1   # 无空格 + 含空格路径双用例
pwsh -NoProfile -File .\test-delegation\test-reuse.ps1   # 常驻实例复用计时（可选）
```

### 可选：常驻管理员实例（秒开新标签）

> 注意：Windows Terminal 为"进程=窗口"架构，**不支持无窗口后台常驻**；常驻必然在任务栏保留窗口，按体验权衡自行决定是否启用。

```powershell
# 启用（开机 10 秒后自动拉起管理员 WT）
schtasks /create /tn "QoderWTPersist" /tr "C:\Users\<用户>\AppData\Local\Microsoft\WindowsApps\wt.exe" /sc onstart /delay 0000:10 /rl HIGHEST /f
# 停用（已默认停用）
pwsh -NoProfile -File .\test-delegation\rollback-persist.ps1
```

## 项目结构

```
├── README.md
├── *.reg                              # 注册表备份（部署前后各状态）
└── test-delegation/
    ├── apply-plan1.ps1                # 方案1部署：备份 + 写入 wt 直连 + 读回验证
    ├── delegation-test.bat            # 测试载体：写证据文件 + whoami + 保活
    ├── evidence.txt                   # 测试证据日志（含机器信息，不入库）
    ├── test-bc.ps1                    # 低IL对照(schtasks LIMITED) + WT提升后委托检测
    ├── test-d*.ps1                    # 委托链路逐环节定位（d~d7）
    ├── test-plan1.ps1                 # 方案1回归：无空格/含空格路径双用例
    ├── test-reuse.ps1                 # 常驻实例复用检测 + 计时
    ├── setup-persist.ps1              # 常驻任务创建与验证
    └── rollback-persist.ps1           # 常驻任务回滚
```

## 已知限制

- **提升控制台原生委托**为 Windows 10 平台限制，本方案以文件关联直连绕行；升级 Windows 11 可获原生支持
- **无窗口常驻**不存在：WT 进程生命周期与窗口绑定
- 部署要求 `elevate: true` 与 UAC 从不通知协同，缺任一则出现提权确认弹窗
- 批处理的工作目录为 Windows Terminal 默认值（非 bat 所在目录），依赖工作目录的脚本请自行 `cd /d %~dp0`
