import SwiftUI
import UIKit
import PhotosUI

// Reading Burraco cards from a photo: the camera, the wait, and the check before anything is applied.

extension BurracoScan.Kind: Identifiable {
    var id: Self { self }
}

struct BurracoPhotoRequest: Identifiable {
    enum Source {
        case image(UIImage)
        case item(PhotosPickerItem)
        case demo
    }

    let id = UUID()
    let group: BurracoScan.Kind
    let source: Source
}

struct BurracoCamera: UIViewControllerRepresentable {
    let onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void
        init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onFinish(nil) }
    }
}

/// Shown in place of the hand entry. The reading task belongs to this view, so leaving it
/// (Annulla, Chiudi, another side) cancels the request and a late reply changes nothing.
struct BurracoPhotoView: View {
    let request: BurracoPhotoRequest
    let sideName: String
    let onUse: ([ScannedMeld]) -> Void
    let onType: () -> Void
    let onCancel: () -> Void

    private enum Phase {
        case reading
        case failed(String, canResend: Bool)
        case check
    }

    private struct Pick {
        var meld: UUID
        var card: UUID? // nil while adding a card
        var rank: String?
        var suit: String?
        var joker = false
    }

    @AppStorage("burracoPhotoNotice") private var photoNoticeSeen = false
    @State private var phase = Phase.reading
    @State private var attempt = 0
    @State private var melds: [ScannedMeld] = []
    @State private var pick: Pick?

    private var isTable: Bool { request.group == .table }

    var body: some View {
        Group {
            switch phase {
            case .reading: reading
            case .failed(let message, let canResend): failed(message, canResend: canResend)
            case .check: check
            }
        }
        .foregroundStyle(SV.Palette.ink)
        .task(id: attempt) { await read() }
    }

    private func read() async {
        guard case .reading = phase else { return }
        do {
            let found: [ScannedMeld]
            switch request.source {
            case .demo:
                try await Task.sleep(for: .seconds(3))
                found = Self.demo(request.group)
            case .image(let image):
                found = try await send(image)
            case .item(let item):
                guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                    try Task.checkCancellation()
                    phase = .failed("Non riesco ad aprire questa immagine. Scegline un’altra o scrivi i punti.", canResend: false)
                    return
                }
                try Task.checkCancellation()
                found = try await send(image)
            }
            try Task.checkCancellation()
            var cleaned = found.filter { !$0.cards.isEmpty }
            if !isTable && !cleaned.isEmpty { cleaned = [ScannedMeld(cards: cleaned.flatMap(\.cards))] }
            guard !cleaned.isEmpty else {
                phase = .failed("Nella foto non vedo carte. Riprova più da vicino, oppure scrivi i punti.", canResend: false)
                return
            }
            melds = cleaned
            phase = .check
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            let failure = error as? BurracoScan.Failure
            let canResend = failure == .busy || failure == .offline
            phase = .failed(error.localizedDescription, canResend: canResend)
        }
    }

    private func send(_ image: UIImage) async throws -> [ScannedMeld] {
        photoNoticeSeen = true
        return try await BurracoScan.read(image, kind: request.group)
    }

    private static func demo(_ group: BurracoScan.Kind) -> [ScannedMeld] {
        #if DEBUG
        func meld(_ codes: [String]) -> ScannedMeld { ScannedMeld(cards: codes.map(ScannedCard.init)) }
        if group == .hand { return [meld(["?", "9C", "AS", "JK"])] }
        return [meld(["4H", "5H", "6H", "7H", "8H", "9H", "10H"]),
                meld(["KS", "KH", "KD", "KC", "KS", "KH", "JK"]),
                meld(["?", "4C", "5C", "6C"]),
                meld(["AD", "AS", "AC"])]
        #else
        return []
        #endif
    }

    // MARK: Waiting and errors

    private var reading: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s2) {
                ProgressView()
                Text("Leggo le carte").svText(.title)
                Text("Può volerci fino a un minuto.").svText(.lead).foregroundStyle(SV.Palette.inkSecondary)
            }
            .svCard(.sky)
            .padding(SV.Space.s5)
        }
        .safeAreaInset(edge: .bottom) {
            SKActionBar { Button(action: onCancel) { Text("Annulla").frame(maxWidth: .infinity) }.buttonStyle(.svSecondary) }
        }
    }

    private func failed(_ message: String, canResend: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s2) {
                Text("Foto non letta").svText(.title)
                Text(message).svText(.lead)
            }
            .svCard(.peach)
            .padding(SV.Space.s5)
        }
        .safeAreaInset(edge: .bottom) {
            SKActionBar {
                // A busy or unreachable service gets the same photo again, otherwise choose another one
                Button("Riprova") {
                    if canResend { phase = .reading; attempt += 1 } else { onCancel() }
                }
                .buttonStyle(.svPrimaryBlock)
                HStack(spacing: SV.Space.s2) {
                    Button(action: onCancel) { Text("Indietro").frame(maxWidth: .infinity) }.buttonStyle(.svSecondary)
                    Button(action: onType) { Text("Scrivi i punti").frame(maxWidth: .infinity) }.buttonStyle(.svSecondary)
                }
            }
        }
    }

    // MARK: Check

    private var unknown: Int { melds.flatMap(\.cards).filter(\.isUnknown).count }
    private var count: Int { melds.reduce(0) { $0 + $1.cards.count } }
    private var total: Int { melds.reduce(0) { $0 + $1.points + (isTable ? $1.burraco?.points ?? 0 : 0) } }

    private var check: some View {
        let impossible = BurracoScan.impossible(melds)
        return ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: SV.Space.s3) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(unknown == 0 ? "Controlla le carte" : unknown == 1 ? "Una carta da correggere" : "\(unknown) carte da correggere")
                            .svText(.title)
                        Text("\(count == 1 ? "1 carta letta" : "\(count) carte lette") · \(sideName). Confronta il numero con \(isTable ? "il tavolo" : "le carte in mano") e tocca quelle sbagliate.")
                            .svText(.body).foregroundStyle(SV.Palette.inkMuted)
                    }
                    if !fixes.isEmpty {
                        Text("Corretto secondo le regole: \(fixes.joined(separator: ", ")). Controlla.")
                            .svText(.body).foregroundStyle(SV.Palette.inkMuted)
                    }
                    if !impossible.isEmpty {
                        Text("Lettura impossibile con due mazzi: \(impossible.sorted().map(Self.impossibleName).joined(separator: ", ")). Controlla.")
                            .svText(.body).foregroundStyle(Color.scoreNegative)
                    }
                    felt(impossible)
                    if isTable {
                        Button {
                            dropEmpty()
                            let meld = ScannedMeld(cards: [])
                            melds.append(meld)
                            pick = Pick(meld: meld.id)
                        } label: { Text("Aggiungi un gruppo").frame(maxWidth: .infinity) }
                        .buttonStyle(.svSecondary)
                    }
                    HStack {
                        Text(isTable ? "Totale con i bonus" : "Totale da togliere").svText(.title)
                        Spacer(minLength: SV.Space.s2)
                        Text(unknown == 0 ? String(total) : "Da confermare").svText(.metricSm).monospacedDigit()
                    }
                    .svCard(padding: SV.Space.s4)
                }
                .padding(SV.Space.s5)
            }
            .safeAreaInset(edge: .bottom) {
                SKActionBar {
                    if pick != nil { picker } else { useBar }
                }
            }
            // The picker covers part of the screen: keep its group in sight
            .onChange(of: pick?.meld) { _, id in if let id { withAnimation { proxy.scrollTo(id, anchor: .center) } } }
        }
    }

    @ViewBuilder private var useBar: some View {
        if unknown > 0 {
            Text("Correggi o elimina le carte con il punto interrogativo.").svText(.body).foregroundStyle(SV.Palette.inkMuted)
        }
        HStack(spacing: SV.Space.s2) {
            Button("Indietro", action: onCancel).buttonStyle(.svSecondary)
            Button("Usa questi punti") {
                triggerHaptic(.notification(.success))
                onUse(melds.filter { !$0.cards.isEmpty })
            }
            .buttonStyle(.svPrimaryBlock)
            .disabled(unknown > 0 || count == 0)
            .opacity(unknown > 0 || count == 0 ? 0.4 : 1)
        }
    }

    private func felt(_ impossible: Set<String>) -> some View {
        VStack(alignment: .leading, spacing: SV.Space.s2) {
            if melds.isEmpty { Text("Nessuna carta.").svText(.body) }
            ForEach(Array(melds.enumerated()), id: \.element.id) { index, meld in
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: SV.Space.s2) {
                        Text(title(meld)).svText(.label)
                        Spacer(minLength: 0)
                        Text("\(meld.points)\(isTable ? meld.burraco.map { " +\($0.points)" } ?? "" : "")").svText(.label).monospacedDigit()
                        iconButton("plus", "Aggiungi una carta al gruppo \(index + 1)") {
                            dropEmpty(keeping: meld.id)
                            pick = Pick(meld: meld.id)
                        }
                        if isTable {
                            iconButton("trash", "Togli il gruppo \(index + 1)") {
                                melds.removeAll { $0.id == meld.id }
                                pick = nil
                            }
                        }
                    }
                    BurracoCardFlow(overlap: 8, lineSpacing: SV.Space.s2) {
                        ForEach(meld.cards) { card in cardButton(card, in: meld.id, impossible: impossible.contains(card.code)) }
                    }
                }
                .id(meld.id)
            }
        }
        .foregroundStyle(SKColors.cardFace)
        .padding(SV.Space.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: SV.Radius.lg).fill(SKColors.felt))
    }

    private func title(_ meld: ScannedMeld) -> String {
        if isTable && !meld.isLegal { return "Da controllare" }
        if !isTable { return "Carte in mano" }
        if let kind = meld.burraco { return "Burraco \(kind.label.lowercased())" }
        return meld.cards.count == 1 ? "1 carta" : "\(meld.cards.count) carte"
    }

    private func iconButton(_ icon: String, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16, weight: .medium))
                .frame(width: SV.Size.touchMin, height: SV.Size.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }

    private static let suits: [String: (glyph: String, name: String)] = [
        // U+FE0E keeps the suit as text instead of an emoji
        "H": ("♥\u{FE0E}", "cuori"), "D": ("♦\u{FE0E}", "quadri"), "C": ("♣\u{FE0E}", "fiori"), "S": ("♠\u{FE0E}", "picche")
    ]

    /// "K♥ → K♦" for each card the rules corrected
    private var fixes: [String] {
        func short(_ code: String) -> String { "\(code.dropLast())\(Self.suits[String(code.suffix(1))]?.glyph ?? "")" }
        return melds.flatMap(\.cards).compactMap { card in card.was.map { "\(short($0)) → \(short(card.code))" } }
    }

    private static func impossibleName(_ code: String) -> String {
        if code == "JK" { return "jolly (più di 4)" }
        return "\(code.dropLast())\(suits[String(code.suffix(1))]?.glyph ?? "") (più di 2)"
    }

    private func cardButton(_ card: ScannedCard, in meld: UUID, impossible: Bool) -> some View {
        let red = card.suit == "H" || card.suit == "D"
        let selected = pick?.card == card.id
        let shape = RoundedRectangle(cornerRadius: SV.Radius.sm)
        let name = card.isUnknown ? "Carta non riconosciuta" : card.isJoker ? "Jolly" : "\(card.rank ?? "") di \(Self.suits[card.suit ?? ""]?.name ?? "")"
        return Button {
            triggerHaptic(.impact(.light))
            dropEmpty(keeping: meld)
            pick = Pick(meld: meld, card: card.id, rank: card.rank, suit: card.suit, joker: card.isJoker)
        } label: {
            VStack(spacing: 0) {
                if card.isUnknown { Text("?") }
                else if card.isJoker { Text("★") }
                else { Text(card.rank ?? ""); Text(Self.suits[card.suit ?? ""]?.glyph ?? "") }
            }
            .svText(.title)
            .foregroundStyle(red ? SKColors.cardRed : SKColors.cardBlack)
            .padding(.top, 4).padding(.leading, 8)
            .frame(width: 52, height: 68, alignment: .topLeading)
            .background(shape.fill(card.isUnknown ? SV.Palette.peach : SKColors.cardFace).shadow(color: SKColors.cardBlack.opacity(0.35), radius: 2, x: -1))
            .overlay {
                if selected { shape.strokeBorder(SV.Palette.sky, lineWidth: 3) }
                else if impossible { shape.strokeBorder(SKColors.cardRed, lineWidth: 3) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name)\(impossible ? ", vista troppe volte" : ""), tocca per correggere")
    }

    // MARK: Picker

    @ViewBuilder private var picker: some View {
        if let pick {
            Text(pick.card == nil ? "Nuova carta: scegli valore e seme" : (pick.rank != nil && pick.suit != nil) || pick.joker ? "Correggi la carta" : "Scegli valore e seme")
                .svText(.body).foregroundStyle(SV.Palette.inkMuted)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: SV.Space.s1), count: 7), spacing: SV.Space.s1) {
                ForEach(ScannedCard.ranks, id: \.self) { rank in
                    choice(rank, isOn: pick.rank == rank, name: rank) {
                        self.pick?.joker = false
                        self.pick?.rank = rank
                        writeCard()
                    }
                }
                choice("★", isOn: pick.joker, name: "Jolly") {
                    self.pick = Pick(meld: pick.meld, card: pick.card, joker: true)
                    writeCard()
                }
            }
            HStack(spacing: SV.Space.s1) {
                ForEach(ScannedCard.suits, id: \.self) { suit in
                    choice(Self.suits[suit]?.glyph ?? "", isOn: pick.suit == suit, name: Self.suits[suit]?.name ?? "",
                           color: suit == "H" || suit == "D" ? .scoreNegative : SV.Palette.ink) {
                        self.pick?.joker = false
                        self.pick?.suit = suit
                        writeCard()
                    }
                }
            }
            HStack(spacing: SV.Space.s2) {
                Button(action: removeCard) { Text("Elimina carta").foregroundStyle(Color.scoreNegative).frame(maxWidth: .infinity) }
                    .buttonStyle(.svSecondary)
                    .disabled(pick.card == nil)
                    .opacity(pick.card == nil ? 0.4 : 1)
                Button { self.pick = nil; dropEmpty() } label: { Text("Fatto").frame(maxWidth: .infinity) }
                    .buttonStyle(.svSecondary)
            }
        }
    }

    private func choice(_ text: String, isOn: Bool, name: String, color: Color = SV.Palette.ink, action: @escaping () -> Void) -> some View {
        Button { triggerHaptic(.impact(.light)); action() } label: {
            Text(text).svText(.title)
                .foregroundStyle(isOn ? SV.Palette.onInverse : color)
                .frame(maxWidth: .infinity, minHeight: SV.Size.touchMin)
                .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(isOn ? SV.Palette.inverse : SV.Palette.surfaceSunken))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// Writes the card as soon as value and suit (or the joker) are chosen
    private func writeCard() {
        guard var current = pick, let m = melds.firstIndex(where: { $0.id == current.meld }) else { return }
        let code: String
        if current.joker { code = "JK" }
        else if let rank = current.rank, let suit = current.suit { code = rank + suit }
        else { return }
        if let index = melds[m].cards.firstIndex(where: { $0.id == current.card }) {
            melds[m].cards[index].code = ScannedCard(code).code
        } else {
            let card = ScannedCard(code)
            melds[m].cards.append(card)
            current.card = card.id
            pick = current
        }
    }

    private func removeCard() {
        guard let current = pick, let m = melds.firstIndex(where: { $0.id == current.meld }) else { return }
        melds[m].cards.removeAll { $0.id == current.card }
        pick = nil
        dropEmpty()
    }

    private func dropEmpty(keeping: UUID? = nil) {
        melds.removeAll { $0.cards.isEmpty && $0.id != keeping }
    }
}

/// Cards of a group, overlapping and wrapping: all but 8pt of each card stays visible and touchable
private struct BurracoCardFlow: Layout {
    let overlap: CGFloat
    let lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        return CGSize(width: width, height: frames(width: width, subviews: subviews).last?.maxY ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0
        return subviews.map { view in
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width { x = 0; y += size.height + lineSpacing }
            defer { x += size.width - overlap }
            return CGRect(origin: CGPoint(x: x, y: y), size: size)
        }
    }
}
