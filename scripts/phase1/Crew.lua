-- ============================================================================
-- Crew: 网吧小队（好感招小弟谈分成 -> 多渠道派单 -> 老板先打款 -> 发薪/克扣/欠薪博弈）
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local Crew = {}

Crew.CANDIDATES = {
    {
        id = "ajie",
        name = "阿杰",
        seatLabel = "37号机",
        portrait = "ui_hd/portraits/buddy_ajie.png",
        sourceType = "buddy",
        reqTrust = 35,
        specialty = "gold",
        specialtyName = "毒奶粉代肝",
        baseWinRate = 0.84,
        speedMul = 1.12,
        intro = "哥们手速够稳，接单带图包不掉链子，看怎么分成。",
    },
    {
        id = "dapeng",
        name = "大鹏",
        seatLabel = "39号机",
        portrait = "ui_hd/portraits/buddy_dapeng.png",
        sourceType = "buddy",
        reqTrust = 35,
        specialty = "raid",
        specialtyName = "八宝粥护航",
        baseWinRate = 0.82,
        speedMul = 1.08,
        intro = "跑刀架枪我拿手，老板护航单派给我准保撤出来。",
    },
    {
        id = "xiaoya",
        name = "小雅",
        seatLabel = "电竞B12",
        portrait = "ui_hd/portraits/buddy_xiaoya.png",
        sourceType = "buddy",
        reqTrust = 40,
        specialty = "boost",
        specialtyName = "农药/连麦单",
        baseWinRate = 0.86,
        speedMul = 1.15,
        intro = "高端局冲分和语音单我都熟，只要按时结账就行。",
    },
    {
        id = "laoli",
        name = "老李",
        seatLabel = "大厅沙发",
        portrait = "ui_hd/portraits/npc_xiaoliu.png",
        sourceType = "npc",
        reqTrust = 30,
        specialty = "all",
        specialtyName = "全能老油条",
        baseWinRate = 0.78,
        speedMul = 1.00,
        intro = "我在网吧啥单都能顶一顶，就是别拿假单糊弄老哥。",
    },
}

Crew.CONTRACTS = {
    {
        id = "fair",
        name = "五五分成",
        share = 0.50,
        reqExtra = 0,
        initLoyalty = 78,
        initMorale = 84,
        tag = "小弟拿50% · 稳签",
        desc = "公道对半开，好感达标必签，忠诚度高不易跑。",
    },
    {
        id = "tight",
        name = "三五六五抽",
        share = 0.35,
        reqExtra = 10,
        initLoyalty = 60,
        initMorale = 68,
        tag = "小弟拿35% · 省钱",
        desc = "需多10好感或先请喝红牛才肯签，高抽成利润厚。",
    },
    {
        id = "flat",
        name = "一口价¥28",
        fixedWage = 28,
        reqExtra = 4,
        initLoyalty = 66,
        initMorale = 72,
        tag = "固定¥28/单 · 吃溢价",
        desc = "每单固定给小弟¥28，抢到大老板高价单你净赚差价。",
    },
}

Crew.ORDER_TEMPLATES = {
    { key = "gold",      title = "深渊全图搬砖单",   basePay = 52,  duration = 60,  diff = 0.00, minRep = 0 },
    { key = "gold",      title = "团本带老板清票",   basePay = 74,  duration = 90,  diff = 0.04, minRep = 12 },
    { key = "raid",      title = "航天保险护航单",   basePay = 66,  duration = 60,  diff = 0.05, minRep = 0 },
    { key = "raid",      title = "摸金千万保底单",   basePay = 98,  duration = 90,  diff = 0.08, minRep = 18, whale = true },
    { key = "boost",     title = "星耀连胜上分单",   basePay = 68,  duration = 90,  diff = 0.04, minRep = 0 },
    { key = "boost",     title = "荣耀王者急单",     basePay = 112, duration = 120, diff = 0.10, minRep = 22, whale = true },
    { key = "companion", title = "包夜双排语音单",   basePay = 58,  duration = 60,  diff = 0.00, minRep = 0 },
    { key = "companion", title = "富哥点唱开黑单",   basePay = 92,  duration = 90,  diff = 0.03, minRep = 16, whale = true },
}

local function findCand(candId)
    for _, c in ipairs(Crew.CANDIDATES) do
        if c.id == candId then return c end
    end
    return nil
end

local function findContract(contractId)
    for _, ct in ipairs(Crew.CONTRACTS) do
        if ct.id == contractId then return ct end
    end
    return Crew.CONTRACTS[1]
end

function Crew.Ensure(s)
    if not s or not s.p1 then return nil end
    local p1 = s.p1
    p1.crew = p1.crew or {
        rep = 10,
        members = {},
        orderPool = {},
        pendingPayouts = {},
        lastPostCycle = 0,
        lastNpcOrderCycle = 0,
        orderSeq = 0,
        treatBonus = {},
    }
    local cr = p1.crew
    cr.rep = cr.rep or 10
    cr.members = cr.members or {}
    cr.orderPool = cr.orderPool or {}
    cr.pendingPayouts = cr.pendingPayouts or {}
    cr.treatBonus = cr.treatBonus or {}
    cr.orderSeq = cr.orderSeq or 0
    return cr
end

function Crew.GetCandidateTrust(s, cand)
    if not s or not cand then return 0 end
    if cand.sourceType == "npc" then
        return (s.npcs and s.npcs[cand.id] and s.npcs[cand.id].trust) or 10
    end
    return (s.p1 and s.p1.buddies and s.p1.buddies[cand.id] and s.p1.buddies[cand.id].trust) or 0
end

function Crew.AddCandidateTrust(s, cand, delta)
    if not s or not cand then return end
    local d = delta or 0
    if d > 0 then
        d = math.max(1, math.floor(d * Skills.TrustGainMul(s) + 0.5))
    end
    if cand.sourceType == "npc" then
        if s.npcs and s.npcs[cand.id] then
            s.npcs[cand.id].trust = State.Clamp((s.npcs[cand.id].trust or 10) + d, 0, 100)
        end
    else
        if s.p1 and s.p1.buddies and s.p1.buddies[cand.id] then
            s.p1.buddies[cand.id].trust = State.Clamp((s.p1.buddies[cand.id].trust or 8) + d, 0, 100)
        end
    end
end

function Crew.GetMember(s, memberId)
    local cr = Crew.Ensure(s)
    if not cr then return nil end
    for i, m in ipairs(cr.members) do
        if m.id == memberId then return m, i end
    end
    return nil
end

function Crew.CalcContractWage(contractId, bossPay)
    local ct = findContract(contractId)
    if ct.fixedWage then
        return math.max(14, math.min(math.max(14, bossPay - 6), ct.fixedWage))
    end
    return math.max(12, math.floor((bossPay or 50) * (ct.share or 0.50) + 0.5))
end

local function makeOrder(s, cr, rng, forceWhale)
    local rep = cr.rep or 10
    local cands = {}
    for _, t in ipairs(Crew.ORDER_TEMPLATES) do
        if rep >= (t.minRep or 0) then
            if not forceWhale or t.whale then
                cands[#cands + 1] = t
            end
        end
    end
    if #cands == 0 then cands = Crew.ORDER_TEMPLATES end
    local idx = rng and rng:Int(1, #cands) or 1
    local tmpl = cands[idx]
    local vol = rng and (0.90 + rng:Next() * 0.25) or 1.0
    local repMul = 1.0 + math.min(0.35, rep * 0.004)
    local skillPayMul = Skills.CrewPayMul(s)
    if forceWhale or tmpl.whale then
        skillPayMul = skillPayMul * Skills.BossOrderMul(s)
    end
    local pay = math.floor(tmpl.basePay * vol * repMul * skillPayMul + 0.5)
    cr.orderSeq = (cr.orderSeq or 0) + 1
    local g = Games.Get(tmpl.key)
    return {
        uid = cr.orderSeq,
        gameKey = tmpl.key,
        gameShort = g and g.short or tmpl.key,
        title = tmpl.title,
        bossPay = pay,
        duration = tmpl.duration,
        diff = tmpl.diff or 0,
        whale = tmpl.whale == true,
        sourceTag = forceWhale and "人脉肥单" or (tmpl.whale and "大老板单" or "大厅急单"),
    }
end

function Crew.RefreshOrders(s, rng, targetCount)
    local cr = Crew.Ensure(s)
    if not cr then return end
    local cap = targetCount or (3 + math.min(2, math.floor((cr.rep or 10) / 25)))
    while #cr.orderPool > cap do
        table.remove(cr.orderPool, 1)
    end
    while #cr.orderPool < cap do
        cr.orderPool[#cr.orderPool + 1] = makeOrder(s, cr, rng, false)
    end
end

function Crew.OnNewCycle(s, rng)
    local cr = Crew.Ensure(s)
    if not cr then return end
    cr.orderPool = {}
    Crew.RefreshOrders(s, rng)
end

function Crew.PostAdForOrders(s, rng, useEnergy)
    local cr = Crew.Ensure(s)
    if not cr then return false end
    local cyc = (s.p1 and s.p1.cycleIndex) or 1
    if (cr.lastPostCycle or 0) == cyc and (cr.postCountThisCycle or 0) >= 2 then
        State.Toast("本周期已发帖两次，歇会儿再来")
        return false
    end
    if useEnergy then
        if (s.p1.st.en or 0) < 6 then
            State.Toast("精力不足6，没精神发帖揽单")
            return false
        end
        s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 5)
    else
        if (s.cash or 0) < 10 then
            State.Toast("置顶发帖费需要 ¥10")
            return false
        end
        s.cash = s.cash - 10
        State.RecordExpense(s, 10, "other")
    end
    if cr.lastPostCycle ~= cyc then
        cr.lastPostCycle = cyc
        cr.postCountThisCycle = 0
    end
    cr.postCountThisCycle = (cr.postCountThisCycle or 0) + 1
    cr.orderPool[#cr.orderPool + 1] = makeOrder(s, cr, rng, false)
    cr.orderPool[#cr.orderPool + 1] = makeOrder(s, cr, rng, (cr.rep or 10) >= 16)
    while #cr.orderPool > 6 do table.remove(cr.orderPool, 1) end
    Audio.Play("wb_phone")
    State.Toast("发帖置顶成功，新进2张订单！")
    State.Bump(s)
    return true
end

function Crew.RequestNpcOrder(s, rng)
    local cr = Crew.Ensure(s)
    if not cr then return false end
    local cyc = (s.p1 and s.p1.cycleIndex) or 1
    if (cr.lastNpcOrderCycle or 0) == cyc then
        State.Toast("本周期已找熟人要过高价单")
        return false
    end
    cr.lastNpcOrderCycle = cyc
    local ord = makeOrder(s, cr, rng, true)
    table.insert(cr.orderPool, 1, ord)
    while #cr.orderPool > 6 do table.remove(cr.orderPool) end
    Audio.Play("wb_bigdrop")
    State.Toast("熟人私发肥单：报酬 ¥" .. ord.bossPay)
    State.Bump(s)
    return true
end

function Crew.TreatBeforeTalk(s, candId)
    local cr = Crew.Ensure(s)
    local cand = findCand(candId)
    if not cr or not cand then return false end
    if (cr.treatBonus[candId] or 0) >= 12 then
        State.Toast("刚才已经请过" .. cand.name .. "喝红牛了")
        return false
    end
    if (s.cash or 0) < 12 then
        State.Toast("请喝冰红牛需要 ¥12")
        return false
    end
    s.cash = s.cash - 12
    State.RecordExpense(s, 12, "social")
    cr.treatBonus[candId] = 12
    Crew.AddCandidateTrust(s, cand, 5)
    Audio.Play("wb_eat")
    State.Toast("请喝红牛！好感+5 · 谈薪易成")
    State.Bump(s)
    return true
end

function Crew.CanNegotiate(s, candId, contractId)
    local cr = Crew.Ensure(s)
    local cand = findCand(candId)
    local ct = findContract(contractId)
    if not cr or not cand or not ct then return false, "目标无效" end
    if Crew.GetMember(s, candId) then return false, "已加入小队" end
    local trust = Crew.GetCandidateTrust(s, cand)
    local bonus = (cr.treatBonus and cr.treatBonus[candId]) or 0
    local need = (cand.reqTrust or 35) + (ct.reqExtra or 0)
    if (trust + bonus) < need then
        return false, string.format("需情%d", need)
    end
    return true, nil
end

function Crew.Recruit(s, candId, contractId, rng)
    local cr = Crew.Ensure(s)
    local cand = findCand(candId)
    local ct = findContract(contractId)
    if not cr or not cand or not ct then return false, "目标无效" end
    if #cr.members >= 4 then
        State.Toast("小队最多招募 4 位核心兄弟")
        return false, "小队已满"
    end
    local ok, _ = Crew.CanNegotiate(s, candId, contractId)
    if not ok then
        local trust = Crew.GetCandidateTrust(s, cand)
        local bonus = (cr.treatBonus and cr.treatBonus[candId]) or 0
        local need = (cand.reqTrust or 35) + (ct.reqExtra or 0)
        local diff = math.max(1, need - trust - bonus)
        State.Toast(string.format("%s摆手：好感至少要%d（还差%d）", cand.name, need, diff))
        return false, string.format("需情%d", need)
    end
    cr.treatBonus[candId] = 0
    local m = {
        id = cand.id,
        name = cand.name,
        seatLabel = cand.seatLabel,
        portrait = cand.portrait,
        specialty = cand.specialty,
        specialtyName = cand.specialtyName,
        baseWinRate = cand.baseWinRate,
        speedMul = cand.speedMul,
        contractId = ct.id,
        contractName = ct.name,
        loyalty = ct.initLoyalty,
        morale = ct.initMorale,
        owedWage = 0,
        owedCount = 0,
        strike = false,
        bonusWin = 0,
        activeOrder = nil,
        doneCount = 0,
        totalPaid = 0,
    }
    cr.members[#cr.members + 1] = m
    Audio.Play("wb_upgrade")
    State.Float("招募 " .. cand.name, "gold")
    State.Toast(cand.name .. "入队！合同：" .. ct.name)
    State.AddLog(s, string.format("招募%s加入网吧小队（%s）", cand.name, ct.name))
    State.Bump(s)
    return true, m
end

function Crew.AssignOrder(s, memberId, orderUid)
    local cr = Crew.Ensure(s)
    local m = Crew.GetMember(s, memberId)
    if not cr or not m then return false end
    if m.strike then
        State.Toast(m.name .. "被欠薪罢工中，先补清欠款！")
        return false
    end
    if m.activeOrder then
        State.Toast(m.name .. "手里还打着一单呢")
        return false
    end
    local ordIdx, ord = nil, nil
    for i, o in ipairs(cr.orderPool) do
        if o.uid == orderUid then ordIdx = i; ord = o; break end
    end
    if not ord then
        State.Toast("订单已被接走或过期")
        return false
    end
    table.remove(cr.orderPool, ordIdx)
    local wage = Crew.CalcContractWage(m.contractId, ord.bossPay)
    m.activeOrder = {
        uid = ord.uid,
        gameKey = ord.gameKey,
        title = ord.title,
        bossPay = ord.bossPay,
        contractWage = wage,
        duration = ord.duration,
        elapsed = 0,
        diff = ord.diff or 0,
        careBonus = 0,
        bonusWin = m.bonusWin or 0,
    }
    m.bonusWin = 0
    Audio.Play("wb_click")
    State.Toast(string.format("派给%s：%s（%d分）", m.name, ord.title, ord.duration))
    State.Bump(s)
    return true
end

function Crew.CareMember(s, memberId)
    local cr = Crew.Ensure(s)
    local m = Crew.GetMember(s, memberId)
    if not cr or not m then return false end
    if (s.cash or 0) < 8 then
        State.Toast("买泡面可乐慰劳需 ¥8")
        return false
    end
    s.cash = s.cash - 8
    State.RecordExpense(s, 8, "social")
    m.morale = math.min(100, (m.morale or 70) + 15)
    m.loyalty = math.min(100, (m.loyalty or 65) + 4)
    if m.activeOrder then
        m.activeOrder.careBonus = math.min(0.15, (m.activeOrder.careBonus or 0) + 0.10)
    end
    Audio.Play("wb_eat")
    State.Float(m.name .. " 士气+15", "green")
    State.Toast("送去泡面可乐，本单成单率+10%")
    State.Bump(s)
    return true
end

function Crew.TickMinute(s, rng)
    local cr = Crew.Ensure(s)
    if not cr or #(cr.members or {}) == 0 then return end
    for _, m in ipairs(cr.members) do
        local ao = m.activeOrder
        if ao then
            local step = (m.speedMul or 1.0) * Skills.CrewSpeedMul(s)
            ao.elapsed = (ao.elapsed or 0) + step
            if ao.elapsed >= (ao.duration or 60) then
                local specMatch = (m.specialty == "all" or m.specialty == ao.gameKey)
                local specBonus = specMatch and 0.08 or -0.04
                local morBonus = (((m.morale or 70) - 65) * 0.002)
                local winChance = math.max(0.45, math.min(0.97,
                    (m.baseWinRate or 0.80) + specBonus + morBonus + (ao.careBonus or 0) + (ao.bonusWin or 0) + Skills.CrewWinBonus(s) - (ao.diff or 0)))
                local won = (not rng) or (rng:Next() < winChance)
                m.activeOrder = nil
                m.morale = math.max(25, (m.morale or 70) - 8)
                cr.orderSeq = (cr.orderSeq or 0) + 1
                if won then
                    s.cash = (s.cash or 0) + ao.bossPay
                    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + ao.bossPay
                    State.RecordIncome(s, ao.bossPay, "boost")
                    m.doneCount = (m.doneCount or 0) + 1
                    cr.pendingPayouts[#cr.pendingPayouts + 1] = {
                        uid = cr.orderSeq,
                        win = true,
                        memberId = m.id,
                        memberName = m.name,
                        portrait = m.portrait,
                        orderTitle = ao.title,
                        bossPay = ao.bossPay,
                        contractWage = ao.contractWage,
                        contractName = m.contractName,
                    }
                    Skills.AddPoints(s, 2)
                    Audio.Play("wb_cash")
                    State.Toast(string.format("老板先打¥%d！请给%s结薪", ao.bossPay, m.name))
                    State.AddLog(s, string.format("小弟%s完成【%s】，老板打全款 ¥%d（待发薪）", m.name, ao.title, ao.bossPay))
                else
                    local lossAmt = math.max(15, math.floor(ao.bossPay * 0.35 + 0.5))
                    cr.pendingPayouts[#cr.pendingPayouts + 1] = {
                        uid = cr.orderSeq,
                        win = false,
                        memberId = m.id,
                        memberName = m.name,
                        portrait = m.portrait,
                        orderTitle = ao.title,
                        bossPay = ao.bossPay,
                        lossAmt = lossAmt,
                        contractWage = ao.contractWage,
                    }
                    Audio.Play("wb_alert")
                    State.Toast(string.format("%s冲单翻车，待复盘处理", m.name))
                    State.AddLog(s, string.format("小弟%s【%s】冲单翻车，需处理赔付", m.name, ao.title))
                end
                State.Bump(s)
            end
        end
    end
end

function Crew.ResolvePayout(s, payoutUid, choiceId)
    local cr = Crew.Ensure(s)
    if not cr then return false end
    local pIdx, po = nil, nil
    for i, item in ipairs(cr.pendingPayouts) do
        if item.uid == payoutUid then pIdx = i; po = item; break end
    end
    if not po then return false end

    local m, mIdx = Crew.GetMember(s, po.memberId)
    local cand = findCand(po.memberId)

    if po.win then
        local wage = po.contractWage or 28
        if choiceId == "full" then
            if (s.cash or 0) < wage then
                State.Toast("现金不够全额发薪 ¥" .. wage)
                return false
            end
            s.cash = s.cash - wage
            State.RecordExpense(s, wage, "other")
            if m then
                m.loyalty = math.min(100, (m.loyalty or 65) + 8)
                m.morale = math.min(100, (m.morale or 70) + 10)
                m.totalPaid = (m.totalPaid or 0) + wage
            end
            cr.rep = math.min(100, (cr.rep or 10) + 2)
            Crew.AddCandidateTrust(s, cand, 4)
            Audio.Play("wb_cash")
            State.Toast(string.format("实发¥%d，%s干劲十足！", wage, po.memberName))
        elseif choiceId == "bonus" then
            local pay = wage + 10
            if (s.cash or 0) < pay then
                State.Toast("现金不够发红包薪水 ¥" .. pay)
                return false
            end
            s.cash = s.cash - pay
            State.RecordExpense(s, pay, "other")
            if m then
                m.loyalty = math.min(100, (m.loyalty or 65) + 15)
                m.morale = math.min(100, (m.morale or 70) + 18)
                m.bonusWin = 0.12
                m.totalPaid = (m.totalPaid or 0) + pay
            end
            cr.rep = math.min(100, (cr.rep or 10) + 4)
            Crew.AddCandidateTrust(s, cand, 7)
            Audio.Play("wb_bigdrop")
            State.Toast(string.format("豪爽+10红包！%s下把必爆", po.memberName))
        elseif choiceId == "skim" then
            local pay = math.floor(wage * 0.5)
            if (s.cash or 0) < pay then
                State.Toast("现金连半薪 ¥" .. pay .. " 都不够")
                return false
            end
            s.cash = s.cash - pay
            if pay > 0 then State.RecordExpense(s, pay, "other") end
            Audio.Play("wb_alert")
            if m then
                m.loyalty = math.max(0, (m.loyalty or 65) - 18)
                m.morale = math.max(10, (m.morale or 70) - 22)
                m.totalPaid = (m.totalPaid or 0) + pay
                Crew.AddCandidateTrust(s, cand, -10)
                if m.loyalty < 30 then
                    table.remove(cr.members, mIdx)
                    cr.rep = math.max(0, (cr.rep or 10) - 8)
                    State.Toast(m.name .. "掀桌退队！口碑-8")
                    State.AddLog(s, m.name .. "因被克扣工钱当场退队，传坏口碑")
                else
                    State.Toast(string.format("只发¥%d黑下¥%d，忠诚-18", pay, wage - pay))
                end
            end
        elseif choiceId == "owe" then
            Audio.Play("wb_alert")
            if m then
                m.owedWage = (m.owedWage or 0) + wage
                m.owedCount = (m.owedCount or 0) + 1
                m.loyalty = math.max(0, (m.loyalty or 65) - 12)
                m.morale = math.max(10, (m.morale or 70) - 15)
                Crew.AddCandidateTrust(s, cand, -6)
                if m.owedCount >= 2 then
                    m.strike = true
                    State.Toast(m.name .. "欠薪两次，开始罢工！")
                else
                    State.Toast(string.format("先欠¥%d，%s脸色不太好", wage, m.name))
                end
            end
        else
            return false
        end
    else
        local loss = po.lossAmt or 20
        if choiceId == "cover" then
            local bill = math.min(s.cash or 0, loss)
            if bill > 0 then
                s.cash = s.cash - bill
                State.RecordExpense(s, bill, "other")
            end
            if m then
                m.loyalty = math.min(100, (m.loyalty or 65) + 6)
                m.morale = math.min(100, (m.morale or 70) + 8)
            end
            cr.rep = math.min(100, (cr.rep or 10) + 2)
            Audio.Play("wb_click")
            State.Toast(string.format("自己兜底¥%d，保住口碑", bill))
        elseif choiceId == "deduct" then
            local bill = math.min(s.cash or 0, math.floor(loss * 0.4))
            if bill > 0 then
                s.cash = s.cash - bill
                State.RecordExpense(s, bill, "other")
            end
            if m then
                m.loyalty = math.max(0, (m.loyalty or 65) - 15)
                m.morale = math.max(15, (m.morale or 70) - 16)
                Crew.AddCandidateTrust(s, cand, -6)
            end
            Audio.Play("wb_alert")
            State.Toast("小弟分担赔偿，忠诚-15")
        elseif choiceId == "fire" then
            if m and mIdx then table.remove(cr.members, mIdx) end
            cr.rep = math.max(0, (cr.rep or 10) - 3)
            Audio.Play("wb_alert")
            State.Toast("已辞退 " .. po.memberName)
        else
            return false
        end
    end

    table.remove(cr.pendingPayouts, pIdx)
    State.Bump(s)
    return true
end

function Crew.PayOwedWage(s, memberId)
    local cr = Crew.Ensure(s)
    local m = Crew.GetMember(s, memberId)
    if not cr or not m or (m.owedWage or 0) <= 0 then return false end
    local owed = m.owedWage
    if (s.cash or 0) < owed then
        State.Toast("补齐欠薪需要 ¥" .. owed)
        return false
    end
    s.cash = s.cash - owed
    State.RecordExpense(s, owed, "other")
    m.owedWage = 0
    m.owedCount = 0
    m.strike = false
    m.loyalty = math.min(100, (m.loyalty or 50) + 14)
    m.morale = math.min(100, (m.morale or 50) + 18)
    m.totalPaid = (m.totalPaid or 0) + owed
    Audio.Play("wb_cash")
    State.Toast(string.format("补清¥%d，%s复工！", owed, m.name))
    State.Bump(s)
    return true
end

return Crew
