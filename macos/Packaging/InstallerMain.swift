import AppKit
import CoreServices

@main
@MainActor
enum InstallerMain {
    static func stopHost(at target: URL) throws {
        func hosts() -> [NSRunningApplication] {
            NSRunningApplication.runningApplications(withBundleIdentifier: CleanInstall.id)
                .filter { $0.processIdentifier != getpid() && !$0.isTerminated }
        }
        let running = hosts()
        guard running.allSatisfy({ $0.bundleURL?.resolvingSymlinksInPath().path == target.resolvingSymlinksInPath().path }) else {
            throw InstallError(local("Quit other copies of TailRemote first.", "请先退出其他位置运行的 TailRemote。"))
        }
        for host in running { host.terminate() }
        let deadline = Date().addingTimeInterval(12)
        while !hosts().isEmpty {
            guard Date() < deadline else {
                throw InstallError(local("Quit TailRemote and try again.", "请退出 TailRemote 后重试。"))
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
    }

    static func message(_ text: String, cli: Bool) {
        if cli { fputs(text + "\n", stderr); return }
        let alert = NSAlert()
        alert.messageText = "TailRemote"
        alert.informativeText = text
        alert.runModal()
    }

    static func main() {
        let mode: InstallMode
        do { mode = try InstallMode(arguments: CommandLine.arguments) }
        catch { message(error.localizedDescription, cli: true); exit(2) }
        let cli = mode == .commandLineInstall
        let repair = mode == .repair
        if !cli {
            _ = NSApplication.shared
            NSApp.setActivationPolicy(.accessory)
            NSApp.finishLaunching()
            NSApp.activate(ignoringOtherApps: true)
        }
        do {
            let enclosing = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
                .deletingLastPathComponent().deletingLastPathComponent()
            let source = cli || repair ? enclosing : Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/TailRemote.app")
            let app = try CleanInstall.validate(source)
            let target = repair ? source : try CleanInstall.destination(in: [
                FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications"),
                URL(fileURLWithPath: "/Applications")
            ])
            if !cli {
                let alert = NSAlert()
                alert.messageText = repair ? local("Repair TailRemote permissions?", "修复 TailRemote 权限？")
                    : local("Install TailRemote ", "安装 TailRemote ") + app.version
                let action = repair ? local(
                    "This clears Screen Recording and Accessibility for TailRemote. You will need to grant both again on this Mac.",
                    "这会清除 TailRemote 的屏幕录制和辅助功能授权。之后需要在这台 Mac 上重新允许两项权限。")
                    : local(
                    "The installer removes the previous app and keeps your settings. It leaves permissions intact. macOS may ask again if the app signature changes.",
                    "将先移除旧版，再安装新版，保留个人设置，不清除已有授权。若签名变化，macOS 可能要求重新授权。")
                alert.informativeText = action + "\n" + local(
                    "TailRemote will quit and remote sessions will disconnect.",
                    "TailRemote 将退出，远程连接会中断。") + "\n\n" + target.path
                alert.addButton(withTitle: repair ? local("Reset and reopen", "重置并重新打开") : local("Install", "安装"))
                alert.addButton(withTitle: local("Cancel", "取消")).keyEquivalent = "\u{1b}"
                guard alert.runModal() == .alertFirstButtonReturn else { return }
            }
            let finish: (URL) throws -> Void = { installed in
                // A deleted app may have no Launch Services entry on reinstall.
                LSRegisterURL(installed as CFURL, true)
                let failed = CleanInstall.handlePermissions(for: mode)
                if !failed.isEmpty {
                    message(local("Reset failed. In Privacy & Security, remove the old TailRemote entry, then grant access again.",
                                  "权限重置失败。请在「隐私与安全性」对应列表中移除旧的 TailRemote 条目，再重新授权。")
                            + "\n" + failed.joined(separator: ", "), cli: cli)
                }
                if !cli && !CleanInstall.run("/usr/bin/open", ["-n", installed.path]) {
                    throw InstallError(local("Could not open TailRemote. Check macOS Privacy & Security.", "无法打开 TailRemote，请检查 macOS「隐私与安全性」。"))
                }
            }
            if repair {
                try stopHost(at: target)
                try finish(target)
            } else {
                try CleanInstall.replace(source: source, target: target, stop: { try stopHost(at: target) }, finish: finish)
            }
            if cli { print(target.path) }
        } catch {
            message(error.localizedDescription, cli: cli)
            exit(1)
        }
    }
}
