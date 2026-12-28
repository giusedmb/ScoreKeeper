import Foundation
import UIKit

/// Cards read in a photo and what they are worth. Same rules as js/burraco-scan.js on the website.
/// Codes: rank A 2-10 J Q K + suit H D C S ("10H"), "JK" for a joker, "?" when unreadable.
struct ScannedCard: Identifiable, Hashable {
    let id = UUID()
    var code: String { didSet { was = nil } }
    /// What the photo reader saw, when the rules corrected it
    var was: String?

    static let ranks = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
    static let suits = ["H", "D", "C", "S"]

    init(_ raw: String) {
        let c = raw.trimmingCharacters(in: .whitespaces).uppercased()
        let valid = c == "JK" || (Self.suits.contains(String(c.suffix(1))) && Self.ranks.contains(String(c.dropLast())))
        code = valid ? c : "?"
    }

    var isUnknown: Bool { code == "?" }
    var isJoker: Bool { code == "JK" }
    var rank: String? { isUnknown || isJoker ? nil : String(code.dropLast()) }
    var suit: String? { isUnknown || isJoker ? nil : String(code.suffix(1)) }
    /// Ace 1 … King 13
    var number: Int? { rank.flatMap { Self.ranks.firstIndex(of: $0) }.map { $0 + 1 } }
    var kind: BurracoCardKind? {
        if isUnknown { return nil }
        guard let number else { return .jolly }
        return number == 2 ? .two : number == 1 ? .ace : number >= 8 ? .high : .low
    }
}

struct ScannedMeld: Identifiable, Hashable {
    let id = UUID()
    var cards: [ScannedCard]

    var points: Int { cards.reduce(0) { $0 + ($1.kind?.points ?? 0) } }

    /// false when the cards cannot be a meld (a run with a gap, or mixed ranks and suits): a sign of a misread
    var isLegal: Bool {
        let base = cards.filter { !$0.isJoker && !$0.isUnknown && $0.number != 2 }
        guard cards.count >= 3, !cards.contains(where: \.isUnknown), let first = base.first,
              !base.allSatisfy({ $0.rank == first.rank }) else { return true }
        guard base.allSatisfy({ $0.suit == first.suit }) else { return false }
        let numbers = base.compactMap(\.number), twoAces = numbers.filter { $0 == 1 }.count == 2
        return [false, true].contains { aceHigh in
            var ranks = Set(numbers.map { $0 == 1 && aceHigh ? 14 : $0 })
            let repeated = numbers.count - ranks.count
            if repeated > (twoAces ? 1 : 0) { return false }
            if repeated > 0 { ranks.formUnion([1, 14]) }
            return ranks.max()! - ranks.min()! + 1 - ranks.count <= cards.count - base.count
        }
    }

    /// nil with fewer than 7 cards, while a card is unknown, or when the cards cannot be a meld
    var burraco: BurracoMeldKind? {
        guard cards.count >= 7, !cards.contains(where: \.isUnknown), isLegal else { return nil }
        let jokers = cards.filter(\.isJoker).count
        let twos = cards.filter { $0.number == 2 }
        let base = cards.filter { !$0.isJoker && $0.number != 2 }
        guard let first = base.first else { return .dirty }
        if base.allSatisfy({ $0.rank == first.rank }) { // set: every joker and 2 is wild
            return jokers + twos.count == 0 ? .clean : base.count >= 7 ? .semi : .dirty
        }
        var found: [(wild: Int, longest: Int)] = []
        for aceHigh in [false, true] {
            let ranks = Set(base.compactMap(\.number).map { $0 == 1 && aceHigh ? 14 : $0 })
            for natural in twos.contains(where: { $0.suit == first.suit }) ? [true, false] : [false] {
                let sorted = (natural ? ranks.union([2]) : ranks).sorted()
                let gaps = sorted.last! - sorted.first! + 1 - sorted.count
                let wild = jokers + twos.count - (natural ? 1 : 0) + (base.count - ranks.count)
                if gaps > wild { continue }
                var run = 1, longest = 1
                for i in 1..<max(1, sorted.count) { run = sorted[i] == sorted[i - 1] + 1 ? run + 1 : 1; longest = max(longest, run) }
                found.append((wild, longest))
            }
        }
        guard let best = found.min(by: { $0.wild == $1.wild ? $0.longest > $1.longest : $0.wild < $1.wild }) else { return .dirty }
        return best.wild == 0 ? .clean : best.longest >= 7 ? .semi : .dirty
    }
}

enum BurracoScan {
    /// The website that hosts the reader. The free model key stays there, never in the app.
    static let endpoint = URL(string: "https://website4scores.vercel.app/api/scan")!

    enum Kind: String { case table, hand }

    enum Failure: LocalizedError {
        case busy, notConfigured, offline, unreadable
        var errorDescription: String? {
            switch self {
            case .busy: return "Il servizio gratuito è occupato. Riprova tra un minuto o scrivi i punti."
            case .notConfigured: return "La lettura delle foto non è ancora attiva. Scrivi i punti."
            case .offline: return "Manca la connessione. Riprova o scrivi i punti."
            case .unreadable: return "Non riesco a leggere le carte. Allargale di più e riprova, o scrivi i punti."
            }
        }
    }

    static func read(_ image: UIImage, kind: Kind) async throws -> [ScannedMeld] {
        guard let jpeg = jpeg(image) else { throw Failure.unreadable }
        var request = URLRequest(url: endpoint, timeoutInterval: 65)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["image": "data:image/jpeg;base64,\(jpeg.base64EncodedString())", "kind": kind.rawValue])
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: request) }
        catch let error as URLError where error.code == .cancelled { throw CancellationError() }
        catch { throw Failure.offline }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: break
        case 429: throw Failure.busy
        case 404, 503: throw Failure.notConfigured
        default: throw Failure.unreadable
        }
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data) else { throw Failure.unreadable }
        return melds(from: reply)
    }

    /// The website corrects cards that make a meld impossible and says which
    struct Reply: Decodable {
        struct Fix: Decodable { var meld: Int, card: Int, was: String }
        var melds: [[String]]
        var fixed: [Fix]?
    }

    static func melds(from reply: Reply) -> [ScannedMeld] {
        var melds = reply.melds.map { ScannedMeld(cards: $0.map(ScannedCard.init)) }
        for fix in reply.fixed ?? [] where melds.indices.contains(fix.meld) && melds[fix.meld].cards.indices.contains(fix.card) {
            melds[fix.meld].cards[fix.card].was = fix.was
        }
        return melds
    }

    /// At most 1600 px on the long side, under the server limit
    static func jpeg(_ image: UIImage) -> Data? {
        let scale = min(1, 1600 / max(image.size.width * image.scale, image.size.height * image.scale))
        let size = CGSize(width: (image.size.width * image.scale * scale).rounded(), height: (image.size.height * image.scale * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        for quality in [0.85, 0.7, 0.5] {
            if let data = small.jpegData(compressionQuality: quality), data.count < 2_900_000 { return data }
        }
        return nil
    }

    /// Cards seen more often than two decks allow: a sign of a misread
    static func impossible(_ melds: [ScannedMeld]) -> Set<String> {
        var seen: [String: Int] = [:]
        for card in melds.flatMap(\.cards) where !card.isUnknown { seen[card.code, default: 0] += 1 }
        return Set(seen.filter { $0.value > ($0.key == "JK" ? 4 : 2) }.keys)
    }
}
