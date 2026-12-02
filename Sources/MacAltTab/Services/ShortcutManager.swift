import AppKit
import CoreGraphics
import AltTabCore

@MainActor
public protocol ShortcutManagerDelegate: AnyObject {
    func shortcutManager(_ manager: ShortcutManager, didTrigger profile: ShortcutProfile, reverse: Bool)
    func shortcutManager(_ manager: ShortcutManager, didStepForward forward: Bool)
    func shortcutManagerDidReleaseHold(_ manager: ShortcutManager)
    func shortcutManagerDidCancel(_ manager: ShortcutManager)
    func shortcutManagerDidCommit(_ manager: ShortcutManager)
    func shortcutManagerDidActivateSearch(_ manager: ShortcutManager)
    func shortcutManagerDidPerformAction(_ manager: ShortcutManager, action: SwitcherQuickAction)
    func shortcutManagerDidSwitchStyle(_ manager: ShortcutManager, style: SwitcherStyle)
    var isSwitcherActive: Bool { get }
    var isSearchFocused: Bool { get }
}

public enum SwitcherQuickAction: Sendable {
    case closeWindow
    case toggleMinimize
    case toggleHide
    case quitApp
}

@MainActor
public final class ShortcutManager {
    public static let shared = ShortcutManager()

    public weak var delegate: ShortcutManagerDelegate?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var activeProfile: ShortcutProfile?
    private var isPausedForRecording: Bool = false

    public var isRunning: Bool { eventTap != nil }

    public init() {}

    public func setPausedForRecording(_ paused: Bool) {
        isPausedForRecording = paused
    }

    @discardableResult
    public func start() -> Bool {
        if eventTap != nil {
            return true
        }
        guard AXIsProcessTrusted() else {
            DebugLogger.shared.log("Cannot start global shortcuts: Accessibility permission missing", level: .warning, category: "Shortcuts")
            return false
        }

        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { proxy, type, event, refcon in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let manager = Unmanaged<ShortcutManager>.fromOpaque(refcon).takeUnretainedValue()
                return manager.handleEvent(proxy: proxy, type: type, event: event)
            },
            userInfo: userInfo
        ) else {
            DebugLogger.shared.log("Failed to create CGEvent tap", level: .error, category: "Shortcuts")
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        eventTap = tap
        runLoopSource = source
        DebugLogger.shared.log("Global shortcut engine started", level: .info, category: "Shortcuts")
        return true
    }

    public func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        activeProfile = nil
    }

    public func resetActiveHold() {
        activeProfile = nil
    }

    private func handleEvent(
        proxy: CGEventTapProxy,
        type: CGEventType,
        event: CGEvent
    ) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
                DebugLogger.shared.log("Re-enabled CGEvent tap after system disable", level: .warning, category: "Shortcuts")
            }
            return Unmanaged.passUnretained(event)
        }

        if isPausedForRecording {
            return Unmanaged.passUnretained(event)
        }

        let settings = SettingsStore.shared.settings
        let flags = event.flags
        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))

        if type == .flagsChanged {
            if let profile = activeProfile {
                if !profile.combo.holdModifiers.matchesHold(in: flags) {
                    activeProfile = nil
                    if let delegate, delegate.isSwitcherActive && !delegate.isSearchFocused {
                        delegate.shortcutManagerDidReleaseHold(self)
                    }
                }
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        // Handle keys while the switcher is already open
        if let delegate, delegate.isSwitcherActive {
            // Check if the user repeated the active shortcut trigger key
            if let profile = activeProfile,
               keyCode == profile.combo.keyCode,
               profile.combo.holdModifiers.matchesHold(in: flags) {
                let reverse = flags.contains(.maskShift) && !profile.combo.holdModifiers.contains(.shift)
                delegate.shortcutManager(self, didStepForward: !reverse)
                return nil
            }

            // Escape always cancels (or clears search first)
            if keyCode == KeyCode.escape {
                activeProfile = nil
                delegate.shortcutManagerDidCancel(self)
                return nil
            }

            // Return commits selected window
            if keyCode == KeyCode.returnKey || keyCode == KeyCode.keypadEnter {
                activeProfile = nil
                delegate.shortcutManagerDidCommit(self)
                return nil
            }

            // Navigation arrows work in both normal and search modes
            if keyCode == KeyCode.rightArrow || keyCode == KeyCode.downArrow {
                delegate.shortcutManager(self, didStepForward: true)
                return nil
            }
            if keyCode == KeyCode.leftArrow || keyCode == KeyCode.upArrow {
                delegate.shortcutManager(self, didStepForward: false)
                return nil
            }

            // When Search field is focused, let text keys flow through to the search TextField,
            // except Tab cycles results
            if delegate.isSearchFocused {
                if keyCode == KeyCode.tab {
                    let reverse = flags.contains(.maskShift)
                    delegate.shortcutManager(self, didStepForward: !reverse)
                    return nil
                }
                return Unmanaged.passUnretained(event)
            }

            // Activate live search with ⌘F or /
            if keyCode == KeyCode.slash || (keyCode == KeyCode.keyF && flags.contains(.maskCommand)) {
                activeProfile = nil
                delegate.shortcutManagerDidActivateSearch(self)
                return nil
            }

            // Style switching hotkeys while open: 1 (Thumbnails), 2 (App Icons), 3 (Titles)
            if keyCode == KeyCode.key1 {
                delegate.shortcutManagerDidSwitchStyle(self, style: .thumbnails)
                return nil
            }
            if keyCode == KeyCode.key2 {
                delegate.shortcutManagerDidSwitchStyle(self, style: .appIcons)
                return nil
            }
            if keyCode == KeyCode.key3 {
                delegate.shortcutManagerDidSwitchStyle(self, style: .titles)
                return nil
            }

            // Quick window actions while switcher is open (mirrors AltTab & macOS ⌘Tab)
            if keyCode == KeyCode.keyW {
                delegate.shortcutManagerDidPerformAction(self, action: .closeWindow)
                return nil
            }
            if keyCode == KeyCode.keyM {
                delegate.shortcutManagerDidPerformAction(self, action: .toggleMinimize)
                return nil
            }
            if keyCode == KeyCode.keyH {
                delegate.shortcutManagerDidPerformAction(self, action: .toggleHide)
                return nil
            }
            if keyCode == KeyCode.keyQ {
                delegate.shortcutManagerDidPerformAction(self, action: .quitApp)
                return nil
            }
        }

        // Check blacklist ignore rules before triggering any shortcut
        let front = WindowManager.shared.frontmostAppInfo()
        if WindowFilter.shouldIgnoreShortcuts(
            frontmostBundleID: front.bundleID,
            frontmostIsFullscreen: front.isFullscreen,
            blacklist: settings.blacklist
        ) {
            return Unmanaged.passUnretained(event)
        }

        // Match against all enabled shortcut profiles (all 5 unlocked!)
        for profile in settings.shortcuts where profile.isEnabled {
            if keyCode == profile.combo.keyCode &&
                profile.combo.holdModifiers.matchesTrigger(in: flags, allowExtraShift: true) {
                let reverse = flags.contains(.maskShift) && !profile.combo.holdModifiers.contains(.shift)
                activeProfile = profile.openInSearchMode ? nil : profile
                delegate?.shortcutManager(self, didTrigger: profile, reverse: reverse)
                return nil
            }
        }

        return Unmanaged.passUnretained(event)
    }
}
