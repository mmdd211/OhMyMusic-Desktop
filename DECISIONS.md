# OhMyMusic Desktop 技术决策记录

## 已确定的边界

- Windows 桌面项目拥有自己的 Git、构建和数据。Android 仓库用于只读源码分析与交换格式验证。
- 第一款可运行产品先完成本地播放、AuraPlayer 风格的桌面界面和独立曲库。能力扩展顺序见 [PLAN.md](PLAN.md)。
- 最终框架与整体架构需要用户确认。以下候选及评分方法都属于提案。

## 已复核的源码

| 参考快照 | 实查内容与结论 |
| --- | --- |
| AuraPlayer [`ec0b257`](https://github.com/ColdP/AuraPlayer/tree/ec0b2574580642b9b44f4a847a0011d44445b5fc) | 查询远端默认分支并用 Android 仓库已有 Git 对象读取同一提交。`PlayerAppearance.kt` 的 Android RenderEffect 和 `PlayerBackground.kt` 的 RuntimeShader 可提炼出效果与降级行为。`MiniPlayerMaterial.kt` 已有材质能力判断，桌面需要用自己的 GPU 渲染链验证 |
| Aura Workshop [`9797049`](https://github.com/ColdP/Aura-Workshop/tree/9797049333cabd6d833058fb9ec18b43143a041b) | 实读 schema v1 的索引，共 16 项，及酷狗、Subsonic、主题清单。索引能指向 JSON 或资源包。实查样例声明 AGPL-3.0-or-later，客户端 `WorkshopModels.kt` 按协议解析。桌面接入时逐类型验证，逐插件核对许可，索引 `verified` 字段只代表仓库声明 |
| 洛雪桌面 [`84b4638`](https://github.com/lyswhut/lx-music-desktop/tree/84b463818107c13933505d937519f3554225f537) | `package.json` 是 Electron + Vue，`userApi/renderer/preload.js` 经 contextBridge 与 IPC 提供 `lx`、`desktop` 环境和 Buffer 工具。`SettingBackup.vue` 分支覆盖 `defautlList`、`playList_v2` 和 `allData_v2`。参考行为及夹具时按 Apache-2.0 保留归属 |
| 洛雪移动 [`c7ea485`](https://github.com/lyswhut/lx-music-mobile/tree/c7ea485b7c4009fb708c043b4003269ddbe1b54f) | `user-api-preload.js` 有原生请求、取消与二进制转换，备份入口额外接受部分歌单 `playListPart_v2`。脚本的 `lx.env`、Buffer、回调和超时应覆盖桌面与移动分支 |
| OhMyMusic Android [`9dbe38c`](https://github.com/mmdd211/OhMyMusic/tree/9dbe38c2eaa6b376c86646a90f68c24aa70f8cda) | `CatalogDirectory.kt`、`MusicIdentity.kt` 和 `OfficialPlaylistCopy.kt` 是目录、录音匹配及官方歌单复制参考。`SourceRoutingDataSource.kt` 限制重试并区分实际线路和原曲；Android LX 由 QuickJS 与系统隔离 Service 承载，现有 runtime 的 `lx.env` 为 `mobile`。`PersonalLibrary.kt` 与 `LibraryModels.kt` 提供 SQLite 与备份规则；现有测试覆盖录音匹配、LX 协议、备份和播放失败推进 |

## 待确认的决策

| 项目 | 提案与取舍 | 决策证据 |
| --- | --- | --- |
| UI 框架 | Compose Desktop 优先，可就近复用 Kotlin 规则和动画经验，材质与平台接口仍需桌面实现。Tauri 对照 WebView2 与 Rust 宿主，比较分发前提和业务移植量。Electron 与 WPF 分别作为 Web 框架、Windows 互操作的备选 | [V1、V2、V5、V6、V7](TESTING.md#阶段-1-最小验证) |
| 播放后端 | mpv Windows JSON IPC 与 WASAPI 优先，播放状态、媒体控制和解码分开；libVLC 与 Windows Media Foundation 作替代。最终冻结具体发行构建及其编解码与分发许可 | V3、V5、V6 |
| LX 宿主 | QuickJS 子进程、OS 侧受限身份与任务生命周期、宿主代理请求。QuickJS-KT JVM 缓存中的 Windows x64 DLL 是静态候选证据，接入以前须验证内存约束、托管进程退出、受限身份与 IPC 联动 | V4 |
| 曲库与交换 | 桌面 SQLite 和独立迁移，文件互导采用 Android v1 契约与洛雪兼容入口。对齐可观察行为并集中维护固定测试样本 | V7 及阶段 4 双向实测 |
| 官方账号 | 使用项目现有客户端作为能力参考，按服务实际允许的登录和读写重新验证。Android 记录里的 QQ 官方收藏与歌单写入证据仍有缺口，将能力差异显式呈现 | 有授权的账号实测及写后回读 |

候选先过可用性及分发门槛。通过候选用同一证据按 0 至 5 分比较，暂定权重为视觉和动画 20%、播放稳定性 20%、CPU/GPU/内存及包体积 15%、业务复用与账号接入 15%、LX 兼容 10%、Windows 集成与分发 10%、维护和扩展 10%。没有证据的项标为待验证，不按零分或满分代入。优先解决能改变排序或否决候选的缺口。

Windows 文档给出了基于窗口句柄的 SMTC 接口作为外部音频引擎的集成候选。AppContainer 用于评估文件、网络和身份权限边界，Job Object 用于评估资源与进程回收。V4 与 V5 要分别证明这两条路径能与最终安装形态和实际进程配合。见 [SMTC 桌面互操作](https://learn.microsoft.com/en-us/windows/win32/api/systemmediatransportcontrolsinterop/nf-systemmediatransportcontrolsinterop-isystemmediatransportcontrolsinterop-getforwindow) · [AppContainer 隔离](https://learn.microsoft.com/en-us/windows/win32/secauthz/appcontainer-isolation) · [Job Objects](https://learn.microsoft.com/en-us/windows/win32/procthread/job-objects)。

- Compose 的原生 Windows 打包需要 JDK 17 以上，打包时随应用分发裁剪后的 Java 运行时。Tauri 的 Win10 离线启动受 WebView2 分发方式影响，固定运行时在相应 Windows 条件下还涉及目录权限。Electron 的系统背景材质接口要求 Win11 22H2 以上。Win10 的渲染对比统一使用应用内材质。见 [Compose 原生分发](https://www.jetbrains.com/help/kotlin-multiplatform-dev/compose-native-distribution.html) · [WebView2 分发](https://learn.microsoft.com/en-us/microsoft-edge/webview2/concepts/distribution) · [Electron 背景材质](https://www.electronjs.org/docs/latest/api/browser-window#winsetbackgroundmaterialmaterial-windows)。
- mpv 的空输出模式可在没有实际声音时继续推进进度。V3 需要核对真实设备输出及当前音频后端。验证进程通道时把播放引擎 IPC 限定在宿主与引擎间，并比较受控管道与继承已连接句柄的可部署性。见 [mpv 设备选项](https://github.com/mpv-player/mpv/blob/v0.42.0/DOCS/man/options.rst#L2089-L2135) · [IPC 协议](https://github.com/mpv-player/mpv/blob/v0.42.0/DOCS/man/ipc.rst)。

官方技术资料：[Compose 支持矩阵](https://www.jetbrains.com/help/kotlin-multiplatform-dev/compose-compatibility-and-versioning.html) · [Tauri 安装前提](https://v2.tauri.app/start/prerequisites/) · [Electron 沙箱文档](https://www.electronjs.org/docs/latest/tutorial/sandbox) · [mpv 手册](https://mpv.io/manual/stable/#json-ipc)
