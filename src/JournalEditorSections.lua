-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0004-objetivos-multiples-inferidos-por-reticula.md
-- Ref: docs/adr/0006-puntos-de-descubrimiento-ocultos.md
-- Ref: docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
-- Ref: docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md
-- Ref: docs/adr/0031-consolidacion-elecciones-irreversibles-feed-y-pergaminos.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.JournalEditorSections = {}
local EditorSections = Addon.JournalEditorSections

local RADIUS_TIERS = {
    { key = "TINY", labelKey = "BTN_RADIUS_TINY" },
    { key = "SMALL", labelKey = "BTN_RADIUS_SMALL" },
    { key = "MEDIUM", labelKey = "BTN_RADIUS_MEDIUM" },
    { key = "LARGE", labelKey = "BTN_RADIUS_LARGE" },
    { key = "HUGE", labelKey = "BTN_RADIUS_HUGE" },
}

local function PopulateRadiusComboBox(dropdownControl, radiiTable, entryField, onSelect)
    local combo = ZO_ComboBox_ObjectFromContainer(dropdownControl)
    if not combo then
        return nil
    end
    combo:SetSortsItems(false)
    for _, tier in ipairs(RADIUS_TIERS) do
        local radiusVal = radiiTable[tier.key]
        local entry = combo:CreateItemEntry(Addon.Locale:Get(tier.labelKey), function()
            onSelect(radiusVal)
        end)
        entry[entryField] = radiusVal
        combo:AddItem(entry)
    end
    return combo
end

local function RefreshParchmentValidation(tab, draft)
    if Addon.JournalEditorPane and Addon.JournalEditorPane.RefreshParchmentValidation then
        Addon.JournalEditorPane.RefreshParchmentValidation(tab, draft)
    end
end

function EditorSections.CreateTabSection(tab, formParent, panelName, tabDef, bodyHeight)
    local key = tabDef.key
    local body = WINDOW_MANAGER:CreateControl(panelName .. "_EdBody_" .. key, formParent, CT_CONTROL)
    body:SetDimensions(510, bodyHeight)
    body:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 0)
    body:SetHidden(tab.activeEditorTab ~= key)

    local sec = {
        key = key,
        localeKey = tabDef.localeKey,
        body = body,
        bodyHeight = bodyHeight,
    }
    table.insert(tab.editorSections, sec)
    tab.editorSectionsByKey[key] = sec
    return sec
end

function EditorSections.BuildBaseFields(tab, formParent, panelName)
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop
    local limits = Addon.Constants.TEXT_LIMITS

    local lblTitle = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputTitle", formParent, CT_LABEL)
    lblTitle:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 0)
    if lblTitle.SetFont then lblTitle:SetFont("ZoFontGameBold") end
    lblTitle:SetText(Addon.Locale:Get("LABEL_INPUT_TITLE"))
    tab.lblInputTitle = lblTitle

    local titleBg, titleEdit = CreateEditBox(
        panelName .. "_TitleEdit", formParent, 510, 30, limits.TITLE, false,
        function(val) Addon.QuestRepository:UpdateDraftFields({ title = val }, true) end
    )
    titleBg:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 22)
    tab.titleBg = titleBg
    tab.titleEdit = titleEdit

    local lblDesc = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputDesc", formParent, CT_LABEL)
    lblDesc:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 64)
    if lblDesc.SetFont then lblDesc:SetFont("ZoFontGameBold") end
    lblDesc:SetText(Addon.Locale:Get("LABEL_INPUT_DESCRIPTION"))
    tab.lblInputDesc = lblDesc

    local descBg, descEdit = CreateEditBox(
        panelName .. "_DescEdit", formParent, 510, 148, limits.DESCRIPTION, true,
        function(val) Addon.QuestRepository:UpdateDraftFields({ description = val }, true) end
    )
    descBg:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 86)
    tab.descBg = descBg
    tab.descEdit = descEdit

    local baseDivider = WINDOW_MANAGER:CreateControl(panelName .. "_BaseDivider1", formParent, CT_TEXTURE)
    baseDivider:SetDimensions(510, 4)
    baseDivider:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 244)
    baseDivider:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    if baseDivider.SetAlpha then baseDivider:SetAlpha(0.5) end
    tab.baseDivider1 = baseDivider

    local lblRecipient = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputRecipient", formParent, CT_LABEL)
    lblRecipient:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 256)
    if lblRecipient.SetFont then lblRecipient:SetFont("ZoFontGameBold") end
    lblRecipient:SetText(Addon.Locale:Get("LABEL_INPUT_RECIPIENT"))
    tab.lblInputRecipient = lblRecipient

    local recipientBg, recipientEdit = CreateEditBox(
        panelName .. "_RecipientEdit", formParent, 250, 30, limits.ACCOUNT_NAME, false,
        function(val)
            Addon.QuestRepository:UpdateDraftFields({ recipientAccount = val }, true)
            if Addon.JournalEditorPane and Addon.JournalEditorPane.RefreshWorldProfileStatus then
                Addon.JournalEditorPane.RefreshWorldProfileStatus(tab)
            end
        end
    )
    recipientBg:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 278)
    tab.recipientBg = recipientBg
    tab.recipientEdit = recipientEdit

    local lblRecipientChar = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputRecipientChar", formParent, CT_LABEL)
    lblRecipientChar:SetAnchor(TOPLEFT, formParent, TOPLEFT, 260, 256)
    if lblRecipientChar.SetFont then lblRecipientChar:SetFont("ZoFontGameBold") end
    lblRecipientChar:SetText(Addon.Locale:Get("LABEL_INPUT_RECIPIENT_CHAR"))
    tab.lblInputRecipientChar = lblRecipientChar

    local recipientCharBg, recipientCharEdit = CreateEditBox(
        panelName .. "_RecipientCharEdit", formParent, 250, 30, limits.CHARACTER_NAME, false,
        function(val)
            Addon.QuestRepository:UpdateDraftFields({ recipientCharacterName = val }, true)
            if Addon.JournalEditorPane and Addon.JournalEditorPane.RefreshWorldProfileStatus then
                Addon.JournalEditorPane.RefreshWorldProfileStatus(tab)
            end
        end
    )
    recipientCharBg:SetAnchor(TOPLEFT, formParent, TOPLEFT, 260, 278)
    tab.recipientCharBg = recipientCharBg
    tab.recipientCharEdit = recipientCharEdit

    local lblSenderChar = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputSenderChar", formParent, CT_LABEL)
    lblSenderChar:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 318)
    if lblSenderChar.SetFont then lblSenderChar:SetFont("ZoFontGameBold") end
    lblSenderChar:SetText(Addon.Locale:Get("LABEL_INPUT_SENDER_CHAR"))
    tab.lblInputSenderChar = lblSenderChar

    local senderCharDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_SenderCharDropdown", formParent, "ZO_ComboBox")
    senderCharDropdown:SetDimensions(250, 28)
    senderCharDropdown:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 340)
    tab.senderCharDropdown = senderCharDropdown

    local senderCharCombo = ZO_ComboBox_ObjectFromContainer(senderCharDropdown)
    if senderCharCombo then
        senderCharCombo:SetSortsItems(false)
        tab.senderCharComboBox = senderCharCombo
    end

    local lblQuestIcon = WINDOW_MANAGER:CreateControl(panelName .. "_LblQuestIcon", formParent, CT_LABEL)
    lblQuestIcon:SetAnchor(TOPLEFT, formParent, TOPLEFT, 260, 318)
    if lblQuestIcon.SetFont then lblQuestIcon:SetFont("ZoFontGameBold") end
    lblQuestIcon:SetText(Addon.Locale:Get("LABEL_QUEST_ICON"))
    tab.lblQuestIcon = lblQuestIcon

    local iconDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_QuestIconDropdown", formParent, "ZO_ComboBox")
    iconDropdown:SetDimensions(250, 28)
    iconDropdown:SetAnchor(TOPLEFT, formParent, TOPLEFT, 260, 340)
    tab.questIconDropdown = iconDropdown

    local iconCombo = ZO_ComboBox_ObjectFromContainer(iconDropdown)
    if iconCombo then
        iconCombo:SetSortsItems(false)
        local noneEntry = iconCombo:CreateItemEntry(Addon.Locale:Get("OPT_QUEST_ICON_NONE"), function()
            Addon.QuestRepository:UpdateDraftFields({ icon = "none" })
        end)
        noneEntry.questIconId = ""
        iconCombo:AddItem(noneEntry)

        for _, iconEntry in ipairs(Addon.Constants.QUEST_ICONS or {}) do
            local label = string.format("|t18:18:%s|t %s", iconEntry.texture, Addon.Locale:Get(iconEntry.localeKey))
            local entry = iconCombo:CreateItemEntry(label, function()
                Addon.QuestRepository:UpdateDraftFields({ icon = iconEntry.id })
            end)
            entry.questIconId = iconEntry.id
            iconCombo:AddItem(entry)
        end
        tab.questIconComboBox = iconCombo
    end
end

function EditorSections.BuildTargetAreaControls(tab, targetBody, panelName)
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton
    local CreateToggleRow = Addon.JournalWidgets.CreateToggleRow

    local targetDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_TargetDropdown", targetBody, "ZO_ComboBox")
    targetDropdown:SetDimensions(436, 28)
    targetDropdown:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 0)
    tab.targetDropdown = targetDropdown

    local targetCombo = ZO_ComboBox_ObjectFromContainer(targetDropdown)
    if targetCombo then
        targetCombo:SetSortsItems(false)
        tab.targetComboBox = targetCombo
    end

    tab.btnRemoveTarget = CreateIconButton(
        panelName .. "_BtnRemoveTarget", targetBody, 28,
        "/esoui/art/buttons/decline_up.dds",
        "/esoui/art/buttons/decline_down.dds",
        "/esoui/art/buttons/decline_over.dds",
        "/esoui/art/buttons/decline_disabled.dds",
        Addon.Locale:Get("TOOLTIP_REMOVE_TARGET"),
        function()
            local idx = tab.selectedTargetIndex
            if not idx then return end
            local draft = Addon.QuestRepository:RemoveDraftTarget(idx)
            local total = draft and #(draft.targets or {}) or 0
            tab.selectedTargetIndex = (total > 0) and math.min(idx, total) or nil
            tab:RefreshEditorPane()
        end
    )
    tab.btnRemoveTarget:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 444, 0)

    tab.btnClearTargets = CreateIconButton(
        panelName .. "_BtnClearTargets", targetBody, 28,
        "/esoui/art/inventory/inventory_tabicon_trash_up.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_down.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_over.dds",
        nil,
        Addon.Locale:Get("TOOLTIP_CLEAR_TARGETS"),
        function()
            tab.selectedTargetIndex = nil
            Addon.QuestRepository:ClearDraftTargets()
        end
    )
    tab.btnClearTargets:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 478, 0)

    local lblAreaSize = WINDOW_MANAGER:CreateControl(panelName .. "_LblAreaSize", targetBody, CT_LABEL)
    lblAreaSize:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 40)
    if lblAreaSize.SetFont then lblAreaSize:SetFont("ZoFontGameBold") end
    lblAreaSize:SetText(Addon.Locale:Get("LABEL_AREA_SIZE"))
    tab.lblAreaSize = lblAreaSize

    local areaSizeDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_AreaSizeDropdown", targetBody, "ZO_ComboBox")
    areaSizeDropdown:SetDimensions(220, 28)
    areaSizeDropdown:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 62)
    tab.areaSizeDropdown = areaSizeDropdown

    tab.areaSizeComboBox = PopulateRadiusComboBox(areaSizeDropdown, Addon.Constants.AREA_RADIUS, "areaRadius", function(radiusVal)
        local idx = tab.selectedTargetIndex
        if idx then
            Addon.QuestRepository:UpdateDraftTarget(idx, { areaRadius = radiusVal })
        end
    end)

    tab.targetOptionalRow, tab.chkTargetOptional = CreateToggleRow(
        panelName .. "_TargetOptionalRow", targetBody,
        Addon.Locale:Get("CHK_TARGET_OPTIONAL"),
        function(isChecked)
            local idx = tab.selectedTargetIndex
            if idx then
                Addon.QuestRepository:UpdateDraftTarget(idx, { optional = isChecked })
            end
        end,
        {
            width = 270,
            labelWidth = 175,
            tooltipText = Addon.Locale:Get("TOOLTIP_TARGET_OPTIONAL"),
        }
    )
    tab.targetOptionalRow:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 240, 64)
end

local function BuildTargetLocationControls(tab, targetBody, panelName)
    local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton
    local CreateToggleRow = Addon.JournalWidgets.CreateToggleRow
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop

    local locDivider = WINDOW_MANAGER:CreateControl(panelName .. "_TargetLocDivider", targetBody, CT_TEXTURE)
    locDivider:SetDimensions(510, 4)
    locDivider:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 104)
    locDivider:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    tab.targetLocDivider = locDivider

    local lblLocHeader = WINDOW_MANAGER:CreateControl(panelName .. "_LblTargetLocHeader", targetBody, CT_LABEL)
    lblLocHeader:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 116)
    if lblLocHeader.SetFont then lblLocHeader:SetFont("ZoFontGameBold") end
    lblLocHeader:SetText(Addon.Locale:Get("LABEL_TARGET_LOC_SECTION"))
    tab.lblTargetLocHeader = lblLocHeader

    tab.targetLocRequiredRow, tab.chkTargetLocRequired = CreateToggleRow(
        panelName .. "_TargetLocRequiredRow", targetBody,
        Addon.Locale:Get("CHK_TARGET_LOC_REQUIRED"),
        function(isChecked)
            local idx = tab.selectedTargetIndex
            if idx then
                Addon.QuestRepository:UpdateDraftTarget(idx, { locationRequired = isChecked })
            end
        end,
        {
            width = 220,
            labelWidth = 120,
            tooltipText = Addon.Locale:Get("NOTE_TARGET_LOC_REQUIRED"),
        }
    )
    tab.targetLocRequiredRow:SetAnchor(LEFT, lblLocHeader, RIGHT, 24, 0)

    tab.btnCaptureTargetLoc = CreateStyledButton(panelName .. "_BtnCaptureTargetLoc", targetBody, 140, 28, Addon.Locale:Get("BTN_CAPTURE_TARGET_LOC"), function()
        local idx = tab.selectedTargetIndex
        local draft = Addon.QuestRepository:GetDraft()
        if not (idx and draft.targets and draft.targets[idx]) then return end
        local zoneId, worldX, _, worldZ = GetUnitWorldPosition("player")
        if not zoneId or zoneId == 0 or not worldX or not worldZ then
            Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_DISCOVERY_INVALID_POS"), true)
            return
        end
        local updated = Addon.QuestRepository:CaptureDraftTargetLocation(idx, zoneId, worldX, worldZ)
        if updated then
            local meters = math.floor((updated.radius or Addon.Constants.DISCOVERY_RADIUS.MEDIUM) / 100)
            Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_TARGET_LOC_CAPTURED", updated.name or "", meters), false)
        end
    end)
    tab.btnCaptureTargetLoc:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 148)
    Addon.JournalWidgets.AttachTooltip(tab.btnCaptureTargetLoc, Addon.Locale:Get("TOOLTIP_CAPTURE_TARGET_LOC"))

    tab.btnClearTargetLoc = CreateIconButton(
        panelName .. "_BtnClearTargetLoc", targetBody, 28,
        "/esoui/art/buttons/decline_up.dds",
        "/esoui/art/buttons/decline_down.dds",
        "/esoui/art/buttons/decline_over.dds",
        "/esoui/art/buttons/decline_disabled.dds",
        Addon.Locale:Get("TOOLTIP_CLEAR_TARGET_LOC"),
        function()
            if tab.selectedTargetIndex then
                Addon.QuestRepository:ClearDraftTargetLocation(tab.selectedTargetIndex)
            end
        end
    )
    tab.btnClearTargetLoc:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 148, 148)

    local locRadDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_TargetLocRadDropdown", targetBody, "ZO_ComboBox")
    locRadDropdown:SetDimensions(180, 28)
    locRadDropdown:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 184, 148)
    tab.targetLocRadDropdown = locRadDropdown

    tab.targetLocRadComboBox = PopulateRadiusComboBox(locRadDropdown, Addon.Constants.DISCOVERY_RADIUS, "locRadius", function(radiusVal)
        if tab.selectedTargetIndex then
            Addon.QuestRepository:UpdateDraftTarget(tab.selectedTargetIndex, { radius = radiusVal })
        end
    end)

    local lblTargetCustomMsg = WINDOW_MANAGER:CreateControl(panelName .. "_LblTargetCustomMsg", targetBody, CT_LABEL)
    lblTargetCustomMsg:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 192)
    if lblTargetCustomMsg.SetFont then lblTargetCustomMsg:SetFont("ZoFontGameBold") end
    lblTargetCustomMsg:SetText(Addon.Locale:Get("OPT_TARGET_MSG_ELIMINATION"))
    tab.lblTargetCustomMsg = lblTargetCustomMsg

    local targetCustomBg, targetCustomEdit = CreateEditBox(
        panelName .. "_TargetCustomMsgEdit", targetBody, 510, 30, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, false,
        function(val)
            local idx = tab.selectedTargetIndex
            if idx then
                Addon.QuestRepository:UpdateDraftTarget(idx, { customMessage = val }, true)
            end
        end
    )
    targetCustomBg:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 212)
    tab.targetCustomBg = targetCustomBg
    tab.targetCustomEdit = targetCustomEdit

    local lblTargetInLocMsg = WINDOW_MANAGER:CreateControl(panelName .. "_LblTargetInLocMsg", targetBody, CT_LABEL)
    lblTargetInLocMsg:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 192)
    if lblTargetInLocMsg.SetFont then lblTargetInLocMsg:SetFont("ZoFontGameBold") end
    lblTargetInLocMsg:SetText(Addon.Locale:Get("OPT_TARGET_MSG_IN_LOCATION"))
    lblTargetInLocMsg:SetHidden(true)
    tab.lblTargetInLocMsg = lblTargetInLocMsg

    local targetInLocBg, targetInLocEdit = CreateEditBox(
        panelName .. "_TargetInLocMsgEdit", targetBody, 510, 30, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, false,
        function(val)
            local idx = tab.selectedTargetIndex
            if idx then
                Addon.QuestRepository:UpdateDraftTarget(idx, { customMessageInLocation = val }, true)
            end
        end
    )
    targetInLocBg:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 212)
    targetInLocBg:SetHidden(true)
    tab.targetInLocBg = targetInLocBg
    tab.targetInLocEdit = targetInLocEdit
end

function EditorSections.BuildTargetConfigControls(tab, targetBody, panelName)
    BuildTargetLocationControls(tab, targetBody, panelName)
end

function EditorSections.BuildDiscoveryControls(tab, discBody, panelName)
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton

    local function MoveSelectedDiscovery(delta)
        local idx = tab.selectedDiscoveryIndex
        if not idx then return end
        local _, newIdx = Addon.QuestRepository:MoveDraftDiscoveryPoint(idx, delta)
        if newIdx then
            tab.selectedDiscoveryIndex = newIdx
            tab:RefreshEditorPane()
        end
    end

    tab.btnCaptureDiscovery = CreateIconButton(
        panelName .. "_BtnCaptureDiscovery", discBody, 28,
        "/esoui/art/buttons/plus_up.dds",
        "/esoui/art/buttons/plus_down.dds",
        "/esoui/art/buttons/plus_over.dds",
        "/esoui/art/buttons/plus_disabled.dds",
        Addon.Locale:Get("TOOLTIP_ADD_DISCOVERY"),
        function()
            local draft = Addon.QuestRepository:GetDraft()
            local hasExisting = #(draft.discoveries or {}) > 0
            local msgText = (not hasExisting and tab.discoveryMsgEdit) and tab.discoveryMsgEdit:GetText() or nil
            local updatedDraft, countOrErr = Addon.TargetCapture:CaptureDiscoveryPoint(msgText)
            if updatedDraft and type(countOrErr) == "number" and countOrErr > 0 then
                tab.selectedDiscoveryIndex = countOrErr
                Addon.QuestRepository:UpdateDraftFields({ discoveryMessage = "" }, true)
                tab:RefreshEditorPane()
            end
        end
    )
    tab.btnCaptureDiscovery:SetAnchor(TOPLEFT, discBody, TOPLEFT, 0, 0)

    local discoveryDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DiscoveryDropdown", discBody, "ZO_ComboBox")
    discoveryDropdown:SetDimensions(404, 28)
    discoveryDropdown:SetAnchor(TOPLEFT, discBody, TOPLEFT, 34, 0)
    tab.discoveryDropdown = discoveryDropdown

    local discCombo = ZO_ComboBox_ObjectFromContainer(discoveryDropdown)
    if discCombo then
        discCombo:SetSortsItems(false)
        tab.discoveryComboBox = discCombo
    end

    tab.btnRemoveDiscovery = CreateIconButton(
        panelName .. "_BtnRemoveDiscovery", discBody, 28,
        "/esoui/art/buttons/decline_up.dds",
        "/esoui/art/buttons/decline_down.dds",
        "/esoui/art/buttons/decline_over.dds",
        "/esoui/art/buttons/decline_disabled.dds",
        Addon.Locale:Get("TOOLTIP_REMOVE_DISCOVERY"),
        function()
            local idx = tab.selectedDiscoveryIndex
            if not idx then return end
            local draft = Addon.QuestRepository:RemoveDraftDiscoveryPoint(idx)
            local total = draft and #(draft.discoveries or {}) or 0
            tab.selectedDiscoveryIndex = (total == 0) and nil or math.min(idx, total)
            tab:RefreshEditorPane()
        end
    )
    tab.btnRemoveDiscovery:SetAnchor(TOPLEFT, discBody, TOPLEFT, 444, 0)

    tab.btnClearDiscoveries = CreateIconButton(
        panelName .. "_BtnClearDiscoveries", discBody, 28,
        "/esoui/art/inventory/inventory_tabicon_trash_up.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_down.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_over.dds",
        nil,
        Addon.Locale:Get("TOOLTIP_CLEAR_DISCOVERIES"),
        function()
            tab.selectedDiscoveryIndex = nil
            Addon.QuestRepository:ClearDraftDiscoveries()
        end
    )
    tab.btnClearDiscoveries:SetAnchor(TOPLEFT, discBody, TOPLEFT, 478, 0)

    tab.btnMoveDiscoveryUp = CreateIconButton(
        panelName .. "_BtnMoveDiscoveryUp", discBody, 28,
        "/esoui/art/buttons/large_uparrow_up.dds",
        "/esoui/art/buttons/large_uparrow_down.dds",
        "/esoui/art/buttons/large_uparrow_over.dds",
        "/esoui/art/buttons/large_uparrow_disabled.dds",
        Addon.Locale:Get("TOOLTIP_MOVE_DISCOVERY_UP"),
        function()
            MoveSelectedDiscovery(-1)
        end
    )
    tab.btnMoveDiscoveryUp:SetAnchor(TOPLEFT, discBody, TOPLEFT, 444, 36)

    tab.btnMoveDiscoveryDown = CreateIconButton(
        panelName .. "_BtnMoveDiscoveryDown", discBody, 28,
        "/esoui/art/buttons/large_downarrow_up.dds",
        "/esoui/art/buttons/large_downarrow_down.dds",
        "/esoui/art/buttons/large_downarrow_over.dds",
        "/esoui/art/buttons/large_downarrow_disabled.dds",
        Addon.Locale:Get("TOOLTIP_MOVE_DISCOVERY_DOWN"),
        function()
            MoveSelectedDiscovery(1)
        end
    )
    tab.btnMoveDiscoveryDown:SetAnchor(TOPLEFT, discBody, TOPLEFT, 478, 36)
end

function EditorSections.BuildDiscoveryInputs(tab, discBody, panelName)
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop
    local CreateToggleRow = Addon.JournalWidgets.CreateToggleRow

    local function SetDiscRad(radius)
        local draft = Addon.QuestRepository:GetDraft()
        local idx = tab.selectedDiscoveryIndex
        if idx and draft.discoveries and draft.discoveries[idx] then
            Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { radius = radius })
        else
            Addon.QuestRepository:UpdateDraftFields({ discoveryRadius = radius })
        end
    end

    local discRadDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DiscRadDropdown", discBody, "ZO_ComboBox")
    discRadDropdown:SetDimensions(220, 28)
    discRadDropdown:SetAnchor(TOPLEFT, discBody, TOPLEFT, 0, 36)
    tab.discRadDropdown = discRadDropdown

    tab.discRadComboBox = PopulateRadiusComboBox(discRadDropdown, Addon.Constants.DISCOVERY_RADIUS, "discRadius", function(radiusVal)
        SetDiscRad(radiusVal)
    end)

    tab.discoveryRequiredRow, tab.chkDiscoveryRequired = CreateToggleRow(
        panelName .. "_DiscoveryRequiredRow", discBody,
        Addon.Locale:Get("CHK_OBJECTIVE_REQUIRED"),
        function(isChecked)
            local idx = tab.selectedDiscoveryIndex
            if idx then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { required = isChecked })
            end
        end,
        {
            width = 270,
            labelWidth = 175,
            tooltipText = Addon.Locale:Get("TOOLTIP_DISCOVERY_REQUIRED"),
        }
    )
    tab.discoveryRequiredRow:SetAnchor(TOPLEFT, discBody, TOPLEFT, 240, 38)

    tab.discoverySequentialRow, tab.chkDiscoverySequential = CreateToggleRow(
        panelName .. "_DiscoverySequentialRow", discBody,
        Addon.Locale:Get("CHK_DISCOVERY_SEQUENTIAL"),
        function(isChecked)
            Addon.QuestRepository:UpdateDraftFields({ sequentialDiscoveries = isChecked })
        end,
        {
            width = 510,
            labelWidth = 260,
            tooltipText = Addon.Locale:Get("TOOLTIP_DISCOVERY_SEQUENTIAL"),
        }
    )
    tab.discoverySequentialRow:SetAnchor(TOPLEFT, discBody, TOPLEFT, 0, 72)

    local lblDiscoveryMsg = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscoveryMsg", discBody, CT_LABEL)
    lblDiscoveryMsg:SetAnchor(TOPLEFT, discBody, TOPLEFT, 0, 100)
    if lblDiscoveryMsg.SetFont then lblDiscoveryMsg:SetFont("ZoFontGameBold") end
    lblDiscoveryMsg:SetText(Addon.Locale:Get("LABEL_DISCOVERY_MSG"))
    tab.lblDiscoveryMsg = lblDiscoveryMsg

    local discMsgBg, discMsgEdit = CreateEditBox(
        panelName .. "_DiscoveryMsgEdit", discBody, 510, 30, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDiscoveryIndex
            if idx and draft.discoveries and draft.discoveries[idx] then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { message = val }, true)
                Addon.JournalEditorPane.RefreshDiscoveryDropdown(tab, draft)
                Addon.JournalEditorPane.RefreshDiscoveryMessageIndicator(tab, draft)
                Addon.JournalEditorPane.LayoutSections(tab)
            else
                Addon.QuestRepository:UpdateDraftFields({ discoveryMessage = val }, true)
            end
        end
    )
    discMsgBg:SetAnchor(TOPLEFT, discBody, TOPLEFT, 0, 122)
    tab.discoveryMsgBg = discMsgBg
    tab.discoveryMsgEdit = discMsgEdit

    local limits = Addon.Constants.TEXT_LIMITS

    local discDivider = WINDOW_MANAGER:CreateControl(panelName .. "_DiscParchmentDivider", discBody, CT_TEXTURE)
    discDivider:SetDimensions(510, 4)
    discDivider:SetAnchor(TOPLEFT, discMsgBg, BOTTOMLEFT, 0, 12)
    discDivider:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    if discDivider.SetAlpha then discDivider:SetAlpha(0.5) end
    tab.discParchmentDivider = discDivider

    local lblDiscParchHeader = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscParchmentHeader", discBody, CT_LABEL)
    lblDiscParchHeader:SetDimensions(510, 22)
    lblDiscParchHeader:SetAnchor(TOPLEFT, discDivider, BOTTOMLEFT, 0, 8)
    if lblDiscParchHeader.SetFont then lblDiscParchHeader:SetFont("ZoFontGameBold") end
    lblDiscParchHeader:SetText(string.format("|cE8D5A0%s|r", Addon.Locale:Get("LABEL_DISCOVERY_ACCORDION_PARCHMENT")))
    tab.lblDiscParchmentHeader = lblDiscParchHeader

    tab.discParchmentEnabledRow, tab.chkDiscParchmentEnabled = CreateToggleRow(
        panelName .. "_DiscParchmentEnabledRow", discBody,
        Addon.Locale:Get("OPT_DISCOVERY_PARCHMENT_ENABLED"),
        function(isChecked)
            local idx = tab.selectedDiscoveryIndex
            if idx then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { parchmentEnabled = isChecked })
            end
        end,
        {
            width = 510,
            labelWidth = 260,
            tooltipText = Addon.Locale:Get("TOOLTIP_DISCOVERY_PARCHMENT_ENABLED"),
        }
    )
    tab.discParchmentEnabledRow:SetAnchor(TOPLEFT, lblDiscParchHeader, BOTTOMLEFT, 0, 4)

    local lblDiscParchmentMedium = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscParchmentMedium", discBody, CT_LABEL)
    lblDiscParchmentMedium:SetDimensions(180, 20)
    lblDiscParchmentMedium:SetAnchor(TOPLEFT, tab.discParchmentEnabledRow, BOTTOMLEFT, 0, 10)
    if lblDiscParchmentMedium.SetFont then lblDiscParchmentMedium:SetFont("ZoFontGameBold") end
    lblDiscParchmentMedium:SetText(Addon.Locale:Get("LABEL_PARCHMENT_MEDIUM"))
    tab.lblDiscParchmentMedium = lblDiscParchmentMedium

    local discParchmentDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DiscParchmentMediumDropdown", discBody, "ZO_ComboBox")
    discParchmentDropdown:SetDimensions(180, 28)
    discParchmentDropdown:SetAnchor(TOPLEFT, lblDiscParchmentMedium, BOTTOMLEFT, 0, 2)
    tab.discParchmentMediumDropdown = discParchmentDropdown

    local discParchmentCombo = ZO_ComboBox_ObjectFromContainer(discParchmentDropdown)
    if discParchmentCombo then
        discParchmentCombo:SetSortsItems(false)
        for _, opt in ipairs(Addon.Constants.PARCHMENT_MEDIUMS or {}) do
            local entry = discParchmentCombo:CreateItemEntry(Addon.Locale:Get(opt.localeKey), function()
                local idx = tab.selectedDiscoveryIndex
                if idx then
                    Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { parchmentMedium = opt.id })
                end
            end)
            entry.parchmentMedium = opt.id
            discParchmentCombo:AddItem(entry)
        end
        tab.discParchmentMediumComboBox = discParchmentCombo
    end

    local lblDiscParchmentTitle = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscParchmentTitle", discBody, CT_LABEL)
    lblDiscParchmentTitle:SetDimensions(318, 20)
    lblDiscParchmentTitle:SetAnchor(TOPLEFT, lblDiscParchmentMedium, TOPRIGHT, 12, 0)
    if lblDiscParchmentTitle.SetFont then lblDiscParchmentTitle:SetFont("ZoFontGameBold") end
    lblDiscParchmentTitle:SetText(Addon.Locale:Get("LABEL_DIALOGUE_PARCHMENT_TITLE"))
    tab.lblDiscParchmentTitle = lblDiscParchmentTitle

    local discParchmentTitleBg, discParchmentTitleEdit = CreateEditBox(
        panelName .. "_DiscParchmentTitleEdit", discBody, 318, 30, limits.DIALOGUE_PARCHMENT_TITLE, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDiscoveryIndex
            if idx and draft.discoveries and draft.discoveries[idx] then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { parchmentTitle = val }, true)
                RefreshParchmentValidation(tab, draft)
            end
        end
    )
    discParchmentTitleBg:SetAnchor(TOPLEFT, lblDiscParchmentTitle, BOTTOMLEFT, 0, 2)
    tab.discParchmentTitleBg = discParchmentTitleBg
    tab.discParchmentTitleEdit = discParchmentTitleEdit

    local lblDiscParchmentBody = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscParchmentBody", discBody, CT_LABEL)
    lblDiscParchmentBody:SetAnchor(TOPLEFT, discParchmentDropdown, BOTTOMLEFT, 0, 10)
    if lblDiscParchmentBody.SetFont then lblDiscParchmentBody:SetFont("ZoFontGameBold") end
    lblDiscParchmentBody:SetText(Addon.Locale:Get("LABEL_DIALOGUE_PARCHMENT_BODY"))
    tab.lblDiscParchmentBody = lblDiscParchmentBody

    local discParchmentBodyBg, discParchmentBodyEdit = CreateEditBox(
        panelName .. "_DiscParchmentBodyEdit", discBody, 510, Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT, limits.DIALOGUE_PARCHMENT_BODY, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDiscoveryIndex
            if idx and draft.discoveries and draft.discoveries[idx] then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { parchmentBody = val }, true)
                RefreshParchmentValidation(tab, draft)
            end
        end
    )
    discParchmentBodyBg:SetAnchor(TOPLEFT, lblDiscParchmentBody, BOTTOMLEFT, 0, 2)
    tab.discParchmentBodyBg = discParchmentBodyBg
    tab.discParchmentBodyEdit = discParchmentBodyEdit

    local lblDiscParchmentError = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscParchmentError", discBody, CT_LABEL)
    lblDiscParchmentError:SetDimensions(510, 16)
    lblDiscParchmentError:SetAnchor(TOPLEFT, discParchmentBodyBg, BOTTOMLEFT, 0, 4)
    if lblDiscParchmentError.SetFont then lblDiscParchmentError:SetFont("ZoFontGameSmall") end
    if lblDiscParchmentError.SetColor then lblDiscParchmentError:SetColor(0.95, 0.28, 0.28, 1.0) end
    lblDiscParchmentError:SetHidden(true)
    tab.lblDiscParchmentError = lblDiscParchmentError
end

function EditorSections.BuildDialogueControls(tab, dlgBody, panelName)
    local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton

    local lblLastNpc = WINDOW_MANAGER:CreateControl(panelName .. "_LblLastNpc", dlgBody, CT_LABEL)
    lblLastNpc:SetDimensions(506, 22)
    lblLastNpc:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 4, 0)
    if lblLastNpc.SetFont then lblLastNpc:SetFont("ZoFontGame") end
    tab.lblLastNpc = lblLastNpc

    tab.btnAddLastNpc = CreateStyledButton(panelName .. "_BtnAddLastNpc", dlgBody, 115, 28, Addon.Locale:Get("BTN_ADD_LAST_NPC"), function()
        local preDraft = Addon.QuestRepository:GetDraft()
        local isFirst = #(preDraft.dialogues or {}) == 0
        local initResp = (isFirst and tab.dlgResponseEdit and tab.dlgResponseEdit:GetText()) or ""
        local initClue = (isFirst and tab.clueEdit and tab.clueEdit:GetText()) or ""
        local _, resultOrErr = Addon.QuestRepository:AddDraftDialogueFromLastNpc(initResp, initClue)
        if type(resultOrErr) == "number" then
            tab.selectedDialogueIndex = resultOrErr
            local entry = (Addon.QuestRepository:GetDraft().dialogues or {})[resultOrErr]
            if entry then
                Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_DIALOGUE_ADDED", entry.npcName), false)
                if Addon.TargetCapture and Addon.TargetCapture.NotifyCaptureValidationWarning then
                    Addon.TargetCapture:NotifyCaptureValidationWarning(Addon.QuestRepository:GetDraft())
                end
            end
            tab:RefreshEditorPane()
        elseif type(resultOrErr) == "string" then
            Addon.Announcements:ShowAlert(resultOrErr, true)
        end
    end)
    tab.btnAddLastNpc:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 0, 24)
    Addon.JournalWidgets.AttachTooltip(tab.btnAddLastNpc, Addon.Locale:Get("TOOLTIP_ADD_LAST_NPC"))

    local dialogueDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DialogueDropdown", dlgBody, "ZO_ComboBox")
    dialogueDropdown:SetDimensions(352, 28)
    dialogueDropdown:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 120, 24)
    tab.dialogueDropdown = dialogueDropdown

    local dialogueCombo = ZO_ComboBox_ObjectFromContainer(dialogueDropdown)
    if dialogueCombo then
        dialogueCombo:SetSortsItems(false)
        tab.dialogueComboBox = dialogueCombo
    end

    tab.btnClearDialogues = CreateIconButton(
        panelName .. "_BtnClearDialogues", dlgBody, 28,
        "/esoui/art/inventory/inventory_tabicon_trash_up.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_down.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_over.dds",
        nil,
        Addon.Locale:Get("TOOLTIP_CLEAR_DIALOGUES"),
        function()
            tab.selectedDialogueIndex = nil
            Addon.QuestRepository:ClearDraftDialogues()
        end
    )
    tab.btnClearDialogues:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 478, 24)

    local dialogueStepDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DialogueStepDropdown", dlgBody, "ZO_ComboBox")
    dialogueStepDropdown:SetDimensions(390, 28)
    dialogueStepDropdown:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 0, 58)
    tab.dialogueStepDropdown = dialogueStepDropdown

    local dialogueStepCombo = ZO_ComboBox_ObjectFromContainer(dialogueStepDropdown)
    if dialogueStepCombo then
        dialogueStepCombo:SetSortsItems(false)
        tab.dialogueStepComboBox = dialogueStepCombo
    end

    tab.btnAddDialogueStep = CreateStyledButton(
        panelName .. "_BtnAddDialogueStep", dlgBody, 76, 28,
        Addon.Locale:Get("BTN_ADD_DIALOGUE_STEP"),
        function()
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            local selected = idx and draft.dialogues and draft.dialogues[idx]
            if not selected then return end
            local _, resultOrErr = Addon.QuestRepository:AddDraftDialogue(
                selected.npcName,
                selected.zoneId,
                "",
                "",
                selected.required == true,
                selected.poiIndex,
                selected.masterPoiCompleted,
                nil,
                selected.mapId,
                selected.x,
                selected.y,
                selected.mapName
            )
            if type(resultOrErr) == "number" then
                tab.selectedDialogueIndex = resultOrErr
                Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_DIALOGUE_ADDED", selected.npcName), false)
                tab:RefreshEditorPane()
            elseif type(resultOrErr) == "string" then
                Addon.Announcements:ShowAlert(resultOrErr, true)
            end
        end
    )
    tab.btnAddDialogueStep:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 396, 58)
    tab.btnAddDialogueStep:SetHandler("OnMouseEnter", function(ctrl)
        ZO_Tooltips_ShowTextTooltip(ctrl, TOP, Addon.Locale:Get("TOOLTIP_ADD_DIALOGUE_STEP"))
    end)
    tab.btnAddDialogueStep:SetHandler("OnMouseExit", function()
        ZO_Tooltips_HideTextTooltip()
    end)

    tab.btnRemoveDialogue = CreateIconButton(
        panelName .. "_BtnRemoveDialogue", dlgBody, 28,
        "/esoui/art/buttons/decline_up.dds",
        "/esoui/art/buttons/decline_down.dds",
        "/esoui/art/buttons/decline_over.dds",
        "/esoui/art/buttons/decline_disabled.dds",
        Addon.Locale:Get("TOOLTIP_REMOVE_DIALOGUE"),
        function()
            local idx = tab.selectedDialogueIndex
            if not idx then return end
            local draft = Addon.QuestRepository:GetDraft()
            local idxA, _, idxB = Addon.JournalEditorPane.FindDialogueChoicePair(draft, idx)
            if idxA and idxB and idxA ~= idxB then
                local hi = math.max(idxA, idxB)
                local lo = math.min(idxA, idxB)
                Addon.QuestRepository:RemoveDraftDialogue(hi)
                Addon.QuestRepository:RemoveDraftDialogue(lo)
            else
                Addon.QuestRepository:RemoveDraftDialogue(idx)
            end
            local count = #(Addon.QuestRepository:GetDraft().dialogues or {})
            tab.selectedDialogueIndex = (count > 0) and math.min(idx, count) or nil
            tab:RefreshEditorPane()
        end
    )
    tab.btnRemoveDialogue:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 478, 58)
end

local function ResolveParchmentTargetIndex(tab, draft)
    local idx = tab.selectedDialogueIndex
    if not idx then return nil end
    local idxA, _, idxB = Addon.JournalEditorPane.FindDialogueChoicePair(draft, idx)
    if idxB and tab.dlgParchmentChoice == "B" then
        return idxB
    end
    return idxA or idx
end

local function ResolveChoiceAnchorIndex(tab, draft)
    local idx = tab.selectedDialogueIndex
    if not idx then return nil end
    local idxA = Addon.JournalEditorPane.FindDialogueChoicePair(draft, idx)
    return idxA or idx
end

local function CreateDialogueTab(dlgBody, panelName, suffix, buttonX, onSelect)
    local btn = Addon.JournalWidgets.CreateStyledButton(
        panelName .. "_BtnDlg" .. suffix .. "Accordion",
        dlgBody,
        166,
        28,
        "",
        onSelect
    )
    btn:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, buttonX, 94)

    local container = WINDOW_MANAGER:CreateControl(panelName .. "_Dlg" .. suffix .. "BodyContainer", dlgBody, CT_SCROLL)
    container:SetDimensions(510, 0)
    container:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 0, 128)
    container:SetAlpha(0)
    container:SetHidden(true)

    return btn, container
end

function EditorSections.BuildDialogueInputs(tab, dlgBody, panelName)
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop
    local CreateToggleRow = Addon.JournalWidgets.CreateToggleRow
    local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton
    local limits = Addon.Constants.TEXT_LIMITS

    local mainHeaderBtn, mainContainer = CreateDialogueTab(
        dlgBody, panelName, "Main", 0,
        function()
            if Addon.JournalEditorPane and Addon.JournalEditorPane.ToggleDialogueAccordion then
                Addon.JournalEditorPane.ToggleDialogueAccordion(tab, "main")
            end
        end
    )
    mainContainer:SetAlpha(1)
    mainContainer:SetHidden(false)
    tab.dlgMainHeaderBg = mainHeaderBtn
    tab.btnDlgMainAccordion = mainHeaderBtn
    tab.dlgMainBodyContainer = mainContainer
    tab.dlgMainIsOpen = true

    tab.dialogueRequiredRow, tab.chkDialogueRequired = CreateToggleRow(
        panelName .. "_DialogueRequiredRow", mainContainer,
        Addon.Locale:Get("CHK_OBJECTIVE_REQUIRED"),
        function(isChecked)
            local idx = tab.selectedDialogueIndex
            if idx then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { required = isChecked })
            end
        end,
        {
            width = 210,
            labelWidth = 110,
            tooltipText = Addon.Locale:Get("TOOLTIP_DIALOGUE_REQUIRED"),
        }
    )
    tab.dialogueRequiredRow:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 6)

    tab.dlgIsChoiceRow, tab.chkDlgIsChoice = CreateToggleRow(
        panelName .. "_DlgIsChoiceRow", mainContainer,
        Addon.Locale:Get("CHK_DIALOGUE_IS_CHOICE"),
        function(isChecked)
            local idx = tab.selectedDialogueIndex
            if not idx then return end
            local draft = Addon.QuestRepository:GetDraft()
            local selected = draft.dialogues and draft.dialogues[idx]
            if not selected then return end
            if isChecked and Addon.QuestDraftStore:HasVampireAltDialogue(draft.dialogues) then
                tab:RefreshEditorPane()
                return
            end
            local CHOICE_GROUP_ID = "1"
            local idxA, _, idxB, entryB = Addon.JournalEditorPane.FindDialogueChoicePair(draft, idx)
            if isChecked then
                Addon.QuestRepository:UpdateDraftDialogue(idxA or idx, { choiceGroup = CHOICE_GROUP_ID }, true)
                if not idxB then
                    local _, newIdx = Addon.QuestRepository:AddDraftDialogue(
                        selected.npcName,
                        selected.zoneId,
                        "",
                        "",
                        selected.required == true,
                        selected.poiIndex,
                        selected.masterPoiCompleted,
                        nil,
                        selected.mapId,
                        selected.x,
                        selected.y,
                        selected.mapName,
                        CHOICE_GROUP_ID
                    )
                    if type(newIdx) ~= "number" and Addon.Announcements and type(newIdx) == "string" then
                        Addon.Announcements:ShowAlert(newIdx, true)
                    end
                end
                tab.selectedDialogueIndex = idxA or idx
            else
                if idxA then
                    Addon.QuestRepository:UpdateDraftDialogue(idxA, { choiceGroup = false }, true)
                end
                if idxB and entryB then
                    local bClue = (entryB.clue or ""):gsub("^%s+", ""):gsub("%s+$", "")
                    local bResp = (entryB.response or ""):gsub("^%s+", ""):gsub("%s+$", "")
                    if bClue == "" and bResp == "" then
                        Addon.QuestRepository:RemoveDraftDialogue(idxB)
                        local count = #(Addon.QuestRepository:GetDraft().dialogues or {})
                        tab.selectedDialogueIndex = (count > 0) and math.min(idxA or idx, count) or nil
                    else
                        Addon.QuestRepository:UpdateDraftDialogue(idxB, { choiceGroup = false }, true)
                        tab.selectedDialogueIndex = idxA or idx
                    end
                end
            end
            tab:RefreshEditorPane()
        end,
        {
            width = 284,
            labelWidth = 180,
            tooltipText = Addon.Locale:Get("TOOLTIP_DIALOGUE_IS_CHOICE"),
        }
    )
    tab.dlgIsChoiceRow:SetAnchor(LEFT, tab.dialogueRequiredRow, RIGHT, 16, 0)

    local lblDlgChoiceDisabled = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgChoiceDisabled", mainContainer, CT_LABEL)
    lblDlgChoiceDisabled:SetDimensions(510, 30)
    lblDlgChoiceDisabled:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 30)
    if lblDlgChoiceDisabled.SetFont then lblDlgChoiceDisabled:SetFont("ZoFontGameSmall") end
    if lblDlgChoiceDisabled.SetColor then lblDlgChoiceDisabled:SetColor(0.95, 0.72, 0.35, 1) end
    lblDlgChoiceDisabled:SetText(Addon.Locale:Get("LABEL_DIALOGUE_CHOICE_DISABLED_VAMPIRE"))
    lblDlgChoiceDisabled:SetHidden(true)
    tab.lblDlgChoiceDisabled = lblDlgChoiceDisabled

    local lblClue = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputClue", mainContainer, CT_LABEL)
    lblClue:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 34)
    if lblClue.SetFont then lblClue:SetFont("ZoFontGameBold") end
    lblClue:SetText(Addon.Locale:Get("LABEL_INPUT_CLUE"))
    tab.lblInputClue = lblClue

    local clueBg, clueEdit = CreateEditBox(
        panelName .. "_ClueEdit", mainContainer, 510, 30, Addon.Constants.TEXT_LIMITS.DIALOGUE_OPTION, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { clue = val }, true)
            end
        end
    )
    clueBg:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 56)
    tab.clueBg = clueBg
    tab.clueEdit = clueEdit

    local lblDlgResponse = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgResponse", mainContainer, CT_LABEL)
    lblDlgResponse:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 96)
    if lblDlgResponse.SetFont then lblDlgResponse:SetFont("ZoFontGameBold") end
    lblDlgResponse:SetText(Addon.Locale:Get("LABEL_DIALOGUE_RESPONSE"))
    tab.lblDlgResponse = lblDlgResponse

    local dlgResponseBg, dlgResponseEdit = CreateEditBox(
        panelName .. "_DlgResponseEdit", mainContainer, 510, Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT, Addon.Constants.TEXT_LIMITS.DIALOGUE_RESPONSE, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { response = val }, true)
            end
        end
    )
    dlgResponseBg:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 118)
    tab.dlgResponseBg = dlgResponseBg
    tab.dlgResponseEdit = dlgResponseEdit

    local lblDlgChoiceBClue = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgChoiceBClue", mainContainer, CT_LABEL)
    lblDlgChoiceBClue:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 210)
    if lblDlgChoiceBClue.SetFont then lblDlgChoiceBClue:SetFont("ZoFontGameBold") end
    lblDlgChoiceBClue:SetText(Addon.Locale:Get("LABEL_DIALOGUE_CHOICE_B_OPTION"))
    lblDlgChoiceBClue:SetHidden(true)
    tab.lblDlgChoiceBClue = lblDlgChoiceBClue

    local dlgChoiceBClueBg, dlgChoiceBClueEdit = CreateEditBox(
        panelName .. "_DlgChoiceBClueEdit", mainContainer, 510, 30, Addon.Constants.TEXT_LIMITS.DIALOGUE_OPTION, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                local _, _, idxB = Addon.JournalEditorPane.FindDialogueChoicePair(draft, idx)
                if idxB then
                    Addon.QuestRepository:UpdateDraftDialogue(idxB, { clue = val }, true)
                end
            end
        end
    )
    dlgChoiceBClueBg:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 232)
    dlgChoiceBClueBg:SetHidden(true)
    tab.dlgChoiceBClueBg = dlgChoiceBClueBg
    tab.dlgChoiceBClueEdit = dlgChoiceBClueEdit

    local lblDlgChoiceBResponse = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgChoiceBResponse", mainContainer, CT_LABEL)
    lblDlgChoiceBResponse:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 270)
    if lblDlgChoiceBResponse.SetFont then lblDlgChoiceBResponse:SetFont("ZoFontGameBold") end
    lblDlgChoiceBResponse:SetText(Addon.Locale:Get("LABEL_DIALOGUE_CHOICE_B_RESPONSE"))
    lblDlgChoiceBResponse:SetHidden(true)
    tab.lblDlgChoiceBResponse = lblDlgChoiceBResponse

    local dlgChoiceBResponseBg, dlgChoiceBResponseEdit = CreateEditBox(
        panelName .. "_DlgChoiceBResponseEdit", mainContainer, 510, 86, Addon.Constants.TEXT_LIMITS.DIALOGUE_RESPONSE, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                local _, _, idxB = Addon.JournalEditorPane.FindDialogueChoicePair(draft, idx)
                if idxB then
                    Addon.QuestRepository:UpdateDraftDialogue(idxB, { response = val }, true)
                end
            end
        end
    )
    dlgChoiceBResponseBg:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 292)
    dlgChoiceBResponseBg:SetHidden(true)
    tab.dlgChoiceBResponseBg = dlgChoiceBResponseBg
    tab.dlgChoiceBResponseEdit = dlgChoiceBResponseEdit

    local lblDlgAnnouncement = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgAnnouncement", mainContainer, CT_LABEL)
    lblDlgAnnouncement:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 268)
    if lblDlgAnnouncement.SetFont then lblDlgAnnouncement:SetFont("ZoFontGameBold") end
    lblDlgAnnouncement:SetText(Addon.Locale:Get("LABEL_DIALOGUE_ANNOUNCEMENT"))
    tab.lblDlgAnnouncement = lblDlgAnnouncement

    local dlgAnnouncementBg, dlgAnnouncementEdit = CreateEditBox(
        panelName .. "_DlgAnnouncementEdit", mainContainer, 510, 30, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                local resolved = Addon.QuestDraftStore:ResolveDialogueAnnouncementInput(draft.dialogues[idx].npcName, val)
                Addon.QuestRepository:UpdateDraftDialogue(idx, { announcementMessage = resolved }, true)
            end
        end
    )
    dlgAnnouncementBg:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 290)
    tab.dlgAnnouncementBg = dlgAnnouncementBg
    tab.dlgAnnouncementEdit = dlgAnnouncementEdit

    local vampireHeaderBtn, vampireContainer = CreateDialogueTab(
        dlgBody, panelName, "Vampire", 172,
        function()
            if Addon.JournalEditorPane and Addon.JournalEditorPane.ToggleDialogueAccordion then
                Addon.JournalEditorPane.ToggleDialogueAccordion(tab, "vampire")
            end
        end
    )
    tab.dlgVampireHeaderBg = vampireHeaderBtn
    tab.btnDlgVampireAccordion = vampireHeaderBtn
    tab.dlgVampireBodyContainer = vampireContainer
    tab.dlgVampireIsOpen = false

    local lblDlgVampireScope = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgVampireScope", vampireContainer, CT_LABEL)
    lblDlgVampireScope:SetDimensions(510, 30)
    lblDlgVampireScope:SetAnchor(TOPLEFT, vampireContainer, TOPLEFT, 0, 6)
    if lblDlgVampireScope.SetFont then lblDlgVampireScope:SetFont("ZoFontGameSmall") end
    if lblDlgVampireScope.SetColor then lblDlgVampireScope:SetColor(0.76, 0.76, 0.76, 1) end
    lblDlgVampireScope:SetText(Addon.Locale:Get("LABEL_DIALOGUE_VAMPIRE_SCOPE"))
    tab.lblDlgVampireScope = lblDlgVampireScope

    tab.dlgVampireAltEnabledRow, tab.chkDlgVampireAltEnabled = CreateToggleRow(
        panelName .. "_DlgVampireAltEnabledRow", vampireContainer,
        Addon.Locale:Get("OPT_DIALOGUE_VAMPIRE_ALT_ENABLED"),
        function(isChecked)
            local draft = Addon.QuestRepository:GetDraft()
            if isChecked and Addon.QuestDraftStore:HasActiveChoiceGroupDialogue(draft.dialogues) then
                tab:RefreshEditorPane()
                return
            end
            local idx = ResolveChoiceAnchorIndex(tab, draft)
            if idx then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { vampireAltEnabled = isChecked })
            end
        end,
        {
            width = 510,
            labelWidth = 260,
            tooltipText = Addon.Locale:Get("TOOLTIP_DIALOGUE_VAMPIRE_ALT_ENABLED"),
        }
    )
    tab.dlgVampireAltEnabledRow:SetAnchor(TOPLEFT, vampireContainer, TOPLEFT, 0, 40)

    local lblDlgVampireDisabled = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgVampireDisabled", vampireContainer, CT_LABEL)
    lblDlgVampireDisabled:SetDimensions(510, 30)
    lblDlgVampireDisabled:SetAnchor(TOPLEFT, vampireContainer, TOPLEFT, 0, 66)
    if lblDlgVampireDisabled.SetFont then lblDlgVampireDisabled:SetFont("ZoFontGameSmall") end
    if lblDlgVampireDisabled.SetColor then lblDlgVampireDisabled:SetColor(0.95, 0.72, 0.35, 1) end
    lblDlgVampireDisabled:SetText(Addon.Locale:Get("LABEL_DIALOGUE_VAMPIRE_DISABLED_CHOICE"))
    lblDlgVampireDisabled:SetHidden(true)
    tab.lblDlgVampireDisabled = lblDlgVampireDisabled

    local lblDlgVampireAltText = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgVampireAltText", vampireContainer, CT_LABEL)
    lblDlgVampireAltText:SetAnchor(TOPLEFT, vampireContainer, TOPLEFT, 0, 68)
    if lblDlgVampireAltText.SetFont then lblDlgVampireAltText:SetFont("ZoFontGameBold") end
    lblDlgVampireAltText:SetText(Addon.Locale:Get("LABEL_DIALOGUE_VAMPIRE_ALT_TEXT"))
    tab.lblDlgVampireAltText = lblDlgVampireAltText

    local dlgVampireAltTextBg, dlgVampireAltTextEdit = CreateEditBox(
        panelName .. "_DlgVampireAltTextEdit", vampireContainer, 510, Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT, limits.DIALOGUE_VAMPIRE_ALT_TEXT, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = ResolveChoiceAnchorIndex(tab, draft)
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { vampireAltText = val }, true)
            end
        end
    )
    dlgVampireAltTextBg:SetAnchor(TOPLEFT, vampireContainer, TOPLEFT, 0, 90)
    tab.dlgVampireAltTextBg = dlgVampireAltTextBg
    tab.dlgVampireAltTextEdit = dlgVampireAltTextEdit

    local parchmentHeaderBtn, parchmentContainer = CreateDialogueTab(
        dlgBody, panelName, "Parchment", 344,
        function()
            if Addon.JournalEditorPane and Addon.JournalEditorPane.ToggleDialogueAccordion then
                Addon.JournalEditorPane.ToggleDialogueAccordion(tab, "parchment")
            end
        end
    )
    tab.dlgParchmentHeaderBg = parchmentHeaderBtn
    tab.btnDlgParchmentAccordion = parchmentHeaderBtn
    tab.dlgParchmentBodyContainer = parchmentContainer
    tab.dlgParchmentIsOpen = false
    tab.dlgParchmentChoice = "A"

    local function SelectParchmentOption(choice)
        for _, edit in ipairs({ tab.dlgParchmentTitleEdit, tab.dlgParchmentBodyEdit }) do
            if edit and edit._focused == true and edit.LoseFocus then
                edit:LoseFocus()
            end
        end
        tab.dlgParchmentChoice = choice
        tab:RefreshEditorPane()
    end

    tab.btnDlgParchmentOptionA = CreateStyledButton(
        panelName .. "_BtnDlgParchmentOptionA", parchmentContainer, 110, 24,
        Addon.Locale:Get("BTN_DIALOGUE_OPTION_A"),
        function()
            SelectParchmentOption("A")
        end
    )
    tab.btnDlgParchmentOptionA:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 0, 4)
    tab.btnDlgParchmentOptionA:SetHidden(true)

    tab.btnDlgParchmentOptionB = CreateStyledButton(
        panelName .. "_BtnDlgParchmentOptionB", parchmentContainer, 110, 24,
        Addon.Locale:Get("BTN_DIALOGUE_OPTION_B"),
        function()
            SelectParchmentOption("B")
        end
    )
    tab.btnDlgParchmentOptionB:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 114, 4)
    tab.btnDlgParchmentOptionB:SetHidden(true)

    tab.dlgParchmentEnabledRow, tab.chkDlgParchmentEnabled = CreateToggleRow(
        panelName .. "_DlgParchmentEnabledRow", parchmentContainer,
        Addon.Locale:Get("OPT_DIALOGUE_PARCHMENT_ENABLED"),
        function(isChecked)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = ResolveParchmentTargetIndex(tab, draft)
            if idx then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { parchmentEnabled = isChecked })
            end
        end,
        {
            width = 510,
            labelWidth = 260,
            tooltipText = Addon.Locale:Get("TOOLTIP_DIALOGUE_PARCHMENT_ENABLED"),
        }
    )
    tab.dlgParchmentEnabledRow:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 0, 6)

    local lblDlgParchmentMedium = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgParchmentMedium", parchmentContainer, CT_LABEL)
    lblDlgParchmentMedium:SetDimensions(180, 20)
    lblDlgParchmentMedium:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 0, 34)
    if lblDlgParchmentMedium.SetFont then lblDlgParchmentMedium:SetFont("ZoFontGameBold") end
    lblDlgParchmentMedium:SetText(Addon.Locale:Get("LABEL_PARCHMENT_MEDIUM"))
    tab.lblDlgParchmentMedium = lblDlgParchmentMedium

    local dlgParchmentDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DlgParchmentMediumDropdown", parchmentContainer, "ZO_ComboBox")
    dlgParchmentDropdown:SetDimensions(180, 28)
    dlgParchmentDropdown:SetAnchor(TOPLEFT, lblDlgParchmentMedium, BOTTOMLEFT, 0, 2)
    tab.dlgParchmentMediumDropdown = dlgParchmentDropdown

    local dlgParchmentCombo = ZO_ComboBox_ObjectFromContainer(dlgParchmentDropdown)
    if dlgParchmentCombo then
        dlgParchmentCombo:SetSortsItems(false)
        for _, opt in ipairs(Addon.Constants.PARCHMENT_MEDIUMS or {}) do
            local entry = dlgParchmentCombo:CreateItemEntry(Addon.Locale:Get(opt.localeKey), function()
                local draft = Addon.QuestRepository:GetDraft()
                local idx = ResolveParchmentTargetIndex(tab, draft)
                if idx then
                    Addon.QuestRepository:UpdateDraftDialogue(idx, { parchmentMedium = opt.id })
                end
            end)
            entry.parchmentMedium = opt.id
            dlgParchmentCombo:AddItem(entry)
        end
        tab.dlgParchmentMediumComboBox = dlgParchmentCombo
    end

    local lblDlgParchmentTitle = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgParchmentTitle", parchmentContainer, CT_LABEL)
    lblDlgParchmentTitle:SetDimensions(318, 20)
    lblDlgParchmentTitle:SetAnchor(TOPLEFT, lblDlgParchmentMedium, TOPRIGHT, 12, 0)
    if lblDlgParchmentTitle.SetFont then lblDlgParchmentTitle:SetFont("ZoFontGameBold") end
    lblDlgParchmentTitle:SetText(Addon.Locale:Get("LABEL_DIALOGUE_PARCHMENT_TITLE"))
    tab.lblDlgParchmentTitle = lblDlgParchmentTitle

    local dlgParchmentTitleBg, dlgParchmentTitleEdit = CreateEditBox(
        panelName .. "_DlgParchmentTitleEdit", parchmentContainer, 318, 30, limits.DIALOGUE_PARCHMENT_TITLE, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = ResolveParchmentTargetIndex(tab, draft)
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { parchmentTitle = val }, true)
                RefreshParchmentValidation(tab, draft)
            end
        end
    )
    dlgParchmentTitleBg:SetAnchor(TOPLEFT, lblDlgParchmentTitle, BOTTOMLEFT, 0, 2)
    tab.dlgParchmentTitleBg = dlgParchmentTitleBg
    tab.dlgParchmentTitleEdit = dlgParchmentTitleEdit

    local lblDlgParchmentBody = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgParchmentBody", parchmentContainer, CT_LABEL)
    lblDlgParchmentBody:SetAnchor(TOPLEFT, dlgParchmentDropdown, BOTTOMLEFT, 0, 10)
    if lblDlgParchmentBody.SetFont then lblDlgParchmentBody:SetFont("ZoFontGameBold") end
    lblDlgParchmentBody:SetText(Addon.Locale:Get("LABEL_DIALOGUE_PARCHMENT_BODY"))
    tab.lblDlgParchmentBody = lblDlgParchmentBody

    local dlgParchmentBodyBg, dlgParchmentBodyEdit = CreateEditBox(
        panelName .. "_DlgParchmentBodyEdit", parchmentContainer, 510, Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT, limits.DIALOGUE_PARCHMENT_BODY, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = ResolveParchmentTargetIndex(tab, draft)
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { parchmentBody = val }, true)
                RefreshParchmentValidation(tab, draft)
            end
        end
    )
    dlgParchmentBodyBg:SetAnchor(TOPLEFT, lblDlgParchmentBody, BOTTOMLEFT, 0, 2)
    tab.dlgParchmentBodyBg = dlgParchmentBodyBg
    tab.dlgParchmentBodyEdit = dlgParchmentBodyEdit

    local lblDlgParchmentError = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgParchmentError", parchmentContainer, CT_LABEL)
    lblDlgParchmentError:SetDimensions(510, 16)
    lblDlgParchmentError:SetAnchor(TOPLEFT, dlgParchmentBodyBg, BOTTOMLEFT, 0, 4)
    if lblDlgParchmentError.SetFont then lblDlgParchmentError:SetFont("ZoFontGameSmall") end
    if lblDlgParchmentError.SetColor then lblDlgParchmentError:SetColor(0.95, 0.28, 0.28, 1.0) end
    lblDlgParchmentError:SetHidden(true)
    tab.lblDlgParchmentError = lblDlgParchmentError
end

function EditorSections.BuildFlowSection(tab, flowBody, panelName)
    local lblFlowHeader = WINDOW_MANAGER:CreateControl(panelName .. "_LblFlowHeader", flowBody, CT_LABEL)
    lblFlowHeader:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, 0)
    if lblFlowHeader.SetFont then lblFlowHeader:SetFont("ZoFontGameBold") end
    lblFlowHeader:SetText(Addon.Locale:Get("LABEL_FLOW_SECTION"))
    tab.lblFlowHeader = lblFlowHeader

    local lblFlowHint = WINDOW_MANAGER:CreateControl(panelName .. "_LblFlowHint", flowBody, CT_LABEL)
    lblFlowHint:SetDimensions(510, 34)
    lblFlowHint:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, 20)
    if lblFlowHint.SetFont then lblFlowHint:SetFont("ZoFontGameSmall") end
    if lblFlowHint.SetColor then lblFlowHint:SetColor(0.76, 0.76, 0.76, 1) end
    lblFlowHint:SetText(Addon.Locale:Get("LABEL_FLOW_HINT"))
    tab.lblFlowHint = lblFlowHint

    local lblFlowColumns = WINDOW_MANAGER:CreateControl(panelName .. "_LblFlowColumns", flowBody, CT_CONTROL)
    lblFlowColumns:SetDimensions(510, 18)
    lblFlowColumns:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, 56)
    local flowColDefs = {
        { x = 6, w = 28, key = "LABEL_FLOW_COL_POSITION", name = "Pos" },
        { x = 36, w = 88, key = "LABEL_FLOW_COL_TYPE", name = "Type" },
        { x = 128, w = 112, key = "LABEL_FLOW_COL_LOCATION", name = "Loc" },
        { x = 244, w = 162, key = "LABEL_FLOW_COL_SUMMARY", name = "Sum" },
    }
    for _, col in ipairs(flowColDefs) do
        local colLbl = WINDOW_MANAGER:CreateControl(panelName .. "_LblFlowCol_" .. col.name, lblFlowColumns, CT_LABEL)
        colLbl:SetDimensions(col.w, 18)
        colLbl:SetAnchor(TOPLEFT, lblFlowColumns, TOPLEFT, col.x, 0)
        if colLbl.SetFont then colLbl:SetFont("ZoFontGameSmall") end
        if colLbl.SetColor then colLbl:SetColor(0.76, 0.76, 0.76, 1) end
        colLbl:SetText(Addon.Locale:Get(col.key))
    end
    tab.lblFlowColumns = lblFlowColumns

    local lblFlowEmpty = WINDOW_MANAGER:CreateControl(panelName .. "_LblFlowEmpty", flowBody, CT_LABEL)
    lblFlowEmpty:SetDimensions(510, 44)
    lblFlowEmpty:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, 76)
    if lblFlowEmpty.SetFont then lblFlowEmpty:SetFont("ZoFontGame") end
    lblFlowEmpty:SetText(Addon.Locale:Get("LABEL_FLOW_EMPTY"))
    tab.lblFlowEmpty = lblFlowEmpty
end

function EditorSections.BuildRulesSection(tab, rulesBody, panelName)
    local lblStealth = WINDOW_MANAGER:CreateControl(panelName .. "_LblStealthMode", rulesBody, CT_LABEL)
    lblStealth:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 0, 0)
    if lblStealth.SetFont then lblStealth:SetFont("ZoFontGameBold") end
    lblStealth:SetText(Addon.Locale:Get("LABEL_STEALTH_MODE"))
    tab.lblStealthMode = lblStealth

    local stealthDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_StealthDropdown", rulesBody, "ZO_ComboBox")
    stealthDropdown:SetDimensions(510, 28)
    stealthDropdown:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 0, 22)
    tab.stealthDropdown = stealthDropdown

    local combo = ZO_ComboBox_ObjectFromContainer(stealthDropdown)
    if combo then
        combo:SetSortsItems(false)
        local modes = Addon.Constants.STEALTH_MODE
        local options = {
            { mode = modes.DISABLED, label = Addon.Locale:Get("OPT_STEALTH_DISABLED") },
            { mode = modes.OPTIONAL, label = Addon.Locale:Get("OPT_STEALTH_OPTIONAL") },
            { mode = modes.REQUIRED, label = Addon.Locale:Get("OPT_STEALTH_REQUIRED") },
        }
        for _, opt in ipairs(options) do
            local entry = combo:CreateItemEntry(opt.label, function()
                Addon.QuestRepository:UpdateDraftFields({ stealthMode = opt.mode })
            end)
            entry.stealthMode = opt.mode
            combo:AddItem(entry)
        end
        tab.stealthComboBox = combo
    end

    local rulesDivider1 = WINDOW_MANAGER:CreateControl(panelName .. "_OptionsDivider1", rulesBody, CT_TEXTURE)
    rulesDivider1:SetDimensions(510, 4)
    rulesDivider1:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 0, 62)
    rulesDivider1:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    if rulesDivider1.SetAlpha then rulesDivider1:SetAlpha(0.5) end
    tab.optionsDivider1 = rulesDivider1

    tab.hideMapAreaRow, tab.chkHideMapArea = Addon.JournalWidgets.CreateToggleRow(
        panelName .. "_HideMapAreaRow", rulesBody,
        Addon.Locale:Get("OPT_HIDE_MAP_AREA"),
        function(isChecked)
            Addon.QuestRepository:UpdateDraftFields({ recommendHideMapAreas = isChecked })
        end,
        {
            width = 510,
            labelWidth = 260,
            tooltipText = Addon.Locale:Get("TOOLTIP_HIDE_MAP_AREA"),
        }
    )
    tab.hideMapAreaRow:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 0, 76)

    tab.allowCoopRow, tab.chkAllowCoop = Addon.JournalWidgets.CreateToggleRow(
        panelName .. "_AllowCoopRow", rulesBody,
        Addon.Locale:Get("OPT_ALLOW_COOP"),
        function(isChecked)
            Addon.QuestRepository:UpdateDraftFields({ allowCoop = isChecked })
        end,
        {
            width = 510,
            labelWidth = 260,
            tooltipText = Addon.Locale:Get("TOOLTIP_ALLOW_COOP"),
        }
    )
    tab.allowCoopRow:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 0, 106)
end

function EditorSections.BuildPresentationSection(tab, presBody, panelName)
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop

    local presDivider = WINDOW_MANAGER:CreateControl(panelName .. "_OptionsDivider2", presBody, CT_TEXTURE)
    presDivider:SetDimensions(510, 4)
    presDivider:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 378)
    presDivider:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    if presDivider.SetAlpha then presDivider:SetAlpha(0.5) end
    tab.optionsDivider2 = presDivider

    local lblCompletionMsg = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputCompletionMsg", presBody, CT_LABEL)
    lblCompletionMsg:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 390)
    if lblCompletionMsg.SetFont then lblCompletionMsg:SetFont("ZoFontGameBold") end
    lblCompletionMsg:SetText(Addon.Locale:Get("LABEL_INPUT_COMPLETION_MSG"))
    tab.lblInputCompletionMsg = lblCompletionMsg

    local compBg, compEdit = CreateEditBox(
        panelName .. "_CompletionEdit", presBody, 510, 30, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, false,
        function(val) Addon.QuestRepository:UpdateDraftFields({ completionMessage = val }, true) end
    )
    compBg:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 412)
    tab.completionBg = compBg
    tab.completionEdit = compEdit

    tab.parchmentEnabledRow, tab.chkParchmentEnabled = Addon.JournalWidgets.CreateToggleRow(
        panelName .. "_ParchmentEnabledRow", presBody,
        Addon.Locale:Get("OPT_PARCHMENT_ENABLED"),
        function(isChecked)
            Addon.QuestRepository:UpdateDraftFields({ parchmentEnabled = isChecked })
        end,
        {
            width = 510,
            labelWidth = 260,
            tooltipText = Addon.Locale:Get("TOOLTIP_PARCHMENT_ENABLED"),
        }
    )
    tab.parchmentEnabledRow:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 452)

    local lblParchment = WINDOW_MANAGER:CreateControl(panelName .. "_LblParchmentMedium", presBody, CT_LABEL)
    lblParchment:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 482)
    if lblParchment.SetFont then lblParchment:SetFont("ZoFontGameBold") end
    lblParchment:SetText(Addon.Locale:Get("LABEL_PARCHMENT_MEDIUM"))
    tab.lblParchmentMedium = lblParchment

    local parchmentDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_ParchmentMediumDropdown", presBody, "ZO_ComboBox")
    parchmentDropdown:SetDimensions(510, 28)
    parchmentDropdown:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 504)
    tab.parchmentMediumDropdown = parchmentDropdown

    local parchmentCombo = ZO_ComboBox_ObjectFromContainer(parchmentDropdown)
    if parchmentCombo then
        parchmentCombo:SetSortsItems(false)
        for _, opt in ipairs(Addon.Constants.PARCHMENT_MEDIUMS or {}) do
            local entry = parchmentCombo:CreateItemEntry(Addon.Locale:Get(opt.localeKey), function()
                Addon.QuestRepository:UpdateDraftFields({ parchmentMedium = opt.id })
            end)
            entry.parchmentMedium = opt.id
            parchmentCombo:AddItem(entry)
        end
        tab.parchmentMediumComboBox = parchmentCombo
    end
end

function EditorSections.BuildFooterButtons(tab, pane, panelName)
    local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton

    tab.btnSaveEditor = CreateStyledButton(panelName .. "_BtnSaveEditor", pane, 180, 34, Addon.Locale:Get("BTN_SAVE"), function()
        tab:OnSaveDraftClicked()
    end)
    tab.btnSaveEditor:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 514)
    Addon.JournalWidgets.AttachTooltip(tab.btnSaveEditor, Addon.Locale:Get("TOOLTIP_SAVE_DRAFT"))

    local sizeLbl = WINDOW_MANAGER:CreateControl(panelName .. "_EditorSizeLbl", pane, CT_LABEL)
    sizeLbl:SetDimensions(346, 34)
    sizeLbl:SetAnchor(TOPLEFT, pane, TOPLEFT, 192, 514)
    if sizeLbl.SetFont then sizeLbl:SetFont("ZoFontGameBold") end
    if sizeLbl.SetColor then sizeLbl:SetColor(0.91, 0.83, 0.63, 1) end
    if sizeLbl.SetHorizontalAlignment then sizeLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT) end
    if sizeLbl.SetVerticalAlignment then sizeLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER) end
    if sizeLbl.SetMaxLineCount then sizeLbl:SetMaxLineCount(1) end
    tab.editorSizeLabel = sizeLbl
end
