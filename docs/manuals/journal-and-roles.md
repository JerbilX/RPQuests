# Journal & Roles

> Quest Journal (`J`) integration, exclusive accordion sections (`Quests`, `Pending`, `Preparing`, `Sent`, `Completed`), and Quest Master vs. Player roles.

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

- **Quests:** Always visible at the top of the list (displaying a clear message when no quests have been received yet). Shows your currently accepted and active quests (including `Failed` quests that can be restarted with **Reset**). Select a quest to view **MISSION DETAILS** and **TASKS**, toggle applicable **MAP MARKERS** (**Search Areas** / **Location** / **Discovery**), toggle tracking, jump to the map (**Show on Map**), **Abandon**, or manually complete it via **Complete** (for pure *free-form* quests with no targets/discoveries/dialogues, or once all mandatory targets are done; missing any **Required** discovery or dialogue at resolution fails the quest).
- **Pending:** Incoming quest offers waiting for you to **Accept** or **Reject** (hidden when empty).
- **Preparing:** Unsent quest drafts you are creating or editing as a Quest Master (hidden when empty). You can also copy any **Preparing** or **Sent** quest into **Preparing** to create a fresh editable draft, test it locally (**Test Quest**), or update older schemas (**Migrate**).
- **Sent:** Contracts you have already mailed to players (hidden when empty), showing `From:` / `To:` names, lifecycle and live resolution (`Sent`, `Accepted`, `Rejected`, `Completed`, `Failed`), and automatic completion/failure results (such as `Undetected` vs `Detected` and optional objectives).
- **Completed:** Archive of finished quests you have played (hidden when empty), including final stealth and optional objective outcomes.

---

## Built-in Tutorial Pack

- Includes a progressive 3-part Daggerfall tutorial pack (`TutorialQuest`) and local **Test Quest** mode so you can try authoring, tracking, and completing quests without needing another player.
