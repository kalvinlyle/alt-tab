import AppKit
import ApplicationServices
import CoreGraphics
import MacAltTabCore

@MainActor
public final class PermissionsManager: ObservableObject {
    public static let shared = PermissionsManager()

    @Published public private(set) var accessibilityGranted: Bool = false
    @Published public private(set) var screenRecordingGranted: Bool = false

    private var timer: Timer?
    public var onAccessibilityGranted: (() -> Void)?

    public init() {
        refresh()
    }

    public func startMonitoring() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
    }

    public func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    public func refresh() {
        let wasAccessibilityGranted = accessibilityGranted
        let newAccessibility = AXIsProcessTrusted()
        let newScreenRecording = CGPreflightScreenCaptureAccess()

        if newAccessibility != accessibilityGranted {
            accessibilityGranted = newAccessibility
            DebugLogger.shared.log(
                "Accessibility permission: \(newAccessibility ? "granted" : "missing")",
                level: newAccessibility ? .info : .warning,
                category: "Permissions"
            )
            if !wasAccessibilityGranted && newAccessibility {
                onAccessibilityGranted?()
            }
        }

        if newScreenRecording != screenRecordingGranted {
            screenRecordingGranted = newScreenRecording
            DebugLogger.shared.log(
                "Screen Recording permission: \(newScreenRecording ? "granted" : "missing")",
                level: newScreenRecording ? .info : .warning,
                category: "Permissions"
            )
        }
    }

    public func requestAccessibilityPrompt() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refresh()
    }

    public func requestScreenRecordingPrompt() {
        _ = CGRequestScreenCaptureAccess()
        refresh()
    }

    public func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    public func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
}
