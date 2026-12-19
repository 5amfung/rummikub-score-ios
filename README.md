# Tile Score

Keep score and time turns for four people playing Rummikub at the same table. The app runs on iPhone and iPad with iOS or iPadOS 27.2 or later.

On iPad, the scoreboard and countdown sit above the controls. Smaller windows use the compact layout. You can resize the window or rotate the iPad while entering a round.

On iPhone Duo, open the inner screen in portrait with the fold running across the screen. Play flat or rest the lower half on the table and tilt the countdown toward the players. The scores stay above the fold and the controls stay below it. You can switch between these positions during a turn or while editing a round.

## Run locally

With Xcode 27.3 and an iPhone or iPad simulator running iOS or iPadOS 27.2 or later, run this command from the repository root.

```sh
make run
```

Enter the number of the simulator you want to use. `make run` builds, installs, and launches the app.

Both `make simulators` and `make run` list running iPhone and iPad simulators that meet the app’s minimum OS version. If the list is empty, start a simulator in Xcode’s **Device Hub** and try again.

| Command | What it does |
| --- | --- |
| `make simulators` | List available compatible simulators and their short device IDs. |
| `make build` | Build the Debug app for iOS Simulator. |
| `make run` | Choose a simulator, then build, install, and launch the app. |
| `make test` | Run the Swift package’s model tests on macOS. |
| `make clean` | Remove Xcode and Swift package build products. |
| `make help` or `make` | Show the available commands. |

To run directly in Xcode, open `Tile Score.xcodeproj` and run the `Tile Score` scheme on an iPhone or iPad simulator. The app has no package dependencies.

## Release to the App Store

Ordinary merges to `main` run tests and update the Release Please PR when there are releasable changes. Complete the [release setup](AppStore/release.md) before merging the first release PR.

Merging the release PR signs the app and uploads it to TestFlight. After processing, the workflow checks App Store Connect before submitting the build for App Review and requesting automatic release after approval.

If another iOS version is waiting for review or in review, the workflow skips submission and does not retry automatically. [Submit the build manually](AppStore/release.md#submit-an-uploaded-build-without-rebuilding) later using the tag and build number in the job summary.

## Play a game

The screen stays awake while the active game is visible, even between turns, during scoring, and in **Round History**.

1. In **Game History**, choose **New Game** and enter four names. Each new game defaults to 60 seconds per turn. To change it, enter a whole number of at least 30 seconds in **Turn duration**. Tap **Start Game** to finish the current game and save the new one.
2. Tap **Start** to begin a turn. **Reset** prepares the next turn. The timer warns at 15, beeps at five through one, and sounds one short alarm burst at zero. **Start** and **Reset** both silence the alarm.
3. Tap **End Round** to pause the timer and open the keypad. The first player is selected. Choose players to the left of the keypad on Duo and large iPad windows, or above it in the compact layout. Enter the three losing players' tiles in any order. Each number adds that many points to the selected player's penalty. **Backspace** removes the last tap. **Clear** removes all entries for that player.
4. Leave the winner blank. Once three players have penalties, the fourth gets a crown and the sum of their points. If all four have penalties, select the winner and tap **Clear**.
5. Check the four signed scores. **Save Round** updates the totals. **Resume Round** discards the draft and restores the time held when scoring began.
6. In **Round History**, tap anywhere on a round to correct it. Each saved penalty starts as one entry. To change the winner, enter the former winner's tiles and clear the new winner's penalty.
7. **End Game** shows the standings. Players with the same positive score share a medal. **Continue Game** restores that game's rounds and turn duration.

The app saves games, rounds and turn length in a local file in Application Support. Only saved rounds count. A failed write leaves the draft open. Switching away from the app, closing your Duo, or turning it sideways pauses a running timer. Relaunching starts at Game History.

If the app finds damaged history, try opening it again. To keep a backup and start with an empty history, choose Back Up and Start Fresh and confirm. The original file stays in Application Support under a unique name beginning with `games-backup-`. This option only appears for a file the app can read but cannot decode or validate.
