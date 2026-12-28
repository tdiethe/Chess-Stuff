import XCTest
@testable import XiangqiKit

final class PuzzleTests: XCTestCase {
    /// The cannon on h2 slides behind the one on e5: a textbook double-cannon mate.
    private let doubleCannon = Position(fen: "3aka3/9/9/9/4C4/9/9/7C1/9/3K5 w")!

    func testDoubleCannonMateInOne() {
        let move = Move(ucci: "h2e2")!
        XCTAssertEqual(MateSolver().shortestMate(doubleCannon, limit: 3), 1)
        XCTAssertTrue(MateSolver().winningMoves(doubleCannon, within: 1).contains(move))
        XCTAssertEqual(MatePattern(mated: doubleCannon.playing(move)), .doubleCannon)
    }

    func testNoMateIsReportedAsNil() {
        XCTAssertNil(MateSolver().shortestMate(.start, limit: 4))
    }

    /// Independent proof without the solver's transposition table.
    private func proves(_ p: Position, _ n: Int) -> Bool {
        guard n > 0 else { return false }
        return p.legalMoves().contains { m in
            let q = p.playing(m)
            guard q.isInCheck(q.sideToMove) else { return false }
            return q.legalMoves().allSatisfy { proves(q.playing($0), n - 1) }
        }
    }

    func testEveryPuzzleIsSound() throws {
        let puzzles = PuzzleLibrary.all
        XCTAssertGreaterThan(puzzles.count, 50)
        XCTAssertEqual(Set(puzzles.map(\.id)).count, puzzles.count)
        XCTAssertEqual(Set(puzzles.map(\.fen)).count, puzzles.count)
        for puzzle in puzzles {
            let start = try XCTUnwrap(Position(fen: puzzle.fen), puzzle.id)
            XCTAssertEqual(start.sideToMove, .red, puzzle.id)
            XCTAssertFalse(start.isInCheck(.black), puzzle.id)
            let solver = MateSolver()
            XCTAssertEqual(solver.shortestMate(start, limit: puzzle.mateIn), puzzle.mateIn, puzzle.id)
            XCTAssertEqual(solver.winningMoves(start, within: puzzle.mateIn).map(\.description),
                           [puzzle.solution[0]], "\(puzzle.id): first move must be unique")
            if puzzle.mateIn <= 3 {
                XCTAssertTrue(proves(start, puzzle.mateIn), puzzle.id)
                XCTAssertFalse(proves(start, puzzle.mateIn - 1), puzzle.id)
            }

            XCTAssertEqual(puzzle.solution.count, puzzle.mateIn * 2 - 1, puzzle.id)
            var p = start
            for ucci in puzzle.solution {
                let move = try XCTUnwrap(Move(ucci: ucci))
                XCTAssertTrue(p.isLegal(move), "\(puzzle.id) \(ucci)")
                p = p.playing(move)
            }
            XCTAssertEqual(MatePattern(mated: p), puzzle.pattern, puzzle.id)
        }
    }

    func testFollowingHintsSolvesEveryPuzzle() throws {
        for puzzle in PuzzleLibrary.all {
            var session = try XCTUnwrap(PuzzleSession(puzzle))
            for _ in 0..<puzzle.mateIn {
                let outcome = session.attempt(try XCTUnwrap(session.hint(), puzzle.id))
                if case .correct = outcome { continue }
                XCTAssertEqual(outcome, .solved, puzzle.id)
            }
            XCTAssertTrue(session.isSolved, puzzle.id)
        }
    }

    func testWrongMovesDoNotAdvanceTheSession() throws {
        let puzzle = try XCTUnwrap(PuzzleLibrary.puzzles(mateIn: 2).first)
        var session = try XCTUnwrap(PuzzleSession(puzzle))
        let start = session.position
        let checks = MateSolver.checkingMoves(start)
        let wrongCheck = try XCTUnwrap(checks.first { $0.description != puzzle.solution[0] })
        let quiet = try XCTUnwrap(start.legalMoves().first { !checks.contains($0) })
        XCTAssertEqual(session.attempt(wrongCheck), .tooSlow)
        XCTAssertEqual(session.attempt(quiet), .notCheck)
        XCTAssertEqual(session.attempt(Move(ucci: "a0i9")!), .illegal)
        XCTAssertEqual(session.position, start)
        XCTAssertEqual(session.movesLeft, 2)
    }

    func testDailyVisitsEveryPuzzleOnce() {
        let count = PuzzleLibrary.all.count
        let ids = (0..<count).compactMap { PuzzleLibrary.daily(dayNumber: 20_000 + $0)?.id }
        XCTAssertEqual(Set(ids).count, count)
    }

    func testStreak() {
        XCTAssertEqual(Streak.length(days: [], today: 10), 0)
        XCTAssertEqual(Streak.length(days: [8, 9, 10], today: 10), 3)
        XCTAssertEqual(Streak.length(days: [8, 9], today: 10), 2, "today still to play")
        XCTAssertEqual(Streak.length(days: [7, 8], today: 10), 0)
    }
}
