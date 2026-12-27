-- ============================================================================
-- RPQuest Test Suite: Issue #508 - Flow-Driven Map Resolution (ADR-0026)
-- ============================================================================
return function(T)
    local RunTest = T.RunTest
    local AssertEqual = T.AssertEqual
    local AssertTrue = T.AssertTrue
    local mockState = T.mockState
    local mockPinManager = T.mockPinManager

    local function CountPins(pinTypeId)
        local count = 0
        for _, pin in ipairs(mockPinManager._createdPins) do
            if pin.pinTypeId == pinTypeId then
                count = count + 1
            end
        end
        return count
    end

    local function FindPinByTag(pinTypeId, key)
        for _, pin in ipairs(mockPinManager._createdPins) do
            if pin.pinTypeId == pinTypeId then
                return pin
            end
        end
        return nil
    end

    local function ApplyScryingMocks(snapshot)
        snapshot.zoneIdToMapId = mockState.zoneIdToMapId
        snapshot.mapIdToName = mockState.mapIdToName
        snapshot.zoneIdToName = mockState.zoneIdToName
        snapshot.mapId = mockState.mapId
        snapshot.zoneId = mockState.zoneId
        snapshot.mapName = mockState.mapName
        snapshot.mapType = mockState.mapType
        snapshot.lastPannedX = mockState.lastPannedX
        snapshot.lastPannedY = mockState.lastPannedY
        snapshot.projectedPositions = mockState.projectedPositions
        mockState.zoneIdToMapId = { [41] = 7, [103] = 198, [57] = 537, [381] = 32 }
        mockState.mapIdToName = { [7] = "Stonefalls", [198] = "Riften", [537] = "Deshaan", [32] = "Auridon" }
        mockState.zoneIdToName = { [41] = "Stonefalls Zone", [103] = "Riften Zone", [57] = "Deshaan Zone" }
        mockState.mapId = 999
        mockState.zoneId = 0
        mockState.mapName = "Other"
        mockState.mapType = MAPTYPE_ZONE
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockState.projectedPositions = nil
    end

    local function RestoreMocks(snapshot)
        mockState.zoneIdToMapId = snapshot.zoneIdToMapId
        mockState.mapIdToName = snapshot.mapIdToName
        mockState.zoneIdToName = snapshot.zoneIdToName
        mockState.mapId = snapshot.mapId
        mockState.zoneId = snapshot.zoneId
        mockState.mapName = snapshot.mapName
        mockState.mapType = snapshot.mapType
        mockState.lastPannedX = snapshot.lastPannedX
        mockState.lastPannedY = snapshot.lastPannedY
        mockState.projectedPositions = snapshot.projectedPositions
    end

    local function BuildScryingQuest()
        return {
            id = "q_508_scrying",
            schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
            role = RPQuest.Constants.QUEST_ROLE.RECEIVED,
            lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.RECEIVED,
            status = RPQuest.Constants.QUEST_STATUS.ACTIVE,
            resolution = RPQuest.Constants.QUEST_RESOLUTION.ACCEPTED,
            title = "Scrying for a Scryer",
            description = "Track the trail across three zones.",
            mapId = 7,
            zoneId = 41,
            mapName = "Stonefalls",
            showDiscoveryAreas = false,
            showSearchAreas = false,
            showLocationAreas = false,
            discoveries = {
                {
                    zoneId = 41, worldX = 1000, worldY = 0, worldZ = 2000,
                    mapId = 7, x = 0.21, y = 0.31, radius = 800,
                    message = "Observe the crow", discovered = false,
                },
            },
            dialogues = {
                {
                    npcName = "Riften Contact", zoneId = 103,
                    clue = "Ask about the scrying bowl", response = "Go to Deshaan.",
                    executed = false,
                },
            },
            targets = {
                {
                    name = "Deshaan Cultist", currentCount = 0, requiredCount = 1,
                    mapId = 537, mapZoneId = 57, mapName = "Deshaan",
                    areaCenterX = 0.44, areaCenterY = 0.55, areaRadius = 0.08,
                },
            },
            flow = {
                { kind = "discovery", index = 1 },
                { kind = "dialogue", index = 1 },
                { kind = "target", index = 1 },
            },
        }
    end

    RunTest("Issue #508: player mode resolves first pending step across Stonefalls -> Riften -> Deshaan with anti-spoiler", function()
        local repo = RPQuest.QuestRepository
        local snapshot = {}
        ApplyScryingMocks(snapshot)
        repo:Initialize({})
        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil
        SCENE_MANAGER:Hide("worldMap")
        mockPinManager._createdPins = {}

        local quest = BuildScryingQuest()

        -- 1. First pending step is hidden discovery in Stonefalls (mapId=7)
        local mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, { mode = "player" })
        AssertEqual(mapId, 7, "Player resolver picks first pending step mapId 7")
        AssertEqual(panX, nil, "Hidden discovery omits pan X")
        AssertEqual(panY, nil, "Hidden discovery omits pan Y")
        AssertEqual(resolution.kind, "discovery", "Resolution kind is discovery")
        AssertEqual(resolution.hiddenDiscovery, true, "Resolution flags hidden discovery")

        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        local ok1 = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "player" })
        AssertEqual(ok1, true, "ShowQuestOnMap succeeds for pending hidden discovery")
        AssertEqual(mockState.mapId, 7, "Hidden discovery opens Stonefalls mapId 7")
        AssertEqual(mockState.lastPannedX, nil, "Hidden discovery does not pan to exact x")
        AssertEqual(mockState.lastPannedY, nil, "Hidden discovery does not pan to exact y")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "Hidden discovery creates no target ping")
        AssertTrue(mockState.mapId ~= 537, "Future Deshaan map is never opened while discovery is pending")

        -- 2. Discovery completed -> legacy dialogue with only zoneId=103 resolves to Riften mapId=198
        quest.discoveries[1].discovered = true
        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, { mode = "player" })
        AssertEqual(mapId, 198, "Legacy dialogue resolves mapId through GetMapIdByZoneId(103)")
        AssertEqual(resolution.kind, "dialogue", "Second pending step is dialogue")
        AssertEqual(resolution.mapName, "Riften", "Resolution mapName resolves via GetMapNameById")
        AssertEqual(panX, nil, "Legacy dialogue without coords has no pan X")
        AssertEqual(panY, nil, "Legacy dialogue without coords has no pan Y")

        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        local ok2 = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "player" })
        AssertEqual(ok2, true, "ShowQuestOnMap succeeds for pending dialogue")
        AssertEqual(mockState.mapId, 198, "Dialogue step opens Riften mapId 198")
        AssertEqual(mockState.lastPannedX, nil, "Dialogue without coords does not pan")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "Dialogue step creates no target ping")
        AssertTrue(mockState.mapId ~= 537, "Future Deshaan map is never opened while dialogue is pending")

        -- 3. Dialogue executed -> pending target in Deshaan mapId=537 with pan, no target ping in player mode
        quest.dialogues[1].executed = true
        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, { mode = "player" })
        AssertEqual(mapId, 537, "Pending target resolves Deshaan mapId 537")
        AssertEqual(resolution.kind, "target", "Third pending step is target")
        AssertTrue(math.abs(panX - 0.44) < 0.0001, "Target resolution provides areaCenterX")
        AssertTrue(math.abs(panY - 0.55) < 0.0001, "Target resolution provides areaCenterY")

        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        local ok3 = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "player" })
        AssertEqual(ok3, true, "ShowQuestOnMap succeeds for pending target")
        AssertEqual(mockState.mapId, 537, "Target step opens Deshaan mapId 537")
        AssertTrue(math.abs(mockState.lastPannedX - 0.44) < 0.0001, "Target step pans to areaCenterX")
        AssertTrue(math.abs(mockState.lastPannedY - 0.55) < 0.0001, "Target step pans to areaCenterY")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "Player auto-resolution does not create target ping")

        -- 4. All steps completed -> clean fallback to first flow step with location (mapId=7)
        quest.targets[1].currentCount = 1
        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, { mode = "player" })
        AssertEqual(mapId, 7, "Completed flow falls back to first step with location mapId 7")
        AssertEqual(resolution.kind, "discovery", "Fallback step is first flow discovery")
        AssertEqual(panX, nil, "Fallback hidden discovery still does not pan")

        -- 5. Visible discovery (showDiscoveryAreas=true) pans to x,y without ping; editor mode also pans
        quest.discoveries[1].discovered = false
        quest.dialogues[1].executed = false
        quest.targets[1].currentCount = 0
        quest.showDiscoveryAreas = true
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        local okVisible = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "player" })
        AssertEqual(okVisible, true, "ShowQuestOnMap succeeds for visible discovery")
        AssertEqual(mockState.mapId, 7, "Visible discovery opens Stonefalls mapId 7")
        AssertTrue(math.abs(mockState.lastPannedX - 0.21) < 0.0001, "Visible discovery pans to x")
        AssertTrue(math.abs(mockState.lastPannedY - 0.31) < 0.0001, "Visible discovery pans to y")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "Visible discovery creates no target ping")

        quest.showDiscoveryAreas = false
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        local okEditor = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "editor", flowIndex = 1 })
        AssertEqual(okEditor, true, "Editor mode ShowQuestOnMap succeeds for hidden discovery step")
        AssertEqual(mockState.mapId, 7, "Editor hidden discovery opens mapId 7")
        AssertTrue(math.abs(mockState.lastPannedX - 0.21) < 0.0001, "Editor hidden discovery pans to x")
        AssertTrue(math.abs(mockState.lastPannedY - 0.31) < 0.0001, "Editor hidden discovery pans to y")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "Discovery step creates no target ping")

        SCENE_MANAGER:Hide("worldMap")
        RestoreMocks(snapshot)
        repo:Initialize({})
    end)

    RunTest("Issue #508: QuestDraftStore reorder/add/remove/save keeps derived map metadata with legacy zone fallback", function()
        local repo = RPQuest.QuestRepository
        local snapshot = {}
        ApplyScryingMocks(snapshot)
        repo:Initialize({})

        -- 1. Legacy dialogue with only zoneId resolves mapId/mapName via Esoui map APIs
        repo:ResetDraft()
        repo:AddDraftDialogue("Riften NPC", 103, "Resp", "Clue")
        local draft = repo:GetDraft()
        AssertEqual(#draft.flow, 1, "Legacy dialogue appended to flow")
        AssertEqual(draft.mapId, 198, "Derived mapId resolves from zoneId 103")
        AssertEqual(draft.zoneId, 103, "Derived zoneId stays 103")
        AssertEqual(draft.mapName, "Riften", "Derived mapName resolves via GetMapNameById")

        -- GetZoneNameById fallback when map name lookup misses
        mockState.mapIdToName[198] = nil
        repo:ResetDraft()
        repo:AddDraftDialogue("Riften NPC", 103, "Resp", "Clue")
        draft = repo:GetDraft()
        AssertEqual(draft.mapId, 198, "Derived mapId still resolves when mapName lookup misses")
        AssertEqual(draft.mapName, "Riften Zone", "Derived mapName falls back to GetZoneNameById")
        mockState.mapIdToName[198] = "Riften"

        -- 2. Reordering steps across maps updates derived root metadata immediately
        repo:ResetDraft()
        repo:AddDraftDialogue("Riften NPC", 103, "Resp", "Clue")
        repo:AddDraftDiscoveryPoint({
            zoneId = 41, worldX = 1000, worldY = 0, worldZ = 2000,
            mapId = 7, mapName = "Stonefalls", x = 0.2, y = 0.2, radius = 800, message = "First step",
        })
        repo:SetDraftCapturedTarget({
            targetName = "Deshaan Boss", mapId = 537, zoneId = 57, mapName = "Deshaan",
            targetX = 0.6, targetY = 0.7,
        })
        draft = repo:GetDraft()
        AssertEqual(#draft.flow, 3, "Three heterogeneous flow steps added")
        AssertEqual(draft.mapId, 198, "Root mapId follows first flow step (legacy dialogue Riften)")
        AssertEqual(draft.zoneId, 103, "Root zoneId follows first flow step")
        AssertEqual(draft.mapName, "Riften", "Root mapName follows first flow step")

        repo:MoveDraftFlowStep(2, -1)
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "discovery", "Discovery moved to flow position 1")
        AssertEqual(draft.mapId, 7, "Root mapId updates immediately after reorder to Stonefalls")
        AssertEqual(draft.zoneId, 41, "Root zoneId updates immediately after reorder")
        AssertEqual(draft.mapName, "Stonefalls", "Root mapName updates immediately after reorder")

        repo:MoveDraftFlowStep(1, 1)
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "dialogue", "Legacy dialogue moved back to flow position 1")
        AssertEqual(draft.mapId, 198, "Root mapId returns to Riften")
        AssertEqual(draft.zoneId, 103, "Root zoneId returns to 103")
        AssertEqual(draft.mapName, "Riften", "Root mapName returns to Riften")

        repo:MoveDraftFlowStep(3, -2)
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "target", "Target moved from last to first")
        AssertEqual(draft.mapId, 537, "Root mapId updates to Deshaan after reorder")
        AssertEqual(draft.zoneId, 57, "Root zoneId updates to 57 after reorder")
        AssertEqual(draft.mapName, "Deshaan", "Root mapName updates to Deshaan after reorder")

        repo:MoveDraftFlowStep(2, -1)
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "discovery", "Discovery moved to front across maps")
        AssertEqual(draft.mapId, 7, "Root mapId is Stonefalls after moving discovery front")
        AssertEqual(draft.mapName, "Stonefalls", "Root mapName is Stonefalls after moving discovery front")

        -- 3. Removing first step updates root metadata immediately
        repo:RemoveDraftDiscoveryPoint(1)
        draft = repo:GetDraft()
        AssertEqual(#draft.flow, 2, "Flow pruned after removal")
        AssertEqual(draft.flow[1].kind, "target", "Target becomes first in flow")
        AssertEqual(draft.mapId, 537, "Root mapId updates to Deshaan after removal")
        AssertEqual(draft.zoneId, 57, "Root zoneId updates to 57 after removal")
        AssertEqual(draft.mapName, "Deshaan", "Root mapName updates to Deshaan after removal")

        -- Re-add discovery and move to front, then save
        repo:AddDraftDiscoveryPoint({
            zoneId = 41, worldX = 1000, worldY = 0, worldZ = 2000,
            mapId = 7, mapName = "Stonefalls", x = 0.2, y = 0.2, radius = 800, message = "First step",
        })
        repo:MoveDraftFlowStep(3, -2)
        draft = repo:GetDraft()
        AssertEqual(draft.flow[1].kind, "discovery", "Re-added discovery moved to front")
        AssertEqual(draft.mapId, 7, "Root mapId restores to Stonefalls")
        AssertEqual(draft.mapName, "Stonefalls", "Root mapName restores to Stonefalls")

        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil
        SCENE_MANAGER:Hide("worldMap")
        mockPinManager._createdPins = {}
        mockState.mapId = 999
        AssertEqual(RPQuest.WorldMapArea:ShowQuestOnMap(draft, { mode = "editor", flowIndex = 2 }), true, "Editor [M] succeeds for reordered draft flow step 2")
        AssertEqual(mockState.mapId, 198, "Editor [M] flowIndex=2 opens legacy dialogue Riften mapId 198")
        mockState.mapId = 999
        AssertEqual(RPQuest.WorldMapArea:ShowQuestOnMap(draft, { mode = "editor", targetIndex = 1 }), true, "Editor [M] succeeds for reordered draft selected targetIndex")
        AssertEqual(mockState.mapId, 537, "Editor [M] targetIndex=1 opens Deshaan target mapId 537")
        mockState.mapId = 999
        AssertEqual(RPQuest.WorldMapArea:ShowQuestOnMap(draft, { mode = "editor" }), true, "Editor [M] succeeds for draft default step 1")
        AssertEqual(mockState.mapId, 7, "Editor [M] default opens first located flow step Stonefalls mapId 7")
        SCENE_MANAGER:Hide("worldMap")

        local saved = repo:SaveDraft("Scrying for a Scryer", "Multi-map quest")
        AssertTrue(saved ~= nil, "SaveDraft succeeds for reordered multi-map draft")
        AssertEqual(saved.mapId, 7, "Saved root mapId is derived Stonefalls")
        AssertEqual(saved.zoneId, 41, "Saved root zoneId is derived 41")
        AssertEqual(saved.mapName, "Stonefalls", "Saved root mapName is derived Stonefalls")
        AssertEqual(saved.flow[1].kind, "discovery", "Saved flow preserves reordered first step")
        AssertEqual(saved.flow[2].kind, "dialogue", "Saved flow preserves second step")
        AssertEqual(saved.flow[3].kind, "target", "Saved flow preserves third step")

        -- 4. Target-only legacy mapZoneId fallback resolves via GetMapIdByZoneId on add
        repo:ResetDraft()
        repo:SetDraftCapturedTarget({
            targetName = "Zone Only Target", mapId = nil, zoneId = 41, mapName = nil,
            targetX = 0.5, targetY = 0.5,
        })
        draft = repo:GetDraft()
        AssertEqual(draft.targets[1].mapId, nil, "Target without mapId keeps nil mapId")
        AssertEqual(draft.targets[1].mapZoneId, 41, "Target keeps mapZoneId 41")
        AssertEqual(draft.mapId, 7, "Draft root mapId resolves via GetMapIdByZoneId for target mapZoneId")
        AssertEqual(draft.mapName, "Stonefalls", "Draft root mapName resolves via GetMapNameById")

        -- 5. ESO grammatical suffixes from map/zone names are stripped via zo_strformat
        local origZoStrformat = _G.zo_strformat
        _G.zo_strformat = function(fmt, ...)
            local raw = select(1, ...)
            if fmt == "<<C:1>>" and raw == "Riften^N" then
                return "Riften"
            end
            return origZoStrformat(fmt, ...)
        end
        mockState.mapIdToName[198] = "Riften^N"
        repo:ResetDraft()
        repo:AddDraftDialogue("Grammar NPC", 103, "Resp", "Clue")
        draft = repo:GetDraft()
        AssertEqual(draft.mapName, "Riften", "Draft root mapName strips ESO grammatical suffix")
        local suffixMapId, _, _, suffixResolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(draft, { mode = "editor", flowIndex = 1 })
        AssertEqual(suffixMapId, 198, "Flow resolution still resolves mapId 198 with suffix in map name")
        AssertEqual(suffixResolution.mapName, "Riften", "Flow resolution mapName strips ESO grammatical suffix")
        _G.zo_strformat = origZoStrformat
        mockState.mapIdToName[198] = "Riften"

        RestoreMocks(snapshot)
        repo:Initialize({})
    end)

    RunTest("Issue #508: ResolveQuestMapTarget editor selection by flowIndex/targetIndex with fallback to first located step", function()
        local repo = RPQuest.QuestRepository
        local snapshot = {}
        ApplyScryingMocks(snapshot)
        repo:Initialize({})
        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil
        SCENE_MANAGER:Hide("worldMap")
        mockPinManager._createdPins = {}

        local quest = BuildScryingQuest()
        table.insert(quest.targets, { name = "Target Without Location", currentCount = 0, requiredCount = 1 })
        table.insert(quest.flow, { kind = "target", index = 2 })

        -- 1. Explicit flowIndex selects that flow step
        local mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, { mode = "editor", flowIndex = 2 })
        AssertEqual(mapId, 198, "Editor flowIndex=2 selects legacy dialogue mapId 198")
        AssertEqual(resolution.kind, "dialogue", "Editor flowIndex=2 resolution kind dialogue")
        AssertEqual(resolution.index, 1, "Editor flowIndex=2 references dialogue index 1")

        -- 2. FlowIndex takes priority over targetIndex
        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, {
            mode = "editor", flowIndex = 2, targetIndex = 1,
        })
        AssertEqual(mapId, 198, "flowIndex takes priority over targetIndex in editor mode")
        AssertEqual(resolution.kind, "dialogue", "Priority resolution is dialogue")

        -- 3. Selected target step resolves with pan + ping eligibility
        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, {
            mode = "editor", flowIndex = 3,
        })
        AssertEqual(mapId, 537, "Editor flowIndex=3 selects Deshaan target mapId 537")
        AssertEqual(resolution.kind, "target", "Editor flowIndex=3 resolution kind target")
        AssertEqual(resolution.allowPing, true, "Selected target step allows ping in editor mode")
        AssertTrue(math.abs(panX - 0.44) < 0.0001, "Editor selected target has panX")
        AssertTrue(math.abs(panY - 0.55) < 0.0001, "Editor selected target has panY")

        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, {
            mode = "editor", targetIndex = 1,
        })
        AssertEqual(mapId, 537, "Retrocompatible targetIndex=1 selects target mapId 537")
        AssertEqual(resolution.selected, true, "targetIndex selection is flagged selected")

        -- 4. Selected step without location falls back to first flow step with location
        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, {
            mode = "editor", flowIndex = 4,
        })
        AssertEqual(mapId, 7, "Flow step without location falls back to first located step mapId 7")
        AssertEqual(resolution.kind, "discovery", "Fallback resolution is first flow discovery")
        AssertEqual(resolution.selected, false, "Fallback resolution is not selected")

        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, {
            mode = "editor", flowIndex = 4, targetIndex = 1,
        })
        AssertEqual(mapId, 7, "flowIndex lacking location falls back to first located step instead of targetIndex")
        AssertEqual(resolution.kind, "discovery", "Fallback ignores targetIndex when flowIndex was supplied")

        -- 5. No selection falls back to first flow step with location
        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, { mode = "editor" })
        AssertEqual(mapId, 7, "Editor mode without selection opens first located step")
        AssertEqual(resolution.kind, "discovery", "Editor default resolution is discovery")
        mapId = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, { mode = "editor", flowIndex = 99 })
        AssertEqual(mapId, 7, "Invalid flowIndex falls back to first located step")

        -- 6. ShowQuestOnMap editor selected target pings, selected dialogue clears ping and skips pan
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        local okTarget = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "editor", flowIndex = 3 })
        AssertEqual(okTarget, true, "Editor ShowQuestOnMap succeeds for selected target")
        AssertEqual(mockState.mapId, 537, "Editor selected target opens Deshaan mapId 537")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 1, "Editor selected target creates 1 target ping")

        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        local okDialogue = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "editor", flowIndex = 2 })
        AssertEqual(okDialogue, true, "Editor ShowQuestOnMap succeeds for selected dialogue")
        AssertEqual(mockState.mapId, 198, "Editor selected dialogue opens Riften mapId 198")
        AssertEqual(mockState.lastPannedX, nil, "Editor selected dialogue without coords skips pan")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "Editor selected dialogue creates no target ping")

        -- 7. HasMapLocation mirrors resolver options
        AssertEqual(RPQuest.WorldMapArea:HasMapLocation(quest, { mode = "editor" }), true, "HasMapLocation true for editor located quest")
        AssertEqual(RPQuest.WorldMapArea:HasMapLocation({ targets = {}, discoveries = {}, dialogues = {}, flow = {} }, { mode = "player" }), false, "HasMapLocation false for empty quest")

        SCENE_MANAGER:Hide("worldMap")
        RestoreMocks(snapshot)
        repo:Initialize({})
    end)

    RunTest("Issue #508: multi-map pins render only on their own map without cross-map normalized circles", function()
        local repo = RPQuest.QuestRepository
        local snapshot = {}
        ApplyScryingMocks(snapshot)
        mockState.projectedPositions = {
            [7] = { x = 0.15, y = 0.25 },
            [537] = { x = 0.65, y = 0.75 },
        }
        local quest = {
            id = "q_508_pins",
            schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
            role = RPQuest.Constants.QUEST_ROLE.RECEIVED,
            lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.RECEIVED,
            status = RPQuest.Constants.QUEST_STATUS.ACTIVE,
            resolution = RPQuest.Constants.QUEST_RESOLUTION.ACCEPTED,
            title = "Multi Map Pins",
            mapId = 7,
            zoneId = 41,
            mapName = "Stonefalls",
            areaCenterX = 0.1,
            areaCenterY = 0.1,
            areaRadius = 0.05,
            targets = {
                {
                    name = "Stonefalls Boss", currentCount = 0, requiredCount = 1,
                    mapId = 7, mapZoneId = 41, mapName = "Stonefalls",
                    areaCenterX = 0.15, areaCenterY = 0.25, areaRadius = 0.05,
                    worldX = 1000, worldY = 0, worldZ = 2000, zoneId = 41, radius = 800,
                },
                {
                    name = "Deshaan Boss", currentCount = 0, requiredCount = 1,
                    mapId = 537, mapZoneId = 57, mapName = "Deshaan",
                    areaCenterX = 0.65, areaCenterY = 0.75, areaRadius = 0.05,
                    worldX = 5000, worldY = 0, worldZ = 6000, zoneId = 57, radius = 800,
                },
            },
            discoveries = {
                {
                    zoneId = 41, mapId = 7, worldX = 1000, worldY = 0, worldZ = 2000,
                    x = 0.2, y = 0.2, radius = 800, message = "Stonefalls spot", discovered = false,
                },
                {
                    zoneId = 57, mapId = 537, worldX = 5000, worldY = 0, worldZ = 6000,
                    x = 0.7, y = 0.7, radius = 800, message = "Deshaan spot", discovered = false,
                },
            },
            dialogues = {},
            flow = {
                { kind = "target", index = 1 },
                { kind = "target", index = 2 },
                { kind = "discovery", index = 1 },
                { kind = "discovery", index = 2 },
            },
        }
        repo:Initialize({
            nextId = 2,
            activeQuestId = quest.id,
            quests = { quest },
            settings = {
                showSearchAreas = true,
                showLocationAreas = true,
                showDiscoveryAreas = true,
            },
        })
        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil

        local searchType = RPQuest.WorldMapArea.pinTypeId
        local locationType = RPQuest.WorldMapArea.locationPinTypeId
        local discoveryType = RPQuest.WorldMapArea.discoveryPinTypeId

        -- 1. On Deshaan (mapId=537) only Deshaan target/discovery pins render
        mockState.mapId = 537
        mockPinManager._createdPins = {}
        RPQuest.WorldMapArea:RefreshPins()
        AssertEqual(CountPins(searchType), 1, "Deshaan map renders 1 search pin")
        local deshaanSearch = FindPinByTag(searchType, "search")
        AssertEqual(deshaanSearch.pinTag.targetIndex, 2, "Deshaan search pin belongs to target 2")
        AssertTrue(math.abs(deshaanSearch.x - 0.65) < 0.0001, "Deshaan search pin uses Deshaan normalized X")
        AssertEqual(CountPins(locationType), 1, "Deshaan map renders 1 location pin")
        local deshaanLoc = FindPinByTag(locationType, "location")
        AssertEqual(deshaanLoc.pinTag.targetIndex, 2, "Deshaan location pin belongs to target 2")
        AssertEqual(CountPins(discoveryType), 1, "Deshaan map renders 1 discovery pin")
        local deshaanDisc = FindPinByTag(discoveryType, "discovery")
        AssertEqual(deshaanDisc.pinTag.discoveryIndex, 2, "Deshaan discovery pin belongs to discovery 2")

        -- 2. On Stonefalls (mapId=7) only Stonefalls target/discovery pins render
        mockState.mapId = 7
        mockPinManager._createdPins = {}
        RPQuest.WorldMapArea:RefreshPins()
        AssertEqual(CountPins(searchType), 1, "Stonefalls map renders 1 search pin")
        local stoneSearch = FindPinByTag(searchType, "search")
        AssertEqual(stoneSearch.pinTag.targetIndex, 1, "Stonefalls search pin belongs to target 1")
        AssertTrue(math.abs(stoneSearch.x - 0.15) < 0.0001, "Stonefalls search pin uses Stonefalls normalized X")
        AssertEqual(CountPins(locationType), 1, "Stonefalls map renders 1 location pin")
        local stoneLoc = FindPinByTag(locationType, "location")
        AssertEqual(stoneLoc.pinTag.targetIndex, 1, "Stonefalls location pin belongs to target 1")
        AssertEqual(CountPins(discoveryType), 1, "Stonefalls map renders 1 discovery pin")
        local stoneDisc = FindPinByTag(discoveryType, "discovery")
        AssertEqual(stoneDisc.pinTag.discoveryIndex, 1, "Stonefalls discovery pin belongs to discovery 1")

        -- 3. Unrelated map renders nothing (root mapId no longer blocks, map filter excludes)
        mockState.mapId = 999
        mockPinManager._createdPins = {}
        RPQuest.WorldMapArea:RefreshPins()
        AssertEqual(CountPins(searchType), 0, "Unrelated map renders no search pins")
        AssertEqual(CountPins(locationType), 0, "Unrelated map renders no location pins")
        AssertEqual(CountPins(discoveryType), 0, "Unrelated map renders no discovery pins")

        mockState.mapId = 45
        mockPinManager._createdPins = {}
        RestoreMocks(snapshot)
        repo:Initialize({})
    end)

    RunTest("Issue #508: JournalDetailPane passes explicit player/editor context and detailLocation follows pending step", function()
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        local snapshot = {}
        ApplyScryingMocks(snapshot)
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local quest = BuildScryingQuest()
        repo:Initialize({
            nextId = 2,
            activeQuestId = quest.id,
            quests = { quest },
            settings = {
                showSearchAreas = false,
                showLocationAreas = false,
                showDiscoveryAreas = false,
            },
        })
        tab:Initialize()
        tab.panel:SetHidden(false)
        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil
        SCENE_MANAGER:Hide("worldMap")
        mockPinManager._createdPins = {}

        -- 1. DETAIL mode: ignores stale editor selection, resolves first pending step, detailLocation follows it
        tab:SelectQuest(quest.id)
        tab.selectedTargetIndex = 1
        AssertEqual(tab.viewMode, tab.VIEW_MODE.DETAIL, "Tab is in DETAIL mode")
        AssertEqual(tab.showOnMapDescriptor.visible(), true, "Show on Map visible in DETAIL mode")
        AssertTrue((tab.detailLocation:GetText() or ""):find("Stonefalls", 1, true) ~= nil, "detailLocation shows first pending step mapName")

        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 7, "DETAIL mode [M] opens first pending step Stonefalls mapId 7 despite selectedTargetIndex")
        AssertEqual(mockState.lastPannedX, nil, "DETAIL mode hidden discovery skips pan")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "DETAIL mode hidden discovery skips target ping")

        quest.discoveries[1].discovered = true
        tab:Refresh()
        AssertTrue((tab.detailLocation:GetText() or ""):find("Riften", 1, true) ~= nil, "detailLocation follows pending legacy dialogue mapName Riften")
        mockState.mapId = 999
        mockState.lastPannedX = nil
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 198, "DETAIL mode [M] opens pending dialogue Riften mapId 198 via zoneId")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "DETAIL mode dialogue creates no target ping")

        quest.dialogues[1].executed = true
        tab:Refresh()
        AssertTrue((tab.detailLocation:GetText() or ""):find("Deshaan", 1, true) ~= nil, "detailLocation follows pending target mapName Deshaan")
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 537, "DETAIL mode [M] opens pending target Deshaan mapId 537")
        AssertTrue(math.abs(mockState.lastPannedX - 0.44) < 0.0001, "DETAIL mode pans to target areaCenterX")

        -- 2. EDITOR mode: explicit options select flowIndex or targetIndex; fallback opens first located flow step
        tab:OpenCreateEditor()
        repo:AddDraftDiscoveryPoint({
            zoneId = 41, worldX = 1000, worldY = 0, worldZ = 2000,
            mapId = 7, mapName = "Stonefalls", x = 0.2, y = 0.2, radius = 800, message = "Draft discovery",
        })
        repo:SetDraftCapturedTarget({
            targetName = "Draft Boss", mapId = 537, zoneId = 57, mapName = "Deshaan",
            targetX = 0.6, targetY = 0.7,
        })
        tab.selectedFlowIndex = nil
        tab:Refresh()
        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "Tab is in EDITOR mode")
        AssertEqual(tab.showOnMapDescriptor.visible(), true, "Show on Map visible in EDITOR mode with draft steps")

        -- General tab opens flow step #1 (discovery) even though selectedTargetIndex was auto-populated
        AssertEqual(tab.activeEditorTab, "general", "Editor starts on general tab")
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 7, "EDITOR general tab opens flow step #1 discovery mapId 7")
        AssertTrue(math.abs(mockState.lastPannedX - 0.2) < 0.0001, "EDITOR general tab pans to flow step #1 discovery X")
        AssertTrue(math.abs(mockState.lastPannedY - 0.2) < 0.0001, "EDITOR general tab pans to flow step #1 discovery Y")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "EDITOR general tab discovery creates no target ping")

        -- Targets tab opens selectedTargetIndex target
        tab:SelectEditorTab("target")
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 537, "EDITOR targets tab opens selectedTargetIndex target mapId 537")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 1, "EDITOR selected target creates target ping")

        -- Discoveries tab opens selectedDiscoveryIndex discovery
        tab:SelectEditorTab("discovery")
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 7, "EDITOR discoveries tab opens selectedDiscoveryIndex discovery mapId 7")
        AssertTrue(math.abs(mockState.lastPannedX - 0.2) < 0.0001, "EDITOR discovery tab pans to discovery X even when areas hidden")
        AssertTrue(math.abs(mockState.lastPannedY - 0.2) < 0.0001, "EDITOR discovery tab pans to discovery Y even when areas hidden")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "EDITOR discovery tab creates no target ping")

        -- Flow tab opens selectedFlowIndex (target at flow position 2)
        tab.activeEditorTab = "flow"
        tab.selectedFlowIndex = 2
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 537, "EDITOR flow tab opens selectedFlowIndex target mapId 537")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 1, "EDITOR flow tab selected target creates target ping")

        -- Flow tab without selection falls back to first located flow step
        tab.selectedFlowIndex = nil
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 7, "EDITOR flow tab without selection falls back to first located flow step mapId 7")
        AssertTrue(math.abs(mockState.lastPannedX - 0.2) < 0.0001, "EDITOR flow fallback pans to first located discovery X")

        tab.activeEditorTab = "general"
        SCENE_MANAGER:Hide("worldMap")
        RestoreMocks(snapshot)
        repo:Initialize({})
    end)

    RunTest("Issue #508 round 1: cross-map world projection waits for target map activation", function()
        local repo = RPQuest.QuestRepository
        local snapshot = {}
        ApplyScryingMocks(snapshot)
        local origGetNormWorld = _G.GetNormalizedWorldPosition
        _G.GetNormalizedWorldPosition = function(zoneId, worldX, worldY, worldZ)
            if worldX == 5000 and worldZ == 6000 then
                if mockState.mapId == 999 then
                    return 0.91, 0.92
                end
                if mockState.mapId == 537 then
                    return 0.33, 0.44
                end
            end
            return origGetNormWorld(zoneId, worldX, worldY, worldZ)
        end
        repo:Initialize({})
        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil
        SCENE_MANAGER:Hide("worldMap")
        mockPinManager._createdPins = {}

        local quest = {
            id = "q_508_cross_map_projection",
            schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
            role = RPQuest.Constants.QUEST_ROLE.RECEIVED,
            lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.RECEIVED,
            status = RPQuest.Constants.QUEST_STATUS.ACTIVE,
            resolution = RPQuest.Constants.QUEST_RESOLUTION.ACCEPTED,
            title = "Cross Map Projection",
            mapId = 537,
            zoneId = 57,
            mapName = "Deshaan",
            showSearchAreas = false,
            showLocationAreas = false,
            showDiscoveryAreas = false,
            targets = {
                {
                    name = "World Only Target", currentCount = 0, requiredCount = 1,
                    mapId = 537, mapZoneId = 57, mapName = "Deshaan",
                    zoneId = 57, worldX = 5000, worldY = 0, worldZ = 6000, radius = 800,
                },
            },
            discoveries = {},
            dialogues = {},
            flow = {
                { kind = "target", index = 1 },
            },
        }

        -- 1. Player resolution must not contaminate pan with coordinates from Tamriel (mapId 999)
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        local mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, { mode = "player" })
        AssertEqual(mapId, 537, "Player resolution maps to Deshaan mapId 537")
        AssertEqual(panX, nil, "Player resolution skips contaminated pan X while on map 999")
        AssertEqual(panY, nil, "Player resolution skips contaminated pan Y while on map 999")
        AssertEqual(resolution.needsWorldProjection, true, "Player resolution flags deferred world projection")

        local okPlayer = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "player" })
        AssertEqual(okPlayer, true, "Player ShowQuestOnMap succeeds for world-only target")
        AssertEqual(mockState.mapId, 537, "Player ShowQuestOnMap switches to Deshaan before projecting")
        AssertTrue(math.abs(mockState.lastPannedX - 0.33) < 0.0001, "Player pan X uses Deshaan projection 0.33")
        AssertTrue(math.abs(mockState.lastPannedY - 0.44) < 0.0001, "Player pan Y uses Deshaan projection 0.44")
        AssertTrue(mockState.lastPannedX ~= 0.91 and mockState.lastPannedY ~= 0.92, "Player pan ignores Tamriel projection (0.91, 0.92)")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "Player world-only target creates no target ping")

        -- 2. Editor selected target also defers projection until after switching to Deshaan
        SCENE_MANAGER:Hide("worldMap")
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        local editorMapId, editorPanX, editorPanY, editorResolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, {
            mode = "editor", flowIndex = 1,
        })
        AssertEqual(editorMapId, 537, "Editor selected target resolves Deshaan mapId 537")
        AssertEqual(editorPanX, nil, "Editor resolution skips contaminated pan X while on map 999")
        AssertEqual(editorPanY, nil, "Editor resolution skips contaminated pan Y while on map 999")
        AssertEqual(editorResolution.needsWorldProjection, true, "Editor resolution flags deferred world projection")

        local okEditor = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "editor", flowIndex = 1 })
        AssertEqual(okEditor, true, "Editor ShowQuestOnMap succeeds for world-only selected target")
        AssertEqual(mockState.mapId, 537, "Editor ShowQuestOnMap switches to Deshaan before projecting")
        AssertTrue(math.abs(mockState.lastPannedX - 0.33) < 0.0001, "Editor pan X uses Deshaan projection 0.33")
        AssertTrue(math.abs(mockState.lastPannedY - 0.44) < 0.0001, "Editor pan Y uses Deshaan projection 0.44")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 1, "Editor selected world-only target creates target ping")
        local pingPin = nil
        for _, pin in ipairs(mockPinManager._createdPins) do
            if pin.pinTypeId == RPQuest.WorldMapArea.targetPingPinTypeId then
                pingPin = pin
            end
        end
        AssertTrue(pingPin ~= nil, "Editor target ping pin exists")
        AssertTrue(math.abs(pingPin.x - 0.33) < 0.0001, "Editor target ping uses projected X 0.33")
        AssertTrue(math.abs(pingPin.y - 0.44) < 0.0001, "Editor target ping uses projected Y 0.44")

        _G.GetNormalizedWorldPosition = origGetNormWorld
        SCENE_MANAGER:Hide("worldMap")
        RestoreMocks(snapshot)
        repo:Initialize({})
    end)

    RunTest("Issue #508 round 1: raw single-map record resolves quest.mapId fallback in editor mode", function()
        local repo = RPQuest.QuestRepository
        local snapshot = {}
        ApplyScryingMocks(snapshot)
        repo:Initialize({})
        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil
        SCENE_MANAGER:Hide("worldMap")
        mockPinManager._createdPins = {}

        local quest = {
            id = "q_508_raw_single_map",
            schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
            role = RPQuest.Constants.QUEST_ROLE.RECEIVED,
            lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.RECEIVED,
            status = RPQuest.Constants.QUEST_STATUS.ACTIVE,
            resolution = RPQuest.Constants.QUEST_RESOLUTION.ACCEPTED,
            title = "Raw Single Map",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            showSearchAreas = false,
            showLocationAreas = false,
            showDiscoveryAreas = false,
            targets = {
                {
                    name = "Raw Target", currentCount = 0, requiredCount = 1,
                    areaCenterX = 0.41, areaCenterY = 0.52, areaRadius = 0.06,
                },
            },
            discoveries = {},
            dialogues = {},
            flow = {
                { kind = "target", index = 1 },
            },
        }

        -- 1. Explicit editor targetIndex selection resolves root quest.mapId with pan and ping
        local mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, {
            mode = "editor", targetIndex = 1,
        })
        AssertEqual(mapId, 32, "Editor targetIndex resolves raw single-map quest.mapId 32")
        AssertTrue(math.abs(panX - 0.41) < 0.0001, "Editor targetIndex resolves target areaCenterX")
        AssertTrue(math.abs(panY - 0.52) < 0.0001, "Editor targetIndex resolves target areaCenterY")
        AssertEqual(resolution.selected, true, "Editor targetIndex marks target selected")

        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        local okSelected = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "editor", targetIndex = 1 })
        AssertEqual(okSelected, true, "Editor ShowQuestOnMap succeeds for raw single-map targetIndex")
        AssertEqual(mockState.mapId, 32, "Editor targetIndex opens raw single-map mapId 32")
        AssertTrue(math.abs(mockState.lastPannedX - 0.41) < 0.0001, "Editor targetIndex pans to target X")
        AssertTrue(math.abs(mockState.lastPannedY - 0.52) < 0.0001, "Editor targetIndex pans to target Y")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 1, "Editor targetIndex creates target ping")

        -- 2. Editor without selection falls back to first flow step and still resolves quest.mapId
        SCENE_MANAGER:Hide("worldMap")
        mapId, panX, panY, resolution = RPQuest.WorldMapArea:ResolveQuestMapTarget(quest, { mode = "editor" })
        AssertEqual(mapId, 32, "Editor no-selection resolves raw single-map quest.mapId 32")
        AssertTrue(math.abs(panX - 0.41) < 0.0001, "Editor no-selection resolves target areaCenterX")
        AssertTrue(math.abs(panY - 0.52) < 0.0001, "Editor no-selection resolves target areaCenterY")

        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        local okDefault = RPQuest.WorldMapArea:ShowQuestOnMap(quest, { mode = "editor" })
        AssertEqual(okDefault, true, "Editor ShowQuestOnMap succeeds without selection for raw single-map target")
        AssertEqual(mockState.mapId, 32, "Editor no-selection opens raw single-map mapId 32")
        AssertTrue(math.abs(mockState.lastPannedX - 0.41) < 0.0001, "Editor no-selection pans to target X")
        AssertTrue(math.abs(mockState.lastPannedY - 0.52) < 0.0001, "Editor no-selection pans to target Y")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 1, "Editor no-selection target fallback creates target ping")
        AssertEqual(RPQuest.WorldMapArea:HasMapLocation(quest, { mode = "editor" }), true, "HasMapLocation true for raw single-map editor fallback")

        -- 3. Genuinely location-less target still returns no map location
        local noLocationQuest = {
            id = "q_508_no_location",
            targets = {
                { name = "Target Without Location", currentCount = 0, requiredCount = 1 },
            },
            discoveries = {},
            dialogues = {},
            flow = {
                { kind = "target", index = 1 },
            },
        }
        AssertEqual(RPQuest.WorldMapArea:ResolveQuestMapTarget(noLocationQuest, { mode = "editor" }), 0, "Location-less target resolves no mapId")
        AssertEqual(RPQuest.WorldMapArea:HasMapLocation(noLocationQuest, { mode = "editor" }), false, "HasMapLocation false for location-less target")

        SCENE_MANAGER:Hide("worldMap")
        RestoreMocks(snapshot)
        repo:Initialize({})
    end)

    RunTest("Issue #508 round 2: editor [M] follows active editor tab after MoveDraftFlowStep and Refresh", function()
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        local snapshot = {}
        ApplyScryingMocks(snapshot)
        repo:Initialize({})
        tab:Initialize()
        tab.panel:SetHidden(true)
        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil
        SCENE_MANAGER:Hide("worldMap")
        mockPinManager._createdPins = {}

        tab:OpenCreateEditor()
        repo:AddDraftDiscoveryPoint({
            zoneId = 41, worldX = 1000, worldY = 0, worldZ = 2000,
            mapId = 7, mapName = "Stonefalls", x = 0.10, y = 0.11, radius = 800, message = "D1",
        })
        repo:AddDraftDiscoveryPoint({
            zoneId = 103, worldX = 2000, worldY = 0, worldZ = 3000,
            mapId = 198, mapName = "Riften", x = 0.20, y = 0.21, radius = 800, message = "D2",
        })
        repo:SetDraftCapturedTarget({
            targetName = "T1", mapId = 7, zoneId = 41, mapName = "Stonefalls",
            targetX = 0.30, targetY = 0.31,
        })
        repo:SetDraftCapturedTarget({
            targetName = "T2", mapId = 537, zoneId = 57, mapName = "Deshaan",
            targetX = 0.60, targetY = 0.61,
        })
        -- Initial flow [D1, D2, T1, T2] -> after MoveDraftFlowStep(4, -2): [D1, T2, D2, T1]
        repo:MoveDraftFlowStep(4, -2)
        tab:Refresh()

        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "Tab remains in EDITOR mode after Refresh")
        AssertEqual(tab.activeEditorTab, "general", "Editor starts on general tab")
        AssertEqual(tab.selectedTargetIndex, 2, "Refresh auto-populates selectedTargetIndex to last target without manual clearing")
        AssertEqual(tab.selectedDiscoveryIndex, 2, "Refresh auto-populates selectedDiscoveryIndex to last discovery")

        -- 1. General tab opens flow step #1 (D1 in Stonefalls mapId 7)
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 7, "General tab opens flow step #1 mapId 7")
        AssertTrue(math.abs(mockState.lastPannedX - 0.10) < 0.0001, "General tab pans to flow step #1 X")
        AssertTrue(math.abs(mockState.lastPannedY - 0.11) < 0.0001, "General tab pans to flow step #1 Y")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "General tab discovery step creates no target ping")

        -- 2. Targets tab opens selectedTargetIndex (target 2 in Deshaan mapId 537)
        tab:SelectEditorTab("target")
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(tab.selectedTargetIndex, 2, "Targets tab keeps auto-selected target 2")
        AssertEqual(mockState.mapId, 537, "Targets tab opens selectedTargetIndex target mapId 537")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 1, "Targets tab creates target ping")

        -- 3. Discoveries tab opens selectedDiscoveryIndex (discovery 2 in Riften mapId 198)
        tab:SelectEditorTab("discovery")
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(tab.selectedDiscoveryIndex, 2, "Discoveries tab keeps auto-selected discovery 2")
        AssertEqual(mockState.mapId, 198, "Discoveries tab opens selectedDiscoveryIndex discovery mapId 198")
        AssertTrue(math.abs(mockState.lastPannedX - 0.20) < 0.0001, "Discoveries tab pans to selected discovery X")
        AssertTrue(math.abs(mockState.lastPannedY - 0.21) < 0.0001, "Discoveries tab pans to selected discovery Y")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 0, "Discoveries tab creates no target ping")

        -- 4. Flow tab opens selectedFlowIndex (flow[2] = T2 target in Deshaan mapId 537)
        tab.activeEditorTab = "flow"
        tab.selectedFlowIndex = 2
        mockState.mapId = 999
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockPinManager._createdPins = {}
        tab.showOnMapDescriptor.callback()
        AssertEqual(mockState.mapId, 537, "Flow tab opens selectedFlowIndex step mapId 537")
        AssertEqual(CountPins(RPQuest.WorldMapArea.targetPingPinTypeId), 1, "Flow tab selected target creates target ping")

        tab.activeEditorTab = "general"
        tab.selectedFlowIndex = nil
        tab.selectedTargetIndex = nil
        tab.selectedDiscoveryIndex = nil
        SCENE_MANAGER:Hide("worldMap")
        RestoreMocks(snapshot)
        repo:Initialize({})
    end)

    RunTest("Issue #508 round 2: zoom-out pin hidden on step maps and never leaks future hidden steps", function()
        local repo = RPQuest.QuestRepository
        local snapshot = {}
        ApplyScryingMocks(snapshot)
        mockState.projectedPositions = {
            [7] = { x = 0.21, y = 0.31 },
            [27] = { x = 0.50, y = 0.50 },
            [537] = { x = 0.44, y = 0.55 },
        }
        local quest = BuildScryingQuest()
        quest.showSearchAreas = true
        quest.showLocationAreas = false
        quest.showDiscoveryAreas = false
        quest.targets[1].worldX = 5000
        quest.targets[1].worldY = 0
        quest.targets[1].worldZ = 6000
        quest.targets[1].zoneId = 57
        repo:Initialize({
            nextId = 2,
            activeQuestId = quest.id,
            quests = { quest },
            settings = {
                showSearchAreas = true,
                showLocationAreas = false,
                showDiscoveryAreas = false,
            },
        })
        RPQuest.WorldMapArea:Initialize()
        RPQuest.WorldMapArea.previewQuestId = nil
        local zoomTypeId = RPQuest.WorldMapArea.zoomOutPinTypeId

        -- 1. Deshaan (537) has a direct pending target pin: no zoom-out pin on the same map
        mockState.mapId = 537
        mockState.mapType = MAPTYPE_ZONE
        mockPinManager._createdPins = {}
        RPQuest.WorldMapArea:RefreshPins()
        AssertEqual(CountPins(zoomTypeId), 0, "Deshaan map renders 0 zoom-out pins")
        AssertEqual(RPQuest.WorldMapArea:ShouldRenderZoomOutOnCurrentMap(quest), false, "ShouldRenderZoomOut false on Deshaan step map")

        -- 2. Stonefalls (7) is the active pending step map (hidden discovery): no zoom-out pin
        mockState.mapId = 7
        mockState.mapType = MAPTYPE_ZONE
        mockPinManager._createdPins = {}
        RPQuest.WorldMapArea:RefreshPins()
        AssertEqual(CountPins(zoomTypeId), 0, "Stonefalls map renders 0 zoom-out pins")
        AssertEqual(RPQuest.WorldMapArea:ShouldRenderZoomOutOnCurrentMap(quest), false, "ShouldRenderZoomOut false on Stonefalls active step map")

        -- 3. Tamriel/global map must not leak the future Deshaan target through zoom-out while hidden Stonefalls discovery is pending
        mockState.mapId = 27
        mockState.mapType = MAPTYPE_WORLD
        mockPinManager._createdPins = {}
        RPQuest.WorldMapArea:RefreshPins()
        AssertEqual(CountPins(zoomTypeId), 0, "Tamriel map renders 0 zoom-out pins while first pending discovery is hidden")
        AssertEqual(#mockPinManager._createdPins, 0, "Tamriel map renders no future Deshaan pin through zoom-out")

        RestoreMocks(snapshot)
        repo:Initialize({})
    end)
end
