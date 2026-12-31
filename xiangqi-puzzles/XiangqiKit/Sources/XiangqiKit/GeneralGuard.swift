/// A step the losing General can't take only because the two Generals would then face each other
/// along an open file. Beginners often miss that their own General is doing this work.
public struct GeneralGuard: Equatable, Sendable {
    /// Where the winning General stands.
    public let general: Square
    /// The step it rules out, on the same file.
    public let step: Move
    /// The piece the step would take, if any.
    public let captured: PieceKind?

    /// The step in words, as seen on a board with Red at the bottom.
    public var explanation: String {
        let action: String
        if let captured {
            action = "take the \(captured.englishName)"
        } else if step.to.file != step.from.file {
            action = step.to.file > step.from.file ? "step right" : "step left"
        } else {
            action = step.to.rank > step.from.rank ? "step up" : "step down"
        }
        return "Black's General can't \(action): it would face yours."
    }
}

extension Position {
    /// The step that only the opposing General rules out for the side to move, if there is one.
    public var generalGuard: GeneralGuard? {
        let side = sideToMove
        let guardian = general(of: side.opponent)
        // When the Generals already face each other, that is the check itself.
        guard !checkers(of: side).contains(guardian) else { return nil }
        let step = pseudoLegalMoves().first { move in
            move.from == general(of: side) && playing(move).checkers(of: side) == [guardian]
        }
        return step.map { GeneralGuard(general: guardian, step: $0, captured: self[$0.to]?.kind) }
    }
}

/// A capture Black can't make only because it would leave the two Generals facing each other.
public struct ColumnPin: Equatable, Sendable {
    public let redGeneral: Square
    public let blackGeneral: Square
    /// The capture that isn't allowed.
    public let capture: Move
    /// Black's piece, which has to stay on the column.
    public let pinned: PieceKind
    /// Red's piece, which can't be taken.
    public let target: PieceKind

    public var explanation: String {
        let what = pinned == target ? "yours" : "your \(target.englishName)"
        return "Black's \(pinned.englishName) can't take \(what):\nthe Generals would face each other."
    }

    /// Shorter, for when the puzzle is over.
    public var summary: String { "Black's \(pinned.englishName) was pinned between the Generals." }
}

extension Position {
    /// Why Black can't take the Red piece that has just moved to `square`, if the reason is that the
    /// piece attacking it is all that stands between the Generals.
    public func columnPin(protecting square: Square) -> ColumnPin? {
        guard sideToMove == .black, let target = self[square], target.side == .red,
              !legalMoves().contains(where: { $0.to == square }) else { return nil }
        let red = general(of: .red), black = general(of: .black)
        let capture = pseudoLegalMoves().first { move in
            move.to == square && move.from != black && playing(move).checkers(of: .black) == [red]
        }
        return capture.map {
            ColumnPin(redGeneral: red, blackGeneral: black, capture: $0, pinned: self[$0.from]!.kind, target: target.kind)
        }
    }
}
