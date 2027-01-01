-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0005-separacion-misiones-preparacion-y-juego.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0019-protocolo-world-profile-rpqw1-y-sincronizacion-correo.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.JournalQuestList = {}
local JournalQuestList = Addon.JournalQuestList

local PANEL_NAME = Addon.JournalWidgets.PANEL_NAME
local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton
local Accordion = Addon.JournalAccordion
local QUEST_SECTIONS = Accordion.QUEST_SECTIONS
local SECTION_DEFINITIONS = Accordion.SECTION_DEFINITIONS
local ROW_STEP = Accordion.ROW_STEP
local LIST_WIDTH = Accordion.LIST_WIDTH
local ROLE_MODE = Addon.Constants.JOURNAL_ROLE_MODE
local MASTER_SECTIONS = {
    preparing = true,
    sent = true,
}

function JournalQuestList:GetRoleModeForSection(sectionKey)
    if sectionKey and MASTER_SECTIONS[sectionKey] then
        return ROLE_MODE.MASTER
    end
    return ROLE_MODE.PLAY
end

function JournalQuestList:IsSectionInRoleMode(sectionKey, roleMode)
    return self:GetRoleModeForSection(sectionKey) == (roleMode or ROLE_MODE.PLAY)
end

local function FindFirstQuestInRole(list, tab, roleMode, allQuests)
    local buckets = list:PartitionQuestsBySection(allQuests)
    local openKey = list:GetExpandedSectionKey(tab)
    if openKey and list:IsSectionInRoleMode(openKey, roleMode) and buckets[openKey] and #buckets[openKey] > 0 then
        return buckets[openKey][1].id
    end
    for _, key in ipairs(QUEST_SECTIONS) do
        if list:IsSectionInRoleMode(key, roleMode) and buckets[key] and #buckets[key] > 0 then
            return buckets[key][1].id
        end
    end
    return nil
end

function JournalQuestList:SetRoleMode(tab, roleMode, skipRefresh)
    local targetMode = (roleMode == ROLE_MODE.MASTER) and ROLE_MODE.MASTER or ROLE_MODE.PLAY
    local prevMode = tab.journalRoleMode or ROLE_MODE.PLAY
    local VIEW_MODE = Addon.JournalWidgets.VIEW_MODE

    if not skipRefresh and prevMode ~= targetMode then
        if tab.viewMode == VIEW_MODE.EDITOR and tab.AutoPreserveDraft then
            tab:AutoPreserveDraft()
        end
        tab.roleUiState = tab.roleUiState or {}
        tab.roleUiState[prevMode] = {
            selectedQuestId = tab.selectedQuestId,
            viewMode = tab.viewMode or VIEW_MODE.DETAIL,
            sectionKey = self:GetExpandedSectionKey(tab),
            activeEditorTab = tab.activeEditorTab,
            activeDialogueTab = tab.activeDialogueTab,
        }
    end

    tab.journalRoleMode = targetMode
    if skipRefresh then
        if tab.collapsedSections then
            local currentOpen = self:GetExpandedSectionKey(tab)
            if not currentOpen or not self:IsSectionInRoleMode(currentOpen, targetMode) then
                local fallbackSection = (targetMode == ROLE_MODE.MASTER) and "preparing" or "missions"
                self:ExpandOnlySection(tab, fallbackSection)
            end
        end
        return
    end

    local saved = (prevMode ~= targetMode and tab.roleUiState) and tab.roleUiState[targetMode] or nil
    local restoredViewMode = VIEW_MODE.DETAIL
    local restoredQuestId = nil
    local restoredSectionKey = nil

    if saved then
        if saved.sectionKey and self:IsValidSectionKey(saved.sectionKey) and self:IsSectionInRoleMode(saved.sectionKey, targetMode) then
            restoredSectionKey = saved.sectionKey
        end
        if saved.selectedQuestId and Addon.QuestRepository then
            local savedQuest = Addon.QuestRepository:GetQuestById(saved.selectedQuestId)
            local savedKey = savedQuest and self:GetQuestSectionKey(savedQuest) or nil
            if savedKey and self:IsSectionInRoleMode(savedKey, targetMode) then
                restoredQuestId = savedQuest.id
                restoredSectionKey = savedKey
            end
        end
        if targetMode == ROLE_MODE.MASTER and saved.viewMode == VIEW_MODE.EDITOR and restoredQuestId ~= nil then
            restoredViewMode = VIEW_MODE.EDITOR
        elseif saved.viewMode == VIEW_MODE.MAIL_SEND and restoredQuestId ~= nil then
            restoredViewMode = VIEW_MODE.MAIL_SEND
        end
    end

    if restoredSectionKey and tab.collapsedSections then
        self:ExpandOnlySection(tab, restoredSectionKey)
    elseif tab.collapsedSections then
        local currentOpen = self:GetExpandedSectionKey(tab)
        if not currentOpen or not self:IsSectionInRoleMode(currentOpen, targetMode) then
            local fallbackSection = (targetMode == ROLE_MODE.MASTER) and "preparing" or "missions"
            self:ExpandOnlySection(tab, fallbackSection)
        end
    end

    local currentQuest = (restoredQuestId or tab.selectedQuestId)
        and Addon.QuestRepository
        and Addon.QuestRepository:GetQuestById(restoredQuestId or tab.selectedQuestId)
    local currentKey = currentQuest and self:GetQuestSectionKey(currentQuest) or nil
    if restoredQuestId then
        self:SetSelectedQuestId(tab, restoredQuestId)
    elseif not (currentKey and self:IsSectionInRoleMode(currentKey, targetMode)) and Addon.QuestRepository then
        local allQuests = Addon.QuestRepository:GetAllQuests() or {}
        local nextId = FindFirstQuestInRole(self, tab, targetMode, allQuests)
        self:SetSelectedQuestId(tab, nextId)
        if nextId then
            local nextQuest = Addon.QuestRepository:GetQuestById(nextId)
            local nextKey = self:GetQuestSectionKey(nextQuest)
            if nextKey then
                self:ExpandOnlySection(tab, nextKey)
            end
        end
    end

    if restoredViewMode == VIEW_MODE.EDITOR and restoredQuestId and Addon.QuestRepository then
        local currentDraft = Addon.QuestRepository:GetDraft()
        if not currentDraft or currentDraft.editingQuestId ~= restoredQuestId then
            tab._suppressRepositoryRefresh = true
            local loadedDraft = Addon.QuestRepository:LoadQuestIntoDraft(restoredQuestId)
            tab._suppressRepositoryRefresh = false
            if loadedDraft then
                if saved and saved.activeEditorTab then
                    tab.activeEditorTab = saved.activeEditorTab
                end
                if saved and saved.activeDialogueTab then
                    tab.activeDialogueTab = saved.activeDialogueTab
                end
                if tab.PopulateEditorInputsFromDraft then
                    tab:PopulateEditorInputsFromDraft(loadedDraft, true)
                end
            else
                restoredViewMode = VIEW_MODE.DETAIL
            end
        end
    end

    tab.viewMode = restoredViewMode
    tab._manualSectionKey = nil
    tab._skipRoleAutoSync = true
    tab:Refresh()
end

function JournalQuestList:IsValidSectionKey(sectionKey)
    if not sectionKey then return false end
    for _, key in ipairs(QUEST_SECTIONS) do
        if key == sectionKey then
            return true
        end
    end
    return false
end

function JournalQuestList:SetSelectedQuestId(tab, questId)
    if tab.selectedQuestId ~= questId then
        tab._manualSectionKey = nil
    end
    tab.selectedQuestId = questId
    if Addon.QuestRepository and Addon.QuestRepository.SetLastSelectedQuestId then
        Addon.QuestRepository:SetLastSelectedQuestId(questId)
    end
end

function JournalQuestList:GetExpandedSectionKey(tab)
    if not tab.collapsedSections then return nil end
    for _, key in ipairs(QUEST_SECTIONS) do
        if tab.collapsedSections[key] == false then
            return key
        end
    end
    return nil
end

function JournalQuestList:ExpandOnlySection(tab, sectionKey)
    if not sectionKey or not tab.collapsedSections then return end
    for _, key in ipairs(QUEST_SECTIONS) do
        tab.collapsedSections[key] = (key ~= sectionKey)
    end
    if Addon.QuestRepository and Addon.QuestRepository.SetLastSectionKey then
        Addon.QuestRepository:SetLastSectionKey(sectionKey)
    end
end

function JournalQuestList:GetQuestSectionKey(quest)
    if not quest then return nil end
    if quest.isTutorial == true then
        return "showcase"
    elseif Addon.QuestRepository:IsPreparedQuest(quest) then
        local lifecycle = Addon.QuestRepository:GetQuestLifecycle(quest)
        return (lifecycle == Addon.Constants.QUEST_LIFECYCLE.DRAFT) and "preparing" or "sent"
    elseif Addon.QuestRepository:IsOfferedQuest(quest) then
        return "pending"
    elseif quest.completed then
        return "completed"
    end
    return "missions"
end

function JournalQuestList:PartitionQuestsBySection(allQuests)
    local lifecycles = Addon.Constants.QUEST_LIFECYCLE
    local buckets = {
        showcase = {},
        pending = {},
        missions = {},
        completed = {},
        preparing = {},
        sent = {},
    }
    for _, q in ipairs(allQuests) do
        if q.isTutorial == true then
            table.insert(buckets.showcase, q)
        elseif Addon.QuestRepository:IsPreparedQuest(q) then
            local lifecycle = Addon.QuestRepository:GetQuestLifecycle(q)
            if lifecycle == lifecycles.DRAFT then
                table.insert(buckets.preparing, q)
            else
                table.insert(buckets.sent, q)
            end
        elseif Addon.QuestRepository:IsOfferedQuest(q) then
            table.insert(buckets.pending, q)
        elseif q.completed then
            table.insert(buckets.completed, q)
        else
            table.insert(buckets.missions, q)
        end
    end
    return buckets
end

function JournalQuestList:EnsureExpandedSectionWithQuests(tab, buckets, activeQuest)
    if not tab.collapsedSections then return end
    local roleMode = tab.journalRoleMode or ROLE_MODE.PLAY
    local manualKey = tab._manualSectionKey
    tab._userToggledSection = nil
    if manualKey and self:IsValidSectionKey(manualKey)
        and self:IsSectionInRoleMode(manualKey, roleMode)
        and tab.collapsedSections[manualKey] == false then
        return
    end

    if tab.selectedQuestId then
        local selected = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
        local selectedKey = self:GetQuestSectionKey(selected)
        if selectedKey and self:IsSectionInRoleMode(selectedKey, roleMode)
            and buckets[selectedKey] and #buckets[selectedKey] > 0 then
            if tab.collapsedSections[selectedKey] ~= false then
                self:ExpandOnlySection(tab, selectedKey)
            end
            return
        end
    end

    for _, key in ipairs(QUEST_SECTIONS) do
        if self:IsSectionInRoleMode(key, roleMode) and #buckets[key] > 0 and tab.collapsedSections[key] == false then
            return
        end
    end

    local targetKey = nil
    if activeQuest then
        local activeKey = self:GetQuestSectionKey(activeQuest)
        if activeKey and self:IsSectionInRoleMode(activeKey, roleMode)
            and buckets[activeKey] and #buckets[activeKey] > 0 then
            targetKey = activeKey
        end
    end

    if not targetKey then
        for _, key in ipairs(QUEST_SECTIONS) do
            if self:IsSectionInRoleMode(key, roleMode) and key ~= "showcase" and #buckets[key] > 0 then
                targetKey = key
                break
            end
        end
    end

    if not targetKey then
        targetKey = (roleMode == ROLE_MODE.MASTER) and "preparing" or "showcase"
    end

    self:ExpandOnlySection(tab, targetKey)
end

function JournalQuestList:RestoreUiState(tab)
    tab._manualSectionKey = nil
    tab.roleUiState = {}
    local uiState = Addon.QuestRepository and Addon.QuestRepository.GetJournalUiState and Addon.QuestRepository:GetJournalUiState() or {}
    local savedQuestId = uiState.lastSelectedQuestId
    local savedQuest = (savedQuestId and Addon.QuestRepository and Addon.QuestRepository.GetQuestById)
        and Addon.QuestRepository:GetQuestById(savedQuestId)
        or nil
    local targetSection = (savedQuest and self:GetQuestSectionKey(savedQuest))
        or (self:IsValidSectionKey(uiState.lastSectionKey) and uiState.lastSectionKey)
        or nil
    tab.journalRoleMode = self:GetRoleModeForSection(targetSection)
    tab.collapsedSections = {}
    for _, key in ipairs(QUEST_SECTIONS) do
        tab.collapsedSections[key] = (key ~= targetSection)
    end
    tab.selectedQuestId = savedQuest and savedQuest.id or nil
end

local function EnsureShareWorldProfileDialog()
    if ESO_Dialogs["RPQUEST_SHARE_WORLD_PROFILE"] then
        return
    end
    ESO_Dialogs["RPQUEST_SHARE_WORLD_PROFILE"] = {
        title = { text = Addon.Locale:Get("DLG_SHARE_WORLD_PROFILE_TITLE") },
        mainText = { text = Addon.Locale:Get("DLG_SHARE_WORLD_PROFILE_TEXT") },
        editBox = {
            maxInputCharacters = Addon.Constants.TEXT_LIMITS.ACCOUNT_NAME,
        },
        buttons = {
            {
                requiresTextInput = true,
                text = Addon.Locale:Get("BTN_MAIL_SEND_CONFIRM"),
                callback = function(dialog)
                    local target = ZO_Dialogs_GetEditBoxText(dialog)
                    if target and Addon.MailTransport and Addon.MailTransport.SendWorldProfile then
                        local ok, errKey = Addon.MailTransport:SendWorldProfile(target)
                        if not ok and errKey and Addon.Announcements and Addon.Announcements.ShowAlert then
                            Addon.Announcements:ShowAlert(Addon.Locale:Get(errKey), true)
                        end
                    end
                end,
            },
            { text = SI_DIALOG_CANCEL },
        },
    }
end

function JournalQuestList:BuildLeftColumn(tab, panel)
    local leftCol = WINDOW_MANAGER:CreateControl(PANEL_NAME .. "_LeftCol", panel, CT_CONTROL)
    leftCol:SetDimensions(340, 620)
    leftCol:SetAnchor(TOPLEFT, panel, TOPLEFT, 5, 7)
    leftCol:SetAnchor(BOTTOMLEFT, panel, BOTTOMLEFT, 5, -25)
    tab.leftCol = leftCol

    tab.btnRolePlay = CreateStyledButton(
        PANEL_NAME .. "_RolePlayBtn",
        leftCol,
        160,
        28,
        Addon.Locale:Get("BTN_ROLE_PLAY"),
        function()
            self:SetRoleMode(tab, ROLE_MODE.PLAY)
        end
    )
    tab.btnRolePlay:SetAnchor(TOPLEFT, leftCol, TOPLEFT, 4, 4)
    tab.btnRolePlay:SetHandler("OnMouseEnter", function(ctrl)
        ZO_Tooltips_ShowTextTooltip(ctrl, TOP, Addon.Locale:Get("TOOLTIP_ROLE_PLAY"))
    end)
    tab.btnRolePlay:SetHandler("OnMouseExit", function()
        ZO_Tooltips_HideTextTooltip()
    end)

    tab.btnRoleMaster = CreateStyledButton(
        PANEL_NAME .. "_RoleMasterBtn",
        leftCol,
        160,
        28,
        Addon.Locale:Get("BTN_ROLE_MASTER"),
        function()
            self:SetRoleMode(tab, ROLE_MODE.MASTER)
        end
    )
    tab.btnRoleMaster:SetAnchor(TOPLEFT, leftCol, TOPLEFT, 168, 4)
    tab.btnRoleMaster:SetHandler("OnMouseEnter", function(ctrl)
        ZO_Tooltips_ShowTextTooltip(ctrl, TOP, Addon.Locale:Get("TOOLTIP_ROLE_MASTER"))
    end)
    tab.btnRoleMaster:SetHandler("OnMouseExit", function()
        ZO_Tooltips_HideTextTooltip()
    end)

    tab.newBtn = CreateStyledButton(
        PANEL_NAME .. "_NewBtn",
        leftCol,
        324,
        28,
        Addon.Locale:Get("BTN_NEW_QUEST"),
        function()
            tab:OpenCreateEditor()
        end
    )
    tab.newBtn:SetAnchor(TOPLEFT, leftCol, TOPLEFT, 4, 38)
    tab.newBtn:SetHandler("OnMouseEnter", function(ctrl)
        ZO_Tooltips_ShowTextTooltip(ctrl, TOP, Addon.Locale:Get("TOOLTIP_NEW_QUEST"))
    end)
    tab.newBtn:SetHandler("OnMouseExit", function()
        ZO_Tooltips_HideTextTooltip()
    end)

    tab.shareProfileBtn = CreateStyledButton(
        PANEL_NAME .. "_ShareProfileBtn",
        leftCol,
        324,
        28,
        Addon.Locale:Get("BTN_SHARE_WORLD_PROFILE"),
        function()
            local defaultMaster = ""
            local selected = tab.selectedQuestId and Addon.QuestRepository and Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
            if selected and type(selected.senderDisplayName) == "string" and selected.senderDisplayName ~= "" then
                defaultMaster = selected.senderDisplayName
            end
            ZO_Dialogs_ShowDialog("RPQUEST_SHARE_WORLD_PROFILE", nil, { initialEditText = defaultMaster })
        end
    )
    tab.shareProfileBtn:SetAnchor(TOPLEFT, leftCol, TOPLEFT, 4, 38)
    tab.shareProfileBtn:SetHandler("OnMouseEnter", function(ctrl)
        ZO_Tooltips_ShowTextTooltip(ctrl, TOP, Addon.Locale:Get("TOOLTIP_SHARE_WORLD_PROFILE"))
    end)
    tab.shareProfileBtn:SetHandler("OnMouseExit", function()
        ZO_Tooltips_HideTextTooltip()
    end)

    tab.rowBindings = {}

    local listScroll = WINDOW_MANAGER:CreateControlFromVirtual(PANEL_NAME .. "_ListScroll", leftCol, "ZO_ScrollContainer")
    listScroll:SetDimensions(328, 500)
    listScroll:SetAnchor(TOPLEFT, leftCol, TOPLEFT, 0, 72)
    listScroll:SetAnchor(BOTTOMRIGHT, leftCol, BOTTOMRIGHT, -12, -102)
    listScroll:SetHidden(true)
    tab.listScroll = listScroll

    local listScrollChild = (listScroll.GetNamedChild and listScroll:GetNamedChild("ScrollChild")) or listScroll
    listScrollChild:SetDimensions(LIST_WIDTH, 1)
    tab.listScrollChild = listScrollChild

    Accordion:CreateSections(tab, listScrollChild)

    local function CreateFooterImmersionRow(name, labelText, onToggle, stateOnKey, stateOffKey)
        local row = WINDOW_MANAGER:CreateControl(name, leftCol, CT_CONTROL)
        row:SetDimensions(LIST_WIDTH, 24)

        local label = WINDOW_MANAGER:CreateControl(name .. "_Label", row, CT_LABEL)
        label:SetDimensions(150, 22)
        label:SetAnchor(LEFT, row, LEFT, 0, 0)
        if label.SetFont then label:SetFont("ZoFontWinH4") end
        if label.SetColor then label:SetColor(0.77, 0.76, 0.62, 1) end
        label:SetText(labelText)
        row._label = label

        local chk
        chk = Addon.JournalWidgets.CreateCheckButton(name .. "_Chk", row, "", function(isChecked)
            onToggle(isChecked)
            ZO_CheckButton_SetLabelText(chk, Addon.Locale:Get(isChecked and stateOnKey or stateOffKey))
        end)
        chk:SetAnchor(LEFT, label, RIGHT, 12, 0)
        row._chk = chk
        return row
    end

    local rpModeRow = CreateFooterImmersionRow(
        PANEL_NAME .. "_RpModeRow",
        Addon.Locale:Get("RP_MODE_ROW"),
        function(isChecked)
            if Addon.ImmersionManager then
                Addon.ImmersionManager:SetRpModeEnabled(isChecked)
            end
        end,
        "RP_MODE_STATE_ON",
        "RP_MODE_STATE_OFF"
    )
    rpModeRow:SetAnchor(BOTTOMLEFT, leftCol, BOTTOMLEFT, 4, -70)
    tab.rpModeRow = rpModeRow

    local hideNpcRow = CreateFooterImmersionRow(
        PANEL_NAME .. "_HideNpcIdentityRow",
        Addon.Locale:Get("HIDE_NPC_IDENTITY_ROW"),
        function(isChecked)
            if Addon.ImmersionManager then
                Addon.ImmersionManager:SetHideNpcIdentityEnabled(isChecked)
            end
        end,
        "HIDE_NPC_IDENTITY_STATE_ON",
        "HIDE_NPC_IDENTITY_STATE_OFF"
    )
    hideNpcRow:SetAnchor(BOTTOMLEFT, leftCol, BOTTOMLEFT, 4, -44)
    tab.hideNpcIdentityRow = hideNpcRow

    local chkAutoOpen = Addon.JournalWidgets.CreateCheckButton(
        PANEL_NAME .. "_ChkAutoOpenOnReceive",
        leftCol,
        Addon.Locale:Get("CHK_AUTO_OPEN_ON_RECEIVE"),
        function(isChecked)
            if Addon.QuestRepository then
                Addon.QuestRepository:SetSetting("autoOpenJournalOnReceive", isChecked)
            end
        end
    )
    chkAutoOpen:SetAnchor(BOTTOMLEFT, leftCol, BOTTOMLEFT, 4, -10)
    chkAutoOpen:SetHandler("OnMouseEnter", function(ctrl)
        ZO_Tooltips_ShowTextTooltip(ctrl, TOP, Addon.Locale:Get("TOOLTIP_AUTO_OPEN_ON_RECEIVE"))
    end)
    chkAutoOpen:SetHandler("OnMouseExit", function()
        ZO_Tooltips_HideTextTooltip()
    end)
    local chkLabel = chkAutoOpen.GetNamedChild and chkAutoOpen:GetNamedChild("Label")
    if chkLabel and chkLabel.SetWidth then
        chkLabel:SetWidth(280)
    end
    tab.chkAutoOpenJournalOnReceive = chkAutoOpen

    self:SyncFooterSettings(tab)
    EnsureShareWorldProfileDialog()
end

function JournalQuestList:SyncFooterSettings(tab)
    if not tab then return end
    local repo = Addon.QuestRepository
    if tab.chkAutoOpenJournalOnReceive then
        ZO_CheckButton_SetCheckState(
            tab.chkAutoOpenJournalOnReceive,
            repo and repo:GetSetting("autoOpenJournalOnReceive") == true
        )
    end
    if tab.rpModeRow and tab.rpModeRow._chk then
        local isOn = repo and repo:GetSetting("rpModeEnabled") == true
        ZO_CheckButton_SetCheckState(tab.rpModeRow._chk, isOn)
        ZO_CheckButton_SetLabelText(
            tab.rpModeRow._chk,
            Addon.Locale:Get(isOn and "RP_MODE_STATE_ON" or "RP_MODE_STATE_OFF")
        )
    end
    if tab.hideNpcIdentityRow and tab.hideNpcIdentityRow._chk then
        local isNpcHidden = repo and repo:GetSetting("hideNpcIdentity") == true
        ZO_CheckButton_SetCheckState(tab.hideNpcIdentityRow._chk, isNpcHidden)
        ZO_CheckButton_SetLabelText(
            tab.hideNpcIdentityRow._chk,
            Addon.Locale:Get(isNpcHidden and "HIDE_NPC_IDENTITY_STATE_ON" or "HIDE_NPC_IDENTITY_STATE_OFF")
        )
    end
end

function JournalQuestList:ToggleSection(tab, sectionKey)
    if not sectionKey or not tab.collapsedSections then return end
    local targetRole = self:GetRoleModeForSection(sectionKey)
    if (tab.journalRoleMode or ROLE_MODE.PLAY) ~= targetRole then
        tab.journalRoleMode = targetRole
    end
    if tab.collapsedSections[sectionKey] == false then
        tab._skipRoleAutoSync = true
        tab:RefreshQuestList()
        return
    end
    tab._userToggledSection = sectionKey
    tab._manualSectionKey = sectionKey
    tab._skipRoleAutoSync = true
    self:ExpandOnlySection(tab, sectionKey)
    tab:RefreshQuestList()
end

function JournalQuestList:RefreshQuestList(tab, allQuests, activeQuest)
    if not tab.panel then return end

    allQuests = allQuests or Addon.QuestRepository:GetAllQuests()
    activeQuest = activeQuest or Addon.QuestRepository:GetActiveQuest()
    tab.rowBindings = {}

    if tab.listScroll then
        tab.listScroll:SetHidden(false)
    end

    local buckets = self:PartitionQuestsBySection(allQuests)
    local roleMode = tab.journalRoleMode or ROLE_MODE.PLAY
    if not tab._skipRoleAutoSync and tab.selectedQuestId then
        local selected = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
        local selectedKey = self:GetQuestSectionKey(selected)
        if selectedKey and buckets[selectedKey] and #buckets[selectedKey] > 0 then
            roleMode = self:GetRoleModeForSection(selectedKey)
            tab.journalRoleMode = roleMode
        end
    end
    tab._skipRoleAutoSync = nil
    local isMasterMode = (roleMode == ROLE_MODE.MASTER)

    if tab.btnRolePlay then
        local pendingCount = #buckets.pending
        local playLabel = (pendingCount > 0)
            and Addon.Locale:Get("BTN_ROLE_PLAY_COUNT", pendingCount)
            or Addon.Locale:Get("BTN_ROLE_PLAY")
        tab.btnRolePlay:SetText(isMasterMode and playLabel or ("|cFFD878" .. playLabel .. "|r"))
        if tab.btnRolePlay.SetAlpha then
            tab.btnRolePlay:SetAlpha(isMasterMode and 0.72 or 1.0)
        end
    end
    if tab.btnRoleMaster then
        local draftCount = #buckets.preparing
        local masterLabel = (draftCount > 0)
            and Addon.Locale:Get("BTN_ROLE_MASTER_COUNT", draftCount)
            or Addon.Locale:Get("BTN_ROLE_MASTER")
        tab.btnRoleMaster:SetText(isMasterMode and ("|cFFD878" .. masterLabel .. "|r") or masterLabel)
        if tab.btnRoleMaster.SetAlpha then
            tab.btnRoleMaster:SetAlpha(isMasterMode and 1.0 or 0.72)
        end
    end
    if tab.newBtn then tab.newBtn:SetHidden(not isMasterMode) end
    if tab.shareProfileBtn then tab.shareProfileBtn:SetHidden(isMasterMode) end
    if tab.listScroll and tab.leftCol then
        tab.listScroll:ClearAnchors()
        tab.listScroll:SetAnchor(TOPLEFT, tab.leftCol, TOPLEFT, 0, 72)
        tab.listScroll:SetAnchor(BOTTOMRIGHT, tab.leftCol, BOTTOMRIGHT, -12, -102)
    end

    self:EnsureExpandedSectionWithQuests(tab, buckets, activeQuest)
    local displayRows = {}

    for _, def in ipairs(SECTION_DEFINITIONS) do
        local sectionKey = def.key
        local inActiveRole = self:IsSectionInRoleMode(sectionKey, roleMode)
        local quests = buckets[sectionKey]
        local section = tab.accordionSections and tab.accordionSections[sectionKey]
        local hasQuests = (#quests > 0)
        local alwaysVisible = (def.alwaysVisible == true) or (isMasterMode and sectionKey == "preparing")
        local isVisible = inActiveRole and (hasQuests or alwaysVisible)
        local targetOpen = isVisible and (tab.collapsedSections[sectionKey] == false)

        if isVisible then
            local headerText = Accordion:FormatSectionHeaderText(tab, sectionKey, def.localeKey, #quests)
            table.insert(displayRows, {
                isHeader = true,
                sectionKey = sectionKey,
                text = headerText,
            })

            if section then
                section.isVisible = true
                section.headerBtn:SetText(headerText)
                section.headerBtn:SetMouseEnabled(true)
            end

            if hasQuests then
                if section then
                    section.fullHeight = #quests * ROW_STEP
                    if section.emptyLabel then
                        section.emptyLabel:SetHidden(true)
                    end
                end

                for idx, q in ipairs(quests) do
                    local titleText, suffixText = Accordion:FormatQuestRowText(tab, q, sectionKey, def.isCompleted, activeQuest)
                    local rowText = titleText .. (suffixText or "")
                    if not tab.collapsedSections[sectionKey] then
                        table.insert(displayRows, {
                            isHeader = false,
                            questId = q.id,
                            text = rowText,
                        })
                    end
                    if section then
                        local rowBtn = tab:EnsureAccordionRow(sectionKey, section, idx)
                        rowBtn._questId = q.id
                        rowBtn._titleLabel:SetText(titleText)
                        local trimmedSuffix = suffixText and suffixText:gsub("^%s+", "") or ""
                        rowBtn._titleLabel:ClearAnchors()
                        rowBtn._titleLabel:SetAnchor(TOPLEFT, rowBtn, TOPLEFT, 0, 0)
                        if trimmedSuffix ~= "" then
                            rowBtn._statusLabel:SetText(trimmedSuffix)
                            rowBtn._statusLabel:SetHidden(false)
                            rowBtn._titleLabel:SetAnchor(BOTTOMRIGHT, rowBtn._statusLabel, BOTTOMLEFT, -6, 0)
                        else
                            rowBtn._statusLabel:SetText("")
                            rowBtn._statusLabel:SetHidden(true)
                            rowBtn._titleLabel:SetAnchor(BOTTOMRIGHT, rowBtn, BOTTOMRIGHT, 0, 0)
                        end
                        rowBtn:SetMouseEnabled(true)
                        rowBtn:SetHidden(false)
                    end
                end

                if section then
                    for idx = #quests + 1, #section.rowPool do
                        section.rowPool[idx]._questId = nil
                        section.rowPool[idx]:SetHidden(true)
                    end
                end
            else
                local emptyKey = (sectionKey == "preparing") and "EMPTY_PREPARED_QUESTS" or "EMPTY_ACTIVE_QUESTS"
                local emptyText = Addon.Locale:Get(emptyKey)
                if not tab.collapsedSections[sectionKey] then
                    table.insert(displayRows, {
                        isHeader = false,
                        isEmptyMessage = true,
                        sectionKey = sectionKey,
                        text = emptyText,
                    })
                end
                if section then
                    section.fullHeight = ROW_STEP * 2
                    local emptyLabel = Accordion:EnsureSectionEmptyLabel(sectionKey, section)
                    emptyLabel:SetText(emptyText)
                    emptyLabel:SetHidden(false)
                    for idx = 1, #section.rowPool do
                        section.rowPool[idx]._questId = nil
                        section.rowPool[idx]:SetHidden(true)
                    end
                end
            end
        elseif section then
            section.isVisible = false
            section.fullHeight = 0
            if section.emptyLabel then
                section.emptyLabel:SetHidden(true)
            end
            for idx = 1, #section.rowPool do
                section.rowPool[idx]._questId = nil
                section.rowPool[idx]:SetHidden(true)
            end
        end

        if section then
            if targetOpen ~= section.isOpen then
                tab:AnimateSection(sectionKey, section, targetOpen)
            elseif not (section.timeline and section.timeline:IsPlaying()) then
                section.openPercentage = targetOpen and 1 or 0
                section.childContainer:SetAlpha(section.openPercentage)
            end
        end
    end

    tab.rowBindings = displayRows
    tab:UpdateAccordionLayout()
end
