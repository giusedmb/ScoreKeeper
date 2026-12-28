import SwiftUI

struct CiccopaoloView: View {
    @Environment(GameStore.self) private var store

    private let extras = [
        CardTableExtra(key: "coppia", label: "Coppia", value: 3),
        CardTableExtra(key: "meno9", label: "Meno di 9", value: 2),
        CardTableExtra(key: "cicco", label: "Ciccopaolo", value: 8),
        CardTableExtra(key: "altri", label: "Altri punti")
    ]

    var body: some View {
        if let game = store.ciccopaoloGame {
            let series = game.matchFormat == .meglioDiTre
            CardTableScreen(
                game: .ciccopaolo,
                title: "Ciccopaolo",
                subtitle: "\(game.matchFormat.rawValue), si arriva a \(game.targetScore)",
                players: game.players.map {
                    CardTablePlayer(id: $0.id, name: $0.name, score: $0.currentPartitionScore,
                                    note: series ? "Partite vinte \($0.gameWins)" : nil)
                },
                target: game.targetScore,
                rounds: game.rounds.map(draft),
                extras: extras,
                reset: { store.resetCiccopaoloGame() },
                swap: {
                    // Two players swap, three are reversed
                    store.perform("Giocatori invertiti") { store.swapCiccopaoloPlayers(from: 0, to: game.players.count - 1) }
                },
                save: save,
                delete: delete
            )
        }
    }

    private func draft(_ round: CiccopaoloRound) -> CardTableRound {
        CardTableRound(id: round.id, number: round.roundNumber, primiera: round.primieraWinnerId, settebello: round.settebelloWinnerId,
                       carte: round.carteWinnerId, denari: round.denariWinnerId, scope: round.scopeScores,
                       extras: ["coppia": round.coppiaScores, "meno9": round.menoDiNoveScores,
                                "cicco": round.ciccopaoloScores, "altri": round.extraScores],
                       details: round.primieraDetails)
    }

    private func save(_ d: CardTableRound) {
        guard let game = store.ciccopaoloGame else { return }
        let partite = game.completedGamesRounds.count
        if var round = game.rounds.first(where: { $0.id == d.id }) {
            round.primieraWinnerId = d.primiera
            round.settebelloWinnerId = d.settebello
            round.carteWinnerId = d.carte
            round.denariWinnerId = d.denari
            round.scopeScores = d.scope
            round.coppiaScores = d.extras["coppia"] ?? [:]
            round.menoDiNoveScores = d.extras["meno9"] ?? [:]
            round.ciccopaoloScores = d.extras["cicco"] ?? [:]
            round.extraScores = d.extras["altri"] ?? [:]
            round.primieraDetails = d.details
            store.perform("Smazzata modificata") { store.updateCiccopaoloRound(updatedRound: round) }
        } else {
            store.perform("Smazzata salvata") {
                store.saveCiccopaoloRound(primieraWinnerId: d.primiera, settebelloWinnerId: d.settebello, carteWinnerId: d.carte,
                                          denariWinnerId: d.denari, scopeScores: d.scope, extraScores: d.extras["altri"] ?? [:],
                                          coppiaScores: d.extras["coppia"] ?? [:], menoDiNoveScores: d.extras["meno9"] ?? [:],
                                          ciccopaoloScores: d.extras["cicco"] ?? [:], primieraDetails: d.details)
            }
        }
        // A partita just ended and the match goes on: say who took it
        if let after = store.ciccopaoloGame, after.completedGamesRounds.count > partite,
           let winner = after.players.first(where: { now in game.players.contains { $0.id == now.id && $0.gameWins < now.gameWins } }) {
            store.toast?.message = "\(winner.name) vince la partita. \(after.players.map { "\($0.gameWins)" }.joined(separator: " a "))"
        }
    }

    private func delete(_ id: UUID) {
        guard let index = store.ciccopaoloGame?.rounds.firstIndex(where: { $0.id == id }) else { return }
        store.perform("Smazzata eliminata") { store.deleteCiccopaoloRound(at: IndexSet(integer: index)) }
    }
}
