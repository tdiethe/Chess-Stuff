import Foundation

public struct Puzzle: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let fen: String
    public let mateIn: Int
    /// Main line in UCCI coordinates, attacker first.
    public let solution: [String]
    public let pattern: MatePattern
    /// True for beginner puzzles, which have only a few pieces.
    public let starter: Bool?

    public var isStarter: Bool { starter == true }

    public init(id: String, fen: String, mateIn: Int, solution: [String], pattern: MatePattern,
                starter: Bool? = nil) {
        self.id = id
        self.fen = fen
        self.mateIn = mateIn
        self.solution = solution
        self.pattern = pattern
        self.starter = starter
    }
}

public struct PuzzleLevel: Hashable, Identifiable, Sendable {
    /// 0 for the beginner level, otherwise the number of moves to mate.
    public let id: Int
    public let puzzles: [Puzzle]

    public var title: String { id == 0 ? "First steps" : "Mate in \(id)" }
}

/// The puzzles shipped with the app, ordered by level and then by difficulty.
public enum PuzzleLibrary {
    public static let all: [Puzzle] = {
        guard let url = Bundle.module.url(forResource: "puzzles", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let puzzles = try? JSONDecoder().decode([Puzzle].self, from: data) else {
            assertionFailure("puzzles.json is missing or malformed")
            return []
        }
        return puzzles
    }()

    public static let levels: [PuzzleLevel] = {
        let byLevel = Dictionary(grouping: all) { $0.isStarter ? 0 : $0.mateIn }
        return byLevel.keys.sorted().map { PuzzleLevel(id: $0, puzzles: byLevel[$0]!) }
    }()

    public static func level(of puzzle: Puzzle) -> PuzzleLevel? {
        levels.first { $0.puzzles.contains(puzzle) }
    }

    /// The full-board puzzles of one length; beginner puzzles are not included.
    public static func puzzles(mateIn n: Int) -> [Puzzle] { levels.first { $0.id == n }?.puzzles ?? [] }

    /// Daily puzzles stay within mate in 2, so that a streak is within everyone's reach.
    public static let dailyPool: [Puzzle] = all.filter { $0.mateIn <= 2 }

    /// Days since 1970 in the calendar's own time zone.
    public static func dayNumber(for date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        return Int((utc.date(from: parts)!.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    /// Everyone gets the same puzzle on the same day; none repeats until all have been used.
    public static func daily(dayNumber: Int) -> Puzzle? {
        let n = dailyPool.count
        guard n > 0 else { return nil }
        // Step by a number coprime to the count so consecutive days change level.
        var step = max(1, n * 3 / 8)
        while gcd(step, n) != 1 { step += 1 }
        return dailyPool[((dayNumber % n + n) % n) * step % n]
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
}
