import SwiftUI
import XiangqiKit

enum Route: Hashable {
    case daily(day: Int)
    case level(PuzzleLevel)
    case puzzle(Puzzle)
}

struct HomeView: View {
    @Environment(ProgressStore.self) private var progress
    @AppStorage("showLetters") private var showLetters = true
    @AppStorage("showPieceNames") private var showPieceNames = true
    @AppStorage("appearance") private var appearance = Appearance.system
    @State private var showingRules = false
    @State private var confirmingReset = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink(value: Route.daily(day: ProgressStore.today)) { dailyRow }
                }
                Section("Checkmates") {
                    ForEach(PuzzleLibrary.levels) { level in
                        NavigationLink(value: Route.level(level)) { levelRow(level) }
                            .accessibilityIdentifier("level-\(level.id)")
                    }
                }
                Section("Tactics") {
                    ForEach(PuzzleLibrary.tacticLevels) { level in
                        NavigationLink(value: Route.level(level)) { levelRow(level) }
                            .accessibilityIdentifier("level-\(level.id)")
                    }
                }
                Section {
                    Toggle("Show letters on pieces", isOn: $showLetters)
                    Toggle("Show piece names below the board", isOn: $showPieceNames)
                    Picker("Appearance", selection: $appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }
                Section {
                    Button("How to play") { showingRules = true }
                    Button("Reset progress", role: .destructive) { confirmingReset = true }
                }
            }
            .navigationTitle("Xiangqi Puzzles")
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .daily(let day):
                    if let puzzle = PuzzleLibrary.daily(dayNumber: day) {
                        PuzzleView(puzzle: puzzle, dailyDay: day)
                    }
                case .level(let level): LevelView(level: level)
                case .puzzle(let puzzle): PuzzleView(puzzle: puzzle)
                }
            }
            .sheet(isPresented: $showingRules) { RulesView() }
            .confirmationDialog("Reset all progress?", isPresented: $confirmingReset, titleVisibility: .visible) {
                Button("Reset progress", role: .destructive) { progress.reset() }
            } message: {
                Text("This clears your solved puzzles and daily streak.")
            }
        }
    }

    private var dailyRow: some View {
        HStack(spacing: 14) {
            PieceView(piece: Piece(.red, .general), size: 52)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Daily puzzle").font(.headline)
                Text(dailyDetail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private var dailyDetail: String {
        let streak = progress.streak
        let days = streak == 1 ? "1-day streak" : "\(streak)-day streak"
        if progress.solvedTodaysPuzzle { return "Solved · \(days)" }
        return streak > 0 ? "\(days) to keep" : "Mate Black by continuous check"
    }

    private func levelRow(_ level: PuzzleLevel) -> some View {
        let solved = progress.solvedCount(in: level.puzzles)
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(level.title)
                if let note = level.theme?.summary
                    ?? (level.id == 0 ? "New to Chinese chess? Start here: one move, only a few pieces" : nil) {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text("\(solved)/\(level.puzzles.count)")
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .accessibilityLabel("\(solved) of \(level.puzzles.count) solved")
        }
    }
}

struct LevelView: View {
    @Environment(ProgressStore.self) private var progress
    let level: PuzzleLevel

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 12)], spacing: 12) {
                ForEach(Array(level.puzzles.enumerated()), id: \.element.id) { i, puzzle in
                    NavigationLink(value: Route.puzzle(puzzle)) { cell(i + 1, progress.result(for: puzzle)) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("puzzle-\(puzzle.id)")
                }
            }
            .padding()
        }
        .navigationTitle(level.title)
    }

    private func cell(_ number: Int, _ result: ProgressStore.Result?) -> some View {
        VStack(spacing: 4) {
            Text("\(number)").font(.title3.weight(.semibold)).monospacedDigit()
            Image(systemName: icon(result))
                .font(.caption)
                .foregroundStyle(result == nil ? Color.secondary : Color.green)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puzzle \(number), \(status(result))")
    }

    private func icon(_ result: ProgressStore.Result?) -> String {
        switch result {
        case .clean: "star.fill"
        case .assisted: "checkmark"
        case nil: "circle"
        }
    }

    private func status(_ result: ProgressStore.Result?) -> String {
        switch result {
        case .clean: "solved first try"
        case .assisted: "solved"
        case nil: "not solved"
        }
    }
}
