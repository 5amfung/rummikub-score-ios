# End game and history

Ending a game marks it finished, ranks players on Final Standings with medals for positive totals, lists games in Game History across app relaunches, and lets players continue a finished game with its rounds and turn duration intact.

## Sub-features

- `end-game-standings` finishes the active game, clears `activeID`, and displays Final Standings sorted by score with medals only for positive totals.
- `history-list-and-relaunch` shows finished and in-progress cards in Game History and lands on Game History after a cold relaunch.
- `history-reopen-finished` opens a finished game card directly to Final Standings and allows inspecting or editing its Round History.
- `history-continue-game` reactivates a finished game, restores its rounds and original turn duration, and returns to Play.

## How to get to it (user POV)

- Tap **End Game** in the top right of **Play** to finish the active game and open **Final Standings**.
- Tap **Game History** on **Final Standings**, or **Games** on **Play**, to view all saved games.
- Relaunch Tile Score to land on **Game History**, then tap any game card.
- Tap **Continue Game** on **Final Standings** to resume a finished game.

## Driving it with agent-device

Preconditions:

- Baseline `prepare`, `open "$BUNDLE_ID"`, and `doctor --run-dir "$RUN_DIR" --agent-device "$AGENT_DEVICE"` have passed.
- An active game with `Ana`, `Bo`, `Cy`, `Dee` and turn duration `45` seconds has one saved round (`Ana −10`, `Bo −20`, `Cy −30`, `Dee +60`) and is open on **Play**.

- **End the active game.** Tap **End Game**. Run `"$AGENT_DEVICE" press 'role=button label="End Game"' --settle`. **Final Standings** appears with `Dee, gold medal, +60` ranked first, followed by `Ana, −10`, `Bo, −20`, and `Cy, −30` without medals, plus `Game History`, `Round History`, and `Continue Game`.
- **Confirm finished state on disk.** Inspect `games.json`. Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/end-game-and-history/finished.store.json"`. The archive has no `activeID` field (or `null`), confirming the game is finished.
- **Open Game History.** Tap **Game History**. Run `"$AGENT_DEVICE" press 'role=button label="Game History"' --settle`. **Game History** shows count badge `1` and a card button whose label starts with `Finished,` and whose value is `1 round, Ana −10, Bo −20, Cy −30, Dee +60`.
- **Verify relaunch lands on Game History.** Cold-relaunch the app. Run `"$AGENT_DEVICE" open "$BUNDLE_ID" --relaunch`. The initial snapshot shows **Game History** with the saved `Finished,` card intact, not **Play** or **Final Standings**.
- **Reopen finished game and continue it.** Tap the saved card by its deterministic score value, then tap **Continue Game**. Run `"$AGENT_DEVICE" press 'role=button value="1 round, Ana −10, Bo −20, Cy −30, Dee +60"' --settle` to confirm **Final Standings** reopens, then run `"$AGENT_DEVICE" press 'role=button label="Continue Game"' --settle`. **Play** opens at `Round 2` with `Ana, −10`, `Bo, −20`, `Cy, −30`, `Dee, +60`, and `Ready, 45 seconds`.
- **Confirm reactivated state on disk.** Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/end-game-and-history/continued.store.json"`. `activeID` matches the game's `id` again and `seconds` remains `45`.
- **Proof.** Capture snapshots and screenshots of **Final Standings**, **Game History** after relaunch, and **Play** after **Continue Game** under `$EVIDENCE_DIR/end-game-and-history/`.

## Gotchas

- Game card labels embed the local formatted timestamp (`Finished, Dec 16, 2026 at 8:00 PM` with a narrow no-break space before `PM`). Select cards by `role=button value="1 round, Ana −10, Bo −20, Cy −30, Dee +60"` or by current `@eN` ref instead of matching the date string.
- Players with zero or negative totals never receive medals. Tied positive scores share the same medal (for example, two players tied at `+40` both get `gold medal`, and the next positive score gets `silver medal`).
- When you continue a finished game while another game is already in progress, **Final Standings** displays `Continuing finishes your current game.` below **Continue Game**.
- On iPad and unfolded iPhone Duo tabletop mode, **Final Standings** renders in the upper half and the action buttons (`Game History`, `Round History`, `Continue Game`) sit in the lower half.
