import SwiftUI

// Shared pieces of every game screen. Colours and type come from SoftVitals.swift.

extension Int {
    var scoreColor: Color { self > 0 ? .scorePositive : self < 0 ? .scoreNegative : SV.Palette.inkSecondary }
}

/// Row of choices, one selected. Labels wrap instead of being cut.
struct SKSegmented<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isOn = option.value == selection
                Button {
                    triggerHaptic(.impact(.light))
                    selection = option.value
                } label: {
                    Text(option.label)
                        .svText(.label)
                        .multilineTextAlignment(.center)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(isOn ? SV.Palette.ink : SV.Palette.inkSecondary)
                        .padding(.horizontal, SV.Space.s2)
                        .frame(maxWidth: .infinity, minHeight: SV.Size.touchMin)
                        .background { if isOn { Capsule().fill(SKColors.selected).shadow(color: .black.opacity(0.1), radius: 1, y: 1) } }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(SV.Space.s1)
        .background(Capsule().fill(SV.Palette.surfaceSunken))
    }
}

extension GameID {
    /// Same colours as the website (css/tokens.css)
    var color: Color {
        switch self {
        case .burraco: return .sv(light: 0x2E7D5B, dark: 0x3A9A71)
        case .scopa: return .sv(light: 0xD2701A, dark: 0xE98C37)
        case .briscola: return .sv(light: 0x3658C9, dark: 0x5478EA)
        case .bisca: return .sv(light: 0xC93A55, dark: 0xE55D76)
        case .ciccopaolo: return .sv(light: 0xA87908, dark: 0xCF9B1D)
        case .scala: return .sv(light: 0x6D47BA, dark: 0x8D68DA)
        case .standard: return .sv(light: 0x2F7486, dark: 0x4594A8)
        }
    }
}

/// Coloured picture of a game
struct SKGameIcon: View {
    let game: GameID
    var size: CGFloat = 44
    var body: some View { Image("game-\(game.rawValue)").resizable().frame(width: size, height: size).accessibilityHidden(true) }
}

extension View {
    /// Card tinted with the colour of a game
    func skGameCard(_ game: GameID) -> some View {
        let shape = RoundedRectangle(cornerRadius: SV.Radius.lg)
        return padding(SV.Space.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(game.color.opacity(0.14), in: shape)
            .background(SV.Palette.surface, in: shape)
            .overlay(shape.strokeBorder(game.color.opacity(0.28), lineWidth: 1))
            .contentShape(shape)
    }
}

enum SKColors {
    static let selected = Color.sv(light: 0xFFFFFF, dark: 0x3D3D41)
    static let felt = Color.sv(light: 0x24563F, dark: 0x24563F)
    static let cardFace = Color.sv(light: 0xFFFFFF, dark: 0xFFFFFF)
    static let cardBlack = Color.sv(light: 0x151515, dark: 0x151515)
    static let cardRed = Color.sv(light: 0xB3261E, dark: 0xB3261E)
}

/// − 3 + with 44pt buttons
struct SKStepper: View {
    let label: String
    @Binding var value: Int
    var range: ClosedRange<Int> = 0...999

    var body: some View {
        HStack(spacing: SV.Space.s1) {
            button("minus", "Togli \(label)", enabled: value > range.lowerBound) { value -= 1 }
            Text("\(value)").svText(.title).monospacedDigit().frame(minWidth: 36)
                .accessibilityLabel("\(label): \(value)")
            button("plus", "Aggiungi \(label)", enabled: value < range.upperBound) { value += 1 }
        }
        .foregroundStyle(SV.Palette.ink)
    }

    private func button(_ icon: String, _ name: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button { triggerHaptic(.impact(.light)); action() } label: {
            Image(systemName: icon).font(.system(size: 16, weight: .medium))
                .frame(width: SV.Size.touchMin, height: SV.Size.touchMin)
                .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(SV.Palette.surfaceSunken))
        }
        .buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.4).accessibilityLabel(name)
    }
}

/// Large number typed with the numeric keyboard. Empty means zero.
struct SKNumberField: View {
    let label: String
    @Binding var value: Int
    var maximum = 9999
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField("0", text: $text)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.trailing)
            .svText(.metricSm)
            .foregroundStyle(SV.Palette.ink)
            .focused($focused)
            .padding(.horizontal, SV.Space.s3)
            .frame(width: 112, height: 52)
            .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(SV.Palette.surfaceSunken))
            .overlay(RoundedRectangle(cornerRadius: SV.Radius.md).strokeBorder(focused ? SV.Palette.skyInk : SV.Palette.line, lineWidth: focused ? 2 : 1))
            .accessibilityLabel(label)
            .onAppear { text = value == 0 ? "" : "\(value)" }
            .onChange(of: text) { _, new in
                var digits = String(new.filter(\.isNumber).prefix(5))
                if let number = Int(digits), number > maximum { digits = "\(maximum)" }
                if digits != new { text = digits }
                value = Int(digits) ?? 0
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            .onChange(of: focused) { _, isOn in
                if !isOn { text = value == 0 ? "" : "\(value)"; return }
                // What is typed replaces the old number
                DispatchQueue.main.async { UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil) }
            }
            .onChange(of: value) { _, new in
                if new != (Int(text) ?? 0) { text = new == 0 ? "" : "\(new)" }
            }
    }
}

/// Main action that stays at the bottom of the screen: `.safeAreaInset(edge: .bottom) { SKActionBar { … } }`
struct SKActionBar<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: SV.Space.s2) { content() }
            .padding(.horizontal, SV.Space.s5)
            .padding(.vertical, SV.Space.s3)
            .frame(maxWidth: .infinity)
            .background(SV.Palette.surface.ignoresSafeArea(edges: .bottom))
            .overlay(alignment: .top) { Rectangle().fill(SV.Palette.line).frame(height: 1) }
    }
}

/// Score of a player or a pair. The leader gets the mint aura.
struct SKScoreCard: View {
    let name: String
    let score: String
    var detail: String? = nil
    var progress: Double? = nil
    var isLeading = false
    /// Three cards side by side
    var isCompact = false

    var body: some View {
        VStack(spacing: SV.Space.s2) {
            Text(name).svText(.title).lineLimit(2).multilineTextAlignment(.center)
            Text(score).svText(.metric).monospacedDigit()
            if let progress { SVProgressBar(value: progress * 100, tone: .sky) }
            if let detail { Text(detail).svText(.body).foregroundStyle(isLeading ? SV.Palette.inkSecondary : SV.Palette.inkMuted) }
            if isLeading { Text("In testa").svText(.body).foregroundStyle(SV.Palette.inkSecondary) }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(SV.Palette.ink)
        .svCard(isLeading ? .mint : .neutral, padding: isCompact ? SV.Space.s2 : SV.Space.s4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Frame of a game screen

/// Options menu with the entries every game has. Use inside `.toolbar`.
struct SKGameMenu<Extra: View>: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let game: GameID
    let reset: () -> Void
    @ViewBuilder var extra: () -> Extra
    @State private var question: Question?

    enum Question: Identifiable { case reset, end, discard; var id: Self { self } }

    var body: some View {
        Menu {
            extra()
            Button("Azzera i punti", role: .destructive) { question = .reset }
            Button("Termina la partita", role: .destructive) { question = .end }
            Button("Annulla senza salvare", role: .destructive) { question = .discard }
        } label: {
            Image(systemName: "ellipsis").frame(width: SV.Size.touchMin, height: SV.Size.touchMin).contentShape(Rectangle())
        }
        .accessibilityLabel("Opzioni")
        .alert(title, isPresented: Binding(get: { question != nil }, set: { if !$0 { question = nil } }), presenting: question) { item in
            Button("Annulla", role: .cancel) {}
            switch item {
            case .reset: Button("Azzera", role: .destructive) { store.perform("Partita azzerata", reset) }
            case .end: Button("Termina", role: .destructive) { store.perform("Partita finita") { store.archive(game) }; if store.finished == nil { store.toast = nil; dismiss() } }
            case .discard: Button("Butta via", role: .destructive) { store.discard(game); dismiss() }
            }
        } message: { item in
            switch item {
            case .reset: Text("Restano gli stessi giocatori.")
            case .end: Text("Vince chi è in testa adesso.")
            case .discard: Text("Non finirà nella cronologia.")
            }
        }
    }

    private var title: String {
        switch question {
        case .reset: return "Azzerare la partita?"
        case .end: return "Terminare la partita?"
        default: return "Buttare via la partita?"
        }
    }
}

extension SKGameMenu where Extra == EmptyView {
    init(game: GameID, reset: @escaping () -> Void) { self.init(game: game, reset: reset, extra: { EmptyView() }) }
}

/// "Mano salvata · Annulla", placed once in the root view
struct SKToastView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        if let toast = store.toast {
            HStack {
                Text(toast.message).svText(.label)
                Spacer()
                if toast.canUndo {
                    Button("Annulla") { triggerHaptic(.impact(.medium)); withAnimation { store.undo() } }
                        .svText(.title).underline().frame(minHeight: SV.Size.touchMin)
                }
            }
            .foregroundStyle(SV.Palette.onInverse)
            .padding(.horizontal, SV.Space.s4).padding(.vertical, SV.Space.s1)
            .frame(maxWidth: 440)
            .background(RoundedRectangle(cornerRadius: SV.Radius.lg).fill(SV.Palette.inverse))
            .padding(.horizontal, SV.Space.s5).padding(.bottom, 92)
            .transition(.opacity)
            .task(id: toast.id) {
                try? await Task.sleep(for: .seconds(8))
                if !Task.isCancelled, store.toast?.id == toast.id { withAnimation { store.toast = nil } }
            }
        }
    }
}

/// Final ranking, shown by the root view when `store.finished` is set
struct SKGameEndView: View {
    @Environment(GameStore.self) private var store
    let game: Game
    let onRematch: (GameID) -> Void
    let onHome: () -> Void

    var body: some View {
        let rows = game.standings ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s4) {
                VStack(alignment: .leading, spacing: SV.Space.s1) {
                    Text("\(game.gameTypeName ?? "Partita") · Partita finita").svText(.body).foregroundStyle(SV.Palette.inkSecondary)
                    Text(rows.first(where: \.isWinner).map { "\($0.name) vince" } ?? "Parità").svText(.greetingSm)
                }
                .svCard(.mint)
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if index > 0 { Divider().overlay(SV.Palette.line) }
                        HStack {
                            Text("\(index + 1). \(row.name)").svText(.lead)
                            Spacer()
                            Text(row.score).svText(.title).monospacedDigit()
                        }
                        .frame(minHeight: 52)
                    }
                }
                .svCard(padding: SV.Space.s4)
            }
            .foregroundStyle(SV.Palette.ink)
            .padding(SV.Space.s5)
            .padding(.top, SV.Space.s6)
        }
        .background(SV.Palette.canvas)
        .safeAreaInset(edge: .bottom) {
            SKActionBar {
                if let id = GameID(historyName: game.gameTypeName), store.canRematch(id) {
                    Button("Rivincita") { onRematch(id) }.buttonStyle(.svPrimaryBlock)
                }
                HStack(spacing: SV.Space.s3) {
                    if store.canUndo { Button { store.undo() } label: { Text("Annulla e correggi").frame(maxWidth: .infinity) }.buttonStyle(.svSecondary) }
                    Button { onHome() } label: { Text("Torna ai giochi").frame(maxWidth: .infinity) }.buttonStyle(.svSecondary)
                }
            }
        }
        .interactiveDismissDisabled()
        .onAppear { triggerGameWinHaptics() }
    }
}

// MARK: - Setup, the same for every game

struct GameSetupView: View {
    @Environment(GameStore.self) private var store
    let game: GameID
    @State private var chosen: [UUID] = []
    @State private var target = 0
    @State private var option = ""
    @State private var newName = ""
    @State private var loaded = false
    @FocusState private var naming: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s4) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: SV.Space.s3) { SKGameIcon(game: game); Text(game.title).svText(.greetingSm) }
                    Text(game.playersText).svText(.lead).foregroundStyle(SV.Palette.inkMuted)
                }
                playersCard
                if game == .burraco { pairsCard }
                if let spec = game.target { targetCard(spec) }
                if game == .ciccopaolo {
                    VStack(alignment: .leading, spacing: SV.Space.s3) {
                        Text("Formato").svText(.title)
                        SKSegmented(options: CiccopaoloMatchFormat.allCases.map { ($0.rawValue, $0.rawValue) }, selection: $option)
                    }
                    .svCard(padding: SV.Space.s4)
                }
            }
            .foregroundStyle(SV.Palette.ink)
            .padding(SV.Space.s5)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(SV.Palette.canvas)
        .safeAreaInset(edge: .bottom) {
            SKActionBar {
                Button("Inizia") {
                    triggerHaptic(.notification(.success))
                    store.start(game, GameSetup(playerIds: chosen, target: game.target == nil ? nil : target, option: option.isEmpty ? nil : option))
                }
                .buttonStyle(.svPrimaryBlock)
                .disabled(!game.playerRange.contains(chosen.count))
                .opacity(game.playerRange.contains(chosen.count) ? 1 : 0.4)
            }
        }
        .onAppear(perform: load)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let last = store.lastSetups[game.rawValue]
        chosen = Array((last?.playerIds ?? []).filter { id in store.players.contains { $0.id == id } }.prefix(game.playerRange.upperBound))
        target = last?.target ?? game.target?.standard ?? 0
        option = last?.option ?? (game == .ciccopaolo ? CiccopaoloMatchFormat.bottaSecca.rawValue : game == .burraco ? "0" : "")
    }

    private func toggle(_ id: UUID) {
        triggerHaptic(.impact(.light))
        if let index = chosen.firstIndex(of: id) { chosen.remove(at: index) }
        else if chosen.count < game.playerRange.upperBound { chosen.append(id) }
        else if game.playerRange.count == 1 { chosen.removeFirst(); chosen.append(id) }
        else { triggerHaptic(.notification(.warning)) }
    }

    private var playersCard: some View {
        VStack(alignment: .leading, spacing: SV.Space.s2) {
            Text("Chi gioca").svText(.title)
            ForEach(store.players) { player in
                let position = chosen.firstIndex(of: player.id)
                Button { toggle(player.id) } label: {
                    HStack {
                        Text(player.name).svText(.lead)
                        Spacer()
                        ZStack {
                            Circle().strokeBorder(SV.Palette.inkFaint, lineWidth: position == nil ? 1.5 : 0)
                            if let position {
                                Circle().fill(SV.Palette.inverse)
                                Text("\(position + 1)").svText(.label).foregroundStyle(SV.Palette.onInverse)
                            }
                        }
                        .frame(width: 26, height: 26)
                    }
                    .frame(minHeight: 48).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(position == nil ? [] : .isSelected)
                Divider().overlay(SV.Palette.line)
            }
            HStack {
                TextField("Nuovo giocatore", text: $newName)
                    .svText(.lead).textInputAutocapitalization(.words).autocorrectionDisabled()
                    .focused($naming).submitLabel(.done).onSubmit(add)
                    .frame(minHeight: 48)
                Button("Aggiungi", action: add).buttonStyle(.svSecondary)
                    .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .svCard(padding: SV.Space.s4)
    }

    private func add() {
        guard !newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let player = store.addPlayer(name: newName)
        if !chosen.contains(player.id), chosen.count < game.playerRange.upperBound { chosen.append(player.id) }
        newName = ""
        naming = chosen.count < game.playerRange.lowerBound
    }

    @ViewBuilder private var pairsCard: some View {
        let players = chosen.compactMap { id in store.players.first { $0.id == id } }
        if players.count == 4 {
            VStack(alignment: .leading, spacing: SV.Space.s2) {
                Text("Coppie").svText(.title)
                ForEach(Array(BurracoPairing.sides(players, pairing: Int(option) ?? 0).enumerated()), id: \.offset) { _, pair in
                    Text(pair.map(\.name).joined(separator: " e ")).svText(.lead)
                }
                Button("Cambia coppie") { triggerHaptic(.impact(.light)); option = "\(((Int(option) ?? 0) + 1) % 3)" }.buttonStyle(.svSecondary)
            }
            .svCard(padding: SV.Space.s4)
        } else {
            Text("In 4 si gioca a coppie.").svText(.body).foregroundStyle(SV.Palette.inkMuted)
        }
    }

    private func targetCard(_ spec: TargetSpec) -> some View {
        VStack(alignment: .leading, spacing: SV.Space.s3) {
            Text(spec.label).svText(.title)
            SKSegmented(options: spec.presets.map { ($0, "\($0)") }, selection: $target)
            HStack {
                Text("Un altro valore").svText(.lead)
                Spacer()
                SKNumberField(label: spec.label, value: Binding(get: { target }, set: { if spec.range.contains($0) { target = $0 } }), maximum: spec.range.upperBound)
            }
        }
        .svCard(padding: SV.Space.s4)
    }
}
