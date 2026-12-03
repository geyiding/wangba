-- ============================================================================
-- Seats: 一阶段网吧座位与老顾客机制配置
-- ============================================================================
local Seats = {}

Seats.DATA = {
    hall = {
        key = "hall",
        name = "大厅",
        price = 4,
        night = 18,
        eff = 1.00,
        techBonus = 1.00,
        dualAllowed = false,
        lagProne = true,
        lagProbSingle = 0.24,
        lagProbMulti = 0.42,
        hwLabel = "老机·需清内存",
        sleepQuality = 0.55,
        sleepEnPerSlice = 4.6,
        sleepHealthDelta = -2,
        theftProb = 0.10,
        moodPerHour = -1.0,
        icon = "icons/nav_seat.png",
        desc = "¥4/h 便宜但配置老，易卡顿需常手动清内存，不支持双开。",
    },
    esports = {
        key = "esports",
        name = "电竞区",
        price = 7,
        night = 28,
        eff = 1.20,
        techBonus = 1.25,
        dualAllowed = true,
        lagProne = false,
        lagProbSingle = 0,
        lagProbMulti = 0,
        hwLabel = "高配·免清内存",
        sleepQuality = 0.50,
        sleepEnPerSlice = 4.6,
        sleepHealthDelta = -1,
        theftProb = 0.04,
        moodPerHour = 0.0,
        icon = "icons/nav_work.png",
        desc = "¥7/h 高配稳帧免清内存，支持双开，摸金代练×1.25。",
    },
    booth = {
        key = "booth",
        name = "包厢",
        price = 12,
        night = 45,
        eff = 1.15,
        techBonus = 1.18,
        dualAllowed = true,
        lagProne = false,
        lagProbSingle = 0,
        lagProbMulti = 0,
        hwLabel = "旗舰·免清内存",
        sleepQuality = 0.85,
        sleepEnPerSlice = 5.6,
        sleepHealthDelta = 0,
        theftProb = 0.0,
        moodPerHour = 1.0,
        icon = "icons/seat_cnt.png",
        desc = "¥12/h 静音旗舰免清内存，可双开，每小时心情+1且安全。",
    },
}

Seats.ORDER = { "hall", "esports", "booth" }

function Seats.Get(key)
    return Seats.DATA[key] or Seats.DATA.hall
end

return Seats
