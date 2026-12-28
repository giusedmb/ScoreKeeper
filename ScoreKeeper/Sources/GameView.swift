import SwiftUI

/// Punti liberi: points per round, optional round winner and note.
struct GameView: View {
    @Environment(GameStore.self) private var store
    @State private var sheet: Route?
    @State private var pending: (() -> Void)?

    private enum Route: Identifiable {
        case entry(Game, Round?), detail(Game, Round)
        var id: String {
            switch self {
            case .entry: return "entry"
            case .detail(_, let round): return round.id.uuidString
            }
        }
    }

    var body: some View {
        if let game = store.currentGame { screen(game) }
    }

    private func name(_ id: UUID) -> String { store.players.first { $0.id == id }?.name ?? "Sconosciuto" }

    private func screen(_ game: Game) -> some View {
        // Same order as the final ranking: rounds won, then points
        let value = { (id: UUID) in game.roundWins(for: id) * 100_000 + game.totalScore(for: id) }
        let ranking = game.participantIds.sorted { value($0) > value($1) }
        let leader = !game.rounds.isEmpty && ranking.filter({ value($0) == value(ranking[0]) }).count == 1 ? ranking.first : nil
        return AltriScreen(title: "Punti liberi", subtitle: "Contano le mani vinte, poi chi ha più punti") {
            ForEach(ranking, id: \.self) { id in
                let wins = game.roundWins(for: id)
                let detail = wins == 1 ? "1 mano vinta" : "\(wins) mani vinte"
                if ranking.count <= 2 {
                    SKScoreCard(name: name(id), score: game.totalScore(for: id).plainScore, detail: detail, isLeading: id == leader)
                } else {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name(id)).svText(.title).lineLimit(2)
                            Text(id == leader ? "In testa · \(detail)" : detail).svText(.body).foregroundStyle(SV.Palette.inkSecondary)
                        }
                        Spacer(minLength: SV.Space.s2)
                        Text(game.totalScore(for: id).plainScore).svText(.metricSm).monospacedDigit()
                    }
                    .svCard(id == leader ? .mint : .neutral, padding: SV.Space.s3)
                    .accessibilityElement(children: .combine)
                }
            }
            Text("Mani giocate").svText(.title).padding(.top, SV.Space.s2)
            if game.rounds.isEmpty {
                Text("Segna la prima mano.").svText(.lead).svCard(padding: SV.Space.s4)
            } else {
                AltriList(items: game.rounds.reversed()) { round in
                    Button { sheet = .detail(game, round) } label: {
                        AltriRoundRow(title: "Mano \(round.roundNumber)", line: line(game, round), note: round.note)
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
            ToolbarItem(placement: .topBarTrailing) { SKGameMenu(game: .standard, reset: { store.resetScores() }) }
        }
        .sheet(item: $sheet, onDismiss: { pending?(); pending = nil }) { route in
            switch route {
            case .entry(let game, let old):
                StandardEntrySheet(game: game, old: old, names: Dictionary(uniqueKeysWithValues: game.participantIds.map { ($0, name($0)) })) { scores, winner, note in
                    pending = {
                        if let old {
                            store.perform("Mano corretta") { store.updateRound(Round(id: old.id, roundNumber: old.roundNumber, scores: scores, winnerId: winner, note: note)) }
                            return
                        }
                        store.perform("Mano salvata") {
                            store.activeRoundScores = scores
                            store.activeRoundWinnerId = winner
                            store.saveActiveRound(note: note)
                        }
                    }
                    sheet = nil
                }
            case .detail(let game, let round):
                detail(game, round)
            }
        }
    }

    private func line(_ game: Game, _ round: Round) -> Text {
        game.participantIds.enumerated().reduce(Text("")) { text, item in
            let points = round.scores[item.element] ?? 0
            let crown = round.winnerId == item.element ? " (vince)" : ""
            return text + Text("\(item.offset == 0 ? "" : "  ·  ")\(name(item.element)) ")
                + Text(points.signedScore).foregroundColor(points.scoreColor) + Text(crown)
        }
    }

    private func detail(_ game: Game, _ round: Round) -> some View {
        AltriSheet(title: "Mano \(round.roundNumber)") {
            AltriList(items: game.participantIds.map { AltriID(id: $0) }) { item in
                let points = round.scores[item.id] ?? 0
                HStack {
                    Text(name(item.id)).svText(.lead)
                    Spacer()
                    if round.winnerId == item.id { AltriPill(text: "Vince", tone: .mint) }
                    Text(points.signedScore).svText(.title).monospacedDigit().foregroundStyle(points.scoreColor)
                }
                .frame(minHeight: 52)
            }
            if let note = round.note { Text(note).svText(.lead).foregroundStyle(SV.Palette.inkSecondary).frame(maxWidth: .infinity, alignment: .leading) }
        } footer: {
            Button("Modifica") {
                pending = { sheet = .entry(game, round) }
                sheet = nil
            }
            .buttonStyle(.svPrimaryBlock)
            AltriWideButton(title: "Elimina", danger: true) {
                pending = {
                    store.perform("Mano eliminata") {
                        if let index = store.currentGame?.rounds.firstIndex(where: { $0.id == round.id }) {
                            store.deleteRound(at: IndexSet(integer: index))
                        }
                    }
                }
                sheet = nil
            }
        }
    }
}

private struct StandardEntrySheet: View {
    let game: Game
    let old: Round?
    let names: [UUID: String]
    let onSave: ([UUID: Int], UUID?, String?) -> Void
    @State private var points: [UUID: Int] = [:]
    @State private var negative: Set<UUID> = []
    @State private var open = false
    @State private var manual = false
    @State private var chosen: UUID?
    @State private var note = ""

    init(game: Game, old: Round?, names: [UUID: String], onSave: @escaping ([UUID: Int], UUID?, String?) -> Void) {
        self.game = game
        self.old = old
        self.names = names
        self.onSave = onSave
        guard let old else { return }
        _points = State(initialValue: old.scores.mapValues(abs))
        _negative = State(initialValue: Set(old.scores.filter { $0.value < 0 }.keys))
        _manual = State(initialValue: true)
        _chosen = State(initialValue: old.winnerId)
        _note = State(initialValue: old.note ?? "")
        _open = State(initialValue: old.note != nil)
    }

    private func score(_ id: UUID) -> Int { (negative.contains(id) ? -1 : 1) * (points[id] ?? 0) }

    /// The best score of the hand, only if above zero, unless chosen by hand
    private var winner: UUID? {
        if manual { return chosen }
        let best = game.participantIds.map(score).max() ?? 0
        return best > 0 ? game.participantIds.first { score($0) == best } : nil
    }

    var body: some View {
        AltriSheet(title: "Mano \(old?.roundNumber ?? game.rounds.count + 1)") {
            AltriList(items: game.participantIds.map { AltriID(id: $0) }) { item in
                row(item.id)
            }
            if open {
                VStack(alignment: .leading, spacing: SV.Space.s2) {
                    Text("Chi vince la mano").svText(.title)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: SV.Space.s2) {
                        ForEach(game.participantIds, id: \.self) { id in
                            AltriToggle(title: names[id] ?? "", isOn: winner == id) { manual = true; chosen = id }
                        }
                        AltriToggle(title: "Nessuno", isOn: winner == nil) { manual = true; chosen = nil }
                    }
                    TextField("Nota (facoltativa)", text: $note)
                        .svText(.lead)
                        .padding(.horizontal, SV.Space.s3)
                        .frame(minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(SV.Palette.surfaceSunken))
                }
                .svCard(padding: SV.Space.s4)
            } else {
                Button { open = true } label: {
                    VStack(spacing: 0) {
                        Text(winner.map { "Vince la mano: \(names[$0] ?? "")" } ?? "Nessun vincitore della mano").svText(.label)
                        Text("Cambia o annota").svText(.body).foregroundStyle(SV.Palette.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.svSecondary)
            }
        } footer: {
            Button("Salva mano") {
                triggerHaptic(.notification(.success))
                let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
                onSave(Dictionary(uniqueKeysWithValues: game.participantIds.map { ($0, score($0)) }), winner, trimmed.isEmpty ? nil : trimmed)
            }
            .buttonStyle(.svPrimaryBlock)
        }
    }

    private func row(_ id: UUID) -> some View {
        let isNegative = negative.contains(id)
        return HStack(spacing: SV.Space.s2) {
            VStack(alignment: .leading, spacing: 2) {
                Text(names[id] ?? "").svText(.title).lineLimit(2)
                Text("Totale \((game.totalScore(for: id) - (old?.scores[id] ?? 0) + score(id)).plainScore)").svText(.body).foregroundStyle(SV.Palette.inkSecondary)
            }
            Spacer(minLength: 0)
            Button {
                triggerHaptic(.impact(.light))
                if isNegative { negative.remove(id) } else { negative.insert(id) }
            } label: {
                Text("±").svText(.metricSm)
                    .frame(width: SV.Size.touchMin, height: SV.Size.touchMin)
                    .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(isNegative ? SV.Palette.inverse : SV.Palette.surfaceSunken))
                    .foregroundStyle(isNegative ? SV.Palette.onInverse : SV.Palette.ink)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cambia segno per \(names[id] ?? "")")
            .accessibilityValue(isNegative ? "negativo" : "positivo")
            Text(isNegative ? "−" : "").svText(.metricSm).foregroundStyle(Color.scoreNegative).frame(width: 16)
            SKNumberField(label: "Punti di \(names[id] ?? "")", value: Binding(get: { points[id] ?? 0 }, set: { points[id] = $0 }))
        }
        .padding(.vertical, SV.Space.s2)
    }
}

// MARK: - Pieces shared by Punti liberi, Briscola, Bisca and Scala 40

struct AltriID: Identifiable { let id: UUID }

/// Title, one-line subtitle and the content of a game screen
struct AltriScreen<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s2) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).svText(.greetingSm)
                    Text(subtitle).svText(.lead).foregroundStyle(SV.Palette.inkMuted)
                }
                .padding(.bottom, SV.Space.s2)
                content()
            }
            .foregroundStyle(SV.Palette.ink)
            .padding(.horizontal, SV.Space.s5)
            .padding(.top, SV.Space.s2)
            // Room so the last row can scroll above the undo message
            .padding(.bottom, 80)
        }
        .background(SV.Palette.canvas)
    }
}

/// Sheet with "Chiudi", scrolling content and the buttons in an action bar
struct AltriSheet<Content: View, Footer: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: SV.Space.s3) { content() }
                    .foregroundStyle(SV.Palette.ink)
                    .padding(SV.Space.s5)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(SV.Palette.canvas)
            .safeAreaInset(edge: .bottom) { SKActionBar { footer() } }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .altriDoneButton()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Chiudi") { dismiss() } }
            }
        }
        .tint(SV.Palette.ink)
        // A filled number is replaced by what is typed, not extended
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { note in
            guard let field = note.object as? UITextField, field.keyboardType == .numberPad else { return }
            Task { @MainActor in field.selectAll(nil) }
        }
    }
}

/// "Fine" closes the number pad. It sits in the navigation bar so it never covers the save button
private struct AltriDoneButton: ViewModifier {
    @State private var typing = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if typing {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Fine") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in typing = true }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in typing = false }
    }
}

extension View {
    func altriDoneButton() -> some View { modifier(AltriDoneButton()) }
}

/// Rows in one card, divided by hairlines
struct AltriList<Item: Identifiable, Row: View>: View {
    let items: [Item]
    @ViewBuilder var row: (Item) -> Row

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                if item.id != items.first?.id { Divider().overlay(SV.Palette.line) }
                row(item)
            }
        }
        .padding(.vertical, -SV.Space.s1)
        .svCard(padding: SV.Space.s4)
    }
}

/// A played round in the list
struct AltriRoundRow: View {
    let title: String
    let line: Text
    var note: String? = nil

    var body: some View {
        HStack(spacing: SV.Space.s2) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).svText(.title)
                line.svText(.body).foregroundStyle(SV.Palette.inkSecondary)
                if let note { Text(note).svText(.body).foregroundStyle(SV.Palette.inkMuted).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(SV.Palette.inkFaint)
        }
        .padding(.vertical, SV.Space.s3)
        .contentShape(Rectangle())
    }
}

struct AltriPill: View {
    let text: String
    var tone: SVTone = .neutral

    var body: some View {
        Text(text).svText(.label).foregroundStyle(tone.ink)
            .padding(.horizontal, SV.Space.s2).padding(.vertical, 2)
            .background(Capsule().fill(tone.pillFill))
    }
}

/// A choice that stays pressed
struct AltriToggle: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button { triggerHaptic(.impact(.light)); action() } label: {
            Text(title).svText(.label).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.9)
                .foregroundStyle(isOn ? SV.Palette.onInverse : SV.Palette.ink)
                .padding(.horizontal, SV.Space.s1)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(isOn ? SV.Palette.inverse : SV.Palette.surfaceSunken))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Secondary button filling the width, red for deletions
struct AltriWideButton: View {
    let title: String
    var danger = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).foregroundStyle(danger ? Color.scoreNegative : SV.Palette.ink).frame(maxWidth: .infinity)
        }
        .buttonStyle(.svSecondary)
    }
}
