-- ============================================================================
-- Items: 网吧吧台、楼下便利店（需离座20分钟）、闲鱼二手外设（永久加成）
-- ============================================================================
local Items = {}

Items.BAR = {
    { id = "bar_noodle",     name = "泡面",       price = 6,  icon = "icons/item_noodle.png",     fx = { fu = 30, mo = 2 },  lateMo = 4,  eat = true,  desc = "红烧牛肉味。22点后吃额外心情+4，深夜泡面最香。" },
    { id = "bar_noodle_egg", name = "加肠加蛋面", price = 10, icon = "icons/item_noodle_egg.png", fx = { fu = 45, mo = 5 },  lateMo = 2,  eat = true,  desc = "网管加一根火腿肠一个卤蛋，半夜顶配。" },
    { id = "bar_rice",       name = "网吧炒饭",   price = 15, icon = "icons/item_rice.png",       fx = { fu = 60, he = 1 },  eat = true,  desc = "大铁锅现炒蛋炒饭，饱腹扎实。" },
    { id = "bar_pork",       name = "猪脚饭外卖", price = 22, icon = "icons/item_pork_rice.png",  fx = { fu = 75, mo = 8, he = 2 }, eat = true, desc = "狠狠犒劳自己一顿大猪脚，满血复活。" },
    { id = "bar_redbull",    name = "红牛",       price = 7,  icon = "icons/item_redbull.png",    fx = { en = 25, he = -2 }, desc = "熬夜续命功能饮料，喝多伤身。" },
    { id = "bar_cola",       name = "冰可乐",     price = 4,  icon = "icons/item_cola.png",       fx = { mo = 4, fu = 5 },   desc = "冰镇快乐水，提神解腻。" },
    { id = "bar_water",      name = "矿泉水",     price = 2,  icon = "icons/item_water.png",      fx = { he = 1, fu = 2 },   desc = "多喝热水不如喝口冰矿泉水。" },
    { id = "bar_smoke",      name = "一包烟",     price = 16, icon = "icons/item_smoke.png",      fx = { mo = 12, he = -3 }, giveSmoke = 5, desc = "短期解压但伤肺(-3健康)；兜里有烟时邻座老哥会来借，可攒人缘。" },
}

Items.STORE = {
    { id = "st_baozi",   name = "包子豆浆", price = 4,   icon = "icons/item_baozi.png",      fx = { fu = 35, he = 2 },  morningOnly = true, eat = true, desc = "仅早6:00-10:00出摊！便宜又健康。" },
    { id = "st_noodle",  name = "便利店泡面", price = 4, icon = "icons/item_noodle.png",     fx = { fu = 30, mo = 2 },  lateMo = 4, eat = true, desc = "比吧台便宜2块，但离座来回耽误20分钟。" },
    { id = "st_redbull", name = "便利店红牛", price = 6, icon = "icons/item_redbull.png",    fx = { en = 25, he = -2 }, desc = "省1块钱，离座20分钟。" },
    { id = "st_cola",    name = "便利店可乐", price = 3, icon = "icons/item_cola.png",       fx = { mo = 4, fu = 5 },   desc = "省1块钱，离座20分钟。" },
    { id = "st_water",   name = "大瓶矿泉水", price = 1.5, icon = "icons/item_water.png",    fx = { he = 2, fu = 2 },   desc = "1块5大瓶装，最实惠。" },
    { id = "st_smoke",   name = "楼下买烟",   price = 15, icon = "icons/item_smoke.png",     fx = { mo = 12, he = -3 }, giveSmoke = 5, desc = "比网吧便宜1块（离座20分钟），仍有健康代价。" },
}

Items.GEAR = {
    { id = "mouse",    name = "二手游戏鼠标", price = 85,  icon = "icons/game_raid.png",    minCh = 2, desc = "微动清脆！跑刀撤离率+6%，代练胜率+5%。" },
    { id = "headset",  name = "二手降噪耳机", price = 110, icon = "icons/game_companion.png", minCh = 2, desc = "在大厅也能屏蔽噪音，陪玩打赏概率+15%，大厅心情不再额外掉落。" },
    { id = "chairPad", name = "记忆棉护腰垫", price = 65,  icon = "icons/nav_seat.png",     minCh = 1, desc = "减缓颈椎与腰部劳损累积40%，久坐更稳。" },
    { id = "dualBox",  name = "分屏多开盒子", price = 240, icon = "icons/studio.png",       minCh = 2, desc = "打金效率+12%，并学会硬件隔离减少15%封号风险。" },
}

return Items
