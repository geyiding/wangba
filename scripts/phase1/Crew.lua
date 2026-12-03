-- ============================================================================
-- Crew: 网吧全员图鉴（常驻/流动访客） + 20小时长线收服门槛 + 个人/小弟统一订单池
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local Crew = {}

-- 全网吧 8 位熟人/常客/流动过客（带俯视图坐标 gx, gy；流动人员到天离开、被收服后永久常驻）
Crew.ROSTER = {
    {
        id = "ajie",
        name = "阿杰",
        seatLabel = "大厅37号机",
        zone = "hall",
        gx = 0.18, gy = 0.74,
        portrait = "ui_hd/portraits/buddy_ajie.png",
        sourceType = "buddy",
        permanent = true,
        specialty = "gold",
        specialtyName = "毒奶粉代肝",
        baseWinRate = 0.84,
        speedMul = 1.12,
        intro = "常驻老主顾，手速稳，接代肝单从不掉链子。",
    },
    {
        id = "dapeng",
        name = "大鹏",
        seatLabel = "大厅39号机",
        zone = "hall",
        gx = 0.50, gy = 0.78,
        portrait = "ui_hd/portraits/buddy_dapeng.png",
        sourceType = "buddy",
        permanent = true,
        specialty = "raid",
        specialtyName = "八宝粥护航",
        baseWinRate = 0.82,
        speedMul = 1.08,
        intro = "跑刀架枪一把好手，总窝在大厅边座摸金。",
    },
    {
        id = "xiaoya",
        name = "小雅",
        seatLabel = "电竞B12",
        zone = "esports",
        gx = 0.18, gy = 0.45,
        portrait = "ui_hd/portraits/buddy_xiaoya.png",
        sourceType = "buddy",
        permanent = true,
        specialty = "boost",
        specialtyName = "农药/连麦单",
        baseWinRate = 0.86,
        speedMul = 1.15,
        intro = "电竞区高分女神，只要按时结账就能稳稳冲分。",
    },
    {
        id = "laoli",
        name = "老李",
        seatLabel = "大厅休息区",
        zone = "hall",
        gx = 0.82, gy = 0.74,
        portrait = "ui_hd/portraits/npc_xiaoliu.png",
        sourceType = "npc",
        permanent = true,
        specialty = "all",
        specialtyName = "全能老油条",
        baseWinRate = 0.78,
        speedMul = 1.00,
        intro = "老网吧混子，哪款游戏缺人都能替一脚。",
    },
    {
        id = "akai",
        name = "阿凯",
        seatLabel = "电竞B06",
        zone = "esports",
        gx = 0.50, gy = 0.45,
        portrait = "ui_hd/portraits/npc_kshen.png",
        sourceType = "visitor",
        permanent = false,
        stayDays = 5,
        specialty = "boost",
        specialtyName = "农药巅峰打手",
        baseWinRate = 0.88,
        speedMul = 1.16,
        intro = "路过南城讨生活的高校代练，过阵子可能搬走，收了就留下。",
    },
    {
        id = "dayong",
        name = "大勇",
        seatLabel = "包厢V01",
        zone = "booth",
        gx = 0.24, gy = 0.17,
        portrait = "ui_hd/portraits/npc_abiao.png",
        sourceType = "visitor",
        permanent = false,
        stayDays = 6,
        specialty = "raid",
        specialtyName = "硬核搜打撤",
        baseWinRate = 0.86,
        speedMul = 1.05,
        intro = "退伍后闲着兜风包厢，撤离意识老道但只住几天。",
    },
    {
        id = "yanjing",
        name = "眼镜哥",
        seatLabel = "电竞B09",
        zone = "esports",
        gx = 0.82, gy = 0.45,
        portrait = "ui_hd/portraits/npc_laozhao.png",
        sourceType = "visitor",
        permanent = false,
        stayDays = 5,
        specialty = "gold",
        specialtyName = "多开脚本流",
        baseWinRate = 0.84,
        speedMul = 1.18,
        intro = "前外包程序猿，偶尔来通宵刷图赚房费。",
    },
    {
        id = "alin",
        name = "阿琳",
        seatLabel = "包厢V02",
        zone = "booth",
        gx = 0.76, gy = 0.17,
        portrait = "ui_hd/portraits/npc_feijie.png",
        sourceType = "visitor",
        permanent = false,
        stayDays = 6,
        specialty = "companion",
        specialtyName = "语音气氛组",
        baseWinRate = 0.85,
        speedMul = 1.10,
        intro = "声音甜的兼职主播，随时可能接外单换场子。",
    },
}

Crew.CANDIDATES = Crew.ROSTER

Crew.CONTRACTS = {
    { id = "fair",  name = "五五分成",   share = 0.50, fixedWage = nil, reqExtra = 0,  initLoyalty = 72, initMorale = 80, tag = "小弟拿50% · 稳签",  desc = "公道对半开，达到招募门槛必签，忠诚高不易跑。" },
    { id = "skim",  name = "三五六五抽", share = 0.35, fixedWage = nil, reqExtra = 10, initLoyalty = 58, initMorale = 70, tag = "小弟拿35% · 省钱",  desc = "需多 10 好感，抽成厚但初始忠诚略低。" },
    { id = "fixed", name = "一口价¥28",  share = nil,  fixedWage = 28,  reqExtra = 5,  initLoyalty = 66, initMorale = 76, tag = "固定¥28/单 · 吃溢价", desc = "每单固定发 ¥28，抢到大老板肥单你净赚差价。" },
}

-- 9 类差异化订单池（接下后可在「我的订单」由自己亲打或转派小弟）
Crew.ORDER_TEMPLATES = {
    { id = "t_gold_abyss",  key = "gold",      title = "深渊全图代肝包天", basePay = 52, duration = 60, diff = 0.00, minRep = 0,  whale = false },
    { id = "t_raid_escort", key = "raid",      title = "八宝粥绝密护航单", basePay = 66, duration = 60, diff = 0.04, minRep = 0,  whale = false },
    { id = "t_boost_star",  key = "boost",     title = "农药星耀晋级加急", basePay = 58, duration = 60, diff = 0.02, minRep = 0,  whale = false },
    { id = "t_comp_voice",  key = "companion", title = "比心包厢开麦伴游", basePay = 62, duration = 60, diff = 0.00, minRep = 12, whale = false },
    { id = "t_gold_carry",  key = "gold",      title = "团本带老板清票单", basePay = 74, duration = 90, diff = 0.04, minRep = 16, whale = true },
    { id = "t_priv_rush",   key = "private",   title = "传世沙城抢首杀单", basePay = 88, duration = 90, diff = 0.06, minRep = 24, whale = true },
    { id = "t_boost_king",  key = "boost",     title = "老板通宵千分冲榜", basePay = 96, duration = 90, diff = 0.08, minRep = 30, whale = true },
    { id = "t_raid_boss",   key = "raid",      title = "老板包出大红专车", basePay = 112, duration = 120, diff = 0.10, minRep = 42, whale = true },
    { id = "t_acc_guild",   key = "account",   title = "梦幻五开帮战代管", basePay = 124, duration = 120, diff = 0.05, minRep = 55, whale = true },
}

local function findPerson(id)
    for _, c in ipairs(Crew.ROSTER) do
        if c.id == id then return c end
    end
    return nil
end

local function findContract(cid)
    for _, ct in ipairs(Crew.CONTRACTS) do
        if ct.id == cid then return ct end
    end
    return Crew.CONTRACTS[1]
end

function Crew.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.crew = s.p1.crew or {
        rep = 10, members = {}, orderPool = {}, acceptedOrders = {},
        pendingPayouts = {}, visitors = {}, lastDailyVisitDay = 0,
        lastPostCycle = 0, lastNpcOrderCycle = 0, orderSeq = 0, treatBonus = {},
    }
    local cr = s.p1.crew
    cr.rep = cr.rep or 10
    cr.members = cr.members or {}
    cr.orderPool = cr.orderPool or {}
    cr.acceptedOrders = cr.acceptedOrders or {}
    cr.pendingPayouts = cr.pendingPayouts or {}
    cr.visitors = cr.visitors or {}
    cr.treatBonus = cr.treatBonus or {}
    cr.orderSeq = cr.orderSeq or 0
    return cr
end

function Crew.InitRoster(s, rng)
    local cr = Crew.Ensure(s)
    if not cr then return end
    for idx, p in ipairs(Crew.ROSTER) do
        if not cr.visitors[p.id] then
            local initPresent = p.permanent or (p.id == "akai" or p.id == "alin")
            cr.visitors[p.id] = {
                present = initPresent,
                trust = (p.id == "laoli" and 18) or (p.permanent and 10) or 6,
                stayLeft = p.permanent and 999 or (p.stayDays or 5),
                returnInDays = initPresent and 0 or (idx % 3 + 1),
                chattedDay = 0,
                treatedDay = 0,
            }
        end
    end
    if (cr.lastDailyVisitDay or 0) <= 0 then
        cr.lastDailyVisitDay = s.day or 1
    end
end

function Crew.GetVisitorState(s, personId)
    local cr = Crew.Ensure(s)
    if not cr then return nil end
    if not cr.visitors or not next(cr.visitors) then
        Crew.InitRoster(s)
    end
    local vs = cr.visitors[personId]
    if not vs then
        local p = findPerson(personId)
        vs = {
            present = (p and p.permanent) or false,
            trust = 8,
            stayLeft = (p and p.stayDays) or 5,
            returnInDays = 2,
            chattedDay = 0,
            treatedDay = 0,
        }
        cr.visitors[personId] = vs
    end
    return vs
end

function Crew.IsPresent(s, personId)
    if Crew.GetMember(s, personId) then return true end
    local vs = Crew.GetVisitorState(s, personId)
    return vs and vs.present == true
end

function Crew.GetCandidateTrust(s, personOrId)
    local p = type(personOrId) == "table" and personOrId or findPerson(personOrId)
    if not s or not p then return 0 end
    local vs = Crew.GetVisitorState(s, p.id)
    local vTrust = (vs and vs.trust) or 0
    if p.sourceType == "npc" and s.npcs and s.npcs[p.id] then
        return math.max(vTrust, s.npcs[p.id].trust or 0)
    elseif p.sourceType == "buddy" and s.p1 and s.p1.buddies and s.p1.buddies[p.id] then
        return math.max(vTrust, s.p1.buddies[p.id].trust or 0)
    end
    return vTrust
end

function Crew.AddCandidateTrust(s, personOrId, delta)
    local p = type(personOrId) == "table" and personOrId or findPerson(personOrId)
    if not s or not p then return end
    local d = delta or 0
    if d > 0 then
        d = math.max(1, math.floor(d * Skills.TrustGainMul(s) + 0.5))
    end
    local vs = Crew.GetVisitorState(s, p.id)
    local nextV = State.Clamp((Crew.GetCandidateTrust(s, p)) + d, 0, 100)
    if vs then vs.trust = nextV end
    if p.sourceType == "npc" and s.npcs and s.npcs[p.id] then
        s.npcs[p.id].trust = nextV
    elseif p.sourceType == "buddy" and s.p1 and s.p1.buddies and s.p1.buddies[p.id] then
        s.p1.buddies[p.id].trust = nextV
    end
end

function Crew.OnNewDay(s, rng)
    local cr = Crew.Ensure(s)
    if not cr then return end
    Crew.InitRoster(s, rng)
    if cr.lastDailyVisitDay == (s.day or 1) then return end
    cr.lastDailyVisitDay = s.day or 1

    for _, p in ipairs(Crew.ROSTER) do
        local vs = Crew.GetVisitorState(s, p.id)
        local hired = Crew.GetMember(s, p.id) ~= nil
        if hired or p.permanent then
            vs.present = true
            vs.stayLeft = 999
        elseif vs.present then
            vs.stayLeft = (vs.stayLeft or 3) - 1
            if vs.stayLeft <= 0 then
                vs.present = false
                vs.returnInDays = rng and rng:Int(3, 6) or 4
                State.Toast(string.format("流动熟客【%s】换了城市不再常来（%d天后或再重逢）", p.name, vs.returnInDays))
                State.AddLog(s, p.name .. " 退掉包厢离开了这家网吧")
            end
        else
            vs.returnInDays = (vs.returnInDays or 2) - 1
            if vs.returnInDays <= 0 then
                vs.present = true
                vs.stayLeft = rng and rng:Int(4, 7) or 5
                State.AddLog(s, p.name .. " 又背着包回极速网吧包机了")
            end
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

function Crew.GetRosterPerson(id)
    return findPerson(id)
end

-- 网吧全员统一互动：聊天 / 请客散烟 / 开黑组队
function Crew.InteractPerson(s, personId, action)
    if not s or s.phase ~= 1 then return false end
    local p = findPerson(personId)
    if not p then return false end
    if not Crew.IsPresent(s, personId) then
        State.Toast(p.name .. "今天不在网吧，过几天再看看")
        return false
    end
    local vs = Crew.GetVisitorState(s, personId)
    local curDay = s.day or 1

    if action == "chat" then
        if (vs.chattedDay or 0) == curDay then
            State.Toast("今天已经跟" .. p.name .. "吹过水啦")
            return false
        end
        vs.chattedDay = curDay
        Crew.AddCandidateTrust(s, p, 3)
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 3)
        Audio.Play("wb_click")
        State.Toast(string.format("和%s聊近况：好感提升，心情+3", p.name))
        State.Bump(s)
        return true
    elseif action == "treat" then
        if (vs.treatedDay or 0) == curDay then
            State.Toast("今天已经请过" .. p.name .. "喝水散烟了")
            return false
        end
        if (s.cash or 0) < 10 then
            State.Toast("请客买水递烟需要 ¥10")
            return false
        end
        s.cash = s.cash - 10
        State.RecordExpense(s, 10, "social")
        vs.treatedDay = curDay
        Crew.AddCandidateTrust(s, p, 5)
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 4)
        Audio.Play("wb_eat")
        State.Toast(string.format("请%s喝冰可乐(-¥10)：好感大涨!", p.name))
        State.Bump(s)
        return true
    elseif action == "squad" then
        local tr = Crew.GetCandidateTrust(s, p)
        if tr < 30 then
            State.Toast(string.format("好感满 30 才肯与你双排开黑（当前%d）", math.floor(tr)))
            return false
        end
        if (s.p1.buddySlicesLeft or 0) > 0 then
            State.Toast("已有组队伙伴在车上，先打完当前3小时")
            return false
        end
        s.p1.activeBuddy = p.id
        s.p1.buddySlicesLeft = 6
        s.p1.buddyBonusEarned = 0
        Audio.Play("wb_upgrade")
        State.Toast(string.format("与%s组队开黑 3 小时！", p.name))
        State.Bump(s)
        return true
    end
    return false
end

-- 20小时长线小弟收服硬性门槛（按在编人数阶梯抬高：天数 / 亲手单 / 口碑 / 好感）
function Crew.GetRecruitGate(s)
    local cr = Crew.Ensure(s)
    local n = cr and #(cr.members or {}) or 0
    if n == 0 then
        return { slot = 1, minDay = 4,  minOrders = 6,  minRep = 22, trust = 65 }
    elseif n == 1 then
        return { slot = 2, minDay = 9,  minOrders = 18, minRep = 38, trust = 75 }
    elseif n == 2 then
        return { slot = 3, minDay = 16, minOrders = 35, minRep = 58, trust = 85 }
    else
        return { slot = 4, minDay = 25, minOrders = 60, minRep = 78, trust = 92 }
    end
end

function Crew.CalcContractWage(contractId, bossPay)
    local ct = findContract(contractId)
    if ct.fixedWage then
        return math.max(14, math.min(math.max(14, bossPay - 6), ct.fixedWage))
    end
    return math.max(12, math.floor((bossPay or 50) * (ct.share or 0.50) + 0.5))
end

local function makeOrderFromTemplate(s, cr, tmpl, rng, forceWhale)
    local rep = cr.rep or 10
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
        tmplId = tmpl.id,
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

-- 按口碑动态扩容 + 严格按模板去重，杜绝3张一模一样的重复单
function Crew.RefreshOrders(s, rng, targetCount)
    local cr = Crew.Ensure(s)
    if not cr then return end
    local rep = cr.rep or 10
    local dynamicCap = (rep >= 70) and 6 or ((rep >= 45) and 4 or ((rep >= 20) and 3 or 2))
    local cap = targetCount or dynamicCap
    while #cr.orderPool > cap do
        table.remove(cr.orderPool, 1)
    end
    local usedTmpl = {}
    for _, o in ipairs(cr.orderPool) do
        usedTmpl[o.tmplId or o.title] = true
    end
    local cands = {}
    for _, t in ipairs(Crew.ORDER_TEMPLATES) do
        if rep >= (t.minRep or 0) and not usedTmpl[t.id] then
            cands[#cands + 1] = t
        end
    end
    if #cands == 0 then
        for _, t in ipairs(Crew.ORDER_TEMPLATES) do
            if not usedTmpl[t.id] then cands[#cands + 1] = t end
        end
    end
    while #cr.orderPool < cap and #cands > 0 do
        local pickIdx = rng and rng:Int(1, #cands) or 1
        local tmpl = table.remove(cands, pickIdx)
        usedTmpl[tmpl.id] = true
        cr.orderPool[#cr.orderPool + 1] = makeOrderFromTemplate(s, cr, tmpl, rng, false)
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
    local used = {}
    for _, o in ipairs(cr.orderPool) do used[o.tmplId or o.title] = true end
    local pool = {}
    for _, t in ipairs(Crew.ORDER_TEMPLATES) do
        if (cr.rep or 10) >= (t.minRep or 0) and not used[t.id] then pool[#pool + 1] = t end
    end
    if #pool == 0 then pool = Crew.ORDER_TEMPLATES end
    for k = 1, 2 do
        local idx = rng and rng:Int(1, #pool) or 1
        local tmpl = table.remove(pool, idx) or Crew.ORDER_TEMPLATES[k]
        cr.orderPool[#cr.orderPool + 1] = makeOrderFromTemplate(s, cr, tmpl, rng, tmpl.whale == true)
        if #pool == 0 then pool = Crew.ORDER_TEMPLATES end
    end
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
    local whales = {}
    for _, t in ipairs(Crew.ORDER_TEMPLATES) do
        if t.whale then whales[#whales + 1] = t end
    end
    local idx = rng and rng:Int(1, #whales) or 1
    local ord = makeOrderFromTemplate(s, cr, whales[idx] or Crew.ORDER_TEMPLATES[5], rng, true)
    table.insert(cr.orderPool, 1, ord)
    while #cr.orderPool > 6 do table.remove(cr.orderPool) end
    Audio.Play("wb_bigdrop")
    State.Toast("熟人私发肥单：报酬 ¥" .. ord.bossPay)
    State.Bump(s)
    return true
end

function Crew.TreatBeforeTalk(s, candId)
    local cr = Crew.Ensure(s)
    local cand = findPerson(candId)
    if not cr or not cand then return false end
    if not Crew.IsPresent(s, candId) then
        State.Toast(cand.name .. "今天不在网吧")
        return false
    end
    local vs = Crew.GetVisitorState(s, candId)
    if (vs.treatedDay or 0) == (s.day or 1) then
        State.Toast("今天已请过" .. cand.name .. "喝红牛了，明天再来")
        return false
    end
    if (s.cash or 0) < 12 then
        State.Toast("请喝冰红牛需要 ¥12")
        return false
    end
    s.cash = s.cash - 12
    State.RecordExpense(s, 12, "social")
    vs.treatedDay = s.day or 1
    cr.treatBonus[candId] = math.min(12, (cr.treatBonus[candId] or 0) + 5)
    Crew.AddCandidateTrust(s, cand, 5)
    Audio.Play("wb_eat")
    State.Toast("请喝红牛！好感大涨")
    State.Bump(s)
    return true
end

function Crew.CanNegotiate(s, candId, contractId)
    local cr = Crew.Ensure(s)
    local cand = findPerson(candId)
    local ct = findContract(contractId)
    if not cr or not cand or not ct then return false, "目标无效" end
    if Crew.GetMember(s, candId) then return false, "已在队" end
    if not Crew.IsPresent(s, candId) then return false, "人不在" end

    local gate = Crew.GetRecruitGate(s)
    local day = s.day or 1
    local selfDone = (s.p1 and s.p1.talents and s.p1.talents.stats and s.p1.talents.stats.ordersSelfDone) or 0
    local rep = cr.rep or 10
    if day < gate.minDay then
        return false, string.format("需第%d天", gate.minDay)
    end
    if selfDone < gate.minOrders then
        return false, string.format("需亲%d单", gate.minOrders)
    end
    if rep < gate.minRep then
        return false, string.format("需口碑%d", gate.minRep)
    end
    local trust = Crew.GetCandidateTrust(s, cand)
    local needTrust = math.min(100, (gate.trust or 65) + (ct.reqExtra or 0))
    if trust < needTrust then
        return false, string.format("需情%d", needTrust)
    end
    return true, nil
end

function Crew.Recruit(s, candId, contractId, rng)
    local cr = Crew.Ensure(s)
    local cand = findPerson(candId)
    local ct = findContract(contractId)
    if not cr or not cand or not ct then return false, "目标无效" end
    if #cr.members >= 4 then
        State.Toast("核心班底最多招募 4 位兄弟")
        return false, "小队已满"
    end
    local ok, reason = Crew.CanNegotiate(s, candId, contractId)
    if not ok then
        local gate = Crew.GetRecruitGate(s)
        local needTrust = math.min(100, (gate.trust or 65) + (ct.reqExtra or 0))
        State.Toast(string.format("尚不能签%s：%s（门槛:第%d天/亲打%d单/口碑%d/情%d）",
            cand.name, reason or "条件不足", gate.minDay, gate.minOrders, gate.minRep, needTrust))
        return false, reason
    end
    cr.treatBonus[candId] = 0
    local vs = Crew.GetVisitorState(s, candId)
    if vs then
        vs.present = true
        vs.stayLeft = 999
    end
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
    State.Toast(string.format("%s正式加入小队并常驻网吧！合同：%s", cand.name, ct.name))
    State.AddLog(s, string.format("招募%s签约入队（%s）", cand.name, ct.name))
    State.Bump(s)
    return true, m
end

-- 接取订单进入「我的订单」池（可亲自去打，或人手富余时再派给小弟）
function Crew.AcceptOrder(s, orderUid)
    local cr = Crew.Ensure(s)
    if not cr then return false, "状态异常" end
    if #(cr.acceptedOrders or {}) >= 5 then
        State.Toast("「我的订单」最多同时接 5 单，先交付手头的吧")
        return false, "订单已满"
    end
    local oIdx, ord = nil, nil
    for i, item in ipairs(cr.orderPool) do
        if item.uid == orderUid then oIdx = i; ord = item; break end
    end
    if not ord then
        State.Toast("这张订单已被同行抢走了")
        return false, "订单已失效"
    end
    table.remove(cr.orderPool, oIdx)
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    ord.status = "waiting"
    ord.runner = nil
    ord.elapsed = 0
    ord.acceptedAt = absMin
    ord.deadlineMin = absMin + math.max(180, (ord.duration or 60) * 4)
    cr.acceptedOrders[#cr.acceptedOrders + 1] = ord
    Audio.Play("wb_click")
    State.Toast("已接单【" .. ord.title .. "】，可在「我的订单」开打或转派")
    State.Bump(s)
    return true, ord
end

function Crew.StartSelfOrder(s, orderUid)
    local cr = Crew.Ensure(s)
    if not s or not s.p1 or not cr then return false, "状态异常" end
    if not s.p1.pcOnline then
        State.Toast("请先点底部「开机」刷卡上机，再来亲自接打订单！")
        return false, "未开机"
    end
    local ord = nil
    for _, o in ipairs(cr.acceptedOrders) do
        if o.uid == orderUid then ord = o; break end
    end
    if not ord then
        local ok, acc = Crew.AcceptOrder(s, orderUid)
        if not ok then return false, acc end
        ord = acc
    end
    if ord.status == "running" then
        State.Toast("这张订单已在执行中")
        return false, "执行中"
    end
    for _, o in ipairs(cr.acceptedOrders) do
        if o.status == "running" and o.runner == "self" then
            State.Toast("你手头已在亲自打单【" .. o.title .. "】，先打完这一张")
            return false, "已有亲打单"
        end
    end
    local Work = require("phase1/Work")
    local hasOpen = (Work.CountWindows(s, ord.gameKey) > 0)
    if not hasOpen then
        local okOpen, reason = Work.OpenWindow(s, ord.gameKey, {
            bypassBoostCheck = true,
            orderTitle = ord.title,
            bossPay = ord.bossPay,
            duration = ord.duration,
        })
        if not okOpen then return false, reason end
    end
    ord.status = "running"
    ord.runner = "self"
    ord.elapsed = 0
    Audio.Play("wb_click")
    State.Toast(string.format("亲自开打【%s】：完成后全款 +¥%d 入袋！", ord.title, ord.bossPay))
    State.Bump(s)
    return true, ord
end

function Crew.AssignAcceptedOrder(s, memberId, orderUid)
    local cr = Crew.Ensure(s)
    local m = Crew.GetMember(s, memberId)
    if not cr or not m then return false, "小弟无效" end
    if m.strike then
        State.Toast(m.name .. "被欠薪罢工中，先去发薪结清！")
        return false, "罢工中"
    end
    if m.activeOrder then
        State.Toast(m.name .. "手头正在打单，稍等片刻")
        return false, "忙碌中"
    end
    local ord = nil
    for _, item in ipairs(cr.acceptedOrders) do
        if item.uid == orderUid then ord = item; break end
    end
    if not ord then
        State.Toast("订单不存在或已结束")
        return false, "订单无效"
    end
    if ord.status == "running" then
        State.Toast("该单已在推进中")
        return false, "执行中"
    end
    ord.status = "running"
    ord.runner = m.id
    ord.elapsed = 0
    local wage = Crew.CalcContractWage(m.contractId, ord.bossPay)
    m.activeOrder = {
        uid = ord.uid,
        gameKey = ord.gameKey,
        title = ord.title,
        bossPay = ord.bossPay,
        contractWage = wage,
        duration = ord.duration or 60,
        elapsed = 0,
        diff = ord.diff or 0,
        careBonus = 0,
        bonusWin = m.bonusWin or 0,
    }
    m.bonusWin = 0
    Audio.Play("wb_click")
    State.Toast(string.format("已转派 %s 打【%s】（约%d分，谈定给他¥%d）", m.name, ord.title, ord.duration, wage))
    State.Bump(s)
    return true
end

function Crew.AssignOrder(s, memberId, orderUid)
    local cr = Crew.Ensure(s)
    if not cr then return false end
    for _, item in ipairs(cr.orderPool) do
        if item.uid == orderUid then
            local ok = Crew.AcceptOrder(s, orderUid)
            if not ok then return false end
            break
        end
    end
    return Crew.AssignAcceptedOrder(s, memberId, orderUid)
end

function Crew.CareMember(s, memberId)
    local m = Crew.GetMember(s, memberId)
    if not m or not m.activeOrder then
        State.Toast("当前未在打单，无需加餐")
        return false
    end
    if (s.cash or 0) < 8 then
        State.Toast("送火腿泡面加餐需要 ¥8")
        return false
    end
    s.cash = s.cash - 8
    State.RecordExpense(s, 8, "food")
    m.activeOrder.careBonus = math.min(0.14, (m.activeOrder.careBonus or 0) + 0.08)
    m.morale = math.min(100, (m.morale or 70) + 12)
    Audio.Play("wb_eat")
    State.Toast("送去热泡面！士气+12 · 胜率+8%")
    State.Bump(s)
    return true
end

local function removeAcceptedByUid(cr, uid)
    for i, o in ipairs(cr.acceptedOrders or {}) do
        if o.uid == uid then
            table.remove(cr.acceptedOrders, i)
            return
        end
    end
end

function Crew.TickMinute(s, rng)
    local cr = Crew.Ensure(s)
    if not cr then return end
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)

    -- 1) 推进「亲自接打」的订单（必须玩家电脑开着对应游戏窗口且非睡眠状态）
    if s.p1 and not s.p1.sleeping then
        local wins = s.p1.windows or {}
        for i = #cr.acceptedOrders, 1, -1 do
            local ao = cr.acceptedOrders[i]
            if ao.status == "running" and ao.runner == "self" then
                local hasGame = false
                for _, w in ipairs(wins) do
                    if w.key == ao.gameKey then hasGame = true; break end
                end
                if hasGame then
                    ao.elapsed = (ao.elapsed or 0) + 1
                    if ao.elapsed >= (ao.duration or 60) then
                        table.remove(cr.acceptedOrders, i)
                        s.cash = (s.cash or 0) + (ao.bossPay or 50)
                        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + (ao.bossPay or 50)
                        State.RecordIncome(s, ao.bossPay or 50, "boost")
                        cr.rep = math.min(100, (cr.rep or 10) + 3)
                        Skills.AddStat(s, "ordersSelfDone", 1)
                        Audio.Play("wb_bigdrop")
                        State.Float("亲打交付 +¥" .. (ao.bossPay or 50), "gold")
                        State.Toast(string.format("亲自交付【%s】全款 +¥%d · 口碑+3！", ao.title, ao.bossPay or 50))
                        State.AddLog(s, string.format("亲自完成订单【%s】净收 ¥%d", ao.title, ao.bossPay or 50))
                        State.Bump(s)
                    end
                end
            elseif ao.status == "waiting" and ao.deadlineMin and absMin > ao.deadlineMin then
                table.remove(cr.acceptedOrders, i)
                cr.rep = math.max(0, (cr.rep or 10) - 3)
                Audio.Play("wb_alert")
                State.Toast("订单【" .. ao.title .. "】超时未打，老板撤单（口碑-3）")
                State.Bump(s)
            end
        end
    end

    -- 2) 推进小弟代打订单
    for _, m in ipairs(cr.members) do
        local ao = m.activeOrder
        if ao then
            local step = (m.speedMul or 1.0) * Skills.CrewSpeedMul(s)
            ao.elapsed = (ao.elapsed or 0) + step
            for _, acc in ipairs(cr.acceptedOrders or {}) do
                if acc.uid == ao.uid then acc.elapsed = ao.elapsed; break end
            end
            if ao.elapsed >= (ao.duration or 60) then
                local specMatch = (m.specialty == "all" or m.specialty == ao.gameKey)
                local specBonus = specMatch and 0.08 or -0.04
                local morBonus = (((m.morale or 70) - 65) * 0.002)
                local winChance = math.max(0.45, math.min(0.97,
                    (m.baseWinRate or 0.80) + specBonus + morBonus + (ao.careBonus or 0) + (ao.bonusWin or 0) + Skills.CrewWinBonus(s) - (ao.diff or 0)))
                local won = (not rng) or (rng:Next() < winChance)
                removeAcceptedByUid(cr, ao.uid)
                m.activeOrder = nil
                m.morale = math.max(25, (m.morale or 70) - 8)
                cr.orderSeq = (cr.orderSeq or 0) + 1
                if won then
                    s.cash = (s.cash or 0) + ao.bossPay
                    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + ao.bossPay
                    State.RecordIncome(s, ao.bossPay, "boost")
                    m.doneCount = (m.doneCount or 0) + 1
                    Skills.AddStat(s, "ordersCrewDone", 1)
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
    local cand = findPerson(po.memberId)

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
            Crew.AddCandidateTrust(s, cand, 8)
            Audio.Play("wb_bigdrop")
            State.Toast(string.format("多发¥10红包！%s下把胜率+12%%", po.memberName))
        elseif choiceId == "skim" then
            local pay = math.max(6, math.floor(wage * 0.5))
            if (s.cash or 0) < pay then
                State.Toast("现金不够发 ¥" .. pay)
                return false
            end
            s.cash = s.cash - pay
            State.RecordExpense(s, pay, "other")
            local kept = wage - pay
            cr.rep = math.max(0, (cr.rep or 10) - 4)
            Crew.AddCandidateTrust(s, cand, -14)
            Audio.Play("wb_alert")
            if m then
                m.loyalty = math.max(0, (m.loyalty or 65) - 26)
                m.morale = math.max(15, (m.morale or 70) - 24)
                m.totalPaid = (m.totalPaid or 0) + pay
                if m.loyalty <= 22 and mIdx then
                    table.remove(cr.members, mIdx)
                    State.Toast(string.format("克扣太狠多拿¥%d，%s摔耳机辞职走了！", kept, po.memberName))
                    State.AddLog(s, po.memberName .. "因被克扣工资愤怒退队")
                else
                    State.Toast(string.format("黑心克扣省下¥%d！%s脸色铁青（忠-26）", kept, po.memberName))
                end
            end
        elseif choiceId == "owe" then
            cr.rep = math.max(0, (cr.rep or 10) - 2)
            Audio.Play("wb_alert")
            if m then
                m.owedWage = (m.owedWage or 0) + wage
                m.owedCount = (m.owedCount or 0) + 1
                m.loyalty = math.max(0, (m.loyalty or 65) - 14)
                m.morale = math.max(15, (m.morale or 70) - 18)
                if m.owedCount >= 2 then
                    m.strike = true
                    State.Toast(string.format("连续欠薪 ¥%d！%s坐地罢工停单！", m.owedWage, po.memberName))
                else
                    State.Toast(string.format("先欠着¥%d画大饼，%s勉强同意先记账", wage, po.memberName))
                end
            end
        end
    else
        local loss = po.lossAmt or 20
        if choiceId == "cover" then
            local pay = math.min(s.cash or 0, loss)
            s.cash = (s.cash or 0) - pay
            State.RecordExpense(s, pay, "other")
            cr.rep = math.min(100, (cr.rep or 10) + 3)
            if m then
                m.loyalty = math.min(100, (m.loyalty or 65) + 12)
                m.morale = math.min(100, (m.morale or 70) + 14)
            end
            Audio.Play("wb_click")
            State.Toast(string.format("自己兜底赔老板¥%d，保住口碑与兄弟心", pay))
        elseif choiceId == "deduct" then
            cr.rep = math.max(0, (cr.rep or 10) - 2)
            local half = math.min(s.cash or 0, math.floor(loss * 0.4))
            s.cash = (s.cash or 0) - half
            State.RecordExpense(s, half, "other")
            if m then
                m.loyalty = math.max(0, (m.loyalty or 65) - 16)
                m.morale = math.max(15, (m.morale or 70) - 20)
            end
            Audio.Play("wb_alert")
            State.Toast(string.format("扣小弟赔偿共担，个人掏¥%d", half))
        elseif choiceId == "fire" then
            cr.rep = math.max(0, (cr.rep or 10) - 5)
            if mIdx then table.remove(cr.members, mIdx) end
            Audio.Play("wb_alert")
            State.Toast(po.memberName .. "已被辞退清理出队")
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
        State.Toast("补发欠薪需要现金 ¥" .. owed)
        return false
    end
    s.cash = s.cash - owed
    State.RecordExpense(s, owed, "other")
    m.totalPaid = (m.totalPaid or 0) + owed
    m.owedWage = 0
    m.owedCount = 0
    m.strike = false
    m.loyalty = math.min(100, (m.loyalty or 50) + 14)
    m.morale = math.min(100, (m.morale or 50) + 16)
    Audio.Play("wb_cash")
    State.Toast(string.format("补清欠薪 ¥%d！%s重新上机干活", owed, m.name))
    State.Bump(s)
    return true
end

function Crew.HasOrderAlert(s)
    local cr = s and s.p1 and s.p1.crew
    if not cr then return false end
    return #(cr.pendingPayouts or {}) > 0 or #(cr.acceptedOrders or {}) > 0
end

return Crew
