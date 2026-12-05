-- ============================================================================
-- MiniPlayEngine: 6 大核心搬砖游戏的「高波动盲盒 + 5秒读条」无脑爽感主回路
--   * 八宝粥行动(raid)     : 3×2 盲盒格盘直接开箱 -> 5秒跑图读条 -> 继续开
--   * 毒奶粉·搬砖记(gold)  : 残血15%深渊BOSS -> 连点4下觉醒斩杀爆天柱 -> 5秒跑图
--   * 农药峡谷(boost)      : 残血18%敌方水晶 -> 连点4下五杀爆水晶盲盒 -> 5秒匹配
--   * 比心连麦(companion)  : 临门5秒PK冲刺 -> 连点4下喊麦炸土豪打赏盲盒 -> 5秒切场
--   * 一刀999(private)     : 残血12%沙城教主 -> 连点4下-999999光柱满屏 -> 5秒传送
--   * 梦幻东游(account)    : 3×1 未鉴定高宝图/神兵 -> 一键出极品 -> 5秒五开飞图
-- ============================================================================
local State = require("core/State")
local Market = require("phase1/Market")
local Skills = require("phase1/Skills")
local Work = require("phase1/Work")
local Audio = require("core/AudioService")

local MiniPlayEngine = {}

MiniPlayEngine.COOLDOWN_SEC = 5.0

MiniPlayEngine.TIER_ORDER = { gray = 1, blue = 2, purple = 3, gold = 4, red = 5 }

MiniPlayEngine.TIER_META = {
    gray = {
        key = "gray", label = "白装碎件", short = "小碎件", weight = 38,
        mulMin = 0.15, mulMax = 0.28, color = { 164, 178, 200 },
    },
    blue = {
        key = "blue", label = "精良蓝货", short = "常规蓝", weight = 32,
        mulMin = 0.55, mulMax = 0.85, color = { 82, 186, 255 },
    },
    purple = {
        key = "purple", label = "稀有紫光", short = "稀有紫", weight = 18,
        mulMin = 1.50, mulMax = 2.20, color = { 205, 118, 255 },
    },
    gold = {
        key = "gold", label = "璀璨金货", short = "爆大金", weight = 9,
        mulMin = 4.20, mulMax = 5.80, color = { 255, 204, 68 },
    },
    red = {
        key = "red", label = "绝世大红", short = "天降大红", weight = 3,
        mulMin = 14.0, mulMax = 19.0, color = { 255, 74, 92 },
    },
}

MiniPlayEngine.CONFIG = {
    raid = {
        key = "raid",
        title = "八宝粥 · 开箱",
        mode = "grid",
        cols = 3,
        rows = 2,
        currency = "raid",
        unitLabel = "万",
        cta = "随机开箱",
        entryTag = "点屏开箱 ▶",
        cdText = "搜寻下处物资",
        baseUnit = 0.95,
        crateNames = { "军需箱", "保险柜", "航空箱", "经理盒", "工具箱", "机密箱" },
    },
    gold = {
        key = "gold",
        title = "毒奶粉 · 斩杀",
        mode = "boss",
        tapsNeeded = 4,
        startHpPct = 15,
        critText = "-18427",
        currency = "gold",
        unitLabel = "万",
        cta = "觉醒斩杀",
        entryTag = "点屏斩杀 ▶",
        cdText = "奔向下个深渊",
        baseUnit = 0.80,
    },
    boost = {
        key = "boost",
        title = "农药 · 推水晶",
        mode = "boss",
        tapsNeeded = 4,
        startHpPct = 18,
        critText = "五杀推塔!",
        currency = "cash",
        unitLabel = "元",
        cta = "暴打水晶",
        entryTag = "点屏五杀 ▶",
        cdText = "匹配下把残局",
        baseUnit = 4.0,
    },
    companion = {
        key = "companion",
        title = "连麦 · PK冲刺",
        mode = "hype",
        tapsNeeded = 4,
        startHpPct = 100,
        critText = "热度飙升!",
        currency = "companion",
        unitLabel = "元",
        cta = "喊麦拉票",
        entryTag = "点屏拉票 ▶",
        cdText = "切入下场PK",
        baseUnit = 4.0,
        fansBase = 6,
    },
    private = {
        key = "private",
        title = "一刀 · 爆光柱",
        mode = "boss",
        tapsNeeded = 4,
        startHpPct = 12,
        critText = "-999999",
        currency = "private",
        unitLabel = "万",
        cta = "一刀999",
        entryTag = "点屏999 ▶",
        cdText = "传送下个教主",
        baseUnit = 1.40,
    },
    account = {
        key = "account",
        title = "梦幻 · 鉴神兵",
        mode = "grid",
        cols = 3,
        rows = 1,
        currency = "cash",
        unitLabel = "元",
        cta = "一键鉴定",
        entryTag = "点屏鉴宝 ▶",
        cdText = "五开飞下张图",
        baseUnit = 6.0,
        crateNames = { "140未鉴剑", "高级藏宝图", "极品宠物胚" },
    },
}

local LOOT_POOLS = {
    raid = {
        gray   = { { name = "生锈螺丝刀", icon = "Textures/ui_hd/icons/mat_ticket.png" }, { name = "空弹匣散件", icon = "Textures/ui_hd/icons/mat_protect.png" } },
        blue   = { { name = "军用对讲机", icon = "Textures/ui_hd/icons/mat_keycard.png" }, { name = "完好全息镜", icon = "Textures/ui_hd/icons/mat_scroll.png" } },
        purple = { { name = "航天密钥卡", icon = "Textures/ui_hd/icons/mat_keycard.png" }, { name = "高配热成像", icon = "Textures/ui_hd/icons/mat_chest.png" } },
        gold   = { { name = "满改纯金条", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "绝密军用表", icon = "Textures/ui_hd/icons/mat_chest.png" } },
        red    = { { name = "非洲之心", icon = "Textures/ui_hd/pc/sprites/spr_raid_loot.png" }, { name = "海洋之泪", icon = "Textures/ui_hd/pc/sprites/spr_raid_loot.png" } },
    },
    gold = {
        gray   = { { name = "破旧蓝装碎", icon = "Textures/ui_hd/icons/mat_ticket.png" }, { name = "零散小铁片", icon = "Textures/ui_hd/icons/mat_protect.png" } },
        blue   = { { name = "成捆无色晶", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "稀有魔刹石", icon = "Textures/ui_hd/icons/mat_scroll.png" } },
        purple = { { name = "热门粉卡坯", icon = "Textures/ui_hd/icons/mat_keycard.png" }, { name = "可交易传说", icon = "Textures/ui_hd/icons/mat_chest.png" } },
        gold   = { { name = "高价狗眼礼", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "强化保护券", icon = "Textures/ui_hd/icons/mat_protect.png" } },
        red    = { { name = "深渊双黄闪", icon = "Textures/ui_hd/pc/sprites/spr_gold_hero.png" }, { name = "荒古宝珠盒", icon = "Textures/ui_hd/icons/mat_chest.png" } },
    },
    boost = {
        gray   = { { name = "顺风茶水费", icon = "Textures/ui_hd/icons/cash.png" }, { name = "常规排位分", icon = "Textures/ui_hd/icons/mat_ticket.png" } },
        blue   = { { name = "金牌辅助赏", icon = "Textures/ui_hd/icons/cash.png" }, { name = "稳星小红包", icon = "Textures/ui_hd/icons/mat_scroll.png" } },
        purple = { { name = "高分MVP赏", icon = "Textures/ui_hd/icons/mat_banner.png" }, { name = "省标冲榜包", icon = "Textures/ui_hd/icons/cash.png" } },
        gold   = { { name = "大老板加赏", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "巅峰连胜包", icon = "Textures/ui_hd/icons/mat_chest.png" } },
        red    = { { name = "五杀大红包", icon = "Textures/ui_hd/pc/sprites/spr_boost_hero.png" }, { name = "国服车队赏", icon = "Textures/ui_hd/icons/mat_banner.png" } },
    },
    companion = {
        gray   = { { name = "粉丝小心心", icon = "Textures/ui_hd/icons/cash.png" }, { name = "弹幕荧光棒", icon = "Textures/ui_hd/icons/mat_ticket.png" } },
        blue   = { { name = "水友大墨镜", icon = "Textures/ui_hd/icons/cash.png" }, { name = "点歌小花篮", icon = "Textures/ui_hd/icons/mat_scroll.png" } },
        purple = { { name = "炫彩超跑礼", icon = "Textures/ui_hd/icons/mat_banner.png" }, { name = "房管大礼炮", icon = "Textures/ui_hd/icons/mat_chest.png" } },
        gold   = { { name = "土豪浪漫马车", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "贵宾嘉年华", icon = "Textures/ui_hd/icons/cash.png" } },
        red    = { { name = "榜一超级火箭", icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png" }, { name = "满屏帝王礼", icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png" } },
    },
    private = {
        gray   = { { name = "散落铜钱堆", icon = "Textures/ui_hd/icons/mat_ticket.png" }, { name = "沃玛小首饰", icon = "Textures/ui_hd/icons/mat_protect.png" } },
        blue   = { { name = "祖玛元宝袋", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "祝福油瓶组", icon = "Textures/ui_hd/icons/mat_scroll.png" } },
        purple = { { name = "赤月圣战套", icon = "Textures/ui_hd/icons/mat_chest.png" }, { name = "攻沙聚义令", icon = "Textures/ui_hd/icons/mat_banner.png" } },
        gold   = { { name = "麻痹神戒胚", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "雷霆护身戒", icon = "Textures/ui_hd/icons/mat_keycard.png" } },
        red    = { { name = "屠龙至尊刀", icon = "Textures/ui_hd/pc/sprites/spr_priv_hero.png" }, { name = "传送神特戒", icon = "Textures/ui_hd/pc/sprites/spr_priv_boss.png" } },
    },
    account = {
        gray   = { { name = "常规环装件", icon = "Textures/ui_hd/icons/mat_ticket.png" }, { name = "普通藏宝图", icon = "Textures/ui_hd/icons/mat_scroll.png" } },
        blue   = { { name = "80级高伤链", icon = "Textures/ui_hd/icons/mat_protect.png" }, { name = "高价值五宝", icon = "Textures/ui_hd/icons/mat_chest.png" } },
        purple = { { name = "高阶魔兽诀", icon = "Textures/ui_hd/icons/mat_scroll.png" }, { name = "八技炼妖胚", icon = "Textures/ui_hd/pc/sprites/spr_acc_hero1.png" } },
        gold   = { { name = "愤怒特效腰", icon = "Textures/ui_hd/icons/mat_banner.png" }, { name = "晶清诀特技", icon = "Textures/ui_hd/icons/mat_chest.png" } },
        red    = { { name = "无级别神剑", icon = "Textures/ui_hd/pc/sprites/spr_acc_hero2.png" }, { name = "罗汉无级别", icon = "Textures/ui_hd/pc/sprites/spr_acc_hero1.png" } },
    },
}

local function randFloat(rng, lo, hi)
    local r = (rng and rng.Next) and rng:Next() or math.random()
    return lo + r * (hi - lo)
end

local function randInt(rng, lo, hi)
    if rng and rng.Int then return rng:Int(lo, hi) end
    return math.random(lo, hi)
end

function MiniPlayEngine.GetConfig(gameKey)
    return MiniPlayEngine.CONFIG[gameKey] or MiniPlayEngine.CONFIG.gold
end

function MiniPlayEngine.GetEntryTag(gameKey)
    local cfg = MiniPlayEngine.GetConfig(gameKey)
    return cfg and cfg.entryTag or "点屏开干 ▶"
end

local function refillSlots(sess, rng)
    local cfg = MiniPlayEngine.GetConfig(sess.gameKey)
    local count = (cfg.cols or 3) * (cfg.rows or 2)
    local names = cfg.crateNames or { "神秘宝箱" }
    local slots = {}
    for i = 1, count do
        slots[i] = {
            idx = i,
            opened = false,
            label = names[((i - 1) % #names) + 1] or "宝箱",
            crateStyle = ((i + (sess.roomNum or 1)) % 3) + 1,
            loot = nil,
        }
    end
    sess.slots = slots
end

function MiniPlayEngine.FindActiveBoostWindow(s)
    local p1 = s and s.p1
    if not p1 then return nil end
    for _, w in ipairs(p1.windows or {}) do
        if w.key == "boost" and not w._done and ((w.boostLeft or 0) > 0 or w.managedByCrewOrder ~= nil) then
            return w
        end
    end
    return nil
end

function MiniPlayEngine.CanPlay(s, gameKey)
    if gameKey == "boost" then
        if not MiniPlayEngine.FindActiveBoostWindow(s) then
            return false, "需先接QQ派单才能打农药"
        end
    end
    return true, nil
end

function MiniPlayEngine.CreateSession(gameKey, rng)
    local cfg = MiniPlayEngine.GetConfig(gameKey)
    local sess = {
        gameKey = cfg.key,
        mode = cfg.mode,
        phase = "ready", -- "ready" | "cooldown"
        cooldownLeft = 0,
        roomNum = 1,
        roundsDone = 0,
        bestTier = "gray",
        hpRatio = 1.0,
        taps = 0,
        tapsNeeded = cfg.tapsNeeded or 1,
        totalYield = 0,
        totalFans = 0,
        lastDrop = nil,
        orderFinished = false,
        orderLeft = 0,
        orderWinPct = 0,
        orderTitle = nil,
        slots = {},
    }
    if cfg.mode == "grid" then
        refillSlots(sess, rng)
    end
    return sess
end

function MiniPlayEngine.RollLoot(s, gameKey, rng)
    local cfg = MiniPlayEngine.GetConfig(gameKey)
    local ab = s and State.EnsureAdBuffs(s) or nil
    local raid2x = (gameKey == "raid") and ab and ((ab.raidDoubleRounds or 0) > 0)

    local tiers = { "gray", "blue", "purple", "gold", "red" }
    local weights = {}
    local totalW = 0
    for i, tk in ipairs(tiers) do
        local w = MiniPlayEngine.TIER_META[tk].weight
        if tk == "red" and raid2x then
            w = w * 2
        elseif tk == "gold" and raid2x then
            w = math.floor(w * 1.4)
        end
        weights[i] = w
        totalW = totalW + w
    end

    local roll = randFloat(rng, 0, totalW)
    local pickedTier = "gray"
    local acc = 0
    for i, tk in ipairs(tiers) do
        acc = acc + weights[i]
        if roll <= acc then
            pickedTier = tk
            break
        end
    end

    local meta = MiniPlayEngine.TIER_META[pickedTier]
    local mul = randFloat(rng, meta.mulMin, meta.mulMax)
    local sk = (s and s.p1 and s.p1.skill and s.p1.skill[gameKey]) or 5
    local skillMul = 1.0 + math.max(0, sk - 5) * 0.005
    local rawAmt = (cfg.baseUnit or 1.0) * mul * skillMul

    local amount, fans, winBonus, valText
    if gameKey == "boost" then
        fans = 0
        if pickedTier == "gray" then
            amount, winBonus = 0, 0.02
            valText = "进度+1 · 胜率+2%"
        elseif pickedTier == "blue" then
            amount, winBonus = 0, 0.04
            valText = "进度+1 · 胜率+4%"
        elseif pickedTier == "purple" then
            amount, winBonus = randInt(rng, 8, 12), 0.05
            valText = string.format("加赏+¥%d · 胜率+5%%", amount)
        elseif pickedTier == "gold" then
            amount, winBonus = randInt(rng, 20, 28), 0.08
            valText = string.format("加赏+¥%d · 胜率+8%%", amount)
        else
            amount, winBonus = randInt(rng, 48, 68), 0.12
            valText = string.format("大赏+¥%d · 必稳!", amount)
        end
    else
        winBonus = 0
        if cfg.currency == "cash" or cfg.currency == "companion" then
            amount = math.max(1, math.floor(rawAmt + 0.5))
        else
            amount = math.max(0.1, math.floor(rawAmt * 10 + 0.5) / 10)
        end
        if cfg.currency == "companion" then
            local fMul = (pickedTier == "red" and 5) or (pickedTier == "gold" and 3) or (pickedTier == "purple" and 2) or 1
            fans = math.max(2, (cfg.fansBase or 6) * fMul + randInt(rng, 0, 3))
        else
            fans = 0
        end
        valText = (cfg.unitLabel == "元")
            and string.format("+¥%d", amount)
            or string.format("+%.1f万", amount)
    end

    local pool = (LOOT_POOLS[gameKey] and LOOT_POOLS[gameKey][pickedTier]) or LOOT_POOLS.gold[pickedTier]
    local item = pool[randInt(rng, 1, #pool)] or pool[1]

    return {
        tier = pickedTier,
        tierLabel = meta.label,
        color = meta.color,
        name = item.name,
        icon = item.icon,
        amount = amount,
        fans = fans,
        winBonus = winBonus or 0,
        unitLabel = cfg.unitLabel,
        text = valText,
    }
end

function MiniPlayEngine.ApplyDrop(s, gameKey, drop)
    if not s or not s.p1 or not drop then return end
    local p1 = s.p1
    local cfg = MiniPlayEngine.GetConfig(gameKey)

    local function creditWindow(field, val)
        for _, w in ipairs(p1.windows or {}) do
            if w.key == gameKey then
                w[field] = (w[field] or 0) + val
                break
            end
        end
    end

    if cfg.currency == "gold" or cfg.currency == "raid" or cfg.currency == "private" then
        Market.AddCurrency(s, cfg.currency, drop.amount)
        State.RecordGoldEarned(s, cfg.currency, drop.amount)
        creditWindow("sessionGold", drop.amount)
        if drop.tier == "red" and cfg.currency == "raid" then
            Skills.AddStat(s, "bigReds", 1)
            State.RecordBigRed(s)
        end
    else
        local amt = math.floor((drop.amount or 0) + 0.5)
        if amt > 0 then
            s.cash = (s.cash or 0) + amt
            p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + amt
            State.RecordIncome(s, amt, gameKey)
            creditWindow("sessionCash", amt)
        end
        if cfg.currency == "companion" and (drop.fans or 0) > 0 then
            p1.companionFans = (p1.companionFans or 0) + drop.fans
        end
    end

    if p1.skill then
        p1.skill[gameKey] = math.min(100, (p1.skill[gameKey] or 5) + 0.4)
    end
    Skills.AddStat(s, "roundsDone", 1)

    if drop.tier == "red" or drop.tier == "gold" then
        Audio.Play("wb_bigdrop")
        State.Float(drop.name .. " " .. drop.text, "amber")
    else
        Audio.Play("wb_cash")
    end
    State.Bump(s)
end

function MiniPlayEngine.TapTarget(s, sess, slotIdx, rng)
    if not sess then return false, "no_session" end
    local canPlay, blockReason = MiniPlayEngine.CanPlay(s, sess.gameKey)
    if not canPlay then
        return false, "no_order", nil, nil, blockReason
    end
    if sess.phase ~= "ready" then
        return false, "cooldown"
    end

    local cfg = MiniPlayEngine.GetConfig(sess.gameKey)
    if sess.mode == "grid" then
        local targetSlot = nil
        if slotIdx and sess.slots[slotIdx] and not sess.slots[slotIdx].opened then
            targetSlot = sess.slots[slotIdx]
        else
            local unopened = {}
            for _, sl in ipairs(sess.slots) do
                if not sl.opened then unopened[#unopened + 1] = sl end
            end
            if #unopened == 0 then
                refillSlots(sess, rng)
                sess.roomNum = (sess.roomNum or 1) + 1
                unopened = sess.slots
            end
            targetSlot = unopened[randInt(rng, 1, #unopened)]
        end
        if not targetSlot then return false, "empty" end

        local drop = MiniPlayEngine.RollLoot(s, sess.gameKey, rng)
        targetSlot.opened = true
        targetSlot.loot = drop
        MiniPlayEngine.ApplyDrop(s, sess.gameKey, drop)

        sess.roundsDone = (sess.roundsDone or 0) + 1
        sess.totalYield = (sess.totalYield or 0) + (drop.amount or 0)
        sess.totalFans = (sess.totalFans or 0) + (drop.fans or 0)
        sess.lastDrop = drop
        if (MiniPlayEngine.TIER_ORDER[drop.tier] or 1) > (MiniPlayEngine.TIER_ORDER[sess.bestTier] or 1) then
            sess.bestTier = drop.tier
        end
        sess.phase = "cooldown"
        sess.cooldownLeft = MiniPlayEngine.COOLDOWN_SEC
        return true, "revealed", drop, targetSlot.idx
    else
        sess.taps = (sess.taps or 0) + 1
        local need = math.max(1, sess.tapsNeeded or cfg.tapsNeeded or 4)
        sess.hpRatio = math.max(0, 1.0 - (sess.taps / need))
        if sess.taps < need then
            Audio.Play("wb_click")
            return true, "hit", nil, nil
        end

        local boostWin = (sess.gameKey == "boost") and MiniPlayEngine.FindActiveBoostWindow(s) or nil
        local drop = MiniPlayEngine.RollLoot(s, sess.gameKey, rng)
        MiniPlayEngine.ApplyDrop(s, sess.gameKey, drop)

        sess.roundsDone = (sess.roundsDone or 0) + 1
        sess.totalYield = (sess.totalYield or 0) + (drop.amount or 0)
        sess.totalFans = (sess.totalFans or 0) + (drop.fans or 0)
        sess.lastDrop = drop
        if (MiniPlayEngine.TIER_ORDER[drop.tier] or 1) > (MiniPlayEngine.TIER_ORDER[sess.bestTier] or 1) then
            sess.bestTier = drop.tier
        end
        if sess.gameKey == "boost" and boostWin then
            local stepRes = Work.AdvanceBoostOrderOneStep(s, boostWin, drop.winBonus or 0.02, rng)
            sess.orderFinished = stepRes.finished == true
            sess.orderLeft = stepRes.leftSlices or 0
            sess.orderWinPct = stepRes.winPct or 78
            sess.orderTitle = boostWin.orderTitle or boostWin.modeName or "QQ派单"
            sess.phase = "cooldown"
            sess.cooldownLeft = sess.orderFinished and 1.6 or MiniPlayEngine.COOLDOWN_SEC
        else
            sess.phase = "cooldown"
            sess.cooldownLeft = MiniPlayEngine.COOLDOWN_SEC
        end
        return true, "revealed", drop, nil
    end
end

function MiniPlayEngine.Tick(sess, dt, rng)
    if not sess or sess.phase ~= "cooldown" then return false end
    sess.cooldownLeft = math.max(0, (sess.cooldownLeft or 0) - math.max(0, dt or 0))
    if sess.cooldownLeft > 0 then
        return false
    end

    sess.phase = "ready"
    sess.taps = 0
    sess.hpRatio = 1.0
    if sess.mode == "grid" then
        local anyLeft = false
        for _, sl in ipairs(sess.slots or {}) do
            if not sl.opened then
                anyLeft = true
                break
            end
        end
        if not anyLeft then
            sess.roomNum = (sess.roomNum or 1) + 1
            refillSlots(sess, rng)
        end
    else
        sess.roomNum = (sess.roomNum or 1) + 1
    end
    return true
end

return MiniPlayEngine
