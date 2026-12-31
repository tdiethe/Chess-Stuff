import SwiftUI
import XiangqiKit

struct PuzzleView: View {
    @Environment(ProgressStore.self) private var progress
    @State private var model: PuzzleModel
    @State private var showingRules = false
    @AppStorage("showPieceNames") private var showPieceNames = true
    private let dailyDay: Int?

    init(puzzle: Puzzle, dailyDay: Int? = nil) {
        _model = State(initialValue: PuzzleModel(puzzle: puzzle))
        self.dailyDay = dailyDay
    }

    /// The next puzzle at this level, then the first of the next level.
    private var nextPuzzle: Puzzle? {
        guard dailyDay == nil,
              let i = PuzzleLibrary.all.firstIndex(of: model.puzzle),
              i + 1 < PuzzleLibrary.all.count else { return nil }
        return PuzzleLibrary.all[i + 1]
    }

    var body: some View {
        VStack(spacing: 14) {
            header
            BoardView(model: model)
            moves
            if showPieceNames { PieceNames(highlighted: selectedKind) }
            Spacer(minLength: 0)
            controls
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .navigationTitle(dailyDay == nil ? title : "Daily puzzle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("How to play", systemImage: "questionmark.circle") { showingRules = true }
        }
        .sheet(isPresented: $showingRules) { RulesView() }
        .sensoryFeedback(trigger: model.feedback) { _, new in
            switch new {
            case .solved: .success
            case .notCheck, .tooSlow: .error
            case .keepGoing: .impact
            case .none, .solutionShown: nil
            }
        }
        .onAppear { connect() }
        .onDisappear { model.stop() }
    }

    private var selectedKind: PieceKind? { model.selected.flatMap { model.position[$0]?.kind } }

    private var title: String {
        guard let level = PuzzleLibrary.level(of: model.puzzle),
              let place = level.puzzles.firstIndex(of: model.puzzle) else { return "Puzzle" }
        return level.id == 0 ? "First steps \(place + 1)" : "Puzzle \(level.id)–\(place + 1)"
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(headline)
                .font(.headline)
                .foregroundStyle(headlineColor)
                .accessibilityIdentifier("status")
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .top)
    }

    private var headline: String {
        switch model.feedback {
        case .none, .keepGoing: "Red to move · mate in \(model.movesLeft)"
        case .notCheck: "That isn't check"
        case .tooSlow: "Black escapes"
        case .solved: "Solved: \(model.puzzle.pattern.title)"
        case .solutionShown: "Solution: \(model.puzzle.pattern.title)"
        }
    }

    private var headlineColor: Color {
        switch model.feedback {
        case .solved: .green
        case .notCheck, .tooSlow: Theme.textRed
        default: .primary
        }
    }

    private var detail: String {
        if let hint = model.hint, let piece = model.position[hint.from] {
            return model.hintShowsTarget ? "Move the \(MoveNotation.label(for: piece)) to the marked square"
                : "Look at the \(MoveNotation.label(for: piece))"
        }
        return switch model.feedback {
        case .none: model.puzzle.isStarter ? model.puzzle.pattern.prompt : "Every Red move must give check"
        case .keepGoing: "Good move. Keep checking"
        case .notCheck: "Every Red move must give check"
        case .tooSlow: model.escape ?? "Look for a different check"
        case .solved, .solutionShown:
            [model.puzzle.pattern.explanation, model.generalGuard?.explanation].compactMap { $0 }.joined(separator: "\n")
        }
    }

    private var moves: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(Array(model.moveList.enumerated()), id: \.offset) { i, move in
                    VStack(spacing: 2) {
                        Text(move.chinese).font(.subheadline)
                        Text(move.western).font(.caption.monospaced())
                    }
                    .foregroundStyle(i.isMultiple(of: 2) ? Theme.textRed : Color.primary)
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(height: 40)
    }

    @ViewBuilder
    private var controls: some View {
        HStack {
            Button("Restart", systemImage: "arrow.counterclockwise") { model.restart() }
                .disabled(model.moveList.isEmpty)
            Spacer()
            if model.isFinished {
                if let next = nextPuzzle {
                    Button("Next puzzle") {
                        model.stop()
                        model = PuzzleModel(puzzle: next)
                        connect()
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                Button(model.hint == nil ? "Hint" : "Show move", systemImage: "lightbulb") { model.showHint() }
                    .disabled(model.isBusy || model.hintShowsTarget)
                Spacer()
                Button("Solution", systemImage: "eye") { model.showSolution() }
                    .disabled(model.isBusy)
            }
        }
        .controlSize(.large)
    }

    private func connect() {
        let puzzle = model.puzzle
        model.onSolved = { [progress, dailyDay] clean in
            progress.recordSolved(puzzle, clean: clean, dailyDay: dailyDay)
        }
    }
}

/// A key to the characters, with the selected piece picked out.
private struct PieceNames: View {
    let highlighted: PieceKind?

    var body: some View {
        // Not a LazyVGrid: that estimates its height, which can fight with the resizable board.
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow { ForEach(PieceKind.allCases.prefix(4), id: \.self) { kind in item(kind) } }
            GridRow { ForEach(PieceKind.allCases.dropFirst(4), id: \.self) { kind in item(kind) } }
        }
        .accessibilityHidden(true)
    }

    private func item(_ kind: PieceKind) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 3) {
                Text(Piece(.red, kind).character).foregroundStyle(Theme.textRed)
                Text(Piece(.black, kind).character)
                Text(MoveNotation.letter(for: kind)).font(.caption.bold())
            }
            .font(.system(.body, design: .serif, weight: .semibold))
            Text(kind.englishName)
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 3)
        .background(kind == highlighted ? Theme.hint.opacity(0.25) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 8))
    }
}
