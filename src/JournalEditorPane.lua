-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0004-objetivos-multiples-inferidos-por-reticula.md
-- Ref: docs/adr/0006-puntos-de-descubrimiento-ocultos.md
-- Ref: docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md
-- Ref: docs/adr/0031-consolidacion-elecciones-irreversibles-feed-y-pergaminos.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.JournalEditorPane = {}
local EditorPane = Addon.JournalEditorPane

local EDITOR_SCROLL_HEIGHT = 432
local SIZE_COUNTER_DEBOUNCE_NAME = "RPQuest_EditorSizeDebounce"
local SIZE_COUNTER_DEBOUNCE_MS = 250
local SIZE_COUNTER_WARN_RATIO = 0.85

local function FindGroupForSection(sectionKey)
    for _, groupDef in ipairs(Addon.Constants.UI.EDITOR_GROUPS or {}) do
        for _, key in ipairs(groupDef.sections or {}) do
            if key == sectionKey then
                return groupDef
            end
        end
    end
    return nil
end

local function GetGroupBadge(draft, groupDef)
    if not groupDef then return "" end
    if groupDef.key == "objectives" then
        if Addon.QuestRepository:HasMissingDiscoveryMessage(draft) then
            return " |cFF5555[!]|r"
        end
        return ""
    end
    return ""
end

local function IsParchmentInvalid(entry)
    return Addon.QuestDraftStore:IsParchmentInvalid(entry)
end

local function AnyParchmentInvalid(entries)
    for _, entry in ipairs(entries or {}) do
        if IsParchmentInvalid(entry) then
            return true
        end
    end
    return false
end

local function ColorParchmentWarning(label)
    return "|cFF5555" .. label .. "|r"
end

local function HookSizeCounterOnEdits(tab, edits)
    for _, edit in ipairs(edits) do
        if edit and edit.GetHandler and edit.SetHandler then
            local prev = edit:GetHandler("OnTextChanged")
            edit:SetHandler("OnTextChanged", function(ctrl)
                if prev then
                    prev(ctrl)
                end
                EditorPane.ScheduleSizeCounterRefresh(tab)
            end)
        end
    end
end

local GROUP_TOOLTIP_KEYS = {
    general = "TOOLTIP_EDITOR_GROUP_GENERAL",
    objectives = "TOOLTIP_EDITOR_GROUP_OBJECTIVES",
    flow = "TOOLTIP_EDITOR_TAB_FLOW",
}

local TAB_TOOLTIP_KEYS = {
    general = "TOOLTIP_EDITOR_TAB_GENERAL",
    rules = "TOOLTIP_EDITOR_TAB_RULES",
    target = "TOOLTIP_EDITOR_TAB_TARGETS",
    discovery = "TOOLTIP_EDITOR_TAB_DISCOVERIES",
    dialogue = "TOOLTIP_EDITOR_TAB_DIALOGUES",
    flow = "TOOLTIP_EDITOR_TAB_FLOW",
}

local function BuildTabBar(tab, pane, panelName)
    local tabBar = WINDOW_MANAGER:CreateControl(panelName .. "_EditorTabBar", pane, CT_CONTROL)
    tabBar:SetDimensions(516, 30)
    tabBar:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 4)
    tab.editorTabBar = tabBar
    tab.editorTabButtons = {}
    tab.editorGroupButtons = {}
    tab.editorLastSectionByGroup = {}

    local tabDefsByKey = {}
    for _, tabDef in ipairs(Addon.Constants.UI.EDITOR_TABS or {}) do
        tabDefsByKey[tabDef.key] = tabDef
    end

    local groupDefs = Addon.Constants.UI.EDITOR_GROUPS or {}
    local groupWidths = { 168, 180, 156 }
    local groupX = 0
    for i, groupDef in ipairs(groupDefs) do
        local width = groupWidths[i] or 124
        local btn = Addon.JournalWidgets.CreateStyledButton(
            panelName .. "_EdGroupBtn_" .. groupDef.key,
            tabBar,
            width,
            28,
            Addon.Locale:Get(groupDef.localeKey),
            function()
                local targetKey = tab.editorLastSectionByGroup[groupDef.key] or groupDef.sections[1]
                tab:SelectEditorTab(targetKey)
            end
        )
        btn:SetAnchor(TOPLEFT, tabBar, TOPLEFT, groupX, 0)
        btn._groupDef = groupDef
        btn:SetHandler("OnMouseEnter", function(ctrl)
            local tipKey = GROUP_TOOLTIP_KEYS[groupDef.key]
            if tipKey then
                ZO_Tooltips_ShowTextTooltip(ctrl, TOP, Addon.Locale:Get(tipKey))
            end
        end)
        btn:SetHandler("OnMouseExit", function()
            ZO_Tooltips_HideTextTooltip()
        end)
        tab.editorGroupButtons[groupDef.key] = btn
        if #(groupDef.sections or {}) == 1 then
            local onlyKey = groupDef.sections[1]
            btn._tabDef = tabDefsByKey[onlyKey]
            tab.editorTabButtons[onlyKey] = btn
        end
        groupX = groupX + width + 6
    end

    local subTabBar = WINDOW_MANAGER:CreateControl(panelName .. "_EditorSubTabBar", pane, CT_CONTROL)
    subTabBar:SetDimensions(516, 26)
    subTabBar:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 36)
    tab.editorSubTabBar = subTabBar

    for _, groupDef in ipairs(groupDefs) do
        if #(groupDef.sections or {}) > 1 then
            local subX = 0
            local count = #groupDef.sections
            local subWidth = (count == 2) and 170 or 166
            for _, secKey in ipairs(groupDef.sections) do
                local tabDef = tabDefsByKey[secKey]
                if tabDef then
                    local subBtn = Addon.JournalWidgets.CreateStyledButton(
                        panelName .. "_EdTabBtn_" .. secKey,
                        subTabBar,
                        subWidth,
                        24,
                        Addon.Locale:Get(tabDef.localeKey),
                        function()
                            tab:SelectEditorTab(secKey)
                        end
                    )
                    subBtn:SetAnchor(TOPLEFT, subTabBar, TOPLEFT, subX, 0)
                    subBtn._tabDef = tabDef
                    subBtn._groupKey = groupDef.key
                    subBtn:SetHandler("OnMouseEnter", function(ctrl)
                        local tipKey = TAB_TOOLTIP_KEYS[secKey]
                        local text = tipKey and Addon.Locale:Get(tipKey) or Addon.Locale:Get(tabDef.localeKey)
                        ZO_Tooltips_ShowTextTooltip(ctrl, TOP, text)
                    end)
                    subBtn:SetHandler("OnMouseExit", function()
                        ZO_Tooltips_HideTextTooltip()
                    end)
                    tab.editorTabButtons[secKey] = subBtn
                    subX = subX + subWidth + 6
                end
            end
        end
    end

    local activeTabDivider = WINDOW_MANAGER:CreateControl(panelName .. "_EditorActiveTabDivider", pane, CT_TEXTURE)
    activeTabDivider:SetDimensions(512, 4)
    activeTabDivider:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 66)
    activeTabDivider:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    tab.editorActiveTabDivider = activeTabDivider
end

function EditorPane.Build(tab, parent)
    local EditorSections = Addon.JournalEditorSections
    local panelName = Addon.JournalWidgets.PANEL_NAME
    local pane = WINDOW_MANAGER:CreateControl(panelName .. "_EditorPane", parent, CT_CONTROL)
    pane:SetDimensions(550, 580)
    pane:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    pane:SetHidden(true)
    tab.editorPane = pane

    local header = WINDOW_MANAGER:CreateControl(panelName .. "_EditorHeader", pane, CT_LABEL)
    header:SetDimensions(390, 26)
    header:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, -49)
    if header.SetFont then header:SetFont("ZoFontWinH3") end
    if header.SetColor then header:SetColor(0.95, 0.88, 0.65, 1) end
    if header.SetMaxLineCount then header:SetMaxLineCount(1) end
    tab.editorHeader = header

    local worldProfileStatus = WINDOW_MANAGER:CreateControl(panelName .. "_WorldProfileStatus", pane, CT_LABEL)
    worldProfileStatus:SetDimensions(390, 20)
    worldProfileStatus:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 2)
    if worldProfileStatus.SetFont then worldProfileStatus:SetFont("ZoFontGameSmall") end
    if worldProfileStatus.SetMaxLineCount then worldProfileStatus:SetMaxLineCount(1) end
    if worldProfileStatus.SetWrapMode then worldProfileStatus:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
    if worldProfileStatus.SetMouseEnabled then worldProfileStatus:SetMouseEnabled(true) end
    worldProfileStatus:SetHandler("OnMouseEnter", function(ctrl)
        if ctrl._fullText and ctrl._fullText ~= "" then
            ZO_Tooltips_ShowTextTooltip(ctrl, TOP, ctrl._fullText)
        end
    end)
    worldProfileStatus:SetHandler("OnMouseExit", function()
        ZO_Tooltips_HideTextTooltip()
    end)
    worldProfileStatus:SetHidden(true)
    tab.lblWorldProfileStatus = worldProfileStatus

    tab.activeEditorTab = tab.activeEditorTab or "general"
    BuildTabBar(tab, pane, panelName)

    local formParent = pane
    local scrollContainer = WINDOW_MANAGER.CreateControlFromVirtual
        and WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_EditorScroll", pane, "ZO_ScrollContainer")
    if scrollContainer then
        scrollContainer:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 74)
        scrollContainer:SetDimensions(550, EDITOR_SCROLL_HEIGHT)
        local scrollChild = scrollContainer.GetNamedChild and scrollContainer:GetNamedChild("ScrollChild")
        if scrollChild then
            scrollChild:SetDimensions(526, EDITOR_SCROLL_HEIGHT)
            formParent = scrollChild
            tab.editorScrollChild = scrollChild
        end
        tab.editorScroll = scrollContainer
    end
    tab.editorFormParent = formParent

    tab.editorSections = {}
    tab.editorSectionsByKey = {}

    local tabDefsByKey = {}
    for _, def in ipairs(Addon.Constants.UI.EDITOR_TABS or {}) do
        tabDefsByKey[def.key] = def
    end

    local generalSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.general, 486)
    EditorSections.BuildBaseFields(tab, generalSec.body, panelName)
    EditorSections.BuildPresentationSection(tab, generalSec.body, panelName)

    local targetSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.target, 260)
    EditorSections.BuildTargetAreaControls(tab, targetSec.body, panelName)
    EditorSections.BuildTargetConfigControls(tab, targetSec.body, panelName)

    local discoverySec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.discovery, 226)
    EditorSections.BuildDiscoveryControls(tab, discoverySec.body, panelName)
    EditorSections.BuildDiscoveryInputs(tab, discoverySec.body, panelName)

    local dialogueSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.dialogue, 508)
    EditorSections.BuildDialogueControls(tab, dialogueSec.body, panelName)
    EditorSections.BuildDialogueInputs(tab, dialogueSec.body, panelName)

    local flowSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.flow, 120)
    EditorSections.BuildFlowSection(tab, flowSec.body, panelName)

    local rulesSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.rules, 206)
    EditorSections.BuildRulesSection(tab, rulesSec.body, panelName)

    EditorPane.LayoutSections(tab)
    EditorSections.BuildFooterButtons(tab, pane, panelName)

    HookSizeCounterOnEdits(tab, {
        tab.titleEdit,
        tab.descEdit,
        tab.recipientCharEdit,
        tab.targetCustomEdit,
        tab.targetInLocEdit,
        tab.discoveryMsgEdit,
        tab.discParchmentTitleEdit,
        tab.discParchmentBodyEdit,
        tab.clueEdit,
        tab.dlgResponseEdit,
        tab.dlgAnnouncementEdit,
        tab.dlgVampireAltTextEdit,
        tab.dlgParchmentTitleEdit,
        tab.dlgParchmentBodyEdit,
        tab.completionEdit,
    })

    Addon.JournalWidgets.RegisterTabChain({
        tab.titleEdit,
        tab.descEdit,
        tab.recipientEdit,
        tab.recipientCharEdit,
        tab.completionEdit,
        tab.targetCustomEdit,
        tab.targetInLocEdit,
        tab.discoveryMsgEdit,
        tab.discParchmentTitleEdit,
        tab.discParchmentBodyEdit,
        tab.clueEdit,
        tab.dlgResponseEdit,
        tab.dlgVampireAltTextEdit,
        tab.dlgAnnouncementEdit,
        tab.dlgParchmentTitleEdit,
        tab.dlgParchmentBodyEdit,
    }, tab.editorScroll)
end

function EditorPane.GetSectionBadge(draft, key)
    if key == "target" then
        local count = #(draft.targets or {})
        local maxTargets = (Addon.Constants and Addon.Constants.TARGET and Addon.Constants.TARGET.MAX_TARGETS) or 4
        return count > 0 and string.format("  |c33FF33[%d/%d]|r", count, maxTargets) or ""
    elseif key == "discovery" then
        local count = #(draft.discoveries or {})
        local maxPoints = (Addon.Constants and Addon.Constants.DISCOVERY and Addon.Constants.DISCOVERY.MAX_POINTS) or 10
        if count > 0 then
            if Addon.QuestRepository:HasMissingDiscoveryMessage(draft) then
                return string.format("  |cFF5555[%d/%d !]|r", count, maxPoints)
            end
            return string.format("  |c33FF33[%d/%d]|r", count, maxPoints)
        end
        return ""
    elseif key == "dialogue" then
        local count = #(draft.dialogues or {})
        if count > 0 then
            return string.format("  |c33FF33[%d]|r", count)
        end
        return ""
    elseif key == "flow" then
        local count
        if type(draft.flow) == "table" and #draft.flow > 0 then
            count = #draft.flow
        else
            count = #(draft.discoveries or {}) + #(draft.dialogues or {}) + #(draft.targets or {})
        end
        if count > 0 then
            return string.format("  |c33FF33[%d]|r", count)
        end
        return ""
    end
    return ""
end

function EditorPane.LayoutSections(tab)
    if not tab.editorSections or not tab.editorFormParent then return end
    local draft = Addon.QuestRepository and Addon.QuestRepository:GetDraft() or {}
    local activeKey = tab.activeEditorTab or "general"
    local activeSec = tab.editorSectionsByKey and tab.editorSectionsByKey[activeKey]
    if not activeSec then
        activeKey = "general"
        activeSec = tab.editorSectionsByKey and tab.editorSectionsByKey[activeKey]
    end

    local activeGroup = FindGroupForSection(activeKey)
    local activeGroupKey = activeGroup and activeGroup.key or "general"
    if tab.editorLastSectionByGroup then
        tab.editorLastSectionByGroup[activeGroupKey] = activeKey
    end

    for _, groupDef in ipairs(Addon.Constants.UI.EDITOR_GROUPS or {}) do
        local groupBtn = tab.editorGroupButtons and tab.editorGroupButtons[groupDef.key]
        if groupBtn then
            local isGroupActive = (groupDef.key == activeGroupKey)
            local label = Addon.Locale:Get(groupDef.localeKey) .. GetGroupBadge(draft, groupDef)
            groupBtn:SetText(isGroupActive and ("|cFFD878" .. label .. "|r") or label)
            if groupBtn.SetAlpha then
                groupBtn:SetAlpha(isGroupActive and 1.0 or 0.72)
            end
        end
    end

    local hasSubTabs = activeGroup and #(activeGroup.sections or {}) > 1
    if tab.editorSubTabBar then
        tab.editorSubTabBar:SetHidden(not hasSubTabs)
    end
    local dividerY = hasSubTabs and 66 or 38
    local scrollY = hasSubTabs and 74 or 46
    local scrollHeight = hasSubTabs and EDITOR_SCROLL_HEIGHT or (EDITOR_SCROLL_HEIGHT + 28)
    if tab.editorActiveTabDivider then
        tab.editorActiveTabDivider:ClearAnchors()
        tab.editorActiveTabDivider:SetAnchor(TOPLEFT, tab.editorPane, TOPLEFT, 0, dividerY)
    end
    if tab.editorScroll then
        tab.editorScroll:ClearAnchors()
        tab.editorScroll:SetAnchor(TOPLEFT, tab.editorPane, TOPLEFT, 0, scrollY)
        tab.editorScroll:SetDimensions(550, scrollHeight)
    end

    for _, sec in ipairs(tab.editorSections) do
        local isActive = (sec.key == activeKey)
        sec.body:SetHidden(not isActive)
        local btn = tab.editorTabButtons and tab.editorTabButtons[sec.key]
        if btn and btn._groupKey then
            local inActiveGroup = (btn._groupKey == activeGroupKey)
            btn:SetHidden(not inActiveGroup)
            if inActiveGroup then
                local subLabel = Addon.Locale:Get(sec.localeKey) .. EditorPane.GetSectionBadge(draft, sec.key)
                local invalidDiscoveryParchment = sec.key == "discovery" and AnyParchmentInvalid(draft.discoveries)
                if invalidDiscoveryParchment then
                    btn:SetText(ColorParchmentWarning(subLabel))
                else
                    btn:SetText(isActive and ("|cFFD878" .. subLabel .. "|r") or subLabel)
                end
                if btn.SetAlpha then
                    btn:SetAlpha(isActive and 1.0 or 0.72)
                end
            end
        end
    end

    if tab.editorScrollChild and activeSec then
        tab.editorScrollChild:SetDimensions(526, math.max(scrollHeight, (activeSec.bodyHeight or 0) + 8))
    end
end

function EditorPane.SelectTab(tab, tabKey)
    if not tabKey or not (tab.editorSectionsByKey and tab.editorSectionsByKey[tabKey]) then
        return
    end
    tab.activeEditorTab = tabKey
    if tab.editorScroll and tab.editorScroll.scroll and tab.editorScroll.scroll.SetVerticalScroll then
        tab.editorScroll.scroll:SetVerticalScroll(0)
    end
    EditorPane.LayoutSections(tab)
end

local function SyncUnfocusedEdit(editCtrl, text)
    if editCtrl and not editCtrl._focused and editCtrl:GetText() ~= text then
        editCtrl:SetText(text)
        if editCtrl._updateScrollbar then
            editCtrl._updateScrollbar()
        end
    end
end

local function RefreshEditorBaseAndArea(tab, draft)
    tab.editorHeader:SetText(Addon.Locale:Get(draft.editingQuestId and "EDITOR_EDIT_TITLE" or "EDITOR_CREATE_TITLE"))
    SyncUnfocusedEdit(tab.titleEdit, draft.title or "")
    SyncUnfocusedEdit(tab.descEdit, draft.description or "")
    SyncUnfocusedEdit(tab.recipientEdit, draft.recipientAccount or "")
    SyncUnfocusedEdit(tab.recipientCharEdit, draft.recipientCharacterName or "")
    SyncUnfocusedEdit(tab.completionEdit, draft.completionMessage or "")
    if tab.senderCharComboBox then
        local targetSender = Addon.QuestRepository:NormalizeCharacterName(draft.senderCharacterName)
        if targetSender == "" then
            targetSender = Addon.QuestRepository:GetPlayerCharacterName()
        end
        local charNames = Addon.QuestRepository:GetAccountCharacterNames()
        local hasTarget = false
        for _, name in ipairs(charNames) do
            if name == targetSender then
                hasTarget = true
                break
            end
        end
        if targetSender ~= "" and not hasTarget then
            table.insert(charNames, 1, targetSender)
        end

        local combo = tab.senderCharComboBox
        combo:ClearItems()
        for _, charName in ipairs(charNames) do
            local entry = combo:CreateItemEntry(charName, function()
                Addon.QuestRepository:UpdateDraftFields({ senderCharacterName = charName })
            end)
            entry.senderCharacterName = charName
            combo:AddItem(entry)
        end
        combo:SetEnabled(#charNames > 0)
        if targetSender ~= "" then
            combo:SetSelectedItemByEval(function(item)
                return item.senderCharacterName == targetSender
            end, true)
        end
    end
    if tab.questIconComboBox then
        local targetIcon = Addon.QuestDraftStore:NormalizeQuestIcon(draft.icon) or ""
        local selected = tab.questIconComboBox:GetSelectedItemData()
        if not selected or selected.questIconId ~= targetIcon then
            tab.questIconComboBox:SetSelectedItemByEval(function(item)
                return item.questIconId == targetIcon
            end, true)
        end
    end
end

local function SetButtonEnabled(btn, enabled)
    if not btn then return end
    if btn.SetEnabled then btn:SetEnabled(enabled) end
    if btn.SetAlpha then btn:SetAlpha(enabled and 1 or 0.45) end
end

local PARCHMENT_NOTICE_HEIGHT = 20

local function SetParchmentLabelState(label, invalid)
    if not label or not label.SetColor then return end
    if invalid then
        label:SetColor(0.95, 0.28, 0.28, 1.0)
    else
        label:SetColor(1, 1, 1, 1)
    end
end

local function SetParchmentEditState(bg, edit, invalid)
    if edit then edit._hasWarning = invalid end
    if not bg or not bg.SetEdgeColor then return end
    if invalid then
        bg:SetEdgeColor(0.95, 0.28, 0.28, 1.0)
    elseif edit and edit._focused then
        bg:SetEdgeColor(0.95, 0.85, 0.50, 1.0)
    else
        bg:SetEdgeColor(0.68, 0.58, 0.36, 0.80)
    end
end

local function SetParchmentButtonWarning(btn, invalid)
    if not btn or not btn._bg or not btn._bg.SetEdgeColor then return end
    if invalid then
        btn._bg:SetEdgeColor(0.95, 0.28, 0.28, 1.0)
    else
        btn._bg:SetEdgeColor(0.65, 0.56, 0.34, 0.85)
    end
end

local function ApplyDialogueParchmentFieldVisuals(tab, invalid)
    SetParchmentLabelState(tab.lblDlgParchmentTitle, invalid)
    SetParchmentLabelState(tab.lblDlgParchmentBody, invalid)
    SetParchmentEditState(tab.dlgParchmentTitleBg, tab.dlgParchmentTitleEdit, invalid)
    SetParchmentEditState(tab.dlgParchmentBodyBg, tab.dlgParchmentBodyEdit, invalid)
    if tab.lblDlgParchmentError then
        tab.lblDlgParchmentError:SetText(Addon.Locale:Get("PARCHMENT_EMPTY_WARNING"))
        tab.lblDlgParchmentError:SetHidden(not invalid)
    end
end

local function ApplyDiscoveryParchmentValidation(tab, selectedPoint, hasDiscoveries, showSequential)
    local discParchEnabled = (selectedPoint ~= nil and selectedPoint.parchmentEnabled == true)
    local discInvalid = IsParchmentInvalid(selectedPoint)
    SetParchmentLabelState(tab.lblDiscParchmentTitle, discInvalid)
    SetParchmentLabelState(tab.lblDiscParchmentBody, discInvalid)
    SetParchmentEditState(tab.discParchmentTitleBg, tab.discParchmentTitleEdit, discInvalid)
    SetParchmentEditState(tab.discParchmentBodyBg, tab.discParchmentBodyEdit, discInvalid)
    if tab.lblDiscParchmentError then
        tab.lblDiscParchmentError:SetText(Addon.Locale:Get("PARCHMENT_EMPTY_WARNING"))
        tab.lblDiscParchmentError:SetHidden(not discInvalid)
    end
    if tab.lblDiscParchmentHeader then
        local suffix = discParchEnabled and " |t16:16:/esoui/art/cadwell/check.dds|t" or ""
        local color = discInvalid and "FF5555" or "E8D5A0"
        tab.lblDiscParchmentHeader:SetText(string.format("|c%s%s|r%s", color, Addon.Locale:Get("LABEL_DISCOVERY_ACCORDION_PARCHMENT"), suffix))
    end
    local discSec = tab.editorSectionsByKey and tab.editorSectionsByKey["discovery"]
    local relaidOut = false
    if discSec then
        local baseHeight = showSequential and 226 or 200
        local targetHeight
        if not hasDiscoveries then
            targetHeight = 48
        elseif not discParchEnabled then
            targetHeight = baseHeight
        else
            targetHeight = baseHeight + 226 + (discInvalid and PARCHMENT_NOTICE_HEIGHT or 0)
        end
        if discSec.bodyHeight ~= targetHeight then
            discSec.bodyHeight = targetHeight
            if discSec.body and discSec.body.SetDimensions then
                discSec.body:SetDimensions(510, targetHeight)
            end
            relaidOut = true
        end
    end
    return discInvalid, relaidOut
end

local function RefreshTargetDropdown(tab, targets, hasTargets)
    local combo = tab.targetComboBox
    if not combo then return end
    combo:ClearItems()
    if hasTargets then
        for i, t in ipairs(targets) do
            local label = Addon.QuestRepository:FormatTargetEntry(t)
            local entry = combo:CreateItemEntry(label, function()
                tab.selectedTargetIndex = i
                tab:RefreshEditorPane()
            end)
            entry.targetIndex = i
            combo:AddItem(entry)
        end
        combo:SetEnabled(true)
        combo:SetSelectedItemByEval(function(item)
            return item.targetIndex == tab.selectedTargetIndex
        end, true)
    else
        combo:SetEnabled(false)
        combo:SetSelectedItemText(Addon.Locale:Get("TARGET_NOT_CAPTURED"))
    end
end

local function RefreshTargetMessageControls(tab, selTarget, hasTargets, isLocRequired)
    local showGeneralMsg = hasTargets and (not isLocRequired)
    local showInLocMsg = hasTargets and isLocRequired
    if tab.lblTargetCustomMsg then tab.lblTargetCustomMsg:SetHidden(not showGeneralMsg) end
    if tab.targetCustomBg then tab.targetCustomBg:SetHidden(not showGeneralMsg) end
    Addon.JournalWidgets.SetEditBoxEnabled(tab.targetCustomBg, tab.targetCustomEdit, showGeneralMsg)
    SyncUnfocusedEdit(tab.targetCustomEdit, selTarget and selTarget.customMessage or "")

    if tab.lblTargetInLocMsg then tab.lblTargetInLocMsg:SetHidden(not showInLocMsg) end
    if tab.targetInLocBg then tab.targetInLocBg:SetHidden(not showInLocMsg) end
    Addon.JournalWidgets.SetEditBoxEnabled(tab.targetInLocBg, tab.targetInLocEdit, showInLocMsg)
    SyncUnfocusedEdit(tab.targetInLocEdit, selTarget and selTarget.customMessageInLocation or "")
end

local function RefreshEditorTargetConfig(tab, draft)
    local targets = draft.targets or {}
    local totalTargets = #targets
    if totalTargets > 0 then
        if not tab.selectedTargetIndex or tab.selectedTargetIndex < 1 or tab.selectedTargetIndex > totalTargets then
            tab.selectedTargetIndex = totalTargets
        end
    else
        tab.selectedTargetIndex = nil
    end

    local hasTargets = totalTargets > 0
    local selTarget = tab.selectedTargetIndex and targets[tab.selectedTargetIndex] or nil
    local hasTargetLoc = selTarget and Addon.QuestRepository:HasTargetLocation(selTarget) or false
    local isLocRequired = hasTargetLoc and (selTarget.locationRequired == true)

    RefreshTargetDropdown(tab, targets, hasTargets)
    SetButtonEnabled(tab.btnRemoveTarget, hasTargets)
    SetButtonEnabled(tab.btnClearTargets, hasTargets)

    if tab.lblAreaSize then tab.lblAreaSize:SetHidden(not hasTargets) end
    if tab.areaSizeDropdown then tab.areaSizeDropdown:SetHidden(not hasTargets) end
    if tab.targetOptionalRow then tab.targetOptionalRow:SetHidden(not hasTargets) end
    if tab.chkTargetOptional then
        Addon.JournalWidgets.SetToggleState(tab.chkTargetOptional, selTarget and selTarget.optional == true or false)
        ZO_CheckButton_SetEnableState(tab.chkTargetOptional, hasTargets)
    end

    if tab.areaSizeComboBox then
        local radii = Addon.Constants.AREA_RADIUS
        local curRad = (selTarget and selTarget.areaRadius) or draft.areaRadius or radii.MEDIUM
        tab.areaSizeComboBox:SetEnabled(hasTargets)
        tab.areaSizeComboBox:SetSelectedItemByEval(function(item)
            return math.abs(item.areaRadius - curRad) < 0.005
        end, true)
    end

    if tab.targetLocDivider then tab.targetLocDivider:SetHidden(not hasTargets) end
    if tab.lblTargetLocHeader then tab.lblTargetLocHeader:SetHidden(not hasTargets) end
    if tab.targetLocRequiredRow then tab.targetLocRequiredRow:SetHidden(not (hasTargets and hasTargetLoc)) end
    if tab.chkTargetLocRequired then
        Addon.JournalWidgets.SetToggleState(tab.chkTargetLocRequired, isLocRequired)
        ZO_CheckButton_SetEnableState(tab.chkTargetLocRequired, hasTargetLoc)
    end

    if tab.btnCaptureTargetLoc then tab.btnCaptureTargetLoc:SetHidden(not hasTargets) end
    SetButtonEnabled(tab.btnCaptureTargetLoc, hasTargets)
    if tab.btnClearTargetLoc then tab.btnClearTargetLoc:SetHidden(not (hasTargets and hasTargetLoc)) end
    SetButtonEnabled(tab.btnClearTargetLoc, hasTargetLoc)

    if tab.targetLocRadDropdown then
        tab.targetLocRadDropdown:SetHidden(not (hasTargets and hasTargetLoc))
    end
    if tab.targetLocRadComboBox then
        local discRadii = Addon.Constants.DISCOVERY_RADIUS
        local curTargetRad = (selTarget and selTarget.radius) or discRadii.MEDIUM
        tab.targetLocRadComboBox:SetEnabled(hasTargetLoc)
        tab.targetLocRadComboBox:SetSelectedItemByEval(function(item)
            return item.locRadius == curTargetRad
        end, true)
    end

    RefreshTargetMessageControls(tab, selTarget, hasTargets, isLocRequired)

    local targetSec = tab.editorSectionsByKey and tab.editorSectionsByKey.target
    if targetSec then
        local targetHeight = hasTargets and 260 or 48
        if targetSec.bodyHeight ~= targetHeight then
            targetSec.bodyHeight = targetHeight
            if targetSec.body and targetSec.body.SetDimensions then
                targetSec.body:SetDimensions(510, targetHeight)
            end
        end
    end
end

function EditorPane.RefreshDiscoveryMessageIndicator(tab, draft)
    local discoveries = draft.discoveries or {}
    local totalDisc = #discoveries
    local selectedPoint = tab.selectedDiscoveryIndex and discoveries[tab.selectedDiscoveryIndex] or nil
    local activeMsg = selectedPoint and (selectedPoint.message or "") or ""
    local trimmed = activeMsg:gsub("^%s+", ""):gsub("%s+$", "")
    local isPointMissing = (totalDisc > 0) and (trimmed == "")

    if tab.lblDiscoveryMsg then
        if totalDisc == 0 then
            tab.lblDiscoveryMsg:SetText(Addon.Locale:Get("LABEL_DISCOVERY_MSG"))
        elseif isPointMissing then
            tab.lblDiscoveryMsg:SetText(Addon.Locale:Get("LABEL_DISCOVERY_MSG_MISSING"))
        else
            tab.lblDiscoveryMsg:SetText(Addon.Locale:Get("LABEL_DISCOVERY_MSG_REQUIRED"))
        end
    end

    if tab.discoveryMsgEdit then
        tab.discoveryMsgEdit._hasWarning = isPointMissing
    end
    if tab.discoveryMsgBg and tab.discoveryMsgBg.SetEdgeColor then
        if isPointMissing then
            tab.discoveryMsgBg:SetEdgeColor(0.95, 0.28, 0.28, 1.0)
        elseif tab.discoveryMsgEdit and tab.discoveryMsgEdit._focused then
            tab.discoveryMsgBg:SetEdgeColor(0.95, 0.85, 0.50, 1.0)
        else
            tab.discoveryMsgBg:SetEdgeColor(0.68, 0.58, 0.36, 0.80)
        end
    end
end

local MAX_DISCOVERY_PREVIEW_CHARS = 42

local function TruncateDiscoveryText(text, maxChars)
    local trimmed = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed == "" then return "" end
    local count = 0
    for i = 1, #trimmed do
        local b = string.byte(trimmed, i)
        if b < 128 or b >= 192 then
            count = count + 1
            if count > maxChars then
                return string.sub(trimmed, 1, i - 1) .. "..."
            end
        end
    end
    return trimmed
end

local FLOW_ROW_WIDTH = 510
local FLOW_ROW_HEIGHT = 34
local FLOW_ROW_SPACING = 2
local FLOW_TOP_OFFSET = 76
local FLOW_MAX_SUMMARY_CHARS = 72

local FLOW_KIND_LOCALE_KEYS = {
    discovery = "FLOW_TYPE_DISCOVERY",
    dialogue = "FLOW_TYPE_DIALOGUE",
    target = "FLOW_TYPE_TARGET",
}

local function NormalizeFlowText(raw)
    if type(raw) ~= "string" or raw == "" then
        return ""
    end
    local formatted = zo_strformat("<<C:1>>", raw)
    if type(formatted) == "string" and formatted ~= "" then
        return formatted
    end
    return raw
end

local function GetDraftFlowSteps(draft)
    if type(draft.flow) == "table" and #draft.flow > 0 then
        return draft.flow
    end
    local steps = {}
    for _, kind in ipairs({ "discovery", "dialogue", "target" }) do
        local collectionKey = kind == "discovery" and "discoveries"
            or (kind == "dialogue" and "dialogues" or "targets")
        local collection = draft[collectionKey]
        if type(collection) == "table" then
            for i = 1, #collection do
                table.insert(steps, { kind = kind, index = i })
            end
        end
    end
    return steps
end

local function GetFlowStepEntry(draft, step)
    if type(step) ~= "table" then return nil end
    local collection
    if step.kind == "discovery" then
        collection = draft.discoveries
    elseif step.kind == "dialogue" then
        collection = draft.dialogues
    elseif step.kind == "target" then
        collection = draft.targets
    end
    if type(collection) ~= "table" then return nil end
    return collection[step.index]
end

local function GetFlowEntryZoneId(entry)
    local zoneId = tonumber(entry.mapZoneId) or 0
    if zoneId <= 0 then
        zoneId = tonumber(entry.zoneId) or 0
    end
    return zoneId
end

local function ResolveFlowEntryLocation(entry)
    local mapName = NormalizeFlowText(entry.mapName)
    local mapId = tonumber(entry.mapId) or 0
    local zoneId = GetFlowEntryZoneId(entry)
    if mapName == "" then
        if mapId <= 0 and zoneId > 0 then
            mapId = tonumber(GetMapIdByZoneId(zoneId)) or 0
        end
        if mapId > 0 then
            mapName = NormalizeFlowText(GetMapNameById(mapId))
        end
    end
    if mapName ~= "" then
        return mapName
    end
    if zoneId > 0 then
        local zoneName = NormalizeFlowText(GetZoneNameById(zoneId))
        if zoneName ~= "" then
            return zoneName
        end
        return string.format(Addon.Locale:Get("FLOW_LOCATION_ZONE_FALLBACK"), zoneId)
    end
    return Addon.Locale:Get("FLOW_LOCATION_NONE")
end

local function IsFlowStepRequired(kind, entry)
    if type(entry) ~= "table" then return false end
    if kind == "discovery" then
        return entry.required == true
    elseif kind == "dialogue" then
        return entry.required == true
    elseif kind == "target" then
        return entry.optional ~= true
    end
    return false
end

local function ResolveFlowEntrySummary(kind, entry)
    local summary = ""
    if kind == "discovery" then
        summary = NormalizeFlowText(entry.message)
    elseif kind == "dialogue" then
        summary = NormalizeFlowText(entry.npcName)
        if summary == "" then
            summary = NormalizeFlowText(entry.clue)
        end
    elseif kind == "target" then
        summary = NormalizeFlowText(Addon.QuestRepository:FormatTargetEntry(entry))
    end
    if summary == "" then
        return Addon.Locale:Get("FLOW_SUMMARY_EMPTY")
    end
    return TruncateDiscoveryText(summary, FLOW_MAX_SUMMARY_CHARS)
end

local function FormatFlowStepRow(index, step, draft)
    local entry = GetFlowStepEntry(draft, step)
    local kind = step and step.kind or ""
    local typeLabel = Addon.Locale:Get(FLOW_KIND_LOCALE_KEYS[kind] or kind)
    local location = entry and ResolveFlowEntryLocation(entry) or Addon.Locale:Get("FLOW_LOCATION_NONE")
    local summary = entry and ResolveFlowEntrySummary(kind, entry) or Addon.Locale:Get("FLOW_SUMMARY_EMPTY")
    local requiredSuffix = ""
    if entry and IsFlowStepRequired(kind, entry) then
        requiredSuffix = " " .. Addon.Locale:Get("FLOW_BADGE_REQUIRED")
    end
    return string.format(
        Addon.Locale:Get("FLOW_STEP_ROW_FORMAT"),
        index, typeLabel, location, summary, requiredSuffix
    ), entry, kind
end

local FLOW_COL_POS_X = 6
local FLOW_COL_POS_W = 28
local FLOW_COL_TYPE_X = 36
local FLOW_COL_TYPE_W = 88
local FLOW_COL_LOC_X = 128
local FLOW_COL_LOC_W = 112
local FLOW_COL_SUM_X = 244
local FLOW_COL_SUM_W = 162

local FLOW_TYPE_COLORS = {
    dialogue = { 0.56, 0.79, 0.90, 1.0 },
    discovery = { 0.79, 0.63, 1.0, 1.0 },
    target = { 1.0, 0.71, 0.49, 1.0 },
}

local function CreateFlowLabel(parent, name, x, width, height, font)
    local lbl = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    lbl:SetDimensions(width, height)
    lbl:SetAnchor(TOPLEFT, parent, TOPLEFT, x, 0)
    if lbl.SetFont then lbl:SetFont(font) end
    if lbl.SetHorizontalAlignment then lbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT) end
    if lbl.SetVerticalAlignment then lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER) end
    if lbl.SetMaxLineCount then lbl:SetMaxLineCount(1) end
    if lbl.SetWrapMode then lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
    return lbl
end

local function GetOrCreateFlowRow(tab, index)
    tab.flowRows = tab.flowRows or {}
    local row = tab.flowRows[index]
    if row then
        return row
    end
    local flowSec = tab.editorSectionsByKey and tab.editorSectionsByKey.flow
    if not flowSec then
        return nil
    end
    local panelName = Addon.JournalWidgets.PANEL_NAME
    local rowName = panelName .. "_EdFlowRow_" .. index
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton

    row = WINDOW_MANAGER:CreateControl(rowName, flowSec.body, CT_CONTROL)
    row:SetDimensions(FLOW_ROW_WIDTH, FLOW_ROW_HEIGHT)

    local bg = WINDOW_MANAGER:CreateControl(rowName .. "_Bg", row, CT_BACKDROP)
    bg:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
    bg:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 0, 0)
    bg:SetEdgeColor(0, 0, 0, 0)
    row._bg = bg

    local divider = WINDOW_MANAGER:CreateControl(rowName .. "_Divider", row, CT_TEXTURE)
    divider:SetDimensions(FLOW_ROW_WIDTH, 1)
    divider:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 0, 0)
    if divider.SetColor then
        divider:SetColor(0.45, 0.39, 0.24, 0.35)
    end

    row._posLabel = CreateFlowLabel(row, rowName .. "_Pos", FLOW_COL_POS_X, FLOW_COL_POS_W, FLOW_ROW_HEIGHT, "ZoFontGame")
    if row._posLabel.SetColor then row._posLabel:SetColor(0.95, 0.85, 0.50, 1.0) end
    row._typeLabel = CreateFlowLabel(row, rowName .. "_Type", FLOW_COL_TYPE_X, FLOW_COL_TYPE_W, FLOW_ROW_HEIGHT, "ZoFontGame")
    row._locLabel = CreateFlowLabel(row, rowName .. "_Loc", FLOW_COL_LOC_X, FLOW_COL_LOC_W, FLOW_ROW_HEIGHT, "ZoFontGame")
    if row._locLabel.SetColor then row._locLabel:SetColor(0.77, 0.76, 0.62, 1.0) end
    row._sumLabel = CreateFlowLabel(row, rowName .. "_Sum", FLOW_COL_SUM_X, FLOW_COL_SUM_W, FLOW_ROW_HEIGHT, "ZoFontGame")
    if row._sumLabel.SetColor then row._sumLabel:SetColor(1.0, 1.0, 1.0, 1.0) end
    row._plainText = ""
    row.GetText = function()
        return row._plainText
    end

    row.btnMap = CreateIconButton(
        rowName .. "_BtnMap", row, 28,
        "/esoui/art/worldmap/map_indexicon_locations_up.dds",
        "/esoui/art/worldmap/map_indexicon_locations_down.dds",
        "/esoui/art/worldmap/map_indexicon_locations_over.dds",
        "/esoui/art/worldmap/map_indexicon_locations_disabled.dds",
        Addon.Locale:Get("TOOLTIP_FLOW_PREVIEW_MAP"),
        function()
            local idx = row.flowIndex
            if not idx then return end
            local draft = Addon.QuestRepository:GetDraft()
            if not EditorPane.CanPreviewFlowStep(tab, draft, idx) then
                return
            end
            tab.selectedFlowIndex = idx
            Addon.WorldMapArea:ShowQuestOnMap(draft, { mode = "editor", flowIndex = idx })
        end
    )
    row.btnMap:SetAnchor(TOPLEFT, row, TOPLEFT, 412, 3)

    row.btnUp = CreateIconButton(
        rowName .. "_BtnUp", row, 28,
        "/esoui/art/buttons/large_uparrow_up.dds",
        "/esoui/art/buttons/large_uparrow_down.dds",
        "/esoui/art/buttons/large_uparrow_over.dds",
        "/esoui/art/buttons/large_uparrow_disabled.dds",
        Addon.Locale:Get("TOOLTIP_MOVE_FLOW_UP"),
        function()
            local idx = row.flowIndex
            if not idx then return end
            local _, newIdx = Addon.QuestRepository:MoveDraftFlowStep(idx, -1, true)
            if newIdx then
                tab.selectedFlowIndex = newIdx
                tab:RefreshEditorPane()
            end
        end
    )
    row.btnUp:SetAnchor(TOPLEFT, row, TOPLEFT, 444, 3)

    row.btnDown = CreateIconButton(
        rowName .. "_BtnDown", row, 28,
        "/esoui/art/buttons/large_downarrow_up.dds",
        "/esoui/art/buttons/large_downarrow_down.dds",
        "/esoui/art/buttons/large_downarrow_over.dds",
        "/esoui/art/buttons/large_downarrow_disabled.dds",
        Addon.Locale:Get("TOOLTIP_MOVE_FLOW_DOWN"),
        function()
            local idx = row.flowIndex
            if not idx then return end
            local _, newIdx = Addon.QuestRepository:MoveDraftFlowStep(idx, 1, true)
            if newIdx then
                tab.selectedFlowIndex = newIdx
                tab:RefreshEditorPane()
            end
        end
    )
    row.btnDown:SetAnchor(TOPLEFT, row, TOPLEFT, 476, 3)

    row.flowIndex = nil
    tab.flowRows[index] = row
    return row
end

function EditorPane.CanPreviewFlowStep(tab, draft, flowIndex)
    local idx = flowIndex or (tab and tab.selectedFlowIndex)
    if not idx or type(draft) ~= "table" then
        return false
    end
    local options = { mode = "editor", flowIndex = idx }
    local mapId, _, _, resolution = Addon.WorldMapArea:ResolveQuestMapTarget(draft, options)
    return resolution ~= nil and resolution.selected == true and mapId ~= nil and mapId > 0
end

function EditorPane.RefreshFlowList(tab, draft)
    local flowSec = tab.editorSectionsByKey and tab.editorSectionsByKey.flow
    if not flowSec then
        return
    end
    draft = draft or (Addon.QuestRepository and Addon.QuestRepository:GetDraft()) or {}
    local steps = GetDraftFlowSteps(draft)
    local total = #steps

    if total > 0 then
        if not tab.selectedFlowIndex or tab.selectedFlowIndex < 1 or tab.selectedFlowIndex > total then
            tab.selectedFlowIndex = 1
        end
    else
        tab.selectedFlowIndex = nil
    end

    local flowBody = flowSec.body
    for i = 1, total do
        local row = GetOrCreateFlowRow(tab, i)
        if row then
            local text, entry, kind = FormatFlowStepRow(i, steps[i], draft)
            local typeLabel = Addon.Locale:Get(FLOW_KIND_LOCALE_KEYS[kind] or kind)
            local location = entry and ResolveFlowEntryLocation(entry) or Addon.Locale:Get("FLOW_LOCATION_NONE")
            local summary = entry and ResolveFlowEntrySummary(kind, entry) or Addon.Locale:Get("FLOW_SUMMARY_EMPTY")
            local typeColor = FLOW_TYPE_COLORS[kind] or { 0.85, 0.85, 0.85, 1.0 }
            local reqPrefix = (entry and IsFlowStepRequired(kind, entry))
                and ("|cE8D5A0" .. Addon.Locale:Get("TAG_REQUIRED_SHORT") .. "|r ")
                or ""
            row.flowIndex = i
            row._plainText = text
            row._posLabel:SetText("#" .. tostring(i))
            row._typeLabel:SetText(typeLabel)
            if row._typeLabel.SetColor then
                row._typeLabel:SetColor(typeColor[1], typeColor[2], typeColor[3], typeColor[4])
            end
            row._locLabel:SetText(location)
            row._sumLabel:SetText(reqPrefix .. summary)
            row:SetHidden(false)
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, FLOW_TOP_OFFSET + (i - 1) * (FLOW_ROW_HEIGHT + FLOW_ROW_SPACING))
            if row._bg and row._bg.SetCenterColor then
                if i % 2 == 0 then
                    row._bg:SetCenterColor(0.09, 0.09, 0.09, 0.35)
                else
                    row._bg:SetCenterColor(0.04, 0.04, 0.04, 0.18)
                end
            end
            SetButtonEnabled(row.btnMap, EditorPane.CanPreviewFlowStep(tab, draft, i))
            SetButtonEnabled(row.btnUp, i > 1)
            SetButtonEnabled(row.btnDown, i < total)
        end
    end
    for i = total + 1, #(tab.flowRows or {}) do
        local row = tab.flowRows[i]
        row:SetHidden(true)
        row.flowIndex = nil
    end

    if tab.lblFlowColumns then
        tab.lblFlowColumns:SetHidden(total == 0)
    end
    if tab.lblFlowEmpty then
        tab.lblFlowEmpty:SetHidden(total > 0)
    end

    local bodyHeight = FLOW_TOP_OFFSET + ((total > 0) and (total * (FLOW_ROW_HEIGHT + FLOW_ROW_SPACING) + 12) or 56)
    if flowSec.bodyHeight ~= bodyHeight then
        flowSec.bodyHeight = bodyHeight
    end
    if flowBody.SetDimensions then
        flowBody:SetDimensions(510, bodyHeight)
    end
    EditorPane.LayoutSections(tab)
end

local function FormatDiscoveryDropdownEntry(index, point)
    local reqTag = (point and point.required == true) and (Addon.Locale:Get("TAG_REQUIRED_SHORT") .. " ") or ""
    local preview = TruncateDiscoveryText(point and point.message or "", MAX_DISCOVERY_PREVIEW_CHARS)
    local label
    if preview == "" then
        label = string.format("#%d %s- ...", index, reqTag)
    else
        label = string.format("#%d %s- %s", index, reqTag, preview)
    end
    if IsParchmentInvalid(point) then
        return ColorParchmentWarning(label)
    end
    return label
end

function EditorPane.RefreshDiscoveryDropdown(tab, draft)
    local combo = tab.discoveryComboBox
    if not combo then return end
    local discoveries = (draft and draft.discoveries) or {}
    local hasDiscoveries = #discoveries > 0
    combo:ClearItems()
    if hasDiscoveries then
        for i, point in ipairs(discoveries) do
            local label = FormatDiscoveryDropdownEntry(i, point)
            local entry = combo:CreateItemEntry(label, function()
                tab.selectedDiscoveryIndex = i
                tab:RefreshEditorPane()
            end)
            entry.discoveryIndex = i
            combo:AddItem(entry)
        end
        combo:SetEnabled(true)
        combo:SetSelectedItemByEval(function(item)
            return item.discoveryIndex == tab.selectedDiscoveryIndex
        end, true)
    else
        combo:SetEnabled(false)
        combo:SetSelectedItemText(Addon.Locale:Get("DISCOVERY_NOT_CAPTURED"))
    end
end

local function RefreshEditorDiscoveries(tab, draft)
    local discoveries = draft.discoveries or {}
    local totalDisc = #discoveries
    if totalDisc > 0 then
        if not tab.selectedDiscoveryIndex or tab.selectedDiscoveryIndex < 1 or tab.selectedDiscoveryIndex > totalDisc then
            tab.selectedDiscoveryIndex = totalDisc
        end
    else
        tab.selectedDiscoveryIndex = nil
    end

    local hasDiscoveries = totalDisc > 0
    local selectedPoint = tab.selectedDiscoveryIndex and discoveries[tab.selectedDiscoveryIndex] or nil
    local activeDiscMsg = selectedPoint and (selectedPoint.message or "") or ""
    Addon.JournalWidgets.SetEditBoxEnabled(tab.discoveryMsgBg, tab.discoveryMsgEdit, hasDiscoveries)
    SyncUnfocusedEdit(tab.discoveryMsgEdit, activeDiscMsg)
    EditorPane.RefreshDiscoveryMessageIndicator(tab, draft)

    if tab.discRadComboBox then
        local discRadii = Addon.Constants.DISCOVERY_RADIUS
        local curDiscRad = (selectedPoint and selectedPoint.radius) or draft.discoveryRadius or discRadii.MEDIUM
        tab.discRadComboBox:SetEnabled(hasDiscoveries)
        tab.discRadComboBox:SetSelectedItemByEval(function(item)
            return item.discRadius == curDiscRad
        end, true)
    end

    EditorPane.RefreshDiscoveryDropdown(tab, draft)
    local showSequential = totalDisc > 1
    if tab.discRadDropdown then tab.discRadDropdown:SetHidden(not hasDiscoveries) end
    if tab.discoveryRequiredRow then tab.discoveryRequiredRow:SetHidden(not hasDiscoveries) end
    if tab.chkDiscoveryRequired then
        Addon.JournalWidgets.SetToggleState(tab.chkDiscoveryRequired, selectedPoint and selectedPoint.required == true or false)
        ZO_CheckButton_SetEnableState(tab.chkDiscoveryRequired, hasDiscoveries)
    end
    if tab.discoverySequentialRow then tab.discoverySequentialRow:SetHidden(not showSequential) end
    if tab.chkDiscoverySequential then
        Addon.JournalWidgets.SetToggleState(tab.chkDiscoverySequential, draft.sequentialDiscoveries == true)
        ZO_CheckButton_SetEnableState(tab.chkDiscoverySequential, showSequential)
    end
    if tab.lblDiscoveryMsg then
        tab.lblDiscoveryMsg:SetHidden(not hasDiscoveries)
        tab.lblDiscoveryMsg:ClearAnchors()
        tab.lblDiscoveryMsg:SetAnchor(TOPLEFT, tab.lblDiscoveryMsg:GetParent(), TOPLEFT, 0, showSequential and 100 or 74)
    end
    if tab.discoveryMsgBg then
        tab.discoveryMsgBg:SetHidden(not hasDiscoveries)
        tab.discoveryMsgBg:ClearAnchors()
        tab.discoveryMsgBg:SetAnchor(TOPLEFT, tab.discoveryMsgBg:GetParent(), TOPLEFT, 0, showSequential and 122 or 96)
    end
    if tab.discParchmentDivider then tab.discParchmentDivider:SetHidden(not hasDiscoveries) end
    if tab.lblDiscParchmentHeader then tab.lblDiscParchmentHeader:SetHidden(not hasDiscoveries) end
    if tab.discParchmentEnabledRow then tab.discParchmentEnabledRow:SetHidden(not hasDiscoveries) end
    SetButtonEnabled(tab.btnMoveDiscoveryUp, hasDiscoveries and tab.selectedDiscoveryIndex and tab.selectedDiscoveryIndex > 1)
    SetButtonEnabled(tab.btnMoveDiscoveryDown, hasDiscoveries and tab.selectedDiscoveryIndex and tab.selectedDiscoveryIndex < totalDisc)
    SetButtonEnabled(tab.btnRemoveDiscovery, hasDiscoveries)
    SetButtonEnabled(tab.btnClearDiscoveries, hasDiscoveries)

    local discParchEnabled = (selectedPoint ~= nil and selectedPoint.parchmentEnabled == true)
    if tab.chkDiscParchmentEnabled then
        Addon.JournalWidgets.SetToggleState(tab.chkDiscParchmentEnabled, discParchEnabled)
        ZO_CheckButton_SetEnableState(tab.chkDiscParchmentEnabled, hasDiscoveries)
    end
    if tab.discParchmentTitleBg and tab.discParchmentTitleEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.discParchmentTitleBg, tab.discParchmentTitleEdit, discParchEnabled)
    end
    SyncUnfocusedEdit(tab.discParchmentTitleEdit, selectedPoint and (selectedPoint.parchmentTitle or "") or "")
    if tab.discParchmentBodyBg and tab.discParchmentBodyEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.discParchmentBodyBg, tab.discParchmentBodyEdit, discParchEnabled)
    end
    SyncUnfocusedEdit(tab.discParchmentBodyEdit, selectedPoint and (selectedPoint.parchmentBody or "") or "")
    if tab.discParchmentMediumComboBox then
        local targetDiscMedium = Addon.QuestDraftStore:NormalizeParchmentMedium(selectedPoint and selectedPoint.parchmentMedium)
        local selectedItem = tab.discParchmentMediumComboBox:GetSelectedItemData()
        if not selectedItem or selectedItem.parchmentMedium ~= targetDiscMedium then
            tab.discParchmentMediumComboBox:SetSelectedItemByEval(function(item)
                return item.parchmentMedium == targetDiscMedium
            end, true)
        end
    end
    Addon.JournalWidgets.SetComboBoxEnabled(
        tab.discParchmentMediumDropdown,
        tab.discParchmentMediumComboBox,
        tab.lblDiscParchmentMedium,
        discParchEnabled
    )
    local hideDiscParchFields = not (hasDiscoveries and discParchEnabled)
    if tab.lblDiscParchmentMedium then tab.lblDiscParchmentMedium:SetHidden(hideDiscParchFields) end
    if tab.discParchmentMediumDropdown then tab.discParchmentMediumDropdown:SetHidden(hideDiscParchFields) end
    if tab.lblDiscParchmentTitle then tab.lblDiscParchmentTitle:SetHidden(hideDiscParchFields) end
    if tab.discParchmentTitleBg then tab.discParchmentTitleBg:SetHidden(hideDiscParchFields) end
    if tab.lblDiscParchmentBody then tab.lblDiscParchmentBody:SetHidden(hideDiscParchFields) end
    if tab.discParchmentBodyBg then tab.discParchmentBodyBg:SetHidden(hideDiscParchFields) end
    ApplyDiscoveryParchmentValidation(tab, selectedPoint, hasDiscoveries, showSequential)
end

local CHOICE_PAIR_FULL_HEIGHT = 446
local SINGLE_DLG_FULL_HEIGHT = 328

local function GetNpcKeyForDialogue(dlg)
    local repo = Addon.QuestRepository
    local name = (dlg and dlg.npcName and dlg.npcName ~= "") and dlg.npcName or "?"
    local zone = math.floor(tonumber(dlg and dlg.zoneId) or 0)
    return repo:NormalizeName(name):lower() .. ":" .. tostring(zone)
end

function EditorPane.FindDialogueChoicePair(draft, targetIndex)
    local dialogues = (draft and draft.dialogues) or {}
    local target = dialogues[targetIndex]
    if not target then return nil, nil, nil, nil end
    local targetKey = GetNpcKeyForDialogue(target)
    local targetGroup = (type(target.choiceGroup) == "string" and target.choiceGroup ~= "") and target.choiceGroup or nil
    if not targetGroup then
        return targetIndex, target, nil, nil
    end
    local firstIdx, firstEntry, secondIdx, secondEntry = nil, nil, nil, nil
    for idx, entry in ipairs(dialogues) do
        if type(entry) == "table" and entry.choiceGroup == targetGroup and GetNpcKeyForDialogue(entry) == targetKey then
            if not firstIdx then
                firstIdx, firstEntry = idx, entry
            elseif not secondIdx then
                secondIdx, secondEntry = idx, entry
                break
            end
        end
    end
    return firstIdx or targetIndex, firstEntry or target, secondIdx, secondEntry
end

local function GroupDialoguesByNpc(dialogues)
    local groups = {}
    local byKey = {}
    for i, dlg in ipairs(dialogues or {}) do
        local name = (dlg and dlg.npcName and dlg.npcName ~= "") and dlg.npcName or "?"
        local zone = math.floor(tonumber(dlg and dlg.zoneId) or 0)
        local key = GetNpcKeyForDialogue(dlg)
        local group = byKey[key]
        if not group then
            group = { key = key, npcName = name, zoneId = zone, steps = {}, choiceBuckets = {} }
            byKey[key] = group
            table.insert(groups, group)
        end
        local cGroup = (dlg and type(dlg.choiceGroup) == "string" and dlg.choiceGroup ~= "") and dlg.choiceGroup or nil
        if cGroup and group.choiceBuckets[cGroup] then
            group.choiceBuckets[cGroup].pairedIndex = i
            group.choiceBuckets[cGroup].pairedDlg = dlg
        else
            local stepRec = { index = i, dlg = dlg, isChoice = (cGroup ~= nil) }
            if cGroup then
                group.choiceBuckets[cGroup] = stepRec
            end
            table.insert(group.steps, stepRec)
        end
    end
    return groups
end

local function IsDialogueStepParchmentInvalid(stepRec)
    if not stepRec then return false end
    return IsParchmentInvalid(stepRec.dlg) or IsParchmentInvalid(stepRec.pairedDlg)
end

local function IsNpcGroupParchmentInvalid(group)
    for _, stepRec in ipairs((group and group.steps) or {}) do
        if IsDialogueStepParchmentInvalid(stepRec) then
            return true
        end
    end
    return false
end

local function FormatDialogueStepEntry(stepNum, stepRec)
    local dlg = stepRec.dlg
    local label
    if stepRec.isChoice then
        label = Addon.Locale:Get("DIALOGUE_STEP_CHOICE_LABEL", stepNum)
    else
        local clue = (dlg and type(dlg.clue) == "string") and dlg.clue:gsub("^%s+", ""):gsub("%s+$", "") or ""
        if clue == "" then
            clue = Addon.Locale:Get("DIALOGUE_STEP_NO_TEXT")
        elseif #clue > 34 then
            clue = clue:sub(1, 31) .. "..."
        end
        label = Addon.Locale:Get("DIALOGUE_STEP_ENTRY_FORMAT", stepNum, clue)
    end
    if dlg and dlg.required == true then
        label = label .. " " .. Addon.Locale:Get("TAG_REQUIRED_SHORT")
    end
    if IsDialogueStepParchmentInvalid(stepRec) then
        return ColorParchmentWarning(label)
    end
    return label
end

function EditorPane.RefreshDialogueDropdown(tab, draft)
    local npcCombo = tab.dialogueComboBox
    local stepCombo = tab.dialogueStepComboBox
    if not npcCombo then return end
    local dialogues = (draft and draft.dialogues) or {}
    local groups = GroupDialoguesByNpc(dialogues)
    local hasDialogues = #groups > 0
    npcCombo:ClearItems()
    if stepCombo then
        stepCombo:ClearItems()
    end
    if not hasDialogues then
        npcCombo:SetEnabled(false)
        npcCombo:SetSelectedItemText(Addon.Locale:Get("DIALOGUE_NOT_CAPTURED"))
        if stepCombo then
            stepCombo:SetEnabled(false)
            stepCombo:SetSelectedItemText("")
        end
        return
    end

    local activeGroup = groups[1]
    local activeStepIndex = groups[1].steps[1].index
    for _, group in ipairs(groups) do
        for _, step in ipairs(group.steps) do
            if step.index == tab.selectedDialogueIndex or step.pairedIndex == tab.selectedDialogueIndex then
                activeGroup = group
                activeStepIndex = step.index
                break
            end
        end
    end

    for _, group in ipairs(groups) do
        local npcLabel = (#group.steps > 1)
            and string.format("%s (%d)", group.npcName, #group.steps)
            or group.npcName
        if IsNpcGroupParchmentInvalid(group) then
            npcLabel = ColorParchmentWarning(npcLabel)
        end
        local firstIdx = group.steps[1].index
        local entry = npcCombo:CreateItemEntry(npcLabel, function()
            tab.selectedDialogueIndex = firstIdx
            tab:RefreshEditorPane()
        end)
        entry.npcKey = group.key
        entry.dialogueIndex = firstIdx
        npcCombo:AddItem(entry)
    end
    npcCombo:SetEnabled(true)
    npcCombo:SetSelectedItemByEval(function(item)
        return item.npcKey == activeGroup.key
    end, true)

    if stepCombo then
        for stepNum, step in ipairs(activeGroup.steps) do
            local label = FormatDialogueStepEntry(stepNum, step)
            local entry = stepCombo:CreateItemEntry(label, function()
                tab.selectedDialogueIndex = step.index
                tab:RefreshEditorPane()
            end)
            entry.dialogueIndex = step.index
            stepCombo:AddItem(entry)
        end
        stepCombo:SetEnabled(true)
        stepCombo:SetSelectedItemByEval(function(item)
            return item.dialogueIndex == activeStepIndex
        end, true)
    end
end

local DIALOGUE_ACCORDIONS = {
    main = {
        fullHeight = 328,
        openKey = "dlgMainIsOpen",
        containerKey = "dlgMainBodyContainer",
        btnKey = "btnDlgMainAccordion",
        localeKey = "LABEL_DIALOGUE_ACCORDION_DIALOGUE",
    },
    vampire = {
        fullHeight = 240,
        openKey = "dlgVampireIsOpen",
        containerKey = "dlgVampireBodyContainer",
        btnKey = "btnDlgVampireAccordion",
        localeKey = "LABEL_DIALOGUE_ACCORDION_VAMPIRE",
    },
    parchment = {
        fullHeight = 264,
        openKey = "dlgParchmentIsOpen",
        containerKey = "dlgParchmentBodyContainer",
        btnKey = "btnDlgParchmentAccordion",
        localeKey = "LABEL_DIALOGUE_ACCORDION_PARCHMENT",
    },
}

local PARCHMENT_CHOICE_FULL_HEIGHT = 296
local PARCHMENT_SINGLE_FULL_HEIGHT = 264

local function FormatParchmentOptionLabel(localeKey, isSelected, hasParchment, isInvalid)
    local label = Addon.Locale:Get(localeKey)
    if isInvalid then
        label = ColorParchmentWarning(label)
    elseif isSelected then
        label = "|cFFD878" .. label .. "|r"
    end
    if hasParchment then
        label = label .. " |t16:16:/esoui/art/cadwell/check.dds|t"
    end
    return label
end

local function ApplyDialogueParchmentOptionButton(btn, localeKey, visible, isSelected, hasParchment, isInvalid)
    if not btn then return end
    btn:SetHidden(not visible)
    btn:SetText(FormatParchmentOptionLabel(localeKey, isSelected, hasParchment, isInvalid))
    btn:SetAlpha(isSelected and 1.0 or 0.72)
    SetParchmentButtonWarning(btn, isInvalid)
end

local function IsDialogueSubTabConfigured(selectedDlg, key, tab)
    if not selectedDlg then return false end
    if key == "main" then
        local clue = (selectedDlg.clue or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local resp = (selectedDlg.response or ""):gsub("^%s+", ""):gsub("%s+$", "")
        return clue ~= "" or resp ~= ""
    elseif key == "vampire" then
        if tab and tab.selectedDialogueIndex then
            local draft = Addon.QuestRepository and Addon.QuestRepository:GetDraft()
            local _, entryA = EditorPane.FindDialogueChoicePair(draft, tab.selectedDialogueIndex)
            local target = entryA or selectedDlg
            return target.vampireAltEnabled == true
        end
        return selectedDlg.vampireAltEnabled == true
    elseif key == "parchment" then
        if selectedDlg.parchmentEnabled == true then return true end
        if tab and tab.selectedDialogueIndex then
            local draft = Addon.QuestRepository and Addon.QuestRepository:GetDraft()
            local _, entryA, _, entryB = EditorPane.FindDialogueChoicePair(draft, tab.selectedDialogueIndex)
            return (entryA and entryA.parchmentEnabled == true) or (entryB and entryB.parchmentEnabled == true)
        end
        return false
    end
    return false
end

local function ApplyDialogueSubTab(tab, activeKey, selectedDlg)
    if not DIALOGUE_ACCORDIONS[activeKey] then
        activeKey = "main"
    end
    if selectedDlg == nil and tab.selectedDialogueIndex then
        local draft = Addon.QuestRepository and Addon.QuestRepository:GetDraft()
        selectedDlg = draft and draft.dialogues and draft.dialogues[tab.selectedDialogueIndex] or nil
    end
    tab.activeDialogueTab = activeKey
    local activeCfg = DIALOGUE_ACCORDIONS[activeKey]
    for key, cfg in pairs(DIALOGUE_ACCORDIONS) do
        local isActive = (key == activeKey)
        tab[cfg.openKey] = isActive
        local container = tab[cfg.containerKey]
        if container then
            container:SetDimensions(510, isActive and cfg.fullHeight or 0)
            container:SetAlpha(isActive and 1 or 0)
            container:SetHidden(not isActive)
        end
        local btn = tab[cfg.btnKey]
        if btn then
            local isParchmentInvalid = (key == "parchment") and (tab._dlgParchmentInvalid == true)
            local checkMarkup = IsDialogueSubTabConfigured(selectedDlg, key, tab)
                and " |t16:16:/esoui/art/cadwell/check.dds|t"
                or ""
            local label = Addon.Locale:Get(cfg.localeKey)
            if isParchmentInvalid then
                label = ColorParchmentWarning(label)
            elseif isActive then
                label = "|cFFD878" .. label .. "|r"
            end
            btn:SetText(label .. checkMarkup)
            SetParchmentButtonWarning(btn, isParchmentInvalid)
            if btn.SetAlpha then
                btn:SetAlpha(isActive and 1.0 or 0.72)
            end
        end
    end
    local sec = tab.editorSectionsByKey and tab.editorSectionsByKey.dialogue
    local relaidOut = false
    if sec and activeCfg then
        local targetHeight = 132 + activeCfg.fullHeight
        if sec.bodyHeight ~= targetHeight then
            sec.bodyHeight = targetHeight
            if sec.body and sec.body.SetDimensions then
                sec.body:SetDimensions(510, targetHeight)
            end
            relaidOut = true
        end
    end
    return relaidOut
end

function EditorPane.ToggleDialogueAccordion(tab, key)
    if not DIALOGUE_ACCORDIONS[key] then return end
    if ApplyDialogueSubTab(tab, key) then
        EditorPane.LayoutSections(tab)
    end
end

local function RefreshEditorDialoguesAndOptions(tab, draft)
    if tab.lblLastNpc then
        local lastNpc = Addon.QuestRepository:GetLastInteractedNpc()
        local lastText = (lastNpc and lastNpc.name and lastNpc.name ~= "")
            and Addon.Locale:Get("DIALOGUE_LAST_NPC_FORMAT", lastNpc.name)
            or Addon.Locale:Get("DIALOGUE_NO_LAST_NPC")
        tab.lblLastNpc:SetText(lastText)
    end

    local dialogues = draft.dialogues or {}
    local hasMissionChoiceGroup = Addon.QuestDraftStore:HasActiveChoiceGroupDialogue(dialogues)
    local hasMissionVampireAlt = Addon.QuestDraftStore:HasVampireAltDialogue(dialogues)
    local totalDlg = #dialogues
    if totalDlg > 0 then
        if not tab.selectedDialogueIndex or tab.selectedDialogueIndex < 1 or tab.selectedDialogueIndex > totalDlg then
            tab.selectedDialogueIndex = totalDlg
        end
    else
        tab.selectedDialogueIndex = nil
    end

    local selectedDlg = tab.selectedDialogueIndex and dialogues[tab.selectedDialogueIndex] or nil
    if tab.clueBg and tab.clueEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.clueBg, tab.clueEdit, selectedDlg ~= nil)
    end
    if tab.dlgResponseBg and tab.dlgResponseEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgResponseBg, tab.dlgResponseEdit, selectedDlg ~= nil)
    end
    SyncUnfocusedEdit(tab.clueEdit, selectedDlg and (selectedDlg.clue or "") or "")
    SyncUnfocusedEdit(tab.dlgResponseEdit, selectedDlg and (selectedDlg.response or "") or "")
    if tab.dlgAnnouncementBg and tab.dlgAnnouncementEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgAnnouncementBg, tab.dlgAnnouncementEdit, selectedDlg ~= nil)
    end
    local dlgAnnText = ""
    if selectedDlg then
        if type(selectedDlg.announcementMessage) == "string" then
            dlgAnnText = selectedDlg.announcementMessage
        else
            dlgAnnText = Addon.Locale:Get("CSA_DIALOGUE_PROGRESS", selectedDlg.npcName or "")
        end
    end
    SyncUnfocusedEdit(tab.dlgAnnouncementEdit, dlgAnnText)

    if tab.btnAddDialogueStep and tab.btnAddDialogueStep.SetEnabled then
        tab.btnAddDialogueStep:SetEnabled(selectedDlg ~= nil)
    end

    EditorPane.RefreshDialogueDropdown(tab, draft)

    if tab.chkDialogueRequired then
        Addon.JournalWidgets.SetToggleState(tab.chkDialogueRequired, selectedDlg and selectedDlg.required == true or false)
        ZO_CheckButton_SetEnableState(tab.chkDialogueRequired, selectedDlg ~= nil)
    end
    local hasChoiceGroup = (selectedDlg ~= nil and type(selectedDlg.choiceGroup) == "string" and selectedDlg.choiceGroup ~= "")
    if tab.chkDlgIsChoice then
        Addon.JournalWidgets.SetToggleState(tab.chkDlgIsChoice, hasChoiceGroup)
        ZO_CheckButton_SetEnableState(tab.chkDlgIsChoice, selectedDlg ~= nil and not hasMissionVampireAlt)
    end
    local choiceNoticeShift = hasMissionVampireAlt and 30 or 0
    if tab.lblDlgChoiceDisabled then
        tab.lblDlgChoiceDisabled:SetText(Addon.Locale:Get("LABEL_DIALOGUE_CHOICE_DISABLED_VAMPIRE"))
        tab.lblDlgChoiceDisabled:SetHidden(not hasMissionVampireAlt)
    end
    if tab.lblInputClue then
        tab.lblInputClue:ClearAnchors()
        tab.lblInputClue:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, 34 + choiceNoticeShift)
    end
    if tab.clueBg then
        tab.clueBg:ClearAnchors()
        tab.clueBg:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, 56 + choiceNoticeShift)
    end
    local _, pairA, _, pairB = EditorPane.FindDialogueChoicePair(draft, tab.selectedDialogueIndex)
    local entryB = nil
    if selectedDlg and hasChoiceGroup then
        entryB = pairB
    end
    local showChoicePair = (hasChoiceGroup and entryB ~= nil)
    DIALOGUE_ACCORDIONS.main.fullHeight = (showChoicePair and CHOICE_PAIR_FULL_HEIGHT or SINGLE_DLG_FULL_HEIGHT) + choiceNoticeShift
    if not showChoicePair then
        tab.dlgParchmentChoice = "A"
    end
    local parchmentChoice = (showChoicePair and tab.dlgParchmentChoice == "B") and "B" or "A"
    local parchmentDlg = (parchmentChoice == "B") and pairB or (pairA or selectedDlg)
    local pairAInvalid = IsParchmentInvalid(pairA)
    local pairBInvalid = IsParchmentInvalid(pairB)
    local dlgParchmentInvalid = (parchmentDlg ~= nil and parchmentDlg.parchmentEnabled == true and IsParchmentInvalid(parchmentDlg))
    tab._dlgParchmentInvalid = showChoicePair and (pairAInvalid or pairBInvalid) or dlgParchmentInvalid
    DIALOGUE_ACCORDIONS.parchment.fullHeight = (showChoicePair and PARCHMENT_CHOICE_FULL_HEIGHT or PARCHMENT_SINGLE_FULL_HEIGHT)
        + (dlgParchmentInvalid and PARCHMENT_NOTICE_HEIGHT or 0)
    if tab.dlgResponseBg then
        tab.dlgResponseBg:SetDimensions(510, showChoicePair and 86 or Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT)
        tab.dlgResponseBg:ClearAnchors()
        tab.dlgResponseBg:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, (showChoicePair and 116 or 118) + choiceNoticeShift)
    end
    if tab.lblDlgResponse then
        tab.lblDlgResponse:ClearAnchors()
        tab.lblDlgResponse:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, (showChoicePair and 94 or 96) + choiceNoticeShift)
    end
    if tab.lblDlgChoiceBClue then
        tab.lblDlgChoiceBClue:ClearAnchors()
        tab.lblDlgChoiceBClue:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, 210 + choiceNoticeShift)
        tab.lblDlgChoiceBClue:SetHidden(not showChoicePair)
    end
    if tab.dlgChoiceBClueBg then
        tab.dlgChoiceBClueBg:ClearAnchors()
        tab.dlgChoiceBClueBg:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, 232 + choiceNoticeShift)
        tab.dlgChoiceBClueBg:SetHidden(not showChoicePair)
    end
    if tab.lblDlgChoiceBResponse then
        tab.lblDlgChoiceBResponse:ClearAnchors()
        tab.lblDlgChoiceBResponse:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, 270 + choiceNoticeShift)
        tab.lblDlgChoiceBResponse:SetHidden(not showChoicePair)
    end
    if tab.dlgChoiceBResponseBg then
        tab.dlgChoiceBResponseBg:ClearAnchors()
        tab.dlgChoiceBResponseBg:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, 292 + choiceNoticeShift)
        tab.dlgChoiceBResponseBg:SetHidden(not showChoicePair)
    end
    if tab.dlgChoiceBClueBg and tab.dlgChoiceBClueEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgChoiceBClueBg, tab.dlgChoiceBClueEdit, showChoicePair)
    end
    if tab.dlgChoiceBResponseBg and tab.dlgChoiceBResponseEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgChoiceBResponseBg, tab.dlgChoiceBResponseEdit, showChoicePair)
    end
    SyncUnfocusedEdit(tab.dlgChoiceBClueEdit, showChoicePair and (entryB.clue or "") or "")
    SyncUnfocusedEdit(tab.dlgChoiceBResponseEdit, showChoicePair and (entryB.response or "") or "")
    if tab.lblDlgAnnouncement then
        tab.lblDlgAnnouncement:ClearAnchors()
        tab.lblDlgAnnouncement:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, (showChoicePair and 386 or 268) + choiceNoticeShift)
    end
    if tab.dlgAnnouncementBg then
        tab.dlgAnnouncementBg:ClearAnchors()
        tab.dlgAnnouncementBg:SetAnchor(TOPLEFT, tab.dlgMainBodyContainer, TOPLEFT, 0, (showChoicePair and 408 or 290) + choiceNoticeShift)
    end
    local dlgVampireEnabled = (pairA ~= nil and pairA.vampireAltEnabled == true)
    local dlgParchEnabled = (parchmentDlg ~= nil and parchmentDlg.parchmentEnabled == true)

    local showParchmentChoice = showChoicePair
    local choiceOffset = showParchmentChoice and 32 or 0
    ApplyDialogueParchmentOptionButton(
        tab.btnDlgParchmentOptionA,
        "BTN_DIALOGUE_OPTION_A",
        showParchmentChoice,
        parchmentChoice == "A",
        pairA ~= nil and pairA.parchmentEnabled == true,
        pairAInvalid
    )
    ApplyDialogueParchmentOptionButton(
        tab.btnDlgParchmentOptionB,
        "BTN_DIALOGUE_OPTION_B",
        showParchmentChoice,
        parchmentChoice == "B",
        pairB ~= nil and pairB.parchmentEnabled == true,
        pairBInvalid
    )
    if tab.dlgParchmentEnabledRow then
        tab.dlgParchmentEnabledRow:ClearAnchors()
        tab.dlgParchmentEnabledRow:SetAnchor(TOPLEFT, tab.dlgParchmentBodyContainer, TOPLEFT, 0, 6 + choiceOffset)
    end
    if tab.lblDlgParchmentMedium then
        tab.lblDlgParchmentMedium:ClearAnchors()
        tab.lblDlgParchmentMedium:SetAnchor(TOPLEFT, tab.dlgParchmentBodyContainer, TOPLEFT, 0, 34 + choiceOffset)
    end

    if tab.chkDlgParchmentEnabled then
        Addon.JournalWidgets.SetToggleState(tab.chkDlgParchmentEnabled, dlgParchEnabled)
        ZO_CheckButton_SetEnableState(tab.chkDlgParchmentEnabled, parchmentDlg ~= nil)
    end
    if tab.dlgParchmentTitleBg and tab.dlgParchmentTitleEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgParchmentTitleBg, tab.dlgParchmentTitleEdit, dlgParchEnabled)
    end
    SyncUnfocusedEdit(tab.dlgParchmentTitleEdit, parchmentDlg and (parchmentDlg.parchmentTitle or "") or "")
    if tab.dlgParchmentBodyBg and tab.dlgParchmentBodyEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgParchmentBodyBg, tab.dlgParchmentBodyEdit, dlgParchEnabled)
    end
    SyncUnfocusedEdit(tab.dlgParchmentBodyEdit, parchmentDlg and (parchmentDlg.parchmentBody or "") or "")
    ApplyDialogueParchmentFieldVisuals(tab, dlgParchmentInvalid)
    if tab.dlgParchmentMediumComboBox then
        local targetDlgMedium = Addon.QuestDraftStore:NormalizeParchmentMedium(parchmentDlg and parchmentDlg.parchmentMedium)
        local selectedItem = tab.dlgParchmentMediumComboBox:GetSelectedItemData()
        if not selectedItem or selectedItem.parchmentMedium ~= targetDlgMedium then
            tab.dlgParchmentMediumComboBox:SetSelectedItemByEval(function(item)
                return item.parchmentMedium == targetDlgMedium
            end, true)
        end
    end
    Addon.JournalWidgets.SetComboBoxEnabled(
        tab.dlgParchmentMediumDropdown,
        tab.dlgParchmentMediumComboBox,
        tab.lblDlgParchmentMedium,
        dlgParchEnabled
    )
    local hideDlgParchFields = not (parchmentDlg ~= nil and dlgParchEnabled)
    if tab.lblDlgParchmentMedium then tab.lblDlgParchmentMedium:SetHidden(hideDlgParchFields) end
    if tab.dlgParchmentMediumDropdown then tab.dlgParchmentMediumDropdown:SetHidden(hideDlgParchFields) end
    if tab.lblDlgParchmentTitle then tab.lblDlgParchmentTitle:SetHidden(hideDlgParchFields) end
    if tab.dlgParchmentTitleBg then tab.dlgParchmentTitleBg:SetHidden(hideDlgParchFields) end
    if tab.lblDlgParchmentBody then tab.lblDlgParchmentBody:SetHidden(hideDlgParchFields) end
    if tab.dlgParchmentBodyBg then tab.dlgParchmentBodyBg:SetHidden(hideDlgParchFields) end
    if tab.lblInputClue then
        if showChoicePair then
            tab.lblInputClue:SetText(Addon.Locale:Get("LABEL_DIALOGUE_CHOICE_A_OPTION"))
        else
            tab.lblInputClue:SetText(selectedDlg and Addon.Locale:Get("DIALOGUE_OPTION_FOR_NPC_FORMAT", selectedDlg.npcName or "") or Addon.Locale:Get("LABEL_INPUT_CLUE"))
        end
    end
    if tab.lblDlgResponse then
        if showChoicePair then
            tab.lblDlgResponse:SetText(Addon.Locale:Get("LABEL_DIALOGUE_CHOICE_A_RESPONSE"))
        else
            tab.lblDlgResponse:SetText(selectedDlg and Addon.Locale:Get("DIALOGUE_RESPONSE_FOR_NPC_FORMAT", selectedDlg.npcName or "") or Addon.Locale:Get("LABEL_DIALOGUE_RESPONSE"))
        end
    end
    if tab.lblDlgAnnouncement then
        tab.lblDlgAnnouncement:SetText(selectedDlg and Addon.Locale:Get("DIALOGUE_ANNOUNCEMENT_FOR_NPC_FORMAT", selectedDlg.npcName or "") or Addon.Locale:Get("LABEL_DIALOGUE_ANNOUNCEMENT"))
    end

    local hasDialogues = totalDlg > 0
    SetButtonEnabled(tab.btnRemoveDialogue, hasDialogues)
    SetButtonEnabled(tab.btnClearDialogues, hasDialogues)

    local vampireNoticeShift = hasMissionChoiceGroup and 30 or 0
    if tab.chkDlgVampireAltEnabled then
        Addon.JournalWidgets.SetToggleState(tab.chkDlgVampireAltEnabled, dlgVampireEnabled)
        ZO_CheckButton_SetEnableState(tab.chkDlgVampireAltEnabled, pairA ~= nil and not hasMissionChoiceGroup)
    end
    if tab.dlgVampireAltTextBg and tab.dlgVampireAltTextEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgVampireAltTextBg, tab.dlgVampireAltTextEdit, dlgVampireEnabled and not hasMissionChoiceGroup)
    end
    if tab.lblDlgVampireDisabled then
        tab.lblDlgVampireDisabled:SetText(Addon.Locale:Get("LABEL_DIALOGUE_VAMPIRE_DISABLED_CHOICE"))
        tab.lblDlgVampireDisabled:SetHidden(not hasMissionChoiceGroup)
    end
    if tab.lblDlgVampireAltText then
        tab.lblDlgVampireAltText:ClearAnchors()
        tab.lblDlgVampireAltText:SetAnchor(TOPLEFT, tab.dlgVampireBodyContainer, TOPLEFT, 0, 68 + vampireNoticeShift)
    end
    if tab.dlgVampireAltTextBg then
        tab.dlgVampireAltTextBg:ClearAnchors()
        tab.dlgVampireAltTextBg:SetAnchor(TOPLEFT, tab.dlgVampireBodyContainer, TOPLEFT, 0, 90 + vampireNoticeShift)
    end
    local hideDlgVampireFields = not (pairA ~= nil and dlgVampireEnabled)
    if tab.lblDlgVampireAltText then tab.lblDlgVampireAltText:SetHidden(hideDlgVampireFields) end
    if tab.dlgVampireAltTextBg then tab.dlgVampireAltTextBg:SetHidden(hideDlgVampireFields) end
    SyncUnfocusedEdit(tab.dlgVampireAltTextEdit, pairA and (pairA.vampireAltText or "") or "")
    DIALOGUE_ACCORDIONS.vampire.fullHeight = 240 + vampireNoticeShift

    ApplyDialogueSubTab(tab, tab.activeDialogueTab or "main", selectedDlg)

    if tab.stealthComboBox then
        local targetMode = Addon.QuestDraftStore:NormalizeStealthMode(draft.stealthMode, draft.requireUndetected)
        local selected = tab.stealthComboBox:GetSelectedItemData()
        if not selected or selected.stealthMode ~= targetMode then
            tab.stealthComboBox:SetSelectedItemByEval(function(item)
                return item.stealthMode == targetMode
            end, true)
        end
    end

    if tab.chkHideMapArea then
        local recHide = (draft.recommendHideMapAreas ~= nil) and (draft.recommendHideMapAreas == true) or (draft.hideMapArea == true)
        Addon.JournalWidgets.SetToggleState(tab.chkHideMapArea, recHide)
    end
    if tab.chkAllowCoop then
        Addon.JournalWidgets.SetToggleState(tab.chkAllowCoop, draft.allowCoop == true)
    end
    local questParchEnabled = (draft.parchmentEnabled == true)
    if tab.chkParchmentEnabled then
        Addon.JournalWidgets.SetToggleState(tab.chkParchmentEnabled, questParchEnabled)
    end
    if tab.parchmentMediumComboBox then
        local targetMedium = Addon.QuestDraftStore:NormalizeParchmentMedium(draft.parchmentMedium)
        local selected = tab.parchmentMediumComboBox:GetSelectedItemData()
        if not selected or selected.parchmentMedium ~= targetMedium then
            tab.parchmentMediumComboBox:SetSelectedItemByEval(function(item)
                return item.parchmentMedium == targetMedium
            end, true)
        end
    end
    Addon.JournalWidgets.SetComboBoxEnabled(
        tab.parchmentMediumDropdown,
        tab.parchmentMediumComboBox,
        tab.lblParchmentMedium,
        questParchEnabled
    )
    if tab.lblParchmentMedium then tab.lblParchmentMedium:SetHidden(not questParchEnabled) end
    if tab.parchmentMediumDropdown then tab.parchmentMediumDropdown:SetHidden(not questParchEnabled) end
    local generalSec = tab.editorSectionsByKey and tab.editorSectionsByKey["general"]
    if generalSec then
        local targetHeight = questParchEnabled and 540 or 486
        if generalSec.bodyHeight ~= targetHeight then
            generalSec.bodyHeight = targetHeight
            if generalSec.body and generalSec.body.SetDimensions then
                generalSec.body:SetDimensions(510, targetHeight)
            end
            EditorPane.LayoutSections(tab)
        end
    end
end

function EditorPane.RefreshParchmentValidation(tab, draft)
    draft = draft or (Addon.QuestRepository:GetDraft()) or {}

    local dialogues = draft.dialogues or {}
    local selectedDlg = tab.selectedDialogueIndex and dialogues[tab.selectedDialogueIndex] or nil
    if selectedDlg then
        local hasChoiceGroup = type(selectedDlg.choiceGroup) == "string" and selectedDlg.choiceGroup ~= ""
        local _, pairA, _, pairB = EditorPane.FindDialogueChoicePair(draft, tab.selectedDialogueIndex)
        local showChoicePair = hasChoiceGroup and pairB ~= nil
        if not showChoicePair then
            tab.dlgParchmentChoice = "A"
        end
        local parchmentChoice = (showChoicePair and tab.dlgParchmentChoice == "B") and "B" or "A"
        local parchmentDlg = (parchmentChoice == "B") and pairB or (pairA or selectedDlg)
        local dlgParchEnabled = parchmentDlg ~= nil and parchmentDlg.parchmentEnabled == true
        local invalid = dlgParchEnabled and IsParchmentInvalid(parchmentDlg)
        local pairAInvalid = IsParchmentInvalid(pairA)
        local pairBInvalid = IsParchmentInvalid(pairB)
        tab._dlgParchmentInvalid = showChoicePair and (pairAInvalid or pairBInvalid) or invalid
        local choiceOffset = showChoicePair and 32 or 0
        ApplyDialogueParchmentOptionButton(
            tab.btnDlgParchmentOptionA,
            "BTN_DIALOGUE_OPTION_A",
            showChoicePair,
            parchmentChoice == "A",
            pairA ~= nil and pairA.parchmentEnabled == true,
            pairAInvalid
        )
        ApplyDialogueParchmentOptionButton(
            tab.btnDlgParchmentOptionB,
            "BTN_DIALOGUE_OPTION_B",
            showChoicePair,
            parchmentChoice == "B",
            pairB ~= nil and pairB.parchmentEnabled == true,
            pairBInvalid
        )
        if tab.dlgParchmentEnabledRow then
            tab.dlgParchmentEnabledRow:ClearAnchors()
            tab.dlgParchmentEnabledRow:SetAnchor(TOPLEFT, tab.dlgParchmentBodyContainer, TOPLEFT, 0, 6 + choiceOffset)
        end
        if tab.lblDlgParchmentMedium then
            tab.lblDlgParchmentMedium:ClearAnchors()
            tab.lblDlgParchmentMedium:SetAnchor(TOPLEFT, tab.dlgParchmentBodyContainer, TOPLEFT, 0, 34 + choiceOffset)
        end
        ApplyDialogueParchmentFieldVisuals(tab, invalid)
        DIALOGUE_ACCORDIONS.parchment.fullHeight = (showChoicePair and PARCHMENT_CHOICE_FULL_HEIGHT or PARCHMENT_SINGLE_FULL_HEIGHT)
            + (invalid and PARCHMENT_NOTICE_HEIGHT or 0)
        ApplyDialogueSubTab(tab, tab.activeDialogueTab or "main", selectedDlg)
    else
        tab._dlgParchmentInvalid = false
        ApplyDialogueParchmentFieldVisuals(tab, false)
    end

    local discoveries = draft.discoveries or {}
    local totalDisc = #discoveries
    local hasDiscoveries = totalDisc > 0
    local showSequential = totalDisc > 1
    local selectedDisc = tab.selectedDiscoveryIndex and discoveries[tab.selectedDiscoveryIndex] or nil
    ApplyDiscoveryParchmentValidation(tab, selectedDisc, hasDiscoveries, showSequential)
    EditorPane.RefreshDialogueDropdown(tab, draft)
    EditorPane.RefreshDiscoveryDropdown(tab, draft)
    EditorPane.LayoutSections(tab)
end

function EditorPane.RefreshWorldProfileStatus(tab, draft)
    if not tab or not tab.lblWorldProfileStatus then return end
    if not Addon.WorldProfile or not Addon.WorldProfile.ValidateQuestForMaster then
        tab.lblWorldProfileStatus._fullText = ""
        tab.lblWorldProfileStatus:SetHidden(true)
        return
    end
    draft = draft or (Addon.QuestRepository and Addon.QuestRepository:GetDraft())
    if not draft then
        tab.lblWorldProfileStatus._fullText = ""
        tab.lblWorldProfileStatus:SetHidden(true)
        return
    end

    local res = Addon.WorldProfile:ValidateQuestForMaster(draft, draft.recipientAccount, draft.recipientCharacterName)
    if not res or res.status == "none" then
        tab.lblWorldProfileStatus._fullText = ""
        tab.lblWorldProfileStatus:SetText("")
        tab.lblWorldProfileStatus:SetHidden(true)
        return
    end

    local text
    if res.status == "green" then
        text = "|c33FF33" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_GREEN", res.accountName or "") .. "|r"
    elseif res.status == "red" then
        text = "|cFF5555" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_RED_DLC", res.accountName or "") .. "|r"
    elseif res.reason == "phasing_mismatch" then
        text = "|cFFD700" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_YELLOW_PHASING", res.characterName or res.accountName or "") .. "|r"
    elseif res.reason == "no_char_profile" then
        text = "|cFFD700" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_YELLOW_NO_CHAR", res.characterName or "") .. "|r"
    else
        text = "|cFFD700" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_YELLOW_NO_PROFILE", res.accountName or "") .. "|r"
    end

    tab.lblWorldProfileStatus._fullText = text
    tab.lblWorldProfileStatus:SetText(text)
    tab.lblWorldProfileStatus:SetHidden(false)
end

function EditorPane.RefreshSizeCounter(tab)
    if not tab or not tab.editorSizeLabel then return end
    EVENT_MANAGER:UnregisterForUpdate(SIZE_COUNTER_DEBOUNCE_NAME)
    if not Addon.MailTransport or not Addon.ShareCodec then return end
    local draft = Addon.QuestRepository and Addon.QuestRepository:GetDraft()
    if type(draft) ~= "table" then
        tab.editorSizeLabel:SetText("")
        return
    end
    local code = Addon.ShareCodec:EncodeQuest(draft)
    if type(code) ~= "string" then
        tab.editorSizeLabel:SetText("")
        return
    end
    local plan = Addon.MailTransport:BuildQuestMailPackets("", code, draft.title)
    local maxBudget = Addon.MailTransport:GetMaxTotalBodyChars()
    local ratio = maxBudget > 0 and (plan.totalLen / maxBudget) or 0
    local text
    if not plan.fits then
        text = Addon.Locale:Get("EDITOR_SIZE_COUNTER_OVER", plan.totalLen, maxBudget)
    elseif ratio >= SIZE_COUNTER_WARN_RATIO then
        text = Addon.Locale:Get("EDITOR_SIZE_COUNTER_WARN", plan.totalLen, maxBudget)
    else
        text = Addon.Locale:Get("EDITOR_SIZE_COUNTER_OK", plan.totalLen, maxBudget)
    end
    tab.editorSizeLabel:SetText(text)
end

function EditorPane.ScheduleSizeCounterRefresh(tab)
    if not tab or not tab.editorSizeLabel then return end
    EVENT_MANAGER:UnregisterForUpdate(SIZE_COUNTER_DEBOUNCE_NAME)
    EVENT_MANAGER:RegisterForUpdate(SIZE_COUNTER_DEBOUNCE_NAME, SIZE_COUNTER_DEBOUNCE_MS, function()
        EditorPane.RefreshSizeCounter(tab)
    end)
end

function EditorPane.Refresh(tab)
    local draft = Addon.QuestRepository:GetDraft()
    RefreshEditorBaseAndArea(tab, draft)
    EditorPane.RefreshWorldProfileStatus(tab, draft)
    RefreshEditorTargetConfig(tab, draft)
    RefreshEditorDiscoveries(tab, draft)
    RefreshEditorDialoguesAndOptions(tab, draft)
    EditorPane.RefreshFlowList(tab, draft)
    EditorPane.LayoutSections(tab)
    EditorPane.RefreshSizeCounter(tab)
end
