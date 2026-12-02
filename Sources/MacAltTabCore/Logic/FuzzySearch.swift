import Foundation

public struct SearchMatch: Equatable, Sendable {
    public let score: Int
    public let matchedTitle: Bool
    public let matchedApp: Bool

    public init(score: Int, matchedTitle: Bool, matchedApp: Bool) {
        self.score = score
        self.matchedTitle = matchedTitle
        self.matchedApp = matchedApp
    }
}

public enum FuzzySearch {
    /// Scores how well `query` matches `candidate`. Returns `nil` if it does not match.
    /// Higher score = stronger match.
    public static func score(query: String, candidate: String) -> Int? {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return 0 }

        let target = candidate.lowercased()
        guard !target.isEmpty else { return nil }

        // Exact match
        if target == q {
            return 10_000
        }

        // Prefix match
        if target.hasPrefix(q) {
            return 8_000 - (target.count - q.count)
        }

        // Word boundary prefix match (e.g. "code" in "Visual Studio Code")
        let words = target.split { !$0.isLetter && !$0.isNumber }
        if let wordIndex = words.firstIndex(where: { $0.hasPrefix(q) }) {
            return 6_000 - wordIndex * 25 - (target.count - q.count)
        }

        // Contiguous substring match
        if let range = target.range(of: q) {
            let offset = target.distance(from: target.startIndex, to: range.lowerBound)
            return 4_000 - offset * 10 - (target.count - q.count)
        }

        // Multi-token match: all space-separated tokens must appear
        let tokens = q.split(separator: " ").map(String.init)
        if tokens.count > 1 {
            var tokenScore = 3_000
            for token in tokens {
                guard let sub = target.range(of: token) else { return nil }
                let offset = target.distance(from: target.startIndex, to: sub.lowerBound)
                tokenScore -= offset * 2
            }
            return max(tokenScore, 500)
        }

        // Fuzzy subsequence match with bonuses for consecutive characters & word boundaries
        let qChars = Array(q)
        let tChars = Array(target)
        var qIdx = 0
        var consecutive = 0
        var totalScore = 1_000
        var firstMatchIndex: Int?

        for (tIdx, tChar) in tChars.enumerated() {
            if qIdx < qChars.count && tChar == qChars[qIdx] {
                if firstMatchIndex == nil {
                    firstMatchIndex = tIdx
                }
                consecutive += 1
                totalScore += consecutive * 35
                if tIdx == 0 || !tChars[tIdx - 1].isLetter && !tChars[tIdx - 1].isNumber {
                    totalScore += 50
                }
                qIdx += 1
            } else {
                consecutive = 0
            }
        }

        guard qIdx == qChars.count else { return nil }
        let spanPenalty = (firstMatchIndex ?? 0) * 5 + (tChars.count - qChars.count)
        return max(totalScore - spanPenalty, 1)
    }

    public static func match(query: String, window: WindowMetadata) -> SearchMatch? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return SearchMatch(score: 0, matchedTitle: false, matchedApp: false)
        }

        let appScore = score(query: trimmed, candidate: window.appName)
        let titleScore = score(query: trimmed, candidate: window.displayTitle)
        let combinedScore = score(query: trimmed, candidate: "\(window.appName) \(window.displayTitle)")

        let best = [appScore.map { $0 + 100 }, titleScore, combinedScore].compactMap { $0 }.max()
        guard let finalScore = best else { return nil }

        return SearchMatch(
            score: finalScore,
            matchedTitle: titleScore != nil,
            matchedApp: appScore != nil
        )
    }
}
