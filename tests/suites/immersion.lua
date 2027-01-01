-- ============================================================================
-- RPQuest Test Suite: RP Mode & Immersion Manager Suites (Issue #572)
-- ============================================================================
return function(T)
    local RunTest = T.RunTest
    local AssertEqual = T.AssertEqual
    local AssertTrue = T.AssertTrue
    local mockState = T.mockState

    local function CreateActiveQuest(repo, title, opts)
        opts = opts or {}
        local mapId = opts.mapId or 32
        local zoneId = opts.zoneId or 381
        local mapName = opts.mapName or "Auridon"
        if opts.skipZoneSync ~= true then
            mockState.mapId = mapId
            mockState.zoneId = zoneId
            mockState.mapName = mapName
        end
        repo:ResetDraft()
        repo:SetDraftCapturedTarget({
            targetName = "Bandit",
            mapId = mapId,
            zoneId = zoneId,
            mapName = mapName,
            targetX = 0.5,
            targetY = 0.5,
        })
        local quest = repo:SaveDraft(title or "RP Mission", "Description.")
        repo:SetActiveQuest(quest.id)
        return quest
    end

    RunTest("Issue #583: local rpModeEnabled and hideNpcIdentity default to true and Master recommendations are removed", function()
        local repo = RPQuest.QuestRepository
        local defaults = repo:GetDefaults()
        AssertEqual(defaults.settings.immersionDefaultsApplied, nil, "GetDefaults omits legacy immersionDefaultsApplied")
        AssertEqual(defaults.settings.immersionDefaultsV2Applied, nil, "GetDefaults omits legacy immersionDefaultsV2Applied")
        AssertEqual(defaults.settings.settingsSchemaVersion, nil, "GetDefaults keeps settingsSchemaVersion out of settings")
        AssertEqual(defaults.settingsSchemaVersion, nil, "GetDefaults keeps root settingsSchemaVersion out so CopyDefaults cannot persist it before Initialize")
        repo:Initialize(defaults)
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "rpModeEnabled local preference defaults to true")
        AssertEqual(repo:GetSetting("hideNpcIdentity"), true, "hideNpcIdentity local preference defaults to true")
        AssertEqual(defaults.settingsSchemaVersion, RPQuest.Constants.SETTINGS_SCHEMA.CURRENT_VERSION, "Initialize stamps settingsSchemaVersion at root")
        AssertEqual(repo:GetSetting("settingsSchemaVersion"), nil, "settingsSchemaVersion is not stored inside settings")

        -- Existing account poisoned by #584 (CopyDefaults already wrote immersionDefaultsApplied = true with false toggles)
        local legacy = {
            settings = {
                rpModeEnabled = false,
                hideNpcIdentity = false,
                immersionDefaultsApplied = true,
            },
        }
        CopyDefaults(legacy, repo:GetDefaults())
        repo:Initialize(legacy)
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Poisoned legacy false rpModeEnabled promoted to true once")
        AssertEqual(repo:GetSetting("hideNpcIdentity"), true, "Poisoned legacy false hideNpcIdentity promoted to true once")
        AssertEqual(repo:GetSetting("immersionDefaultsApplied"), nil, "Poisoned legacy immersionDefaultsApplied cleared")
        AssertEqual(repo:GetSetting("immersionDefaultsV2Applied"), nil, "Legacy immersionDefaultsV2Applied flag cleared after versioned migration")
        AssertEqual(legacy.settingsSchemaVersion, RPQuest.Constants.SETTINGS_SCHEMA.CURRENT_VERSION, "Legacy account migrated to current settingsSchemaVersion")

        repo:SetSetting("rpModeEnabled", false)
        repo:SetSetting("hideNpcIdentity", false)
        repo:Initialize(legacy)
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Subsequent reloads preserve user turning rpModeEnabled off")
        AssertEqual(repo:GetSetting("hideNpcIdentity"), false, "Subsequent reloads preserve user turning hideNpcIdentity off")

        repo:Initialize(repo:GetDefaults())
        local draft = repo:GetDraft()
        AssertEqual(draft.recommendRpMode, nil, "Draft no longer carries recommendRpMode")
        AssertEqual(draft.recommendHideNpcIdentity, nil, "Draft no longer carries recommendHideNpcIdentity")

        repo:SetDraftCapturedTarget({
            targetName = "Bandit",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        repo:UpdateDraftFields({ recommendRpMode = true, recommendHideNpcIdentity = true })
        AssertEqual(repo:GetDraft().recommendRpMode, nil, "UpdateDraftFields ignores removed recommendRpMode")
        AssertEqual(repo:GetDraft().recommendHideNpcIdentity, nil, "UpdateDraftFields ignores removed recommendHideNpcIdentity")
        local quest = repo:SaveDraft("RP Mode Test", "Description.")
        AssertEqual(quest.recommendRpMode, nil, "Saved quest has no recommendRpMode")
        AssertEqual(quest.recommendHideNpcIdentity, nil, "Saved quest has no recommendHideNpcIdentity")

        repo:LoadQuestIntoDraft(quest.id)
        AssertEqual(repo:GetDraft().recommendRpMode, nil, "LoadQuestIntoDraft has no recommendRpMode")
        AssertEqual(repo:GetDraft().recommendHideNpcIdentity, nil, "LoadQuestIntoDraft has no recommendHideNpcIdentity")

        local duplicate = repo:DuplicateQuest(quest.id)
        AssertEqual(duplicate.recommendRpMode, nil, "DuplicateQuest has no recommendRpMode")
        AssertEqual(duplicate.recommendHideNpcIdentity, nil, "DuplicateQuest has no recommendHideNpcIdentity")

        local defaultQuest = repo:BuildQuestRecord(999, "Default RP", "Desc", {}, {}, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        AssertEqual(defaultQuest.recommendRpMode, nil, "BuildQuestRecord has no recommendRpMode")
        AssertEqual(defaultQuest.recommendHideNpcIdentity, nil, "BuildQuestRecord has no recommendHideNpcIdentity")
    end)

    RunTest("Issue #586: versioned settings migration converges new, legacy, and flag-bearing accounts and preserves user changes", function()
        local repo = RPQuest.QuestRepository
        local currentVersion = RPQuest.Constants.SETTINGS_SCHEMA.CURRENT_VERSION

        local function Boot(savedVars)
            CopyDefaults(savedVars, repo:GetDefaults())
            repo:Initialize(savedVars)
            return savedVars
        end

        local scenarios = {
            {
                name = "New account",
                savedVars = {},
                expectedRpMode = true,
                expectedHideNpc = true,
                expectedAutoDeleteMail = true,
            },
            {
                name = "Legacy account",
                savedVars = { settings = { autoDeleteMail = false } },
                expectedRpMode = true,
                expectedHideNpc = true,
                expectedAutoDeleteMail = false,
            },
            {
                name = "Legacy account with immersionDefaultsApplied",
                savedVars = { settings = { rpModeEnabled = false, hideNpcIdentity = false, immersionDefaultsApplied = true } },
                expectedRpMode = true,
                expectedHideNpc = true,
                expectedAutoDeleteMail = true,
            },
            {
                name = "Legacy account with immersionDefaultsV2Applied",
                savedVars = { settings = { rpModeEnabled = false, hideNpcIdentity = false, immersionDefaultsV2Applied = true } },
                expectedRpMode = false,
                expectedHideNpc = false,
                expectedAutoDeleteMail = true,
            },
        }

        for _, scenario in ipairs(scenarios) do
            local label = scenario.name
            local savedVars = Boot(scenario.savedVars)
            AssertEqual(repo:GetSetting("rpModeEnabled"), scenario.expectedRpMode, label .. " converges rpModeEnabled")
            AssertEqual(repo:GetSetting("hideNpcIdentity"), scenario.expectedHideNpc, label .. " converges hideNpcIdentity")
            AssertEqual(repo:GetSetting("autoDeleteMail"), scenario.expectedAutoDeleteMail, label .. " preserves existing preferences")
            AssertEqual(savedVars.settings.immersionDefaultsApplied, nil, label .. " absorbs immersionDefaultsApplied")
            AssertEqual(savedVars.settings.immersionDefaultsV2Applied, nil, label .. " absorbs immersionDefaultsV2Applied")
            AssertEqual(savedVars.settings.settingsSchemaVersion, nil, label .. " keeps schema version out of settings")
            AssertEqual(savedVars.settingsSchemaVersion, currentVersion, label .. " stamped with current settingsSchemaVersion")

            local flippedRpMode = not scenario.expectedRpMode
            local flippedHideNpc = not scenario.expectedHideNpc
            repo:SetSetting("rpModeEnabled", flippedRpMode)
            repo:SetSetting("hideNpcIdentity", flippedHideNpc)
            repo:SetSetting("autoAcceptMail", true)
            Boot(savedVars)
            AssertEqual(repo:GetSetting("rpModeEnabled"), flippedRpMode, label .. " preserves later rpModeEnabled change")
            AssertEqual(repo:GetSetting("hideNpcIdentity"), flippedHideNpc, label .. " preserves later hideNpcIdentity change")
            AssertEqual(repo:GetSetting("autoAcceptMail"), true, label .. " preserves later autoAcceptMail change")
            AssertEqual(savedVars.settingsSchemaVersion, currentVersion, label .. " stays on current settingsSchemaVersion after reload")
        end
    end)

    RunTest("Issue #583: ShareCodec omits removed Master recommendations and never serializes local immersion settings", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())

        local quest = {
            title = "RP Mode Quest",
            description = "Immersive quest",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
            areaCenterX = 0.5,
            areaCenterY = 0.5,
            areaRadius = 0.075,
            rpModeEnabled = true,
            hideNpcIdentity = true,
            targets = {
                {
                    name = "Boss",
                    requiredCount = 1,
                    areaCenterX = 0.5,
                    areaCenterY = 0.5,
                    areaRadius = 0.075,
                    mapId = 45,
                    mapZoneId = 104,
                    mapName = "Deshaan",
                },
            },
            discoveries = {},
            dialogues = {},
        }
        local code, encodeErr = RPQuest.ShareCodec:EncodeQuest(quest)
        AssertTrue(code ~= nil, "EncodeQuest succeeds: " .. tostring(encodeErr))
        local decoded, decodeErr = RPQuest.ShareCodec:DecodeQuest(code)
        AssertTrue(decoded ~= nil, "DecodeQuest succeeds: " .. tostring(decodeErr))
        AssertEqual(decoded.recommendRpMode, nil, "recommendRpMode is not emitted by DecodeQuest")
        AssertEqual(decoded.recommendHideNpcIdentity, nil, "recommendHideNpcIdentity is not emitted by DecodeQuest")
        AssertEqual(decoded.rpModeEnabled, nil, "rpModeEnabled local preference is never serialized")
        AssertEqual(decoded.hideNpcIdentity, nil, "hideNpcIdentity local preference is never serialized")
        AssertEqual(decoded.targets[1].mapId, 45, "Target map override preserved in extFlags3")
        AssertEqual(
            RPQuest.ShareCodec:ComputeQuestSignature(quest),
            RPQuest.ShareCodec:ComputeQuestSignature(decoded),
            "Quest signature matches with target map override"
        )
    end)

    RunTest("Issue #583: without active quest, defaults ON never alter HUD or NPC identity", function()
        local repo = RPQuest.QuestRepository
        local IM = RPQuest.ImmersionManager
        repo:Initialize(repo:GetDefaults())
        mockState.mapId = 32
        mockState.zoneId = 381
        mockState.guiHidden = false
        mockState.reticleExists = true
        mockState.reticleIsPlayer = false
        mockState.reticleFrame.nameLabel:SetHidden(false)
        mockState.reticleContext:SetHidden(false)
        mockState.keyboardInteractTitle:SetHidden(false)

        IM:Initialize()
        AssertEqual(IM:IsRpModeEnabled(), true, "rpModeEnabled preference is true by default")
        AssertEqual(IM:IsHideNpcIdentityEnabled(), true, "hideNpcIdentity preference is true by default")
        AssertEqual(mockState.guiHidden, false, "HUD remains visible without active quest")
        AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), false, "Reticleover remains visible without active quest")
        AssertEqual(mockState.reticleContext:IsHidden(), false, "Reticle context remains visible without active quest")
        AssertEqual(mockState.keyboardInteractTitle:IsHidden(), false, "Dialog title remains visible without active quest")
        AssertEqual(repo:GetSetting("nameplateSnapshot"), nil, "No nameplate snapshot created without active quest")
    end)

    RunTest("Issue #583: immersion effects scope to active quest zones and step zones", function()
        local repo = RPQuest.QuestRepository
        local IM = RPQuest.ImmersionManager
        repo:Initialize(repo:GetDefaults())
        mockState.guiHidden = false
        mockState.reticleExists = true
        mockState.reticleIsPlayer = false
        mockState.reticleFrame.nameLabel:SetHidden(false)
        mockState.zoneIdToMapId = { [57] = 45, [41] = 42, [381] = 32 }

        -- Quest rooted in Deshaan (map 45, zone 57) with a second target in Stonefalls (map 42, zone 41)
        mockState.mapId = 42
        mockState.zoneId = 41
        repo:ResetDraft()
        repo:SetDraftCapturedTarget({
            targetName = "Deshaan Target",
            mapId = 45,
            zoneId = 57,
            mapName = "Deshaan",
            targetX = 0.5,
            targetY = 0.5,
        })
        local quest = repo:SaveDraft("Multi-Zone Mission", "Desc.")
        table.insert(quest.targets, {
            name = "Stonefalls Target",
            requiredCount = 1,
            mapId = 42,
            mapZoneId = 41,
            mapName = "Stonefalls",
        })
        IM:Initialize()
        -- Player starts in Stonefalls (matches second target)
        repo:SetActiveQuest(quest.id)
        AssertEqual(mockState.guiHidden, true, "Active quest applies RP mode in step zone (Stonefalls)")
        AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), true, "Active quest hides NPC identity in step zone")

        -- Move to unrelated zone (Auridon: map 32, zone 381)
        mockState.mapId = 32
        mockState.zoneId = 381
        EVENT_MANAGER:FireEvent(EVENT_ZONE_CHANGED)
        AssertEqual(mockState.guiHidden, false, "Leaving quest zones restores HUD temporarily")
        AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), false, "Leaving quest zones restores NPC identity temporarily")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Leaving quest zones preserves rpModeEnabled")
        AssertEqual(repo:GetSetting("hideNpcIdentity"), true, "Leaving quest zones preserves hideNpcIdentity")

        -- Enter root quest zone (Deshaan: map 45, zone 57)
        mockState.mapId = 45
        mockState.zoneId = 57
        EVENT_MANAGER:FireEvent(EVENT_ZONE_CHANGED)
        AssertEqual(mockState.guiHidden, true, "Entering root quest zone re-applies RP mode")
        AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), true, "Entering root quest zone re-applies hide NPC identity")

        -- Subzone with different mapId but same quest zoneId still matches
        mockState.mapId = 999
        mockState.zoneId = 57
        EVENT_MANAGER:FireEvent(EVENT_ZONE_CHANGED)
        AssertEqual(mockState.guiHidden, true, "Subzone matching quest zoneId keeps RP mode applied")
    end)

    RunTest("Issue #572/#577: ImmersionManager toggles HUD fragment SetHiddenForReason and persists local rpModeEnabled", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        CreateActiveQuest(repo, "Toggle Quest")
        RPQuest.ImmersionManager:Initialize()
        RPQuest.ImmersionManager:SetRpModeEnabled(false)
        mockState.guiHiddenCalls = {}

        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), false, "RP mode starts disabled")
        AssertEqual(RPQuest.ImmersionManager:SetRpModeEnabled(true), true, "SetRpModeEnabled(true) enables mode")
        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), true, "RP mode reports enabled")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "rpModeEnabled persisted in settings")
        AssertEqual(mockState.guiHidden, true, "HUD fragment hidden via SetHiddenForReason")
        AssertEqual(#mockState.guiHiddenCalls, 1, "SetHiddenForReason called once on enable")
        AssertEqual(mockState.guiHiddenCalls[1].usage, "RPQuest_RpMode", "SetHiddenForReason uses RPQuest_RpMode reason")
        AssertEqual(mockState.guiHiddenCalls[1].hidden, true, "SetHiddenForReason hides fragment")

        mockState.guiHiddenCalls = {}
        AssertEqual(RPQuest:OnToggleRpModeKeybind(), false, "Keybind toggles RP mode off")
        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), false, "RP mode disabled after keybind")
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "rpModeEnabled persisted false after toggle")
        AssertEqual(mockState.guiHidden, false, "HUD fragment restored via SetHiddenForReason")
        AssertEqual(#mockState.guiHiddenCalls, 1, "SetHiddenForReason called once on disable")
        AssertEqual(mockState.guiHiddenCalls[1].usage, "RPQuest_RpMode", "SetHiddenForReason restore uses RPQuest_RpMode reason")
        AssertEqual(mockState.guiHiddenCalls[1].hidden, false, "SetHiddenForReason restore shows fragment")
    end)

    RunTest("Issue #583: ImmersionManager restores GUI without mutating rpModeEnabled on logout, deactivation, finish, failure, or abandon", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        local q0 = CreateActiveQuest(repo, "Logout Active")
        RPQuest.ImmersionManager:Initialize()

        -- Logout deferred restores vanilla HUD while preserving SavedVariables preference
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        AssertEqual(mockState.guiHidden, true, "GUI hidden before logout")
        EVENT_MANAGER:FireEvent(EVENT_LOGOUT_DEFERRED)
        AssertEqual(mockState.guiHidden, false, "Logout restores GUI")
        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), true, "Logout preserves RP mode preference")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Logout preserves rpModeEnabled in SavedVariables")

        -- Player deactivated / loading screen: temporarily restores GUI, preserves rpModeEnabled across reloadui/zoning
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        AssertEqual(mockState.guiHidden, true, "GUI hidden before player deactivated")
        EVENT_MANAGER:FireEvent(EVENT_PLAYER_DEACTIVATED)
        AssertEqual(mockState.guiHidden, false, "Player deactivated temporarily restores GUI")
        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), true, "Player deactivated preserves RP mode setting")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Player deactivated preserves rpModeEnabled in SavedVariables")
        EVENT_MANAGER:FireEvent(EVENT_PLAYER_ACTIVATED)
        AssertEqual(mockState.guiHidden, true, "Player activated re-applies RP mode")

        -- Deactivating active quest restores GUI without mutating setting
        local q1 = CreateActiveQuest(repo, "Active One")
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        repo:SetActiveQuest(nil)
        AssertEqual(mockState.guiHidden, false, "Deactivating active quest restores GUI")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Deactivating active quest preserves rpModeEnabled")

        -- Completing active quest restores GUI without mutating setting
        local q2 = CreateActiveQuest(repo, "Active Two")
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        RPQuest.QuestLifecycle:FinalizeCompletedQuest(repo, q2)
        AssertEqual(mockState.guiHidden, false, "Completing active quest restores GUI")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Completing active quest preserves rpModeEnabled")

        -- Failing active quest restores GUI without mutating setting
        local q3 = CreateActiveQuest(repo, "Active Three")
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        RPQuest.QuestLifecycle:FinalizeFailedQuest(repo, q3)
        AssertEqual(mockState.guiHidden, false, "Failing active quest restores GUI")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Failing active quest preserves rpModeEnabled")

        -- Abandoning/deleting active quest restores GUI without mutating setting
        local q4 = CreateActiveQuest(repo, "Active Four")
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        repo:DeleteQuest(q4.id)
        AssertEqual(mockState.guiHidden, false, "Abandoning active quest restores GUI")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Abandoning active quest preserves rpModeEnabled")

        AssertTrue(q0 ~= nil and q1 ~= nil, "Helpers created active quests")
    end)

    RunTest("Issue #585: left column footer exposes local RP mode toggle synced with keybind and removes right detail header", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        local q = CreateActiveQuest(repo, "Detail RP")
        RPQuest.ImmersionManager:Initialize()
        RPQuest.ImmersionManager:SetRpModeEnabled(false)

        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        tab:OpenCreateEditor()
        AssertEqual(tab.chkRecommendRpMode, nil, "Editor no longer has recommendRpMode checkbox")
        AssertEqual(tab.chkRecommendHideNpcIdentity, nil, "Editor no longer has recommendHideNpcIdentity checkbox")

        tab:SelectQuest(q.id)
        tab:Refresh()
        AssertEqual(tab.detailImmersionHeader, nil, "Immersion header removed from right detail pane")
        AssertTrue(tab.rpModeRow ~= nil, "Left column footer has RP mode row")
        AssertEqual(tab.rpModeRow:IsHidden(), false, "RP mode row visible in left column footer")
        local _, rpPoint, rpRelTo, rpRelPoint, _, rpOffsetY = tab.rpModeRow:GetAnchor(1)
        AssertEqual(rpPoint, BOTTOMLEFT, "rpModeRow anchors BOTTOMLEFT")
        AssertTrue(rpRelTo == tab.leftCol, "rpModeRow anchors to leftCol")
        AssertEqual(rpRelPoint, BOTTOMLEFT, "rpModeRow anchors to leftCol BOTTOMLEFT")
        local _, hidePoint, hideRelTo, hideRelPoint, _, hideOffsetY = tab.hideNpcIdentityRow:GetAnchor(1)
        AssertEqual(hidePoint, BOTTOMLEFT, "hideNpcIdentityRow anchors BOTTOMLEFT")
        AssertTrue(hideRelTo == tab.leftCol, "hideNpcIdentityRow anchors to leftCol")
        AssertEqual(hideRelPoint, BOTTOMLEFT, "hideNpcIdentityRow anchors to leftCol BOTTOMLEFT")
        local _, autoPoint, _, _, _, autoOffsetY = tab.autoOpenRow:GetAnchor(1)
        AssertEqual(autoPoint, BOTTOMLEFT, "autoOpenRow anchors BOTTOMLEFT")
        local _, scrollBottomPoint, _, _, _, scrollBottomY = tab.listScroll:GetAnchor(2)
        AssertEqual(scrollBottomPoint, BOTTOMRIGHT, "listScroll bottom anchors BOTTOMRIGHT")
        AssertTrue(rpOffsetY < hideOffsetY and hideOffsetY < autoOffsetY, "Footer rows stack top-to-bottom without overlap")
        AssertTrue(scrollBottomY < rpOffsetY - 20, "listScroll ends above rpModeRow without overlap")
        AssertEqual(ZO_CheckButton_IsChecked(tab.rpModeRow._chk), false, "RP mode checkbox reflects local setting off")
        AssertEqual(tab.rpModeRow._chk._labelText, RPQuest.Locale:Get("RP_MODE_STATE_OFF"), "RP mode label shows off state")

        mockState.guiHiddenCalls = {}
        ZO_CheckButton_OnClicked(tab.rpModeRow._chk)
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Left column checkbox enables rpModeEnabled")
        AssertEqual(mockState.guiHidden, true, "Left column toggle hides GUI for active quest in zone")
        AssertEqual(tab.rpModeRow._chk._labelText, RPQuest.Locale:Get("RP_MODE_STATE_ON"), "RP mode label shows on state")

        -- Keybind syncs left column checkbox even when panel is hidden
        tab.panel:SetHidden(true)
        RPQuest:OnToggleRpModeKeybind()
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Keybind disables rpModeEnabled")
        AssertEqual(ZO_CheckButton_IsChecked(tab.rpModeRow._chk), false, "Keybind syncs left column checkbox off while hidden")
        AssertEqual(tab.rpModeRow._chk._labelText, RPQuest.Locale:Get("RP_MODE_STATE_OFF"), "Keybind syncs left column label off while hidden")
        AssertEqual(mockState.guiHidden, false, "Keybind restores GUI")
    end)

    RunTest("Issue #577: Announcements never calls illegal SetDrawWhenGuiHidden and immersion rows align", function()
        local Announcements = RPQuest.Announcements
        local origControl = LORE_READER.control
        local called = 0
        LORE_READER.control = {
            SetDrawWhenGuiHidden = function()
                called = called + 1
            end,
        }
        local quest = {
            title = "Parchment",
            description = "Body",
            parchmentEnabled = true,
            targets = {},
            discoveries = {},
            dialogues = {},
        }
        AssertTrue(Announcements:ShowQuestParchment(quest, { autoOpen = false }) == true, "Quest parchment opens")
        AssertEqual(called, 0, "Announcements never calls SetDrawWhenGuiHidden")
        LORE_READER.control = origControl

        Announcements:ShowCoopTetherCountdown("Partner", 10)
        AssertTrue(Announcements._coopCountdownControl ~= nil, "RPQuest countdown top-level control created")
        Announcements:HideCoopTetherCountdown()

        local tab = RPQuest.JournalTab
        tab:Initialize()
        AssertEqual(tab.rpModeRow._label:GetWidth(), 150, "RP Mode label width is 150")
        AssertEqual(tab.hideNpcIdentityRow._label:GetWidth(), 150, "Hide NPC Identity label width aligns at 150")
    end)

    local NAMEPLATE_IDS = {
        NAMEPLATE_TYPE_ENEMY_NPC_NAMEPLATES,
        NAMEPLATE_TYPE_ENEMY_NPC_HEALTHBARS,
        NAMEPLATE_TYPE_NEUTRAL_NPC_NAMEPLATES,
        NAMEPLATE_TYPE_NEUTRAL_NPC_HEALTHBARS,
        NAMEPLATE_TYPE_FRIENDLY_NPC_NAMEPLATES,
        NAMEPLATE_TYPE_FRIENDLY_NPC_HEALTHBARS,
    }

    local function ResetNpcIdentityTestState()
        local IM = RPQuest.ImmersionManager
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        CreateActiveQuest(RPQuest.QuestRepository, "NPC Identity Active Quest")
        IM:Initialize()
        IM:SetRpModeEnabled(false)
        IM:SetHideNpcIdentityEnabled(false)
        mockState.reticleExists = true
        mockState.reticleIsPlayer = false
        mockState.reticleIsSelf = false
        mockState.reticleName = "Bandido^m"
        mockState.reticleContextText = "Bandido"
        mockState.interactExists = true
        mockState.interactIsPlayer = false
        mockState.interactName = "Herrero"
        mockState.reticleContext._text = ""
        mockState.reticleContext:SetHidden(false)
        mockState.reticleFrame.nameLabel:SetHidden(false)
        mockState.reticleFrame.healthBar:SetHidden(false)
        mockState.reticleFrame.levelLabel:SetHidden(false)
        mockState.keyboardInteractTitle._text = ""
        mockState.keyboardInteractTitle:SetHidden(false)
        mockState.gamepadInteractTitle._text = ""
        mockState.gamepadInteractTitle:SetHidden(false)
        for index, id in ipairs(NAMEPLATE_IDS) do
            mockState.nameplateSettings[id] = tostring(10 + index)
        end
        mockState.settingCalls = {}
    end

    RunTest("Issue #573: ImmersionManager snapshots and restores all six NPC nameplate settings exactly", function()
        ResetNpcIdentityTestState()
        local IM = RPQuest.ImmersionManager
        local originals = {}
        for index, id in ipairs(NAMEPLATE_IDS) do
            originals[id] = tostring(20 + index)
            mockState.nameplateSettings[id] = originals[id]
        end
        mockState.settingCalls = {}

        AssertEqual(IM:SetHideNpcIdentityEnabled(true), true, "SetHideNpcIdentityEnabled(true) enables hide NPC identity")
        AssertEqual(RPQuest.QuestRepository:GetSetting("hideNpcIdentity"), true, "hideNpcIdentity persisted true")
        for _, id in ipairs(NAMEPLATE_IDS) do
            AssertEqual(mockState.nameplateSettings[id], tostring(NAMEPLATE_CHOICE_NEVER), "Nameplate setting set to string NEVER for id " .. tostring(id))
        end

        local getSeen = {}
        local setNeverSeen = {}
        for _, call in ipairs(mockState.settingCalls) do
            if call.settingType == SETTING_TYPE_NAMEPLATES then
                if call.op == "GetSetting" then
                    getSeen[call.settingId] = true
                elseif call.op == "SetSetting" and call.value == tostring(NAMEPLATE_CHOICE_NEVER) then
                    AssertTrue(getSeen[call.settingId] == true, "GetSetting called before SetSetting NEVER for id " .. tostring(call.settingId))
                    setNeverSeen[call.settingId] = true
                end
            end
        end
        for _, id in ipairs(NAMEPLATE_IDS) do
            AssertTrue(getSeen[id] == true, "Snapshot GetSetting captured id " .. tostring(id))
            AssertTrue(setNeverSeen[id] == true, "SetSetting NEVER applied for id " .. tostring(id))
        end

        IM:ApplyNpcIdentity()
        AssertEqual(IM:SetHideNpcIdentityEnabled(false), false, "SetHideNpcIdentityEnabled(false) disables hide NPC identity")
        AssertEqual(RPQuest.QuestRepository:GetSetting("hideNpcIdentity"), false, "hideNpcIdentity persisted false")
        for _, id in ipairs(NAMEPLATE_IDS) do
            AssertEqual(mockState.nameplateSettings[id], originals[id], "Nameplate setting restored exactly for id " .. tostring(id))
        end
    end)

    RunTest("Issue #573: reticleover frame and reticle context hide NPCs but never players or objects", function()
        ResetNpcIdentityTestState()
        local IM = RPQuest.ImmersionManager
        local frame = mockState.reticleFrame

        IM:SetHideNpcIdentityEnabled(true)
        AssertEqual(frame.nameLabel:IsHidden(), true, "Reticleover name hidden over NPC")
        AssertEqual(frame.healthBar:IsHidden(), true, "Reticleover health bar hidden over NPC")
        AssertEqual(frame.levelLabel:IsHidden(), true, "Reticleover level hidden over NPC")

        RETICLE:TryHandlingInteraction()
        AssertEqual(mockState.reticleContext:IsHidden(), true, "Reticle context hidden over NPC")
        AssertEqual(mockState.reticleContext:GetText(), "", "Reticle context text cleared over NPC")

        -- Reaching a player restores visibility and does not hide player identity.
        mockState.reticleExists = true
        mockState.reticleIsPlayer = true
        mockState.reticleName = "Jugador"
        mockState.reticleContextText = "Jugador"
        EVENT_MANAGER:FireEvent(EVENT_RETICLE_TARGET_CHANGED)
        RETICLE:TryHandlingInteraction()
        AssertEqual(frame.nameLabel:IsHidden(), false, "Reticleover name visible over player")
        AssertEqual(frame.healthBar:IsHidden(), false, "Reticleover health bar visible over player")
        AssertEqual(frame.levelLabel:IsHidden(), false, "Reticleover level visible over player")
        AssertEqual(mockState.reticleContext:IsHidden(), false, "Reticle context visible over player")
        AssertEqual(mockState.reticleContext:GetText(), "Jugador", "Reticle context text kept for player")

        -- Doors and objects do not have an NPC reticleover unit and keep their prompt.
        mockState.reticleExists = false
        mockState.reticleIsPlayer = false
        mockState.reticleContextText = "Puerta"
        EVENT_MANAGER:FireEvent(EVENT_RETICLE_TARGET_CHANGED)
        RETICLE:TryHandlingInteraction()
        AssertEqual(frame.nameLabel:IsHidden(), false, "Reticleover name visible with no NPC target")
        AssertEqual(mockState.reticleContext:IsHidden(), false, "Reticle context visible for object interaction")
        AssertEqual(mockState.reticleContext:GetText(), "Puerta", "Reticle context preserves door/object text")

        -- Back to an NPC then disable restores everything.
        mockState.reticleExists = true
        mockState.reticleIsPlayer = false
        mockState.reticleContextText = "Bandido"
        EVENT_MANAGER:FireEvent(EVENT_RETICLE_TARGET_CHANGED)
        RETICLE:TryHandlingInteraction()
        AssertEqual(frame.nameLabel:IsHidden(), true, "Reticleover name hidden again over NPC")
        AssertEqual(mockState.reticleContext:IsHidden(), true, "Reticle context hidden again over NPC")

        IM:SetHideNpcIdentityEnabled(false)
        AssertEqual(frame.nameLabel:IsHidden(), false, "Disabling restores reticleover name visibility")
        AssertEqual(frame.healthBar:IsHidden(), false, "Disabling restores reticleover health bar visibility")
        AssertEqual(frame.levelLabel:IsHidden(), false, "Disabling restores reticleover level visibility")
        AssertEqual(mockState.reticleContext:IsHidden(), false, "Disabling restores reticle context visibility")
    end)

    RunTest("Issue #573: dialogue title controls for keyboard and gamepad hide NPC names but not players", function()
        ResetNpcIdentityTestState()
        local IM = RPQuest.ImmersionManager
        local keyboardTitle = mockState.keyboardInteractTitle
        local gamepadTitle = mockState.gamepadInteractTitle

        IM:SetHideNpcIdentityEnabled(true)
        mockState.interactExists = true
        mockState.interactIsPlayer = false
        mockState.interactName = "Herrero"
        INTERACTION:ResetInteraction("Body")
        GAMEPAD_INTERACTION:ResetInteraction("Body")
        AssertEqual(keyboardTitle:IsHidden(), true, "Keyboard interact title hidden for NPC")
        AssertEqual(keyboardTitle:GetText(), "", "Keyboard interact title text cleared for NPC")
        AssertEqual(gamepadTitle:IsHidden(), true, "Gamepad interact title hidden for NPC")
        AssertEqual(gamepadTitle:GetText(), "", "Gamepad interact title text cleared for NPC")

        keyboardTitle:SetText("Otro PNJ")
        gamepadTitle:SetText("Otro PNJ")
        AssertEqual(keyboardTitle:GetText(), "", "Direct keyboard title update suppressed for NPC")
        AssertEqual(gamepadTitle:GetText(), "", "Direct gamepad title update suppressed for NPC")

        mockState.interactIsPlayer = true
        mockState.interactName = "Jugador"
        INTERACTION:ResetInteraction("Body")
        GAMEPAD_INTERACTION:ResetInteraction("Body")
        AssertEqual(keyboardTitle:IsHidden(), false, "Keyboard interact title visible for player")
        AssertEqual(keyboardTitle:GetText(), "Jugador", "Keyboard interact title shows player name")
        AssertEqual(gamepadTitle:IsHidden(), false, "Gamepad interact title visible for player")
        AssertEqual(gamepadTitle:GetText(), "Jugador", "Gamepad interact title shows player name")

        mockState.interactIsPlayer = false
        mockState.interactName = "Herrero"
        INTERACTION:ResetInteraction("Body")
        AssertEqual(keyboardTitle:IsHidden(), true, "Keyboard interact title hidden again for NPC")
        IM:SetHideNpcIdentityEnabled(false)
        AssertEqual(keyboardTitle:IsHidden(), false, "Disabling restores keyboard title visibility")
        AssertEqual(gamepadTitle:IsHidden(), false, "Disabling restores gamepad title visibility")
        AssertEqual(keyboardTitle:GetText(), "Herrero", "Disabling restores latest suppressed keyboard title text")
    end)

    RunTest("Issue #583: hide NPC identity restores without mutating setting on logout, deactivation, finish, failure, or abandon", function()
        ResetNpcIdentityTestState()
        local repo = RPQuest.QuestRepository
        local IM = RPQuest.ImmersionManager

        local function AssertNpcIdentityRestored(messagePrefix)
            AssertEqual(repo:GetSetting("hideNpcIdentity"), true, messagePrefix .. " preserves local hideNpcIdentity")
            for index, id in ipairs(NAMEPLATE_IDS) do
                AssertEqual(mockState.nameplateSettings[id], tostring(10 + index), messagePrefix .. " restores nameplates")
            end
            AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), false, messagePrefix .. " restores reticleover frame")
            AssertEqual(mockState.reticleContext:IsHidden(), false, messagePrefix .. " restores reticle context")
        end

        IM:SetHideNpcIdentityEnabled(true)
        EVENT_MANAGER:FireEvent(EVENT_LOGOUT_DEFERRED)
        AssertNpcIdentityRestored("Logout")

        IM:SetHideNpcIdentityEnabled(true)
        EVENT_MANAGER:FireEvent(EVENT_PLAYER_DEACTIVATED)
        AssertEqual(repo:GetSetting("hideNpcIdentity"), true, "Player deactivated preserves hideNpcIdentity in SavedVariables")
        for index, id in ipairs(NAMEPLATE_IDS) do
            AssertEqual(mockState.nameplateSettings[id], tostring(10 + index), "Player deactivated temporarily restores nameplates")
        end
        EVENT_MANAGER:FireEvent(EVENT_PLAYER_ACTIVATED)
        for _, id in ipairs(NAMEPLATE_IDS) do
            AssertEqual(mockState.nameplateSettings[id], tostring(NAMEPLATE_CHOICE_NEVER), "Player activated re-applies nameplates hidden")
        end

        local q1 = CreateActiveQuest(repo, "NPC Active One")
        IM:SetHideNpcIdentityEnabled(true)
        repo:SetActiveQuest(nil)
        AssertNpcIdentityRestored("Deactivating active quest")

        local q2 = CreateActiveQuest(repo, "NPC Active Two")
        IM:SetHideNpcIdentityEnabled(true)
        RPQuest.QuestLifecycle:FinalizeCompletedQuest(repo, q2)
        AssertNpcIdentityRestored("Completing active quest")

        local q3 = CreateActiveQuest(repo, "NPC Active Three")
        IM:SetHideNpcIdentityEnabled(true)
        RPQuest.QuestLifecycle:FinalizeFailedQuest(repo, q3)
        AssertNpcIdentityRestored("Failing active quest")

        local q4 = CreateActiveQuest(repo, "NPC Active Four")
        IM:SetHideNpcIdentityEnabled(true)
        repo:DeleteQuest(q4.id)
        AssertNpcIdentityRestored("Abandoning active quest")
        AssertTrue(q1 ~= nil, "Helper created first active quest")
    end)

    RunTest("Issue #585: Left column footer exposes local hide NPC identity toggle independently from RP mode", function()
        ResetNpcIdentityTestState()
        local repo = RPQuest.QuestRepository
        local IM = RPQuest.ImmersionManager
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        local q = CreateActiveQuest(repo, "Detail Hide NPC")
        tab:SelectQuest(q.id)
        tab:Refresh()
        AssertTrue(tab.hideNpcIdentityRow ~= nil, "Left column footer has hide NPC identity row")
        AssertEqual(tab.hideNpcIdentityRow:IsHidden(), false, "Hide NPC identity row visible in left column footer")
        AssertEqual(ZO_CheckButton_IsChecked(tab.hideNpcIdentityRow._chk), false, "Hide NPC identity checkbox reflects setting off")
        AssertEqual(
            tab.hideNpcIdentityRow._chk._labelText,
            RPQuest.Locale:Get("HIDE_NPC_IDENTITY_STATE_OFF"),
            "Hide NPC identity label shows off state"
        )

        ZO_CheckButton_OnClicked(tab.hideNpcIdentityRow._chk)
        AssertEqual(repo:GetSetting("hideNpcIdentity"), true, "Left column checkbox enables hideNpcIdentity")
        AssertEqual(IM:IsHideNpcIdentityEnabled(), true, "Left column checkbox enables ImmersionManager hide NPC identity")
        AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), true, "Left column checkbox hides NPC reticleover name immediately")
        AssertEqual(
            tab.hideNpcIdentityRow._chk._labelText,
            RPQuest.Locale:Get("HIDE_NPC_IDENTITY_STATE_ON"),
            "Hide NPC identity label shows on state"
        )
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Hide NPC identity toggle is independent from rpModeEnabled")
        ZO_CheckButton_OnClicked(tab.hideNpcIdentityRow._chk)
        AssertEqual(repo:GetSetting("hideNpcIdentity"), false, "Left column checkbox disables hideNpcIdentity")
        AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), false, "Left column checkbox restores NPC reticleover name")
        IM:SetHideNpcIdentityEnabled(false)
    end)

    RunTest("Issue #576: RP mode keybind updates open journal checkbox and label without requiring Refresh", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        local q = CreateActiveQuest(repo, "Keybind Sync Quest")
        RPQuest.ImmersionManager:Initialize()
        RPQuest.ImmersionManager:SetRpModeEnabled(false)

        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:SelectQuest(q.id)
        tab:Refresh()
        AssertEqual(ZO_CheckButton_IsChecked(tab.rpModeRow._chk), false, "RP mode checkbox starts off")
        AssertEqual(tab.rpModeRow._chk._labelText, RPQuest.Locale:Get("RP_MODE_STATE_OFF"), "RP mode label starts off")

        AssertEqual(RPQuest:OnToggleRpModeKeybind(), true, "Keybind enables RP mode")
        AssertEqual(ZO_CheckButton_IsChecked(tab.rpModeRow._chk), true, "Keybind syncs open journal checkbox")
        AssertEqual(tab.rpModeRow._chk._labelText, RPQuest.Locale:Get("RP_MODE_STATE_ON"), "Keybind syncs open journal label")
        AssertEqual(RPQuest:OnToggleRpModeKeybind(), false, "Keybind disables RP mode")
        AssertEqual(ZO_CheckButton_IsChecked(tab.rpModeRow._chk), false, "Keybind syncs open journal checkbox off")
        AssertEqual(tab.rpModeRow._chk._labelText, RPQuest.Locale:Get("RP_MODE_STATE_OFF"), "Keybind syncs open journal label off")
    end)

    RunTest("Issue #576: restoring reticle context keeps previous hidden state when reticle points at empty space", function()
        ResetNpcIdentityTestState()
        local IM = RPQuest.ImmersionManager
        IM:SetHideNpcIdentityEnabled(true)
        mockState.reticleContextText = "Bandido"
        RETICLE:TryHandlingInteraction()
        AssertEqual(mockState.reticleContext:IsHidden(), true, "Reticle context hidden over NPC")
        AssertEqual(mockState.reticleContext:GetText(), "", "Reticle context text cleared over NPC")

        mockState.reticleExists = false
        mockState.reticleIsPlayer = false
        mockState.reticleContextText = ""
        EVENT_MANAGER:FireEvent(EVENT_RETICLE_TARGET_CHANGED)
        AssertEqual(mockState.reticleContext:IsHidden(), true, "Restoring with empty reticle keeps context hidden")
        AssertEqual(mockState.reticleContext:GetText(), "Bandido", "Last suppressed text restored without being shown")
    end)

    RunTest("Issue #576: dialog title hook discards stale snapshot and shows new text when hideNpcIdentity is off", function()
        ResetNpcIdentityTestState()
        local IM = RPQuest.ImmersionManager
        local writes = {}
        local title = CreateControl("RPQuestTestDialogTitleDeactivate", GuiRoot, CT_LABEL)
        local baseSetText = title.SetText
        title.SetText = function(self, text)
            table.insert(writes, text)
            return baseSetText(self, text)
        end
        local previousTitleControl = INTERACTION.titleControl
        INTERACTION.titleControl = title
        IM:EnsureNpcIdentityHooks()
        title:SetHidden(true)
        mockState.interactExists = true
        mockState.interactIsPlayer = false
        mockState.interactName = "Herrero"
        IM:SetHideNpcIdentityEnabled(true)
        title:SetText("Herrero")
        AssertEqual(title:IsHidden(), true, "Dialog title hidden for NPC")
        AssertEqual(title:GetText(), "", "Dialog title cleared for NPC")

        writes = {}
        IM._hideNpcIdentity = false
        title:SetText("Nuevo")
        INTERACTION.titleControl = previousTitleControl
        AssertEqual(title:GetText(), "Nuevo", "New dialog title text applied")
        AssertEqual(title:IsHidden(), false, "Dialog title shown after hideNpcIdentity is off")
        AssertEqual(#writes, 1, "Stale snapshot text is not rewritten before the new text")
        AssertEqual(writes[1], "Nuevo", "Only the new text is written")
    end)

    RunTest("Issue #581: nameplateSnapshot persists across reload and reticleover always restores visible for active target", function()
        ResetNpcIdentityTestState()
        local repo = RPQuest.QuestRepository
        local IM = RPQuest.ImmersionManager

        -- Simulate reticleover labels hidden before enabling hideNpcIdentity
        mockState.reticleExists = true
        mockState.reticleIsPlayer = false
        mockState.reticleFrame.nameLabel:SetHidden(true)
        mockState.reticleFrame.healthBar:SetHidden(true)
        mockState.reticleFrame.levelLabel:SetHidden(true)

        IM:SetHideNpcIdentityEnabled(true)
        local persisted = repo:GetSetting("nameplateSnapshot")
        AssertTrue(type(persisted) == "table", "nameplateSnapshot persisted in SavedVariables")

        -- Simulate /reloadui losing in-memory snapshot while setting stays true
        IM._nameplateSnapshot = nil
        IM:Initialize()
        for _, id in ipairs(NAMEPLATE_IDS) do
            AssertEqual(mockState.nameplateSettings[id], tostring(NAMEPLATE_CHOICE_NEVER), "Reload keeps nameplates hidden without overwriting snapshot")
        end

        -- Completing/disabling restores exact original settings and shows reticleover controls
        IM:SetHideNpcIdentityEnabled(false)
        AssertEqual(repo:GetSetting("nameplateSnapshot"), nil, "nameplateSnapshot cleared on restore")
        for index, id in ipairs(NAMEPLATE_IDS) do
            AssertEqual(mockState.nameplateSettings[id], tostring(10 + index), "Original nameplate restored from persisted snapshot")
        end
        AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), false, "reticleover nameLabel restored visible")
        AssertEqual(mockState.reticleFrame.healthBar:IsHidden(), false, "reticleover healthBar restored visible")
        AssertEqual(mockState.reticleFrame.levelLabel:IsHidden(), false, "reticleover levelLabel restored visible")

        -- Orphaned snapshot with hideNpcIdentity=false is auto-restored and cleared on Initialize()
        local orphan = {}
        for index, id in ipairs(NAMEPLATE_IDS) do
            orphan[id] = tostring(30 + index)
            mockState.nameplateSettings[id] = tostring(NAMEPLATE_CHOICE_NEVER)
        end
        repo:SetSetting("hideNpcIdentity", false)
        repo:SetSetting("nameplateSnapshot", orphan)
        IM._nameplateSnapshot = nil
        IM:Initialize()
        AssertEqual(repo:GetSetting("nameplateSnapshot"), nil, "Orphaned snapshot cleared on Initialize")
        for index, id in ipairs(NAMEPLATE_IDS) do
            AssertEqual(mockState.nameplateSettings[id], tostring(30 + index), "Orphaned nameplate restored on Initialize")
        end
    end)
end
