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
        sleepQuality = 0.55,
        sleepEnPerSlice = 4.6,
        sleepHealthDelta = -2,
        theftProb = 0.10,
        moodPerHour = -1.0,
        icon = "icons/nav_seat.png",
        desc = "¥4/h 便宜但吵闹、烟味重；带不动双开，趴睡有10%丢钱或丢手机风险。",
    },
    esports = {
        key = "esports",
        name = "电竞区",
        price = 7,
        night = 28,
        eff = 1.20,
        techBonus = 1.25,
        dualAllowed = true,
        sleepQuality = 0.50,
        sleepEnPerSlice = 4.6,
        sleepHealthDelta = -1,
        theftProb = 0.04,
        moodPerHour = 0.0,
        icon = "icons/nav_work.png",
        desc = "¥7/h 高刷配置可双开，跑刀与代练享×1.25效率；但灯亮难睡着。",
    },
    booth = {
        key = "booth",
        name = "包厢",
        price = 12,
        night = 45,
        eff = 1.15,
        techBonus = 1.18,
        dualAllowed = true,
        sleepQuality = 0.85,
        sleepEnPerSlice = 5.6,
        sleepHealthDelta = 0,
        theftProb = 0.0,
        moodPerHour = 1.0,
        icon = "icons/seat_cnt.png",
        desc = "¥12/h 安静私密、可双开，心情每小时+1，沙发睡觉绝不丢东西。",
    },
}

Seats.ORDER = { "hall", "esports", "booth" }

function Seats.Get(key)
    return Seats.DATA[key] or Seats.DATA.hall
end

return Seats
