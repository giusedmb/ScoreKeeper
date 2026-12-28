import SwiftUI

struct HistoryView: View {
    @Environment(GameStore.self) private var store
    @State private var expanded = Set<UUID>()
    @State private var deleting: Game?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: SV.Space.s4) {
                Text("Cronologia").svText(.greetingSm)
                if store.gamesHistory.isEmpty {
                    Text("Le partite finite compaiono qui.").svText(.lead).foregroundStyle(SV.Palette.inkMuted).svCard()
                }
                ForEach(store.gamesHistory) { card($0) }
            }
            .foregroundStyle(SV.Palette.ink)
            .padding(SV.Space.s5)
        }
        .background(SV.Palette.canvas)
        .toolbar(.hidden, for: .navigationBar)
        .alert("Eliminare la partita?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { game in
            Button("Annulla", role: .cancel) {}
            Button("Elimina", role: .destructive) { store.gamesHistory.removeAll { $0.id == game.id }; store.saveAll() }
        } message: { _ in Text("Non si può recuperare.") }
    }

    private func name(_ id: UUID) -> String { store.players.first { $0.id == id }?.name ?? "Sconosciuto" }

    /// Games saved by older versions have no ranking: rebuild it from the rounds
    private func standings(_ game: Game) -> [GameStanding] {
        if let saved = game.standings { return saved }
        let isBurraco = game.gameTypeName == "Burraco", lowWins = game.gameTypeName == "Scala 40"
        let ordered = game.participantIds.sorted { a, b in
            let ta = game.totalScore(for: a), tb = game.totalScore(for: b), wa = game.roundWins(for: a), wb = game.roundWins(for: b)
            if lowWins { return ta < tb }
            return isBurraco || wa == wb ? ta > tb : wa > wb
        }
        return ordered.map { GameStanding(name: name($0), score: game.totalScore(for: $0).plainScore, isWinner: false) }
    }

    private func card(_ game: Game) -> some View {
        let isOpen = expanded.contains(game.id)
        return VStack(alignment: .leading, spacing: SV.Space.s3) {
            Button { withAnimation(.easeOut(duration: 0.15)) { if isOpen { expanded.remove(game.id) } else { expanded.insert(game.id) } } } label: {
                VStack(alignment: .leading, spacing: SV.Space.s2) {
                    HStack {
                        if let id = GameID(historyName: game.gameTypeName) { SKGameIcon(game: id, size: 28) }
                        Text(game.gameTypeName ?? "Partita").svText(.title)
                        Spacer()
                        Text(game.date.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "it_IT")))).svText(.body).foregroundStyle(SV.Palette.inkMuted)
                    }
                    ForEach(Array(standings(game).enumerated()), id: \.offset) { _, row in
                        HStack(spacing: SV.Space.s2) {
                            Text(row.name).svText(.lead)
                            if row.isWinner { Text("Vince").svText(.label).foregroundStyle(SV.Palette.mintInk).padding(.horizontal, 10).padding(.vertical, 2).background(Capsule().fill(SV.Palette.mintSoft)) }
                            Spacer()
                            Text(row.score).svText(.title).monospacedDigit()
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Chiude i dettagli" : "Apre i dettagli")
            if isOpen {
                Divider().overlay(SV.Palette.line)
                ForEach(game.rounds) { round in
                    HStack(alignment: .top) {
                        Text("Mano \(round.roundNumber)").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 0) {
                            ForEach(game.participantIds, id: \.self) { id in Text("\(name(id)) \((round.scores[id] ?? 0).plainScore)").svText(.body).monospacedDigit() }
                            if let note = round.note, !note.isEmpty { Text(note).svText(.body).foregroundStyle(SV.Palette.inkMuted) }
                        }
                    }
                }
                Button("Elimina", role: .destructive) { deleting = game }.svText(.label).foregroundStyle(Color.scoreNegative).frame(minHeight: 44)
            }
        }
        .svCard(padding: SV.Space.s4)
    }
}
