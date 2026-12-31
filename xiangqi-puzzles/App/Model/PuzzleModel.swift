import Observation
import SwiftUI
import XiangqiKit

/// Drives one puzzle on screen: selection, animation, feedback, hints and solution playback.
@MainActor
@Observable
final class PuzzleModel {
    /// A piece with a stable identity, so moves animate.
    struct Token: Identifiable {
        let id: Int
        let piece: Piece
        var square: Square
    }

    enum Feedback: Equatable {
        case none, notCheck, notYet, tooSlow, keepGoing, solved, solutionShown
    }

    let puzzle: Puzzle
    /// Called once each time the player finishes the puzzle; the flag is false if they needed help.
    var onSolved: (Bool) -> Void = { _ in }

    private(set) var tokens: [Token] = []
    private(set) var position: Position
    private(set) var selected: Square?
    private(set) var targets: Set<Square> = []
    private(set) var lastMove: Move?
    /// The piece to move, then the whole move once the player asks again.
    private(set) var hint: Move?
    private(set) var hintShowsTarget = false
    /// How Black got out of the last wrong check.
    private(set) var escape: String?
    /// In a tactic, why Black couldn't take the piece that made the threat.
    private(set) var pin: ColumnPin?
    /// True while the board is held still to show the pin.
    private(set) var isShowingPin = false
    private(set) var feedback = Feedback.none
    private(set) var isBusy = false
    private(set) var moveList: [MoveNotation] = []
    private(set) var movesLeft: Int
    private(set) var mistakes = 0

    private var session: PuzzleSession
    private var neededHelp = false
    private var task: Task<Void, Never>?

    init(puzzle: Puzzle) {
        guard let session = PuzzleSession(puzzle) else {
            preconditionFailure("Bundled puzzle \(puzzle.id) has an invalid position")
        }
        self.puzzle = puzzle
        self.session = session
        position = session.position
        movesLeft = session.movesLeft
        placeTokens()
    }

    var isFinished: Bool { feedback == .solved || feedback == .solutionShown }
    /// How the player's own General helped, once the puzzle is over.
    var generalGuard: GeneralGuard? { isFinished && puzzle.tactic == nil ? position.generalGuard : nil }
    /// The stretch of a column to mark because the Generals act along it.
    var markedColumn: (from: Square, to: Square)? {
        if let guarded = generalGuard { return (guarded.general, guarded.step.to) }
        if let pin, isFinished || isShowingPin { return (pin.redGeneral, pin.blackGeneral) }
        return nil
    }
    var checkedGeneral: Square? {
        position.isInCheck(position.sideToMove) ? position.general(of: position.sideToMove) : nil
    }

    // MARK: Actions

    func tap(_ square: Square) {
        guard !isBusy, !isFinished else { return }
        if let from = selected, targets.contains(square) {
            deselect()
            play(Move(from: from, to: square))
        } else if position[square]?.side == .red, square != selected {
            selected = square
            targets = Set(position.legalMoves(from: square).map(\.to))
        } else {
            deselect()
        }
    }

    func restart() {
        task?.cancel()
        guard let fresh = PuzzleSession(puzzle) else { return }
        session = fresh
        isBusy = false
        feedback = .none
        clearMoves()
        withAnimation(.snappy) { placeTokens() }
    }

    func showHint() {
        guard !isBusy, !isFinished else { return }
        neededHelp = true
        if hint != nil {
            hintShowsTarget = true
            return
        }
        deselect()
        let session = session
        run {
            let move = await Task.detached { session.hint() }.value
            guard !Task.isCancelled else { return }
            self.feedback = .none
            self.hint = move
        }
    }

    func showSolution() {
        restart()
        neededHelp = true
        run {
            for ucci in self.puzzle.solution {
                try? await Task.sleep(for: .seconds(0.7))
                guard !Task.isCancelled, let move = Move(ucci: ucci) else { return }
                self.show(move)
                self.notePin(move)
                self.movesLeft -= self.position.sideToMove == .black ? 1 : 0
            }
            self.feedback = .solutionShown
        }
    }

    func stop() { task?.cancel() }

    // MARK: Internals

    private func play(_ move: Move) {
        clearHint()
        feedback = .none
        let before = (position: position, tokens: tokens, last: lastMove, moves: moveList.count)
        show(move)
        let start = session
        run {
            let (outcome, updated) = await Task.detached {
                var next = start
                let outcome = next.attempt(move)
                return (outcome, next)
            }.value
            guard !Task.isCancelled else { return }

            switch outcome {
            case .solved:
                self.session = updated
                self.notePin(move)
                self.movesLeft = 0
                self.feedback = .solved
                self.onSolved(!self.neededHelp && self.mistakes == 0)
            case .correct(let reply):
                self.session = updated
                try? await Task.sleep(for: .seconds(0.5))
                guard !Task.isCancelled else { return }
                if self.notePin(move) {
                    // Black seems able to take the piece, so say why not before it does something else.
                    self.isShowingPin = true
                    try? await Task.sleep(for: .seconds(2.8))
                    guard !Task.isCancelled else { return }
                    self.isShowingPin = false
                }
                self.show(reply)
                self.movesLeft = updated.movesLeft
                self.feedback = .keepGoing
            case .notCheck, .notYet, .tooSlow, .illegal:
                if outcome != .notYet { self.mistakes += 1 }
                self.escape = nil
                if case .tooSlow(let reply) = outcome {
                    // Play Black's answer, so it is clear why the check fails.
                    try? await Task.sleep(for: .seconds(0.6))
                    guard !Task.isCancelled else { return }
                    self.escape = if let tactic = self.puzzle.tactic {
                        self.position.describeAnswer(reply, saving: tactic.wins)
                    } else {
                        self.position.describeEscape(reply)
                    }
                    self.feedback = .tooSlow
                    self.show(reply)
                    try? await Task.sleep(for: .seconds(1.6))
                } else {
                    self.feedback = outcome == .notYet ? .notYet : .notCheck
                    try? await Task.sleep(for: .seconds(outcome == .notYet ? 1.6 : 0.9))
                }
                guard !Task.isCancelled else { return }
                self.moveList.removeLast(self.moveList.count - before.moves)
                self.position = before.position
                self.lastMove = before.last
                withAnimation(.snappy) { self.tokens = before.tokens }
            }
        }
    }

    /// Runs one piece of work at a time; the board ignores taps until it ends.
    private func run(_ work: @escaping @MainActor () async -> Void) {
        task?.cancel()
        isBusy = true
        task = Task {
            await work()
            if !Task.isCancelled { self.isBusy = false }
        }
    }

    private func show(_ move: Move) {
        moveList.append(MoveNotation(move, in: position))
        position = position.playing(move)
        lastMove = move
        withAnimation(.snappy(duration: 0.3)) {
            tokens.removeAll { $0.square == move.to }
            if let i = tokens.firstIndex(where: { $0.square == move.from }) { tokens[i].square = move.to }
        }
    }

    private func placeTokens() {
        position = session.position
        movesLeft = session.movesLeft
        tokens = Square.all.compactMap { square in
            session.position[square].map { Token(id: square.index, piece: $0, square: square) }
        }
    }

    private func clearMoves() {
        deselect()
        clearHint()
        pin = nil
        isShowingPin = false
        lastMove = nil
        moveList = []
    }

    /// Looks for a pin after a Red move in a tactic; a pin found earlier is kept.
    @discardableResult
    private func notePin(_ move: Move) -> Bool {
        guard puzzle.tactic != nil, let found = position.columnPin(protecting: move.to) else { return false }
        pin = found
        return true
    }

    private func clearHint() {
        hint = nil
        hintShowsTarget = false
    }

    private func deselect() {
        selected = nil
        targets = []
    }
}
