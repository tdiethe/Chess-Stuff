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
        guard case .tooSlow(let reply) = session.attempt(wrongCheck) else { return XCTFail("should be too slow") }
        XCTAssertTrue(start.playing(wrongCheck).isLegal(reply))
        XCTAssertEqual(session.attempt(quiet), .notCheck)
        XCTAssertEqual(session.attempt(Move(ucci: "a0i9")!), .illegal)
        XCTAssertEqual(session.position, start)
        XCTAssertEqual(session.movesLeft, 2)
    }

    func testDailyVisitsItsWholePoolOnce() {
        let pool = PuzzleLibrary.dailyPool
        let days = (0..<pool.count).compactMap { PuzzleLibrary.daily(dayNumber: 20_000 + $0) }
        XCTAssertEqual(Set(days.map(\.id)).count, pool.count)
        XCTAssertTrue(days.allSatisfy { $0.mateIn <= 2 })
    }

    func testStartersAreSmallAndComeFirst() throws {
        let level = try XCTUnwrap(PuzzleLibrary.levels.first)
        XCTAssertEqual(level.id, 0)
        XCTAssertEqual(level.puzzles.count, 30)
        XCTAssertEqual(PuzzleLibrary.levels.map(\.id), [0, 1, 2, 3, 4, 5])
        XCTAssertFalse(PuzzleLibrary.puzzles(mateIn: 1).contains(where: \.isStarter))
        for puzzle in level.puzzles {
            let position = try XCTUnwrap(Position(fen: puzzle.fen))
            XCTAssertLessThanOrEqual(Square.all.filter { position[$0] != nil }.count, 8, puzzle.id)
            // A beginner may win any way they like, so nothing but the solution may end the game.
            XCTAssertEqual(position.legalMoves().filter { position.playing($0).isLost }.map(\.description),
                           puzzle.solution, puzzle.id)
        }
    }

    func testEscapeDescriptions() throws {
        func describe(_ fen: String, _ reply: String) throws -> String {
            let position = try XCTUnwrap(Position(fen: fen))
            let move = try XCTUnwrap(Move(ucci: reply))
            XCTAssertTrue(position.isInCheck(.black) && position.isLegal(move), fen)
            return position.describeEscape(move)
        }
        XCTAssertEqual(try describe("4k4/9/9/4R4/9/9/9/9/9/3K5 b", "e9f9"), "Black's General steps to safety")
        XCTAssertEqual(try describe("4k4/4R4/9/9/9/9/9/9/9/3K5 b", "e9e8"), "Black's General takes your Chariot")
        XCTAssertEqual(try describe("3ak4/9/9/4R4/9/9/9/9/9/3K5 b", "d9e8"), "Black's Advisor blocks the check")
        XCTAssertEqual(try describe("4k4/4n4/9/4C4/9/9/9/9/9/3K5 b", "e8g7"),
                       "Black's Horse moves away, so your Cannon has nothing to jump")
    }

    func testStreak() {
        XCTAssertEqual(Streak.length(days: [], today: 10), 0)
        XCTAssertEqual(Streak.length(days: [8, 9, 10], today: 10), 3)
        XCTAssertEqual(Streak.length(days: [8, 9], today: 10), 2, "today still to play")
        XCTAssertEqual(Streak.length(days: [7, 8], today: 10), 0)
    }

    func testPiecesAreNamedAsPrinted() {
        XCTAssertEqual(MoveNotation.label(for: Piece(.red, .chariot)), "Chariot 俥 (R)")
        XCTAssertEqual(MatePattern.chariot.prompt, "Mate with the Chariot 俥 (R)")
    }

    func testGeneralGuard() throws {
        func text(_ fen: String) throws -> String? { try XCTUnwrap(Position(fen: fen)).generalGuard?.explanation }
        XCTAssertEqual(try text("9/3k5/9/3R5/9/9/9/4K4/9/9 b"), "Black's General can't step right: it would face yours.")
        XCTAssertEqual(try text("9/5k3/9/5R3/9/9/9/4K4/9/9 b"), "Black's General can't step left: it would face yours.")
        XCTAssertEqual(try text("3k5/4R4/9/9/9/9/9/9/9/4K4 b"), nil, "the Chariot shields that file")
        XCTAssertEqual(try text("4k4/4R4/9/9/9/9/9/9/9/4K4 b"), "Black's General can't take the Chariot: it would face yours.")
        XCTAssertEqual(try text("4k4/9/9/9/9/9/9/9/9/4K4 b"), nil, "already facing")

        // Every claim made after a shipped puzzle must hold: that step really is illegal.
        var guarded = 0
        for puzzle in PuzzleLibrary.all {
            var position = try XCTUnwrap(Position(fen: puzzle.fen))
            for move in puzzle.solution { position = position.playing(try XCTUnwrap(Move(ucci: move))) }
            guard let found = position.generalGuard else { continue }
            guarded += 1
            XCTAssertEqual(found.general.file, found.step.to.file, puzzle.id)
            XCTAssertFalse(position.isLegal(found.step), puzzle.id)
        }
        print("GUARDED \(guarded) of \(PuzzleLibrary.all.count)")
        XCTAssertGreaterThan(guarded, 0)
    }

    /// The engine behind these isn't in the app, so check here everything the rules alone can show.
    func testEveryTacticIsSound() throws {
        let tactics = PuzzleLibrary.tactics
        XCTAssertGreaterThan(tactics.count, 20)
        XCTAssertEqual(Set((tactics + PuzzleLibrary.all).map(\.id)).count, tactics.count + PuzzleLibrary.all.count)
        XCTAssertEqual(Set(tactics.map(\.fen)).count, tactics.count)
        XCTAssertEqual(PuzzleLibrary.tacticLevels.flatMap(\.puzzles).count, tactics.count)
        for puzzle in tactics {
            let tactic = try XCTUnwrap(puzzle.tactic, puzzle.id)
            XCTAssertNil(puzzle.pattern, puzzle.id)
            XCTAssertEqual(puzzle.solution.count, puzzle.mateIn * 2 - 1, puzzle.id)
            XCTAssertEqual(tactic.answers.count, puzzle.mateIn, puzzle.id)
            var p = try XCTUnwrap(Position(fen: puzzle.fen), puzzle.id)
            XCTAssertEqual(p.sideToMove, .red, puzzle.id)
            XCTAssertFalse(p.isInCheck(.black), puzzle.id)
            for (ply, ucci) in puzzle.solution.enumerated() {
                let move = try XCTUnwrap(Move(ucci: ucci))
                XCTAssertTrue(p.isLegal(move), "\(puzzle.id) \(ucci)")
                if ply % 2 == 0 {
                    let answers = tactic.answers[ply / 2]
                    XCTAssertNil(answers[ucci], puzzle.id)
                    if ply == 0 {
                        let others = p.legalMoves().map(\.description).filter { $0 != ucci }
                        XCTAssertTrue(others.allSatisfy { answers[$0] != nil }, "\(puzzle.id): first move must be unique")
                    }
                    for (wrong, answer) in answers {
                        let wrong = try XCTUnwrap(Move(ucci: wrong)), answer = try XCTUnwrap(Move(ucci: answer))
                        XCTAssertTrue(p.isLegal(wrong) && p.playing(wrong).isLegal(answer), puzzle.id)
                        XCTAssertFalse(p.playing(wrong).describeAnswer(answer, saving: tactic.wins).isEmpty)
                    }
                }
                if ply == puzzle.solution.count - 1 {
                    XCTAssertEqual(p[move.to], Piece(.black, tactic.wins), puzzle.id)
                } else if ply == 0 {
                    XCTAssertNotEqual(p[move.to]?.kind, tactic.wins, "\(puzzle.id): won at once")
                }
                p = p.playing(move)
            }
        }
    }

    func testPlayingATactic() throws {
        for puzzle in PuzzleLibrary.tactics {
            var session = try XCTUnwrap(PuzzleSession(puzzle))
            for turn in 1...puzzle.mateIn {
                let outcome = session.attempt(try XCTUnwrap(session.hint()))
                if turn == puzzle.mateIn { XCTAssertEqual(outcome, .solved, puzzle.id) }
            }
            XCTAssertTrue(session.isSolved, puzzle.id)
        }
        let puzzle = try XCTUnwrap(PuzzleLibrary.tactics.first)
        var session = try XCTUnwrap(PuzzleSession(puzzle))
        let (wrong, answer) = try XCTUnwrap(puzzle.tactic?.answers.first?.first)
        XCTAssertEqual(session.attempt(try XCTUnwrap(Move(ucci: wrong))), .tooSlow(reply: try XCTUnwrap(Move(ucci: answer))))
        XCTAssertEqual(session.movesLeft, puzzle.mateIn, "a wrong move changes nothing")
        XCTAssertEqual(PuzzleLibrary.puzzle(after: puzzle), PuzzleLibrary.tactics.dropFirst().first)
        XCTAssertFalse(PuzzleLibrary.dailyPool.contains { $0.tactic != nil })
    }

    func testColumnPin() throws {
        var found: [String] = []
        for puzzle in PuzzleLibrary.tactics {
            var p = try XCTUnwrap(Position(fen: puzzle.fen))
            for (ply, ucci) in puzzle.solution.enumerated() {
                let move = try XCTUnwrap(Move(ucci: ucci))
                p = p.playing(move)
                guard ply % 2 == 0, let pin = p.columnPin(protecting: move.to) else { continue }
                found.append("\(puzzle.id)@\(ply)")
                XCTAssertFalse(p.isLegal(pin.capture), puzzle.id)
                XCTAssertEqual(pin.redGeneral.file, pin.blackGeneral.file, puzzle.id)
                XCTAssertEqual(pin.capture.from.file, pin.redGeneral.file, puzzle.id)
                XCTAssertEqual(p[pin.capture.from], Piece(.black, pin.pinned), puzzle.id)
            }
        }
        print("PINS \(found)")
        XCTAssertTrue(found.contains("t-fork-14@0"))
        let start = try XCTUnwrap(Position(fen: "4k1N2/9/b8/9/2b1n1P2/C8/9/3A5/9/c3K4 w"))
        let square = try XCTUnwrap(Move(ucci: "g9f7"))
        XCTAssertEqual(start.playing(square).columnPin(protecting: square.to)?.explanation,
                       "Black's Horse can't take yours:\nthe Generals would face each other.")
    }
}
