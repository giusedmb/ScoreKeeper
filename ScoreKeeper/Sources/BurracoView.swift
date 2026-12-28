import SwiftUI
import UIKit
import PhotosUI

// Setup, end of game and options live in the shared screens: this view only shows the open game.

private enum BurracoSheet: Identifiable, Hashable {
    case hand(editing: UUID?)
    case round(UUID)
    case rules

    var id: Self { self }
}

private func burracoCardsWord(_ count: Int) -> String { count == 1 ? "1 carta" : "\(count) carte" }

/// "Label ........ value"
private struct BurracoLine: View {
    let label: String
    let value: String
    var color: Color = SV.Palette.ink

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SV.Space.s3) {
            Text(label).svText(.lead)
            Spacer(minLength: 0)
            Text(value).svText(.lead).monospacedDigit().foregroundStyle(color)
        }
    }
}

struct BurracoView: View {
    @Environment(GameStore.self) private var store
    @State private var sheet: BurracoSheet?
    /// Saving or deleting can end the match, which removes this view: it waits until the sheet is gone
    @State private var pending: (() -> Void)?

    var body: some View {
        if let game = store.burracoGame {
            screen(game)
        } else {
            SV.Palette.canvas.ignoresSafeArea()
        }
    }

    private func screen(_ game: BurracoGame) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Burraco").svText(.greetingSm)
                    Text(verbatim: "Si vince a \(game.targetScore)").svText(.lead).foregroundStyle(SV.Palette.inkMuted)
                }
                ForEach(game.sides) { side in
                    let total = game.total(for: side)
                    SKScoreCard(
                        name: side.name,
                        score: total.plainScore,
                        detail: total < game.targetScore ? "\(game.targetScore - total == 1 ? "Manca" : "Mancano") \(game.targetScore - total)" : "Obiettivo raggiunto",
                        progress: min(1, max(0, Double(total) / Double(game.targetScore))),
                        isLeading: !game.rounds.isEmpty && game.leader?.id == side.id
                    )
                }
                if game.isTargetReached && game.matchWinner == nil {
                    Text("Obiettivo raggiunto in parità: si gioca un’altra mano.").svText(.lead).svCard(.peach, padding: SV.Space.s4)
                }
                if game.rounds.isEmpty {
                    Text("Finita la prima mano, segna qui i punti.")
                        .svText(.lead).foregroundStyle(SV.Palette.inkMuted).svCard(padding: SV.Space.s4)
                } else {
                    rounds(game)
                }
            }
            .foregroundStyle(SV.Palette.ink)
            .padding(SV.Space.s5)
        }
        .background(SV.Palette.canvas)
        .safeAreaInset(edge: .bottom) {
            SKActionBar {
                Button("\(game.draft == nil ? "Segna" : "Continua") mano \(game.rounds.count + 1)") {
                    triggerHaptic(.impact(.medium))
                    store.toast = nil // its undo would throw away the hand being entered
                    sheet = .hand(editing: nil)
                }
                .buttonStyle(.svPrimaryBlock)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                SKGameMenu(game: .burraco, reset: { store.resetBurracoGame() }) {
                    Button("Valori e regole") { sheet = .rules }
                }
            }
        }
        .sheet(item: $sheet, onDismiss: runPending) { item in
            switch item {
            case .hand(let editing):
                BurracoHandSheet(game: game, editing: editing) { hand in
                    pending = {
                        store.perform(editing == nil ? "Mano salvata" : "Mano modificata") {
                            _ = store.saveBurracoRound(hand, editing: editing)
                        }
                        triggerRoundWinHaptics()
                    }
                    sheet = nil
                }
            case .round(let id):
                BurracoRoundSheet(game: game, roundId: id, onEdit: {
                    store.toast = nil
                    sheet = .hand(editing: id)
                }, onDelete: {
                    pending = {
                        store.perform("Mano eliminata") {
                            store.deleteBurracoRound(id: id)
                            if store.burracoGame?.matchWinner != nil { store.archive(.burraco) }
                        }
                    }
                    sheet = nil
                })
            case .rules:
                BurracoRulesSheet()
            }
        }
    }

    private func runPending() {
        let action = pending
        pending = nil
        action?()
    }

    private func rounds(_ game: BurracoGame) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Mani giocate").svText(.title)
            Text(game.sides.map(\.name).joined(separator: " · "))
                .svText(.body).foregroundStyle(SV.Palette.inkMuted).padding(.bottom, SV.Space.s2)
            ForEach(Array(game.rounds.enumerated().reversed()), id: \.element.id) { index, round in
                Divider().overlay(SV.Palette.line)
                Button {
                    triggerHaptic(.impact(.light))
                    sheet = .round(round.id)
                } label: {
                    HStack(spacing: SV.Space.s2) {
                        Text("Mano \(index + 1)").svText(.lead)
                        Spacer(minLength: SV.Space.s2)
                        ForEach(Array(game.sides.enumerated()), id: \.element.id) { position, side in
                            let net = round.hand.score(for: side).net
                            if position > 0 { Text("·").foregroundStyle(SV.Palette.inkMuted) }
                            Text(net.signedScore).svText(.title).monospacedDigit().foregroundStyle(net.scoreColor)
                                .accessibilityLabel("\(side.name) \(net)")
                        }
                        Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(SV.Palette.inkFaint)
                    }
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .svCard(padding: SV.Space.s4)
    }
}

// MARK: - A saved hand

private struct BurracoRoundSheet: View {
    @Environment(\.dismiss) private var dismiss
    let game: BurracoGame
    let roundId: UUID
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        NavigationStack {
            let index = game.rounds.firstIndex { $0.id == roundId }
            ScrollView {
                if let index {
                    let hand = game.rounds[index].hand
                    VStack(alignment: .leading, spacing: SV.Space.s3) {
                        Text(game.closerDescription(hand)).svText(.lead).foregroundStyle(SV.Palette.inkMuted)
                        ForEach(game.sides) { breakdown($0, hand: hand) }
                    }
                    .foregroundStyle(SV.Palette.ink)
                    .padding(SV.Space.s5)
                }
            }
            .background(SV.Palette.canvas)
            .navigationTitle(index.map { "Mano \($0 + 1)" } ?? "Mano")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Chiudi") { dismiss() } } }
            .safeAreaInset(edge: .bottom) {
                SKActionBar {
                    HStack(spacing: SV.Space.s3) {
                        Button(action: onEdit) { Text("Modifica").frame(maxWidth: .infinity) }.buttonStyle(.svSecondary)
                        Button(action: onDelete) { Text("Elimina").foregroundStyle(Color.scoreNegative).frame(maxWidth: .infinity) }
                            .buttonStyle(.svSecondary)
                    }
                }
            }
        }
    }

    private func breakdown(_ side: BurracoSide, hand: BurracoHand) -> some View {
        let entry = hand.entry(for: side)
        let score = hand.score(for: side)
        return VStack(alignment: .leading, spacing: SV.Space.s1) {
            HStack(alignment: .firstTextBaseline) {
                Text(side.name).svText(.title)
                Spacer(minLength: SV.Space.s2)
                Text(score.net.signedScore).svText(.metricSm).monospacedDigit().foregroundStyle(score.net.scoreColor)
            }
            ForEach(BurracoMeldKind.allCases.filter { entry.burrachi[$0] > 0 }, id: \.self) { kind in
                line("\(entry.burrachi[kind]) × Burraco \(kind.label.lowercased())", entry.burrachi[kind] * kind.points)
            }
            if let points = entry.tablePoints {
                if points > 0 { line("Carte calate", points) }
            } else {
                ForEach(BurracoCardKind.allCases.filter { entry.table[$0] > 0 }, id: \.self) { kind in
                    line("\(entry.table[kind]) × \(kind.label)", entry.table[kind] * kind.points)
                }
            }
            if score.closing > 0 { line("Chiusura", score.closing) }
            if let points = entry.handPoints {
                if points > 0 { line("Carte in mano", -points) }
            } else {
                ForEach(BurracoCardKind.allCases.filter { entry.hand[$0] > 0 }, id: \.self) { kind in
                    line("\(entry.hand[kind]) × \(kind.label) in mano", -entry.hand[kind] * kind.points)
                }
            }
            if score.pozzetto > 0 { line("Pozzetto non preso", -score.pozzetto) }
            if score.gained == 0 && score.lost == 0 {
                Text("Nessun punto").svText(.lead).foregroundStyle(SV.Palette.inkMuted)
            }
        }
        .svCard(padding: SV.Space.s4)
    }

    private func line(_ label: String, _ value: Int) -> BurracoLine {
        BurracoLine(label: label, value: value.signedScore, color: value.scoreColor)
    }
}

// MARK: - Entering a hand

private struct BurracoHandSheet: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("burracoPhotoNotice") private var photoNoticeSeen = false

    let game: BurracoGame
    let editing: UUID?
    let onSave: (BurracoHand) -> Void

    @State private var hand: BurracoHand
    @State private var current = 0
    @State private var error: String?
    /// "side:group" while "Foto" is selected
    @State private var photoMode: Set<String> = []
    @State private var photo: BurracoPhotoRequest?
    @State private var camera: BurracoScan.Kind?
    @State private var forgotten: [BurracoSide] = []
    @State private var askForgotten = false
    @State private var saved = false
    /// The save bar leaves the screen while the number pad is up, so the field being typed stays visible
    @State private var typing = false

    init(game: BurracoGame, editing: UUID?, onSave: @escaping (BurracoHand) -> Void) {
        self.game = game
        self.editing = editing
        self.onSave = onSave
        var start: BurracoHand
        if let round = game.rounds.first(where: { $0.id == editing }) {
            start = round.hand
            // A lone closer is saved without a total: show it as an empty total, not as counts
            for (id, var entry) in start.entries {
                if entry.tablePoints == nil && entry.table.count == 0 { entry.tablePoints = 0 }
                if entry.handPoints == nil && entry.hand.count == 0 { entry.handPoints = 0 }
                start.entries[id] = entry
            }
        } else if let draft = game.draft {
            start = draft
        } else {
            start = BurracoHand(sides: game.sides)
            for id in start.entries.keys {
                start.entries[id]?.tablePoints = 0
                start.entries[id]?.handPoints = 0
            }
        }
        _hand = State(initialValue: start)
    }

    private var side: BurracoSide { game.sides[current] }
    private var entry: BurracoEntry { hand.entries[side.id] ?? BurracoEntry() }
    private var isCloser: Bool { hand.closer == .side(side.id) }
    private var isLast: Bool { current == game.sides.count - 1 }
    private var number: Int { (game.rounds.firstIndex { $0.id == editing } ?? game.rounds.count) + 1 }

    var body: some View {
        NavigationStack {
            Group {
                if let request = photo {
                    BurracoPhotoView(request: request, sideName: side.name,
                                     onUse: { apply($0, group: request.group) },
                                     onType: { typeInstead(request.group) },
                                     onCancel: { photo = nil })
                        .id(request.id)
                } else {
                    entryView
                }
            }
            .background(SV.Palette.canvas)
            .navigationTitle(editing == nil ? "Mano \(number)" : "Modifica mano \(number)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Chiudi") { dismiss() } }
            }
        }
        // Heard here and not in the entry view, which the photo screens replace
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in typing = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in typing = false }
        .onChange(of: photo?.id) { endTyping(); typing = false }
        .onChange(of: hand) { _, new in
            error = nil
            if editing == nil && !saved { store.saveBurracoDraft(new) }
        }
        .fullScreenCover(item: $camera) { group in
            BurracoCamera { image in
                camera = nil
                if let image { photo = BurracoPhotoRequest(group: group, source: .image(image)) }
            }
            .ignoresSafeArea()
        }
        .alert("Nessuna carta in mano?", isPresented: $askForgotten) {
            Button("Controlla", role: .cancel) {
                if let first = forgotten.first, let index = game.sides.firstIndex(of: first) { go(to: index) }
            }
            Button("Salva così", action: commit)
        } message: {
            Text("Non hai segnato carte rimaste per \(forgotten.map(\.name).joined(separator: ", ")).")
        }
    }

    private var entryView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s2) {
                HStack(spacing: SV.Space.s3) {
                    Text(side.name).svText(.salutation).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                    let net = hand.score(for: side).net
                    Text(net.signedScore).svText(.metricSm).monospacedDigit().foregroundStyle(net.scoreColor)
                        .accessibilityLabel("Punti della mano: \(net)")
                }
                closerPicker
                tiles
                VStack(alignment: .leading, spacing: SV.Space.s2) { cards(.table) }.svCard(padding: SV.Space.s3)
                VStack(alignment: .leading, spacing: SV.Space.s2) { handCard }.svCard(padding: SV.Space.s3)
            }
            .foregroundStyle(SV.Palette.ink)
            .padding(.horizontal, SV.Space.s5)
            .padding(.vertical, SV.Space.s2)
        }
        .id(current) // each side starts from the top, with fresh number fields
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { if typing { typingBar } else { footer } }
    }

    private var closerPicker: some View {
        let options: [(value: BurracoCloser?, label: String)] =
            game.sides.map { (BurracoCloser.side($0.id), $0.name) } + [(BurracoCloser.nobody, "Nessuno")]
        return VStack(alignment: .leading, spacing: SV.Space.s1) {
            Text("Chi ha chiuso?").svText(.body).foregroundStyle(SV.Palette.inkMuted)
            // Four choices go on two rows
            ForEach(Array(stride(from: 0, to: options.count, by: options.count > 3 ? 2 : options.count)), id: \.self) { start in
                SKSegmented(options: Array(options[start..<min(options.count, start + (options.count > 3 ? 2 : options.count))]),
                            selection: $hand.closer)
            }
        }
    }

    private var tiles: some View {
        HStack(spacing: SV.Space.s2) {
            ForEach(BurracoMeldKind.allCases, id: \.self) { kind in
                let count = entry.burrachi[kind]
                VStack(spacing: 0) {
                    Button { addBurraco(kind, 1) } label: {
                        VStack(spacing: 0) {
                            Text("\(count)").svText(.metricSm).monospacedDigit()
                            Text(kind.label).svText(.label).lineLimit(1).minimumScaleFactor(0.85)
                            Text("+\(kind.points)").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, SV.Space.s2)
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Aggiungi burraco \(kind.label.lowercased()), ora \(count)")
                    Button { addBurraco(kind, -1) } label: {
                        Image(systemName: "minus").font(.system(size: 16, weight: .medium))
                            .frame(maxWidth: .infinity, minHeight: SV.Size.touchMin)
                            .contentShape(Rectangle())
                    }
                    .disabled(count == 0)
                    .opacity(count == 0 ? 0.3 : 1)
                    .accessibilityLabel("Togli burraco \(kind.label.lowercased())")
                }
                .buttonStyle(.plain)
                .background(RoundedRectangle(cornerRadius: SV.Radius.lg).fill(SV.Palette.surfaceSunken))
            }
        }
    }

    @ViewBuilder private var handCard: some View {
        if isCloser && !side.isPair {
            Text("In mano").svText(.title)
            Text("Nessuna carta: ha chiuso. Chiusura +100.").svText(.lead).foregroundStyle(SV.Palette.inkMuted)
        } else {
            cards(.hand)
            if isCloser {
                Text("Conta le carte rimaste al compagno. Chiusura +100.").svText(.body).foregroundStyle(SV.Palette.inkMuted)
            } else {
                SKSegmented(
                    options: [(true, "Pozzetto preso"), (false, "Non preso −\(BurracoScore.pozzettoPenalty)")],
                    selection: Binding(get: { entry.pozzettoTaken }, set: { hand.entries[side.id]?.pozzettoTaken = $0 })
                )
            }
        }
    }

    // MARK: Cards, by total, by type or from a photo

    private enum Mode: Hashable { case total, count, photo }

    private func key(_ group: BurracoScan.Kind) -> String { "\(current):\(group.rawValue)" }
    private func pointsPath(_ group: BurracoScan.Kind) -> WritableKeyPath<BurracoEntry, Int?> { group == .table ? \.tablePoints : \.handPoints }
    private func cardsPath(_ group: BurracoScan.Kind) -> WritableKeyPath<BurracoEntry, BurracoCards> { group == .table ? \.table : \.hand }

    private func mode(_ group: BurracoScan.Kind) -> Mode {
        photoMode.contains(key(group)) ? .photo : entry[keyPath: pointsPath(group)] == nil ? .count : .total
    }

    /// Counts stay in the entry until a total is typed, so switching back and forth loses nothing
    private func setMode(_ group: BurracoScan.Kind, _ new: Mode) {
        endTyping()
        if new == .photo { photoMode.insert(key(group)); return }
        photoMode.remove(key(group))
        guard var changed = hand.entries[side.id] else { return }
        if new == .count { changed[keyPath: pointsPath(group)] = nil }
        else if changed[keyPath: pointsPath(group)] == nil { changed[keyPath: pointsPath(group)] = changed[keyPath: cardsPath(group)].points }
        hand.entries[side.id] = changed
    }

    @ViewBuilder private func cards(_ group: BurracoScan.Kind) -> some View {
        let isTable = group == .table
        HStack(spacing: SV.Space.s2) {
            Text(isTable ? "Carte calate" : "In mano").svText(.title).lineLimit(2).frame(width: 76, alignment: .leading)
            SKSegmented(options: [(Mode.total, "Totale"), (Mode.count, "Conta"), (Mode.photo, "Foto")],
                        selection: Binding(get: { mode(group) }, set: { setMode(group, $0) }))
        }
        switch mode(group) {
        case .total:
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text(isTable ? "Punti delle carte" : "Punti rimasti").svText(.lead)
                    if isTable { Text("senza i bonus").svText(.body).foregroundStyle(SV.Palette.inkMuted) }
                }
                Spacer(minLength: SV.Space.s2)
                SKNumberField(label: isTable ? "Punti delle carte calate" : "Punti rimasti in mano", value: total(group))
                    .id("\(side.id)\(group.rawValue)")
            }
        case .count:
            ForEach(BurracoCardKind.allCases, id: \.self) { kind in
                let value = entry[keyPath: cardsPath(group)][kind]
                let free = kind.maxCount - (hand.used(kind, sides: game.sides) - value)
                HStack(spacing: SV.Space.s2) {
                    Text(kind.label).svText(.lead)
                    Text("\(kind.points)").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                    Spacer(minLength: 0)
                    SKStepper(label: isTable ? kind.label : "\(kind.label) in mano",
                              value: Binding(get: { value }, set: { hand.entries[side.id]?[keyPath: cardsPath(group)][kind] = $0 }),
                              range: 0...max(value, free))
                }
            }
        case .photo:
            photoButtons(group)
        }
    }

    private func total(_ group: BurracoScan.Kind) -> Binding<Int> {
        let id = side.id, points = pointsPath(group), cards = cardsPath(group)
        return Binding(
            get: { hand.entries[id]?[keyPath: points] ?? 0 },
            set: { new in
                // The field also writes when it appears: only a real change replaces the counts
                guard var changed = hand.entries[id], let old = changed[keyPath: points], old != new else { return }
                changed[keyPath: points] = new
                changed[keyPath: cards] = BurracoCards()
                hand.entries[id] = changed
            }
        )
    }

    private var demoScan: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-demoScan")
        #else
        false
        #endif
    }

    @ViewBuilder private func photoButtons(_ group: BurracoScan.Kind) -> some View {
        let isTable = group == .table
        Text(!photoNoticeSeen
             ? "La foto viene inviata a un servizio esterno gratuito che legge le carte. Allarga i burrachi: di ogni carta deve vedersi l’angolo."
             : isTable ? "Allarga i burrachi: di ogni carta deve vedersi l’angolo."
             : "Metti \(side.isPair ? "le carte di entrambi i compagni" : "tutte le carte rimaste") con l’angolo in vista.")
            .svText(.body).foregroundStyle(SV.Palette.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: SV.Space.s2) {
            if demoScan {
                Button { endTyping(); photo = BurracoPhotoRequest(group: group, source: .demo) } label: { photoLabel("Foto di prova", "camera") }
                    .buttonStyle(.svSecondary)
            } else {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button { endTyping(); camera = group } label: { photoLabel("Scatta", "camera") }
                        .buttonStyle(.svSecondary)
                }
                PhotosPicker(selection: Binding<PhotosPickerItem?>(get: { nil }, set: { item in
                    if let item { endTyping(); photo = BurracoPhotoRequest(group: group, source: .item(item)) }
                }), matching: .images) { Label("Galleria", systemImage: "photo").frame(maxWidth: .infinity) }
                    .buttonStyle(.svSecondary)
            }
        }
    }

    private func photoLabel(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon).frame(maxWidth: .infinity)
    }

    private func apply(_ melds: [ScannedMeld], group: BurracoScan.Kind) {
        photo = nil
        photoMode.remove(key(group))
        guard var changed = hand.entries[side.id] else { return }
        var counts = BurracoCards()
        for kind in melds.flatMap(\.cards).compactMap(\.kind) { counts[kind] += 1 }
        changed[keyPath: cardsPath(group)] = counts
        changed[keyPath: pointsPath(group)] = nil
        if group == .table {
            var burrachi = BurracoMelds()
            for kind in melds.compactMap(\.burraco) { burrachi[kind] += 1 }
            changed.burrachi = burrachi
        }
        hand.entries[side.id] = changed
    }

    private func typeInstead(_ group: BurracoScan.Kind) {
        photo = nil
        setMode(group, .total)
    }

    // MARK: Moving and saving

    private var footer: some View {
        SKActionBar {
            if let error {
                Text(error).svText(.body).foregroundStyle(Color.scoreNegative)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: SV.Space.s2) {
                if current > 0 {
                    Button("Indietro") { go(to: current - 1) }.buttonStyle(.svSecondary)
                }
                Button(isLast ? (editing == nil ? "Salva mano" : "Salva modifiche") : "Avanti: \(game.sides[current + 1].name)") {
                    endTyping()
                    if isLast { save() }
                    else if hand.closer == nil { fail(hand.problem(sides: game.sides)?.message) }
                    else { triggerHaptic(.impact(.light)); go(to: current + 1) }
                }
                .buttonStyle(.svPrimaryBlock)
                .lineLimit(1)
            }
        }
    }

    /// The number pad has no return key. This bar also keeps the live score in sight
    private var typingBar: some View {
        let net = hand.score(for: side).net
        return SKActionBar {
            HStack {
                Text("Punti della mano").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                Text(net.signedScore).svText(.title).monospacedDigit().foregroundStyle(net.scoreColor)
                Spacer()
                Button("Fine", action: endTyping).buttonStyle(.svSecondary)
            }
        }
    }

    private func endTyping() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func go(to index: Int) {
        endTyping()
        error = nil
        photo = nil
        current = index
    }

    private func addBurraco(_ kind: BurracoMeldKind, _ change: Int) {
        triggerHaptic(.impact(.light))
        endTyping()
        let now = entry.burrachi[kind]
        hand.entries[side.id]?.burrachi[kind] = min(15, max(0, now + change)) // 108 cards make at most 15
    }

    private func fail(_ message: String?) {
        triggerHaptic(.notification(.error))
        error = message
    }

    private func save() {
        if let problem = hand.problem(sides: game.sides) {
            if let id = problem.sideId, let index = game.sides.firstIndex(where: { $0.id == id }) { current = index }
            fail(problem.message)
            return
        }
        forgotten = game.sides.filter { hand.closer != .side($0.id) && hand.entry(for: $0).handTotal == 0 }
        if forgotten.isEmpty { commit() } else { askForgotten = true }
    }

    private func commit() {
        guard !saved else { return }
        saved = true
        onSave(hand)
    }
}

// MARK: - Rules

private struct BurracoRulesSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SV.Space.s3) {
                    card("Valore delle carte") {
                        ForEach(BurracoCardKind.allCases, id: \.self) { kind in
                            BurracoLine(label: kind.hint.isEmpty ? kind.label : "\(kind.label) (\(kind.hint))", value: "\(kind.points)")
                        }
                    }
                    card("Si aggiungono") {
                        ForEach(BurracoMeldKind.allCases, id: \.self) { kind in
                            BurracoLine(label: "Burraco \(kind.label.lowercased()) (\(kind.hint))", value: "+\(kind.points)", color: .scorePositive)
                        }
                        BurracoLine(label: "Chiusura", value: "+\(BurracoScore.closingBonus)", color: .scorePositive)
                    }
                    card("Si tolgono") {
                        BurracoLine(label: "Carte rimaste in mano", value: "il loro valore", color: .scoreNegative)
                        BurracoLine(label: "Pozzetto non preso", value: "−\(BurracoScore.pozzettoPenalty)", color: .scoreNegative)
                    }
                    Group {
                        Text("Il punteggio può andare sotto zero. Se il pozzetto è stato preso ma non ancora guardato, segna «Pozzetto preso» e conta le sue carte tra quelle in mano.")
                        Text("A fine mano, se qualcuno ha raggiunto l’obiettivo vince chi ha più punti. In caso di parità si gioca un’altra mano.")
                    }
                    .svText(.body).foregroundStyle(SV.Palette.inkMuted)
                }
                .foregroundStyle(SV.Palette.ink)
                .padding(SV.Space.s5)
            }
            .background(SV.Palette.canvas)
            .navigationTitle("Valori e regole")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Chiudi") { dismiss() } } }
        }
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SV.Space.s1) {
            Text(title).svText(.title)
            content()
        }
        .svCard(padding: SV.Space.s4)
    }
}
