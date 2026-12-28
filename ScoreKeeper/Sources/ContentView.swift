import SwiftUI

struct ContentView: View {
    @Environment(GameStore.self) private var store
    @State private var path: [GameID] = []
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack(path: $path) {
                GamesListView(open: { path = [$0] }, rematch: rematch)
                    .navigationDestination(for: GameID.self) { GameScreen(game: $0) }
            }
            .tabItem { Label("Giochi", systemImage: "rectangle.stack") }.tag(0)

            NavigationStack { HistoryView() }
                .tabItem { Label("Cronologia", systemImage: "clock") }.tag(1)

            NavigationStack { PlayersView() }
                .tabItem { Label("Giocatori", systemImage: "person.2") }.tag(2)
        }
        .tint(SV.Palette.ink)
        .overlay(alignment: .bottom) { SKToastView().animation(.easeOut(duration: 0.2), value: store.toast) }
        .sheet(item: Binding(get: { store.finished }, set: { store.finished = $0 })) { game in
            SKGameEndView(game: game, onRematch: rematch, onHome: { path = []; store.finished = nil })
        }
        .onChange(of: path) { store.toast = nil }
    }

    private func rematch(_ id: GameID) {
        guard let setup = store.lastSetups[id.rawValue] else { return }
        store.start(id, setup)
        tab = 0
        if path != [id] { path = [id] }
    }
}

/// Setup when there is no open game, otherwise the game itself. The screen stays on while a game is open.
struct GameScreen: View {
    @Environment(GameStore.self) private var store
    let game: GameID

    var body: some View {
        Group {
            if store.isActive(game) {
                switch game {
                case .burraco: BurracoView()
                case .scopa: ScopaView()
                case .briscola: BriscolaView()
                case .bisca: BiscaView()
                case .ciccopaolo: CiccopaoloView()
                case .scala: ScalaQuarantaView()
                case .standard: GameView()
                }
            } else if store.finished == nil {
                GameSetupView(game: game)
            } else {
                SV.Palette.canvas.ignoresSafeArea()
            }
        }
        .background(SV.Palette.canvas)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if store.isActive(game) { ToolbarItem(placement: .principal) { SKGameIcon(game: game, size: 32) } } }
        .toolbar(.hidden, for: .tabBar)
        .onAppear { keepAwake(store.isActive(game)) }
        .onChange(of: store.isActive(game)) { _, open in keepAwake(open) }
        .onDisappear { keepAwake(false) }
    }

    private func keepAwake(_ on: Bool) { UIApplication.shared.isIdleTimerDisabled = on }
}
