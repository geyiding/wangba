-- ============================================================================
-- EventsP2: 第二阶段（老板篇）60 个运营/合规/客群/竞争事件池
-- ============================================================================
local EventsP2 = {}

local CORE = {
    {
        id = "p2_minor", title = "疑似未成年人上机", portrait = "portraits/npc_xiaoliu.png", minDay = 1, cd = 5,
        body = "初中模样男孩探头：「叔，帮我哥占个座。」",
        choices = {
            { label = "严词拒绝核验身份证", fx = { rep = 0.08, mo = 2 }, toast = "守住底线，周边家长好评+0.08★" },
            { label = "睁一只眼放进来(¥80)", fx = { cash = 80, rep = -0.18, fineRisk = 0.35 }, toast = "冒违规风险收了¥80，随时可能被查重罚！" },
        },
    },
    {
        id = "p2_fire_check", title = "消防突击检查", portrait = "portraits/npc_laowang.png", minDay = 2, cd = 12,
        body = "街道消防检查安全出口、灭火器与杂物。",
        choices = {
            { label = "立即配齐整改(¥350)", cost = 350, fx = { rep = 0.06 }, toast = "顺利通过消防验收！" },
            { label = "拖延敷衍被开单(¥1200)", fx = { cash = -1200, rep = -0.12 }, toast = "因通道堆物被罚款 ¥1,200！" },
        },
    },
    {
        id = "p2_copyright_check", title = "正版授权巡查", portrait = "portraits/npc_xiaoliu.png", minDay = 3, cd = 14,
        cond = function(s) return not s.p2.licensed end,
        body = "版权巡查核查热门端游是否购置商业授权。",
        choices = {
            { label = "立即补办15天授权(¥2800)", cost = 2800, fx = { licenseDays = 15, rep = 0.12 }, toast = "正版授权到位，吸引开黑团！" },
            { label = "被警告并罚款(¥900)", fx = { cash = -900, rep = -0.10 }, toast = "未购买正版授权被罚 ¥900" },
        },
    },
    {
        id = "p2_rival_pricewar", title = "对门连锁打1元价格战", portrait = "portraits/npc_abiao.png", minDay = 6, cd = 14,
        cond = function(s) return s.chapter >= 7 end,
        body = "对门挂横幅「首月1元/h」，学生客被吸走！",
        choices = {
            { label = "推精品开黑/包夜特惠反制(¥1200)", cost = 1200, fx = { rivalCounter = 1, rep = 0.12, priceWar = 3 }, toast = "靠服务与差异化反制成功！反制进度+1" },
            { label = "硬咬不打折扛着", fx = { priceWar = 3, rep = -0.05 }, toast = "客流短期流失，压力山大" },
        },
    },
    {
        id = "p2_rival_poach", title = "对手高薪挖角网管", portrait = "portraits/npc_xiaoliu.png", minDay = 7, cd = 15,
        cond = function(s) return s.chapter >= 7 and #s.p2.staff > 0 end,
        body = "对门开双倍底薪想挖走你手下熟手网管。",
        choices = {
            { label = "涨薪+奖金稳住团队(¥600)", cost = 600, fx = { rivalCounter = 1, morale = 15, rep = 0.05 }, toast = "人心稳如泰山，反制进度+1！" },
            { label = "由他去再另招人", fx = { rep = -0.08, dropStaff = true }, toast = "老员工离职，前台手忙脚乱" },
        },
    },
    {
        id = "p2_rival_reviews", title = "遭遇恶意刷差评", portrait = "portraits/npc_xiaoliu.png", minDay = 8, cd = 14,
        cond = function(s) return s.chapter >= 7 end,
        body = "点评网一夜冒出十条「电脑巨卡」水军差评！",
        choices = {
            { label = "晒监控实拍+老客点赞澄清(¥450)", cost = 450, fx = { rivalCounter = 1, rep = 0.10 }, toast = "水军账号被平台封禁，口碑回升+0.10★！" },
            { label = "懒得理会清者自清", fx = { rep = -0.15 }, toast = "点评评分掉了 0.15★" },
        },
    },
    {
        id = "p2_power_out", title = "片区电网临时检修", portrait = "portraits/npc_laowang.png", minDay = 4, cd = 14,
        body = "供电局通知下午邻近线路高负载可能降压。",
        choices = {
            { label = "租应急发电稳压(¥500)", cost = 500, fx = { rep = 0.08 }, toast = "全场稳稳运行不断电，客人拍手叫好！" },
            { label = "停半天机子省钱", fx = { cash = -400, rep = -0.08 }, toast = "退了半天网费，部分客人不满意" },
        },
    },
    {
        id = "p2_staff_skim", title = "发现水吧账目对不上", portrait = "portraits/npc_xiaoliu.png", minDay = 5, cd = 16,
        body = "水吧少12罐红牛8桶面，疑漏扫或私吞。",
        choices = {
            { label = "上电子扫码收银+扣绩效(¥300)", cost = 300, fx = { rep = 0.04, cash = 180 }, toast = "堵住漏洞追回部分货款，账目清清爽爽" },
            { label = "口头警告算了", fx = { rep = -0.04 }, toast = "小毛病若不立规矩容易变大" },
        },
    },
    {
        id = "p2_smoke_complaint", title = "大厅烟味太大投诉", portrait = "portraits/avatar_p2.png", minDay = 2, cd = 8,
        body = "情侣找前台投诉：「大厅空气实在待不住！」",
        choices = {
            { label = "划出无烟区+强排风(¥280)", cost = 280, fx = { rep = 0.10 }, toast = "空气好多了，小情侣改包厢继续消费" },
            { label = "送两瓶可乐安抚", fx = { cash = -20, rep = 0.02 }, toast = "客客气气化解尴尬" },
        },
    },
    {
        id = "p2_pc_lag", title = "老旧机器团战掉帧", portrait = "portraits/npc_xiaoliu.png", minDay = 1, cd = 9,
        cond = function(s) return s.p2.upgrades.pc < 3 end,
        body = "客人拍桌投诉：「团战掉到20帧被举报了！」",
        choices = {
            { label = "免单安抚并安排清灰(¥120)", cost = 120, fx = { rep = 0.04 }, toast = "客人气消了，建议抓紧升级主机配置" },
            { label = "嘴硬说他自己网不好", fx = { rep = -0.10 }, toast = "当场气走一位常客，口碑-0.10★" },
        },
    },
    {
        id = "p2_streamer_visit", title = "本地百粉主播探店", portrait = "portraits/avatar_p2.png", minDay = 4, cd = 14,
        body = "游戏博主进店：「老板，开间安静包厢评测！」",
        choices = {
            { label = "免房费+送水吧果盘(¥150)", cost = 150, fx = { rep = 0.14, cash = 450 }, toast = "视频小火一把！带来不少慕名新客" },
            { label = "按原价照收不送", fx = { cash = 80, rep = 0.03 }, toast = "规规矩矩做生意" },
        },
    },
    {
        id = "p2_brick_union", title = "搬砖党老哥求通宵套餐", portrait = "portraits/npc_xiaoliu.png", minDay = 3, cd = 12,
        body = "搬砖老哥打听：「能多开、包夜打折吗？」",
        choices = {
            { label = "设「搬砖党友好区」", fx = { policyBrick = true, rep = 0.10, cash = 320 }, toast = "客流稳如老狗！守店人路线好感上升" },
            { label = "嫌消费低婉拒多开", fx = { rep = -0.04 }, toast = "省了电费但寒了老搬砖客的心" },
        },
    },
    {
        id = "p2_abiao_desk", title = "阿彪想在店角设收金点", portrait = "portraits/npc_abiao.png", minDay = 4, cd = 18,
        cond = function(s) return not s.p2.policyAbiaoDesk end,
        body = "阿彪找你：「借角设收金点，日分你¥350！」",
        choices = {
            { label = "同意设点(每天+¥350)", fx = { policyAbiao = true, rep = -0.04 }, toast = "每天增收 ¥350，注意规范核验防纠纷" },
            { label = "正规经营婉拒灰色业务", fx = { rep = 0.08 }, toast = "清清爽爽做口碑！星级+0.08★" },
        },
    },
    {
        id = "p2_chronic_flare", title = "老胃病/颈椎病犯了", portrait = "portraits/avatar_p2.png", minDay = 5, cd = 14,
        cond = function(s) return (s.p1.chronic.cervical + s.p1.chronic.stomach) >= 20 end,
        body = "连轴转盯店，颈椎与老胃病齐齐犯了。",
        choices = {
            { label = "雇替班休息调理(¥380)", cost = 380, fx = { chronicHeal = 15, rep = 0.02 }, toast = "花钱保健康，当老板身体才是本钱" },
            { label = "硬撑盯夜班失误免单", fx = { cash = -260, rep = -0.06 }, toast = "迷糊算错两桌网费，赔钱又掉口碑" },
        },
    },
    {
        id = "p2_city_tourney", title = "城市网咖联赛邀请函", portrait = "portraits/avatar_p2.png", minDay = 6, cd = 10,
        cond = function(s) return s.p2.expansion.esportsTeam end,
        body = "全市网咖联赛开报！极速战队整装待发。",
        choices = {
            { label = "投入 ¥1,500 全力打一轮", cost = 1500, fx = { playTourney = true }, toast = "出征城市赛！" },
            { label = "继续闭门特训备战", fx = { rep = 0.03 }, toast = "稳扎稳打" },
        },
    },
}

local FLAVORS = {
    { "p2_f01", "厕所纸巾耗尽", "客人急敲前台要纸，赶紧安排补满。", -40, 0.03 },
    { "p2_f02", "隔壁桌脚臭投诉", "老哥脱鞋被嫌，送双一次性拖鞋化解。", -25, 0.04 },
    { "p2_f03", "饮料机卡币小插曲", "售货机吞了五块，补发一瓶饮料获赞。", -10, 0.05 },
    { "p2_f04", "学生周末包场小黑屋", "隔壁中学考完来包五连座开黑，氛围爆棚！", 260, 0.05 },
    { "p2_f05", "夜间网管打盹被拍", "夜班不小心趴了一会，喊醒泡了杯茶。", -30, 0.01 },
    { "p2_f06", "电竞区鼠标被误带走", "少了无线接收器，调监控找老客送回。", 0, 0.03 },
    { "p2_f07", "老顾客充值回头率涨", "熟客自觉办卡续费，现金流变厚。", 350, 0.04 },
    { "p2_f08", "门外暴雨避雨进店", "暴雨躲雨路人顺便开卡打两把。", 220, 0.03 },
    { "p2_f09", "水吧新品冰美式爆单", "打工人连点六杯冰美式，毛利翻倍。", 180, 0.04 },
    { "p2_f10", "包厢情侣庆祝周年", "包厢玩双人游戏顺便点一堆零食。", 240, 0.05 },
    { "p2_f11", "外设键盘清灰翻新", "趁淡季批量拆洗键帽，手感焕然一新。", -80, 0.06 },
    { "p2_f12", "社区卫生评比表扬", "卫生检查夸店内整洁，奖流动红旗。", 150, 0.08 },
    { "p2_f13", "对门空调外机漏水吵人", "对门空调巨吵，衬托咱家安静舒适。", 0, 0.04 },
    { "p2_f14", "寒假学生潮提前到来", "放假学生组团上线，白日机位全满！", 420, 0.05 },
    { "p2_f15", "春节返乡短时淡季", "打工人返乡过年，房东送来两盒饺子。", 0, 0.03 },
    { "p2_f16", "游戏公会包下十连座", "本地公会在店办线下聚会，气氛燃炸！", 680, 0.07 },
    { "p2_f17", "老王回店里喝茶看你", "老王拎两袋橘子看店，乐得直拍大腿。", 0, 0.06 },
    { "p2_f18", "妈妈进城来看你的网吧", "妈看着亮堂招牌，眼眶湿润直说真棒。", 0, 0.10 },
    { "p2_f19", "外卖骑手午休来蹭空调", "几名骑手午休买杯冰水顺便看直播。", 90, 0.04 },
    { "p2_f20", "机械键盘轴体批量换新", "坏几个微动，技术员十分钟热插拔修好。", -50, 0.04 },
    { "p2_f21", "点评网升上推荐榜", "连周零差评，周边三公里排名上升。", 320, 0.07 },
    { "p2_f22", "附近新开写字楼白领涌入", "下班白领直接冲电竞区+炒饭套餐。", 380, 0.05 },
    { "p2_f23", "深夜泡面锅供不应求", "十一点整排飘出泡面香，水吧忙飞。", 260, 0.04 },
    { "p2_f24", "电竞酒店客人顺路来双排", "周边客人嫌咱家屏幕爽，特来开机。", 210, 0.04 },
    { "p2_f25", "网络运营商免费提速测试", "本店成千兆专线试点，延迟直降15ms。", 0, 0.06 },
    { "p2_f26", "老李带队来照顾生意", "昔日挂壁兄弟攒钱后专程包房捧场。", 340, 0.06 },
    { "p2_f27", "网红打卡霓虹门头", "门口赛博灯牌出片，引来年轻人打卡。", 200, 0.05 },
    { "p2_f28", "夜班突遇醉酒客人拍桌子", "网管递温水劝出门口叫代驾，稳妥收场。", -20, 0.05 },
    { "p2_f29", "硬件供应商年底返点", "老王介绍的渠道商看采购量大，返了折扣。", 480, 0.02 },
    { "p2_f30", "隔壁奶茶店搞联名互推", "买奶茶送1h网费券，双方双赢引流！", 290, 0.06 },
    { "p2_f31", "空调滤网堵了及时清洗", "电费降一截，冷风瞬间吹透角落。", -60, 0.04 },
    { "p2_f32", "新游戏特权海报张贴", "墙贴特权海报让不少路人停下办卡。", 190, 0.04 },
    { "p2_f33", "包夜老客丢了耳机主动寄回", "前台收好昨夜客人遗落耳机归还，获好评！", 0, 0.08 },
    { "p2_f34", "停水一小时提前蓄水", "水吧提前备足纯净水，泡面供应不断。", 120, 0.04 },
    { "p2_f35", "周末本地高校电竞社包场", "高校电竞社来店打热身赛，欢呼不断。", 720, 0.08 },
    { "p2_f36", "系统升级自动清理垃圾", "重启后开机提速30%，顾客赞真丝滑。", 0, 0.04 },
    { "p2_f37", "深夜加班程序员来避风", "凌晨两点打工人点份猪脚饭配冰可乐。", 110, 0.03 },
    { "p2_f38", "街道办评选模范文明商户", "无未成年与隐患、好评高，获文明牌匾！", 500, 0.10 },
    { "p2_f39", "暑期老带新裂变满座", "老客带同学各送半小时，全天爆满。", 410, 0.05 },
    { "p2_f40", "小刘教你管排班心得", "小刘理顺高峰低谷班表，省了不少人力。", 160, 0.04 },
    { "p2_f41", "包厢隔音棉升级完毕", "大喊打团也不吵外面的单排玩家了。", -120, 0.05 },
    { "p2_f42", "夜间电路巡检排除隐患", "发烫老插排立刻换新，排除事故。", -90, 0.04 },
    { "p2_f43", "顾客点赞椅子太舒服", "工学椅久坐不腰酸，连坐一整天。", 230, 0.05 },
    { "p2_f44", "老顾客回忆起当年挂壁", "聊起大厅啃泡面当年，如今已是老板。", 180, 0.07 },
    { "p2_f45", "城中村旧友来应聘兼职", "靠谱熟人周末帮忙理线看台，麻利。", 150, 0.04 },
}

for _, f in ipairs(FLAVORS) do
    local id, title, body, cashDelta, repDelta = table.unpack(f)
    CORE[#CORE + 1] = {
        id = id, title = title, portrait = "portraits/avatar_p2.png", minDay = 1, cd = 14,
        body = body,
        choices = {
            {
                label = cashDelta > 0 and ("收下 +¥" .. cashDelta) or (cashDelta < 0 and ("处理花费 ¥" .. (-cashDelta)) or "记在心上"),
                fx = { cash = cashDelta, rep = repDelta },
                toast = title .. (repDelta > 0 and string.format(" 口碑+%.2f★", repDelta) or ""),
            },
        },
    }
end

EventsP2.LIST = CORE
return EventsP2
