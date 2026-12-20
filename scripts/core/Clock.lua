-- ============================================================================
-- Clock: Game calendar, periodic cycles, and Phase 1 / Phase 2 time helpers
-- ============================================================================
local Clock = {}

local CYCLES = {
    { id = "normal",   name = "平日",     traffic = 1.00, goldMul = 1.00, desc = "常规工作日客流" },
    { id = "weekend",  name = "周末高峰", traffic = 1.28, goldMul = 1.05, desc = "周末青年与开黑团翻倍" },
    { id = "holiday",  name = "寒暑假",   traffic = 1.38, goldMul = 1.10, desc = "白日上座率暴涨" },
    { id = "spring",   name = "春节档",   traffic = 0.78, goldMul = 0.95, desc = "返乡淡季但打金稳" },
    { id = "newgame",  name = "新游公测", traffic = 1.32, goldMul = 1.25, desc = "首周金价与客流双高" },
    { id = "worlds",   name = "世界赛季", traffic = 1.40, goldMul = 1.12, desc = "电竞区爆满" },
}

function Clock.GetCycle(day)
    local d = math.max(1, math.floor(day or 1))
    local mod30 = ((d - 1) % 30) + 1
    if mod30 >= 12 and mod30 <= 16 then
        return CYCLES[3] -- holiday
    elseif mod30 >= 20 and mod30 <= 22 then
        return CYCLES[5] -- newgame
    elseif mod30 >= 26 and mod30 <= 28 then
        return CYCLES[6] -- worlds
    elseif mod30 == 29 or mod30 == 30 then
        return CYCLES[4] -- spring
    elseif d % 7 == 6 or d % 7 == 0 then
        return CYCLES[2] -- weekend
    end
    return CYCLES[1]
end

function Clock.FormatTime(minute)
    local m = math.floor(minute or 0) % 1440
    return string.format("%02d:%02d", m // 60, m % 60)
end

function Clock.IsNight(minute)
    local m = math.floor(minute or 0) % 1440
    return m >= 22 * 60 or m < 6 * 60
end

function Clock.IsOvernightWindow(minute)
    local m = math.floor(minute or 0) % 1440
    return m >= 23 * 60 or m < 8 * 60
end

function Clock.IsLateNight(minute)
    local m = math.floor(minute or 0) % 1440
    return m >= 2 * 60 and m < 6 * 60
end

function Clock.IsMorningWindow(minute)
    local m = math.floor(minute or 0) % 1440
    return m >= 6 * 60 and m < 10 * 60
end

function Clock.NightAmbientAlpha(minute)
    local m = math.floor(minute or 0) % 1440
    -- Returns 0 (noon bright) .. 1 (midnight dark)
    if m >= 21 * 60 or m < 5 * 60 then return 1.0 end
    if m >= 8 * 60 and m < 17 * 60 then return 0.15 end
    if m >= 5 * 60 and m < 8 * 60 then
        return 1.0 - 0.85 * ((m - 300) / 180)
    end
    return 0.15 + 0.85 * ((m - 1020) / 240)
end

return Clock
