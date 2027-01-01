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

    RunTest("Issue #572: ImmersionManager toggles SetGuiHidden and persists local rpModeEnabled", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        RPQuest.ImmersionManager:Initialize()
        RPQuest.ImmersionManager:SetRpModeEnabled(false)
        mockState.guiHiddenCalls = {}

        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), false, "RP mode starts disabled")
        AssertEqual(RPQuest.ImmersionManager:SetRpModeEnabled(true), true, "SetRpModeEnabled(true) enables mode")
        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), true, "RP mode reports enabled")
        AssertEqual(repo:GetSetting("rpModeEnabled"), true, "rpModeEnabled persisted in settings")
        AssertEqual(mockState.guiHidden, true, "SetGuiHidden('ingame', true) applied")
        AssertEqual(#mockState.guiHiddenCalls, 1, "SetGuiHidden called once on enable")
        AssertEqual(mockState.guiHiddenCalls[1].usage, "ingame", "SetGuiHidden uses ingame usage")
        AssertEqual(mockState.guiHiddenCalls[1].hidden, true, "SetGuiHidden hides GUI")

        mockState.guiHiddenCalls = {}
        AssertEqual(RPQuest:OnToggleRpModeKeybind(), false, "Keybind toggles RP mode off")
        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), false, "RP mode disabled after keybind")
        AssertEqual(repo:GetSetting("rpModeEnabled"), false, "rpModeEnabled persisted false after toggle")
        AssertEqual(mockState.guiHidden, false, "SetGuiHidden('ingame', false) restored")
        AssertEqual(#mockState.guiHiddenCalls, 1, "SetGuiHidden called once on disable")
        AssertEqual(mockState.guiHiddenCalls[1].usage, "ingame", "SetGuiHidden restore uses ingame usage")
        AssertEqual(mockState.guiHiddenCalls[1].hidden, false, "SetGuiHidden restore shows GUI")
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

        -- Player deactivated / UI reload
        RPQuest.ImmersionManager:SetRpModeEnabled(true)
        AssertEqual(mockState.guiHidden, true, "GUI hidden before player deactivated")
        EVENT_MANAGER:FireEvent(EVENT_PLAYER_DEACTIVATED)
        AssertEqual(mockState.guiHidden, false, "Player deactivated restores GUI")
        AssertEqual(RPQuest.ImmersionManager:IsRpModeEnabled(), false, "Player deactivated disables RP mode")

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

    RunTest("Issue #572: Announcements configures SetDrawWhenGuiHidden when available and tolerates missing method", function()
        local Announcements = RPQuest.Announcements
        local origControl = LORE_READER.control
        local called = 0
        LORE_READER.control = {
            SetDrawWhenGuiHidden = function(_self, value)
                if value == true then
                    called = called + 1
                end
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
        AssertEqual(called, 1, "LORE_READER control receives SetDrawWhenGuiHidden(true)")

        LORE_READER.control = {}
        AssertTrue(Announcements:ShowQuestParchment(quest, { autoOpen = false }) == true, "Quest parchment opens when control lacks SetDrawWhenGuiHidden")
        LORE_READER.control = origControl

        Announcements:ShowCoopTetherCountdown("Partner", 10)
        AssertTrue(
            Announcements._coopCountdownControl ~= nil
                and Announcements._coopCountdownControl._drawWhenGuiHidden == true,
            "RPQuest countdown top-level control draws when GUI hidden"
        )
        Announcements:HideCoopTetherCountdown()
    end)
end
