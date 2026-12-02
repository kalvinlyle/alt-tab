import Foundation

public struct WindowFilterContext: Sendable {
    public let activeAppPID: Int32?
    public let activeScreenID: UInt32?
    public let mouseScreenID: UInt32?
    public let mruOrder: [UInt32]

    public init(
        activeAppPID: Int32? = nil,
        activeScreenID: UInt32? = nil,
        mouseScreenID: UInt32? = nil,
        mruOrder: [UInt32] = []
    ) {
        self.activeAppPID = activeAppPID
        self.activeScreenID = activeScreenID
        self.mouseScreenID = mouseScreenID
        self.mruOrder = mruOrder
    }
}

public enum WindowFilter {
    public static func shouldIgnoreShortcuts(
        frontmostBundleID: String?,
        frontmostIsFullscreen: Bool,
        blacklist: [BlacklistRule]
    ) -> Bool {
        guard let bundleID = frontmostBundleID else { return false }
        for rule in blacklist where rule.bundleIdentifier.caseInsensitiveCompare(bundleID) == .orderedSame {
            switch rule.ignoreMode {
            case .always:
                return true
            case .whenFullscreen:
                if frontmostIsFullscreen { return true }
            case .none:
                break
            }
        }
        return false
    }

    public static func apply(
        windows: [WindowMetadata],
        profile: ShortcutProfile,
        blacklist: [BlacklistRule],
        context: WindowFilterContext,
        searchQuery: String = ""
    ) -> [WindowMetadata] {
        let mruRank: [UInt32: Int] = Dictionary(
            uniqueKeysWithValues: context.mruOrder.enumerated().map { ($0.element, $0.offset) }
        )

        var filtered = windows.filter { win in
            // 1. Blacklist hide rules
            if let bundleID = win.bundleIdentifier {
                for rule in blacklist where rule.bundleIdentifier.caseInsensitiveCompare(bundleID) == .orderedSame {
                    if rule.hideMode == .always {
                        return false
                    }
                }
            }

            // 2. App filter
            if profile.appsFilter == .activeApp, let activePID = context.activeAppPID {
                if win.ownerPID != activePID {
                    return false
                }
            }

            // 3. Space filter
            if profile.spacesFilter == .visibleSpaces && !win.isOnCurrentSpace {
                return false
            }

            // 4. Screen filter
            switch profile.screensFilter {
            case .allScreens:
                break
            case .activeScreen:
                if let activeScreenID = context.activeScreenID, win.screenID != activeScreenID {
                    return false
                }
            case .screenWithMouse:
                if let mouseScreenID = context.mouseScreenID, win.screenID != mouseScreenID {
                    return false
                }
            }

            // 5. State filters
            if win.isMinimized && profile.minimizedFilter == .hide {
                return false
            }
            if win.isHidden && profile.hiddenFilter == .hide {
                return false
            }
            if win.isFullscreen && !profile.showFullscreen {
                return false
            }

            return true
        }

        // Base sorting
        let baseSort: (WindowMetadata, WindowMetadata) -> Bool = { lhs, rhs in
            // Handle "showAtEnd" grouping for minimized / hidden
            let lhsEndGroup = (lhs.isMinimized && profile.minimizedFilter == .showAtEnd)
                || (lhs.isHidden && profile.hiddenFilter == .showAtEnd)
            let rhsEndGroup = (rhs.isMinimized && profile.minimizedFilter == .showAtEnd)
                || (rhs.isHidden && profile.hiddenFilter == .showAtEnd)

            if lhsEndGroup != rhsEndGroup {
                return !lhsEndGroup
            }

            switch profile.windowOrder {
            case .recentlyUsed:
                let lhsRank = mruRank[lhs.id] ?? Int.max
                let rhsRank = mruRank[rhs.id] ?? Int.max
                if lhsRank != rhsRank {
                    return lhsRank < rhsRank
                }
                return lhs.appName.localizedCaseInsensitiveCompare(rhs.appName) == .orderedAscending

            case .alphabetical:
                let appCompare = lhs.appName.localizedCaseInsensitiveCompare(rhs.appName)
                if appCompare != .orderedSame {
                    return appCompare == .orderedAscending
                }
                return lhs.displayTitle.localizedCaseInsensitiveCompare(rhs.displayTitle) == .orderedAscending

            case .spaceOrder:
                if lhs.spaceIndex != rhs.spaceIndex {
                    return lhs.spaceIndex < rhs.spaceIndex
                }
                let lhsRank = mruRank[lhs.id] ?? Int.max
                let rhsRank = mruRank[rhs.id] ?? Int.max
                return lhsRank < rhsRank
            }
        }

        filtered.sort(by: baseSort)

        // Apply live fuzzy search if query is present
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else {
            return filtered
        }

        let scored: [(WindowMetadata, Int)] = filtered.compactMap { win in
            guard let match = FuzzySearch.match(query: trimmedQuery, window: win) else {
                return nil
            }
            return (win, match.score)
        }

        return scored
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 {
                    return lhs.1 > rhs.1
                }
                return baseSort(lhs.0, rhs.0)
            }
            .map { $0.0 }
    }
}
