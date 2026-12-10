# Dialogues & Parchments

> Native NPC dialogue injection (with Stage 4 Vampire `Feed` alternatives) and the 11-style `LORE_READER` parchment viewer.

**English** | [Español](dialogues-and-parchments.es.md) | [Back to README](../../README.md)

---

## NPC Dialogues & Unlockable Parchments

- **Capturing NPCs:** Open dialogue (`E`) with up to 4 native ESO NPCs and click **+ Last NPC** to capture them into the quest's **Dialogues** tab.
- **Configuration per NPC:**
  - Optionally mark each dialogue as **Required** (`[Req]`).
  - Write a custom player response option and NPC reply.
  - Optionally attach an unlockable parchment note via **Deliver Parchment** (title + body delivered upon speaking; discovery points also support unlockable notes via **Hidden Parchment**).
  - Optionally enable the **Vampire Feed** alternative (with a custom **Feed Discovery Message**).
  - Customize the per-NPC **Announcement Message** (defaults to `Dialogue (<NPC>)`, or clear the field to suppress the banner text while keeping the sound).
- **In-Game Injection & Vampire Hints:**
  - When the player speaks to those NPCs, your custom line is injected seamlessly into the native dialogue window without modifying original game options.
  - If a Stage 4 Vampire is refused, RPQuest displays a contextual hint prioritizing **Mesmerize** on service NPCs or **Feed** on vulnerable NPCs with the alternative enabled, resolving the dialogue and emitting a discovery-style clue message upon feeding.
- **Progress & Auto-Completion:** Execution state persists across reloads. Spoken NPCs and gathered clues appear in a collapsible **INFORMATION GATHERED** section without revealing total or remaining counts (tagged by source as `[Dialogue]`, `[Feed]`, or `[Mesmerize]`), and dialogue-only quests auto-complete when all mandatory dialogues (or all dialogues if none are mandatory) are executed.

---

## Parchment Reader (`LORE_READER`)

- Enable parchment mode in the **Presentation** tab and pick from 11 native ESO parchment styles:
  - `Scroll`, `Letter`, `Note`, `Yellowed Paper`, `Bloody Paper`, `Stone Tablet`, `Elven Scroll`, `Animal Skin`, `Metal Tablet`, `Rubbing Paper`, `Metal Plate`.
- **Structured Quest Parchment:** `LORE_READER` formats quest briefings into clean sections with dividers: quest description, metadata (`From:` / `Location:`), an objective checklist (`[X]` / `[ ]` for targets, discoveries, and required dialogues), **INFORMATION GATHERED** dialogue lines (`[Dialogue]`, `[Feed]`, `[Mesmerize]`), and a **MISSION COMPLETE** section once completed.
- **Access & Auto-Open:** **Read Parchment** is hidden in **Pending** until the quest is accepted (accepting auto-opens `LORE_READER` when not in combat/interacting/dialog). Players can re-open the quest briefing or any unlocked dialogue/discovery parchment from **UNLOCKED PARCHMENTS** or via the **Open / Cycle Quest Parchments** keybind.
