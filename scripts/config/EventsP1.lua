-- ============================================================================
-- EventsP1: 第一阶段（挂壁篇）65 个随机事件与 NPC 剧情池
--   * 严格合规：不含涉赌词条，熬夜/抽烟/黑产/私服均带明确代价
-- ============================================================================
local EventsP1 = {}

-- 基础手工精编事件（25个高戏剧张力事件）
local CORE = {
    {
        id = "p1_outage", title = "全场断网", portrait = "portraits/npc_xiaoliu.png", minDay = 1, cd = 8,
        body = "网管小刘冲着电话那头电信客服破口大骂，大厅掉线一片哀嚎。",
        choices = {
            { label = "趴桌眯30分", fx = { en = 8, actStop = true }, toast = "趁断网小憩片刻，精力+8" },
            { label = "用手机热点顶", cost = 8, fx = { mo = -2 }, toast = "花¥8买流量包继续挂机" },
        },
    },
    {
        id = "p1_neighbor_cola", title = "邻座递冰可乐", portrait = "portraits/avatar_p1.png", minDay = 2, cd = 6,
        body = "旁边染黄毛的哥们刚爆了个稀有件，顺手拎出两罐冰可乐递过来：“兄弟，来一罐庆祝下？”",
        choices = {
            { label = "谢了，刚好解渴！", fx = { mo = 7, fu = 4, trust_laoli = 4 }, toast = "心情+7，饱腹+4" },
            { label = "专注刷图不耽误", fx = { en = -1, trust_xiaoliu = 2 }, toast = "客气摆手，继续盯屏幕" },
        },
    },
    {
        id = "p1_id_check", title = "文化执法夜查", portrait = "portraits/npc_xiaoliu.png", minDay = 2, cd = 10,
        body = "深夜制服执法人员进店核验身份证。你这几天没洗澡，对方忍不住多盯了你两眼。",
        cond = function(s) return s.p1.st.hy < 40 end,
        choices = {
            { label = "掏证配合", fx = { mo = -4 }, toast = "配合查验通过，就是有点社死" },
            { label = "洗把脸清醒", fx = { hy = 6, en = -2 }, toast = "去厕所冲了把脸，体面了些" },
        },
    },
    {
        id = "p1_found_card", title = "捡到一张网卡", portrait = "portraits/avatar_p1.png", minDay = 1, cd = 14,
        body = "机箱缝隙里卡着一张旧网卡，查了下里面居然还剩 ¥22 网费。",
        choices = {
            { label = "交给网管小刘", fx = { mo = 6, trust_xiaoliu = 12 }, toast = "小刘记你一个人情！信任+12" },
            { label = "悄悄充自己账上", fx = { cash = 22, mo = -2 }, toast = "省下 ¥22 网费，心里略微心虚" },
        },
    },
    {
        id = "p1_rain_no_baozi", title = "下雨没早摊", portrait = "portraits/avatar_p1.png", minDay = 2, cd = 7,
        body = "清晨窗外暴雨如注，楼下平时 ¥4 的包子铺今天干脆没出摊。",
        choices = {
            { label = "吧台买泡面(¥6)", cost = 6, fx = { fu = 30, mo = 2 }, toast = "贵2块也是热乎汤面" },
            { label = "先扛着喝口水", fx = { fu = -6, he = -1 }, toast = "省下 ¥6，肚子咕咕叫" },
        },
    },
    {
        id = "p1_hall_fight", title = "大厅打架报警", portrait = "portraits/npc_xiaoliu.png", minDay = 3, cd = 12,
        cond = function(s) return s.p1.seat == "hall" end,
        body = "两个开黑小伙因为抢蓝BUFF砸了键盘动起手来，小刘报警，全场停机查证。",
        choices = {
            { label = "帮小刘拉架", fx = { en = -8, trust_xiaoliu = 15, trust_laowang = 8 }, toast = "老王和小刘对你刮目相看" },
            { label = "躲角落看戏", fx = { mo = 4, actStop = true }, toast = "吃瓜半小时，开工被打断" },
        },
    },
    {
        id = "p1_laoli_borrow", title = "老李借钱", portrait = "portraits/npc_laoli.png", minDay = 4, cd = 15,
        body = "住网吧三年的老李搓着手蹭过来：“老弟，差 ¥100 凑包夜和晚饭，明天出金就还你！”",
        choices = {
            { label = "借他 ¥100", cost = 100, fx = { trust_laoli = 22, mo = 5 }, toast = "老李拍胸脯认你这个兄弟" },
            { label = "兜里比脸干净", fx = { trust_laoli = -4 }, toast = "自己都难，婉拒了老李" },
        },
    },
    {
        id = "p1_scam_pm", title = "高价收金私聊", portrait = "portraits/npc_abiao.png", minDay = 2, cd = 9,
        body = "游戏公屏突然有人私聊：“急收大量金币，¥2.4/万，信誉担保你先邮寄我立刻扫码！”",
        choices = {
            { label = "拉黑不理", fx = { mo = 3 }, toast = "天上不会掉馅饼，躲过一坑" },
            { label = "拼一把试2万", cond = function(s) return s.p1.gold >= 2 end,
              fx = { gold = -2, mo = -14 }, toast = "邮件刚发过去，对方秒把你拉黑了！" },
        },
    },
    {
        id = "p1_cervical_pop", title = "颈椎咔哒一声", portrait = "portraits/avatar_p1.png", minDay = 3, cd = 9,
        cond = function(s) return s.p1.continuousSitSlices >= 10 end,
        body = "连坐超 5 个小时没挪窝，一扭脖子“咔哒”发出一声脆响，肩颈发麻。",
        choices = {
            { label = "起身拉伸10分", fx = { en = 5, he = 3, cervical = -4, resetSit = true }, toast = "活动筋骨，颈椎负担减轻" },
            { label = "贴膏药继续肝", fx = { cervical = 8, mo = -3 }, toast = "硬顶着肝，颈椎劳损+8" },
        },
    },
    {
        id = "p1_smelly_neighbor", title = "邻座嫌弃眼神", portrait = "portraits/avatar_p1.png", minDay = 2, cd = 8,
        cond = function(s) return s.p1.st.hy < 30 end,
        body = "刚坐下的妹子偷偷捂住鼻子往旁边挪了一排，网管小刘也委婉朝你使眼色。",
        choices = {
            { label = "马上去洗个澡(¥35)", cost = 35, fx = { hy = 55, mo = 6 }, toast = "找青旅冲了澡，神清气爽" },
            { label = "厚着脸皮继续", fx = { mo = -8, trust_xiaoliu = -3 }, toast = "自尊心受挫，心情-8" },
        },
    },
    {
        id = "p1_rate_hike", title = "老顾客群骂涨价", portrait = "portraits/npc_laowang.png", minDay = 5, cd = 20,
        body = "网吧会员群突然炸了——老王嫌电费涨打算把大厅涨到 ¥5/h，老哥们集体抗议。",
        choices = {
            { label = "跟老王建议留包夜优惠", fx = { trust_laowang = 10, regularBonus = true }, toast = "老王认你当常客代表，给你开85折老客卡！" },
            { label = "默默继续搬砖", fx = { mo = -2 }, toast = "多赚点钱才是硬道理" },
        },
    },
    {
        id = "p1_mom_call", title = "妈来电话了", portrait = "portraits/npc_mom.png", minDay = 3, cd = 6,
        body = "手机震动，屏幕亮起“妈”。电话那头声音有点吵，估计还在择菜：“在外面吃得好吗？钱够花不？”",
        choices = {
            { label = "报喜不报忧", fx = { mo = 10, trust_mom = 5 }, toast = "挂了电话鼻子微酸，但更有干劲了" },
            { label = "转给妈 ¥200", cost = 200, fx = { mo = 18, trust_mom = 20, sentMom = 200 }, toast = "妈嘴上埋怨乱花钱，笑声比谁都甜" },
            { label = "借口在忙先挂", fx = { mo = -6, trust_mom = -5 }, toast = "不敢让家里听到网吧背景音" },
        },
    },
    {
        id = "p1_newgame_rush", title = "新游公测黄金周", portrait = "portraits/avatar_p1.png", minDay = 4, cd = 18,
        body = "某大厂新端游今日公测！老板和主播疯狂扫货，游戏币市价短线暴涨！",
        choices = {
            { label = "抓住窗口期全力搬", fx = { goldShock = 1.32, shockDays = 2, mo = 10 }, toast = "金价飙升！未来2天行情大涨32%" },
        },
    },
    {
        id = "p1_price_crash", title = "版本更新金价跳水", portrait = "portraits/avatar_p1.png", minDay = 4, cd = 16,
        body = "官方连夜砍掉热门副本金币产出并回收金币，市场恐慌抛售，金价骤降 25%。",
        choices = {
            { label = "先捂盘等反弹", fx = { goldShock = 0.75, shockDays = 2, mo = -6 }, toast = "短期金价承压25%，建议观望走势" },
        },
    },
    {
        id = "p1_ban_wave", title = "官方封号潮来袭", portrait = "portraits/npc_abiao.png", minDay = 6, cd = 18,
        body = "各路搬砖群哀鸿遍野：官方开启72小时严打同步器与多开号，封号率飙升 5 倍！",
        choices = {
            { label = "切单开稳妥保号", fx = { banWaveDays = 3, dualOff = true }, toast = "已切回单开模式，未来3天谨防封号" },
            { label = "顶风硬扛双开", fx = { banWaveDays = 3, mo = 4 }, toast = "未来3天封号风险×5，请勤出金！" },
        },
    },
    {
        id = "p1_qiangge_invite", title = "强哥招工进厂", portrait = "portraits/npc_qiangge.png", minDay = 7, cd = 16,
        body = "城中村工作室头子强哥抽着烟递来名片：“来我这干打金，保底 ¥120/天包吃住，就是金币归我。”",
        choices = {
            { label = "去干3天偷师多开", fx = { strongDays = 3, learnDual = true }, toast = "去强哥工作室干3天，学成「防封多开技巧」" },
            { label = "我只想给自己打工", fx = { mo = 4 }, toast = "谢绝996包身工，守住自由" },
        },
    },
    {
        id = "p1_abiao_bigorder", title = "阿彪介绍大单", portrait = "portraits/npc_abiao.png", minDay = 5, cd = 14,
        body = "阿彪发语音：“有个土豪要收大单，预付 ¥120 订金跑一趟长途代刷，敢不敢接？”",
        choices = {
            { label = "接单实打实肝出来", fx = { cash = 260, en = -28, trust_abiao = 10 }, toast = "连肝4小时交货，净赚 ¥260，阿彪信任+10" },
            { label = "最近状态差算了", fx = { en = 4 }, toast = "量力而行，稳字当头" },
        },
    },
    {
        id = "p1_laowang_talk", title = "老王叹气递茶", portrait = "portraits/npc_laowang.png", minDay = 3, cd = 12,
        body = "老王端着保温杯坐到你旁边：“干了快二十年网吧，腰快废了。小伙子好好攒钱，回头这 28 台机我便宜盘给你。”",
        choices = {
            { label = "认真打听盘店底价", fx = { trust_laowang = 12, mo = 8 }, toast = "老王信任+12！盘店谈判更有底气" },
            { label = "先干活慢慢攒", fx = { trust_laowang = 4, mo = 4 }, toast = "目标更清晰了" },
        },
    },
    {
        id = "p1_bosslady_dispatch", title = "老板娘派加急单", portrait = "portraits/npc_bosslady.png", minDay = 5, cd = 12,
        cond = function(s) return s.chapter >= 2 and s.p1.st.mo >= 45 end,
        body = "陪玩店老板娘消息秒弹：“有个老板车队缺个气氛组，打得好直接发大额打赏！”",
        choices = {
            { label = "立刻接单开麦", fx = { cash = 165, en = -18, mo = 6, trust_bosslady = 10 }, toast = "气氛拉满赚了 ¥165！" },
            { label = "嗓子哑了推掉", fx = { mo = -2 }, toast = "留好状态下次接" },
        },
    },
    {
        id = "p1_share_charger", title = "小刘借你快充头", portrait = "portraits/npc_xiaoliu.png", minDay = 2, cd = 10,
        body = "手机快关机了正发愁，小刘从吧台抽屉顺手扔过来个 65W 快充头：“用完还我啊。”",
        choices = {
            { label = "顺手请他喝瓶可乐(¥4)", cost = 4, fx = { mo = 8, trust_xiaoliu = 12 }, toast = "小刘笑嘻了：以后给你留靠窗好机位" },
            { label = "道谢记在心里", fx = { mo = 4, trust_xiaoliu = 4 }, toast = "有熟人照应真暖心" },
        },
    },
    {
        id = "p1_power_blink", title = "小区跳闸闪断", portrait = "portraits/avatar_p1.png", minDay = 4, cd = 12,
        body = "空调负载太高跳闸两秒，幸好机房UPS扛住了，但你角色差点卡在副本门口。",
        choices = {
            { label = "赶紧保命回城", fx = { en = -4, mo = 3 }, toast = "虚惊一场，稳稳落地" },
        },
    },
    {
        id = "p1_holiday_food", title = "宵夜摊收摊甩卖", portrait = "portraits/avatar_p1.png", minDay = 2, cd = 10,
        body = "凌晨三点楼下炒粉摊收摊前清仓：“最后两份蛋炒饭加烤肠，¥8 拿走！”",
        choices = {
            { label = "拿下！(¥8)", cost = 8, fx = { fu = 55, mo = 10, he = 2 }, toast = "¥8 吃出 ¥20 的幸福感！" },
            { label = "忍住不吃夜宵", fx = { mo = -2 }, toast = "省下 ¥8，咽了咽口水" },
        },
    },
    {
        id = "p1_keyboard_sticky", title = "借到别人泼过可乐的键盘", portrait = "portraits/avatar_p1.png", minDay = 1, cd = 10,
        cond = function(s) return s.p1.seat == "hall" end,
        body = "大厅这台机的空格键按下去黏糊糊回弹极慢，像刚倒过半罐冰红茶。",
        choices = {
            { label = "找小刘换一套备用", fx = { en = -2, trust_xiaoliu = 4 }, toast = "小刘给换了干净键盘" },
            { label = "纸巾擦擦凑合用", fx = { mo = -5, hy = -3 }, toast = "手感难受，心情-5" },
        },
    },
    {
        id = "p1_fever_warning", title = "凌晨低烧头痛", portrait = "portraits/avatar_p1.png", minDay = 3, cd = 10,
        cond = function(s) return s.p1.st.he < 32 end,
        body = "连着几天营养跟不上又熬夜，你额头滚烫、看屏幕出现重影。",
        choices = {
            { label = "去社区诊所开药(¥45)", cost = 45, fx = { he = 38, en = 10 }, toast = "输了液吃药好多了，健康+38" },
            { label = "灌瓶矿泉水硬撑", fx = { he = -6, mo = -6 }, toast = "拿身体换时间非常危险" },
        },
    },
    {
        id = "p1_regular_perk", title = "老顾客特权解锁", portrait = "portraits/npc_xiaoliu.png", minDay = 6, cd = 999,
        cond = function(s) return s.npcs.xiaoliu.trust >= 45 and not s.p1.regularBonus end,
        body = "小刘拍了拍你肩膀：“天天见你准时报到，老板发话给你按老顾客价：以后免一小时网费还能留窗边机！”",
        choices = {
            { label = "谢谢刘哥！", fx = { regularBonus = true, mo = 12 }, toast = "解锁「老顾客」身份：网费享受85折优惠！" },
        },
    },
}

-- 额外 40 个多样化日常情境事件（共凑齐 65 个一阶段事件池）
local FLAVORS = {
    { "p1_f01", "隔壁大哥打鼾如雷", "大半夜隔壁大叔在电竞椅上发出拖拉机般鼾声，整排都在侧目。", -4, 0, 0, 0 },
    { "p1_f02", "免费试喝新汽水", "门口推销员发试喝装冰镇汽水，你顺手领了一小罐。", 6, 4, 3, 0 },
    { "p1_f03", "系统自动弹窗更新", "打到Boss残血屏幕突然蓝屏重启更新，心态差点崩了。", -6, -2, 0, 0 },
    { "p1_f04", "老哥炫耀极品掉落", "对面位子兄弟激动手舞足蹈：“出金了！”网吧充满欢呼气味。", 4, 0, 0, 0 },
    { "p1_f05", "厕所没纸尴尬瞬间", "去洗手间发现隔间空空如也，还好兜里常备半包小纸巾。", 2, 0, 0, 3 },
    { "p1_f06", "空调滴水砸后颈", "头顶老旧挂机突然滴下来两滴冰凉冷凝水，瞬间清醒。", -2, 4, 0, 0 },
    { "p1_f07", "二手耳机左耳没声", "公用耳机左声道偶尔沙沙响，拍了两巴掌又神奇恢复了。", -3, 0, 0, 0 },
    { "p1_f08", "街边流浪橘猫蹭腿", "出门透气时网吧台阶蹲着只胖橘，撸了两把解压不少。", 8, 2, 0, 0 },
    { "p1_f09", "老板娘夸你音色稳", "老板娘在群里点名表扬：“这小伙不炸麦不鸽单，下次优先派！”", 10, 0, 0, 0 },
    { "p1_f10", "热心玩家免费带过图", "随机匹配到个满配大佬顺手把你带过困难本，省半小时体力。", 8, 5, 0, 12 },
    { "p1_f11", "电脑主机风扇狂啸", "机箱里灰太厚风扇像战斗机起飞，脚踢了一下反而安静了。", -2, -2, 0, 0 },
    { "p1_f12", "夜宵烤冷面香味", "邻桌端回来一盒加蛋加芝士烤冷面，整排人都看饿了。", -3, 0, -8, 0 },
    { "p1_f13", "网管大扫除洒柠檬水", "保洁阿姨早上拖地倒了点柠檬清香剂，机房空气一下清爽许多。", 5, 0, 0, 6 },
    { "p1_f14", "手机推送励志短视频", "刷到别人从小摊做到连锁的视频，你攥紧了鼠标。", 7, 3, 0, 0 },
    { "p1_f15", "深夜暴雨拍玻璃", "窗外霓虹在水洼里拉成条形光斑，莫名有种赛博安全感。", 6, 2, 0, 0 },
    { "p1_f16", "椅子液压杆轻微晃动", "坐久了的网吧转椅咯吱响，稍微调低一格居然稳了。", -1, 0, 0, 0 },
    { "p1_f17", "熟人发来游戏攻略", "同城老哥发你一套新副本速刷路线，打金手感顺了不少。", 5, 0, 0, 18 },
    { "p1_f18", "路边发小传单", "进门塞了张新开的按摩店传单，一看价格默默塞回兜里。", 2, 0, 0, 0 },
    { "p1_f19", "前台多找两块零钱", "买水时多找了两块钱，你老实退回给小刘，人品+1。", 5, 0, 0, 0 },
    { "p1_f20", "老李教你蹭热点秘籍", "老李神秘兮兮分享哪家店泡面热水最滚烫、哪里洗浴有免费搓澡券。", 6, 0, 0, 0 },
    { "p1_f21", "群里晒工资条破防", "老同学群里晒年终奖，你默默切回游戏多刷了两把。", -7, 4, 0, 0 },
    { "p1_f22", "半夜肚子咕咕闹脾气", "太久没吃热乎正餐，胃里有点隐隐反酸，提醒自己别只吃泡面。", -3, 0, -4, 0 },
    { "p1_f23", "外设微动双击", "鼠标左键偶尔双击，吹了口气暂时能救回来。", -3, 0, 0, 0 },
    { "p1_f24", "清晨阳光照进门口", "推开网吧玻璃门吸一口早间凉空气，人一下精神很多。", 6, 8, 0, 2 },
    { "p1_f25", "电风扇直吹脸", "吹久了眼睛有点干涩，顺手闭眼滴了点眼药水。", 1, -2, 0, 0 },
    { "p1_f26", "隔壁小情侣小声吵架", "坐包厢外面听见里面压低声音拌嘴，你戴紧耳机装没听见。", -2, 0, 0, 0 },
    { "p1_f27", "副本保底爆小金", "连续十把不出货后终于摸出一个值钱小金件！", 12, 4, 0, 25 },
    { "p1_f28", "账号交易市场小涨", "近期萌新回流，成品号和启动金需求整体走俏。", 6, 0, 0, 20 },
    { "p1_f29", "老王送来两包速溶咖啡", "老王看你熬得勤，塞了两包黑咖啡：“别光喝红牛伤身子。”", 6, 10, 0, 0 },
    { "p1_f30", "快递驿站打错电话", "别人买的新显卡快递打成你号码，好生羡慕了一秒钟。", -1, 0, 0, 0 },
    { "p1_f31", "楼下大爷摆象棋残局", "出门透气顺便看两盘象棋，心情慢了下来。", 5, 4, 0, 0 },
    { "p1_f32", "游戏服务器临时维护", "官方紧急停服修复BUG 15分钟，补偿了全服小礼包。", 5, 3, 0, 15 },
    { "p1_f33", "同城老乡认出来", "旁边刚坐下的小哥听口音居然是老乡，聊了两句倍感亲切。", 9, 3, 0, 0 },
    { "p1_f34", "门口野广告被清理", "街道整治后门面清爽了不少，走出去透气都舒服。", 4, 0, 0, 2 },
    { "p1_f35", "鼠标垫卷边蹭手腕", "垫子边翘起来磨手，翻个面垫张纸凑合继续干。", -2, 0, 0, 0 },
    { "p1_f36", "晚高峰网速轻微波动", "八点半周边小区一起看剧，Ping跳到98ms，切了备用节点稳住。", -3, -2, 0, 0 },
    { "p1_f37", "深夜广播放老歌", "不知道谁机子公放了一首千禧年老歌，整片大厅瞬间安静两秒。", 8, 2, 0, 0 },
    { "p1_f38", "帮新来的老乡挑机子", "遇上刚来南城打工的老乡不会选区，你顺手教他挑了大厅实惠机位。", 7, 0, 0, 0 },
    { "p1_f39", "门外施工早起电钻", "上午街道敲水泥地坪有点吵，赶紧戴上耳机隔绝世界。", -4, -3, 0, 0 },
    { "p1_f40", "小赚一笔加个鸡腿", "算算今日收支比昨天又多盈余十来块，进步虽然慢但稳稳向上。", 8, 3, 0, 15 },
}

for _, f in ipairs(FLAVORS) do
    local id, title, body, mo, en, fu, cashBonus = table.unpack(f)
    CORE[#CORE + 1] = {
        id = id, title = title, portrait = "portraits/avatar_p1.png", minDay = (id == "p1_f38") and 6 or 3, cd = 12,
        body = body,
        choices = {
            {
                label = cashBonus > 0 and ("顺手收下 +¥" .. cashBonus) or "知道了",
                fx = { mo = mo, en = en, fu = fu, hy = (id == "p1_f05" or id == "p1_f13") and fu or 0, cash = cashBonus },
                toast = title .. " 处理完成",
            },
        },
    }
end

EventsP1.LIST = CORE
return EventsP1
