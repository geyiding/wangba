-- UrhoX validation entry: 引导与口径补充回归（营业外入账 + 熟客守座引导 + 赛季简述）。
local State = require("core/State")
local Rng = require("core/Rng")
local Cafe = require("phase2/CafeSim")
local Regulars = require("phase2/Regulars")
local CafeGuidance = require("phase2/CafeGuidance")
local Season = require("core/GameSeason")

V.atFrame(4, function()
    local s = State.New()
    s.phase, s.chapter, s.day, s.pandian.sharePct = 2, 7, 8, 30
    s.p2.companyCash = 50000
    s.p2.stage = "prep"
    s.p2.competitor.active, s.p2.competitor.threat = true, 45
    s.p2.competitor.priceWarDays = 2
    s.p2.regulars = nil
    V.assert(State.AddCompanyExternalIncome(s, 27500, "晋级红包"), "external income accepted")
    V.assert(s.p2.companyCash == 77500 and s.p2.pendingExtIncome == 27500, "external income waits for next report")
    local brief = Season.Brief(s)
    V.assert(brief:find("18-22点", 1, true) ~= nil, "season brief shows evening window: " .. tostring(brief))

    Cafe.StartDay(s)
    V.assert(s.p2.daily.extIncome == 27500 and s.p2.pendingExtIncome == 0, "external income moves into daily")
    local rep = Cafe.FinishDay(s, Rng.New(7))
    V.assert(rep and rep.extIncome == 27500, "report keeps external income separate")
    V.assert(rep.revOther == 0 and rep.extIncome == 27500, "external income not counted as business revenue")
    V.assert(State.GetCompanyCash(s) == 77500 - rep.totalCost, "external income entered company cash once")

    -- 熟客守座引导：星耀抢客且尚未留座时，给一张可直接执行的留座卡。
    local s2 = State.New()
    s2.phase, s2.chapter, s2.day, s2.pandian.sharePct = 2, 7, 9, 30
    s2.p2.companyCash = 50000
    s2.p2.stage = "prep"
    s2.p2.competitor.active, s2.p2.competitor.threat = true, 45
    s2.p2.competitor.priceWarDays = 2
    s2.p2.competitor.actionDay = 0
    s2.p2.regulars = nil
    local guide = CafeGuidance.Make(s2, 1, {}, 10, nil)
    V.assert(guide ~= nil, "rival attack should surface a guidance card")
    V.assert(guide.action == "reserve_regular", "guidance action should reserve regular seat")
    V.assert(guide.title:find("留座守住", 1, true) ~= nil, "guidance title mentions holding")
    local ok = CafeGuidance.Resolve(s2, guide, Rng.New(8), {})
    V.assert(ok and s2.pandian.regulars and s2.pandian.regulars.id == "ajie", "guidance directly reserves regular seat")
    V.assert(not Regulars.Status(s2).canBook, "seat now reserved")

    print("GUIDANCE_COPY_OK")
end)
