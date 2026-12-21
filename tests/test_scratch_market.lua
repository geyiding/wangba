local State = require("core/State")
local Lucky = require("phase1/DailyLucky")
local Browser = require("phase1/Browser")
local Mask = require("phase1/ScratchMask")
local Rng = require("core/Rng")

local function ticket(roll, phase)
    local s = State.New()
    s.phase = phase or 1
    local n = 0
    Lucky.OnMorning(s, {
        Int = function(_, lo) return lo end,
        Next = function() n = n + 1; return n == 1 and 0.9 or roll end,
    })
    return s
end

local function finish(s)
    Lucky.UpdateScratchProgress(s, Lucky.SCRATCH_GOAL)
    return Lucky.ClaimScratch(s)
end

V.atFrame(5, function()
    local s = ticket(0.12)
    local dl = s.dailyLucky
    local before = s.p1.cardBalance
    V.assert(not Lucky.ClaimScratch(s), "no early claim")
    local m = Mask.New(dl)
    local r = Mask.Stroke(m, 0.1, 0.5, 0.9, 0.5)
    V.assert(r > 0.15 and r < 0.25 and Mask.Stroke(m, 0.1, 0.5, 0.9, 0.5) == r, "unique coverage")
    s = State.Deserialize(State.Serialize(s))
    dl = Lucky.OnMorning(s, Rng.New(17))
    V.assert(Mask.New(dl).count == m.count and dl.scratchPrize.cardGain == 100, "restore mask and prize")
    V.assert(finish(s) and s.p1.cardBalance == before + 100 and not Lucky.ClaimScratch(s), "exact recharge once")
    s.day = s.day + 1
    Lucky.OnMorning(s, Rng.New(13))
    V.assert(not dl.scratchClaimed and not dl.scratchMask and dl.scratchProgress == 0, "new day")
    s = ticket(0.35)
    local br = Browser.Ensure(s)
    V.assert(finish(s) and #br.inventory == 1 and br.inventory[1].id == "gpu", "physical gpu")
    local inv = br.inventory[1]
    local rng = Rng.New(421)
    local post = Browser.RefreshIntel(s, rng, true)[2]
    V.assert((post.teaser:find("18点后") ~= nil) == (post.isTrue == br.gpuEvening), "rumor and actual schedule")
    s.minute = 1079
    local bids = Browser.GenerateBids(s, inv.uid, rng)
    V.assert(bids == Browser.GenerateBids(s, inv.uid, rng), "same session cannot reroll")
    s.minute = 1080
    local cash = s.cash
    V.assert(not Browser.AcceptBid(s, inv.uid, 2) and s.cash == cash, "expired bid")
    local late = Browser.GenerateBids(s, inv.uid, rng)
    V.assert((late[2].price > bids[2].price) == br.gpuEvening, "session switch")
    s.day, s.minute = s.day + 1, 479
    V.assert(Browser.BidsValid(s, inv), "evening offer survives midnight")
    s.minute = 480
    V.assert(not Browser.BidsValid(s, inv), "morning session expires")
    Browser.OnNewDay(s, rng)
    late = Browser.GenerateBids(s, inv.uid, rng)
    V.assert(Browser.AcceptBid(s, inv.uid, 2) and s.cash == cash + late[2].price and #br.inventory == 0, "sale settles")
    V.assert(not Browser.AcceptBid(s, inv.uid, 2), "cannot resell")
    s = ticket(0.48)
    V.assert(finish(s) and Browser.EquipPeripheral(s, s.p1.browser.inventory[1].uid), "keyboard equips")
    s = ticket(0.62)
    br = Browser.Ensure(s)
    for i = 1, Browser.MAX_INV do br.inventory[i] = { uid = i } end
    cash = s.cash
    V.assert(finish(s) and #br.inventory == Browser.MAX_INV and s.cash == cash + 91, "full shelf paid once")
    s = ticket(0.4, 2)
    s.p2.barStock = { noodles = 5 }
    V.assert(finish(s) and s.p2.barStock.noodles == 85, "cafe stock")
    s = ticket(0.12)
    s.phase = 2
    cash = s.cash
    V.assert(finish(s) and s.cash == cash + 100, "recharge on takeover")
    s = ticket(0.76)
    V.assert(finish(s) and #s.dailyLucky.activeBuffs == 1, "buff still available")
    s = ticket(0.88)
    V.assert(finish(s) and s.dailyLucky.scratchPrize.kind == "cash", "cash still available")
    s.dailyLucky.scratchPity = 24
    s.day = s.day + 1
    Lucky.OnMorning(s, rng)
    V.assert(finish(s) and s.pandian.sharePct == 1, "grand pity")
end)
