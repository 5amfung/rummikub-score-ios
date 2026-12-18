# End game and history

Ending a game marks it finished, ranks players on Final Standings with medals for positive totals, lists games in Game History across app relaunches, and lets players continue a finished game with its rounds and turn duration intact. Game History also lets players delete a game or read the privacy policy offline.

## Sub-features

- `end-game-standings` finishes the active game, clears `activeID`, and displays Final Standings sorted by score with medals only for positive totals.
- `history-list-and-relaunch` shows finished and in-progress cards in Game History and lands on Game History after a cold relaunch.
- `history-reopen-finished` opens a finished game card directly to Final Standings and allows inspecting or editing its Round History.
- `history-continue-game` reactivates a finished game, restores its rounds and original turn duration, and returns to Play.
- `history-privacy` opens the bundled privacy policy and returns to the same list.
- `history-delete` asks before deleting a game and its rounds. Deleting the active game clears its active status.

## How to get to it (user POV)

- Tap **End Game** in the top right of **Play** to finish the active game and open **Final Standings**.
- Tap **Game History** on **Final Standings**, or **Games** on **Play**, to view all saved games.
- Relaunch Tile Score to land on **Game History**, then tap any game card.
- Tap **Continue Game** on **Final Standings** to resume a finished game.
- Tap **Privacy Policy** below **New Game** with or without saved games.
- Swipe left on a finished or in-progress card and tap **Delete**, or use the card’s **Delete** accessibility action.

## Driving it with agent-device

Preconditions:

- Baseline `prepare`, `open "$BUNDLE_ID"`, and `doctor --run-dir "$RUN_DIR" --agent-device "$AGENT_DEVICE"` have passed.
- Open the only saved game on **Play**. Use a 45-second turn and one saved round (`Ana −10`, `Bo −20`, `Cy −30`, `Dee +60`). You can reuse the game after the [round deletion steps](score-and-edit-rounds.md#driving-it-with-agent-device).

- **End the active game.** Tap **End Game**. Run `"$AGENT_DEVICE" press 'role=button label="End Game"' --settle`. **Final Standings** appears with `Dee, gold medal, +60` ranked first, followed by `Ana, −10`, `Bo, −20`, and `Cy, −30` without medals, plus `Game History`, `Round History`, and `Continue Game`.
- **Confirm finished state on disk.** Inspect `games.json`. Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/end-game-and-history/finished.store.json"`. The archive has no `activeID` field (or `null`), confirming the game is finished.
- **Open Game History.** Tap **Game History**. Run `"$AGENT_DEVICE" press 'role=button label="Game History"' --settle`. **Game History** shows one card button whose label starts with `Finished,` and whose value is `1 round, Ana −10, Bo −20, Cy −30, Dee +60`.
- **Verify relaunch lands on Game History.** Cold-relaunch the app. Run `"$AGENT_DEVICE" open "$BUNDLE_ID" --relaunch`. The initial snapshot shows **Game History** with the saved `Finished,` card intact, not **Play** or **Final Standings**.
- **Reopen finished game and continue it.** Tap the saved card by its deterministic score value, then tap **Continue Game**. Run `"$AGENT_DEVICE" press 'role=button value="1 round, Ana −10, Bo −20, Cy −30, Dee +60"' --settle` to confirm **Final Standings** reopens, then run `"$AGENT_DEVICE" press 'role=button label="Continue Game"' --settle`. **Play** opens at `Round 2` with `Ana, −10`, `Bo, −20`, `Cy, −30`, `Dee, +60`, and `Ready, 45 seconds`.
- **Confirm reactivated state on disk.** Run `.agents/skills/verify-tile-score/scripts/verify-tile-score.sh inspect-store --run-dir "$RUN_DIR" --out "$EVIDENCE_DIR/end-game-and-history/continued.store.json"`. `activeID` matches the game's `id` again and `seconds` remains `45`.
- **Reopen the active game.** Run `"$AGENT_DEVICE" press 'role=button label="Games"' --settle`. The card now says `In progress`. Use the same score selector to reopen it. Check that **Play** shows Round 2, then tap **Games** again.
- **Read the policy.** Run `"$AGENT_DEVICE" press 'role=link label="Privacy Policy"' --settle`. The sheet shows `Score & Timer privacy policy` and `What the app saves`. Run `"$AGENT_DEVICE" press 'role=button label="Done"' --settle` and confirm the same card remains.
- **Cancel deletion.** Use the [Delete gesture](../SKILL.md#drive) on the in-progress card. For this example, run `"$AGENT_DEVICE" swipe 320 498 100 498 --settle` and `"$AGENT_DEVICE" press 343 515 --settle`. Check that `Delete game?` names the correct date and round count. Run `"$AGENT_DEVICE" press 'role=button label="Cancel"' --settle`. Check the card. Repeat `inspect-store` with `--out "$EVIDENCE_DIR/end-game-and-history/cancelled.store.json"` and compare it with `continued.store.json`.
- **Delete the active game.** Repeat the swipe and tap, verify the warning, and run `"$AGENT_DEVICE" press 'role=button label="Delete Game"' --settle`. Run `"$AGENT_DEVICE" wait absent 'role=button value="1 round, Ana −10, Bo −20, Cy −30, Dee +60"' 10000` followed by `"$AGENT_DEVICE" snapshot`. Confirm that no cards remain before relaunch. Repeat `inspect-store` with `--out "$EVIDENCE_DIR/end-game-and-history/deleted.store.json"`. Expect an empty `games` array and no active ID. Run `"$AGENT_DEVICE" open "$BUNDLE_ID" --relaunch` and check that no cards return.
- **Proof.** Capture snapshots and screenshots of **Final Standings**, **Game History** after relaunch, and **Play** after **Continue Game** under `$EVIDENCE_DIR/end-game-and-history/`.

## Gotchas

- If multiple cards have the same scores, use the date and status to choose the right `@eN` ref.
- Game card labels embed the local formatted timestamp (`Finished, Dec 16, 2026 at 8:00 PM` with a narrow no-break space before `PM`). Select cards by `role=button value="1 round, Ana −10, Bo −20, Cy −30, Dee +60"` or by current `@eN` ref instead of matching the date string.
- If another window changes the archive before you save, look for `History changed in another window. Your change wasn’t saved. Review the update and try again.` Check the refreshed history before retrying. This path requires two windows sharing one app container. Separate verification builds cannot trigger it.
- Players with zero or negative totals never receive medals. Tied positive scores share the same medal (for example, two players tied at `+40` both get `gold medal`, and the next positive score gets `silver medal`).
- When you continue a finished game while another game is already in progress, **Final Standings** displays `Continuing finishes your current game.` below **Continue Game**.
- In the two-panel iPad layout, Game History has a title without a count badge. Small iPad windows use the compact layout. In tabletop mode on iPad and iPhone Duo, **Final Standings** renders in the upper half and the action buttons (`Game History`, `Round History`, `Continue Game`) sit in the lower half.
