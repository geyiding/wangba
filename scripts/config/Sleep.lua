-- ============================================================================
-- Sleep: 晚间休息渠道配置（大厅趴着 / 青旅 / 快捷酒店 / 城中村单间）
-- ============================================================================
local Sleep = {}

Sleep.OPTIONS = {
    {
        id = "seat",
        name = "网吧趴着休息",
        cost = 0,
        minCh = 0,
        icon = "icons/nav_seat.png",
        enGain = 100,
        hyDelta = -2,
        heDelta = -2,
        moDelta = -2,
        hours = 6,
        desc = "免费·6h精力回满，略降健康卫生，大厅10%丢财。",
    },
    {
        id = "lily",
        name = "陪莉莉休息",
        cost = 0,
        minCh = 0,
        minTrust = 60,
        requireDating = true,
        icon = "Textures/ui_hd/lily/selfie_08.jpg",
        enGain = 100,
        hyDelta = 60,
        heDelta = 4,
        moDelta = 16,
        trustGain = 3,
        hours = 10,
        desc = "免费·10h回满（需陪伴），卫生+60 心情+16 好感+3（需好感≥60且今日陪过1次）。",
    },
    {
        id = "hostel",
        name = "青旅床位",
        cost = 35,
        minCh = 0,
        icon = "icons/nav_sleep.png",
        enGain = 100,
        hyDelta = 40,
        heDelta = 2,
        moDelta = 4,
        hours = 5,
        desc = "¥35·5h休息回满，可冲澡(卫生+40 心情+4)。",
    },
    {
        id = "hotel",
        name = "快捷酒店",
        cost = 48,
        minCh = 0,
        icon = "icons/nav_sleep.png",
        enGain = 100,
        hyDelta = 100,
        heDelta = 5,
        moDelta = 10,
        fuDelta = 100,
        hours = 5,
        desc = "¥48·5h休息回满，含热早餐(饱腹卫生全满)。",
    },
    {
        id = "home",
        name = "城中村单间",
        cost = 0,
        rentMonthly = 600,
        minCh = 2,
        icon = "icons/out_room.png",
        enGain = 100,
        hyDelta = 100,
        heDelta = 4,
        moDelta = 12,
        hours = 7,
        desc = "已租单间·7h精力回满，卫生满 心情+12。",
    },
}

function Sleep.Get(id)
    if id == "bath" then id = "hotel" end
    for _, o in ipairs(Sleep.OPTIONS) do
        if o.id == id then return o end
    end
    return Sleep.OPTIONS[1]
end

return Sleep
