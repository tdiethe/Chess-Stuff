import XCTest
import XiangqiKit

final class SolvePuzzleUITests: XCTestCase {
    /// Plays a whole mate-in-2 through the real interface, starting with a wrong move.
    @MainActor
    func testSolvingAPuzzle() throws {
        continueAfterFailure = false
        let puzzle = try XCTUnwrap(PuzzleLibrary.puzzles(mateIn: 2).first)
        var session = try XCTUnwrap(PuzzleSession(puzzle))

        let app = XCUIApplication()
        app.launch()
        app.descendants(matching: .any)["level-2"].firstMatch.tap()
        app.descendants(matching: .any)["puzzle-\(puzzle.id)"].firstMatch.tap()

        let status = app.staticTexts["status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        XCTAssertEqual(status.label, "Red to move · mate in 2")

        let checks = MateSolver.checkingMoves(session.position)
        let quiet = try XCTUnwrap(session.position.legalMoves().first { !checks.contains($0) })
        play(quiet, in: app)
        wait(for: status, toRead: "That isn't check")

        let first = try XCTUnwrap(session.hint())
        XCTAssertNotEqual(session.attempt(first), .solved)
        // Wait for the wrong move to be taken back, then play the right one.
        let origin = app.buttons["square-\(first.description.prefix(2))"]
        expectation(for: NSPredicate(format: "label CONTAINS 'Red'"), evaluatedWith: origin)
        waitForExpectations(timeout: 10)
        sleep(1)
        play(first, in: app)
        wait(for: status, toRead: "Red to move · mate in 1")
        sleep(1)

        let last = try XCTUnwrap(session.hint())
        play(last, in: app)
        wait(for: status, toStartWith: "Solved")
        XCTAssertTrue(app.buttons["Next puzzle"].exists)
    }

    /// Saves pictures of the main screens; the workflow keeps them for looking over by eye.
    @MainActor
    func testScreenshots() throws {
        let puzzle = try XCTUnwrap(PuzzleLibrary.puzzles(mateIn: 2).first)
        let first = try XCTUnwrap(Move(ucci: puzzle.solution[0]))
        for (name, options) in [
            ("light", ["-appearance", "light", "-showLetters", "NO", "-showPieceNames", "NO"]),
            ("dark-names", ["-appearance", "dark", "-showLetters", "YES", "-showPieceNames", "YES"]),
        ] {
            let app = XCUIApplication()
            app.launchArguments = options
            app.launch()
            let level = app.descendants(matching: .any)["level-2"].firstMatch
            XCTAssertTrue(level.waitForExistence(timeout: 10))
            save("\(name)-home", app)
            level.tap()
            app.descendants(matching: .any)["puzzle-\(puzzle.id)"].firstMatch.tap()
            XCTAssertTrue(app.staticTexts["status"].waitForExistence(timeout: 10))
            app.buttons["square-\(first.description.prefix(2))"].tap()
            sleep(1)
            save("\(name)-selected", app)
            app.terminate()
        }
    }

    /// First beginner puzzle: both hints, a check that fails, then the solution.
    @MainActor
    func testFirstSteps() throws {
        continueAfterFailure = false
        let puzzle = try XCTUnwrap(PuzzleLibrary.levels.first?.puzzles.first)
        let start = try XCTUnwrap(PuzzleSession(puzzle)).position
        let solution = try XCTUnwrap(Move(ucci: puzzle.solution[0]))
        let failing = try XCTUnwrap(MateSolver.checkingMoves(start).first { $0 != solution })

        let app = XCUIApplication()
        app.launch()
        app.descendants(matching: .any)["level-0"].firstMatch.tap()
        app.descendants(matching: .any)["puzzle-\(puzzle.id)"].firstMatch.tap()
        let status = app.staticTexts["status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))

        save("first-steps-start", app)
        let board = boardFrame(app)
        app.buttons["Hint"].tap()
        XCTAssertTrue(app.buttons["Show move"].waitForExistence(timeout: 10))
        app.buttons["Show move"].tap()
        checkBoard(app, stillAt: board)
        save("first-steps-hint", app)

        play(failing, in: app)
        wait(for: status, toRead: "Black escapes")
        save("first-steps-escape", app)
        checkBoard(app, stillAt: board)
        let origin = app.buttons["square-\(solution.description.prefix(2))"]
        expectation(for: NSPredicate(format: "label CONTAINS 'Red'"), evaluatedWith: origin)
        waitForExpectations(timeout: 10)
        sleep(1)

        play(solution, in: app)
        wait(for: status, toStartWith: "Solved")
        checkBoard(app, stillAt: board)
        save("first-steps-solved", app)
    }

    /// The first fork: a wrong move, Black's answer, then the solution.
    @MainActor
    func testTactic() throws {
        continueAfterFailure = false
        let level = try XCTUnwrap(PuzzleLibrary.tacticLevels.first)
        let puzzle = try XCTUnwrap(level.puzzles.first)
        let tactic = try XCTUnwrap(puzzle.tactic)
        let wrong = try XCTUnwrap(tactic.answers[0].keys.sorted().first.flatMap(Move.init(ucci:)))

        let app = XCUIApplication()
        app.launch()
        let row = app.descendants(matching: .any)["level-\(level.id)"].firstMatch
        for _ in 0..<4 where !(row.exists && row.isHittable) { app.swipeUp() }
        save("tactics-home", app)
        row.tap()
        app.descendants(matching: .any)["puzzle-\(puzzle.id)"].firstMatch.tap()
        let status = app.staticTexts["status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        save("tactics-start", app)
        let board = boardFrame(app)

        play(wrong, in: app)
        wait(for: status, toRead: "Not this one")
        save("tactics-wrong", app)
        checkBoard(app, stillAt: board)
        sleep(3)
        for (i, ucci) in puzzle.solution.enumerated() where i % 2 == 0 {
            play(try XCTUnwrap(Move(ucci: ucci)), in: app)
            sleep(2)
        }
        wait(for: status, toStartWith: "Solved")
        checkBoard(app, stillAt: board)
        save("tactics-solved", app)
    }

    /// A fork that works because Black's Horse is pinned between the Generals.
    @MainActor
    func testPinnedPiece() throws {
        continueAfterFailure = false
        let puzzle = try XCTUnwrap(PuzzleLibrary.tactics.first { $0.id == "t-fork-14" })
        let app = XCUIApplication()
        app.launch()
        let row = app.descendants(matching: .any)["level-100"].firstMatch
        for _ in 0..<4 where !(row.exists && row.isHittable) { app.swipeUp() }
        row.tap()
        app.descendants(matching: .any)["puzzle-\(puzzle.id)"].firstMatch.tap()
        let status = app.staticTexts["status"]
        XCTAssertTrue(status.waitForExistence(timeout: 10))
        let board = boardFrame(app)
        play(try XCTUnwrap(Move(ucci: puzzle.solution[0])), in: app)
        wait(for: status, toRead: "Good move")
        save("pin-explained", app)
        checkBoard(app, stillAt: board)
        wait(for: status, toStartWith: "Red to move")
        sleep(1)
        play(try XCTUnwrap(Move(ucci: puzzle.solution[2])), in: app)
        wait(for: status, toStartWith: "Solved")
        checkBoard(app, stillAt: board)
        save("pin-solved", app)
    }

    /// Where the board is on screen, from two opposite corners.
    @MainActor
    private func boardFrame(_ app: XCUIApplication) -> CGRect {
        app.buttons["square-a0"].frame.union(app.buttons["square-i9"].frame)
    }

    @MainActor
    private func checkBoard(_ app: XCUIApplication, stillAt frame: CGRect, line: UInt = #line) {
        let now = boardFrame(app)
        XCTAssertEqual(now.width, frame.width, accuracy: 0.5, "the board changed size", line: line)
        XCTAssertEqual(now.minY, frame.minY, accuracy: 0.5, "the board moved", line: line)
    }

    @MainActor
    private func save(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func play(_ move: Move, in app: XCUIApplication) {
        app.buttons["square-\(move.description.prefix(2))"].tap()
        app.buttons["square-\(move.description.suffix(2))"].tap()
    }

    @MainActor
    private func wait(for element: XCUIElement, toRead text: String) {
        expectation(for: NSPredicate(format: "label == %@", text), evaluatedWith: element)
        waitForExpectations(timeout: 10)
    }

    @MainActor
    private func wait(for element: XCUIElement, toStartWith text: String) {
        expectation(for: NSPredicate(format: "label BEGINSWITH %@", text), evaluatedWith: element)
        waitForExpectations(timeout: 10)
    }
}
