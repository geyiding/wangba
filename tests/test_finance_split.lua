local W = _G.__WANGBA or {}
local State = W.State or require("core/State")
local GameEngine = W.GameEngine or require("core/GameEngine")
local PanDian = require("phase1/PanDian")
local CafeSim = W.CafeSim or require("phase2/CafeSim")
local Rng = require("core/Rng")
local ModalRouter = require("ui/ModalRouter")
local Collection = require("phase1/Collection")

V.atFrame(4, function()
    local s = GameEngine.StartNewGame("street")
    PanDian.RecomputeTerms(s)
    V.assert(s.pandian.askPrice == 1000000, "开局参考估值应正好100万 actual=" .. tostring(s.pandian.askPrice))
    V.assert(s.pandian.negotiatedPrice == 1000000, "开局未议价谈后估值应正好100万 actual=" .. tostring(s.pandian.negotiatedPrice))
    V.assert(s.pandian.pricePerShare == 6000, "开局1%老股应6000 actual=" .. tostring(s.pandian.pricePerShare))

    local prevAsk = s.pandian.askPrice
    s.day = 2
    local okUp, delta = PanDian.TickDailyValuation(s, Rng.New(7))
    V.assert(okUp and delta > 0 and s.pandian.askPrice == prevAsk + delta, "跨日应缓慢上调估值")
    V.assert(delta >= 800 and delta <= 1600, "单日估值涨幅应约0.08%-0.15% actual=" .. tostring(delta))

    s.npcs.laowang.trust = 100
    s.p1.tasks.shareDiscountPerPct = 200
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do PanDian.Investigate(s, inv.key) end
    PanDian.RecomputeTerms(s)
    local drift = s.pandian.valuationDrift or 0
    V.assert(s.pandian.negotiatedPrice == 700000 + drift, "满尽调满好感谈后估值应贴底线 70万+drift actual=" .. tostring(s.pandian.negotiatedPrice))
    V.assert(s.pandian.pricePerShare >= 4000 and s.pandian.pricePerShare <= 4300, "满折后1%老股应约4k actual=" .. tostring(s.pandian.pricePerShare))

    -- 新档30%：仅扣个人，公司自带3万备用金
    local g = GameEngine.StartNewGame("street")
    PanDian.RecomputeTerms(g)
    -- 预置两个一阶段成就会在入股时触发的历程奖励，避免干扰本次“买股只扣个人”隔离断言
    g.collection.items.st_first_pot = { count = 1, firstDay = 1, bestValue = 1 }
    g.collection.items.st_share_mgr = { count = 1, firstDay = 1, bestValue = 1 }
    g.cash = 300000
    local pps = g.pandian.pricePerShare
    local cost = 30 * pps
    local okBuy = PanDian.BuyShares(g, 30)
    V.assert(okBuy and g.phase == 2, "30%应进入二阶段")
    V.assert(g.cash == 300000 - cost, "认购股份只能扣个人资金 actual=" .. tostring(g.cash) .. " expect=" .. tostring(300000-cost))
    V.assert(State.GetCompanyCash(g) == 30000, "新接手公司公账应有3万备用金 actual=" .. tostring(State.GetCompanyCash(g)))
    V.assert(g.pandian.bossPromoted == false, "30%不应直接当老板")

    -- 公款不能买个人股份
    g.cash = 0; g.p2.companyCash = 150000
    V.assert(not PanDian.BuyShares(g, 1), "个人没钱时不能用公司公账买股")
    V.assert(State.GetCompanyCash(g) == 150000, "失败买股不得扣公款")

    -- 营业进公司，不动个人
    g.cash = 1234; g.p2.companyCash = 30000
    g.p2.stage = "prep"
    CafeSim.StartDay(g)
    for i = 1, 8 do CafeSim.StepHour(g, Rng.New(100 + i)) end
    V.assert(g.cash == 1234, "二阶段营业不应直接进个人钱包 actual=" .. tostring(g.cash))
    V.assert(State.GetCompanyCash(g) ~= 30000, "二阶段营业应入公司公账")
    local rep = CafeSim.FinishDay(g, Rng.New(99))
    V.assert(rep ~= nil, "应生成营业日报")

    -- 资金调拨
    g.cash = 500; g.p2.companyCash = 10000
    local okIn, movedIn = ModalRouter.TransferFinance(g, false, 400)
    V.assert(okIn and movedIn == 400 and g.cash == 100 and State.GetCompanyCash(g) == 10400, "个人向公司注资应精确划转")
    local okOut, movedOut = ModalRouter.TransferFinance(g, true, 999999)
    V.assert(okOut and State.GetCompanyCash(g) == 3000 and g.cash == 100 + (10400 - 3000), "公司向个人分配利润应保留至少3000周转")
    V.assert(not ModalRouter.TransferFinance(g, true, 100), "公账仅剩3000时不应继续抽走周转金")

    -- 二阶段5日分红从公账出，个人收款
    g.cash = 1000; g.p2.companyCash = 100000
    g.pandian.sharePct = 30; g.pandian.dividendDays = 4; g.pandian.lastTickDay = 0
    local paid, amt = PanDian.OnDayPassed(g, 20000, nil)
    V.assert(paid and amt > 0, "二阶段满5日应派分红")
    V.assert(g.cash == 1000 + amt, "二阶段分红应到个人钱包")
    V.assert(State.GetCompanyCash(g) == 100000 - amt, "二阶段分红应从公司公账扣除")

    -- 二阶段事件费用仅扣公账
    g.cash = 5000; g.p2.companyCash = 20000
    local beforePer, beforeCom = g.cash, State.GetCompanyCash(g)
    State.runtime.activeEvent = {
        id = "fake_event", title = "测试事件",
        choices = { { label = "配齐整改", cost = 350, fx = { rep = 0.06 }, toast = "ok" } },
    }
    local er = GameEngine.ResolveEventChoice(1)
    V.assert(er and er.ok == true, "二阶段事件应能处理")
    V.assert(g.cash == beforePer and State.GetCompanyCash(g) == beforeCom - 350, "二阶段事件费用应只扣公司公账")
    V.assert(er.badges and er.badges[1] and er.badges[1]:find("公账"), "二阶段事件徽标应标公账 actual=" .. tostring(er.badges and er.badges[1]))

    -- 平台礼包/图鉴奖励属于个人，不应混入网吧公账
    g.p2.companyCash = 5000; g.cash = 6000
    local okCode = GameEngine.RedeemCode("BOSS2026")
    V.assert(okCode and State.GetCompanyCash(g) == 5000 and g.cash == 6500, "二阶段兑换码礼包应归个人钱包")
    V.assert(Collection.Record(g, "p2_4070", 1000) and State.GetCompanyCash(g) == 5000 and g.cash == 6620, "二阶段图鉴奖励应归个人钱包")
    V.assert(Collection.Record(g, "st_champ", 1) and g.cash == 6770, "个人历程图鉴奖励应归个人钱包")

    -- 旧档迁移：总额守恒、估值范围、幂等
    local old = State.New()
    old.phase = 2; old.cash = 12345; old.pandian.askPrice = 700000; old.pandian.negotiatedPrice = 600000; old.pandian.valuationModel = nil
    old.p2.financeMigrated = nil; old.p2.companyCash = nil
    local m = State.Migrate(old)
    V.assert(m.cash + m.p2.companyCash == 12345, "旧档拆分总额应守恒")
    V.assert(m.pandian.askPrice <= 1300000 and m.pandian.askPrice >= 1000000, "旧档估值迁移应落新范围 actual=" .. tostring(m.pandian.askPrice))
    local m2 = State.Migrate(m)
    V.assert(m2.cash == m.cash and m2.p2.companyCash == m.p2.companyCash and m2.pandian.askPrice == m.pandian.askPrice, "重复迁移必须幂等")
    -- 迁移后谈后价按比例保留旧折扣，不按旧绝对额重算
    V.assert(m.pandian.negotiatedPrice < m.pandian.askPrice, "旧档已有谈价折扣应保留")
    print("[FIN] all passed")
    V.finish()
end)
