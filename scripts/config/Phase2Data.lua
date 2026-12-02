-- ============================================================================
-- Phase2Data: 二阶段老板篇硬件/空间/员工/水吧/营销/对手/扩张/签到/成就
--   * 严格合规：不含任何涉赌词汇与转盘玩法
-- ============================================================================
local P2 = {}

P2.UPGRADES = {
    { key = "pc", name = "主机配置", icon = "icons/nav_work.png", maxLv = 4,
      labels = { "老旧主机", "主流独显", "电竞高配", "旗舰水冷" },
      costs = { 0, 12000, 32000, 68000 },
      desc = "决定能跑的热门大作与开黑团满意度，老旧机器每日有4%故障维修费。" },
    { key = "monitor", name = "显示器刷新", icon = "icons/seat_cnt.png", maxLv = 3,
      labels = { "60Hz普屏", "144Hz高刷", "240Hz曲面" },
      costs = { 0, 8000, 24000 },
      desc = "提升电竞区溢价能力与客单价，减少画面撕裂差评。" },
    { key = "periph", name = "外设套装", icon = "icons/game_moba.png", maxLv = 3,
      labels = { "杂牌键鼠", "品牌外设", "客制电竞" },
      costs = { 0, 5000, 15000 },
      desc = "机械轴手感拉满满意度，品牌外设更耐砸、损耗更低。" },
    { key = "chair", name = "网吧座椅", icon = "icons/nav_seat.png", maxLv = 3,
      labels = { "塑料硬凳", "人体工学网椅", "真皮电竞椅" },
      costs = { 0, 6500, 18000 },
      desc = "大幅提升搬砖党与包夜客留存率与长时间坐姿好评。" },
    { key = "ac", name = "中央空调", icon = "icons/item_water.png", maxLv = 2,
      labels = { "老化挂机", "新风中央空调" },
      costs = { 0, 9500 },
      desc = "消除闷热与烟味投诉，提升全天客流转化。" },
    { key = "net", name = "专线网络", icon = "icons/market.png", maxLv = 3,
      labels = { "100M宽带", "500M双线", "千兆游戏加速" },
      costs = { 0, 6000, 19000 },
      desc = "高峰期零丢包，解锁主播客群入驻。" },
    { key = "diskless", name = "无盘还原", icon = "icons/game_account.png", maxLv = 1,
      labels = { "传统单机硬盘", "云无盘+自动还原" },
      costs = { 0, 7500 },
      desc = "每日设备维修成本降低60%，告别中毒与卡顿投诉。" },
    { key = "expand", name = "扩租铺面", icon = "icons/nav_shop.png", maxLv = 1,
      labels = { "28机老店", "双铺打通(52机)" },
      costs = { 0, 55000 },
      desc = "租下隔壁空铺打通扩建，座位数从28台增至52台！" },
}

P2.ZONES = {
    { key = "fiveStack", name = "五连坐开黑房", cost = 14000, capBonus = 5, icon = "icons/game_moba.png",
      desc = "解锁高客单价开黑团包房，晚上与周末必满座。" },
    { key = "stream", name = "隔音直播间", cost = 18000, capBonus = 2, icon = "icons/game_companion.png",
      desc = "吸纳游戏主播常驻，每天额外带来免费店铺曝光与星级提升。" },
    { key = "lounge", name = "洗漱休息区", cost = 9000, capBonus = 0, icon = "icons/nav_sleep.png",
      desc = "给通宵搬砖党提供热水洗漱与存包柜，包夜客流+25%。" },
    { key = "bar", name = "精品水吧台", cost = 11000, capBonus = 0, icon = "icons/nav_bar.png",
      desc = "水吧零食简餐销量+45%，毛利翻倍！" },
}

P2.STAFF_CANDIDATES = {
    { id = "xiaoliu_mgr", name = "小刘(老相识)", role = "店长/夜班", wage = 160, skill = 92, icon = "portraits/npc_xiaoliu.png",
      desc = "忠诚度极高，能挡下90%未成年与闹事隐患，绝不私吞水吧钱。" },
    { id = "clerk_a", name = "前台收银小陈", role = "白班网管", wage = 120, skill = 78, icon = "icons/nav_staff.png",
      desc = "稳妥勤快，提升白天接待效率并协助核验身份证。" },
    { id = "tech_b", name = "硬件维修老张", role = "驻店技术", wage = 150, skill = 88, icon = "icons/nav_upgrade.png",
      desc = "老机器故障率立减50%，修机不用再等外包。" },
    { id = "barista_c", name = "水吧妹小晴", role = "水吧调饮", wage = 135, skill = 85, icon = "icons/nav_bar.png",
      desc = "水吧售卖速度与好评暴涨，每天额外多卖20%饮品简餐。" },
    { id = "guard_d", name = "夜班保安大周", role = "夜班治安", wage = 140, skill = 84, icon = "icons/game_raid.png",
      desc = "震慑醉酒闹事、偷外设与对门派来刷差评的混混。" },
}

P2.BAR_GOODS = {
    { key = "drinks",  name = "冷饮批发箱", batch = 25, cost = 55,  sell = 5.5, icon = "icons/item_cola.png",
      desc = "补货 25 瓶快乐水/功能饮，单瓶进价 ¥2.2，毛利近 60%。" },
    { key = "noodles", name = "泡面火腿箱", batch = 20, cost = 70,  sell = 8.5, icon = "icons/item_noodle_egg.png",
      desc = "补货 20 份夜宵泡面套餐，进价 ¥3.5，夜场刚需暴利。" },
    { key = "meals",   name = "现炒简餐包", batch = 15, cost = 110, sell = 16,  icon = "icons/item_rice.png",
      desc = "补货 15 份热食炒饭猪脚饭，提升打工人与开黑团评分。" },
}

P2.MARKETING = {
    { id = "license", name = "正版游戏特权", cost = 2800, days = 15, icon = "icons/game_dungeon.png",
      desc = "购入15天网吧正版特权包：开黑团与好评暴涨，彻底杜绝版权检查罚款。" },
    { id = "promo_recharge", name = "充100送30会员活动", cost = 0, days = 7, icon = "icons/cash.png",
      desc = "立即吸引大波充值预付现金缓解资金链，但赠送的30%会记入会员负债。" },
    { id = "promo_night", name = "通宵搬砖包夜券", cost = 800, days = 7, icon = "icons/nav_sleep.png",
      desc = "定向补贴夜场客流，未来7天上座率+18%，特别受搬砖党欢迎。" },
    { id = "promo_local", name = "同城校园赛推广", cost = 2200, days = 10, icon = "icons/achieve.png",
      desc = "口碑每日额外+0.08★，有效反制对门连锁电竞馆的1元低价攻势！" },
}

P2.EXPANSIONS = {
    { id = "branch", name = "开设连锁分店", cost = 120000, maxCount = 5, icon = "icons/nav_shop.png",
      desc = "每多开 1 家分店每天稳定回款 ¥1,800+；开满 5 家店达成「连锁大老板」结局！" },
    { id = "hotel", name = "升级电竞酒店楼层", cost = 150000, once = true, icon = "icons/nav_sleep.png",
      desc = "承接楼上两层做电竞主题房，日均高净利+¥2,400，反抢对手包夜客！" },
    { id = "studio_b", name = "合规代练训练基地", cost = 85000, once = true, icon = "icons/studio.png",
      desc = "将昔日搬砖小工作室正规化并入网吧体系，每天稳定分红 ¥1,100。" },
    { id = "team", name = "组建极速电竞战队", cost = 95000, once = true, icon = "icons/game_moba.png",
      desc = "招募青训打城市联赛！每打赢3场城市赛可冲击「电竞战队老板」结局。" },
}

P2.CHECKIN_REWARDS = {
    { day = 1, label = "开机礼包", cash = 380 },
    { day = 2, label = "水吧补货", cash = 520 },
    { day = 3, label = "老客补贴", cash = 680 },
    { day = 4, label = "口碑宣发", cash = 880, rep = 0.08 },
    { day = 5, label = "硬件保养", cash = 1100 },
    { day = 6, label = "周末备战", cash = 1400 },
    { day = 7, label = "盛典补给", cash = 2200, rep = 0.12 },
}

P2.ACHIEVEMENTS = {
    { id = "first_pot",   name = "第一桶金",     desc = "第一阶段累积总资产突破 ¥1,000" },
    { id = "survivor_10", name = "网吧老油条",   desc = "在挂壁篇生存满 10 天" },
    { id = "big_red",     name = "摸到大红",     desc = "在《禁区撤离》中摸出高价值大红物资" },
    { id = "studio_boss", name = "小包工头",     desc = "解锁 Ch3 城中村工作室并购置第1台二手机" },
    { id = "new_boss",    name = "翻身当老板",   desc = "完成 Ch4 盘店正式接手极速网吧" },
    { id = "clean_house", name = "五星口碑标杆", desc = "店铺点评星级达到 4.5★ 以上" },
    { id = "rival_win",   name = "守住一条街",   desc = "正面击退对门连锁电竞馆两次攻势" },
    { id = "ending_any",  name = "网吧传奇",     desc = "达成任意一条二阶段结局分支" },
}

return P2
