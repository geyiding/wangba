-- ============================================================================
-- Expansion: Ch8 分店/电竞酒店/战队扩张 + 4 大结局检测 + 二周目继承
-- ============================================================================
local State = require("core/State")
local P2Data = require("config/Phase2Data")
local Chapters = require("config/Chapters")
local Origins = require("config/Origins")
local Audio = require("core/AudioService")

local Expansion = {}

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

            if s.cash < item.cost then
                State.Toast("扩张资金不足 ¥" .. item.cost)
                return false
            end
            s.cash = s.cash - item.cost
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
            Audio.Play("wb_bigdrop")
            State.AddLog(s, "完成扩张：" .. item.name)
            State.Bump(s)
            return true
        end
    end
    return false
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
    if s.cash < -2500 or (s.cash <= 5 and p2.cafeDay >= 4 and (s.pandian.debtLeft or 0) > 20000 and (p2.daily.lastReport and p2.daily.lastReport.netProfit < -600)) then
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
