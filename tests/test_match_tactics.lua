if package and package.path then package.path = "scripts/?.lua;" .. package.path end
local State = require("core/State")
local Club = require("phase2/EsportsClub")
local Expansion = require("phase2/Expansion")
local Data = require("config/Phase2Data")
local win = { Next = function() return 0.01 end }
local lose = { Next = function() return 0.99 end }

local function seed()
    local s = State.New()
    s.phase, s.day, s.p2.companyCash = 2, 6, 5000000
    Club.FormClub(s, {})
    return s
end

local s = seed()
local club = Club.Ensure(s)
local _, before = Club.EstimateWinProb(s, "netcafe", "steady", "ban_core")
club.roleTrain.jg = 5
local _, after = Club.EstimateWinProb(s, "netcafe", "steady", "ban_core")
assert(before.aceRole == "jg" and before.banDelta > after.banDelta)
s.p2.companyCash = 0
assert(not Club.PrepareMatch(s, "netcafe", "rush", "ban_core", win) and Club.CanPlayToday(s))

s = seed()
local repeatMatch = Club.PrepareMatch(s, "netcafe", "rush", "ban_core", win)
local trade = repeatMatch.coachOptions[2]
Club.ApplyCoachCall(s, repeatMatch, trade.id, lose)
assert(repeatMatch.games[2].conceded and repeatMatch.coachOptions[2].prob < trade.prob)
assert(repeatMatch.coachOptions[2].give == trade.give)

local rounds = 0
for _, lg in ipairs(Data.PRO_LEAGUES) do
    for idx, stage in ipairs(lg.stages) do
        for _, sweep in ipairs({ false, true }) do
            s = seed()
            club = Club.Ensure(s)
            for _, other in ipairs(Data.PRO_LEAGUES) do club.cupsWon[other.id] = other.idx < lg.idx end
            club.leagueProgress[lg.id] = idx
            local ban = sweep and "ban_protect" or "ban_core"
            local prob = Club.EstimateWinProb(s, lg.id, "steady", ban)
            local md = assert(Club.PrepareMatch(s, lg.id, "steady", ban, sweep and lose or win))
            assert(#md.games == 1 and md.games[1].prob == prob and md.aceRole == stage.aceRole)
            assert(md.games[1].nextTarget == stage.aceRole and not Club.CommitMatch(s, md, {}))
            local cash = State.GetCompanyCash(s)
            assert(cash == 5000000 - md.feePaid)
            assert(not Club.PrepareMatch(s, lg.id, "rush", ban, win) and cash == State.GetCompanyCash(s))
            s = State.Deserialize(State.Serialize(s))
            s.day = s.day + 1
            club = Club.Ensure(s)
            md = assert(club.pendingMatch)
            assert(not Club.CanPlayToday(s) and not Expansion.CanPlayTournamentToday(s))
            local drain = 0
            while md.awaitingCoachCall do
                local n = #md.games
                assert(n < stage.bo)
                local a, b = md.coachOptions[1], md.coachOptions[2]
                assert(a.focus == b.give and b.focus == a.give and a.drain > b.drain)
                local choice = sweep and b or (n % 2 == 1 and a or b)
                drain = drain + choice.drain
                local rng = (sweep or n % 2 == 1) and lose or win
                Club.ApplyCoachCall(s, md, choice.id, rng)
                Club.ApplyCoachCall(s, md, choice.id, rng)
                local last = md.games[#md.games]
                assert(#md.games == n + 1 and last.prob == choice.prob and last.nextTarget == choice.give)
                assert(last.timeline[1]:find(choice.name) and last.prob <= 0.92)
            end
            assert(md.won ~= sweep and #md.games == (sweep and md.needWins or stage.bo))
            assert(md.games[#md.games].isDecider ~= sweep and drain == md.extraDrain)
            local form = club.form
            local ok, ceremony = Club.CommitMatch(s, md, {})
            assert(ok and not club.pendingMatch and not Club.CommitMatch(s, md, {}))
            assert((ceremony ~= nil) == (md.isFinal and md.won))
            assert(State.GetCompanyCash(s) == cash + md.prize and club.totalSeries == 1)
            local base = stage.bo == 3 and 10 or 16
            assert(club.form == form - (sweep and base / 2 or base) - drain)
            rounds = rounds + 1
        end
    end
end
print("MATCH_TACTICS_OK", rounds)
return seed
