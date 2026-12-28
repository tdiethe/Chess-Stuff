/// One attempt at a puzzle. Any move that keeps a forced mate within the allotted number of moves
/// is accepted, not only the stored main line.
public struct PuzzleSession: Sendable {
    public enum Outcome: Equatable, Sendable {
        case illegal
        /// Legal, but not a check, so it cannot be part of a mate by continuous check.
        case notCheck
        /// A check from which Black escapes, or lasts longer than the puzzle allows.
        case tooSlow
        case correct(reply: Move)
        case solved
    }

    public let puzzle: Puzzle
    public private(set) var position: Position
    /// Attacking moves left, including the next one.
    public private(set) var movesLeft: Int
    public private(set) var isSolved = false

    public init?(_ puzzle: Puzzle) {
        guard let position = Position(fen: puzzle.fen) else { return nil }
        self.puzzle = puzzle
        self.position = position
        movesLeft = puzzle.mateIn
    }

    /// Judges a move. The session only advances (including Black's reply) if it is right.
    public mutating func attempt(_ move: Move) -> Outcome {
        guard !isSolved, position.isLegal(move) else { return .illegal }
        let next = position.playing(move)
        if next.isLost {
            position = next
            movesLeft = 0
            isSolved = true
            return .solved
        }
        guard next.isInCheck(next.sideToMove) else { return .notCheck }
        let solver = MateSolver()
        guard solver.isLost(next, within: movesLeft - 1),
              let reply = solver.bestDefence(next, limit: movesLeft - 1) else { return .tooSlow }
        position = next.playing(reply)
        movesLeft -= 1
        return .correct(reply: reply)
    }

    /// A correct move from the current position.
    public func hint() -> Move? {
        guard !isSolved else { return nil }
        let solver = MateSolver()
        guard let length = solver.shortestMate(position, limit: movesLeft) else { return nil }
        return solver.winningMoves(position, within: length).first
    }
}
