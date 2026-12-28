# ScoreKeeper iOS: how the screens are built

SwiftUI, iOS 17, Swift 6. Interface text in Italian, sentence case, no emoji, no exclamation marks.

- **Colours and type** only from `SoftVitals.swift` (`SV.Palette`, `.svText(...)`, `.svCard(tone)`), `Color.scorePositive/.scoreNegative`, `SKColors`. Light and dark must both read well: never `.preferredColorScheme`, `.white`, `.black` or a hand-written colour. No text under 14pt: do not use `.caption` or `.overline`.
- **Tones**: `.mint` leading or winner, `.peach` needs attention, `.sky` in progress, `.rose` eliminated or penalty. One aura per card, at most half of the visible cards.
- **Shared pieces** in `GameUI.swift`: `SKSegmented`, `SKStepper`, `SKNumberField`, `SKActionBar`, `SKScoreCard`, `SKGameMenu`. Buttons: `.svPrimaryBlock` (one per view), `.svSecondary`. Touch targets at least 44pt.
- **Not in a game view any more**: setup (GameSetupView), winner celebration (SKGameEndView), exit and reset alerts (SKGameMenu), player selection. `GameScreen` shows the game view only while its game is open, so the view reads `store.<x>Game` and nothing else.
- **Every change** to a game goes through `store.perform("Mano salvata") { store.saveXRound(...) }`: this gives the undo message. Deleting a round needs no confirmation. The store archives a finished game by itself and the final ranking appears on its own.
- A game screen: `ScrollView` with title (`.greetingSm`) and one-line subtitle, score cards, rounds newest first; `.safeAreaInset(edge: .bottom) { SKActionBar { Button("Segna mano N") … } }`; `.toolbar { ToolbarItem(placement: .topBarTrailing) { SKGameMenu(game: .x, reset: { store.resetX() }) } }`; background `SV.Palette.canvas`.
- Point entry is a sheet: `NavigationStack` with "Chiudi", content that fits an iPhone 17 without scrolling in the common case, live totals and the save button in an `SKActionBar`.
- Tap a round for its details, with Modifica and Elimina.
