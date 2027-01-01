-- ============================================================================
-- RPQuest Test Suite: RP Mode & Immersion Manager Suites (Issue #572)
-- ============================================================================
return function(T)
    local RunTest = T.RunTest
    local AssertEqual = T.AssertEqual
    local AssertTrue = T.AssertTrue
    local mockState = T.mockState

    local function CreateActiveQuest(repo, title)
        repo:ResetDraft()
        repo:SetDraftCapturedTarget({
            targetName = "Bandit",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        local quest = repo:SaveDraft(title or "RP Mission", "Description.")
        repo:SetActiveQuest(quest.id)
        return quest
    end

    RunTest("Issue #572: recommendRpMode defaults, draft/quest persistence, and local rpModeEnabled preference default", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "rpModeEnabled local preference defaults to false")
        local draft = repo:GetDraft()
        AssertEqual(draft.recommendRpMode, false, "Draft recommendRpMode defaults to false")

        repo:SetDraftCapturedTarget({
            targetName = "Bandit",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        repo:UpdateDraftFields({ recommendRpMode = true })
        AssertEqual(repo:GetDraft().recommendRpMode, true, "UpdateDraftFields stores recommendRpMode")
        local quest = repo:SaveDraft("RP Mode Test", "Description.")
        AssertEqual(quest.recommendRpMode, true, "Saved quest preserves recommendRpMode=true")

        repo:LoadQuestIntoDraft(quest.id)
        AssertEqual(repo:GetDraft().recommendRpMode, true, "LoadQuestIntoDraft restores recommendRpMode")

        local duplicate = repo:DuplicateQuest(quest.id)
        AssertEqual(duplicate.recommendRpMode, true, "DuplicateQuest preserves recommendRpMode")

        local defaultQuest = repo:BuildQuestRecord(999, "Default RP", "Desc", {}, {}, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        AssertEqual(defaultQuest.recommendRpMode, false, "BuildQuestRecord defaults recommendRpMode to false")
    end)

    RunTest("Issue #572: ShareCodec serializes recommendRpMode and never serializes local rpModeEnabled", function()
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
            recommendRpMode = true,
            rpModeEnabled = true,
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
        AssertEqual(decoded.recommendRpMode, true, "recommendRpMode=true round-trips")
        AssertEqual(decoded.rpModeEnabled, nil, "rpModeEnabled local preference is never serialized")
        AssertEqual(decoded.targets[1].mapId, 45, "Target map override preserved alongside recommendRpMode")
        AssertEqual(
            RPQuest.ShareCodec:ComputeQuestSignature(quest),
            RPQuest.ShareCodec:ComputeQuestSignature(decoded),
            "Quest signature matches with recommendRpMode and target map override"
        )

        quest.recommendRpMode = false
        local codeOff, encOffErr = RPQuest.ShareCodec:EncodeQuest(quest)
        AssertTrue(codeOff ~= nil, "EncodeQuest with recommendRpMode=false succeeds: " .. tostring(encOffErr))
        local decodedOff = RPQuest.ShareCodec:DecodeQuest(codeOff)
        AssertTrue(decodedOff ~= nil, "DecodeQuest with recommendRpMode=false succeeds")
        AssertEqual(decodedOff.recommendRpMode, false, "recommendRpMode=false round-trips")
    end)

    RunTest("Issue #572/#577: ImmersionManager toggles HUD fragment SetHiddenForReason and persists local rpModeEnabled", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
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

    RunTest("Issue #572: ImmersionManager restores GUI on logout, deactivation, active mission end, or abandon", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        RPQuest.ImmersionManager:Initialize()

        -- Logout deferred
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        AssertEqual(mockState.guiHidden, true, "GUI hidden before logout")
        EVENT_MANAGER:FireEvent(EVENT_LOGOUT_DEFERRED)
        AssertEqual(mockState.guiHidden, false, "Logout restores GUI")
        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), false, "Logout disables RP mode")
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Logout clears rpModeEnabled")

        -- Player deactivated / loading screen: temporarily restores GUI, preserves rpModeEnabled across reloadui/zoning
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        AssertEqual(mockState.guiHidden, true, "GUI hidden before player deactivated")
        EVENT_MANAGER:FireEvent(EVENT_PLAYER_DEACTIVATED)
        AssertEqual(mockState.guiHidden, false, "Player deactivated temporarily restores GUI")
        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), true, "Player deactivated preserves RP mode setting")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Player deactivated preserves rpModeEnabled in SavedVariables")
        EVENT_MANAGER:FireEvent(EVENT_PLAYER_ACTIVATED)
        AssertEqual(mockState.guiHidden, true, "Player activated re-applies RP mode")

        -- Deactivating active quest
        local q1 = CreateActiveQuest(repo, "Active One")
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        repo:SetActiveQuest(nil)
        AssertEqual(mockState.guiHidden, false, "Deactivating active quest restores GUI")
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Deactivating active quest disables RP mode")

        -- Completing active quest
        local q2 = CreateActiveQuest(repo, "Active Two")
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        RPQuest.QuestLifecycle:FinalizeCompletedQuest(repo, q2)
        AssertEqual(mockState.guiHidden, false, "Completing active quest restores GUI")
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Completing active quest disables RP mode")

        -- Failing active quest
        local q3 = CreateActiveQuest(repo, "Active Three")
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        RPQuest.QuestLifecycle:FinalizeFailedQuest(repo, q3)
        AssertEqual(mockState.guiHidden, false, "Failing active quest restores GUI")
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Failing active quest disables RP mode")

        -- Abandoning/deleting active quest
        local q4 = CreateActiveQuest(repo, "Active Four")
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        repo:DeleteQuest(q4.id)
        AssertEqual(mockState.guiHidden, false, "Abandoning active quest restores GUI")
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Abandoning active quest disables RP mode")

        AssertTrue(q1 ~= nil, "Helper created first active quest")
    end)

    RunTest("Issue #572: Detail pane and editor expose RP mode toggles and recommendation", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        RPQuest.ImmersionManager:Initialize()
        RPQuest.ImmersionManager:SetRpModeEnabled(false)

        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        tab:OpenCreateEditor()
        AssertTrue(tab.chkRecommendRpMode ~= nil, "Editor has recommendRpMode checkbox")
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkRecommendRpMode), false, "recommendRpMode checkbox starts unchecked")
        ZO_CheckButton_OnClicked(tab.chkRecommendRpMode)
        AssertEqual(repo:GetDraft().recommendRpMode, true, "Clicking editor checkbox enables recommendRpMode")
        ZO_CheckButton_OnClicked(tab.chkRecommendRpMode)
        AssertEqual(repo:GetDraft().recommendRpMode, false, "Clicking editor checkbox disables recommendRpMode")

        local q = CreateActiveQuest(repo, "Detail RP")
        repo:UpdateDraftFields({ recommendRpMode = true })
        q.recommendRpMode = true
        tab:SelectQuest(q.id)
        tab:Refresh()
        AssertTrue(tab.rpModeRow ~= nil, "Detail pane has RP mode row")
        AssertEqual(tab.rpModeRow:IsHidden(), false, "Detail RP mode row visible for selected quest")
        AssertEqual(ZO_CheckButton_IsChecked(tab.rpModeRow._chk), false, "Detail RP mode checkbox starts off")
        AssertEqual(tab.rpModeRow._chk._labelText, RPQuest.Locale:Get("RP_MODE_STATE_OFF"), "Detail RP mode label shows off state")
        AssertTrue(
            tab.detailMissionText:GetText():find(RPQuest.Locale:Get("DETAIL_RP_MODE_RECOMMENDED"), 1, true) ~= nil,
            "Detail mission text shows RP mode recommendation"
        )

        mockState.guiHiddenCalls = {}
        ZO_CheckButton_OnClicked(tab.rpModeRow._chk)
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "Detail checkbox enables rpModeEnabled")
        AssertEqual(mockState.guiHidden, true, "Detail toggle hides GUI")
        AssertEqual(tab.rpModeRow._chk._labelText, RPQuest.Locale:Get("RP_MODE_STATE_ON"), "Detail RP mode label shows on state")
        ZO_CheckButton_OnClicked(tab.rpModeRow._chk)
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Detail checkbox disables rpModeEnabled")
        AssertEqual(mockState.guiHidden, false, "Detail toggle restores GUI")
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

    RunTest("Issue #573: recommendHideNpcIdentity defaults, draft/quest persistence, and local hideNpcIdentity preference default", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        AssertEqual(repo:GetSetting("hideNpcIdentity"), false, "hideNpcIdentity local preference defaults to false")
        local draft = repo:GetDraft()
        AssertEqual(draft.recommendHideNpcIdentity, false, "Draft recommendHideNpcIdentity defaults to false")

        repo:SetDraftCapturedTarget({
            targetName = "Bandit",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        repo:UpdateDraftFields({ recommendHideNpcIdentity = true })
        AssertEqual(repo:GetDraft().recommendHideNpcIdentity, true, "UpdateDraftFields stores recommendHideNpcIdentity")
        local quest = repo:SaveDraft("Hide Identity Test", "Description.")
        AssertEqual(quest.recommendHideNpcIdentity, true, "Saved quest preserves recommendHideNpcIdentity=true")

        repo:LoadQuestIntoDraft(quest.id)
        AssertEqual(repo:GetDraft().recommendHideNpcIdentity, true, "LoadQuestIntoDraft restores recommendHideNpcIdentity")

        local duplicate = repo:DuplicateQuest(quest.id)
        AssertEqual(duplicate.recommendHideNpcIdentity, true, "DuplicateQuest preserves recommendHideNpcIdentity")

        local defaultQuest = repo:BuildQuestRecord(998, "Default NPC", "Desc", {}, {}, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        AssertEqual(defaultQuest.recommendHideNpcIdentity, false, "BuildQuestRecord defaults recommendHideNpcIdentity to false")
    end)

    RunTest("Issue #573: ShareCodec serializes recommendHideNpcIdentity and never serializes local hideNpcIdentity", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())

        local quest = {
            title = "Hide Identity Quest",
            description = "Immersive quest",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
            areaCenterX = 0.5,
            areaCenterY = 0.5,
            areaRadius = 0.075,
            recommendRpMode = true,
            recommendHideNpcIdentity = true,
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
        AssertEqual(decoded.recommendHideNpcIdentity, true, "recommendHideNpcIdentity=true round-trips")
        AssertEqual(decoded.recommendRpMode, true, "recommendRpMode=true preserved alongside recommendHideNpcIdentity")
        AssertEqual(decoded.hideNpcIdentity, nil, "hideNpcIdentity local preference is never serialized")
        AssertEqual(decoded.targets[1].mapId, 45, "Target map override preserved alongside extFlags3 bits")
        AssertEqual(
            RPQuest.ShareCodec:ComputeQuestSignature(quest),
            RPQuest.ShareCodec:ComputeQuestSignature(decoded),
            "Quest signature matches with recommendHideNpcIdentity"
        )

        quest.recommendHideNpcIdentity = false
        quest.recommendRpMode = false
        local codeOff, encOffErr = RPQuest.ShareCodec:EncodeQuest(quest)
        AssertTrue(codeOff ~= nil, "EncodeQuest with recommendHideNpcIdentity=false succeeds: " .. tostring(encOffErr))
        local decodedOff = RPQuest.ShareCodec:DecodeQuest(codeOff)
        AssertTrue(decodedOff ~= nil, "DecodeQuest with recommendHideNpcIdentity=false succeeds")
        AssertEqual(decodedOff.recommendHideNpcIdentity, false, "recommendHideNpcIdentity=false round-trips")
    end)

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

    RunTest("Issue #573: hide NPC identity restores on logout, deactivation, finish, failure, and abandon", function()
        ResetNpcIdentityTestState()
        local repo = RPQuest.QuestRepository
        local IM = RPQuest.ImmersionManager

        local function AssertNpcIdentityRestored(messagePrefix)
            AssertEqual(repo:GetSetting("hideNpcIdentity"), false, messagePrefix .. " clears local hideNpcIdentity")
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

    RunTest("Issue #573: Detail pane and editor expose hide NPC identity toggle and recommendation", function()
        ResetNpcIdentityTestState()
        local repo = RPQuest.QuestRepository
        local IM = RPQuest.ImmersionManager
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        tab:OpenCreateEditor()
        AssertTrue(tab.chkRecommendHideNpcIdentity ~= nil, "Editor has recommendHideNpcIdentity checkbox")
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkRecommendHideNpcIdentity), false, "recommendHideNpcIdentity checkbox starts unchecked")
        ZO_CheckButton_OnClicked(tab.chkRecommendHideNpcIdentity)
        AssertEqual(repo:GetDraft().recommendHideNpcIdentity, true, "Clicking editor checkbox enables recommendHideNpcIdentity")
        ZO_CheckButton_OnClicked(tab.chkRecommendHideNpcIdentity)
        AssertEqual(repo:GetDraft().recommendHideNpcIdentity, false, "Clicking editor checkbox disables recommendHideNpcIdentity")

        local q = CreateActiveQuest(repo, "Detail Hide NPC")
        q.recommendHideNpcIdentity = true
        tab:SelectQuest(q.id)
        tab:Refresh()
        AssertTrue(tab.hideNpcIdentityRow ~= nil, "Detail pane has hide NPC identity row")
        AssertEqual(tab.hideNpcIdentityRow:IsHidden(), false, "Detail hide NPC identity row visible for selected quest")
        AssertEqual(ZO_CheckButton_IsChecked(tab.hideNpcIdentityRow._chk), false, "Detail hide NPC identity checkbox starts off")
        AssertEqual(
            tab.hideNpcIdentityRow._chk._labelText,
            RPQuest.Locale:Get("HIDE_NPC_IDENTITY_STATE_OFF"),
            "Detail hide NPC identity label shows off state"
        )
        AssertTrue(
            tab.detailMissionText:GetText():find(RPQuest.Locale:Get("DETAIL_HIDE_NPC_IDENTITY_RECOMMENDED"), 1, true) ~= nil,
            "Detail mission text shows hide NPC identity recommendation"
        )

        ZO_CheckButton_OnClicked(tab.hideNpcIdentityRow._chk)
        AssertEqual(repo:GetSetting("hideNpcIdentity"), true, "Detail checkbox enables hideNpcIdentity")
        AssertEqual(IM:IsHideNpcIdentityEnabled(), true, "Detail checkbox enables ImmersionManager hide NPC identity")
        AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), true, "Detail checkbox hides NPC reticleover name immediately")
        AssertEqual(
            tab.hideNpcIdentityRow._chk._labelText,
            RPQuest.Locale:Get("HIDE_NPC_IDENTITY_STATE_ON"),
            "Detail hide NPC identity label shows on state"
        )
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "Hide NPC identity toggle is independent from rpModeEnabled")
        ZO_CheckButton_OnClicked(tab.hideNpcIdentityRow._chk)
        AssertEqual(repo:GetSetting("hideNpcIdentity"), false, "Detail checkbox disables hideNpcIdentity")
        AssertEqual(mockState.reticleFrame.nameLabel:IsHidden(), false, "Detail checkbox restores NPC reticleover name")
        IM:SetHideNpcIdentityEnabled(false)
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
