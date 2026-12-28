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
