-- ============================================================================
-- EsportsApp: 一阶段手机【电竞赛事 APP】逻辑层
--   * 4 大主游轮回杯赛：毒奶粉 / 农药峡谷 / 八宝粥 / 一刀999
--   * 每 3 天一届（cycleIndex），支持 8 强 -> 半决赛 -> 决赛完整单败淘汰赛制
--   * 报名后 60 分钟准点开赛，TickMinute 自动转 ready 并推送右下角参赛提醒
--   * 胜负公式完全后台计算（70% 实力 + 30% 随机手感 Roll），前端绝不印刷公式文本
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")
local Skills = require("phase1/Skills")

local EsportsApp = {}

EsportsApp.CYCLE_DAYS = 3
EsportsApp.WAIT_BEFORE_START_MIN = 60 -- 报名后等待 60 游戏分钟开赛
EsportsApp.ROUND_EN_COST = { [1] = 12, [2] = 14, [3] = 16 }
EsportsApp.ROUND_WIN_FAME = { [1] = 2, [2] = 3 }

EsportsApp.GAME_BATTLE_META = {
    gold = {
        bg = "Textures/ui_hd/pc/scene_gold.png",
        genreTag = "横版连招竞速",
        themeCol = { 250, 196, 76 },
        openLines = { "开局抢先手浮空，双方连招对拼", "进图清怪抢节奏，伤害节节攀升" },
        leadLines = { "连段衔接丝滑，打得对手频频交闪", "破防反打一波带走节奏，我方占优" },
        trailLines = { "对手霸体强压起身，我方血线吃紧", "技能进入冷却空窗，局面暂时受制" },
        winComeback = { "抓准破绽极限浮空翻盘！", "残血觉醒反手一脚终结对手！" },
        winSolid = { "满分连招一气呵成，稳稳拿下！", "伤害碾压秒杀领主，强势晋级！" },
        loseClose = { "只差半管血量收尾，遗憾惜败", "最后对拼被霸体抢先，差了一步" },
        loseHard = { "连招伤害明显不足，被全程压制", "手速跟不上对方节奏，遗憾出局" },
    },
    boost = {
        bg = "Textures/ui_hd/pc/scene_boost.png",
        genreTag = "峡谷5v5团战",
        themeCol = { 78, 206, 250 },
        openLines = { "河道抢视野爆团，双方技能全交", "边路对线细节拉满，经济紧咬" },
        leadLines = { "中路抓单成功，趁势控下远古资源", "团战完美进场切双核，建立胜势" },
        trailLines = { "野区被反蹲减员，防御塔接连告破", "高地团战走位失误，我方被迫守家" },
        winComeback = { "抢龙成功三连决胜，奇迹翻盘！", "绝境偷家拆掉水晶，逆天改命！" },
        winSolid = { "经济雪球滚到底，轻松推平基地！", "全图联动压制，毫无悬念获胜！" },
        loseClose = { "大龙团差一丝伤害，被对手抢走", "高地最后换家慢了半秒，惜败" },
        loseHard = { "对线期被滚起雪球，无力阻挡", "团队支援意识差距，败下阵来" },
    },
    raid = {
        bg = "Textures/ui_hd/pc/scene_raid.png",
        genreTag = "摸金撤离对抗",
        themeCol = { 92, 232, 168 },
        openLines = { "空投点遭遇交火，抢占掩体架枪", "高价值保险箱开启，双方正面卡点" },
        leadLines = { "听声辨位闪身爆头，占领撤离点", "道具封路反清得手，掌控交战区" },
        trailLines = { "被对手绕后偷袭，护甲瞬间见底", "物资点被交叉火力封锁，难找破局" },
        winComeback = { "丝血破阵反杀三人，成功携金撤离！", "残弹极限拉栓一枪毙命，翻盘！" },
        winSolid = { "精准架点零伤清场，满载而归！", "战术执行滴水不漏，碾压清图！" },
        loseClose = { "撤离点前最后对枪慢了半拍", "对射一枪之差倒在撤离掩体里" },
        loseHard = { "枪法压制力不足，正面难以抗衡", "搜刮路线被摸透，早早遭淘汰" },
    },
    private = {
        bg = "Textures/ui_hd/pc/scene_private.png",
        genreTag = "沙城极速攻防",
        themeCol = { 248, 128, 86 },
        openLines = { "沙城皇宫门前混战，刀光剑影对砍", "野蛮冲撞卡位争旗，战况胶着" },
        leadLines = { "烈火暴击连触发，把对手逼出皇宫", "走位拉扯卡住补给线，胜券在握" },
        trailLines = { "被对方连环控杀，复活点陷入被动", "防御吃紧血瓶见底，局面危险" },
        winComeback = { "顶住集火反手暴击清屏，翻盘夺旗！", "最后一秒强砍夺旗，绝杀逆转！" },
        winSolid = { "战力全面压制，一刀清场拿旗！", "节奏碾压横扫沙城，稳稳晋级！" },
        loseClose = { "夺旗读条差半秒被打断，遗憾败北", "血量见底拼刀败阵，仅差一线" },
        loseHard = { "面板战力差距过大，攻势难破防", "被持续集火压制节奏，提前落败" },
    },
}

function EsportsApp.GetRoundEnergyCost(round)
    return EsportsApp.ROUND_EN_COST[round or 1] or 12
end

EsportsApp.CUPS = {
    {
        id = "gold",
        name = "毒奶粉",
        cupName = "网吧争霸赛",
        icon = "Textures/ui_hd/icons/cover_gold.png",
        entryFee = 50,
        prize1 = 1200,
        prize2 = 500,
        prize4 = 200,
        fame1 = 10,
        fame2 = 5,
        fame4 = 2,
    },
    {
        id = "boost",
        name = "农药峡谷",
        cupName = "王者巅峰杯",
        icon = "Textures/ui_hd/icons/cover_boost.png",
        entryFee = 60,
        prize1 = 1400,
        prize2 = 600,
        prize4 = 240,
        fame1 = 12,
        fame2 = 6,
        fame4 = 3,
    },
    {
        id = "raid",
        name = "八宝粥",
        cupName = "摸金特勤杯",
        icon = "Textures/ui_hd/icons/cover_raid.png",
        entryFee = 55,
        prize1 = 1300,
        prize2 = 550,
        prize4 = 220,
        fame1 = 11,
        fame2 = 5,
        fame4 = 2,
    },
    {
        id = "private",
        name = "一刀999",
        cupName = "沙城争霸杯",
        icon = "Textures/ui_hd/icons/cover_private.png",
        entryFee = 45,
        prize1 = 1100,
        prize2 = 480,
        prize4 = 180,
        fame1 = 9,
        fame2 = 4,
        fame4 = 2,
    },
}

local CUP_MAP = {}
for _, c in ipairs(EsportsApp.CUPS) do
    CUP_MAP[c.id] = c
end

EsportsApp.OPPONENT_POOL = {
    -- S 魔王
    {
        id = "opp_daxu",
        name = "省一红眼·大旭",
        shortName = "魔王",
        rank = "S",
        rankLabel = "魔王",
        badge = "死组头号劲敌",
        strength = 84,
        quip = "手速拉满，通宵连胜28场",
        portrait = "Textures/ui_hd/portraits/boss_01.png",
    },
    {
        id = "opp_kshen",
        name = "八宝孤狼·K神",
        shortName = "魔王",
        rank = "S",
        rankLabel = "魔王",
        badge = "枪法如挂",
        strength = 80,
        quip = "听声辨位，十米外秒锁头",
        portrait = "Textures/ui_hd/portraits/npc_kshen.png",
    },
    {
        id = "opp_fengge",
        name = "巅峰榜一·疯哥",
        shortName = "魔王",
        rank = "S",
        rankLabel = "魔王",
        badge = "绝活战神",
        strength = 78,
        quip = "自带外设包，上机即开秀",
        portrait = "Textures/ui_hd/portraits/boss_03.png",
    },
    {
        id = "opp_abing",
        name = "冷面法王·阿冰",
        shortName = "魔王",
        rank = "S",
        rankLabel = "魔王",
        badge = "零失误",
        strength = 75,
        quip = "从不打字，全靠操作说话",
        portrait = "Textures/ui_hd/portraits/boss_05.png",
    },
    -- A 狠人
    {
        id = "opp_laozhang",
        name = "包厢老油条·张哥",
        shortName = "狠人",
        rank = "A",
        rankLabel = "狠人",
        badge = "稳健老手",
        strength = 64,
        quip = "喝两罐能量饮手感直接起飞",
        portrait = "Textures/ui_hd/portraits/boss_02.png",
    },
    {
        id = "opp_ajie",
        name = "连招狂魔·阿杰",
        shortName = "狠人",
        rank = "A",
        rankLabel = "狠人",
        badge = "暴力输出",
        strength = 61,
        quip = "网吧空格键已敲废三个",
        portrait = "Textures/ui_hd/portraits/buddy_ajie.png",
    },
    {
        id = "opp_shuai",
        name = "网咖常青树·帅子",
        shortName = "狠人",
        rank = "A",
        rankLabel = "狠人",
        badge = "全图通",
        strength = 58,
        quip = "冷门套路全背得滚瓜烂熟",
        portrait = "Textures/ui_hd/portraits/avatar_veteran.png",
    },
    {
        id = "opp_hongjie",
        name = "夜班战神·红姐",
        shortName = "狠人",
        rank = "A",
        rankLabel = "狠人",
        badge = "专抓失误",
        strength = 55,
        quip = "蹲草三分钟只等一波反杀",
        portrait = "Textures/ui_hd/portraits/patron_08.png",
    },
    -- B 熟手
    {
        id = "opp_dapeng",
        name = "开黑狂热·大鹏",
        shortName = "熟手",
        rank = "B",
        rankLabel = "熟手",
        badge = "状态飘忽",
        strength = 46,
        quip = "状态好能乱杀，犯困就白给",
        portrait = "Textures/ui_hd/portraits/buddy_dapeng.png",
    },
    {
        id = "opp_xiaoya",
        name = "脆皮法师·小雅",
        shortName = "熟手",
        rank = "B",
        rankLabel = "熟手",
        badge = "看临场",
        strength = 43,
        quip = "嘴喊要输，手里狂按大招",
        portrait = "Textures/ui_hd/portraits/buddy_xiaoya.png",
    },
    {
        id = "opp_coder",
        name = "加完班·老陈",
        shortName = "熟手",
        rank = "B",
        rankLabel = "熟手",
        badge = "冷静算计",
        strength = 40,
        quip = "边写代码边挂机凑个热闹",
        portrait = "Textures/ui_hd/portraits/avatar_coder.png",
    },
    {
        id = "opp_street",
        name = "黄毛小弟·阿坤",
        shortName = "熟手",
        rank = "B",
        rankLabel = "熟手",
        badge = "全凭直觉",
        strength = 37,
        quip = "不是五杀超神就是光速白给",
        portrait = "Textures/ui_hd/portraits/avatar_street.png",
    },
    -- D 纯菜
    {
        id = "opp_xiaoliu",
        name = "摸鱼网管·小刘",
        shortName = "纯菜",
        rank = "D",
        rankLabel = "纯菜",
        badge = "送分童子",
        strength = 24,
        quip = "打一半还要起身帮人重启",
        portrait = "Textures/ui_hd/portraits/npc_xiaoliu.png",
    },
    {
        id = "opp_panghu",
        name = "迷糊路人·胖虎",
        shortName = "纯菜",
        rank = "D",
        rankLabel = "纯菜",
        badge = "白给先锋",
        strength = 21,
        quip = "技能按键全靠鼠标慢慢找",
        portrait = "Textures/ui_hd/portraits/patron_02.png",
    },
    {
        id = "opp_caiji",
        name = "别打我·菜鸡",
        shortName = "纯菜",
        rank = "D",
        rankLabel = "纯菜",
        badge = "纯娱乐",
        strength = 19,
        quip = "重在参与，三分钟必送一血",
        portrait = "Textures/ui_hd/portraits/patron_05.png",
    },
    {
        id = "opp_xiaodou",
        name = "借卡菜鸟·小豆",
        shortName = "纯菜",
        rank = "D",
        rankLabel = "纯菜",
        badge = "人机水平",
        strength = 17,
        quip = "闪现和回城键经常按混了",
        portrait = "Textures/ui_hd/portraits/avatar_dropout.png",
    },
}

local OPP_BY_RANK = { S = {}, A = {}, B = {}, D = {} }
for _, opp in ipairs(EsportsApp.OPPONENT_POOL) do
    OPP_BY_RANK[opp.rank][#OPP_BY_RANK[opp.rank] + 1] = opp
end

local function absMinute(s)
    return (s.day or 1) * 1440 + (s.minute or 0)
end

local function randInt(rng, lo, hi)
    if rng and rng.Int then
        return rng:Int(lo, hi)
    end
    return math.random(lo, hi)
end

local function shuffleList(list, rng)
    for i = #list, 2, -1 do
        local j = randInt(rng, 1, i)
        list[i], list[j] = list[j], list[i]
    end
end

function EsportsApp.GetCycleIndex(day)
    local d = math.max(1, math.floor(tonumber(day) or 1))
    return math.floor((d - 1) / EsportsApp.CYCLE_DAYS) + 1
end

function EsportsApp.GetNextCycleDay(day)
    local idx = EsportsApp.GetCycleIndex(day)
    return idx * EsportsApp.CYCLE_DAYS + 1
end

function EsportsApp.GetCup(gameId)
    return CUP_MAP[gameId] or EsportsApp.CUPS[1]
end

function EsportsApp.Ensure(s)
    if not s or not s.p1 then return nil end
    local curCycle = EsportsApp.GetCycleIndex(s.day)
    if not s.p1.esports then
        s.p1.esports = {
            selectedGame = "gold",
            cycleIndex = curCycle,
            bracket = nil,
            lastResult = nil,
            titlesWon = 0,
            totalPrize = 0,
            playedCount = 0,
        }
    end
    local es = s.p1.esports
    es.selectedGame = CUP_MAP[es.selectedGame] and es.selectedGame or "gold"
    es.cycleIndex = es.cycleIndex or curCycle
    es.titlesWon = es.titlesWon or 0
    es.totalPrize = es.totalPrize or 0
    es.playedCount = es.playedCount or 0

    -- 新一届轮替：若上届未打或已结束，进入新一届可报名周期
    if curCycle > (es.cycleIndex or 1) then
        local b = es.bracket
        if (not b) or b.status == "done" or b.status == "idle" then
            es.cycleIndex = curCycle
            es.bracket = nil
        end
    end
    return es
end

function EsportsApp.GetPlayerStrength(s, gameId)
    if not s then return 20 end
    local gid = CUP_MAP[gameId] and gameId or ((s.p1 and s.p1.esports and s.p1.esports.selectedGame) or "gold")
    local mastery = (s.p1 and s.p1.skill and tonumber(s.p1.skill[gid])) or 0
    local lvApm = Skills.GetLevel(s, "apm_master")
    local lvMacro = Skills.GetLevel(s, "macro_ops")
    local lvCarry = Skills.GetLevel(s, "rank_carry")
    local talentBonus = (lvApm + lvMacro + lvCarry) * 2.1
    local raw = 18 + mastery * 0.52 + talentBonus
    return math.max(12, math.min(99, math.floor(raw + 0.5)))
end

function EsportsApp.GetWinRateLabel(str)
    local v = tonumber(str) or 20
    if v >= 72 then return "胜率极高" end
    if v >= 52 then return "稳中有胜" end
    if v >= 34 then return "五五开局" end
    return "背水一战"
end

local function makePlayerEntry(s, gameId)
    local str = EsportsApp.GetPlayerStrength(s, gameId)
    return {
        id = "me",
        isPlayer = true,
        name = "我",
        shortName = "我",
        rank = "ME",
        rankLabel = "选手",
        badge = "熟练度实战考验",
        strength = str,
        quip = "网吧一路打上来，这局全靠手感拼了",
        portrait = "Textures/ui_hd/portraits/avatar_p1.png",
    }
end

local function cloneOpp(src)
    return {
        id = src.id,
        isPlayer = false,
        name = src.name,
        shortName = src.shortName,
        rank = src.rank,
        rankLabel = src.rankLabel,
        badge = src.badge,
        strength = src.strength,
        quip = src.quip,
        portrait = src.portrait,
    }
end

local function buildSevenOpponents(rng)
    -- 保证每一届同时有魔王和纯菜，造就「死亡半区」或「天胡上签」节目效果
    local sList = {}
    for _, v in ipairs(OPP_BY_RANK.S) do sList[#sList + 1] = v end
    local aList = {}
    for _, v in ipairs(OPP_BY_RANK.A) do aList[#aList + 1] = v end
    local bList = {}
    for _, v in ipairs(OPP_BY_RANK.B) do bList[#bList + 1] = v end
    local dList = {}
    for _, v in ipairs(OPP_BY_RANK.D) do dList[#dList + 1] = v end
    shuffleList(sList, rng)
    shuffleList(aList, rng)
    shuffleList(bList, rng)
    shuffleList(dList, rng)

    local picked = {}
    local rollPattern = randInt(rng, 1, 10)
    -- 取 1~2 名 S 魔王，1~2 名 A 狠人，2 名 B 熟手，2 名 D 纯菜，共 7 人
    if rollPattern <= 4 then
        -- 偏多高手局
        picked = { sList[1], sList[2], aList[1], aList[2], bList[1], dList[1], dList[2] }
    elseif rollPattern <= 8 then
        -- 均衡局
        picked = { sList[1], aList[1], aList[2], bList[1], bList[2], dList[1], dList[2] }
    else
        -- 爽局/天胡签概率
        picked = { sList[1], aList[1], bList[1], bList[2], dList[1], dList[2], dList[3] }
    end
    shuffleList(picked, rng)
    local out = {}
    for i = 1, 7 do
        out[i] = cloneOpp(picked[i])
    end
    return out
end

local function computeDrama(slots)
    -- 玩家固定在 3 号位（上半区 M2）；检查上半区 1/2/4 号位强度分布
    local sCount, aCount = 0, 0
    for _, idx in ipairs({ 1, 2, 4 }) do
        local p = slots[idx]
        if p then
            if p.rank == "S" then sCount = sCount + 1 end
            if p.rank == "A" then aCount = aCount + 1 end
        end
    end
    if sCount >= 2 or (sCount == 1 and aCount >= 1) then
        return "死亡半区"
    elseif sCount == 1 or aCount >= 2 then
        return "硬仗半区"
    end
    return "天胡上签"
end

function EsportsApp.Register(s, gameId, rng)
    local es = EsportsApp.Ensure(s)
    if not es then return false, "状态异常" end
    if s.phase ~= 1 then return false, "仅搬砖期可报名参赛" end
    if es.bracket and es.bracket.status ~= "idle" and es.bracket.status ~= "done" then
        return false, "本届赛事进行中"
    end
    if es.bracket and es.bracket.status == "done" and es.bracket.cycleIndex == es.cycleIndex then
        return false, "本届已完赛，等下届轮替"
    end

    local gid = CUP_MAP[gameId] and gameId or es.selectedGame
    local cup = EsportsApp.GetCup(gid)
    if (s.cash or 0) < cup.entryFee then
        State.Toast(string.format("现金不足 ¥%d，无法支付报名费", cup.entryFee))
        return false, "现金不足"
    end

    s.cash = (s.cash or 0) - cup.entryFee
    State.RecordExpense(s, cup.entryFee, "esports")

    local opps = buildSevenOpponents(rng)
    local slots = {
        opps[1], -- 1 (M1 A)
        opps[2], -- 2 (M1 B)
        makePlayerEntry(s, gid), -- 3 (M2 A - 玩家固定 3 号位)
        opps[3], -- 4 (M2 B)
        opps[4], -- 5 (M3 A)
        opps[5], -- 6 (M3 B)
        opps[6], -- 7 (M4 A)
        opps[7], -- 8 (M4 B)
    }

    local nowAbs = absMinute(s)
    local startAtAbs = nowAbs + EsportsApp.WAIT_BEFORE_START_MIN
    local drama = computeDrama(slots)

    es.selectedGame = gid
    es.bracket = {
        cycleIndex = es.cycleIndex,
        gameId = gid,
        status = "registered", -- "registered" | "ready" | "playing" | "done"
        round = 1,             -- 1=8强赛, 2=半决赛, 3=决赛, 4=结束
        playerSlot = 3,
        selectedSlot = 1,      -- 默认选中上半区最强看点（或玩家下一场对手）
        activeHalf = 1,        -- 1=上半区, 2=下半区
        drama = drama,
        registeredAtAbs = nowAbs,
        startAtAbs = startAtAbs,
        notifiedReady = false,
        slots = slots,
        qfWinners = { nil, nil, nil, nil },
        sfWinners = { nil, nil },
        championSlot = nil,
        playerOut = false,
        placement = nil,
        prizeWon = 0,
        lastBout = nil,
    }
    -- 智能预选玩家首轮对手（slot 4）或者同半区最强 S 魔王让玩家看详情
    local scoutIdx = 4
    if slots[1] and slots[1].rank == "S" then scoutIdx = 1 end
    es.bracket.selectedSlot = scoutIdx

    Audio.Play("wb_click")
    State.Toast(string.format("已报名【%s·%s】！60分钟后开赛", cup.name, drama))
    State.AddLog(s, string.format("报名第%d届%s（%s），签位：%s", es.cycleIndex, cup.name, cup.cupName, drama))
    return true, es.bracket
end

function EsportsApp.SelectGame(s, gameId)
    local es = EsportsApp.Ensure(s)
    if not es or not CUP_MAP[gameId] then return false end
    es.selectedGame = gameId
    return true
end

function EsportsApp.GetMinutesUntilStart(s)
    local es = EsportsApp.Ensure(s)
    if not es or not es.bracket then return 0 end
    local b = es.bracket
    if b.status == "registered" then
        return math.max(0, (b.startAtAbs or 0) - absMinute(s))
    end
    return 0
end

function EsportsApp.GetMinutesUntilNextCycle(s)
    local nextDay = EsportsApp.GetNextCycleDay(s and s.day or 1)
    local targetAbs = nextDay * 1440 + 8 * 60
    return math.max(0, targetAbs - absMinute(s or { day = 1, minute = 480 }))
end

function EsportsApp.HasAlert(s)
    local es = EsportsApp.Ensure(s)
    if not es or not es.bracket then return false end
    local st = es.bracket.status
    return st == "ready" or st == "playing"
end

function EsportsApp.TickMinute(s, rng)
    local es = EsportsApp.Ensure(s)
    if not es or not es.bracket then return false end
    local b = es.bracket
    if b.status == "registered" and absMinute(s) >= (b.startAtAbs or 0) then
        b.status = "ready"
        if not b.notifiedReady then
            b.notifiedReady = true
            local cup = EsportsApp.GetCup(b.gameId)
            local opp = b.slots[4]
            State.runtime.pendingEsportsNotice = {
                cycleIndex = b.cycleIndex,
                gameId = b.gameId,
                title = string.format("%s · %s开打", cup.name, cup.cupName),
                sub = string.format("首轮对阵：%s", opp and opp.name or "待定"),
            }
        end
        return true
    end
    return false
end

local SKILL_CHECK_ORDER = { "apm_master", "macro_ops", "rank_carry" }

local function pickLine(pool, rng)
    if not pool or #pool == 0 then return "" end
    return pool[randInt(rng, 1, #pool)]
end

function EsportsApp.BuildLossTips(s, gameId, oppStrength)
    local cup = EsportsApp.GetCup(gameId)
    local mastery = math.floor((s and s.p1 and s.p1.skill and tonumber(s.p1.skill[gameId])) or 0 + 0.5)
    local lowestId, lowestName, lowestLv = "apm_master", "极速手速流", 99
    for _, sid in ipairs(SKILL_CHECK_ORDER) do
        local lv = Skills.GetLevel(s, sid)
        if lv < lowestLv then
            lowestLv = lv
            lowestId = sid
            local def = Skills.GetDef(sid)
            lowestName = (def and def.name) or sid
        end
    end
    local tip1
    if mastery < 85 then
        tip1 = string.format("多刷【%s】提熟练度(当前%d)", cup.name, mastery)
    else
        tip1 = string.format("熟练度已达%d，补足技能更稳", mastery)
    end
    local tip2
    if lowestLv < 5 then
        tip2 = string.format("技能点升【%s】(当前Lv.%d)", lowestName, lowestLv)
    else
        tip2 = "三项战技已满，下届凭手气冲冠"
    end
    return { tip1, tip2 }, {
        gameId = gameId,
        gameName = cup.name,
        mastery = mastery,
        oppStrength = oppStrength or 50,
        lowestSkillId = lowestId,
        lowestSkillName = lowestName,
        lowestSkillLv = lowestLv,
    }
end

local function buildBattlePhases(gameId, won, myStr, oppStr, myScore, oppScore, rng)
    local meta = EsportsApp.GAME_BATTLE_META[gameId] or EsportsApp.GAME_BATTLE_META.gold
    local scoreGap = math.abs((myScore or 50) - (oppScore or 50))
    local p1Start, p1End, p2Start, p2End, p3Start, p3End
    local tag2, line2, tag3, line3

    if won then
        local underdog = (myStr or 20) + 4 < (oppStr or 30) or scoreGap < 8
        if underdog then
            -- 逆风翻盘：先受压，中盘稳住拉锯，决胜绝杀翻盘
            p1Start, p1End = 0.50, 0.34
            p2Start, p2End = 0.34, 0.52
            p3Start, p3End = 0.52, 0.88
            tag2, line2 = "强势反扑", pickLine(meta.trailLines, rng)
            tag3, line3 = "极限翻盘", pickLine(meta.winComeback, rng)
        elseif scoreGap < 18 then
            -- 焦灼险胜：先占先手，中盘被追平略落后，决胜反超
            p1Start, p1End = 0.50, 0.60
            p2Start, p2End = 0.60, 0.44
            p3Start, p3End = 0.44, 0.84
            tag2, line2 = "激烈拉锯", pickLine(meta.trailLines, rng)
            tag3, line3 = "绝杀收割", pickLine(meta.winComeback, rng)
        else
            -- 压制完胜
            p1Start, p1End = 0.50, 0.66
            p2Start, p2End = 0.66, 0.76
            p3Start, p3End = 0.76, 0.94
            tag2, line2 = "我方占优", pickLine(meta.leadLines, rng)
            tag3, line3 = "全胜晋级", pickLine(meta.winSolid, rng)
        end
    else
        if scoreGap < 12 or (myStr or 20) >= (oppStr or 30) - 6 then
            -- 焦灼惜败：先领先后胶着，最后惜败
            p1Start, p1End = 0.50, 0.61
            p2Start, p2End = 0.61, 0.47
            p3Start, p3End = 0.47, 0.18
            tag2, line2 = "悬念拉锯", pickLine(meta.leadLines, rng)
            tag3, line3 = "功亏一篑", pickLine(meta.loseClose, rng)
        else
            -- 战力压制惜败
            p1Start, p1End = 0.50, 0.37
            p2Start, p2End = 0.37, 0.27
            p3Start, p3End = 0.27, 0.14
            tag2, line2 = "对手压制", pickLine(meta.trailLines, rng)
            tag3, line3 = "遗憾止步", pickLine(meta.loseHard, rng)
        end
    end

    return {
        {
            dur = 1.15,
            advStart = p1Start,
            advEnd = p1End,
            statusTag = "抢占先手",
            callout = pickLine(meta.openLines, rng),
            isClimax = false,
        },
        {
            dur = 1.25,
            advStart = p2Start,
            advEnd = p2End,
            statusTag = tag2,
            callout = line2,
            isClimax = false,
        },
        {
            dur = 1.35,
            advStart = p3Start,
            advEnd = p3End,
            statusTag = tag3,
            callout = line3,
            isClimax = true,
        },
    }
end

local function resolveMatch(slotA, slotB, playerIdx, playerStrength, rng)
    local pA = slotA.isPlayer and playerStrength or (slotA.strength or 30)
    local pB = slotB.isPlayer and playerStrength or (slotB.strength or 30)
    local rA = randInt(rng, 1, 100)
    local rB = randInt(rng, 1, 100)
    local scA = pA * 0.70 + rA * 0.30
    local scB = pB * 0.70 + rB * 0.30
    local winA = scA >= scB
    if math.abs(scA - scB) < 0.01 then
        winA = pA >= pB
    end
    return winA, scA, scB, rA, rB
end

local function finishTournament(s, es, b, placement, prize, fame, suppressFx)
    b.status = "done"
    b.round = 4
    b.placement = placement
    b.prizeWon = prize
    es.playedCount = (es.playedCount or 0) + 1
    es.totalPrize = (es.totalPrize or 0) + prize

    local cup = EsportsApp.GetCup(b.gameId)
    if prize > 0 then
        s.cash = (s.cash or 0) + prize
        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + prize
        local fxLabel = string.format("%s%s+¥%d", cup.name, placement, prize)
        if suppressFx then fxLabel = false end
        State.RecordIncome(s, prize, "esports", fxLabel)
    end
    if fame and fame > 0 then
        State.AddFame(s, fame)
    end
    if placement == "冠军" then
        es.titlesWon = (es.titlesWon or 0) + 1
        s.p1.tournament = s.p1.tournament or { active = nil, lastCycle = 0, titlesWon = 0 }
        s.p1.tournament.titlesWon = (s.p1.tournament.titlesWon or 0) + 1
        Skills.AddStat(s, "tournWins", 1)
        Audio.Play("wb_cash")
    else
        Audio.Play("wb_click")
    end

    es.lastResult = {
        cycleIndex = b.cycleIndex,
        gameId = b.gameId,
        gameName = cup.name,
        placement = placement,
        prize = prize,
        fame = fame or 0,
    }
    State.AddLog(s, string.format("第%d届%s【%s】完赛：%s（奖金¥%d）", b.cycleIndex, cup.cupName, cup.name, placement, prize))
end

function EsportsApp.PrepareRoundBattle(s, rng)
    local es = EsportsApp.Ensure(s)
    if not es or not es.bracket then return false, "尚未报名" end
    local b = es.bracket
    if b.status == "registered" then
        local left = EsportsApp.GetMinutesUntilStart(s)
        return false, string.format("距开赛还有 %d 分钟", left)
    end
    if b.status == "done" or b.playerOut then
        return false, "本届比赛已结束"
    end

    local enCost = EsportsApp.GetRoundEnergyCost(b.round)
    local curEn = (s.p1 and s.p1.st and s.p1.st.en) or 0
    if curEn < enCost then
        State.Toast(string.format("出战本轮需 %d 精力，先去补状态吧！", enCost))
        return false, "精力不足"
    end
    if s.p1 and s.p1.st then
        s.p1.st.en = State.Clamp(curEn - enCost)
    end

    local cup = EsportsApp.GetCup(b.gameId)
    local pStr = EsportsApp.GetPlayerStrength(s, b.gameId)
    b.slots[b.playerSlot].strength = pStr
    local slots = b.slots

    local function simSlotMatch(idxA, idxB)
        local winA, scA, scB, rA, rB = resolveMatch(slots[idxA], slots[idxB], b.playerSlot, pStr, rng)
        return winA and idxA or idxB, winA, scA, scB, rA, rB
    end

    local round = b.round
    local plan = {
        round = round,
        gameId = b.gameId,
        cup = cup,
        playerSlot = b.playerSlot,
        myEntry = slots[b.playerSlot],
        oppSlot = nil,
        oppEntry = nil,
        won = false,
        myScore = 0,
        oppScore = 0,
        qfWinners = { b.qfWinners[1], b.qfWinners[2], b.qfWinners[3], b.qfWinners[4] },
        sfWinners = { b.sfWinners[1], b.sfWinners[2] },
        championSlot = b.championSlot,
        nextRound = nil,
        nextOppSlot = nil,
        placement = nil,
        prizeGain = 0,
        fameGain = 0,
        fameBefore = State.GetFame(s),
        fameAfter = State.GetFame(s),
        committed = false,
    }

    if round == 1 then
        local pairsQF = { {1, 2}, {3, 4}, {5, 6}, {7, 8} }
        for m = 1, 4 do
            local a, c = pairsQF[m][1], pairsQF[m][2]
            local w, _, scA, scB = simSlotMatch(a, c)
            plan.qfWinners[m] = w
            if m == 2 then
                local won = (w == b.playerSlot)
                plan.won = won
                plan.oppSlot = 4
                plan.oppEntry = slots[4]
                plan.myScore = math.floor(scA * 10 + 0.5) / 10
                plan.oppScore = math.floor(scB * 10 + 0.5) / 10
                plan.roundName = "8强赛"
                plan.lastBout = {
                    roundName = "8强赛",
                    opponentName = slots[4].name,
                    won = won,
                    myScore = plan.myScore,
                    oppScore = plan.oppScore,
                }
            end
        end
        if not plan.won then
            local wSF1 = simSlotMatch(plan.qfWinners[1], plan.qfWinners[2])
            local wSF2 = simSlotMatch(plan.qfWinners[3], plan.qfWinners[4])
            plan.sfWinners[1] = wSF1
            plan.sfWinners[2] = wSF2
            plan.championSlot = simSlotMatch(wSF1, wSF2)
            plan.placement = "八强止步"
            plan.prizeGain = 0
            plan.fameGain = 0
        else
            plan.nextRound = 2
            plan.nextOppSlot = plan.qfWinners[1]
            plan.placement = "晋级四强"
            plan.prizeGain = 0
            plan.fameGain = EsportsApp.ROUND_WIN_FAME[1] or 2
        end
    elseif round == 2 then
        local wSF1, _, scA, scB = simSlotMatch(plan.qfWinners[1], plan.qfWinners[2])
        local wSF2 = simSlotMatch(plan.qfWinners[3], plan.qfWinners[4])
        plan.sfWinners[1] = wSF1
        plan.sfWinners[2] = wSF2
        local oppIdx = (plan.qfWinners[1] == b.playerSlot) and plan.qfWinners[2] or plan.qfWinners[1]
        local won = (wSF1 == b.playerSlot)
        plan.won = won
        plan.oppSlot = oppIdx
        plan.oppEntry = slots[oppIdx]
        plan.myScore = math.floor((plan.qfWinners[2] == b.playerSlot and scB or scA) * 10 + 0.5) / 10
        plan.oppScore = math.floor((plan.qfWinners[2] == b.playerSlot and scA or scB) * 10 + 0.5) / 10
        plan.roundName = "半决赛"
        plan.lastBout = {
            roundName = "半决赛",
            opponentName = slots[oppIdx].name,
            won = won,
            myScore = plan.myScore,
            oppScore = plan.oppScore,
        }
        if not won then
            plan.championSlot = simSlotMatch(wSF1, wSF2)
            plan.placement = "四强"
            plan.prizeGain = cup.prize4 or 0
            plan.fameGain = cup.fame4 or 0
        else
            plan.nextRound = 3
            plan.nextOppSlot = wSF2
            plan.placement = "晋级总决赛"
            plan.prizeGain = 0
            plan.fameGain = EsportsApp.ROUND_WIN_FAME[2] or 3
        end
    elseif round == 3 then
        local oppIdx = plan.sfWinners[2]
        local champ, _, scA, scB = simSlotMatch(plan.sfWinners[1], plan.sfWinners[2])
        plan.championSlot = champ
        local won = (champ == b.playerSlot)
        plan.won = won
        plan.oppSlot = oppIdx
        plan.oppEntry = slots[oppIdx]
        plan.myScore = math.floor(scA * 10 + 0.5) / 10
        plan.oppScore = math.floor(scB * 10 + 0.5) / 10
        plan.roundName = "总决赛"
        plan.lastBout = {
            roundName = "总决赛",
            opponentName = slots[oppIdx].name,
            won = won,
            myScore = plan.myScore,
            oppScore = plan.oppScore,
        }
        if won then
            plan.placement = "冠军"
            plan.prizeGain = cup.prize1 or 0
            plan.fameGain = cup.fame1 or 10
        else
            plan.placement = "亚军"
            plan.prizeGain = cup.prize2 or 0
            plan.fameGain = cup.fame2 or 0
        end
    else
        return false, "状态已结束"
    end

    plan.phases = buildBattlePhases(
        b.gameId, plan.won, pStr, plan.oppEntry and plan.oppEntry.strength or 30,
        plan.myScore, plan.oppScore, rng
    )
    if not plan.won then
        local tips, diag = EsportsApp.BuildLossTips(s, b.gameId, plan.oppEntry and plan.oppEntry.strength)
        plan.tips = tips
        plan.diagnosis = diag
    else
        plan.tips = {}
    end
    plan.fameAfter = math.min(100, (plan.fameBefore or 0) + (plan.fameGain or 0))
    return true, plan
end

function EsportsApp.CommitRoundBattle(s, plan)
    if not s or not plan then return false, "参数异常" end
    if plan.committed then return true, plan.lastBout end
    local es = EsportsApp.Ensure(s)
    if not es or not es.bracket then return false, "尚未报名" end
    local b = es.bracket
    local cup = plan.cup or EsportsApp.GetCup(b.gameId)

    b.qfWinners = plan.qfWinners
    b.sfWinners = plan.sfWinners
    b.championSlot = plan.championSlot
    b.lastBout = plan.lastBout
    plan.fameBefore = State.GetFame(s)

    if plan.round == 1 or plan.round == 2 then
        if not plan.won then
            b.playerOut = true
            finishTournament(s, es, b, plan.placement, plan.prizeGain, plan.fameGain, plan.deferCashFx)
            State.Toast(string.format("止步%s！%s", plan.roundName,
                (plan.prizeGain or 0) > 0 and ("斩获奖金 +¥" .. plan.prizeGain) or "提升实力下届再战"))
        else
            b.status = "playing"
            b.round = plan.nextRound
            b.selectedSlot = plan.nextOppSlot
            if (plan.fameGain or 0) > 0 then
                State.AddFame(s, plan.fameGain)
            end
            Audio.Play("wb_cash")
            local nextOppName = (b.slots[plan.nextOppSlot] and b.slots[plan.nextOppSlot].name) or "对手"
            State.AddLog(s, string.format("%s·%s胜出（名气+%d），下轮迎战%s",
                cup.name, plan.roundName, plan.fameGain or 0, nextOppName))
            State.Toast(string.format("%s！名气+%d，下轮战【%s】",
                plan.placement, plan.fameGain or 0, nextOppName))
        end
    elseif plan.round == 3 then
        if plan.won then
            finishTournament(s, es, b, "冠军", plan.prizeGain, plan.fameGain, plan.deferCashFx)
            local okCol, Collection = pcall(require, "phase1/Collection")
            if okCol and Collection and Collection.Record then
                Collection.Record(s, "st_champ", math.max(150, plan.prizeGain or 150))
            end
            State.Toast(string.format("总决赛夺冠！奖金 +¥%d · 名气+%d", plan.prizeGain or 0, plan.fameGain or 0))
        else
            b.playerOut = true
            finishTournament(s, es, b, "亚军", plan.prizeGain, plan.fameGain, plan.deferCashFx)
            State.Toast(string.format("屈居亚军！获得奖金 +¥%d", plan.prizeGain or 0))
        end
    end

    plan.fameAfter = State.GetFame(s)
    plan.committed = true
    State.AddDailyStat(s, "tourneyRounds", 1)
    State.Bump(s)
    return true, b.lastBout
end

function EsportsApp.PlayCurrentRound(s, rng)
    local ok, planOrErr = EsportsApp.PrepareRoundBattle(s, rng)
    if not ok then
        return false, planOrErr
    end
    return EsportsApp.CommitRoundBattle(s, planOrErr)
end

return EsportsApp
