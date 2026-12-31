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
