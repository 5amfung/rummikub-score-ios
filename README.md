# Tile Score

Keep score and time turns for four people playing Rummikub at the same table. The app runs on iPhone with iOS 27.2 or later. On iPhone Duo, place the lower half flat on the table and face the upper half toward the players.

## Run locally

Open `rummikub-score-ios.xcodeproj` in Xcode 27.3 and run the `rummikub-score-ios` scheme on an iPhone simulator. The app has no package dependencies. The Swift package runs the model tests on macOS.

```sh
swift test
xcodebuild -scheme rummikub-score-ios -destination 'generic/platform=iOS Simulator' build
```

## Play a game

1. In Game History, choose New Game and enter four names. Creating a game finishes the current one.
2. Tap Start to begin a minute. Use the timer icon to set any whole number of seconds from 30 up. The timer warns at 15, beeps at five through one and buzzes at zero. Reset prepares the next turn.
3. Choose End Round, tap the winner and add each other player's tiles. The +30 key also counts a joker. Backspace removes a whole tap. To change the winner, tap the crown.
4. Check the four signed scores. Save Round updates the totals. Resume Round discards the draft and restores the time held when scoring began.
5. Use Round History to correct any saved round. A saved subtotal starts as one entry, so Clear or Backspace removes it before you re-enter the tiles.
6. End Game shows the standings. Players with the same positive score share a medal. Continue Game keeps the existing rounds and makes that game active again.

The app saves games, rounds and turn length in a local file in Application Support. Only saved rounds count. A failed write leaves the draft open. Switching away from the app or leaving tabletop mode pauses a running timer. Relaunching starts at Game History.

If the app finds damaged history, try opening it again. To keep a backup and start with an empty history, choose Back Up and Start Fresh and confirm. The original file stays in Application Support under a unique name beginning with `games-backup-`. This option only appears for a file the app can read but cannot decode or validate.
