-- 对手追打上一局让出的区域。每项选择只管一局，按出征时的阵容计算。
local M = {}

local lanes = {
    jg  = { area = "野区", threat = "打野入侵", cover = "辅助跟野", trade = "保下发育", other = "adc", helper = "sup", style = "rush" },
    adc = { area = "下路", threat = "射手压塔", cover = "打野抓下", trade = "换上塔",   other = "top", helper = "jg", style = "carry" },
    top = { area = "上路", threat = "上单带线", cover = "中上包夹", trade = "中路抱团", other = "mid", helper = "mid", style = "rush" },
    mid = { area = "中路", threat = "中单游走", cover = "野辅守中", trade = "抢河道",   other = "sup", helper = "jg", style = "carry" },
    sup = { area = "河道", threat = "辅助控视野", cover = "中辅排眼", trade = "反野换资源", other = "jg", helper = "mid", style = "steady" },
}

function M.Scout(ace, power, recPower, ban, onMeta)
    local gap = math.max(-1, math.min(1, (1 - power * 5 / recPower) * 3))
    local bonus, note = ban.bonus, "保绝活 · 基础损耗减半"
    if ban.id == "ban_core" then
        bonus = bonus + math.floor(gap * 4 + 0.5) / 100
        note = "封" .. lanes[ace].threat .. (gap > 0.2 and " · 补弱位" or " · 限制王牌")
    elseif ban.id == "ban_meta" then
        bonus = onMeta and ban.metaBonus or bonus
        note = onMeta and "拆版本阵容 · 消除压制" or "对手未用版本阵容"
    end
    return bonus, note .. string.format(" +%d%%", math.floor(bonus * 100 + 0.5))
end

function M.Options(md, target)
    local lane = lanes[target]
    local other = lane.other
    local function strength(role)
        return math.max(-1, math.min(1, (md.rosterSnap[role].effectivePower / md.avgPower - 1) * 3))
    end
    -- 补防吃支援位和单守位的强度；换区进攻靠另一侧主力，放掉未封的王牌风险更高。
    local exposedAce = target == md.aceRole and md.banId ~= "ban_core"
    local repeatCost = md.games[#md.games].conceded and 4 or 0
    local function option(cover, focus, give, points)
        if lanes[focus].style == md.tacticId then points = points + 3 end
        local room = math.min(1, (0.92 - md.winProb) / 0.14)
        local delta = points * (points > 0 and room or 1) / 100
        local prob = math.max(0.14, math.min(0.92, md.winProb + delta))
        return {
            id = (cover and "cover_" or "trade_") .. #md.games,
            name = cover and lane.cover or lane.trade,
            focus = focus, give = give, prob = prob, drain = cover and 2 or 0,
            label = string.format("%s · 让%s", cover and lane.cover or lane.trade, lanes[give].area),
            detail = string.format("胜率 %d%% · %s", math.floor(prob * 100 + 0.5), cover and "状态-2" or "无额外损耗"),
        }
    end
    return {
        option(true, target, other, 8 + 4 * strength(lane.helper) + 3 * strength(other) - 3 * strength(target)),
        option(false, other, target, 6 + 5 * strength(other) + 4 * strength(target) - (exposedAce and 5 or 0) - repeatCost),
    }
end

function M.Report(md, game, choice)
    local target = choice and choice.give or md.aceRole
    local lane = lanes[target]
    local focus = choice and choice.focus or md.aceRole
    game.nextTarget = target
    game.pressure = lane.threat
    if choice then
        game.conceded = target == md.games[#md.games].nextTarget
        game.callName = choice.name
        game.timeline[1] = "08' " .. choice.name .. "，对手强攻" .. lane.area
        game.timeline[2] = "21' " .. md.rosterSnap[focus].displayName .. "拿下" .. lanes[focus].area .. "，" .. lane.area .. "失守"
    else
        local sealed = md.banId == "ban_core"
        game.timeline[1] = "08' 对方" .. lane.threat .. (sealed and "，绝活被禁" or "，我方承压")
        game.timeline[2] = "21' " .. md.rosterSnap[focus].displayName .. (game.win and "反打得手，接管" or "被迫回防，丢掉") .. lane.area
    end
    game.timeline[3] = game.win and "31' 极速团战取胜，推平敌方水晶" or "30' 极速高地失守，丢掉本局"
    game.starRole = focus
end

return M
