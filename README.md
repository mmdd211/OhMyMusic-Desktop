# OhMyMusic Desktop

OhMyMusic 的 Windows 10/11 x64 桌面版，与 [OhMyMusic Android](https://github.com/mmdd211/OhMyMusic) 配套，但源码、构建、测试数据和版本发布都在本仓库独立进行。

> **当前状态：阶段 1 技术验证。** 尚未发布可用版本，最终框架与总体架构待确认。实测证据见 [TESTING.md](TESTING.md#阶段-1-本机结果)，当前阶段与下一步见 [PROGRESS.md](PROGRESS.md)。

## 项目目标

- 本地优先：从本地音乐文件或文件夹建立队列，支持播放、暂停、跳转、音量与切歌，查看歌词、封面和播放状态；断网、重启后仍可使用本地播放与独立曲库。
- 桌面体验：延续 AuraPlayer 的封面取色、动态背景与玻璃层次，提供左侧导航、中部浏览、可收纳歌词或队列右栏、底部播放器和全屏页，支持亮暗主题、高 DPI、多屏、鼠标与键盘操作。
- 聚合目录与自定义来源：网易云、QQ、本地和聚合模式共享播放器；自定义来源支持本地 JS 或 HTTPS 导入、多音源优先级、授权、更新与诊断，脚本在隔离环境中运行。
- 跨端迁移：用 Android 现行的 `ohmymusic-library` v1 互导，兼容洛雪的备份格式；导入前预览、事务写入，并允许重新定位本机文件。
- Windows 功能：托盘、后台播放、媒体会话、全局快捷键、桌面歌词、迷你窗口、拖拽导入、播放设备选择，以及可选的安装包与便携运行方式。

完整范围见 [REQUIREMENTS.md](REQUIREMENTS.md)。

## 当前进展（阶段 1）

- 已在 Win10 22H2 x64 上构建并启动 Compose Desktop + mpv 探针，用键盘验证主题切换、封面切换、队列、滚动与播放；mpv 已播放 WAV、MP3、FLAC、M4A/AAC，并实测暂停、跳转、失败恢复与 WASAPI 输出电平。
- QuickJS Windows JNI 的基本执行、限额和中断已通过；独立的 AppContainer 探针验证了测试文件访问边界与回环网络限制；独立的 SMTC 探针确认隐藏窗口能收到系统暂停回调。端到端集成仍待验收。
- Tauri 2 对照探针（Rust + Web 前端）与 Cargo 锁定文件已建立，本机构建受 Windows 工具链阻塞。
- 待完成：Tauri 对照实测、Win11 与干净系统验收、安装与完整脚本隔离；框架与架构确认后进入阶段 2。

## 仓库结构

| 路径 | 内容 |
| --- | --- |
| `compose/` | Compose Desktop + mpv 探针源码与 Gradle wrapper |
| `tauri/` | Tauri 2 对照探针源码、`Cargo.lock` 与 Web 前端 |
| `scripts/` | Windows 侧独立探针与测试脚本：mpv 播放、AppContainer、回环网络、SMTC、窗口测量、音频夹具 |
| `*.md` | 需求、计划、架构、决策、测试与进度文档 |

本地验证产物（截图、日志、构建输出、临时数据）位于 `.validation/` 等忽略目录，不纳入版本控制。

## 文档导航

| 文档 | 用途 |
| --- | --- |
| [REQUIREMENTS.md](REQUIREMENTS.md) | 用户可见目标与验收范围 |
| [PLAN.md](PLAN.md) | 分阶段交付、候选框架与验证门槛 |
| [ARCHITECTURE.md](ARCHITECTURE.md) | 模块职责、数据契约与进程边界提案 |
| [DECISIONS.md](DECISIONS.md) | 已确定边界、上游源码复核与待确认决策 |
| [TESTING.md](TESTING.md) | 本机实测记录、复现命令与选型验证方案 |
| [PROGRESS.md](PROGRESS.md) | 当前阶段、交接事项与下一步 |
| [AGENTS.md](AGENTS.md) | 本仓库开发约定 |

构建、运行与测试命令以 [TESTING.md](TESTING.md) 为准，本文件不重复维护。

## 与 Android 端及上游的关系

- 本仓库与 [OhMyMusic Android](https://github.com/mmdd211/OhMyMusic) 分开维护和发布；Android 仓库仅作只读行为参考，桌面构建只使用本仓库源码、工具链与版本化测试数据。
- 桌面端优先对齐可观测行为与 `ohmymusic-library` v1 等交换格式；复用上游或 Android 代码时，记录上游提交、路径、许可和移植差异（见 [DECISIONS.md](DECISIONS.md)）。
- 首版跨设备迁移以文件互导交付，云同步和新增平台连接器按后续需求排期。
