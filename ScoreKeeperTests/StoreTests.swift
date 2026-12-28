import XCTest

final class StoreTests: XCTestCase {
    private var folder: URL!
    private var store: GameStore!
    private var a: Player!, b: Player!, c: Player!, d: Player!

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        store = GameStore(directory: folder)
        a = store.addPlayer(name: "Anna"); b = store.addPlayer(name: "Bea"); c = store.addPlayer(name: "Carlo"); d = store.addPlayer(name: "Dario")
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    private func winner() -> String? { store.finished?.standings?.first(where: \.isWinner)?.name }

    func testScopaEndsUndoesAndSurvivesReload() {
        store.start(.scopa, GameSetup(playerIds: [a.id, b.id], target: 5))
        func round(_ points: Int) {
            store.perform("Mano salvata") {
                store.saveScopaRound(primieraWinnerId: a.id, settebelloWinnerId: nil, carteWinnerId: nil, denariWinnerId: b.id, scopeScores: [a.id: points], napolaScores: [:])
            }
        }
        round(1)
        XCTAssertNotNil(store.toast)
        XCTAssertEqual(GameStore(directory: folder).scopaGame?.players.map(\.currentScore), [2, 1])
        round(4)
        XCTAssertNil(store.scopaGame); XCTAssertEqual(winner(), "Anna"); XCTAssertEqual(store.gamesHistory.count, 1)
        store.undo()
        XCTAssertEqual(store.scopaGame?.players[0].currentScore, 2); XCTAssertTrue(store.gamesHistory.isEmpty); XCTAssertNil(store.finished)
        round(4)
        XCTAssertTrue(store.canRematch(.scopa))
        store.start(.scopa, store.lastSetups["scopa"]!)
        XCTAssertEqual(store.scopaGame?.rounds.count, 0); XCTAssertEqual(store.gamesHistory.count, 1)
    }

    func testScopaTieAtTargetContinues() {
        store.start(.scopa, GameSetup(playerIds: [a.id, b.id], target: 5))
        store.saveScopaRound(primieraWinnerId: nil, settebelloWinnerId: nil, carteWinnerId: nil, denariWinnerId: nil, scopeScores: [a.id: 5, b.id: 5], napolaScores: [:])
        XCTAssertNotNil(store.scopaGame); XCTAssertNil(store.finished)
    }

    func testCiccopaoloBestOfThree() {
        store.start(.ciccopaolo, GameSetup(playerIds: [a.id, b.id], target: 21, option: CiccopaoloMatchFormat.meglioDiTre.rawValue))
        func win(_ p: Player) {
            store.saveCiccopaoloRound(primieraWinnerId: nil, settebelloWinnerId: nil, carteWinnerId: nil, denariWinnerId: nil, scopeScores: [p.id: 21], extraScores: [:], coppiaScores: [:], menoDiNoveScores: [:], ciccopaoloScores: [:], primieraDetails: nil)
        }
        win(a); XCTAssertNil(store.finished); XCTAssertEqual(store.ciccopaoloGame?.players[0].gameWins, 1)
        win(b); XCTAssertNil(store.finished)
        win(b); XCTAssertEqual(winner(), "Bea"); XCTAssertEqual(store.finished?.rounds.count, 3); XCTAssertNil(store.ciccopaoloGame)
    }

    func testScalaReentryAndDelete() {
        store.start(.scala, GameSetup(playerIds: [a.id, b.id, c.id], target: 101))
        func round(_ x: Int, _ y: Int, _ z: Int) { store.saveScalaQuarantaRound(scores: [a.id: x, b.id: y, c.id: z], closingPlayerId: nil) }
        round(0, 60, 20); round(10, 50, 20)
        XCTAssertTrue(store.scalaQuarantaGame!.players[1].isEliminated)
        store.reenterPlayer(playerId: b.id)
        round(5, 10, 0)
        XCTAssertEqual(store.scalaQuarantaGame?.players.map(\.currentScore), [15, 50, 40])
        store.deleteScalaQuarantaRound(at: [2])
        XCTAssertEqual(store.scalaQuarantaGame?.players.map(\.currentScore), [10, 40, 40])
        store.deleteScalaQuarantaRound(at: [0])
        XCTAssertEqual(store.scalaQuarantaGame?.players.map(\.currentScore), [10, 50, 20])
        XCTAssertEqual(store.scalaQuarantaGame?.players[1].reentriesCount, 0)
        round(0, 60, 90)
        XCTAssertEqual(winner(), "Anna"); XCTAssertNil(store.scalaQuarantaGame)
    }

    func testScalaDeletingTheEliminatingRoundDropsTheReentry() {
        store.start(.scala, GameSetup(playerIds: [a.id, b.id, c.id], target: 101))
        func round(_ x: Int, _ y: Int, _ z: Int) { store.saveScalaQuarantaRound(scores: [a.id: x, b.id: y, c.id: z], closingPlayerId: nil) }
        round(0, 60, 20); round(10, 50, 20)
        store.reenterPlayer(playerId: b.id)
        round(5, 10, 0)
        store.deleteScalaQuarantaRound(at: [1])
        XCTAssertEqual(store.scalaQuarantaGame?.players.map(\.currentScore), [5, 70, 20])
        XCTAssertEqual(store.scalaQuarantaGame?.reentries, [])
    }

    func testStandardRoundCanBeCorrected() {
        store.start(.standard, GameSetup(playerIds: [a.id, b.id]))
        store.activeRoundScores = [a.id: 5, b.id: -3]; store.saveActiveRound()
        var round = store.currentGame!.rounds[0]
        round.scores[a.id] = 9
        store.updateRound(round)
        XCTAssertEqual(store.currentGame?.totalScore(for: a.id), 9); XCTAssertEqual(store.currentGame?.rounds.count, 1)
    }

    func testBurracoPairsAndTotals() {
        store.start(.burraco, GameSetup(playerIds: [a.id, b.id, c.id, d.id], target: 505, option: "1"))
        let sides = store.burracoGame!.sides
        XCTAssertEqual(sides.map(\.name), ["Anna e Carlo", "Bea e Dario"])
        var hand = BurracoHand(sides: sides)
        XCTAssertNotNil(hand.problem(sides: sides))
        hand.closer = .side(sides[0].id)
        hand.entries[sides[0].id]!.tablePoints = 220
        XCTAssertNotNil(hand.problem(sides: sides), "closing needs a burraco")
        hand.entries[sides[0].id]!.burrachi[.clean] = 1
        hand.entries[sides[0].id]!.handPoints = 15
        hand.entries[sides[1].id]!.tablePoints = 83
        XCTAssertNotNil(hand.problem(sides: sides), "83 is not a multiple of 5")
        hand.entries[sides[1].id]!.tablePoints = 85
        hand.entries[sides[1].id]!.pozzettoTaken = false
        XCTAssertNil(hand.problem(sides: sides))
        XCTAssertEqual(hand.score(for: sides[0]).net, 220 + 200 + 100 - 15)
        XCTAssertEqual(hand.score(for: sides[1]).net, -15)
        store.perform("Mano salvata") { _ = store.saveBurracoRound(hand, editing: nil) }
        XCTAssertEqual(winner(), "Anna e Carlo")
    }

    func testOldBurracoEntryStillLoads() throws {
        let json = #"{"table":{"counts":{"ace":2}},"hand":{"counts":{}},"burrachi":{"counts":{}},"pozzettoTaken":true}"#
        XCTAssertEqual(try JSONDecoder().decode(BurracoEntry.self, from: Data(json.utf8)).tableTotal, 30)
    }

    func testDiscardAndRunningGameIsNotOverwritten() {
        store.start(.briscola, GameSetup(playerIds: [a.id, b.id], target: 1))
        XCTAssertTrue(store.isPlaying(a.id)); XCTAssertFalse(store.canRematch(.briscola))
        store.discard(.briscola)
        XCTAssertTrue(store.gamesHistory.isEmpty); XCTAssertFalse(store.isPlaying(a.id))
    }

    func testScannedMelds() {
        func kind(_ codes: String) -> BurracoMeldKind? { ScannedMeld(cards: codes.split(separator: " ").map { ScannedCard(String($0)) }).burraco }
        XCTAssertEqual(kind("3H 4H 5H 6H 7H 8H 9H"), .clean)
        XCTAssertEqual(kind("2H 3H 4H 5H 6H 7H 8H"), .clean)
        XCTAssertEqual(kind("3H 4H 5H 6H 7H 8H 2S"), .dirty)
        XCTAssertEqual(kind("3H 4H 5H 6H 7H 8H 9H JK"), .semi)
        XCTAssertEqual(kind("8H 9H 10H J H"), nil)
        XCTAssertEqual(kind("8H 9H 10H JH QH KH AH"), .clean)
        XCTAssertEqual(kind("KH KH KD KD KC KC KS"), .clean)
        XCTAssertEqual(kind("KH KH KD KD KC KC 2S"), .dirty)
        XCTAssertNil(kind("KH KH KD KD KC KC ??"))
        XCTAssertEqual(BurracoScan.impossible([ScannedMeld(cards: ["KH", "KH", "KH"].map(ScannedCard.init))]), ["KH"])
    }

    func testImpossibleMeldsAreNotBurrachi() {
        func meld(_ text: String) -> ScannedMeld { ScannedMeld(cards: text.split(separator: " ").map { ScannedCard(String($0)) }) }
        for text in ["AD KD QD JD 10D 9D 8D", "KH KC KS KS KH 2C", "4H 5H JK 7H", "QD QS JK", "4H 5H ? 9H"] { XCTAssertTrue(meld(text).isLegal, text) }
        for text in ["AD KD QD JD 10D 8D 6D", "4H 5H 7H", "4H 5H 6S", "KH KC QS"] { XCTAssertFalse(meld(text).isLegal, text) }
        XCTAssertEqual(meld("AD KD QD JD 10D 9D 8D").burraco, .clean)
        XCTAssertNil(meld("AD KD QD JD 10D 8D 6D").burraco)
    }

    func testReaderCorrectionsAreShownUntilEdited() throws {
        let json = #"{"melds":[["AD","KD"]],"fixed":[{"meld":0,"card":1,"was":"KH","now":"KD"},{"meld":4,"card":0,"was":"KH","now":"KD"}],"model":"x"}"#
        var melds = BurracoScan.melds(from: try JSONDecoder().decode(BurracoScan.Reply.self, from: Data(json.utf8)))
        XCTAssertEqual(melds[0].cards.map(\.was), [nil, "KH"])
        melds[0].cards[1].code = "KS"
        XCTAssertNil(melds[0].cards[1].was)
        XCTAssertEqual(BurracoScan.melds(from: try JSONDecoder().decode(BurracoScan.Reply.self, from: Data(#"{"melds":[["AD"]]}"#.utf8))).count, 1)
    }
}
