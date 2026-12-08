return function(h)
    local RunTest = h.RunTest
    local AssertEqual = h.AssertEqual
    local AssertTrue = h.AssertTrue
    local Addon = RPQuest

    local function ResetForTutorialTest(lang)
        h.mockState.skipTutorialSeed = false
        Addon.Locale:Initialize(lang or "en")
        local sv = Addon.QuestRepository:GetDefaults()
        Addon.QuestRepository:Initialize(sv)
        return sv
    end

    RunTest("Tutorial: first-time init seeds only Pill I in Pending", function()
        local sv = ResetForTutorialTest("en")
        AssertEqual(#sv.quests, 1, "Only 1 tutorial quest should be seeded initially")
        local q1 = sv.quests[1]
        AssertEqual(q1.isTutorial, true, "Pill I must be flagged isTutorial")
        AssertEqual(q1.tutorialStep, 1, "Pill I must have tutorialStep = 1")
        AssertEqual(q1.icon, "search", "Pill I icon must be search")
        AssertEqual(Addon.QuestRepository:IsOfferedQuest(q1), true, "Pill I must start in Pending (offered)")
        AssertEqual(#(q1.targets or {}), 0, "Pill I must have 0 targets")
        AssertEqual(#(q1.discoveries or {}), 0, "Pill I must have 0 discoveries")
        AssertEqual(#(q1.dialogues or {}), 2, "Pill I must have 2 NPC dialogues")
        AssertEqual(q1.recommendHideMapAreas, true, "Pill I recommends hiding map areas")
        AssertEqual(q1.parchmentEnabled, true, "Pill I enables quest parchment")
        AssertEqual(q1.parchmentMedium, "animal_skin", "Pill I uses animal_skin parchment medium")

        local d1 = q1.dialogues[1]
        AssertEqual(d1.npcName, "Rodolphe", "Pill I dialogue 1 NPC is Rodolphe")
        AssertEqual(d1.zoneId, 3, "Pill I dialogue 1 zoneId is 3")
        AssertEqual(d1.announcementMessage, "Got information from Rodolphe", "Pill I dialogue 1 announcement")
        AssertEqual(d1.vampireAltEnabled, true, "Pill I dialogue 1 enables vampire alternative")
        AssertTrue(type(d1.vampireAltText) == "string" and d1.vampireAltText ~= "", "Pill I dialogue 1 vampireAltText set")

        local d2 = q1.dialogues[2]
        AssertEqual(d2.npcName, "Fabio Previa", "Pill I dialogue 2 NPC is Fabio Previa")
        AssertEqual(d2.zoneId, 3, "Pill I dialogue 2 zoneId is 3")
        AssertEqual(d2.poiIndex, 68, "Pill I dialogue 2 poiIndex is 68")
        AssertEqual(d2.masterPoiCompleted, true, "Pill I dialogue 2 masterPoiCompleted is true")
        AssertEqual(d2.announcementMessage, "Information gathered", "Pill I dialogue 2 announcement")
        AssertEqual(d2.parchmentEnabled, true, "Pill I dialogue 2 enables note parchment")
        AssertEqual(d2.parchmentMedium, "note", "Pill I dialogue 2 uses note medium")
        AssertEqual(d2.parchmentTitle, "A Rat Problem!", "Pill I dialogue 2 parchment title")
        AssertTrue(type(d2.parchmentBody) == "string" and string.find(d2.parchmentBody, "Near the outer wall", 1, true) ~= nil, "Pill I dialogue 2 parchment body set")
    end)

    RunTest("Tutorial: progressive seeding 1 -> 2 -> 3 on completion", function()
        local sv = ResetForTutorialTest("en")
        local q1 = sv.quests[1]
        AssertTrue(Addon.QuestRepository:AcceptOfferedQuest(q1.id), "Accept Pill I")
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        local ok1, _, comp1 = Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)
        AssertEqual(ok1, true, "Dialogue 2 triggered")
        AssertEqual(comp1, true, "Pill I completes after both dialogues")
        AssertEqual(#sv.quests, 2, "Completing Pill I should seed Pill II")

        local q2 = sv.quests[2]
        AssertEqual(q2.isTutorial, true, "Pill II isTutorial")
        AssertEqual(q2.tutorialStep, 2, "Pill II tutorialStep = 2")
        AssertEqual(q2.icon, "steal", "Pill II icon = steal")
        AssertEqual(q2.sequentialDiscoveries, true, "Pill II sequentialDiscoveries")
        AssertEqual(q2.stealthMode, Addon.Constants.STEALTH_MODE.OPTIONAL, "Pill II stealthMode = optional")
        AssertEqual(#(q2.discoveries or {}), 3, "Pill II has 3 discovery points")
        AssertEqual(Addon.QuestRepository:IsOfferedQuest(q2), true, "Pill II starts in Pending")

        AssertTrue(Addon.QuestRepository:AcceptOfferedQuest(q2.id), "Accept Pill II")
        Addon.QuestRepository:MarkDiscoveryTriggered(q2.id, 1)
        Addon.QuestRepository:MarkDiscoveryTriggered(q2.id, 2)
        local ok2, _, comp2 = Addon.QuestRepository:MarkDiscoveryTriggered(q2.id, 3)
        AssertEqual(ok2, true, "Discovery 3 triggered")
        AssertEqual(comp2, true, "Pill II completes after 3 discoveries")
        AssertEqual(#sv.quests, 3, "Completing Pill II should seed Pill III")

        local q3 = sv.quests[3]
        AssertEqual(q3.isTutorial, true, "Pill III isTutorial")
        AssertEqual(q3.tutorialStep, 3, "Pill III tutorialStep = 3")
        AssertEqual(q3.icon, "black_hand", "Pill III icon = black_hand")
        AssertEqual(#(q3.targets or {}), 2, "Pill III has 2 targets")
        AssertEqual(q3.targets[1].optional, false, "Pill III target 1 mandatory")
        AssertEqual(q3.targets[2].optional, true, "Pill III target 2 optional")
    end)

    RunTest("Tutorial: rejected or deleted pills are never re-seeded on reload", function()
        local sv = ResetForTutorialTest("en")
        local q1 = sv.quests[1]
        local rejected = Addon.QuestRepository:RejectOfferedQuest(q1.id)
        AssertEqual(rejected, true, "Reject Pill I")
        AssertEqual(#sv.quests, 0, "Quest list empty after rejecting Pill I")

        -- Simulate reload
        Addon.QuestRepository:Initialize(sv)
        AssertEqual(#sv.quests, 0, "Rejected Pill I must not be re-seeded on reload")

        -- Now test deleting Pill II after Pill I was completed
        local sv2 = ResetForTutorialTest("en")
        local p1 = sv2.quests[1]
        Addon.QuestRepository:AcceptOfferedQuest(p1.id)
        Addon.QuestRepository:MarkDialogueTriggered(p1.id, 1)
        Addon.QuestRepository:MarkDialogueTriggered(p1.id, 2)
        local p2 = sv2.quests[2]
        AssertTrue(p2 ~= nil, "Pill II seeded")
        AssertTrue(Addon.QuestRepository:DeleteQuest(p2.id), "Delete Pill II")
        Addon.QuestRepository:Initialize(sv2)
        AssertEqual(#sv2.quests, 1, "Deleted Pill II must not be re-seeded on reload")
    end)

    RunTest("Tutorial: resolving tutorial quests never triggers outbound mail", function()
        local origSendMail = _G.SendMail
        local mailCalls = 0
        _G.SendMail = function()
            mailCalls = mailCalls + 1
        end
        Addon.MailTransport:Initialize()

        local sv = ResetForTutorialTest("en")
        local q1 = sv.quests[1]
        q1.senderDisplayName = "@SomeMaster"
        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)
        local q2 = sv.quests[2]
        q2.senderDisplayName = "@SomeMaster"
        Addon.QuestRepository:RejectOfferedQuest(q2.id)

        _G.SendMail = origSendMail
        AssertEqual(mailCalls, 0, "Tutorial quests must never trigger SendMail")
    end)

    RunTest("Tutorial: canon contract test (schema, migration, clone, en/es keys)", function()
        local expectedSchema = Addon.Constants.QUEST_SCHEMA.CURRENT_VERSION
        local langs = { "en", "es" }
        local requiredKeys = {
            "TUTORIAL_SENDER_NAME", "TUTORIAL_MAP_DAGGERFALL",
            "TUTORIAL_1_TITLE", "TUTORIAL_1_DESC", "TUTORIAL_1_NPC_1_NAME", "TUTORIAL_1_NPC_1_CLUE",
            "TUTORIAL_1_NPC_1_RESPONSE", "TUTORIAL_1_NPC_1_ANNOUNCE", "TUTORIAL_1_NPC_1_VAMPIRE_ALT",
            "TUTORIAL_1_NPC_2_NAME", "TUTORIAL_1_NPC_2_CLUE", "TUTORIAL_1_NPC_2_RESPONSE",
            "TUTORIAL_1_NPC_2_ANNOUNCE", "TUTORIAL_1_NPC_2_PARCHMENT_TITLE", "TUTORIAL_1_NPC_2_PARCHMENT_BODY",
            "TUTORIAL_1_COMPLETION_MSG",
            "TUTORIAL_2_TITLE", "TUTORIAL_2_DESC", "TUTORIAL_2_DISC_1_MSG",
            "TUTORIAL_2_DISC_2_MSG", "TUTORIAL_2_DISC_3_MSG", "TUTORIAL_2_COMPLETION_MSG",
            "TUTORIAL_3_TITLE", "TUTORIAL_3_DESC", "TUTORIAL_3_TARGET_1_NAME",
            "TUTORIAL_3_TARGET_1_MSG", "TUTORIAL_3_TARGET_1_LOC_MSG",
            "TUTORIAL_3_TARGET_2_NAME", "TUTORIAL_3_TARGET_2_MSG", "TUTORIAL_3_COMPLETION_MSG",
        }

        for _, lang in ipairs(langs) do
            Addon.Locale:Initialize(lang)
            for _, key in ipairs(requiredKeys) do
                local val = Addon.Locale:Get(key)
                AssertTrue(type(val) == "string" and val ~= "" and val ~= key, "Missing/empty locale key " .. key .. " in " .. lang)
            end

            local sv = Addon.QuestRepository:GetDefaults()
            Addon.QuestRepository:Initialize(sv)
            for step = 1, 3 do
                local q = Addon.TutorialQuest:BuildQuestRecordForStep(Addon.QuestRepository, step, 100 + step)
                AssertEqual(q.schemaVersion, expectedSchema, "Step " .. step .. " must match CURRENT_VERSION")
                local _, didMigrate = Addon.QuestMigration:MigrateQuestRecord(q)
                AssertEqual(didMigrate, false, "Step " .. step .. " must not have pending migrations")
                AssertEqual(q.needsMigration, nil, "Step " .. step .. " must not need migration")
            end
        end
    end)

    RunTest("Tutorial: canonical resync preserves runtime progress on existing tutorial", function()
        local sv = ResetForTutorialTest("en")
        local q1 = sv.quests[1]
        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        q1.title = "Old Outdated Tutorial Title"
        q1.schemaVersion = 3

        Addon.Locale:Initialize("es")
        Addon.QuestRepository:Initialize(sv)

        local refreshed = Addon.QuestRepository:GetQuestById(q1.id)
        AssertEqual(refreshed.schemaVersion, Addon.Constants.QUEST_SCHEMA.CURRENT_VERSION, "Refreshed schemaVersion")
        AssertEqual(refreshed.title, Addon.Locale:Get("TUTORIAL_1_TITLE"), "Title refreshed to active locale")
        AssertEqual(refreshed.dialogues[1].executed, true, "Dialogue 1 executed state preserved")
        AssertEqual(refreshed.dialogues[2].executed, false, "Dialogue 2 unexecuted state preserved")
        AssertEqual(refreshed.completed, false, "Completed state preserved")
    end)

    RunTest("Tutorial: Copy-to-Preparing allowed on tutorials, rejected on normal received quests", function()
        local sv = ResetForTutorialTest("en")
        local q1 = sv.quests[1]
        local copy, err = Addon.QuestRepository:DuplicateQuest(q1.id)
        AssertTrue(copy ~= nil, "Copy tutorial quest succeeds: " .. tostring(err))
        AssertEqual(copy.role, Addon.Constants.QUEST_ROLE.PREPARED, "Copy is PREPARED")
        AssertEqual(copy.lifecycle, Addon.Constants.QUEST_LIFECYCLE.DRAFT, "Copy is DRAFT in Preparing")
        AssertEqual(copy.isTutorial, nil, "Copy clears isTutorial flag")
        AssertEqual(copy.tutorialStep, nil, "Copy clears tutorialStep")

        local normalReceived = Addon.QuestRepository:BuildQuestRecord(999, "External", "Desc", {}, {
            senderDisplayName = "@ExternalGM",
            status = Addon.Constants.QUEST_STATUS.OFFERED,
        }, Addon.Constants.QUEST_ROLE.RECEIVED)
        table.insert(sv.quests, normalReceived)
        Addon.QuestRepository._questById[normalReceived.id] = normalReceived

        local denied, deniedErr = Addon.QuestRepository:DuplicateQuest(normalReceived.id)
        AssertEqual(denied, nil, "Normal received quest cannot be copied")
        AssertTrue(type(deniedErr) == "string" and deniedErr ~= "", "Error message returned for normal received quest")
    end)

    RunTest("Tutorial: EN/ES target names and Daggerfall dialogue matching", function()
        local sv = ResetForTutorialTest("es")
        local q1 = sv.quests[1]
        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        local match1 = Addon.QuestRepository:FindDialogueForActiveQuest("Rodolphe^m", 3)
        AssertTrue(match1 ~= nil, "Pill I dialogue matches Rodolphe in zone 3")
        local match2 = Addon.QuestRepository:FindDialogueForActiveQuest("Fabio Previa^m", 3)
        AssertTrue(match2 ~= nil, "Pill I dialogue matches Fabio Previa in zone 3")

        local q3 = Addon.TutorialQuest:BuildQuestRecordForStep(Addon.QuestRepository, 3, 500)
        AssertEqual(q3.targets[1].name, "Rata", "ES target 1 is Rata")
        AssertEqual(q3.targets[2].name, "Oveja", "ES target 2 is Oveja")

        Addon.Locale:Initialize("en")
        local q3en = Addon.TutorialQuest:BuildQuestRecordForStep(Addon.QuestRepository, 3, 501)
        AssertEqual(q3en.targets[1].name, "Rat", "EN target 1 is Rat")
        AssertEqual(q3en.targets[2].name, "Sheep", "EN target 2 is Sheep")
    end)

    RunTest("Tutorial: JournalDetailPane shows Copy on tutorial pills and hides on regular received", function()
        local sv = ResetForTutorialTest("en")
        Addon.JournalTab:Initialize()
        local q1 = sv.quests[1]
        Addon.JournalTab:SelectQuest(q1.id)
        AssertEqual(Addon.JournalTab.btnCopy:IsHidden(), false, "Copy button visible on offered tutorial pill")
        AssertEqual(Addon.JournalTab.btnRejectOffered:IsHidden(), true, "Reject button hidden on offered tutorial pill")
        AssertEqual(Addon.JournalTab:ConfirmAbandonQuest(q1.id), true, "Offered tutorial pill can be abandoned")

        local normalReceived = Addon.QuestRepository:BuildQuestRecord(998, "External", "Desc", {}, {
            senderDisplayName = "@ExternalGM",
            status = Addon.Constants.QUEST_STATUS.OFFERED,
        }, Addon.Constants.QUEST_ROLE.RECEIVED)
        table.insert(sv.quests, normalReceived)
        Addon.QuestRepository._questById[normalReceived.id] = normalReceived
        Addon.JournalTab:SelectQuest(normalReceived.id)
        AssertEqual(Addon.JournalTab.btnCopy:IsHidden(), true, "Copy button hidden on regular received quest")
        AssertEqual(Addon.JournalTab.btnRejectOffered:IsHidden(), false, "Reject button visible on regular offered quest")
        AssertEqual(Addon.JournalTab:ConfirmAbandonQuest(normalReceived.id), false, "Regular offered quest cannot be abandoned")
        AssertEqual(Addon.JournalTab.btnReset:IsHidden(), true, "Reset button hidden on regular received quest")

        -- Completed tutorial pill shows Reset button and can be replayed
        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)
        Addon.JournalTab:SelectQuest(q1.id)
        AssertEqual(Addon.JournalTab.btnReset:IsHidden(), false, "Reset button visible on completed tutorial pill")
        AssertEqual(Addon.JournalTab.btnCopy:IsHidden(), false, "Copy button visible on completed tutorial pill")

        local resetOk = Addon.QuestRepository:ResetQuest(q1.id)
        AssertEqual(resetOk, true, "Completed tutorial pill resets cleanly")
        AssertEqual(q1.completed, false, "Reset clears completed flag")
        AssertEqual(q1.dialogues[1].executed, false, "Reset clears dialogue 1 executed flag")
        AssertEqual(#sv.quests, 3, "Resetting Pill I does not duplicate Pill II")
    end)

    RunTest("Showcase: all 7 locales use RPQuest Showcase branding in step titles", function()
        local allLangs = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        for _, lang in ipairs(allLangs) do
            Addon.Locale:Initialize(lang)
            for step = 1, 3 do
                local title = Addon.Locale:Get("TUTORIAL_" .. step .. "_TITLE")
                AssertTrue(
                    type(title) == "string" and string.find(title, "RPQuest Showcase", 1, true) ~= nil,
                    "Expected 'RPQuest Showcase' in TUTORIAL_" .. step .. "_TITLE for " .. lang .. ", got: " .. tostring(title)
                )
            end
        end
        Addon.Locale:Initialize("en")
    end)

    RunTest("Showcase: version change (including patch) resets showcase but preserves copied quests", function()
        local origVersion = Addon.Constants.METADATA.VERSION
        Addon.Constants.METADATA.VERSION = "1.15.0"

        local sv = ResetForTutorialTest("en")
        AssertEqual(sv.tutorialState.lastShowcaseVersion, "1.15.0", "Initial version persisted")

        local q1 = sv.quests[1]
        local copied = Addon.QuestRepository:DuplicateQuest(q1.id)
        AssertTrue(copied ~= nil, "Copied quest created")
        AssertEqual(copied.isTutorial, nil, "Copied quest has isTutorial == nil")

        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)
        AssertEqual(#sv.quests, 3, "q1 (completed) + copied + q2 (offered)")

        -- Reload with same version preserves progress
        Addon.QuestRepository:Initialize(sv)
        AssertEqual(#sv.quests, 3, "Same version preserves all quests")
        AssertEqual(sv.tutorialState.steps[1].resolved, true, "Same version preserves step 1 resolved state")

        -- Patch bump triggers reset of isTutorial quests only
        Addon.Constants.METADATA.VERSION = "1.15.1"
        Addon.QuestRepository:Initialize(sv)

        AssertEqual(sv.tutorialState.lastShowcaseVersion, "1.15.1", "Updated version persisted")
        AssertEqual(#sv.quests, 2, "Old showcase quests removed; copied quest + fresh Step 1 remain")
        AssertEqual(sv.tutorialState.steps[2], nil, "Old step 2 state cleared")

        local foundCopied, foundFreshStep1 = false, false
        for _, q in ipairs(sv.quests) do
            if q.id == copied.id then
                foundCopied = true
                AssertEqual(q.isTutorial, nil, "Copied quest remains non-tutorial")
            elseif q.isTutorial == true then
                foundFreshStep1 = true
                AssertEqual(q.tutorialStep, 1, "Freshly seeded showcase is Step 1")
                AssertEqual(Addon.QuestRepository:IsOfferedQuest(q), true, "Fresh Step 1 starts as OFFERED")
            end
        end
        AssertTrue(foundCopied, "Copied quest preserved across version reset")
        AssertTrue(foundFreshStep1, "Fresh Step 1 seeded after version reset")

        -- Legacy savedVars without lastShowcaseVersion also resets and seeds Step 1
        sv.tutorialState.lastShowcaseVersion = nil
        Addon.QuestRepository:RejectOfferedQuest(sv.quests[2].id)
        Addon.QuestRepository:Initialize(sv)
        AssertEqual(sv.tutorialState.lastShowcaseVersion, "1.15.1", "Legacy nil version updated")
        AssertEqual(#sv.quests, 2, "Legacy nil version re-seeds Step 1 while keeping copied quest")

        Addon.Constants.METADATA.VERSION = origVersion
    end)

    RunTest("Tutorial: ResetTutorial clears tutorial state/quests, clears activeQuestId, preserves user quests, and re-seeds Step 1", function()
        local sv = ResetForTutorialTest("en")
        local q1 = sv.quests[1]
        local copied = Addon.QuestRepository:DuplicateQuest(q1.id)
        AssertTrue(copied ~= nil, "Copied quest created")

        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)
        local q2 = sv.quests[3]
        AssertTrue(q2 ~= nil and q2.tutorialStep == 2, "Step 2 seeded")
        Addon.QuestRepository:AcceptOfferedQuest(q2.id)
        AssertEqual(sv.activeQuestId, q2.id, "Step 2 is activeQuestId")

        local resetQuest = Addon.TutorialQuest:ResetTutorial(Addon.QuestRepository)
        AssertTrue(resetQuest ~= nil, "ResetTutorial returns freshly seeded Step 1")
        AssertEqual(resetQuest.isTutorial, true, "Fresh quest is tutorial")
        AssertEqual(resetQuest.tutorialStep, 1, "Fresh quest is Step 1")
        AssertEqual(sv.activeQuestId, nil, "activeQuestId cleared when pointing to deleted tutorial quest")
        AssertEqual(sv.tutorialState.steps[2], nil, "Step 2 state cleared")
        AssertEqual(sv.tutorialState.steps[1].seeded, true, "Step 1 state re-seeded")
        AssertEqual(#sv.quests, 2, "Only copied quest and fresh Step 1 remain")
    end)

    RunTest("Tutorial: UI reset button opens confirmation dialog and resets on confirm (all 7 locales)", function()
        local allLangs = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        for _, lang in ipairs(allLangs) do
            Addon.Locale:Initialize(lang)
            for _, key in ipairs({ "BTN_RESET_TUTORIAL", "DLG_RESET_TUTORIAL_TITLE", "DLG_RESET_TUTORIAL_TEXT" }) do
                local val = Addon.Locale:Get(key)
                AssertTrue(type(val) == "string" and val ~= "" and val ~= key, "Missing/empty " .. key .. " in " .. lang)
            end
        end

        local sv = ResetForTutorialTest("en")
        Addon.JournalTab:Initialize()
        local btn = Addon.JournalTab.resetTutorialBtn
        AssertTrue(btn ~= nil, "resetTutorialBtn created in left column")
        AssertEqual(btn:IsHidden(), false, "resetTutorialBtn is visible")

        local shownDialogName = nil
        local origShowDialog = _G.ZO_Dialogs_ShowDialog
        _G.ZO_Dialogs_ShowDialog = function(name)
            shownDialogName = name
        end
        btn:GetHandler("OnClicked")()
        _G.ZO_Dialogs_ShowDialog = origShowDialog

        AssertEqual(shownDialogName, "RPQUEST_RESET_TUTORIAL", "Clicking resetTutorialBtn opens RPQUEST_RESET_TUTORIAL dialog")
        local dlg = _G.ESO_Dialogs["RPQUEST_RESET_TUTORIAL"]
        AssertTrue(dlg ~= nil and dlg.buttons and dlg.buttons[1] and dlg.buttons[1].callback, "Confirmation dialog registered with confirm callback")

        local q1 = sv.quests[1]
        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)
        AssertEqual(#sv.quests, 2, "Step 1 + Step 2 present before dialog confirm")

        dlg.buttons[1].callback()
        AssertEqual(#sv.quests, 1, "Confirming dialog resets tutorial back to Step 1")
        AssertEqual(sv.quests[1].tutorialStep, 1, "Remaining tutorial quest is Step 1")
    end)
end
