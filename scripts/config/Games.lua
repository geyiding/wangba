-- ============================================================================
-- Games: 一阶段 6 款差异化搬砖玩法（各自固定核心玩法 + 真实特色定位）+ 日结零工
-- ============================================================================
local Games = {}

Games.MAX_WINDOWS = 4

Games.RAID_BIG_REDS = {
    "非洲之心",
    "满改纯金条",
    "海洋之泪",
    "复苏呼吸机",
    "曼德尔超算核",
    "机械金表",
    "军用加密盘",
    "黑鹰匕首",
    "鎏金王冠",
    "热成像仪",
    "黑金印章",
    "量子密钥",
}

Games.RAID_TIERS = {
    { id = 1, name = "裸跑", cost = 0,  baseWinRate = 0.70, baseRedProb = 0.01,  redMul = 8,  baseYieldMul = 0.95, failLoseLoot = false, desc = "0成本试手 · 大红=时金×8" },
    { id = 2, name = "半装", cost = 15, baseWinRate = 0.65, baseRedProb = 0.03,  redMul = 15, baseYieldMul = 1.35, failLoseLoot = false, desc = "门票¥15 · 大红=时金×15" },
    { id = 3, name = "满配", cost = 55, baseWinRate = 0.62, baseRedProb = 0.055, redMul = 20, baseYieldMul = 2.30, failLoseLoot = true,  desc = "门票¥55 · 大红=时金×20" },
}

Games.RECHARGE_TIERS = {
    { id = "r20",  cost = 20,  bonus = 2,  total = 22,  tag = "稳妥首充", desc = "稳妥首充 · 够大厅5.5h" },
    { id = "r50",  cost = 50,  bonus = 10, total = 60,  tag = "超值推荐", desc = "超值推荐 · 够大厅15h" },
    { id = "r100", cost = 100, bonus = 28, total = 128, tag = "搬砖主力", desc = "搬砖主力 · 高性价比" },
    { id = "r200", cost = 200, bonus = 68, total = 268, tag = "网吧尊享", desc = "网吧尊享 · 全区通宵" },
}

Games.DATA = {
    gold = {
        key = "gold",
        name = "《毒奶粉·搬砖记》",
        short = "毒奶粉",
        tag = "稳定代肝",
        tagColor = "gold",
        minCh = 0,
        currencyKey = "gold",
        currencyName = "无色金币",
        currencyShort = "无色币",
        baseRate = 1.25,
        rateMin = 0.72,
        rateMax = 2.05,
        icon = "icons/cover_gold.png",
        screen = "dungeon",
        multiMode = "multi",
        maxSame = 3,
        roundSlices = 2,
        multiLabel = "稳定代肝·支持多开(≤3窗) · 60分/轮",
        drainEn = 0.95,
        featureTag = "稳产刷币",
        miniTag = "亲自搬砖",
        featureSummary = "0本钱稳产金币，60分/轮，可3开。",
        statHint = "纯肝稳产 · 消耗适中，可搭配挂机",
        desc = "替老板刷全图产无色金币，0成本可3开。",
        practice = {
            cost = 0, name = "练图刷怪", skillGain = 4,
            en = -5, fu = -3, mo = 2, hy = 0,
            desc = "练熟聚怪走位，熟练度+4（免费）。",
        },
    },
    raid = {
        key = "raid",
        name = "《八宝粥行动》",
        short = "八宝粥",
        tag = "技术+大红",
        tagColor = "danger",
        minCh = 0,
        exclusive = true,
        currencyKey = "raid",
        currencyName = "八宝摸金币",
        currencyShort = "摸金币",
        baseRate = 1.42,
        rateMin = 0.85,
        rateMax = 2.45,
        icon = "icons/cover_raid.png",
        screen = "fps",
        multiMode = "exclusive",
        maxSame = 1,
        roundSlices = 2,
        multiLabel = "独占专注·禁多开 · 60分/轮",
        drainEn = 1.08,
        featureTag = "摸金爆大红",
        miniTag = "亲自搜刮",
        featureSummary = "熟能生巧，偶爆大红暴富；限单开。",
        statHint = "独占吃操作 · 熟能生巧+偶爆大红",
        desc = "熟练越高产出与撤离越稳，偶爆大红！",
        practice = {
            cost = 10, name = "靶场压枪", skillGain = 5,
            en = -4, fu = -2, mo = 3, hy = 0,
            desc = "花 ¥10 靶场练压枪，熟练度+5、心情+3。",
        },
    },
    boost = {
        key = "boost",
        name = "《农药峡谷》",
        short = "农药峡谷",
        tag = "高薪实操",
        tagColor = "cyan",
        minCh = 0,
        icon = "icons/cover_boost.png",
        screen = "moba",
        multiMode = "single",
        maxSame = 1,
        requiresOrder = true,
        multiLabel = "QQ派单抢急单·无单不可开",
        deposit = 35,
        reward = 68,
        slices = 4,
        drainEn = 1.38,
        featureTag = "QQ抢现金单",
        featureSummary = "QQ抢现金单，押金成退败赔，大老板溢价高。",
        statHint = "QQ现金单 · 溢价高，包赔败扣押金",
        desc = "QQ接现金单，大老板单溢价高。",
        practice = {
            cost = 0, name = "训练营复盘", skillGain = 5,
            en = -6, fu = -3, mo = 1, hy = 0,
            desc = "钻研刷野切C节奏，熟练度+5（较耗精力）。",
        },
    },
    companion = {
        key = "companion",
        name = "《暖心连麦》",
        short = "暖心连麦",
        tag = "情绪变现",
        tagColor = "magenta",
        minCh = 0,
        icon = "icons/cover_companion.png",
        screen = "moba",
        multiMode = "single",
        maxSame = 1,
        roundSlices = 2,
        multiLabel = "语音接单·需心情≥45 · 60分/轮",
        minMood = 45,
        drainEn = 0.88,
        featureTag = "攒粉收打赏",
        featureSummary = "心情≥45开麦，粉丝越高打赏越厚。",
        statHint = "需心情≥45 · 先攒粉，粉丝厚稳赚",
        desc = "0粉起号攒人气，粉多底薪与打赏高。",
        practice = {
            cost = 8, name = "润喉练段子", skillGain = 3,
            en = -2, fu = -2, mo = 12, hy = 3,
            desc = "花 ¥8 润喉备段子，心情+12、卫生+3、熟练度+3。",
        },
    },
    private = {
        key = "private",
        name = "《一刀999·贪玩》",
        short = "一刀999",
        tag = "重氪高爆",
        tagColor = "gold",
        minCh = 0,
        currencyKey = "private",
        currencyName = "贪玩元宝",
        currencyShort = "元宝",
        baseRate = 1.12,
        rateMin = 0.55,
        rateMax = 2.25,
        icon = "icons/cover_private.png",
        screen = "dungeon",
        multiMode = "multi",
        maxSame = 2,
        roundSlices = 2,
        multiLabel = "挂机暴金·支持双开(≤2窗) · 60分/轮",
        buyIn = 800,
        drainEn = 0.86,
        featureTag = "高爆防跑路",
        miniTag = "亲自砍Boss",
        featureSummary = "投¥800爆元宝，可双开，小心跑路。",
        statHint = "赞助 ¥800 · 产币高支持双开，风险与回报并存",
        desc = "投¥800进服暴产元宝可双开，防GM跑路。",
        practice = {
            cost = 15, name = "调挂机脚本", skillGain = 4,
            en = -3, fu = -2, mo = 2, hy = 0,
            desc = "花 ¥15 调多开参数，熟练度+4提产宝。",
        },
    },
    account = {
        key = "account",
        name = "《梦幻东游》",
        short = "梦幻东游",
        tag = "重投入高回报",
        tagColor = "green",
        minCh = 0,
        icon = "icons/cover_account.png",
        screen = "login",
        multiMode = "multi",
        maxSame = 2,
        roundSlices = 3,
        multiLabel = "买号起飞·支持双组(≤2窗) · 90分/轮",
        buyCost = 5800,
        drainEn = 0.90,
        featureTag = "五开高回报",
        featureSummary = "¥5,800买号组，90分/轮稳赚出神装。",
        statHint = "买号投入 ¥5,800 · 永久拥有高薪五开账号组，越肝越稳",
        desc = "¥5,800买五开成品号，稳赚出无级别！",
        practice = {
            cost = 0, name = "配五门阵法", skillGain = 4,
            en = -2, fu = -1, mo = 4, hy = 0,
            desc = "优化五开刷本速度与配合，熟练度+4、心情+4（免费）。",
        },
    },
}

Games.ORDER = { "gold", "raid", "boost", "companion", "private", "account" }

Games.CURRENCY_ORDER = { "gold", "raid", "private" }

Games.CURRENCY_META = {
    gold = {
        key = "gold",
        gameKey = "gold",
        name = "无色金币",
        short = "无色币",
        baseRate = 1.25,
        rateMin = 0.62,
        rateMax = 2.45,
        vol = 0.42,
        color = { 255, 210, 88 },
    },
    raid = {
        key = "raid",
        gameKey = "raid",
        name = "八宝摸金币",
        short = "摸金币",
        baseRate = 1.42,
        rateMin = 0.70,
        rateMax = 2.85,
        vol = 0.52,
        color = { 82, 232, 168 },
    },
    private = {
        key = "private",
        gameKey = "private",
        name = "贪玩元宝",
        short = "元宝",
        baseRate = 1.12,
        rateMin = 0.48,
        rateMax = 2.65,
        vol = 0.60,
        color = { 244, 128, 224 },
    },
}

Games.BOOST_ORDERS = {
    -- 全品类 QQ 限时高价派单（均需押金 + 成退败赔 + 会断单；名气与对应游戏熟练度决定解锁与胜率）
    { id = "gold_abyss_qq",   gameKey = "gold",      senderPref = "feijie",   tier = "normal", title = "深渊全图代肝包天",     baseDeposit = 22,  baseReward = 58,  duration = 60,  slices = 2, expireMin = 45, baseWinRate = 0.88, volMin = 0.88, volMax = 1.24, weight = 22, minDay = 2, minFame = 0,  minSkill = 8 },
    { id = "star_promo",      gameKey = "boost",     senderPref = "feijie",   tier = "normal", title = "星耀晋级加急单",       baseDeposit = 30,  baseReward = 68,  duration = 60,  slices = 2, expireMin = 45, baseWinRate = 0.88, volMin = 0.88, volMax = 1.22, weight = 24, minDay = 2, minFame = 0,  minSkill = 5 },
    { id = "raid_escort_qq",  gameKey = "raid",      senderPref = "kshen",    tier = "normal", title = "八宝粥绝密护航单",     baseDeposit = 36,  baseReward = 82,  duration = 60,  slices = 2, expireMin = 40, baseWinRate = 0.84, volMin = 0.90, volMax = 1.25, weight = 18, minDay = 2, minFame = 12, minSkill = 12 },
    { id = "boss_custom",     gameKey = "boost",     senderPref = "feijie",   tier = "normal", title = "排位指定英雄单",       baseDeposit = 38,  baseReward = 84,  duration = 60,  slices = 2, expireMin = 40, baseWinRate = 0.85, volMin = 0.88, volMax = 1.24, weight = 18, minDay = 2, minFame = 14, minSkill = 14 },
    { id = "comp_vip_qq",     gameKey = "companion", senderPref = "bosslady", tier = "normal", title = "暖心包厢开麦专陪",     baseDeposit = 32,  baseReward = 78,  duration = 60,  slices = 2, expireMin = 38, baseWinRate = 0.86, volMin = 0.90, volMax = 1.26, weight = 16, minDay = 3, minFame = 18, minSkill = 15 },
    { id = "king_trial",      gameKey = "boost",     senderPref = "feijie",   tier = "normal", title = "王者渡劫冲星单",       baseDeposit = 48,  baseReward = 102, duration = 90,  slices = 3, expireMin = 35, baseWinRate = 0.82, volMin = 0.90, volMax = 1.28, weight = 15, minDay = 3, minFame = 22, minSkill = 20 },
    -- 大老板单（随名气与人脉提升权重与单价）
    { id = "gold_carry_vip",  gameKey = "gold",      senderPref = "feijie",   tier = "whale",  title = "团本带老板清票肥单",   baseDeposit = 60,  baseReward = 126, duration = 90,  slices = 3, expireMin = 34, baseWinRate = 0.80, volMin = 1.20, volMax = 1.65, weight = 14, minDay = 3, minFame = 26, minSkill = 24 },
    { id = "whale_vip",       gameKey = "boost",     senderPref = "feijie",   tier = "whale",  title = "大老板冲荣耀包赢单",   baseDeposit = 68,  baseReward = 138, duration = 90,  slices = 3, expireMin = 30, baseWinRate = 0.80, volMin = 1.28, volMax = 1.82, weight = 14, minDay = 3, minFame = 30, minSkill = 26 },
    { id = "priv_rush_vip",   gameKey = "private",   senderPref = "haoge",    tier = "whale",  title = "传世沙城抢首杀肥单",   baseDeposit = 85,  baseReward = 168, duration = 90,  slices = 3, expireMin = 30, baseWinRate = 0.78, volMin = 1.25, volMax = 1.75, weight = 12, minDay = 4, minFame = 36, minSkill = 18 },
    { id = "whale_peak",      gameKey = "boost",     senderPref = "feijie",   tier = "whale",  title = "富哥巅峰1800连胜单",   baseDeposit = 88,  baseReward = 172, duration = 90,  slices = 3, expireMin = 28, baseWinRate = 0.76, volMin = 1.32, volMax = 1.88, weight = 12, minDay = 4, minFame = 40, minSkill = 34 },
    -- 高价包赔硬单 / 梦幻五开帮战代管（高押高赚、失利罚押）
    { id = "gamble_streak",   gameKey = "boost",     senderPref = "feijie",   tier = "gamble", title = "包赔·15连胜硬单",      baseDeposit = 115, baseReward = 265, duration = 90,  slices = 3, expireMin = 26, baseWinRate = 0.54, volMin = 0.92, volMax = 1.38, weight = 12, minDay = 4, minFame = 34, minSkill = 30 },
    { id = "raid_boss_gamble",gameKey = "raid",      senderPref = "kshen",    tier = "gamble", title = "包出大红绝密专车单",   baseDeposit = 140, baseReward = 320, duration = 120, slices = 4, expireMin = 25, baseWinRate = 0.50, volMin = 0.95, volMax = 1.42, weight = 10, minDay = 5, minFame = 45, minSkill = 42 },
    { id = "acc_guild_vip",   gameKey = "account",   senderPref = "haoge",    tier = "whale",  title = "梦幻五开帮战代管单",   baseDeposit = 120, baseReward = 248, duration = 120, slices = 4, expireMin = 28, baseWinRate = 0.80, volMin = 1.20, volMax = 1.65, weight = 10, minDay = 5, minFame = 48, minSkill = 32 },
    { id = "gamble_nation",   gameKey = "boost",     senderPref = "feijie",   tier = "gamble", title = "包赔·国服百强冲标单",   baseDeposit = 185, baseReward = 435, duration = 120, slices = 4, expireMin = 22, baseWinRate = 0.45, volMin = 0.95, volMax = 1.48, weight = 10, minDay = 5, minFame = 52, minSkill = 48 },
    -- 冷门低价苦力单（无人抢、耐等，适合缺钱保底或练熟练度捡漏）
    { id = "gold_chore_cold",   gameKey = "gold",      senderPref = "feijie",   tier = "normal", cold = true, title = "低价清日常小号单",     baseDeposit = 10,  baseReward = 34,  duration = 60,  slices = 2, expireMin = 80, baseWinRate = 0.92, volMin = 0.85, volMax = 0.96, weight = 16, minDay = 2, minFame = 0,  minSkill = 0 },
    { id = "boost_rescue_cold", gameKey = "boost",     senderPref = "feijie",   tier = "normal", cold = true, title = "连败局低价救火单",     baseDeposit = 18,  baseReward = 44,  duration = 60,  slices = 2, expireMin = 75, baseWinRate = 0.84, volMin = 0.84, volMax = 0.95, weight = 14, minDay = 2, minFame = 0,  minSkill = 5 },
    { id = "raid_trash_cold",   gameKey = "raid",      senderPref = "kshen",    tier = "normal", cold = true, title = "捡破烂清任务杂活",     baseDeposit = 15,  baseReward = 46,  duration = 60,  slices = 2, expireMin = 80, baseWinRate = 0.88, volMin = 0.85, volMax = 0.96, weight = 14, minDay = 2, minFame = 0,  minSkill = 5 },
}

Games.DAY_JOBS = {
    { id = "flyer",   name = "发传单日结", pay = 55, en = -35, fu = -20, hy = -15, hours = 4, minEn = 35, minFu = 25, minHe = 30, desc = "站4小时发传单立结 ¥55，适合凑网费。" },
    { id = "express", name = "快递分拣",   pay = 95, en = -50, fu = -35, hy = -25, hours = 5, minEn = 50, minFu = 35, minHe = 35, desc = "夜班仓库搬货5小时，日结 ¥95，实打实流汗换本钱。" },
}

function Games.Get(key)
    return Games.DATA[key] or Games.DATA.gold
end

return Games
