# Journal & Roles

> Quest Journal (`J`) integration, 6 exclusive accordion sections (`Showcase`, `Quests`, `Pending`, `Preparing`, `Sent`, `Completed`), and Quest Master vs. Player roles.

**English** | [Español](journal-and-roles.es.md) | [Back to README](../../README.md)

---

## Quick Start

1. **Create a Quest:** Open the Quest Journal (`J`), switch to the **RPQuests** tab, and click **+ New**. Add a title and story, aim at NPCs with your capture keybind (or add hidden discovery spots and NPC dialogues), and save or test it locally with **Test Quest**.
2. **Send to a Player:** Enter the recipient's `@AccountName` in the editor and click **Send Quest** to mail it directly in-game (same megaserver and client language required).
3. **Play & Auto-Report:** The recipient accepts or rejects the quest from **Pending**. Tracking, alerts, and optional map markers run automatically, and results mail back to the Quest Master on completion or failure.

---

## Roles: Quest Master vs. Player

- **Quest Master (Creator):** Authors custom quests in **Preparing**, captures NPC targets or discovery spots in the world, tests locally with **Test Quest**, configures optional rules or dialogues, and dispatches contracts via in-game mail. Once sent, the Quest Master tracks live status and final outcomes in **Sent**.
- **Player (Recipient):** Receives quest offers in **Pending**, reviews the briefing, and chooses **Accept** or **Reject**. Active quests are tracked automatically in-world, and results are mailed back to the Quest Master with zero manual copy/paste.

---

## Journal Sections (Exclusive Accordion)

The **RPQuests** tab inside the Quest Journal (`J`) uses an exclusive accordion—expanding one section collapses the others (one active section stays expanded whenever quests exist, and your last open section and selected quest are restored across sessions):

- **Showcase:** Always visible at the top of the list. Houses the 3-part Daggerfall Showcase pack so you can **Accept** each quest individually (no **Reject** button; accepting automatically opens the `LORE_READER` parchment briefing when not in combat/interacting/dialog). Showcase quests remain in this section and offer **Set Active**, **Reset** (to restart progress), **Copy** (to clone into **Preparing**), **Read Parchment**, and **Edit** (saving direct edits triggers the **Showcase Quest Modified** warning dialog offering **Save as Copy** to **Preparing** or **Save**, since direct edits are overwritten on the next Showcase update).
- **Quests:** Always visible (displaying a clear message when no quests have been received yet). Shows your currently accepted and active quests (including `Failed` quests that can be restarted with **Reset**). Select a quest to view **MISSION DETAILS** and **TASKS**, toggle applicable **MAP MARKERS** (**Search Areas** / **Location** / **Discovery**), toggle tracking, jump to the map (**Show on Map**), **Abandon**, or manually complete via **Complete** (exclusively for pure *free-form* `0/0/0` quests with no targets, discoveries, or dialogues). Any quest with objectives auto-completes automatically: if it has mandatory objectives (non-optional targets, **Required** discoveries, or **Required** dialogues), completing all mandatory objectives completes the quest automatically (ignoring remaining optional objectives); if all objectives are optional, all present objectives must be completed. **Required** discoveries or dialogues no longer fail the quest while pending—they simply prevent auto-completion until fulfilled (runtime failure only occurs for required stealth detection, eliminating a target outside a **Required** location radius, or co-op abandonment).
- **Pending:** Incoming quest offers waiting for you to **Accept** or **Reject** (hidden when empty).
- **Preparing:** Unsent quest drafts you are creating or editing as a Quest Master (hidden when empty). You can also copy any **Preparing**, **Sent**, or **Completed** quest into **Preparing** to create a fresh editable draft, test it locally (**Test Quest**), or update older schemas (**Migrate**).
- **Sent:** Contracts you have already mailed to players (hidden when empty), showing `From:` / `To:` names, lifecycle and live resolution (`Sent`, `Accepted`, `Rejected`, `Completed`, `Failed`), and automatic completion/failure results (such as `Undetected` vs `Detected` and optional objectives).
- **Completed:** Archive of finished quests you have played (hidden when empty), including final stealth and optional objective outcomes. You can use **Copy** to clone a completed quest into **Preparing** as a fresh editable draft (with progress reset and sender/recipient fields cleared so it belongs to your character).

---

## Built-in Showcase Pack

- Includes a progressive 3-part Daggerfall Showcase pack (`TutorialQuest` v2.0.0) in the **Showcase** section plus local **Test Quest** mode so you can try authoring, tracking, parchments, and completing quests without needing another player. Use **Reset** on any Showcase quest to replay it from scratch.
