import Foundation

public struct GameStanding: Codable, Hashable {
    public var name: String
    public var score: String
    public var isWinner: Bool
}

/// Choices made before a game. `option` is the format for Ciccopaolo and the pairing (0, 1, 2) for Burraco
public struct GameSetup: Codable, Hashable {
    public var playerIds: [UUID]
    public var target: Int?
    public var option: String?
}

public struct TargetSpec {
    public var label: String
    public var presets: [Int]
    public var standard: Int
    public var range: ClosedRange<Int>
}

/// Every game the app knows. The setup screen, home, history and rematch are driven by this
public enum GameID: String, CaseIterable, Identifiable, Codable, Hashable {
    case burraco, scopa, briscola, bisca, ciccopaolo, scala, standard

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .burraco: return "Burraco"
        case .scopa: return "Scopa"
        case .briscola: return "Briscola"
        case .bisca: return "Bisca"
        case .ciccopaolo: return "Ciccopaolo"
        case .scala: return "Scala 40"
        case .standard: return "Punti liberi"
        }
    }

    public var playerRange: ClosedRange<Int> {
        switch self {
        case .burraco: return 2...4
        case .scopa, .briscola: return 2...2
        case .ciccopaolo: return 2...3
        case .bisca, .scala, .standard: return 2...12
        }
    }

    public var playersText: String {
        switch self {
        case .burraco: return "Da 2 a 4 giocatori"
        case .scopa, .briscola: return "2 giocatori"
        case .ciccopaolo: return "2 o 3 giocatori"
        case .bisca, .scala, .standard: return "Da 2 giocatori"
        }
    }

    public var target: TargetSpec? {
        switch self {
        case .burraco: return TargetSpec(label: "Punti per vincere", presets: [505, 1005, 2005], standard: 2005, range: 100...9999)
        case .scopa: return TargetSpec(label: "Punti per vincere", presets: [11, 21], standard: 11, range: 5...99)
        case .briscola: return TargetSpec(label: "Mani da vincere", presets: [1, 2, 3], standard: 2, range: 1...9)
        case .bisca: return TargetSpec(label: "Vite a testa", presets: [3, 5, 7, 10], standard: 5, range: 1...99)
        case .ciccopaolo: return TargetSpec(label: "Punti per vincere", presets: [21, 31], standard: 21, range: 5...99)
        case .scala: return TargetSpec(label: "Si esce a", presets: [101, 151, 201, 301], standard: 101, range: 50...999)
        case .standard: return nil
        }
    }

    /// Finds the game of a history entry, including names used by older versions
    public init?(historyName: String?) {
        guard let historyName else { return nil }
        if let match = GameID.allCases.first(where: { $0.title == historyName }) { self = match }
        else if historyName.hasPrefix("Punti") { self = .standard }
        else { return nil }
    }
}

public enum BurracoPairing {
    /// Four players form two pairs in one of three ways; otherwise everyone plays alone
    public static func sides(_ players: [Player], pairing: Int) -> [[Player]] {
        guard players.count == 4 else { return players.map { [$0] } }
        let ways = [[[0, 1], [2, 3]], [[0, 2], [1, 3]], [[0, 3], [1, 2]]]
        return ways[((pairing % 3) + 3) % 3].map { pair in pair.map { players[$0] } }
    }
}

public extension Int {
    /// "−35" with a real minus sign
    var plainScore: String { self < 0 ? "−\(abs(self))" : "\(self)" }
    /// "+35", "−35", "0"
    var signedScore: String { self > 0 ? "+\(self)" : plainScore }
}
