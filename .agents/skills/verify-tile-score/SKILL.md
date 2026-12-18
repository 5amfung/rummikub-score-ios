---
name: verify-tile-score
description: "Build, launch, drive, inspect, and verify the Tile Score iOS and iPadOS app in an iOS Simulator using T3 device tools and agent-device. Use this skill when proving UI behavior, turn timing, round scoring, round editing, standings, persistence, or damaged-history recovery."
---

# Verify Tile Score

Tile Score is a native SwiftUI app for iPhone, iPad, and iPhone Duo running iOS or iPadOS 27.2 or later. Its production bundle identifier is `co.sfng.tilescore`, and it stores games locally in `Library/Application Support/games.json` with no network or login requirement. The repository also includes unit tests for the scoring, timer, storage, and layout models via `make test`.

Each verification run builds and installs Tile Score under a unique bundle identifier (`co.sfng.tilescore.verify.<run-id>`). That bundle identifier gives every run an empty `Application Support` container and leaves the user's `co.sfng.tilescore` data untouched.

An iOS Simulator displays one foreground app at a time. Never run two verification sessions against the same simulator UDID simultaneously. Run concurrent verifications on separate booted simulators instead (for example, iPhone 18 Pro and iPad Pro). The helper script enforces a per-simulator lock under `/tmp/tile-score-verify-locks/` and refuses to claim a simulator that already holds an active verification build.

## Launch

1. Call `device_list` to find a booted iOS Simulator running iOS 27.2 or later (`iPhone 18 Pro`, `iPad Pro 13-inch (M5)`, or `iPhone Duo`). Confirm no other session in `open` is already driving that simulator. If no compatible simulator is booted, boot one in Xcode's Device Hub or call `device_open` on a compatible iOS 27.2+ simulator.
2. Call `device_open` with the chosen `hostId` and `deviceId` (the simulator UDID). Save the returned `agent-device` executable path as `AGENT_DEVICE`, and save `deviceId` as `UDID`.
3. Build and install an isolated verification instance from the repository root:

```sh
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh prepare --udid "$UDID"
```

4. Load the run manifest printed as `RUN_DIR` so `RUN_ID`, `BUNDLE_ID`, `RUN_DIR`, `EVIDENCE_DIR`, and `UDID` are set in your shell:

```sh
source "$RUN_DIR/run.env"
```

5. Launch the isolated app through the device-bound `agent-device` command:

```sh
"$AGENT_DEVICE" open "$BUNDLE_ID"
```

6. Confirm the app is ready. On a fresh install, check that no game cards appear. The initial snapshot includes `[text] "Ready for a game?"`, `[button] "New Game"`, and `[link] "Privacy Policy"`. If `open` reports `initialSnapshotError`, run `"$AGENT_DEVICE" wait 'role=button label="New Game"' 10000` and `"$AGENT_DEVICE" snapshot -i`.

Follow [Cleanup](#cleanup) when the run ends, including when you cannot recover from a failure.

## Doctor

Run this read-only check before each feature, after each relaunch, and after a failed action. If the app is stuck, relaunch it and check again before continuing.

```sh
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh doctor --run-dir "$RUN_DIR" --agent-device "$AGENT_DEVICE"
```

Check these five results without changing app state.

- The target simulator UDID is booted and runs iOS 27.2 or later.
- The isolated bundle identifier (`co.sfng.tilescore.verify.<run-id>`) is installed on that simulator.
- The installed app's `Info.plist`, `Tile Score` binary, and `Tile Score.debug.dylib` match the SHA-256 fingerprint of the build created by `prepare`.
- `agent-device appstate --json` reports `runningForeground` for `$BUNDLE_ID` on `$UDID`.
- The `STORE` line reports whether `games.json` exists, whether its JSON parses, and how many backups exist. Compare it with the expected state. `valid` does not check game rules.

If `doctor` fails, stop and fix the reported mismatch before driving any UI steps.

## Drive

Read the maintained feature map in [features/README.md](features/README.md) before driving a journey. Follow the matching feature file as your literal recipe.

Drive every launch, relaunch, tap, text entry, wait, assertion, screenshot, recording, orientation change, and fold pose change through `"$AGENT_DEVICE"`. Never drive UI actions or capture screenshots with `xcrun simctl`, `idb`, or `ssh`. Call `device_screenshot` when you need to look at the simulator screen directly.

Use these verified selectors and interaction rules for Tile Score:

- **Prefer role and label selectors over bare labels or coordinates.** On the score entry screen, both the player button and the subtotal header carry the player name, and both the tap tape and keypad carry tile numbers. Always write `role=button label="Bo"` and `role=button label="30"`, never bare `label="Bo"` or `label="30"`.
- **Match setup name fields by placeholder value and advance past the iPhone keyboard with `keyboard enter`.** Empty fields match `role=text-field value="Player 1"` through `role=text-field value="Player 4"`. Once filled, a field's `value` becomes the entered name. On iPhone with the software keyboard visible, the keyboard covers `Player 4` while editing `Player 3`. Run `"$AGENT_DEVICE" keyboard enter` after filling `Player 3` to advance focus and scroll `Player 4` above the keyboard, fill `Player 4`, and run `"$AGENT_DEVICE" keyboard enter` again to dismiss the keyboard before editing `Turn duration`.
- **Dismiss the number pad before tapping Start Game on iPhone.** The turn duration input matches `label="Turn duration in seconds"`. Filling it opens the iOS number pad, which covers `Start Game` on iPhone. Press `role=button label="Done"` with `--settle` before pressing `role=button label="Start Game"`.
- **Omit `--settle` when starting or resuming the countdown.** The Play screen ticks every second while running. Press `role=button label="Start"` (or `Resume`) without `--settle`, wait with `"$AGENT_DEVICE" wait 2200`, and press `role=button label="Pause"` with `--settle` to observe a stable paused time.
- **Match exact Unicode punctuation in assertions.** Negative points use Unicode minus `−` (U+2212), not ASCII hyphen (`"Ana, −10"`). Recovery and timer strings use curly apostrophe `’` (U+2019) and ellipsis `…` (U+2026): `"Can’t open history"`, `"Back Up and Start Fresh…"`, and `"Time’s up"`.
- **Match Game History cards by score summary value.** Card labels include the formatted timestamp (`"Finished, <date>"` or `"In progress, <date>"`). Use `role=button value="1 round, Ana −10, Bo −20, Cy −30, Dee +60"` for a unique score summary. When two cards share scores, identify the intended game by date and status and press its current `@eN` ref from `snapshot -i`.
- **Reveal Delete on a game or round.** Run `"$AGENT_DEVICE" snapshot --json` and find the target button’s `rect` in `data.nodes`. Use the card’s midpoint in screen points for the swipe height. Swipe left, then repeat `snapshot --json`. Find the node with `kind` set to `text` and `label` set to `Delete`. Press the center of its `rect` below the trash icon. The icon can cover the button’s center and block `role=button label="Delete"`. Check the alert against the intended card before confirming. The coordinates in each recipe are examples for an iPhone 18 Pro in portrait. Recalculate them after scrolling or changing layouts.
- **Wait for the deleted row to disappear.** After confirming deletion, `--settle` can report the alert closed while the old card is still visible. Use `wait absent` with the original card’s unique selector. Save a fresh snapshot and screenshot before leaving the list or relaunching.
- **Re-snapshot after iPhone Duo fold or orientation changes.** Change Duo poses with `"$AGENT_DEVICE" fold closed`, `half-open`, or `open`, and change rotation with `"$AGENT_DEVICE" orientation portrait` or `landscape-left`. Switching between the outer and inner panels invalidates all refs and coordinates. Closed Duo displays `"Open your Duo"`, and landscape unfolded Duo displays `"Rotate your Duo"`.

Reuse a saved game when it meets the next recipe’s preconditions. When you need an empty store, clear the isolated game files and relaunch. Run `doctor` again before the next drive.

```sh
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh reset-store --run-dir "$RUN_DIR"
"$AGENT_DEVICE" open "$BUNDLE_ID" --relaunch
```

## Evidence

Save every proof artifact under `$EVIDENCE_DIR/<feature>/` (default `/tmp/tile-score-verify-evidence/<run-id>/<feature>/`). Keep `$EVIDENCE_DIR` outside `$RUN_DIR` so cleanup never removes proof artifacts.

Follow these proof standards for every verified feature:

- **Create the evidence folder first.** For example, run `mkdir -p "$EVIDENCE_DIR/turn-timer"` before redirecting a snapshot. Use the matching feature ID for each journey.
- **Use the real user path.** Trigger state transitions through visible controls in `agent-device`. Only use `seed-damaged` for damaged-history recovery, where a corrupt file on disk is the real external failure boundary.
- **Capture both the action and the resulting state.** Record `--settle` diffs or pre-action snapshots alongside post-action accessibility snapshots (`"$AGENT_DEVICE" snapshot > "$EVIDENCE_DIR/<feature>/<step>.snapshot.txt"`) and PNG screenshots (`"$AGENT_DEVICE" screenshot "$EVIDENCE_DIR/<feature>/<step>.png"`).
- **Verify on-disk side effects alongside visible UI.** After creating, updating, or deleting a game or round, or backing up damaged history, run `inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/<feature>/<step>.store.json"` and assert the persisted JSON or backup file contents.
- **Run model tests when checking scoring, timer, storage, or layout logic.** Run `make test` and save its output to `$EVIDENCE_DIR/swift-test.log` when verifying logic covered by unit tests alongside the simulator journey.
- **Never weaken a failing journey.** If a required precondition is missing or an entry point fails, record the failure and add the unmet precondition to that feature's `Gotchas` section.

## Cleanup

Run both cleanup steps after every run, including failed runs, so simulators are never left locked or cluttered with leftover verification apps:

1. Close the `agent-device` session for your isolated bundle identifier without shutting down a pre-booted simulator:

```sh
"$AGENT_DEVICE" close "$BUNDLE_ID"
```

2. Uninstall only `$BUNDLE_ID`, release the simulator lock, and delete the scratch build directory `$RUN_DIR`:

```sh
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh cleanup --run-dir "$RUN_DIR"
```

Never kill simulator processes by name (`killall Simulator`), never uninstall `co.sfng.tilescore`, and never delete `$EVIDENCE_DIR`. After cleanup finishes, confirm your proof files still exist under `$EVIDENCE_DIR`.

## Helpers

All build, health, storage inspection, fixture, and teardown operations ship in one executable script: `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh`.

```sh
# Build and install an isolated co.sfng.tilescore.verify.<run-id> app on a booted simulator.
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh prepare \
	--udid "$UDID" \
	[--run-id "<custom-id>"] \
	[--evidence-dir "/tmp/tile-score-verify-evidence/<custom-id>"]

# Read-only verification of simulator, installed binary fingerprint, foreground app, and store state.
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh doctor \
	--run-dir "$RUN_DIR" \
	--agent-device "$AGENT_DEVICE"

# Dump Application Support/games.json and games-backup-*.json as structured JSON.
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store \
	--run-dir "$RUN_DIR" \
	--out "$EVIDENCE_DIR/<feature>/store.json"

# Seed a damaged games.json inside the isolated bundle container (invalid-json or invalid-round).
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh seed-damaged \
	--run-dir "$RUN_DIR" \
	--kind invalid-json

# Remove games.json and games-backup-*.json inside the isolated container between features.
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh reset-store \
	--run-dir "$RUN_DIR"

# Uninstall the isolated bundle ID, release the simulator lock, and delete $RUN_DIR while keeping $EVIDENCE_DIR.
.agents/skills/verify-tile-score/scripts/verify-tile-score.sh cleanup \
	--run-dir "$RUN_DIR"
```
