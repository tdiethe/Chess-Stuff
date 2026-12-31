/// A label for how the final move mates, shown once a puzzle is solved.
public enum MatePattern: String, Codable, Sendable, CaseIterable {
    case doubleCannon, horseCannon, doubleCheck, chariot, horse, cannon, soldier, general

    public var title: String {
        switch self {
        case .doubleCannon: "Double cannons · 重炮"
        case .horseCannon: "Cannon behind the horse · 馬後炮"
        case .doubleCheck: "Double check · 雙將"
        case .chariot: "Chariot mate"
        case .horse: "Horse mate"
        case .cannon: "Cannon mate"
        case .soldier: "Soldier mate"
        case .general: "Facing generals · 對面笑"
        }
    }

    /// What a beginner should look for.
    public var prompt: String {
        func red(_ kind: PieceKind) -> String { MoveNotation.label(for: Piece(.red, kind)) }
        return switch self {
        case .doubleCannon: "Use both of your Cannons 炮 (C) together"
        case .horseCannon: "Use the \(red(.cannon)) and \(red(.horse)) together"
        case .doubleCheck: "Give check with two pieces at once"
        case .chariot: "Mate with the \(red(.chariot))"
        case .horse: "Mate with the \(red(.horse))"
        case .cannon: "Mate with the \(red(.cannon)). It needs a piece to jump"
        case .soldier: "Mate with the \(red(.soldier))"
        case .general: "Use your General's open file"
        }
    }

    /// Why the final position is mate.
    public var explanation: String {
        switch self {
        case .doubleCannon: "The front Cannon is the piece the back one jumps, and Black can't break the line."
        case .horseCannon: "The Cannon jumps the Horse, which also guards squares next to the General."
        case .doubleCheck: "Two pieces give check at once, and no single move answers both."
        case .chariot: "The General has no safe step off the line, and nothing can block or take the Chariot."
        case .horse: "The General has no safe step, and nothing can block or take the Horse."
        case .cannon: "The Cannon jumps one piece to give check, and Black can't break the line."
        case .soldier: "The General has no safe step, and the Soldier can't be taken safely."
        case .general: "The two Generals may not face each other on an open file."
        }
    }

    /// Classifies a position in which the side to move has been checkmated.
    public init?(mated position: Position) {
        guard position.isCheckmate else { return nil }
        let loser = position.sideToMove
        let checkers = position.checkers(of: loser)
        guard let checker = checkers.first, let piece = position[checker] else { return nil }
        if checkers.count > 1 {
            self = .doubleCheck
            return
        }
        switch piece.kind {
        case .cannon:
            let general = position.general(of: loser)
            let step = checker.file == general.file
                ? (checker.rank > general.rank ? 9 : -9)
                : (checker.file > general.file ? 1 : -1)
            var gap = 1
            while position[Square(index: general.index + step * gap)] == nil { gap += 1 }
            let screen = position[Square(index: general.index + step * gap)]!
            if screen == Piece(loser.opponent, .cannon) {
                self = .doubleCannon
            } else if screen == Piece(loser.opponent, .horse) && gap == 2 {
                self = .horseCannon
            } else {
                self = .cannon
            }
        case .chariot: self = .chariot
        case .horse: self = .horse
        case .soldier: self = .soldier
        case .general: self = .general
        case .advisor, .elephant: return nil
        }
    }
}
