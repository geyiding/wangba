-- ============================================================================
-- Items: 无烟网吧水吧饮食（购后3-10秒实时进食进度） & 闲鱼二手外设（永久加成）
-- ============================================================================
local Items = {}

Items.BAR = {
    { id = "bar_noodle",     name = "红烧泡面",   price = 6,  icon = "icons/item_noodle.png",     fx = { fu = 30, mo = 2 },  lateMo = 4,  eat = true, consumeSec = 6.0, consumeText = "热汤红烧泡面进食中…", desc = "22点后吃额外心情+4（6秒）" },
    { id = "bar_noodle_egg", name = "加肠加蛋面", price = 10, icon = "icons/item_noodle_egg.png", fx = { fu = 45, mo = 5 },  lateMo = 2,  eat = true, consumeSec = 7.5, consumeText = "加肠加蛋热面进食中…", desc = "加肠加蛋顶饱（7.5秒）" },
    { id = "bar_rice",       name = "网吧炒饭",   price = 15, icon = "icons/item_rice.png",       fx = { fu = 60, he = 1 },  eat = true, consumeSec = 8.5, consumeText = "铁锅蛋炒饭进食中…", desc = "现炒蛋炒饭（8.5秒）" },
    { id = "bar_pork",       name = "猪脚饭外卖", price = 22, icon = "icons/item_pork_rice.png",  fx = { fu = 75, mo = 8, he = 2 }, eat = true, consumeSec = 10.0, consumeText = "热乎猪脚饭进食中…", desc = "大份猪脚饭（10秒）" },
    { id = "bar_redbull",    name = "红牛",       price = 7,  icon = "icons/item_redbull.png",    fx = { en = 25, he = -2 }, consumeSec = 4.0, consumeText = "冰红牛提神饮用中…", desc = "提神抗疲劳，每日限2瓶（4秒）" },
    { id = "bar_cola",       name = "冰可乐",     price = 4,  icon = "icons/item_cola.png",       fx = { mo = 4, fu = 5 },   consumeSec = 3.5, consumeText = "冰可乐畅饮中…", desc = "冰镇快乐水（3.5秒）" },
    { id = "bar_water",      name = "矿泉水",     price = 2,  icon = "icons/item_water.png",      fx = { he = 1, fu = 2 },   consumeSec = 3.0, consumeText = "矿泉水润喉中…", desc = "补水润喉（3秒）" },
    -- 全回满套餐：饱腹/卫生/心情一次性拉满。单价 ¥88 高于单项分开买（猪脚饭22+可乐4+水2≈28），
    -- 卖的是「不用等三次进食进度」的便利；增量给 100 是因为 ApplyFx 走 clamp，超出部分自动截断
    { id = "bar_feast",      name = "网管至尊套餐", price = 88, icon = "icons/item_pork_rice.png", fx = { fu = 100, mo = 100, hy = 100 }, eat = true, consumeSec = 12.0, consumeText = "至尊套餐大快朵颐…", desc = "饱腹·卫生·心情全回满（12秒）" },
}

Items.STORE = {}

Items.GEAR = {
    { id = "mouse",    name = "二手游戏鼠标", price = 85,  icon = "gear/gear_mouse.png",   minCh = 0, desc = "八宝粥撤离+6%，农药胜率+5%。" },
    { id = "headset",  name = "二手降噪耳机", price = 110, icon = "gear/gear_headset.png", minCh = 0, desc = "大厅免噪减心情，连麦红包+15%。" },
    { id = "chairPad", name = "记忆棉护腰垫", price = 65,  icon = "icons/nav_seat.png",    minCh = 0, desc = "久坐劳损-40%，挂机更稳。" },
    { id = "dualBox",  name = "分屏多开盒子", price = 240, icon = "icons/studio.png",      minCh = 0, desc = "毒奶粉产出+12%，封号风险-15%。" },
    -- 后期省事买断：专属营养师常驻，清醒时饱腹/心情/卫生任一低于阈值自动送餐并跳过进食读条。
    -- 定价对齐「后期有钱、只嫌麻烦」：比自配主力机便宜，但远贵于任何单项餐食。
    { id = "nutritionist", name = "专属营养师", price = 3200, icon = "gear/gear_nutritionist.png", minCh = 0,
      tag = "状态不足自动送餐", desc = "饱腹/心情/卫生任一低于55自动送餐回满，无需读条等待。精力仍需休息恢复。" },
}

return Items
