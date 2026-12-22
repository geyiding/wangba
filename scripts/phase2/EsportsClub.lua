-- ============================================================================
-- EsportsClub: 二阶段硬核职业电竞俱乐部核心系统（LOL 职业生态高代入版）
--   * 5 人双轨养成：一阶段老友「破境」直升传奇（留立绘/+100情怀/+4默契） vs 转会「挖星」（磨合-12默契）
--   * 每日限次养成：位置特训 Lv.0..5（每人每天限1次）、约训练赛（提默契耗状态）、理疗休整（回状态）
--   * 5 天轮换大版本 + 赛前 2 步真 BP（Ban位 3 选 1 + 三角克制体系）
--   * 多轮次 BO3 / BO5 淘汰赛制（严格先赢 2/3 局封盘，绝不打出 3:0 的 BO3！）
--   * 关键局主教练战术暂停二选一 + 5 人全位置高光时间轴 + 实时弹幕 + MVP/FMVP + 热搜舆情
--   * 冠军圣地反哺：客流 / 定价 / 每日赞助 / 帝国估值 / 明日极速早报头版 / 夺冠捧杯庆典
-- ============================================================================
local State = require("core/State")
local P2Data = require("config/Phase2Data")
local Audio = require("core/AudioService")
local Tactics = require("phase2/MatchTactics")

local EsportsClub = {}

local PLAYER_BY_ID = {}
local PLAYER_BY_ROLE_TIER = {}
local STARTER_BY_ROLE = {}
local LEAGUE_BY_ID = {}
local FAC_BY_ID = {}
local TACTIC_BY_ID = {}
local BAN_BY_ID = {}

for _, p in ipairs(P2Data.PRO_PLAYERS or {}) do
    PLAYER_BY_ID[p.id] = p
    PLAYER_BY_ROLE_TIER[p.role .. "_" .. tostring(p.tier)] = p
    if p.tier == 1 then
        STARTER_BY_ROLE[p.role] = p
    end
end
for idx, lg in ipairs(P2Data.PRO_LEAGUES or {}) do
    lg.idx = idx
    LEAGUE_BY_ID[lg.id] = lg
end
for _, fac in ipairs(P2Data.CLUB_FACILITIES or {}) do
    FAC_BY_ID[fac.id] = fac
end
for _, t in ipairs(P2Data.TEAM_TACTICS or {}) do
    TACTIC_BY_ID[t.id] = t
end
for _, b in ipairs(P2Data.PRO_BANS or {}) do
    BAN_BY_ID[b.id] = b
end

local ROLE_SHORT = { top = "上", jg = "野", mid = "中", adc = "AD", sup = "辅" }
local ROLE_NAME = { top = "上单", jg = "打野", mid = "中单", adc = "射手", sup = "辅助" }

local function clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

local function curDayOf(s)
    return math.max(1, math.floor(tonumber(s and s.day) or 1))
end

local function hasBondBonus(s, pCfg)
    if not s or not pCfg then return false end
    if pCfg.buddyKey and s.p1 and s.p1.buddies and s.p1.buddies[pCfg.buddyKey] then
        return (s.p1.buddies[pCfg.buddyKey].trust or 0) >= 50
    end
    if pCfg.npcKey and s.npcs and s.npcs[pCfg.npcKey] then
        return (s.npcs[pCfg.npcKey].trust or 0) >= 50
    end
    return false
end

function EsportsClub.GetPlayerCfg(id)
    return PLAYER_BY_ID[id]
end

function EsportsClub.GetLeagueById(id)
    return LEAGUE_BY_ID[id]
end

function EsportsClub.GetFacilityCfg(id)
    return FAC_BY_ID[id]
end

function EsportsClub.GetTacticCfg(id)
    return TACTIC_BY_ID[id] or (P2Data.TEAM_TACTICS and P2Data.TEAM_TACTICS[1])
end

function EsportsClub.GetBanCfg(id)
    return BAN_BY_ID[id] or (P2Data.PRO_BANS and P2Data.PRO_BANS[1])
end

function EsportsClub.GetCurrentPatch(s)
    local patches = P2Data.PRO_PATCHES or {}
    if #patches == 0 then
        return { id = "v146_steady", ver = "v14.6", name = "运营控龙版", favorTactic = "steady", tip = "控龙体系胜率+6%" }
    end
    local idx = (math.floor((curDayOf(s) - 1) / 5) % #patches) + 1
    return patches[idx]
end

function EsportsClub.GetFormBand(form)
    local f = clamp(math.floor(tonumber(form) or 80), 0, 100)
    if f >= 85 then
        return { label = "巅峰火热", mul = 1.08, colorKey = "gold" }
    elseif f >= 60 then
        return { label = "状态良好", mul = 1.00, colorKey = "green" }
    elseif f >= 35 then
        return { label = "略显疲惫", mul = 0.90, colorKey = "amber" }
    else
        return { label = "手伤预警", mul = 0.78, colorKey = "red" }
    end
end

function EsportsClub.GetSynergyMul(syn)
    local v = clamp(tonumber(syn) or 55, 0, 100)
    return 0.84 + (v / 100) * 0.34
end

function EsportsClub.Ensure(s)
    if not s or not s.p2 then return nil end
    local p2 = s.p2
    p2.expansion = p2.expansion or {}
    local ex = p2.expansion
    if type(ex.club) ~= "table" then
        ex.club = {
            formed = (ex.esportsTeam == true),
            roster = { top = "", jg = "", mid = "", adc = "", sup = "" },
            rosterTier = { top = 1, jg = 1, mid = 1, adc = 1, sup = 1 },
            roleTrain = { top = 0, jg = 0, mid = 0, adc = 0, sup = 0 },
            roleTrainDay = { top = 0, jg = 0, mid = 0, adc = 0, sup = 0 },
            recruitMode = "buddy",
            synergy = 55,
            form = 82,
            scrimDay = 0,
            rehabDay = 0,
            leagueProgress = { netcafe = 1, city = 1, provincial = 1, national = 1, worlds = 1 },
            facilities = { training = 0, coach = 0, analyst = 0, recovery = 0 },
            cupsWon = {},
            nationalTitles = 0,
            worldTitles = 0,
            totalWins = 0,
            totalSeries = 0,
            fans = 0,
            lastHeadline = nil,
        }
    end
    local club = ex.club
    if ex.esportsTeam then club.formed = true end
    club.roster = club.roster or {}
    club.rosterTier = club.rosterTier or {}
    club.roleTrain = club.roleTrain or {}
    club.roleTrainDay = club.roleTrainDay or {}
    if club.recruitMode ~= "buddy" and club.recruitMode ~= "star" then club.recruitMode = "buddy" end
    club.synergy = clamp(math.floor(tonumber(club.synergy) or 55), 0, 100)
    club.form = clamp(math.floor(tonumber(club.form) or 82), 0, 100)
    club.scrimDay = math.max(0, math.floor(tonumber(club.scrimDay) or 0))
    club.rehabDay = math.max(0, math.floor(tonumber(club.rehabDay) or 0))
    club.leagueProgress = club.leagueProgress or {}
    club.facilities = club.facilities or {}
    club.cupsWon = club.cupsWon or {}
    club.nationalTitles = math.max(0, math.floor(tonumber(club.nationalTitles) or 0))
    club.worldTitles = math.max(0, math.floor(tonumber(club.worldTitles) or 0))
    club.totalWins = math.max(0, math.floor(tonumber(club.totalWins) or 0))
    club.totalSeries = math.max(0, math.floor(tonumber(club.totalSeries) or 0))
    club.fans = math.max(0, math.floor(tonumber(club.fans) or 0))

    for _, fac in ipairs(P2Data.CLUB_FACILITIES or {}) do
        club.facilities[fac.id] = clamp(math.floor(tonumber(club.facilities[fac.id]) or 0), 0, fac.maxLv or 5)
    end
    for _, lg in ipairs(P2Data.PRO_LEAGUES or {}) do
        local stCnt = (lg.stages and #lg.stages) or 1
        club.leagueProgress[lg.id] = clamp(math.floor(tonumber(club.leagueProgress[lg.id]) or 1), 1, stCnt)
    end
    for _, r in ipairs(P2Data.PRO_ROLES or {}) do
        club.roleTrain[r.id] = clamp(math.floor(tonumber(club.roleTrain[r.id]) or 0), 0, 5)
        club.roleTrainDay[r.id] = math.max(0, math.floor(tonumber(club.roleTrainDay[r.id]) or 0))
        local curId = club.roster[r.id]
        local pCfg = curId and PLAYER_BY_ID[curId]
        if club.formed and not pCfg then
            pCfg = STARTER_BY_ROLE[r.id]
            if pCfg then club.roster[r.id] = pCfg.id end
        end
        local minTier = (pCfg and pCfg.tier) or 1
        club.rosterTier[r.id] = clamp(math.floor(tonumber(club.rosterTier[r.id]) or minTier), minTier, 4)
    end

    if club.formed then
        local legacyWins = math.floor(tonumber(ex.teamWins) or 0)
        if legacyWins >= 1 and not club.cupsWon.netcafe then club.cupsWon.netcafe = true end
        if legacyWins >= 3 and not club.cupsWon.city then club.cupsWon.city = true end
    end
    return club
end

function EsportsClub.FormClub(s, prefs)
    if not s or not s.p2 then return false end
    local ex = s.p2.expansion
    ex.esportsTeam = true
    local club = EsportsClub.Ensure(s)
    if club then
        club.formed = true
        club.synergy = math.max(club.synergy or 0, 60)
        club.form = math.max(club.form or 0, 85)
        for _, r in ipairs(P2Data.PRO_ROLES or {}) do
            local st = STARTER_BY_ROLE[r.id]
            if st then
                club.roster[r.id] = st.id
                club.rosterTier[r.id] = 1
            end
        end
    end
    return true
end

function EsportsClub.GetRoleInfo(s, roleId)
    local club = EsportsClub.Ensure(s)
    local rCfg = { id = roleId, name = ROLE_NAME[roleId] or roleId, short = ROLE_SHORT[roleId] or roleId }
    for _, r in ipairs(P2Data.PRO_ROLES or {}) do
        if r.id == roleId then rCfg = r; break end
    end
    local pId = (club and club.roster and club.roster[roleId]) or ""
    local pCfg = PLAYER_BY_ID[pId] or STARTER_BY_ROLE[roleId]
    local curTier = (club and club.rosterTier and club.rosterTier[roleId]) or (pCfg and pCfg.tier) or 1
    local isBuddy = (pCfg ~= nil and pCfg.tier == 1)
    local refTierCfg = PLAYER_BY_ROLE_TIER[roleId .. "_" .. tostring(curTier)] or pCfg
    local basePower = (isBuddy and refTierCfg and refTierCfg.power) or (pCfg and pCfg.power) or 350
    local wage = (isBuddy and refTierCfg and refTierCfg.wage) or (pCfg and pCfg.wage) or 220
    if isBuddy and curTier > 1 then
        wage = math.floor(wage * 0.85) -- 老友破境留队享有情怀薪资折扣
    end
    local trainLv = (club and club.roleTrain and club.roleTrain[roleId]) or 0
    local trainMul = 1.0 + trainLv * 0.12
    local bond = 0
    if isBuddy then
        bond = hasBondBonus(s, pCfg) and 100 or 45
    end
    local trainedPower = math.floor(basePower * trainMul + 0.5)
    local effectivePower = trainedPower + bond
    local buddyTitles = P2Data.PRO_BUDDY_TITLES or { "青训", "新星", "全明星", "传奇" }
    local tierNames = P2Data.PRO_TIER_NAMES or { "网吧青训", "城市主力", "顶级明星", "世界传奇" }
    local displayName = (pCfg and pCfg.name) or "青训"
    local displayTier = isBuddy and (buddyTitles[curTier] or "青训") or (tierNames[curTier] or "主力")
    return {
        role = rCfg,
        player = pCfg,
        isBuddy = isBuddy,
        tier = curTier,
        trainLv = trainLv,
        basePower = basePower,
        trainedPower = trainedPower,
        bondBonus = bond,
        effectivePower = effectivePower,
        wage = wage,
        displayName = displayName,
        displayTier = displayTier,
        trait = (pCfg and pCfg.trait) or "全能选手",
        icon = (pCfg and pCfg.icon) or "portraits/buddy_ajie.png",
        trainedToday = (club and club.roleTrainDay and club.roleTrainDay[roleId]) == curDayOf(s),
    }
end

function EsportsClub.GetRosterList(s)
    local out = {}
    for _, r in ipairs(P2Data.PRO_ROLES or {}) do
        out[#out + 1] = EsportsClub.GetRoleInfo(s, r.id)
    end
    return out
end

function EsportsClub.GetAvgTier(s)
    local club = EsportsClub.Ensure(s)
    if not club then return 1 end
    local sum = 0
    for _, r in ipairs(P2Data.PRO_ROLES or {}) do
        sum = sum + (club.rosterTier[r.id] or 1)
    end
    return sum / 5
end

function EsportsClub.GetNextUpgradeForRole(s, roleId)
    local info = EsportsClub.GetRoleInfo(s, roleId)
    if not info or info.tier >= 4 then return nil, info end
    local nextTier = info.tier + 1
    local club = EsportsClub.Ensure(s)
    local starCfg = PLAYER_BY_ROLE_TIER[roleId .. "_" .. tostring(nextTier)]
    if not starCfg then return nil, info end
    local useBuddy = (info.isBuddy and club and club.recruitMode == "buddy")
    if useBuddy then
        local upgCosts = P2Data.PRO_TIER_UPGRADE_COSTS or {}
        return {
            id = info.player.id,
            role = roleId,
            tier = nextTier,
            name = info.displayName .. "·" .. ((P2Data.PRO_BUDDY_TITLES or {})[nextTier] or "破境"),
            cost = upgCosts[nextTier] or starCfg.cost,
            power = starCfg.power,
            isAwaken = true,
        }, info
    end
    return {
        id = starCfg.id,
        role = roleId,
        tier = nextTier,
        name = starCfg.name,
        cost = starCfg.cost,
        power = starCfg.power,
        isAwaken = false,
    }, info
end

function EsportsClub.GetTeamPower(s)
    if not s or not s.p2 then return 0, 0, 1.0, 1.0 end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then return 0, 0, 1.0, 1.0 end
    local p2 = s.p2
    local ex = p2.expansion or {}
    local raw = 0
    for _, r in ipairs(P2Data.PRO_ROLES or {}) do
        local info = EsportsClub.GetRoleInfo(s, r.id)
        raw = raw + (info.effectivePower or 0)
    end
    for _, fac in ipairs(P2Data.CLUB_FACILITIES or {}) do
        local lv = club.facilities[fac.id] or 0
        if lv > 0 and fac.powers and fac.powers[lv] then
            raw = raw + fac.powers[lv]
        end
    end
    local pcLv = math.max(1, (p2.upgrades and p2.upgrades.pc) or 1)
    raw = raw + (pcLv - 1) * 140
    raw = raw + math.floor(tonumber(ex.teamTrainLv) or 0) * 200
    raw = raw + math.floor(tonumber(p2.authority) or 15) * 6

    local synMul = EsportsClub.GetSynergyMul(club.synergy)
    local formMul = EsportsClub.GetFormBand(club.form).mul
    local effective = math.floor(raw * synMul * formMul + 0.5)
    return effective, math.floor(raw), synMul, formMul
end

function EsportsClub.GetDailyWage(s)
    if not s or not s.p2 then return 0 end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then return 0 end
    local w = 0
    for _, r in ipairs(P2Data.PRO_ROLES or {}) do
        local info = EsportsClub.GetRoleInfo(s, r.id)
        w = w + (info.wage or 220)
    end
    return w
end

function EsportsClub.GetCurrentStage(s, leagueId)
    local lg = LEAGUE_BY_ID[leagueId] or EsportsClub.GetNextLeague(s)
    if not lg then return nil, 1, 1 end
    local stages = lg.stages or {}
    if #stages == 0 then
        return { name = "决赛", rival = lg.rival, bo = 3, recPower = lg.recPower, style = "steady", aceRole = "mid", stagePrize = lg.prize }, 1, 1
    end
    local club = EsportsClub.Ensure(s)
    local idx = clamp((club and club.leagueProgress and club.leagueProgress[lg.id]) or 1, 1, #stages)
    return stages[idx], idx, #stages
end

function EsportsClub.GetCupCount(s)
    local club = EsportsClub.Ensure(s)
    if not club then return 0 end
    local cnt = 0
    for _, lg in ipairs(P2Data.PRO_LEAGUES or {}) do
        if club.cupsWon[lg.id] then cnt = cnt + 1 end
    end
    return cnt
end

function EsportsClub.GetHighestCup(s)
    local club = EsportsClub.Ensure(s)
    if not club then return nil end
    local best = nil
    for _, lg in ipairs(P2Data.PRO_LEAGUES or {}) do
        if club.cupsWon[lg.id] then best = lg end
    end
    return best
end

function EsportsClub.GetCafeHalo(s)
    local best = EsportsClub.GetHighestCup(s)
    local club = EsportsClub.Ensure(s)
    if not best then
        return {
            trafficMul = 1.0,
            priceMul = 1.0,
            sponsorDaily = 0,
            bestTitle = "尚未夺冠",
            cupCount = 0,
            hasNational = false,
            hasWorlds = false,
        }
    end
    return {
        trafficMul = best.trafficMul or 1.0,
        priceMul = best.priceMul or 1.0,
        sponsorDaily = best.sponsorDaily or 0,
        bestTitle = best.trophyTitle or (best.name .. "冠军"),
        cupCount = EsportsClub.GetCupCount(s),
        hasNational = (club and club.cupsWon and club.cupsWon.national == true) or false,
        hasWorlds = (club and club.cupsWon and club.cupsWon.worlds == true) or false,
    }
end

function EsportsClub.GetValuationBonus(s)
    if not s or not s.p2 then return 0 end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then return 0 end
    local bonus = 0
    for _, r in ipairs(P2Data.PRO_ROLES or {}) do
        local info = EsportsClub.GetRoleInfo(s, r.id)
        local t = info.tier or 1
        local upgCosts = P2Data.PRO_TIER_UPGRADE_COSTS or {}
        for k = 2, t do
            bonus = bonus + math.floor((upgCosts[k] or 70000) * 0.85)
        end
        for k = 1, (info.trainLv or 0) do
            bonus = bonus + math.floor(((P2Data.PRO_TRAIN_COSTS or {})[k] or 15000) * 0.75)
        end
    end
    for _, fac in ipairs(P2Data.CLUB_FACILITIES or {}) do
        local lv = club.facilities[fac.id] or 0
        for k = 1, lv do
            bonus = bonus + math.floor((fac.costs[k] or 0) * 0.85)
        end
    end
    for _, lg in ipairs(P2Data.PRO_LEAGUES or {}) do
        if club.cupsWon[lg.id] then
            bonus = bonus + (lg.valBonus or 0)
        end
    end
    bonus = bonus + math.max(0, (club.nationalTitles or 0) - 1) * 800000
    bonus = bonus + math.max(0, (club.worldTitles or 0) - 1) * 1800000
    return bonus
end

function EsportsClub.IsLeagueUnlocked(s, idx)
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then return false end
    if idx <= 1 then return true end
    local prev = (P2Data.PRO_LEAGUES or {})[idx - 1]
    return prev ~= nil and (club.cupsWon[prev.id] == true)
end

function EsportsClub.GetNextLeague(s)
    local club = EsportsClub.Ensure(s)
    local leagues = P2Data.PRO_LEAGUES or {}
    for _, lg in ipairs(leagues) do
        if not (club and club.cupsWon[lg.id]) then
            return lg
        end
    end
    return leagues[#leagues]
end

function EsportsClub.CanPlayToday(s)
    local ex = s and s.p2 and s.p2.expansion
    if not ex then return false end
    return not (ex.club and ex.club.pendingMatch) and (ex.lastTourneyDay or 0) ~= curDayOf(s)
end

function EsportsClub.GetTrainCost(s, roleId)
    local info = EsportsClub.GetRoleInfo(s, roleId)
    if not info or info.trainLv >= 5 then return 0 end
    local costs = P2Data.PRO_TRAIN_COSTS or {}
    return math.floor(costs[info.trainLv + 1] or 20000)
end

function EsportsClub.CanTrainRoleToday(s, roleId)
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then return false end
    local info = EsportsClub.GetRoleInfo(s, roleId)
    if info.trainLv >= 5 then return false end
    return (club.roleTrainDay[roleId] or 0) ~= curDayOf(s)
end

function EsportsClub.TrainRole(s, roleId, prefs)
    if not s or s.phase ~= 2 or not s.p2 then return false end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then
        State.Toast("需先组建职业电竞俱乐部")
        return false
    end
    local info = EsportsClub.GetRoleInfo(s, roleId)
    if info.trainLv >= 5 then
        State.Toast(info.displayName .. "个人特训已达满级")
        return false
    end
    if not EsportsClub.CanTrainRoleToday(s, roleId) then
        State.Toast(info.displayName .. "今日已特训过，明日再练")
        return false
    end
    local cost = EsportsClub.GetTrainCost(s, roleId)
    if State.GetCompanyCash(s) < cost then
        State.Toast(string.format("特训经费不足，需 ¥%d", cost))
        return false
    end
    State.ChargeCompanyCash(s, cost)
    club.roleTrain[roleId] = info.trainLv + 1
    club.roleTrainDay[roleId] = curDayOf(s)
    club.synergy = clamp((club.synergy or 55) + 2, 0, 100)
    club.form = clamp((club.form or 82) - 4, 0, 100)
    local okEx, Expansion = pcall(require, "phase2/Expansion")
    if okEx and Expansion and Expansion.SyncValuationRecord then
        Expansion.SyncValuationRecord(s, prefs)
    end
    Audio.Play("wb_upgrade")
    local effNow = EsportsClub.GetTeamPower(s)
    State.Toast(string.format("%s特训升至Lv.%d！默契+2 全队战力 %d", info.displayName, info.trainLv + 1, effNow))
    State.AddLog(s, string.format("俱乐部特训：%s Lv.%d（-¥%d）", info.displayName, info.trainLv + 1, cost))
    State.Bump(s)
    return true
end

function EsportsClub.SetRecruitMode(s, mode)
    local club = EsportsClub.Ensure(s)
    if not club then return end
    club.recruitMode = (mode == "star") and "star" or "buddy"
    State.Bump(s)
end

function EsportsClub.UpgradeRoleTier(s, roleId, prefs)
    if not s or s.phase ~= 2 or not s.p2 then return false end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then
        State.Toast("需先组建职业电竞俱乐部")
        return false
    end
    local nextOpt, info = EsportsClub.GetNextUpgradeForRole(s, roleId)
    if not nextOpt then
        State.Toast("该位置已达世界传奇！")
        return false
    end
    local cost = math.floor(nextOpt.cost or 0)
    if State.GetCompanyCash(s) < cost then
        State.Toast(string.format("资金不足，需 ¥%d", cost))
        return false
    end
    State.ChargeCompanyCash(s, cost)
    club.rosterTier[roleId] = nextOpt.tier
    if nextOpt.isAwaken then
        club.synergy = clamp((club.synergy or 55) + 4, 0, 100)
        State.Toast(string.format("老友破境！【%s】升格，默契+4！", nextOpt.name))
        State.AddLog(s, string.format("老友破境：%s（-¥%d）", nextOpt.name, cost))
    else
        club.roster[roleId] = nextOpt.id
        club.synergy = clamp((club.synergy or 55) - 12, 20, 100)
        State.Toast(string.format("重金签下【%s】！需磨合（默契-12）", nextOpt.name))
        State.AddLog(s, string.format("转会签约：%s（-¥%d，默契-12）", nextOpt.name, cost))
    end
    s.p2.authority = math.min(100, (s.p2.authority or 15) + 4)
    s.p2.reputation = math.min(5.0, (s.p2.reputation or 3.0) + 0.04)
    local okEx, Expansion = pcall(require, "phase2/Expansion")
    if okEx and Expansion and Expansion.SyncValuationRecord then
        Expansion.SyncValuationRecord(s, prefs)
    end
    Audio.Play("wb_upgrade")
    State.Bump(s)
    return true, nextOpt
end

-- 兼容旧调用名
EsportsClub.SignPlayer = EsportsClub.UpgradeRoleTier

function EsportsClub.GetScrimCost(s)
    return math.floor((5000 + math.floor(EsportsClub.GetAvgTier(s) + 0.5) * 4000))
end

function EsportsClub.CanScrimToday(s)
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then return false end
    return (club.scrimDay or 0) ~= curDayOf(s)
end

function EsportsClub.RunScrim(s, prefs)
    if not s or s.phase ~= 2 or not s.p2 then return false end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then
        State.Toast("需先组建职业电竞俱乐部")
        return false
    end
    if not EsportsClub.CanScrimToday(s) then
        State.Toast("今日已约过训练赛，明日再来")
        return false
    end
    local cost = EsportsClub.GetScrimCost(s)
    if State.GetCompanyCash(s) < cost then
        State.Toast(string.format("训练赛经费不足，需 ¥%d", cost))
        return false
    end
    State.ChargeCompanyCash(s, cost)
    club.scrimDay = curDayOf(s)
    local trLv = club.facilities.training or 0
    local recLv = club.facilities.recovery or 0
    local synGain = 9 + trLv
    local formLoss = math.max(4, 10 - recLv)
    club.synergy = clamp((club.synergy or 55) + synGain, 0, 100)
    club.form = clamp((club.form or 82) - formLoss, 0, 100)
    Audio.Play("wb_click")
    State.Toast(string.format("训练赛复盘完毕！默契+%d 状态-%d", synGain, formLoss))
    State.AddLog(s, string.format("约训练赛：全队默契+%d，状态-%d（-¥%d）", synGain, formLoss, cost))
    State.Bump(s)
    return true
end

function EsportsClub.GetRehabCost(s)
    return math.floor((3000 + math.floor(EsportsClub.GetAvgTier(s) + 0.5) * 2000))
end

function EsportsClub.CanRehabToday(s)
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then return false end
    return (club.rehabDay or 0) ~= curDayOf(s)
end

function EsportsClub.RunRehab(s, prefs)
    if not s or s.phase ~= 2 or not s.p2 then return false end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then
        State.Toast("需先组建职业电竞俱乐部")
        return false
    end
    if not EsportsClub.CanRehabToday(s) then
        State.Toast("今日已安排过理疗休整")
        return false
    end
    local cost = EsportsClub.GetRehabCost(s)
    if State.GetCompanyCash(s) < cost then
        State.Toast(string.format("理疗经费不足，需 ¥%d", cost))
        return false
    end
    State.ChargeCompanyCash(s, cost)
    club.rehabDay = curDayOf(s)
    local recLv = club.facilities.recovery or 0
    local formGain = 26 + recLv * 5
    club.form = clamp((club.form or 82) + formGain, 0, 100)
    club.synergy = clamp((club.synergy or 55) + 2, 0, 100)
    Audio.Play("wb_eat")
    State.Toast(string.format("护腕理疗完成！状态+%d 默契+2", formGain))
    State.AddLog(s, string.format("理疗休整：全队状态+%d（-¥%d）", formGain, cost))
    State.Bump(s)
    return true
end

function EsportsClub.OnDayPassed(s)
    if not s or not s.p2 then return end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then return end
    local recLv = club.facilities.recovery or 0
    club.form = clamp((club.form or 82) + 12 + recLv * 4, 0, 100)
    if (club.synergy or 55) < 60 then
        club.synergy = clamp((club.synergy or 55) + 1, 0, 100)
    end
end

function EsportsClub.UpgradeFacility(s, facId, prefs)
    if not s or s.phase ~= 2 or not s.p2 then return false end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then
        State.Toast("需先组建职业电竞俱乐部")
        return false
    end
    local fac = FAC_BY_ID[facId]
    if not fac then return false end
    local curLv = club.facilities[facId] or 0
    if curLv >= (fac.maxLv or 5) then
        State.Toast(fac.name .. "已达满级")
        return false
    end
    local cost = math.floor(fac.costs[curLv + 1] or 0)
    if State.GetCompanyCash(s) < cost then
        State.Toast(string.format("设施升级资金不足，需 ¥%d", cost))
        return false
    end
    State.ChargeCompanyCash(s, cost)
    club.facilities[facId] = curLv + 1
    s.p2.authority = math.min(100, (s.p2.authority or 15) + 3)
    local okEx, Expansion = pcall(require, "phase2/Expansion")
    if okEx and Expansion and Expansion.SyncValuationRecord then
        Expansion.SyncValuationRecord(s, prefs)
    end
    Audio.Play("wb_upgrade")
    local effNow = EsportsClub.GetTeamPower(s)
    State.Toast(string.format("%s升至 Lv.%d！全队战力 %d", fac.name, curLv + 1, effNow))
    State.AddLog(s, string.format("基地升级：%s Lv.%d（-¥%d）", fac.name, curLv + 1, cost))
    State.Bump(s)
    return true
end

function EsportsClub.EstimateWinProb(s, leagueId, tacticId, banId)
    local lg = LEAGUE_BY_ID[leagueId] or EsportsClub.GetNextLeague(s)
    if not lg then return 0.5, nil end
    local club = EsportsClub.Ensure(s)
    local stageCfg, stageIdx, totalStages = EsportsClub.GetCurrentStage(s, lg.id)
    local patch = EsportsClub.GetCurrentPatch(s)
    local teamPower = EsportsClub.GetTeamPower(s)
    local recPower = math.max(1, (stageCfg and stageCfg.recPower) or lg.recPower or 1850)
    local ratio = teamPower / recPower

    local tac = EsportsClub.GetTacticCfg(tacticId)
    local ban = EsportsClub.GetBanCfg(banId)
    local enemyStyle = (stageCfg and stageCfg.style) or "steady"

    local tacRel, tacDelta = "even", 0
    if tac.beats == enemyStyle then
        tacRel, tacDelta = "counter", 0.09
    elseif tac.losesTo == enemyStyle then
        tacRel, tacDelta = "countered", -0.07
    end

    local patchMatch = (tac.id == patch.favorTactic)
    local patchDelta = patchMatch and 0.06 or 0
    local enemyPatchBonus = (enemyStyle == patch.favorTactic and ban.id ~= "ban_meta") and -0.04 or 0
    local ace = (stageCfg and stageCfg.aceRole) or "mid"
    local banDelta, banNote = Tactics.Scout(ace, EsportsClub.GetRoleInfo(s, ace).effectivePower,
        recPower, ban, enemyStyle == patch.favorTactic)

    local coachLv = (club and club.facilities and club.facilities.coach) or 0
    local anaLv = (club and club.facilities and club.facilities.analyst) or 0
    local raw = 0.50 + (ratio - 1.0) * 0.85 + tacDelta + patchDelta + enemyPatchBonus + banDelta + coachLv * 0.02 + anaLv * 0.015
    local prob = clamp(raw, 0.14, 0.88)

    return prob, {
        lg = lg,
        stageCfg = stageCfg,
        stageIdx = stageIdx,
        totalStages = totalStages,
        patch = patch,
        tac = tac,
        ban = ban,
        tacRel = tacRel,
        tacDelta = tacDelta,
        patchMatch = patchMatch,
        patchDelta = patchDelta,
        enemyPatchBonus = enemyPatchBonus,
        banDelta = banDelta,
        banNote = banNote,
        aceRole = ace,
        teamPower = teamPower,
        recPower = recPower,
    }
end

function EsportsClub.GetPrizeAmount(s, lg)
    local club = EsportsClub.Ensure(s)
    local recLv = (club and club.facilities and club.facilities.recovery) or 0
    return math.floor((lg.prize or 15000) * (1.0 + recLv * 0.08) + 0.5)
end

function EsportsClub.GetStagePrize(s, lg, stageCfg)
    local club = EsportsClub.Ensure(s)
    local recLv = (club and club.facilities and club.facilities.recovery) or 0
    local base = (stageCfg and stageCfg.stagePrize) or (lg and lg.prize) or 15000
    return math.floor(base * (1.0 + recLv * 0.08) + 0.5)
end

function EsportsClub.GetStageFee(lg, stageIdx)
    local base = math.floor((lg and lg.fee) or 3000)
    if (stageIdx or 1) <= 1 then return base end
    return math.floor(base * 0.4 + 0.5)
end

-- 仅供赛后预览，不并入赛事奖金。惜败补贴最多覆盖净报名损失的八成；
-- 晋级/夺冠红包按本轮实际奖金放大，确保看广告领赞助明显高于常规赛果奖金。
function EsportsClub.GetSponsorPreview(md)
    if not md or md.committed or md.awaitingCoachCall or not md.mvp or (md.pWins or 0) < 1 then return end
    local lg = LEAGUE_BY_ID[md.leagueId]
    if not lg or not lg.stages[md.stageIdx] then return end
    local daily = lg.sponsorDaily
    if not md.won then
        local amount = math.min(daily, math.floor((md.feePaid - md.prize) * 0.8))
        if amount > 0 then return amount, "拼搏红包" end
        return
    end
    local stageCfg = lg.stages[md.stageIdx]
    local basePrize = math.floor(tonumber(md.prize) or 0)
    if basePrize <= 0 then basePrize = math.floor(tonumber(stageCfg.stagePrize) or 0) end
    if md.isFinal then
        return math.floor(basePrize * 1.5 + 0.5), "夺冠红包"
    end
    return math.floor(basePrize * 2.5 + 0.5), "晋级红包"
end

-- 看广告领取赛后赞助红包：每场仅一次，收入只进网吧公司公账。
function EsportsClub.ClaimSponsor(s, matchData)
    if not s or not s.p2 or not matchData then return false, 0 end
    if matchData.sponsorClaimed then return false, 0 end
    local club = EsportsClub.Ensure(s)
    if not club or club.pendingMatch ~= matchData or matchData.committed then return false, 0 end
    local amount, title = EsportsClub.GetSponsorPreview(matchData)
    if not amount or amount <= 0 then return false, 0 end
    matchData.sponsorClaimed = true
    matchData.sponsorAmount = amount
    matchData.sponsorTitle = title
    State.AddCompanyExternalIncome(s, amount, title)
    State.TriggerCashFx(amount, string.format("%s +¥%d", title, amount), "company")
    State.Toast(string.format("赞助商%s到账：公司公账 +¥%d（营业外）", title, amount))
    State.AddLog(s, string.format("职业联赛赛后赞助商%s：公司公账 +¥%d", title, amount))
    State.Bump(s)
    return true, amount, title
end

local function buildOneGame(matchData, gameNum, prob, rng, isDecider, choice)
    local roll = rng and rng:Next() or 0.5
    local win = (roll < prob)
    local rival = matchData.rivalName
    local roles = matchData.rosterSnap

    local pk = win and math.floor(14 + (rng and rng:Next() or 0.5) * 9) or math.floor(6 + (rng and rng:Next() or 0.5) * 8)
    local rk = win and math.floor(5 + (rng and rng:Next() or 0.5) * 8) or math.floor(14 + (rng and rng:Next() or 0.5) * 9)
    local diffK = math.floor((win and (3.2 + (rng and rng:Next() or 0.5) * 6.5) or -(3.2 + (rng and rng:Next() or 0.5) * 6.5)) * 10 + 0.5) / 10
    local goldDiffText = (diffK >= 0 and "+" or "") .. string.format("%.1fk", diffK)
    local goldRatio = clamp(0.5 + diffK / 24.0, 0.16, 0.84)

    local danmaku
    if win then
        if isDecider then
            danmaku = {
                "战歌响起来了！！网吧走出的奇迹之师！",
                "这波强开太敢打了！全场起立高呼极速！",
            }
        else
            danmaku = {
                string.format("%s这手操作直接看湿了，节奏拉满！", roles.mid.displayName),
                string.format("BP完爆%s，老板真乃神人教练！", rival),
            }
        end
    else
        danmaku = {
            string.format("别慌！对面%s这手太阴了，下局调整BP！", rival),
            "稳住心态！还有机会让一追二/让二追三！",
        }
    end

    local game = {
        round = gameNum,
        prob = prob,
        win = win,
        kills = string.format("%d : %d", pk, rk),
        goldDiffText = goldDiffText,
        goldRatio = goldRatio,
        isDecider = isDecider == true,
        timeline = {},
        danmaku = danmaku,
    }
    Tactics.Report(matchData, game, choice)
    local scores = matchData.mvpScores
    scores[game.starRole] = scores[game.starRole] + (win and 3 or 1)
    return game
end

local function finalizeSeries(matchData, rng)
    local won = matchData.pWins >= matchData.needWins
    matchData.won = won
    matchData.finalScore = string.format("%d : %d", matchData.pWins, matchData.rWins)
    matchData.awaitingCoachCall = false

    -- 评选 MVP / FMVP
    local bestRole = "mid"
    local bestScore = -1
    for _, rid in ipairs({ "mid", "adc", "jg", "top", "sup" }) do
        local sc = matchData.mvpScores[rid] or 0
        if sc > bestScore then
            bestScore = sc
            bestRole = rid
        end
    end
    local rInfo = matchData.rosterSnap[bestRole]
    local k = won and math.floor(7 + (rng and rng:Next() or 0.5) * 6) or math.floor(3 + (rng and rng:Next() or 0.5) * 4)
    local d = won and math.floor(1 + (rng and rng:Next() or 0.5) * 2) or math.floor(3 + (rng and rng:Next() or 0.5) * 3)
    local a = won and math.floor(8 + (rng and rng:Next() or 0.5) * 7) or math.floor(4 + (rng and rng:Next() or 0.5) * 5)
    local kp = won and math.floor(68 + (rng and rng:Next() or 0.5) * 22) or math.floor(45 + (rng and rng:Next() or 0.5) * 20)
    matchData.mvp = {
        roleId = bestRole,
        name = rInfo.displayName,
        roleName = rInfo.role.name,
        icon = rInfo.icon,
        kda = string.format("%d/%d/%d", k, d, a),
        kp = kp,
        label = (matchData.isFinal and won) and "总决赛 FMVP" or (won and "本场 MVP" or "败方 SVP"),
    }

    if won and matchData.isFinal then
        matchData.prize = matchData.finalPrize
    elseif won then
        matchData.prize = matchData.stagePrize
    else
        matchData.prize = math.max(1000, math.floor(matchData.feePaid * 0.35))
    end
end

local function playRound(md, choice, rng)
    local decider = md.pWins == md.needWins - 1 and md.rWins == md.needWins - 1
    local g = buildOneGame(md, #md.games + 1, choice and choice.prob or md.winProb, rng, decider, choice)
    if g.win then md.pWins = md.pWins + 1 else md.rWins = md.rWins + 1 end
    g.scoreAfter = string.format("%d : %d", md.pWins, md.rWins)
    md.games[#md.games + 1] = g
    if choice then md.extraDrain = md.extraDrain + choice.drain end
    if md.pWins == md.needWins or md.rWins == md.needWins then
        md.coachOptions = nil
        finalizeSeries(md, rng)
        md.hotComments = {
            string.format("末局 · %s，%s", choice.name, g.win and "团战制胜" or "未能守住高地"),
            string.format("复盘 · %s，额外消耗 %d 状态", md.banName, md.extraDrain),
        }
    else
        md.awaitingCoachCall = true
        md.coachOptions = Tactics.Options(md, g.nextTarget)
    end
end

function EsportsClub.PrepareMatch(s, leagueId, tacticId, banId, rng)
    if not s or s.phase ~= 2 or not s.p2 then return nil end
    local club = EsportsClub.Ensure(s)
    if not club or not club.formed then
        State.Toast("需先在「扩张」组建职业电竞俱乐部")
        return nil
    end
    local lg = LEAGUE_BY_ID[leagueId] or EsportsClub.GetNextLeague(s)
    if not lg then return nil end
    if not EsportsClub.IsLeagueUnlocked(s, lg.idx or 1) then
        State.Toast("需先夺得上一级联赛冠军后解锁")
        return nil
    end
    if not EsportsClub.CanPlayToday(s) then
        State.Toast("今日已出征职业联赛，明日再战！")
        return nil
    end

    local winProb, info = EsportsClub.EstimateWinProb(s, lg.id, tacticId, banId)
    local stageCfg = info.stageCfg
    local fee = EsportsClub.GetStageFee(lg, info.stageIdx)
    if State.GetCompanyCash(s) < fee then
        State.Toast(string.format("赛事费用不足，需 ¥%d", fee))
        return nil
    end
    local bo = (stageCfg and stageCfg.bo) or 3
    local needWins = (bo == 5) and 3 or 2
    local rosterSnap, sum = {}, 0
    for _, r in ipairs(P2Data.PRO_ROLES or {}) do
        local infoRole = EsportsClub.GetRoleInfo(s, r.id)
        rosterSnap[r.id] = {
            displayName = infoRole.displayName, icon = infoRole.icon,
            role = { name = r.name }, effectivePower = infoRole.effectivePower,
        }
        sum = sum + infoRole.effectivePower
    end

    local md = {
        leagueId = lg.id,
        tierName = lg.name,
        trophyTitle = lg.trophyTitle or (lg.name .. "冠军"),
        stageIdx = info.stageIdx,
        totalStages = info.totalStages,
        stageName = (stageCfg and stageCfg.name) or "决赛",
        isFinal = (info.stageIdx >= info.totalStages),
        isMajor = (lg.isMajor == true),
        isNational = (lg.id == "national"),
        isWorlds = (lg.id == "worlds"),
        bo = bo,
        needWins = needWins,
        rivalName = (stageCfg and stageCfg.rival) or lg.rival,
        enemyStyle = (stageCfg and stageCfg.style) or "steady",
        aceRole = info.aceRole,
        avgPower = math.max(1, sum / 5),
        extraDrain = 0,
        tacticId = info.tac.id,
        tacticName = info.tac.name,
        banId = info.ban.id,
        banName = info.ban.name,
        formSave = (info.ban.formSave == true),
        winProb = winProb,
        feePaid = fee,
        stagePrize = EsportsClub.GetStagePrize(s, lg, stageCfg),
        finalPrize = EsportsClub.GetPrizeAmount(s, lg),
        rosterSnap = rosterSnap,
        games = {},
        pWins = 0,
        rWins = 0,
        mvpScores = { top = 0, jg = 0, mid = 0, adc = 0, sup = 0 },
        awaitingCoachCall = false,
        won = false,
        finalScore = "0 : 0",
        prize = 0,
        committed = false,
    }

    playRound(md, nil, rng)
    State.ChargeCompanyCash(s, fee)
    s.p2.expansion.lastTourneyDay = curDayOf(s)
    club.pendingMatch = md
    State.Bump(s)
    return md
end

function EsportsClub.ApplyCoachCall(s, matchData, callId, rng)
    local club = EsportsClub.Ensure(s)
    if not club or not matchData or club.pendingMatch ~= matchData or not matchData.awaitingCoachCall then
        return matchData
    end
    for _, choice in ipairs(matchData.coachOptions) do
        if choice.id == callId then
            playRound(matchData, choice, rng)
            State.Bump(s)
            break
        end
    end
    return matchData
end

function EsportsClub.CommitMatch(s, matchData, prefs)
    if not s or not s.p2 or not matchData or matchData.committed then return false, nil end
    local club = EsportsClub.Ensure(s)
    if club.pendingMatch ~= matchData or matchData.awaitingCoachCall or not matchData.mvp then return false, nil end
    matchData.committed = true
    club.pendingMatch = nil
    local p2 = s.p2
    local ex = p2.expansion
    local lg = LEAGUE_BY_ID[matchData.leagueId] or EsportsClub.GetNextLeague(s)
    local leagueName = (lg and lg.name) or matchData.tierName or "职业联赛"

    -- 赛后体力/状态损耗（BO5 耗得多；保绝活与理疗室减损耗）
    local recLv = (club.facilities and club.facilities.recovery) or 0
    local formDrain = (matchData.bo == 5) and 16 or 10
    formDrain = math.max(4, formDrain - recLv * 2)
    if matchData.formSave then formDrain = math.max(3, math.floor(formDrain * 0.5)) end
    formDrain = formDrain + matchData.extraDrain
    club.form = clamp((club.form or 82) - formDrain, 0, 100)
    club.totalSeries = (club.totalSeries or 0) + 1

    local ceremonyPayload = nil

    if matchData.won then
        club.totalWins = (club.totalWins or 0) + 1
        club.synergy = clamp((club.synergy or 55) + 3, 0, 100)
        State.AddCompanyExternalIncome(s, (matchData.prize or 0), "赛事奖金")

        if matchData.isFinal then
            local firstCup = not (club.cupsWon[matchData.leagueId] == true)
            club.cupsWon[matchData.leagueId] = true
            club.leagueProgress[matchData.leagueId] = 1
            ex.teamWins = (ex.teamWins or 0) + 1
            p2.tournamentsWon = (p2.tournamentsWon or 0) + 1
            local fanGain = matchData.isWorlds and 120000 or (matchData.isNational and 48000 or 10000)
            club.fans = (club.fans or 0) + fanGain

            if matchData.isNational then
                club.nationalTitles = (club.nationalTitles or 0) + 1
                club.lastHeadline = {
                    day = curDayOf(s),
                    title = "极速称霸全国！捧起银龙杯",
                    sub = string.format("FMVP %s(%s) · 全城网吧客流暴涨", matchData.mvp.name, matchData.mvp.kda),
                }
            elseif matchData.isWorlds then
                club.worldTitles = (club.worldTitles or 0) + 1
                ex.superWins = (ex.superWins or 0) + 1
                ex.superStreak = (ex.superStreak or 0) + 1
                if ex.superStreak > (ex.bestSuperStreak or 0) then
                    ex.bestSuperStreak = ex.superStreak
                end
                s.records = s.records or {}
                if ex.bestSuperStreak > (s.records.bestSuperStreak or 0) then
                    s.records.bestSuperStreak = ex.bestSuperStreak
                end
                club.lastHeadline = {
                    day = curDayOf(s),
                    title = "全球总决赛夺冠！我们是世界冠军！",
                    sub = string.format("FMVP %s(%s) · 召唤师杯光环全开", matchData.mvp.name, matchData.mvp.kda),
                }
            else
                club.lastHeadline = {
                    day = curDayOf(s),
                    title = string.format("极速夺得「%s」冠军！", leagueName),
                    sub = string.format("击败%s(%s) · 客流与赞助同步上涨", matchData.rivalName, matchData.finalScore),
                }
            end

            p2.reputation = math.min(5.0, (p2.reputation or 3.0) + (matchData.isWorlds and 0.28 or (matchData.isNational and 0.20 or 0.10)))
            p2.authority = math.min(100, (p2.authority or 15) + (matchData.isMajor and 14 or 8))
            State.TriggerCashFx(matchData.prize or 0, (matchData.trophyTitle or leagueName) .. " +¥" .. tostring(matchData.prize or 0))
            State.Toast(string.format("捧杯！【%s】奖金+¥%d", matchData.trophyTitle or leagueName, matchData.prize or 0))
            State.AddLog(s, string.format("夺冠：%s 击败%s(%s)，+¥%d", matchData.trophyTitle or leagueName, matchData.rivalName, matchData.finalScore, matchData.prize or 0))

            if firstCup or matchData.isMajor then
                ceremonyPayload = {
                    leagueId = matchData.leagueId,
                    leagueName = leagueName,
                    trophyTitle = matchData.trophyTitle or (leagueName .. "冠军"),
                    isWorlds = matchData.isWorlds,
                    isNational = matchData.isNational,
                    finalScore = matchData.finalScore,
                    rivalName = matchData.rivalName,
                    prize = matchData.prize,
                    mvp = matchData.mvp,
                    roster = EsportsClub.GetRosterList(s),
                    halo = EsportsClub.GetCafeHalo(s),
                    titleNum = matchData.isWorlds and club.worldTitles or (matchData.isNational and club.nationalTitles or 1),
                }
            else
                Audio.Play("wb_bigdrop")
            end
        else
            -- 晋级下一轮！
            club.leagueProgress[matchData.leagueId] = math.min(matchData.totalStages, matchData.stageIdx + 1)
            local nextCfg = (lg and lg.stages and lg.stages[club.leagueProgress[matchData.leagueId]])
            club.fans = (club.fans or 0) + (matchData.isMajor and 6500 or 2000)
            p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.05)
            Audio.Play("sfx_victory")
            State.TriggerCashFx(matchData.prize or 0, matchData.stageName .. "晋级 +¥" .. tostring(matchData.prize or 0))
            State.Toast(string.format("晋级！%s %s胜%s，下战：%s", matchData.stageName, matchData.finalScore, matchData.rivalName, (nextCfg and nextCfg.name) or "决赛"))
            State.AddLog(s, string.format("职业联赛：%s(%s)晋级下轮，+¥%d", leagueName, matchData.stageName, matchData.prize or 0))
        end
    else
        -- 落败：淘汰重置本联赛轮次为第 1 轮
        if matchData.isWorlds then ex.superStreak = 0 end
        club.leagueProgress[matchData.leagueId] = 1
        club.synergy = clamp((club.synergy or 55) - 2, 0, 100)
        State.AddCompanyExternalIncome(s, (matchData.prize or 0), "赛事补贴")
        p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.01)
        Audio.Play("wb_alert")
        State.Toast(string.format("%s止步(%s)，已重置轮次待明日重战", matchData.stageName, matchData.finalScore))
        State.AddLog(s, string.format("职业联赛：%s %s惜败%s(%s)", leagueName, matchData.stageName, matchData.rivalName, matchData.finalScore))
    end

    local okEx, Expansion = pcall(require, "phase2/Expansion")
    if okEx and Expansion and Expansion.CheckGraduation then
        Expansion.CheckGraduation(s, prefs)
    end
    State.Bump(s)
    return true, ceremonyPayload
end

return EsportsClub
