-- ============================================================================
-- RPQuest Test Suite: Issue #507 - v12 Unified Quest Flow & Multi-Map
-- ============================================================================
return function(T)
    local RunTest = T.RunTest
    local AssertEqual = T.AssertEqual
    local AssertTrue = T.AssertTrue
    local mockState = T.mockState

    local function AssertFlowEquals(flow, expected, label)
        AssertEqual(#flow, #expected, label .. " flow length")
        for i = 1, #expected do
            AssertEqual(flow[i].kind, expected[i].kind, label .. " flow[" .. tostring(i) .. "].kind")
            AssertEqual(flow[i].index, expected[i].index, label .. " flow[" .. tostring(i) .. "].index")
        end
    end

    local function AssertFlowConsistent(flow, discoveries, dialogues, targets, label)
        local expected = {}
        local seen = {}
        for _, entry in ipairs(flow) do
            local key = entry.kind .. ":" .. tostring(entry.index)
            AssertEqual(seen[key], nil, label .. " duplicate flow entry " .. key)
            seen[key] = true
            expected[key] = true
        end
        local collections = {
            discovery = discoveries or {},
            dialogue = dialogues or {},
            target = targets or {},
        }
        for kind, items in pairs(collections) do
            for i = 1, #items do
                local key = kind .. ":" .. tostring(i)
                AssertTrue(expected[key] == true, label .. " missing flow entry " .. key)
                expected[key] = nil
            end
        end
        for key in pairs(expected) do
            AssertTrue(false, label .. " orphan flow entry " .. tostring(key))
        end
        AssertEqual(#flow, #(discoveries or {}) + #(dialogues or {}) + #(targets or {}), label .. " exact flow coverage")
    end

    local function Checksum16(data)
        local sum1 = 0x5A
        local sum2 = 0xA5
        for i = 1, #data do
            local b = string.byte(data, i)
            sum1 = (sum1 + b) % 255
            sum2 = (sum2 + sum1) % 255
        end
        return string.format("%04X", (sum2 * 256) + sum1)
    end

    RunTest("Issue #507: schema v12 and deterministic idempotent v11 -> v12 flow migration", function()
        local mig = RPQuest.QuestMigration
        local repo = RPQuest.QuestRepository
        AssertEqual(RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION, 12, "CURRENT_VERSION is 12")
        AssertTrue(type(mig.SCHEMA_MIGRATORS[11]) == "function", "SCHEMA_MIGRATORS[11] is registered")

        local quest = {
            schemaVersion = 11,
            title = "V11 Canonical",
            targets = {
                { name = "Target 1", requiredCount = 1 },
                { name = "Target 2", requiredCount = 1 },
            },
            discoveries = {
                { zoneId = 381, worldX = 100, worldZ = 200, mapId = 32, x = 0.1, y = 0.2, message = "D1" },
                { zoneId = 381, worldX = 300, worldZ = 400, mapId = 32, x = 0.3, y = 0.4, message = "D2" },
            },
            dialogues = {
                { npcName = "Npc One", zoneId = 381, clue = "C1", response = "R1" },
                { npcName = "Npc Two", zoneId = 381, clue = "C2", response = "R2" },
            },
        }
        local migrated, didMigrate = mig:MigrateQuestRecord(quest)
        AssertEqual(didMigrate, true, "v11 quest migrated")
        AssertEqual(migrated.schemaVersion, 12, "schemaVersion upgraded to 12")
        AssertEqual(#migrated.targets, 2, "targets preserved without data loss")
        AssertEqual(#migrated.discoveries, 2, "discoveries preserved without data loss")
        AssertEqual(#migrated.dialogues, 2, "dialogues preserved without data loss")
        AssertFlowEquals(migrated.flow, {
            { kind = "discovery", index = 1 },
            { kind = "discovery", index = 2 },
            { kind = "dialogue", index = 1 },
            { kind = "dialogue", index = 2 },
            { kind = "target", index = 1 },
            { kind = "target", index = 2 },
        }, "canonical v11 migration")
        AssertFlowConsistent(migrated.flow, migrated.discoveries, migrated.dialogues, migrated.targets, "canonical v11")

        local snapshot = {}
        for i, step in ipairs(migrated.flow) do
            snapshot[i] = { kind = step.kind, index = step.index }
        end
        local again, didMigrateAgain = mig:MigrateQuestRecord(migrated)
        AssertEqual(didMigrateAgain, false, "Second migration pass is a no-op")
        AssertFlowEquals(again.flow, snapshot, "migration idempotent")
        mig.SCHEMA_MIGRATORS[11](migrated)
        AssertFlowEquals(migrated.flow, snapshot, "Direct migrator call is idempotent")

        local messy = {
            schemaVersion = 11,
            targets = {
                { name = "Target 1", requiredCount = 1 },
                { name = "Target 2", requiredCount = 1 },
            },
            discoveries = {
                { zoneId = 381, worldX = 100, worldZ = 200, mapId = 32, x = 0.1, y = 0.2, message = "D1" },
                { zoneId = 381, worldX = 300, worldZ = 400, mapId = 32, x = 0.3, y = 0.4, message = "D2" },
            },
            dialogues = {
                { npcName = "Npc One", zoneId = 381, clue = "C1", response = "R1" },
                { npcName = "Npc Two", zoneId = 381, clue = "C2", response = "R2" },
            },
            flow = {
                { kind = "target", index = 2 },
                { kind = "target", index = 2 },
                { kind = "discovery", index = 5 },
                { kind = "dialogue", index = 1 },
                { kind = "unknown", index = 1 },
                { kind = "target", index = 99 },
                "invalid",
            },
        }
        mig:MigrateQuestRecord(messy)
        AssertFlowEquals(messy.flow, {
            { kind = "target", index = 2 },
            { kind = "dialogue", index = 1 },
            { kind = "discovery", index = 1 },
            { kind = "discovery", index = 2 },
            { kind = "dialogue", index = 2 },
            { kind = "target", index = 1 },
        }, "messy flow pruning and canonical append")
        AssertFlowConsistent(messy.flow, messy.discoveries, messy.dialogues, messy.targets, "messy v11")
        local messySnapshot = {}
        for i, step in ipairs(messy.flow) do
            messySnapshot[i] = { kind = step.kind, index = step.index }
        end
        mig.SCHEMA_MIGRATORS[11](messy)
        AssertFlowEquals(messy.flow, messySnapshot, "Pruned flow remains stable on repeated migration")

        local empty = { schemaVersion = 11 }
        mig:MigrateQuestRecord(empty)
        AssertEqual(#empty.flow, 0, "Empty v11 quest gets empty flow")

        repo:Initialize({
            nextId = 2,
            quests = {
                {
                    id = 1,
                    schemaVersion = 10,
                    role = RPQuest.Constants.QUEST_ROLE.PREPARED,
                    title = "V10 Chain",
                    discoveries = { { zoneId = 381, worldX = 10, worldZ = 20, mapId = 32, message = "D" } },
                    dialogues = { { npcName = "Npc", zoneId = 381, clue = "C", response = "R" } },
                    targets = { { name = "Target", requiredCount = 1 } },
                },
            },
        })
        local chained = repo:GetQuestById(1)
        AssertEqual(chained.schemaVersion, RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION, "v10 chain reaches current schema")
        AssertFlowEquals(chained.flow, {
            { kind = "discovery", index = 1 },
            { kind = "dialogue", index = 1 },
            { kind = "target", index = 1 },
        }, "v10 -> v12 chain")
        repo:Initialize({})
    end)

    RunTest("Issue #507: optional dialogue coordinates capture and legacy compatibility", function()
        local repo = RPQuest.QuestRepository
        local store = RPQuest.QuestDraftStore
        repo:Initialize({})

        local prevMapId, prevZoneId, prevMapName = mockState.mapId, mockState.zoneId, mockState.mapName
        local prevX, prevY = mockState.playerX, mockState.playerY
        local origGetUnitName = _G.GetUnitName
        _G.GetUnitName = function(unitTag)
            if unitTag == "interact" then
                return "Tabernero^m"
            end
            return origGetUnitName(unitTag)
        end
        mockState.mapId = 32
        mockState.zoneId = 381
        mockState.mapName = "Auridon"
        mockState.playerX = 0.35
        mockState.playerY = 0.65
        RPQuest.DialogueInjector:OnChatterBegin()
        _G.GetUnitName = origGetUnitName

        local lastNpc = repo:GetLastInteractedNpc()
        AssertEqual(lastNpc.name, "Tabernero", "Dialogue NPC name normalized")
        AssertEqual(lastNpc.zoneId, 381, "Dialogue NPC zoneId captured")
        AssertEqual(lastNpc.mapId, 32, "Dialogue NPC mapId captured")
        AssertEqual(lastNpc.mapName, "Auridon", "Dialogue NPC mapName captured")
        AssertTrue(math.abs(lastNpc.x - 0.35) < 0.0001, "Dialogue NPC x captured")
        AssertTrue(math.abs(lastNpc.y - 0.65) < 0.0001, "Dialogue NPC y captured")

        local clamped = repo:SetLastInteractedNpc("Guardia^m", 381, 0, false, 0, -0.5, 1.7)
        AssertEqual(clamped.mapId, nil, "mapId <= 0 is normalized to nil")
        AssertEqual(clamped.x, 0, "x below 0 clamps to 0")
        AssertEqual(clamped.y, 1, "y above 1 clamps to 1")

        local legacyNpc = repo:SetLastInteractedNpc("Viejo^m", 381, 0, false)
        AssertEqual(legacyNpc.mapId, nil, "Legacy NPC capture leaves mapId nil")
        AssertEqual(legacyNpc.x, nil, "Legacy NPC capture leaves x nil")
        AssertEqual(legacyNpc.y, nil, "Legacy NPC capture leaves y nil")

        mockState.mapId = 45
        mockState.zoneId = 104
        mockState.mapName = "Deshaan"
        mockState.playerX = 0.22
        mockState.playerY = 0.77
        _G.GetUnitName = function(unitTag)
            if unitTag == "interact" then
                return "Informante^f"
            end
            return origGetUnitName(unitTag)
        end
        RPQuest.DialogueInjector:OnChatterBegin()
        _G.GetUnitName = origGetUnitName

        repo:ResetDraft()
        local draft, idx = repo:AddDraftDialogueFromLastNpc("Respuesta", "Clue")
        AssertTrue(draft ~= nil and idx == 1, "Dialogue added from last NPC with coords")
        AssertEqual(draft.dialogues[1].mapId, 45, "Draft dialogue stores captured mapId")
        AssertEqual(draft.dialogues[1].mapName, "Deshaan", "Draft dialogue stores captured mapName")
        AssertTrue(math.abs(draft.dialogues[1].x - 0.22) < 0.0001, "Draft dialogue stores captured x")
        AssertTrue(math.abs(draft.dialogues[1].y - 0.77) < 0.0001, "Draft dialogue stores captured y")
        AssertFlowEquals(draft.flow, { { kind = "dialogue", index = 1 } }, "Dialogue appended to flow")
        AssertEqual(draft.mapId, 45, "Dialogue as flow[1] derives draft mapId")
        AssertEqual(draft.zoneId, 104, "Dialogue as flow[1] derives draft zoneId")
        AssertEqual(draft.mapName, "Deshaan", "Dialogue as flow[1] derives draft mapName")

        repo:ResetDraft()
        local withCoords = repo:AddDraftDialogue("Npc Directo", 381, "Resp", "Clue", false, 0, false, nil, 32, 0.4, 0.6, "Auridon")
        AssertEqual(withCoords.dialogues[1].mapId, 32, "Direct AddDraftDialogue stores mapId")
        AssertEqual(withCoords.dialogues[1].mapName, "Auridon", "Direct AddDraftDialogue stores mapName")
        AssertTrue(math.abs(withCoords.dialogues[1].x - 0.4) < 0.0001, "Direct AddDraftDialogue stores x")
        AssertTrue(math.abs(withCoords.dialogues[1].y - 0.6) < 0.0001, "Direct AddDraftDialogue stores y")

        repo:ResetDraft()
        local legacyDraft = repo:AddDraftDialogue("Legado", 381, "Resp", "Clue")
        AssertEqual(legacyDraft.dialogues[1].mapId, nil, "Legacy dialogue has nil mapId")
        AssertEqual(legacyDraft.dialogues[1].x, nil, "Legacy dialogue has nil x")
        AssertEqual(legacyDraft.dialogues[1].y, nil, "Legacy dialogue has nil y")
        local legacySaved = repo:SaveDraft("Legacy Dialogue Quest", "Desc")
        AssertEqual(legacySaved.dialogues[1].mapId, nil, "Legacy dialogue stays valid through SaveDraft")
        AssertEqual(legacySaved.dialogues[1].x, nil, "Legacy dialogue x stays nil through SaveDraft")
        AssertEqual(legacySaved.dialogues[1].y, nil, "Legacy dialogue y stays nil through SaveDraft")

        local cloned = store:CloneDialoguesList({
            { npcName = "Con Coords", zoneId = 381, mapId = 45, mapName = "Deshaan", x = 0.25, y = 0.75 },
            { npcName = "Legado", zoneId = 381 },
        }, "")
        AssertEqual(cloned[1].mapId, 45, "CloneDialoguesList preserves mapId")
        AssertEqual(cloned[1].mapName, "Deshaan", "CloneDialoguesList preserves mapName")
        AssertTrue(math.abs(cloned[1].x - 0.25) < 0.0001, "CloneDialoguesList preserves x")
        AssertTrue(math.abs(cloned[1].y - 0.75) < 0.0001, "CloneDialoguesList preserves y")
        AssertEqual(cloned[2].mapId, nil, "CloneDialoguesList keeps legacy mapId nil")
        AssertEqual(cloned[2].x, nil, "CloneDialoguesList keeps legacy x nil")
        AssertEqual(cloned[2].y, nil, "CloneDialoguesList keeps legacy y nil")

        mockState.mapId, mockState.zoneId, mockState.mapName = prevMapId, prevZoneId, prevMapName
        mockState.playerX, mockState.playerY = prevX, prevY
        repo:Initialize({})
    end)

    RunTest("Issue #507: QuestDraftStore flow sync across add, reorder, remove and clear operations", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize({})
        repo:ResetDraft()

        local draft = repo:GetDraft()
        AssertEqual(#draft.flow, 0, "New draft starts with empty flow")

        repo:AddDraftDiscoveryPoint({
            zoneId = 381, worldX = 100, worldY = 0, worldZ = 200, mapId = 32, mapName = "Auridon",
            x = 0.1, y = 0.1, radius = 800, message = "Spot A",
        })
        repo:AddDraftDiscoveryPoint({
            zoneId = 381, worldX = 300, worldY = 0, worldZ = 400, mapId = 32, mapName = "Auridon",
            x = 0.3, y = 0.3, radius = 800, message = "Spot B",
        })
        repo:AddDraftDialogue("NPC One", 381, "Resp", "Clue")
        repo:SetDraftCapturedTarget({
            targetName = "Target One", mapId = 32, zoneId = 381, mapName = "Auridon",
            targetX = 0.5, targetY = 0.5,
        })
        draft = repo:GetDraft()
        AssertFlowEquals(draft.flow, {
            { kind = "discovery", index = 1 },
            { kind = "discovery", index = 2 },
            { kind = "dialogue", index = 1 },
            { kind = "target", index = 1 },
        }, "append order")
        AssertFlowConsistent(draft.flow, draft.discoveries, draft.dialogues, draft.targets, "after adds")

        local moved, movedTo = repo:MoveDraftDiscoveryPoint(2, -1)
        AssertEqual(movedTo, 1, "MoveDraftDiscoveryPoint returns target index")
        draft = repo:GetDraft()
        AssertEqual(draft.discoveries[1].message, "Spot B", "Discovery list reordered")
        AssertFlowEquals(draft.flow, {
            { kind = "discovery", index = 2 },
            { kind = "discovery", index = 1 },
            { kind = "dialogue", index = 1 },
            { kind = "target", index = 1 },
        }, "flow references follow reordered discovery")
        AssertFlowConsistent(draft.flow, draft.discoveries, draft.dialogues, draft.targets, "after discovery reorder")

        repo:RemoveDraftDialogue(1)
        repo:AddDraftDialogue("NPC Two", 381, "Resp 2", "Clue 2")
        draft = repo:GetDraft()
        AssertFlowEquals(draft.flow, {
            { kind = "discovery", index = 2 },
            { kind = "discovery", index = 1 },
            { kind = "target", index = 1 },
            { kind = "dialogue", index = 1 },
        }, "dialogue remove then add")
        AssertFlowConsistent(draft.flow, draft.discoveries, draft.dialogues, draft.targets, "after dialogue replace")

        repo:RemoveDraftDiscoveryPoint(1)
        draft = repo:GetDraft()
        AssertEqual(#draft.discoveries, 1, "One discovery remains")
        AssertEqual(draft.discoveries[1].message, "Spot A", "Remaining discovery shifted into index 1")
        AssertFlowEquals(draft.flow, {
            { kind = "discovery", index = 1 },
            { kind = "target", index = 1 },
            { kind = "dialogue", index = 1 },
        }, "flow pruned and shifted on discovery removal")
        AssertFlowConsistent(draft.flow, draft.discoveries, draft.dialogues, draft.targets, "after discovery removal")

        repo:ClearDraftDialogues()
        draft = repo:GetDraft()
        AssertFlowEquals(draft.flow, {
            { kind = "discovery", index = 1 },
            { kind = "target", index = 1 },
        }, "ClearDraftDialogues removes dialogue steps")

        repo:ClearDraftTargets()
        draft = repo:GetDraft()
        AssertFlowEquals(draft.flow, {
            { kind = "discovery", index = 1 },
        }, "ClearDraftTargets removes target steps")

        repo:ClearDraftDiscoveries()
        draft = repo:GetDraft()
        AssertEqual(#draft.flow, 0, "ClearDraftDiscoveries removes discovery steps")

        local normalized = repo:NormalizeFlow(
            { { kind = "target", index = 2 }, { kind = "target", index = 2 }, { kind = "discovery", index = 4 } },
            { {}, {} },
            { {} },
            { {}, {} }
        )
        AssertFlowEquals(normalized, {
            { kind = "target", index = 2 },
            { kind = "discovery", index = 1 },
            { kind = "discovery", index = 2 },
            { kind = "dialogue", index = 1 },
            { kind = "target", index = 1 },
        }, "QuestRepository:NormalizeFlow exposed helper")
        local clonedFlow = repo:CloneFlowList(normalized, { {}, {} }, { {} }, { {}, {} })
        AssertFlowEquals(clonedFlow, normalized, "QuestRepository:CloneFlowList clones normalized flow")
        AssertTrue(clonedFlow ~= normalized and clonedFlow[1] ~= normalized[1], "CloneFlowList returns fresh tables")
    end)

    RunTest("Issue #507: MoveDraftFlowStep, multi-map targets, SaveDraft/Load/Commit/Duplicate", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        repo:ResetDraft()

        repo:AddDraftDiscoveryPoint({
            zoneId = 381, worldX = 100, worldY = 0, worldZ = 200, mapId = 32, mapName = "Auridon",
            x = 0.2, y = 0.2, radius = 800, message = "First step",
        })
        repo:SetDraftCapturedTarget({
            targetName = "Auridon Guard", mapId = 32, zoneId = 381, mapName = "Auridon",
            targetX = 0.3, targetY = 0.4,
        })
        repo:SetDraftCapturedTarget({
            targetName = "Deshaan Guard", mapId = 45, zoneId = 104, mapName = "Deshaan",
            targetX = 0.7, targetY = 0.8,
        })
        local draft = repo:GetDraft()
        AssertEqual(#draft.targets, 2, "Both multi-map targets preserved in draft")
        AssertEqual(draft.targets[1].mapId, 32, "Target 1 mapId preserved")
        AssertEqual(draft.targets[1].mapZoneId, 381, "Target 1 mapZoneId preserved")
        AssertEqual(draft.targets[1].zoneId, nil, "Target 1 zoneId reserved for 3D location")
        AssertEqual(draft.targets[1].mapName, "Auridon", "Target 1 mapName preserved")
        AssertEqual(draft.targets[2].mapId, 45, "Target 2 mapId preserved")
        AssertEqual(draft.targets[2].mapZoneId, 104, "Target 2 mapZoneId preserved")
        AssertEqual(draft.targets[2].zoneId, nil, "Target 2 zoneId reserved for 3D location")
        AssertEqual(draft.targets[2].mapName, "Deshaan", "Target 2 mapName preserved")
        AssertEqual(draft.mapId, 32, "Root mapId derived from first flow step")
        AssertFlowConsistent(draft.flow, draft.discoveries, draft.dialogues, draft.targets, "multi-map draft")

        local invalidBefore = repo:MoveDraftFlowStep(9, -1)
        AssertEqual(invalidBefore, nil, "MoveDraftFlowStep rejects out-of-range index")
        local invalidDelta = repo:MoveDraftFlowStep(1, 9)
        AssertEqual(invalidDelta, nil, "MoveDraftFlowStep rejects move past end")
        local invalidZero = repo:MoveDraftFlowStep(1, 0)
        AssertEqual(invalidZero, nil, "MoveDraftFlowStep rejects zero delta")

        local movedDraft, newIndex = repo:MoveDraftFlowStep(3, -2)
        AssertTrue(movedDraft ~= nil and newIndex == 1, "MoveDraftFlowStep moves target step to front")
        draft = repo:GetDraft()
        AssertFlowEquals(draft.flow, {
            { kind = "target", index = 2 },
            { kind = "target", index = 1 },
            { kind = "discovery", index = 1 },
        }, "flow reordered across kinds")
        AssertEqual(draft.mapId, 45, "Root mapId follows first flow step with location")
        AssertEqual(draft.zoneId, 104, "Root zoneId follows first flow step with location")
        AssertEqual(draft.mapName, "Deshaan", "Root mapName follows first flow step with location")

        repo:MoveDraftFlowStep(1, 2)
        draft = repo:GetDraft()
        AssertFlowEquals(draft.flow, {
            { kind = "discovery", index = 1 },
            { kind = "target", index = 1 },
            { kind = "target", index = 2 },
        }, "flow moved back")
        AssertEqual(draft.mapId, 32, "Root mapId restored from first flow step")
        AssertEqual(draft.mapName, "Auridon", "Root mapName restored from first flow step")

        local updateEvents = 0
        repo:RegisterListener(function(evType)
            if evType == "DRAFT_UPDATED" then
                updateEvents = updateEvents + 1
            end
        end)
        repo:MoveDraftFlowStep(1, 1, true)
        AssertEqual(updateEvents, 0, "Silent MoveDraftFlowStep does not notify")
        repo:MoveDraftFlowStep(2, -1)
        AssertEqual(updateEvents, 1, "Non-silent MoveDraftFlowStep notifies once")
        draft = repo:GetDraft()
        AssertFlowEquals(draft.flow, {
            { kind = "discovery", index = 1 },
            { kind = "target", index = 1 },
            { kind = "target", index = 2 },
        }, "flow restored after silent move test")

        local saved = repo:SaveDraft("Multi Map Quest", "Description")
        AssertTrue(saved ~= nil, "SaveDraft succeeds")
        AssertFlowEquals(saved.flow, draft.flow, "SaveDraft persists flow")
        AssertEqual(saved.mapId, 32, "SaveDraft persists derived root mapId")
        AssertEqual(saved.targets[1].mapId, 32, "SaveDraft preserves target 1 mapId")
        AssertEqual(saved.targets[1].mapZoneId, 381, "SaveDraft preserves target 1 mapZoneId")
        AssertEqual(saved.targets[1].zoneId, nil, "SaveDraft keeps target 1 3D zoneId nil")
        AssertEqual(saved.targets[1].mapName, "Auridon", "SaveDraft preserves target 1 mapName")
        AssertEqual(saved.targets[2].mapId, 45, "SaveDraft preserves target 2 mapId")
        AssertEqual(saved.targets[2].mapZoneId, 104, "SaveDraft preserves target 2 mapZoneId")
        AssertEqual(saved.targets[2].zoneId, nil, "SaveDraft keeps target 2 3D zoneId nil")
        AssertEqual(saved.targets[2].mapName, "Deshaan", "SaveDraft preserves target 2 mapName")
        AssertEqual(saved.discoveries[1].mapName, "Auridon", "SaveDraft preserves discovery mapName")

        local loaded = repo:LoadQuestIntoDraft(saved.id)
        AssertFlowEquals(loaded.flow, saved.flow, "LoadQuestIntoDraft restores flow")
        AssertEqual(loaded.targets[1].mapId, 32, "LoadQuestIntoDraft restores target 1 mapId")
        AssertEqual(loaded.targets[2].mapId, 45, "LoadQuestIntoDraft restores target 2 mapId")
        AssertEqual(loaded.targets[2].mapName, "Deshaan", "LoadQuestIntoDraft restores target 2 mapName")

        repo:MoveDraftFlowStep(3, -2)
        local committed = repo:CommitDraftChanges()
        AssertTrue(committed ~= nil, "CommitDraftChanges succeeds")
        AssertFlowEquals(committed.flow, {
            { kind = "target", index = 2 },
            { kind = "target", index = 1 },
            { kind = "discovery", index = 1 },
        }, "CommitDraftChanges persists reordered flow")
        AssertEqual(committed.mapId, 45, "CommitDraftChanges persists derived root mapId")
        AssertEqual(committed.mapName, "Deshaan", "CommitDraftChanges persists derived root mapName")
        AssertEqual(committed.targets[2].mapId, 45, "CommitDraftChanges preserves target 2 mapId")

        local duplicate = repo:DuplicateQuest(committed.id)
        AssertTrue(duplicate ~= nil, "DuplicateQuest succeeds")
        AssertFlowEquals(duplicate.flow, committed.flow, "DuplicateQuest copies flow")
        AssertEqual(duplicate.targets[1].mapId, 32, "DuplicateQuest preserves target 1 mapId")
        AssertEqual(duplicate.targets[1].mapZoneId, 381, "DuplicateQuest preserves target 1 mapZoneId")
        AssertEqual(duplicate.targets[1].zoneId, nil, "DuplicateQuest keeps target 1 3D zoneId nil")
        AssertEqual(duplicate.targets[1].mapName, "Auridon", "DuplicateQuest preserves target 1 mapName")
        AssertEqual(duplicate.targets[2].mapId, 45, "DuplicateQuest preserves target 2 mapId")
        AssertEqual(duplicate.targets[2].mapZoneId, 104, "DuplicateQuest preserves target 2 mapZoneId")
        AssertEqual(duplicate.targets[2].zoneId, nil, "DuplicateQuest keeps target 2 3D zoneId nil")
        AssertEqual(duplicate.targets[2].mapName, "Deshaan", "DuplicateQuest preserves target 2 mapName")
        AssertFlowConsistent(duplicate.flow, duplicate.discoveries, duplicate.dialogues, duplicate.targets, "duplicate quest")

        repo:ResetDraft()
        repo:SetDraftCapturedTarget({ targetName = "Solo", mapId = 10, zoneId = 20, mapName = "Zone A", targetX = 0.5, targetY = 0.5 })
        repo:SetDraftCapturedTarget({ targetName = "Solo", mapId = 30, zoneId = 40, mapName = "Zone B", targetX = 0.6, targetY = 0.6 })
        draft = repo:GetDraft()
        AssertEqual(#draft.targets, 1, "Recapturing same target stacks without adding flow steps")
        AssertEqual(draft.targets[1].mapId, 30, "Recaptured target updates its mapId")
        AssertEqual(draft.targets[1].mapZoneId, 40, "Recaptured target updates its mapZoneId")
        AssertEqual(draft.targets[1].mapName, "Zone B", "Recaptured target updates its mapName")
        AssertFlowEquals(draft.flow, { { kind = "target", index = 1 } }, "Stacked target keeps single flow step")
        repo:Initialize({})
    end)

    RunTest("Issue #507: ShareCodec round-trip flow and dialogue coordinates with legacy v11 payload compatibility", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local bc = RPQuest.BinaryCodec
        local codec = RPQuest.ShareCodec

        local quest = {
            title = "Flow and Coords Quest",
            description = "Multi-step quest",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
            areaCenterX = 0.5,
            areaCenterY = 0.5,
            areaRadius = 0.075,
            targets = {
                {
                    name = "Boss", requiredCount = 1, areaCenterX = 0.5, areaCenterY = 0.5, areaRadius = 0.075,
                    mapId = 32, mapZoneId = 381, mapName = "Auridon",
                },
            },
            discoveries = {
                {
                    zoneId = 381, worldX = 1000, worldY = 50, worldZ = 2000, mapId = 32,
                    x = 0.25, y = 0.25, radius = 800, message = "Step spot",
                },
            },
            dialogues = {
                {
                    npcName = "Informant", zoneId = 381, clue = "Ask about boss",
                    response = "He is north.", mapId = 32, x = 0.5, y = 0.25, required = true,
                },
                {
                    npcName = "Legacy Npc", zoneId = 381, clue = "Ask legacy",
                    response = "Old dialogue.",
                },
            },
            flow = {
                { kind = "target", index = 1 },
                { kind = "dialogue", index = 1 },
                { kind = "discovery", index = 1 },
                { kind = "dialogue", index = 2 },
            },
        }
        local code, encErr = codec:EncodeQuest(quest)
        AssertTrue(type(code) == "string" and code:sub(1, 5) == "RPQ3:", "v12 quest encodes: " .. tostring(encErr))
        local decoded, decErr = codec:DecodeQuest(code)
        AssertTrue(decoded ~= nil, "v12 quest decodes: " .. tostring(decErr))
        AssertEqual(decoded.schemaVersion, 12, "Decoded quest is v12")
        AssertFlowEquals(decoded.flow, {
            { kind = "target", index = 1 },
            { kind = "dialogue", index = 1 },
            { kind = "discovery", index = 1 },
            { kind = "dialogue", index = 2 },
        }, "decoded custom flow")
        AssertEqual(decoded.dialogues[1].mapId, 32, "Dialogue 1 mapId round-trips")
        AssertTrue(math.abs(decoded.dialogues[1].x - 0.5) < 0.0001, "Dialogue 1 x round-trips")
        AssertTrue(math.abs(decoded.dialogues[1].y - 0.25) < 0.0001, "Dialogue 1 y round-trips")
        AssertEqual(decoded.dialogues[2].mapId, nil, "Legacy dialogue mapId stays nil")
        AssertEqual(decoded.dialogues[2].x, nil, "Legacy dialogue x stays nil")
        AssertEqual(decoded.dialogues[2].y, nil, "Legacy dialogue y stays nil")

        local sigOrig = codec:ComputeQuestSignature(quest)
        local sigDec = codec:ComputeQuestSignature(decoded)
        AssertEqual(sigOrig, sigDec, "Signature matches between custom-flow original and decoded quest")

        local canonicalQuest = {
            title = "Canonical Flow Quest",
            description = "Same content canonical order",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
            areaCenterX = 0.5,
            areaCenterY = 0.5,
            areaRadius = 0.075,
            targets = {
                { name = "Boss", requiredCount = 1, areaCenterX = 0.5, areaCenterY = 0.5, areaRadius = 0.075 },
            },
            discoveries = {
                {
                    zoneId = 381, worldX = 1000, worldY = 50, worldZ = 2000, mapId = 32,
                    x = 0.25, y = 0.25, radius = 800, message = "Step spot",
                },
            },
            dialogues = {
                { npcName = "Informant", zoneId = 381, clue = "Ask", response = "Answer" },
            },
        }
        local canonicalNoFlow = {
            title = canonicalQuest.title,
            description = canonicalQuest.description,
            mapId = canonicalQuest.mapId,
            zoneId = canonicalQuest.zoneId,
            mapName = canonicalQuest.mapName,
            targetX = canonicalQuest.targetX,
            targetY = canonicalQuest.targetY,
            areaCenterX = canonicalQuest.areaCenterX,
            areaCenterY = canonicalQuest.areaCenterY,
            areaRadius = canonicalQuest.areaRadius,
            targets = canonicalQuest.targets,
            discoveries = canonicalQuest.discoveries,
            dialogues = canonicalQuest.dialogues,
        }
        local canonicalWithFlow = {}
        for k, v in pairs(canonicalNoFlow) do
            canonicalWithFlow[k] = v
        end
        canonicalWithFlow.flow = {
            { kind = "discovery", index = 1 },
            { kind = "dialogue", index = 1 },
            { kind = "target", index = 1 },
        }
        AssertEqual(
            codec:ComputeQuestSignature(canonicalNoFlow),
            codec:ComputeQuestSignature(canonicalWithFlow),
            "Canonical synthetic flow preserves historical signature"
        )

        local raw = {}
        bc:WriteByte(raw, 8 + 16)
        bc:WriteStr(raw, "Legacy v11 Payload")
        bc:WriteStr(raw, "Built without flow or dialogue coords")
        bc:WriteUVarint(raw, 32)
        bc:WriteUVarint(raw, 381)
        bc:WriteStr(raw, "Auridon")
        bc:WriteUVarint(raw, 1)
        bc:WriteWorldPoint(raw, {
            zoneId = 381, worldX = 1234, worldY = 0, worldZ = 5678,
            mapId = 32, x = 0.25, y = 0.5, radius = 1000,
        }, 3900)
        bc:WriteStr(raw, "Old discovery")
        bc:WriteUVarint(raw, 1)
        bc:WriteStr(raw, "OldNpc")
        bc:WriteUVarint(raw, 381)
        bc:WriteStr(raw, "Old response")
        bc:WriteStr(raw, "")
        bc:WriteStr(raw, "")
        bc:WriteStr(raw, "")
        bc:WriteByte(raw, 128)
        bc:WriteByte(raw, 1)

        local compressed = bc:CompressLZSS(table.concat(raw))
        local legacyEnvelope = string.format("RPQ3:%s:%s", Checksum16(compressed), bc:Base85Encode(compressed))
        local legacyDecoded, legacyErr = codec:DecodeQuest(legacyEnvelope)
        AssertTrue(legacyDecoded ~= nil, "Legacy v11 payload decodes: " .. tostring(legacyErr))
        AssertEqual(legacyDecoded.schemaVersion, 12, "Legacy payload migrated to v12")
        AssertEqual(legacyDecoded.allowCoop, true, "Legacy extFlags2 bit decoded")
        AssertFlowEquals(legacyDecoded.flow, {
            { kind = "discovery", index = 1 },
            { kind = "dialogue", index = 1 },
        }, "Legacy payload synthesizes canonical flow")
        AssertEqual(legacyDecoded.dialogues[1].mapId, nil, "Legacy payload dialogue mapId nil")
        AssertEqual(legacyDecoded.dialogues[1].x, nil, "Legacy payload dialogue x nil")
        AssertEqual(legacyDecoded.dialogues[1].y, nil, "Legacy payload dialogue y nil")
        AssertEqual(legacyDecoded.discoveries[1].worldX, 1234, "Legacy payload discovery data preserved")
        AssertEqual(legacyDecoded.discoveries[1].message, "Old discovery", "Legacy payload discovery message preserved")
    end)

    RunTest("Issue #507 round 1: v11 target-only migration preserves root map through draft load, GetDraft and Commit", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize({
            nextId = 2,
            quests = {
                {
                    id = 1,
                    schemaVersion = 11,
                    role = RPQuest.Constants.QUEST_ROLE.PREPARED,
                    lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.DRAFT,
                    title = "V11 Target Only",
                    description = "Only targets",
                    mapId = 32,
                    zoneId = 381,
                    mapName = "Auridon",
                    targets = {
                        { name = "Target Only", requiredCount = 1, currentCount = 0 },
                    },
                    discoveries = {},
                    dialogues = {},
                },
            },
        })
        local quest = repo:GetQuestById(1)
        AssertEqual(quest.schemaVersion, 12, "v11 quest migrated to v12")
        AssertEqual(quest.targets[1].mapId, 32, "Migrator backfills target.mapId from root")
        AssertEqual(quest.targets[1].mapZoneId, 381, "Migrator backfills target.mapZoneId from root")
        AssertEqual(quest.targets[1].mapName, "Auridon", "Migrator backfills target.mapName from root")
        AssertEqual(quest.targets[1].zoneId, nil, "Migrator does not touch target 3D zoneId")
        AssertFlowEquals(quest.flow, { { kind = "target", index = 1 } }, "Target-only migration flow")

        local draft = repo:LoadQuestIntoDraft(1)
        AssertTrue(draft ~= nil, "LoadQuestIntoDraft succeeds")
        AssertEqual(draft.mapId, 32, "Loaded draft keeps root mapId")
        AssertEqual(draft.zoneId, 381, "Loaded draft keeps root zoneId")
        AssertEqual(draft.mapName, "Auridon", "Loaded draft keeps root mapName")
        draft = repo:GetDraft()
        AssertEqual(draft.mapId, 32, "GetDraft/EnsureDraft does not clear root mapId")
        AssertEqual(draft.zoneId, 381, "GetDraft/EnsureDraft does not clear root zoneId")
        AssertEqual(draft.mapName, "Auridon", "GetDraft/EnsureDraft does not clear root mapName")
        AssertEqual(draft.targets[1].mapId, 32, "Draft target mapId preserved")
        AssertEqual(draft.targets[1].mapZoneId, 381, "Draft target mapZoneId preserved")
        AssertEqual(draft.targets[1].mapName, "Auridon", "Draft target mapName preserved")
        AssertEqual(draft.targets[1].zoneId, nil, "Draft target 3D zoneId remains nil")

        local committed = repo:CommitDraftChanges()
        AssertTrue(committed ~= nil, "CommitDraftChanges succeeds")
        AssertEqual(committed.mapId, 32, "CommitDraftChanges preserves root mapId")
        AssertEqual(committed.zoneId, 381, "CommitDraftChanges preserves root zoneId")
        AssertEqual(committed.mapName, "Auridon", "CommitDraftChanges preserves root mapName")
        AssertEqual(committed.targets[1].mapId, 32, "CommitDraftChanges preserves target mapId")
        AssertEqual(committed.targets[1].mapZoneId, 381, "CommitDraftChanges preserves target mapZoneId")
        AssertEqual(committed.targets[1].mapName, "Auridon", "CommitDraftChanges preserves target mapName")
        AssertEqual(committed.targets[1].zoneId, nil, "CommitDraftChanges keeps target 3D zoneId nil")
        AssertEqual(repo:HasTargetLocation(committed.targets[1]), false, "Committed target has no 3D location")
        AssertFlowEquals(committed.flow, { { kind = "target", index = 1 } }, "CommitDraftChanges preserves flow")
        repo:Initialize({})
    end)

    RunTest("Issue #507 round 1: ShareCodec round-trips per-target multi-map metadata without 3D locations", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local codec = RPQuest.ShareCodec
        local quest = {
            title = "Multi Map Targets",
            description = "Targets across two maps",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
            areaCenterX = 0.5,
            areaCenterY = 0.5,
            areaRadius = 0.075,
            targets = {
                {
                    name = "Auridon Guard", requiredCount = 1,
                    mapId = 32, mapZoneId = 381, mapName = "Auridon",
                    areaCenterX = 0.5, areaCenterY = 0.5, areaRadius = 0.075,
                },
                {
                    name = "Deshaan Guard", requiredCount = 1,
                    mapId = 45, mapZoneId = 104, mapName = "Deshaan",
                    areaCenterX = 0.6, areaCenterY = 0.6, areaRadius = 0.075,
                },
            },
            discoveries = {},
            dialogues = {},
            flow = {
                { kind = "target", index = 1 },
                { kind = "target", index = 2 },
            },
        }
        local code, encErr = codec:EncodeQuest(quest)
        AssertTrue(type(code) == "string" and code:sub(1, 5) == "RPQ3:", "Multi-map quest encodes: " .. tostring(encErr))
        local decoded, decErr = codec:DecodeQuest(code)
        AssertTrue(decoded ~= nil, "Multi-map quest decodes: " .. tostring(decErr))
        AssertEqual(#decoded.targets, 2, "Both multi-map targets decoded")
        AssertEqual(decoded.targets[1].mapId, 32, "Target 1 mapId preserved")
        AssertEqual(decoded.targets[1].mapZoneId, 381, "Target 1 mapZoneId preserved")
        AssertEqual(decoded.targets[1].mapName, "Auridon", "Target 1 mapName preserved")
        AssertEqual(decoded.targets[1].zoneId, nil, "Target 1 has no 3D zoneId")
        AssertEqual(decoded.targets[1].worldX, nil, "Target 1 has no 3D worldX")
        AssertEqual(decoded.targets[2].mapId, 45, "Target 2 mapId override preserved")
        AssertEqual(decoded.targets[2].mapZoneId, 104, "Target 2 mapZoneId override preserved")
        AssertEqual(decoded.targets[2].mapName, "Deshaan", "Target 2 mapName override preserved")
        AssertEqual(decoded.targets[2].zoneId, nil, "Target 2 has no 3D zoneId")
        AssertEqual(decoded.targets[2].worldX, nil, "Target 2 has no 3D worldX")
        AssertEqual(codec:ComputeQuestSignature(quest), codec:ComputeQuestSignature(decoded), "Signature matches with target map overrides")
    end)

    RunTest("Issue #507 round 1/2: DialogueInjector syncs map when closed and leaves coords nil when map mismatch", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize({})
        SCENE_MANAGER:Hide("worldMap")
        SCENE_MANAGER:Hide("gamepad_worldMap")

        local origDoesMatch = _G.DoesCurrentMapMatchMapForPlayerLocation
        local origSetPlayer = _G.SetMapToPlayerLocation
        local origGetUnitName = _G.GetUnitName
        local prevMapId, prevZoneId, prevMapName = mockState.mapId, mockState.zoneId, mockState.mapName
        local prevX, prevY = mockState.playerX, mockState.playerY

        local syncCalls = 0
        local mapMatches = false
        mockState.mapId = 32
        mockState.zoneId = 104
        mockState.mapName = "Deshaan"
        mockState.playerX = 0.4
        mockState.playerY = 0.6
        _G.DoesCurrentMapMatchMapForPlayerLocation = function()
            return mapMatches
        end
        _G.SetMapToPlayerLocation = function()
            syncCalls = syncCalls + 1
            mockState.mapId = 45
            mockState.mapName = "Deshaan"
            mapMatches = true
            return SET_MAP_RESULT_MAP_CHANGED
        end
        _G.GetUnitName = function(unitTag)
            if unitTag == "interact" then
                return "Guia^m"
            end
            return origGetUnitName(unitTag)
        end

        RPQuest.DialogueInjector:OnChatterBegin()
        AssertEqual(syncCalls, 1, "OnChatterBegin syncs map to player when worldMap is closed")
        local lastNpc = repo:GetLastInteractedNpc()
        AssertEqual(lastNpc.name, "Guia", "NPC name captured")
        AssertEqual(lastNpc.mapId, 45, "Captured mapId is the synchronized map")
        AssertEqual(lastNpc.mapName, "Deshaan", "Captured mapName is the synchronized map")
        AssertEqual(lastNpc.zoneId, 104, "NPC zoneId still captured")
        AssertTrue(math.abs(lastNpc.x - 0.4) < 0.0001, "NPC x captured")
        AssertTrue(math.abs(lastNpc.y - 0.6) < 0.0001, "NPC y captured")

        SCENE_MANAGER:Show("worldMap")
        syncCalls = 0
        mapMatches = false
        RPQuest.DialogueInjector:OnChatterBegin()
        AssertEqual(syncCalls, 0, "OnChatterBegin does not force map sync while worldMap is open")
        lastNpc = repo:GetLastInteractedNpc()
        AssertEqual(lastNpc.zoneId, 104, "Player zoneId remains captured on map mismatch")
        AssertEqual(lastNpc.mapId, nil, "mapId stays nil when open worldMap is on another map")
        AssertEqual(lastNpc.x, nil, "x stays nil when open worldMap is on another map")
        AssertEqual(lastNpc.y, nil, "y stays nil when open worldMap is on another map")
        AssertEqual(lastNpc.mapName, nil, "mapName stays nil when open worldMap is on another map")
        AssertEqual(lastNpc.poiIndex, nil, "POI fingerprint stays nil without player map coordinates")
        SCENE_MANAGER:Hide("worldMap")

        SCENE_MANAGER:Show("gamepad_worldMap")
        syncCalls = 0
        mapMatches = false
        RPQuest.DialogueInjector:OnChatterBegin()
        AssertEqual(syncCalls, 0, "OnChatterBegin does not force map sync while gamepad_worldMap is open")
        lastNpc = repo:GetLastInteractedNpc()
        AssertEqual(lastNpc.zoneId, 104, "Player zoneId remains captured with gamepad map mismatch")
        AssertEqual(lastNpc.mapId, nil, "mapId stays nil when gamepad_worldMap is on another map")
        AssertEqual(lastNpc.x, nil, "x stays nil when gamepad_worldMap is on another map")
        AssertEqual(lastNpc.y, nil, "y stays nil when gamepad_worldMap is on another map")
        AssertEqual(lastNpc.mapName, nil, "mapName stays nil when gamepad_worldMap is on another map")

        SCENE_MANAGER:Hide("gamepad_worldMap")
        _G.DoesCurrentMapMatchMapForPlayerLocation = origDoesMatch
        _G.SetMapToPlayerLocation = origSetPlayer
        _G.GetUnitName = origGetUnitName
        mockState.mapId, mockState.zoneId, mockState.mapName = prevMapId, prevZoneId, prevMapName
        mockState.playerX, mockState.playerY = prevX, prevY
        repo:Initialize({})
    end)

    RunTest("Issue #507 round 2: v11 with dialogues + targets keeps root map through edit and commit", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize({
            nextId = 2,
            quests = {
                {
                    id = 1,
                    schemaVersion = 11,
                    role = RPQuest.Constants.QUEST_ROLE.PREPARED,
                    lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.DRAFT,
                    title = "V11 Dialogues And Targets",
                    description = "Dialogue first in canonical flow",
                    mapId = 32,
                    zoneId = 381,
                    mapName = "Auridon",
                    targets = {
                        { name = "Harbor Guard", requiredCount = 1, currentCount = 0 },
                    },
                    discoveries = {},
                    dialogues = {
                        { npcName = "Harbor Master", zoneId = 381, clue = "Ask", response = "North" },
                    },
                },
            },
        })
        local quest = repo:GetQuestById(1)
        AssertEqual(quest.schemaVersion, 12, "v11 quest migrated to v12")
        AssertEqual(quest.targets[1].mapId, 32, "Target backfilled mapId from root")
        AssertEqual(quest.targets[1].mapZoneId, 381, "Target backfilled mapZoneId from root")
        AssertEqual(quest.targets[1].mapName, "Auridon", "Target backfilled mapName from root")
        AssertEqual(quest.dialogues[1].mapId, nil, "Legacy dialogue keeps mapId nil")
        AssertEqual(quest.dialogues[1].mapName, nil, "Legacy dialogue keeps mapName nil")
        AssertFlowEquals(quest.flow, {
            { kind = "dialogue", index = 1 },
            { kind = "target", index = 1 },
        }, "Canonical flow puts dialogue first")

        local draft = repo:LoadQuestIntoDraft(1)
        AssertTrue(draft ~= nil, "LoadQuestIntoDraft succeeds")
        AssertEqual(draft.mapId, 32, "Loaded draft resolves mapId from target sharing dialogue zoneId")
        AssertEqual(draft.zoneId, 381, "Loaded draft keeps zoneId")
        AssertEqual(draft.mapName, "Auridon", "Loaded draft resolves mapName from target sharing dialogue zoneId")
        draft = repo:GetDraft()
        AssertEqual(draft.mapId, 32, "GetDraft keeps mapId")
        AssertEqual(draft.zoneId, 381, "GetDraft keeps zoneId")
        AssertEqual(draft.mapName, "Auridon", "GetDraft keeps mapName")

        local committed = repo:CommitDraftChanges()
        AssertTrue(committed ~= nil, "CommitDraftChanges succeeds")
        AssertEqual(committed.mapId, 32, "Committed quest preserves mapId")
        AssertEqual(committed.zoneId, 381, "Committed quest preserves zoneId")
        AssertEqual(committed.mapName, "Auridon", "Committed quest preserves mapName")
        AssertEqual(committed.targets[1].mapId, 32, "Committed target preserves mapId")
        AssertEqual(committed.targets[1].mapZoneId, 381, "Committed target preserves mapZoneId")
        AssertEqual(committed.targets[1].mapName, "Auridon", "Committed target preserves mapName")
        repo:Initialize({})
    end)

    RunTest("Issue #507 round 2: TutorialQuest Showcases 1, 2 and 3 keep root map fields through LoadQuestIntoDraft/GetDraft", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        local expectedMapName = RPQuest.Locale:Get("TUTORIAL_MAP_DAGGERFALL")
        for step = 1, 3 do
            local showcase = RPQuest.TutorialQuest:SeedStep(repo, step, false)
            AssertTrue(showcase ~= nil, "Showcase " .. tostring(step) .. " built")
            AssertEqual(showcase.mapId, 63, "Showcase " .. tostring(step) .. " root mapId")
            AssertEqual(showcase.zoneId, 3, "Showcase " .. tostring(step) .. " root zoneId")
            AssertEqual(showcase.mapName, expectedMapName, "Showcase " .. tostring(step) .. " root mapName")
            if step <= 2 then
                AssertEqual(showcase.discoveries[1].mapId, 63, "Showcase " .. tostring(step) .. " discovery mapId")
                AssertEqual(showcase.discoveries[1].mapName, expectedMapName, "Showcase " .. tostring(step) .. " discovery mapName")
            else
                AssertEqual(showcase.targets[1].mapId, 63, "Showcase 3 target mapId")
                AssertEqual(showcase.targets[1].mapZoneId, 3, "Showcase 3 target mapZoneId")
                AssertEqual(showcase.targets[1].mapName, expectedMapName, "Showcase 3 target mapName")
                AssertEqual(showcase.targets[1].zoneId, 3, "Showcase 3 target 3D zoneId preserved")
            end
            local draft = repo:LoadQuestIntoDraft(showcase.id)
            AssertTrue(draft ~= nil, "Showcase " .. tostring(step) .. " loads into draft")
            AssertEqual(draft.mapId, 63, "Showcase " .. tostring(step) .. " loaded draft mapId")
            AssertEqual(draft.zoneId, 3, "Showcase " .. tostring(step) .. " loaded draft zoneId")
            AssertEqual(draft.mapName, expectedMapName, "Showcase " .. tostring(step) .. " loaded draft mapName")
            draft = repo:GetDraft()
            AssertEqual(draft.mapId, 63, "Showcase " .. tostring(step) .. " GetDraft mapId")
            AssertEqual(draft.zoneId, 3, "Showcase " .. tostring(step) .. " GetDraft zoneId")
            AssertEqual(draft.mapName, expectedMapName, "Showcase " .. tostring(step) .. " GetDraft mapName")
        end
        repo:Initialize({})
    end)

    RunTest("Issue #507 round 2: ShareCodec isolates secondary target map overrides from root map metadata", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local codec = RPQuest.ShareCodec
        local quest = {
            title = "Secondary Target Isolated",
            description = "Secondary target has mapId but no mapName/mapZoneId",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
            areaCenterX = 0.5,
            areaCenterY = 0.5,
            areaRadius = 0.075,
            targets = {
                {
                    name = "Root Target", requiredCount = 1,
                    areaCenterX = 0.5, areaCenterY = 0.5, areaRadius = 0.075,
                },
                {
                    name = "Secondary Target", requiredCount = 1, mapId = 45,
                    areaCenterX = 0.6, areaCenterY = 0.6, areaRadius = 0.075,
                },
            },
            discoveries = {},
            dialogues = {},
        }
        local code, encErr = codec:EncodeQuest(quest)
        AssertTrue(type(code) == "string" and code:sub(1, 5) == "RPQ3:", "Isolated override quest encodes: " .. tostring(encErr))
        local decoded, decErr = codec:DecodeQuest(code)
        AssertTrue(decoded ~= nil, "Isolated override quest decodes: " .. tostring(decErr))
        AssertEqual(decoded.targets[1].mapId, 32, "Root-inheriting target gets root mapId")
        AssertEqual(decoded.targets[1].mapZoneId, 381, "Root-inheriting target gets root mapZoneId")
        AssertEqual(decoded.targets[1].mapName, "Auridon", "Root-inheriting target gets root mapName")
        AssertEqual(decoded.targets[2].mapId, 45, "Secondary target keeps its own mapId")
        AssertEqual(decoded.targets[2].mapZoneId, nil, "Secondary target does not inherit root mapZoneId")
        AssertEqual(decoded.targets[2].mapName, nil, "Secondary target does not inherit root mapName")
        AssertEqual(decoded.targets[2].zoneId, nil, "Secondary target has no 3D zoneId")
        AssertEqual(codec:ComputeQuestSignature(quest), codec:ComputeQuestSignature(decoded), "Signature matches isolated target override")
    end)

    RunTest("Issue #517: UI move triggers one refresh without DRAFT_UPDATED and CanPreviewFlowStep resolves map target once", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        mockState.zoneIdToMapId = { [41] = 7, [103] = 198 }
        mockState.mapIdToName = { [7] = "Stonefalls", [198] = "Riften" }
        mockState.zoneIdToName = {}
        mockState.mapId = 999
        mockState.zoneId = 0
        mockState.mapName = "Other"

        local repo = RPQuest.QuestRepository
        repo:Initialize({})
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenCreateEditor()
        repo:AddDraftDialogue("Npc One", 41, "Resp A", "Clue A", false)
        repo:AddDraftDialogue("Npc Two", 103, "Resp B", "Clue B", false)
        tab:SelectEditorTab("flow")
        tab:RefreshEditorPane()

        local origRefreshEditor = tab.RefreshEditorPane
        local refreshCalls = 0
        tab.RefreshEditorPane = function(self, ...)
            refreshCalls = refreshCalls + 1
            return origRefreshEditor(self, ...)
        end
        local draftUpdatedCount = 0
        repo:RegisterListener(function(eventType)
            if eventType == "DRAFT_UPDATED" then
                draftUpdatedCount = draftUpdatedCount + 1
            end
        end)

        tab.flowRows[2]:FireHandler("OnClicked")
        AssertEqual(tab.selectedFlowIndex, 2, "Row 2 selected before moving")
        refreshCalls = 0
        draftUpdatedCount = 0
        tab.btnMoveFlowUp:FireHandler("OnClicked")
        AssertEqual(tab.selectedFlowIndex, 1, "Moved step selection follows new index")
        AssertEqual(draftUpdatedCount, 0, "Silent move emits no DRAFT_UPDATED")
        AssertEqual(refreshCalls, 1, "UI move refreshes editor pane exactly once")

        local worldMapArea = RPQuest.WorldMapArea
        local origResolve = worldMapArea.ResolveQuestMapTarget
        local origHasMapLocation = worldMapArea.HasMapLocation
        local resolveCalls = 0
        local hasMapLocationCalls = 0
        worldMapArea.ResolveQuestMapTarget = function(self, quest, options)
            resolveCalls = resolveCalls + 1
            return origResolve(self, quest, options)
        end
        worldMapArea.HasMapLocation = function(self, quest, options)
            hasMapLocationCalls = hasMapLocationCalls + 1
            return origHasMapLocation(self, quest, options)
        end

        local draft = repo:GetDraft()
        AssertEqual(RPQuest.JournalEditorPane.CanPreviewFlowStep(tab, draft, 1), true, "Located selected step can preview")
        AssertEqual(resolveCalls, 1, "CanPreviewFlowStep resolves map target once")
        AssertEqual(hasMapLocationCalls, 0, "CanPreviewFlowStep does not call HasMapLocation")

        repo:AddDraftDialogue("Lost Npc", 0, "Resp C", "Clue C", false)
        draft = repo:GetDraft()
        resolveCalls = 0
        hasMapLocationCalls = 0
        AssertEqual(RPQuest.JournalEditorPane.CanPreviewFlowStep(tab, draft, 3), false, "Unlocated selected step cannot preview")
        AssertEqual(resolveCalls, 1, "Unlocated preview check still resolves once")
        AssertEqual(hasMapLocationCalls, 0, "Unlocated preview check does not call HasMapLocation")

        worldMapArea.ResolveQuestMapTarget = origResolve
        worldMapArea.HasMapLocation = origHasMapLocation
        tab.RefreshEditorPane = origRefreshEditor
        repo:Initialize({})
    end)
end
