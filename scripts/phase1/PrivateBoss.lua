-- ============================================================================
-- PrivateBoss: 水吧论坛发帖招单 + 周期性名气引客 + 私人老板加企聊多步报价谈单系统
--   * 发帖后绝不一次性判定：每 45 游戏分钟周期判定一次，概率随「名气」大幅成长
--   * 判定命中 -> 私人老板加企聊好友申请 -> 通过后询问接不接&报多少钱 -> 砍价博弈
--   * 谈妥后进入统一 OrderModal（可亲打或派小弟），完单涨信任后可周期复购
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Market = require("phase1/Market")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local PrivateBoss = {}

PrivateBoss.ROLL_INTERVAL_MIN = 45
PrivateBoss.REVISIT_INTERVAL_MIN = 90
PrivateBoss.MAX_PENDING_REQ = 2
PrivateBoss.MAX_ADDED_BOSSES = 6

PrivateBoss.POST_STYLES = {
    {
        id = "free",
        name = "常规自荐帖",
        short = "免费自荐",
        cost = 0,
        en = 3,
        durationMin = 600,
        rollMul = 1.00,
        whaleBias = 0.00,
        desc = "零成本水吧论坛自荐，每45分钟按名气判定老板加你企聊",
    },
    {
        id = "showcase",
        name = "战绩实图帖",
        short = "实图 ¥8",
        cost = 8,
        en = 4,
        durationMin = 840,
        rollMul = 1.38,
        whaleBias = 0.14,
        desc = "晒高清出金战绩，曝光延长至14h、引客率+38%",
    },
    {
        id = "pinned",
        name = "吧务置顶推广",
        short = "置顶 ¥22",
        cost = 22,
        en = 4,
        durationMin = 1080,
        rollMul = 1.75,
        whaleBias = 0.30,
        desc = "吧务加精置顶18h，引客率+75%且更容易刷出大金主",
    },
}

PrivateBoss.STYLE_ORDER = { "free", "showcase", "pinned" }

PrivateBoss.TEMPLATES = {
    {
        tplId = "boss_chen",
        name = "陈总·大金主",
        role = "私人金主 · 老板群常客",
        portrait = "ui_hd/portraits/boss_01.png",
        personality = "generous",
        personalityTag = "出手豪爽 · 不差钱",
        prefGames = { gold = true, private = true, account = true },
        budgetMul = 1.26,
        patience = 0.72,
    },
    {
        tplId = "boss_lin",
        name = "林少·冲分党",
        role = "年轻老板 · 急着上分",
        portrait = "ui_hd/portraits/boss_02.png",
        personality = "urgent",
        personalityTag = "急性子 · 爱加急",
        prefGames = { boost = true, raid = true },
        budgetMul = 1.20,
        patience = 0.58,
    },
    {
        tplId = "boss_coco",
        name = "可可姐·白领",
        role = "下班娱乐 · 讲求靠谱",
        portrait = "ui_hd/portraits/boss_03.png",
        personality = "steady",
        personalityTag = "重信誉 · 好相处",
        prefGames = { companion = true, boost = true },
        budgetMul = 1.12,
        patience = 0.65,
    },
    {
        tplId = "boss_zhou",
        name = "周工·程序员",
        role = "加班没空 · 长期托管",
        portrait = "ui_hd/portraits/boss_04.png",
        personality = "steady",
        personalityTag = "算账细 · 求稳当",
        prefGames = { gold = true, account = true },
        budgetMul = 1.15,
        patience = 0.60,
    },
    {
        tplId = "boss_miao",
        name = "喵喵·精算老板",
        role = "预算型单主 · 会小砍一刀",
        portrait = "ui_hd/portraits/boss_05.png",
        personality = "picky",
        personalityTag = "预算紧 · 爱讨价",
        prefGames = { boost = true, companion = true },
        budgetMul = 1.00,
        patience = 0.42,
    },
    {
        tplId = "boss_hu",
        name = "虎哥·车队头",
        role = "怀旧服/摸金大佬 · 包车单",
        portrait = "ui_hd/portraits/boss_06.png",
        personality = "generous",
        personalityTag = "讲义气 · 复购高",
        prefGames = { raid = true, private = true },
        budgetMul = 1.28,
        patience = 0.70,
    },
    {
        tplId = "boss_tang",
        name = "糖糖·富家妹",
        role = "包厢语音党 · 只要开心",
        portrait = "ui_hd/portraits/boss_07.png",
        personality = "generous",
        personalityTag = "不议价 · 易加赏",
        prefGames = { companion = true, raid = true },
        budgetMul = 1.24,
        patience = 0.75,
    },
    {
        tplId = "boss_wu",
        name = "老吴·情怀佬",
        role = "怀旧骨灰玩家 · 挑熟练度",
        portrait = "ui_hd/portraits/boss_08.png",
        personality = "picky",
        personalityTag = "看战绩 · 难忽悠",
        prefGames = { private = true, gold = true, account = true },
        budgetMul = 1.16,
        patience = 0.48,
    },
}

local ORDER_SPECS = {
    gold = {
        { title = "深渊全疲劳包场私单", basePay = 64, duration = 60, diff = 0.01 },
        { title = "周末团本连坐保底私单", basePay = 88, duration = 90, diff = 0.04 },
    },
    raid = {
        { title = "绝密区双护航撤离私单", basePay = 78, duration = 60, diff = 0.04 },
        { title = "夜场核心保险箱摸金单", basePay = 104, duration = 90, diff = 0.07 },
    },
    boost = {
        { title = "排位连胜冲星私人单", basePay = 68, duration = 60, diff = 0.02 },
        { title = "巅峰赛高分冲榜私单", basePay = 96, duration = 90, diff = 0.06 },
    },
    companion = {
        { title = "包厢开麦语音伴游私单", basePay = 66, duration = 60, diff = 0.00 },
        { title = "深夜连麦水友陪练整活", basePay = 86, duration = 90, diff = 0.02 },
    },
    private = {
        { title = "新区跨服攻沙抢首杀私单", basePay = 98, duration = 90, diff = 0.05 },
        { title = "VIP老板号蹲BOSS守点私单", basePay = 118, duration = 120, diff = 0.07 },
    },
    account = {
        { title = "五开周末全活动托管私单", basePay = 112, duration = 90, diff = 0.03 },
        { title = "帮战精修代管全套私单", basePay = 136, duration = 120, diff = 0.05 },
    },
}

local function findStyle(styleId)
    for _, st in ipairs(PrivateBoss.POST_STYLES) do
        if st.id == styleId then return st end
    end
    return PrivateBoss.POST_STYLES[1]
end

local function absMinute(s)
    return ((s and s.day) or 1) * 1440 + ((s and s.minute) or 0)
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function appendBossChat(boss, from, text)
    boss.chatLogs = boss.chatLogs or {}
    boss.chatLogs[#boss.chatLogs + 1] = { from = from or "npc", text = tostring(text) }
    while #boss.chatLogs > 12 do
        table.remove(boss.chatLogs, 1)
    end
end

function PrivateBoss.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.privateBoss = s.p1.privateBoss or {
        seq = 0,
        activePost = nil,
        postHistoryCount = 0,
        lastPostAt = 0,
        bosses = {},
    }
    local pb = s.p1.privateBoss
    pb.seq = pb.seq or 0
    pb.postHistoryCount = pb.postHistoryCount or 0
    pb.lastPostAt = pb.lastPostAt or 0
    pb.bosses = pb.bosses or {}
    return pb
end

function PrivateBoss.GetBoss(s, bossId)
    local pb = PrivateBoss.Ensure(s)
    if not pb or not bossId then return nil end
    for _, b in ipairs(pb.bosses) do
        if b.id == bossId then return b end
    end
    return nil
end

function PrivateBoss.HasActivePost(s)
    local pb = PrivateBoss.Ensure(s)
    if not pb or not pb.activePost then return false end
    return (pb.activePost.expiresAt or 0) > absMinute(s)
end

function PrivateBoss.GetPendingRequests(s)
    local pb = PrivateBoss.Ensure(s)
    local out = {}
    if not pb then return out end
    for _, b in ipairs(pb.bosses) do
        if b.requestPending and not b.added then
            out[#out + 1] = b
        end
    end
    return out
end

function PrivateBoss.GetAddedBosses(s)
    local pb = PrivateBoss.Ensure(s)
    local out = {}
    if not pb then return out end
    for _, b in ipairs(pb.bosses) do
        if b.added then
            out[#out + 1] = b
        end
    end
    table.sort(out, function(a, b)
        local au = (a.unread or (a.inquiry and a.inquiry.stage ~= "declined" and a.inquiry.stage ~= "expired" and a.inquiry.stage ~= "agreed")) and 1 or 0
        local bu = (b.unread or (b.inquiry and b.inquiry.stage ~= "declined" and b.inquiry.stage ~= "expired" and b.inquiry.stage ~= "agreed")) and 1 or 0
        if au ~= bu then return au > bu end
        return (a.lastActiveAt or 0) > (b.lastActiveAt or 0)
    end)
    return out
end

function PrivateBoss.GetActiveInquiryBoss(s)
    local added = PrivateBoss.GetAddedBosses(s)
    for _, b in ipairs(added) do
        if b.inquiry and (b.inquiry.stage == "ask_take" or b.inquiry.stage == "ask_price" or b.inquiry.stage == "haggle") then
            return b
        end
    end
    return added[1]
end

function PrivateBoss.HasAlert(s)
    local pb = PrivateBoss.Ensure(s)
    if not pb then return false end
    for _, b in ipairs(pb.bosses) do
        if (not b.added and b.requestPending) or (b.added and b.unread) then
            return true
        end
    end
    return false
end

-- 单次周期判定的基础概率：紧贴名气（fm）成长，前期低名气慢热、中后期高名气频来客
function PrivateBoss.CalcRollChance(s, gameKey, styleId, bumpBonus)
    local fame = State.GetFame(s)
    local sk = (s and s.p1 and s.p1.skill and s.p1.skill[gameKey or "gold"]) or 5
    local netLv = Skills.GetLevel(s, "boss_network")
    local st = findStyle(styleId)

    local base = 0.06
    local fameTerm = clamp(fame, 0, 100) * 0.0034          -- 名气 8 -> +2.7%；名气 80 -> +27.2%
    local skillTerm = clamp(sk - 5, 0, 40) * 0.0022        -- 熟练度加成，最多 +8.8%
    local netTerm = netLv * 0.025                          -- 客源技能加成
    local raw = (base + fameTerm + skillTerm + netTerm + (bumpBonus or 0)) * (st.rollMul or 1.0)
    local chance = clamp(raw, 0.06, 0.62)
    return chance, {
        fame = fame,
        skill = sk,
        netLv = netLv,
        styleMul = st.rollMul or 1.0,
    }
end

function PrivateBoss.CreatePost(s, gameKey, styleId, rng)
    local pb = PrivateBoss.Ensure(s)
    if not pb or not s or s.phase ~= 1 then return false, "状态异常" end
    local absNow = absMinute(s)
    if pb.activePost and (pb.activePost.expiresAt or 0) > absNow then
        State.Toast("水吧论坛已有招单帖在线中，点「顶帖续热」即可")
        return false, "已有在线贴"
    end
    local gCfg = Games.Get(gameKey or "gold")
    if not gCfg then return false, "游戏无效" end
    local st = findStyle(styleId)
    local cost = st.cost or 0
    local enCost = st.en or 3
    if (s.cash or 0) < cost then
        State.Toast(string.format("发【%s】需要水吧推广费 ¥%d", st.name, cost))
        return false, "现金不足"
    end
    if ((s.p1.st and s.p1.st.en) or 0) < enCost then
        State.Toast(string.format("编辑水吧招单帖需要 %d 点精力", enCost))
        return false, "精力不足"
    end

    if cost > 0 then
        s.cash = s.cash - cost
        State.RecordExpense(s, cost, "other")
    end
    s.p1.st.en = State.Clamp((s.p1.st.en or 0) - enCost)

    pb.postHistoryCount = (pb.postHistoryCount or 0) + 1
    pb.lastPostAt = absNow
    pb.activePost = {
        uid = pb.postHistoryCount,
        gameKey = gCfg.key,
        gameShort = gCfg.short,
        styleId = st.id,
        styleName = st.name,
        postedAt = absNow,
        expiresAt = absNow + (st.durationMin or 600),
        nextRollAt = absNow + PrivateBoss.ROLL_INTERVAL_MIN, -- 绝不发帖瞬间判定！
        nextBumpAt = absNow + 180,
        bumpCount = 0,
        bumpBonus = 0,
        rollCount = 0,
        views = rng and rng:Int(18, 42) or 26,
        replies = 0,
        bossTriggered = 0,
    }
    Audio.Play("wb_upgrade")
    State.AddDailyStat(s, "tiebaPosts", 1)
    State.Float("水吧招单已发!", "cyan")
    State.Toast(string.format("已在水吧发布《%s》%s！每%d分按名气判定一次私人老板",
        gCfg.short, st.name, PrivateBoss.ROLL_INTERVAL_MIN))
    State.AddLog(s, string.format("水吧发布《%s》%s招单", gCfg.short, st.name))
    State.Bump(s)
    return true, pb.activePost
end

function PrivateBoss.BumpPost(s, rng)
    local pb = PrivateBoss.Ensure(s)
    if not pb or not pb.activePost then
        State.Toast("当前没有在线的水吧招单帖")
        return false
    end
    local absNow = absMinute(s)
    local post = pb.activePost
    if (post.expiresAt or 0) <= absNow then
        pb.activePost = nil
        State.Toast("招单帖已沉帖过期，重新发一帖吧")
        return false
    end
    if absNow < (post.nextBumpAt or 0) then
        local rem = (post.nextBumpAt or 0) - absNow
        State.Toast(string.format("刚顶过贴啦，%d分钟后再来盖楼顶贴", rem))
        return false
    end
    if (s.cash or 0) < 5 or ((s.p1.st and s.p1.st.en) or 0) < 1 then
        State.Toast("顶帖续热需要 ¥5 + 1点精力")
        return false
    end
    s.cash = s.cash - 5
    State.RecordExpense(s, 5, "other")
    s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 1)
    post.expiresAt = post.expiresAt + 180
    post.nextBumpAt = absNow + 180
    post.bumpCount = (post.bumpCount or 0) + 1
    post.bumpBonus = math.min(0.12, (post.bumpBonus or 0) + 0.04)
    post.replies = (post.replies or 0) + (rng and rng:Int(2, 5) or 3)
    post.views = (post.views or 0) + (rng and rng:Int(24, 58) or 35)
    Audio.Play("wb_click")
    State.Float("顶帖 +3h曝光!", "gold")
    State.Toast("顶帖盖楼成功！在线延长 3 小时、引客率小幅提升")
    State.Bump(s)
    return true
end

local function buildInquiryForBoss(s, tpl, gameKey, styleId, trust, rng)
    local specs = ORDER_SPECS[gameKey] or ORDER_SPECS.gold
    local specIdx = rng and rng:Int(1, #specs) or 1
    local spec = specs[specIdx] or specs[1]
    local gCfg = Games.Get(gameKey)
    local fame = State.GetFame(s)
    local st = findStyle(styleId)

    local boomMul = 1.0
    if Market and Market.GetGameBoom then
        local bm = Market.GetGameBoom(s, gameKey)
        if type(bm) == "number" and bm > 0 then boomMul = bm end
    end
    local fameMul = 1.0 + clamp(fame, 0, 100) * 0.0022
    local whaleExtra = ((rng and rng:Next() or 0.5) < (0.16 + (st.whaleBias or 0) + fame * 0.002)) and 1.18 or 1.0

    local fairPrice = math.max(36, math.floor((spec.basePay or 68) * boomMul * fameMul * whaleExtra + 0.5))
    local qLow  = math.max(28, math.floor(fairPrice * 0.88 + 0.5))
    local qMid  = math.max(qLow + 6, math.floor(fairPrice * 1.04 + 0.5))
    local qHigh = math.max(qMid + 8, math.floor(fairPrice * 1.28 + 0.5))

    local trustMul = 1.0 + clamp(trust or 10, 0, 100) * 0.0012
    local budgetMax = math.max(qMid, math.floor(fairPrice * (tpl.budgetMul or 1.15) * trustMul + 0.5))
    local absNow = absMinute(s)
    local noDep = (trust or 0) >= 45
    return {
        gameKey = gameKey,
        gameShort = (gCfg and gCfg.short) or gameKey,
        title = spec.title,
        duration = spec.duration or 60,
        diff = spec.diff or 0.02,
        fairPrice = fairPrice,
        budgetMax = budgetMax,
        qLow = qLow,
        qMid = qMid,
        qHigh = qHigh,
        quotedPrice = nil,
        counterPrice = nil,
        agreedPrice = nil,
        depositFree = noDep,
        stage = "ask_take", -- "ask_take" | "ask_price" | "haggle" | "agreed" | "declined" | "expired"
        createdAt = absNow,
        expiresAt = absNow + 240,
    }
end

local function pickBossTemplate(pb, gameKey, rng)
    local used = {}
    for _, b in ipairs(pb.bosses) do
        used[b.tplId] = b
    end
    local freshPref, freshAny = {}, {}
    for _, tpl in ipairs(PrivateBoss.TEMPLATES) do
        if not used[tpl.tplId] then
            if tpl.prefGames and tpl.prefGames[gameKey] then
                freshPref[#freshPref + 1] = tpl
            end
            freshAny[#freshAny + 1] = tpl
        end
    end
    local pool = (#freshPref > 0) and freshPref or freshAny
    if #pool > 0 then
        local idx = rng and rng:Int(1, #pool) or 1
        return pool[idx] or pool[1], nil
    end
    -- 8 位老板皆已有存档记录时，挑一位当前闲置的旧老板回归联系
    local idle = {}
    for _, b in ipairs(pb.bosses) do
        if not b.seriesUid and (not b.requestPending) and ((not b.inquiry) or b.inquiry.stage == "agreed" or b.inquiry.stage == "declined" or b.inquiry.stage == "expired") then
            idle[#idle + 1] = b
        end
    end
    if #idle > 0 then
        local chosen = idle[rng and rng:Int(1, #idle) or 1]
        for _, tpl in ipairs(PrivateBoss.TEMPLATES) do
            if tpl.tplId == chosen.tplId then return tpl, chosen end
        end
    end
    return nil, nil
end

local function triggerBossLead(s, post, rng)
    local pb = PrivateBoss.Ensure(s)
    if not pb then return nil end
    local pendingCnt = #PrivateBoss.GetPendingRequests(s)
    if pendingCnt >= PrivateBoss.MAX_PENDING_REQ then return nil end

    local tpl, existing = pickBossTemplate(pb, post.gameKey, rng)
    if not tpl then return nil end

    local absNow = absMinute(s)
    local gCfg = Games.Get(post.gameKey)
    local inq = buildInquiryForBoss(s, tpl, post.gameKey, post.styleId, existing and existing.trust or 12, rng)

    if existing then
        existing.unread = true
        existing.lastActiveAt = absNow
        existing.inquiry = inq
        if not existing.added then
            existing.requestPending = true
            existing.requestFrom = string.format("水吧「%s」回帖加你", gCfg and gCfg.short or "搬砖区")
            existing.requestMsg = string.format("看到你的【%s】贴，有个%s私单聊聊报价？",
                post.styleName or "招单贴", inq.gameShort)
        else
            appendBossChat(existing, "npc", string.format("「又刷到你《%s》贴，新开【%s】接不接？」",
                inq.gameShort, inq.title))
        end
        post.bossTriggered = (post.bossTriggered or 0) + 1
        Audio.Play("wb_phone")
        State.Toast(existing.added
            and string.format("企聊私客【%s】又发来《%s》私单询价！", existing.name, inq.gameShort)
            or  string.format("水吧来客！私人老板【%s】请求加你企聊好友", existing.name))
        State.Bump(s)
        return existing
    end

    if #pb.bosses >= PrivateBoss.MAX_ADDED_BOSSES + 2 then
        -- 清理最旧未加/已过期的冷门记录
        for bi = #pb.bosses, 1, -1 do
            local rb = pb.bosses[bi]
            if not rb.added and not rb.requestPending then
                table.remove(pb.bosses, bi)
                break
            end
        end
    end

    pb.seq = (pb.seq or 0) + 1
    local boss = {
        id = "pb_" .. tostring(pb.seq),
        tplId = tpl.tplId,
        name = tpl.name,
        role = tpl.role,
        portrait = tpl.portrait,
        personality = tpl.personality,
        personalityTag = tpl.personalityTag,
        trust = 12,
        completedCount = 0,
        added = false,
        requestPending = true,
        unread = true,
        requestFrom = string.format("来自水吧《%s》招单帖", inq.gameShort),
        requestMsg = string.format("看到你贴，我《%s》有个【%s】私单，多钱能做？",
            inq.gameShort, inq.title),
        createdAt = absNow,
        lastActiveAt = absNow,
        nextRevisitAt = absNow + 720,
        chatLogs = {},
        inquiry = inq,
    }
    pb.bosses[#pb.bosses + 1] = boss
    post.bossTriggered = (post.bossTriggered or 0) + 1
    Audio.Play("wb_phone")
    State.Toast(string.format("水吧来客！私人老板【%s】请求加你企聊好友", boss.name))
    State.AddLog(s, string.format("水吧招单引来私人老板【%s】加企聊", boss.name))
    State.Bump(s)
    return boss
end

function PrivateBoss.TickMinute(s, rng)
    local pb = PrivateBoss.Ensure(s)
    if not pb or not s or s.phase ~= 1 then return end
    local absNow = absMinute(s)

    -- 1) 清理超时未谈妥的私人老板询单
    for _, b in ipairs(pb.bosses) do
        local inq = b.inquiry
        if inq and (inq.stage == "ask_take" or inq.stage == "ask_price" or inq.stage == "haggle") then
            if absNow > (inq.expiresAt or 0) then
                inq.stage = "expired"
                b.unread = false
                if b.requestPending and not b.added then
                    b.requestPending = false
                elseif b.added then
                    appendBossChat(b, "npc", "「好像在忙？这单先找别人，下次聊。」")
                end
            end
        end
    end

    -- 2) 水吧论坛在线帖子周期性按「名气」判定（每 45 分钟判 1 次）
    local post = pb.activePost
    if post then
        if absNow >= (post.expiresAt or 0) then
            pb.activePost = nil
            State.AddLog(s, string.format("水吧《%s》招单帖已自然沉帖结束", post.gameShort or "搬砖"))
            State.Bump(s)
        elseif absNow >= (post.nextRollAt or 0) then
            post.nextRollAt = absNow + PrivateBoss.ROLL_INTERVAL_MIN
            post.rollCount = (post.rollCount or 0) + 1
            post.views = (post.views or 0) + (rng and rng:Int(14, 38) or 22) + math.floor(State.GetFame(s) * 0.4)
            if (rng and rng:Next() or 0.5) < 0.55 then
                post.replies = (post.replies or 0) + 1
            end
            local chance = PrivateBoss.CalcRollChance(s, post.gameKey, post.styleId, post.bumpBonus or 0)
            local roll = rng and rng:Next() or 0.5
            if roll < chance then
                triggerBossLead(s, post, rng)
            end
        end
    end

    -- 3) 已成交建立信赖的私人老板周期性老客回头（不用水吧论坛再刷也偶发复购）
    for _, b in ipairs(pb.bosses) do
        if not b.seriesUid and b.added and (b.trust or 0) >= 24 and absNow >= (b.nextRevisitAt or 0) then
            b.nextRevisitAt = absNow + PrivateBoss.REVISIT_INTERVAL_MIN
            local idle = (not b.inquiry) or (b.inquiry.stage == "agreed") or (b.inquiry.stage == "declined") or (b.inquiry.stage == "expired")
            if idle then
                local chance = clamp(0.08 + State.GetFame(s) * 0.0025 + (b.trust or 0) * 0.0018, 0.08, 0.42)
                if (rng and rng:Next() or 0.9) < chance then
                    local tpl = nil
                    for _, t in ipairs(PrivateBoss.TEMPLATES) do
                        if t.tplId == b.tplId then tpl = t; break end
                    end
                    tpl = tpl or PrivateBoss.TEMPLATES[1]
                    local prefList = {}
                    for gk, ok in pairs(tpl.prefGames or {}) do
                        if ok then prefList[#prefList + 1] = gk end
                    end
                    local gk = (#prefList > 0) and prefList[rng and rng:Int(1, #prefList) or 1] or "gold"
                    local inq = buildInquiryForBoss(s, tpl, gk, "free", b.trust, rng)
                    b.inquiry = inq
                    b.unread = true
                    b.lastActiveAt = absNow
                    appendBossChat(b, "npc", string.format("「老弟在吧？上次配合挺稳，这次《%s》【%s】私单还接不？」",
                        inq.gameShort, inq.title))
                    Audio.Play("wb_phone")
                    State.Toast(string.format("回头客【%s】企聊发来《%s》新私单！", b.name, inq.gameShort))
                    State.Bump(s)
                end
            end
        end
    end
end

function PrivateBoss.AcceptFriend(s, bossId)
    local pb = PrivateBoss.Ensure(s)
    local b = PrivateBoss.GetBoss(s, bossId)
    if not pb or not b then return false end
    local absNow = absMinute(s)
    b.added = true
    b.requestPending = false
    b.unread = true
    b.lastActiveAt = absNow
    if #(b.chatLogs or {}) == 0 then
        appendBossChat(b, "sys", "你已通过水吧私客验证，可以开始谈单报价")
    end
    local inq = b.inquiry
    if inq and inq.stage == "ask_take" then
        local depNote = inq.depositFree and "老客互信免押金" or string.format("成交按¥%d成退败赔押金", math.floor(inq.fairPrice * 0.15))
        appendBossChat(b, "npc", string.format("「你好！《%s》【%s】约%d分，接不接、报价多少？（%s）」",
            inq.gameShort, inq.title, inq.duration or 60, depNote))
    end
    Audio.Play("wb_bigdrop")
    State.Toast(string.format("已加【%s】为企聊好友，请在聊天中确认接单并报价！", b.name))
    State.Bump(s)
    return true
end

function PrivateBoss.IgnoreFriend(s, bossId)
    local pb = PrivateBoss.Ensure(s)
    if not pb then return false end
    for i, b in ipairs(pb.bosses) do
        if b.id == bossId then
            if b.added then
                b.requestPending = false
                b.unread = false
            else
                table.remove(pb.bosses, i)
            end
            Audio.Play("wb_click")
            State.Toast("已礼貌回绝该老板的好友申请")
            State.Bump(s)
            return true
        end
    end
    return false
end

function PrivateBoss.AnswerTake(s, bossId, accept)
    local b = PrivateBoss.GetBoss(s, bossId)
    if not b or not b.inquiry then return false end
    local inq = b.inquiry
    if inq.stage ~= "ask_take" then return false end
    b.lastActiveAt = absMinute(s)
    if accept then
        inq.stage = "ask_price"
        appendBossChat(b, "me", string.format("「接！老板，《%s》这单我熟得很，你看我报个价？」", inq.gameShort))
        appendBossChat(b, "npc", string.format("「行！爽快点，你说个实价，合适咱就立刻定下来。」"))
        Audio.Play("wb_click")
        State.Toast("请在下方三档中向老板报价！")
    else
        inq.stage = "declined"
        b.unread = false
        appendBossChat(b, "me", "「老板不好意思，手头正忙排不开，下回再接！」")
        appendBossChat(b, "npc", "「没事，下次得空再联系。」")
        Audio.Play("wb_click")
        State.Toast("已婉拒本笔私单")
    end
    State.Bump(s)
    return true
end

function PrivateBoss.CanOfferSeries(s, b)
    if not b or not b.added or b.seriesUid or (b.trust or 0) < 24 or (b.completedCount or 0) < 1
        or not b.inquiry or not b.inquiry.qLow or absMinute(s) > (b.inquiry.expiresAt or 0)
        or b.inquiry.stage ~= "ask_take" or s.phase ~= 1 then return false end
    for _, o in ipairs((s.p1.crew or {}).acceptedOrders or {}) do
        if o.seriesDay or o.privateBossId == b.id then return false end
    end
    return true
end

local function confirmDeal(s, b, price, series)
    local Crew = require("phase1/Crew")
    local cr = Crew.Ensure(s)
    if not cr then return false, "订单系统异常" end
    if #(cr.acceptedOrders or {}) >= 3 then
        State.Toast("「我的订单」已满3单，打完一单再接")
        return false, "订单已满"
    end
    local inq = b.inquiry
    local dep = (series or inq.depositFree) and 0 or math.max(8, math.floor(price * 0.15 + 0.5))
    if (s.cash or 0) < dep then
        State.Toast(string.format("与老板拍板此单需押 ¥%d（成退败赔），手头现金不足！", dep))
        return false, "押金不足"
    end
    if dep > 0 then
        s.cash = s.cash - dep
    end

    local absNow = absMinute(s)
    cr.orderSeq = (cr.orderSeq or 0) + 1
    local acceptedOrd = {
        uid = cr.orderSeq,
        gameKey = inq.gameKey,
        gameShort = inq.gameShort,
        title = inq.title,
        tier = (price >= inq.qHigh) and "whale" or "normal",
        tierTag = "私人老板",
        senderId = b.id,
        senderName = b.name,
        sourceTag = "私单·" .. b.name,
        isPrivateBoss = true,
        privateBossId = b.id,
        deposit = dep,
        bossPay = price,
        duration = inq.duration or 60,
        baseWinRate = clamp(0.84 - (inq.diff or 0) + ((b.trust or 10) >= 35 and 0.03 or 0), 0.68, 0.92),
        diff = inq.diff or 0.02,
        status = "waiting",
        runner = nil,
        elapsed = 0,
        acceptedAt = absNow,
        deadlineMin = absNow + math.max(210, (inq.duration or 60) * 3),
    }
    if series then
        acceptedOrd.seriesDay = 1
        acceptedOrd.seriesRate = acceptedOrd.baseWinRate
        acceptedOrd.opensAt = absNow
        acceptedOrd.deadlineMin = absNow + 720
        b.seriesUid = acceptedOrd.uid
    end
    cr.acceptedOrders[#cr.acceptedOrders + 1] = acceptedOrd
    cr.unreadOrder = true

    inq.stage = "agreed"
    inq.agreedPrice = price
    b.unread = false
    b.lastActiveAt = absNow

    if series then
        appendBossChat(b, "npc", "「三天每天一单，按时开工，做满再多给一单钱。」")
    else
        appendBossChat(b, "npc", string.format("「妥了！就按 ¥%d 定下，%s，打完记得来领钱！」",
            price, dep > 0 and ("押¥" .. dep .. "保底") or "老熟人免押金"))
    end
    Audio.Play("wb_bigdrop")
    State.Float(string.format("私单成交 ¥%d!", price), "gold")
    State.Toast(string.format("与【%s】谈妥私单【%s】¥%d！已入「订单」", b.name, inq.title, price))
    State.AddLog(s, string.format("水吧私客【%s】谈成《%s》¥%d", b.name, inq.title, price))
    State.Bump(s)
    return true, acceptedOrd
end

function PrivateBoss.SignSeries(s, bossId)
    local b = PrivateBoss.GetBoss(s, bossId)
    if not PrivateBoss.CanOfferSeries(s, b) then return false end
    return confirmDeal(s, b, b.inquiry.qLow, true)
end

-- A reserved slot survives overnight. Only the original accepted order carries
-- the schedule; never enqueue a second copy from the runner's work snapshot.
function PrivateBoss.ResolveSeries(s, ord, won, runner)
    if not ord or not ord.seriesDay then return end
    local b = PrivateBoss.GetBoss(s, ord.privateBossId)
    if not b or b.seriesUid ~= ord.uid then return end
    b.seriesUid = nil
    if not won then
        appendBossChat(b, "npc", "「剩下的单先停了，前面的照付。」")
        State.AddLog(s, b.name .. "的三日约中止")
    elseif ord.seriesDay == 3 then
        local extra = ord.bossPay
        s.cash = s.cash + extra
        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + extra
        State.RecordIncome(s, extra, "boost")
        b.seriesDone = (b.seriesDone or 0) + 1
        appendBossChat(b, "npc", "「三单齐了，尾款 ¥" .. extra .. " 到账！」")
        State.AddLog(s, b.name .. "三日约尾款 +¥" .. extra)
        State.Toast("三日约完成，另收尾款 ¥" .. extra)
    else
        local cr = s.p1.crew
        cr.orderSeq = cr.orderSeq + 1
        ord.uid = cr.orderSeq
        ord.seriesDay = ord.seriesDay + 1
        ord.opensAt = ord.acceptedAt + (ord.seriesDay - 1) * 1440
        ord.deadlineMin = ord.opensAt + 720
        ord.status, ord.elapsed, ord.runner = "reserved", 0, nil
        ord.baseWinRate = ord.seriesRate
        ord.preferred = runner
        ord.manualClear = nil
        cr.acceptedOrders[#cr.acceptedOrders + 1] = ord
        b.seriesUid = ord.uid
        local m = runner ~= "self" and require("phase1/Crew").GetMember(s, runner)
        appendBossChat(b, "npc", string.format("「第%d天 %02d:%02d 还有一单，最好还是%s来。」",
            ord.opensAt // 1440, (ord.opensAt // 60) % 24, ord.opensAt % 60, m and m.name or "你"))
        return
    end
    b.inquiry = nil
    return won and ord.seriesDay == 3 and ord.bossPay or 0
end

function PrivateBoss.EndSeriesOnHandover(s)
    local cr = s.p1 and s.p1.crew
    if not cr then return end
    for i = #(cr.acceptedOrders or {}), 1, -1 do
        local o = cr.acceptedOrders[i]
        if o.seriesDay then
            local b = PrivateBoss.GetBoss(s, o.privateBossId)
            if b then b.seriesUid, b.inquiry = nil, nil end
            for _, m in ipairs(cr.members or {}) do
                if m.activeOrder and m.activeOrder.uid == o.uid then m.activeOrder = nil end
            end
            for j = #(s.p1.windows or {}), 1, -1 do
                if s.p1.windows[j].managedByCrewOrder == o.uid then
                    table.remove(s.p1.windows, j)
                    require("phase1/Work").SyncLegacyActivity(s)
                end
            end
            table.remove(cr.acceptedOrders, i)
            State.AddLog(s, "接管网吧，剩余三日约协商取消，已结佣金保留")
        end
    end
end

function PrivateBoss.SubmitQuote(s, bossId, tier, rng)
    local b = PrivateBoss.GetBoss(s, bossId)
    if not b or not b.inquiry or b.inquiry.stage ~= "ask_price" then return false end
    local inq = b.inquiry
    local price = (tier == "low" and inq.qLow) or ((tier == "high") and inq.qHigh) or inq.qMid
    inq.quotedPrice = price
    b.lastActiveAt = absMinute(s)
    appendBossChat(b, "me", string.format("「这单稳稳帮你搞定，报价 ¥%d，你看咋样？」", price))

    local fame = State.GetFame(s)
    local tpl = nil
    for _, t in ipairs(PrivateBoss.TEMPLATES) do
        if t.tplId == b.tplId then tpl = t; break end
    end
    local patience = (tpl and tpl.patience) or 0.60
    local netBonus = Skills.GetLevel(s, "boss_network") * 0.04
    local fameAcceptBonus = clamp(fame, 0, 100) * 0.0025

    if price <= inq.fairPrice * 1.06 then
        local ok = confirmDeal(s, b, price)
        if not ok then
            table.remove(b.chatLogs, #b.chatLogs)
        end
        return ok
    elseif price <= inq.budgetMax then
        local passChance = clamp(patience - 0.18 + fameAcceptBonus + netBonus, 0.20, 0.88)
        if (rng and rng:Next() or 0.6) < passChance then
            local ok = confirmDeal(s, b, price)
            if not ok then table.remove(b.chatLogs, #b.chatLogs) end
            return ok
        else
            local cp = math.max(inq.qLow, math.min(price - 4, math.floor((inq.fairPrice * 1.02 + price) * 0.49 + 0.5)))
            inq.counterPrice = cp
            inq.stage = "haggle"
            appendBossChat(b, "npc", string.format("「¥%d 小贵了点呀，按 ¥%d 咱直接成交行不？」", price, cp))
            Audio.Play("wb_click")
            State.Toast(string.format("老板还价 ¥%d！决定成交还是坚持原价", cp))
            State.Bump(s)
            return true, "haggle"
        end
    else
        local highRoll = (rng and rng:Next() or 0.8)
        if highRoll < (0.28 + fameAcceptBonus + netBonus) then
            local cp = math.max(inq.qLow, math.floor((inq.fairPrice + inq.budgetMax) * 0.5 + 0.5))
            inq.counterPrice = cp
            inq.stage = "haggle"
            appendBossChat(b, "npc", string.format("「太狠了…最多给 ¥%d，行就接。」", cp))
            Audio.Play("wb_click")
            State.Toast(string.format("老板还价 ¥%d", cp))
            State.Bump(s)
            return true, "haggle"
        else
            inq.stage = "declined"
            b.unread = false
            appendBossChat(b, "npc", string.format("「¥%d 超预算了，我再去问别家。」", price))
            Audio.Play("wb_alert")
            State.Toast("报价过高被谢绝！高名气更好抬价")
            State.Bump(s)
            return true, "declined"
        end
    end
end

function PrivateBoss.ResolveHaggle(s, bossId, acceptCounter, rng)
    local b = PrivateBoss.GetBoss(s, bossId)
    if not b or not b.inquiry or b.inquiry.stage ~= "haggle" then return false end
    local inq = b.inquiry
    b.lastActiveAt = absMinute(s)
    if acceptCounter then
        local cp = inq.counterPrice or inq.qMid
        appendBossChat(b, "me", string.format("「行！交个朋友，按老板说的 ¥%d 直接给你安排！」", cp))
        local ok = confirmDeal(s, b, cp)
        if not ok then table.remove(b.chatLogs, #b.chatLogs) end
        return ok
    else
        local qp = inq.quotedPrice or inq.qHigh
        appendBossChat(b, "me", string.format("「老板实在低不了，保质保量按原价 ¥%d 接，行不？」", qp))
        local fame = State.GetFame(s)
        local winChance = clamp(0.18 + fame * 0.0035 + Skills.GetLevel(s, "boss_network") * 0.04, 0.18, 0.65)
        if (rng and rng:Next() or 0.7) < winChance then
            local ok = confirmDeal(s, b, qp)
            if not ok then table.remove(b.chatLogs, #b.chatLogs) end
            return ok
        else
            inq.stage = "declined"
            b.unread = false
            appendBossChat(b, "npc", "「那还是算了，下次有缘再找你打。」")
            Audio.Play("wb_alert")
            State.Toast("老板觉得谈不拢散伙了")
            State.Bump(s)
            return true, "declined"
        end
    end
end

function PrivateBoss.OnOrderResolved(s, orderObj, won, rng)
    if not s or not orderObj or not orderObj.privateBossId then return end
    local b = PrivateBoss.GetBoss(s, orderObj.privateBossId)
    if not b then return end
    local absNow = absMinute(s)
    b.lastActiveAt = absNow
    b.nextRevisitAt = absNow + (won and 360 or 900)
    b.unread = true
    if won then
        b.completedCount = (b.completedCount or 0) + 1
        b.trust = clamp((b.trust or 12) + 14, 0, 100)
        State.AddFame(s, 1)
        appendBossChat(b, "npc", string.format("「这单效率真稳！给你点个赞（信任%d · 下单%s）！」",
            math.floor(b.trust), b.trust >= 45 and "免押金" or "优先找你"))
    else
        b.trust = clamp((b.trust or 12) - 18, 0, 100)
        appendBossChat(b, "npc", "「这把翻车有点难受……下次打私单得多留心啊。」")
    end
end

return PrivateBoss
