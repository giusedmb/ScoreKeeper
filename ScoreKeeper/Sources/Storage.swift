import Foundation
import Observation
import Combine

@Observable
public class GameStore {
    // Persistent state
    public var players: [Player] = []
    public var gamesHistory: [Game] = []
    public var currentGame: Game?
    public var biscaGame: BiscaGame? = nil
    public var ciccopaoloGame: CiccopaoloGame? = nil
    public var scopaGame: ScopaGame? = nil
    public var briscolaGame: BriscolaGame? = nil
    public var scalaQuarantaGame: ScalaQuarantaGame? = nil
    public var burracoGame: BurracoGame? = nil
    
    /// Last players and options used in each game, to preselect them and to offer the rematch
    public var lastSetups: [String: GameSetup] = [:]
    /// Game that has just ended: the root view shows its ranking
    public var finished: Game? = nil
    /// Message with "Annulla" shown after a change
    public var toast: StoreToast? = nil
    private var undoSnapshot: Snapshot? = nil
    
    // UI temporary state for the active/current round
    public var activeRoundScores: [UUID: Int] = [:]
    public var activeRoundWinnerId: UUID? = nil
    
    // File URLs
    private var playersURL: URL {
        directory
            .appendingPathComponent("players.json")
    }
    
    private var historyURL: URL {
        directory
            .appendingPathComponent("history.json")
    }
    
    private var currentGameURL: URL {
        directory
            .appendingPathComponent("current_game.json")
    }
    
    private var biscaGameURL: URL {
        directory
            .appendingPathComponent("bisca_game.json")
    }
    
    private var ciccopaoloGameURL: URL {
        directory
            .appendingPathComponent("ciccopaolo_game.json")
    }
    
    private var scopaGameURL: URL {
        directory
            .appendingPathComponent("scopa_game.json")
    }
    
    private var briscolaGameURL: URL {
        directory
            .appendingPathComponent("briscola_game.json")
    }
    
    private var scalaQuarantaGameURL: URL {
        directory
            .appendingPathComponent("scala_quaranta_game.json")
    }
    
    private var burracoGameURL: URL {
        directory
            .appendingPathComponent("burraco_game.json")
    }
    
    private var setupsURL: URL {
        directory
            .appendingPathComponent("setups.json")
    }
    
    private let directory: URL
    
    public init(directory: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]) {
        self.directory = directory
        loadAll()
    }
    
    // MARK: - Persistence Functions
    public func saveAll() {
        saveJSON(players, to: playersURL)
        saveJSON(gamesHistory, to: historyURL)
        saveJSON(currentGame, to: currentGameURL)
        saveJSON(biscaGame, to: biscaGameURL)
        saveJSON(ciccopaoloGame, to: ciccopaoloGameURL)
        saveJSON(scopaGame, to: scopaGameURL)
        saveJSON(briscolaGame, to: briscolaGameURL)
        saveJSON(scalaQuarantaGame, to: scalaQuarantaGameURL)
        saveJSON(burracoGame, to: burracoGameURL)
        saveJSON(lastSetups, to: setupsURL)
    }
    
    public func loadAll() {
        players = loadJSON([Player].self, from: playersURL) ?? []
        gamesHistory = loadJSON([Game].self, from: historyURL) ?? []
        currentGame = loadJSON(Game.self, from: currentGameURL)
        biscaGame = loadJSON(BiscaGame.self, from: biscaGameURL)
        ciccopaoloGame = loadJSON(CiccopaoloGame.self, from: ciccopaoloGameURL)
        scopaGame = loadJSON(ScopaGame.self, from: scopaGameURL)
        briscolaGame = loadJSON(BriscolaGame.self, from: briscolaGameURL)
        scalaQuarantaGame = loadJSON(ScalaQuarantaGame.self, from: scalaQuarantaGameURL)
        burracoGame = loadJSON(BurracoGame.self, from: burracoGameURL)
        lastSetups = loadJSON([String: GameSetup].self, from: setupsURL) ?? [:]
        
        resetActiveRoundState()
    }
    
    private func saveJSON<T: Encodable>(_ data: T, to url: URL) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let encoded = try encoder.encode(data)
            try encoded.write(to: url, options: [.atomic, .completeFileProtection])
        } catch {
            print("Error saving to \(url.lastPathComponent): \(error)")
        }
    }
    
    private func loadJSON<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let data = try Data(contentsOf: url)
            if data.count == 4, let str = String(data: data, encoding: .utf8), str == "null" {
                return nil
            }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(type, from: data)
        } catch {
            print("Error loading from \(url.lastPathComponent): \(error)")
            return nil
        }
    }
    
    // MARK: - Player Actions
    @discardableResult
    public func addPlayer(name: String) -> Player {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return Player(name: "Giocatore") }
        
        if let existing = players.first(where: { $0.name.lowercased() == trimmedName.lowercased() }) {
            return existing
        }
        
        let newPlayer = Player(name: trimmedName)
        players.append(newPlayer)
        saveAll()
        return newPlayer
    }
    
    public func deletePlayer(at offsets: IndexSet) {
        players.remove(atOffsets: offsets)
        saveAll()
    }

    public func deletePlayer(id: UUID) {
        players.removeAll(where: { $0.id == id })
        saveAll()
    }

    public func updatePlayerName(id: UUID, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let index = players.firstIndex(where: { $0.id == id }) {
            players[index].name = trimmed
            saveAll()
        }
    }
    
    // MARK: - Game Management
    public func startNewGame(participantIds: [UUID]) {
        let newGame = Game(participantIds: participantIds, rounds: [], isCompleted: false)
        self.currentGame = newGame
        resetActiveRoundState()
        saveAll()
    }
    
    public func endCurrentGame() { archive(.standard) }
    
    public func cancelCurrentGame() {
        currentGame = nil
        saveAll()
    }
    
    public func resetScores() {
        guard var game = currentGame else { return }
        game.rounds = []
        currentGame = game
        resetActiveRoundState()
        saveAll()
    }
    
    // MARK: - Round Actions
    public func resetActiveRoundState() {
        activeRoundScores = [:]
        activeRoundWinnerId = nil
        
        guard let game = currentGame else { return }
        for id in game.participantIds {
            activeRoundScores[id] = 0
        }
    }
    
    public func updateActiveScore(for participantId: UUID, by value: Int) {
        let current = activeRoundScores[participantId] ?? 0
        activeRoundScores[participantId] = current + value
    }
    
    public func setWinnerForActiveRound(_ winnerId: UUID?) {
        if activeRoundWinnerId == winnerId {
            activeRoundWinnerId = nil
        } else {
            activeRoundWinnerId = winnerId
        }
    }
    
    public func saveActiveRound(note: String? = nil) {
        guard var game = currentGame else { return }
        
        let roundNumber = game.rounds.count + 1
        let newRound = Round(
            roundNumber: roundNumber,
            scores: activeRoundScores,
            winnerId: activeRoundWinnerId,
            note: note
        )
        
        game.rounds.append(newRound)
        currentGame = game
        resetActiveRoundState()
        saveAll()
    }
    
    public func updateRound(_ round: Round) {
        guard let index = currentGame?.rounds.firstIndex(where: { $0.id == round.id }) else { return }
        currentGame?.rounds[index] = round
        saveAll()
    }
    
    public func deleteRound(at offsets: IndexSet) {
        guard var game = currentGame else { return }
        game.rounds.remove(atOffsets: offsets)
        
        for i in 0..<game.rounds.count {
            game.rounds[i].roundNumber = i + 1
        }
        currentGame = game
        saveAll()
    }
    
    // MARK: - Bisca Game Actions
    public func startBiscaGame(maxLives: Int, players: [Player]) {
        let bPlayers = players.map { BiscaPlayer(id: $0.id, name: $0.name, lives: maxLives) }
        self.biscaGame = BiscaGame(maxLives: maxLives, players: bPlayers, isActive: true)
        saveAll()
    }
    
    public func updateBiscaLives(playerId: UUID, by amount: Int) {
        guard var game = biscaGame else { return }
        if let index = game.players.firstIndex(where: { $0.id == playerId }) {
            let oldLives = game.players[index].lives
            let newLives = max(0, oldLives + amount)
            game.players[index].lives = newLives
            self.biscaGame = game
            saveAll()
            
            // Check if there is now exactly one survivor
            let survivors = game.players.filter { !$0.isEliminated }
            if survivors.count == 1 { archive(.bisca) }
        }
    }
    
    public func donateBiscaLife(from donorId: UUID, to recipientId: UUID) {
        guard var game = biscaGame else { return }
        if let donorIndex = game.players.firstIndex(where: { $0.id == donorId }),
           let recipientIndex = game.players.firstIndex(where: { $0.id == recipientId }) {
            
            // Donor must have lives > 0 and recipient must have lives == 0
            guard game.players[donorIndex].lives > 0 else { return }
            guard game.players[recipientIndex].lives == 0 else { return }
            
            game.players[donorIndex].lives -= 1
            game.players[recipientIndex].lives += 1
            self.biscaGame = game
            saveAll()
            
            // Check if there is now exactly one survivor (in case the donor dies and nobody else remains)
            let survivors = game.players.filter { !$0.isEliminated }
            if survivors.count == 1 { archive(.bisca) }
        }
    }
    
    public func endBiscaGame() {
        self.biscaGame = nil
        saveAll()
    }
    
    public func resetBiscaGame() {
        guard var game = biscaGame else { return }
        for i in 0..<game.players.count {
            game.players[i].lives = game.maxLives
        }
        self.biscaGame = game
        saveAll()
    }
    
    // MARK: - Ciccopaolo Game Actions
    public func startCiccopaoloGame(targetScore: Int, matchFormat: CiccopaoloMatchFormat, players: [Player]) {
        let cpPlayers = players.map { CiccopaoloPlayer(id: $0.id, name: $0.name) }
        self.ciccopaoloGame = CiccopaoloGame(
            targetScore: targetScore,
            matchFormat: matchFormat,
            players: cpPlayers,
            isActive: true
        )
        saveAll()
    }
    
    public func saveCiccopaoloRound(
        primieraWinnerId: UUID?,
        settebelloWinnerId: UUID?,
        carteWinnerId: UUID?,
        denariWinnerId: UUID?,
        scopeScores: [UUID: Int],
        extraScores: [UUID: Int],
        coppiaScores: [UUID: Int] = [:],
        menoDiNoveScores: [UUID: Int] = [:],
        ciccopaoloScores: [UUID: Int] = [:],
        primieraDetails: [UUID: [String: Int]]? = nil
    ) {
        guard var game = ciccopaoloGame else { return }
        
        let roundNumber = game.rounds.count + 1
        let newRound = CiccopaoloRound(
            roundNumber: roundNumber,
            primieraWinnerId: primieraWinnerId,
            settebelloWinnerId: settebelloWinnerId,
            carteWinnerId: carteWinnerId,
            denariWinnerId: denariWinnerId,
            scopeScores: scopeScores,
            extraScores: extraScores,
            coppiaScores: coppiaScores,
            menoDiNoveScores: menoDiNoveScores,
            ciccopaoloScores: ciccopaoloScores,
            primieraDetails: primieraDetails
        )
        
        // Add round to rounds array
        game.rounds.append(newRound)
        
        // Update players currentPartitionScore
        for i in 0..<game.players.count {
            let pid = game.players[i].id
            let pts = newRound.pointsForPlayer(id: pid)
            game.players[i].currentPartitionScore += pts
        }
        
        // Check if game (partita) is finished
        let hasPlayerReachedTarget = game.players.contains(where: { $0.currentPartitionScore >= game.targetScore })
        
        if hasPlayerReachedTarget {
            let scores = game.players.map { $0.currentPartitionScore }
            let maxScore = scores.max() ?? 0
            let winners = game.players.filter { $0.currentPartitionScore == maxScore }
            
            if winners.count == 1, let winner = winners.first, maxScore >= game.targetScore {
                if let winnerIdx = game.players.firstIndex(where: { $0.id == winner.id }) {
                    game.players[winnerIdx].gameWins += 1
                    
                    // Archive current rounds into completedGamesRounds
                    game.completedGamesRounds.append(game.rounds)
                    game.rounds = []
                    
                    // Reset partition scores for next game (if any)
                    for j in 0..<game.players.count {
                        game.players[j].currentPartitionScore = 0
                    }
                    
                }
            }
        }
        
        self.ciccopaoloGame = game
        saveAll()
        if game.isMatchFinished { archive(.ciccopaolo) }
    }
    
    public func deleteCiccopaoloRound(at offsets: IndexSet) {
        guard var game = ciccopaoloGame else { return }
        game.rounds.remove(atOffsets: offsets)
        
        // Re-index round numbers
        for i in 0..<game.rounds.count {
            game.rounds[i].roundNumber = i + 1
        }
        
        // Recalculate current partition scores
        for i in 0..<game.players.count {
            let pid = game.players[i].id
            game.players[i].currentPartitionScore = game.rounds.reduce(0) { $0 + $1.pointsForPlayer(id: pid) }
        }
        
        self.ciccopaoloGame = game
        saveAll()
    }
    
    public func updateCiccopaoloRound(updatedRound: CiccopaoloRound) {
        guard var game = ciccopaoloGame else { return }
        if let idx = game.rounds.firstIndex(where: { $0.id == updatedRound.id }) {
            game.rounds[idx] = updatedRound
            
            // Recalculate current partition scores
            for i in 0..<game.players.count {
                let pid = game.players[i].id
                game.players[i].currentPartitionScore = game.rounds.reduce(0) { $0 + $1.pointsForPlayer(id: pid) }
            }
            
            // Check if game (partita) is finished
            let hasPlayerReachedTarget = game.players.contains(where: { $0.currentPartitionScore >= game.targetScore })
            if hasPlayerReachedTarget {
                let scores = game.players.map { $0.currentPartitionScore }
                let maxScore = scores.max() ?? 0
                let winners = game.players.filter { $0.currentPartitionScore == maxScore }
                
                if winners.count == 1, let winner = winners.first, maxScore >= game.targetScore {
                    if let winnerIdx = game.players.firstIndex(where: { $0.id == winner.id }) {
                        game.players[winnerIdx].gameWins += 1
                        
                        // Archive current rounds into completedGamesRounds
                        game.completedGamesRounds.append(game.rounds)
                        game.rounds = []
                        
                        // Reset partition scores
                        for j in 0..<game.players.count {
                            game.players[j].currentPartitionScore = 0
                        }
                        
                    }
                }
            }
            
            self.ciccopaoloGame = game
            saveAll()
        if game.isMatchFinished { archive(.ciccopaolo) }
        }
    }
    
    public func resetCiccopaoloGame() {
        guard var game = ciccopaoloGame else { return }
        for i in 0..<game.players.count {
            game.players[i].gameWins = 0
            game.players[i].currentPartitionScore = 0
        }
        game.rounds = []
        game.completedGamesRounds = []
        self.ciccopaoloGame = game
        saveAll()
    }
    
    public func endCiccopaoloGame() {
        self.ciccopaoloGame = nil
        saveAll()
    }
    
    // MARK: - Ciccopaolo Swap Player Action
    public func swapCiccopaoloPlayers(from index1: Int, to index2: Int) {
        guard var game = ciccopaoloGame else { return }
        guard index1 >= 0 && index1 < game.players.count else { return }
        guard index2 >= 0 && index2 < game.players.count else { return }
        game.players.swapAt(index1, index2)
        self.ciccopaoloGame = game
        saveAll()
    }
    
    // MARK: - Scopa Game Actions
    public func swapScopaPlayers() {
        guard var game = scopaGame, game.players.count == 2 else { return }
        game.players.swapAt(0, 1)
        self.scopaGame = game
        saveAll()
    }
    
    public func startScopaGame(targetScore: Int, players: [Player]) {
        let scPlayers = players.map { ScopaPlayer(id: $0.id, name: $0.name) }
        self.scopaGame = ScopaGame(targetScore: targetScore, players: scPlayers, isActive: true)
        saveAll()
    }
    
    public func saveScopaRound(
        primieraWinnerId: UUID?,
        settebelloWinnerId: UUID?,
        carteWinnerId: UUID?,
        denariWinnerId: UUID?,
        scopeScores: [UUID: Int],
        napolaScores: [UUID: Int],
        primieraDetails: [UUID: [String: Int]]? = nil
    ) {
        guard var game = scopaGame else { return }
        
        let roundNumber = game.rounds.count + 1
        let newRound = ScopaRound(
            roundNumber: roundNumber,
            primieraWinnerId: primieraWinnerId,
            settebelloWinnerId: settebelloWinnerId,
            carteWinnerId: carteWinnerId,
            denariWinnerId: denariWinnerId,
            scopeScores: scopeScores,
            napolaScores: napolaScores,
            primieraDetails: primieraDetails
        )
        
        game.rounds.append(newRound)
        
        // Update player scores
        for i in 0..<game.players.count {
            let pid = game.players[i].id
            game.players[i].currentScore += newRound.pointsForPlayer(id: pid)
        }
        
        
        self.scopaGame = game
        saveAll()
        if game.winner != nil { archive(.scopa) }
    }
    
    public func deleteScopaRound(at offsets: IndexSet) {
        guard var game = scopaGame else { return }
        game.rounds.remove(atOffsets: offsets)
        
        for i in 0..<game.rounds.count {
            game.rounds[i].roundNumber = i + 1
        }
        
        for i in 0..<game.players.count {
            let pid = game.players[i].id
            game.players[i].currentScore = game.rounds.reduce(0) { $0 + $1.pointsForPlayer(id: pid) }
        }
        
        self.scopaGame = game
        saveAll()
    }
    
    public func updateScopaRound(updatedRound: ScopaRound) {
        guard var game = scopaGame else { return }
        if let idx = game.rounds.firstIndex(where: { $0.id == updatedRound.id }) {
            game.rounds[idx] = updatedRound
            
            for i in 0..<game.players.count {
                let pid = game.players[i].id
                game.players[i].currentScore = game.rounds.reduce(0) { $0 + $1.pointsForPlayer(id: pid) }
            }
            
            
            self.scopaGame = game
            saveAll()
        if game.winner != nil { archive(.scopa) }
        }
    }
    
    public func resetScopaGame() {
        guard var game = scopaGame else { return }
        for i in 0..<game.players.count {
            game.players[i].currentScore = 0
        }
        game.rounds = []
        self.scopaGame = game
        saveAll()
    }
    
    public func endScopaGame() {
        self.scopaGame = nil
        saveAll()
    }
    
    // MARK: - Briscola Game Actions
    public func startBriscolaGame(targetWins: Int, players: [Player]) {
        let brPlayers = players.map { BriscolaPlayer(id: $0.id, name: $0.name) }
        self.briscolaGame = BriscolaGame(targetWins: targetWins, players: brPlayers, isActive: true)
        saveAll()
    }
    
    public func saveBriscolaRound(cardScores: [UUID: Int]) {
        guard var game = briscolaGame else { return }
        
        let roundNumber = game.rounds.count + 1
        let newRound = BriscolaRound(roundNumber: roundNumber, cardScores: cardScores)
        
        game.rounds.append(newRound)
        
        if let winnerId = newRound.winnerId {
            for i in 0..<game.players.count {
                if game.players[i].id == winnerId {
                    game.players[i].gameWins += 1
                }
            }
        }
        
        
        self.briscolaGame = game
        saveAll()
        if game.winner != nil { archive(.briscola) }
    }
    
    public func deleteBriscolaRound(at offsets: IndexSet) {
        guard var game = briscolaGame else { return }
        game.rounds.remove(atOffsets: offsets)
        
        for i in 0..<game.rounds.count {
            game.rounds[i].roundNumber = i + 1
        }
        
        for i in 0..<game.players.count {
            game.players[i].gameWins = 0
        }
        
        for round in game.rounds {
            if let winnerId = round.winnerId {
                for i in 0..<game.players.count {
                    if game.players[i].id == winnerId {
                        game.players[i].gameWins += 1
                    }
                }
            }
        }
        
        self.briscolaGame = game
        saveAll()
    }
    
    public func resetBriscolaGame() {
        guard var game = briscolaGame else { return }
        for i in 0..<game.players.count {
            game.players[i].gameWins = 0
        }
        game.rounds = []
        self.briscolaGame = game
        saveAll()
    }
    
    public func endBriscolaGame() {
        self.briscolaGame = nil
        saveAll()
    }
    
    // MARK: - Scala Quaranta Game Actions
    public func startScalaQuarantaGame(targetScore: Int, players: [Player]) {
        let sqPlayers = players.map { ScalaQuarantaPlayer(id: $0.id, name: $0.name) }
        self.scalaQuarantaGame = ScalaQuarantaGame(targetScore: targetScore, players: sqPlayers, isActive: true)
        saveAll()
    }
    
    public func saveScalaQuarantaRound(scores: [UUID: Int], closingPlayerId: UUID?) {
        guard var game = scalaQuarantaGame else { return }
        
        let roundNumber = game.rounds.count + 1
        let newRound = ScalaQuarantaRound(
            roundNumber: roundNumber,
            scores: scores,
            closingPlayerId: closingPlayerId
        )
        
        game.rounds.append(newRound)
        
        // Update players' scores
        for i in 0..<game.players.count {
            let pid = game.players[i].id
            let roundScore = scores[pid] ?? 0
            
            // Only add if not already eliminated
            if !game.players[i].isEliminated {
                game.players[i].currentScore += roundScore
                if game.players[i].currentScore >= game.targetScore {
                    game.players[i].isEliminated = true
                }
            }
        }
        
        
        self.scalaQuarantaGame = game
        saveAll()
        if game.isFinished { archive(.scala) }
    }
    
    public func deleteScalaQuarantaRound(at offsets: IndexSet) {
        guard var game = scalaQuarantaGame, game.canChangeRounds else { return }
        for index in offsets.sorted(by: >) {
            game.rounds.remove(at: index)
            game.reentries = game.reentries?.map { ScalaReentry(playerId: $0.playerId, afterRound: $0.afterRound > index ? $0.afterRound - 1 : $0.afterRound) }
        }
        game.replay()
        scalaQuarantaGame = game
        saveAll()
        if !game.rounds.isEmpty && game.isFinished { archive(.scala) }
    }
    
    public func updateScalaQuarantaRound(updatedRound: ScalaQuarantaRound) {
        guard var game = scalaQuarantaGame, game.canChangeRounds, let index = game.rounds.firstIndex(where: { $0.id == updatedRound.id }) else { return }
        game.rounds[index] = updatedRound
        game.replay()
        scalaQuarantaGame = game
        saveAll()
        if game.isFinished { archive(.scala) }
    }
    
    public func resetScalaQuarantaGame() {
        guard var game = scalaQuarantaGame else { return }
        for i in 0..<game.players.count {
            game.players[i].currentScore = 0
            game.players[i].isEliminated = false
            game.players[i].reentriesCount = 0
        }
        game.rounds = []
        game.reentries = nil
        self.scalaQuarantaGame = game
        saveAll()
    }
    
    public func endScalaQuarantaGame() {
        self.scalaQuarantaGame = nil
        saveAll()
    }
    
    public func reenterPlayer(playerId: UUID) {
        guard var game = scalaQuarantaGame else { return }
        // The player must be eliminated to re-enter
        guard let pIndex = game.players.firstIndex(where: { $0.id == playerId }), game.players[pIndex].isEliminated else { return }
        
        // Find highest score among currently active (not eliminated) players
        let activeScores = game.players.filter { !$0.isEliminated }.map { $0.currentScore }
        
        if let maxActiveScore = activeScores.max() {
            game.players[pIndex].currentScore = maxActiveScore
            game.players[pIndex].isEliminated = false
            let known = game.canChangeRounds
            game.players[pIndex].reentriesCount += 1
            if known { game.reentries = (game.reentries ?? []) + [ScalaReentry(playerId: playerId, afterRound: game.rounds.count)] }
            self.scalaQuarantaGame = game
            saveAll()
        }
    }
    
    // MARK: - Burraco Game Actions
    public func startBurracoGame(targetScore: Int, sides: [[Player]]) {
        burracoGame = BurracoGame(
            targetScore: targetScore,
            sides: sides.map { players in
                BurracoSide(name: players.map(\.name).joined(separator: " e "), playerIds: players.map(\.id))
            }
        )
        saveAll()
    }
    
    /// Called at every tap while a hand is being entered, so it writes only the Burraco file
    public func saveBurracoDraft(_ hand: BurracoHand) {
        burracoGame?.draft = hand
        saveJSON(burracoGame, to: burracoGameURL)
    }
    
    /// Adds a hand, or replaces the one being edited. Returns the round id
    @discardableResult
    public func saveBurracoRound(_ hand: BurracoHand, editing roundId: UUID?) -> UUID? {
        guard var game = burracoGame else { return nil }
        
        var savedHand = hand
        for side in game.sides {
            savedHand.entries[side.id] = hand.entry(for: side)
        }
        
        let savedId: UUID
        if let roundId, let index = game.rounds.firstIndex(where: { $0.id == roundId }) {
            game.rounds[index].hand = savedHand
            savedId = roundId
        } else {
            let round = BurracoRound(hand: savedHand)
            game.rounds.append(round)
            game.draft = nil
            savedId = round.id
        }
        
        burracoGame = game
        saveAll()
        if game.matchWinner != nil { archive(.burraco) }
        return savedId
    }
    
    public func deleteBurracoRound(id: UUID) {
        burracoGame?.rounds.removeAll { $0.id == id }
        saveAll()
    }
    
    public func resetBurracoGame() {
        burracoGame?.rounds = []
        burracoGame?.draft = nil
        saveAll()
    }
    
    public func finishBurracoGame() { archive(.burraco) }
}

// MARK: - Undo, start and end of any game
public struct StoreToast: Equatable {
    public let id = UUID()
    public var message: String
    public var canUndo: Bool
}

extension GameStore {
    fileprivate struct Snapshot {
        var history: [Game], standard: Game?, bisca: BiscaGame?, ciccopaolo: CiccopaoloGame?, scopa: ScopaGame?
        var briscola: BriscolaGame?, scala: ScalaQuarantaGame?, burraco: BurracoGame?
        var roundScores: [UUID: Int], roundWinner: UUID?
    }
    
    /// Runs a change to a game and offers "Annulla". Every change made by the person goes through here.
    public func perform(_ message: String, _ change: () -> Void) {
        undoSnapshot = Snapshot(history: gamesHistory, standard: currentGame, bisca: biscaGame, ciccopaolo: ciccopaoloGame, scopa: scopaGame,
                                briscola: briscolaGame, scala: scalaQuarantaGame, burraco: burracoGame,
                                roundScores: activeRoundScores, roundWinner: activeRoundWinnerId)
        change()
        toast = finished == nil ? StoreToast(message: message, canUndo: true) : nil
    }
    
    public var canUndo: Bool { undoSnapshot != nil }
    
    public func undo() {
        guard let old = undoSnapshot else { return }
        gamesHistory = old.history; currentGame = old.standard; biscaGame = old.bisca; ciccopaoloGame = old.ciccopaolo; scopaGame = old.scopa
        briscolaGame = old.briscola; scalaQuarantaGame = old.scala; burracoGame = old.burraco
        activeRoundScores = old.roundScores; activeRoundWinnerId = old.roundWinner
        undoSnapshot = nil; finished = nil; toast = nil
        saveAll()
    }
    
    public func isActive(_ id: GameID) -> Bool {
        switch id {
        case .burraco: return burracoGame?.isActive == true
        case .scopa: return scopaGame?.isActive == true
        case .briscola: return briscolaGame?.isActive == true
        case .bisca: return biscaGame?.isActive == true
        case .ciccopaolo: return ciccopaoloGame?.isActive == true
        case .scala: return scalaQuarantaGame?.isActive == true
        case .standard: return currentGame != nil
        }
    }
    
    /// A player in an open game cannot be deleted
    public func isPlaying(_ playerId: UUID) -> Bool {
        let ids: [UUID] = (currentGame?.participantIds ?? []) + (biscaGame?.players.map(\.id) ?? []) + (ciccopaoloGame?.players.map(\.id) ?? [])
            + (scopaGame?.players.map(\.id) ?? []) + (briscolaGame?.players.map(\.id) ?? []) + (scalaQuarantaGame?.players.map(\.id) ?? [])
            + (burracoGame?.sides.flatMap(\.playerIds) ?? [])
        return ids.contains(playerId)
    }
    
    public func start(_ id: GameID, _ setup: GameSetup) {
        let chosen = setup.playerIds.compactMap { pid in players.first { $0.id == pid } }
        guard chosen.count >= id.playerRange.lowerBound else { return }
        lastSetups[id.rawValue] = setup
        undoSnapshot = nil; finished = nil; toast = nil
        let target = setup.target ?? id.target?.standard ?? 0
        switch id {
        case .burraco: startBurracoGame(targetScore: target, sides: BurracoPairing.sides(chosen, pairing: Int(setup.option ?? "0") ?? 0))
        case .scopa: startScopaGame(targetScore: target, players: chosen)
        case .briscola: startBriscolaGame(targetWins: target, players: chosen)
        case .bisca: startBiscaGame(maxLives: target, players: chosen)
        case .ciccopaolo: startCiccopaoloGame(targetScore: target, matchFormat: CiccopaoloMatchFormat(rawValue: setup.option ?? "") ?? .bottaSecca, players: chosen)
        case .scala: startScalaQuarantaGame(targetScore: target, players: chosen)
        case .standard: startNewGame(participantIds: chosen.map(\.id))
        }
    }
    
    public func canRematch(_ id: GameID) -> Bool {
        guard !isActive(id), let setup = lastSetups[id.rawValue] else { return false }
        return setup.playerIds.allSatisfy { pid in players.contains { $0.id == pid } }
    }
    
    /// Throws the open game away without writing it in the history
    public func discard(_ id: GameID) {
        switch id {
        case .burraco: burracoGame = nil
        case .scopa: scopaGame = nil
        case .briscola: briscolaGame = nil
        case .bisca: biscaGame = nil
        case .ciccopaolo: ciccopaoloGame = nil
        case .scala: scalaQuarantaGame = nil
        case .standard: currentGame = nil
        }
        undoSnapshot = nil; toast = nil
        saveAll()
    }
    
    /// Closes the open game: ranking, history, and the final screen. Also used by "Termina la partita"
    public func archive(_ id: GameID) {
        var game = Game(isCompleted: true, gameTypeName: id.title)
        var standings: [GameStanding] = []
        /// Highest value first; the winner is whoever is alone at the top
        func rank(_ items: [(name: String, value: Int, score: String)]) -> [GameStanding] {
            let sorted = items.sorted { $0.value > $1.value }
            let best = sorted.first?.value
            let alone = sorted.filter { $0.value == best }.count == 1
            return sorted.map { GameStanding(name: $0.name, score: $0.score, isWinner: alone && $0.value == best) }
        }
        /// Round winner: whoever has the most points, if alone
        func top(_ scores: [UUID: Int]) -> UUID? {
            let best = scores.values.max()
            let winners = scores.filter { $0.value == best }
            return winners.count == 1 ? winners.first?.key : nil
        }
        
        switch id {
        case .burraco:
            guard let g = burracoGame else { return }
            game.participantIds = g.sides.flatMap(\.playerIds)
            game.rounds = g.rounds.enumerated().map { index, round in
                var scores: [UUID: Int] = [:]
                for side in g.sides { for pid in side.playerIds { scores[pid] = round.hand.score(for: side).net } }
                let winner = g.handWinner(round.hand)
                return Round(roundNumber: index + 1, scores: scores, winnerId: winner?.isPair == false ? winner?.playerIds.first : nil,
                             note: "\(winner.map { "Vince \($0.name)" } ?? "Parità") · \(g.closerDescription(round.hand))")
            }
            standings = rank(g.sides.map { ($0.name, g.total(for: $0), g.total(for: $0).plainScore) })
            burracoGame = nil
        case .scopa:
            guard let g = scopaGame else { return }
            game.participantIds = g.players.map(\.id)
            game.rounds = g.rounds.map { r in
                let scores = Dictionary(uniqueKeysWithValues: g.players.map { ($0.id, r.pointsForPlayer(id: $0.id)) })
                return Round(roundNumber: r.roundNumber, scores: scores, winnerId: top(scores))
            }
            standings = rank(g.players.map { ($0.name, $0.currentScore, "\($0.currentScore)") })
            scopaGame = nil
        case .briscola:
            guard let g = briscolaGame else { return }
            game.participantIds = g.players.map(\.id)
            game.rounds = g.rounds.map { Round(roundNumber: $0.roundNumber, scores: $0.cardScores, winnerId: $0.winnerId) }
            standings = rank(g.players.map { ($0.name, $0.gameWins, $0.gameWins == 1 ? "1 mano" : "\($0.gameWins) mani") })
            briscolaGame = nil
        case .bisca:
            guard let g = biscaGame else { return }
            game.participantIds = g.players.map(\.id)
            let lives = Dictionary(uniqueKeysWithValues: g.players.map { ($0.id, $0.lives) })
            game.rounds = [Round(roundNumber: 1, scores: lives, winnerId: top(lives), note: "Vite rimaste")]
            standings = rank(g.players.map { ($0.name, $0.lives, $0.lives == 1 ? "1 vita" : "\($0.lives) vite") })
            biscaGame = nil
        case .ciccopaolo:
            guard let g = ciccopaoloGame else { return }
            game.participantIds = g.players.map(\.id)
            game.rounds = (g.completedGamesRounds + [g.rounds]).flatMap { $0 }.enumerated().map { index, r in
                let scores = Dictionary(uniqueKeysWithValues: g.players.map { ($0.id, r.pointsForPlayer(id: $0.id)) })
                return Round(roundNumber: index + 1, scores: scores, winnerId: top(scores))
            }
            let best3 = g.matchFormat == .meglioDiTre
            let shown = g.rounds.isEmpty ? (g.completedGamesRounds.last ?? []) : g.rounds
            standings = rank(g.players.map { p in
                let points = shown.reduce(0) { $0 + $1.pointsForPlayer(id: p.id) }
                return (p.name, p.gameWins * 10_000 + points, best3 ? (p.gameWins == 1 ? "1 partita" : "\(p.gameWins) partite") : "\(points)")
            })
            ciccopaoloGame = nil
        case .scala:
            guard let g = scalaQuarantaGame else { return }
            game.participantIds = g.players.map(\.id)
            game.rounds = g.rounds.map { Round(roundNumber: $0.roundNumber, scores: $0.scores, winnerId: $0.closingPlayerId, note: $0.closingPlayerId == nil ? nil : "Chiusura") }
            // Lowest score wins, and whoever is still in comes before the eliminated
            standings = rank(g.players.map { ($0.name, -$0.currentScore - ($0.isEliminated ? 100_000 : 0), "\($0.currentScore)") })
            scalaQuarantaGame = nil
        case .standard:
            guard let g = currentGame else { return }
            game.participantIds = g.participantIds
            game.rounds = g.rounds
            standings = rank(g.participantIds.map { pid in
                let wins = g.roundWins(for: pid), total = g.totalScore(for: pid)
                let name = players.first { $0.id == pid }?.name ?? "Sconosciuto"
                return (name, wins * 100_000 + total, wins > 0 ? "\(total.plainScore) pt, \(wins == 1 ? "1 mano vinta" : "\(wins) mani vinte")" : "\(total.plainScore) pt")
            })
            currentGame = nil
        }
        
        toast = nil
        guard !game.rounds.isEmpty else { saveAll(); return }
        game.standings = standings
        gamesHistory.insert(game, at: 0)
        finished = game
        saveAll()
    }
}
