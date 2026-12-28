import SwiftUI

enum PrimieraSuit: String, CaseIterable, Identifiable {
    case denari = "Denari"
    case coppe = "Coppe"
    case spade = "Spade"
    case bastoni = "Bastoni"

    var id: String { rawValue }
}

/// The raw value is what gets saved in `primieraDetails`. Cases are listed by primiera value.
enum PrimieraCardRank: Int, CaseIterable, Identifiable {
    case seven = 7, six = 6, asso = 1, five = 5, four = 4, three = 3, two = 2, fante = 8, cavallo = 9, re = 10

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .asso: return "Asso"
        case .fante: return "Fante"
        case .cavallo: return "Cav."
        case .re: return "Re"
        default: return "\(rawValue)"
        }
    }

    var points: Int {
        switch self {
        case .seven: return 21
        case .six: return 18
        case .asso: return 16
        case .five: return 15
        case .four: return 14
        case .three: return 13
        case .two: return 12
        case .fante, .cavallo, .re: return 10
        }
    }
}

/// Highest card of each suit for each player. A card belongs to one player only.
struct PrimieraCalculatorView: View {
    @Environment(\.dismiss) private var dismiss

    let players: [(id: UUID, name: String)]
    let onApply: (UUID?, [UUID: [String: Int]]?) -> Void

    @State private var current: UUID
    @State private var cards: [UUID: [PrimieraSuit: PrimieraCardRank]]

    /// Without saved details the settebello is already in its owner's hand
    init(players: [(id: UUID, name: String)], details: [UUID: [String: Int]]?, settebelloId: UUID?,
         onApply: @escaping (UUID?, [UUID: [String: Int]]?) -> Void) {
        self.players = players
        self.onApply = onApply
        var cards: [UUID: [PrimieraSuit: PrimieraCardRank]] = [:]
        if let details {
            for (pid, saved) in details {
                for (suitName, value) in saved {
                    if let suit = PrimieraSuit(rawValue: suitName), let rank = PrimieraCardRank(rawValue: value) {
                        cards[pid, default: [:]][suit] = rank
                    }
                }
            }
        } else if let settebelloId {
            cards[settebelloId] = [.denari: .seven]
        }
        _cards = State(initialValue: cards)
        _current = State(initialValue: players.first?.id ?? UUID())
    }

    private func score(_ id: UUID) -> Int { cards[id]?.values.reduce(0) { $0 + $1.points } ?? 0 }

    /// The only highest total wins; a tie or no cards gives nobody
    private var winner: (id: UUID, name: String)? {
        let best = players.map { score($0.id) }.max() ?? 0
        let top = players.filter { score($0.id) == best }
        return best > 0 && top.count == 1 ? top.first : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s3) {
                HStack(spacing: SV.Space.s2) {
                    ForEach(players, id: \.id) { player in tab(player) }
                }
                Text("La carta più alta di ogni seme.").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                ForEach(PrimieraSuit.allCases) { suit in
                    VStack(alignment: .leading, spacing: SV.Space.s1) {
                        Text(suit.rawValue).svText(.title)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: SV.Space.s1), count: 5), spacing: SV.Space.s1) {
                            ForEach(PrimieraCardRank.allCases) { rank in card(suit, rank) }
                        }
                    }
                }
            }
            .foregroundStyle(SV.Palette.ink)
            .padding(.horizontal, SV.Space.s5)
            .padding(.vertical, SV.Space.s3)
        }
        .background(SV.Palette.canvas)
        .safeAreaInset(edge: .bottom) {
            SKActionBar {
                Text(winner.map { "Primiera a \($0.name)" } ?? "Primiera a nessuno").svText(.title).foregroundStyle(SV.Palette.ink)
                Button("Usa") {
                    triggerHaptic(.impact(.medium))
                    var details: [UUID: [String: Int]] = [:]
                    for (pid, hand) in cards where !hand.isEmpty {
                        details[pid] = Dictionary(uniqueKeysWithValues: hand.map { ($0.key.rawValue, $0.value.rawValue) })
                    }
                    onApply(winner?.id, details.isEmpty ? nil : details)
                    dismiss()
                }
                .buttonStyle(.svPrimaryBlock)
            }
        }
        .navigationTitle("Calcola primiera")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func tab(_ player: (id: UUID, name: String)) -> some View {
        let isOn = current == player.id
        return Button {
            triggerHaptic(.impact(.light))
            current = player.id
        } label: {
            VStack(spacing: 0) {
                Text(player.name).svText(.label).lineLimit(1)
                Text("\(score(player.id))").svText(.metricSm).monospacedDigit()
            }
            .foregroundStyle(isOn ? SV.Palette.onInverse : SV.Palette.ink)
            .padding(.horizontal, SV.Space.s2)
            .padding(.vertical, SV.Space.s1)
            .frame(maxWidth: .infinity, minHeight: SV.Size.touchMin)
            .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(isOn ? SV.Palette.inverse : SV.Palette.surface))
            .overlay(RoundedRectangle(cornerRadius: SV.Radius.md).strokeBorder(isOn ? Color.clear : SV.Palette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func card(_ suit: PrimieraSuit, _ rank: PrimieraCardRank) -> some View {
        let owner = players.first { cards[$0.id]?[suit] == rank }
        let isOn = owner?.id == current
        let isTaken = owner != nil && !isOn
        return Button {
            triggerHaptic(.impact(.light))
            cards[current, default: [:]][suit] = isOn ? nil : rank
        } label: {
            VStack(spacing: 0) {
                Text(rank.label).svText(.label)
                Text("\(rank.points)").svText(.body).foregroundStyle(isOn ? SV.Palette.onInverse : SV.Palette.inkMuted)
            }
            .foregroundStyle(isOn ? SV.Palette.onInverse : SV.Palette.ink)
            .frame(maxWidth: .infinity, minHeight: SV.Size.touchMin)
            .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(isOn ? SV.Palette.inverse : SV.Palette.surface))
            .overlay(RoundedRectangle(cornerRadius: SV.Radius.md).strokeBorder(isOn ? Color.clear : SV.Palette.line, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isTaken)
        .opacity(isTaken ? 0.3 : 1)
        .accessibilityLabel("\(rank.label) di \(suit.rawValue), \(rank.points) punti")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
