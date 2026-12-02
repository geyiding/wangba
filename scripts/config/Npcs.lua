-- ============================================================================
-- Npcs: 7 位核心 NPC、网吧前台苏晚晴 & 3 位专属特色组队邻桌熟人
-- ============================================================================
local Npcs = {}

Npcs.DATA = {
    xiaoliu = {
        id = "xiaoliu", name = "网管小刘", role = "20岁 · 夜班网管",
        portrait = "portraits/npc_xiaoliu.png",
        desc = "天天值大夜班的同龄网管，嘴贫心软，借你充电线、告诉你网吧真实内幕，盘店后可留用当店长。",
    },
    laowang = {
        id = "laowang", name = "老王", role = "58岁 · 网吧老板",
        portrait = "portraits/npc_laowang.png",
        desc = "极速网吧老老板，年纪大了扛不住熬夜，早早就流露出想把 28 台机器的店转让出去的想法。",
    },
    abiao = {
        id = "abiao", name = "收金老哥阿彪", role = "线下游戏币渠道",
        portrait = "portraits/npc_abiao.png",
        desc = "圈内熟面孔收金贩子。信誉低时容易压款甚至跑路，攒够信誉后可先款后货，经营阶段还能入驻收金点。",
    },
    qiangge = {
        id = "qiangge", name = "强哥", role = "打金工作室老板",
        portrait = "portraits/npc_abiao.png",
        desc = "包吃包住保底 ¥120/天的血汗工作室头子。去干几天能偷师「多开防封技巧」，但干久了失去自由。",
    },
    laoli = {
        id = "laoli", name = "挂壁哥老李", role = "住网吧三年的同行",
        portrait = "portraits/npc_xiaoliu.png",
        desc = "睡大厅沙发比自己家还熟的老油条，教你省钱门道；解锁城中村单间开工作室后可以雇他干活。",
    },
    mom = {
        id = "mom", name = "老家妈妈", role = "电话那头的牵挂",
        portrait = "portraits/npc_mom.png",
        desc = "每隔几天打来电话问你吃得好不好。寄点钱回去能让家里宽裕，你的选择也会改写最终结局。",
    },
    bosslady = {
        id = "bosslady", name = "陪玩店老板娘", role = "派单中介",
        portrait = "portraits/npc_mom.png",
        desc = "手握一大批情绪价值单的派单姐，心情好、设备稳就能给你推高打赏单，抽成规矩。",
    },
}

Npcs.ORDER = { "mom", "xiaoliu", "laowang", "abiao", "laoli", "qiangge", "bosslady" }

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
        treatName = "请喝红牛+烟",
        treatCost = 10,
        treatBonusFx = { mo = 4, en = 2 },
        borrowMax = 150,
        borrowMinTrust = 65,
        squadMinTrust = 45,
        specialtyGames = { gold = true },
        specialtyShort = "《阿拉德搬砖记》",
        specialtyLabel = "《阿拉德搬砖记》金币产出 +25%",
        squadBonus = 0.25,
        bigRedBonus = 0,
        activity = "正全屏三开刷《阿拉德》格蓝迪",
        desc = "混了五年网吧的搬砖老油条。只擅长刷《阿拉德搬砖记》，拉他组队连坐 3 小时产币直增 25%，混极熟才能借急用钱。",
        chatLines = {
            "「今天格蓝迪爆率还行，记得出金走熟人渠道稳当点。」",
            "「多开几把《搬砖记》叫上我！双人同步带图快一截。」",
            "「老机器开三个窗就开始掉帧了，记得点内存清理！」",
        },
    },
    dapeng = {
        id = "dapeng",
        name = "大鹏",
        seatLabel = "39号机 · 隔壁右座",
        role = "摸金老油条",
        portrait = "portraits/buddy_dapeng.png",
        treatName = "合买加肠面",
        treatCost = 8,
        treatBonusFx = { fu = 12, mo = 4 },
        borrowMax = 120,
        borrowMinTrust = 65,
        squadMinTrust = 45,
        specialtyGames = { raid = true },
        specialtyShort = "《三角行动：摸金》",
        specialtyLabel = "《三角行动：摸金》收益 +25% · 大红率 +2%",
        squadBonus = 0.25,
        bigRedBonus = 0.02,
        activity = "在《三角行动》蹲保险箱撤离点",
        desc = "专精《三角行动：摸金》的架枪队友。拉他双排摸金 3 小时，不仅战利品 +25%，摸出「大红」概率额外提升 2%！",
        chatLines = {
            "「哥们借个打火机？这泡面汤你不喝我可全干了啊！」",
            "「刚才在航天基地差点被阴死，真缺个会架撤离点的双排兄弟！」",
            "「等咱俩更熟了，直接双排摸金去抢核心区大红！」",
        },
    },
    xiaoya = {
        id = "xiaoya",
        name = "小雅",
        seatLabel = "电竞B12 · 邻区高手",
        role = "女高手/陪玩",
        portrait = "portraits/buddy_xiaoya.png",
        treatName = "请喝冰可乐",
        treatCost = 12,
        treatBonusFx = { mo = 9, he = 1 },
        borrowMax = 100,
        borrowMinTrust = 70,
        squadMinTrust = 50,
        specialtyGames = { boost = true, companion = true },
        specialtyShort = "《代打》/《陪玩》",
        specialtyLabel = "《代打》胜率+10%赚+22% / 《陪玩》收益+22%",
        squadBonus = 0.22,
        bigRedBonus = 0,
        activity = "240Hz高刷屏单排带老板推水晶",
        desc = "电竞区颜值能打、意识拉满的女高手兼职陪玩。混熟后组队 3 小时，打《王者代打》或连麦《陪玩》效率狂飙 +22%！",
        chatLines = {
            "「大厅那边是不是又吵又卡？赚够网费赶紧换来电竞区开黑呀！」",
            "「接陪玩单记得保持好心情，心情高时老板随手就刷个几十块大红包。」",
            "「等你跟我好感够了叫我双排，代打连胜包稳！」",
        },
    },
}

Npcs.BUDDY_ORDER = { "ajie", "dapeng", "xiaoya" }

function Npcs.BuddyMatchesGame(buddyId, gameKey)
    local b = buddyId and Npcs.BUDDIES[buddyId]
    if not b or not b.specialtyGames or not gameKey then return false end
    return b.specialtyGames[gameKey] == true
end

-- ============================================================================
-- 网吧实时环境音 / 邻桌低语 / 吧台广播
-- ============================================================================
Npcs.CAFE_CHATTER = {
    "隔壁37号机阿杰低声：“兄弟借个火…这把出粉装请你抽华子！”",
    "吧台广播（苏晚晴）：“38号机的红烧加蛋面煮好了，自己过来端一下。”",
    "远处五连坐电竞区爆发吼声：“开大开大！保我输出别让刺客切了！”",
    "隔壁39号机大鹏“吸溜”一口泡面汤：“真香，通宵就指着这碗活命。”",
    "机械键盘“噼里啪啦”清脆敲击声此起彼伏，烟味混着泡面香飘满大厅…",
    "过道脚步声停了一下：苏晚晴顺手帮你压好了晃动的网线水晶头。",
    "后排情侣包厢传来小声欢笑，耳机里突然响起熟悉的企鹅“嘀嘀嘀”提示音。",
    "门外路过夜宵推车摇铃：“炒粉烤冷面…” 深夜网吧空调冷风吹得正舒服。",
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
        body = "兄弟，你电脑这波图刷完了没？多跟我聊聊混熟点，回头拉我双排刷格蓝迪效率直接涨一截！",
        replies = {
            { label = "行啊，待会请你喝罐红牛！", trustBuddy = "ajie", mo = 3, toast = "与阿杰约好以后组队（阿杰好感+3，心情+3）" },
            { label = "先各自肝一会，晚点组", trustBuddy = "ajie", mo = 2, toast = "阿杰发了个[抠鼻]：稳住节奏！（阿杰好感+2）" },
        },
    },
    {
        id = "abiao_qq",
        sender = "收金渠道·阿彪",
        tag = "线下金商",
        time = "20:08",
        body = "今晚跨五金币刚需急收，比白天大盘高几个点。手里有货满0.5万可以直接点下方「出金」找我过单。",
        replies = {
            { label = "OK，攒一波找你出货", gold = 1.5, toast = "阿彪顺手发了点小单尝鲜（仓库+1.5万阿拉德金币）" },
            { label = "先看行情稳不稳再说", mo = 2, toast = "稳住心态不踩坑（心情+2）" },
        },
    },
    {
        id = "wanqing_qq",
        sender = "吧台·苏晚晴",
        tag = "网管姐姐",
        time = "21:30",
        body = "38号机桌面那两个空罐头快堆成山了哈，别等我拿大垃圾袋亲自站在你身后瞪你。",
        replies = {
            { label = "收到姐，马上收拾桌面！", trustSq = 3, mo = 2, toast = "苏晚晴回了个白眼表情，嘴角其实藏不住笑（晚晴好感+3）" },
            { label = "晚晴姐顺便留根烤肠呗~", trustSq = 2, fu = 4, toast = "嘴甜奏效！苏晚晴给你捎了根小烤肠（晚晴好感+2，饱腹+4）" },
        },
    },
}

return Npcs
