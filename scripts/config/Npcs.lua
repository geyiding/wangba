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
        id = "baoge", name = "周转帮手·豹哥", role = "应急周转协助",
        portrait = "portraits/npc_baoge.png",
        startAdded = false,
        unlockHint = "第3天手头紧(<¥60)或第4天解锁",
        requestFrom = "网吧门口熟人推企聊名片",
        requestMsg = "手头紧加企聊！极速到账，按日收服务费，记得按时结算。",
        desc = "应急周转帮手，先扣服务费+按日服务费，请按需使用。",
    },
    bosslady = {
        id = "bosslady", name = "陪玩店老板娘", role = "《暖心》派单中介",
        portrait = "portraits/npc_bosslady.png",
        startAdded = false,
        unlockHint = "第3天或第2天体验《暖心连麦》解锁",
        requestFrom = "暖心公会派单管理推送",
        requestMsg = "嗓音不错呀，加姐企聊给你推流量涨粉！",
        desc = "暖心公会中介，能给直播间引流涨粉。",
    },
    haoge = {
        id = "haoge", name = "榜一大哥·豪哥", role = "直播间金主",
        portrait = "portraits/npc_haoge.png",
        startAdded = false,
        unlockHint = "《暖心连麦》粉丝达到 120 解锁",
        requestFrom = "来自《暖心连麦》直播间榜一",
        requestMsg = "直播挺乐呵，加企聊开麦喊哥，给你刷火箭！",
        desc = "包厢土豪常客，粉丝够了会刷火箭。",
    },
    feijie = {
        id = "feijie", name = "代练派单·飞姐", role = "高价急单中介",
        portrait = "portraits/npc_feijie.png",
        startAdded = false,
        unlockHint = "第2天且资产≥¥220 或第3天解锁",
        requestFrom = "来自「南城代练企聊接单群」",
        requestMsg = "战绩挺稳啊，加企聊接《农药峡谷》高价急单！",
        desc = "农药企聊派单头子，发大老板单与高价包赔单",
    },
    kshen = {
        id = "kshen", name = "摸金老炮·K神", role = "八宝粥行动大神",
        portrait = "portraits/npc_kshen.png",
        startAdded = false,
        unlockHint = "第3天起《八宝粥》熟练≥16或摸大红解锁",
        requestFrom = "来自《八宝粥行动》撤离频道",
        requestMsg = "拉枪撤离不错！加好友私发你保险箱点位。",
        desc = "八宝粥老炮，私发隐藏保险箱点位。",
    },
    laoli = {
        id = "laoli", name = "挂壁哥老李", role = "住网吧三年的同行",
        portrait = "portraits/npc_laoli.png",
        startAdded = false,
        unlockHint = "第4天且资产≥¥450 或第5天解锁",
        requestFrom = "大厅沙发附近的人",
        requestMsg = "深夜刷图挺拼，加企聊推你高性价比二手外设。",
        desc = "住网吧三年的老哥，有二手外设门路。",
    },
    laozhao = {
        id = "laozhao", name = "五开号商·老赵", role = "藏宝楼资深号商",
        portrait = "portraits/npc_laozhao.png",
        startAdded = false,
        unlockHint = "第6天且资产≥¥1,500 或第7天解锁",
        requestFrom = "收金老哥阿彪推荐名片",
        requestMsg = "搞《梦幻东游》五开号？加老赵拿内部88折！",
        desc = "资深五开号商，买号能给88折批价。",
    },
    qiangge = {
        id = "qiangge", name = "强哥", role = "打金工作室老板",
        portrait = "portraits/npc_qiangge.png",
        startAdded = false,
        unlockHint = "第7天且资产≥¥2,600 或开启工作室解锁",
        requestFrom = "城中村招工信息联系人",
        requestMsg = "多开挺稳啊？加个企聊交流防封风向。",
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
    teaTrust = 35,
    vipTrust = 50,
    rechargeBonusTrust = 65,
    retainTrust = 75,
    rechargeBonusRate = 0.15,
    desc = "35热茶·50打折·65加赠·75留任。",
}

function Npcs.GetSuWanqingDialogue(s)
    if not s or not s.p1 then
        return "加钟、点热面喊姐一声，别硬扛到趴桌。"
    end
    local p1 = s.p1
    local sq = p1.suwanqing or { trust = 18 }
    local trust = sq.trust or 18
    local st = p1.st or {}
    local m = (s.minute or 0) % 1440

    if (st.en or 100) < 25 then
        return "眼圈黑成这样还盯屏幕？快去开间房睡会儿！"
    elseif (s.cash or 0) < 15 then
        return "兜里没几个钱别乱冲高押金单，热水管够。"
    elseif trust >= (Npcs.SUWANQING.retainTrust or 75) then
        return "你盘下店姐就留任前台主管，管账补货全包啦~"
    elseif trust >= (Npcs.SUWANQING.rechargeBonusTrust or 65) then
        return "自己人待遇：前台充卡再多送15%网费，别张扬！"
    elseif m >= 2 * 60 and m < 6 * 60 then
        return "凌晨还在刷图呢？刚烧的红枣茶，来歇口气。"
    elseif trust >= (Npcs.SUWANQING.vipTrust or 50) then
        return "老熟人了，吃喝吧台全场 9 折，别告诉老王~"
    elseif trust >= (Npcs.SUWANQING.teaTrust or 35) then
        return "红枣热茶给你留好了，渴了随时来前台接。"
    elseif p1.nightPass then
        return "包夜锁到明早8点。卡顿或收垃圾喊我。"
    end
    return "吃喝、换区都找我，有空搭把手理下货架也行。"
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
        treatName = "请喝冰能量饮",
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
        activity = "全屏三开刷《毒奶粉》搬砖图",
        desc = "五年老搬砖油条，组队连坐产币 +25%。",
        chatLines = {
            "「今天掉率还行，出金走熟人渠道稳。」",
            "「多开叫上我！双人带图快一截。」",
            "「老机开三窗掉帧，记得点内存清理！」",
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
        activity = "在《八宝粥》蹲保险箱撤离点",
        desc = "《八宝粥》架枪队友，双排收益+25%大红+2%。",
        chatLines = {
            "「面真香！回满血双排进场搜高资点！」",
            "「刚在航天区险被偷，缺个架撤离的！」",
            "「混熟了直接组队进核心区抢大红！」",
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
        specialtyShort = "《农药峡谷》/《暖心连麦》",
        specialtyLabel = "《农药峡谷》胜率+10%赚+22% / 《暖心连麦》收益+22%",
        squadBonus = 0.22,
        bigRedBonus = 0,
        activity = "240Hz高刷屏单排带老板推水晶",
        desc = "电竞区颜值女高手，组队效率飙升 +22%！",
        chatLines = {
            "「大厅又吵又卡？赚够钱来电竞区开黑！」",
            "「连麦保持好心情，老板才顺手刷大包。」",
            "「好感够了叫我双排，排位连胜包稳！」",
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
        specialtyShort = "《暖心连麦》", squadBonus = 0.22, bigRedBonus = 0,
    },
}

Npcs.BUDDY_ORDER = { "ajie", "dapeng", "xiaoya" }

function Npcs.BuddyMatchesGame(buddyId, gameKey)
    local b = buddyId and Npcs.BUDDIES[buddyId]
    if not b or not b.specialtyGames or not gameKey then return false end
    return b.specialtyGames[gameKey] == true
end

-- ============================================================================
-- 网吧实时环境音 / 邻桌低语 / 吧台广播（全文明网吧氛围）
-- ============================================================================
Npcs.CAFE_CHATTER = {
    "37号阿杰：“要出稀有了！待会请你喝能量饮！”",
    "吧台广播：“38号红烧加蛋面好了，小心烫。”",
    "电竞区喊声：“开大开大！保住输出别被切！”",
    "39号大鹏吸溜汤：“通宵就指着这碗面活命。”",
    "机房机械键盘噼啪作响，混着冷气飘满泡面香…",
    "苏晚晴路过顺手帮你压实了晃动的网线水晶头。",
    "后排包厢传出低笑，耳机里突然嘀嘀响起提示音。",
    "外头推车摇铃：“炒粉烤冷面…” 晚风挺舒服。",
}

-- ============================================================================
-- 沉浸面对面交互对话脚本（吧台苏晚晴 / 邻桌熟人）
-- ============================================================================
Npcs.SUWANQING_CHATS = {
    {
        npcLine = "眼皮都打架了？刷图别忘看卡里余额哟。",
        choices = {
            {
                text = "晚晴姐推荐哪个区性价比高？",
                reply = "起步坐大厅¥4/h省钱，稳帧提效换电竞区，熬夜去包厢。",
                trustDelta = 6, fx = { mo = 5 },
            },
            {
                text = "谢姐记挂！忙完给你带热饮~",
                reply = "算你会说话！桌面顺手理好了，卡里多留余额不断电。",
                trustDelta = 7, fx = { mo = 6 },
            },
            {
                text = "今天店里有没有稽查或老板消息？",
                reply = "老王刚又在看转让群，真想出手了，你心里有数别外传。",
                trustDelta = 5, fx = { mo = 4, trust_laowang = 2 },
            },
        },
    },
    {
        npcLine = "都几点了还泡机房？别天天啃泡面把胃熬坏。",
        choices = {
            {
                text = "有晚晴姐盯着心里踏实多了！",
                reply = "少贫嘴！好感50打9折、65充卡加赠15%网费。",
                trustDelta = 6, fx = { mo = 5 },
            },
            {
                text = "攒够钱我也想盘家网吧当老板！",
                reply = "有志气！好感满75等你盘下店，姐免费留任帮你管前台！",
                trustDelta = 7, fx = { mo = 7 },
            },
        },
    },
    {
        npcLine = "收银台扫码枪又卡纸，货架上泡面还乱成一团……",
        choices = {
            {
                text = "我帮姐摆货修机，顺手的事！",
                reply = "算你勤快！吧台理货、修收银机和带夜宵都算人情~",
                trustDelta = 6, fx = { mo = 5 },
            },
            {
                text = "姐熬夜辛苦，下班别急着走喝杯热茶。",
                reply = "就你会疼人。真当上老板可别忘了留住姐这个老前台。",
                trustDelta = 7, fx = { mo = 6 },
            },
        },
    },
}

Npcs.BUDDY_CHATS = {
    ajie = {
        {
            npcLine = "大厅机别拉满特效，容易掉帧卡顿。",
            choices = {
                {
                    text = "杰哥求教！哪张图出无色币最稳？",
                    reply = "稳搬全图！熟练高了多开起飞，好感45喊我加25%！",
                    trustDelta = 4, fx = { mo = 4 },
                },
                {
                    text = "宽裕点咱俩双排整两把！",
                    reply = "没毛病，我就坐你左手边，随时拍肩！",
                    trustDelta = 4, fx = { mo = 5 },
                },
            },
        },
    },
    dapeng = {
        {
            npcLine = "嘘——听声辨位呢！差点被老六阴，吓一跳。",
            choices = {
                {
                    text = "大鹏哥真出过大红吗？教几招！",
                    reply = "当然！熬过低熟双排保底，开出非洲之心吃一周！",
                    trustDelta = 4, fx = { mo = 4 },
                },
                {
                    text = "攒够交情双排进核心区摸金！",
                    reply = "必须的！我架枪你搜箱，大红掉率高一截！",
                    trustDelta = 4, fx = { mo = 5 },
                },
            },
        },
    },
    xiaoya = {
        {
            npcLine = "大厅键盘有点硬吧？看你农药手速挺快嘛~",
            choices = {
                {
                    text = "雅姐带带！连麦咋多拿红包？",
                    reply = "先拉心情到45再接麦！好感50咱双排上分更稳！",
                    trustDelta = 4, fx = { mo = 5 },
                },
                {
                    text = "换去电竞区就找你连坐！",
                    reply = "好呀，电竞 B12 旁边的空座给你留着~",
                    trustDelta = 4, fx = { mo = 6 },
                },
            },
        },
    },
}

Npcs.PHONE_CHATS = {
    mom = {
        topicLabel = "唠唠最近情况",
        npcLine = "城里夜凉别总啃泡面，吃饱穿暖比啥都强。",
        choices = {
            {
                text = "妈我今天吃热乎饭了，正存钱呢！",
                reply = "那就好！爸妈都挺好，你自己别舍不得吃饭。",
                trustDelta = 4, fx = { mo = 6 },
            },
            {
                text = "过几天宽裕了给你寄生活费",
                reply = "妈不缺这点钱，你在外留足备用金才是正事！",
                trustDelta = 4, fx = { mo = 5 },
            },
        },
    },
    abiao = {
        topicLabel = "打听明日金价风向",
        npcLine = "明天圈里大单要动，想问哪款币行情？",
        choices = {
            {
                text = "看看无色币 / 摸金币走势",
                reply = "盯紧高汇价，满0.5万点「出金」秒结，熟了可垫付。",
                trustDelta = 4, fx = { mo = 2 },
            },
            {
                text = "一刀999元宝值不值得压仓？",
                reply = "怀旧服波动大随时关服，赚了赶紧出金别死捂！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    laowang = {
        topicLabel = "打听网吧经营内幕",
        npcLine = "天天准点打卡比我还勤快，机子还顺手吧？",
        choices = {
            {
                text = "王哥极速网吧一共多少台机？",
                reply = "一共28台。我腰废了，以后干起来老哥优先转你！",
                trustDelta = 4, fx = { mo = 4 },
            },
            {
                text = "王哥传授点管店经验呗",
                reply = "就两条：机子不能卡，水吧账找晚晴盯紧。好好干！",
                trustDelta = 4, fx = { mo = 4 },
            },
        },
    },
    xiaoliu = {
        topicLabel = "让小刘帮看机子",
        npcLine = "38号机网口刚才擦过灰，卡顿喊我重连。",
        choices = {
            {
                text = "刘哥辛苦，回头一起宵夜！",
                reply = "够意思！晚上多留心给你那排稳带宽~",
                trustDelta = 4, fx = { mo = 4 },
            },
            {
                text = "哪排机子最稳不卡顿？",
                reply = "靠空调风口那几台最稳，有空点电脑切换过去。",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    laoli = {
        topicLabel = "请教省钱挂机路子",
        npcLine = "省钱也是门手艺，住网吧三年我也摸清了门道。",
        choices = {
            {
                text = "李哥讲讲城中村租房工作室咋算账",
                reply = "攒够¥600在「出门」租单间买二手机，一天顶两天！",
                trustDelta = 4, fx = { mo = 4 },
            },
            {
                text = "啥时候开包夜最划算？",
                reply = "晚上23:00包夜到早8点最值，省小时费还稳！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    qiangge = {
        topicLabel = "聊工作室与防封技巧",
        npcLine = "听小刘说你多开手速利索？缺钱来我这顶班。",
        choices = {
            {
                text = "强哥多开怎么降低封号概率？",
                reply = "分屏隔离最稳！别老机硬开三窗，咸鱼淘分屏盒子。",
                trustDelta = 4, fx = { mo = 3 },
            },
            {
                text = "我还是想自己攒出工作室",
                reply = "有骨气！周转不动了随时找我。",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    bosslady = {
        topicLabel = "问问今日派单行情",
        npcLine = "嗓子保重好没？《暖心》先炒热气氛攒粉最重要！",
        choices = {
            {
                text = "姐，新人怎么涨粉快？",
                reply = "心情稳45以上再开麦！满120粉就有大哥留意你啦！",
                trustDelta = 4, fx = { mo = 5 },
            },
            {
                text = "明白，这就稳住心态冲人气！",
                reply = "这就对了！冲流量直接点下方「引流推麦」~",
                trustDelta = 4, fx = { mo = 5 },
            },
        },
    },
    baoge = {
        topicLabel = "跟豹哥探探社会行情",
        npcLine = "熬夜呢？缺钱找哥好使，到期记得按时结算。",
        choices = {
            {
                text = "豹哥服务费能便宜点不？",
                reply = "凭信用周转，熟人服务价，赚到立刻结清！",
                trustDelta = 3, fx = { mo = 1 },
            },
            {
                text = "放心豹哥，稳着周转绝不拖欠",
                reply = "痛快！借还直接点下方「周转/还款」。",
                trustDelta = 5, fx = { mo = 2 },
            },
        },
    },
    haoge = {
        topicLabel = "跟榜一大哥套近乎",
        npcLine = "人气涨挺快啊！今晚几点在《暖心》开播？",
        choices = {
            {
                text = "豪哥今天来直播间捧场呗！",
                reply = "必须的！点「摇人捧场」，哥忙完就过去顶榜！",
                trustDelta = 5, fx = { mo = 5 },
            },
            {
                text = "直播还得慢慢攒真爱粉啊",
                reply = "话实在！哥赏脚踏实地的主播，过500粉起飞贼快！",
                trustDelta = 4, fx = { mo = 4 },
            },
        },
    },
    feijie = {
        topicLabel = "打听峡谷急单行情",
        npcLine = "巅峰晋级挤爆了，群里急缺稳当打手。",
        choices = {
            {
                text = "飞姐手上有没有加价稳单？",
                reply = "每天留你一单 +30% 加急单！别精力低连跪赔押金。",
                trustDelta = 4, fx = { mo = 3 },
            },
            {
                text = "平时怎么稳住老板号胜率？",
                reply = "先练熟练度，换电竞高刷机胜率能稳涨一截！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    kshen = {
        topicLabel = "请教八宝粥点位技巧",
        npcLine = "摸金切忌贪心，活着进撤离点才算进账。",
        choices = {
            {
                text = "K神哪张图易出「非洲之心」？",
                reply = "熟练40以上冲高爆点！点「要保险点位」发你航线。",
                trustDelta = 4, fx = { mo = 4 },
            },
            {
                text = "难怪《八宝粥》禁多开游戏",
                reply = "听声辨位慢半秒就成盒，必须单开专注！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
    laozhao = {
        topicLabel = "咨询梦幻东游买号行价",
        npcLine = "藏宝楼配齐一组五开号，市价得 ¥5,800 起步。",
        choices = {
            {
                text = "赵哥帮盯一组高性价比五开号呗！",
                reply = "不算外人！点「内部88折券」省 ¥696，攒够再买。",
                trustDelta = 5, fx = { mo = 4 },
            },
            {
                text = "五开回本大概要刷多久？",
                reply = "看勤快和运气，出一件无级别神装直接回半口血！",
                trustDelta = 4, fx = { mo = 3 },
            },
        },
    },
}

Npcs.MOM_VIDEO_SCRIPT = {
    opener = "“儿子！刚下班歇着呢？看着气色怎么样？”",
    choices = {
        {
            text = "镜头照照刚吃的热饭",
            momReply = "“有菜有肉我就安心！别省肚子，身体最要紧。”",
            meReply = "“放心妈，顿顿吃热乎的，没亏待自己！”",
        },
        {
            text = "汇报攒钱开店的大目标",
            momReply = "“我儿子有干大事的样！稳着来，累了早点睡。”",
            meReply = "“嗯！干出名堂接你和爸过来转转！”",
        },
    },
}

-- ============================================================================
-- 怀旧企聊 桌面彩蛋消息
-- ============================================================================
Npcs.QQ_MESSAGES = {
    {
        id = "teacher",
        sender = "辅导员·老张",
        tag = "班群私聊",
        time = "19:15",
        body = "晚自习没见人又溜网吧了？明早把作业交群里！",
        replies = {
            { label = "我拉肚子买药马上回", mo = 3, cash = 0, toast = "回完心跳加快：翘自习开黑的感觉回来了！" },
            { label = "已托朋友代交，收到！", mo = 4, cash = 0, toast = "敷衍过关！安心坐网吧继续搬砖" },
        },
    },
    {
        id = "ajie_qq",
        sender = "隔壁37号·阿杰",
        tag = "网吧熟人",
        time = "19:42",
        body = "图刷完没？多来「邻桌」聊聊，混熟双排快一截！",
        replies = {
            { label = "行啊，待会请你喝可乐！", trustBuddy = "ajie", mo = 3, toast = "约好以后组队（阿杰好感+3，心情+3）" },
            { label = "先各自肝一会，晚点组", trustBuddy = "ajie", mo = 2, toast = "阿杰：[抠鼻] 稳住节奏！（好感+2）" },
        },
    },
    {
        id = "abiao_qq",
        sender = "收金渠道·阿彪",
        tag = "线下金商",
        time = "20:08",
        body = "今晚毒奶粉急收高几个点！满0.5万点出金找我。",
        replies = {
            { label = "OK，攒一波找你出货", gold = 1.5, toast = "阿彪发点尝鲜单（仓库+1.5万金币）" },
            { label = "先看行情稳不稳再说", mo = 2, toast = "稳住心态不踩坑（心情+2）" },
        },
    },
    {
        id = "wanqing_qq",
        sender = "吧台·苏晚晴",
        tag = "网管姐姐",
        time = "21:30",
        body = "38号桌空罐快堆成山了，要我拎大袋瞪你吗？",
        replies = {
            { label = "收到姐，马上收拾桌面！", trustSq = 3, mo = 2, toast = "晚晴嘴角藏笑（好感+3）" },
            { label = "晚晴姐顺便留根烤肠呗~", trustSq = 2, fu = 4, toast = "晚晴给你捎了热烤肠（好感+2，饱腹+4）" },
        },
    },
}

return Npcs
