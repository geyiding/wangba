-- ============================================================================
-- Tasks: 全天实质日程型每日任务（4桶满打约耗70%–85%精力）与「南城上位履历」6档剧情奖励
--   * 彻底取消点一下即完的水任务；每天从 21 项实质日程按 4 桶（搬砖/副业/创收/节奏）抽 4 项
--   * 自由度兜底：不做每日任务仅靠 30 项里程碑也可攒够 840 历练（远超 6 档满额 620）
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")
local Skills = require("phase1/Skills")
local PanDian = require("phase1/PanDian")
local QQBus = require("phase1/QQBus")

local Tasks = {}

Tasks.CHEST_REQ = 3
Tasks.CHEST_REWARD = {
    xp = 30,
    skillPts = 1,
    lwTrust = 4,
    fame = 3,
    text = "+30历练·+1点·老王+4·名+3",
}

local function dStat(s, key)
    local tk = s and s.p1 and s.p1.tasks
    return math.max(0, math.floor((tk and tk.dailyStats and tk.dailyStats[key]) or 0))
end

Tasks.DAILY_POOL = {
    -- ---------------- 桶1: 主力搬砖 / 接单 (core · 约耗25~38精力) ----------------
    {
        id = "d_grind_4", bucket = "core",
        name = "上机搬砖4轮", desc = "上机挂满 4 轮搬砖产出",
        icon = "Textures/ui_hd/icons/nav_work.png",
        target = 4, get = function(s) return dStat(s, "roundsDone") end,
        cond = function(s) return (s.day or 1) == 1 end,
        goRoute = "work",
        reward = { xp = 20, card = 14 },
        rewardText = "+20历练·网费+¥14",
    },
    {
        id = "d_grind_6", bucket = "core",
        name = "连轴搬砖6轮", desc = "今日完成 6 轮挂机搬砖",
        icon = "Textures/ui_hd/icons/nav_work.png",
        target = 6, get = function(s) return dStat(s, "roundsDone") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "work",
        reward = { xp = 24, card = 18 },
        rewardText = "+24历练·网费+¥18",
    },
    {
        id = "d_pc_5h", bucket = "core",
        name = "上机实打5小时", desc = "累计在机位搬砖 5 小时",
        icon = "Textures/ui_hd/gear/gear_monitor.png",
        target = 5, get = function(s) return math.floor(dStat(s, "pcMinutes") / 60) end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "work",
        reward = { xp = 24, card = 16 },
        rewardText = "+24历练·网费+¥16",
    },
    {
        id = "d_orders_2", bucket = "core",
        name = "亲手交付2单", desc = "接打并交付 2 笔订单",
        icon = "Textures/ui_hd/icons/cover_boost.png",
        target = 2, get = function(s) return dStat(s, "ordersSelfDone") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "orders",
        reward = { xp = 26, fame = 3 },
        rewardText = "+26历练·名气+3",
    },
    {
        id = "d_live_3", bucket = "core",
        name = "稳拆3场实况", desc = "处理 3 次机位突发抉择",
        icon = "Textures/ui_hd/icons/complaint.png",
        target = 3, get = function(s) return dStat(s, "liveEvents") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "work",
        reward = { xp = 24, fame = 2 },
        rewardText = "+24历练·名气+2",
    },

    -- ---------------- 桶2: 副业 / 线下赚快钱 (side · 约耗25~45精力) ----------------
    {
        id = "d_day_job", bucket = "side",
        name = "出门跑趟零工", desc = "出门接 1 次日结零工",
        icon = "Textures/ui_hd/icons/out_flyer.png",
        target = 1, get = function(s) return dStat(s, "dayJobs") end,
        cond = function(s)
            local doneToday = (s.p1 and s.p1.dayJobDoneDay or 0) == (s.day or 1)
            return not doneToday
        end,
        goRoute = "out",
        reward = { xp = 22, card = 14 },
        rewardText = "+22历练·网费+¥14",
    },
    {
        id = "d_flip_2", bucket = "side",
        name = "咸鱼倒货2笔", desc = "咸鱼收货或出货满 2 笔",
        icon = "Textures/ui_hd/phone_apps/app_xianyu.png",
        target = 2, get = function(s) return dStat(s, "flipsBought") + dStat(s, "flipsSold") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "xianyu",
        reward = { xp = 24, fame = 2 },
        rewardText = "+24历练·名气+2",
    },
    {
        id = "d_auction_3", bucket = "side",
        name = "拍卖倒爷3笔", desc = "拍卖行买入或抛售 3 次",
        icon = "Textures/ui_hd/icons/market.png",
        target = 3, get = function(s) return dStat(s, "auctionTrades") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "auction",
        reward = { xp = 24, lwTrust = 3 },
        rewardText = "+24历练·老王+3情",
    },
    {
        id = "d_sniper_2", bucket = "side",
        name = "开服抢号2次", desc = "抢注或养号卖号 2 次",
        icon = "Textures/ui_hd/icons/id_short.png",
        target = 2, get = function(s) return dStat(s, "sniperActs") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "sniper",
        reward = { xp = 24, fame = 2 },
        rewardText = "+24历练·名气+2",
    },
    {
        id = "d_tourney_2", bucket = "side",
        name = "赛场拼2轮", desc = "水友赛或电竞出战 2 轮",
        icon = "Textures/ui_hd/icons/out_tourney.png",
        target = 2, get = function(s) return dStat(s, "tourneyRounds") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "out",
        reward = { xp = 26, fame = 3 },
        rewardText = "+26历练·名气+3",
    },
    {
        id = "d_night_shift", bucket = "side",
        name = "顶完1班夜管", desc = "替小刘顶完 1 次夜班",
        icon = "Textures/ui_hd/icons/shift_badge.png",
        target = 1, get = function(s) return dStat(s, "nightShiftsDone") end,
        cond = function(s)
            local ns = s.p1 and s.p1.nightShift
            local sqT = (s.p1 and s.p1.suwanqing and s.p1.suwanqing.trust) or 0
            local wangT = (s.npcs and s.npcs.laowang and s.npcs.laowang.trust) or 0
            return (s.day or 1) >= 3 and (sqT >= 35 or wangT >= 35) and (not ns or (ns.doneDay or 0) ~= (s.day or 1))
        end,
        goRoute = "nightshift",
        reward = { xp = 28, sqTrust = 3, lwTrust = 3 },
        rewardText = "+28历练·晚晴老王+3",
    },

    -- ---------------- 桶3: 今日变现与营收目标 (income · 串联桶1/2) ----------------
    {
        id = "d_earn_120", bucket = "income",
        name = "今日创收¥120", desc = "今日累计挣满 ¥120",
        icon = "Textures/ui_hd/icons/cash.png",
        target = 120, get = function(s) return dStat(s, "earnedToday") end,
        cond = function(s) return (s.day or 1) == 1 end,
        goRoute = "market",
        reward = { xp = 20, fame = 2 },
        rewardText = "+20历练·名气+2",
    },
    {
        id = "d_earn_260", bucket = "income",
        name = "今日创收¥260", desc = "今日累计挣满 ¥260",
        icon = "Textures/ui_hd/icons/cash.png",
        target = 260, get = function(s) return dStat(s, "earnedToday") end,
        cond = function(s) local d = s.day or 1; return d >= 2 and d <= 4 end,
        goRoute = "market",
        reward = { xp = 24, fame = 2 },
        rewardText = "+24历练·名气+2",
    },
    {
        id = "d_earn_480", bucket = "income",
        name = "今日创收¥480", desc = "今日累计挣满 ¥480",
        icon = "Textures/ui_hd/icons/cash.png",
        target = 480, get = function(s) return dStat(s, "earnedToday") end,
        cond = function(s) return (s.day or 1) >= 5 end,
        goRoute = "market",
        reward = { xp = 28, fame = 3 },
        rewardText = "+28历练·名气+3",
    },
    {
        id = "d_market_3", bucket = "income",
        name = "币市交易3笔", desc = "市场买卖或出金 3 笔",
        icon = "Textures/ui_hd/icons/gold.png",
        target = 3, get = function(s) return dStat(s, "marketTrades") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "market",
        reward = { xp = 22, card = 14 },
        rewardText = "+22历练·网费+¥14",
    },
    {
        id = "d_gold_sell_2", bucket = "income",
        name = "仓库出金2次", desc = "卖出变现游戏币 2 次",
        icon = "Textures/ui_hd/icons/gold.png",
        target = 2, get = function(s) return dStat(s, "goldSales") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "market",
        reward = { xp = 22, fame = 2 },
        rewardText = "+22历练·名气+2",
    },

    -- ---------------- 桶4: 全天精力节奏与进阶沉淀 (stamina · 锚定70~80%精力消耗) ----------------
    {
        id = "d_spend_65", bucket = "stamina",
        name = "首日拼搏65精", desc = "今日实打实消耗 65 精力",
        icon = "Textures/ui_hd/icons/stat_en.png",
        target = 65, get = function(s) return dStat(s, "enSpent") end,
        cond = function(s) return (s.day or 1) == 1 end,
        goRoute = "work",
        reward = { xp = 22, sqTrust = 3 },
        rewardText = "+22历练·晚晴+3情",
    },
    {
        id = "d_spend_75", bucket = "stamina",
        name = "全天拼搏75精", desc = "今日全力干满 75 精力",
        icon = "Textures/ui_hd/icons/stat_en.png",
        target = 75, get = function(s) return dStat(s, "enSpent") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "work",
        reward = { xp = 24, fame = 2 },
        rewardText = "+24历练·名气+2",
    },
    {
        id = "d_practice_2", bucket = "stamina",
        name = "苦练专精2次", desc = "练手提高 2 次游戏熟练",
        icon = "Textures/ui_hd/icons/nav_upgrade.png",
        target = 2, get = function(s) return dStat(s, "practiceCount") end,
        cond = function(s) return (s.day or 1) >= 2 end,
        goRoute = "work",
        reward = { xp = 22, fame = 2 },
        rewardText = "+22历练·名气+2",
    },
    {
        id = "d_crew_ord_2", bucket = "stamina",
        name = "带队完单2笔", desc = "安排小弟完单交付 2 笔",
        icon = "Textures/ui_hd/icons/nav_staff.png",
        target = 2, get = function(s) return dStat(s, "ordersCrewDone") end,
        cond = function(s) return (s.day or 1) >= 2 and s.p1 and s.p1.crew and #(s.p1.crew.members or {}) >= 1 end,
        goRoute = "crew",
        reward = { xp = 26, fame = 3 },
        rewardText = "+26历练·名气+3",
    },
    {
        id = "d_pandian_act", bucket = "stamina",
        name = "推进盘店1步", desc = "尽调压价或认购 1 次股份",
        icon = "Textures/ui_hd/icons/nav_shop.png",
        target = 1, get = function(s) return dStat(s, "pandianActs") end,
        cond = function(s) return (s.chapter or 0) >= 3 or (s.pandian and s.pandian.unlocked) end,
        goRoute = "pandian",
        reward = { xp = 28, lwTrust = 4 },
        rewardText = "+28历练·老王+4情",
    },
    {
        id = "d_lily_2", bucket = "stamina",
        name = "陪莉莉2次", desc = "和莉莉画画或见面，共 2 次",
        icon = "Textures/ui_hd/lily/lily_avatar.png",
        target = 2, get = function(s) return dStat(s, "lilyDone") end,
        cond = function(s)
            local gf = s and s.p1 and s.p1.girlfriend
            return (s.day or 1) >= 2 and gf ~= nil and (not gf.brokenUp)
        end,
        goRoute = "lily",
        reward = { xp = 24, fame = 2 },
        rewardText = "+24历练·名气+2",
    },
}

local DAILY_MAP = {}
for _, d in ipairs(Tasks.DAILY_POOL) do
    DAILY_MAP[d.id] = d
end

local BUCKET_ORDER = { "core", "side", "income", "stamina" }

Tasks.TIERS = {
    {
        tier = 1, xpReq = 30, title = "网吧熟面孔",
        rewardText = "晚晴+10情 · 网费+¥30",
        qqNpc = "suwanqing", qqMsg = "「天天见你守场，送你¥30网费加油！」",
        sqTrust = 10, card = 30,
    },
    {
        tier = 2, xpReq = 80, title = "大厅技术流",
        rewardText = "小刘+10情 · 名气+6 · 效率+5%",
        qqNpc = "xiaoliu", qqMsg = "「大伙服你手速！以后给你留专线位。」",
        liuTrust = 10, fame = 6, effBonus = 0.05,
    },
    {
        tier = 3, xpReq = 160, title = "极速自己人",
        rewardText = "老王+15情 · 白揭1项盘店尽调",
        qqNpc = "laowang", qqMsg = "「小子靠谱！店里尽调底牌白送你查一项。」",
        lwTrust = 15, freeInv = true,
    },
    {
        tier = 4, xpReq = 280, title = "南城扛把子",
        rewardText = "名气+10 · 2点 · 股价-¥200",
        qqNpc = "laowang", qqMsg = "「南城都认你！老王每股先给你让两百！」",
        fame = 10, skillPts = 2, shareDiscount = 200,
    },
    {
        tier = 5, xpReq = 430, title = "准合伙人",
        rewardText = "开启盘店 · 赠1%极速网吧干股",
        qqNpc = "laowang", qqMsg = "「先拨1%干股写你名下，每5天跟着分红！」",
        grantSharePct = 1,
    },
    {
        tier = 6, xpReq = 620, title = "极速接班人",
        rewardText = "晚晴老王+15情·3点·赠2%干股",
        qqNpc = "suwanqing", qqMsg = "「老王和我都挺你！再赠2%干股当接班人！」",
        sqTrust = 15, lwTrust = 15, skillPts = 3, grantSharePct = 2,
    },
}

local function rollDailyIds(s, curDay)
    local out = {}
    for bi, bkt in ipairs(BUCKET_ORDER) do
        local cands = {}
        local allBkt = {}
        for _, d in ipairs(Tasks.DAILY_POOL) do
            if d.bucket == bkt then
                allBkt[#allBkt + 1] = d
                if not d.cond or d.cond(s) then
                    cands[#cands + 1] = d
                end
            end
        end
        local pool = (#cands > 0) and cands or allBkt
        if #pool > 0 then
            local seed = curDay * 137 + bi * 53 + ((s.chapter or 0) * 19) + (#tostring(s.originId or "") * 11)
            local pickIdx = (seed % #pool) + 1
            out[#out + 1] = pool[pickIdx].id
        end
    end
    return out
end

function Tasks.Ensure(s)
    if not s or not s.p1 then return nil end
    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    if type(s.p1.tasks) ~= "table" then
        s.p1.tasks = {
            day = curDay,
            dailyIds = {},
            dailyClaimed = {},
            dailyStats = {},
            chestClaimed = false,
            lastEn = (s.p1.st and tonumber(s.p1.st.en)) or nil,
            xp = 0,
            claimedTiers = {},
            shareDiscountPerPct = 0,
            effBonus = 0,
            totalDailyDone = 0,
        }
    end
    local tk = s.p1.tasks
    tk.dailyIds = tk.dailyIds or {}
    tk.dailyClaimed = tk.dailyClaimed or {}
    tk.dailyStats = tk.dailyStats or {}
    tk.claimedTiers = tk.claimedTiers or {}
    tk.xp = math.max(0, math.floor(tonumber(tk.xp) or 0))
    tk.shareDiscountPerPct = math.max(0, tonumber(tk.shareDiscountPerPct) or 0)
    tk.effBonus = math.max(0, tonumber(tk.effBonus) or 0)
    tk.totalDailyDone = math.max(0, math.floor(tonumber(tk.totalDailyDone) or 0))
    if (tk.day or 0) ~= curDay or #tk.dailyIds == 0 then
        if (tk.day or 0) ~= curDay then
            tk.day = curDay
            tk.dailyClaimed = {}
            tk.dailyStats = {}
            tk.chestClaimed = false
            tk.lastEn = (s.p1.st and tonumber(s.p1.st.en)) or nil
        elseif tk.lastEn == nil then
            tk.lastEn = (s.p1.st and tonumber(s.p1.st.en)) or nil
        end
        tk.dailyIds = rollDailyIds(s, curDay)
    elseif tk.lastEn == nil then
        tk.lastEn = (s.p1.st and tonumber(s.p1.st.en)) or nil
    end
    return tk
end

local function applyRewardBundle(s, r)
    if not s or not s.p1 or not r then return end
    local tk = Tasks.Ensure(s)
    if (r.xp or 0) > 0 and tk then
        tk.xp = (tk.xp or 0) + r.xp
    end
    if (r.card or 0) > 0 then
        s.p1.cardBalance = math.max(0, (s.p1.cardBalance or 0) + r.card)
    end
    if (r.fame or 0) > 0 then
        State.AddFame(s, r.fame)
    end
    if (r.en or 0) > 0 and s.p1.st then
        s.p1.st.en = State.Clamp((s.p1.st.en or 0) + r.en)
    end
    if (r.mo or 0) > 0 and s.p1.st then
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 0) + r.mo)
    end
    if (r.sqTrust or 0) > 0 and s.p1.suwanqing then
        s.p1.suwanqing.trust = State.Clamp((s.p1.suwanqing.trust or 18) + r.sqTrust, 0, 100)
        if s.p1.suwanqing.trust >= 75 then s.p1.suwanqing.retainUnlocked = true end
    end
    if (r.lwTrust or 0) > 0 and s.npcs and s.npcs.laowang then
        s.npcs.laowang.trust = State.Clamp((s.npcs.laowang.trust or 15) + r.lwTrust, 0, 100)
        PanDian.RecomputeTerms(s)
    end
    if (r.liuTrust or 0) > 0 and s.npcs and s.npcs.xiaoliu then
        s.npcs.xiaoliu.trust = State.Clamp((s.npcs.xiaoliu.trust or 15) + r.liuTrust, 0, 100)
    end
    if (r.skillPts or 0) > 0 then
        Skills.AddPoints(s, r.skillPts)
    end
end

function Tasks.GetDailyTasks(s)
    local tk = Tasks.Ensure(s)
    if not tk then return {} end
    local out = {}
    for _, id in ipairs(tk.dailyIds or {}) do
        local cfg = DAILY_MAP[id]
        if cfg then
            local raw = math.max(0, math.floor(cfg.get and cfg.get(s) or 0))
            local tgt = math.max(1, cfg.target or 1)
            local claimed = (tk.dailyClaimed and tk.dailyClaimed[id] == true) or false
            local ready = (not claimed) and (raw >= tgt)
            out[#out + 1] = {
                cfg = cfg,
                cur = math.min(tgt, raw),
                target = tgt,
                claimed = claimed,
                ready = ready,
            }
        end
    end
    return out
end

function Tasks.ClaimDaily(s, taskId)
    local tk = Tasks.Ensure(s)
    local cfg = DAILY_MAP[taskId]
    if not tk or not cfg then return false end
    if tk.dailyClaimed[taskId] then
        State.Toast("这项日常奖励已领取")
        return false
    end
    local raw = math.max(0, math.floor(cfg.get and cfg.get(s) or 0))
    if raw < (cfg.target or 1) then
        State.Toast(string.format("还差一点（%d/%d）", raw, cfg.target or 1))
        return false
    end
    tk.dailyClaimed[taskId] = true
    tk.totalDailyDone = (tk.totalDailyDone or 0) + 1
    applyRewardBundle(s, cfg.reward)
    Audio.Play("wb_cash")
    State.Float(cfg.rewardText, "gold")
    State.Toast(string.format("完成【%s】：%s", cfg.name, cfg.rewardText))
    State.AddLog(s, string.format("完成每日任务【%s】：%s", cfg.name, cfg.rewardText))
    State.Bump(s)
    return true
end

function Tasks.GetChestStatus(s)
    local list = Tasks.GetDailyTasks(s)
    local tk = Tasks.Ensure(s)
    local doneCount = 0
    for _, it in ipairs(list) do
        if it.claimed then doneCount = doneCount + 1 end
    end
    local claimed = (tk and tk.chestClaimed == true) or false
    local ready = (not claimed) and (doneCount >= Tasks.CHEST_REQ)
    return {
        doneCount = doneCount,
        req = Tasks.CHEST_REQ,
        claimed = claimed,
        ready = ready,
        rewardText = Tasks.CHEST_REWARD.text,
    }
end

function Tasks.ClaimDailyChest(s)
    local tk = Tasks.Ensure(s)
    if not tk then return false end
    local st = Tasks.GetChestStatus(s)
    if st.claimed then
        State.Toast("今日满勤宝箱已领取")
        return false
    end
    if not st.ready then
        State.Toast(string.format("再领 %d 项日常可领宝箱", math.max(1, st.req - st.doneCount)))
        return false
    end
    tk.chestClaimed = true
    applyRewardBundle(s, Tasks.CHEST_REWARD)
    Audio.Play("wb_bigdrop")
    State.Float("+30历练 +1技能点", "gold")
    State.Toast("开启成功：" .. Tasks.CHEST_REWARD.text)
    State.AddLog(s, "开启每日满勤箱：" .. Tasks.CHEST_REWARD.text)
    State.Bump(s)
    return true
end

function Tasks.GetTierOverview(s)
    local tk = Tasks.Ensure(s)
    local xp = (tk and tk.xp) or 0
    local currentTier = nil
    local nextTier = nil
    local claimableTier = nil
    for _, t in ipairs(Tasks.TIERS) do
        local isClaimed = tk and tk.claimedTiers and tk.claimedTiers[t.tier] == true
        if isClaimed then
            currentTier = t
        elseif not claimableTier and xp >= t.xpReq then
            claimableTier = t
        end
        if (not isClaimed) and (not nextTier) then
            nextTier = t
        end
    end
    return {
        xp = xp,
        currentTier = currentTier,
        nextTier = nextTier,
        claimableTier = claimableTier,
        allClaimed = (nextTier == nil),
        displayTitle = currentTier and currentTier.title or "南城新人",
        displayRank = currentTier and currentTier.tier or 0,
    }
end

function Tasks.ClaimTier(s, tierIdx)
    local tk = Tasks.Ensure(s)
    local ov = Tasks.GetTierOverview(s)
    local t = tierIdx and Tasks.TIERS[tierIdx] or (ov.claimableTier or ov.nextTier)
    if not tk or not t then return false end
    if tk.claimedTiers[t.tier] then
        State.Toast("该履历档位已领取")
        return false
    end
    if (tk.xp or 0) < t.xpReq then
        State.Toast(string.format("历练不足（%d/%d）", tk.xp or 0, t.xpReq))
        return false
    end

    tk.claimedTiers[t.tier] = true
    applyRewardBundle(s, t)

    if (t.effBonus or 0) > 0 then
        tk.effBonus = (tk.effBonus or 0) + t.effBonus
    end
    if (t.shareDiscount or 0) > 0 then
        tk.shareDiscountPerPct = (tk.shareDiscountPerPct or 0) + t.shareDiscount
        PanDian.RecomputeTerms(s)
    end

    local extraNote = nil
    if t.freeInv then
        s.pandian = s.pandian or {}
        s.pandian.investigated = s.pandian.investigated or { ledger = false, pcs = false, xiaoliu = false, lease = false }
        local revealed = nil
        for _, inv in ipairs(PanDian.INVESTIGATIONS or {}) do
            if not s.pandian.investigated[inv.key] then
                s.pandian.investigated[inv.key] = true
                if inv.key == "xiaoliu" and s.npcs and s.npcs.xiaoliu then
                    s.npcs.xiaoliu.trust = State.Clamp((s.npcs.xiaoliu.trust or 20) + 15)
                end
                revealed = inv.name
                break
            end
        end
        PanDian.RecomputeTerms(s)
        if revealed then
            extraNote = "解锁尽调[" .. revealed .. "]"
        else
            s.cash = (s.cash or 0) + 1200
            State.RecordIncome(s, 1200, "other")
            Skills.AddPoints(s, 1)
            extraNote = "全底牌已查，折发¥1200+1点"
        end
    end

    local enteredPhase2 = false
    if (t.grantSharePct or 0) > 0 then
        local okSh, shRes = PanDian.GrantFreeShares(s, t.grantSharePct, t.title)
        if okSh and shRes then
            enteredPhase2 = (shRes.enteredPhase2 == true)
        end
    end

    if t.qqNpc and t.qqMsg then
        if t.qqNpc == "suwanqing" then
            QQBus.PushPatron(s, "suwanqing", "苏晚晴", t.qqMsg)
        else
            QQBus.PushNpc(s, t.qqNpc, t.qqMsg)
        end
    end
    State.runtime.chapterBanner = {
        title = "★ 晋升履历：" .. t.title,
        subtitle = extraNote or t.rewardText,
        t = 3.6,
    }
    Audio.Play("wb_mythic")
    State.Float("履历晋升：" .. t.title, "gold")
    State.Toast(string.format("晋升【%s】：%s", t.title, extraNote or t.rewardText))
    State.AddLog(s, string.format("南城上位履历晋升至【%s】：%s", t.title, extraNote or t.rewardText))
    State.Bump(s)
    return true, { enteredPhase2 = enteredPhase2, tier = t.tier }
end

function Tasks.CountAlerts(s)
    if not s or s.phase ~= 1 then return 0, 0, 0, 0 end
    local dailyReady = 0
    for _, it in ipairs(Tasks.GetDailyTasks(s)) do
        if it.ready then dailyReady = dailyReady + 1 end
    end
    local chestSt = Tasks.GetChestStatus(s)
    if chestSt.ready then dailyReady = dailyReady + 1 end

    local mileReady = Skills.CountClaimableMilestones(s)
    local ov = Tasks.GetTierOverview(s)
    local tierReady = ov.claimableTier and 1 or 0
    return dailyReady + mileReady + tierReady, dailyReady, mileReady, tierReady
end

function Tasks.HasNavAlert(s)
    if not s or s.phase ~= 1 then return false end
    local _, dailyReady, mileReady, tierReady = Tasks.CountAlerts(s)
    -- 只统计点进任务面板能直接看到并可领取的部分：
    -- 履历档位的「领档」按钮常驻在面板底部，日常/里程碑页都看得见，一并计入。
    return (dailyReady + mileReady + tierReady) > 0
end

return Tasks
