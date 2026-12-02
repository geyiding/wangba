-- ============================================================================
-- Work: 一阶段 6 种游戏赚钱玩法 + 真实多窗口多开独立跑批 + 针对练习 + 日结零工
-- ============================================================================
local State = require("core/State")
local Clock = require("core/Clock")
local Seats = require("config/Seats")
local Games = require("config/Games")
local Npcs = require("config/Npcs")
local Needs = require("phase1/Needs")
local Market = require("phase1/Market")
local Audio = require("core/AudioService")

local Work = {}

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
        if g.multiMode == "single" then n = n + 1 end
    end
    return n
end

function Work.CanOpenWindow(s, key)
    local p1 = s and s.p1
    if not p1 then return false, "未进入游戏" end
    if p1.sleeping then return false, "先睡醒再开机开窗" end
    if (p1.strongDaysLeft or 0) > 0 then return false, "正在强哥工作室打工，期满恢复自由" end

    local st = p1.st or {}
    if (st.en or 0) < 10 then
        return false, "精力过低(<10)撑不住打机，先休息或去前台补给"
    end
    if (st.fu or 0) <= 5 then
        return false, "饿得眼冒金星(饱腹≤5)，先去吧台吃口泡面再开工"
    end
    if (st.he or 0) < 20 then
        return false, "健康过低(<20)，先去过夜或休息恢复"
    end

    local g = Games.Get(key)
    if (s.chapter or 0) < (g.minCh or 0) then
        return false, "该游戏需第 " .. tostring(g.minCh) .. " 章解锁"
    end

    local total = Work.CountWindows(s)
    if total >= (Games.MAX_WINDOWS or 4) then
        return false, string.format("电脑最多同时开 %d 个游戏窗口", Games.MAX_WINDOWS or 4)
    end

    if g.multiMode == "single" then
        if Work.CountWindows(s, key) >= 1 then
            return false, g.short .. " 属于实时操作类，不能同款多开"
        end
        if Work.CountSingleModeWindows(s) >= 1 then
            return false, "已有实操窗口运行中，双手顾不过来，可新建挂机类窗口"
        end
    else
        local cap = g.maxSame or 1
        if Work.CountWindows(s, key) >= cap then
            return false, string.format("%s 最多同开 %d 个窗口", g.short, cap)
        end
    end
    return true, nil
end

function Work.WindowEfficiency(s)
    local p1 = s and s.p1
    local n = Work.CountWindows(s)
    if n <= 1 then return 1.00, "60 FPS" end
    local seat = Seats.Get(p1.seat)
    local mul, fps
    if n == 2 then
        mul = seat.dualAllowed and 0.94 or 0.84
        fps = seat.dualAllowed and "60 FPS" or "46 FPS"
    elseif n == 3 then
        mul = seat.dualAllowed and 0.87 or 0.74
        fps = seat.dualAllowed and "55 FPS" or "32 FPS"
    else
        mul = seat.dualAllowed and 0.80 or 0.64
        fps = seat.dualAllowed and "48 FPS" or "24 FPS"
    end
    if p1.gear and p1.gear.dualBox then
        mul = math.min(1.00, mul + 0.06)
    end
    return mul, fps
end

function Work.GoldPerHour(s, overrideWm)
    local p1 = s.p1
    local seat = Seats.Get(p1.seat)
    local eff = Needs.Efficiency(s)
    local skillFactor = 0.70 + (p1.skill.gold or 10) / 95.0
    local dualMul = (p1.dualOpen and seat.dualAllowed) and 1.85 or 1.0
    local gearMul = p1.gear.dualBox and 1.12 or 1.0
    local cycleMul = Clock.GetCycle(s.day).goldMul or 1.0
    local wm = overrideWm or (p1.workMode and p1.workMode.gold) or 1
    local potionMul = ((p1.goldPotionSlices or 0) > 0 and wm == 2) and 1.32 or 1.0
    local wan = 16.2 * skillFactor * seat.eff * eff * dualMul * gearMul * cycleMul * potionMul
    return wan * Market.GetPrice(s, "gold"), wan
end

function Work.ToggleDualOpen(s)
    local seat = Seats.Get(s.p1.seat)
    if not seat.dualAllowed then
        State.Toast("大厅老机子带不动双开，请换电竞区或包厢")
        return false
    end
    s.p1.dualOpen = not s.p1.dualOpen
    Audio.Play("wb_click")
    State.Toast(s.p1.dualOpen and "已开启双开搬砖（产出×1.85，谨防封号）" or "已切回单开稳妥模式")
    State.Bump(s)
    return true
end

function Work.SetRaidTier(s, tierId)
    local id = math.max(1, math.min(3, tierId or 1))
    s.p1.raidTier = id
    s.p1.workMode = s.p1.workMode or {}
    s.p1.workMode.raid = id
    State.Bump(s)
end

function Work.SetMode(s, key, modeId)
    local g = Games.Get(key)
    local modes = g.modes or {}
    local chosen = math.max(1, math.min(#modes > 0 and #modes or 1, math.floor(modeId or 1)))
    s.p1.workMode = s.p1.workMode or {}
    s.p1.workMode[key] = chosen
    if key == "raid" then
        s.p1.raidTier = math.max(1, math.min(3, chosen))
    end
    Audio.Play("wb_click")
    State.Bump(s)
    return chosen
end

function Work.Practice(s, key, advanceMinutesFn)
    local p1 = s.p1
    if p1.sleeping then
        State.Toast("先睡醒再练手")
        return false
    end
    if p1.strongDaysLeft > 0 then
        State.Toast("正在强哥工作室打工，暂不能接电脑练习")
        return false
    end
    local g = Games.Get(key)
    if s.chapter < (g.minCh or 0) then
        State.Toast("该游戏需第 " .. tostring(g.minCh) .. " 章解锁")
        return false
    end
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
    if cost > 0 then s.cash = s.cash - cost end
    Needs.ApplyFx(s, {
        en = pr.en or -3,
        fu = pr.fu or -2,
        mo = pr.mo or 2,
        hy = pr.hy or 0,
    })
    local prevSk = p1.skill[key] or 5
    local nextSk = math.min(100, prevSk + (pr.skillGain or 3))
    p1.skill[key] = nextSk
    pushSessionLog(s, string.format("【练习】%s 熟练度+%.0f→%.0f", pr.name, nextSk - prevSk, nextSk))
    if advanceMinutesFn then advanceMinutesFn(30) end
    Audio.Play("wb_bigdrop")
    State.Float(string.format("%s技术+%d", g.short, math.floor(pr.skillGain or 3)), "cyan")
    State.Toast(string.format("%s完成：%s 技术提升至 %.0f", pr.name, g.short, nextSk))
    State.Bump(s)
    return true
end

function Work.OpenWindow(s, key, extraOpts)
    local p1 = s.p1
    local ok, reason = Work.CanOpenWindow(s, key)
    if not ok then
        State.Toast(reason or "无法新建游戏窗口")
        return false
    end

    local g = Games.Get(key)
    p1.workMode = p1.workMode or {}
    local wm = (extraOpts and extraOpts.mode) or p1.workMode[key] or 1
    p1.workMode[key] = wm

    local winBoostDep, winBoostRew, winBoostLeft = 0, 0, 0
    local winRaidTier = p1.raidTier or 1
    local winAccId = nil

    if key == "gold" then
        if wm == 2 and (p1.goldPotionSlices or 0) <= 0 then
            if s.cash < 12 then
                State.Toast("黑钻与双倍药水需 ¥12，现金不足")
                return false
            end
            s.cash = s.cash - 12
            p1.goldPotionSlices = 12
            State.Toast("购入 ¥12 黑钻双倍药水（6小时产出×1.32）")
        elseif wm == 3 then
            local seat = Seats.Get(p1.seat)
            if not seat.dualAllowed then
                State.Toast("大厅老机子带不动双开，请先换电竞区或包厢")
                return false
            end
            p1.dualOpen = true
        end
    elseif key == "boost" then
        local dep, rew, slc = g.deposit, g.reward, g.slices
        if wm == 2 then
            dep, rew, slc = 35, 96, 4
        elseif wm == 3 then
            dep, rew, slc = 20, 68, 3
        end
        if s.cash < dep then
            State.Toast("该代练单需要押金 ¥" .. dep)
            return false
        end
        s.cash = s.cash - dep
        winBoostDep, winBoostRew, winBoostLeft = dep, rew, slc
        p1.boostDeposit = dep
        p1.boostReward = rew
        p1.boostLeft = slc
    elseif key == "companion" then
        if p1.st.mo < g.minMood then
            State.Toast("心情太差 (<45) 接不了语音陪玩单")
            return false
        end
        p1.companionSlices = 0
    elseif key == "private" then
        if p1.privateInvest == 0 then
            if s.cash < g.buyIn then
                State.Toast(g.name .. " 赞助进服需要 ¥" .. g.buyIn)
                return false
            end
            s.cash = s.cash - g.buyIn
            p1.privateInvest = g.buyIn
            p1.privateDays = 0
            p1.privateBonus = false
            p1.privateRugged = false
            State.AddLog(s, "投入 ¥260 进驻" .. g.name)
        end
        if wm == 2 and not p1.privateBonus then
            if s.cash >= 180 then
                s.cash = s.cash - 180
                p1.privateBonus = true
                State.Toast("追加 ¥180 冠名沙城行会，产出×1.55！")
            else
                p1.workMode.private = 1
                wm = 1
                State.Toast("现金不足 ¥180，先按小资赞助档运行")
            end
        end
    elseif key == "account" then
        p1.accounts = p1.accounts or {}
        p1.windows = p1.windows or {}
        -- 找尚未挂载到活动窗口的既有养成账号，否则新建一组账号
        local usedIds = {}
        for _, w in ipairs(p1.windows) do
            if w.key == "account" and w.accountId then usedIds[w.accountId] = true end
        end
        local reuseAcc = nil
        for i, acc in ipairs(p1.accounts) do
            if not acc.id then acc.id = i end
            if not usedIds[acc.id] then reuseAcc = acc; break end
        end
        if reuseAcc then
            winAccId = reuseAcc.id
        else
            local cost = (wm == 2) and 135 or g.buyCost
            local tgt = (wm == 2) and 11 or g.targetSlices
            if s.cash < cost then
                State.Toast("起新号需要首充成本 ¥" .. cost)
                return false
            end
            s.cash = s.cash - cost
            local nid = p1.nextWinId or 1
            p1.nextWinId = nid + 1
            winAccId = nid
            p1.accounts[#p1.accounts + 1] = { id = nid, progress = 0, target = tgt, cost = cost, premium = (wm == 2) }
            State.Toast("花费 ¥" .. cost .. " 创建第" .. #p1.accounts .. "组练号位，挂机养成中")
        end
    elseif key == "raid" then
        winRaidTier = math.max(1, math.min(3, (extraOpts and extraOpts.raidTier) or wm or 1))
        p1.raidTier = winRaidTier
        p1.workMode.raid = winRaidTier
    end

    p1.windows = p1.windows or {}
    local winId = p1.nextWinId or 1
    p1.nextWinId = winId + 1

    local sameCnt = Work.CountWindows(s, key) + 1
    local shortLbl = (g.multiMode == "multi" and sameCnt >= 2) and (g.short .. sameCnt) or g.short
    local modes = g.modes or {}
    local modeName = (modes[wm] and modes[wm].name) or g.short

    local win = {
        id = winId,
        key = key,
        mode = wm,
        label = shortLbl,
        modeName = modeName,
        raidTier = winRaidTier,
        boostDeposit = winBoostDep,
        boostReward = winBoostRew,
        boostLeft = winBoostLeft,
        accountId = winAccId,
        sessionCash = 0,
        sessionGold = 0,
        sessionSlices = 0,
        sessionLogs = {},
    }
    pushWindowLog(s, win, "新建窗口进入 " .. g.name .. " · " .. modeName)
    p1.windows[#p1.windows + 1] = win
    p1.activeWinIdx = #p1.windows
    Work.SyncLegacyActivity(s)

    Audio.Play("wb_click")
    State.Toast(string.format("已开窗口 %d：%s", #p1.windows, g.name))
    State.Bump(s)
    return true
end

function Work.Start(s, key, extraOpts)
    local p1 = s.p1
    if extraOpts and extraOpts.newWindow then
        return Work.OpenWindow(s, key, extraOpts)
    end
    -- 兼容直接调用 Start() 切项目：如有已开窗口先处理代练押金并清空，再按新窗口打开
    local wins = p1.windows or {}
    for _, w in ipairs(wins) do
        if w.key == "boost" and (w.boostLeft or 0) > 0 and w.key ~= key then
            State.Toast("代练中途放弃，押金 ¥" .. (w.boostDeposit or 20) .. " 被扣")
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
        State.Toast("代练单没打完关闭窗口，押金 ¥" .. (w.boostDeposit or 20) .. " 已没收")
        p1.boostLeft = 0
    else
        State.Toast("已关闭游戏窗口：" .. (w and w.label or ""))
    end
    table.remove(wins, targetIdx)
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
    for _, w in ipairs(p1.windows or {}) do
        if w.key == "boost" and (w.boostLeft or 0) > 0 then
            State.Toast("代练单没打完撤单，押金 ¥" .. (w.boostDeposit or 20) .. " 已没收")
            p1.boostLeft = 0
        end
    end
    if #(p1.windows or {}) == 0 and p1.activity == "boost" and (p1.boostLeft or 0) > 0 then
        State.Toast("代练单没打完撤单，押金 ¥" .. (p1.boostDeposit or 20) .. " 已没收")
        p1.boostLeft = 0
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
    if p1.dayJobDoneDay == s.day then
        return false, "今日已接过日结，明天再来"
    end
    local needEn = j.minEn or 35
    local needFu = j.minFu or 25
    local needHe = j.minHe or 30
    local missing = {}
    if (st.en or 0) < needEn then missing[#missing + 1] = string.format("精力≥%d", needEn) end
    if (st.fu or 0) < needFu then missing[#missing + 1] = string.format("饱腹≥%d", needFu) end
    if (st.he or 0) < needHe then missing[#missing + 1] = string.format("健康≥%d", needHe) end
    if #missing > 0 then
        return false, "状态不足：需" .. table.concat(missing, "、")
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
                State.Toast((j.name or "日结零工") .. "接不了：" .. (reason or "身体状态不足"))
                return false
            end
            p1.windows = {}
            p1.activeWinIdx = 0
            p1.activity = nil
            p1.dayJobDoneDay = s.day
            s.cash = s.cash + j.pay
            p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + j.pay
            Needs.ApplyFx(s, { en = j.en, fu = j.fu, hy = j.hy, mo = -4 })
            if advanceHoursFn then advanceHoursFn(j.hours) end
            Audio.Play("wb_cash")
            State.Float("+¥" .. j.pay, "amber")
            State.Toast(j.name .. "结算 +¥" .. j.pay)
            State.AddLog(s, j.name .. "赚取 ¥" .. j.pay)
            State.Bump(s)
            return true
        end
    end
    return false
end

local function stepOneContext(s, rng, act, win, winEffMul, sameActCount)
    local p1 = s.p1
    local eff = Needs.Efficiency(s)
    local seat = Seats.Get(p1.seat)
    local wm = (win and win.mode) or (p1.workMode and p1.workMode[act]) or 1

    local function logFn(msg)
        if win then
            pushWindowLog(s, win, msg)
        else
            pushSessionLog(s, msg)
        end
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

    local buddyMul = 1.0
    local buddyTag = ""
    if (p1.buddySlicesLeft or 0) > 0 then
        buddyMul = 1.18
        p1.buddySlicesLeft = p1.buddySlicesLeft - 1
        local bInfo = p1.activeBuddy and Npcs.BUDDIES and Npcs.BUDDIES[p1.activeBuddy]
        buddyTag = bInfo and ("[" .. bInfo.name .. "组队+18%]") or "[组队+18%]"
        if p1.buddySlicesLeft <= 0 then
            p1.activeBuddy = nil
        end
    end

    if act == "gold" then
        local _, wanH = Work.GoldPerHour(s, wm)
        local g = wanH * 0.5 * (0.86 + rng:Next() * 0.28) * buddyMul * (winEffMul or 1.0)
        Market.AddCurrency(s, "gold", g)
        addGoldYield(g)
        p1.skill.gold = math.min(100, (p1.skill.gold or 10) + 1.1 * (1 - (p1.skill.gold or 10) / 130))
        if (p1.goldPotionSlices or 0) > 0 then p1.goldPotionSlices = p1.goldPotionSlices - 1 end
        State.Float(string.format("+%.1f万阿拉德金币", g), "amber")
        logFn(string.format("格蓝迪全图通关 +%.1f万阿拉德金币 %s", g, buddyTag))

        -- 封号检测（同游多开越多、同IP风控略增）
        local baseBan = (p1.dualOpen and seat.dualAllowed) and 0.010 or 0.0015
        if (sameActCount or 1) >= 2 then baseBan = baseBan * (1 + 0.55 * (sameActCount - 1)) end
        if wm == 3 then baseBan = baseBan * 1.25 end
        if p1.banWaveDays > 0 then baseBan = baseBan * 5.0 end
        if p1.strongLearned then baseBan = baseBan * 0.65 end
        if p1.gear.dualBox then baseBan = baseBan * 0.85 end
        local curAld = Market.GetWallet(s, "gold")
        if curAld >= 3 and rng:Next() < baseBan then
            local lost = curAld * 0.5
            Market.AddCurrency(s, "gold", -lost)
            p1.banCount = (p1.banCount or 0) + 1
            p1.st.mo = State.Clamp(p1.st.mo - 14)
            Audio.Play("wb_alert")
            State.Float("遭封号!", "red")
            State.Toast(string.format("坏了！小号被封，损失 %.1f万阿拉德金币！记得勤出金", lost))
            State.AddLog(s, "打金小号被封损失半仓阿拉德金币")
            logFn(string.format("警报！小号遭制裁，仓库蒸发 %.1f万阿拉德金币", lost))
        end

    elseif act == "raid" then
        local tierId = (win and win.raidTier) or p1.raidTier or 1
        local tier = Games.RAID_TIERS[tierId] or Games.RAID_TIERS[1]
        if tier.cost > 0 and s.cash < tier.cost then
            tier = Games.RAID_TIERS[1]
            p1.raidTier = 1
            if win then win.raidTier = 1; win.mode = 1 end
            if p1.workMode then p1.workMode.raid = 1 end
            State.Toast("现金不够备装，自动切回裸跑刀")
            logFn("资金不足备装，切回裸跑刀摸金")
        end
        local gearBonus = p1.gear.mouse and 0.06 or 0
        local skillBonus = (p1.skill.raid or 5) * 0.0015
        local winRate = math.min(0.90, (0.58 + tier.winBonus + gearBonus + skillBonus) * (0.85 + 0.15 * eff) * math.min(1.12, seat.techBonus))
        p1.skill.raid = math.min(100, (p1.skill.raid or 5) + 0.9 * (1 - (p1.skill.raid or 5) / 120))
        if rng:Next() < winRate then
            local baseWan = (3.6 + rng:Next() * 4.4) * tier.lootMul * (1 + (p1.skill.raid or 5) * 0.004) * buddyMul * (winEffMul or 1.0)
            local bigRed = rng:Next() < (0.03 + (tier.id - 1) * 0.015)
            if bigRed then
                baseWan = baseWan * 4.2
                s.achievements.big_red = true
                Audio.Play("wb_bigdrop")
                State.Float("大红暴富!", "amber")
                State.Toast(string.format("摸到大红撤离成功！+%.1f万哈夫摸金币", baseWan))
                State.AddLog(s, string.format("禁区撤离摸到大红 +%.1f万哈夫摸金币", baseWan))
                logFn(string.format("惊险撤离！保险箱摸出大红 +%.1f万哈夫摸金币", baseWan))
            else
                Audio.Play("wb_cash")
                State.Float(string.format("+%.1f万摸金币", baseWan), "amber")
                logFn(string.format("成功抵挡围剿撤离 带出 +%.1f万哈夫摸金币", baseWan))
            end
            Market.AddCurrency(s, "raid", baseWan)
            addGoldYield(baseWan)
            p1.st.mo = State.Clamp(p1.st.mo + 3)
        else
            local lostCash = (tier.cost > 0) and math.min(s.cash, tier.cost) or 0
            s.cash = s.cash - lostCash
            p1.st.mo = State.Clamp(p1.st.mo - 3)
            Audio.Play("wb_alert")
            State.Float("撤离失败", "red")
            if lostCash > 0 then
                State.Toast("撤离阵亡，损毁装备 -¥" .. tostring(math.floor(lostCash)))
                logFn(string.format("撤离点遇伏成盒！损毁配装 -¥%d", math.floor(lostCash)))
            else
                logFn("空手跑刀遭老六偷袭成盒（零成本损失）")
            end
        end

    elseif act == "boost" then
        local left = ((win and win.boostLeft) or p1.boostLeft or 0) - 1
        if win then win.boostLeft = left else p1.boostLeft = left end
        p1.skill.boost = math.min(100, (p1.skill.boost or 5) + 0.9 * (1 - (p1.skill.boost or 5) / 125))
        if left > 0 then
            logFn(string.format("排位推塔连麦打单中 剩余%d分钟交单", left * 30))
        else
            local dep = (win and win.boostDeposit) or p1.boostDeposit or 20
            local rew = (win and win.boostReward) or p1.boostReward or 58
            local gearBonus = p1.gear.mouse and 0.05 or 0
            local modeBias = (wm == 2) and -0.06 or 0
            local winRate = math.min(0.92, (0.76 + modeBias + gearBonus + (p1.skill.boost or 5) * 0.0012) * (0.75 + 0.25 * eff) * (seat.techBonus / 1.15) * (buddyMul > 1.0 and 1.05 or 1.0))
            if rng:Next() < winRate then
                local pay = math.floor((rew + math.floor((p1.skill.boost or 5) * 0.25)) * (winEffMul or 1.0))
                local total = dep + pay
                s.cash = s.cash + total
                addCashYield(pay)
                p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + pay
                p1.st.mo = State.Clamp(p1.st.mo + 6)
                Audio.Play("wb_cash")
                State.Float("上分+¥" .. pay, "amber")
                State.Toast("代练完单退押金并赚 +¥" .. pay)
                logFn(string.format("推爆水晶完单结算！利润 +¥%d", pay))
            else
                local moodDrop = (wm == 2) and 16 or 12
                p1.st.mo = State.Clamp(p1.st.mo - moodDrop)
                Audio.Play("wb_alert")
                State.Float("掉星扣押", "red")
                State.Toast("连跪掉星没打上去，押金 ¥" .. dep .. " 赔付老板了")
                logFn(string.format("遭遇演员连跪！押金 -¥%d 已赔付", dep))
            end
            stopThis()
        end

    elseif act == "companion" then
        if p1.st.mo < 30 then
            stopThis()
            State.Toast("心情跌破30，声音太丧无法继续语音陪玩")
            logFn("嗓子哑了且心情见底，暂停陪玩接单")
            return
        end
        p1.skill.companion = math.min(100, (p1.skill.companion or 5) + 0.7)
        local baseScale = (wm == 2 and 1.22) or (wm == 3 and 1.18) or 1.0
        local basePay = math.floor(14 * baseScale * (1 + (p1.skill.companion or 5) * 0.004) * (0.80 + 0.20 * eff) * buddyMul * (winEffMul or 1.0))
        local tipChance = (p1.gear.headset and 0.22 or 0.12) + (wm == 3 and 0.10 or 0) + (wm == 2 and 0.06 or 0)
        local tipMax = (wm == 3) and 38 or (wm == 2 and 32 or 24)
        local tip = (rng:Next() < tipChance) and math.floor(12 + rng:Next() * tipMax) or 0
        s.cash = s.cash + basePay + tip
        addCashYield(basePay + tip)
        p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + basePay + tip
        local moDrain = (wm == 3 and 2.6) or (wm == 2 and 2.1) or 1.5
        p1.st.mo = State.Clamp(p1.st.mo - moDrain)
        s.npcs.bosslady.trust = State.Clamp((s.npcs.bosslady.trust or 10) + 1)
        Audio.Play(tip > 0 and "wb_bigdrop" or "wb_cash")
        State.Float("+¥" .. (basePay + tip), "amber")
        if tip > 0 then
            State.Toast("老板夸你好聊！额外打赏 +¥" .. tip)
            logFn(string.format("麦上整活拉满，老板狂刷红包 +¥%d（总+¥%d）", tip, basePay + tip))
        else
            logFn(string.format("带老板语音连麦半小时 结算 +¥%d", basePay))
        end

    elseif act == "private" then
        local bonusMul = p1.privateBonus and 1.55 or 1.0
        local subMul = ((sameActCount or 1) >= 2 and win and win ~= p1.windows[1]) and 0.80 or 1.0
        local wan = (26 + rng:Next() * 24) * eff * bonusMul * buddyMul * (winEffMul or 1.0) * subMul
        Market.AddCurrency(s, "private", wan)
        addGoldYield(wan)
        State.Float(string.format("+%.1f万传世元宝", wan), "amber")
        logFn(string.format("沙巴克爆元宝回收 +%.1f万传世元宝（防GM关服中）", wan))
        if (p1.privateDays or 0) >= 2 and rng:Next() < 0.065 then
            p1.privateInvest = 0
            p1.privateDays = 0
            p1.privateBonus = false
            p1.privateRugged = true
            -- 跑路则关停所有传世窗口
            for _, w in ipairs(p1.windows or {}) do
                if w.key == "private" then w._done = true end
            end
            if not win then p1.activity = nil end
            local lostPriv = Market.GetWallet(s, "private") * 0.75
            Market.AddCurrency(s, "private", -lostPriv)
            p1.st.mo = State.Clamp(p1.st.mo - 25)
            Audio.Play("wb_alert")
            State.Toast("坏了！《一刀999·复古传世》私服连夜关服跑路！未出元宝大多打水漂！")
            State.AddLog(s, "《一刀999·复古传世》私服突然关服跑路，被上了一课")
            logFn("服务器断开连接！黑心GM连夜卷款跑路！")
        end

    elseif act == "account" then
        local accIdx = 1
        local acc = p1.accounts[1]
        if win and win.accountId then
            for i, candidate in ipairs(p1.accounts or {}) do
                if candidate.id == win.accountId then
                    acc = candidate
                    accIdx = i
                    break
                end
            end
        end
        if not acc then
            stopThis()
            return
        end
        acc.progress = acc.progress + 1
        p1.skill.account = math.min(100, (p1.skill.account or 5) + 0.8)
        State.Float(string.format("养号 %d/%d", acc.progress, acc.target), "green")
        logFn(string.format("五开自动抓鬼巡航 养成进度 %d/%d", acc.progress, acc.target))
        if acc.progress >= acc.target then
            table.remove(p1.accounts, accIdx)
            if rng:Next() < 0.08 then
                p1.st.mo = State.Clamp(p1.st.mo - 16)
                Audio.Play("wb_alert")
                State.Toast("踩坑了！练成准备卖的号被原号主找回申诉，血亏 ¥" .. acc.cost .. "！")
                State.AddLog(s, "养号被恶意找回，吸取了教训")
                logFn("藏宝阁交易异常！号被恶意申诉找回血亏")
            else
                local baseVal = acc.premium and 520 or 360
                local sellPrice = math.floor(baseVal + (p1.skill.account or 5) * 2.2)
                s.cash = s.cash + sellPrice
                addCashYield(sellPrice - acc.cost)
                p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + (sellPrice - acc.cost)
                Audio.Play("wb_bigdrop")
                State.Float("卖号+¥" .. sellPrice, "amber")
                State.Toast("极品成品号顺利售出 +¥" .. sellPrice .. "！")
                State.AddLog(s, "卖出养成成品号 ¥" .. sellPrice)
                logFn(string.format("藏宝阁成品号 秒拍成交 +¥%d！", sellPrice))
            end
            stopThis()
        end
    end
end

function Work.StepSlice(s, rng)
    local p1 = s.p1
    if p1.sleeping then return end

    local wins = p1.windows or {}
    if #wins == 0 then
        if not p1.activity then return end
        stepOneContext(s, rng, p1.activity, nil, 1.0, 1)
        return
    end

    local winEffMul = Work.WindowEfficiency(s)
    local counts = {}
    for _, w in ipairs(wins) do
        counts[w.key] = (counts[w.key] or 0) + 1
    end

    for _, w in ipairs(wins) do
        if not w._done then
            stepOneContext(s, rng, w.key, w, winEffMul, counts[w.key] or 1)
        end
    end

    for i = #wins, 1, -1 do
        if wins[i]._done then
            table.remove(wins, i)
        end
    end
    if p1.seat == "hall" and #wins >= 2 and not p1.hallLagActive and rng and rng:Next() < 0.22 then
        p1.hallLagActive = true
    end
    Work.SyncLegacyActivity(s)
end

return Work
