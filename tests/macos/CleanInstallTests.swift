import Foundation

@main
enum CleanInstallTests {
    static let fm = FileManager.default
    static func mustFail(_ action: () throws -> Void) {
        do { try action(); fatalError("Expected installation to fail") } catch {}
    }

    static func main() throws {
        let root = fm.temporaryDirectory.appendingPathComponent("TailRemote test \(UUID())")
        defer { try? fm.removeItem(at: root) }
        let dirs = ["User Applications", "Applications"].map { root.appendingPathComponent($0) }
        let target = try CleanInstall.destination(in: dirs)
        precondition(target.path == dirs[0].appendingPathComponent("TailRemote.app").path)

        func fixture(_ version: String, at app: URL, id: String = CleanInstall.id) throws {
            let bin = app.appendingPathComponent("Contents/MacOS/TailRemote")
            try fm.createDirectory(at: bin.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.copyItem(at: URL(fileURLWithPath: "/usr/bin/true"), to: bin)
            let plist = ["CFBundleIdentifier": id, "CFBundlePackageType": "APPL",
                         "CFBundleExecutable": "TailRemote", "CFBundleShortVersionString": version]
            try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
                .write(to: app.appendingPathComponent("Contents/Info.plist"))
            precondition(CleanInstall.run("/usr/bin/codesign", ["--force", "--sign", "-", app.path]))
        }
        let source = root.appendingPathComponent("Source/TailRemote.app")
        try fixture("2.2.3", at: source)
        try fixture("2.2.2", at: target)
        let stale = target.appendingPathComponent("old-only")
        try Data().write(to: stale)
        let other = dirs[1].appendingPathComponent("TailRemote.app")
        try fixture("2.2.2", at: other, id: "other.app")
        mustFail { _ = try CleanInstall.destination(in: dirs) }
        mustFail { _ = try CleanInstall.destination(in: [dirs[1]]) }
        try fm.removeItem(at: other)
        try fm.createSymbolicLink(at: other, withDestinationURL: target)
        mustFail { _ = try CleanInstall.destination(in: [dirs[1]]) }
        try fm.removeItem(at: other)

        var stopped = false
        mustFail {
            try CleanInstall.replace(source: source, target: target, stop: { stopped = true }) { app in
                let version = try CleanInstall.validate(app).version
                precondition(stopped && version == "2.2.3" && !CleanInstall.exists(stale))
                throw InstallError("simulate open failure")
            }
        }
        precondition(stopped && CleanInstall.exists(stale))
        let restored = try CleanInstall.validate(target)
        precondition(restored.version == "2.2.2")
        mustFail {
            try CleanInstall.replace(source: source, target: target, stop: { throw InstallError("busy") }) { _ in fatalError() }
        }
        precondition(CleanInstall.exists(stale))
        for _ in 0..<2 {
            try CleanInstall.replace(source: source, target: target, stop: {}) { _ in }
            try CleanInstall.verify(target)
            precondition(!CleanInstall.exists(stale))
        }
        let remaining = try fm.contentsOfDirectory(atPath: dirs[0].path)
        precondition(remaining == ["TailRemote.app"])
        try fm.removeItem(at: target)
        try CleanInstall.replace(source: source, target: target, stop: {}, finish: { _ in })
        try fm.removeItem(at: source)
        try fixture("2.2.2", at: source)
        mustFail { try CleanInstall.replace(source: source, target: target, stop: { fatalError() }, finish: { _ in }) }
        try fm.removeItem(at: source)
        try fixture("2.2.4", at: source)
        try Data("tampered".utf8).write(to: source.appendingPathComponent("Contents/MacOS/TailRemote"))
        mustFail { try CleanInstall.replace(source: source, target: target, stop: { fatalError() }, finish: { _ in }) }
        try CleanInstall.verify(target)

        var calls = [[String]]()
        for args in [[], ["--install"]] {
            let mode = try InstallMode(arguments: args)
            let errors = CleanInstall.handlePermissions(for: mode) { _, _ in
                fatalError("Normal installation must not invoke tccutil")
            }
            precondition(errors.isEmpty)
        }
        mustFail { _ = try InstallMode(arguments: ["--install", "--repair"]) }
        let repair = try InstallMode(arguments: ["--repair"])
        let failures = CleanInstall.handlePermissions(for: repair) { tool, args in
            precondition(tool == "/usr/bin/tccutil")
            calls.append(args)
            return args[1] != "ScreenCapture"
        }
        precondition(calls == [["reset", "ScreenCapture", "io.github.jerry2wang.tailremote"],
                               ["reset", "Accessibility", "io.github.jerry2wang.tailremote"]])
        precondition(failures == ["ScreenCapture"])
        print("Clean install and scoped permission reset tests passed")
    }
}
