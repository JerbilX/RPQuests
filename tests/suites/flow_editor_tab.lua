-- ============================================================================
-- RPQuest Test Suite: Issue #509 - Unified Flow Editor Tab (ADR-0026)
-- ============================================================================
return function(T)
    local RunTest = T.RunTest
    local AssertEqual = T.AssertEqual
    local AssertTrue = T.AssertTrue
    local mockState = T.mockState
    local mockPinManager = T.mockPinManager

    local function SetupMaps()
        mockState.zoneIdToMapId = { [41] = 7, [103] = 198, [57] = 537 }
        mockState.mapIdToName = { [7] = "Stonefalls", [198] = "Riften", [537] = "Deshaan" }
        mockState.zoneIdToName = {}
        mockState.mapId = 999
        mockState.zoneId = 0
        mockState.mapName = "Other"
        mockState.mapType = MAPTYPE_ZONE
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockState.projectedPositions = nil
    end

    local function AddThreeMixedSteps(repo)
        repo:AddDraftDiscoveryPoint({
            zoneId = 41, worldX = 1000, worldY = 0, worldZ = 2000,
            mapId = 7, mapName = "Stonefalls", x = 0.2, y = 0.3, radius = 800,
            message = "Observe the crow",
        })
        repo:UpdateDraftDiscoveryPoint(1, { required = true })
        repo:AddDraftDialogue("Riften Guard", 103, "Resp", "Ask about the key", true)
        repo:SetDraftCapturedTarget({
            targetName = "Deshaan Cultist", mapId = 537, zoneId = 57, mapName = "Deshaan",
            targetX = 0.4, targetY = 0.5,
        })
    end

    RunTest("Issue #509: Flow tab registered between dialogue/rules and renders ordered mixed steps with badges", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        SetupMaps()
        local repo = RPQuest.QuestRepository
        repo:Initialize({})
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenCreateEditor()

        local tabDefs = RPQuest.Constants.UI.EDITOR_TABS
        local flowIndex = nil
        local dialogueIndex = nil
        local rulesIndex = nil
        local flowDef = nil
        for i, def in ipairs(tabDefs) do
            if def.key == "flow" then
                flowIndex = i
                flowDef = def
            elseif def.key == "dialogue" then
                dialogueIndex = i
            elseif def.key == "rules" then
                rulesIndex = i
            end
        end
        AssertTrue(flowIndex ~= nil, "flow tab exists in UI.EDITOR_TABS")
        AssertEqual(flowIndex, dialogueIndex + 1, "flow tab is placed right after dialogue")
        AssertEqual(rulesIndex, flowIndex + 1, "flow tab is placed right before rules")
        AssertEqual(flowDef.localeKey, "LABEL_EDITOR_TAB_FLOW", "flow tab uses LABEL_EDITOR_TAB_FLOW")
        AssertEqual(flowDef.normal, "/esoui/art/worldmap/map_indexicon_quests_up.dds", "flow tab normal texture")
        AssertEqual(flowDef.pressed, "/esoui/art/worldmap/map_indexicon_quests_down.dds", "flow tab pressed texture")
        AssertEqual(flowDef.over, "/esoui/art/worldmap/map_indexicon_quests_over.dds", "flow tab over texture")
        AssertTrue(tab.editorSectionsByKey.flow ~= nil, "Flow section built in JournalEditorPane")
        AssertTrue(tab.editorTabButtons.flow ~= nil, "Flow tab icon button built")

        -- Empty draft: no selection, empty state visible, empty badge
        tab:SelectEditorTab("flow")
        tab:RefreshEditorPane()
        AssertEqual(tab.selectedFlowIndex, nil, "Empty flow clears selectedFlowIndex")
        AssertEqual(tab.lblFlowEmpty:IsHidden(), false, "Empty state visible with zero steps")
        AssertEqual(RPQuest.JournalEditorPane.GetSectionBadge(repo:GetDraft(), "flow"), "", "Empty flow has no badge")

        AddThreeMixedSteps(repo)
        tab:RefreshEditorPane()
        local draft = repo:GetDraft()
        AssertEqual(#draft.flow, 3, "Draft flow contains all three mixed steps")
        AssertEqual(tab.selectedFlowIndex, 1, "Refresh auto-populates valid selectedFlowIndex")
        AssertEqual(tab.lblFlowEmpty:IsHidden(), true, "Empty state hidden when steps exist")
        AssertTrue(RPQuest.JournalEditorPane.GetSectionBadge(draft, "flow"):find("[3]", 1, true) ~= nil, "Flow badge shows [3]")
        AssertTrue(tab.editorActiveTabLabel:GetText():find("[3]", 1, true) ~= nil, "Active Flow tab title shows [3] badge")

        local row1 = tab.flowRows[1]:GetText()
        AssertTrue(row1:find("#1", 1, true) ~= nil, "Row 1 shows position #1")
        AssertTrue(row1:find("Discovery", 1, true) ~= nil, "Row 1 shows Discovery type")
        AssertTrue(row1:find("Stonefalls", 1, true) ~= nil, "Row 1 shows resolved map name")
        AssertTrue(row1:find("Observe the crow", 1, true) ~= nil, "Row 1 shows discovery message summary")
        AssertTrue(row1:find("[Required]", 1, true) ~= nil, "Row 1 shows Required badge")

        local row2 = tab.flowRows[2]:GetText()
        AssertTrue(row2:find("#2", 1, true) ~= nil, "Row 2 shows position #2")
        AssertTrue(row2:find("Dialogue", 1, true) ~= nil, "Row 2 shows Dialogue type")
        AssertTrue(row2:find("Riften", 1, true) ~= nil, "Legacy dialogue with only zoneId resolves map name via GetMapIdByZoneId/GetMapNameById")
        AssertTrue(row2:find("Riften Guard", 1, true) ~= nil, "Row 2 shows dialogue NPC summary")
        AssertTrue(row2:find("Ask about the key", 1, true) == nil, "Row 2 omits dialogue clue text")
        AssertTrue(row2:find("[Required]", 1, true) ~= nil, "Row 2 shows Required badge")

        local row3 = tab.flowRows[3]:GetText()
        AssertTrue(row3:find("#3", 1, true) ~= nil, "Row 3 shows position #3")
        AssertTrue(row3:find("Target", 1, true) ~= nil, "Row 3 shows Target type")
        AssertTrue(row3:find("Deshaan", 1, true) ~= nil, "Row 3 shows target map name")
        AssertTrue(row3:find("Deshaan Cultist", 1, true) ~= nil, "Row 3 shows formatted target summary")
        AssertTrue(row3:find("[Required]", 1, true) ~= nil, "Required target shows Required badge")

        -- Inline row controls replace old bottom bar
        AssertEqual(tab.lblFlowDetail:IsHidden(), true, "Old bottom detail label hidden")
        AssertEqual(tab.btnMoveFlowUp:IsHidden(), true, "Old bottom Up button hidden")
        AssertEqual(tab.btnMoveFlowDown:IsHidden(), true, "Old bottom Down button hidden")
        AssertEqual(tab.btnFlowPreviewMap:IsHidden(), true, "Old bottom Preview button hidden")
        AssertEqual(tab.flowRows[1].btnUp:IsEnabled(), false, "Row 1 inline Up disabled")
        AssertEqual(tab.flowRows[1].btnDown:IsEnabled(), true, "Row 1 inline Down enabled")
        AssertEqual(tab.flowRows[2].btnUp:IsEnabled(), true, "Row 2 inline Up enabled")
        AssertEqual(tab.flowRows[2].btnDown:IsEnabled(), true, "Row 2 inline Down enabled")
        AssertEqual(tab.flowRows[3].btnUp:IsEnabled(), true, "Row 3 inline Up enabled")
        AssertEqual(tab.flowRows[3].btnDown:IsEnabled(), false, "Row 3 inline Down disabled")

        -- Zone-name fallback and Zone #<id> / no-location fallbacks
        repo:ResetDraft()
        repo:AddDraftDialogue("Lost NPC", 777, "Resp", "Lost clue", false)
        tab:RefreshEditorPane()
        AssertTrue(tab.flowRows[1]:GetText():find("Zone #777", 1, true) ~= nil, "Unresolved zoneId falls back to Zone #<id>")

        repo:ResetDraft()
        repo:AddDraftDialogue("Nowhere NPC", 0, "Resp", "No clue", false)
        tab:RefreshEditorPane()
        AssertTrue(tab.flowRows[1]:GetText():find("No location", 1, true) ~= nil, "Step without map or zoneId shows no location")
        AssertTrue(tab.flowRows[1]:GetText():find("[Required]", 1, true) == nil, "Optional dialogue omits Required badge")

        repo:ResetDraft()
        tab:RefreshEditorPane()
        AssertEqual(tab.selectedFlowIndex, nil, "Clearing all steps resets selectedFlowIndex to nil")
        AssertEqual(tab.lblFlowEmpty:IsHidden(), false, "Empty state returns after clearing steps")
        AssertEqual(tab.flowRows[1]:IsHidden(), true, "Pooled row hides when flow becomes empty")
        AssertEqual(RPQuest.JournalEditorPane.GetSectionBadge(repo:GetDraft(), "flow"), "", "Badge clears when flow is empty")
    end)

    RunTest("Issue #509: Flow Up/Down buttons reorder steps, preserve moved selection, toggle edges, and refresh derived map", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        SetupMaps()
        local repo = RPQuest.QuestRepository
        repo:Initialize({})
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenCreateEditor()

        repo:AddDraftDialogue("Riften Guard", 103, "Resp", "Clue", false)
        repo:AddDraftDiscoveryPoint({
            zoneId = 41, worldX = 1000, worldY = 0, worldZ = 2000,
            mapId = 7, mapName = "Stonefalls", x = 0.2, y = 0.3, radius = 800,
            message = "D1",
        })
        repo:SetDraftCapturedTarget({
            targetName = "Deshaan Cultist", mapId = 537, zoneId = 57, mapName = "Deshaan",
            targetX = 0.4, targetY = 0.5,
        })
        tab:SelectEditorTab("flow")
        tab:RefreshEditorPane()
        local draft = repo:GetDraft()
        AssertEqual(#draft.flow, 3, "Three mixed steps in flow")
        AssertEqual(draft.flow[1].kind, "dialogue", "Dialogue is flow step 1")
        AssertEqual(draft.mapId, 198, "Derived root mapId starts at Riften")
        AssertEqual(tab.selectedFlowIndex, 1, "Selection starts at step 1")
        AssertEqual(tab.flowRows[1].btnUp:IsEnabled(), false, "Up disabled at first step")
        AssertEqual(tab.flowRows[1].btnDown:IsEnabled(), true, "Down enabled at first step")

        -- Move step 2 (discovery) up to front via inline arrow
        tab.flowRows[2].btnUp:FireHandler("OnClicked")
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "discovery", "Move up swaps discovery to first")
        AssertEqual(draft.flow[2].kind, "dialogue", "Dialogue shifts to second")
        AssertEqual(tab.selectedFlowIndex, 1, "Selection remains on moved step at new position 1")
        AssertEqual(draft.mapId, 7, "Derived root mapId refreshes to Stonefalls immediately")
        AssertEqual(draft.mapName, "Stonefalls", "Derived root mapName refreshes to Stonefalls")
        AssertEqual(tab.flowRows[1].btnUp:IsEnabled(), false, "Up disabled at new first position")
        AssertEqual(tab.flowRows[1].btnDown:IsEnabled(), true, "Down enabled at new first position")
        AssertTrue(tab.flowRows[1]:GetText():find("D1", 1, true) ~= nil, "Rendered row 1 follows reordered flow")

        -- Move step 1 down back to position 2 via inline arrow
        tab.flowRows[1].btnDown:FireHandler("OnClicked")
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "dialogue", "Dialogue returns to first")
        AssertEqual(tab.selectedFlowIndex, 2, "Selection follows moved step down to 2")
        AssertEqual(draft.mapId, 198, "Derived root mapId refreshes back to Riften")
        AssertEqual(tab.flowRows[2].btnUp:IsEnabled(), true, "Up enabled at middle position")
        AssertEqual(tab.flowRows[2].btnDown:IsEnabled(), true, "Down enabled at middle position")

        -- Last step: Down disabled at edge
        AssertEqual(tab.flowRows[3].btnDown:IsEnabled(), false, "Down disabled at last step")
        AssertEqual(tab.flowRows[3].btnUp:IsEnabled(), true, "Up enabled at last step")

        -- Move target all the way to front; derived location switches to Deshaan
        tab.flowRows[3].btnUp:FireHandler("OnClicked")
        draft = repo:GetDraft()
        AssertEqual(draft.flow[2].kind, "target", "Target moves to position 2")
        AssertEqual(tab.selectedFlowIndex, 2, "Selection follows target to position 2")
        tab.flowRows[2].btnUp:FireHandler("OnClicked")
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "target", "Target moves to front")
        AssertEqual(tab.selectedFlowIndex, 1, "Selection follows target to front")
        AssertEqual(draft.mapId, 537, "Derived root mapId refreshes to Deshaan")
        AssertEqual(draft.zoneId, 57, "Derived root zoneId refreshes to 57")
        AssertEqual(draft.mapName, "Deshaan", "Derived root mapName refreshes to Deshaan")
        AssertEqual(tab.flowRows[1].btnUp:IsEnabled(), false, "Up disabled after target reaches front")
        AssertEqual(tab.flowRows[1].btnDown:IsEnabled(), true, "Down enabled after target reaches front")
    end)

    RunTest("Issue #509: Flow inline map preview opens row step map without leaving editor or mutating draft", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        SetupMaps()
        local repo = RPQuest.QuestRepository
        repo:Initialize({})
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenCreateEditor()
        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil
        SCENE_MANAGER:Hide("worldMap")
        mockPinManager._createdPins = {}

        AddThreeMixedSteps(repo)
        tab:SelectEditorTab("flow")
        tab:RefreshEditorPane()
        local draft = repo:GetDraft()
        local editingQuestId = draft.editingQuestId
        local titleBefore = draft.title

        AssertEqual(tab.btnFlowPreviewMap:IsHidden(), true, "Old bottom preview button hidden")
        AssertEqual(tab.flowRows[1].btnMap:IsEnabled(), true, "Inline map preview enabled for located step 1")

        mockState.mapId = 999
        tab.flowRows[1].btnMap:FireHandler("OnClicked")
        AssertEqual(mockState.mapId, 7, "Preview opens discovery map Stonefalls")
        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "Preview keeps editor view mode")
        AssertEqual(tab.activeEditorTab, "flow", "Preview keeps Flow tab active")
        AssertEqual(repo:GetDraft().editingQuestId, editingQuestId, "Preview does not discard draft editing context")
        AssertEqual(repo:GetDraft().title, titleBefore, "Preview does not mutate draft title")
        AssertEqual(#repo:GetDraft().flow, 3, "Preview preserves draft flow")
        AssertEqual(#repo:GetDraft().discoveries, 1, "Preview preserves draft discoveries")
        AssertEqual(#repo:GetDraft().dialogues, 1, "Preview preserves draft dialogues")
        AssertEqual(#repo:GetDraft().targets, 1, "Preview preserves draft targets")

        AssertEqual(tab.flowRows[2].btnMap:IsEnabled(), true, "Preview enabled for legacy dialogue with zoneId")
        mockState.mapId = 999
        tab.flowRows[2].btnMap:FireHandler("OnClicked")
        AssertEqual(mockState.mapId, 198, "Preview opens legacy dialogue map Riften via zoneId")

        AssertEqual(tab.flowRows[3].btnMap:IsEnabled(), true, "Preview enabled for located target step")
        mockState.mapId = 999
        tab.flowRows[3].btnMap:FireHandler("OnClicked")
        AssertEqual(mockState.mapId, 537, "Preview opens target map Deshaan")

        -- Unlocated step disables its own inline preview icon without affecting others
        repo:AddDraftDialogue("Lost NPC", 0, "Resp", "Clue", false)
        tab:RefreshEditorPane()
        draft = repo:GetDraft()
        AssertEqual(#draft.flow, 4, "Unlocated dialogue appended to flow")
        AssertEqual(tab.flowRows[4].btnMap:IsEnabled(), false, "Preview disabled when step has no resolvable location")
        AssertEqual(RPQuest.JournalEditorPane.CanPreviewFlowStep(tab, draft, 4), false, "CanPreviewFlowStep false for unlocated step")
        mockState.mapId = 999
        tab.flowRows[4].btnMap:FireHandler("OnClicked")
        AssertEqual(mockState.mapId, 999, "Disabled preview does not open fallback map")

        -- Empty flow hides all rows and clears selection
        repo:ResetDraft()
        tab:RefreshEditorPane()
        AssertEqual(tab.selectedFlowIndex, nil, "Empty flow clears selection")
        AssertEqual(tab.flowRows[1]:IsHidden(), true, "Pooled row hidden when flow is empty")

        SCENE_MANAGER:Hide("worldMap")
    end)
end
