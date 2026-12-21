-- ============================================================================
-- GameEngine: 总控状态机（Title -> Phase 1 -> PanDian -> Phase 2 -> Ending）
-- ============================================================================
local Rng = require("core/Rng")
local Clock = require("core/Clock")
local State = require("core/State")
local SaveService = require("core/SaveService")
local Audio = require("core/AudioService")
local Origins = require("config/Origins")
local Chapters = require("config/Chapters")
local Seats = require("config/Seats")
local Items = require("config/Items")
local Games = require("config/Games")
local Npcs = require("config/Npcs")
local P2Data = require("config/Phase2Data")
local EventsP1 = require("config/EventsP1")
local EventsP2 = require("config/EventsP2")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
local ManualPlay = require("phase1/ManualPlay")
local Market = require("phase1/Market")
local ItemMarket = require("phase1/ItemMarket")
local Studio = require("phase1/Studio")
local PanDian = require("phase1/PanDian")
local Crew = require("phase1/Crew")
local LiveEvents = require("phase1/LiveEvents")
local Skills = require("phase1/Skills")
local QQBus = require("phase1/QQBus")
local OrderGroup = require("phase1/OrderGroup")
local RedPacketGroup = require("phase1/RedPacketGroup")
local Browser = require("phase1/Browser")
local DailyLucky = require("phase1/DailyLucky")
local PrivateBoss = require("phase1/PrivateBoss")
local NightShift = require("phase1/NightShift")
local IdSniper = require("phase1/IdSniper")
local Collection = require("phase1/Collection")
local NpcStories = require("phase1/NpcStories")
local AuctionFlip = require("phase1/AuctionFlip")
local EsportsApp = require("phase1/EsportsApp")
local LifeFriends = require("phase1/LifeFriends")
local ShortVideo = require("phase1/ShortVideo")
local Girlfriend = require("phase1/Girlfriend")
local Tasks = require("phase1/Tasks")
local CafeSim = require("phase2/CafeSim")
local Competitor = require("phase2/Competitor")
local Regulars = require("phase2/Regulars")
local Expansion = require("phase2/Expansion")
local LeaderboardService = require("core/LeaderboardService")
local GameAlgoService = require("core/GameAlgoService")
local RedeemCodes = require("data/RedeemCodes")
local UpdateNotes = require("data/UpdateNotes")

local GameEngine = {}

GameEngine.mode = "title" -- "title" | "playing"
GameEngine.state = nil
GameEngine.rng = Rng.New(20261201)

local clockAccum = 0
local sliceCounter = 0
local p2HourAccum = 0
local onPhaseChangedCb = nil
local onEndingCb = nil
local onOpenEventCb = nil

function GameEngine.SetHooks(hooks)
    hooks = hooks or {}
    onPhaseChangedCb = hooks.onPhaseChanged
    onEndingCb = hooks.onEnding
    onOpenEventCb = hooks.onOpenEvent
end

function GameEngine.Init()
    SaveService.LoadPrefs()
    Audio.Init(SaveService.prefs)
    Audio.ApplyPrefs(SaveService.prefs)
end

function GameEngine.StartNewGame(originId)
    local origin = Origins.Get(originId)
    local s
    if SaveService.prefs.ngPlusUnlocked then
        s = Expansion.StartNewGamePlus(GameEngine.state, origin.id, SaveService.prefs)
        SaveService.SavePrefs()
    else
        s = State.New(origin, {
            seenUpdateNoteId = SaveService.prefs.seenUpdateNoteId or "",
        })
    end
    GameEngine.state = s
    GameEngine.mode = "playing"
    State.ClearRuntime()
    clockAccum, sliceCounter, p2HourAccum = 0, 0, 0
    Crew.InitRoster(s, GameEngine.rng)
    LiveEvents.RefreshFlips(s, GameEngine.rng, true)
    Browser.OnNewDay(s, GameEngine.rng)
    IdSniper.RefreshDaily(s, GameEngine.rng, true)
    AuctionFlip.Ensure(s, GameEngine.rng)
    LifeFriends.Ensure(s)
    Girlfriend.Ensure(s)
    ShortVideo.Ensure(s, GameEngine.rng)
    DailyLucky.OnMorning(s, GameEngine.rng)
    Tasks.Ensure(s)
    if s.pandian then PanDian.RecomputeTerms(s) end
    State.RecordAssetSnapshot(s)
    SaveService.ResetTimers()
    SaveService.SaveLocal(s)
    State.Toast("去前台核验身份证开卡")
    State.AddLog(s, "以「" .. origin.name .. "」开局，落地南城极速网吧")
    if onPhaseChangedCb then onPhaseChangedCb(s) end
    return s
end

function GameEngine.LoadStateIntoPlay(loadedState)
    if not loadedState then return false end
    GameEngine.state = loadedState
    if loadedState.phase == 1 and loadedState.p1 then
        NightShift.Ensure(loadedState)
        IdSniper.Ensure(loadedState, GameEngine.rng)
        AuctionFlip.Ensure(loadedState, GameEngine.rng)
        LifeFriends.Ensure(loadedState)
        Girlfriend.Ensure(loadedState)
        ShortVideo.Ensure(loadedState, GameEngine.rng)
        Tasks.Ensure(loadedState)
    end
    if loadedState.phase == 2 then
        loadedState._phase2CeremonyShown = true
        if loadedState.p2 then
            loadedState.p2.ceremonyShown = true
        end
    end
    if SaveService.prefs.seenUpdateNoteId and SaveService.prefs.seenUpdateNoteId ~= "" then
        loadedState.seenUpdateNoteId = SaveService.prefs.seenUpdateNoteId
    end
    if loadedState.pandian then
        PanDian.RecomputeTerms(loadedState)
    end
    GameEngine.mode = "playing"
    State.ClearRuntime()
    local nowSec = os.time()
    if common and common.get_server_time then
        local st = common.get_server_time()
        if type(st) == "number" and st > 0 then nowSec = math.floor(st) end
    end
    GameEngine.ComputeOfflineEarnings(loadedState, nowSec)
    clockAccum, sliceCounter, p2HourAccum = 0, 0, 0
    SaveService.ResetTimers()
    State.Bump(loadedState)
    if onPhaseChangedCb then onPhaseChangedCb(loadedState) end
    return true
end

function GameEngine.ReturnToTitle(skipSave)
    if GameEngine.state and not skipSave then
        SaveService.SaveLocal(GameEngine.state)
    end
    if skipSave then
        GameEngine.state = nil
    end
    GameEngine.mode = "title"
    State.ClearRuntime()
end

function GameEngine.SetSpeed(mul)
    local s = GameEngine.state
    if not s then return end
    s.speedMul = (mul == 2) and 2 or 1
    SaveService.prefs.speedMul = s.speedMul
    SaveService.SavePrefs()
    State.Bump(s)
end

function GameEngine.TogglePause()
    local s = GameEngine.state
    if not s then return end
    s.paused = not s.paused
    State.Bump(s)
end

-- ---------------------------------------------------------------------------
-- 章节推进与成就检查
-- ---------------------------------------------------------------------------
local function checkChapters()
    local s = GameEngine.state
    if not s then return end
    local assets = State.TotalAssets(s)

    if assets >= 1000 then s.achievements.first_pot = true end
    if s.day >= 10 then s.achievements.survivor_10 = true end

    local ch = s.chapter
    if s.phase == 1 then
        if ch == 0 and (assets >= 100 or s.day >= 2) then
            s.chapter = 1
            s.tutorialStep = 0
        elseif ch == 1 and assets >= 300 and s.day >= 4 then
            s.chapter = 2
            s.npcs.abiao.met = true
            s.npcs.qiangge.met = true
            s.npcs.bosslady.met = true
        elseif ch == 2 and (assets >= 2800 or (s.studio and s.studio.unlocked)) then
            s.chapter = 3
            s.npcs.laoli.met = true
            QQBus.PushNpc(s, "xiaoliu", "「拉3位好感≥85铁杆小弟，就能包厢收菜买网吧！」")
            State.runtime.chapterBanner = { title = "★ 开启铁杆团队冲刺阶段", subtitle = "培养3名好感≥85小弟包VIP包厢自动收菜，攒钱买股份！", t = 3.5 }
            State.AddLog(s, "积蓄达标，开启包厢工作室冲刺买网吧阶段")
        elseif ch == 3 and (assets >= 15000 or ((s.pandian and (s.pandian.sharePct or 0) >= 5)) or ((s.studio and s.studio.unlocked) and assets >= 12000)) then
            s.chapter = 4
            s.pandian.unlocked = true
            GameAlgoService.GlobalPoint(GameAlgoService.GLOBAL_POINTS.PASS_CHAPTER_4)
            QQBus.PushNpc(s, "laowang", "「老王松口愿意放股了：先尽调压估值，10%免网费、30%就能当管理员！」", {
                toastShort = "老王松口放股，速来企聊看消息",
            })
            State.runtime.chapterBanner = { title = "★ 开启网吧股份认购期", subtitle = "10%免网费，30%进二阶段，>50%当老板！", t = 3.8 }
            State.AddLog(s, "资产达标，开启极速网吧尽调与股份认购")
        end
        if GameEngine.CheckFriendUnlocks then
            GameEngine.CheckFriendUnlocks(s)
        end
    else
        local p2 = s.p2
        if ch == 5 and (p2.upgradesDone or 0) >= 3 and p2.reputation >= 3.6 then
            s.chapter = 6
            State.runtime.chapterBanner = { title = "店铺步入正轨", subtitle = "口碑与硬件稳升，可买正版与扩新分区！", t = 3.5 }
            State.AddLog(s, "经营里程碑：店铺步入正轨")
        elseif ch == 6 and p2.level >= 4 and p2.reputation >= 4.2 then
            s.chapter = 7
            State.runtime.chapterBanner = { title = "商战预警 · 对门开了连锁店", subtitle = "对手打响价格战！稳住团队与口碑迎战！", t = 3.8 }
            State.AddLog(s, "经营里程碑：迎来对门连锁商战")
        elseif ch == 7 and (p2.competitor.countered or 0) >= 2 and p2.reputation >= 4.4 then
            s.chapter = 8
            GameAlgoService.GlobalPoint(GameAlgoService.GLOBAL_POINTS.PASS_CHAPTER_8)
            State.runtime.chapterBanner = { title = "扩大商业版图", subtitle = "已解锁分店、电竞酒店与战队，向传奇结局冲刺！", t = 3.8 }
            State.AddLog(s, "经营里程碑：开启商业版图扩张")
        end
    end
end

-- ---------------------------------------------------------------------------
-- 随机事件调度（125+ 事件池）
-- ---------------------------------------------------------------------------
local function tryTriggerRandomEvent()
    local s = GameEngine.state
    if not s or State.runtime.activeEvent then return false end
    local pool = (s.phase == 1) and EventsP1.LIST or EventsP2.LIST
    s.recentRandomEvents = s.recentRandomEvents or {}
    local recentSet = {}
    for _, rid in ipairs(s.recentRandomEvents) do
        recentSet[rid] = true
    end
    local eligibleFresh, eligibleAll = {}, {}
    for _, ev in ipairs(pool) do
        local cdUntil = s.eventCooldowns[ev.id] or 0
        local dayGate = (s.phase == 1) and s.day or (s.p2.cafeDay or 1)
        if dayGate >= (ev.minDay or 1) and s.day >= cdUntil then
            if not ev.cond or ev.cond(s) then
                eligibleAll[#eligibleAll + 1] = ev
                if not recentSet[ev.id] then
                    eligibleFresh[#eligibleFresh + 1] = ev
                end
            end
        end
    end
    local candidates = (#eligibleFresh > 0) and eligibleFresh or eligibleAll
    if #candidates == 0 then return false end
    local picked = GameEngine.rng:Pick(candidates)
    if not picked then return false end

    s.eventCooldowns[picked.id] = s.day + math.max(12, picked.cd or 12)
    table.insert(s.recentRandomEvents, 1, picked.id)
    while #s.recentRandomEvents > 20 do
        table.remove(s.recentRandomEvents)
    end
    s.eventsSeenCount = (s.eventsSeenCount or 0) + 1
    State.runtime.activeEvent = picked
    Audio.Play("wb_phone")
    if onOpenEventCb then onOpenEventCb(picked) end
    State.Bump(s)
    return true
end

function GameEngine.DismissActiveEvent()
    State.runtime.activeEvent = nil
    local s = GameEngine.state
    if s then State.Bump(s) end
end

local function buildEventBadges(cost, fx, isP2)
    local out = {}
    local cashLabel = isP2 and "公账" or "现金"
    if cost and cost > 0 then out[#out + 1] = string.format("%s -¥%d", cashLabel, math.floor(cost)) end
    if not fx then return out end
    if fx.cash and fx.cash ~= 0 then
        out[#out + 1] = string.format("%s %s¥%d", cashLabel, fx.cash > 0 and "+" or "-", math.abs(math.floor(fx.cash)))
    end
    if fx.cardBalance and fx.cardBalance ~= 0 then
        out[#out + 1] = string.format("网卡 %s¥%d", fx.cardBalance > 0 and "+" or "-", math.abs(math.floor(fx.cardBalance)))
    end
    if fx.gold and fx.gold ~= 0 then
        out[#out + 1] = string.format("无色币 %s%.1f万", fx.gold > 0 and "+" or "", fx.gold)
    end
    if fx.en and fx.en ~= 0 then out[#out + 1] = string.format("精力 %+d", math.floor(fx.en)) end
    if fx.fu and fx.fu ~= 0 then out[#out + 1] = string.format("饱腹 %+d", math.floor(fx.fu)) end
    if fx.mo and fx.mo ~= 0 then out[#out + 1] = string.format("心情 %+d", math.floor(fx.mo)) end
    if fx.he and fx.he ~= 0 then out[#out + 1] = string.format("健康 %+d", math.floor(fx.he)) end
    if fx.hy and fx.hy ~= 0 then out[#out + 1] = string.format("卫生 %+d", math.floor(fx.hy)) end
    if fx.rep and fx.rep ~= 0 then out[#out + 1] = string.format("口碑 %+.1f", fx.rep) end
    if fx.authority and fx.authority ~= 0 then out[#out + 1] = string.format("威望 %+d", math.floor(fx.authority)) end
    if fx.trust_xiaoliu then out[#out + 1] = string.format("小刘好感 %+d", fx.trust_xiaoliu) end
    if fx.trust_suwanqing then out[#out + 1] = string.format("晚晴好感 %+d", fx.trust_suwanqing) end
    if fx.trust_laowang then out[#out + 1] = string.format("老王好感 %+d", fx.trust_laowang) end
    if fx.trust_laoli then out[#out + 1] = string.format("老李好感 %+d", fx.trust_laoli) end
    if fx.trust_mom then out[#out + 1] = string.format("妈妈好感 %+d", fx.trust_mom) end
    if fx.goldShock then out[#out + 1] = string.format("金价倍率 %.2fx", fx.goldShock) end
    if fx.regularBonus then out[#out + 1] = "解锁85折老客卡" end
    return out
end

function GameEngine.ResolveEventChoice(choiceIdx)
    local s = GameEngine.state
    local ev = State.runtime.activeEvent
    if not s or not ev then return nil end
    local ch = ev.choices and ev.choices[choiceIdx]
    if not ch then
        State.runtime.activeEvent = nil
        return nil
    end
    if ch.cond and not ch.cond(s) then
        State.Toast("当前不满足该选项条件")
        return nil
    end
    if ch.cost and ch.cost > 0 then
        if s.phase == 2 then
            if State.GetCompanyCash(s) < ch.cost then
                State.Toast("公司资金不足 ¥" .. ch.cost)
                return nil
            end
            State.ChargeCompanyCash(s, ch.cost)
        else
            if s.cash < ch.cost then
                State.Toast("现金不够 ¥" .. ch.cost)
                return nil
            end
            s.cash = s.cash - ch.cost
            State.RecordExpense(s, ch.cost, "other")
        end
    end
    local fx = ch.fx or {}
    if s.phase == 1 then
        Needs.ApplyFx(s, fx)
        if fx.cash and fx.cash > 0 then
            State.RecordIncome(s, fx.cash, "other", string.format("+¥%d 到账!", math.floor(fx.cash)))
        end
    else
        if fx.cash and fx.cash ~= 0 then
            if fx.cash > 0 then State.AddCompanyCash(s, fx.cash) else State.ChargeCompanyCash(s, -fx.cash) end
        end
        if fx.rep then s.p2.reputation = math.max(1.0, math.min(5.0, s.p2.reputation + fx.rep)) end
        if fx.authority then CafeSim.AddAuthority(s, fx.authority) end
        if fx.licenseDays then
            s.p2.licensed = true
            s.p2.licenseDays = (s.p2.licenseDays or 0) + fx.licenseDays
        end
        if fx.policyBrick then s.p2.policyBrickFriendly = true end
        if fx.policyAbiao then s.p2.policyAbiaoDesk = true end
        if fx.chronicHeal then
            s.p1.chronic.cervical = math.max(0, (s.p1.chronic.cervical or 0) - fx.chronicHeal)
            s.p1.chronic.stomach = math.max(0, (s.p1.chronic.stomach or 0) - fx.chronicHeal)
        end
        if fx.dropStaff and #s.p2.staff > 0 then
            local dropped = table.remove(s.p2.staff, #s.p2.staff)
            if dropped then
                if dropped.id == "suwanqing_mgr" then s.p2.suwanqingRetained = false end
                if dropped.id == "xiaoliu_mgr" then s.p2.xiaoliuManager = false end
            end
        end
        if fx.morale and s.p2.staff then
            for _, st in ipairs(s.p2.staff) do
                st.morale = math.max(10, math.min(100, (st.morale or 80) + fx.morale))
            end
        end
        if fx.fineRisk and fx.fineRisk > 0 then
            local roll = GameEngine.rng and GameEngine.rng:Next() or 0.5
            if roll < fx.fineRisk then
                local fine = 380
                State.ChargeCompanyCash(s, fine)
                s.p2.reputation = math.max(1.0, (s.p2.reputation or 3.0) - 0.12)
                State.AddLog(s, string.format("违规接待遭巡查处罚 -¥%d · 口碑-0.12★", fine))
                State.Toast(string.format("巡查突检翻车！罚款 -¥%d · 口碑-0.12★", fine))
            end
        end
        if fx.playTourney then
            Expansion.PlayTournament(s, GameEngine.rng, SaveService.prefs)
        end
        Competitor.ApplyEffect(s, fx)
    end
    local badges = buildEventBadges(ch.cost, fx, s.phase == 2)
    if ch.toast then State.Toast(ch.toast) end
    State.runtime.activeEvent = nil
    checkChapters()
    State.Bump(s)
    return {
        ok = true,
        title = ev.title or "突发事件",
        choiceLabel = ch.label or "确定",
        outcome = ch.toast or "事件处理完毕。",
        badges = badges,
    }
end

-- ---------------------------------------------------------------------------
-- 玩家快捷转发动作与刷卡上机状态机
-- ---------------------------------------------------------------------------
function GameEngine.VerifyIdCard()
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    s.p1.idVerified = true
    if (s.tutorialStep or 1) == 1 then
        s.tutorialStep = 2
    end
    Audio.Play("wb_click")
    State.Toast("身份已核验，选一档首充开卡吧")
    GameAlgoService.NewUserPoint(GameAlgoService.POINTS.VERIFY_ID)
    SaveService.MarkDirty(s)
    State.Bump(s)
    return true
end

function GameEngine.RechargeCard(tierId)
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    local tier = nil
    for _, t in ipairs(Games.RECHARGE_TIERS or {}) do
        if t.id == tierId then tier = t; break end
    end
    if not tier then return false end
    if (s.cash or 0) < tier.cost then
        State.Toast("现金不足 ¥" .. tostring(tier.cost) .. "（无法充卡）")
        return false
    end
    s.cash = s.cash - tier.cost
    State.RecordExpense(s, tier.cost, "card")
    local sqTrust = (s.p1.suwanqing and s.p1.suwanqing.trust) or 18
    local sqBonus = 0
    if sqTrust >= (Npcs.SUWANQING.rechargeBonusTrust or 65) then
        sqBonus = math.max(2, math.floor(tier.total * (Npcs.SUWANQING.rechargeBonusRate or 0.15) + 0.5))
    end
    local gotTotal = tier.total + sqBonus
    s.p1.cardBalance = (s.p1.cardBalance or 0) + gotTotal
    if (s.tutorialStep or 0) == 2 then
        s.tutorialStep = 3
    end
    Audio.Play("wb_cash")
    State.Float(string.format("上网卡 +¥%.0f", gotTotal), "cyan")
    local bonusNote = sqBonus > 0 and string.format("（晚晴加赠¥%d）", sqBonus) or ""
    State.Toast(string.format("充值成功！实付 ¥%d 得卡费 ¥%d%s", tier.cost, gotTotal, bonusNote))
    State.AddLog(s, string.format("前台充上网卡 ¥%d 得 ¥%d%s", tier.cost, gotTotal, bonusNote))
    SaveService.MarkDirty(s, true)
    State.Bump(s)
    return true
end

function GameEngine.FinishOnboardingTalk()
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    s.p1.idVerified = true
    s.tutorialStep = 4
    Audio.Play("wb_click")
    State.Toast("点下方「开机」挑区刷卡上机")
    GameAlgoService.NewUserPoint(GameAlgoService.POINTS.VERIFY_ID)
    State.Bump(s)
    return true
end

function GameEngine.BootPc(seatKey)
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false, "invalid" end
    local p1 = s.p1
    if p1.sleeping then
        State.Toast("正在休息中，睡醒再刷卡开机")
        return false, "sleeping"
    end
    if (p1.strongDaysLeft or 0) > 0 then
        State.Toast("正在强哥工作室打工，期满恢复自由")
        return false, "working"
    end
    if seatKey and Seats.DATA[seatKey] and p1.seat ~= seatKey then
        p1.seat = seatKey
        p1.nightPass = false
        if not Seats.Get(seatKey).dualAllowed and not p1.customRig then p1.dualOpen = false end
    end
    local seat = Seats.Get(p1.seat)
    local free = Needs.GetSeatCostFactor(s) == 0
    if not free and (p1.cardBalance or 0) < 1 and not (p1.nightPass and Clock.IsOvernightWindow(s.minute)) then
        State.Toast("网卡余额不足，点顶部卡余额或回前台充值")
        return false, "no_card"
    end
    if not p1.pcOnline then
        p1.pcOnline = true
        p1.pcSessionMinutes = 0
        p1.pcSessionCost = 0
        p1.hasEverBooted = true
        if p1.customRig or not seat.lagProne then
            p1.hallLagActive = false
            p1.memLoad = 0
        end
        Audio.Play("wb_upgrade")
        State.Float("开机成功!", "cyan")
        State.Toast(free and (seat.name .. " · 免网费") or string.format("刷卡开机：%s · %d号机（¥%d/h，卡内余额 ¥%.1f）",
            seat.name, p1.seatNo or 38, seat.price, p1.cardBalance or 0))
        GameAlgoService.NewUserPoint(GameAlgoService.POINTS.BOOT_PC)
    end
    if (s.tutorialStep or 0) > 0 then
        s.tutorialStep = 0
    end
    if GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
    SaveService.MarkDirty(s)
    State.Bump(s)
    return true
end

function GameEngine.CheckoutPc(reason)
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    local p1 = s.p1
    if not p1.pcOnline then return false end
    ManualPlay.ForceCloseIfActive()
    Work.Stop(s)
    local mins = math.floor(p1.pcSessionMinutes or 0)
    local cost = p1.pcSessionCost or 0
    local h = math.floor(mins / 60)
    local m = mins % 60
    p1.pcOnline = false
    p1.pcSessionMinutes = 0
    p1.pcSessionCost = 0
    p1.nightPass = false
    Audio.Play("wb_click")
    State.Toast(string.format("%s：本次上机 %02d:%02d，累计扣卡 ¥%.1f，卡余 ¥%.1f",
        reason or "已结账下机", h, m, cost, p1.cardBalance or 0))
    SaveService.MarkDirty(s)
    State.Bump(s)
    return true
end

function GameEngine.SwitchSeatDirect(targetKey)
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    if not Seats.DATA[targetKey] then return false end
    local p1 = s.p1
    if p1.seat == targetKey then return true end
    local dstSeat = Seats.Get(targetKey)
    if p1.pcOnline then
        GameEngine.CheckoutPc("切换区域自动下机")
    end
    p1.seat = targetKey
    p1.nightPass = false
    if not dstSeat.dualAllowed and not p1.customRig then p1.dualOpen = false end
    if not dstSeat.lagProne then p1.hallLagActive = false end
    Audio.Play("wb_click")
    State.Toast(string.format("已切换至【%s】（¥%d/h），可点击「刷卡上机」开机", dstSeat.name, dstSeat.price))
    State.Bump(s)
    return true
end

function GameEngine.SetSeat(key)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    if s.p1.seat == key then return false end
    return GameEngine.SwitchSeatDirect(key)
end

function GameEngine.SetWorkMode(key, modeId)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    return Work.SetMode(s, key, modeId)
end

function GameEngine.PracticeWork(key)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local ok = Work.Practice(s, key, GameEngine.AdvanceMinutes)
    checkChapters()
    return ok
end

function GameEngine.StartWork(key, extraOpts)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local ok = Work.Start(s, key, extraOpts)
    if ok and s.tutorialStep == 2 then s.tutorialStep = 3 end
    if ok and GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
    if ok then SaveService.MarkDirty(s) end
    return ok
end

function GameEngine.OpenWorkWindow(key, extraOpts)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local ok = Work.OpenWindow(s, key, extraOpts)
    if ok and s.tutorialStep == 2 then s.tutorialStep = 3 end
    if ok and GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
    if ok then SaveService.MarkDirty(s) end
    return ok
end

function GameEngine.SwitchWorkWindow(idx)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    return Work.SwitchWindow(s, idx)
end

function GameEngine.CloseWorkWindow(idx)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    return Work.CloseWindow(s, idx)
end

function GameEngine.StopAllWork()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    Work.Stop(s)
    return true
end

function GameEngine.CleanDeskTrash()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local p1 = s.p1
    if (p1.deskTrash or 0) <= 0 then
        State.Toast("桌面很干净，吃完泡面饮料后再来清")
        return false
    end
    p1.deskTrash = 0
    p1.deskItems = {}
    Needs.ApplyFx(s, { hy = 8, mo = 4 })
    State.AddDailyStat(s, "deskCleans", 1)
    Audio.Play("wb_eat")
    State.Float("卫生+8 心情+4", "green")
    State.Toast("把吃完的泡面盒和空罐收干净，桌面清爽！")
    State.Bump(s)
    return true
end

function GameEngine.TogglePcBgm()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    s.p1.bgmPlaying = not s.p1.bgmPlaying
    Audio.Play("wb_click")
    State.Toast(s.p1.bgmPlaying and "打开「云音乐播放器」切首轻摇滚，熬夜心情流失-35%！" or "暂停电脑音乐播放器")
    State.Bump(s)
    return true
end

function GameEngine.FixHallLag()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local seat = Seats.Get(s.p1.seat)
    if not seat.lagProne then
        s.p1.memLoad = 0
        s.p1.hallLagActive = false
        State.Toast("高配机稳帧，无需清内存")
        return false
    end
    s.p1.memLoad = 0
    if s.p1.hallLagActive then
        s.p1.hallLagActive = false
        Skills.AddStat(s, "memCleans", 1)
        Needs.ApplyFx(s, { mo = 2 })
        Audio.Play("wb_click")
        State.Toast("内存已清理，效率恢复!")
    else
        Audio.Play("wb_click")
        State.Toast("内存已刷新，运行顺畅")
    end
    State.Bump(s)
    return true
end

function GameEngine.StartSleep(optId)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local ok = Needs.Sleep(s, optId, GameEngine.rng)
    if ok then
        SaveService.MarkDirty(s)
    end
    return ok
end

function GameEngine.RestAndAdvance(optId)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local prevCycle = (s.p1 and s.p1.cycleIndex) or 1
    if not Needs.Sleep(s, optId, GameEngine.rng) then
        return false
    end
    local guard = 0
    while s.p1.sleeping and guard < 40 do
        guard = guard + 1
        GameEngine.AdvanceMinutes(30)
    end
    s.p1.mustRest = false
    State.runtime.pendingRestPrompt = false
    DailyLucky.OnMorning(s, GameEngine.rng)
    if s.p1 and s.p1.hasEverBooted and s.dailyLucky and not s.dailyLucky.scratchClaimed then
        State.runtime.pendingMorningNotice = { day = s.day or 1 }
    end
    Crew.OnNewCycle(s, GameEngine.rng)
    if (s.p1.cycleIndex or 1) == prevCycle then
        s.p1.cycleIndex = prevCycle + 1
        RedPacketGroup.OnEnergyCycleEnd(s)
        Browser.RefreshOffers(s, GameEngine.rng, false, false)
    end
    LiveEvents.RefreshFlips(s, GameEngine.rng, true)
    State.RecordAssetSnapshot(s)
    SaveService.MarkDirty(s, true)
    State.Bump(s)
    return true
end

function GameEngine.IsTimeFlowing(s)
    s = s or GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    local p1 = s.p1
    return (p1.sleeping == true)
        or (#(p1.windows or {}) > 0)
        or (p1.activity ~= nil)
        or ((p1.strongDaysLeft or 0) > 0)
end

function GameEngine.ReplyQqMessage(msgId, choiceIdx)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local p1 = s.p1
    p1.qqReplied = p1.qqReplied or {}
    if p1.qqReplied[msgId] then
        State.Toast("这条企聊消息刚才已经回复过了")
        return false
    end
    local msgObj = nil
    for _, m in ipairs(Npcs.QQ_MESSAGES or {}) do
        if m.id == msgId then msgObj = m; break end
    end
    if not msgObj or not msgObj.replies or not msgObj.replies[choiceIdx] then return false end
    local ch = msgObj.replies[choiceIdx]
    p1.qqReplied[msgId] = choiceIdx

    -- 检查是否全部已读
    local allDone = true
    for _, m in ipairs(Npcs.QQ_MESSAGES or {}) do
        if not p1.qqReplied[m.id] then allDone = false; break end
    end
    p1.qqUnread = not allDone

    local fx = {}
    if ch.mo then fx.mo = ch.mo end
    if ch.fu then fx.fu = ch.fu end
    if ch.gold then fx.gold = ch.gold end
    Needs.ApplyFx(s, fx)
    if ch.trustSq and p1.suwanqing then
        p1.suwanqing.trust = State.Clamp((p1.suwanqing.trust or 18) + ch.trustSq, 0, 100)
    end
    if ch.trustBuddy and p1.buddies and p1.buddies[ch.trustBuddy] then
        p1.buddies[ch.trustBuddy].trust = State.Clamp((p1.buddies[ch.trustBuddy].trust or 10) + 3, 0, 100)
    end
    Audio.Play("wb_click")
    State.Toast(ch.toast or "企聊消息已回复")
    State.Bump(s)
    return true
end

local function scaleTrust(s, delta)
    local d = delta or 0
    if d <= 0 or not s or not s.dailyLucky then return d end
    local mods = DailyLucky.GetModifiers(s)
    local tMul = (mods and mods.trustMul) or 1.0
    if tMul == 1.0 then return d end
    return math.max(1, math.floor(d * tMul + 0.5))
end

local function checkSuWanqingMilestones(s, sq, prevT)
    if not sq then return end
    local curT = sq.trust or 18
    if curT >= (Npcs.SUWANQING.retainTrust or 75) then
        sq.retainUnlocked = true
    end
    if prevT < 35 and curT >= 35 then
        QQBus.PushPatron(s, "suwanqing", "苏晚晴", "「以后熬夜记得找我接免费红枣茶，少喝冰饮。」")
    elseif prevT < 50 and curT >= 50 then
        QQBus.PushPatron(s, "suwanqing", "苏晚晴", "「给你记了熟客VIP，吧台一律9折，别外传~」")
    elseif prevT < 65 and curT >= 65 then
        QQBus.PushPatron(s, "suwanqing", "苏晚晴", "「自己人！以后找我充卡偷偷多送15%网费。」")
    elseif prevT < 75 and curT >= 75 then
        QQBus.PushPatron(s, "suwanqing", "苏晚晴", "「等你盘下网吧当老板，姐留任帮你管前台！」")
    end
end

function GameEngine.InteractSuWanqing(action, customDelta, customFx)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local p1 = s.p1
    p1.suwanqing = p1.suwanqing or {
        trust = 18, chattedDay = 0, giftedDay = 0, teaDay = 0,
        shelfDay = 0, posDay = 0, supperDay = 0,
        dailyActionDay = 0, dailyActions = 0, retainUnlocked = false,
    }
    local sq = p1.suwanqing
    if (sq.dailyActionDay or 0) ~= (s.day or 1) then
        sq.dailyActionDay = s.day or 1
        sq.dailyActions = 0
    end
    local prevT = sq.trust or 18

    if action ~= "tea" and (sq.dailyActions or 0) >= 2 then
        State.Toast("今天已和晚晴互动2次，明天再来吧")
        return false
    end

    if action == "chat" then
        if sq.chattedDay == s.day then
            State.Toast("今天聊过啦，有事喊我拿泡面")
            return false
        end
        local chatNode = (not customDelta) and NpcStories.PickDailyChat(s, "suwanqing") or nil
        local pickedChoice = (chatNode and chatNode.choices and chatNode.choices[1]) or nil
        local rawDelta = customDelta and math.max(1, math.min(3, math.floor(customDelta * 0.5 + 0.5)))
            or (pickedChoice and pickedChoice.trustDelta) or 2
        local delta = scaleTrust(s, rawDelta)
        local fx = customFx or (pickedChoice and pickedChoice.fx) or { mo = 4 }
        if chatNode and chatNode.nodeId and pickedChoice then
            NpcStories.ApplyChoice(s, "suwanqing", chatNode.nodeId, { storyFlag = pickedChoice.storyFlag, flagVal = pickedChoice.flagVal })
        end
        sq.chattedDay = s.day
        sq.dailyActions = (sq.dailyActions or 0) + 1
        sq.trust = State.Clamp(prevT + delta, 0, 100)
        Needs.ApplyFx(s, fx)
        checkSuWanqingMilestones(s, sq, prevT)
        State.AddDailyStat(s, "npcChats", 1)
        Audio.Play("wb_click")
        State.Float("晚晴好感+" .. tostring(delta), "cyan")
        State.Toast(string.format("与苏晚晴吧台闲聊（好感+%d）", delta))
        if GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
        State.Bump(s)
        return true
    elseif action == "gift" then
        if sq.giftedDay == s.day then
            State.Toast("今天已经请晚晴喝过饮品啦，别破费")
            return false
        end
        if s.cash < 12 then
            State.Toast("请晚晴喝热奶茶/烤肠需要 ¥12，现金不足")
            return false
        end
        s.cash = s.cash - 12
        State.RecordExpense(s, 12, "social")
        sq.giftedDay = s.day
        sq.dailyActions = (sq.dailyActions or 0) + 1
        sq.trust = State.Clamp(prevT + 4, 0, 100)
        Needs.ApplyFx(s, { mo = 6 })
        checkSuWanqingMilestones(s, sq, prevT)
        State.AddDailyStat(s, "npcChats", 1)
        State.AddDailyStat(s, "npcTreats", 1)
        Audio.Play("wb_cash")
        State.Float("晚晴好感+4", "amber")
        local unlockNote = (sq.trust >= 75 and " · 已锁定二阶段留任!")
            or (sq.trust >= 65 and " · 充卡加赠15%!")
            or (sq.trust >= 50 and " · 吧台9折!") or ""
        State.Toast("请晚晴喝热杨枝甘露(好感+4)" .. unlockNote)
        if GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
        State.Bump(s)
        return true
    elseif action == "tea" then
        if prevT < (Npcs.SUWANQING.teaTrust or 35) then
            State.Toast("晚晴好感满 35 解锁免费红枣热茶")
            return false
        end
        if sq.teaDay == s.day then
            State.Toast("今天的红枣茶喝过啦，明天再来")
            return false
        end
        sq.teaDay = s.day
        Needs.ApplyFx(s, { en = 12, he = 3, mo = 5 })
        Audio.Play("wb_eat")
        State.Float("热茶 精力+12 健康+3", "green")
        State.Toast("苏晚晴递来红枣枸杞热茶：暖暖胃！")
        State.Bump(s)
        return true
    elseif action == "shelf" then
        if sq.shelfDay == s.day then
            State.Toast("今天吧台货架已经帮晚晴理齐啦")
            return false
        end
        if ((p1.st and p1.st.en) or 0) < 10 then
            State.Toast("精力不足 10，先歇会再搭把手")
            return false
        end
        sq.shelfDay = s.day
        sq.dailyActions = (sq.dailyActions or 0) + 1
        GameEngine.AdvanceMinutes(15)
        Needs.ApplyFx(s, { en = -8, mo = 4 })
        sq.trust = State.Clamp(prevT + 3, 0, 100)
        s.cash = (s.cash or 0) + 18
        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + 18
        State.RecordIncome(s, 18, "other", "理货+¥18")
        checkSuWanqingMilestones(s, sq, prevT)
        Audio.Play("wb_cash")
        State.Float("工钱+¥18 好感+3", "green")
        State.Toast("帮晚晴理好饮料货架：工钱 ¥18，好感+3")
        State.AddLog(s, "帮苏晚晴整理吧台货架，赚¥18")
        if GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
        State.Bump(s)
        return true
    elseif action == "pos" then
        if sq.posDay == s.day then
            State.Toast("今天收银扫码系统已经检修顺滑啦")
            return false
        end
        if ((p1.st and p1.st.en) or 0) < 6 then
            State.Toast("精力不足 6，先歇会再修收银")
            return false
        end
        sq.posDay = s.day
        sq.dailyActions = (sq.dailyActions or 0) + 1
        GameEngine.AdvanceMinutes(15)
        Needs.ApplyFx(s, { en = -6, mo = 5 })
        local skVal = (p1.skill and ((p1.skill.gold or 5) + (p1.skill.boost or 5))) or 10
        local skillBonus = math.min(6, math.floor(skVal / 10))
        local pay = 25 + skillBonus * 2
        local trustAdd = 3
        sq.trust = State.Clamp(prevT + trustAdd, 0, 100)
        s.cash = (s.cash or 0) + pay
        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + pay
        State.RecordIncome(s, pay, "other", "修收银+¥" .. pay)
        checkSuWanqingMilestones(s, sq, prevT)
        Audio.Play("wb_cash")
        State.Float(string.format("修收银+¥%d 好感+%d", pay, trustAdd), "cyan")
        State.Toast(string.format("修好前台收银扫码系统：谢礼 ¥%d，好感+%d", pay, trustAdd))
        State.AddLog(s, string.format("帮苏晚晴修好收银机，谢礼¥%d", pay))
        if GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
        State.Bump(s)
        return true
    elseif action == "supper" then
        if sq.supperDay == s.day then
            State.Toast("今天宵夜已经跟晚晴拼完单啦")
            return false
        end
        if (s.cash or 0) < 28 then
            State.Toast("带热烤串夜宵需要 ¥28，现金不足")
            return false
        end
        s.cash = s.cash - 28
        State.RecordExpense(s, 28, "social")
        sq.supperDay = s.day
        sq.dailyActions = (sq.dailyActions or 0) + 1
        sq.trust = State.Clamp(prevT + 5, 0, 100)
        Needs.ApplyFx(s, { fu = 18, mo = 8, he = 2 })
        checkSuWanqingMilestones(s, sq, prevT)
        State.AddDailyStat(s, "npcChats", 1)
        State.AddDailyStat(s, "npcTreats", 1)
        Audio.Play("wb_eat")
        State.Float("饱腹+18 好感+5", "amber")
        State.Toast("深夜给晚晴捎来热烤串拼盘：好感+5，饱腹+18!")
        State.AddLog(s, "深夜给苏晚晴带热夜宵，关系升温")
        if GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
        State.Bump(s)
        return true
    end
    return false
end

function GameEngine.InteractBuddy(buddyId, action, customDelta, customFx)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local cfg = Npcs.BUDDIES and Npcs.BUDDIES[buddyId]
    if not cfg then return false end
    local p1 = s.p1
    p1.buddies = p1.buddies or {}
    p1.buddies[buddyId] = p1.buddies[buddyId] or { trust = 8, chattedDay = 0, treatedDay = 0, debt = 0 }
    local bd = p1.buddies[buddyId]

    if action == "chat" then
        if bd.chattedDay == s.day then
            State.Toast(cfg.name .. "正在紧盯屏幕打本呢，先别老打扰他啦")
            return false
        end
        local chatNode = (not customDelta) and NpcStories.PickDailyChat(s, buddyId) or nil
        local pickedChoice = (chatNode and chatNode.choices and chatNode.choices[1]) or nil
        local rawDelta = customDelta or (pickedChoice and pickedChoice.trustDelta) or 4
        local delta = scaleTrust(s, rawDelta)
        local fx = customFx or (pickedChoice and pickedChoice.fx) or { mo = 4 }
        if chatNode and chatNode.nodeId and pickedChoice then
            NpcStories.ApplyChoice(s, buddyId, chatNode.nodeId, { storyFlag = pickedChoice.storyFlag, flagVal = pickedChoice.flagVal })
        end
        bd.chattedDay = s.day
        bd.trust = State.Clamp((bd.trust or 5) + delta, 0, 100)
        Needs.ApplyFx(s, fx)
        State.AddDailyStat(s, "npcChats", 1)
        Audio.Play("wb_click")
        State.Float(cfg.name .. "好感+" .. tostring(delta), "cyan")
        if pickedChoice and pickedChoice.reply then
            State.Toast(string.format("%s：%s（好感+%d）", cfg.name, pickedChoice.reply, delta))
        else
            State.Toast(string.format("与%s交流了一波游戏心得（好感+%d）", cfg.name, delta))
        end
        if GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
        State.Bump(s)
        return true
    elseif action == "treat" then
        if bd.treatedDay == s.day then
            State.Toast("今天已经请过" .. cfg.name .. "吃喝啦")
            return false
        end
        local cost = cfg.treatCost or 10
        if s.cash < cost then
            State.Toast(cfg.treatName .. "需要 ¥" .. cost .. "，现金不足")
            return false
        end
        s.cash = s.cash - cost
        State.RecordExpense(s, cost, "social")
        bd.treatedDay = s.day
        local treatGain = scaleTrust(s, 8)
        bd.trust = State.Clamp((bd.trust or 5) + treatGain, 0, 100)
        Needs.ApplyFx(s, cfg.treatBonusFx or { mo = 4 })
        State.AddDailyStat(s, "npcTreats", 1)
        Audio.Play("wb_eat")
        State.Float(cfg.name .. "好感+" .. tostring(treatGain), "amber")
        State.Toast(cfg.treatName .. "，交情更铁了（好感+" .. tostring(treatGain) .. "）")
        if GameEngine.CheckFriendUnlocks then GameEngine.CheckFriendUnlocks(s) end
        State.Bump(s)
        return true
    elseif action == "squad" then
        local reqTrust = cfg.squadMinTrust or 45
        if (bd.trust or 0) < reqTrust then
            State.Toast("与" .. cfg.name .. "好感需达 " .. tostring(reqTrust) .. " 才肯和你组队")
            return false
        end
        p1.activeBuddy = buddyId
        p1.buddySlicesLeft = 6
        p1.buddyBonusEarned = 0
        local trustAdded = false
        if bd.squadDay ~= s.day then
            bd.squadDay = s.day
            bd.trust = State.Clamp((bd.trust or 5) + 2, 0, 100)
            trustAdded = true
        end
        Audio.Play("wb_bigdrop")

        -- 清晰反馈组队对应游戏、持续时长与实时加成状态
        local matchedRunning = false
        for _, w in ipairs(p1.windows or {}) do
            if Npcs.BuddyMatchesGame(buddyId, w.key) then
                matchedRunning = true
                break
            end
        end
        if not matchedRunning and p1.activity and Npcs.BuddyMatchesGame(buddyId, p1.activity) then
            matchedRunning = true
        end
        local pct = math.floor((cfg.squadBonus or 0.22) * 100 + 0.5)
        State.Float(string.format("组队+%d%%!", pct), "green")
        if matchedRunning then
            State.Toast(string.format("已拉上%s组队%s（3小时），当前窗口已生效：%s！",
                cfg.name, cfg.specialtyShort or "", cfg.specialtyLabel or ""))
        else
            State.Toast(string.format("已与%s约定3小时组队！去开%s即可立享：%s",
                cfg.name, cfg.specialtyShort or "", cfg.specialtyLabel or ""))
        end
        State.Bump(s)
        return true
    elseif action == "borrow" then
        if (bd.debt or 0) > 0 then
            if s.cash < bd.debt then
                State.Toast("还清" .. cfg.name .. "的 ¥" .. bd.debt .. " 还差一点现金")
                return false
            end
            s.cash = s.cash - bd.debt
            local paid = bd.debt
            bd.debt = 0
            local trustGain = 0
            if bd.repaidTrustDay ~= s.day then
                bd.repaidTrustDay = s.day
                bd.trust = State.Clamp((bd.trust or 15) + 8, 0, 100)
                trustGain = 8
            end
            Audio.Play("wb_cash")
            State.Float(trustGain > 0 and "还钱 信用+8" or ("还清 ¥" .. paid), "green")
            State.Toast(trustGain > 0
                and ("把借" .. cfg.name .. "的 ¥" .. paid .. " 连本带谢还上了（好感+8）")
                or ("已把借" .. cfg.name .. "的 ¥" .. paid .. " 还清了"))
            State.Bump(s)
            return true
        end
        if (bd.trust or 0) < (cfg.borrowMinTrust or 40) then
            State.Toast("与" .. cfg.name .. "好感需达 " .. tostring(cfg.borrowMinTrust or 40) .. " 才借得动急用钱")
            return false
        end
        local amt = cfg.borrowMax or 120
        bd.debt = amt
        s.cash = s.cash + amt
        Audio.Play("wb_cash")
        State.Float("+¥" .. amt, "amber")
        State.Toast("向" .. cfg.name .. "救急借了 ¥" .. amt .. "（记得手头宽裕后回来还）")
        State.Bump(s)
        return true
    end
    return false
end

function GameEngine.AdvanceMinutes(mins, allowRandomEvents)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    if allowRandomEvents == nil then allowRandomEvents = true end
    for _ = 1, mins do
        s.minute = s.minute + 1
        if not s.p1.sleeping and s.p1.adBuffs and (s.p1.adBuffs.doubleYieldMins or 0) > 0 then
            s.p1.adBuffs.doubleYieldMins = s.p1.adBuffs.doubleYieldMins - 1
            if s.p1.adBuffs.doubleYieldMins <= 0 then
                s.p1.adBuffs.doubleYieldMins = 0
                State.Toast("双倍爆金通道已结束")
            end
        end
        if s.p1.pcOnline and not (s.p1.sleeping and s.p1.sleepKind ~= "seat") then
            s.p1.pcSessionMinutes = (s.p1.pcSessionMinutes or 0) + 1
            if s.p1.activity or (s.p1.windows and #s.p1.windows > 0) then
                State.AddDailyStat(s, "pcMinutes", 1)
            end
        end
        Studio.TickMinute(s, GameEngine.rng)
        if s.minute == 22 * 60 then Regulars.Trial(s, GameEngine.rng) end
        if s.minute % 60 == 0 then
            Collection.CheckStoryMilestones(s)
        end
        if s.minute >= 1440 then
            s.minute = 0
            s.day = s.day + 1
            if s.p1.dailyLedger and (s.p1.dailyLedger.day or 0) ~= s.day then
                State.RolloverDailyLedger(s)
            end
            if s.p1.bankFrozenDays > 0 then s.p1.bankFrozenDays = s.p1.bankFrozenDays - 1 end
            if s.p1.phoneLostDays > 0 then s.p1.phoneLostDays = s.p1.phoneLostDays - 1 end
            if s.p1.banWaveDays > 0 then s.p1.banWaveDays = s.p1.banWaveDays - 1 end
            local abDay = State.EnsureAdBuffs(s)
            if abDay then
                if (abDay.needFreezeDays or 0) > 0 then abDay.needFreezeDays = abDay.needFreezeDays - 1 end
                if (abDay.feijieFavorDays or 0) > 0 then abDay.feijieFavorDays = abDay.feijieFavorDays - 1 end
            end
            if s.p1.privateInvest > 0 then s.p1.privateDays = (s.p1.privateDays or 0) + 1 end
            if s.p1.hasHome and s.day >= (s.p1.rentDueDay or 999) then
                if s.cash >= 600 then
                    s.cash = s.cash - 600
                    State.RecordExpense(s, 600, "invest")
                    s.p1.rentDueDay = s.day + 30
                    State.Toast("扣本月城中村单间房租 ¥600")
                else
                    s.p1.hasHome = false
                    State.Toast("房租到期交不起，单间被房东收回了")
                end
            end
            if s.p1.strongDaysLeft > 0 then
                s.p1.strongDaysLeft = s.p1.strongDaysLeft - 1
                s.cash = s.cash + 120
                State.RecordIncome(s, 120, "other")
                State.Toast("强哥工作室日结保底 +¥120")
            end
            Studio.SettleDaily(s, GameEngine.rng)
            Crew.OnNewDay(s, GameEngine.rng)
            Girlfriend.OnNewDay(s, GameEngine.rng)
            if GameEngine.TickLoanDaily then GameEngine.TickLoanDaily(s) end
            PanDian.OnDayPassed(s, 0, GameEngine.rng)
            PanDian.TickDailyValuation(s, GameEngine.rng)
            Tasks.Ensure(s)
            State.RecordAssetSnapshot(s)
            LeaderboardService.SubmitProgress(s, false)
            SaveService.MarkDirty(s, true)
        end
        if s.minute == 8 * 60 then
            s.p1.nightPass = false
            s.p1.askedNight = false
            Market.RollDailyPrice(s, GameEngine.rng)
            ItemMarket.RollDaily(s)
            Browser.OnNewDay(s, GameEngine.rng)
            DailyLucky.OnMorning(s, GameEngine.rng)
            if s.p1.hasEverBooted then
                State.runtime.pendingMorningNotice = { day = s.day or 1 }
            end
            local hasHotId = IdSniper.OnNewDay(s, GameEngine.rng)
            if hasHotId and s.p1.hasEverBooted then
                State.runtime.pendingSniperNotice = { day = s.day or 1 }
            end
        end
        if s.minute == 10 * 60 or s.minute == 20 * 60 + 30 then
            LifeFriends.TickProactive(s, GameEngine.rng)
        end
        if s.minute == 20 * 60 then
            Market.TickSession(s, "evening")
            ItemMarket.TickSession(s, "evening")
        end
        if s.minute % 360 == 2 * 60 then
            local patched, headline = AuctionFlip.TickSlot(s, GameEngine.rng)
            if patched and s.p1.hasEverBooted then
                State.runtime.pendingAuctionNotice = { headline = headline }
            end
        end
        if s.minute == 21 * 60 + 30 and s.p1.hasEverBooted then
            local okShift = NightShift.CanStart(s)
            local ns = NightShift.Ensure(s)
            if okShift and ns and (ns.remindedDay or 0) ~= (s.day or 1) then
                ns.remindedDay = s.day or 1
                State.runtime.pendingShiftNotice = { pay = NightShift.PreviewPay(s) }
            end
        end
        Market.ProcessDuePayouts(s)
        if GameEngine.TickBoostDispatch then GameEngine.TickBoostDispatch(s) end
        PrivateBoss.TickMinute(s, GameEngine.rng)
        Girlfriend.TickMinute(s, GameEngine.rng)
        Crew.TickMinute(s, GameEngine.rng)
        EsportsApp.TickMinute(s, GameEngine.rng)
        if allowRandomEvents then
            RedPacketGroup.TickMinute(s, GameEngine.rng, State.runtime.viewingRedPacketGroup == true)
            if not ManualPlay.IsActive() and s.p1.pcOnline and not s.p1.sleeping and #(s.p1.windows or {}) > 0 then
                local aw = Work.GetActiveWindow(s)
                if aw then
                    LiveEvents.TickMinute(s, aw.key, GameEngine.rng)
                end
            end
        end
        Work.TickMinute(s)
        if s.minute % 60 == 0 then
            local sqPf = s.p1.patronFriends and s.p1.patronFriends.suwanqing
            local mMin = (s.minute or 0) % 1440
            if sqPf and sqPf.added and (s.p1.sqCareQqDay or 0) ~= (s.day or 1)
                and (((s.p1.st and s.p1.st.en) or 100) < 25 or (mMin >= 120 and mMin <= 300)) then
                s.p1.sqCareQqDay = s.day or 1
                QQBus.PushPatron(s, "suwanqing", "苏晚晴", "「熬黑眼圈了？去接杯热茶或睡会儿，别硬扛！」", {
                    toastShort = "发来熬夜关心消息",
                    sound = true,
                })
            end
        end
        sliceCounter = sliceCounter + 1
        if sliceCounter >= 30 then
            sliceCounter = 0
            Needs.StepSlice(s, GameEngine.rng)
            Work.StepSlice(s, GameEngine.rng, allowRandomEvents)
            SaveService.MarkDirty(s)
        end
    end
    checkChapters()
    State.Bump(s)
end

function GameEngine.BuyItem(item, isStore)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local ok = Needs.BuyItem(s, item, isStore, GameEngine.AdvanceMinutes)
    if ok and s.tutorialStep == 3 then s.tutorialStep = 4 end
    if ok then SaveService.MarkDirty(s) end
    checkChapters()
    return ok
end

function GameEngine.SellGold(channel, currencyKey)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local ok = Market.Sell(s, channel, GameEngine.rng, currencyKey)
    if ok and (s.tutorialStep == 3 or s.tutorialStep == 4) then s.tutorialStep = 5 end
    if ok then SaveService.MarkDirty(s, true) end
    checkChapters()
    return ok
end

-- ---------------------------------------------------------------------------
-- 绿泡泡聊天记录、分进度加好友解锁 & 豹哥应急借还体系
-- ---------------------------------------------------------------------------
function GameEngine.AppendPhoneLog(s, nid, from, text)
    if not s or not s.p1 or not nid or not text then return end
    s.p1.phoneLogs = s.p1.phoneLogs or {}
    local list = s.p1.phoneLogs[nid]
    if not list then
        list = {}
        s.p1.phoneLogs[nid] = list
    end
    list[#list + 1] = { from = from or "npc", text = tostring(text) }
    while #list > 10 do table.remove(list, 1) end
end

local function evalFriendUnlock(s, nid)
    local p1 = s.p1
    if not p1 then return false end
    -- 通用亲密度门槛：任意 NPC 好感达到 25 即可直接发来 企聊 好友申请
    if s.npcs and s.npcs[nid] and (s.npcs[nid].trust or 0) >= (QQBus.FRIEND_TRUST_GATE or 25) then
        return true
    end
    local netAssets = State.TotalAssets(s)
    local grossCash = (s.cash or 0) + (p1.cardBalance or 0)
    local hasOpen = function(k)
        if p1.activity == k then return true end
        for _, w in ipairs(p1.windows or {}) do
            if w.key == k then return true end
        end
        return false
    end

    if nid == "baoge" then
        return ((s.day or 1) >= 3 and grossCash < 60) or (s.day or 1) >= 4
    elseif nid == "bosslady" then
        return (s.day or 1) >= 3 or ((s.day or 1) >= 2 and (hasOpen("companion") or ((p1.skill and p1.skill.companion or 5) >= 10)))
    elseif nid == "haoge" then
        return (p1.companionFans or 0) >= 120
    elseif nid == "feijie" then
        return ((s.day or 1) >= 2 and netAssets >= 220) or (s.day or 1) >= 3 or ((p1.skill and p1.skill.boost or 5) >= 15)
    elseif nid == "kshen" then
        local reds = (p1.dailyLedger and p1.dailyLedger.bigReds) or 0
        return (s.day or 1) >= 3 and (((p1.skill and p1.skill.raid or 5) >= 16) or reds >= 1 or (s.achievements and s.achievements.big_red))
    elseif nid == "laoli" then
        return ((s.day or 1) >= 4 and netAssets >= 450) or (s.day or 1) >= 5
    elseif nid == "laozhao" then
        return ((s.day or 1) >= 6 and netAssets >= 1500) or (s.day or 1) >= 7
    elseif nid == "qiangge" then
        return ((s.day or 1) >= 7 and netAssets >= 2600) or (s.chapter or 0) >= 3
    end
    return false
end

function GameEngine.CheckFriendUnlocks(s)
    s = s or GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 or not s.npcs then return 0 end
    if (s.tutorialStep or 0) > 0 and (s.day or 1) == 1 and not s.p1.hasEverBooted then
        return 0
    end
    local unlockedNow = 0
    local firstName = nil
    for _, nid in ipairs(Npcs.ORDER or {}) do
        local st = s.npcs[nid]
        if st and not st.added and not st.requestPending then
            if evalFriendUnlock(s, nid) then
                st.requestPending = true
                unlockedNow = unlockedNow + 1
                if not firstName then
                    local cfg = Npcs.Get(nid)
                    firstName = cfg and cfg.name or nid
                end
            end
        end
    end
    local pCnt, pName = QQBus.CheckPatronFriendUnlocks(s, Crew, Npcs)
    if pCnt > 0 then
        unlockedNow = unlockedNow + pCnt
        if not firstName then firstName = pName end
    end
    if unlockedNow > 0 then
        Audio.Play("wb_phone")
        State.Toast(string.format("企聊新好友申请：%s", firstName or "新联系人"))
        SaveService.MarkDirty(s)
        State.Bump(s)
    end
    return unlockedNow
end

function GameEngine.AcceptFriend(nid)
    local s = GameEngine.state
    if not s or not s.p1 or not s.npcs or not nid then return false end
    local st = s.npcs[nid]
    if not st then return false end
    if st.added then return true end
    st.added = true
    st.requestPending = false
    st.met = true
    st.unread = false
    local cfg = Npcs.Get(nid)
    GameEngine.AppendPhoneLog(s, nid, "sys", "你已通过好友验证，现在可以开始聊天了")
    local script = Npcs.PHONE_CHATS and Npcs.PHONE_CHATS[nid]
    if script and script.npcLine then
        GameEngine.AppendPhoneLog(s, nid, "npc", "「" .. script.npcLine .. "」")
    end
    Audio.Play("wb_bigdrop")
    State.Toast("已添加【" .. (cfg and cfg.name or nid) .. "】为企聊好友！")
    State.AddLog(s, "企聊通过好友申请：" .. (cfg and cfg.name or nid))
    SaveService.MarkDirty(s)
    State.Bump(s)
    return true
end

function GameEngine.ShakeForNewFriend()
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    if (s.p1.phoneShakeDay or 0) == (s.day or 1) then
        State.Toast("今天已在网吧附近群扩列过一次了，明天再来")
        return false
    end
    s.p1.phoneShakeDay = s.day or 1
    local addedCount = GameEngine.CheckFriendUnlocks(s)
    if addedCount > 0 then
        return true
    end
    if (s.day or 1) >= 2 then
        for _, nid in ipairs(Npcs.ORDER or {}) do
            local st = s.npcs and s.npcs[nid]
            if st and not st.added and not st.requestPending then
                if nid == "baoge" or nid == "bosslady" then
                    st.requestPending = true
                    local cfg = Npcs.Get(nid)
                    Audio.Play("wb_phone")
                    State.Toast(string.format("在网吧群加到【%s】，请通过验证", cfg.name))
                    State.Bump(s)
                    return true
                end
            end
        end
    end
    Needs.ApplyFx(s, { mo = 3 })
    Audio.Play("wb_click")
    State.Toast((s.day or 1) < 2 and "第2天起可扩列结识圈内人" or "逛了一圈企聊群，心情+3")
    State.Bump(s)
    return true
end

GameEngine.LOAN_TIERS = {
    { id = "l500",  face = 500,  receive = 450,  days = 5, rate = 0.12 },
    { id = "l1500", face = 1500, receive = 1350, days = 6, rate = 0.12 },
    { id = "l4000", face = 4000, receive = 3600, days = 7, rate = 0.15 },
}

function GameEngine.BorrowLoan(tierId)
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    local stBaoge = s.npcs and s.npcs.baoge
    if not stBaoge or not stBaoge.added then
        State.Toast("需要先添加豹哥为企聊好友才好开口借钱")
        return false
    end
    local loan = s.p1.loan or { principal = 0, totalOwed = 0, dailyRate = 0.12, dueDay = 0, overdueDays = 0, borrowedCount = 0 }
    s.p1.loan = loan

    local tier = nil
    for _, t in ipairs(GameEngine.LOAN_TIERS) do
        if t.id == tierId then tier = t; break end
    end
    if not tier then return false end
    if (loan.totalOwed or 0) + tier.face > 6000 then
        State.Toast("欠款上限 ¥6,000，先清账再借！")
        return false
    end
    if (loan.overdueDays or 0) > 0 then
        State.Toast("你上一笔周转已到期未结清，请先处理后再申请")
        return false
    end

    loan.principal = (loan.principal or 0) + tier.face
    loan.totalOwed = (loan.totalOwed or 0) + tier.face
    loan.dailyRate = math.max(loan.dailyRate or 0.12, tier.rate)
    loan.dueDay = math.max(loan.dueDay or 0, (s.day or 1) + tier.days)
    loan.borrowedCount = (loan.borrowedCount or 0) + 1

    s.cash = (s.cash or 0) + tier.receive
    State.RecordIncome(s, tier.receive, "loan")
    GameEngine.AppendPhoneLog(s, "baoge", "me", string.format("「豹哥，最近实在周转不开，借 ¥%d 顶几天！」", tier.face))
    GameEngine.AppendPhoneLog(s, "baoge", "npc", string.format("「扣一成服务费后到账 ¥%d！第%d天前结清，按日收服务费。」", tier.receive, loan.dueDay, loan.dailyRate * 100))

    Audio.Play("wb_cash")
    State.Float(string.format("借到 +¥%d（欠¥%d）", tier.receive, loan.totalOwed), "amber")
    State.Toast(string.format("豹哥周转确认：签条 ¥%d，到账现金 ¥%d（按日服务费）", tier.face, tier.receive, loan.dailyRate * 100))
    State.AddLog(s, string.format("向豹哥申请应急周转金 ¥%d（到账 ¥%d，按日服务费）", tier.face, tier.receive, loan.dailyRate * 100))
    SaveService.MarkDirty(s, true)
    State.Bump(s)
    return true
end

function GameEngine.RepayLoan(amount)
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    local loan = s.p1.loan
    if not loan or (loan.totalOwed or 0) <= 0 then
        State.Toast("当前没有任何欠款，一身轻松！")
        return false
    end
    local pay = math.min(loan.totalOwed, math.floor(amount or loan.totalOwed), math.floor(s.cash or 0))
    if pay <= 0 then
        State.Toast("身上现金不够还款，先去搬砖攒钱吧")
        return false
    end

    s.cash = s.cash - pay
    State.RecordExpense(s, pay, "other")
    loan.totalOwed = math.max(0, loan.totalOwed - pay)
    GameEngine.AppendPhoneLog(s, "baoge", "me", string.format("「豹哥，先给你转过去 ¥%d！」", pay))

    if loan.totalOwed <= 0 then
        loan.principal = 0
        loan.dueDay = 0
        loan.overdueDays = 0
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 6)
        if s.npcs and s.npcs.baoge then
            s.npcs.baoge.trust = State.Clamp((s.npcs.baoge.trust or 10) + 6)
        end
        GameEngine.AppendPhoneLog(s, "baoge", "npc", "「收到，账清了！小伙子真讲究，以后手头紧再喊哥。」")
        Audio.Play("wb_bigdrop")
        State.Float("还清周转预支! 心情+6", "green")
        State.Toast(string.format("成功结清豹哥全部欠款 ¥%d，无债一身轻！", pay))
        State.AddLog(s, string.format("还清豹哥周转预支 ¥%d", pay))
    else
        local clearedOverdue = false
        if (loan.overdueDays or 0) > 0 and pay >= math.min(loan.totalOwed + pay, math.max(100, math.floor((loan.totalOwed + pay) * 0.35))) then
            loan.overdueDays = 0
            clearedOverdue = true
        end
        GameEngine.AppendPhoneLog(s, "baoge", "npc", string.format("「¥%d 收到，账上还剩 ¥%d，抓紧搬砖早点结清！」", pay, loan.totalOwed))
        Audio.Play("wb_cash")
        State.Float(string.format("还款 -¥%d", pay), "cyan")
        State.Toast(clearedOverdue
            and string.format("已向豹哥还款 ¥%d（到期状态已解除），剩余 ¥%d", pay, loan.totalOwed)
            or string.format("已向豹哥还款 ¥%d，剩余欠款 ¥%d", pay, loan.totalOwed))
    end
    SaveService.MarkDirty(s, true)
    State.Bump(s)
    return true
end

function GameEngine.GetOrderDispatchProfile(s)
    s = s or GameEngine.state
    local fame = State.GetFame(s)
    local cr = (s and s.p1 and s.p1.crew) or {}
    local membersCnt = #(cr.members or {})
    local bossNetLv = Skills.GetLevel(s, "boss_network")
    local skillCdMul = Skills.OrderCdMul(s)
    local fameCdMul = math.max(0.48, 1.0 - (fame / 100) * 0.42)
    local cdMul = math.max(0.38, fameCdMul * skillCdMul)

    local unlockedSenders = 0
    for _, nid in ipairs({ "feijie", "kshen", "bosslady", "haoge" }) do
        local npc = s and s.npcs and s.npcs[nid]
        if npc and npc.added then unlockedSenders = unlockedSenders + 1 end
    end

    local maxOffers = 1
    if fame >= 70 and (membersCnt >= 1 or unlockedSenders >= 3) then
        maxOffers = 3
    elseif fame >= 35 and (membersCnt >= 1 or unlockedSenders >= 2) then
        maxOffers = 2
    end

    return {
        fame = fame,
        bossNetLv = bossNetLv,
        cdMul = cdMul,
        maxOffers = maxOffers,
        whaleMul = Skills.WhaleWeightMul(s),
    }
end

local DISPATCH_SENDERS = {
    feijie   = "飞姐·代练发单群",
    kshen    = "K神·摸金专线",
    bosslady = "老板娘·VIP点单",
    haoge    = "豪哥·豪横老板单",
}

function GameEngine.RollBoostOrder(s, forceTier, forceGameKey)
    s = s or GameEngine.state
    if not s or not s.p1 then return nil end
    local p1 = s.p1
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    local pool = Games.BOOST_ORDERS or {}
    local fame = State.GetFame(s)
    local profile = GameEngine.GetOrderDispatchProfile(s)

    local cands = {}
    for _, t in ipairs(pool) do
        local gk = t.gameKey or "boost"
        local sk = (p1.skill and p1.skill[gk]) or 5
        local tierOk = (not forceTier) or (t.tier == forceTier)
        local gameOk = (not forceGameKey) or (gk == forceGameKey)
        if tierOk and gameOk then
            if forceTier or forceGameKey then
                cands[#cands + 1] = t
            else
                local dayOk = (t.minDay or 1) <= (s.day or 1)
                local fameOk = fame >= (t.minFame or 0)
                local skillOk = sk >= (t.minSkill or 0)
                local cashOk = (t.tier ~= "gamble" or (s.cash or 0) >= 200)
                if dayOk and fameOk and skillOk and cashOk then
                    cands[#cands + 1] = t
                end
            end
        end
    end
    if #cands == 0 then
        for _, t in ipairs(pool) do
            if ((t.minDay or 1) <= 2) and (t.tier ~= "gamble") then
                cands[#cands + 1] = t
            end
        end
    end
    if #cands == 0 then cands = pool end
    if #cands == 0 then return nil end

    local weights = {}
    local totalW = 0
    for i, t in ipairs(cands) do
        local gk = t.gameKey or "boost"
        local sk = (p1.skill and p1.skill[gk]) or 5
        local w = (t.weight or 10) * (1.0 + math.min(0.85, sk / 60.0))
        if t.tier == "whale" or t.tier == "gamble" then
            w = w * (profile.whaleMul or 1.0)
        end
        if not forceTier and (s.cash or 0) < 90 then
            if t.tier == "normal" then w = w * 2
            elseif t.tier == "gamble" then w = math.max(1, math.floor(w * 0.4)) end
        end
        weights[i] = math.max(1, w)
        totalW = totalW + weights[i]
    end

    local pickVal = GameEngine.rng:Next() * math.max(1, totalW)
    local acc = 0
    local tmpl = cands[1]
    for i, t in ipairs(cands) do
        acc = acc + weights[i]
        if pickVal <= acc then
            tmpl = t
            break
        end
    end

    local gk = tmpl.gameKey or "boost"
    local prefSender = tmpl.senderPref or "feijie"
    local senderId = (s.npcs and s.npcs[prefSender] and s.npcs[prefSender].added) and prefSender or "feijie"
    local senderTrust = (s.npcs and s.npcs[senderId] and s.npcs[senderId].trust) or 10
    local trustMul = 1.0 + math.min(0.12, math.max(0, senderTrust - 10) * 0.0015)

    local tier = tmpl.tier or "normal"
    local vMin = tmpl.volMin or 0.9
    local vMax = tmpl.volMax or 1.15
    local priceMul = vMin + GameEngine.rng:Next() * (vMax - vMin)
    local nightMul = Clock.IsNight(s.minute) and 1.08 or 1.0
    local boomVal = Market.GetGameBoom(s, gk)
    local boomMul = 0.72 + (boomVal or 1.0) * 0.28
    local famePayMul = 1.0 + math.min(0.25, fame * 0.0025)
    local reward = math.floor((tmpl.baseReward or tmpl.reward or 68) * priceMul * nightMul * trustMul * boomMul * famePayMul + 0.5)
    if tier == "whale" or tier == "gamble" then
        reward = math.floor(reward * Skills.BossOrderMul(s) + 0.5)
    end
    if gk == "boost" and p1.phoneBuffs and p1.phoneBuffs.feijieBoostOrder then
        reward = math.floor(reward * 1.30 + 0.5)
        p1.phoneBuffs.feijieBoostOrder = false
    end

    local baseDep = tmpl.baseDeposit or tmpl.deposit or 35
    local deposit = (tier == "gamble")
        and math.floor(baseDep * (0.95 + 0.15 * priceMul) + 0.5)
        or baseDep

    local priceNote
    if tier == "whale" then
        priceNote = string.format("大老板+%d%%", math.floor((priceMul - 1) * 100 + 0.5))
    elseif tier == "gamble" then
        priceNote = "高价包赔"
    else
        local pct = math.floor((priceMul - 1) * 100 + 0.5)
        if priceMul >= 1.08 then
            priceNote = string.format("溢价+%d%%", pct)
        elseif priceMul <= 0.93 then
            priceNote = string.format("压价%d%%", pct)
        else
            priceNote = "平价"
        end
    end

    local tierTag = (tier == "gamble") and "高价包赔单"
        or (tier == "whale" and "大老板单" or "限时急单")

    local gCfg = Games.Get(gk)
    local bd = p1.boostDispatch or {}
    local nextUid = (bd.seq or 0) + 1
    local ord = {
        uid = nextUid,
        id = tmpl.id,
        gameKey = gk,
        gameShort = (gCfg and gCfg.short) or gk,
        title = tmpl.title,
        tier = tier,
        tierTag = tierTag,
        cold = (tmpl.cold == true),
        senderId = senderId,
        senderName = DISPATCH_SENDERS[senderId] or "飞姐·代练发单群",
        priceMul = priceMul,
        priceNote = priceNote,
        deposit = deposit,
        reward = reward,
        baseWinRate = tmpl.baseWinRate or 0.78,
        winPct = math.floor(Work.CalcOrderWinRate(s, { gameKey = gk, tier = tier, baseWinRate = tmpl.baseWinRate or 0.78 }, false) * 100 + 0.5),
        duration = tmpl.duration or ((tmpl.slices or 2) * 30),
        slices = tmpl.slices or math.max(1, math.floor(((tmpl.duration or 60) + 29) / 30)),
        expireMin = tmpl.expireMin or 35,
        expiresAt = absMin + (tmpl.expireMin or 35),
    }
    return OrderGroup.ClassifyOrder(s, ord, GameEngine.rng)
end

local function installBoostOrder(s, ord)
    if not s or not s.p1 or not ord then return nil end
    local p1 = s.p1
    p1.boostDispatch = p1.boostDispatch or {
        active = nil,
        offers = {},
        drySpell = false,
        nextSpawnAt = (s.day or 1) * 1440 + (s.minute or 0) + 40,
        seq = 0,
    }
    local bd = p1.boostDispatch
    bd.offers = bd.offers or {}
    bd.seq = math.max((bd.seq or 0) + 1, ord.uid or 1)
    ord.uid = bd.seq
    ord.gameKey = ord.gameKey or "boost"
    if not ord.gameShort then
        local gCfg = Games.Get(ord.gameKey)
        ord.gameShort = (gCfg and gCfg.short) or ord.gameKey
    end
    ord.senderId = ord.senderId or "feijie"
    ord.senderName = ord.senderName or (DISPATCH_SENDERS[ord.senderId] or "飞姐·代练发单群")
    bd.offers[#bd.offers + 1] = ord
    bd.active = bd.offers[1]
    bd.drySpell = false

    local sid = ord.senderId
    if s.npcs and s.npcs[sid] then
        s.npcs[sid].added = true
        s.npcs[sid].requestPending = false
        s.npcs[sid].met = true
    end

    local abFav = State.EnsureAdBuffs(s)
    local hasFavor = abFav and (abFav.feijieFavorDays or 0) > 0
    if hasFavor then
        if ord.tier == "normal" and GameEngine.rng and GameEngine.rng:Next() < 0.60 then
            ord.tier = "whale"
            ord.tierTag = "大老板单"
            ord.priceNote = "飞姐严选"
            ord.reward = math.floor((ord.reward or 68) * 1.25 + 0.5)
        end
    end

    local winPct = math.floor(Work.CalcOrderWinRate(s, ord, false) * 100 + 0.5)
    ord.winPct = winPct
    local gameLabel = ord.gameShort or "农药"
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    local isPrivateFavor = hasFavor and (ord.tier == "whale" or ord.tier == "gamble" or (ord.reward or 0) >= 85)
    if isPrivateFavor then
        ord.senderId = "feijie"
        ord.senderName = DISPATCH_SENDERS.feijie or "飞姐·代练发单群"
        ord.privateToPlayer = true
        ord.privateReleaseAt = absMin + 25
        ord.expiresAt = math.max(ord.expiresAt or 0, absMin + 55)
        if s.npcs and s.npcs.feijie then
            s.npcs.feijie.added = true
            s.npcs.feijie.requestPending = false
            s.npcs.feijie.unread = true
        end
        GameEngine.AppendPhoneLog(s, "feijie", "npc",
            string.format("【青睐私发】%s 押¥%d 赚¥%d（成单率%d%%），先给你留着！",
                ord.title or "大单", ord.deposit or 30, ord.reward or 88, winPct))
        State.runtime.pendingFeijiePrivNotice = {
            uid = ord.uid,
            title = ord.title or "私发肥单",
            reward = ord.reward or 88,
            deposit = ord.deposit or 30,
            gameShort = gameLabel,
        }
    else
        if ord.tier == "gamble" then
            GameEngine.AppendPhoneLog(s, sid, "npc",
                string.format("【%s·包赔硬单】%s！押¥%d(成退败赔) 完单赚¥%d（成单率%d%%），%d分内接！",
                    gameLabel, ord.title, ord.deposit, ord.reward, winPct, ord.expireMin))
        elseif ord.tier == "whale" then
            GameEngine.AppendPhoneLog(s, sid, "npc",
                string.format("【%s·大老板单】%s（%s）！押¥%d(成退败赔) 赚¥%d（成单率%d%%），%d分内抢！",
                    gameLabel, ord.title, ord.priceNote or "大老板", ord.deposit, ord.reward, winPct, ord.expireMin))
        else
            GameEngine.AppendPhoneLog(s, sid, "npc",
                string.format("【%s·限时急单】%s（%s）押¥%d(成退败赔) 赚¥%d（成单率%d%%），%d分内抢！",
                    gameLabel, ord.title, ord.priceNote or "平价", ord.deposit, ord.reward, winPct, ord.expireMin))
        end
        OrderGroup.OnOrderPosted(s, ord, GameEngine.rng)
    end
    Audio.Play("wb_phone")
    State.Bump(s)
    return ord
end

function GameEngine.PassFeijiePrivateOrder(ordUid)
    local s = GameEngine.state
    if not s or not s.p1 or not s.p1.boostDispatch then return false end
    local offers = s.p1.boostDispatch.offers or {}
    local target = nil
    for _, o in ipairs(offers) do
        if o.privateToPlayer and (not ordUid or o.uid == ordUid) then
            target = o
            break
        end
    end
    if not target then return false end
    target.privateToPlayer = false
    OrderGroup.OnOrderPosted(s, target, GameEngine.rng)
    GameEngine.AppendPhoneLog(s, "feijie", "me", "「飞姐，这单我暂时接不了，你转群吧。」")
    GameEngine.AppendPhoneLog(s, "feijie", "npc", "「行，我这就发去派单群！」")
    local hasMorePriv = false
    for _, o in ipairs(offers) do
        if o.privateToPlayer then hasMorePriv = true; break end
    end
    if (not hasMorePriv) and s.npcs and s.npcs.feijie then
        s.npcs.feijie.unread = false
    end
    Audio.Play("wb_click")
    State.Toast("已告知飞姐将此单转派单群")
    State.Bump(s)
    return true
end

function GameEngine.ActivateNeedFreezeAd()
    local s = GameEngine.state
    if not s or not s.p1 then return false end
    local ab = State.EnsureAdBuffs(s)
    ab.needFreezeDays = 5
    SaveService.MarkDirty(s)
    State.Bump(s)
    Audio.Play("wb_upgrade")
    State.Float("5天不掉饱腹/心情/卫生", "amber")
    State.Toast("广告奖励：连续5天不掉饱腹/心情/卫生")
    return true
end

function GameEngine.ClaimDailySummaryAdBonus(snapDay, snapIncome)
    local s = GameEngine.state
    if not s or not s.p1 then return { ok = false, reason = "状态异常" } end
    local ab = State.EnsureAdBuffs(s)
    local dNum = tonumber(snapDay) or (s.day or 1)
    if (ab.dailyBonusClaimedDay or 0) == dNum then
        return { ok = false, reason = "今日加班费已领过" }
    end
    local pct = 50
    local baseInc = tonumber(snapIncome)
    if baseInc == nil then
        local dl = (s.p1.dailyLedger and (s.p1.dailyLedger.day == dNum)) and s.p1.dailyLedger or s.p1.lastDailySummary
        baseInc = (dl and dl.income) or 0
    end
    local bonus = math.max(15, math.floor(math.max(0, baseInc) * pct / 100 + 0.5))
    ab.dailyBonusClaimedDay = dNum
    ab.dailyBonusLastAmt = bonus
    ab.dailyBonusLastPct = pct
    s.cash = (s.cash or 0) + bonus
    State.RecordIncome(s, bonus, "other", "今日加班费")
    SaveService.MarkDirty(s)
    State.Bump(s)
    Audio.Play("wb_bigdrop")
    State.Toast(string.format("已领第%d天加班费（50%% · +¥%d）！", dNum, bonus))
    return { ok = true, amount = bonus, pct = pct, day = dNum }
end

function GameEngine.ActivateFeijieFavorAd()
    local s = GameEngine.state
    if not s or not s.p1 then return false end
    local ab = State.EnsureAdBuffs(s)
    ab.feijieFavorDays = 5
    if s.npcs and s.npcs.feijie then
        s.npcs.feijie.added = true
        s.npcs.feijie.requestPending = false
        GameEngine.AppendPhoneLog(s, "feijie", "me", "「飞姐，今后好单先想着点我呗！」")
        GameEngine.AppendPhoneLog(s, "feijie", "npc", "「没问题！这5天好单都先私发给你！」")
    end
    SaveService.MarkDirty(s)
    State.Bump(s)
    Audio.Play("wb_bigdrop")
    State.Float("飞姐青睐 · 5天先发", "amber")
    State.Toast("飞姐青睐已生效：5天内好单先私发给你")
    return true
end

function GameEngine.SpawnBoostOrder(forceTier, forceGameKey)
    local s = GameEngine.state
    if not s or not s.p1 then return nil end
    local ord = GameEngine.RollBoostOrder(s, forceTier, forceGameKey)
    return installBoostOrder(s, ord)
end

function GameEngine.TickBoostDispatch(s)
    s = s or GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return end
    local p1 = s.p1
    if not p1.hasEverBooted then return end
    p1.boostDispatch = p1.boostDispatch or {
        active = nil,
        offers = {},
        drySpell = false,
        nextSpawnAt = 2 * 1440 + 10 * 60,
        seq = 0,
    }
    local bd = p1.boostDispatch
    bd.offers = bd.offers or {}
    if bd.active and #bd.offers == 0 then
        bd.offers[1] = bd.active
    end
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)

    -- 飞姐私发保留期到期自动转派单群
    for _, o in ipairs(bd.offers) do
        if o.privateToPlayer and absMin >= (o.privateReleaseAt or 0) then
            o.privateToPlayer = false
            GameEngine.AppendPhoneLog(s, "feijie", "npc", "「你先忙，这单我转派单群啦！」")
            OrderGroup.OnOrderPosted(s, o, GameEngine.rng)
        end
    end

    -- 先结算同行抢单节点，再清理超时流单
    if OrderGroup.TickMinute(s, GameEngine.rng) then
        if #bd.offers == 0 then
            local prof = GameEngine.GetOrderDispatchProfile(s)
            local baseDelay = 160 + GameEngine.rng:Int(0, 150)
            local dry = GameEngine.rng:Next() < 0.25
            bd.drySpell = dry
            if dry then baseDelay = baseDelay + 120 + GameEngine.rng:Int(0, 120) end
            bd.nextSpawnAt = absMin + math.max(90, math.floor(baseDelay * prof.cdMul + 0.5))
        end
    end

    -- 清理逐条过期派单（真实体现抢单时限，不囤积）
    local removedAny = false
    for i = #bd.offers, 1, -1 do
        local o = bd.offers[i]
        if absMin >= (o.expiresAt or 0) then
            local lostTitle = o.title or "限时急单"
            local sid = o.senderId or "feijie"
            table.remove(bd.offers, i)
            removedAny = true
            GameEngine.AppendPhoneLog(s, sid, "sys", "派单【" .. lostTitle .. "】无人接单已流单")
            OrderGroup.OnOrderExpired(s, o)
        end
    end
    if removedAny then
        bd.active = bd.offers[1]
        for _, sid in ipairs({ "feijie", "kshen", "bosslady", "haoge" }) do
            if s.npcs and s.npcs[sid] then
                local still = false
                for _, o in ipairs(bd.offers) do
                    if (o.senderId or "feijie") == sid then still = true; break end
                end
                if not still then s.npcs[sid].unread = false end
            end
        end
        if #bd.offers == 0 then
            local prof = GameEngine.GetOrderDispatchProfile(s)
            local baseDelay = 160 + GameEngine.rng:Int(0, 150)
            local dry = GameEngine.rng:Next() < 0.25
            bd.drySpell = dry
            if dry then baseDelay = baseDelay + 120 + GameEngine.rng:Int(0, 120) end
            bd.nextSpawnAt = absMin + math.max(90, math.floor(baseDelay * prof.cdMul + 0.5))
        end
        State.Bump(s)
    end

    if (s.day or 1) < 2 then return end
    if (s.day or 1) == 2 and State.TotalAssets(s) < 150 then return end
    local prof = GameEngine.GetOrderDispatchProfile(s)
    if #bd.offers >= (prof.maxOffers or 1) then return end

    if absMin >= (bd.nextSpawnAt or 0) then
        local ord = GameEngine.RollBoostOrder(s)
        installBoostOrder(s, ord)
        local baseDelay = 180 + GameEngine.rng:Int(0, 160)
        local dry = GameEngine.rng:Next() < 0.25
        bd.drySpell = dry
        if dry then baseDelay = baseDelay + 120 + GameEngine.rng:Int(0, 120) end
        bd.nextSpawnAt = absMin + math.max(90, math.floor(baseDelay * prof.cdMul + 0.5))
    end
end

function GameEngine.AcceptBoostOrder(forceInterrupt, offerUid)
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    local ok = false
    if offerUid ~= nil then
        ok = Crew.ClaimQQOrder(s, offerUid)
    elseif forceInterrupt then
        ok = Work.ForceAcceptBoostOrder(s)
    else
        ok = Work.OpenWindow(s, "boost")
    end
    if ok then
        SaveService.MarkDirty(s)
    end
    return ok
end

function GameEngine.TickLoanDaily(s)
    if not s or not s.p1 or not s.p1.loan then return end
    local loan = s.p1.loan
    if (loan.totalOwed or 0) <= 0 then return end
    local rate = loan.dailyRate or 0.12
    local interest = math.max(5, math.ceil(loan.totalOwed * rate))
    loan.totalOwed = loan.totalOwed + interest

    if (s.day or 1) > (loan.dueDay or 999) then
        loan.overdueDays = (loan.overdueDays or 0) + 1
        local penalty = math.ceil(loan.totalOwed * 0.05)
        loan.totalOwed = loan.totalOwed + penalty
        local seize = 0
        if (s.cash or 0) >= 30 then
            seize = math.min(loan.totalOwed, math.floor(s.cash * 0.35))
            s.cash = s.cash - seize
            loan.totalOwed = math.max(0, loan.totalOwed - seize)
            State.RecordExpense(s, seize, "other")
        end
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 12)
        s.p1.st.he = State.Clamp((s.p1.st.he or 80) - 4)
        if s.npcs and s.npcs.baoge then s.npcs.baoge.unread = true end
        if loan.totalOwed <= 0 then
            loan.totalOwed = 0
            loan.principal = 0
            loan.overdueDays = 0
            loan.dueDay = 0
            GameEngine.AppendPhoneLog(s, "baoge", "npc", string.format("「自动扣款 ¥%d 把账平了，下次准时点！」", seize))
            State.AddLog(s, string.format("周转预支自动扣款 ¥%d 后结清", seize))
            State.Toast(string.format("豹哥自动扣款 ¥%d，欠款已全部结清", seize))
        else
            GameEngine.AppendPhoneLog(s, "baoge", "npc", string.format("「已有%d天未结清，已自动扣款 ¥%d，待还 ¥%d，请尽快结清」", loan.overdueDays, seize, loan.totalOwed))
            State.AddLog(s, string.format("周转预支到期未结第%d天！已扣款¥%d，待还¥%d", loan.overdueDays, seize, loan.totalOwed))
            State.Toast(string.format("豹哥到期提醒：已自动扣款 ¥%d，待还 ¥%d", seize, loan.totalOwed))
        end
    else
        if ((loan.dueDay or 999) - (s.day or 1)) <= 1 and s.npcs and s.npcs.baoge then
            s.npcs.baoge.unread = true
        end
        GameEngine.AppendPhoneLog(s, "baoge", "npc", string.format("「今日服务费 +¥%d，当前欠款合计 ¥%d（第%d天到期）」。", interest, loan.totalOwed, loan.dueDay))
    end
end

function GameEngine.AnswerNight(yes)
    local s = GameEngine.state
    if not s then return end
    local seat = Seats.Get(s.p1.seat)
    if yes then
        local cost = Needs.GetNightCost(s, seat)
        local cardBal = s.p1.cardBalance or 0
        local cash = s.cash or 0
        if cardBal >= cost then
            s.p1.cardBalance = cardBal - cost
            State.RecordCardSpent(s, cost)
            s.p1.pcSessionCost = (s.p1.pcSessionCost or 0) + cost
            s.p1.nightPass = true
            Audio.Play("wb_click")
            State.Toast("刷卡包夜 ¥" .. cost .. "（至08:00 免时费）")
        elseif cash >= cost then
            s.cash = cash - cost
            State.RecordExpense(s, cost, "card")
            s.p1.pcSessionCost = (s.p1.pcSessionCost or 0) + cost
            s.p1.nightPass = true
            Audio.Play("wb_click")
            State.Toast("现金包夜 ¥" .. cost .. "（至08:00 免时费）")
        else
            State.Toast("余额不足 ¥" .. cost .. " · 稍后去前台补办")
        end
    else
        State.Toast("可在「前台 → 充卡包夜」补办")
    end
    s.p1.askedNight = true
    State.runtime.pendingNightAsk = false
    SaveService.MarkDirty(s)
    State.Bump(s)
end

function GameEngine.BuyCafeShares(pct)
    local s = GameEngine.state
    if not s then return false end
    local ok, info = PanDian.BuyShares(s, pct)
    if ok then
        if info and info.enteredPhase2 then
            LeaderboardService.SubmitProgress(s, true)
            if onPhaseChangedCb then onPhaseChangedCb(s) end
            SaveService.SaveLocal(s)
        else
            if info and (info.sharePct or 0) >= 100 then
                LeaderboardService.SubmitProgress(s, true)
            end
            SaveService.MarkDirty(s, true)
        end
    end
    return ok, info
end

function GameEngine.CompletePanDian(mode)
    local s = GameEngine.state
    if not s then return false end
    local ok, info = PanDian.CompleteTransfer(s, mode)
    if ok then
        if info and info.enteredPhase2 then
            LeaderboardService.SubmitProgress(s, true)
            if onPhaseChangedCb then onPhaseChangedCb(s) end
            SaveService.SaveLocal(s)
        else
            SaveService.MarkDirty(s, true)
        end
    end
    return ok, info
end

function GameEngine.RedeemCode(rawCode)
    local s = GameEngine.state
    if not s then
        return false, "请先进入游戏后再兑换"
    end
    local cfg, key = RedeemCodes.Find(rawCode)
    if not cfg then
        return false, "兑换码无效或已过期"
    end
    s.redeemedCodes = s.redeemedCodes or {}
    if not cfg.repeatable and s.redeemedCodes[key] then
        return false, "该兑换码已领取过"
    end
    if not cfg.repeatable then
        s.redeemedCodes[key] = true
    end
    if cfg.cash then
        -- 兑换码属于平台给老板个人的礼包，不属于网吧营收，始终入个人钱包。
        s.cash = s.cash + cfg.cash
        if s.phase == 1 then State.RecordIncome(s, cfg.cash, "other") end
    end
    if cfg.gold and s.p1 then Market.AddCurrency(s, "gold", cfg.gold) end
    if cfg.st and s.phase == 1 then Needs.ApplyFx(s, cfg.st) end
    if cfg.reputation and s.phase == 2 then
        s.p2.reputation = math.min(5.0, s.p2.reputation + cfg.reputation)
    end
    SaveService.SaveLocal(s)
    State.Bump(s)
    Audio.Play("wb_bigdrop")
    return true, cfg.title .. "：" .. cfg.desc
end

-- ---------------------------------------------------------------------------
-- 帧循环推进 (dt 已钳制 <= 0.05)
-- ---------------------------------------------------------------------------
function GameEngine.CalcPassiveHourlyRate(s, includeStudio)
    if not s then return 0 end
    if includeStudio == nil then includeStudio = true end
    if s.phase == 2 then
        return math.max(0, State.EstimateP2DailyNet(s) / 24.0)
    end
    local studioRate = 0
    if includeStudio and s.studio and s.studio.unlocked then
        studioRate = Studio.CalcHourlyRate(s)
    end
    local crewRate = 0
    local crewMembers = (s.p1 and s.p1.crew and s.p1.crew.members) or {}
    local assignedMap = {}
    for _, id in ipairs((s.studio and s.studio.assignedIds) or {}) do
        assignedMap[id] = true
    end
    for _, m in ipairs(crewMembers) do
        if m and not m.strike and not m.activeOrder and not assignedMap[m.id] then
            crewRate = crewRate + 10.0 + math.max(0, ((m.tech or 75) - 70) * 0.4)
        end
    end
    return studioRate + crewRate
end

function GameEngine.TickRealTimeIdlePool(s, dt)
    if not s or s.phase ~= 1 or not s.p1 then return 0 end
    -- 工作室小时收入由 Studio.TickHour 进 vaultCash，实时挂机池仅计算未进工作室的小弟收益，避免重复发钱
    local rate = GameEngine.CalcPassiveHourlyRate(s, false)
    if rate <= 0 then return 0 end
    local cdt = math.max(0, tonumber(dt) or 0)
    if cdt <= 0 then return 0 end
    local cap = math.max(0, rate * 8.0)
    local cur = s.p1.idlePool or 0
    if cur >= cap then return 0 end
    local gain = (rate / 3600.0) * cdt
    local nextPool = math.min(cap, cur + gain)
    local added = nextPool - cur
    s.p1.idlePool = nextPool
    if math.floor(nextPool) > math.floor(cur) then
        State.Bump(s)
    end
    return added
end

function GameEngine.CollectIdlePool(s)
    s = s or GameEngine.state
    if not s or not s.p1 then return false, 0 end
    local poolAmt = math.floor((s.p1.idlePool or 0) + 0.5)
    local studioAmt = 0
    if s.studio and s.studio.unlocked and (s.studio.vaultCash or 0) >= 1 then
        studioAmt = math.floor(s.studio.vaultCash + 0.5)
        s.studio.vaultCash = 0
        s.studio.vaultHours = 0
        s.studio.totalEarned = (s.studio.totalEarned or 0) + studioAmt
    end
    local total = poolAmt + studioAmt
    if total <= 0 then
        State.Toast("挂机待收池空空如也，小弟正在继续攒账中")
        return false, 0
    end
    s.p1.idlePool = 0
    s.cash = (s.cash or 0) + total
    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + total
    State.RecordIncome(s, total, "studio", "一键收账+¥" .. total)
    Audio.Play("wb_bigdrop")
    State.Float("一键收账 +¥" .. total, "gold")
    State.Toast(string.format("结清小弟与包厢挂机收益 +¥%d！", total))
    State.AddLog(s, string.format("一键收账领回挂机收益 ¥%d", total))
    SaveService.MarkDirty(s)
    State.Bump(s)
    return true, total
end

function GameEngine.ComputeOfflineEarnings(s, nowUnixSec)
    if not s then return nil end
    local lastTs = tonumber(s.lastSavedAt) or 0
    local nowTs = tonumber(nowUnixSec) or 0
    if lastTs <= 0 or nowTs <= lastTs then return nil end
    local elapsed = nowTs - lastTs
    if elapsed < 300 then return nil end
    local cappedSec = math.min(8 * 3600, elapsed)
    local hours = cappedSec / 3600.0
    local hourlyRate = GameEngine.CalcPassiveHourlyRate(s)
    local amt = math.floor(hourlyRate * hours * 0.50 + 0.5)
    if amt <= 0 then return nil end
    local rep = {
        seconds = cappedSec,
        hours = hours,
        amount = amt,
        note = string.format("离店 %.1f 小时（按50%%效率结算）", hours),
    }
    State.runtime.pendingOfflineReport = rep
    return rep
end

function GameEngine.ClaimOfflineReport()
    local s = GameEngine.state
    local rep = State.runtime.pendingOfflineReport
    State.runtime.pendingOfflineReport = nil
    if not s or not rep or (rep.amount or 0) <= 0 then return 0 end
    local amt = math.floor(rep.amount)
    if s.phase == 2 then
        State.AddCompanyCash(s, amt)
        if s.p2 and s.p2.daily then
            s.p2.daily.revOther = (s.p2.daily.revOther or 0) + amt
        end
        if s.p2 then s.p2.totalRevP2 = (s.p2.totalRevP2 or 0) + amt end
    else
        s.cash = (s.cash or 0) + amt
        if s.p1 then
            s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + amt
            State.RecordIncome(s, amt, "studio", "离线收益+¥" .. amt)
        end
    end
    Audio.Play("wb_bigdrop")
    State.Float("离线收益 +¥" .. amt, "gold")
    State.Toast(string.format("收下离线挂机收益 +¥%d", amt))
    SaveService.MarkDirty(s)
    State.Bump(s)
    return amt
end

function GameEngine.Update(dt, isModalOpen, allowRandomEvents)
    local cdt = math.min(math.max(dt or 0, 0), 0.05)
    if allowRandomEvents == nil then allowRandomEvents = true end
    Audio.Update(cdt)

    local s = GameEngine.state
    local canAutoSave = (GameEngine.mode == "playing") and s and (not s.paused) and (not s.ended)
    SaveService.Update(cdt, s, canAutoSave)

    -- 瞬态飘字 / Toast / 章节横幅计时
    local rt = State.runtime
    for i = #rt.floats, 1, -1 do
        rt.floats[i].t = rt.floats[i].t + cdt
        if rt.floats[i].t > 1.4 then table.remove(rt.floats, i) end
    end
    if rt.toast.t > 0 then rt.toast.t = math.max(0, rt.toast.t - cdt) end
    if rt.chapterBanner then
        rt.chapterBanner.t = rt.chapterBanner.t - cdt
        if rt.chapterBanner.t <= 0 then rt.chapterBanner = nil end
    end

    if GameEngine.mode ~= "playing" or not s or s.paused or s.ended or isModalOpen or rt.activeEvent then
        return nil
    end

    if s.phase == 1 then
        if rt.pendingOrderResult then
            return "order_result"
        end
        if rt.pendingRestPrompt and not s.p1.sleeping then
            return "must_rest"
        end
        if rt.pendingNightAsk then
            local inShift0 = s.p1.nightShift and s.p1.nightShift.active ~= nil
            if s.p1.pcOnline and not s.p1.sleeping and not s.p1.nightPass and not inShift0 and Needs.GetSeatCostFactor(s) > 0 then
                return "ask_night"
            end
            rt.pendingNightAsk = false
        end
        if rt.pendingLowHungerAlert and not s.p1.sleeping then
            return "low_hunger"
        end
        if allowRandomEvents and rt.pendingLiveEvent then
            return "live_event"
        end
        if allowRandomEvents and rt.pendingDeskAlert then
            return "desk_alert"
        end
        if not GameEngine.IsTimeFlowing(s) then
            return nil
        end
        GameEngine.TickRealTimeIdlePool(s, cdt)
        local speed = s.p1.sleeping and 60 or ((2.0 / Needs.PACE_DURABILITY) * (s.speedMul or 1))
        clockAccum = clockAccum + cdt * speed
        while clockAccum >= 1 do
            clockAccum = clockAccum - 1
            local prevMin = s.minute
            GameEngine.AdvanceMinutes(1, allowRandomEvents)
            if rt.pendingOrderResult then
                return "order_result"
            end
            if rt.pendingRestPrompt and not s.p1.sleeping then
                return "must_rest"
            end
            if rt.pendingLowHungerAlert and not s.p1.sleeping then
                return "low_hunger"
            end
            if allowRandomEvents and rt.pendingLiveEvent then
                return "live_event"
            end
            if allowRandomEvents and rt.pendingDeskAlert then
                return "desk_alert"
            end
            -- 23点问包夜（放宽至23:00~01:00首次触发窗口并队列兜底，防止2倍速跳分或看屏弹窗吞掉）
            local inShift = s.p1.nightShift and s.p1.nightShift.active ~= nil
            local inAskWindow = ((s.minute or 0) >= 23 * 60) or ((s.minute or 0) < 60)
            if inAskWindow and not s.p1.askedNight and s.p1.pcOnline and not s.p1.sleeping and not s.p1.nightPass and not inShift and Needs.GetSeatCostFactor(s) > 0 then
                s.p1.askedNight = true
                rt.pendingNightAsk = true
                return "ask_night"
            end
            -- 一阶段每日总结弹窗（零点后醒来或零点时主动汇总昨日收入与支出）
            if s.p1.pendingDailySummary and not s.p1.sleeping then
                s.p1.pendingDailySummary = false
                return "p1_daily_summary"
            end
            -- 前期开局完成苏晚晴引导+首次开机且满第2天后再抽随机事件，绝不在刚进游戏弹莫名其妙事件
            if allowRandomEvents and s.day >= 2 and (s.tutorialStep or 0) == 0 and s.p1.hasEverBooted and s.minute % 180 == 30 and not s.p1.sleeping then
                if GameEngine.rng:Next() < 0.24 then
                    if tryTriggerRandomEvent() then break end
                end
            end
        end
    else
        local p2 = s.p2
        if p2.stage == "running" then
            -- 二阶段气泡存活期倒数
            local bs = p2.daily.bubbles or {}
            for i = #bs, 1, -1 do
                bs[i].ttl = (bs[i].ttl or 18) - cdt
                if bs[i].ttl <= 0 then CafeSim.SettleBubble(s, i) end
            end

            local hourSeconds = (p2.speedMul == 2 or s.speedMul == 2) and 3.4 or 6.8
            p2HourAccum = p2HourAccum + cdt
            if p2HourAccum >= hourSeconds then
                p2HourAccum = p2HourAccum - hourSeconds
                p2.minute = p2.minute + 60
                CafeSim.StepHour(s, GameEngine.rng)
                if allowRandomEvents and p2.minute >= 16 * 60 and p2.minute <= 21 * 60 and GameEngine.rng:Next() < 0.18 then
                    tryTriggerRandomEvent()
                end
                if p2.minute >= 24 * 60 then
                    Competitor.TickDaily(s, GameEngine.rng)
                    CafeSim.FinishDay(s, GameEngine.rng)
                    checkChapters()
                    local ending = Expansion.CheckEnding(s)
                    if ending then
                        Expansion.TriggerEnding(s, ending, SaveService.prefs)
                        LeaderboardService.SubmitProgress(s, true)
                        SaveService.SavePrefs()
                        SaveService.SaveLocal(s)
                        if onEndingCb then onEndingCb(ending) end
                        return "ending"
                    end
                    LeaderboardService.SubmitProgress(s, false)
                    return "daily_report"
                end
            end
        end
    end

    return nil
end

return GameEngine
