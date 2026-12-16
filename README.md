# Tile Score

Keep score and time turns for four people playing Rummikub at the same table. The app runs on iPhone with iOS 27.2 or later. On iPhone Duo, place the lower half flat on the table and face the upper half toward the players.

## Run locally

Open `rummikub-score-ios.xcodeproj` in Xcode 27.3 and run the `rummikub-score-ios` scheme on an iPhone simulator. The app has no package dependencies. The Swift package runs the model tests on macOS.

```sh
swift test
xcodebuild -scheme rummikub-score-ios -destination 'generic/platform=iOS Simulator' build
```

## Play a game

1. In **Game History**, choose **New Game** and enter four names. Each new game defaults to 60 seconds per turn. To change it, enter a whole number of at least 30 seconds in **Turn duration**. Tap **Start Game** to finish the current game and save the new one.
2. Tap **Start** to begin a turn. **Reset** prepares the next turn. The timer warns at 15, beeps at five through one, and buzzes at zero.
3. Tap **End Round**. The first player is selected. Enter the three losing players' tiles in any order. Each number adds that many points to the selected player's penalty. **Backspace** removes the last tap.
4. Leave the winner blank. Once three players have penalties, the fourth gets a crown and the sum of their points. If all four have penalties, select the winner and tap **Clear**.
5. Check the four signed scores. **Save Round** updates the totals. **Resume Round** discards the draft and restores the time held when scoring began.
6. Use **Round History** to correct a saved round. Each saved penalty starts as one entry. To change the winner, enter the former winner's tiles and clear the new winner's penalty.
7. **End Game** shows the standings. Players with the same positive score share a medal. **Continue Game** restores that game's rounds and turn duration.

The app saves games, rounds and turn length in a local file in Application Support. Only saved rounds count. A failed write leaves the draft open. Switching away from the app or leaving tabletop mode pauses a running timer. Relaunching starts at Game History.

If the app finds damaged history, try opening it again. To keep a backup and start with an empty history, choose Back Up and Start Fresh and confirm. The original file stays in Application Support under a unique name beginning with `games-backup-`. This option only appears for a file the app can read but cannot decode or validate.
