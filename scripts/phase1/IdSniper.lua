-- ============================================================================
-- IdSniper: 新游开服抢注（极品短ID / 热服靓号 / 满签初始号）
--   * 唯一入口：智能手机主屏「抢注靓号」App（3x2 纯图格 + 底部详情操作）
--   * 与技能高度联动：极速手速流(抢短ID)、多开控场术(多开靓号&养号溢价)、
--     江湖防坑眼光(辨识水军凉游)、大老板客源网(土豪包圆溢价) + 网吧机位光纤加成
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local IdSniper = {}

IdSniper.MAX_HOLDINGS = 8
IdSniper.EN_COST = { probe = 2, snipe = 6, polish = 5, sell = 3 }

IdSniper.CAT_META = {
    short = {
        key = "short",
        label = "极品短ID",
        icon = "Textures/ui_hd/icons/id_short.png",
        costMin = 24, costMax = 52,
        baseProb = 0.44,
        baseValMul = 2.55,
    },
    lucky = {
        key = "lucky",
        label = "热服靓号",
        icon = "Textures/ui_hd/icons/id_lucky.png",
        costMin = 38, costMax = 88,
        baseProb = 0.56,
        baseValMul = 2.10,
    },
    starter = {
        key = "starter",
        label = "开服初始号",
        icon = "Textures/ui_hd/icons/id_starter.png",
        costMin = 18, costMax = 45,
        baseProb = 0.72,
        baseValMul = 1.78,
    },
}

local TEMPLATES = {
    short   = { "一区2字「星」", "首区短ID「墨」", "热门服「烬」", "跨服短名「夜」", "怀旧服「风」", "赛季名「渊」" },
    lucky   = { "8888888尾号", "66666极品区号", "99999连号位", "00001首登档", "5201314情侣号", "111111至尊编号" },
    starter = { "首日双SSR初始", "十连满签开荒号", "零氪红装开局号", "双卡齐备首充号", "限定卡池顶配号", "新区战令起步号" },
}

local SEAT_FIBER_BONUS = {
    hall    = 0.00,
    esports = 0.08,
    booth   = 0.15,
}

local HYPE_META = {
    hot  = { label = "真爆款·排队1万+", col = "gold",  dayMuls = { 1.00, 1.55, 2.25, 2.75, 2.35, 1.85 } },
    warm = { label = "稳健热服·有承接", col = "green", dayMuls = { 1.00, 1.25, 1.52, 1.62, 1.48, 1.32 } },
    cold = { label = "水军凉游·谨防砸手", col = "red",   dayMuls = { 1.00, 0.80, 0.65, 0.52, 0.45, 0.40 } },
}

local function getGameProfBonus(s, gameKey)
    local sk = (s and s.p1 and s.p1.skill and s.p1.skill[gameKey]) or 5
    return math.min(0.10, math.max(0, sk - 5) * 0.0025)
end

function IdSniper.GetSeatFiberBonus(s)
    local seat = (s and s.p1 and s.p1.seat) or "hall"
    return SEAT_FIBER_BONUS[seat] or 0
end

function IdSniper.CalcOfferWinRate(s, offer)
    if not offer then return 0.5, "" end
    local fiber = IdSniper.GetSeatFiberBonus(s)
    local apm = Skills.SniperSpeedBonus(s)
    local macro = Skills.SniperMultiBonus(s)
    local skPart = (offer.cat == "short") and (apm * 1.15 + macro * 0.35) or (macro * 1.0 + apm * 0.5)
    local prof = getGameProfBonus(s, offer.gameKey)
    local prob = math.min(0.95, math.max(0.22, (offer.baseProb or 0.55) + skPart + fiber + prof))
    local note = string.format("技能+%.0f%% 光纤+%.0f%% 熟练+%.0f%%", skPart * 100, fiber * 100, prof * 100)
    return prob, note
end

function IdSniper.Ensure(s, rng)
    if not s or not s.p1 then return nil end
    s.p1.idSniper = s.p1.idSniper or {
        lastRefreshDay = 0, seq = 0, offers = {}, holdings = {},
        unread = false, profitTotal = 0, snipedCount = 0, soldCount = 0,
    }
    local sn = s.p1.idSniper
    sn.offers = sn.offers or {}
    sn.holdings = sn.holdings or {}
    if #sn.offers == 0 then
        IdSniper.RefreshDaily(s, rng, true)
    end
    return sn
end

function IdSniper.RefreshDaily(s, rng, force)
    if not s or not s.p1 then return nil end
    s.p1.idSniper = s.p1.idSniper or {
        lastRefreshDay = 0, seq = 0, offers = {}, holdings = {},
        unread = false, profitTotal = 0, snipedCount = 0, soldCount = 0,
    }
    local sn = s.p1.idSniper
    local day = s.day or 1
    if (not force) and sn.lastRefreshDay == day and #sn.offers > 0 then
        return sn.offers
    end
    sn.lastRefreshDay = day

    local cats = { "short", "short", "lucky", "lucky", "starter", "starter" }
    local gOrder = Games.ORDER or { "gold", "raid", "boost", "companion", "private", "account" }
    local out = {}
    local hasHot = false

    for i = 1, 6 do
        sn.seq = (sn.seq or 0) + 1
        local catKey = cats[i]
        local meta = IdSniper.CAT_META[catKey]
        local gKey = gOrder[((day + i - 1) % #gOrder) + 1] or "gold"
        local gCfg = Games.Get(gKey)
        local names = TEMPLATES[catKey]
        local rawName = names[((sn.seq + i - 1) % #names) + 1]
        local cost = (rng and rng:Int(meta.costMin, meta.costMax)) or math.floor((meta.costMin + meta.costMax) * 0.5)

        local hRoll = rng and rng:Next() or 0.45
        local hype = (hRoll < 0.28 and "hot") or (hRoll < 0.72 and "warm") or "cold"
        if i == 1 and not hasHot and hype == "cold" then hype = "hot" end
        if hype == "hot" then hasHot = true end

        local estBase = math.floor(cost * meta.baseValMul + 0.5)
        -- 假预告陷阱：约30%凉游在未探测前会伪装成高热度水吧论坛热词
        local fakeBluff = (hype == "cold") and ((rng and rng:Next() or 0.5) < 0.45)
        local surfaceHypeText = (hype == "hot" or fakeBluff) and "宣发火爆·预约高" or (hype == "warm" and "开服热门·口碑稳" or "低调开服·热度一般")

        out[#out + 1] = {
            uid = "sn_" .. day .. "_" .. sn.seq,
            cat = catKey,
            catLabel = meta.label,
            icon = meta.icon,
            gameKey = gKey,
            gameShort = gCfg and gCfg.short or "热门新游",
            title = (gCfg and gCfg.short or "新游") .. "·" .. rawName,
            cost = cost,
            estVal = estBase,
            baseProb = meta.baseProb,
            hype = hype,
            surfaceHint = surfaceHypeText,
            probed = false,
            probeFailed = false,
            sniped = false,
        }
    end
    sn.offers = out
    sn.unread = false
    return out, hasHot
end

function IdSniper.ProbeOffer(s, uid, rng)
    local sn = IdSniper.Ensure(s, rng)
    if not sn then return false, "数据异常" end
    for _, o in ipairs(sn.offers) do
        if o.uid == uid then
            if o.probed then
                State.Toast("该开服目标已完成热度侦察")
                return false, "已侦察"
            end
            if ((s.p1.st and s.p1.st.en) or 0) < 2 then
                State.Toast("查开服论坛热度需要 2 点精力")
                return false, "精力不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 2)
            local prob = math.min(0.96, 0.64 + Skills.SniperScamSense(s))
            local roll = rng and rng:Next() or 0.4
            o.probed = true
            if roll <= prob then
                o.probeFailed = false
                local hm = HYPE_META[o.hype] or HYPE_META.warm
                o.probeNote = hm.label
                Audio.Play("wb_click")
                State.Toast(string.format("查清真实热度：【%s】%s", o.title, hm.label))
            else
                o.probeFailed = true
                o.probeNote = "水军刷屏太多·看不准真实留存"
                Audio.Play("wb_click")
                State.Toast("评论全在刷屏，点「防坑眼光」可破")
            end
            State.Bump(s)
            return true, nil
        end
    end
    return false, "目标已下线"
end

function IdSniper.AttemptSnipe(s, uid, rng)
    local sn = IdSniper.Ensure(s, rng)
    if not sn then return false, "数据异常" end
    if #(sn.holdings or {}) >= IdSniper.MAX_HOLDINGS then
        State.Toast("号库已满（上限 " .. IdSniper.MAX_HOLDINGS .. " 个），先出手几个再抢！")
        return false, "号库已满"
    end
    for _, o in ipairs(sn.offers) do
        if o.uid == uid then
            if o.sniped then
                State.Toast("这个开服席位已经抢注处理过了")
                return false, "已处理"
            end
            if (s.cash or 0) < o.cost then
                State.Toast("抢注准备金不足 ¥" .. o.cost)
                return false, "现金不足"
            end
            if ((s.p1.st and s.p1.st.en) or 0) < IdSniper.EN_COST.snipe then
                State.Toast("卡点抢注需要至少 6 点精力")
                return false, "精力不足"
            end

            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - IdSniper.EN_COST.snipe)
            s.cash = s.cash - o.cost
            State.RecordExpense(s, o.cost, "invest")
            o.sniped = true

            local winProb = IdSniper.CalcOfferWinRate(s, o)
            local roll = rng and rng:Next() or 0.5
            if roll <= winProb then
                local hm = HYPE_META[o.hype] or HYPE_META.warm
                local initVal = (o.hype == "hot") and math.floor(o.cost * 1.45)
                    or ((o.hype == "warm") and math.floor(o.cost * 1.20) or math.floor(o.cost * 0.90))
                sn.holdings[#sn.holdings + 1] = {
                    uid = o.uid,
                    cat = o.cat,
                    catLabel = o.catLabel,
                    icon = o.icon,
                    gameKey = o.gameKey,
                    gameShort = o.gameShort,
                    title = o.title,
                    cost = o.cost,
                    curVal = initVal,
                    hype = o.hype,
                    hypeRevealed = o.probed and (not o.probeFailed),
                    hypeLabel = (o.probed and not o.probeFailed) and hm.label or "热度酝酿中",
                    ageDays = 1,
                    polished = false,
                    boughtDay = s.day or 1,
                }
                sn.snipedCount = (sn.snipedCount or 0) + 1
                Skills.AddStat(s, "sniperWins", 1)
                State.AddDailyStat(s, "sniperActs", 1)
                Audio.Play("wb_bigdrop")
                State.Float("秒抢到手!", "gold")
                State.Toast(string.format("手速封神！抢到【%s】，当前估值 ¥%d（囤2-3天更肥）", o.title, initVal))
                State.AddLog(s, string.format("花¥%d抢注【%s】入库", o.cost, o.title))
                State.Bump(s)
                return true, true
            else
                -- 未抢到退回 65% 预留款，实损 35% 渠道手续费
                local refund = math.floor(o.cost * 0.65 + 0.5)
                if refund > 0 then s.cash = s.cash + refund end
                local netLoss = o.cost - refund
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 2)
                Audio.Play("wb_alert")
                State.Float("被脚本秒了 -¥" .. netLoss, "red")
                State.Toast(string.format("慢了 0.2 秒被号商脚本抢先！退回 ¥%d，净损 ¥%d", refund, netLoss))
                State.Bump(s)
                return true, false
            end
        end
    end
    return false, "目标不存在"
end

function IdSniper.PolishAccount(s, uid)
    local sn = IdSniper.Ensure(s)
    if not sn then return false, "数据异常" end
    for _, h in ipairs(sn.holdings) do
        if h.uid == uid then
            if h.polished then
                State.Toast("这个号已经镀金养过主线了")
                return false, "已镀金"
            end
            if (s.cash or 0) < 10 then
                State.Toast("养号镀金首充加速卡需 ¥10")
                return false, "现金不足"
            end
            if ((s.p1.st and s.p1.st.en) or 0) < 5 then
                State.Toast("做首日日常镀金需要 5 点精力")
                return false, "精力不足"
            end
            s.cash = s.cash - 10
            State.RecordExpense(s, 10, "invest")
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 5)

            local mul = 1.22 + Skills.GetLevel(s, "macro_ops") * 0.04 + getGameProfBonus(s, h.gameKey) * 0.5
            h.cost = (h.cost or 0) + 10
            h.curVal = math.max((h.curVal or 30) + 12, math.floor((h.curVal or 30) * mul + 0.5))
            h.polished = true
            h.hypeRevealed = true
            h.hypeLabel = (HYPE_META[h.hype] or HYPE_META.warm).label
            Audio.Play("wb_upgrade")
            State.Float("养号镀金 ¥" .. h.curVal, "cyan")
            State.Toast(string.format("【%s】做好全套初始战绩，估值涨至 ¥%d！", h.title, h.curVal))
            State.AddDailyStat(s, "sniperActs", 1)
            State.Bump(s)
            return true, nil
        end
    end
    return false, "未找到该号"
end

function IdSniper.CalcSellBreakdown(s, h)
    local raw = (h and h.curVal) or 0
    local laozhao = s and s.npcs and s.npcs.laozhao
    local freeTax = laozhao and laozhao.added and (laozhao.trust or 0) >= 20
    local taxRate = freeTax and 0 or 0.05
    local tax = math.floor(raw * taxRate + 0.5)
    return raw - tax, tax, freeTax
end

function IdSniper.SellHolding(s, uid, rng)
    local sn = IdSniper.Ensure(s)
    if not sn then return false, "数据异常" end
    for i, h in ipairs(sn.holdings) do
        if h.uid == uid then
            local sellEn = (IdSniper.EN_COST and IdSniper.EN_COST.sell) or 2
            if ((s.p1 and s.p1.st and s.p1.st.en) or 0) < sellEn then
                State.Toast(string.format("转手挂售需 %d 精力，先补状态", sellEn))
                return false, "精力不足"
            end
            local netBase, tax, freeTax = IdSniper.CalcSellBreakdown(s, h)
            local whaleProb = math.min(0.45, 0.06 + Skills.SniperWhaleBonus(s) + (State.GetFame(s) or 8) * 0.002)
            local whaleBonus = 0
            if (rng and rng:Next() or 0.9) < whaleProb then
                whaleBonus = math.max(8, math.floor(netBase * (0.14 + Skills.GetLevel(s, "boss_network") * 0.02) + 0.5))
            end
            local payout = math.max(10, netBase + whaleBonus)
            local profit = payout - (h.cost or 0)

            s.cash = (s.cash or 0) + payout
            if s.p1 and s.p1.st then
                s.p1.st.en = State.Clamp((s.p1.st.en or 0) - sellEn)
            end
            if profit > 0 then
                s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + profit
                Skills.AddStat(s, "sniperProfit", profit)
                State.RecordIncome(s, profit, "sniper", string.format("卖号净赚+¥%d", profit))
            end
            sn.profitTotal = (sn.profitTotal or 0) + profit
            sn.soldCount = (sn.soldCount or 0) + 1
            State.AddDailyStat(s, "sniperActs", 1)
            table.remove(sn.holdings, i)

            if whaleBonus > 0 then
                Audio.Play("wb_bigdrop")
                State.Float("榜一大哥高收 +¥" .. payout, "gold")
                State.Toast(string.format("大老板直接点名包下【%s】加价¥%d，实收 ¥%d（净赚¥%d）！", h.title, whaleBonus, payout, profit))
            elseif profit >= 0 then
                Audio.Play("wb_cash")
                State.Float(string.format("售出 +¥%d(净+%d)", payout, profit), "gold")
                State.Toast(string.format("转手【%s】实收 ¥%d%s（净赚 ¥%d）", h.title, payout, freeTax and "·老赵免税" or ("·扣税¥" .. tax), profit))
            else
                Audio.Play("wb_click")
                State.Float(string.format("割肉 +¥%d(%d)", payout, profit), "amber")
                State.Toast(string.format("凉游及时清仓【%s】回款 ¥%d（亏损 ¥%d）", h.title, payout, -profit))
            end
            State.AddLog(s, string.format("转手账号【%s】收¥%d（净%s¥%d）", h.title, payout, profit >= 0 and "+" or "-", math.abs(profit)))
            State.Bump(s)
            return true, profit
        end
    end
    return false, "号库里没有该账号"
end

function IdSniper.OnNewDay(s, rng)
    local sn = IdSniper.Ensure(s, rng)
    if not sn then return false end
    -- 演化手里囤号的估值（第2-3天为黄金出手窗口，凉游逐日阴跌）
    for _, h in ipairs(sn.holdings) do
        h.ageDays = (h.ageDays or 1) + 1
        local hm = HYPE_META[h.hype] or HYPE_META.warm
        local muls = hm.dayMuls
        local idx = math.min(#muls, math.max(1, h.ageDays))
        local jitter = 0.94 + ((rng and rng:Next() or 0.5) * 0.12)
        local targetMul = muls[idx] * (h.polished and 1.24 or 1.0) * jitter
        h.curVal = math.max(10, math.floor((h.cost or 30) * (IdSniper.CAT_META[h.cat] and IdSniper.CAT_META[h.cat].baseValMul or 2.0) * 0.58 * targetMul + 0.5))
        if h.ageDays >= 2 then
            h.hypeRevealed = true
            h.hypeLabel = hm.label
        end
    end
    local _, hasHot = IdSniper.RefreshDaily(s, rng, true)
    return hasHot
end

return IdSniper
