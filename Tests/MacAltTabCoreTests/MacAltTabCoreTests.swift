import Foundation
import Testing
@testable import MacAltTabCore

@Suite("MacAltTabCore")
struct MacAltTabCoreTests {

    @Test("FuzzySearch ranks exact > prefix > substring > fuzzy > none")
    func fuzzySearchRankingOrder() {
        let exact = FuzzySearch.score(query: "Safari", candidate: "Safari")
        let prefix = FuzzySearch.score(query: "Safari", candidate: "Safari Technology Preview")
        let substring = FuzzySearch.score(query: "Safari", candidate: "My Safari Window")
        let fuzzy = FuzzySearch.score(query: "sfr", candidate: "Safari")
        let noMatch = FuzzySearch.score(query: "chrome", candidate: "Safari")

        #expect(exact != nil)
        #expect(prefix != nil)
        #expect(substring != nil)
        #expect(fuzzy != nil)
        #expect(noMatch == nil)

        #expect(exact! > prefix!)
        #expect(prefix! > substring!)
        #expect(substring! > fuzzy!)
    }

    @Test("FuzzySearch matches across app name and window title")
    func fuzzySearchMultiTokenAndWindowMatch() {
        let window = WindowMetadata(
            id: 1,
            ownerPID: 100,
            appName: "Visual Studio Code",
            bundleIdentifier: "com.microsoft.VSCode",
            title: "SwitcherView.swift — MacAltTab",
            bounds: CGRect(x: 0, y: 0, width: 1200, height: 800),
            screenID: 1
        )

        #expect(FuzzySearch.match(query: "code switcher", window: window) != nil)
        #expect(FuzzySearch.match(query: "svs", window: window) != nil)
        #expect(FuzzySearch.match(query: "photoshop", window: window) == nil)
    }

    @Test("WindowFilter respects MRU order and showAtEnd for minimized windows")
    func windowFilterMRUAndShowAtEnd() {
        let windows = [
            WindowMetadata(id: 10, ownerPID: 1, appName: "Finder", bundleIdentifier: "com.apple.finder", title: "Desktop", bounds: CGRect(x: 0, y: 0, width: 800, height: 600), screenID: 1, isMinimized: true),
            WindowMetadata(id: 20, ownerPID: 2, appName: "Safari", bundleIdentifier: "com.apple.Safari", title: "Docs", bounds: CGRect(x: 0, y: 0, width: 1200, height: 800), screenID: 1),
            WindowMetadata(id: 30, ownerPID: 3, appName: "Terminal", bundleIdentifier: "com.apple.Terminal", title: "zsh", bounds: CGRect(x: 0, y: 0, width: 900, height: 600), screenID: 1)
        ]

        let profile = ShortcutProfile.defaultProfiles[0]
        let context = WindowFilterContext(activeAppPID: 3, activeScreenID: 1, mouseScreenID: 1, mruOrder: [30, 10, 20])
        let result = WindowFilter.apply(windows: windows, profile: profile, blacklist: [], context: context)

        #expect(result.map(\.id) == [30, 20, 10])
    }

    @Test("WindowFilter applies active app, current space, screen, and blacklist filters")
    func windowFilterActiveAppAndBlacklist() {
        let windows = [
            WindowMetadata(id: 1, ownerPID: 10, appName: "Safari", bundleIdentifier: "com.apple.Safari", title: "Tab 1", bounds: CGRect(x: 0, y: 0, width: 1000, height: 700), screenID: 1),
            WindowMetadata(id: 2, ownerPID: 10, appName: "Safari", bundleIdentifier: "com.apple.Safari", title: "Tab 2", bounds: CGRect(x: 0, y: 0, width: 1000, height: 700), screenID: 1),
            WindowMetadata(id: 3, ownerPID: 20, appName: "Dock", bundleIdentifier: "com.apple.dock", title: "Dock", bounds: CGRect(x: 0, y: 0, width: 1000, height: 80), screenID: 1),
            WindowMetadata(id: 4, ownerPID: 30, appName: "Slack", bundleIdentifier: "com.tinyspeck.slackmacgap", title: "General", bounds: CGRect(x: 0, y: 0, width: 1000, height: 700), screenID: 2, isOnCurrentSpace: false)
        ]

        let activeAppProfile = ShortcutProfile(
            id: "active",
            name: "Active App",
            combo: ShortcutCombo(holdModifiers: .command, keyCode: KeyCode.grave),
            appsFilter: .activeApp
        )
        let activeResult = WindowFilter.apply(
            windows: windows,
            profile: activeAppProfile,
            blacklist: BlacklistRule.defaultRules,
            context: WindowFilterContext(activeAppPID: 10, activeScreenID: 1, mouseScreenID: 1, mruOrder: [2, 1])
        )
        #expect(activeResult.map(\.id) == [2, 1])

        let currentSpaceProfile = ShortcutProfile(
            id: "space",
            name: "Current Space",
            combo: ShortcutCombo(holdModifiers: .control, keyCode: KeyCode.tab),
            spacesFilter: .visibleSpaces,
            screensFilter: .activeScreen
        )
        let spaceResult = WindowFilter.apply(
            windows: windows,
            profile: currentSpaceProfile,
            blacklist: BlacklistRule.defaultRules,
            context: WindowFilterContext(activeAppPID: 10, activeScreenID: 1, mouseScreenID: 1, mruOrder: [1, 2, 4])
        )
        #expect(spaceResult.map(\.id) == [1, 2])
    }

    @Test("Blacklist shortcut ignore rules handle always and fullscreen modes")
    func blacklistIgnoreShortcuts() {
        let rules = [
            BlacklistRule(bundleIdentifier: "com.game.fullscreen", appName: "Game", hideMode: .none, ignoreMode: .whenFullscreen),
            BlacklistRule(bundleIdentifier: "com.rdp.client", appName: "RDP", hideMode: .none, ignoreMode: .always)
        ]

        #expect(!WindowFilter.shouldIgnoreShortcuts(frontmostBundleID: "com.game.fullscreen", frontmostIsFullscreen: false, blacklist: rules))
        #expect(WindowFilter.shouldIgnoreShortcuts(frontmostBundleID: "com.game.fullscreen", frontmostIsFullscreen: true, blacklist: rules))
        #expect(WindowFilter.shouldIgnoreShortcuts(frontmostBundleID: "com.rdp.client", frontmostIsFullscreen: false, blacklist: rules))
    }

    @Test("AutoSizeLayout packs tiles proportionally within max bounds and maxRows")
    func autoSizeLayoutFitsWithinBounds() {
        let windows = (1...12).map { idx in
            WindowMetadata(
                id: UInt32(idx),
                ownerPID: Int32(idx),
                appName: "App \(idx)",
                bundleIdentifier: "com.test.app\(idx)",
                title: "Window \(idx)",
                bounds: CGRect(x: 0, y: 0, width: idx % 2 == 0 ? 1600 : 900, height: 900),
                screenID: 1
            )
        }

        var appearance = AppearanceSettings()
        appearance.autoSizeThumbnails = true
        appearance.maxRows = 3

        let result = AutoSizeLayout.compute(
            windows: windows,
            maxWidth: 1100,
            maxHeight: 620,
            appearance: appearance
        )

        let totalTiles = result.rows.reduce(0) { $0 + $1.count }
        #expect(totalTiles == 12)
        #expect(result.contentWidth <= 1100)
        #expect(result.rows.count <= 3)
        #expect(result.contentHeight <= 620)
    }

    @Test("Fixed grid mode respects manual thumbnail dimensions")
    func fixedGridModeRespectsManualSize() {
        let windows = (1...5).map { idx in
            WindowMetadata(
                id: UInt32(idx),
                ownerPID: Int32(idx),
                appName: "App \(idx)",
                bundleIdentifier: nil,
                title: "Win \(idx)",
                bounds: CGRect(x: 0, y: 0, width: 1000, height: 700),
                screenID: 1
            )
        }

        var appearance = AppearanceSettings()
        appearance.autoSizeThumbnails = false
        appearance.manualThumbnailWidth = 200
        appearance.manualThumbnailHeight = 140

        let result = AutoSizeLayout.compute(windows: windows, maxWidth: 640, maxHeight: 500, appearance: appearance)
        #expect(result.rows.count == 2)
        #expect(result.rows[0].first?.width == 200)
        #expect(result.rows[0].first?.height == 140)
    }

    @Test("Default settings include Command+Tab primary shortcut and persist via UserDefaults")
    func defaultCommandTabShortcutAndPersistence() {
        let suiteName = "com.local.macalttab.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(userDefaults: defaults)
        #expect(store.settings.shortcuts.count == 5)
        #expect(store.settings.shortcuts[0].combo == ShortcutCombo(holdModifiers: .command, keyCode: KeyCode.tab))
        #expect(store.settings.shortcuts[0].combo.displayString == "⌘⇥")
        #expect(store.settings.shortcuts[1].combo.displayString == "⌥⇥")

        store.settings.appearance.style = .titles
        store.settings.showDelayMs = 40

        let reloaded = SettingsStore(userDefaults: defaults)
        #expect(reloaded.settings.appearance.style == .titles)
        #expect(reloaded.settings.showDelayMs == 40)
    }

    @Test("Modifier trigger matching supports Shift as reverse modifier")
    func modifierTriggerMatchingAllowsShiftReverse() {
        let cmd = ModifierFlags.command
        #expect(cmd.matchesTrigger(in: .maskCommand, allowExtraShift: true))
        #expect(cmd.matchesTrigger(in: [.maskCommand, .maskShift], allowExtraShift: true))
        #expect(!cmd.matchesTrigger(in: [.maskCommand, .maskAlternate], allowExtraShift: true))
        #expect(!cmd.matchesTrigger(in: .maskAlternate, allowExtraShift: true))
    }
}
