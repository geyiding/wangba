-- ============================================================================
-- Skills: 生活生存 / 搬砖技艺 / 人脉经营 三系纯技能点养成 + 24项成就里程碑
--   * 彻底取消金币直买，技能点严格由「成就/里程碑」达成领取，服务 20 小时中长线成长
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local Skills = {}

Skills.CATEGORIES = {
    { id = "life",   name = "生活" },
    { id = "work",   name = "搬砖" },
    { id = "social", name = "人脉" },
}

-- 20小时长线加点曲线：Lv.1=1点, Lv.2=2点, Lv.3=3点, Lv.4=5点, Lv.5=8点
Skills.POINT_COSTS = { 1, 2, 3, 5, 8 }

Skills.DEFS = {
    -- ---------------- 生活生存 (life) ----------------
    {
        id = "iron_body",
        cat = "life",
        name = "熬夜养生术",
        maxLv = 5,
        desc = "调匀通宵节奏，降低挂机耗精与熬夜伤身。",
        effShort = function(lv) return string.format("耗精-%d%%·熬夜-%d%%", lv * 4, lv * 10) end,
    },
    {
        id = "iron_stomach",
        cat = "life",
        name = "挂壁铁胃",
        maxLv = 5,
        desc = "放大吃喝饱腹与心情回复，减缓饥饿下滑。",
        effShort = function(lv) return string.format("吃喝+%d%%·耐饿+%d%%", lv * 8, lv * 5) end,
    },
    {
        id = "frugal_living",
        cat = "life",
        name = "精打细算",
        maxLv = 5,
        desc = "吧台咸鱼打折，且扩大拍卖仓库与顶班底薪。",
        effShort = function(lv) return string.format("折-%d%%·仓+%d·顶+%d%%", lv * 4, lv * 10, lv * 4) end,
    },
    {
        id = "fast_recovery",
        cat = "life",
        name = "深度回血术",
        maxLv = 5,
        desc = "睡醒多回健康心情，减轻吵闹并稳住夜班奇葩客。",
        effShort = function(lv) return string.format("醒+健%d心%d·夜稳+%d%%", lv * 3, lv * 4, lv * 4) end,
    },

    -- ---------------- 搬砖技艺 (work) ----------------
    {
        id = "apm_master",
        cat = "work",
        name = "极速手速流",
        maxLv = 5,
        desc = "抬高刷金、秒抢短ID胜率与夜班秒修机台速度。",
        effShort = function(lv) return string.format("刷金+%d%%·抢修+%d%%", lv * 6, lv * 6) end,
    },
    {
        id = "macro_ops",
        cat = "work",
        name = "多开控场术",
        maxLv = 5,
        desc = "压低多开防封，提升靓号/初始号批抢与养号溢价。",
        effShort = function(lv) return string.format("防封+%d%%·养号+%d%%", lv * 10, lv * 5) end,
    },
    {
        id = "rank_carry",
        cat = "work",
        name = "巅峰带飞意识",
        maxLv = 5,
        desc = "提高农药单与水友赛胜率，并抬升单价。",
        effShort = function(lv) return string.format("胜率+%.1f%%·佣金+%d%%", lv * 2.5, lv * 5) end,
    },
    {
        id = "market_sense",
        cat = "work",
        name = "盘口嗅觉",
        maxLv = 5,
        desc = "减易金阁与拍卖行交易税，抬高拆包验盘识真率。",
        effShort = function(lv) return string.format("手续费-%d%%·验盘+%d%%", lv * 1, lv * 10) end,
    },

    -- ---------------- 人脉经营 (social) ----------------
    {
        id = "sweet_talk",
        cat = "social",
        name = "网吧社牛话术",
        maxLv = 5,
        desc = "聊天请客涨好感，并大幅提升夜班调解与底薪。",
        effShort = function(lv) return string.format("好感+%d%%·夜调+%d%%", lv * 15, lv * 7) end,
    },
    {
        id = "team_leader",
        cat = "social",
        name = "小队带队统筹",
        maxLv = 5,
        desc = "提升手下小弟打单速度、胜率与老板单价。",
        effShort = function(lv) return string.format("队胜+%.1f%%速+%d%%价+%d%%", lv * 2.5, lv * 6, lv * 5) end,
    },
    {
        id = "boss_network",
        cat = "social",
        name = "大老板客源网",
        maxLv = 5,
        desc = "缩短断单空窗，抬高肥单与靓号/拍卖包圆溢价。",
        effShort = function(lv) return string.format("断单-%d%%·包圆+%d%%", lv * 6, lv * 6) end,
    },
    {
        id = "abiao_shield",
        cat = "social",
        name = "江湖防坑眼光",
        maxLv = 5,
        desc = "防阿彪冻卡、辨新游水军、看穿拍卖假消息与逃单。",
        effShort = function(lv) return string.format("避坑+%d%%·辨假+%d%%", lv * 15, lv * 12) end,
    },
}

local DEF_MAP = {}
for _, d in ipairs(Skills.DEFS) do
    DEF_MAP[d.id] = d
end

local function statVal(s, k)
    local st = s and s.p1 and s.p1.talents and s.p1.talents.stats
    return (st and st[k]) or 0
end

local function maxNpcOrVisitorTrust(s)
    local best = 0
    if s and s.npcs then
        for _, n in pairs(s.npcs) do
            if (n.trust or 0) > best then best = n.trust or 0 end
        end
    end
    if s and s.p1 and s.p1.crew and s.p1.crew.visitors then
        for _, v in pairs(s.p1.crew.visitors) do
            if (v.trust or 0) > best then best = v.trust or 0 end
        end
    end
    if s and s.p1 and s.p1.buddies then
        for _, b in pairs(s.p1.buddies) do
            if (b.trust or 0) > best then best = b.trust or 0 end
        end
    end
    return best
end

-- 24 项 20 小时贯通式里程碑成就（前期顺手拿点起步，中后期逐层攻坚）
Skills.MILESTONES = {
    { id = "m_round_3",    name = "初入网吧门",   desc = "累计完成 3 轮挂机或出货",     rewardPts = 1, target = 3,     get = function(s) return statVal(s, "roundsDone") end },
    { id = "m_cash_300",   name = "第一桶零花",   desc = "一阶段累计赚取 ¥300",         rewardPts = 1, target = 300,   get = function(s) return math.floor((s.p1 and s.p1.totalEarnedP1) or 0) end },
    { id = "m_self_1",     name = "首张亲手单",   desc = "亲自接打并交付 1 张订单",     rewardPts = 1, target = 1,     get = function(s) return statVal(s, "ordersSelfDone") end },
    { id = "m_mem_5",      name = "手速清卡顿",   desc = "为大厅老机手动清内存 5 次",   rewardPts = 1, target = 5,     get = function(s) return statVal(s, "memCleans") end },
    { id = "m_ev_3",       name = "见招拆招",     desc = "处理 3 次局内实况突发抉择",   rewardPts = 1, target = 3,     get = function(s) return statVal(s, "liveEvents") end },
    { id = "m_gold_30",    name = "金库初具规模", desc = "累计变现出售 30 万游戏币",    rewardPts = 2, target = 30,    get = function(s) return math.floor((s.p1 and s.p1.lifetimeGoldSold) or 0) end },
    { id = "m_round_18",   name = "夜班老油条",   desc = "累计完成 18 轮搬砖产出",      rewardPts = 2, target = 18,    get = function(s) return statVal(s, "roundsDone") end },
    { id = "m_day_5",      name = "站稳南城脚",   desc = "坚持营业或搬砖到第 5 天",     rewardPts = 2, target = 5,     get = function(s) return s.day or 1 end },
    { id = "m_trust_60",   name = "网吧自来熟",   desc = "任意人物好感度达到 60",       rewardPts = 2, target = 60,    get = function(s) return math.floor(maxNpcOrVisitorTrust(s)) end },
    { id = "m_flip_4",     name = "砍价老手",     desc = "二手捡漏台成功收货 4 件",     rewardPts = 2, target = 4,     get = function(s) return statVal(s, "flipsBought") end },
    { id = "m_self_8",     name = "金牌个人打手", desc = "亲自完成并交付 8 张订单",     rewardPts = 3, target = 8,     get = function(s) return statVal(s, "ordersSelfDone") end },
    { id = "m_crew_1",     name = "首位签约小弟", desc = "成功收服第 1 名网吧小弟",     rewardPts = 3, target = 1,     get = function(s) return (s.p1 and s.p1.crew and #(s.p1.crew.members or {})) or 0 end },
    { id = "m_red_1",      name = "撤离带出大红", desc = "在《八宝粥行动》摸出 1 次大红", rewardPts = 3, target = 1,   get = function(s) return math.max(statVal(s, "bigReds"), (s.achievements and s.achievements.big_red) and 1 or 0) end },
    { id = "m_fans_500",   name = "热门连麦主播", desc = "《暖心连麦》粉丝突破 500",    rewardPts = 3, target = 500,   get = function(s) return (s.p1 and s.p1.companionFans) or 0 end },
    { id = "m_cash_2500",  name = "小有家底",     desc = "一阶段累计赚取 ¥2,500",       rewardPts = 3, target = 2500,  get = function(s) return math.floor((s.p1 and s.p1.totalEarnedP1) or 0) end },
    { id = "m_round_60",   name = "百战熟练工",   desc = "累计完成 60 轮搬砖产出",      rewardPts = 4, target = 60,    get = function(s) return statVal(s, "roundsDone") end },
    { id = "m_tourn_2",    name = "夜场双冠王",   desc = "极速杯夜场水友赛夺冠 2 次",   rewardPts = 4, target = 2,     get = function(s) return math.max(statVal(s, "tournWins"), (s.p1 and s.p1.tournament and s.p1.tournament.titlesWon) or 0) end },
    { id = "m_day_20",     name = "南城常青树",   desc = "坚持奋斗至第 20 天",          rewardPts = 4, target = 20,    get = function(s) return s.day or 1 end },
    { id = "m_trust_90",   name = "铁杆过命交情", desc = "任意人物好感度达到 90",       rewardPts = 4, target = 90,    get = function(s) return math.floor(maxNpcOrVisitorTrust(s)) end },
    { id = "m_gold_200",   name = "职业倒金商",   desc = "累计变现出售 200 万游戏币",   rewardPts = 4, target = 200,   get = function(s) return math.floor((s.p1 and s.p1.lifetimeGoldSold) or 0) end },
    { id = "m_self_25",    name = "全区单王口碑", desc = "亲自完成并交付 25 张订单",    rewardPts = 5, target = 25,    get = function(s) return statVal(s, "ordersSelfDone") end },
    { id = "m_crew_3",     name = "四人核心班底", desc = "小队同时拥有 3 名签约小弟",   rewardPts = 5, target = 3,     get = function(s) return (s.p1 and s.p1.crew and #(s.p1.crew.members or {})) or 0 end },
    { id = "m_crew_ord20", name = "王牌派单工头", desc = "小弟累计完单交付 20 次",      rewardPts = 5, target = 20,    get = function(s) return statVal(s, "ordersCrewDone") end },
    { id = "m_cash_15000", name = "万元盘店大鳄", desc = "一阶段累计赚取 ¥15,000",      rewardPts = 6, target = 15000, get = function(s) return math.floor((s.p1 and s.p1.totalEarnedP1) or 0) end },
    { id = "m_shift_1",    name = "夜班代班小哥", desc = "在前台成功顶完 1 次夜班网管", rewardPts = 2, target = 1,     get = function(s) return statVal(s, "nightShiftsDone") end },
    { id = "m_shift_5",    name = "吧台定海神针", desc = "累计获得 3 次夜班 A/S 级好评", rewardPts = 4, target = 3,     get = function(s) return statVal(s, "nightShiftsGood") end },
    { id = "m_sniper_3",   name = "开服零秒手速", desc = "成功抢注 3 个短ID/靓号/初始号", rewardPts = 2, target = 3,    get = function(s) return statVal(s, "sniperWins") end },
    { id = "m_sniper_profit", name = "顶级号贩子", desc = "抢注转手累计净赚 ¥800",       rewardPts = 4, target = 800,   get = function(s) return math.floor(statVal(s, "sniperProfit")) end },
    { id = "m_auction_5",  name = "版本材料倒爷", desc = "拍卖行盈利出货完成 5 笔",     rewardPts = 2, target = 5,     get = function(s) return statVal(s, "auctionWins") end },
    { id = "m_auction_profit", name = "跨服黑市大户", desc = "拍卖倒爷累计净赚 ¥1,200",   rewardPts = 5, target = 1200,  get = function(s) return math.floor(statVal(s, "auctionProfit")) end },
    { id = "m_lily_5",         name = "贴心好男友",   desc = "累计和莉莉画画或见面 5 次",   rewardPts = 2, target = 5,     get = function(s) return (s.p1 and s.p1.girlfriend and s.p1.girlfriend.totalDone) or 0 end },
    { id = "m_lily_album",     name = "满册甜回忆",   desc = "收藏 8 张莉莉自拍或甜蜜CG",   rewardPts = 3, target = 8,     get = function(s) return (s.p1 and s.p1.girlfriend and s.p1.girlfriend.album and #s.p1.girlfriend.album) or 0 end },
}

local MILESTONE_MAP = {}
for _, m in ipairs(Skills.MILESTONES) do
    MILESTONE_MAP[m.id] = m
end

function Skills.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.talents = s.p1.talents or { pts = 0, levels = {}, claimedMilestones = {}, stats = {} }
    local tl = s.p1.talents
    tl.pts = tl.pts or 0
    tl.levels = tl.levels or {}
    tl.claimedMilestones = tl.claimedMilestones or {}
    tl.stats = tl.stats or {}
    return tl
end

function Skills.GetDef(id)
    return DEF_MAP[id]
end

function Skills.GetByCategory(cat)
    local out = {}
    for _, d in ipairs(Skills.DEFS) do
        if not cat or d.cat == cat then
            out[#out + 1] = d
        end
    end
    return out
end

function Skills.GetLevel(s, id)
    local tl = Skills.Ensure(s)
    if not tl then return 0 end
    local d = DEF_MAP[id]
    local maxLv = (d and d.maxLv) or 5
    return math.max(0, math.min(maxLv, math.floor(tl.levels[id] or 0)))
end

function Skills.GetTotalLevel(s, cat)
    local cur, maxSum = 0, 0
    for _, d in ipairs(Skills.DEFS) do
        if not cat or d.cat == cat then
            cur = cur + Skills.GetLevel(s, d.id)
            maxSum = maxSum + (d.maxLv or 5)
        end
    end
    return cur, maxSum
end

function Skills.AddStat(s, key, delta)
    local tl = Skills.Ensure(s)
    if not tl or not key then return 0 end
    local d = tonumber(delta) or 1
    tl.stats[key] = (tl.stats[key] or 0) + d
    State.AddDailyStat(s, key, d)
    return tl.stats[key]
end

function Skills.AddPoints(s, n)
    local tl = Skills.Ensure(s)
    local add = math.floor(tonumber(n) or 0)
    if not tl or add <= 0 then return 0 end
    tl.pts = (tl.pts or 0) + add
    return tl.pts
end

function Skills.GetUpgradeCost(s, id)
    local d = DEF_MAP[id]
    if not d then return 0 end
    local lv = Skills.GetLevel(s, id)
    local maxLv = d.maxLv or 5
    if lv >= maxLv then return 0 end
    return Skills.POINT_COSTS[lv + 1] or 8
end

function Skills.CanUpgrade(s, id)
    local d = DEF_MAP[id]
    local tl = Skills.Ensure(s)
    if not s or not s.p1 or not d or not tl then return false, "状态异常" end
    local lv = Skills.GetLevel(s, id)
    if lv >= (d.maxLv or 5) then
        return false, "已满级"
    end
    local needPts = Skills.GetUpgradeCost(s, id)
    if (tl.pts or 0) < needPts then
        return false, "需" .. needPts .. "点"
    end
    return true, nil
end

function Skills.HasUpgradeable(s, cat)
    if not s or s.phase ~= 1 then return false end
    for _, d in ipairs(Skills.DEFS) do
        if (not cat or d.cat == cat) and Skills.CanUpgrade(s, d.id) then
            return true
        end
    end
    return false
end

function Skills.FormatProgressLine(def, lv)
    if not def or not def.effShort then return "" end
    local maxLv = def.maxLv or 5
    local n = math.max(0, math.min(maxLv, math.floor(lv or 0)))
    if n <= 0 then
        return "未习得 · 下级：" .. def.effShort(1)
    elseif n >= maxLv then
        return "已满级：" .. def.effShort(maxLv)
    else
        return "当前：" .. def.effShort(n) .. " -> " .. def.effShort(n + 1)
    end
end

function Skills.Upgrade(s, id)
    local ok, reason = Skills.CanUpgrade(s, id)
    if not ok then
        State.Toast(reason == "已满级" and "该技能已达最高级" or ("技能点不足（" .. (reason or "") .. "），去「任务」领点数"))
        return false
    end
    local d = DEF_MAP[id]
    local tl = Skills.Ensure(s)
    local ptsCost = Skills.GetUpgradeCost(s, id)
    tl.pts = math.max(0, (tl.pts or 0) - ptsCost)
    local nextLv = Skills.GetLevel(s, id) + 1
    tl.levels[id] = nextLv
    State.AddDailyStat(s, "skillUpgrades", 1)
    Audio.Play("wb_bigdrop")
    State.Float(d.name .. " Lv." .. nextLv, "gold")
    State.Toast(string.format("%s 升至 Lv.%d（-%d技能点）", d.name, nextLv, ptsCost))
    State.AddLog(s, string.format("消耗 %d 技能点，【%s】升至 Lv.%d", ptsCost, d.name, nextLv))
    State.Bump(s)
    return true
end

-- ----------------------------------------------------------------------------
-- 成就 / 里程碑奖励领取系统
-- ----------------------------------------------------------------------------
function Skills.GetMilestoneStatus(s, m)
    local tl = Skills.Ensure(s)
    local cur = math.max(0, math.floor(m.get and m.get(s) or 0))
    local tgt = math.max(1, m.target or 1)
    local claimed = (tl and tl.claimedMilestones and tl.claimedMilestones[m.id] == true) or false
    local ready = (not claimed) and (cur >= tgt)
    return {
        cfg = m,
        cur = math.min(tgt, cur),
        rawCur = cur,
        target = tgt,
        claimed = claimed,
        ready = ready,
    }
end

function Skills.CountClaimableMilestones(s)
    if not s or s.phase ~= 1 then return 0, 0 end
    local readyCnt, claimedCnt = 0, 0
    for _, m in ipairs(Skills.MILESTONES) do
        local st = Skills.GetMilestoneStatus(s, m)
        if st.claimed then
            claimedCnt = claimedCnt + 1
        elseif st.ready then
            readyCnt = readyCnt + 1
        end
    end
    return readyCnt, claimedCnt
end

function Skills.GetSortedMilestones(s)
    local readyList, progList, doneList = {}, {}, {}
    for _, m in ipairs(Skills.MILESTONES) do
        local st = Skills.GetMilestoneStatus(s, m)
        if st.ready then
            readyList[#readyList + 1] = st
        elseif st.claimed then
            doneList[#doneList + 1] = st
        else
            progList[#progList + 1] = st
        end
    end
    local out = {}
    for _, v in ipairs(readyList) do out[#out + 1] = v end
    for _, v in ipairs(progList) do out[#out + 1] = v end
    for _, v in ipairs(doneList) do out[#out + 1] = v end
    return out
end

function Skills.GetMilestoneBonus(m)
    local pts = (m and m.rewardPts) or 1
    if pts >= 5 then
        return { xp = 45, fame = 6, lwTrust = 6, text = "+45历练·名气+6·老王+6情" }
    elseif pts == 4 then
        return { xp = 35, fame = 4, lwTrust = 4, text = "+35历练·名气+4·老王+4情" }
    elseif pts == 3 then
        return { xp = 25, fame = 3, lwTrust = 3, text = "+25历练·名气+3·老王+3情" }
    elseif pts == 2 then
        return { xp = 20, fame = 2, sqTrust = 2, text = "+20历练·名气+2·晚晴+2情" }
    else
        return { xp = 15, fame = 1, text = "+15历练·名气+1" }
    end
end

function Skills.ClaimMilestone(s, id)
    local m = MILESTONE_MAP[id]
    local tl = Skills.Ensure(s)
    if not m or not tl then return false end
    local st = Skills.GetMilestoneStatus(s, m)
    if st.claimed then
        State.Toast("该里程碑奖励已领取过")
        return false
    end
    if not st.ready then
        State.Toast(string.format("尚未达成（%d/%d）", st.cur, st.target))
        return false
    end
    tl.claimedMilestones[m.id] = true
    local pts = m.rewardPts or 1
    tl.pts = (tl.pts or 0) + pts
    local bonus = Skills.GetMilestoneBonus(m)
    s.p1.tasks = s.p1.tasks or {
        day = math.max(1, math.floor(tonumber(s.day) or 1)),
        dailyIds = {}, dailyClaimed = {}, dailyStats = {}, chestClaimed = false,
        xp = 0, claimedTiers = {}, shareDiscountPerPct = 0, effBonus = 0, totalDailyDone = 0,
    }
    s.p1.tasks.xp = (s.p1.tasks.xp or 0) + (bonus.xp or 15)
    if (bonus.fame or 0) > 0 then State.AddFame(s, bonus.fame) end
    if (bonus.sqTrust or 0) > 0 and s.p1.suwanqing then
        s.p1.suwanqing.trust = State.Clamp((s.p1.suwanqing.trust or 18) + bonus.sqTrust, 0, 100)
        if s.p1.suwanqing.trust >= 75 then s.p1.suwanqing.retainUnlocked = true end
    end
    if (bonus.lwTrust or 0) > 0 and s.npcs and s.npcs.laowang then
        s.npcs.laowang.trust = State.Clamp((s.npcs.laowang.trust or 15) + bonus.lwTrust, 0, 100)
    end
    Audio.Play("wb_bigdrop")
    State.Float(string.format("+%d技能点 +%d历练", pts, bonus.xp or 15), "gold")
    State.Toast(string.format("领【%s】：+%d技能点 %s", m.name, pts, bonus.text))
    State.AddLog(s, string.format("达成里程碑【%s】，获 +%d 技能点与 %s", m.name, pts, bonus.text))
    State.Bump(s)
    return true
end

function Skills.HasNavAlert(s)
    if not s or s.phase ~= 1 then return false end
    return Skills.HasUpgradeable(s)
end

-- ============================================================================
-- 全系统实战加成读取接口
-- ============================================================================
function Skills.EnDrainMul(s)
    return math.max(0.75, 1.0 - Skills.GetLevel(s, "iron_body") * 0.04)
end

function Skills.LateNightHealthMul(s)
    return math.max(0.45, 1.0 - Skills.GetLevel(s, "iron_body") * 0.10)
end

function Skills.HungerDrainMul(s)
    return math.max(0.70, 1.0 - Skills.GetLevel(s, "iron_stomach") * 0.05)
end

function Skills.FoodFxMul(s)
    return 1.0 + Skills.GetLevel(s, "iron_stomach") * 0.08
end

function Skills.ShopPriceMul(s)
    return math.max(0.75, 1.0 - Skills.GetLevel(s, "frugal_living") * 0.04)
end

function Skills.HygieneDrainMul(s)
    return math.max(0.55, 1.0 - Skills.GetLevel(s, "frugal_living") * 0.08)
end

function Skills.RestBonus(s)
    local lv = Skills.GetLevel(s, "fast_recovery")
    return lv * 3, lv * 4
end

function Skills.HallNoiseMul(s)
    return math.max(0.35, 1.0 - Skills.GetLevel(s, "fast_recovery") * 0.12)
end

function Skills.WorkYieldMul(s)
    return 1.0 + Skills.GetLevel(s, "apm_master") * 0.06
end

function Skills.MemLoadMul(s)
    return math.max(0.55, 1.0 - Skills.GetLevel(s, "apm_master") * 0.08)
end

function Skills.BanRiskMul(s)
    return math.max(0.40, 1.0 - Skills.GetLevel(s, "macro_ops") * 0.10)
end

function Skills.ProfGainMul(s)
    return 1.0 + Skills.GetLevel(s, "macro_ops") * 0.12
end

function Skills.BoostWinBonus(s)
    return Skills.GetLevel(s, "rank_carry") * 0.025
end

function Skills.BoostPayMul(s)
    return 1.0 + Skills.GetLevel(s, "rank_carry") * 0.05
end

function Skills.TournWinBonus(s)
    return Skills.GetLevel(s, "rank_carry") * 0.025
end

function Skills.PlatNetRate(s)
    return math.min(0.97, 0.92 + Skills.GetLevel(s, "market_sense") * 0.01)
end

function Skills.BuyCurrencyMul(s)
    return math.max(0.88, 1.0 - Skills.GetLevel(s, "market_sense") * 0.015)
end

function Skills.HaggleBonus(s)
    return Skills.GetLevel(s, "market_sense") * 0.04
end

function Skills.TrustGainMul(s)
    return 1.0 + Skills.GetLevel(s, "sweet_talk") * 0.15
end

function Skills.FanGainMul(s)
    return 1.0 + Skills.GetLevel(s, "sweet_talk") * 0.08
end

function Skills.CrewWinBonus(s)
    return Skills.GetLevel(s, "team_leader") * 0.025
end

function Skills.CrewSpeedMul(s)
    return 1.0 + Skills.GetLevel(s, "team_leader") * 0.06
end

function Skills.CrewPayMul(s)
    return 1.0 + Skills.GetLevel(s, "team_leader") * 0.05
end

function Skills.BossOrderMul(s)
    return 1.0 + Skills.GetLevel(s, "boss_network") * 0.06
end

function Skills.OrderCdMul(s)
    return math.max(0.70, 1.0 - Skills.GetLevel(s, "boss_network") * 0.06)
end

function Skills.WhaleWeightMul(s)
    return 1.0 + Skills.GetLevel(s, "boss_network") * 0.18
end

function Skills.AbiaoExtraRate(s)
    return Skills.GetLevel(s, "abiao_shield") * 0.015
end

function Skills.AbiaoRiskMul(s)
    return math.max(0.20, 1.0 - Skills.GetLevel(s, "abiao_shield") * 0.15)
end

-- ----------------------------------------------------------------------------
-- 顶夜班网管 / 抢注靓号 / 拍卖倒爷 专属技能联动读取接口
-- ----------------------------------------------------------------------------
function Skills.NightShiftPayMul(s)
    return 1.0 + Skills.GetLevel(s, "sweet_talk") * 0.05 + Skills.GetLevel(s, "frugal_living") * 0.04
end

function Skills.NightShiftRepairBonus(s)
    return Skills.GetLevel(s, "apm_master") * 0.06 + Skills.GetLevel(s, "macro_ops") * 0.05
end

function Skills.NightShiftCalmBonus(s)
    return Skills.GetLevel(s, "sweet_talk") * 0.07 + Skills.GetLevel(s, "fast_recovery") * 0.04
end

function Skills.NightShiftAuditBonus(s)
    return Skills.GetLevel(s, "abiao_shield") * 0.07 + Skills.GetLevel(s, "frugal_living") * 0.05
end

function Skills.SniperSpeedBonus(s)
    return Skills.GetLevel(s, "apm_master") * 0.06
end

function Skills.SniperMultiBonus(s)
    return Skills.GetLevel(s, "macro_ops") * 0.05
end

function Skills.SniperScamSense(s)
    return Skills.GetLevel(s, "abiao_shield") * 0.12
end

function Skills.SniperWhaleBonus(s)
    return Skills.GetLevel(s, "boss_network") * 0.06
end

function Skills.AuctionTaxRate(s)
    return math.max(0.01, 0.06 - Skills.GetLevel(s, "market_sense") * 0.01)
end

function Skills.AuctionInspectBonus(s)
    return Skills.GetLevel(s, "market_sense") * 0.10 + Skills.GetLevel(s, "abiao_shield") * 0.08
end

function Skills.AuctionCapMax(s)
    return 30 + Skills.GetLevel(s, "frugal_living") * 10
end

function Skills.AuctionWhaleBonus(s)
    return Skills.GetLevel(s, "boss_network") * 0.04
end

return Skills
