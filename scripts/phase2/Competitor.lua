-- ============================================================================
-- Competitor: Ch7 对门连锁电竞馆 AI（价格战 / 挖人 / 刷差评 / 电竞酒店）
-- ============================================================================
local State = require("core/State")

local Competitor = {}

function Competitor.TickDaily(s, rng)
    local p2 = s.p2
    local c = p2.competitor
    if s.chapter < 7 then return end

    if not c.active then
        c.active = true
        c.threat = 45
        State.AddLog(s, "对门新开「星耀连锁电竞馆」，商战打响！")
        State.Toast("警报：对门连锁电竞馆开业了！")
    end

    if (c.priceWarDays or 0) > 0 then c.priceWarDays = c.priceWarDays - 1 end
    if (c.reviewAttackDays or 0) > 0 then c.reviewAttackDays = c.reviewAttackDays - 1 end

    local roll = rng and rng:Next() or 0.5
    if roll < 0.25 and c.priceWarDays == 0 then
        c.priceWarDays = 2
        State.Toast("对门推出「1元体验小时」抢客！注意稳住价格或做活动反制")
    elseif roll < 0.42 and c.reviewAttackDays == 0 then
        c.reviewAttackDays = 2
        State.Toast("点评平台出现疑似对门刷来的水军差评！")
    end

    if (c.countered or 0) >= 2 then
        s.achievements.rival_win = true
    end
end

function Competitor.ApplyEffect(s, fx)
    local c = s.p2.competitor
    if fx.rivalCounter then
        c.countered = (c.countered or 0) + fx.rivalCounter
        c.threat = math.max(10, (c.threat or 45) - 15)
        if c.countered >= 2 then
            s.achievements.rival_win = true
        end
    end
    if fx.priceWar then c.priceWarDays = math.max(c.priceWarDays or 0, fx.priceWar) end
end

return Competitor
