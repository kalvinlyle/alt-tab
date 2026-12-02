import Foundation

public struct LogEntry: Identifiable, Hashable, Sendable {
    public enum Level: String, Sendable {
        case info = "INFO"
        case warning = "WARN"
        case error = "ERROR"
        case debug = "DEBUG"
    }

    public let id: UUID
    public let timestamp: Date
    public let level: Level
    public let category: String
    public let message: String

    public init(timestamp: Date = Date(), level: Level, category: String, message: String) {
        self.id = UUID()
        self.timestamp = timestamp
        self.level = level
        self.category = category
        self.message = message
    }

    public var formattedLine: String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullTime, .withFractionalSeconds]
        return "[\(formatter.string(from: timestamp))] [\(level.rawValue)] [\(category)] \(message)"
    }
}

public final class DebugLogger: ObservableObject {
    public static let shared = DebugLogger()

    private let lock = NSLock()
    private let maxEntries = 500
    @Published public private(set) var entries: [LogEntry] = []

    public init() {}

    public func log(_ message: String, level: LogEntry.Level = .info, category: String = "App") {
        let entry = LogEntry(level: level, category: category, message: message)
        lock.lock()
        var updated = entries
        updated.append(entry)
        if updated.count > maxEntries {
            updated.removeFirst(updated.count - maxEntries)
        }
        lock.unlock()

        if Thread.isMainThread {
            self.entries = updated
        } else {
            DispatchQueue.main.async {
                self.entries = updated
            }
        }
    }

    public func clear() {
        lock.lock()
        lock.unlock()
        DispatchQueue.main.async {
            self.entries = []
        }
    }

    public func exportText() -> String {
        entries.map(\.formattedLine).joined(separator: "\n")
    }
}
