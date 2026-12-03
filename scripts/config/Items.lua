-- ============================================================================
-- Items: 无烟网吧水吧饮食（购后3-10秒实时进食进度） & 闲鱼二手外设（永久加成）
-- ============================================================================
local Items = {}

Items.BAR = {
    { id = "bar_noodle",     name = "红烧泡面",   price = 6,  icon = "icons/item_noodle.png",     fx = { fu = 30, mo = 2 },  lateMo = 4,  eat = true, consumeSec = 6.0, consumeText = "撕开调料包冲上滚烫开水，捧着面碗呼呼吹热气…", desc = "红烧牛肉味（进食约6秒）。22点后吃额外心情+4。" },
    { id = "bar_noodle_egg", name = "加肠加蛋面", price = 10, icon = "icons/item_noodle_egg.png", fx = { fu = 45, mo = 5 },  lateMo = 2,  eat = true, consumeSec = 7.5, consumeText = "晚晴切好烤肠和卤蛋铺在汤面上，你大口吸溜着热汤面…", desc = "加一根火腿肠一个卤蛋（进食约7.5秒），半夜顶配。" },
    { id = "bar_rice",       name = "网吧炒饭",   price = 15, icon = "icons/item_rice.png",       fx = { fu = 60, he = 1 },  eat = true, consumeSec = 8.5, consumeText = "铁锅旺火颠勺出锅的蛋炒饭端上桌，你一勺接一勺扒完…", desc = "大铁锅现炒蛋炒饭（进食约8.5秒），饱腹扎实。" },
    { id = "bar_pork",       name = "猪脚饭外卖", price = 22, icon = "icons/item_pork_rice.png",  fx = { fu = 75, mo = 8, he = 2 }, eat = true, consumeSec = 10.0, consumeText = "拆开冒热气的隆江猪脚饭，肥而不腻满嘴卤香，细嚼慢咽…", desc = "狠狠犒劳自己一顿大猪脚（进食约10秒），满血复活。" },
    { id = "bar_redbull",    name = "红牛",       price = 7,  icon = "icons/item_redbull.png",    fx = { en = 25, he = -2 }, consumeSec = 4.0, consumeText = "咔哒拉开冰镇红牛易拉罐，仰头几口灌下去提神醒脑…", desc = "熬夜续命功能饮料（饮用约4秒），喝多伤身。" },
    { id = "bar_cola",       name = "冰可乐",     price = 4,  icon = "icons/item_cola.png",       fx = { mo = 4, fu = 5 },   consumeSec = 3.5, consumeText = "冰柜拿出的可乐挂着水珠，拧开盖子气儿直冲鼻尖…", desc = "冰镇快乐水（饮用约3.5秒），提神解腻。" },
    { id = "bar_water",      name = "矿泉水",     price = 2,  icon = "icons/item_water.png",      fx = { he = 1, fu = 2 },   consumeSec = 3.0, consumeText = "拧开矿泉水缓缓喝下几口，润了润发干的嗓子…", desc = "补充水分润喉健康（饮用约3秒）。" },
}

Items.STORE = {}

Items.GEAR = {
    { id = "mouse",    name = "二手游戏鼠标", price = 85,  icon = "icons/cover_raid.png",      minCh = 0, desc = "微动清脆！八宝粥行动撤离率+6%，农药峡谷胜率+5%。" },
    { id = "headset",  name = "二手降噪耳机", price = 110, icon = "icons/cover_companion.png", minCh = 0, desc = "大厅屏蔽噪音不再额外扣心情，比心连麦红包概率+15%。" },
    { id = "chairPad", name = "记忆棉护腰垫", price = 65,  icon = "icons/nav_seat.png",        minCh = 0, desc = "减缓久坐劳损累积 40%，久坐搬砖更稳。" },
    { id = "dualBox",  name = "分屏多开盒子", price = 240, icon = "icons/studio.png",          minCh = 0, desc = "毒奶粉产出+12%，硬件隔离降低15%封号风险。" },
}

return Items
