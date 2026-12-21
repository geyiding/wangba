local State = require("core/State")
local Finance = require("phase2/Finance")
local Cafe = require("phase2/CafeSim")
local PD = require("phase1/PanDian")
local Expansion = require("phase2/Expansion")
local Rng = require("core/Rng")

V.atFrame(5, function()
    local s = State.New()
    s.cash = 300000
    V.assert(PD.BuyShares(s, 29) and s.phase == 1, "29%仍在第一阶段")
    V.assert(not Finance.Transfer(s, false, 1), "一阶段不可垫款")
    V.assert(PD.BuyShares(s, 1) and s.phase == 2, "30%接手")
    s.cash = 0
    V.assert(not Finance.Transfer(s, true, 99999) and not Finance.Transfer(s, false, 1), "本金不可分")
    V.assert(not PD.BuyShares(s, 1), "公款不可买股")
    s.cash, s.p2.companyCash = 2000, 2500
    V.assert(Finance.Transfer(s, false, 1000) and s.cash == 1000 and s.p2.ownerLoan == 1000, "垫款入账")
    V.assert(Finance.Transfer(s, true, 1000) and s.cash == 1500 and s.p2.ownerLoan == 500, "部分收回")
    V.assert(not Finance.Transfer(s, true, 1) and s.p2.companyCash == 3000, "周转保护")
    V.assert(Finance.Select(s, "growth") and not Finance.Select(s, "retain"), "本期只调一次")
    s = State.Deserialize(State.Serialize(s))
    V.assert(s.pandian.payoutPlan == "growth" and s.pandian.planLocked and s.p2.ownerLoan == 500, "读档保留方案和欠款")
    s.p2.companyCash = 30000
    V.assert(Finance.Transfer(s, true, 99999) and not Finance.Transfer(s, true, 1) and s.cash == 2000, "本金不能重领")
    local pd = s.pandian
    pd.dividendDays, pd.lastTickDay = 0, 0
    for _, profit in ipairs({10000,-6000,0,0}) do
        s.day = s.day + 1
        V.assert(not PD.OnDayPassed(s, profit), "未到期不派息")
    end
    V.assert(Finance.Dividend(s, pd.dividendPeriodProfit) == 1200, "亏损抵扣")
    s.day = s.day + 1
    local paid, amt = PD.OnDayPassed(s, 1000)
    V.assert(paid and amt == 1500 and s.cash == 3500 and s.p2.companyCash == 28000, "到期按股派息")
    V.assert(not PD.OnDayPassed(s, 1000) and s.cash == 3500, "同日不能重结")
    V.assert(Finance.Select(s, "retain") and Finance.Dividend(s, 5000) == 0, "新周期能留存")
    s.p2.staff = {{id="test", wage=3000}}
    V.assert(Cafe.CashReserve(s) >= 6640, "工资提高周转要求")
    s.p2.companyCash = 3100
    V.assert(Finance.PayManager(s, 10000) == 0 and Finance.Dividend(s, 10000, Finance.plans.normal) == 0, "不足周转不派发")
    s.p2.staff, s.p2.companyCash = {}, 30000
    s.p2.ownerLoan, pd.planLocked, pd.payoutPlan = nil, nil, nil
    s = State.Deserialize(State.Serialize(s))
    V.assert(s.p2.ownerLoan == 0 and s.pandian.payoutPlan == "normal" and s.cash == 3500, "旧档不追缴不补发")
    V.assert(Finance.Dividend(s, 10000) == 1500 and Finance.Dividend(s, -500) == 0, "常规按净利润派息")
    s.pandian.sharePct = 51
    V.assert(Finance.Dividend(s, 10000) == 2550, "控股后比例变化")
    s.cash = 0
    Cafe.RestockBar(s, "drinks")
    Cafe.StartDay(s)
    local rng = Rng.New(83)
    for h = 10,24 do s.p2.minute = h*60; Cafe.StepHour(s, rng) end
    local rep = Cafe.FinishDay(s, rng)
    V.assert(rep.managerPay > 0 and s.cash == rep.managerPay, "零元开局盈利当天有绩效")
    V.assert(30000 + rep.netProfit == s.p2.companyCash, "补货和绩效各计一次")
    local day = s.day
    V.assert(Cafe.FinishDay(s, rng) == rep and s.day == day and s.cash == rep.managerPay, "重复打烊不重付")
    s.p2.companyCash, s.p2.overdraftDays = -2501, 1
    V.assert(not Expansion.CheckEnding(s), "透支首日仍可自救")
    s.p2.overdraftDays = 2
    V.assert(Expansion.CheckEnding(s) ~= nil, "严重透支结局")
    print("[FINANCE] assertions completed")
end)
