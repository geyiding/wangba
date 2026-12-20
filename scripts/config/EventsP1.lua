-- ============================================================================
-- EventsP1: 第一阶段（挂壁篇）65 个随机事件与 NPC 剧情池
--   * 严格合规：不含违规词条，熬夜/不文明行为/灰色业务/怀旧服均带明确代价
-- ============================================================================
local EventsP1 = {}

-- 基础手工精编事件（25个高戏剧张力事件）
local CORE = {
    {
        id = "p1_outage", title = "全场断网", portrait = "portraits/npc_xiaoliu.png", minDay = 1, cd = 8,
        body = "电信断网，夜班网管小刘忙着重启路由器。",
        choices = {
            { label = "趴桌眯30分", fx = { en = 8, actStop = true }, toast = "趁断网小憩片刻，精力+8" },
            { label = "用手机热点顶", cost = 8, fx = { mo = -2 }, toast = "花¥8买流量包继续挂机" },
        },
    },
    {
        id = "p1_neighbor_cola", title = "邻座递冰可乐", portrait = "portraits/avatar_p1.png", minDay = 2, cd = 6,
        body = "邻座哥们爆了稀有件，递来可乐：「来一罐庆祝！」",
        choices = {
            { label = "谢了，刚好解渴！", fx = { mo = 7, fu = 4, trust_laoli = 4 }, toast = "心情+7，饱腹+4" },
            { label = "专注刷图不耽误", fx = { en = -1, trust_xiaoliu = 2 }, toast = "客气摆手，继续盯屏幕" },
        },
    },
    {
        id = "p1_id_check", title = "文化执法夜查", portrait = "portraits/npc_xiaoliu.png", minDay = 2, cd = 10,
        body = "执法人员夜查身份证，连日没洗被多盯两眼。",
        cond = function(s) return s.p1.st.hy < 40 end,
        choices = {
            { label = "掏证配合", fx = { mo = -4 }, toast = "配合查验通过，就是有点社死" },
            { label = "洗把脸清醒", fx = { hy = 6, en = -2 }, toast = "去厕所冲了把脸，体面了些" },
        },
    },
    {
        id = "p1_found_card", title = "捡到一张网卡", portrait = "portraits/npc_suwanqing.png", minDay = 1, cd = 14,
        body = "机箱缝卡着旧网卡，还剩 ¥22 网费。",
        choices = {
            { label = "交给前台苏晚晴", fx = { mo = 6, trust_suwanqing = 8 }, toast = "苏晚晴点赞：回头给你留好机位！" },
            { label = "悄悄充自己卡上", fx = { cardBalance = 22, mo = -2 }, toast = "上网卡入账 +¥22，心里略微心虚" },
        },
    },
    {
        id = "p1_rain_no_baozi", title = "下雨没早摊", portrait = "portraits/avatar_p1.png", minDay = 2, cd = 7,
        body = "清晨外头暴雨，楼下 ¥4 包子铺没出摊。",
        choices = {
            { label = "吧台买泡面(¥6)", cost = 6, fx = { fu = 30, mo = 2 }, toast = "贵2块也是热乎汤面" },
            { label = "先扛着喝口水", fx = { fu = -6, he = -1 }, toast = "省下 ¥6，肚子咕咕叫" },
        },
    },
    {
        id = "p1_hall_fight", title = "大厅打架报警", portrait = "portraits/npc_xiaoliu.png", minDay = 3, cd = 12,
        cond = function(s) return s.p1.seat == "hall" end,
        body = "两小伙起争执，夜班网管小刘忙着拉架。",
        choices = {
            { label = "帮小刘劝架解围", fx = { en = -8, trust_xiaoliu = 15, trust_laowang = 8 }, toast = "夜班网管小刘和老王对你刮目相看" },
            { label = "躲角落看戏", fx = { mo = 4, actStop = true }, toast = "吃瓜半小时，开工被打断" },
        },
    },
    {
        id = "p1_laoli_borrow", title = "老李借钱", portrait = "portraits/npc_laoli.png", minDay = 4, cd = 15,
        body = "老李凑过来：「差 ¥100 凑包夜饭钱，明早还！」",
        choices = {
            { label = "借他 ¥100", cost = 100, fx = { trust_laoli = 22, mo = 5 }, toast = "老李拍胸脯认你这个兄弟" },
            { label = "兜里比脸干净", fx = { trust_laoli = -4 }, toast = "自己都难，婉拒了老李" },
        },
    },
    {
        id = "p1_scam_pm", title = "高价收金私聊", portrait = "portraits/npc_abiao.png", minDay = 2, cd = 9,
        body = "公屏私聊：「¥2.4/万急收金币，先邮秒扫码！」",
        choices = {
            { label = "拉黑不理", fx = { mo = 3 }, toast = "天上不会掉馅饼，躲过一坑" },
            { label = "拼一把试2万", cond = function(s) return s.p1.gold >= 2 end,
              fx = { gold = -2, mo = -14 }, toast = "邮件刚发过去，对方秒把你拉黑了！" },
        },
    },
    {
        id = "p1_cervical_pop", title = "颈椎咔哒一声", portrait = "portraits/avatar_p1.png", minDay = 3, cd = 9,
        cond = function(s) return s.p1.continuousSitSlices >= 10 end,
        body = "连坐超5小时未动，一扭脖子咔哒响，肩颈发麻。",
        choices = {
            { label = "起身拉伸10分", fx = { en = 5, he = 3, cervical = -4, resetSit = true }, toast = "活动筋骨，颈椎负担减轻" },
            { label = "贴膏药继续肝", fx = { cervical = 8, mo = -3 }, toast = "硬顶着肝，颈椎劳损+8" },
        },
    },
    {
        id = "p1_smelly_neighbor", title = "邻座嫌弃眼神", portrait = "portraits/npc_xiaoliu.png", minDay = 2, cd = 8,
        cond = function(s) return s.p1.st.hy < 30 end,
        body = "刚坐下妹子掩鼻挪位，夜班网管小刘使眼色。",
        choices = {
            { label = "马上去洗个澡(¥35)", cost = 35, fx = { hy = 55, mo = 6 }, toast = "找青旅冲了澡，神清气爽" },
            { label = "厚着脸皮继续", fx = { mo = -8, trust_xiaoliu = -3 }, toast = "自尊心受挫，心情-8" },
        },
    },
    {
        id = "p1_rate_hike", title = "老顾客群骂涨价", portrait = "portraits/npc_laowang.png", minDay = 5, cd = 20,
        body = "会员群炸了：老王欲涨大厅到 ¥5/h，全员抗议。",
        choices = {
            { label = "跟老王建议留包夜优惠", fx = { trust_laowang = 10, regularBonus = true }, toast = "老王认你当常客代表，给你开85折老客卡！" },
            { label = "默默继续搬砖", fx = { mo = -2 }, toast = "多赚点钱才是硬道理" },
        },
    },
    {
        id = "p1_mom_call", title = "妈来电话了", portrait = "portraits/npc_mom.png", minDay = 3, cd = 6,
        body = "妈来电话：「在外面吃得好吗？钱够花不？」",
        choices = {
            { label = "报喜不报忧", fx = { mo = 10, trust_mom = 5 }, toast = "挂了电话鼻子微酸，但更有干劲了" },
            { label = "转给妈 ¥200", cost = 200, fx = { mo = 18, trust_mom = 20, sentMom = 200 }, toast = "妈嘴上埋怨乱花钱，笑声比谁都甜" },
            { label = "借口在忙先挂", fx = { mo = -6, trust_mom = -5 }, toast = "不敢让家里听到网吧背景音" },
        },
    },
    {
        id = "p1_newgame_rush", title = "新游公测黄金周", portrait = "portraits/avatar_p1.png", minDay = 4, cd = 18,
        body = "新端游今日公测！土豪疯狂扫货，币价暴涨！",
        choices = {
            { label = "抓住窗口期全力搬", fx = { goldShock = 1.32, shockDays = 2, mo = 10 }, toast = "金价飙升！未来2天行情大涨32%" },
        },
    },
    {
        id = "p1_price_crash", title = "版本更新金价跳水", portrait = "portraits/avatar_p1.png", minDay = 4, cd = 16,
        body = "官方夜砍热门本产出并回收金币，金价骤降25%。",
        choices = {
            { label = "先捂盘等反弹", fx = { goldShock = 0.75, shockDays = 2, mo = -6 }, toast = "短期金价承压25%，建议观望走势" },
        },
    },
    {
        id = "p1_ban_wave", title = "官方封号潮来袭", portrait = "portraits/npc_abiao.png", minDay = 6, cd = 18,
        body = "官方72小时严打多开同步器，封号率×5！",
        choices = {
            { label = "切单开稳妥保号", fx = { banWaveDays = 3, dualOff = true }, toast = "已切回单开模式，未来3天谨防封号" },
            { label = "顶风硬扛双开", fx = { banWaveDays = 3, mo = 4 }, toast = "未来3天封号风险×5，请勤出金！" },
        },
    },
    {
        id = "p1_qiangge_invite", title = "强哥招工进厂", portrait = "portraits/npc_qiangge.png", minDay = 7, cd = 16,
        body = "强哥递名片：「来打金保底¥120/天，币归我。」",
        choices = {
            { label = "去干3天偷师多开", fx = { strongDays = 3, learnDual = true }, toast = "去强哥工作室干3天，学成「防封多开技巧」" },
            { label = "我只想给自己打工", fx = { mo = 4 }, toast = "谢绝996包身工，守住自由" },
        },
    },
    {
        id = "p1_abiao_bigorder", title = "阿彪介绍大单", portrait = "portraits/npc_abiao.png", minDay = 5, cd = 14,
        body = "阿彪语音：「土豪预付 ¥120 找长途代刷，接吗？」",
        choices = {
            { label = "接单实打实肝出来", fx = { cash = 260, en = -28, trust_abiao = 10 }, toast = "连肝4小时交货，净赚 ¥260，阿彪信任+10" },
            { label = "最近状态差算了", fx = { en = 4 }, toast = "量力而行，稳字当头" },
        },
    },
    {
        id = "p1_laowang_talk", title = "老王叹气递茶", portrait = "portraits/npc_laowang.png", minDay = 3, cd = 12,
        body = "老王：「腰快废了，攒够钱这28台机便宜转你。」",
        choices = {
            { label = "认真打听盘店底价", fx = { trust_laowang = 12, mo = 8 }, toast = "老王信任+12！盘店谈判更有底气" },
            { label = "先干活慢慢攒", fx = { trust_laowang = 4, mo = 4 }, toast = "目标更清晰了" },
        },
    },
    {
        id = "p1_bosslady_dispatch", title = "老板娘派加急单", portrait = "portraits/npc_bosslady.png", minDay = 5, cd = 12,
        cond = function(s) return s.chapter >= 2 and s.p1.st.mo >= 45 end,
        body = "老板娘发信：「老板车队缺气氛组，打好发大赏！」",
        choices = {
            { label = "立刻接单开麦", fx = { cash = 165, en = -18, mo = 6, trust_bosslady = 10 }, toast = "气氛拉满赚了 ¥165！" },
            { label = "嗓子哑了推掉", fx = { mo = -2 }, toast = "留好状态下次接" },
        },
    },
    {
        id = "p1_share_charger", title = "夜班网管借快充", portrait = "portraits/npc_xiaoliu.png", minDay = 2, cd = 10,
        body = "手机快关机，夜班网管小刘丢来 65W 快充。",
        choices = {
            { label = "请小刘喝冰可乐(¥4)", cost = 4, fx = { mo = 8, trust_xiaoliu = 12 }, toast = "夜班网管小刘：以后给你留靠窗好位！" },
            { label = "道谢记在心里", fx = { mo = 4, trust_xiaoliu = 4 }, toast = "有店员照应真暖心" },
        },
    },
    {
        id = "p1_power_blink", title = "小区跳闸闪断", portrait = "portraits/avatar_p1.png", minDay = 4, cd = 12,
        body = "空调高载跳闸两秒，UPS扛住，角色险卡门。",
        choices = {
            { label = "赶紧保命回城", fx = { en = -4, mo = 3 }, toast = "虚惊一场，稳稳落地" },
        },
    },
    {
        id = "p1_holiday_food", title = "宵夜摊收摊甩卖", portrait = "portraits/avatar_p1.png", minDay = 2, cd = 10,
        body = "炒粉摊清仓吆喝：「最后炒饭加肠，¥8 拿走！」",
        choices = {
            { label = "拿下！(¥8)", cost = 8, fx = { fu = 55, mo = 10, he = 2 }, toast = "¥8 吃出 ¥20 的幸福感！" },
            { label = "忍住不吃夜宵", fx = { mo = -2 }, toast = "省下 ¥8，咽了咽口水" },
        },
    },
    {
        id = "p1_keyboard_sticky", title = "泼过可乐的键盘", portrait = "portraits/npc_suwanqing.png", minDay = 1, cd = 10,
        cond = function(s) return s.p1.seat == "hall" end,
        body = "大厅空格键黏糊糊回弹极慢，像洒过饮料。",
        choices = {
            { label = "找前台晚晴换备用", fx = { en = -2, trust_suwanqing = 4 }, toast = "苏晚晴拿来备用键盘：好感+4" },
            { label = "纸巾擦擦凑合用", fx = { mo = -5, hy = -3 }, toast = "手感难受，心情-5" },
        },
    },
    {
        id = "p1_fever_warning", title = "凌晨低烧头痛", portrait = "portraits/avatar_p1.png", minDay = 3, cd = 10,
        cond = function(s) return s.p1.st.he < 32 end,
        body = "连日熬夜缺营养，额头滚烫看屏幕重影。",
        choices = {
            { label = "去社区诊所开药(¥45)", cost = 45, fx = { he = 38, en = 10 }, toast = "输了液吃药好多了，健康+38" },
            { label = "灌瓶矿泉水硬撑", fx = { he = -6, mo = -6 }, toast = "拿身体换时间非常危险" },
        },
    },
    {
        id = "p1_regular_perk", title = "老顾客特权解锁", portrait = "portraits/npc_xiaoliu.png", minDay = 6, cd = 999,
        cond = function(s) return s.npcs.xiaoliu.trust >= 45 and not s.p1.regularBonus end,
        body = "夜班网管小刘：「老板给你老客 85 折卡！」",
        choices = {
            { label = "谢谢刘哥！", fx = { regularBonus = true, mo = 12 }, toast = "解锁「老顾客」身份：网费享受85折优惠！" },
        },
    },
}

-- 额外 18 个 D3 中期周期波次与网吧日常事件（83 总池 · >95% 双选决策）
local MID_WAVES = {
    {
        id = "p1_m01", title = "封号潮预警", portrait = "portraits/buddy_ajie.png", minDay = 6, cd = 10,
        body = "游戏群传今晚官方严查多开脚本，不少人号冻结。",
        choices = {
            { label = "切单开稳两天", fx = { mo = 2, en = 4 }, toast = "稳字当头，避开检测风头" },
            { label = "清缓存硬顶刷", cost = 10, fx = { cash = 28, en = -5 }, toast = "清干净环境硬刷多赚 +¥28" },
        },
    },
    {
        id = "p1_m02", title = "新游公测黄金周", portrait = "portraits/buddy_dapeng.png", minDay = 8, cd = 12,
        body = "新版本今天开荒，老板高价收成品材料和开荒位。",
        choices = {
            { label = "趁热接开荒单", fx = { cash = 65, en = -8, mo = 5 }, toast = "赶上首波红利，净入 +¥65！" },
            { label = "先练图记路线", fx = { en = -4, mo = 6, fame = 1 }, toast = "摸熟新机制，名气 +1" },
        },
    },
    {
        id = "p1_m03", title = "网吧电价上涨风波", portrait = "portraits/npc_laowang.png", minDay = 9, cd = 14,
        body = "电费上调，老王贴通知下周包时可能小幅调价。",
        choices = {
            { label = "趁低价多充卡", cost = 50, fx = { cardBalance = 58, mo = 4 }, toast = "提前囤卡入账 ¥58，省下一笔" },
            { label = "问问老王转手价", fx = { trust_laowang = 3, mo = 2 }, toast = "老王感叹成本高，顺嘴聊了底价" },
        },
    },
    {
        id = "p1_m04", title = "文化执法突击夜查", portrait = "portraits/npc_xiaoliu.png", minDay = 10, cd = 12,
        body = "深夜检查组进店核验证件与消防通道。",
        choices = {
            { label = "帮小刘递台账", fx = { trust_xiaoliu = 5, fame = 2, en = -3 }, toast = "配合查验顺利过关，小刘记你人情" },
            { label = "坐直亮身份证", fx = { mo = -2, hy = 2 }, toast = "乖乖配合查完继续打本" },
        },
    },
    {
        id = "p1_m05", title = "城市网吧赛海选开", portrait = "portraits/buddy_xiaoya.png", minDay = 11, cd = 14,
        body = "本地网吧联赛放出海选名额，报名前先练手感。",
        choices = {
            { label = "约搭子热身赛", fx = { en = -5, mo = 8, fame = 2 }, toast = "打赢两局练习赛，手感与名气双涨" },
            { label = "旁观记战术点", fx = { mo = 4, en = 2 }, toast = "偷学了几套套路记在心里" },
        },
    },
    {
        id = "p1_m06", title = "二手硬件清仓潮", portrait = "portraits/npc_laowang.png", minDay = 12, cd = 12,
        body = "对面网吧换机淘汰一批微动鼠标和机械键盘。",
        choices = {
            { label = "花¥35淘好微动", cost = 35, fx = { cash = 55, mo = 5 }, toast = "挑出良品转手挂咸鱼净赚 ¥20" },
            { label = "留精力盯主力机", fx = { en = 4, mo = 2 }, toast = "不贪小利，踏实刷主号" },
        },
    },
    {
        id = "p1_m07", title = "金价早盘突然跳水", portrait = "portraits/buddy_ajie.png", minDay = 7, cd = 10,
        body = "大商抛货砸盘，交易行金价短时下跌 15%。",
        choices = {
            { label = "捂住不急出金", fx = { mo = -2, fame = 1 }, toast = "忍住没割肉，等反弹再出" },
            { label = "转接现金代练单", fx = { cash = 32, en = -4 }, toast = "灵机一动接现金单 +¥32" },
        },
    },
    {
        id = "p1_m08", title = "网线施工误挖断线", portrait = "portraits/npc_suwanqing.png", minDay = 9, cd = 14,
        body = "门口修路挖断光缆，大厅掉线 40 分钟。",
        choices = {
            { label = "去吧台顺手理货", fx = { trust_suwanqing = 5, mo = 4, en = -3 }, toast = "苏晚晴退了你一小时网费" },
            { label = "趁机闭眼补觉", fx = { en = 12, mo = 2 }, toast = "难得断网眯一觉，精力+12" },
        },
    },
    {
        id = "p1_m09", title = "邻座大佬退坑甩号", portrait = "portraits/patron_16.png", minDay = 13, cd = 16,
        body = "旁边老哥要进厂拧螺丝，低价打包出账号材料。",
        choices = {
            { label = "花¥80整包拿下", cost = 80, fx = { cash = 135, mo = 6 }, toast = "分拆上架后实回 ¥135！" },
            { label = "帮喊群里接盘", fx = { fame = 2, mo = 3 }, toast = "牵线成交，大佬请你喝罐能量饮" },
        },
    },
    {
        id = "p1_m10", title = "暴雨夜大厅漏水", portrait = "portraits/npc_xiaoliu.png", minDay = 8, cd = 14,
        body = "空调排水管反水，地板积了一滩。",
        choices = {
            { label = "帮拿拖把清理", fx = { trust_xiaoliu = 5, trust_laowang = 3, hy = -3 }, toast = "保住机箱电源，老王记你一回" },
            { label = "换到靠墙高台座", fx = { mo = 2, en = 2 }, toast = "搬起外设躲开水洼继续刷" },
        },
    },
    {
        id = "p1_m11", title = "水吧上新夜宵套餐", portrait = "portraits/npc_suwanqing.png", minDay = 5, cd = 10,
        body = "苏晚晴试做新口味卤蛋拌面，问你咸淡。",
        choices = {
            { label = "¥12尝鲜给建议", cost = 12, fx = { fu = 32, mo = 8, trust_suwanqing = 5 }, toast = "饱腹+32 心情+8，晚晴夸你会吃" },
            { label = "先吃自带压缩饼", fx = { fu = 10, mo = -2 }, toast = "省钱垫垫肚子继续肝" },
        },
    },
    {
        id = "p1_m12", title = "老朋友深夜撞见", portrait = "portraits/avatar_p1.png", minDay = 10, cd = 16,
        body = "昔日同桌来网吧开黑，看到你在双开搬砖有点惊讶。",
        choices = {
            { label = "大方请杯冰可乐", cost = 6, fx = { mo = 6, fame = 2 }, toast = "聊起近况彼此佩服，名气+2" },
            { label = "点头继续盯boss", fx = { en = -2, cash = 20 }, toast = "收完这波结算 +¥20 再叙" },
        },
    },
    {
        id = "p1_m13", title = "老王盘账找零出错", portrait = "portraits/npc_laowang.png", minDay = 7, cd = 14,
        body = "老王刚才多收了一位熟客 ¥20 没察觉。",
        choices = {
            { label = "帮核对提醒老王", fx = { trust_laowang = 6, fame = 2, mo = 4 }, toast = "老王赞你眼尖细心，谈盘店好说话" },
            { label = "只管自己卡余额", fx = { mo = 0 }, toast = "多一事不如少一事" },
        },
    },
    {
        id = "p1_m14", title = "高配机房散热大修", portrait = "portraits/npc_xiaoliu.png", minDay = 14, cd = 15,
        body = "电竞赛区停机两小时清灰换硅脂。",
        choices = {
            { label = "打下手顺便学装机", fx = { en = -4, mo = 5, trust_xiaoliu = 4 }, toast = "学会拆清显卡风道，以后自配机用得上" },
            { label = "去大厅凑合挂机", fx = { mo = -2, cash = 18 }, toast = "先用大厅机挂小号捞 +¥18" },
        },
    },
    {
        id = "p1_m15", title = "游戏主播来借包厢", portrait = "portraits/patron_14.png", minDay = 15, cd = 16,
        body = "附近小主播直播间网络波动，急借稳定声卡接口。",
        choices = {
            { label = "借耳机顺便引流", fx = { fame = 3, cash = 38, mo = 5 }, toast = "主播顺嘴提你代练手稳，名气+3 +¥38" },
            { label = "专注自己带粉局", fx = { en = -2, mo = 3 }, toast = "不掺和流量局，稳稳刷完本轮" },
        },
    },
    {
        id = "p1_m16", title = "房东半夜查消防门", portrait = "portraits/npc_laowang.png", minDay = 11, cd = 14,
        body = "老楼走廊堆了几个空纸箱，物业催今晚清走。",
        choices = {
            { label = "搭把手搬下楼卖", fx = { cash = 16, hy = -4, trust_laowang = 4 }, toast = "废品卖了 ¥16，老王记你人情" },
            { label = "提醒网管来搬", fx = { trust_xiaoliu = 1, mo = 1 }, toast = "发消息喊网管处理好了" },
        },
    },
    {
        id = "p1_m17", title = "赛季末冲分白热化", portrait = "portraits/buddy_xiaoya.png", minDay = 16, cd = 12,
        body = "最后三天结算赛季框，接单群里喊价一路飙升。",
        choices = {
            { label = "趁高价接一单", fx = { cash = 54, en = -7, mo = 5 }, toast = "熬夜稳拿首胜，加急费 +¥54" },
            { label = "先养足精力冲榜", fx = { en = 10, mo = 4 }, toast = "先回一口精神，明早继续冲" },
        },
    },
    {
        id = "p1_m18", title = "老网吧停业传闻起", portrait = "portraits/npc_suwanqing.png", minDay = 18, cd = 18,
        body = "街对面传来对手扩建消息，老王在考虑股份让利。",
        choices = {
            { label = "抓紧攒钱冲股份", fx = { mo = 6, trust_suwanqing = 4 }, toast = "晚晴鼓励你早日入股管事" },
            { label = "安抚熟客别流失", fx = { fame = 3, trust_laowang = 4 }, toast = "稳住大厅老主顾，店里氛围更好" },
        },
    },
}
for _, mv in ipairs(MID_WAVES) do
    CORE[#CORE + 1] = mv
end

-- 额外 40 个多样化日常情境事件（全双选决策 · 共凑齐 83 个一阶段事件池）
local FLAVORS = {
    { "p1_f01", "隔壁大哥打鼾如雷", "大半夜隔壁呼噜如雷，整排都在侧目。", -4, 0, 0, 0 },
    { "p1_f02", "免费试喝新汽水", "门口促销发试喝冰汽水，顺手领一罐。", 6, 4, 3, 0 },
    { "p1_f03", "系统自动弹窗更新", "Boss残血突然蓝屏更新，心态险崩。", -6, -2, 0, 0 },
    { "p1_f04", "老哥炫耀极品掉落", "对面激动手舞足蹈：「出金了！」全场欢呼。", 4, 0, 0, 0 },
    { "p1_f05", "厕所没纸尴尬瞬间", "隔间没纸了，幸亏兜里常备小纸巾。", 2, 0, 0, 3 },
    { "p1_f06", "空调滴水砸后颈", "老旧挂机滴下两滴冰水，瞬间清醒。", -2, 4, 0, 0 },
    { "p1_f07", "二手耳机左耳没声", "耳机左声道沙沙响，拍两巴掌居然好了。", -3, 0, 0, 0 },
    { "p1_f08", "街边流浪橘猫蹭腿", "出门透气遇台阶胖橘，撸两把好解压。", 8, 2, 0, 0 },
    { "p1_f09", "老板娘夸你音色稳", "群里点名：「这小伙稳且不鸽，优先派！」", 10, 0, 0, 0 },
    { "p1_f10", "热心玩家免费带过图", "随机遇满配大佬顺手带你过难本，省半h。", 8, 5, 0, 12 },
    { "p1_f11", "电脑主机风扇狂啸", "主机风扇像起飞，脚踢一下反而安静了。", -2, -2, 0, 0 },
    { "p1_f12", "夜宵烤冷面香味", "邻桌端回加蛋烤冷面，整排都看饿了。", -3, 0, -8, 0 },
    { "p1_f13", "网管大扫除洒柠檬水", "早间拖地加了柠檬剂，空气清爽不少。", 5, 0, 0, 6 },
    { "p1_f14", "手机推送励志短视频", "刷到草根逆袭开连锁，攥紧了鼠标。", 7, 3, 0, 0 },
    { "p1_f15", "深夜暴雨拍玻璃", "霓虹在雨洼拉成光斑，莫名有安全感。", 6, 2, 0, 0 },
    { "p1_f16", "椅子液压杆轻微晃动", "转椅吱呀响，调低一格居然稳住了。", -1, 0, 0, 0 },
    { "p1_f17", "熟人发来游戏攻略", "老哥发来新本速刷路线，手顺不少。", 5, 0, 0, 18 },
    { "p1_f18", "路边发小传单", "塞了张按摩传单，瞄了眼价格默默收好。", 2, 0, 0, 0 },
    { "p1_f19", "吧台多找两块零钱", "买水多找两块，退回前台晚晴获赞。", 5, 0, 0, 0 },
    { "p1_f20", "老李教你蹭热点秘籍", "老李偷授哪家热水最烫、洗浴领免费券。", 6, 0, 0, 0 },
    { "p1_f21", "群里晒工资条破防", "老朋友晒年终奖，默默切回游戏多刷。", -7, 4, 0, 0 },
    { "p1_f22", "半夜肚子咕咕闹脾气", "太久没吃热正餐，胃反酸少啃点面。", -3, 0, -4, 0 },
    { "p1_f23", "外设微动双击", "左键偶尔双击，吹口气暂时救回。", -3, 0, 0, 0 },
    { "p1_f24", "清晨阳光照进门口", "推门吸口早间凉空气，精神了不少。", 6, 8, 0, 2 },
    { "p1_f25", "电风扇直吹脸", "直吹久了眼干，闭眼滴点眼药水。", 1, -2, 0, 0 },
    { "p1_f26", "隔壁小情侣小声吵架", "包厢里压低声音拌嘴，戴紧耳机无视。", -2, 0, 0, 0 },
    { "p1_f27", "副本保底爆小金", "连刷十把空车后终于摸出个值钱小金！", 12, 4, 0, 25 },
    { "p1_f28", "账号交易市场小涨", "萌新回流，成品号与启动金需求走俏。", 6, 0, 0, 20 },
    { "p1_f29", "老王送来两包速溶咖啡", "老王递两包黑咖啡：「少喝能量饮伤身。」", 6, 10, 0, 0 },
    { "p1_f30", "快递驿站打错电话", "别人新显卡快递打错号，羡慕了一秒。", -1, 0, 0, 0 },
    { "p1_f31", "楼下大爷摆象棋残局", "出门透气看两盘象棋，心情慢下来。", 5, 4, 0, 0 },
    { "p1_f32", "游戏服务器临时维护", "官方紧急停服修Bug 15分，全服发礼包。", 5, 3, 0, 15 },
    { "p1_f33", "同城老乡认出来", "旁边小哥听口音竟是老乡，聊得挺亲切。", 9, 3, 0, 0 },
    { "p1_f34", "门口野广告被清理", "街道整治后门面清爽，透气都舒心。", 4, 0, 0, 2 },
    { "p1_f35", "鼠标垫卷边蹭手腕", "垫子卷边磨手腕，翻面垫张纸凑合用。", -2, 0, 0, 0 },
    { "p1_f36", "晚高峰网速轻微波动", "八点半邻区追剧，切备用节点稳住Ping。", -3, -2, 0, 0 },
    { "p1_f37", "深夜广播放老歌", "机房飘过千禧年老歌，大厅安静两秒。", 8, 2, 0, 0 },
    { "p1_f38", "帮新来的老乡挑机子", "新来打工老乡不会选区，教他挑实惠位。", 7, 0, 0, 0 },
    { "p1_f39", "门外施工早起电钻", "上午外头敲水泥太吵，戴紧耳机屏蔽。", -4, -3, 0, 0 },
    { "p1_f40", "小赚一笔加个鸡腿", "算算今日比昨天多挣十来块，稳步向上。", 8, 3, 0, 15 },
}

for _, f in ipairs(FLAVORS) do
    local id, title, body, mo, en, fu, cashBonus = table.unpack(f)
    local hyFx = (id == "p1_f05" or id == "p1_f13") and fu or 0
    local choice1, choice2
    if cashBonus > 0 then
        choice1 = {
            label = "收下 +¥" .. cashBonus,
            fx = { mo = mo, en = en, fu = fu, hy = hyFx, cash = cashBonus },
            toast = title .. " · 收益 +¥" .. cashBonus,
        }
        choice2 = {
            label = "让给熟人攒人情",
            fx = { mo = 4, fame = 1 },
            toast = "口碑微微看涨，名气+1",
        }
    elseif mo < 0 or en < 0 or fu < 0 then
        choice1 = {
            label = "起身活动缓口气",
            fx = { mo = math.max(-2, mo + 3), en = math.max(1, en + 4), fu = fu, hy = hyFx },
            toast = title .. " · 稍微缓了一口",
        }
        choice2 = {
            label = "戴紧耳机硬肝到底",
            fx = { mo = mo, en = en - 2, cash = 8 },
            toast = "硬扛下来多赶一单 +¥8",
        }
    else
        choice1 = {
            label = "顺手互动沾沾喜",
            fx = { mo = mo, en = en, fu = fu, hy = hyFx },
            toast = title .. " · 状态舒畅",
        }
        choice2 = {
            label = "趁机闭眼小憩5分",
            fx = { en = math.max(3, en + 3), mo = 1 },
            toast = "借隙喘了口气，精力略回",
        }
    end
    CORE[#CORE + 1] = {
        id = id, title = title, portrait = "portraits/avatar_p1.png", minDay = (id == "p1_f38") and 6 or 3, cd = 12,
        body = body,
        choices = { choice1, choice2 },
    }
end

EventsP1.LIST = CORE
return EventsP1
