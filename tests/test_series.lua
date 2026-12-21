-- Run with Lua 5.4 from the project root, or require from a Maker validation entry.
if package and package.path then package.path = "scripts/?.lua;" .. package.path end
local State = require("core/State")
local Crew = require("phase1/Crew")
local Boss = require("phase1/PrivateBoss")
local Studio = require("phase1/Studio")
local Work = require("phase1/Work")

local function seed()
    local s = State.New()
    s.day, s.minute, s.cash = 7, 1182, 1000
    local b = {
        id = "pb_test", name = "周老板", portrait = "ui_hd/portraits/boss_01.png",
        trust = 38, completedCount = 2, added = true, chatLogs = {
            { from = "npc", text = "上次打得不错，今天再帮我冲一次榜？" },
        },
        inquiry = { stage = "ask_take", expiresAt = 7 * 1440 + 1400,
            qLow = 102, qMid = 116, qHigh = 143, fairPrice = 116, diff = 0.06,
            gameKey = "boost", gameShort = "代练", title = "巅峰赛高分冲榜私单", duration = 90 },
    }
    Boss.Ensure(s).bosses = { b }
    local cr = Crew.Ensure(s)
    for i = 1, 6 do
        local m = State.DeepCopy(Crew.ROSTER[i])
        m.stamina, m.morale, m.tech, m.specScore = 85, 74, 80, 80
        m.contractId, m.contractName = "normal", "全职"
        cr.members[i] = m
    end
    local st = Studio.Ensure(s)
    st.unlocked, st.seats, st.assignedIds = true, 3, {cr.members[1].id, cr.members[2].id}
    return s, b, cr, cr.members[1]
end

local s, b, cr, m = seed()
b.trust = 23
assert(not Boss.SignSeries(s, b.id))
b.trust = 24
cr.acceptedOrders = {{}, {}, {}}
assert(not Boss.SignSeries(s, b.id))
cr.acceptedOrders = {}
local ok, o = Boss.SignSeries(s, b.id)
assert(ok and o.deposit == 0 and s.cash == 1000 and not Boss.SignSeries(s, b.id))
local full = Studio.CalcHourlyRate(s)
for _ = 1, 30 do Studio.TickMinute(s) end
assert(Crew.AssignAcceptedOrder(s, m.id, o.uid))
local half, workers = Studio.CalcHourlyRate(s)
assert(workers == 1 and half < full)
for _ = 1, 30 do Studio.TickMinute(s) end
assert(math.abs(s.studio.vaultCash - (half + full) / 2) < 0.001)
for day = 1, 3 do
    if day > 1 then
        assert(o.status == "reserved" and o.preferred == m.id)
        assert(not Crew.StartSelfOrder(s, o.uid) and not Crew.AssignAcceptedOrder(s, m.id, o.uid))
        s = State.Migrate(State.DeepCopy(s))
        cr, b = Crew.Ensure(s), Boss.GetBoss(s, b.id)
        o, m = cr.acceptedOrders[1], cr.members[1]
        s.day, s.minute = o.opensAt // 1440, o.opensAt % 1440
        Crew.TickMinute(s)
        assert(o.status == "waiting" and o.seriesDay == day)
        local _, p = Crew.DispatchStats(s, m, o)
        local copy = State.DeepCopy(o)
        copy.preferred = nil
        local _, q = Crew.DispatchStats(s, m, copy)
        assert(p > q)
        assert(Crew.AssignAcceptedOrder(s, m.id, o.uid))
    end
    m.activeOrder.elapsed = 90
    Crew.TickMinute(s)
    assert(m.practice.boost == day and #cr.pendingPayouts == day)
    assert(s.cash == 1000 + 102 * (day == 3 and 4 or day))
end
Boss.ResolveSeries(s, o, true, m.id)
assert(s.cash == 1408 and #cr.acceptedOrders == 0 and not b.seriesUid and b.seriesDone == 1)
m.strike = true
assert(select(2, Studio.CalcHourlyRate(s)) == 1)

s, b, cr, m = seed()
ok, o = Boss.SignSeries(s, b.id)
s.p1.sleeping, s.day, s.minute = true, 8, 463
Crew.TickMinute(s)
assert(#cr.acceptedOrders == 0 and not b.seriesUid and s.cash == 1000)

s, b, cr, m = seed()
ok, o = Boss.SignSeries(s, b.id)
assert(Crew.AssignAcceptedOrder(s, m.id, o.uid))
m.activeOrder.elapsed = 90
Crew.TickMinute(s, {Next = function() return 0.999 end})
assert(not b.seriesUid and #cr.acceptedOrders == 0 and s.cash == 1000 and not m.practice)

s, b, cr, m = seed()
ok, o = Boss.SignSeries(s, b.id)
s.p1.pcOnline, s.p1.cardBalance = true, 100
assert(Crew.StartSelfOrder(s, o.uid))
local w = s.p1.windows[1]
Work.AdvanceBoostOrderOneStep(s, w, 0.02)
assert(not o.manualClear)
Work.AdvanceBoostOrderOneStep(s, w, 0.02, nil, true)
assert(Work.CalcOrderWinRate(s, w) == 1)
o.elapsed = 89
Crew.TickMinute(s, {Next = function() return 0.999 end})
assert(o.seriesDay == 2 and not o.manualClear and o.preferred == "self")
local balance = s.cash
local handover = State.DeepCopy(s)
Boss.EndSeriesOnHandover(handover)
assert(handover.cash == balance and not Boss.GetBoss(handover, b.id).seriesUid and #handover.p1.crew.acceptedOrders == 0)
for day = 2, 3 do
    s.day = s.day + 1
    Crew.TickMinute(s)
    assert(Crew.StartSelfOrder(s, o.uid))
    Work.AdvanceBoostOrderOneStep(s, s.p1.windows[1], 0.02, nil, true)
    o.elapsed = 89
    balance = s.cash
    Crew.TickMinute(s)
    local result = State.runtime.pendingOrderResult
    assert(result.seriesDay == day and result.totalReturned == s.cash - balance)
    assert(result.seriesBonus == (day == 3 and 102 or 0))
end
assert(#cr.acceptedOrders == 0 and b.seriesDone == 1)

s, b, cr, m = seed()
assert(Boss.AnswerTake(s, b.id, true))
assert(Boss.SubmitQuote(s, b.id, "low"))
o = cr.acceptedOrders[1]
assert(not o.seriesDay and o.deposit == 15 and s.cash == 985)
m.practice = {boost = 5}
assert(Crew.AssignAcceptedOrder(s, m.id, o.uid))
m.activeOrder.elapsed = 90
Crew.TickMinute(s)
assert(m.practice.boost == 5 and s.cash == 1102 and #cr.acceptedOrders == 0)

s, b, cr, m = seed()
ok, o = Boss.SignSeries(s, b.id)
assert(Crew.AssignAcceptedOrder(s, m.id, o.uid))
Boss.EndSeriesOnHandover(s)
assert(s.cash == 1000 and not m.activeOrder and not b.seriesUid and #cr.acceptedOrders == 0)
print("SERIES_TESTS_OK")
return seed
