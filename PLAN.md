# OhMyMusic Desktop 开发计划

OhMyMusic Desktop 面向希望在 Windows 上使用独立曲库、清晰播放来源与 AuraPlayer 风格播放器的用户。第一款可用版本优先交付本地播放和彩色动态封面界面，随后增加聚合、音源和官方账号。

暂以 Windows 10 22H2 和 Windows 11 x64 为目标。[需求](REQUIREMENTS.md) · [架构提案](ARCHITECTURE.md) · [技术决策](DECISIONS.md) · [测试方案](TESTING.md) · [进度](PROGRESS.md)

## 1. 项目边界

桌面工程位于与 Android 同级的 `OhMyMusic-Desktop/`。用户批准开启验证后，在此初始化独立 Git 仓库，并建立桌面专用的依赖锁定、构建、测试和发布流程。Android 仓库作为只读行为参考；桌面构建只使用自己的源码、工具链和版本化测试数据。优先对齐可观测行为与交换格式，逐个评估可移植的纯 Kotlin 逻辑。复制代码时记录上游提交、路径、许可证和本地改动。

## 2. 源码调研与复用边界

| 项目与核对版本 | 已确认的实现 | 对桌面版的影响 |
| --- | --- | --- |
| AuraPlayer `ec0b257` | `PlayerAppearance.kt`、`PlayerBackground.kt` 使用 Android `RenderEffect`、`RuntimeShader`；底栏材质检查着色器能力 | 继承封面取色、材质层次和动效方向。在 PC 单独实现渲染与性能降级 |
| Aura Workshop `9797049` | `registry.json` 为 schema v1，索引指向 JSON 清单或 ZIP；实查酷狗、Subsonic 与主题清单各有类型与许可。Android 的 `WorkshopCodec` 已校验部分字段并按协议解释 | 可先复用索引与清单结构，按能力接入声明式插件。原生平台连接器、主题渲染和 LX 脚本分别评估 |
| 洛雪桌面 `84b4638` | Electron + Vue；`userApi/renderer/preload.js` 有 IPC、请求与二进制兼容桥；`SettingBackup.vue` 有歌单和全量备份导入、导出 | 以脚本事件、回调、Buffer、备份作为兼容测试依据。隔离边界与桌面播放引擎单独验收 |
| 洛雪移动 `c7ea485` | React Native；`user-api-preload.js` 通过原生桥发送请求与取消事件；备份入口区分新旧歌单类型 | 两端脚本运行时可能要求不同的字节及编码语义。桌面用例先复核 `lx.env`、Buffer 和回调差异，再决定兼容策略 |
| OhMyMusic Android `9dbe38c` | `MusicIdentity.kt` 以平台和原始 ID 标识曲目；`LibraryModels.kt` 实现 `ohmymusic-library` v1；`LxEngine.kt` 用 QuickJS，宿主通过隔离 Service 运行；实际播放走 Media3 | 可移植同曲规则、音质定义、备份编解码及 LX 协议逻辑。播放引擎、会话保管、数据库适配、脚本隔离和窗口 UI 各用桌面实现 |

Android 1.0.3 的历史验收记录包括 465 项单测、同签名覆盖安装后双账号和独立曲库保留，以及上一轮保留原曲身份的实流自动换源。QQ 官方歌曲收藏和歌单写入仍缺少已验证接口，桌面按平台列出真实支持范围。当前调研未重跑 Android 测试。见 Android `PROGRESS.md` 及 `TESTING.md`。

源码入口：[AuraPlayer 播放器背景](https://github.com/ColdP/AuraPlayer/blob/ec0b2574580642b9b44f4a847a0011d44445b5fc/app/src/main/java/btm/m/auraplayer/ui/player/PlayerBackground.kt) · [Aura Workshop 索引](https://github.com/ColdP/Aura-Workshop/blob/9797049333cabd6d833058fb9ec18b43143a041b/registry.json) · [洛雪桌面脚本桥](https://github.com/lyswhut/lx-music-desktop/blob/84b463818107c13933505d937519f3554225f537/src/main/modules/userApi/renderer/preload.js) · [洛雪移动脚本桥](https://github.com/lyswhut/lx-music-mobile/blob/c7ea485b7c4009fb708c043b4003269ddbe1b54f/android/app/src/main/assets/script/user-api-preload.js)

## 3. 技术候选

| 候选 | 适合的部分 | 需要实测的部分 |
| --- | --- | --- |
| Kotlin/JVM + Compose Desktop | 首选验证。可移植现有 Kotlin 业务逻辑，沿用 Compose 状态和交互经验；官方兼容表列出 Windows 10 x64 | Skia 在两代 Windows 的低配 GPU 表现、动态玻璃和多 DPI、运行时体积、SMTC 与音频进程集成 |
| Tauri 2 + React + Rust | 首选对照。WebView2 提供 Web 渲染，系统与业务可以置于 Rust 层 | Windows 10 上 WebView2 的版本和安装前提、毛玻璃动态重绘、Kotlin 逻辑移植代价、IPC 与播放集成 |
| Electron + Vue 或 React | 参考洛雪桌面的生态、开发经验和现成的 Web 动效能力 | 固定 Chromium 版本在 Win10 的支持周期、打包体积和总内存、媒体键及受限脚本进程 |
| .NET + WPF | Windows 原生互操作对照，可比较托盘、热键、媒体会话与安装体验 | 动态玻璃和 GPU 渲染是否达标、界面及 Kotlin 逻辑移植量 |

首轮验证以 **Compose Desktop + 独立 mpv 进程** 为候选组合。mpv 支持 Windows 命名管道 JSON IPC，适合作为可替换的播放后端；同时验证 WASAPI 设备切换和最终分发构建的许可。若部署、设备切换或维护成本达不到要求，用相同用例比较 libVLC 或 Windows Media Foundation。已在本机缓存确认 QuickJS-KT JVM 1.1.0 包含 Windows x64 DLL，运行、资源限制及系统隔离仍需实测。

参考：[Compose 兼容表](https://www.jetbrains.com/help/kotlin-multiplatform-dev/compose-compatibility-and-versioning.html) · [Tauri 系统前提](https://v2.tauri.app/start/prerequisites/) · [mpv JSON IPC](https://mpv.io/manual/stable/#json-ipc)

## 4. 选型验证与通过条件

本机 Win10 22H2 可作首轮环境，发布还需要 Win11 x64 和干净用户环境。固定源提交、工具链、Windows 构建号、GPU 与驱动、屏幕刷新率、DPI 及测试数据。候选使用同样的匿名合成曲目数据、封面和授权音频，记录原始结果与复现步骤。

| 验证项 | 最小演示与验收依据 |
| --- | --- |
| 渲染与交互 | 同一窗口包含侧栏、虚拟化歌单、底栏、动态封面取色和相同层次的玻璃。测试 1080p 60 Hz 滚动、连续换封面、亮暗主题、125% 至 200% DPI 及跨显示器移动。记录帧耗时 P50/P95、掉帧和 CPU/GPU 使用率。Win10 用应用内模糊和半透明层，低配或 GPU 不可用时可切换轻量材质 |
| 播放 | 本地 WAV、MP3、FLAC、M4A/AAC，受控 HTTPS 断流与恢复，循环、快速切歌、跳转、设备拔插、指定输出和后台连续播放。以播放位置推进和实际输出为准，记录启动、跳转、恢复耗时和异常事件 |
| LX 隔离 | 用无害脚本实测初始化、`musicUrl`、Buffer、超时、取消与崩溃回收。验证受限进程对私有测试文件和直接网络的访问被拒绝，授权 HTTP 只经宿主代理。进程隔离验证通过后再开放用户导入 |
| Windows 系统能力 | 实测 SMTC 曲目信息、封面、进度和媒体键回调，托盘保活、快捷键冲突反馈及休眠恢复。在 Win10、Win11 分别记录系统层表现 |
| 分发与资源 | 在干净系统用 x64 构建验证安装、启动和卸载。记录首次启动、三次冷启动中位数、空闲及播放时整棵进程树的内存、打包和安装体积，同时列出 JRE、WebView2、播放引擎等先决条件 |
| 可移植性 | 用 Android 导出的脱敏备份和录音匹配用例测试读写。分别记录实际可复用逻辑、需要改写的适配层、原生依赖和剩余工作 |

Win10 与 Win11 的可运行性、连续播放、受限脚本、SMTC 和可分发依赖属于选型门槛。通过后再按帧耗时、资源、维护成本与复用情况决定框架。Compose 与 Tauri 先对照相同的界面任务；Electron 或 WPF 用于复查两条主路线未解决的部署、表现或系统集成问题。正式开发以记录实测证据后的选型确认作为入口。

## 5. 桌面模块与数据约定

- `core` 保存曲目身份、录音匹配、音质、播放策略与备份契约。平台原曲 ID、候选录音 ID 和实际播放线路分别建模。自动选择只接受无歧义的高可信录音或用户已确认的候选，换源保持队列、收藏、历史与当前进度的原曲语义。
- `library` 管理桌面 SQLite 的曲目、收藏、有序歌单、书签和历史。导入预览、事务写入、重复导入及迁移回滚均有用例。位于旧设备的本地文件允许保留资料并重新定位。围绕 `ohmymusic-library` v1 和洛雪新旧 `.lxmc` 建立互导夹具，核对顺序、ID、去重、损坏输入和大小限制。账号凭证、源授权和临时播放 URL 由各自模块保管。
- `playback` 持有队列和播放状态。播放协调器负责线路、失败恢复及权益判断，播放引擎负责解码、输出与状态事件。诊断区分目录、脚本、授权、取流连接和解码失败，独立标示实际来源、请求音质和引擎实测格式。
- `sources` 管理脚本版本、启停、优先级、逐源授权、更新回退和诊断。候选方案是 QuickJS 子进程配合 Windows 受限身份及资源限制，宿主以窄 IPC 提供按源授权的网络请求并校验重定向目标。目录及账号适配拥有各自网络会话，官方账号的凭证留在对应客户端，由 Windows 凭证存储保护。播放能力以每条线路的已验证授权为准。
- `providers` 首批接入网易云、QQ 和本地；聚合客户端使用匿名目录。平台能力表明确读、写、播放和授权状态。预留酷狗、酷我、咪咕、波点、汽水与 Workshop；Workshop 先验证索引、清单和明确授权的声明式类型，再逐一评估原生连接器和资源包。
- `desktop-ui` 和 `windows` 分别负责桌面交互、系统适配。可缩放布局用侧栏、中部浏览、可收纳右栏和固定播放栏，另外制作全屏播放器及迷你窗口。交互覆盖鼠标、右键、键盘和焦点回退。同步服务器延后评估，首版以文件互导交付。

模块名随选型落地，先按职责分包，接口稳定后再按构建或分发需要拆模块。

## 6. 分阶段交付

| 阶段与前置依赖 | 代码、交付与实际验收 | 文档及提交 |
| --- | --- | --- |
| 1 · 用户批准验证范围 | 初始化独立 Git。锁定候选工具链，编写渲染、播放、受限脚本和 SMTC 最小程序，记录 Win10、Win11 构建运行、截图、失败场景和性能。呈交候选矩阵、风险、分发依赖与最终选型建议 | 更新架构提案、决策、验证记录和进度，提交可复现验证代码 |
| 2 · 最终技术路线获批 | 将验证过的渲染、播放后端接入首款本地播放器，交付主窗口、虚拟化曲库、扫描和拖入、持久队列、播放与歌词、收藏和歌单、备份。构建后从窗口实际导入并播放合法本地音频，检查亮暗截图、跳转、重启持久化、坏文件和脱机 | 写启动与测试命令、保存验收索引，提交本地版里程碑 |
| 3 · 本地播放用例及沙箱门槛通过 | 增加聚合推荐首页、网易云与 QQ 目录、搜索及详情，接入脚本、诊断、手动或自动换源。构建后实测多首点播、同曲匹配、快切取消、断流后按位置恢复、线路耗尽后的队列推进 | 记录目录和音源能力、脚本权限及协议快照，提交聚合和换源里程碑 |
| 4 · 平台目录与曲库迁移基线稳定 | 按平台授权实装登录、会话维护、浏览、歌单复制及已验证的写后回读；实测洛雪迁移和 Android → Windows → Android。覆盖退出、切换账号、不完整分页、重复备份与事务失败；用户批准后才接触真实敏感账号 | 记录官方功能实测及待接能力，提交账号和互导里程碑 |
| 5 · 核心能力回归通过 | 完善托盘、后台、全局快捷键、SMTC、桌面歌词、迷你播放器、设备切换、批量管理、多屏和 DPI、自定义下载及缓存、可选开机启动。实测两代 Windows 的安装、启动、升级、卸载和便携运行。交付 x64 软件、源码、构建说明和测试报告 | 更新许可、功能清单、风险和重现命令，提交发布候选 |

各阶段的常规修复与迭代独立推进。以构建、窗口和真实播放证据验收，小步提交，维护七份交接文档。分发前核对 AuraPlayer、洛雪、Workshop、播放器、字体和美术资源的许可，维护第三方清单和 `NOTICE`。

## 验证授权与选型

已批准阶段 1，按 Compose Desktop + mpv 为首选、Tauri 为对照验证。当前可复现结果与未通过门槛见 [TESTING.md](TESTING.md#阶段-1-本机结果)。正式产品开发仍以最终框架和整体架构确认作为阶段 2 的入口。
