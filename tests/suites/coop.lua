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

        -- RPQC1 completion & failure attribution with active vs detached vs un-encountered partners
        decCoop.completed = true
        decCoop.coopPartners = {
            { accountName = "@PartnerB", characterName = "Lyris", detached = false, encountered = true },
            { accountName = "@PartnerC", characterName = "Sai Sahan", detached = true, encountered = true },
            { accountName = "@PartnerD", characterName = "Abnur;Tharn|II", detached = false },
            { accountName = "@PartnerNeverMet", characterName = "@PartnerNeverMet", detached = false, encountered = false },
        }
        local compCode, compErr = RPQuest.ShareCodec:EncodeCompletion(decCoop, "HeroA", 500000)
        AssertTrue(compCode ~= nil, "EncodeCompletion with coopPartners succeeds: " .. tostring(compErr))

        local okVal, valRes = RPQuest.ShareCodec:ValidateResultForQuest(q2, compCode)
        AssertEqual(okVal, true, "Master validates co-op completion code against prepared quest")
        AssertEqual(valRes.characterName, "HeroA", "Host character preserved")
        AssertTrue(type(valRes.coopPartnerNames) == "table" and #valRes.coopPartnerNames == 2, "2 encountered non-detached partners attributed (un-encountered excluded)")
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

        -- Stealth detection blocks sharing
        questA.wasDetected = true
        local okDet, errDet = RPQuest.MailTransport:SendCoopQuestToGroup(questA)
        AssertEqual(okDet, false, "Cannot share after stealth detection")
        AssertEqual(errDet, "ERR_COOP_STEALTH_DETECTED", "Returns ERR_COOP_STEALTH_DETECTED")
        questA.wasDetected = false

        -- Valid 3-player group WITHOUT requiring <= 60m or same zone at send time (#448); Player A had 1/2 prior kill -> reset to 0 on share; Partner C fails mail send
        questA.targets[1].currentCount = 1
        mockState.groupUnitOrder = { "group1", "group2", "group3", "groupComp" }
        mockState.groupUnits = {
            group1 = { displayName = "@PlayerA", characterName = "HeroA", online = true },
            group2 = { displayName = "@PartnerB", characterName = "CharB", online = true, zoneId = 999, worldX = 85000, worldZ = 90000, sameInstance = false },
            group3 = { displayName = "@PartnerC", characterName = "CharC", online = true, zoneId = 381, worldX = 45000, worldZ = 21000 },
            groupComp = { characterName = "Bastian", isCompanion = true, online = true },
        }

        local okShare, shareErr = RPQuest.MailTransport:SendCoopQuestToGroup(questA)
        AssertEqual(okShare, true, "SendCoopQuestToGroup queues group mails regardless of zone/distance: " .. tostring(shareErr))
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
        AssertEqual(questA.coopPartners[1].encountered, false, "PartnerB starts waiting for first encounter")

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

        -- 0. First in-range encounter activates tether for Partner B and Partner C (#448)
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.coopPartners[1].encountered, true, "Partner B encountered in range")
        AssertEqual(hostQuest.coopPartners[2].encountered, true, "Partner C encountered in range")
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), false, "Countdown hidden while within 60m")

        -- 1. Partner C disconnects -> detaches cleanly without failing Host A
        mockState.groupUnits.group3.online = false
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Partner disconnect does NOT fail Host quest")
        AssertEqual(hostQuest.coopPartners[2].detached, true, "Offline Partner C marked detached=true")
        AssertEqual(hostQuest.coopPartners[1].detached, false, "Online in-range Partner B stays attached")

        -- 2. Partner B moves > 60m (7000 units away) -> grace warning + visible HUD countdown at t=1000, updates at t=1006, recovers at t=1010 -> hides countdown and does not fail
        mockState.alerts = {}
        mockState.groupUnits.group2.worldX = 17000
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Does not fail immediately on first out-of-range tick")
        AssertTrue(#mockState.alerts >= 1 and mockState.alerts[#mockState.alerts].text:find("CharB", 1, true) ~= nil, "Shows tether warning naming CharB")
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), true, "HUD countdown visible when out of range")
        AssertEqual(RPQuest.CoopTracker:GetRemainingGraceSeconds(), 15, "Starts at 15s remaining")
        AssertTrue(RPQuest.Announcements:GetCoopTetherCountdownText():find("15s", 1, true) ~= nil, "HUD countdown displays 15s")

        mockState.now = 1006
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(RPQuest.CoopTracker:GetRemainingGraceSeconds(), 9, "Remaining seconds update to 9s")
        AssertTrue(RPQuest.Announcements:GetCoopTetherCountdownText():find("9s", 1, true) ~= nil, "HUD countdown displays 9s")

        mockState.now = 1010
        mockState.groupUnits.group2.worldX = 13000
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Returning within 60m clears grace timer")
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), false, "HUD countdown hides upon returning within 60m")

        -- 3. Partner B moves > 60m again at t=2000 and stays away until t=2015 -> strict solidarity failure + hides countdown + mail to @Master
        mockState.now = 2000
        mockState.groupUnits.group2.worldX = 18000
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Grace window starts fresh at t=2000")
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), true, "HUD countdown reappears at t=2000")

        mockState.now = 2014
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, false, "Still within 15s grace at t=2014")
        AssertTrue(RPQuest.Announcements:GetCoopTetherCountdownText():find("1s", 1, true) ~= nil, "HUD countdown displays 1s at t=2014")

        mockState.now = 2015
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(hostQuest.failed, true, "Quest fails strictly at 15s out-of-range while online in group")
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), false, "HUD countdown hides when quest fails")
        RPQuest.MailTransport:OnMailboxOpened()
        AssertEqual(#sentMails, 1, "Host A auto-sends [RPQuest:Failed] report to @Master")
        local decFail = RPQuest.ShareCodec:DecodeCompletion(sentMails[1].body)
        AssertTrue(decFail ~= nil and decFail.failed == true, "Decoded failure report")
        AssertTrue(type(decFail.coopPartnerNames) == "table" and #decFail.coopPartnerNames == 1 and decFail.coopPartnerNames[1] == "CharB", "Failure report attributes active Partner B and excludes detached Partner C")
        RPQuest.MailTransport:OnMailSendSuccess("@Master")

        -- 4. Partner copy side: waiting-for-encounter ignores absence of group, then after first encounter Host leaving group switches copy to individual progress without failing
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
        AssertEqual(copyQuest.coopEncountered, false, "Copy remains waiting for first encounter while ungrouped")
        AssertEqual(copyQuest.coopDetached, false, "Copy does NOT detach before first encounter")
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), false, "No countdown before first encounter")

        -- Meet Host A in range -> tether activates on copy side, shows countdown when > 60m, then detaches on group leave
        mockState.isGrouped = true
        mockState.groupUnitOrder = { "group1", "group2" }
        mockState.groupUnits = {
            group1 = { displayName = "@PlayerA", characterName = "HeroA", online = true, zoneId = 381, worldX = 12000, worldZ = 20000 },
            group2 = { displayName = "@PartnerB", characterName = "CharB", online = true, zoneId = 381, worldX = 10000, worldZ = 20000 },
        }
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(copyQuest.coopEncountered, true, "Copy marks coopEncountered=true on first <= 60m encounter")

        mockState.now = 3000
        mockState.groupUnits.group1.worldX = 18000
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), true, "Partner copy also sees 15s HUD countdown when out of range")
        AssertTrue(RPQuest.Announcements:GetCoopTetherCountdownText():find("HeroA", 1, true) ~= nil, "Partner copy countdown names HeroA")

        mockState.isGrouped = false
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(copyQuest.failed, false, "Host leaving group does not fail Partner copy")
        AssertEqual(copyQuest.coopDetached, true, "Partner copy transitions to coopDetached=true (individual)")
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), false, "Partner copy countdown hides on detach")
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

    RunTest("Issue #448: Async @account sharing (ungrouped, <=3 cap), deferred first-encounter character resolution, local parity & Master receiving [RPQuest:Coop]", function()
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
        local origGetAbilityIcon = _G.GetAbilityIcon
        _G.SendMail = function(to, subject, body)
            table.insert(sentMails, { to = to, subject = subject, body = body })
        end
        _G.RequestOpenMailbox = function() end
        _G.CloseMailbox = function() end
        _G.DeleteMail = function() end
        _G.GetAbilityIcon = function(abilityId)
            if abilityId == 99100 then
                return "/esoui/art/icons/ability_vampire_002_feed.dds"
            end
            return ""
        end

        -- 1. Player A (ungrouped!) receives a co-op quest and shares via @Account dialog / SendCoopQuestToAccounts
        local baseQuest = RPQuest.QuestRepository:BuildQuestRecord(1, "Midnight Hunt", "Hunt together", {
            {
                name = "Bloodfiend",
                requiredCount = 1,
                currentCount = 0,
                zoneId = 381,
                worldX = 13000,
                worldZ = 20000,
                radius = 800,
                locationRequired = true,
                customMessage = "Generic kill msg",
                customMessageInLocation = "Slain inside the ritual circle!",
                areaCenterX = 0.5,
                areaCenterY = 0.5,
                areaRadius = 0.039,
                targetX = 0.5,
                targetY = 0.5,
            },
        }, {
            allowCoop = true,
            mapId = 32,
            zoneId = 381,
            mapName = "Auridon",
            targetX = 0.5,
            targetY = 0.5,
            senderCharacterName = "MasterGM",
            discoveries = {
                {
                    zoneId = 381,
                    worldX = 13500,
                    worldY = 500,
                    worldZ = 20000,
                    mapId = 32,
                    x = 0.5,
                    y = 0.5,
                    radius = 600,
                    message = "Hidden crypt sigil found!",
                    required = true,
                    discovered = false,
                },
            },
            dialogues = {
                {
                    npcName = "Captive Priest",
                    zoneId = 381,
                    clue = "Who attacked?",
                    response = "Stay back!",
                    vampireAltEnabled = true,
                    vampireAltText = "His blood reveals the crypt entrance!",
                    required = true,
                    executed = false,
                },
            },
        }, RPQuest.Constants.QUEST_ROLE.PREPARED)
        local rpq3Code = RPQuest.ShareCodec:EncodeQuest(baseQuest)

        local questA = RPQuest.QuestRepository:ImportQuestFromCode(rpq3Code, "@Master", {
            status = RPQuest.Constants.QUEST_STATUS.ACTIVE,
            sourceMailId = "async_coop_1",
        })
        RPQuest.JournalTab:SelectQuest(questA.id)
        RPQuest.JournalTab:Refresh()
        AssertEqual(RPQuest.JournalTab.btnShareCoop:IsHidden(), false, "Quick Share with Group button visible")
        AssertEqual(RPQuest.JournalTab.btnShareCoopAccounts:IsHidden(), false, "Share with @Account button visible")
        AssertTrue(ESO_Dialogs["RPQUEST_SHARE_COOP_ACCOUNTS"] ~= nil, "Share Co-op @Account dialog registered")

        -- Validation checks on @Account parsing (ungrouped!)
        mockState.isGrouped = false
        local okEmpty, errEmpty = RPQuest.MailTransport:SendCoopQuestToAccounts(questA, " , ; ")
        AssertEqual(okEmpty, false, "Rejects blank account list")
        AssertEqual(errEmpty, "ERR_MAIL_NO_RECIPIENTS", "Returns ERR_MAIL_NO_RECIPIENTS")

        local okSelf, errSelf = RPQuest.MailTransport:SendCoopQuestToAccounts(questA, "@PartnerB, @playera")
        AssertEqual(okSelf, false, "Rejects self account")
        AssertEqual(errSelf, "ERR_MAIL_SELF_RECIPIENT", "Returns ERR_MAIL_SELF_RECIPIENT")

        local okTooMany, errTooMany = RPQuest.MailTransport:SendCoopQuestToAccounts(questA, "@B, @C, @D, @E")
        AssertEqual(okTooMany, false, "Rejects > 3 partner @accounts")
        AssertEqual(errTooMany, "ERR_COOP_TOO_MANY_PARTNERS", "Returns ERR_COOP_TOO_MANY_PARTNERS")

        -- Valid async share while ungrouped (normalizes bare account names & deduplicates)
        local dlg = ESO_Dialogs["RPQUEST_SHARE_COOP_ACCOUNTS"]
        dlg.buttons[1].callback({ data = { questId = questA.id }, _editText = "Master, @PartnerC, @master" })
        RPQuest.MailTransport:OnMailboxOpened()
        AssertEqual(#sentMails, 1, "Dispatched first async co-op mail while ungrouped")
        AssertEqual(sentMails[1].to, "@Master", "Normalized bare Master to @Master")
        AssertEqual(sentMails[1].subject, "[RPQuest:Coop] Midnight Hunt", "Async share uses [RPQuest:Coop] subject")
        local coopMailBody = sentMails[1].body
        RPQuest.MailTransport:OnMailSendSuccess("@Master")
        AssertEqual(#sentMails, 2, "Dispatched deduplicated second async co-op mail")
        AssertEqual(sentMails[2].to, "@PartnerC", "Second async mail sent to @PartnerC")
        RPQuest.MailTransport:OnMailSendSuccess("@PartnerC")

        AssertEqual(#questA.coopPartners, 2, "2 async partners recorded")
        AssertEqual(questA.coopPartners[1].encountered, false, "Partner 1 (@Master) starts waiting for encounter")
        AssertEqual(questA.coopPartners[2].encountered, false, "Partner 2 (@PartnerC) starts waiting for encounter")

        -- Before first encounter: ungrouped, offline, or > 60m in another zone does NOT detach or start timer
        mockState.now = 5000
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(questA.coopPartners[1].detached, false, "Ungrouped async partner not detached")
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), false, "No countdown while waiting for encounter")

        mockState.isGrouped = true
        mockState.groupUnitOrder = { "group1", "group2", "group3" }
        mockState.groupUnits = {
            group1 = { displayName = "@PlayerA", characterName = "HeroA", online = true },
            group2 = { displayName = "@Master", characterName = "MasterGM", online = true, zoneId = 999, worldX = 50000, worldZ = 50000 },
            group3 = { displayName = "@PartnerC", characterName = "ScoutC", online = false, zoneId = 381, worldX = 50000, worldZ = 20000 },
        }
        mockState.now = 5020
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(questA.coopPartners[1].encountered, false, "Different-zone partner still waiting for encounter")
        AssertEqual(questA.coopPartners[1].detached, false, "Different-zone partner not detached before meeting")
        AssertEqual(questA.coopPartners[2].detached, false, "Offline partner not detached before meeting")
        AssertEqual(RPQuest.Announcements:IsCoopTetherCountdownVisible(), false, "Still no 15s timer before first <= 60m encounter")

        -- First encounter with @Master ("MasterGM") at <= 60m; @PartnerC never shows up
        mockState.groupUnits.group2.zoneId = 381
        mockState.groupUnits.group2.worldX = 13000
        mockState.groupUnits.group2.worldZ = 20000
        RPQuest.CoopTracker:OnUpdateTick()
        AssertEqual(questA.coopPartners[1].encountered, true, "@Master transitions to encountered=true on first <= 60m match")
        AssertEqual(questA.coopPartners[1].characterName, "MasterGM", "Async @Master characterName resolved to MasterGM upon encounter")
        AssertEqual(questA.coopPartners[2].encountered, false, "@PartnerC remains waiting for encounter")

        -- Local parity on Host A:
        -- (a) Group Vampire Feed kill by MasterGM resolves required dialogue + announces feed discovery text on Host A
        mockState.csaMessages = {}
        RPQuest.CombatTracker:OnCombatEvent(
            EVENT_COMBAT_EVENT, ACTION_RESULT_DIED, false, "", 0, 0,
            "MasterGM", COMBAT_UNIT_TYPE_GROUP, "Captive Priest", 0, 0, 0, 0, false, 2, 8801, 99100
        )
        AssertEqual(questA.dialogues[1].executed, true, "Group Vampire Feed resolves dialogue locally for teammate")
        AssertEqual(questA.dialogues[1].vampireAltUnlocked, true, "Group Vampire Feed unlocks vampireAlt text locally")

        -- (b) Host A lands PLAYER killing blow from X=10000 (outside 8m circle) while MasterGM stands inside 8m circle at X=13000 -> satisfies locationRequired & announces customMessageInLocation!
        mockState.chatMessages = {}
        RPQuest.DiscoveryTracker:UpdatePollingState()
        mockState.groupUnits.group2.worldX = 13500
        RPQuest.DiscoveryTracker:OnUpdateTick()
        AssertEqual(questA.discoveries[1].discovered, true, "Discovery triggered via MasterGM position")

        sentMails = {}
        mockState.groupUnits.group2.worldX = 13000
        RPQuest.CombatTracker:OnCombatEvent(
            EVENT_COMBAT_EVENT, ACTION_RESULT_DIED, false, "", 0, 0,
            "HeroA", COMBAT_UNIT_TYPE_PLAYER, "Bloodfiend", 0, 0, 0, 0, false, 1, 8802, 0
        )
        AssertEqual(questA.failed, false, "PLAYER kill uses in-range partner position to satisfy locationRequired")
        AssertEqual(questA.completed, true, "Host A completes quest with full local parity")
        local sawInLocMsg = false
        for _, msg in ipairs(mockState.chatMessages) do
            if msg:find("Slain inside the ritual circle!", 1, true) then
                sawInLocMsg = true
            end
        end
        AssertEqual(sawInLocMsg, true, "Host A receives customMessageInLocation on co-op kill")

        RPQuest.MailTransport:OnMailboxOpened()
        AssertEqual(#sentMails, 1, "Host A auto-sends [RPQuest:Done] report to @Master")
        local doneSubject = sentMails[1].subject
        local doneBody = sentMails[1].body
        RPQuest.MailTransport:OnMailSendSuccess("@Master")
        local parsedRpqc1 = RPQuest.MailInbox:ParseCompletionMailBody(doneBody)
        local decDone = RPQuest.ShareCodec:DecodeCompletion(parsedRpqc1)
        AssertTrue(decDone ~= nil and type(decDone.coopPartnerNames) == "table" and #decDone.coopPartnerNames == 1, "Only encountered partner attributed (un-encountered @PartnerC excluded)")
        AssertEqual(decDone.coopPartnerNames[1], "MasterGM", "Attributed resolved characterName MasterGM")

        -- 2. Master side (#448): Master holds PREPARED (DRAFT + SENT) quests AND receives, accepts, activates, and completes [RPQuest:Coop] copy of the SAME quest!
        ResetGroupMock()
        mockState.displayName = "@Master"
        mockState.playerName = "MasterGM"
        local svMaster = RPQuest.QuestRepository:GetDefaults()
        RPQuest.QuestRepository:Initialize(svMaster)
        RPQuest.CoopTracker:Initialize()
        RPQuest.CombatTracker:Initialize()
        RPQuest.DiscoveryTracker:Initialize()
        RPQuest.MailTransport:Initialize()
        RPQuest.JournalTab:Initialize()
        sentMails = {}

        -- Seed Master's SENT quest (exact same quest!) + a DRAFT quest currently active in local test mode with dirty progress
        local masterSent = RPQuest.QuestRepository:BuildQuestRecord(10, baseQuest.title, baseQuest.description, baseQuest.targets, baseQuest, RPQuest.Constants.QUEST_ROLE.PREPARED)
        local masterDraft = RPQuest.QuestRepository:BuildQuestRecord(11, "Draft Contract", "Testing", {
            { name = "Skeever", requiredCount = 2, currentCount = 1 },
        }, {}, RPQuest.Constants.QUEST_ROLE.PREPARED)
        table.insert(svMaster.quests, masterSent)
        table.insert(svMaster.quests, masterDraft)
        svMaster.nextId = 12
        RPQuest.QuestRepository:Initialize(svMaster)
        RPQuest.QuestRepository:MarkPreparedQuestSent(masterSent.id, "@PlayerA")
        RPQuest.QuestRepository:SetActiveQuest(masterDraft.id)
        masterDraft.targets[1].currentCount = 1

        -- Master ingests [RPQuest:Coop] mail from @PlayerA
        _G.GetNextMailId = function(prev) return (prev == nil) and 980 or nil end
        _G.GetMailItemInfo = function(id)
            if id == 980 then
                return "@PlayerA", "HeroA", "[RPQuest:Coop] Midnight Hunt", "", true, false, false, false, 0, 0, 0, 30, 1, 0
            end
        end
        _G.ReadMail = function(id) return (id == 980) and coopMailBody or "" end

        RPQuest.MailTransport:ScanInbox(false)
        local masterReceived = RPQuest.QuestRepository:GetQuestsByRole(RPQuest.Constants.QUEST_ROLE.RECEIVED)
        AssertEqual(#masterReceived, 1, "Master imported [RPQuest:Coop] copy into RECEIVED role alongside PREPARED quests")
        local masterCopy = masterReceived[1]
        AssertEqual(masterCopy.isCoopCopy, true, "Master copy marked isCoopCopy=true")
        AssertEqual(masterCopy.coopEncountered, false, "Master copy starts waiting for encounter")
        AssertEqual(RPQuest.QuestRepository:IsPreparedQuest(masterSent), true, "Original SENT quest remains PREPARED")

        -- Master accepts the offered co-op copy -> resets dirty PREPARED test quest and activates co-op copy cleanly
        local acceptedOk = RPQuest.QuestRepository:AcceptOfferedQuest(masterCopy.id)
        AssertEqual(acceptedOk, true, "Master accepts [RPQuest:Coop] copy")
        AssertEqual(RPQuest.QuestRepository:GetActiveQuest().id, masterCopy.id, "Master co-op copy becomes active quest")
        AssertEqual(masterDraft.targets[1].currentCount, 0, "Accepting co-op copy cleanly resets previously tested PREPARED draft")
        AssertEqual(#sentMails, 0, "Master co-op copy sends 0 acceptance mails")

        -- 3-player spread parity on Master's co-op copy:
        -- MasterGM at X=7200 (-28m from Host A at X=10000), Partner C at X=13500 (+35m from Host A, 63m > 60m from MasterGM!)
        mockState.isGrouped = true
        mockState.worldX = 7200
        mockState.worldZ = 20000
        mockState.groupUnitOrder = { "group1", "group2", "group3" }
        mockState.groupUnits = {
            group1 = { displayName = "@PlayerA", characterName = "HeroA", online = true, zoneId = 381, worldX = 10000, worldZ = 20000 },
            group2 = { displayName = "@Master", characterName = "MasterGM", online = true, zoneId = 381, worldX = 7200, worldZ = 20000 },
            group3 = { displayName = "@PartnerC", characterName = "ScoutC", online = true, zoneId = 381, worldX = 13500, worldZ = 20000 },
        }
        mockState.csaMessages = {}
        mockState.chatMessages = {}
        RPQuest.DiscoveryTracker:UpdatePollingState()
        RPQuest.DiscoveryTracker:OnUpdateTick()
        AssertEqual(masterCopy.coopEncountered, true, "Master copy marks coopEncountered=true when <= 60m from Host A")
        AssertEqual(masterCopy.discoveries[1].discovered, true, "Master copy triggers discovery at Partner C position (35m from Host A, 63m from MasterGM)")

        -- Master copy receives same vampire feed & target completion announcements locally
        RPQuest.CombatTracker:OnCombatEvent(
            EVENT_COMBAT_EVENT, ACTION_RESULT_DIED, false, "", 0, 0,
            "HeroA", COMBAT_UNIT_TYPE_GROUP, "Captive Priest", 0, 0, 0, 0, false, 1, 8901, 99100
        )
        mockState.groupUnits.group1.worldX = 13000
        RPQuest.CombatTracker:OnCombatEvent(
            EVENT_COMBAT_EVENT, ACTION_RESULT_DIED, false, "", 0, 0,
            "HeroA", COMBAT_UNIT_TYPE_GROUP, "Bloodfiend", 0, 0, 0, 0, false, 1, 8902, 0
        )
        AssertEqual(masterCopy.completed, true, "Master completes [RPQuest:Coop] copy locally")
        AssertEqual(#sentMails, 0, "Master co-op copy sends 0 completion mails")
        AssertEqual(RPQuest.QuestRepository:GetQuestResolution(masterSent), nil, "Completing Master's co-op copy does not mutate Master's SENT contract")

        -- Master now receives Host A's [RPQuest:Done] mail -> resolves Master's SENT contract with MasterGM attributed!
        _G.GetNextMailId = function(prev) return (prev == nil) and 981 or nil end
        _G.GetMailItemInfo = function(id)
            if id == 981 then
                return "@PlayerA", "HeroA", doneSubject, "", true, false, false, false, 0, 0, 0, 30, 1, 0
            end
        end
        _G.ReadMail = function(id) return (id == 981) and doneBody or "" end
        RPQuest.MailTransport:ScanInbox(false)
        AssertEqual(RPQuest.QuestRepository:GetQuestResolution(masterSent), "completed", "Host A's RPQC1 report resolves Master's SENT contract")
        AssertTrue(type(masterSent.lastResult) == "table" and masterSent.lastResult.coopPartnerNames[1] == "MasterGM", "Master's SENT contract attributes MasterGM as co-op partner")

        -- Deleting an active RECEIVED quest on Master account never auto-activates PREPARED drafts/sent quests
        masterCopy.completed = false
        RPQuest.QuestRepository:SetActiveQuest(masterCopy.id)
        RPQuest.QuestRepository:DeleteQuest(masterCopy.id)
        AssertEqual(RPQuest.QuestRepository:GetActiveQuest(), nil, "Deleting active co-op copy does not auto-activate PREPARED quests")

        _G.SendMail = origSendMail
        _G.RequestOpenMailbox = origReqOpen
        _G.CloseMailbox = origClose
        _G.GetNextMailId = origGetNext
        _G.GetMailItemInfo = origGetInfo
        _G.ReadMail = origReadMail
        _G.DeleteMail = origDeleteMail
        _G.GetAbilityIcon = origGetAbilityIcon
        ResetGroupMock()
    end)
end
