-- ============================================================================
-- RPQuest Unit Test Runner (tests/run.lua)
-- Concise output (<50 lines on success), zero table dumps on failure.
-- ============================================================================

dofile("tests/mocks/eso_ui_mock.lua")

-- Extend EsoUI mock with APIs required by RPQuest
local mockState = {
    language = "es",
    mapId = 32,
    zoneId = 381,
    mapName = "Auridon",
    playerX = 0.4200,
    playerY = 0.6100,
    worldX = 10000,
    worldY = 500,
    worldZ = 20000,
    reticleExists = true,
    reticleName = "Capitán Pirata^m",
    reticleIsPlayer = false,
    reticleIsSelf = false,
    reticleIsDead = false,
    reticleAttackable = true,
    reticleReaction = 2,
    alerts = {},
    csaMessages = {},
    chatMessages = {},
    soundsPlayed = {},
    isGrouped = false,
    shiftKeyDown = false,
    scrollInViewFn = nil,
    scrollCalls = {},
    guiHidden = false,
    guiHiddenCalls = {},
    hudFragmentReasons = {},
}

_G.RPQuestTestState = mockState

COMPASS_FRAME_FRAGMENT = {
    SetHiddenForReason = function(_self, reason, hidden)
        mockState.hudFragmentReasons[reason] = hidden == true
        mockState.guiHidden = hidden == true
        table.insert(mockState.guiHiddenCalls, { usage = reason, hidden = hidden == true })
    end,
}

UNIT_REACTION_HOSTILE = 1
UNIT_REACTION_NEUTRAL = 2
UNIT_REACTION_FRIENDLY = 3
UNIT_REACTION_NPC_ALLY = 4
UNIT_REACTION_PLAYER_ALLY = 5
UNIT_REACTION_COMPANION = 6

COMBAT_UNIT_TYPE_NONE = 0
COMBAT_UNIT_TYPE_PLAYER = 1
COMBAT_UNIT_TYPE_PLAYER_PET = 2
COMBAT_UNIT_TYPE_GROUP = 3
COMBAT_UNIT_TYPE_OTHER = 4
COMBAT_UNIT_TYPE_PLAYER_COMPANION = 5
ACTION_RESULT_DIED = 2260
ACTION_RESULT_DIED_XP = 2262
REGISTER_FILTER_COMBAT_RESULT = 2
REGISTER_FILTER_IS_ERROR = 5
EVENT_COMBAT_EVENT = 131103
EVENT_DUEL_FINISHED = 131104
EVENT_SYNERGY_ABILITY_CHANGED = 131105
DUEL_RESULT_FORFEIT = 0
DUEL_RESULT_WON = 1
EVENT_LOGOUT_DEFERRED = 131070
EVENT_PLAYER_DEACTIVATED = 131071
EVENT_ZONE_CHANGED = 131072
EVENT_GAMEPAD_PREFERRED_MODE_CHANGED = 131073
EVENT_SCREEN_RESIZED = 131074
EVENT_JUSTICE_BOUNTY_PAYOFF_AMOUNT_UPDATED = 131200
EVENT_MAIL_OPEN_MAILBOX = 131300
EVENT_MAIL_CLOSE_MAILBOX = 131301
EVENT_MAIL_SEND_SUCCESS = 131302
EVENT_MAIL_SEND_FAILED = 131303
EVENT_MAIL_INBOX_UPDATE = 131304
EVENT_MAIL_READABLE = 131305
EVENT_MAIL_REMOVED = 131306
MAIL_SEND_RESULT_CANCELED = 1
MAIL_SEND_RESULT_CANT_SEND_TO_SELF = 2
MAIL_SEND_RESULT_MAILBOX_NOT_OPEN = 11
MAIL_SEND_RESULT_RECIPIENT_NOT_FOUND = 15
GetDisplayName = GetDisplayName or function() return mockState.displayName or "@TestPlayer" end
GetWorldName = GetWorldName or function() return "NA Megaserver" end
EVENT_CHATTER_BEGIN = 131400
EVENT_CHATTER_END = 131402
EVENT_CLIENT_INTERACT_RESULT = 131401
CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE = 1
CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE = 2
CLIENT_INTERACT_RESULT_GENERIC_ERROR = 3
STATUS_EFFECT_TYPE_MESMERIZE = 12
EVENT_GROUP_UPDATE = 131500
EVENT_GROUP_MEMBER_LEFT = 131501
EVENT_GROUP_MEMBER_CONNECTED_STATUS = 131502
MODIFY_TEXT_TYPE_UPPERCASE = 1
SI_NOTIFYTEXT_QUEST_ACCEPT = SI_NOTIFYTEXT_QUEST_ACCEPT or "Quest Accepted: <<1>>"
UI_ALERT_CATEGORY_ALERT = 0
UI_ALERT_CATEGORY_ERROR = 1
CSA_CATEGORY_LARGE_TEXT = 1
CSA_CATEGORY_SMALL_TEXT = 2
CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_ADDED = 9
CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_COMPLETED = 10
CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_CONDITION_COMPLETED = 11
MAPTYPE_WORLD = 1
MAPTYPE_COSMIC = 2
MAPTYPE_ZONE = 3
MAPTYPE_SUBZONE = 4
ANIMATION_ALPHA = 1
ANIMATION_PLAYBACK_PING_PONG = 2
SET_MAP_RESULT_MAP_CHANGED = 1
SET_MAP_RESULT_CURRENT_MAP_UNCHANGED = 2
SET_MAP_RESULT_FAILED = 0
MENU_CATEGORY_MAP = 4
MOUSE_BUTTON_INDEX_LEFT = 1
MOUSE_BUTTON_INDEX_RIGHT = 2
TEXT_ALIGN_RIGHT = 2

ZO_PreHook = function(tbl, fnName, hookFn)
    local orig = tbl[fnName]
    tbl[fnName] = function(...)
        if hookFn(...) then return end
        if orig then return orig(...) end
    end
end

ZO_PostHook = function(tbl, fnName, hookFn)
    local orig = tbl[fnName]
    tbl[fnName] = function(...)
        if orig then orig(...) end
        hookFn(...)
    end
end

SOUNDS.QUEST_ACCEPTED = "Quest_Accept"
SOUNDS.QUEST_COMPLETED = "Quest_Complete"
SOUNDS.QUEST_OBJECTIVE_INCREMENT = "Quest_ObjectivesIncrement"
SOUNDS.QUEST_OBJECTIVE_COMPLETE = "Quest_ObjectivesComplete"
SOUNDS.NOTE_TAKEN = "Note_Taken"
SOUNDS.GENERAL_ALERT_ERROR = "General_Alert_Error"
SOUNDS.DEFAULT_CLICK = "Default_Click"
SOUNDS.EDIT_CLICK = "Edit_Click"
ESO_Dialogs = ESO_Dialogs or {}
ZO_Dialogs_ShowDialog = ZO_Dialogs_ShowDialog or function() end
ZO_Dialogs_IsShowingDialog = ZO_Dialogs_IsShowingDialog or function()
    return mockState.showingDialog == true
end
BOOK_MEDIUM_NONE = BOOK_MEDIUM_NONE or 0
BOOK_MEDIUM_ANIMAL_SKIN = BOOK_MEDIUM_ANIMAL_SKIN or 1
BOOK_MEDIUM_BLOODY_YELLOWED_PAPER = BOOK_MEDIUM_BLOODY_YELLOWED_PAPER or 2
BOOK_MEDIUM_ELVEN_SCROLL = BOOK_MEDIUM_ELVEN_SCROLL or 3
BOOK_MEDIUM_LETTER = BOOK_MEDIUM_LETTER or 4
BOOK_MEDIUM_METAL = BOOK_MEDIUM_METAL or 5
BOOK_MEDIUM_METAL_TABLET = BOOK_MEDIUM_METAL_TABLET or 6
BOOK_MEDIUM_NOTE = BOOK_MEDIUM_NOTE or 7
BOOK_MEDIUM_RUBBING_PAPER = BOOK_MEDIUM_RUBBING_PAPER or 8
BOOK_MEDIUM_SCROLL = BOOK_MEDIUM_SCROLL or 9
BOOK_MEDIUM_STONE_TABLET = BOOK_MEDIUM_STONE_TABLET or 10
BOOK_MEDIUM_YELLOWED_PAPER = BOOK_MEDIUM_YELLOWED_PAPER or 11
GetBookMediumInfo = GetBookMediumInfo or function(_medium)
    return "", 1, 400, 600, 0, 0, 0, "", "", ""
end
LORE_READER = LORE_READER or {
    Show = function(_self, title, body, medium, showTitle)
        mockState.loreReaderCalls = mockState.loreReaderCalls or {}
        table.insert(mockState.loreReaderCalls, {
            title = title,
            body = body,
            medium = medium,
            showTitle = showTitle,
        })
        if SCENE_MANAGER and SCENE_MANAGER.Show then
            local sceneName = SCENE_MANAGER:IsShowing("questJournal") and "loreReaderCustomKeyboard" or "loreReaderDefault"
            SCENE_MANAGER:Show(sceneName)
        end
    end,
}
KEYBIND_STRIP = KEYBIND_STRIP or {
    UpdateKeybindButtonGroup = function() end,
    AddKeybindButtonGroup = function() end,
    RemoveKeybindButtonGroup = function() end,
}
ApplyTemplateToControl = ApplyTemplateToControl or function() end
ZO_QuestJournal = ZO_QuestJournal or CreateControl("ZO_QuestJournal", GuiRoot, CT_TOPLEVELCONTROL)
ZO_Compass = ZO_Compass or CreateControl("ZO_Compass", GuiRoot, CT_CONTROL)
ZO_Compass:SetDimensions(480, 40)

GetCVar = function(name)
    if name == "language.2" then
        return mockState.language or ""
    end
    return ""
end

ZO_CreateStringId = function(id, val)
    _G[id] = val
end

GetString = function(id)
    if type(id) == "string" then
        return _G[id] or id
    end
    return tostring(id)
end

zo_strformat = function(fmt, ...)
    local arg1 = select(1, ...)
    if fmt == "<<C:1>>" and type(arg1) == "string" then
        return arg1
    end
    return tostring(arg1 or fmt)
end

zo_callLater = function()
end

ZO_Alert = function(cat, sound, text)
    table.insert(mockState.alerts, { category = cat, sound = sound, text = text })
end

PlaySound = function(soundId)
    table.insert(mockState.soundsPlayed, soundId)
end

DoesUnitExist = function(tag)
    if tag == "reticleover" then return mockState.reticleExists end
    if tag == "interact" then return mockState.interactExists ~= false end
    return true
end

GetTimeStamp = function()
    return mockState.now or os.time()
end

GetUnitName = function(tag)
    if tag == "reticleover" then return mockState.reticleName or "" end
    if tag == "interact" then return mockState.interactName or "" end
    if type(mockState.groupUnits) == "table" and mockState.groupUnits[tag] then
        return mockState.groupUnits[tag].characterName or tag
    end
    return mockState.playerName or "Jugador"
end

GetNumBuffs = function(tag)
    local buffs = type(mockState.unitBuffs) == "table" and mockState.unitBuffs[tag] or nil
    return type(buffs) == "table" and #buffs or 0
end

GetUnitBuffInfo = function(tag, buffIndex)
    local buffs = type(mockState.unitBuffs) == "table" and mockState.unitBuffs[tag] or nil
    local b = type(buffs) == "table" and buffs[buffIndex] or nil
    if type(b) ~= "table" then
        return "", 0, 0, 0, 0, "", "", 0, 0, 0, 0, false, false
    end
    return b.buffName or "", b.timeStarted or 0, b.timeEnding or 0, b.buffSlot or 0, b.stackCount or 0,
        b.iconFilename or "", b.deprecatedBuffType or "", b.effectType or 0, b.abilityType or 0,
        b.statusEffectType or 0, b.abilityId or 0, b.canClickOff == true, b.castByPlayer == true
end

GetUnitDisplayName = function(tag)
    if tag == "player" then
        return GetDisplayName()
    end
    if type(mockState.groupUnits) == "table" and mockState.groupUnits[tag] then
        return mockState.groupUnits[tag].displayName or ""
    end
    return ""
end

GetGroupSize = function()
    if type(mockState.groupUnitOrder) == "table" then
        return #mockState.groupUnitOrder
    end
    return 0
end

GetGroupUnitTagByIndex = function(index)
    if type(mockState.groupUnitOrder) == "table" then
        return mockState.groupUnitOrder[index]
    end
    return nil
end

IsGroupCompanionUnitTag = function(tag)
    if type(mockState.groupUnits) == "table" and mockState.groupUnits[tag] then
        return mockState.groupUnits[tag].isCompanion == true
    end
    return false
end

IsUnitOnline = function(tag)
    if tag == "player" then return true end
    if type(mockState.groupUnits) == "table" and mockState.groupUnits[tag] then
        if mockState.groupUnits[tag].online ~= nil then
            return mockState.groupUnits[tag].online == true
        end
    end
    return true
end

IsGroupMemberInSameInstanceAsPlayer = function(tag)
    if type(mockState.groupUnits) == "table" and mockState.groupUnits[tag] then
        if mockState.groupUnits[tag].sameInstance ~= nil then
            return mockState.groupUnits[tag].sameInstance == true
        end
    end
    return true
end

GetNumZones = function()
    return mockState.numZones or 4
end

IsZoneCollectibleLocked = function(zoneIndex)
    if type(mockState.lockedZones) == "table" then
        return mockState.lockedZones[zoneIndex] == true
    end
    return false
end

IsESOPlusSubscriber = function()
    return mockState.esoPlus == true
end

GetNumPOIs = function(zoneIndex)
    if type(mockState.poisPerZone) == "table" then
        return mockState.poisPerZone[zoneIndex] or 0
    end
    return mockState.defaultPoisPerZone or 5
end

GetZoneIndex = function(zoneId)
    if type(mockState.zoneIdToIndex) == "table" and mockState.zoneIdToIndex[zoneId] then
        return mockState.zoneIdToIndex[zoneId]
    end
    if type(zoneId) == "number" and zoneId >= 1 and zoneId <= (mockState.numZones or 4) then
        return zoneId
    end
    return nil
end

GetPOIMapInfo = function(zoneIndex, poiIndex)
    local discovered = false
    if type(mockState.discoveredPois) == "table" then
        local z = mockState.discoveredPois[zoneIndex]
        if type(z) == "table" then
            discovered = (z[poiIndex] == true)
        end
    end
    local nx, nz = 0.5, 0.5
    if type(mockState.poiCoords) == "table" then
        local zc = mockState.poiCoords[zoneIndex]
        if type(zc) == "table" and type(zc[poiIndex]) == "table" then
            nx = zc[poiIndex].x or 0.5
            nz = zc[poiIndex].z or 0.5
        end
    end
    return nx, nz, 0, "", true, false, discovered, false
end

ZO_Dialogs_GetEditBoxText = function(dialog)
    return dialog and dialog._editText or ""
end

GetNumCharacters = function()
    return 1
end

GetCharacterInfo = function(index)
    if index == 1 then
        return GetUnitName("player"), 1, 50, 1, 1, 1, "1", 1
    end
    return nil
end

IsUnitPlayer = function(tag)
    if tag == "reticleover" then return mockState.reticleIsPlayer end
    if tag == "interact" then return mockState.interactIsPlayer == true end
    return false
end

AreUnitsEqual = function(unitTagA, unitTagB)
    if (unitTagA == "reticleover" and unitTagB == "player") or (unitTagA == "player" and unitTagB == "reticleover") then
        return mockState.reticleIsSelf == true
    end
    return unitTagA == unitTagB
end

IsUnitDead = function(tag)
    if tag == "reticleover" then return mockState.reticleIsDead end
    return false
end

IsUnitInCombat = function(tag)
    if tag == "player" then return mockState.playerInCombat == true end
    return false
end

IsInteracting = function()
    return mockState.isInteracting == true
end

IsUnitAttackable = function(tag)
    if tag == "reticleover" then return mockState.reticleAttackable end
    return true
end

GetUnitReaction = function(tag)
    if tag == "reticleover" then return mockState.reticleReaction end
    return UNIT_REACTION_HOSTILE
end

GetUnitCaption = function(tag)
    if tag == "reticleover" then return mockState.reticleCaption or "" end
    return ""
end

IsUnitInvulnerableGuard = function(tag)
    if tag == "reticleover" then return mockState.reticleIsInvulnerableGuard == true end
    return false
end

IsUnitJusticeGuard = function(tag)
    if tag == "reticleover" then return mockState.reticleIsJusticeGuard == true end
    return false
end

IsUnitLivestock = function(tag)
    if tag == "reticleover" then return mockState.reticleIsLivestock == true end
    return false
end

GetAbilityIcon = function(abilityId)
    if type(mockState.abilityIcons) == "table" and mockState.abilityIcons[abilityId] then
        return mockState.abilityIcons[abilityId]
    end
    return ""
end

GetCurrentSynergyInfo = function()
    local syn = mockState.currentSynergy
    if type(syn) == "table" and syn.hasSynergy == true then
        return true, syn.name or "", syn.icon or "", syn.prompt or "", syn.priority or 0
    end
    return false, "", "", "", 0
end

GetSynergyInfoAtIndex = function(index)
    local syn = (index == 1) and mockState.currentSynergy or nil
    if type(syn) == "table" and syn.hasSynergy == true then
        return syn.name or "", syn.icon or "", syn.prompt or "", syn.priority or 0, syn.abilityId or 0, syn.canBeUsed ~= false
    end
    return "", "", "", 0, 0, false
end

IsUnitGrouped = function(unitTag)
    return mockState.isGrouped == true
end

HUD_SCENE = ZO_Scene:New("hud", SCENE_MANAGER)
SCENE_MANAGER:AddScene(HUD_SCENE)
HUD_UI_SCENE = ZO_Scene:New("hudui", SCENE_MANAGER)
SCENE_MANAGER:AddScene(HUD_UI_SCENE)
WORLD_MAP_SCENE = ZO_Scene:New("worldMap", SCENE_MANAGER)
SCENE_MANAGER:AddScene(WORLD_MAP_SCENE)

SetMapToPlayerLocation = function()
    return SET_MAP_RESULT_CURRENT_MAP_UNCHANGED
end

DoesCurrentMapMatchMapForPlayerLocation = function()
    return true
end

SetMapToMapId = function(mapId)
    mockState.mapId = mapId
    return SET_MAP_RESULT_MAP_CHANGED
end

WORLD_MAP_MANAGER = WORLD_MAP_MANAGER or {
    SetMapById = function(self, mapId)
        SetMapToMapId(mapId)
    end,
}

ZO_MapPin = ZO_MapPin or {
    ASSISTED_PIN_TYPES = {},
    PulseAnimation = {
        texture = "EsoUI/Art/MapPins/UI-WorldMapPinHighlight.dds",
        duration = 6,
        type = 1,
    },
}
ZO_WorldMapPins_Manager = ZO_WorldMapPins_Manager or {
    IsCurrentMapGlobal = function() return false end,
}
ZO_WorldMap_IsNormalizedPointInsideMapBounds = ZO_WorldMap_IsNormalizedPointInsideMapBounds or function(x, y)
    return type(x) == "number" and type(y) == "number" and x > 0 and x < 1 and y > 0 and y < 1
end
GetNormalizedWorldPosition = GetNormalizedWorldPosition or function(zoneId, worldX, worldY, worldZ)
    if mockState.projectedPositions and mockState.projectedPositions[mockState.mapId] then
        local pos = mockState.projectedPositions[mockState.mapId]
        return pos.x, pos.y
    end
    return nil, nil
end
CALLBACK_MANAGER = CALLBACK_MANAGER or {
    RegisterCallback = function() end,
    FireCallbacks = function() end,
}
IsInGamepadPreferredMode = IsInGamepadPreferredMode or function() return false end
EVENT_MANAGER.AddFilterForEvent = EVENT_MANAGER.AddFilterForEvent or function() end
MAIN_MENU_KEYBOARD.ShowCategory = MAIN_MENU_KEYBOARD.ShowCategory or function(self, category)
    if category == MENU_CATEGORY_MAP then
        SCENE_MANAGER:Show("worldMap")
    end
end
INTERFACE_COLOR_TYPE_GENERAL = INTERFACE_COLOR_TYPE_GENERAL or 1
INTERFACE_GENERAL_COLOR_DISABLED = INTERFACE_GENERAL_COLOR_DISABLED or 1
GetInterfaceColor = GetInterfaceColor or function() return 0.5, 0.5, 0.5, 1 end

GetCurrentMapId = function()
    return mockState.mapId or 0
end

GetCurrentMapZoneIndex = function()
    return 1
end

GetZoneId = function(zoneIndex)
    return mockState.zoneId or 0
end

GetUnitZoneIndex = function(unitTag)
    return 1
end

GetMapName = function()
    return mockState.mapName or ""
end

GetMapIdByZoneId = function(zoneId)
    if type(mockState.zoneIdToMapId) == "table" and mockState.zoneIdToMapId[zoneId] ~= nil then
        return mockState.zoneIdToMapId[zoneId]
    end
    return 0
end

GetMapNameById = function(mapId)
    if type(mockState.mapIdToName) == "table" and mockState.mapIdToName[mapId] ~= nil then
        return mockState.mapIdToName[mapId]
    end
    return ""
end

GetZoneNameById = function(zoneId)
    if type(mockState.zoneIdToName) == "table" and mockState.zoneIdToName[zoneId] ~= nil then
        return mockState.zoneIdToName[zoneId]
    end
    return ""
end

GetMapPlayerPosition = function(unitTag)
    return mockState.playerX, mockState.playerY, 0, true, false
end

GetUnitWorldPosition = function(unitTag)
    if unitTag ~= "player" and type(mockState.groupUnits) == "table" and mockState.groupUnits[unitTag] then
        local u = mockState.groupUnits[unitTag]
        return u.zoneId or mockState.zoneId or 0, u.worldX or mockState.worldX or 0, u.worldY or mockState.worldY or 0, u.worldZ or mockState.worldZ or 0
    end
    return mockState.zoneId or 0, mockState.worldX or 0, mockState.worldY or 0, mockState.worldZ or 0
end

CHAT_SYSTEM = {
    AddMessage = function(self, msg)
        table.insert(mockState.chatMessages, msg)
    end,
}

if EVENT_MANAGER then
    EVENT_MANAGER._updates = EVENT_MANAGER._updates or {}
    EVENT_MANAGER.RegisterForUpdate = EVENT_MANAGER.RegisterForUpdate or function(self, name, intervalMs, callback)
        self._updates[name] = { intervalMs = intervalMs, callback = callback }
    end
    EVENT_MANAGER.UnregisterForUpdate = EVENT_MANAGER.UnregisterForUpdate or function(self, name)
        self._updates[name] = nil
    end
end

GetMapType = function()
    return mockState.mapType or MAPTYPE_ZONE
end

local mockPinManager = {
    _customPins = {},
    _createdPins = {},
    _nextPinId = 500,
    AddCustomPin = function(self, pinTypeString, layoutCallback, resizeCallback, pinLayoutData, pinTooltipCreator)
        self._nextPinId = self._nextPinId + 1
        _G[pinTypeString] = self._nextPinId
        self._customPins[self._nextPinId] = {
            pinTypeString = pinTypeString,
            layoutCallback = layoutCallback,
            resizeCallback = resizeCallback,
            pinLayoutData = pinLayoutData,
            pinTooltipCreator = pinTooltipCreator,
            enabled = false,
        }
    end,
    SetCustomPinEnabled = function(self, pinTypeId, enabled)
        if self._customPins[pinTypeId] then
            self._customPins[pinTypeId].enabled = enabled
        end
    end,
    RefreshCustomPins = function(self, optionalPinType)
        if optionalPinType == nil then
            self._createdPins = {}
        else
            for i = #self._createdPins, 1, -1 do
                if self._createdPins[i].pinTypeId == optionalPinType then
                    table.remove(self._createdPins, i)
                end
            end
        end
        for id, data in pairs(self._customPins) do
            if (optionalPinType == nil or optionalPinType == id) and data.enabled and data.layoutCallback then
                data.layoutCallback(self)
            end
        end
    end,
    CreatePin = function(self, pinTypeId, pinTag, xLoc, yLoc, radius)
        local p = {
            pinTypeId = pinTypeId,
            pinTag = pinTag,
            m_PinType = pinTypeId,
            m_PinTag = pinTag,
            x = xLoc,
            y = yLoc,
            radius = radius,
            pingAnimations = {},
            GetPinType = function(pinSelf)
                return pinSelf.m_PinType
            end,
            GetPinTypeAndTag = function(pinSelf)
                return pinSelf.m_PinType, pinSelf.m_PinTag
            end,
            PingMapPin = function(pinSelf, animation)
                table.insert(pinSelf.pingAnimations, animation)
            end,
        }
        if radius and radius > 0 then
            p.pinBlob = {
                alpha = 1,
                SetColor = function(blobSelf, r, g, b, a)
                    blobSelf.color = { r = r, g = g, b = b, a = a }
                end,
                SetAlpha = function(blobSelf, a)
                    blobSelf.alpha = a
                end,
                GetAlpha = function(blobSelf)
                    return blobSelf.alpha
                end,
            }
        end
        table.insert(self._createdPins, p)
        return p
    end,
    GetActiveObjects = function(self)
        return self._createdPins
    end,
    SimulateResize = function(self)
        for _, p in ipairs(self._createdPins) do
            if p.pinBlob and p.pinBlob.SetColor then
                p.pinBlob:SetColor(0.5, 0.8, 1.0, 1.0)
            end
        end
        for _, data in pairs(self._customPins) do
            if data.enabled and data.resizeCallback then
                data.resizeCallback(self, 1000, 1000)
            end
        end
    end,
}

ZO_WorldMap_GetPinManager = function()
    return mockPinManager
end

ZO_WorldMap_PanToNormalizedPosition = function(x, y)
    mockState.lastPannedX = x
    mockState.lastPannedY = y
end

IsShiftKeyDown = function()
    return mockState.shiftKeyDown == true
end

ZO_Scroll_IsControlFullyInView = function(scrollContainer, control)
    if mockState.scrollInViewFn then
        return mockState.scrollInViewFn(scrollContainer, control)
    end
    return true
end

ZO_Scroll_ScrollControlIntoCentralView = function(scrollContainer, control, scrollInstantly)
    table.insert(mockState.scrollCalls, {
        scrollContainer = scrollContainer,
        control = control,
        scrollInstantly = scrollInstantly,
    })
end

CENTER_SCREEN_ANNOUNCE = {
    CreateMessageParams = function(self, category, sound)
        local p = { category = category, sound = sound }
        function p:SetText(mainText, subText)
            self.mainText = mainText
            self.subText = subText
        end
        function p:SetCSAType(csaType)
            self.csaType = csaType
        end
        return p
    end,
    AddMessageWithParams = function(self, params)
        table.insert(mockState.csaMessages, params)
    end,
}

WINDOW_MANAGER = WINDOW_MANAGER or {
    CreateControl = function(self, name, parent, controlType)
        local c = CreateControl(name, parent, controlType)
        function c:TakeFocus() self._focused = true end
        function c:LoseFocus() self._focused = false end
        function c:SelectAll() self._selectedAll = true end
        function c:SetNormalFontColor() end
        function c:SetMouseOverFontColor() end
        function c:SetCenterColor() end
        function c:SetEdgeColor() end
        function c:SetEditEnabled() end
        function c:SetMaxInputChars() end
        function c:SetMultiLine() end
        function c:SetNewLineEnabled() end
        return c
    end,
    CreateTopLevelWindow = function(self, name)
        return CreateControl(name, GuiRoot, CT_TOPLEVELCONTROL)
    end,
    CreateControlFromVirtual = function(self, name, parent, templateName, optionalId)
        local ctrl = CreateControlFromVirtual(name, parent, templateName, optionalId)
        if templateName == "ZO_CompassAreaTexture" then
            ctrl.left = WINDOW_MANAGER:CreateControl(name .. "Left", ctrl, CT_TEXTURE)
            ctrl.right = WINDOW_MANAGER:CreateControl(name .. "Right", ctrl, CT_TEXTURE)
            ctrl.center = WINDOW_MANAGER:CreateControl(name .. "Center", ctrl, CT_TEXTURE)
            ctrl.GetNamedChild = function(_, childSuffix)
                if childSuffix == "Left" then return ctrl.left end
                if childSuffix == "Right" then return ctrl.right end
                if childSuffix == "Center" then return ctrl.center end
                return nil
            end
        end
        return ctrl
    end,
}

ZO_QUEST_JOURNAL_MODE = { QUESTS = 1, RUMORS = 2 }

QUEST_JOURNAL_KEYBOARD = {
    initializedTabs = true,
    mode = 1,
    SetMode = function(self, m) self.mode = m end,
    OnShowing = function(self) end,
    OnHiding = function(self) end,
    tabs = {
        _addedTabs = {},
        _selectedFragment = nil,
        Add = function(self, name, fragments, tabData)
            self._addedTabs[name] = { fragments = fragments, tabData = tabData }
        end,
        SelectFragment = function(self, name)
            self._selectedFragment = name
            local entry = self._addedTabs[name]
            if entry and entry.fragments then
                for _, f in ipairs(entry.fragments) do
                    if f.Show then f:Show() end
                end
            end
        end,
        UpdateButtons = function(self) end,
    },
}

-- Immersion, nameplate, reticle, and interaction window mocks (Issue #573)
SETTING_TYPE_NAMEPLATES = 7
NAMEPLATE_CHOICE_NEVER = 0
NAMEPLATE_TYPE_ENEMY_NPC_NAMEPLATES = 1
NAMEPLATE_TYPE_ENEMY_NPC_HEALTHBARS = 2
NAMEPLATE_TYPE_NEUTRAL_NPC_NAMEPLATES = 3
NAMEPLATE_TYPE_NEUTRAL_NPC_HEALTHBARS = 4
NAMEPLATE_TYPE_FRIENDLY_NPC_NAMEPLATES = 5
NAMEPLATE_TYPE_FRIENDLY_NPC_HEALTHBARS = 6

mockState.nameplateSettings = {
    [NAMEPLATE_TYPE_ENEMY_NPC_NAMEPLATES] = 1,
    [NAMEPLATE_TYPE_ENEMY_NPC_HEALTHBARS] = 2,
    [NAMEPLATE_TYPE_NEUTRAL_NPC_NAMEPLATES] = 3,
    [NAMEPLATE_TYPE_NEUTRAL_NPC_HEALTHBARS] = 4,
    [NAMEPLATE_TYPE_FRIENDLY_NPC_NAMEPLATES] = 5,
    [NAMEPLATE_TYPE_FRIENDLY_NPC_HEALTHBARS] = 6,
}
mockState.settingCalls = {}

GetSetting = function(settingType, settingId)
    table.insert(mockState.settingCalls, { op = "GetSetting", settingType = settingType, settingId = settingId })
    if settingType == SETTING_TYPE_NAMEPLATES then
        return mockState.nameplateSettings[settingId]
    end
    return nil
end

SetSetting = function(settingType, settingId, value)
    table.insert(mockState.settingCalls, {
        op = "SetSetting",
        settingType = settingType,
        settingId = settingId,
        value = value,
    })
    if settingType == SETTING_TYPE_NAMEPLATES then
        mockState.nameplateSettings[settingId] = value
    end
end

local mockReticleNameLabel = CreateControl("RPQuestTestReticleNameLabel", GuiRoot, CT_LABEL)
local mockReticleLevelLabel = CreateControl("RPQuestTestReticleLevelLabel", GuiRoot, CT_LABEL)
local mockReticleHealthBar = CreateControl("RPQuestTestReticleHealthBar", GuiRoot, CT_STATUSBAR)
mockState.reticleFrame = {
    nameLabel = mockReticleNameLabel,
    healthBar = mockReticleHealthBar,
    levelLabel = mockReticleLevelLabel,
}
UNIT_FRAMES = {
    GetFrame = function(_self, unitTag)
        if unitTag == "reticleover" then
            return mockState.reticleFrame
        end
        return nil
    end,
}

local mockReticleContext = CreateControl("RPQuestTestReticleContext", GuiRoot, CT_LABEL)
mockState.reticleContext = mockReticleContext
mockState.reticleContextText = "Aldeano"
RETICLE = {
    interactContext = mockReticleContext,
    TryHandlingInteraction = function(self)
        self.interactContext:SetText(mockState.reticleContextText or "")
        return true
    end,
}
RETICLE.UpdateInteractText = function(self)
    self:TryHandlingInteraction()
end

local mockKeyboardInteractTitle = CreateControl("RPQuestTestKeyboardInteractTitle", GuiRoot, CT_LABEL)
local mockKeyboardTargetArea = CreateControl("RPQuestTestKeyboardTargetArea", GuiRoot, CT_CONTROL)
mockKeyboardTargetArea.GetNamedChild = function(_self, childName)
    if childName == "Title" then
        return mockKeyboardInteractTitle
    end
    return nil
end
local mockInteractWindow = CreateControl("RPQuestTestInteractWindow", GuiRoot, CT_CONTROL)
mockInteractWindow.titleControl = mockKeyboardInteractTitle
mockInteractWindow.GetNamedChild = function(_self, childName)
    if childName == "TargetAreaTitle" then
        return mockKeyboardInteractTitle
    end
    if childName == "TargetArea" then
        return mockKeyboardTargetArea
    end
    if childName == "Title" then
        return mockKeyboardInteractTitle
    end
    return nil
end
mockState.keyboardInteractTitle = mockKeyboardInteractTitle
INTERACT_WINDOW = mockInteractWindow
INTERACTION = {
    control = mockInteractWindow,
    titleControl = mockKeyboardInteractTitle,
}
INTERACTION.ResetInteraction = function(self)
    self.titleControl:SetText(mockState.interactName or "")
end

local mockGamepadInteractTitle = CreateControl("RPQuestTestGamepadInteractTitle", GuiRoot, CT_LABEL)
local mockGamepadInteractWindow = CreateControl("RPQuestTestGamepadInteractWindow", GuiRoot, CT_CONTROL)
mockGamepadInteractWindow.titleControl = mockGamepadInteractTitle
mockGamepadInteractWindow.GetNamedChild = function(_self, childName)
    if childName == "Title" then
        return mockGamepadInteractTitle
    end
    return nil
end
mockState.gamepadInteractTitle = mockGamepadInteractTitle
GAMEPAD_INTERACT_WINDOW = mockGamepadInteractWindow
GAMEPAD_INTERACTION = {
    control = mockGamepadInteractWindow,
    titleControl = mockGamepadInteractTitle,
}
GAMEPAD_INTERACTION.ResetInteraction = function(self)
    self.titleControl:SetText(mockState.interactName or "")
end

-- Load core, gameplay, UI and entrypoint modules under test
dofile("src/Constants.lua")
dofile("lang/en.lua")
dofile("lang/de.lua")
dofile("lang/es.lua")
dofile("lang/fr.lua")
dofile("lang/jp.lua")
dofile("lang/ru.lua")
dofile("lang/zh.lua")
dofile("src/Locale.lua")
dofile("src/BinaryCodec.lua")
dofile("src/ShareCodecExtensions.lua")
dofile("src/ShareCodec.lua")
dofile("src/WorldProfile.lua")
dofile("src/QuestFlow.lua")
dofile("src/QuestDraftStore.lua")
dofile("src/QuestMigration.lua")
dofile("src/QuestRecord.lua")
dofile("src/QuestLifecycle.lua")
dofile("src/QuestExchange.lua")
dofile("src/QuestRuntime.lua")
dofile("src/QuestRepository.lua")
dofile("src/ImmersionManager.lua")
dofile("src/TutorialQuest.lua")
dofile("src/Announcements.lua")
dofile("src/TargetCapture.lua")
dofile("src/CoopTracker.lua")
dofile("src/CombatTracker.lua")
dofile("src/DiscoveryTracker.lua")
dofile("src/DialogueInjector.lua")
dofile("src/MapTargetResolver.lua")
dofile("src/WorldMapArea.lua")
dofile("src/CompassAreaGlow.lua")
dofile("src/MailInbox.lua")
dofile("src/MailTransport.lua")
dofile("src/JournalWidgets.lua")
dofile("src/JournalModeBar.lua")
dofile("src/JournalAccordion.lua")
dofile("src/JournalQuestList.lua")
dofile("src/JournalActions.lua")
dofile("src/JournalDetailSections.lua")
dofile("src/JournalDetailPane.lua")
dofile("src/JournalEditorSections.lua")
dofile("src/JournalEditorPane.lua")
dofile("src/JournalMailSendPane.lua")
dofile("src/JournalTab.lua")
dofile("RPQuest.lua")

local passed = 0
local failed = 0
local failures = {}

local function AssertEqual(actual, expected, msg)
    if actual ~= expected then
        error(string.format("%s | expected: %s, got: %s", msg or "AssertEqual failed", tostring(expected), tostring(actual)), 2)
    end
end

local function AssertTrue(cond, msg)
    if not cond then
        error(msg or "AssertTrue failed", 2)
    end
end

local function RunTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        table.insert(failures, string.format("FAIL [%s]: %s", name, tostring(err)))
    end
end

-- ============================================================================
-- Execute Modular Domain Test Suites (tests/suites/*.lua)
-- ============================================================================
local testHarness = {
    RunTest = RunTest,
    AssertEqual = AssertEqual,
    AssertTrue = AssertTrue,
    mockState = mockState,
    mockPinManager = mockPinManager,
}

local suitePaths = {
    "tests/suites/locale.lua",
    "tests/suites/journal_ui.lua",
    "tests/suites/repository.lua",
    "tests/suites/trackers.lua",
    "tests/suites/compass_glow.lua",
    "tests/suites/codec.lua",
    "tests/suites/dialogue.lua",
    "tests/suites/mail_transport.lua",
    "tests/suites/mail_inbox.lua",
    "tests/suites/mail_lifecycle.lua",
    "tests/suites/world_profile.lua",
    "tests/suites/tutorial.lua",
    "tests/suites/coop.lua",
    "tests/suites/flow_v12.lua",
    "tests/suites/flow_map_resolution.lua",
    "tests/suites/flow_editor_tab.lua",
    "tests/suites/immersion.lua",
}

local origTutorialInit = RPQuest.TutorialQuest.InitializeForRepository
RPQuest.TutorialQuest.InitializeForRepository = function(self, repo)
    if mockState.skipTutorialSeed then
        return
    end
    return origTutorialInit(self, repo)
end
mockState.skipTutorialSeed = true

for _, suitePath in ipairs(suitePaths) do
    local registerSuite = dofile(suitePath)
    registerSuite(testHarness)
end

if failed > 0 then
    for _, f in ipairs(failures) do
        print(f)
    end
    print(string.format("FAILED: %d passed, %d failed", passed, failed))
    os.exit(1)
else
    print(string.format("OK: %d tests passed, 0 failed", passed))
end
