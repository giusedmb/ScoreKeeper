import SwiftUI

struct GamesListView: View {
    @Environment(GameStore.self) private var store
    let open: (GameID) -> Void
    let rematch: (GameID) -> Void

    var body: some View {
        let running = GameID.allCases.filter(store.isActive)
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s4) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: SV.Space.s3) {
                        Image("Logo").resizable().frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 11)).accessibilityHidden(true)
                        Text("Segnapunti").svText(.greetingSm)
                    }
                    Text(running.isEmpty ? "A cosa si gioca?" : running.count == 1 ? "Una partita in corso" : "\(running.count) partite in corso")
                        .svText(.lead).foregroundStyle(SV.Palette.inkMuted)
                }
                ForEach(Array(running.enumerated()), id: \.element) { index, id in
                    runningCard(id, isFirst: index == 0)
                }
                Text("Nuova partita").svText(.title)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: SV.Space.s3), GridItem(.flexible())], spacing: SV.Space.s3) {
                    ForEach(GameID.allCases.filter { !running.contains($0) }) { id in
                        Button { triggerHaptic(.impact(.light)); open(id) } label: {
                            VStack(alignment: .leading, spacing: SV.Space.s3) {
                                SKGameIcon(game: id)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(id.title).svText(.title)
                                    Text(id.playersText).svText(.body).foregroundStyle(SV.Palette.inkSecondary)
                                }
                            }
                            .skGameCard(id)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if let last = store.gamesHistory.first {
                    Text("Ultima partita").svText(.title)
                    VStack(alignment: .leading, spacing: SV.Space.s3) {
                        HStack {
                            if let id = GameID(historyName: last.gameTypeName) { SKGameIcon(game: id, size: 28) }
                            Text(last.gameTypeName ?? "Partita").svText(.lead)
                            Spacer()
                            if let winner = last.standings?.first(where: \.isWinner) {
                                Text("Vince \(winner.name)").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                            }
                        }
                        if let id = GameID(historyName: last.gameTypeName), store.canRematch(id) {
                            Button("Rivincita") { rematch(id) }.buttonStyle(.svSecondary)
                        }
                    }
                    .svCard(padding: SV.Space.s4)
                }
            }
            .foregroundStyle(SV.Palette.ink)
            .padding(SV.Space.s5)
        }
        .background(SV.Palette.canvas)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func runningCard(_ id: GameID, isFirst: Bool) -> some View {
        Button { triggerHaptic(.impact(.medium)); open(id) } label: {
            VStack(alignment: .leading, spacing: SV.Space.s3) {
                HStack(spacing: SV.Space.s3) { SKGameIcon(game: id); Text(id.title).svText(.title) }
                ForEach(Array(scores(id).prefix(4).enumerated()), id: \.offset) { _, row in
                    HStack {
                        Text(row.name).svText(.lead).lineLimit(1)
                        Spacer()
                        Text(row.score).svText(.metricSm).monospacedDigit()
                    }
                }
                Text("Riprendi").svText(.title)
                    .foregroundStyle(isFirst ? SV.Palette.onInverse : SV.Palette.ink)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Capsule().fill(isFirst ? SV.Palette.inverse : SV.Palette.surfaceSunken))
            }
            .skGameCard(id)
        }
        .buttonStyle(.plain)
    }

    private func scores(_ id: GameID) -> [(name: String, score: String)] {
        switch id {
        case .burraco: return store.burracoGame.map { g in g.sides.map { ($0.name, g.total(for: $0).plainScore) } } ?? []
        case .scopa: return store.scopaGame?.players.map { ($0.name, "\($0.currentScore)") } ?? []
        case .briscola: return store.briscolaGame?.players.map { ($0.name, "\($0.gameWins)") } ?? []
        case .bisca: return store.biscaGame?.players.map { ($0.name, "\($0.lives)") } ?? []
        case .ciccopaolo: return store.ciccopaoloGame?.players.map { ($0.name, "\($0.currentPartitionScore)") } ?? []
        case .scala: return store.scalaQuarantaGame?.players.map { ($0.name, "\($0.currentScore)") } ?? []
        case .standard: return store.currentGame.map { g in g.participantIds.map { id in (store.players.first { $0.id == id }?.name ?? "Sconosciuto", g.totalScore(for: id).plainScore) } } ?? []
        }
    }
}
