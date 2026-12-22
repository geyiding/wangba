-- UrhoX validation entry. Run in isolation: no player files or cloud writes.
local UI = require("urhox-libs/UI")
local Save = require("core/SaveService")
local Engine = require("core/GameEngine")
local Club = require("phase2/EsportsClub")
local Modal = require("ui/EsportsMatchModal")
local State = require("core/State")
local mem, root, frame = {}, nil, 0
local roll = 0.01
local function checkSponsorAmounts()
    local count = 0
    for _, lg in ipairs(require("config/Phase2Data").PRO_LEAGUES) do
        local previous = 0
        for idx, stage in ipairs(lg.stages) do
            local fee = Club.GetStageFee(lg, idx)
            local md = { leagueId = lg.id, stageIdx = idx, feePaid = fee, pWins = 1,
                prize = math.max(1000, math.floor(fee * 0.35)), awaitingCoachCall = true }
            assert(not Club.GetSponsorPreview(md))
            md.awaitingCoachCall, md.mvp = false, {}
            local loss = assert(Club.GetSponsorPreview(md))
            assert(loss > 0 and loss + md.prize < fee)
            md.won, md.isFinal, md.prize = true, idx == #lg.stages, stage.stagePrize
            local win = assert(Club.GetSponsorPreview(md))
            local expected = math.floor(md.prize * (md.isFinal and 1.5 or 2.5) + 0.5)
            assert(win == expected and win > previous and win > loss and win > md.prize,
                "winner sponsor should be a large multiple of stage prize")
            previous = win
            md.committed = true
            assert(not Club.GetSponsorPreview(md))
            count = count + 1
        end
    end
    print("SPONSOR_AMOUNTS_OK", count)
end
local function tap(id)
    local box = assert(root:FindById(id), id):GetAbsoluteLayout()
    assert(box.w > 0 and box.h > 0, id)
    local function event()
        return { x = (box.x + box.w / 2) * UI.GetScale(), y = (box.y + box.h / 2) * UI.GetScale(),
            pointerId = 1, isPrimary = true, pointerType = "touch" }
    end
    UI.HandlePointerDown(event())
    UI.HandlePointerUp(event())
end

local function checkSave(n, resume)
    local saved = assert(Save.PeekLocal())
    local md = Club.Ensure(saved).pendingMatch
    assert(md and #md.games == n, "expected round " .. n .. ", saved " .. (md and #md.games or 0))
    assert(State.GetCompanyCash(saved) == 0 and not Club.CanPlayToday(saved))
    if resume then
        assert(Engine.LoadStateIntoPlay(saved))
        Modal.Open()
        assert(Modal.GetMatchDataForTest() == md)
    end
    return md
end

function Start()
    Save.SetMocks({ read = function(k) return mem[k] end,
        write = function(k, v) mem[k] = v; return true end }, { userId = 0 })
    require("core/LeaderboardService").SubmitProgress = function() end
    UI.Init({ theme = "default-dark", scale = UI.Scale.DESIGN_RESOLUTION(390, 680),
        fonts = { { family = "sans", weights = { normal = "Fonts/MiSans-Regular.ttf", bold = "Fonts/MiSans-Bold.ttf" } } } })
    UI.Theme.SetFontScale(0.75)
    Engine.Init()
    require("core/AdService").SetMockAutoComplete(true)
    checkSponsorAmounts()
    root = UI.Panel { width = "100%", height = "100%", children = { Modal.Build() } }
    UI.SetRoot(root)
    local s = State.New()
    s.phase, s.day, s.p2.companyCash, s.pandian.sharePct = 2, 104, 14000, 30
    Club.FormClub(s, {})
    local club = Club.Ensure(s)
    club.cupsWon.netcafe, club.cupsWon.city, club.leagueProgress.provincial = true, true, 3
    Engine.state, Engine.rng = s, { Next = function() return roll end }
    Modal.Open(1)
    SubscribeToEvent("Update", "RunMatchTest")
end

function RunMatchTest()
    frame = frame + 1
    Modal.Tick(1 / 60)
    Save.Update(1 / 60, Engine.state, true)
    if frame == 10 then
        tap("clubStart")
    elseif frame == 20 then
        Save.MarkDirty(Engine.state)
        tap("clubLock")
        local md = assert(Modal.GetMatchDataForTest(), "lock")
        assert(md.rivalName == "江南飓风俱乐部" and md.bo == 5 and md.pWins == 1 and md.rWins == 0)
        assert(md.feePaid == 14000 and md.awaitingCoachCall)
    elseif frame == 100 then
        tap("clubLeave")
        assert(not Modal.IsOpen())
        checkSave(1, true)
    elseif frame >= 130 and frame <= 220 and (frame - 100) % 30 == 0 then
        local n = (frame - 100) // 30 + 1
        roll = n % 2 == 0 and 0.99 or 0.01
        tap("clubCall" .. (n % 2 + 1))
        tap("clubCall1")
        assert(#Modal.GetMatchDataForTest().games == n, "round " .. n)
        local md = checkSave(n, n == 5)
        if n == 5 then assert(md.pWins == 3 and md.rWins == 2 and md.mvp) end
    elseif frame == 250 then
        tap("clubReview")
    elseif frame == 255 then
        local md = Modal.GetMatchDataForTest()
        assert(Club.GetSponsorPreview(md) == 270000)
        tap("clubSponsorPacket")
        assert(md.sponsorClaimed == true and md.sponsorAmount == 270000)
        assert(State.runtime.toast.text:find("赞助商夺冠红包", 1, true) ~= nil,
            "sponsor toast: " .. tostring(State.runtime.toast.text))
        assert(State.GetCompanyCash(Engine.state) == 270000)
        tap("clubSponsorPacket")
        assert(not Club.ClaimSponsor(Engine.state, md), "same match cannot claim sponsor twice")
        assert(State.GetCompanyCash(Engine.state) == 270000)
        local saved = assert(Save.PeekLocal())
        local smd = Club.Ensure(saved).pendingMatch
        assert(smd and smd.sponsorClaimed == true and smd.sponsorAmount == 270000,
            "claimed sponsor state should survive save")
    elseif frame == 260 then
        local md = Modal.GetMatchDataForTest()
        Save.MarkDirty(Engine.state)
        tap("clubClaim")
        local saved = assert(Save.PeekLocal())
        local club = Club.Ensure(saved)
        assert(not club.pendingMatch and club.totalSeries == 1 and club.cupsWon.provincial)
        assert(not Club.CommitMatch(saved, md, {}) and State.GetCompanyCash(saved) == md.prize + 270000)
        assert(not Club.CanPlayToday(saved))
        saved.day = saved.day + 1
        assert(Club.CanPlayToday(saved))
        print("LDL_RESUME_OK", md.finalScore, md.prize)
        Modal.Close()
        club.cupsWon.provincial, club.leagueProgress.provincial = nil, 3
        saved.p2.companyCash = 14000
        Engine.state, roll = saved, 0.99
        Modal.Open(1)
    elseif frame == 270 then
        tap("clubStart")
    elseif frame == 280 then
        tap("clubLock")
        checkSave(1)
    elseif frame == 310 or frame == 340 then
        tap("clubCall2")
        checkSave(frame == 310 and 2 or 3)
    elseif frame == 370 then
        tap("clubReview")
    elseif frame == 380 then
        local md = Modal.GetMatchDataForTest()
        assert(md.rWins == 3 and md.pWins == 0)
        assert(not Club.GetSponsorPreview(md))
        assert(root:FindById("clubSponsorPacket"):GetAbsoluteLayout().w == 0)
        tap("clubClaim")
        local saved = assert(Save.PeekLocal())
        local club = Club.Ensure(saved)
        assert(not club.pendingMatch and club.totalSeries == 2 and club.totalWins == 1)
        assert(club.leagueProgress.provincial == 1 and State.GetCompanyCash(saved) == md.prize)
        print("LDL_LOSS_OK", md.finalScore, md.prize)
    elseif frame == 390 then
        local s = Engine.state
        s.day, s.p2.companyCash = 106, 180000
        local club = Club.Ensure(s)
        club.cupsWon.national, club.leagueProgress.worlds = true, 4
        roll = 0.01
        local md = assert(Club.PrepareMatch(s, "worlds", "steady", "ban_core", Engine.rng))
        while md.awaitingCoachCall do
            Club.ApplyCoachCall(s, md, md.coachOptions[1].id, Engine.rng)
        end
        assert(Club.GetSponsorPreview(md) == 2400000)
        Modal.SetMatchForPreview(md, "result")
    elseif frame == 430 then
        tap("clubSponsorPacket")
        assert(Modal.IsOpen() and State.GetCompanyCash(Engine.state) == 2508000)
        Modal.Close()
        assert(not Modal.IsOpen() and State.GetCompanyCash(Engine.state) == 4108000)
        print("SPONSOR_RESULT_OK")
    elseif frame == 435 then
        local s = Engine.state
        s.day, s.p2.companyCash = 107, 3000
        local md = assert(Club.PrepareMatch(s, "netcafe", "steady", "ban_core", Engine.rng))
        roll = 0.99
        for i = 1, 2 do Club.ApplyCoachCall(s, md, md.coachOptions[i].id, Engine.rng) end
        assert(md.pWins == 1 and md.rWins == 2 and Club.GetSponsorPreview(md) == 800)
        Modal.SetMatchForPreview(md, "result")
    elseif frame == 510 then
        tap("clubSponsorPacket")
        assert(Modal.IsOpen() and State.GetCompanyCash(Engine.state) == 800)
        tap("clubClaim")
        assert(State.GetCompanyCash(Engine.state) == 1850)
        print("SPONSOR_FIRST_CUP_OK")
    end
end
