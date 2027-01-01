-- Ref: docs/adr/0029-modo-rp-e-inmersion-preferencias-locales.md
RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.ImmersionManager = {}
local ImmersionManager = Addon.ImmersionManager

local EVENT_LISTENER_NAME = "RPQuest_ImmersionManager"

local RETICLE_FRAME_FIELDS = {
    { key = "frame", preferHide = false },
    { key = "nameLabel", preferHide = false },
    { key = "healthBar", preferHide = true },
    { key = "levelLabel", preferHide = false },
}
local RETICLE_FRAME_HOOK_METHODS = {
    "UpdateName",
    "RefreshControls",
    "SetHidden",
}
local RETICLE_HOOK_METHODS = {
    "TryHandlingInteraction",
    "TryHandlingQuestInteraction",
    "UpdateInteractText",
}

local hookedReticleFrame = nil
local hookedReticleFrameMethods = {}
local hookedReticle = nil
local hookedReticleMethods = {}
local hookedReticleContext = nil
local reticleContextOrigSetText = {}
local reticleContextStates = {}
local dialogTitleOrigSetText = {}
local dialogTitleSnapshots = {}
local hookedResetOwners = {}

local function SetIngameGuiHidden(hidden)
    local reason = Addon.Constants.IMMERSION.RP_MODE_HIDDEN_REASON
    local isHidden = (hidden == true)
    for _, fragmentName in ipairs(Addon.Constants.IMMERSION.RP_MODE_HUD_FRAGMENTS) do
        local fragment = _G[fragmentName]
        if fragment and fragment.SetHiddenForReason then
            fragment:SetHiddenForReason(reason, isHidden)
        end
    end
end

local function SetControlHidden(control, hidden, preferHide)
    if not control then return end
    if preferHide and control.Hide then
        control:Hide(hidden)
    elseif control.SetHidden then
        control:SetHidden(hidden)
    elseif control.Hide then
        control:Hide(hidden)
    end
end

local function IsControlHidden(control)
    if not control then return nil end
    if control.IsHidden then
        return control:IsHidden() == true
    end
    return nil
end

local function OverrideControlSetText(control, wrapper)
    control.SetText = wrapper
end

local function GetDialogTitleOwners()
    return { INTERACTION, INTERACT_WINDOW, GAMEPAD_INTERACTION, GAMEPAD_INTERACT_WINDOW }
end

local function AddUniqueControl(controls, seen, control)
    if not control or seen[control] then return end
    seen[control] = true
    table.insert(controls, control)
end

local function ResolveDialogTitleControls()
    local controls = {}
    local seen = {}
    for _, owner in ipairs(GetDialogTitleOwners()) do
        if owner then
            AddUniqueControl(controls, seen, owner.titleControl)
            AddUniqueControl(controls, seen, owner.TargetAreaTitle)
            AddUniqueControl(controls, seen, owner.Title)
            if type(owner.GetNamedChild) == "function" then
                AddUniqueControl(controls, seen, owner:GetNamedChild("TargetAreaTitle"))
                AddUniqueControl(controls, seen, owner:GetNamedChild("Title"))
                local targetArea = owner:GetNamedChild("TargetArea")
                if targetArea and type(targetArea.GetNamedChild) == "function" then
                    AddUniqueControl(controls, seen, targetArea:GetNamedChild("Title"))
                end
            end
        end
    end
    return controls
end

local function SetReticleContextSuppressed(context, restoreText, updateExisting)
    local state = reticleContextStates[context]
    if state and state.suppressed then
        if updateExisting and type(restoreText) == "string" then
            state.restoreText = restoreText
        end
        return
    end
    reticleContextStates[context] = {
        suppressed = true,
        restoreText = restoreText or "",
    }
end

local function HasSuppressedReticleContext(context)
    local state = context and reticleContextStates[context]
    return state ~= nil and state.suppressed == true
end

function ImmersionManager:Initialize()
    self._guiHiddenApplied = false
    self._rpModeEnabled = (Addon.QuestRepository:GetSetting("rpModeEnabled") == true)
    self._hideNpcIdentity = (Addon.QuestRepository:GetSetting("hideNpcIdentity") == true)
    if not self._eventsRegistered then
        self._logoutHandler = self._logoutHandler or function()
            self:OnSessionEnded()
        end
        self._deactivatedHandler = self._deactivatedHandler or function()
            self:OnPlayerDeactivated()
        end
        self._activatedHandler = self._activatedHandler or function()
            self:OnPlayerActivated()
        end
        self._reticleTargetHandler = self._reticleTargetHandler or function()
            self:RefreshReticleFrame()
            self:RefreshReticleContext()
        end
        self._chatterBeginHandler = self._chatterBeginHandler or function()
            self:EnsureDialogTitleHooks()
            self:RefreshDialogTitle()
        end
        EVENT_MANAGER:RegisterForEvent(EVENT_LISTENER_NAME, EVENT_LOGOUT_DEFERRED, self._logoutHandler)
        EVENT_MANAGER:RegisterForEvent(EVENT_LISTENER_NAME, EVENT_PLAYER_DEACTIVATED, self._deactivatedHandler)
        EVENT_MANAGER:RegisterForEvent(EVENT_LISTENER_NAME, EVENT_PLAYER_ACTIVATED, self._activatedHandler)
        EVENT_MANAGER:RegisterForEvent(EVENT_LISTENER_NAME, EVENT_RETICLE_TARGET_CHANGED, self._reticleTargetHandler)
        EVENT_MANAGER:RegisterForEvent(EVENT_LISTENER_NAME, EVENT_CHATTER_BEGIN, self._chatterBeginHandler)
        self._eventsRegistered = true
    end
    self:EnsureNpcIdentityHooks()
    if self._rpModeEnabled then
        self:ApplyRpMode()
    else
        self:RestoreGuiHidden()
    end
    if self._hideNpcIdentity then
        self:ApplyNpcIdentity()
    else
        self:RestoreNpcIdentity()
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

function ImmersionManager:IsHideNpcIdentityEnabled()
    return self._hideNpcIdentity == true
end

function ImmersionManager:IsReticleOverNpc()
    if not DoesUnitExist("reticleover") then
        return false
    end
    return not IsUnitPlayer("reticleover")
end

function ImmersionManager:IsInteractNpc()
    if not DoesUnitExist("interact") then
        return false
    end
    return not IsUnitPlayer("interact")
end

function ImmersionManager:ShouldHideReticleContext()
    return self._hideNpcIdentity == true and self:IsReticleOverNpc()
end

function ImmersionManager:ShouldHideInteractTitle()
    return self._hideNpcIdentity == true and self:IsInteractNpc()
end

function ImmersionManager:ApplyNameplateHidden()
    local existing = self._nameplateSnapshot
        or (Addon.QuestRepository and Addon.QuestRepository:GetSetting("nameplateSnapshot"))
    local snapshot = existing
    if not snapshot then
        snapshot = {}
        for _, settingId in ipairs(Addon.Constants.IMMERSION.NAMEPLATE_TYPES) do
            snapshot[settingId] = GetSetting(SETTING_TYPE_NAMEPLATES, settingId)
        end
        Addon.QuestRepository:SetSetting("nameplateSnapshot", snapshot)
    end
    self._nameplateSnapshot = snapshot
    local neverValue = tostring(NAMEPLATE_CHOICE_NEVER)
    for _, settingId in ipairs(Addon.Constants.IMMERSION.NAMEPLATE_TYPES) do
        SetSetting(SETTING_TYPE_NAMEPLATES, settingId, neverValue)
    end
end

function ImmersionManager:RestoreNameplates()
    local snapshot = self._nameplateSnapshot
        or (Addon.QuestRepository and Addon.QuestRepository:GetSetting("nameplateSnapshot"))
    if not snapshot then return end
    self._nameplateSnapshot = nil
    Addon.QuestRepository:SetSetting("nameplateSnapshot", nil)
    for _, settingId in ipairs(Addon.Constants.IMMERSION.NAMEPLATE_TYPES) do
        if snapshot[settingId] ~= nil then
            SetSetting(SETTING_TYPE_NAMEPLATES, settingId, tostring(snapshot[settingId]))
        end
    end
end

function ImmersionManager:ApplyReticleFrameHidden(frame)
    if not self._reticleFrameSnapshot then
        local snapshot = {}
        for _, entry in ipairs(RETICLE_FRAME_FIELDS) do
            local control = frame[entry.key]
            if control then
                snapshot[entry.key] = {
                    control = control,
                    preferHide = entry.preferHide,
                }
            end
        end
        self._reticleFrameSnapshot = snapshot
    end
    for _, entry in pairs(self._reticleFrameSnapshot) do
        SetControlHidden(entry.control, true, entry.preferHide)
    end
end

function ImmersionManager:RestoreReticleFrame()
    local snapshot = self._reticleFrameSnapshot
    if not snapshot then return end
    self._reticleFrameSnapshot = nil
    local hasTarget = DoesUnitExist("reticleover") == true
    for key, entry in pairs(snapshot) do
        local hidden = (key == "frame") and (not hasTarget) or false
        SetControlHidden(entry.control, hidden, entry.preferHide)
    end
    local frame = UNIT_FRAMES and UNIT_FRAMES:GetFrame("reticleover")
    if hasTarget and frame and type(frame.RefreshControls) == "function" then
        frame:RefreshControls()
    end
end

function ImmersionManager:RefreshReticleFrame()
    if not self._hideNpcIdentity then
        self:RestoreReticleFrame()
        return
    end
    local frame = UNIT_FRAMES:GetFrame("reticleover")
    if not frame then
        self:RestoreReticleFrame()
        return
    end
    if self:IsReticleOverNpc() then
        self:ApplyReticleFrameHidden(frame)
    else
        self:RestoreReticleFrame()
    end
end

function ImmersionManager:RestoreReticleContextControl(context)
    if not context then return end
    local state = reticleContextStates[context]
    if not state or not state.suppressed then return end
    reticleContextStates[context] = nil
    local restoreText = state.restoreText or ""
    local origSetText = reticleContextOrigSetText[context]
    if type(origSetText) == "function" then
        origSetText(context, restoreText)
    elseif context.SetText then
        context:SetText(restoreText)
    end
    if context.SetHidden then
        context:SetHidden(false)
    end
end

function ImmersionManager:RefreshReticleContext()
    local reticle = RETICLE
    if not reticle then return end
    local context = reticle.interactContext
    if not context then return end
    if self:ShouldHideReticleContext() then
        local currentText = context.GetText and context:GetText() or ""
        SetReticleContextSuppressed(context, currentText)
        local origSetText = reticleContextOrigSetText[context]
        if type(origSetText) == "function" then
            origSetText(context, "")
        elseif context.SetText then
            context:SetText("")
        end
        if context.SetHidden then
            context:SetHidden(true)
        end
    else
        self:RestoreReticleContextControl(context)
    end
end

function ImmersionManager:CaptureDialogTitleSnapshot(control, nextText)
    local snapshot = dialogTitleSnapshots[control]
    if not snapshot then
        snapshot = {
            hidden = (IsControlHidden(control) == true),
            text = control.GetText and control:GetText() or "",
        }
        dialogTitleSnapshots[control] = snapshot
    end
    if type(nextText) == "string" then
        snapshot.text = nextText
    end
end

function ImmersionManager:RestoreDialogTitleSnapshot(control)
    local snapshot = dialogTitleSnapshots[control]
    if not snapshot then return end
    dialogTitleSnapshots[control] = nil
    local origSetText = dialogTitleOrigSetText[control]
    if type(origSetText) == "function" then
        origSetText(control, snapshot.text)
    elseif control.SetText then
        control:SetText(snapshot.text)
    end
    if control.SetHidden then
        control:SetHidden(snapshot.hidden == true)
    end
end

function ImmersionManager:RefreshDialogTitle()
    local controls = ResolveDialogTitleControls()
    for _, control in ipairs(controls) do
        if self:ShouldHideInteractTitle() then
            self:CaptureDialogTitleSnapshot(control, nil)
            local origSetText = dialogTitleOrigSetText[control]
            if type(origSetText) == "function" then
                origSetText(control, "")
            elseif control.SetText then
                control:SetText("")
            end
            if control.SetHidden then
                control:SetHidden(true)
            end
        else
            self:RestoreDialogTitleSnapshot(control)
        end
    end
end

function ImmersionManager:EnsureReticleHooks()
    local reticle = RETICLE
    if not reticle then return end
    if hookedReticle ~= reticle then
        hookedReticle = reticle
        hookedReticleMethods = {}
    end
    for _, methodName in ipairs(RETICLE_HOOK_METHODS) do
        if type(reticle[methodName]) == "function" and not hookedReticleMethods[methodName] then
            hookedReticleMethods[methodName] = true
            ZO_PostHook(reticle, methodName, function()
                ImmersionManager:RefreshReticleContext()
            end)
        end
    end
    local context = reticle.interactContext
    if not context or hookedReticleContext == context then return end
    local origSetText = context.SetText
    if type(origSetText) ~= "function" then return end
    hookedReticleContext = context
    reticleContextOrigSetText[context] = origSetText
    OverrideControlSetText(context, function(ctrl, text)
        if ImmersionManager:ShouldHideReticleContext() then
            SetReticleContextSuppressed(ctrl, text, true)
            origSetText(ctrl, "")
            if ctrl.SetHidden then
                ctrl:SetHidden(true)
            end
            return
        end
        local state = reticleContextStates[ctrl]
        if state and state.suppressed then
            reticleContextStates[ctrl] = nil
            if ctrl.SetHidden then
                ctrl:SetHidden(false)
            end
        end
        origSetText(ctrl, text)
    end)
end

function ImmersionManager:EnsureDialogTitleHooks()
    for _, control in ipairs(ResolveDialogTitleControls()) do
        if not dialogTitleOrigSetText[control] then
            local origSetText = control.SetText
            if type(origSetText) == "function" then
                dialogTitleOrigSetText[control] = origSetText
                OverrideControlSetText(control, function(ctrl, text)
                    if ImmersionManager:ShouldHideInteractTitle() then
                        ImmersionManager:CaptureDialogTitleSnapshot(ctrl, text)
                        origSetText(ctrl, "")
                        if ctrl.SetHidden then
                            ctrl:SetHidden(true)
                        end
                        return
                    end
                    if dialogTitleSnapshots[ctrl] then
                        ImmersionManager:RestoreDialogTitleSnapshot(ctrl)
                    end
                    origSetText(ctrl, text)
                end)
            end
        end
    end
    for _, owner in ipairs(GetDialogTitleOwners()) do
        if owner and type(owner.ResetInteraction) == "function" and not hookedResetOwners[owner] then
            hookedResetOwners[owner] = true
            ZO_PostHook(owner, "ResetInteraction", function()
                ImmersionManager:RefreshDialogTitle()
            end)
        end
    end
end

function ImmersionManager:EnsureReticleFrameHooks()
    local frame = UNIT_FRAMES and UNIT_FRAMES:GetFrame("reticleover")
    if not frame then return end
    if hookedReticleFrame ~= frame then
        hookedReticleFrame = frame
        hookedReticleFrameMethods = {}
    end
    for _, methodName in ipairs(RETICLE_FRAME_HOOK_METHODS) do
        if type(frame[methodName]) == "function" and not hookedReticleFrameMethods[methodName] then
            hookedReticleFrameMethods[methodName] = true
            ZO_PostHook(frame, methodName, function()
                if ImmersionManager._hideNpcIdentity and ImmersionManager:IsReticleOverNpc() then
                    ImmersionManager:ApplyReticleFrameHidden(frame)
                end
            end)
        end
    end
end

function ImmersionManager:EnsureNpcIdentityHooks()
    self:EnsureReticleFrameHooks()
    self:EnsureReticleHooks()
    self:EnsureDialogTitleHooks()
end

function ImmersionManager:ApplyNpcIdentity()
    self:EnsureNpcIdentityHooks()
    self:ApplyNameplateHidden()
    self:RefreshReticleFrame()
    self:RefreshReticleContext()
    self:RefreshDialogTitle()
end

function ImmersionManager:RestoreNpcIdentity()
    self:RestoreNameplates()
    self:RestoreReticleFrame()
    local reticle = RETICLE
    if reticle and reticle.interactContext then
        self:RestoreReticleContextControl(reticle.interactContext)
    end
    for _, control in ipairs(ResolveDialogTitleControls()) do
        self:RestoreDialogTitleSnapshot(control)
    end
end

function ImmersionManager:HasNpcIdentityOverlays()
    if self._nameplateSnapshot or self._reticleFrameSnapshot then
        return true
    end
    local reticle = RETICLE
    if reticle and reticle.interactContext and HasSuppressedReticleContext(reticle.interactContext) then
        return true
    end
    for _, control in ipairs(ResolveDialogTitleControls()) do
        if dialogTitleSnapshots[control] then
            return true
        end
    end
    return false
end

function ImmersionManager:SetHideNpcIdentityEnabled(enabled)
    local nextEnabled = (enabled == true)
    self._hideNpcIdentity = nextEnabled
    Addon.QuestRepository:SetSetting("hideNpcIdentity", nextEnabled)
    if nextEnabled then
        self:ApplyNpcIdentity()
    else
        self:RestoreNpcIdentity()
    end
    return nextEnabled
end

function ImmersionManager:OnActiveQuestEnded()
    local hadRpMode = self._rpModeEnabled or self._guiHiddenApplied
    local hadNpcIdentity = self._hideNpcIdentity or self:HasNpcIdentityOverlays()
    if not hadRpMode and not hadNpcIdentity then
        return false
    end
    if hadRpMode then
        self:SetRpModeEnabled(false)
    end
    if hadNpcIdentity then
        self:SetHideNpcIdentityEnabled(false)
    end
    return false
end

function ImmersionManager:OnPlayerDeactivated()
    self:RestoreGuiHidden()
    self:RestoreNpcIdentity()
end

function ImmersionManager:OnPlayerActivated()
    if self._rpModeEnabled then
        self:ApplyRpMode()
    end
    if self._hideNpcIdentity then
        self:ApplyNpcIdentity()
    end
end

function ImmersionManager:OnSessionEnded()
    self._rpModeEnabled = false
    Addon.QuestRepository:SetSetting("rpModeEnabled", false)
    self:RestoreGuiHidden()
    self._hideNpcIdentity = false
    Addon.QuestRepository:SetSetting("hideNpcIdentity", false)
    self:RestoreNpcIdentity()
end
