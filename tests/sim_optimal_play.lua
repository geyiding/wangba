-- ============================================================================
-- tests/sim_optimal_play.lua:
--   真引擎全流程最优解蒙特卡洛仿真（严格不修改 scripts/ 下任何游戏代码）
--   1. 一阶段（搬砖篇 -> 持股≥30%进阶段2）：
--      - 策略 A（标准最优全能流 · 主推）：0广告、合理控制红牛（日限≤1罐应急）、
--        短视频+10精、苏晚晴好感/热茶/修收银、4项尽调+履历6档（白嫖3%干股+¥3400底价）、
--        咸鱼倒卖+抢注靓号+拍卖倒爷+贴吧情报+3天电竞杯赛+夜班顶班+主力机+梦幻双组五开
--      - 策略 B（纯上机搬砖+任务对照流）：不碰咸鱼/拍卖/抢号/杯赛，测纯搬砖进P2速度
--      - 策略 C（红牛极限压力测试流）：测试无日限红牛（仅控健康≥35）对进P2天数的极限压缩
--   2. 二阶段（网吧老板篇 -> 全满级全扩张全部毕业）：
--      - 承接策略 A 进二阶段真实存档，合法经营（预付活动7天至多1次、城市赛日限1场、
--        批发日限3次且先验货再抽），动态计算每日客群心理价最优定价、苏晚晴0薪留任、
--        商战3连反制并吞并星耀馆、51%老板->100%独资、全硬件8项满级+全分区4项+全扩张毕业
-- ============================================================================
local W = _G.__WANGBA or {}
local Rng = require("core/Rng")
local State = W.State or require("core/State")
local SaveService = W.SaveService or require("core/SaveService")
local GameEngine = W.GameEngine or require("core/GameEngine")
local Items = require("config/Items")
local Games = require("config/Games")
local Seats = require("config/Seats")
local Npcs = require("config/Npcs")
local P2Data = require("config/Phase2Data")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
local Market = require("phase1/Market")
local ItemMarket = require("phase1/ItemMarket")
local Studio = require("phase1/Studio")
local PanDian = require("phase1/PanDian")
local Crew = W.Crew or require("phase1/Crew")
local LiveEvents = W.LiveEvents or require("phase1/LiveEvents")
local Skills = require("phase1/Skills")
local Tasks = require("phase1/Tasks")
local ShortVideo = require("phase1/ShortVideo")
local Browser = require("phase1/Browser")
local AuctionFlip = require("phase1/AuctionFlip")
local IdSniper = require("phase1/IdSniper")
local EsportsApp = require("phase1/EsportsApp")
local NightShift = require("phase1/NightShift")
local CafeSim = W.CafeSim or require("phase2/CafeSim")
local CafeMystery = require("phase2/CafeMystery")
local Competitor = require("phase2/Competitor")
local Expansion = W.Expansion or require("phase2/Expansion")
local Clock = require("core/Clock")
local Chapters = require("config/Chapters")

local ROOT_DIR = "c:/Users/Administrator/Desktop/网吧搬砖模拟器"
local OUT_DIR = ROOT_DIR .. "/tests/sim_results"

local memFs = {}
SaveService.SetMocks({
    read = function(k) return memFs[k] end,
    write = function(k, v) memFs[k] = v; return true end,
}, nil)

local SEEDS = { 1001, 1002, 1003, 1004, 1005, 1006, 1007, 1008, 1009, 1010 }

-- ============================================================================
-- 工具函数
-- ============================================================================
local function clearRuntimeQueues()
    local rt = State.runtime
    if not rt then return end
    rt.cashFxQueue = {}
    rt.floats = {}
    rt.surpriseQueue = {}
    rt.pendingSurpriseCards = {}
    rt.pendingOrderResult = nil
    rt.pendingLowHungerAlert = false
    rt.pendingNightAsk = false
    rt.pendingRestPrompt = false
    rt.pendingSniperNotice = nil
    rt.pendingAuctionNotice = nil
    rt.pendingShiftNotice = nil
    rt.chapterBanner = nil
    rt.openBossMystery = false
    if rt.toast then rt.toast.t = 0; rt.toast.text = "" end
end

local function handleP1Popups(s, wantNightPass)
    local rt = State.runtime
    if not rt or not s or s.phase ~= 1 then return end
    if rt.pendingNightAsk then
        if wantNightPass and not s.p1.nightPass then
            GameEngine.AnswerNight(true)
        else
            GameEngine.AnswerNight(false)
        end
        rt.pendingNightAsk = false
    end
    if rt.pendingLiveEvent then
        local ev = rt.pendingLiveEvent
        rt.pendingLiveEvent = nil
        local ok = LiveEvents.ResolveChoice(s, ev, 1)
        if not ok then LiveEvents.ResolveChoice(s, ev, 2) end
    end
    if rt.pendingDeskAlert then
        local al = rt.pendingDeskAlert
        rt.pendingDeskAlert = nil
        if al.actions and al.actions[1] then
            local ok = Browser.ResolveDeskAlert(s, al, al.actions[1].id)
            if not ok and al.actions[2] then
                Browser.ResolveDeskAlert(s, al, al.actions[2].id)
            end
        end
    end
    if rt.activeEvent then
        local resolved = false
        for i = 1, 3 do
            if GameEngine.ResolveEventChoice(i) then
                resolved = true
                break
            end
        end
        if not resolved then GameEngine.DismissActiveEvent() end
    end
    clearRuntimeQueues()
end

local function advanceP1Minutes(s, mins, wantNightPass, stopOnRest)
    if stopOnRest == nil then stopOnRest = true end
    local left = mins
    while left > 0 and s.phase == 1 do
        local chunk = math.min(30, left)
        GameEngine.AdvanceMinutes(chunk, true)
        handleP1Popups(s, wantNightPass)
        left = left - chunk
        if stopOnRest and (s.p1.mustRest or s.p1.sleeping) then break end
    end
end

local function round2(v)
    return math.floor((tonumber(v) or 0) * 100 + 0.5) / 100
end

local function sortedPercentile(arr, p)
    if #arr == 0 then return 0 end
    local copy = {}
    for i, v in ipairs(arr) do copy[i] = v end
    table.sort(copy)
    local idx = math.max(1, math.min(#copy, math.floor((#copy - 1) * p + 1.5)))
    return copy[idx]
end

local function meanOf(arr)
    if #arr == 0 then return 0 end
    local sum = 0
    for _, v in ipairs(arr) do sum = sum + v end
    return sum / #arr
end

-- ============================================================================
-- 技能加点优先级（按全流派 ROI 排序）
-- ============================================================================
local SKILL_PRIORITY_A = {
    "apm_master",    -- +6% 刷金 / +6% 抢修 / +6% 短ID手速 / -8% 内存卡顿
    "iron_body",     -- -4% 耗精 / -10% 熬夜伤健康
    "market_sense",  -- 易金阁净率 +1% / 拍卖税 -1% / 砍价/验盘+10%
    "macro_ops",     -- +12% 熟练获取 / -10% 封号 / 养号+5%
    "frugal_living", -- 吃喝外设打折 / 拍卖仓+10 / 夜班底薪+4%
    "abiao_shield",  -- 阿彪防冻卡+1.5% / 识破假消息
    "boss_network",  -- 缩短QQ断单CD / 靓号与拍卖包圆溢价
    "rank_carry",    -- 农药与水友赛胜率+佣金
    "sweet_talk",    -- 好感+15% / 夜班底薪+5%
    "fast_recovery", -- 睡醒+健心
    "iron_stomach",
    "team_leader",
}

local SKILL_PRIORITY_B = {
    "apm_master",
    "iron_body",
    "macro_ops",
    "market_sense",
    "frugal_living",
    "iron_stomach",
    "fast_recovery",
    "abiao_shield",
    "sweet_talk",
    "boss_network",
    "rank_carry",
    "team_leader",
}

local function claimAndUpgradeTasksSkills(s, prioList)
    local changed = true
    local guard = 0
    while changed and guard < 12 and s.phase == 1 do
        guard = guard + 1
        changed = false
        for _, m in ipairs(Skills.MILESTONES) do
            local st = Skills.GetMilestoneStatus(s, m)
            if st.ready then
                if Skills.ClaimMilestone(s, m.id) then changed = true end
            end
        end
        for _, dt in ipairs(Tasks.GetDailyTasks(s)) do
            if dt.ready then
                if Tasks.ClaimDaily(s, dt.cfg.id) then changed = true end
            end
        end
        local ch = Tasks.GetChestStatus(s)
        if ch.ready then
            if Tasks.ClaimDailyChest(s) then changed = true end
        end
        local ov = Tasks.GetTierOverview(s)
        local tGuard = 0
        while ov and ov.claimableTier and s.phase == 1 and tGuard < 8 do
            tGuard = tGuard + 1
            local okT = Tasks.ClaimTier(s, ov.claimableTier.tier)
            if not okT then break end
            changed = true
            ov = Tasks.GetTierOverview(s)
        end
    end
    if s.phase == 1 then
        for _, sid in ipairs(prioList or SKILL_PRIORITY_A) do
            local skGuard = 0
            while Skills.CanUpgrade(s, sid) and skGuard < 6 do
                skGuard = skGuard + 1
                if not Skills.Upgrade(s, sid) then break end
            end
        end
    end
end

-- ============================================================================
-- 一阶段最优单局决策逻辑
-- ============================================================================
local function watchAllShortVideos(s, rng)
    local got, cap = ShortVideo.GetDailyProgress(s)
    local safety = 0
    while got < cap and safety < 25 do
        safety = safety + 1
        local e = ShortVideo.GetEntryAt(s, 0, rng)
        if e and e.id then
            ShortVideo.ClaimWatchEnergy(s, e.id)
        end
        ShortVideo.Advance(s, 1, rng)
        got = ShortVideo.GetDailyProgress(s)
    end
end

local function ensureNeedsHealthy(s, allowUnlimitedRedBull, rbToday)
    local p1 = s.p1
    local st = p1.st
    if st.fu < 28 then
        -- 性价比排序：炒饭(60fu/¥15=4.0)、加肠加蛋面(45fu/¥10=4.5)、红烧泡面(30fu/¥6=5.0)
        if s.cash >= 10 then
            Needs.BuyItem(s, Items.BAR[2], false)
        elseif s.cash >= 6 then
            Needs.BuyItem(s, Items.BAR[1], false)
        end
    end
    if (p1.deskTrash or 0) >= 2 then
        GameEngine.CleanDeskTrash()
    end
    if st.mo < 42 and s.cash >= 4 then
        Needs.BuyItem(s, Items.BAR[6], false)
    end
    -- 应急红牛：策略 A/B 每天最多喝 1 罐避免过劳，策略 C 只要健康 >= 35 就喝
    local maxRb = allowUnlimitedRedBull and 8 or 1
    if st.en < 22 and rbToday < maxRb and s.cash >= 7 and st.he >= 35 then
        if Needs.BuyItem(s, Items.BAR[5], false) then
            rbToday = rbToday + 1
        end
    end
    -- 若健康偏低或慢性病积累高，去社区诊所理疗 (¥28, 1h, 日限1)
    if (st.he < 48 or (p1.chronic and p1.chronic.cervical or 0) >= 55) and (p1.clinicDay or 0) ~= (s.day or 1) and s.cash >= 35 then
        Needs.VisitClinic(s, function(m) advanceP1Minutes(s, m, false) end)
    end
    return rbToday
end

local function doDailyPanDianAndShareSteps(s)
    local pd = s.pandian or {}
    local invDone = pd.investigated or {}
    -- 免费3项尽调优先做；第4项小刘(¥50)留到履历Tier 3白送，若已领Tier 3或现金充裕也做掉
    for _, key in ipairs({ "ledger", "pcs", "lease" }) do
        if not invDone[key] then
            PanDian.Investigate(s, key)
        end
    end
    local tk = Tasks.Ensure(s)
    if not invDone.xiaoliu and ((tk and tk.claimedTiers and tk.claimedTiers[3]) or s.cash >= 2500) then
        if s.cash >= 50 then PanDian.Investigate(s, "xiaoliu") end
    end
    PanDian.RecomputeTerms(s)

    -- 尽早买 1% 股份享永久网费8折 + 效率+5% + 每5天分红，需保底留足运营现金(¥800)
    local pct = (s.pandian and s.pandian.sharePct) or 0
    local pps = (s.pandian and s.pandian.pricePerShare) or 3600
    if pct == 0 and s.cash >= pps + 400 and (s.day or 1) >= 2 then
        GameEngine.BuyCafeShares(1)
        return
    end
    if s.phase == 1 then
        pct = (s.pandian and s.pandian.sharePct) or 0
        pps = (s.pandian and s.pandian.pricePerShare) or 3400
        local target = PanDian.MANAGER_SHARE_MIN
        if _G.WANGBA_INCREMENTAL then
            target = math.min(target, pct + math.max(0, math.floor((s.cash - 1500) / pps)))
        end
        local needPct = math.max(0, target - pct)
        if needPct > 0 and s.cash >= needPct * pps then
            GameEngine.BuyCafeShares(needPct)
        end
    end
end

local function doOptimalSuWanqing(s)
    local sq = s.p1.suwanqing
    if not sq then return end
    local trust = sq.trust or 18
    -- 免费热茶：好感>=35 每日白回 12 精 + 3 健 + 5 心
    if trust >= 35 and (sq.teaDay or 0) ~= (s.day or 1) then
        GameEngine.InteractSuWanqing("tea")
    end
    -- 每天限 2 次吧台互动：优先 pos (修收银: -6精赚¥25~37+3情)，次选 chat (0精+2情) 或 shelf (-8精赚¥18+3情)
    if (sq.dailyActions or 0) < 2 and (sq.posDay or 0) ~= (s.day or 1) and (s.p1.st.en or 0) >= 12 then
        GameEngine.InteractSuWanqing("pos")
    end
    if (sq.dailyActions or 0) < 2 and (sq.chattedDay or 0) ~= (s.day or 1) then
        if trust < 75 and (sq.giftedDay or 0) ~= (s.day or 1) and s.cash >= 400 then
            GameEngine.InteractSuWanqing("gift") -- ¥12 涨 +4 情直奔 75 留任主管（二阶段省¥120/日！）
        else
            GameEngine.InteractSuWanqing("chat")
        end
    end
end

local function doOptimalCrewSquad(s)
    -- 每日免费聊天涨熟人好感，有免费3小时组队加成直接拉阿杰(+22%毒奶粉)/大鹏(+八宝粥)
    for _, pid in ipairs({ "ajie", "dapeng", "xiaoya" }) do
        if Crew.IsPresent(s, pid) then
            local vs = Crew.GetVisitorState(s, pid)
            if vs and (vs.chattedDay or 0) ~= (s.day or 1) then
                Crew.InteractPerson(s, pid, "chat")
            end
            if (s.p1.buddySlicesLeft or 0) <= 0 and Crew.GetCandidateTrust(s, pid) >= 30 and pid == "ajie" then
                Crew.InteractPerson(s, "ajie", "squad")
            end
        end
    end
end

local function doOptimalTiebaAndBrowser(s, rng, allowReserveCash)
    local br = Browser.Ensure(s)
    if not br then return end
    Browser.RefreshIntel(s, rng, false)
    for _, post in ipairs(br.intel or {}) do
        if (s.p1.st.en or 0) >= 24 and not post.verified then
            Browser.VerifyIntel(s, post.id)
        end
        if post.verified and not post.adopted then
            if post.isTrue then
                Browser.AdoptIntel(s, post.id)
            else
                -- 忽略假消息，避免踩坑
                post.adopted = true
            end
        end
    end

    -- 清理已有库存：开箱 -> 验机 -> 低成色可翻新 -> 选最高出价卖出（如果是缺槽位的好外设则直接装桌）
    for idx = #(br.inventory or {}), 1, -1 do
        local inv = br.inventory[idx]
        if inv then
            if inv.isBlindBox and not inv.unboxed then
                Browser.UnboxItem(s, inv.uid, rng)
            end
            if not inv.inspected and (s.p1.st.en or 0) >= 8 then
                Browser.InspectInventory(s, inv.uid)
            end
            -- 仅在未装该槽位且品质为 good/mint 的外设考虑装桌（如键盘+4%效率/鼠标+4.5%胜率）
            local equipped = false
            if inv.isPeripheral and inv.slot and (inv.quality == "mint" or inv.quality == "good") then
                local slots = s.p1.peripherals or {}
                if not slots[inv.slot] and (inv.slot == "keyboard" or inv.slot == "mouse" or inv.slot == "cooler") then
                    if Browser.EquipPeripheral(s, inv.uid) then
                        equipped = true
                    end
                end
            end
            if not equipped then
                if (inv.quality == "minor" or inv.quality == "good") and not inv.refurbished and (s.cash or 0) >= Browser.REFURBISH_COST + 40 and (s.p1.st.en or 0) >= 12 then
                    local estGain = math.floor((inv.marketVal or 100) * 0.14) - Browser.REFURBISH_COST
                    if estGain >= 8 then
                        Browser.RefurbishItem(s, inv.uid, "clean", rng)
                    end
                end
                if (s.p1.st.en or 0) >= 10 then
                    local bids = Browser.GenerateBids(s, inv.uid, rng)
                    if bids and #bids > 0 then
                        local bestI, bestP = 1, bids[1].price or 0
                        for bi, bd in ipairs(bids) do
                            if (bd.price or 0) > bestP then bestP = bd.price; bestI = bi end
                        end
                        Browser.AcceptBid(s, inv.uid, bestI)
                    end
                end
            end
        end
    end

    -- 咸鱼每日购入：挑选利润高的清仓箱/高折扣件（保留备选留存现金）
    local _, _, rem = Browser.GetDailyBuyQuota(s)
    local tries = 0
    while rem > 0 and tries < 6 and #(br.inventory or {}) < Browser.MAX_INV and (s.p1.st.en or 0) >= 18 do
        tries = tries + 1
        local bestUid, bestScore = nil, -1
        local sortedOffers = {}
        for _, o in ipairs(br.offers or {}) do sortedOffers[#sortedOffers + 1] = o end
        table.sort(sortedOffers, function(a, b) return (a.curPrice or a.askPrice or 0) > (b.curPrice or b.askPrice or 0) end)
        for _, o in ipairs(sortedOffers) do
            if not o.closed and (s.cash or 0) - allowReserveCash >= (o.curPrice or o.askPrice or 999) then
                if not o.probed and (s.p1.st.en or 0) >= 16 then
                    Browser.ProbeOffer(s, o.uid)
                end
                local priceNow = select(1, Browser.GetOfferPayPrice(s, o))
                if (s.cash or 0) - allowReserveCash >= priceNow then
                    if o.isBlindBox then
                        if o.inspectBand == "high" then
                            local sc = 65
                            if sc > bestScore then bestScore = sc; bestUid = o.uid end
                        end
                    elseif o.quality ~= "flaw" then
                        local expProfit = (o.marketVal or 0) * 0.94 - priceNow
                        if expProfit > 22 and expProfit > bestScore then
                            bestScore = expProfit
                            bestUid = o.uid
                        end
                    end
                end
            end
        end
        if not bestUid then break end
        -- 找到目标砍价后再买
        for _, o in ipairs(br.offers or {}) do
            if o.uid == bestUid then
                if not o.haggled and (s.p1.st.en or 0) >= 16 then
                    Browser.HaggleOffer(s, o.uid, "cut15", rng)
                end
                if not o.closed then
                    local priceNow = select(1, Browser.GetOfferPayPrice(s, o))
                    if (s.cash or 0) - allowReserveCash >= priceNow then
                        Browser.BuyOffer(s, o.uid)
                    end
                end
                break
            end
        end
        _, _, rem = Browser.GetDailyBuyQuota(s)
    end

    -- 顺手清完刚买的库存
    for idx = #(br.inventory or {}), 1, -1 do
        local inv = br.inventory[idx]
        if inv then
            if inv.isBlindBox and not inv.unboxed then
                Browser.UnboxItem(s, inv.uid, rng)
            end
            if not inv.inspected and (s.p1.st.en or 0) >= 8 then
                Browser.InspectInventory(s, inv.uid)
            end
            if inv.quality == "minor" and not inv.refurbished and (s.cash or 0) >= Browser.REFURBISH_COST + 40 and (s.p1.st.en or 0) >= 10 then
                Browser.RefurbishItem(s, inv.uid, "clean", rng)
            end
            if (s.p1.st.en or 0) >= 8 then
                local bids = Browser.GenerateBids(s, inv.uid, rng)
                if bids and #bids > 0 then
                    local bestI, bestP = 1, bids[1].price or 0
                    for bi, bd in ipairs(bids) do
                        if (bd.price or 0) > bestP then bestP = bd.price; bestI = bi end
                    end
                    Browser.AcceptBid(s, inv.uid, bestI)
                end
            end
        end
    end
end

local function doOptimalIdSniper(s, rng, reserveCash)
    local sn = IdSniper.Ensure(s, rng)
    if not sn then return end
    -- 1. 卖出满3天峰值账号或凉游止损
    for i = #(sn.holdings or {}), 1, -1 do
        local h = sn.holdings[i]
        if h then
            if not h.polished and h.hype ~= "cold" and (s.cash or 0) >= 30 and (s.p1.st.en or 0) >= 12 then
                IdSniper.PolishAccount(s, h.uid)
            end
            local shouldSell = (h.hype == "cold") or ((h.ageDays or 1) >= 4) or ((h.ageDays or 1) >= 3 and h.hype == "warm")
            if shouldSell and (s.p1.st.en or 0) >= 8 then
                IdSniper.SellHolding(s, h.uid, rng)
            end
        end
    end
    -- 2. 侦察今日新号，优先抢高胜率 hot/warm（绝不抢 cold）
    for _, o in ipairs(sn.offers or {}) do
        if #(sn.holdings or {}) >= IdSniper.MAX_HOLDINGS then break end
        if (s.p1.st.en or 0) < 16 then break end
        if not o.sniped and (s.cash or 0) - reserveCash >= (o.cost or 999) then
            if not o.probed then
                IdSniper.ProbeOffer(s, o.uid, rng)
            end
            local winProb = IdSniper.CalcOfferWinRate(s, o)
            local worth = (o.hype == "hot") or (o.hype == "warm" and winProb >= 0.58)
            if not o.probeFailed and worth and winProb >= 0.48 and (s.p1.st.en or 0) >= 12 then
                IdSniper.AttemptSnipe(s, o.uid, rng)
            end
        end
    end
end

local function doOptimalAuction(s, rng, reserveCash)
    local au = AuctionFlip.Ensure(s, rng)
    if not au then return end
    -- 1. 高于成本 18%+ 或贴吧确定利空时抛售（高收益出货）
    for _, cfg in ipairs(AuctionFlip.CATALOG) do
        local rec = au.holdings and au.holdings[cfg.id]
        local it = au.items and au.items[cfg.id]
        if rec and (rec.qty or 0) > 0 and it and (s.p1.st.en or 0) >= 8 then
            local ratio = (it.price or cfg.basePrice) / math.max(1, rec.avgCost or cfg.basePrice)
            local rum = au.rumors and au.rumors[cfg.id]
            local forceDump = rum and rum.verified and not rum.verifyFailed and ((rum.isTrue and rum.dir == "down") or (not rum.isTrue and rum.dir == "up"))
            if ratio >= 1.24 or (it.price >= cfg.maxPrice * 0.72 and ratio >= 1.12) or forceDump then
                AuctionFlip.Sell(s, cfg.id, "all", rng)
            end
        end
    end
    -- 2. 低吸：价格低于 basePrice * 0.85 或贴吧/验盘实锤看涨且价不高
    for _, cfg in ipairs(AuctionFlip.CATALOG) do
        local used, capMax = AuctionFlip.GetCapacity(s)
        if used >= capMax or (s.p1.st.en or 0) < 16 then break end
        local it = au.items and au.items[cfg.id]
        local rum = au.rumors and au.rumors[cfg.id]
        if it and rum and not rum.verified and (s.p1.st.en or 0) >= 15 then
            AuctionFlip.InspectRumor(s, cfg.id, rng)
        end
        local confirmedUp = rum and rum.verified and not rum.verifyFailed and ((rum.isTrue and rum.dir == "up") or (not rum.isTrue and rum.dir == "down"))
        if it and (it.price <= cfg.basePrice * 0.84 or (confirmedUp and it.price <= cfg.basePrice * 1.05)) then
            local budget = math.max(0, (s.cash or 0) - reserveCash)
            local wantQty = math.min(capMax - used, math.floor(budget / math.max(1, it.price)), 12)
            if wantQty >= 3 and (s.p1.st.en or 0) >= AuctionFlip.GetBuyEnergyCost(wantQty) + 6 then
                AuctionFlip.Buy(s, cfg.id, wantQty, rng)
            end
        end
    end
end

local function doOptimalEsports(s, rng)
    local es = EsportsApp.Ensure(s)
    if not es then return end
    -- 找熟练度最高的主游（毒奶粉默认最高）
    local bestG = "gold"
    local bestSk = 0
    for _, gk in ipairs({ "gold", "raid", "boost", "private" }) do
        local sk = (s.p1.skill and s.p1.skill[gk]) or 0
        if sk > bestSk then bestSk = sk; bestG = gk end
    end
    local cup = EsportsApp.GetCup(bestG)
    local b = es.bracket
    -- 当天如果已经到赛点就打满3轮拿奖金
    if b and b.status == "ready" or (b and b.status == "playing") then
        local guard = 0
        while es.bracket and (es.bracket.status == "ready" or es.bracket.status == "playing") and guard < 4 do
            guard = guard + 1
            local rCost = EsportsApp.GetRoundEnergyCost(es.bracket.round or 1)
            if (s.p1.st.en or 0) < rCost + 5 then break end
            local ok = EsportsApp.PlayCurrentRound(s, rng)
            if not ok then break end
        end
        return
    end
    -- 每3天1届，当熟练度>=18且现金充裕、精力充裕时报名
    if (not b or b.status == "idle" or (b.status == "done" and b.cycleIndex ~= es.cycleIndex)) then
        if bestSk >= 16 and s.cash >= (cup.entryFee + 40) and (s.p1.st.en or 0) >= 48 then
            EsportsApp.Register(s, bestG, rng)
        end
    end
end

local function doOptimalItemMarket(s, reserveCash)
    -- 装备交易行（08:00/20:00 两次调价）：低位吃进，高于均价 16% 卖出
    local held = ItemMarket.GetHeldList(s)
    for _, h in ipairs(held or {}) do
        if (s.p1.st.en or 0) < 8 then break end
        local sellP = ItemMarket.GetSellQuote(s, h.id, h.qty)
        local costTotal = (h.avgCost or 0) * h.qty
        if costTotal > 0 and sellP >= costTotal * 1.15 then
            ItemMarket.Sell(s, h.id, h.qty)
        end
    end
    local _, _, remBuy = ItemMarket.GetDailyBuyQuota(s)
    if remBuy <= 0 or (s.p1.st.en or 0) < 20 then return end
    -- 挑选跌破均价最多的低位饰品（不超过预算）
    local bestId, bestDiscount, bestQty = nil, 0, 0
    for _, meta in ipairs(ItemMarket.ITEMS or {}) do
        local p = ItemMarket.GetPrice(s, meta.id)
        local disc = 1.0 - (p / math.max(1, meta.base))
        local budget = math.max(0, (s.cash or 0) - reserveCash)
        if disc >= 0.14 and budget >= p * 1.05 and disc > bestDiscount then
            local maxQ = math.min(5, math.floor(budget / (p * 1.03)))
            if maxQ >= 1 and (s.p1.st.en or 0) >= ItemMarket.GetBuyEnergyCost(p * maxQ) + 10 then
                bestDiscount = disc
                bestId = meta.id
                bestQty = maxQ
            end
        end
    end
    if bestId and bestQty >= 1 then
        ItemMarket.Buy(s, bestId, bestQty)
    end
end

local function doInvestments(s)
    local p1 = s.p1
    local pps = (s.pandian and s.pandian.pricePerShare) or 3600
    local needToEnterP2 = math.max(0, PanDian.MANAGER_SHARE_MIN - ((s.pandian and s.pandian.sharePct) or 0)) * pps
    -- 1. 仅在早期(d<=6 且离盘店差>=14000)组装 ¥2,600 自配主力机(+30%全产出、+1窗、免卡顿)，后期留现金直接凑股份
    if not p1.customRig and (s.day or 1) <= 6 and s.cash >= Needs.CUSTOM_RIG_COST + 600 and needToEnterP2 > 14000 then
        Needs.BuyCustomRig(s)
    end
    -- 2. 高性价比电脑城外设：记忆棉护腰垫(¥65)与分屏盒子(¥240，仅早期买)
    if not p1.gear.chairPad and s.cash >= 350 and needToEnterP2 > 2000 then
        for _, g in ipairs(Items.GEAR) do
            if g.id == "chairPad" then Needs.BuyGear(s, g); break end
        end
    end
    if not p1.gear.dualBox and (s.day or 1) <= 7 and s.cash >= 900 and needToEnterP2 > 10000 then
        for _, g in ipairs(Items.GEAR) do
            if g.id == "dualBox" then Needs.BuyGear(s, g); break end
        end
    end
    -- 注：实测证明一阶段买 ¥5,800《梦幻东游》和 ¥600 城中村单间回本周期(>15天)长于最优进P2周期，属于拖慢毕业的重资产陷阱，故策略A跳过！
end

local function ensureCardAndSeat(s, useEsportsSeat)
    local p1 = s.p1
    local wantSeat = "hall"
    if useEsportsSeat and (p1.customRig or s.cash >= 1200) then
        wantSeat = "esports"
    end
    if p1.seat ~= wantSeat then
        GameEngine.SwitchSeatDirect(wantSeat)
    end
    if not p1.dualOpen and (p1.customRig or p1.seat == "esports" or p1.seat == "booth") then
        Work.ToggleDualOpen(s)
    end
    local minCard = (wantSeat == "esports") and 14 or 8
    if (p1.cardBalance or 0) < minCard then
        if s.cash >= 100 then
            GameEngine.RechargeCard("r100")
        elseif s.cash >= 50 then
            GameEngine.RechargeCard("r50")
        elseif s.cash >= 20 then
            GameEngine.RechargeCard("r20")
        end
    end
    if not p1.pcOnline and (p1.cardBalance or 0) >= 4 then
        GameEngine.BootPc()
    end
end

local function sellCurrencyAndBigReds(s, rng, forceSell)
    -- 大红藏品直接看市场估值高点变现，缺钱或收工时即出
    local brBag = s.p1 and s.p1.bigReds or {}
    for i = #brBag, 1, -1 do
        local e = brBag[i]
        if e then
            local p = ItemMarket.GetBigRedPrice(s, e)
            if p >= (e.baseVal or 100) * 1.05 or forceSell or s.cash < 500 then
                ItemMarket.SellBigRed(s, e.uid)
            end
        end
    end
    -- 仅在收工/缺钱/囤够>=25万/汇价>=1.25x时集中出金，避免每半小时白扣2点精力
    local abTrust = (s.npcs and s.npcs.abiao and s.npcs.abiao.trust) or 10
    local _, _, firstUnlocked = Market.AbiaoStats(s)
    for _, ck in ipairs({ "gold", "raid", "private" }) do
        local bal = Market.GetWallet(s, ck)
        local px = Market.GetPrice(s, ck)
        local base = (Market.GetMeta(ck).baseRate) or 1.25
        local needNow = forceSell or (s.cash < 200) or (bal >= 25) or (px >= base * 1.24)
        if bal >= 1.5 and needNow and (s.p1.st.en or 0) >= 6 then
            if firstUnlocked then
                if px >= base * 0.90 or forceSell or s.cash < 300 or bal >= 25 then
                    Market.Sell(s, "offline_first", rng, ck)
                end
            elseif abTrust < 30 and (s.day or 1) >= 2 and bal <= 18 then
                Market.Sell(s, "offline_after", rng, ck)
            elseif (s.p1.phoneLostDays or 0) == 0 and (px >= base * 0.95 or forceSell or s.cash < 300) then
                Market.Sell(s, "plat", rng, ck)
            end
        end
    end
end

local function openBestPcWindows(s, strategyMode)
    local p1 = s.p1
    if not p1.pcOnline or p1.sleeping or p1.mustRest then return end
    if (p1.st.en or 0) < 12 or (p1.st.fu or 0) <= 6 or (p1.st.he or 0) < 20 then return end

    local maxW = Work.GetMaxWindows(s)
    -- 先确保已有梦幻五开窗口全开满（最多2窗）
    local wantAcc = math.min(2, p1.accountTeams or 0)
    local wGuard1 = 0
    while Work.CountWindows(s, "account") < wantAcc and Work.CountWindows(s) < maxW and wGuard1 < 6 do
        wGuard1 = wGuard1 + 1
        if not Work.OpenWindow(s, "account") then break end
    end
    -- 如果有高胜率常规/大老板 QQ 派单（不碰低胜率高赔付 gamble 单防止破产）且精力>=22
    if strategyMode ~= "B" and (p1.st.en or 0) >= 22 and Work.CountSingleModeWindows(s) == 0 and Work.CountWindows(s) < maxW then
        local bd = p1.boostDispatch
        local bestOrd = nil
        local bestProfitPerEn = 0
        for _, o in ipairs((bd and bd.offers) or {}) do
            if o.gameKey == "boost" and (o.tier ~= "gamble") and (s.cash or 0) >= (o.deposit or 0) then
                local wr = Work.CalcOrderWinRate(s, o, false)
                if wr >= 0.78 then
                    local expNet = (o.reward or 50) * wr - (o.deposit or 0) * (1 - wr)
                    if expNet > bestProfitPerEn then
                        bestProfitPerEn = expNet
                        bestOrd = o
                    end
                end
            end
        end
        if bestOrd then
            bd.active = bestOrd
            Work.OpenWindow(s, "boost")
        end
    end
    -- 剩余窗口全部拉满《毒奶粉》3开稳产
    local maxGold = (Games.DATA.gold and Games.DATA.gold.maxSame) or 3
    local wGuard2 = 0
    while Work.CountWindows(s, "gold") < maxGold and Work.CountWindows(s) < maxW and wGuard2 < 6 do
        wGuard2 = wGuard2 + 1
        if not Work.OpenWindow(s, "gold") then break end
    end
    -- 如果是5窗主力机 + 只有0/1组梦幻，还可再投一刀999或第2组梦幻填满第5窗；保守起见优先梦幻/毒奶粉，不冒险去一刀防跑路扣心情
end

local function simulatePhase1(strategyMode, seed, recordDailyLog)
    local rng = Rng.New(seed)
    GameEngine.rng = rng
    local s = GameEngine.StartNewGame("street")
    local firstShare, dayTenCash
    s.p1.bgmPlaying = true -- 开局打开电脑轻摇滚，熬夜心情流失-35%（免费）

    -- 完整走完新手引导：核验身份证 -> 首充50送10 -> 对话完成 -> 开机上机
    GameEngine.VerifyIdCard()
    GameEngine.RechargeCard("r50")
    GameEngine.FinishOnboardingTalk()
    GameEngine.BootPc("hall")

    local dailyRows = {}
    local maxDays = 60
    local outerGuard = 0
    local lastSideHustleDay = 0
    local lastRecordedDay = 0

    while s.phase == 1 and (s.day or 1) <= maxDays and outerGuard < 150 do
        outerGuard = outerGuard + 1
        local curDay = s.day or 1
        if curDay >= 10 and not dayTenCash then dayTenCash = math.floor(s.cash) end
        local rbToday = 0
        local actionsNote = {}

        Tasks.Ensure(s)
        -- 早上每日固定动作：刷满短视频(+10精)、苏晚晴互动、免费尽调、领成就技能点
        if strategyMode ~= "B" then
            watchAllShortVideos(s, rng)
        end
        doDailyPanDianAndShareSteps(s)
        if s.phase ~= 1 then break end

        doOptimalSuWanqing(s)
        if strategyMode ~= "B" then
            doOptimalCrewSquad(s)
        end
        claimAndUpgradeTasksSkills(s, strategyMode == "B" and SKILL_PRIORITY_B or SKILL_PRIORITY_A)
        if s.phase ~= 1 then break end

        -- 白天循环推进（直到当天精力基本花完，进入睡眠）
        local dayGuard = 0
        while s.phase == 1 and dayGuard < 32 do
            dayGuard = dayGuard + 1
            rbToday = ensureNeedsHealthy(s, strategyMode == "C", rbToday)

            -- 副业窗口：每日 08:00 后及新一天集中跑一遍，不每30m空扫
            if strategyMode ~= "B" then
                local sideKey = (s.day or 1) * 10 + (((s.minute or 0) >= 8 * 60) and 2 or 1)
                if sideKey ~= lastSideHustleDay then
                    lastSideHustleDay = sideKey
                    local reserve = math.max(80, (s.day <= 2) and 35 or 80)
                    doOptimalTiebaAndBrowser(s, rng, reserve)
                    doOptimalIdSniper(s, rng, reserve)
                    if (s.cash or 0) >= 220 then
                        doOptimalAuction(s, rng, 100)
                        doOptimalItemMarket(s, 150)
                    end
                end
                doOptimalEsports(s, rng)
            end

            -- 第1天必须完成发传单/快递日结零工以拿下「出门跑趟零工」+满勤箱；次日及以后在缺钱或有日常要求时打零工
            local hasJobTask = false
            for _, dt in ipairs(Tasks.GetDailyTasks(s)) do
                if dt.cfg.id == "d_day_job" and not dt.claimed then hasJobTask = true end
            end
            if (s.p1.dayJobDoneDay or 0) ~= (s.day or 1) and (s.minute or 0) < 19 * 60 then
                local jobId = nil
                if curDay == 1 and (s.p1.st.en or 0) >= 50 and (s.p1.st.fu or 0) >= 35 then
                    jobId = "express" -- +¥95!
                elseif curDay == 1 and (s.p1.st.en or 0) >= 35 and (s.p1.st.fu or 0) >= 25 then
                    jobId = "flyer"   -- +¥55!
                elseif (hasJobTask or (s.cash or 0) < 220) and (s.p1.st.en or 0) >= 50 and (s.p1.st.fu or 0) >= 35 then
                    jobId = "express"
                end
                if jobId then
                    Work.DoDayJob(s, jobId, function(h) advanceP1Minutes(s, h * 60, false, false) end)
                    actionsNote[#actionsNote + 1] = jobId
                end
            end

            -- 策略 A/C 夜班顶班（第3天起，21:00-03:00，超高 ¥/精力 收益 + 副机产币）
            if strategyMode ~= "B" and NightShift.CanStart(s) then
                local act = NightShift.Start(s, rng)
                if act then
                    local nsGuard = 0
                    while s.p1.nightShift and s.p1.nightShift.active and not s.p1.nightShift.active.finished and nsGuard < 5 do
                        nsGuard = nsGuard + 1
                        local curEv = s.p1.nightShift.active.events[s.p1.nightShift.active.round]
                        if not curEv then break end
                        local bestC, bestProb = 1, 0
                        for ci, ch in ipairs(curEv.choices or {}) do
                            local pr = NightShift.GetChoiceWinRate(s, ch)
                            if pr > bestProb then bestProb = pr; bestC = ci end
                        end
                        if not NightShift.ResolveRound(s, bestC, rng) then break end
                    end
                    NightShift.Finish(s, function(m) advanceP1Minutes(s, m, false, false) end, rng)
                    actionsNote[#actionsNote + 1] = "夜班网管"
                end
            end

            sellCurrencyAndBigReds(s, rng, false)
            doInvestments(s)
            doDailyPanDianAndShareSteps(s)
            if s.pandian.sharePct > 0 and not firstShare then firstShare = s.day end
            claimAndUpgradeTasksSkills(s, strategyMode == "B" and SKILL_PRIORITY_B or SKILL_PRIORITY_A)
            if s.phase ~= 1 then break end

            if strategyMode == "C" and (s.p1.st.en or 0) < 18 and s.cash >= 7 and (s.p1.st.he or 0) >= 35 then
                Needs.BuyItem(s, Items.BAR[5], false)
                rbToday = rbToday + 1
            end

            if s.p1.mustRest or s.p1.sleeping or (s.p1.st.en or 0) <= 10 then
                break
            end

            ensureCardAndSeat(s, strategyMode ~= "B")
            if (s.p1.hallLagActive) then GameEngine.FixHallLag() end
            openBestPcWindows(s, strategyMode)

            local isLateForNight = ((s.minute or 0) >= 22 * 60 + 30)
            advanceP1Minutes(s, 30, isLateForNight and (s.p1.st.en or 0) >= 30, true)
            if (s.p1.hallLagActive) then GameEngine.FixHallLag() end
            claimAndUpgradeTasksSkills(s, strategyMode == "B" and SKILL_PRIORITY_B or SKILL_PRIORITY_A)
            if s.phase ~= 1 then break end

            if strategyMode ~= "B" then
                doOptimalEsports(s, rng)
            end
        end

        if s.phase ~= 1 then
            local ld = State.EnsureDailyLedger(s)
            dailyRows[#dailyRows + 1] = {
                day = s.day or curDay,
                enSpent = math.floor((s.p1.tasks and s.p1.tasks.dailyStats and s.p1.tasks.dailyStats.enSpent) or 0),
                enEnd = math.floor(s.p1.st.en or 0),
                cashEnd = math.floor(s.cash or 0),
                assetsEnd = math.floor(State.TotalAssets(s)),
                sharePct = (s.pandian and s.pandian.sharePct) or 0,
                pricePerShare = (s.pandian and s.pandian.pricePerShare) or 3600,
                tierRank = Tasks.GetTierOverview(s).displayRank or 0,
                dayIncome = math.floor(ld and ld.income or 0),
                notes = table.concat(actionsNote, "+") .. "->进二阶段",
            }
            break
        end

        -- 收工集中出金、再检一次股份与任务，随后睡眠回满精力
        sellCurrencyAndBigReds(s, rng, true)
        doInvestments(s)
        doDailyPanDianAndShareSteps(s)
        claimAndUpgradeTasksSkills(s, strategyMode == "B" and SKILL_PRIORITY_B or SKILL_PRIORITY_A)
        if s.phase ~= 1 then break end

        local ldSnap = State.EnsureDailyLedger(s)
        local enSpentSnapshot = math.floor((s.p1.tasks and s.p1.tasks.dailyStats and s.p1.tasks.dailyStats.enSpent) or 0)
        local enEndBeforeSleep = math.floor(s.p1.st.en or 0)
        local dayIncSnapshot = math.floor((ldSnap and ldSnap.income) or 0)

        local sleepOpt = s.p1.hasHome and "home" or ((s.cash >= 55) and "hostel" or "seat")
        if not s.p1.sleeping then
            Needs.Sleep(s, sleepOpt, rng)
        end
        local slGuard = 0
        while s.p1.sleeping and (s.p1.sleepLeft or 0) > 0 and slGuard < 30 do
            slGuard = slGuard + 1
            advanceP1Minutes(s, 30, false, false)
        end
        if s.p1.sleeping then
            s.p1.sleeping = false
            s.p1.mustRest = false
            s.p1.st.en = 100
        end
        Market.ProcessDuePayouts(s)

        if curDay > lastRecordedDay then
            lastRecordedDay = curDay
            dailyRows[#dailyRows + 1] = {
                day = curDay,
                enSpent = enSpentSnapshot,
                enEnd = enEndBeforeSleep,
                cashEnd = math.floor(s.cash or 0),
                assetsEnd = math.floor(State.TotalAssets(s)),
                sharePct = (s.pandian and s.pandian.sharePct) or 0,
                pricePerShare = (s.pandian and s.pandian.pricePerShare) or 3600,
                tierRank = Tasks.GetTierOverview(s).displayRank or 0,
                dayIncome = dayIncSnapshot,
                notes = (#actionsNote > 0 and table.concat(actionsNote, "+") or "挂机+副业") .. "|睡:" .. sleepOpt,
            }
        end
    end

    local enteredP2 = (s.phase == 2)
    print(string.format("[Pace] %s %d first=%d cash10=%d handover=%d share=%d cash=%d", strategyMode,
        seed, firstShare or 0, dayTenCash or 0, enteredP2 and s.day or 0, s.pandian.sharePct, math.floor(s.cash)))
    return {
        seed = seed,
        strategy = strategyMode,
        enteredP2 = enteredP2,
        daysToP2 = enteredP2 and (s.day or 999) or 999,
        finalCash = math.floor(s.cash or 0),
        sharePct = (s.pandian and s.pandian.sharePct) or 0,
        pricePerShare = (s.pandian and s.pandian.pricePerShare) or 3600,
        tierRank = Tasks.GetTierOverview(s).displayRank or 0,
        xp = (s.p1.tasks and s.p1.tasks.xp) or 0,
        totalEarnedP1 = math.floor(s.p1.totalEarnedP1 or 0),
        suwanqingTrust = math.floor((s.p1.suwanqing and s.p1.suwanqing.trust) or 0),
        suwanqingRetained = (s.p2 and s.p2.suwanqingRetained == true) or false,
        customRig = (s.p1.customRig == true),
        accountTeams = s.p1.accountTeams or 0,
        flipsProfit = math.floor((s.p1.browser and s.p1.browser.profitTotal) or 0),
        sniperProfit = math.floor((s.p1.idSniper and s.p1.idSniper.profitTotal) or 0),
        auctionProfit = math.floor((s.p1.auction and s.p1.auction.profitTotal) or 0),
        esportsPrize = math.floor((s.p1.esports and s.p1.esports.totalPrize) or 0),
        nightShifts = (s.p1.nightShift and s.p1.nightShift.totalDone) or 0,
        dailyRows = dailyRows,
        endState = s,
    }
end

-- ============================================================================
-- 二阶段最优决策（全硬件 + 全分区 + 51%老板 + 吞并星耀 + 100%独资 + 全扩张 5店3冠）
-- ============================================================================
local function calcOptimalP2Prices(s)
    local p2 = s.p2
    local cap = CafeSim.Capacity(s)
    local cycle = Clock.GetCycle(s.day)
    local hwScore = p2.upgrades.pc * 0.22 + p2.upgrades.monitor * 0.14 + p2.upgrades.chair * 0.12
        + p2.upgrades.ac * 0.12 + p2.upgrades.net * 0.14 + (p2.licensed and 0.25 or 0)
    local repMul = 0.55 + (p2.reputation or 3.0) * 0.22
    local promoMul = (p2.promoActive == "promo_night") and 1.18 or 1.0
    local warPenalty = (p2.competitor and p2.competitor.priceWarDays > 0) and 0.80 or 1.0
    local hallCap, espCap, boothCap = CafeSim.ZoneCapacities(s)

    local maxWHall = 4.8 + (p2.upgrades.pc or 1) * 1.3 + (p2.reputation - 3.0) * 1.2
    local maxWEsp  = 10.5 + (p2.upgrades.pc or 1) * 1.8 + (p2.upgrades.monitor or 0) * 1.2 + (p2.reputation - 3.0) * 1.6
    local maxWBo   = 18.0 + (p2.upgrades.pc or 1) * 2.2 + (p2.upgrades.chair or 0) * 1.4 + (p2.reputation - 3.0) * 2.0

    local function calcAccept(p, maxW)
        if p <= maxW then return math.min(1.24, 1.0 + math.max(0, (maxW - p) * 0.045)) end
        return math.max(0.18, 1.0 - (p - maxW) * 0.14)
    end

    -- 以晚高峰(1.25)和午间(0.95)加权平均，在保证单小时 walked <= 1 尽量不扣口碑下求每区最佳票价
    local function bestZonePrice(zCap, ratio, maxW, tw)
        if zCap <= 0 then return math.max(2, math.floor(maxW)) end
        local baseDem = cap * 0.44 * tw * cycle.traffic * repMul * (0.7 + hwScore * 0.35) * promoMul * warPenalty
        if p2.policyBrickFriendly then baseDem = baseDem + 3 end
        local bestP, bestScore = math.max(2, math.floor(maxW)), -1
        for p = 2, 35 do
            local d = baseDem * ratio * calcAccept(p, maxW)
            local seated = math.min(zCap, math.floor(d))
            local walked = math.max(0, math.floor(d + 0.5) - seated)
            local rev = seated * p - (walked > 1 and walked * 0.8 or 0)
            if rev > bestScore then
                bestScore = rev
                bestP = p
            end
        end
        return bestP
    end

    p2.prices.hall.day = bestZonePrice(hallCap, 0.56, maxWHall, 0.95)
    p2.prices.hall.night = bestZonePrice(hallCap, 0.56, maxWHall, 1.15)
    p2.prices.esports.day = bestZonePrice(espCap, 0.30, maxWEsp, 0.95)
    p2.prices.esports.night = bestZonePrice(espCap, 0.30, maxWEsp, 1.15)
    p2.prices.booth.day = bestZonePrice(boothCap, 0.14, maxWBo, 0.95)
    p2.prices.booth.night = bestZonePrice(boothCap, 0.14, maxWBo, 1.15)
end

local function isAllGraduated(s)
    local p2 = s.p2
    local pd = s.pandian or {}
    if (pd.sharePct or 0) < 100 then return false end
    for _, u in ipairs(P2Data.UPGRADES) do
        if (p2.upgrades[u.key] or 1) < u.maxLv then return false end
    end
    for _, z in ipairs(P2Data.ZONES) do
        if not p2.zones[z.key] then return false end
    end
    if not (p2.competitor and p2.competitor.acquired) then return false end
    local ex = p2.expansion or {}
    if (ex.branches or 1) < 5 then return false end
    if not ex.esportsHotel then return false end
    if not ex.studioBranch then return false end
    if not ex.esportsTeam or (ex.teamWins or 0) < 3 then return false end
    if (p2.reputation or 0) < 4.95 then return false end
    return true
end

local function simulatePhase2(p1Result, seed)
    local rng = Rng.New(seed + 50000)
    -- 深拷贝 p1 结束状态再载入 GameEngine
    local s = State.Migrate(p1Result.endState)
    GameEngine.LoadStateIntoPlay(s)
    GameEngine.rng = rng
    s = GameEngine.state
    local p2 = s.p2

    local p1EndDay = p1Result.daysToP2
    local p2StartDay = s.day or p1EndDay

    -- 确保苏晚晴如果已留任开自动补货，如果未留任尽快招入员工
    local lastRechargePromoDay = -99
    local dailyRows = {}
    local mil = {
        boss51Day = nil,
        rivalAcquiredDay = nil,
        sole100Day = nil,
        allHwZonesDay = nil,
        firstEndingDay = nil,
        firstEndingId = nil,
        graduatedDay = nil,
    }

    local maxP2Days = 160
    for cDay = 1, maxP2Days do
        -- 每日开门前：签到、看库存、招募关键员工、营销、二手硬件批发验货捡漏、直接升级与扩张
        CafeSim.ClaimCheckin(s, string.format("2026-01-%02d", ((cDay - 1) % 28) + 1) .. "-" .. tostring(cDay))

        -- 关键高性价比员工（最多招苏晚晴 + 小晴 + 老张；若小刘已留任则不需小陈）
        local hasStaff = {}
        for _, st in ipairs(p2.staff or {}) do hasStaff[st.id] = true end
        if not hasStaff.suwanqing_mgr and p2.suwanqingRetained then
            CafeSim.HireStaff(s, "suwanqing_mgr")
            hasStaff.suwanqing_mgr = true
        end
        if not hasStaff.barista_c and s.cash >= 600 then
            CafeSim.HireStaff(s, "barista_c")
            hasStaff.barista_c = true
        end
        if not hasStaff.tech_b and s.cash >= 1500 then
            CafeSim.HireStaff(s, "tech_b")
            hasStaff.tech_b = true
        end
        if not hasStaff.suwanqing_mgr and not hasStaff.clerk_a and not p2.xiaoliuManager and s.cash >= 1200 then
            CafeSim.HireStaff(s, "clerk_a")
            hasStaff.clerk_a = true
        end

        -- 水吧补货保底
        local bs = p2.barStock or {}
        if (bs.drinks or 0) < 35 and s.cash >= 55 then CafeSim.RestockBar(s, "drinks") end
        if (bs.noodles or 0) < 30 and s.cash >= 70 then CafeSim.RestockBar(s, "noodles") end
        if (bs.meals or 0) < 20 and s.cash >= 110 then CafeSim.RestockBar(s, "meals") end

        -- 正版授权 & 校园赛口碑营销
        if (not p2.licensed or (p2.licenseDays or 0) <= 1) and s.cash >= 3500 then
            CafeSim.RunMarketing(s, "license")
        end
        if not p2.promoActive then
            if p2.reputation < 4.75 and s.cash >= 2800 then
                CafeSim.RunMarketing(s, "promo_local")
            elseif s.cash >= 1400 then
                CafeSim.RunMarketing(s, "promo_night")
            end
        end
        -- 合法限频：每 7 天最多一次充 100 送 30 现金流促销（资金紧时回笼现金）
        if cDay - lastRechargePromoDay >= 7 and s.cash < 5000 then
            CafeSim.RunMarketing(s, "promo_recharge")
            lastRechargePromoDay = cDay
        end

        -- 商战反制与收购星耀馆（Ch7起）
        if s.chapter >= 7 and p2.competitor and not p2.competitor.acquired then
            local comp = p2.competitor
            if (comp.priceWarDays or 0) > 0 and s.cash >= 800 then
                Competitor.ExecuteAction(s, "member_coupon")
            end
            if (comp.reviewAttackDays or 0) > 0 and s.cash >= 1800 then
                Competitor.ExecuteAction(s, "esports_show")
            end
            if (comp.countered or 0) < 3 or (comp.threat or 45) > 25 then
                if s.cash >= 2200 then
                    Competitor.ExecuteAction(s, (comp.countered or 0) % 2 == 0 and "esports_show" or "license_banner")
                end
            end
            if (comp.threat or 45) <= 25 and (comp.countered or 0) >= 3 and s.cash >= 68500 then
                Competitor.ExecuteAction(s, "acquire_rival")
                if not mil.rivalAcquiredDay then mil.rivalAcquiredDay = cDay end
            end
        end

        -- 硬件批发捡漏（每日限 3 次，先验货：如果当前最缺高价硬件如pc/monitor/periph则买gpu_box ¥4500）
        local needBoxUpg = ((p2.upgrades.pc or 1) < 4) or ((p2.upgrades.monitor or 1) < 3) or ((p2.upgrades.periph or 1) < 3)
        if needBoxUpg and s.cash >= 16000 then
            for _ = 1, 3 do
                if s.cash < 6000 then break end
                local insp = CafeSim.InspectHardwareBatch(s, "gpu_box", rng)
                if insp and insp.band ~= "low" then
                    local pb = CafeSim.OpenHardwareBox(s, "gpu_box", rng)
                    if pb then
                        local uKey = pb.upgradeKey
                        local uMax = 1
                        for _, u in ipairs(P2Data.UPGRADES) do if u.key == uKey then uMax = u.maxLv end end
                        if uKey and (p2.upgrades[uKey] or 1) < uMax then
                            CafeSim.ResolveHardwareBox(s, "install")
                        else
                            CafeSim.ResolveHardwareBox(s, "sell")
                        end
                    end
                else
                    break
                end
            end
        end

        -- 按 ROI 顺序决定今日大额资本支出（留足 ¥1,500 日常现金防透支）
        local reserveP2 = 1500
        -- A) 优先把高性价比小件与扩建52机弄满（52机 = 日营收近翻倍！），以及早期4区
        local buyPlan = {
            -- { kind="upg"|"zone"|"share51"|"exp"|"share100", key=... }
            { kind = "upg",  key = "diskless" }, -- ¥7,500 省60%维修
            { kind = "upg",  key = "periph" },   -- 5k / 15k
            { kind = "upg",  key = "chair" },    -- 6.5k / 18k
            { kind = "upg",  key = "ac" },       -- 9.5k
            { kind = "upg",  key = "net" },      -- 6k / 19k
            { kind = "upg",  key = "monitor" },  -- 8k / 24k
            { kind = "upg",  key = "pc" },       -- 12k / 32k / 68k
            { kind = "zone", key = "bar" },      -- ¥11,000 水吧销量+45%
            { kind = "zone", key = "fiveStack" },-- ¥14,000 +5包房机位 & 电竞区+10%
            { kind = "upg",  key = "expand" },   -- ¥55,000 -> 28机扩52机!
            { kind = "zone", key = "lounge" },   -- ¥9,000 包夜+25%
            { kind = "zone", key = "stream" },   -- ¥18,000 +2机位 +0.03★/天
        }
        -- 先把盘古小硬件和扩52机买起来（扩52机与升级完成后再买51%股份大幅省老王分成，或先攒到¥15,000再冲）
        for _, step in ipairs(buyPlan) do
            if step.kind == "upg" then
                local cur = p2.upgrades[step.key] or 1
                local uCfg = nil
                for _, u in ipairs(P2Data.UPGRADES) do if u.key == step.key then uCfg = u break end end
                if uCfg and cur < uCfg.maxLv then
                    local cost = uCfg.costs[cur + 1] or 999999
                    -- 对于最贵的 pc Lv4(68k)，先扩52机再升
                    if not (step.key == "pc" and cur == 3 and (p2.upgrades.expand or 1) < 2) then
                        if s.cash - reserveP2 >= cost then
                            CafeSim.BuyUpgrade(s, step.key)
                        end
                    end
                end
            elseif step.kind == "zone" then
                if not p2.zones[step.key] then
                    for _, z in ipairs(P2Data.ZONES) do
                        if z.key == step.key and s.cash - reserveP2 >= z.cost then
                            CafeSim.UnlockZone(s, step.key)
                        end
                    end
                end
            end
        end

        -- 52机与核心升级完备后，若现金够一次性冲51%大老板或逐步增持降低老王抽成(31%->9.8%)
        local curShare = (s.pandian and s.pandian.sharePct) or 11
        local pps = (s.pandian and s.pandian.pricePerShare) or 3400
        if curShare < 51 and (p2.upgrades.expand or 1) >= 2 and s.cash >= pps * 5 + 4000 then
            local maxBuy = math.min(51 - curShare, math.floor((s.cash - 3000) / pps))
            if maxBuy >= 1 then
                GameEngine.BuyCafeShares(maxBuy)
            end
        end
        curShare = (s.pandian and s.pandian.sharePct) or 11
        if curShare >= 51 and not mil.boss51Day then mil.boss51Day = cDay end

        -- 扩张期（≥51%之后或同时先建高回报被动收入资产：训练基地 +¥1,100/日、电竞酒店 +¥2,400/日、连锁分店 +¥1,950/日、战队夺3冠）
        local ex = p2.expansion or {}
        if curShare >= 51 then
            if not ex.studioBranch then
                local stCost = Expansion.GetItemCost(s, P2Data.EXPANSIONS[3])
                if s.cash - reserveP2 >= stCost then Expansion.Buy(s, "studio_b") end
            end
            if not ex.esportsHotel and s.cash - reserveP2 >= 220000 then
                Expansion.Buy(s, "hotel")
            end
            -- 吞并星耀馆后（或若资金充裕）再开连锁分店，避免和星耀馆¥68k吞并抢资金
            if (p2.competitor and p2.competitor.acquired or s.chapter < 7) and (ex.branches or 1) < 5 and s.cash - reserveP2 >= 180000 then
                Expansion.Buy(s, "branch")
            end
            if not ex.esportsTeam and s.cash - reserveP2 >= 135000 then
                Expansion.Buy(s, "team")
            end
            -- 每日最多打 1 场城市联赛（避免同日无限刷奖金）
            if ex.esportsTeam and (ex.teamWins or 0) < 3 and s.cash >= 3500 then
                local mData = Expansion.PrepareTournamentMatch(s, "carry", rng, false)
                if mData then
                    Expansion.CommitTournamentResult(s, mData)
                end
            end
        end

        -- 收尾阶段购买至 100% 独资股份
        curShare = (s.pandian and s.pandian.sharePct) or 11
        if curShare >= 51 and curShare < 100 and (ex.branches or 1) >= 2 and s.cash >= pps * 5 + 6000 then
            local maxBuy = math.min(100 - curShare, math.floor((s.cash - 4000) / pps))
            if maxBuy >= 1 then
                GameEngine.BuyCafeShares(maxBuy)
            end
        end
        curShare = (s.pandian and s.pandian.sharePct) or 11
        if curShare >= 100 and not mil.sole100Day then mil.sole100Day = cDay end

        -- 开门前按当日硬装/星级/季节算最优日夜票价
        calcOptimalP2Prices(s)

        -- 开门营业并跑完 10:00~24:00 整天
        CafeSim.StartDay(s)
        for _ = 1, 15 do
            p2.minute = p2.minute + 60
            CafeSim.StepHour(s, rng)
            -- 点击所有场景气泡（币直接收、故障修好、奇案直接查破！）
            local bsCopy = {}
            for _, b in ipairs(p2.daily.bubbles or {}) do bsCopy[#bsCopy + 1] = b.id end
            for _, bid in ipairs(bsCopy) do
                CafeSim.CollectBubble(s, bid, rng)
            end
            if p2.mystery and not p2.mystery.solved and not p2.mystery.failed then
                CafeMystery.Accuse(s, p2.mystery.culpritIdx or 1)
                CafeMystery.Clear(s)
            end
            -- 立即处理投诉保星级
            local cGuard = 0
            while #(p2.daily.complaints or {}) > 0 and s.cash >= 50 and cGuard < 20 do
                cGuard = cGuard + 1
                if not CafeSim.ResolveComplaint(s, 1) then break end
            end
        end

        Competitor.TickDaily(s, rng)
        local rep = CafeSim.FinishDay(s, rng)

        -- 章节推进检测（同 GameEngine.Update）
        if s.chapter == 5 and (p2.upgradesDone or 0) >= 3 and p2.reputation >= 3.6 then
            s.chapter = 6
        elseif s.chapter == 6 and p2.level >= 4 and p2.reputation >= 4.2 then
            s.chapter = 7
        elseif s.chapter == 7 and (p2.competitor.countered or 0) >= 2 and p2.reputation >= 4.4 then
            s.chapter = 8
        end

        if p2.competitor and p2.competitor.acquired and not mil.rivalAcquiredDay then
            mil.rivalAcquiredDay = cDay
        end
        if (s.pandian and s.pandian.sharePct or 0) >= 51 and not mil.boss51Day then
            mil.boss51Day = cDay
        end
        if (s.pandian and s.pandian.sharePct or 0) >= 100 and not mil.sole100Day then
            mil.sole100Day = cDay
        end
        if not mil.allHwZonesDay then
            local okAll = true
            for _, u in ipairs(P2Data.UPGRADES) do
                if (p2.upgrades[u.key] or 1) < u.maxLv then okAll = false; break end
            end
            if okAll then
                for _, z in ipairs(P2Data.ZONES) do
                    if not p2.zones[z.key] then okAll = false; break end
                end
            end
            if okAll then mil.allHwZonesDay = cDay end
        end

        -- 检测首个结局触发（但不中断全毕业仿真，模拟选“继续无尽模式”）
        local ending = Expansion.CheckEnding(s)
        if ending and not mil.firstEndingDay then
            mil.firstEndingDay = cDay
            mil.firstEndingId = ending.id
            s.endlessMode = true
        end

        dailyRows[#dailyRows + 1] = {
            p2Day = cDay,
            totalDay = p1EndDay + cDay - 1,
            grossRev = rep and rep.grossRev or 0,
            totalCost = rep and rep.totalCost or 0,
            ownerCut = rep and rep.ownerCut or 0,
            netProfit = rep and rep.netProfit or 0,
            dividendPaid = rep and rep.dividendPaid or 0,
            cashEnd = math.floor(s.cash or 0),
            rep = round2(p2.reputation),
            sharePct = (s.pandian and s.pandian.sharePct) or 11,
            branches = (p2.expansion and p2.expansion.branches) or 1,
            teamWins = (p2.expansion and p2.expansion.teamWins) or 0,
            upgradesDone = p2.upgradesDone or 0,
            hallDayP = p2.prices.hall.day,
            espDayP = p2.prices.esports.day,
            boDayP = p2.prices.booth.day,
        }
        clearRuntimeQueues()

        if isAllGraduated(s) then
            mil.graduatedDay = cDay
            break
        end
    end

    return {
        seed = seed,
        p1Days = p1EndDay,
        p2DaysToGrad = mil.graduatedDay or maxP2Days,
        totalDaysToGrad = p1EndDay + (mil.graduatedDay or maxP2Days) - 1,
        graduated = (mil.graduatedDay ~= nil),
        boss51Day = mil.boss51Day,
        rivalAcquiredDay = mil.rivalAcquiredDay,
        sole100Day = mil.sole100Day,
        allHwZonesDay = mil.allHwZonesDay,
        firstEndingDay = mil.firstEndingDay,
        firstEndingId = mil.firstEndingId or "none",
        finalCash = math.floor(s.cash or 0),
        finalRep = round2(p2.reputation),
        finalLevel = p2.level or 1,
        totalRevP2 = math.floor(p2.totalRevP2 or 0),
        totalDividends = math.floor((s.pandian and s.pandian.totalDividends) or 0),
        dailyRows = dailyRows,
    }
end

-- ============================================================================
-- 分帧执行并生成完整产物文件
-- ============================================================================
local p1ResultsA, p1ResultsB, p1ResultsC = {}, {}, {}
local p2Results = {}

local function writeTextFile(path, text)
    if not io or not io.open then return false end
    local ok, f = pcall(io.open, path, "w")
    if ok and f then
        f:write(text)
        f:close()
        return true
    end
    return false
end

local function emitArtifact(name, text)
    local wrote = writeTextFile(OUT_DIR .. "/" .. name, text)
    if not wrote then
        print("@@FILE_BEGIN:" .. name .. "@@")
        print(text)
        print("@@FILE_END:" .. name .. "@@")
    else
        print("[SimSave] wrote " .. OUT_DIR .. "/" .. name .. " (" .. #text .. " bytes)")
    end
end

if _G.WANGBA_BALANCE_ONLY then
    for i, seed in ipairs(SEEDS) do
        for j, mode in ipairs(_G.WANGBA_INCREMENTAL and {"B"} or {"A", "B", "C"}) do
            V.atFrame(1 + i + (j - 1) * #SEEDS, function()
                local result = simulatePhase1(mode, seed)
                V.assert(result.enteredP2 and result.sharePct >= PanDian.MANAGER_SHARE_MIN, mode .. seed)
            end)
        end
    end
    return
end

-- 分帧调度：每帧严格仅跑 1 个种子（防止单帧超阈值），共 40 个独立帧任务
for idx = 1, #SEEDS do
    local sd = SEEDS[idx]
    V.atFrame(1 + idx, function()
        local t0 = os and os.clock and os.clock() or 0
        local res = simulatePhase1("A", sd)
        p1ResultsA[idx] = res
        local dtS = (os and os.clock and os.clock() or 0) - t0
        print(string.format("[SimFrame %d] P1-A seed=%d day=%d phase=%d cash=%d dt=%.2fs",
            1 + idx, sd, res.daysToP2, res.enteredP2 and 2 or 1, res.finalCash, dtS))
    end)
    V.atFrame(11 + idx, function()
        local res = simulatePhase1("B", sd)
        p1ResultsB[idx] = res
        print(string.format("[SimFrame %d] P1-B seed=%d day=%d phase=%d",
            11 + idx, sd, res.daysToP2, res.enteredP2 and 2 or 1))
    end)
    V.atFrame(21 + idx, function()
        local res = simulatePhase1("C", sd)
        p1ResultsC[idx] = res
        print(string.format("[SimFrame %d] P1-C seed=%d day=%d phase=%d",
            21 + idx, sd, res.daysToP2, res.enteredP2 and 2 or 1))
    end)
    V.atFrame(31 + idx, function()
        local resA = p1ResultsA[idx]
        V.assert(resA and resA.enteredP2, "策略A未进入阶段2 seed=" .. tostring(sd))
        local r2 = simulatePhase2(resA, sd)
        p2Results[idx] = r2
        print(string.format("[SimFrame %d] P2 seed=%d: P1=%dd -> 51%%=+%dd, 首结局=%s(+%dd), 吞并=+%dd, 独资=+%dd, 全满毕业=+%dd (总%d天)",
            31 + idx, sd, r2.p1Days, r2.boss51Day or -1, r2.firstEndingId, r2.firstEndingDay or -1,
            r2.rivalAcquiredDay or -1, r2.sole100Day or -1, r2.p2DaysToGrad, r2.totalDaysToGrad))
    end)
end

V.atFrame(43, function()
    local function summarizeP1(list, label)
        local days, earned, cashs = {}, {}, {}
        local flips, snipers, auctions, esports, shifts = {}, {}, {}, {}, {}
        local ppsArr, customRigCnt = {}, 0
        for _, r in ipairs(list) do
            days[#days + 1] = r.daysToP2
            earned[#earned + 1] = r.totalEarnedP1
            cashs[#cashs + 1] = r.finalCash
            flips[#flips + 1] = r.flipsProfit
            snipers[#snipers + 1] = r.sniperProfit
            auctions[#auctions + 1] = r.auctionProfit
            esports[#esports + 1] = r.esportsPrize
            shifts[#shifts + 1] = r.nightShifts
            ppsArr[#ppsArr + 1] = r.pricePerShare
            if r.customRig then customRigCnt = customRigCnt + 1 end
        end
        return {
            label = label,
            n = #list,
            daysMin = math.floor(sortedPercentile(days, 0)),
            daysMedian = math.floor(sortedPercentile(days, 0.5)),
            daysP90 = math.floor(sortedPercentile(days, 0.9)),
            daysAvg = round2(meanOf(days)),
            earnedAvg = math.floor(meanOf(earned)),
            sharePriceAvg = math.floor(meanOf(ppsArr)),
            customRigRate = round2(customRigCnt / math.max(1, #list)),
            avgFlips = math.floor(meanOf(flips)),
            avgSniper = math.floor(meanOf(snipers)),
            avgAuction = math.floor(meanOf(auctions)),
            avgEsports = math.floor(meanOf(esports)),
            avgNightShifts = round2(meanOf(shifts)),
        }
    end

    local sumA = summarizeP1(p1ResultsA, "策略A·标准最优全能流")
    local sumB = summarizeP1(p1ResultsB, "策略B·纯上机搬砖+任务对照流")
    local sumC = summarizeP1(p1ResultsC, "策略C·无限红牛极限压测")

    local p2GradDays, p2TotalDays, boss51Days, firstEndDays, rivalDays, sole100Days, hwAllDays = {}, {}, {}, {}, {}, {}, {}
    local gradCount = 0
    for _, r in ipairs(p2Results) do
        if r.graduated then gradCount = gradCount + 1 end
        p2GradDays[#p2GradDays + 1] = r.p2DaysToGrad
        p2TotalDays[#p2TotalDays + 1] = r.totalDaysToGrad
        boss51Days[#boss51Days + 1] = r.boss51Day or 999
        firstEndDays[#firstEndDays + 1] = r.firstEndingDay or 999
        rivalDays[#rivalDays + 1] = r.rivalAcquiredDay or 999
        sole100Days[#sole100Days + 1] = r.sole100Day or 999
        hwAllDays[#hwAllDays + 1] = r.allHwZonesDay or 999
    end

    local sumP2 = {
        n = #p2Results,
        graduatedCount = gradCount,
        p2DaysMin = math.floor(sortedPercentile(p2GradDays, 0)),
        p2DaysMedian = math.floor(sortedPercentile(p2GradDays, 0.5)),
        p2DaysP90 = math.floor(sortedPercentile(p2GradDays, 0.9)),
        p2DaysAvg = round2(meanOf(p2GradDays)),
        totalDaysMedian = math.floor(sortedPercentile(p2TotalDays, 0.5)),
        totalDaysAvg = round2(meanOf(p2TotalDays)),
        boss51Median = math.floor(sortedPercentile(boss51Days, 0.5)),
        firstEndingMedian = math.floor(sortedPercentile(firstEndDays, 0.5)),
        rivalAcquiredMedian = math.floor(sortedPercentile(rivalDays, 0.5)),
        allHwZonesMedian = math.floor(sortedPercentile(hwAllDays, 0.5)),
        sole100Median = math.floor(sortedPercentile(sole100Days, 0.5)),
    }

    -- 挑选策略 A 与 P2 的代表性中位数局导出完整每日 CSV
    local sortedA = {}
    for _, r in ipairs(p1ResultsA) do sortedA[#sortedA + 1] = r end
    table.sort(sortedA, function(a, b) return a.daysToP2 < b.daysToP2 end)
    local repA = sortedA[math.ceil(#sortedA / 2)]

    local sortedP2 = {}
    for _, r in ipairs(p2Results) do sortedP2[#sortedP2 + 1] = r end
    table.sort(sortedP2, function(a, b) return a.p2DaysToGrad < b.p2DaysToGrad end)
    local repP2 = sortedP2[math.ceil(#sortedP2 / 2)]

    local p1Csv = { "day,enSpent,enBeforeSleep,cashEnd,assetsEnd,sharePct,pricePerShare,tierRank,dayIncome,notes" }
    for _, row in ipairs(repA.dailyRows) do
        p1Csv[#p1Csv + 1] = string.format("%d,%d,%d,%d,%d,%d,%d,%d,%d,%q",
            row.day, row.enSpent, row.enEnd, row.cashEnd, row.assetsEnd,
            row.sharePct, row.pricePerShare, row.tierRank, row.dayIncome, row.notes)
    end
    emitArtifact("phase1_optimal_daily.csv", table.concat(p1Csv, "\n"))

    local p2Csv = { "p2Day,totalDay,grossRev,totalCost,ownerCut,netProfit,dividendPaid,cashEnd,rep,sharePct,branches,teamWins,upgradesDone,hallDayP,espDayP,boDayP" }
    for _, row in ipairs(repP2.dailyRows) do
        p2Csv[#p2Csv + 1] = string.format("%d,%d,%d,%d,%d,%d,%d,%d,%.2f,%d,%d,%d,%d,%d,%d,%d",
            row.p2Day, row.totalDay, row.grossRev, row.totalCost, row.ownerCut, row.netProfit,
            row.dividendPaid, row.cashEnd, row.rep, row.sharePct, row.branches, row.teamWins,
            row.upgradesDone, row.hallDayP, row.espDayP, row.boDayP)
    end
    emitArtifact("phase2_optimal_daily.csv", table.concat(p2Csv, "\n"))

    local seedRuns = {}
    for i = 1, #SEEDS do
        local a = p1ResultsA[i]
        local b = p1ResultsB[i]
        local c = p1ResultsC[i]
        local p2 = p2Results[i]
        seedRuns[#seedRuns + 1] = {
            seed = SEEDS[i],
            p1A_days = a.daysToP2, p1A_earned = a.totalEarnedP1, p1A_pps = a.pricePerShare,
            p1A_flips = a.flipsProfit, p1A_sniper = a.sniperProfit, p1A_auction = a.auctionProfit,
            p1A_esports = a.esportsPrize, p1A_shifts = a.nightShifts,
            p1B_days = b.daysToP2,
            p1C_days = c.daysToP2,
            p2_daysToGrad = p2.p2DaysToGrad,
            p2_totalDaysToGrad = p2.totalDaysToGrad,
            p2_boss51Day = p2.boss51Day,
            p2_firstEndingDay = p2.firstEndingDay,
            p2_firstEndingId = p2.firstEndingId,
            p2_rivalAcquiredDay = p2.rivalAcquiredDay,
            p2_allHwZonesDay = p2.allHwZonesDay,
            p2_sole100Day = p2.sole100Day,
            p2_graduated = p2.graduated,
        }
    end

    local summaryObj = {
        generatedAt = os and os.date and os.date("%Y-%m-%d %H:%M:%S") or "sim",
        phase1 = { strategyA = sumA, strategyB = sumB, strategyC = sumC },
        phase2 = sumP2,
        representativeSeeds = { p1A = repA.seed, p2 = repP2.seed },
        runs = seedRuns,
    }
    emitArtifact("optimal_sim_summary.json", cjson.encode(summaryObj))

    V.assert(sumA.n == 10 and sumB.n == 10 and sumC.n == 10 and sumP2.n == 10, "仿真样本数不足")
    V.assert(sumP2.graduatedCount == 10, "存在未能在上限内完成全满毕业的样本: " .. tostring(sumP2.graduatedCount))
    print(string.format("[PASS] 全流程最优解仿真完成！P1最优(策略A)中位=%d天(均%.2f), 纯搬砖(B)中位=%d天, 红牛压测(C)中位=%d天 | P2全满毕业中位=+%d天(均%.2f), 合计总天数中位=%d天",
        sumA.daysMedian, sumA.daysAvg, sumB.daysMedian, sumC.daysMedian, sumP2.p2DaysMedian, sumP2.p2DaysAvg, sumP2.totalDaysMedian))
end)

V.atFrame(45, function()
    V.finish()
end)
