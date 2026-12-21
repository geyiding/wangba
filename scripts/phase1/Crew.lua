-- ============================================================================
-- Crew: 网吧全员图鉴（常驻/流动访客） + 20小时长线收服门槛 + 个人/小弟统一订单池
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Skills = require("phase1/Skills")
local Npcs = require("config/Npcs")
local PrivateBoss = require("phase1/PrivateBoss")
local QQBus = require("phase1/QQBus")
local OrderGroup = require("phase1/OrderGroup")
local Audio = require("core/AudioService")

local Crew = {}

Crew.MAX_MEMBERS = 6

-- 全网吧 24 位顾客（包厢6 + 电竞8 + 大厅10）：10位常驻主顾 + 14位流动访客（初始18人在场、6空位轮换，收为小弟后永久常驻）
Crew.ROSTER = {
    -- 【大厅区 · 10座】
    {
        id = "ajie", name = "阿杰", seatLabel = "大厅37号", zone = "hall", gx = 0.18, gy = 0.74,
        portrait = "ui_hd/portraits/buddy_ajie.png", sourceType = "buddy", permanent = true,
        specialty = "gold", specialtyName = "毒奶粉代肝", baseWinRate = 0.84, speedMul = 1.12,
        specScore = 86, tech = 84, quality = 88, maxStamina = 100,
        intro = "常驻老主顾，手速稳，接代肝单从不掉链子。",
    },
    {
        id = "dapeng", name = "大鹏", seatLabel = "大厅39号", zone = "hall", gx = 0.50, gy = 0.78,
        portrait = "ui_hd/portraits/buddy_dapeng.png", sourceType = "buddy", permanent = true,
        specialty = "raid", specialtyName = "八宝粥护航", baseWinRate = 0.82, speedMul = 1.08,
        specScore = 82, tech = 81, quality = 82, maxStamina = 100,
        intro = "跑刀架枪一把好手，总窝在大厅边座摸金。",
    },
    {
        id = "laoli", name = "老李", seatLabel = "大厅38旁", zone = "hall", gx = 0.82, gy = 0.74,
        portrait = "ui_hd/portraits/patron_17.png", sourceType = "npc", permanent = true,
        specialty = "all", specialtyName = "全能老油条", baseWinRate = 0.78, speedMul = 1.00,
        specScore = 76, tech = 76, quality = 86, maxStamina = 100,
        intro = "老网吧混子，哪款游戏缺人都能替一脚。",
    },
    {
        id = "panghu", name = "胖虎", seatLabel = "大厅31号", zone = "hall", gx = 0.12, gy = 0.65,
        portrait = "ui_hd/portraits/patron_03.png", sourceType = "visitor", permanent = true,
        specialty = "gold", specialtyName = "深渊猛男流", baseWinRate = 0.82, speedMul = 1.08,
        specScore = 83, tech = 80, quality = 74, maxStamina = 100,
        intro = "天天啃烤肠连肝三个号，常年霸占大厅31号机。",
    },
    {
        id = "aqiang", name = "阿强", seatLabel = "大厅32号", zone = "hall", gx = 0.28, gy = 0.65,
        portrait = "ui_hd/portraits/patron_08.png", sourceType = "visitor", permanent = true,
        specialty = "private", specialtyName = "传奇攻沙手", baseWinRate = 0.83, speedMul = 1.06,
        specScore = 84, tech = 82, quality = 79, maxStamina = 100,
        intro = "热血行会骨干，包宿蹲BOSS从不缺席。",
    },
    {
        id = "xiaowen", name = "小文", seatLabel = "大厅33号", zone = "hall", gx = 0.44, gy = 0.65,
        portrait = "ui_hd/portraits/patron_04.png", sourceType = "visitor", permanent = false, initPresent = true, stayDays = 5,
        specialty = "boost", specialtyName = "农药补位星", baseWinRate = 0.80, speedMul = 1.05,
        specScore = 79, tech = 78, quality = 76, maxStamina = 100,
        intro = "刚下班来网吧放松的年轻上班族，明早还得早起。",
    },
    {
        id = "guangtou", name = "光头哥", seatLabel = "大厅34号", zone = "hall", gx = 0.60, gy = 0.65,
        portrait = "ui_hd/portraits/patron_06.png", sourceType = "visitor", permanent = false, initPresent = true, stayDays = 6,
        specialty = "raid", specialtyName = "跑刀老司机", baseWinRate = 0.85, speedMul = 1.07,
        specScore = 85, tech = 84, quality = 83, maxStamina = 100,
        intro = "干完日结外卖就来摸几把金，熟了干活很拼。",
    },
    {
        id = "afei", name = "阿飞", seatLabel = "大厅35号", zone = "hall", gx = 0.76, gy = 0.65,
        portrait = "ui_hd/portraits/patron_05.png", sourceType = "visitor", permanent = false, initPresent = true, stayDays = 4,
        specialty = "gold", specialtyName = "夜班肝帝", baseWinRate = 0.81, speedMul = 1.12,
        specScore = 86, tech = 82, quality = 75, maxStamina = 100,
        intro = "只在夜里出没的闷声肝帝，手速快话极少。",
    },
    {
        id = "dazhuang", name = "大壮", seatLabel = "大厅36号", zone = "hall", gx = 0.90, gy = 0.65,
        portrait = "ui_hd/portraits/patron_12.png", sourceType = "visitor", permanent = false, initPresent = false, stayDays = 5,
        specialty = "all", specialtyName = "梦幻五开党", baseWinRate = 0.80, speedMul = 1.04,
        specScore = 78, tech = 79, quality = 84, maxStamina = 100,
        intro = "隔壁厂调休的大壮哥，过阵子轮班就会暂别。",
    },
    {
        id = "xiaoyu", name = "小雨", seatLabel = "大厅40号", zone = "hall", gx = 0.90, gy = 0.82,
        portrait = "ui_hd/portraits/patron_07.png", sourceType = "visitor", permanent = false, initPresent = false, stayDays = 6,
        specialty = "companion", specialtyName = "元气开黑妹", baseWinRate = 0.82, speedMul = 1.08,
        specScore = 80, tech = 81, quality = 88, maxStamina = 100,
        intro = "爱笑的附近职高妹子，周末常在40号机开麦。",
    },

    -- 【电竞区 · 8座】
    {
        id = "xiaoya", name = "小雅", seatLabel = "电竞B12", zone = "esports", gx = 0.18, gy = 0.45,
        portrait = "ui_hd/portraits/buddy_xiaoya.png", sourceType = "buddy", permanent = true,
        specialty = "boost", specialtyName = "农药/连麦单", baseWinRate = 0.86, speedMul = 1.15,
        specScore = 89, tech = 88, quality = 90, maxStamina = 100,
        intro = "电竞区高分女神，只要按时结账就能稳稳冲分。",
    },
    {
        id = "aze", name = "阿泽", seatLabel = "电竞B01", zone = "esports", gx = 0.34, gy = 0.45,
        portrait = "ui_hd/portraits/patron_11.png", sourceType = "visitor", permanent = true,
        specialty = "raid", specialtyName = "全图压枪神", baseWinRate = 0.88, speedMul = 1.14,
        specScore = 92, tech = 91, quality = 82, maxStamina = 100,
        intro = "前FPS半职业替补，常驻电竞区B01打靶拉枪。",
    },
    {
        id = "zimo", name = "子墨", seatLabel = "电竞B02", zone = "esports", gx = 0.50, gy = 0.45,
        portrait = "ui_hd/portraits/patron_09.png", sourceType = "visitor", permanent = true,
        specialty = "boost", specialtyName = "百星野王", baseWinRate = 0.87, speedMul = 1.16,
        specScore = 90, tech = 89, quality = 80, maxStamina = 100,
        intro = "本地青年电竞社主力打野，周末常来包夜。",
    },
    {
        id = "akai", name = "阿凯", seatLabel = "电竞B06", zone = "esports", gx = 0.66, gy = 0.45,
        portrait = "ui_hd/portraits/patron_18.png", sourceType = "visitor", permanent = false, initPresent = true, stayDays = 5,
        specialty = "boost", specialtyName = "农药巅峰打手", baseWinRate = 0.88, speedMul = 1.16,
        specScore = 91, tech = 90, quality = 77, maxStamina = 100,
        intro = "路过讨生活的年轻代练，过阵子或搬走。",
    },
    {
        id = "yanjing", name = "眼镜哥", seatLabel = "电竞B09", zone = "esports", gx = 0.82, gy = 0.45,
        portrait = "ui_hd/portraits/patron_19.png", sourceType = "visitor", permanent = false, initPresent = true, stayDays = 5,
        specialty = "gold", specialtyName = "多开脚本流", baseWinRate = 0.84, speedMul = 1.18,
        specScore = 88, tech = 84, quality = 81, maxStamina = 100,
        intro = "前外包程序猿，偶尔来通宵刷图赚房费。",
    },
    {
        id = "xiaoju", name = "小橘", seatLabel = "电竞B04", zone = "esports", gx = 0.18, gy = 0.54,
        portrait = "ui_hd/portraits/patron_02.png", sourceType = "visitor", permanent = false, initPresent = true, stayDays = 6,
        specialty = "companion", specialtyName = "连麦气氛C位", baseWinRate = 0.84, speedMul = 1.10,
        specScore = 84, tech = 83, quality = 89, maxStamina = 100,
        intro = "染着挑染短发的电竞女孩，嗓音甜操作还不菜。",
    },
    {
        id = "laoma", name = "老马", seatLabel = "电竞B05", zone = "esports", gx = 0.50, gy = 0.54,
        portrait = "ui_hd/portraits/patron_01.png", sourceType = "visitor", permanent = false, initPresent = false, stayDays = 4,
        specialty = "private", specialtyName = "外包多开王", baseWinRate = 0.85, speedMul = 1.15,
        specScore = 87, tech = 85, quality = 86, maxStamina = 100,
        intro = "出差测试工程师，住旁边天天来。",
    },
    {
        id = "tiezhu", name = "铁柱", seatLabel = "电竞B07", zone = "esports", gx = 0.82, gy = 0.54,
        portrait = "ui_hd/portraits/patron_13.png", sourceType = "visitor", permanent = false, initPresent = false, stayDays = 5,
        specialty = "gold", specialtyName = "水友主播流", baseWinRate = 0.83, speedMul = 1.12,
        specScore = 85, tech = 82, quality = 78, maxStamina = 100,
        intro = "自带声卡的小主播，常借高配电竞机开播整活。",
    },

    -- 【包厢区 · 6座】
    {
        id = "kjie", name = "K姐", seatLabel = "包厢V03", zone = "booth", gx = 0.24, gy = 0.17,
        portrait = "ui_hd/portraits/patron_14.png", sourceType = "visitor", permanent = true,
        specialty = "companion", specialtyName = "包厢金主嗓", baseWinRate = 0.86, speedMul = 1.10,
        specScore = 87, tech = 86, quality = 94, maxStamina = 100,
        intro = "长租双屏包厢女高管，话少人脉广。",
    },
    {
        id = "qinchuan", name = "秦川", seatLabel = "包厢V06", zone = "booth", gx = 0.50, gy = 0.17,
        portrait = "ui_hd/portraits/patron_16.png", sourceType = "visitor", permanent = true,
        specialty = "account", specialtyName = "军师多开王", baseWinRate = 0.86, speedMul = 1.12,
        specScore = 93, tech = 88, quality = 91, maxStamina = 100,
        intro = "长包V06五开搬砖的精算鬼才，极少翻车。",
    },
    {
        id = "dayong", name = "大勇", seatLabel = "包厢V01", zone = "booth", gx = 0.76, gy = 0.17,
        portrait = "ui_hd/portraits/patron_20.png", sourceType = "visitor", permanent = false, initPresent = true, stayDays = 6,
        specialty = "raid", specialtyName = "硬核搜打撤", baseWinRate = 0.86, speedMul = 1.05,
        specScore = 88, tech = 87, quality = 92, maxStamina = 100,
        intro = "退伍后兜风包厢，撤离老道但住几天。",
    },
    {
        id = "alin", name = "阿琳", seatLabel = "包厢V02", zone = "booth", gx = 0.24, gy = 0.28,
        portrait = "ui_hd/portraits/patron_21.png", sourceType = "visitor", permanent = false, initPresent = true, stayDays = 6,
        specialty = "companion", specialtyName = "语音气氛组", baseWinRate = 0.85, speedMul = 1.10,
        specScore = 85, tech = 84, quality = 88, maxStamina = 100,
        intro = "声音甜的兼职主播，随时可能接外单。",
    },
    {
        id = "chenmo", name = "陈默", seatLabel = "包厢V04", zone = "booth", gx = 0.50, gy = 0.28,
        portrait = "ui_hd/portraits/patron_10.png", sourceType = "visitor", permanent = false, initPresent = false, stayDays = 5,
        specialty = "account", specialtyName = "原画摸鱼佬", baseWinRate = 0.84, speedMul = 1.08,
        specScore = 84, tech = 83, quality = 89, maxStamina = 100,
        intro = "接外包插画累了就来包厢挂梦幻。",
    },
    {
        id = "sutang", name = "苏糖", seatLabel = "包厢V05", zone = "booth", gx = 0.76, gy = 0.28,
        portrait = "ui_hd/portraits/patron_15.png", sourceType = "visitor", permanent = false, initPresent = false, stayDays = 5,
        specialty = "boost", specialtyName = "国服软辅姐", baseWinRate = 0.85, speedMul = 1.10,
        specScore = 88, tech = 86, quality = 85, maxStamina = 100,
        intro = "周末包间开黑的强力辅助，常换场。",
    },
}

-- 24 位常客个人小故事（C3：信任达标或雇佣时可查看的角色背景）
local CREW_STORIES = {
    ajie     = "皖北来打工，想进城市赛证明手速。",
    dapeng   = "跟风创业亏本后，靠八宝粥摸金站稳。",
    laoli    = "老网吧泡了三年，嘴贫但真有事挺义气。",
    panghu   = "白班修车夜里搬砖，手黑却极扛造。",
    aqiang   = "昔日沙城老指挥，最护自己行会兄弟。",
    xiaowen  = "冲分上头的硬核玩家，接单为买女友礼物。",
    guangtou = "白天跑外卖十二小时，半夜刷两把撤离。",
    afei     = "凌晨两点准时上线，在物流园分拣快递。",
    dazhuang = "机械厂三班倒技工，攒钱想回乡开五金店。",
    xiaoyu   = "元气职高妹，靠周末连麦攒下笔记本。",
    xiaoya   = "曾进城市联赛四强，攒钱准备开甜品店。",
    aze      = "前FPS青训替补，退下后专练摸金听声。",
    zimo     = "南城大电竞社打野，打完总爱去吃炒粉。",
    akai     = "靠代练挣出学费的狠人，记满版本攻略。",
    yanjing  = "辞职的前测试员，自写了套切窗计时脚本。",
    xiaoju   = "挑染短发的声乐生，私下偷偷写游戏歌。",
    laoma    = "驻场出差运维，嫌酒店无聊包夜刷传世。",
    tiezhu   = "自扛声卡的小主播，常顺手帮极速宣传。",
    kjie     = "写字楼财务总监，下班总窝V03听歌散心。",
    qinchuan = "精算出身的自由职业者，专攻梦幻五开。",
    dayong   = "退伍老兵作息极稳，撤离路线堪比教材。",
    alin     = "兼职电台女主播，最看重店主的人品口碑。",
    chenmo   = "自由插画师，交完甲方稿就来包厢回血。",
    sutang   = "白天是幼师，周末化身国服软辅带队冲分。",
}

-- 将全部 24 位网吧顾客同步进 Npcs.BUDDIES，确保任意人员都能正常「组队开黑」
local SPEC_SHORT_MAP = {
    gold = "《毒奶粉·搬砖记》",
    raid = "《八宝粥行动》",
    boost = "《农药峡谷》",
    companion = "《暖心连麦》",
    private = "《一刀999》",
    account = "《梦幻东游》",
    all = "全能搭子",
}
for _, rp in ipairs(Crew.ROSTER) do
    rp.story = rp.story or CREW_STORIES[rp.id] or rp.intro
    if not Npcs.BUDDIES[rp.id] then
        local spMap = (rp.specialty == "all")
            and { gold = true, raid = true, boost = true, companion = true, private = true, account = true }
            or { [rp.specialty] = true }
        local bPort = rp.portrait:gsub("^ui_hd/", "")
        Npcs.BUDDIES[rp.id] = {
            id = rp.id,
            name = rp.name,
            seatLabel = rp.seatLabel,
            role = rp.specialtyName,
            portrait = bPort,
            specialtyGames = spMap,
            specialtyShort = SPEC_SHORT_MAP[rp.specialty] or "双排搭子",
            squadBonus = (rp.specialty == "all") and 0.16 or 0.22,
            bigRedBonus = (rp.specialty == "raid") and 0.02 or 0,
        }
    end
end

Crew.CANDIDATES = Crew.ROSTER

Crew.CONTRACTS = {
    { id = "fair",  name = "五五分成", share = 0.50, fixedWage = nil, reqExtra = 0,  initLoyalty = 72, initMorale = 80, ratioTxt = "50%",   tag = "需好感+0",  desc = "50%分账 · 基础门槛" },
    { id = "skim",  name = "三五分成", share = 0.35, fixedWage = nil, reqExtra = 10, initLoyalty = 58, initMorale = 70, ratioTxt = "35%",   tag = "需好感+10", desc = "35%分成 · 需+10好感" },
    { id = "fixed", name = "一口价",   share = nil,  fixedWage = 28,  reqExtra = 5,  initLoyalty = 66, initMorale = 76, ratioTxt = "¥28",   tag = "需好感+5",  desc = "固定¥28/单 · 需+5好感" },
}

-- 9 类差异化订单池（接下后可在「我的订单」由自己亲打或转派小弟）
Crew.ORDER_TEMPLATES = {
    { id = "t_gold_abyss",  key = "gold",      title = "深渊全图代肝包天", basePay = 52, duration = 60, diff = 0.00, minRep = 0,  whale = false },
    { id = "t_raid_escort", key = "raid",      title = "八宝粥绝密护航单", basePay = 66, duration = 60, diff = 0.04, minRep = 0,  whale = false },
    { id = "t_boost_star",  key = "boost",     title = "农药星耀晋级加急", basePay = 58, duration = 60, diff = 0.02, minRep = 0,  whale = false },
    { id = "t_comp_voice",  key = "companion", title = "暖心包厢开麦伴游", basePay = 62, duration = 60, diff = 0.00, minRep = 12, whale = false },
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

local function syncMemberStats(m)
    if not m then return end
    local cand = findPerson(m.id)
    m.specScore = m.specScore or (cand and cand.specScore) or 80
    m.tech = m.tech or (cand and cand.tech) or math.floor(((m.baseWinRate or 0.80) - 0.56) / 0.36 * 100 + 0.5)
    m.quality = m.quality or (cand and cand.quality) or 78
    m.maxStamina = m.maxStamina or (cand and cand.maxStamina) or 100
    if m.stamina == nil then m.stamina = m.maxStamina end
    m.stamina = math.max(0, math.min(m.maxStamina, m.stamina))
end

function Crew.GetPersonStats(personOrId)
    local p = type(personOrId) == "table" and personOrId or findPerson(personOrId)
    if not p then
        return { specScore = 80, tech = 80, quality = 78, stamina = 100, maxStamina = 100 }
    end
    local maxSt = p.maxStamina or 100
    return {
        specScore = p.specScore or 80,
        tech = p.tech or 80,
        quality = p.quality or 78,
        stamina = math.max(0, math.min(maxSt, p.stamina ~= nil and p.stamina or maxSt)),
        maxStamina = maxSt,
    }
end

function Crew.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.crew = s.p1.crew or {
        rep = State.GetFame(s), members = {}, orderPool = {}, acceptedOrders = {},
        pendingPayouts = {}, visitors = {}, lastDailyVisitDay = 0,
        lastPostCycle = 0, lastNpcOrderCycle = 0, orderSeq = 0, treatBonus = {},
        unreadOrder = false,
    }
    local cr = s.p1.crew
    cr.rep = State.GetFame(s)
    cr.members = cr.members or {}
    cr.orderPool = {}
    cr.acceptedOrders = cr.acceptedOrders or {}
    cr.pendingPayouts = cr.pendingPayouts or {}
    cr.visitors = cr.visitors or {}
    cr.treatBonus = cr.treatBonus or {}
    cr.orderSeq = cr.orderSeq or 0
    cr.unreadOrder = (cr.unreadOrder == true)
    for _, m in ipairs(cr.members) do
        syncMemberStats(m)
    end
    return cr
end

function Crew.InitRoster(s, rng)
    local cr = Crew.Ensure(s)
    if not cr then return end
    for idx, p in ipairs(Crew.ROSTER) do
        if not cr.visitors[p.id] then
            local initPresent = (p.permanent == true) or (p.initPresent == true)
            cr.visitors[p.id] = {
                present = initPresent,
                trust = (p.id == "laoli" and 8) or (p.permanent and 3) or 0,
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
            trust = 0,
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
    if d > 0 then
        local cnt, fn = QQBus.CheckPatronFriendUnlocks(s, Crew, Npcs)
        if cnt > 0 then
            Audio.Play("wb_phone")
            State.Toast(string.format("企聊新好友申请：%s（亲密度达标）", fn or "网吧熟人"))
        end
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
            elseif vs.stayLeft == 1 then
                QQBus.PushPatron(s, p.id, p.name, "「事快收尾过两天换城市，有空常联系呀~」")
            end
        else
            vs.returnInDays = (vs.returnInDays or 2) - 1
            if vs.returnInDays <= 0 then
                vs.present = true
                vs.stayLeft = rng and rng:Int(4, 7) or 5
                State.AddLog(s, p.name .. " 又背着包回极速网吧包机了")
                QQBus.PushPatron(s, p.id, p.name, "「我又背外设回网吧啦！老位置等开黑~」")
            end
        end
    end
end

function Crew.GetMembers(s)
    local cr = Crew.Ensure(s)
    return (cr and cr.members) or {}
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

-- 网吧全员统一互动：聊天 / 请客饮料 / 开黑组队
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
            State.Toast("今天已和" .. p.name .. "聊过（每日限1次）")
            return false
        end
        vs.chattedDay = curDay
        Crew.AddCandidateTrust(s, p, 1)
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 3)
        Audio.Play("wb_click")
        State.AddDailyStat(s, "npcChats", 1)
        State.Toast(string.format("和%s聊近况：好感+1，心情+3", p.name))
        State.Bump(s)
        return true
    elseif action == "treat" then
        if (vs.treatedDay or 0) == curDay then
            State.Toast("今天已请过" .. p.name .. "（每日限1次），明天再来")
            return false
        end
        if (s.cash or 0) < 10 then
            State.Toast("请客买水请饮料需要 ¥10")
            return false
        end
        s.cash = s.cash - 10
        State.RecordExpense(s, 10, "social")
        vs.treatedDay = curDay
        Crew.AddCandidateTrust(s, p, 2)
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 4)
        Audio.Play("wb_eat")
        State.AddDailyStat(s, "npcTreats", 1)
        State.Toast(string.format("请%s喝可乐(-¥10)：好感+2（限1次）", p.name))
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

-- 招募小弟核心门槛：普通收小弟门槛相对较低；组建VIP包厢收菜工作室需铁杆好感≥82（最多 6 人）
function Crew.GetRecruitGate(s)
    local cr = Crew.Ensure(s)
    local n = cr and #(cr.members or {}) or 0
    if n == 0 then
        return { slot = 1, minRep = 20, trust = 48 }
    elseif n == 1 then
        return { slot = 2, minRep = 36, trust = 56 }
    elseif n == 2 then
        return { slot = 3, minRep = 52, trust = 66 }
    elseif n == 3 then
        return { slot = 4, minRep = 66, trust = 74 }
    elseif n == 4 then
        return { slot = 5, minRep = 78, trust = 82 }
    else
        return { slot = 6, minRep = 90, trust = 88 }
    end
end

function Crew.CalcContractWage(contractId, bossPay)
    local ct = findContract(contractId)
    if ct.fixedWage then
        return math.max(14, math.min(math.max(14, bossPay - 6), ct.fixedWage))
    end
    return math.max(12, math.floor((bossPay or 50) * (ct.share or 0.50) + 0.5))
end

-- 接单大厅与刷单工厂已取消：统一由企聊按名气与人脉限时派发，真实存在断单空窗
function Crew.RefreshOrders(s)
    local cr = Crew.Ensure(s)
    if cr then cr.orderPool = {} end
end

function Crew.OnNewCycle(s)
    local cr = Crew.Ensure(s)
    if cr then cr.orderPool = {} end
end

function Crew.PostAdForOrders(s)
    State.Toast("高价单由 企聊 派发，先涨熟练与名气")
    return false
end

function Crew.RequestNpcOrder(s)
    State.Toast("大老板单由企聊熟人按名气不定时私发")
    return false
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
        State.Toast("今天已请过" .. cand.name .. "（每日限1次），明天再来")
        return false
    end
    if (s.cash or 0) < 12 then
        State.Toast("请喝冰能量饮需要 ¥12")
        return false
    end
    s.cash = s.cash - 12
    State.RecordExpense(s, 12, "social")
    vs.treatedDay = s.day or 1
    cr.treatBonus[candId] = math.min(6, (cr.treatBonus[candId] or 0) + 2)
    Crew.AddCandidateTrust(s, cand, 2)
    Audio.Play("wb_eat")
    State.AddDailyStat(s, "npcTreats", 1)
    State.Toast(string.format("请%s喝能量饮(-¥12)：好感+2（限1次）", cand.name))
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
    local rep = State.GetFame(s)
    local trust = Crew.GetCandidateTrust(s, cand)
    local needTrust = math.min(100, (gate.trust or 60) + (ct.reqExtra or 0))
    local missRep = rep < gate.minRep
    local missTrust = trust < needTrust
    if missRep and missTrust then
        return false, string.format("需名气%d·好感%d", gate.minRep, needTrust)
    elseif missRep then
        return false, string.format("需名气%d", gate.minRep)
    elseif missTrust then
        return false, string.format("需好感%d", needTrust)
    end
    return true, nil
end

function Crew.Recruit(s, candId, contractId, rng)
    local cr = Crew.Ensure(s)
    local cand = findPerson(candId)
    local ct = findContract(contractId)
    if not cr or not cand or not ct then return false, "目标无效" end
    if #cr.members >= (Crew.MAX_MEMBERS or 6) then
        State.Toast("核心班底最多招募 " .. tostring(Crew.MAX_MEMBERS or 6) .. " 位兄弟")
        return false, "小队已满"
    end
    local ok, reason = Crew.CanNegotiate(s, candId, contractId)
    if not ok then
        local gate = Crew.GetRecruitGate(s)
        local rep = math.floor(State.GetFame(s) or 0)
        local trust = math.floor(Crew.GetCandidateTrust(s, cand) or 0)
        local needTrust = math.min(100, (gate.trust or 60) + (ct.reqExtra or 0))
        local dRep = math.max(0, (gate.minRep or 20) - rep)
        local dTrust = math.max(0, needTrust - trust)
        if dRep > 0 and dTrust > 0 then
            State.Toast(string.format("还差名气%d、好感%d（需名气%d·好感%d）", dRep, dTrust, gate.minRep, needTrust))
        elseif dRep > 0 then
            State.Toast(string.format("还差名气%d（需%d），多打单比赛涨名气", dRep, gate.minRep))
        elseif dTrust > 0 then
            State.Toast(string.format("还差好感%d（需%d），聊聊请客涨好感", dTrust, needTrust))
        else
            State.Toast(string.format("尚不能签%s：%s", cand.name, reason or "条件不足"))
        end
        return false, reason
    end
    cr.treatBonus[candId] = 0
    local vs = Crew.GetVisitorState(s, candId)
    if vs then
        vs.present = true
        vs.stayLeft = 999
    end
    local st = Crew.GetPersonStats(cand)
    local m = {
        id = cand.id,
        name = cand.name,
        seatLabel = cand.seatLabel,
        portrait = cand.portrait,
        specialty = cand.specialty,
        specialtyName = cand.specialtyName,
        baseWinRate = cand.baseWinRate,
        speedMul = cand.speedMul,
        specScore = st.specScore,
        tech = st.tech,
        quality = st.quality,
        stamina = st.maxStamina,
        maxStamina = st.maxStamina,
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

-- 从企聊抢单（需交押金、成退败赔），抢入「我的订单」由自己亲打或转派小弟
function Crew.ClaimQQOrder(s, offerUid)
    local cr = Crew.Ensure(s)
    if not s or not s.p1 or not cr then return false, "状态异常" end
    if #(cr.acceptedOrders or {}) >= 3 then
        State.Toast("手头最多同时背 3 张订单，先交付再抢新单！")
        return false, "订单已满"
    end
    local bd = s.p1.boostDispatch
    local offers = (bd and bd.offers) or {}
    if #offers == 0 and bd and bd.active then
        offers = { bd.active }
        bd.offers = offers
    end
    local oIdx, ord = nil, nil
    if offerUid ~= nil then
        for i, item in ipairs(offers) do
            if item.uid == offerUid then oIdx = i; ord = item; break end
        end
    else
        oIdx = 1
        ord = offers[1]
    end
    if not ord then
        State.Toast("这张企聊派单已被同行抢走或已过期")
        return false, "订单已失效"
    end
    local dep = math.max(0, math.floor(ord.deposit or 0))
    if (s.cash or 0) < dep then
        State.Toast(string.format("抢【%s】需要押金 ¥%d，现金不足！", ord.title or "急单", dep))
        return false, "押金不足"
    end
    if dep > 0 then
        s.cash = s.cash - dep
        -- 押金在途属于暂扣担保金，不计入当日支出（完单退还，翻车/超时没收时再计入支出）
    end
    if bd and bd.offers and oIdx then
        table.remove(bd.offers, oIdx)
    end
    if bd then
        bd.active = bd.offers and bd.offers[1] or nil
        local absNow = (s.day or 1) * 1440 + (s.minute or 0)
        if (bd.nextSpawnAt or 0) <= absNow then
            bd.nextSpawnAt = absNow + 140
        end
    end
    local sid = ord.senderId or "feijie"
    if s.npcs and s.npcs[sid] then
        local still = false
        for _, rem in ipairs((bd and bd.offers) or {}) do
            if (rem.senderId or "feijie") == sid then still = true; break end
        end
        if not still then s.npcs[sid].unread = false end
    end
    if s.p1.phoneLogs then
        s.p1.phoneLogs[sid] = s.p1.phoneLogs[sid] or {}
        local list = s.p1.phoneLogs[sid]
        list[#list + 1] = { from = "me", text = string.format("已付押金¥%d抢下【%s】，马上去打！", dep, ord.title) }
        while #list > 10 do table.remove(list, 1) end
    end
    OrderGroup.OnOrderClaimedByPlayer(s, ord)

    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    local gk = ord.gameKey or "boost"
    local gCfg = Games.Get(gk)
    cr.orderSeq = (cr.orderSeq or 0) + 1
    local dur = ord.duration or ((ord.slices or 2) * 30)
    local acceptedOrd = {
        uid = cr.orderSeq,
        qqOfferUid = ord.uid,
        gameKey = gk,
        gameShort = ord.gameShort or (gCfg and gCfg.short) or gk,
        title = ord.title,
        tier = ord.tier or "normal",
        tierTag = ord.tierTag or "企聊急单",
        senderId = sid,
        senderName = ord.senderName or "飞姐·代练发单群",
        sourceTag = string.format("企聊·%s", ord.gameShort or (gCfg and gCfg.short) or gk),
        deposit = dep,
        bossPay = ord.reward or ord.bossPay or 68,
        duration = dur,
        baseWinRate = ord.baseWinRate or 0.82,
        diff = (ord.tier == "gamble") and 0.08 or ((ord.tier == "whale") and 0.04 or 0),
        status = "waiting",
        runner = nil,
        elapsed = 0,
        acceptedAt = absMin,
        deadlineMin = absMin + math.max(180, dur * 3),
    }
    cr.acceptedOrders[#cr.acceptedOrders + 1] = acceptedOrd
    cr.unreadOrder = true
    Audio.Play("wb_click")
    State.Toast(string.format("已交押¥%d抢下【%s】！可在「订单」亲打或派小弟", dep, acceptedOrd.title))
    State.Bump(s)
    return true, acceptedOrd
end

function Crew.AcceptOrder(s, orderUid)
    return Crew.ClaimQQOrder(s, orderUid)
end

local function canStart(s, ord)
    if s.phase ~= 1 or ord.status == "reserved" then return false end
    if ord.seriesDay and s.day * 1440 + s.minute > ord.deadlineMin then return false end
    return true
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
        State.Toast("订单不存在或已超时取消，请先去企聊抢单")
        return false, "订单无效"
    end
    if not canStart(s, ord) then return false, "不在开工时段" end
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
    local hasOpen = false
    if ord.gameKey == "boost" then
        for _, w in ipairs(s.p1.windows or {}) do
            if w.managedByCrewOrder == ord.uid then hasOpen = true; break end
        end
    else
        hasOpen = (Work.CountWindows(s, ord.gameKey) > 0)
    end
    if not hasOpen then
        local okOpen, reason = Work.OpenWindow(s, ord.gameKey, {
            bypassBoostCheck = true,
            managedByCrewOrder = ord.uid,
            orderTitle = ord.title,
            deposit = ord.deposit or 0,
            bossPay = ord.bossPay,
            tier = ord.tier,
            baseWinRate = ord.baseWinRate,
            duration = ord.duration,
        })
        if not okOpen then return false, reason end
    end
    ord.status = "running"
    ord.runner = "self"
    ord.elapsed = 0
    Audio.Play("wb_click")
    State.Toast(string.format("亲自开打【%s】：成单退押+¥%d！", ord.title, ord.bossPay))
    State.Bump(s)
    return true, ord
end

function Crew.DispatchStats(s, m, ao)
    local match = m.specialty == "all" or m.specialty == ao.gameKey
    local spec = m.specScore or 80
    local tired = (m.stamina or 100) < 35
    local training = math.min(5, (m.practice or {})[ao.gameKey] or 0)
    local speed = (m.speedMul or 1) * (match and (1 + (spec - 70) * 0.004) or 0.96)
        * (tired and 0.78 or 1) * Skills.CrewSpeedMul(s) * (1 + training * 0.02)
    local tech = 0.56 + (m.tech or 80) * 0.0036
    local specBonus = match and ((spec - 70) * 0.0025 + (spec >= 85 and 0.03 or 0)) or -0.04
    local chance = (tech + (ao.baseWinRate or m.baseWinRate or 0.80)) * 0.5 + specBonus
        + ((m.morale or 70) - 65) * 0.002 - (tired and 0.10 or 0) + (ao.careBonus or 0)
        + (ao.bonusWin or m.bonusWin or 0) + Skills.CrewWinBonus(s) - (ao.diff or 0)
        + training * 0.012 + (ao.preferred == m.id and 0.06 or 0)
    return speed, math.max(0.40, math.min(0.97, chance)), training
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
    if not canStart(s, ord) then return false, "不在开工时段" end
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
        tier = ord.tier or "normal",
        isPrivateBoss = ord.isPrivateBoss == true,
        privateBossId = ord.privateBossId,
        preferred = ord.preferred,
        deposit = ord.deposit or 0,
        bossPay = ord.bossPay,
        contractWage = wage,
        duration = ord.duration or 60,
        baseWinRate = ord.baseWinRate or 0.80,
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
    return Crew.AssignAcceptedOrder(s, memberId, orderUid)
end

function Crew.CareMember(s, memberId)
    local m = Crew.GetMember(s, memberId)
    if not m then
        State.Toast("未找到该签约打手")
        return false
    end
    syncMemberStats(m)
    if (s.cash or 0) < 8 then
        State.Toast("送火腿泡面加餐需要 ¥8")
        return false
    end
    s.cash = s.cash - 8
    State.RecordExpense(s, 8, "food")
    m.stamina = math.min(m.maxStamina or 100, (m.stamina or 70) + 35)
    m.morale = math.min(100, (m.morale or 70) + 12)
    Audio.Play("wb_eat")
    if m.activeOrder then
        m.activeOrder.careBonus = math.min(0.14, (m.activeOrder.careBonus or 0) + 0.08)
        State.Toast(string.format("给%s送去热泡面！体力+35 · 士气+12 · 当前单胜率+8%%", m.name))
    else
        State.Toast(string.format("请%s吃桶热泡面！体力恢复至%d · 士气+12", m.name, math.floor(m.stamina + 0.5)))
    end
    State.Bump(s)
    return true
end

local function removeAcceptedByUid(cr, uid)
    for i, o in ipairs(cr.acceptedOrders or {}) do
        if o.uid == uid then
            return table.remove(cr.acceptedOrders, i)
        end
    end
end

local function cleanupRemovedMember(s, cr, m)
    if not m then return end
    if m.activeOrder and cr and cr.acceptedOrders then
        for _, acc in ipairs(cr.acceptedOrders) do
            if acc.uid == m.activeOrder.uid then
                acc.status = "waiting"
                acc.runner = nil
                break
            end
        end
        m.activeOrder = nil
    end
    local st = s and s.studio
    if st and st.assignedIds and m.id then
        for si = #st.assignedIds, 1, -1 do
            if st.assignedIds[si] == m.id then
                table.remove(st.assignedIds, si)
            end
        end
    end
end

function Crew.TickMinute(s, rng)
    local cr = Crew.Ensure(s)
    if not cr then return end
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    local Work = require("phase1/Work")

    -- Reservations keep their slot while asleep. The deadline is for starting, not finishing.
    for i = #cr.acceptedOrders, 1, -1 do
        local o = cr.acceptedOrders[i]
        if o.seriesDay and o.status ~= "running" then
            if absMin > o.deadlineMin then
                table.remove(cr.acceptedOrders, i)
                PrivateBoss.OnOrderResolved(s, o, false, rng)
                PrivateBoss.ResolveSeries(s, o, false)
                State.Toast("错过开工，长约终止")
                State.Bump(s)
            elseif o.status == "reserved" and absMin >= o.opensAt then
                o.status, cr.unreadOrder = "waiting", true
                State.Toast("三日约可以开工了")
                State.Bump(s)
            end
        end
    end
    -- 1) 推进「亲自接打」的订单（必须玩家电脑开着对应游戏窗口且非睡眠状态）
    if s.p1 and not s.p1.sleeping then
        local wins = s.p1.windows or {}
        for i = #cr.acceptedOrders, 1, -1 do
            local ao = cr.acceptedOrders[i]
            if ao.status == "running" and ao.runner == "self" then
                local hasGame = false
                for _, w in ipairs(wins) do
                    if ao.gameKey == "boost" then
                        if w.managedByCrewOrder == ao.uid then hasGame = true; break end
                    elseif w.key == ao.gameKey then
                        hasGame = true; break
                    end
                end
                if not hasGame then
                    ao.status = "waiting"
                    ao.runner = nil
                    State.Bump(s)
                else
                    ao.elapsed = (ao.elapsed or 0) + 1
                    if ao.elapsed >= (ao.duration or 60) then
                        table.remove(cr.acceptedOrders, i)
                        if ao.gameKey == "boost" then
                            for wi = #(s.p1.windows or {}), 1, -1 do
                                if s.p1.windows[wi].managedByCrewOrder == ao.uid then
                                    table.remove(s.p1.windows, wi)
                                end
                            end
                            Work.SyncLegacyActivity(s)
                        end
                        local bId = s.p1.activeBuddy
                        local bSpec = (bId and Npcs.BUDDIES[bId] and Npcs.BUDDIES[bId].specialtyGames) or nil
                        local buddyMatched = ((s.p1.buddySlicesLeft or 0) > 0) and (bSpec ~= nil) and (bSpec[ao.gameKey] == true)
                        local winRate = Work.CalcOrderWinRate(s, ao, buddyMatched)
                        local winPct = math.floor(winRate * 100 + 0.5)
                        local won = winRate >= 1 or (not rng) or (rng:Next() < winRate)
                        local dep = math.max(0, ao.deposit or 0)
                        if won then
                            local pay = math.floor((ao.bossPay or 50) * Skills.BoostPayMul(s) + 0.5)
                            local total = dep + pay
                            s.cash = (s.cash or 0) + total
                            s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + pay
                            State.RecordIncome(s, pay, "boost")
                            local fGain = (ao.tier == "gamble") and 5 or ((ao.tier == "whale") and 4 or 3)
                            State.AddFame(s, fGain)
                            Skills.AddStat(s, "ordersSelfDone", 1)
                            if ao.isPrivateBoss and PrivateBoss.OnOrderResolved then
                                PrivateBoss.OnOrderResolved(s, ao, true, rng)
                            end
                            State.runtime.pendingOrderResult = {
                                kind = "boost",
                                win = true,
                                tier = ao.tier or "normal",
                                title = ao.title,
                                deposit = dep,
                                reward = pay,
                                totalReturned = total,
                                winPct = winPct,
                                note = dep > 0 and "押金已全额退还，全款佣金已到账" or "全款佣金已到账",
                            }
                            Audio.Play("wb_bigdrop")
                            State.Float(string.format("+¥%d 名气+%d", total, fGain), "gold")
                            State.Toast(string.format("亲自交付【%s】退押¥%d+佣¥%d · 名气+%d！", ao.title, dep, pay, fGain))
                            State.AddLog(s, string.format("亲自完成企聊单【%s】退押¥%d 赚¥%d", ao.title, dep, pay))
                            if not ao.isPrivateBoss then
                                local sender = ao.senderId or "feijie"
                                QQBus.PushNpc(s, sender, string.format("「【%s】拿下！¥%d+退押¥%d 已转，口碑涨了！」", ao.title, pay, dep))
                            end
                        else
                            if dep > 0 then
                                State.RecordExpense(s, dep, "invest")
                            end
                            local fDrop = (ao.tier == "gamble") and -5 or -3
                            State.AddFame(s, fDrop)
                            if ao.isPrivateBoss and PrivateBoss.OnOrderResolved then
                                PrivateBoss.OnOrderResolved(s, ao, false, rng)
                            end
                            State.runtime.pendingOrderResult = {
                                kind = "boost",
                                win = false,
                                tier = ao.tier or "normal",
                                title = ao.title,
                                deposit = dep,
                                reward = 0,
                                totalReturned = 0,
                                winPct = winPct,
                                note = dep > 0 and "冲单未达标，所交押金已赔付不退" or "冲单未达标，老板撤单并扣减名气",
                            }
                            Audio.Play("wb_alert")
                            State.Float("赔押 -¥" .. dep, "red")
                            State.Toast(string.format("【%s】冲单翻车，押金¥%d 已赔付！", ao.title, dep))
                            State.AddLog(s, string.format("企聊单【%s】冲单失败，损失押金¥%d", ao.title, dep))
                            if not ao.isPrivateBoss then
                                local sender = ao.senderId or "feijie"
                                QQBus.PushNpc(s, sender, string.format("「【%s】验单没过，扣押 ¥%d，下把稳住别上头！」", ao.title, dep))
                            end
                        end
                        if ao.seriesDay then
                            local result = State.runtime.pendingOrderResult
                            result.seriesDay = ao.seriesDay
                            result.seriesBonus = PrivateBoss.ResolveSeries(s, ao, won, "self") or 0
                            result.totalReturned = result.totalReturned + result.seriesBonus
                            result.note = not won and "长约中止，已结佣金保留"
                                or (result.seriesDay == 3 and "三单完成，尾款已到账" or "已留好下一单")
                        end
                        State.Bump(s)
                    end
                end
            elseif ao.status == "waiting" and ao.deadlineMin and absMin > ao.deadlineMin then
                table.remove(cr.acceptedOrders, i)
                State.AddFame(s, -4)
                if ao.isPrivateBoss and PrivateBoss.OnOrderResolved then
                    PrivateBoss.OnOrderResolved(s, ao, false, rng)
                end
                local dep = math.max(0, ao.deposit or 0)
                if dep > 0 then
                    State.RecordExpense(s, dep, "invest")
                end
                if not ao.isPrivateBoss then
                    local sender = ao.senderId or "feijie"
                    QQBus.PushNpc(s, sender, string.format("「【%s】超时撤单扣押 ¥%d，接了尽快开打！」", ao.title, dep))
                end
                Audio.Play("wb_alert")
                State.Toast(string.format("订单【%s】超时未打，老板撤单并没收押金¥%d（名气-4）", ao.title, dep))
                State.Bump(s)
            end
        end
    end

    -- 2) 推进小弟代打订单 & 空闲恢复体力
    for _, m in ipairs(cr.members) do
        syncMemberStats(m)
        local ao = m.activeOrder
        if ao then
            local curStamina = m.stamina or 100
            local step, winChance, training = Crew.DispatchStats(s, m, ao)
            ao.elapsed = (ao.elapsed or 0) + step
            for _, acc in ipairs(cr.acceptedOrders or {}) do
                if acc.uid == ao.uid then acc.elapsed = ao.elapsed; break end
            end
            if ao.elapsed >= (ao.duration or 60) then
                local dur = ao.duration or 60
                local stCost = (dur >= 110 and 28) or (dur >= 80 and 22) or 16
                local won = (not rng) or (rng:Next() < winChance)
                local accepted = removeAcceptedByUid(cr, ao.uid)
                m.activeOrder = nil
                m.stamina = math.max(0, curStamina - stCost)
                m.morale = math.max(25, (m.morale or 70) - 8)
                cr.orderSeq = (cr.orderSeq or 0) + 1
                local dep = math.max(0, ao.deposit or 0)
                if won then
                    local total = dep + (ao.bossPay or 50)
                    local payAmt = math.max(0, ao.bossPay or 50)
                    local fameGain = ((m.quality or 78) >= 82) and 3 or 2
                    s.cash = (s.cash or 0) + total
                    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + payAmt
                    State.RecordIncome(s, payAmt, "boost", string.format("+¥%d 佣金入账!", payAmt))
                    State.AddFame(s, fameGain)
                    m.doneCount = (m.doneCount or 0) + 1
                    if training < 5 and ao.gameKey then
                        m.practice = m.practice or {}
                        m.practice[ao.gameKey] = training + 1
                        State.AddLog(s, string.format("%s · %s熟练 %d/5", m.name, (accepted and accepted.gameShort) or "接单", training + 1))
                    end
                    Skills.AddStat(s, "ordersCrewDone", 1)
                    if ao.isPrivateBoss and PrivateBoss.OnOrderResolved then
                        PrivateBoss.OnOrderResolved(s, ao, true, rng)
                    end
                    cr.pendingPayouts[#cr.pendingPayouts + 1] = {
                        uid = cr.orderSeq,
                        win = true,
                        memberId = m.id,
                        memberName = m.name,
                        portrait = m.portrait,
                        orderTitle = ao.title,
                        deposit = dep,
                        bossPay = ao.bossPay,
                        contractWage = ao.contractWage,
                        contractName = m.contractName,
                        createdAbsMin = absMin,
                    }
                    QQBus.PushCrew(s, m.id, m.name, string.format("「《%s》完工！退押¥%d+全款¥%d已入账，工钱 ¥%d 求企聊结下~」", ao.title, dep, ao.bossPay, ao.contractWage or 0), {
                        toastShort = "打完【" .. ao.title .. "】，等你结薪 ¥" .. tostring(ao.contractWage or 0),
                        sound = true,
                    })
                    Audio.Play("wb_cash")
                    State.AddLog(s, string.format("小弟%s完成【%s】，退押¥%d+全款¥%d（待发薪）", m.name, ao.title, dep, ao.bossPay))
                else
                    if dep > 0 then
                        State.RecordExpense(s, dep, "invest")
                    end
                    local lossAmt = math.max(15, math.floor((ao.bossPay or 50) * 0.35 + 0.5))
                    State.AddFame(s, -2)
                    if ao.isPrivateBoss and PrivateBoss.OnOrderResolved then
                        PrivateBoss.OnOrderResolved(s, ao, false, rng)
                    end
                    cr.pendingPayouts[#cr.pendingPayouts + 1] = {
                        uid = cr.orderSeq,
                        win = false,
                        memberId = m.id,
                        memberName = m.name,
                        portrait = m.portrait,
                        orderTitle = ao.title,
                        deposit = dep,
                        bossPay = ao.bossPay,
                        lossAmt = lossAmt,
                        contractWage = ao.contractWage,
                        createdAbsMin = absMin,
                    }
                    QQBus.PushCrew(s, m.id, m.name, string.format("「抱歉…《%s》翻车没收押金 ¥%d，怎么处置？」", ao.title, dep), {
                        toastShort = "【" .. ao.title .. "】翻车，等你企聊复盘",
                        sound = true,
                    })
                    Audio.Play("wb_alert")
                    State.AddLog(s, string.format("小弟%s【%s】冲单翻车，押金¥%d没收待处理", m.name, ao.title, dep))
                end
                PrivateBoss.ResolveSeries(s, accepted, won, m.id)
                State.Bump(s)
            end
        elseif not m.strike then
            m.stamina = math.min(m.maxStamina or 100, (m.stamina or 100) + 0.10)
        end

        -- 定期 企聊 催薪 / 挂账提醒（180 分钟冷却，避免刷屏）
        if (absMin - (m.lastQqNagMin or 0)) >= 180 then
            local pendPo = nil
            for _, poItem in ipairs(cr.pendingPayouts or {}) do
                if poItem.memberId == m.id and poItem.createdAbsMin and (absMin - poItem.createdAbsMin) >= 45 then
                    pendPo = poItem; break
                end
            end
            if pendPo then
                m.lastQqNagMin = absMin
                QQBus.PushCrew(s, m.id, m.name, pendPo.win
                    and string.format("「《%s》¥%d 工钱还没结，点聊天发薪~」", pendPo.orderTitle or "代练单", pendPo.contractWage or 0)
                    or string.format("「《%s》翻车复盘还没定，企聊回我一句。」", pendPo.orderTitle or "代练单"))
            elseif (m.owedWage or 0) > 0 then
                m.lastQqNagMin = absMin
                QQBus.PushCrew(s, m.id, m.name, m.strike
                    and string.format("「欠薪累计 ¥%d 垫不起网费停工，补清立马上机！」", math.floor(m.owedWage))
                    or string.format("「之前挂账 ¥%d 宽裕了记得给我补一下~」", math.floor(m.owedWage)))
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
            State.AddFame(s, 2)
            Crew.AddCandidateTrust(s, cand, 4)
            Audio.Play("wb_cash")
            State.Toast(string.format("实发¥%d，%s干劲十足！", wage, po.memberName))
            QQBus.PushCrew(s, po.memberId, po.memberName, string.format("「¥%d 收到啦老板！下把继续帮你稳稳冲单！」", wage), { silentUnread = true })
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
            State.AddFame(s, 4)
            Crew.AddCandidateTrust(s, cand, 8)
            Audio.Play("wb_bigdrop")
            State.Toast(string.format("多发¥10红包！%s下把胜率+12%%", po.memberName))
            QQBus.PushCrew(s, po.memberId, po.memberName, string.format("「谢¥10红包共¥%d！下把状态拉满打出来！」", pay), { silentUnread = true })
        elseif choiceId == "skim" then
            local pay = math.max(6, math.floor(wage * 0.5))
            if (s.cash or 0) < pay then
                State.Toast("现金不够发 ¥" .. pay)
                return false
            end
            s.cash = s.cash - pay
            State.RecordExpense(s, pay, "other")
            local kept = wage - pay
            State.AddFame(s, -4)
            Crew.AddCandidateTrust(s, cand, -14)
            Audio.Play("wb_alert")
            if m then
                local qBuf = math.floor(((m.quality or 78) - 65) / 8)
                local drop = math.max(14, 26 - math.max(0, qBuf))
                m.loyalty = math.max(0, (m.loyalty or 65) - drop)
                m.morale = math.max(15, (m.morale or 70) - 24)
                m.totalPaid = (m.totalPaid or 0) + pay
                if m.loyalty <= 22 and mIdx then
                    cleanupRemovedMember(s, cr, m)
                    table.remove(cr.members, mIdx)
                    State.Toast(string.format("克扣太狠多拿¥%d，%s摔耳机辞职走了！", kept, po.memberName))
                    State.AddLog(s, po.memberName .. "因被克扣工资愤怒退队")
                else
                    State.Toast(string.format("黑心克扣省下¥%d！%s脸色铁青（忠-%d）", kept, po.memberName, drop))
                    QQBus.PushCrew(s, po.memberId, po.memberName, string.format("「说好 ¥%d 结果只转我 ¥%d……老板这账算得也太狠了吧。」", wage, pay))
                end
            end
        elseif choiceId == "owe" then
            State.AddFame(s, -2)
            Audio.Play("wb_alert")
            if m then
                local qBuf = math.floor(((m.quality or 78) - 65) / 10)
                local drop = math.max(8, 14 - math.max(0, qBuf))
                m.owedWage = (m.owedWage or 0) + wage
                m.owedCount = (m.owedCount or 0) + 1
                m.loyalty = math.max(0, (m.loyalty or 65) - drop)
                m.morale = math.max(15, (m.morale or 70) - 18)
                if m.owedCount >= 2 then
                    m.strike = true
                    State.Toast(string.format("连续欠薪 ¥%d！%s坐地罢工停单！", m.owedWage, po.memberName))
                    QQBus.PushCrew(s, po.memberId, po.memberName, string.format("「又欠薪！累计欠我 ¥%d 了，先补清工钱我再上机！」", math.floor(m.owedWage)))
                else
                    State.Toast(string.format("先欠着¥%d画大饼，%s勉强同意先记账", wage, po.memberName))
                    QQBus.PushCrew(s, po.memberId, po.memberName, string.format("「¥%d先记账，周转开了记得早点结清。」", wage))
                end
            end
        end
    else
        local loss = po.lossAmt or 20
        if choiceId == "cover" then
            if (s.cash or 0) < loss then
                State.Toast(string.format("手头现金不足 ¥%d，无法全额兜底赔付！", loss))
                return false
            end
            s.cash = (s.cash or 0) - loss
            State.RecordExpense(s, loss, "other")
            State.AddFame(s, 3)
            if m then
                m.loyalty = math.min(100, (m.loyalty or 65) + 12)
                m.morale = math.min(100, (m.morale or 70) + 14)
            end
            Audio.Play("wb_click")
            State.Toast(string.format("自己兜底赔老板¥%d，保住名气与兄弟心", loss))
            QQBus.PushCrew(s, po.memberId, po.memberName, "「谢谢老板扛了这把！这份情记着，下把打回双倍！」", { silentUnread = true })
        elseif choiceId == "deduct" then
            local half = math.floor(loss * 0.4)
            if (s.cash or 0) < half then
                State.Toast(string.format("手头现金不足 ¥%d，无法支付共担赔偿！", half))
                return false
            end
            State.AddFame(s, -2)
            s.cash = (s.cash or 0) - half
            State.RecordExpense(s, half, "other")
            if m then
                m.loyalty = math.max(0, (m.loyalty or 65) - 16)
                m.morale = math.max(15, (m.morale or 70) - 20)
            end
            Audio.Play("wb_alert")
            State.Toast(string.format("扣小弟赔偿共担，个人掏¥%d", half))
            QQBus.PushCrew(s, po.memberId, po.memberName, "「认罚…这次共担亏损，下把一定专注打回来。」")
        elseif choiceId == "fire" then
            State.AddFame(s, -5)
            if mIdx then
                cleanupRemovedMember(s, cr, m)
                table.remove(cr.members, mIdx)
            end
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
    QQBus.PushCrew(s, m.id, m.name, string.format("「欠薪 ¥%d 全部收到！这就戴上耳机开机继续干单！」", owed), { silentUnread = true })
    State.Bump(s)
    return true
end

function Crew.MarkOrdersRead(s)
    local cr = s and s.p1 and s.p1.crew
    if cr and cr.unreadOrder then
        cr.unreadOrder = false
        State.Bump(s)
        return true
    end
    return false
end

function Crew.HasOrderAlert(s)
    local cr = s and s.p1 and s.p1.crew
    return cr ~= nil and cr.unreadOrder == true
end

return Crew
