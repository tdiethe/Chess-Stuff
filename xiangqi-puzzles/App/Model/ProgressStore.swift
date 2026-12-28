import Foundation
import Observation
import XiangqiKit

/// Solved puzzles and daily streak, kept in UserDefaults on the device.
@MainActor
@Observable
final class ProgressStore {
    enum Result: String, Codable {
        /// Solved without a mistake or a hint.
        case clean
        case assisted
    }

    private struct Saved: Codable {
        var results: [String: Result] = [:]
        var dailyDays: Set<Int> = []
    }

    private static let key = "progress.v1"
    private let defaults: UserDefaults
    private var saved: Saved

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let data = defaults.data(forKey: Self.key)
        saved = data.flatMap { try? JSONDecoder().decode(Saved.self, from: $0) } ?? Saved()
    }

    static var today: Int { PuzzleLibrary.dayNumber(for: Date()) }

    var streak: Int { Streak.length(days: saved.dailyDays, today: Self.today) }
    var solvedTodaysPuzzle: Bool { saved.dailyDays.contains(Self.today) }

    func result(for puzzle: Puzzle) -> Result? { saved.results[puzzle.id] }

    func solvedCount(in puzzles: [Puzzle]) -> Int {
        puzzles.filter { saved.results[$0.id] != nil }.count
    }

    /// `dailyDay` is the day whose daily puzzle this was, if any.
    func recordSolved(_ puzzle: Puzzle, clean: Bool, dailyDay: Int?) {
        if clean {
            saved.results[puzzle.id] = .clean
        } else if saved.results[puzzle.id] == nil {
            saved.results[puzzle.id] = .assisted
        }
        if let dailyDay { saved.dailyDays.insert(dailyDay) }
        save()
    }

    func reset() {
        saved = Saved()
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(saved) { defaults.set(data, forKey: Self.key) }
    }
}
