# Turn timer

The turn timer counts down each player's turn on the Play screen, supports pausing and resetting, preserves remaining time when inspecting rounds or canceling score entry, and resets cleanly when starting a fresh turn.

## Sub-features

- `timer-start-pause` starts the countdown from Ready, decrements seconds while Playing, and switches the primary button from Start to Pause to Resume.
- `timer-reset` returns a paused or running timer to Ready at the game's configured turn duration.
- `timer-pause-on-round-history` pauses a running turn when opening Round History and keeps it paused on return.
- `timer-hold-across-score-cancel` pauses a running turn when opening End Round and restores the held time when Resume Round cancels scoring.
- `timer-expire-and-restart` counts down to `Time’s up` at 0 seconds and restarts a full turn when tapping Start or Reset.

## How to get to it (user POV)

- Start a new game by tapping **New Game** in **Game History**, entering four players, and tapping **Start Game** to land on **Play**.
- Open an `In progress` game card from **Game History**.
- Tap **Continue Game** from a finished game's **Final Standings** screen.

## Driving it with agent-device

Preconditions:

- Baseline `prepare`, `open "$BUNDLE_ID"`, and `doctor --run-dir "$RUN_DIR" --agent-device "$AGENT_DEVICE"` have passed.
- An active game with a known turn duration (for example, `45` seconds) is open on the **Play** screen showing `Ready, 45 seconds`.

- **Start and pause turn.** Tap **Start** without `--settle`, wait two seconds, and tap **Pause**. Run `"$AGENT_DEVICE" press 'role=button label="Start"'`, `"$AGENT_DEVICE" wait 2200`, and `"$AGENT_DEVICE" press 'role=button label="Pause"' --settle`. The display changes from `READY` to `PAUSED`, the countdown reads `Paused, <N> seconds` with `N` less than `45`, and the primary button changes to `Resume`.
- **Pause when opening Round History.** Resume the timer, wait one second, open **Round History**, and return to **Play**. Run `"$AGENT_DEVICE" press 'role=button label="Resume"'`, `"$AGENT_DEVICE" wait 1200`, `"$AGENT_DEVICE" press 'role=button label="Round History"' --settle`, and `"$AGENT_DEVICE" press 'role=button label="Play"' --settle`. The timer stays `PAUSED` with button `Resume` and does not resume automatically.
- **Hold time across canceled round scoring.** Resume the timer, open **End Round**, tap a tile, and tap **Resume Round**. Run `"$AGENT_DEVICE" press 'role=button label="Resume"'`, `"$AGENT_DEVICE" wait 1200`, `"$AGENT_DEVICE" press 'role=button label="End Round"' --settle`, `"$AGENT_DEVICE" press 'role=button label="10"' --settle`, and `"$AGENT_DEVICE" press 'role=button label="Resume Round"' --settle`. **Play** returns with no round saved, `Round 1` unchanged, and the timer paused at the time held when **End Round** was tapped.
- **Reset timer.** Tap **Reset**. Run `"$AGENT_DEVICE" press 'role=button label="Reset"' --settle`. The display returns to `READY`, `Ready, 45 seconds`, progress indicator `100%`, and button `Start`.
- **Proof.** Capture both the paused state and the reset state. Run `"$AGENT_DEVICE" snapshot > "$EVIDENCE_DIR/turn-timer/paused.snapshot.txt"` and `"$AGENT_DEVICE" screenshot "$EVIDENCE_DIR/turn-timer/paused.png"` while paused, then `"$AGENT_DEVICE" snapshot > "$EVIDENCE_DIR/turn-timer/reset.snapshot.txt"` and `"$AGENT_DEVICE" screenshot "$EVIDENCE_DIR/turn-timer/reset.png"` after resetting.

## Gotchas

- Never pass `--settle` on `press 'role=button label="Start"'` or `press 'role=button label="Resume"'`. The countdown updates every second while running, so waiting for UI quiet will fight the ticking display.
- Proving full expiration (`timer-expire-and-restart`) in the UI requires a game with at least `30` seconds (the minimum allowed turn duration) and waiting 30+ seconds until `Time’s up, 0 seconds` appears. Note the curly apostrophe `’` (U+2019) in `Time’s up`.
- Audio cues (`TurnTap`, `TurnWarning` at 15 seconds, `TurnBeep` at 5 through 1 seconds, `TurnBuzzer` at 0 seconds) are logged to OSLog under subsystem `TileScore`, category `TurnSounds`, and cannot be verified from screenshots alone.
- Backgrounding the app, closing an iPhone Duo, or rotating an iPhone Duo sideways pauses a running timer.
