/// Proves mates by continuous check (連將殺): every attacking move gives check, and every legal
/// defence is examined. "Mate in n" counts the attacker's moves.
public final class MateSolver {
    private struct Entry { var provenIn = Int.max; var disprovenIn = 0 }
    private var table: [UInt64: Entry] = [:]

    public init() {}

    /// Legal moves that give check.
    public static func checkingMoves(_ position: Position) -> [Move] {
        let defender = position.sideToMove.opponent
        return position.legalMoves().filter { position.playing($0).isInCheck(defender) }
    }

    /// Can the side to move force mate within `limit` of its own moves?
    public func canMate(_ position: Position, within limit: Int) -> Bool {
        guard limit > 0 else { return false }
        let entry = table[position.key] ?? Entry()
        if entry.provenIn <= limit { return true }
        if entry.disprovenIn >= limit { return false }

        let proven = Self.checkingMoves(position).contains { isLost(position.playing($0), within: limit - 1) }
        var updated = table[position.key] ?? Entry()
        if proven {
            updated.provenIn = min(updated.provenIn, limit)
        } else {
            updated.disprovenIn = max(updated.disprovenIn, limit)
        }
        table[position.key] = updated
        return proven
    }

    /// Is the side to move mated within `limit` further attacking moves, whatever it plays?
    public func isLost(_ position: Position, within limit: Int) -> Bool {
        let replies = position.legalMoves()
        if replies.isEmpty { return true }
        return limit > 0 && replies.allSatisfy { canMate(position.playing($0), within: limit) }
    }

    /// Length of the shortest mate, or nil if there is none within `limit`.
    public func shortestMate(_ position: Position, limit: Int) -> Int? {
        guard limit > 0 else { return nil }
        return (1...limit).first { canMate(position, within: $0) }
    }

    /// Every checking move that still mates within `limit`.
    public func winningMoves(_ position: Position, within limit: Int) -> [Move] {
        Self.checkingMoves(position).filter { isLost(position.playing($0), within: limit - 1) }
    }

    /// The defence that holds out longest, preferring captures among equals.
    public func bestDefence(_ position: Position, limit: Int) -> Move? {
        position.legalMoves()
            .map { move in
                let length = shortestMate(position.playing(move), limit: limit) ?? limit + 1
                return (move: move, score: length * 2 + (position[move.to] != nil ? 1 : 0))
            }
            .max { $0.score < $1.score }?.move
    }

    /// Fastest mate against the longest defence, starting with the attacker.
    public func mainLine(_ position: Position, limit: Int) -> [Move]? {
        guard let length = shortestMate(position, limit: limit) else { return nil }
        var line: [Move] = [], current = position
        for remaining in stride(from: length, through: 1, by: -1) {
            guard let move = winningMoves(current, within: remaining).first else { return nil }
            line.append(move)
            current = current.playing(move)
            guard let reply = bestDefence(current, limit: remaining - 1) else { return line }
            line.append(reply)
            current = current.playing(reply)
        }
        return nil
    }
}
