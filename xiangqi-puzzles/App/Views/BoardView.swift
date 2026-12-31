import SwiftUI
import XiangqiKit

struct BoardView: View {
    let model: PuzzleModel
    @AppStorage("showLetters") private var showLetters = true

    var body: some View {
        GeometryReader { proxy in
            let cell = proxy.size.width / 9
            ZStack(alignment: .topLeading) {
                BoardGrid(cell: cell)
                marks(cell)
                ForEach(model.tokens) { token in
                    PieceView(piece: token.piece, size: cell * 0.9, showLetter: showLetters,
                              isSelected: token.square == model.selected)
                        .position(point(token.square, cell))
                }
                .accessibilityHidden(true)
                ForEach(model.targets.sorted { $0.index < $1.index }, id: \.self) { square in
                    target(square, cell)
                }
                ForEach(Square.all, id: \.self) { square in
                    Button { model.tap(square) } label: {
                        Color.clear
                            .frame(width: cell, height: cell)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(label(square))
                    .accessibilityAddTraits(square == model.selected ? .isSelected : [])
                    .accessibilityIdentifier("square-\(name(square))")
                    .position(point(square, cell))
                }
            }
        }
        .aspectRatio(0.9, contentMode: .fit)
        .background(Theme.board)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private func marks(_ cell: CGFloat) -> some View {
        if let guarded = model.generalGuard {
            let a = point(guarded.general, cell), b = point(guarded.step.to, cell)
            Capsule()
                .fill(Theme.hint.opacity(0.35))
                .frame(width: cell * 0.4, height: abs(a.y - b.y) + cell * 0.4)
                .position(x: a.x, y: (a.y + b.y) / 2)
        }
        if let move = model.lastMove {
            ring(move.from, Theme.boardLine.opacity(0.6), cell)
            ring(move.to, Theme.boardLine.opacity(0.6), cell)
        }
        if let move = model.hint {
            ring(move.from, Theme.hint, cell)
            if model.hintShowsTarget { ring(move.to, Theme.hint, cell) }
        }
        if let general = model.checkedGeneral {
            Circle()
                .fill(Theme.red.opacity(0.45))
                .frame(width: cell * 1.15, height: cell * 1.15)
                .position(point(general, cell))
        }
    }

    private func ring(_ square: Square, _ color: Color, _ cell: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cell * 0.2)
            .strokeBorder(color, lineWidth: 2.5)
            .frame(width: cell, height: cell)
            .position(point(square, cell))
    }

    private func target(_ square: Square, _ cell: CGFloat) -> some View {
        let captures = model.position[square] != nil
        let size = captures ? cell * 0.98 : cell * 0.34
        return Circle()
            .fill(captures ? Color.clear : Theme.hint)
            .strokeBorder(captures ? Theme.hint : Color.white.opacity(0.9), lineWidth: captures ? 3.5 : 1.5)
            .frame(width: size, height: size)
            .position(point(square, cell))
            .allowsHitTesting(false)
    }

    private func point(_ square: Square, _ cell: CGFloat) -> CGPoint {
        CGPoint(x: (CGFloat(square.file) + 0.5) * cell, y: (CGFloat(9 - square.rank) + 0.5) * cell)
    }

    private func name(_ square: Square) -> String {
        "\(Array("abcdefghi")[square.file])\(square.rank)"
    }

    private func label(_ square: Square) -> String {
        var text = name(square)
        if let piece = model.position[square] {
            text += ", \(piece.side == .red ? "Red" : "Black") \(piece.kind.englishName)"
        }
        if model.targets.contains(square) { text += ", legal move" }
        return text
    }
}

private struct BoardGrid: View {
    let cell: CGFloat

    var body: some View {
        Canvas { context, _ in
            func p(_ file: Int, _ row: Int) -> CGPoint {
                CGPoint(x: (CGFloat(file) + 0.5) * cell, y: (CGFloat(row) + 0.5) * cell)
            }
            var lines = Path()
            func line(_ a: CGPoint, _ b: CGPoint) {
                lines.move(to: a)
                lines.addLine(to: b)
            }
            for row in 0..<10 { line(p(0, row), p(8, row)) }
            for file in 0..<9 {
                if file == 0 || file == 8 {
                    line(p(file, 0), p(file, 9))
                } else {
                    // Inner files stop at the river.
                    line(p(file, 0), p(file, 4))
                    line(p(file, 5), p(file, 9))
                }
            }
            for top in [0, 7] {
                line(p(3, top), p(5, top + 2))
                line(p(5, top), p(3, top + 2))
            }
            context.stroke(lines, with: .color(Theme.boardLine), lineWidth: 1)

            // Corner ticks on the starting points of cannons and soldiers.
            var ticks = Path()
            let gap = cell * 0.08, length = cell * 0.16
            let cannons = [(1, 2), (7, 2), (1, 7), (7, 7)]
            let soldiers = [0, 2, 4, 6, 8].flatMap { [($0, 3), ($0, 6)] }
            for (file, row) in cannons + soldiers {
                let c = p(file, row)
                for dx in [CGFloat(-1), 1] where !(file == 0 && dx < 0) && !(file == 8 && dx > 0) {
                    for dy in [CGFloat(-1), 1] {
                        ticks.move(to: CGPoint(x: c.x + dx * (gap + length), y: c.y + dy * gap))
                        ticks.addLine(to: CGPoint(x: c.x + dx * gap, y: c.y + dy * gap))
                        ticks.addLine(to: CGPoint(x: c.x + dx * gap, y: c.y + dy * (gap + length)))
                    }
                }
            }
            context.stroke(ticks, with: .color(Theme.boardLine), lineWidth: 1)

            let font = Font.system(size: cell * 0.5, design: .serif)
            for (text, x) in [("楚 河", 2.5), ("漢 界", 6.5)] {
                context.draw(Text(text).font(font).foregroundColor(Theme.boardLine.opacity(0.7)),
                             at: CGPoint(x: x * cell, y: 5 * cell))
            }
        }
        .accessibilityHidden(true)
    }
}

struct PieceView: View {
    let piece: Piece
    let size: CGFloat
    var showLetter = false
    var isSelected = false

    private var color: Color { piece.side == .red ? Theme.red : Theme.ink }

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.piece)
                .shadow(color: .black.opacity(0.35), radius: isSelected ? 5 : 1.5, y: isSelected ? 4 : 1)
            Circle()
                .strokeBorder(color, lineWidth: size * 0.035)
                .padding(size * 0.07)
            VStack(spacing: -size * 0.06) {
                Text(piece.character)
                    .font(.system(size: size * (showLetter ? 0.46 : 0.58), weight: .semibold, design: .serif))
                if showLetter {
                    Text(MoveNotation.letter(for: piece.kind))
                        .font(.system(size: size * 0.24, weight: .bold))
                }
            }
            .foregroundStyle(color)
        }
        .frame(width: size, height: size)
        .scaleEffect(isSelected ? 1.12 : 1)
    }
}
