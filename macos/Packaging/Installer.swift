import AppKit
import CoreServices

func local(_ en: String, _ zh: String) -> String {
    Locale.preferredLanguages.first?.hasPrefix("zh") == true ? zh : en
}

struct InstallError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

enum InstallMode {
    case install, commandLineInstall, repair

    init(arguments: [String]) throws {
        let cli = arguments.contains("--install")
        let repair = arguments.contains("--repair")
        guard !(cli && repair) else { throw InstallError("Cannot combine --install and --repair.") }
        self = repair ? .repair : (cli ? .commandLineInstall : .install)
    }
}

enum CleanInstall {
    static let id = InstalledAppBundle.expectedBundleIdentifier
    static let fm = FileManager.default

    static func exists(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0 || errno != ENOENT
    }

    static func validate(_ url: URL) throws -> InstalledAppBundle {
        guard let app = InstalledAppBundle.validate(appBundleURL: url, expectedExecutableName: "TailRemote") else {
            throw InstallError(local("Unrecognized app or symbolic link at ", "无法识别的应用或符号链接，已停止安装。路径为 ") + url.path)
        }
        return app
    }

    static func destination(in directories: [URL]) throws -> URL {
        let paths = directories.map { $0.appendingPathComponent("TailRemote.app") }
        let copies = paths.filter(exists)
        guard copies.count <= 1 else {
            throw InstallError(local("Keep only one copy before installing.", "检测到多个副本，请只保留一个再安装。")
                               + "\n" + copies.map(\.path).joined(separator: "\n"))
        }
        if let existing = copies.first { return try validate(existing).bundleURL }
        return paths[0]
    }

    static func run(_ tool: String, _ args: [String]) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = args
        process.standardOutput = FileHandle.nullDevice
        do { try process.run() } catch { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    // TCC records belong to the user. Replacing the app must leave them intact.
    static func handlePermissions(for mode: InstallMode, using execute: (String, [String]) -> Bool = run) -> [String] {
        guard mode == .repair else { return [] }
        return ["ScreenCapture", "Accessibility"].filter { !execute("/usr/bin/tccutil", ["reset", $0, id]) }
    }

    static func verify(_ app: URL) throws {
        _ = try validate(app)
        guard run("/usr/bin/codesign", ["--verify", "--deep", "--strict", app.path]) else {
            throw InstallError(local("Invalid app signature.", "应用签名校验失败。"))
        }
    }

    // Prepare a complete copy on the destination volume before stopping the old host.
    static func replace(source: URL, target: URL, stop: () throws -> Void,
                        finish: (URL) throws -> Void) throws {
        let incoming = try validate(source)
        let old = exists(target) ? try validate(target) : nil
        guard source.resolvingSymlinksInPath() != target.resolvingSymlinksInPath(),
              old.map({ !SemVer.isNewer($0.version, than: incoming.version) }) ?? true else {
            throw InstallError(local("Already installed here or a newer version exists.", "已安装在此位置，或已存在更高版本。"))
        }
        let parent = target.deletingLastPathComponent()
        try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        let work = parent.appendingPathComponent(".TailRemote-\(UUID())")
        try fm.createDirectory(at: work, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        let next = work.appendingPathComponent("TailRemote.app")
        let backup = work.appendingPathComponent("previous")
        defer { if !exists(backup) { try? fm.removeItem(at: work) } }
        try fm.copyItem(at: source, to: next)
        try verify(next)
        try stop()
        if let old {
            guard try validate(target) == old else { throw InstallError(local("App changed during install.", "安装期间应用已变化。")) }
            try fm.moveItem(at: target, to: backup)
        }
        do {
            try fm.moveItem(at: next, to: target)
            do {
                try verify(target)
                try finish(target)
            } catch {
                try fm.moveItem(at: target, to: next)
                throw error
            }
        } catch {
            if old != nil {
                do { try fm.moveItem(at: backup, to: target) }
                catch { throw InstallError(local("Restore the previous app from ", "请从此位置恢复旧版应用 ") + backup.path) }
            }
            throw error
        }
        if old != nil {
            do { try fm.removeItem(at: backup) }
            catch { throw InstallError(local("Installed. Could not remove backup ", "安装完成，无法清理备份 ") + backup.path) }
        }
    }
}
