-- ============================================================================
-- RPQuest Test Suite: DialogueInjector & 1-to-1 Model Suites
-- ============================================================================
return function(T)
    local RunTest = T.RunTest
    local AssertEqual = T.AssertEqual
    local AssertTrue = T.AssertTrue
    local mockState = T.mockState
    local mockPinManager = T.mockPinManager

    RunTest("NPC Dialogues, Clue, HideMapArea, RPQ3 codec, and DialogueInjector hook", function()
        RPQuest.QuestRepository:ResetDraft()
        RPQuest.QuestRepository:SetActiveQuest(nil)

        -- 1. Session capture via EVENT_CHATTER_BEGIN (OnChatterBegin)
        local origUnitNameTest1 = _G.GetUnitName
        local currentInteractName = "Mercader Sospechoso^m"
        _G.GetUnitName = function(unitTag)
            if unitTag == "interact" then return currentInteractName end
            return origUnitNameTest1(unitTag)
        end
        mockState.worldX = 12000
        mockState.worldZ = 22000
        mockState.zoneId = 381

        RPQuest.DialogueInjector:OnChatterBegin()
        local lastNpc = RPQuest.QuestRepository:GetLastInteractedNpc()
        AssertTrue(lastNpc ~= nil, "Last interacted NPC captured")
        AssertEqual(lastNpc.name, "Mercader Sospechoso", "NPC name normalized without gender suffix")
        AssertEqual(lastNpc.zoneId, 381, "NPC zoneId captured")

        -- 2. Draft dialogue management (0..3 max, duplicate prevention)
        RPQuest.QuestRepository:ResetDraft()
        RPQuest.QuestRepository:UpdateDraftFields({
            clue = "el sello roto",
            recommendHideMapAreas = true,
        })
        local ok1, idx1 = RPQuest.QuestRepository:AddDraftDialogueFromLastNpc("Vi a un encapuchado huir hacia los muelles.")
        AssertTrue(ok1 ~= nil and idx1 == 1, "Dialogue #1 added from last NPC")

        currentInteractName = "Guardia del Puerto^f"
        RPQuest.DialogueInjector:OnChatterBegin()
        RPQuest.QuestRepository:AddDraftDialogueFromLastNpc("Nadie entra sin pase; revisa el almacén sur.")

        currentInteractName = "Tabernero^m"
        RPQuest.DialogueInjector:OnChatterBegin()
        RPQuest.QuestRepository:AddDraftDialogueFromLastNpc("Dejó una nota bajo la mesa 4~5; busca allí.")

        currentInteractName = "Cuarto NPC"
        RPQuest.DialogueInjector:OnChatterBegin()
        local ok4, idx4 = RPQuest.QuestRepository:AddDraftDialogueFromLastNpc("Cuarta pista.")
        AssertTrue(ok4 ~= nil and idx4 == 4, "4th NPC dialogue accepted")

        currentInteractName = "Quinto NPC"
        RPQuest.DialogueInjector:OnChatterBegin()
        local ok5, idx5 = RPQuest.QuestRepository:AddDraftDialogueFromLastNpc("Quinta pista.")
        AssertTrue(ok5 ~= nil and idx5 == 5, "5th NPC dialogue accepted (no hard MAX_NPCS cap)")

        -- Capture target and save quest
        mockState.reticleExists = true
        mockState.reticleName = "Contrabandista"
        RPQuest.TargetCapture:CaptureFromReticle()
        local saved = RPQuest.QuestRepository:SaveDraft("El Sello Roto", "Investiga en el puerto.")
        AssertTrue(saved ~= nil, "Quest with dialogues and recommendHideMapAreas saved")
        AssertEqual(saved.clue, "el sello roto", "Clue persisted on quest")
        AssertEqual(saved.recommendHideMapAreas, true, "recommendHideMapAreas persisted on quest")
        AssertEqual(#saved.dialogues, 5, "5 dialogues persisted on quest")

        -- 3. WorldMapArea respects recommendHideMapAreas when showSearchAreas is false
        RPQuest.QuestRepository:SetActiveQuest(saved.id)
        mockPinManager._createdPins = {}
        RPQuest.WorldMapArea:RefreshPins()
        AssertEqual(#mockPinManager._createdPins, 0, "WorldMapArea does not render pin when recommendHideMapAreas is true and showSearchAreas is false")

        -- 4. ShareCodec RPQ3 roundtrip
        local code = RPQuest.QuestRepository:ExportQuestToCode(saved.id)
        AssertTrue(type(code) == "string" and code:sub(1, 5) == "RPQ3:", "Exported code uses RPQ3 prefix")

        local imported = RPQuest.QuestRepository:ImportQuestFromCode(code)
        AssertTrue(imported ~= nil, "RPQ3 quest imported successfully")
        AssertEqual(imported.clue, "el sello roto", "Imported clue preserved")
        AssertEqual(imported.recommendHideMapAreas, true, "Imported recommendHideMapAreas preserved")
        AssertEqual(#imported.dialogues, 5, "Imported 5 dialogues preserved")
        AssertEqual(imported.dialogues[3].response, "Dejó una nota bajo la mesa 4~5; busca allí.", "Special chars in dialogue response preserved")

        -- Imported quest with hideMapArea also hides pin
        mockPinManager._createdPins = {}
        RPQuest.WorldMapArea:RefreshPins()
        AssertEqual(#mockPinManager._createdPins, 0, "Imported quest with hideMapArea=true renders 0 map pins")

        -- 5. DialogueInjector hook on ZO_Interaction
        local bodyTextValue = "Saludos, viajero."
        local populatedOptions = {}
        local finalizedCount = nil
        local selectChatterCalled = false
        _G.SelectChatterOption = function() selectChatterCalled = true end
        _G.CHATTER_TALK_CHOICE = 1
        _G.CHATTER_GOODBYE = 2
        _G.MAX_CHATTER_OPTIONS = 10

        local mockBodyLabel = { SetText = function(_, txt) bodyTextValue = txt end }
        local mockControl = { GetNamedChild = function(_, name) if name == "TargetAreaBodyText" then return mockBodyLabel end end }

        local MockInteraction = { optionControls = {} }
        function MockInteraction:PopulateChatterOption(controlID, optionIndex, optionText, optionType, optionalArg, isImportant, chosenBefore)
            local ctrl = { chosenBefore = chosenBefore, SetColor = function(c, r, g, b, a) c._color = { r, g, b, a } end }
            self.optionControls[controlID] = ctrl
            table.insert(populatedOptions, {
                controlID = controlID,
                optionIndex = optionIndex,
                optionText = optionText,
                optionType = optionType,
                chosenBefore = chosenBefore,
            })
        end
        function MockInteraction:FinalizeChatterOptions(optionCount)
            finalizedCount = optionCount
        end
        function MockInteraction:PopulateChatterOptions(optionCount)
            for i = 1, optionCount do
                self:PopulateChatterOption(i, i, "Nativa " .. i, CHATTER_TALK_CHOICE)
            end
            local nextId = optionCount + 1
            self:PopulateChatterOption(nextId, function() end, "Adiós", CHATTER_GOODBYE)
            self:FinalizeChatterOptions(nextId)
            return nextId, {}
        end
        MockInteraction.control = mockControl
        _G.ZO_Interaction = MockInteraction
        RPQuest.DialogueInjector:InstallHooks()

        -- Matching NPC: injects RPQuest option before CHATTER_GOODBYE
        currentInteractName = "Tabernero^m"
        mockState.zoneId = 381
        populatedOptions = {}
        local finalCount = MockInteraction:PopulateChatterOptions(1)
        AssertEqual(finalCount, 3, "Injected 1 option before CHATTER_GOODBYE (total 3)")
        AssertEqual(finalizedCount, 3, "FinalizeChatterOptions received updated count 3")
        AssertEqual(populatedOptions[2].optionText, "el sello roto", "Injected option text uses exact player dialogue text")
        AssertEqual(type(populatedOptions[2].optionIndex), "function", "Injected optionIndex is a Lua callback function")
        AssertEqual(populatedOptions[3].optionType, CHATTER_GOODBYE, "CHATTER_GOODBYE remains last option")

        -- Clicking injected option updates NPC body text without calling SelectChatterOption and grays out option
        AssertEqual(populatedOptions[2].chosenBefore, false, "Option starts unseen (chosenBefore=false)")
        populatedOptions[2].optionIndex()
        AssertEqual(bodyTextValue, "Dejó una nota bajo la mesa 4~5; busca allí.", "NPC response shown in TargetAreaBodyText")
        AssertEqual(selectChatterCalled, false, "SelectChatterOption is never called for RPQuest dialogue")
        AssertEqual(MockInteraction.optionControls[2].chosenBefore, true, "Clicked option marked chosenBefore=true")
        AssertTrue(MockInteraction.optionControls[2]._color ~= nil, "Clicked option color updated to disabled/seen gray")

        -- Re-opening dialogue with same NPC keeps chosenBefore=true
        populatedOptions = {}
        MockInteraction:PopulateChatterOptions(1)
        AssertEqual(populatedOptions[2].chosenBefore, true, "Re-opened dialogue preserves chosenBefore=true")

        -- Non-matching NPC: native options untouched
        currentInteractName = "Mendigo Aleatorio"
        populatedOptions = {}
        local untouchedCount = MockInteraction:PopulateChatterOptions(1)
        AssertEqual(untouchedCount, 2, "Non-matching NPC has untouched option count")
        AssertEqual(populatedOptions[2].optionType, CHATTER_GOODBYE, "Non-matching NPC keeps native CHATTER_GOODBYE at 2")

        -- MAX_CHATTER_OPTIONS cap respected
        currentInteractName = "Tabernero^m"
        populatedOptions = {}
        local cappedCount = MockInteraction:PopulateChatterOptions(9)
        AssertEqual(cappedCount, 10, "At MAX_CHATTER_OPTIONS=10 (9 native + goodbye), does not overflow")
        AssertEqual(populatedOptions[10].optionType, CHATTER_GOODBYE, "CHATTER_GOODBYE preserved at cap")

        -- 6. Legacy RPQ1/RPQ2 rejected and RPQ3 rejected as completion code
        local decRpq1, errRpq1 = RPQuest.ShareCodec:DecodeQuest("RPQ1:1234:abcd")
        AssertEqual(decRpq1, nil, "DecodeQuest rejects legacy RPQ1 code")
        AssertEqual(errRpq1, "ERR_IMPORT_UNSUPPORTED_VERSION", "RPQ1 rejected with ERR_IMPORT_UNSUPPORTED_VERSION")
        local decRpq2, errRpq2 = RPQuest.ShareCodec:DecodeQuest("RPQ2:1234:abcd")
        AssertEqual(decRpq2, nil, "DecodeQuest rejects legacy RPQ2 code")
        AssertEqual(errRpq2, "ERR_IMPORT_UNSUPPORTED_VERSION", "RPQ2 rejected with ERR_IMPORT_UNSUPPORTED_VERSION")

        local okComp, errComp = RPQuest.ShareCodec:DecodeCompletion(code)
        AssertEqual(okComp, nil, "DecodeCompletion rejects RPQ3 code")
        AssertEqual(errComp, "VALIDATE_ERR_NOT_COMPLETION_CODE", "RPQ3 rejected with VALIDATE_ERR_NOT_COMPLETION_CODE")
        _G.GetUnitName = origUnitNameTest1
    end)

    RunTest("30. Per-NPC player dialogue option, ShareCodec RPQ3 roundtrip, and JournalTab selected NPC indicator", function()
        RPQuest.JournalTab:Initialize()
        RPQuest.QuestRepository:ResetDraft()

        -- Add 2 NPCs with distinct player dialogue options and responses
        local _, idx1 = RPQuest.QuestRepository:AddDraftDialogue("Farseer Kuamta", 381, "Look near the northern shrine.", "Ask about the shrine")
        local _, idx2 = RPQuest.QuestRepository:AddDraftDialogue("Vasamannu", 381, "He lives to the south, I don't care.", "Daynill? Know him?")
        AssertEqual(idx1, 1, "First NPC added at index 1")
        AssertEqual(idx2, 2, "Second NPC added at index 2")

        -- Capture a target and save quest
        mockState.reticleExists = true
        mockState.reticleName = "Bandit"
        RPQuest.TargetCapture:CaptureFromReticle()
        local saved = RPQuest.QuestRepository:SaveDraft("Per-NPC Clues", "Test distinct options per NPC.")
        AssertTrue(saved ~= nil, "Quest saved with per-NPC clues")
        AssertEqual(saved.dialogues[1].clue, "Ask about the shrine", "NPC 1 clue persisted")
        AssertEqual(saved.dialogues[2].clue, "Daynill? Know him?", "NPC 2 clue persisted")

        -- Active quest dialogue lookup returns each NPC's own clue
        RPQuest.QuestRepository:SetActiveQuest(saved.id)
        local match1 = RPQuest.QuestRepository:FindDialogueForActiveQuest("Farseer Kuamta", 381)
        local match2 = RPQuest.QuestRepository:FindDialogueForActiveQuest("Vasamannu", 381)
        AssertTrue(match1 ~= nil and match1.clue == "Ask about the shrine", "FindDialogueForActiveQuest returns NPC 1's own option")
        AssertTrue(match2 ~= nil and match2.clue == "Daynill? Know him?", "FindDialogueForActiveQuest returns NPC 2's own option")

        -- ShareCodec RPQ3 roundtrip preserves distinct per-NPC clues
        local code = RPQuest.QuestRepository:ExportQuestToCode(saved.id)
        local imported = RPQuest.QuestRepository:ImportQuestFromCode(code)
        AssertTrue(imported ~= nil, "RPQ3 quest with per-NPC clues imported")
        AssertEqual(imported.dialogues[1].clue, "Ask about the shrine", "Imported NPC 1 clue preserved")
        AssertEqual(imported.dialogues[2].clue, "Daynill? Know him?", "Imported NPC 2 clue preserved")

        -- JournalTab editor shows selected NPC name and per-NPC option/response when switching via dropdown
        RPQuest.JournalTab:OpenEditEditor(saved.id)
        AssertEqual(RPQuest.JournalTab.selectedDialogueIndex, 1, "Editor selects first NPC on open")
        AssertTrue(RPQuest.JournalTab.dialogueComboBox:GetSelectedItem():find("Farseer Kuamta", 1, true) ~= nil, "dialogueComboBox shows Farseer Kuamta")
        AssertTrue(RPQuest.JournalTab.lblInputClue:GetText():find("Farseer Kuamta", 1, true) ~= nil, "lblInputClue shows Farseer Kuamta")
        AssertTrue(RPQuest.JournalTab.lblDlgResponse:GetText():find("Farseer Kuamta", 1, true) ~= nil, "lblDlgResponse shows Farseer Kuamta")
        AssertEqual(RPQuest.JournalTab.clueEdit:GetText(), "Ask about the shrine", "clueEdit shows NPC 1 option")
        AssertEqual(RPQuest.JournalTab.dlgResponseEdit:GetText(), "Look near the northern shrine.", "dlgResponseEdit shows NPC 1 response")

        -- Switch to NPC 2 via dropdown
        RPQuest.JournalTab.dialogueComboBox:SetSelectedItemByEval(function(item) return item.dialogueIndex == 2 end)
        AssertEqual(RPQuest.JournalTab.selectedDialogueIndex, 2, "Editor switches to second NPC")
        AssertTrue(RPQuest.JournalTab.dialogueComboBox:GetSelectedItem():find("Vasamannu", 1, true) ~= nil, "dialogueComboBox updates to Vasamannu")
        AssertTrue(RPQuest.JournalTab.lblInputClue:GetText():find("Vasamannu", 1, true) ~= nil, "lblInputClue updates to Vasamannu")
        AssertTrue(RPQuest.JournalTab.lblDlgResponse:GetText():find("Vasamannu", 1, true) ~= nil, "lblDlgResponse updates to Vasamannu")
        AssertEqual(RPQuest.JournalTab.clueEdit:GetText(), "Daynill? Know him?", "clueEdit updates to NPC 2 option")
        AssertEqual(RPQuest.JournalTab.dlgResponseEdit:GetText(), "He lives to the south, I don't care.", "dlgResponseEdit updates to NPC 2 response")
    end)

    RunTest("1-to-1 model: group sharing disabled, group tracking ignored, and DialogueInjector works after mail accept without /reloadui (Issue #142)", function()
        local sv = RPQuest.QuestRepository:GetDefaults()
        RPQuest.QuestRepository:Initialize(sv)
        RPQuest.MailTransport:Initialize()
        RPQuest.JournalTab:Initialize()
        RPQuest.DiscoveryTracker:Initialize()
        RPQuest.CombatTracker:Initialize()
        RPQuest.DialogueInjector:Initialize()

        -- Create quest with targetLocation, discovery point, and NPC dialogue
        local zId = mockState.zoneId
        local code = RPQuest.ShareCodec:EncodeQuest({
            title = "Misión 1-a-1",
            description = "Objetivo individual.",
            mapId = mockState.mapId,
            zoneId = zId,
            mapName = "Auridon",
            targets = {
                { name = "Bandido", requiredCount = 1, worldZoneId = zId, worldX = 5000, worldZ = 5000, radius = 1000, locationRequired = true },
            },
            discoveries = {
                { name = "Ruinas", zoneId = zId, worldX = 20000, worldZ = 20000, radius = 1000 },
            },
            dialogues = {
                { npcName = "Informante", zoneId = zId, clue = "¿Qué sabes del bandido?", response = "Está al sur." },
            },
        })

        -- Verify group sharing APIs/UI are removed
        AssertEqual(RPQuest.JournalTab.shareWithGroupDescriptor, nil, "Group share keybind descriptor removed")
        AssertEqual(RPQuest.MailTransport.ShareQuestWithGroup, nil, "MailTransport:ShareQuestWithGroup removed")
        AssertEqual(RPQuest.MailTransport.GetGroupMemberDisplayNames, nil, "MailTransport:GetGroupMemberDisplayNames removed")

        -- Simulate grouped player receiving and accepting quest via mail without /reloadui
        local origIsUnitGrouped = _G.IsUnitGrouped
        local origGetGroupSize = _G.GetGroupSize
        local origGetGroupUnitTagByIndex = _G.GetGroupUnitTagByIndex
        local origAreUnitsEqual = _G.AreUnitsEqual
        local origGetUnitWorldPosition = _G.GetUnitWorldPosition
        local origGetMapPlayerPosition = _G.GetMapPlayerPosition
        local origGetTimeStamp = _G.GetTimeStamp

        local isGrouped = true
        _G.IsUnitGrouped = function() return isGrouped end
        _G.GetGroupSize = function() return 2 end
        _G.GetGroupUnitTagByIndex = function(i)
            local tags = { "player", "group1" }
            return tags[i]
        end
        _G.AreUnitsEqual = function(a, b) return a == b end

        -- Group DiscoveryTracker & CombatTracker ignore group1
        local saved = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Creator")
        RPQuest.QuestRepository:SetActiveQuest(saved.id)
        RPQuest.JournalTab:SelectQuest(saved.id)

        _G.GetUnitWorldPosition = function(tag)
            if tag == "player" then return zId, 0, 0, 0 end
            if tag == "group1" then return zId, 20000, 0, 20000 end
            return zId, 0, 0, 0
        end
        RPQuest.DiscoveryTracker:UpdatePollingState()
        RPQuest.DiscoveryTracker:OnUpdateTick()
        AssertEqual(saved.discoveries[1].discovered, false, "Discovery NOT triggered by group1 position")

        _G.GetUnitWorldPosition = function(tag)
            if tag == "player" then return zId, 0, 0, 0 end
            if tag == "group1" then return zId, 5000, 0, 5000 end
            return zId, 0, 0, 0
        end
        _G.GetMapPlayerPosition = function() return 0.5, 0.5 end
        RPQuest.CombatTracker:OnCombatEvent(nil, _G.ACTION_RESULT_DIED, false, "", 0, 0, "Ally1", _G.COMBAT_UNIT_TYPE_GROUP, "Bandido", 0, 0, 0, 0, false, 1, 777, 0)
        AssertEqual(saved.targets[1].currentCount, 0, "Group kill NOT recorded in 1-to-1 mode")

        -- DialogueInjector injects option immediately after mail quest import even while grouped
        local origUnitName = _G.GetUnitName
        _G.GetTimeStamp = function()
        return os.time()
    end

    GetUnitName = function(tag)
            if tag == "interact" then return "Informante" end
            return origUnitName(tag)
        end
        local injectedOptions = {}
        local fakeInteraction = {
            optionControls = {},
            PopulateChatterOption = function(selfObj, controlID, optionIndex, optionText, optionType)
                table.insert(injectedOptions, { controlID = controlID, text = optionText, optionType = optionType })
            end,
            PopulateChatterOptions = function(selfObj, optionCount)
                selfObj:PopulateChatterOption(1, function() end, "Adiós", _G.CHATTER_GOODBYE)
                selfObj:FinalizeChatterOptions(optionCount)
                return optionCount
            end,
            FinalizeChatterOptions = function(selfObj, optionCount)
                return optionCount
            end,
        }
        _G.ZO_Interaction = fakeInteraction
        RPQuest.DialogueInjector:InstallHooks()
        fakeInteraction:PopulateChatterOptions(0)
        AssertEqual(#injectedOptions, 2, "DialogueInjector injects clue + goodbye immediately without /reloadui")
        AssertEqual(injectedOptions[1].text, "¿Qué sabes del bandido?", "Injected option has expected clue text")
        _G.GetUnitName = origUnitName
        _G.IsUnitGrouped = origIsUnitGrouped
        _G.GetGroupSize = origGetGroupSize
        _G.GetGroupUnitTagByIndex = origGetGroupUnitTagByIndex
        _G.AreUnitsEqual = origAreUnitsEqual
        _G.GetUnitWorldPosition = origGetUnitWorldPosition
        _G.GetMapPlayerPosition = origGetMapPlayerPosition
        _G.GetTimeStamp = origGetTimeStamp
    end)

    RunTest("Issue #345: MarkDialogueTriggered persistence, idempotency, dialogue-only auto-completion, and mixed/free-form rules", function()
        local sv = RPQuest.QuestRepository:GetDefaults()
        RPQuest.QuestRepository:Initialize(sv)
        RPQuest.DialogueInjector:Initialize()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local events = {}
        RPQuest.QuestRepository:RegisterListener(function(evType, payload)
            table.insert(events, { evType = evType, questId = type(payload) == "table" and payload.id or nil })
        end)

        -- 1. Dialogue-only quest (0 targets, 0 discoveries, 2 dialogues)
        RPQuest.QuestRepository:ResetDraft()
        local _, dIdx1 = RPQuest.QuestRepository:AddDraftDialogue("Scholar Alin", 381, "Check the northern docks.", "Heard anything about the docks?")
        local _, dIdx2 = RPQuest.QuestRepository:AddDraftDialogue("Captain Vera", 381, "The crate is already aboard.", "Any suspicious cargo?")
        AssertEqual(dIdx1, 1, "Added first dialogue")
        AssertEqual(dIdx2, 2, "Added second dialogue")
        local dlgQuest = RPQuest.QuestRepository:SaveDraft("Harbor Rumors", "Question the locals.")
        AssertTrue(dlgQuest ~= nil, "Dialogue-only quest saved")
        AssertEqual(#dlgQuest.targets, 0, "0 targets")
        AssertEqual(#dlgQuest.discoveries, 0, "0 discoveries")
        AssertEqual(#dlgQuest.dialogues, 2, "2 dialogues")
        AssertEqual(RPQuest.QuestRepository:AreAllObjectivesCompleted(dlgQuest), false, "Dialogue-only quest incomplete initially")

        -- Export/Import and activate
        local code = RPQuest.QuestRepository:ExportQuestToCode(dlgQuest.id)
        local rxDlgQuest = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Master")
        RPQuest.QuestRepository:SetActiveQuest(rxDlgQuest.id)

        -- Hook mock interaction to test DialogueInjector end-to-end
        local origUnitName = _G.GetUnitName
        local currentNpc = "Scholar Alin"
        _G.GetUnitName = function(tag)
            if tag == "interact" then return currentNpc end
            return origUnitName(tag)
        end
        mockState.zoneId = 381

        local bodyTextValue = ""
        local populatedOptions = {}
        local mockBodyLabel = { SetText = function(_, txt) bodyTextValue = txt end }
        local MockInteraction = {
            optionControls = {},
            control = { GetNamedChild = function(_, name) if name == "TargetAreaBodyText" then return mockBodyLabel end end },
            PopulateChatterOption = function(selfObj, controlID, optionIndex, optionText, optionType, _optArg, _imp, chosenBefore)
                selfObj.optionControls[controlID] = {
                    chosenBefore = chosenBefore,
                    SetColor = function(c, r, g, b, a) c._color = { r, g, b, a } end,
                }
                table.insert(populatedOptions, {
                    controlID = controlID,
                    optionIndex = optionIndex,
                    optionText = optionText,
                    optionType = optionType,
                    chosenBefore = chosenBefore,
                })
            end,
            FinalizeChatterOptions = function(_, optionCount) return optionCount end,
            PopulateChatterOptions = function(selfObj, optionCount)
                selfObj:PopulateChatterOption(1, function() end, "Goodbye", CHATTER_GOODBYE)
                selfObj:FinalizeChatterOptions(1)
                return 1, {}
            end,
        }
        _G.ZO_Interaction = MockInteraction
        RPQuest.DialogueInjector:InstallHooks()

        -- Execute dialogue #1 via injected callback
        events = {}
        mockState.csaMessages = {}
        populatedOptions = {}
        MockInteraction:PopulateChatterOptions(0)
        AssertEqual(populatedOptions[1].chosenBefore, false, "Dialogue #1 starts unseen")
        populatedOptions[1].optionIndex()
        AssertEqual(bodyTextValue, "Check the northern docks.", "Dialogue #1 response shown")
        AssertEqual(rxDlgQuest.dialogues[1].executed, true, "Dialogue #1 persisted executed=true in SavedVariables")
        AssertEqual(rxDlgQuest.completed, false, "Quest not yet completed after 1/2 dialogues")
        AssertEqual(#events, 1, "Exactly 1 event fired on first dialogue")
        AssertEqual(events[1].evType, "QUEST_PROGRESS", "QUEST_PROGRESS fired after 1/2 dialogues")
        AssertEqual(#mockState.csaMessages, 1, "1 progress CSA banner emitted")

        -- Re-clicking dialogue #1 is idempotent (shows response, zero duplicate events/CSA)
        events = {}
        mockState.csaMessages = {}
        bodyTextValue = ""
        populatedOptions[1].optionIndex()
        AssertEqual(bodyTextValue, "Check the northern docks.", "Re-clicking still shows NPC response")
        AssertEqual(#events, 0, "Re-clicking already executed dialogue fires no duplicate events")
        AssertEqual(#mockState.csaMessages, 0, "Re-clicking emits no duplicate CSA")

        -- Direct MarkDialogueTriggered is also idempotent
        local dupOk = RPQuest.QuestRepository:MarkDialogueTriggered(rxDlgQuest.id, 1)
        AssertEqual(dupOk, false, "MarkDialogueTriggered returns false when already executed")

        -- Simulating /reloadui (clearing volatile seenDialogues) still marks option chosenBefore=true from SavedVars
        RPQuest.DialogueInjector:ClearSeenDialoguesForQuest(rxDlgQuest.id)
        populatedOptions = {}
        MockInteraction:PopulateChatterOptions(0)
        AssertEqual(populatedOptions[1].chosenBefore, true, "SavedVars executed=true preserves chosenBefore=true after seen cache cleared")

        -- Execute dialogue #2 -> auto-completes dialogue-only quest!
        currentNpc = "Captain Vera"
        events = {}
        mockState.csaMessages = {}
        populatedOptions = {}
        MockInteraction:PopulateChatterOptions(0)
        populatedOptions[1].optionIndex()
        AssertEqual(bodyTextValue, "The crate is already aboard.", "Dialogue #2 response shown")
        AssertEqual(rxDlgQuest.dialogues[2].executed, true, "Dialogue #2 persisted executed=true")
        AssertEqual(rxDlgQuest.completed, true, "Dialogue-only quest auto-completes after all dialogues executed")
        AssertEqual(#events, 1, "Exactly 1 completion event fired")
        AssertEqual(events[1].evType, "QUEST_COMPLETED", "QUEST_COMPLETED fired when final dialogue executed")
        AssertEqual(#mockState.csaMessages, 1, "Completion CSA banner emitted")
        AssertEqual(mockState.csaMessages[1].sound, SOUNDS.QUEST_COMPLETED, "Played QUEST_COMPLETED sound")

        -- 2. Mixed quest (1 target + 1 non-required dialogue): dialogues do not auto-complete while targets remain,
        --    and targets complete the quest without blocking on optional dialogues
        RPQuest.QuestRepository:ResetDraft()
        RPQuest.QuestRepository:AddDraftDialogue("Informant", 381, "Target is near the gate.", "Where is he?")
        mockState.reticleExists = true
        mockState.reticleName = "Smuggler"
        RPQuest.TargetCapture:CaptureFromReticle()
        local mixedQuest = RPQuest.QuestRepository:SaveDraft("Mixed Contract", "Talk or fight.")
        RPQuest.QuestRepository:SetActiveQuest(mixedQuest.id)

        local okMixDlg = RPQuest.QuestRepository:MarkDialogueTriggered(mixedQuest.id, 1)
        AssertEqual(okMixDlg, true, "Mixed quest dialogue triggered")
        AssertEqual(mixedQuest.completed, false, "Mixed quest does not auto-complete while target remains")

        -- Reset and test completing target directly without executing optional dialogue
        RPQuest.QuestRepository:ResetQuest(mixedQuest.id)
        AssertEqual(mixedQuest.dialogues[1].executed, false, "ResetQuest resets dialogue.executed")
        local recOk, _, justComp = RPQuest.QuestRepository:RecordTargetEliminated("Smuggler")
        AssertEqual(recOk, true, "Target elimination recorded")
        AssertEqual(justComp, true, "Mixed quest completes when target is eliminated even if non-required dialogue unexecuted")

        -- 3. Pure free-form quest (0 targets, 0 discoveries, 0 dialogues) never auto-completes
        local freeform = RPQuest.QuestRepository:BuildQuestRecord(999, "Free-form", "RP", {}, {}, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        AssertEqual(RPQuest.QuestRepository:AreAllObjectivesCompleted(freeform), false, "Pure free-form quest does not auto-complete")

        _G.GetUnitName = origUnitName
    end)

    RunTest("Dialogue announcements: default, custom, suppressed empty, and Test Quest parity", function()
        RPQuest.QuestRepository:ResetDraft()
        RPQuest.QuestRepository:SetActiveQuest(nil)

        -- Draft store ResolveDialogueAnnouncementInput + UpdateDraftDialogue
        RPQuest.QuestRepository:ResetDraft()
        local _, idx1 = RPQuest.QuestRepository:AddDraftDialogue("Merchant", 381, "Resp 1", "Clue 1")
        local _, idx2 = RPQuest.QuestRepository:AddDraftDialogue("Guard", 381, "Resp 2", "Clue 2")
        local _, idx3 = RPQuest.QuestRepository:AddDraftDialogue("Scout", 381, "Resp 3", "Clue 3")

        local defaultStr = RPQuest.Locale:Get("CSA_DIALOGUE_PROGRESS", "Merchant")
        AssertEqual(defaultStr, "Dialogue (Merchant)", "Default CSA_DIALOGUE_PROGRESS omits X / Y counter")

        AssertEqual(RPQuest.QuestDraftStore:ResolveDialogueAnnouncementInput("Merchant", defaultStr), false, "Unmodified default text resolves to false (nil)")
        AssertEqual(RPQuest.QuestDraftStore:ResolveDialogueAnnouncementInput("Guard", "The guard eyes your coin purse"), "The guard eyes your coin purse", "Custom text preserved")
        AssertEqual(RPQuest.QuestDraftStore:ResolveDialogueAnnouncementInput("Scout", ""), "", "Explicit empty string preserved")

        RPQuest.QuestRepository:UpdateDraftDialogue(idx1, { announcementMessage = false })
        RPQuest.QuestRepository:UpdateDraftDialogue(idx2, { announcementMessage = "The guard eyes your coin purse" })
        RPQuest.QuestRepository:UpdateDraftDialogue(idx3, { announcementMessage = "" })

        local testQuest = RPQuest.QuestRepository:SaveDraft("Dialogue Announcements Test", "Test all three announcement modes.")
        RPQuest.QuestRepository:SetActiveQuest(testQuest.id)

        -- 1. Default (nil) -> "Dialogue (Merchant)" without X / Y, plus sound
        mockState.csaMessages = {}
        mockState.soundsPlayed = {}
        RPQuest.Announcements:AnnounceDialogueProgress(testQuest, testQuest.dialogues[1])
        AssertEqual(#mockState.csaMessages, 1, "Default dialogue emits 1 CSA banner")
        AssertEqual(mockState.csaMessages[1].mainText, "Dialogue (Merchant)", "Default dialogue banner omits X / Y total count")
        AssertEqual(mockState.csaMessages[1].sound, SOUNDS.QUEST_OBJECTIVE_INCREMENT, "Default dialogue banner plays increment sound")

        -- 2. Custom non-empty -> custom text in CSA banner
        mockState.csaMessages = {}
        RPQuest.Announcements:AnnounceDialogueProgress(testQuest, testQuest.dialogues[2])
        AssertEqual(#mockState.csaMessages, 1, "Custom dialogue emits 1 CSA banner")
        AssertEqual(mockState.csaMessages[1].mainText, "The guard eyes your coin purse", "Custom dialogue banner displays custom text")
        AssertEqual(mockState.csaMessages[1].sound, SOUNDS.QUEST_OBJECTIVE_INCREMENT, "Custom dialogue banner plays increment sound")

        -- 3. Explicit empty ("") -> suppresses CSA banner, plays sound via PlaySound
        mockState.csaMessages = {}
        mockState.soundsPlayed = {}
        RPQuest.Announcements:AnnounceDialogueProgress(testQuest, testQuest.dialogues[3])
        AssertEqual(#mockState.csaMessages, 0, "Empty dialogue announcement suppresses CSA banner")
        AssertEqual(#mockState.soundsPlayed, 1, "Empty dialogue announcement still plays sound")
        AssertEqual(mockState.soundsPlayed[1], SOUNDS.QUEST_OBJECTIVE_INCREMENT, "Empty dialogue announcement plays QUEST_OBJECTIVE_INCREMENT")

        -- 4. Received quest behaves identically to Test Quest
        local code = RPQuest.ShareCodec:EncodeQuest(testQuest)
        local decoded = RPQuest.ShareCodec:DecodeQuest(code)
        local rxQuest = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Master")
        RPQuest.QuestRepository:SetActiveQuest(rxQuest.id)
        AssertTrue(decoded ~= nil, "Decoded quest present")

        mockState.csaMessages = {}
        RPQuest.Announcements:AnnounceDialogueProgress(rxQuest, rxQuest.dialogues[1])
        AssertEqual(mockState.csaMessages[1].mainText, "Dialogue (Merchant)", "Received quest default matches Test Quest")

        mockState.csaMessages = {}
        RPQuest.Announcements:AnnounceDialogueProgress(rxQuest, rxQuest.dialogues[2])
        AssertEqual(mockState.csaMessages[1].mainText, "The guard eyes your coin purse", "Received quest custom matches Test Quest")

        mockState.csaMessages = {}
        mockState.soundsPlayed = {}
        RPQuest.Announcements:AnnounceDialogueProgress(rxQuest, rxQuest.dialogues[3])
        AssertEqual(#mockState.csaMessages, 0, "Received quest empty suppresses CSA banner")
        AssertEqual(mockState.soundsPlayed[1], SOUNDS.QUEST_OBJECTIVE_INCREMENT, "Received quest empty plays sound")
    end)

    RunTest("Issue #402: DialogueInjector unlocks and auto-opens dialogue parchment via LORE_READER even while interacting", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize()
        local roles = RPQuest.Constants.QUEST_ROLE
        local statuses = RPQuest.Constants.QUEST_STATUS
        RPQuest.QuestRepository:Initialize({
            nextId = 902,
            quests = {
                {
                    id = 901,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Parchment Dialogue Quest",
                    description = "Talk to the informant.",
                    role = roles.RECEIVED,
                    lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.RECEIVED,
                    resolution = RPQuest.Constants.QUEST_RESOLUTION.ACCEPTED,
                    status = statuses.ACTIVE,
                    dialogues = {
                        {
                            npcName = "Informant",
                            zoneId = 381,
                            clue = "Hand over the note",
                            response = "Read it before anyone sees.",
                            parchmentEnabled = true,
                            parchmentTitle = "Informant's Note",
                            parchmentBody = "Meet at the ruined tower.",
                            parchmentMedium = "note",
                            parchmentUnlocked = false,
                        },
                    },
                },
            },
        })
        RPQuest.DialogueInjector:Initialize()
        local q = RPQuest.QuestRepository:GetQuestById(901)
        RPQuest.QuestRepository:SetActiveQuest(q.id)

        local origGetUnitName = _G.GetUnitName
        local origGetUnitWorldPosition = _G.GetUnitWorldPosition
        local origZOInteraction = _G.ZO_Interaction

        _G.GetUnitName = function(unit)
            if unit == "interact" then return "Informant" end
            return "Player"
        end
        _G.GetUnitWorldPosition = function() return 381, 0, 0, 0 end

        local populatedOptions = {}
        local MockInteraction = {
            control = { GetNamedChild = function() return nil end },
            optionControls = {},
            PopulateChatterOption = function(_, controlID, optionIndex, optionText, optionType)
                table.insert(populatedOptions, {
                    controlID = controlID,
                    optionIndex = optionIndex,
                    optionText = optionText,
                    optionType = optionType,
                })
            end,
            FinalizeChatterOptions = function(_, optionCount) return optionCount end,
            PopulateChatterOptions = function(selfObj)
                populatedOptions = {}
                selfObj:PopulateChatterOption(1, function() end, "Goodbye", CHATTER_GOODBYE)
                selfObj:FinalizeChatterOptions(1)
                return 1, {}
            end,
            UpdateChatterOptions = function(selfObj, optionCount, backToTOCOption)
                selfObj:PopulateChatterOptions(optionCount, backToTOCOption)
            end,
        }
        _G.ZO_Interaction = MockInteraction
        RPQuest.DialogueInjector:InstallHooks()

        mockState.isInteracting = true
        mockState.playerInCombat = false
        mockState.showingDialog = false
        mockState.loreReaderCalls = {}

        MockInteraction:PopulateChatterOptions(0)
        AssertEqual(#populatedOptions, 2, "Injected dialogue option + goodbye")
        populatedOptions[1].optionIndex()

        AssertEqual(q.dialogues[1].executed, true, "Dialogue marked executed")
        AssertEqual(q.dialogues[1].parchmentUnlocked, true, "Dialogue parchment unlocked")
        AssertEqual(#mockState.loreReaderCalls, 0, "LORE_READER does NOT auto-open on dialogue clue click (Issue #562)")
        AssertEqual(#populatedOptions, 2, "Separate read option + goodbye after dynamic refresh (quest completed)")
        local readLabel = RPQuest.Locale:Get("DIALOGUE_READ_PARCHMENT_OPTION", "Informant's Note")
        AssertEqual(populatedOptions[1].optionText, readLabel, "Separate read option uses localized parchment title")
        AssertEqual(populatedOptions[2].optionType, CHATTER_GOODBYE, "Goodbye remains last")
        populatedOptions[1].optionIndex()
        AssertEqual(#mockState.loreReaderCalls, 1, "LORE_READER opens on demand when read option is selected during NPC interaction")
        AssertEqual(mockState.loreReaderCalls[1].title, "Informant's Note", "LORE_READER receives dialogue parchmentTitle")
        AssertEqual(mockState.loreReaderCalls[1].body, "Meet at the ruined tower.", "LORE_READER receives dialogue parchmentBody")
        AssertEqual(mockState.loreReaderCalls[1].medium, BOOK_MEDIUM_NOTE, "LORE_READER receives BOOK_MEDIUM_NOTE")

        EVENT_MANAGER:FireEvent(EVENT_CHATTER_END)
        mockState.isInteracting = false
        _G.GetUnitName = origGetUnitName
        _G.GetUnitWorldPosition = origGetUnitWorldPosition
        _G.ZO_Interaction = origZOInteraction
    end)

    RunTest("Vampire stage 4 NPC interact refusal emits CSA_CATEGORY_LARGE_TEXT with cooldown (Issue #416)", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize()
        local roles = RPQuest.Constants.QUEST_ROLE
        local statuses = RPQuest.Constants.QUEST_STATUS
        RPQuest.QuestRepository:Initialize({
            nextId = 903,
            quests = {
                {
                    id = 902,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Vampire Test Quest",
                    description = "Talk to the wary NPC.",
                    role = roles.RECEIVED,
                    lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.RECEIVED,
                    resolution = RPQuest.Constants.QUEST_RESOLUTION.ACCEPTED,
                    status = statuses.ACTIVE,
                    zoneId = 381,
                    targets = { { name = "Target", currentCount = 0, requiredCount = 1 } },
                    dialogues = {
                        {
                            npcName = "Pending Merchant",
                            zoneId = 381,
                            clue = "Ask about rumors",
                            response = "I saw them leave.",
                            executed = false,
                        },
                        {
                            npcName = "Already Spoken Guard",
                            zoneId = 381,
                            clue = "Ask about gate",
                            response = "Nothing to add.",
                            executed = true,
                        },
                    },
                },
            },
        })
        RPQuest.DialogueInjector:Initialize()
        RPQuest.DialogueInjector:ClearSeenDialoguesForQuest(902)
        RPQuest.QuestRepository:SetActiveQuest(902)

        local origGetUnitWorldPosition = _G.GetUnitWorldPosition
        _G.GetUnitWorldPosition = function() return 381, 0, 0, 0 end

        -- 1. Pending dialogue NPC + FEARFUL_VAMPIRE -> emits large CSA warning
        mockState.now = 1000
        mockState.csaMessages = {}
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE, "Pending Merchant^m")
        AssertEqual(#mockState.csaMessages, 1, "Pending NPC fearful vampire emits 1 CSA message")
        AssertEqual(mockState.csaMessages[1].category, CSA_CATEGORY_LARGE_TEXT, "Vampire warning uses CSA_CATEGORY_LARGE_TEXT")
        AssertEqual(mockState.csaMessages[1].mainText, RPQuest.Locale:Get("CSA_VAMPIRE_REFUSAL_TITLE"), "CSA mainText uses localized title")
        AssertEqual(mockState.csaMessages[1].subText, RPQuest.Locale:Get("CSA_VAMPIRE_REFUSAL_SUBTITLE"), "CSA subText uses localized subtitle")

        -- 2. Repeated interact within 5s cooldown -> suppressed
        mockState.now = 1003
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE, "Pending Merchant")
        AssertEqual(#mockState.csaMessages, 1, "Cooldown suppresses repeated warning within 5s")

        -- 3. After cooldown expires (>= 5s) + SHUNNED_FEARFUL_VAMPIRE -> emits again
        mockState.now = 1005
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE, "Pending Merchant")
        AssertEqual(#mockState.csaMessages, 2, "Warning emitted again after 5s cooldown expires")

        -- 4. Already executed dialogue NPC -> ignored
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE, "Already Spoken Guard")
        AssertEqual(#mockState.csaMessages, 2, "Already executed dialogue NPC does not emit warning")

        -- 5. Unrelated NPC -> ignored
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE, "Random Townsfolk")
        AssertEqual(#mockState.csaMessages, 2, "Unrelated NPC does not emit warning")

        -- 6. Non-vampire interact result -> ignored
        mockState.now = 1020
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_GENERIC_ERROR, "Pending Merchant")
        AssertEqual(#mockState.csaMessages, 2, "Non-vampire interact result does not emit warning")

        mockState.now = nil
        _G.GetUnitWorldPosition = origGetUnitWorldPosition
    end)

    RunTest("Issue #418: Vampire interact refusal prioritizes Mesmerize > Feed > Fallback", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local roles = RPQuest.Constants.QUEST_ROLE
        local statuses = RPQuest.Constants.QUEST_STATUS
        local resolutions = RPQuest.Constants.QUEST_RESOLUTION
        RPQuest.QuestRepository:Initialize({
            nextId = 920,
            quests = {
                {
                    id = 910,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Stage 4 Priorities",
                    description = "Test Mesmerize, Feed, and default refusal variants.",
                    role = roles.RECEIVED,
                    status = statuses.ACTIVE,
                    resolution = resolutions.ACCEPTED,
                    completed = false,
                    zoneId = 381,
                    dialogues = {
                        {
                            npcName = "Service Merchant",
                            zoneId = 381,
                            clue = "Trade rumor",
                            response = "Secret stock.",
                            executed = false,
                            vampireAltEnabled = true,
                            vampireAltText = "Merchant ledger.",
                            vampireAltUnlocked = false,
                        },
                        {
                            npcName = "Vulnerable Citizen",
                            zoneId = 381,
                            clue = "Ask citizen",
                            response = "Saw nothing.",
                            executed = false,
                            vampireAltEnabled = true,
                            vampireAltText = "Blood-stained note.",
                            vampireAltUnlocked = false,
                        },
                        {
                            npcName = "Invulnerable Noble",
                            zoneId = 381,
                            clue = "Ask noble",
                            response = "Leave me.",
                            executed = false,
                            vampireAltEnabled = true,
                            vampireAltText = "Ignored without Feed.",
                            vampireAltUnlocked = false,
                        },
                        {
                            npcName = "Plain Citizen",
                            zoneId = 381,
                            clue = "Ask plain",
                            response = "Hello.",
                            executed = false,
                            vampireAltEnabled = false,
                            vampireAltUnlocked = false,
                        },
                    },
                },
            },
        })
        RPQuest.DialogueInjector:Initialize()
        RPQuest.DialogueInjector:ClearSeenDialoguesForQuest(910)
        RPQuest.QuestRepository:SetActiveQuest(910)

        local origGetUnitWorldPosition = _G.GetUnitWorldPosition
        _G.GetUnitWorldPosition = function() return 381, 10000, 0, 20000 end

        -- 1. Priority 1 (Mesmerize): Invulnerable NPC with occupation caption -> Mesmerize wins
        mockState.now = 2000
        mockState.reticleExists = true
        mockState.reticleIsPlayer = false
        mockState.reticleIsDead = false
        mockState.reticleName = "Service Merchant^m"
        mockState.reticleAttackable = false
        mockState.reticleCaption = "Merchant"
        mockState.reticleReaction = UNIT_REACTION_FRIENDLY
        mockState.csaMessages = {}
        mockState.chatMessages = {}
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE, "Service Merchant^m")
        AssertEqual(#mockState.csaMessages, 1, "Mesmerize variant emits 1 large CSA")
        AssertEqual(mockState.csaMessages[1].category, CSA_CATEGORY_LARGE_TEXT, "Mesmerize variant uses large CSA")
        AssertEqual(mockState.csaMessages[1].subText, RPQuest.Locale:Get("CSA_VAMPIRE_REFUSAL_MESMERIZE"), "Mesmerize subtitle emitted")

        -- 2. Priority 2 (Vampire Feed): Vulnerable citizen (attackable, no occupation) + vampireAltEnabled -> Feed message
        mockState.now = 2010
        mockState.reticleName = "Vulnerable Citizen"
        mockState.reticleAttackable = true
        mockState.reticleCaption = ""
        mockState.reticleReaction = UNIT_REACTION_NEUTRAL
        mockState.csaMessages = {}
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE, "Vulnerable Citizen")
        AssertEqual(#mockState.csaMessages, 1, "Feed variant emits 1 large CSA")
        AssertEqual(mockState.csaMessages[1].subText, RPQuest.Locale:Get("CSA_VAMPIRE_REFUSAL_FEED"), "Feed subtitle emitted")

        -- 2b. Empty interactTargetName falls back to reticleover unit name
        mockState.now = 2015
        mockState.reticleName = "Vulnerable Citizen"
        mockState.reticleAttackable = true
        mockState.reticleCaption = ""
        mockState.reticleReaction = UNIT_REACTION_NEUTRAL
        mockState.csaMessages = {}
        RPQuest.DialogueInjector:ClearSeenDialoguesForQuest(910)
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE, "")
        AssertEqual(#mockState.csaMessages, 1, "Empty interactTargetName falls back to reticleover")
        AssertEqual(mockState.csaMessages[1].subText, RPQuest.Locale:Get("CSA_VAMPIRE_REFUSAL_FEED"), "Empty interactTargetName still emits Feed subtitle")

        -- 3. Fallback when invulnerable without occupation (neither Mesmerize nor Feed applies)
        mockState.now = 2020
        mockState.reticleName = "Invulnerable Noble"
        mockState.reticleAttackable = false
        mockState.reticleCaption = ""
        mockState.reticleReaction = UNIT_REACTION_FRIENDLY
        mockState.csaMessages = {}
        mockState.chatMessages = {}
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE, "Invulnerable Noble")
        AssertEqual(#mockState.csaMessages, 1, "Invulnerable non-service NPC falls back to generic refusal CSA")
        AssertEqual(mockState.csaMessages[1].subText, RPQuest.Locale:Get("CSA_VAMPIRE_REFUSAL_SUBTITLE"), "Invulnerable non-service NPC uses generic refusal subtitle")

        -- 4. Fallback: Vulnerable citizen with vampireAltEnabled == false -> generic refusal warning
        mockState.now = 2030
        mockState.reticleName = "Plain Citizen"
        mockState.reticleAttackable = true
        mockState.reticleCaption = ""
        mockState.csaMessages = {}
        EVENT_MANAGER:FireEvent(EVENT_CLIENT_INTERACT_RESULT, CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE, "Plain Citizen")
        AssertEqual(#mockState.csaMessages, 1, "Fallback emits 1 large CSA")
        AssertEqual(mockState.csaMessages[1].subText, RPQuest.Locale:Get("CSA_VAMPIRE_REFUSAL_SUBTITLE"), "Fallback uses generic refusal subtitle")

        mockState.now = nil
        mockState.reticleCaption = nil
        mockState.reticleAttackable = true
        mockState.reticleReaction = UNIT_REACTION_NEUTRAL
        _G.GetUnitWorldPosition = origGetUnitWorldPosition
    end)

    RunTest("DialogueInjector: on-demand parchment read option after NPC response (Issue #562)", function()
        local roles = RPQuest.Constants.QUEST_ROLE
        local statuses = RPQuest.Constants.QUEST_STATUS
        local resolutions = RPQuest.Constants.QUEST_RESOLUTION
        local lifecycles = RPQuest.Constants.QUEST_LIFECYCLE
        RPQuest.QuestRepository:Initialize({
            nextId = 922,
            quests = {
                {
                    id = 920,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Secret Letter Quest",
                    description = "Deliver and read.",
                    role = roles.RECEIVED,
                    lifecycle = lifecycles.RECEIVED,
                    resolution = resolutions.ACCEPTED,
                    status = statuses.ACTIVE,
                    completed = false,
                    targets = {},
                    discoveries = {},
                    dialogues = {
                        {
                            npcName = "Archivist",
                            zoneId = 381,
                            clue = "Ask about the archive",
                            response = "Here, read this note carefully.",
                            required = true,
                            executed = false,
                            parchmentEnabled = true,
                            parchmentUnlocked = false,
                            parchmentTitle = "Archivist Note",
                            parchmentBody = "Meet at midnight.",
                            parchmentMedium = "scroll",
                        },
                    },
                },
                {
                    id = 921,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Cap Quest",
                    description = "Test cap.",
                    role = roles.RECEIVED,
                    lifecycle = lifecycles.RECEIVED,
                    resolution = resolutions.ACCEPTED,
                    status = statuses.ACTIVE,
                    completed = false,
                    targets = {},
                    discoveries = {},
                    dialogues = {
                        {
                            npcName = "Archivist",
                            zoneId = 381,
                            clue = "Ask about the archive",
                            response = "Note unlocked.",
                            required = true,
                            executed = true,
                            parchmentEnabled = true,
                            parchmentUnlocked = true,
                            parchmentTitle = "Archivist Note",
                            parchmentBody = "Secret.",
                            parchmentMedium = "scroll",
                        },
                    },
                },
            },
        })
        RPQuest.DialogueInjector:Initialize()
        RPQuest.DialogueInjector:ClearSeenDialoguesForQuest(920)
        RPQuest.DialogueInjector:ClearSeenDialoguesForQuest(921)
        RPQuest.QuestRepository:SetActiveQuest(920)

        local origUnitName = _G.GetUnitName
        local origGetUnitWorldPosition = _G.GetUnitWorldPosition
        local origZOInteraction = _G.ZO_Interaction
        local origShowDialogueParchment = RPQuest.Announcements.ShowDialogueParchment

        _G.GetUnitName = function(unitTag)
            if unitTag == "interact" then return "Archivist^m" end
            return origUnitName(unitTag)
        end
        _G.GetUnitWorldPosition = function() return 381, 10000, 0, 20000 end
        mockState.isInteracting = true
        mockState.playerInCombat = false
        mockState.showingDialog = false
        _G.CHATTER_TALK_CHOICE = 1
        _G.CHATTER_GOODBYE = 2
        _G.MAX_CHATTER_OPTIONS = 10

        local parchmentCalls = {}
        RPQuest.Announcements.ShowDialogueParchment = function(self, quest, dialogue, options)
            table.insert(parchmentCalls, { quest = quest, dialogue = dialogue, options = options })
            return origShowDialogueParchment(self, quest, dialogue, options)
        end

        local bodyTextValue = "Welcome."
        local populatedOptions = {}
        local updateCalls = 0
        local mockBodyLabel = { SetText = function(_, txt) bodyTextValue = txt end }
        local mockControl = { GetNamedChild = function(_, name) if name == "TargetAreaBodyText" then return mockBodyLabel end end }

        local MockInteraction = { optionControls = {}, control = mockControl }
        function MockInteraction:PopulateChatterOption(controlID, optionIndex, optionText, optionType, _optionalArg, _isImportant, chosenBefore)
            self.optionControls[controlID] = { chosenBefore = chosenBefore, SetColor = function(c, r, g, b, a) c._color = { r, g, b, a } end }
            table.insert(populatedOptions, {
                controlID = controlID,
                optionIndex = optionIndex,
                optionText = optionText,
                optionType = optionType,
                chosenBefore = chosenBefore,
            })
        end
        function MockInteraction:FinalizeChatterOptions(_optionCount)
        end
        function MockInteraction:PopulateChatterOptions(optionCount)
            populatedOptions = {}
            for i = 1, optionCount do
                self:PopulateChatterOption(i, i, "Native " .. i, CHATTER_TALK_CHOICE)
            end
            local nextId = optionCount + 1
            self:PopulateChatterOption(nextId, function() end, "Goodbye", CHATTER_GOODBYE)
            self:FinalizeChatterOptions(nextId)
            return nextId, {}
        end
        function MockInteraction:UpdateChatterOptions(optionCount, backToTOCOption)
            updateCalls = updateCalls + 1
            self:PopulateChatterOptions(optionCount, backToTOCOption)
        end

        _G.ZO_Interaction = MockInteraction
        RPQuest.DialogueInjector:InstallHooks()

        -- 1. Initially only the clue option appears (not the read option)
        local initialCount = MockInteraction:PopulateChatterOptions(1)
        AssertEqual(initialCount, 3, "Initially 1 native + clue + goodbye = 3")
        AssertEqual(populatedOptions[2].optionText, "Ask about the archive", "Clue option injected")
        AssertEqual(populatedOptions[3].optionType, CHATTER_GOODBYE, "Goodbye is last")

        -- 2. Clicking the clue displays response, unlocks parchmentUnlocked, does NOT auto-open LORE_READER,
        --    and dynamically refreshes chatter options with a separate Read option even though quest completed
        populatedOptions[2].optionIndex()
        local savedQuest = RPQuest.QuestRepository:GetQuestById(920)
        AssertEqual(bodyTextValue, "Here, read this note carefully.", "NPC response displayed")
        AssertEqual(savedQuest.dialogues[1].parchmentUnlocked, true, "parchmentUnlocked set to true")
        AssertEqual(savedQuest.completed, true, "Single-dialogue quest is now completed")
        AssertEqual(#parchmentCalls, 0, "LORE_READER NOT auto-opened on dialogue clue click")
        AssertEqual(updateCalls, 1, "UpdateChatterOptions called dynamically to add read option")

        local expectedReadLabel = RPQuest.Locale:Get("DIALOGUE_READ_PARCHMENT_OPTION", "Archivist Note")
        local readOption = nil
        for _, opt in ipairs(populatedOptions) do
            if opt.optionText == expectedReadLabel then
                readOption = opt
                break
            end
        end
        AssertTrue(readOption ~= nil, "Separate read option appears with localized title")
        AssertEqual(populatedOptions[#populatedOptions].optionType, CHATTER_GOODBYE, "Goodbye remains last after dynamic refresh")

        -- 3. Selecting the read option opens LORE_READER with allowDuringInteraction = true
        mockState.loreReaderCalls = {}
        readOption.optionIndex()
        AssertEqual(#parchmentCalls, 1, "Read option triggers ShowDialogueParchment once")
        AssertEqual(parchmentCalls[1].options.autoOpen, true, "Read option respects autoOpen guards")
        AssertEqual(parchmentCalls[1].options.allowDuringInteraction, true, "Read option allows during interaction")
        AssertEqual(#mockState.loreReaderCalls, 1, "LORE_READER opened during interaction")
        AssertEqual(mockState.loreReaderCalls[1].title, "Archivist Note", "LORE_READER title matches parchmentTitle")

        -- 4. Combat guard blocks opening while allowing interaction
        mockState.playerInCombat = true
        mockState.loreReaderCalls = {}
        readOption.optionIndex()
        AssertEqual(#mockState.loreReaderCalls, 0, "Combat guard still blocks read option")
        mockState.playerInCombat = false

        -- 5. EVENT_CHATTER_END clears sessionUnlockedParchments for completed quest
        EVENT_MANAGER:FireEvent(EVENT_CHATTER_END)
        local afterEndCount = MockInteraction:PopulateChatterOptions(1)
        AssertEqual(afterEndCount, 2, "After EVENT_CHATTER_END, completed quest no longer injects read option")

        -- 6. MAX_CHATTER_OPTIONS cap: with 8 native + goodbye (9), clue fits at 9 and read option is skipped safely
        RPQuest.QuestRepository:SetActiveQuest(921)
        local cappedCount = MockInteraction:PopulateChatterOptions(8)
        AssertEqual(cappedCount, 10, "At 8 native + goodbye, only clue fits within MAX_CHATTER_OPTIONS=10")
        AssertEqual(populatedOptions[9].optionText, "Ask about the archive", "Clue option fits at slot 9")
        AssertEqual(populatedOptions[10].optionType, CHATTER_GOODBYE, "Goodbye stays at slot 10 without overflow")

        -- Restore globals
        RPQuest.Announcements.ShowDialogueParchment = origShowDialogueParchment
        _G.GetUnitName = origUnitName
        _G.GetUnitWorldPosition = origGetUnitWorldPosition
        _G.ZO_Interaction = origZOInteraction
        mockState.isInteracting = false
    end)

    RunTest("Issue #588: Sequential dialogues, irreversible canonical choices, reset, and RPQ3 round-trip", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize()
        RPQuest.DialogueInjector:Initialize()

        local origUnitName = _G.GetUnitName
        local origGetUnitWorldPosition = _G.GetUnitWorldPosition
        local origZOInteraction = _G.ZO_Interaction
        local currentNpc = "Captain Vance"
        _G.GetUnitName = function(unitTag)
            if unitTag == "interact" then return currentNpc end
            return ""
        end
        _G.GetUnitWorldPosition = function()
            return 381, 0, 0, 0
        end

        local populatedOptions = {}
        local MockInteraction = {
            control = { GetNamedChild = function() return nil end },
            optionControls = {},
        }
        function MockInteraction:PopulateChatterOption(controlID, optionIndex, optionText, optionType)
            populatedOptions[controlID] = { optionIndex = optionIndex, optionText = optionText, optionType = optionType }
            return controlID
        end
        function MockInteraction:FinalizeChatterOptions(optionCount)
            return optionCount
        end
        function MockInteraction:PopulateChatterOptions(optionCount, backToTOCOption)
            populatedOptions = {}
            self:PopulateChatterOption(1, nil, "Goodbye", CHATTER_GOODBYE)
            return self:FinalizeChatterOptions(optionCount or 1)
        end
        function MockInteraction:UpdateChatterOptions(optionCount, backToTOCOption)
            return self:PopulateChatterOptions(optionCount, backToTOCOption)
        end
        _G.ZO_Interaction = MockInteraction
        RPQuest.DialogueInjector:InstallHooks()

        -- 1. Draft accepts multiple sequential lines and up to 2 choices per group on the same NPC
        repo:ResetDraft()
        local d1, i1 = repo:AddDraftDialogue("Captain Vance", 381, "Look to the docks.", "Step 1: Ask about the ship", true)
        AssertTrue(d1 ~= nil and i1 == 1, "First sequential dialogue added")
        local d2, i2 = repo:AddDraftDialogue("Captain Vance", 381, "The crew left at dusk.", "Step 2: Press for details", true)
        AssertTrue(d2 ~= nil and i2 == 2, "Second sequential dialogue on same NPC accepted")
        local d3, i3 = repo:AddDraftDialogue("Captain Vance", 381, "I will spare them.", "Choice A: Spare the crew", true, nil, nil, nil, nil, nil, nil, nil, "verdict")
        AssertTrue(d3 ~= nil and i3 == 3, "First canonical choice option added")
        local d4, i4 = repo:AddDraftDialogue("Captain Vance", 381, "Sound the alarm!", "Choice B: Arrest the crew", true, nil, nil, nil, nil, nil, nil, nil, "verdict")
        AssertTrue(d4 ~= nil and i4 == 4, "Second canonical choice option added")
        local d5, err5 = repo:AddDraftDialogue("Captain Vance", 381, "Third option.", "Choice C", true, nil, nil, nil, nil, nil, nil, nil, "verdict")
        AssertEqual(d5, nil, "3rd option in same choiceGroup rejected")
        AssertEqual(err5, RPQuest.Locale:Get("ALERT_DIALOGUE_CHOICE_LIMIT"), "3rd choice returns ALERT_DIALOGUE_CHOICE_LIMIT")

        -- 2. ShareCodec RPQ3 round-trip preserves sequential steps and choiceGroup
        local saved = repo:SaveDraft("Harbor Verdict", "Question Captain Vance.")
        local code = RPQuest.ShareCodec:EncodeQuest(saved)
        AssertTrue(type(code) == "string" and code:sub(1, 5) == "RPQ3:", "Quest encodes to RPQ3")
        local plan = RPQuest.MailTransport:BuildQuestMailPackets("", code, saved.title)
        AssertEqual(plan.fits, true, "Quest with sequential & choice dialogues fits mail budget")
        local imported = repo:ImportQuestFromCode(code, "@Master")
        AssertTrue(imported ~= nil, "Quest imported from RPQ3")
        AssertEqual(#imported.dialogues, 4, "All 4 dialogue entries preserved")
        AssertEqual(imported.dialogues[1].choiceGroup, nil, "Sequential step 1 has nil choiceGroup")
        AssertEqual(imported.dialogues[3].choiceGroup, "verdict", "Choice A preserves choiceGroup")
        AssertEqual(imported.dialogues[4].choiceGroup, "verdict", "Choice B preserves choiceGroup")

        -- 3. Sequential progression: only 1 option shown at a time, advances immediately on click
        repo:SetActiveQuest(imported.id)
        MockInteraction:PopulateChatterOptions(1)
        AssertEqual(#populatedOptions, 2, "Sequential step 1 injects exactly 1 option (+ goodbye)")
        AssertEqual(populatedOptions[1].optionText, "Step 1: Ask about the ship", "Step 1 option text shown")

        populatedOptions[1].optionIndex()
        AssertEqual(imported.dialogues[1].executed, true, "Step 1 marked executed")
        AssertEqual(imported.dialogues[2].executed, false, "Step 2 still pending")
        AssertEqual(populatedOptions[1].optionText, "Step 2: Press for details", "After clicking step 1, NPC advances to step 2")
        AssertEqual(populatedOptions[2].optionType, CHATTER_GOODBYE, "Goodbye stays last after advancing")

        -- 4. Canonical choice: both options shown while unchosen
        populatedOptions[1].optionIndex()
        AssertEqual(imported.dialogues[2].executed, true, "Step 2 marked executed")
        AssertEqual(populatedOptions[1].optionText, "Choice A: Spare the crew", "Choice A shown")
        AssertEqual(populatedOptions[2].optionText, "Choice B: Arrest the crew", "Choice B shown simultaneously")
        AssertEqual(populatedOptions[3].optionType, CHATTER_GOODBYE, "Goodbye stays after both choices")

        -- Pick Choice A: Choice B is locked out permanently and quest completes
        populatedOptions[1].optionIndex()
        AssertEqual(imported.dialogues[3].executed, true, "Choice A marked executed")
        AssertEqual(imported.dialogues[4].lockedOut, true, "Choice B marked lockedOut")
        AssertEqual(imported.dialogues[4].executed, false, "Choice B is NOT executed")
        AssertEqual(imported.completed, true, "Quest completes when all sequential steps and one canonical choice are resolved")

        -- Even if quest weren't completed, FindDialoguesForActiveQuest never returns lockedOut option
        imported.completed = false
        repo:SetActiveQuest(imported.id)
        local afterChoice = repo:FindDialoguesForActiveQuest("Captain Vance", 381)
        AssertEqual(#afterChoice, 1, "Only 1 option returned after canonical choice")
        AssertEqual(afterChoice[1].dialogueIndex, 3, "Only the chosen option (index 3) remains")

        -- Verify stale optionControls (e.g. duplicate Goodbye after shrinking 3 -> 2 options) are cleared on refresh
        local staleHidden = false
        local staleCleared = false
        local staleCtrl = {
            optionIndex = 99,
            SetHandler = function() end,
            SetHidden = function(_, hidden) staleHidden = hidden end,
        }
        MockInteraction.optionControls[3] = staleCtrl
        local qChoice = {
            id = 58899,
            title = "Stale Option Test",
            role = RPQuest.Constants.QUEST_ROLE.RECEIVED,
            lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.RECEIVED,
            resolution = "accepted",
            targets = {
                { name = "Bandit", requiredCount = 1, currentCount = 0 },
            },
            dialogues = {
                { npcName = "Captain Vance", zoneId = 381, clue = "Opt A", response = "Resp A", choiceGroup = "1", required = false },
                { npcName = "Captain Vance", zoneId = 381, clue = "Opt B", response = "Resp B", choiceGroup = "1", required = false },
            },
        }
        repo.savedVars.quests = repo.savedVars.quests or {}
        table.insert(repo.savedVars.quests, qChoice)
        repo:SetActiveQuest(58899)
        MockInteraction:PopulateChatterOptions(1)
        populatedOptions[1].optionIndex()
        staleCleared = (staleCtrl.optionIndex == nil)
        AssertEqual(staleHidden, true, "Stale option control hidden when UpdateChatterOptions shrinks option count")
        AssertEqual(staleCleared, true, "Stale option control optionIndex cleared on refresh")

        -- 5. Reset clears executed and lockedOut so sequence restarts cleanly
        repo:ResetQuest(imported.id)
        AssertEqual(imported.dialogues[1].executed, false, "Reset clears step 1 executed")
        AssertEqual(imported.dialogues[3].executed, false, "Reset clears choice A executed")
        AssertEqual(imported.dialogues[4].lockedOut, false, "Reset clears choice B lockedOut")
        local afterReset = repo:FindDialoguesForActiveQuest("Captain Vance", 381)
        AssertEqual(#afterReset, 1, "After reset, sequential step 1 is shown again")
        AssertEqual(afterReset[1].dialogueIndex, 1, "After reset, NPC starts at step 1")

        _G.GetUnitName = origUnitName
        _G.GetUnitWorldPosition = origGetUnitWorldPosition
        _G.ZO_Interaction = origZOInteraction
    end)

    RunTest("Issue #601: mission-level mutex blocks Vampire Feed when a choiceGroup is active", function()
        local repo = RPQuest.QuestRepository
        local store = RPQuest.QuestDraftStore
        repo:Initialize(repo:GetDefaults())
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        AssertEqual(store:HasActiveChoiceGroupDialogue(nil), false, "Nil dialogue list has no choiceGroup")
        AssertEqual(store:HasActiveChoiceGroupDialogue({ { npcName = "A" } }), false, "Dialogue without choiceGroup is not active")
        AssertEqual(store:HasActiveChoiceGroupDialogue({ { choiceGroup = "   " } }), false, "Blank choiceGroup is not active")
        AssertEqual(store:HasActiveChoiceGroupDialogue({ { choiceGroup = "verdict" } }), true, "Non-empty choiceGroup is detected")
        AssertEqual(store:HasVampireAltDialogue({ { vampireAltEnabled = false } }), false, "Dialogue with vampireAlt disabled is not detected")
        AssertEqual(store:HasVampireAltDialogue({ { vampireAltEnabled = true } }), true, "Dialogue with vampireAlt enabled is detected")

        local function AddDialogue(npcName, clue, choiceGroup)
            local _, idx = repo:AddDraftDialogue(npcName, 381, "Reply", clue, false, nil, nil, nil, nil, nil, nil, nil, choiceGroup)
            return idx
        end

        -- 1. Baseline: no choiceGroup in mission -> Feed is eligible
        repo:ResetDraft()
        local feedIdx = AddDialogue("Feed Target", "Ask about feed", nil)
        repo:UpdateDraftDialogue(feedIdx, { vampireAltEnabled = true, vampireAltText = "Feed secret" })
        local feedOnly = repo:SaveDraft("Feed Only", "Feed eligible")
        repo:SetActiveQuest(feedOnly.id)
        local q1, idx1, entry1 = repo:FindPendingVampireFeedDialogue("Feed Target", 381)
        AssertTrue(q1 ~= nil and idx1 == feedIdx and entry1 ~= nil, "Feed resolves when mission has no choiceGroup")

        -- 2. Same NPC has an active choiceGroup -> Feed guard returns nil
        repo:ResetDraft()
        local sameFeedIdx = AddDialogue("Feed Target", "Ask about feed", nil)
        repo:UpdateDraftDialogue(sameFeedIdx, { vampireAltEnabled = true, vampireAltText = "Feed secret" })
        AddDialogue("Feed Target", "Option A", "same_group")
        AddDialogue("Feed Target", "Option B", "same_group")
        local sameQuest = repo:SaveDraft("Same NPC Mixed", "Guard on same NPC")
        repo:SetActiveQuest(sameQuest.id)
        local q2, idx2, entry2 = repo:FindPendingVampireFeedDialogue("Feed Target", 381)
        AssertEqual(q2, nil, "Feed returns nil when same NPC has a choiceGroup")
        AssertEqual(idx2, nil, "No dialogue index returned when same NPC has a choiceGroup")
        AssertEqual(entry2, nil, "No dialogue entry returned when same NPC has a choiceGroup")

        -- 3. Another NPC has an active choiceGroup -> Feed guard also returns nil
        repo:ResetDraft()
        local crossFeedIdx = AddDialogue("Feed Target", "Ask about feed", nil)
        repo:UpdateDraftDialogue(crossFeedIdx, { vampireAltEnabled = true, vampireAltText = "Feed secret" })
        AddDialogue("Choice Giver", "Option A", "other_group")
        AddDialogue("Choice Giver", "Option B", "other_group")
        local crossQuest = repo:SaveDraft("Other NPC Mixed", "Guard on another NPC")
        repo:SetActiveQuest(crossQuest.id)
        local q3 = repo:FindPendingVampireFeedDialogue("Feed Target", 381)
        AssertEqual(q3, nil, "Feed returns nil when another NPC has a choiceGroup")

        -- 4. Mission with only a choiceGroup and no Feed enabled
        repo:ResetDraft()
        AddDialogue("Choice Giver", "Option A", "choice_only")
        AddDialogue("Choice Giver", "Option B", "choice_only")
        local choiceOnly = repo:SaveDraft("Choice Only", "No Feed")
        repo:SetActiveQuest(choiceOnly.id)
        local q4 = repo:FindPendingVampireFeedDialogue("Choice Giver", 381)
        AssertEqual(q4, nil, "Feed returns nil for a choice-only mission")
    end)

end
