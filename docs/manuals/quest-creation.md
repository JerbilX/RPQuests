# Quest Creation

> Authoring custom quests with NPC elimination and player duel targets, location constraints, hidden discovery points, and an ordered multi-map flow with anti-spoiler `[M]` map resolution.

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

## Quest Flow & Multi-Map Authoring

- **Unified Flow Tab:** The quest editor includes a **Flow** tab (between **Dialogues** and **Rules & Gameplay**) listing every step in execution order with `#`, `Type`, `Map / Zone`, and `Summary` columns. Each row shows the step type (`Discovery`, `Dialogue`, or `Target`), its map/zone (`No location` or `Zone #<id>` fallbacks), its summary (discovery message, NPC + clue, or target), and the `[Required]` badge on required steps.
- **Reordering & Preview:** Select a row and use the **Up** / **Down** buttons to move the step within the flow (selection follows the moved step). **Preview on Map [M]**—or the `[M]` keybind while the **Flow** tab is active—opens the selected step's map (step `#1` by default) and pans to its preview location when available, without leaving the editor or mutating the draft.
- **Multi-Map Authoring:** Discoveries and dialogues record the map/zone where they were captured; dialogues added with **+ Last NPC** store optional map coordinates (`mapId`, `x`, `y`) alongside their zone (legacy dialogues with only a zone remain valid and resolve by zone). Capturing targets on another map preserves previously captured targets, each step keeps its own map/zone metadata, and the quest's derived location follows the first flow step with a known location, updating immediately when the flow is reordered.

---

## Show on Map (`[M]`) Resolution & Anti-Spoiler

- **Player Mode (Multi-Map):** For an accepted or active quest, **Show on Map** (`[M]`) opens the map of the first pending step in `flow` with a known location (resolved from its own map, world projection, or zone) and advances automatically to the next pending step's map as steps are completed—never revealing maps from later stages while an earlier pending step is resolvable. Once all steps are complete, it falls back to the first flow step with a known location.
- **Hidden Discoveries & Anti-Spoiler:** Respecting `ADR-0006` and `ADR-0026`, when discovery areas are hidden (`showDiscoveryAreas = false`, the default for players) `[M]` does not center/pan to hidden discovery point coordinates or reveal hidden discovery pins, even if it opens the pending discovery step's map. Players can explicitly enable **Discovery** in **MAP MARKERS** to show pending discovery areas; creators always see purple discovery areas and editor previews in `[M]`, and player-mode `[M]` does not create target pings.

---

## Themes & Completion Message

- **Quest Icons / Themes:** Tag quests with native themes (**Black Hand**, **Search**, or **Steal**).
- **Completion Message (Optional):** Set a custom message displayed when the quest finishes.
