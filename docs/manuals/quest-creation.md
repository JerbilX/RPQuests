# Quest Creation

> Authoring custom quests with NPC elimination and player duel targets, location constraints, and hidden discovery points.

**English** | [Español](quest-creation.es.md) | [Back to README](../../README.md)

---

## Targets (NPC Elimination & Player Duels)

- Aim at any living NPC or another player and press your **Capture Target Under Reticle (NPC)** keybind.
- **Player Duels:** Player targets are registered as duel objectives (`EVENT_DUEL_FINISHED`), counting local victories and opponent forfeits while ignoring defeats.
- **Stacking & Management:** Capturing the same target name multiple times stacks into a count (e.g. `Imp x3`); different targets become separate objectives managed from the target dropdown (with delete selected and delete all buttons).
- **Per-Target Configuration:**
  - **Map Search Area Size:** `Tiny` / `Small` / `Medium` / `Large` / `Huge`.
  - **Optional target:** Allows the player to finish the quest once all mandatory objectives are complete.
  - **Location:** Use **Capture Loc** with a radius of `Tiny` / `Small` / `Medium` / `Large` / `Huge` (`8m` / `23m` / `39m` / `54m` / `70m`), and toggle the **Required** checkbox—unchecked means optional/anywhere, while checked fails the quest if eliminated outside the radius.
  - **Custom Messages:** Enter optional **On elimination** and **On elimination (location met)** messages.

---

## Hidden Discovery Points

- Stand at an exploration spot and click the **+** icon button (**Add point**) in the **Discoveries** tab of the quest editor.
- **Trigger Radius:** Configure as `Tiny` / `Small` / `Medium` / `Large` / `Huge` (`8m`, `23m`, `39m`, `54m`, or `70m`).
- **Required & Ordering:** Mark individual points as **Required** (`[Req]`), reorder them with the up/down arrow buttons, and toggle **Sequential order (unlock points one by one)** so locked points stay hidden and inactive until the previous point is discovered.
- **Discovery Message:** You must write a **Discovery Point Message** before saving, testing, or sending.
- **Hidden Parchment (Optional):** Expand the **Hidden Parchment** sub-accordion on a discovery point, check **Unlock parchment note on discovery**, pick a parchment style, and enter a **Parchment Title** and **Parchment Text**. Reaching the point for the first time automatically opens `LORE_READER` and adds the note to **UNLOCKED PARCHMENTS** for re-reading.
- **Spoiler-Free Visibility:** Discovery points remain hidden on the map and compass by default for players to avoid spoilers (creators see purple discovery areas automatically, and players can toggle **Discovery** in **MAP MARKERS**).

---

## Themes & Completion Message

- **Quest Icons / Themes:** Tag quests with native themes (**Black Hand**, **Search**, or **Steal**).
- **Completion Message (Optional):** Set a custom message displayed when the quest finishes.
