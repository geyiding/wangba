-- ============================================================================
-- GirlfriendData: 女友「莉莉」人设、自拍、Q版表情包、甜蜜CG与日常需求库
--   * 全部图片路径使用完整字面量以保证 UrhoX manifest 打包捕获
--   * 全部可见中文文案严格 <= 18 汉字，零 Emoji，零小说旁白，纯正甜蜜日常
-- ============================================================================
local GirlfriendData = {}

GirlfriendData.NAME = "莉莉"
GirlfriendData.ROLE = "贴心女友 · 喜欢分享日常"
GirlfriendData.AVATAR = "Textures/ui_hd/lily/lily_avatar.png"

GirlfriendData.INIT_TRUST = 55
GirlfriendData.RECONCILE_TARGET = 30
GirlfriendData.RECONCILE_TRUST = 35
GirlfriendData.RECONCILE_DAILY_LIMIT = 2
GirlfriendData.CHAT_DAILY_LIMIT = 2
GirlfriendData.EXPIRE_MINUTES = 360

-- 每日触发时间点（游戏分钟）
GirlfriendData.SCHEDULE_MINS = {
    10 * 60 + 30,
    15 * 60 + 30,
    20 * 60 + 30,
}

GirlfriendData.SELFIES = {
    selfie_01 = { id = "selfie_01", img = "Textures/ui_hd/lily/selfie_01.jpg", cap = "双倍珍珠奶茶到账啦" },
    selfie_02 = { id = "selfie_02", img = "Textures/ui_hd/lily/selfie_02.jpg", cap = "我在巷口招手等你呢" },
    selfie_03 = { id = "selfie_03", img = "Textures/ui_hd/lily/selfie_03.jpg", cap = "夜市烤串刚出炉超香" },
    selfie_04 = { id = "selfie_04", img = "Textures/ui_hd/lily/selfie_04.jpg", cap = "今天阳光超好比个耶" },
    selfie_05 = { id = "selfie_05", img = "Textures/ui_hd/lily/selfie_05.jpg", cap = "买好菜回去做拿手菜" },
    selfie_06 = { id = "selfie_06", img = "Textures/ui_hd/lily/selfie_06.jpg", cap = "冲鸭 今天搬砖必爆金" },
    selfie_07 = { id = "selfie_07", img = "Textures/ui_hd/lily/selfie_07.jpg", cap = "下雨了记得撑伞来接" },
    selfie_08 = { id = "selfie_08", img = "Textures/ui_hd/lily/selfie_08.jpg", cap = "洗漱好躺平等你晚安" },
}

GirlfriendData.STICKERS = {
    happy  = "Textures/ui_hd/lily/sticker_01.png",
    love   = "Textures/ui_hd/lily/sticker_02.png",
    cheer  = "Textures/ui_hd/lily/sticker_03.png",
    pout   = "Textures/ui_hd/lily/sticker_04.png",
    sad    = "Textures/ui_hd/lily/sticker_05.png",
    sleepy = "Textures/ui_hd/lily/sticker_06.png",
}

GirlfriendData.CGS = {
    shopping = {
        id = "shopping",
        title = "晚风逛街",
        img = "Textures/ui_hd/lily/cg_shopping.jpg",
        cap = "夕阳下的小吃街，牵着的手没松开",
    },
    dinner = {
        id = "dinner",
        title = "出租屋热饭",
        img = "Textures/ui_hd/lily/cg_dinner.jpg",
        cap = "小屋一盏暖灯，两碗热汤面刚刚好",
    },
    sleep = {
        id = "sleep",
        title = "安心相依",
        img = "Textures/ui_hd/lily/cg_sleep.jpg",
        cap = "忙完一整天，靠在一起安稳睡去",
    },
    tease = {
        id = "tease",
        title = "日常打闹",
        img = "Textures/ui_hd/lily/cg_tease.jpg",
        cap = "偷喝半口奶茶，笑着捏住你脸颊",
    },
    reunion = {
        id = "reunion",
        title = "街角重逢",
        img = "Textures/ui_hd/lily/cg_reunion.jpg",
        cap = "路灯下重新牵手，说好别再置气",
    },
}

GirlfriendData.ALBUM_ORDER = {
    { kind = "cg",     id = "shopping",  title = "晚风逛街",   img = "Textures/ui_hd/lily/cg_shopping.jpg",  cap = "夕阳下的小吃街，牵着的手没松开" },
    { kind = "cg",     id = "dinner",    title = "出租屋热饭", img = "Textures/ui_hd/lily/cg_dinner.jpg",    cap = "小屋一盏暖灯，两碗热汤面刚刚好" },
    { kind = "cg",     id = "sleep",     title = "安心相依",   img = "Textures/ui_hd/lily/cg_sleep.jpg",     cap = "忙完一整天，靠在一起安稳睡去" },
    { kind = "cg",     id = "tease",     title = "日常打闹",   img = "Textures/ui_hd/lily/cg_tease.jpg",     cap = "偷喝半口奶茶，笑着捏住你脸颊" },
    { kind = "cg",     id = "reunion",   title = "街角重逢",   img = "Textures/ui_hd/lily/cg_reunion.jpg",   cap = "路灯下重新牵手，说好别再置气" },
    { kind = "selfie", id = "selfie_01", title = "双倍奶茶",   img = "Textures/ui_hd/lily/selfie_01.jpg",    cap = "双倍珍珠奶茶到账啦" },
    { kind = "selfie", id = "selfie_02", title = "巷口等你",   img = "Textures/ui_hd/lily/selfie_02.jpg",    cap = "我在巷口招手等你呢" },
    { kind = "selfie", id = "selfie_03", title = "夜市烤串",   img = "Textures/ui_hd/lily/selfie_03.jpg",    cap = "夜市烤串刚出炉超香" },
    { kind = "selfie", id = "selfie_04", title = "午后比耶",   img = "Textures/ui_hd/lily/selfie_04.jpg",    cap = "今天阳光超好比个耶" },
    { kind = "selfie", id = "selfie_05", title = "下厨做饭",   img = "Textures/ui_hd/lily/selfie_05.jpg",    cap = "买好菜回去做拿手菜" },
    { kind = "selfie", id = "selfie_06", title = "元气加油",   img = "Textures/ui_hd/lily/selfie_06.jpg",    cap = "冲鸭 今天搬砖必爆金" },
    { kind = "selfie", id = "selfie_07", title = "雨天撑伞",   img = "Textures/ui_hd/lily/selfie_07.jpg",    cap = "下雨了记得撑伞来接" },
    { kind = "selfie", id = "selfie_08", title = "晚安自拍",   img = "Textures/ui_hd/lily/selfie_08.jpg",    cap = "洗漱好躺平等你晚安" },
}

-- 日常高情感浓度小需求（外出陪玩每次 6~7 精，靠肩充电 0 耗精回精；「一起休息」需好感≥60且仅夜间触发，直接触发真实过夜睡眠至次日）
GirlfriendData.REQUESTS = {
    {
        id = "req_snack_walk",
        short = "想下楼和你牵手逛夜市",
        ask = "你一直在网吧，下楼陪我走走好不好",
        selfieId = "selfie_02",
        cgId = "shopping",
        enCost = 7,
        trustGain = 6,
        trustLoss = 9,
        moodGain = 16,
        acceptMe = "这就下来牵你去吃烤串",
        replyHappy = "牵到手啦！整条街的风都是甜的",
        replySad = "那我自己踢石子回去了，哼",
        sadSticker = "pout",
    },
    {
        id = "req_home_dinner",
        short = "一起回出租屋吃番茄热面",
        ask = "刚买好番茄青菜，回来陪我吃晚饭嘛",
        selfieId = "selfie_05",
        cgId = "dinner",
        enCost = 7,
        trustGain = 6,
        trustLoss = 9,
        moodGain = 16,
        acceptMe = "马上回家尝你的拿手热面",
        replyHappy = "热腾腾全留给你，多吃两口！",
        replySad = "锅都刷好了结果你不回来…",
        sadSticker = "sad",
    },
    {
        id = "req_milktea_tease",
        short = "想和你抢同一杯冰奶茶",
        ask = "我买了一大杯芋泥波波，快过来分半杯",
        selfieId = "selfie_01",
        cgId = "tease",
        enCost = 6,
        trustGain = 5,
        trustLoss = 8,
        moodGain = 14,
        acceptMe = "等我，第一口奶盖归我了",
        replyHappy = "偏要捏你脸！嘻嘻，分你多半杯",
        replySad = "那我一个人喝完两份珍珠哦",
        sadSticker = "pout",
    },
    {
        id = "req_sleep_rest",
        short = "好困，想和你早点休息",
        ask = "今天好想粘着你，早点回来陪我休息好嘛",
        selfieId = "selfie_08",
        cgId = "sleep",
        isSleepInvite = true,
        minTrust = 60,
        nightOnly = true,
        enCost = 0,
        enGain = 0,
        trustGain = 3,
        trustLoss = 10,
        moodGain = 4,
        acceptMe = "这就收工回来陪你安心休息",
        replyHappy = "终于肯歇了，有你陪着最安心",
        replySad = "那我先休息一会儿，小迷糊",
        sadSticker = "sleepy",
    },
    {
        id = "req_rain_umbrella",
        short = "外面下雨了想你送把伞",
        ask = "雨越下越大啦，能不能顺路来接下我呀",
        selfieId = "selfie_07",
        cgId = "shopping",
        enCost = 7,
        trustGain = 6,
        trustLoss = 9,
        moodGain = 15,
        acceptMe = "站在原地别动，我拎伞过去",
        replyHappy = "一把伞歪到我这边，你笨死啦",
        replySad = "雨水顺着伞滴，没你接好冷呀",
        sadSticker = "sad",
    },
    {
        id = "req_bbq_punch",
        short = "烤冷面摊刚开想去打卡",
        ask = "街角新开了烤冷面，想让你陪我去排队",
        selfieId = "selfie_03",
        cgId = "shopping",
        enCost = 6,
        trustGain = 5,
        trustLoss = 8,
        moodGain = 14,
        acceptMe = "走，给你加双份火腿和鸡蛋",
        replyHappy = "第一口喂给你！幸福感爆棚啦",
        replySad = "队伍排好长，自己买完都没胃口",
        sadSticker = "pout",
    },
    {
        id = "req_cheer_call",
        short = "想听你开语音夸夸我",
        ask = "好无聊呀，陪我打十分钟语音逗我笑嘛",
        selfieId = "selfie_04",
        cgId = "tease",
        enCost = 6,
        trustGain = 5,
        trustLoss = 8,
        moodGain = 14,
        acceptMe = "这就拨给你，今天超好看",
        replyHappy = "哈哈嘴真甜，今天一定大爆金！",
        replySad = "消息都不秒回，不理你五分钟",
        sadSticker = "pout",
    },
    {
        id = "req_midnight_soup",
        short = "煮了宵夜叫你歇五分钟",
        ask = "熬夜伤神，快下来喝碗热汤再继续打游戏",
        selfieId = "selfie_05",
        cgId = "dinner",
        enCost = 7,
        trustGain = 6,
        trustLoss = 9,
        moodGain = 16,
        acceptMe = "谢谢宝，这就下来暖暖胃",
        replyHappy = "看着你喝光才踏实，快去赚大钱",
        replySad = "热汤都放凉了也没见你回我…",
        sadSticker = "sad",
    },
    {
        id = "req_morning_park",
        short = "想和你晒会儿太阳拍合照",
        ask = "今天太阳超软，下来陪我晒十五分钟好不",
        selfieId = "selfie_04",
        cgId = "tease",
        enCost = 6,
        trustGain = 5,
        trustLoss = 8,
        moodGain = 14,
        acceptMe = "正好出来透口气顺便看你",
        replyHappy = "晒完太阳整个人都发光啦！",
        replySad = "木头人只知道对着破电脑笑…",
        sadSticker = "pout",
    },
    {
        id = "req_hug_tired",
        short = "想在你肩上靠三分钟",
        ask = "今天累坏了，回来陪我聊会儿天好不好呀",
        selfieId = "selfie_06",
        cgId = "tease",
        enCost = 0,
        enGain = 5,
        trustGain = 6,
        trustLoss = 9,
        moodGain = 16,
        acceptMe = "乖，借你肩膀靠到心情满格",
        replyHappy = "充完电又元气满满啦，最喜欢你",
        replySad = "聊会儿天都要预约嘛，小气鬼…",
        sadSticker = "sad",
    },
}

GirlfriendData.CHATS = {
    { me = "在想你呢，今天开心吗", reply = "听到你主动找我就开心翻倍啦", selfieId = "selfie_04" },
    { me = "喝口温水，别太累着自己", reply = "记着呢，你也别一直憋尿盯屏幕", sticker = "love" },
    { me = "忙完这阵带你去吃大餐", reply = "拉钩哦，我要点两倍烤五花肉！", selfieId = "selfie_03" },
    { me = "刚刚看啥呢这么可爱", reply = "刚给你拍的加油自拍，必爆红！", selfieId = "selfie_06" },
    { me = "晚风好舒服，好想见你", reply = "那你快猜我是不是就在楼下？", selfieId = "selfie_02" },
    { me = "小笨蛋今天乖不乖", reply = "超乖的！比心送你整天好运气", sticker = "happy" },
}

GirlfriendData.RECONCILE = {
    { id = "apology", label = "道歉", enCost = 12, cashCost = 0,  gain = 6,  me = "之前太粗心忽略你，真错了", reply = "知道就好…其实我也气消一半了", sticker = "sad" },
    { id = "milktea", label = "送奶茶", enCost = 15, cashCost = 15, gain = 8,  me = "买了你最爱的少冰波波奶茶", reply = "算你有良心，奶茶勉强收下了", sticker = "pout" },
    { id = "pickup",  label = "接下班", enCost = 18, cashCost = 0,  gain = 10, me = "我在老地方等你一起回家",   reply = "站着等好久了吧，真拿你没办法", sticker = "love" },
}

return GirlfriendData
