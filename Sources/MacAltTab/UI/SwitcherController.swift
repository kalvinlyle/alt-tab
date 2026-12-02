import AppKit
import SwiftUI
import MacAltTabCore

@MainActor
public final class SwitcherController: ObservableObject, ShortcutManagerDelegate {
    public static let shared = SwitcherController()

    @Published public private(set) var displayedWindows: [LiveWindowItem] = []
    @Published public var selectedIndex: Int = 0
    @Published public var searchQuery: String = "" {
        didSet {
            if searchQuery != oldValue {
                reapplyFilter(preserveSelectionID: nil)
            }
        }
    }
    @Published public var isSearchFocused: Bool = false
    @Published public private(set) var activeStyle: SwitcherStyle = .thumbnails
    @Published public private(set) var activeProfile: ShortcutProfile = ShortcutProfile.defaultProfiles[0]
    @Published public private(set) var isVisible: Bool = false
    @Published public private(set) var screenBounds: CGSize = CGSize(width: 1440, height: 900)

    private var allCapturedWindows: [LiveWindowItem] = []
    private var filterContext = WindowFilterContext()
    private var isSessionActive: Bool = false
    private var showDelayWorkItem: DispatchWorkItem?
    private var outsideClickMonitor: Any?

    private let panel = SwitcherPanel()
    private var hostingController: NSHostingController<SwitcherRootView>?

    public var isSwitcherActive: Bool {
        isSessionActive
    }

    public init() {
        let rootView = SwitcherRootView(controller: self, settingsStore: SettingsStore.shared)
        let hosting = NSHostingController(rootView: rootView)
        hosting.view.wantsLayer = true
        hosting.view.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentViewController = hosting
        hostingController = hosting
    }

    // MARK: - Public Entry Points

    public func showFromMenuBar() {
        let settings = SettingsStore.shared.settings
        let profile = settings.shortcuts.first(where: \.isEnabled) ?? ShortcutProfile.defaultProfiles[0]
        beginSession(profile: profile, reverse: false, immediate: true, stickySearch: true)
    }

    public func switchStyle(_ style: SwitcherStyle) {
        activeStyle = style
        resizeAndCenterPanel()
    }

    public func activateSearchMode() {
        isSearchFocused = true
        panel.allowsKeyStatus = true
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        resizeAndCenterPanel()
    }

    public func selectWindow(at index: Int, commit: Bool) {
        guard displayedWindows.indices.contains(index) else { return }
        selectedIndex = index
        if commit {
            commitSelection()
        }
    }

    public func performQuickAction(_ action: SwitcherQuickAction, on index: Int? = nil) {
        let idx = index ?? selectedIndex
        guard displayedWindows.indices.contains(idx) else { return }
        let target = displayedWindows[idx]

        switch action {
        case .closeWindow:
            WindowManager.shared.closeWindow(target)
        case .toggleMinimize:
            WindowManager.shared.toggleMinimize(target)
        case .toggleHide:
            WindowManager.shared.toggleHideApp(target)
        case .quitApp:
            WindowManager.shared.quitApp(target)
        }

        // Refresh the window list shortly after the action takes effect
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak self] in
            self?.refreshWindowsWhileOpen()
        }
    }

    public func commitSelection() {
        cancelShowDelay()
        let selectedItem = displayedWindows.indices.contains(selectedIndex) ? displayedWindows[selectedIndex] : nil
        hidePanel()
        if let selectedItem {
            WindowManager.shared.focusWindow(selectedItem)
        }
    }

    public func cancelSession() {
        cancelShowDelay()
        hidePanel()
    }

    // MARK: - ShortcutManagerDelegate

    public func shortcutManager(_ manager: ShortcutManager, didTrigger profile: ShortcutProfile, reverse: Bool) {
        if isSessionActive {
            stepSelection(forward: !reverse)
            return
        }
        let immediate = profile.openInSearchMode || SettingsStore.shared.settings.showDelayMs == 0
        beginSession(profile: profile, reverse: reverse, immediate: immediate, stickySearch: profile.openInSearchMode)
    }

    public func shortcutManager(_ manager: ShortcutManager, didStepForward forward: Bool) {
        stepSelection(forward: forward)
    }

    public func shortcutManagerDidReleaseHold(_ manager: ShortcutManager) {
        guard isSessionActive else { return }
        commitSelection()
    }

    public func shortcutManagerDidCancel(_ manager: ShortcutManager) {
        if isSearchFocused && !searchQuery.isEmpty {
            searchQuery = ""
            return
        }
        cancelSession()
    }

    public func shortcutManagerDidCommit(_ manager: ShortcutManager) {
        commitSelection()
    }

    public func shortcutManagerDidActivateSearch(_ manager: ShortcutManager) {
        if !isVisible {
            presentPanel()
        }
        activateSearchMode()
    }

    public func shortcutManagerDidPerformAction(_ manager: ShortcutManager, action: SwitcherQuickAction) {
        performQuickAction(action)
    }

    public func shortcutManagerDidSwitchStyle(_ manager: ShortcutManager, style: SwitcherStyle) {
        switchStyle(style)
    }

    // MARK: - Session Lifecycle

    private func beginSession(profile: ShortcutProfile, reverse: Bool, immediate: Bool, stickySearch: Bool) {
        let settings = SettingsStore.shared.settings
        activeProfile = profile
        activeStyle = profile.styleOverride ?? settings.appearance.style
        searchQuery = ""
        isSearchFocused = stickySearch
        isSessionActive = true

        let targetScreen = panel.targetScreen(for: settings.appearance.showOnScreen)
        screenBounds = targetScreen.visibleFrame.size

        filterContext = WindowManager.shared.currentFilterContext()
        allCapturedWindows = WindowManager.shared.enumerateWindows()
        reapplyFilter(preserveSelectionID: nil)

        // Default initial selection: index 1 (previous window) if >1 window, otherwise 0
        if displayedWindows.count > 1 {
            selectedIndex = reverse ? (displayedWindows.count - 1) : 1
        } else {
            selectedIndex = 0
        }

        // Kick off live async thumbnail capture for displayed windows
        requestThumbnailsForDisplayedWindows()

        if immediate {
            presentPanel()
            if stickySearch {
                activateSearchMode()
            }
        } else {
            cancelShowDelay()
            let delaySeconds = Double(settings.showDelayMs) / 1000.0
            let work = DispatchWorkItem { [weak self] in
                guard let self, self.isSessionActive else { return }
                self.presentPanel()
            }
            showDelayWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delaySeconds, execute: work)
        }
    }

    private func presentPanel() {
        isVisible = true
        panel.allowsKeyStatus = isSearchFocused
        applyThemeAppearance()
        resizeAndCenterPanel()

        panel.alphaValue = 1.0
        if isSearchFocused {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
        } else {
            panel.orderFrontRegardless()
        }
        installOutsideClickMonitor()
    }

    private func hidePanel() {
        isSessionActive = false
        isVisible = false
        isSearchFocused = false
        searchQuery = ""
        panel.allowsKeyStatus = false
        ShortcutManager.shared.resetActiveHold()
        removeOutsideClickMonitor()

        let fadeMs = SettingsStore.shared.settings.fadeOutAnimationMs
        if fadeMs > 0 && panel.isVisible {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = Double(fadeMs) / 1000.0
                panel.animator().alphaValue = 0.0
            }, completionHandler: { [weak self] in
                Task { @MainActor in
                    guard let self, !self.isVisible else { return }
                    self.panel.orderOut(nil)
                    self.panel.alphaValue = 1.0
                }
            })
        } else {
            panel.orderOut(nil)
        }
    }

    private func cancelShowDelay() {
        showDelayWorkItem?.cancel()
        showDelayWorkItem = nil
    }

    private func stepSelection(forward: Bool) {
        guard !displayedWindows.isEmpty else { return }
        if forward {
            selectedIndex = (selectedIndex + 1) % displayedWindows.count
        } else {
            selectedIndex = (selectedIndex - 1 + displayedWindows.count) % displayedWindows.count
        }
    }

    private func refreshWindowsWhileOpen() {
        guard isSessionActive else { return }
        let currentID = displayedWindows.indices.contains(selectedIndex) ? displayedWindows[selectedIndex].id : nil
        filterContext = WindowManager.shared.currentFilterContext()
        allCapturedWindows = WindowManager.shared.enumerateWindows()
        reapplyFilter(preserveSelectionID: currentID)
        requestThumbnailsForDisplayedWindows()
        resizeAndCenterPanel()
    }

    private func reapplyFilter(preserveSelectionID: UInt32?) {
        let settings = SettingsStore.shared.settings
        let byID = Dictionary(uniqueKeysWithValues: allCapturedWindows.map { ($0.id, $0) })
        let filteredMeta = WindowFilter.apply(
            windows: allCapturedWindows.map(\.metadata),
            profile: activeProfile,
            blacklist: settings.blacklist,
            context: filterContext,
            searchQuery: searchQuery
        )

        displayedWindows = filteredMeta.compactMap { byID[$0.id] }

        if displayedWindows.isEmpty {
            selectedIndex = 0
        } else if let preserveID = preserveSelectionID,
                  let idx = displayedWindows.firstIndex(where: { $0.id == preserveID }) {
            selectedIndex = idx
        } else {
            selectedIndex = min(selectedIndex, displayedWindows.count - 1)
        }

        if isVisible {
            resizeAndCenterPanel()
        }
    }

    private func requestThumbnailsForDisplayedWindows() {
        let ids = displayedWindows.map(\.id)
        ThumbnailCapturer.shared.captureThumbnails(for: ids) { [weak self] wid, image in
            guard let self else { return }
            if let allIdx = self.allCapturedWindows.firstIndex(where: { $0.id == wid }) {
                self.allCapturedWindows[allIdx].thumbnail = image
            }
            if let dispIdx = self.displayedWindows.firstIndex(where: { $0.id == wid }) {
                self.displayedWindows[dispIdx].thumbnail = image
            }
        }
    }

    private func applyThemeAppearance() {
        switch SettingsStore.shared.settings.appearance.theme {
        case .system:
            panel.appearance = nil
        case .dark:
            panel.appearance = NSAppearance(named: .darkAqua)
        case .light:
            panel.appearance = NSAppearance(named: .aqua)
        }
    }

    public func resizeAndCenterPanel() {
        let settings = SettingsStore.shared.settings
        let screen = panel.targetScreen(for: settings.appearance.showOnScreen)
        let visible = screen.visibleFrame
        screenBounds = visible.size

        let maxW = visible.width * CGFloat(settings.appearance.maxScreenWidthFraction)
        let maxH = visible.height * CGFloat(settings.appearance.maxScreenHeightFraction)
        let chromeHeight: CGFloat = (settings.searchActivationMode == .alwaysVisible || isSearchFocused) ? 104 : 62

        let desiredSize: NSSize
        switch activeStyle {
        case .thumbnails:
            let layout = AutoSizeLayout.compute(
                windows: displayedWindows.map(\.metadata),
                maxWidth: maxW - 32,
                maxHeight: maxH - chromeHeight - 24,
                appearance: settings.appearance
            )
            let w = min(max(layout.contentWidth + 36, 460), maxW)
            let h = min(max(layout.contentHeight + chromeHeight + 28, 190), maxH)
            desiredSize = NSSize(width: w, height: h)

        case .appIcons:
            let itemSize = CGFloat(settings.appearance.appIconSize) + 34
            let count = max(displayedWindows.count, 1)
            let perRow = max(1, Int((maxW - 36) / (itemSize + 10)))
            let cols = min(count, perRow)
            let rows = Int(ceil(Double(count) / Double(perRow)))
            let w = min(max(CGFloat(cols) * (itemSize + 10) + 36, 460), maxW)
            let h = min(max(CGFloat(rows) * (itemSize + 14) + chromeHeight + 56, 200), maxH)
            desiredSize = NSSize(width: w, height: h)

        case .titles:
            let rowH: CGFloat = 46
            let listH = CGFloat(max(displayedWindows.count, 1)) * rowH + 16
            let w = min(max(660, maxW * 0.56), maxW)
            let h = min(max(listH + chromeHeight + 28, 220), maxH)
            desiredSize = NSSize(width: w, height: h)
        }

        panel.positionCentered(size: desiredSize, on: screen)
    }

    private func installOutsideClickMonitor() {
        removeOutsideClickMonitor()
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isVisible else { return }
                let mouseLoc = NSEvent.mouseLocation
                if !self.panel.frame.contains(mouseLoc) {
                    self.cancelSession()
                }
            }
        }
    }

    private func removeOutsideClickMonitor() {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
    }
}
