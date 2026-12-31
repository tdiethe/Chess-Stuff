import XCTest
import XiangqiKit

/// Pictures for the App Store page, taken by the "Xiangqi App Store screenshots" workflow.
final class StoreScreenshots: XCTestCase {
    private var app: XCUIApplication!

    @MainActor
    func testStoreScreenshots() throws {
        continueAfterFailure = false

        try launch()
        save("store-2-home")

        let fork = try XCTUnwrap(PuzzleLibrary.tactics.first { $0.id == "t-fork-14" })
        try open(fork, level: 100)
        play(try XCTUnwrap(Move(ucci: fork.solution[0])))
        wait(toStartWith: "Good move")
        save("store-1-tactic")

        try launch()
        let starter = try XCTUnwrap(PuzzleLibrary.levels.first?.puzzles.first)
        try open(starter, level: 0)
        play(try XCTUnwrap(Move(ucci: starter.solution[0])))
        wait(toStartWith: "Solved")
        save("store-3-first-steps")

        try launch()
        let mate = try XCTUnwrap(PuzzleLibrary.puzzles(mateIn: 3).first)
        try open(mate, level: 3)
        let first = try XCTUnwrap(Move(ucci: mate.solution[0]))
        app.buttons["square-\(first.description.prefix(2))"].tap()
        sleep(1)
        save("store-4-checkmate")

        app.navigationBars.buttons["How to play"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["How to play"].waitForExistence(timeout: 10))
        sleep(1)
        save("store-5-rules")

        try launch(dark: true)
        try open(try XCTUnwrap(PuzzleLibrary.puzzles(mateIn: 2).first), level: 2)
        save("store-6-dark")
    }

    /// Opens the app part-way through, as it looks after a few days' use.
    @MainActor
    private func launch(dark: Bool = false) throws {
        var results: [String: String] = [:]
        for (level, count) in zip(PuzzleLibrary.levels, [18, 7, 4]) {
            for puzzle in level.puzzles.dropFirst().prefix(count) { results[puzzle.id] = "clean" }
        }
        for (level, count) in zip(PuzzleLibrary.tacticLevels, [9, 5, 2]) {
            for puzzle in level.puzzles.prefix(count) { results[puzzle.id] = "clean" }
        }
        let today = PuzzleLibrary.dayNumber(for: Date())
        let progress = try JSONSerialization.data(withJSONObject: [
            "results": results, "dailyDays": Array(today - 4 ... today),
        ])
        app = XCUIApplication()
        app.launchArguments = [
            "-progress.v1", "<" + progress.map { String(format: "%02x", $0) }.joined() + ">",
            "-appearance", dark ? "dark" : "light", "-showLetters", "YES", "-showPieceNames", "YES",
        ]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["level-0"].firstMatch.waitForExistence(timeout: 20))
        sleep(1)
    }

    @MainActor
    private func open(_ puzzle: Puzzle, level: Int) throws {
        let row = app.descendants(matching: .any)["level-\(level)"].firstMatch
        for _ in 0..<4 where !(row.exists && row.isHittable) { app.swipeUp() }
        row.tap()
        app.descendants(matching: .any)["puzzle-\(puzzle.id)"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["status"].waitForExistence(timeout: 10))
        sleep(1)
    }

    @MainActor
    private func play(_ move: Move) {
        app.buttons["square-\(move.description.prefix(2))"].tap()
        app.buttons["square-\(move.description.suffix(2))"].tap()
    }

    @MainActor
    private func wait(toStartWith text: String) {
        expectation(for: NSPredicate(format: "label BEGINSWITH %@", text), evaluatedWith: app.staticTexts["status"])
        waitForExpectations(timeout: 10)
    }

    @MainActor
    private func save(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
