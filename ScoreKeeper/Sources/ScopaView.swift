import SwiftUI

struct ScopaView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        if let game = store.scopaGame {
            CardTableScreen(
                game: .scopa,
                title: "Scopa",
                subtitle: "Si arriva a \(game.targetScore)",
                players: game.players.map { CardTablePlayer(id: $0.id, name: $0.name, score: $0.currentScore) },
                target: game.targetScore,
                rounds: game.rounds.map(draft),
                extras: [CardTableExtra(key: "napola", label: "Napola", value: 1)],
                reset: { store.resetScopaGame() },
                swap: { store.perform("Giocatori invertiti") { store.swapScopaPlayers() } },
                save: save,
                delete: delete
            )
        }
    }

    private func draft(_ round: ScopaRound) -> CardTableRound {
        CardTableRound(id: round.id, number: round.roundNumber, primiera: round.primieraWinnerId, settebello: round.settebelloWinnerId,
                       carte: round.carteWinnerId, denari: round.denariWinnerId, scope: round.scopeScores,
                       extras: ["napola": round.napolaScores], details: round.primieraDetails)
    }

    private func save(_ d: CardTableRound) {
        guard let game = store.scopaGame else { return }
        if var round = game.rounds.first(where: { $0.id == d.id }) {
            round.primieraWinnerId = d.primiera
            round.settebelloWinnerId = d.settebello
            round.carteWinnerId = d.carte
            round.denariWinnerId = d.denari
            round.scopeScores = d.scope
            round.napolaScores = d.extras["napola"] ?? [:]
            round.primieraDetails = d.details
            store.perform("Smazzata modificata") { store.updateScopaRound(updatedRound: round) }
        } else {
            store.perform("Smazzata salvata") {
                store.saveScopaRound(primieraWinnerId: d.primiera, settebelloWinnerId: d.settebello, carteWinnerId: d.carte,
                                     denariWinnerId: d.denari, scopeScores: d.scope, napolaScores: d.extras["napola"] ?? [:],
                                     primieraDetails: d.details)
            }
        }
    }

    private func delete(_ id: UUID) {
        guard let index = store.scopaGame?.rounds.firstIndex(where: { $0.id == id }) else { return }
        store.perform("Smazzata eliminata") { store.deleteScopaRound(at: IndexSet(integer: index)) }
    }
}

// MARK: - Table shared by Scopa and Ciccopaolo

struct CardTablePlayer: Identifiable {
    let id: UUID
    let name: String
    let score: Int
    var note: String? = nil
}

/// A kind of point besides the four categories and the scope, worth `value` each
struct CardTableExtra: Identifiable {
    let key: String
    let label: String
    var value = 1
    var id: String { key }
}

/// A round of either game, as the screen shows and edits it
struct CardTableRound: Identifiable {
    var id = UUID()
    var number: Int
    var primiera: UUID?
    var settebello: UUID?
    var carte: UUID?
    var denari: UUID?
    var scope: [UUID: Int] = [:]
    var extras: [String: [UUID: Int]] = [:]
    var details: [UUID: [String: Int]]?

    private var categories: [(String, UUID?)] {
        [("carte", carte), ("denari", denari), ("primiera", primiera), ("settebello", settebello)]
    }

    func points(_ pid: UUID, _ kinds: [CardTableExtra]) -> Int {
        categories.filter { $0.1 == pid }.count + (scope[pid] ?? 0)
            + kinds.reduce(0) { $0 + (extras[$1.key]?[pid] ?? 0) * $1.value }
    }

    /// "carte, denari, scope 2"
    func words(_ pid: UUID, _ kinds: [CardTableExtra]) -> String {
        var out = categories.filter { $0.1 == pid }.map(\.0)
        if let n = scope[pid], n != 0 { out.append("scope \(n)") }
        for kind in kinds {
            guard let n = extras[kind.key]?[pid], n != 0 else { continue }
            if kind.key == "altri" { out.append("altri \(n)") }
            else if kind.key == "napola" { out.append("napola \(n)") }
            else { out.append(n > 1 ? "\(kind.label.lowercased()) ×\(n)" : kind.label.lowercased()) }
        }
        return out.joined(separator: ", ")
    }

    var hasExtras: Bool { extras.values.contains { $0.values.contains { $0 != 0 } } }
}

struct CardTableScreen: View {
    let game: GameID
    let title: String
    let subtitle: String
    let players: [CardTablePlayer]
    let target: Int
    let rounds: [CardTableRound]
    let extras: [CardTableExtra]
    let reset: () -> Void
    let swap: () -> Void
    let save: (CardTableRound) -> Void
    let delete: (UUID) -> Void

    private enum Sheet: Identifiable {
        case detail(CardTableRound), entry(CardTableRound, isNew: Bool)
        var id: String {
            switch self {
            case .detail(let round): return "detail \(round.id)"
            case .entry(let round, _): return "entry \(round.id)"
            }
        }
    }

    @State private var sheet: Sheet?
    /// Runs when the sheet is gone: a winning round closes this screen and opens the final ranking
    @State private var pending: (() -> Void)?

    private var best: Int { players.map(\.score).max() ?? 0 }
    private var leader: UUID? {
        let top = players.filter { $0.score == best }
        return best > 0 && top.count == 1 ? top.first?.id : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s4) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).svText(.greetingSm)
                    Text(subtitle).svText(.lead).foregroundStyle(SV.Palette.inkMuted)
                }
                HStack(alignment: .top, spacing: players.count > 2 ? SV.Space.s2 : SV.Space.s3) { ForEach(players) { card($0) } }
                    .fixedSize(horizontal: false, vertical: true)
                if leader == nil && best >= target {
                    Text("Parità oltre il traguardo, si continua.").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                }
                history
            }
            .foregroundStyle(SV.Palette.ink)
            .padding(SV.Space.s5)
        }
        .background(SV.Palette.canvas)
        .safeAreaInset(edge: .bottom) {
            SKActionBar {
                Button("Segna smazzata \(rounds.count + 1)") {
                    triggerHaptic(.impact(.medium))
                    sheet = .entry(CardTableRound(number: rounds.count + 1), isNew: true)
                }
                .buttonStyle(.svPrimaryBlock)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SKGameMenu(game: game, reset: reset) { Button("Inverti i giocatori", action: swap) }
            }
        }
        .sheet(item: $sheet, onDismiss: { pending?(); pending = nil }) { item in
            switch item {
            case .detail(let round):
                CardTableDetail(round: round, players: players, extras: extras,
                                edit: { sheet = .entry(round, isNew: false) },
                                delete: { pending = { delete(round.id) }; sheet = nil })
            case .entry(let round, let isNew):
                CardTableEntry(round: round, isNew: isNew, players: players, extras: extras) { saved in
                    pending = { save(saved) }
                    sheet = nil
                }
            }
        }
    }

    private func card(_ player: CardTablePlayer) -> some View {
        let left = target - player.score
        let missing = left > 0 ? "\(left == 1 ? "Manca" : "Mancano") \(left)" : "Traguardo raggiunto"
        return SKScoreCard(name: player.name, score: "\(player.score)",
                           detail: [player.note, missing].compactMap { $0 }.joined(separator: "\n"),
                           progress: min(1, Double(player.score) / Double(max(1, target))),
                           isLeading: leader == player.id, isCompact: players.count > 2)
    }

    private var history: some View {
        VStack(spacing: 0) {
            if rounds.isEmpty {
                Text("Le smazzate giocate compaiono qui.").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                    .frame(maxWidth: .infinity, minHeight: SV.Size.touchMin)
            }
            ForEach(Array(rounds.reversed().enumerated()), id: \.element.id) { index, round in
                if index > 0 { Divider().overlay(SV.Palette.line) }
                Button { triggerHaptic(.impact(.light)); sheet = .detail(round) } label: { row(round) }
                    .buttonStyle(.plain)
            }
        }
        .svCard(padding: SV.Space.s4)
    }

    private func row(_ round: CardTableRound) -> some View {
        HStack(spacing: SV.Space.s2) {
            VStack(alignment: .leading, spacing: SV.Space.s1) {
                Text("Smazzata \(round.number)").svText(.title)
                ForEach(players) { player in
                    let points = round.points(player.id, extras)
                    let words = round.words(player.id, extras)
                    HStack(alignment: .firstTextBaseline, spacing: SV.Space.s2) {
                        Text(points.signedScore).svText(.label).monospacedDigit().foregroundStyle(points.scoreColor)
                            .frame(minWidth: 28, alignment: .leading)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(player.name).svText(.body).lineLimit(1)
                            if !words.isEmpty { Text(words).svText(.body).foregroundStyle(SV.Palette.inkMuted) }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(SV.Palette.inkFaint)
        }
        .padding(.vertical, SV.Space.s2)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct CardTableDetail: View {
    @Environment(\.dismiss) private var dismiss
    let round: CardTableRound
    let players: [CardTablePlayer]
    let extras: [CardTableExtra]
    let edit: () -> Void
    let delete: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(players.enumerated()), id: \.element.id) { index, player in
                        if index > 0 { Divider().overlay(SV.Palette.line) }
                        let points = round.points(player.id, extras)
                        let words = round.words(player.id, extras)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(player.name).svText(.title)
                                Text(words.isEmpty ? "nessun punto" : words).svText(.body).foregroundStyle(SV.Palette.inkMuted)
                            }
                            Spacer()
                            Text(points.signedScore).svText(.metricSm).monospacedDigit().foregroundStyle(points.scoreColor)
                        }
                        .padding(.vertical, SV.Space.s3)
                        .accessibilityElement(children: .combine)
                    }
                }
                .svCard(padding: SV.Space.s4)
                .foregroundStyle(SV.Palette.ink)
                .padding(SV.Space.s5)
            }
            .background(SV.Palette.canvas)
            .safeAreaInset(edge: .bottom) {
                SKActionBar {
                    Button("Modifica") { triggerHaptic(.impact(.light)); edit() }.buttonStyle(.svPrimaryBlock)
                    Button(role: .destructive) { triggerHaptic(.impact(.medium)); delete() } label: {
                        Text("Elimina").foregroundStyle(Color.scoreNegative).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.svSecondary)
                }
            }
            .navigationTitle("Smazzata \(round.number)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Chiudi") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct CardTableEntry: View {
    @Environment(\.dismiss) private var dismiss
    let isNew: Bool
    let players: [CardTablePlayer]
    let extras: [CardTableExtra]
    let save: (CardTableRound) -> Void

    @State private var round: CardTableRound
    @State private var showingExtras: Bool
    @State private var showingCalculator = false

    init(round: CardTableRound, isNew: Bool, players: [CardTablePlayer], extras: [CardTableExtra], save: @escaping (CardTableRound) -> Void) {
        self.isNew = isNew
        self.players = players
        self.extras = extras
        self.save = save
        _round = State(initialValue: round)
        _showingExtras = State(initialValue: round.hasExtras)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: SV.Space.s2) {
                    line("Carte", $round.carte)
                    line("Denari", $round.denari)
                    line("Primiera", $round.primiera, calculate: true)
                    line("Settebello", $round.settebello)
                    ForEach(players) { player in
                        stepper("Scope \(player.name)", "scope di \(player.name)", value: Binding(
                            get: { round.scope[player.id] ?? 0 }, set: { round.scope[player.id] = $0 }))
                    }
                    Button {
                        triggerHaptic(.impact(.light))
                        showingExtras.toggle()
                    } label: {
                        HStack {
                            Text("Altri punti")
                            Image(systemName: showingExtras ? "chevron.up" : "chevron.down")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.svSecondary)
                    .accessibilityValue(showingExtras ? "Aperto" : "Chiuso")
                    if showingExtras { extraFields }
                }
                .foregroundStyle(SV.Palette.ink)
                .padding(.horizontal, SV.Space.s5)
                .padding(.vertical, SV.Space.s3)
            }
            .background(SV.Palette.canvas)
            .safeAreaInset(edge: .bottom) {
                SKActionBar {
                    HStack(spacing: SV.Space.s3) {
                        ForEach(players) { player in
                            let points = round.points(player.id, extras)
                            // Three names do not fit beside their points
                            let layout = players.count == 2 ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: SV.Space.s2)) : AnyLayout(VStackLayout(spacing: 0))
                            layout {
                                Text(player.name).svText(.body).lineLimit(1).foregroundStyle(SV.Palette.inkMuted)
                                Text(points.signedScore).svText(.metricSm).monospacedDigit().foregroundStyle(points.scoreColor)
                            }
                            .frame(maxWidth: .infinity)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    Button(isNew ? "Salva smazzata" : "Salva modifiche") {
                        triggerHaptic(.notification(.success))
                        save(round)
                    }
                    .buttonStyle(.svPrimaryBlock)
                }
            }
            .navigationTitle(isNew ? "Smazzata \(round.number)" : "Modifica smazzata \(round.number)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Chiudi") { dismiss() } } }
            .navigationDestination(isPresented: $showingCalculator) {
                PrimieraCalculatorView(players: players.map { ($0.id, $0.name) }, details: round.details, settebelloId: round.settebello) { winner, details in
                    round.primiera = winner
                    round.details = details
                }
            }
        }
    }

    /// Player | Nessuno | player with two, "Nessuno" last with three
    private func line(_ label: String, _ selection: Binding<UUID?>, calculate: Bool = false) -> some View {
        var options: [(value: UUID?, label: String)] = players.map { ($0.id, $0.name) }
        options.insert((nil, "Nessuno"), at: players.count == 2 ? 1 : options.count)
        let two = players.count == 2
        let layout = two ? AnyLayout(HStackLayout(spacing: SV.Space.s2)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
        return layout {
            Group {
                if calculate {
                    Button { triggerHaptic(.impact(.light)); showingCalculator = true } label: {
                        let inner = two ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout())
                        inner {
                            Text(label).svText(.label)
                            if !two { Spacer() }
                            Text("Calcola").svText(.body).foregroundStyle(SV.Palette.skyInk)
                        }
                        .frame(minHeight: SV.Size.touchMin)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Calcola primiera")
                } else {
                    Text(label).svText(.label)
                }
            }
            .frame(width: two ? 76 : nil, alignment: .leading)
            SKSegmented(options: options, selection: selection)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(label)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stepper(_ label: String, _ name: String, value: Binding<Int>) -> some View {
        HStack {
            Text(label).svText(.lead).lineLimit(2)
            Spacer(minLength: SV.Space.s2)
            SKStepper(label: name, value: value)
        }
    }

    private func count(_ key: String, _ pid: UUID) -> Binding<Int> {
        Binding(get: { round.extras[key]?[pid] ?? 0 }, set: { round.extras[key, default: [:]][pid] = $0 })
    }

    @ViewBuilder private var extraFields: some View {
        if let only = extras.first, extras.count == 1 {
            ForEach(players) { player in
                stepper("\(only.label) \(player.name)", "\(only.label) di \(player.name)", value: count(only.key, player.id))
            }
        } else {
            ForEach(players) { player in
                VStack(alignment: .leading, spacing: SV.Space.s2) {
                    Text(player.name).svText(.title)
                    ForEach(extras) { extra in
                        stepper(extra.value > 1 ? "\(extra.label) +\(extra.value)" : extra.label,
                                "\(extra.label) di \(player.name)", value: count(extra.key, player.id))
                    }
                }
                .svCard(padding: SV.Space.s4)
            }
        }
    }
}
