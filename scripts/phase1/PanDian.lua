-- ============================================================================
-- PanDian: 极速网吧股份制入股、尽调压价、管理/老板晋升与每5天分红系统
--   * 原始参考估值 ¥1,000,000，每日缓涨 0.08%~0.15%（一阶段累计封顶 +¥300,000）
--   * 老王老股按参考估值约60%转让，未议价时1%约¥6,000；尽调+好感可降至约¥4,200
--   * 1% ~ 9%   ：网吧小股东（网费8折+效率+5%，每5天分红）
--   * 10% ~ 19% ：核心股东（网费/包夜全免+效率+10%，留在最精彩的一阶段继续发育）
--   * 20% ~ 29% ：准合伙人（一阶段分红+15%，老王松口筹备接班）
--   * ≥ 30%     ：晋升网吧管理员并切入第二阶段（解锁全部二阶段经营/人事/扩张/职业战队）
--   * > 50% (≥51%) ：正式晋升网吧老板（解锁大老板头衔与成就，老王每日抽成大幅下降）
--   * 100% ：独资老板（老王彻底退股，0抽成，独享全额派息分红）
-- ============================================================================
local State = require("core/State")
local SaveService = require("core/SaveService")
local Audio = require("core/AudioService")
local GameAlgoService = require("core/GameAlgoService")

local PanDian = {}

PanDian.BASE_VALUATION      = 1000000
PanDian.MIN_VALUATION       = 700000 -- 线索议价后的参考估值底线
PanDian.MAX_VALUATION_DRIFT = 300000
PanDian.MAX_PHASE1_VALUATION = 1300000
PanDian.ENTRY_PRICE_RATE    = 0.60 -- 老王转让价约为参考市值60%，区分股权市值与实际收购成本
PanDian.CORE_SHARE_MIN      = 10      -- ≥10% 核心股东（网费/包夜全免 + 效率+10%）
PanDian.PARTNER_SHARE_MIN   = 20      -- ≥20% 准合伙人（一阶段分红+15%）
PanDian.MANAGER_SHARE_MIN   = 30      -- ≥30% 晋升网吧管理员（切入第二阶段）
PanDian.BOSS_SHARE_MIN      = 51      -- > 50% 即 51% 起晋升网吧老板
PanDian.DIVIDEND_CYCLE_DAYS = 5       -- 每 5 天分红一次
PanDian.DIVIDEND_PAYOUT_RATE = 0.25   -- 二阶段 5 天累计净留存的 25% 作为分红池
PanDian.P1_DIVIDEND_POOL    = 24000   -- 一阶段老王代管时每 5 天基准分红池（1%≈¥240，10%≈¥2,400）
PanDian.P2_DIVIDEND_FLOOR   = 4500    -- 二阶段刚接手期少量保底 5 天分红池

PanDian.INVESTIGATIONS = {
    { key = "ledger",  name = "核查三年账本", cost = 0,  discount = 50000, downCut = 5500,
      finding = "把节日峰值当均值！水吧赚但实际总估值虚高不少。" },
    { key = "pcs",     name = "挨排开机验机", cost = 0,  discount = 70000, downCut = 7700,
      finding = "28台机有9台电源鼓包，入股后续维修成本得折价！" },
    { key = "xiaoliu", name = "私下问小刘客流", cost = 50, discount = 40000, downCut = 4400,
      finding = "对门连锁下月考察租铺，但小刘愿留任帮忙盯店！" },
    { key = "lease",   name = "查房东剩余租约", cost = 0,  discount = 40000, downCut = 4400,
      finding = "租约剩3年且带现成《网吧许可证》，估值可再让利！" },
}

local function ensurePd(s)
    s.pandian = s.pandian or {}
    local pd = s.pandian
    pd.investigated = pd.investigated or { ledger = false, pcs = false, xiaoliu = false, lease = false }
    pd.sharePct = math.max(0, math.min(100, math.floor(tonumber(pd.sharePct) or 0)))
    pd.askPrice = math.max(0, tonumber(pd.askPrice) or PanDian.BASE_VALUATION)
    pd.minPrice = tonumber(pd.minPrice) or PanDian.MIN_VALUATION
    pd.pricePerShare = tonumber(pd.pricePerShare) or math.floor(PanDian.BASE_VALUATION * PanDian.ENTRY_PRICE_RATE / 100)
    pd.marketPricePerShare = tonumber(pd.marketPricePerShare) or math.floor(PanDian.BASE_VALUATION / 100)
    pd.totalInvested = tonumber(pd.totalInvested) or 0
    pd.dividendDays = math.max(0, math.floor(tonumber(pd.dividendDays) or 0))
    pd.dividendPeriodProfit = tonumber(pd.dividendPeriodProfit) or 0
    pd.totalDividends = tonumber(pd.totalDividends) or 0
    pd.lastTickDay = math.floor(tonumber(pd.lastTickDay) or 0)
    pd.lastDividendDay = math.floor(tonumber(pd.lastDividendDay) or 0)
    pd.lastDividendAmt = tonumber(pd.lastDividendAmt) or 0
    pd.valuationDrift = math.max(0, math.min(PanDian.MAX_VALUATION_DRIFT, math.floor(tonumber(pd.valuationDrift) or 0)))
    pd.lastValDay = math.max(1, math.floor(tonumber(pd.lastValDay) or 1))
    pd.lastValDelta = math.max(0, math.floor(tonumber(pd.lastValDelta) or 0))
    pd.lastValPct = tonumber(pd.lastValPct) or 0
    pd.bossPromoted = (pd.bossPromoted == true)
    return pd
end

function PanDian.Investigate(s, key)
    local pd = ensurePd(s)
    if pd.investigated[key] then
        State.Toast("这项尽调已经摸清了")
        return false
    end
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do
        if inv.key == key then
            if inv.cost > 0 and s.cash < inv.cost then
                State.Toast("请小刘喝奶茶买饮料套话需要 ¥" .. inv.cost)
                return false
            end
            s.cash = s.cash - inv.cost
            pd.investigated[key] = true
            if key == "xiaoliu" then
                s.npcs.xiaoliu.trust = State.Clamp((s.npcs.xiaoliu.trust or 20) + 15)
            end
            PanDian.RecomputeTerms(s)
            State.AddDailyStat(s, "pandianActs", 1)
            Audio.Play("wb_click")
            State.Toast("发现估值依据：" .. inv.name)
            State.Bump(s)
            return true, inv.finding
        end
    end
    return false
end

function PanDian.RecomputeTerms(s)
    local pd = ensurePd(s)
    local discountTotal, doneCount = 0, 0
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do
        if pd.investigated[inv.key] then
            discountTotal = discountTotal + inv.discount
            doneCount = doneCount + 1
        end
    end
    if doneCount >= #PanDian.INVESTIGATIONS then
        discountTotal = discountTotal + 40000
        pd.allCluesDone = true
    else
        pd.allCluesDone = false
    end
    local lwTrust = (s.npcs and s.npcs.laowang and s.npcs.laowang.trust) or 15
    -- 初始好感15不预先折价，保证开局挂牌估值正好100万；之后每点好感再让利¥706（满好感¥60,000封顶）。
    local lwBonus = math.min(60000, math.max(0, math.floor((lwTrust - 15) * 706)))
    local taskCutPerPct = math.max(0, tonumber(s.p1 and s.p1.tasks and s.p1.tasks.shareDiscountPerPct) or 0)
    local taskDisc = taskCutPerPct * 100 -- 旧口径：每1%减¥200等价于估值减¥20,000
    if pd.valuationModel ~= 2 then
        -- 兼容未经过 State.Migrate 的旧状态：把旧存档估值统一换算到新口径（仅一次）。
        local rawAsk = math.max(500000, tonumber(pd.askPrice) or 500000)
        local rawNeg = tonumber(pd.negotiatedPrice) or rawAsk
        local oldDrift = math.max(0, rawAsk - 500000)
        local newDrift = math.min(PanDian.MAX_VALUATION_DRIFT, math.floor(oldDrift * 0.60 + 0.5))
        local negRatio = math.max(0, math.min(1, rawNeg / rawAsk))
        pd.askPrice = PanDian.BASE_VALUATION + newDrift
        pd.negotiatedPrice = math.max(PanDian.MIN_VALUATION + newDrift, math.floor(pd.askPrice * negRatio + 0.5))
        pd.valuationDrift = newDrift
        pd.minPrice = PanDian.MIN_VALUATION
        pd.valuationModel = 2
    end
    local drift = math.max(0, math.min(PanDian.MAX_VALUATION_DRIFT, math.floor(tonumber(pd.valuationDrift) or 0)))
    pd.askPrice = PanDian.BASE_VALUATION + drift
    local totalDiscount = math.min(PanDian.MAX_VALUATION_DRIFT, discountTotal + lwBonus + taskDisc)
    local negotiated = math.max(PanDian.BASE_VALUATION + drift - PanDian.MAX_VALUATION_DRIFT,
        pd.askPrice - totalDiscount)
    pd.negotiatedPrice = math.max(PanDian.MIN_VALUATION + drift, math.floor(negotiated + 0.5))
    -- 老板持股市值按“参考估值”计量（1%≈参考估值/100）；谈后价与老股转让价用于实际收购成本。
    pd.marketPricePerShare = math.floor(pd.askPrice / 100)
    local negotiatedPerPct = math.floor(pd.negotiatedPrice / 100)
    -- 履历4档承诺“每股再减¥200”，直接按名单价扣减，避免60%折让把权益缩水成¥120。
    local basePrice = math.floor(negotiatedPerPct * PanDian.ENTRY_PRICE_RATE + 0.5)
    local floorPrice = math.floor((PanDian.BASE_VALUATION - PanDian.MAX_VALUATION_DRIFT) * PanDian.ENTRY_PRICE_RATE / 100)
    pd.pricePerShare = math.max(floorPrice, basePrice) - taskCutPerPct
    pd.managerTargetCost = PanDian.MANAGER_SHARE_MIN * pd.pricePerShare
    pd.bossTargetCost = PanDian.BOSS_SHARE_MIN * pd.pricePerShare

    local pct = pd.sharePct or 0
    local nextTargetPct = 100
    if pct < PanDian.MANAGER_SHARE_MIN then
        nextTargetPct = PanDian.MANAGER_SHARE_MIN
    elseif pct < PanDian.BOSS_SHARE_MIN then
        nextTargetPct = PanDian.BOSS_SHARE_MIN
    end
    local needPct = math.max(0, nextTargetPct - pct)
    pd.negotiatedDown = needPct * pd.pricePerShare
    pd.downPayment = pd.managerTargetCost
    return pd
end

function PanDian.GetRoleInfo(s)
    local pd = s and ensurePd(s) or { sharePct = 0 }
    local pct = pd.sharePct or 0
    if pct >= 100 then
        return {
            id = "sole_owner",
            label = "独资老板(100%)",
            shortLabel = "独资老板",
            nextPct = 0,
            nextLabel = "已全资控股",
        }
    elseif pct >= PanDian.BOSS_SHARE_MIN then
        return {
            id = "boss",
            label = string.format("网吧老板(%d%%)", pct),
            shortLabel = "网吧老板",
            nextPct = 100 - pct,
            nextLabel = "独资100%",
        }
    elseif pct >= PanDian.MANAGER_SHARE_MIN or (s and s.phase == 2) then
        return {
            id = "manager",
            label = string.format("网吧管理员(%d%%)", pct),
            shortLabel = "管理员",
            nextPct = math.max(0, PanDian.BOSS_SHARE_MIN - pct),
            nextLabel = "晋升老板(51%)",
        }
    elseif pct >= PanDian.PARTNER_SHARE_MIN then
        return {
            id = "partner",
            label = string.format("准合伙人(%d%%)", pct),
            shortLabel = "准合伙人",
            nextPct = PanDian.MANAGER_SHARE_MIN - pct,
            nextLabel = "管理员(30%)",
        }
    elseif pct >= PanDian.CORE_SHARE_MIN then
        return {
            id = "core_shareholder",
            label = string.format("核心股东(%d%%)", pct),
            shortLabel = "核心股东",
            nextPct = PanDian.MANAGER_SHARE_MIN - pct,
            nextLabel = "管理员(30%)",
        }
    elseif pct >= 1 then
        return {
            id = "shareholder",
            label = string.format("小股东(%d%%)", pct),
            shortLabel = "小股东",
            nextPct = PanDian.CORE_SHARE_MIN - pct,
            nextLabel = "核心股东(10%)",
        }
    else
        return {
            id = "customer",
            label = "普通上网客",
            shortLabel = "未持股",
            nextPct = PanDian.MANAGER_SHARE_MIN,
            nextLabel = "管理员(30%)",
        }
    end
end

-- 老王日常利润分成比例：
--   * 玩家持股 11%~50%（管理员期间）：老王按未售股份的 35% 抽成经营净利（例如11%→抽31.15%）
--   * 玩家持股 51%~99%（大老板期间）：话语权反转，老王仅按未售股份的 20% 抽成（例如51%→抽9.8%）
--   * 玩家持股 100%（独资）：0 抽成
function PanDian.GetLaoWangCutRate(s)
    local pct = (s and s.pandian and s.pandian.sharePct) or 0
    if pct >= 100 then return 0 end
    local remainingRatio = math.max(0, 100 - pct) / 100
    local coef = (pct >= PanDian.BOSS_SHARE_MIN) and 0.20 or 0.35
    return remainingRatio * coef
end

function PanDian.EstimateNextDividend(s)
    if not s or not s.pandian then return 0, PanDian.DIVIDEND_CYCLE_DAYS end
    local pd = ensurePd(s)
    local pct = pd.sharePct or 0
    local daysLeft = math.max(1, PanDian.DIVIDEND_CYCLE_DAYS - (pd.dividendDays or 0))
    if pct <= 0 then
        return 0, daysLeft
    end
    if s.phase == 1 then
        local partnerMul = (pct >= PanDian.PARTNER_SHARE_MIN) and 1.15 or 1.0
        local est = math.max(50, math.floor(PanDian.P1_DIVIDEND_POOL * pct / 100 * partnerMul + 0.5))
        return est, daysLeft
    end
    local periodNet = math.max(0, pd.dividendPeriodProfit or 0)
    -- 按当前已完成天数线性外推 5 天累计净留存，再取保底池比较
    local elapsed = math.max(1, pd.dividendDays or 0)
    local projPeriod = (pd.dividendDays or 0) > 0 and math.floor(periodNet * (PanDian.DIVIDEND_CYCLE_DAYS / elapsed) + 0.5) or 0
    local pool = math.max(PanDian.P2_DIVIDEND_FLOOR, math.floor(math.max(periodNet, projPeriod) * PanDian.DIVIDEND_PAYOUT_RATE + 0.5))
    local est = math.max(100, math.floor(pool * pct / 100 + 0.5))
    local companyCash = State.GetCompanyCash(s)
    if companyCash > 0 then est = math.min(est, math.floor(companyCash)) end
    return est, daysLeft
end

local function enterPhase2AsManager(s)
    local pd = ensurePd(s)
    local p2 = s.p2
    local firstEntry = s.phase ~= 2
    s.phase = 2
    s.chapter = 5
    -- 新接手网吧自带¥30,000收银备用金进入公司公账；旧存档迁移不再重复发放。
    if firstEntry then
        local started = State.InitializeCompanyCash(s, 30000)
        if started and started > 0 then
            State.runtime.lastFinanceNote = string.format("接手网吧自带备用金 ¥%d，已入公司公账（个人资金另账）", started)
        end
        p2.cafeDay = 1
        p2.stage = "prep"
        p2.minute = 9 * 60
        p2.mystery = nil
        p2.mysteryDay = 0
        p2.mysteryHistory = p2.mysteryHistory or {}
        p2.mysterySeenCount = #p2.mysteryHistory
        State.runtime.activeEvent = nil
        State.runtime.openBossMystery = false
        State.runtime.pendingLiveEvent = nil
        State.runtime.chapterBanner = nil
    end
    pd.completed = true

    s.records = s.records or { phase2Day = 0, graduatedDay = 0, peakValuation = 0, bestSuperStreak = 0 }
    if (s.records.phase2Day or 0) <= 0 then
        local p2Day = math.max(1, math.floor(tonumber(s.day) or 1))
        s.records.phase2Day = p2Day
        if SaveService and SaveService.prefs then
            if type(SaveService.prefs.lbRecords) ~= "table" then
                SaveService.prefs.lbRecords = { bestPhase2Day = 0, bestGraduatedDay = 0, peakValuation = 0, bestWeekKey = "", bestWeekVal = 0 }
            end
            local prevBest = SaveService.prefs.lbRecords.bestPhase2Day or 0
            if prevBest == 0 or p2Day < prevBest then
                SaveService.prefs.lbRecords.bestPhase2Day = p2Day
            end
            SaveService.SavePrefs()
        end
    end

    local hasStaffId = {}
    for _, st in ipairs(p2.staff or {}) do
        hasStaffId[st.id] = true
    end

    -- 1. 小刘留任与老王交接
    if (s.npcs.xiaoliu.trust or 0) >= 40 and not hasStaffId.xiaoliu_mgr then
        p2.xiaoliuManager = true
        p2.staff[#p2.staff + 1] = {
            id = "xiaoliu_mgr", name = "小刘(店长)", role = "夜班店长", wage = 160, skill = 92, morale = 90,
        }
    end
    -- 1b. 苏晚晴满 75 好感自动留任二阶段前台主管（0日薪、自动补货与代收）
    local sqTrust = (s.p1 and s.p1.suwanqing and s.p1.suwanqing.trust) or 18
    if sqTrust >= 75 and not hasStaffId.suwanqing_mgr then
        p2.suwanqingRetained = true
        p2.autoRestock = true
        p2.staff[#p2.staff + 1] = {
            id = "suwanqing_mgr", name = "苏晚晴(主管)", role = "前台主管", wage = 0, skill = 96, morale = 98, retained = true,
        }
        p2.reputation = math.min(4.8, (p2.reputation or 3.2) + 0.15)
    end
    -- 1c. 女友莉莉相伴祝贺（恋爱中转入二阶段额外口碑加成）
    local gf = s.p1 and s.p1.girlfriend
    if gf and not gf.brokenUp then
        p2.lilyPartner = true
        if (gf.trust or 0) >= 70 then
            p2.reputation = math.min(4.8, (p2.reputation or 3.2) + 0.15)
            for _, st in ipairs(p2.staff or {}) do
                st.morale = math.min(100, (st.morale or 80) + 8)
            end
            State.AddLog(s, "莉莉一路相伴，帮你打理店铺氛围（口碑+0.15）")
        else
            p2.reputation = math.min(4.8, (p2.reputation or 3.2) + 0.08)
            State.AddLog(s, "莉莉笑着祝贺你入主极速网吧（口碑+0.08）")
        end
        local okGf, gfMod = pcall(require, "phase1/Girlfriend")
        if okGf and gfMod and gfMod.OnPhase2 then gfMod.OnPhase2(s) end
    end
    -- 2. 挂壁经历解锁搬砖党之家路线
    if (s.p1 and s.p1.regularBonus) or ((s.day or 1) >= 6) then
        p2.policyBrickFriendly = true
    end
    -- 3. 阿彪信誉达标开启收金点潜质
    if (s.npcs.abiao.trust or 0) >= 35 then
        p2.policyAbiaoDesk = true
    end
    -- 4. 工作室老伙计与高好感熟客继承
    local crewCount = 0
    for _, bud in pairs((s.p1 and s.p1.buddies) or {}) do
        if (bud.trust or 0) >= 50 then
            crewCount = crewCount + 1
        end
    end
    if s.p1 and s.p1.crew and #(s.p1.crew.members or {}) > crewCount then
        crewCount = #(s.p1.crew.members or {})
    end
    p2.inheritedCrew = crewCount
    if crewCount > 0 then
        p2.reputation = math.min(4.8, (p2.reputation or 3.2) + math.min(0.35, crewCount * 0.1))
        p2.xp = (p2.xp or 0) + crewCount * 40
    end
    if s.studio and (s.studio.unlocked or (s.studio.seats or s.studio.pcs or 0) > 0) then
        p2.xp = (p2.xp or 0) + 240
        p2.authority = (p2.authority or 15) + 12
        p2.expansion.studioDiscount = 0.25
    end
    -- 5. 一阶段外设继承进二阶段前台外设档位
    local gearCount = 0
    for _, owned in pairs((s.p1 and s.p1.gear) or {}) do
        if owned then gearCount = gearCount + 1 end
    end
    if gearCount >= 2 then
        p2.upgrades.periph = math.max(p2.upgrades.periph or 1, 2)
    end
    -- 6. 履历满档接班人：开局额外+0.2★口碑与+10权威
    if s.p1 and s.p1.tasks and s.p1.tasks.claimedTiers and s.p1.tasks.claimedTiers[6] then
        p2.reputation = math.min(4.8, (p2.reputation or 3.2) + 0.20)
        p2.authority = (p2.authority or 15) + 10
    end
end

local function promoteToBoss(s)
    local pd = ensurePd(s)
    if pd.bossPromoted then return false end
    pd.bossPromoted = true
    s.achievements = s.achievements or {}
    s.achievements.new_boss = true
    if s.p2 then
        s.p2.authority = math.min(100, (s.p2.authority or 15) + 15)
        s.p2.reputation = math.min(4.9, (s.p2.reputation or 3.2) + 0.15)
    end
    return true
end

function PanDian.BuyShares(s, pct)
    if not s then return false end
    local pd = ensurePd(s)
    PanDian.RecomputeTerms(s)

    local req = math.floor(tonumber(pct) or 1)
    if req < 1 then
        State.Toast("至少认购 1% 股份")
        return false
    end
    local avail = math.max(0, 100 - (pd.sharePct or 0))
    if avail <= 0 then
        State.Toast("已 100% 独资控股极速网吧！")
        return false
    end
    local buyPct = math.min(req, avail)
    local cost = buyPct * pd.pricePerShare
    if (s.cash or 0) < cost then
        State.Toast(string.format("个人资金不足！认购 %d%% 需 ¥%s", buyPct, tostring(cost)))
        return false
    end

    -- 股权转让走个人资金，不能拿公司经营款替老板买股。
    s.cash = s.cash - cost
    if s.phase == 1 and State.RecordExpense then
        State.RecordExpense(s, cost, "invest")
    end
    local prevPct = pd.sharePct or 0
    pd.sharePct = prevPct + buyPct
    pd.totalInvested = (pd.totalInvested or 0) + cost
    if pd.sharePct >= 5 then
        pd.unlocked = true
    end

    local crossedCore = (s.phase == 1 and prevPct < PanDian.CORE_SHARE_MIN and pd.sharePct >= PanDian.CORE_SHARE_MIN)
    local crossedPartner = (s.phase == 1 and prevPct < PanDian.PARTNER_SHARE_MIN and pd.sharePct >= PanDian.PARTNER_SHARE_MIN)
    local enteredPhase2 = false
    local promotedBoss = false

    if s.phase == 1 and pd.sharePct >= PanDian.MANAGER_SHARE_MIN then
        enterPhase2AsManager(s)
        enteredPhase2 = true
    end
    if pd.sharePct >= PanDian.BOSS_SHARE_MIN and not pd.bossPromoted then
        promotedBoss = promoteToBoss(s)
    end

    GameAlgoService.GlobalPoint(GameAlgoService.GLOBAL_POINTS.FIRST_SHARE, { share_pct = pd.sharePct })
    if enteredPhase2 then
        GameAlgoService.NewUserPoint(GameAlgoService.POINTS.REACH_PHASE2, { share_pct = pd.sharePct })
    end
    if promotedBoss then
        GameAlgoService.NewUserPoint(GameAlgoService.POINTS.BECOME_BOSS, { share_pct = pd.sharePct })
    end
    if pd.sharePct >= 100 then
        GameAlgoService.GlobalPoint(GameAlgoService.GLOBAL_POINTS.OWN_100, { share_pct = pd.sharePct })
    end

    PanDian.RecomputeTerms(s)
    local okCol, Collection = pcall(require, "phase1/Collection")
    if okCol and Collection and Collection.CheckStoryMilestones then
        Collection.CheckStoryMilestones(s)
    end
    State.RecordAssetSnapshot(s)

    if promotedBoss and enteredPhase2 then
        Audio.Play("wb_mythic")
        State.AddLog(s, string.format("出资 ¥%d 认购至 %d%% 股份，一步晋升极速网吧老板！", math.floor(cost), pd.sharePct))
        State.Toast(string.format("持股达 %d%%！正式成为极速网吧老板！", pd.sharePct))
    elseif enteredPhase2 then
        Audio.Play("wb_bigdrop")
        State.AddLog(s, string.format("出资 ¥%d 认购至 %d%% 股份，晋升网吧管理员接手经营！", math.floor(cost), pd.sharePct))
        State.Toast(string.format("持股 %d%%（≥30%%）！进入第二阶段当管理员！", pd.sharePct))
    elseif promotedBoss then
        Audio.Play("wb_mythic")
        State.runtime.chapterBanner = {
            title = "★ 持股破50% · 正式晋升大老板！",
            subtitle = "掌控过半股权！老王利润分成骤降，江湖威望+15！",
            t = 4.0,
        }
        State.AddLog(s, string.format("增持 %d%%（累计 %d%%），正式晋升网吧大老板！", buyPct, pd.sharePct))
        State.Toast(string.format("持股达 %d%%！正式成为网吧大老板！", pd.sharePct))
    else
        Audio.Play("wb_cash")
        State.AddLog(s, string.format("认购网吧 %d%% 股份（-¥%d），当前持股 %d%%", buyPct, math.floor(cost), pd.sharePct))
        if pd.sharePct >= 100 then
            State.Toast("恭喜！已 100% 全资买断极速网吧！")
        elseif crossedPartner then
            State.Toast("持股破20%！晋升准合伙人：分红+15%，30%即可接管！")
        elseif crossedCore then
            State.Toast("持股破10%！晋升核心股东：网费/包夜全免+效率10%！")
        else
            State.Toast(string.format("认购 +%d%% 股份成功（现持股 %d%% · 每5天分红）", buyPct, pd.sharePct))
        end
    end

    State.AddDailyStat(s, "pandianActs", 1)
    if s.phase == 2 and pd.sharePct >= 100 then
        local Expansion = require("phase2/Expansion")
        if Expansion.CheckGraduation(s, SaveService and SaveService.prefs) then
            SaveService.SavePrefs()
        end
    end
    State.Bump(s)
    return true, {
        bought = buyPct,
        cost = cost,
        sharePct = pd.sharePct,
        enteredPhase2 = enteredPhase2,
        promotedBoss = promotedBoss,
    }
end

function PanDian.GrantFreeShares(s, pct, reason)
    if not s then return false end
    local pd = ensurePd(s)
    local req = math.max(1, math.floor(tonumber(pct) or 1))
    local avail = math.max(0, 100 - (pd.sharePct or 0))
    local grant = math.min(req, avail)
    pd.unlocked = true
    if grant <= 0 then
        PanDian.RecomputeTerms(s)
        State.Bump(s)
        return true, { granted = 0, sharePct = pd.sharePct, enteredPhase2 = false, promotedBoss = false }
    end

    local prevPct = pd.sharePct or 0
    pd.sharePct = prevPct + grant
    local crossedCore = (s.phase == 1 and prevPct < PanDian.CORE_SHARE_MIN and pd.sharePct >= PanDian.CORE_SHARE_MIN)
    local crossedPartner = (s.phase == 1 and prevPct < PanDian.PARTNER_SHARE_MIN and pd.sharePct >= PanDian.PARTNER_SHARE_MIN)
    local enteredPhase2 = false
    local promotedBoss = false
    if s.phase == 1 and pd.sharePct >= PanDian.MANAGER_SHARE_MIN then
        enterPhase2AsManager(s)
        enteredPhase2 = true
    end
    if pd.sharePct >= PanDian.BOSS_SHARE_MIN and not pd.bossPromoted then
        promotedBoss = promoteToBoss(s)
    end
    GameAlgoService.GlobalPoint(GameAlgoService.GLOBAL_POINTS.FIRST_SHARE, { share_pct = pd.sharePct })
    if enteredPhase2 then
        GameAlgoService.NewUserPoint(GameAlgoService.POINTS.REACH_PHASE2, { share_pct = pd.sharePct })
    end
    if promotedBoss then
        GameAlgoService.NewUserPoint(GameAlgoService.POINTS.BECOME_BOSS, { share_pct = pd.sharePct })
    end
    if pd.sharePct >= 100 then
        GameAlgoService.GlobalPoint(GameAlgoService.GLOBAL_POINTS.OWN_100, { share_pct = pd.sharePct })
    end
    PanDian.RecomputeTerms(s)
    State.RecordAssetSnapshot(s)
    local why = reason or "履历干股"
    State.AddLog(s, string.format("%s获赠极速网吧 %d%% 干股（当前持股 %d%%）", why, grant, pd.sharePct))
    if not enteredPhase2 and not promotedBoss then
        if crossedPartner then
            State.Toast("持股破20%！晋升准合伙人：分红+15%，30%即可接管！")
        elseif crossedCore then
            State.Toast("持股破10%！晋升核心股东：网费/包夜全免+效率10%！")
        end
    end
    State.Bump(s)
    return true, {
        granted = grant,
        sharePct = pd.sharePct,
        enteredPhase2 = enteredPhase2,
        promotedBoss = promotedBoss,
    }
end

-- 从参考估值约100万起每日缓涨0.08%~0.15%，第一阶段累计涨幅封顶¥300,000。
function PanDian.TickDailyValuation(s, rng)
    if not s or not s.pandian then return false, 0 end
    local pd = ensurePd(s)
    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    if curDay <= (pd.lastValDay or 1) then
        return false, 0
    end
    pd.lastValDay = curDay
    if (pd.sharePct or 0) >= 100 or (pd.valuationDrift or 0) >= PanDian.MAX_VALUATION_DRIFT then
        pd.lastValDelta = 0
        pd.lastValPct = 0
        return false, 0
    end
    local r = (rng and rng.Next) and rng:Next() or math.random()
    local rate = 0.0008 + r * 0.0007
    local delta = math.floor(PanDian.BASE_VALUATION * rate / 100 + 0.5) * 100
    delta = math.min(PanDian.MAX_VALUATION_DRIFT - (pd.valuationDrift or 0), math.max(100, delta))
    pd.valuationDrift = (pd.valuationDrift or 0) + delta
    pd.askPrice = PanDian.BASE_VALUATION + pd.valuationDrift
    pd.lastValDelta = delta
    pd.lastValPct = math.floor(rate * 1000 + 0.5) / 10
    PanDian.RecomputeTerms(s)
    State.RecordAssetSnapshot(s)
    if s.p1 and s.p1.hasEverBooted then
        State.AddLog(s, string.format("极速网吧参考估值上调 +¥%d（现参考估值 ¥%.1f万，1%%老股 ¥%d）",
            delta, (pd.askPrice or pd.negotiatedPrice) / 10000, pd.pricePerShare or 6000))
    end
    State.Bump(s)
    return true, delta
end

-- 每个游戏日结算调用一次（一阶段过零点 / 二阶段营业打烊）
-- 持股 > 0 时累计天数，每满 5 天按当前持股比例派发一次分红
function PanDian.OnDayPassed(s, dailyNetProfit, rng)
    if not s or not s.pandian then return false, 0 end
    local pd = ensurePd(s)
    local pct = pd.sharePct or 0
    if pct <= 0 then return false, 0 end

    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    if pd.lastTickDay == curDay then
        return false, 0
    end
    pd.lastTickDay = curDay
    pd.dividendDays = (pd.dividendDays or 0) + 1
    if s.phase == 2 then
        pd.dividendPeriodProfit = (pd.dividendPeriodProfit or 0) + math.max(0, tonumber(dailyNetProfit) or 0)
    end

    if pd.dividendDays < PanDian.DIVIDEND_CYCLE_DAYS then
        return false, 0
    end

    local pool
    local minPay = (s.phase == 2) and 100 or 50
    local partnerMul = (s.phase == 1 and pct >= PanDian.PARTNER_SHARE_MIN) and 1.15 or 1.0
    local payout
    if s.phase == 1 then
        local mul = rng and (0.92 + rng:Next() * 0.16) or 1.0
        pool = math.floor(PanDian.P1_DIVIDEND_POOL * mul + 0.5)
        payout = math.max(minPay, math.floor(pool * pct / 100 * partnerMul + 0.5))
    else
        local periodNet = math.max(0, pd.dividendPeriodProfit or 0)
        pool = math.max(PanDian.P2_DIVIDEND_FLOOR, math.floor(periodNet * PanDian.DIVIDEND_PAYOUT_RATE + 0.5))
        payout = math.max(minPay, math.floor(pool * pct / 100 + 0.5))
        local companyCash = State.GetCompanyCash(s)
        if companyCash <= 0 then
            -- 二阶段分红只能由网吧公司公账派发；账上无钱时不能悬空增发个人余额。
            pd.lastDividendDay = curDay
            pd.lastDividendAmt = 0
            pd.dividendDays = 0
            pd.dividendPeriodProfit = 0
            State.Toast("本期无可分配公司利润，暂不派发股东分红")
            State.AddLog(s, string.format("第 %d 日分红暂缓：公司账面无可分配现金", curDay))
            State.Bump(s)
            return false, 0
        end
        payout = math.min(payout, math.floor(companyCash))
        if payout <= 0 then
            pd.lastDividendDay = curDay
            pd.lastDividendAmt = 0
            pd.dividendDays = 0
            pd.dividendPeriodProfit = 0
            State.Bump(s)
            return false, 0
        end
        State.SetCompanyCash(s, companyCash - payout)
    end

    s.cash = (s.cash or 0) + payout
    if s.phase == 1 and State.RecordIncome then
        State.RecordIncome(s, payout, "dividend")
    end
    pd.dividendDays = 0
    pd.dividendPeriodProfit = 0
    pd.totalDividends = (pd.totalDividends or 0) + payout
    pd.lastDividendDay = curDay
    pd.lastDividendAmt = payout

    Audio.Play("wb_bigdrop")
    State.TriggerCashFx(payout, string.format("5日分红 +¥%d", payout), "personal")
    State.AddLog(s, string.format("网吧 5 日期满派息分红！按 %d%% 股权到账 +¥%d", pct, payout))
    State.Toast(string.format("网吧 5 日分红到账 +¥%d（持股 %d%%）！", payout, pct))
    State.Bump(s)
    return true, payout
end

-- 兼容旧版「盘店签约」入口：
--   * "installment" → 补齐至 30%（晋升管理员进二阶段）
--   * "full"        → 补齐至 51%（>50% 一步晋升网吧老板进二阶段）
function PanDian.CompleteTransfer(s, mode)
    local pd = ensurePd(s)
    local cur = pd.sharePct or 0
    local targetPct = (mode == "full") and PanDian.BOSS_SHARE_MIN or PanDian.MANAGER_SHARE_MIN
    local buyPct = (cur < targetPct) and (targetPct - cur) or math.min(10, math.max(1, 100 - cur))
    return PanDian.BuyShares(s, buyPct)
end

return PanDian
