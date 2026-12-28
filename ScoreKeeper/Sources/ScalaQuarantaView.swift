import SwiftUI

/// Lowest score wins, whoever reaches the target is out and may come back.
struct ScalaQuarantaView: View {
    @Environment(GameStore.self) private var store
    @State private var sheet: Route?
    @State private var pending: (() -> Void)?

    /// "Mancano N" is highlighted below this
    private let closeMargin = 20

    private enum Route: Identifiable {
        case entry(ScalaQuarantaGame, ScalaQuarantaRound?), detail(ScalaQuarantaGame, ScalaQuarantaRound)
        var id: String {
            switch self {
            case .entry(_, let round): return "entry-\(round?.id.uuidString ?? "new")"
            case .detail(_, let round): return round.id.uuidString
            }
        }
    }

    var body: some View {
        if let game = store.scalaQuarantaGame { screen(game) }
    }

    private func screen(_ game: ScalaQuarantaGame) -> some View {
        // Players still in come first, then by score
        let order = game.players.sorted {
            $0.isEliminated != $1.isEliminated ? !$0.isEliminated : $0.currentScore < $1.currentScore
        }
        let active = order.filter { !$0.isEliminated }
        let leader = !game.rounds.isEmpty && active.count > 1 && active[0].currentScore != active[1].currentScore ? active[0].id : nil
        return AltriScreen(title: "Scala 40", subtitle: "Si esce a \(game.targetScore) punti") {
            ForEach(order) { player in
                card(player, game: game, leading: player.id == leader)
            }
            Text("Mani giocate").svText(.title).padding(.top, SV.Space.s2)
            if game.rounds.isEmpty {
                Text("Segna la prima mano.").svText(.lead).svCard(padding: SV.Space.s4)
            } else {
                AltriList(items: game.rounds.reversed()) { round in
                    Button { sheet = .detail(game, round) } label: {
                        AltriRoundRow(title: "Mano \(round.roundNumber)", line: Text(game.players.map {
                            "\($0.name) \(round.closingPlayerId == $0.id ? "chiude" : "\(round.scores[$0.id] ?? 0)")"
                        }.joined(separator: "  ·  ")))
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
            ToolbarItem(placement: .topBarTrailing) { SKGameMenu(game: .scala, reset: { store.resetScalaQuarantaGame() }) }
        }
        .sheet(item: $sheet, onDismiss: { pending?(); pending = nil }) { route in
            switch route {
            case .entry(let game, let old):
                ScalaEntrySheet(game: game, old: old) { round in
                    pending = {
                        triggerRoundWinHaptics()
                        store.perform(old == nil ? "Mano salvata" : "Mano corretta") {
                            if old == nil { store.saveScalaQuarantaRound(scores: round.scores, closingPlayerId: round.closingPlayerId) }
                            else { store.updateScalaQuarantaRound(updatedRound: round) }
                        }
                    }
                    sheet = nil
                }
            case .detail(let game, let round):
                ScalaDetailSheet(game: game, round: round, edit: { sheet = .entry(game, round) }) {
                    pending = {
                        store.perform("Mano eliminata") {
                            if let index = store.scalaQuarantaGame?.rounds.firstIndex(where: { $0.id == round.id }) {
                                store.deleteScalaQuarantaRound(at: IndexSet(integer: index))
                            }
                        }
                    }
                    sheet = nil
                }
            }
        }
    }

    private func card(_ player: ScalaQuarantaPlayer, game: ScalaQuarantaGame, leading: Bool) -> some View {
        let left = game.targetScore - player.currentScore
        let again = player.reentriesCount == 0 ? nil : player.reentriesCount == 1 ? "1 rientro" : "\(player.reentriesCount) rientri"
        return HStack(spacing: SV.Space.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(player.name).svText(.title).lineLimit(2)
                    .foregroundStyle(player.isEliminated ? SV.Palette.inkMuted : SV.Palette.ink)
                HStack(spacing: SV.Space.s2) {
                    if player.isEliminated {
                        Text("Fuori").svText(.body)
                    } else if left <= closeMargin - 1 {
                        AltriPill(text: "\(left == 1 ? "Manca" : "Mancano") \(left)", tone: .peach)
                    } else {
                        Text("Mancano \(left)").svText(.body)
                    }
                    if let again { Text(again).svText(.body) }
                }
                .foregroundStyle(SV.Palette.inkSecondary)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            if player.isEliminated, let score = game.reentryScore {
                Button("Rientra con \(score)") {
                    triggerHaptic(.notification(.success))
                    store.perform("\(player.name) rientra in partita") { store.reenterPlayer(playerId: player.id) }
                }
                .buttonStyle(.svSecondary)
                .layoutPriority(1)
            }
            Text("\(player.currentScore)").svText(.metricSm).monospacedDigit()
                .foregroundStyle(player.isEliminated ? SV.Palette.inkMuted : SV.Palette.ink)
        }
        .frame(minHeight: SV.Size.touchMin)
        .svCard(leading ? .mint : .neutral, padding: SV.Space.s3)
    }
}

private extension ScalaQuarantaGame {
    /// False when someone who is out would score in a later round
    var roundsMakeSense: Bool {
        for (index, round) in rounds.enumerated() {
            var before = self
            before.keep(rounds: index)
            for player in before.players where player.isEliminated {
                if (round.scores[player.id] ?? 0) != 0 || round.closingPlayerId == player.id { return false }
            }
        }
        return true
    }

    /// The game as it was before round `count + 1`
    mutating func keep(rounds count: Int) {
        rounds = Array(rounds.prefix(count))
        reentries = reentries?.filter { $0.afterRound <= count }
        replay()
    }
}

private struct ScalaDetailSheet: View {
    let game: ScalaQuarantaGame
    let round: ScalaQuarantaRound
    let edit: () -> Void
    let delete: () -> Void
    @State private var blocked = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AltriSheet(title: "Mano \(round.roundNumber)") {
            AltriList(items: game.players) { player in
                HStack {
                    Text(player.name).svText(.lead)
                    Spacer()
                    if round.closingPlayerId == player.id { AltriPill(text: "Ha chiuso", tone: .mint) }
                    Text("\(round.scores[player.id] ?? 0)").svText(.title).monospacedDigit()
                }
                .frame(minHeight: 52)
            }
            if !game.canChangeRounds {
                Text("Partita con rientri salvati dalla versione precedente: le mani non si possono cambiare.")
                    .svText(.body).foregroundStyle(SV.Palette.inkSecondary)
            }
            if blocked { Text("Elimina prima le mani successive.").svText(.lead).foregroundStyle(Color.scoreNegative) }
        } footer: {
            if game.canChangeRounds {
                HStack(spacing: SV.Space.s3) {
                    AltriWideButton(title: "Elimina", danger: true, action: tryDelete)
                    AltriWideButton(title: "Modifica", action: edit)
                }
            } else {
                AltriWideButton(title: "Chiudi") { dismiss() }
            }
        }
    }

    /// Tries the deletion on a copy, the way the store does it
    private func tryDelete() {
        var copy = game
        guard let index = copy.rounds.firstIndex(where: { $0.id == round.id }) else { return }
        copy.rounds.remove(at: index)
        copy.reentries = copy.reentries?.map { ScalaReentry(playerId: $0.playerId, afterRound: $0.afterRound > index ? $0.afterRound - 1 : $0.afterRound) }
        if copy.roundsMakeSense { delete() } else { blocked = true }
    }
}

private struct ScalaCards {
    var jolly = 0, aces = 0, figures = 0, rest = 0
    var points: Int { jolly * 25 + aces * 11 + figures * 10 + rest }
}

private struct ScalaEntrySheet: View {
    let game: ScalaQuarantaGame
    let old: ScalaQuarantaRound?
    let onSave: (ScalaQuarantaRound) -> Void
    /// Who was in the game when this round was played
    private let playing: [ScalaQuarantaPlayer]

    @State private var values: [UUID: Int]
    @State private var closer: UUID?
    @State private var notOpened: Set<UUID>
    @State private var cards: [UUID: ScalaCards] = [:]
    @State private var calculating: UUID?
    @State private var invalid = false

    init(game: ScalaQuarantaGame, old: ScalaQuarantaRound?, onSave: @escaping (ScalaQuarantaRound) -> Void) {
        self.game = game
        self.old = old
        self.onSave = onSave
        var before = game
        if let old, let index = game.rounds.firstIndex(where: { $0.id == old.id }) { before.keep(rounds: index) }
        playing = before.players.filter { !$0.isEliminated }
        let scores = old?.scores ?? [:]
        _values = State(initialValue: scores)
        _closer = State(initialValue: old?.closingPlayerId)
        _notOpened = State(initialValue: Set(scores.filter { $0.value == 100 }.keys))
    }

    private var round: ScalaQuarantaRound {
        let scores = Dictionary(uniqueKeysWithValues: game.players.map { player in
            (player.id, playing.contains { $0.id == player.id } && closer != player.id ? values[player.id] ?? 0 : 0)
        })
        return ScalaQuarantaRound(id: old?.id ?? UUID(), roundNumber: old?.roundNumber ?? game.rounds.count + 1, scores: scores, closingPlayerId: closer)
    }

    /// The game as it would be after saving
    private var preview: ScalaQuarantaGame {
        var copy = game
        if let index = copy.rounds.firstIndex(where: { $0.id == old?.id }) {
            copy.rounds[index] = round
            copy.replay()
        } else {
            for i in copy.players.indices where !copy.players[i].isEliminated {
                copy.players[i].currentScore += round.scores[copy.players[i].id] ?? 0
                copy.players[i].isEliminated = copy.players[i].currentScore >= copy.targetScore
            }
        }
        return copy
    }

    private var filled: Bool { closer != nil || values.values.contains { $0 > 0 } }

    var body: some View {
        let after = preview
        AltriSheet(title: old.map { "Modifica mano \($0.roundNumber)" } ?? "Mano \(game.rounds.count + 1)") {
            VStack(spacing: SV.Space.s3) {
                ForEach(playing) { player in
                    entry(player, after: after.players.first { $0.id == player.id })
                }
            }
            .navigationDestination(item: $calculating) { id in calculator(id) }
            if invalid { Text("Con questi punti le mani successive non tornano.").svText(.lead).foregroundStyle(Color.scoreNegative) }
        } footer: {
            Button("Salva mano") {
                var check = game
                if let index = check.rounds.firstIndex(where: { $0.id == old?.id }) {
                    check.rounds[index] = round
                    guard check.roundsMakeSense else { invalid = true; return }
                }
                onSave(round)
            }
            .buttonStyle(.svPrimaryBlock)
            .disabled(!filled)
            .opacity(filled ? 1 : 0.4)
        }
    }

    private func entry(_ player: ScalaQuarantaPlayer, after: ScalaQuarantaPlayer?) -> some View {
        let id = player.id
        return VStack(spacing: SV.Space.s2) {
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(player.name).svText(.title).lineLimit(1)
                    HStack(spacing: SV.Space.s2) {
                        Text("Totale \(after?.currentScore ?? 0)").svText(.body).foregroundStyle(SV.Palette.inkSecondary)
                        if after?.isEliminated == true { AltriPill(text: "Esce", tone: .rose) }
                    }
                }
                Spacer()
                Button { calculating = id } label: {
                    Label("Conta le carte", systemImage: "rectangle.on.rectangle").svText(.label)
                        .frame(minHeight: SV.Size.touchMin).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Conta le carte di \(player.name)")
            }
            HStack(spacing: SV.Space.s2) {
                SKNumberField(label: "Punti di \(player.name)", value: Binding(get: { shown(id) }, set: { new in
                    // The field also reports values set by the buttons
                    guard new != shown(id) else { return }
                    values[id] = new
                    notOpened.remove(id)
                    if closer == id { closer = nil }
                }), maximum: 999)
                AltriToggle(title: "Ha chiuso", isOn: closer == id) {
                    if closer == id { closer = nil }
                    else { closer = id; values[id] = 0; notOpened.remove(id) }
                }
                AltriToggle(title: "Non aperto", isOn: notOpened.contains(id)) {
                    if notOpened.remove(id) != nil { values[id] = 0 }
                    else { notOpened.insert(id); values[id] = 100; if closer == id { closer = nil } }
                }
            }
        }
        .svCard(padding: SV.Space.s3)
    }

    private func shown(_ id: UUID) -> Int { closer == id ? 0 : values[id] ?? 0 }

    private func calculator(_ id: UUID) -> some View {
        let name = playing.first { $0.id == id }?.name ?? ""
        let binding = { (path: WritableKeyPath<ScalaCards, Int>) in
            Binding(get: { (cards[id] ?? ScalaCards())[keyPath: path] }, set: { cards[id, default: ScalaCards()][keyPath: path] = $0 })
        }
        let points = (cards[id] ?? ScalaCards()).points
        let line = { (label: String, worth: Int, path: WritableKeyPath<ScalaCards, Int>) in
            HStack {
                Text(label).svText(.lead)
                Text("\(worth)").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                Spacer()
                SKStepper(label: label, value: binding(path), range: 0...20)
            }
            .frame(minHeight: 56)
        }
        return ScrollView {
            VStack(spacing: 0) {
                line("Jolly", 25, \.jolly)
                line("Assi", 11, \.aces)
                line("Figure", 10, \.figures)
                HStack {
                    VStack(alignment: .leading) {
                        Text("Altre carte").svText(.lead)
                        Text("somma dei valori").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                    }
                    Spacer()
                    SKNumberField(label: "Altre carte", value: binding(\.rest), maximum: 999)
                }
                .frame(minHeight: 64)
            }
            .foregroundStyle(SV.Palette.ink)
            .svCard(padding: SV.Space.s4)
            .padding(SV.Space.s5)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(SV.Palette.canvas)
        .safeAreaInset(edge: .bottom) {
            SKActionBar {
                Button("Usa \(points) punti") {
                    values[id] = points
                    notOpened.remove(id)
                    if closer == id { closer = nil }
                    calculating = nil
                }
                .buttonStyle(.svPrimaryBlock)
                AltriWideButton(title: "Torna alla mano") { calculating = nil }
            }
        }
        .navigationTitle("Carte di \(name)")
        .navigationBarTitleDisplayMode(.inline)
        .altriDoneButton()
    }
}
