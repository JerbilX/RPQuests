-- ============================================================================
-- RPQuest Test Suite: JournalTab UI & Lifecycle Suites
-- ============================================================================
return function(T)
    local RunTest = T.RunTest
    local AssertEqual = T.AssertEqual
    local AssertTrue = T.AssertTrue
    local mockState = T.mockState
    local mockPinManager = T.mockPinManager

    RunTest("RPQuest Initialize via EVENT_ADD_ON_LOADED sets up Account-Wide SavedVars and JournalTab", function()
        mockState.language = "es"
        RPQuest.Locale:Initialize()
        EVENT_MANAGER:FireEvent(EVENT_ADD_ON_LOADED, "RPQuest")

        AssertTrue(RPQuest.savedVars ~= nil, "Account-Wide SavedVars initialized")
        AssertTrue(RPQuest.JournalTab.isInitialized, "JournalTab initialized")
        AssertTrue(RPQuest.JournalTab.isTabAdded, "Custom Quests tab registered in QUEST_JOURNAL_KEYBOARD.tabs")

        -- Crear una misión desde la UI del Editor en la pestaña del Diario
        RPQuest.JournalTab:OpenTab()
        RPQuest.JournalTab:OpenCreateEditor()
        AssertEqual(RPQuest.JournalTab.editorPane:IsHidden(), false, "Editor pane is visible")

        mockState.reticleExists = true
        mockState.reticleIsPlayer = false
        mockState.reticleIsDead = false
        mockState.reticleName = "Señor Vampiro"
        mockState.mapId = 60
        mockState.zoneId = 200
        mockState.mapName = "Rivenspire"
        mockState.playerX = 0.25
        mockState.playerY = 0.75

        RPQuest:OnCaptureTargetKeybind()
        RPQuest.JournalTab.titleEdit:SetText("Cacería Nocturna")
        RPQuest.JournalTab.descEdit:SetText("Derrota al vampiro en las ruinas.")
        AssertEqual(RPQuest.JournalTab.countEdit, nil, "Manual countEdit must not exist in JournalTab")
        AssertEqual(RPQuest.JournalTab.btnSaveEditor:GetText(), "Guardar Borrador", "Spanish button label is Guardar Borrador")
        RPQuest.JournalTab.titleEdit:FireHandler("OnMouseDown")
        AssertTrue(RPQuest.JournalTab.titleEdit._focused, "Clicking titleEdit focuses it for keyboard input")
        RPQuest.JournalTab.descEdit:FireHandler("OnMouseDown")
        AssertTrue(RPQuest.JournalTab.descEdit._focused, "Clicking descEdit focuses it for keyboard input")
        RPQuest.JournalTab:OnSaveDraftClicked()

        local savedList = RPQuest.QuestRepository:GetQuestsByRole(RPQuest.Constants.QUEST_ROLE.PREPARED)
        AssertEqual(#savedList, 1, "Prepared quest saved from JournalTab")
        local preparedQuest = savedList[1]
        AssertEqual(preparedQuest.title, "Cacería Nocturna", "Saved title matches")
        AssertEqual(RPQuest.QuestRepository:GetActiveQuest(), nil, "Prepared quest is not auto-activated on save")

        -- Probar la misión manualmente desde En Preparación
        RPQuest.JournalTab:OnToggleActiveClicked()
        local active = RPQuest.QuestRepository:GetActiveQuest()
        AssertTrue(active ~= nil and active.id == preparedQuest.id, "Prepared quest activated for local testing via JournalTab")

        -- ShareCodec sigue funcionando como capa interna de serialización para MailTransport
        local generatedCode = RPQuest.QuestRepository:ExportQuestToCode(preparedQuest.id)
        AssertTrue(string.sub(generatedCode, 1, 5) == "RPQ3:", "Internal ExportQuestToCode produces RPQ3 code")
        AssertEqual(RPQuest.JournalTab.importPane, nil, "Manual importPane removed")
        AssertEqual(RPQuest.JournalTab.shareEdit, nil, "Manual shareEdit removed")
        AssertEqual(RPQuest.JournalTab.mailInboxPane, nil, "Manual mailInboxPane removed")

        -- Verificar que ImportQuestFromCode + AcceptOfferedQuest emite banner CSA
        mockState.csaMessages = {}
        local offeredQ = RPQuest.QuestRepository:ImportQuestFromCode(generatedCode, "@Master", {
            status = RPQuest.Constants.QUEST_STATUS.OFFERED,
            sourceMailId = "test_import_901",
        })
        RPQuest.QuestRepository:AcceptOfferedQuest(offeredQ.id)
        RPQuest.Announcements:AnnounceQuestAccepted(offeredQ)
        AssertEqual(#RPQuest.QuestRepository:GetAllQuests(), 2, "Second quest imported via internal repository flow")
        AssertEqual(#mockState.csaMessages, 1, "Accepting quest emits one CENTER_SCREEN_ANNOUNCE banner")
        AssertEqual(mockState.csaMessages[1].category, CSA_CATEGORY_LARGE_TEXT, "Quest accepted CSA uses large text category")
        AssertEqual(mockState.csaMessages[1].sound, SOUNDS.QUEST_ACCEPTED, "Quest accepted CSA plays SOUNDS.QUEST_ACCEPTED")
        AssertEqual(mockState.csaMessages[1].csaType, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_ADDED, "Quest accepted CSA uses CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_ADDED")

        -- Verificar que salir de Edit mode seleccionando otra misión limpia editingQuestId
        RPQuest.JournalTab:OpenEditEditor(active.id)
        AssertEqual(RPQuest.QuestRepository:GetDraft().editingQuestId, active.id, "Draft has editingQuestId while in Edit mode")
        RPQuest.JournalTab:SelectQuest(active.id)
        AssertEqual(RPQuest.QuestRepository:GetDraft().editingQuestId, nil, "Selecting a quest in list clears orphaned editingQuestId")
    end)

    RunTest("Reticle inference: repeated same NPC (Imp x3) and multiple named NPCs + Save Draft button", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        AssertEqual(RPQuest.Locale:Get("BTN_SAVE"), "Save Draft", "English save button label is Save Draft")

        RPQuest.QuestRepository:Initialize({})
        mockState.reticleExists = true
        mockState.reticleIsPlayer = false
        mockState.reticleIsDead = false
        mockState.mapId = 32
        mockState.zoneId = 381
        mockState.mapName = "Auridon"
        mockState.playerX = 0.50
        mockState.playerY = 0.50

        -- Caso A: Apuntar a un Imp 3 veces -> objetivo inferido: Imp x3
        mockState.reticleName = "Imp"
        RPQuest.TargetCapture:CaptureFromReticle()
        RPQuest.TargetCapture:CaptureFromReticle()
        local draftImp = RPQuest.TargetCapture:CaptureFromReticle()
        AssertEqual(#draftImp.targets, 1, "Same NPC merges into 1 target entry")
        AssertEqual(draftImp.targets[1].requiredCount, 3, "Imp captured 3 times requires 3 kills")
        AssertEqual(RPQuest.QuestRepository:FormatTargetsSummary(draftImp.targets), "Imp x3", "Formatted summary is Imp x3")

        local impQuest = RPQuest.QuestRepository:SaveDraft("Imp Hunt", "Clear the imps.")
        AssertEqual(impQuest.targets[1].requiredCount, 3, "Saved quest inferred requiredCount = 3 from reticle")

        -- Caso B: Apuntar a dos NPCs con nombre distinto -> ambos son objetivos exclusivos
        mockState.reticleName = "Lord Vane"
        RPQuest.TargetCapture:CaptureFromReticle()
        mockState.reticleName = "Lady Vane"
        local draftDuo = RPQuest.TargetCapture:CaptureFromReticle()
        AssertEqual(#draftDuo.targets, 2, "Two distinct named NPCs create 2 target entries")
        AssertEqual(RPQuest.QuestRepository:FormatTargetsSummary(draftDuo.targets), "Lord Vane, Lady Vane", "Summary lists both named NPCs")

        local duoQuest = RPQuest.QuestRepository:SaveDraft("Twin Assassination", "Eliminate both targets.")
        AssertEqual(#duoQuest.targets, 2, "Saved quest has 2 distinct targets")
        RPQuest.QuestRepository:SetActiveQuest(duoQuest.id)

        -- Matar a Lord Vane 2 veces no debe completar a Lady Vane
        local r1, _, c1 = RPQuest.QuestRepository:RecordTargetEliminated("Lord Vane", { mapId = 32, zoneId = 381, x = 0.50, y = 0.50 })
        AssertTrue(r1 and not c1, "Killing Lord Vane advances progress but does not complete quest")
        local rDup = RPQuest.QuestRepository:RecordTargetEliminated("Lord Vane", { mapId = 32, zoneId = 381, x = 0.50, y = 0.50 })
        AssertEqual(rDup, false, "Killing already completed named target again is ignored")

        -- Matar a Lady Vane completa la misión
        local r2, _, c2 = RPQuest.QuestRepository:RecordTargetEliminated("Lady Vane", { mapId = 32, zoneId = 381, x = 0.50, y = 0.50 })
        AssertTrue(r2 and c2, "Killing second named target completes the quest")

        -- Exportar e importar misión multi-objetivo conserva todos los objetivos
        local code = RPQuest.QuestRepository:ExportQuestToCode(duoQuest.id)
        local imported = RPQuest.QuestRepository:ImportQuestFromCode(code)
        AssertEqual(#imported.targets, 2, "Imported multi-target quest preserves both targets")
        AssertEqual(imported.targets[1].name, "Lord Vane", "First imported target matches")
        AssertEqual(imported.targets[2].name, "Lady Vane", "Second imported target matches")

        -- Caso C: Capturar objetivos en mapas distintos preserva todos los targets con metadatos por mapa
        RPQuest.QuestRepository:ResetDraft()
        mockState.mapId = 32
        mockState.zoneId = 381
        mockState.mapName = "Auridon"
        mockState.playerX = 0.20
        mockState.playerY = 0.20
        mockState.reticleName = "Guardia de Auridon"
        RPQuest.TargetCapture:CaptureFromReticle()

        mockState.mapId = 45
        mockState.zoneId = 104
        mockState.mapName = "Deshaan"
        mockState.playerX = 0.80
        mockState.playerY = 0.80
        mockState.reticleName = "Guardia de Deshaan"
        local draftMapSwitch = RPQuest.TargetCapture:CaptureFromReticle()
        AssertEqual(#draftMapSwitch.targets, 2, "Capturing target in a new map preserves previous targets")
        AssertEqual(draftMapSwitch.targets[1].name, "Guardia de Auridon", "Previous map target remains")
        AssertEqual(draftMapSwitch.targets[1].mapId, 32, "First target preserves its mapId")
        AssertEqual(draftMapSwitch.targets[1].mapZoneId, 381, "First target preserves its mapZoneId")
        AssertEqual(draftMapSwitch.targets[1].zoneId, nil, "First target has no 3D location zoneId")
        AssertEqual(draftMapSwitch.targets[1].mapName, "Auridon", "First target preserves its mapName")
        AssertEqual(draftMapSwitch.targets[2].name, "Guardia de Deshaan", "New map target added")
        AssertEqual(draftMapSwitch.targets[2].mapId, 45, "Second target stores its mapId")
        AssertEqual(draftMapSwitch.targets[2].mapZoneId, 104, "Second target stores its mapZoneId")
        AssertEqual(draftMapSwitch.targets[2].zoneId, nil, "Second target has no 3D location zoneId")
        AssertEqual(draftMapSwitch.targets[2].mapName, "Deshaan", "Second target stores its mapName")
        AssertEqual(draftMapSwitch.mapId, 32, "Derived root mapId comes from first flow step with location")
        AssertEqual(draftMapSwitch.zoneId, 381, "Derived root zoneId comes from first flow step with location")
        AssertEqual(draftMapSwitch.mapName, "Auridon", "Derived root mapName comes from first flow step with location")
        AssertEqual(draftMapSwitch.targetX, 0.50, "Centroid X averages all preserved targets")
        AssertEqual(draftMapSwitch.targetY, 0.50, "Centroid Y averages all preserved targets")
        AssertEqual(#draftMapSwitch.flow, 2, "Flow tracks both multi-map targets")
        AssertEqual(draftMapSwitch.flow[1].kind, "target", "Flow step 1 kind is target")
        AssertEqual(draftMapSwitch.flow[1].index, 1, "Flow step 1 index is 1")
        AssertEqual(draftMapSwitch.flow[2].kind, "target", "Flow step 2 kind is target")
        AssertEqual(draftMapSwitch.flow[2].index, 2, "Flow step 2 index is 2")

        -- Caso D: ClearDraftTargets limpia también metadatos del mapa
        RPQuest.QuestRepository:ClearDraftTargets()
        AssertEqual(draftMapSwitch.mapId, 0, "ClearDraftTargets resets mapId to 0")
        AssertEqual(draftMapSwitch.zoneId, 0, "ClearDraftTargets resets zoneId to 0")
        AssertEqual(draftMapSwitch.mapName, "", "ClearDraftTargets resets mapName to empty")
        AssertEqual(#draftMapSwitch.flow, 0, "ClearDraftTargets prunes target steps from flow")
    end)

    RunTest("Bugfixes: DeleteQuest resets dangling draft and JournalTab scrolls >14 rows", function()
        RPQuest.QuestRepository:Initialize({})
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab.panel:SetHidden(true)

        -- 1. DeleteQuest limpia editingQuestId si esa misión estaba en edición
        mockState.reticleExists = true
        mockState.reticleName = "Bandido"
        RPQuest.TargetCapture:CaptureFromReticle()
        local q1 = RPQuest.QuestRepository:SaveDraft("Misión Uno", "Desc", 0.05)
        RPQuest.JournalTab:OpenEditEditor(q1.id)
        AssertEqual(RPQuest.QuestRepository:GetDraft().editingQuestId, q1.id, "Draft editing q1")
        RPQuest.QuestRepository:DeleteQuest(q1.id)
        AssertEqual(RPQuest.QuestRepository:GetDraft().editingQuestId, nil, "DeleteQuest clears dangling editingQuestId")

        -- 2. JournalTab muestra todas las filas en ZO_ScrollContainer sin tope de 15 ni paginación
        for i = 1, 16 do
            RPQuest.TargetCapture:CaptureFromReticle()
            RPQuest.QuestRepository:SaveDraft("Quest #" .. tostring(i), "", 0.05)
        end
        RPQuest.JournalTab:Refresh()
        AssertEqual(RPQuest.JournalTab.btnListPrev, nil, "btnListPrev removed")
        AssertEqual(RPQuest.JournalTab.btnListNext, nil, "btnListNext removed")
        AssertEqual(RPQuest.JournalTab.scrollInfoLabel, nil, "scrollInfoLabel removed")
        AssertTrue(RPQuest.JournalTab.listScroll ~= nil, "listScroll ZO_ScrollContainer created")
        AssertEqual(RPQuest.JournalTab.listScroll._template, "ZO_ScrollContainer", "listScroll uses ZO_ScrollContainer")
        AssertEqual(RPQuest.JournalTab.listScroll:IsHidden(), false, "listScroll is visible after Refresh")
        AssertEqual(#RPQuest.JournalTab.rowBindings, 17, "All 16 prepared quests plus Preparing header are bound without 15-row cap")
        local _, childHeight = RPQuest.JournalTab.listScrollChild:GetDimensions()
        AssertTrue(childHeight >= 16 * 30 + 30, "listScrollChild height expands to fit all rows")
    end)

    RunTest("12. Higiene UI: anclaje dinámico de botones, título único tras borrado y ciclo _dirty", function()
        RPQuest.QuestRepository:Initialize({})
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab.panel:SetHidden(true)
        mockState.reticleExists = true
        mockState.reticleName = "Bandido"

        -- 1. Título por defecto usa nextId y no colisiona tras borrar
        RPQuest.TargetCapture:CaptureFromReticle()
        local qa = RPQuest.QuestRepository:SaveDraft("", "", 0.05)
        RPQuest.TargetCapture:CaptureFromReticle()
        local qb = RPQuest.QuestRepository:SaveDraft("", "", 0.05)
        RPQuest.QuestRepository:DeleteQuest(qa.id)
        RPQuest.TargetCapture:CaptureFromReticle()
        local qc = RPQuest.QuestRepository:SaveDraft("", "", 0.05)
        AssertTrue(qb.title ~= qc.title, "Default title uses nextId and does not collide after deletion")

        -- 2. Detalle de misión preparada muestra botón de envío directo sin cajas de código manual
        RPQuest.JournalTab:SelectQuest(qc.id)
        AssertEqual(RPQuest.JournalTab.codeDivider, nil, "Manual codeDivider removed")
        AssertEqual(RPQuest.JournalTab.shareBg, nil, "Manual shareBg removed")
        AssertEqual(RPQuest.JournalTab.validateBg, nil, "Manual validateBg removed")
        AssertEqual(RPQuest.JournalTab.btnSendDirect:IsHidden(), false, "Direct mail send button visible for prepared quest")

        -- 3. _dirty se marca cuando panel está oculto y se limpia al abrir
        RPQuest.JournalTab.panel:SetHidden(true)
        RPQuest.QuestRepository:SetActiveQuest(qb.id)
        AssertEqual(RPQuest.JournalTab._dirty, true, "_dirty set while panel is hidden")
        RPQuest.JournalTab:OpenTab()
        AssertEqual(RPQuest.JournalTab._dirty, false, "_dirty cleared after OpenTab")
    end)

    RunTest("14. Mensaje de finalizacion editable y refresco de pin al editar radio y abrir mapa", function()
        RPQuest.QuestRepository:Initialize({})
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab.panel:SetHidden(true)
        RPQuest.WorldMapArea:Initialize()

        mockState.reticleExists = true
        mockState.reticleName = "Oveja"
        mockState.mapId = 45
        mockState.zoneId = 104
        mockState.mapName = "Deshaan"
        mockState.playerX = 0.50
        mockState.playerY = 0.50

        -- 1. Crear misión con mensaje de finalización personalizado desde JournalTab
        RPQuest.JournalTab:OpenCreateEditor()
        RPQuest.TargetCapture:CaptureFromReticle()
        RPQuest.JournalTab.titleEdit:SetText("Gran Cacería")
        RPQuest.JournalTab.descEdit:SetText("Caza en el valle.")
        RPQuest.JournalTab.completionEdit:SetText("¡Has limpiado el valle!")
        RPQuest.JournalTab:OnSaveDraftClicked()

        local q = RPQuest.QuestRepository:GetAllQuests()[1]
        AssertEqual(q.completionMessage, "¡Has limpiado el valle!", "completionMessage saved from JournalTab")

        -- 2. ShareCodec preserva completionMessage
        local code = RPQuest.QuestRepository:ExportQuestToCode(q.id)
        local decoded = RPQuest.ShareCodec:DecodeQuest(code)
        AssertEqual(decoded.completionMessage, "¡Has limpiado el valle!", "ShareCodec preserves completionMessage")

        -- 3. AnnounceQuestCompleted usa completionMessage en lugar de un único objetivo
        local capturedSubText = nil
        local origCSA = CENTER_SCREEN_ANNOUNCE
        CENTER_SCREEN_ANNOUNCE = {
            CreateMessageParams = function()
                return {
                    SetText = function(_, _, sub) capturedSubText = sub end,
                    SetCSAType = function() end,
                }
            end,
            AddMessageWithParams = function() end,
        }
        RPQuest.Announcements:AnnounceQuestCompleted(q)
        AssertEqual(capturedSubText, "¡Has limpiado el valle!", "AnnounceQuestCompleted uses custom completionMessage")

        -- Sin mensaje personalizado -> subText es nil (no muestra un único objetivo parcial)
        RPQuest.Announcements:AnnounceQuestCompleted({ title = "Sin Msg", completionMessage = "", targets = { { name = "Tirusa", currentCount = 1, requiredCount = 1 } } })
        AssertEqual(capturedSubText, nil, "AnnounceQuestCompleted omits subText when completionMessage is empty")
        CENTER_SCREEN_ANNOUNCE = origCSA

        -- 4. Editar radio de área, desactivar/reactivar y mostrar escena del mapa refresca el pin con el nuevo radio
        RPQuest.JournalTab:OpenEditEditor(q.id)
        RPQuest.QuestRepository:UpdateDraftFields({ areaRadius = RPQuest.Constants.AREA_RADIUS.LARGE, recommendHideMapAreas = false })
        RPQuest.JournalTab:OnSaveDraftClicked()
        RPQuest.QuestRepository:SetSetting("showSearchAreas", true)
        RPQuest.QuestRepository:SetActiveQuest(q.id)

        -- Simular apertura del mapa mundial via WORLD_MAP_SCENE
        SCENE_MANAGER:Show("worldMap")
        AssertEqual(#mockPinManager._createdPins, 1, "WorldMapArea pin rendered after edit + reactivate + map open")
        AssertEqual(mockPinManager._createdPins[1].radius, RPQuest.Constants.AREA_RADIUS.LARGE, "WorldMapArea pin uses updated LARGE radius")
    end)

    RunTest("16. Marca del mapa visible en preparacion y actualizada al instante al editar tamano", function()
        RPQuest.QuestRepository:Initialize({})
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab.panel:SetHidden(true)
        RPQuest.WorldMapArea:Initialize()

        local mockPinManager = ZO_WorldMap_GetPinManager()
        mockPinManager._createdPins = {}

        mockState.reticleExists = true
        mockState.reticleName = "Nigromante"
        mockState.reticleIsPlayer = false
        mockState.reticleIsDead = false
        mockState.reticleAttackable = true
        mockState.mapId = 45
        mockState.zoneId = 104
        mockState.mapName = "Deshaan"
        mockState.playerX = 0.50
        mockState.playerY = 0.50

        -- 1. En creación (sin guardar), capturar objetivo muestra el pin en el mapa y habilita [M] Show On Map en el editor
        RPQuest.JournalTab:OpenCreateEditor()
        AssertEqual(RPQuest.JournalTab.btnShowMapEditor == nil, true, "Standalone ShowMapEditor button removed")
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), true, "Show On Map keybind hidden before target capture")
        RPQuest.TargetCapture:CaptureFromReticle()
        RPQuest.JournalTab:Refresh()
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), false, "Show On Map keybind visible after target capture")
        AssertEqual(#mockPinManager._createdPins, 1, "Map pin rendered immediately during draft preparation")
        AssertEqual(mockPinManager._createdPins[1].radius, RPQuest.Constants.AREA_RADIUS.MEDIUM, "Draft pin starts with MEDIUM radius")

        -- 2. Cambiar radio en el editor antes de guardar actualiza el pin al instante
        RPQuest.JournalTab.areaSizeComboBox:SelectItemByIndex(4)
        AssertEqual(#mockPinManager._createdPins, 1, "Map pin refreshed on radius change")
        AssertEqual(mockPinManager._createdPins[1].radius, RPQuest.Constants.AREA_RADIUS.LARGE, "Draft pin immediately reflects LARGE radius")

        -- Guardar la misión preparada
        RPQuest.JournalTab.titleEdit:SetText("Ritual en Deshaan")
        RPQuest.JournalTab:OnSaveDraftClicked()
        local q = RPQuest.QuestRepository:GetAllQuests()[1]
        AssertEqual(q.targets[1].areaRadius, RPQuest.Constants.AREA_RADIUS.LARGE, "Saved quest target keeps LARGE radius")

        -- 3. Abrir Editar y cambiar radio a SMALL refleja el nuevo tamaño en el mapa al instante (sin guardar todavía)
        RPQuest.JournalTab:OpenEditEditor(q.id)
        RPQuest.JournalTab.areaSizeComboBox:SelectItemByIndex(2)
        AssertEqual(#mockPinManager._createdPins, 1, "Map pin refreshed when editing quest radius")
        AssertEqual(mockPinManager._createdPins[1].radius, RPQuest.Constants.AREA_RADIUS.SMALL, "Edited draft pin immediately reflects SMALL radius")

        -- 4. Pulsar [M] Show On Map desde el editor abre el mapa mostrando el pin editado y el ping del objetivo seleccionado
        RPQuest.JournalTab.showOnMapDescriptor.callback()
        local searchPins = {}
        local pingPins = {}
        for _, p in ipairs(mockPinManager._createdPins) do
            if p.pinTypeId == RPQuest.WorldMapArea.pinTypeId then
                table.insert(searchPins, p)
            elseif p.pinTypeId == RPQuest.WorldMapArea.targetPingPinTypeId then
                table.insert(pingPins, p)
            end
        end
        AssertEqual(#searchPins, 1, "ShowQuestOnMap from editor renders search area pin")
        AssertEqual(searchPins[1].radius, RPQuest.Constants.AREA_RADIUS.SMALL, "ShowQuestOnMap from editor uses current edited SMALL radius")
        AssertEqual(#pingPins, 1, "ShowQuestOnMap from editor renders target ping pin for selected target")
    end)

    RunTest("City/subzone map detection enlarges effective search area radius on Show on Map", function()
        RPQuest.QuestRepository:Initialize({})
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab.panel:SetHidden(true)
        RPQuest.WorldMapArea:Initialize()

        local mockPinManager = ZO_WorldMap_GetPinManager()
        mockPinManager._createdPins = {}

        mockState.reticleExists = true
        mockState.reticleName = "Guardia de la Ciudad"
        mockState.reticleIsPlayer = false
        mockState.reticleIsDead = false
        mockState.reticleAttackable = true
        mockState.mapId = 200
        mockState.zoneId = 381
        mockState.mapName = "Vulkhel Guard"
        mockState.mapType = MAPTYPE_SUBZONE
        mockState.playerX = 0.45
        mockState.playerY = 0.55

        RPQuest.JournalTab:OpenCreateEditor()
        local draft = RPQuest.TargetCapture:CaptureFromReticle()
        AssertEqual(draft.mapType, MAPTYPE_SUBZONE, "Captured draft stores MAPTYPE_SUBZONE")
        AssertEqual(draft.areaRadius, RPQuest.Constants.AREA_RADIUS.MEDIUM, "Draft keeps base MEDIUM selection for editor UI")

        local expectedSubzoneRadius = RPQuest.Constants.AREA_RADIUS.MEDIUM * RPQuest.Constants.AREA_SUBZONE_MULTIPLIER
        AssertEqual(#mockPinManager._createdPins, 1, "Map pin rendered on subzone map")
        AssertTrue(math.abs(mockPinManager._createdPins[1].radius - expectedSubzoneRadius) < 0.0001, "Subzone pin uses enlarged effective radius")

        local dx = draft.targetX - draft.areaCenterX
        local dy = draft.targetY - draft.areaCenterY
        local dist = math.sqrt((dx * dx) + (dy * dy))
        AssertTrue(dist < expectedSubzoneRadius, "Target remains inside enlarged subzone search circle")

        -- Restaurar mapType a MAPTYPE_ZONE para evitar fuga de estado en tests siguientes
        mockState.mapType = MAPTYPE_ZONE
    end)

    RunTest("Issue #382: ShowQuestOnMap skips pan/zoom on subzone maps but pans on zone maps", function()
        local subzoneQuest = {
            id = "subzone-pan-test",
            role = RPQuest.Constants.QUEST_ROLE.PREPARED,
            title = "City Intrigue",
            mapId = 200,
            zoneId = 381,
            targetX = 0.45,
            targetY = 0.55,
            areaCenterX = 0.46,
            areaCenterY = 0.54,
            areaRadius = RPQuest.Constants.AREA_RADIUS.MEDIUM,
            targets = {
                {
                    targetName = "City Contact",
                    mapId = 200,
                    zoneId = 381,
                    targetX = 0.45,
                    targetY = 0.55,
                    areaCenterX = 0.46,
                    areaCenterY = 0.54,
                    areaRadius = RPQuest.Constants.AREA_RADIUS.MEDIUM,
                },
            },
        }
        local zoneQuest = {
            id = "zone-pan-test",
            role = RPQuest.Constants.QUEST_ROLE.PREPARED,
            title = "Zone Expedition",
            mapId = 45,
            zoneId = 104,
            targetX = 0.62,
            targetY = 0.38,
            areaCenterX = 0.63,
            areaCenterY = 0.39,
            areaRadius = RPQuest.Constants.AREA_RADIUS.MEDIUM,
            targets = {
                {
                    targetName = "Field Scout",
                    mapId = 45,
                    zoneId = 104,
                    targetX = 0.62,
                    targetY = 0.38,
                    areaCenterX = 0.63,
                    areaCenterY = 0.39,
                    areaRadius = RPQuest.Constants.AREA_RADIUS.MEDIUM,
                },
            },
        }

        RPQuest.QuestRepository:Initialize({ quests = { subzoneQuest, zoneQuest } })
        RPQuest.QuestRepository:SetSetting("showSearchAreas", true)
        RPQuest.WorldMapArea:Initialize()

        local mockPinManager = ZO_WorldMap_GetPinManager()

        -- 1. Subzone/city map (MAPTYPE_SUBZONE): opens map and renders pins without panning
        mockPinManager._createdPins = {}
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockState.mapType = MAPTYPE_SUBZONE
        SCENE_MANAGER:Show("hud")

        local subzoneShown = RPQuest.WorldMapArea:ShowQuestOnMap(subzoneQuest, 1)
        mockState.mapType = MAPTYPE_ZONE
        AssertEqual(subzoneShown, true, "ShowQuestOnMap succeeds on subzone map")
        AssertEqual(mockState.mapId, 200, "ShowQuestOnMap switches to subzone mapId")
        AssertEqual(mockState.lastPannedX, nil, "ShowQuestOnMap skips horizontal pan on subzone map")
        AssertEqual(mockState.lastPannedY, nil, "ShowQuestOnMap skips vertical pan on subzone map")

        local subzoneSearchPins, subzonePingPins = 0, 0
        for _, p in ipairs(mockPinManager._createdPins) do
            if p.pinTypeId == RPQuest.WorldMapArea.pinTypeId then
                subzoneSearchPins = subzoneSearchPins + 1
            elseif p.pinTypeId == RPQuest.WorldMapArea.targetPingPinTypeId then
                subzonePingPins = subzonePingPins + 1
            end
        end
        AssertEqual(subzoneSearchPins, 1, "Search area pin still renders on subzone map")
        AssertEqual(subzonePingPins, 1, "Target ping pin still renders on subzone map")

        -- 2. Zone map (MAPTYPE_ZONE): opens map, renders pins, and pans to target
        mockPinManager._createdPins = {}
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockState.mapType = MAPTYPE_ZONE
        SCENE_MANAGER:Show("hud")

        local zoneShown = RPQuest.WorldMapArea:ShowQuestOnMap(zoneQuest, 1)
        AssertEqual(zoneShown, true, "ShowQuestOnMap succeeds on zone map")
        AssertEqual(mockState.mapId, 45, "ShowQuestOnMap switches to zone mapId")
        AssertEqual(mockState.lastPannedX, 0.63, "ShowQuestOnMap pans horizontally on zone map")
        AssertEqual(mockState.lastPannedY, 0.39, "ShowQuestOnMap pans vertically on zone map")

        local zoneSearchPins, zonePingPins = 0, 0
        for _, p in ipairs(mockPinManager._createdPins) do
            if p.pinTypeId == RPQuest.WorldMapArea.pinTypeId then
                zoneSearchPins = zoneSearchPins + 1
            elseif p.pinTypeId == RPQuest.WorldMapArea.targetPingPinTypeId then
                zonePingPins = zonePingPins + 1
            end
        end
        AssertEqual(zoneSearchPins, 1, "Search area pin renders on zone map")
        AssertEqual(zonePingPins, 1, "Target ping pin renders on zone map")

        SCENE_MANAGER:Show("hud")
        mockState.lastPannedX = nil
        mockState.lastPannedY = nil
        mockState.mapType = MAPTYPE_ZONE
    end)

    RunTest("Editor Accordion Sections: default state, toggle layout, and auto-expand on edit", function()
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab:OpenTab()
        RPQuest.JournalTab:OpenCreateEditor()

        local tab = RPQuest.JournalTab
        local sections = tab.editorSectionsByKey
        AssertTrue(sections ~= nil, "editorSectionsByKey initialized")
        AssertTrue(sections.general ~= nil, "General section initialized")
        AssertEqual(sections.general.body:IsHidden(), false, "General tab starts visible by default")
        AssertEqual(sections.target.body:IsHidden(), true, "Target tab starts hidden")
        AssertEqual(sections.discovery.body:IsHidden(), true, "Discovery tab starts hidden")
        AssertEqual(sections.dialogue.body:IsHidden(), true, "Dialogue tab starts hidden")
        AssertEqual(sections.rules.body:IsHidden(), true, "Rules tab starts hidden")
        AssertTrue(tab.editorTabButtons.general:GetText():find(RPQuest.Locale:Get("LABEL_EDITOR_TAB_GENERAL"), 1, true) ~= nil, "Active tab button displays Details")

        -- Switching to discovery shows only discovery and updates active tab button
        tab:SelectEditorTab("discovery")
        AssertEqual(tab.activeEditorTab, "discovery", "activeEditorTab updated to discovery")
        AssertEqual(sections.general.body:IsHidden(), true, "General tab hides when discovery is selected")
        AssertEqual(sections.discovery.body:IsHidden(), false, "Discovery tab becomes visible when selected")
        AssertEqual(sections.target.body:IsHidden(), true, "Target tab remains hidden")
        AssertTrue(tab.editorTabButtons.discovery:GetText():find(RPQuest.Locale:Get("LABEL_EDITOR_TAB_DISCOVERIES"), 1, true) ~= nil, "Active tab button displays Discoveries")

        -- Switching to rules works exclusively
        tab:SelectEditorTab("rules")
        AssertEqual(sections.discovery.body:IsHidden(), true, "Discovery tab hides when rules is selected")
        AssertEqual(sections.rules.body:IsHidden(), false, "Rules tab becomes visible")
        AssertTrue(tab.editorTabButtons.rules:GetText():find(RPQuest.Locale:Get("LABEL_EDITOR_TAB_RULES"), 1, true) ~= nil, "Active tab button displays Rules & Gameplay")

        -- Hovering over a tab icon button shows native tooltip with section name and badge
        local origShowTooltip = ZO_Tooltips_ShowTextTooltip
        local origHideTooltip = ZO_Tooltips_HideTextTooltip
        local shownTooltipText = nil
        local hideTooltipCalls = 0
        ZO_Tooltips_ShowTextTooltip = function(_, _, text)
            shownTooltipText = text
        end
        ZO_Tooltips_HideTextTooltip = function()
            hideTooltipCalls = hideTooltipCalls + 1
        end
        tab.editorTabButtons.general:FireHandler("OnMouseEnter")
        AssertEqual(shownTooltipText, RPQuest.Locale:Get("TOOLTIP_EDITOR_TAB_GENERAL"), "Hovering Details sub-tab shows explanatory tooltip")
        tab.editorTabButtons.general:FireHandler("OnMouseExit")
        AssertEqual(hideTooltipCalls, 1, "Mouse exit hides tooltip")
        tab.editorGroupButtons.general:FireHandler("OnMouseEnter")
        AssertEqual(shownTooltipText, RPQuest.Locale:Get("TOOLTIP_EDITOR_GROUP_GENERAL"), "Hovering General group tab shows explanatory tooltip")
        tab.editorGroupButtons.general:FireHandler("OnMouseExit")
        AssertEqual(hideTooltipCalls, 2, "Mouse exit hides group tab tooltip")
        ZO_Tooltips_ShowTextTooltip = origShowTooltip
        ZO_Tooltips_HideTextTooltip = origHideTooltip

        -- Tab navigation cycles only through visible inputs of active tab
        tab:SelectEditorTab("general")
        tab.recipientCharEdit:TakeFocus()
        tab.recipientCharEdit:FireHandler("OnTab")
        AssertEqual(tab.completionEdit._focused, true, "Tab from recipientCharEdit advances to completionEdit inside Details")
        tab.completionEdit:FireHandler("OnTab")
        AssertEqual(tab.titleEdit._focused, true, "Tab from last input in Details wraps to titleEdit instead of hidden tabs")

        -- Save a quest with options configured and verify OpenEditEditor resets active tab to general
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Bandido",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.50,
            targetY = 0.50,
        })
        RPQuest.QuestRepository:UpdateDraftFields({ stealthMode = "required" })
        local q = RPQuest.QuestRepository:SaveDraft("Misión Acordeón", "Prueba.", nil, "Listo.")
        AssertTrue(q ~= nil, "Quest saved for edit tab test")

        RPQuest.JournalTab:OpenEditEditor(q.id)
        AssertEqual(tab.activeEditorTab, "general", "OpenEditEditor resets activeEditorTab to general")
        AssertEqual(sections.general.body:IsHidden(), false, "General tab starts visible on edit")
        AssertEqual(sections.target.body:IsHidden(), true, "Target tab starts hidden on edit")
        AssertEqual(sections.rules.body:IsHidden(), true, "Rules tab starts hidden on edit")
        AssertEqual(sections.discovery.body:IsHidden(), true, "Discovery tab starts hidden on edit")
    end)

    RunTest("29. JournalTab:OpenTab defers SelectFragment during async scene transition from another scene", function()
        RPQuest.JournalTab:Initialize()

        local origIsShowing = SCENE_MANAGER.IsShowing
        local origShow = SCENE_MANAGER.Show
        local origSelectFragment = QUEST_JOURNAL_KEYBOARD.tabs.SelectFragment
        local selectCalls = 0

        QUEST_JOURNAL_KEYBOARD.tabs.SelectFragment = function(tabsSelf, name)
            selectCalls = selectCalls + 1
            origSelectFragment(tabsSelf, name)
        end

        -- Simular transición asíncrona (ej. desde Notificaciones o Correo en SCENE_HIDING):
        -- SCENE_MANAGER:Show("questJournal") encola la escena pero IsShowing("questJournal") sigue false hasta SCENE_SHOWING.
        SCENE_MANAGER.IsShowing = function(_, sceneName)
            return false
        end
        SCENE_MANAGER.Show = function(_, sceneName)
            -- No cambia a SCENE_SHOWN de forma síncrona
        end

        RPQuest.JournalTab:OpenTab()
        AssertEqual(selectCalls, 0, "SelectFragment not called synchronously while previous scene is still hiding")
        AssertEqual(QUEST_JOURNAL_KEYBOARD.mode, RPQuest.Constants.UI.TAB_DESCRIPTOR, "QuestJournal mode set before OnShowing")

        -- Cuando la escena previa termina de ocultarse, ESO dispara QUEST_JOURNAL_KEYBOARD:OnShowing()
        QUEST_JOURNAL_KEYBOARD:OnShowing()
        AssertEqual(selectCalls, 1, "SelectFragment called inside OnShowing once questJournal scene starts showing")

        -- Si questJournal ya estaba visible (p. ej. cambiando desde pestaña Quests), sí selecciona síncronamente
        SCENE_MANAGER.IsShowing = function(_, sceneName)
            return sceneName == "questJournal"
        end
        RPQuest.JournalTab:OpenTab()
        AssertEqual(selectCalls, 2, "SelectFragment called synchronously when questJournal is already showing")

        SCENE_MANAGER.IsShowing = origIsShowing
        SCENE_MANAGER.Show = origShow
        QUEST_JOURNAL_KEYBOARD.tabs.SelectFragment = origSelectFragment
    end)

    RunTest("37. OFFERED pending quest UI in JournalTab: Accept activates and Reject removes (Issue #143)", function()
        local sv = RPQuest.QuestRepository:GetDefaults()
        RPQuest.QuestRepository:Initialize(sv)
        RPQuest.JournalTab:Initialize()

        local code = RPQuest.ShareCodec:EncodeQuest({
            title = "Contrato Pendiente",
            description = "Acepta o rechaza.",
            mapId = mockState.mapId,
            zoneId = mockState.zoneId,
            mapName = "Auridon",
            targets = { { name = "Lobo", requiredCount = 1 } },
        })

        local offered, _, isDup = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Master", {
            status = RPQuest.Constants.QUEST_STATUS.OFFERED,
            sourceMailId = "mail_pending_1",
        })
        AssertTrue(offered ~= nil, "Offered quest imported")
        AssertEqual(isDup, false, "First import is not duplicate")
        AssertEqual(RPQuest.QuestRepository:GetActiveQuest(), nil, "Offered quest is not active yet")
        AssertEqual(RPQuest.QuestRepository:SetActiveQuest(offered.id), false, "Cannot set OFFERED quest active directly")

        -- Duplicate prevention by sourceMailId
        local dupQ, _, isDup2 = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Master", {
            status = RPQuest.Constants.QUEST_STATUS.OFFERED,
            sourceMailId = "mail_pending_1",
        })
        AssertEqual(isDup2, true, "Second import with same sourceMailId detected as duplicate")
        AssertEqual(dupQ.id, offered.id, "Returns existing quest on duplicate")

        -- JournalTab shows Accept and Reject buttons for OFFERED quest
        RPQuest.JournalTab:SelectQuest(offered.id)
        RPQuest.JournalTab:Refresh()
        AssertEqual(RPQuest.JournalTab.btnAcceptOffered:IsHidden(), false, "Accept button visible for OFFERED quest")
        AssertEqual(RPQuest.JournalTab.btnRejectOffered:IsHidden(), false, "Reject button visible for OFFERED quest")
        AssertEqual(RPQuest.JournalTab.btnActivate:IsHidden(), true, "Activate button hidden for OFFERED quest")
        AssertEqual(RPQuest.JournalTab.abandonQuestDescriptor.visible(), false, "Abandon keybind hidden for OFFERED pending quest")
        AssertEqual(RPQuest.JournalTab.abandonQuestDescriptor.enabled(), false, "Abandon keybind disabled for OFFERED pending quest")
        AssertEqual(RPQuest.JournalTab:ConfirmAbandonQuest(offered.id), false, "ConfirmAbandonQuest blocked for OFFERED pending quest")

        -- Accept activates quest
        local accepted = RPQuest.JournalTab:AcceptSelectedOfferedQuest()
        AssertEqual(accepted, true, "AcceptSelectedOfferedQuest succeeds")
        AssertEqual(RPQuest.QuestRepository:GetActiveQuest().id, offered.id, "Quest becomes active after Accept")
        AssertEqual(RPQuest.JournalTab.btnAcceptOffered:IsHidden(), true, "Accept button hidden after Accept")
        AssertEqual(RPQuest.JournalTab.abandonQuestDescriptor.visible(), true, "Abandon keybind visible after accepting quest")
        AssertEqual(RPQuest.JournalTab.abandonQuestDescriptor.enabled(), true, "Abandon keybind enabled after accepting quest")

        -- Reject removes another offered quest
        local offered2 = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Master", {
            status = RPQuest.Constants.QUEST_STATUS.OFFERED,
            sourceMailId = "mail_pending_2",
        })
        RPQuest.JournalTab:SelectQuest(offered2.id)
        local rejected = RPQuest.JournalTab:RejectSelectedOfferedQuest()
        AssertEqual(rejected, true, "RejectSelectedOfferedQuest succeeds")
        AssertEqual(RPQuest.QuestRepository:GetQuestById(offered2.id), nil, "Rejected quest removed from repository")
    end)

    RunTest("41. Show On Map keybind prompt visibility across quest selection, accept, activate, and modes (Issue #165)", function()
        local sv = RPQuest.QuestRepository:GetDefaults()
        RPQuest.QuestRepository:Initialize(sv)
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab.panel:SetHidden(false)

        -- 1. No quest selected -> hidden
        RPQuest.JournalTab:Refresh()
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), true, "Show On Map hidden when no quest selected")
        AssertEqual(RPQuest.JournalTab.showOnMapDescriptor.visible(), false, "showOnMapDescriptor.visible false when no quest selected")

        -- 2. Import and select offered quest -> visible
        RPQuest.QuestRepository:ResetDraft()
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Bandido",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        local prepared = RPQuest.QuestRepository:SaveDraft("Misión Mapa", "Prueba Show On Map.")
        local code = RPQuest.QuestRepository:ExportQuestToCode(prepared.id)
        local offered = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Master", {
            status = RPQuest.Constants.QUEST_STATUS.OFFERED,
            sourceMailId = "mail_map_1",
        })
        RPQuest.JournalTab:SelectQuest(offered.id)
        RPQuest.JournalTab:Refresh()
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), false, "Show On Map visible for selected offered quest")
        AssertEqual(RPQuest.JournalTab.showOnMapDescriptor.visible(), true, "showOnMapDescriptor.visible true for selected offered quest")

        -- 3. Accept offered quest -> still visible immediately after accept
        local accepted = RPQuest.JournalTab:AcceptSelectedOfferedQuest()
        AssertEqual(accepted, true, "AcceptSelectedOfferedQuest succeeds")
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), false, "Show On Map remains visible after accepting quest")
        AssertEqual(RPQuest.JournalTab.showOnMapDescriptor.visible(), true, "showOnMapDescriptor.visible remains true after accepting quest")

        -- 4. Quest with recommendHideMapAreas=true -> still visible when selected in DETAIL mode
        RPQuest.QuestRepository:ResetDraft()
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Cultista",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.3,
            targetY = 0.3,
        })
        RPQuest.QuestRepository:UpdateDraftFields({ recommendHideMapAreas = true })
        local hiddenAreaQuest = RPQuest.QuestRepository:SaveDraft("Misión Sin Área", "Área oculta.")
        RPQuest.JournalTab:SelectQuest(hiddenAreaQuest.id)
        RPQuest.JournalTab:Refresh()
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), false, "Show On Map visible even when recommendHideMapAreas is true")
        AssertEqual(RPQuest.JournalTab.showOnMapDescriptor.visible(), true, "showOnMapDescriptor.visible true even when recommendHideMapAreas is true")

        -- 5. Callback invokes WorldMapArea:ShowQuestOnMap with selected quest
        local origShowQuestOnMap = RPQuest.WorldMapArea.ShowQuestOnMap
        local shownQuestId = nil
        RPQuest.WorldMapArea.ShowQuestOnMap = function(_, q)
            shownQuestId = q and q.id or nil
            return true
        end
        RPQuest.JournalTab.showOnMapDescriptor.callback()
        AssertEqual(shownQuestId, hiddenAreaQuest.id, "showOnMapDescriptor callback calls ShowQuestOnMap with selected quest")
        RPQuest.WorldMapArea.ShowQuestOnMap = origShowQuestOnMap

        -- 6. Editor mode -> hidden when draft has no coordinates, visible when draft has target or discovery
        RPQuest.JournalTab:OpenCreateEditor()
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:GetParent(), RPQuest.JournalTab.rightCol, "Show On Map keybind parented to rightCol so it remains visible in Editor mode")
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), true, "Show On Map hidden in Editor mode when draft has no coordinates")
        AssertEqual(RPQuest.JournalTab.showOnMapDescriptor.visible(), false, "showOnMapDescriptor.visible false in Editor mode when draft has no coordinates")

        RPQuest.QuestRepository:AddDraftDiscoveryPoint({
            zoneId = 381,
            worldX = 1000,
            worldY = 100,
            worldZ = 2000,
            mapId = 32,
            x = 0.42,
            y = 0.61,
            mapName = "Auridon",
        })
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), false, "Show On Map visible in Editor mode after adding discovery point")
        AssertEqual(RPQuest.JournalTab.showOnMapDescriptor.visible(), true, "showOnMapDescriptor.visible true in Editor mode after adding discovery point")

        local origEditorShow = RPQuest.WorldMapArea.ShowQuestOnMap
        local shownEditorTarget = nil
        local shownEditorOptions = nil
        RPQuest.WorldMapArea.ShowQuestOnMap = function(_, target, options)
            shownEditorTarget = target
            shownEditorOptions = options
            return true
        end
        RPQuest.JournalTab:SelectEditorTab("target")
        RPQuest.JournalTab.selectedTargetIndex = 2
        RPQuest.JournalTab.showOnMapDescriptor.callback()
        AssertEqual(shownEditorTarget, RPQuest.QuestRepository:GetDraft(), "showOnMapDescriptor callback in Editor mode passes live draft")
        AssertEqual(type(shownEditorOptions) == "table" and shownEditorOptions.mode, "editor", "showOnMapDescriptor callback in Editor mode passes mode=editor")
        AssertEqual(type(shownEditorOptions) == "table" and shownEditorOptions.targetIndex, 2, "showOnMapDescriptor callback in Editor mode passes selectedTargetIndex")
        RPQuest.JournalTab.selectedTargetIndex = nil
        RPQuest.JournalTab:SelectEditorTab("general")
        RPQuest.WorldMapArea.ShowQuestOnMap = origEditorShow

        -- Text-only quest without coordinates in Detail mode -> hidden (vanilla behavior)
        RPQuest.QuestRepository:ClearDraftDiscoveries()
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), true, "Show On Map hidden again after clearing draft coordinates")
        RPQuest.JournalTab.titleEdit:SetText("Solo Texto")
        RPQuest.JournalTab:OnSaveDraftClicked()
        local textOnlyQuest = RPQuest.JournalTab.selectedQuestId and RPQuest.QuestRepository:GetQuestById(RPQuest.JournalTab.selectedQuestId)
        AssertEqual(textOnlyQuest ~= nil, true, "Text-only quest saved")
        RPQuest.JournalTab:SelectQuest(textOnlyQuest.id)
        RPQuest.JournalTab:Refresh()
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), true, "Show On Map hidden in Detail mode when quest has no coordinates")
        AssertEqual(RPQuest.JournalTab.showOnMapDescriptor.visible(), false, "showOnMapDescriptor.visible false when quest has no coordinates")

        -- 7. Mail Send mode -> hidden
        RPQuest.JournalTab:SelectQuest(hiddenAreaQuest.id)
        RPQuest.JournalTab:OpenMailSendView()
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), true, "Show On Map hidden in Mail Send mode")
        AssertEqual(RPQuest.JournalTab.showOnMapDescriptor.visible(), false, "showOnMapDescriptor.visible false in Mail Send mode")

        -- Restore detail mode
        RPQuest.JournalTab:SelectQuest(hiddenAreaQuest.id)
        RPQuest.JournalTab:Refresh()
        AssertEqual(RPQuest.JournalTab.showOnMapKeybindButton:IsHidden(), false, "Show On Map visible again when returning to Detail mode")
    end)

    RunTest("Journal UI: Optional target editor toggle, detail label, manual Complete button, and master report", function()
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab:OpenCreateEditor()

        RPQuest.QuestRepository:SetDraftCapturedTarget({ targetName = "MainTarget", mapId = 1, zoneId = 2, mapName = "Auridon", targetX = 0.5, targetY = 0.5 })
        RPQuest.QuestRepository:SetDraftCapturedTarget({ targetName = "OptionalTarget", mapId = 1, zoneId = 2, mapName = "Auridon", targetX = 0.5, targetY = 0.5 })
        RPQuest.JournalTab.selectedTargetIndex = 2
        RPQuest.JournalTab:RefreshEditorPane()

        AssertEqual(RPQuest.JournalTab.chkTargetOptional:IsHidden(), false, "chkTargetOptional visible when targets exist")
        AssertEqual(RPQuest.JournalTab.chkTargetOptional:IsEnabled(), true, "chkTargetOptional enabled when targets exist")
        RPQuest.JournalTab.chkTargetOptional:FireHandler("OnClicked")
        local draft = RPQuest.QuestRepository:GetDraft()
        AssertEqual(draft.targets[2].optional, true, "Clicking chkTargetOptional toggles optional=true on selected target")

        local prepared = RPQuest.QuestRepository:SaveDraft("UI Optional Quest", "Desc")
        local code = RPQuest.QuestRepository:ExportQuestToCode(prepared.id)
        local imported = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Master")
        RPQuest.QuestRepository:SetActiveQuest(imported.id)
        RPQuest.JournalTab:SelectQuest(imported.id)
        RPQuest.JournalTab:Refresh()

        local objText = RPQuest.JournalTab.detailObjText:GetText()
        AssertTrue(objText:find("Optional", 1, true) ~= nil, "Detail objectives label optional target with (Optional)")
        AssertEqual(RPQuest.JournalTab.btnComplete:IsHidden(), true, "btnComplete hidden before mandatory target is done")

        RPQuest.QuestRepository:RecordTargetEliminated("MainTarget")
        RPQuest.JournalTab:Refresh()
        AssertEqual(imported.completed, true, "Quest auto-completes once mandatory target is done, ignoring optional target")
        AssertEqual(RPQuest.JournalTab.btnComplete:IsHidden(), true, "btnComplete remains hidden for non-free-form quest")

        -- Master report shows optional target completion status
        local compCode = RPQuest.QuestRepository:ExportCompletionCode(imported.id)
        local okVal, valRes = RPQuest.QuestRepository:ValidateResultCode(prepared.id, compCode)
        AssertEqual(okVal, true, "Prepared quest validates completion code")
        RPQuest.QuestRepository:RecordMailDelivery(prepared.id, "@Player", valRes)
        RPQuest.JournalTab:SelectQuest(prepared.id)
        RPQuest.JournalTab:Refresh()
        local statusText = RPQuest.JournalTab.detailStatus:GetText()
        AssertTrue(statusText:find("0/1", 1, true) ~= nil, "Prepared quest status shows 0/1 optional objectives completed")
    end)

    RunTest("Journal UI: Capture and clear target location in new draft and editing existing quest", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab:OpenTab()
        RPQuest.JournalTab:OpenCreateEditor()

        mockState.zoneId = 381
        mockState.worldX = 12000
        mockState.worldY = 100
        mockState.worldZ = 24000

        -- 1. New draft with a captured target
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Veiled Scout",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        RPQuest.JournalTab.selectedTargetIndex = 1
        RPQuest.JournalTab:RefreshEditorPane()

        local tab = RPQuest.JournalTab
        AssertEqual(tab.btnCaptureTargetLoc:IsHidden(), false, "btnCaptureTargetLoc visible when target exists")
        AssertTrue((tab.btnCaptureTargetLoc:GetText() or "") ~= "", "btnCaptureTargetLoc has label")
        AssertEqual(tab.btnClearTargetLoc:IsHidden(), true, "btnClearTargetLoc hidden before location capture")
        AssertEqual(tab.btnClearTargetLoc:IsEnabled(), false, "btnClearTargetLoc disabled before location capture")
        AssertEqual(tab.chkTargetLocRequired:IsHidden(), false, "chkTargetLocRequired visible before location capture")
        AssertEqual(tab.chkTargetLocRequired:IsEnabled(), false, "chkTargetLocRequired disabled before location capture")
        AssertEqual(tab.targetLocRadComboBox:IsEnabled(), false, "targetLocRadComboBox disabled before location capture")

        -- Capture location via button
        tab.btnCaptureTargetLoc:GetHandler("OnClicked")()
        local draft = RPQuest.QuestRepository:GetDraft()
        AssertEqual(RPQuest.QuestRepository:HasTargetLocation(draft.targets[1]), true, "Target has captured location after btnCaptureTargetLoc")
        AssertEqual(tab.btnClearTargetLoc:IsEnabled(), true, "btnClearTargetLoc enabled immediately after capture")
        AssertEqual(tab.chkTargetLocRequired:IsEnabled(), true, "chkTargetLocRequired enabled immediately after capture")
        AssertEqual(tab.targetLocRadComboBox:IsEnabled(), true, "targetLocRadComboBox enabled immediately after capture")

        -- Toggle locationRequired = true, then clear location via btnClearTargetLoc
        tab.chkTargetLocRequired:FireHandler("OnClicked")
        AssertEqual(draft.targets[1].locationRequired, true, "chkTargetLocRequired sets locationRequired=true")

        tab.btnClearTargetLoc:GetHandler("OnClicked")()
        AssertEqual(RPQuest.QuestRepository:HasTargetLocation(draft.targets[1]), false, "HasTargetLocation false after btnClearTargetLoc")
        AssertEqual(draft.targets[1].zoneId, nil, "zoneId cleared to nil")
        AssertEqual(draft.targets[1].worldX, nil, "worldX cleared to nil")
        AssertEqual(draft.targets[1].worldZ, nil, "worldZ cleared to nil")
        AssertEqual(draft.targets[1].radius, nil, "radius cleared to nil")
        AssertEqual(draft.targets[1].locationRequired, false, "locationRequired reset to false")
        AssertEqual(tab.btnClearTargetLoc:IsEnabled(), false, "btnClearTargetLoc disabled immediately after clear")
        AssertEqual(tab.chkTargetLocRequired:IsEnabled(), false, "chkTargetLocRequired disabled immediately after clear")
        AssertEqual(tab.targetLocRadComboBox:IsEnabled(), false, "targetLocRadComboBox disabled immediately after clear")

        -- Save new draft and verify cleared state persists
        local savedNew = RPQuest.QuestRepository:SaveDraft("Cleared Loc New Quest", "Desc")
        AssertEqual(RPQuest.QuestRepository:HasTargetLocation(savedNew.targets[1]), false, "Saved new quest has no target location")
        AssertEqual(savedNew.targets[1].locationRequired, false, "Saved new quest has locationRequired=false")

        -- 2. Existing quest with captured location -> edit -> clear -> save
        RPQuest.JournalTab:OpenCreateEditor()
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Veiled Captain",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        RPQuest.QuestRepository:CaptureDraftTargetLocation(1, 381, 15000, 25000, 1500)
        RPQuest.QuestRepository:UpdateDraftTarget(1, { locationRequired = true })
        local existingQuest = RPQuest.QuestRepository:SaveDraft("Existing Loc Quest", "Desc")
        AssertEqual(RPQuest.QuestRepository:HasTargetLocation(existingQuest.targets[1]), true, "Existing quest saved with target location")
        AssertEqual(existingQuest.targets[1].locationRequired, true, "Existing quest saved with locationRequired=true")

        tab:OpenEditEditor(existingQuest.id)
        AssertEqual(tab.btnClearTargetLoc:IsEnabled(), true, "btnClearTargetLoc enabled when editing quest with target location")
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkTargetLocRequired), true, "chkTargetLocRequired checked when editing required loc")

        tab.btnClearTargetLoc:GetHandler("OnClicked")()
        local editDraft = RPQuest.QuestRepository:GetDraft()
        AssertEqual(RPQuest.QuestRepository:HasTargetLocation(editDraft.targets[1]), false, "Edit draft target location cleared")
        AssertEqual(tab.btnClearTargetLoc:IsEnabled(), false, "btnClearTargetLoc disabled after clearing in edit mode")
        AssertEqual(tab.chkTargetLocRequired:IsEnabled(), false, "chkTargetLocRequired disabled after clearing in edit mode")

        local updatedQuest = RPQuest.QuestRepository:SaveDraft()
        AssertEqual(updatedQuest.id, existingQuest.id, "Editing updates the existing quest record")
        AssertEqual(RPQuest.QuestRepository:HasTargetLocation(updatedQuest.targets[1]), false, "Updated quest persists cleared target location")
        AssertEqual(updatedQuest.targets[1].zoneId, nil, "Updated quest target zoneId is nil")
        AssertEqual(updatedQuest.targets[1].worldX, nil, "Updated quest target worldX is nil")
        AssertEqual(updatedQuest.targets[1].worldZ, nil, "Updated quest target worldZ is nil")
        AssertEqual(updatedQuest.targets[1].locationRequired, false, "Updated quest target locationRequired is false")
    end)

    RunTest("22. Accordion Animation: ZO_TreeOpenAnimation expand/collapse, easing, mid-animation reversal, and hidden snap", function()
        local roles = RPQuest.Constants.QUEST_ROLE
        RPQuest.QuestRepository:Initialize({
            quests = {
                { id = 1, title = "Active A", description = "", role = roles.RECEIVED, completed = false },
                { id = 2, title = "Active B", description = "", role = roles.RECEIVED, completed = false },
                { id = 3, title = "Prep A", description = "", role = roles.PREPARED, completed = false },
                { id = 4, title = "Sent A", description = "", role = roles.PREPARED, sentTo = "@Dest", completed = false },
            },
        })
        RPQuest.JournalTab:Initialize()
        local tab = RPQuest.JournalTab
        tab.collapsedSections = { pending = true, missions = false, completed = true, preparing = true, sent = true }
        tab.panel:SetHidden(true)
        tab:Refresh()
        tab.panel:SetHidden(false)

        local secMissions = tab.accordionSections.missions
        local secPreparing = tab.accordionSections.preparing
        local secSent = tab.accordionSections.sent

        -- Initial state: missions open (height = 60, alpha = 1), preparing/sent collapsed (height = 0, hidden)
        AssertEqual(secMissions.openPercentage, 1, "Missions starts at openPercentage = 1")
        AssertEqual(secMissions.childContainer:GetHeight(), 60, "Missions childContainer height = 2 * 30")
        AssertEqual(secMissions.childContainer:GetAlpha(), 1, "Missions childContainer alpha = 1")
        AssertEqual(secPreparing.childContainer:IsHidden(), true, "Preparing childContainer starts hidden")

        -- 1. Switch to Master mode (hidden snap) then toggle Sent while visible
        tab.panel:SetHidden(true)
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.MASTER)
        tab:ToggleSection("preparing")
        tab.panel:SetHidden(false)
        tab:ToggleSection("sent")
        AssertEqual(secPreparing.timeline:IsPlaying(), true, "Preparing starts collapsing")
        AssertEqual(secSent.timeline:IsPlaying(), true, "Sent starts expanding")
        secPreparing.timeline:StepTo(0.5)
        secSent.timeline:StepTo(0.5)
        AssertEqual(secPreparing.openPercentage, 0.25, "Preparing uses ZO_EaseInQuadratic at 0.5 -> 0.25")
        AssertEqual(secSent.openPercentage, 0.75, "Sent uses ZO_EaseOutQuadratic at 0.5 -> 0.75")

        -- 2. Reverse back to Preparing mid-flight
        tab:ToggleSection("preparing")
        AssertEqual(secPreparing.isOpen, true, "Preparing reverses back to open mid-animation")
        AssertEqual(secPreparing.timeline._direction, 1, "Preparing timeline direction flips forward")
        AssertEqual(secSent.isOpen, false, "Sent reverses back to closed mid-animation")
        AssertEqual(secSent.timeline._direction, -1, "Sent timeline direction flips backward")
        secPreparing.timeline:StepTo(1)
        secSent.timeline:StepTo(0)

        -- 3. Hidden panel snaps immediately without playing timelines
        tab.panel:SetHidden(true)
        tab:ToggleSection("missions")
        AssertEqual(secMissions.timeline:IsPlaying(), false, "Hidden panel snaps Missions without playing timeline")
        AssertEqual(secMissions.openPercentage, 1, "Hidden panel snaps Missions openPercentage to 1")
        AssertEqual(secPreparing.openPercentage, 0, "Hidden panel snaps Preparing openPercentage to 0")
        AssertEqual(secPreparing.childContainer:IsHidden(), true, "Hidden panel hides collapsed childContainer")
        tab.panel:SetHidden(false)
    end)

    RunTest("JournalDetailPane shows Copy button only for Preparing and Sent quests", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        local prep = repo:BuildQuestRecord(10, "Prep Copy UI", "Desc", {
            { name = "Target A", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 1 }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        local sent = repo:BuildQuestRecord(11, "Sent Copy UI", "Desc", {
            { name = "Target B", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 1, sentTo = "@Friend", sentAt = 12345 }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        local rec = repo:BuildQuestRecord(12, "Received UI", "Desc", {
            { name = "Target C", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 1 }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        table.insert(repo.savedVars.quests, prep)
        table.insert(repo.savedVars.quests, sent)
        table.insert(repo.savedVars.quests, rec)
        repo._questById[10] = prep
        repo._questById[11] = sent
        repo._questById[12] = rec

        tab:SelectQuest(12)
        AssertEqual(tab.btnCopy:IsHidden(), true, "Copy button hidden for received quest")

        local recFailed = repo:BuildQuestRecord(13, "Received Failed UI", "Desc", {
            { name = "Target D", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 1, resolution = RPQuest.Constants.QUEST_RESOLUTION.FAILED }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        recFailed.failed = true
        table.insert(repo.savedVars.quests, recFailed)
        repo._questById[13] = recFailed

        local recCompleted = repo:BuildQuestRecord(14, "Received Completed UI", "Desc", {
            { name = "Target E", currentCount = 1, requiredCount = 1 },
        }, {
            mapId = 1,
            zoneId = 1,
            senderDisplayName = "@Sender",
            senderCharacterName = "SenderChar",
            recipientAccount = "@Receiver",
            recipientCharacterName = "ReceiverChar",
        }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        recCompleted.completed = true
        table.insert(repo.savedVars.quests, recCompleted)
        repo._questById[14] = recCompleted

        tab:SelectQuest(13)
        AssertEqual(tab.btnCopy:IsHidden(), true, "Copy button hidden for failed received quest")

        tab:SelectQuest(14)
        AssertEqual(tab.btnCopy:IsHidden(), false, "Copy button visible for completed received quest")

        local copiedFromCompleted = tab:DuplicateSelectedQuest()
        AssertTrue(copiedFromCompleted ~= nil, "DuplicateSelectedQuest creates copy from completed received quest")
        AssertEqual(repo:GetQuestLifecycle(copiedFromCompleted), "draft", "Completed copy is in Preparing")
        AssertEqual(copiedFromCompleted.senderCharacterName, repo:GetPlayerCharacterName(), "Completed copy sets current character as author")
        AssertTrue(copiedFromCompleted.senderDisplayName == nil, "Completed copy clears senderDisplayName")
        AssertEqual(copiedFromCompleted.recipientAccount, "", "Completed copy clears recipientAccount")
        AssertTrue(copiedFromCompleted.recipientCharacterName == nil, "Completed copy clears recipientCharacterName")
        AssertEqual(tab.selectedQuestId, copiedFromCompleted.id, "UI selects the newly copied quest from completed received quest")

        tab:SelectQuest(10)
        AssertEqual(tab.btnCopy:IsHidden(), false, "Copy button visible for Preparing quest")

        tab:SelectQuest(11)
        AssertEqual(tab.btnCopy:IsHidden(), false, "Copy button visible for Sent quest")

        local copied = tab:DuplicateSelectedQuest()
        AssertTrue(copied ~= nil, "DuplicateSelectedQuest creates copy from Sent quest")
        AssertEqual(repo:GetQuestLifecycle(copied), "draft", "Copied quest is in Preparing")
        AssertEqual(repo:GetQuestResolution(copied), nil, "Copied quest has no resolution")
        AssertEqual(tab.selectedQuestId, copied.id, "UI selects the newly copied quest")
    end)

    RunTest("Test Quest simulates full lifecycle (start, progress, fail, complete, stop/reset) without sending mail", function()
        local repo = RPQuest.QuestRepository
        local defaults = repo:GetDefaults()
        defaults.settings.autoSendCompletionMail = true
        repo:Initialize(defaults)
        RPQuest.CombatTracker:Initialize()
        RPQuest.DiscoveryTracker:Initialize()
        RPQuest.DialogueInjector:Initialize()
        RPQuest.MailTransport:Initialize()
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        local origSentMail = RPQuest.MailTransport.SendCompletionReport
        local sentMailCount = 0
        RPQuest.MailTransport.SendCompletionReport = function()
            sentMailCount = sentMailCount + 1
            return true
        end

        mockState.zoneId = 41
        mockState.mapId = 100
        mockState.mapX = 0.50
        mockState.mapY = 0.50
        mockState.worldZoneId = 41
        mockState.worldX = 1000
        mockState.worldZ = 2000

        local prep = repo:BuildQuestRecord(50, "Prueba Completa", "Simulación E2E", {
            {
                name = "Bandido",
                currentCount = 0,
                requiredCount = 1,
                customMessageInLocation = "Bandido abatido",
                locationRequired = true,
                worldZoneId = 41,
                worldX = 1000,
                worldZ = 2000,
                locationRadius = 2500,
            },
        }, {
            mapId = 100,
            zoneId = 41,
            areaCenterX = 0.50,
            areaCenterY = 0.50,
            areaRadius = 0.10,
            clue = "Habla con el informante",
            completionMessage = "¡Prueba completada con éxito!",
            senderDisplayName = "@AuthorGM",
            discoveries = {
                { zoneId = 41, worldX = 1500, worldZ = 2500, radius = 1500, message = "Pista descubierta", required = true, discovered = false },
            },
            dialogues = {
                { npcName = "Informante", zoneId = 41, clue = "Pregunta por el campamento", response = "Están al norte." },
            },
        }, RPQuest.Constants.QUEST_ROLE.PREPARED)

        table.insert(repo.savedVars.quests, prep)
        repo._questById[50] = prep
        tab:SelectQuest(50)

        -- 1. Click Test Quest -> activates quest, enables trackers, emits AnnounceQuestAccepted
        mockState.csaMessages = {}
        tab:OnToggleActiveClicked()
        AssertEqual(repo:GetActiveQuest().id, 50, "Test Quest activates prepared quest")
        AssertEqual(RPQuest.CombatTracker._isRegistered, true, "CombatTracker registered in Test Quest mode")
        AssertEqual(RPQuest.DiscoveryTracker._isPolling, true, "DiscoveryTracker polling in Test Quest mode")
        AssertEqual(#mockState.csaMessages, 1, "Test Quest emits initial Quest Accepted CSA banner")
        AssertEqual(mockState.csaMessages[1].sound, SOUNDS.QUEST_ACCEPTED, "Test Quest plays SOUNDS.QUEST_ACCEPTED")
        AssertEqual(mockState.csaMessages[1].csaType, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_ADDED, "Test Quest uses QUEST_ADDED CSA type")

        local dlgMatch = repo:FindDialogueForActiveQuest("Informante", 41)
        AssertTrue(dlgMatch ~= nil and dlgMatch.clue == "Pregunta por el campamento", "DialogueInjector finds dialogue in Test Quest mode")

        -- 2. Fail condition (kill Bandido outside required target location) -> triggers failure state & banner
        mockState.worldX = 99999
        mockState.worldZ = 99999
        mockState.csaMessages = {}
        RPQuest.CombatTracker:OnCombatEvent(0, ACTION_RESULT_DIED, false, "", "", 0, "Player", COMBAT_UNIT_TYPE_PLAYER, "Bandido", 0, 1, 0, 0, false, 1, 5001, 1)
        AssertEqual(prep.failed, true, "Prepared quest marked failed when failing condition in Test Quest mode")
        AssertEqual(repo:GetActiveQuest(), nil, "Failed prepared quest is no longer active")
        AssertEqual(#mockState.csaMessages, 1, "Failure emits Quest Failed CSA banner")
        AssertEqual(mockState.csaMessages[1].csaType, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_PROGRESSION_CHANGED, "Failure uses progression changed CSA")

        -- 3. Click Test Quest again after failure -> resets failed state, reactivates, and emits Quest Accepted
        mockState.csaMessages = {}
        tab:OnToggleActiveClicked()
        AssertEqual(prep.failed, false, "Clicking Test Quest after failure resets failed flag")
        AssertEqual(repo:GetActiveQuest().id, 50, "Prepared quest reactivated after failure")
        AssertEqual(#mockState.csaMessages, 1, "Restarting Test Quest after failure emits Quest Accepted CSA")

        -- 4. Progress target + discovery -> shows intermediate messages and completes without sending mail
        mockState.worldX = 1000
        mockState.worldZ = 2000
        mockState.csaMessages = {}
        RPQuest.CombatTracker:OnCombatEvent(0, ACTION_RESULT_DIED, false, "", "", 0, "Player", COMBAT_UNIT_TYPE_PLAYER, "Bandido", 0, 1, 0, 0, false, 1, 5002, 1)
        AssertEqual(prep.targets[1].currentCount, 1, "Target progress recorded in Test Quest mode")
        AssertEqual(prep.completed, false, "Quest waits for pending discovery before completing")
        AssertEqual(#mockState.csaMessages, 2, "Progress + custom target message emitted")

        RPQuest.DiscoveryTracker:EvaluatePlayerPosition(41, 1500, 0, 2500)
        AssertEqual(prep.discoveries[1].discovered, true, "Discovery recorded in Test Quest mode")
        AssertEqual(prep.completed, true, "Prepared quest completes when all objectives are met")
        AssertEqual(repo:GetActiveQuest(), nil, "Completed prepared quest clears activeQuestId")
        AssertEqual(#mockState.csaMessages, 4, "Discovery + Quest Completed CSA banners emitted")
        AssertEqual(mockState.csaMessages[4].sound, SOUNDS.QUEST_COMPLETED, "Final banner plays SOUNDS.QUEST_COMPLETED")
        AssertEqual(mockState.csaMessages[4].csaType, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_COMPLETED, "Final banner uses QUEST_COMPLETED CSA type")
        AssertEqual(sentMailCount, 0, "Completing quest in Test Quest mode does NOT send external mail")

        -- 5. Start Test Quest again, make partial progress, then Stop Testing -> cleanly clears state without stale CSA
        tab:OnToggleActiveClicked()
        RPQuest.DiscoveryTracker:EvaluatePlayerPosition(41, 1500, 0, 2500)
        AssertEqual(prep.discoveries[1].discovered, true, "Partial discovery recorded before Stop Testing")

        mockState.csaMessages = {}
        tab:OnToggleActiveClicked() -- BTN_STOP_TEST
        AssertEqual(repo:GetActiveQuest(), nil, "Stop Testing clears active quest")
        AssertEqual(prep.discoveries[1].discovered, false, "Stop Testing resets partial discovery state")
        AssertEqual(prep.targets[1].currentCount, 0, "Stop Testing resets partial target state")
        AssertEqual(prep.completed, false, "Stop Testing clears completed flag")
        AssertEqual(prep.failed, false, "Stop Testing clears failed flag")
        AssertEqual(RPQuest.CombatTracker._isRegistered, false, "Stop Testing unregisters CombatTracker")
        AssertEqual(RPQuest.DiscoveryTracker._isPolling, false, "Stop Testing stops DiscoveryTracker polling")
        AssertEqual(#mockState.csaMessages, 0, "Stop Testing emits no stale CSA announcements")

        RPQuest.MailTransport.SendCompletionReport = origSentMail
    end)

    RunTest("JournalDetailPane shows Migrate button and blocks Edit/Send/Test on outdated PREPARED quest", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(nil)
        local prep = repo:BuildQuestRecord(1, "Old Quest", "Desc", {
            { name = "Imp", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2 }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        prep.needsMigration = true
        prep.migrationReason = "Outdated stealth field"
        table.insert(repo.savedVars.quests, prep)
        repo._questById[prep.id] = prep

        local tab = RPQuest.JournalTab
        tab:SelectQuest(prep.id)

        AssertEqual(tab.btnMigrate:IsHidden(), false, "Migrate button visible for outdated PREPARED quest")
        AssertEqual(tab.btnActivate:IsHidden(), true, "Test button hidden for outdated PREPARED quest")
        AssertEqual(tab.btnEdit:IsHidden(), true, "Edit button hidden for outdated PREPARED quest")
        AssertEqual(tab.btnCopy:IsHidden(), true, "Copy button hidden for outdated PREPARED quest")
        AssertEqual(tab.btnSendDirect:IsHidden(), true, "Send button hidden for outdated PREPARED quest")
        AssertTrue(tab.detailStatus:GetText():find("Outdated stealth field", 1, true) ~= nil, "Migration reason shown in status")
        AssertEqual(tab:SendSelectedPreparedQuest(), false, "SendSelectedPreparedQuest blocked when needsMigration")

        local migrated = tab:MigrateSelectedQuest()
        AssertTrue(migrated ~= nil, "MigrateSelectedQuest creates new quest")
        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "MigrateSelectedQuest opens editor on migrated copy")
        AssertEqual(repo:GetDraft().editingQuestId, migrated.id, "Editor loads migrated copy")
        AssertTrue(migrated.needsMigration == nil, "Migrated copy clears needsMigration")
    end)

    RunTest("JournalEditorPane dropdown & JournalDetailPane stealth mode rendering", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(nil)
        local tab = RPQuest.JournalTab
        tab:Initialize()

        local combo = tab.stealthComboBox
        AssertTrue(combo ~= nil, "Stealth combo box created")
        AssertEqual(combo:GetNumItems(), 3, "Stealth combo box has 3 options (Disabled, Optional, Required)")

        -- Select Required via dropdown callback
        local items = combo:GetItems()
        combo:SelectItem(items[3], false)
        AssertEqual(repo:GetDraft().stealthMode, "required", "Selecting item 3 updates draft stealthMode to required")

        -- RefreshEditorPane syncs dropdown without overwriting draft
        repo:UpdateDraftFields({ stealthMode = "optional" })
        tab:RefreshEditorPane()
        AssertEqual(combo:GetSelectedItemData().stealthMode, "optional", "RefreshEditorPane syncs dropdown to optional")

        -- Detail pane distinguishes Optional vs Required vs Required+Failed
        local qOpt = repo:BuildQuestRecord(10, "Opt Quest", "D", {
            { name = "G", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2, stealthMode = "optional" }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        table.insert(repo.savedVars.quests, qOpt)
        repo._questById[10] = qOpt
        tab:SelectQuest(10)
        AssertEqual(tab.detailMissionHeader:IsHidden(), false, "Detail pane shows MISSION DETAILS when stealth is optional")
        AssertTrue(tab.detailMissionText:GetText():find(RPQuest.Locale:Get("STEALTH_STATUS_OPTIONAL_UNDETECTED"), 1, true) ~= nil, "Detail pane shows Optional Undetected")

        local qReq = repo:BuildQuestRecord(11, "Req Quest", "D", {
            { name = "G", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2, stealthMode = "required" }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        qReq.wasDetected = true
        qReq.failed = true
        table.insert(repo.savedVars.quests, qReq)
        repo._questById[11] = qReq
        tab:SelectQuest(11)
        AssertTrue(tab.detailMissionText:GetText():find(RPQuest.Locale:Get("STEALTH_STATUS_REQUIRED_FAILED"), 1, true) ~= nil, "Detail pane shows Required Failed")
    end)

    RunTest("Issue #253: + New creates localized Preparing draft, auto-preserves edits, removes Cancel, and allows Abandon", function()
        -- 1. English: + New creates "New Quest" immediately in Preparing, allows duplicates, expands Preparing, selects it
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local repo = RPQuest.QuestRepository
        repo:Initialize(nil)
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenTab()

        AssertEqual(tab.btnCancelEditor, nil, "Cancel button removed from editor footer")

        tab:OpenCreateEditor()
        local prepared = repo:GetQuestsByRole(RPQuest.Constants.QUEST_ROLE.PREPARED)
        AssertEqual(#prepared, 1, "First + New immediately creates 1 quest in Preparing")
        local q1 = prepared[1]
        AssertEqual(q1.title, "New Quest", "EN default title is 'New Quest' without numeric suffix")
        AssertEqual(tab.selectedQuestId, q1.id, "Newly created quest is selected in left tree")
        AssertEqual(tab.collapsedSections.preparing, false, "Preparing accordion expands automatically")
        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "Editor opens immediately")
        AssertEqual(tab.titleEdit:GetText(), "New Quest", "Editor title input prefilled with 'New Quest'")

        -- [X] Abandon is available for newly created Preparing draft in Editor mode
        AssertEqual(tab.abandonQuestDescriptor.visible(), true, "Abandon keybind visible in Editor mode for Preparing draft")
        AssertEqual(tab.abandonQuestDescriptor.enabled(), true, "Abandon keybind enabled in Editor mode for Preparing draft")

        -- 2. Edit fields + dialogue + discovery without clicking Save Draft, then switch via + New -> auto-preserved!
        tab.titleEdit:SetText("Moonlit Contract")
        tab.titleEdit:FireHandler("OnTextChanged")
        tab.descEdit:SetText("Meet at the docks.")
        tab.descEdit:FireHandler("OnTextChanged")
        tab.recipientEdit:SetText("@GuildMate")
        tab.recipientEdit:FireHandler("OnTextChanged")
        tab.completionEdit:SetText("Well done.")
        tab.completionEdit:FireHandler("OnTextChanged")
        repo:AddDraftDialogue("Razum-dar", 381, "Check the crates.", "Any news?")
        repo:AddDraftDiscoveryPoint({ zoneId = 381, worldX = 1000, worldY = 50, worldZ = 2000, mapId = 32, message = "Hidden note" })

        -- Second + New creates another "New Quest" (duplicates allowed) and auto-preserves q1
        tab:OpenCreateEditor()
        prepared = repo:GetQuestsByRole(RPQuest.Constants.QUEST_ROLE.PREPARED)
        AssertEqual(#prepared, 2, "Second + New creates second quest in Preparing")
        local q2 = prepared[2]
        AssertEqual(q2.title, "New Quest", "Second draft also gets 'New Quest' without numbering")
        AssertEqual(tab.selectedQuestId, q2.id, "Second draft selected")

        -- Verify q1 preserved all edits
        local q1Reloaded = repo:GetQuestById(q1.id)
        AssertEqual(q1Reloaded.title, "Moonlit Contract", "Auto-preserved title on + New switch")
        AssertEqual(q1Reloaded.description, "Meet at the docks.", "Auto-preserved description on + New switch")
        AssertEqual(q1Reloaded.recipientAccount, "@GuildMate", "Auto-preserved recipient on + New switch")
        AssertEqual(q1Reloaded.completionMessage, "Well done.", "Auto-preserved completionMessage on + New switch")
        AssertEqual(#q1Reloaded.dialogues, 1, "Auto-preserved dialogue on + New switch")
        AssertEqual(#q1Reloaded.discoveries, 1, "Auto-preserved discovery on + New switch")

        -- Third + New creates duplicate "New Quest" alongside q2
        tab:OpenCreateEditor()
        prepared = repo:GetQuestsByRole(RPQuest.Constants.QUEST_ROLE.PREPARED)
        AssertEqual(#prepared, 3, "Third + New creates third quest")
        local q3 = prepared[3]
        AssertEqual(q3.title, "New Quest", "Duplicate 'New Quest' title allowed")

        -- 3. Edit q3 and close/hide journal -> auto-preserved without Save Draft
        tab.titleEdit:SetText("Closed Journal Draft")
        tab.descEdit:SetText("Saved on close.")
        tab.panel:FireHandler("OnHide")
        local q3Reloaded = repo:GetQuestById(q3.id)
        AssertEqual(q3Reloaded.title, "Closed Journal Draft", "Auto-preserved title on journal OnHide")
        AssertEqual(q3Reloaded.description, "Saved on close.", "Auto-preserved description on journal OnHide")

        -- 4. Switch to q1 via SelectQuest while editing q3 -> auto-preserves q3 edits
        tab.descEdit:SetText("Updated before SelectQuest.")
        tab:SelectQuest(q1.id)
        AssertEqual(repo:GetQuestById(q3.id).description, "Updated before SelectQuest.", "Auto-preserved edits on SelectQuest")
        AssertEqual(tab.viewMode, tab.VIEW_MODE.DETAIL, "SelectQuest switches to Detail mode")

        -- 5. Abandoning a Preparing draft from Editor mode deletes it and returns to Detail mode
        tab:OpenEditEditor(q2.id)
        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "Opened q2 in Editor mode")
        AssertEqual(tab:ConfirmAbandonQuest(q2.id), true, "ConfirmAbandonQuest opens dialog for Preparing draft")
        local dlg = ESO_Dialogs["RPQUEST_ABANDON_QUEST"]
        dlg.buttons[1].callback({ data = { questId = q2.id } })
        AssertEqual(repo:GetQuestById(q2.id), nil, "Confirmed Abandon deletes Preparing draft")
        AssertEqual(tab.viewMode, tab.VIEW_MODE.DETAIL, "Deleting active editor draft returns to Detail mode")

        -- 6. Spanish locale: + New creates "Nueva Misión"
        mockState.language = "es"
        RPQuest.Locale:Initialize("es")
        tab:OpenCreateEditor()
        local qEs = repo:GetQuestById(tab.selectedQuestId)
        AssertEqual(qEs.title, "Nueva Misión", "ES default title is 'Nueva Misión' without numeric suffix")
    end)

    RunTest("Issue #270 & #344: JournalTab allows OnSaveDraftClicked, Test Quest, and Send Quest for pure free-form drafts", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local repo = RPQuest.QuestRepository
        repo:Initialize({})
        RPQuest.MailTransport:Initialize()
        RPQuest.JournalTab:Initialize()

        local tab = RPQuest.JournalTab
        tab:OpenCreateEditor()
        tab.titleEdit:SetText("Empty Objective Draft")
        tab.descEdit:SetText("Story only so far.")
        tab.completionEdit:SetText("All done.")
        tab.recipientEdit:SetText("@Friend")

        mockState.csaMessages = {}
        tab:OnSaveDraftClicked()

        local prepared = repo:GetQuestsByRole(RPQuest.Constants.QUEST_ROLE.PREPARED)
        AssertEqual(#prepared, 1, "Objective-less draft saved via OnSaveDraftClicked")
        local q = prepared[1]
        AssertEqual(q.title, "Empty Objective Draft", "Saved draft title matches")
        AssertEqual(q.description, "Story only so far.", "Saved draft description matches")
        AssertEqual(q.completionMessage, "All done.", "Saved draft completionMessage matches")
        AssertEqual(q.recipientAccount, "@Friend", "Saved draft recipient matches")

        tab:SelectQuest(q.id)
        mockState.alerts = {}
        tab:OnToggleActiveClicked()
        AssertEqual(repo:GetActiveQuest() and repo:GetActiveQuest().id, q.id, "Test Quest activates pure free-form draft")

        mockState.alerts = {}
        local sent = tab:SendSelectedPreparedQuest()
        AssertEqual(sent, true, "SendSelectedPreparedQuest dispatches pure free-form draft")
        RPQuest.MailTransport:Initialize()
    end)

    RunTest("Issue #275: JournalTab always keeps one visible accordion section with quests expanded", function()
        local roles = RPQuest.Constants.QUEST_ROLE
        local repo = RPQuest.QuestRepository
        repo:Initialize({
            quests = {
                { id = 101, title = "Draft Only", description = "Desc", role = roles.PREPARED, completed = false },
                { id = 102, title = "Sent Only", description = "Desc", role = roles.PREPARED, sentTo = "@Dest", completed = false },
            },
        })
        RPQuest.JournalTab:Initialize()
        local tab = RPQuest.JournalTab
        -- Default state has missions = false, preparing/sent = true, but missions is empty
        tab.viewMode = tab.VIEW_MODE.DETAIL
        tab.collapsedSections = { pending = true, missions = false, completed = true, preparing = true, sent = true }
        tab.selectedQuestId = nil
        tab.panel:SetHidden(false)
        tab:Refresh()

        -- Right pane falls back to allQuests[1] (preparing), so preparing must auto-expand
        AssertEqual(tab.selectedQuestId, 101, "Detail view selects fallback quest 101")
        AssertEqual(tab.collapsedSections.preparing, false, "Preparing auto-expands when missions is empty")
        AssertEqual(tab.collapsedSections.missions, true, "Empty missions section collapses when preparing auto-expands")
        AssertEqual(tab.accordionSections.preparing.isOpen, true, "Preparing accordion UI is open")
        AssertEqual(tab.accordionSections.sent.isOpen, false, "Sent accordion UI starts closed")

        -- Clicking already-open Preparing does NOT collapse it
        tab:ToggleSection("preparing")
        AssertEqual(tab.collapsedSections.preparing, false, "ToggleSection on open preparing keeps it expanded")
        AssertEqual(tab.accordionSections.preparing.isOpen, true, "Preparing accordion UI remains open")

        -- Switching to Sent expands Sent and collapses Preparing; clicking Sent again does NOT collapse it
        tab:ToggleSection("sent")
        AssertEqual(tab.collapsedSections.sent, false, "Sent expands on toggle")
        AssertEqual(tab.collapsedSections.preparing, true, "Preparing collapses when Sent expands")
        tab:SelectQuest(nil)
        tab:ToggleSection("sent")
        AssertEqual(tab.collapsedSections.sent, false, "Sent stays expanded even without selected quest")

        -- RefreshQuestList with nil selectedQuestId and activeQuest in sent expands sent
        tab.collapsedSections = { pending = true, missions = false, completed = true, preparing = true, sent = true }
        tab.selectedQuestId = nil
        tab:RefreshQuestList(repo:GetAllQuests(), repo:GetQuestById(102))
        AssertEqual(tab.collapsedSections.sent, false, "RefreshQuestList expands activeQuest section when no section with quests is open")

        -- Deleting the last quest in the currently expanded section (sent) auto-expands remaining section (preparing)
        repo:DeleteQuest(102)
        AssertEqual(tab.collapsedSections.preparing, false, "Deleting last quest in sent auto-expands preparing")
        AssertEqual(tab.accordionSections.preparing.isOpen, true, "Preparing accordion UI opens after sent becomes empty")
    end)

    RunTest("Issue #276: JournalTab persists lastSectionKey and lastSelectedQuestId across sessions with safe fallbacks", function()
        local roles = RPQuest.Constants.QUEST_ROLE
        local repo = RPQuest.QuestRepository
        local savedVars = {
            quests = {
                { id = 201, title = "Active Mission", description = "D1", role = roles.RECEIVED, completed = false },
                { id = 202, title = "Completed A", description = "D2", role = roles.RECEIVED, completed = true },
                { id = 203, title = "Completed B", description = "D3", role = roles.RECEIVED, completed = true },
                { id = 204, title = "Prepared Draft", description = "D4", role = roles.PREPARED, completed = false },
            },
        }
        repo:Initialize(savedVars)
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab.viewMode = tab.VIEW_MODE.DETAIL

        -- Switch to "completed" and select quest 203
        tab:ToggleSection("completed")
        tab:SelectQuest(203)

        local uiState = repo:GetJournalUiState()
        AssertEqual(uiState.lastSectionKey, "completed", "ToggleSection persists lastSectionKey in SavedVars")
        AssertEqual(uiState.lastSelectedQuestId, 203, "SelectQuest persists lastSelectedQuestId in SavedVars")

        -- 1. Simulate /reloadui / new session with the same SavedVars
        tab.collapsedSections = nil
        tab.selectedQuestId = nil
        repo:Initialize(savedVars)
        tab:RestoreUiState()
        tab:Refresh()

        AssertEqual(tab.collapsedSections.completed, false, "Completed section restored as expanded after reinit")
        AssertEqual(tab.collapsedSections.missions, true, "Missions section restored as collapsed after reinit")
        AssertEqual(tab.selectedQuestId, 203, "Selected quest 203 restored after reinit")

        -- 2. Simulate previous selected quest 203 removed while "completed" still has 202 (and no activeQuest)
        table.remove(savedVars.quests, 3) -- remove id 203
        tab.collapsedSections = nil
        tab.selectedQuestId = nil
        repo:Initialize(savedVars)
        AssertEqual(repo:GetJournalUiState().lastSelectedQuestId, nil, "Missing lastSelectedQuestId cleared on repo init")
        tab:RestoreUiState()
        tab:Refresh()

        AssertEqual(tab.collapsedSections.completed, false, "Completed section remains expanded when it still has quests")
        AssertEqual(tab.selectedQuestId, 202, "Fallback selects remaining quest 202 in open section")

        -- 3. Simulate all quests in "completed" removed -> fallback honors #275 invariant
        table.remove(savedVars.quests, 2) -- remove id 202
        savedVars.activeQuestId = 201
        tab.collapsedSections = nil
        tab.selectedQuestId = nil
        repo:Initialize(savedVars)
        tab:RestoreUiState()
        tab:Refresh()

        AssertEqual(tab.selectedQuestId, 201, "Fallback selects activeQuest 201 when previous quest is gone")
        AssertEqual(tab.collapsedSections.missions, false, "Fallback expands section of activeQuest when previous section is empty")
        AssertEqual(tab.collapsedSections.completed, true, "Empty completed section collapses on fallback")
        AssertEqual(repo:GetJournalUiState().lastSectionKey, "missions", "Fallback updates persisted lastSectionKey")
    end)

    RunTest("JournalDetailPane: Master recommendation notice, independent per-quest map toggles, and Show on Map", function()
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        local savedVars = repo:GetDefaults()
        repo:Initialize(savedVars)
        tab.Initialize = tab.Initialize or function() end
        tab:Initialize()
        tab.panel:SetHidden(false)

        -- Prepare Quest A (recommendHideMapAreas = true, NO target location)
        repo:ResetDraft()
        repo:SetDraftCapturedTarget({
            targetName = "Bandit Scout",
            mapId = 45,
            zoneId = 104,
            mapName = "Glenumbra",
            targetX = 0.35,
            targetY = 0.45,
        })
        repo:UpdateDraftFields({ recommendHideMapAreas = true })
        local prepA = repo:SaveDraft("Quest A", "No target location.")
        local codeA = repo:ExportQuestToCode(prepA.id)

        -- Prepare Quest B (recommendHideMapAreas = false, WITH target location)
        repo:ResetDraft()
        repo:SetDraftCapturedTarget({
            targetName = "Necromancer",
            mapId = 45,
            zoneId = 104,
            mapName = "Glenumbra",
            targetX = 0.65,
            targetY = 0.55,
        })
        repo:CaptureDraftTargetLocation(1, 104, 65000, 55000, 1500)
        repo:UpdateDraftFields({ recommendHideMapAreas = false })
        local prepB = repo:SaveDraft("Quest B", "With target location.")
        local codeB = repo:ExportQuestToCode(prepB.id)

        -- 1. Inactive prepared quest: MAP MARKERS segment hidden in Master view
        tab:SelectQuest(prepA.id)
        tab:Refresh()
        AssertEqual(tab.detailMissionHeader:IsHidden(), true, "Player-facing MISSION DETAILS block hidden in Master summary view")
        AssertEqual(tab.detailMapMarkersHeader:IsHidden(), true, "MAP MARKERS header hidden on inactive prepared quest")
        AssertEqual(tab.mapMarkerSearchRow:IsHidden(), true, "Search row hidden on inactive prepared quest")
        AssertEqual(tab.mapMarkerLocationRow:IsHidden(), true, "Location row hidden on inactive prepared quest")
        AssertEqual(tab.mapMarkerDiscoveryRow:IsHidden(), true, "Discovery row hidden on inactive prepared quest")

        -- 2. Testing prepared quest (active): switches to player view with MISSION DETAILS + TASKS + MAP MARKERS (applicable rows only)
        repo:SetActiveQuest(prepA.id)
        tab:SelectQuest(prepA.id)
        tab:Refresh()
        AssertEqual(tab.detailMissionHeader:IsHidden(), false, "MISSION DETAILS block shown when testing prepared quest with recommendHideMapAreas=true")
        AssertTrue(tab.detailMissionText:GetText():find(RPQuest.Locale:Get("DETAIL_MAP_MARKERS_NOT_RECOMMENDED"), 1, true) ~= nil, "MISSION DETAILS shows not recommended line")
        AssertEqual(tab.detailObjHeader:GetText(), RPQuest.Locale:Get("LABEL_OBJECTIVE_HEADER"), "TASKS header shown when testing prepared quest")
        AssertEqual(tab.detailMapMarkersHeader:IsHidden(), false, "MAP MARKERS header visible when testing prepared quest")
        AssertEqual(tab.mapMarkerSearchRow:IsHidden(), false, "Search Areas row visible when testing prepared quest")
        AssertEqual(tab.mapMarkerLocationRow:IsHidden(), true, "Location row hidden when no target has captured location")
        AssertEqual(tab.mapMarkerDiscoveryRow:IsHidden(), true, "Discovery row hidden when quest has no discovery points")

        -- Verify vertical anchoring avoids overlap
        local _, _, mapHdrRelTo = tab.detailMapMarkersHeader:GetAnchor(1)
        AssertEqual(mapHdrRelTo, tab.detailObjText, "MAP MARKERS header anchored below detailObjText")
        local _, _, actRelTo = tab.btnActivate:GetAnchor(1)
        AssertEqual(actRelTo, tab.mapMarkerSearchRow, "Action buttons anchored below last visible MAP MARKERS row")

        -- Stop testing prepared quest
        repo:SetActiveQuest(nil)

        -- 3. Offered quest: MAP MARKERS hidden, MISSION DETAILS shows recommendation
        local offeredA = repo:ImportQuestFromCode(codeA, "@Master", {
            status = RPQuest.Constants.QUEST_STATUS.OFFERED,
            sourceMailId = "mail_279_a",
        })
        tab:SelectQuest(offeredA.id)
        tab:Refresh()
        AssertEqual(tab.detailMissionHeader:IsHidden(), false, "MISSION DETAILS shown on offered quest with recommendHideMapAreas=true")
        AssertTrue(tab.detailMissionText:GetText():find(RPQuest.Locale:Get("DETAIL_MAP_MARKERS_NOT_RECOMMENDED"), 1, true) ~= nil, "Offered quest shows not recommended line in MISSION DETAILS")
        AssertEqual(tab.detailMapMarkersHeader:IsHidden(), true, "MAP MARKERS hidden on offered quest")
        AssertEqual(tab.mapMarkerSearchRow:IsHidden(), true, "Search row hidden on offered quest")

        -- 4. Accepted (received) Quest A: MISSION DETAILS shown, Search row visible (Off by default), Location/Discovery hidden, Show on Map enabled
        repo:AcceptOfferedQuest(offeredA.id)
        tab:SelectQuest(offeredA.id)
        tab:Refresh()
        AssertEqual(tab.detailMissionHeader:IsHidden(), false, "MISSION DETAILS shown on received Quest A")
        AssertEqual(tab.detailMapMarkersHeader:IsHidden(), false, "MAP MARKERS shown on received Quest A")
        AssertEqual(tab.mapMarkerSearchRow:IsHidden(), false, "Search Areas row visible on received Quest A")
        AssertEqual(tab.mapMarkerLocationRow:IsHidden(), true, "Location row hidden on Quest A (no captured location)")
        AssertEqual(tab.mapMarkerDiscoveryRow:IsHidden(), true, "Discovery row hidden on Quest A (no discovery points)")
        AssertEqual(ZO_CheckButton_IsChecked(tab.mapMarkerSearchRow._chk), false, "Search Areas checkbox off by default")
        AssertEqual(tab.mapMarkerSearchRow._chk._labelText, RPQuest.Locale:Get("MAP_MARKER_STATE_OFF"), "Search Areas status label is Off by default")
        AssertEqual(tab.showOnMapKeybindButton:IsHidden(), false, "Show on Map visible even with all toggles off")
        AssertEqual(tab.showOnMapDescriptor.enabled(), true, "Show on Map enabled even with all toggles off")

        -- 5. Received Quest B (recommendHideMapAreas=false, stealthMode=disabled, WITH captured location)
        local recB = repo:ImportQuestFromCode(codeB, "@Master")
        tab:SelectQuest(recB.id)
        tab:Refresh()
        AssertEqual(tab.detailMissionHeader:IsHidden(), true, "MISSION DETAILS block completely hidden when recommendHideMapAreas=false and stealthMode=disabled")
        AssertEqual(tab.mapMarkerSearchRow:IsHidden(), false, "Search Areas row visible on Quest B")
        AssertEqual(tab.mapMarkerLocationRow:IsHidden(), false, "Location row visible when target has captured location")
        AssertEqual(ZO_CheckButton_IsChecked(tab.mapMarkerLocationRow._chk), false, "Location checkbox off by default")
        AssertEqual(tab.mapMarkerLocationRow._chk._labelText, RPQuest.Locale:Get("MAP_MARKER_STATE_OFF"), "Location status label is Off by default")

        -- Toggle showSearchAreas -> persists on recB, refreshes WorldMapArea pins, leaves showLocationAreas off
        local origRefreshPins = RPQuest.WorldMapArea.RefreshPins
        local refreshCount = 0
        RPQuest.WorldMapArea.RefreshPins = function()
            refreshCount = refreshCount + 1
        end

        ZO_CheckButton_OnClicked(tab.mapMarkerSearchRow._chk)
        AssertEqual(recB.showSearchAreas, true, "showSearchAreas persisted on Quest B")
        AssertEqual(recB.showLocationAreas, nil, "showLocationAreas remains off when showSearchAreas toggled")
        AssertEqual(tab.mapMarkerSearchRow._chk._labelText, RPQuest.Locale:Get("MAP_MARKER_STATE_SHOW"), "Search Areas status label updated to Show")
        AssertEqual(refreshCount >= 1, true, "WorldMapArea:RefreshPins called immediately on showSearchAreas toggle")
        AssertEqual(offeredA.showSearchAreas, nil, "Per-quest toggle on Quest B does not affect Quest A")

        -- Toggle showLocationAreas -> persists on recB, refreshes WorldMapArea pins
        local prevCount = refreshCount
        ZO_CheckButton_OnClicked(tab.mapMarkerLocationRow._chk)
        AssertEqual(recB.showLocationAreas, true, "showLocationAreas persisted on Quest B")
        AssertEqual(tab.mapMarkerLocationRow._chk._labelText, RPQuest.Locale:Get("MAP_MARKER_STATE_SHOW"), "Location status label updated to Show")
        AssertEqual(refreshCount > prevCount, true, "WorldMapArea:RefreshPins called immediately on showLocationAreas toggle")

        -- Reload from SavedVars -> toggles remain persisted per quest
        repo:Initialize(savedVars)
        local reloadedB = repo:GetQuestById(recB.id)
        AssertEqual(reloadedB.showSearchAreas, true, "showSearchAreas survives SavedVars reload")
        AssertEqual(reloadedB.showLocationAreas, true, "showLocationAreas survives SavedVars reload")

        RPQuest.WorldMapArea.RefreshPins = origRefreshPins
    end)

    RunTest("JournalEditorPane: Target dropdown, per-target areaSize, 3-state elimination messages, and Options recommendHideMapAreas", function()
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab:OpenCreateEditor()

        local tab = RPQuest.JournalTab
        local draft = RPQuest.QuestRepository:GetDraft()

        -- 1. Options accordion: chkHideMapArea defaults to true on new draft and toggles recommendHideMapAreas
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkHideMapArea), true, "chkHideMapArea checked by default on new draft")
        tab.chkHideMapArea:FireHandler("OnClicked")
        AssertEqual(draft.recommendHideMapAreas, false, "chkHideMapArea unchecks recommendHideMapAreas")
        tab.chkHideMapArea:FireHandler("OnClicked")
        AssertEqual(draft.recommendHideMapAreas, true, "chkHideMapArea re-checks recommendHideMapAreas")

        -- 2. Empty state: target dropdown and delete icons disabled
        AssertEqual(tab.targetComboBox:IsEnabled(), false, "targetComboBox disabled when no targets")
        AssertEqual(tab.btnRemoveTarget:IsEnabled(), false, "btnRemoveTarget disabled when no targets")
        AssertEqual(tab.btnClearTargets:IsEnabled(), false, "btnClearTargets disabled when no targets")
        AssertEqual(tab.areaSizeComboBox:IsEnabled(), false, "areaSizeComboBox disabled when no targets")
        AssertEqual(tab.targetCustomEdit._disabled, true, "targetCustomEdit disabled when no targets")

        -- 3. Capture two targets; dropdown lists both without city name
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Bandit Alpha", mapId = 32, zoneId = 381, mapName = "Daggerfall", targetX = 0.4, targetY = 0.4,
        })
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Bandit Beta", mapId = 32, zoneId = 381, mapName = "Daggerfall", targetX = 0.6, targetY = 0.6,
        })
        tab:RefreshEditorPane()
        AssertEqual(tab.targetComboBox:GetNumItems(), 2, "targetComboBox lists both captured targets")
        AssertEqual(tab.targetComboBox:GetItems()[1].name, "Bandit Alpha", "Target dropdown item omits city name")
        AssertEqual(tab.btnRemoveTarget:IsEnabled(), true, "btnRemoveTarget enabled when targets exist")
        AssertEqual(tab.btnClearTargets:IsEnabled(), true, "btnClearTargets enabled when targets exist")

        -- 4. Selecting target 1 and changing areaSizeComboBox updates only target 1 (5 tiers)
        AssertEqual(tab.areaSizeComboBox:GetNumItems(), 5, "areaSizeComboBox has 5 tiers (Tiny..Huge)")
        AssertEqual(tab.targetLocRadComboBox:GetNumItems(), 5, "targetLocRadComboBox has 5 tiers (Tiny..Huge)")
        tab.targetComboBox:SelectItemByIndex(1)
        AssertEqual(tab.selectedTargetIndex, 1, "Selecting target 1 updates selectedTargetIndex")
        tab.areaSizeComboBox:SelectItemByIndex(1) -- TINY
        AssertEqual(draft.targets[1].areaRadius, RPQuest.Constants.AREA_RADIUS.TINY, "Target 1 areaRadius updated to TINY")
        tab.areaSizeComboBox:SelectItemByIndex(5) -- HUGE
        AssertEqual(draft.targets[1].areaRadius, RPQuest.Constants.AREA_RADIUS.HUGE, "Target 1 areaRadius updated to HUGE")
        tab.areaSizeComboBox:SelectItemByIndex(2) -- SMALL
        AssertEqual(draft.targets[1].areaRadius, RPQuest.Constants.AREA_RADIUS.SMALL, "Target 1 areaRadius updated to SMALL")
        AssertEqual(draft.targets[2].areaRadius, RPQuest.Constants.AREA_RADIUS.MEDIUM, "Target 2 areaRadius remains MEDIUM")

        -- 5. Contextual elimination message EditBox: customMessage visible when locationRequired=false
        AssertEqual(tab.targetMsgDropdown, nil, "3-state targetMsgDropdown removed")
        AssertEqual(tab.targetCustomEdit._disabled, false, "targetCustomEdit enabled when target selected")
        AssertEqual(tab.targetCustomBg:IsHidden(), false, "targetCustomBg visible when locationRequired=false")
        AssertEqual(tab.targetInLocBg:IsHidden(), true, "targetInLocBg hidden when locationRequired=false")
        AssertEqual(tab.targetInLocEdit._disabled, true, "targetInLocEdit disabled while hidden")
        tab.targetCustomEdit:SetText("General kill msg")
        tab.targetCustomEdit:FireHandler("OnTextChanged")
        AssertEqual(draft.targets[1].customMessage, "General kill msg", "targetCustomEdit writes to customMessage")

        -- 6. Capture location & set Required -> switches to targetInLocEdit and preserves customMessage value
        RPQuest.QuestRepository:CaptureDraftTargetLocation(1, 381, 10000, 20000, 1500)
        tab:RefreshEditorPane()
        tab.chkTargetLocRequired:FireHandler("OnClicked")
        AssertEqual(draft.targets[1].locationRequired, true, "chkTargetLocRequired sets locationRequired=true")
        AssertEqual(tab.targetCustomBg:IsHidden(), true, "targetCustomBg hidden when locationRequired=true")
        AssertEqual(tab.targetCustomEdit._disabled, true, "targetCustomEdit disabled while hidden")
        AssertEqual(tab.targetInLocBg:IsHidden(), false, "targetInLocBg visible when locationRequired=true")
        AssertEqual(tab.targetInLocEdit._disabled, false, "targetInLocEdit enabled when locationRequired=true")
        tab.targetInLocEdit:SetText("In location msg")
        tab.targetInLocEdit:FireHandler("OnTextChanged")
        AssertEqual(draft.targets[1].customMessageInLocation, "In location msg", "targetInLocEdit writes to customMessageInLocation")
        AssertEqual(tab.targetCustomEdit:GetText(), "General kill msg", "targetCustomEdit preserves value")
        AssertEqual(tab.targetInLocEdit:GetText(), "In location msg", "targetInLocEdit preserves value")

        tab.targetCustomEdit:SetText("Outside or fallback msg")
        tab.targetCustomEdit:FireHandler("OnTextChanged")
        AssertEqual(draft.targets[1].customMessage, "Outside or fallback msg", "targetCustomEdit updates customMessage with locationRequired=true")

        -- 7. Delete selected target via btnRemoveTarget, then delete all via btnClearTargets
        tab.btnRemoveTarget:GetHandler("OnClicked")()
        AssertEqual(#draft.targets, 1, "btnRemoveTarget deletes only selected target")
        AssertEqual(draft.targets[1].name, "Bandit Beta", "Remaining target is Bandit Beta")
        tab.btnClearTargets:GetHandler("OnClicked")()
        AssertEqual(#draft.targets, 0, "btnClearTargets deletes all targets")
    end)

    RunTest("Editor and detail UI controls have non-clipping widths and non-overlapping layout", function()
        local tab = RPQuest.JournalTab
        tab:OpenCreateEditor()

        local lastW = tab.lblLastNpc:GetWidth()
        AssertTrue(lastW >= 500 and lastW <= 510, "lblLastNpc has full available width")

        AssertEqual(tab.btnDlgPrev, nil, "Legacy btnDlgPrev removed")
        AssertEqual(tab.btnDlgNext, nil, "Legacy btnDlgNext removed")
        AssertEqual(tab.lblDlgIndex, nil, "Legacy lblDlgIndex removed")
        AssertEqual(tab.btnDlgRemove, nil, "Legacy btnDlgRemove removed")
        AssertEqual(tab.lblSelectedNpc, nil, "Legacy lblSelectedNpc removed")
        AssertEqual(tab.lblCapturedDialogues, nil, "Legacy lblCapturedDialogues removed")

        AssertEqual(tab.btnAddLastNpc:GetWidth(), 115, "btnAddLastNpc is compact 115px button")
        AssertTrue(tab.dialogueDropdown:GetWidth() >= 350, "dialogueDropdown is ~352px wide")
        AssertEqual(tab.btnClearDialogues:GetWidth(), 28, "btnClearDialogues is 28x28 icon")
        AssertTrue(tab.dialogueStepDropdown:GetWidth() >= 385, "dialogueStepDropdown is ~390px wide")
        AssertEqual(tab.btnAddDialogueStep:GetWidth(), 76, "btnAddDialogueStep is 76px text button")
        AssertEqual(tab.btnRemoveDialogue:GetWidth(), 28, "btnRemoveDialogue is 28x28 icon")

        local dlgRow = {
            tab.btnAddLastNpc,
            tab.dialogueDropdown,
            tab.btnClearDialogues,
        }
        local dlgPrevRight = -1
        for i, ctrl in ipairs(dlgRow) do
            local _, _, _, _, x = ctrl:GetAnchor(1)
            AssertTrue(x >= dlgPrevRight + 1, "Dialogue row 1 control " .. i .. " does not overlap previous")
            dlgPrevRight = x + ctrl:GetWidth()
        end
        AssertTrue(dlgPrevRight <= 510, "Dialogue row 1 fits within 510px container")

        local stepRow = {
            tab.dialogueStepDropdown,
            tab.btnAddDialogueStep,
            tab.btnRemoveDialogue,
        }
        local stepPrevRight = -1
        for i, ctrl in ipairs(stepRow) do
            local _, _, _, _, x = ctrl:GetAnchor(1)
            AssertTrue(x >= stepPrevRight + 1, "Dialogue step row control " .. i .. " does not overlap previous")
            stepPrevRight = x + ctrl:GetWidth()
        end
        AssertTrue(stepPrevRight <= 510, "Dialogue step row fits within 510px container")

        local dialogueSec = tab.editorSectionsByKey and tab.editorSectionsByKey["dialogue"]
        AssertTrue(dialogueSec ~= nil and dialogueSec.bodyHeight >= 264, "dialogue section bodyHeight accommodates dialogue controls")

        AssertEqual(tab.stealthDropdown:GetWidth(), 510, "stealthDropdown widened to 510px")
        AssertEqual(tab.mapMarkerSearchRow:GetWidth(), 495, "mapMarkerSearchRow has 495px width")
        AssertEqual(tab.mapMarkerLocationRow:GetWidth(), 495, "mapMarkerLocationRow has 495px width")
        AssertEqual(tab.mapMarkerDiscoveryRow:GetWidth(), 495, "mapMarkerDiscoveryRow has 495px width")

        local discRow = {
            tab.btnCaptureDiscovery,
            tab.discoveryDropdown,
            tab.btnRemoveDiscovery,
            tab.btnClearDiscoveries,
        }
        AssertEqual(tab.btnDiscPrev, nil, "Legacy btnDiscPrev removed")
        AssertEqual(tab.btnDiscNext, nil, "Legacy btnDiscNext removed")
        AssertEqual(tab.lblDiscIndex, nil, "Legacy lblDiscIndex removed")
        AssertEqual(tab.btnDiscRemove, nil, "Legacy btnDiscRemove removed")
        AssertEqual(tab.lblCapturedDiscoveries, nil, "Redundant lblCapturedDiscoveries removed")
        AssertEqual(tab.btnCaptureDiscovery:GetWidth(), 28, "btnCaptureDiscovery is 28x28 icon")
        AssertEqual(tab.btnRemoveDiscovery:GetWidth(), 28, "btnRemoveDiscovery is 28x28 icon")
        AssertEqual(tab.btnClearDiscoveries:GetWidth(), 28, "btnClearDiscoveries is 28x28 icon")
        AssertTrue(tab.discoveryDropdown:GetWidth() >= 400, "discoveryDropdown widened to ~404px")
        local discSec = tab.editorSectionsByKey and tab.editorSectionsByKey["discovery"]
        AssertTrue(discSec ~= nil and discSec.bodyHeight == 48, "discovery section collapses when no points exist")
        local prevRight = -1
        for i, ctrl in ipairs(discRow) do
            local _, _, _, _, x = ctrl:GetAnchor(1)
            local w = ctrl:GetWidth()
            AssertTrue(x > prevRight, string.format("Discovery row control %d does not overlap previous control", i))
            prevRight = x + w
            AssertTrue(prevRight <= 510, string.format("Discovery row control %d fits within 510px", i))
        end
    end)

    RunTest("JournalEditorPane: 6-line multiline editor textareas use shared height without overlap", function()
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab:OpenCreateEditor()

        local tab = RPQuest.JournalTab
        local expectedHeight = RPQuest.JournalWidgets.MULTILINE_EDIT_HEIGHT
        AssertEqual(expectedHeight, 140, "Shared MULTILINE_EDIT_HEIGHT is 140px")
        AssertEqual(tab.discoveryMsgBg:GetHeight(), 30, "discoveryMsgBg height is single-line 30px")
        AssertEqual(tab.dlgResponseBg:GetHeight(), expectedHeight, "dlgResponseBg height is 140px")
        AssertEqual(tab.dlgVampireAltTextBg:GetHeight(), expectedHeight, "dlgVampireAltTextBg height is 140px")
        AssertEqual(tab.discParchmentBodyBg:GetHeight(), expectedHeight, "discParchmentBodyBg height is 140px")
        AssertEqual(tab.dlgParchmentBodyBg:GetHeight(), expectedHeight, "dlgParchmentBodyBg height is 140px")

        local _, _, _, _, _, respY = tab.dlgResponseBg:GetAnchor(1)
        local _, _, _, _, _, annLabelY = tab.lblDlgAnnouncement:GetAnchor(1)
        AssertTrue(annLabelY >= respY + expectedHeight + 8, "lblDlgAnnouncement placed below expanded dlgResponseBg")

        local _, _, _, _, _, annY = tab.dlgAnnouncementBg:GetAnchor(1)
        AssertTrue(tab.dlgMainBodyContainer:GetHeight() >= annY + tab.dlgAnnouncementBg:GetHeight(), "dlgMainBodyContainer fits expanded response and announcement")

        RPQuest.QuestRepository:AddDraftDiscoveryPoint({ zoneId = 381, worldX = 100, worldY = 0, worldZ = 200, mapId = 32, x = 0.2, y = 0.2, radius = 800, message = "First Spot" })
        tab:RefreshEditorPane()
        local _, _, _, _, _, discMsgY = tab.discoveryMsgBg:GetAnchor(1)
        AssertTrue(tab.editorSectionsByKey["discovery"].bodyHeight >= discMsgY + tab.discoveryMsgBg:GetHeight() + 30, "discovery section fits single-line discoveryMsgBg and accordion header")

        tab.btnDlgVampireAccordion:GetHandler("OnClicked")()
        local _, _, _, _, _, vampY = tab.dlgVampireAltTextBg:GetAnchor(1)
        AssertTrue(tab.dlgVampireBodyContainer:GetHeight() >= vampY + expectedHeight, "dlgVampireBodyContainer fits expanded dlgVampireAltTextBg")
    end)

    RunTest("JournalEditorPane: 6 tabs order, Details + Rules layout, dividers, and section badges", function()
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        RPQuest.JournalTab:Initialize()
        RPQuest.JournalTab:OpenCreateEditor()

        local tab = RPQuest.JournalTab
        local expectedOrder = { "general", "target", "discovery", "dialogue", "flow", "rules" }
        AssertEqual(#tab.editorSections, #expectedOrder, "Editor has 6 tabs")
        for i, expectedKey in ipairs(expectedOrder) do
            AssertEqual(tab.editorSections[i].key, expectedKey, string.format("Editor tab %d is %s", i, expectedKey))
            AssertTrue(tab.editorTabButtons[expectedKey] ~= nil, string.format("Tab button exists for %s", expectedKey))
        end

        local generalSec = tab.editorSectionsByKey["general"]
        local rulesSec = tab.editorSectionsByKey["rules"]
        AssertTrue(generalSec ~= nil and generalSec.bodyHeight >= 456, "general section bodyHeight accommodates details, completion message, and parchment toggle")
        AssertTrue(rulesSec ~= nil and rulesSec.bodyHeight >= 130, "rules section bodyHeight accommodates stealth, hide map, and co-op")
        AssertTrue(tab.baseDivider1 ~= nil, "baseDivider1 created in general")
        AssertTrue(tab.optionsDivider1 ~= nil, "optionsDivider1 created in rules")
        AssertTrue(tab.optionsDivider2 ~= nil, "optionsDivider2 created in general")

        local _, _, _, _, _, stealthY = tab.stealthDropdown:GetAnchor(1)
        local stealthBottom = stealthY + tab.stealthDropdown:GetHeight()
        local _, _, _, _, _, div1Y = tab.optionsDivider1:GetAnchor(1)
        local _, _, _, _, _, chkHideY = tab.hideMapAreaRow:GetAnchor(1)

        AssertTrue(div1Y > stealthBottom, "optionsDivider1 sits below stealthDropdown without overlap")
        AssertTrue(chkHideY > div1Y + tab.optionsDivider1:GetHeight(), "hideMapAreaRow sits below optionsDivider1")
        AssertTrue(chkHideY + 24 <= rulesSec.bodyHeight, "hideMapAreaRow fits within rulesSec.bodyHeight")

        local _, _, _, _, _, descY = tab.descBg:GetAnchor(1)
        local descBottom = descY + tab.descBg:GetHeight()
        local _, _, _, _, _, baseDivY = tab.baseDivider1:GetAnchor(1)
        local _, _, _, _, _, recipLblY = tab.lblInputRecipient:GetAnchor(1)
        AssertTrue(baseDivY > descBottom, "baseDivider1 sits below descBg without overlap")
        AssertTrue(recipLblY > baseDivY + tab.baseDivider1:GetHeight(), "lblInputRecipient sits below baseDivider1")

        local _, _, _, _, _, iconY = tab.questIconDropdown:GetAnchor(1)
        local iconBottom = iconY + tab.questIconDropdown:GetHeight()
        local _, _, _, _, _, div2Y = tab.optionsDivider2:GetAnchor(1)
        local _, _, _, _, _, compY = tab.completionBg:GetAnchor(1)
        local compBottom = compY + tab.completionBg:GetHeight()
        local _, _, _, _, _, chkParchY = tab.parchmentEnabledRow:GetAnchor(1)

        AssertTrue(div2Y > iconBottom, "optionsDivider2 sits below questIconDropdown without overlap")
        AssertTrue(compY > div2Y + tab.optionsDivider2:GetHeight(), "completionBg sits below optionsDivider2")
        AssertTrue(chkParchY > compBottom, "parchmentEnabledRow sits below completionBg")
        AssertTrue(chkParchY + 24 <= generalSec.bodyHeight, "parchmentEnabledRow fits within generalSec.bodyHeight")

        local function HasRulesBadge()
            tab:SelectEditorTab("rules")
            return tab.editorTabButtons.rules:GetText():find("%[%*%]") ~= nil
        end

        local function HasGeneralBadge()
            tab:SelectEditorTab("general")
            return tab.editorTabButtons.general:GetText():find("%[%*%]") ~= nil
        end

        AssertEqual(HasRulesBadge(), false, "Default Rules tab has no [*] badge")
        AssertEqual(HasGeneralBadge(), false, "Default Details tab has no [*] badge")

        RPQuest.QuestRepository:UpdateDraftFields({ recommendHideMapAreas = false })
        tab:RefreshEditorPane()
        AssertEqual(HasRulesBadge(), false, "Rules tab never shows [*] badge")
        AssertEqual(HasGeneralBadge(), false, "Details tab stays clean when only Rules changed")

        RPQuest.QuestRepository:UpdateDraftFields({ recommendHideMapAreas = true, stealthMode = "optional" })
        tab:RefreshEditorPane()
        AssertEqual(HasRulesBadge(), false, "Rules tab never shows [*] badge even when stealthMode is non-disabled")

        RPQuest.QuestRepository:UpdateDraftFields({ stealthMode = "disabled", completionMessage = "Well done!" })
        tab:RefreshEditorPane()
        AssertEqual(HasRulesBadge(), false, "Rules tab has no [*] badge")
        AssertEqual(HasGeneralBadge(), false, "Details tab never shows [*] badge even when completionMessage is non-empty")

        RPQuest.QuestRepository:UpdateDraftFields({ completionMessage = "" })
        tab:RefreshEditorPane()
        AssertEqual(HasGeneralBadge(), false, "Details tab has no [*] badge")
    end)

    RunTest("Issue #293: Detail header padding, MISSION DETAILS vs TASKS, stealth & map markers in Master view", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local repo = RPQuest.QuestRepository
        repo:Initialize(nil)
        local tab = RPQuest.JournalTab
        tab:Initialize()

        -- 1. Header vertical spacing/padding & multi-line status scroll height
        local _, _, _, _, _, statusY = tab.detailStatus:GetAnchor(1)
        local _, _, _, _, _, fromY = tab.detailFrom:GetAnchor(1)
        local _, _, _, _, _, toY = tab.detailTo:GetAnchor(1)
        local _, _, _, _, _, locY = tab.detailLocation:GetAnchor(1)
        local _, _, _, _, _, descY = tab.detailDescBody:GetAnchor(1)
        AssertTrue(statusY >= 8, "detailStatus has >= 8px top padding")
        AssertTrue(fromY >= 6, "detailFrom has >= 6px top padding")
        AssertTrue(toY >= 6, "detailTo has >= 6px top padding")
        AssertTrue(locY >= 10, "detailLocation has >= 10px top padding")
        AssertTrue(descY >= 12, "detailDescBody has >= 12px top padding")

        local prevScrollChild = tab.detailScrollChild
        local scrollH = 0
        tab.detailScrollChild = {
            SetDimensions = function(_, _, h) scrollH = h end,
            GetHeight = function() return scrollH end,
        }

        local qSingle = repo:BuildQuestRecord(101, "Single Status", "Desc", {
            { name = "Bandit", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2, stealthMode = "disabled", recommendHideMapAreas = true }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        table.insert(repo.savedVars.quests, qSingle)
        repo._questById[101] = qSingle
        tab:SelectQuest(101)
        tab:Refresh()
        local singleScrollH = tab.detailScrollChild:GetHeight()

        local qMulti = repo:BuildQuestRecord(102, "Multi Status", "Desc", {
            { name = "Bandit", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2, stealthMode = "disabled", recommendHideMapAreas = false }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        qMulti.needsMigration = true
        qMulti.migrationReason = "Line 2 reason\nLine 3 reason"
        table.insert(repo.savedVars.quests, qMulti)
        repo._questById[102] = qMulti
        tab:SelectQuest(102)
        tab:Refresh()
        local multiScrollH = tab.detailScrollChild:GetHeight()
        AssertTrue(multiScrollH > singleScrollH, "detailScrollChild height expands for multi-line status")
        tab.detailScrollChild = prevScrollChild

        -- 2. Master MISSION DETAILS vs Player TASKS + Stealth & Map marker lines
        tab:SelectQuest(101)
        tab:Refresh()
        AssertEqual(tab.detailObjHeader:GetText(), RPQuest.Locale:Get("LABEL_MISSION_DETAILS_HEADER"), "Master quest uses MISSION DETAILS header")
        local masterText101 = tab.detailObjText:GetText()
        AssertTrue(masterText101:find(RPQuest.Locale:Get("MASTER_STEALTH_DISABLED"), 1, true) ~= nil, "Master draft with disabled stealth shows Stealth: Disabled")
        AssertTrue(masterText101:find("Recommend hiding", 1, true) ~= nil, "Master quest with recommendHideMapAreas=true shows Recommend hiding")
        AssertEqual(tab.detailMissionHeader:IsHidden(), true, "Player MISSION DETAILS header hidden on Master quest")

        -- Draft with Optional & Required stealth + recommendHideMapAreas=false
        local qOptDraft = repo:BuildQuestRecord(103, "Opt Draft", "Desc", {
            { name = "Guard", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2, stealthMode = "optional", recommendHideMapAreas = false }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        table.insert(repo.savedVars.quests, qOptDraft)
        repo._questById[103] = qOptDraft
        tab:SelectQuest(103)
        tab:Refresh()
        local optDraftText = tab.detailObjText:GetText()
        AssertTrue(optDraftText:find(RPQuest.Locale:Get("MASTER_STEALTH_OPTIONAL"), 1, true) ~= nil, "Master draft with optional stealth shows configured Optional wording")
        AssertTrue(optDraftText:find("Show recommended", 1, true) ~= nil, "Master quest with recommendHideMapAreas=false shows Show recommended")

        local qReqDraft = repo:BuildQuestRecord(104, "Req Draft", "Desc", {
            { name = "Guard", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2, stealthMode = "required", recommendHideMapAreas = true }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        table.insert(repo.savedVars.quests, qReqDraft)
        repo._questById[104] = qReqDraft
        tab:SelectQuest(104)
        tab:Refresh()
        AssertTrue(tab.detailObjText:GetText():find(RPQuest.Locale:Get("MASTER_STEALTH_REQUIRED"), 1, true) ~= nil, "Master draft with required stealth shows configured Required wording")

        -- 3. Testing a Master quest switches to player view (MISSION DETAILS + TASKS) without Master-only summary lines
        repo:SetActiveQuest(103)
        qOptDraft.wasDetected = true
        tab:SelectQuest(103)
        tab:Refresh()
        AssertEqual(tab.detailMissionHeader:IsHidden(), false, "Testing Master quest shows MISSION DETAILS block")
        AssertTrue(tab.detailMissionText:GetText():find(RPQuest.Locale:Get("STEALTH_STATUS_OPTIONAL_DETECTED"), 1, true) ~= nil, "Testing Master quest preserves live detection status in MISSION DETAILS")
        AssertEqual(tab.detailObjHeader:GetText(), RPQuest.Locale:Get("LABEL_OBJECTIVE_HEADER"), "Testing Master quest uses TASKS header")
        repo:SetActiveQuest(nil)

        -- Sent + Failed Master quest preserves reported detection status
        qReqDraft.lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.SENT
        qReqDraft.resolution = "failed"
        qReqDraft.lastResult = {
            senderDisplayName = "@Player",
            wasDetected = true,
        }
        tab:SelectQuest(104)
        tab:Refresh()
        AssertTrue(tab.detailObjText:GetText():find(RPQuest.Locale:Get("STEALTH_STATUS_REQUIRED_FAILED"), 1, true) ~= nil, "Sent+Failed Master quest preserves reported detection status")

        -- 4. Player (received) quest uses TASKS header and shows map markers line inside MISSION DETAILS when recommendHideMapAreas=true
        local qRec = repo:BuildQuestRecord(105, "Received Quest", "Desc", {
            { name = "Guard", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2, stealthMode = "disabled", recommendHideMapAreas = true }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        table.insert(repo.savedVars.quests, qRec)
        repo._questById[105] = qRec
        tab:SelectQuest(105)
        tab:Refresh()
        AssertEqual(tab.detailObjHeader:GetText(), RPQuest.Locale:Get("LABEL_OBJECTIVE_HEADER"), "Received quest keeps TASKS header")
        AssertEqual(tab.detailMissionHeader:IsHidden(), false, "Received quest shows MISSION DETAILS block")
        AssertTrue(tab.detailMissionText:GetText():find(RPQuest.Locale:Get("DETAIL_MAP_MARKERS_NOT_RECOMMENDED"), 1, true) ~= nil, "Received quest shows not recommended inside MISSION DETAILS")
        AssertEqual(tab.detailObjText:GetText():find("Recommend hiding", 1, true), nil, "Received quest does not show Master map recommendation line")
    end)

    RunTest("Discovery area dropdown, required message indicator, and Save/Test/Send blocking (#294)", function()
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenCreateEditor()

        AssertEqual(RPQuest.JournalWidgets.FormatSelected, nil, "Dead code JournalWidgets.FormatSelected removed")
        AssertEqual(tab.btnDiscRadSmall, nil, "Legacy btnDiscRadSmall removed")
        AssertTrue(tab.discRadComboBox ~= nil, "discRadComboBox exists")
        AssertTrue(tab.lblDiscoveryMsg ~= nil, "lblDiscoveryMsg exists")
        AssertEqual(tab.lblDiscoveryMsg:GetText(), RPQuest.Locale:Get("LABEL_DISCOVERY_MSG"), "Default discovery label shown when 0 points")

        -- 1. Empty state: discovery inputs, dropdown, and icons are disabled (0.45 alpha for icons)
        AssertEqual(tab.discoveryMsgEdit._disabled, true, "discoveryMsgEdit is disabled when 0 discovery points exist")
        AssertEqual(tab.discRadComboBox:IsEnabled(), false, "discRadComboBox is disabled when 0 discovery points exist")
        AssertEqual(tab.discoveryComboBox:IsEnabled(), false, "discoveryComboBox is disabled when 0 discovery points exist")
        AssertEqual(tab.discoveryComboBox:GetSelectedItem(), RPQuest.Locale:Get("DISCOVERY_NOT_CAPTURED"), "discoveryComboBox shows empty placeholder")
        AssertEqual(tab.btnRemoveDiscovery:IsHidden(), false, "btnRemoveDiscovery stays visible when 0 points exist")
        AssertEqual(tab.btnClearDiscoveries:IsHidden(), false, "btnClearDiscoveries stays visible when 0 points exist")
        AssertEqual(tab.btnRemoveDiscovery:GetAlpha(), 0.45, "btnRemoveDiscovery is dimmed (0.45 alpha) when 0 points exist")
        AssertEqual(tab.btnClearDiscoveries:GetAlpha(), 0.45, "btnClearDiscoveries is dimmed (0.45 alpha) when 0 points exist")

        -- 2. Capture discovery point without message -> no DEFAULT_DISCOVERY_MSG, warning state active, controls enabled
        mockState.zoneId = 381
        mockState.worldX = 1000
        mockState.worldZ = 2000
        local _, count = RPQuest.TargetCapture:CaptureDiscoveryPoint("")
        AssertEqual(count, 1, "Discovery point captured without auto-fill")
        tab.selectedDiscoveryIndex = 1
        tab:RefreshEditorPane()

        AssertEqual(tab.discoveryMsgEdit._disabled, false, "discoveryMsgEdit is enabled once >= 1 discovery point exists")
        AssertEqual(tab.discRadComboBox:IsEnabled(), true, "discRadComboBox is enabled once >= 1 discovery point exists")
        AssertEqual(tab.discoveryComboBox:IsEnabled(), true, "discoveryComboBox is enabled once >= 1 discovery point exists")
        AssertEqual(tab.btnRemoveDiscovery:GetAlpha(), 1, "btnRemoveDiscovery is full alpha when >= 1 point exists")
        AssertEqual(tab.btnClearDiscoveries:GetAlpha(), 1, "btnClearDiscoveries is full alpha when >= 1 point exists")

        local draft = repo:GetDraft()
        AssertEqual(draft.discoveries[1].message, "", "Discovery point message stays empty without generic fallback")
        AssertEqual(tab.discoveryMsgEdit._hasWarning, true, "discoveryMsgEdit marks warning state when message is empty")
        AssertEqual(tab.lblDiscoveryMsg:GetText(), RPQuest.Locale:Get("LABEL_DISCOVERY_MSG_MISSING"), "Label highlights missing required message")
        tab:SelectEditorTab("discovery")
        local discHeaderText = tab.editorTabButtons.discovery:GetText()
        AssertTrue(discHeaderText:find("[1/10 !]", 1, true) ~= nil, "Discovery tab badge shows [1/10 !] alert")

        -- Changing discRadComboBox with selected point updates point radius (5 tiers)
        AssertEqual(tab.discRadComboBox:GetNumItems(), 5, "discRadComboBox has 5 tiers (Tiny..Huge)")
        tab.discRadComboBox:SelectItemByIndex(1)
        AssertEqual(draft.discoveries[1].radius, RPQuest.Constants.DISCOVERY_RADIUS.TINY, "discRadComboBox updates selected discovery point radius to Tiny")
        tab.discRadComboBox:SelectItemByIndex(5)
        AssertEqual(draft.discoveries[1].radius, RPQuest.Constants.DISCOVERY_RADIUS.HUGE, "discRadComboBox updates selected discovery point radius to Huge")
        tab.discRadComboBox:SelectItemByIndex(2)
        AssertEqual(draft.discoveries[1].radius, RPQuest.Constants.DISCOVERY_RADIUS.SMALL, "discRadComboBox updates selected discovery point radius to Small")
        tab.discRadComboBox:SelectItemByIndex(4)
        AssertEqual(draft.discoveries[1].radius, RPQuest.Constants.DISCOVERY_RADIUS.LARGE, "discRadComboBox updates selected discovery point radius to Large")
        tab.discRadComboBox:SelectItemByIndex(3)
        AssertEqual(draft.discoveries[1].radius, RPQuest.Constants.DISCOVERY_RADIUS.MEDIUM, "discRadComboBox updates selected discovery point radius to Medium")

        -- 3. Save Draft, Test Quest, and Send Quest are blocked while discovery message is empty/whitespace
        tab.discoveryMsgEdit:SetText("   ")
        tab.discoveryMsgEdit:FireHandler("OnTextChanged")
        local saved, saveErr = repo:SaveDraft("Discovery Quest", "Desc")
        AssertEqual(saved, nil, "SaveDraft blocked when discovery message is whitespace-only")
        AssertEqual(saveErr, RPQuest.Locale:Get("ERR_DISCOVERY_MISSING_MSG"), "SaveDraft returns ERR_DISCOVERY_MISSING_MSG")

        -- Save via OnSaveDraftClicked also alerts and does not clear inputs
        mockState.csaMessages = {}
        tab:OnSaveDraftClicked()
        AssertEqual(repo:GetDraft().discoveries[1] ~= nil, true, "OnSaveDraftClicked keeps draft open when blocked")

        -- Test Quest & Send Quest blocked on a prepared quest with empty discovery message
        local qid = draft.editingQuestId
        local prep = repo:GetQuestById(qid)
        prep.discoveries = { { zoneId = 381, worldX = 1000, worldZ = 2000, radius = 1500, message = "  ", discovered = false } }
        local activated, testErrKey = repo:SetActiveQuest(qid)
        AssertEqual(activated, false, "SetActiveQuest blocked when discovery message is empty")
        AssertEqual(testErrKey, "ERR_DISCOVERY_MISSING_MSG", "SetActiveQuest returns ERR_DISCOVERY_MISSING_MSG")
        local resetOk, resetErrKey = repo:ResetQuest(qid)
        AssertEqual(resetOk, false, "ResetQuest(activate) blocked when discovery message is empty")
        AssertEqual(resetErrKey, "ERR_DISCOVERY_MISSING_MSG", "ResetQuest returns ERR_DISCOVERY_MISSING_MSG")

        RPQuest.MailTransport._isSending = false
        local sentOk, sendErrKey = RPQuest.MailTransport:SendQuestToRecipients(prep, "@GuildMate", "")
        AssertEqual(sentOk, false, "SendQuestToRecipients blocked when discovery message is empty")
        AssertEqual(sendErrKey, "ERR_DISCOVERY_MISSING_MSG", "SendQuestToRecipients returns ERR_DISCOVERY_MISSING_MSG")

        -- 4. Fill in valid discovery message -> clears warning and allows Save, Test, and Send
        tab.discoveryMsgEdit:SetText("You spot fresh footprints in the mud.")
        tab.discoveryMsgEdit:FireHandler("OnTextChanged")
        AssertEqual(tab.discoveryMsgEdit._hasWarning, false, "discoveryMsgEdit clears warning when message is filled")
        AssertEqual(tab.lblDiscoveryMsg:GetText(), RPQuest.Locale:Get("LABEL_DISCOVERY_MSG_REQUIRED"), "Label shows required-ok state")
        tab:SelectEditorTab("discovery")
        local discHeaderOk = tab.editorTabButtons.discovery:GetText()
        AssertTrue(discHeaderOk:find("[1/10]", 1, true) ~= nil and discHeaderOk:find("!", 1, true) == nil, "Discovery tab badge clears alert")

        tab.recipientEdit:SetText("@GuildMate")
        tab.recipientEdit:FireHandler("OnTextChanged")
        local savedOk, savedOkErr = repo:SaveDraft("Discovery Quest", "Desc")
        AssertTrue(savedOk ~= nil and savedOkErr == nil, "SaveDraft succeeds with valid discovery message")
        local testOk = repo:ResetQuest(savedOk.id)
        AssertEqual(testOk, true, "ResetQuest/Test Quest succeeds with valid discovery message")
        repo:SetActiveQuest(nil)
    end)

    RunTest("Discovery dropdown formatting, selection, 1-click remove and clear (#296)", function()
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenCreateEditor()

        mockState.zoneId = 381
        mockState.worldX = 1000
        mockState.worldZ = 2000
        RPQuest.TargetCapture:CaptureDiscoveryPoint("Welcome to RPQuest! This is a very long discovery message.")
        mockState.worldX = 1500
        RPQuest.TargetCapture:CaptureDiscoveryPoint("Short clue")
        tab:RefreshEditorPane()

        local items = tab.discoveryComboBox:GetItems()
        AssertEqual(#items, 2, "discoveryComboBox lists both discovery points")
        AssertTrue(items[1].name:find("^#1 %- Welcome to RPQuest!") ~= nil, "First item uses #<index> - <truncated> format")
        AssertTrue(items[1].name:find("%.%.%.$") ~= nil, "Long discovery message is truncated with ellipsis")
        AssertEqual(items[2].name, "#2 - Short clue", "Second item shows full short message")

        -- Select #1 via dropdown
        tab.discoveryComboBox:SelectItemByIndex(1)
        AssertEqual(tab.selectedDiscoveryIndex, 1, "Selecting dropdown item 1 updates selectedDiscoveryIndex")
        AssertEqual(tab.discoveryMsgEdit:GetText(), "Welcome to RPQuest! This is a very long discovery message.", "Selecting #1 syncs discoveryMsgEdit")

        -- 1-click remove selected (#1)
        tab.btnRemoveDiscovery:FireHandler("OnClicked")
        local draft = repo:GetDraft()
        AssertEqual(#(draft.discoveries or {}), 1, "btnRemoveDiscovery removes selected point on 1 click")
        AssertEqual(draft.discoveries[1].message, "Short clue", "Remaining discovery point is the second one")

        -- 1-click clear all
        tab.btnClearDiscoveries:FireHandler("OnClicked")
        AssertEqual(#(repo:GetDraft().discoveries or {}), 0, "btnClearDiscoveries clears all points on 1 click")
        AssertEqual(tab.discoveryMsgEdit._disabled, true, "discoveryMsgEdit returns to disabled empty state after clear")
        AssertEqual(tab.discRadComboBox:IsEnabled(), false, "discRadComboBox returns to disabled empty state after clear")
        AssertEqual(tab.btnRemoveDiscovery:GetAlpha(), 0.45, "btnRemoveDiscovery returns to 0.45 alpha after clear")
        AssertEqual(tab.btnClearDiscoveries:GetAlpha(), 0.45, "btnClearDiscoveries returns to 0.45 alpha after clear")
    end)

    RunTest("Issue #298 & #307: JournalDetailPane MAP MARKERS Discovery row visibility, state, and persistence", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local savedVars = RPQuest.QuestRepository:GetDefaults()
        local repo = RPQuest.QuestRepository
        repo:Initialize(savedVars)
        local tab = RPQuest.JournalTab
        tab:Initialize()

        -- 1. Received quest WITHOUT discovery points -> Discovery row hidden, Search Areas row visible
        repo:ResetDraft()
        repo:SetDraftCapturedTarget({
            targetName = "Bandit",
            mapId = 45,
            zoneId = 104,
            targetX = 0.4,
            targetY = 0.4,
            areaRadius = 0.07,
        })
        local prepNoDisc = repo:SaveDraft("No Discovery", "Fight only.")
        local codeNoDisc = RPQuest.ShareCodec:EncodeQuest(prepNoDisc)
        local recNoDisc = repo:ImportQuestFromCode(codeNoDisc)
        tab:SelectQuest(recNoDisc.id)
        tab:Refresh()

        AssertEqual(tab.detailMapMarkersHeader:IsHidden(), false, "MAP MARKERS header visible when Search Areas applies")
        AssertEqual(tab.mapMarkerSearchRow:IsHidden(), false, "Search Areas row visible")
        AssertEqual(tab.mapMarkerDiscoveryRow:IsHidden(), true, "Discovery row hidden when quest has no discoveries")

        -- 2. Received quest WITH discovery points -> Discovery row visible, off by default, toggles & persists
        repo:ResetDraft()
        repo:UpdateDraftFields({ mapId = 45, zoneId = 104 })
        repo:AddDraftDiscoveryPoint({
            zoneId = 104,
            worldX = 25000,
            worldY = 0,
            worldZ = 25000,
            mapId = 45,
            x = 0.25,
            y = 0.25,
            radius = 1500,
            message = "Hidden note.",
        })
        local prepWithDisc = repo:SaveDraft("With Discovery", "Explore.")
        local codeWithDisc = RPQuest.ShareCodec:EncodeQuest(prepWithDisc)
        local recWithDisc = repo:ImportQuestFromCode(codeWithDisc)
        tab:SelectQuest(recWithDisc.id)
        tab:Refresh()

        AssertEqual(tab.mapMarkerSearchRow:IsHidden(), true, "Search Areas row hidden when discovery-only quest has no search area")
        AssertEqual(tab.mapMarkerLocationRow:IsHidden(), true, "Location row hidden when discovery-only quest has no target location")
        AssertEqual(tab.mapMarkerDiscoveryRow:IsHidden(), false, "Discovery row visible when quest has discoveries")
        AssertEqual(ZO_CheckButton_IsChecked(tab.mapMarkerDiscoveryRow._chk), false, "Discovery checkbox off by default")
        AssertEqual(tab.mapMarkerDiscoveryRow._chk._labelText, RPQuest.Locale:Get("MAP_MARKER_STATE_OFF"), "Discovery status label is Off by default")

        local origRefreshPins = RPQuest.WorldMapArea.RefreshPins
        local refreshCount = 0
        RPQuest.WorldMapArea.RefreshPins = function()
            refreshCount = refreshCount + 1
        end

        ZO_CheckButton_OnClicked(tab.mapMarkerDiscoveryRow._chk)
        AssertEqual(recWithDisc.showDiscoveryAreas, true, "showDiscoveryAreas persisted on quest")
        AssertEqual(tab.mapMarkerDiscoveryRow._chk._labelText, RPQuest.Locale:Get("MAP_MARKER_STATE_SHOW"), "Discovery status label updated to Show")
        AssertEqual(refreshCount >= 1, true, "WorldMapArea:RefreshPins called on discovery toggle")

        repo:Initialize(savedVars)
        local reloaded = repo:GetQuestById(recWithDisc.id)
        AssertEqual(reloaded.showDiscoveryAreas, true, "showDiscoveryAreas survives SavedVars reload")

        RPQuest.WorldMapArea.RefreshPins = origRefreshPins
    end)

    RunTest("Issue #307: multiline textarea scrollbars, mouse wheel, and empty MAP MARKERS hiding", function()
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenCreateEditor()

        -- Multiline fields have vertical scrollbars hidden when no overflow and shown on overflow
        for _, edit in ipairs({ tab.descEdit, tab.dlgResponseEdit }) do
            AssertTrue(edit._scrollbar ~= nil, "Multiline edit has vertical scrollbar")
            AssertEqual(edit._scrollbar:IsHidden(), true, "Scrollbar hidden when content does not overflow")
            edit._scrollExtents = 3
            edit:FireHandler("OnTextChanged")
            AssertEqual(edit._scrollbar:IsHidden(), false, "Scrollbar shown when content overflows")
            edit:FireHandler("OnMouseWheel", -1, 0, 0, false)
            AssertEqual(edit:GetTopLineIndex(), 2, "Mouse wheel down scrolls multiline editbox")
            edit._scrollExtents = 0
            edit:FireHandler("OnTextChanged")
            AssertEqual(edit._scrollbar:IsHidden(), true, "Scrollbar hides again when overflow clears")
        end

        -- Quest with no search area, no location, no discoveries hides MAP MARKERS block completely
        local bareQuest = repo:BuildQuestRecord(307, "Bare", "Desc", {
            { name = "Guard", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2, stealthMode = "disabled", recommendHideMapAreas = false }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        table.insert(repo.savedVars.quests, bareQuest)
        repo._questById[307] = bareQuest
        tab:SelectQuest(307)
        tab:Refresh()
        AssertEqual(tab.detailMissionHeader:IsHidden(), true, "MISSION DETAILS hidden when both stealth and map rec are absent")
        AssertEqual(tab.detailMapMarkersHeader:IsHidden(), true, "MAP MARKERS block hidden when no marker rows apply")
    end)

    RunTest("Issue #309: asynchronous questJournal reopen from map preserves RPQuest tab over Rumors fallback", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(nil)
        local tab = RPQuest.JournalTab
        tab:Initialize()

        local qj = QUEST_JOURNAL_KEYBOARD
        local origOnShowing = qj.OnShowing
        local origSelectFragment = qj.tabs.SelectFragment
        local origSceneShow = SCENE_MANAGER.Show
        local origIsShowing = SCENE_MANAGER.IsShowing

        local selectedFragments = {}
        local isJournalShowing = false

        -- Simulate native ZO_QuestJournal_Keyboard:OnShowing() selecting Rumors when mode ~= QUESTS (1)
        -- and overwriting qj.mode = 2 (RUMORS) before RPQuest's ZO_PostHook runs.
        qj.OnShowing = function(self)
            if self.mode == 1 then
                self.tabs:SelectFragment("Quests")
            else
                self.mode = 2
                self.tabs:SelectFragment("Rumors")
            end
        end
        tab.isInitialized = false
        tab.isTabAdded = false
        tab:Initialize()

        qj.tabs.SelectFragment = function(self, name)
            table.insert(selectedFragments, name)
            return origSelectFragment(self, name)
        end

        SCENE_MANAGER.IsShowing = function(_, name)
            if name == "questJournal" then
                return isJournalShowing
            end
            return origIsShowing(SCENE_MANAGER, name)
        end
        -- Simulate async transition from worldMap: questJournal is not showing yet when Show() returns
        SCENE_MANAGER.Show = function(_, name)
            if name == "questJournal" then
                isJournalShowing = false
            else
                return origSceneShow(SCENE_MANAGER, name)
            end
        end

        -- 1. Open RPQuest tab asynchronously (e.g. from worldMap): OnShowing runs later
        tab:OpenTab()
        AssertEqual(#selectedFragments, 0, "SelectFragment deferred during async transition")

        isJournalShowing = true
        qj:OnShowing()
        AssertEqual(qj.mode, RPQuest.Constants.UI.TAB_DESCRIPTOR, "qj.mode restored to RPQuest tab descriptor after OnShowing")
        AssertEqual(selectedFragments[#selectedFragments], tab.tabCategoryName, "RPQuest tab selected on first try instead of Rumors")

        -- 2. Native Quests and Rumors tabs remain unaffected when opening outside RPQuest
        selectedFragments = {}
        qj:SetMode(1)
        qj:OnShowing()
        AssertEqual(qj.mode, 1, "Native Quests mode preserved")
        AssertEqual(selectedFragments[#selectedFragments], "Quests", "Native Quests fragment selected")

        selectedFragments = {}
        qj:SetMode(2)
        qj:OnShowing()
        AssertEqual(qj.mode, 2, "Native Rumors mode preserved")
        AssertEqual(selectedFragments[#selectedFragments], "Rumors", "Native Rumors fragment selected")

        qj.OnShowing = origOnShowing
        qj.tabs.SelectFragment = origSelectFragment
        SCENE_MANAGER.Show = origSceneShow
        SCENE_MANAGER.IsShowing = origIsShowing
    end)

    RunTest("All 3 radius selectors expose 5 localized tiers across all 7 languages and preserve legacy ShareCodec radii", function()
        local locales = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        local keys = { "BTN_RADIUS_TINY", "BTN_RADIUS_SMALL", "BTN_RADIUS_MEDIUM", "BTN_RADIUS_LARGE", "BTN_RADIUS_HUGE" }
        for _, lang in ipairs(locales) do
            RPQuest.Locale:Initialize(lang)
            for _, key in ipairs(keys) do
                local val = RPQuest.Locale:Get(key)
                AssertTrue(type(val) == "string" and val ~= "" and val ~= key, string.format("Locale %s defines %s", lang, key))
            end
        end
        RPQuest.Locale:Initialize("en")

        local tab = RPQuest.JournalTab
        AssertEqual(tab.areaSizeComboBox:GetNumItems(), 5, "Target Search Area selector has 5 tiers")
        AssertEqual(tab.targetLocRadComboBox:GetNumItems(), 5, "Target Location selector has 5 tiers")
        AssertEqual(tab.discRadComboBox:GetNumItems(), 5, "Discovery Point selector has 5 tiers")

        -- Legacy radii (0.125, 0.195, 1500, 3000) round-trip cleanly through ShareCodec without migration
        local legacyQuest = {
            id = "legacy-radius-test",
            title = "Legacy Radii",
            description = "Desc",
            mapId = 32,
            zoneId = 381,
            mapName = "Daggerfall",
            targetX = 0.5,
            targetY = 0.5,
            areaCenterX = 0.5,
            areaCenterY = 0.5,
            areaRadius = 0.125,
            targets = {
                { name = "Bandit", requiredCount = 1, areaCenterX = 0.5, areaCenterY = 0.5, areaRadius = 0.195, zoneId = 381, worldX = 10000, worldZ = 20000, radius = 3000 },
            },
            discoveries = {
                { zoneId = 381, worldX = 12000, worldY = 0, worldZ = 22000, mapId = 32, x = 0.4, y = 0.4, radius = 1500, message = "Legacy spot" },
            },
        }
        local encoded = RPQuest.ShareCodec:EncodeQuest(legacyQuest)
        AssertTrue(type(encoded) == "string" and encoded ~= "", "Legacy quest encodes via ShareCodec")
        local decoded = RPQuest.ShareCodec:DecodeQuest(encoded)
        AssertTrue(decoded ~= nil, "Legacy quest decodes via ShareCodec")
        AssertTrue(math.abs(decoded.targets[1].areaRadius - 0.195) < 0.001, "Legacy target areaRadius 0.195 preserved")
        AssertEqual(decoded.targets[1].radius, 3000, "Legacy target location radius 3000 preserved")
        AssertEqual(decoded.discoveries[1].radius, 1500, "Legacy discovery radius 1500 preserved")
    end)

    RunTest("Issue #319: [J] always opens vanilla Quests tab while RPQuest keybind and map-return preserve RPQuest", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize(nil)
        local tab = RPQuest.JournalTab
        tab:Initialize()

        local qj = QUEST_JOURNAL_KEYBOARD
        local origOnShowing = qj.OnShowing
        local origOnHiding = qj.OnHiding
        local origSelectFragment = qj.tabs.SelectFragment
        local origSceneShow = SCENE_MANAGER.Show
        local origIsShowing = SCENE_MANAGER.IsShowing

        local selectedFragments = {}
        local isJournalShowing = false

        qj.OnShowing = function(self)
            if self.mode == ZO_QUEST_JOURNAL_MODE.QUESTS then
                self.tabs:SelectFragment("Quests")
            else
                self.mode = ZO_QUEST_JOURNAL_MODE.RUMORS
                self.tabs:SelectFragment("Rumors")
            end
        end
        qj.OnHiding = function(self)
            isJournalShowing = false
        end
        tab.isInitialized = false
        tab.isTabAdded = false
        tab:Initialize()

        qj.tabs.SelectFragment = function(self, name)
            table.insert(selectedFragments, name)
            return origSelectFragment(self, name)
        end

        SCENE_MANAGER.IsShowing = function(_, name)
            if name == "questJournal" then
                return isJournalShowing
            end
            return origIsShowing(SCENE_MANAGER, name)
        end
        SCENE_MANAGER.Show = function(_, name)
            if name == "questJournal" then
                isJournalShowing = true
                qj:OnShowing()
            else
                return origSceneShow(SCENE_MANAGER, name)
            end
        end

        -- 1. Open via RPQuest keybind -> opens RPQuest tab
        selectedFragments = {}
        RPQuest:OnToggleJournalKeybind()
        AssertEqual(qj.mode, RPQuest.Constants.UI.TAB_DESCRIPTOR, "RPQuest keybind sets RPQuest mode")
        AssertEqual(selectedFragments[#selectedFragments], tab.tabCategoryName, "RPQuest keybind selects RPQuest tab")

        -- 2. Close journal (OnHiding) and press [J] -> opens vanilla Quests tab
        qj:OnHiding()
        AssertEqual(qj.mode, ZO_QUEST_JOURNAL_MODE.QUESTS, "OnHiding resets RPQuest mode to vanilla Quests")
        selectedFragments = {}
        SCENE_MANAGER:Show("questJournal")
        AssertEqual(qj.mode, ZO_QUEST_JOURNAL_MODE.QUESTS, "Pressing [J] keeps vanilla Quests mode")
        AssertEqual(selectedFragments[#selectedFragments], "Quests", "Pressing [J] selects vanilla Quests tab")

        -- 3. Even if qj.mode remained tabDescriptor without OnHiding, [J] still resets to vanilla Quests
        qj:SetMode(RPQuest.Constants.UI.TAB_DESCRIPTOR)
        selectedFragments = {}
        SCENE_MANAGER:Show("questJournal")
        AssertEqual(qj.mode, ZO_QUEST_JOURNAL_MODE.QUESTS, "[J] resets dangling RPQuest mode to vanilla Quests")
        AssertEqual(selectedFragments[#selectedFragments], "Quests", "[J] opens vanilla Quests tab instead of RPQuest")

        -- 4. Async return from Show on Map (OpenTab while questJournal is not yet showing) preserves RPQuest tab
        SCENE_MANAGER.Show = function(_, name)
            if name == "questJournal" then
                isJournalShowing = false
            else
                return origSceneShow(SCENE_MANAGER, name)
            end
        end
        selectedFragments = {}
        isJournalShowing = false
        tab:OpenTab()
        AssertEqual(#selectedFragments, 0, "Async map-return defers SelectFragment until OnShowing")
        isJournalShowing = true
        qj:OnShowing()
        AssertEqual(qj.mode, RPQuest.Constants.UI.TAB_DESCRIPTOR, "Async map-return preserves RPQuest mode")
        AssertEqual(selectedFragments[#selectedFragments], tab.tabCategoryName, "Async map-return selects RPQuest tab")

        -- 5. Closing after map-return and pressing [J] again opens vanilla Quests
        qj:OnHiding()
        selectedFragments = {}
        isJournalShowing = true
        qj:OnShowing()
        AssertEqual(qj.mode, ZO_QUEST_JOURNAL_MODE.QUESTS, "Subsequent [J] after map-return opens vanilla Quests")
        AssertEqual(selectedFragments[#selectedFragments], "Quests", "Subsequent [J] selects Quests fragment")

        qj.OnShowing = origOnShowing
        qj.OnHiding = origOnHiding
        qj.tabs.SelectFragment = origSelectFragment
        SCENE_MANAGER.Show = origSceneShow
        SCENE_MANAGER.IsShowing = origIsShowing
    end)

    RunTest("Issue #330: RPQuest tab is added rightmost after Quests and Rumors on first OnShowing", function()
        RPQuest.QuestRepository:Initialize(nil)
        local tab = RPQuest.JournalTab
        local qj = QUEST_JOURNAL_KEYBOARD
        local origInitializedTabs = qj.initializedTabs
        local origOnShowing = qj.OnShowing
        local origAdd = qj.tabs.Add
        local wasPanelHidden = tab.panel and tab.panel:IsHidden()

        local addedOrder = {}
        qj.initializedTabs = false
        qj.OnShowing = function(self)
            if not self.initializedTabs then
                self.tabs:Add("Quests", {}, { categoryName = "Quests" })
                self.tabs:Add("Rumors", {}, { categoryName = "Rumors" })
                self.initializedTabs = true
            end
        end
        qj.tabs.Add = function(self, name, fragments, tabData, keybindStripDescriptor)
            table.insert(addedOrder, name)
            return origAdd(self, name, fragments, tabData, keybindStripDescriptor)
        end

        tab.isInitialized = false
        tab.isTabAdded = false
        tab:Initialize()

        AssertEqual(#addedOrder, 0, "RPQuest tab is not added before QuestJournal initializes its native tabs")

        qj:OnShowing()
        AssertEqual(#addedOrder, 3, "All 3 tabs added on first OnShowing")
        AssertEqual(addedOrder[1], "Quests", "First tab is Quests")
        AssertEqual(addedOrder[2], "Rumors", "Second tab is Rumors")
        AssertEqual(addedOrder[3], tab.tabCategoryName, "Third (rightmost) tab is RPQuest")

        -- Subsequent OnShowing calls do not duplicate the RPQuest tab
        qj:OnShowing()
        AssertEqual(#addedOrder, 3, "RPQuest tab is not duplicated on subsequent OnShowing calls")

        qj.initializedTabs = origInitializedTabs
        qj.OnShowing = origOnShowing
        qj.tabs.Add = origAdd
        if tab.panel and wasPanelHidden ~= nil then
            tab.panel:SetHidden(wasPanelHidden)
        end
    end)

    RunTest("Issue #53: Journal editor selects quest icon and list/detail display it", function()
        RPQuest.QuestRepository:Initialize(nil)
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        tab:Initialize()

        AssertTrue(tab.questIconComboBox ~= nil, "questIconComboBox exists in editor")
        local items = tab.questIconComboBox:GetItems()
        AssertEqual(#items, 4, "questIconComboBox has None + 3 catalog icons")

        tab:OpenCreateEditor()
        local draft = repo:GetDraft()
        AssertTrue(draft ~= nil and draft.editingQuestId ~= nil, "Create editor opened draft")

        -- Select 'search' icon via combo box callback
        local searchItem
        for _, item in ipairs(items) do
            if item.questIconId == "search" then
                searchItem = item
                break
            end
        end
        AssertTrue(searchItem ~= nil, "Search icon item exists in combo box")
        searchItem.callback()
        AssertEqual(repo:GetDraft().icon, "search", "Selecting search in combo box updates draft icon")

        table.insert(repo:GetDraft().targets, { name = "Spy", requiredCount = 1, areaCenterX = 0.5, areaCenterY = 0.5, areaRadius = 0.039 })
        local saved = RPQuest.QuestDraftStore:CommitDraftChanges(repo)
        AssertTrue(saved ~= nil, "Draft committed with icon")
        AssertEqual(saved.icon, "search", "Saved quest has search icon")

        tab:SelectQuest(saved.id)
        AssertTrue(tab.detailIcon ~= nil and not tab.detailIcon:IsHidden(), "detailIcon is visible for quest with icon")
        AssertEqual(tab.detailIcon._texture, "/esoui/art/miscellaneous/gamepad/gp_icon_search_64.dds", "detailIcon shows search texture")

        -- Verify list row includes icon texture markup
        local foundRowWithIcon = false
        for _, sec in pairs(tab.accordionSections or {}) do
            for _, rowBtn in ipairs(sec.rowPool or {}) do
                if not rowBtn:IsHidden() and rowBtn._questId == saved.id then
                    local rowText = rowBtn._titleLabel and rowBtn._titleLabel:GetText() or rowBtn:GetText()
                    if rowText and rowText:find("/esoui/art/miscellaneous/gamepad/gp_icon_search_64.dds", 1, true) then
                        foundRowWithIcon = true
                    end
                end
            end
        end
        AssertTrue(foundRowWithIcon, "Quest list row displays assigned icon texture")

        -- Verify quest without icon hides detailIcon
        table.insert(repo:GetDraft().targets, { name = "Target", requiredCount = 1, areaCenterX = 0.5, areaCenterY = 0.5, areaRadius = 0.039 })
        local noIconQuest = repo:SaveDraft("No Icon", "Desc")
        tab:SelectQuest(noIconQuest.id)
        AssertTrue(tab.detailIcon:IsHidden(), "detailIcon is hidden for quest without icon")
    end)

    RunTest("JournalWidgets: multiline textarea scrollbar is inset inside backdrop border", function()
        local parent = WINDOW_MANAGER:CreateControl("RPQ_TestScrollParent", nil, CT_CONTROL)
        local bg, edit = RPQuest.JournalWidgets.CreateEditBoxWithBackdrop(
            "RPQ_TestMultiEdit", parent, 300, 120, 500, true
        )
        AssertTrue(edit._scrollbar ~= nil, "Multiline editbox creates vertical scrollbar")
        AssertEqual(edit._scrollbar:GetNumAnchors(), 2, "Scrollbar has top and bottom right anchors")

        local ok1, p1, rel1, rp1, x1, y1 = edit._scrollbar:GetAnchor(1)
        AssertTrue(ok1, "First anchor exists")
        AssertEqual(p1, TOPRIGHT, "Top anchor point is TOPRIGHT")
        AssertEqual(rel1, bg, "Top anchor relativeTo is backdrop")
        AssertEqual(rp1, TOPRIGHT, "Top anchor relativePoint is TOPRIGHT")
        AssertEqual(x1, -4, "Top anchor offsetX is -4")
        AssertEqual(y1, 20, "Top anchor offsetY is 20 (4px padding + 16px Up arrow)")

        local ok2, p2, rel2, rp2, x2, y2 = edit._scrollbar:GetAnchor(2)
        AssertTrue(ok2, "Second anchor exists")
        AssertEqual(p2, BOTTOMRIGHT, "Bottom anchor point is BOTTOMRIGHT")
        AssertEqual(rel2, bg, "Bottom anchor relativeTo is backdrop")
        AssertEqual(rp2, BOTTOMRIGHT, "Bottom anchor relativePoint is BOTTOMRIGHT")
        AssertEqual(x2, -4, "Bottom anchor offsetX is -4")
        AssertEqual(y2, -20, "Bottom anchor offsetY is -20 (-4px padding - 16px Down arrow)")

        local _, singleEdit = RPQuest.JournalWidgets.CreateEditBoxWithBackdrop(
            "RPQ_TestSingleEdit", parent, 300, 32, 100, false
        )
        AssertEqual(singleEdit._scrollbar, nil, "Single-line editbox does not create scrollbar")
    end)

    RunTest("Issue #336: JournalTab anchors quest row status tag on right and truncates long titles", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local roles = RPQuest.Constants.QUEST_ROLE
        local longTitle = string.rep("A", 80)
        local repo = RPQuest.QuestRepository
        repo:Initialize({
            quests = {
                { id = 301, title = longTitle, description = "D", role = roles.RECEIVED, completed = false },
                { id = 302, title = longTitle, description = "D", role = roles.RECEIVED, completed = false, resolution = "failed" },
                { id = 303, title = longTitle, description = "D", role = roles.PREPARED, sentTo = "@A", completed = false },
                { id = 304, title = longTitle, description = "D", role = roles.PREPARED, sentTo = "@B", completed = false, resolution = "accepted" },
                { id = 305, title = longTitle, description = "D", role = roles.PREPARED, sentTo = "@C", completed = false, resolution = "completed" },
                { id = 306, title = longTitle, description = "D", role = roles.PREPARED, sentTo = "@D", completed = false, resolution = "rejected" },
                { id = 307, title = longTitle, description = "D", role = roles.PREPARED, sentTo = "@E", completed = false, resolution = "failed" },
                { id = 308, title = longTitle, description = "D", role = roles.PREPARED, completed = false },
            },
        })
        RPQuest.JournalTab:Initialize()
        local tab = RPQuest.JournalTab
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.PLAY, true)
        tab.panel:SetHidden(false)
        tab:Refresh()

        local function FindRow(sectionKey, questId)
            local sec = tab.accordionSections[sectionKey]
            for _, rowBtn in ipairs(sec.rowPool or {}) do
                if not rowBtn:IsHidden() and rowBtn._questId == questId then
                    return rowBtn
                end
            end
            return nil
        end

        -- Row without suffix (normal mission 301 & preparing draft 308) uses full LIST_WIDTH
        local normalRow = FindRow("missions", 301)
        AssertTrue(normalRow ~= nil, "Mission row 301 rendered")
        AssertTrue(normalRow._statusLabel:IsHidden(), "Status label hidden when row has no suffix")
        AssertEqual(normalRow._statusLabel:GetText(), "", "Status label text cleared when hidden")
        AssertEqual(normalRow._titleLabel:GetMaxLineCount(), 1, "Title label limited to 1 line")
        AssertEqual(normalRow._titleLabel:GetWrapMode(), TEXT_WRAP_MODE_ELLIPSIS, "Title label uses ellipsis wrap mode")
        AssertEqual(normalRow._titleLabel:GetHorizontalAlignment(), TEXT_ALIGN_LEFT, "Title label left-aligned")
        AssertEqual(normalRow._titleLabel:GetVerticalAlignment(), TEXT_ALIGN_CENTER, "Title label vertically centered")
        local okT2, pt2, relT2, rpT2, xT2 = normalRow._titleLabel:GetAnchor(2)
        AssertTrue(okT2, "Title label has right anchor")
        AssertEqual(pt2, BOTTOMRIGHT, "Title right anchor point is BOTTOMRIGHT")
        AssertEqual(relT2, normalRow, "Title without suffix anchors to rowBtn")
        AssertEqual(rpT2, BOTTOMRIGHT, "Title without suffix anchors to rowBtn BOTTOMRIGHT")
        AssertEqual(xT2, 0, "Title without suffix has 0 right offset")

        -- Mission with [Failed] suffix (302)
        local failedMissionRow = FindRow("missions", 302)
        AssertTrue(failedMissionRow ~= nil, "Failed mission row 302 rendered")
        AssertEqual(failedMissionRow._statusLabel:IsHidden(), false, "Status label visible for failed mission")
        AssertEqual(failedMissionRow._statusLabel:GetHorizontalAlignment(), TEXT_ALIGN_RIGHT, "Status label right-aligned")
        AssertEqual(failedMissionRow._statusLabel:GetMaxLineCount(), 1, "Status label limited to 1 line")
        AssertTrue(failedMissionRow._statusLabel:GetText():find("[Failed]", 1, true) ~= nil, "Failed mission status label shows [Failed]")
        AssertEqual(failedMissionRow._statusLabel:GetText():sub(1, 1) ~= " ", true, "Status label trims leading whitespace")
        AssertEqual(failedMissionRow._titleLabel:GetText():find("[Failed]", 1, true), nil, "Title label does not include status suffix")
        local okF2, pf2, relF2, rpF2, xF2 = failedMissionRow._titleLabel:GetAnchor(2)
        AssertTrue(okF2, "Failed mission title has right anchor")
        AssertEqual(pf2, BOTTOMRIGHT, "Title right anchor is BOTTOMRIGHT")
        AssertEqual(relF2, failedMissionRow._statusLabel, "Title right-anchors to statusLabel")
        AssertEqual(rpF2, BOTTOMLEFT, "Title anchors to statusLabel BOTTOMLEFT")
        AssertEqual(xF2, -6, "Title has -6px gap before statusLabel")

        -- Sent rows: [Sent], [Accepted], [Completed], [Rejected], [Failed]
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.MASTER)
        local expectedTags = {
            [303] = "[Sent]",
            [304] = "[Accepted]",
            [305] = "[Completed]",
            [306] = "[Rejected]",
            [307] = "[Failed]",
        }
        for qid, tag in pairs(expectedTags) do
            local row = FindRow("sent", qid)
            AssertTrue(row ~= nil, "Sent row " .. qid .. " rendered")
            AssertEqual(row._statusLabel:IsHidden(), false, "Status label visible for " .. tag)
            AssertTrue(row._statusLabel:GetText():find(tag, 1, true) ~= nil, "Status label renders " .. tag)
            AssertTrue(row._titleLabel:GetText():find(longTitle, 1, true) ~= nil, "Title label retains 80-char title for " .. tag)
            AssertEqual(row._titleLabel:GetText():find(tag, 1, true), nil, "Title label excludes " .. tag)
        end

        -- Switching pooled row from suffixed to unsuffixed hides status label and restores full width
        local draftRow = FindRow("preparing", 308)
        AssertTrue(draftRow ~= nil, "Preparing row 308 rendered")
        AssertTrue(draftRow._statusLabel:IsHidden(), "Preparing row hides status label")
    end)

    RunTest("JournalWidgets.RegisterTabChain navigates forward, backward, wraps around, skips hidden/disabled, and scrolls", function()
        local parent = WINDOW_MANAGER:CreateControl("TestTabChainParent", GuiRoot, CT_CONTROL)
        local scroll = WINDOW_MANAGER:CreateControl("TestTabChainScroll", parent, CT_SCROLL)
        local bg1, e1 = RPQuest.JournalWidgets.CreateEditBoxWithBackdrop("TestTabE1", parent, 100, 24, 50, false)
        local _, e2Hidden = RPQuest.JournalWidgets.CreateEditBoxWithBackdrop("TestTabE2Hidden", parent, 100, 24, 50, false)
        local bg3, e3Disabled = RPQuest.JournalWidgets.CreateEditBoxWithBackdrop("TestTabE3Disabled", parent, 100, 24, 50, false)
        local bg4, e4 = RPQuest.JournalWidgets.CreateEditBoxWithBackdrop("TestTabE4", parent, 100, 24, 50, true)

        e2Hidden:SetHidden(true)
        RPQuest.JournalWidgets.SetEditBoxEnabled(bg3, e3Disabled, false)

        mockState.shiftKeyDown = false
        mockState.scrollCalls = {}
        mockState.scrollInViewFn = function() return false end

        RPQuest.JournalWidgets.RegisterTabChain({ e1, e2Hidden, e3Disabled, e4 }, scroll)

        -- Forward Tab from e1 skips hidden e2 and disabled e3, focuses e4 and scrolls its backdrop into view
        e1._focused = true
        e1:FireHandler("OnTab")
        AssertTrue(e4._focused == true, "Tab from e1 focuses e4 (skipping hidden and disabled)")
        AssertEqual(#mockState.scrollCalls, 1, "Scroll helper invoked when target is not in view")
        AssertEqual(mockState.scrollCalls[1].scrollContainer, scroll, "Scroll helper receives scrollContainer")
        AssertEqual(mockState.scrollCalls[1].control, bg4, "Scroll helper receives target backdrop")
        AssertEqual(mockState.scrollCalls[1].scrollInstantly, false, "Scroll helper passes scrollInstantly = false")

        -- Forward Tab from e4 wraps around to e1; when already in view, scroll helper is not invoked
        mockState.scrollInViewFn = function() return true end
        e1._focused = false
        e4:FireHandler("OnTab")
        AssertTrue(e1._focused == true, "Tab from last wraps around to first")
        AssertEqual(#mockState.scrollCalls, 1, "Scroll helper not invoked when target is already in view")

        -- Backward Shift+Tab from e1 wraps around to e4 (skipping disabled e3 and hidden e2)
        mockState.shiftKeyDown = true
        e4._focused = false
        e1:FireHandler("OnTab")
        AssertTrue(e4._focused == true, "Shift+Tab from first wraps around to last focusable")

        -- Backward Shift+Tab from e4 skips e3 and e2 and lands on e1
        e1._focused = false
        e4:FireHandler("OnTab")
        AssertTrue(e1._focused == true, "Shift+Tab from e4 focuses e1")

        mockState.shiftKeyDown = false
        mockState.scrollInViewFn = nil
        mockState.scrollCalls = {}
        bg1:SetHidden(true)
    end)

    RunTest("EditorPane and MailSendPane wire Tab / Shift+Tab navigation across visible enabled fields", function()
        RPQuest.QuestRepository:Initialize({})
        RPQuest.JournalTab:OpenTab()
        RPQuest.JournalTab:OpenCreateEditor()

        local tab = RPQuest.JournalTab
        mockState.shiftKeyDown = false
        mockState.scrollCalls = {}
        mockState.scrollInViewFn = function() return false end

        -- In default create editor, header section is open (titleEdit, descEdit, recipientEdit, recipientCharEdit)
        -- while other accordion sections are collapsed (IsHidden() == true via parent body)
        tab.titleEdit._focused = true
        tab.descEdit._focused = false
        tab.titleEdit:FireHandler("OnTab")
        AssertTrue(tab.descEdit._focused == true, "Editor Tab moves from titleEdit to descEdit")
        AssertEqual(#mockState.scrollCalls, 1, "Editor Tab scrolls editorScroll when target is out of view")
        AssertEqual(mockState.scrollCalls[1].scrollContainer, tab.editorScroll, "Editor Tab scrolls tab.editorScroll")

        tab.recipientEdit._focused = false
        tab.descEdit:FireHandler("OnTab")
        AssertTrue(tab.recipientEdit._focused == true, "Editor Tab moves from descEdit to recipientEdit")

        tab.recipientCharEdit._focused = false
        tab.recipientEdit:FireHandler("OnTab")
        AssertTrue(tab.recipientCharEdit._focused == true, "Editor Tab moves from recipientEdit to recipientCharEdit")

        -- Tab from recipientCharEdit advances to completionEdit, then wraps back to titleEdit
        tab.completionEdit._focused = false
        tab.recipientCharEdit:FireHandler("OnTab")
        AssertTrue(tab.completionEdit._focused == true, "Editor Tab moves from recipientCharEdit to completionEdit")

        tab.titleEdit._focused = false
        tab.completionEdit:FireHandler("OnTab")
        AssertTrue(tab.titleEdit._focused == true, "Editor Tab skips collapsed accordion fields and wraps to titleEdit")

        -- Shift+Tab from titleEdit wraps back to completionEdit
        mockState.shiftKeyDown = true
        tab.completionEdit._focused = false
        tab.titleEdit:FireHandler("OnTab")
        AssertTrue(tab.completionEdit._focused == true, "Editor Shift+Tab wraps from titleEdit to completionEdit")

        -- MailSendPane Tab / Shift+Tab between mailRecEdit and mailRoleEdit without scroll
        tab.editorPane:SetHidden(true)
        tab.mailSendPane:SetHidden(false)
        mockState.shiftKeyDown = false
        mockState.scrollCalls = {}
        tab.mailRecEdit._focused = true
        tab.mailRoleEdit._focused = false
        tab.mailRecEdit:FireHandler("OnTab")
        AssertTrue(tab.mailRoleEdit._focused == true, "MailSend Tab moves from mailRecEdit to mailRoleEdit")
        AssertEqual(#mockState.scrollCalls, 0, "MailSend Tab does not invoke scroll helper")

        mockState.shiftKeyDown = true
        tab.mailRecEdit._focused = false
        tab.mailRoleEdit:FireHandler("OnTab")
        AssertTrue(tab.mailRecEdit._focused == true, "MailSend Shift+Tab moves from mailRoleEdit to mailRecEdit")

        mockState.shiftKeyDown = false
        mockState.scrollInViewFn = nil
        mockState.scrollCalls = {}
    end)

    RunTest("JournalTab exposes autoOpenJournalOnReceive toggle in leftCol footer across all views (Issue #363)", function()
        local prevSetting = RPQuest.QuestRepository:GetSetting("autoOpenJournalOnReceive")
        RPQuest.QuestRepository:SetSetting("autoOpenJournalOnReceive", false)
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.viewMode = tab.VIEW_MODE.DETAIL
        tab.selectedQuestId = nil
        tab:Refresh()

        AssertTrue(tab.detailSettingsHeader == nil, "detailSettingsHeader removed from JournalDetailPane")
        AssertTrue(tab.chkAutoOpenJournalOnReceive ~= nil, "chkAutoOpenJournalOnReceive exists")
        local _, leftBottomPoint, leftBottomRelTo, _, _, leftBottomY = tab.leftCol:GetAnchor(2)
        AssertEqual(leftBottomPoint, BOTTOMLEFT, "leftCol bottom anchors to BOTTOMLEFT")
        AssertTrue(leftBottomRelTo == tab.panel, "leftCol bottom anchors to panel")
        AssertTrue(leftBottomY < 0, "leftCol bottom aligns with panel bottom margin")
        local _, chkPoint, chkRelTo, chkRelPoint, _, chkOffsetY = tab.autoOpenRow:GetAnchor(1)
        AssertEqual(chkPoint, BOTTOMLEFT, "autoOpenRow anchors BOTTOMLEFT")
        AssertTrue(chkRelTo == tab.leftCol, "autoOpenRow anchors to leftCol")
        AssertEqual(chkRelPoint, BOTTOMLEFT, "autoOpenRow anchors to leftCol BOTTOMLEFT")
        AssertTrue(chkOffsetY < 0, "autoOpenRow sits at bottom of leftCol")
        local _, scrollBottomPoint, scrollBottomRelTo, _, _, scrollBottomY = tab.listScroll:GetAnchor(2)
        AssertEqual(scrollBottomPoint, BOTTOMRIGHT, "listScroll bottom anchors BOTTOMRIGHT")
        AssertTrue(scrollBottomRelTo == tab.leftCol, "listScroll bottom anchors to leftCol")
        AssertTrue(scrollBottomY < chkOffsetY - 20, "listScroll ends above chkAutoOpenJournalOnReceive without overlap")
        AssertEqual(tab.chkAutoOpenJournalOnReceive:IsHidden(), false, "Auto-open checkbox visible in empty detail pane")
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkAutoOpenJournalOnReceive), false, "Checkbox reflects disabled autoOpenJournalOnReceive setting")

        -- Toggle checkbox ON and verify SavedVars setting updates
        ZO_CheckButton_OnClicked(tab.chkAutoOpenJournalOnReceive)
        AssertEqual(RPQuest.QuestRepository:GetSetting("autoOpenJournalOnReceive"), true, "Toggling checkbox enables autoOpenJournalOnReceive")

        -- Create a quest and select it; checkbox remains visible and synced
        local q = RPQuest.QuestRepository:CreateNewPreparedDraft()
        tab:SelectQuest(q.id)
        AssertEqual(tab.chkAutoOpenJournalOnReceive:IsHidden(), false, "Auto-open checkbox visible when quest selected")
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkAutoOpenJournalOnReceive), true, "Checkbox remains checked when quest selected")

        -- Visible in editor and mail send views too
        tab.viewMode = tab.VIEW_MODE.EDITOR
        tab:Refresh()
        AssertEqual(tab.chkAutoOpenJournalOnReceive:IsHidden(), false, "Auto-open checkbox visible in editor view")
        tab.viewMode = tab.VIEW_MODE.MAIL_SEND
        tab:Refresh()
        AssertEqual(tab.chkAutoOpenJournalOnReceive:IsHidden(), false, "Auto-open checkbox visible in mail send view")

        tab.viewMode = tab.VIEW_MODE.DETAIL
        RPQuest.QuestRepository:SetSetting("autoOpenJournalOnReceive", prevSetting)
        tab:Refresh()
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkAutoOpenJournalOnReceive), prevSetting == true, "Refresh syncs checkbox back to SavedVars")
    end)

    RunTest("JournalDetailPane displays completionMessage only when completed and non-empty (Issue #341)", function()
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.viewMode = tab.VIEW_MODE.DETAIL

        local prevScrollChild = tab.detailScrollChild
        local scrollH = 0
        tab.detailScrollChild = {
            SetDimensions = function(_, _, h) scrollH = h end,
            GetHeight = function() return scrollH end,
        }

        -- 1. Received quest: non-completed (pending/offered then available) hides section even if completionMessage is set
        local code = RPQuest.ShareCodec:EncodeQuest({
            id = "rx_comp_341",
            title = "Completion Detail Test",
            description = "Test desc",
            completionMessage = "  You have returned safely.\nReport to the guildmaster!  ",
            targets = { { name = "Bandit", requiredCount = 1, currentCount = 0 } },
        })
        local rxQuest = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Master", { pendingOffer = true })
        local rxId = rxQuest.id
        tab:SelectQuest(rxId)
        AssertEqual(tab.detailCompletionHeader:IsHidden(), true, "Completion header hidden when received quest is pending")
        AssertEqual(tab.detailCompletionText:IsHidden(), true, "Completion text hidden when received quest is pending")

        RPQuest.QuestRepository:AcceptOfferedQuest(rxId)
        tab:Refresh()
        AssertEqual(tab.detailCompletionHeader:IsHidden(), true, "Completion header hidden when received quest is available")
        AssertEqual(tab.detailCompletionText:IsHidden(), true, "Completion text hidden when received quest is available")
        AssertEqual(tab.detailCompletionText:GetText(), "", "Completion text cleared when hidden")
        local baselineScrollH = tab.detailScrollChild:GetHeight()

        -- 2. Received quest: failed hides section
        rxQuest = RPQuest.QuestRepository:GetQuestById(rxId)
        rxQuest.failed = true
        rxQuest.resolution = "failed"
        tab:Refresh()
        AssertEqual(tab.detailCompletionHeader:IsHidden(), true, "Completion header hidden when quest is failed")
        AssertEqual(tab.detailCompletionText:IsHidden(), true, "Completion text hidden when quest is failed")

        -- 3. Received quest: completed with non-empty message shows trimmed text, grows height & chains settings anchor
        rxQuest.failed = false
        rxQuest.completed = true
        rxQuest.resolution = "completed"
        tab:Refresh()
        AssertEqual(tab.detailCompletionHeader:IsHidden(), false, "Completion header visible when received quest is completed")
        AssertEqual(tab.detailCompletionText:IsHidden(), false, "Completion text visible when received quest is completed")
        AssertEqual(
            tab.detailCompletionText:GetText(),
            "You have returned safely.\nReport to the guildmaster!",
            "Completion text is trimmed before display"
        )
        local _, compH = tab.detailCompletionText:GetDimensions()
        AssertTrue(compH >= 48, "Completion text height expands dynamically for multi-line message")
        local completedScrollH = tab.detailScrollChild:GetHeight()
        AssertTrue(completedScrollH > baselineScrollH, "detailScrollChild height increases when completion section is shown")
        local _, _, mapRelTo = tab.detailMapMarkersHeader:GetAnchor(1)
        AssertTrue(mapRelTo == tab.detailCompletionText, "Downstream map markers header anchors below completion text")

        -- 4. Received quest: completed with whitespace-only completionMessage hides section
        rxQuest.completionMessage = "   \n\t  "
        tab:Refresh()
        AssertEqual(tab.detailCompletionHeader:IsHidden(), true, "Completion header hidden for whitespace-only completionMessage")
        AssertEqual(tab.detailCompletionText:IsHidden(), true, "Completion text hidden for whitespace-only completionMessage")

        -- 5. Sender view (SENT quest): hidden when resolution == "sent", visible when resolution == "completed"
        local sentQuest = RPQuest.QuestRepository:CreateNewPreparedDraft()
        tab:SelectQuest(sentQuest.id)
        sentQuest.title = "Sent Completion Test"
        sentQuest.completionMessage = "Contract fulfilled by your agent."
        sentQuest.lifecycle = RPQuest.Constants.QUEST_LIFECYCLE.SENT
        sentQuest.resolution = "sent"
        sentQuest.targets = { { name = "Target", requiredCount = 1, currentCount = 0 } }
        tab:Refresh()
        AssertEqual(tab.detailCompletionHeader:IsHidden(), true, "Completion header hidden on SENT quest before completion")

        sentQuest.resolution = "completed"
        sentQuest.lastResult = { senderDisplayName = "@Agent", characterName = "Agent One" }
        tab:Refresh()
        AssertEqual(tab.detailCompletionHeader:IsHidden(), false, "Completion header visible on SENT completed quest")
        AssertEqual(tab.detailCompletionText:IsHidden(), false, "Completion text visible on SENT completed quest")
        AssertEqual(tab.detailCompletionText:GetText(), "Contract fulfilled by your agent.", "Sender view displays completionMessage")
        local _, _, btnRelTo = tab.btnActivate:GetAnchor(1)
        AssertTrue(btnRelTo == tab.detailCompletionText, "Action buttons anchor below completion text in sender view")

        -- 6. Local test quest (prepared + active + completed) shows completionMessage
        RPQuest.QuestRepository:SetActiveQuest(sentQuest.id)
        sentQuest.completed = true
        tab:Refresh()
        AssertEqual(tab.detailCompletionHeader:IsHidden(), false, "Completion header visible on completed local test quest")
        AssertEqual(tab.detailCompletionText:IsHidden(), false, "Completion text visible on completed local test quest")

        -- 7. Empty detail pane hides completion section
        RPQuest.QuestRepository:Initialize({ nextId = 1, quests = {} })
        RPQuest.QuestRepository:SetActiveQuest(nil)
        tab.selectedQuestId = nil
        tab:Refresh()
        AssertEqual(tab.detailCompletionHeader:IsHidden(), true, "Completion header hidden in empty detail pane")
        AssertEqual(tab.detailCompletionText:IsHidden(), true, "Completion text hidden in empty detail pane")
        tab.detailScrollChild = prevScrollChild
    end)

    RunTest("Issue #345: Editor Required/Sequential/Reorder controls and JournalDetailPane dialogue progress", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenCreateEditor()

        local draft = repo:GetDraft()
        -- Verify new editor controls exist and layout fits bounds
        AssertTrue(tab.chkDiscoveryRequired ~= nil, "chkDiscoveryRequired exists")
        AssertTrue(tab.chkDiscoverySequential ~= nil, "chkDiscoverySequential exists")
        AssertTrue(tab.btnMoveDiscoveryUp ~= nil, "btnMoveDiscoveryUp exists")
        AssertTrue(tab.btnMoveDiscoveryDown ~= nil, "btnMoveDiscoveryDown exists")
        AssertTrue(tab.chkDialogueRequired ~= nil, "chkDialogueRequired exists")
        AssertTrue(tab.editorSectionsByKey["discovery"].bodyHeight == 48, "discovery section collapses when empty")
        AssertTrue(tab.editorSectionsByKey["dialogue"].bodyHeight >= 300, "dialogue section bodyHeight accommodates required checkbox")

        -- Disabled state when empty
        AssertEqual(tab.btnMoveDiscoveryUp:IsEnabled(), false, "btnMoveDiscoveryUp disabled when no discoveries")
        AssertEqual(tab.btnMoveDiscoveryDown:IsEnabled(), false, "btnMoveDiscoveryDown disabled when no discoveries")
        AssertEqual(tab.chkDialogueRequired:IsEnabled(), false, "chkDialogueRequired disabled when no dialogues")

        -- Add 2 discovery points
        repo:AddDraftDiscoveryPoint({ zoneId = 381, worldX = 100, worldY = 0, worldZ = 200, mapId = 32, x = 0.2, y = 0.2, radius = 800, message = "First Spot" })
        repo:AddDraftDiscoveryPoint({ zoneId = 381, worldX = 300, worldY = 0, worldZ = 400, mapId = 32, x = 0.4, y = 0.4, radius = 1500, message = "Second Spot" })
        tab.selectedDiscoveryIndex = 2
        tab:RefreshEditorPane()
        AssertTrue(tab.editorSectionsByKey["discovery"].bodyHeight >= 226, "discovery section expands for 2 points and sequential toggle")
        AssertEqual(tab.discoverySequentialRow:IsHidden(), false, "sequential toggle visible with 2+ discoveries")

        -- Boundary checks for reorder buttons
        AssertEqual(tab.btnMoveDiscoveryUp:IsEnabled(), true, "btnMoveDiscoveryUp enabled when point #2 selected")
        AssertEqual(tab.btnMoveDiscoveryDown:IsEnabled(), false, "btnMoveDiscoveryDown disabled when last point selected")

        -- Mark point #2 as Required -> dropdown shows [Req]
        ZO_CheckButton_OnClicked(tab.chkDiscoveryRequired)
        AssertEqual(draft.discoveries[2].required, true, "chkDiscoveryRequired sets discovery[2].required=true")
        local discItems = tab.discoveryComboBox:GetItems()
        AssertTrue(discItems[2].name:find("[Req]", 1, true) ~= nil, "Discovery dropdown shows [Req] indicator")
        AssertEqual(discItems[1].name:find("[Req]", 1, true), nil, "Optional discovery omits [Req]")

        -- Reorder point #2 up -> becomes #1, selection follows to 1, button states flip
        tab.btnMoveDiscoveryUp:GetHandler("OnClicked")()
        AssertEqual(tab.selectedDiscoveryIndex, 1, "Moving point #2 up updates selectedDiscoveryIndex to 1")
        AssertEqual(draft.discoveries[1].message, "Second Spot", "Moved point is now #1")
        AssertEqual(draft.discoveries[1].required, true, "Moved point preserves required=true")
        AssertEqual(draft.discoveries[2].message, "First Spot", "Previous #1 is now #2")
        AssertEqual(tab.btnMoveDiscoveryUp:IsEnabled(), false, "btnMoveDiscoveryUp disabled at index 1")
        AssertEqual(tab.btnMoveDiscoveryDown:IsEnabled(), true, "btnMoveDiscoveryDown enabled at index 1")

        -- Out-of-bounds MoveDraftDiscoveryPoint returns nil safely
        local badMove = repo:MoveDraftDiscoveryPoint(1, -1)
        AssertEqual(badMove, nil, "MoveDraftDiscoveryPoint rejects move before index 1")
        local badMove2 = repo:MoveDraftDiscoveryPoint(2, 1)
        AssertEqual(badMove2, nil, "MoveDraftDiscoveryPoint rejects move past end")

        -- Move #1 back down -> becomes #2
        tab.btnMoveDiscoveryDown:GetHandler("OnClicked")()
        AssertEqual(tab.selectedDiscoveryIndex, 2, "Moving point #1 down updates selectedDiscoveryIndex to 2")
        AssertEqual(draft.discoveries[2].message, "Second Spot", "Restored point to #2")

        -- Toggle Sequential order checkbox
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkDiscoverySequential), false, "Sequential order unchecked initially")
        ZO_CheckButton_OnClicked(tab.chkDiscoverySequential)
        AssertEqual(draft.sequentialDiscoveries, true, "chkDiscoverySequential sets draft.sequentialDiscoveries=true")

        -- Add 2 dialogues and toggle Required on dialogue #1
        repo:AddDraftDialogue("NPC Alpha", 381, "Reply A", "Ask A")
        repo:AddDraftDialogue("NPC Beta", 381, "Reply B", "Ask B")
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()
        AssertEqual(tab.chkDialogueRequired:IsEnabled(), true, "chkDialogueRequired enabled when dialogue selected")
        ZO_CheckButton_OnClicked(tab.chkDialogueRequired)
        AssertEqual(draft.dialogues[1].required, true, "chkDialogueRequired sets dialogue[1].required=true")
        AssertTrue(tab.dialogueComboBox:GetSelectedItem():find("NPC Alpha", 1, true) ~= nil, "dialogueComboBox shows NPC Alpha")
        AssertTrue(tab.dialogueStepComboBox:GetSelectedItem():find("[Req]", 1, true) ~= nil, "dialogueStepComboBox shows [Req] for required dialogue")

        -- Save draft and reopen in editor to verify persistence
        local saved = repo:SaveDraft("Seq & Req Quest", "Test persistence")
        AssertEqual(saved.sequentialDiscoveries, true, "Saved quest persists sequentialDiscoveries=true")
        AssertEqual(saved.discoveries[2].required, true, "Saved quest persists discovery[2].required=true")
        AssertEqual(saved.dialogues[1].required, true, "Saved quest persists dialogue[1].required=true")

        -- Master summary detail view shows Sequential indicator
        tab:SelectQuest(saved.id)
        AssertTrue(tab.detailObjText:GetText():find("(Sequential)", 1, true) ~= nil, "Master summary shows (Sequential) discovery note")

        tab:OpenEditEditor(saved.id)
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkDiscoverySequential), true, "Reopened editor syncs chkDiscoverySequential=true")
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkDialogueRequired), true, "Reopened editor syncs chkDialogueRequired=true for dialogue #1")

        -- Player view dialogue progress in JournalDetailPane (no X / Y counter; collapsible spoken dialogues section)
        repo:ResetDraft()
        repo:AddDraftDialogue("Secret Witness", 381, "Secret reply", "Ask secret")
        repo:AddDraftDialogue("Hidden Courier", 381, "Another reply", "Ask courier")
        local dlgOnly = repo:SaveDraft("Dialogue Journal Test", "Talk to contacts.")
        local code = repo:ExportQuestToCode(dlgOnly.id)
        local rxDlg = repo:ImportQuestFromCode(code, "@Master")
        repo:SetActiveQuest(rxDlg.id)
        tab:SelectQuest(rxDlg.id)

        local text0 = tab.detailObjText:GetText()
        AssertEqual(text0:find("NPC Dialogues", 1, true), nil, "Detail pane hides X / Y dialogue progress counter")
        AssertEqual(text0:find("Secret Witness", 1, true), nil, "Spoiler-free: unexecuted NPC name hidden in received quest details")
        AssertEqual(text0:find("Secret reply", 1, true), nil, "Spoiler-free: NPC response hidden in quest details")
        AssertEqual(tab.detailDialoguesHeader:IsHidden(), true, "Spoken dialogues section hidden when 0 dialogues executed")
        AssertEqual(tab.detailDialoguesText:IsHidden(), true, "Spoken dialogues body hidden when 0 dialogues executed")

        repo:MarkDialogueTriggered(rxDlg.id, 1)
        tab:Refresh()
        local text1 = tab.detailObjText:GetText()
        AssertEqual(text1:find("NPC Dialogues", 1, true), nil, "Detail pane still hides X / Y dialogue progress counter")
        AssertEqual(text1:find("Secret Witness", 1, true), nil, "Spoken NPC is not duplicated in detailObjText")
        AssertEqual(tab.detailDialoguesHeader:IsHidden(), false, "Spoken dialogues header visible after 1 dialogue executed")
        AssertTrue(tab.detailDialoguesHeader:GetText():find("INFORMATION GATHERED", 1, true) ~= nil, "Header shows INFORMATION GATHERED without counter")
        AssertEqual(tab.detailDialoguesHeader:GetText():find("(", 1, true), nil, "Header does not include count parentheses")
        AssertEqual(tab.detailDialoguesHeader:GetText():find("/ 2", 1, true), nil, "Header does not reveal total dialogue count")
        AssertEqual(tab.detailDialoguesText:IsHidden(), false, "Information Gathered section expanded by default")

        -- Collapse collapsible section
        local onClicked = tab.detailDialoguesHeader:GetHandler("OnClicked")
        AssertTrue(type(onClicked) == "function", "Information Gathered header has OnClicked handler")
        local spokenBody1 = tab.detailDialoguesText:GetText()
        AssertTrue(spokenBody1:find("Secret Witness", 1, true) ~= nil, "Expanded section shows executed NPC name")
        AssertTrue(spokenBody1:find("Secret reply", 1, true) ~= nil, "Expanded section shows executed NPC response")
        AssertEqual(spokenBody1:find("Hidden Courier", 1, true), nil, "Unexecuted NPC #2 remains hidden")
        AssertEqual(spokenBody1:find("Another reply", 1, true), nil, "Unexecuted NPC #2 response remains hidden")

        -- Collapse on click
        onClicked()
        AssertEqual(tab.detailDialoguesText:IsHidden(), true, "Information Gathered body collapses on first click")

        repo:MarkDialogueTriggered(rxDlg.id, 2)
        tab:Refresh()
        AssertTrue(tab.detailDialoguesHeader:GetText():find("INFORMATION GATHERED", 1, true) ~= nil, "Header keeps INFORMATION GATHERED without counter")
        onClicked()
        AssertEqual(tab.detailDialoguesText:IsHidden(), false, "Information Gathered body expands on second click")
        local spokenBody2 = tab.detailDialoguesText:GetText()
        AssertTrue(spokenBody2:find("Hidden Courier", 1, true) ~= nil, "Second executed NPC appears when expanded")
        AssertTrue(spokenBody2:find("Another reply", 1, true) ~= nil, "Second executed NPC response appears when expanded")
    end)

    RunTest("Issue #381: Test Quest hides dialogue X/Y counter while Master summary preserves author view", function()
        RPQuest.Locale:Initialize("en")
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.detailDialoguesCollapsed = true

        repo:ResetDraft()
        repo:GetDraft().clue = "Speak with informants"
        repo:AddDraftDialogue("Informant Alpha", 381, "Meet at midnight.", "Any news?")
        repo:AddDraftDialogue("Informant Beta", 381, "", "Heard anything?")
        repo:AddDraftDialogue("Informant Gamma", 381, "Stay quiet.", "Anything else?")
        local prep = repo:SaveDraft("Test Dialogue Privacy", "Check tavern.")

        -- Master summary (not testing) preserves author summary
        tab:SelectQuest(prep.id)
        local masterObjText = tab.detailObjText:GetText()
        AssertTrue(masterObjText:find("Dialogue NPCs: 3", 1, true) ~= nil, "Master summary preserves Dialogue NPCs count")
        AssertTrue(masterObjText:find("Clue: Speak with informants", 1, true) ~= nil, "Master summary preserves clue")
        AssertEqual(tab.detailDialoguesHeader:IsHidden(), true, "Spoken dialogues section hidden in Master summary")

        -- Test Quest (active prepared quest) hides X/Y and uses collapsible spoken dialogues section
        repo:SetActiveQuest(prep.id)
        tab:SelectQuest(prep.id)
        local testObjText0 = tab.detailObjText:GetText()
        AssertEqual(testObjText0:find("NPC Dialogues", 1, true), nil, "Test Quest hides X/Y dialogue counter")
        AssertEqual(testObjText0:find("Informant Alpha", 1, true), nil, "Test Quest hides unspoken NPC name")
        AssertEqual(tab.detailDialoguesHeader:IsHidden(), true, "Test Quest hides Spoken Dialogues when none executed")

        repo:MarkDialogueTriggered(prep.id, 1)
        repo:MarkDialogueTriggered(prep.id, 2)
        tab:Refresh()
        AssertEqual(tab.detailDialoguesHeader:IsHidden(), false, "Test Quest shows Spoken Dialogues header after execution")
        tab.detailDialoguesHeader:GetHandler("OnClicked")()
        local testSpokenText = tab.detailDialoguesText:GetText()
        AssertTrue(testSpokenText:find("Informant Alpha", 1, true) ~= nil, "Test Quest expanded shows Informant Alpha")
        AssertTrue(testSpokenText:find("Meet at midnight.", 1, true) ~= nil, "Test Quest expanded shows Informant Alpha response")
        AssertTrue(testSpokenText:find("Spoke with Informant Beta", 1, true) ~= nil, "Test Quest expanded falls back to DIALOGUE_SPOKEN_FORMAT when response is empty")
        AssertEqual(testSpokenText:find("Informant Gamma", 1, true), nil, "Test Quest expanded hides unexecuted Informant Gamma")

        -- Deactivating Test Quest restores Master summary
        repo:SetActiveQuest(nil)
        tab:SelectQuest(prep.id)
        AssertTrue(tab.detailObjText:GetText():find("Dialogue NPCs: 3", 1, true) ~= nil, "Deactivating Test Quest restores Master summary")
        AssertEqual(tab.detailDialoguesHeader:IsHidden(), true, "Spoken dialogues section hidden again when returning to Master summary")
    end)

    RunTest("Issue #346: JournalDetailPane free-form objective display, Complete button visibility, and failure alert", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        RPQuest.QuestRepository:Initialize(RPQuest.QuestRepository:GetDefaults())
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        tab:Initialize()

        -- 1. Pure free-form prepared quest shows Complete only while testing (active), hiding Edit without overlap
        repo:ResetDraft()
        local ffPrep = repo:SaveDraft("Tavern Council", "Agree on terms.")
        tab:SelectQuest(ffPrep.id)
        tab:Refresh()
        AssertEqual(tab.btnComplete:IsHidden(), true, "btnComplete hidden on prepared free-form quest when not testing")
        AssertEqual(tab.btnEdit:IsHidden(), false, "btnEdit visible on prepared free-form quest when not testing")
        AssertTrue(tab.detailObjText:GetText():find("Free-form roleplay quest", 1, true) ~= nil, "Master summary displays free-form objective note")

        repo:SetActiveQuest(ffPrep.id)
        tab:Refresh()
        AssertEqual(tab.btnComplete:IsHidden(), false, "btnComplete visible on prepared free-form quest during Test Quest")
        AssertEqual(tab.btnEdit:IsHidden(), true, "btnEdit hidden while btnComplete is visible")
        AssertTrue(tab.detailObjText:GetText():find("Free-form roleplay quest", 1, true) ~= nil, "Test Quest player view displays free-form objective note")

        -- 2. Received pure free-form quest: hidden when offered, visible when accepted, completes cleanly on click
        local ffRx = repo:ImportQuestFromCode(repo:ExportQuestToCode(ffPrep.id), "@Master", { status = RPQuest.Constants.QUEST_STATUS.OFFERED })
        tab:SelectQuest(ffRx.id)
        tab:Refresh()
        AssertEqual(tab.btnComplete:IsHidden(), true, "btnComplete hidden on offered free-form quest")

        repo:AcceptOfferedQuest(ffRx.id)
        tab:Refresh()
        AssertEqual(tab.btnComplete:IsHidden(), false, "btnComplete visible on accepted free-form quest")

        tab:OnCompleteQuestClicked()
        AssertEqual(ffRx.completed, true, "Clicking Complete completes received pure free-form quest")
        AssertEqual(ffRx.failed, false, "Pure free-form completion does not fail")
        AssertEqual(tab.btnComplete:IsHidden(), true, "btnComplete hidden after free-form quest completes")

        -- 3. Non-free-form quest with required discovery hides btnComplete and auto-completes when mandatory + required objectives are met
        repo:ResetDraft()
        repo:SetDraftCapturedTarget({ targetName = "Guard", mapId = 1, zoneId = 381, mapName = "Auridon", targetX = 0.5, targetY = 0.5 })
        repo:SetDraftCapturedTarget({ targetName = "OptionalGuard", mapId = 1, zoneId = 381, mapName = "Auridon", targetX = 0.5, targetY = 0.5 })
        repo:UpdateDraftTarget(2, { optional = true })
        repo:AddDraftDiscoveryPoint({ zoneId = 381, worldX = 100, worldY = 0, worldZ = 200, mapId = 32, x = 0.5, y = 0.5, radius = 800, message = "Secret cache", required = true })
        local reqPrep = repo:SaveDraft("Missing Clue Test", "Find clue first")
        local reqRx = repo:ImportQuestFromCode(repo:ExportQuestToCode(reqPrep.id), "@Master")
        repo:SetActiveQuest(reqRx.id)
        repo:RecordTargetEliminated("Guard")
        tab:SelectQuest(reqRx.id)
        tab:Refresh()
        AssertEqual(reqRx.completed, false, "Quest waits for required discovery after mandatory target")
        AssertEqual(reqRx.failed, false, "Quest does not fail while required discovery is pending")
        AssertEqual(tab.btnComplete:IsHidden(), true, "btnComplete hidden for non-free-form quest")

        repo:MarkDiscoveryTriggered(reqRx.id, 1)
        tab:Refresh()
        AssertEqual(reqRx.completed, true, "Quest auto-completes once required discovery is triggered, ignoring optional target")
        AssertEqual(reqRx.failed, false, "Quest completes without failure")
        AssertEqual(tab.btnComplete:IsHidden(), true, "btnComplete remains hidden after auto-completion")
    end)

    RunTest("Issue #366: JournalTab facade parity, submodule delegation, and receiver semantics", function()
        AssertTrue(type(RPQuest.JournalModeBar) == "table", "JournalModeBar submodule registered")
        AssertTrue(type(RPQuest.JournalAccordion) == "table", "JournalAccordion submodule registered")
        AssertTrue(type(RPQuest.JournalQuestList) == "table", "JournalQuestList submodule registered")
        AssertTrue(type(RPQuest.JournalActions) == "table", "JournalActions submodule registered")
        AssertEqual(RPQuest.JournalTab.VIEW_MODE, RPQuest.JournalWidgets.VIEW_MODE, "JournalTab.VIEW_MODE shares canonical VIEW_MODE table")

        local expectedMethods = {
            "RegisterRepositoryListener", "RestoreUiState", "Initialize",
            "BuildLeftColumn", "BuildRightColumn",
            "BuildDetailPane", "BuildEditorPane", "BuildMailSendPane",
            "OnMailTransportEvent", "AcceptSelectedOfferedQuest", "RejectSelectedOfferedQuest",
            "SendSelectedPreparedQuest", "DuplicateSelectedQuest", "MigrateSelectedQuest",
            "OpenMailSendView", "RefreshMailSendCounter", "OnConfirmSendMailClicked",
            "IntegrateIntoQuestJournalModeBar", "SyncEditorInputsToDraft", "AutoPreserveDraft",
            "SelectQuest", "OpenCreateEditor", "ToggleSection", "OpenEditEditor",
            "ClearEditorInputs", "OnSaveDraftClicked", "OnToggleActiveClicked",
            "OnCompleteQuestClicked", "ConfirmAbandonQuest", "OpenTab", "ToggleTab",
            "EnsureAccordionRow", "UpdateAccordionLayout", "SetSectionOpenPercentage",
            "AnimateSection", "RefreshQuestList", "UpdateShowOnMapVisibility",
            "Refresh", "RefreshDetailPane", "SelectEditorTab",
            "LayoutEditorSections", "RefreshEditorPane",
        }
        for _, methodName in ipairs(expectedMethods) do
            AssertTrue(type(RPQuest.JournalTab[methodName]) == "function", "JournalTab exposes method: " .. methodName)
        end

        -- Verify BindDelegates forwards custom self receiver cleanly
        local customTab = setmetatable({
            collapsedSections = { pending = true, missions = false, completed = true, preparing = true, sent = true },
            refreshListCalls = 0,
            RefreshQuestList = function(self)
                self.refreshListCalls = self.refreshListCalls + 1
            end,
        }, { __index = RPQuest.JournalTab })

        customTab:ToggleSection("sent")
        AssertEqual(customTab.collapsedSections.sent, false, "BindDelegates updates custom receiver collapsedSections")
        AssertEqual(customTab.collapsedSections.missions, true, "BindDelegates collapses previous section on custom receiver")
        AssertEqual(customTab.refreshListCalls, 1, "ToggleSection refreshes list once on custom receiver")
    end)

    RunTest("Issue #366: JournalTab avoids duplicate Refresh calls across editor, selection, migration, and mode bar", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local repo = RPQuest.QuestRepository
        local savedVars = repo:GetDefaults()
        repo:Initialize(savedVars)
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        local origRefresh = tab.Refresh
        local origRefreshEditor = tab.RefreshEditorPane
        local refreshCalls = 0
        local editorRefreshCalls = 0
        tab.Refresh = function(self, ...)
            refreshCalls = refreshCalls + 1
            return origRefresh(self, ...)
        end
        tab.RefreshEditorPane = function(self, ...)
            editorRefreshCalls = editorRefreshCalls + 1
            return origRefreshEditor(self, ...)
        end

        -- 1. OpenCreateEditor while visible triggers exactly 1 Refresh
        refreshCalls = 0
        editorRefreshCalls = 0
        tab:OpenCreateEditor()
        AssertEqual(refreshCalls, 1, "OpenCreateEditor triggers exactly 1 Refresh when panel is visible")
        AssertEqual(editorRefreshCalls, 1, "OpenCreateEditor triggers exactly 1 RefreshEditorPane")
        local q1Id = tab.selectedQuestId
        tab.titleEdit:SetText("Submodule Draft One")

        -- 2. Second OpenCreateEditor auto-preserves q1 and triggers exactly 1 Refresh
        refreshCalls = 0
        editorRefreshCalls = 0
        tab:OpenCreateEditor()
        AssertEqual(refreshCalls, 1, "Second OpenCreateEditor triggers exactly 1 Refresh")
        AssertEqual(editorRefreshCalls, 1, "Second OpenCreateEditor triggers exactly 1 RefreshEditorPane")
        AssertEqual(repo:GetQuestById(q1Id).title, "Submodule Draft One", "Draft auto-preserved across OpenCreateEditor")

        -- 3. SelectQuest from EDITOR mode triggers 1 Refresh and 0 intermediate RefreshEditorPane calls
        refreshCalls = 0
        editorRefreshCalls = 0
        tab:SelectQuest(q1Id)
        AssertEqual(refreshCalls, 1, "SelectQuest from EDITOR mode triggers exactly 1 Refresh")
        AssertEqual(editorRefreshCalls, 0, "SelectQuest from EDITOR mode avoids redundant RefreshEditorPane")
        AssertEqual(repo:GetJournalUiState().lastSelectedQuestId, q1Id, "SelectQuest persists lastSelectedQuestId")

        -- 4. OpenEditEditor triggers 1 Refresh and 1 RefreshEditorPane
        refreshCalls = 0
        editorRefreshCalls = 0
        tab:OpenEditEditor(q1Id)
        AssertEqual(refreshCalls, 1, "OpenEditEditor triggers exactly 1 Refresh")
        AssertEqual(editorRefreshCalls, 1, "OpenEditEditor triggers exactly 1 RefreshEditorPane")

        -- 5. MigrateSelectedQuest triggers exactly 1 Refresh and lands in EDITOR mode
        local legacy = repo:BuildQuestRecord(99, "Legacy Outdated", "Desc", {
            { name = "Imp", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2 }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        legacy.needsMigration = true
        table.insert(repo.savedVars.quests, legacy)
        repo._questById[legacy.id] = legacy
        repo.savedVars.nextId = 100
        tab:SelectQuest(legacy.id)

        refreshCalls = 0
        editorRefreshCalls = 0
        local migrated = tab:MigrateSelectedQuest()
        AssertTrue(migrated ~= nil, "MigrateSelectedQuest returns migrated quest")
        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "MigrateSelectedQuest opens EDITOR mode")
        AssertEqual(refreshCalls, 1, "MigrateSelectedQuest triggers exactly 1 Refresh")
        AssertEqual(editorRefreshCalls, 1, "MigrateSelectedQuest triggers exactly 1 RefreshEditorPane")

        -- 6. Hidden mutation marks _dirty without Refresh; OpenTab + OnShowing refreshes at most once
        tab.panel:SetHidden(true)
        refreshCalls = 0
        repo:SetActiveQuest(q1Id)
        AssertEqual(refreshCalls, 0, "Hidden panel skips immediate Refresh on repository event")
        AssertEqual(tab._dirty, true, "Hidden panel marks _dirty = true")

        tab:OpenTab()
        QUEST_JOURNAL_KEYBOARD:OnShowing()
        AssertEqual(refreshCalls, 1, "OpenTab + OnShowing refreshes dirty JournalTab at most once")
        AssertEqual(tab._dirty, false, "_dirty cleared after OpenTab refresh")

        tab.Refresh = origRefresh
        tab.RefreshEditorPane = origRefreshEditor
    end)

    RunTest("Issue #378: Journal accordion order (showcase -> missions -> pending -> preparing -> sent -> completed) and always-visible Quests empty state", function()
        local roles = RPQuest.Constants.QUEST_ROLE
        local repo = RPQuest.QuestRepository
        local expectedOrder = { "showcase", "missions", "pending", "preparing", "sent", "completed" }

        -- 1. Canonical section order in JournalAccordion
        AssertEqual(#RPQuest.JournalAccordion.QUEST_SECTIONS, 6, "Six canonical accordion sections")
        for i, key in ipairs(expectedOrder) do
            AssertEqual(RPQuest.JournalAccordion.QUEST_SECTIONS[i], key, "QUEST_SECTIONS[" .. i .. "] == " .. key)
            AssertEqual(RPQuest.JournalAccordion.SECTION_DEFINITIONS[i].key, key, "SECTION_DEFINITIONS[" .. i .. "] == " .. key)
        end

        -- 2. Empty quest list (#allQuests == 0): Showcase (0) and Quests (0) headers remain visible; Showcase expands
        repo:Initialize({ quests = {} })
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.PLAY, true)
        tab.collapsedSections = { showcase = true, missions = false, pending = true, preparing = true, sent = true, completed = true }
        tab.panel:SetHidden(false)
        tab:Refresh()

        local secShowcase = tab.accordionSections.showcase
        local secMissions = tab.accordionSections.missions
        AssertEqual(tab.listScroll:IsHidden(), false, "listScroll stays visible when #allQuests == 0")
        AssertEqual(secShowcase.isVisible, true, "Showcase section is always visible when #allQuests == 0")
        AssertEqual(secMissions.isVisible, true, "Quests section is always visible when #allQuests == 0")
        AssertEqual(secMissions.headerBtn:IsHidden(), false, "QUESTS (0) header is visible when #allQuests == 0")
        AssertTrue(secMissions.headerBtn:GetText():find("QUESTS %(0%)", 1, false) ~= nil, "Header displays QUESTS (0)")
        AssertEqual(tab.collapsedSections.showcase, false, "Showcase section expands when #allQuests == 0")
        AssertEqual(secShowcase.emptyLabel ~= nil and secShowcase.emptyLabel:IsHidden(), false, "Showcase emptyLabel is visible when expanded with 0 quests")
        AssertEqual(tab.rowBindings[1].sectionKey, "showcase", "First rowBinding is Showcase header")
        AssertEqual(tab.rowBindings[2].isEmptyMessage, true, "Second rowBinding is Showcase empty-state message")
        AssertEqual(tab.rowBindings[3].sectionKey, "missions", "Third rowBinding is Quests header")
        for _, key in ipairs({ "pending", "preparing", "sent", "completed" }) do
            AssertEqual(tab.accordionSections[key].isVisible, false, key .. " section is hidden when empty")
            AssertEqual(tab.accordionSections[key].headerBtn:IsHidden(), true, key .. " headerBtn is hidden when empty")
        end

        -- 3. In Master mode with a draft, Preparing is visible and expanded; in Play mode, Quests (0) can be expanded
        repo:Initialize({
            quests = {
                { id = 1, title = "Prep 1", description = "", role = roles.PREPARED, completed = false },
            },
        })
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.MASTER)
        AssertEqual(tab.collapsedSections.preparing, false, "Preparing expands in Master mode")
        AssertEqual(tab.selectedQuestId, 1, "Switching to Master selects a Master quest")
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.PLAY)
        AssertEqual(tab.selectedQuestId, nil, "Switching to Play with no Play quests clears stale Master selection")
        tab:ToggleSection("missions")
        AssertEqual(tab.collapsedSections.missions, false, "Clicking QUESTS (0) expands Quests section")
        AssertEqual(tab.accordionSections.missions.emptyLabel:IsHidden(), false, "Quests emptyLabel is visible after toggling open")

        -- 4. When all 5 sections have quests, header Y anchors follow exact order within each role mode
        repo:Initialize({
            quests = {
                { id = 1, title = "Active", description = "", role = roles.RECEIVED, completed = false },
                { id = 2, title = "Pending", description = "", role = roles.RECEIVED, status = RPQuest.Constants.QUEST_STATUS.OFFERED, completed = false },
                { id = 3, title = "Preparing", description = "", role = roles.PREPARED, completed = false },
                { id = 4, title = "Sent", description = "", role = roles.PREPARED, sentTo = "@Dest", completed = false },
                { id = 5, title = "Completed", description = "", role = roles.RECEIVED, completed = true },
            },
        })
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.PLAY)
        tab:Refresh()
        AssertEqual(tab.accordionSections.missions.emptyLabel:IsHidden(), true, "Quests emptyLabel hides once a received quest exists")

        local prevY = -1
        for _, key in ipairs({ "showcase", "missions", "pending", "completed" }) do
            local sec = tab.accordionSections[key]
            AssertEqual(sec.headerBtn:IsHidden(), false, key .. " headerBtn visible when populated in Play mode")
            local _, _, _, _, _, y = sec.headerBtn:GetAnchor(1)
            AssertTrue(y > prevY, key .. " header Y (" .. tostring(y) .. ") is below previous section (" .. tostring(prevY) .. ")")
            prevY = y
        end
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.MASTER)
        prevY = -1
        for _, key in ipairs({ "preparing", "sent" }) do
            local sec = tab.accordionSections[key]
            AssertEqual(sec.headerBtn:IsHidden(), false, key .. " headerBtn visible when populated in Master mode")
            local _, _, _, _, _, y = sec.headerBtn:GetAnchor(1)
            AssertTrue(y > prevY, key .. " header Y (" .. tostring(y) .. ") is below previous section (" .. tostring(prevY) .. ")")
            prevY = y
        end

        -- 5. Switching Master (editing) -> Play -> SelectQuest -> Master preserves unsaved draft edits, selected quest, and editor tab
        tab:OpenEditEditor(3)
        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "Entered editor for quest #3")
        tab:SelectEditorTab("rules")
        tab.titleEdit:SetText("Prep Updated Before Role Switch")
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.PLAY)
        AssertEqual(tab.viewMode, tab.VIEW_MODE.DETAIL, "Switching to Play shows detail pane")
        AssertEqual(tab.selectedQuestId, 1, "Switching to Play restores previously selected Play quest")
        AssertEqual(repo:GetQuestById(3).title, "Prep Updated Before Role Switch", "Switching out of Create auto-commits unsaved draft edits")
        tab:SelectQuest(5)
        AssertEqual(repo:GetDraft().editingQuestId, nil, "Selecting a Play quest resets active draft")
        tab:SetRoleMode(RPQuest.Constants.JOURNAL_ROLE_MODE.MASTER)
        AssertEqual(tab.viewMode, tab.VIEW_MODE.EDITOR, "Returning to Create restores editor mode")
        AssertEqual(tab.selectedQuestId, 3, "Returning to Create restores quest #3 being edited")
        AssertEqual(repo:GetDraft().editingQuestId, 3, "Returning to Create reloads quest #3 into draft")
        AssertEqual(tab.activeEditorTab, "rules", "Returning to Create preserves active editor sub-tab")
        AssertEqual(tab.titleEdit:GetText(), "Prep Updated Before Role Switch", "Returning to Create preserves updated title in editor input")
    end)

    RunTest("Issue #401: Parchment editor controls, JournalDetailPane button, and LORE_READER auto-open guards", function()
        mockState.language = "en"
        mockState.playerInCombat = false
        mockState.isInteracting = false
        mockState.showingDialog = false
        mockState.loreReaderCalls = {}
        RPQuest.Locale:Initialize()

        local repo = RPQuest.QuestRepository
        local roles = RPQuest.Constants.QUEST_ROLE
        local statuses = RPQuest.Constants.QUEST_STATUS
        repo:Initialize({
            nextId = 4,
            quests = {
                {
                    id = 1,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Sealed Contract",
                    description = "Eliminate the target silently.",
                    role = roles.RECEIVED,
                    status = statuses.OFFERED,
                    parchmentEnabled = true,
                    parchmentMedium = "letter",
                    targets = { { name = "Target", requiredCount = 1, currentCount = 0 } },
                },
                {
                    id = 2,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Plain Contract",
                    description = "Normal journal quest.",
                    role = roles.RECEIVED,
                    status = statuses.ACTIVE,
                    parchmentEnabled = false,
                    parchmentMedium = "scroll",
                    targets = { { name = "Guard", requiredCount = 1, currentCount = 0 } },
                },
                {
                    id = 3,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Prepared Scroll",
                    description = "Prepared parchment preview.",
                    role = roles.PREPARED,
                    status = statuses.ACTIVE,
                    parchmentEnabled = true,
                    parchmentMedium = "scroll",
                    targets = { { name = "Scout", requiredCount = 1, currentCount = 0 } },
                },
            },
        })

        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        -- 1. Editor controls update draft
        tab:OpenCreateEditor()
        AssertTrue(tab.chkParchmentEnabled ~= nil, "chkParchmentEnabled created in editor")
        AssertTrue(tab.parchmentMediumComboBox ~= nil, "parchmentMediumComboBox created in editor")
        ZO_CheckButton_SetCheckState(tab.chkParchmentEnabled, true)
        tab.chkParchmentEnabled.toggleFunction(tab.chkParchmentEnabled, true)
        AssertEqual(repo:GetDraft().parchmentEnabled, true, "Editor checkbox enables parchment on draft")

        -- 2. JournalDetailPane button visibility and manual click
        tab:SelectQuest(2)
        AssertEqual(tab.btnReadParchment:IsHidden(), true, "btnReadParchment hidden when parchmentEnabled=false")

        tab:SelectQuest(3)
        AssertEqual(tab.btnReadParchment:IsHidden(), false, "btnReadParchment visible on PREPARING quest when parchmentEnabled=true")

        tab:SelectQuest(1)
        AssertEqual(tab.btnReadParchment:IsHidden(), true, "btnReadParchment hidden on PENDING/OFFERED quest even when parchmentEnabled=true")

        repo:AcceptOfferedQuest(1)
        mockState.loreReaderCalls = {}
        tab:SelectQuest(1)
        AssertEqual(tab.btnReadParchment:IsHidden(), false, "btnReadParchment visible after accepting quest when parchmentEnabled=true")
        tab.btnReadParchment:GetHandler("OnClicked")()
        AssertEqual(#mockState.loreReaderCalls, 1, "Manual click opens LORE_READER")
        AssertEqual(mockState.loreReaderCalls[1].title, "Sealed Contract", "LORE_READER receives quest title")
        AssertTrue(mockState.loreReaderCalls[1].body:find("Eliminate the target silently.", 1, true) ~= nil, "LORE_READER receives quest description")
        AssertTrue(mockState.loreReaderCalls[1].body:find("0 / 1", 1, true) ~= nil, "LORE_READER receives target progress")
        AssertEqual(mockState.loreReaderCalls[1].medium, BOOK_MEDIUM_LETTER, "LORE_READER receives mapped BOOK_MEDIUM_LETTER")
        AssertEqual(mockState.loreReaderCalls[1].showTitle, true, "LORE_READER showTitle=true")

        -- 3. Auto-open on accept/receive skips when in combat, interacting, or modal dialog open
        mockState.loreReaderCalls = {}
        mockState.playerInCombat = true
        RPQuest.Announcements:AnnounceQuestAccepted(repo:GetQuestById(1))
        AssertEqual(#mockState.loreReaderCalls, 0, "Auto-open skipped when player is in combat")

        mockState.playerInCombat = false
        mockState.isInteracting = true
        RPQuest.Announcements:AnnounceQuestReceived(repo:GetQuestById(1))
        AssertEqual(#mockState.loreReaderCalls, 0, "Auto-open skipped when player is interacting")

        mockState.isInteracting = false
        mockState.showingDialog = true
        RPQuest.Announcements:AnnounceQuestAccepted(repo:GetQuestById(1))
        AssertEqual(#mockState.loreReaderCalls, 0, "Auto-open skipped when a modal dialog is open")

        mockState.showingDialog = false
        RPQuest.Announcements:AnnounceQuestAccepted(repo:GetQuestById(1))
        AssertEqual(#mockState.loreReaderCalls, 1, "Auto-open triggers LORE_READER when out of combat and no modal/interaction")

        -- Manual button still works even in combat
        mockState.playerInCombat = true
        tab.btnReadParchment:GetHandler("OnClicked")()
        AssertEqual(#mockState.loreReaderCalls, 2, "Manual btnReadParchment still opens LORE_READER in combat")

        mockState.playerInCombat = false
        mockState.isInteracting = false
        mockState.showingDialog = false
    end)

    RunTest("Issue #458: ShowQuestParchment appends objectives and progress on final page", function()
        mockState.language = "en"
        mockState.loreReaderCalls = {}
        RPQuest.Locale:Initialize()

        -- 1. Quest with description, targets (active, completed, optional duel), and discovered clue
        local ok1 = RPQuest.Announcements:ShowQuestParchment({
            title = "Bounty Notice",
            description = "Hunt the bandits in the canyon.",
            parchmentEnabled = true,
            parchmentMedium = "scroll",
            targets = {
                { name = "Bandit", currentCount = 2, requiredCount = 5 },
                { name = "Captain", currentCount = 1, requiredCount = 1 },
                { name = "Rival", currentCount = 0, requiredCount = 1, isPlayer = true, optional = true },
            },
            discoveries = {
                { message = "Hidden cache near the bridge.", discovered = true },
                { message = "Undiscovered clue.", discovered = false },
            },
        }, { autoOpen = false })
        AssertEqual(ok1, true, "ShowQuestParchment returns true for enabled quest")
        AssertEqual(#mockState.loreReaderCalls, 1, "LORE_READER called once")
        local body1 = mockState.loreReaderCalls[1].body
        local expectedSep = string.format("|t400:4:%s|t", RPQuest.Constants.UI.DIVIDER_TEXTURE)
        AssertTrue(body1:find("Hunt the bandits in the canyon.\n\n" .. expectedSep .. "\n\n[ ] Eliminate Bandit: 2 / 5", 1, true) == 1, "Appends separator and objectives without TASKS header after description")
        AssertTrue(body1:find("TASKS", 1, true) == nil, "Omits TASKS header in parchment")
        AssertTrue(body1:find("[X] Eliminate Captain: 1 / 1", 1, true) ~= nil, "Includes completed target with [X] checkbox without ESO color tags")
        AssertTrue(body1:find("(Completed)", 1, true) == nil, "Omits OBJECTIVE_COMPLETED_SUFFIX on completed target")
        AssertTrue(body1:find("[ ] Duel Rival: 0 / 1 (Optional)", 1, true) ~= nil, "Includes optional duel target with [ ] checkbox without ESO color tags")
        AssertTrue(body1:find("[X] Clue: Hidden cache near the bridge.", 1, true) ~= nil, "Includes discovered clue with [X] checkbox")
        AssertTrue(body1:find("Undiscovered clue.", 1, true) == nil, "Excludes undiscovered optional clue")

        -- 2. Quest with no objectives keeps description clean without separator
        mockState.loreReaderCalls = {}
        local ok2 = RPQuest.Announcements:ShowQuestParchment({
            title = "Lore Letter",
            description = "Meet me at dawn.",
            parchmentEnabled = true,
            targets = {},
        }, { autoOpen = false })
        AssertEqual(ok2, true, "ShowQuestParchment succeeds with no objectives")
        AssertEqual(mockState.loreReaderCalls[1].body, "Meet me at dawn.", "No separator appended when quest has no objectives")

        -- 3. Quest with empty description and objectives omits leading separator
        mockState.loreReaderCalls = {}
        local ok3 = RPQuest.Announcements:ShowQuestParchment({
            title = "Direct Orders",
            description = "",
            parchmentEnabled = true,
            targets = { { name = "Scout", currentCount = 0, requiredCount = 3 } },
        }, { autoOpen = false })
        AssertEqual(ok3, true, "ShowQuestParchment succeeds with empty description")
        local body3 = mockState.loreReaderCalls[1].body
        AssertTrue(body3:find("[ ] Eliminate Scout: 0 / 3", 1, true) == 1, "Starts directly with objective checkbox when description is empty")
        AssertTrue(body3:find("---", 1, true) == nil, "No separator when description is empty")

        -- 4. Dialogue-only quest with no spoken dialogues omits INFORMATION GATHERED header
        mockState.loreReaderCalls = {}
        local ok4 = RPQuest.Announcements:ShowQuestParchment({
            title = "Whispered Rumors",
            description = "Ask around Daggerfall.",
            parchmentEnabled = true,
            dialogues = {
                { npcName = "Rodolphe", response = "I saw them head north.", executed = false },
            },
        }, { autoOpen = false })
        AssertEqual(ok4, true, "ShowQuestParchment succeeds with unexecuted dialogues")
        AssertEqual(mockState.loreReaderCalls[1].body, "Ask around Daggerfall.", "No separator or empty INFORMATION GATHERED when no dialogues are spoken")

        -- 5. Dialogue-only quest with spoken dialogues includes INFORMATION GATHERED section with blank line
        mockState.loreReaderCalls = {}
        local ok5 = RPQuest.Announcements:ShowQuestParchment({
            title = "Whispered Rumors",
            description = "Ask around Daggerfall.",
            parchmentEnabled = true,
            dialogues = {
                { npcName = "Rodolphe", response = "I saw them head north.", executed = true },
                { npcName = "Fabio", response = "Check the docks.", executed = false },
                { npcName = "Innkeeper", response = "They left at midnight.", spoken = true },
            },
        }, { autoOpen = false })
        AssertEqual(ok5, true, "ShowQuestParchment succeeds with spoken dialogues")
        local body5 = mockState.loreReaderCalls[1].body
        local expectedSep5 = string.format("|t400:4:%s|t", RPQuest.Constants.UI.DIVIDER_TEXTURE)
        AssertTrue(body5:find("Ask around Daggerfall.\n\n" .. expectedSep5 .. "\n\nINFORMATION GATHERED\n\n[Dialogue] Rodolphe: I saw them head north.\n\n[Dialogue] Innkeeper: They left at midnight.", 1, true) == 1, "Appends separator and INFORMATION GATHERED with blank line between entries and source tag")
        AssertTrue(body5:find("Innkeeper: They left at midnight.", 1, true) ~= nil, "Includes spoken dialogue npcName and text")
        AssertTrue(body5:find("Fabio", 1, true) == nil, "Excludes unspoken dialogue")

        -- 6. Quest with both targets and spoken dialogues omits TASKS and includes INFORMATION GATHERED
        mockState.loreReaderCalls = {}
        local ok6 = RPQuest.Announcements:ShowQuestParchment({
            title = "Mixed Quest",
            description = "Investigate and clear the camp.",
            parchmentEnabled = true,
            targets = { { name = "Bandit", currentCount = 1, requiredCount = 2 } },
            dialogues = { { npcName = "Scout", response = "Two bandits remain.", executed = true } },
        }, { autoOpen = false })
        AssertEqual(ok6, true, "ShowQuestParchment succeeds with targets and spoken dialogues")
        local body6 = mockState.loreReaderCalls[1].body
        AssertTrue(body6:find("TASKS", 1, true) == nil, "Omits TASKS header in mixed quest parchment")
        AssertTrue(body6:find("[ ] Eliminate Bandit: 1 / 2", 1, true) ~= nil, "Includes target checkbox")
        AssertTrue(body6:find("INFORMATION GATHERED\n\n[Dialogue] Scout: Two bandits remain.", 1, true) ~= nil, "Includes INFORMATION GATHERED section with blank line and source tag")
    end)

    RunTest("Issue #488: Parchment and JournalDetailPane show [ ]/[X] checkboxes for required objectives and completionMessage", function()
        mockState.language = "en"
        mockState.loreReaderCalls = {}
        RPQuest.Locale:Initialize()
        local repo = RPQuest.QuestRepository
        local roles = RPQuest.Constants.QUEST_ROLE
        local lifecycles = RPQuest.Constants.QUEST_LIFECYCLE

        local quest = {
            id = 48801,
            title = "Investigate the Ruins",
            description = "Find the hidden trail.",
            parchmentEnabled = true,
            parchmentMedium = "scroll",
            role = roles.RECEIVED,
            lifecycle = lifecycles.RECEIVED,
            resolution = "accepted",
            completed = false,
            senderCharacterName = "Lady Laurent",
            mapName = "Glenumbra",
            completionMessage = "  The ruins are safe once more.  ",
            targets = {
                { name = "Cultist", currentCount = 0, requiredCount = 2 },
            },
            discoveries = {
                { message = "Bloodstains on the altar.", required = true, discovered = false },
            },
            dialogues = {
                { npcName = "Captain Velez", response = "Proceed with caution.", required = true, executed = false },
            },
        }

        -- 1. Pending required objectives in parchment (completionMessage hidden while incomplete)
        RPQuest.Announcements:ShowQuestParchment(quest, { autoOpen = false })
        local pendingBody = mockState.loreReaderCalls[1].body
        local expectedSep = string.format("|t400:4:%s|t", RPQuest.Constants.UI.DIVIDER_TEXTURE)
        AssertTrue(pendingBody:find("Find the hidden trail.\n\n" .. expectedSep .. "\n\nFrom: Lady Laurent\nLocation: Glenumbra", 1, true) == 1, "Parchment places From and Location first in the quest info block")
        AssertTrue(pendingBody:find("[ ] Eliminate Cultist: 0 / 2", 1, true) ~= nil, "Parchment shows [ ] for pending target")
        AssertTrue(pendingBody:find("From: Lady Laurent\nLocation: Glenumbra", 1, true) < pendingBody:find("[ ] Eliminate Cultist: 0 / 2", 1, true), "Sender and location appear before objectives")
        AssertTrue(pendingBody:find("[ ] Discovery #1", 1, true) ~= nil, "Parchment shows [ ] for pending required discovery")
        AssertTrue(pendingBody:find("[ ] Speak with Captain Velez", 1, true) ~= nil, "Parchment shows [ ] for pending required dialogue")
        AssertTrue(pendingBody:find("The ruins are safe once more.", 1, true) == nil, "Parchment hides completionMessage while quest is incomplete")

        -- 2. Pending required objectives in JournalDetailPane
        repo:Initialize({ nextId = 48802, quests = { quest } })
        RPQuest.JournalTab:Initialize()
        local tab = RPQuest.JournalTab
        tab.selectedQuestId = quest.id
        tab:Refresh()
        local pendingObjText = tab.detailObjText:GetText()
        AssertTrue(pendingObjText:find("[ ] Eliminate Cultist: 0 / 2", 1, true) ~= nil, "JournalDetailPane shows [ ] for pending target")
        AssertTrue(pendingObjText:find("[ ] Discovery #1", 1, true) ~= nil, "JournalDetailPane shows [ ] for pending required discovery")
        AssertTrue(pendingObjText:find("[ ] Speak with Captain Velez", 1, true) ~= nil, "JournalDetailPane shows [ ] for pending required dialogue")
        AssertTrue(pendingObjText:find("bullet.dds", 1, true) == nil, "JournalDetailPane replaces bullet icon with checkboxes")

        -- 3. Complete all objectives + quest -> [X] checkboxes and completionMessage in parchment
        local stored = repo:GetQuestById(quest.id)
        stored.targets[1].currentCount = 2
        stored.discoveries[1].discovered = true
        stored.dialogues[1].executed = true
        stored.completed = true
        stored.resolution = "completed"

        tab:Refresh()
        local doneObjText = tab.detailObjText:GetText()
        AssertTrue(doneObjText:find("[X] Eliminate Cultist: 2 / 2", 1, true) ~= nil, "JournalDetailPane updates target to [X]")
        AssertTrue(doneObjText:find("(Completed)", 1, true) == nil, "JournalDetailPane omits (Completed) suffix")
        AssertTrue(doneObjText:find("[X] Clue: Bloodstains on the altar.", 1, true) ~= nil, "JournalDetailPane updates discovery to [X] Clue")
        AssertTrue(doneObjText:find("[X] Speak with Captain Velez", 1, true) ~= nil, "JournalDetailPane updates dialogue to [X]")

        mockState.loreReaderCalls = {}
        RPQuest.Announcements:ShowQuestParchment(stored, { autoOpen = false })
        local doneBody = mockState.loreReaderCalls[1].body
        AssertTrue(doneBody:find("[X] Eliminate Cultist: 2 / 2", 1, true) ~= nil, "Parchment updates target to [X]")
        AssertTrue(doneBody:find("[X] Clue: Bloodstains on the altar.", 1, true) ~= nil, "Parchment updates discovery to [X] Clue")
        AssertTrue(doneBody:find("[X] Speak with Captain Velez", 1, true) ~= nil, "Parchment updates dialogue to [X]")
        AssertTrue(doneBody:find("MISSION COMPLETE\n\nThe ruins are safe once more.", 1, true) ~= nil, "Parchment shows completionMessage when quest is completed")
        AssertTrue(doneBody:find("From: Lady Laurent\nLocation: Glenumbra", 1, true) < doneBody:find("MISSION COMPLETE\n\nThe ruins are safe once more.", 1, true), "Sender and location appear before completionMessage")
    end)

    RunTest("Issue #402: Editor dialogue parchment controls and JournalDetailPane unlocked parchment re-read buttons", function()
        mockState.language = "en"
        mockState.loreReaderCalls = {}
        RPQuest.Locale:Initialize()
        local repo = RPQuest.QuestRepository
        local roles = RPQuest.Constants.QUEST_ROLE
        local statuses = RPQuest.Constants.QUEST_STATUS

        repo:Initialize({
            nextId = 2,
            quests = {
                {
                    id = 1,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Agent Notes",
                    description = "Gather intelligence.",
                    role = roles.RECEIVED,
                    status = statuses.ACTIVE,
                    dialogues = {
                        {
                            npcName = "Locked Contact",
                            zoneId = 381,
                            clue = "Ask",
                            response = "Here.",
                            parchmentEnabled = true,
                            parchmentTitle = "Hidden Ledger",
                            parchmentBody = "Should stay hidden until unlocked.",
                            parchmentMedium = "letter",
                            parchmentUnlocked = false,
                        },
                        {
                            npcName = "Unlocked Contact",
                            zoneId = 381,
                            clue = "Ask",
                            response = "Take this.",
                            parchmentEnabled = true,
                            parchmentTitle = "Decrypted Orders",
                            parchmentBody = "Strike the warehouse at dawn.",
                            parchmentMedium = "stone_tablet",
                            parchmentUnlocked = true,
                        },
                    },
                },
            },
        })

        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        -- 1. Editor controls update selected dialogue parchment fields
        tab:OpenCreateEditor()
        repo:AddDraftDialogue("Broker", 381, "Here is the deed.", "Ask for deed")
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()

        AssertTrue(tab.chkDlgParchmentEnabled ~= nil, "chkDlgParchmentEnabled created")
        AssertTrue(tab.dlgParchmentTitleEdit ~= nil, "dlgParchmentTitleEdit created")
        AssertTrue(tab.dlgParchmentBodyEdit ~= nil, "dlgParchmentBodyEdit created")
        AssertTrue(tab.dlgParchmentMediumComboBox ~= nil, "dlgParchmentMediumComboBox created")

        ZO_CheckButton_SetCheckState(tab.chkDlgParchmentEnabled, true)
        tab.chkDlgParchmentEnabled.toggleFunction(tab.chkDlgParchmentEnabled, true)
        tab.dlgParchmentTitleEdit:SetText("Harbor Deed")
        tab.dlgParchmentTitleEdit:GetHandler("OnTextChanged")(tab.dlgParchmentTitleEdit)
        tab.dlgParchmentBodyEdit:SetText("Signed by the guildmaster.")
        tab.dlgParchmentBodyEdit:GetHandler("OnTextChanged")(tab.dlgParchmentBodyEdit)

        local dlg = repo:GetDraft().dialogues[1]
        AssertEqual(dlg.parchmentEnabled, true, "Editor enables dialogue parchment")
        AssertEqual(dlg.parchmentTitle, "Harbor Deed", "Editor updates dialogue parchmentTitle")
        AssertEqual(dlg.parchmentBody, "Signed by the guildmaster.", "Editor updates dialogue parchmentBody")

        -- 2. JournalDetailPane shows only unlocked dialogue parchments and opens LORE_READER on click
        tab:SelectQuest(1)
        AssertEqual(tab.detailDlgParchmentsHeader:IsHidden(), false, "Unlocked parchments header visible")
        AssertEqual(tab.detailDlgParchmentButtons[1]:IsHidden(), false, "Unlocked parchment button 1 visible")
        AssertEqual(tab.detailDlgParchmentButtons[1]:GetText(), "Decrypted Orders", "Only unlocked parchment appears")
        AssertEqual(tab.detailDlgParchmentButtons[2]:IsHidden(), true, "Locked parchment not shown in button 2")

        tab.detailDlgParchmentButtons[1]:GetHandler("OnClicked")()
        AssertEqual(#mockState.loreReaderCalls, 1, "Clicking unlocked parchment button opens LORE_READER")
        AssertEqual(mockState.loreReaderCalls[1].title, "Decrypted Orders", "Re-read opens correct title")
        AssertEqual(mockState.loreReaderCalls[1].body, "Strike the warehouse at dawn.", "Re-read opens correct body")
        AssertEqual(mockState.loreReaderCalls[1].medium, BOOK_MEDIUM_STONE_TABLET, "Re-read opens correct medium")
    end)

    RunTest("Issue #406: Editor parchment dropdowns disabled when toggle is off or no dialogue selected", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:OpenCreateEditor()

        -- 1. Mission Settings: disabled when chkParchmentEnabled is unchecked
        AssertEqual(tab.parchmentMediumComboBox:IsEnabled(), false, "parchmentMediumComboBox disabled initially")
        AssertEqual(tab.parchmentMediumDropdown:IsMouseEnabled(), false, "parchmentMediumDropdown mouse disabled initially")
        AssertTrue(tab.parchmentMediumDropdown:GetAlpha() < 1, "parchmentMediumDropdown dimmed when disabled")
        AssertTrue(tab.lblParchmentMedium:GetAlpha() < 1, "lblParchmentMedium dimmed when disabled")

        -- 2. Enable, select "letter", disable, re-enable and verify selection preserved
        ZO_CheckButton_OnClicked(tab.chkParchmentEnabled)
        AssertEqual(tab.parchmentMediumComboBox:IsEnabled(), true, "parchmentMediumComboBox enabled when checked")
        AssertEqual(tab.parchmentMediumDropdown:IsMouseEnabled(), true, "parchmentMediumDropdown mouse enabled when checked")
        AssertEqual(tab.parchmentMediumDropdown:GetAlpha(), 1, "parchmentMediumDropdown opaque when enabled")
        AssertEqual(tab.lblParchmentMedium:GetAlpha(), 1, "lblParchmentMedium opaque when enabled")

        tab.parchmentMediumComboBox:SetSelectedItemByEval(function(item) return item.parchmentMedium == "letter" end)
        AssertEqual(repo:GetDraft().parchmentMedium, "letter", "Draft records selected parchmentMedium")

        ZO_CheckButton_OnClicked(tab.chkParchmentEnabled)
        AssertEqual(tab.parchmentMediumComboBox:IsEnabled(), false, "parchmentMediumComboBox disabled when unchecked")
        AssertEqual(tab.parchmentMediumDropdown:IsMouseEnabled(), false, "parchmentMediumDropdown mouse disabled when unchecked")
        AssertTrue(tab.lblParchmentMedium:GetAlpha() < 1, "lblParchmentMedium dimmed when unchecked")

        ZO_CheckButton_OnClicked(tab.chkParchmentEnabled)
        AssertEqual(tab.parchmentMediumComboBox:IsEnabled(), true, "parchmentMediumComboBox re-enabled")
        AssertEqual(tab.parchmentMediumComboBox:GetSelectedItemData().parchmentMedium, "letter", "Previous parchmentMedium preserved")

        -- 3. Dialogues: disabled when no dialogue selected
        AssertEqual(tab.dlgParchmentMediumComboBox:IsEnabled(), false, "dlgParchmentMediumComboBox disabled without dialogue")
        AssertEqual(tab.dlgParchmentMediumDropdown:IsMouseEnabled(), false, "dlgParchmentMediumDropdown mouse disabled without dialogue")
        AssertTrue(tab.dlgParchmentMediumDropdown:GetAlpha() < 1, "dlgParchmentMediumDropdown dimmed without dialogue")
        AssertTrue(tab.lblDlgParchmentMedium:GetAlpha() < 1, "lblDlgParchmentMedium dimmed without dialogue")

        -- 4. Add dialogue: disabled while unchecked, enabled when checked, preserves selection across toggle
        repo:AddDraftDialogue("Archivist", 381, "Read this.", "Ask")
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()
        AssertEqual(tab.dlgParchmentMediumComboBox:IsEnabled(), false, "dlgParchmentMediumComboBox disabled when dialogue toggle off")

        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        AssertEqual(tab.dlgParchmentMediumComboBox:IsEnabled(), true, "dlgParchmentMediumComboBox enabled when dialogue toggle on")
        AssertEqual(tab.dlgParchmentMediumDropdown:IsMouseEnabled(), true, "dlgParchmentMediumDropdown mouse enabled when dialogue toggle on")
        AssertEqual(tab.dlgParchmentMediumDropdown:GetAlpha(), 1, "dlgParchmentMediumDropdown opaque when enabled")
        AssertEqual(tab.lblDlgParchmentMedium:GetAlpha(), 1, "lblDlgParchmentMedium opaque when enabled")

        tab.dlgParchmentMediumComboBox:SetSelectedItemByEval(function(item) return item.parchmentMedium == "stone_tablet" end)
        AssertEqual(repo:GetDraft().dialogues[1].parchmentMedium, "stone_tablet", "Dialogue records selected parchmentMedium")

        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        AssertEqual(tab.dlgParchmentMediumComboBox:IsEnabled(), false, "dlgParchmentMediumComboBox disabled when dialogue toggle unchecked")
        AssertTrue(tab.lblDlgParchmentMedium:GetAlpha() < 1, "lblDlgParchmentMedium dimmed when dialogue toggle unchecked")

        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        AssertEqual(tab.dlgParchmentMediumComboBox:IsEnabled(), true, "dlgParchmentMediumComboBox re-enabled")
        AssertEqual(tab.dlgParchmentMediumComboBox:GetSelectedItemData().parchmentMedium, "stone_tablet", "Dialogue parchmentMedium preserved")
    end)

    RunTest("Issue #431: Dialogue dropdown syncs on add/remove/clear/required and collapses parchment fields", function()
        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:OpenCreateEditor()
        tab:SelectEditorTab("dialogue")

        local dialogueSec = tab.editorSectionsByKey["dialogue"]
        AssertEqual(tab.dialogueComboBox:IsEnabled(), false, "dialogueComboBox disabled when empty")
        AssertEqual(tab.dialogueComboBox:GetSelectedItem(), RPQuest.Locale:Get("DIALOGUE_NOT_CAPTURED"), "dialogueComboBox shows empty placeholder")
        AssertEqual(tab.btnRemoveDialogue:IsEnabled(), false, "btnRemoveDialogue disabled when empty")
        AssertEqual(tab.btnClearDialogues:IsEnabled(), false, "btnClearDialogues disabled when empty")

        -- Issue #481: Last NPC indicator sits above the + Last NPC row
        local _, _, _, _, _, lastNpcY = tab.lblLastNpc:GetAnchor(1)
        local _, _, _, _, _, addBtnY = tab.btnAddLastNpc:GetAnchor(1)
        AssertTrue(lastNpcY < addBtnY, "Last NPC label placed above + Last NPC row")

        -- Epic #566 Option B: 3-button horizontal switcher (Dialogue active by default, Vampire & Parchment hidden)
        tab:RefreshEditorPane()
        AssertTrue(tab.btnDlgMainAccordion ~= nil, "btnDlgMainAccordion exists")
        AssertTrue(tab.btnDlgVampireAccordion ~= nil, "btnDlgVampireAccordion exists")
        AssertTrue(tab.btnDlgParchmentAccordion ~= nil, "btnDlgParchmentAccordion exists")
        AssertEqual(tab.dlgMainIsOpen, true, "Dialogue sub-tab active by default")
        AssertEqual(tab.dlgMainBodyContainer:IsHidden(), false, "Dialogue sub-tab container visible initially")
        AssertEqual(tab.dlgVampireIsOpen, false, "Vampire sub-tab hidden by default")
        AssertEqual(tab.dlgVampireBodyContainer:IsHidden(), true, "Vampire sub-tab container hidden initially")
        AssertEqual(tab.dlgParchmentIsOpen, false, "Parchment sub-tab hidden by default")
        AssertEqual(tab.dlgParchmentBodyContainer:IsHidden(), true, "Parchment sub-tab container hidden initially")

        repo:SetLastInteractedNpc("Guard Lyra", 381)
        tab.btnAddLastNpc:GetHandler("OnClicked")()
        AssertEqual(tab.selectedDialogueIndex, 1, "Adding first NPC selects index 1")
        AssertEqual(tab.dialogueComboBox:IsEnabled(), true, "dialogueComboBox enabled after add")
        AssertEqual(tab.btnRemoveDialogue:IsEnabled(), true, "btnRemoveDialogue enabled after add")
        AssertEqual(tab.btnClearDialogues:IsEnabled(), true, "btnClearDialogues enabled after add")
        AssertTrue(tab.dialogueComboBox:GetSelectedItem():find("Guard Lyra", 1, true) ~= nil, "Dropdown shows Guard Lyra")

        repo:SetLastInteractedNpc("Scholar Vane", 381)
        tab.btnAddLastNpc:GetHandler("OnClicked")()
        AssertEqual(tab.selectedDialogueIndex, 2, "Adding second NPC selects latest index 2")
        AssertTrue(tab.dialogueComboBox:GetSelectedItem():find("Scholar Vane", 1, true) ~= nil, "Dropdown shows Scholar Vane")

        -- Verify Parchment compact 2-column row (Style + Title side-by-side, Body below)
        AssertTrue(tab.dlgParchmentHeaderBg ~= nil, "dlgParchmentHeaderBg created")
        local _, _, titleRelTo, _, titleOffsetX, titleOffsetY = tab.lblDlgParchmentTitle:GetAnchor(1)
        local _, _, bodyRelTo, _, _, bodyOffsetY = tab.lblDlgParchmentBody:GetAnchor(1)
        AssertEqual(titleRelTo, tab.lblDlgParchmentMedium, "Parchment Title label sits to the right of Parchment Style label")
        AssertTrue(titleOffsetX > 0 and titleOffsetY == 0, "Parchment Title shares compact horizontal row with Style")
        AssertEqual(bodyRelTo, tab.dlgParchmentMediumDropdown, "Parchment Body label anchors below Parchment Style dropdown")
        AssertTrue(bodyOffsetY > 0, "Parchment Body sits below Style/Title row")

        -- Epic #566 Option B: Clicking Parchment tab switches exclusively to Parchment panel
        tab.btnDlgParchmentAccordion:GetHandler("OnClicked")()
        AssertEqual(tab.dlgParchmentBodyContainer:IsHidden(), false, "Parchment container visible when selected")
        AssertEqual(tab.dlgMainBodyContainer:IsHidden(), true, "Dialogue container hidden when Parchment selected")
        AssertEqual(tab.dlgVampireBodyContainer:IsHidden(), true, "Vampire container hidden when Parchment selected")
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkDlgParchmentEnabled), false, "Selecting Parchment tab does not auto-check checkbox")

        -- Toggling checkbox enables/disables internal inputs without leaving Parchment tab
        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        AssertEqual(tab.dlgParchmentBodyContainer:IsHidden(), false, "Checking Parchment checkbox keeps Parchment tab visible")
        AssertEqual(tab.dlgParchmentMediumComboBox:IsEnabled(), true, "Parchment medium enabled when checkbox checked")
        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        AssertEqual(tab.dlgParchmentBodyContainer:IsHidden(), false, "Unchecking Parchment checkbox keeps Parchment tab visible")
        AssertEqual(tab.dlgParchmentMediumComboBox:IsEnabled(), false, "Parchment medium disabled when checkbox unchecked")

        -- Clicking Dialogue tab switches back cleanly
        tab.btnDlgMainAccordion:GetHandler("OnClicked")()
        AssertEqual(tab.dlgMainBodyContainer:IsHidden(), false, "Dialogue container visible when selected")
        AssertEqual(tab.dlgParchmentBodyContainer:IsHidden(), true, "Parchment container hidden when Dialogue selected")

        -- Switching between NPCs preserves accordion open/collapsed state
        tab.dialogueComboBox:SetSelectedItemByEval(function(item) return item.dialogueIndex == 1 end)
        AssertEqual(tab.selectedDialogueIndex, 1, "Dropdown switches selection to NPC 1")
        AssertEqual(tab.dlgParchmentBodyContainer:IsHidden(), true, "Parchment accordion stays collapsed when switching NPCs")

        -- Toggle Required updates step dropdown entry suffix
        ZO_CheckButton_OnClicked(tab.chkDialogueRequired)
        AssertTrue(tab.dialogueStepComboBox:GetSelectedItem():find("[Req]", 1, true) ~= nil, "Step dropdown adds [Req] when required toggled on")
        ZO_CheckButton_OnClicked(tab.chkDialogueRequired)
        AssertTrue(tab.dialogueStepComboBox:GetSelectedItem():find("[Req]", 1, true) == nil, "Step dropdown removes [Req] when required toggled off")

        -- Remove selected NPC 1 -> selects valid remaining index 1 (Scholar Vane)
        tab.btnRemoveDialogue:GetHandler("OnClicked")()
        AssertEqual(#repo:GetDraft().dialogues, 1, "btnRemoveDialogue removes selected dialogue")
        AssertEqual(tab.selectedDialogueIndex, 1, "Valid index selected after remove")

        -- Irreversible choice checkbox auto-creates pair and shows Option 2 / Response 2 inline
        ZO_CheckButton_OnClicked(tab.chkDlgIsChoice)
        AssertEqual(#repo:GetDraft().dialogues, 2, "Checking Irreversible choice auto-creates paired option B")
        AssertEqual(tab.lblDlgChoiceBClue:IsHidden(), false, "Option 2 label visible when Irreversible choice checked")
        AssertEqual(tab.dlgChoiceBClueBg:IsHidden(), false, "Option 2 edit box visible when Irreversible choice checked")
        AssertEqual(tab.lblDlgChoiceBResponse:IsHidden(), false, "Response 2 label visible when Irreversible choice checked")
        AssertEqual(tab.dlgChoiceBResponseBg:IsHidden(), false, "Response 2 edit box visible when Irreversible choice checked")
        AssertEqual(tab.lblInputClue:GetText(), RPQuest.Locale:Get("LABEL_DIALOGUE_CHOICE_A_OPTION"), "Option 1 label switches to numbered label")
        AssertEqual(tab.lblDlgResponse:GetText(), RPQuest.Locale:Get("LABEL_DIALOGUE_CHOICE_A_RESPONSE"), "Response 1 label switches to numbered label")
        -- Unchecking with empty option B prunes it cleanly
        ZO_CheckButton_OnClicked(tab.chkDlgIsChoice)
        AssertEqual(#repo:GetDraft().dialogues, 1, "Unchecking Irreversible choice prunes empty option B")
        AssertEqual(tab.dlgChoiceBClueBg:IsHidden(), true, "Option 2 edit box hidden after uncheck")
        AssertTrue(tab.dialogueComboBox:GetSelectedItem():find("Scholar Vane", 1, true) ~= nil, "Remaining NPC Scholar Vane selected")

        -- Clear all -> resets dropdown and buttons
        tab.btnClearDialogues:GetHandler("OnClicked")()
        AssertEqual(#repo:GetDraft().dialogues, 0, "btnClearDialogues clears all dialogues")
        AssertEqual(tab.selectedDialogueIndex, nil, "selectedDialogueIndex reset to nil")
        AssertEqual(tab.dialogueComboBox:IsEnabled(), false, "dialogueComboBox disabled after clear")
        AssertEqual(tab.btnRemoveDialogue:IsEnabled(), false, "btnRemoveDialogue disabled after clear")
        AssertEqual(tab.btnClearDialogues:IsEnabled(), false, "btnClearDialogues disabled after clear")
    end)

    RunTest("Issue #407: RPQuest:OnCycleParchmentsKeybind cycles quest and unlocked dialogue parchments and resets cleanly", function()
        mockState.language = "en"
        mockState.loreReaderCalls = {}
        SCENE_MANAGER:Hide("loreReaderDefault")
        SCENE_MANAGER:Hide("loreReaderCustomKeyboard")
        SCENE_MANAGER:Hide("questJournal")
        RPQuest.Locale:Initialize("en")
        RPQuest.Announcements:ResetParchmentCycle()

        AssertTrue(type(_G["SI_BINDING_NAME_RPQUEST_CYCLE_PARCHMENTS"]) == "string" and _G["SI_BINDING_NAME_RPQUEST_CYCLE_PARCHMENTS"] ~= "", "Binding string registered")

        local repo = RPQuest.QuestRepository
        local roles = RPQuest.Constants.QUEST_ROLE
        local statuses = RPQuest.Constants.QUEST_STATUS
        local resolutions = RPQuest.Constants.QUEST_RESOLUTION
        local tab = RPQuest.JournalTab
        local schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION
        repo:Initialize({
            nextId = 4,
            quests = {
                {
                    id = 1,
                    schemaVersion = schemaVersion,
                    title = "Empty Parchments",
                    description = "No main parchment.",
                    role = roles.RECEIVED,
                    status = statuses.ACTIVE,
                    resolution = resolutions.ACCEPTED,
                    parchmentEnabled = false,
                    targets = { { name = "Target", requiredCount = 1, currentCount = 0 } },
                    dialogues = {
                        {
                            npcName = "Scout",
                            zoneId = 381,
                            npcText = "Locked note",
                            playerOption = "Read",
                            parchmentEnabled = true,
                            parchmentUnlocked = false,
                            parchmentTitle = "Locked Note",
                            parchmentBody = "Should not show",
                            parchmentMedium = "note",
                        },
                    },
                },
                {
                    id = 2,
                    schemaVersion = schemaVersion,
                    title = "Main Scroll",
                    description = "Main quest narrative.",
                    role = roles.RECEIVED,
                    status = statuses.ACTIVE,
                    resolution = resolutions.ACCEPTED,
                    parchmentEnabled = true,
                    parchmentMedium = "letter",
                    targets = { { name = "Target", requiredCount = 1, currentCount = 0 } },
                    dialogues = {
                        {
                            npcName = "Informant",
                            zoneId = 381,
                            npcText = "First clue",
                            playerOption = "Take note",
                            parchmentEnabled = true,
                            parchmentUnlocked = true,
                            parchmentTitle = "First Note",
                            parchmentBody = "Clue 1",
                            parchmentMedium = "note",
                        },
                        {
                            npcName = "Hidden Contact",
                            zoneId = 381,
                            npcText = "Locked clue",
                            playerOption = "Ask",
                            parchmentEnabled = true,
                            parchmentUnlocked = false,
                            parchmentTitle = "Locked Clue",
                            parchmentBody = "Hidden",
                            parchmentMedium = "scroll",
                        },
                        {
                            npcName = "Commander",
                            zoneId = 381,
                            npcText = "Final orders",
                            playerOption = "Read orders",
                            parchmentEnabled = true,
                            parchmentUnlocked = true,
                            parchmentTitle = "Final Orders",
                            parchmentBody = "Clue 2",
                            parchmentMedium = "stone_tablet",
                        },
                    },
                },
                {
                    id = 3,
                    schemaVersion = schemaVersion,
                    title = "Single Note Quest",
                    description = "Only one parchment.",
                    role = roles.RECEIVED,
                    status = statuses.ACTIVE,
                    resolution = resolutions.ACCEPTED,
                    parchmentEnabled = true,
                    parchmentMedium = "scroll",
                    targets = { { name = "Target", requiredCount = 1, currentCount = 0 } },
                },
            },
        })

        -- 1. Quest with no available parchments (locked dialogue parchment only) -> no-op
        AssertEqual(repo:SetActiveQuest(1), true, "SetActiveQuest(1) succeeds")
        local okEmpty = RPQuest:OnCycleParchmentsKeybind()
        AssertEqual(okEmpty, false, "Keybind does nothing when no parchments are available")
        AssertEqual(#mockState.loreReaderCalls, 0, "LORE_READER not opened when no parchments available")

        -- 2. Quest with main parchment + 2 unlocked + 1 locked dialogue parchment
        AssertEqual(repo:SetActiveQuest(2), true, "SetActiveQuest(2) succeeds")

        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Press 1 opens main parchment")
        AssertEqual(#mockState.loreReaderCalls, 1, "Press 1 triggers LORE_READER")
        AssertEqual(mockState.loreReaderCalls[1].title, "Main Scroll", "Press 1 shows main quest parchment")
        AssertEqual(SCENE_MANAGER:IsShowing("loreReaderDefault"), true, "LORE_READER scene showing after press 1")

        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Press 2 opens first unlocked dialogue parchment")
        AssertEqual(#mockState.loreReaderCalls, 2, "Press 2 triggers LORE_READER")
        AssertEqual(mockState.loreReaderCalls[2].title, "First Note", "Press 2 shows first unlocked dialogue parchment")

        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Press 3 skips locked and opens second unlocked dialogue parchment")
        AssertEqual(#mockState.loreReaderCalls, 3, "Press 3 triggers LORE_READER")
        AssertEqual(mockState.loreReaderCalls[3].title, "Final Orders", "Press 3 shows second unlocked dialogue parchment")

        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Press 4 closes LORE_READER after last parchment")
        AssertEqual(#mockState.loreReaderCalls, 3, "Press 4 does not re-open LORE_READER")
        AssertEqual(SCENE_MANAGER:IsShowing("loreReaderDefault"), false, "LORE_READER hidden after cycle end")
        AssertEqual(RPQuest.Announcements._parchmentCycle.index, 0, "Cycle index reset after closing")

        -- 3. Manual close (ESC) mid-cycle resets index
        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Re-open parchment 1")
        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Advance to parchment 2")
        AssertEqual(RPQuest.Announcements._parchmentCycle.index, 2, "Cycle index is 2 before ESC")
        SCENE_MANAGER:Hide("loreReaderDefault")
        AssertEqual(RPQuest.Announcements._parchmentCycle.index, 0, "Cycle index resets when LORE_READER hides (ESC)")

        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Next press after ESC starts at parchment 1")
        AssertEqual(mockState.loreReaderCalls[#mockState.loreReaderCalls].title, "Main Scroll", "Starts again at main parchment")

        -- 4. Changing active quest mid-cycle resets to new quest's first parchment (single parchment quest)
        AssertEqual(repo:SetActiveQuest(3), true, "SetActiveQuest(3) succeeds")
        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Quest change opens new quest's parchment 1")
        AssertEqual(mockState.loreReaderCalls[#mockState.loreReaderCalls].title, "Single Note Quest", "Shows new active quest parchment")
        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Second press on 1-parchment quest hides LORE_READER")
        AssertEqual(SCENE_MANAGER:IsShowing("loreReaderDefault"), false, "LORE_READER hidden after 1-parchment cycle")

        -- 5. Selected quest in questJournal takes precedence while journal is open
        SCENE_MANAGER:Show("questJournal")
        tab.selectedQuestId = 2
        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Journal open cycles selected quest")
        AssertEqual(mockState.loreReaderCalls[#mockState.loreReaderCalls].title, "Main Scroll", "Shows selected quest main parchment")
        AssertEqual(SCENE_MANAGER:IsShowing("loreReaderCustomKeyboard"), true, "Uses custom keyboard lore reader scene from journal")
        AssertEqual(RPQuest:OnCycleParchmentsKeybind(), true, "Continues cycling selected quest even after loreReaderCustomKeyboard pushed")
        AssertEqual(mockState.loreReaderCalls[#mockState.loreReaderCalls].title, "First Note", "Shows selected quest dialogue parchment")
        SCENE_MANAGER:Hide("loreReaderCustomKeyboard")
        SCENE_MANAGER:Hide("questJournal")
        tab.selectedQuestId = nil
    end)

    RunTest("Issue #418: Editor Vampire Feed controls, Information Gathered journal section, and 7-locale coverage", function()
        local allLangs = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        local requiredKeys = {
            "CSA_VAMPIRE_REFUSAL_MESMERIZE",
            "CSA_VAMPIRE_REFUSAL_FEED",
            "OPT_DIALOGUE_VAMPIRE_ALT_ENABLED",
            "LABEL_DIALOGUE_VAMPIRE_ALT_TEXT",
            "LABEL_SPOKEN_DIALOGUES_HEADER",
        }
        for _, lang in ipairs(allLangs) do
            local tbl = RPQuest.Locales[lang]
            AssertTrue(type(tbl) == "table", "Locale table exists for " .. lang)
            for _, key in ipairs(requiredKeys) do
                AssertTrue(type(tbl[key]) == "string" and tbl[key] ~= "", "Missing locale key " .. key .. " in " .. lang)
            end
        end

        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        mockState.loreReaderCalls = {}
        mockState.alerts = {}

        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        tab.btnDlgMainAccordion:GetHandler("OnClicked")()
        tab:OpenCreateEditor()
        tab:SelectEditorTab("dialogue")
        repo:SetLastInteractedNpc("Merchant Valen", 381)
        tab.btnAddLastNpc:GetHandler("OnClicked")(tab.btnAddLastNpc)

        AssertEqual(tab.dlgVampireBodyContainer:IsHidden(), true, "Vampire body container hidden initially")
        AssertEqual(tab.dlgVampireAltTextBg:GetAlpha() < 1, true, "Vampire alt text disabled initially")
        ZO_CheckButton_SetCheckState(tab.chkDlgVampireAltEnabled, true)
        tab.chkDlgVampireAltEnabled.toggleFunction(tab.chkDlgVampireAltEnabled, true)
        tab:RefreshEditorPane()

        local draft = repo:GetDraft()
        AssertEqual(draft.dialogues[1].vampireAltEnabled, true, "Checkbox enables vampireAltEnabled on dialogue")
        AssertEqual(tab.dlgVampireIsOpen, false, "Vampire tab remains inactive when checkbox toggled")
        AssertEqual(tab.dlgVampireAltTextBg:GetAlpha(), 1, "Vampire alt text enabled when checkbox checked")

        tab.btnDlgVampireAccordion:GetHandler("OnClicked")()
        AssertEqual(tab.dlgVampireIsOpen, true, "Vampire tab activates when button clicked")
        AssertEqual(tab.dlgVampireBodyContainer:IsHidden(), false, "Vampire body container visible after button click")
        AssertEqual(tab.dlgMainBodyContainer:IsHidden(), true, "Main dialogue container hidden when Vampire tab active")

        tab.dlgVampireAltTextEdit:SetText("Hidden note behind the counter.")
        tab.dlgVampireAltTextEdit:GetHandler("OnTextChanged")(tab.dlgVampireAltTextEdit)
        AssertEqual(draft.dialogues[1].vampireAltText, "Hidden note behind the counter.", "EditBox updates vampireAltText")

        local saved = repo:SaveDraft("Vampire UI Test", "Verify detail Information Gathered.")
        local received = repo:ImportQuestFromCode(RPQuest.ShareCodec:EncodeQuest(saved), "@Master")
        repo:SetActiveQuest(received.id)
        repo:MarkDialogueTriggered(received.id, 1, { viaVampireAlt = true })

        tab:SelectQuest(received.id)
        AssertEqual(tab.detailDlgParchmentsHeader:IsHidden(), true, "Unlocked parchments header stays hidden for Feed clues")
        AssertEqual(tab.detailDialoguesHeader:IsHidden(), false, "Information Gathered header visible after Feed resolution")
        AssertTrue(string.find(tab.detailDialoguesHeader:GetText(), "INFORMATION GATHERED", 1, true) ~= nil, "Header uses Information GATHERED label without count")
        AssertEqual(string.find(tab.detailDialoguesHeader:GetText(), "(1)", 1, true), nil, "Header omits count")
        AssertTrue(string.find(tab.detailDialoguesText:GetText(), "Hidden note behind the counter.", 1, true) ~= nil, "Information Gathered displays Feed clue text")
        AssertEqual(#mockState.loreReaderCalls, 0, "LORE_READER is not opened for Feed clues")
    end)

    RunTest("Editor General tab expands Description textarea to 6 lines without overlapping controls (Issue #441)", function()
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab:OpenCreateEditor()

        local descH = tab.descBg:GetHeight()
        AssertTrue(descH >= 144 and descH <= 152, "descBg height accommodates 6 visible lines")
        AssertEqual(tab.descEdit:GetHeight(), descH - 8, "descEdit inner height matches backdrop padding")
        AssertTrue(tab.descEdit._scrollbar ~= nil, "descEdit retains multiline scrollbar")

        local _, _, _, _, _, descY = tab.descBg:GetAnchor(1)
        local _, _, _, _, _, lblRecY = tab.lblInputRecipient:GetAnchor(1)
        local _, _, _, _, _, recY = tab.recipientBg:GetAnchor(1)
        local _, _, _, _, _, lblRecCharY = tab.lblInputRecipientChar:GetAnchor(1)
        local _, _, _, _, _, recCharY = tab.recipientCharBg:GetAnchor(1)
        local _, _, _, _, _, lblSenderY = tab.lblInputSenderChar:GetAnchor(1)
        local _, _, _, _, _, senderY = tab.senderCharDropdown:GetAnchor(1)
        local _, _, _, _, _, lblIconY = tab.lblQuestIcon:GetAnchor(1)
        local _, _, _, _, _, iconY = tab.questIconDropdown:GetAnchor(1)

        AssertTrue(lblRecY >= descY + descH, "lblInputRecipient sits below expanded descBg")
        AssertEqual(lblRecCharY, lblRecY, "lblInputRecipientChar aligns with lblInputRecipient")
        AssertTrue(recY > lblRecY, "recipientBg sits below lblInputRecipient")
        AssertEqual(recCharY, recY, "recipientCharBg aligns with recipientBg")
        AssertTrue(lblSenderY >= recY + tab.recipientBg:GetHeight(), "lblInputSenderChar sits below recipientBg")
        AssertEqual(lblIconY, lblSenderY, "lblQuestIcon aligns with lblInputSenderChar")
        AssertTrue(senderY > lblSenderY, "senderCharDropdown sits below lblInputSenderChar")
        AssertEqual(iconY, senderY, "questIconDropdown aligns with senderCharDropdown")

        local generalSec = tab.editorSectionsByKey.general
        AssertTrue(generalSec.bodyHeight >= senderY + 28, "generalSec bodyHeight fits bottom dropdowns without clipping")
    end)

    RunTest("Issue #457: JournalDetailPane and LORE_READER display description line breaks and indentation", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        mockState.loreReaderCalls = {}
        mockState.alerts = {}

        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        local multiParaDesc = "    First paragraph.\n\n    Second paragraph.\n\n    Third paragraph.\n\n    Fourth paragraph."
        local q = repo:SaveDraft("Formatted Journal Quest", multiParaDesc)
        repo:LoadQuestIntoDraft(q.id)
        repo:UpdateDraftFields({ parchmentEnabled = true, parchmentMedium = "scroll" })
        RPQuest.QuestDraftStore:CommitDraftChanges(repo)

        tab:SelectQuest(q.id)
        tab:Refresh()

        AssertEqual(tab.detailDescBody:GetText(), multiParaDesc, "JournalDetailPane displays exact line breaks and indentation")
        AssertEqual(tab.detailDescBody:GetMaxLineCount(), nil, "JournalDetailPane description is not truncated at 5 lines")
        AssertTrue(tab.detailDescBody:GetHeight() > 104, "JournalDetailPane description height expands for multi-paragraph text")

        mockState.loreReaderCalls = {}
        local shown = RPQuest.Announcements:ShowQuestParchment(repo:GetQuestById(q.id))
        AssertEqual(shown, true, "ShowQuestParchment opens LORE_READER")
        AssertTrue(mockState.loreReaderCalls[1].body:find(multiParaDesc, 1, true) ~= nil, "LORE_READER receives exact description line breaks and indentation")
    end)

    RunTest("Issue #469: JournalDetailPane wraps long titles and anchors detailStatus dynamically", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        AssertEqual(tab.detailTitle:GetMaxLineCount(), 2, "detailTitle allows 2 lines")

        local prevGetTextHeight = tab.detailTitle.GetTextHeight
        tab.detailTitle.GetTextHeight = function(self)
            return (#(self:GetText() or "") > 35) and 62 or 30
        end

        local longTitle = "A Very Long Showcase Quest Title That Wraps Across Two Lines"
        local qNoIcon = repo:BuildQuestRecord(910, longTitle, "Desc", {
            { name = "Target", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2 }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        table.insert(repo.savedVars.quests, qNoIcon)
        repo._questById[910] = qNoIcon
        tab:SelectQuest(910)

        AssertEqual(tab.detailTitle:GetWidth(), 500, "detailTitle uses 500px width without icon")
        AssertEqual(tab.detailTitle:GetHeight(), 62, "detailTitle expands height for wrapped 2-line title")
        local ok, pt, relTo, relPt, sx, sy = tab.detailStatus:GetAnchor(1)
        AssertTrue(ok, "detailStatus has anchor")
        AssertEqual(pt, TOPLEFT, "detailStatus anchored at TOPLEFT")
        AssertEqual(relTo, tab.detailTitle, "detailStatus anchored to detailTitle")
        AssertEqual(relPt, BOTTOMLEFT, "detailStatus anchored to detailTitle BOTTOMLEFT")
        AssertEqual(sx, 0, "detailStatus X offset is 0 without icon")
        AssertEqual(sy, 8, "detailStatus Y offset is 8 below detailTitle")

        local qWithIcon = repo:BuildQuestRecord(911, longTitle, "Desc", {
            { name = "Target", currentCount = 0, requiredCount = 1 },
        }, { mapId = 1, zoneId = 2, icon = "search" }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        table.insert(repo.savedVars.quests, qWithIcon)
        repo._questById[911] = qWithIcon
        tab:SelectQuest(911)

        AssertEqual(tab.detailTitle:GetWidth(), 464, "detailTitle uses 464px width with icon")
        AssertEqual(tab.detailTitle:GetHeight(), 62, "detailTitle expands height for wrapped 2-line title with icon")
        local _, _, iconRelTo, iconRelPt, iconSx, iconSy = tab.detailStatus:GetAnchor(1)
        AssertEqual(iconRelTo, tab.detailTitle, "detailStatus stays anchored to detailTitle with icon")
        AssertEqual(iconRelPt, BOTTOMLEFT, "detailStatus anchored to detailTitle BOTTOMLEFT with icon")
        AssertEqual(iconSx, -36, "detailStatus compensates -36px X offset to stay aligned with detailIcon")
        AssertEqual(iconSy, 8, "detailStatus Y offset is 8 below detailTitle with icon")

        tab.detailTitle.GetTextHeight = prevGetTextHeight
    end)

    RunTest("Issue #475: Accordion section syncs with selected quest on SelectQuest and RestoreUiState while respecting manual ToggleSection", function()
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        local roles = RPQuest.Constants.QUEST_ROLE
        local res = RPQuest.Constants.QUEST_RESOLUTION

        local savedVars = repo:GetDefaults()
        savedVars.quests = {
            {
                id = 920,
                title = "Active Mission",
                description = "M",
                role = roles.RECEIVED,
                resolution = res.ACCEPTED,
                completed = false,
                targets = { { type = "npc", name = "Wolf", requiredCount = 1, currentCount = 0 } },
            },
        }
        savedVars.nextId = 921
        mockState.skipTutorialSeed = false
        repo:Initialize(savedVars)
        tab:Initialize()
        tab.panel:SetHidden(false)

        local showcaseQuest = nil
        for _, q in ipairs(repo:GetAllQuests()) do
            if q.isTutorial == true then
                showcaseQuest = q
                break
            end
        end
        AssertTrue(showcaseQuest ~= nil, "Showcase quest seeded")

        -- 1. SelectQuest switches accordion from missions to showcase
        tab:SelectQuest(920)
        AssertEqual(tab.collapsedSections.missions, false, "Missions expanded when mission 920 selected")
        AssertEqual(tab.collapsedSections.showcase, true, "Showcase collapsed when mission 920 selected")

        tab:SelectQuest(showcaseQuest.id)
        AssertEqual(tab.collapsedSections.showcase, false, "Showcase expands automatically on SelectQuest")
        AssertEqual(tab.collapsedSections.missions, true, "Missions collapses automatically when selecting Showcase quest")
        AssertEqual(repo:GetJournalUiState().lastSectionKey, "showcase", "lastSectionKey updated to showcase")

        -- 2. Manual ToggleSection is respected without changing selectedQuestId
        tab:ToggleSection("missions")
        AssertEqual(tab.collapsedSections.missions, false, "Manual ToggleSection opens missions")
        AssertEqual(tab.collapsedSections.showcase, true, "Manual ToggleSection collapses showcase")
        AssertEqual(tab.selectedQuestId, showcaseQuest.id, "Manual ToggleSection keeps selectedQuestId unchanged")
        tab:Refresh()
        AssertEqual(tab.collapsedSections.missions, false, "Refresh preserves manual ToggleSection expansion")

        -- 3. RestoreUiState syncs accordion to lastSelectedQuestId even if lastSectionKey is stale
        savedVars.uiState.lastSelectedQuestId = showcaseQuest.id
        savedVars.uiState.lastSectionKey = "missions"
        tab:RestoreUiState()
        tab:Refresh()
        AssertEqual(tab.selectedQuestId, showcaseQuest.id, "RestoreUiState keeps Showcase quest selected")
        AssertEqual(tab.collapsedSections.showcase, false, "RestoreUiState expands Showcase section for selected Showcase quest")
        AssertEqual(tab.collapsedSections.missions, true, "RestoreUiState collapses stale missions section")
        mockState.skipTutorialSeed = true
    end)

    RunTest("Issue #484: Editor discovery parchment controls, DetailPane re-read, and CycleQuestParchments", function()
        local repo = RPQuest.QuestRepository
        local roles = RPQuest.Constants.QUEST_ROLE
        local statuses = RPQuest.Constants.QUEST_STATUS
        repo:Initialize({
            nextId = 10,
            quests = {
                {
                    id = 1,
                    schemaVersion = RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION,
                    title = "Discovery Lore",
                    description = "Main quest.",
                    role = roles.RECEIVED,
                    status = statuses.ACTIVE,
                    parchmentEnabled = false,
                    discoveries = {
                        {
                            zoneId = 381,
                            worldX = 1000,
                            worldY = 0,
                            worldZ = 2000,
                            mapId = 32,
                            x = 0.5,
                            y = 0.5,
                            radius = 800,
                            message = "Locked spot",
                            parchmentEnabled = true,
                            parchmentTitle = "Locked Note",
                            parchmentBody = "Hidden",
                            parchmentMedium = "letter",
                            parchmentUnlocked = false,
                        },
                        {
                            zoneId = 381,
                            worldX = 3000,
                            worldY = 0,
                            worldZ = 4000,
                            mapId = 32,
                            x = 0.6,
                            y = 0.6,
                            radius = 800,
                            message = "Unlocked spot",
                            parchmentEnabled = true,
                            parchmentTitle = "Scout Report",
                            parchmentBody = "All clear.",
                            parchmentMedium = "stone_tablet",
                            parchmentUnlocked = true,
                        },
                    },
                },
            },
        })

        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        -- 1. Editor controls update selected discovery parchment fields
        tab:OpenCreateEditor()
        repo:AddDraftDiscoveryPoint({
            zoneId = 381,
            worldX = 5000,
            worldY = 0,
            worldZ = 6000,
            mapId = 32,
            x = 0.4,
            y = 0.4,
            radius = 800,
            message = "Old shrine",
        })
        tab.selectedDiscoveryIndex = 1
        tab:RefreshEditorPane()

        AssertTrue(tab.chkDiscParchmentEnabled ~= nil, "chkDiscParchmentEnabled created")
        AssertTrue(tab.discParchmentTitleEdit ~= nil, "discParchmentTitleEdit created")
        AssertTrue(tab.discParchmentBodyEdit ~= nil, "discParchmentBodyEdit created")
        AssertTrue(tab.discParchmentMediumComboBox ~= nil, "discParchmentMediumComboBox created")

        ZO_CheckButton_SetCheckState(tab.chkDiscParchmentEnabled, true)
        tab.chkDiscParchmentEnabled.toggleFunction(tab.chkDiscParchmentEnabled, true)
        tab.discParchmentTitleEdit:SetText("Shrine Inscription")
        tab.discParchmentTitleEdit:GetHandler("OnTextChanged")(tab.discParchmentTitleEdit)
        tab.discParchmentBodyEdit:SetText("Carved in ancient stone.")
        tab.discParchmentBodyEdit:GetHandler("OnTextChanged")(tab.discParchmentBodyEdit)

        local disc = repo:GetDraft().discoveries[1]
        AssertEqual(disc.parchmentEnabled, true, "Editor enables discovery parchment")
        AssertEqual(disc.parchmentTitle, "Shrine Inscription", "Editor updates discovery parchmentTitle")
        AssertEqual(disc.parchmentBody, "Carved in ancient stone.", "Editor updates discovery parchmentBody")

        -- 2. JournalDetailPane shows unlocked discovery parchment and opens LORE_READER on click
        mockState.loreReaderCalls = {}
        tab:SelectQuest(1)
        AssertEqual(tab.detailDlgParchmentsHeader:IsHidden(), false, "Unlocked parchments header visible")
        AssertEqual(tab.detailDlgParchmentButtons[1]:IsHidden(), false, "Unlocked discovery parchment button visible")
        AssertEqual(tab.detailDlgParchmentButtons[1]:GetText(), "Scout Report", "Unlocked discovery parchment title shown")
        AssertEqual(tab.detailDlgParchmentButtons[2]:IsHidden(), true, "Locked discovery parchment hidden")

        tab.detailDlgParchmentButtons[1]:GetHandler("OnClicked")()
        AssertEqual(#mockState.loreReaderCalls, 1, "Clicking unlocked discovery parchment opens LORE_READER")
        AssertEqual(mockState.loreReaderCalls[1].title, "Scout Report", "DetailPane opens discovery parchment title")
        AssertEqual(mockState.loreReaderCalls[1].body, "All clear.", "DetailPane opens discovery parchment body")
        AssertEqual(mockState.loreReaderCalls[1].medium, BOOK_MEDIUM_STONE_TABLET, "DetailPane opens discovery parchment medium")

        -- 3. Announcements:GetAvailableParchments & CycleQuestParchments include unlocked discovery parchment
        local q1 = repo:GetQuestById(1)
        local avail = RPQuest.Announcements:GetAvailableParchments(q1)
        AssertEqual(#avail, 1, "GetAvailableParchments includes only unlocked discovery parchment")
        AssertEqual(avail[1].kind, "discovery", "Available parchment kind is discovery")

        repo:SetActiveQuest(1)
        mockState.loreReaderCalls = {}
        RPQuest.Announcements:ResetParchmentCycle()
        local cycled = RPQuest:OnCycleParchmentsKeybind()
        AssertEqual(cycled, true, "CycleQuestParchments opens unlocked discovery parchment")
        AssertEqual(#mockState.loreReaderCalls, 1, "CycleQuestParchments calls LORE_READER")
        AssertEqual(mockState.loreReaderCalls[1].title, "Scout Report", "CycleQuestParchments shows discovery parchment")
    end)

    RunTest("Issue #492: Parchment blank-line spacing, dialogue source tags (dialogue/feed/mesmerize), and Mission Complete header", function()
        local allLangs = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        local requiredKeys = {
            "LABEL_COMPLETION_MESSAGE_HEADER",
            "LABEL_SPOKEN_DIALOGUES_HEADER",
            "LABEL_DIALOGUE_SOURCE_DIALOGUE",
            "LABEL_DIALOGUE_SOURCE_FEED",
            "LABEL_DIALOGUE_SOURCE_MESMERIZE",
        }
        for _, lang in ipairs(allLangs) do
            local tbl = RPQuest.Locales[lang]
            AssertTrue(type(tbl) == "table", "Locale table exists for " .. lang)
            for _, key in ipairs(requiredKeys) do
                AssertTrue(type(tbl[key]) == "string" and tbl[key] ~= "", "Missing locale key " .. key .. " in " .. lang)
            end
            AssertEqual(tbl.LABEL_SPOKEN_DIALOGUES_HEADER:find("%d", 1, true), nil, "No %d counter in LABEL_SPOKEN_DIALOGUES_HEADER for " .. lang)
        end

        mockState.language = "en"
        mockState.loreReaderCalls = {}
        mockState.unitBuffs = {}
        RPQuest.Locale:Initialize("en")
        AssertEqual(RPQuest.Locale:Get("LABEL_COMPLETION_MESSAGE_HEADER"), "MISSION COMPLETE", "English completion header is MISSION COMPLETE")

        local repo = RPQuest.QuestRepository
        local roles = RPQuest.Constants.QUEST_ROLE
        local lifecycles = RPQuest.Constants.QUEST_LIFECYCLE
        repo:Initialize({
            nextId = 49202,
            activeQuestId = 49201,
            quests = {
                {
                    id = 49201,
                    title = "Night Whispers",
                    description = "Uncover the informants.",
                    parchmentEnabled = true,
                    parchmentMedium = "scroll",
                    role = roles.RECEIVED,
                    lifecycle = lifecycles.RECEIVED,
                    resolution = "accepted",
                    completed = true,
                    completionMessage = "Case closed.",
                    targets = {
                        { name = "Bandit", currentCount = 1, requiredCount = 2 },
                    },
                    discoveries = {
                        { message = "Torn ledger.", discovered = true },
                    },
                    dialogues = {
                        { npcName = "Guard", clue = "Ask", response = "Check the tavern.", executed = true },
                        { npcName = "Merchant", clue = "Ask", response = "I saw a shadow.", executed = true, executedMethod = "mesmerize" },
                        { npcName = "Cultist", clue = "Ask", response = "Normal reply", vampireAltEnabled = true, vampireAltText = "Secret vault.", vampireAltUnlocked = true, executed = true, executedMethod = "feed" },
                    },
                },
            },
        })

        local q = repo:GetQuestById(49201)
        RPQuest.Announcements:ShowQuestParchment(q, { autoOpen = false })
        local body = mockState.loreReaderCalls[1].body
        AssertTrue(body:find("[ ] Eliminate Bandit: 1 / 2\n\n[X] Clue: Torn ledger.", 1, true) ~= nil, "Parchment separates tasks/clues with blank line")
        AssertTrue(body:find("INFORMATION GATHERED\n\n[Dialogue] Guard: Check the tavern.\n\n[Mesmerize] Merchant: I saw a shadow.\n\n[Feed] Cultist: Secret vault.", 1, true) ~= nil, "Parchment shows source tags with Dialogue fallback and blank-line spacing")
        AssertTrue(body:find("MISSION COMPLETE\n\nCase closed.", 1, true) ~= nil, "Parchment shows MISSION COMPLETE header")

        RPQuest.JournalTab:Initialize()
        local tab = RPQuest.JournalTab
        tab:SelectQuest(49201)
        AssertEqual(tab.detailCompletionHeader:GetText(), "MISSION COMPLETE", "DetailPane completion header is MISSION COMPLETE")
        AssertTrue(tab.detailDialoguesHeader:GetText():find("INFORMATION GATHERED", 1, true) ~= nil, "DetailPane header shows INFORMATION GATHERED without count")
        local detailBody = tab.detailDialoguesText:GetText()
        AssertTrue(detailBody:find("[Dialogue]", 1, true) ~= nil, "DetailPane shows Dialogue tag fallback")
        AssertTrue(detailBody:find("[Mesmerize]", 1, true) ~= nil, "DetailPane shows Mesmerize tag")
        AssertTrue(detailBody:find("[Feed]", 1, true) ~= nil, "DetailPane shows Feed tag")
        AssertTrue(detailBody:find("\n\n", 1, true) ~= nil, "DetailPane separates Information Gathered entries with blank line")

        -- DialogueInjector records mesmerize when NPC has STATUS_EFFECT_TYPE_MESMERIZE buff
        local savedNpcQuest = {
            id = 49203,
            title = "Mesmerize Test",
            role = roles.RECEIVED,
            lifecycle = lifecycles.RECEIVED,
            resolution = "accepted",
            dialogues = {
                { npcName = "Suspicious Banker", clue = "Question", response = "The key is under the rug.", zoneId = 0 },
            },
        }
        repo:Initialize({ nextId = 49204, activeQuestId = 49203, quests = { savedNpcQuest } })
        local capturedCallback = nil
        _G.ZO_Interaction = {
            PopulateChatterOptions = function(selfObj)
                selfObj:FinalizeChatterOptions(0)
                return 0, nil
            end,
            PopulateChatterOption = function(_, _, cb) capturedCallback = cb end,
            FinalizeChatterOptions = function(_, count) return count end,
        }
        RPQuest.DialogueInjector:InstallHooks()
        mockState.interactName = "Suspicious Banker"
        mockState.unitBuffs = {
            interact = {
                { statusEffectType = STATUS_EFFECT_TYPE_MESMERIZE, iconFilename = "/esoui/art/icons/ability_vampire_mesmerize.dds" },
            },
        }
        _G.ZO_Interaction:PopulateChatterOptions(0, false)
        AssertTrue(type(capturedCallback) == "function", "DialogueInjector injects option for mesmerized NPC")
        capturedCallback()
        local updated = repo:GetQuestById(49203)
        AssertEqual(updated.dialogues[1].executedMethod, "mesmerize", "DialogueInjector records mesmerize method on mesmerized NPC")
        mockState.interactName = nil
        mockState.unitBuffs = {}
        _G.ZO_Interaction = nil
    end)

    RunTest("Issue #493: Refresh syncs expanded section to selected showcase quest while missions has quests", function()
        local repo = RPQuest.QuestRepository
        local tab = RPQuest.JournalTab
        local roles = RPQuest.Constants.QUEST_ROLE
        local res = RPQuest.Constants.QUEST_RESOLUTION

        local savedVars = repo:GetDefaults()
        savedVars.quests = {
            {
                id = 49301,
                title = "Active Mission",
                description = "M",
                role = roles.RECEIVED,
                resolution = res.ACCEPTED,
                completed = false,
                targets = { { type = "npc", name = "Wolf", requiredCount = 1, currentCount = 0 } },
            },
        }
        savedVars.nextId = 49302
        mockState.skipTutorialSeed = false
        repo:Initialize(savedVars)
        tab:Initialize()
        tab.panel:SetHidden(false)

        local showcaseQuest = nil
        for _, q in ipairs(repo:GetAllQuests()) do
            if q.isTutorial == true then
                showcaseQuest = q
                break
            end
        end
        AssertTrue(showcaseQuest ~= nil, "Showcase quest seeded")
        showcaseQuest.completed = true

        -- Simulate stale open missions section while selectedQuestId is the completed showcase quest
        tab._manualSectionKey = nil
        tab.selectedQuestId = showcaseQuest.id
        tab.collapsedSections = {
            showcase = true,
            missions = false,
            pending = true,
            preparing = true,
            sent = true,
            completed = true,
        }
        tab:Refresh()
        AssertEqual(tab.collapsedSections.showcase, false, "Refresh expands showcase section for selected showcase quest")
        AssertEqual(tab.collapsedSections.missions, true, "Refresh collapses stale missions section")

        -- Manual ToggleSection overrides during the same interaction
        tab:ToggleSection("missions")
        AssertEqual(tab.collapsedSections.missions, false, "Manual ToggleSection opens missions")
        tab:Refresh()
        AssertEqual(tab.collapsedSections.missions, false, "Refresh preserves manual ToggleSection during interaction")

        -- Closing panel resets manual override so next Refresh re-syncs to selectedQuestId
        tab.panel:GetHandler("OnHide")()
        tab.panel:SetHidden(false)
        tab:Refresh()
        AssertEqual(tab.collapsedSections.showcase, false, "Reopening journal re-syncs expanded section to selected showcase quest")
        AssertEqual(tab.collapsedSections.missions, true, "Reopening journal collapses missions section")
        mockState.skipTutorialSeed = true
    end)

    RunTest("Issue #496: Parchment renders full-width texture separators between all present groups and uppercase completion headers", function()
        local uppercaseExpectations = {
            en = "MISSION COMPLETE",
            es = "MISIÓN COMPLETADA",
            de = "MISSION ABGESCHLOSSEN",
            fr = "MISSION TERMINÉE",
            ru = "МИССИЯ ВЫПОЛНЕНА",
        }
        for lang, expected in pairs(uppercaseExpectations) do
            AssertEqual(RPQuest.Locales[lang].LABEL_COMPLETION_MESSAGE_HEADER, expected, "Uppercase completion header for " .. lang)
        end

        mockState.language = "en"
        mockState.loreReaderCalls = {}
        RPQuest.Locale:Initialize("en")

        local expectedSep = string.format("|t400:4:%s|t", RPQuest.Constants.UI.DIVIDER_TEXTURE)
        local roles = RPQuest.Constants.QUEST_ROLE
        local lifecycles = RPQuest.Constants.QUEST_LIFECYCLE
        local repo = RPQuest.QuestRepository
        repo:Initialize({
            nextId = 49603,
            activeQuestId = 49601,
            quests = {
                {
                    id = 49601,
                    title = "Full Parchment",
                    description = "Investigate the ruins.",
                    senderCharacterName = "Lady Laurent",
                    mapName = "Glenumbra",
                    parchmentEnabled = true,
                    parchmentMedium = "scroll",
                    role = roles.RECEIVED,
                    lifecycle = lifecycles.RECEIVED,
                    resolution = "completed",
                    completed = true,
                    completionMessage = "Ruins cleared.",
                    discoveries = {
                        { message = "Hidden altar.", discovered = true },
                    },
                    dialogues = {
                        { npcName = "Scout", clue = "Ask", response = "Check the crypt.", executed = true },
                    },
                },
                {
                    id = 49602,
                    title = "Sparse Parchment",
                    description = "Brief order.",
                    parchmentEnabled = true,
                    parchmentMedium = "note",
                    role = roles.RECEIVED,
                    lifecycle = lifecycles.RECEIVED,
                    resolution = "completed",
                    completed = true,
                    completionMessage = "Done.",
                },
            },
        })

        RPQuest.Announcements:ShowQuestParchment(repo:GetQuestById(49601), { autoOpen = false })
        local fullBody = mockState.loreReaderCalls[1].body
        AssertTrue(fullBody:find("---", 1, true) == nil, "Plain ASCII --- separator is replaced by full-width texture")
        local expectedFull = "Investigate the ruins."
            .. "\n\n" .. expectedSep .. "\n\n"
            .. "From: Lady Laurent\nLocation: Glenumbra"
            .. "\n\n" .. expectedSep .. "\n\n"
            .. "[X] Clue: Hidden altar."
            .. "\n\n" .. expectedSep .. "\n\n"
            .. "INFORMATION GATHERED\n\n[Dialogue] Scout: Check the crypt."
            .. "\n\n" .. expectedSep .. "\n\n"
            .. "MISSION COMPLETE\n\nRuins cleared."
        AssertEqual(fullBody, expectedFull, "Full-width separator appears between description and all 4 present groups")

        mockState.loreReaderCalls = {}
        RPQuest.Announcements:ShowQuestParchment(repo:GetQuestById(49602), { autoOpen = false })
        local sparseBody = mockState.loreReaderCalls[1].body
        local expectedSparse = "Brief order."
            .. "\n\n" .. expectedSep .. "\n\n"
            .. "MISSION COMPLETE\n\nDone."
        AssertEqual(sparseBody, expectedSparse, "Sparse parchment omits missing groups without duplicate separators")
    end)

    RunTest("Epic #566: DetailPane clean metadata/buttons/scroll height and Editor progressive disclosure", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        local prevScrollChild = tab.detailScrollChild
        local scrollH = 0
        tab.detailScrollChild = {
            SetDimensions = function(_, _, h) scrollH = h end,
            GetHeight = function() return scrollH end,
        }

        -- 1. Editor progressive disclosure when empty (0 targets, 0 dialogues, unchecked parchments & vampire)
        tab:OpenCreateEditor()
        AssertEqual(tab.lblAreaSize:IsHidden(), true, "Target area size hidden when 0 targets")
        AssertEqual(tab.btnCaptureTargetLoc:IsHidden(), true, "Capture Target Loc hidden when 0 targets")
        AssertEqual(tab.lblTargetCustomMsg:IsHidden(), true, "Target custom msg hidden when 0 targets")
        AssertEqual(tab.lblParchmentMedium:IsHidden(), true, "Presentation parchment style hidden when unchecked")
        AssertEqual(tab.parchmentMediumDropdown:IsHidden(), true, "Presentation parchment dropdown hidden when unchecked")
        AssertEqual(tab.clueEdit._disabled, true, "Dialogue option edit disabled when 0 NPCs")
        AssertEqual(tab.dlgResponseEdit._disabled, true, "Dialogue response edit disabled when 0 NPCs")
        AssertEqual(tab.lblDlgVampireAltText:IsHidden(), true, "Vampire feed text hidden when unchecked")
        AssertEqual(tab.lblDlgParchmentMedium:IsHidden(), true, "Dialogue parchment style hidden when unchecked")
        AssertEqual(tab.lblWorldProfileStatus:GetWidth(), 390, "WorldProfileStatus width stays clear of ModeBar")

        -- Capturing a target reveals target controls; enabling presentation parchment reveals dropdown
        repo:SetDraftCapturedTarget({ targetName = "Bandit", mapId = 1, zoneId = 381, mapName = "Auridon", targetX = 0.4, targetY = 0.4 })
        ZO_CheckButton_OnClicked(tab.chkParchmentEnabled)
        tab:RefreshEditorPane()
        AssertEqual(tab.lblAreaSize:IsHidden(), false, "Target area size shown once target captured")
        AssertEqual(tab.btnCaptureTargetLoc:IsHidden(), false, "Capture Target Loc shown once target captured")
        AssertEqual(tab.lblParchmentMedium:IsHidden(), false, "Presentation parchment style shown when checked")
        AssertEqual(tab.parchmentMediumDropdown:IsHidden(), false, "Presentation parchment dropdown shown when checked")

        -- 2. Saved untouched draft without recipientCharacterName hides To:, hides Reset, puts Send Quest in Row 2 Col 1, and avoids phantom scroll overflow
        local saved = repo:SaveDraft("Clean Detail Draft", "Short story.")
        tab:SelectQuest(saved.id)
        tab:Refresh()
        AssertEqual(tab.detailTo:IsHidden(), true, "Detail To: hidden when recipientCharacterName is empty")
        local _, _, locRelTo = tab.detailLocation:GetAnchor(1)
        AssertEqual(locRelTo, tab.detailFrom, "Detail Location anchors directly below From: when To: is hidden")
        AssertEqual(tab.btnReset:IsHidden(), true, "Untouched prepared draft hides Reset button")
        local _, _, sendRelTo, _, sendOffX = tab.btnSendDirect:GetAnchor(1)
        AssertEqual(sendRelTo, tab.btnActivate, "Send Quest anchors directly below Row 1 Col 1 button")
        AssertEqual(sendOffX, 0, "Send Quest occupies primary left column")
        AssertTrue(tab.detailScrollChild:GetHeight() < 680, "Short quest content height stays compact with immersion section")

        -- Testing the prepared quest reveals Reset
        repo:SetActiveQuest(saved.id)
        tab:Refresh()
        AssertEqual(tab.btnReset:IsHidden(), false, "Active testing prepared quest reveals Reset button")
        repo:SetActiveQuest(nil)
        tab.detailScrollChild = prevScrollChild
    end)

    RunTest("Issue #571: DetailPane wraps long detailStatus warnings and resizes height dynamically", function()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")
        local repo = RPQuest.QuestRepository
        repo:Initialize(repo:GetDefaults())
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)

        local origNumZones = mockState.numZones
        local origZoneIdToIndex = mockState.zoneIdToIndex
        local origPoisPerZone = mockState.poisPerZone
        local origLockedZones = mockState.lockedZones
        local origDiscoveredPois = mockState.discoveredPois

        mockState.numZones = 3
        mockState.zoneIdToIndex = { [202] = 2 }
        mockState.poisPerZone = { [2] = 3 }
        mockState.lockedZones = {}
        mockState.discoveredPois = { [2] = { [1] = false } }

        AssertEqual(tab.detailStatus:GetWrapMode(), TEXT_WRAP_MODE_TRUNCATE, "detailStatus explicitly enables word wrapping")
        AssertEqual(tab.detailStatus:GetWidth(), 500, "detailStatus stays within panel width clear of scrollbar")

        local function AddReceivedQuest(id, masterPoiCompleted)
            local q = repo:BuildQuestRecord(id, "Phasing Warning " .. id, "Desc", {
                { name = "Guard", zoneId = 202, poiIndex = 1, masterPoiCompleted = masterPoiCompleted, currentCount = 0, requiredCount = 1 },
            }, { mapId = 1, zoneId = 202 }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
            table.insert(repo.savedVars.quests, q)
            repo._questById[id] = q
            return q
        end

        AddReceivedQuest(57101, false)
        tab:SelectQuest(57101)
        tab:Refresh()
        local shortHeight = tab.detailStatus:GetHeight()

        AddReceivedQuest(57102, true)
        tab:SelectQuest(57102)
        tab:Refresh()
        local warning = RPQuest.Locale:Get("PREFLIGHT_WARN_PHASING_MISMATCH")
        AssertTrue(tab.detailStatus:GetText():find(warning, 1, true) ~= nil, "detailStatus keeps full phasing mismatch warning text")
        local longHeight = tab.detailStatus:GetHeight()
        AssertTrue(longHeight > shortHeight, "detailStatus height grows for wrapped warning text")
        AssertTrue(longHeight > 48, "detailStatus height accounts for soft-wrapped lines beyond explicit newlines")
        AssertEqual(tab.detailStatus:GetWidth(), 500, "wrapped status keeps constrained width")

        local fromOk, fromPt, fromRelTo, fromRelPt, fromOffX, fromOffY = tab.detailFrom:GetAnchor(1)
        AssertTrue(fromOk, "detailFrom has anchor")
        AssertEqual(fromPt, TOPLEFT, "detailFrom anchored at TOPLEFT")
        AssertEqual(fromRelTo, tab.detailStatus, "detailFrom anchors below detailStatus")
        AssertEqual(fromRelPt, BOTTOMLEFT, "detailFrom uses detailStatus BOTTOMLEFT")
        AssertEqual(fromOffX, 0, "detailFrom X offset is 0")
        AssertEqual(fromOffY, 6, "detailFrom keeps 6px gap after resized status")

        local locOk, locPt, locRelTo, locRelPt, locOffX, locOffY = tab.detailLocation:GetAnchor(1)
        AssertTrue(locOk, "detailLocation has anchor")
        AssertEqual(locPt, TOPLEFT, "detailLocation anchored at TOPLEFT")
        AssertEqual(locRelTo, tab.detailFrom, "detailLocation anchors below detailFrom when no recipient")
        AssertEqual(locRelPt, BOTTOMLEFT, "detailLocation uses detailFrom BOTTOMLEFT")
        AssertEqual(locOffX, 0, "detailLocation X offset is 0")
        AssertEqual(locOffY, 10, "detailLocation keeps 10px gap after From label")

        local prevGetTextHeight = tab.detailStatus.GetTextHeight
        local observed = {}
        tab.detailStatus.GetTextHeight = function(self)
            observed.width = self:GetWidth()
            observed.height = self:GetHeight()
            observed.text = self:GetText()
            return 72
        end
        tab:SelectQuest(57102)
        tab:Refresh()
        AssertEqual(observed.width, 500, "GetTextHeight runs after resetting status width")
        AssertEqual(observed.height, 0, "GetTextHeight runs with status height reset to 0")
        AssertTrue(observed.text and observed.text:find(warning, 1, true) ~= nil, "GetTextHeight runs after status text is set")
        AssertEqual(tab.detailStatus:GetHeight(), 84, "measured status height adds 12px vertical slack")
        tab.detailStatus.GetTextHeight = prevGetTextHeight

        local recipientQuest = AddReceivedQuest(57103, true)
        recipientQuest.recipientCharacterName = "Lady Laurent"
        tab:SelectQuest(57103)
        tab:Refresh()
        AssertEqual(tab.detailTo:IsHidden(), false, "detailTo visible when recipientCharacterName is set")
        local toOk, toPt, toRelTo, toRelPt, toOffX, toOffY = tab.detailTo:GetAnchor(1)
        AssertTrue(toOk, "detailTo has anchor")
        AssertEqual(toPt, TOPLEFT, "detailTo anchored at TOPLEFT")
        AssertEqual(toRelTo, tab.detailFrom, "detailTo anchors below detailFrom")
        AssertEqual(toRelPt, BOTTOMLEFT, "detailTo uses detailFrom BOTTOMLEFT")
        AssertEqual(toOffX, 0, "detailTo X offset is 0")
        AssertEqual(toOffY, 6, "detailTo keeps 6px gap after From label")
        local recipientLocOk, recipientLocPt, recipientLocRelTo, recipientLocRelPt, recipientLocOffX, recipientLocOffY = tab.detailLocation:GetAnchor(1)
        AssertTrue(recipientLocOk, "detailLocation has anchor with recipient")
        AssertEqual(recipientLocPt, TOPLEFT, "detailLocation anchored at TOPLEFT with recipient")
        AssertEqual(recipientLocRelTo, tab.detailTo, "detailLocation anchors below detailTo when recipient exists")
        AssertEqual(recipientLocRelPt, BOTTOMLEFT, "detailLocation uses detailTo BOTTOMLEFT")
        AssertEqual(recipientLocOffX, 0, "detailLocation X offset is 0 with recipient")
        AssertEqual(recipientLocOffY, 10, "detailLocation keeps 10px gap after To label")

        mockState.numZones = origNumZones
        mockState.zoneIdToIndex = origZoneIdToIndex
        mockState.poisPerZone = origPoisPerZone
        mockState.lockedZones = origLockedZones
        mockState.discoveredPois = origDiscoveredPois
    end)


    RunTest("Issue #599: Deliver Parchment Option A/B selector and Vampire Feed scope label", function()
        local origLang = mockState.language
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:OpenCreateEditor()
        tab:SelectEditorTab("dialogue")

        repo:AddDraftDialogue("Choice NPC", 381, "Reply A", "Ask A")
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()
        ZO_CheckButton_OnClicked(tab.chkDlgIsChoice)
        local draft = repo:GetDraft()
        AssertEqual(#draft.dialogues, 2, "Choice group created option B")
        AssertEqual(draft.dialogues[1].choiceGroup, "1", "Option A has choiceGroup")
        AssertEqual(draft.dialogues[2].choiceGroup, "1", "Option B has choiceGroup")

        tab.btnDlgParchmentAccordion:GetHandler("OnClicked")()
        AssertEqual(tab.btnDlgParchmentOptionA:IsHidden(), false, "Option A selector visible on choice group")
        AssertEqual(tab.btnDlgParchmentOptionB:IsHidden(), false, "Option B selector visible on choice group")
        local _, _, _, _, _, enabledRowY = tab.dlgParchmentEnabledRow:GetAnchor(1)
        local _, _, _, _, _, medLblY = tab.lblDlgParchmentMedium:GetAnchor(1)
        AssertEqual(enabledRowY, 38, "Parchment enabled row shifts below selector")
        AssertEqual(medLblY, 66, "Parchment medium label shifts below selector")

        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        tab.dlgParchmentTitleEdit:SetText("Deed A")
        tab.dlgParchmentTitleEdit:GetHandler("OnTextChanged")(tab.dlgParchmentTitleEdit)
        tab.dlgParchmentMediumComboBox:SetSelectedItemByEval(function(item) return item.parchmentMedium == "letter" end)
        draft = repo:GetDraft()
        AssertEqual(draft.dialogues[1].parchmentEnabled, true, "Option A parchment enabled")
        AssertEqual(draft.dialogues[1].parchmentTitle, "Deed A", "Option A title written")
        AssertEqual(draft.dialogues[1].parchmentMedium, "letter", "Option A medium written")
        AssertTrue(draft.dialogues[2].parchmentEnabled ~= true, "Option B parchment untouched")

        tab:RefreshEditorPane()
        AssertTrue(tab.btnDlgParchmentOptionA:GetText():find("/esoui/art/cadwell/check.dds", 1, true) ~= nil, "Option A button shows active parchment check")
        AssertTrue(tab.btnDlgParchmentOptionB:GetText():find("/esoui/art/cadwell/check.dds", 1, true) == nil, "Option B button shows no check yet")

        tab.btnDlgParchmentOptionB:GetHandler("OnClicked")()
        AssertEqual(tab.dlgParchmentChoice, "B", "Selector switches parchment target to option B")
        AssertEqual(tab.selectedDialogueIndex, 1, "Selector does not change global step selection")
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkDlgParchmentEnabled), false, "Option B checkbox reflects its own state")
        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        tab.dlgParchmentTitleEdit:SetText("Deed B")
        tab.dlgParchmentTitleEdit:GetHandler("OnTextChanged")(tab.dlgParchmentTitleEdit)
        tab.dlgParchmentBodyEdit:SetText("Body B")
        tab.dlgParchmentBodyEdit:GetHandler("OnTextChanged")(tab.dlgParchmentBodyEdit)
        tab.dlgParchmentMediumComboBox:SetSelectedItemByEval(function(item) return item.parchmentMedium == "note" end)
        draft = repo:GetDraft()
        AssertEqual(draft.dialogues[2].parchmentEnabled, true, "Option B parchment enabled")
        AssertEqual(draft.dialogues[2].parchmentTitle, "Deed B", "Option B title written")
        AssertEqual(draft.dialogues[2].parchmentBody, "Body B", "Option B body written")
        AssertEqual(draft.dialogues[2].parchmentMedium, "note", "Option B medium written")
        AssertEqual(draft.dialogues[1].parchmentTitle, "Deed A", "Option A title preserved")
        AssertTrue(draft.dialogues[1].parchmentBody ~= "Body B", "Option A body preserved")
        AssertEqual(draft.dialogues[1].parchmentMedium, "letter", "Option A medium preserved")

        tab:RefreshEditorPane()
        AssertTrue(tab.btnDlgParchmentOptionA:GetText():find("/esoui/art/cadwell/check.dds", 1, true) ~= nil, "Option A button keeps active parchment check")
        AssertTrue(tab.btnDlgParchmentOptionB:GetText():find("/esoui/art/cadwell/check.dds", 1, true) ~= nil, "Option B button shows active parchment check")

        tab.btnDlgParchmentOptionA:GetHandler("OnClicked")()
        AssertEqual(tab.dlgParchmentTitleEdit:GetText(), "Deed A", "Switching back to Option A refreshes title")
        tab.dlgParchmentTitleEdit._focused = true
        tab.dlgParchmentBodyEdit._focused = true
        tab.dlgParchmentTitleEdit:SetText("STALE TITLE")
        tab.dlgParchmentBodyEdit:SetText("STALE BODY")
        tab.btnDlgParchmentOptionB:GetHandler("OnClicked")()
        AssertEqual(tab.dlgParchmentTitleEdit._focused, false, "Switching option blurs focused title edit")
        AssertEqual(tab.dlgParchmentBodyEdit._focused, false, "Switching option blurs focused body edit")
        AssertEqual(tab.dlgParchmentTitleEdit:GetText(), "Deed B", "Focused title edit refreshes to Option B text")
        AssertEqual(tab.dlgParchmentBodyEdit:GetText(), "Body B", "Focused body edit refreshes to Option B text")

        tab.btnDlgVampireAccordion:GetHandler("OnClicked")()
        AssertEqual(tab.lblDlgVampireScope:IsHidden(), false, "Vampire Feed scope label visible")
        AssertEqual(tab.lblDlgVampireScope:GetText(), RPQuest.Locale:Get("LABEL_DIALOGUE_VAMPIRE_SCOPE"), "Vampire Feed scope label text matches locale")
        local _, _, _, _, _, vampEditY = tab.dlgVampireAltTextBg:GetAnchor(1)
        AssertTrue(tab.dlgVampireBodyContainer:GetHeight() >= vampEditY + RPQuest.JournalWidgets.MULTILINE_EDIT_HEIGHT, "Vampire container fits scope label and fields")

        tab.selectedDialogueIndex = 2
        tab:RefreshEditorPane()
        AssertEqual(ZO_CheckButton_IsEnabled(tab.chkDlgIsChoice), true, "Irreversible choice remains enabled when mission only has choiceGroup")
        ZO_CheckButton_OnClicked(tab.chkDlgVampireAltEnabled)
        draft = repo:GetDraft()
        AssertTrue(draft.dialogues[1].vampireAltEnabled ~= true, "Vampire Feed disabled while mission has choiceGroup")
        AssertTrue(draft.dialogues[2].vampireAltEnabled ~= true, "Vampire Feed not written to option B")

        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()
        ZO_CheckButton_OnClicked(tab.chkDlgIsChoice)
        tab:RefreshEditorPane()
        AssertEqual(tab.btnDlgParchmentOptionA:IsHidden(), true, "Option A selector hidden without choice group")
        AssertEqual(tab.btnDlgParchmentOptionB:IsHidden(), true, "Option B selector hidden without choice group")
        AssertEqual(tab.dlgParchmentChoice, "A", "Parchment selector resets to option A")
        local _, _, _, _, _, restoredRowY = tab.dlgParchmentEnabledRow:GetAnchor(1)
        AssertEqual(restoredRowY, 6, "Parchment enabled row restores baseline position")

        tab.dlgParchmentChoice = "B"
        RPQuest.JournalActions:PopulateEditorInputsFromDraft(tab, repo:GetDraft(), false)
        AssertEqual(tab.dlgParchmentChoice, "A", "PopulateEditorInputsFromDraft resets parchment option selector")

        mockState.language = origLang
        RPQuest.Locale:Initialize(origLang)
    end)

    RunTest("Issue #600: shared empty parchment validation helper", function()
        local store = RPQuest.QuestDraftStore
        AssertEqual(store:IsParchmentInvalid({ parchmentEnabled = true, parchmentTitle = "", parchmentBody = "" }), true, "Both fields empty is invalid")
        AssertEqual(store:IsParchmentInvalid({ parchmentEnabled = true, parchmentTitle = "   ", parchmentBody = "\n\t  " }), true, "Whitespace-only fields are invalid")
        AssertEqual(store:IsParchmentInvalid({ parchmentEnabled = true, parchmentTitle = "Title", parchmentBody = "" }), false, "Title only is valid")
        AssertEqual(store:IsParchmentInvalid({ parchmentEnabled = true, parchmentTitle = "", parchmentBody = "Body" }), false, "Body only is valid")
        AssertEqual(store:IsParchmentInvalid({ parchmentEnabled = true, parchmentTitle = "  Title  ", parchmentBody = "  " }), false, "Trimmed title with blank body is valid")
        AssertEqual(store:IsParchmentInvalid({ parchmentEnabled = false, parchmentTitle = "", parchmentBody = "" }), false, "Disabled parchment is never invalid")
        AssertEqual(store:IsParchmentInvalid({ parchmentTitle = "", parchmentBody = "" }), false, "Missing parchmentEnabled is never invalid")
        AssertEqual(store:IsParchmentInvalid(nil), false, "Nil entry is not invalid")
    end)

    local function FormatDialogMainText(template, params)
        return (template:gsub("<<(%d+)>>", function(index)
            return tostring(params[tonumber(index)])
        end))
    end

    RunTest("Issue #600/#606: empty parchment warning keys and ESO placeholders in all 7 languages", function()
        local allLangs = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        local keys = {
            "PARCHMENT_EMPTY_WARNING",
            "DLG_EMPTY_PARCHMENT_TITLE",
            "DLG_EMPTY_PARCHMENT_TEXT",
            "BTN_SAVE_ANYWAY",
            "DLG_EMPTY_PARCHMENT_DIALOGUE",
            "DLG_EMPTY_PARCHMENT_DIALOGUE_OPTION",
            "DLG_EMPTY_PARCHMENT_DISCOVERY",
            "DLG_EMPTY_PARCHMENT_DISCOVERY_MSG",
        }
        for _, lang in ipairs(allLangs) do
            RPQuest.Locale:Initialize(lang)
            for _, key in ipairs(keys) do
                local val = RPQuest.Locale:Get(key)
                AssertTrue(type(val) == "string" and val ~= "" and val ~= key, "Missing/empty " .. key .. " in " .. lang)
            end
            local template = RPQuest.Locale:Get("DLG_EMPTY_PARCHMENT_TEXT")
            AssertTrue(template:find("<<1>>", 1, true) ~= nil, "DLG_EMPTY_PARCHMENT_TEXT has <<1>> count placeholder in " .. lang)
            AssertTrue(template:find("<<2>>", 1, true) ~= nil, "DLG_EMPTY_PARCHMENT_TEXT has <<2>> list placeholder in " .. lang)
            AssertTrue(template:find("%d", 1, true) == nil and template:find("%s", 1, true) == nil, "DLG_EMPTY_PARCHMENT_TEXT avoids string.format specifiers in " .. lang)
            local listText = "Captain - Step 1 (Option A)\nDiscovery point #2"
            local formatted = FormatDialogMainText(template, { 7, listText })
            AssertTrue(formatted:find("7", 1, true) ~= nil, "DLG_EMPTY_PARCHMENT_TEXT renders count from mainTextParams in " .. lang)
            AssertTrue(formatted:find("Captain - Step 1 (Option A)", 1, true) ~= nil, "DLG_EMPTY_PARCHMENT_TEXT renders dialogue list item in " .. lang)
            AssertTrue(formatted:find("Discovery point #2", 1, true) ~= nil, "DLG_EMPTY_PARCHMENT_TEXT renders discovery list item in " .. lang)
        end
        RPQuest.Locale:Initialize("en")
    end)

    RunTest("Issue #600: real-time empty parchment UI validation for dialogues, options, and discoveries", function()
        local origLang = mockState.language
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:OpenCreateEditor()
        tab:SelectEditorTab("dialogue")

        local function AssertRed(labelOrCtrl, msg)
            local r, g = labelOrCtrl:GetColor()
            AssertTrue(r > 0.9 and g < 0.5, msg)
        end

        local function AssertNormal(labelOrCtrl, msg)
            local r, g, b = labelOrCtrl:GetColor()
            AssertTrue(r > 0.9 and g > 0.9 and b > 0.9, msg)
        end

        repo:AddDraftDialogue("Captain", 381, "Reply", "Ask")
        tab.selectedDialogueIndex = 1
        repo:UpdateDraftDialogue(1, { parchmentEnabled = true, parchmentTitle = "", parchmentBody = "" })
        tab:RefreshEditorPane()
        tab.btnDlgParchmentAccordion:GetHandler("OnClicked")()

        AssertEqual(tab.lblDlgParchmentError:IsHidden(), false, "Dialogue empty parchment warning visible")
        AssertEqual(tab.lblDlgParchmentError:GetText(), RPQuest.Locale:Get("PARCHMENT_EMPTY_WARNING"), "Dialogue warning uses locale text")
        AssertRed(tab.lblDlgParchmentTitle, "Dialogue parchment title label red when invalid")
        AssertRed(tab.lblDlgParchmentBody, "Dialogue parchment text label red when invalid")
        AssertEqual(tab.dlgParchmentTitleEdit._hasWarning, true, "Dialogue title edit marked with warning state")
        AssertEqual(tab.dlgParchmentBodyEdit._hasWarning, true, "Dialogue body edit marked with warning state")
        AssertTrue(tab.btnDlgParchmentAccordion:GetText():find("|cFF5555", 1, true) ~= nil, "Deliver Parchment button marked red when invalid")

        tab.dlgParchmentTitleEdit:SetText("Deed")
        tab.dlgParchmentTitleEdit:GetHandler("OnTextChanged")(tab.dlgParchmentTitleEdit)
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), true, "Typing a title clears dialogue warning in real time")
        AssertNormal(tab.lblDlgParchmentTitle, "Dialogue title label restored when valid")
        AssertEqual(tab.dlgParchmentTitleEdit._hasWarning, false, "Dialogue title edit warning cleared when valid")
        AssertTrue(tab.btnDlgParchmentAccordion:GetText():find("|cFF5555", 1, true) == nil, "Deliver Parchment button restored when valid")

        tab.dlgParchmentTitleEdit:SetText("   ")
        tab.dlgParchmentTitleEdit:GetHandler("OnTextChanged")(tab.dlgParchmentTitleEdit)
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), false, "Whitespace title keeps dialogue warning active")

        tab.dlgParchmentBodyEdit:SetText("Signed by the guildmaster.")
        tab.dlgParchmentBodyEdit:GetHandler("OnTextChanged")(tab.dlgParchmentBodyEdit)
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), true, "Typing text clears warning in real time")

        tab.dlgParchmentBodyEdit:SetText("")
        tab.dlgParchmentBodyEdit:GetHandler("OnTextChanged")(tab.dlgParchmentBodyEdit)
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), false, "Clearing both fields restores dialogue warning")

        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), true, "Disabling parchment clears dialogue warning")
        AssertTrue(tab.btnDlgParchmentAccordion:GetText():find("|cFF5555", 1, true) == nil, "Deliver Parchment button restored when disabled")
        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), false, "Re-enabling empty parchment restores dialogue warning")

        ZO_CheckButton_OnClicked(tab.chkDlgIsChoice)
        tab:RefreshEditorPane()
        AssertEqual(tab.btnDlgParchmentOptionA:IsHidden(), false, "Option A selector visible on choice group")
        AssertTrue(tab.btnDlgParchmentOptionA:GetText():find("|cFF5555", 1, true) ~= nil, "Option A marked red when its parchment is empty")
        AssertTrue(tab.btnDlgParchmentOptionB:GetText():find("|cFF5555", 1, true) == nil, "Option B not marked red while disabled")

        tab.btnDlgParchmentOptionB:GetHandler("OnClicked")()
        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        tab:RefreshEditorPane()
        AssertTrue(tab.btnDlgParchmentOptionB:GetText():find("|cFF5555", 1, true) ~= nil, "Option B marked red after enabling empty parchment")
        AssertTrue(tab.btnDlgParchmentOptionA:GetText():find("|cFF5555", 1, true) ~= nil, "Option A stays marked red")

        tab.dlgParchmentTitleEdit:SetText("Deed B")
        tab.dlgParchmentTitleEdit:GetHandler("OnTextChanged")(tab.dlgParchmentTitleEdit)
        AssertTrue(tab.btnDlgParchmentOptionB:GetText():find("|cFF5555", 1, true) == nil, "Option B clears red after typing")
        AssertTrue(tab.btnDlgParchmentOptionA:GetText():find("|cFF5555", 1, true) ~= nil, "Option A remains red while still empty")
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), true, "Selected option B field warning clears when valid")
        AssertTrue(tab.btnDlgParchmentAccordion:GetText():find("|cFF5555", 1, true) ~= nil, "Deliver Parchment button stays red while Option A remains empty")

        repo:AddDraftDiscoveryPoint({
            zoneId = 381,
            worldX = 1000,
            worldY = 0,
            worldZ = 2000,
            mapId = 32,
            x = 0.4,
            y = 0.4,
            radius = 800,
            message = "Old shrine",
        })
        tab.selectedDiscoveryIndex = 1
        repo:UpdateDraftDiscoveryPoint(1, { parchmentEnabled = true, parchmentTitle = "", parchmentBody = "" })
        tab:SelectEditorTab("discovery")
        tab:RefreshEditorPane()

        AssertEqual(tab.lblDiscParchmentError:IsHidden(), false, "Discovery empty parchment warning visible")
        AssertEqual(tab.lblDiscParchmentError:GetText(), RPQuest.Locale:Get("PARCHMENT_EMPTY_WARNING"), "Discovery warning uses locale text")
        AssertRed(tab.lblDiscParchmentTitle, "Discovery parchment title label red when invalid")
        AssertRed(tab.lblDiscParchmentBody, "Discovery parchment text label red when invalid")
        AssertEqual(tab.discParchmentTitleEdit._hasWarning, true, "Discovery title edit marked with warning state")
        AssertEqual(tab.discParchmentBodyEdit._hasWarning, true, "Discovery body edit marked with warning state")
        AssertTrue(tab.lblDiscParchmentHeader:GetText():find("|cFF5555", 1, true) ~= nil, "Hidden Parchment header marked red when invalid")

        tab.discParchmentBodyEdit:SetText("Carved in ancient stone.")
        tab.discParchmentBodyEdit:GetHandler("OnTextChanged")(tab.discParchmentBodyEdit)
        AssertEqual(tab.lblDiscParchmentError:IsHidden(), true, "Typing discovery body clears warning in real time")
        AssertNormal(tab.lblDiscParchmentTitle, "Discovery title label restored when valid")
        AssertTrue(tab.lblDiscParchmentHeader:GetText():find("|cFF5555", 1, true) == nil, "Hidden Parchment header restored when valid")
        AssertTrue(tab.lblDiscParchmentHeader:GetText():find("|cE8D5A0", 1, true) ~= nil, "Hidden Parchment header uses normal gold color when valid")

        tab.discParchmentBodyEdit:SetText("   ")
        tab.discParchmentBodyEdit:GetHandler("OnTextChanged")(tab.discParchmentBodyEdit)
        AssertEqual(tab.lblDiscParchmentError:IsHidden(), false, "Whitespace body restores discovery warning")

        ZO_CheckButton_OnClicked(tab.chkDiscParchmentEnabled)
        AssertEqual(tab.lblDiscParchmentError:IsHidden(), true, "Disabling discovery parchment clears warning")
        AssertTrue(tab.lblDiscParchmentHeader:GetText():find("|cFF5555", 1, true) == nil, "Hidden Parchment header restored when disabled")

        mockState.language = origLang
        RPQuest.Locale:Initialize(origLang)
    end)

    RunTest("Issue #600: Save warns and lists empty parchments before committing", function()
        local origLang = mockState.language
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:OpenCreateEditor()
        tab.titleEdit:SetText("Parchment Quest")

        repo:AddDraftDialogue("Captain", 381, "Reply A", "Ask A", false, nil, nil, nil, 32, 0.5, 0.5, nil, "1")
        repo:AddDraftDialogue("Captain", 381, "Reply B", "Ask B", false, nil, nil, nil, 32, 0.5, 0.5, nil, "1")
        repo:AddDraftDialogue("Mage", 381, "Reply M", "Ask M")
        repo:UpdateDraftDialogue(1, { parchmentEnabled = true, parchmentTitle = "  ", parchmentBody = "" })
        repo:UpdateDraftDialogue(2, { parchmentEnabled = true, parchmentTitle = "", parchmentBody = "\n\t" })
        repo:UpdateDraftDialogue(3, { parchmentEnabled = true, parchmentTitle = "", parchmentBody = "" })
        repo:AddDraftDiscoveryPoint({
            zoneId = 381,
            worldX = 1000,
            worldY = 0,
            worldZ = 2000,
            mapId = 32,
            x = 0.4,
            y = 0.4,
            radius = 800,
            message = "Shrine",
        })
        repo:UpdateDraftDiscoveryPoint(1, { parchmentEnabled = true, parchmentTitle = "", parchmentBody = "  " })

        local shownDialogs = {}
        local origShowDialog = _G.ZO_Dialogs_ShowDialog
        _G.ZO_Dialogs_ShowDialog = function(name, data, options)
            table.insert(shownDialogs, { name = name, data = data, options = options })
        end
        tab:OnSaveDraftClicked()

        AssertEqual(#shownDialogs, 1, "Save shows one empty parchment confirmation dialog")
        AssertEqual(shownDialogs[1].name, "RPQUEST_SAVE_EMPTY_PARCHMENT", "Dialog name matches empty parchment warning")
        local data = shownDialogs[1].data
        AssertEqual(data.emptyParchmentCount, 4, "Report counts all empty dialogue options and discoveries")
        AssertTrue(data.emptyParchmentList:find("Captain - Step 1 (Option 1)", 1, true) ~= nil, "Lists NPC option 1 empty parchment")
        AssertTrue(data.emptyParchmentList:find("Captain - Step 1 (Option 2)", 1, true) ~= nil, "Lists NPC option 2 empty parchment")
        AssertTrue(data.emptyParchmentList:find("Mage - Step 1", 1, true) ~= nil, "Lists standalone NPC dialogue empty parchment")
        AssertTrue(data.emptyParchmentList:find("Discovery point #1: Shrine", 1, true) ~= nil, "Lists discovery point empty parchment")
        AssertEqual(shownDialogs[1].options.mainTextParams[1], 4, "Dialog main text params include count")
        AssertTrue(shownDialogs[1].options.mainTextParams[2]:find("Option 1", 1, true) ~= nil, "Dialog main text params include empty list")

        local dlgDef = _G.ESO_Dialogs["RPQUEST_SAVE_EMPTY_PARCHMENT"]
        AssertTrue(dlgDef ~= nil, "RPQUEST_SAVE_EMPTY_PARCHMENT dialog registered")
        AssertTrue(dlgDef.mainText.text:find("<<1>>", 1, true) ~= nil, "Dialog mainText has count placeholder")
        AssertTrue(dlgDef.mainText.text:find("<<2>>", 1, true) ~= nil, "Dialog mainText has list placeholder")
        local renderedMainText = FormatDialogMainText(dlgDef.mainText.text, shownDialogs[1].options.mainTextParams)
        AssertTrue(renderedMainText:find("4", 1, true) ~= nil, "Dialog mainText renders count from mainTextParams")
        AssertTrue(renderedMainText:find("Option 1", 1, true) ~= nil, "Dialog mainText renders empty parchment list from mainTextParams")
        AssertEqual(#dlgDef.buttons, 2, "Empty parchment dialog has Save Anyway and Cancel buttons")
        AssertTrue(type(dlgDef.buttons[1].text) == "string" and dlgDef.buttons[1].text ~= "", "First button is Save Anyway")
        AssertTrue(type(dlgDef.buttons[2].text) == "string" and dlgDef.buttons[2].text ~= "", "Second button is Cancel")
        AssertTrue(dlgDef.buttons[1].text ~= dlgDef.buttons[2].text, "Save Anyway and Cancel have distinct labels")
        AssertEqual(dlgDef.buttons[2].callback, nil, "Cancel returns to editing without saving")

        local draft = repo:GetDraft()
        local q = repo:GetQuestById(draft.editingQuestId)
        AssertTrue(q.title ~= "Parchment Quest", "Draft not committed before confirmation")

        dlgDef.buttons[1].callback({ data = data })
        AssertEqual(q.title, "Parchment Quest", "Save Anyway commits draft")

        _G.ZO_Dialogs_ShowDialog = origShowDialog
        mockState.language = origLang
        RPQuest.Locale:Initialize(origLang)
    end)

    RunTest("Issue #601: editor enforces mission-level mutex between Vampire Feed and Irreversible choice", function()
        local origLang = mockState.language
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local allLangs = { "en", "es", "de", "fr", "jp", "ru", "zh" }
        local keys = {
            "LABEL_DIALOGUE_VAMPIRE_SCOPE",
            "LABEL_DIALOGUE_VAMPIRE_DISABLED_CHOICE",
            "LABEL_DIALOGUE_CHOICE_DISABLED_VAMPIRE",
        }
        for _, lang in ipairs(allLangs) do
            local tbl = RPQuest.Locales[lang]
            AssertTrue(type(tbl) == "table", "Locale table exists for " .. lang)
            for _, key in ipairs(keys) do
                AssertTrue(type(tbl[key]) == "string" and tbl[key] ~= "", "Missing locale key " .. key .. " in " .. lang)
            end
        end
        local scopeText = RPQuest.Locale:Get("LABEL_DIALOGUE_VAMPIRE_SCOPE")
        AssertTrue(scopeText:find("mutually exclusive", 1, true) ~= nil, "Scope label documents mutual exclusivity")
        AssertTrue(scopeText:find("random", 1, true) == nil, "Scope label no longer mentions random selection")

        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:OpenCreateEditor()
        tab:SelectEditorTab("dialogue")

        -- 1. Mission with an active choiceGroup disables Vampire Feed across all steps
        repo:AddDraftDialogue("Choice NPC", 381, "Reply A", "Ask A")
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()
        ZO_CheckButton_OnClicked(tab.chkDlgIsChoice)
        local draft = repo:GetDraft()
        AssertEqual(#draft.dialogues, 2, "Choice group created option B")
        for idx = 1, 2 do
            tab.selectedDialogueIndex = idx
            tab:RefreshEditorPane()
            AssertEqual(ZO_CheckButton_IsEnabled(tab.chkDlgVampireAltEnabled), false, "Vampire Feed disabled on step " .. idx)
            AssertEqual(tab.dlgVampireAltTextEdit._disabled, true, "Vampire alt text disabled on step " .. idx)
            AssertEqual(tab.lblDlgVampireDisabled:IsHidden(), false, "Vampire disabled notice visible on step " .. idx)
            AssertEqual(tab.lblDlgVampireDisabled:GetText(), RPQuest.Locale:Get("LABEL_DIALOGUE_VAMPIRE_DISABLED_CHOICE"), "Vampire disabled notice localized on step " .. idx)
            AssertEqual(tab.lblDlgChoiceDisabled:IsHidden(), true, "Choice disabled notice hidden when mission has no Vampire Feed on step " .. idx)
            AssertEqual(ZO_CheckButton_IsEnabled(tab.chkDlgIsChoice), true, "Irreversible choice stays enabled on step " .. idx)
        end
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()
        ZO_CheckButton_OnClicked(tab.chkDlgVampireAltEnabled)
        draft = repo:GetDraft()
        AssertTrue(draft.dialogues[1].vampireAltEnabled ~= true, "Disabled Vampire Feed toggle does not write option A")
        AssertTrue(draft.dialogues[2].vampireAltEnabled ~= true, "Disabled Vampire Feed toggle does not write option B")

        -- 2. Mission with Vampire Feed enabled disables Irreversible choice across all steps
        repo:Initialize({ nextId = 1, quests = {} })
        tab:OpenCreateEditor()
        tab:SelectEditorTab("dialogue")
        repo:AddDraftDialogue("Feed NPC", 381, "Reply", "Ask")
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()
        ZO_CheckButton_OnClicked(tab.chkDlgVampireAltEnabled)
        AssertEqual(repo:GetDraft().dialogues[1].vampireAltEnabled, true, "Vampire Feed enabled when mission has no choiceGroup")
        repo:AddDraftDialogue("Other NPC", 381, "Other reply", "Ask other")
        for idx = 1, 2 do
            tab.selectedDialogueIndex = idx
            tab:RefreshEditorPane()
            AssertEqual(ZO_CheckButton_IsEnabled(tab.chkDlgIsChoice), false, "Irreversible choice disabled on step " .. idx)
            AssertEqual(tab.lblDlgChoiceDisabled:IsHidden(), false, "Choice disabled notice visible on step " .. idx)
            AssertEqual(tab.lblDlgChoiceDisabled:GetText(), RPQuest.Locale:Get("LABEL_DIALOGUE_CHOICE_DISABLED_VAMPIRE"), "Choice disabled notice localized on step " .. idx)
            AssertEqual(tab.lblDlgVampireDisabled:IsHidden(), true, "Vampire disabled notice hidden when mission has no choiceGroup on step " .. idx)
            AssertEqual(ZO_CheckButton_IsEnabled(tab.chkDlgVampireAltEnabled), true, "Vampire Feed stays enabled on step " .. idx)
        end
        tab.selectedDialogueIndex = 2
        tab:RefreshEditorPane()
        local beforeCount = #repo:GetDraft().dialogues
        ZO_CheckButton_OnClicked(tab.chkDlgIsChoice)
        AssertEqual(#repo:GetDraft().dialogues, beforeCount, "Disabled Irreversible choice toggle does not create option B")
        AssertTrue(repo:GetDraft().dialogues[2].choiceGroup == nil, "Disabled Irreversible choice toggle does not set choiceGroup")

        -- 3. Mixed loaded mission preserves existing data and disables both toggles
        repo:Initialize({ nextId = 1, quests = {} })
        repo:AddDraftDialogue("Mixed Choice", 381, "Reply A", "Ask A", false, nil, nil, nil, nil, nil, nil, nil, "mg")
        repo:AddDraftDialogue("Mixed Choice", 381, "Reply B", "Ask B", false, nil, nil, nil, nil, nil, nil, nil, "mg")
        local _, mixedFeedIdx = repo:AddDraftDialogue("Mixed Feed", 381, "Feed reply", "Ask feed")
        repo:UpdateDraftDialogue(mixedFeedIdx, { vampireAltEnabled = true, vampireAltText = "Existing feed text" })
        local mixedQuest = repo:SaveDraft("Mixed Draft", "Mixed mission")
        tab:OpenEditEditor(mixedQuest.id)
        tab:SelectEditorTab("dialogue")
        draft = repo:GetDraft()
        AssertEqual(#draft.dialogues, 3, "Mixed quest loaded with 3 dialogues")
        for idx = 1, 3 do
            tab.selectedDialogueIndex = idx
            tab:RefreshEditorPane()
            AssertEqual(ZO_CheckButton_IsEnabled(tab.chkDlgVampireAltEnabled), false, "Mixed mission disables Vampire Feed on step " .. idx)
            AssertEqual(ZO_CheckButton_IsEnabled(tab.chkDlgIsChoice), false, "Mixed mission disables Irreversible choice on step " .. idx)
            AssertEqual(tab.lblDlgVampireDisabled:IsHidden(), false, "Mixed mission shows Vampire notice on step " .. idx)
            AssertEqual(tab.lblDlgChoiceDisabled:IsHidden(), false, "Mixed mission shows Choice notice on step " .. idx)
        end
        draft = repo:GetDraft()
        AssertEqual(draft.dialogues[1].choiceGroup, "mg", "Existing choiceGroup A preserved")
        AssertEqual(draft.dialogues[2].choiceGroup, "mg", "Existing choiceGroup B preserved")
        AssertEqual(draft.dialogues[3].vampireAltEnabled, true, "Existing vampireAltEnabled preserved")
        AssertEqual(draft.dialogues[3].vampireAltText, "Existing feed text", "Existing vampireAltText preserved")
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkDlgIsChoice), true, "Loaded mixed choice step still reflects checked state")
        ZO_CheckButton_OnClicked(tab.chkDlgIsChoice)
        AssertEqual(repo:GetDraft().dialogues[1].choiceGroup, "mg", "Disabled choice toggle does not clear loaded choiceGroup")
        tab.selectedDialogueIndex = 3
        tab:RefreshEditorPane()
        AssertEqual(ZO_CheckButton_IsChecked(tab.chkDlgVampireAltEnabled), true, "Loaded mixed feed step still reflects checked state")
        AssertEqual(tab.dlgVampireAltTextEdit._disabled, true, "Loaded mixed feed text disabled by mission choiceGroup")
        ZO_CheckButton_OnClicked(tab.chkDlgVampireAltEnabled)
        AssertEqual(repo:GetDraft().dialogues[3].vampireAltEnabled, true, "Disabled feed toggle does not clear loaded vampireAltEnabled")
        AssertEqual(repo:GetDraft().dialogues[3].vampireAltText, "Existing feed text", "Disabled feed toggle does not clear loaded vampireAltText")

        mockState.language = origLang
        RPQuest.Locale:Initialize(origLang)
    end)

    RunTest("Issue #607: empty parchment marks inactive NPC and Step selectors red and clears on fix/disable", function()
        local origLang = mockState.language
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local function HasWarning(text)
            return type(text) == "string" and text:find("|cFF5555", 1, true) ~= nil
        end

        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:OpenCreateEditor()
        tab:SelectEditorTab("dialogue")

        repo:AddDraftDialogue("Captain", 381, "Reply 1", "Ask 1")
        repo:AddDraftDialogue("Mage", 381, "Reply M", "Ask M")
        repo:UpdateDraftDialogue(2, { parchmentEnabled = true, parchmentTitle = "", parchmentBody = "" })
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()

        local npcItems = tab.dialogueComboBox:GetItems()
        AssertEqual(#npcItems, 2, "NPC selector lists Captain and Mage")
        AssertTrue(not HasWarning(npcItems[1].name), "Valid selected NPC entry has no warning highlight")
        AssertTrue(HasWarning(npcItems[2].name) and npcItems[2].name:find("Mage", 1, true) ~= nil, "Inactive invalid NPC entry is highlighted red")
        AssertTrue(not HasWarning(tab.dialogueComboBox:GetSelectedItem()), "Selected valid NPC selector is not highlighted")
        AssertTrue(not HasWarning(tab.dialogueStepComboBox:GetSelectedItem()), "Valid selected Step selector is not highlighted")

        repo:AddDraftDialogue("Captain", 381, "Reply 2", "Ask 2")
        repo:UpdateDraftDialogue(3, { parchmentEnabled = true, parchmentTitle = "", parchmentBody = "" })
        tab.selectedDialogueIndex = 1
        tab:RefreshEditorPane()

        local stepItems = tab.dialogueStepComboBox:GetItems()
        AssertEqual(#stepItems, 2, "Step selector lists both Captain steps")
        AssertTrue(not HasWarning(stepItems[1].name), "Selected valid Step entry stays clean")
        AssertTrue(HasWarning(stepItems[2].name) and stepItems[2].name:find("Ask 2", 1, true) ~= nil, "Inactive invalid Step entry is highlighted red")
        AssertTrue(not HasWarning(tab.dialogueStepComboBox:GetSelectedItem()), "Active valid Step selector stays clean")
        AssertTrue(HasWarning(tab.dialogueComboBox:GetSelectedItem()), "NPC selector highlights when any inactive step is invalid")

        tab.selectedDialogueIndex = 3
        tab:RefreshEditorPane()
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), false, "Navigating to invalid Step preserves field-level warning")
        AssertTrue(HasWarning(tab.btnDlgParchmentAccordion:GetText()), "Navigating to invalid Step preserves Deliver Parchment highlight")
        AssertTrue(HasWarning(tab.dialogueComboBox:GetSelectedItem()), "Selected NPC selector red while its step is invalid")
        AssertTrue(HasWarning(tab.dialogueStepComboBox:GetSelectedItem()), "Selected Step selector red while inactive step became active")

        tab.dlgParchmentTitleEdit:SetText("Signed Deed")
        tab.dlgParchmentTitleEdit:GetHandler("OnTextChanged")(tab.dlgParchmentTitleEdit)
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), true, "Typing title clears field warning immediately")
        AssertTrue(not HasWarning(tab.dialogueComboBox:GetItems()[1].name), "Captain NPC entry clears after fixing its invalid step")
        AssertTrue(HasWarning(tab.dialogueComboBox:GetItems()[2].name), "Still-invalid inactive NPC keeps red highlight")
        AssertTrue(not HasWarning(tab.dialogueComboBox:GetSelectedItem()), "Selected NPC selector clears immediately")
        AssertTrue(not HasWarning(tab.dialogueStepComboBox:GetItems()[2].name), "Fixed Step entry clears immediately")
        AssertTrue(not HasWarning(tab.dialogueStepComboBox:GetSelectedItem()), "Selected Step selector clears immediately")

        tab.selectedDialogueIndex = 2
        tab:RefreshEditorPane()
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), false, "Selecting invalid Mage restores field warning")
        AssertTrue(HasWarning(tab.dialogueComboBox:GetSelectedItem()), "Invalid Mage selector highlighted")
        AssertTrue(HasWarning(tab.dialogueStepComboBox:GetSelectedItem()), "Mage Step selector highlighted")
        ZO_CheckButton_OnClicked(tab.chkDlgParchmentEnabled)
        AssertEqual(tab.lblDlgParchmentError:IsHidden(), true, "Disabling parchment clears field warning immediately")
        AssertEqual(repo:GetDraft().dialogues[2].parchmentEnabled, false, "Disabling parchment updates draft")
        AssertTrue(not HasWarning(tab.dialogueComboBox:GetItems()[1].name), "Captain NPC entry remains clean")
        AssertTrue(not HasWarning(tab.dialogueComboBox:GetItems()[2].name), "Disabled Mage NPC entry clears immediately")
        AssertTrue(not HasWarning(tab.dialogueComboBox:GetSelectedItem()), "Selected NPC selector clears after disabling parchment")
        AssertTrue(not HasWarning(tab.dialogueStepComboBox:GetSelectedItem()), "Selected Step selector clears after disabling parchment")

        mockState.language = origLang
        RPQuest.Locale:Initialize(origLang)
    end)

    RunTest("Issue #607: empty parchment marks inactive Discovery selector/tab red and clears on fix/disable", function()
        local origLang = mockState.language
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local function HasWarning(text)
            return type(text) == "string" and text:find("|cFF5555", 1, true) ~= nil
        end

        local repo = RPQuest.QuestRepository
        repo:Initialize({ nextId = 1, quests = {} })
        local tab = RPQuest.JournalTab
        tab:Initialize()
        tab.panel:SetHidden(false)
        tab:OpenCreateEditor()
        tab:SelectEditorTab("discovery")

        repo:AddDraftDiscoveryPoint({
            zoneId = 381, worldX = 1000, worldY = 0, worldZ = 2000,
            mapId = 32, x = 0.4, y = 0.4, radius = 800, message = "Shrine A",
        })
        repo:AddDraftDiscoveryPoint({
            zoneId = 381, worldX = 1500, worldY = 0, worldZ = 2500,
            mapId = 32, x = 0.5, y = 0.5, radius = 800, message = "Shrine B",
        })
        repo:UpdateDraftDiscoveryPoint(2, { parchmentEnabled = true, parchmentTitle = "", parchmentBody = "" })
        tab.selectedDiscoveryIndex = 1
        tab:RefreshEditorPane()

        local discItems = tab.discoveryComboBox:GetItems()
        AssertEqual(#discItems, 2, "Discovery selector lists both points")
        AssertTrue(not HasWarning(discItems[1].name), "Selected valid Discovery entry stays clean")
        AssertTrue(HasWarning(discItems[2].name) and discItems[2].name:find("Shrine B", 1, true) ~= nil, "Inactive invalid Discovery entry is highlighted red")
        AssertTrue(not HasWarning(tab.discoveryComboBox:GetSelectedItem()), "Selected valid Discovery selector stays clean")
        AssertTrue(HasWarning(tab.editorTabButtons.discovery:GetText()), "Discovery tab is highlighted red when any inactive point is invalid")

        tab.selectedDiscoveryIndex = 2
        tab:RefreshEditorPane()
        AssertEqual(tab.lblDiscParchmentError:IsHidden(), false, "Navigating to invalid Discovery preserves field-level warning")
        AssertTrue(HasWarning(tab.lblDiscParchmentHeader:GetText()), "Navigating to invalid Discovery preserves Hidden Parchment header highlight")
        AssertTrue(HasWarning(tab.discoveryComboBox:GetSelectedItem()), "Selected Discovery selector red when navigated to invalid point")

        tab.discParchmentBodyEdit:SetText("Carved in ancient stone.")
        tab.discParchmentBodyEdit:GetHandler("OnTextChanged")(tab.discParchmentBodyEdit)
        AssertEqual(tab.lblDiscParchmentError:IsHidden(), true, "Typing discovery body clears field warning immediately")
        AssertTrue(not HasWarning(tab.discoveryComboBox:GetItems()[2].name), "Fixed Discovery entry clears immediately")
        AssertTrue(not HasWarning(tab.discoveryComboBox:GetSelectedItem()), "Selected Discovery selector clears immediately")
        AssertTrue(not HasWarning(tab.editorTabButtons.discovery:GetText()), "Discovery tab clears immediately after fixing parchment")
        AssertTrue(not HasWarning(tab.lblDiscParchmentHeader:GetText()), "Hidden Parchment header clears after fixing parchment")

        tab.discParchmentBodyEdit:SetText("")
        tab.discParchmentBodyEdit:GetHandler("OnTextChanged")(tab.discParchmentBodyEdit)
        AssertTrue(HasWarning(tab.discoveryComboBox:GetSelectedItem()), "Clearing body re-marks Discovery selector")
        AssertTrue(HasWarning(tab.editorTabButtons.discovery:GetText()), "Clearing body re-marks Discovery tab")
        ZO_CheckButton_OnClicked(tab.chkDiscParchmentEnabled)
        AssertEqual(tab.lblDiscParchmentError:IsHidden(), true, "Disabling discovery parchment clears field warning immediately")
        AssertEqual(repo:GetDraft().discoveries[2].parchmentEnabled, false, "Disabling discovery parchment updates draft")
        AssertTrue(not HasWarning(tab.discoveryComboBox:GetItems()[2].name), "Disabled Discovery entry clears immediately")
        AssertTrue(not HasWarning(tab.discoveryComboBox:GetSelectedItem()), "Selected Discovery selector clears after disabling parchment")
        AssertTrue(not HasWarning(tab.editorTabButtons.discovery:GetText()), "Discovery tab clears after disabling parchment")

        mockState.language = origLang
        RPQuest.Locale:Initialize(origLang)
    end)

end
