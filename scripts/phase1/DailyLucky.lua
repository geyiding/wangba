-- ============================================================================
-- DailyLucky: 极速早报 · 每日风口异象 · 仿真刮刮乐 · 前台锦鲤摇号（次日开奖）
--   * 每天 08:00 自动发布当日风口与免费早报刮刮卡
--   * 全周期保值大奖：1% 极速网吧干股 + 滚雪球头奖基金 + 多类全天强力 Buff/道具/精力
--   * 所有文案严格遵守 <20 字极简短句与零违禁词
-- ============================================================================
local State = require("core/State")
local Needs = require("phase1/Needs")
local PanDian = require("phase1/PanDian")
local Audio = require("core/AudioService")

local DailyLucky = {}

-- 每个未中头奖的已领取签累积一次，旧档中已经滚出的奖池不缩水。
DailyLucky.POOL_STEP = 400
DailyLucky.POOL_LIMIT = 15000
DailyLucky.GUARANTEE = 40
function DailyLucky.GrandChance(misses)
    if misses >= DailyLucky.GUARANTEE - 1 then return 1 end
    return 0.008 + misses * 0.001
end
DailyLucky.SCRATCH_GOAL = 0.68

local floor, min, max = math.floor, math.min, math.max

local function randInt(rng, lo, hi)
    if rng and rng.Int then return rng:Int(lo, hi) end
    return math.random(lo, hi)
end

local function randFloat(rng)
    if rng and rng.Next then return rng:Next() end
    return math.random()
end

-- 12 种每日全服风口异象（直接影响今日搬砖/出金/二阶段营收策略）
DailyLucky.TRENDS = {
    {
        id = "dnf_abyss",
        name = "深渊金光日",
        short = "毒奶粉产出+45%",
        desc = "今日毒奶粉产出+45% · 爆率↑",
        icon = "Textures/ui_hd/icons/cover_gold.png",
        accent = "gold",
        mods = { gameYield = { gold = 1.45 }, dropLuck = 0.25 },
    },
    {
        id = "mhxy_forge",
        name = "军火无级别日",
        short = "梦幻产出+45%",
        desc = "今日梦幻东游收益+45% · 极品↑",
        icon = "Textures/ui_hd/icons/cover_account.png",
        accent = "gold",
        mods = { gameYield = { account = 1.45 }, dropLuck = 0.25 },
    },
    {
        id = "raid_red",
        name = "暗区大红日",
        short = "八宝粥价值+45%",
        desc = "今日八宝粥搜刮+45% · 大红↑",
        icon = "Textures/ui_hd/icons/cover_raid.png",
        accent = "gold",
        mods = { gameYield = { raid = 1.45 }, dropLuck = 0.25 },
    },
    {
        id = "blade_frenzy",
        name = "沙城狂暴日",
        short = "一刀999产出+45%",
        desc = "今日一刀999元宝与光柱+45%",
        icon = "Textures/ui_hd/icons/cover_private.png",
        accent = "gold",
        mods = { gameYield = { private = 1.45 }, dropLuck = 0.20 },
    },
    {
        id = "moba_surge",
        name = "峡谷急单潮",
        short = "农药代练单+40%",
        desc = "今日农药峡谷代练单价+40%",
        icon = "Textures/ui_hd/icons/cover_boost.png",
        accent = "cyan",
        mods = { gameYield = { boost = 1.40 } },
    },
    {
        id = "live_whale",
        name = "榜一空降日",
        short = "连麦打赏+45%",
        desc = "今日暖心连麦打赏与涨粉+45%",
        icon = "Textures/ui_hd/icons/cover_companion.png",
        accent = "neonPink",
        mods = { gameYield = { companion = 1.45 } },
    },
    {
        id = "arcade_cup",
        name = "街机赏金赛",
        short = "经典街机现金+45%",
        desc = "今日 6 款经典小游戏赏金+45%",
        icon = "Textures/ui_hd/daily/icon_jackpot_chest.png",
        accent = "cyan",
        mods = { arcadeYield = 1.45 },
    },
    {
        id = "flip_bull",
        name = "硬件牛市日",
        short = "倒腾咸鱼+35%",
        desc = "今日网吧捡漏与二手倒腾+35%",
        icon = "Textures/ui_hd/daily/icon_buff_gold.png",
        accent = "gold",
        mods = { flipMul = 1.35, sellMul = 1.08 },
    },
    {
        id = "gold_boom",
        p2 = true,
        name = "全网金价狂欢",
        short = "全平台出金+18%",
        desc = "今日易金阁与阿彪收金+18%",
        icon = "Textures/ui_hd/daily/icon_buff_gold.png",
        accent = "gold",
        mods = { sellMul = 1.18, p2RevMul = 1.15 },
    },
    {
        id = "iron_stamina",
        name = "铁人续航日",
        short = "搬砖精力耗-25%",
        desc = "今日全游戏操作精力消耗-25%",
        icon = "Textures/ui_hd/daily/icon_buff_energy.png",
        accent = "green",
        mods = { enCostMul = 0.75 },
    },
    {
        id = "double_skill",
        p2 = true,
        name = "顿悟双倍日",
        short = "游戏熟练度×2",
        desc = "今日上机熟练度成长翻倍",
        icon = "Textures/ui_hd/daily/icon_buff_fame.png",
        accent = "cyan",
        mods = { skillXpMul = 2.0, p2TrafficMul = 1.20 },
    },
    {
        id = "cafe_boom",
        p2 = true,
        name = "全馆免机爆满日",
        short = "今日网费半价·客流↑",
        desc = "一阶段网费5折·二阶段客流+35%",
        icon = "Textures/ui_hd/daily/icon_buff_luck.png",
        accent = "gold",
        mods = { netFeeMul = 0.50, p2TrafficMul = 1.35 },
    },
}

DailyLucky.BUFF_DEFS = {
    lucky_god = {
        id = "lucky_god", name = "欧皇附体", short = "爆率+35%·产出+12%",
        icon = "Textures/ui_hd/daily/icon_buff_luck.png",
        mods = { dropLuck = 0.35, allYield = 1.12 },
    },
    mmo_frenzy = {
        id = "mmo_frenzy", name = "网游暴走令", short = "6款网游收益+35%",
        icon = "Textures/ui_hd/daily/icon_buff_gold.png",
        mods = { mmoYield = 1.35 },
    },
    arcade_streak = {
        id = "arcade_streak", name = "街机连胜卡", short = "6款街机收益+40%",
        icon = "Textures/ui_hd/daily/icon_jackpot_chest.png",
        mods = { arcadeYield = 1.40 },
    },
    gold_premium = {
        id = "gold_premium", name = "出金溢价券", short = "今日出金结算+18%",
        icon = "Textures/ui_hd/daily/icon_buff_gold.png",
        mods = { sellMul = 1.18 },
    },
    iron_liver = {
        id = "iron_liver", name = "铁人护肝盾", short = "今日耗精-28%",
        icon = "Textures/ui_hd/daily/icon_buff_energy.png",
        mods = { enCostMul = 0.72 },
    },
    skill_double = {
        id = "skill_double", name = "双倍顿悟茶", short = "今日熟练度翻倍",
        icon = "Textures/ui_hd/daily/icon_buff_fame.png",
        mods = { skillXpMul = 2.0 },
    },
    fame_surge = {
        id = "fame_surge", name = "人脉旺客符", short = "好感名气↑·客流+30%",
        icon = "Textures/ui_hd/daily/icon_buff_fame.png",
        mods = { trustMul = 1.8, fameMul = 1.8, p2TrafficMul = 1.30 },
    },
    vip_free_net = {
        id = "vip_free_net", name = "VIP免机特权", short = "今日网费全免·营收+25%",
        icon = "Textures/ui_hd/daily/icon_lucky_ticket.png",
        mods = { freeNetFee = true, p2RevMul = 1.25 },
    },
    koi_halo = {
        id = "koi_halo", name = "锦鲤干股光环", short = "全产出+25%·营收+25%",
        icon = "Textures/ui_hd/daily/icon_share_cert.png",
        mods = { allYield = 1.25, p2RevMul = 1.25, dropLuck = 0.25 },
    },
    anti_lag = {
        id = "anti_lag", name = "清凉极速盾", short = "今日全免老机卡顿",
        icon = "Textures/ui_hd/daily/icon_buff_energy.png",
        mods = { antiLag = true, allYield = 1.10 },
    },
}

local BUFF_POOL_KEYS = {
    "lucky_god", "mmo_frenzy", "arcade_streak", "gold_premium",
    "iron_liver", "skill_double", "fame_surge", "vip_free_net",
}
local P2_BUFF_POOL_KEYS = {
    "lucky_god", "fame_surge", "vip_free_net", "koi_halo", "gold_premium",
}

local function findTrend(id)
    for _, t in ipairs(DailyLucky.TRENDS) do
        if t.id == id then return t end
    end
    return DailyLucky.TRENDS[1]
end

local function scalePhaseCash(s, baseP1, baseP2)
    local isP2 = (s and s.phase == 2) or (s and s.pandian and (s.pandian.sharePct or 0) >= 30)
    if isP2 then return baseP2 end
    local dayMul = 1.0 + min(1.4, max(0, ((s and s.day or 1) - 1) * 0.08))
    return floor(baseP1 * dayMul + 0.5)
end

function DailyLucky.Ensure(s)
    if not s then return nil end
    s.dailyLucky = s.dailyLucky or {}
    local dl = s.dailyLucky
    dl.lastMorningDay = math.floor(tonumber(dl.lastMorningDay) or 0)
    dl.trendId = dl.trendId or DailyLucky.TRENDS[1].id
    dl.activeBuffs = dl.activeBuffs or {}
    dl.scratchedDay = math.floor(tonumber(dl.scratchedDay) or 0)
    dl.scratchProgress = tonumber(dl.scratchProgress) or 0
    dl.scratchClaimed = (dl.scratchClaimed == true)
    dl.jackpotPool = math.max(3000, math.floor(tonumber(dl.jackpotPool) or 3000))
    dl.scratchPity = math.max(0, math.floor(tonumber(dl.scratchPity) or 0))
    dl.lotteryPity = math.max(0, math.floor(tonumber(dl.lotteryPity) or 0))
    dl.grandSharesWon = math.max(0, math.floor(tonumber(dl.grandSharesWon) or 0))
    if type(dl.history) ~= "table" then dl.history = {} end
    return dl
end

local function buildScratchPrize(s, dl, rng, forceGrand)
    local sharesFull = s and s.pandian and ((s.pandian.sharePct or 0) >= 100)
    local pityBoost = (dl.scratchPity or 0) * 0.004
    local roll = randFloat(rng)
    local hitGrand = forceGrand or (roll < (0.025 + pityBoost)) or ((dl.scratchPity or 0) >= 24)
    if hitGrand then
        return {
            tier = "grand",
            kind = "share",
            sharePct = sharesFull and 0 or 1,
            cash = sharesFull and 6800 or 0,
            buffId = "koi_halo",
            enGain = 30,
            title = sharesFull and "独资分红大礼包" or "特奖·1%网吧干股",
            short = sharesFull and "分红¥6800+全产出25%" or "获赠1%干股+全产出25%",
            icon = "Textures/ui_hd/daily/icon_share_cert.png",
        }
    end

    local kindRoll = randFloat(rng)
    if kindRoll < 0.72 then
        if s.phase == 2 then
            local drinks = kindRoll < 0.36
            return {
                tier = "purple", kind = "stock", stockKey = drinks and "drinks" or "noodles",
                qty = drinks and 100 or 80, title = drinks and "冷饮批发箱" or "夜宵泡面箱",
                short = drinks and "水吧库存 +100 瓶" or "水吧库存 +80 份",
                icon = "Textures/ui_hd/reception/" .. (drinks and "rcp_bar_cola.png" or "rcp_bar_noodle.png"),
            }
        end
        if kindRoll < 0.32 then
            local amount = kindRoll < 0.09 and 50 or (kindRoll < 0.27 and 100 or 200)
            return {
                tier = "purple", kind = "recharge", cardGain = amount,
                title = "网费充值卡", short = "上网卡余额 +¥" .. amount,
                icon = "Textures/ui_hd/reception/rcp_recharge_" .. amount .. ".png",
            }
        end
        local id = kindRoll < 0.40 and "gpu" or (kindRoll < 0.56 and "keyboard" or "mouse")
        local cfg = require("phase1/Browser").GetCatalogItem(id)
        return {
            tier = id == "gpu" and "gold" or "purple", kind = "gear", gearId = id,
            title = cfg.shortName, icon = cfg.icon, resale = floor(cfg.baseVal * 0.8),
            short = id == "gpu" and "已上咸鱼货架 · 可出售" or "已上咸鱼货架 · 可装配",
        }
    elseif kindRoll < 0.82 then
        local bPool = (s and s.phase == 2) and P2_BUFF_POOL_KEYS or BUFF_POOL_KEYS
        local bKey = bPool[randInt(rng, 1, #bPool)]
        local bDef = DailyLucky.BUFF_DEFS[bKey]
        local bonusCash = scalePhaseCash(s, randInt(rng, 45, 95), randInt(rng, 320, 680))
        return {
            tier = (bKey == "lucky_god" or bKey == "vip_free_net") and "gold" or "purple",
            kind = "buff",
            buffId = bKey,
            cash = bonusCash,
            enGain = 20,
            title = bDef.name,
            short = string.format("%s·奖¥%d+精20", bDef.short, bonusCash),
            icon = bDef.icon,
        }
    else
        local cashAmt = scalePhaseCash(s, randInt(rng, 98, 228), randInt(rng, 520, 1480))
        return {
            tier = "blue",
            kind = "cash",
            cash = cashAmt,
            enGain = 15,
            title = "早安好运红包",
            short = string.format("现金+¥%d · 精力+15", cashAmt),
            icon = "Textures/ui_hd/daily/icon_jackpot_chest.png",
        }
    end
end

local function buildDrawResult(s, dl, ticket, rng)
    local myD = ticket.digits or { 1, 6, 8 }
    local pity = dl.lotteryPity or 0
    local r = randFloat(rng)
    local matches = 0
    if r < DailyLucky.GrandChance(pity) then
        matches = 3
    elseif r < 0.11 then
        matches = 2
    elseif r < 0.45 then
        matches = 1
    else
        matches = 0
    end

    local drawD = { myD[1], myD[2], myD[3] }
    local keepIdx = {}
    if matches == 3 then
        keepIdx = { [1] = true, [2] = true, [3] = true }
    elseif matches == 2 then
        local drop = randInt(rng, 1, 3)
        for i = 1, 3 do if i ~= drop then keepIdx[i] = true end end
    elseif matches == 1 then
        keepIdx[randInt(rng, 1, 3)] = true
    end
    for i = 1, 3 do
        if not keepIdx[i] then
            local alt = (myD[i] + randInt(rng, 1, 9)) % 10
            drawD[i] = alt
        end
    end

    local sharesFull = s and s.pandian and ((s.pandian.sharePct or 0) >= 100)
    local prize
    if matches == 3 then
        local poolCash = dl.jackpotPool or 3000
        prize = {
            tier = "grand",
            kind = "share",
            sharePct = sharesFull and 0 or 1,
            cash = poolCash + (sharesFull and 5000 or 0),
            buffId = "koi_halo",
            enGain = 40,
            title = sharesFull and ("独资头奖 ¥" .. (poolCash + 5000)) or ("头奖: 1%干股+¥" .. poolCash),
            short = "精力+40 · 当日产出及营收+25%",
            icon = "Textures/ui_hd/daily/icon_share_cert.png",
        }
    elseif matches == 2 then
        local bKey = BUFF_POOL_KEYS[randInt(rng, 1, #BUFF_POOL_KEYS)]
        local bDef = DailyLucky.BUFF_DEFS[bKey]
        local cashAmt = scalePhaseCash(s, randInt(rng, 180, 320), randInt(rng, 980, 1880))
        prize = {
            tier = "gold",
            kind = "buff",
            buffId = bKey,
            cash = cashAmt,
            enGain = 30,
            title = "二码命中·" .. bDef.name,
            short = string.format("%s·奖¥%d+精30", bDef.short, cashAmt),
            icon = bDef.icon,
        }
    elseif matches == 1 then
        local cashAmt = scalePhaseCash(s, randInt(rng, 68, 138), randInt(rng, 280, 620))
        prize = {
            tier = "purple",
            kind = "buff",
            buffId = "vip_free_net",
            cash = cashAmt,
            enGain = 20,
            title = "单码中签·今日免网费",
            short = string.format("今日免网费·¥%d+精力20", cashAmt),
            icon = "Textures/ui_hd/daily/icon_lucky_ticket.png",
        }
    else
        local bonusCard = scalePhaseCash(s, 28, 0)
        local bonusCash = (bonusCard == 0) and 220 or 38
        prize = {
            tier = "blue",
            kind = "sunshine",
            cardGain = bonusCard,
            cash = bonusCash,
            enGain = 15,
            title = "锦鲤阳光补给奖",
            short = (bonusCard > 0) and ("卡+¥28 钱+¥38·奖池累计") or ("现金+¥220 精+15·头奖基金↑"),
            icon = "Textures/ui_hd/daily/icon_buff_energy.png",
        }
    end

    return {
        day = s.day or 1,
        myDigits = { myD[1], myD[2], myD[3] },
        drawDigits = drawD,
        matches = matches,
        prize = prize,
        claimed = false,
    }
end

local function applyPrizeReward(s, dl, prize, sourceTag)
    if not s or not prize then return false end
    local msgs = {}
    local enteredPhase2 = false
    if prize.kind == "gear" then
        if require("phase1/Browser").GrantScratchGear(s, prize.gearId) then
            msgs[#msgs + 1] = "已上咸鱼货架"
        else
            prize.cash = prize.resale
            prize.short = (s.phase == 2 and "接手后折现 ¥" or "货架已满 · 折现 ¥") .. prize.cash
        end
    elseif prize.kind == "stock" then
        local stock = s.p2.barStock or {}
        s.p2.barStock = stock
        stock[prize.stockKey] = (stock[prize.stockKey] or 0) + prize.qty
        msgs[#msgs + 1] = prize.short
    elseif prize.kind == "recharge" and s.phase == 2 then
        prize.cash, prize.cardGain = prize.cardGain, 0
        prize.short = "接手后折现 ¥" .. prize.cash
    end
    local receivedCash = prize.cash or 0
    if (prize.sharePct or 0) > 0 then
        local ok, info = PanDian.GrantFreeShares(s, prize.sharePct, sourceTag or "早报头奖")
        if ok and info and (info.granted or 0) > 0 then
            msgs[#msgs + 1] = string.format("干股+%d%%", info.granted)
            dl.grandSharesWon = (dl.grandSharesWon or 0) + info.granted
            if info.enteredPhase2 then enteredPhase2 = true end
        else
            local altCash = 4200
            receivedCash = receivedCash + altCash
        end
    end
    if receivedCash > 0 then
        s.cash = (s.cash or 0) + receivedCash
        if s.phase == 1 then State.RecordIncome(s,receivedCash,"other",false) end
        msgs[#msgs + 1] = "+¥" .. receivedCash
    end
    if (prize.cardGain or 0) > 0 and s.p1 then
        s.p1.cardBalance = (s.p1.cardBalance or 0) + prize.cardGain
        msgs[#msgs + 1] = "网费+¥" .. prize.cardGain
    end
    if (prize.enGain or 0) > 0 or (prize.fuGain or 0) > 0 or (prize.moGain or 0) > 0 then
        Needs.ApplyFx(s, {
            en = prize.enGain or 0,
            fu = prize.fuGain or 0,
            mo = prize.moGain or 0,
        })
        if (prize.enGain or 0) > 0 then
            msgs[#msgs + 1] = "精+" .. prize.enGain
        end
    end
    if prize.freezeToday and s.p1 then
        local ab = State.EnsureAdBuffs(s)
        if ab then ab.needFreezeDays = max(ab.needFreezeDays or 0, 1) end
        msgs[#msgs + 1] = "今日护体"
    end
    if prize.grantDiscount and s.p1 then
        s.p1.phoneBuffs = s.p1.phoneBuffs or {}
        s.p1.phoneBuffs.laozhaoDiscount = true
        msgs[#msgs + 1] = "88折购号券"
    end
    if prize.buffId and DailyLucky.BUFF_DEFS[prize.buffId] then
        local exists = false
        for _, bid in ipairs(dl.activeBuffs) do
            if bid == prize.buffId then exists = true; break end
        end
        if not exists then
            dl.activeBuffs[#dl.activeBuffs + 1] = prize.buffId
        end
        msgs[#msgs + 1] = DailyLucky.BUFF_DEFS[prize.buffId].name
    end

    -- 账本仅记账，现金动画只展示实际进个人钱包的金额。
    if receivedCash > 0 then State.TriggerCashFx(receivedCash,nil,"personal") end
    Audio.Play((prize.tier == "grand" or prize.tier == "gold") and "wb_grand_bell" or "wb_bigdrop")
    local summary = table.concat(msgs, " ")
    if prize ~= dl.scratchPrize then State.Toast(summary) end
    State.AddLog(s, string.format("【%s】%s（%s）", sourceTag or "早报", prize.title, summary))
    dl.history = dl.history or {}
    table.insert(dl.history, 1, { day = s.day or 1, title = prize.title, tier = prize.tier })
    while #dl.history > 10 do table.remove(dl.history) end
    return enteredPhase2
end

-- 换日只刷新日常奖励。已开的签保留原号码和奖品，不能被新一期刷新掉。
local function resolveTicket(s,dl,day,rng)
    if dl.todayDraw and not dl.todayDraw.claimed then return end
    local ticket=dl.pendingTicket
    if ticket and ticket.forDay and ticket.forDay<=day then
        dl.todayDraw=buildDrawResult(s,dl,ticket,rng)
        dl.todayDraw.day=ticket.forDay
        dl.pendingTicket=nil
    elseif dl.todayDraw and (dl.todayDraw.day or 0)<day then
        dl.todayDraw=nil
    end
end

--- 刷新当日风口、刮卡并结算到期签
function DailyLucky.OnMorning(s, rng)
    if not s then return nil end
    local dl = DailyLucky.Ensure(s)
    local curDay = max(1, floor(tonumber(s.day) or 1))
    if dl.lastMorningDay == curDay and dl.scratchPrize then
        return dl
    end

    local prevTrend = dl.trendId
    dl.lastMorningDay = curDay
    dl.activeBuffs = {}
    dl.scratchProgress = 0
    dl.scratchMask = nil
    dl.scratchClaimed = false
    dl.scratchedDay = 0

    -- 随机当日风口，不连两天同款；二阶段仅抽取门店经营/通用风口
    local isP2 = (s.phase == 2)
    local pool = {}
    for _, t in ipairs(DailyLucky.TRENDS) do
        if (not isP2 or t.p2) and t.id ~= prevTrend then pool[#pool + 1] = t end
    end
    if #pool == 0 then
        for _, t in ipairs(DailyLucky.TRENDS) do
            if not isP2 or t.p2 then pool[#pool + 1] = t end
        end
    end
    local picked = pool[randInt(rng, 1, #pool)] or DailyLucky.TRENDS[1]
    dl.trendId = picked.id
    dl.scratchPrize = buildScratchPrize(s, dl, rng, false)

    resolveTicket(s,dl,curDay,rng)

    if curDay >= 2 then
        State.AddLog(s, string.format("第%d天早报：%s（%s）", curDay, picked.name, picked.short))
    end
    State.Bump(s)
    return dl
end

function DailyLucky.GetTrend(s)
    local dl = DailyLucky.Ensure(s)
    return findTrend(dl and dl.trendId)
end

function DailyLucky.UpdateScratchProgress(s, ratio)
    local dl = DailyLucky.Ensure(s)
    if not dl or dl.scratchClaimed then return false end
    dl.scratchProgress = max(dl.scratchProgress or 0, min(1, ratio or 0))
    return true
end

function DailyLucky.ClaimScratch(s, rng)
    local dl = DailyLucky.Ensure(s)
    if not dl then return false end
    if dl.scratchClaimed then return false, "今日刮刮卡已领奖" end
    if not dl.scratchPrize or dl.lastMorningDay ~= (s.day or 1)
        or dl.scratchProgress < DailyLucky.SCRATCH_GOAL then return false, "尚未刮开" end
    local prize = dl.scratchPrize
    dl.scratchClaimed = true
    dl.scratchedDay = s.day or 1
    dl.scratchProgress = 1.0
    dl.scratchMask = nil
    if prize.tier == "grand" then
        dl.scratchPity = 0
    else
        dl.scratchPity = (dl.scratchPity or 0) + 1
    end
    local enteredPhase2 = applyPrizeReward(s, dl, prize, "早报刮刮卡")
    if enteredPhase2 then prize._enteredPhase2 = true end
    State.Bump(s)
    return true, prize
end

function DailyLucky.PickTicket(s, digits, rng)
    local dl = DailyLucky.Ensure(s)
    if not dl then return false end
    local curDay = max(1, floor(tonumber(s.day) or 1))
    local nextDay = curDay + 1
    resolveTicket(s,dl,curDay,rng)
    if dl.todayDraw and not dl.todayDraw.claimed then
        return false,"请先领取上一期奖励"
    end
    local d = {}
    for i = 1, 3 do
        local v = digits and tonumber(digits[i])
        d[i] = v and (floor(v) % 10) or randInt(rng, 0, 9)
    end
    local isUpdate = dl.pendingTicket and dl.pendingTicket.forDay == nextDay
    dl.pendingTicket = {
        forDay = nextDay,
        digits = d,
    }
    Audio.Play("wb_click")
    State.Toast(string.format("%s幸运签：%d-%d-%d（明日开奖）",
        isUpdate and "已改选" or "已领", d[1], d[2], d[3]))
    State.Bump(s)
    return true, dl.pendingTicket
end

function DailyLucky.ClaimDraw(s)
    local dl = DailyLucky.Ensure(s)
    if not dl or not dl.todayDraw or dl.todayDraw.claimed then
        return false
    end
    local draw = dl.todayDraw
    draw.claimed = true
    if (draw.matches or 0) >= 3 then
        dl.jackpotPool = 3000
        dl.lotteryPity = 0
    else
        local pool = dl.jackpotPool or 3000
        dl.jackpotPool = max(pool, min(DailyLucky.POOL_LIMIT, pool + DailyLucky.POOL_STEP))
        dl.lotteryPity = (dl.lotteryPity or 0) + 1
    end
    local enteredPhase2 = applyPrizeReward(s, dl, draw.prize, "锦鲤摇号")
    if enteredPhase2 and draw.prize then draw.prize._enteredPhase2 = true end
    State.Bump(s)
    return true, draw.prize
end

function DailyLucky.HasRedDot(s)
    if not s or not s.dailyLucky then return true end
    local dl = DailyLucky.Ensure(s)
    if not dl.scratchClaimed then return true end
    if dl.todayDraw and not dl.todayDraw.claimed then return true end
    local nextDay = (s.day or 1) + 1
    if not dl.pendingTicket or (dl.pendingTicket.forDay or 0) < nextDay then return true end
    return false
end

--- 汇总今日风口 + 已激活早报/摇号 Buff，供各玩法实时读取
function DailyLucky.GetModifiers(s)
    local out = {
        gameYield = {},
        arcadeYield = 1.0,
        mmoYield = 1.0,
        allYield = 1.0,
        sellMul = 1.0,
        flipMul = 1.0,
        dropLuck = 0.0,
        enCostMul = 1.0,
        skillXpMul = 1.0,
        netFeeMul = 1.0,
        freeNetFee = false,
        fameMul = 1.0,
        trustMul = 1.0,
        p2TrafficMul = 1.0,
        p2RevMul = 1.0,
        antiLag = false,
    }
    if not s or not s.dailyLucky then return out end
    local dl = s.dailyLucky
    local function mergeMods(m)
        if not m then return end
        if m.gameYield then
            for k, v in pairs(m.gameYield) do
                out.gameYield[k] = (out.gameYield[k] or 1.0) * v
            end
        end
        if m.arcadeYield then out.arcadeYield = out.arcadeYield * m.arcadeYield end
        if m.mmoYield then out.mmoYield = out.mmoYield * m.mmoYield end
        if m.allYield then out.allYield = out.allYield * m.allYield end
        if m.sellMul then out.sellMul = out.sellMul * m.sellMul end
        if m.flipMul then out.flipMul = out.flipMul * m.flipMul end
        if m.dropLuck then out.dropLuck = min(0.85, out.dropLuck + m.dropLuck) end
        if m.enCostMul then out.enCostMul = max(0.45, out.enCostMul * m.enCostMul) end
        if m.skillXpMul then out.skillXpMul = out.skillXpMul * m.skillXpMul end
        if m.netFeeMul then out.netFeeMul = out.netFeeMul * m.netFeeMul end
        if m.freeNetFee then out.freeNetFee = true end
        if m.fameMul then out.fameMul = out.fameMul * m.fameMul end
        if m.trustMul then out.trustMul = out.trustMul * m.trustMul end
        if m.p2TrafficMul then out.p2TrafficMul = out.p2TrafficMul * m.p2TrafficMul end
        if m.p2RevMul then out.p2RevMul = out.p2RevMul * m.p2RevMul end
        if m.antiLag then out.antiLag = true end
    end

    local tr = findTrend(dl.trendId)
    if tr and tr.mods then mergeMods(tr.mods) end
    for _, bid in ipairs(dl.activeBuffs or {}) do
        local b = DailyLucky.BUFF_DEFS[bid]
        if b and b.mods then mergeMods(b.mods) end
    end
    return out
end

function DailyLucky.GetGameYieldMul(s, gameKey, category)
    local m = DailyLucky.GetModifiers(s)
    local mul = m.allYield * ((m.gameYield and m.gameYield[gameKey]) or 1.0)
    if category == "arcade" then
        mul = mul * m.arcadeYield
    else
        mul = mul * m.mmoYield
    end
    return mul
end

--- 返回今日生效中 Buff 短标签列表（最多 3 条用于早报条渲染）
function DailyLucky.GetActiveBuffLabels(s)
    local dl = DailyLucky.Ensure(s)
    local list = {}
    local tr = findTrend(dl.trendId)
    if tr then
        list[#list + 1] = { name = tr.name, short = tr.short, icon = tr.icon }
    end
    for _, bid in ipairs(dl.activeBuffs or {}) do
        local b = DailyLucky.BUFF_DEFS[bid]
        if b then
            list[#list + 1] = { name = b.name, short = b.short, icon = b.icon }
        end
    end
    return list
end

return DailyLucky
