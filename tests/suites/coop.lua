-- ============================================================================
-- RPQuest Test Suite: Co-op Group Quest Sharing, Tether & Attribution (#225)
-- ============================================================================
return function(T)
    local RunTest = T.RunTest
    local AssertEqual = T.AssertEqual
    local AssertTrue = T.AssertTrue
    local mockState = T.mockState

    local function ResetGroupMock()
        mockState.skipTutorialSeed = true
        mockState.isGrouped = false
        mockState.groupUnitOrder = nil
        mockState.groupUnits = nil
        mockState.now = nil
        mockState.zoneId = 381
        mockState.worldX = 10000
        mockState.worldY = 500
        mockState.worldZ = 20000
        mockState.displayName = "@PlayerA"
        mockState.playerName = "HeroA"
    end

    RunTest("Issue #225: Schema v7 migration, allowCoop default=false, RPQ3 extFlags2 & RPQC1 partner attribution", function()
        ResetGroupMock()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local repo = RPQuest.QuestRepository
        local defaults = repo:GetDefaults()
        AssertEqual(defaults.draft.allowCoop, false, "Draft allowCoop defaults to false")

        local sv = {
            nextId = 5,
            quests = {
                { id = 1, schemaVersion = 6, role = "prepared", title = "V6 Solo", targets = {} },
                { id = 2, schemaVersion = 6, role = "prepared", title = "V6 Coop", allowCoop = true, targets = {} },
            },
        }
        repo:Initialize(sv)
        local q1 = repo:GetQuestById(1)
        local q2 = repo:GetQuestById(2)
        AssertEqual(q1.schemaVersion, RPQuest.Constants.QUEST_SCHEMA.CURRENT_VERSION, "Migrated to current schema")
        AssertEqual(q1.allowCoop, false, "Missing allowCoop migrates to false")
        AssertEqual(q1.isCoopCopy, false, "Missing isCoopCopy migrates to false")
        AssertEqual(q2.allowCoop, true, "allowCoop=true preserved on v6->v7 migration")

        -- RPQ3 round-trip with allowCoop=true vs allowCoop=false
        local codeSolo = RPQuest.ShareCodec:EncodeQuest(q1)
        local decSolo = RPQuest.ShareCodec:DecodeQuest(codeSolo)
        AssertEqual(decSolo.allowCoop, false, "Decoded solo quest has allowCoop=false")

        local codeCoop = RPQuest.ShareCodec:EncodeQuest(q2)
        local decCoop = RPQuest.ShareCodec:DecodeQuest(codeCoop)
        AssertEqual(decCoop.allowCoop, true, "Decoded co-op quest preserves allowCoop=true via extFlags2")

        local sigSolo = RPQuest.ShareCodec:ComputeQuestSignature(q1)
        local sigCoop = RPQuest.ShareCodec:ComputeQuestSignature(q2)
        AssertTrue(sigSolo ~= sigCoop, "allowCoop=true produces distinct quest signature from allowCoop=false")
        AssertEqual(sigCoop, RPQuest.ShareCodec:ComputeQuestSignature(decCoop), "Decoded co-op signature matches original")

        -- RPQC1 completion & failure attribution with active vs detached partners
        decCoop.completed = true
        decCoop.coopPartners = {
            { accountName = "@PartnerB", characterName = "Lyris", detached = false },
            { accountName = "@PartnerC", characterName = "Sai Sahan", detached = true },
            { accountName = "@PartnerD", characterName = "Abnur;Tharn|II", detached = false },
        }
        local compCode, compErr = RPQuest.ShareCodec:EncodeCompletion(decCoop, "HeroA", 500000)
        AssertTrue(compCode ~= nil, "EncodeCompletion with coopPartners succeeds: " .. tostring(compErr))

        local okVal, valRes = RPQuest.ShareCodec:ValidateResultForQuest(q2, compCode)
        AssertEqual(okVal, true, "Master validates co-op completion code against prepared quest")
        AssertEqual(valRes.characterName, "HeroA", "Host character preserved")
        AssertTrue(type(valRes.coopPartnerNames) == "table" and #valRes.coopPartnerNames == 2, "2 non-detached partners attributed")
        AssertEqual(valRes.coopPartnerNames[1], "Lyris", "Partner 1 attributed")
        AssertEqual(valRes.coopPartnerNames[2], "Abnur;Tharn|II", "Escaped partner name round-trips intact")
    end)

    RunTest("Issue #225: Group sharing preconditions, progress reset, partial mail failure, and silent partner copy", function()
        ResetGroupMock()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local sv = RPQuest.QuestRepository:GetDefaults()
        RPQuest.QuestRepository:Initialize(sv)
        RPQuest.MailTransport:Initialize()
        RPQuest.JournalTab:Initialize()

        local sentMails = {}
        local origSendMail = _G.SendMail
        local origReqOpen = _G.RequestOpenMailbox
        local origClose = _G.CloseMailbox
        _G.SendMail = function(to, subject, body)
            table.insert(sentMails, { to = to, subject = subject, body = body })
        end
        _G.RequestOpenMailbox = function() end
        _G.CloseMailbox = function() end

        -- Master creates quest with allowCoop = true
        RPQuest.QuestRepository:ResetDraft()
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Cultist",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Cultist",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        RPQuest.QuestRepository:UpdateDraftFields({
            allowCoop = true,
            stealthMode = "optional",
            senderCharacterName = "MasterGM",
        })
        local masterQuest = RPQuest.QuestRepository:SaveDraft("Clear the Shrine", "Co-op contract")
        AssertEqual(masterQuest.allowCoop, true, "Saved quest has allowCoop=true")
        local rpq3Code = RPQuest.QuestRepository:ExportQuestToCode(masterQuest.id)

        -- Player A imports as OFFERED: cannot share before accepting
        local questA = RPQuest.QuestRepository:ImportQuestFromCode(rpq3Code, "@Master", {
            status = RPQuest.Constants.QUEST_STATUS.OFFERED,
            sourceMailId = "coop_offer_1",
        })
        local canBeforeAccept, errBefore = RPQuest.QuestRepository:CanShareQuestCoop(questA)
        AssertEqual(canBeforeAccept, false, "Cannot share offered quest before accepting")
        AssertEqual(errBefore, "ERR_COOP_MUST_ACCEPT_FIRST", "Must accept first error key")

        RPQuest.QuestRepository:AcceptOfferedQuest(questA.id)
        RPQuest.MailTransport:OnMailboxOpened()
        RPQuest.MailTransport:OnMailSendSuccess("@Master")
        sentMails = {}

        -- Ungrouped check
        local okUngrouped, errUngrouped = RPQuest.MailTransport:SendCoopQuestToGroup(questA)
        AssertEqual(okUngrouped, false, "Fails when not grouped")
        AssertEqual(errUngrouped, "ERR_COOP_NOT_GROUPED", "Returns ERR_COOP_NOT_GROUPED")

        -- Group > 4 human players rejected (companions ignored)
        mockState.isGrouped = true
        mockState.groupUnitOrder = { "group1", "group2", "group3", "group4", "group5" }
        mockState.groupUnits = {
            group1 = { displayName = "@PlayerA", characterName = "HeroA", online = true },
            group2 = { displayName = "@PartnerB", characterName = "CharB", online = true, zoneId = 381, worldX = 11000, worldZ = 20000 },
            group3 = { displayName = "@PartnerC", characterName = "CharC", online = true, zoneId = 381, worldX = 11000, worldZ = 20000 },
            group4 = { displayName = "@PartnerD", characterName = "CharD", online = true, zoneId = 381, worldX = 11000, worldZ = 20000 },
            group5 = { displayName = "@PartnerE", characterName = "CharE", online = true, zoneId = 381, worldX = 11000, worldZ = 20000 },
        }
        local okLarge, errLarge = RPQuest.MailTransport:SendCoopQuestToGroup(questA)
        AssertEqual(okLarge, false, "Rejects raid group > 4 players")
        AssertEqual(errLarge, "ERR_COOP_GROUP_TOO_LARGE", "Returns ERR_COOP_GROUP_TOO_LARGE")

        -- Out-of-range (> 6000 units) partner rejected
        mockState.groupUnitOrder = { "group1", "group2", "groupComp" }
        mockState.groupUnits = {
            group1 = { displayName = "@PlayerA", characterName = "HeroA", online = true },
            group2 = { displayName = "@PartnerB", characterName = "FarAwayChar", online = true, zoneId = 381, worldX = 17000, worldZ = 20000 },
            groupComp = { characterName = "Bastian", isCompanion = true, online = true },
        }
        local okFar, errFar, extraFar = RPQuest.MailTransport:SendCoopQuestToGroup(questA)
        AssertEqual(okFar, false, "Rejects out-of-range partner")
        AssertEqual(errFar, "ERR_COOP_PARTNER_OUT_OF_RANGE", "Returns ERR_COOP_PARTNER_OUT_OF_RANGE")
        AssertEqual(extraFar, "FarAwayChar", "Reports out-of-range partner character name")

        -- Stealth detection blocks sharing
        questA.wasDetected = true
        local okDet, errDet = RPQuest.MailTransport:SendCoopQuestToGroup(questA)
        AssertEqual(okDet, false, "Cannot share after stealth detection")
        AssertEqual(errDet, "ERR_COOP_STEALTH_DETECTED", "Returns ERR_COOP_STEALTH_DETECTED")
        questA.wasDetected = false

        -- Valid 3-player group within 60m; Player A had 1/2 prior kill -> reset to 0 on share; Partner C fails mail send
        questA.targets[1].currentCount = 1
        mockState.groupUnitOrder = { "group1", "group2", "group3", "groupComp" }
        mockState.groupUnits = {
            group1 = { displayName = "@PlayerA", characterName = "HeroA", online = true },
            group2 = { displayName = "@PartnerB", characterName = "CharB", online = true, zoneId = 381, worldX = 13000, worldZ = 20000 },
            group3 = { displayName = "@PartnerC", characterName = "CharC", online = true, zoneId = 381, worldX = 12000, worldZ = 21000 },
            groupComp = { characterName = "Bastian", isCompanion = true, online = true },
        }

        local okShare, shareErr = RPQuest.MailTransport:SendCoopQuestToGroup(questA)
        AssertEqual(okShare, true, "SendCoopQuestToGroup queues group mails: " .. tostring(shareErr))
        RPQuest.MailTransport:OnMailboxOpened()
        AssertEqual(#sentMails, 1, "Dispatched first partner mail")
        AssertEqual(sentMails[1].to, "@PartnerB", "First mail sent to @PartnerB")
        AssertEqual(sentMails[1].subject, "[RPQuest:Coop] Clear the Shrine", "Uses [RPQuest:Coop] subject")
        RPQuest.MailTransport:OnMailSendSuccess("@PartnerB")

        AssertEqual(#sentMails, 2, "Dispatched second partner mail")
        AssertEqual(sentMails[2].to, "@PartnerC", "Second mail sent to @PartnerC")
        RPQuest.MailTransport:OnMailSendFailed(MAIL_SEND_RESULT_RECIPIENT_NOT_FOUND)

        AssertEqual(questA.targets[1].currentCount, 0, "Player A progress reset to 0 upon co-op share")
        AssertTrue(type(questA.coopPartners) == "table" and #questA.coopPartners == 1, "Only delivered PartnerB recorded in coopPartners")
        AssertEqual(questA.coopPartners[1].accountName, "@PartnerB", "PartnerB account recorded")
        AssertEqual(questA.coopPartners[1].characterName, "CharB", "PartnerB character recorded")

        local canShareAgain, errAgain = RPQuest.QuestRepository:CanShareQuestCoop(questA)
        AssertEqual(canShareAgain, false, "Cannot re-share already shared quest")
        AssertEqual(errAgain, "ERR_COOP_ALREADY_SHARED", "Returns ERR_COOP_ALREADY_SHARED")

        -- Partner B side: ingest [RPQuest:Coop] mail -> local silent copy, cannot re-share, sends 0 mails to Master
        local svB = RPQuest.QuestRepository:GetDefaults()
        RPQuest.QuestRepository:Initialize(svB)
        RPQuest.MailTransport:Initialize()
        sentMails = {}

        local origGetNext = _G.GetNextMailId
        local origGetInfo = _G.GetMailItemInfo
        local origReadMail = _G.ReadMail
        local origDeleteMail = _G.DeleteMail
        local coopBody = RPQuest.ShareCodec:EncodeQuest(masterQuest)
        _G.GetNextMailId = function(prev) return (prev == nil) and 901 or nil end
        _G.GetMailItemInfo = function(id)
            if id == 901 then
                return "@PlayerA", "HeroA", "[RPQuest:Coop] Clear the Shrine", "", true, false, false, false, 0, 0, 0, 30, 1, 0
            end
        end
        _G.ReadMail = function(id) return (id == 901) and coopBody or "" end
        _G.DeleteMail = function() end

        RPQuest.MailTransport:ScanInbox(false)
        local receivedB = RPQuest.QuestRepository:GetQuestsByRole(RPQuest.Constants.QUEST_ROLE.RECEIVED)
        local copyB = receivedB[1]
        AssertTrue(copyB ~= nil, "Partner B ingested co-op quest")
        AssertEqual(copyB.isCoopCopy, true, "Marked as isCoopCopy=true")
        AssertEqual(copyB.allowCoop, false, "Partner copy forces allowCoop=false to block chains")
        AssertEqual(copyB.sharedByAccount, "@PlayerA", "Records sharedByAccount=@PlayerA")
        AssertEqual(copyB.sharedByCharacterName, "HeroA", "Records sharedByCharacterName=HeroA")
        AssertEqual(copyB.senderCharacterName, "MasterGM", "Preserves original Master character name")
        AssertEqual(RPQuest.QuestRepository:CanShareQuestCoop(copyB), false, "Partner B cannot re-share copy")

        RPQuest.QuestRepository:AcceptOfferedQuest(copyB.id)
        RPQuest.MailTransport:OnMailboxOpened()
        AssertEqual(#sentMails, 0, "Partner B sends 0 acceptance mails to Master")

        copyB.targets[1].currentCount = 1
        RPQuest.QuestRepository:RecordTargetEliminated("Cultist", nil, copyB, copyB.targets[1])
        AssertEqual(copyB.completed, true, "Partner B completes local copy")
        AssertEqual(#sentMails, 0, "Partner B sends 0 completion mails to Master")

        _G.SendMail = origSendMail
        _G.RequestOpenMailbox = origReqOpen
        _G.CloseMailbox = origClose
        _G.GetNextMailId = origGetNext
        _G.GetMailItemInfo = origGetInfo
        _G.ReadMail = origReadMail
        _G.DeleteMail = origDeleteMail
        ResetGroupMock()
    end)

    RunTest("Issue #225: CoopTracker 60m + 15s strict solidarity failure vs. disconnect/leave individual continuation", function()
        ResetGroupMock()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local sv = RPQuest.QuestRepository:GetDefaults()
        RPQuest.QuestRepository:Initialize(sv)
        RPQuest.CoopTracker:Initialize()
        RPQuest.MailTransport:Initialize()

        local sentMails = {}
        local origSendMail = _G.SendMail
        local origReqOpen = _G.RequestOpenMailbox
        local origClose = _G.CloseMailbox
        _G.SendMail = function(to, subject, body)
            table.insert(sentMails, { to = to, subject = subject, body = body })
        end
        _G.RequestOpenMailbox = function() end
        _G.CloseMailbox = function() end

        -- Host quest with 2 partners (B and C)
        local hostQuest = RPQuest.QuestRepository:BuildQuestRecord(1, "Escort Patrol", "Stay within 60m", {
            { name = "Bandit", requiredCount = 1, currentCount = 0 },
        }, {
            allowCoop = true,
            senderDisplayName = "@Master",
            status = RPQuest.Constants.QUEST_STATUS.ACTIVE,
        }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        table.insert(sv.quests, hostQuest)
        sv.nextId = 2
        RPQuest.QuestRepository:Initialize(sv)
        RPQuest.QuestRepository:RecordCoopPartners(hostQuest.id, {
            { accountName = "@PartnerB", characterName = "CharB" },
            { accountName = "@PartnerC", characterName = "CharC" },
        })

        mockState.isGrouped = true
        mockState.now = 1000
        mockState.groupUnitOrder = { "group1", "group2", "group3" }
        mockState.groupUnits = {
            group1 = { displayName = "@PlayerA", characterName = "HeroA", online = true },
            group2 = { displayName = "@PartnerB", characterName = "CharB", online = true, zoneId = 381, worldX = 12000, worldZ = 20000 },
            group3 = { displayName = "@PartnerC", characterName = "CharC", online = true, zoneId = 381, worldX = 12500, worldZ = 20000 },
        }
        RPQuest.CoopTracker:UpdatePollingState()
        AssertEqual(RPQuest.CoopTracker._isPolling, true, "CoopTracker starts polling on active co-op quest")

        -- 1. Partner C disconnects -> detaches cleanly without failing Host A
        mockState.groupUnits.group3.online = false
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Partner disconnect does NOT fail Host quest")
        AssertEqual(hostQuest.coopPartners[2].detached, true, "Offline Partner C marked detached=true")
        AssertEqual(hostQuest.coopPartners[1].detached, false, "Online in-range Partner B stays attached")

        -- 2. Partner B moves > 60m (7000 units away) -> grace warning at t=1000, recovers at t=1010 -> does not fail
        mockState.alerts = {}
        mockState.groupUnits.group2.worldX = 17000
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Does not fail immediately on first out-of-range tick")
        AssertTrue(#mockState.alerts >= 1 and mockState.alerts[#mockState.alerts].text:find("CharB", 1, true) ~= nil, "Shows tether warning naming CharB")

        mockState.now = 1010
        mockState.groupUnits.group2.worldX = 13000
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Returning within 60m clears grace timer")

        -- 3. Partner B moves > 60m again at t=2000 and stays away until t=2015 -> strict solidarity failure + mail to @Master
        mockState.now = 2000
        mockState.groupUnits.group2.worldX = 18000
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Grace window starts fresh at t=2000")

        mockState.now = 2014
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Still within 15s grace at t=2014")

        mockState.now = 2015
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, true, "Quest fails strictly at 15s out-of-range while online in group")
        RPQuest.MailTransport:OnMailboxOpened()
        AssertEqual(#sentMails, 1, "Host A auto-sends [RPQuest:Failed] report to @Master")
        local decFail = RPQuest.ShareCodec:DecodeCompletion(sentMails[1].body)
        AssertTrue(decFail ~= nil and decFail.failed == true, "Decoded failure report")
        AssertTrue(type(decFail.coopPartnerNames) == "table" and #decFail.coopPartnerNames == 1 and decFail.coopPartnerNames[1] == "CharB", "Failure report attributes active Partner B and excludes detached Partner C")
        RPQuest.MailTransport:OnMailSendSuccess("@Master")

        -- 4. Partner copy side: Host leaving group switches copy to individual progress without failing
        local copyQuest = RPQuest.QuestRepository:BuildQuestRecord(5, "Partner Copy", "Desc", {
            { name = "Bandit", requiredCount = 1, currentCount = 0 },
        }, {
            isCoopCopy = true,
            sharedByAccount = "@PlayerA",
            sharedByCharacterName = "HeroA",
            status = RPQuest.Constants.QUEST_STATUS.ACTIVE,
        }, RPQuest.Constants.QUEST_ROLE.RECEIVED)
        table.insert(sv.quests, copyQuest)
        RPQuest.QuestRepository._questById[5] = copyQuest
        RPQuest.QuestRepository:SetActiveQuest(copyQuest.id)

        mockState.displayName = "@PartnerB"
        mockState.isGrouped = false
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(copyQuest.failed, false, "Host leaving group does not fail Partner copy")
        AssertEqual(copyQuest.coopDetached, true, "Partner copy transitions to coopDetached=true (individual)")
        AssertEqual(RPQuest.CoopTracker._isPolling, false, "CoopTracker stops polling once detached")

        _G.SendMail = origSendMail
        _G.RequestOpenMailbox = origReqOpen
        _G.CloseMailbox = origClose
        ResetGroupMock()
    end)

    RunTest("Issue #225: Shared group combat (with locationRequired) & discovery tracking + Master UI attribution", function()
        ResetGroupMock()
        mockState.language = "en"
        RPQuest.Locale:Initialize("en")

        local sv = RPQuest.QuestRepository:GetDefaults()
        RPQuest.QuestRepository:Initialize(sv)
        RPQuest.CoopTracker:Initialize()
        RPQuest.CombatTracker:Initialize()
        RPQuest.DiscoveryTracker:Initialize()
        RPQuest.MailTransport:Initialize()
        RPQuest.JournalTab:Initialize()

        local sentMails = {}
        local origSendMail = _G.SendMail
        local origReqOpen = _G.RequestOpenMailbox
        local origClose = _G.CloseMailbox
        local origGetNext = _G.GetNextMailId
        local origGetInfo = _G.GetMailItemInfo
        local origReadMail = _G.ReadMail
        local origDeleteMail = _G.DeleteMail
        _G.SendMail = function(to, subject, body)
            table.insert(sentMails, { to = to, subject = subject, body = body })
        end
        _G.RequestOpenMailbox = function() end
        _G.CloseMailbox = function() end
        _G.DeleteMail = function() end

        -- Master creates quest with allowCoop=true, 1 location-required target (radius 800 = 8m) & 1 discovery point
        RPQuest.QuestRepository:ResetDraft()
        RPQuest.QuestRepository:SetDraftCapturedTarget({
            targetName = "Necromancer",
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
        })
        RPQuest.QuestRepository:CaptureDraftTargetLocation(1, 381, 13000, 20000, 800)
        RPQuest.QuestRepository:UpdateDraftTarget(1, { locationRequired = true })
        RPQuest.QuestRepository:AddDraftDiscoveryPoint({
            zoneId = 381,
            worldX = 13200,
            worldY = 500,
            worldZ = 20000,
            mapId = 32,
            x = 0.5,
            y = 0.5,
            radius = 800,
            message = "Altar discovered!",
            required = true,
        })
        RPQuest.QuestRepository:UpdateDraftFields({
            allowCoop = true,
            recipientAccount = "@PlayerA",
        })
        local masterQuest = RPQuest.QuestRepository:SaveDraft("Sanctum Raid", "Defeat the Necromancer together")
        RPQuest.QuestRepository:MarkPreparedQuestSent(masterQuest.id, "@PlayerA")
        local code = RPQuest.QuestRepository:ExportQuestToCode(masterQuest.id)

        -- Player A receives, accepts, and shares with PartnerB (who stands at X=13000, 30m away from A at X=10000)
        local questA = RPQuest.QuestRepository:ImportQuestFromCode(code, "@Master", {
            status = RPQuest.Constants.QUEST_STATUS.ACTIVE,
            sourceMailId = "sanctum_1",
        })
        RPQuest.QuestRepository:RecordCoopPartners(questA.id, {
            { accountName = "@PartnerB", characterName = "Valaste" },
        })

        mockState.isGrouped = true
        mockState.worldX = 10000
        mockState.worldZ = 20000
        mockState.groupUnitOrder = { "group1", "group2" }
        mockState.groupUnits = {
            group1 = { displayName = "@PlayerA", characterName = "HeroA", online = true },
            group2 = { displayName = "@PartnerB", characterName = "Valaste", online = true, zoneId = 381, worldX = 13100, worldZ = 20000 },
        }

        -- 1. DiscoveryTracker triggers discovery via PartnerB's position (A is 32m away from 8m point, PartnerB is 1m away, within 60m tether)
        RPQuest.DiscoveryTracker:UpdatePollingState()
        RPQuest.DiscoveryTracker:OnUpdateTick()
        AssertEqual(questA.discoveries[1].discovered, true, "PartnerB position within 60m tether triggers discovery for Player A")

        -- 2. CombatTracker counts COMBAT_UNIT_TYPE_GROUP kill and satisfies locationRequired via PartnerB's position
        RPQuest.CombatTracker:OnCombatEvent(
            EVENT_COMBAT_EVENT, ACTION_RESULT_DIED, false, "", 0, 0,
            "Valaste", COMBAT_UNIT_TYPE_GROUP, "Necromancer", 0, 0, 0, 0, false, 1, 777, 0
        )
        AssertEqual(questA.failed, false, "PartnerB inside 8m target circle satisfies locationRequired for group kill")
        AssertEqual(questA.completed, true, "Quest completes upon PartnerB group kill + discovery")

        -- 3. Player A auto-mails [RPQuest:Done] to @Master; Master ingests and displays Valaste in Sent status
        RPQuest.MailTransport:OnMailboxOpened()
        AssertEqual(#sentMails, 1, "Player A auto-sent completion mail to @Master")
        local doneSubject = sentMails[1].subject
        local doneBody = sentMails[1].body
        RPQuest.MailTransport:OnMailSendSuccess("@Master")

        _G.GetNextMailId = function(prev) return (prev == nil) and 950 or nil end
        _G.GetMailItemInfo = function(id)
            if id == 950 then
                return "@PlayerA", "HeroA", doneSubject, "", true, false, false, false, 0, 0, 0, 30, 1, 0
            end
        end
        _G.ReadMail = function(id) return (id == 950) and doneBody or "" end

        RPQuest.MailTransport:ScanInbox(false)
        AssertEqual(RPQuest.QuestRepository:GetQuestResolution(masterQuest), "completed", "Master quest marked completed")
        RPQuest.JournalTab:SelectQuest(masterQuest.id)
        RPQuest.JournalTab:Refresh()
        local statusText = RPQuest.JournalTab.detailStatus:GetText() or ""
        AssertTrue(statusText:find("HeroA", 1, true) ~= nil, "Master detail status shows Player A character")
        AssertTrue(statusText:find("Valaste", 1, true) ~= nil, "Master detail status attributes co-op partner Valaste")

        _G.SendMail = origSendMail
        _G.RequestOpenMailbox = origReqOpen
        _G.CloseMailbox = origClose
        _G.GetNextMailId = origGetNext
        _G.GetMailItemInfo = origGetInfo
        _G.ReadMail = origReadMail
        _G.DeleteMail = origDeleteMail
        ResetGroupMock()
    end)
end
