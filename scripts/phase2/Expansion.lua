-- ============================================================================
-- Expansion: Ch8 分店/电竞酒店/战队扩张 + 4 大结局检测 + 二周目继承
-- ============================================================================
local State = require("core/State")
local P2Data = require("config/Phase2Data")
local Chapters = require("config/Chapters")
local Origins = require("config/Origins")
local Audio = require("core/AudioService")
local GameAlgoService = require("core/GameAlgoService")
local EsportsClub = require("phase2/EsportsClub")

local Expansion = {}

Expansion.MAX_EMPIRE_BRANCHES = 99
Expansion.MAX_BRAND_LV = 50
Expansion.MAX_TRAIN_LV = 20
Expansion.MAX_VALUATION = 2000000000

local function ensurePrefsLb(prefs)
    if not prefs then return nil end
    if type(prefs.lbRecords) ~= "table" then prefs.lbRecords = {} end
    local r = prefs.lbRecords
    r.bestPhase2Day = math.max(0, math.floor(tonumber(r.bestPhase2Day) or 0))
    r.bestGraduatedDay = math.max(0, math.floor(tonumber(r.bestGraduatedDay) or 0))
    r.peakValuation = math.max(0, math.floor(tonumber(r.peakValuation) or 0))
    r.bestWeekKey = tostring(r.bestWeekKey or "")
    r.bestWeekVal = math.max(0, math.floor(tonumber(r.bestWeekVal) or 0))
    return r
end

function Expansion.CalcEmpireValuation(s)
    if not s then return 0 end
    if s.phase ~= 2 then
        local a = State.TotalAssets and State.TotalAssets(s) or State.GetCompanyCash(s)
        if s.p1 and s.p1.customRig then a = a + 2600 end
        if s.studio and s.studio.unlocked then
            a = a + (s.studio.seats or s.studio.pcs or 0) * 1500
        end
        return math.min(Expansion.MAX_VALUATION, math.max(0, math.floor(a + 0.5)))
    end

    local p2 = s.p2 or {}
    local ex = p2.expansion or {}
    local sharePct = math.max(0, math.min(100, math.floor((s.pandian and s.pandian.sharePct) or 100)))
    -- 股权市值使用网吧参考估值的每股价值（1%≈参考估值/100），不用老王折让后的成本价。
    local pxPerPct = (s.pandian and (s.pandian.marketPricePerShare or math.floor((s.pandian.askPrice or 1000000) / 100))) or 10000
    local base = math.max(0, State.GetCompanyCash(s) or 0) + sharePct * pxPerPct

    local hwInvest = 0
    for _, u in ipairs(P2Data.UPGRADES or {}) do
        local lv = (p2.upgrades and p2.upgrades[u.key]) or 1
        for k = 2, lv do
            hwInvest = hwInvest + (u.costs and u.costs[k] or 0)
        end
    end
    local zoneInvest = 0
    for _, z in ipairs(P2Data.ZONES or {}) do
        if p2.zones and p2.zones[z.key] then
            zoneInvest = zoneInvest + (z.cost or 0)
        end
    end
    base = base + hwInvest * 0.8 + zoneInvest * 0.8

    if p2.competitor and p2.competitor.acquired then base = base + 120000 end
    if ex.esportsHotel then base = base + 280000 end
    if ex.studioBranch then base = base + 160000 end
    if ex.esportsTeam then
        base = base + 180000 + EsportsClub.GetValuationBonus(s)
    end

    local extraBr = math.max(0, (ex.branches or 1) - 1)
    local coreBr = math.min(4, extraBr)
    local empireBr = math.max(0, extraBr - 4)
    base = base + coreBr * 220000 + empireBr * 300000

    base = base
        + math.min(3, ex.teamWins or 0) * 50000
        + (ex.superWins or 0) * 120000
        + (ex.bestSuperStreak or 0) * 80000

    local mul = 1.0 + math.max(0, (p2.reputation or 3.0) - 3.0) * 0.10 + (ex.brandLv or 0) * 0.05
    return math.min(Expansion.MAX_VALUATION, math.max(0, math.floor(base * mul + 0.5)))
end

function Expansion.GetEmpireTier(s)
    if not s or s.phase ~= 2 then
        return "P1", "网吧搬砖"
    end
    local ex = s.p2 and s.p2.expansion
    if not (ex and ex.empireUnlocked) then
        return "P2", "南城老板"
    end
    local val = Expansion.CalcEmpireValuation(s)
    if val >= 10000000 then
        return "LEGEND", "LEGEND·网吧传奇"
    elseif val >= 4000000 then
        return "SSS", "SSS·全国霸主"
    elseif val >= 1500000 then
        return "SS", "SS·省级巨头"
    else
        return "S", "S·区域连锁"
    end
end

function Expansion.IsGraduated(s)
    if not s or s.phase ~= 2 or not s.p2 or not s.p2.expansion then return false end
    local p2 = s.p2
    local ex = p2.expansion
    if ((s.pandian and s.pandian.sharePct) or 0) < 100 then return false end
    for _, u in ipairs(P2Data.UPGRADES or {}) do
        if ((p2.upgrades and p2.upgrades[u.key]) or 0) < (u.maxLv or 1) then
            return false
        end
    end
    for _, z in ipairs(P2Data.ZONES or {}) do
        if not (p2.zones and p2.zones[z.key]) then
            return false
        end
    end
    if not (p2.competitor and p2.competitor.acquired) then return false end
    if (ex.branches or 1) < 5 then return false end
    if not (ex.esportsHotel and ex.studioBranch and ex.esportsTeam) then return false end
    local club = ex.club
    local esportsOk = ((ex.teamWins or 0) >= 3) or (club and club.cupsWon and (club.cupsWon.national == true or club.cupsWon.worlds == true))
    if not esportsOk then return false end
    if (p2.reputation or 0) < 4.95 then return false end
    return true
end

function Expansion.SyncValuationRecord(s, prefs)
    if not s then return 0 end
    local val = Expansion.CalcEmpireValuation(s)
    s.records = s.records or { phase2Day = 0, graduatedDay = 0, peakValuation = 0, bestSuperStreak = 0 }
    if val > (s.records.peakValuation or 0) then
        s.records.peakValuation = val
    end
    local lbr = ensurePrefsLb(prefs)
    if lbr and val > (lbr.peakValuation or 0) then
        lbr.peakValuation = val
    end
    return val
end

function Expansion.CheckGraduation(s, prefs)
    if not s then return false end
    Expansion.SyncValuationRecord(s, prefs)
    if not Expansion.IsGraduated(s) then return false end
    local ex = s.p2.expansion
    ex.empireUnlocked = true
    s.records = s.records or { phase2Day = 0, graduatedDay = 0, peakValuation = 0, bestSuperStreak = 0 }
    if (s.records.graduatedDay or 0) <= 0 then
        local gDay = math.max(1, math.floor(tonumber(s.day) or 1))
        s.records.graduatedDay = gDay
        s.endlessMode = true
        local lbr = ensurePrefsLb(prefs)
        if lbr and (lbr.bestGraduatedDay == 0 or gDay < lbr.bestGraduatedDay) then
            lbr.bestGraduatedDay = gDay
        end
        Audio.Play("wb_bigdrop")
        State.AddLog(s, string.format("第 %d 天达成满毕业！解锁【商业帝国】无尽扩张与超级联赛", gDay))
        State.Toast("★ 满毕业达成！已解锁商业帝国与超级联赛！")
        State.Bump(s)
        return true
    end
    return false
end

function Expansion.GetItemCost(s, item)
    if not item then return 0 end
    local ex = s and s.p2 and s.p2.expansion
    if item.id == "branch" and ex and (ex.branches or 1) >= 5 then
        local step = (ex.branches or 5) - 4
        return math.floor(180000 * (1.28 ^ step) / 1000 + 0.5) * 1000
    end
    if item.id == "studio_b" and ex and (ex.studioDiscount or 0) > 0 then
        return math.floor(item.cost * (1 - math.min(0.4, ex.studioDiscount)) + 0.5)
    end
    return item.cost
end

function Expansion.GetBrandUpgradeCost(s)
    local ex = s and s.p2 and s.p2.expansion
    local lv = math.max(0, math.floor((ex and ex.brandLv) or 0))
    return math.floor(120000 * (1.35 ^ lv) / 1000 + 0.5) * 1000
end

function Expansion.GetTeamTrainCost(s)
    local ex = s and s.p2 and s.p2.expansion
    local lv = math.max(0, math.floor((ex and ex.teamTrainLv) or 0))
    return math.floor(45000 * (1.30 ^ lv) / 1000 + 0.5) * 1000
end

function Expansion.UpgradeBrand(s, prefs)
    if not s or s.phase ~= 2 or not s.p2 or not s.p2.expansion then return false end
    local p2 = s.p2
    local ex = p2.expansion
    if not ((ex.branches or 1) >= 5 or ex.empireUnlocked) then
        State.Toast("需开满5家分店或毕业解锁商业帝国后方可精装升级")
        return false
    end
    local lv = math.max(0, math.floor(ex.brandLv or 0))
    if lv >= Expansion.MAX_BRAND_LV then
        State.Toast("品牌超频精装已达最高 Lv." .. Expansion.MAX_BRAND_LV)
        return false
    end
    local cost = Expansion.GetBrandUpgradeCost(s)
    if State.GetCompanyCash(s) < cost then
        State.Toast("品牌精装资金不足 ¥" .. cost)
        return false
    end
    State.ChargeCompanyCash(s, cost)
    ex.brandLv = lv + 1
    ex.empireUnlocked = true
    p2.authority = math.min(100, (p2.authority or 15) + 2)
    Audio.Play("wb_upgrade")
    State.AddLog(s, string.format("品牌超频精装升至 Lv.%d（全店营收+%d%%）", ex.brandLv, ex.brandLv * 4))
    State.Toast(string.format("品牌超频 Lv.%d！全营收+%d%% · 估值乘数+5%%", ex.brandLv, ex.brandLv * 4))
    Expansion.SyncValuationRecord(s, prefs)
    State.Bump(s)
    return true
end

function Expansion.TrainTeam(s, prefs)
    if not s or s.phase ~= 2 or not s.p2 or not s.p2.expansion then return false end
    local ex = s.p2.expansion
    if not ex.esportsTeam or (ex.teamWins or 0) < 3 then
        State.Toast("需组建战队并夺得3座城市赛冠军后开启魔鬼集训")
        return false
    end
    local lv = math.max(0, math.floor(ex.teamTrainLv or 0))
    if lv >= Expansion.MAX_TRAIN_LV then
        State.Toast("战队赛前集训已达满级 Lv." .. Expansion.MAX_TRAIN_LV)
        return false
    end
    local cost = Expansion.GetTeamTrainCost(s)
    if State.GetCompanyCash(s) < cost then
        State.Toast("战队集训经费不足 ¥" .. cost)
        return false
    end
    State.ChargeCompanyCash(s, cost)
    ex.teamTrainLv = lv + 1
    Audio.Play("wb_upgrade")
    State.AddLog(s, string.format("战队赛前集训升至 Lv.%d（联赛胜率+%d%%）", ex.teamTrainLv, ex.teamTrainLv * 3))
    State.Toast(string.format("战队集训 Lv.%d！超级联赛胜率+%d%%", ex.teamTrainLv, ex.teamTrainLv * 3))
    Expansion.SyncValuationRecord(s, prefs)
    State.Bump(s)
    return true
end

function Expansion.Buy(s, expId, prefs)
    local p2 = s.p2
    local ex = p2.expansion
    for _, item in ipairs(P2Data.EXPANSIONS) do
        if item.id == expId then
            if item.id == "branch" and (ex.branches or 1) >= Expansion.MAX_EMPIRE_BRANCHES then
                State.Toast("连锁版图已达传奇上限 " .. Expansion.MAX_EMPIRE_BRANCHES .. " 家！")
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
            if State.GetCompanyCash(s) < cost then
                State.Toast("扩张资金不足 ¥" .. cost)
                return false
            end
            State.ChargeCompanyCash(s, cost)
            if item.id == "branch" then
                ex.branches = (ex.branches or 1) + 1
                if ex.branches >= 6 then
                    ex.empireUnlocked = true
                    State.Toast(string.format("跨城扩张成功！第 %d 家极速连锁旗舰开业！", ex.branches))
                else
                    State.Toast(string.format("恭喜！第 %d 家极速连锁分店开业！", ex.branches))
                end
            elseif item.id == "hotel" then
                ex.esportsHotel = true
                State.Toast("电竞主题酒店正式开门迎客！")
            elseif item.id == "studio_b" then
                ex.studioBranch = true
                State.Toast("合规代练基地并入网吧版图！")
            elseif item.id == "team" then
                EsportsClub.FormClub(s, prefs)
                State.Toast("职业电竞俱乐部成立！5名老伙计集结完毕！")
            end
            p2.reputation = math.min(5.0, p2.reputation + 0.10)
            p2.authority = math.min(100, (p2.authority or 15) + 5)
            Audio.Play("wb_bigdrop")
            State.AddLog(s, "完成扩张：" .. item.name .. (item.id == "branch" and ("（第" .. ex.branches .. "家）") or ""))
            Expansion.CheckGraduation(s, prefs)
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

function Expansion.CanPlayTournamentToday(s)
    local ex = s and s.p2 and s.p2.expansion
    if not ex then return false end
    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    return not (ex.club and ex.club.pendingMatch) and (ex.lastTourneyDay or 0) ~= curDay
end

function Expansion.GetTournamentTier(s)
    local ex = s and s.p2 and s.p2.expansion
    local wins = math.max(0, math.floor((ex and ex.teamWins) or 0))
    if wins < 3 then
        return { id = "city", name = "城市联赛", fee = 1500, enemyPenalty = 0, isSuper = false, basePrize = 8500, streakPrize = 3000 }
    elseif wins < 6 then
        return { id = "provincial", name = "省级冠军赛", fee = 5000, enemyPenalty = 0.06, isSuper = true, basePrize = 28000, streakPrize = 6000 }
    elseif wins < 10 then
        return { id = "national", name = "全国总决赛", fee = 12000, enemyPenalty = 0.12, isSuper = true, basePrize = 65000, streakPrize = 12000 }
    else
        return { id = "global", name = "国际大师赛", fee = 25000, enemyPenalty = 0.18, isSuper = true, basePrize = 140000, streakPrize = 25000 }
    end
end

function Expansion.EstimateTournamentWinProb(s, tacticId)
    local p2 = s and s.p2 or {}
    local ex = p2.expansion or {}
    local tier = Expansion.GetTournamentTier(s)
    local tactic = P2Data.TEAM_TACTICS and P2Data.TEAM_TACTICS[1] or { id = "steady", name = "稳健控资源", winBonus = 0.08 }
    for _, t in ipairs(P2Data.TEAM_TACTICS or {}) do
        if t.id == tacticId then tactic = t; break end
    end
    local raw = 0.45
        + (((p2.upgrades and p2.upgrades.pc) or 1) - 1) * 0.11
        + math.min(3, ex.teamWins or 0) * 0.06
        + (tactic.winBonus or 0.06)
        + ((p2.authority or 15) * 0.001)
        + (ex.teamTrainLv or 0) * 0.03
        - (tier.enemyPenalty or 0)
    return math.max(0.25, math.min(0.92, raw)), tactic, tier
end

function Expansion.PrepareTournamentMatch(s, tacticId, rng, skipCost)
    local p2 = s and s.p2
    local ex = p2 and p2.expansion
    if not ex or not ex.esportsTeam then
        State.Toast("需先在「扩张」组建极速电竞战队")
        return nil
    end
    local tier = Expansion.GetTournamentTier(s)
    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    if not Expansion.CanPlayTournamentToday(s) then
        State.Toast("今日已出战" .. tier.name .. "，明日再来！")
        return nil
    end
    if not skipCost then
        if State.GetCompanyCash(s) < tier.fee then
            State.Toast(string.format("出征%s经费不足 ¥%d", tier.name, tier.fee))
            return nil
        end
        State.ChargeCompanyCash(s, tier.fee)
    end
    ex.lastTourneyDay = curDay

    local winProb, tactic = Expansion.EstimateTournamentWinProb(s, tacticId)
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
    local prize
    if won then
        if tier.isSuper then
            local nextStreak = (ex.superStreak or 0) + 1
            prize = tier.basePrize + nextStreak * tier.streakPrize
        else
            prize = 8500 + nextWins * 3000
        end
    else
        prize = math.max(600, math.floor(tier.fee * 0.4))
    end
    return {
        tacticName = tactic.name,
        tierId = tier.id,
        tierName = tier.name,
        isSuper = tier.isSuper,
        winProb = winProb,
        rounds = rounds,
        won = won,
        finalScore = string.format("%d : %d", pWins, rWins),
        prize = prize,
        nextWins = nextWins,
    }
end

function Expansion.CommitTournamentResult(s, matchData, prefs)
    if not s or not s.p2 or not matchData then return false end
    local p2 = s.p2
    local ex = p2.expansion
    if matchData.committed then return true end
    matchData.committed = true
    local tierName = matchData.tierName or "城市联赛"
    if matchData.won then
        ex.teamWins = (ex.teamWins or 0) + 1
        p2.tournamentsWon = (p2.tournamentsWon or 0) + 1
        if matchData.isSuper then
            ex.superWins = (ex.superWins or 0) + 1
            ex.superStreak = (ex.superStreak or 0) + 1
            if ex.superStreak > (ex.bestSuperStreak or 0) then
                ex.bestSuperStreak = ex.superStreak
            end
            s.records = s.records or {}
            if ex.bestSuperStreak > (s.records.bestSuperStreak or 0) then
                s.records.bestSuperStreak = ex.bestSuperStreak
            end
        end
        State.AddCompanyExternalIncome(s, (matchData.prize or 8500), "战队奖金")
        p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.12)
        p2.authority = math.min(100, (p2.authority or 15) + 8)
        Audio.Play("wb_bigdrop")
        State.TriggerCashFx(matchData.prize or 8500, "夺冠奖金 +¥" .. (matchData.prize or 8500))
        if matchData.isSuper then
            State.Toast(string.format("%s夺冠(%d连胜)！奖金+¥%d", tierName, ex.superStreak or 1, matchData.prize or 0))
            State.AddLog(s, string.format("极速战队夺得%s冠军（%d连胜，+¥%d）", tierName, ex.superStreak or 1, matchData.prize or 0))
        else
            State.Toast(string.format("城市联赛夺冠(%d/3)！奖金+¥%d", ex.teamWins, matchData.prize or 8500))
            State.AddLog(s, string.format("极速战队夺得城市赛第 %d 冠", ex.teamWins))
        end
    else
        if matchData.isSuper then
            ex.superStreak = 0
        end
        State.AddCompanyExternalIncome(s, (matchData.prize or 600), "战队入围补贴")
        p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.03)
        Audio.Play("wb_alert")
        State.Toast("四强惜败，收获入围分红 +¥" .. (matchData.prize or 600))
    end
    Expansion.CheckGraduation(s, prefs)
    State.Bump(s)
    return true
end

function Expansion.PlayTournament(s, rng, prefs)
    local p2 = s.p2
    local ex = p2.expansion
    if not ex.esportsTeam then
        State.Toast("需先在「扩张」组建极速电竞战队")
        return false
    end
    local tier = Expansion.GetTournamentTier(s)
    if not Expansion.CanPlayTournamentToday(s) then
        State.Toast("今日已出战" .. tier.name .. "，明日再来！")
        return false
    end
    if State.GetCompanyCash(s) < tier.fee then
        State.Toast(string.format("出征%s经费不足 ¥%d", tier.name, tier.fee))
        return false
    end
    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    State.ChargeCompanyCash(s, tier.fee)
    ex.lastTourneyDay = curDay

    local winProb = Expansion.EstimateTournamentWinProb(s, "steady")
    if rng and rng:Next() < winProb then
        ex.teamWins = (ex.teamWins or 0) + 1
        p2.tournamentsWon = (p2.tournamentsWon or 0) + 1
        local prize
        if tier.isSuper then
            ex.superWins = (ex.superWins or 0) + 1
            ex.superStreak = (ex.superStreak or 0) + 1
            if ex.superStreak > (ex.bestSuperStreak or 0) then
                ex.bestSuperStreak = ex.superStreak
            end
            s.records = s.records or {}
            if ex.bestSuperStreak > (s.records.bestSuperStreak or 0) then
                s.records.bestSuperStreak = ex.bestSuperStreak
            end
            prize = tier.basePrize + ex.superStreak * tier.streakPrize
        else
            prize = 8500 + ex.teamWins * 3000
        end
        State.AddCompanyExternalIncome(s, prize, "战队奖金")
        p2.reputation = math.min(5.0, p2.reputation + 0.12)
        p2.authority = math.min(100, (p2.authority or 15) + 8)
        Audio.Play("wb_bigdrop")
        State.Toast(string.format("%s夺冠！奖金 +¥%d", tier.name, prize))
        State.AddLog(s, string.format("极速战队夺得%s冠军（+¥%d）", tier.name, prize))
    else
        if tier.isSuper then ex.superStreak = 0 end
        local consolation = math.max(600, math.floor(tier.fee * 0.4))
        State.AddCompanyExternalIncome(s, consolation, "战队入围补贴")
        p2.reputation = math.min(5.0, p2.reputation + 0.02)
        Audio.Play("wb_alert")
        State.Toast(tier.name .. "惜败四强，收获分红 +¥" .. consolation)
    end
    Expansion.CheckGraduation(s, prefs)
    State.Bump(s)
    return true
end

function Expansion.CheckEnding(s)
    if s.ended or s.endlessMode or s.phase ~= 2 then return nil end
    local p2 = s.p2
    local ex = p2.expansion

    -- 1) 破产隐藏结局：现金跌破 -3000 或负债无法运转
    --    现金为负时先给 2 个营业日宽限期（欠费催缴），期间不判破产，让玩家有机会翻盘
    local inGrace = (p2.overdraftDays or 0) < 2
    if State.GetCompanyCash(s) < -2500 and not inGrace then
        return Chapters.ENDINGS.bankrupt
    end
    if (State.GetCompanyCash(s) <= 5 and p2.cafeDay >= 4 and (s.pandian.debtLeft or 0) > 20000 and (p2.daily.lastReport and p2.daily.lastReport.netProfit < -600)) then
        return Chapters.ENDINGS.bankrupt
    end

    if s.chapter < 8 then return nil end

    -- 2) 连锁大老板：5家分店
    if (ex.branches or 1) >= 5 then
        return Chapters.ENDINGS.chain
    end
    -- 3) 电竞战队老板：夺得全国/全球冠军或累计3冠
    local club = ex.club
    if (ex.teamWins or 0) >= 3 or (club and club.cupsWon and (club.cupsWon.national or club.cupsWon.worlds)) then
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
    GameAlgoService.NewUserPoint(GameAlgoService.POINTS.FIRST_ENDING, { ending_id = tostring(ending.id or ending.title or "ending") })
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
