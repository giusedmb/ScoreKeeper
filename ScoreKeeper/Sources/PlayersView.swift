import SwiftUI

struct PlayersView: View {
    @Environment(GameStore.self) private var store
    @State private var newName = ""
    @State private var editing: Player?
    @State private var editedName = ""
    @State private var deleting: Player?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SV.Space.s4) {
                Text("Giocatori").svText(.greetingSm)
                HStack {
                    TextField("Nome", text: $newName)
                        .svText(.lead).textInputAutocapitalization(.words).autocorrectionDisabled().submitLabel(.done).onSubmit(add)
                        .padding(.horizontal, SV.Space.s3).frame(minHeight: 48)
                        .background(RoundedRectangle(cornerRadius: SV.Radius.md).fill(SV.Palette.surfaceSunken))
                    Button("Aggiungi", action: add).buttonStyle(.svSecondary).disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if store.players.isEmpty {
                    Text("Aggiungi chi gioca con te.").svText(.lead).foregroundStyle(SV.Palette.inkMuted).svCard()
                } else {
                    VStack(spacing: 0) {
                        ForEach(store.players) { player in
                            if player.id != store.players.first?.id { Divider().overlay(SV.Palette.line) }
                            row(player)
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
        .alert("Rinomina", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } }), presenting: editing) { player in
            TextField("Nome", text: $editedName)
            Button("Annulla", role: .cancel) {}
            Button("Salva") { store.updatePlayerName(id: player.id, newName: editedName) }
        }
        .alert("Eliminare \(deleting?.name ?? "")?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { player in
            Button("Annulla", role: .cancel) {}
            Button("Elimina", role: .destructive) { store.deletePlayer(id: player.id) }
        } message: { _ in Text("Le partite in cronologia restano.") }
    }

    private func add() {
        guard !newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        store.addPlayer(name: newName)
        newName = ""
    }

    private func row(_ player: Player) -> some View {
        let wins = store.gamesHistory.filter { game in
            game.participantIds.contains(player.id) && (game.standings ?? []).contains { $0.isWinner && $0.name.components(separatedBy: " e ").contains(player.name) }
        }.count
        let playing = store.isPlaying(player.id)
        return HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(player.name).svText(.title)
                Text(playing ? "Sta giocando" : wins == 1 ? "1 partita vinta" : "\(wins) partite vinte").svText(.body).foregroundStyle(SV.Palette.inkMuted)
            }
            Spacer()
            Button { editedName = player.name; editing = player } label: { Image(systemName: "pencil").frame(width: 44, height: 44) }
                .accessibilityLabel("Rinomina \(player.name)")
            Button { deleting = player } label: { Image(systemName: "trash").frame(width: 44, height: 44) }
                .disabled(playing).opacity(playing ? 0.4 : 1).accessibilityLabel("Elimina \(player.name)")
        }
        .frame(minHeight: 60)
    }
}
