-- Ref: docs/adr/0006-puntos-de-descubrimiento-ocultos.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.DiscoveryTracker = {}
local DiscoveryTracker = Addon.DiscoveryTracker

local UPDATE_NAME = "RPQuest_DiscoveryTracker_Update"
local LISTENER_ACTIVATED = "RPQuest_DiscoveryTracker_PlayerActivated"
local LISTENER_ZONE = "RPQuest_DiscoveryTracker_ZoneChanged"

function DiscoveryTracker:Initialize()
    if self.isInitialized then return end

    Addon.QuestRepository:RegisterListener(function()
        self:UpdatePollingState()
    end)

    EVENT_MANAGER:RegisterForEvent(LISTENER_ACTIVATED, EVENT_PLAYER_ACTIVATED, function()
        self:UpdatePollingState()
    end)
    EVENT_MANAGER:RegisterForEvent(LISTENER_ZONE, EVENT_ZONE_CHANGED, function()
        self:UpdatePollingState()
    end)

    self.isInitialized = true
    self:UpdatePollingState()
end

function DiscoveryTracker:UpdatePollingState()
    local activeQuest = Addon.QuestRepository:GetActiveQuest()
    local shouldPoll = Addon.QuestRepository:HasPendingDiscoveries(activeQuest)
    self._isPolling = self._isPolling or false

    if shouldPoll and not self._isPolling then
        local interval = Addon.Constants.DISCOVERY_POLL_INTERVAL_MS or 750
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, interval, function()
            self:OnUpdateTick()
        end)
        self._isPolling = true
    elseif not shouldPoll and self._isPolling then
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
        self._isPolling = false
    end
end

function DiscoveryTracker:OnUpdateTick()
    if not self._isPolling then return end
    local activeQuest = Addon.QuestRepository:GetActiveQuest()
    if not Addon.QuestRepository:HasPendingDiscoveries(activeQuest) then
        self:UpdatePollingState()
        return
    end
    local zoneId, worldX, worldY, worldZ = GetUnitWorldPosition("player")
    if zoneId and zoneId ~= 0 and worldX and worldZ then
        self:EvaluatePlayerPosition(zoneId, worldX, worldY or 0, worldZ, activeQuest)
    end
    if not activeQuest.completed and not activeQuest.failed and Addon.CoopTracker then
        local coopPositions = Addon.CoopTracker:GetInRangeCoopPositions(activeQuest)
        for _, pos in ipairs(coopPositions) do
            if activeQuest.completed or activeQuest.failed then
                break
            end
            self:EvaluatePlayerPosition(pos.zoneId, pos.worldX, pos.worldY or 0, pos.worldZ, activeQuest)
        end
    end
end

function DiscoveryTracker:EvaluatePlayerPosition(zoneId, worldX, _worldY, worldZ, preloadedQuest)
    local activeQuest = preloadedQuest or Addon.QuestRepository:GetActiveQuest()
    if not preloadedQuest and not Addon.QuestRepository:HasPendingDiscoveries(activeQuest) then
        self:UpdatePollingState()
        return false
    end
    if not activeQuest or activeQuest.completed or activeQuest.failed then
        return false
    end

    local defaultRadius = Addon.Constants.DISCOVERY_RADIUS.MEDIUM
    local traceDefaultRadius = Addon.Constants.DISCOVERY_RADIUS.TINY or defaultRadius
    local isSequential = (activeQuest.sequentialDiscoveries == true)
    local triggeredAny = false
    if type(activeQuest.discoveries) == "table" then
        for idx, point in ipairs(activeQuest.discoveries) do
            if not point.discovered then
                if isSequential and idx > 1 and not (activeQuest.discoveries[idx - 1] and activeQuest.discoveries[idx - 1].discovered == true) then
                    break
                end
                if point.worldX and point.worldZ then
                    local zoneMatches = (point.zoneId == 0) or (zoneId == 0) or (point.zoneId == zoneId)
                    if zoneMatches then
                        local dx = worldX - point.worldX
                        local dz = worldZ - point.worldZ
                        local radius = point.radius or defaultRadius
                        if ((dx * dx) + (dz * dz)) <= (radius * radius) then
                            local ok, quest, isCompleted, triggeredPoint, questFailed, failReason = Addon.QuestRepository:MarkDiscoveryTriggered(activeQuest.id, idx)
                            if ok and triggeredPoint then
                                triggeredAny = true
                                Addon.Announcements:AnnounceDiscovery(quest, triggeredPoint)
                                if questFailed then
                                    Addon.Announcements:AnnounceQuestFailed(quest, nil, failReason)
                                    break
                                elseif isCompleted then
                                    Addon.Announcements:AnnounceQuestCompleted(quest)
                                    break
                                end
                            end
                        end
                    end
                end
                if isSequential then
                    break
                end
            end
        end
    end

    if not activeQuest.completed and not activeQuest.failed and type(activeQuest.dialogues) == "table" then
        for dlgIdx, dlg in ipairs(activeQuest.dialogues) do
            if type(dlg) == "table"
                and dlg.vampireAltEnabled == true
                and dlg.vampireTraceActive == true
                and not dlg.executed
                and type(dlg.vampireAltPoint) == "table" then
                local pt = dlg.vampireAltPoint
                if pt.worldX and pt.worldZ then
                    local ptZone = tonumber(pt.zoneId) or 0
                    local zoneMatches = (ptZone == 0) or (zoneId == 0) or (ptZone == zoneId)
                    if zoneMatches then
                        local dx = worldX - pt.worldX
                        local dz = worldZ - pt.worldZ
                        local radius = pt.radius or traceDefaultRadius
                        if ((dx * dx) + (dz * dz)) <= (radius * radius) then
                            local ok, quest, isCompleted, triggeredDlg, questFailed, failReason = Addon.QuestRepository:MarkDialogueTriggered(
                                activeQuest.id,
                                dlgIdx,
                                { viaVampireAlt = true, viaVampireTrace = true }
                            )
                            if ok and quest then
                                triggeredAny = true
                                if questFailed then
                                    Addon.Announcements:AnnounceQuestFailed(quest, nil, failReason)
                                    break
                                elseif isCompleted then
                                    Addon.Announcements:AnnounceQuestCompleted(quest)
                                else
                                    Addon.Announcements:AnnounceDialogueProgress(quest, triggeredDlg)
                                end
                                if not questFailed and triggeredDlg and Addon.Announcements.ShowDialogueVampireParchment then
                                    Addon.Announcements:ShowDialogueVampireParchment(quest, triggeredDlg, { autoOpen = true })
                                end
                                if isCompleted then
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if triggeredAny then
        self:UpdatePollingState()
    end
    return triggeredAny
end
