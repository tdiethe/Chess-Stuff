// Mines puzzles from noisy self-play.
//
//   swift run -c release PuzzleGen <seed> <seconds>   → candidate JSON lines on stdout
//
// A candidate is a position where a mate by continuous check has just become available, its first
// move is unique, and at least one other check fails. Tools/select_puzzles.py picks the best.
import Foundation
import XiangqiKit

struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

func value(_ kind: PieceKind) -> Int {
    switch kind {
    case .general: 10_000
    case .chariot: 900
    case .cannon: 450
    case .horse: 400
    case .advisor, .elephant: 200
    case .soldier: 100
    }
}

/// Material, plus a small reward for activity in the enemy half, from the mover's side.
func evaluate(_ p: Position) -> Int {
    var score = 0
    for s in Square.all {
        guard let piece = p[s] else { continue }
        let rank = piece.side == .red ? s.rank : 9 - s.rank
        var v = value(piece.kind)
        switch piece.kind {
        case .soldier: if rank >= 5 { v += 80 + (4 - abs(s.file - 4)) * 12 }
        case .chariot, .horse, .cannon: v += min(rank, 7) * 7 + (4 - abs(s.file - 4)) * 4
        default: break
        }
        score += piece.side == p.sideToMove ? v : -v
    }
    return score
}

func search(_ p: Position, _ depth: Int, _ alpha: Int, _ beta: Int) -> Int {
    var alpha = alpha
    if depth <= 0 {
        let standing = evaluate(p)
        if standing >= beta || depth <= -3 { return standing }
        alpha = max(alpha, standing)
    }
    var moves = p.legalMoves()
    if moves.isEmpty { return -100_000 - depth }
    if depth <= 0 { moves = moves.filter { p[$0.to] != nil } }
    moves.sort { (p[$0.to].map { value($0.kind) } ?? 0) > (p[$1.to].map { value($0.kind) } ?? 0) }
    for m in moves {
        let score = -search(p.playing(m), depth - 1, -beta, -alpha)
        if score >= beta { return score }
        alpha = max(alpha, score)
    }
    return alpha
}

struct Candidate: Encodable {
    var fen: String, mateIn: Int, solution: [String], pattern: MatePattern
    var checks: Int, sacrifices: Int, firstIsCapture: Bool, pieces: Int, game: String
}

if CommandLine.arguments.dropFirst().first == "simplify" {
    try simplifyCandidates()
    exit(0)
}

let limit = 5
let seed = UInt64(CommandLine.arguments.dropFirst().first ?? "1") ?? 1
let deadline = Date().addingTimeInterval(Double(CommandLine.arguments.dropFirst(2).first ?? "50") ?? 50)
var rng = SeededGenerator(state: seed &* 1_000_003)
let encoder = JSONEncoder()
var game = 0

while Date() < deadline {
    game += 1
    var p = Position.start
    var hadMate: [Side: Bool] = [:]
    for ply in 0..<160 where Date() < deadline {
        let moves = p.legalMoves()
        if moves.isEmpty { break }

        let solver = MateSolver()
        let length = ply < 12 ? nil : solver.shortestMate(p, limit: limit)
        if let n = length, hadMate[p.sideToMove] != true {
            let q = p.sideToMove == .red ? p : p.colorSwapped
            let checks = MateSolver.checkingMoves(q)
            if checks.count > 1, solver.winningMoves(q, within: n).count == 1,
               let line = solver.mainLine(q, limit: n) {
                var end = q, sacrifices = 0
                for (i, m) in line.enumerated() {
                    // A reply that captures the piece just moved means it was offered.
                    if i % 2 == 1, m.to == line[i - 1].to { sacrifices += 1 }
                    end = end.playing(m)
                }
                if let pattern = MatePattern(mated: end) {
                    let c = Candidate(fen: q.fen, mateIn: n, solution: line.map(\.description), pattern: pattern,
                                      checks: checks.count, sacrifices: sacrifices,
                                      firstIsCapture: q[line[0].to] != nil,
                                      pieces: Square.all.filter { q[$0] != nil }.count, game: "\(seed)-\(game)")
                    print(String(decoding: try encoder.encode(c), as: UTF8.self))
                }
            }
        }
        hadMate[p.sideToMove] = length != nil

        if ply < 6 {
            p = p.playing(moves.randomElement(using: &rng)!)
        } else {
            let scored = moves.map { m in
                (m, -search(p.playing(m), 1, -1_000_000, 1_000_000) + Int.random(in: 0..<120, using: &rng))
            }
            p = p.playing(scored.max { $0.1 < $1.1 }!.0)
        }
    }
}
FileHandle.standardError.write(Data("seed \(seed): \(game) games\n".utf8))
