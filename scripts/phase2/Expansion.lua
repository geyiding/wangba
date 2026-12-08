-- ============================================================================
-- Expansion: Ch8 分店/电竞酒店/战队扩张 + 4 大结局检测 + 二周目继承
-- ============================================================================
local State = require("core/State")
local P2Data = require("config/Phase2Data")
local Chapters = require("config/Chapters")
local Origins = require("config/Origins")
local Audio = require("core/AudioService")

local Expansion = {}

function Expansion.GetItemCost(s, item)
    if not item then return 0 end
    local ex = s and s.p2 and s.p2.expansion
    if item.id == "studio_b" and ex and (ex.studioDiscount or 0) > 0 then
        return math.floor(item.cost * (1 - math.min(0.4, ex.studioDiscount)) + 0.5)
    end
    return item.cost
end

function Expansion.Buy(s, expId)
    local p2 = s.p2
    local ex = p2.expansion
    for _, item in ipairs(P2Data.EXPANSIONS) do
        if item.id == expId then
            if item.id == "branch" and (ex.branches or 1) >= (item.maxCount or 5) then
                State.Toast("已经开满 5 家连锁分店了！")
                return false
            elseif item.id == "hotel" and ex.esportsHotel then
                State.Toast("已建成电竞主题酒店")
                return false
            elseif item.id == "studio_b" and ex.studioBranch then
                State.Toast("已建成合规训练基地")
                return false
            elseif item.id == "team" and ex.esportsTeam then
                State.Toast("极速电竞战队已成立")
                return false
            end

            local cost = Expansion.GetItemCost(s, item)
            if s.cash < cost then
                State.Toast("扩张资金不足 ¥" .. cost)
                return false
            end
            s.cash = s.cash - cost
            if item.id == "branch" then
                ex.branches = (ex.branches or 1) + 1
                State.Toast(string.format("恭喜！第 %d 家极速连锁分店开业！", ex.branches))
            elseif item.id == "hotel" then
                ex.esportsHotel = true
                State.Toast("电竞主题酒店正式开门迎客！")
            elseif item.id == "studio_b" then
                ex.studioBranch = true
                State.Toast("合规代练基地并入网吧版图！")
            elseif item.id == "team" then
                ex.esportsTeam = true
                State.Toast("极速电竞战队成立！可出征城市赛！")
            end
            p2.reputation = math.min(5.0, p2.reputation + 0.10)
            p2.authority = math.min(100, (p2.authority or 15) + 5)
            Audio.Play("wb_bigdrop")
            State.AddLog(s, "完成扩张：" .. item.name)
            State.Bump(s)
            return true
        end
    end
    return false
end

local ROUND_LOGS = {
    { win = "一级团抢下双河蟹建立经济优势", lose = "开局野区视野被抓，经济微落" },
    { win = "中路一波漂亮五杀团灭直推高地", lose = "大龙团走位失误，高地塔险失" },
    { win = "极限偷家爆水晶拿下本回合胜利！", lose = "门牙塔读秒差一刀，惜败一局" },
}

function Expansion.PrepareTournamentMatch(s, tacticId, rng, skipCost)
    local p2 = s and s.p2
    local ex = p2 and p2.expansion
    if not ex or not ex.esportsTeam then
        State.Toast("需先在「扩张」组建极速电竞战队")
        return nil
    end
    if not skipCost then
        if (s.cash or 0) < 1500 then
            State.Toast("出征城市赛经费不足 ¥1,500")
            return nil
        end
        s.cash = s.cash - 1500
    end
    local tactic = P2Data.TEAM_TACTICS and P2Data.TEAM_TACTICS[1] or { id = "steady", name = "稳健控资源", winBonus = 0.08 }
    for _, t in ipairs(P2Data.TEAM_TACTICS or {}) do
        if t.id == tacticId then tactic = t; break end
    end
    local winProb = math.min(0.90, 0.45 + ((p2.upgrades.pc or 1) - 1) * 0.11 + (ex.teamWins or 0) * 0.06 + (tactic.winBonus or 0.06) + ((p2.authority or 15) * 0.001))
    local rounds = {}
    local pWins, rWins = 0, 0
    for r = 1, 3 do
        local roll = rng and rng:Next() or 0.5
        local roundWin = roll < winProb
        if roundWin then pWins = pWins + 1 else rWins = rWins + 1 end
        local tpl = ROUND_LOGS[r] or ROUND_LOGS[1]
        rounds[#rounds + 1] = {
            round = r,
            win = roundWin,
            log = roundWin and tpl.win or tpl.lose,
            scoreText = string.format("%d : %d", pWins, rWins),
        }
    end
    local won = pWins > rWins
    local nextWins = won and ((ex.teamWins or 0) + 1) or (ex.teamWins or 0)
    local prize = won and (8500 + nextWins * 3000) or 600
    return {
        tacticName = tactic.name,
        winProb = winProb,
        rounds = rounds,
        won = won,
        finalScore = string.format("%d : %d", pWins, rWins),
        prize = prize,
        nextWins = nextWins,
    }
end

function Expansion.CommitTournamentResult(s, matchData)
    if not s or not s.p2 or not matchData then return false end
    local p2 = s.p2
    local ex = p2.expansion
    if matchData.committed then return true end
    matchData.committed = true
    if matchData.won then
        ex.teamWins = (ex.teamWins or 0) + 1
        p2.tournamentsWon = (p2.tournamentsWon or 0) + 1
        s.cash = (s.cash or 0) + (matchData.prize or 8500)
        p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.12)
        p2.authority = math.min(100, (p2.authority or 15) + 8)
        Audio.Play("wb_bigdrop")
        State.TriggerCashFx(matchData.prize or 8500, "夺冠奖金 +¥" .. (matchData.prize or 8500))
        State.Toast(string.format("城市联赛夺冠(%d/3)！奖金+¥%d", ex.teamWins, matchData.prize or 8500))
        State.AddLog(s, string.format("极速战队夺得城市赛第 %d 冠", ex.teamWins))
    else
        s.cash = (s.cash or 0) + (matchData.prize or 600)
        p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.03)
        Audio.Play("wb_alert")
        State.Toast("四强惜败，收获入围分红 +¥" .. (matchData.prize or 600))
    end
    State.Bump(s)
    return true
end

function Expansion.PlayTournament(s, rng)
    local p2 = s.p2
    local ex = p2.expansion
    if not ex.esportsTeam then
        State.Toast("需先在「扩张」组建极速电竞战队")
        return false
    end
    local winProb = math.min(0.88, 0.45 + (p2.upgrades.pc - 1) * 0.12 + (ex.teamWins or 0) * 0.08)
    if rng and rng:Next() < winProb then
        ex.teamWins = (ex.teamWins or 0) + 1
        p2.tournamentsWon = (p2.tournamentsWon or 0) + 1
        local prize = 8500 + ex.teamWins * 3000
        s.cash = s.cash + prize
        p2.reputation = math.min(5.0, p2.reputation + 0.12)
        Audio.Play("wb_bigdrop")
        State.Toast(string.format("城市联赛夺冠（%d/3）！奖金 +¥%d", ex.teamWins, prize))
        State.AddLog(s, string.format("极速战队夺得城市赛第 %d 冠", ex.teamWins))
    else
        p2.reputation = math.min(5.0, p2.reputation + 0.02)
        Audio.Play("wb_alert")
        State.Toast("城市赛惜败四强，积累了大赛经验！")
    end
    State.Bump(s)
    return true
end

function Expansion.CheckEnding(s)
    if s.ended or s.endlessMode or s.phase ~= 2 then return nil end
    local p2 = s.p2
    local ex = p2.expansion

    -- 1) 破产隐藏结局：现金跌破 -3000 或负债无法运转
    --    现金为负时先给 2 个营业日宽限期（欠费催缴），期间不判破产，让玩家有机会翻盘
    local inGrace = (p2.overdraftDays or 0) > 0 and (p2.overdraftDays or 0) < 2
    if s.cash < -2500 and not inGrace then
        return Chapters.ENDINGS.bankrupt
    end
    if (s.cash <= 5 and p2.cafeDay >= 4 and (s.pandian.debtLeft or 0) > 20000 and (p2.daily.lastReport and p2.daily.lastReport.netProfit < -600)) then
        return Chapters.ENDINGS.bankrupt
    end

    if s.chapter < 8 then return nil end

    -- 2) 连锁大老板：5家分店
    if (ex.branches or 1) >= 5 then
        return Chapters.ENDINGS.chain
    end
    -- 3) 电竞战队老板：3座城市赛冠军
    if (ex.teamWins or 0) >= 3 then
        return Chapters.ENDINGS.esports
    end
    -- 4) 全城口碑第一守店人：仅1家老店但口碑 >= 4.75★ 且经营满10天
    if (ex.branches or 1) == 1 and p2.reputation >= 4.75 and p2.cafeDay >= 10 then
        return Chapters.ENDINGS.keeper
    end
    return nil
end

function Expansion.TriggerEnding(s, ending, prefs)
    s.ended = true
    s.endingId = ending.id
    s.ngPlusUnlocked = true
    s.endingsUnlocked = s.endingsUnlocked or {}
    s.endingsUnlocked[ending.id] = true
    s.achievements.ending_any = true
    if prefs then
        prefs.ngPlusUnlocked = true
        prefs.endingsUnlocked = prefs.endingsUnlocked or {}
        prefs.endingsUnlocked[ending.id] = true
    end
    Audio.Play("wb_bigdrop")
    State.AddLog(s, "达成结局：" .. ending.title)
    State.Bump(s)
end

function Expansion.StartNewGamePlus(oldState, originId, prefs)
    local origin = Origins.Get(originId or "street")
    local meta = {
        ngPlusCount = ((oldState and oldState.ngPlusCount) or (prefs and prefs.ngPlusCount) or 0) + 1,
        ngPlusUnlocked = true,
        endingsUnlocked = (oldState and oldState.endingsUnlocked) or (prefs and prefs.endingsUnlocked) or {},
        seenUpdateNoteId = (oldState and oldState.seenUpdateNoteId) or (prefs and prefs.seenUpdateNoteId) or "",
        redeemedCodes = (oldState and oldState.redeemedCodes) or {},
    }
    if prefs then
        prefs.ngPlusCount = meta.ngPlusCount
        prefs.ngPlusUnlocked = true
    end
    return State.New(origin, meta)
end

return Expansion
