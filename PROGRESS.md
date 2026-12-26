# OhMyMusic Desktop 进度

## 当前阶段

阶段 1 技术验证已开始。上游验证所用的源码提交见 [DECISIONS.md](DECISIONS.md)。独立桌面 Git 仓库已初始化。

- 桌面端远程仓库为 <https://github.com/mmdd211/OhMyMusic-Desktop>（公开），与 Android 仓库 `mmdd211/OhMyMusic` 分开；Android 仓库继续只作只读参考。
- Win10 22H2 x64 上已构建并启动 Compose + mpv 应用镜像。用键盘换主题、切换封面、打开队列、滚动和播放，截图核对了界面与 WASAPI 状态。
- mpv 已播放 WAV、MP3、FLAC、M4A/AAC，实测暂停、跳转、失败恢复与播放进程会话电平。已执行 90 秒连续播放抽样。
- QuickJS Windows JNI 的基本执行、限额和中断通过。独立 AppContainer 探针验证了测试文件访问边界和回环限制，独立 SMTC 探针确认隐藏窗口收到系统暂停回调。端到端集成仍待验收。
- Tauri 对照源码、Cargo 锁定文件和 Web 前端已建立。本机构建受 Windows 工具链阻塞。对照实测、Win11/干净系统、安装及完整脚本隔离仍是阶段 1 未完成项。
- Android 参考快照为 `9dbe38c2eaa6b376c86646a90f68c24aa70f8cda`，本轮工作树仍干净。最终框架和架构待确认。

## 后续交接

每阶段记录起点与完成提交、可运行入口、测试设备、复现命令、通过或失败证据、剩余事项和下一步。阶段达成以 [TESTING.md](TESTING.md) 中的实际记录为准。
