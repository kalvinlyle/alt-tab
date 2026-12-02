import Foundation
import CoreGraphics

public struct ModifierFlags: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: UInt64

    public init(rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public static let option  = ModifierFlags(rawValue: 1 << 0)
    public static let command = ModifierFlags(rawValue: 1 << 1)
    public static let control = ModifierFlags(rawValue: 1 << 2)
    public static let shift   = ModifierFlags(rawValue: 1 << 3)

    public var symbols: String {
        var result = ""
        if contains(.control) { result += "⌃" }
        if contains(.option) { result += "⌥" }
        if contains(.shift) { result += "⇧" }
        if contains(.command) { result += "⌘" }
        return result
    }

    public static func from(cgFlags: CGEventFlags) -> ModifierFlags {
        var result: ModifierFlags = []
        if cgFlags.contains(.maskAlternate) { result.insert(.option) }
        if cgFlags.contains(.maskCommand) { result.insert(.command) }
        if cgFlags.contains(.maskControl) { result.insert(.control) }
        if cgFlags.contains(.maskShift) { result.insert(.shift) }
        return result
    }

    public func matchesHold(in cgFlags: CGEventFlags) -> Bool {
        guard !isEmpty else { return false }
        let active = ModifierFlags.from(cgFlags: cgFlags)
        return active.isSuperset(of: self)
    }

    /// Checks whether the exact required hold modifiers are pressed, allowing Shift as a reverse modifier.
    public func matchesTrigger(in cgFlags: CGEventFlags, allowExtraShift: Bool = true) -> Bool {
        guard !isEmpty else { return false }
        var active = ModifierFlags.from(cgFlags: cgFlags)
        let required = self
        if allowExtraShift && !required.contains(.shift) {
            active.remove(.shift)
        }
        return active == required
    }
}

public enum KeyCode {
    public static let tab: UInt16 = 48
    public static let grave: UInt16 = 50      // `
    public static let escape: UInt16 = 53
    public static let returnKey: UInt16 = 36
    public static let keypadEnter: UInt16 = 76
    public static let space: UInt16 = 49
    public static let delete: UInt16 = 51
    public static let leftArrow: UInt16 = 123
    public static let rightArrow: UInt16 = 124
    public static let downArrow: UInt16 = 125
    public static let upArrow: UInt16 = 126

    public static let key1: UInt16 = 18
    public static let key2: UInt16 = 19
    public static let key3: UInt16 = 20
    public static let keyF: UInt16 = 3
    public static let keyH: UInt16 = 4
    public static let keyM: UInt16 = 46
    public static let keyQ: UInt16 = 12
    public static let keyW: UInt16 = 13
    public static let slash: UInt16 = 44

    private static let displayNames: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X",
        8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R",
        16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6",
        23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0",
        30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 36: "↩",
        37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",",
        44: "/", 45: "N", 46: "M", 47: ".", 48: "⇥", 49: "Space", 50: "`",
        51: "⌫", 53: "⎋", 96: "F5", 97: "F6", 98: "F7", 99: "F3",
        100: "F8", 101: "F9", 103: "F11", 109: "F10", 111: "F12",
        118: "F4", 120: "F2", 122: "F1",
        123: "←", 124: "→", 125: "↓", 126: "↑"
    ]

    public static func displayName(for keyCode: UInt16) -> String {
        displayNames[keyCode] ?? "Key(\(keyCode))"
    }
}

public struct ShortcutCombo: Codable, Hashable, Sendable {
    public var holdModifiers: ModifierFlags
    public var keyCode: UInt16

    public init(holdModifiers: ModifierFlags, keyCode: UInt16) {
        self.holdModifiers = holdModifiers
        self.keyCode = keyCode
    }

    public var displayString: String {
        "\(holdModifiers.symbols)\(KeyCode.displayName(for: keyCode))"
    }
}
