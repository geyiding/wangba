-- ============================================================================
-- Sleep: 过夜休息渠道配置（大厅趴着 / 包间沙发 / 青旅 / 洗浴中心 / 城中村单间）
-- ============================================================================
local Sleep = {}

Sleep.OPTIONS = {
    {
        id = "seat",
        name = "网吧趴着睡",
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
        id = "hostel",
        name = "青旅床位",
        cost = 35,
        minCh = 0,
        icon = "icons/nav_sleep.png",
        enGain = 100,
        hyDelta = 40,
        heDelta = 2,
        moDelta = 4,
        hours = 7,
        desc = "¥35·7h精力回满，可冲澡(卫生+40 心情+4)。",
    },
    {
        id = "bath",
        name = "洗浴中心",
        cost = 48,
        minCh = 0,
        icon = "icons/item_water.png",
        enGain = 100,
        hyDelta = 100,
        heDelta = 5,
        moDelta = 10,
        fuDelta = 15,
        hours = 7,
        desc = "¥48·7h精力回满，搓澡自助(饱腹+15 卫生满)。",
    },
    {
        id = "home",
        name = "城中村单间",
        cost = 0,
        rentMonthly = 600,
        minCh = 2,
        icon = "icons/nav_shop.png",
        enGain = 100,
        hyDelta = 100,
        heDelta = 4,
        moDelta = 12,
        hours = 7,
        desc = "已租单间·7h精力回满，卫生满 心情+12。",
    },
}

function Sleep.Get(id)
    for _, o in ipairs(Sleep.OPTIONS) do
        if o.id == id then return o end
    end
    return Sleep.OPTIONS[1]
end

return Sleep
