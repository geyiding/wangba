if package and package.path then package.path = "scripts/?.lua;" .. package.path end
local State = require("core/State")
local Season = require("core/GameSeason")
local Market = require("phase1/Market")
local Cafe = require("phase2/CafeSim")
local Save = require("core/SaveService")
local oldSave, oldPrefs = Save.SavePrefs, Save.prefs
Save.SavePrefs, Save.prefs = function() end, State.DeepCopy(oldPrefs)
local function check(ok, name)
    if V then V.assert(not not ok, name) else assert(ok, name) end
end
local s = State.New()
check(not Season.Match(s, "gold"), "original tutorial market")
for day = 2, 13 do
    s.day = day
    local game, phase = Season.Today(s)
    Market.RollDailyPrice(s)
    local _, _, tier = Market.GetGameBoom(s, game.key)
    local meta = Market.GetMeta(game.key)
    local price = Market.GetPrice(s, game.key)
    check(tier == phase.tier and price >= meta.rateMin and price <= meta.rateMax
        and Market.GetGameHeatSummary(s, game.key).tag:find(phase.name), "market day " .. day)
end
s.day = 7
Market.SetPendingForecast(s, "raid", "down")
Market.RollDailyPrice(s)
check(select(3, Market.GetGameBoom(s, "raid")) == "cold" and not next(s.market.pendingForecast), "intel precedence")

local function shop(day, tech, screen)
    local t = State.New()
    t.day, t.phase, t.pandian.sharePct, t.p2.companyCash = day, 2, 30, 80000
    t.p2.upgrades.monitor = screen or 1
    if tech then Cafe.HireStaff(t, "tech_b") end
    Cafe.StartDay(t)
    t.p2.minute = 18 * 60
    return t
end
local base, trained, high = shop(7), shop(7, true), shop(7, false, 2)
for _, t in ipairs({ base, trained, high }) do
    t.p2.reputation = 2
    Cafe.StepHour(t)
end
check(base.p2.daily.rushHours == 1 and trained.p2.daily.rushHours == 2 and high.p2.daily.rushHours == 2, "equipment or staff")
check(trained.p2.daily.revSeat - base.p2.daily.revSeat == 10, "one more night seat billed once")
local cash = trained.p2.companyCash
Cafe.StepHour(trained)
check(trained.p2.companyCash == cash and trained.p2.staff[1].rushHours == 1, "duplicate hour")
for hr = 19, 22 do
    trained.p2.minute = hr * 60
    Cafe.StepHour(trained)
end
trained = State.Deserialize(State.Serialize(trained))
check(trained.p2.staff[1].rushHours == 5 and trained.p2.daily.rushHours >= 5, "shift progression survives save")
check(Season.Seats(select(2, Season.Today(trained)), 1, trained.p2.staff[1]) == 3, "trained staff capacity")
local closed = shop(7, true)
Cafe.SetZoneOpen(closed, "esports", false)
Cafe.StepHour(closed)
check(not closed.p2.daily.rushHours and not closed.p2.staff[1].rushHours, "closed area")
local slow = shop(9, true)
Cafe.StepHour(slow)
check(not slow.p2.daily.rushHours, "cooldown")
local busy = shop(3)
busy.p2.policyBrickFriendly, busy.p2.zones.lounge, busy.p2.reputation = true, true, 5
busy.p2.upgrades.pc, busy.p2.upgrades.chair, busy.p2.minute = 4, 3, 19 * 60
Cafe.StepHour(busy)
check(busy.p2.daily.occNow <= Cafe.Capacity(busy), "cannot overbook")
local full = shop(7,true,3)
full.p2.reputation, full.p2.minute = 5, 19 * 60
Cafe.StepHour(full)
check(not full.p2.daily.rushHours and full.p2.staff[1].rushHours == 1, "full room trains without extra seats")
local t = shop(7)
local d = t.p2.daily
d.bubbles = { {id=1,kind="coin",amount=100}, {id=2,kind="coin",amount=100}, {id=3,kind="coin",amount=100} }
Cafe.SettleBubble(t, 3)
check(d.revOther == 0, "no unattended income without cashier")
Cafe.HireStaff(t, "clerk_a")
local before = t.p2.companyCash
Cafe.SettleBubble(t, 1)
check(not Cafe.CollectBubble(t, 1) and d.revOther == 85 and t.p2.companyCash == before + 85, "expired once")
Cafe.CollectBubble(t, 2)
check(d.revOther == 185 and t.p2.companyCash == before + 185, "manual collection")
d.bubbles = { {id=4,kind="coin",amount=100} }
local report = Cafe.FinishDay(t)
check(report.revOther == 270 and report.rushNote:find("代收¥170") and report.rushNote:find("八宝粥开服"), "closing report")
local after = t.p2.companyCash
check(Cafe.FinishDay(t) == report and t.p2.companyCash == after, "close once")
Save.SavePrefs, Save.prefs = oldSave, oldPrefs
