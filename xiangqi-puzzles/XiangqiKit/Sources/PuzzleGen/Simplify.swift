// Turns crowded mate-in-1 candidates into beginner puzzles by taking away every piece that does
// not matter:
//
//   swift run -c release PuzzleGen simplify < candidates.jsonl
import Foundation
import XiangqiKit

/// The only check that mates at once, if there is exactly one.
private func uniqueMate(_ p: Position) -> (move: Move, pattern: MatePattern)? {
    guard !p.isInCheck(.red), !p.isInCheck(.black) else { return nil }
    let mates = p.legalMoves().filter { p.playing($0).isLost }
    guard mates.count == 1, let pattern = MatePattern(mated: p.playing(mates[0])) else { return nil }
    return (mates[0], pattern)
}

/// The FEN with one square emptied.
private func removing(_ square: Square, from p: Position) -> Position? {
    var rows: [String] = []
    for rank in stride(from: 9, through: 0, by: -1) {
        rows.append((0..<9).map { file -> String in
            let s = Square(file: file, rank: rank)
            guard s != square, let piece = p[s] else { return "1" }
            let letter = String(piece.kind.letter)
            return piece.side == .red ? letter : letter.lowercased()
        }.joined())
    }
    return Position(fen: rows.joined(separator: "/") + " w")
}

func simplifyCandidates() throws {
    struct Input: Decodable { var fen: String, mateIn: Int, game: String }
    var seen = Set<String>()
    var rng = SeededGenerator(state: 7)
    while let line = readLine() {
        let input = try JSONDecoder().decode(Input.self, from: Data(line.utf8))
        guard input.mateIn == 1, var p = Position(fen: input.fen), let goal = uniqueMate(p) else { continue }
        let removable = Square.all.filter { p[$0].map { $0.kind != .general } ?? false }.shuffled(using: &rng)
        var changed = true
        while changed {
            changed = false
            for s in removable where p[s] != nil && s != goal.move.from {
                guard let next = removing(s, from: p), let mate = uniqueMate(next),
                      mate.move == goal.move, mate.pattern == goal.pattern else { continue }
                p = next
                changed = true
            }
        }
        guard seen.insert(p.fen).inserted else { continue }
        let c = Candidate(fen: p.fen, mateIn: 1, solution: [goal.move.description], pattern: goal.pattern,
                          checks: MateSolver.checkingMoves(p).count, sacrifices: 0,
                          firstIsCapture: p[goal.move.to] != nil,
                          pieces: Square.all.filter { p[$0] != nil }.count, game: input.game)
        print(String(decoding: try JSONEncoder().encode(c), as: UTF8.self))
    }
}
