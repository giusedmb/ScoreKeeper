import SwiftUI

/// Everyone starts with the same lives, the last one standing wins.
struct BiscaView: View {
    @Environment(GameStore.self) private var store
    @State private var returning: BiscaPlayer?
    @State private var pending: (() -> Void)?

    var body: some View {
        if let game = store.biscaGame { screen(game) }
    }

    private func lives(_ n: Int) -> String { n == 1 ? "1 vita" : "\(n) vite" }

    private func screen(_ game: BiscaGame) -> some View {
        let best = game.players.map(\.lives).max() ?? 0
        let leader = game.players.filter { $0.lives == best }.count == 1 ? game.players.first { $0.lives == best } : nil
        let alive = game.players.filter { !$0.isEliminated }.count
        // Seating order, so the buttons never move under the finger
        return AltriScreen(title: "Bisca", subtitle: "\(alive) in gioco su \(game.players.count), partenza da \(lives(game.maxLives))") {
            ForEach(game.players) { player in
                row(player, maxLives: game.maxLives, leading: player.id == leader?.id)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { SKGameMenu(game: .bisca, reset: { store.resetBiscaGame() }) }
        }
        .sheet(item: $returning, onDismiss: { pending?(); pending = nil }) { player in
            donors(game, for: player)
        }
    }

    private func row(_ player: BiscaPlayer, maxLives: Int, leading: Bool) -> some View {
        let isOut = player.isEliminated
        let total = max(maxLives, player.lives)
        return HStack(spacing: SV.Space.s2) {
            VStack(alignment: .leading, spacing: SV.Space.s1) {
                Text(player.name).svText(.reading).lineLimit(1)
                    .strikethrough(isOut)
                    .foregroundStyle(isOut ? SV.Palette.inkMuted : SV.Palette.ink)
                if isOut {
                    Text("Fuori").svText(.body).foregroundStyle(SV.Palette.inkMuted)
                } else if total <= 10 {
                    HStack(spacing: 3) {
                        ForEach(0..<total, id: \.self) { index in
                            Circle().strokeBorder(SV.Palette.inkFaint, lineWidth: index < player.lives ? 0 : 1.5)
                                .background(Circle().fill(index < player.lives ? SV.Palette.ink : .clear))
                                .frame(width: 9, height: 9)
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if isOut {
                Button("Rientra") { returning = player }.buttonStyle(.svSecondary)
            } else {
                Text("\(player.lives)").svText(.metricSm).monospacedDigit()
                    .foregroundStyle(player.lives == 1 ? SV.Palette.peachInk : SV.Palette.ink)
                    .frame(minWidth: 40)
                    .accessibilityLabel(lives(player.lives))
                Button {
                    triggerHaptic(.impact(.light))
                    store.perform("\(player.name): +1 vita") { store.updateBiscaLives(playerId: player.id, by: 1) }
                } label: {
                    Image(systemName: "plus").font(.system(size: 18, weight: .medium))
                        .foregroundStyle(SV.Palette.inkSecondary)
                        .frame(width: SV.Size.touchMin, height: SV.Size.touchMin)
                        .overlay(RoundedRectangle(cornerRadius: SV.Radius.md).strokeBorder(SV.Palette.line))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aggiungi una vita a \(player.name)")
                Button {
                    triggerHaptic(player.lives == 1 ? .notification(.error) : .impact(.medium))
                    store.perform(player.lives == 1 ? "\(player.name) è fuori" : "\(player.name): −1 vita") {
                        store.updateBiscaLives(playerId: player.id, by: -1)
                    }
                } label: {
                    Image(systemName: "minus").font(.system(size: 26, weight: .medium))
                        .frame(width: 60, height: 56)
                        .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(leading ? SV.Palette.surface : SV.Palette.surfaceSunken))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Togli una vita a \(player.name)")
            }
        }
        .frame(height: 56)
        .padding(.vertical, -SV.Space.s1)
        .svCard(leading ? .mint : .neutral, padding: SV.Space.s3)
        .opacity(isOut ? 0.8 : 1)
    }

    private func donors(_ game: BiscaGame, for player: BiscaPlayer) -> some View {
        AltriSheet(title: "Rientra \(player.name)") {
            Text("Chi dona una vita?").svText(.lead).frame(maxWidth: .infinity, alignment: .leading)
            AltriList(items: game.players.filter { !$0.isEliminated }) { donor in
                Button {
                    triggerHaptic(.notification(.success))
                    pending = {
                        store.perform("\(donor.name) dona una vita a \(player.name)") {
                            store.donateBiscaLife(from: donor.id, to: player.id)
                        }
                    }
                    returning = nil
                } label: {
                    HStack {
                        Text(donor.name).svText(.lead)
                        Spacer()
                        Text(donor.lives == 1 ? "1 → 0, esce" : "\(donor.lives) → \(donor.lives - 1)").svText(.title).monospacedDigit()
                    }
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } footer: {
            AltriWideButton(title: "Annulla") { returning = nil }
        }
    }
}
