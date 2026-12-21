local State = require("core/State")
local Finance = {}

Finance.plans = {
    retain = { name = "留存扩店", percent = 0 },
    normal = { name = "常规派息", percent = 50 },
    growth = { name = "加速增持", percent = 100 },
}

function Finance.Plan(s)
    return Finance.plans[s.pandian.payoutPlan] or Finance.plans.normal
end

function Finance.Select(s, key)
    local pd = s.pandian
    if s.phase ~= 2 or pd.planLocked or not Finance.plans[key] or pd.payoutPlan == key then return false end
    pd.payoutPlan, pd.planLocked = key, true
    State.AddLog(s, "本期分红：" .. Finance.plans[key].name)
    State.Bump(s)
    return true
end

function Finance.Available(s)
    -- CafeSim also loads PanDian, so resolve the operating budget only at settlement.
    local reserve = require("phase2/CafeSim").CashReserve(s)
    return math.max(0, math.floor(State.GetCompanyCash(s) - reserve)), reserve
end

function Finance.Transfer(s, repay, amount)
    if not s or s.phase ~= 2 or not s.p2 then return false, 0 end
    local loan = s.p2.ownerLoan or 0
    local limit = repay and math.min(loan, (Finance.Available(s))) or s.cash
    local amt = math.floor(math.min(tonumber(amount) or 0, limit))
    if not (amt > 0) then return false, 0 end
    local delta = repay and -amt or amt
    s.p2.ownerLoan = loan + delta
    s.cash = s.cash - delta
    State.AddCompanyCash(s, delta)
    local note = (repay and "收回垫款 ¥" or "个人垫付 ¥") .. amt
    State.AddLog(s, note)
    State.Toast(note)
    State.Bump(s)
    return true, amt
end

function Finance.Dividend(s, profit, plan)
    local pool = math.max(0, profit) * (plan or Finance.Plan(s)).percent / 100
    return math.min(math.floor(pool * s.pandian.sharePct / 100), (Finance.Available(s)))
end

function Finance.ManagerShare(s, profit)
    -- Recover any deficit this cycle before taking a share of today's earnings.
    local eligible = math.max(0, profit + math.min(0, s.pandian.dividendPeriodProfit or 0))
    return math.floor(eligible * 0.30)
end

function Finance.PayManager(s, profit)
    local pay = math.min(Finance.ManagerShare(s, profit), (Finance.Available(s)))
    if pay > 0 then
        State.ChargeCompanyCash(s, pay)
        s.cash = s.cash + pay
    end
    return pay
end

return Finance
