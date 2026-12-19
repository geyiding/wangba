-- ============================================================================
-- Phase2Data: 二阶段老板篇硬件/空间/员工/水吧/营销/对手/扩张/签到/成就
--   * 严格合规：不含任何违规词汇与转盘玩法
-- ============================================================================
local P2 = {}

P2.UPGRADES = {
    { key = "pc", name = "主机配置", icon = "icons/cafe/pc.jpg", maxLv = 4,
      labels = { "老旧主机", "主流独显", "电竞高配", "旗舰水冷" },
      costs = { 0, 12000, 32000, 68000 },
      desc = "决定可运行大作与开黑满意，旧机日耗4%维修费。" },
    { key = "monitor", name = "显示器刷新", icon = "icons/cafe/monitor.jpg", maxLv = 3,
      labels = { "60Hz普屏", "144Hz高刷", "240Hz曲面" },
      costs = { 0, 8000, 24000 },
      desc = "提升电竞区客单价，减少画面撕裂差评。" },
    { key = "periph", name = "外设套装", icon = "icons/cafe/periph.jpg", maxLv = 3,
      labels = { "杂牌键鼠", "品牌外设", "客制电竞" },
      costs = { 0, 5000, 15000 },
      desc = "机械轴手感提满意，品牌外设更耐造。" },
    { key = "chair", name = "网吧座椅", icon = "icons/cafe/chair.jpg", maxLv = 3,
      labels = { "塑料硬凳", "人体工学网椅", "真皮电竞椅" },
      costs = { 0, 6500, 18000 },
      desc = "大幅提升搬砖与包夜客留存及好评。" },
    { key = "ac", name = "中央空调", icon = "icons/cafe/ac.jpg", maxLv = 2,
      labels = { "老化挂机", "新风中央空调" },
      costs = { 0, 9500 },
      desc = "消除闷热投诉，提升全天客流转化。" },
    { key = "net", name = "专线网络", icon = "icons/cafe/report.jpg", maxLv = 3,
      labels = { "100M宽带", "500M双线", "千兆游戏加速" },
      costs = { 0, 6000, 19000 },
      desc = "高峰期零丢包，解锁主播客群入驻。" },
    { key = "diskless", name = "无盘还原", icon = "icons/cafe/diskless.jpg", maxLv = 2,
      labels = { "传统单机硬盘", "云无盘+自动还原" },
      costs = { 0, 7500 },
      desc = "维修费降60%，告别中毒与卡顿。" },
    { key = "expand", name = "扩租铺面", icon = "icons/cafe/branch.jpg", maxLv = 2,
      labels = { "28机老店", "双铺打通(52机)" },
      costs = { 0, 55000 },
      desc = "打通隔壁扩建，机位 28 增至 52 台。" },
}

P2.ZONES = {
    { key = "fiveStack", name = "五连坐开黑房", cost = 14000, capBonus = 5, icon = "icons/cafe/periph.jpg",
      desc = "解锁高价开黑包房，晚间周末必满座。" },
    { key = "stream", name = "隔音直播间", cost = 18000, capBonus = 2, icon = "icons/cafe/stream.jpg",
      desc = "吸引主播常驻，每日赠曝光与星级。" },
    { key = "lounge", name = "洗漱休息区", cost = 9000, capBonus = 0, icon = "icons/cafe/lounge.jpg",
      desc = "供热水洗漱与存包，包夜客流+25%。" },
    { key = "bar", name = "精品水吧台", cost = 11000, capBonus = 0, icon = "icons/cafe/bar.jpg",
      desc = "水吧零食简餐销量+45%，毛利翻倍！" },
}

P2.STAFF_CANDIDATES = {
    { id = "suwanqing_mgr", name = "苏晚晴(主管)", role = "前台主管", wage = 120, skill = 96, icon = "portraits/npc_suwanqing.png",
      desc = "前台大管家，可开水吧自动补货并代收90%收银。" },
    { id = "xiaoliu_mgr", name = "小刘(店长)", role = "店长/夜班", wage = 160, skill = 92, icon = "portraits/npc_xiaoliu.png",
      desc = "高忠诚挡下全额代收并处理噪音投诉，绝不私吞账。" },
    { id = "clerk_a", name = "前台收银小陈", role = "白班网管", wage = 120, skill = 78, icon = "icons/nav_staff.png",
      desc = "稳妥勤快，提升白班接待与核验。" },
    { id = "tech_b", name = "硬件维修老张", role = "驻店技术", wage = 150, skill = 88, icon = "icons/cafe/desk.jpg",
      desc = "旧机故障率-50%，省外包修机费。" },
    { id = "barista_c", name = "水吧妹小晴", role = "水吧调饮", wage = 135, skill = 85, icon = "icons/cafe/bar.jpg",
      desc = "水吧效率暴涨，日增20%饮品简餐。" },
    { id = "guard_d", name = "夜班保安大周", role = "夜班治安", wage = 140, skill = 84, icon = "icons/game_raid.png",
      desc = "震慑闹事、偷外设与恶意差评混混。" },
}

P2.BAR_GOODS = {
    { key = "drinks",  name = "冷饮批发箱", batch = 25, cost = 55,  sell = 5.5, icon = "icons/item_cola.png",
      desc = "补25瓶冷饮（进¥2.2/瓶，高毛利）。" },
    { key = "noodles", name = "泡面火腿箱", batch = 20, cost = 70,  sell = 8.5, icon = "icons/cafe/noodles.jpg",
      desc = "补20份夜宵面（进¥3.5/份，刚需）。" },
    { key = "meals",   name = "现炒简餐包", batch = 15, cost = 110, sell = 16,  icon = "icons/item_rice.png",
      desc = "补15份炒饭猪脚饭，提开黑评分。" },
}

P2.MARKETING = {
    { id = "license", name = "正版游戏特权", cost = 2800, days = 15, icon = "icons/game_dungeon.png",
      desc = "15天正版特权，涨好评且免版权罚款。" },
    { id = "promo_recharge", name = "充100送30会员活动", cost = 0, days = 7, icon = "icons/cash.png",
      desc = "速回笼现金流，赠送30%计入会员负债。" },
    { id = "promo_night", name = "通宵搬砖包夜券", cost = 800, days = 7, icon = "icons/cafe/lounge.jpg",
      desc = "定向补夜场，7天上座+18%引搬砖党。" },
    { id = "promo_local", name = "同城校园赛推广", cost = 2200, days = 10, icon = "icons/cafe/medal.jpg",
      desc = "口碑日+0.08★，反制对门1元价格战！" },
}

P2.EXPANSIONS = {
    { id = "branch", name = "开设连锁分店", cost = 180000, maxCount = 5, icon = "icons/cafe/branch.jpg",
      desc = "每家分店日收¥1,800+；5家达连锁结局！" },
    { id = "hotel", name = "升级电竞酒店楼层", cost = 220000, once = true, icon = "icons/cafe/lounge.jpg",
      desc = "改建楼上主题房，日净利+¥2,400！" },
    { id = "studio_b", name = "合规代练训练基地", cost = 120000, once = true, icon = "icons/cafe/studio.jpg",
      desc = "正规化并入网吧，每日分红 ¥1,100。" },
    { id = "team", name = "组建极速电竞战队", cost = 135000, once = true, icon = "icons/cafe/periph.jpg",
      desc = "征战城市联赛！赢3场达战队老板结局。" },
}

P2.CHECKIN_REWARDS = {
    { day = 1, label = "开机礼包", cash = 80 },
    { day = 2, label = "水吧补货", cash = 110 },
    { day = 3, label = "老客补贴", cash = 140 },
    { day = 4, label = "口碑宣发", cash = 170, rep = 0.05 },
    { day = 5, label = "硬件保养", cash = 200 },
    { day = 6, label = "周末备战", cash = 240 },
    { day = 7, label = "盛典补给", cash = 320, rep = 0.08 },
}

P2.ACHIEVEMENTS = {
    { id = "first_pot",   name = "第一桶金",     desc = "第一阶段累积总资产突破 ¥1,000" },
    { id = "survivor_10", name = "网吧老油条",   desc = "在挂壁篇生存满 10 天" },
    { id = "big_red",     name = "摸到大红",     desc = "在《禁区撤离》中摸出高价值大红物资" },
    { id = "studio_boss", name = "包厢工头",     desc = "拉齐3名好感≥85铁杆小弟包下网吧VIP包厢开启打金工作室" },
    { id = "new_boss",    name = "翻身当老板",   desc = "完成极速网吧盘店正式翻身当老板" },
    { id = "clean_house", name = "五星口碑标杆", desc = "店铺点评星级达到 4.5★ 以上" },
    { id = "rival_win",   name = "守住一条街",   desc = "正面击退对门连锁电竞馆攻势" },
    { id = "ending_any",  name = "网吧传奇",     desc = "达成任意一条二阶段结局分支" },
}

P2.HARDWARE_BOXES = {
    {
        id = "diy_box",
        name = "二手散件整批",
        cost = 1200,
        icon = "gear/gear_box_diy.png",
        desc = "整批散件外设，先验货再装机或折现",
        pool = {
            { w = 40, tier = "normal", name = "铜牌电源散件", sellCash = 880,  icon = "gear/gear_cooler.png", desc = "折现 ¥880" },
            { w = 30, tier = "good",   name = "高刷备件屏",   sellCash = 1200, upgradeKey = "monitor", upgradeName = "显示器", icon = "gear/gear_monitor.png", desc = "可直升显示器或卖 ¥1,200" },
            { w = 20, tier = "good",   name = "准新轴体套",   sellCash = 1320, upgradeKey = "periph",  upgradeName = "外设套装", icon = "gear/gear_keyboard.png", desc = "可直升外设或卖 ¥1,320" },
            { w = 10, tier = "rare",   name = "水冷主力箱",   sellCash = 1700, upgradeKey = "pc",      upgradeName = "主机配置", icon = "gear/gear_gpu_pro.png", desc = "直升主机+1级或卖 ¥1,700" },
        },
    },
    {
        id = "gpu_box",
        name = "二手显卡整批",
        cost = 4500,
        icon = "gear/gear_box_gpu.png",
        desc = "高阶硬件批发包，先验成色再入手",
        pool = {
            { w = 38, tier = "normal", name = "翻新亮机卡批", sellCash = 3350, icon = "gear/gear_cooler.png", desc = "折现 ¥3,350" },
            { w = 30, tier = "good",   name = "成色独显套",   sellCash = 4450, upgradeKey = "pc",      upgradeName = "主机配置", icon = "gear/gear_gpu_pro.png", desc = "直升主机或卖 ¥4,450" },
            { w = 20, tier = "good",   name = "原封曲面高刷", sellCash = 4900, upgradeKey = "monitor", upgradeName = "显示器", icon = "gear/gear_monitor.png", desc = "直升显示器或卖 ¥4,900" },
            { w = 12, tier = "rare",   name = "旗舰水冷整机", sellCash = 6100, upgradeKey = "pc",      upgradeName = "主机配置", icon = "gear/gear_box_vault.png", desc = "直升主机或变现 ¥6,100" },
        },
    },
}

P2.RIVAL_ACTIONS = {
    { id = "member_coupon", name = "夜宵会员礼", cost = 800, icon = "icons/cafe/noodles.jpg",
      threatCut = 12, counterAdd = 1, clearsPriceWar = true, repGain = 0.03, desc = "送宵夜券稳客破价格战" },
    { id = "esports_show",  name = "主播表演赛", cost = 1800, icon = "icons/cafe/periph.jpg",
      threatCut = 18, counterAdd = 1, clearsReview = true, repGain = 0.08, desc = "用实况人气压制水军差评" },
    { id = "license_banner", name = "正版合规宣", cost = 1200, icon = "icons/cafe/skill.jpg",
      threatCut = 15, counterAdd = 1, repGain = 0.05, desc = "商圈联合公示稳住口碑" },
    { id = "acquire_rival", name = "收购星耀馆", cost = 68000, icon = "icons/cafe/studio.jpg",
      reqThreatMax = 25, reqCounterMin = 3, desc = "威胁≤25且击退≥3次后吞并" },
}

P2.TEAM_TACTICS = {
    { id = "rush",   name = "快攻抢节奏", winBonus = 0.06, icon = "icons/cafe/periph.jpg",  desc = "前期强开压节奏" },
    { id = "steady", name = "稳健控资源", winBonus = 0.08, icon = "icons/cafe/skill.jpg", desc = "运营控龙少失误" },
    { id = "carry",  name = "双核拖后期", winBonus = 0.10, icon = "icons/cafe/medal.jpg",     desc = "保核翻盘致胜" },
}

return P2
