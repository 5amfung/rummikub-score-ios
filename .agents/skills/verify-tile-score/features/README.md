# Tile Score verification map

This directory is the maintained source for verifying the user-facing behavior of Tile Score on iOS and iPadOS simulators. Read this index before driving the app, then follow the matching feature file as the recipe.

## Baseline preconditions

Apply the [required device coverage](../SKILL.md#required-device-coverage) to each feature. Repeat these steps independently on iPhone, iPhone Duo, and iPad.

- Follow [Launch](../SKILL.md#launch) to select an idle simulator, check for other sessions, and set `AGENT_DEVICE` and `UDID`.
- Build and install an isolated verification instance with `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh prepare --udid "$UDID"` and load `source "$RUN_DIR/run.env"`.
- Launch the isolated bundle identifier with `"$AGENT_DEVICE" open "$BUNDLE_ID"`.
- Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh doctor --run-dir "$RUN_DIR" --agent-device "$AGENT_DEVICE"` and confirm it exits `0` with `BUILD_MATCH=verified`. Check the foreground app as described in [Doctor](../SKILL.md#doctor).
- For a fresh run, confirm `STORE=empty` with no backups and no game cards. `New Game` remains available with saved games. Some layouts also keep `Ready for a game?` visible.
- Never drive the user's `co.sfng.tilescore` bundle identifier or share one simulator UDID across concurrent verification runs.

## Driving conventions

- Start every feature from the baseline empty state unless its preconditions name prior saved state. To restore the baseline, call `verify-tile-score.sh reset-store --run-dir "$RUN_DIR"` and `"$AGENT_DEVICE" open "$BUNDLE_ID" --relaunch`. Run `doctor` again.
- Prefer `role=... label="..."`, `role=... value="..."`, and current `@eN` refs over coordinates.
- Keep quoted names, flags, and Unicode punctuation literal. Tile Score renders Unicode minus `−` (U+2212), curly apostrophe `’` (U+2019), and horizontal ellipsis `…` (U+2026).
- Run all UI interactions, snapshots, screenshots, recordings, orientation changes, and Duo fold poses through `"$AGENT_DEVICE"`.
- Run storage inspection and damaged-file seeding only through `verify-tile-score.sh`, which enforces the `co.sfng.tilescore.verify.` bundle prefix.
- Always run `"$AGENT_DEVICE" close "$BUNDLE_ID"` and `verify-tile-score.sh cleanup --run-dir "$RUN_DIR"` after testing, including after failures. Do not delete `$EVIDENCE_DIR` during cleanup.

## Proof and skip reporting

- Capture both the user action and the resulting state, not only the final screen.
- UI proof includes accessibility snapshots (`"$AGENT_DEVICE" snapshot`) and screenshots (`"$AGENT_DEVICE" screenshot`) saved under `$EVIDENCE_DIR/<feature>/` showing the app identity and expected state.
- Persistence proof includes an `inspect-store` JSON file saved under `$EVIDENCE_DIR/<feature>/` plus a relaunch or second UI view showing the stored value.
- Record the feature ID, simulator model and iOS version, and entry point used alongside the artifacts.
- Report any unreachable path with the attempted command and unmet precondition, and document that gap in the feature's `Gotchas` section.
- Report each device’s result as passed, failed, or blocked for every feature in scope. Name the entry points you exercised. A launch alone does not verify a feature.

## Feature entry contract

Each feature file starts with an H1 title and one paragraph describing the user-visible behavior. It then uses four H2 sections in this order:

1. `Sub-features` lists short IDs with one line for each behavior.
2. `How to get to it (user POV)` lists every user entry point.
3. `Driving it with agent-device` starts with `Preconditions:` and uses labeled bullets that pair each user action with an exact command and observable result.
4. `Gotchas` lists traps that can waste or invalidate a verification run.

Keep implementation details out of the map. Name only user paths, stable handles, required state, commands, and observable proof.

## Features

- [New game and setup](./new-game-and-setup.md) covers opening setup, entering four names, turn duration validation, dismissing the number pad, starting a game, and persisting it.
- [Turn timer](./turn-timer.md) covers starting, pausing, resuming, resetting, expiration, and holding timer state across Round History and End Round.
- [Score and edit rounds](./score-and-edit-rounds.md) covers keypad penalty entry, automatic winner inference, four-penalty recovery, canceling a draft, saving, editing, deleting, and renumbering rounds.
- [End game and history](./end-game-and-history.md) covers ending a game, Final Standings medals, Game History cards, relaunch landing behavior, continuing a finished game, the offline privacy policy, and game deletion.
- [Damaged history recovery](./damaged-history-recovery.md) covers launching with a damaged archive, retrying, canceling recovery, backing up the damaged file, and starting fresh.
