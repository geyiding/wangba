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
local Market = require("phase1/Market")
local Studio = require("phase1/Studio")
local PanDian = require("phase1/PanDian")
local CafeSim = require("phase2/CafeSim")
local Competitor = require("phase2/Competitor")
local Expansion = require("phase2/Expansion")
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
    SaveService.ResetTimers()
    SaveService.SaveLocal(s)
    State.Toast("欢迎来到极速网吧！先在前台找苏晚晴验证身份证开卡吧")
    State.AddLog(s, "以「" .. origin.name .. "」开局，落地南城极速网吧")
    if onPhaseChangedCb then onPhaseChangedCb(s) end
    return s
end

function GameEngine.LoadStateIntoPlay(loadedState)
    if not loadedState then return false end
    GameEngine.state = loadedState
    if SaveService.prefs.seenUpdateNoteId and SaveService.prefs.seenUpdateNoteId ~= "" then
        loadedState.seenUpdateNoteId = SaveService.prefs.seenUpdateNoteId
    end
    GameEngine.mode = "playing"
    State.ClearRuntime()
    clockAccum, sliceCounter, p2HourAccum = 0, 0, 0
    SaveService.ResetTimers()
    State.Bump(loadedState)
    if onPhaseChangedCb then onPhaseChangedCb(loadedState) end
    return true
end

function GameEngine.ReturnToTitle()
    if GameEngine.state then
        SaveService.SaveLocal(GameEngine.state)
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
        if ch == 0 and (assets >= 120 or s.day >= 2) then
            s.chapter = 1
            s.tutorialStep = 0
        elseif ch == 1 and assets >= 500 and s.day >= 4 then
            s.chapter = 2
            s.npcs.abiao.met = true
            s.npcs.qiangge.met = true
            s.npcs.bosslady.met = true
        elseif ch == 2 and (assets >= 4500 or s.studio.unlocked) then
            s.chapter = 3
            s.studio.unlocked = true
            s.npcs.laoli.met = true
            State.runtime.chapterBanner = { title = "★ 解锁城中村小工作室", subtitle = "积蓄已达标，可在右侧进「工作室」买二手机雇人打金！", t = 3.5 }
            State.AddLog(s, "积蓄达标，开启个人小工作室")
        elseif ch == 3 and (assets >= 55000 or (s.studio.pcs >= 2 and assets >= 25000)) then
            s.chapter = 4
            s.pandian.unlocked = true
            s.npcs.laowang.unread = true
            State.runtime.chapterBanner = { title = "★ 达到盘店谈判门槛", subtitle = "老王有意转让极速网吧，快去「盘店」尽调谈价准备当老板！", t = 3.8 }
            State.AddLog(s, "达到盘店门槛，进入谈判阶段")
        end
    else
        local p2 = s.p2
        if ch == 5 and (p2.upgradesDone or 0) >= 3 and p2.reputation >= 3.6 then
            s.chapter = 6
            State.runtime.chapterBanner = { title = "店铺步入正轨", subtitle = "口碑与硬件稳步提升，可购正版授权并扩展新分区！", t = 3.5 }
            State.AddLog(s, "经营里程碑：店铺步入正轨")
        elseif ch == 6 and p2.level >= 4 and p2.reputation >= 4.2 then
            s.chapter = 7
            State.runtime.chapterBanner = { title = "商战预警 · 对门开了连锁店", subtitle = "对手打响价格战！稳住团队与口碑迎战！", t = 3.8 }
            State.AddLog(s, "经营里程碑：迎来对门连锁商战")
        elseif ch == 7 and (p2.competitor.countered or 0) >= 2 and p2.reputation >= 4.4 then
            s.chapter = 8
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
    local eligible = {}
    for _, ev in ipairs(pool) do
        local cdUntil = s.eventCooldowns[ev.id] or 0
        local dayGate = (s.phase == 1) and s.day or (s.p2.cafeDay or 1)
        if dayGate >= (ev.minDay or 1) and s.day >= cdUntil then
            if not ev.cond or ev.cond(s) then
                eligible[#eligible + 1] = ev
            end
        end
    end
    if #eligible == 0 then return false end
    local picked = GameEngine.rng:Pick(eligible)
    if not picked then return false end

    s.eventCooldowns[picked.id] = s.day + (picked.cd or 10)
    s.eventsSeenCount = (s.eventsSeenCount or 0) + 1
    State.runtime.activeEvent = picked
    Audio.Play("wb_phone")
    if onOpenEventCb then onOpenEventCb(picked) end
    State.Bump(s)
    return true
end

function GameEngine.ResolveEventChoice(choiceIdx)
    local s = GameEngine.state
    local ev = State.runtime.activeEvent
    if not s or not ev then return end
    local ch = ev.choices and ev.choices[choiceIdx]
    if not ch then
        State.runtime.activeEvent = nil
        return
    end
    if ch.cost and ch.cost > 0 then
        if s.cash < ch.cost then
            State.Toast("现金不够 ¥" .. ch.cost)
            return
        end
        s.cash = s.cash - ch.cost
        if s.phase == 1 then State.RecordExpense(s, ch.cost, "other") end
    end
    local fx = ch.fx or {}
    if s.phase == 1 then
        Needs.ApplyFx(s, fx)
        if fx.cash and fx.cash > 0 then State.RecordIncome(s, fx.cash, "other") end
    else
        if fx.cash then s.cash = s.cash + fx.cash end
        if fx.rep then s.p2.reputation = math.max(1.0, math.min(5.0, s.p2.reputation + fx.rep)) end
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
            table.remove(s.p2.staff, #s.p2.staff)
        end
        if fx.playTourney then
            Expansion.PlayTournament(s, GameEngine.rng)
        end
        Competitor.ApplyEffect(s, fx)
    end
    if ch.toast then State.Toast(ch.toast) end
    State.runtime.activeEvent = nil
    checkChapters()
    State.Bump(s)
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
    State.Toast("身份核验通过（已成年）！选一档上网卡充值活动吧")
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
    s.p1.cardBalance = (s.p1.cardBalance or 0) + tier.total
    if (s.tutorialStep or 0) == 2 then
        s.tutorialStep = 3
    end
    Audio.Play("wb_cash")
    State.Float(string.format("上网卡 +¥%.0f", tier.total), "cyan")
    State.Toast(string.format("充值成功！实付 ¥%d 得卡费 ¥%d（含赠送 ¥%d）", tier.cost, tier.total, tier.bonus))
    State.AddLog(s, string.format("前台充上网卡 ¥%d 得 ¥%d", tier.cost, tier.total))
    State.Bump(s)
    return true
end

function GameEngine.FinishOnboardingTalk()
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    s.p1.idVerified = true
    s.tutorialStep = 4
    Audio.Play("wb_click")
    State.Toast("请点击下方闪烁高亮的「开机」按键，选择机位刷卡上机！")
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
        if not Seats.Get(seatKey).dualAllowed then p1.dualOpen = false end
    end
    local seat = Seats.Get(p1.seat)
    if (p1.cardBalance or 0) < 1 and not (p1.nightPass and Clock.IsOvernightWindow(s.minute)) then
        State.Toast("上网卡余额不足，请先点击顶部卡余额或前往「前台」充值！")
        return false, "no_card"
    end
    if not p1.pcOnline then
        p1.pcOnline = true
        p1.pcSessionMinutes = 0
        p1.pcSessionCost = 0
        p1.hasEverBooted = true
        Audio.Play("wb_upgrade")
        State.Float("开机成功!", "cyan")
        State.Toast(string.format("刷卡开机：%s · %d号机（¥%d/h，卡内余额 ¥%.1f）",
            seat.name, p1.seatNo or 38, seat.price, p1.cardBalance or 0))
    end
    if (s.tutorialStep or 0) > 0 then
        s.tutorialStep = 0
    end
    State.Bump(s)
    return true
end

function GameEngine.CheckoutPc(reason)
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not s.p1 then return false end
    local p1 = s.p1
    if not p1.pcOnline then return false end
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
    if not dstSeat.dualAllowed then p1.dualOpen = false end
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
    return ok
end

function GameEngine.OpenWorkWindow(key, extraOpts)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local ok = Work.OpenWindow(s, key, extraOpts)
    if ok and s.tutorialStep == 2 then s.tutorialStep = 3 end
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
        State.Toast("桌面挺利索，没垃圾可收")
        return false
    end
    p1.deskTrash = 0
    p1.deskItems = {}
    Needs.ApplyFx(s, { hy = 8, mo = 4 })
    Audio.Play("wb_eat")
    State.Float("卫生+8 心情+4", "green")
    State.Toast("把空罐和泡面盒打包扔了，桌面瞬间清爽！")
    State.Bump(s)
    return true
end

function GameEngine.TogglePcBgm()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    s.p1.bgmPlaying = not s.p1.bgmPlaying
    Audio.Play("wb_click")
    State.Toast(s.p1.bgmPlaying and "打开「网抑云音乐」切首轻摇滚，熬夜心情流失-35%！" or "暂停电脑音乐播放器")
    State.Bump(s)
    return true
end

function GameEngine.FixHallLag()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    s.p1.hallLagActive = false
    Needs.ApplyFx(s, { mo = 2 })
    Audio.Play("wb_click")
    State.Toast("一键清理老机器后台内存，帧率回稳！")
    State.Bump(s)
    return true
end

function GameEngine.ReplyQqMessage(msgId, choiceIdx)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local p1 = s.p1
    p1.qqReplied = p1.qqReplied or {}
    if p1.qqReplied[msgId] then
        State.Toast("这条企鹅消息刚才已经回复过了")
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
    State.Toast(ch.toast or "企鹅消息已回复")
    State.Bump(s)
    return true
end

function GameEngine.InteractSuWanqing(action, customDelta, customFx)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local p1 = s.p1
    p1.suwanqing = p1.suwanqing or { trust = 18, chattedDay = 0, giftedDay = 0, teaDay = 0 }
    local sq = p1.suwanqing

    if action == "chat" then
        if sq.chattedDay == s.day then
            State.Toast("晚晴忙着对账呢：刚才不是聊过了？有事喊我拿泡面")
            return false
        end
        local delta = customDelta or 6
        local fx = customFx or { mo = 5 }
        sq.chattedDay = s.day
        sq.trust = State.Clamp((sq.trust or 18) + delta, 0, 100)
        Needs.ApplyFx(s, fx)
        Audio.Play("wb_click")
        State.Float("晚晴好感+" .. tostring(delta), "cyan")
        State.Toast(string.format("与苏晚晴吧台热聊了一阵（好感+%d）", delta))
        State.Bump(s)
        return true
    elseif action == "gift" then
        if sq.giftedDay == s.day then
            State.Toast("今天已经请晚晴喝过小甜水啦，别破费")
            return false
        end
        if s.cash < 12 then
            State.Toast("请晚晴喝热奶茶/烤肠需要 ¥12，现金不足")
            return false
        end
        s.cash = s.cash - 12
        State.RecordExpense(s, 12, "social")
        sq.giftedDay = s.day
        sq.trust = State.Clamp((sq.trust or 18) + 12, 0, 100)
        Needs.ApplyFx(s, { mo = 7 })
        Audio.Play("wb_cash")
        State.Float("晚晴好感+12", "amber")
        local unlockNote = (sq.trust >= 50) and " · 已解锁吧台全场9折!" or ""
        State.Toast("给苏晚晴带了杯热杨枝甘露，她嘴上嫌你乱花钱却笑得很甜" .. unlockNote)
        State.Bump(s)
        return true
    elseif action == "tea" then
        if (sq.trust or 0) < (Npcs.SUWANQING.teaTrust or 35) then
            State.Toast("与晚晴好感需先到 35，才能解锁吧台每日免费红枣热茶")
            return false
        end
        if sq.teaDay == s.day then
            State.Toast("今天的红枣热茶已经喝过了，明天再来接")
            return false
        end
        sq.teaDay = s.day
        Needs.ApplyFx(s, { en = 12, he = 3, mo = 5 })
        Audio.Play("wb_eat")
        State.Float("热茶 精力+12 健康+3", "green")
        State.Toast("苏晚晴递来一杯刚沏好的红枣枸杞热茶：拿去暖暖胃！")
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
        local delta = customDelta or 4
        local fx = customFx or { mo = 4 }
        bd.chattedDay = s.day
        bd.trust = State.Clamp((bd.trust or 5) + delta, 0, 100)
        Needs.ApplyFx(s, fx)
        Audio.Play("wb_click")
        State.Float(cfg.name .. "好感+" .. tostring(delta), "cyan")
        State.Toast(string.format("与%s交流了一波游戏心得（好感+%d）", cfg.name, delta))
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
        bd.trust = State.Clamp((bd.trust or 5) + 8, 0, 100)
        Needs.ApplyFx(s, cfg.treatBonusFx or { mo = 4 })
        Audio.Play("wb_eat")
        State.Float(cfg.name .. "好感+8", "amber")
        State.Toast(cfg.treatName .. "，交情更铁了（好感+8）")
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
        bd.trust = State.Clamp((bd.trust or 5) + 2, 0, 100)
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
            bd.trust = State.Clamp((bd.trust or 15) + 8, 0, 100)
            Audio.Play("wb_cash")
            State.Float("还钱 信用+8", "green")
            State.Toast("把借" .. cfg.name .. "的 ¥" .. paid .. " 连本带谢还上了（好感+8）")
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

function GameEngine.AdvanceMinutes(mins)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    for _ = 1, mins do
        s.minute = s.minute + 1
        if s.p1.pcOnline and not (s.p1.sleeping and s.p1.sleepKind ~= "seat") then
            s.p1.pcSessionMinutes = (s.p1.pcSessionMinutes or 0) + 1
        end
        if s.minute >= 1440 then
            s.minute = 0
            s.day = s.day + 1
            s.p1.askedNight = false
            if s.p1.bankFrozenDays > 0 then s.p1.bankFrozenDays = s.p1.bankFrozenDays - 1 end
            if s.p1.phoneLostDays > 0 then s.p1.phoneLostDays = s.p1.phoneLostDays - 1 end
            if s.p1.banWaveDays > 0 then s.p1.banWaveDays = s.p1.banWaveDays - 1 end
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
            State.RolloverDailyLedger(s)
        end
        if s.minute == 8 * 60 then
            s.p1.nightPass = false
            Market.RollDailyPrice(s, GameEngine.rng)
        end
        Market.ProcessDuePayouts(s)
        sliceCounter = sliceCounter + 1
        if sliceCounter >= 30 then
            sliceCounter = 0
            Needs.StepSlice(s, GameEngine.rng)
            Work.StepSlice(s, GameEngine.rng)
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
    checkChapters()
    return ok
end

function GameEngine.SellGold(channel, currencyKey)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return false end
    local ok = Market.Sell(s, channel, GameEngine.rng, currencyKey)
    if ok and (s.tutorialStep == 3 or s.tutorialStep == 4) then s.tutorialStep = 5 end
    checkChapters()
    return ok
end

function GameEngine.AnswerNight(yes)
    local s = GameEngine.state
    if not s then return end
    local seat = Seats.Get(s.p1.seat)
    if yes then
        local cost = math.floor(seat.night * (s.p1.regularBonus and 0.85 or 1.0))
        if (s.p1.cardBalance or 0) < cost then
            State.Toast("上网卡余额不够包夜 ¥" .. cost .. "，先去前台充值")
        else
            s.p1.cardBalance = s.p1.cardBalance - cost
            State.RecordCardSpent(s, cost)
            s.p1.pcSessionCost = (s.p1.pcSessionCost or 0) + cost
            s.p1.nightPass = true
            Audio.Play("wb_click")
            State.Toast("刷上网卡包夜 ¥" .. cost .. "（23:00-08:00 免小时费）")
        end
    end
    s.p1.askedNight = false
    State.Bump(s)
end

function GameEngine.CompletePanDian(mode)
    local s = GameEngine.state
    if not s then return false end
    local ok = PanDian.CompleteTransfer(s, mode)
    if ok then
        SaveService.SaveLocal(s)
        if onPhaseChangedCb then onPhaseChangedCb(s) end
    end
    return ok
end

function GameEngine.RedeemCode(rawCode)
    local s = GameEngine.state
    local cfg, key = RedeemCodes.Find(rawCode)
    if not cfg then
        return false, "兑换码无效或已过期"
    end
    local used = (s and s.redeemedCodes) or {}
    if used[key] then
        return false, "该兑换码已领取过"
    end
    used[key] = true
    if s then
        s.redeemedCodes = s.redeemedCodes or {}
        s.redeemedCodes[key] = true
        if cfg.cash then
            s.cash = s.cash + cfg.cash
            if s.phase == 1 then State.RecordIncome(s, cfg.cash, "other") end
        end
        if cfg.gold and s.phase == 1 then Market.AddCurrency(s, "gold", cfg.gold) end
        if cfg.st and s.phase == 1 then Needs.ApplyFx(s, cfg.st) end
        if cfg.reputation and s.phase == 2 then
            s.p2.reputation = math.min(5.0, s.p2.reputation + cfg.reputation)
        end
        SaveService.SaveLocal(s)
        State.Bump(s)
    end
    Audio.Play("wb_bigdrop")
    return true, cfg.title .. "：" .. cfg.desc
end

-- ---------------------------------------------------------------------------
-- 帧循环推进 (dt 已钳制 <= 0.05)
-- ---------------------------------------------------------------------------
function GameEngine.Update(dt, isModalOpen)
    local cdt = math.min(math.max(dt or 0, 0), 0.05)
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
        local speed = s.p1.sleeping and 60 or (2 * (s.speedMul or 1))
        clockAccum = clockAccum + cdt * speed
        while clockAccum >= 1 do
            clockAccum = clockAccum - 1
            local prevMin = s.minute
            GameEngine.AdvanceMinutes(1)
            -- 23点问包夜（仅已开机且未持包夜卡时）
            if prevMin ~= 23 * 60 and s.minute == 23 * 60 and s.p1.pcOnline and not s.p1.sleeping and not s.p1.nightPass then
                s.p1.askedNight = true
                return "ask_night"
            end
            -- 一阶段每日总结弹窗（零点后醒来或零点时主动汇总昨日收入与支出）
            if s.p1.pendingDailySummary and not s.p1.sleeping then
                s.p1.pendingDailySummary = false
                return "p1_daily_summary"
            end
            -- 前期开局完成苏晚晴引导+首次开机且满第2天后再抽随机事件，绝不在刚进游戏弹莫名其妙事件
            if s.day >= 2 and (s.tutorialStep or 0) == 0 and s.p1.hasEverBooted and s.minute % 180 == 30 and not s.p1.sleeping then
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
                if bs[i].ttl <= 0 then table.remove(bs, i) end
            end

            local hourSeconds = (p2.speedMul == 2 or s.speedMul == 2) and 1.3 or 2.4
            p2HourAccum = p2HourAccum + cdt
            if p2HourAccum >= hourSeconds then
                p2HourAccum = p2HourAccum - hourSeconds
                p2.minute = p2.minute + 60
                CafeSim.StepHour(s, GameEngine.rng)
                if p2.minute >= 16 * 60 and p2.minute <= 21 * 60 and GameEngine.rng:Next() < 0.18 then
                    tryTriggerRandomEvent()
                end
                if p2.minute >= 24 * 60 then
                    Competitor.TickDaily(s, GameEngine.rng)
                    CafeSim.FinishDay(s, GameEngine.rng)
                    checkChapters()
                    local ending = Expansion.CheckEnding(s)
                    if ending then
                        Expansion.TriggerEnding(s, ending, SaveService.prefs)
                        SaveService.SavePrefs()
                        SaveService.SaveLocal(s)
                        if onEndingCb then onEndingCb(ending) end
                        return "ending"
                    end
                    return "daily_report"
                end
            end
        end
    end

    return nil
end

return GameEngine
