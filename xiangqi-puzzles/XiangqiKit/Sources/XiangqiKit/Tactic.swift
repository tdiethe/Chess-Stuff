/// What makes a puzzle a tactic: it wins a piece rather than giving mate.
///
/// The app has no engine that can judge such positions, so Tools/tactics works the answers out
/// beforehand and stores them here.
public struct Tactic: Codable, Hashable, Sendable {
    public enum Theme: String, Codable, Sendable, CaseIterable {
        case fork, skewer, forced, pin, discovered

        public var title: String {
            switch self {
            case .fork: "Forks"
            case .skewer: "Skewers"
            case .forced: "Forced blocks"
            case .pin: "Pins and traps"
            case .discovered: "Discovered attacks"
            }
        }

        /// The idea in one line.
        public var summary: String {
            switch self {
            case .fork: "Attack two pieces at once"
            case .skewer: "Attack a piece, then take the one behind it"
            case .forced: "Check, so that a piece has to block, then take it"
            case .pin: "Attack a piece that can't get away"
            case .discovered: "Move one piece to open a line for another"
            }
        }

        /// Why it worked, once the puzzle is over.
        public func explanation(winning piece: PieceKind) -> String {
            let name = piece.englishName
            return switch self {
            case .fork: "A fork: your move attacked two pieces at once, and Black could only save one."
            case .skewer: "A skewer: the \(name) stood behind the piece you attacked, so you could take it next."
            case .forced: "The check could only be met by putting the \(name) in the way, where you could take it."
            case .pin: "The \(name) was attacked, and Black had no good way to save it."
            case .discovered: "A discovered attack: moving one piece opened the line for another to take the \(name)."
            }
        }
    }

    public let theme: Theme
    /// The piece Red wins.
    public let wins: PieceKind
    /// For each Red move in turn, Black's best answer to every move that throws the win away.
    /// A legal move that is missing keeps the win but isn't the quickest.
    public let answers: [[String: String]]

    private enum CodingKeys: String, CodingKey { case theme, wins, answers }

    public init(theme: Theme, wins: PieceKind, answers: [[String: String]]) {
        self.theme = theme
        self.wins = wins
        self.answers = answers
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        theme = try values.decode(Theme.self, forKey: .theme)
        let letter = try values.decode(String.self, forKey: .wins)
        guard letter.count == 1, let kind = PieceKind(letter: Character(letter)) else {
            throw DecodingError.dataCorruptedError(forKey: .wins, in: values, debugDescription: "Unknown piece \(letter)")
        }
        wins = kind
        answers = try values.decode([[String: String]].self, forKey: .answers)
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(theme, forKey: .theme)
        try values.encode(String(wins.letter), forKey: .wins)
        try values.encode(answers, forKey: .answers)
    }
}

extension Position {
    /// Says in plain words what Black's `reply` to a failed tactic does.
    public func describeAnswer(_ reply: Move, saving wanted: PieceKind) -> String {
        guard let piece = self[reply.from] else { return "" }
        if let taken = self[reply.to] {
            return "Black's \(piece.kind.englishName) takes your \(taken.kind.englishName)"
        }
        if playing(reply).isInCheck(sideToMove.opponent) { return "Black's \(piece.kind.englishName) gives check" }
        if piece.kind == wanted { return "Black's \(piece.kind.englishName) gets away" }
        return "That doesn't win the \(wanted.englishName)"
    }
}
