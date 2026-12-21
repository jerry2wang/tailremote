import AppKit
import ApplicationServices
import ScreenCaptureKit

enum PlatformPermissions {
    static func status() -> [String: Bool] {
        ["screen": CGPreflightScreenCaptureAccess(), "control": AXIsProcessTrusted()]
    }

    // A previous binary's prompt history says nothing about this process's TCC identity.
    @MainActor private static var prompted = Set<String>()

    @MainActor static func request(_ name: String) -> Bool {
        switch name {
        case "screen":
            if CGPreflightScreenCaptureAccess() { return true }
            SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: true) { _, _ in }
            if prompted.insert(name).inserted {
                return CGRequestScreenCaptureAccess()
            }
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
            return false
        case "control":
            if AXIsProcessTrusted() { return true }
            if prompted.insert(name).inserted {
                return AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
            }
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            return false
        default:
            return false
        }
    }
}
