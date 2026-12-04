-- ============================================================================
-- Npcs: 7 位核心 NPC、网吧前台苏晚晴 & 3 位专属特色组队邻桌熟人
-- ============================================================================
local Npcs = {}

Npcs.DATA = {
    mom = {
        id = "mom", name = "老家妈妈", role = "电话那头的牵挂",
        portrait = "portraits/npc_mom.png",
        startAdded = true,
        desc = "隔几天打电话叮嘱你吃饭，寄钱能宽裕家里。",
    },
    xiaoliu = {
        id = "xiaoliu", name = "网管小刘", role = "20岁 · 夜班网管",
        portrait = "portraits/npc_xiaoliu.png",
        startAdded = true,
        desc = "夜班网管，嘴贫心软，消息最灵通。",
    },
    laowang = {
        id = "laowang", name = "老王", role = "58岁 · 网吧老板",
        portrait = "portraits/npc_laowang.png",
        startAdded = true,
        desc = "58岁网吧老板，盘算着把店转手。",
    },
    abiao = {
        id = "abiao", name = "收金老哥阿彪", role = "线下游戏币渠道",
        portrait = "portraits/npc_abiao.png",
        startAdded = true,
        desc = "线下收金贩子，熟了可先款后货。",
    },
    baoge = {
        id = "baoge", name = "放款大哥·豹哥", role = "高息应急周转",
        portrait = "portraits/npc_baoge.png",
        startAdded = false,
        unlockHint = "第3天手头紧(<¥60)或第4天解锁",
        requestFrom = "网吧门口熟人推QQ名片",
        requestMsg = "听兄弟说你在极速网吧搬砖手头紧？加个QQ，周转不求人，几百几千分钟到账，日息12%别逾期就行。",
        desc = "高息周转大哥，砍头息+日息12%，慎借！",
    },
    bosslady = {
        id = "bosslady", name = "陪玩店老板娘", role = "《比心》派单中介",
        portrait = "portraits/npc_bosslady.png",
        startAdded = false,
        unlockHint = "第3天或第2天体验《比心连麦》解锁",
        requestFrom = "比心公会派单管理推送",
        requestMsg = "看你在大厅连麦嗓音还不错？加姐QQ，姐给你推流量池帮新人涨粉！",
        desc = "比心公会中介，能给直播间引流涨粉。",
    },
    haoge = {
        id = "haoge", name = "榜一大哥·豪哥", role = "直播间金主",
        portrait = "portraits/npc_haoge.png",
        startAdded = false,
        unlockHint = "《比心连麦》粉丝达到 120 解锁",
        requestFrom = "来自《比心连麦》直播间榜一",
        requestMsg = "刚才在比心房间听你整活挺乐呵，加哥个QQ，下次开麦喊一声，哥来给你刷火箭！",
        desc = "包厢土豪常客，粉丝够了会刷火箭。",
    },
    feijie = {
        id = "feijie", name = "代练派单·飞姐", role = "高价急单中介",
        portrait = "portraits/npc_feijie.png",
        startAdded = false,
        unlockHint = "第2天且资产≥¥220 或第3天解锁",
        requestFrom = "来自「南城代练QQ接单群」",
        requestMsg = "群里看到你战绩挺稳啊，加我QQ，限时《农药峡谷》高价急单直接派给你，过期可就没了！",
        desc = "农药QQ派单头子，发大老板单与高价包赔单",
    },
    kshen = {
        id = "kshen", name = "摸金老炮·K神", role = "八宝粥行动大神",
        portrait = "portraits/npc_kshen.png",
        startAdded = false,
        unlockHint = "第3天起《八宝粥》熟练≥16或摸大红解锁",
        requestFrom = "来自《八宝粥行动》撤离频道",
        requestMsg = "刚才看你那波拉枪撤离有点东西，加个好友，每天私发几个隐藏保险箱刷新点位。",
        desc = "八宝粥老炮，私发隐藏保险箱点位。",
    },
    laoli = {
        id = "laoli", name = "挂壁哥老李", role = "住网吧三年的同行",
        portrait = "portraits/npc_laoli.png",
        startAdded = false,
        unlockHint = "第4天且资产≥¥450 或第5天解锁",
        requestFrom = "大厅沙发附近的人",
        requestMsg = "小老弟，天天看你深夜刷图挺拼，加个QQ，有二手高性价比外设我推给你。",
        desc = "住网吧三年的老哥，有二手外设门路。",
    },
    laozhao = {
        id = "laozhao", name = "五开号商·老赵", role = "藏宝阁资深号商",
        portrait = "portraits/npc_laozhao.png",
        startAdded = false,
        unlockHint = "第6天且资产≥¥1,500 或第7天解锁",
        requestFrom = "收金老哥阿彪推荐名片",
        requestMsg = "听阿彪说你想攒钱搞《梦幻东游》五开号？加老赵一个，这行几千块一组号水深，我给你拿内部88折批价。",
        desc = "资深五开号商，买号能给88折批价。",
    },
    qiangge = {
        id = "qiangge", name = "强哥", role = "打金工作室老板",
        portrait = "portraits/npc_qiangge.png",
        startAdded = false,
        unlockHint = "第7天且资产≥¥2,600 或开启工作室解锁",
        requestFrom = "城中村招工信息联系人",
        requestMsg = "听说你最近在极速网吧多开很稳？加个QQ交个朋友，工作室防封风向随时交流。",
        desc = "打金工作室老板，懂防封，也能去顶班。",
    },
}

Npcs.ORDER = {
    "mom", "baoge", "xiaoliu", "abiao", "laowang",
    "bosslady", "haoge", "feijie", "kshen", "laoli", "laozhao", "qiangge",
}

function Npcs.Get(id)
    return Npcs.DATA[id] or Npcs.DATA.xiaoliu
end

-- ============================================================================
-- 前台长期对接美女 NPC「苏晚晴」：嘴硬心软 · 熬夜御姐
-- ============================================================================
Npcs.SUWANQING = {
    id = "suwanqing",
    name = "苏晚晴",
    role = "极速网吧前台 · 值班主管",
    personality = "嘴硬心软 · 熬夜御姐",
    portrait = "portraits/npc_suwanqing.png",
    vipTrust = 50,
    teaTrust = 35,
    desc = "守着吧台和收银台的美女网管。嘴上总嫌你半夜又点泡面伤胃，背地里却悄悄给你留热水和靠谱机位。",
}

function Npcs.GetSuWanqingDialogue(s)
    if not s or not s.p1 then
        return "38号机刚开？要加钟还是点热面跟姐说一声，别硬扛到趴桌。"
    end
    local p1 = s.p1
    local sq = p1.suwanqing or { trust = 18 }
    local trust = sq.trust or 18
    local st = p1.st or {}
    local m = (s.minute or 0) % 1440

    if (st.en or 100) < 25 then
        return "眼圈黑成这样还盯屏幕？赶紧去开个钟点间睡会儿，倒在桌子上算谁的！"
    elseif (s.cash or 0) < 15 then
        return "兜里就剩几块钱了还敢死磕大厅？先稳住别乱冲高押金单，缺热水找我倒。"
    elseif m >= 2 * 60 and m < 6 * 60 then
        return "凌晨了还在刷图呢？我刚烧了壶红枣热茶，撑不住就过来歇口气。"
    elseif trust >= 50 then
        return "老熟人了，点吧台泡面饮料全给你按9折算账，别让老王看见就行~"
    elseif trust >= 30 then
        return "今天手气看着还行？渴了直接叫我，给你拿最冰的可乐、最烫的卤蛋面。"
    elseif p1.nightPass then
        return "包夜给你锁到明早8点了。机子有卡顿或者桌边垃圾满了随时喊我收拾。"
    end
    return "38号机是吧？吃喝、换好机位还是借躺休息都在我这办，少干蠢事多留心眼。"
end

-- ============================================================================
-- 邻桌交友系统 3 位真实网吧熟人（各有专精组队游戏，需攒够好感方可组队）
-- ============================================================================
Npcs.BUDDIES = {
    ajie = {
        id = "ajie",
        name = "阿杰",
        seatLabel = "37号机 · 隔壁左座",
        role = "老牌搬砖哥",
        portrait = "portraits/buddy_ajie.png",
        treatName = "请喝冰红牛",
        treatCost = 10,
        treatBonusFx = { mo = 4, en = 4 },
        borrowMax = 150,
        borrowMinTrust = 65,
        squadMinTrust = 45,
        specialtyGames = { gold = true },
        specialtyShort = "《毒奶粉》",
        specialtyLabel = "《毒奶粉·搬砖记》金币产出 +25%",
        squadBonus = 0.25,
        bigRedBonus = 0,
        activity = "正全屏三开刷《毒奶粉》搬砖图",
        desc = "混了五年网吧的搬砖老油条。只擅长刷《毒奶粉·搬砖记》，拉他组队连坐 3 小时产币直增 25%，混极熟才能借急用钱。",
        chatLines = {
            "「今天这几张图爆率还行，记得出金走熟人渠道稳当点。」",
            "「多开几把《毒奶粉》叫上我！双人同步带图快一截。」",
            "「大厅老机器开三个窗就开始掉帧了，记得点内存清理！」",
        },
    },
    dapeng = {
        id = "dapeng",
        name = "大鹏",
        seatLabel = "39号机 · 隔壁右座",
        role = "八宝粥摸金哥",
        portrait = "portraits/buddy_dapeng.png",
        treatName = "合买加肠面",
        treatCost = 8,
        treatBonusFx = { fu = 12, mo = 4 },
        borrowMax = 120,
        borrowMinTrust = 65,
        squadMinTrust = 45,
        specialtyGames = { raid = true },
        specialtyShort = "《八宝粥行动》",
        specialtyLabel = "《八宝粥行动》收益 +25% · 大红率 +2%",
        squadBonus = 0.25,
        bigRedBonus = 0.02,
        activity = "在《八宝粥行动》蹲保险箱撤离点",
        desc = "专精《八宝粥行动》的架枪队友。拉他双排摸金 3 小时，不仅战利品 +25%，摸出「大红」概率额外提升 2%！",
        chatLines = {
            "「哥们这波面真香，晚点回满血咱俩直接双排进场搜高资点！」",
            "「刚才在航天区差点被偷背身，真缺个会架撤离点的双排兄弟！」",
            "「等咱俩更熟了，直接组队进核心区抢大红！」",
        },
    },
    xiaoya = {
        id = "xiaoya",
        name = "小雅",
        seatLabel = "电竞B12 · 邻区高手",
        role = "女高手/连麦",
        portrait = "portraits/buddy_xiaoya.png",
        treatName = "请喝冰可乐",
        treatCost = 12,
        treatBonusFx = { mo = 9, he = 1 },
        borrowMax = 100,
        borrowMinTrust = 70,
        squadMinTrust = 50,
        specialtyGames = { boost = true, companion = true },
        specialtyShort = "《农药峡谷》/《比心连麦》",
        specialtyLabel = "《农药峡谷》胜率+10%赚+22% / 《比心连麦》收益+22%",
        squadBonus = 0.22,
        bigRedBonus = 0,
        activity = "240Hz高刷屏单排带老板推水晶",
        desc = "电竞区颜值能打、意识拉满的女高手兼职连麦。混熟后组队 3 小时，打《农药峡谷》或《比心连麦》效率狂飙 +22%！",
        chatLines = {
            "「大厅那边是不是又吵又卡？赚够网费赶紧换来电竞区开黑呀！」",
            "「接比心连麦记得保持好心情，心情高时老板随手就刷大红包。」",
            "「等你跟我好感够了叫我双排，排位连胜包稳！」",
        },
    },
    laoli = {
        id = "laoli", name = "老李", seatLabel = "大厅休息区", role = "全能老油条",
        portrait = "portraits/npc_laoli.png",
        specialtyGames = { gold = true, raid = true, boost = true, companion = true },
        specialtyShort = "全能搭子", squadBonus = 0.16, bigRedBonus = 0,
    },
    akai = {
        id = "akai", name = "阿凯", seatLabel = "电竞B06", role = "巅峰打手",
        portrait = "portraits/npc_kshen.png",
        specialtyGames = { boost = true },
        specialtyShort = "《农药峡谷》", squadBonus = 0.22, bigRedBonus = 0,
    },
    dayong = {
        id = "dayong", name = "大勇", seatLabel = "包厢V01", role = "硬核搜打撤",
        portrait = "portraits/npc_abiao.png",
        specialtyGames = { raid = true },
        specialtyShort = "《八宝粥行动》", squadBonus = 0.22, bigRedBonus = 0.02,
    },
    yanjing = {
        id = "yanjing", name = "眼镜哥", seatLabel = "电竞B09", role = "多开脚本流",
        portrait = "portraits/npc_laozhao.png",
        specialtyGames = { gold = true, account = true },
        specialtyShort = "《毒奶粉》", squadBonus = 0.22, bigRedBonus = 0,
    },
    alin = {
        id = "alin", name = "阿琳", seatLabel = "包厢V02", role = "语音气氛组",
        portrait = "portraits/npc_feijie.png",
        specialtyGames = { companion = true },
        specialtyShort = "《比心连麦》", squadBonus = 0.22, bigRedBonus = 0,
    },
}

Npcs.BUDDY_ORDER = { "ajie", "dapeng", "xiaoya" }

function Npcs.BuddyMatchesGame(buddyId, gameKey)
    local b = buddyId and Npcs.BUDDIES[buddyId]
    if not b or not b.specialtyGames or not gameKey then return false end
    return b.specialtyGames[gameKey] == true
end

-- ============================================================================
-- 网吧实时环境音 / 邻桌低语 / 吧台广播（全无烟网吧氛围）
-- ============================================================================
Npcs.CAFE_CHATTER = {
    "隔壁37号机阿杰低声：“兄弟这把要出稀有了！待会儿请你喝红牛！”",
    "吧台广播（苏晚晴）：“38号机的红烧加蛋面煮好了，端走小心烫手。”",
    "远处五连坐电竞区爆发吼声：“开大开大！保我输出别让刺客切了！”",
    "隔壁39号机大鹏“吸溜”一口泡面汤：“真香，通宵就指着这碗活命。”",
    "机械键盘“噼里啪啦”清脆敲击声此起彼伏，泡面香气混着冷气飘满大厅…",
    "过道脚步声停了一下：苏晚晴顺手帮你压好了晃动的网线水晶头。",
    "后排情侣包厢传来小声欢笑，耳机里突然响起熟悉的企鹅“嘀嘀嘀”提示音。",
    "门外路过夜宵推车摇铃：“炒粉烤冷面…” 深夜无烟网吧空调冷风吹得正舒服。",
}

-- ============================================================================
-- 沉浸面对面交互对话脚本（吧台苏晚晴 / 邻桌熟人）
-- ============================================================================
Npcs.SUWANQING_CHATS = {
    {
        npcLine = "盯屏幕盯得眼皮快合上了吧？刷得顺手吗，别只顾着肝忘了看卡里余额哟。",
        choices = {
            {
                text = "还行！晚晴姐推荐哪个区性价比最高？",
                reply = "刚攒起步资金先老实坐大厅 ¥4/h 最省；手头宽松想双开刷图再去电竞区 ¥7/h，熬夜过夜直接去包厢更稳当。",
                trustDelta = 6, fx = { mo = 5 },
            },
            {
                text = "谢姐记挂！忙完这单给你带杯热饮~",
                reply = "算你小子会说话。顺手给你桌面理了理线，卡里有钱才不断电，省着点花。",
                trustDelta = 7, fx = { mo = 6 },
            },
            {
                text = "今天店里有没有稽查或者老板的消息？",
                reply = "刚才老王又在看转让群，好像最近真想出手。这事你自己心里有数就行，别往外传。",
                trustDelta = 5, fx = { mo = 4, trust_laowang = 2 },
            },
        },
    },
    {
        npcLine = "都这个点了还泡在机房里？我们这禁烟网吧空气比老店强多了，但也别天天啃泡面把胃熬坏。",
        choices = {
            {
                text = "有晚晴姐盯着我心里踏实多了！",
                reply = "少贫嘴，赶紧去加个钟或者吃口热饭，好感攒到 50 吧台全场给你打 9 折。",
                trustDelta = 6, fx = { mo = 5 },
            },
            {
                text = "冲！攒够钱我也想盘家网吧自己当老板",
                reply = "行啊，有志气！等你真把王哥这家盘下来，姐第一个留下来帮你管账。",
                trustDelta = 7, fx = { mo = 7 },
            },
        },
    },
}

Npcs.BUDDY_CHATS = {
    ajie = {
        {
            npcLine = "兄弟，你《毒奶粉》刷得咋样？大厅机子别一口气拉满特效，容易掉帧卡顿。",
            choices = {
                {
                    text = "杰哥求教！哪张图出无色币最稳？",
                    reply = "稳着搬全图就行了，熟练度拉起来后单开保底，多开更是起飞！好感到 45 喊我双排再给你加 25%！",
                    trustDelta = 4, fx = { mo = 4 },
                },
                {
                    text = "等手头宽裕咱俩双排整两把！",
                    reply = "没毛病，我就坐你左手 37 号机，随时拍我肩膀！",
                    trustDelta = 4, fx = { mo = 5 },
                },
            },
        },
    },
    dapeng = {
        {
            npcLine = "嘘——听声辨位呢！刚刚八宝粥图里差点被老六阴，吓我一跳。",
            choices = {
                {
                    text = "大鹏哥真出过大红吗？教我几招！",
                    reply = "当然！新手期熟练度低收益看着少，熬到中后期加上双排保底，开出非洲之心直接吃一整周！",
                    trustDelta = 4, fx = { mo = 4 },
                },
                {
                    text = "稳住！攒够交情咱俩双排去核心区摸金",
                    reply = "必须的！有我架枪你安心开保险，大红概率都高一截！",
                    trustDelta = 4, fx = { mo = 5 },
                },
            },
        },
    },
    xiaoya = {
        {
            npcLine = "大厅那边是不是键盘手感有点硬？我看你在《农药峡谷》手速还挺快嘛~",
            choices = {
                {
                    text = "雅姐带带我！连麦接单怎么多拿红包？",
                    reply = "接《比心连麦》千万别丧着脸，先把心情拉到 45 以上！好感攒到 50 咱俩双排上分更稳！",
                    trustDelta = 4, fx = { mo = 5 },
                },
                {
                    text = "等换去电竞区机子就去找你连坐！",
                    reply = "好呀，电竞 B12 我给你留着旁边的空座~",
                    trustDelta = 4, fx = { mo = 6 },
                },
            },
        },
    },
}

Npcs.PHONE_CHATS = {
    mom = {
        topicLabel = "唠唠最近情况",
        npcLine = "孩子，城里天气多变，夜里凉可别总啃泡面凑合，吃饱穿暖比啥都重要。",
        choices = {
            {
                text = "妈我今天吃热乎饭了，正存钱呢！",
                reply = "那就好！你自己照顾好自己，爸妈在老家都挺好的，别舍不得买饭吃。",
                trustDelta = 4, fx = { mo = 6 },
            },
            {
                text = "过几天手头宽松就给你寄生活费",
                reply = "妈不缺这点钱，你一个人在外面留足备用金才是正事！",
                trustDelta = 4, fx = { mo = 5 },
            },
        },
    },
    abiao = {
        topicLabel = "打听明日金价风向",
        npcLine = "兄弟，圈里大单明天可能动一波，你要问哪款币的行情？",
        choices = {
            {
                text = "看看无色币 / 摸金币最近走势",
                reply = "稳当出货优先盯紧高汇价时段，满 0.5 万点「出金」秒结，信誉到了还能提前垫付。",
                trustDelta = 4, fx = { mo = 2 },
            },
            {
                text = "一刀999元宝值不值得压仓？",
                reply = "私服元宝波动贼大，GM 随时可能关服跑路！赚到就赶紧出金别死捂！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    laowang = {
        topicLabel = "打听网吧经营内幕",
        npcLine = "小伙子每天准点打卡比我这当老板的还勤快，最近坐着机子还顺手吧？",
        choices = {
            {
                text = "王哥这极速网吧一共多少台机器？",
                reply = "总共 28 台机，大厅、电竞、包厢三块撑着。我腰真不行了，将来你要真干得成规模，老哥优先转给你！",
                trustDelta = 4, fx = { mo = 4 },
            },
            {
                text = "王哥有空传授点管店经验呗",
                reply = "开网吧核心就两条：机子不能卡、晚晴看着水吧账别乱。好好干！",
                trustDelta = 4, fx = { mo = 4 },
            },
        },
    },
    xiaoliu = {
        topicLabel = "让小刘帮看机子",
        npcLine = "哥们，你 38 号机这排网口我刚才擦了擦灰，有卡顿随时喊我重连哈。",
        choices = {
            {
                text = "刘哥夜班辛苦，回头一起宵夜！",
                reply = "够意思！晚上我多留意着你那排机器的带宽分配~",
                trustDelta = 4, fx = { mo = 4 },
            },
            {
                text = "最近哪排机子最稳不卡顿？",
                reply = "靠空调风口那几台最稳，回头你有空点电脑也能切过去。",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    laoli = {
        topicLabel = "请教省钱挂机路子",
        npcLine = "小老弟，省钱也是一门手艺啊，住网吧三年我也摸清了门道。",
        choices = {
            {
                text = "李哥讲讲城中村租房工作室咋算账",
                reply = "攒够 ¥600 在「出门」租个单间就能买二手机，一天净赚抵得上你死熬两天！",
                trustDelta = 4, fx = { mo = 4 },
            },
            {
                text = "大厅和包厢啥时候开包夜最划算？",
                reply = "晚上 23:00 办包夜最值，一觉睡到早 8 点免小时费还安稳！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    qiangge = {
        topicLabel = "聊工作室与防封技巧",
        npcLine = "小伙子听小刘说你多开手速挺利索？缺本钱可以来我这顶几天班。",
        choices = {
            {
                text = "强哥多开怎么才能降低封号概率？",
                reply = "分屏隔离最稳！别同一台老机器硬开三窗不清理，闲鱼有分屏盒子记得淘一个。",
                trustDelta = 4, fx = { mo = 3 },
            },
            {
                text = "明白，我还是想靠自己攒出工作室",
                reply = "有骨气！实在周转不动再随时找我。",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    bosslady = {
        topicLabel = "问问今日派单行情",
        npcLine = "小帅哥嗓子保重好没？《比心连麦》刚开麦没粉丝很正常，先把直播间气氛炒热攒粉最重要！",
        choices = {
            {
                text = "姐，新人怎么才能涨粉快一点？",
                reply = "心情稳在 45 以上再来接麦！声音越元气越容易被系统推流，攒够 120 粉就有金主大哥留意你啦！",
                trustDelta = 4, fx = { mo = 5 },
            },
            {
                text = "明白，我这就稳住心态冲人气！",
                reply = "这就对了！需要姐帮你冲流量池时点下面「引流推麦」就行~",
                trustDelta = 4, fx = { mo = 5 },
            },
        },
    },
    baoge = {
        topicLabel = "跟豹哥探探社会行情",
        npcLine = "老弟在极速网吧熬夜呢？记着，做人讲信用最要紧，缺钱哥随时拿得出来，可到期不还哥也真上门找人。",
        choices = {
            {
                text = "豹哥利息能给老弟便宜点不？",
                reply = "哈哈想啥呢，哥做的是无抵押快钱，日息 12% 已经是熟人价！真周转不过来就借一笔顶两天，赚到立刻结清！",
                trustDelta = 3, fx = { mo = 1 },
            },
            {
                text = "放心豹哥，我手头稳着才借，绝不赖账",
                reply = "痛快！就喜欢跟明白人打交道。要借要还直接点下面「借钱/还款」。",
                trustDelta = 5, fx = { mo = 2 },
            },
        },
    },
    haoge = {
        topicLabel = "跟榜一大哥套近乎",
        npcLine = "小老弟最近人气涨挺快啊！今晚打算几点在《比心连麦》开播？",
        choices = {
            {
                text = "豪哥今天来我直播间捧个场呗！",
                reply = "必须的！你等会点下面「摇人捧场」，哥忙完手头事就过去挂房给你顶榜面！",
                trustDelta = 5, fx = { mo = 5 },
            },
            {
                text = "直播这行还是得慢慢攒真爱粉啊",
                reply = "这话实在！哥就欣赏脚踏实地不浮躁的主播，坚持过 500 粉起飞贼快！",
                trustDelta = 4, fx = { mo = 4 },
            },
        },
    },
    feijie = {
        topicLabel = "打听峡谷急单行情",
        npcLine = "这会儿巅峰赛和晋级赛挤爆了，群里缺稳当上分打手。",
        choices = {
            {
                text = "飞姐手上有没有加价的稳单？",
                reply = "有倒是有，每天能留给你一单 +30% 酬劳的加急单！记得保持精力充沛别连跪赔押金。",
                trustDelta = 4, fx = { mo = 3 },
            },
            {
                text = "姐平时怎么挑不掉分的老板号？",
                reply = "接单前先练会儿手把熟练度拉上去，用电竞区高刷机胜率能稳涨一截！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    kshen = {
        topicLabel = "请教八宝粥点位技巧",
        npcLine = "摸金这玩意儿切忌贪心，前期手生收益薄很正常，活着进撤离点才是钱。",
        choices = {
            {
                text = "K神哪张图最容易刷「非洲之心」大红？",
                reply = "熟练度拉到 40 以上再去冲高爆点位！点下面「要保险点位」哥把今天摸金高概率航线发你。",
                trustDelta = 4, fx = { mo = 4 },
            },
            {
                text = "难怪开《八宝粥》不能再多开别的游戏",
                reply = "那是，听声辨位慢半秒成盒的就是你。单开专注干就完了！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    laozhao = {
        topicLabel = "咨询梦幻东游买号行价",
        npcLine = "现在想在藏宝阁配齐一组像样的五开成品号，正常市价怎么也得 ¥5,800 起步。",
        choices = {
            {
                text = "赵哥帮我盯一组性价比高的五开号呗！",
                reply = "行，咱们熟了不算外人！点下面「内部88折券」就能省下 ¥696 买号本金，不过记得攒够了再入手。",
                trustDelta = 5, fx = { mo = 4 },
            },
            {
                text = "一组五开回本大概要刷多久？",
                reply = "看你勤快程度和有没有爆神装，运气好出一件无级别直接回半口血！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
}

Npcs.MOM_VIDEO_SCRIPT = {
    opener = "（视频接通，屏幕那头妈妈正围着围裙在厨房笑）“儿子！看你背景这灯光，这会儿刚下班歇着呢？脸上看着有精神没？”",
    choices = {
        {
            text = "镜头照照刚吃的热饭",
            momReply = "“看着有菜有肉妈就踏实啦！在外面别省着肚子，照顾好身体比挣多少钱都重要。”",
            meReply = "“放心吧妈，我现在顿顿按时吃饭呢，一点没亏待自己！”",
        },
        {
            text = "汇报攒钱开店的大目标",
            momReply = "“哟，我儿子还真是干大事的料！一步一步稳着来，累了就早点睡，别熬通宵伤眼睛。”",
            meReply = "“嗯！等我在南城干出名堂，接你和爸过来转转！”",
        },
    },
}

-- ============================================================================
-- 怀旧企鹅 QQ 桌面彩蛋消息
-- ============================================================================
Npcs.QQ_MESSAGES = {
    {
        id = "teacher",
        sender = "辅导员·老张",
        tag = "班群私聊",
        time = "19:15",
        body = "晚上自习点名怎么没看到你？室友说你又溜去校外极速网吧了？明天上午必须把课程作业交到群里！",
        replies = {
            { label = "我拉肚子在买药马上回", mo = 3, cash = 0, toast = "回完消息心跳加快：偷偷翘晚自习打游戏的感觉回来了！" },
            { label = "已发室友代交，收到！", mo = 4, cash = 0, toast = "敷衍成功！继续安心坐在38号机刷图搬砖" },
        },
    },
    {
        id = "ajie_qq",
        sender = "隔壁37号·阿杰",
        tag = "网吧熟人",
        time = "19:42",
        body = "兄弟，你电脑这波图刷完了没？多来「邻桌」跟我聊聊混熟点，回头拉我双排打团效率直接涨一截！",
        replies = {
            { label = "行啊，待会请你喝冰可乐！", trustBuddy = "ajie", mo = 3, toast = "与阿杰约好以后组队（阿杰好感+3，心情+3）" },
            { label = "先各自肝一会，晚点组", trustBuddy = "ajie", mo = 2, toast = "阿杰发了个[抠鼻]：稳住节奏！（阿杰好感+2）" },
        },
    },
    {
        id = "abiao_qq",
        sender = "收金渠道·阿彪",
        tag = "线下金商",
        time = "20:08",
        body = "今晚毒奶粉金币刚需急收，比白天大盘高几个点。手里有货满0.5万可以直接点下方「行情出金」找我过单。",
        replies = {
            { label = "OK，攒一波找你出货", gold = 1.5, toast = "阿彪顺手发了点小单尝鲜（仓库+1.5万毒奶粉金币）" },
            { label = "先看行情稳不稳再说", mo = 2, toast = "稳住心态不踩坑（心情+2）" },
        },
    },
    {
        id = "wanqing_qq",
        sender = "吧台·苏晚晴",
        tag = "网管姐姐",
        time = "21:30",
        body = "38号机桌面那两个空可乐罐快堆成山了哈，别等我拿大垃圾袋亲自站在你身后瞪你。",
        replies = {
            { label = "收到姐，马上收拾桌面！", trustSq = 3, mo = 2, toast = "苏晚晴回了个白眼表情，嘴角其实藏不住笑（晚晴好感+3）" },
            { label = "晚晴姐顺便留根烤肠呗~", trustSq = 2, fu = 4, toast = "嘴甜奏效！苏晚晴给你捎了根热烤肠（晚晴好感+2，饱腹+4）" },
        },
    },
}

return Npcs
