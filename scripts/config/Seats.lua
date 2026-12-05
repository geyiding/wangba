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
        desc = "¥4/h 便宜老机，多开易卡需清内存。",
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
        desc = "¥7/h 高配免清内存，多开稳帧效率+20%。",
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
        desc = "¥12/h 静音旗舰免清内存，防盗心情+1/h。",
    },
}

Seats.ORDER = { "hall", "esports", "booth" }

function Seats.Get(key)
    return Seats.DATA[key] or Seats.DATA.hall
end

return Seats
