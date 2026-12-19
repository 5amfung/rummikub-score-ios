# Turn timer

The turn timer counts down each player's turn on the Play screen, supports pausing and resetting, preserves remaining time when inspecting rounds or canceling score entry, and resets cleanly when starting a fresh turn.

## Sub-features

- `timer-start-pause` starts the countdown from Ready, decrements seconds while Playing, and switches the primary button from Start to Pause to Resume.
- `timer-reset` returns a paused or running timer to Ready at the game's configured turn duration.
- `timer-pause-on-round-history` pauses a running turn when opening Round History and keeps it paused on return.
- `timer-hold-across-score-cancel` pauses a running turn when opening End Round and restores the held time when Resume Round cancels scoring.
- `timer-expire-and-restart` counts down to `Time’s up` at 0 seconds and offers Start for a new countdown. Reset returns to Ready without counting down.

## How to get to it (user POV)

- Start a new game by tapping **New Game** in **Game History**, entering four players, and tapping **Start Game** to land on **Play**.
- Open an `In progress` game card from **Game History**.
- Tap **Continue Game** from a finished game's **Final Standings** screen.

## Driving it with agent-device

Preconditions:

- Baseline `prepare`, `open "$BUNDLE_ID"`, and `doctor --run-dir "$RUN_DIR" --agent-device "$AGENT_DEVICE"` have passed.
- An active game with a known turn duration (for example, `45` seconds) is open on the **Play** screen showing `Ready, 45 seconds`.

- **Start and pause turn.** Tap **Start** without `--settle`, wait two seconds, and tap **Pause**. Run `"$AGENT_DEVICE" press 'role=button label="Start"'`, `"$AGENT_DEVICE" wait 2200`, and `"$AGENT_DEVICE" press 'role=button label="Pause"' --settle`. The countdown reads `Paused, <N> seconds` with `N` less than `45`, and the primary button changes to `Resume`.
- **Pause when opening Round History.** Resume the timer, wait one second, open **Round History**, and return to **Play**. Run `"$AGENT_DEVICE" press 'role=button label="Resume"'`, `"$AGENT_DEVICE" wait 1200`, `"$AGENT_DEVICE" press 'role=button label="Round History"' --settle`, and `"$AGENT_DEVICE" press 'role=button label="Play"' --settle`. The countdown stays `Paused, <N> seconds` with button `Resume` and does not resume automatically.
- **Hold time across canceled round scoring.** Resume the timer, open **End Round**, tap a tile, and tap **Resume Round**. Run `"$AGENT_DEVICE" press 'role=button label="Resume"'`, `"$AGENT_DEVICE" wait 1200`, `"$AGENT_DEVICE" press 'role=button label="End Round"' --settle`, `"$AGENT_DEVICE" press 'role=button label="10"' --settle`, and `"$AGENT_DEVICE" press 'role=button label="Resume Round"' --settle`. **Play** returns with no round saved, the same round number, and the timer paused at the time held when **End Round** was tapped.
- **Reset timer.** Tap **Reset**. Run `"$AGENT_DEVICE" press 'role=button label="Reset"' --settle`. Check for `Ready, 45 seconds` and the `Start` button. Check the screenshot for `READY` above the countdown, the progress line below it, and the player cards below the line. If the snapshot includes a progress indicator, it should read `100%`.
- **Compact iPhone.** After Reset, run `"$AGENT_DEVICE" settings text-size --json` and save `data.category` as `ORIGINAL_SIZE`. Run `"$AGENT_DEVICE" orientation landscape-left`, then `"$AGENT_DEVICE" snapshot` and `"$AGENT_DEVICE" screenshot "$EVIDENCE_DIR/turn-timer/landscape.png"`. Run `"$AGENT_DEVICE" settings text-size accessibility-extra-extra-extra-large`, wait for layout with `"$AGENT_DEVICE" wait 1000`, then run `"$AGENT_DEVICE" snapshot` and `"$AGENT_DEVICE" screenshot "$EVIDENCE_DIR/turn-timer/landscape-largest.png"`. In both images, verify that the digits are larger than `READY`, the full progress line separates the timer and cards, and nothing overlaps. Even if a check fails, restore with `"$AGENT_DEVICE" settings text-size "$ORIGINAL_SIZE"`, `"$AGENT_DEVICE" orientation portrait`, and `"$AGENT_DEVICE" snapshot`.
- **Expire and restart.** For a 45-second game, run `"$AGENT_DEVICE" press 'role=button label="Start"'` and `"$AGENT_DEVICE" wait 46000`. Run `"$AGENT_DEVICE" snapshot` and check for `Time’s up, 0 seconds` and `Start`. Repeat the start and pause steps. The countdown should now show a positive time below 45 seconds.
- **Proof.** Capture both the paused state and the reset state. Run `"$AGENT_DEVICE" snapshot > "$EVIDENCE_DIR/turn-timer/paused.snapshot.txt"` and `"$AGENT_DEVICE" screenshot "$EVIDENCE_DIR/turn-timer/paused.png"` while paused, then `"$AGENT_DEVICE" snapshot > "$EVIDENCE_DIR/turn-timer/reset.snapshot.txt"` and `"$AGENT_DEVICE" screenshot "$EVIDENCE_DIR/turn-timer/reset.png"` after resetting.

## Gotchas

- Never pass `--settle` on `press 'role=button label="Start"'` or `press 'role=button label="Resume"'`. The countdown updates every second while running, so waiting for UI quiet will fight the ticking display.
- For other durations, wait one second longer than the configured turn. `wait` takes milliseconds. Match the curly apostrophe in `Time’s up`.
- Audio cues (`TurnTap`, `TurnWarning` at 15 seconds, `TurnBeep` at 5 through 1 seconds, `TurnBuzzer` at 0 seconds) are logged to OSLog under subsystem `TileScore`, category `TurnSounds`, and cannot be verified from screenshots alone.
- While the active game is visible, the screen stays awake even between turns, during score entry, and in Round History. To check this, use a device with a known Auto-Lock interval. Leave the game idle for longer than that interval. A running countdown alone cannot prove this behavior.
- Backgrounding the app, closing an iPhone Duo, or rotating an iPhone Duo sideways pauses a running timer.
