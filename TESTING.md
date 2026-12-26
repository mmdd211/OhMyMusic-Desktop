# OhMyMusic Desktop 测试与选型验证

本机已有 Win10 运行证据。对照结果和未覆盖的验收项见下文。

## 阶段 1 本机结果

环境为 Windows 10 22H2 x64（19045），AMD 核显和 RTX 3050 Laptop GPU，PowerShell 7.7、JDK 17、Gradle 9.6.1、Kotlin 2.3.21、Compose Desktop 1.10.3、WebView2 159.0.4402.78。这里的结果来自当前有日常应用运行的电脑，不能视为干净安装或低规格硬件的证据。

| 检查 | 实际结果 |
| --- | --- |
| Compose 构建与窗口 | Kotlin 编译、Java 应用镜像、Win10 启动通过。自动按键完成换色、亮暗主题、打开队列、10,000 项虚拟列表滚动和 WASAPI 播放，窗口截图经人工查看 |
| 暂定性能采样 | 限制 JVM 堆为 256 MiB 的应用镜像为 163,110,554 字节，未计独立 mpv。单轮首个窗口 3.75 秒，空闲私有内存 527–529 MiB，空闲 CPU 约 1.74%，播放与交互后进程树约 618 MiB 私有内存。PresentMon 采到 622 次提交，提交间隔 P95 为 22.55 ms。早一轮的结果差异明显，V2 目标尚未证实 |
| mpv / WASAPI | `v0.42.0-269-gafd386480`，四种合成夹具均进入 WASAPI，观察到首个有效播放位置的等待约 137–381 ms。暂停保持位置，跳到 8 秒后可继续播放，缺文件后恢复。90 秒连续循环抽样 45 次。默认端点的进程音量表在播放时测到非零、暂停后归零。PCM 回环采样本机取到静默，因此未用它作为通过证据 |
| QuickJS / AppContainer | JNI 在 Windows 实跑通过 TypedArray 取片、宿主 API 缺省、8 MiB 内存上限、死循环中断与运行时恢复。独立 .NET 工作进程在零 capability AppContainer 内读到授权文件，无法读私有测试文件或连本地回环，普通对照进程可访问三者。尚未把 QuickJS、宿主代理和其权限全部接入同一进程验证 |
| SMTC | 独立 Win32 顶层窗口发布唯一曲名的系统媒体会话，窗口隐藏后系统会话仍存在，使用目标会话的 `TryPauseAsync` 触发宿主回调。尚未连接实际播放器的队列，也未做物理媒体键和休眠回归 |
| Tauri 对照 | Tauri 2.9.5 和 Rust 1.92.0 的依赖已锁定，前端 JavaScript 语法检查通过。GNU 构建在依赖编译后执行 Tauri 自定义构建程序时返回 `0xc0000005`，未获得可信的界面和性能对照。Windows MSVC 链路是后续验证路径 |

V1 的 Win11 与干净系统、V2 的多轮同条件帧测试、V3 的受控 HTTPS、拔插与 30 分钟运行、V4 的完整 LX 宿主隔离、V5 的真实播放器集成、V6 的安装及五次冷启动、V7 的完整互导都仍未完成。应用镜像中未打包用于验证的第三方 mpv。

### 本机复现

1. 用 `pwsh -NoProfile -File scripts/NewAudioFixtures.ps1` 生成测试文件。mpv 测试构建来自 [20261210 发布](https://github.com/shinchiro/mpv-winbuild-cmake/releases/tag/20261210)，x86_64 压缩包 SHA-256 为 `f91b579ecbbf620c7dcd4de100e5a79589fb5ea224e9d2e95c78c792d5eea63a`。解压至 `.validation/mpv`，含 `mpv.exe`。
2. `pwsh -NoProfile -File scripts/BuildComposeProbe.ps1 -Output .validation/dist-tuned` 构建应用镜像并执行 QuickJS 探针。使用 JDK 17 与仓库内 Gradle Wrapper、指定未使用的输出目录。
3. `pwsh -NoProfile -File scripts/MeasureWindow.ps1 -Executable .validation/dist-tuned/OhMyMusicComposeProbe/OhMyMusicComposeProbe.exe -Name compose-tuned -Interact -PresentMon .validation/presentmon/PresentMon.exe` 运行窗口与帧采样。PresentMon 使用 2.6.1，实时桌面交互期间保持窗口在前台。
4. `pwsh -NoProfile -File scripts/TestMpv.ps1 -RequireSignal` 验证解码、暂停、跳转和进程会话信号。将 NuGet 的 `NAudio.Core` 和 `NAudio.Wasapi` 2.2.1 按包名解压到 `.validation/naudio`。加 `-ContinuousSeconds 90` 可复跑连续抽样。
5. `pwsh -NoProfile -File scripts/TestAppContainer.ps1` 和 `pwsh -NoProfile -File scripts/TestSmtc.ps1` 分别验证 OS 边界及系统会话。后者使用 Windows SDK 的 `Windows.WinMD` facade 与 `Microsoft.Windows.SDK.Contracts` 10.0.19041.1，解压至 `.validation/sdk-metadata`。

## 阶段 1 最小验证

使用相同的本地合法音频夹具、封面、曲目数据、窗口尺寸和动作序列。框架对照使用相同的业务场景与音频后端，播放引擎的对照单独记录。使用本机 Win10 22H2 x64 和另一套 Win11 x64 环境。记录实际 Windows 构建号、显卡驱动、DPI、刷新率、工具版本、依赖来源及运行配置。

| 编号 | 场景与可检验的通过条件 | 证据 |
| --- | --- | --- |
| V1 | 每个主候选在两代 Windows 的干净环境启动。记录 Win10 的应用内玻璃、缩放及轻量材质，跨屏 100% / 150% / 200% DPI 时布局、焦点、文字和鼠标命中正确 | 启动日志、环境信息、同分辨率亮暗截图 |
| V2 | 同一份万首虚拟列表滚动，连续切换封面，展开队列或歌词。每项三轮同长度采样。60 Hz 下帧耗时 P95 以 20 ms 作为初始观察目标，记录高峰、卡顿、GPU 回退和原因 | PresentMon 或等效 ETW 帧数据、截图及录屏 |
| V3 | 本地覆盖 WAV、MP3、FLAC、M4A/AAC。受控流覆盖跳转、断流恢复、快速切歌、坏文件、连续播放、休眠、切换或拔除输出设备。正常连续播放半小时，中断场景按定义恢复或清楚报错 | 引擎状态、进度与真实设备输出，必要时用 WASAPI 回环确认；记录首音与恢复耗时 |
| V4 | 用自编脚本验证初始化、`musicUrl`、Buffer、超时、取消和崩溃回收。用项目夹具验证直接网络与私有文件读取被拒绝，授权请求通过宿主桥成功。检查无账号凭证流向脚本进程 | 受限进程配置、IPC 事件、授权与拒绝记录 |
| V5 | 从真实系统媒体键触发播放、暂停、上下曲，系统媒体卡片和进度与应用一致；关闭窗口到托盘后播放继续，退出后进程释放。两代 Windows 各实测 | SMTC 状态截图、按键与应用事件序列、进程检查 |
| V6 | 干净环境运行自包含或具明确先决条件的 x64 包。运行五次冷启动，统计到可操作的中位数；分别统计空闲和播放期全进程树私有内存、工作集、CPU、GPU，并记录磁盘安装体积和下载体积 | 采样与依赖清单、启动与安装报告 |
| V7 | 用 Android 原生 v1、LX 老格式和新格式作互导与脚本语义基线。对照录音匹配、备份、LX 编码关键输入输出 | 可复现夹具、导入结果、复用代码和改写范围 |

Android 夹具参考 `MusicIdentityTest`、`LibraryBackupCodecTest`、`LibraryImportCodecTest`、`LxEngineTest` 和 `PlaybackFailureSkipsTest`。当前匹配代码把录音版本或有效 ISRC 冲突视为硬拒绝；跨平台自动候选需要充分的标题、歌手与录音证据，时长差异超过 5 秒无法通过该自动判定。用冲突版本和边界时长样本固定基线，避免依赖旧文档的阈值。

- V3 在拔插和换设备后分别核对实际输出、所选设备和当前音频后端。播放进度推进为辅助证据。
- V4 用受控的公网、局域网和回环目标验证脚本的直连限制；私有文件读写使用测试文件。宿主授权请求和 IPC 必须在同一轮正向验证通过。
- V5 检查系统媒体会话在窗口隐藏、重新打开和休眠恢复后的生命周期，以及点击系统进度条能否实际跳转。SMTC 用调用进程所属的顶层窗口验证。

V1、V3、V4、V5 的关键能力及可合法分发依赖属于选型门槛。任何未测试环境或指标保留为未验证；缺少 Win11 或实际设备时将该项保留到真实环境验证。性能观察目标以固定环境记录，不作为跨所有硬件的保证。

## 执行阶段的自动化方案

- 构建用锁定的 Wrapper 或对应框架 CLI；用 PowerShell 管理自测进程、等待就绪、检查退出码及收集日志。Compose 可用 Compose 测试语义覆盖状态和控件，Tauri 或 Electron 可用 Web 驱动覆盖适合的页面行为。真实安装包统一用 Windows UI Automation 尝试定位窗口与控件，缺少可访问节点时补可操作语义并复核。
- Windows Test Runner 收集窗口截图、系统媒体界面、进程树和性能计数器。用分辨率和 DPI 标记证据，真实桌面测试与纯单测分开。截图避开账号信息；日志保留阶段、错误类型、可脱敏的 ID，清除凭证与临时授权地址。
- 单测覆盖曲目匹配、音质、备份与路由状态机；集成测 SQLite 事务、分页和受控断流；E2E 覆盖离线点播、进度推进、持久化、登录状态及换源。需要真实凭证或修改真实账号数据时按用户确认范围执行。
- 发行回归覆盖两代 Windows 的 clean install、升级保留 SQLite、卸载和便携运行。复核 ABI、版本、包内依赖、许可和 SHA-256。性能基线、截图、日志和发行包按同一提交归档。
