-- ============================================================================
-- tests/test_daily_morning.lua:
--   1. 网吧每日估值缓涨（第1天参考估值¥100万/谈后¥100万；跨日 +0.08%~+0.15%封顶¥30万；一阶段老股约60%）
--   2. 12 种早报风口 & 刮刮卡真实刮开 API（达到实际覆盖阈值后发奖）
--   3. 1% 干股特等奖（直赠 1% 股份，独资后转高额红利）& 全天 Buff 实时影响搬砖/精力/网费/出金/二阶段
--   4. 锦鲤摇号三联滚筒流程（选号 -> 次日开奖 -> 未中奖池滚雪球 / 3中获1%干股并重置奖池）
--   5. 存档迁移保留 dailyLucky 与 valuationDrift
-- ============================================================================
local W = _G.__WANGBA or {}
local State = W.State or require("core/State")
local SaveService = W.SaveService or require("core/SaveService")
local GameEngine = W.GameEngine or require("core/GameEngine")
local Work = W.Work or require("phase1/Work")
local Needs = W.Needs or require("phase1/Needs")
local Market = W.Market or require("phase1/Market")
local PanDian = require("phase1/PanDian")
local MiniPlayEngine = W.MiniPlayEngine or require("phase1/MiniPlayEngine")
local ManualPlay = W.ManualPlay or require("phase1/ManualPlay")
local CafeSim = W.CafeSim or require("phase2/CafeSim")
local DailyLucky = W.DailyLucky or require("phase1/DailyLucky")
local DailyMorningModal = W.DailyMorningModal or require("ui/DailyMorningModal")

local memFs = {}
SaveService.SetMocks({
    read = function(k) return memFs[k] end,
    write = function(k, v) memFs[k] = v; return true end,
}, nil)

V.atFrame(3, function()
    GameEngine.StartNewGame("street")
    local s = GameEngine.state
    s.p1.idVerified = true
    s.tutorialStep = 0
    s.p1.st.en = 95
    s.cash = 2000
    s.p1.cardBalance = 200
    if W.SyncScreens then W.SyncScreens() end

    -- 1. 第 1 天参考估值恰好100万、未议价=100万；推进5天后每天缓涨0.08%~0.15%并封顶30万
    PanDian.RecomputeTerms(s)
    V.assert(s.pandian.askPrice == 1000000 and s.pandian.negotiatedPrice == 1000000, "1.1 day 1 base askPrice/negotiated == 1000000")
    V.assert(s.pandian.pricePerShare == 6000, "1.1b day 1 1% old-share price == 6000")
    local ppsDay1 = s.pandian.pricePerShare
    local prevAsk = s.pandian.askPrice
    for d = 2, 6 do
        s.day = d
        local changed, delta = PanDian.TickDailyValuation(s, GameEngine.rng)
        V.assert(changed == true and delta > 0 and s.pandian.askPrice == prevAsk + delta, "1.2 day " .. d .. " valuation increased")
        local ratio = delta / prevAsk
        V.assert(ratio >= 0.00075 and ratio <= 0.0016, "1.3 daily growth 0.08%~0.15%")
        prevAsk = s.pandian.askPrice
    end
    V.assert(s.pandian.pricePerShare > ppsDay1 and (s.pandian.valuationDrift or 0) <= PanDian.MAX_VALUATION_DRIFT, "1.4 pricePerShare appreciated")
    -- 累计涨幅封顶：直接设到接近上限再跨日，不再无限增长
    s.pandian.valuationDrift = PanDian.MAX_VALUATION_DRIFT - 100
    s.day = 20
    PanDian.TickDailyValuation(s, GameEngine.rng)
    V.assert(s.pandian.valuationDrift == PanDian.MAX_VALUATION_DRIFT and s.pandian.askPrice == PanDian.MAX_PHASE1_VALUATION, "1.5 phase1 valuation drift capped at 300k")
    print("[PASS] 1. Daily valuation appreciation")

    -- 2. 12 种早报风口配置校验 & 实操 Buff 联动
    V.assert(#DailyLucky.TRENDS == 12, "2.1 12 morning trends defined")
    s.dailyLucky.trendId = "arcade_cup"
    s.dailyLucky.activeBuffs = { "arcade_streak", "gold_premium", "iron_liver", "vip_free_net" }
    local mods = DailyLucky.GetModifiers(s)
    V.assert(mods.arcadeYield > 1.8 and mods.sellMul > 1.15 and mods.enCostMul < 0.8 and mods.freeNetFee == true, "2.2 combined daily mods")

    local d0 = MiniPlayEngine.BuildDirectDrop(s, "merge", { directCash = 20, tier = "gold" })
    s.dailyLucky.trendId = "dnf_abyss"
    s.dailyLucky.activeBuffs = {}
    local dPlain = MiniPlayEngine.BuildDirectDrop(s, "merge", { directCash = 20, tier = "gold" })
    V.assert(d0.amount > dPlain.amount, "2.3 arcade buff boosts BuildDirectDrop")

    s.dailyLucky.activeBuffs = { "vip_free_net", "iron_liver" }
    s.p1.seat = "booth"
    s.p1.pcOnline = true
    s.p1.cardBalance = 120
    local cardBefore = s.p1.cardBalance
    Needs.StepSlice(s, GameEngine.rng)
    V.assert(s.p1.cardBalance == cardBefore, "2.4 freeNetFee skips PC card deduction")

    local en0 = s.p1.st.en
    ManualPlay.ChargeEnergyStep(s, 4, true, false)
    V.assert((en0 - s.p1.st.en) < 4, "2.5 iron_liver reduces manual energy cost")

    s.dailyLucky.activeBuffs = {}
    local qPlain = Market.GetSpotSellQuote(s, "gold", 10)
    s.dailyLucky.activeBuffs = { "gold_premium" }
    local qBoost = Market.GetSpotSellQuote(s, "gold", 10)
    V.assert(qBoost > qPlain, "2.6 gold_premium boosts sell quote")
    print("[PASS] 2. Trends & live Buff hooks")

    -- 3. 仿真银漆刮刮卡交互 + 1% 干股特等奖发放
    s.day = 7
    s.dailyLucky.lastMorningDay = 6
    DailyLucky.OnMorning(s, GameEngine.rng)
    s.dailyLucky.scratchPrize = {
        tier = "grand", kind = "share", sharePct = 1, cash = 0, buffId = "koi_halo",
        enGain = 20, title = "特奖·1%网吧干股", short = "获赠1%干股+全产出25%",
        icon = "Textures/ui_hd/daily/icon_share_cert.png",
    }
    local shBefore = s.pandian.sharePct or 0
    DailyMorningModal.Open(1)
    V.assert(DailyMorningModal.IsOpen() == true and DailyMorningModal.GetVisualState().tab == 1, "3.1 modal open tab 1")
    local rSmall = DailyMorningModal.ScratchAt(0.25, 0.5, 0.08)
    V.assert(rSmall > 0 and rSmall < DailyLucky.SCRATCH_GOAL and s.dailyLucky.scratchClaimed == false, "3.2 partial scratch < threshold stays unclaimed")
    for rowY = 0.25, 0.75, 0.25 do
        for colX = 0.15, 0.85, 0.14 do
            DailyMorningModal.ScratchAt(colX, rowY, 0.14)
        end
    end
    V.assert(s.dailyLucky.scratchClaimed == true and s.pandian.sharePct == shBefore + 1, "3.3 full scratch claims & grants 1% share")
    DailyMorningModal.Close()
    print("[PASS] 3. Scratch-off physics & 1% share reward")

    -- 4. 锦鲤摇号流程（选号 -> 次日开奖 -> 未中涨奖池 / 3中赠1%股并重置）
    s.day = 7
    DailyLucky.PickTicket(s, { 3, 6, 9 }, GameEngine.rng)
    V.assert(s.dailyLucky.pendingTicket ~= nil and s.dailyLucky.pendingTicket.forDay == 8, "4.1 ticket stored for day 8")

    s.day = 8
    local pool0 = s.dailyLucky.jackpotPool or 3000
    DailyLucky.OnMorning(s, GameEngine.rng)
    V.assert(s.dailyLucky.todayDraw ~= nil and s.dailyLucky.todayDraw.claimed == false, "4.2 day 8 generated todayDraw")
    -- 强制模拟未中头奖分支 -> 奖池涨 +1500
    s.dailyLucky.todayDraw.matches = 1
    s.dailyLucky.todayDraw.drawDigits = { 3, 1, 2 }
    s.dailyLucky.todayDraw.prize = { tier = "purple", kind = "buff", buffId = "vip_free_net", cash = 90, enGain = 20, title = "单码中签", short = "免网费" }
    DailyMorningModal.Open(2)
    DailyMorningModal.SpinDraw()
    V.assert(DailyMorningModal.GetVisualState().drawSpinning == true, "4.3 drum spin started")
    for _ = 1, 60 do DailyMorningModal.Tick(0.05) end
    V.assert(s.dailyLucky.todayDraw.claimed == true and s.dailyLucky.jackpotPool == pool0 + 1500, "4.4 draw finished & pool grew")
    DailyMorningModal.Close()

    -- 强制 3 码命中头奖分支 -> 送 1% 干股 + 奖金 + 重置奖池
    local shLot0 = s.pandian.sharePct or 0
    s.day = 9
    DailyLucky.PickTicket(s, { 7, 7, 7 }, GameEngine.rng)
    s.day = 10
    DailyLucky.OnMorning(s, GameEngine.rng)
    s.dailyLucky.todayDraw.matches = 3
    s.dailyLucky.todayDraw.drawDigits = { 7, 7, 7 }
    s.dailyLucky.todayDraw.prize = { tier = "grand", kind = "share", sharePct = 1, cash = 4500, buffId = "koi_halo", enGain = 40, title = "头奖", short = "1%股" }
    DailyLucky.ClaimDraw(s)
    V.assert(s.pandian.sharePct == shLot0 + 1 and s.dailyLucky.jackpotPool == 3000, "4.5 3-match grants 1% share & resets pool")
    print("[PASS] 4. Lottery pick, spin, snowball & 1% share grand")

    -- 5. 存档迁移保留 dailyLucky 与 valuationDrift
    local mig = State.Migrate(s)
    V.assert(mig ~= nil and mig.pandian.valuationDrift == s.pandian.valuationDrift
        and mig.dailyLucky.grandSharesWon == s.dailyLucky.grandSharesWon,
        "5.1 migrate preserves dailyLucky & drift")
    print("[PASS] 5. Save migration persistence")

    V.finish()
end)
