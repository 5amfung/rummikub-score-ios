# Score and edit rounds

Round scoring lets players enter losing tile penalties with a tile keypad, infers the sole blank player as the round winner, saves updated totals to disk, and lets players correct or delete any saved round from Round History.

## Sub-features

- `score-keypad-and-undo` adds tile values to the selected player and removes entries with Backspace and Clear.
- `score-auto-winner` assigns the fourth blank player the crown and the sum of the three losing penalties once three seats have penalties.
- `score-four-penalties-recovery` disables saving when all four seats have penalties and restores saving after clearing the winner.
- `score-save` saves the round, updates player totals on Play, advances the round counter, resets the timer, and writes `games.json`.
- `score-edit-and-winner-change` opens a saved round from Round History, updates penalties or changes the winner, and persists the replacement.
- `score-delete` asks before removing a round, renumbers later rounds, and updates totals.

## How to get to it (user POV)

- On **Play**, tap **End Round** to score the current round.
- On **Play** or **Final Standings**, tap **Round History**, then tap any saved round card to correct it.
- Swipe left on a round and tap **Delete**, or use its **Delete** accessibility action. Choose **Cancel** or **Delete Round**.

## Driving it with agent-device

Preconditions:

- Baseline `prepare`, `open "$BUNDLE_ID"`, and `doctor --run-dir "$RUN_DIR" --agent-device "$AGENT_DEVICE"` have passed.
- An active game with players `Ana`, `Bo`, `Cy`, and `Dee` is open on **Play** at `Round 1`.

- **Open score entry.** Tap **End Round**. Run `"$AGENT_DEVICE" press 'role=button label="End Round"' --settle`. The screen shows `Resume Round`, `Round 1`, `[button] "Ana" [selected]`, `Enter penalties. Leave the winner blank.`, disabled `Backspace`, `Clear`, and `Save Round`.
- **Add and undo tiles.** Enter `10` then `5` for `Ana`, then tap **Backspace**. Run `"$AGENT_DEVICE" press 'role=button label="10"' --settle`, `"$AGENT_DEVICE" press 'role=button label="5"' --settle`, and `"$AGENT_DEVICE" press 'role=button label="Backspace"' --settle`. `Ana` updates from `−15` back to `[value:"−10"]`, and the tap tape shows `10`.
- **Complete three penalties to infer winner.** Select `Bo` and enter `20`, then select `Cy` and enter `30`. Run `"$AGENT_DEVICE" press 'role=button label="Bo"' --settle`, `"$AGENT_DEVICE" press 'role=button label="20"' --settle`, `"$AGENT_DEVICE" press 'role=button label="Cy"' --settle`, and `"$AGENT_DEVICE" press 'role=button label="30"' --settle`. `Dee` gains `[value:"Winner, +60"]`, feedback reads `Dee wins +60`, and `[button] "Save Round"` becomes enabled.
- **Verify four-penalty guard and recovery.** Select `Dee`, enter `5`, then tap **Clear**. Run `"$AGENT_DEVICE" press 'role=button label="Dee"' --settle`, `"$AGENT_DEVICE" press 'role=button label="5"' --settle`, confirm feedback reads `Select the winner and tap Clear.` and `Save Round` is `[disabled]`, then run `"$AGENT_DEVICE" press 'role=button label="Clear"' --settle`. `Dee` returns to `[value:"Winner, +60"]` and `Save Round` is enabled again.
- **Save round.** Tap **Save Round**. Run `"$AGENT_DEVICE" press 'role=button label="Save Round"' --settle`. **Play** returns showing `Round 2`, `Ana, −10`, `Bo, −20`, `Cy, −30`, `Dee, +60`, and `Ready, <duration> seconds`.
- **Confirm round persisted.** Inspect `games.json`. Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/score-and-edit-rounds/after-save.store.json"`. The game's `rounds` array has one entry with `winner: 3` and penalties `10`, `20`, `30`, `0`.
- **Correct saved round and change winner.** Open **Round History**, open `Round 1`, give `Dee` a `10` penalty, clear `Ana`, and save. Run `"$AGENT_DEVICE" press 'role=button label="Round History"' --settle`, `"$AGENT_DEVICE" press 'role=button label="Round 1, won by Dee"' --settle`, `"$AGENT_DEVICE" press 'role=button label="Dee"' --settle`, `"$AGENT_DEVICE" press 'role=button label="10"' --settle`, `"$AGENT_DEVICE" press 'role=button label="Ana"' --settle`, `"$AGENT_DEVICE" press 'role=button label="Clear"' --settle`, and `"$AGENT_DEVICE" press 'role=button label="Save Changes"' --settle`. **Round History** shows `[button] "Round 1, won by Ana" [value:"Ana +60, Bo −20, Cy −30, Dee −10"]`.
- **Confirm edit persisted and updates totals.** Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/score-and-edit-rounds/after-edit.store.json"` and return to **Play** (`"$AGENT_DEVICE" press 'role=button label="Play"' --settle`). Both `games.json` (`winner: 0`, `penalties.first == 0`, `penalties.fourth == 10`) and **Play** (`Ana, +60`, `Bo, −20`, `Cy, −30`, `Dee, −10`) match.
- **Save a second round.** Repeat the original scoring steps with penalties of `10`, `20`, and `30` for Ana, Bo, and Cy. Run `"$AGENT_DEVICE" press 'role=button label="Round History"' --settle`. Check that Round 2 won by Dee appears above Round 1 won by Ana. Repeat `inspect-store` with `--out "$EVIDENCE_DIR/score-and-edit-rounds/two.store.json"`.
- **Cancel removal.** Use the [Delete gesture](../SKILL.md#drive) on Round 1. For the two rows in this example, run `"$AGENT_DEVICE" swipe 320 315 100 315 --settle` and `"$AGENT_DEVICE" press 347 332 --settle`. Check for `Delete Round 1?` and `Later rounds will be renumbered.` Run `"$AGENT_DEVICE" press 'role=button label="Cancel"' --settle`. Verify both rows remain. Repeat `inspect-store` with `--out "$EVIDENCE_DIR/score-and-edit-rounds/cancelled.store.json"` and compare it with `two.store.json`.
- **Delete the first round.** Repeat the swipe and tap. Check the round number again, then run `"$AGENT_DEVICE" press 'role=button label="Delete Round"' --settle`. Run `"$AGENT_DEVICE" wait absent 'role=button label="Round 1, won by Ana"' 10000` followed by `"$AGENT_DEVICE" snapshot`. Check that the only round is `Round 1, won by Dee`. Repeat `inspect-store` with `--out "$EVIDENCE_DIR/score-and-edit-rounds/deleted.store.json"`. The sole round must match the previous second round, including its ID. Run `"$AGENT_DEVICE" press 'role=button label="Play"' --settle` and check for `Round 2` and `Dee, +60`, `Ana, −10`, `Bo, −20`, and `Cy, −30`.
- **Proof.** Save snapshots and screenshots of the inferred-winner keypad state, the updated **Play** totals, and the edited **Round History** card under `$EVIDENCE_DIR/score-and-edit-rounds/`.

## Gotchas

- Only earlier rounds trigger the renumbering warning. Deleting the last remaining round leaves `No rounds yet`. When you enter from **Final Standings**, the back button reads `Standings`.
- Always include `role=button` when tapping a player name or keypad number (`role=button label="Cy"`, `role=button label="30"`). The subtotal header displays `[text]` nodes with the same player name and tile numbers, so a bare `label=` selector fails with `AMBIGUOUS_MATCH`.
- Negative points use Unicode minus `−` (U+2212), not ASCII `-`. Match `Ana, −10` and `value:"−10"`, not `-10`.
- When editing a saved round, each player's saved penalty loads as one combined tap entry. Pressing **Backspace** removes the whole saved penalty in one tap.
- Canceling an edit uses `role=button label="Cancel"` and returns to **Round History**, whereas canceling a new round uses `role=button label="Resume Round"` and returns to **Play**.
