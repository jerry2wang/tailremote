# TailRemote v2.2.3

此版本来自 [jerry2wang/tailremote 的 a1af962](https://github.com/jerry2wang/tailremote/commit/a1af962a6275bd58feae7f5b043ca76eb88d2a50)。下载后请对照 `SHA256SUMS.txt` 校验文件。

### macOS 13 及以上 · Apple Silicon

打开 DMG 或解压 ZIP，双击 **Install TailRemote**。两个包均使用 r2 修正版安装器，内含同一份 2.2.3 主程序，采用临时签名，未经 Apple 公证。安装会断开远程连接，请在主机旁操作。

- 安装器先移走旧版，再安装新程序。保留个人设置，默认不清除屏幕录制和辅助功能授权。
- 已在 Mac 上验证同一构建重装后两项授权仍然有效。更换临时签名构建时，macOS 可能要求重新授权。
- 只有在系统显示已授权、实际仍无法使用时，才需要在菜单栏选择“修复屏幕录制和辅助功能权限”。确认后需要重新允许两项权限。

### Windows 10 / 11 · x64

升级请运行 `TailRemote-2.2.3-windows-x64-setup.exe`。安装程序会按清单先移走旧文件，复制失败时尝试恢复。另提供便携 ZIP。两个包均未签名，Windows 可能提示未知发布者。

### Omarchy / Arch Linux · x86_64

在下载目录执行 `sudo pacman -U ./tailremote-2.2.3-1-x86_64.pkg.tar.zst`。该软件包未签名。

[Windows 构建和测试](https://github.com/jerry2wang/tailremote/actions/runs/50793084492) · [跨平台 CI 状态](https://github.com/jerry2wang/tailremote/actions/runs/50793084432)
