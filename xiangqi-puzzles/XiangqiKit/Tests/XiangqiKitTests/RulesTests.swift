import XCTest
@testable import XiangqiKit

final class RulesTests: XCTestCase {
    private func targets(_ fen: String, _ square: String) -> Set<String> {
        let position = Position(fen: fen)!
        return Set(position.legalMoves().map(\.description).filter { $0.hasPrefix(square) }.map { String($0.suffix(2)) })
    }

    /// Published node counts for the Xiangqi starting position.
    func testPerftFromStart() {
        XCTAssertEqual(Position.start.perft(1), 44)
        XCTAssertEqual(Position.start.perft(2), 1_920)
        XCTAssertEqual(Position.start.perft(3), 79_666)
    }

    func testFENRoundTripAndRejection() {
        XCTAssertEqual(Position.start.fen, Position.startFEN)
        XCTAssertNil(Position(fen: "9/9/9/9/9/9/9/9/9/4K4 w"), "no black general")
        XCTAssertNil(Position(fen: "4k4/9/9/9/9/9/9/9/4K4 w"), "nine ranks")
        XCTAssertNil(Position(fen: "4k5/9/9/9/9/9/9/9/9/4K4 w"), "ten files")
        XCTAssertNil(Position(fen: "k8/9/9/9/9/9/9/9/9/4K4 w"), "general outside palace")
    }

    func testHorseLegBlocks() {
        // Soldier on e5 blocks the two upward jumps from e4.
        XCTAssertEqual(targets("3k5/9/9/9/4P4/4N4/9/9/9/5K3 w", "e4"), ["c5", "g5", "c3", "g3", "d2", "f2"])
    }

    func testElephantEyeAndRiver() {
        XCTAssertEqual(targets("3k5/9/9/9/9/2B6/3P5/9/9/5K3 w", "c4"), ["a2"])
    }

    func testCannonNeedsExactlyOneScreen() {
        // Screen on e5, so it may capture e7 but not land between, or reach beyond.
        let t = targets("3k5/9/4r4/9/4P4/9/9/4C4/9/5K3 w", "e2")
        XCTAssertTrue(t.isSuperset(of: ["e3", "e4", "e7"]))
        XCTAssertTrue(t.isDisjoint(with: ["e5", "e6", "e8", "e9"]))
    }

    func testSoldierMovesSidewaysOnlyAcrossRiver() {
        XCTAssertEqual(targets("3k5/9/9/9/9/2P6/9/9/9/5K3 w", "c4"), ["c5"])
        XCTAssertEqual(targets("3k5/9/9/9/2P6/9/9/9/9/5K3 w", "c5"), ["c6", "b5", "d5"])
    }

    func testGeneralsMayNotFace() {
        XCTAssertFalse(targets("4k4/9/9/9/9/9/9/9/9/3K5 w", "d0").contains("e0"))
        XCTAssertFalse(targets("4k4/9/9/9/4R4/9/9/9/9/4K4 w", "e5").contains("a5"), "pinned to the file")
    }

    func testColorSwapIsAnInvolution() {
        let p = Position(fen: "3ak4/9/4b4/9/2P6/9/9/4C4/9/3K1R3 b")!
        XCTAssertEqual(p.colorSwapped.sideToMove, .red)
        XCTAssertEqual(p.colorSwapped.colorSwapped, p)
        XCTAssertEqual(p.colorSwapped.legalMoves().count, p.legalMoves().count)
    }

    func testIncrementalKeyMatchesFreshKey() {
        var p = Position.start
        for ucci in ["h2e2", "h7e7", "e2e6", "d9e8", "e6e4"] {
            let move = Move(ucci: ucci)!
            XCTAssertTrue(p.isLegal(move), ucci)
            p = p.playing(move)
            XCTAssertEqual(p, Position(fen: p.fen), ucci)
        }
    }

    func testNotation() {
        let start = Position.start
        XCTAssertEqual(MoveNotation(Move(ucci: "h2e2")!, in: start).chinese, "炮二平五")
        XCTAssertEqual(MoveNotation(Move(ucci: "h2e2")!, in: start).western, "C2=5")
        let next = start.playing(Move(ucci: "h2e2")!)
        XCTAssertEqual(MoveNotation(Move(ucci: "h9g7")!, in: next).chinese, "馬8進7")
        XCTAssertEqual(MoveNotation(Move(ucci: "h9g7")!, in: next).western, "H8+7")
        let tandem = Position(fen: "3k5/9/9/9/4C4/9/9/4C4/9/5K3 w")!
        XCTAssertEqual(MoveNotation(Move(ucci: "e5a5")!, in: tandem).chinese, "前炮平九")
        XCTAssertEqual(MoveNotation(Move(ucci: "e2e1")!, in: tandem).western, "-C-1")
    }
}
