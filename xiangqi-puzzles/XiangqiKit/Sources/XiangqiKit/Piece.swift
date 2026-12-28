public enum Side: Int8, Sendable, Codable {
    case red = 1
    case black = -1

    public var opponent: Side { self == .red ? .black : .red }
}

public enum PieceKind: Int8, CaseIterable, Sendable, Codable {
    case general = 1, advisor, elephant, horse, chariot, cannon, soldier

    /// Upper-case FEN letter.
    public var letter: Character {
        switch self {
        case .general: "K"
        case .advisor: "A"
        case .elephant: "B"
        case .horse: "N"
        case .chariot: "R"
        case .cannon: "C"
        case .soldier: "P"
        }
    }

    public init?(letter: Character) {
        guard let kind = Self.allCases.first(where: { $0.letter == letter }) else { return nil }
        self = kind
    }

    public var englishName: String {
        switch self {
        case .general: "General"
        case .advisor: "Advisor"
        case .elephant: "Elephant"
        case .horse: "Horse"
        case .chariot: "Chariot"
        case .cannon: "Cannon"
        case .soldier: "Soldier"
        }
    }
}

public struct Piece: Hashable, Sendable {
    public let side: Side
    public let kind: PieceKind

    public init(_ side: Side, _ kind: PieceKind) {
        self.side = side
        self.kind = kind
    }

    /// Signed code used in the board array: positive for Red, negative for Black.
    var code: Int8 { side.rawValue * kind.rawValue }

    init?(code: Int8) {
        guard code != 0, let kind = PieceKind(rawValue: abs(code)) else { return nil }
        self.init(code > 0 ? .red : .black, kind)
    }

    /// The traditional character printed on the piece.
    public var character: String {
        let red = side == .red
        switch kind {
        case .general: return red ? "帥" : "將"
        case .advisor: return red ? "仕" : "士"
        case .elephant: return red ? "相" : "象"
        case .horse: return red ? "傌" : "馬"
        case .chariot: return red ? "俥" : "車"
        case .cannon: return red ? "炮" : "砲"
        case .soldier: return red ? "兵" : "卒"
        }
    }
}

/// A point on the 9×10 board. File 0 is Red's left; rank 0 is Red's home rank.
public struct Square: Hashable, Sendable {
    public let index: Int

    public init(index: Int) {
        precondition((0..<90).contains(index))
        self.index = index
    }

    public init(file: Int, rank: Int) {
        precondition((0..<9).contains(file) && (0..<10).contains(rank))
        self.index = rank * 9 + file
    }

    public var file: Int { index % 9 }
    public var rank: Int { index / 9 }

    public static let all: [Square] = (0..<90).map(Square.init(index:))
}

public struct Move: Hashable, Sendable, CustomStringConvertible {
    public let from: Square
    public let to: Square

    public init(from: Square, to: Square) {
        self.from = from
        self.to = to
    }

    /// Parses UCCI coordinates such as `h2e2`.
    public init?(ucci: String) {
        let c = Array(ucci.utf8).map(Int.init)
        guard c.count == 4 else { return nil }
        let (f1, r1, f2, r2) = (c[0] - 97, c[1] - 48, c[2] - 97, c[3] - 48)
        guard (0..<9).contains(f1), (0..<9).contains(f2),
              (0..<10).contains(r1), (0..<10).contains(r2) else { return nil }
        self.init(from: Square(file: f1, rank: r1), to: Square(file: f2, rank: r2))
    }

    public var description: String {
        func name(_ s: Square) -> String { "\(Array("abcdefghi")[s.file])\(s.rank)" }
        return name(from) + name(to)
    }
}
