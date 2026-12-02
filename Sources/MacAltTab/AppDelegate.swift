import AppKit
import SwiftUI
import MacAltTabCore

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var permissionsWindow: NSWindow?
    private var aboutWindow: NSWindow?
    private var debugLogsWindow: NSWindow?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSApp.applicationIconImage = AppIconGenerator.appIcon(size: 256)

        DebugLogger.shared.log("MacAltTab started", level: .info, category: "Lifecycle")

        setupMenuBar()

        // Wire shortcut engine to SwitcherController
        ShortcutManager.shared.delegate = SwitcherController.shared

        // React to settings updates live
        SettingsStore.shared.onChange = { [weak self] _ in
            Task { @MainActor in
                self?.refreshMenuBarVisibility()
            }
        }

        // Start permission monitoring & auto-start event tap as soon as Accessibility is granted
        PermissionsManager.shared.onAccessibilityGranted = {
            _ = ShortcutManager.shared.start()
        }
        PermissionsManager.shared.startMonitoring()

        if PermissionsManager.shared.accessibilityGranted {
            _ = ShortcutManager.shared.start()
        } else {
            DebugLogger.shared.log("Opening Permissions window (Accessibility required for ⌘Tab)", level: .warning, category: "Permissions")
            showPermissionsWindow()
        }
    }

    public func applicationWillTerminate(_ notification: Notification) {
        ShortcutManager.shared.stop()
        PermissionsManager.shared.stopMonitoring()
    }

    // MARK: - Menu Bar

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        refreshMenuBarVisibility()

        let menu = NSMenu()

        let showItem = NSMenuItem(title: "Show", action: #selector(handleShowSwitcher), keyEquivalent: "")
        showItem.image = NSImage(systemSymbolName: "eye", accessibilityDescription: "Show")
        showItem.target = self
        menu.addItem(showItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(handleOpenSettings), keyEquivalent: ",")
        settingsItem.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: "Settings")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let permissionsItem = NSMenuItem(title: "Check permissions…", action: #selector(handleOpenPermissions), keyEquivalent: "")
        permissionsItem.image = NSImage(systemSymbolName: "hand.raised", accessibilityDescription: "Permissions")
        permissionsItem.target = self
        menu.addItem(permissionsItem)

        menu.addItem(.separator())

        let aboutItem = NSMenuItem(title: "About MacAltTab", action: #selector(handleOpenAbout), keyEquivalent: "")
        aboutItem.image = NSImage(systemSymbolName: "info.circle", accessibilityDescription: "About")
        aboutItem.target = self
        menu.addItem(aboutItem)

        let logsItem = NSMenuItem(title: "Debug Logs", action: #selector(handleOpenDebugLogs), keyEquivalent: "")
        logsItem.image = NSImage(systemSymbolName: "doc.text", accessibilityDescription: "Debug Logs")
        logsItem.target = self
        menu.addItem(logsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit MacAltTab", action: #selector(handleQuit), keyEquivalent: "q")
        quitItem.image = NSImage(systemSymbolName: "xmark.square", accessibilityDescription: "Quit")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
    }

    private func refreshMenuBarVisibility() {
        guard let item = statusItem else { return }
        switch SettingsStore.shared.settings.menuBarIconStyle {
        case .normal:
            item.isVisible = true
            item.button?.image = AppIconGenerator.menuBarIcon(minimal: false)
            item.button?.toolTip = "MacAltTab"
        case .monochrome:
            item.isVisible = true
            item.button?.image = AppIconGenerator.menuBarIcon(minimal: true)
            item.button?.toolTip = "MacAltTab"
        case .hidden:
            item.isVisible = false
        }
    }

    // MARK: - Menu Actions

    @objc private func handleShowSwitcher() {
        SwitcherController.shared.showFromMenuBar()
    }

    @objc private func handleOpenSettings() {
        showSettingsWindow()
    }

    @objc private func handleOpenPermissions() {
        showPermissionsWindow()
    }

    @objc private func handleOpenAbout() {
        showAboutWindow()
    }

    @objc private func handleOpenDebugLogs() {
        showDebugLogsWindow()
    }

    @objc private func handleQuit() {
        NSApp.terminate(nil)
    }

    // MARK: - Auxiliary Windows

    public func showSettingsWindow() {
        if let window = settingsWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let view = SettingsView(settingsStore: SettingsStore.shared, permissions: PermissionsManager.shared)
        let window = makeWindow(title: "MacAltTab Settings", rootView: view)
        settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    public func showPermissionsWindow() {
        PermissionsManager.shared.refresh()
        if let window = permissionsWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let view = PermissionsContentView(permissions: PermissionsManager.shared)
        let window = makeWindow(title: "MacAltTab Permissions", rootView: view)
        permissionsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    public func showAboutWindow() {
        if let window = aboutWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = makeWindow(title: "About MacAltTab", rootView: AboutView())
        aboutWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    public func showDebugLogsWindow() {
        if let window = debugLogsWindow {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = makeWindow(title: "MacAltTab Debug Logs", rootView: DebugLogsView(logger: DebugLogger.shared))
        debugLogsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow<V: View>(title: String, rootView: V) -> NSWindow {
        let hosting = NSHostingController(rootView: rootView)
        let window = NSWindow(contentViewController: hosting)
        window.title = title
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}
