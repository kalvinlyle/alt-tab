import AppKit
import ApplicationServices
import CoreGraphics
import Darwin
import UniformTypeIdentifiers
import MacAltTabCore

public struct LiveWindowItem: Identifiable {
    public let metadata: WindowMetadata
    public let appIcon: NSImage
    public var thumbnail: NSImage?
    public let axElement: AXUIElement?
    public let runningApp: NSRunningApplication?

    public var id: UInt32 { metadata.id }
}

private typealias AXUIElementGetWindowFunc = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError

@MainActor
public final class WindowManager {
    public static let shared = WindowManager()

    private var mruWindowIDs: [UInt32] = []
    private var mruAppPIDs: [pid_t] = []
    private var workspaceObserver: NSObjectProtocol?
    private let axGetWindowFunc: AXUIElementGetWindowFunc?

    public init() {
        // Dynamically resolve _AXUIElementGetWindow for accurate AXUIElement <-> CGWindowID matching
        if let handle = dlopen("/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices", RTLD_LAZY),
           let sym = dlsym(handle, "_AXUIElementGetWindow") {
            axGetWindowFunc = unsafeBitCast(sym, to: AXUIElementGetWindowFunc.self)
        } else {
            axGetWindowFunc = nil
        }
        startTrackingMRU()
    }

    public func startTrackingMRU() {
        if let front = NSWorkspace.shared.frontmostApplication {
            recordAppActivation(pid: front.processIdentifier)
        }

        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            Task { @MainActor in
                self?.recordAppActivation(pid: app.processIdentifier)
            }
        }
    }

    public func recordWindowSelection(_ windowID: UInt32, pid: pid_t) {
        mruWindowIDs.removeAll { $0 == windowID }
        mruWindowIDs.insert(windowID, at: 0)
        if mruWindowIDs.count > 200 {
            mruWindowIDs.removeLast(mruWindowIDs.count - 200)
        }
        recordAppPID(pid)
    }

    private func recordAppActivation(pid: pid_t) {
        recordAppPID(pid)
        if AXIsProcessTrusted(), let focusedID = focusedWindowID(for: pid) {
            mruWindowIDs.removeAll { $0 == focusedID }
            mruWindowIDs.insert(focusedID, at: 0)
        }
    }

    private func recordAppPID(_ pid: pid_t) {
        mruAppPIDs.removeAll { $0 == pid }
        mruAppPIDs.insert(pid, at: 0)
    }

    public func currentFilterContext() -> WindowFilterContext {
        let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let activeScreenID = screenID(for: NSScreen.main)
        let mouseScreen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }
        let mouseScreenID = screenID(for: mouseScreen ?? NSScreen.main)

        return WindowFilterContext(
            activeAppPID: frontPID,
            activeScreenID: activeScreenID,
            mouseScreenID: mouseScreenID,
            mruOrder: mruWindowIDs
        )
    }

    public func frontmostAppInfo() -> (bundleID: String?, isFullscreen: Bool) {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return (nil, false)
        }
        var isFull = false
        if AXIsProcessTrusted() {
            let axApp = AXUIElementCreateApplication(app.processIdentifier)
            var focusedRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &focusedRef) == .success,
               let winRef = focusedRef {
                let winEl = winRef as! AXUIElement
                isFull = axBool(winEl, attribute: "AXFullScreen")
            }
        }
        return (app.bundleIdentifier, isFull)
    }

    public func enumerateWindows() -> [LiveWindowItem] {
        let myPID = ProcessInfo.processInfo.processIdentifier
        let runningApps = NSWorkspace.shared.runningApplications
        let appsByPID: [pid_t: NSRunningApplication] = Dictionary(
            uniqueKeysWithValues: runningApps.map { ($0.processIdentifier, $0) }
        )

        // Discover on-screen window IDs (on the current Space)
        var onScreenWindowIDs = Set<CGWindowID>()
        if let onScreenList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
            for info in onScreenList {
                if let num = info[kCGWindowNumber as String] as? UInt32 {
                    onScreenWindowIDs.insert(num)
                }
            }
        }

        // Collect AXUIElement windows per regular app for rich titles, minimized/fullscreen state, and window control
        let axTrusted = AXIsProcessTrusted()
        var axWindowsByID: [CGWindowID: AXWindowDetails] = [:]
        var axWindowsWithoutIDByPID: [pid_t: [AXWindowDetails]] = [:]

        if axTrusted {
            for app in runningApps where app.activationPolicy == .regular && app.processIdentifier != myPID {
                let details = fetchAXWindows(for: app.processIdentifier)
                for detail in details {
                    if let wid = detail.windowID {
                        axWindowsByID[wid] = detail
                    } else {
                        axWindowsWithoutIDByPID[app.processIdentifier, default: []].append(detail)
                    }
                }
            }
        }

        // Enumerate all CG windows
        guard let rawList = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        var items: [LiveWindowItem] = []
        var seenWindowIDs = Set<CGWindowID>()
        var pidsWithWindows = Set<pid_t>()

        for info in rawList {
            guard let windowID = info[kCGWindowNumber as String] as? UInt32,
                  let ownerPID = info[kCGWindowOwnerPID as String] as? Int32,
                  ownerPID != myPID else {
                continue
            }

            // Standard application windows live on layer 0
            let layer = info[kCGWindowLayer as String] as? Int ?? 0
            guard layer == 0 else { continue }

            guard let app = appsByPID[ownerPID], app.activationPolicy == .regular else {
                continue
            }

            let boundsDict = info[kCGWindowBounds as String] as? [String: Any]
            let bounds = boundsDict.flatMap { CGRect(dictionaryRepresentation: $0 as CFDictionary) } ?? .zero

            // Skip tiny helper / tooltip / zero-size system surfaces
            guard bounds.width >= 80 && bounds.height >= 50 else { continue }

            let alpha = info[kCGWindowAlpha as String] as? Double ?? 1.0
            guard alpha > 0.01 else { continue }

            let cgTitle = (info[kCGWindowName as String] as? String) ?? ""
            let axDetail = axWindowsByID[windowID]
                ?? matchAXDetailFallback(pid: ownerPID, bounds: bounds, title: cgTitle, pool: &axWindowsWithoutIDByPID)

            // Skip non-standard AX subroles like sheets/tooltips/popovers when AX info is available
            if let subrole = axDetail?.subrole,
               !subrole.isEmpty,
               subrole != kAXStandardWindowSubrole as String,
               subrole != kAXDialogSubrole as String {
                continue
            }

            let title = [axDetail?.title, cgTitle]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty } ?? ""

            // If AX is trusted and we have neither an AX match nor a non-empty title, and it's not on screen or hidden,
            // it's likely an invisible helper surface.
            let isOnScreen = onScreenWindowIDs.contains(windowID)
            let isHidden = app.isHidden
            let isMinimized = axDetail?.isMinimized ?? false
            if axTrusted && axDetail == nil && title.isEmpty && !isOnScreen && !isHidden {
                continue
            }

            let screen = bestScreen(for: bounds)
            let targetScreenID = screenID(for: screen)
            let isFullscreen = axDetail?.isFullscreen ?? isLikelyFullscreen(bounds: bounds, on: screen)
            let isOnCurrentSpace = isOnScreen || isMinimized || isHidden

            let metadata = WindowMetadata(
                id: windowID,
                ownerPID: ownerPID,
                appName: app.localizedName ?? (info[kCGWindowOwnerName as String] as? String) ?? "App",
                bundleIdentifier: app.bundleIdentifier,
                title: title,
                bounds: bounds,
                screenID: targetScreenID,
                spaceIndex: isOnScreen ? 1 : 2,
                isMinimized: isMinimized,
                isHidden: isHidden,
                isFullscreen: isFullscreen,
                isOnCurrentSpace: isOnCurrentSpace
            )

            let icon = app.icon ?? NSWorkspace.shared.icon(for: .applicationBundle)
            items.append(LiveWindowItem(
                metadata: metadata,
                appIcon: icon,
                thumbnail: ThumbnailCapturer.shared.cachedThumbnail(for: windowID),
                axElement: axDetail?.element,
                runningApp: app
            ))
            seenWindowIDs.insert(windowID)
            pidsWithWindows.insert(ownerPID)
        }

        // Also include running .regular apps that have no open windows right now (e.g. Finder or hidden apps)
        // so Command+Tab app switching works just like macOS Command+Tab!
        for app in runningApps where app.activationPolicy == .regular && app.processIdentifier != myPID {
            guard !pidsWithWindows.contains(app.processIdentifier) else { continue }
            let syntheticID = UInt32(bitPattern: Int32.max - app.processIdentifier)
            guard !seenWindowIDs.contains(syntheticID) else { continue }

            let mainScreenID = screenID(for: NSScreen.main)
            let metadata = WindowMetadata(
                id: syntheticID,
                ownerPID: app.processIdentifier,
                appName: app.localizedName ?? "App",
                bundleIdentifier: app.bundleIdentifier,
                title: app.isHidden ? "\(app.localizedName ?? "App") (Hidden)" : (app.localizedName ?? "App"),
                bounds: CGRect(x: 0, y: 0, width: 1200, height: 800),
                screenID: mainScreenID,
                spaceIndex: 1,
                isMinimized: false,
                isHidden: app.isHidden,
                isFullscreen: false,
                isOnCurrentSpace: true
            )
            let icon = app.icon ?? NSWorkspace.shared.icon(for: .applicationBundle)
            items.append(LiveWindowItem(
                metadata: metadata,
                appIcon: icon,
                thumbnail: nil,
                axElement: nil,
                runningApp: app
            ))
        }

        // Keep MRU synced with frontmost app if mruWindowIDs is empty (e.g. right after launch)
        if mruWindowIDs.isEmpty {
            let appRank = Dictionary(uniqueKeysWithValues: mruAppPIDs.enumerated().map { ($0.element, $0.offset) })
            let sortedIDs = items
                .sorted { (appRank[$0.metadata.ownerPID] ?? Int.max) < (appRank[$1.metadata.ownerPID] ?? Int.max) }
                .map { $0.metadata.id }
            mruWindowIDs = sortedIDs
        }

        return items
    }

    // MARK: - Window Actions

    public func focusWindow(_ item: LiveWindowItem) {
        DebugLogger.shared.log("Focus window: [\(item.metadata.appName)] \(item.metadata.displayTitle)", category: "Window")
        recordWindowSelection(item.metadata.id, pid: item.metadata.ownerPID)

        if let app = item.runningApp {
            if app.isHidden {
                app.unhide()
            }
            if let axWin = item.axElement {
                if item.metadata.isMinimized {
                    AXUIElementSetAttributeValue(axWin, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
                }
                let axApp = AXUIElementCreateApplication(item.metadata.ownerPID)
                AXUIElementSetAttributeValue(axApp, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
                AXUIElementSetAttributeValue(axWin, kAXMainAttribute as CFString, kCFBooleanTrue)
                AXUIElementPerformAction(axWin, kAXRaiseAction as CFString)
            }
            app.activate(options: [.activateAllWindows])
        }
    }

    public func closeWindow(_ item: LiveWindowItem) {
        guard let axWin = item.axElement else { return }
        var closeButtonRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(axWin, kAXCloseButtonAttribute as CFString, &closeButtonRef) == .success,
           let button = closeButtonRef {
            AXUIElementPerformAction(button as! AXUIElement, kAXPressAction as CFString)
            DebugLogger.shared.log("Closed window: \(item.metadata.displayTitle)", category: "Window")
        }
    }

    public func toggleMinimize(_ item: LiveWindowItem) {
        guard let axWin = item.axElement else { return }
        let target: CFBoolean = item.metadata.isMinimized ? kCFBooleanFalse : kCFBooleanTrue
        AXUIElementSetAttributeValue(axWin, kAXMinimizedAttribute as CFString, target)
        DebugLogger.shared.log(
            "\(item.metadata.isMinimized ? "Unminimized" : "Minimized"): \(item.metadata.displayTitle)",
            category: "Window"
        )
    }

    public func toggleHideApp(_ item: LiveWindowItem) {
        guard let app = item.runningApp else { return }
        if app.isHidden {
            app.unhide()
        } else {
            app.hide()
        }
        DebugLogger.shared.log("Toggled hide for \(item.metadata.appName)", category: "Window")
    }

    public func quitApp(_ item: LiveWindowItem) {
        guard let app = item.runningApp else { return }
        app.terminate()
        DebugLogger.shared.log("Quit requested for \(item.metadata.appName)", category: "Window")
    }

    // MARK: - Accessibility Helpers

    private struct AXWindowDetails {
        let element: AXUIElement
        let windowID: CGWindowID?
        let title: String
        let subrole: String
        let isMinimized: Bool
        let isFullscreen: Bool
        let frame: CGRect?
    }

    private func fetchAXWindows(for pid: pid_t) -> [AXWindowDetails] {
        let axApp = AXUIElementCreateApplication(pid)
        var windowsRef: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(axApp, kAXWindowsAttribute as CFString, &windowsRef)
        guard status == .success, let axWindows = windowsRef as? [AXUIElement] else {
            return []
        }

        return axWindows.map { el in
            var wid: CGWindowID = 0
            var resolvedID: CGWindowID? = nil
            if let fn = axGetWindowFunc, fn(el, &wid) == .success, wid != 0 {
                resolvedID = wid
            }
            return AXWindowDetails(
                element: el,
                windowID: resolvedID,
                title: axString(el, attribute: kAXTitleAttribute as String) ?? "",
                subrole: axString(el, attribute: kAXSubroleAttribute as String) ?? "",
                isMinimized: axBool(el, attribute: kAXMinimizedAttribute as String),
                isFullscreen: axBool(el, attribute: "AXFullScreen"),
                frame: axFrame(el)
            )
        }
    }

    private func matchAXDetailFallback(
        pid: pid_t,
        bounds: CGRect,
        title: String,
        pool: inout [pid_t: [AXWindowDetails]]
    ) -> AXWindowDetails? {
        guard var list = pool[pid], !list.isEmpty else { return nil }
        if let idx = list.firstIndex(where: { detail in
            if !title.isEmpty && detail.title == title { return true }
            if let frame = detail.frame {
                return abs(frame.origin.x - bounds.origin.x) < 6 &&
                    abs(frame.origin.y - bounds.origin.y) < 6 &&
                    abs(frame.width - bounds.width) < 12 &&
                    abs(frame.height - bounds.height) < 12
            }
            return false
        }) {
            let match = list.remove(at: idx)
            pool[pid] = list
            return match
        }
        return nil
    }

    private func focusedWindowID(for pid: pid_t) -> CGWindowID? {
        let axApp = AXUIElementCreateApplication(pid)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &focusedRef) == .success,
              let winRef = focusedRef else {
            return nil
        }
        var wid: CGWindowID = 0
        if let fn = axGetWindowFunc, fn(winRef as! AXUIElement, &wid) == .success, wid != 0 {
            return wid
        }
        return nil
    }

    private func axString(_ element: AXUIElement, attribute: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return nil
        }
        return value as? String
    }

    private func axBool(_ element: AXUIElement, attribute: String) -> Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return false
        }
        return (value as? Bool) ?? ((value as? NSNumber)?.boolValue ?? false)
    }

    private func axFrame(_ element: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posVal = posRef, let sizeVal = sizeRef else {
            return nil
        }
        var point = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(posVal as! AXValue, .cgPoint, &point),
              AXValueGetValue(sizeVal as! AXValue, .cgSize, &size) else {
            return nil
        }
        return CGRect(origin: point, size: size)
    }

    private func screenID(for screen: NSScreen?) -> UInt32 {
        guard let screen,
              let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return CGMainDisplayID()
        }
        return num.uint32Value
    }

    private func bestScreen(for cgBounds: CGRect) -> NSScreen? {
        // CGWindow bounds use top-left origin relative to primary screen
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 1080
        let convertedY = primaryHeight - cgBounds.origin.y - cgBounds.height
        let center = CGPoint(x: cgBounds.midX, y: convertedY + cgBounds.height / 2)
        return NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main
    }

    private func isLikelyFullscreen(bounds: CGRect, on screen: NSScreen?) -> Bool {
        guard let frame = screen?.frame else { return false }
        return abs(bounds.width - frame.width) < 4 && abs(bounds.height - frame.height) < 4
    }
}
