-- ============================================================================
-- Work: 一阶段 6 款特色玩法 + 摸金独占专注机制 + 多开并行累积 + 组队专精加成 + 日结零工
-- ============================================================================
local State = require("core/State")
local Clock = require("core/Clock")
local Seats = require("config/Seats")
local Games = require("config/Games")
local Npcs = require("config/Npcs")
local Needs = require("phase1/Needs")
local Market = require("phase1/Market")
local LiveEvents = require("phase1/LiveEvents")
local Skills = require("phase1/Skills")
local Browser = require("phase1/Browser")
local OrderGroup = require("phase1/OrderGroup")
local Collection = require("phase1/Collection")
local ItemMarket = require("phase1/ItemMarket")
local ManualPlay = require("phase1/ManualPlay")
local CornerAds = require("phase1/CornerAds")
local Audio = require("core/AudioService")
local GameAlgoService = require("core/GameAlgoService")

local Work = {}

local dailyLuckyMod_ = nil
local function getDailyLucky()
    if dailyLuckyMod_ == false then return nil end
    if not dailyLuckyMod_ then
        local ok, m = pcall(require, "phase1/DailyLucky")
        dailyLuckyMod_ = (ok and m) or false
    end
    return dailyLuckyMod_ or nil
end

local function gainSkill(p1, key, baseGain, s)
    if not p1 or not p1.skill or not key then return end
    local sk = p1.skill[key] or 5
    local tierMul = (sk < 30 and 0.80) or ((sk < 65) and 0.50 or 0.25)
    local dl = getDailyLucky()
    local xpMul = (dl and s) and (dl.GetModifiers(s).skillXpMul or 1.0) or 1.0
    p1.skill[key] = math.min(100, sk + baseGain * tierMul * Skills.ProfGainMul(s) * xpMul)
end

local function checkSkillFameMilestone(s, key)
    local p1 = s and s.p1
    if not p1 or not p1.skill or not key then return end
    local sk = p1.skill[key] or 0
    local tier = math.floor(sk / 20)
    p1.skillFameTier = p1.skillFameTier or {}
    local prev = p1.skillFameTier[key] or 0
    if tier > prev then
        p1.skillFameTier[key] = tier
        local g = Games.Get(key)
        local gained = (tier - prev) * 3
        State.AddFame(s, gained)
        State.Float(string.format("%s破%d熟 · 名气+%d", g.short or key, tier * 20, gained), "amber")
        State.Toast(string.format("【%s】熟练突破 %d 档，名气 +%d！", g.name or key, tier * 20, gained))
    end
end

local function setPendingVisualDrop(win, tier, name, text, icon, quip)
    if not win then return end
    win._vSeq = (win._vSeq or 0) + 1
    win.pendingVisualDrop = {
        seq = win._vSeq,
        tier = tier or "purple",
        name = name or "战利品",
        text = text or "",
        icon = icon,
        quip = quip or "整轮爆装出货!",
    }
end

local function pushWindowLog(s, win, msg)
    if not win then return end
    win.sessionLogs = win.sessionLogs or {}
    local line = string.format("%s %s", Clock.FormatTime(s.minute or 0), tostring(msg))
    table.insert(win.sessionLogs, 1, line)
    while #win.sessionLogs > 5 do table.remove(win.sessionLogs) end
end

local function pushSessionLog(s, msg)
    local p1 = s and s.p1
    if not p1 then return end
    local win = Work.GetActiveWindow(s)
    if win then
        pushWindowLog(s, win, msg)
        p1.sessionLogs = win.sessionLogs
        return
    end
    p1.sessionLogs = p1.sessionLogs or {}
    local line = string.format("%s %s", Clock.FormatTime(s.minute or 0), tostring(msg))
    table.insert(p1.sessionLogs, 1, line)
    while #p1.sessionLogs > 5 do table.remove(p1.sessionLogs) end
end

function Work.GetActiveWindow(s)
    local p1 = s and s.p1
    if not p1 then return nil end
    local wins = p1.windows or {}
    if #wins == 0 then return nil end
    local idx = math.max(1, math.min(#wins, p1.activeWinIdx or 1))
    p1.activeWinIdx = idx
    return wins[idx], idx
end

function Work.SyncLegacyActivity(s)
    local p1 = s and s.p1
    if not p1 then return end
    local win, idx = Work.GetActiveWindow(s)
    if win then
        p1.activity = win.key
        p1.activeWinIdx = idx
        p1.sessionCash = win.sessionCash or 0
        p1.sessionGold = win.sessionGold or 0
        p1.sessionSlices = win.sessionSlices or 0
        p1.sessionLogs = win.sessionLogs or {}
        if win.key == "boost" and win.boostLeft then
            p1.boostLeft = win.boostLeft
        end
    else
        p1.activity = nil
        p1.activeWinIdx = 0
        p1.sessionCash = 0
        p1.sessionGold = 0
        p1.sessionSlices = 0
    end
end

function Work.CountWindows(s, key)
    local p1 = s and s.p1
    local wins = (p1 and p1.windows) or {}
    if not key then return #wins end
    local n = 0
    for _, w in ipairs(wins) do
        if w.key == key then n = n + 1 end
    end
    return n
end

function Work.CountSingleModeWindows(s)
    local p1 = s and s.p1
    local wins = (p1 and p1.windows) or {}
    local n = 0
    for _, w in ipairs(wins) do
        local g = Games.Get(w.key)
        if g.multiMode == "single" or g.exclusive then n = n + 1 end
    end
    return n
end

function Work.GetBoostOrderRemainingMin(s)
    local p1 = s and s.p1
    local bd = p1 and p1.boostDispatch
    local ord = bd and ((bd.offers and bd.offers[1]) or bd.active)
    if not ord then return nil end
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    return math.max(0, (ord.expiresAt or 0) - absMin)
end

function Work.GetWindowProgress(w)
    if not w then return 0, 60, 0 end
    local rSlices = math.max(1, w.roundSlices or 2)
    local totalMin = w.totalMin or (rSlices * 30)
    local elapsedMin = w.elapsedMin
    if elapsedMin == nil then
        if w.key == "boost" then
            elapsedMin = math.max(0, rSlices - (w.boostLeft or rSlices)) * 30
        else
            elapsedMin = (w.roundProgress or 0) * 30
        end
    end
    elapsedMin = math.max(0, math.min(totalMin, math.floor(elapsedMin + 0.5)))
    local ratio = math.max(0, math.min(1, elapsedMin / math.max(1, totalMin)))
    return elapsedMin, totalMin, ratio
end

function Work.TickMinute(s)
    local p1 = s and s.p1
    if not p1 or p1.sleeping then return end
    for _, w in ipairs(p1.windows or {}) do
        local rSlices = math.max(1, w.roundSlices or 2)
        local totalMin = w.totalMin or (rSlices * 30)
        w.totalMin = totalMin
        w.elapsedMin = math.min(totalMin, (w.elapsedMin or 0) + 1)
    end
end

function Work.CalcOrderWinRate(s, ordOrWin, buddyMatched)
    local p1 = s and s.p1
    if not p1 then return 0.78 end
    if ordOrWin and ordOrWin.managedByCrewOrder then
        for _, o in ipairs((p1.crew or {}).acceptedOrders or {}) do
            if o.uid == ordOrWin.managedByCrewOrder then ordOrWin = o; break end
        end
    end
    local gk = (ordOrWin and ordOrWin.gameKey) or "boost"
    local base = (ordOrWin and (ordOrWin.baseWinRate or ordOrWin.boostBaseWinRate)) or 0.78
    local tier = (ordOrWin and (ordOrWin.tier or ordOrWin.boostTier)) or "normal"
    local sk = (p1.skill and p1.skill[gk]) or 5
    local skillBonus = (tier == "gamble") and (sk * 0.0026) or (sk * 0.0016)
    local gearBonus = 0
    if p1.gear then
        if (gk == "boost" or gk == "raid") and p1.gear.mouse then gearBonus = 0.05
        elseif gk == "companion" and p1.gear.headset then gearBonus = 0.05 end
    end
    local buddyWin = buddyMatched and 0.08 or 0
    if ordOrWin and ordOrWin.preferred == "self" then buddyWin = buddyWin + 0.06 end
    if ordOrWin and ordOrWin.manualClear then return 1 end
    local eff = Needs.Efficiency(s)
    local seat = Seats.Get(p1.seat)
    local pb = Browser.GetPeripheralBonuses(s)
    local cap = (tier == "gamble") and 0.86 or 0.98
    local seatMul = math.min(1.06, 1.0 + math.max(0, (seat.techBonus or 1.0) - 1.0) * 0.24)
    local raw = (base + skillBonus + gearBonus + (pb.boostWinBonus or 0) + buddyWin) * (0.88 + 0.12 * eff) * seatMul + Skills.BoostWinBonus(s)
    return math.max(0.18, math.min(cap, raw))
end
Work.CalcBoostWinRate = Work.CalcOrderWinRate

function Work.GetMaxWindows(s)
    local base = Games.MAX_WINDOWS or 4
    if s and s.p1 and s.p1.customRig then
        return base + 1
    end
    return base
end

function Work.CanOpenWindow(s, key, extraOpts)
    local p1 = s and s.p1
    if not p1 then return false, "未进入游戏" end
    if p1.sleeping then return false, "先睡醒再开机开窗" end
    if p1.mustRest then return false, "精力耗尽，请先休息回满" end
    if (p1.strongDaysLeft or 0) > 0 then return false, "正在强哥工作室打工，期满恢复自由" end
    if not p1.pcOnline then return false, "请先刷卡上机开机，再打开游戏" end
    if (p1.cardBalance or 0) <= 0 and Needs.GetSeatCostFactor(s) > 0 and not (p1.nightPass and Clock.IsOvernightWindow(s.minute)) then
        return false, "上网卡余额不足，请先到前台充值"
    end

    local st = p1.st or {}
    if (st.en or 0) < 10 then
        return false, "精力过低(<10)撑不住打机，先去前台补给或休息"
    end
    if (st.fu or 0) <= 5 then
        return false, "饿得眼冒金星(饱腹≤5)，先去前台吃口热面再开工"
    end
    if (st.he or 0) < 20 then
        return false, "健康过低(<20)，先去休息恢复身体"
    end

    local g = Games.Get(key)
    if key == "boost" and not (extraOpts and extraOpts.bypassBoostCheck) then
        local bd = p1.boostDispatch
        local hasBoostOrd = false
        if bd then
            if bd.active and (bd.active.gameKey or "boost") == "boost" then
                hasBoostOrd = true
            else
                for _, o in ipairs(bd.offers or {}) do
                    if (o.gameKey or "boost") == "boost" then hasBoostOrd = true; break end
                end
            end
        end
        if not hasBoostOrd then
            return false, "企聊暂无急单（或断单期），先去企聊查看"
        end
    end

    local maxWin = Work.GetMaxWindows(s)
    local total = Work.CountWindows(s)
    if total >= maxWin then
        return false, string.format("电脑最多同时开 %d 个游戏窗口", maxWin)
    end

    if g.key == "companion" and (not Needs.IsMoodFrozen(s)) and (st.mo or 0) < (g.minMood or 45) then
        return false, string.format("陪玩需心情≥%d才能开麦（当前%d）", g.minMood or 45, math.floor(st.mo or 0))
    end

    -- 单开/独占游戏严格独享；多开仅允许开同一款游戏
    if total >= 1 then
        for _, w in ipairs(p1.windows or {}) do
            local wg = Games.Get(w.key)
            if wg.exclusive or wg.multiMode == "single" then
                if w.key == key then
                    return false, wg.short .. " 仅限单开，不可多开"
                end
                return false, string.format("《%s》仅限单开，请先关闭当前窗口", wg.short)
            end
        end
        if g.exclusive or g.multiMode == "single" then
            return false, string.format("《%s》仅限单开，请先关闭其他窗口", g.short)
        end
        for _, w in ipairs(p1.windows or {}) do
            if w.key ~= key then
                return false, string.format("多开仅限同款游戏，请先关《%s》", Games.Get(w.key).short)
            end
        end
    end

    local cap = (g.exclusive or g.multiMode == "single") and 1 or (g.maxSame or 1)
    if Work.CountWindows(s, key) >= cap then
        return false, string.format("%s 最多同时开 %d 个窗口", g.short, cap)
    end
    return true, nil
end

function Work.WindowEfficiency(s)
    local p1 = s and s.p1
    local n = Work.CountWindows(s)
    local lag = (p1 and p1.hallLagActive == true and not p1.customRig)
    if n <= 1 then
        return 1.00, lag and "19 FPS·卡顿" or "60 FPS"
    end
    local seat = Seats.Get(p1.seat)
    local canDual = (seat.dualAllowed == true) or (p1.customRig == true)
    local mul, fps
    if n == 2 then
        mul = canDual and 0.94 or 0.85
        fps = canDual and "60 FPS" or "46 FPS"
    elseif n == 3 then
        mul = canDual and 0.87 or 0.75
        fps = canDual and "55 FPS" or "32 FPS"
    else
        mul = canDual and 0.80 or 0.65
        fps = canDual and "48 FPS" or "24 FPS"
    end
    if p1.gear and p1.gear.dualBox then
        mul = math.min(1.00, mul + 0.06)
    end
    if lag then
        fps = "19 FPS·卡顿"
    end
    return mul, fps
end

function Work.GetAccountBuyCost(s, count)
    local g = Games.Get("account")
    local unit = g.buyCostPerAcc or math.floor((g.buyCost or 5800) / 5)
    local usedDisc = false
    if s and s.p1 and s.p1.phoneBuffs and s.p1.phoneBuffs.laozhaoDiscount then
        unit = math.floor(unit * 0.88 + 0.5)
        usedDisc = true
    end
    local n = math.max(1, math.floor(tonumber(count) or 1))
    return unit * n, usedDisc, unit
end

function Work.GetCompanionTier(fans)
    local f = fans or 0
    if f >= 2000 then
        return { level = 4, label = "头部大主播", nextFans = nil }
    elseif f >= 500 then
        return { level = 3, label = "热门声优", nextFans = 2000 }
    elseif f >= 100 then
        return { level = 2, label = "小有名气", nextFans = 500 }
    end
    return { level = 1, label = "新人冷启动", nextFans = 100 }
end

function Work.GoldPerHour(s, raidBenchmark)
    local p1 = s.p1
    local seat = Seats.Get(p1.seat)
    local eff = Needs.Efficiency(s)
    local skillFactor = 0.72 + (p1.skill.gold or 10) / 145.0
    local dualMul = (p1.dualOpen and (seat.dualAllowed or p1.customRig)) and 1.45 or 1.0
    local rigMul = p1.customRig and 1.30 or 1.0
    local gearMul = p1.gear.dualBox and 1.12 or 1.0
    local cycleMul = Clock.GetCycle(s.day).goldMul or 1.0
    local boomMul = Market.GetGameBoom(s, "gold")
    local colMul = 1.0 + (Collection.GetYieldBonus(s) or 0)
    local wan = 11.4 * skillFactor * seat.eff * eff * dualMul * rigMul * gearMul * cycleMul * boomMul * Skills.WorkYieldMul(s) * colMul * Needs.PACE_YIELD_MUL
    if not raidBenchmark then wan = wan * State.FarmingMultiplier("gold", p1.skill.gold) end
    return wan * Market.GetPrice(s, "gold"), wan
end

function Work.ToggleDualOpen(s)
    local seat = Seats.Get(s.p1.seat)
    if not seat.dualAllowed and not (s.p1 and s.p1.customRig) then
        State.Toast("大厅老机带不动双开，请换电竞区或自配主机")
        return false
    end
    s.p1.dualOpen = not s.p1.dualOpen
    Audio.Play("wb_click")
    State.Toast(s.p1.dualOpen and "已开启双开代肝（产出×1.45，谨防封号）" or "已切回单开稳妥模式")
    State.Bump(s)
    return true
end

function Work.SetRaidTier(s, tierId)
    if not s or not s.p1 then return 1 end
    local tiers = Games.RAID_TIERS or {}
    local maxT = math.max(1, #tiers)
    local t = math.max(1, math.min(maxT, math.floor(tonumber(tierId) or 1)))
    s.p1.raidTier = t
    State.Bump(s)
    return t
end

function Work.SetMode(s, key, modeId)
    -- 每个游戏已固定唯一核心特色玩法，保留兼容接口
    return 1
end

function Work.Practice(s, key, advanceMinutesFn)
    local p1 = s.p1
    if p1.sleeping then
        State.Toast("先睡醒再练手")
        return false
    end
    if p1.mustRest then
        State.Toast("精力耗尽，先休息回满")
        return false
    end
    if p1.strongDaysLeft > 0 then
        State.Toast("正在强哥工作室打工，暂不能接电脑练习")
        return false
    end
    local g = Games.Get(key)
    if (p1.st.en or 0) < 15 then
        State.Toast("精力太低 (<15)，先补一口或休息再练习")
        return false
    end
    if (p1.st.fu or 0) < 10 then
        State.Toast("肚子太饿 (饱腹<10)，吃饱了才有力气练技术")
        return false
    end
    if (p1.st.he or 0) < 20 then
        State.Toast("健康度太低 (<20)，先养好身体再练手")
        return false
    end
    local pr = g.practice
    if not pr then return false end
    local cost = pr.cost or 0
    if cost > 0 and s.cash < cost then
        State.Toast(string.format("%s 需要 ¥%d，现金不足", pr.name, cost))
        return false
    end
    if cost > 0 then
        s.cash = s.cash - cost
        State.RecordExpense(s, cost, "other")
    end
    Needs.ApplyFx(s, {
        en = pr.en or -3,
        fu = pr.fu or -2,
        mo = pr.mo or 2,
        hy = pr.hy or 0,
    })
    local prevSk = p1.skill[key] or 5
    local tierMul = (prevSk < 30 and 0.80) or ((prevSk < 65) and 0.55 or 0.30)
    local nextSk = math.min(100, prevSk + (pr.skillGain or 4) * tierMul)
    p1.skill[key] = nextSk
    checkSkillFameMilestone(s, key)
    pushSessionLog(s, string.format("【练习】%s 熟练度+%.0f→%.0f", pr.name, nextSk - prevSk, nextSk))
    if advanceMinutesFn then advanceMinutesFn(30) end
    State.AddDailyStat(s, "practiceCount", 1)
    Audio.Play("wb_bigdrop")
    State.Float(string.format("%s熟练度+%d", g.short, math.floor(nextSk - prevSk)), "cyan")
    State.Toast(string.format("%s完成：%s 熟练度提升至 %.0f/100", pr.name, g.short, nextSk))
    State.Bump(s)
    return true
end

local function relabelSameGameWindows(s, key)
    local p1 = s and s.p1
    if not p1 or not key then return end
    local g = Games.Get(key)
    local short = (g and g.short) or key
    local idx = 0
    for _, w in ipairs(p1.windows or {}) do
        if w.key == key then
            idx = idx + 1
            w.label = (idx == 1) and short or (short .. "·" .. idx)
        end
    end
end

function Work.OpenWindow(s, key, extraOpts)
    local p1 = s.p1
    local ok, reason = Work.CanOpenWindow(s, key, extraOpts)
    if not ok then
        State.Toast(reason or "无法新建游戏窗口")
        return false
    end

    local g = Games.Get(key)
    local winBoostDep, winBoostRew, winBoostLeft = 0, 0, 0
    local winBoostTier, winBoostTierTag, winBoostPriceNote, winBoostBaseWinRate = "normal", nil, nil, 0.78
    local winOrderTitle = extraOpts and extraOpts.orderTitle or nil
    local winOrderWinPct = 78

    if key == "boost" then
        if extraOpts and extraOpts.bypassBoostCheck then
            winBoostDep = extraOpts.deposit or 0
            winBoostRew = extraOpts.bossPay or 48
            winBoostLeft = math.max(1, math.floor(((extraOpts.duration or 60) + 29) / 30))
            winBoostTier = extraOpts.tier or "normal"
            winBoostBaseWinRate = extraOpts.baseWinRate or 0.84
            winOrderTitle = extraOpts.orderTitle or "企聊派单"
            winOrderWinPct = math.floor(Work.CalcOrderWinRate(s, { gameKey = "boost", tier = winBoostTier, baseWinRate = winBoostBaseWinRate }, false) * 100 + 0.5)
        else
            local bd = p1.boostDispatch
            local ord, ordIdx = nil, nil
            if bd and bd.offers then
                for oi, o in ipairs(bd.offers) do
                    if (o.gameKey or "boost") == "boost" then ord = o; ordIdx = oi; break end
                end
            end
            if not ord and bd and bd.active and (bd.active.gameKey or "boost") == "boost" then
                ord = bd.active
            end
            if not ord then
                State.Toast("当前暂无《农药峡谷》企聊派单，请留意企聊消息")
                return false
            end
            local dep, rew, slc = ord.deposit or g.deposit or 35, ord.reward or g.reward or 68, ord.slices or g.slices or 4
            if s.cash < dep then
                State.Toast("抢《" .. (ord.title or "急单") .. "》需要押金 ¥" .. dep .. "，现金不足")
                return false
            end
            s.cash = s.cash - dep
            -- 押金在途属于暂扣担保金，完单全额退还；仅在翻车或强行撤单没收时计入支出
            winBoostDep, winBoostRew, winBoostLeft = dep, rew, slc
            winBoostTier = ord.tier or "normal"
            winBoostTierTag = ord.tierTag
            winBoostPriceNote = ord.priceNote
            winBoostBaseWinRate = ord.baseWinRate or 0.78
            winOrderWinPct = math.floor(Work.CalcOrderWinRate(s, ord, false) * 100 + 0.5)
            winOrderTitle = ord.title
            p1.boostDeposit = dep
            p1.boostReward = rew
            p1.boostLeft = slc
            p1.boostTier = winBoostTier
            p1.boostBaseWinRate = winBoostBaseWinRate
            local absMin = (s.day or 1) * 1440 + (s.minute or 0)
            if bd.offers and ordIdx then table.remove(bd.offers, ordIdx) end
            bd.active = bd.offers and bd.offers[1] or nil
            if (bd.nextSpawnAt or 0) < absMin then
                bd.nextSpawnAt = absMin + 150 + (math.floor((s.minute or 0) * 1.7 + (s.day or 1) * 23) % 140)
            end
            if ord.senderId and s.npcs and s.npcs[ord.senderId] then s.npcs[ord.senderId].unread = false end
            if s.npcs and s.npcs.feijie then s.npcs.feijie.unread = false end
            OrderGroup.OnOrderClaimedByPlayer(s, ord)
        end
    elseif key == "companion" then
        if (not Needs.IsMoodFrozen(s)) and p1.st.mo < (g.minMood or 45) then
            State.Toast("心情太差 (<45) 接不了语音陪玩单")
            return false
        end
        p1.companionSlices = 0
    elseif key == "private" then
        if (p1.privateInvest or 0) == 0 then
            local buyIn = g.buyIn or 800
            if s.cash < buyIn then
                State.Toast(g.name .. " 赞助进服需要 ¥" .. buyIn .. "，现金不足")
                return false
            end
            s.cash = s.cash - buyIn
            State.RecordExpense(s, buyIn, "invest")
            p1.privateInvest = buyIn
            p1.privateDays = 0
            p1.privateBonus = false
            p1.privateRugged = false
            State.AddLog(s, string.format("投入 ¥%d 赞助进驻%s", buyIn, g.name))
            State.Toast(string.format("投入 ¥%d 拿下赞助特权！传世双开暴金启动！", buyIn))
        end
    elseif key == "account" then
        local openAcc = Work.CountWindows(s, "account")
        local owned = p1.accountTeams or 0
        if openAcc >= owned then
            local cost, usedDisc = Work.GetAccountBuyCost(s, 1)
            if s.cash < cost then
                State.Toast(string.format("购入第 %d 个《梦幻》成品号需 ¥%d，现金不足", owned + 1, cost))
                return false
            end
            s.cash = s.cash - cost
            State.RecordExpense(s, cost, "invest")
            if usedDisc and not (extraOpts and extraOpts.keepDiscount) and p1.phoneBuffs then
                p1.phoneBuffs.laozhaoDiscount = false
            end
            p1.accountTeams = owned + 1
            State.AddLog(s, string.format("花 ¥%d 购入第 %d 个梦幻成品号", cost, p1.accountTeams))
            State.Toast(string.format("花 ¥%d 买下第 %d 个梦幻号！", cost, p1.accountTeams))
        end
    end

    p1.windows = p1.windows or {}
    local wasEmpty = (#p1.windows == 0)
    local winId = p1.nextWinId or 1
    p1.nextWinId = winId + 1

    local sameCnt = Work.CountWindows(s, key) + 1
    local shortLbl = (g.multiMode == "multi" and sameCnt >= 2) and (g.short .. "·" .. sameCnt) or g.short

    local roundSlices = (key == "boost") and math.max(1, winBoostLeft) or (g.roundSlices or 2)
    local win = {
        id = winId,
        key = key,
        mode = 1,
        label = shortLbl,
        modeName = winOrderTitle or g.featureTag or g.tag,
        orderTitle = winOrderTitle,
        roundSlices = roundSlices,
        roundProgress = 0,
        totalMin = roundSlices * 30,
        elapsedMin = 0,
        managedByCrewOrder = extraOpts and extraOpts.managedByCrewOrder or nil,
        boostDeposit = winBoostDep,
        boostReward = winBoostRew,
        boostLeft = winBoostLeft,
        boostTier = winBoostTier,
        boostTierTag = winBoostTierTag,
        boostPriceNote = winBoostPriceNote,
        boostBaseWinRate = winBoostBaseWinRate,
        sessionCash = 0,
        sessionGold = 0,
        sessionSlices = 0,
        sessionLogs = {},
    }
    if key == "boost" then
        if winBoostTier == "gamble" then
            pushWindowLog(s, win, string.format("接【%s】押¥%d赚¥%d(%d%%)", winOrderTitle or "包赔单", winBoostDep, winBoostRew, winOrderWinPct))
        elseif winBoostTier == "whale" then
            pushWindowLog(s, win, string.format("抢到大老板单【%s】押¥%d 完单净赚¥%d", winOrderTitle or "大老板单", winBoostDep, winBoostRew))
        else
            pushWindowLog(s, win, string.format("抢到现金急单【%s】押¥%d 完单净赚¥%d", winOrderTitle or "现金急单", winBoostDep, winBoostRew))
        end
    else
        pushWindowLog(s, win, "开启 " .. g.short .. " · " .. (winOrderTitle or (tostring(roundSlices * 30) .. "分/轮")))
    end
    p1.windows[#p1.windows + 1] = win
    relabelSameGameWindows(s, key)
    p1.activeWinIdx = #p1.windows
    Work.SyncLegacyActivity(s)
    if wasEmpty then
        LiveEvents.OnSessionStarted(s, nil)
    end

    Audio.Play("wb_click")
    State.Toast(string.format("已开窗口 %d：%s", #p1.windows, g.name))
    GameAlgoService.NewUserPoint(GameAlgoService.POINTS.START_WORK, { game_key = key })
    State.Bump(s)
    return true
end

-- 强切抢单：若其他游戏正在打未完成的一轮，强行中止并作废其本轮未结收益！
function Work.ForceAcceptBoostOrder(s)
    local p1 = s and s.p1
    if not p1 then return false end
    local bd = p1.boostDispatch
    local ord = nil
    if bd and bd.offers then
        for _, o in ipairs(bd.offers) do
            if (o.gameKey or "boost") == "boost" then ord = o; break end
        end
    end
    if not ord and bd and bd.active and (bd.active.gameKey or "boost") == "boost" then
        ord = bd.active
    end
    if not ord then
        State.Toast("当前暂无可用《农药》企聊派单")
        return false
    end
    local ok = Work.CanOpenWindow(s, "boost")
    if ok then
        return Work.OpenWindow(s, "boost")
    end

    local dep = ord.deposit or 35
    if (s.cash or 0) < dep then
        State.Toast("抢《" .. (ord.title or "急单") .. "》需押金 ¥" .. dep .. "，现金不足")
        return false
    end

    -- 单开/禁混开规则下，强切抢单需先清空当前全部运行中窗口
    local wins = p1.windows or {}
    local forfeited = {}
    if #wins > 0 then
        for _, w in ipairs(wins) do
            if w.key == "boost" and (w.boostLeft or 0) > 0 then
                local lostDep = math.max(0, tonumber(w.boostDeposit) or 40)
                if lostDep > 0 then State.RecordExpense(s, lostDep, "invest") end
                p1.boostLeft = 0
                p1.boostDeposit = 0
                p1.boostReward = 0
                forfeited[#forfeited + 1] = w.label .. "(押金没收)"
            elseif (w.roundProgress or 0) > 0 then
                forfeited[#forfeited + 1] = w.label
            end
        end
        p1.windows = {}
        p1.activeWinIdx = 0
        Work.SyncLegacyActivity(s)
    end

    local okOpen = Work.OpenWindow(s, "boost")
    if okOpen and #forfeited > 0 then
        State.Toast("强切抢单！未完一轮收益已清")
    end
    return okOpen
end

function Work.Start(s, key, extraOpts)
    local p1 = s.p1
    if extraOpts and extraOpts.newWindow then
        return Work.OpenWindow(s, key, extraOpts)
    end
    local wins = p1.windows or {}
    for _, w in ipairs(wins) do
        if w.key == "boost" and (w.boostLeft or 0) > 0 and w.key ~= key then
            local lostDep = math.max(0, tonumber(w.boostDeposit) or 40)
            if lostDep > 0 then State.RecordExpense(s, lostDep, "invest") end
            State.Toast("代练中途放弃，押金 ¥" .. lostDep .. " 被扣")
        end
    end
    p1.windows = {}
    p1.activeWinIdx = 0
    if p1.activity == "boost" and (p1.boostLeft or 0) > 0 and key ~= "boost" then
        p1.boostLeft = 0
    end
    return Work.OpenWindow(s, key, extraOpts)
end

function Work.SwitchWindow(s, idx)
    local p1 = s and s.p1
    if not p1 or #(p1.windows or {}) == 0 then return false end
    local cl = math.max(1, math.min(#p1.windows, math.floor(idx or 1)))
    p1.activeWinIdx = cl
    Work.SyncLegacyActivity(s)
    Audio.Play("wb_click")
    State.Bump(s)
    return true
end

function Work.CloseWindow(s, idx)
    local p1 = s and s.p1
    local wins = p1 and p1.windows
    if not wins or #wins == 0 then return false end
    local targetIdx = math.max(1, math.min(#wins, math.floor(idx or p1.activeWinIdx or 1)))
    local w = wins[targetIdx]
    if w and w.key == "boost" and (w.boostLeft or 0) > 0 then
        local lostDep = math.max(0, tonumber(w.boostDeposit) or 40)
        if lostDep > 0 then State.RecordExpense(s, lostDep, "invest") end
        State.Toast("代练单没打完关闭窗口，押金 ¥" .. lostDep .. " 已没收")
        p1.boostLeft = 0
        -- 关窗后释放订单槽位，避免 boostDispatch 残留导致无法再开其他游戏
        p1.boostDispatch = p1.boostDispatch or {}
        p1.boostDispatch.active = nil
        p1.boostDeposit = 0
        p1.boostReward = 0
    elseif w and (w.roundProgress or 0) > 0 then
        State.Toast(string.format("强行中止《%s》(%d/%d分)，本轮未结收益已作废！",
            w.label or "", (w.roundProgress or 0) * 30, (w.roundSlices or 2) * 30))
    else
        State.Toast("已关闭游戏窗口：" .. (w and w.label or ""))
    end
    local closedKey = w and w.key
    table.remove(wins, targetIdx)
    if closedKey then
        relabelSameGameWindows(s, closedKey)
    end
    if #wins == 0 then
        p1.activeWinIdx = 0
    else
        p1.activeWinIdx = math.min(#wins, targetIdx)
    end
    Work.SyncLegacyActivity(s)
    Audio.Play("wb_click")
    State.Bump(s)
    return true
end

function Work.Stop(s)
    local p1 = s.p1
    local forfeitedNames = {}
    for _, w in ipairs(p1.windows or {}) do
        if w.key == "boost" and (w.boostLeft or 0) > 0 then
            local lostDep = math.max(0, tonumber(w.boostDeposit) or 40)
            if lostDep > 0 then State.RecordExpense(s, lostDep, "invest") end
            State.Toast("代练单没打完撤单，押金 ¥" .. lostDep .. " 已没收")
            p1.boostLeft = 0
        elseif (w.roundProgress or 0) > 0 then
            forfeitedNames[#forfeitedNames + 1] = w.label
        end
    end
    if #forfeitedNames > 0 then
        State.Toast("强行结束：" .. table.concat(forfeitedNames, "、") .. " 未打完本轮，本轮收益已作废！")
    end
    if #(p1.windows or {}) == 0 and p1.activity == "boost" and (p1.boostLeft or 0) > 0 then
        local lostDep = math.max(0, tonumber(p1.boostDeposit) or 40)
        if lostDep > 0 then State.RecordExpense(s, lostDep, "invest") end
        State.Toast("代练单没打完撤单，押金 ¥" .. lostDep .. " 已没收")
        p1.boostLeft = 0
        p1.boostDispatch = p1.boostDispatch or {}
        p1.boostDispatch.active = nil
        p1.boostDeposit = 0
        p1.boostReward = 0
    end
    p1.windows = {}
    p1.activeWinIdx = 0
    Work.SyncLegacyActivity(s)
    Audio.Play("wb_click")
    State.Bump(s)
end

function Work.CheckDayJob(s, j)
    if not s or not s.p1 or not j then return false, "状态异常" end
    local p1 = s.p1
    local st = p1.st or {}
    if p1.mustRest then
        return false, "需先休息回满"
    end
    if p1.dayJobDoneDay == s.day then
        return false, "今日已接过"
    end
    local needEn = j.minEn or 35
    local needFu = j.minFu or 25
    local needHe = j.minHe or 30
    local missing = {}
    if (st.en or 0) < needEn then missing[#missing + 1] = string.format("精力≥%d", needEn) end
    if (st.fu or 0) < needFu then missing[#missing + 1] = string.format("饱腹≥%d", needFu) end
    if (st.he or 0) < needHe then missing[#missing + 1] = string.format("健康≥%d", needHe) end
    if #missing > 0 then
        return false, "需" .. table.concat(missing, "/")
    end
    return true, nil
end

function Work.DoDayJob(s, jobId, advanceHoursFn)
    local p1 = s.p1
    if p1.dayJobDoneDay == s.day then
        State.Toast("今天已经跑过一趟日结了，明天再来")
        return false
    end
    for _, j in ipairs(Games.DAY_JOBS) do
        if j.id == jobId then
            local ok, reason = Work.CheckDayJob(s, j)
            if not ok then
                State.Toast((j.name or "日结零工") .. "接不了：" .. (reason or "状态不足"))
                return false
            end
            p1.windows = {}
            p1.activeWinIdx = 0
            p1.activity = nil
            if p1.pcOnline then
                p1.pcOnline = false
                p1.pcSessionMinutes = 0
                p1.pcSessionCost = 0
                p1.nightPass = false
            end
            p1.dayJobDoneDay = s.day
            s.cash = s.cash + j.pay
            p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + j.pay
            State.RecordIncome(s, j.pay, "job")
            Needs.ApplyFx(s, { en = j.en, fu = j.fu, hy = j.hy, mo = -4 })
            if advanceHoursFn then advanceHoursFn(j.hours) end
            Audio.Play("wb_cash")
            State.AddDailyStat(s, "dayJobs", 1)
            State.Float("+¥" .. j.pay, "amber")
            State.Toast(j.name .. "结算 +¥" .. j.pay)
            State.AddLog(s, j.name .. "赚取 ¥" .. j.pay)
            State.Bump(s)
            return true
        end
    end
    return false
end

local function stepOneContext(s, rng, act, win, winEffMul, sameActCount, activeBuddyId, hasSquad)
    local p1 = s.p1
    local eff = Needs.Efficiency(s)
    local seat = Seats.Get(p1.seat)

    local function logFn(msg)
        if win then pushWindowLog(s, win, msg)
        else pushSessionLog(s, msg) end
    end
    local function addGoldYield(val)
        if win then win.sessionGold = (win.sessionGold or 0) + val
        else p1.sessionGold = (p1.sessionGold or 0) + val end
    end
    local function addCashYield(val)
        if win then win.sessionCash = (win.sessionCash or 0) + val
        else p1.sessionCash = (p1.sessionCash or 0) + val end
    end
    local function stopThis()
        if win then win._done = true else p1.activity = nil end
    end

    if win then win.sessionSlices = (win.sessionSlices or 0) + 1
    else p1.sessionSlices = (p1.sessionSlices or 0) + 1 end

    -- 仅当当前窗口的游戏属于当前组队熟人的专精游戏时，才吃满对应组队加成！
    local buddyMul = 1.0
    local buddyBigRedBonus = 0
    local buddyMatched = false
    local buddyTag = ""
    local boomMul = Market.GetGameBoom(s, act)
    local rigMul = (p1.customRig == true) and 1.30 or 1.0
    local boomTag = (boomMul >= 1.12 or boomMul <= 0.86) and string.format("[行情%.2fx]", boomMul) or ""
    local dlCtx = getDailyLucky()
    local dlMods = dlCtx and dlCtx.GetModifiers(s) or nil
    local adYieldMul = CornerAds.GetYieldMul(s)
    local adDropMul = CornerAds.GetDropRateMul(s)
    local dailyYieldMul = (dlCtx and dlCtx.GetGameYieldMul(s, act, Games.Get(act).category) or 1.0) * adYieldMul
    boomMul = boomMul * dailyYieldMul
    local pb = Browser.GetPeripheralBonuses(s)
    if hasSquad and activeBuddyId and Npcs.BuddyMatchesGame(activeBuddyId, act) then
        local bCfg = Npcs.BUDDIES[activeBuddyId]
        if bCfg then
            buddyMatched = true
            buddyMul = 1.0 + (bCfg.squadBonus or 0.22)
            buddyBigRedBonus = bCfg.bigRedBonus or 0
            buddyTag = string.format("[%s组队+%d%%]", bCfg.name, math.floor((bCfg.squadBonus or 0.22) * 100))
        end
    end

    -- 一轮制承诺（窗体模式）：必须打满一整轮(60分/90分)才结算本轮全部收益，半途强切/关闭作废！
    local roundMul = 1
    if win and act ~= "boost" then
        local rSlices = win.roundSlices or (Games.Get(act).roundSlices or 2)
        win.totalMin = win.totalMin or (rSlices * 30)
        win.roundProgress = (win.roundProgress or 0) + 1
        if win.roundProgress < rSlices then
            win.elapsedMin = math.max(win.elapsedMin or 0, win.roundProgress * 30)
            logFn(string.format("本轮 %d/%d分（满轮结算）", win.roundProgress * 30, rSlices * 30))
            return
        end
        win.roundProgress = 0
        win.elapsedMin = 0
        roundMul = rSlices
        GameAlgoService.NewUserPoint(GameAlgoService.POINTS.FINISH_FIRST_ROUND, { game_key = act })
    end

    if act == "gold" then
        -- 特色1：替老板代肝——抛开金价波动，出币量极其稳定（±5%极小波动），多开不漏收益
        local _, wanH = Work.GoldPerHour(s)
        local g = wanH * 0.5 * roundMul * (0.95 + rng:Next() * 0.10) * buddyMul * (winEffMul or 1.0) * dailyYieldMul
        if buddyMatched then
            local baseG = g / buddyMul
            p1.buddyBonusEarned = (p1.buddyBonusEarned or 0) + (g - baseG) * Market.GetPrice(s, "gold")
        end
        Market.AddCurrency(s, "gold", g)
        State.RecordGoldEarned(s, "gold", g)
        addGoldYield(g)
        gainSkill(p1, "gold", 1.1, s)
        checkSkillFameMilestone(s, "gold")
        if roundMul > 1 then Skills.AddStat(s, "roundsDone", 1) end
        State.Float(string.format("+%.1f万无色币", g), "amber")
        if win and roundMul > 1 then
            State.Toast(string.format("毒奶粉本轮满结 +%.1f万", g))
        end
        setPendingVisualDrop(win, roundMul > 1 and "purple" or "blue",
            "深渊无色结晶堆",
            string.format("+%.1f万", g),
            "Textures/ui_hd/market/mkt_dnf_mythic.png",
            roundMul > 1 and "整轮打满出货!" or "稳定搬砖入账")
        logFn(string.format("代肝通关 +%.1f万无色金币 %s %s", g, boomTag, buddyTag))

        -- 多开封号极轻风控（替客户上号更稳，仅重度多开偶遇）
        local baseBan = (p1.dualOpen and seat.dualAllowed) and 0.008 or 0.001
        if (sameActCount or 1) >= 2 then baseBan = baseBan * (1 + 0.45 * (sameActCount - 1)) end
        if p1.banWaveDays > 0 then baseBan = baseBan * 4.5 end
        if p1.strongLearned then baseBan = baseBan * 0.65 end
        if p1.gear.dualBox then baseBan = baseBan * 0.85 end
        baseBan = baseBan * Skills.BanRiskMul(s)
        local curAld = Market.GetWallet(s, "gold")
        if curAld >= 5 and rng:Next() < baseBan then
            local lost = curAld * 0.38
            Market.AddCurrency(s, "gold", -lost)
            p1.banCount = (p1.banCount or 0) + 1
            p1.st.mo = State.Clamp(p1.st.mo - 10)
            Audio.Play("wb_alert")
            State.Float("客户号被制裁!", "red")
            State.Toast(string.format("不好！有个客户号触发检测，扣减 %.1f万无色金币", lost))
            State.AddLog(s, "代肝途中一单遭检测损失部分金币")
            logFn(string.format("警报！触发检测机制，扣减 %.1f万无色金币", lost))
        end

    elseif act == "raid" then
        -- 特色2：八宝粥行动——3档入场门票 + 熟能生巧撤离 + 实体大红进藏品包（可囤可抛）
        local sk = p1.skill.raid or 5
        local tiers = Games.RAID_TIERS or {}
        local reqTierIdx = math.max(1, math.min(math.max(1, #tiers), math.floor(tonumber(p1.raidTier) or 1)))
        local tierCfg = tiers[reqTierIdx] or tiers[1] or {
            id = 1, name = "裸跑", cost = 0, baseWinRate = 0.70, baseRedProb = 0.01, redMul = 8, baseYieldMul = 0.95, failLoseLoot = false,
        }
        local entryCost = math.floor((tierCfg.cost or 0) * math.min(1.0, roundMul / 2.0) + 0.5)
        if entryCost > 0 then
            if (s.cash or 0) >= entryCost then
                s.cash = s.cash - entryCost
                State.RecordExpense(s, entryCost, "raid", tierCfg.name .. "入场票")
            else
                tierCfg = tiers[1] or tierCfg
                entryCost = 0
                logFn("现金不足门票费，自动按【" .. (tierCfg.name or "裸跑") .. "】入场")
            end
        end

        local gearBonus = (p1.gear.mouse and 0.06 or 0) + (pb.raidWinBonus or 0)
        local kshenBuff = (p1.phoneBuffs and (p1.phoneBuffs.kshenSlices or 0) > 0)
        local winRate = math.min(0.90,
            (tierCfg.baseWinRate or 0.70)
            * (1.0 + sk * 0.002 + gearBonus * 0.5 + (kshenBuff and 0.05 or 0))
            * (0.88 + 0.12 * eff)
            * math.min(1.08, seat.techBonus or 1.0))
        gainSkill(p1, "raid", 1.25, s)
        checkSkillFameMilestone(s, "raid")

        local goldCashH = select(1, Work.GoldPerHour(s, true)) or 18
        local raidPrice = math.max(0.5, Market.GetPrice(s, "raid"))
        local skillRaidMul = 0.85 + (sk / 100.0) * 0.30

        if rng:Next() < winRate then
            local targetCash = goldCashH * 2.45 * (roundMul / 2.0) * (tierCfg.baseYieldMul or 1.0)
                * skillRaidMul * buddyMul * (winEffMul or 1.0) * (0.88 + rng:Next() * 0.24) * dailyYieldMul
            local baseWan = targetCash / raidPrice
            Skills.AddStat(s, "roundsDone", 1)

            local bigRedChance = math.min(0.32,
                (tierCfg.baseRedProb or 0.01)
                * (1.0 + sk * 0.004 + buddyBigRedBonus * 3.0 + (kshenBuff and 0.25 or 0) + ((dlMods and dlMods.dropLuck) or 0) * 1.2)
                * math.max(0.5, math.min(1.5, roundMul * 0.7))
                * adDropMul)
            local bigRed = rng:Next() < bigRedChance
            if bigRed then
                local redIcons = {
                    ["非洲之心"]   = "Textures/ui_hd/market/mkt_raid_heart.png",
                    ["满改纯金条"] = "Textures/ui_hd/market/mkt_raid_goldbar.png",
                    ["海洋之泪"]   = "Textures/ui_hd/market/mkt_raid_heart.png",
                    ["复苏呼吸机"] = "Textures/ui_hd/market/mkt_raid_goldbar.png",
                    ["曼德尔超算核"] = "Textures/ui_hd/gear/gear_box_gpu.png",
                    ["机械金表"]   = "Textures/ui_hd/icons/cash.png",
                    ["军用加密盘"] = "Textures/ui_hd/gear/gear_keyboard.png",
                    ["黑鹰匕首"]   = "Textures/ui_hd/market/mkt_priv_blade.png",
                    ["鎏金王冠"]   = "Textures/ui_hd/market/mkt_priv_crown.png",
                    ["热成像仪"]   = "Textures/ui_hd/gear/gear_mouse.png",
                    ["黑金印章"]   = "Textures/ui_hd/icons/achieve.png",
                    ["量子密钥"]   = "Textures/ui_hd/market/mkt_dnf_mythic.png",
                }
                local items = Games.RAID_BIG_REDS or { "非洲之心" }
                local itemName = items[math.floor(rng:Next() * #items) + 1] or "非洲之心"
                local itemIcon = redIcons[itemName] or "Textures/ui_hd/market/mkt_raid_heart.png"
                local redVal = math.floor(math.max(18, goldCashH) * (tierCfg.redMul or 8) * (0.94 + rng:Next() * 0.14) + 0.5)

                ItemMarket.AddBigRed(s, itemName, itemIcon, redVal)
                local colRes = Collection.Record(s, itemName, redVal)
                s.achievements.big_red = true
                Skills.AddStat(s, "bigReds", 1)
                State.RecordBigRed(s)
                Audio.Play("wb_mythic")
                State.Float("★摸出大红!", "amber")
                State.Toast(string.format("摸出大红【%s】入袋!", itemName))
                State.AddLog(s, string.format("[%s]摸出实体大红【%s】估值¥%d + %.1f万撤离金",
                    tierCfg.name or "摸金", itemName, redVal, baseWan))
                State.PushSurpriseCard({
                    header = (colRes and colRes.isNew) and "绝世大红" or "摸金出大红",
                    name = itemName,
                    icon = itemIcon,
                    tier = "red",
                    estCash = redVal,
                    isNew = (colRes and colRes.isNew == true),
                    subText = "已存入藏品袋",
                })
                setPendingVisualDrop(win, "red", itemName, string.format("估值¥%d", redVal),
                    itemIcon, "大红已装入藏品袋!")
                logFn(string.format("★[%s]摸出大红【%s】估值¥%d + %.1f万！%s",
                    tierCfg.name or "摸金", itemName, redVal, baseWan, buddyTag))
            else
                Audio.Play("wb_cash")
                State.Float(string.format("+%.1f万摸金币", baseWan), "amber")
                setPendingVisualDrop(win, "purple", "摸金撤离战利盒", string.format("+%.1f万", baseWan),
                    "Textures/ui_hd/market/mkt_raid_goldbar.png", "成功摸金撤离!")
                logFn(string.format("[%s]搜刮撤离 +%.1f万(熟%.0f) %s",
                    tierCfg.name or "摸金", baseWan, p1.skill.raid, buddyTag))
            end
            if buddyMatched then
                local baseG = baseWan / buddyMul
                p1.buddyBonusEarned = (p1.buddyBonusEarned or 0) + (baseWan - baseG) * raidPrice
            end
            Market.AddCurrency(s, "raid", baseWan)
            State.RecordGoldEarned(s, "raid", baseWan)
            addGoldYield(baseWan)
            p1.st.mo = State.Clamp(p1.st.mo + 3)
        else
            p1.st.mo = State.Clamp(p1.st.mo - (tierCfg.failLoseLoot and 5 or 3))
            Audio.Play("wb_alert")
            State.Float("撤离失败", "red")
            State.Toast(tierCfg.failLoseLoot and "满配全损成盒，本轮无收益" or "撤离失败，本轮无收益")
            logFn(string.format("[%s]撤离遇伏！熟练度+%.1f", tierCfg.name or "摸金", p1.skill.raid - sk))
        end

    elseif act == "boost" then
        -- 特色3：农药峡谷——纯现金企聊派单，单价随老板波动；高价包赔单赢暴赚、完不成扣押金
        local rSlices = (win and win.roundSlices) or 4
        local left = ((win and win.boostLeft) or p1.boostLeft or 0) - 1
        if win then
            win.boostLeft = left
            win.elapsedMin = math.max(win.elapsedMin or 0, math.max(0, rSlices - left) * 30)
        else
            p1.boostLeft = left
        end
        gainSkill(p1, "boost", 1.0, s)
        checkSkillFameMilestone(s, "boost")
        if win and win.managedByCrewOrder then
            if left > 0 then
                logFn(string.format("企聊代练连打中 剩%d分钟交单 %s", left * 30, buddyTag))
            else
                logFn("本单局内打满，交由订单中心结算")
            end
        elseif left > 0 then
            logFn(string.format("巅峰上分连打中 剩%d分钟交单 %s", left * 30, buddyTag))
        else
            local dep = (win and win.boostDeposit) or p1.boostDeposit or 40
            local rew = (win and win.boostReward) or p1.boostReward or 32
            local tier = (win and win.boostTier) or p1.boostTier or "normal"
            local orderTitle = (win and (win.orderTitle or win.modeName)) or "农药急单"
            local winRate = Work.CalcBoostWinRate(s, win or p1, buddyMatched)
            local winPct = math.floor(winRate * 100 + 0.5)
            local function pushFeijieLog(msg)
                if not p1.phoneLogs then return end
                p1.phoneLogs.feijie = p1.phoneLogs.feijie or {}
                local list = p1.phoneLogs.feijie
                list[#list + 1] = { from = "sys", text = msg }
                while #list > 10 do table.remove(list, 1) end
            end
            if rng:Next() < winRate then
                local rawPay = rew + math.floor((p1.skill.boost or 5) * 0.28)
                rawPay = math.floor(rawPay * Skills.BoostPayMul(s) * boomMul * rigMul * Needs.PACE_YIELD_MUL * Needs.GetMoodBonusMul(s) + 0.5)
                if tier == "whale" or tier == "gamble" or (p1.phoneBuffs and p1.phoneBuffs.feijieBoostOrder) then
                    rawPay = math.floor(rawPay * Skills.BossOrderMul(s) + 0.5)
                end
                Skills.AddStat(s, "roundsDone", 1)
                Skills.AddStat(s, "ordersSelfDone", 1)
                State.AddFame(s, tier == "gamble" and 5 or (tier == "whale" and 4 or 3))
                local feijieExtra = ""
                if p1.phoneBuffs and p1.phoneBuffs.feijieBoostOrder then
                    rawPay = math.floor(rawPay * 1.30 + 0.5)
                    p1.phoneBuffs.feijieBoostOrder = false
                    feijieExtra = " [飞姐加价单+30%]"
                end
                local pay = math.floor(rawPay * buddyMul * (winEffMul or 1.0))
                if buddyMatched then
                    p1.buddyBonusEarned = (p1.buddyBonusEarned or 0) + (pay - math.floor(rawPay * (winEffMul or 1.0)))
                end
                local total = dep + pay
                s.cash = s.cash + total
                addCashYield(pay)
                p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + pay
                State.RecordIncome(s, pay, "boost")
                if pay > 0 then GameAlgoService.NewUserPoint(GameAlgoService.POINTS.FIRST_INCOME, { amount = pay }) end
                State.runtime.pendingOrderResult = {
                    kind = "boost",
                    win = true,
                    tier = tier,
                    title = orderTitle,
                    deposit = dep,
                    reward = pay,
                    totalReturned = total,
                    winPct = winPct,
                    note = "押金已全额退还，佣金已到账",
                }
                State.AddLog(s, string.format("《农药》%s 完单！退押¥%d 赚¥%d", orderTitle, dep, pay))
                pushFeijieLog(string.format("结单成功【%s】：退押¥%d + 佣金¥%d = 到账¥%d", orderTitle, dep, pay, total))
                if tier == "gamble" then
                    if not Needs.IsMoodFrozen(s) then p1.st.mo = State.Clamp(p1.st.mo + 14) end
                    Audio.Play("wb_bigdrop")
                    State.Float("硬单大胜 +¥" .. pay, "gold")
                    State.Toast("包赔硬单大胜 +¥" .. pay)
                    logFn(string.format("包赔硬单上分！退押¥%d 赚¥%d%s %s", dep, pay, feijieExtra, buddyTag))
                elseif tier == "whale" then
                    if not Needs.IsMoodFrozen(s) then p1.st.mo = State.Clamp(p1.st.mo + 9) end
                    Audio.Play("wb_cash")
                    State.Float("大老板结账 +¥" .. pay, "gold")
                    State.Toast("大老板结账 +¥" .. pay)
                    logFn(string.format("大老板结账 +¥%d%s %s", pay, feijieExtra, buddyTag))
                else
                    if not Needs.IsMoodFrozen(s) then p1.st.mo = State.Clamp(p1.st.mo + 6) end
                    Audio.Play("wb_cash")
                    State.Float("完单+¥" .. pay, "amber")
                    State.Toast("完单净赚 +¥" .. pay)
                    logFn(string.format("推爆水晶！赚 +¥%d%s %s", pay, feijieExtra, buddyTag))
                end
                setPendingVisualDrop(win, tier == "gamble" and "gold" or (tier == "whale" and "purple" or "blue"),
                    tier == "gamble" and "包赔硬单完结" or "推爆水晶赏金",
                    "+¥" .. pay,
                    tier == "gamble" and "Textures/ui_hd/market/mkt_cs_dlore.png" or "Textures/ui_hd/icons/cash.png",
                    "Boss老板痛快结账!")
            else
                if dep > 0 then
                    State.RecordExpense(s, dep, "invest")
                end
                State.runtime.pendingOrderResult = {
                    kind = "boost",
                    win = false,
                    tier = tier,
                    title = orderTitle,
                    deposit = dep,
                    reward = 0,
                    totalReturned = 0,
                    winPct = winPct,
                    note = "冲分未达标，所交押金已赔付不退",
                }
                State.AddLog(s, string.format("《农药》%s 翻车，押金¥%d 已赔付", orderTitle, dep))
                pushFeijieLog(string.format("结单失败【%s】：未达标，押金¥%d 已赔付不退", orderTitle, dep))
                State.AddFame(s, tier == "gamble" and -5 or -3)
                if tier == "gamble" then
                    if not Needs.IsMoodFrozen(s) then p1.st.mo = State.Clamp(p1.st.mo - 18) end
                    Audio.Play("wb_alert")
                    State.Float("罚没押金 -¥" .. dep, "red")
                    State.Toast("硬单翻车赔押 -¥" .. dep)
                    logFn(string.format("硬单翻车！罚没押金 -¥%d", dep))
                else
                    if not Needs.IsMoodFrozen(s) then p1.st.mo = State.Clamp(p1.st.mo - 12) end
                    Audio.Play("wb_alert")
                    State.Float("掉星扣押", "red")
                    State.Toast("翻车赔押 -¥" .. dep)
                    logFn(string.format("连跪翻车！赔押 -¥%d", dep))
                end
            end
            stopThis()
        end

    elseif act == "companion" then
        -- 特色4：比心连麦——0粉冷启动几乎无收益，靠心情与开麦攒粉丝后循序渐进迎来打赏暴涨！
        if (not Needs.IsMoodFrozen(s)) and p1.st.mo < 30 then
            stopThis()
            State.Toast("心情跌破30，声音太丧无法继续语音连麦")
            logFn("心情见底嗓子哑了，暂停连麦接单")
            return
        end
        gainSkill(p1, "companion", 0.85, s)
        checkSkillFameMilestone(s, "companion")
        local fans = p1.companionFans or 0
        local effMo = Needs.IsMoodFrozen(s) and 50 or (p1.st.mo or 50)
        local moodFactor = math.max(0, (effMo - 40) / 60.0)
        local bossBuff = (p1.phoneBuffs and (p1.phoneBuffs.bossladySlices or 0) > 0)
        local haogeBuff = (p1.phoneBuffs and (p1.phoneBuffs.haogeSlices or 0) > 0)

        -- 涨粉（核心成长轴）：0->100粉需约8~10小时积累，500粉需数天苦熬
        local fanMul = (0.85 + moodFactor * 0.50)
            * (p1.gear.headset and 1.25 or 1.0)
            * (bossBuff and 1.40 or 1.0)
            * (haogeBuff and 1.60 or 1.0)
            * (1.0 + (pb.compBonus or 0))
            * (fans >= 1500 and 1.25 or (fans >= 500 and 1.15 or 1.0))
            * Skills.FanGainMul(s)
        if roundMul > 1 then Skills.AddStat(s, "roundsDone", 1) end
        local fanGain = math.max(3, math.floor((4 + rng:Next() * 3 + (p1.skill.companion or 5) * 0.04) * fanMul * roundMul + 0.5))
        p1.companionFans = fans + fanGain
        local newFans = p1.companionFans
        local fanTier = math.floor(newFans / 200)
        if fanTier > (p1.fansFameTier or 0) then
            p1.fansFameTier = fanTier
            State.AddFame(s, 2)
            State.Float("连麦涨粉 · 名气+2", "amber")
        end

        -- 分阶梯打赏收益（前期0~99粉几乎赚不到钱，100+微利，500+可观，2000+迎来爆红打赏）
        local basePay, tip = 0, 0
        local haogeRocket = false
        local colMul = 1.0 + (Collection.GetYieldBonus(s) or 0)
        local compCashMul = boomMul * rigMul * (1.0 + (pb.compBonus or 0)) * colMul * Needs.PACE_YIELD_MUL * Needs.GetMoodBonusMul(s)
        if fans < 100 then
            basePay = (rng:Next() < (0.35 * roundMul)) and math.floor(2 * roundMul * compCashMul + 0.5) or 0
            if rng:Next() < ((0.06 + moodFactor * 0.04) * roundMul) then
                tip = math.floor((3 + rng:Next() * 3) * compCashMul)
            end
        elseif fans < 500 then
            basePay = math.floor((4 + rng:Next() * 2.5) * roundMul * (0.85 + 0.15 * eff) * buddyMul * (winEffMul or 1.0) * compCashMul)
            local tc = (0.10 + moodFactor * 0.06 + (p1.gear.headset and 0.05 or 0) + (buddyMatched and 0.05 or 0)) * math.min(1.6, roundMul)
            if rng:Next() < tc then
                tip = math.floor((6 + rng:Next() * 7) * roundMul * (winEffMul or 1.0) * compCashMul)
            end
        elseif fans < 2000 then
            basePay = math.floor((8 + rng:Next() * 3.5) * roundMul * (0.85 + 0.15 * eff) * buddyMul * (winEffMul or 1.0) * compCashMul)
            local tc = (0.15 + moodFactor * 0.08 + (p1.gear.headset and 0.06 or 0) + (buddyMatched and 0.06 or 0)) * math.min(1.6, roundMul)
            if rng:Next() < tc then
                tip = math.floor((12 + rng:Next() * 14) * roundMul * (winEffMul or 1.0) * compCashMul)
            end
        else
            basePay = math.floor((13 + rng:Next() * 5) * roundMul * (0.85 + 0.15 * eff) * buddyMul * (winEffMul or 1.0) * compCashMul)
            local tc = (0.18 + moodFactor * 0.10 + (p1.gear.headset and 0.06 or 0) + (buddyMatched and 0.08 or 0)) * math.min(1.6, roundMul)
            if rng:Next() < tc then
                tip = math.floor((25 + rng:Next() * 40) * roundMul * (winEffMul or 1.0) * compCashMul)
            end
        end
        if haogeBuff and newFans >= 120 then
            local slicesLeft = (p1.phoneBuffs and p1.phoneBuffs.haogeSlices) or 0
            local mustGive = (slicesLeft <= 2) and not (p1.phoneBuffs and p1.phoneBuffs.haogeRocketGiven)
            if mustGive or (rng and rng:Next() < 0.45) then
                local bonus = (newFans >= 2000) and 168 or ((newFans >= 500) and 98 or 48)
                tip = tip + bonus
                haogeRocket = true
                if p1.phoneBuffs then p1.phoneBuffs.haogeRocketGiven = true end
            end
        end

        local totalGain = basePay + tip
        if buddyMatched and basePay > 0 then
            p1.buddyBonusEarned = (p1.buddyBonusEarned or 0) + math.floor(basePay * (1 - 1 / buddyMul) + 0.5)
        end
        if totalGain > 0 then
            s.cash = s.cash + totalGain
            addCashYield(totalGain)
            p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + totalGain
            State.RecordIncome(s, totalGain, "companion")
            if totalGain > 0 then GameAlgoService.NewUserPoint(GameAlgoService.POINTS.FIRST_INCOME, { amount = totalGain }) end
        end
        p1.st.mo = State.Clamp(p1.st.mo - 1.8)
        s.npcs.bosslady.trust = State.Clamp((s.npcs.bosslady.trust or 10) + 1)
        Audio.Play(haogeRocket and "wb_bigdrop" or "wb_cash")

        if haogeRocket then
            State.Float("豪哥刷火箭 +¥" .. totalGain, "amber")
            State.Toast(string.format("榜一大哥·豪哥空降直播间连刷火箭！打赏 +¥%d（粉+%d→%d）", totalGain, fanGain, newFans))
            setPendingVisualDrop(win, "gold", "榜一·豪哥火箭雨", "+¥" .. totalGain,
                "Textures/ui_hd/pc/sprites/spr_comp_rocket.png", "豪哥空降刷火箭!")
            logFn(string.format("★ 豪哥空降刷火箭 +¥%d！涨粉+%d（共%d粉）", totalGain, fanGain, newFans))
        elseif tip > 0 then
            State.Float("+¥" .. totalGain .. " 粉+" .. fanGain, "amber")
            setPendingVisualDrop(win, "purple", "水友重磅打赏", "+¥" .. totalGain,
                "Textures/ui_hd/market/mkt_priv_crown.png", "直播间氛围拉满!")
            logFn(string.format("水友打赏 +¥%d（共+¥%d）涨粉+%d（%d粉）%s", tip, totalGain, fanGain, newFans, buddyTag))
        elseif totalGain > 0 then
            State.Float("+¥" .. totalGain .. " 粉+" .. fanGain, "cyan")
            logFn(string.format("语音开麦半小时 收入+¥%d · 涨粉+%d（累计%d粉）%s", totalGain, fanGain, newFans, buddyTag))
        else
            State.Float("粉丝+" .. fanGain, "cyan")
            logFn(string.format("冷启动攒人气 · 涨粉+%d（累计%d/100粉起单）", fanGain, newFans))
        end

    elseif act == "private" then
        -- 特色5：一刀999·贪玩怀旧服——入驻¥800进服高爆元宝支持双开，开服第2天起随时跑路
        local firstPrivWin = nil
        for _, w0 in ipairs(p1.windows or {}) do
            if w0.key == "private" then firstPrivWin = w0; break end
        end
        local subMul = ((sameActCount or 1) >= 2 and win and firstPrivWin and win ~= firstPrivWin) and 0.85 or 1.0
        local skBonus = 1 + (p1.skill.private or 0) * 0.003
        local colMul = 1.0 + (Collection.GetYieldBonus(s) or 0)
        local wan = (11 + rng:Next() * 8) * roundMul * skBonus * eff * rigMul * buddyMul * boomMul * (winEffMul or 1.0) * subMul * colMul * Needs.PACE_YIELD_MUL
        gainSkill(p1, "private", 0.80, s)
        checkSkillFameMilestone(s, "private")
        Market.AddCurrency(s, "private", wan)
        State.RecordGoldEarned(s, "private", wan)
        addGoldYield(wan)
        State.Float(string.format("+%.1f万贪玩元宝", wan), "amber")
        if win and roundMul > 1 then
            State.Toast(string.format("一刀999本轮满结 +%.1f万", wan))
        end
        setPendingVisualDrop(win, "purple", "沙城教主战利柱", string.format("+%.1f万", wan),
            "Textures/ui_hd/market/mkt_priv_blade.png", "满地光柱叮当响!")
        logFn(string.format("挂机狂爆 +%.1f万贪玩元宝（记得勤出金防跑路）", wan))
        if (p1.privateDays or 0) >= 2 and rng:Next() < 0.055 then
            p1.privateInvest = 0
            p1.privateDays = 0
            p1.privateBonus = false
            p1.privateRugged = true
            for _, w in ipairs(p1.windows or {}) do
                if w.key == "private" then w._done = true end
            end
            if not win then p1.activity = nil end
            local lostPriv = Market.GetWallet(s, "private") * 0.75
            Market.AddCurrency(s, "private", -lostPriv)
            p1.st.mo = State.Clamp(p1.st.mo - 25)
            Audio.Play("wb_alert")
            State.Toast("坏了！《一刀999》关服跑路，元宝全打水漂！")
            State.AddLog(s, "《一刀999·贪玩》怀旧服突然关服跑路，被上了一课")
            logFn("服务器断开连接！黑心GM连夜卷款跑路！")
        end

    elseif act == "account" then
        -- 特色6：梦幻按开买号——每开 ¥1,160（五开合计 ¥5,800），日常稳产 + 低频高值极品神装(2.5%/轮 · ¥960~2,040)
        local sk = p1.skill.account or 5
        local colMul = 1.0 + (Collection.GetYieldBonus(s) or 0)
        local basePay = (12.5 + sk * 0.11) * roundMul * seat.eff * eff * rigMul * buddyMul * boomMul * (winEffMul or 1.0) * (0.90 + rng:Next() * 0.20) * colMul * Needs.PACE_YIELD_MUL
            * State.FarmingMultiplier("account", sk)
        local cashPay = math.floor(basePay + 0.5)
        gainSkill(p1, "account", 0.90, s)
        checkSkillFameMilestone(s, "account")

        local rareChance = math.min(0.12, 0.025 * math.min(1.0, roundMul / 2.0) * adDropMul)
        local luckyDrop = rng:Next() < rareChance
        local rareBonus = 0
        if luckyDrop then
            rareBonus = math.floor((960 + rng:Next() * 1080) * colMul * Needs.PACE_YIELD_MUL + 0.5)
            local rarePool = {
                { name = "130级无级别限制武器", icon = "Textures/ui_hd/market/mkt_cbg_blade_god.png" },
                { name = "高级必杀兽诀",       icon = "Textures/ui_hd/market/mkt_dnf_mythic.png" },
                { name = "双加高伤简易铠甲",   icon = "Textures/ui_hd/market/mkt_cbg_armor.png" },
                { name = "三法伤灵饰",         icon = "Textures/ui_hd/market/mkt_cbg_ring.png" },
                { name = "暗金龙鳞刀",         icon = "Textures/ui_hd/market/mkt_cs_dlore.png" },
                { name = "特级麻痹宝戒",       icon = "Textures/ui_hd/market/mkt_priv_ring.png" },
            }
            local picked = rarePool[math.floor(rng:Next() * #rarePool) + 1] or rarePool[1]
            local rareName, rareIcon = picked.name, picked.icon
            local colRes = Collection.Record(s, rareName, rareBonus)
            State.runtime.chapterBanner = {
                title = "★ 梦幻五开出极品！",
                subtitle = string.format("喜提【%s】藏宝楼秒出 +¥%d！", rareName, rareBonus),
                t = 4.2,
            }
            Audio.Play("wb_bigdrop")
            State.Toast(string.format("喜提【%s】+¥%d!", rareName, rareBonus))
            State.AddLog(s, string.format("《梦幻东游》掉落【%s】售出 ¥%d", rareName, rareBonus))
            State.PushSurpriseCard({
                header = (colRes and colRes.isNew) and "梦幻神装" or "五开出神装",
                name = rareName,
                icon = rareIcon,
                tier = "gold",
                estCash = rareBonus,
                isNew = (colRes and colRes.isNew == true),
                subText = "藏宝楼已瞬结到账",
            })
            setPendingVisualDrop(win, "gold", rareName, "+¥" .. rareBonus,
                rareIcon, "五开鉴定出绝世神装!")
            logFn(string.format("★ 喜提【%s】暴赚 +¥%d！（常规 +¥%d）", rareName, rareBonus, cashPay))
        else
            Audio.Play("wb_cash")
            State.Float("+¥" .. cashPay, "green")
            setPendingVisualDrop(win, "purple", "五开副本极品盒", "+¥" .. cashPay,
                "Textures/ui_hd/market/mkt_cbg_armor.png", "藏宝楼稳稳出货!")
            logFn(string.format("五开抓鬼师门高额回报 +¥%d(熟%.0f)", cashPay, p1.skill.account))
        end

        local totalCash = cashPay + rareBonus
        s.cash = s.cash + totalCash
        addCashYield(totalCash)
        p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + totalCash
        State.RecordIncome(s, totalCash, "account")
        if totalCash > 0 then GameAlgoService.NewUserPoint(GameAlgoService.POINTS.FIRST_INCOME, { amount = totalCash }) end
    elseif Games.Get(act).category == "arcade" then
        -- 经典代打现金单（6款经典玩法挂机结算 + 手操高倍率加赏）
        local ag = Games.Get(act)
        local sk = p1.skill[act] or 5
        local colMul = 1.0 + (Collection.GetYieldBonus(s) or 0)
        local basePay = (11.5 + sk * 0.14) * roundMul * seat.eff * eff * rigMul * buddyMul * boomMul * (winEffMul or 1.0) * (0.90 + rng:Next() * 0.20) * colMul * Needs.PACE_YIELD_MUL
        local cashPay = math.max(2, math.floor(basePay + 0.5))
        gainSkill(p1, act, 0.95, s)
        checkSkillFameMilestone(s, act)
        Skills.AddStat(s, "roundsDone", 1)

        local bonusCash = 0
        if rng:Next() < 0.12 then
            bonusCash = math.floor((16 + rng:Next() * 18) * Needs.PACE_YIELD_MUL + 0.5)
        end
        local totalCash = cashPay + bonusCash
        s.cash = s.cash + totalCash
        addCashYield(totalCash)
        p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + totalCash
        State.RecordIncome(s, totalCash, act)
        if totalCash > 0 then GameAlgoService.NewUserPoint(GameAlgoService.POINTS.FIRST_INCOME, { amount = totalCash }) end
        Audio.Play(bonusCash > 0 and "wb_bigdrop" or "wb_cash")
        State.Float(string.format("+¥%d %s", totalCash, ag.short or "代打"), bonusCash > 0 and "gold" or "green")
        setPendingVisualDrop(win, bonusCash > 0 and "gold" or "purple",
            bonusCash > 0 and "老板加赏红包" or ((ag.short or "经典代打") .. "结单"),
            "+¥" .. totalCash,
            "Textures/" .. (ag.icon or "ui_hd/icons/cash.png"),
            bonusCash > 0 and "高分交单老板额外打赏!" or "现金单稳稳入账!")
        logFn(string.format("代打交单 +¥%d%s (熟%.0f) %s %s",
            totalCash, bonusCash > 0 and ("(含赏¥" .. bonusCash .. ")") or "", p1.skill[act] or sk, boomTag, buddyTag))
    end
end

function Work.AdvanceBoostOrderOneStep(s, win, winBonus, rng, clearedLane)
    local p1 = s and s.p1
    if not p1 or not win or win.key ~= "boost" or win._done then
        return { finished = false, leftSlices = 0, winPct = 78 }
    end
    local activeBuddyId = p1.activeBuddy
    local hasSquad = (p1.buddySlicesLeft or 0) > 0 and (activeBuddyId ~= nil)
    local bonus = winBonus or 0
    if win.managedByCrewOrder then
        local ao = nil
        if p1.crew and p1.crew.acceptedOrders then
            for _, cand in ipairs(p1.crew.acceptedOrders) do
                if cand.uid == win.managedByCrewOrder then ao = cand; break end
            end
        end
        if ao and ao.status == "running" and ao.runner == "self" then
            if ao.seriesDay and clearedLane and (ao.elapsed or 0) < ao.duration then ao.manualClear = true end
            ao.baseWinRate = math.min(0.98, (ao.baseWinRate or 0.78) + bonus)
            win.boostBaseWinRate = ao.baseWinRate
            local dur = ao.duration or 60
            ao.elapsed = math.min(dur, (ao.elapsed or 0) + 30)
            win.elapsedMin = ao.elapsed
            local leftS = math.max(0, math.ceil((dur - ao.elapsed) / 30))
            win.boostLeft = leftS
            local wp = math.floor(Work.CalcOrderWinRate(s, ao, hasSquad) * 100 + 0.5)
            return { finished = (ao.elapsed >= dur), leftSlices = leftS, winPct = wp }
        end
        return { finished = true, leftSlices = 0, winPct = 0 }
    end
    win.boostBaseWinRate = math.min(0.98, (win.boostBaseWinRate or 0.78) + bonus)
    p1.boostBaseWinRate = win.boostBaseWinRate
    local rollRng = rng or { Next = function() return math.random() end }
    stepOneContext(s, rollRng, "boost", win, 1.0, 1, activeBuddyId, hasSquad)
    local finished = (win._done == true)
    local wins = p1.windows or {}
    for i = #wins, 1, -1 do
        if wins[i]._done then table.remove(wins, i) end
    end
    Work.SyncLegacyActivity(s)
    local wp = math.floor(Work.CalcBoostWinRate(s, win, hasSquad) * 100 + 0.5)
    return { finished = finished, leftSlices = math.max(0, win.boostLeft or 0), winPct = wp }
end

function Work.StepSlice(s, rng, allowRandomEvents)
    local p1 = s.p1
    if p1.sleeping then return end

    local activeBuddyId = p1.activeBuddy
    local hasSquad = (p1.buddySlicesLeft or 0) > 0 and (activeBuddyId ~= nil)

    local wins = p1.windows or {}
    if #wins == 0 then
        if not p1.activity then return end
        stepOneContext(s, rng, p1.activity, nil, 1.0, 1, activeBuddyId, hasSquad)
    else
        local winEffMul = Work.WindowEfficiency(s)
        local counts = {}
        for _, w in ipairs(wins) do
            counts[w.key] = (counts[w.key] or 0) + 1
        end
        local manualSkipKey = ManualPlay.IsActive() and ManualPlay.GetKey() or nil
        local skippedOneManual = false
        for _, w in ipairs(wins) do
            if not w._done then
                if manualSkipKey and not skippedOneManual and w.key == manualSkipKey then
                    skippedOneManual = true
                else
                    stepOneContext(s, rng, w.key, w, winEffMul, counts[w.key] or 1, activeBuddyId, hasSquad)
                end
            end
        end
        for i = #wins, 1, -1 do
            if wins[i]._done then
                table.remove(wins, i)
            end
        end
        local seat = Seats.Get(p1.seat)
        local dlS = getDailyLucky()
        local antiLag = dlS and (dlS.GetModifiers(s).antiLag == true) or false
        if p1.customRig or not seat.lagProne or antiLag then
            p1.memLoad = 0
            p1.hallLagActive = false
        elseif #wins >= 1 and not p1.hallLagActive then
            local pbSlice = Browser.GetPeripheralBonuses(s)
            local addLoad = ((#wins >= 2) and 10 or 8) * Skills.MemLoadMul(s) * (pbSlice.lagSaveMul or 1.0)
            p1.memLoad = math.min(100, (p1.memLoad or 0) + addLoad)
            if p1.memLoad >= 100 then
                p1.hallLagActive = true
                State.Toast("老机卡顿！请点清内存")
            end
        end
        Work.SyncLegacyActivity(s)
    end

    -- 组队计时：每个 30 分钟时间片固定只扣 1 次（绝不因多开 2~3 个窗口而加速扣光）
    if hasSquad then
        p1.buddySlicesLeft = math.max(0, (p1.buddySlicesLeft or 1) - 1)
        if p1.buddySlicesLeft <= 0 then
            local bCfg = Npcs.BUDDIES and Npcs.BUDDIES[activeBuddyId]
            local extra = math.floor((p1.buddyBonusEarned or 0) + 0.5)
            p1.activeBuddy = nil
            p1.buddyBonusEarned = 0
            if bCfg then
                State.Toast(string.format("与%s的 3 小时组队结束，本次专精%s帮你多赚约 ¥%d",
                    bCfg.name, bCfg.specialtyShort or "搬砖", extra))
            end
        end
    end
    if p1.phoneBuffs and (p1.phoneBuffs.bossladySlices or 0) > 0 then
        p1.phoneBuffs.bossladySlices = p1.phoneBuffs.bossladySlices - 1
    end
    if p1.phoneBuffs and (p1.phoneBuffs.haogeSlices or 0) > 0 then
        if Work.CountWindows(s, "companion") > 0 or p1.activity == "companion" then
            p1.phoneBuffs.haogeSlices = p1.phoneBuffs.haogeSlices - 1
        end
    end
    if p1.phoneBuffs and (p1.phoneBuffs.kshenSlices or 0) > 0 then
        p1.phoneBuffs.kshenSlices = p1.phoneBuffs.kshenSlices - 1
    end
    if allowRandomEvents ~= false then
        if #(p1.windows or {}) > 0 and not State.runtime.pendingLiveEvent and not State.runtime.pendingDeskAlert and not p1.sleeping then
            Browser.TryTriggerDeskAlert(s, rng)
        end
    end
end

return Work
