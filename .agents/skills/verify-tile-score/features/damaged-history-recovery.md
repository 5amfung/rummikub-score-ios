# Damaged history recovery

When `Application Support/games.json` cannot be decoded or fails validation, Tile Score blocks loading with a recovery view that lets the user retry, cancel, or move the damaged file to a unique backup before starting with an empty history.

## Sub-features

- `recovery-detect-damaged` shows the unreadable history screen instead of silently overwriting a damaged `games.json`.
- `recovery-retry` re-attempts loading when tapping Try Again without altering the file on disk.
- `recovery-cancel` backs out of the confirmation prompt without creating a backup or clearing `games.json`.
- `recovery-backup-and-fresh` moves the damaged file to `games-backup-<UUID>.json` and opens an empty Game History.

## How to get to it (user POV)

- Launch Tile Score when `Library/Application Support/games.json` contains malformed JSON or invalid archive data (such as a negative penalty, duplicate game ID, or duration below 30 seconds).

## Driving it with agent-device

Preconditions:

- Baseline `prepare`, `open "$BUNDLE_ID"`, and `doctor --run-dir "$RUN_DIR" --agent-device "$AGENT_DEVICE"` have passed.

- **Seed a damaged archive and relaunch.** Write malformed JSON into the isolated container and cold-relaunch the app. Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh seed-damaged --run-dir "$RUN_DIR" --kind invalid-json` followed by `"$AGENT_DEVICE" open "$BUNDLE_ID" --relaunch`. The snapshot shows `[text] "Can’t open history"`, `[text] "The saved game file is damaged."`, `[button] "Try Again"`, and `[button] "Back Up and Start Fresh…"`.
- **Record the original.** Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/damaged-history-recovery/original.store.json"`. Check that `gamesRaw` is `not valid json` and `backups` is empty.
- **Retry without losing data.** Tap **Try Again**. Run `"$AGENT_DEVICE" press 'role=button label="Try Again"' --settle`. The error screen stays visible. Repeat `inspect-store` with `--out "$EVIDENCE_DIR/damaged-history-recovery/retry.store.json"` and confirm it matches `original.store.json`.
- **Open and cancel recovery confirmation.** Tap **Back Up and Start Fresh…**, verify the warning text, then tap **Cancel**. Run `"$AGENT_DEVICE" press 'role=button label="Back Up and Start Fresh…"' --settle`. The description changes to `The current file will be kept as a backup on this device. New history will start empty.` and buttons `Cancel` and `Keep Backup and Start Fresh` appear. Run `"$AGENT_DEVICE" press 'role=button label="Cancel"' --settle`. The original `Try Again` and `Back Up and Start Fresh…` buttons return. Repeat `inspect-store` with `--out "$EVIDENCE_DIR/damaged-history-recovery/cancelled.store.json"`. Check that it still matches `original.store.json`, including the empty backup list.
- **Confirm backup and start fresh.** Tap **Back Up and Start Fresh…**, then tap **Keep Backup and Start Fresh**. Run `"$AGENT_DEVICE" press 'role=button label="Back Up and Start Fresh…"' --settle` and `"$AGENT_DEVICE" press 'role=button label="Keep Backup and Start Fresh"' --settle`. Empty **Game History** loads with `Ready for a game?` and `[button] "New Game"`.
- **Verify backup file on disk.** Inspect the container store. Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/damaged-history-recovery/after-recovery.store.json"`. The output shows `gamesJsonExists: false` and `backups` containing one `games-backup-<UUID>.json` file whose `content` is `not valid json` (`14` bytes).
- **Check invalid scores separately.** Restore the [empty baseline](README.md#driving-conventions). Repeat the seed and relaunch steps with `--kind invalid-round`. Run `doctor` and repeat `inspect-store` with `--out "$EVIDENCE_DIR/damaged-history-recovery/invalid-round.store.json"`. The JSON parses, so expect `STORE=valid` and `gamesJsonValid: true`. The negative penalty still triggers `Can’t open history`. Repeat the confirmation steps. Save a fresh dump as `second-recovery.store.json`. Parse the backup’s `content` and compare it with the original `gamesJson` object.
- **Proof.** Save snapshots and screenshots of the `Can’t open history` view, the confirmation prompt, and the recovered empty **Game History** view under `$EVIDENCE_DIR/damaged-history-recovery/`.

## Gotchas

- `Can’t open history` uses a curly apostrophe `’` (U+2019), and `Back Up and Start Fresh…` ends with a horizontal ellipsis `…` (U+2026), not three ASCII periods.
- `Back Up and Start Fresh…` only appears when the file can be read on disk but fails JSON decoding or `Scorebook` validation (`--kind invalid-json` or `--kind invalid-round`). A missing `games.json` opens empty history. Other read errors, such as a permission failure, offer only `Try Again`.
- Never run `seed-damaged` against `co.sfng.tilescore`. `verify-tile-score.sh` refuses any bundle ID that does not start with `co.sfng.tilescore.verify.`.
