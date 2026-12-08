# Mail & Co-op

> Automatic in-game mail delivery (`RPQP`, `RPQC1`), 2–4 player co-op group sharing (60m tether), and world profile synchronization (`RPQW1`).

**English** | [Español](mail-and-coop.es.md) | [Back to README](../../README.md)

---

## In-Game Mail Flow (Automatic)

- **Sending:** Enter the recipient's `@AccountName` (and optional `To (Character)` name) in the quest editor, save, and click **Send Quest** in the quest detail pane. When `@AccountName` is already set in the editor, clicking **Send Quest** sends directly; if no recipient is set, the Mail Send pane opens with an **Optional Roleplay Message** field and a live part counter (1–6 parts via `RPQP`). Both players must be on the same megaserver (e.g. PC-NA or PC-EU) and use the same client language, and ESO blocks sending mail to your own account.
- **Arrival Announcement & Auto-Open:** When a quest mail arrives, RPQuest ingests it automatically and displays an on-screen announcement alerting the player that a new quest is waiting in **Pending** (or rejects and alerts if the quest language does not match the client). By default, **Auto-open RPQuests journal when receiving a new quest** is enabled to automatically open the **RPQuests** tab and select the newly received quest (skipped if you are in combat), and can be toggled off at the bottom of the quest list panel.
- **Accepting & Rejecting:** Clicking **Accept** activates the quest and NPC dialogues (map markers remain off by default until toggled in the quest details), and notifies the Quest Master. Clicking **Reject** declines the offer and notifies the Quest Master.
- **Completion & Failure Reporting:** When the player finishes all objectives (or manually completes a *free-form* quest or one with only optional targets remaining), or fails a required condition (such as stealth, target location, or a **Required** discovery/dialogue missed at resolution), RPQuest automatically mails the `RPQC1` report back to the Quest Master and updates the contract's resolution in **Sent**.

---

## World Profile Sync & Compatibility Checks

- Click **Share World Profile** at the top of the quest list to send your `@Account` DLC access and `Character` discovered POI snapshot (`RPQW1`) to a `@Master`; acceptance and completion reports also piggyback your updated profile silently when fitting within ESO's 700-character mail limit.
- The Quest Master's editor shows a live non-blocking indicator (`green`: compatible, `yellow`: missing profile or different map phasing, `red`: missing DLC access) and non-blocking capture alerts.
- The player's Journal runs a local pre-flight check on Pending/Active quests to warn about missing DLCs or map phasing mismatches (suggesting switching characters).

---

## Co-op Group Sharing

- Enable **Allow co-op group sharing** in the **Rules & Gameplay** tab so a player can click **Share with Group** to share an active quest with 2–4 party members.
- Group members stay linked within a 60m proximity tether (with a 15-second grace warning if separated); leaving or disconnecting transitions the quest cleanly to individual continuation.
