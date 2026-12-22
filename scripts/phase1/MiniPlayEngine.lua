-- ============================================================================
-- MiniPlayEngine: 6 大核心搬砖游戏的「高波动礼袋 + 5秒读条」无脑爽感主回路
--   * 八宝粥行动(raid)     : 3×2 礼袋格盘直接拆封 -> 5秒跑图读条 -> 继续拆
--   * 毒奶粉·搬砖记(gold)  : 残血15%深渊BOSS -> 连点4下觉醒斩杀爆天柱 -> 5秒跑图
--   * 农药峡谷(boost)      : 残血18%敌方水晶 -> 连点4下五杀爆水晶礼袋 -> 5秒匹配
--   * 比心连麦(companion)  : 临门5秒PK冲刺 -> 连点4下喊麦炸土豪打赏礼袋 -> 5秒切场
--   * 一刀999(private)     : 残血12%沙城教主 -> 连点4下-999999光柱满屏 -> 5秒传送
--   * 梦幻东游(account)    : 3×1 未鉴定高宝图/神兵 -> 一键出极品 -> 5秒五开飞图
-- ============================================================================
local State = require("core/State")
local Market = require("phase1/Market")
local Skills = require("phase1/Skills")
local Work = require("phase1/Work")
local Audio = require("core/AudioService")

local MiniPlayEngine = {}

local dailyLuckyMod_ = nil
local function getDailyLucky()
    if dailyLuckyMod_ == false then return nil end
    if not dailyLuckyMod_ then
        local ok, m = pcall(require, "phase1/DailyLucky")
        dailyLuckyMod_ = (ok and m) or false
    end
    return dailyLuckyMod_ or nil
end

local needsMod_ = nil
local function getNeeds()
    if needsMod_ == false then return nil end
    if not needsMod_ then
        local ok, m = pcall(require, "phase1/Needs")
        needsMod_ = (ok and m) or false
    end
    return needsMod_ or nil
end

local cornerAdsMod_ = nil
local function getCornerAds()
    if cornerAdsMod_ == false then return nil end
    if not cornerAdsMod_ then
        local ok, m = pcall(require, "phase1/CornerAds")
        cornerAdsMod_ = (ok and m) or false
    end
    return cornerAdsMod_ or nil
end

MiniPlayEngine.COOLDOWN_SEC = 5.0

-- 亲自上手的收益系数：实测校准为挂机时薪的约 3 倍（精力消耗约 5 倍），手操是「拿精力换时薪」
MiniPlayEngine.MANUAL_YIELD_MUL = 2.0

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
        title = "八宝粥 · 搜刮",
        mode = "grid",
        cols = 3,
        rows = 2,
        currency = "raid",
        unitLabel = "万",
        cta = "搜刮物资",
        entryTag = "点屏搜刮 ▶",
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
    tetris = {
        key = "tetris",
        title = "仓管 · 俄罗斯方块",
        mode = "boss",
        tapsNeeded = 4,
        startHpPct = 20,
        critText = "消行出货!",
        currency = "cash",
        unitLabel = "元",
        cta = "旋块整理",
        entryTag = "点屏消行 ▶",
        cdText = "备好下批军需",
        baseUnit = 6.5,
    },
    siege = {
        key = "siege",
        title = "弹弹堂 · 代拆金库",
        mode = "boss",
        tapsNeeded = 4,
        startHpPct = 25,
        critText = "坍塌三倍!",
        currency = "cash",
        unitLabel = "元",
        cta = "抛射轰堡",
        entryTag = "点屏轰堡 ▶",
        cdText = "部署下座堡垒",
        baseUnit = 7.5,
    },
    miner = {
        key = "miner",
        title = "怀旧矿洞 · 掘金",
        mode = "boss",
        tapsNeeded = 4,
        startHpPct = 22,
        critText = "满载金钻!",
        currency = "cash",
        unitLabel = "元",
        cta = "放钩掘金",
        entryTag = "点屏挖矿 ▶",
        cdText = "深入下层矿脉",
        baseUnit = 7.5,
    },
    merge = {
        key = "merge",
        title = "合大金砖 · 冲战力",
        mode = "boss",
        tapsNeeded = 4,
        startHpPct = 20,
        critText = "合成暴涨!",
        currency = "cash",
        unitLabel = "元",
        cta = "精准落球",
        entryTag = "点屏合成 ▶",
        cdText = "清点金库宝匣",
        baseUnit = 7.5,
    },
    match3 = {
        key = "match3",
        title = "富婆代消 · 急单",
        mode = "boss",
        tapsNeeded = 4,
        startHpPct = 20,
        critText = "魔力清屏!",
        currency = "cash",
        unitLabel = "元",
        cta = "提示可消",
        entryTag = "点屏三消 ▶",
        cdText = "刷新下张急单",
        baseUnit = 6.5,
    },
    brick = {
        key = "brick",
        title = "暗黑破壁 · 弹珠",
        mode = "boss",
        tapsNeeded = 4,
        startHpPct = 25,
        critText = "三球齐发!",
        currency = "cash",
        unitLabel = "元",
        cta = "发射弹珠",
        entryTag = "点屏弹珠 ▶",
        cdText = "重铸下一堵墙",
        baseUnit = 6.5,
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
    tetris = {
        gray   = { { name = "单排军需件", icon = "Textures/ui_hd/icons/cash.png" }, { name = "零散弹药箱", icon = "Textures/ui_hd/icons/mat_ticket.png" } },
        blue   = { { name = "双连货柜赏", icon = "Textures/ui_hd/icons/cash.png" }, { name = "齐整机密匣", icon = "Textures/ui_hd/icons/mat_keycard.png" } },
        purple = { { name = "三连满仓单", icon = "Textures/ui_hd/icons/mat_chest.png" }, { name = "军工急单费", icon = "Textures/ui_hd/icons/cash.png" } },
        gold   = { { name = "四消爆仓金", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "绝密金砖车", icon = "Textures/ui_hd/icons/mat_banner.png" } },
        red    = { { name = "传奇清舱赏", icon = "Textures/ui_hd/icons/cover_tetris.png" }, { name = "总裁包库赏", icon = "Textures/ui_hd/pc/pc_coin_pile.png" } },
    },
    siege = {
        gray   = { { name = "木箱碎木赏", icon = "Textures/ui_hd/icons/cash.png" }, { name = "门卫零钱袋", icon = "Textures/ui_hd/icons/mat_ticket.png" } },
        blue   = { { name = "炸墙战利金", icon = "Textures/ui_hd/icons/cash.png" }, { name = "分裂清障赏", icon = "Textures/ui_hd/icons/mat_scroll.png" } },
        purple = { { name = "堡垒破箱礼", icon = "Textures/ui_hd/icons/mat_chest.png" }, { name = "烈焰轰塌费", icon = "Textures/ui_hd/icons/cash.png" } },
        gold   = { { name = "首杀三倍赏", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "双箱全破金", icon = "Textures/ui_hd/icons/mat_banner.png" } },
        red    = { { name = "一炮平金库", icon = "Textures/ui_hd/icons/cover_siege.png" }, { name = "弹神包场赏", icon = "Textures/ui_hd/pc/pc_coin_pile.png" } },
    },
    miner = {
        gray   = { { name = "碎金石小费", icon = "Textures/ui_hd/icons/cash.png" }, { name = "小块原矿石", icon = "Textures/ui_hd/icons/mat_ticket.png" } },
        blue   = { { name = "饱满大金块", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "幸运问号袋", icon = "Textures/ui_hd/icons/mat_chest.png" } },
        purple = { { name = "深层彩晶矿", icon = "Textures/ui_hd/icons/mat_keycard.png" }, { name = "炸桶清矿赏", icon = "Textures/ui_hd/icons/cash.png" } },
        gold   = { { name = "深井绝世钻", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "省榜矿神赏", icon = "Textures/ui_hd/icons/mat_banner.png" } },
        red    = { { name = "压轴满仓钻", icon = "Textures/ui_hd/icons/cover_miner.png" }, { name = "地心纯金脉", icon = "Textures/ui_hd/pc/pc_coin_pile.png" } },
    },
    merge = {
        gray   = { { name = "碎银试手费", icon = "Textures/ui_hd/icons/cash.png" }, { name = "古铜小钱单", icon = "Textures/ui_hd/icons/mat_ticket.png" } },
        blue   = { { name = "翡翠玉璧单", icon = "Textures/ui_hd/icons/cash.png" }, { name = "叠金连爆赏", icon = "Textures/ui_hd/icons/mat_scroll.png" } },
        purple = { { name = "红宝星钻赏", icon = "Textures/ui_hd/icons/mat_chest.png" }, { name = "天降连环合", icon = "Textures/ui_hd/icons/cash.png" } },
        gold   = { { name = "皇家凤冠赏", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "战力冲榜奖", icon = "Textures/ui_hd/icons/mat_banner.png" } },
        red    = { { name = "传国玉玺尊", icon = "Textures/ui_hd/icons/cover_merge.png" }, { name = "顶配至尊单", icon = "Textures/ui_hd/pc/pc_coin_pile.png" } },
    },
    match3 = {
        gray   = { { name = "保底代消费", icon = "Textures/ui_hd/icons/cash.png" }, { name = "三消茶水钱", icon = "Textures/ui_hd/icons/mat_ticket.png" } },
        blue   = { { name = "连爆四消包", icon = "Textures/ui_hd/icons/cash.png" }, { name = "稳星急单款", icon = "Textures/ui_hd/icons/mat_scroll.png" } },
        purple = { { name = "双鸟共振礼", icon = "Textures/ui_hd/icons/mat_chest.png" }, { name = "省榜加急赏", icon = "Textures/ui_hd/icons/cash.png" } },
        gold   = { { name = "魔力鸟清屏", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "富婆加鸡腿", icon = "Textures/ui_hd/icons/mat_banner.png" } },
        red    = { { name = "天降满屏消", icon = "Textures/ui_hd/icons/cover_match3.png" }, { name = "省一皇冠赏", icon = "Textures/ui_hd/pc/pc_coin_pile.png" } },
    },
    brick = {
        gray   = { { name = "碎晶基础费", icon = "Textures/ui_hd/icons/cash.png" }, { name = "弹珠连击钱", icon = "Textures/ui_hd/icons/mat_ticket.png" } },
        blue   = { { name = "金砖破壁金", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "广域接球赏", icon = "Textures/ui_hd/icons/mat_protect.png" } },
        purple = { { name = "三球狂轰单", icon = "Textures/ui_hd/icons/mat_chest.png" }, { name = "全屏弹射奖", icon = "Textures/ui_hd/icons/cash.png" } },
        gold   = { { name = "暗黑红箱爆", icon = "Textures/ui_hd/pc/pc_coin_pile.png" }, { name = "无伤清壁赏", icon = "Textures/ui_hd/icons/mat_banner.png" } },
        red    = { { name = "双墙全破赏", icon = "Textures/ui_hd/icons/cover_brick.png" }, { name = "太初破壁赏", icon = "Textures/ui_hd/pc/pc_coin_pile.png" } },
    },
}

local SHOW_TIER_WEIGHTS = {
    gray   = 35,
    blue   = 40,
    purple = 25,
    gold   = 0,
    red    = 0,
}

local SHOW_LOOT_POOLS = {
    gold = {
        gray = {
            { name = "破碎紫装散件", icon = "Textures/ui_hd/market/mkt_dnf_clone.png", quip = "分解当垫子" },
            { name = "零散无色晶块", icon = "Textures/ui_hd/market/mkt_coin_gold.png", quip = "蚊子腿也是肉" },
        },
        blue = {
            { name = "成捆无色小晶", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "稳定进账中" },
            { name = "稀有附魔粉卡", icon = "Textures/ui_hd/market/mkt_dnf_card.png", quip = "小赚一笔!" },
        },
        purple = {
            { name = "紫卡·骨戒坯", icon = "Textures/ui_hd/market/mkt_dnf_card.png", quip = "紫光一闪!" },
            { name = "+13强增幅券", icon = "Textures/ui_hd/market/mkt_dnf_amp.png", quip = "老板狂喜!" },
        },
        gold = {
            { name = "深渊双黄闪光", icon = "Textures/ui_hd/market/mkt_dnf_mythic.png", quip = "队友全酸了!" },
            { name = "纯净黄金增幅", icon = "Textures/ui_hd/market/mkt_dnf_amp.png", quip = "金光柱冲天!" },
        },
        red = {
            { name = "神话双黄大爆", icon = "Textures/ui_hd/market/mkt_dnf_mythic.png", quip = "全网吧围观!!" },
            { name = "太初绝世神兵", icon = "Textures/ui_hd/market/mkt_dnf_card.png", quip = "这波直接毕业!" },
        },
    },
    raid = {
        gray = {
            { name = "生锈螺丝散件", icon = "Textures/ui_hd/market/mkt_cs_case.png", quip = "破铜烂铁带走" },
            { name = "弹匣零件杂货", icon = "Textures/ui_hd/market/mkt_coin_raid.png", quip = "顺手揣兜里" },
        },
        blue = {
            { name = "绝密军用物资", icon = "Textures/ui_hd/market/mkt_cs_case.png", quip = "盒里不空!" },
            { name = "精良战术短刀", icon = "Textures/ui_hd/market/mkt_cs_knife.png", quip = "摸到值钱货!" },
        },
        purple = {
            { name = "六套满改护甲", icon = "Textures/ui_hd/market/mkt_raid_suit.png", quip = "紫光出货啦!" },
            { name = "高纯小金块", icon = "Textures/ui_hd/market/mkt_raid_goldbar.png", quip = "沉甸甸真香!" },
        },
        gold = {
            { name = "满改战术金匣", icon = "Textures/ui_hd/market/mkt_raid_goldbar.png", quip = "金砖塞满包!" },
            { name = "绝密六套武装", icon = "Textures/ui_hd/market/mkt_raid_suit.png", quip = "满载准备撤离!" },
        },
        red = {
            { name = "绝密军需核心", icon = "Textures/ui_hd/market/mkt_raid_goldbar.png", quip = "满载准备撤离!" },
            { name = "高配战术礼匣", icon = "Textures/ui_hd/market/mkt_raid_suit.png", quip = "今晚加鸡腿!!" },
        },
    },
    boost = {
        gray = {
            { name = "顺风茶水赏金", icon = "Textures/ui_hd/icons/cash.png", quip = "稳稳拿捏!" },
            { name = "连胜排位星标", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "轻松推进一局" },
        },
        blue = {
            { name = "金牌辅助赏包", icon = "Textures/ui_hd/icons/cash.png", quip = "带飞不迷路" },
            { name = "暗金武器皮肤", icon = "Textures/ui_hd/market/mkt_cs_ak.png", quip = "手感拉满!" },
        },
        purple = {
            { name = "五杀MVP战利", icon = "Textures/ui_hd/market/mkt_cs_gloves.png", quip = "全场最佳!!" },
            { name = "省标冲榜大赏", icon = "Textures/ui_hd/market/mkt_cs_ak.png", quip = "老板发红点了!" },
        },
        gold = {
            { name = "大老板加鸡腿", icon = "Textures/ui_hd/market/mkt_cs_dlore.png", quip = "老板直呼大腿!" },
            { name = "国服车队赏金", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "一波推爆水晶!" },
        },
        red = {
            { name = "国一五杀天秀", icon = "Textures/ui_hd/market/mkt_cs_dlore.png", quip = "老板狂刷大红包!" },
            { name = "纪念龙狙奇赏", icon = "Textures/ui_hd/market/mkt_cs_knife.png", quip = "这把直接封神!" },
        },
    },
    companion = {
        gray = {
            { name = "粉丝小心心堆", icon = "Textures/ui_hd/icons/cash.png", quip = "直播间气氛暖" },
            { name = "弹幕荧光棒礼", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "谢谢水友捧场!" },
        },
        blue = {
            { name = "炫酷墨镜打赏", icon = "Textures/ui_hd/icons/cash.png", quip = "人气稳步涨!" },
            { name = "点歌鲜花礼篮", icon = "Textures/ui_hd/market/mkt_cbg_ring.png", quip = "声音好听加倍!" },
        },
        purple = {
            { name = "炫彩超跑空降", icon = "Textures/ui_hd/market/mkt_priv_crown.png", quip = "公屏刷起来!!" },
            { name = "房管礼炮齐鸣", icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png", quip = "热榜飙升中!" },
        },
        gold = {
            { name = "土豪浪漫马车", icon = "Textures/ui_hd/market/mkt_priv_crown.png", quip = "老板大气破费!" },
            { name = "金钻皇冠加冕", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "直播间沸腾啦!" },
        },
        red = {
            { name = "榜一超级火箭", icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png", quip = "满屏礼花炸场!!" },
            { name = "豪哥帝王礼盒", icon = "Textures/ui_hd/market/mkt_priv_crown.png", quip = "全服播报起飞!" },
        },
    },
    private = {
        gray = {
            { name = "散落铜钱元宝", icon = "Textures/ui_hd/market/mkt_coin_private.png", quip = "满地叮当响" },
            { name = "沃玛首饰堆", icon = "Textures/ui_hd/market/mkt_priv_ring.png", quip = "一刀清一屏!" },
        },
        blue = {
            { name = "祖玛元宝大袋", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "元宝捡到手软" },
            { name = "护身特戒碎片", icon = "Textures/ui_hd/market/mkt_priv_ring.png", quip = "光柱亮起来了!" },
        },
        purple = {
            { name = "麻痹神戒坯子", icon = "Textures/ui_hd/market/mkt_priv_ring.png", quip = "全屏紫光柱!" },
            { name = "赤月圣战宝甲", icon = "Textures/ui_hd/market/mkt_priv_crown.png", quip = "砍翻沙城教主!" },
        },
        gold = {
            { name = "开天斩神战刃", icon = "Textures/ui_hd/market/mkt_priv_blade.png", quip = "999999暴击金柱!" },
            { name = "沙城霸主王冠", icon = "Textures/ui_hd/market/mkt_priv_crown.png", quip = "一刀满屏元宝!" },
        },
        red = {
            { name = "屠龙至尊圣刃", icon = "Textures/ui_hd/market/mkt_priv_blade.png", quip = "全服唯一大红柱!" },
            { name = "至尊麻痹特戒", icon = "Textures/ui_hd/market/mkt_priv_ring.png", quip = "直接横扫沙巴克!" },
        },
    },
    account = {
        gray = {
            { name = "80环装武器盒", icon = "Textures/ui_hd/market/mkt_cbg_sword.png", quip = "五开稳稳保底" },
            { name = "精致护腕杂宝", icon = "Textures/ui_hd/market/mkt_cbg_belt.png", quip = "自动摆摊回血" },
        },
        blue = {
            { name = "高伤简易宝剑", icon = "Textures/ui_hd/market/mkt_cbg_sword.png", quip = "小赚一笔货!" },
            { name = "变异灵兽胚子", icon = "Textures/ui_hd/market/mkt_cbg_pet.png", quip = "老板爱买这种!" },
        },
        purple = {
            { name = "全红善恶神宠", icon = "Textures/ui_hd/market/mkt_cbg_pet.png", quip = "紫光鉴定出货!" },
            { name = "愤怒特效腰带", icon = "Textures/ui_hd/market/mkt_cbg_belt.png", quip = "藏宝楼秒上架!" },
        },
        gold = {
            { name = "晶清极品铠甲", icon = "Textures/ui_hd/market/mkt_cbg_armor.png", quip = "五开欧气爆棚!" },
            { name = "神链·法暴极品", icon = "Textures/ui_hd/market/mkt_cbg_neck.png", quip = "老板私聊问价!" },
        },
        red = {
            { name = "150无级别神刃", icon = "Textures/ui_hd/market/mkt_cbg_blade_god.png", quip = "当场暴富!!买房!" },
            { name = "全服第一神链", icon = "Textures/ui_hd/market/mkt_cbg_neck.png", quip = "弹窗都炸红了!" },
        },
    },
    tetris = {
        gray   = { { name = "军需零件柜", icon = "Textures/ui_hd/icons/cash.png", quip = "稳稳消一行" } },
        blue   = { { name = "双消货箱赏", icon = "Textures/ui_hd/icons/cover_tetris.png", quip = "双连发货!" } },
        purple = { { name = "三连满仓金", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "手速起飞!!" } },
        gold   = { { name = "四连Tetris神箱", icon = "Textures/ui_hd/icons/cover_tetris.png", quip = "满仓封神!!" } },
        red    = { { name = "金库至尊大红单", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "老板翻倍追赏!" } },
    },
    siege = {
        gray   = { { name = "破木箱小赏", icon = "Textures/ui_hd/icons/cash.png", quip = "准度不错!" } },
        blue   = { { name = "堡垒连锁崩", icon = "Textures/ui_hd/icons/cover_siege.png", quip = "一炮掀翻天!" } },
        purple = { { name = "金库宝箱礼", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "满地掉金币!" } },
        gold   = { { name = "首杀双倍金箱", icon = "Textures/ui_hd/icons/cover_siege.png", quip = "神箭破双城!" } },
        red    = { { name = "王冠国库全毁", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "三关绝世重赏!" } },
    },
    miner = {
        gray   = { { name = "原矿小金粒", icon = "Textures/ui_hd/icons/cash.png", quip = "稳钩进账" } },
        blue   = { { name = "足金大金块", icon = "Textures/ui_hd/icons/cover_miner.png", quip = "沉甸甸真香!" } },
        purple = { { name = "地心巨钻矿", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "老板拍案叫绝!" } },
        gold   = { { name = "连钻狂潮大赏", icon = "Textures/ui_hd/icons/cover_miner.png", quip = "双钻满舱!!" } },
        red    = { { name = "千年纯金矿脉", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "矿王暴富回城!" } },
    },
    merge = {
        gray   = { { name = "青铜钱合银", icon = "Textures/ui_hd/icons/cash.png", quip = "顺手合成!" } },
        blue   = { { name = "翡翠大金砖", icon = "Textures/ui_hd/icons/cover_merge.png", quip = "连环升阶!" } },
        purple = { { name = "蓝钻进阶赏", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "单价狂飙!!" } },
        gold   = { { name = "金凤冠降世", icon = "Textures/ui_hd/icons/cover_merge.png", quip = "金光满罐!!" } },
        red    = { { name = "传国玉玺暴富", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "终极神宝出世!" } },
    },
    match3 = {
        gray   = { { name = "三消甜品单", icon = "Textures/ui_hd/icons/cash.png", quip = "轻松稳推" } },
        blue   = { { name = "四消条纹爆", icon = "Textures/ui_hd/icons/cover_match3.png", quip = "连锁炸场!" } },
        purple = { { name = "魔力鸟清屏", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "省榜急单稳!" } },
        gold   = { { name = "全屏彩虹连爆", icon = "Textures/ui_hd/icons/cover_match3.png", quip = "富婆拍桌加赏!" } },
        red    = { { name = "榜首双冠重赏", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "当场打满大单!" } },
    },
    brick = {
        gray   = { { name = "破晶小红包", icon = "Textures/ui_hd/icons/cash.png", quip = "连击不断!" } },
        blue   = { { name = "分裂三球阵", icon = "Textures/ui_hd/icons/cover_brick.png", quip = "满屏轰砖!" } },
        purple = { { name = "绯红宝箱爆", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "金币滚滚来!" } },
        gold   = { { name = "烈焰贯通金墙", icon = "Textures/ui_hd/icons/cover_brick.png", quip = "一串到底太爽!" } },
        red    = { { name = "霓虹全破满贯", icon = "Textures/ui_hd/pc/pc_coin_pile.png", quip = "两关无伤爆金!" } },
    },
}

local SHOW_SCATTER_ICONS = {
    gold      = { "Textures/ui_hd/market/mkt_coin_gold.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/market/mkt_dnf_card.png", "Textures/ui_hd/market/mkt_dnf_amp.png", "Textures/ui_hd/market/mkt_dnf_clone.png" },
    raid      = { "Textures/ui_hd/market/mkt_coin_raid.png", "Textures/ui_hd/market/mkt_cs_case.png", "Textures/ui_hd/market/mkt_raid_goldbar.png", "Textures/ui_hd/market/mkt_raid_suit.png", "Textures/ui_hd/market/mkt_cs_knife.png" },
    boost     = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/market/mkt_cs_ak.png", "Textures/ui_hd/market/mkt_cs_gloves.png" },
    companion = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/pc/sprites/spr_comp_rocket.png", "Textures/ui_hd/market/mkt_priv_crown.png" },
    private   = { "Textures/ui_hd/market/mkt_coin_private.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/market/mkt_priv_ring.png", "Textures/ui_hd/market/mkt_priv_crown.png" },
    account   = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/market/mkt_cbg_sword.png", "Textures/ui_hd/market/mkt_cbg_belt.png", "Textures/ui_hd/market/mkt_cbg_pet.png", "Textures/ui_hd/market/mkt_cbg_armor.png" },
    tetris    = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/icons/cover_tetris.png", "Textures/ui_hd/icons/mat_chest.png" },
    siege     = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/icons/cover_siege.png", "Textures/ui_hd/icons/mat_chest.png" },
    miner     = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/icons/cover_miner.png", "Textures/ui_hd/icons/mat_chest.png" },
    merge     = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/icons/cover_merge.png", "Textures/ui_hd/icons/mat_banner.png" },
    match3    = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/icons/cover_match3.png", "Textures/ui_hd/icons/mat_scroll.png" },
    brick     = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/pc/pc_coin_pile.png", "Textures/ui_hd/icons/cover_brick.png", "Textures/ui_hd/icons/mat_chest.png" },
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

--- 把掉落提升 steps 档（gray<blue<purple<gold<red），金额按新旧档位的倍率区间中点之比同步放大
function MiniPlayEngine.BoostDropTier(drop, steps)
    if not drop or (steps or 0) <= 0 then return drop end
    local order = MiniPlayEngine.TIER_ORDER
    local from = order[drop.tier] or 1
    local to = math.min(5, from + steps)
    if to <= from then return drop end
    local fromMeta = MiniPlayEngine.TIER_META[drop.tier]
    local toKey = drop.tier
    for tk, lv in pairs(order) do
        if lv == to then toKey = tk; break end
    end
    local toMeta = MiniPlayEngine.TIER_META[toKey]
    local scale = ((toMeta.mulMin + toMeta.mulMax) / 2) / ((fromMeta.mulMin + fromMeta.mulMax) / 2)
    drop.tier = toKey
    drop.tierLabel = toMeta.label
    drop.color = toMeta.color
    drop.amount = math.max(0.1, math.floor(drop.amount * scale * 10 + 0.5) / 10)
    drop.text = (drop.unitLabel == "元")
        and string.format("+¥%d", math.floor(drop.amount + 0.5))
        or string.format("+%.1f万", drop.amount)
    return drop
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
    if not s or not s.p1 or (s.p1.st and (s.p1.st.en or 0) < 5) then
        return false, "精力不足，先休息再上手"
    end
    if gameKey == "boost" then
        if not MiniPlayEngine.FindActiveBoostWindow(s) then
            return false, "需先接企聊派单才能打农药"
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

-- 单个房间只占一轮代肝的一部分。保留装备、熟练度和行情收益，升档后只取最终档位的份额。
local roomShare = { gray = 0.09, blue = 0.13, purple = 0.20, gold = 0.32, red = 0.52 }
function MiniPlayEngine.PriceDungeonDrop(drop)
    local meta = MiniPlayEngine.TIER_META[drop.tier]
    local mid = (meta.mulMin + meta.mulMax) * 0.5
    drop.amount = math.max(0.1, math.floor(drop.amount * roomShare[drop.tier] / mid * 10 + 0.5) / 10)
    drop.text = string.format("+%.1f万", drop.amount)
end

--- 计算同熟练度/座位/图鉴下「自动挂机 1 轮」的预期基准收益，用于手操兜底校验（手操保底必高于挂机）
function MiniPlayEngine.CalcAutoRoundBaseline(s, gameKey)
    local cfg = MiniPlayEngine.GetConfig(gameKey)
    local p1 = s and s.p1
    local sk = (p1 and p1.skill and p1.skill[gameKey]) or 5
    local colMul = 1.0 + ((Skills and Skills.WorkYieldMul and s and Skills.WorkYieldMul(s)) and (Skills.WorkYieldMul(s) - 1.0) or 0)
    local skMul = 1.0 + math.max(0, sk - 5) * 0.010
    local nd = getNeeds()
    local paceMul = (nd and nd.PACE_YIELD_MUL) or (1.0 / 1.5)
    local moodMul = (nd and nd.GetMoodBonusMul and s) and nd.GetMoodBonusMul(s) or 1.0
    local ca = getCornerAds()
    local adYieldMul = (ca and s) and ca.GetYieldMul(s) or 1.0
    local ym = paceMul * moodMul * adYieldMul * State.FarmingMultiplier(gameKey, sk)
    if cfg.currency == "gold" then
        return math.max(5.0, 9.5 * skMul * colMul * ym)
    elseif cfg.currency == "raid" then
        return math.max(2.2, 4.2 * skMul * colMul * ym)
    elseif cfg.currency == "private" then
        return math.max(3.0, 5.5 * skMul * colMul * ym)
    elseif gameKey == "account" then
        return math.max(25, math.floor(38 * skMul * colMul * ym + 0.5))
    elseif gameKey == "companion" or gameKey == "boost" then
        return math.max(16, math.floor(24 * skMul * colMul * ym + 0.5))
    end
    -- 6 款经典现金小游戏：挂机每轮按 1.5x 耐用度折算，手操最低保底高于此值
    return math.max(16, math.floor((23 + sk * 0.28) * colMul * ym + 0.5))
end

--- 直接构造按实操表现结算的现金/小档掉落卡（随熟练度平滑放大，用于连消/合成/抓矿/破砖即时爆金）
function MiniPlayEngine.BuildDirectDrop(s, gameKey, opts)
    local cfg = MiniPlayEngine.GetConfig(gameKey)
    local o = opts or {}
    local tier = (MiniPlayEngine.TIER_META[o.tier or "blue"] and (o.tier or "blue")) or "blue"
    local meta = MiniPlayEngine.TIER_META[tier]
    local sk = (s and s.p1 and s.p1.skill and s.p1.skill[gameKey]) or 5
    local skillMul = 1.0 + math.max(0, sk - 5) * 0.006
    local dl = getDailyLucky()
    local dailyYield = (dl and s) and dl.GetGameYieldMul(s, gameKey, "arcade") or 1.0
    local nd = getNeeds()
    local paceMul = (nd and nd.PACE_YIELD_MUL) or (1.0 / 1.5)
    local moodMul = (nd and nd.GetMoodBonusMul and s) and nd.GetMoodBonusMul(s) or 1.0
    local ca = getCornerAds()
    local adYieldMul = (ca and s) and ca.GetYieldMul(s) or 1.0
    local amt = math.max(1, math.floor((tonumber(o.directCash) or 2) * skillMul * dailyYield * paceMul * moodMul * adYieldMul + 0.5))
    local pool = (LOOT_POOLS[gameKey] and LOOT_POOLS[gameKey][tier]) or (LOOT_POOLS[gameKey] and LOOT_POOLS[gameKey].blue) or LOOT_POOLS.gold[tier]
    local item = pool and pool[1] or { name = cfg.title or "手操赏金", icon = "Textures/ui_hd/icons/cash.png" }
    return {
        tier = tier,
        tierLabel = meta.label,
        color = meta.color,
        name = o.fxLabel or item.name,
        icon = o.fxIcon or item.icon,
        amount = amt,
        fans = o.fans or 0,
        winBonus = o.winBonus or 0,
        unitLabel = "元",
        text = string.format("+¥%d", amt),
    }
end

---@param manual? boolean 亲自上手结算：乘手操收益系数（旧的无脑点屏模式不传）
---@param forceTier? string 可选强制指定掉落档位（与实操爆出的极品/大红视觉严格绑定）
function MiniPlayEngine.RollLoot(s, gameKey, rng, manual, forceTier, dungeonRoom)
    local cfg = MiniPlayEngine.GetConfig(gameKey)

    local pickedTier = "gray"
    if forceTier and MiniPlayEngine.TIER_META[forceTier] then
        pickedTier = forceTier
    else
        local tiers = { "gray", "blue", "purple", "gold", "red" }
        local weights = {}
        local totalW = 0
        local dl = getDailyLucky()
        local dMods = (dl and s) and dl.GetModifiers(s) or nil
        local ca = getCornerAds()
        local adDropMul = (ca and s) and ca.GetDropRateMul(s) or 1.0
        local luck = ((dMods and dMods.dropLuck) or 0) + (adDropMul > 1.0 and 1.0 or 0)
        for i, tk in ipairs(tiers) do
            ---@type number
            local w = MiniPlayEngine.TIER_META[tk].weight
            if luck > 0 then
                if tk == "red" or tk == "gold" then
                    w = w * (1.0 + luck * 1.4)
                elseif tk == "purple" then
                    w = w * (1.0 + luck * 0.6)
                elseif tk == "gray" then
                    w = math.max(10, w * (1.0 - luck * 0.35))
                end
            end
            weights[i] = w
            totalW = totalW + w
        end

        local roll = randFloat(rng, 0, totalW)
        local acc = 0
        for i, tk in ipairs(tiers) do
            acc = acc + weights[i]
            if roll <= acc then
                pickedTier = tk
                break
            end
        end
    end

    local meta = MiniPlayEngine.TIER_META[pickedTier]
    local mul = randFloat(rng, meta.mulMin, meta.mulMax)
    local sk = (s and s.p1 and s.p1.skill and s.p1.skill[gameKey]) or 5
    local skillMul = 1.0 + math.max(0, sk - 5) * 0.005
    local rawAmt = (cfg.baseUnit or 1.0) * mul * skillMul
    if pickedTier ~= "gold" and pickedTier ~= "red" then
        rawAmt = rawAmt * State.FarmingMultiplier(gameKey, sk)
    end
    if dungeonRoom and gameKey == "gold" then
        local _, hourly = Work.GoldPerHour(s)
        -- 自动按游戏时钟结算，手打按现实时间。倍速时同步部分收益，仍给多开留出优势。
        local pace = s.speedMul == 2 and 1.72 or 1.0
        rawAmt = hourly * pace * mul / getNeeds().PACE_YIELD_MUL
    elseif manual then
        rawAmt = rawAmt * MiniPlayEngine.MANUAL_YIELD_MUL
    end
    local dlY = getDailyLucky()
    if dlY and s then
        rawAmt = rawAmt * dlY.GetGameYieldMul(s, gameKey, (cfg.currency == "cash" and gameKey ~= "account") and "arcade" or "mmo")
    end
    local nd = getNeeds()
    local paceMul = (nd and nd.PACE_YIELD_MUL) or (1.0 / 1.5)
    local moodMul = (nd and nd.GetMoodBonusMul and s) and nd.GetMoodBonusMul(s) or 1.0
    local ca = getCornerAds()
    local adYieldMul = (ca and s) and ca.GetYieldMul(s) or 1.0
    rawAmt = rawAmt * paceMul * moodMul * adYieldMul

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

function MiniPlayEngine.ApplyDrop(s, gameKey, drop, enCost)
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

    if p1.st then
        p1.st.en = State.Clamp((p1.st.en or 0) - (enCost or 2))
    end
    if p1.skill then
        p1.skill[gameKey] = math.min(100, (p1.skill[gameKey] or 5) + 0.4)
    end
    Skills.AddStat(s, "roundsDone", 1)

    if drop.tier == "red" or drop.tier == "gold" then
        local estCash = (cfg.currency == "gold" or cfg.currency == "raid" or cfg.currency == "private")
            and math.floor((drop.amount or 0) * Market.GetPrice(s, cfg.currency) + 0.5)
            or math.floor((drop.amount or 0) + 0.5)
        State.PushSurpriseCard({
            header = (drop.tier == "red") and "手操出大红" or "手操出金货",
            name = drop.name,
            icon = drop.icon,
            tier = drop.tier,
            estCash = estCash,
            subText = drop.text,
        })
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
            sess.orderTitle = boostWin.orderTitle or boostWin.modeName or "企聊派单"
            sess.phase = "cooldown"
            sess.cooldownLeft = sess.orderFinished and 1.6 or MiniPlayEngine.COOLDOWN_SEC
        else
            sess.phase = "cooldown"
            sess.cooldownLeft = MiniPlayEngine.COOLDOWN_SEC
        end
        return true, "revealed", drop, nil
    end
end

function MiniPlayEngine.RollAutoShowDrop(s, gameKey, rng)
    local cfg = MiniPlayEngine.GetConfig(gameKey)

    -- B1：装饰性自动掉落严格封顶紫色（灰35 / 蓝40 / 紫25），金/红仅由真实结算触发
    local tiers = { "gray", "blue", "purple" }
    local weights = {}
    local totalW = 0
    for i, tk in ipairs(tiers) do
        local w = SHOW_TIER_WEIGHTS[tk] or 25
        weights[i] = w
        totalW = totalW + w
    end

    local roll = randFloat(rng, 0, totalW)
    local pickedTier = "purple"
    local acc = 0
    for i, tk in ipairs(tiers) do
        acc = acc + weights[i]
        if roll <= acc then
            pickedTier = tk
            break
        end
    end

    local meta = MiniPlayEngine.TIER_META[pickedTier]
    local showPool = (SHOW_LOOT_POOLS[gameKey] and SHOW_LOOT_POOLS[gameKey][pickedTier]) or SHOW_LOOT_POOLS.gold[pickedTier]
    local item = showPool[randInt(rng, 1, #showPool)] or showPool[1]

    local microAmt, microFans, valText = 0, 0, ""
    if gameKey == "boost" then
        microAmt = (pickedTier == "red" and 6) or (pickedTier == "gold" and 3) or (pickedTier == "purple" and 1) or 0
        valText = (microAmt > 0) and string.format("+¥%d", microAmt) or "推塔加速"
    elseif cfg.currency == "companion" then
        microAmt = (pickedTier == "red" and 8) or (pickedTier == "gold" and 4) or (pickedTier == "purple" and 2) or 1
        microFans = (pickedTier == "red" and 5) or (pickedTier == "gold" and 3) or 1
        valText = string.format("+¥%d · 粉+%d", microAmt, microFans)
    elseif cfg.currency == "cash" then
        microAmt = (pickedTier == "red" and 10) or (pickedTier == "gold" and 5) or (pickedTier == "purple" and 2) or 1
        valText = string.format("+¥%d", microAmt)
    else
        local mul = (pickedTier == "red" and 1.2) or (pickedTier == "gold" and 0.6) or (pickedTier == "purple" and 0.3) or 0.1
        microAmt = math.max(0.1, math.floor(((cfg.baseUnit or 1.0) * mul) * 10 + 0.5) / 10)
        valText = string.format("+%.1f万", microAmt)
    end

    return {
        tier = pickedTier,
        tierLabel = meta.label,
        color = meta.color,
        name = item.name,
        icon = item.icon,
        quip = item.quip or "手气不错!",
        scatterIcons = SHOW_SCATTER_ICONS[gameKey] or SHOW_SCATTER_ICONS.gold,
        microAmount = microAmt,
        microFans = microFans,
        unitLabel = cfg.unitLabel,
        text = valText,
    }
end

function MiniPlayEngine.ApplyAutoShowMicroReward(s, gameKey, drop, win)
    if not s or not s.p1 or not drop or not win then return false end
    local p1 = s.p1
    if not p1.pcOnline then return false end
    local cfg = MiniPlayEngine.GetConfig(gameKey)

    win.autoLootCount = (win.autoLootCount or 0) + 1
    win.lastAutoDrop = {
        tier = drop.tier,
        tierLabel = drop.tierLabel,
        color = drop.color,
        name = drop.name,
        text = drop.text,
        quip = drop.quip,
        icon = drop.icon,
    }

    -- 防止暂停时间重复领取：同一游戏分钟或同波次仅入账一次微额掉落，仅真正常开时发放小彩头
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    if (win._lastAutoRewardMin or -1) == absMin then
        return true
    end
    if gameKey == "boost" and not MiniPlayEngine.FindActiveBoostWindow(s) then
        return true
    end
    win._lastAutoRewardMin = absMin

    local amt = drop.microAmount or 0
    if amt > 0 then
        if cfg.currency == "gold" or cfg.currency == "raid" or cfg.currency == "private" then
            Market.AddCurrency(s, cfg.currency, amt)
            State.RecordGoldEarned(s, cfg.currency, amt)
            win.sessionGold = (win.sessionGold or 0) + amt
        elseif cfg.currency == "cash" or cfg.currency == "companion" then
            local cashAmt = math.floor(amt + 0.5)
            if cashAmt > 0 then
                s.cash = (s.cash or 0) + cashAmt
                p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + cashAmt
                State.RecordIncome(s, cashAmt, gameKey)
                win.sessionCash = (win.sessionCash or 0) + cashAmt
            end
            if cfg.currency == "companion" and (drop.microFans or 0) > 0 then
                p1.companionFans = (p1.companionFans or 0) + drop.microFans
            end
        end
    end

    if drop.tier == "red" or drop.tier == "gold" then
        win.sessionLogs = win.sessionLogs or {}
        table.insert(win.sessionLogs, 1, string.format("★爆出【%s】%s", drop.name, drop.text))
        while #win.sessionLogs > 5 do table.remove(win.sessionLogs) end
        p1.sessionLogs = win.sessionLogs
    end
    return true
end

function MiniPlayEngine.GetPrewarmShowTextures()
    local seen, out = {}, {}
    local function add(p)
        if p and p ~= "" and not seen[p] then
            seen[p] = true
            out[#out + 1] = p
        end
    end
    for _, pools in pairs(SHOW_LOOT_POOLS) do
        for _, list in pairs(pools) do
            for _, item in ipairs(list) do add(item.icon) end
        end
    end
    for _, list in pairs(SHOW_SCATTER_ICONS) do
        for _, p in ipairs(list) do add(p) end
    end
    return out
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
