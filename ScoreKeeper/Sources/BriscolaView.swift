import SwiftUI

/// Two players, 120 card points per hand, more than 60 wins it, 60-60 counts for nobody.
struct BriscolaView: View {
    @Environment(GameStore.self) private var store
    @State private var sheet: Route?
    @State private var pending: (() -> Void)?

    private enum Route: Identifiable {
        case entry(BriscolaGame, BriscolaRound?), detail(BriscolaGame, BriscolaRound)
        var id: String {
            switch self {
            case .entry(_, let round): return "entry-\(round?.id.uuidString ?? "new")"
            case .detail(_, let round): return round.id.uuidString
            }
        }
    }

    var body: some View {
        if let game = store.briscolaGame { screen(game) }
    }

    private func outcome(_ game: BriscolaGame, _ round: BriscolaRound) -> String {
        game.players.first { $0.id == round.winnerId }.map { "Vinta da \($0.name)" } ?? "Pareggio"
    }

    private func screen(_ game: BriscolaGame) -> some View {
        let best = game.players.map(\.gameWins).max() ?? 0
        let alone = game.players.filter { $0.gameWins == best }.count == 1
        let need = game.targetWins
        let subtitle = need == 1 ? "Partita singola" : "\(need == 2 ? "Al meglio di 3" : need == 3 ? "Al meglio di 5" : "Partita"), si vince a \(need) mani"
        return AltriScreen(title: "Briscola", subtitle: subtitle) {
            HStack(alignment: .top, spacing: SV.Space.s3) {
                ForEach(game.players) { player in
                    score(player, need: need, leading: alone && player.gameWins == best)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            if game.rounds.isEmpty {
                Text("Nessuna mano. Contate i punti delle carte e segnateli qui.").svText(.lead).svCard(padding: SV.Space.s4)
            } else {
                Text("Mani · \(game.players.map(\.name).joined(separator: " – "))").svText(.title).padding(.top, SV.Space.s2)
                AltriList(items: game.rounds.reversed()) { round in
                    Button { sheet = .detail(game, round) } label: {
                        AltriRoundRow(title: "Mano \(round.roundNumber) · \(game.players.map { "\(round.cardScores[$0.id] ?? 0)" }.joined(separator: " – "))",
                                      line: Text(outcome(game, round)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            SKActionBar {
                Button("Segna mano \(game.rounds.count + 1)") { sheet = .entry(game, nil) }.buttonStyle(.svPrimaryBlock)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SKGameMenu(game: .briscola, reset: { store.resetBriscolaGame() }) {
                    Button("Inverti i giocatori") {
                        store.perform("Giocatori invertiti") { store.briscolaGame?.players.reverse(); store.saveAll() }
                    }
                }
            }
        }
        .sheet(item: $sheet, onDismiss: { pending?(); pending = nil }) { route in
            switch route {
            case .entry(let game, let old):
                BriscolaEntrySheet(game: game, old: old) { scores in
                    pending = { save(scores, editing: old) }
                    sheet = nil
                }
            case .detail(let game, let round):
                detail(game, round)
            }
        }
    }

    private func score(_ player: BriscolaPlayer, need: Int, leading: Bool) -> some View {
        VStack(spacing: SV.Space.s2) {
            Text(player.name).svText(.title).lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: SV.Space.s1) {
                Text("\(player.gameWins)").svText(.metric).monospacedDigit()
                Text("di \(need)").svText(.lead).foregroundStyle(SV.Palette.inkSecondary)
            }
            HStack(spacing: SV.Space.s2) {
                ForEach(0..<need, id: \.self) { index in
                    Circle().strokeBorder(SV.Palette.inkFaint, lineWidth: index < player.gameWins ? 0 : 1.5)
                        .background(Circle().fill(index < player.gameWins ? SV.Palette.ink : .clear))
                        .frame(width: 12, height: 12)
                }
            }
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .svCard(leading ? .mint : .neutral, padding: SV.Space.s4)
        .accessibilityElement(children: .combine)
    }

    private func detail(_ game: BriscolaGame, _ round: BriscolaRound) -> some View {
        AltriSheet(title: "Mano \(round.roundNumber)") {
            Text(outcome(game, round)).svText(.lead).frame(maxWidth: .infinity, alignment: .leading)
            AltriList(items: game.players) { player in
                HStack {
                    Text(player.name).svText(.lead)
                    Spacer()
                    Text("\(round.cardScores[player.id] ?? 0)").svText(.metricSm).monospacedDigit()
                }
                .frame(minHeight: 52)
            }
        } footer: {
            HStack(spacing: SV.Space.s3) {
                AltriWideButton(title: "Elimina", danger: true) {
                    pending = {
                        store.perform("Mano eliminata") {
                            if let index = store.briscolaGame?.rounds.firstIndex(where: { $0.id == round.id }) {
                                store.deleteBriscolaRound(at: IndexSet(integer: index))
                            }
                        }
                    }
                    sheet = nil
                }
                AltriWideButton(title: "Modifica") { sheet = .entry(game, round) }
            }
        }
    }

    private func save(_ scores: [UUID: Int], editing old: BriscolaRound?) {
        triggerRoundWinHaptics()
        guard let old else {
            store.perform("Mano salvata") { store.saveBriscolaRound(cardScores: scores) }
            return
        }
        store.perform("Mano modificata") {
            guard let index = store.briscolaGame?.rounds.firstIndex(where: { $0.id == old.id }) else { return }
            store.briscolaGame?.rounds[index].cardScores = scores
            // Deleting nothing makes the store count the hands won again and save
            store.deleteBriscolaRound(at: IndexSet())
            if store.briscolaGame?.winner != nil { store.archive(.briscola) }
        }
    }
}

private struct BriscolaEntrySheet: View {
    let game: BriscolaGame
    let old: BriscolaRound?
    let onSave: ([UUID: Int]) -> Void
    /// Points of the first player
    @State private var first: Int

    init(game: BriscolaGame, old: BriscolaRound?, onSave: @escaping ([UUID: Int]) -> Void) {
        self.game = game
        self.old = old
        self.onSave = onSave
        _first = State(initialValue: old?.cardScores[game.players[0].id] ?? 60)
    }

    private var one: BriscolaPlayer { game.players[0] }
    private var two: BriscolaPlayer { game.players[1] }

    var body: some View {
        let winner = first > 60 ? one : first < 60 ? two : nil
        AltriSheet(title: "Mano \(old?.roundNumber ?? game.rounds.count + 1)") {
            HStack(alignment: .top, spacing: SV.Space.s3) {
                side(one, Binding(get: { first }, set: { first = $0 }))
                side(two, Binding(get: { 120 - first }, set: { first = 120 - $0 }))
            }
            Text(winner.map { "Mano a \($0.name)" } ?? "Pareggio, la mano non va a nessuno")
                .svText(.title)
                .multilineTextAlignment(.center)
                .foregroundStyle(winner == nil ? SV.Palette.ink : SV.Palette.mintInk)
                .padding(SV.Space.s2)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(winner == nil ? SV.Palette.surfaceSunken : SV.Palette.mintSoft))
            Slider(value: Binding(get: { Double(first) }, set: { first = Int($0.rounded()) }), in: 0...120, step: 1)
                .frame(minHeight: SV.Size.touchMin)
                .accessibilityLabel("Punti di \(one.name)")
            AltriWideButton(title: "Pareggio 60–60") { preset(60) }
            HStack(spacing: SV.Space.s3) {
                AltriWideButton(title: "Tutto a \(one.name)") { preset(120) }
                AltriWideButton(title: "Tutto a \(two.name)") { preset(0) }
            }
            .lineLimit(1)
        } footer: {
            Button("Salva mano") { onSave([one.id: first, two.id: 120 - first]) }
                .buttonStyle(.svPrimaryBlock)
        }
    }

    private func preset(_ value: Int) {
        triggerHaptic(.impact(.light))
        first = value
    }

    private func side(_ player: BriscolaPlayer, _ value: Binding<Int>) -> some View {
        VStack(spacing: SV.Space.s2) {
            Text(player.name).svText(.title).lineLimit(1)
            SKNumberField(label: "Punti di \(player.name)", value: value, maximum: 120)
            HStack(spacing: SV.Space.s2) {
                nudge("minus", "Togli un punto a \(player.name)") { value.wrappedValue = max(0, value.wrappedValue - 1) }
                nudge("plus", "Aggiungi un punto a \(player.name)") { value.wrappedValue = min(120, value.wrappedValue + 1) }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func nudge(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button { triggerHaptic(.impact(.light)); action() } label: {
            Image(systemName: icon).font(.system(size: 18, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: SV.Size.touchMin)
                .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(SV.Palette.surfaceSunken))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
