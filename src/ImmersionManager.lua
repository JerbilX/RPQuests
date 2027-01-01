-- Ref: docs/adr/0029-modo-rp-e-inmersion-preferencias-locales.md
RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.ImmersionManager = {}
local ImmersionManager = Addon.ImmersionManager

local EVENT_LISTENER_NAME = "RPQuest_ImmersionManager"

local function SetIngameGuiHidden(hidden)
    local usage = Addon.Constants.IMMERSION.GUI_HIDDEN_USAGE
    SetGuiHidden(usage, hidden == true)
end

function ImmersionManager:Initialize()
    self._guiHiddenApplied = false
    self._rpModeEnabled = (Addon.QuestRepository:GetSetting("rpModeEnabled") == true)
    if not self._eventsRegistered then
        self._logoutHandler = self._logoutHandler or function()
            self:OnSessionEnded()
        end
        EVENT_MANAGER:RegisterForEvent(EVENT_LISTENER_NAME, EVENT_LOGOUT_DEFERRED, self._logoutHandler)
        EVENT_MANAGER:RegisterForEvent(EVENT_LISTENER_NAME, EVENT_PLAYER_DEACTIVATED, self._logoutHandler)
        self._eventsRegistered = true
    end
    if self._rpModeEnabled then
        self:ApplyRpMode()
    else
        self:RestoreGuiHidden()
    end
end

function ImmersionManager:IsRpModeEnabled()
    return self._rpModeEnabled == true
end

function ImmersionManager:ApplyRpMode()
    if not self._guiHiddenApplied then
        SetIngameGuiHidden(true)
        self._guiHiddenApplied = true
    end
end

function ImmersionManager:RestoreGuiHidden()
    SetIngameGuiHidden(false)
    self._guiHiddenApplied = false
end

function ImmersionManager:SetRpModeEnabled(enabled)
    local nextEnabled = (enabled == true)
    self._rpModeEnabled = nextEnabled
    Addon.QuestRepository:SetSetting("rpModeEnabled", nextEnabled)
    if nextEnabled then
        self:ApplyRpMode()
    else
        self:RestoreGuiHidden()
    end
    return nextEnabled
end

function ImmersionManager:ToggleRpMode()
    return self:SetRpModeEnabled(not self:IsRpModeEnabled())
end

function ImmersionManager:OnActiveQuestEnded()
    if not self._rpModeEnabled and not self._guiHiddenApplied then
        return false
    end
    return self:SetRpModeEnabled(false)
end

function ImmersionManager:OnSessionEnded()
    self._rpModeEnabled = false
    Addon.QuestRepository:SetSetting("rpModeEnabled", false)
    self:RestoreGuiHidden()
end
