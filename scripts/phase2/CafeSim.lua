-- ============================================================================
-- CafeSim: 二阶段老板篇核心营业模拟（定价/客群/水吧/升级/员工/气泡/日报）
-- ============================================================================
local State = require("core/State")
local Clock = require("core/Clock")
local P2Data = require("config/Phase2Data")
local Audio = require("core/AudioService")

local CafeSim = {}

-- 生成气泡坐标锚点（与下移后的像素网吧三大机位区对齐）
local BUBBLE_SPOTS = {
    { x = 0.28, y = 0.48 }, { x = 0.46, y = 0.45 }, { x = 0.62, y = 0.50 },
    { x = 0.36, y = 0.56 }, { x = 0.56, y = 0.58 }, { x = 0.70, y = 0.49 },
    { x = 0.42, y = 0.64 }, { x = 0.58, y = 0.66 }, { x = 0.38, y = 0.71 },
    { x = 0.48, y = 0.74 },
}

local COMPLAINT_TOPICS = {
    { title = "机器有点卡顿", fixCost = 40, repHit = 0.04, need = "pc" },
    { title = "大厅烟味偏重", fixCost = 30, repHit = 0.03, need = "ac" },
    { title = "洗手间没纸了", fixCost = 10, repHit = 0.02, need = "clean" },
    { title = "隔壁嗓门太大", fixCost = 20, repHit = 0.03, need = "service" },
    { title = "键盘空格键发粘", fixCost = 35, repHit = 0.03, need = "periph" },
}

function CafeSim.Capacity(s)
    local p2 = s.p2
    local cap = (p2.upgrades.expand >= 1) and 52 or 28
    if p2.zones.fiveStack then cap = cap + 5 end
    if p2.zones.stream then cap = cap + 2 end
    p2.daily.occCap = cap
    return cap
end

function CafeSim.GenerateDailyTasks(s)
    local lv = s.p2.level or 1
    local targetRev = 1400 + lv * 450
    local targetGuests = 32 + lv * 8
    s.p2.tasks = {
        { id = "rev",    text = string.format("日收 ¥%d", targetRev), cur = 0, target = targetRev, reward = 280, done = false },
        { id = "guests", text = string.format("迎客 %d位", targetGuests), cur = 0, target = targetGuests, reward = 220, done = false },
        { id = "rep",    text = "口碑 ≥3.6★", cur = math.floor(s.p2.reputation * 10), target = 36, reward = 260, done = false },
    }
end

function CafeSim.UpdateTasks(s)
    local d = s.p2.daily
    local rev = (d.revSeat or 0) + (d.revBar or 0) + (d.revOther or 0)
    for _, t in ipairs(s.p2.tasks or {}) do
        if t.id == "rev" then t.cur = math.floor(rev)
        elseif t.id == "guests" then t.cur = d.guests or 0
        elseif t.id == "rep" then t.cur = math.floor((s.p2.reputation or 3.0) * 10)
        end
        if not t.done and t.cur >= t.target then
            t.done = true
            s.cash = s.cash + t.reward
            s.p2.xp = (s.p2.xp or 0) + 45
            State.Toast(string.format("完成今日任务「%s」+¥%d！", t.text, t.reward))
        end
    end
end

function CafeSim.AdjustPrice(s, zone, slot, delta)
    local z = s.p2.prices[zone]
    if not z or z[slot] == nil then return false end
    local minV = (slot == "overnight") and 10 or 2
    local maxV = (slot == "overnight") and 95 or 35
    z[slot] = math.max(minV, math.min(maxV, z[slot] + delta))
    Audio.Play("wb_click")
    State.Bump(s)
    return true
end

function CafeSim.GainXP(s, amount)
    local p2 = s.p2
    p2.xp = (p2.xp or 0) + amount
    while p2.xp >= (p2.xpNeed or 300) do
        p2.xp = p2.xp - (p2.xpNeed or 300)
        p2.level = (p2.level or 1) + 1
        p2.xpNeed = math.floor(300 * (1.28 ^ (p2.level - 1)))
        State.Toast("极速网吧升至 Lv." .. p2.level .. "！")
        Audio.Play("wb_upgrade")
    end
end

function CafeSim.BuyUpgrade(s, key)
    local p2 = s.p2
    for _, u in ipairs(P2Data.UPGRADES) do
        if u.key == key then
            local cur = p2.upgrades[key] or 0
            if cur >= u.maxLv then
                State.Toast("该项已升至最高档")
                return false
            end
            local cost = u.costs[cur + 1] or 99999
            if s.cash < cost then
                State.Toast("资金不足 ¥" .. cost)
                return false
            end
            s.cash = s.cash - cost
            p2.upgrades[key] = cur + 1
            p2.upgradesDone = (p2.upgradesDone or 0) + 1
            p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.08)
            CafeSim.GainXP(s, 95)
            CafeSim.Capacity(s)
            Audio.Play("wb_upgrade")
            State.Toast("升级成功：" .. (u.labels[cur + 1] or u.name) .. "！")
            State.AddLog(s, "升级" .. u.name .. "至" .. (u.labels[cur + 1] or "满级"))
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.UnlockZone(s, zoneKey)
    local p2 = s.p2
    if p2.zones[zoneKey] then
        State.Toast("该功能分区已建成")
        return false
    end
    for _, z in ipairs(P2Data.ZONES) do
        if z.key == zoneKey then
            if s.cash < z.cost then
                State.Toast("扩建分区需要 ¥" .. z.cost)
                return false
            end
            s.cash = s.cash - z.cost
            p2.zones[zoneKey] = true
            p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.12)
            CafeSim.GainXP(s, 140)
            CafeSim.Capacity(s)
            Audio.Play("wb_upgrade")
            State.Toast("新分区落成：" .. z.name .. "！")
            State.AddLog(s, "新建分区：" .. z.name)
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.HireStaff(s, candId)
    local p2 = s.p2
    for _, st in ipairs(p2.staff) do
        if st.id == candId then
            State.Toast("该员工已在岗")
            return false
        end
    end
    for _, c in ipairs(P2Data.STAFF_CANDIDATES) do
        if c.id == candId then
            local signFee = c.wage * 2
            if s.cash < signFee then
                State.Toast("入职签字费需 ¥" .. signFee)
                return false
            end
            s.cash = s.cash - signFee
            p2.staff[#p2.staff + 1] = {
                id = c.id, name = c.name, role = c.role, wage = c.wage, skill = c.skill, morale = 85,
            }
            Audio.Play("wb_upgrade")
            State.Toast("聘用 " .. c.name .. "（日薪 ¥" .. c.wage .. "）")
            State.AddLog(s, "聘用员工：" .. c.name)
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.FireStaff(s, candId)
    local p2 = s.p2
    for i, st in ipairs(p2.staff) do
        if st.id == candId then
            table.remove(p2.staff, i)
            State.Toast("已解聘 " .. st.name)
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.RestockBar(s, goodKey)
    local p2 = s.p2
    for _, g in ipairs(P2Data.BAR_GOODS) do
        if g.key == goodKey then
            if s.cash < g.cost then
                State.Toast("进货款不足 ¥" .. g.cost)
                return false
            end
            s.cash = s.cash - g.cost
            p2.barStock[goodKey] = (p2.barStock[goodKey] or 0) + g.batch
            p2.daily.costStock = (p2.daily.costStock or 0) + g.cost
            Audio.Play("wb_click")
            State.Toast(string.format("补货 %s +%d 份（花 ¥%d）", g.name, g.batch, g.cost))
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.RunMarketing(s, campId)
    local p2 = s.p2
    for _, m in ipairs(P2Data.MARKETING) do
        if m.id == campId then
            if m.cost > 0 and s.cash < m.cost then
                State.Toast("活动预算不足 ¥" .. m.cost)
                return false
            end
            s.cash = s.cash - m.cost
            if campId == "license" then
                p2.licensed = true
                p2.licenseDays = (p2.licenseDays or 0) + m.days
                p2.reputation = math.min(5.0, p2.reputation + 0.12)
                State.Toast("购入15天正版网吧授权！")
            elseif campId == "promo_recharge" then
                p2.promoRecharge = true
                local bonusCash = 1200 + math.floor(p2.reputation * 300)
                s.cash = s.cash + bonusCash
                p2.daily.revRecharge = (p2.daily.revRecharge or 0) + bonusCash
                p2.memberLiability = (p2.memberLiability or 0) + math.floor(bonusCash * 0.30)
                State.Toast(string.format("预付充100送30！收现 +¥%d（新增负债 +¥%d）", bonusCash, math.floor(bonusCash * 0.30)))
            else
                p2.promoActive = campId
                p2.promoDays = m.days
                State.Toast("已开启营销：" .. m.name)
            end
            Audio.Play("wb_upgrade")
            State.AddLog(s, "启动运营活动：" .. m.name)
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.ClaimCheckin(s)
    local p2 = s.p2
    if p2.checkinDay == s.day then
        State.Toast("今日营业签到已领过了")
        return false
    end
    p2.checkinDay = s.day
    p2.checkinStreak = (p2.checkinStreak or 0) % 7 + 1
    local rw = P2Data.CHECKIN_REWARDS[p2.checkinStreak] or P2Data.CHECKIN_REWARDS[1]
    s.cash = s.cash + rw.cash
    if rw.rep then
        p2.reputation = math.min(5.0, p2.reputation + rw.rep)
    end
    Audio.Play("wb_cash")
    State.Float("+¥" .. rw.cash, "amber")
    State.Toast(string.format("第 %d 日签到：%s +¥%d", p2.checkinStreak, rw.label, rw.cash))
    State.Bump(s)
    return true
end

function CafeSim.StartDay(s)
    local p2 = s.p2
    p2.stage = "running"
    p2.minute = 9 * 60
    p2.daily = {
        revSeat = 0, revBar = 0, revRecharge = 0, revOther = 0,
        costRent = 0, costWage = 0, costRepair = 0, costUtil = 0, costStock = 0, costDebt = 0,
        guests = 0, walkedAway = 0, occNow = 0, occCap = CafeSim.Capacity(s),
        bubbles = {}, complaints = {}, lastReport = p2.daily.lastReport, revDeltaPct = p2.daily.revDeltaPct or 0,
    }
    CafeSim.GenerateDailyTasks(s)
    Audio.Play("wb_click")
    State.Toast("极速网吧开门营业！")
    State.Bump(s)
end

function CafeSim.CollectBubble(s, bubbleId)
    local bs = s.p2.daily.bubbles or {}
    for i, b in ipairs(bs) do
        if b.id == bubbleId then
            table.remove(bs, i)
            if b.kind == "coin" then
                s.cash = s.cash + b.amount
                s.p2.daily.revOther = (s.p2.daily.revOther or 0) + b.amount
                Audio.Play("wb_cash")
                State.Float("+¥" .. b.amount, "amber")
                State.Toast("收银小费/水吧加点 +¥" .. b.amount)
            elseif b.kind == "alert" then
                if s.cash >= b.fixCost then s.cash = s.cash - b.fixCost end
                s.p2.reputation = math.min(5.0, s.p2.reputation + 0.03)
                Audio.Play("wb_click")
                State.Toast("已妥善处理「" .. b.title .. "」，口碑小涨")
            end
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.ResolveComplaint(s, idx)
    local cs = s.p2.daily.complaints or {}
    local c = cs[idx]
    if not c then return false end
    table.remove(cs, idx)
    local cost = math.min(s.cash, c.fixCost or 30)
    s.cash = s.cash - cost
    s.p2.reputation = math.min(5.0, s.p2.reputation + 0.04)
    Audio.Play("wb_click")
    State.Toast("赔礼安抚「" .. c.title .. "」(-¥" .. cost .. "，口碑+0.04★)")
    State.Bump(s)
    return true
end

function CafeSim.StepHour(s, rng)
    local p2 = s.p2
    if p2.stage ~= "running" then return end
    local cap = CafeSim.Capacity(s)
    local cycle = Clock.GetCycle(s.day)
    local hr = (p2.minute // 60) % 24
    local isNight = hr >= 18 or hr < 6
    local timeWeight = (hr >= 19 and hr <= 23) and 1.25 or ((hr >= 14 and hr < 19) and 0.95 or 0.72)

    -- 硬件与口碑吸引力
    local hwScore = p2.upgrades.pc * 0.22 + p2.upgrades.monitor * 0.14 + p2.upgrades.chair * 0.12
        + p2.upgrades.ac * 0.12 + p2.upgrades.net * 0.14 + (p2.licensed and 0.25 or 0)
    local repMul = 0.55 + (p2.reputation or 3.0) * 0.22
    local promoMul = (p2.promoActive == "promo_night") and 1.18 or 1.0
    local warPenalty = (p2.competitor.priceWarDays > 0) and 0.80 or 1.0

    -- 定价心理接受度：均价偏高则走掉一部分客流
    local hallP = isNight and p2.prices.hall.night or p2.prices.hall.day
    local esP = isNight and p2.prices.esports.night or p2.prices.esports.day
    local boP = isNight and p2.prices.booth.night or p2.prices.booth.day
    local maxWilling = 5 + p2.upgrades.pc * 1.6 + (p2.reputation - 3.0) * 1.8
    local avgP = (hallP * 0.55 + esP * 0.30 + boP * 0.15)
    local priceAccept = 1.0
    if avgP > maxWilling then
        priceAccept = math.max(0.35, 1.0 - (avgP - maxWilling) * 0.08)
    end

    local demand = math.floor(cap * 0.42 * timeWeight * cycle.traffic * repMul * (0.7 + hwScore * 0.35) * promoMul * warPenalty)
    if p2.policyBrickFriendly then demand = demand + 3 end

    local seated = math.min(cap, math.floor(demand * priceAccept))
    local walked = math.max(0, demand - seated)
    p2.daily.occNow = seated
    p2.daily.guests = (p2.daily.guests or 0) + math.max(1, math.floor(seated * 0.35))
    p2.daily.walkedAway = (p2.daily.walkedAway or 0) + walked
    s.p2.totalGuestsP2 = (s.p2.totalGuestsP2 or 0) + math.max(1, math.floor(seated * 0.35))

    -- 座位营业额 + 会员负债核销
    local seatIncome = seated * avgP * (p2.zones.fiveStack and 1.10 or 1.0)
    local liabilityUsed = 0
    if (p2.memberLiability or 0) > 0 then
        liabilityUsed = math.min(p2.memberLiability, math.floor(seatIncome * 0.18))
        p2.memberLiability = p2.memberLiability - liabilityUsed
    end
    local cashSeat = math.max(0, seatIncome - liabilityUsed)
    s.cash = s.cash + cashSeat
    p2.daily.revSeat = (p2.daily.revSeat or 0) + cashSeat

    -- 水吧消耗（高毛利）
    local barRate = p2.zones.bar and 0.45 or 0.25
    for _, st in ipairs(p2.staff) do
        if st.id == "barista_c" then barRate = barRate + 0.12 end
    end
    local barSales = 0
    local dNeed = math.floor(seated * barRate * 0.5)
    local dSold = math.min(p2.barStock.drinks or 0, dNeed)
    p2.barStock.drinks = (p2.barStock.drinks or 0) - dSold
    barSales = barSales + dSold * 5.5

    local nNeed = math.floor(seated * barRate * (isNight and 0.35 or 0.18))
    local nSold = math.min(p2.barStock.noodles or 0, nNeed)
    p2.barStock.noodles = (p2.barStock.noodles or 0) - nSold
    barSales = barSales + nSold * 8.5

    local mNeed = math.floor(seated * barRate * 0.12)
    local mSold = math.min(p2.barStock.meals or 0, mNeed)
    p2.barStock.meals = (p2.barStock.meals or 0) - mSold
    barSales = barSales + mSold * 16

    s.cash = s.cash + barSales
    p2.daily.revBar = (p2.daily.revBar or 0) + barSales

    -- 场景互动气泡生成（金币气泡 / 投诉气泡）
    local bs = p2.daily.bubbles
    if #bs < 4 and rng and rng:Next() < 0.72 then
        local sp = rng:Pick(BUBBLE_SPOTS)
        local isAlert = (rng:Next() < (p2.upgrades.pc <= 1 and 0.28 or 0.14))
        local id = (s.day * 1000) + hr * 10 + (#bs + 1)
        if isAlert then
            local topic = rng:Pick(COMPLAINT_TOPICS)
            bs[#bs + 1] = { id = id, x = sp.x, y = sp.y, kind = "alert", title = topic.title, fixCost = topic.fixCost, ttl = 14 }
            p2.daily.complaints[#p2.daily.complaints + 1] = { title = topic.title, fixCost = topic.fixCost, repHit = topic.repHit }
        else
            local tip = math.floor(10 + rng:Next() * 28)
            bs[#bs + 1] = { id = id, x = sp.x, y = sp.y, kind = "coin", amount = tip, ttl = 14 }
        end
    end

    CafeSim.UpdateTasks(s)
    State.Bump(s)
end

function CafeSim.FinishDay(s, rng)
    local p2 = s.p2
    local d = p2.daily

    -- 扩张与政策被动收入
    local passive = 0
    if p2.policyAbiaoDesk then passive = passive + 350 end
    if p2.expansion.branches > 1 then passive = passive + (p2.expansion.branches - 1) * 1950 end
    if p2.expansion.esportsHotel then passive = passive + 2400 end
    if p2.expansion.studioBranch then passive = passive + 1100 end
    s.cash = s.cash + passive
    d.revOther = (d.revOther or 0) + passive

    -- 每日固定支出：房租摊销 + 工资 + 维修 + 水电 + 老王分期
    local rent = 320 + (p2.upgrades.expand >= 1 and 260 or 0)
    local wages = 0
    for _, st in ipairs(p2.staff) do wages = wages + (st.wage or 120) end
    local failRate = (p2.upgrades.pc == 1) and 0.04 or 0.015
    if p2.upgrades.diskless >= 1 then failRate = failRate * 0.4 end
    for _, st in ipairs(p2.staff) do
        if st.id == "tech_b" then failRate = failRate * 0.5 end
    end
    local repair = math.floor(CafeSim.Capacity(s) * failRate * 140)
    local util = math.floor(140 + (d.occNow or 10) * 6 + (p2.upgrades.ac >= 2 and 60 or 30))

    local totalCost = rent + wages + repair + util
    d.costRent, d.costWage, d.costRepair, d.costUtil = rent, wages, repair, util
    s.cash = s.cash - totalCost

    local grossRev = (d.revSeat or 0) + (d.revBar or 0) + (d.revOther or 0)
    local netProfit = grossRev - totalCost

    -- 若还有老王盘店欠款，从日流水还 15%
    local debtPay = 0
    if (s.pandian.debtLeft or 0) > 0 and netProfit > 0 then
        debtPay = math.min(s.pandian.debtLeft, math.floor(netProfit * (s.pandian.installmentRate or 0.15)))
        s.cash = s.cash - debtPay
        s.pandian.debtLeft = s.pandian.debtLeft - debtPay
    end
    d.costDebt = debtPay

    -- 口碑计算（硬件 + 未处理投诉 + 走客惩罚）
    local repDelta = 0.02
    if p2.licensed then repDelta = repDelta + 0.03 end
    if p2.zones.stream then repDelta = repDelta + 0.03 end
    if p2.promoActive == "promo_local" then repDelta = repDelta + 0.08 end
    if p2.competitor.reviewAttackDays > 0 then repDelta = repDelta - 0.05 end
    local unresolved = #(d.complaints or {})
    if unresolved > 0 then repDelta = repDelta - unresolved * 0.03 end
    if (d.walkedAway or 0) > 15 then repDelta = repDelta - 0.04 end
    p2.reputation = math.max(1.0, math.min(5.0, math.floor((p2.reputation + repDelta) * 100 + 0.5) / 100))

    if p2.reputation >= 4.5 then s.achievements.clean_house = true end

    local prevRev = (d.lastReport and d.lastReport.grossRev) or grossRev
    local pct = (prevRev > 0) and math.floor(((grossRev - prevRev) / prevRev) * 100 + 0.5) or 12
    d.revDeltaPct = pct
    p2.totalRevP2 = (p2.totalRevP2 or 0) + grossRev
    CafeSim.GainXP(s, math.max(40, math.floor(grossRev / 35)))

    -- 周期buff递减
    if (p2.licenseDays or 0) > 0 then
        p2.licenseDays = p2.licenseDays - 1
        if p2.licenseDays <= 0 then p2.licensed = false end
    end
    if (p2.promoDays or 0) > 0 then
        p2.promoDays = p2.promoDays - 1
        if p2.promoDays <= 0 then p2.promoActive = nil end
    end

    d.lastReport = {
        cafeDay = p2.cafeDay,
        grossRev = math.floor(grossRev),
        revSeat = math.floor(d.revSeat or 0),
        revBar = math.floor(d.revBar or 0),
        revRecharge = math.floor(d.revRecharge or 0),
        revOther = math.floor(d.revOther or 0),
        totalCost = math.floor(totalCost + debtPay),
        netProfit = math.floor(netProfit - debtPay),
        memberLiability = math.floor(p2.memberLiability or 0),
        debtLeft = math.floor(s.pandian.debtLeft or 0),
        guests = d.guests or 0,
        walkedAway = d.walkedAway or 0,
        rep = p2.reputation,
        repDelta = repDelta,
    }
    p2.stage = "report"
    p2.cafeDay = (p2.cafeDay or 1) + 1
    s.day = (s.day or 1) + 1
    Audio.Play("wb_cash")
    State.Bump(s)
    return d.lastReport
end

return CafeSim
