# New game and setup

New game setup lets players enter four names, choose a turn duration of at least 30 seconds, and start a game that saves locally. Shorter durations show an error.

## Sub-features

- `setup-open` opens the New Game form from Game History with default 60-second turn duration and a disabled Start Game button.
- `setup-validate-duration` rejects values below 30 seconds with an inline message and disables Start Game.
- `setup-start` trims names, saves the new game to `games.json`, sets it active, and opens Round 1.
- `setup-active-warning` warns on Setup when another game is already in progress and resets the duration field to 60 seconds.
- `setup-cancel` returns to Game History without modifying saved games.

## How to get to it (user POV)

- Tap **New Game** at the bottom of **Game History**.
- From an active game on **Play**, tap **Games** to return to **Game History**, then tap **New Game**.

## Driving it with agent-device

Preconditions:

- Baseline `prepare`, `open "$BUNDLE_ID"`, and `doctor --run-dir "$RUN_DIR" --agent-device "$AGENT_DEVICE"` have passed.
- The isolated store is empty and **Game History** shows `Ready for a game?`.

- **Open setup.** Tap **New Game**. Run `"$AGENT_DEVICE" press 'role=button label="New Game"' --settle`. The screen shows `New Game`, fields `Player 1` through `Player 4`, a duration field with value `60`, and `[button] "Start Game" [disabled]`.
- **Choose the field selectors.** Run `"$AGENT_DEVICE" snapshot -i`. If the name fields show `[placeholder:"Player 1"]` as on Duo, use the matching field ref in each fill command below. For example, run `"$AGENT_DEVICE" fill @e9 "Ana" --settle` only if `@e9` is Player 1. Refresh the refs before each fill because the keyboard can change them. Use the duration field’s current ref if its label is missing.
- **Enter player names.** Fill seats 1 through 3, press `keyboard enter` so the form scrolls `Player 4` above the iPhone software keyboard, fill seat 4, and press `keyboard enter` again to dismiss the keyboard. Run `"$AGENT_DEVICE" fill 'role=text-field value="Player 1"' "Ana" --settle`, `"$AGENT_DEVICE" fill 'role=text-field value="Player 2"' "Bo" --settle`, `"$AGENT_DEVICE" fill 'role=text-field value="Player 3"' "Cy" --settle`, `"$AGENT_DEVICE" keyboard enter`, `"$AGENT_DEVICE" fill 'role=text-field value="Player 4"' "Dee" --settle`, and `"$AGENT_DEVICE" keyboard enter`. After the fourth name and keyboard dismissal, `Turn duration` (`60`) is visible and `[button] "Start Game"` is enabled.
- **Reject short duration.** Enter `29` seconds. Run `"$AGENT_DEVICE" fill 'label="Turn duration in seconds"' "29" --settle`. The inline message `Enter 30 or more whole seconds.` appears, `[button] "Done"` appears next to the duration field, and `[button] "Start Game"` returns to `[disabled]`.
- **Enter valid duration and dismiss keyboard.** Set `45` seconds and dismiss the number pad. Run `"$AGENT_DEVICE" fill 'label="Turn duration in seconds"' "45" --settle` followed by `"$AGENT_DEVICE" press 'role=button label="Done"' --settle`. The error text disappears, the keyboard closes, and `[button] "Start Game"` is enabled and uncovered.
- **Start game.** Tap **Start Game**. Run `"$AGENT_DEVICE" press 'role=button label="Start Game"' --settle`. The **Play** screen appears showing `Round 1`, `Ana, 0`, `Bo, 0`, `Cy, 0`, `Dee, 0`, and `Ready, 45 seconds`.
- **Confirm persistence.** Inspect the container store. Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/new-game-and-setup/after-start.store.json"`. The output has `gamesJsonValid: true`, one game with `seconds: 45`, names `Ana`, `Bo`, `Cy`, `Dee`, and `activeID` set to that game's `id`.
- **Check active-game warning and cancel.** Return to **Game History** and reopen **New Game**. Run `"$AGENT_DEVICE" press 'role=button label="Games"' --settle` and `"$AGENT_DEVICE" press 'role=button label="New Game"' --settle`. The screen shows `Starting a new game finishes your current game.` and `Turn duration in seconds` defaults back to `60`. Tap **Game History** (`"$AGENT_DEVICE" press 'role=button label="Game History"' --settle`) and confirm the same `In progress` card remains. Repeat `inspect-store` with `--out "$EVIDENCE_DIR/new-game-and-setup/cancelled.store.json"` and compare it with `after-start.store.json`. The archive should be unchanged.
- **Proof.** Capture the Play state and Game History state. Run `"$AGENT_DEVICE" snapshot > "$EVIDENCE_DIR/new-game-and-setup/history.snapshot.txt"` and `"$AGENT_DEVICE" screenshot "$EVIDENCE_DIR/new-game-and-setup/history.png"` (plus a snapshot and screenshot right after starting the game).

## Gotchas

- On iPhone with the software keyboard shown, `Player 4` sits behind the keyboard while `Player 3` has focus. Calling `fill` directly on `Player 4` fails with `TEXT_ENTRY_MISMATCH`. Run `"$AGENT_DEVICE" keyboard enter` after `Player 3` so the form moves focus to `Player 4` and scrolls it into view, then run `"$AGENT_DEVICE" keyboard enter` again after `Player 4` to dismiss the keyboard.
- On Duo and iPad, `fill` can report `no usable keyboard HID service` when clearing the duration. Check the current value before typing. On iPad, tap near the right edge of the field to put the cursor after the digits. Run `"$AGENT_DEVICE" snapshot --json` to locate the number pad’s Delete and digit keys. Set `X` and `Y` to each key’s center and run `"$AGENT_DEVICE" press "$X" "$Y" --settle`. Check that Delete cleared the old digits before entering the new duration. If a popover covers **Done**, tap outside the popover and take a fresh snapshot. Confirm the exact duration before starting.
- Editing `Turn duration in seconds` opens the iOS number pad, which covers **Start Game** on iPhone. Pressing `role=button label="Start Game"` without first pressing `role=button label="Done"` fails with a keyboard occlusion error.
- When the snapshot shows names as values, empty player fields match `role=text-field value="Player 1"` through `"Player 4"`. Once filled, their `value` becomes the typed name, so `value="Player 1"` no longer matches.
- Blank or whitespace-only player names keep **Start Game** disabled even when the duration is valid.
- On iPhone Duo tabletop mode, the player fields sit in the upper panel and **Start Game** sits in the lower panel. Always re-snapshot if you fold or rotate the device.
