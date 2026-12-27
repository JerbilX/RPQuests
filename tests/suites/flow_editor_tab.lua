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
        AssertTrue(row2:find("Ask about the key", 1, true) ~= nil, "Row 2 shows dialogue clue summary")
        AssertTrue(row2:find("[Required]", 1, true) ~= nil, "Row 2 shows Required badge")

        local row3 = tab.flowRows[3]:GetText()
        AssertTrue(row3:find("#3", 1, true) ~= nil, "Row 3 shows position #3")
        AssertTrue(row3:find("Target", 1, true) ~= nil, "Row 3 shows Target type")
        AssertTrue(row3:find("Deshaan", 1, true) ~= nil, "Row 3 shows target map name")
        AssertTrue(row3:find("Deshaan Cultist", 1, true) ~= nil, "Row 3 shows formatted target summary")
        AssertTrue(row3:find("[Required]", 1, true) ~= nil, "Required target shows Required badge")

        AssertTrue(tab.lblFlowDetail:GetText():find("#1", 1, true) ~= nil, "Detail panel shows selected step #1")
        AssertTrue(tab.lblFlowDetail:GetText():find("Observe the crow", 1, true) ~= nil, "Detail panel shows selected step summary")

        -- Selecting another row updates selectedFlowIndex and detail panel
        tab.flowRows[2]:FireHandler("OnClicked")
        AssertEqual(tab.selectedFlowIndex, 2, "Clicking a flow row selects it")
        AssertTrue(tab.lblFlowDetail:GetText():find("Riften Guard", 1, true) ~= nil, "Detail panel follows selected row")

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
        AssertEqual(tab.btnMoveFlowUp:IsEnabled(), false, "Up disabled at first step")
        AssertEqual(tab.btnMoveFlowDown:IsEnabled(), true, "Down enabled at first step")

        -- Select step 2 (discovery) and move it up to front
        tab.flowRows[2]:FireHandler("OnClicked")
        AssertEqual(tab.selectedFlowIndex, 2, "Row 2 selected")
        tab.btnMoveFlowUp:FireHandler("OnClicked")
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "discovery", "Move up swaps discovery to first")
        AssertEqual(draft.flow[2].kind, "dialogue", "Dialogue shifts to second")
        AssertEqual(tab.selectedFlowIndex, 1, "Selection remains on moved step at new position 1")
        AssertEqual(draft.mapId, 7, "Derived root mapId refreshes to Stonefalls immediately")
        AssertEqual(draft.mapName, "Stonefalls", "Derived root mapName refreshes to Stonefalls")
        AssertEqual(tab.btnMoveFlowUp:IsEnabled(), false, "Up disabled at new first position")
        AssertEqual(tab.btnMoveFlowDown:IsEnabled(), true, "Down enabled at new first position")
        AssertTrue(tab.flowRows[1]:GetText():find("D1", 1, true) ~= nil, "Rendered row 1 follows reordered flow")

        -- Move selected step down back to position 2
        tab.btnMoveFlowDown:FireHandler("OnClicked")
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "dialogue", "Dialogue returns to first")
        AssertEqual(tab.selectedFlowIndex, 2, "Selection follows moved step down to 2")
        AssertEqual(draft.mapId, 198, "Derived root mapId refreshes back to Riften")
        AssertEqual(tab.btnMoveFlowUp:IsEnabled(), true, "Up enabled at middle position")
        AssertEqual(tab.btnMoveFlowDown:IsEnabled(), true, "Down enabled at middle position")

        -- Select last step: Down disabled at edge
        tab.flowRows[3]:FireHandler("OnClicked")
        AssertEqual(tab.selectedFlowIndex, 3, "Row 3 selected")
        AssertEqual(tab.btnMoveFlowDown:IsEnabled(), false, "Down disabled at last step")
        AssertEqual(tab.btnMoveFlowUp:IsEnabled(), true, "Up enabled at last step")

        -- Move target all the way to front; derived location switches to Deshaan
        tab.btnMoveFlowUp:FireHandler("OnClicked")
        draft = repo:GetDraft()
        AssertEqual(draft.flow[2].kind, "target", "Target moves to position 2")
        AssertEqual(tab.selectedFlowIndex, 2, "Selection follows target to position 2")
        tab.btnMoveFlowUp:FireHandler("OnClicked")
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "target", "Target moves to front")
        AssertEqual(tab.selectedFlowIndex, 1, "Selection follows target to front")
        AssertEqual(draft.mapId, 537, "Derived root mapId refreshes to Deshaan")
        AssertEqual(draft.zoneId, 57, "Derived root zoneId refreshes to 57")
        AssertEqual(draft.mapName, "Deshaan", "Derived root mapName refreshes to Deshaan")
        AssertEqual(tab.btnMoveFlowUp:IsEnabled(), false, "Up disabled after target reaches front")
        AssertEqual(tab.btnMoveFlowDown:IsEnabled(), true, "Down enabled after target reaches front")
    end)

    RunTest("Issue #509: Flow preview [M] opens selected step map without leaving editor or mutating draft", function()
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

        AssertTrue(tab.btnFlowPreviewMap:GetText():find("[M]", 1, true) ~= nil, "Preview button label mentions [M]")
        AssertEqual(tab.btnFlowPreviewMap:IsEnabled(), true, "Preview enabled for located selected step 1")

        mockState.mapId = 999
        tab.btnFlowPreviewMap:FireHandler("OnClicked")
        AssertEqual(mockState.mapId, 7, "Preview opens selected discovery map Stonefalls")
        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "Preview keeps editor view mode")
        AssertEqual(tab.activeEditorTab, "flow", "Preview keeps Flow tab active")
        AssertEqual(repo:GetDraft().editingQuestId, editingQuestId, "Preview does not discard draft editing context")
        AssertEqual(repo:GetDraft().title, titleBefore, "Preview does not mutate draft title")
        AssertEqual(#repo:GetDraft().flow, 3, "Preview preserves draft flow")
        AssertEqual(#repo:GetDraft().discoveries, 1, "Preview preserves draft discoveries")
        AssertEqual(#repo:GetDraft().dialogues, 1, "Preview preserves draft dialogues")
        AssertEqual(#repo:GetDraft().targets, 1, "Preview preserves draft targets")

        tab.flowRows[2]:FireHandler("OnClicked")
        AssertEqual(tab.selectedFlowIndex, 2, "Legacy dialogue step selected")
        AssertEqual(tab.btnFlowPreviewMap:IsEnabled(), true, "Preview enabled for legacy dialogue with zoneId")
        mockState.mapId = 999
        tab.btnFlowPreviewMap:FireHandler("OnClicked")
        AssertEqual(mockState.mapId, 198, "Preview opens legacy dialogue map Riften via zoneId")

        tab.flowRows[3]:FireHandler("OnClicked")
        AssertEqual(tab.selectedFlowIndex, 3, "Target step selected")
        AssertEqual(tab.btnFlowPreviewMap:IsEnabled(), true, "Preview enabled for located target step")
        mockState.mapId = 999
        tab.btnFlowPreviewMap:FireHandler("OnClicked")
        AssertEqual(mockState.mapId, 537, "Preview opens target map Deshaan")

        -- Unlocated selected step disables preview even when another step in draft is locatable
        repo:AddDraftDialogue("Lost NPC", 0, "Resp", "Clue", false)
        tab:RefreshEditorPane()
        draft = repo:GetDraft()
        AssertEqual(#draft.flow, 4, "Unlocated dialogue appended to flow")
        tab.flowRows[4]:FireHandler("OnClicked")
        AssertEqual(tab.selectedFlowIndex, 4, "Unlocated step selected")
        AssertEqual(tab.btnFlowPreviewMap:IsEnabled(), false, "Preview disabled when selected step has no resolvable location")
        AssertEqual(RPQuest.JournalEditorPane.CanPreviewFlowStep(tab, draft, 4), false, "CanPreviewFlowStep false for unlocated selected step")
        mockState.mapId = 999
        tab.btnFlowPreviewMap:FireHandler("OnClicked")
        AssertEqual(mockState.mapId, 999, "Disabled preview does not open fallback map")

        -- Empty flow disables preview and clears selection
        repo:ResetDraft()
        tab:RefreshEditorPane()
        AssertEqual(tab.selectedFlowIndex, nil, "Empty flow clears selection")
        AssertEqual(tab.btnFlowPreviewMap:IsEnabled(), false, "Preview disabled when flow is empty")
        AssertEqual(tab.btnMoveFlowUp:IsEnabled(), false, "Up disabled when flow is empty")
        AssertEqual(tab.btnMoveFlowDown:IsEnabled(), false, "Down disabled when flow is empty")

        SCENE_MANAGER:Hide("worldMap")
    end)
end
