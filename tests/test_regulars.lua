-- Isolated states only. Do not write preferences during the handover.
if package and package.path then package.path = "scripts/?.lua;" .. package.path end
local State = require("core/State")
local Save = require("core/SaveService")
local Engine = require("core/GameEngine")
local R = require("phase2/Regulars")
local C = require("phase2/Competitor")
local Cafe = require("phase2/CafeSim")
local Shares = require("phase1/PanDian")
local oldState, prefs, savePrefs = Engine.state, Save.prefs, Save.SavePrefs
Save.prefs, Save.SavePrefs = State.DeepCopy(prefs), function() end

local function seed()
    local s = State.New()
    s.phase, s.chapter, s.day, s.pandian.sharePct = 2, 7, 8, 30
    s.p2.companyCash = 200000
    s.p2.competitor.active, s.p2.competitor.threat = true, 45
    Cafe.StartDay(s)
    return s
end

local function step(s, hr)
    s.p2.minute = hr * 60
    Cafe.StepHour(s, nil)
    assert(s.p2.daily.occNow <= Cafe.Capacity(s))
end

local s = State.Migrate(State.New())
s.day, s.minute, s.cash = 8, 600, 1000000
assert(not R.Reserve(s, "ajie", 1))
s.pandian.sharePct = 10
assert(not R.Reserve(s, "ajie", 3) and R.Reserve(s, "ajie", 1))
assert(not R.Reserve(s, "dapeng", 1) and R.Cancel(s) and not R.Cancel(s))
s.pandian.sharePct = 20
assert(R.Reserve(s, "ajie", 3))
s.minute, s.p1.sleeping, s.npcs.xiaoliu.trust = 1319, true, 40
Engine.state = s
Engine.AdvanceMinutes(1, false)
local afterTrial = s.cash
R.Trial(s)
assert(R.Status(s).nights == 2, "nights " .. R.Status(s).nights)
assert(not R.Cancel(s), "already served")
assert(s.cash == afterTrial and s.p1.dailyLedger.inc.shift == 30)
s = State.Deserialize(State.Serialize(s))
assert(Shares.BuyShares(s, 10) and s.phase == 2 and R.Status(s).nights == 2)
Cafe.StartDay(s)
for hr = 19, 22 do step(s, hr) end
assert(not s.p2.daily.regularVisit and R.Status(s).nights == 2)
Cafe.FinishDay(s)
Cafe.StartDay(s)
assert(not Cafe.SetZoneOpen(s, "hall", false))
for hr = 19, 22 do
    step(s, hr)
    local cash = s.p2.companyCash
    step(s, hr)
    assert(s.p2.companyCash == cash)
    if hr == 20 then s = State.Deserialize(State.Serialize(s)) end
end
assert(s.p2.daily.regularVisit.revenue == 120 and R.Status(s).nights == 1)
assert(Cafe.FinishDay(s).regularNote:find("120"))

s = seed()
local c = s.p2.competitor
assert(C.ExecuteAction(s, "member_coupon") and not C.ExecuteAction(s, "member_coupon"))
assert(c.countered == 0 and not C.ExecuteAction(s, "acquire_rival"))
for i = 1, 3 do
    s.day = s.day + 1
    Cafe.StartDay(s)
    c.reviewAttackDays = 2
    assert(R.Reserve(s, "dapeng", 1))
    local chance = R.Offer(s, "dapeng").chance
    assert(C.ExecuteAction(s, "esports_show") and R.Offer(s, "dapeng").chance == 100 and chance < 100)
    for hr = 19, 22 do
        step(s, hr)
        if hr == 19 then assert(not s.p2.daily.regularVisit and not R.Cancel(s)) end
    end
    assert(c.countered == i and s.p2.daily.regularVisit.revenue == 180)
    assert(not C.HoldCustomer(s))
end
assert(C.ExecuteAction(s, "acquire_rival") and not C.ExecuteAction(s, "acquire_rival"))

s = seed()
s.p2.competitor.reviewAttackDays = 2
assert(R.Reserve(s, "dapeng", 1))
local miss = { Next = function() return 0.999 end }
assert(R.Step(s, 19, 20, miss) == 5 and R.Step(s, 20, 20, miss) == 0)
assert(not R.Status(s).id and s.p2.competitor.countered == 0)
s = seed()
s.p2.xiaoliuManager, s.p2.competitor.reviewAttackDays = true, 2
assert(R.Reserve(s, "dapeng", 1))
for hr = 19, 22 do R.Step(s, hr, 20, miss) end
assert(s.p2.daily.regularVisit.revenue == 90 and s.p2.competitor.countered == 0)

-- Saturate the hall: same 20 seats and same hourly price, no duplicated package revenue.
s = seed()
s.p2.reputation, s.p2.upgrades.pc = 5, 4
s.p2.zones.lounge, s.p2.policyBrickFriendly = true, true
local other = State.DeepCopy(s)
assert(R.Reserve(s, "ajie", 1))
for hr = 19, 22 do step(s, hr); step(other, hr) end
assert(s.p2.daily.zoneRev.hall == 480 and other.p2.daily.zoneRev.hall == 480)
assert(s.p2.daily.revSeat == other.p2.daily.revSeat and s.p2.companyCash == other.p2.companyCash)
assert(s.p2.daily.walkedAway == other.p2.daily.walkedAway + 20)
Engine.state, Save.prefs, Save.SavePrefs = oldState, prefs, savePrefs
print("REGULARS_TESTS_OK")
return seed
