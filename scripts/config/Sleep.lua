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
        enGain = 45,
        hyDelta = -2,
        heDelta = -3,
        moDelta = -2,
        hours = 6,
        desc = "直接趴座位睡（包夜免网费）。大厅有10%概率被顺走现金或手机！",
    },
    {
        id = "hostel",
        name = "青旅床位",
        cost = 35,
        minCh = 1,
        icon = "icons/nav_sleep.png",
        enGain = 85,
        hyDelta = 40,
        heDelta = 2,
        moDelta = 4,
        hours = 7,
        desc = "¥35 上下铺青年旅舍，能洗冷水澡，早上8点退房。",
    },
    {
        id = "bath",
        name = "洗浴中心",
        cost = 48,
        minCh = 1,
        icon = "icons/item_water.png",
        enGain = 92,
        hyDelta = 100,
        heDelta = 5,
        moDelta = 10,
        fuDelta = 15,
        hours = 7,
        desc = "¥48 搓澡+桑拿+水果自助（饱腹+15 心情+10 卫生拉满），挂壁界天花板。",
    },
    {
        id = "home",
        name = "城中村单间",
        cost = 0,
        rentMonthly = 600,
        minCh = 2,
        icon = "icons/nav_shop.png",
        enGain = 95,
        hyDelta = 100,
        heDelta = 4,
        moDelta = 12,
        hours = 7,
        desc = "月租 ¥600 的握手楼单间。睡得踏实，之后还能改成打金小工作室！",
    },
}

function Sleep.Get(id)
    for _, o in ipairs(Sleep.OPTIONS) do
        if o.id == id then return o end
    end
    return Sleep.OPTIONS[1]
end

return Sleep
