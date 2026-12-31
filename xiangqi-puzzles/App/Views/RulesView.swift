import SwiftUI
import XiangqiKit

struct RulesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("The puzzles") {
                    Text("You play Red, at the bottom. Checkmate Black in the number of moves shown.")
                    Text("In checkmate puzzles, every Red move must give check. If more than one move works, any of them is accepted.")
                    Text("In tactics puzzles, you win a piece instead. Those moves don't have to give check.")
                    Text("If your check doesn't work, Black shows you the way out, then you try again.")
                    Text("A star marks a puzzle solved without a mistake or a hint.")
                }
                Section("The pieces") {
                    ForEach(PieceKind.allCases, id: \.self) { kind in row(kind) }
                }
                Section("Winning") {
                    Text("The two generals may never face each other on an open file, so your general can guard squares from across the board.")
                    Text("A side with no legal move loses, even if it is not in check.")
                }
            }
            .navigationTitle("How to play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func row(_ kind: PieceKind) -> some View {
        HStack(alignment: .top, spacing: 12) {
            HStack(spacing: 4) {
                PieceView(piece: Piece(.red, kind), size: 36)
                PieceView(piece: Piece(.black, kind), size: 36)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(kind.englishName) (\(MoveNotation.letter(for: kind)))").font(.headline)
                Text(rule(kind)).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func rule(_ kind: PieceKind) -> String {
        switch kind {
        case .general: "One step straight, inside the palace."
        case .advisor: "One step diagonally, inside the palace."
        case .elephant: "Two steps diagonally. Cannot jump or cross the river."
        case .horse: "One step straight, then one diagonally outward. A piece on the first step blocks it."
        case .chariot: "Any distance in a straight line."
        case .cannon: "Moves like the chariot, but captures by jumping over exactly one piece."
        case .soldier: "One step forward. After crossing the river, also one step sideways."
        }
    }
}
