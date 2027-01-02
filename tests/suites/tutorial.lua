return function(h)
    local RunTest = h.RunTest
    local AssertEqual = h.AssertEqual
    local AssertTrue = h.AssertTrue
    local Addon = RPQuest

    local function ResetForShowcaseTest(lang)
        h.mockState.skipTutorialSeed = false
        Addon.Locale:Initialize(lang or "en")
        local sv = Addon.QuestRepository:GetDefaults()
        Addon.QuestRepository:Initialize(sv)
        return sv
    end

    RunTest("Showcase: first-time init seeds all 3 showcase quests directly in SHOWCASE", function()
        local sv = ResetForShowcaseTest("en")
        AssertEqual(#sv.quests, 3, "All 3 showcase quests should be seeded initially")

        local q1, q2, q3 = sv.quests[1], sv.quests[2], sv.quests[3]
        for idx, q in ipairs({ q1, q2, q3 }) do
            AssertEqual(q.isTutorial, true, "Showcase " .. idx .. " must be flagged isTutorial")
            AssertEqual(q.tutorialStep, idx, "Showcase " .. idx .. " must have tutorialStep = " .. idx)
            AssertEqual(q.role, Addon.Constants.QUEST_ROLE.RECEIVED, "Showcase " .. idx .. " uses RECEIVED role")
            AssertEqual(q.lifecycle, Addon.Constants.QUEST_LIFECYCLE.RECEIVED, "Showcase " .. idx .. " uses RECEIVED lifecycle")
            AssertEqual(q.resolution, nil, "Showcase " .. idx .. " starts with nil resolution")
            AssertEqual(Addon.QuestRepository:IsOfferedQuest(q), true, "Showcase " .. idx .. " starts offered/pending")
            AssertEqual(Addon.JournalQuestList:GetQuestSectionKey(q), "showcase", "Showcase " .. idx .. " maps to showcase section")
        end

        AssertEqual(Addon.TutorialQuest.SHOWCASE_VERSION, "2.0.0", "Showcase version must be 2.0.0")
        AssertEqual(q1.icon, "search", "Showcase 1 icon must be search")
        AssertEqual(#(q1.targets or {}), 0, "Showcase 1 must have 0 targets")
        AssertEqual(#(q1.discoveries or {}), 2, "Showcase 1 must have 2 discoveries")
        AssertEqual(#(q1.dialogues or {}), 2, "Showcase 1 must have 2 NPC dialogues")
        AssertEqual(q1.recommendHideMapAreas, true, "Showcase 1 recommends hiding map areas")
        AssertEqual(q1.parchmentEnabled, true, "Showcase 1 enables quest parchment")
        AssertEqual(q1.parchmentMedium, "animal_skin", "Showcase 1 uses animal_skin parchment medium")

        local disc1 = q1.discoveries[1]
        AssertEqual(disc1.radius, 2350, "Showcase 1 discovery 1 radius is Small (2350)")
        AssertEqual(disc1.poiIndex, 35, "Showcase 1 discovery 1 poiIndex is 35")
        AssertEqual(disc1.masterPoiCompleted, true, "Showcase 1 discovery 1 masterPoiCompleted is true")

        local disc2 = q1.discoveries[2]
        AssertEqual(disc2.radius, 800, "Showcase 1 discovery 2 radius is Tiny (800)")
        AssertEqual(disc2.poiIndex, 35, "Showcase 1 discovery 2 poiIndex is 35")
        AssertEqual(disc2.masterPoiCompleted, true, "Showcase 1 discovery 2 masterPoiCompleted is true")
        AssertEqual(disc2.parchmentEnabled, true, "Showcase 1 discovery 2 enables unlockable parchment")
        AssertEqual(disc2.parchmentMedium, "note", "Showcase 1 discovery 2 uses note medium")
        AssertEqual(disc2.parchmentTitle, "A Call from Fabio Previa", "Showcase 1 discovery 2 parchment title")
        AssertTrue(type(disc2.parchmentBody) == "string" and string.find(disc2.parchmentBody, "Battlemaster Ryvin", 1, true) ~= nil, "Showcase 1 discovery 2 parchment body set")

        local d1 = q1.dialogues[1]
        AssertEqual(d1.npcName, "Rodolphe", "Showcase 1 dialogue 1 NPC is Rodolphe")
        AssertEqual(d1.zoneId, 3, "Showcase 1 dialogue 1 zoneId is 3")
        AssertEqual(d1.announcementMessage, "Got information from Rodolphe", "Showcase 1 dialogue 1 announcement")
        AssertEqual(d1.vampireAltEnabled, true, "Showcase 1 dialogue 1 enables vampire alternative")
        AssertTrue(type(d1.vampireAltText) == "string" and d1.vampireAltText ~= "", "Showcase 1 dialogue 1 vampireAltText set")

        local d2 = q1.dialogues[2]
        AssertEqual(d2.npcName, "Fabio Previa", "Showcase 1 dialogue 2 NPC is Fabio Previa")
        AssertEqual(d2.zoneId, 3, "Showcase 1 dialogue 2 zoneId is 3")
        AssertEqual(d2.poiIndex, 68, "Showcase 1 dialogue 2 poiIndex is 68")
        AssertEqual(d2.masterPoiCompleted, true, "Showcase 1 dialogue 2 masterPoiCompleted is true")
        AssertEqual(d2.announcementMessage, "You got the note", "Showcase 1 dialogue 2 announcement")
        AssertEqual(d2.parchmentEnabled, true, "Showcase 1 dialogue 2 enables note parchment")
        AssertEqual(d2.parchmentMedium, "note", "Showcase 1 dialogue 2 uses note medium")
        AssertEqual(d2.parchmentTitle, "Rats!", "Showcase 1 dialogue 2 parchment title")
        AssertTrue(type(d2.parchmentBody) == "string" and string.find(d2.parchmentBody, "Near the outer wall", 1, true) ~= nil, "Showcase 1 dialogue 2 parchment body set")

        AssertEqual(q2.icon, "steal", "Showcase 2 icon = steal")
        AssertEqual(q2.sequentialDiscoveries, true, "Showcase 2 sequentialDiscoveries")
        AssertEqual(q2.stealthMode, Addon.Constants.STEALTH_MODE.OPTIONAL, "Showcase 2 stealthMode = optional")
        AssertEqual(q2.parchmentEnabled, true, "Showcase 2 enables quest parchment")
        AssertEqual(q2.parchmentMedium, "scroll", "Showcase 2 uses scroll parchment medium")
        AssertEqual(#(q2.discoveries or {}), 3, "Showcase 2 has 3 discovery points")

        AssertEqual(q3.icon, "black_hand", "Showcase 3 icon = black_hand")
        AssertEqual(q3.parchmentEnabled, true, "Showcase 3 enables quest parchment")
        AssertEqual(q3.parchmentMedium, "bloody_yellowed_paper", "Showcase 3 uses bloody_yellowed_paper parchment medium")
        AssertEqual(#(q3.targets or {}), 2, "Showcase 3 has 2 targets")
        AssertEqual(q3.targets[1].optional, false, "Showcase 3 target 1 mandatory")
        AssertEqual(q3.targets[1].areaRadius, 0.0235, "Showcase 3 target 1 uses Small areaRadius")
        AssertEqual(q3.targets[1].radius, 2350, "Showcase 3 target 1 uses Small radius")
        AssertEqual(q3.targets[2].optional, true, "Showcase 3 target 2 optional")
        AssertEqual(q3.targets[2].areaRadius, 0.0235, "Showcase 3 target 2 uses Small areaRadius")
        AssertEqual(q3.targets[2].radius, 2350, "Showcase 3 target 2 uses Small radius")
    end)

    RunTest("Showcase: quests stay in SHOWCASE on activate and complete, and deleted ones stay deleted until version bump", function()
        local sv = ResetForShowcaseTest("en")
        local q1 = sv.quests[1]
        AssertEqual(Addon.QuestRepository:SetActiveQuest(q1.id), false, "Unaccepted showcase quest cannot be activated before accepting")
        AssertTrue(Addon.QuestRepository:AcceptOfferedQuest(q1.id), "Accept Showcase 1")
        AssertEqual(Addon.JournalQuestList:GetQuestSectionKey(q1), "showcase", "Active showcase quest stays in showcase")

        Addon.QuestRepository:MarkDiscoveryTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDiscoveryTriggered(q1.id, 2)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        local ok1, _, comp1 = Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)
        AssertEqual(ok1, true, "Dialogue 2 triggered")
        AssertEqual(comp1, true, "Showcase 1 completes after all discoveries and dialogues")
        AssertEqual(q1.completed, true, "Showcase 1 marked completed")
        AssertEqual(Addon.JournalQuestList:GetQuestSectionKey(q1), "showcase", "Completed showcase quest stays in showcase")
        AssertEqual(#sv.quests, 3, "Completing Showcase 1 does not seed extra quests")

        local q2 = sv.quests[2]
        AssertTrue(Addon.QuestRepository:DeleteQuest(q2.id), "Delete Showcase 2")
        Addon.QuestRepository:Initialize(sv)
        AssertEqual(#sv.quests, 2, "Deleted showcase quest is not re-seeded on same-version reload")
    end)

    RunTest("Showcase: resolving showcase quests never triggers outbound mail", function()
        local origSendMail = _G.SendMail
        local mailCalls = 0
        _G.SendMail = function()
            mailCalls = mailCalls + 1
        end
        Addon.MailTransport:Initialize()

        local sv = ResetForShowcaseTest("en")
        local q1 = sv.quests[1]
        q1.senderDisplayName = "@SomeMaster"
        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)

        _G.SendMail = origSendMail
        AssertEqual(mailCalls, 0, "Showcase quests must never trigger SendMail")
    end)

    RunTest("Showcase: canon contract test (schema, migration, en/es keys)", function()
        local expectedSchema = Addon.Constants.QUEST_SCHEMA.CURRENT_VERSION
        local langs = { "en", "es" }
        local requiredKeys = {
            "SECTION_SHOWCASE_QUESTS",
            "TUTORIAL_SENDER_NAME", "TUTORIAL_MAP_DAGGERFALL",
            "TUTORIAL_1_TITLE", "TUTORIAL_1_DESC", "TUTORIAL_1_DISC_1_MSG", "TUTORIAL_1_DISC_2_MSG",
            "TUTORIAL_1_DISC_2_PARCHMENT_TITLE", "TUTORIAL_1_DISC_2_PARCHMENT_BODY",
            "TUTORIAL_1_NPC_1_NAME", "TUTORIAL_1_NPC_1_CLUE",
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

            for step = 1, 3 do
                local q = Addon.TutorialQuest:BuildQuestRecordForStep(Addon.QuestRepository, step, 100 + step)
                AssertEqual(q.schemaVersion, expectedSchema, "Step " .. step .. " must match CURRENT_VERSION")
                local _, didMigrate = Addon.QuestMigration:MigrateQuestRecord(q)
                AssertEqual(didMigrate, false, "Step " .. step .. " must not have pending migrations")
                AssertEqual(q.needsMigration, nil, "Step " .. step .. " must not need migration")
            end
        end
    end)

    RunTest("Showcase: Edit persists locally across reloads, Reset preserves local edits, METADATA.VERSION bump preserves edits, and SHOWCASE_VERSION bump overwrites", function()
        local origMetaVersion = Addon.Constants.METADATA.VERSION
        local origShowcaseVersion = Addon.TutorialQuest.SHOWCASE_VERSION
        Addon.Constants.METADATA.VERSION = "1.15.0"
        Addon.TutorialQuest.SHOWCASE_VERSION = "1.0.0"

        local sv = ResetForShowcaseTest("en")
        AssertEqual(sv.tutorialState.lastShowcaseVersion, "1.0.0", "Initial showcase version persisted")

        local q1 = sv.quests[1]
        local copied = Addon.QuestRepository:DuplicateQuest(q1.id)
        AssertTrue(copied ~= nil, "Copied quest created")
        AssertEqual(copied.isTutorial, nil, "Copied quest has isTutorial == nil")

        local draft, err = Addon.QuestRepository:LoadQuestIntoDraft(q1.id)
        AssertTrue(draft ~= nil, "LoadQuestIntoDraft succeeds on showcase quest: " .. tostring(err))
        local edited = Addon.QuestRepository:SaveDraft("Custom Showcase Title", "Custom edited description")
        AssertTrue(edited ~= nil, "SaveDraft succeeds on showcase quest")
        AssertEqual(edited.id, q1.id, "Editing showcase quest updates it in place")
        AssertEqual(edited.isTutorial, true, "Edited showcase quest retains isTutorial flag")
        AssertEqual(Addon.JournalQuestList:GetQuestSectionKey(edited), "showcase", "Edited showcase quest remains in SHOWCASE")

        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        Addon.QuestRepository:MarkDiscoveryTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDiscoveryTriggered(q1.id, 2)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)
        AssertEqual(q1.completed, true, "Edited showcase quest completed")

        -- Same-version reload preserves local edits and progress
        Addon.QuestRepository:Initialize(sv)
        local reloaded = Addon.QuestRepository:GetQuestById(q1.id)
        AssertEqual(reloaded.title, "Custom Showcase Title", "Same-version reload preserves edited title")
        AssertEqual(reloaded.description, "Custom edited description", "Same-version reload preserves edited description")
        AssertEqual(reloaded.completed, true, "Same-version reload preserves completion progress")

        -- Reset clears progress, deactivates, and returns showcase quest to unaccepted state while preserving local edits
        local resetOk = Addon.QuestRepository:ResetQuest(q1.id)
        AssertEqual(resetOk, true, "ResetQuest succeeds on showcase quest")
        AssertEqual(reloaded.completed, false, "Reset clears completed flag")
        AssertEqual(reloaded.dialogues[1].executed, false, "Reset clears dialogue 1 executed flag")
        AssertEqual(reloaded.resolution, nil, "Reset returns showcase quest resolution to nil")
        AssertEqual(Addon.QuestRepository:IsOfferedQuest(reloaded), true, "Reset returns showcase quest to unaccepted/offered state")
        AssertEqual(Addon.QuestRepository:GetActiveQuest(), nil, "Reset deactivates showcase quest")
        AssertEqual(reloaded.title, "Custom Showcase Title", "Reset preserves local title edit")
        AssertEqual(reloaded.description, "Custom edited description", "Reset preserves local description edit")

        -- Addon METADATA.VERSION bump must NOT overwrite edited showcase quests
        Addon.Constants.METADATA.VERSION = "1.15.1"
        Addon.QuestRepository:Initialize(sv)
        AssertEqual(sv.tutorialState.lastShowcaseVersion, "1.0.0", "lastShowcaseVersion stays decoupled from METADATA.VERSION")
        local afterMetaBump = Addon.QuestRepository:GetQuestById(q1.id)
        AssertEqual(afterMetaBump.title, "Custom Showcase Title", "METADATA.VERSION bump preserves local showcase title edit")
        AssertEqual(afterMetaBump.description, "Custom edited description", "METADATA.VERSION bump preserves local showcase description edit")

        -- SHOWCASE_VERSION bump overwrites showcase quests with official definitions while preserving copied/user quests
        Addon.TutorialQuest.SHOWCASE_VERSION = "1.0.1"
        Addon.QuestRepository:Initialize(sv)
        AssertEqual(sv.tutorialState.lastShowcaseVersion, "1.0.1", "Updated showcase version persisted")
        AssertEqual(#sv.quests, 4, "1 copied quest + 3 fresh official showcase quests")

        local foundCopied, freshShowcaseCount = false, 0
        for _, q in ipairs(sv.quests) do
            if q.id == copied.id then
                foundCopied = true
                AssertEqual(q.isTutorial, nil, "Copied quest remains non-tutorial")
            elseif q.isTutorial == true then
                freshShowcaseCount = freshShowcaseCount + 1
                if q.tutorialStep == 1 then
                    AssertEqual(q.title, Addon.Locale:Get("TUTORIAL_1_TITLE"), "Showcase 1 overwritten with official title on version bump")
                end
            end
        end
        AssertTrue(foundCopied, "Copied quest preserved across version bump")
        AssertEqual(freshShowcaseCount, 3, "All 3 official showcase quests re-seeded on version bump")

        Addon.Constants.METADATA.VERSION = origMetaVersion
        Addon.TutorialQuest.SHOWCASE_VERSION = origShowcaseVersion
    end)

    RunTest("Showcase: Copy-to-Preparing allowed on showcase quests, rejected on normal received quests", function()
        local sv = ResetForShowcaseTest("en")
        local q1 = sv.quests[1]
        local copy, err = Addon.QuestRepository:DuplicateQuest(q1.id)
        AssertTrue(copy ~= nil, "Copy showcase quest succeeds: " .. tostring(err))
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

    RunTest("Showcase: EN/ES target names and Daggerfall dialogue matching", function()
        local sv = ResetForShowcaseTest("es")
        local q1 = sv.quests[1]
        Addon.QuestRepository:AcceptOfferedQuest(q1.id)
        local match1 = Addon.QuestRepository:FindDialogueForActiveQuest("Rodolphe^m", 3)
        AssertTrue(match1 ~= nil, "Showcase 1 dialogue matches Rodolphe in zone 3")
        local match2 = Addon.QuestRepository:FindDialogueForActiveQuest("Fabio Previa^m", 3)
        AssertTrue(match2 ~= nil, "Showcase 1 dialogue matches Fabio Previa in zone 3")

        local q3 = Addon.TutorialQuest:BuildQuestRecordForStep(Addon.QuestRepository, 3, 500)
        AssertEqual(q3.targets[1].name, "Rata", "ES target 1 is Rata")
        AssertEqual(q3.targets[2].name, "Oveja", "ES target 2 is Oveja")

        Addon.Locale:Initialize("en")
        local q3en = Addon.TutorialQuest:BuildQuestRecordForStep(Addon.QuestRepository, 3, 501)
        AssertEqual(q3en.targets[1].name, "Rat", "EN target 1 is Rat")
        AssertEqual(q3en.targets[2].name, "Sheep", "EN target 2 is Sheep")
    end)

    RunTest("Showcase: Pending state, Accept auto-opens parchment, Reset returns to unaccepted", function()
        local sv = ResetForShowcaseTest("en")
        Addon.JournalTab:Initialize()
        local tab = Addon.JournalTab
        AssertEqual(tab.resetTutorialBtn, nil, "resetTutorialBtn removed from JournalTab")
        AssertEqual(_G.ESO_Dialogs["RPQUEST_RESET_TUTORIAL"], nil, "RPQUEST_RESET_TUTORIAL dialog removed")

        local q1 = sv.quests[1]
        tab:SelectQuest(q1.id)
        AssertEqual(tab.detailStatus:GetText(), Addon.Locale:Get("STATUS_PENDING"), "Showcase 1 starts Pending")
        AssertEqual(tab.btnAcceptOffered:IsHidden(), false, "Accept Offered visible on unaccepted showcase quest")
        AssertEqual(tab.btnRejectOffered:IsHidden(), true, "Reject Offered hidden on unaccepted showcase quest")
        AssertEqual(tab.abandonQuestDescriptor.visible(), false, "Abandon hidden on unaccepted showcase quest")
        AssertEqual(tab.abandonQuestDescriptor.enabled(), false, "Abandon disabled on unaccepted showcase quest")
        AssertEqual(tab:ConfirmAbandonQuest(q1.id), false, "ConfirmAbandonQuest blocked on unaccepted showcase quest")
        local rejOk, rejQ = Addon.QuestRepository:RejectOfferedQuest(q1.id)
        AssertEqual(rejOk, false, "RejectOfferedQuest blocked on showcase quest")
        AssertEqual(rejQ, nil, "RejectOfferedQuest returns nil on showcase quest")
        AssertTrue(Addon.QuestRepository:GetQuestById(q1.id) ~= nil, "Showcase quest remains in repository after RejectOfferedQuest")
        AssertEqual(tab.btnReadParchment:IsHidden(), true, "Read Parchment hidden before accepting Showcase 1")
        AssertEqual(tab.btnActivate:IsHidden(), true, "Activate hidden before accepting showcase quest")
        AssertEqual(tab.btnEdit:IsHidden(), true, "Edit hidden before accepting showcase quest")
        AssertEqual(tab.btnReset:IsHidden(), true, "Reset hidden before accepting showcase quest")
        AssertEqual(tab.btnCopy:IsHidden(), false, "Copy visible on showcase quest")
        AssertEqual(tab.btnSendDirect:IsHidden(), true, "Send Direct hidden on showcase quest")

        -- Accepting Showcase 1 auto-opens parchment and reveals Read Parchment / Activate / Edit / Reset
        h.mockState.loreReaderCalls = {}
        local accepted = tab:AcceptSelectedOfferedQuest()
        AssertEqual(accepted, true, "AcceptSelectedOfferedQuest succeeds on Showcase 1")
        AssertEqual(#h.mockState.loreReaderCalls, 1, "Accepting Showcase 1 auto-opens LORE_READER parchment")
        AssertEqual(tab.btnAcceptOffered:IsHidden(), true, "Accept Offered hidden after accepting Showcase 1")
        AssertEqual(tab.btnRejectOffered:IsHidden(), true, "Reject Offered hidden after accepting Showcase 1")
        AssertEqual(tab.abandonQuestDescriptor.visible(), false, "Abandon hidden on accepted showcase quest")
        AssertEqual(tab.abandonQuestDescriptor.enabled(), false, "Abandon disabled on accepted showcase quest")
        AssertEqual(tab:ConfirmAbandonQuest(q1.id), false, "ConfirmAbandonQuest blocked on accepted showcase quest")
        AssertEqual(tab.btnReadParchment:IsHidden(), false, "Read Parchment visible after accepting Showcase 1")
        AssertEqual(tab.btnActivate:IsHidden(), false, "Activate visible after accepting Showcase 1")
        AssertEqual(tab.btnEdit:IsHidden(), false, "Edit visible after accepting Showcase 1")
        AssertEqual(tab.btnReset:IsHidden(), false, "Reset visible after accepting Showcase 1")
        AssertEqual(tab.btnCopy:IsHidden(), false, "Copy visible after accepting Showcase 1")

        -- Clicking Reset returns Showcase 1 to unaccepted/pending and hides Read Parchment again
        tab.btnReset:GetHandler("OnClicked")()
        AssertEqual(Addon.QuestRepository:IsOfferedQuest(q1), true, "Reset returns Showcase 1 to offered/unaccepted")
        AssertEqual(Addon.QuestRepository:GetActiveQuest(), nil, "Reset deactivates Showcase 1")
        AssertEqual(tab.btnAcceptOffered:IsHidden(), false, "Accept Offered visible again after Reset")
        AssertEqual(tab.btnReadParchment:IsHidden(), true, "Read Parchment hidden again after Reset")

        -- Accept again and complete Showcase 1: stays in SHOWCASE, Reset and Copy remain visible
        tab:AcceptSelectedOfferedQuest()
        Addon.QuestRepository:MarkDiscoveryTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDiscoveryTriggered(q1.id, 2)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 1)
        Addon.QuestRepository:MarkDialogueTriggered(q1.id, 2)
        tab:SelectQuest(q1.id)
        AssertEqual(Addon.JournalQuestList:GetQuestSectionKey(q1), "showcase", "Completed showcase quest stays in showcase")
        AssertEqual(tab.btnActivate:IsHidden(), true, "Activate hidden on completed showcase quest")
        AssertEqual(tab.btnReset:IsHidden(), false, "Reset visible on completed showcase quest")
        AssertEqual(tab.btnCopy:IsHidden(), false, "Copy visible on completed showcase quest")
        AssertEqual(tab.btnReadParchment:IsHidden(), false, "Read Parchment visible on completed Showcase 1")
        AssertEqual(tab.abandonQuestDescriptor.visible(), false, "Abandon hidden on completed showcase quest")
        AssertEqual(tab.abandonQuestDescriptor.enabled(), false, "Abandon disabled on completed showcase quest")
        AssertEqual(tab:ConfirmAbandonQuest(q1.id), false, "ConfirmAbandonQuest blocked on completed showcase quest")

        q1.completed = false
        q1.failed = true
        tab:SelectQuest(q1.id)
        AssertEqual(tab.abandonQuestDescriptor.visible(), false, "Abandon hidden on failed showcase quest")
        AssertEqual(tab.abandonQuestDescriptor.enabled(), false, "Abandon disabled on failed showcase quest")
        AssertEqual(tab:ConfirmAbandonQuest(q1.id), false, "ConfirmAbandonQuest blocked on failed showcase quest")

        -- Normal received quest keeps Accepted state on ResetQuest
        local receivedQ = Addon.QuestRepository:BuildQuestRecord(950, "Normal Received", "Desc", {
            { type = "npc", name = "Bandit", requiredCount = 1, currentCount = 0 },
        }, {
            senderDisplayName = "@GM",
            status = Addon.Constants.QUEST_STATUS.OFFERED,
        }, Addon.Constants.QUEST_ROLE.RECEIVED)
        table.insert(sv.quests, receivedQ)
        Addon.QuestRepository._questById[receivedQ.id] = receivedQ
        Addon.QuestRepository:AcceptOfferedQuest(receivedQ.id)
        receivedQ.targets[1].currentCount = 1
        receivedQ.completed = true
        Addon.QuestRepository:ResetQuest(receivedQ.id)
        AssertEqual(Addon.QuestRepository:IsOfferedQuest(receivedQ), false, "Normal received quest stays accepted after ResetQuest")
        AssertEqual(receivedQ.resolution, Addon.Constants.QUEST_RESOLUTION.ACCEPTED, "Normal received quest resolution remains ACCEPTED")
        AssertEqual(receivedQ.completed, false, "Normal received quest progress reset")
    end)

    RunTest("Showcase: Accordion initial expansion honors empty vs populated other categories", function()
        local roles = Addon.Constants.QUEST_ROLE
        local tab = Addon.JournalTab

        -- 1. No quests in other categories -> SHOWCASE starts expanded
        local svOnlyShowcase = ResetForShowcaseTest("en")
        tab:Initialize()
        tab:RestoreUiState()
        tab.panel:SetHidden(false)
        tab:Refresh()
        AssertEqual(tab.collapsedSections.showcase, false, "SHOWCASE starts expanded when no other categories have quests")
        AssertEqual(tab.collapsedSections.missions, true, "QUESTS starts collapsed when empty and SHOWCASE has quests")
        AssertEqual(#svOnlyShowcase.quests, 3, "3 showcase quests present")

        -- 2. In Play/Master split, when only a Master draft exists and no active/selected quest,
        --    Play stays default with Showcase expanded; switching to Master expands Preparing.
        local svWithOther = Addon.QuestRepository:GetDefaults()
        svWithOther.quests = {
            { id = 500, title = "My Draft", description = "D", role = roles.PREPARED, lifecycle = Addon.Constants.QUEST_LIFECYCLE.DRAFT, completed = false },
        }
        svWithOther.nextId = 501
        h.mockState.skipTutorialSeed = false
        Addon.QuestRepository:Initialize(svWithOther)
        tab:RestoreUiState()
        tab:Refresh()
        AssertEqual(tab.journalRoleMode, Addon.Constants.JOURNAL_ROLE_MODE.PLAY, "Defaults to Play mode when no quest is selected")
        AssertEqual(tab.collapsedSections.showcase, false, "SHOWCASE starts expanded in Play mode when no Play quests exist")
        tab:SetRoleMode(Addon.Constants.JOURNAL_ROLE_MODE.MASTER)
        AssertEqual(tab.collapsedSections.preparing, false, "Master mode expands preparing drafts")

        -- 3. Active quest in completed/missions -> active quest's category expands
        table.insert(svWithOther.quests, { id = 502, title = "My Active", description = "D2", role = roles.RECEIVED, resolution = Addon.Constants.QUEST_RESOLUTION.ACCEPTED, completed = false })
        svWithOther.activeQuestId = 502
        svWithOther.uiState = { lastSectionKey = nil, lastSelectedQuestId = nil }
        Addon.QuestRepository:Initialize(svWithOther)
        tab:RestoreUiState()
        tab:Refresh()
        AssertEqual(tab.collapsedSections.missions, false, "Category of active quest (missions) expands")
        AssertEqual(tab.collapsedSections.showcase, true, "SHOWCASE collapsed when active quest is in missions")
    end)

    RunTest("Showcase: all 7 locales use Quest I-III titles and define SECTION_SHOWCASE_QUESTS", function()
        local allLangs = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        local romanSteps = { "I", "II", "III" }
        for _, lang in ipairs(allLangs) do
            Addon.Locale:Initialize(lang)
            local secTitle = Addon.Locale:Get("SECTION_SHOWCASE_QUESTS", 3)
            AssertTrue(
                type(secTitle) == "string" and string.find(secTitle, "SHOWCASE", 1, true) ~= nil,
                "Expected SECTION_SHOWCASE_QUESTS to contain SHOWCASE in " .. lang
            )
            for step = 1, 3 do
                local expectedPrefix = "Quest " .. romanSteps[step]
                local title = Addon.Locale:Get("TUTORIAL_" .. step .. "_TITLE")
                AssertTrue(
                    type(title) == "string" and string.find(title, expectedPrefix, 1, true) == 1,
                    "Expected '" .. expectedPrefix .. "' prefix in TUTORIAL_" .. step .. "_TITLE for " .. lang .. ", got: " .. tostring(title)
                )
                AssertTrue(
                    string.find(title, "RPQuest Showcase", 1, true) == nil,
                    "Unexpected 'RPQuest Showcase' in TUTORIAL_" .. step .. "_TITLE for " .. lang .. ", got: " .. tostring(title)
                )
            end
        end
        Addon.Locale:Initialize("en")
    end)

    RunTest("Showcase III: auto-completes on mandatory target elimination, ignoring optional target", function()
        local sv = Addon.QuestRepository:GetDefaults()
        Addon.QuestRepository:Initialize(sv)
        local q3 = nil
        for _, q in ipairs(sv.quests) do
            if q.tutorialStep == 3 then
                q3 = q
                break
            end
        end
        AssertTrue(q3 ~= nil, "Showcase III quest seeded")
        AssertEqual(#q3.targets, 2, "Showcase III has 2 targets")
        AssertEqual(q3.targets[1].optional, false, "Target 1 is mandatory")
        AssertEqual(q3.targets[2].optional, true, "Target 2 is optional")

        Addon.QuestRepository:AcceptOfferedQuest(q3.id)
        Addon.QuestRepository:SetActiveQuest(q3.id)
        AssertEqual(Addon.QuestRepository:CanManuallyCompleteQuest(q3), false, "Showcase III does not allow manual completion")

        local ok, updated, justCompleted, _, failed = Addon.QuestRepository:RecordTargetEliminated(q3.targets[1].name)
        AssertEqual(ok, true, "Mandatory target eliminated")
        AssertEqual(justCompleted, true, "Showcase III auto-completes immediately after mandatory target")
        AssertEqual(failed, false, "Showcase III does not fail")
        AssertEqual(updated.completed, true, "Showcase III marked completed")
    end)

    RunTest("Showcase: OnSaveDraftClicked shows warning dialog for showcase quest, saves as copy or overwrites, and skips dialog for normal quests", function()
        local sv = ResetForShowcaseTest("en")
        Addon.JournalTab:Initialize()
        local tab = Addon.JournalTab
        local q1 = sv.quests[1]

        local shownDialogs = {}
        local origShowDialog = _G.ZO_Dialogs_ShowDialog
        _G.ZO_Dialogs_ShowDialog = function(name, data)
            table.insert(shownDialogs, { name = name, data = data })
        end

        -- 1. Editing a showcase quest triggers RPQUEST_SAVE_SHOWCASE_WARNING
        tab:OpenEditEditor(q1.id)
        tab.titleEdit:SetText("Edited Showcase Copy")
        tab.descEdit:SetText("Edited Showcase Copy Desc")
        tab:OnSaveDraftClicked()

        AssertEqual(#shownDialogs, 1, "Saving showcase draft triggers warning dialog")
        AssertEqual(shownDialogs[1].name, "RPQUEST_SAVE_SHOWCASE_WARNING", "Dialog name matches RPQUEST_SAVE_SHOWCASE_WARNING")
        AssertEqual(q1.title, Addon.Locale:Get("TUTORIAL_1_TITLE"), "Showcase quest not overwritten before dialog choice")

        local dlgDef = _G.ESO_Dialogs["RPQUEST_SAVE_SHOWCASE_WARNING"]
        AssertTrue(dlgDef ~= nil, "RPQUEST_SAVE_SHOWCASE_WARNING dialog registered")
        AssertEqual(dlgDef.canQueue, true, "RPQUEST_SAVE_SHOWCASE_WARNING canQueue allows chaining after empty parchment dialog")
        AssertEqual(#dlgDef.buttons, 2, "Warning dialog has Save as Copy and Save Over Showcase buttons")

        -- 2. Button 1 ("Save as Copy") creates a PREPARED copy with edits and leaves showcase untouched
        dlgDef.buttons[1].callback({ data = shownDialogs[1].data })
        AssertEqual(q1.title, Addon.Locale:Get("TUTORIAL_1_TITLE"), "Original showcase quest remains untouched after Save as Copy")
        AssertEqual(#sv.quests, 4, "Save as Copy creates a new quest record")
        local copyQuest = sv.quests[4]
        AssertEqual(copyQuest.isTutorial, nil, "Copied quest has isTutorial == nil")
        AssertEqual(copyQuest.role, Addon.Constants.QUEST_ROLE.PREPARED, "Copied quest is PREPARED")
        AssertEqual(copyQuest.title, "Edited Showcase Copy", "Copied quest preserves edited title")
        AssertEqual(copyQuest.description, "Edited Showcase Copy Desc", "Copied quest preserves edited description")

        -- 3. Button 2 ("Save Over Showcase") overwrites the showcase quest directly
        shownDialogs = {}
        tab:OpenEditEditor(q1.id)
        tab.titleEdit:SetText("Direct Showcase Edit")
        tab.descEdit:SetText("Direct Showcase Edit Desc")
        tab:OnSaveDraftClicked()
        AssertEqual(#shownDialogs, 1, "Second showcase edit also triggers warning dialog")
        dlgDef.buttons[2].callback({ data = shownDialogs[1].data })
        AssertEqual(q1.title, "Direct Showcase Edit", "Save Over Showcase updates showcase title")
        AssertEqual(q1.description, "Direct Showcase Edit Desc", "Save Over Showcase updates showcase description")
        AssertEqual(q1.isTutorial, true, "Showcase quest retains isTutorial == true")

        -- 4. Normal prepared quest does NOT trigger warning dialog
        shownDialogs = {}
        tab:OpenEditEditor(copyQuest.id)
        tab.titleEdit:SetText("Normal Prepared Edit")
        tab:OnSaveDraftClicked()
        AssertEqual(#shownDialogs, 0, "Saving normal prepared quest must not show showcase warning dialog")
        AssertEqual(copyQuest.title, "Normal Prepared Edit", "Normal prepared quest saved immediately")

        _G.ZO_Dialogs_ShowDialog = origShowDialog
    end)

    RunTest("Showcase: empty parchment warning chains to RPQUEST_SAVE_SHOWCASE_WARNING", function()
        local sv = ResetForShowcaseTest("en")
        Addon.JournalTab:Initialize()
        local tab = Addon.JournalTab
        local q1 = sv.quests[1]

        local shownDialogs = {}
        local origShowDialog = _G.ZO_Dialogs_ShowDialog
        _G.ZO_Dialogs_ShowDialog = function(name, data, options)
            table.insert(shownDialogs, { name = name, data = data, options = options })
        end

        tab:OpenEditEditor(q1.id)
        tab.titleEdit:SetText("Chained Showcase Edit")
        Addon.QuestRepository:UpdateDraftDialogue(1, {
            parchmentEnabled = true,
            parchmentTitle = "",
            parchmentBody = "",
        })
        tab:OnSaveDraftClicked()

        AssertEqual(#shownDialogs, 1, "Empty parchment warning shown first for showcase edit")
        AssertEqual(shownDialogs[1].name, "RPQUEST_SAVE_EMPTY_PARCHMENT", "First dialog is empty parchment warning")
        AssertEqual(q1.title, Addon.Locale:Get("TUTORIAL_1_TITLE"), "Showcase quest not overwritten before empty parchment confirmation")

        local emptyDlg = _G.ESO_Dialogs["RPQUEST_SAVE_EMPTY_PARCHMENT"]
        emptyDlg.buttons[1].callback({ data = shownDialogs[1].data })

        AssertEqual(#shownDialogs, 2, "Save Anyway chains to showcase warning")
        AssertEqual(shownDialogs[2].name, "RPQUEST_SAVE_SHOWCASE_WARNING", "Second dialog is showcase warning")
        AssertEqual(q1.title, Addon.Locale:Get("TUTORIAL_1_TITLE"), "Showcase quest not overwritten before showcase confirmation")

        local showcaseDlg = _G.ESO_Dialogs["RPQUEST_SAVE_SHOWCASE_WARNING"]
        showcaseDlg.buttons[2].callback({ data = shownDialogs[2].data })
        AssertEqual(q1.title, "Chained Showcase Edit", "Showcase overwrite commits after both confirmations")

        _G.ZO_Dialogs_ShowDialog = origShowDialog
    end)

    RunTest("Showcase: save warning dialog keys localized in all 7 languages", function()
        local allLangs = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        local keys = {
            "DLG_SHOWCASE_SAVE_TITLE",
            "DLG_SHOWCASE_SAVE_TEXT",
            "BTN_SHOWCASE_SAVE_COPY",
            "BTN_SHOWCASE_SAVE_OVERWRITE",
        }
        for _, lang in ipairs(allLangs) do
            Addon.Locale:Initialize(lang)
            for _, key in ipairs(keys) do
                local val = Addon.Locale:Get(key)
                AssertTrue(type(val) == "string" and val ~= "" and val ~= key, "Missing/empty " .. key .. " in " .. lang)
            end
        end
        Addon.Locale:Initialize("en")
    end)

    RunTest("Showcase: all 7 languages fit within TEXT_LIMITS without truncation", function()
        local allLangs = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        local limits = Addon.Constants.TEXT_LIMITS
        local function CharLen(str)
            if type(str) ~= "string" then
                return 0
            end
            local count = 0
            for i = 1, #str do
                local b = string.byte(str, i)
                if b < 128 or b >= 192 then
                    count = count + 1
                end
            end
            return count
        end
        local function AssertFits(lang, fieldName, value, maxChars)
            local len = CharLen(value)
            AssertTrue(len <= maxChars, lang .. " " .. fieldName .. " exceeds TEXT_LIMIT (" .. len .. " > " .. maxChars .. ")")
        end

        for _, lang in ipairs(allLangs) do
            Addon.Locale:Initialize(lang)
            for step = 1, Addon.TutorialQuest.TOTAL_STEPS do
                local q = Addon.TutorialQuest:BuildQuestRecordForStep(Addon.QuestRepository, step, 900 + step)
                local prefix = "step" .. step .. "."
                AssertFits(lang, prefix .. "title", q.title, limits.TITLE)
                AssertFits(lang, prefix .. "description", q.description, limits.DESCRIPTION)
                AssertFits(lang, prefix .. "completionMessage", q.completionMessage, limits.SHORT_MESSAGE)
                AssertFits(lang, prefix .. "senderCharacterName", q.senderCharacterName, limits.CHARACTER_NAME)
                for idx, t in ipairs(q.targets or {}) do
                    AssertFits(lang, prefix .. "target" .. idx .. ".name", t.name, limits.CHARACTER_NAME)
                    AssertFits(lang, prefix .. "target" .. idx .. ".customMessage", t.customMessage, limits.SHORT_MESSAGE)
                    AssertFits(lang, prefix .. "target" .. idx .. ".customMessageInLocation", t.customMessageInLocation, limits.SHORT_MESSAGE)
                end
                for idx, d in ipairs(q.discoveries or {}) do
                    AssertFits(lang, prefix .. "disc" .. idx .. ".message", d.message, limits.SHORT_MESSAGE)
                    if d.parchmentEnabled then
                        AssertFits(lang, prefix .. "disc" .. idx .. ".parchmentTitle", d.parchmentTitle, limits.DIALOGUE_PARCHMENT_TITLE)
                        AssertFits(lang, prefix .. "disc" .. idx .. ".parchmentBody", d.parchmentBody, limits.DIALOGUE_PARCHMENT_BODY)
                    end
                end
                for idx, dlg in ipairs(q.dialogues or {}) do
                    AssertFits(lang, prefix .. "dlg" .. idx .. ".npcName", dlg.npcName, limits.CHARACTER_NAME)
                    AssertFits(lang, prefix .. "dlg" .. idx .. ".clue", dlg.clue, limits.DIALOGUE_OPTION)
                    AssertFits(lang, prefix .. "dlg" .. idx .. ".response", dlg.response, limits.DIALOGUE_RESPONSE)
                    AssertFits(lang, prefix .. "dlg" .. idx .. ".announcementMessage", dlg.announcementMessage, limits.SHORT_MESSAGE)
                    if dlg.vampireAltEnabled then
                        AssertFits(lang, prefix .. "dlg" .. idx .. ".vampireAltText", dlg.vampireAltText, limits.DIALOGUE_VAMPIRE_ALT_TEXT)
                    end
                    if dlg.parchmentEnabled then
                        AssertFits(lang, prefix .. "dlg" .. idx .. ".parchmentTitle", dlg.parchmentTitle, limits.DIALOGUE_PARCHMENT_TITLE)
                        AssertFits(lang, prefix .. "dlg" .. idx .. ".parchmentBody", dlg.parchmentBody, limits.DIALOGUE_PARCHMENT_BODY)
                    end
                end
            end
            AssertTrue(string.find(Addon.Locale:Get("TUTORIAL_2_COMPLETION_MSG"), "Pending", 1, true) == nil, lang .. " TUTORIAL_2_COMPLETION_MSG must not mention Pending")
        end
        Addon.Locale:Initialize("en")
    end)
end
