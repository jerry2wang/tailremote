# TailRemote v2.2.2

本版本基于 [jerry2wang/tailremote v2.2.2](https://github.com/jerry2wang/tailremote/tree/v2.2.2)。安装包来自社区分支。

- **macOS 13+ / Apple Silicon** 使用 DMG 或 ZIP。应用采用本地签名，未经 Apple 公证。退出旧版后再启动新版，如遇权限提示，请在系统设置中重新授权屏幕录制和辅助功能。新版应用标识为 `io.github.jerry2wang.tailremote`。新旧版本共用主机设置和端口。
- **Windows 10/11 x64** 提供未签名的安装程序和便携 ZIP。Windows 可能显示未知发布者提示。
- **Omarchy / Arch Linux x86_64** 在安装包目录执行 `sudo pacman -U ./tailremote-2.2.2-1-x86_64.pkg.tar.zst`。该软件包未签名。

macOS 远程解锁时，二进制输入只转发一份，文本输入保持原有格式。Windows 被控端在仅有鼠标指针更新时跳过整帧缓存复制。Omarchy 同步版本号。

请先核对下载文件与 SHA256SUMS.txt 中的 SHA-256 校验值。完整的安装包列表见 [GitHub Releases](https://github.com/jerry2wang/tailremote/releases)。

验证范围包括 macOS 本地输入回归和发布配置检查、Windows 单元与 HTTP 测试、Omarchy 构建测试。完整 macOS XCTest 的运行状态见 [CI Checks](https://github.com/jerry2wang/tailremote/actions/runs/50278223765)。
