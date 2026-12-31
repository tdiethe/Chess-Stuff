/// One attempt at a puzzle. Any move that keeps a forced mate within the allotted number of moves
/// is accepted, not only the stored main line.
public struct PuzzleSession: Sendable {
    public enum Outcome: Equatable, Sendable {
        case illegal
        /// Legal, but not a check, so it cannot be part of a mate by continuous check.
        case notCheck
        /// A check from which Black escapes, or lasts longer than the puzzle allows.
        /// The reply is Black's way out.
        case tooSlow(reply: Move)
        /// Tactics only: this keeps the win, but the piece can be won at once.
        case notYet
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
        if let tactic = puzzle.tactic { return attempt(move, next, tactic) }
        if next.isLost {
            position = next
            movesLeft = 0
            isSolved = true
            return .solved
        }
        guard next.isInCheck(next.sideToMove) else { return .notCheck }
        let solver = MateSolver()
        guard let reply = solver.bestDefence(next, limit: movesLeft - 1) else { return .illegal }
        guard solver.isLost(next, within: movesLeft - 1) else { return .tooSlow(reply: reply) }
        position = next.playing(reply)
        movesLeft -= 1
        return .correct(reply: reply)
    }

    private mutating func attempt(_ move: Move, _ next: Position, _ tactic: Tactic) -> Outcome {
        let turn = puzzle.mateIn - movesLeft
        guard move.description == puzzle.solution[turn * 2] else {
            guard let reply = tactic.answers[turn][move.description].flatMap(Move.init(ucci:)) else { return .notYet }
            return .tooSlow(reply: reply)
        }
        movesLeft -= 1
        guard movesLeft > 0, let reply = Move(ucci: puzzle.solution[turn * 2 + 1]) else {
            position = next
            isSolved = true
            return .solved
        }
        position = next.playing(reply)
        return .correct(reply: reply)
    }

    /// A correct move from the current position.
    public func hint() -> Move? {
        guard !isSolved else { return nil }
        if puzzle.tactic != nil { return Move(ucci: puzzle.solution[(puzzle.mateIn - movesLeft) * 2]) }
        let solver = MateSolver()
        guard let length = solver.shortestMate(position, limit: movesLeft) else { return nil }
        return solver.winningMoves(position, within: length).first
    }
}

extension Position {
    /// Says in plain words how `reply` answers the check, such as "Black's Advisor blocks the check".
    /// The side to move must be in check, and `reply` legal.
    public func describeEscape(_ reply: Move) -> String {
        guard let piece = self[reply.from] else { return "" }
        let checkers = checkers(of: sideToMove)
        if let taken = self[reply.to] {
            let what = "takes your \(taken.kind.englishName)"
            return "Black's \(piece.kind.englishName) \(what)"
        }
        if piece.kind == .general { return "Black's General steps to safety" }
        // Leaving the line of a cannon takes away its screen; anything else lands in the way.
        if let checker = checkers.first, self[checker]?.kind == .cannon,
           Self.isBetween(reply.from, checker, general(of: sideToMove)),
           !Self.isBetween(reply.to, checker, general(of: sideToMove)) {
            return "Black's \(piece.kind.englishName) moves away, so your Cannon has nothing to jump"
        }
        return "Black's \(piece.kind.englishName) blocks the check"
    }

    private static func isBetween(_ s: Square, _ a: Square, _ b: Square) -> Bool {
        if a.file == b.file { return s.file == a.file && min(a.rank, b.rank) < s.rank && s.rank < max(a.rank, b.rank) }
        if a.rank == b.rank { return s.rank == a.rank && min(a.file, b.file) < s.file && s.file < max(a.file, b.file) }
        return false
    }
}
