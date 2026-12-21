-- ============================================================================
-- Competitor: Ch7 对门连锁电竞馆 AI（价格战 / 挖人 / 刷差评 / 电竞酒店）
-- ============================================================================
local State = require("core/State")
local P2Data = require("config/Phase2Data")
local Audio = require("core/AudioService")

local Competitor = {}

-- 清除全店减益后仍保留当晚被争抢的队伍，等到实际履约才记战果。
function Competitor.Target(s, id)
    local c = s.p2.competitor
    if s.phase ~= 2 or c.acquired or (not c.active and s.chapter < 7) then return false, false end
    local defended = c.actionDay == s.day and c.protectedGroup == id
    local days = id == "ajie" and c.priceWarDays or c.reviewAttackDays
    return defended or (days or 0) > 0, defended
end

function Competitor.HoldCustomer(s)
    local c = s.p2.competitor
    local visit = s.p2.daily.regularVisit
    if not visit or not visit.contested or visit.backup or c.acquired or c.heldDay == s.day then return false end
    c.heldDay = s.day
    Competitor.ApplyEffect(s, { rivalCounter = 1 })
    return true
end

function Competitor.TickDaily(s, rng)
    local p2 = s.p2
    local c = p2.competitor
    if c.acquired then
        c.threat = 0
        c.priceWarDays = 0
        c.reviewAttackDays = 0
        return
    end
    if s.chapter < 7 then return end

    if not c.active then
        c.active = true
        c.threat = 45
        State.AddLog(s, "对门新开「星耀连锁电竞馆」，商战打响！")
        State.Toast("警报：对门星耀电竞馆开业抢客！")
    end

    if (c.priceWarDays or 0) > 0 then c.priceWarDays = c.priceWarDays - 1 end
    if (c.reviewAttackDays or 0) > 0 then c.reviewAttackDays = c.reviewAttackDays - 1 end

    local roll = rng and rng:Next() or 0.5
    if roll < 0.25 and c.priceWarDays == 0 then
        c.priceWarDays = 2
        c.threat = math.min(100, (c.threat or 45) + 6)
        State.Toast("对门推「1元/小时」抢客！点右上商战反制")
    elseif roll < 0.42 and c.reviewAttackDays == 0 then
        c.reviewAttackDays = 2
        c.threat = math.min(100, (c.threat or 45) + 6)
        State.Toast("点评平台出现疑似对门刷来的水军差评！")
    end

    -- A6: 每 7 天一轮星耀馆主动周期攻势
    if ((p2.cafeDay or 1) % 7) == 0 then
        local mode = math.floor((roll or 0.5) * 3) % 3
        if mode == 0 then
            c.priceWarDays = math.max(c.priceWarDays or 0, 2)
            c.threat = math.min(100, (c.threat or 45) + 5)
            State.AddLog(s, "星耀周度攻势：发通宵特价券抢客，压力上升")
            State.Toast("星耀馆发起周度促销抢客攻势！")
        elseif mode == 1 then
            c.reviewAttackDays = math.max(c.reviewAttackDays or 0, 2)
            c.threat = math.min(100, (c.threat or 45) + 4)
            State.AddLog(s, "星耀周度攻势：雇街口推广分流高配客群")
            State.Toast("星耀馆在街口派传单，注意口碑维护！")
        else
            c.threat = math.min(100, (c.threat or 45) + 5)
            p2.reputation = math.max(1.5, (p2.reputation or 3.0) - 0.04)
            State.AddLog(s, "星耀周度攻势：邀请网红水友赛分流人气")
            State.Toast("对门请主播办赛引流，口碑小幅承压")
        end
    end

    if (c.countered or 0) >= 2 then
        s.achievements.rival_win = true
    end
end

function Competitor.ApplyEffect(s, fx)
    local c = s.p2.competitor
    if fx.rivalCounter then
        c.countered = (c.countered or 0) + fx.rivalCounter
        c.threat = math.max(5, (c.threat or 45) - 15)
        if c.countered >= 2 then
            s.achievements.rival_win = true
        end
    end
    if fx.priceWar then c.priceWarDays = math.max(c.priceWarDays or 0, fx.priceWar) end
end

function Competitor.GetSnapshot(s)
    local c = (s and s.p2 and s.p2.competitor) or {}
    return {
        active = c.active or (s and s.chapter and s.chapter >= 7) or false,
        acquired = (c.acquired == true),
        threat = math.floor(c.active and c.threat or 45),
        priceWarDays = c.priceWarDays or 0,
        reviewAttackDays = c.reviewAttackDays or 0,
        countered = c.countered or 0,
    }
end

function Competitor.ExecuteAction(s, actionId)
    if not s or s.phase ~= 2 or not s.p2 then return false, "不在经营阶段" end
    local p2 = s.p2
    local c = p2.competitor
    if c.acquired then
        State.Toast("已吞并星耀馆，每日坐收¥2,200分红！")
        return false, "已吞并"
    end
    if not c.active and s.chapter < 7 then return false, "星耀尚未开业" end
    if not c.active then
        c.active = true
        c.threat = 45
    end
    local cfg = nil
    for _, a in ipairs(P2Data.RIVAL_ACTIONS or {}) do
        if a.id == actionId then cfg = a; break end
    end
    if not cfg then return false, "未知招式" end

    if actionId == "acquire_rival" then
        if (c.threat or 45) > (cfg.reqThreatMax or 25) or (c.countered or 0) < (cfg.reqCounterMin or 3) then
            State.Toast(string.format("需威胁≤%d且击退≥%d次方可收购", cfg.reqThreatMax or 25, cfg.reqCounterMin or 3))
            return false, "条件不足"
        end
        if State.GetCompanyCash(s) < cfg.cost then
            State.Toast("收购资金不足 ¥" .. cfg.cost)
            return false, "现金不足"
        end
        State.ChargeCompanyCash(s, cfg.cost)
        c.acquired = true
        c.active = true
        c.threat = 0
        c.priceWarDays = 0
        c.reviewAttackDays = 0
        p2.authority = math.min(100, (p2.authority or 15) + 18)
        p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.25)
        p2.expansion.branches = math.min(99, (p2.expansion.branches or 1) + 1)
        s.achievements.rival_win = true
        Audio.Play("wb_bigdrop")
        State.Toast("成功吞并星耀电竞馆！分店+1且日分红¥2,200")
        State.AddLog(s, "商业并购成功：彻底收购对门星耀连锁馆！")
        State.Bump(s)
        return true
    end

    if (c.actionDay or 0) == (s.day or 1) then
        State.Toast("今日商战招式已用过，明日再出招反制")
        return false, "今日已出招"
    end
    if State.GetCompanyCash(s) < cfg.cost then
        State.Toast("行动经费不足 ¥" .. cfg.cost)
        return false, "现金不足"
    end
    State.ChargeCompanyCash(s, cfg.cost)
    c.actionDay = s.day or 1
    c.active = true
    c.protectedGroup = nil
    if cfg.clearsPriceWar and (c.priceWarDays or 0) > 0 then c.protectedGroup = "ajie" end
    if cfg.clearsReview and (c.reviewAttackDays or 0) > 0 then c.protectedGroup = "dapeng" end
    c.threat = math.max(5, (c.threat or 45) - (cfg.threatCut or 12))
    if cfg.clearsPriceWar then c.priceWarDays = 0 end
    if cfg.clearsReview then c.reviewAttackDays = 0 end
    if cfg.repGain then p2.reputation = math.min(5.0, (p2.reputation or 3.0) + cfg.repGain) end
    p2.authority = math.min(100, (p2.authority or 15) + 4)
    Audio.Play("wb_cash")
    State.Toast(string.format("使出「%s」，对门威胁降至 %d", cfg.name, math.floor(c.threat)))
    State.AddLog(s, "商战反制：" .. cfg.name)
    State.Bump(s)
    return true
end

return Competitor
