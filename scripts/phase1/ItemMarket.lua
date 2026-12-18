-- ============================================================================
-- ItemMarket: 跨游戏装备道具交易区（¥68 ~ ¥38,000 八档饰品神装 · 每日 08:00 / 20:00 调价）
--   * 每日仅游戏内两次调价，杜绝高频壁钟复利刷钱；维持双向佣金点差、大单滑点与限仓限购
--   * 无违规违禁词 / 无Emoji / 联动盘口嗅觉(降佣金)、精打细算(扩仓与限额)
-- ============================================================================
local State = require("core/State")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local ItemMarket = {}

ItemMarket.EN_COST = { buy = 6, sell = 3 }

function ItemMarket.GetBuyEnergyCost(cost)
    local c = tonumber(cost) or 0
    if c >= 10000 then
        return 18
    elseif c >= 2000 then
        return 12
    end
    return 6
end

local MAX_SESSION_POINTS = 20

ItemMarket.ITEMS = {
    -- 第1档 · 平价入门（¥18 ~ ¥480）
    {
        id = "cs_case",
        name = "武器箱钥匙",
        short = "箱钥匙",
        tag = "CS硬通钥匙",
        tier = 1,
        rarity = "common",
        icon = "Textures/ui_hd/market/mkt_cs_case.png",
        base = 18, minP = 10, maxP = 38, beta = 0.11,
    },
    {
        id = "dnf_card",
        name = "附魔宝珠",
        short = "附魔珠",
        tag = "毒奶粉热卡",
        tier = 1,
        rarity = "common",
        icon = "Textures/ui_hd/market/mkt_dnf_card.png",
        base = 38, minP = 20, maxP = 78, beta = 0.10,
    },
    {
        id = "cs_ak",
        name = "暗金AK",
        short = "暗金AK",
        tag = "CS崭新皮肤",
        tier = 1,
        rarity = "blue",
        icon = "Textures/ui_hd/market/mkt_cs_ak.png",
        base = 68, minP = 35, maxP = 145, beta = 0.11,
    },
    {
        id = "raid_goldbar",
        name = "摸金金条",
        short = "摸金条",
        tag = "八宝硬通货",
        tier = 1,
        rarity = "blue",
        icon = "Textures/ui_hd/market/mkt_raid_goldbar.png",
        base = 110, minP = 58, maxP = 230, beta = 0.10,
    },
    {
        id = "dnf_amp",
        name = "增幅13券",
        short = "增幅13券",
        tag = "毒奶粉强券",
        tier = 1,
        rarity = "blue",
        icon = "Textures/ui_hd/market/mkt_dnf_amp.png",
        base = 160, minP = 85, maxP = 340, beta = 0.10,
    },
    {
        id = "cbg_ring",
        name = "极品灵饰",
        short = "极品戒",
        tag = "藏宝楼热卖",
        tier = 1,
        rarity = "blue",
        icon = "Textures/ui_hd/market/mkt_cbg_ring.png",
        base = 230, minP = 120, maxP = 480, beta = 0.11,
    },
    {
        id = "priv_ring",
        name = "麻痹特戒",
        short = "麻痹戒",
        tag = "沙城稀缺戒",
        tier = 1,
        rarity = "blue",
        icon = "Textures/ui_hd/market/mkt_priv_ring.png",
        base = 320, minP = 170, maxP = 680, beta = 0.12,
    },
    {
        id = "raid_heart",
        name = "非洲之心",
        short = "非洲之心",
        tag = "八宝大红",
        tier = 1,
        rarity = "purple",
        icon = "Textures/ui_hd/market/mkt_raid_heart.png",
        base = 480, minP = 250, maxP = 1020, beta = 0.12,
    },

    -- 第2档 · 进阶精品（¥720 ~ ¥6,800）
    {
        id = "cs_gloves",
        name = "迈阿密手套",
        short = "迈阿密",
        tag = "CS绝版手套",
        tier = 2,
        rarity = "purple",
        icon = "Textures/ui_hd/market/mkt_cs_gloves.png",
        base = 720, minP = 380, maxP = 1520, beta = 0.11,
    },
    {
        id = "dnf_clone",
        name = "透明天空套",
        short = "天空套",
        tag = "毒奶粉顶奢",
        tier = 2,
        rarity = "purple",
        icon = "Textures/ui_hd/market/mkt_dnf_clone.png",
        base = 1020, minP = 540, maxP = 2150, beta = 0.11,
    },
    {
        id = "priv_blade",
        name = "屠龙圣刃",
        short = "屠龙圣刃",
        tag = "沙城神兵",
        tier = 2,
        rarity = "purple",
        icon = "Textures/ui_hd/market/mkt_priv_blade.png",
        base = 1280, minP = 680, maxP = 2680, beta = 0.13,
    },
    {
        id = "raid_suit",
        name = "六套满改甲",
        short = "六套甲",
        tag = "八宝顶配",
        tier = 2,
        rarity = "purple",
        icon = "Textures/ui_hd/market/mkt_raid_suit.png",
        base = 1850, minP = 980, maxP = 3900, beta = 0.12,
    },
    {
        id = "cbg_pet",
        name = "满技能神兽",
        short = "满技神兽",
        tag = "藏宝楼神宠",
        tier = 2,
        rarity = "orange",
        icon = "Textures/ui_hd/market/mkt_cbg_pet.png",
        base = 2600, minP = 1380, maxP = 5400, beta = 0.12,
    },
    {
        id = "cs_knife",
        name = "蝴蝶爪刀",
        short = "蝴蝶爪刀",
        tag = "CS渐变近战",
        tier = 2,
        rarity = "orange",
        icon = "Textures/ui_hd/market/mkt_cs_knife.png",
        base = 3600, minP = 1900, maxP = 7500, beta = 0.12,
    },
    {
        id = "dnf_mythic",
        name = "增幅15神卷",
        short = "增幅15券",
        tag = "跨区天价券",
        tier = 2,
        rarity = "orange",
        icon = "Textures/ui_hd/market/mkt_dnf_mythic.png",
        base = 5000, minP = 2650, maxP = 10500, beta = 0.12,
    },
    {
        id = "cbg_belt",
        name = "愤怒无级别",
        short = "愤怒腰带",
        tag = "藏宝楼特技",
        tier = 2,
        rarity = "orange",
        icon = "Textures/ui_hd/market/mkt_cbg_belt.png",
        base = 6800, minP = 3600, maxP = 14200, beta = 0.11,
    },

    -- 第3档 · 万元神装（¥9,800 ~ ¥88,000）
    {
        id = "cbg_sword",
        name = "无级别刀",
        short = "无级别刀",
        tag = "藏宝楼150",
        tier = 3,
        rarity = "orange",
        icon = "Textures/ui_hd/market/mkt_cbg_sword.png",
        base = 9800, minP = 5200, maxP = 19800, beta = 0.11,
    },
    {
        id = "cs_howl",
        name = "绝版咆哮",
        short = "咆哮步枪",
        tag = "CS绝版典藏",
        tier = 3,
        rarity = "orange",
        icon = "Textures/ui_hd/market/mkt_cs_howl.png",
        base = 13800, minP = 7400, maxP = 28500, beta = 0.12,
    },
    {
        id = "priv_crown",
        name = "沙巴克王冠",
        short = "沙城王冠",
        tag = "全服城主令",
        tier = 3,
        rarity = "mythic",
        icon = "Textures/ui_hd/market/mkt_priv_crown.png",
        base = 18000, minP = 9600, maxP = 36800, beta = 0.12,
    },
    {
        id = "cs_dlore",
        name = "纪念龙狙",
        short = "纪念龙狙",
        tag = "CS绝版纪念",
        tier = 3,
        rarity = "mythic",
        icon = "Textures/ui_hd/market/mkt_cs_dlore.png",
        base = 22000, minP = 12000, maxP = 44000, beta = 0.12,
    },
    {
        id = "cbg_armor",
        name = "传世神铠",
        short = "传世神铠",
        tag = "服战豪门甲",
        tier = 3,
        rarity = "mythic",
        icon = "Textures/ui_hd/market/mkt_cbg_armor.png",
        base = 29000, minP = 15500, maxP = 58000, beta = 0.11,
    },
    {
        id = "cbg_neck",
        name = "全服神链",
        short = "全服神链",
        tag = "藏宝楼第一",
        tier = 3,
        rarity = "mythic",
        icon = "Textures/ui_hd/market/mkt_cbg_neck.png",
        base = 38000, minP = 21000, maxP = 76000, beta = 0.11,
    },
    {
        id = "cs_bluegem",
        name = "淬火蓝宝石",
        short = "蓝宝石刀",
        tag = "CS661孤品",
        tier = 3,
        rarity = "mythic",
        icon = "Textures/ui_hd/market/mkt_cs_bluegem.png",
        base = 56000, minP = 30000, maxP = 112000, beta = 0.12,
    },
    {
        id = "cbg_blade_god",
        name = "绝世千伤剑",
        short = "千伤神剑",
        tag = "全服第一兵",
        tier = 3,
        rarity = "mythic",
        icon = "Textures/ui_hd/market/mkt_cbg_blade_god.png",
        base = 88000, minP = 48000, maxP = 176000, beta = 0.11,
    },
}

local ITEM_MAP = {}
for _, it in ipairs(ItemMarket.ITEMS) do
    ITEM_MAP[it.id] = it
end

local ITEM_NEWS_POOL = {
    { itemId = "cs_case",      dir = "up",   mom = 0.78,  text = "【钥匙】新武器箱热卖，武器箱钥匙抢手↑" },
    { itemId = "cs_case",      dir = "down", mom = -0.74, text = "【打折】官服钥匙促销放量，价格回落↓" },

    { itemId = "dnf_card",     dir = "up",   mom = 0.76,  text = "【附魔】回归党集体毕业，附魔宝珠看涨↑" },
    { itemId = "dnf_card",     dir = "down", mom = -0.72, text = "【副本】周常翻牌大量产出宝珠，价走低↓" },

    { itemId = "cs_ak",        dir = "up",   mom = 0.80,  text = "【饰品】Major赛事带火暗金AK，求购走高↑" },
    { itemId = "cs_ak",        dir = "down", mom = -0.76, text = "【抛售】饰品商集中清仓暗金AK，回落↓" },

    { itemId = "raid_goldbar", dir = "up",   mom = 0.78,  text = "【囤货】高改玩家扫货摸金金条，稳步涨↑" },
    { itemId = "raid_goldbar", dir = "down", mom = -0.74, text = "【撤离】鼠鼠满载金条集中出货，微跌↓" },

    { itemId = "dnf_amp",      dir = "up",   mom = 0.78,  text = "【团本】新团本开荒冲击红字，增幅13大涨↑" },
    { itemId = "dnf_amp",      dir = "down", mom = -0.74, text = "【礼盒】增幅礼盒返场放量，强券走低↓" },

    { itemId = "cbg_ring",     dir = "up",   mom = 0.82,  text = "【灵饰】比武三法暴极品灵饰稀缺，飙升↑" },
    { itemId = "cbg_ring",     dir = "down", mom = -0.74, text = "【鉴定】跨服鉴定出大批双属性，降价↓" },

    { itemId = "priv_ring",    dir = "up",   mom = 0.84,  text = "【热区】老区土豪重金求购麻痹特戒，涨↑" },
    { itemId = "priv_ring",    dir = "down", mom = -0.78, text = "【合区】怀旧服合区特戒增多，小幅回踩↓" },

    { itemId = "raid_heart",   dir = "up",   mom = 0.86,  text = "【收藏】大老板重金收非洲之心，暴涨↑" },
    { itemId = "raid_heart",   dir = "down", mom = -0.78, text = "【掉率】高产活动产出增加，非洲之心回调↓" },

    { itemId = "cs_gloves",    dir = "up",   mom = 0.84,  text = "【搭配】顶流主播带火迈阿密手套，溢价↑" },
    { itemId = "cs_gloves",    dir = "down", mom = -0.76, text = "【磨损】大商抛售略微磨迈阿密，走弱↓" },

    { itemId = "dnf_clone",    dir = "up",   mom = 0.82,  text = "【周年】绝版透明天空套需求暴增，大涨↑" },
    { itemId = "dnf_clone",    dir = "down", mom = -0.74, text = "【追忆】外观追忆礼盒上线，天空套微调↓" },

    { itemId = "priv_blade",   dir = "up",   mom = 0.88,  text = "【攻沙】跨服沙城大战将启，屠龙圣刃抢手↑" },
    { itemId = "priv_blade",   dir = "down", mom = -0.82, text = "【爆仓】新区BOSS连爆神装，屠龙回踩↓" },

    { itemId = "raid_suit",    dir = "up",   mom = 0.85,  text = "【猛攻】周末绝密猛攻队抢购六套满改甲↑" },
    { itemId = "raid_suit",    dir = "down", mom = -0.78, text = "【改枪】新版配装削弱护甲，六套甲回调↓" },

    { itemId = "cbg_pet",      dir = "up",   mom = 0.86,  text = "【神兽】帮战全红满技能神兽炙手可热↑" },
    { itemId = "cbg_pet",      dir = "down", mom = -0.78, text = "【改书】一批多技能宠集中挂阁，价回落↓" },

    { itemId = "cs_knife",     dir = "up",   mom = 0.90,  text = "【近战】蝴蝶爪刀极品渐变稀缺，抢筹↑" },
    { itemId = "cs_knife",     dir = "down", mom = -0.86, text = "【抛压】大商连夜变现甩出蝴蝶爪刀，跌↓" },

    { itemId = "dnf_mythic",   dir = "up",   mom = 0.90,  text = "【冲刺】第一红眼备战增幅15神卷暴涨↑" },
    { itemId = "dnf_mythic",   dir = "down", mom = -0.82, text = "【增幅】保护期结束高阶卷短暂回调↓" },

    { itemId = "cbg_belt",     dir = "up",   mom = 0.88,  text = "【特技】神豪抢购愤怒无级别腰带，跳涨↑" },
    { itemId = "cbg_belt",     dir = "down", mom = -0.78, text = "【流拍】高溢价跨服特技腰带小幅回调↓" },

    { itemId = "cbg_sword",    dir = "up",   mom = 0.84,  text = "【藏宝楼】服战豪门扫货无级别刀，拉升↑" },
    { itemId = "cbg_sword",    dir = "down", mom = -0.74, text = "【解绑】双加无级别解冻上架压价↓" },

    { itemId = "cs_howl",      dir = "up",   mom = 0.90,  text = "【绝版】暗金绝版咆哮现世稀缺，大涨↑" },
    { itemId = "cs_howl",      dir = "down", mom = -0.80, text = "【获利】早期藏家高价套现绝版咆哮↓" },

    { itemId = "priv_crown",   dir = "up",   mom = 0.92,  text = "【城主】百服行会战悬赏沙巴克王冠，飙涨↑" },
    { itemId = "priv_crown",   dir = "down", mom = -0.82, text = "【休战】赛季休赛期城主王冠回踩↓" },

    { itemId = "cs_dlore",     dir = "up",   mom = 0.92,  text = "【绝版】黄金印花纪念龙狙成交创新高↑" },
    { itemId = "cs_dlore",     dir = "up",   mom = 0.74,  text = "【收藏】海外收藏家溢价求购纪念龙狙↑" },
    { itemId = "cs_dlore",     dir = "down", mom = -0.86, text = "【退坑】大商退坑甩卖纪念龙狙，大跌↓" },

    { itemId = "cbg_armor",    dir = "up",   mom = 0.88,  text = "【服战】冠军团队重金拍下传世神铠↑" },
    { itemId = "cbg_armor",    dir = "down", mom = -0.80, text = "【更替】新版本门派调整神铠微调↓" },

    { itemId = "cbg_neck",     dir = "up",   mom = 0.94,  text = "【服战】豪门战队重金抢拍全服神链↑" },
    { itemId = "cbg_neck",     dir = "up",   mom = 0.76,  text = "【公示】高灵神链公示期被秒，暴涨↑" },
    { itemId = "cbg_neck",     dir = "down", mom = -0.88, text = "【改版】门派大改法系转冷，神链回调↓" },

    { itemId = "cs_bluegem",   dir = "up",   mom = 0.95,  text = "【孤品】顶流收藏家百万级竞价蓝宝石刀↑" },
    { itemId = "cs_bluegem",   dir = "down", mom = -0.84, text = "【观望】超高价淬火蓝宝石成交放缓回调↓" },

    { itemId = "cbg_blade_god", dir = "up",  mom = 0.96,  text = "【封神】全服第一绝世千伤剑现身掀抢购↑" },
    { itemId = "cbg_blade_god", dir = "down",mom = -0.86, text = "【休整】神豪退居二线挂出千伤神兵↓" },
}

local function round1(v)
    return math.floor(v * 10 + 0.5) / 10
end

local function clampItemPrice(cfg, val)
    local clamped = math.max(cfg.minP, math.min(cfg.maxP, val))
    if (cfg.base or 0) >= 500 then
        return math.floor(clamped + 0.5)
    end
    return round1(clamped)
end

local function makeRandFn(im, rng)
    return function()
        if rng and rng.Next then
            return rng:Next()
        end
        im._seed = ((im._seed or 24681) * 1103515245 + 12345) % 2147483648
        return (im._seed % 10000) / 10000
    end
end

local function seedItemSeries(cfg, idxShift)
    local endP = clampItemPrice(cfg, cfg.base)
    local count = 14
    local offsets = {
        -0.06, -0.02, 0.03, 0.06, 0.02, -0.04, -0.07,
        -0.01, 0.05, 0.08, 0.03, -0.03, 0.02, 0.00,
    }
    local points = {}
    local hiMax, loMin = endP, endP
    for i = 1, count do
        local p
        if i == count then
            p = endP
        else
            local idx = ((i + idxShift * 5 - 1) % #offsets) + 1
            p = clampItemPrice(cfg, endP * (1 + offsets[idx] * (cfg.beta / 0.11) * 1.6))
        end
        points[i] = p
        if p > hiMax then hiMax = p end
        if p < loMin then loMin = p end
    end
    return {
        price = endP,
        open = points[1],
        high = hiMax,
        low = loMin,
        mom = 0,
        momTicks = 0,
        points = points,
    }
end

local function ensureItemMarket(s)
    if not s then return nil end
    s.market = s.market or {}
    if not s.market.itemMarket then
        s.market.itemMarket = {
            day = s.day or 1,
            sessionSeq = 1,
            pnlDay = 0,
            tradesDay = 0,
            boughtTodayQty = 0,
            lastNewsIdx = 0,
            _seed = (s.day or 1) * 7331 + 199,
            news = {
                text = "每日08:00与20:00随跨服成交调价两次",
                itemId = "cbg_neck",
                dir = "flat",
                seq = 1,
            },
            series = {},
            holdings = {},
        }
    end
    local im = s.market.itemMarket
    im.sessionSeq = im.sessionSeq or 1
    im.series = im.series or {}
    im.holdings = im.holdings or {}
    for idx, cfg in ipairs(ItemMarket.ITEMS) do
        if not im.series[cfg.id] or not im.series[cfg.id].points or #im.series[cfg.id].points == 0 then
            im.series[cfg.id] = seedItemSeries(cfg, idx)
        end
        if not im.holdings[cfg.id] then
            im.holdings[cfg.id] = { qty = 0, avgCost = 0 }
        end
    end
    if not im.news then
        im.news = { text = "每日08:00与20:00随跨服成交调价两次", itemId = "cbg_neck", dir = "flat", seq = 1 }
    end
    return im
end

function ItemMarket.GetMeta(itemId)
    return ITEM_MAP[itemId] or ItemMarket.ITEMS[1]
end

function ItemMarket.GetPrice(s, itemId)
    local im = ensureItemMarket(s)
    local cfg = ItemMarket.GetMeta(itemId)
    local sr = im and im.series[cfg.id]
    return (sr and sr.price) or cfg.base
end

function ItemMarket.GetSeries(s, itemId)
    local im = ensureItemMarket(s)
    local cfg = ItemMarket.GetMeta(itemId)
    return im and im.series[cfg.id] or nil
end

function ItemMarket.GetChangePct(s, itemId)
    local sr = ItemMarket.GetSeries(s, itemId)
    local px = ItemMarket.GetPrice(s, itemId)
    local openP = (sr and sr.open) or px
    if openP <= 0.1 then return 0 end
    return ((px - openP) / openP) * 100
end

function ItemMarket.GetHolding(s, itemId)
    local im = ensureItemMarket(s)
    local cfg = ItemMarket.GetMeta(itemId)
    local h = im and im.holdings[cfg.id]
    return (h and h.qty) or 0, (h and h.avgCost) or 0
end

function ItemMarket.GetNews(s)
    local im = ensureItemMarket(s)
    return im and im.news or nil
end

function ItemMarket.GetSessionSeq(s)
    local im = ensureItemMarket(s)
    return (im and im.sessionSeq) or 1
end

function ItemMarket.GetSpread(s)
    return math.max(0.025, 0.040 - Skills.GetLevel(s, "market_sense") * 0.003)
end

function ItemMarket.GetSlippage(qty)
    local q = math.max(0, math.floor(tonumber(qty) or 0))
    if q <= 2 then return 0 end
    return math.min(0.05, (q - 2) * 0.008)
end

function ItemMarket.GetBuyQuote(s, itemId, qty)
    local q = math.max(0, math.floor(tonumber(qty) or 0))
    if q <= 0 then return 0, 0, 0 end
    local px = ItemMarket.GetPrice(s, itemId)
    local spread = ItemMarket.GetSpread(s)
    local slip = ItemMarket.GetSlippage(q)
    local unitBuy = px * (1 + spread * 0.35 + slip)
    local cost = math.ceil(q * unitBuy * 10) / 10
    return cost, unitBuy, slip
end

function ItemMarket.GetSellQuote(s, itemId, qty)
    local q = math.max(0, math.floor(tonumber(qty) or 0))
    if q <= 0 then return 0, 0, 0 end
    local px = ItemMarket.GetPrice(s, itemId)
    local spread = ItemMarket.GetSpread(s)
    local slip = ItemMarket.GetSlippage(q)
    local unitSell = px * (1 - spread * 0.65 - slip)
    local net = math.floor(q * unitSell * 10) / 10
    return net, unitSell, slip
end

function ItemMarket.GetBagUsage(s)
    local im = ensureItemMarket(s)
    local used = 0
    if im and im.holdings then
        for _, cfg in ipairs(ItemMarket.ITEMS) do
            local h = im.holdings[cfg.id]
            used = used + ((h and h.qty) or 0)
        end
    end
    local cap = 12 + Skills.GetLevel(s, "frugal_living") * 4
    return used, cap, math.max(0, cap - used)
end

function ItemMarket.GetDailyBuyQuota(s)
    local im = ensureItemMarket(s)
    local cap = 20 + ((s and s.chapter or 0) * 10) + Skills.GetLevel(s, "frugal_living") * 5
    local used = (im and im.boughtTodayQty) or 0
    return used, cap, math.max(0, cap - used)
end

function ItemMarket.GetStats(s)
    local im = ensureItemMarket(s)
    local usedBag, capBag, remBag = ItemMarket.GetBagUsage(s)
    local usedDay, capDay, remDay = ItemMarket.GetDailyBuyQuota(s)
    local speedMul = (s and s.market and s.market.live and s.market.live.speedMul) or 1
    return {
        speedMul = speedMul,
        pnlDay = (im and im.pnlDay) or 0,
        tradesDay = (im and im.tradesDay) or 0,
        bagUsed = usedBag,
        bagCap = capBag,
        bagRem = remBag,
        boughtTodayQty = usedDay,
        buyCapQty = capDay,
        buyRemQty = remDay,
        spreadRate = ItemMarket.GetSpread(s),
        sessionSeq = (im and im.sessionSeq) or 1,
    }
end

function ItemMarket.GetHeldList(s)
    local im = ensureItemMarket(s)
    local list = {}
    if not im then return list end
    for _, cfg in ipairs(ItemMarket.ITEMS) do
        local qty, avgCost = ItemMarket.GetHolding(s, cfg.id)
        if qty > 0 then
            local px = ItemMarket.GetPrice(s, cfg.id)
            local netAll, unitSell = ItemMarket.GetSellQuote(s, cfg.id, qty)
            local pnl = (avgCost > 0) and round1(netAll - qty * avgCost) or 0
            local chg = ItemMarket.GetChangePct(s, cfg.id)
            list[#list + 1] = {
                id = cfg.id,
                short = cfg.short,
                name = cfg.name,
                tag = cfg.tag,
                icon = cfg.icon,
                qty = qty,
                price = px,
                avgCost = avgCost,
                unitSell = unitSell,
                redeemCash = netAll,
                pnl = pnl,
                dir = (chg > 0.05 and 1) or ((chg < -0.05 and -1) or 0),
            }
        end
    end
    table.sort(list, function(a, b) return (a.redeemCash or 0) > (b.redeemCash or 0) end)
    return list
end

local function appendPoint(sr, cfg, nextP)
    nextP = clampItemPrice(cfg, nextP)
    sr.price = nextP
    table.insert(sr.points, nextP)
    while #sr.points > MAX_SESSION_POINTS do
        table.remove(sr.points, 1)
    end
    local hi, lo = nextP, nextP
    for _, p in ipairs(sr.points) do
        if p > hi then hi = p end
        if p < lo then lo = p end
    end
    sr.high = hi
    sr.low = lo
end

local function stepSessionPrices(im, isMorning, rng)
    local rand = makeRandFn(im, rng)
    local spawnedNews = nil
    local shockId, shockVal = nil, 0

    if #ITEM_NEWS_POOL > 0 and rand() < 0.72 then
        local idx = math.floor(rand() * #ITEM_NEWS_POOL) + 1
        if idx > #ITEM_NEWS_POOL then idx = #ITEM_NEWS_POOL end
        if #ITEM_NEWS_POOL > 1 and idx == (im.lastNewsIdx or 0) then
            idx = (idx % #ITEM_NEWS_POOL) + 1
        end
        im.lastNewsIdx = idx
        local item = ITEM_NEWS_POOL[idx]
        im.news = {
            text = item.text,
            itemId = item.itemId,
            dir = item.dir,
            seq = ((im.news and im.news.seq) or 0) + 1,
        }
        spawnedNews = im.news
        local targetSr = im.series[item.itemId]
        local cfg = ItemMarket.GetMeta(item.itemId)
        if targetSr and cfg then
            shockId = item.itemId
            shockVal = item.mom * cfg.base * cfg.beta * 0.85
            local rollFollow = rand()
            if rollFollow < 0.55 then
                targetSr.mom = item.mom * 0.55
                targetSr.momTicks = 1
            elseif rollFollow < 0.78 then
                targetSr.mom = 0
                targetSr.momTicks = 0
            else
                targetSr.mom = -item.mom * 0.50
                targetSr.momTicks = 1
            end
        end
    end

    for _, cfg in ipairs(ItemMarket.ITEMS) do
        local sr = im.series[cfg.id]
        local prevP = sr.price or cfg.base
        local pull = (cfg.base - prevP) * 0.16
        if prevP <= cfg.minP * 1.12 then
            pull = pull + cfg.base * cfg.beta * 0.65
        elseif prevP >= cfg.maxP * 0.90 then
            pull = pull - cfg.base * cfg.beta * 0.65
        end

        local shock = (shockId == cfg.id) and shockVal or 0
        local momDrift = 0
        if (sr.momTicks or 0) > 0 then
            momDrift = (sr.mom or 0) * cfg.base * cfg.beta * 0.75
            sr.mom = 0
            sr.momTicks = 0
        end

        local noise = (rand() - 0.5) * cfg.base * cfg.beta * 2.1
        local nextP = clampItemPrice(cfg, prevP + pull + shock + momDrift + noise)
        if isMorning then
            sr.open = nextP
        end
        appendPoint(sr, cfg, nextP)
    end

    im.sessionSeq = (im.sessionSeq or 1) + 1
    return true, spawnedNews
end

-- 晚间 20:00 调价节点
function ItemMarket.TickSession(s, slotTag, rng)
    local im = ensureItemMarket(s)
    if not im then return false, nil end
    return stepSessionPrices(im, false, rng)
end

-- 早间 08:00 调价与重置日内限额
function ItemMarket.RollDaily(s, rng)
    local im = ensureItemMarket(s)
    if not im then return end
    im.day = (s and s.day) or 1
    im.pnlDay = 0
    im.tradesDay = 0
    im.boughtTodayQty = 0
    stepSessionPrices(im, true, rng)
end

-- 兼容保留接口：已切换为游戏内 08:00 / 20:00 两次调价，壁钟帧不跳价
function ItemMarket.TickLive(s, dt, rng)
    return false, nil
end

function ItemMarket.Buy(s, itemId, qty)
    if not s or not s.p1 then return false end
    local im = ensureItemMarket(s)
    local cfg = ItemMarket.GetMeta(itemId)
    local q = math.floor(tonumber(qty) or 0)
    if q < 1 then
        State.Toast("至少买入 1 件")
        return false
    end

    local _, _, remBag = ItemMarket.GetBagUsage(s)
    if remBag < 1 then
        State.Toast("装备仓位已满，请先出手或升级精打细算")
        return false
    end
    local _, _, remDay = ItemMarket.GetDailyBuyQuota(s)
    if remDay < 1 then
        State.Toast("今日装备行限购额度已用完")
        return false
    end
    q = math.min(q, remBag, remDay)
    if q < 1 then return false end

    local px = ItemMarket.GetPrice(s, cfg.id)
    local cost, _, slip = ItemMarket.GetBuyQuote(s, cfg.id, q)
    if (s.cash or 0) + 1e-6 < cost then
        State.Toast(string.format("买入需现金 ¥%.1f", cost))
        return false
    end
    local buyEn = ItemMarket.GetBuyEnergyCost(cost)
    if ((s.p1 and s.p1.st and s.p1.st.en) or 0) < buyEn then
        State.Toast(string.format("装备行扫货需 %d 精力，先补状态", buyEn))
        return false
    end
    s.p1.st.en = State.Clamp((s.p1.st.en or 0) - buyEn)

    local h = im.holdings[cfg.id]
    local prevQty = h.qty or 0
    local prevAvg = h.avgCost or 0
    local newQty = prevQty + q
    h.avgCost = (prevQty * prevAvg + cost) / math.max(1, newQty)
    h.qty = newQty

    s.cash = math.max(0, (s.cash or 0) - cost)
    State.RecordExpense(s, cost, "invest")
    im.tradesDay = (im.tradesDay or 0) + 1
    im.boughtTodayQty = (im.boughtTodayQty or 0) + q

    Audio.Play("wb_cash")
    State.Float(string.format("入库 %s×%d", cfg.short, q), "cyan")
    if slip > 0 then
        State.Toast(string.format("扫货滑点+%.1f%% · 买入%d件%s(-¥%.1f)", slip * 100, q, cfg.name, cost))
    else
        State.Toast(string.format("¥%.1f买入%d件%s(-¥%.1f)", px, q, cfg.name, cost))
    end
    State.Bump(s)
    return true, {
        itemId = cfg.id,
        qty = q,
        price = px,
        cost = cost,
        avgCost = h.avgCost,
        slip = slip,
    }
end

function ItemMarket.Sell(s, itemId, qty)
    if not s or not s.p1 then return false end
    local im = ensureItemMarket(s)
    local cfg = ItemMarket.GetMeta(itemId)
    local h = im.holdings[cfg.id]
    local held = (h and h.qty) or 0
    if held < 1 then
        State.Toast("未持有 " .. cfg.name)
        return false
    end

    local q = math.min(held, math.floor(tonumber(qty) or held))
    if q < 1 then
        State.Toast("至少出货 1 件")
        return false
    end
    local sellEn = (ItemMarket.EN_COST and ItemMarket.EN_COST.sell) or 2
    if ((s.p1.st and s.p1.st.en) or 0) < sellEn then
        State.Toast(string.format("装备行出货需 %d 精力，先补状态", sellEn))
        return false
    end

    local px = ItemMarket.GetPrice(s, cfg.id)
    local net, unitSell, slip = ItemMarket.GetSellQuote(s, cfg.id, q)
    local avg = h.avgCost or 0
    local pnl = (avg > 0) and round1(net - q * avg) or 0
    local pnlPct = (avg > 0) and ((unitSell - avg) / avg * 100) or 0

    h.qty = held - q
    if h.qty <= 0 then
        h.qty = 0
        h.avgCost = 0
    end

    s.cash = (s.cash or 0) + net
    local gain = math.max(0, net - q * (avg > 0 and avg or px))
    gain = math.floor(gain * 10 + 0.5) / 10
    if s.p1 and gain > 0 then
        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + gain
        State.RecordIncome(s, gain, "sell")
    end
    im.pnlDay = round1((im.pnlDay or 0) + pnl)
    im.tradesDay = (im.tradesDay or 0) + 1

    if pnl >= 0 then
        Audio.Play("wb_cash")
        State.Float(string.format("+¥%.1f(盈%.1f)", net, pnl), "amber")
    else
        Audio.Play("wb_click")
        State.Float(string.format("+¥%.1f(损%.1f)", net, math.abs(pnl)), "red")
    end
    if slip > 0 then
        State.Toast(string.format("抛压滑点-%.1f%% · 出手%d件%s +¥%.1f", slip * 100, q, cfg.name, net))
    else
        State.Toast(string.format("现价¥%.1f出手%d件%s +¥%.1f", px, q, cfg.name, net))
    end
    if s.p1 and s.p1.st then
        s.p1.st.en = State.Clamp((s.p1.st.en or 0) - ItemMarket.EN_COST.sell)
    end
    State.Bump(s)
    return true, {
        itemId = cfg.id,
        qty = q,
        price = px,
        net = net,
        pnl = pnl,
        pnlPct = pnlPct,
        slip = slip,
    }
end

-- ---------------------------------------------------------------------------
-- B6: 大红实物背包（可持有观望行情或择时卖出，高溢价触发金卡演出）
-- ---------------------------------------------------------------------------
function ItemMarket.AddBigRed(s, name, icon, baseVal, colId)
    if not s or not s.p1 then return nil end
    s.p1.bigRedBag = s.p1.bigRedBag or {}
    s.p1._bigRedSeq = (s.p1._bigRedSeq or 0) + 1
    local entry = {
        uid = "br_" .. tostring(s.day or 1) .. "_" .. tostring(s.p1._bigRedSeq),
        id = colId or name,
        name = name or "禁区大红",
        icon = icon or "Textures/ui_hd/market/mkt_raid_heart.png",
        baseVal = math.max(20, math.floor((tonumber(baseVal) or 100) + 0.5)),
        foundDay = s.day or 1,
    }
    s.p1.bigRedBag[#s.p1.bigRedBag + 1] = entry
    State.Bump(s)
    return entry
end

function ItemMarket.GetBigRedPrice(s, entry)
    if not entry then return 0 end
    local base = entry.baseVal or 100
    local raidP = (s and s.market and s.market.prices and s.market.prices.raid) or 1.42
    local mktFactor = math.max(0.75, math.min(1.38, raidP / 1.42))
    local dayWave = 1.0 + 0.12 * math.sin(((s and s.day) or 1) * 1.7 + (entry.baseVal or 1) * 0.13)
    local mul = math.max(0.78, math.min(1.45, mktFactor * dayWave))
    return math.max(10, math.floor(base * mul + 0.5)), mul
end

function ItemMarket.GetBigRedBagValue(s)
    local bag = s and s.p1 and s.p1.bigRedBag
    if type(bag) ~= "table" then return 0 end
    local sum = 0
    for _, entry in ipairs(bag) do
        sum = sum + ItemMarket.GetBigRedPrice(s, entry)
    end
    return sum
end

function ItemMarket.SellBigRed(s, uid)
    if not s or not s.p1 or not s.p1.bigRedBag then return false, 0 end
    local idx, entry = nil, nil
    for i, it in ipairs(s.p1.bigRedBag) do
        if it.uid == uid then idx = i; entry = it; break end
    end
    if not entry then
        State.Toast("背包中未找到该物品")
        return false, 0
    end
    local px, mul = ItemMarket.GetBigRedPrice(s, entry)
    table.remove(s.p1.bigRedBag, idx)
    s.cash = (s.cash or 0) + px
    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + px
    State.RecordIncome(s, px, "sell", string.format("大红出货+¥%d", px))
    if mul >= 1.15 or px >= 200 then
        State.PushSurpriseCard({
            header = "交易高溢价出",
            name = entry.name,
            icon = entry.icon or "Textures/ui_hd/market/mkt_raid_heart.png",
            tier = "gold",
            estCash = px,
            subText = string.format("%.0f%% 高溢价成交", mul * 100),
        })
        Audio.Play("wb_bigdrop")
    else
        Audio.Play("wb_cash")
    end
    State.AddLog(s, string.format("交易行售出【%s】实到 ¥%d", entry.name, px))
    State.Toast(string.format("售出【%s】+¥%d", entry.name, px))
    State.Bump(s)
    return true, px
end

return ItemMarket
