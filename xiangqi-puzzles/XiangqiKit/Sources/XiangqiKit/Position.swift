/// A board position plus the side to move, with full Xiangqi move legality
/// (horse legs, elephant eyes, cannon screens, palace, river and facing generals).
public struct Position: Hashable, Sendable {
    var board: [Int8]
    public private(set) var sideToMove: Side
    /// Incremental Zobrist key of the board and the side to move.
    public private(set) var key: UInt64
    private var redGeneral: Int
    private var blackGeneral: Int

    public static let startFEN = "rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w"
    public static let start = Position(fen: startFEN)!

    /// Returns nil unless the FEN describes ten ranks of nine files with exactly one general each.
    public init?(fen: String) {
        let fields = fen.split(separator: " ")
        guard let placement = fields.first else { return nil }
        let rows = placement.split(separator: "/", omittingEmptySubsequences: false)
        guard rows.count == 10 else { return nil }

        var board = [Int8](repeating: 0, count: 90)
        var generals: [Side: Int] = [:]
        for (i, row) in rows.enumerated() {
            var file = 0
            for ch in row {
                if let gap = ch.wholeNumberValue {
                    file += gap
                } else {
                    guard file < 9, let kind = PieceKind(letter: Character(ch.uppercased())) else { return nil }
                    let side: Side = ch.isUppercase ? .red : .black
                    let index = (9 - i) * 9 + file
                    if kind == .general {
                        guard generals[side] == nil, Geometry.inPalace(index, side) else { return nil }
                        generals[side] = index
                    }
                    board[index] = Piece(side, kind).code
                    file += 1
                }
            }
            guard file == 9 else { return nil }
        }
        guard let red = generals[.red], let black = generals[.black] else { return nil }
        let side: Side = fields.count > 1 && fields[1] == "b" ? .black : .red
        self.init(board: board, sideToMove: side, red: red, black: black)
    }

    private init(board: [Int8], sideToMove: Side, red: Int, black: Int) {
        self.board = board
        self.sideToMove = sideToMove
        redGeneral = red
        blackGeneral = black
        key = sideToMove == .black ? Zobrist.side : 0
        for (i, code) in board.enumerated() where code != 0 { key ^= Zobrist.key(code, i) }
    }

    public var fen: String {
        var rows: [String] = []
        for rank in stride(from: 9, through: 0, by: -1) {
            var row = "", gap = 0
            for file in 0..<9 {
                if let piece = Piece(code: board[rank * 9 + file]) {
                    if gap > 0 { row += "\(gap)"; gap = 0 }
                    let letter = String(piece.kind.letter)
                    row += piece.side == .red ? letter : letter.lowercased()
                } else {
                    gap += 1
                }
            }
            if gap > 0 { row += "\(gap)" }
            rows.append(row)
        }
        return rows.joined(separator: "/") + (sideToMove == .red ? " w" : " b")
    }

    public subscript(square: Square) -> Piece? { Piece(code: board[square.index]) }

    /// The same position with colours swapped and the board turned round, so Red is to move
    /// whenever Black was.
    public var colorSwapped: Position {
        var swapped = [Int8](repeating: 0, count: 90)
        for i in 0..<90 { swapped[89 - i] = -board[i] }
        return Position(board: swapped, sideToMove: sideToMove.opponent,
                        red: 89 - blackGeneral, black: 89 - redGeneral)
    }

    public func general(of side: Side) -> Square {
        Square(index: side == .red ? redGeneral : blackGeneral)
    }

    // MARK: Making moves

    /// Plays a pseudo-legal move and returns the captured code for `unmake`.
    mutating func make(_ from: Int, _ to: Int) -> Int8 {
        let code = board[from], captured = board[to]
        board[to] = code
        board[from] = 0
        key ^= Zobrist.key(code, from) ^ Zobrist.key(code, to) ^ Zobrist.side
        if captured != 0 { key ^= Zobrist.key(captured, to) }
        if code == 1 { redGeneral = to } else if code == -1 { blackGeneral = to }
        sideToMove = sideToMove.opponent
        return captured
    }

    mutating func unmake(_ from: Int, _ to: Int, _ captured: Int8) {
        let code = board[to]
        board[from] = code
        board[to] = captured
        key ^= Zobrist.key(code, from) ^ Zobrist.key(code, to) ^ Zobrist.side
        if captured != 0 { key ^= Zobrist.key(captured, to) }
        if code == 1 { redGeneral = from } else if code == -1 { blackGeneral = from }
        sideToMove = sideToMove.opponent
    }

    /// The position after a legal move.
    public func playing(_ move: Move) -> Position {
        var next = self
        _ = next.make(move.from.index, move.to.index)
        return next
    }

    // MARK: Legal moves

    public func legalMoves() -> [Move] {
        var scratch = self
        return pseudoLegalMoves().filter { scratch.isLegalPseudo($0) }
    }

    public func legalMoves(from square: Square) -> [Move] {
        legalMoves().filter { $0.from == square }
    }

    public func isLegal(_ move: Move) -> Bool { legalMoves().contains(move) }

    private mutating func isLegalPseudo(_ move: Move) -> Bool {
        let mover = sideToMove
        let captured = make(move.from.index, move.to.index)
        defer { unmake(move.from.index, move.to.index, captured) }
        return !isInCheck(mover)
    }

    /// Checkmate or stalemate; in Xiangqi the side with no legal move loses either way.
    public var isLost: Bool { legalMoves().isEmpty }
    public var isCheckmate: Bool { isInCheck(sideToMove) && isLost }

    func pseudoLegalMoves() -> [Move] {
        var moves: [Move] = []
        moves.reserveCapacity(64)
        let sign = sideToMove.rawValue
        board.withUnsafeBufferPointer { b in
            for from in 0..<90 where b[from] * sign > 0 {
                func add(_ to: Int) {
                    if b[to] * sign <= 0 {
                        moves.append(Move(from: Square(index: from), to: Square(index: to)))
                    }
                }
                switch PieceKind(rawValue: abs(b[from]))! {
                case .general:
                    for to in Geometry.orthogonal[from] where Geometry.inPalace(to, sideToMove) { add(to) }
                case .advisor:
                    for to in Geometry.diagonal[from] where Geometry.inPalace(to, sideToMove) { add(to) }
                case .elephant:
                    for (eye, to) in Geometry.elephant[from]
                    where b[eye] == 0 && Geometry.isHome(to, sideToMove) { add(to) }
                case .horse:
                    for (leg, to) in Geometry.horse[from] where b[leg] == 0 { add(to) }
                case .chariot:
                    for ray in Geometry.rays[from] {
                        for to in ray {
                            add(to)
                            if b[to] != 0 { break }
                        }
                    }
                case .cannon:
                    for ray in Geometry.rays[from] {
                        var screened = false
                        for to in ray {
                            if !screened {
                                if b[to] == 0 { add(to) } else { screened = true }
                            } else if b[to] != 0 {
                                add(to)
                                break
                            }
                        }
                    }
                case .soldier:
                    let forward = from + 9 * Int(sign)
                    if (0..<90).contains(forward) { add(forward) }
                    if !Geometry.isHome(from, sideToMove) {
                        if from % 9 > 0 { add(from - 1) }
                        if from % 9 < 8 { add(from + 1) }
                    }
                }
            }
        }
        return moves
    }

    // MARK: Checks

    /// True when `side`'s general is attacked, or faces the other general on an open file.
    public func isInCheck(_ side: Side) -> Bool { !attackers(of: side, firstOnly: true).isEmpty }

    /// Squares of every piece giving check to `side`.
    public func checkers(of side: Side) -> [Square] {
        attackers(of: side, firstOnly: false).map(Square.init(index:))
    }

    private func attackers(of side: Side, firstOnly: Bool) -> [Int] {
        let king = side == .red ? redGeneral : blackGeneral
        let enemy = side.opponent.rawValue
        var found: [Int] = []
        board.withUnsafeBufferPointer { b in
            for ray in Geometry.rays[king] {
                var screened = false
                for s in ray where b[s] != 0 {
                    let code = b[s] * enemy
                    if screened {
                        if code == PieceKind.cannon.rawValue { found.append(s) }
                        break
                    }
                    if code == PieceKind.chariot.rawValue || code == PieceKind.general.rawValue {
                        found.append(s)
                    }
                    screened = true
                }
                if firstOnly && !found.isEmpty { return }
            }
            for (leg, s) in Geometry.horseAttackers[king]
            where b[s] * enemy == PieceKind.horse.rawValue && b[leg] == 0 { found.append(s) }
            // A soldier attacks one step forward, or sideways once it has crossed the river;
            // any soldier beside a general has necessarily crossed.
            for s in [king - 9 * Int(enemy), king - 1, king + 1]
            where (0..<90).contains(s) && b[s] * enemy == PieceKind.soldier.rawValue { found.append(s) }
        }
        return found
    }

    /// Number of move sequences of the given length; used to validate move generation.
    public func perft(_ depth: Int) -> Int {
        if depth == 0 { return 1 }
        let moves = legalMoves()
        if depth == 1 { return moves.count }
        var scratch = self
        var total = 0
        for m in moves {
            let captured = scratch.make(m.from.index, m.to.index)
            total += scratch.perft(depth - 1)
            scratch.unmake(m.from.index, m.to.index, captured)
        }
        return total
    }
}

/// Precomputed board geometry.
enum Geometry {
    static func inPalace(_ s: Int, _ side: Side) -> Bool {
        let file = s % 9, rank = s / 9
        return (3...5).contains(file) && (side == .red ? rank <= 2 : rank >= 7)
    }

    /// True on the side's own half of the river.
    static func isHome(_ s: Int, _ side: Side) -> Bool { side == .red ? s < 45 : s >= 45 }

    private static func offset(_ s: Int, _ df: Int, _ dr: Int) -> Int? {
        let file = s % 9 + df, rank = s / 9 + dr
        return (0..<9).contains(file) && (0..<10).contains(rank) ? rank * 9 + file : nil
    }

    private static let straight = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    private static let slanted = [(1, 1), (1, -1), (-1, 1), (-1, -1)]

    static let orthogonal: [[Int]] = (0..<90).map { s in straight.compactMap { offset(s, $0.0, $0.1) } }
    static let diagonal: [[Int]] = (0..<90).map { s in slanted.compactMap { offset(s, $0.0, $0.1) } }

    /// Squares in each straight direction, nearest first.
    static let rays: [[[Int]]] = (0..<90).map { s in
        straight.map { d in (1...9).compactMap { offset(s, d.0 * $0, d.1 * $0) } }
    }

    static let elephant: [[(eye: Int, to: Int)]] = (0..<90).map { s in
        slanted.compactMap { d in
            offset(s, d.0 * 2, d.1 * 2).map { (offset(s, d.0, d.1)!, $0) }
        }
    }

    static let horse: [[(leg: Int, to: Int)]] = (0..<90).map { s in
        straight.flatMap { d in
            [1, -1].compactMap { side in
                // Two steps along `d`, one across; the leg is the first step along `d`.
                offset(s, d.0 * 2 + d.1 * side, d.1 * 2 + d.0 * side).map { (offset(s, d.0, d.1)!, $0) }
            }
        }
    }

    /// For a target square, every horse origin with the leg that would block it.
    static let horseAttackers: [[(leg: Int, from: Int)]] = {
        var table = [[(leg: Int, from: Int)]](repeating: [], count: 90)
        for from in 0..<90 { for (leg, to) in horse[from] { table[to].append((leg, from)) } }
        return table
    }()
}

enum Zobrist {
    static let side = mix(0xFFFF)
    private static let table: [UInt64] = (0..<(15 * 90)).map { mix(UInt64($0)) }

    static func key(_ code: Int8, _ square: Int) -> UInt64 { table[(Int(code) + 7) * 90 + square] }

    /// SplitMix64, so keys are the same on every run.
    private static func mix(_ n: UInt64) -> UInt64 {
        var z = (n &+ 1) &* 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
