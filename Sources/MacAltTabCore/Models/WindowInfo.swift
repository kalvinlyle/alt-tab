import Foundation
import CoreGraphics

public struct WindowMetadata: Identifiable, Hashable, Sendable {
    public let id: UInt32
    public let ownerPID: Int32
    public let appName: String
    public let bundleIdentifier: String?
    public let title: String
    public let bounds: CGRect
    public let screenID: UInt32
    public let spaceIndex: Int
    public let isMinimized: Bool
    public let isHidden: Bool
    public let isFullscreen: Bool
    public let isOnCurrentSpace: Bool
    public let isTabbed: Bool

    public init(
        id: UInt32,
        ownerPID: Int32,
        appName: String,
        bundleIdentifier: String?,
        title: String,
        bounds: CGRect,
        screenID: UInt32,
        spaceIndex: Int = 1,
        isMinimized: Bool = false,
        isHidden: Bool = false,
        isFullscreen: Bool = false,
        isOnCurrentSpace: Bool = true,
        isTabbed: Bool = false
    ) {
        self.id = id
        self.ownerPID = ownerPID
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.title = title
        self.bounds = bounds
        self.screenID = screenID
        self.spaceIndex = spaceIndex
        self.isMinimized = isMinimized
        self.isHidden = isHidden
        self.isFullscreen = isFullscreen
        self.isOnCurrentSpace = isOnCurrentSpace
        self.isTabbed = isTabbed
    }

    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? appName : trimmed
    }

    public var aspectRatio: CGFloat {
        guard bounds.height > 1 else { return 16.0 / 10.0 }
        let ratio = bounds.width / bounds.height
        return min(max(ratio, 0.5), 3.0)
    }
}
