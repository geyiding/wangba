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
        quip = "喝两罐红牛手感直接起飞",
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
        badge = "拼手气",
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

local function finishTournament(s, es, b, placement, prize, fame)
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
        State.RecordIncome(s, prize, "esports", string.format("%s%s+¥%d", cup.name, placement, prize))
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

function EsportsApp.PlayCurrentRound(s, rng)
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

    if b.round == 1 then
        -- 8强赛 4 组全解算
        local pairsQF = { {1, 2}, {3, 4}, {5, 6}, {7, 8} }
        for m = 1, 4 do
            local a, c = pairsQF[m][1], pairsQF[m][2]
            local w, winA, scA, scB = simSlotMatch(a, c)
            b.qfWinners[m] = w
            if m == 2 then
                local won = (w == b.playerSlot)
                b.lastBout = {
                    roundName = "8强赛",
                    opponentName = slots[4].name,
                    won = won,
                    myScore = math.floor(scA * 10 + 0.5) / 10,
                    oppScore = math.floor(scB * 10 + 0.5) / 10,
                }
            end
        end

        if b.qfWinners[2] ~= b.playerSlot then
            -- 止步 8 强，后台推演完半决赛与决赛让赛程图完整亮起
            local wSF1 = simSlotMatch(b.qfWinners[1], b.qfWinners[2])
            local wSF2 = simSlotMatch(b.qfWinners[3], b.qfWinners[4])
            b.sfWinners[1] = wSF1
            b.sfWinners[2] = wSF2
            b.championSlot = simSlotMatch(wSF1, wSF2)
            b.playerOut = true
            finishTournament(s, es, b, "八强止步", 0, 0)
            State.Toast(string.format("惜败于【%s】，止步8强！", slots[4].name))
            return true, b.lastBout
        end

        b.status = "playing"
        b.round = 2
        b.selectedSlot = b.qfWinners[1] -- 下一轮对手
        Audio.Play("wb_click")
        State.Toast(string.format("拿下首战晋级四强！下场迎战【%s】", slots[b.qfWinners[1]].name))
        return true, b.lastBout

    elseif b.round == 2 then
        -- 半决赛 2 组
        local wSF1, winA, scA, scB = simSlotMatch(b.qfWinners[1], b.qfWinners[2])
        local wSF2 = simSlotMatch(b.qfWinners[3], b.qfWinners[4])
        b.sfWinners[1] = wSF1
        b.sfWinners[2] = wSF2
        local oppIdx = (b.qfWinners[1] == b.playerSlot) and b.qfWinners[2] or b.qfWinners[1]
        local won = (wSF1 == b.playerSlot)
        b.lastBout = {
            roundName = "半决赛",
            opponentName = slots[oppIdx].name,
            won = won,
            myScore = math.floor((b.qfWinners[2] == b.playerSlot and scB or scA) * 10 + 0.5) / 10,
            oppScore = math.floor((b.qfWinners[2] == b.playerSlot and scA or scB) * 10 + 0.5) / 10,
        }

        if not won then
            b.championSlot = simSlotMatch(wSF1, wSF2)
            b.playerOut = true
            finishTournament(s, es, b, "四强", cup.prize4, cup.fame4)
            State.Toast(string.format("止步半决赛！斩获四强奖金 +¥%d", cup.prize4))
            return true, b.lastBout
        end

        b.status = "playing"
        b.round = 3
        b.selectedSlot = wSF2 -- 决赛对手
        Audio.Play("wb_click")
        State.Toast(string.format("闯入总决赛！最终对手：【%s】", slots[wSF2].name))
        return true, b.lastBout

    elseif b.round == 3 then
        -- 总决赛
        local oppIdx = b.sfWinners[2]
        local champ, _, scA, scB = simSlotMatch(b.sfWinners[1], b.sfWinners[2])
        b.championSlot = champ
        local won = (champ == b.playerSlot)
        b.lastBout = {
            roundName = "总决赛",
            opponentName = slots[oppIdx].name,
            won = won,
            myScore = math.floor(scA * 10 + 0.5) / 10,
            oppScore = math.floor(scB * 10 + 0.5) / 10,
        }

        if won then
            finishTournament(s, es, b, "冠军", cup.prize1, cup.fame1)
            State.Toast(string.format("总决赛夺冠！独揽冠军奖金 +¥%d！", cup.prize1))
        else
            b.playerOut = true
            finishTournament(s, es, b, "亚军", cup.prize2, cup.fame2)
            State.Toast(string.format("屈居亚军！获得亚军奖金 +¥%d", cup.prize2))
        end
        return true, b.lastBout
    end

    return false, "状态已结束"
end

return EsportsApp
