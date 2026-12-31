/// Traditional move notation, in Chinese (炮二平五) and Western (C2=5) forms.
public struct MoveNotation: Hashable, Sendable {
    public let chinese: String
    public let western: String

    /// Letters used in Western notation: K A E H R C P.
    public static func letter(for kind: PieceKind) -> String {
        switch kind {
        case .horse: "H"
        case .elephant: "E"
        default: String(kind.letter)
        }
    }

    /// A piece's name with what is printed on it, such as "Chariot 俥 (R)": the letters are the
    /// traditional ones, so they don't always match the name.
    public static func label(for piece: Piece) -> String {
        "\(piece.kind.englishName) \(piece.character) (\(letter(for: piece.kind)))"
    }

    /// `move` must be legal in `position`.
    public init(_ move: Move, in position: Position) {
        guard let piece = position[move.from] else {
            chinese = ""
            western = ""
            return
        }
        let red = piece.side == .red
        func digit(_ n: Int) -> String { red ? String(Array("一二三四五六七八九")[n - 1]) : "\(n)" }
        // Each side numbers files from its own right.
        func fileNumber(_ s: Square) -> Int { red ? 9 - s.file : s.file + 1 }

        let advance = (move.to.rank - move.from.rank) * (red ? 1 : -1)
        let changesFile = [.horse, .elephant, .advisor].contains(piece.kind)
        let target = advance == 0 || changesFile ? fileNumber(move.to) : abs(advance)
        let (chineseAction, westernAction) = advance == 0 ? ("平", "=") : advance > 0 ? ("進", "+") : ("退", "-")

        let letter = Self.letter(for: piece.kind)

        // Pieces sharing a file are told apart by which is further forward.
        let tandem = (0..<10).map { Square(file: move.from.file, rank: $0) }
            .filter { position[$0] == piece }
            .sorted { red ? $0.rank > $1.rank : $0.rank < $1.rank }
        let chineseName: String, westernName: String
        if tandem.count > 1, piece.kind != .advisor, piece.kind != .elephant {
            let place = tandem.firstIndex(of: move.from)!
            let isLast = place == tandem.count - 1
            chineseName = (place == 0 ? "前" : isLast ? "後" : tandem.count == 3 ? "中" : digit(place + 1))
                + piece.character
            westernName = tandem.count == 2 ? (place == 0 ? "+" : "-") + letter : "\(place + 1)\(letter)"
        } else {
            chineseName = piece.character + digit(fileNumber(move.from))
            westernName = letter + "\(fileNumber(move.from))"
        }
        chinese = chineseName + chineseAction + digit(target)
        western = westernName + westernAction + "\(target)"
    }
}
