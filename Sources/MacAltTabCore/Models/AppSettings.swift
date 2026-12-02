import Foundation

public enum SwitcherStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case thumbnails
    case appIcons
    case titles

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .thumbnails: return "Thumbnails"
        case .appIcons: return "App Icons"
        case .titles: return "Titles"
        }
    }

    public var summary: String {
        switch self {
        case .thumbnails: return "Live window previews in a responsive grid"
        case .appIcons: return "Compact macOS-style app icon bar with window titles"
        case .titles: return "Vertical list with full window titles and status pills"
        }
    }
}

public enum SwitcherTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case dark
    case light

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .system: return "System"
        case .dark: return "Dark"
        case .light: return "Light"
        }
    }
}

public enum ShowOnScreen: String, Codable, CaseIterable, Identifiable, Sendable {
    case activeScreen
    case screenWithMouse
    case primaryScreen

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .activeScreen: return "Active screen"
        case .screenWithMouse: return "Screen with mouse"
        case .primaryScreen: return "Primary screen"
        }
    }
}

public enum AppsFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case allApps
    case activeApp

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .allApps: return "All apps"
        case .activeApp: return "Active app only"
        }
    }
}

public enum SpacesFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case allSpaces
    case visibleSpaces

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .allSpaces: return "All Spaces"
        case .visibleSpaces: return "Current Space only"
        }
    }
}

public enum ScreensFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case allScreens
    case activeScreen
    case screenWithMouse

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .allScreens: return "All screens"
        case .activeScreen: return "Active screen only"
        case .screenWithMouse: return "Screen with mouse"
        }
    }
}

public enum WindowStateFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case show
    case showAtEnd
    case hide

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .show: return "Show"
        case .showAtEnd: return "Show at end"
        case .hide: return "Hide"
        }
    }
}

public enum WindowOrder: String, Codable, CaseIterable, Identifiable, Sendable {
    case recentlyUsed
    case alphabetical
    case spaceOrder

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .recentlyUsed: return "Recently used"
        case .alphabetical: return "Alphabetical"
        case .spaceOrder: return "By Space"
        }
    }
}

public enum SearchActivationMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case alwaysVisible
    case onDemand

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .alwaysVisible: return "Always show search bar"
        case .onDemand: return "Show on ⌘F or /"
        }
    }
}

public enum MenuBarIconStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case normal
    case monochrome
    case hidden

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .normal: return "Default icon"
        case .monochrome: return "Minimal icon"
        case .hidden: return "Hidden"
        }
    }
}

public struct ShortcutProfile: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var isEnabled: Bool
    public var combo: ShortcutCombo
    public var appsFilter: AppsFilter
    public var spacesFilter: SpacesFilter
    public var screensFilter: ScreensFilter
    public var minimizedFilter: WindowStateFilter
    public var hiddenFilter: WindowStateFilter
    public var showFullscreen: Bool
    public var windowOrder: WindowOrder
    public var styleOverride: SwitcherStyle?
    public var openInSearchMode: Bool

    public init(
        id: String,
        name: String,
        isEnabled: Bool = true,
        combo: ShortcutCombo,
        appsFilter: AppsFilter = .allApps,
        spacesFilter: SpacesFilter = .allSpaces,
        screensFilter: ScreensFilter = .allScreens,
        minimizedFilter: WindowStateFilter = .showAtEnd,
        hiddenFilter: WindowStateFilter = .showAtEnd,
        showFullscreen: Bool = true,
        windowOrder: WindowOrder = .recentlyUsed,
        styleOverride: SwitcherStyle? = nil,
        openInSearchMode: Bool = false
    ) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.combo = combo
        self.appsFilter = appsFilter
        self.spacesFilter = spacesFilter
        self.screensFilter = screensFilter
        self.minimizedFilter = minimizedFilter
        self.hiddenFilter = hiddenFilter
        self.showFullscreen = showFullscreen
        self.windowOrder = windowOrder
        self.styleOverride = styleOverride
        self.openInSearchMode = openInSearchMode
    }

    public static let defaultProfiles: [ShortcutProfile] = [
        ShortcutProfile(
            id: "shortcut-1",
            name: "Shortcut 1 — Command+Tab (All Windows)",
            isEnabled: true,
            combo: ShortcutCombo(holdModifiers: .command, keyCode: KeyCode.tab),
            appsFilter: .allApps,
            spacesFilter: .allSpaces,
            screensFilter: .allScreens,
            minimizedFilter: .showAtEnd,
            hiddenFilter: .showAtEnd,
            showFullscreen: true,
            windowOrder: .recentlyUsed,
            styleOverride: nil,
            openInSearchMode: false
        ),
        ShortcutProfile(
            id: "shortcut-2",
            name: "Shortcut 2 — Option+Tab (All Windows)",
            isEnabled: true,
            combo: ShortcutCombo(holdModifiers: .option, keyCode: KeyCode.tab),
            appsFilter: .allApps,
            spacesFilter: .allSpaces,
            screensFilter: .allScreens,
            minimizedFilter: .showAtEnd,
            hiddenFilter: .showAtEnd,
            showFullscreen: true,
            windowOrder: .recentlyUsed,
            styleOverride: nil,
            openInSearchMode: false
        ),
        ShortcutProfile(
            id: "shortcut-3",
            name: "Shortcut 3 — Active App Windows",
            isEnabled: true,
            combo: ShortcutCombo(holdModifiers: .command, keyCode: KeyCode.grave),
            appsFilter: .activeApp,
            spacesFilter: .allSpaces,
            screensFilter: .allScreens,
            minimizedFilter: .show,
            hiddenFilter: .show,
            showFullscreen: true,
            windowOrder: .recentlyUsed,
            styleOverride: nil,
            openInSearchMode: false
        ),
        ShortcutProfile(
            id: "shortcut-4",
            name: "Shortcut 4 — Active Space & Screen",
            isEnabled: true,
            combo: ShortcutCombo(holdModifiers: .control, keyCode: KeyCode.tab),
            appsFilter: .allApps,
            spacesFilter: .visibleSpaces,
            screensFilter: .activeScreen,
            minimizedFilter: .hide,
            hiddenFilter: .hide,
            showFullscreen: true,
            windowOrder: .recentlyUsed,
            styleOverride: nil,
            openInSearchMode: false
        ),
        ShortcutProfile(
            id: "shortcut-5",
            name: "Shortcut 5 — Quick Search",
            isEnabled: true,
            combo: ShortcutCombo(holdModifiers: [.option, .shift], keyCode: KeyCode.space),
            appsFilter: .allApps,
            spacesFilter: .allSpaces,
            screensFilter: .allScreens,
            minimizedFilter: .show,
            hiddenFilter: .show,
            showFullscreen: true,
            windowOrder: .recentlyUsed,
            styleOverride: .titles,
            openInSearchMode: true
        )
    ]
}

public enum BlacklistHideMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case always
    case whenNoOpenWindow

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .none: return "Never hide"
        case .always: return "Always hide"
        case .whenNoOpenWindow: return "When no windows"
        }
    }
}

public enum BlacklistIgnoreMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case always
    case whenFullscreen

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .none: return "Active"
        case .always: return "Ignore shortcuts"
        case .whenFullscreen: return "Ignore in fullscreen"
        }
    }
}

public struct BlacklistRule: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var bundleIdentifier: String
    public var appName: String
    public var hideMode: BlacklistHideMode
    public var ignoreMode: BlacklistIgnoreMode

    public init(
        id: UUID = UUID(),
        bundleIdentifier: String,
        appName: String,
        hideMode: BlacklistHideMode = .always,
        ignoreMode: BlacklistIgnoreMode = .none
    ) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.hideMode = hideMode
        self.ignoreMode = ignoreMode
    }

    public static let defaultRules: [BlacklistRule] = [
        BlacklistRule(
            bundleIdentifier: "com.apple.dock",
            appName: "Dock",
            hideMode: .always,
            ignoreMode: .none
        ),
        BlacklistRule(
            bundleIdentifier: "com.apple.WindowManager",
            appName: "WindowManager",
            hideMode: .always,
            ignoreMode: .none
        ),
        BlacklistRule(
            bundleIdentifier: "com.apple.notificationcenterui",
            appName: "Notification Center",
            hideMode: .always,
            ignoreMode: .none
        )
    ]
}

public struct AppearanceSettings: Codable, Hashable, Sendable {
    public var style: SwitcherStyle
    public var theme: SwitcherTheme
    public var showOnScreen: ShowOnScreen
    public var autoSizeThumbnails: Bool
    public var maxScreenWidthFraction: Double
    public var maxScreenHeightFraction: Double
    public var manualThumbnailWidth: Double
    public var manualThumbnailHeight: Double
    public var maxRows: Int
    public var appIconSize: Double
    public var titleFontSize: Double
    public var cornerRadius: Double
    public var showAppBadges: Bool
    public var showStatusBadges: Bool
    public var showHoverActions: Bool
    public var showWindowCountOnIcons: Bool

    public init(
        style: SwitcherStyle = .thumbnails,
        theme: SwitcherTheme = .system,
        showOnScreen: ShowOnScreen = .activeScreen,
        autoSizeThumbnails: Bool = true,
        maxScreenWidthFraction: Double = 0.82,
        maxScreenHeightFraction: Double = 0.72,
        manualThumbnailWidth: Double = 230,
        manualThumbnailHeight: Double = 148,
        maxRows: Int = 4,
        appIconSize: Double = 56,
        titleFontSize: Double = 12,
        cornerRadius: Double = 16,
        showAppBadges: Bool = true,
        showStatusBadges: Bool = true,
        showHoverActions: Bool = true,
        showWindowCountOnIcons: Bool = true
    ) {
        self.style = style
        self.theme = theme
        self.showOnScreen = showOnScreen
        self.autoSizeThumbnails = autoSizeThumbnails
        self.maxScreenWidthFraction = maxScreenWidthFraction
        self.maxScreenHeightFraction = maxScreenHeightFraction
        self.manualThumbnailWidth = manualThumbnailWidth
        self.manualThumbnailHeight = manualThumbnailHeight
        self.maxRows = maxRows
        self.appIconSize = appIconSize
        self.titleFontSize = titleFontSize
        self.cornerRadius = cornerRadius
        self.showAppBadges = showAppBadges
        self.showStatusBadges = showStatusBadges
        self.showHoverActions = showHoverActions
        self.showWindowCountOnIcons = showWindowCountOnIcons
    }
}

public struct AppSettings: Codable, Hashable, Sendable {
    public var launchAtLogin: Bool
    public var menuBarIconStyle: MenuBarIconStyle
    public var showDelayMs: Int
    public var fadeOutAnimationMs: Int
    public var hoverToSelect: Bool
    public var searchActivationMode: SearchActivationMode
    public var appearance: AppearanceSettings
    public var shortcuts: [ShortcutProfile]
    public var blacklist: [BlacklistRule]

    public init(
        launchAtLogin: Bool = false,
        menuBarIconStyle: MenuBarIconStyle = .normal,
        showDelayMs: Int = 100,
        fadeOutAnimationMs: Int = 80,
        hoverToSelect: Bool = false,
        searchActivationMode: SearchActivationMode = .alwaysVisible,
        appearance: AppearanceSettings = AppearanceSettings(),
        shortcuts: [ShortcutProfile] = ShortcutProfile.defaultProfiles,
        blacklist: [BlacklistRule] = BlacklistRule.defaultRules
    ) {
        self.launchAtLogin = launchAtLogin
        self.menuBarIconStyle = menuBarIconStyle
        self.showDelayMs = showDelayMs
        self.fadeOutAnimationMs = fadeOutAnimationMs
        self.hoverToSelect = hoverToSelect
        self.searchActivationMode = searchActivationMode
        self.appearance = appearance
        self.shortcuts = shortcuts
        self.blacklist = blacklist
    }

    public static let `default` = AppSettings()
}

public final class SettingsStore: ObservableObject {
    public static let shared = SettingsStore()

    private let userDefaults: UserDefaults
    private let storageKey = "com.local.macalttab.settings.v1"

    @Published public var settings: AppSettings {
        didSet {
            save()
            onChange?(settings)
        }
    }

    public var onChange: ((AppSettings) -> Void)?

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        if let data = userDefaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = .default
        }
    }

    public func save() {
        if let data = try? JSONEncoder().encode(settings) {
            userDefaults.set(data, forKey: storageKey)
        }
    }

    public func resetToDefaults() {
        settings = .default
    }
}
