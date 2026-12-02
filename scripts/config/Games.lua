-- ============================================================================
-- Games: 一阶段全部 6 种主流搬砖游戏（合法擦边名 + 玩法方向 + 针对练习）+ 日结零工
-- ============================================================================
local Games = {}

Games.MAX_WINDOWS = 4

Games.RAID_TIERS = {
    { id = 1, name = "裸跑刀",   cost = 0,   winBonus = 0.00, lootMul = 1.00, desc = "零成本空手摸金，撤离基础58%" },
    { id = 2, name = "半装进场", cost = 15,  winBonus = 0.22, lootMul = 1.48, desc = "配 ¥15 四级甲（撤离保装备、阵亡才损），撤离率+22%收益×1.48" },
    { id = 3, name = "满配重装", cost = 60,  winBonus = 0.28, lootMul = 2.15, desc = "配 ¥60 六套满改（撤离保装备、阵亡才损），撤离率+28%易爆大红" },
}

Games.DATA = {
    gold = {
        key = "gold",
        name = "《阿拉德搬砖记》",
        short = "搬砖记",
        tag = "横版肝图",
        tagColor = "gold",
        minCh = 0,
        currencyKey = "gold",
        currencyName = "阿拉德金币",
        currencyShort = "阿拉德币",
        baseRate = 1.25,
        rateMin = 0.72,
        rateMax = 2.05,
        icon = "icons/game_dungeon.png",
        screen = "dungeon",
        multiMode = "multi", maxSame = 3, multiLabel = "支持同游多开(≤3窗)",
        drainEn = 1.00,
        statHint = "纯肝稳产 · 消耗精力适中，注意防疲劳封号",
        desc = "经典横版格斗刷图打金，出币最稳；可选药水速通或极限双开。",
        practice = {
            cost = 0, name = "修炼场卡CD连招", skillGain = 3,
            en = -5, fu = -3, mo = 2, hy = 0,
            desc = "练熟技能聚怪与过图走位，操作技术+3（免费，微耗精力与饱腹）。",
        },
        modes = {
            { id = 1, name = "格兰迪全图搬砖流", tag = "零投入 · 稳",     invest = 0,  desc = "零前期成本刷满全疲劳，金币产出最稳，适合起步保底。" },
            { id = 2, name = "黑钻契约+双倍药水", tag = "投入¥12 · +32%", invest = 12, desc = "买药水与自动修理（持续6小时），刷图产出×1.32。" },
            { id = 3, name = "极限双开卡位摸金", tag = "双开 · 高危高产", invest = 0,  desc = "双开双号同刷，出金×1.42，但精力消耗+20%且封号风险上升。" },
        },
    },
    raid = {
        key = "raid",
        name = "《三角行动：摸金》",
        short = "摸金",
        tag = "高投入撤离",
        tagColor = "danger",
        minCh = 0,
        currencyKey = "raid",
        currencyName = "哈夫摸金币",
        currencyShort = "摸金币",
        baseRate = 1.42,
        rateMin = 0.85,
        rateMax = 2.45,
        icon = "icons/game_raid.png",
        screen = "fps",
        multiMode = "single", maxSame = 1, multiLabel = "射击实操·限单开",
        drainEn = 1.00,
        statHint = "看重配装投入与技巧 · 撤离成功高回报、阵亡损装备",
        desc = "热门搜打撤 FPS，选配装方案进禁区搜物资，活着撤离翻倍暴富，3%摸大红！",
        practice = {
            cost = 10, name = "靶场练压枪听声", skillGain = 4,
            en = -4, fu = -2, mo = 3, hy = 0,
            desc = "花 ¥10 开定制靶场练压枪跟枪与听声辨位，技术+4、心情+3。",
        },
        modes = {
            { id = 1, name = "裸装跑刀鼠鼠流", tag = "零风险 · 基础58%", invest = 0,  desc = "空手进图专舔边角保险箱，死了零损失，活着净赚。" },
            { id = 2, name = "四级半装卡点流", tag = "押¥15 · 收益×1.65", invest = 15, desc = "配 ¥15 四级套（撤离保本，阵亡损装备），撤离率+22%。" },
            { id = 3, name = "六套满改强吃保险", tag = "押¥60 · 爆率×2.65", invest = 60, desc = "满改战神装硬刚核心区（阵亡损 ¥60），撤离率+28%易出大红。" },
        },
    },
    boost = {
        key = "boost",
        name = "《王者峡谷·代打》",
        short = "代练",
        tag = "强技巧吃操作",
        tagColor = "cyan",
        minCh = 2,
        icon = "icons/game_moba.png",
        screen = "moba",
        multiMode = "single", maxSame = 1, multiLabel = "排位实操·限单开",
        deposit = 20, reward = 58, slices = 4,
        drainEn = 1.35,
        statHint = "高度吃技术与精力（消耗×1.35）· 翻车扣押金",
        desc = "接平台上分排位单，2小时一结；胜率看技术分，通宵单更肥。",
        practice = {
            cost = 0, name = "训练营打野控龙复盘", skillGain = 5,
            en = -6, fu = -3, mo = 1, hy = 0,
            desc = "高强度钻研刷野路线与切C时机，技术+5（较耗精力与饱腹）。",
        },
        modes = {
            { id = 1, name = "钻耀常规稳单", tag = "押¥20 · 结¥58", invest = 20, desc = "接普通排位单（2小时），胜率稳妥，保底赚单费。" },
            { id = 2, name = "巅峰百星高薪单", tag = "押¥35 · 结¥96", invest = 35, desc = "接高分战力单（2小时），超吃技术，失误掉心情更狠。" },
            { id = 3, name = "加急连胜包速单", tag = "押¥20 · 1.5h结¥68", invest = 20, desc = "3个时段极速交单，省时但神经紧绷，精力额外消耗。" },
        },
    },
    companion = {
        key = "companion",
        name = "《比心语音·陪玩》",
        short = "陪玩",
        tag = "情绪社交变现",
        tagColor = "magenta",
        minCh = 2,
        icon = "icons/game_companion.png",
        screen = "moba",
        multiMode = "single", maxSame = 1, multiLabel = "语音开麦·限单开",
        minMood = 45, hourlyPay = 20,
        drainEn = 0.95,
        statHint = "需心情≥45 · 耗心神情绪，高情商拿老板红包",
        desc = "接老板点单上麦开黑（需心情≥45）：稳拿¥20/h底薪，气氛好暴老板红包！",
        practice = {
            cost = 8, name = "润喉整活练段子", skillGain = 2,
            en = -2, fu = -2, mo = 12, hy = 3,
            desc = "花 ¥8 点杯热蜜茶润嗓子练开黑段子，心情+12、卫生+3、技术+2。",
        },
        modes = {
            { id = 1, name = "搞笑气氛娱乐单", tag = "稳底薪+中红包", invest = 0, desc = "全程提供情绪价值，掉心情较少，稳定¥20/h+偶发红包。" },
            { id = 2, name = "技术猛男带飞单", tag = "底薪¥25/h · 吃操作", invest = 0, desc = "带老板躺赢拿MVP，赢了双倍红包，输了被怪心情多掉。" },
            { id = 3, name = "深夜电台连麦局", tag = "底薪¥24/h · 大红包", invest = 0, desc = "深夜陪聊倾听，老板更容易刷大礼物，但非常耗心神精力。" },
        },
    },
    private = {
        key = "private",
        name = "《一刀999·复古传世》",
        short = "传世私服",
        tag = "重氪赌服风险",
        tagColor = "gold",
        minCh = 2,
        currencyKey = "private",
        currencyName = "传世元宝",
        currencyShort = "传世元宝",
        baseRate = 1.12,
        rateMin = 0.55,
        rateMax = 2.25,
        icon = "icons/game_private.png",
        screen = "dungeon",
        multiMode = "multi", maxSame = 2, multiLabel = "支持多开挂机(≤2窗)",
        buyIn = 260,
        drainEn = 0.90,
        statHint = "重前期投入¥260 · 半挂机省精力(×0.90)但随时关服",
        desc = "高爆率复古传世新开一区，先氪¥260拿赞助特权打金回收；GM随时可能跑路！",
        practice = {
            cost = 15, name = "蹲点Boss脚本调优", skillGain = 3,
            en = -3, fu = -2, mo = 2, hy = 0,
            desc = "花 ¥15 调试多开抢怪巡航参数，技术+3、小幅提升打金抢宝效率。",
        },
        modes = {
            { id = 1, name = "小资赞助稳挂档", tag = "首充¥260 · 稳收元宝", invest = 260, desc = "充值¥260解锁自动捡物与回收权限，高额产金防跑路。" },
            { id = 2, name = "沙城冠名豪赌档", tag = "追加¥180 · 产出×1.55", invest = 180, desc = "在进服后再追加¥180冠名（未进服先投¥260），产出×1.55极速回本！" },
        },
    },
    account = {
        key = "account",
        name = "《梦幻西游·五开养号》",
        short = "五开养号",
        tag = "长线多开复利",
        tagColor = "green",
        minCh = 2,
        icon = "icons/game_account.png",
        screen = "login",
        multiMode = "multi", maxSame = 2, multiLabel = "支持多组养号(≤2窗)",
        buyCost = 80, targetSlices = 14, sellBase = 360,
        drainEn = 0.92,
        statHint = "多开轻耗精力（×0.92）· 周期长成交单价高",
        desc = "起五开新号抓鬼做师门养成后挂藏宝阁卖出，长线复利稳赚（极低概率被找回）。",
        practice = {
            cost = 0, name = "藏宝阁估价选区配队", skillGain = 3,
            en = -2, fu = -1, mo = 4, hy = 0,
            desc = "研究热门鬼区金价与畅销门派搭配，技术+3、心情+4（零花费）。",
        },
        modes = {
            { id = 1, name = "经典五门捉鬼养老", tag = "起号¥80 · 14段卖¥360+", invest = 80,  desc = "投入¥80点卡与新手礼包，7小时成号卖出 ¥360+。" },
            { id = 2, name = "口袋精养极品号",   tag = "起号¥135 · 11段卖¥520+", invest = 135, desc = "追加点卡与口袋版经验，养成更快且藏宝阁溢价 ¥520+！" },
        },
    },
}

Games.ORDER = { "gold", "raid", "boost", "companion", "private", "account" }

Games.CURRENCY_ORDER = { "gold", "raid", "private" }

Games.CURRENCY_META = {
    gold = {
        key = "gold",
        gameKey = "gold",
        name = "阿拉德金币",
        short = "阿拉德币",
        baseRate = 1.25,
        rateMin = 0.72,
        rateMax = 2.05,
        vol = 0.24,
        color = { 255, 210, 88 },
    },
    raid = {
        key = "raid",
        gameKey = "raid",
        name = "哈夫摸金币",
        short = "摸金币",
        baseRate = 1.28,
        rateMin = 0.80,
        rateMax = 2.15,
        vol = 0.34,
        color = { 82, 232, 168 },
    },
    private = {
        key = "private",
        gameKey = "private",
        name = "传世元宝",
        short = "传世元宝",
        baseRate = 1.12,
        rateMin = 0.55,
        rateMax = 2.25,
        vol = 0.44,
        color = { 244, 128, 224 },
    },
}

Games.DAY_JOBS = {
    { id = "flyer",   name = "发传单日结", pay = 85,  en = -35, fu = -20, hy = -15, hours = 4, minEn = 35, minFu = 25, minHe = 30, desc = "街口站4小时发传单，立结 ¥85，累且掉卫生。（门槛：精力≥35、饱腹≥25、健康≥30）" },
    { id = "express", name = "快递分拣",   pay = 145, en = -50, fu = -35, hy = -25, hours = 5, minEn = 50, minFu = 35, minHe = 35, desc = "夜班仓库搬货5小时，日结 ¥145，腰酸背痛。（门槛：精力≥50、饱腹≥35、健康≥35）" },
}

function Games.Get(key)
    return Games.DATA[key] or Games.DATA.gold
end

return Games
