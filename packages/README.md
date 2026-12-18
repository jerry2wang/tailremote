# TailRemote v2.2.1

本版本基于 [jerry2wang/tailremote v2.2.1](https://github.com/jerry2wang/tailremote/tree/v2.2.1)。安装包来自社区分支。

- **macOS 13+ / Apple Silicon** 使用 DMG 或 ZIP。应用采用本地签名，未经 Apple 公证。退出旧版后再启动新版，并在系统设置中为新版开启屏幕录制和辅助功能。新版应用标识为 `io.github.jerry2wang.tailremote`。新旧版本共用主机设置和端口。
- **Windows 10/11 x64** 提供未签名的安装程序和便携 ZIP。Windows 可能显示未知发布者提示。
- **Omarchy / Arch Linux x86_64** 在安装包目录执行 `sudo pacman -U ./tailremote-2.2.1-1-x86_64.pkg.tar.zst`。该软件包未签名。

Windows 控制 Mac 时，左 Ctrl 对应 Command，右 Ctrl 保留 Control。修复了长按粘贴时的重复输入和输入通道异常关闭后的重连问题。剪贴板同步超过 500 毫秒时，键鼠恢复响应，传输成功后按提示手动粘贴。

请先核对下载文件与 SHA256SUMS.txt 中的 SHA-256 校验值。完整的安装包列表见 [GitHub Releases](https://github.com/jerry2wang/tailremote/releases)。
