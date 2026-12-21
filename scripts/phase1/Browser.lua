-- ============================================================================
-- Browser: 电脑内置【咸鱼数码倒卖 + 水吧论坛情报 + 桌边外设自用(仅外设) + 挂机轻抢修】
--   * 挂机时可直接打开，不暂停后台游戏窗口
--   * 数码二手：看线索 -> 花2精盘道验机 -> 小刀/狠砍 -> 拍下 -> 验机/清灰翻新 -> 选买家出货
--   * 仅「外设」类（键盘/鼠标/耳机/散热/声卡麦）可装上桌替换网吧配置，提高搬砖效率
--   * 硬件/数码整机（显卡/显示器/固态/掌机）不可上桌，专供倒卖赚差价
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Market = require("phase1/Market")
local Skills = require("phase1/Skills")
local AuctionFlip = require("phase1/AuctionFlip")
local Audio = require("core/AudioService")

local Browser = {}

Browser.MAX_INV = 12
Browser.REFRESH_COST = 5
Browser.DAILY_BUY_BASE = 3
Browser.DAILY_REFRESH_LIMIT = 3
Browser.REFURBISH_COST = 8
Browser.DEEP_REFURB_COST = 25
Browser.EN_COST = {
    probe = 2,
    haggle = 2,
    buy = 4,
    sell = 4,
    refresh = 3,
    inspect = 1,
    refurbClean = 3,
    refurbMod = 4,
    verifyIntel = 2,
}

Browser.SLOT_ORDER = { "keyboard", "mouse", "headset", "cooler", "mic" }
Browser.SLOT_LABELS = {
    keyboard = "键盘位",
    mouse    = "鼠标位",
    headset  = "耳机位",
    cooler   = "散热位",
    mic      = "麦声卡",
}

Browser.CATALOG = {
    {
        id = "keyboard",
        name = "客制化红轴机械键盘",
        shortName = "红轴键盘",
        icon = "Textures/ui_hd/gear/gear_keyboard.png",
        cat = "periph",
        isPeripheral = true,
        slot = "keyboard",
        askMin = 76, askMax = 106, baseVal = 126, minDay = 1,
        statKind = "eff", statVal = 0.04,
        specFmt = "全速搬砖效率 +%.1f%%",
        goodPitches = {
            "自用热插拔红轴，刚换新键帽，同城可验。",
            "打团退坑出键盘，大键无杂音，盒说全。",
        },
        goodClues = {
            "信用极好780 · 带半年购买记录截图",
            "实拍轴体清晰，退坑个人闲置",
        },
        flawPitches = {
            "九九新无拆修，急出不退不换，先拍先得！",
            "女生宿舍轻用，少两个不常用键帽不影响。",
        },
        flawClues = {
            "网吧淘汰批发货味很重，卖家催促直接付款",
            "底壳螺丝有拧花痕迹，疑进过可乐修过",
        },
    },
    {
        id = "mouse",
        name = "轻量化电竞游戏鼠标",
        shortName = "电竞鼠标",
        icon = "Textures/ui_hd/gear/gear_mouse.png",
        cat = "periph",
        isPeripheral = true,
        slot = "mouse",
        askMin = 64, askMax = 94, baseVal = 114, minDay = 1,
        statKind = "raid_boost", statVal = 0.045,
        specFmt = "八宝粥撤离/农药胜率 +%.1f%%",
        goodPitches = {
            "换无线出了这只狗屁王，微动清脆不双击。",
            "仅用两个月，原装脚贴带接收器齐全。",
        },
        goodClues = {
            "芝麻信用760 · 附带实测点击无连点视频",
            "本地上班族出闲置，可走验机",
        },
        flawPitches = {
            "成色还行，偶尔左键微卡但不耽误日常。",
            "库存尾货清仓处理，低价包邮拿走。",
        },
        flawClues = {
            "主页同时挂着二十只同款战损鼠标",
            "侧裙磨损发亮，大概率微动已老化双击",
        },
    },
    {
        id = "headset",
        name = "头戴降噪电竞耳机",
        shortName = "降噪耳机",
        icon = "Textures/ui_hd/gear/gear_headset.png",
        cat = "periph",
        isPeripheral = true,
        slot = "headset",
        askMin = 84, askMax = 118, baseVal = 142, minDay = 1,
        statKind = "mood", statVal = 0.35,
        specFmt = "隔绝网吧杂音 · 掉心情减%.0f%%",
        goodPitches = {
            "海绵刚换新，隔音扎实，网吧包夜神器。",
            "通宵开黑用过几次，麦清晰无电流声。",
        },
        goodClues = {
            "信用750 · 配全新未拆替换耳罩一对",
            "仅用三月，包装说明书都在",
        },
        flawPitches = {
            "听个响很稳，偶尔左耳线歪了会没声。",
            "刚从机位撤下来的，擦一擦就能直接用。",
        },
        flawClues = {
            "接口有胶带缠绕修补痕，疑接触不良",
            "头梁皮面掉渣严重，内部线材老旧",
        },
    },
    {
        id = "cooler",
        name = "双涡轮网吧散热底座",
        shortName = "散热底座",
        icon = "Textures/ui_hd/gear/gear_cooler.png",
        cat = "periph",
        isPeripheral = true,
        slot = "cooler",
        askMin = 50, askMax = 76, baseVal = 92, minDay = 1,
        statKind = "lag", statVal = 0.28,
        specFmt = "机台降温 · 内存卡顿减缓%.0f%%",
        goodPitches = {
            "双风机涡轮风力足，多开挂机压温极稳。",
            "带USB扩展口，风速三档可调几乎静音。",
        },
        goodClues = {
            "实拍扇叶干净无积灰，信用740",
            "带原装供电线，跑满转速无异响",
        },
        flawPitches = {
            "能转能吹风，右边风扇有点嗡嗡声。",
            "搬家打包压到支架，不影响平放使用。",
        },
        flawClues = {
            "滤网积满厚灰尘，轴承估计快卡死",
            "只有一个风扇能转，风量缩水一半",
        },
    },
    {
        id = "mic",
        name = "主播电容麦声卡套",
        shortName = "声卡套麦",
        icon = "Textures/ui_hd/gear/gear_mic.png",
        cat = "periph",
        isPeripheral = true,
        slot = "mic",
        askMin = 108, askMax = 152, baseVal = 184, minDay = 2,
        statKind = "comp", statVal = 0.18,
        specFmt = "暖心连麦涨粉与打赏 +%.0f%%",
        goodPitches = {
            "播了俩月不干了整套出，声卡调试好插线即用。",
            "全套电容麦加防喷网，语音清晰没底噪。",
        },
        goodClues = {
            "带当时主播调音预设文件，信用770",
            "成色如新，支持连麦试音验货",
        },
        flawPitches = {
            "声卡全亮，但有时带点滋滋电流麦味。",
            "单麦体廉价甩，配不配线你自己想办法。",
        },
        flawClues = {
            "缺少原装OT线和供电口，旋钮松动",
            "主页全是杂牌拼装声卡翻新货",
        },
    },
    {
        id = "ssd",
        name = "1TB NVMe固态硬盘",
        shortName = "1T固态",
        icon = "Textures/ui_hd/gear/gear_ssd.png",
        cat = "steady",
        steady = true,
        isPeripheral = false,
        askMin = 142, askMax = 198, baseVal = 242, minDay = 2,
        statKind = "flip", statVal = 0,
        specFmt = "硬件配件仅支持倒卖 · 不可装网吧桌",
        goodPitches = {
            "装新机多出来一根，通电才400小时99%健康。",
            "台式机拆下来升级2T，读写满速无掉盘。",
        },
        goodClues = {
            "附带图吧工具箱通电截图，0E正常",
            "带原厂散热马甲，颗粒序列号可查",
        },
        flawPitches = {
            "不测通电，买到就是赚到，售出不退！",
            "认盘正常但拷大文件会降速，懂的来。",
        },
        flawClues = {
            "清零盘嫌疑大，标签被刮掉半截",
            "写入量恐已爆表，主控有掉盘暗病",
        },
    },
    {
        id = "monitor",
        name = "144Hz曲面电竞屏",
        shortName = "144Hz屏",
        icon = "Textures/ui_hd/gear/gear_monitor.png",
        cat = "steady",
        steady = true,
        isPeripheral = false,
        askMin = 205, askMax = 288, baseVal = 352, minDay = 2,
        statKind = "flip", statVal = 0,
        specFmt = "大件硬件仅支持倒卖 · 不可装网吧桌",
        goodPitches = {
            "换4K出了这台144Hz，无坏点无漏光同城自提。",
            "箱说泡沫都在，打八宝粥看视野顺滑得很。",
        },
        goodClues = {
            "纯色底图实拍无亮点，信用790",
            "卖家自用毕业清屋，价格留足捡漏空间",
        },
        flawPitches = {
            "屏幕有条几乎看不见的细竖线，当副屏用完美。",
            "亮机正常，角落有一小块压伤背光发白。",
        },
        flawClues = {
            "只发暗色游戏照片不敢拍纯白底",
            "底座非原装，疑为网吧批量淘汰屏",
        },
    },
    {
        id = "handheld",
        name = "便携游戏掌机九成新",
        shortName = "二手掌机",
        icon = "Textures/ui_hd/gear/gear_handheld.png",
        cat = "steady",
        steady = true,
        isPeripheral = false,
        askMin = 235, askMax = 335, baseVal = 408, minDay = 3,
        statKind = "flip", statVal = 0,
        specFmt = "数码整机仅支持倒卖 · 不可装网吧桌",
        goodPitches = {
            "吃灰半年没玩几次，摇杆不漂移贴好钢化膜。",
            "日版箱说全带收纳包，电池耐久度稳。",
        },
        goodClues = {
            "带系统检测校准界面实拍，三码合一",
            "信用785 · 上班族回血痛快出",
        },
        flawPitches = {
            "开机正常，就是风扇吵且掉电略快。",
            "左摇杆微漂移，会折腾买回去换一下。",
        },
        flawClues = {
            "背面螺丝生锈，疑似拆修换过杂牌电池",
            "序列号被撕掉，充不进快充疑电源IC暗病",
        },
    },
    {
        id = "gpu",
        name = "RTX双风扇甜品显卡",
        shortName = "双风扇显卡",
        icon = "Textures/ui_hd/gear/gear_gpu.png",
        cat = "steady",
        steady = true,
        isPeripheral = false,
        askMin = 315, askMax = 455, baseVal = 552, minDay = 3,
        statKind = "flip", statVal = 0,
        specFmt = "主机显卡仅支持倒卖 · 不可装网吧桌",
        goodPitches = {
            "自用吃鸡卡没挖过矿，甜甜圈烤机不过68度。",
            "升级换下，SN码与原装盒完全对得上。",
        },
        goodClues = {
            "挡板螺丝带原厂防拆易碎贴，背板清爽",
            "信用800 · 附当天时间戳烤机图",
        },
        flawPitches = {
            "网吧倒闭收来的卡，亮机没问题，不包烤机。",
            "花屏偶尔闪一下重插就好，白菜价出了。",
        },
        flawClues = {
            "PCB背板发黄严重，显存有水洗焊油味",
            "卖家主页全在出同型号卡，99%矿场拆机",
        },
    },
    -- 4 款确定性高梯度硬通货
    {
        id = "phone_sec",
        name = "九五新电竞旗舰机",
        shortName = "电竞手机",
        icon = "Textures/ui_hd/gear/gear_phone.png",
        cat = "steady",
        steady = true,
        isPeripheral = false,
        askMin = 420, askMax = 560, baseVal = 685, minDay = 2,
        statKind = "flip", statVal = 0,
        specFmt = "确定性二手精品 · 稳健倒卖不踩雷",
        goodPitches = {
            "全原无拆修，电池健康96%，箱说发票齐全。",
            "本地女生一手轻用，刚贴防窥膜带原充。",
        },
        goodClues = {
            "芝麻信用810 · 支持当面验爱思全绿",
            "官方在保机器，行情价极稳",
        },
        flawPitches = {
            "屏幕有条几乎看不出的小划痕，贴膜无视。",
            "边框有一点磕碰，功能全正常。",
        },
        flawClues = {
            "轻微使用痕迹，无任何拆修隐患",
            "清灰擦亮即可高价转手",
        },
    },
    {
        id = "camera_vlog",
        name = "专业微单摄影套机",
        shortName = "微单套机",
        icon = "Textures/ui_hd/gear/gear_camera.png",
        cat = "steady",
        steady = true,
        isPeripheral = false,
        askMin = 740, askMax = 980, baseVal = 1190, minDay = 3,
        statKind = "flip", statVal = 0,
        specFmt = "确定性高价硬通货 · 稳赚稳定差价",
        goodPitches = {
            "快门数才四千出头，防潮箱吃灰一整年急出。",
            "一机两电带原厂定焦头，镜头三无通透。",
        },
        goodClues = {
            "信用极好820 · 附带实拍白纸无灰测试图",
            "摄影圈保值硬通货，同城急求者多",
        },
        flawPitches = {
            "机身肩带扣有点磨损，出片画质锐利。",
            "取景器护眼罩松了点，换个十块钱解决。",
        },
        flawClues = {
            "成色轻微痕迹，快门清脆正常",
            "本地工作室转单稳健货源",
        },
    },
    {
        id = "laptop_game",
        name = "暗影高刷游戏本",
        shortName = "游戏本",
        icon = "Textures/ui_hd/gear/gear_laptop.png",
        cat = "steady",
        steady = true,
        isPeripheral = false,
        askMin = 960, askMax = 1280, baseVal = 1560, minDay = 3,
        statKind = "flip", statVal = 0,
        specFmt = "高客单确定性整机 · 利润丰厚稳健",
        goodPitches = {
            "大四毕业换轻薄本出了，双烤稳定不降频。",
            "原装电源加背包一起出，成色充新。",
        },
        goodClues = {
            "信用795 · 跑分工具娱乐跑分实拍可查",
            "青年社区刚需整机，出货秒拍率高",
        },
        flawPitches = {
            "A面有个贴纸印，清一下跟新的一样。",
            "风扇有点浮灰，买回去吹一下更凉快。",
        },
        flawClues = {
            "功能全好未拆修，清灰后成色极佳",
            "租客搬家急转性价比极高",
        },
    },
    {
        id = "gpu_flag",
        name = "三风扇旗舰大显卡",
        shortName = "旗舰显卡",
        icon = "Textures/ui_hd/gear/gear_gpu_pro.png",
        cat = "steady",
        steady = true,
        isPeripheral = false,
        askMin = 1480, askMax = 1980, baseVal = 2420, minDay = 4,
        statKind = "flip", statVal = 0,
        specFmt = "大额稳健硬通货 · 倒卖核心重器",
        goodPitches = {
            "个人剪辑机自用旗舰卡，封条完好箱说全。",
            "升级4090换下，3DMark压力测试99.2%过。",
        },
        goodClues = {
            "信用830 · 正规正规电商自营电子发票在手",
            "显卡核心成色极新，大老板专收",
        },
        flawPitches = {
            "金属背板略有一丝划痕，机箱里看不见。",
            "硅脂有点干待机稍高2度，性能满血。",
        },
        flawClues = {
            "核心无暗病，适合清灰后出高价客",
            "高端显卡流通极快，稳赚一笔",
        },
    },
    -- 5 款清仓整箱货源（需验货摸清成色区间再入手）
    {
        id = "box_periph",
        name = "网吧清仓外设整箱",
        shortName = "外设清仓箱",
        icon = "Textures/ui_hd/gear/gear_box_periph.png",
        cat = "blindbox",
        isPeripheral = false,
        isBlindBox = true,
        askMin = 48, askMax = 68, baseVal = 72, minDay = 1,
        statKind = "blindbox", statVal = 0,
        specFmt = "清仓整箱 · 拍下回货架当场清点核验",
        goodPitches = {
            "倒闭电竞馆打包封箱外设，清点出客制化键盘血赚！",
            "老板走得急没逐件清点，原封纸箱按箱出货。",
        },
        goodClues = {
            "外包装封条完整，拎起来分量很沉",
            "同批整箱里常见铝坨坨机械键盘",
        },
        flawPitches = {
            "仓库角落翻出来的杂件整箱，盈亏自负不退换。",
            "封条略微泛黄，建议先验货再决定是否入手。",
        },
        flawClues = {
            "摇起来略有松动感，先验货辨明成色区间",
            "低价入场门槛低，适合练手鉴定挑货",
        },
    },
    {
        id = "box_diy",
        name = "图吧垃圾佬清仓整箱",
        shortName = "DIY清仓箱",
        icon = "Textures/ui_hd/gear/gear_box_diy.png",
        cat = "blindbox",
        isPeripheral = false,
        isBlindBox = true,
        askMin = 96, askMax = 136, baseVal = 145, minDay = 1,
        statKind = "blindbox", statVal = 0,
        specFmt = "硬件清仓箱 · 拍下回货架拆封验货",
        goodPitches = {
            "装机店清理退货硬件密封箱，常混有准新板U！",
            "图吧老哥搬家整箱甩，不挑不拣按箱出。",
        },
        goodClues = {
            "盒子贴满易碎防震胶带，内有泡沫护角",
            "隐约能隔盒看出全新静电袋封装角",
        },
        flawPitches = {
            "号称绝不空箱，具体成色先验货再拍。",
            "收货站按箱收来的库存配件，拆封后见分晓。",
        },
        flawClues = {
            "封口胶带被重新粘过，务必先验货判断成色",
            "即使遇到瑕疵件也可送去烤机台翻新抢救",
        },
    },
    {
        id = "box_retro",
        name = "复古压箱掌机清仓包",
        shortName = "掌机清仓包",
        icon = "Textures/ui_hd/gear/gear_box_retro.png",
        cat = "blindbox",
        isPeripheral = false,
        isBlindBox = true,
        askMin = 145, askMax = 205, baseVal = 218, minDay = 2,
        statKind = "blindbox", statVal = 0,
        specFmt = "复古清仓包 · 拍下回货架当场验货",
        goodPitches = {
            "电玩城转让老货整包，保底有完整掌机加卡带！",
            "海外清仓收来的一批老机，成色优者价值翻倍。",
        },
        goodClues = {
            "绒布束口袋厚实饱满，质感相当不错",
            "隐约摸出有方正大号主机外壳轮廓",
        },
        flawPitches = {
            "不保箱说全，先花精力验货摸清品质再拿。",
            "二手市场收来的压箱库存，验明区间最稳妥。",
        },
        flawClues = {
            "手捏角落似乎有些轻，需验货确认内件成色",
            "老玩家最爱淘的整包尾货，挑准成色赚差价",
        },
    },
    {
        id = "box_gpu_untest",
        name = "拆机待测显卡清仓包",
        shortName = "显卡清仓包",
        icon = "Textures/ui_hd/gear/gear_box_gpu.png",
        cat = "blindbox",
        isPeripheral = false,
        isBlindBox = true,
        askMin = 185, askMax = 265, baseVal = 285, minDay = 2,
        statKind = "blindbox", statVal = 0,
        specFmt = "显卡清仓整包 · 鉴定成色优者直接起飞",
        goodPitches = {
            "整批防静电袋封存显卡，点亮即血赚翻倍！",
            "机房退役待测卡包，里面混着三风扇高端货。",
        },
        goodClues = {
            "隔袋看出散热鳞片银光闪闪毫无锈迹",
            "拿在手里沉甸甸，多半不是入门亮机卡",
        },
        flawPitches = {
            "拆机待测默认按清仓整包出，建议先验货排查。",
            "防静电袋略有皱折，建议查明成色再决定入手。",
        },
        flawClues = {
            "金手指护套略松，若拆出暗病可去烤机抢救",
            "眼光独到专挑成色偏优批号，收益极稳",
        },
    },
    {
        id = "box_vault",
        name = "电竞馆打包豪华清仓箱",
        shortName = "豪华清仓箱",
        icon = "Textures/ui_hd/gear/gear_box_vault.png",
        cat = "blindbox",
        isPeripheral = false,
        isBlindBox = true,
        askMin = 460, askMax = 650, baseVal = 695, minDay = 3,
        statKind = "blindbox", statVal = 0,
        specFmt = "高客单豪华清仓箱 · 验优入手稳赚差价",
        goodPitches = {
            "倒闭高端电竞会所VIP包厢整套封箱清仓！",
            "锁扣原封未拆，保底有高阶大件，上限极高。",
        },
        goodClues = {
            "金属箱扣严丝合缝，箱体厚重无比",
            "据传这批清仓箱里压了旗舰卡与游戏本",
        },
        flawPitches = {
            "拍卖行流出的压轴清仓箱，先验货再定夺。",
            "大件清仓尾货波动较大，兜里宽裕再验货拿货。",
        },
        flawClues = {
            "大额清仓波动较强，建议配合鉴定技能验货入手",
            "验货看清成色区间，淘到好货可小赚一笔",
        },
    },
    -- 4 款低价待翻新捡漏件（进烤机精修台大赚）
    {
        id = "rf_console_drift",
        name = "摇杆漂移战损掌机",
        shortName = "待修掌机",
        icon = "Textures/ui_hd/gear/gear_handheld.png",
        cat = "refurb",
        isRefurbDeal = true,
        isPeripheral = false,
        askMin = 135, askMax = 188, baseVal = 325, minDay = 1,
        statKind = "refurb", statVal = 0,
        specFmt = "待翻新捡漏 · 回货架进烤机精修台大涨价",
        goodPitches = {
            "左摇杆一直漂移懒得修，低价甩给会折腾的老哥！",
            "按键有点粘滞且灰多，开机玩游戏屏幕没问题。",
        },
        goodClues = {
            "仅外设摇杆小毛病，主板屏幕完全健康",
            "花 ¥25 进烤机精修台换霍尔摇杆直接身价暴涨",
        },
        flawPitches = {
            "充不上快充只能慢充，便宜出拿回去修着玩。",
            "外壳刮花加上风口积棉絮，不包好坏捡漏价。",
        },
        flawClues = {
            "疑似供电暗病，进精修台有概率救活翻盘",
            "入手价极低，修好直接卖出高差价",
        },
    },
    {
        id = "rf_screen_case",
        name = "偏色划痕高刷电竞屏",
        shortName = "待修高刷屏",
        icon = "Textures/ui_hd/gear/gear_monitor.png",
        cat = "refurb",
        isRefurbDeal = true,
        isPeripheral = false,
        askMin = 165, askMax = 230, baseVal = 385, minDay = 2,
        statKind = "refurb", statVal = 0,
        specFmt = "待翻新大件 · 校色清灰后行情看涨",
        goodPitches = {
            "接口偶尔闪屏大概是积灰松了，懒得拆急出。",
            "背壳积灰偏色发黄，面板无碎裂捡漏价拿走。",
        },
        goodClues = {
            "液晶面板完好无竖线，仅需清灰校准换线",
            "精修成功后极品高刷屏行价轻松过 ¥380",
        },
        flawPitches = {
            "开机慢半拍背光有点暗，当修屏练手出掉了。",
            "之前网吧熏得发黄，擦都没擦直接挂低价。",
        },
        flawClues = {
            "背光驱动板疑有老化暗病，需上精修台抢救",
            "低价抄底好胚子，手艺越高越稳赚",
        },
    },
    {
        id = "rf_gpu_dust",
        name = "满灰异响高温显卡",
        shortName = "积灰矿卡",
        icon = "Textures/ui_hd/gear/gear_gpu.png",
        cat = "refurb",
        isRefurbDeal = true,
        isPeripheral = false,
        askMin = 210, askMax = 295, baseVal = 510, minDay = 2,
        statKind = "refurb", statVal = 0,
        specFmt = "硅脂干裂积灰卡 · 烤机清灰翻新利润极高",
        goodPitches = {
            "一进游戏风扇起飞90度降频，懂换硅脂的捡漏来！",
            "灰厚得像棉被，懒得自己清低价出掉换新卡。",
        },
        goodClues = {
            "核心满血没坏，纯粹硅脂干了需要精修清灰",
            "进烤机台换7921硅脂后压温65度立刻大赚",
        },
        flawPitches = {
            "高负载偶尔花屏黑屏，不包修好当半配件出。",
            "风扇停转一个，核心通电有显示但跑不动测试。",
        },
        flawClues = {
            "显存焊点恐有虚焊，进烤机精修台拼手艺救活",
            "典型垃圾佬暴富胚子，修成直接身价翻番",
        },
    },
    {
        id = "rf_laptop_hot",
        name = "积灰降频老款游戏本",
        shortName = "降频游戏本",
        icon = "Textures/ui_hd/gear/gear_laptop.png",
        cat = "refurb",
        isRefurbDeal = true,
        isPeripheral = false,
        askMin = 460, askMax = 630, baseVal = 1040, minDay = 3,
        statKind = "refurb", statVal = 0,
        specFmt = "高价待精修整机 · 烤机救活净赚数百元",
        goodPitches = {
            "三年没清灰打团掉帧到20，清灰换脂满血复活！",
            "键盘几个键按不灵外加发烫，当残机便宜甩。",
        },
        goodClues = {
            "配置不低，散热模组清理完立马恢复千元行情",
            "需要精修台耗材与手速技能稳健救活",
        },
        flawPitches = {
            "插电偶尔掉电黑屏，懒得送官方售后维修了。",
            "散热管疑似漏液过热，会修图吧佬拿去折腾。",
        },
        flawClues = {
            "供电MOS或铜管存在暗病，精修失败恐烧坏",
            "高风险高收益整机胚子，手艺硬再下手",
        },
    },
}

local CATALOG_BY_ID = {}
for _, item in ipairs(Browser.CATALOG) do
    CATALOG_BY_ID[item.id] = item
end

local QUALITY_META = {
    mint  = { label = "九九新极品", short = "极品", mul = 1.04, eff = 1.00 },
    good  = { label = "九成新正常", short = "良品", mul = 0.90, eff = 0.80 },
    minor = { label = "积灰微瑕",   short = "微瑕", mul = 0.74, eff = 0.60 },
    flaw  = { label = "暗病返修货", short = "暗病", mul = 0.50, eff = 0.35 },
}

function Browser.GetCatalogItem(id)
    return CATALOG_BY_ID[id]
end

function Browser.Ensure(s)
    if not s or not s.p1 then return nil end
    local p1 = s.p1
    p1.peripherals = p1.peripherals or {}
    p1.browser = p1.browser or {
        offers = {},
        inventory = {},
        intel = {},
        lastRefreshCycle = 0,
        lastIntelDay = 0,
        seq = 0,
        unreadOffers = false,
        unreadIntel = false,
        profitTotal = 0,
        dealsClosed = 0,
        scamsDodged = 0,
        flipCoupon = false,
        activeDeskAlert = nil,
        deskEffSlices = 0,
        alertCdSlices = 0,
        buyQuotaDay = s.day or 1,
        boughtToday = 0,
        refreshToday = 0,
    }
    local br = p1.browser
    br.offers = br.offers or {}
    br.inventory = br.inventory or {}
    br.intel = br.intel or {}
    br.seq = br.seq or 0
    local curDay = s.day or 1
    if (br.buyQuotaDay or 0) ~= curDay then
        br.buyQuotaDay = curDay
        br.boughtToday = 0
        br.refreshToday = 0
    end
    br.boughtToday = br.boughtToday or 0
    br.refreshToday = br.refreshToday or 0
    return br
end

function Browser.GetDailyBuyQuota(s)
    local br = Browser.Ensure(s)
    if not br then
        return 0, Browser.DAILY_BUY_BASE, Browser.DAILY_BUY_BASE
    end
    local cap = Browser.DAILY_BUY_BASE
    local used = br.boughtToday or 0
    local rem = math.max(0, cap - used)
    return used, cap, rem
end

function Browser.GetBuyEnergyCost(price)
    local p = tonumber(price) or 0
    if p >= 1200 then
        return 12
    elseif p >= 500 then
        return 8
    end
    return Browser.EN_COST.buy
end

local function nextUid(br)
    br.seq = (br.seq or 0) + 1
    return br.seq
end

function Browser.GrantScratchGear(s, id)
    local cfg = CATALOG_BY_ID[id]
    local br = Browser.Ensure(s)
    if not cfg or not br or s.phase == 2 or #br.inventory >= Browser.MAX_INV then return false end
    local qm = QUALITY_META.mint
    br.inventory[#br.inventory + 1] = {
        uid = nextUid(br), id = id, name = cfg.name, shortName = cfg.shortName,
        icon = cfg.icon, cat = cfg.cat, steady = cfg.steady, isPeripheral = cfg.isPeripheral,
        slot = cfg.slot, statKind = cfg.statKind, statVal = cfg.statVal,
        cost = 0, marketVal = math.floor(cfg.baseVal * qm.mul + 0.5),
        quality = "mint", qualityLabel = qm.label, qualityShort = qm.short,
        effScale = qm.eff, inspected = true, refurbished = false,
    }
    return true
end

-- ---------------------------------------------------------------------------
-- 桌边外设加成（仅限外设，绝不接机箱显卡/固态/显示器/掌机）
-- ---------------------------------------------------------------------------
function Browser.GetPeripheralBonuses(s)
    local out = {
        effBonus = 0,
        raidWinBonus = 0,
        boostWinBonus = 0,
        moodSaveMul = 1.0,
        lagSaveMul = 1.0,
        compBonus = 0,
        equippedCount = 0,
        summaryText = "未装外设（仅外设可装上桌提效）",
    }
    local p1 = s and s.p1
    if not p1 then return out end
    local per = p1.peripherals or {}
    local parts = {}
    for _, slot in ipairs(Browser.SLOT_ORDER) do
        local eq = per[slot]
        if eq and eq.isPeripheral then
            out.equippedCount = out.equippedCount + 1
            local qm = QUALITY_META[eq.quality or "good"] or QUALITY_META.good
            local sc = eq.effScale or qm.eff or 0.80
            local v = (eq.statVal or 0) * sc
            if eq.statKind == "eff" then
                out.effBonus = out.effBonus + v
                parts[#parts + 1] = string.format("效+%.1f%%", v * 100)
            elseif eq.statKind == "raid_boost" then
                out.raidWinBonus = out.raidWinBonus + v
                out.boostWinBonus = out.boostWinBonus + v
                out.effBonus = out.effBonus + 0.015 * sc
                parts[#parts + 1] = string.format("胜+%.1f%%", v * 100)
            elseif eq.statKind == "mood" then
                out.moodSaveMul = math.max(0.50, out.moodSaveMul - v)
                out.effBonus = out.effBonus + 0.015 * sc
                parts[#parts + 1] = string.format("护心%.0f%%", v * 100)
            elseif eq.statKind == "lag" then
                out.lagSaveMul = math.max(0.55, out.lagSaveMul - v)
                out.effBonus = out.effBonus + 0.02 * sc
                parts[#parts + 1] = string.format("减卡%.0f%%", v * 100)
            elseif eq.statKind == "comp" then
                out.compBonus = out.compBonus + v
                out.effBonus = out.effBonus + 0.015 * sc
                parts[#parts + 1] = string.format("麦+%.0f%%", v * 100)
            end
        end
    end
    local br = p1.browser
    if br and (br.deskEffSlices or 0) > 0 then
        out.effBonus = out.effBonus + 0.06
    end
    out.effBonus = math.min(0.18, out.effBonus)
    if #parts > 0 then
        out.summaryText = table.concat(parts, " · ")
    end
    return out
end

function Browser.GetItemSpecText(item)
    if not item then return "" end
    if item.isBlindBox and item.unboxed then
        return "清仓箱已验拆 · " .. (item.qualityLabel or "可清灰或直接挂卖")
    end
    local cfg = CATALOG_BY_ID[item.id]
    if not cfg then return item.specText or "" end
    if not cfg.isPeripheral then
        return cfg.specFmt or "硬件数码件 · 专供倒卖赚差价"
    end
    local qm = QUALITY_META[item.quality or "good"] or QUALITY_META.good
    local sc = item.effScale or qm.eff or 0.80
    local valPct = (cfg.statVal or 0) * sc * 100
    return string.format(cfg.specFmt or "搬砖效率+%.1f%%", valPct)
end

function Browser.EquipPeripheral(s, uid)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    local idx, item = nil, nil
    for i, inv in ipairs(br.inventory) do
        if inv.uid == uid then idx = i; item = inv; break end
    end
    if not item then return false, "未找到该商品" end
    if not item.isPeripheral or not item.slot then
        State.Toast("仅外设可替换网吧配置，硬件请转卖")
        return false, "仅外设可替换网吧配置，硬件请转卖"
    end
    local slot = item.slot
    local prev = s.p1.peripherals[slot]
    table.remove(br.inventory, idx)
    if prev then
        br.inventory[#br.inventory + 1] = prev
    end
    s.p1.peripherals[slot] = item
    Audio.Play("wb_upgrade")
    State.Float("装上桌：" .. (item.shortName or item.name), "cyan")
    State.Toast(string.format("已将【%s】换到%s！（%s）",
        item.name, Browser.SLOT_LABELS[slot] or "桌面", Browser.GetItemSpecText(item)))
    State.Bump(s)
    return true, nil
end

function Browser.UnequipPeripheral(s, slot)
    local br = Browser.Ensure(s)
    if not br or not slot then return false, "无效槽位" end
    local eq = s.p1.peripherals[slot]
    if not eq then return false, "该槽位为空" end
    if #br.inventory >= Browser.MAX_INV then
        State.Toast("货架已满(12件)，请先出一件再卸下")
        return false, "货架已满"
    end
    s.p1.peripherals[slot] = nil
    br.inventory[#br.inventory + 1] = eq
    Audio.Play("wb_click")
    State.Toast("已卸下【" .. (eq.shortName or eq.name) .. "】放回货架")
    State.Bump(s)
    return true, nil
end

-- ---------------------------------------------------------------------------
-- 咸鱼二手市场：刷新 -> 盘道验机 -> 砍价 -> 拍下
-- ---------------------------------------------------------------------------
local function pickFrom(list, rng, fallback)
    if not list or #list == 0 then return fallback or "" end
    local idx = rng and rng:Int(1, #list) or 1
    return list[idx] or list[1] or fallback or ""
end

local BIGFIND_OUTCOMES = {
    box_periph     = { name = "限定铝坨坨客制化键盘", shortName = "限定铝坨坨", colId = "xy_kb",       icon = "Textures/ui_hd/gear/gear_keyboard.png" },
    box_diy        = { name = "准新板U高刷DIY套件",  shortName = "准新板U套",  colId = "xy_rig_part", icon = "Textures/ui_hd/gear/gear_ssd.png" },
    box_retro      = { name = "限定收藏版掌机整机",   shortName = "收藏限定机", colId = "xy_dlore",    icon = "Textures/ui_hd/gear/gear_handheld.png" },
    box_gpu_untest = { name = "满血金核不锁算力神卡", shortName = "满血神卡",   colId = "xy_gpu_box",  icon = "Textures/ui_hd/gear/gear_gpu_pro.png" },
    box_vault      = { name = "准新顶配电竞主机整件", shortName = "顶配整机",   colId = "xy_ak",       icon = "Textures/ui_hd/gear/gear_laptop.png" },
}

local GOOD_OUTCOMES = {
    box_periph     = { name = "拆箱九九新无线红轴",   shortName = "无线红轴",   icon = "Textures/ui_hd/gear/gear_keyboard.png" },
    box_diy        = { name = "拆箱满血1T固态套",     shortName = "1T固态套",   icon = "Textures/ui_hd/gear/gear_ssd.png" },
    box_retro      = { name = "拆箱九成新掌机加卡带", shortName = "九新掌机",   icon = "Textures/ui_hd/gear/gear_handheld.png" },
    box_gpu_untest = { name = "点亮稳烤双风扇甜品卡", shortName = "点亮甜品卡", icon = "Textures/ui_hd/gear/gear_gpu.png" },
    box_vault      = { name = "准新微单加便携屏幕",   shortName = "准新电竞件", icon = "Textures/ui_hd/gear/gear_monitor.png" },
}

local function buildOffer(br, cfg, rng)
    local rQ = rng and rng:Next() or 0.45
    local quality
    if cfg.isBlindBox then
        quality = "good"
    elseif cfg.isRefurbDeal then
        quality = (rQ < 0.70) and "minor" or "flaw"
    elseif cfg.steady then
        if rQ < 0.50 then
            quality = "mint"
        elseif rQ < 0.92 then
            quality = "good"
        else
            quality = "minor"
        end
    else
        if rQ < 0.28 then
            quality = "mint"
        elseif rQ < 0.62 then
            quality = "good"
        elseif rQ < 0.84 then
            quality = "minor"
        else
            quality = "flaw"
        end
    end
    local qm = QUALITY_META[quality]
    local rAsk = rng and rng:Next() or 0.5
    local askBase = math.floor((cfg.askMin + (cfg.askMax - cfg.askMin) * rAsk) + 0.5)
    local ask = askBase
    if cfg.steady then
        ask = math.floor(askBase * 1.18 + 0.5)
    elseif (not cfg.isRefurbDeal) and (not cfg.isBlindBox) and quality == "flaw" and rng and rng:Next() < 0.55 then
        ask = math.floor(askBase * 0.90 + 0.5)
    end
    local valNoise = 0.95 + (rng and rng:Next() or 0.5) * 0.12
    local marketVal
    if cfg.isBlindBox then
        marketVal = math.max(25, math.floor(ask * 1.15 + 0.5))
    elseif cfg.isRefurbDeal then
        local rawMul = (quality == "flaw") and 0.42 or 0.60
        marketVal = math.max(30, math.floor(cfg.baseVal * rawMul * valNoise + 0.5))
    else
        marketVal = math.max(25, math.floor(cfg.baseVal * qm.mul * valNoise + 0.5))
    end
    local isBad = (not cfg.isBlindBox) and (quality == "flaw" or quality == "minor")
    local pitch = isBad and pickFrom(cfg.flawPitches, rng) or pickFrom(cfg.goodPitches, rng)
    local clue = isBad and pickFrom(cfg.flawClues, rng) or pickFrom(cfg.goodClues, rng)
    local credit
    if cfg.steady then
        credit = rng and rng:Int(775, 835) or 800
    elseif isBad then
        credit = rng and rng:Int(620, 710) or 670
    else
        credit = rng and rng:Int(740, 815) or 775
    end

    return {
        uid = nextUid(br),
        id = cfg.id,
        name = cfg.name,
        shortName = cfg.shortName,
        icon = cfg.icon,
        cat = cfg.cat or (cfg.isPeripheral and "periph" or "steady"),
        steady = cfg.steady == true,
        isPeripheral = cfg.isPeripheral == true,
        isBlindBox = cfg.isBlindBox == true,
        isRefurbDeal = cfg.isRefurbDeal == true,
        slot = cfg.slot,
        statKind = cfg.statKind,
        statVal = cfg.statVal,
        askPrice = ask,
        curPrice = ask,
        marketVal = marketVal,
        quality = quality,
        qualityLabel = cfg.isBlindBox and "待验清仓箱" or qm.label,
        qualityShort = cfg.isBlindBox and "清仓" or qm.short,
        effScale = qm.eff,
        credit = credit,
        pitch = pitch,
        clue = clue,
        probed = false,
        haggled = false,
        closed = false,
        refurbished = false,
        luckyBoost = 0,
        secretBand = cfg.isBlindBox and (
            ((rng and rng:Next() or 0.5) < 0.24 and "high") or
            ((rng and rng:Next() or 0.5) < 0.72 and "mid") or "low"
        ) or nil,
        inspectBand = nil,
        bids = nil,
    }
end

local function pickFromCategory(catKey, count, day, cash, rng, outList)
    local cands, fallback = {}, {}
    for _, cfg in ipairs(Browser.CATALOG) do
        local c = cfg.cat or (cfg.isPeripheral and "periph" or "steady")
        if c == catKey then
            fallback[#fallback + 1] = cfg
            if day >= (cfg.minDay or 1) or cash >= cfg.askMin then
                cands[#cands + 1] = cfg
            end
        end
    end
    if #cands < math.min(count, #fallback) then
        table.sort(fallback, function(a, b) return (a.askMin or 0) < (b.askMin or 0) end)
        cands = fallback
    end
    local pool = {}
    for _, it in ipairs(cands) do pool[#pool + 1] = it end
    for i = 1, count do
        if #pool == 0 then
            for _, it in ipairs(cands) do pool[#pool + 1] = it end
        end
        if #pool > 0 then
            local pickI = rng and rng:Int(1, #pool) or ((i - 1) % #pool + 1)
            local cfg = table.remove(pool, pickI)
            outList[#outList + 1] = cfg
        end
    end
end

function Browser.RefreshOffers(s, rng, force, payCost)
    local br = Browser.Ensure(s)
    if not br then return nil, "数据异常" end
    local cyc = (s.p1 and s.p1.cycleIndex) or 1
    if (not force) and br.lastRefreshCycle == cyc and #br.offers > 0 then
        return br, nil
    end
    if payCost then
        if (br.refreshToday or 0) >= Browser.DAILY_REFRESH_LIMIT then
            State.Toast(string.format("今日换一批次数已用完（%d/%d）", br.refreshToday or 0, Browser.DAILY_REFRESH_LIMIT))
            return nil, "刷新次数已用完"
        end
        if (s.cash or 0) < Browser.REFRESH_COST then
            State.Toast("刷新咸鱼推荐需要 ¥" .. Browser.REFRESH_COST)
            return nil, "现金不足"
        end
        if ((s.p1 and s.p1.st and s.p1.st.en) or 0) < Browser.EN_COST.refresh then
            State.Toast("换一批需要 3 点精力，先补状态")
            return nil, "精力不足"
        end
        s.p1.st.en = State.Clamp((s.p1.st.en or 0) - Browser.EN_COST.refresh)
        s.cash = s.cash - Browser.REFRESH_COST
        br.refreshToday = (br.refreshToday or 0) + 1
        State.RecordExpense(s, Browser.REFRESH_COST, "other")
    end

    br.lastRefreshCycle = cyc
    local day = s.day or 1
    local cash = s.cash or 0

    -- 每次刷出 12 件（2页）：3外设 + 4稳健倒卖 + 3清仓整箱 + 2待翻新捡漏
    local pickedCfgs = {}
    pickFromCategory("periph", 3, day, cash, rng, pickedCfgs)
    pickFromCategory("steady", 4, day, cash, rng, pickedCfgs)
    pickFromCategory("blindbox", 3, day, cash, rng, pickedCfgs)
    pickFromCategory("refurb", 2, day, cash, rng, pickedCfgs)

    local offers = {}
    for _, cfg in ipairs(pickedCfgs) do
        offers[#offers + 1] = buildOffer(br, cfg, rng)
    end
    br.offers = offers
    br.unreadOffers = false
    if payCost then
        Audio.Play("wb_click")
        State.Toast("咸鱼已刷出 12 条新货（外设/稳健/清仓/待翻新）")
        State.Bump(s)
    end
    return br, nil
end

function Browser.ProbeOffer(s, uid)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, o in ipairs(br.offers) do
        if o.uid == uid then
            if o.closed then
                State.Toast("该卖家已下架或拉黑")
                return false, "已下架"
            end
            if o.probed then
                State.Toast(o.isBlindBox and ("已验货：" .. (o.qualityLabel or "品质区间")) or ("已盘道验明：" .. o.qualityLabel))
                return false, "已盘道"
            end
            if (s.p1.st.en or 0) < 2 then
                State.Toast((o.isBlindBox and "开封前验货" or "盘道验机") .. "需要 2 点精力")
                return false, "精力不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 2)
            o.probed = true
            if o.isBlindBox then
                local sense = Skills.SniperScamSense(s)
                local band = o.secretBand or (((o.uid or 1) % 3 == 0) and "high" or "mid")
                if sense >= 0.05 and band == "mid" and ((o.uid or 1) % 2 == 0) then
                    band = "high"
                end
                o.inspectBand = band
                if band == "high" then
                    o.luckyBoost = 0.10
                    o.qualityLabel = "验货:成色较优"
                    o.pitch = "验货区间：极高概率拆出九九新尖货（估价 1.25x~2.6x）！"
                    State.Toast("验货完毕：该整箱成色较优，值得入手！")
                elseif band == "mid" then
                    o.luckyBoost = 0.03
                    o.qualityLabel = "验货:常规成色"
                    o.pitch = "验货区间：常见拆机良件（估价 0.90x~1.50x）。"
                    State.Toast("验货完毕：常规成色整箱，小赚或保本为主")
                else
                    o.luckyBoost = 0
                    o.qualityLabel = "验货:瑕疵风险"
                    o.pitch = "验货告警：边角受潮较多，入手多半需烤机翻新！"
                    State.Toast("验货告警：此箱瑕疵风险偏高，慎拍！")
                end
                Audio.Play("wb_click")
            else
                o.pitch = string.format("盘道实测：%s，咸鱼行价约 ¥%d。", o.qualityLabel, o.marketVal)
                Audio.Play("wb_click")
                State.Toast(string.format("盘道完成：%s（估价 ¥%d）", o.qualityLabel, o.marketVal))
            end
            State.Bump(s)
            return true, nil
        end
    end
    return false, "未找到货品"
end

function Browser.HaggleOffer(s, uid, mode, rng)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, o in ipairs(br.offers) do
        if o.uid == uid then
            if o.closed then
                State.Toast("该货已下架")
                return false, "已下架"
            end
            if o.haggled then
                State.Toast("这单已砍过价，再砍卖家就要拉黑了")
                return false, "已砍过价"
            end
            if ((s.p1 and s.p1.st and s.p1.st.en) or 0) < Browser.EN_COST.haggle then
                State.Toast("精力不足 2，砍价实在没力气")
                return false, "精力不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - Browser.EN_COST.haggle)
            o.haggled = true
            local isHard = (mode == "cut32")
            local pct = isHard and 0.68 or 0.85
            local prob = isHard and 0.44 or 0.82
            if o.probed and (o.quality == "flaw" or o.quality == "minor") then
                prob = math.min(0.92, prob + 0.14)
            end
            if (rng and rng:Next() or 0.5) < prob then
                o.curPrice = math.max(15, math.floor((o.curPrice or o.askPrice) * pct + 0.5))
                o.pitch = isHard
                    and string.format("算你狠！底价 ¥%d 拿走吧！", o.curPrice)
                    or string.format("小刀一下成，¥%d 交个朋友！", o.curPrice)
                Audio.Play("wb_click")
                State.Toast(string.format("砍价成功！现价 ¥%d", o.curPrice))
                State.Bump(s)
                return true, "ok"
            else
                if isHard then
                    o.closed = true
                    o.pitch = "屠龙刀太狠，卖家已关闭链接并拉黑你！"
                    Audio.Play("wb_alert")
                    State.Toast("屠龙刀砍翻了，卖家直接拉黑关闭！")
                    State.Bump(s)
                    return false, "closed"
                else
                    o.pitch = "本来挂得就低了，¥" .. tostring(o.curPrice) .. " 一分不让。"
                    Audio.Play("wb_click")
                    State.Toast("卖家没松口，维持原价 ¥" .. tostring(o.curPrice))
                    State.Bump(s)
                    return false, "refused"
                end
            end
        end
    end
    return false, "未找到货品"
end

function Browser.GetOfferPayPrice(s, o)
    if not o then return 0, false end
    local br = Browser.Ensure(s)
    local raw = o.curPrice or o.askPrice or 50
    if br and br.flipCoupon then
        return math.max(10, math.floor(raw * 0.85 + 0.5)), true
    end
    return raw, false
end

function Browser.BuyOffer(s, uid)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    local _, _, remToday = Browser.GetDailyBuyQuota(s)
    if remToday <= 0 then
        State.Toast("今日咸鱼淘货次数已用完")
        return false, "日限已满"
    end
    if #br.inventory >= Browser.MAX_INV then
        State.Toast("我的货架已满(12件)，请先出货或卸下")
        return false, "货架已满"
    end
    for i, o in ipairs(br.offers) do
        if o.uid == uid then
            if o.closed then
                State.Toast("该链接已关闭")
                return false, "已下架"
            end
            local price, usedCoupon = Browser.GetOfferPayPrice(s, o)
            if (s.cash or 0) < price then
                State.Toast("现金不足 ¥" .. tostring(price))
                return false, "现金不足"
            end
            local buyEn = Browser.GetBuyEnergyCost(price)
            if ((s.p1 and s.p1.st and s.p1.st.en) or 0) < buyEn then
                State.Toast(string.format("精力不足 %d，没力气对接下单", buyEn))
                return false, "精力不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - buyEn)
            br.boughtToday = (br.boughtToday or 0) + 1
            s.cash = s.cash - price
            State.RecordExpense(s, price, "invest")
            if usedCoupon then br.flipCoupon = false end
            Skills.AddStat(s, "flipsBought", 1)
            table.remove(br.offers, i)

            local inv = {
                uid = nextUid(br),
                id = o.id,
                name = o.name,
                shortName = o.shortName,
                icon = o.icon,
                cat = o.cat or (o.isPeripheral and "periph" or "steady"),
                steady = o.steady == true,
                isPeripheral = o.isPeripheral,
                isBlindBox = o.isBlindBox == true,
                isRefurbDeal = o.isRefurbDeal == true,
                unboxed = false,
                luckyBoost = o.luckyBoost or 0,
                inspectBand = o.inspectBand,
                secretBand = o.secretBand,
                probedAtBuy = o.probed == true,
                unboxTier = nil,
                slot = o.slot,
                statKind = o.statKind,
                statVal = o.statVal,
                cost = price,
                marketVal = o.marketVal,
                quality = o.quality,
                qualityLabel = o.qualityLabel,
                qualityShort = o.qualityShort,
                effScale = o.effScale,
                inspected = o.isBlindBox and false or o.probed,
                refurbished = false,
                bids = nil,
            }
            br.inventory[#br.inventory + 1] = inv
            Audio.Play("wb_cash")
            if inv.isBlindBox then
                State.Float(string.format("-¥%d 收清仓箱", price), "magenta")
                State.Toast(string.format("¥%d 拍下清仓箱【%s】%s，回「我的货架」当场清点！",
                    price, inv.name, usedCoupon and "(用券85折)" or ""))
                State.AddLog(s, string.format("咸鱼 ¥%d 入手清仓箱【%s】", price, inv.name))
            else
                State.Float(string.format("-¥%d 收【%s】", price, inv.shortName), "cyan")
                State.Toast(string.format("¥%d 拍下【%s】%s，已入我的货架",
                    price, inv.name, usedCoupon and "(用券85折)" or ""))
                State.AddLog(s, string.format("咸鱼 ¥%d 收下【%s】", price, inv.name))
            end
            State.Bump(s)
            return true, inv
        end
    end
    return false, "未找到货品"
end

-- ---------------------------------------------------------------------------
-- 我的货架：清点整箱 -> 验机 -> 清灰/烤机精修 -> 生成买家出价 -> 成交出货
-- ---------------------------------------------------------------------------
function Browser.UnboxItem(s, uid, rng)
    local br = Browser.Ensure(s)
    if not br then return false, nil, "数据异常" end
    for _, inv in ipairs(br.inventory) do
        if inv.uid == uid then
            if not inv.isBlindBox then
                State.Toast("这件商品不是清仓整箱，可直接验机或上架")
                return false, nil, "非清仓箱"
            end
            if inv.unboxed then
                State.Toast("这个清仓箱已经清点揭晓过啦")
                return false, nil, "已清点"
            end
            local baseCost = math.max(30, inv.cost or 60)
            local skillSense = math.min(0.10, Skills.SniperScamSense(s))
            local band = inv.inspectBand or inv.secretBand or "mid"
            local bigfindProb, goodProb, midProb
            if band == "high" then
                bigfindProb = math.min(0.42, 0.24 + skillSense)
                goodProb = 0.58 - (bigfindProb - 0.24)
                midProb = 0.16
            elseif band == "low" then
                bigfindProb = 0.02
                goodProb = 0.14 + skillSense * 0.5
                midProb = 0.44
            else
                bigfindProb = math.min(0.18, 0.08 + skillSense)
                goodProb = 0.42
                midProb = 0.32
            end
            local roll = (rng and rng:Next()) or 0.35
            local randSub = (rng and rng:Next()) or 0.5
            local tier

            if roll < bigfindProb then
                tier = "bigfind"
                local mul = 2.05 + randSub * 0.65
                inv.marketVal = math.floor(baseCost * mul + 0.5)
                inv.quality = "mint"
                inv.qualityLabel = "极品大漏"
                inv.qualityShort = "大漏"
                inv.effScale = 1.00
                local rep = BIGFIND_OUTCOMES[inv.id]
                if rep then
                    inv.name = rep.name
                    inv.shortName = rep.shortName
                    inv.icon = rep.icon
                end
                local colId = rep and rep.colId or "xy_kb"
                local okCol, Collection = pcall(require, "phase1/Collection")
                local colItems = (okCol and s and s.collection and s.collection.items) or {}
                local function isDiscovered(cid)
                    return colItems[cid] and (colItems[cid].count or 0) > 0
                end
                if inv.id == "box_periph" then
                    local alts = {
                        { id = "xy_kb",      name = "限定铝坨坨客制化键盘", shortName = "限定铝坨坨", icon = "Textures/ui_hd/gear/gear_keyboard.png" },
                        { id = "xy_mouse",   name = "赛事微动无线鼠",       shortName = "竞赛无线鼠", icon = "Textures/ui_hd/gear/gear_mouse.png" },
                        { id = "xy_headset", name = "网咖降噪大耳麦",       shortName = "降噪大耳麦", icon = "Textures/ui_hd/gear/gear_headset.png" },
                    }
                    local uncol = {}
                    for _, a in ipairs(alts) do if not isDiscovered(a.id) then uncol[#uncol + 1] = a end end
                    local pool = (#uncol > 0) and uncol or alts
                    local pick = pool[math.max(1, math.min(#pool, math.floor(randSub * #pool) + 1))]
                    if pick then
                        colId = pick.id
                        inv.name, inv.shortName, inv.icon = pick.name, pick.shortName, pick.icon
                    end
                elseif (inv.id == "box_retro" or inv.id == "box_vault" or inv.id == "box_diy") and not isDiscovered("xy_gold_ticket") and (isDiscovered(colId) or randSub < 0.38) then
                    colId = "xy_gold_ticket"
                    inv.name = "古董点卡合集"
                    inv.shortName = "古董点卡"
                    inv.icon = "Textures/ui_hd/icons/cash.png"
                end
                local colRes = (okCol and Collection) and Collection.Record(s, colId, inv.marketVal) or nil
                State.PushSurpriseCard({
                    header = "咸鱼拆出大漏",
                    name = inv.name,
                    icon = inv.icon or "Textures/ui_hd/gear/gear_box_gpu.png",
                    tier = "gold",
                    estCash = inv.marketVal,
                    isNew = colRes and colRes.isNew or false,
                    subText = "已收录至收藏图鉴",
                })
                Audio.Play("wb_bigdrop")
                State.Float("淘出大漏! ¥" .. inv.marketVal, "gold")
                State.Toast(string.format("清点出【%s】！极品大漏估价 ¥%d！", inv.name, inv.marketVal))
                State.AddLog(s, string.format("咸鱼清仓箱拆出【%s】极品大漏（估¥%d）", inv.name, inv.marketVal))
            elseif roll < bigfindProb + goodProb then
                tier = "good"
                local mul = 1.24 + randSub * 0.28
                inv.marketVal = math.floor(baseCost * mul + 0.5)
                inv.quality = "good"
                inv.qualityLabel = "清点小赚"
                inv.qualityShort = "小赚"
                inv.effScale = 0.85
                local rep = GOOD_OUTCOMES[inv.id]
                if rep then
                    inv.name = rep.name
                    inv.shortName = rep.shortName
                    inv.icon = rep.icon
                end
                Audio.Play("wb_cash")
                State.Float("清点小赚 ¥" .. inv.marketVal, "green")
                State.Toast(string.format("清点出【%s】！成色不错估价 ¥%d", inv.name, inv.marketVal))
            elseif roll < bigfindProb + goodProb + midProb then
                tier = "mid"
                local mul = 0.88 + randSub * 0.17
                inv.marketVal = math.floor(baseCost * mul + 0.5)
                inv.quality = "minor"
                inv.qualityLabel = "勉强回本(微瑕)"
                inv.qualityShort = "微瑕"
                inv.effScale = 0.60
                inv.name = "拆封微瑕件 · " .. (inv.shortName or "散件")
                Audio.Play("wb_click")
                State.Toast(string.format("清点勉强回本（估价 ¥%d），可进翻新台抢救提价！", inv.marketVal))
            else
                tier = "brick"
                local mul = 0.40 + randSub * 0.16
                inv.marketVal = math.max(15, math.floor(baseCost * mul + 0.5))
                inv.quality = "flaw"
                inv.qualityLabel = "暗病残次件"
                inv.qualityShort = "残次"
                inv.effScale = 0.35
                inv.name = "战损暗病散件 · " .. (inv.shortName or "废件")
                Audio.Play("wb_alert")
                State.Toast(string.format("清点遇暗病残次件（估 ¥%d），可尝试烤机救活或止损！", inv.marketVal))
            end

            inv.unboxed = true
            inv.inspected = true
            inv.unboxTier = tier
            inv.bids = nil
            State.Bump(s)
            return true, inv, tier
        end
    end
    return false, nil, "未找到清仓箱"
end

function Browser.InspectInventory(s, uid)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, inv in ipairs(br.inventory) do
        if inv.uid == uid then
            if inv.isBlindBox and not inv.unboxed then
                return Browser.UnboxItem(s, uid)
            end
            if inv.inspected then
                State.Toast("已完成验机：" .. (inv.qualityLabel or ""))
                return false, "已验机"
            end
            if (s.p1.st.en or 0) < 1 then
                State.Toast("到手验机需要 1 点精力")
                return false, "精力不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 1)
            inv.inspected = true
            Audio.Play("wb_click")
            State.Toast(string.format("验机完毕：%s，行价约 ¥%d", inv.qualityLabel, inv.marketVal))
            State.Bump(s)
            return true, nil
        end
    end
    return false, "未找到货品"
end

function Browser.RefurbishItem(s, uid, mode, rng)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    local rMode = mode or "clean"
    for _, inv in ipairs(br.inventory) do
        if inv.uid == uid then
            if inv.isBlindBox and not inv.unboxed then
                State.Toast("先当场清点开封后再决定是否翻新")
                return false, "未清点"
            end
            if not inv.inspected then
                State.Toast("请先验机摸清成色，再决定是否清灰翻新")
                return false, "未验机"
            end
            if inv.refurbished then
                State.Toast("这件已经精清灰翻新过了")
                return false, "已翻新"
            end
            if inv.quality == "mint" then
                State.Toast("已是九九新极品，无需再翻新")
                return false, "无需翻新"
            end

            if rMode == "deep" then
                if (s.p1.st.en or 0) < 4 then
                    State.Toast("烤机精修台作业需要 4 点精力")
                    return false, "精力不足"
                end
                if (s.cash or 0) < Browser.DEEP_REFURB_COST then
                    State.Toast("烤机精修耗材（导热垫/焊锡/工具）需 ¥" .. Browser.DEEP_REFURB_COST)
                    return false, "现金不足"
                end
                s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 4)
                s.cash = s.cash - Browser.DEEP_REFURB_COST
                State.RecordExpense(s, Browser.DEEP_REFURB_COST, "other")

                local cfg = CATALOG_BY_ID[inv.id]
                local refBase = (cfg and not cfg.isBlindBox) and cfg.baseVal or math.max(inv.marketVal or 100, inv.cost or 100)
                local baseProb = (inv.quality == "flaw") and 0.58 or 0.74
                local skillAdd = Skills.NightShiftRepairBonus(s) * 0.4 + Skills.SniperScamSense(s) * 0.5
                local prob = math.min(0.92, baseProb + skillAdd)
                local roll = (rng and rng:Next()) or 0.35
                local subR = (rng and rng:Next()) or 0.5

                inv.cost = (inv.cost or 0) + Browser.DEEP_REFURB_COST
                inv.refurbished = true
                inv.bids = nil

                if roll <= prob then
                    if inv.quality == "flaw" then
                        local qm = QUALITY_META.good
                        inv.quality = "good"
                        inv.qualityLabel = "暗病救活·良品"
                        inv.qualityShort = "救活"
                        inv.effScale = qm.eff
                        inv.marketVal = math.max((inv.marketVal or 60) + 45, math.floor(refBase * 0.92 + 0.5))
                        Audio.Play("wb_bigdrop")
                        State.Float("烤机救活! ¥" .. inv.marketVal, "gold")
                        State.Toast(string.format("神手烤机救活【%s】！行价暴涨至 ¥%d！", inv.shortName, inv.marketVal))
                    else
                        local qm = QUALITY_META.mint
                        inv.quality = "mint"
                        inv.qualityLabel = "烤机精修·极品"
                        inv.qualityShort = "极品"
                        inv.effScale = qm.eff
                        if inv.isRefurbDeal then
                            inv.marketVal = math.floor(refBase * (1.06 + subR * 0.16) + 0.5)
                        else
                            inv.marketVal = math.floor((inv.marketVal or refBase) * 1.32 + 0.5)
                        end
                        Audio.Play("wb_bigdrop")
                        State.Float("烤机满血! ¥" .. inv.marketVal, "gold")
                        State.Toast(string.format("烤机精修大成！【%s】焕新至 ¥%d！", inv.shortName, inv.marketVal))
                    end
                    State.Bump(s)
                    return true, "ok"
                else
                    if inv.quality == "flaw" then
                        inv.quality = "flaw"
                        inv.qualityLabel = "彻底报废件"
                        inv.qualityShort = "报废"
                        inv.effScale = 0.20
                        inv.marketVal = math.max(20, math.floor((inv.cost or 60) * 0.28 + 0.5))
                        Audio.Play("wb_alert")
                        State.Float("烤机过热翻车", "red")
                        State.Toast(string.format("烤机过热失败！【%s】仅剩废件残值 ¥%d", inv.shortName, inv.marketVal))
                    else
                        inv.quality = "minor"
                        inv.qualityLabel = "焊点虚焊(保底)"
                        inv.qualityShort = "虚焊"
                        inv.effScale = 0.55
                        inv.marketVal = math.max(25, math.floor((inv.marketVal or 100) * 0.92 + 0.5))
                        Audio.Play("wb_alert")
                        State.Float("精修微瑕保底", "amber")
                        State.Toast(string.format("精修手抖略微虚焊，保底估价 ¥%d", inv.marketVal))
                    end
                    State.Bump(s)
                    return false, "fail"
                end
            else
                if inv.quality == "flaw" then
                    State.Toast("清灰修不好暗病，点「精修 ¥25」抢救")
                    return false, "暗病不可翻新"
                end
                if (s.p1.st.en or 0) < 3 then
                    State.Toast("清灰换硅脂翻新需要 3 点精力")
                    return false, "精力不足"
                end
                if (s.cash or 0) < Browser.REFURBISH_COST then
                    State.Toast("翻新耗材（硅脂/清灰剂）需 ¥" .. Browser.REFURBISH_COST)
                    return false, "现金不足"
                end
                s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 3)
                s.cash = s.cash - Browser.REFURBISH_COST
                State.RecordExpense(s, Browser.REFURBISH_COST, "other")

                local newQ = (inv.quality == "minor") and "good" or "mint"
                local qm = QUALITY_META[newQ]
                inv.quality = newQ
                inv.qualityLabel = qm.label
                inv.qualityShort = qm.short
                inv.effScale = qm.eff
                inv.cost = (inv.cost or 0) + Browser.REFURBISH_COST
                inv.marketVal = math.floor((inv.marketVal or 100) * 1.14 + 0.5)
                inv.refurbished = true
                inv.bids = nil

                Audio.Play("wb_upgrade")
                State.Float("翻新升档 ¥" .. inv.marketVal, "gold")
                State.Toast(string.format("清灰换硅脂成功！【%s】升为 %s（估价 ¥%d）", inv.shortName, inv.qualityLabel, inv.marketVal))
                State.Bump(s)
                return true, nil
            end
        end
    end
    return false, "未找到货品"
end

-- 同城装机单每天只有一批，论坛传闻和收货价读取同一份日程。
local function gpuSession(s)
    local minute = s.minute or 480
    return (s.day or 1) * 2 + (minute < 480 and -1 or (minute >= 1080 and 1 or 0))
end

function Browser.BidsValid(s, inv)
    return inv.bids and #inv.bids >= 2 and (inv.id ~= "gpu" or inv.bidSession == gpuSession(s))
end

function Browser.GenerateBids(s, uid, rng)
    local br = Browser.Ensure(s)
    if not br then return nil, "数据异常" end
    for _, inv in ipairs(br.inventory) do
        if inv.uid == uid then
            if inv.isBlindBox and not inv.unboxed then
                State.Toast("先当场清点成色再上架售卖！")
                return nil, "未清点"
            end
            if not inv.inspected then
                State.Toast("请先验机摸清成色再上架出价！")
                return nil, "未验机"
            end
            if Browser.BidsValid(s, inv) then
                return inv.bids, nil
            end
            local okDl, dl = pcall(require, "phase1/DailyLucky")
            local flipMul = (okDl and dl and s and s.dailyLucky) and (dl.GetModifiers(s).flipMul or 1.0) or 1.0
            local mv = math.floor((inv.marketVal or 100) * flipMul + 0.5)
            local r1 = rng and rng:Next() or 0.5
            local r2 = rng and rng:Next() or 0.5
            local fastPrice = math.max(15, math.floor(mv * (0.88 + r1 * 0.06) + 0.5))
            local highProb = (inv.quality == "mint") and 0.60 or ((inv.quality == "good") and 0.45 or 0.25)
            local bid2
            if (rng and rng:Next() or 0.5) < highProb then
                local hp = math.max(fastPrice + 5, math.floor(mv * (1.02 + r2 * 0.09) + 0.5))
                bid2 = {
                    kind = "high",
                    buyer = "急用高价哥",
                    price = hp,
                    msg = string.format("正好急着装机用！¥%d 秒拍不废话。", hp),
                }
            else
                local lp = math.max(15, math.floor(mv * (0.76 + r2 * 0.08) + 0.5))
                bid2 = {
                    kind = "low",
                    buyer = "精打细算的买家",
                    price = lp,
                    msg = string.format("预算紧，¥%d 包邮行不行嘛？", lp),
                }
            end
            if inv.id == "gpu" then
                inv.bidSession = gpuSession(s)
                local evening = inv.bidSession % 2 == 1
                local rush = evening == (br.gpuEvening == true)
                local price = math.floor(mv * (rush and 1.18 or 0.83) + 0.5)
                bid2 = {
                    kind = rush and "high" or "low", buyer = "装机店", price = price,
                    msg = rush and "急单缺卡，整批加价收。" or "备货充足，只收低价卡。",
                }
            end
            inv.bids = {
                {
                    kind = "fast",
                    buyer = "同城痛快哥",
                    price = fastPrice,
                    msg = string.format("本市面交秒收 ¥%d，当场确认收货。", fastPrice),
                },
                bid2,
            }
            Audio.Play("wb_click")
            State.Bump(s)
            return inv.bids, nil
        end
    end
    return nil, "未找到货品"
end

function Browser.AcceptBid(s, uid, bidIdx)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for i, inv in ipairs(br.inventory) do
        if inv.uid == uid then
            local bid = inv.bids and inv.bids[bidIdx or 1]
            if not bid or not Browser.BidsValid(s, inv) then
                State.Toast("报价已换档，请重新询价")
                return false, "出价已失效"
            end
            local sellEn = (Browser.EN_COST and Browser.EN_COST.sell) or 4
            if ((s.p1 and s.p1.st and s.p1.st.en) or 0) < sellEn then
                State.Toast(string.format("咸鱼成交出货需 %d 精力，先补状态", sellEn))
                return false, "精力不足"
            end
            local sellPrice = bid.price or inv.marketVal or 100
            local profit = sellPrice - (inv.cost or 0)
            if s.p1 and s.p1.st then
                s.p1.st.en = State.Clamp((s.p1.st.en or 0) - sellEn)
            end
            s.cash = (s.cash or 0) + sellPrice
            s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + math.max(0, profit)
            if profit > 0 then
                State.RecordIncome(s, profit, "other")
            end
            br.profitTotal = (br.profitTotal or 0) + profit
            br.dealsClosed = (br.dealsClosed or 0) + 1
            Skills.AddStat(s, "flipsSold", 1)
            table.remove(br.inventory, i)

            if profit >= 0 then
                Audio.Play("wb_cash")
                State.Float(string.format("出货 +¥%d(净+%d)", sellPrice, profit), "gold")
                State.Toast(string.format("卖给%s得 ¥%d！净赚 ¥%d", bid.buyer, sellPrice, profit))
                State.AddLog(s, string.format("咸鱼卖出【%s】收¥%d（净赚¥%d）", inv.shortName, sellPrice, profit))
            else
                Audio.Play("wb_click")
                State.Float(string.format("止损 +¥%d(%d)", sellPrice, profit), "amber")
                State.Toast(string.format("止损出掉【%s】收 ¥%d（亏损 ¥%d）", inv.shortName, sellPrice, -profit))
                State.AddLog(s, string.format("咸鱼止损【%s】回款¥%d", inv.shortName, sellPrice))
            end
            State.Bump(s)
            return true, profit
        end
    end
    return false, "未找到货品"
end

-- ---------------------------------------------------------------------------
-- 水吧论坛情报：刷新每日3帖 -> 花2精查证发帖背景 -> 采纳联动次日暴涨/优惠券/口碑
-- ---------------------------------------------------------------------------
local MARKET_RUMOR_UP = {
    gold      = "【内部】下版拟改深渊掉落，无色币明早看涨！",
    raid      = "【情报】禁区明早开高产战区，摸金币齐飞！",
    boost     = "【冲星】赛季末最后三天，《农药》急单大涨！",
    companion = "【活动】平台明搞语音嘉年华，《暖心》涨薪！",
    private   = "【合区】《一刀999》新合区，元宝需求看涨！",
    account   = "【比武】《梦幻》明日群雄争霸，五开大涨！",
}

local MARKET_RUMOR_DOWN = {
    gold      = "【警告】大量工作室涌入，明早无色币恐跳水！",
    raid      = "【风声】《八宝粥》暗削掉率，明天单价恐跌！",
    boost     = "【内卷】大批代练涌入《农药》，明天恐降价！",
    companion = "【分流】连麦主播扎堆分流，《暖心》明早走低！",
    private   = "【抛压】《一刀999》大行会清仓，谨防踩踏！",
    account   = "【改动】《梦幻》收紧功绩，明天五开恐微跌！",
}

function Browser.RefreshIntel(s, rng, force)
    local br = Browser.Ensure(s)
    if not br then return nil end
    local day = s.day or 1
    if (not force) and br.lastIntelDay == day and #br.intel > 0 then
        return br.intel
    end
    if br.lastIntelDay ~= day or br.gpuEvening == nil then
        br.gpuEvening = (rng and rng:Next() or math.random()) < 0.5
    end
    br.lastIntelDay = day

    local order = Games.ORDER or { "gold", "raid", "boost", "companion", "private", "account" }
    local gIdx = rng and rng:Int(1, #order) or 1
    local targetGame = order[gIdx] or "gold"
    local dir = (rng and rng:Next() or 0.4) < 0.68 and "up" or "down"
    local marketIsTrue = (rng and rng:Next() or 0.3) < 0.72
    local flipIsTrue = (rng and rng:Next() or 0.3) < 0.76
    local rushTime = br.gpuEvening == flipIsTrue and "18点后" or "18点前"
    local orderIsTrue = (rng and rng:Next() or 0.3) < 0.78

    local marketBody = (dir == "up") and (MARKET_RUMOR_UP[targetGame] or MARKET_RUMOR_UP.gold)
        or (MARKET_RUMOR_DOWN[targetGame] or MARKET_RUMOR_DOWN.gold)
    local tgCfg = Games.Get(targetGame)

    br.intel = {
        {
            id = "intel_mkt_" .. day,
            board = "行情吧",
            kind = "market",
            title = string.format("%s · %s", tgCfg.short, dir == "up" and "明早看涨风声" or "明早看跌预警"),
            teaser = marketBody,
            targetGame = targetGame,
            dir = dir,
            isTrue = marketIsTrue,
            verified = false,
            adopted = false,
            verdictText = marketIsTrue
                and "查过发帖人历史战绩：前三次全中，可信！"
                or  "扒完主页是3天新号，疑似狗庄钓鱼接盘！",
        },
        {
            id = "intel_flip_" .. day,
            board = "图拉丁吧",
            kind = "flip",
            title = "装机店急单 · 同城85折券",
            teaser = rushTime .. "加价收双风扇显卡，附券码",
            isTrue = flipIsTrue,
            verified = false,
            adopted = false,
            verdictText = flipIsTrue
                and ("店主确认：" .. rushTime .. "加价收卡，券可用")
                or  ("假券！店主说" .. (br.gpuEvening and "18点后" or "18点前") .. "才加价"),
        },
        {
            id = "intel_ord_" .. day,
            board = "网吧瓜田",
            kind = "order",
            title = "邻街大老板组团悬赏帖",
            teaser = "极速口碑贴热榜，回帖晒战绩攒口碑招大单！",
            isTrue = orderIsTrue,
            verified = false,
            adopted = false,
            verdictText = orderIsTrue
                and "老水友顶帖实锤，晒战绩稳涨口碑 +2！"
                or  "水贴早已被删封，回帖白耗精力还被喷。",
        },
    }
    br.unreadIntel = false
    return br.intel
end

function Browser.VerifyIntel(s, postId)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, post in ipairs(br.intel) do
        if post.id == postId then
            if post.verified then
                State.Toast("已查证过该贴：" .. (post.isTrue and "实锤可信" or "钓鱼假帖"))
                return false, "已查证"
            end
            if (s.p1.st.en or 0) < 2 then
                State.Toast("交叉核实帖子真伪需要 2 点精力")
                return false, "精力不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 2)
            post.verified = true
            Skills.AddStat(s, "intelVerified", 1)
            Audio.Play("wb_click")
            State.Toast(post.isTrue and "查证结果：实锤可信，可放心采纳！" or "查证预警：狗庄钓鱼贴，千万别信！")
            State.Bump(s)
            return true, nil
        end
    end
    return false, "帖子不存在"
end

function Browser.AdoptIntel(s, postId)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, post in ipairs(br.intel) do
        if post.id == postId then
            if post.adopted then
                State.Toast("该条情报已处置完毕")
                return false, "已处置"
            end
            post.adopted = true
            if post.isTrue then
                if post.kind == "market" then
                    Market.SetPendingForecast(s, post.targetGame, post.dir)
                    AuctionFlip.ApplyTiebaHint(s, post.targetGame, post.dir)
                    local g = Games.Get(post.targetGame)
                    Audio.Play("wb_upgrade")
                    State.Float("锁定明早风向!", "gold")
                    State.Toast(string.format("已采纳情报！明早 08:00 《%s》将按预期%s（拍卖行已同步实锤）",
                        g.short, post.dir == "up" and "强势走高" or "明显回落"))
                    State.AddLog(s, string.format("水吧论坛锁定《%s》明早行情风向", g.short))
                elseif post.kind == "flip" then
                    br.flipCoupon = true
                    local revealed = 0
                    for _, o in ipairs(br.offers or {}) do
                        if o.quality == "flaw" and not o.probed then
                            o.probed = true
                            o.pitch = "【水吧避雷曝光】实测为暗病返修货，谨慎出价！"
                            revealed = revealed + 1
                        end
                    end
                    Audio.Play("wb_upgrade")
                    State.Float("得咸鱼85折券!", "cyan")
                    State.Toast(string.format("领到咸鱼85折捡漏券%s！",
                        revealed > 0 and ("，并扒出" .. revealed .. "件暗病雷") or ""))
                else
                    s.p1.crew = s.p1.crew or { rep = 10 }
                    s.p1.crew.rep = math.min(100, (s.p1.crew.rep or 10) + 2)
                    s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 3)
                    Audio.Play("wb_cash")
                    State.Float("口碑+2 心情+3", "green")
                    State.Toast("水吧晒战绩圈粉，网吧口碑 +2、心情 +3！")
                end
            else
                if post.verified then
                    br.scamsDodged = (br.scamsDodged or 0) + 1
                    s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 2)
                    Audio.Play("wb_click")
                    State.Float("举报钓鱼贴!", "green")
                    State.Toast("识破狗庄钓鱼贴并果断举报，避坑成功（心情+2）")
                else
                    local fine = math.min(math.floor(s.cash or 0), 10)
                    s.cash = (s.cash or 0) - fine
                    if fine > 0 then State.RecordExpense(s, fine, "other") end
                    s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 4)
                    Audio.Play("wb_alert")
                    State.Float("轻信假帖被坑!", "red")
                    State.Toast(fine > 0
                        and string.format("没查证就被假帖套路！交学费 -¥%d、心情 -4", fine)
                        or "轻信水贴白忙一场，心情 -4（下次先花2精查证）")
                end
            end
            State.Bump(s)
            return true, nil
        end
    end
    return false, "帖子不存在"
end

-- ---------------------------------------------------------------------------
-- 挂机桌面/手机右下角弹广告与系统异常多步真实交互（4大场景：高仿广告 / 任务管理器 / 网吧限时福利 / 手机推送短信）
-- ---------------------------------------------------------------------------
function Browser.TryTriggerDeskAlert(s, rng)
    local br = Browser.Ensure(s)
    if not br or not s.p1.pcOnline or s.p1.sleeping then return nil end
    -- 第一天刚开机留白，优先把首波弹窗舞台让给局内游戏事件
    if (s.day or 1) == 1 and (s.minute or 0) < (19 * 60 + 15) then return nil end
    if #(s.p1.windows or {}) == 0 then return nil end
    if State.runtime.pendingDeskAlert or State.runtime.pendingLiveEvent then return nil end
    if (br.alertCdSlices or 0) > 0 then
        br.alertCdSlices = br.alertCdSlices - 1
        return nil
    end
    if not rng or rng:Next() > 0.24 then return nil end

    br.alertCdSlices = 3
    local roll = rng:Next()
    local function kindFromRoll(v)
        if v < 0.34 then return "taskmgr"
        elseif v < 0.66 then return "scam_ad"
        elseif v < 0.84 then return "flash_deal"
        else return "phone_push" end
    end
    if br.lastDeskAlertKind and kindFromRoll(roll) == br.lastDeskAlertKind then
        roll = (roll + 0.36) % 1.0
    end
    local alert
    if roll < 0.34 then
        local rogueCpu = rng:Int(92, 99)
        local procs = {
            { id = "game",   name = "Game_Client.exe",  desc = "当前搬砖游戏主程序",     path = "C:\\Games\\DNF\\Client.exe",          signer = "正版数字签名",     memMb = rng:Int(980, 1420), cpu = rng:Int(16, 28), rogue = false },
            { id = "rogue",  name = "Miner_Update.exe", desc = "后台偷跑挖矿弹窗进程",   path = "C:\\Users\\Temp\\svch0st_miner.exe",   signer = "未知来源 · 高危", memMb = rng:Int(640, 1120), cpu = rogueCpu,          rogue = true },
            { id = "qq",     name = "ChatApp_2014.exe",      desc = "即时聊天与派单客户端",   path = "C:\\Program Files\\ChatSoft\\企聊.exe",   signer = "官方验证签名", memMb = rng:Int(180, 260),  cpu = rng:Int(3, 6),   rogue = false },
            { id = "audio",  name = "Audio_Svc.exe",    desc = "云端背景音乐服务",     path = "C:\\Windows\\System32\\AudioSvc.exe",  signer = "Microsoft Windows", memMb = rng:Int(48, 92),    cpu = rng:Int(2, 4),   rogue = false },
        }
        local swapIdx = rng:Int(1, 3)
        procs[2], procs[swapIdx] = procs[swapIdx], procs[2]
        alert = {
            kind = "taskmgr",
            cornerTag = "电脑管家 · CPU警报",
            cornerTitle = string.format("CPU 占用飙至 %d%%！", rogueCpu),
            cornerSub = "疑有挖矿/弹窗进程，结束可享+6%效率",
            title = "Windows 任务管理器 · 异常排查",
            subtitle = "核对可疑进程路径与签名，再决定是否结束。",
            rogueCpu = rogueCpu,
            procs = procs,
        }
    elseif roll < 0.66 then
        local variant = (rng:Next() < 0.5) and "gold" or "box"
        local isLegit = (rng:Next() < 0.42)
        if variant == "gold" then
            if isLegit then
                alert = {
                    kind = "scam_ad",
                    variant = "gold",
                    isLegit = true,
                    badge = "渠道补贴",
                    headline = "合作补贴 ¥2.15/万 收币",
                    cornerTag = "活动推送 · 合作渠道",
                    cornerTitle = "合作老渠道 ¥2.15/万 补贴收币",
                    cornerSub = "官网核验通道 · 无押金零手续费 ›",
                    title = "极速合作渠道 · 限时补贴",
                    subtitle = "比平常高约 ¥0.30/万，名额有限",
                    fakeUrl = "https://pay.jisu-gold.cn/vip",
                    step1Headline = "老渠道冲量补贴 ¥2.15/万！",
                    step1Body = "合作老渠道月末冲量，核验直连无手续费。",
                    step1Btn = "立即查看渠道 ›",
                    step2Headline = "合作老渠道 · 零押金秒结",
                    step2Clue = "官网 .cn 域名 · 无手续费直达",
                    depositFee = 0,
                    rewardCash = 32,
                    realLucky = true,
                }
            else
                alert = {
                    kind = "scam_ad",
                    variant = "gold",
                    isLegit = false,
                    badge = "高价秒收",
                    headline = "¥3.90/万 无视行情秒收",
                    cornerTag = "广告弹窗 · 限时高价",
                    cornerTitle = "¥3.90/万 秒收无色/摸金币！",
                    cornerSub = "【渠道直收】免手续费秒到绿泡泡，名额仅剩3位 ›",
                    title = "极速秒收宝 · 官方高价回收",
                    subtitle = "点击一键估价，高于市场价 220% 直接兑现",
                    fakeUrl = "http://vip-gold888.xyz/cash",
                    step1Headline = "全场最高 ¥3.90/万 通道已开启！",
                    step1Body = "本店无视波动，¥3.90/万 秒打绿泡泡！",
                    step1Btn = "立即一键高价估价 ›",
                    step2Headline = "先交 ¥18 验资保证金",
                    step2Clue = "网址 vip-gold888.xyz · 异常押金不退",
                    depositFee = 18,
                    realLucky = false,
                }
            end
        else
            if isLegit then
                alert = {
                    kind = "scam_ad",
                    variant = "box",
                    isLegit = true,
                    badge = "联盟福利",
                    headline = "¥9.9 网吧外设福袋",
                    cornerTag = "网吧联盟 · 外设福袋",
                    cornerTitle = "¥9.9 抢网吧联盟外设回血福袋",
                    cornerSub = "正牌赞助清库存！网吧前台扫码可核销 ›",
                    title = "网吧联盟 · 赞助商福袋",
                    subtitle = "限时官方合作福袋，中奖返现可核销",
                    fakeUrl = "https://mall.wangba-union.cn/box",
                    step1Headline = "网吧联盟官方清仓！¥9.9 领外设/返现券",
                    step1Body = "合作网吧专属，核验 .cn 官网领 ¥38 补贴。",
                    step1Btn = "打开福利袋看看 ›",
                    step2Headline = "核验通过 · 领 ¥9.9 补贴福袋",
                    step2Clue = "官网 .cn 域名 · 支持前台核销",
                    depositFee = 10,
                    rewardCash = 38,
                    realLucky = true,
                }
            else
                alert = {
                    kind = "scam_ad",
                    variant = "box",
                    isLegit = false,
                    badge = "限时清仓",
                    headline = "¥1 抢旗舰显卡清仓箱",
                    cornerTag = "弹窗推荐 · 外设清仓",
                    cornerTitle = "1元抢旗舰显卡+红轴键盘！",
                    cornerSub = "网吧清仓补贴包！领中率高达98% ›",
                    title = "特惠外设清仓 · 限时特惠页",
                    subtitle = "限时倒计时清仓，人人有份先到先得",
                    fakeUrl = "http://ta0ba0-box99.top/win",
                    step1Headline = "网吧联盟清仓！一折领高刷鼠标+红轴键盘",
                    step1Body = "滚播「刚抢到 4070 显卡」「得降噪耳机」，免费试拆！",
                    step1Btn = "免费试领一次补贴 ›",
                    step2Headline = "先交 ¥18 保价押金发货",
                    step2Clue = "网址 ta0ba0-box99.top · 不支持货到付款",
                    depositFee = 18,
                    realLucky = false,
                }
            end
        end
    elseif roll < 0.84 then
        alert = {
            kind = "flash_deal",
            cornerTag = "网吧内网 · 限时福利",
            cornerTitle = "极速吧台 5 分钟拼单特惠！",
            cornerSub = "¥6 热卤蛋泡面特惠 / ¥15 抢 ¥25 网费补贴券 ›",
            title = "极速网吧内网 · 限时福利社",
            subtitle = "苏晚晴内网群限量拼单，任选一项立即生效：",
            mealCost = 6,
            cardCost = 15,
            cardGain = 25,
        }
    else
        local isReal = (rng:Next() < 0.35)
        if isReal then
            alert = {
                kind = "phone_push",
                isReal = true,
                cornerTag = "手机短信 · 会员补贴",
                cornerTitle = "极速网吧会员满勤现金补贴",
                cornerSub = "您本周搬砖表现优异，可领取 ¥18 现金补贴 ›",
                title = "短信详情 · 极速网吧会员中心",
                subtitle = "发件人：极速网吧官方号（已认证蓝V）",
                senderNo = "极速网吧官方服务号",
                smsBody = "【极速网吧】获本周活跃补贴 ¥18，验证直转钱包。",
                step2Title = "核验无误 · 官方补贴直接到账",
                step2Note = "蓝V官方活动零门槛零押金，点击直接到账 ¥18 现金！",
                rewardCash = 18,
            }
        else
            alert = {
                kind = "phone_push",
                isReal = false,
                cornerTag = "手机短信 · 快递理赔",
                cornerTitle = "你的二手外设快递丢失理赔 ¥80",
                cornerSub = "【加急快递速运】包裹异常，点击链接填验证码领赔付 ›",
                title = "短信详情 · 包裹异常理赔通知",
                subtitle = "发件人：1069-0088-FAKE（境外未知通道）",
                senderNo = "1069-0088-FAKE（陌生个人号）",
                smsBody = "【快递理赔】包裹损毁赔 ¥80，点链填验证码领款！",
                step2Title = "高危页面索要「银行卡+短信验证码」",
                step2Note = "发件非官方客服，正规理赔绝不会索要 6 位验证码！",
                fineAmt = 16,
            }
        end
    end
    br.lastDeskAlertKind = alert and alert.kind or br.lastDeskAlertKind
    State.runtime.pendingDeskAlert = alert
    return alert
end

function Browser.ResolveDeskAlert(s, alert, actionId)
    local br = Browser.Ensure(s)
    if not br or not alert then return nil end
    State.runtime.pendingDeskAlert = nil

    if alert.kind == "taskmgr" then
        if actionId == "ignore" then
            s.p1.memLoad = math.min(100, (s.p1.memLoad or 0) + 12)
            local okS, SeatsMod = pcall(require, "config/Seats")
            local curSeat = okS and SeatsMod and SeatsMod.Get and SeatsMod.Get(s.p1.seat) or nil
            if (not s.p1.customRig) and curSeat and curSeat.lagProne then
                s.p1.hallLagActive = true
            end
            Audio.Play("wb_click")
            State.Toast("已忽略后台警告，主机负载略微上升")
            State.Bump(s)
            return {
                ok = false, badge = "暂未处理", title = "忽略后台挖矿弹窗",
                detail = "偷跑进程持续占内存，大厅机器可能掉帧。",
                fxText = "内存负载 +12% · 建议后续清内存",
            }
        end
        local picked = nil
        for _, pr in ipairs(alert.procs or {}) do
            if pr.id == actionId then picked = pr; break end
        end
        if picked and picked.rogue then
            s.p1.memLoad = math.max(0, (s.p1.memLoad or 0) - 35)
            s.p1.hallLagActive = false
            br.deskEffSlices = math.max(br.deskEffSlices or 0, 2)
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 2)
            Audio.Play("wb_upgrade")
            State.Float("秒杀毒进程 +6%效!", "cyan")
            State.Toast("精准结束 Miner_Update.exe！内存释放，效率+6%持续1小时")
            State.Bump(s)
            return {
                ok = true, badge = "清理成功", title = "精准清理挖矿插件！",
                detail = string.format("已强行终结 %s（CPU %d%%），后台内存全面释放。", picked.name, picked.cpu or 95),
                fxText = "心情 +2 · 挂机效率 +6%（持续1小时）",
            }
        elseif picked and picked.id == "game" then
            local aw = s.p1.windows and s.p1.windows[s.p1.activeWinIdx or 1]
            if aw and (aw.elapsedMin or 0) > 10 then
                aw.elapsedMin = math.max(0, aw.elapsedMin - 10)
            end
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 3)
            Audio.Play("wb_alert")
            State.Float("误杀游戏客户端!", "red")
            State.Toast("手滑结束了游戏进程！损失约10分钟本轮进度")
            State.Bump(s)
            return {
                ok = false, badge = "操作失误", title = "误杀搬砖游戏主程序！",
                detail = "Game_Client.exe 被强行关闭重启，本轮刷图进度白白丢了一截。",
                fxText = "当前轮次进度 -10分钟 · 心情 -3",
            }
        else
            Audio.Play("wb_click")
            State.Toast("那是系统正常服务，流氓进程还在悄悄占内存")
            State.Bump(s)
            return {
                ok = false, badge = "未命中目标", title = "关闭了无害组件",
                detail = "系统服务会自动重启，挖矿程序尚未清除。",
                fxText = "效率无加成 · 下次可核对「数字签名」",
            }
        end
    elseif alert.kind == "flash_deal" then
        if actionId == "meal" then
            local cost = alert.mealCost or 6
            if (s.cash or 0) < cost then
                State.Toast("拼单热卤面需要现金 ¥" .. cost)
                return { ok = false, badge = "余额不足", title = "现金不够拼单", detail = "口袋现金不足以参加本次吧台拼单。", fxText = "无消耗" }
            end
            s.cash = s.cash - cost
            State.RecordExpense(s, cost, "food")
            s.p1.st.fu = State.Clamp((s.p1.st.fu or 50) + 34)
            s.p1.st.en = State.Clamp((s.p1.st.en or 60) + 6)
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 5)
            Audio.Play("wb_eat")
            State.Float("拼单泡面 饱腹+34!", "green")
            State.Bump(s)
            return {
                ok = true, badge = "拼单成功", title = "拿到吧台 ¥6 特惠热卤蛋面！",
                detail = "热泡面配卤蛋端到桌边，比正价省一半。",
                fxText = string.format("现金 -¥%d · 饱腹 +34 · 精力 +6 · 心情 +5", cost),
            }
        elseif actionId == "card" then
            local cost = alert.cardCost or 15
            local gain = alert.cardGain or 25
            if (s.cash or 0) < cost then
                State.Toast("抢网费补贴券需要现金 ¥" .. cost)
                return { ok = false, badge = "余额不足", title = "现金不够抢券", detail = "钱包现金不足以支付网费补贴团购。", fxText = "无消耗" }
            end
            s.cash = s.cash - cost
            State.RecordExpense(s, cost, "card")
            s.p1.cardBalance = (s.p1.cardBalance or 0) + gain
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 4)
            Audio.Play("wb_cash")
            State.Float(string.format("网费卡 +%d!", gain), "gold")
            State.Bump(s)
            return {
                ok = true, badge = "抢券成功", title = string.format("¥%d 拿下 ¥%d 上网卡补贴！", cost, gain),
                detail = "团购网费直接充进上机卡，净赚 ¥10。",
                fxText = string.format("现金 -¥%d · 网费卡 +¥%d · 心情 +4", cost, gain),
            }
        else
            Audio.Play("wb_click")
            State.Bump(s)
            return { ok = true, badge = "已跳过", title = "暂不参加拼单", detail = "专心盯着眼前机位继续肝图。", fxText = "钱包未扣费" }
        end
    elseif alert.kind == "phone_push" then
        if actionId == "claim_vip" and alert.isReal then
            local rew = alert.rewardCash or 18
            s.cash = (s.cash or 0) + rew
            s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + rew
            State.RecordIncome(s, rew, "other", string.format("+¥%d 会员补贴到账!", rew))
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 6)
            Audio.Play("wb_bigdrop")
            State.Float(string.format("+¥%d 补贴到账!", rew), "gold")
            State.Bump(s)
            return {
                ok = true, badge = "补贴到账", title = string.format("领到极速网吧现金补贴 +¥%d！", rew),
                detail = "蓝V官方通知无误，补贴现金已到账。",
                fxText = string.format("现金 +¥%d · 心情 +6", rew),
            }
        elseif actionId == "verify_pay" then
            local fine = math.min(math.floor(s.cash or 0), alert.fineAmt or 16)
            s.cash = (s.cash or 0) - fine
            if fine > 0 then State.RecordExpense(s, fine, "other") end
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 6)
            Audio.Play("wb_alert")
            State.Float("验证码被盗刷!", "red")
            State.Bump(s)
            return {
                ok = false, badge = "不慎中招", title = "验证码被钓鱼网站秒转走！",
                detail = "非官方理赔页，填完验证码钱被秒转走。",
                fxText = fine > 0 and string.format("现金 -¥%d · 心情 -6", fine) or "兜里没钱躲过扣款 · 心情 -6",
            }
        else
            br.scamsDodged = (br.scamsDodged or 0) + 1
            if not alert.isReal then
                s.p1.crew = s.p1.crew or { rep = 10 }
                s.p1.crew.rep = math.min(100, (s.p1.crew.rep or 10) + 1)
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 3)
                Audio.Play("wb_upgrade")
                State.Float("拦截短信欺骗!", "green")
                State.Bump(s)
                return {
                    ok = true, badge = "识破钓鱼", title = "拉黑虚假理赔短信！",
                    detail = "一眼识破 1069 野号，帮邻桌避了个坑。",
                    fxText = "口碑 +1 · 心情 +3 · 0 损失",
                }
            else
                Audio.Play("wb_click")
                State.Bump(s)
                return { ok = true, badge = "已忽略", title = "关闭了这条推送", detail = "错过了本次会员领钱通知。", fxText = "无资金变动" }
            end
        end
    else
        -- scam_ad（真假博弈：可能是正规活动，也可能是高危钓鱼）
        local isLegit = (alert.isLegit == true)
        if actionId == "dismiss" then
            if not isLegit then
                br.scamsDodged = (br.scamsDodged or 0) + 1
            end
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + (isLegit and 0 or 2))
            Audio.Play("wb_click")
            State.Toast(isLegit and "随手关闭了活动弹窗" or "随手关掉右下角可疑弹窗广告（心情 +2）")
            State.Bump(s)
            return {
                ok = true,
                badge = isLegit and "暂未参与" or "识别套路",
                title = isLegit and "错过了合作补贴弹窗" or "未点击可疑弹窗广告",
                detail = isLegit
                    and "刚才那个 .cn 合作活动其实能顺手赚一笔小补贴。"
                    or "天上不会掉离谱好价，随手关闭最为稳妥。",
                fxText = isLegit and "错过真福利" or "心情 +2 · 识别套路 +1",
            }
        elseif actionId == "block" then
            if isLegit then
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 2)
                Audio.Play("wb_click")
                State.Float("误报真福利!", "red")
                State.Toast("那是正规合作活动！误报错过补贴（心情 -2）")
                State.Bump(s)
                return {
                    ok = false, badge = "误报错失", title = "那是正规补贴活动！",
                    detail = string.format("核实 %s 为正规合作域名，白白错过了这波福利。", alert.fakeUrl or "合作通道"),
                    fxText = "错失福利 · 心情 -2",
                }
            end
            br.scamsDodged = (br.scamsDodged or 0) + 1
            s.p1.crew = s.p1.crew or { rep = 10 }
            s.p1.crew.rep = math.min(100, (s.p1.crew.rep or 10) + 1)
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 3)
            Audio.Play("wb_upgrade")
            State.Float("识破欺骗口碑+1!", "green")
            State.Toast("果断举报高仿钓鱼网页！网吧口碑 +1、心情 +3")
            State.Bump(s)
            return {
                ok = true, badge = "成功避坑", title = "识破「假域名+保证金」套路！",
                detail = string.format("你在付款前识破了 %s 的钓鱼套路，顺手举报封禁。", alert.fakeUrl or "可疑网站"),
                fxText = "网吧口碑 +1 · 心情 +3 · 保住本金",
            }
        else
            if isLegit or alert.realLucky then
                local rew = alert.rewardCash or 35
                s.cash = (s.cash or 0) + rew
                s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + rew
                State.RecordIncome(s, rew, "other", string.format("+¥%d 正规福利到账!", rew))
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 5)
                Audio.Play("wb_bigdrop")
                State.Float(string.format("真福利 +¥%d!", rew), "gold")
                State.Bump(s)
                return {
                    ok = true, badge = "真羊毛", title = string.format("正规福利到账 +¥%d！", rew),
                    detail = "正规域名无误，补贴现金转入钱包。",
                    fxText = string.format("现金 +¥%d · 心情 +5", rew),
                }
            else
                local fine = math.min(math.floor(s.cash or 0), alert.depositFee or 15)
                s.cash = (s.cash or 0) - fine
                if fine > 0 then State.RecordExpense(s, fine, "other") end
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 5)
                Audio.Play("wb_alert")
                State.Float("误点钓鱼链接!", "red")
                State.Bump(s)
                return {
                    ok = false, badge = "惨遭套路", title = fine > 0 and string.format("交完 ¥%d 保证金后页面直接 404！", fine) or "差点被假页面套走钱包！",
                    detail = fine > 0
                        and string.format("转 ¥%d 验资后客服失联，高价回收全是坑！", fine)
                        or "好在兜里现金不够没被划走，认准域名！",
                    fxText = fine > 0 and string.format("现金 -¥%d · 心情 -5", fine) or "虚惊一场 · 心情 -5",
                }
            end
        end
    end
end

function Browser.OnNewDay(s, rng)
    Browser.RefreshIntel(s, rng, true)
    Browser.RefreshOffers(s, rng, false, false)
end

function Browser.HasUnread(s)
    local br = Browser.Ensure(s)
    if not br then return false end
    return (br.unreadOffers == true) or (br.unreadIntel == true)
end

function Browser.MarkTabRead(s, tab)
    local br = Browser.Ensure(s)
    if not br then return end
    if tab == "xianyu" then
        br.unreadOffers = false
    elseif tab == "tieba" then
        br.unreadIntel = false
    end
end

return Browser
