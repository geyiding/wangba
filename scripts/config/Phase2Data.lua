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
    { key = "net", name = "专线网络", icon = "icons/cafe/net.jpg", maxLv = 3,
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
    { key = "fiveStack", name = "五连坐开黑房", cost = 14000, capBonus = 5, icon = "icons/cafe/zone_fivestack.jpg",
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
    { key = "drinks",  name = "冷饮批发箱", batch = 25, cost = 55,  sell = 5.5, icon = "icons/cafe/shop_drinks.jpg",
      desc = "补25瓶冷饮（进¥2.2/瓶，高毛利）。" },
    { key = "noodles", name = "泡面火腿箱", batch = 20, cost = 70,  sell = 8.5, icon = "icons/cafe/noodles.jpg",
      desc = "补20份夜宵面（进¥3.5/份，刚需）。" },
    { key = "meals",   name = "现炒简餐包", batch = 15, cost = 110, sell = 16,  icon = "icons/cafe/shop_meals.jpg",
      desc = "补15份炒饭猪脚饭，提开黑评分。" },
}

P2.MARKETING = {
    { id = "license", name = "正版游戏特权", cost = 2800, days = 15, icon = "icons/cafe/mkt_license.jpg",
      desc = "15天正版特权，涨好评且免版权罚款。" },
    { id = "promo_recharge", name = "充100送30会员活动", cost = 0, days = 7, icon = "icons/cafe/mkt_recharge.jpg",
      desc = "速回笼现金流，赠送30%计入会员负债。" },
    { id = "promo_night", name = "通宵搬砖包夜券", cost = 800, days = 7, icon = "icons/cafe/mkt_night.jpg",
      desc = "定向补夜场，7天上座+18%引搬砖党。" },
    { id = "promo_local", name = "同城电竞联赛推广", cost = 2200, days = 10, icon = "icons/cafe/mkt_campus.jpg",
      desc = "口碑日+0.08★，反制对门1元价格战！" },
}

P2.EXPANSIONS = {
    { id = "branch", name = "开设连锁分店", cost = 180000, maxCount = 5, icon = "icons/cafe/branch.jpg",
      desc = "每家分店日收¥1,800+；5家达连锁结局！" },
    { id = "hotel", name = "升级电竞酒店楼层", cost = 220000, once = true, icon = "icons/cafe/exp_hotel.jpg",
      desc = "改建楼上主题房，日净利+¥2,400！" },
    { id = "studio_b", name = "合规代练训练基地", cost = 120000, once = true, icon = "icons/cafe/studio.jpg",
      desc = "正规化并入网吧，每日分红 ¥1,100。" },
    { id = "team", name = "组建职业电竞俱乐部", cost = 135000, once = true, icon = "icons/cafe/exp_team.jpg",
      desc = "签5人主力冲全球总决赛，夺冠反哺网吧！" },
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
    { id = "esports_show",  name = "主播表演赛", cost = 1800, icon = "icons/cafe/rival_show.jpg",
      threatCut = 18, counterAdd = 1, clearsReview = true, repGain = 0.08, desc = "用实况人气压制水军差评" },
    { id = "license_banner", name = "正版合规宣", cost = 1200, icon = "icons/cafe/rival_banner.jpg",
      threatCut = 15, counterAdd = 1, repGain = 0.05, desc = "商圈联合公示稳住口碑" },
    { id = "acquire_rival", name = "收购星耀馆", cost = 68000, icon = "icons/cafe/rival_acquire.jpg",
      reqThreatMax = 25, reqCounterMin = 3, desc = "威胁≤25且击退≥3次后吞并" },
}

P2.TEAM_TACTICS = {
    {
        id = "rush", name = "快攻冲阵", winBonus = 0,
        beats = "carry", losesTo = "steady", counterTip = "克双核后期",
        icon = "icons/cafe/tactic_rush.jpg", desc = "前期强开打节奏，克双核怕稳健",
    },
    {
        id = "steady", name = "稳健控龙", winBonus = 0,
        beats = "rush", losesTo = "carry", counterTip = "克快攻冲阵",
        icon = "icons/cafe/tactic_steady.jpg", desc = "运营控资源稳防守，克冲阵怕后期",
    },
    {
        id = "carry", name = "双核后期", winBonus = 0,
        beats = "steady", losesTo = "rush", counterTip = "克稳健控龙",
        icon = "icons/cafe/tactic_carry.jpg", desc = "保双C拖三件套，克稳健怕快攻",
    },
}

-- 职业联赛 5 天轮换版本（直接影响版本契合度与禁版本T0价值）
P2.PRO_PATCHES = {
    { id = "v142_rush",   ver = "v14.2", name = "野核冲阵版", favorTactic = "rush",   tip = "冲阵体系胜率+6%" },
    { id = "v146_steady", ver = "v14.6", name = "运营控龙版", favorTactic = "steady", tip = "控龙体系胜率+6%" },
    { id = "v149_carry",  ver = "v14.9", name = "双核后期版", favorTactic = "carry",  tip = "双核体系胜率+6%" },
}

-- 赛前第一步：针对性 Ban 位（3 选 1）
P2.PRO_BANS = {
    { id = "ban_core",    name = "封敌核心", short = "封核心", bonus = 0.07, desc = "按死敌队王牌绝活" },
    { id = "ban_meta",    name = "禁版本T0", short = "禁T0",   bonus = 0.04, metaBonus = 0.09, desc = "拆敌版本强势套路" },
    { id = "ban_protect", name = "保我绝活", short = "保绝活", bonus = 0.05, formSave = true, desc = "打顺手且减半损耗" },
}

-- ============================================================================
-- 职业电竞俱乐部系统数据（5人×4阶双轨养成 + 特训 + 4座设施 + 5级多轮赛制）
-- ============================================================================
P2.PRO_ROLES = {
    { id = "top", name = "上单", short = "上" },
    { id = "jg",  name = "打野", short = "野" },
    { id = "mid", name = "中单", short = "中" },
    { id = "adc", name = "射手", short = "AD" },
    { id = "sup", name = "辅助", short = "辅" },
}

P2.PRO_TIER_NAMES = { "网吧青训", "城市主力", "顶级明星", "世界传奇" }
P2.PRO_BUDDY_TITLES = { "青训", "新星", "全明星", "传奇" }
P2.PRO_TRAIN_COSTS = { 15000, 40000, 95000, 200000, 420000 }
P2.PRO_TIER_UPGRADE_COSTS = { [2] = 72000, [3] = 250000, [4] = 620000 }

P2.PRO_PLAYERS = {
    -- T1: 网吧青训（建队自动签约，一阶段老熟人可“破境”一路打到世界传奇）
    { id = "top_t1", role = "top", tier = 1, name = "大鹏",     trait = "铁血抗压", icon = "portraits/buddy_dapeng.png", cost = 0,      wage = 220,  power = 380,  buddyKey = "dapeng" },
    { id = "jg_t1",  role = "jg",  tier = 1, name = "阿杰",     trait = "节奏野核", icon = "portraits/buddy_ajie.png",   cost = 0,      wage = 220,  power = 400,  buddyKey = "ajie" },
    { id = "mid_t1", role = "mid", tier = 1, name = "K神",      trait = "大心脏",   icon = "portraits/npc_kshen.png",    cost = 0,      wage = 260,  power = 430,  npcKey = "kshen" },
    { id = "adc_t1", role = "adc", tier = 1, name = "小雅",     trait = "精准走A",  icon = "portraits/buddy_xiaoya.png", cost = 0,      wage = 220,  power = 380,  buddyKey = "xiaoya" },
    { id = "sup_t1", role = "sup", tier = 1, name = "强哥",     trait = "老将指挥", icon = "portraits/npc_qiangge.png",  cost = 0,      wage = 220,  power = 370,  npcKey = "qiangge" },

    -- T2: 城市主力（¥6.8万 ~ ¥8.5万）
    { id = "top_t2", role = "top", tier = 2, name = "铁柱重装", trait = "开团重装", icon = "portraits/patron_01.png",    cost = 68000,  wage = 580,  power = 820 },
    { id = "jg_t2",  role = "jg",  tier = 2, name = "风行野王", trait = "控图嗅觉", icon = "portraits/patron_02.png",    cost = 76000,  wage = 600,  power = 860 },
    { id = "mid_t2", role = "mid", tier = 2, name = "夜影法王", trait = "游走抓边", icon = "portraits/patron_03.png",    cost = 85000,  wage = 640,  power = 900 },
    { id = "adc_t2", role = "adc", tier = 2, name = "阿飞暴走", trait = "激进对线", icon = "portraits/patron_04.png",    cost = 78000,  wage = 620,  power = 870 },
    { id = "sup_t2", role = "sup", tier = 2, name = "稳手指挥", trait = "视野压制", icon = "portraits/patron_05.png",    cost = 68000,  wage = 560,  power = 810 },

    -- T3: 顶级明星（¥23万 ~ ¥29万）
    { id = "top_t3", role = "top", tier = 3, name = "剑魔尊者", trait = "线杀霸主", icon = "portraits/boss_01.png",      cost = 230000, wage = 1420, power = 1520 },
    { id = "jg_t3",  role = "jg",  tier = 3, name = "极光猎手", trait = "绝境抢龙", icon = "portraits/boss_02.png",      cost = 260000, wage = 1500, power = 1590 },
    { id = "mid_t3", role = "mid", tier = 3, name = "苍穹中王", trait = "团战法神", icon = "portraits/boss_03.png",      cost = 290000, wage = 1650, power = 1660 },
    { id = "adc_t3", role = "adc", tier = 3, name = "零点神射", trait = "团战收割", icon = "portraits/boss_04.png",      cost = 270000, wage = 1550, power = 1620 },
    { id = "sup_t3", role = "sup", tier = 3, name = "天枢辅核", trait = "神钩先手", icon = "portraits/boss_05.png",      cost = 235000, wage = 1400, power = 1510 },

    -- T4: 世界传奇（¥58万 ~ ¥76万）
    { id = "top_t4", role = "top", tier = 4, name = "孤城霸主", trait = "一打二神", icon = "portraits/boss_06.png",      cost = 580000, wage = 3200, power = 2360 },
    { id = "jg_t4",  role = "jg",  tier = 4, name = "裂空神野", trait = "全域窒息", icon = "portraits/boss_07.png",      cost = 660000, wage = 3400, power = 2440 },
    { id = "mid_t4", role = "mid", tier = 4, name = "不朽大魔王", trait = "五冠传奇", icon = "portraits/boss_08.png",    cost = 760000, wage = 3700, power = 2560 },
    { id = "adc_t4", role = "adc", tier = 4, name = "星陨枪神", trait = "输出机器", icon = "portraits/life_01.png",      cost = 680000, wage = 3500, power = 2480 },
    { id = "sup_t4", role = "sup", tier = 4, name = "圣光舵手", trait = "开团铁闸", icon = "portraits/life_02.png",      cost = 590000, wage = 3200, power = 2340 },
}

P2.CLUB_FACILITIES = {
    {
        id = "training", name = "战术训练室", icon = "icons/cafe/exp_train.jpg", maxLv = 5,
        costs = { 40000, 95000, 190000, 360000, 680000 },
        powers = { 220, 480, 820, 1250, 1800 },
        desc = "约训额外提默契，并大幅拉升战力",
    },
    {
        id = "coach", name = "顶级教练团", icon = "icons/cafe/exp_team.jpg", maxLv = 5,
        costs = { 50000, 120000, 240000, 450000, 820000 },
        powers = { 240, 520, 900, 1380, 1950 },
        winPerLv = 0.02,
        desc = "BP与临场指挥加成，大赛胜率+2%/级",
    },
    {
        id = "analyst", name = "数据分析室", icon = "icons/cafe/report_v2.jpg", maxLv = 5,
        costs = { 35000, 85000, 170000, 320000, 600000 },
        powers = { 180, 400, 700, 1080, 1550 },
        winPerLv = 0.015,
        desc = "拆解敌队绝活与BP，大赛胜率+1.5%/级",
    },
    {
        id = "recovery", name = "电竞理疗室", icon = "icons/cafe/lounge.jpg", maxLv = 5,
        costs = { 30000, 75000, 150000, 280000, 520000 },
        powers = { 160, 360, 640, 980, 1400 },
        prizePerLv = 0.08,
        desc = "理疗回状态、降损耗，奖金每级+8%",
    },
}

P2.PRO_LEAGUES = {
    {
        id = "netcafe", short = "网吧杯", name = "南城网吧杯", trophyTitle = "南城草根冠军",
        crest = "icons/cafe/crest_rival_low.png",
        rival = "雷霆网咖队", recPower = 2350, fee = 3000, prize = 22000,
        trafficMul = 1.06, priceMul = 1.00, sponsorDaily = 800, valBonus = 100000,
        isMajor = false,
        stages = {
            { name = "半决赛", rival = "能量饮网吧队", bo = 3, recPower = 1850, style = "rush",   aceRole = "jg",  stagePrize = 5000 },
            { name = "决赛",   rival = "雷霆网咖队", bo = 3, recPower = 2350, style = "steady", aceRole = "mid", stagePrize = 22000 },
        },
    },
    {
        id = "city", short = "城市赛", name = "城市争霸赛", trophyTitle = "南城城市冠军",
        crest = "icons/cafe/crest_rival_low.png",
        rival = "星耀电竞青训", recPower = 4800, fee = 12000, prize = 65000,
        trafficMul = 1.12, priceMul = 1.05, sponsorDaily = 2200, valBonus = 300000,
        isMajor = false,
        stages = {
            { name = "半决赛", rival = "青藤青年联队", bo = 3, recPower = 3800, style = "carry",  aceRole = "adc", stagePrize = 16000 },
            { name = "决赛",   rival = "星耀电竞青训", bo = 3, recPower = 4800, style = "rush",   aceRole = "mid", stagePrize = 65000 },
        },
    },
    {
        id = "provincial", short = "LDL", name = "发展联赛·LDL", trophyTitle = "LDL 联赛冠军",
        crest = "icons/cafe/crest_rival_low.png",
        rival = "江南飓风俱乐部", recPower = 9200, fee = 35000, prize = 180000,
        trafficMul = 1.18, priceMul = 1.10, sponsorDaily = 5500, valBonus = 800000,
        isMajor = false,
        stages = {
            { name = "八强战", rival = "海港风暴",       bo = 3, recPower = 6600, style = "steady", aceRole = "top", stagePrize = 32000 },
            { name = "半决赛", rival = "岭南猛虎二队",   bo = 3, recPower = 7800, style = "rush",   aceRole = "jg",  stagePrize = 48000 },
            { name = "总决赛", rival = "江南飓风俱乐部", bo = 5, recPower = 9200, style = "carry",  aceRole = "mid", stagePrize = 180000 },
        },
    },
    {
        id = "national", short = "银龙杯", name = "全国职业联赛·银龙杯", trophyTitle = "银龙杯·全国总冠军",
        crest = "icons/cafe/crest_rival_national.png",
        rival = "帝都皇朝战队", recPower = 17800, fee = 80000, prize = 580000,
        trafficMul = 1.28, priceMul = 1.20, sponsorDaily = 14000, valBonus = 2200000,
        isMajor = true,
        stages = {
            { name = "季后首轮", rival = "魔都骑士团",   bo = 5, recPower = 11500, style = "rush",   aceRole = "jg",  stagePrize = 80000 },
            { name = "四强战",   rival = "江东雄狮",     bo = 5, recPower = 13500, style = "steady", aceRole = "top", stagePrize = 110000 },
            { name = "胜者决赛", rival = "天府苍穹",     bo = 5, recPower = 15600, style = "carry",  aceRole = "adc", stagePrize = 150000 },
            { name = "总决赛",   rival = "帝都皇朝战队", bo = 5, recPower = 17800, style = "steady", aceRole = "mid", stagePrize = 580000 },
        },
    },
    {
        id = "worlds", short = "世界赛", name = "全球总决赛·召唤师杯", trophyTitle = "召唤师杯·世界总冠军",
        crest = "icons/cafe/crest_rival_worlds.png",
        rival = "首尔星辰王朝", recPower = 26800, fee = 180000, prize = 1600000,
        trafficMul = 1.40, priceMul = 1.32, sponsorDaily = 32000, valBonus = 4500000,
        isMajor = true,
        stages = {
            { name = "瑞士轮",   rival = "欧洲狂狮",     bo = 3, recPower = 19500, style = "rush",   aceRole = "sup", stagePrize = 180000 },
            { name = "全球八强", rival = "北美星云",     bo = 5, recPower = 21800, style = "carry",  aceRole = "adc", stagePrize = 260000 },
            { name = "半决赛",   rival = "LCK 二号种子", bo = 5, recPower = 24000, style = "steady", aceRole = "jg",  stagePrize = 380000 },
            { name = "总决赛",   rival = "首尔星辰王朝", bo = 5, recPower = 26800, style = "carry",  aceRole = "mid", stagePrize = 1600000 },
        },
    },
}

return P2
