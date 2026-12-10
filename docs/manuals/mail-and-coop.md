# Mail & Co-op

> Automatic in-game mail delivery (`RPQP`, `RPQC1`), 2–4 player co-op group sharing (60m tether), and world profile synchronization (`RPQW1`).

**English** | [Español](mail-and-coop.es.md) | [Back to README](../../README.md)

---

## In-Game Mail Flow (Automatic)

- **Sending:** Enter the recipient's `@AccountName` (and optional `To (Character)` name) in the quest editor, save, and click **Send Quest** in the quest detail pane. When `@AccountName` is already set in the editor, clicking **Send Quest** sends directly; if no recipient is set, the Mail Send pane opens with an **Optional Roleplay Message** field and a live part counter (1–6 parts via `RPQP`). Both players must be on the same megaserver (e.g. PC-NA or PC-EU) and use the same client language, and ESO blocks sending mail to your own account.
- **Arrival Announcement & Auto-Open:** When a quest mail arrives, RPQuest ingests it automatically and displays an on-screen announcement alerting the player that a new quest is waiting in **Pending** (or rejects and alerts if the quest language does not match the client). By default, **Auto-open RPQuests journal when receiving a new quest** is enabled to automatically open the **RPQuests** tab and select the newly received quest (skipped if you are in combat), and can be toggled off at the bottom of the quest list panel.
- **Accepting & Rejecting:** Clicking **Accept** activates the quest and NPC dialogues (map markers remain off by default until toggled in the quest details), and notifies the Quest Master. Clicking **Reject** declines the offer and notifies the Quest Master.
- **Completion & Failure Reporting:** When the player fulfills all mandatory objectives (or all objectives when none are mandatory, or manually completes a pure *free-form* `0/0/0` quest), or fails an active runtime condition (required stealth detection, eliminating a target outside a **Required** location radius, or co-op abandonment; pending **Required** discoveries or dialogues no longer fail the quest and instead block auto-completion until fulfilled), RPQuest automatically mails the `RPQC1` report back to the Quest Master and updates the contract's resolution in **Sent**.

---

## World Profile Sync & Compatibility Checks

- Click **Share World Profile** at the top of the quest list to send your `@Account` DLC access and `Character` discovered POI snapshot (`RPQW1`) to a `@Master`; acceptance and completion reports also piggyback your updated profile silently when fitting within ESO's 700-character mail limit.
- The Quest Master's editor shows a live non-blocking indicator (`green`: compatible, `yellow`: missing profile or different map phasing, `red`: missing DLC access) and non-blocking capture alerts.
- The player's Journal runs a local pre-flight check on Pending/Active quests to warn about missing DLCs or map phasing mismatches (suggesting switching characters).

---

## Co-op Sharing

- Enable **Allow co-op group sharing** in the **Rules & Gameplay** tab so the recipient can share an active quest via **Share with Group** (current party of 2–4 players, at any distance) or **Share with @Account** (up to 3 `@Account` names asynchronously, even before grouping up). Any player—including a Quest Master who holds `Preparing` or `Sent` quests—can receive, accept, and play a `[RPQuest:Coop]` copy.
- **First-Encounter Tether & 15s Countdown:** Co-op links start in *waiting for encounter* mode (no distance penalty while mail arrives or teammates travel). Once teammates accept the quest and meet within `<= 60m` in the same zone/instance, the 60m tether activates, all participants run the quest locally with identical progress/discovery announcements, and moving `> 60m` displays a live 15-second on-screen countdown timer (leaving the group or disconnecting transitions cleanly to individual continuation).
