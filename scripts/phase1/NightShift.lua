-- ============================================================================
-- NightShift: 极速网吧「顶夜班网管」奇葩随机事件 + 网管小小权力感玩法
--   * 唯一入口：前台（苏晚晴）第4栏「晚晴/顶班」
--   * 时段：21:00 - 03:00（第2天起，需小刘/老王好感≥15 或 苏晚晴好感≥25，精力≥28）
--   * 流程：3轮凌晨奇葩随机事件（3种网管特权路线：铁腕判官 / 人情通融 / 整活吃瓜）
--           -> 推进5小时（自动免包夜）-> 网管专属称号 + 底薪绩效小费 + 吧台副机产币 + 正向回心情
-- ============================================================================
local State = require("core/State")
local Skills = require("phase1/Skills")
local Market = require("phase1/Market")
local Needs = require("phase1/Needs")
local Audio = require("core/AudioService")

local NightShift = {}

NightShift.DURATION_MIN = 300 -- 顶班 5 小时
NightShift.MIN_EN = 28
NightShift.MIN_DAY = 3
NightShift.MIN_TRUST_SQ = 35
NightShift.MIN_TRUST_WANG = 35

NightShift.EVENTS = {
    {
        id = "couple_fight",
        title = "18号座小情侣连麦吵架砸鼠标",
        portrait = "portraits/patron_03.png",
        desc = "男方打团甩锅女生哭喊分手，隔壁包厢都探头看热闹！",
        choices = {
            {
                label = "后台一键限速300KB逼休战",
                powerTag = "后台限速", style = "iron", kind = "repair",
                baseProb = 0.72, scoreOk = 38, scoreFail = 12, tipOk = 0, tipFail = 0,
                moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "双双突然460卡掉线，吵都不吵了忙着重启！威望拉满。",
                msgFail = "女生切手机热点继续骂，好在把网吧鼠标保住了。",
            },
            {
                label = "递免费冰水送半h和好券",
                powerTag = "免单劝和", style = "favor", kind = "calm",
                baseProb = 0.74, scoreOk = 34, scoreFail = 12, tipOk = 14, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 0, enCost = 2,
                msgOk = "俩人下台阶秒和好！男生红着脸转来 ¥14 谢礼。",
                msgFail = "俩人谢过可乐后换地方继续拌嘴，音量倒小了。",
            },
            {
                label = "开小号进局帮女生抢人头",
                powerTag = "暗中整活", style = "chill", kind = "boost",
                baseProb = 0.68, scoreOk = 32, scoreFail = 10, tipOk = 10, tipFail = 0,
                moOk = 6, moFail = 2, coinBonus = 3.0, fameOk = 0, enCost = 2,
                msgOk = "乱杀带赢后吵架秒变双排秀恩爱！顺手刷 +3.0万币。",
                msgFail = "差点被认出网管代打，笑完赶紧切回监控屏。",
            },
        },
    },
    {
        id = "script_cheater",
        title = "B区红眼哥疑开脚本当场被举报",
        portrait = "portraits/patron_18.png",
        desc = "半排老哥围着B06喊开了透视脚本，对方拍桌喊冤不认！",
        choices = {
            {
                label = "管理员权限远程截屏锁机",
                powerTag = "一键锁机", style = "iron", kind = "audit",
                baseProb = 0.72, scoreOk = 40, scoreFail = 10, tipOk = 8, tipFail = 0,
                moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "抓包插件铁证踢下机清场！全场鼓掌塞来红牛 ¥8。",
                msgFail = "只是高配宏鼠标虚惊一场，严厉警告了别扰邻座。",
            },
            {
                label = "调回放查证·安抚邻桌免半h",
                powerTag = "公正调解", style = "favor", kind = "calm",
                baseProb = 0.74, scoreOk = 35, scoreFail = 12, tipOk = 12, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "公平查清还清白！大佬反手打赏 ¥12 夸你专业。",
                msgFail = "围观老哥散了大半，虽耗精力但保住网吧口碑。",
            },
            {
                label = "偷偷给这排限个300延迟观摩",
                powerTag = "整蛊测挂", style = "chill", kind = "repair",
                baseProb = 0.70, scoreOk = 32, scoreFail = 10, tipOk = 0, tipFail = 0,
                moOk = 6, moFail = 2, coinBonus = 3.2, fameOk = 0, enCost = 1,
                msgOk = "卡了之后还在自动走位！实锤异常脚本秒踢太解压+3.2万。",
                msgFail = "结果人家真是纯手速怪，笑完赶紧恢复原网速。",
            },
        },
    },
    {
        id = "barefoot_sleep",
        title = "通宵大哥脱鞋霸占两台连座呼噜震天",
        portrait = "portraits/patron_07.png",
        desc = "老哥横躺两条椅呼噜震天，邻桌直戴口罩！",
        choices = {
            {
                label = "亮网管牌强行叫醒规整坐姿",
                powerTag = "立规清座", style = "iron", kind = "audit",
                baseProb = 0.74, scoreOk = 36, scoreFail = 12, tipOk = 0, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "拍醒递上鞋子稳稳挪到角落单座，全场空气骤清！",
                msgFail = "老哥迷迷糊糊只挪了半边身子，好在呼噜小了点。",
            },
            {
                label = "递热湿巾劝挪空闲单间沙发",
                powerTag = "贴心引座", style = "favor", kind = "calm",
                baseProb = 0.76, scoreOk = 34, scoreFail = 12, tipOk = 12, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 0, enCost = 2,
                msgOk = "老哥清醒后连夸会办事！醒来补买水顺转 ¥12。",
                msgFail = "费了半天口舌才扶过去，少了个占座投诉算稳住。",
            },
            {
                label = "挂起免打扰牌顺手清他占的废机",
                powerTag = "借机回血", style = "chill", kind = "repair",
                baseProb = 0.70, scoreOk = 32, scoreFail = 12, tipOk = 0, tipFail = 0,
                moOk = 5, moFail = 2, coinBonus = 3.5, fameOk = 0, enCost = 1,
                msgOk = "关掉空耗机器散热还蹭空调摸会儿鱼，副机多产+3.5万！",
                msgFail = "刚关机老哥翻身醒了点烟，赶忙递个打火机糊弄过去。",
            },
        },
    },
    {
        id = "smelly_takeout",
        title = "凌晨两点双倍加臭螺蛳粉端进包厢",
        portrait = "portraits/patron_04.png",
        desc = "一掀盖全层飘酸笋味，整排玩家都在哀嚎！",
        choices = {
            {
                label = "执行网吧禁令·请到通风窗吃",
                powerTag = "风纪铁律", style = "iron", kind = "audit",
                baseProb = 0.72, scoreOk = 36, scoreFail = 10, tipOk = 0, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "当机立断护住全区空气，周围五排玩家齐竖大拇指！",
                msgFail = "那哥们蹲门口两口嗦完才回来，味散得略慢。",
            },
            {
                label = "帮开强力排风+送袋装除味喷雾",
                powerTag = "特权开风", style = "favor", kind = "calm",
                baseProb = 0.74, scoreOk = 34, scoreFail = 12, tipOk = 15, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 0, enCost = 2,
                msgOk = "包厢富哥感动坏了！不仅散了味还赏你 ¥15 小费。",
                msgFail = "风开大了点吹翻人家一次性筷子，好在味总算排出去。",
            },
            {
                label = "拿管理员卡蹭两根酸笋加菜",
                powerTag = "夜班整活", style = "chill", kind = "boost",
                baseProb = 0.68, scoreOk = 32, scoreFail = 12, tipOk = 8, tipFail = 0,
                moOk = 6, moFail = 2, coinBonus = 2.8, fameOk = 0, enCost = 1,
                msgOk = "那哥们笑喷直接分你半份炸蛋，美滋滋顺带产币+2.8万！",
                msgFail = "汤汁溅了点键盘边，急忙用纸巾擦亮当没事发生。",
            },
        },
    },
    {
        id = "minor_id",
        title = "精神小伙借哥哥旧身份证混开包夜",
        portrait = "portraits/patron_06.png",
        desc = "俩少年拿旧身份证挤眉弄眼求通融开包夜。",
        choices = {
            {
                label = "严核人脸核销系统当场劝退",
                powerTag = "火眼拒卡", style = "iron", kind = "audit",
                baseProb = 0.74, scoreOk = 40, scoreFail = 10, tipOk = 0, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "零容忍防住稽查隐患！老王查监控看见肯定狠夸。",
                msgFail = "俩小孩门口磨叽了会才走，好在没开卡成功。",
            },
            {
                label = "好言相劝送两包辣条打发回家",
                powerTag = "温和劝离", style = "favor", kind = "calm",
                baseProb = 0.76, scoreOk = 34, scoreFail = 12, tipOk = 0, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "既没得罪附近街坊半大孩子，又稳守了未成年红线！",
                msgFail = "多花五分钟讲大道理，总算顺顺当当送出了门。",
            },
            {
                label = "亮后台警报语音吓跑顺带巡检",
                powerTag = "后台震慑", style = "chill", kind = "repair",
                baseProb = 0.72, scoreOk = 32, scoreFail = 10, tipOk = 0, tipFail = 0,
                moOk = 5, moFail = 2, coinBonus = 2.6, fameOk = 0, enCost = 1,
                msgOk = "播个系统稽查提示音秒吓跑俩皮孩，真爽！副机+2.6万。",
                msgFail = "音量调高了一点把前排老哥吓一激灵，赶紧关小。",
            },
        },
    },
    {
        id = "drunk_rage",
        title = "醉酒老哥五连跪高举机械键盘欲砸",
        portrait = "portraits/patron_13.png",
        desc = "醉汉连跪五把起身举起键盘，屏幕光乱晃！",
        choices = {
            {
                label = "秒锁定他机位亮出赔价单威慑",
                powerTag = "锁屏立威", style = "iron", kind = "audit",
                baseProb = 0.70, scoreOk = 38, scoreFail = 10, tipOk = 10, tipFail = 0,
                moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 3,
                msgOk = "黑屏弹出「原厂轴赔¥380」瞬间醒酒！赔礼转来 ¥10。",
                msgFail = "键盘拍歪了俩键帽，幸亏锁机及时保住主机。",
            },
            {
                label = "递热茶切VIP静区备用机压惊",
                powerTag = "特权安抚", style = "favor", kind = "calm",
                baseProb = 0.74, scoreOk = 35, scoreFail = 12, tipOk = 16, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 0, enCost = 2,
                msgOk = "网管亲手升舱就是牌面！老哥消火爽快转账 ¥16。",
                msgFail = "扶去备用座花了点力气，好在没砸坏任何东西。",
            },
            {
                label = "顺手接过鼠标帮打赢这波团",
                powerTag = "网管代打", style = "chill", kind = "boost",
                baseProb = 0.68, scoreOk = 36, scoreFail = 10, tipOk = 22, tipFail = 5,
                moOk = 6, moFail = 2, coinBonus = 2.5, fameOk = 1, enCost = 3,
                msgOk = "扫地僧网管极限五杀翻盘！醉哥当场磕头转 ¥22！",
                msgFail = "队友实在带不动，但气撒到游戏机制上反而塞你 ¥5。",
            },
        },
    },
    {
        id = "sneak_usb",
        title = "角落黑影鬼祟插未知U盘疑跑脚本",
        portrait = "portraits/patron_19.png",
        desc = "监控闪红警！角落35号机端口异常猛涨，疑似装恶意插件！",
        choices = {
            {
                label = "后台直接断电踢机·拉黑入档案",
                powerTag = "断电查杀", style = "iron", kind = "repair",
                baseProb = 0.74, scoreOk = 40, scoreFail = 10, tipOk = 0, tipFail = 0,
                moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "一秒掐断保护全网吧IP不被封！网吧安全卫士非你莫属。",
                msgFail = "对方拔了U盘就溜，好在没给主板留后门插件。",
            },
            {
                label = "过去拍肩私下警告拔掉留面子",
                powerTag = "暗警告饶", style = "favor", kind = "calm",
                baseProb = 0.72, scoreOk = 34, scoreFail = 12, tipOk = 10, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 0, enCost = 2,
                msgOk = "对方服软赶紧拔盘走人，走前老实买了瓶水转 ¥10。",
                msgFail = "嘴硬说只是存电影，盯到他下机才彻底放心。",
            },
            {
                label = "悄悄封他端口顺带给主区提速",
                powerTag = "限速反制", style = "chill", kind = "repair",
                baseProb = 0.70, scoreOk = 34, scoreFail = 12, tipOk = 0, tipFail = 0,
                moOk = 5, moFail = 2, coinBonus = 3.6, fameOk = 0, enCost = 2,
                msgOk = "把带宽全抽回来给吧台副机挂金！狂飙 +3.6万币。",
                msgFail = "重启交换机耽误十来分钟，好在端口彻底干净了。",
            },
        },
    },
    {
        id = "streamer_noise",
        title = "凌晨户外主播支补光灯鬼哭狼嚎",
        portrait = "portraits/patron_02.png",
        desc = "电竞B07小伙直播嚎叫，隔壁投诉三次了！",
        choices = {
            {
                label = "后台直接静音他的麦并亮黄牌",
                powerTag = "强行闭麦", style = "iron", kind = "audit",
                baseProb = 0.74, scoreOk = 38, scoreFail = 10, tipOk = 0, tipFail = 0,
                moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "麦一掐直播间弹幕刷满「网管干得好」，瞬间清净！",
                msgFail = "他切了耳机自带麦音量降半档，勉强过得去。",
            },
            {
                label = "特批免差价挪进隔音空闲包厢",
                powerTag = "免费升舱", style = "favor", kind = "calm",
                baseProb = 0.74, scoreOk = 35, scoreFail = 12, tipOk = 14, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "主播感动直呼「极速网吧格局大」并扫给你 ¥14！",
                msgFail = "帮他搬三脚架忙活一身汗，好在投诉立刻归零。",
            },
            {
                label = "戴墨镜入镜念一句极速网吧口播",
                powerTag = "蹭播整活", style = "chill", kind = "boost",
                baseProb = 0.70, scoreOk = 34, scoreFail = 12, tipOk = 10, tipFail = 0,
                moOk = 6, moFail = 2, coinBonus = 2.8, fameOk = 1, enCost = 2,
                msgOk = "直播间粉丝狂刷666打赏给你 ¥10！名气还蹭了一波。",
                msgFail = "口播念瓢嘴卡壳引来弹幕嘲笑，自己也笑得停不下来。",
            },
        },
    },
    {
        id = "dine_dash",
        title = "散客啃完三根烤肠挂账想溜门",
        portrait = "portraits/patron_12.png",
        desc = "A19小伙拎起包就往门口走，吧台显示还欠 ¥28 泡面水吧账！",
        choices = {
            {
                label = "一键反锁智能门禁当场亮小票",
                powerTag = "反锁门禁", style = "iron", kind = "audit",
                baseProb = 0.74, scoreOk = 38, scoreFail = 10, tipOk = 10, tipFail = 0,
                moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "门禁咔哒一锁秒社死！老实扫码补清还多转 ¥10。",
                msgFail = "反应慢半步追到电梯口拦回本金，少赚点小费。",
            },
            {
                label = "私发微信给个台阶体面结账",
                powerTag = "给足面子", style = "favor", kind = "calm",
                baseProb = 0.75, scoreOk = 34, scoreFail = 12, tipOk = 8, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 0, enCost = 2,
                msgOk = "真只是喝多了忘扫！人家不好意思顺发 ¥8 红包。",
                msgFail = "磨蹭到第二天早上才补齐，好在没亏吧台一分账。",
            },
            {
                label = "全吧台大喇叭清唱欢迎下次结账",
                powerTag = "广播公开处刑", style = "chill", kind = "boost",
                baseProb = 0.70, scoreOk = 34, scoreFail = 12, tipOk = 6, tipFail = 0,
                moOk = 6, moFail = 2, coinBonus = 2.4, fameOk = 0, enCost = 1,
                msgOk = "大喇叭一响全场哄笑，那哥们红着耳朵光速扫账多塞 ¥6！",
                msgFail = "他装没听见小跑出去了，全场倒是被你逗乐半小时。",
            },
        },
    },
    {
        id = "power_trip",
        title = "偷接电暖器导致南区总闸险跳电",
        portrait = "portraits/npc_laowang.png",
        desc = "偷插大功率电暖器，配电箱吱响电压狂掉！",
        choices = {
            {
                label = "查表挨个拔违禁电器·稳住主闸",
                powerTag = "没收电暖", style = "iron", kind = "repair",
                baseProb = 0.72, scoreOk = 40, scoreFail = 10, tipOk = 0, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 3,
                msgOk = "赶在跳闸前10秒拔掉隐患，保住一排包宿单老王狂赞！",
                msgFail = "闪灭了两台机器灯，连忙重启切备路安抚下来。",
            },
            {
                label = "切双路备电+顺手送全区加时15分",
                powerTag = "批加时券", style = "favor", kind = "calm",
                baseProb = 0.74, scoreOk = 35, scoreFail = 12, tipOk = 12, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "拿网管权限发15分券稳住所有人，大厅富哥顺转 ¥12！",
                msgFail = "发券手慢被催了两句，总算安稳保住了电压。",
            },
            {
                label = "顺着电压空档独享最稳线路打金",
                powerTag = "独享专线", style = "chill", kind = "repair",
                baseProb = 0.70, scoreOk = 32, scoreFail = 12, tipOk = 0, tipFail = 0,
                moOk = 5, moFail = 2, coinBonus = 4.0, fameOk = 0, enCost = 2,
                msgOk = "把吧台副机稳压先保住，趁夜深丝滑产出 +4.0万币！",
                msgFail = "多看了两眼电表有点犯困，副机稳稳跑着没出事。",
            },
        },
    },
    {
        id = "booth_boss_flex",
        title = "VIP02富哥点十份夜宵催当场护驾",
        portrait = "portraits/npc_haoge.png",
        desc = "富哥点十份夜宵催急送，求顺手护驾防掉血！",
        choices = {
            {
                label = "拿特权插单速热·严格核对VIP待遇",
                powerTag = "VIP特批", style = "iron", kind = "audit",
                baseProb = 0.72, scoreOk = 36, scoreFail = 12, tipOk = 18, tipFail = 0,
                moOk = 4, moFail = 1, coinBonus = 0, fameOk = 0, enCost = 2,
                msgOk = "办得滴水不漏排面拉满，富哥随手赏你 ¥18！",
                msgFail = "厨房加热慢了两分钟，富哥倒也没太计较。",
            },
            {
                label = "热汤稳送兼顾双开保他满血过关",
                powerTag = "神手兼顾", style = "favor", kind = "repair",
                baseProb = 0.70, scoreOk = 38, scoreFail = 10, tipOk = 26, tipFail = 6,
                moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 3,
                msgOk = "手端泡面脚踢鼠标保他出金，富哥豪气甩出 ¥26！",
                msgFail = "差点撒两滴汤，好在角色没掉装拿了 ¥6 跑腿费。",
            },
            {
                label = "顺口跟他吹两句版本顺便蹭瓶饮料",
                powerTag = "包厢摸鱼", style = "chill", kind = "calm",
                baseProb = 0.74, scoreOk = 34, scoreFail = 12, tipOk = 15, tipFail = 0,
                moOk = 6, moFail = 2, coinBonus = 3.0, fameOk = 0, enCost = 1,
                msgOk = "陪聊开心获 ¥15 红包加一罐冰阔落，回吧台顺赚 +3.0万！",
                msgFail = "富哥突然开团喊麦，乖乖带上门出来继续摸鱼。",
            },
        },
    },
    {
        id = "midnight_chill",
        title = "凌晨四点全场安静只剩呼吸与键盘声",
        portrait = "portraits/npc_suwanqing.png",
        desc = "难得深夜没人闹事，整间网吧都是你的主场！",
        choices = {
            {
                label = "巡查全部机台清缓存立夜班模范",
                powerTag = "铁腕巡检", style = "iron", kind = "repair",
                baseProb = 0.76, scoreOk = 38, scoreFail = 12, tipOk = 0, tipFail = 0,
                moOk = 4, moFail = 2, coinBonus = 1.5, fameOk = 1, enCost = 2,
                msgOk = "全区优化完帧数暴涨，早班晚晴与老王双双竖大拇指！",
                msgFail = "清完一半机器突然卡顿重启，好在早班前恢复。",
            },
            {
                label = "给零散熬夜熟客送杯免费温红茶",
                powerTag = "夜场送暖", style = "favor", kind = "calm",
                baseProb = 0.78, scoreOk = 34, scoreFail = 14, tipOk = 10, tipFail = 0,
                moOk = 5, moFail = 2, coinBonus = 0, fameOk = 1, enCost = 1,
                msgOk = "熟客群里疯狂夸你是最好夜班网管！口碑与小费 ¥10 双收。",
                msgFail = "多倒了两杯水耗了点劲，全场氛围暖洋洋的。",
            },
            {
                label = "独占高配吧台机狂肝一轮免费副本",
                powerTag = "顶配摸鱼", style = "chill", kind = "boost",
                baseProb = 0.75, scoreOk = 32, scoreFail = 14, tipOk = 0, tipFail = 0,
                moOk = 7, moFail = 3, coinBonus = 4.5, fameOk = 0, enCost = 1,
                msgOk = "独占顶配专网狂刷，爽收 +4.5万币超解压！",
                msgFail = "差点刷困点头打盹，好在保底也捞了点零碎币。",
            },
        },
    },
    -- D2 扩充夜班池 (+20 共 32 剧本：含 3 条连续剧客户线 + 3 个章节限定剧本)
    {
        id = "serial_1a", title = "怪客连夜找丢了十年的U盘", portrait = "portraits/patron_19.png",
        desc = "戴鸭舌帽的男子翻遍垃圾桶找旧U盘，说是毕业代码。",
        choices = {
            { label = "帮调监控回放帮他找", powerTag = "调屏查踪", style = "favor", kind = "audit", baseProb = 0.76, scoreOk = 38, scoreFail = 14, tipOk = 15, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "在机箱缝摸出U盘！对方塞 ¥15 说下周还来。", msgFail = "监控死角没拍清，安慰几句记下电话。" },
            { label = "按规定登记遗失表再排查", powerTag = "依规登记", style = "iron", kind = "audit", baseProb = 0.78, scoreOk = 36, scoreFail = 12, tipOk = 8, tipFail = 0, moOk = 3, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "登记完就在失物柜翻出同款，办事稳妥。", msgFail = "暂没翻到，提醒他早班再核对。" },
            { label = "顺手借副机帮恢复误删区", powerTag = "技术整活", style = "chill", kind = "repair", baseProb = 0.72, scoreOk = 34, scoreFail = 12, tipOk = 12, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 2.0, fameOk = 0, enCost = 2, msgOk = "恢复出一半资料，顺道赚外快 +2.0万。", msgFail = "扇区太老没恢复成，学会一招命令。" },
        },
    },
    {
        id = "serial_1b", reqId = "serial_1a", title = "U盘怪客回访请吃夜宵加码", portrait = "portraits/patron_19.png",
        desc = "鸭舌帽哥真回来了！拎两盒炒粉点名找当时那位网管。",
        choices = {
            { label = "收下夜宵并留好VIP机位", powerTag = "熟客回馈", style = "favor", kind = "calm", baseProb = 0.82, scoreOk = 40, scoreFail = 15, tipOk = 22, tipFail = 5, moOk = 6, moFail = 2, coinBonus = 0, fameOk = 2, enCost = 1, msgOk = "人家现干程序员，直接充 ¥100 还打赏 ¥22！", msgFail = "聊两句旧事吃饱喝足，氛围暖融融。" },
            { label = "谢过夜宵按规矩刷卡开机", powerTag = "公私分明", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 38, scoreFail = 14, tipOk = 14, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 1, msgOk = "越守规矩越佩服你，留名片说以后换机找他！", msgFail = "规矩办完事继续回吧台盯屏。" },
            { label = "顺手切进同服双排带两局", powerTag = "夜半开黑", style = "chill", kind = "boost", baseProb = 0.74, scoreOk = 35, scoreFail = 12, tipOk = 10, tipFail = 0, moOk = 7, moFail = 2, coinBonus = 3.8, fameOk = 1, enCost = 2, msgOk = "边吃炒粉边带飞两局，赚 +3.8万摸金币！", msgFail = "差点撒酱在键盘上，手忙脚乱收尾。" },
        },
    },
    {
        id = "serial_2a", title = "追星女孩包夜抢演唱会门票", portrait = "portraits/patron_02.png",
        desc = "女生捧手机在吧台急得直跺脚，说馆里Wi-Fi慢要借网线机。",
        choices = {
            { label = "帮她切千兆专口稳住延迟", powerTag = "专线提速", style = "favor", kind = "repair", baseProb = 0.76, scoreOk = 38, scoreFail = 14, tipOk = 16, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "整点秒抢到内场票！她高兴塞来 ¥16 红包。", msgFail = "大麦卡白屏没抢到，递纸巾安慰下。" },
            { label = "按标准开临时包厢收费机位", powerTag = "按规开单", style = "iron", kind = "audit", baseProb = 0.78, scoreOk = 36, scoreFail = 12, tipOk = 10, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "稳妥办卡开机，包厢业绩多一笔。", msgFail = "她嫌包厢稍贵改用大厅机。" },
            { label = "教她清后台抢单小技巧摸鱼", powerTag = "传授秘籍", style = "chill", kind = "calm", baseProb = 0.72, scoreOk = 34, scoreFail = 12, tipOk = 8, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 2.4, fameOk = 1, enCost = 2, msgOk = "手速管够！顺便收了 2.4万零碎搬砖币。", msgFail = "系统崩了半分钟，好在没怪罪你。" },
        },
    },
    {
        id = "serial_2b", reqId = "serial_2a", title = "抢票女孩带闺蜜团来打卡", portrait = "portraits/patron_02.png",
        desc = "上次抢到票的妹子带了三个朋友来夜场连坐开黑！",
        choices = {
            { label = "安排连座电竞四黑赠果盘", powerTag = "连座接待", style = "favor", kind = "calm", baseProb = 0.80, scoreOk = 40, scoreFail = 16, tipOk = 20, tipFail = 4, moOk = 6, moFail = 2, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "四个人充卡包宿！小费 +¥20 口碑直涨。", msgFail = "调试耳麦耗了两分钟，照样玩得开心。" },
            { label = "统一核验四张身份证件入座", powerTag = "严格实名", style = "iron", kind = "audit", baseProb = 0.82, scoreOk = 38, scoreFail = 14, tipOk = 12, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 1, msgOk = "零差错验完身份证，整区秩序井然。", msgFail = "有位忘了带原件按规劝退一人。" },
            { label = "凑第五个坑位陪打一局娱乐", powerTag = "夜场五黑", style = "chill", kind = "boost", baseProb = 0.74, scoreOk = 36, scoreFail = 12, tipOk = 14, tipFail = 0, moOk = 7, moFail = 2, coinBonus = 3.5, fameOk = 1, enCost = 2, msgOk = "带妹五连胜！开心之余捞了 +3.5万。", msgFail = "对面是真车队，笑哈哈投了继续。" },
        },
    },
    {
        id = "serial_3a", title = "外卖小哥凌晨避雨借口热茶", portrait = "portraits/patron_06.png",
        desc = "大雨瓢泼，外卖哥浑身湿透进门问能不能蹭壶热水。",
        choices = {
            { label = "接满两大杯热水递干毛巾", powerTag = "暖心接待", style = "favor", kind = "calm", baseProb = 0.84, scoreOk = 38, scoreFail = 15, tipOk = 8, tipFail = 0, moOk = 7, moFail = 2, coinBonus = 0, fameOk = 2, enCost = 1, msgOk = "小哥千恩万谢，回头群里狂夸极速网吧。", msgFail = "倒水烫了下手指，心头却暖暖的。" },
            { label = "指吧台自助热水区顺便巡场", powerTag = "秩序指引", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 34, scoreFail = 12, tipOk = 0, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 1, msgOk = "指引到位不湿地板，保住干净大厅。", msgFail = "门垫踩湿了一点，擦干便好。" },
            { label = "聊起跑刀路线交换兼职情报", powerTag = "情报互换", style = "chill", kind = "boost", baseProb = 0.74, scoreOk = 34, scoreFail = 12, tipOk = 6, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 2.8, fameOk = 1, enCost = 2, msgOk = "原来他是跑刀大神！白捡攻略+2.8万。", msgFail = "人家急着送下波单，互留微信就走了。" },
        },
    },
    {
        id = "serial_3b", reqId = "serial_3a", title = "外卖哥雨天顺手帮忙拎夜宵", portrait = "portraits/patron_06.png",
        desc = "小哥跑夜单路过顺手给你捎了份热煎饼果子。",
        choices = {
            { label = "按原价扫码转钱添杯热饮", powerTag = "礼尚往来", style = "favor", kind = "calm", baseProb = 0.84, scoreOk = 40, scoreFail = 16, tipOk = 12, tipFail = 0, moOk = 7, moFail = 2, coinBonus = 0, fameOk = 2, enCost = 1, msgOk = "兄弟情义拉满！还带了两个同伴来包夜。", msgFail = "推让半天转过去了，吃得暖呼呼。" },
            { label = "帮免掉今晚两小时开机网费", powerTag = "网管权赠", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 36, scoreFail = 14, tipOk = 10, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 1, msgOk = "老王见了也赞你会做人，口碑大涨。", msgFail = "按吧台额度抵了半h，挺合算。" },
            { label = "一边啃饼一边拉他刷高难本", powerTag = "夜宵双排", style = "chill", kind = "boost", baseProb = 0.76, scoreOk = 36, scoreFail = 12, tipOk = 0, tipFail = 0, moOk = 7, moFail = 2, coinBonus = 4.0, fameOk = 1, enCost = 2, msgOk = "吃饱状态拉满，一把爆出 +4.0万！", msgFail = "手油差点按错大招，险过关。" },
        },
    },
    {
        id = "night_13", title = "电竞键盘可乐泼洒急救案", portrait = "portraits/patron_08.png",
        desc = "A09哥手一抖半罐肥宅水灌进青轴机械键盘！",
        choices = {
            { label = "秒断电拆键帽用吹风机烘干", powerTag = "拆机抢修", style = "iron", kind = "repair", baseProb = 0.74, scoreOk = 40, scoreFail = 14, tipOk = 18, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 3, msgOk = "抢救成功键盘复活！客塞 ¥18 赔礼费。", msgFail = "两个键位还是粘，换上备用键盘先顶。" },
            { label = "递纸巾安抚并算折旧小额赔", powerTag = "温和赔付", style = "favor", kind = "calm", baseProb = 0.78, scoreOk = 36, scoreFail = 12, tipOk = 15, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "客气认赔 ¥15，没伤和气。", msgFail = "沟通了会赔付标准，总算签字处理完。" },
            { label = "换备胎薄膜先用顺手清理台", powerTag = "速切备件", style = "chill", kind = "repair", baseProb = 0.72, scoreOk = 32, scoreFail = 12, tipOk = 8, tipFail = 0, moOk = 5, moFail = 2, coinBonus = 2.0, fameOk = 0, enCost = 2, msgOk = "1分钟搞定切回去，自己多赚 2.0万。", msgFail = "薄膜键手感怪被小吐槽两句。" },
        },
    },
    {
        id = "night_14", title = "情侣包厢门锁反锁闹乌龙", portrait = "portraits/patron_15.png",
        desc = "包厢V02门把手突然卡死，里面小姑娘敲玻璃急喊。",
        choices = {
            { label = "拿备用总钥加润滑油秒开锁", powerTag = "神速开锁", style = "iron", kind = "repair", baseProb = 0.78, scoreOk = 38, scoreFail = 12, tipOk = 12, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "咔哒一声开门！情侣赞叹专业塞 ¥12。", msgFail = "费了点劲卸下锁舌才打开，汗流浃背。" },
            { label = "温柔安抚后免费转升大包厢", powerTag = "升舱安抚", style = "favor", kind = "calm", baseProb = 0.80, scoreOk = 36, scoreFail = 14, tipOk = 16, tipFail = 0, moOk = 6, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "瞬间转惊为喜！退房额外打赏 ¥16。", msgFail = "多挪了趟行李，好评保住了。" },
            { label = "门外隔窗喊话逗乐缓解尴尬", powerTag = "整活舒压", style = "chill", kind = "calm", baseProb = 0.72, scoreOk = 32, scoreFail = 12, tipOk = 6, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 2.2, fameOk = 0, enCost = 2, msgOk = "笑闹两句轻松开锁，抽空捞 +2.2万。", msgFail = "冷笑话冷场两秒，赶紧打开门。" },
        },
    },
    {
        id = "night_15", title = "凌晨四点神秘人兜售二手条", portrait = "portraits/patron_17.png",
        desc = "神秘男子凑近吧台，掏出两根拆机条低价兜售。",
        choices = {
            { label = "查清来路防赃物直接婉拒请走", powerTag = "火眼拒收", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 40, scoreFail = 14, tipOk = 0, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "避开来路不明硬件坑，老王竖拇指夸稳。", msgFail = "人家骂骂咧咧走了，好在店里清白。" },
            { label = "上备机跑满 MemTest 验完再谈", powerTag = "验机识货", style = "favor", kind = "repair", baseProb = 0.74, scoreOk = 36, scoreFail = 12, tipOk = 20, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "发现是翻新改标条直接压退，赚波鉴机赏。", msgFail = "测一半对方溜了，证实确有猫腻。" },
            { label = "喊熟客围观鉴宝顺便赚宣传", powerTag = "吃瓜鉴伪", style = "chill", kind = "audit", baseProb = 0.70, scoreOk = 32, scoreFail = 10, tipOk = 8, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 2.5, fameOk = 1, enCost = 2, msgOk = "当场识破假颗粒，大家乐得打赏 +2.5万！", msgFail = "险些被唬住，幸好最后没掏钱。" },
        },
    },
    {
        id = "night_16", title = "隔壁饭店厨房漏油烟熏进门", portrait = "portraits/patron_04.png",
        desc = "半夜隔壁烧烤摊油烟反灌大厅，几台机客直咳嗽。",
        choices = {
            { label = "开全排风强力换气并关后门", powerTag = "紧急排烟", style = "iron", kind = "repair", baseProb = 0.78, scoreOk = 38, scoreFail = 14, tipOk = 8, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "三分钟空气清透！大厅客人夸效率高。", msgFail = "风机响声有点大，总算把味散掉了。" },
            { label = "派免费湿巾和薄荷糖安抚", powerTag = "体贴安抚", style = "favor", kind = "calm", baseProb = 0.80, scoreOk = 36, scoreFail = 12, tipOk = 12, tipFail = 0, moOk = 5, moFail = 2, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "隔壁大排档老板亲自赔礼送烤串 +¥12！", msgFail = "客人接了湿巾没多说什么。" },
            { label = "趁去关门顺手拎两串回吧台", powerTag = "夜宵顺风", style = "chill", kind = "calm", baseProb = 0.72, scoreOk = 34, scoreFail = 12, tipOk = 6, tipFail = 0, moOk = 7, moFail = 2, coinBonus = 2.0, fameOk = 0, enCost = 1, msgOk = "混熟后隔壁哥白送羊肉串+2.0万！", msgFail = "被油烟呛一口赶紧回来。" },
        },
    },
    {
        id = "night_17", title = "网瘾少爷偷偷刷老爸副卡冲榜", portrait = "portraits/patron_09.png",
        desc = "年轻男生连充三笔大额会员卡还让你别发短信凭证。",
        choices = {
            { label = "核对限额规劝并退回超额款", powerTag = "合规限充", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 42, scoreFail = 14, tipOk = 0, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 3, enCost = 2, msgOk = "免去日后家长上门扯皮！口碑暴涨 +3。", msgFail = "小伙嘟囔两句还是乖乖按正常充。" },
            { label = "耐心劝先留饭钱理性充够用", powerTag = "诚恳劝导", style = "favor", kind = "calm", baseProb = 0.78, scoreOk = 36, scoreFail = 12, tipOk = 10, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "听劝退了大半还留了好评，良心网管。", msgFail = "虽只少充了一点但尽了责。" },
            { label = "只开小额充卡送他一瓶免费水", powerTag = "折中稳场", style = "chill", kind = "calm", baseProb = 0.74, scoreOk = 32, scoreFail = 12, tipOk = 6, tipFail = 0, moOk = 5, moFail = 2, coinBonus = 1.8, fameOk = 1, enCost = 1, msgOk = "皆大欢喜没出乱子，稳稳赚点零花。", msgFail = "处理妥当无事故。" },
        },
    },
    {
        id = "night_18", title = "通宵机房突然闯进一只野橘猫", portrait = "portraits/patron_10.png",
        desc = "胖橘猫大摇大摆穿过走廊跳上空机箱暖屁股！",
        choices = {
            { label = "抱出门口搭小纸箱避防毛堵风扇", powerTag = "保护机箱", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 38, scoreFail = 12, tipOk = 6, tipFail = 0, moOk = 5, moFail = 2, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "清干净猫毛保住电源！路过顾客还捐买肠。", msgFail = "被猫嫌弃甩了一手毛才抱出去。" },
            { label = "分半根火腿肠放走廊外喂它", powerTag = "爱心喂猫", style = "favor", kind = "calm", baseProb = 0.84, scoreOk = 36, scoreFail = 14, tipOk = 12, tipFail = 0, moOk = 8, moFail = 3, coinBonus = 0, fameOk = 2, enCost = 1, msgOk = "女顾客围观拍照传朋友圈，打赏 ¥12！", msgFail = "吃饱就溜了，心情舒畅一大截。" },
            { label = "拍段撸猫日常挂空间整活", powerTag = "打卡招财", style = "chill", kind = "calm", baseProb = 0.75, scoreOk = 34, scoreFail = 12, tipOk = 10, tipFail = 0, moOk = 8, moFail = 2, coinBonus = 2.6, fameOk = 1, enCost = 1, msgOk = "招财橘猫附体！吧台单也跟着爆红+2.6万。", msgFail = "橘猫高冷背过身没拍正脸。" },
        },
    },
    {
        id = "night_19", title = "老玩家半夜找不到当年传奇老区", portrait = "portraits/patron_16.png",
        desc = "眼镜大叔摸索半天，说十年前老号找不见了。",
        choices = {
            { label = "帮装经典补丁包配好怀旧分辨", powerTag = "老机调优", style = "favor", kind = "repair", baseProb = 0.78, scoreOk = 38, scoreFail = 14, tipOk = 18, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "听到熟悉的登录音乐大叔眼圈都红了！赏 ¥18。", msgFail = "旧服早已合并了，找了相近新服代替。" },
            { label = "提醒防恶意插件别乱下陌生端", powerTag = "安全拦截", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 36, scoreFail = 12, tipOk = 8, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 1, msgOk = "拦截三个流氓弹窗包，保住整机安全。", msgFail = "大叔点头记下防骗提示。" },
            { label = "顺口跟他侃当年沙城攻城八卦", powerTag = "情怀共鸣", style = "chill", kind = "calm", baseProb = 0.76, scoreOk = 34, scoreFail = 12, tipOk = 10, tipFail = 0, moOk = 7, moFail = 2, coinBonus = 2.5, fameOk = 1, enCost = 1, msgOk = "相见恨晚！顺便学会两条老区打金路子。", msgFail = "大叔叹气青春不再，挺感慨。" },
        },
    },
    {
        id = "night_20", title = "夜半突发全区冰柜压缩机停响", portrait = "portraits/npc_suwanqing.png",
        desc = "水吧饮料柜嗡一声断冷，再不处理冰水全变温。",
        choices = {
            { label = "拔插排查温控开关重接专线", powerTag = "电器急救", style = "iron", kind = "repair", baseProb = 0.74, scoreOk = 42, scoreFail = 14, tipOk = 15, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 3, msgOk = "只是插座松动！抢救回整柜冷饮，晚晴奖 ¥15。", msgFail = "联系维修明早换件，先转移最热门饮料。" },
            { label = "手脚麻利搬进员工小冰箱保冷", powerTag = "应急搬货", style = "favor", kind = "calm", baseProb = 0.80, scoreOk = 36, scoreFail = 14, tipOk = 10, tipFail = 0, moOk = 4, moFail = 2, coinBonus = 0, fameOk = 1, enCost = 3, msgOk = "保住了大半可乐冰红茶！客人没买到温的。", msgFail = "累出一身汗，总算保住热门款。" },
            { label = "趁半价速清临近温饮料换人气", powerTag = "清仓促销", style = "chill", kind = "audit", baseProb = 0.74, scoreOk = 34, scoreFail = 12, tipOk = 14, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 1.8, fameOk = 1, enCost = 2, msgOk = "夜半特惠半小时卖光没亏一分钱！", msgFail = "卖掉一半，剩下的放冰袋凉着。" },
        },
    },
    {
        id = "night_21", title = "凌晨两点吧台接到骚扰恶作剧电", portrait = "portraits/npc_xiaoliu.png",
        desc = "座机响起对方装神弄鬼笑完挂断，连续打来三通。",
        choices = {
            { label = "记下来电显示拉黑并巡门窗", powerTag = "安防处置", style = "iron", kind = "audit", baseProb = 0.82, scoreOk = 38, scoreFail = 12, tipOk = 0, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 1, msgOk = "干脆利落封号巡店，大厅满满安全感。", msgFail = "调了静音继续专心盯监控屏。" },
            { label = "语气平静礼貌劝止并告知录音", powerTag = "沉稳回击", style = "favor", kind = "calm", baseProb = 0.78, scoreOk = 35, scoreFail = 12, tipOk = 6, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 1, msgOk = "对方听见录音提示秒怂挂断！", msgFail = "再没打过来，心里舒坦多了。" },
            { label = "接起来放一段游戏大招音吓回", powerTag = "反套整活", style = "chill", kind = "boost", baseProb = 0.72, scoreOk = 32, scoreFail = 12, tipOk = 0, tipFail = 0, moOk = 7, moFail = 2, coinBonus = 2.4, fameOk = 0, enCost = 1, msgOk = "把恶作剧小孩唬得挂掉，心情暴涨 +7！", msgFail = "自己先笑场没吓成，反倒提了神。" },
        },
    },
    {
        id = "night_22", title = "隔壁工作室小哥借连排赶急单", portrait = "portraits/patron_11.png",
        desc = "对面搬砖五人组拎硬盘进门，求开五连座机。",
        choices = {
            { label = "快速调好五连座预装同区环境", powerTag = "极速开局", style = "iron", kind = "repair", baseProb = 0.76, scoreOk = 42, scoreFail = 14, tipOk = 24, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 3, msgOk = "5 分钟全上机搞定！队长转 ¥24 谢茶钱。", msgFail = "一台驱动少了个DLL补完多耗5分钟。" },
            { label = "热情算夜场团队价还配矿泉水", powerTag = "团单留客", style = "favor", kind = "calm", baseProb = 0.80, scoreOk = 38, scoreFail = 14, tipOk = 18, tipFail = 0, moOk = 5, moFail = 2, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "约定以后周末包夜都来极速！", msgFail = "算清零头办卡上机，态度好评。" },
            { label = "凑过去观摩他们多开分金手法", powerTag = "偷师配招", style = "chill", kind = "boost", baseProb = 0.74, scoreOk = 35, scoreFail = 12, tipOk = 10, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 3.8, fameOk = 1, enCost = 2, msgOk = "学了一手切窗快捷键！顺手 +3.8万。", msgFail = "人家手太快看晕了，喝口水回来。" },
        },
    },
    {
        id = "night_23", title = "网吧厕所下水轻微返味小插曲", portrait = "portraits/npc_laowang.png",
        desc = "夜里风向一变，过道末尾隐约飘来淡淡地漏味。",
        choices = {
            { label = "冲热水加除味片盖严硅胶密封", powerTag = "卫生攻坚", style = "iron", kind = "repair", baseProb = 0.78, scoreOk = 38, scoreFail = 12, tipOk = 8, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 3, msgOk = "地漏立马密封严实！保住全店体感。", msgFail = "耗了点体力清完勉强压住味。" },
            { label = "喷点柑橘香氛并留条明早通", powerTag = "清新应对", style = "favor", kind = "calm", baseProb = 0.80, scoreOk = 34, scoreFail = 12, tipOk = 6, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "早班老王看到清晰维修条赞你负责。", msgFail = "勉强遮住了点味道。" },
            { label = "顺路检查走廊消防栓一箭双雕", powerTag = "巡检兼修", style = "chill", kind = "audit", baseProb = 0.74, scoreOk = 34, scoreFail = 12, tipOk = 0, tipFail = 0, moOk = 5, moFail = 2, coinBonus = 2.0, fameOk = 1, enCost = 2, msgOk = "顺便捡到卡在角落的硬币+刷2万币！", msgFail = "巡完回来没漏安全隐患。" },
        },
    },
    {
        id = "night_24", title = "大学生熬夜赶毕设崩溃求助", portrait = "portraits/patron_04.png",
        desc = "小伙Word没保存死机重开，抱着头差点哭出来。",
        choices = {
            { label = "帮找 AppData 临时恢复路径救回", powerTag = "文档救援", style = "favor", kind = "repair", baseProb = 0.76, scoreOk = 42, scoreFail = 14, tipOk = 22, tipFail = 0, moOk = 6, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "真救回大半论文！小伙请吃大宵夜 ¥22。", msgFail = "只剩半小时前缓存，好歹少重写很多。" },
            { label = "帮开启自动5分钟备份防再掉档", powerTag = "排障预防", style = "iron", kind = "repair", baseProb = 0.80, scoreOk = 36, scoreFail = 12, tipOk = 10, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2, msgOk = "配好云备份安心赶完，送你红牛 ¥10。", msgFail = "陪着重新理好大纲继续敲。" },
            { label = "递包辣条安抚鼓励别弃疗", powerTag = "暖心打气", style = "chill", kind = "calm", baseProb = 0.74, scoreOk = 34, scoreFail = 12, tipOk = 8, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 2.2, fameOk = 1, enCost = 1, msgOk = "他心态稳住居然很快敲完，回赠+2.2万！", msgFail = "陪吐槽两句压力减轻了些。" },
        },
    },
    {
        id = "night_25", title = "夜场停电应急灯亮起三分钟", portrait = "portraits/npc_xiaoliu.png",
        desc = "片区电网瞬间闪断又合闸，大厅一片惊呼问还开不开。",
        choices = {
            { label = "稳住声线喊话保UPS再逐台重开", powerTag = "稳场控局", style = "iron", kind = "audit", baseProb = 0.78, scoreOk = 42, scoreFail = 14, tipOk = 12, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 3, enCost = 2, msgOk = "三分钟全机恢复零投诉！镇住夜场。", msgFail = "有两台自动进BIOS，手动敲回车过了。" },
            { label = "安抚客户并手动补齐15分钟网", powerTag = "补时安抚", style = "favor", kind = "calm", baseProb = 0.82, scoreOk = 38, scoreFail = 14, tipOk = 14, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "大厅齐喊大气！好感与口碑暴增。", msgFail = "补完时间客人也没太怨言。" },
            { label = "趁重启空窗清理好全部桌边垃圾", powerTag = "趁隙净台", style = "chill", kind = "calm", baseProb = 0.76, scoreOk = 34, scoreFail = 12, tipOk = 6, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 2.4, fameOk = 1, enCost = 2, msgOk = "机子亮起来全店焕然一新，开心+2.4万！", msgFail = "黑灯摸着黑收了一袋瓶子。" },
        },
    },
    {
        id = "night_26", title = "早鸟程序员五点来蹭极速上传", portrait = "portraits/patron_13.png",
        desc = "天刚蒙蒙亮就有老熟客赶来传好几个G的视频包。",
        choices = {
            { label = "开千兆上行优先道保速传完", powerTag = "极速信道", style = "favor", kind = "repair", baseProb = 0.80, scoreOk = 38, scoreFail = 14, tipOk = 16, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "五分钟传完交付甲方！打赏 ¥16 茶费。", msgFail = "邻居同步占了点带宽，顺利传完了。" },
            { label = "登记大流量时段免影响游戏团", powerTag = "分流限控", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 36, scoreFail = 12, tipOk = 8, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "电竞区全程稳在18ms！互不打扰。", msgFail = "轻微波动两秒立刻调好了。" },
            { label = "问他怎么剪片偷学两招接单", powerTag = "技术摸鱼", style = "chill", kind = "boost", baseProb = 0.74, scoreOk = 34, scoreFail = 12, tipOk = 10, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 3.0, fameOk = 1, enCost = 1, msgOk = "交换资源学到剪辑参数+3.0万币！", msgFail = "传完人家匆忙赶地铁走了。" },
        },
    },
    -- 3 个章节限定剧本 (minCh = 2..3)
    {
        id = "night_27_ch2", minCh = 2, title = "老同行偷偷打听工作室薪资", portrait = "portraits/patron_17.png",
        desc = "几个大厅老哥听说你渠道稳，打听能否跟着干。",
        choices = {
            { label = "记下擅长游戏留联系方式备招", powerTag = "网罗人手", style = "favor", kind = "calm", baseProb = 0.82, scoreOk = 40, scoreFail = 15, tipOk = 14, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 0, fameOk = 3, enCost = 2, msgOk = "储备了两位熟练老手！小弟团名气+3。", msgFail = "互加了QQ约定有大单再喊。" },
            { label = "定死质检和违约红线绝不敷衍", powerTag = "严立规矩", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 38, scoreFail = 12, tipOk = 8, tipFail = 0, moOk = 4, moFail = 1, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "规矩清晰服众，同行越发敬重你。", msgFail = "刷走了偷懒水货，留下靠谱的。" },
            { label = "摆两罐可乐聊起各游行情秘闻", powerTag = "行内摸底", style = "chill", kind = "boost", baseProb = 0.76, scoreOk = 36, scoreFail = 14, tipOk = 10, tipFail = 0, moOk = 7, moFail = 2, coinBonus = 4.2, fameOk = 1, enCost = 2, msgOk = "套出冷门高溢价单路线！爽赚 +4.2万。", msgFail = "各吹各的战绩，热闹极了。" },
        },
    },
    {
        id = "night_28_ch2", minCh = 2, title = "对手网吧夜里来挖高消客户", portrait = "portraits/npc_laowang.png",
        desc = "对门「星耀电竞」派了个发传单的小哥在门口送体验券。",
        choices = {
            { label = "礼貌请离店界十米并拍留证报", powerTag = "护店驱离", style = "iron", kind = "audit", baseProb = 0.78, scoreOk = 42, scoreFail = 14, tipOk = 12, tipFail = 0, moOk = 5, moFail = 1, coinBonus = 0, fameOk = 3, enCost = 2, msgOk = "干脆震慑走对方！老王夸你有老板样。", msgFail = "对方退到路口发，店里客人倒没动摇。" },
            { label = "立刻回赠包夜老客免费热泡面", powerTag = "宠粉留人", style = "favor", kind = "calm", baseProb = 0.82, scoreOk = 38, scoreFail = 15, tipOk = 18, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 0, fameOk = 3, enCost = 2, msgOk = "老客拿对门传单来垫泡面盒！忠心稳住。", msgFail = "暖心留住了大部分熟客。" },
            { label = "顺走一张对手传单研究其定价", powerTag = "敌情拆解", style = "chill", kind = "audit", baseProb = 0.76, scoreOk = 36, scoreFail = 12, tipOk = 10, tipFail = 0, moOk = 6, moFail = 2, coinBonus = 3.5, fameOk = 2, enCost = 1, msgOk = "摸清星耀弱点还转手捞了 +3.5万币！", msgFail = "纸皱巴巴的勉强看清几个价格。" },
        },
    },
    {
        id = "night_29_ch3", minCh = 3, title = "老王深夜醉酒吐露盘店底牌", portrait = "portraits/npc_laowang.png",
        desc = "老王核完电费单叹气，儿子催回老家帮看娃。",
        choices = {
            { label = "递热茶认真谈入股接盘的诚意", powerTag = "诚恳交心", style = "favor", kind = "calm", baseProb = 0.84, scoreOk = 44, scoreFail = 16, tipOk = 20, tipFail = 0, moOk = 8, moFail = 2, coinBonus = 0, fameOk = 3, enCost = 2, msgOk = "老王眼眶泛红：「极速交给像你这样踏实的小伙才放心！」", msgFail = "老王拍你肩膀让你安心攒本。" },
            { label = "帮核理整月折旧账单立稳信任", powerTag = "精算盘账", style = "iron", kind = "audit", baseProb = 0.80, scoreOk = 40, scoreFail = 14, tipOk = 16, tipFail = 0, moOk = 5, moFail = 2, coinBonus = 0, fameOk = 2, enCost = 2, msgOk = "账目一清二楚，老王对你佩服得五体投地。", msgFail = "帮核对出几处电表漏算。" },
            { label = "端一碗夜宵陪老王坐门口吹风", powerTag = "熬夜陪谈", style = "chill", kind = "calm", baseProb = 0.78, scoreOk = 38, scoreFail = 14, tipOk = 15, tipFail = 0, moOk = 8, moFail = 2, coinBonus = 3.2, fameOk = 2, enCost = 1, msgOk = "夜风聊透心窝子，顺便拿到熟客老本+3.2万。", msgFail = "聊了半小时青春，两人都挺释然。" },
        },
    },
}

local function getSkillBonusForChoice(s, kind)
    if not s then return 0, "" end
    if kind == "repair" then
        local b = Skills.NightShiftRepairBonus(s)
        local tag = b > 0 and string.format("手速/多开+%d%%", math.floor(b * 100 + 0.5)) or "手速/多开未点"
        return b, tag
    elseif kind == "calm" then
        local b = Skills.NightShiftCalmBonus(s)
        local tag = b > 0 and string.format("社牛/回血+%d%%", math.floor(b * 100 + 0.5)) or "社牛/回血未点"
        return b, tag
    elseif kind == "audit" then
        local b = Skills.NightShiftAuditBonus(s)
        local tag = b > 0 and string.format("防坑/精算+%d%%", math.floor(b * 100 + 0.5)) or "防坑/精算未点"
        return b, tag
    elseif kind == "boost" then
        local b = Skills.BoostWinBonus(s) + Skills.SniperSpeedBonus(s) * 0.5
        local tag = b > 0 and string.format("带飞/手速+%d%%", math.floor(b * 100 + 0.5)) or "带飞/手速未点"
        return b, tag
    end
    return 0, ""
end

function NightShift.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.nightShift = s.p1.nightShift or {
        doneDay = 0,
        remindedDay = 0,
        totalDone = 0,
        sRankCount = 0,
        profitTotal = 0,
        usedIds = {},
        serialDone = {},
        active = nil,
    }
    s.p1.nightShift.usedIds = s.p1.nightShift.usedIds or {}
    s.p1.nightShift.serialDone = s.p1.nightShift.serialDone or {}
    return s.p1.nightShift
end

function NightShift.IsNightWindow(minute)
    local m = (minute or 0) % 1440
    return m >= 21 * 60 or m < 3 * 60
end

function NightShift.CanStart(s)
    if not s or s.phase ~= 1 or not s.p1 then return false, "阶段不符" end
    local ns = NightShift.Ensure(s)
    if (s.day or 1) < (NightShift.MIN_DAY or 3) then
        return false, string.format("第%d天且晚晴好感≥%d开放", NightShift.MIN_DAY or 3, NightShift.MIN_TRUST_SQ or 35)
    end
    local sqT = (s.p1.suwanqing and s.p1.suwanqing.trust) or 0
    local wangT = (s.npcs and s.npcs.laowang and s.npcs.laowang.trust) or 0
    local reqSq = NightShift.MIN_TRUST_SQ or 35
    local reqWang = NightShift.MIN_TRUST_WANG or 35
    if sqT < reqSq and wangT < reqWang then
        return false, string.format("需晚晴好感≥%d(当前%d)", reqSq, math.floor(sqT))
    end
    if not NightShift.IsNightWindow(s.minute) then
        return false, "仅每晚 21:00-03:00 招夜班顶班"
    end
    if (ns.doneDay or 0) == (s.day or 1) then
        return false, "今晚已经顶过一次夜班了"
    end
    if ((s.p1.st and s.p1.st.en) or 0) < NightShift.MIN_EN then
        return false, "精力不足 " .. NightShift.MIN_EN .. "，扛不住5小时夜班"
    end
    if s.p1.mustRest then
        return false, "精力已见底，先休息回血再接班"
    end
    return true, nil
end

function NightShift.PreviewPay(s)
    local wangT = (s and s.npcs and s.npcs.laowang and s.npcs.laowang.trust) or 15
    local liuT = (s and s.npcs and s.npcs.xiaoliu and s.npcs.xiaoliu.trust) or 20
    local base = math.floor(75 + math.min(40, (wangT + liuT) * 0.35))
    local mul = s and Skills.NightShiftPayMul(s) or 1.0
    return math.floor(base * mul + 0.5)
end

function NightShift.GetChoiceWinRate(s, choice)
    if not choice then return 0.68, "" end
    local skBonus, tag = getSkillBonusForChoice(s, choice.kind)
    local fmBonus = math.min(0.08, (State.GetFame(s) or 8) * 0.0008)
    local prob = math.min(0.95, math.max(0.35, (choice.baseProb or 0.68) + skBonus + fmBonus))
    return prob, tag
end

local NIGHT_GUEST_MAP = {
    barefoot_sleep = "ng_sleeper",
    smelly_takeout = "ng_sleeper",
    night_24       = "ng_sleeper",
    dine_dash      = "ng_noodle",
    serial_1b      = "ng_noodle",
    serial_3a      = "ng_noodle",
    serial_3b      = "ng_noodle",
    minor_id       = "ng_card_lost",
    serial_1a      = "ng_card_lost",
    night_17       = "ng_card_lost",
    night_19       = "ng_card_lost",
    booth_boss_flex = "ng_boss",
    streamer_noise = "ng_boss",
    night_15       = "ng_boss",
    night_28_ch2   = "ng_boss",
    couple_fight   = "ng_pair",
    night_14       = "ng_pair",
    serial_2a      = "ng_pair",
    serial_2b      = "ng_pair",
    script_cheater = "ng_insp",
    sneak_usb      = "ng_insp",
    power_trip     = "ng_insp",
    night_25       = "ng_insp",
    night_20       = "ng_su",
}

function NightShift.Start(s, rng)
    local ok, reason = NightShift.CanStart(s)
    if not ok then
        State.Toast(reason or "暂不满足顶夜班条件")
        return nil, reason
    end
    local ns = NightShift.Ensure(s)
    ns.usedIds = ns.usedIds or {}
    ns.serialDone = ns.serialDone or {}
    local chNow = s.chapter or 0

    local function collectPool(ignoreUsed)
        local list = {}
        for _, ev in ipairs(NightShift.EVENTS) do
            local chOk = (not ev.minCh) or (chNow >= ev.minCh)
            local reqOk = (not ev.reqId) or (ns.serialDone[ev.reqId] == true)
            if chOk and reqOk and (ignoreUsed or not ns.usedIds[ev.id]) then
                list[#list + 1] = ev
            end
        end
        return list
    end

    local pool = collectPool(false)
    if #pool < 3 then
        -- 全池轮完才重置跨班去重，确保连续 8 班（24 场）零重复
        ns.usedIds = {}
        pool = collectPool(true)
    end
    local picked = {}
    for round = 1, 3 do
        if #pool == 0 then break end
        local idx = (rng and rng:Int(1, #pool)) or ((round % #pool) + 1)
        local ev = pool[idx]
        picked[#picked + 1] = ev
        ns.usedIds[ev.id] = true
        ns.serialDone[ev.id] = true
        table.remove(pool, idx)
    end
    local act = {
        startDay = s.day or 1,
        round = 1,
        maxRounds = 3,
        events = picked,
        score = 0,
        tips = 0,
        authority = 0,
        styleCounts = { iron = 0, favor = 0, chill = 0 },
        moodGain = 0,
        extraCoinWan = 0,
        fameGain = 0,
        goodCount = 0,
        lastStep = nil,
        finished = false,
        summary = nil,
    }
    ns.active = act
    if s.p1 then
        s.p1.windows = {}
        s.p1.activeWinIdx = 0
        s.p1.pcOnline = false
        s.p1.pcSessionMinutes = 0
        s.p1.pcSessionCost = 0
        local okW, Work = pcall(require, "phase1/Work")
        if okW and Work and Work.SyncLegacyActivity then Work.SyncLegacyActivity(s) end
    end
    -- 上夜班期间直接享受吧台免包夜待遇，并自动阻止 23 点包夜询问弹出
    s.p1.nightPass = true
    s.p1.askedNight = true
    Audio.Play("wb_click")
    State.Bump(s)
    return act, nil
end

function NightShift.ResolveRound(s, choiceIdx, rng)
    local ns = NightShift.Ensure(s)
    local act = ns and ns.active
    if not act or act.finished then return nil end
    local ev = act.events[act.round]
    if not ev then return nil end
    local ch = ev.choices[choiceIdx] or ev.choices[1]
    local prob, tag = NightShift.GetChoiceWinRate(s, ch)
    local roll = rng and rng:Next() or 0.5
    local success = roll <= prob

    local scoreGain = success and (ch.scoreOk or 34) or (ch.scoreFail or 10)
    local tipGain = success and (ch.tipOk or 0) or (ch.tipFail or 0)
    local moGain = success and (ch.moOk or 4) or (ch.moFail or 1)
    local coinAdd = success and (ch.coinBonus or 0) or 0
    local fameAdd = success and (ch.fameOk or 0) or 0
    local authAdd = success and 24 or 10
    local enCost = ch.enCost or 2
    local style = ch.style or "iron"

    s.p1.st.en = State.Clamp((s.p1.st.en or 0) - enCost)
    act.score = (act.score or 0) + scoreGain
    act.tips = (act.tips or 0) + tipGain
    act.authority = (act.authority or 0) + authAdd
    act.moodGain = (act.moodGain or 0) + moGain
    act.extraCoinWan = (act.extraCoinWan or 0) + coinAdd
    act.fameGain = (act.fameGain or 0) + fameAdd
    act.styleCounts = act.styleCounts or { iron = 0, favor = 0, chill = 0 }
    act.styleCounts[style] = (act.styleCounts[style] or 0) + 1
    if success then act.goodCount = (act.goodCount or 0) + 1 end

    act.lastStep = {
        round = act.round,
        ok = success,
        tag = tag,
        powerTag = ch.powerTag or "网管特权",
        style = style,
        probPct = math.floor(prob * 100 + 0.5),
        msg = success and ch.msgOk or ch.msgFail,
        scoreGain = scoreGain,
        tipGain = tipGain,
        moGain = moGain,
        coinAdd = coinAdd,
        authAdd = authAdd,
    }

    if act.round >= act.maxRounds then
        act.finished = true
    else
        act.round = act.round + 1
    end
    local ngId = NIGHT_GUEST_MAP[ev.id]
    if ngId then
        local okCol, Collection = pcall(require, "phase1/Collection")
        if okCol and Collection and Collection.Record then
            Collection.Record(s, ngId, scoreGain + tipGain)
        end
    end
    Audio.Play(success and "wb_cash" or "wb_click")
    State.Bump(s)
    return act.lastStep
end

local function bestGoldCurrencyForSidePc(s)
    local sk = (s and s.p1 and s.p1.skill) or {}
    local gScore = sk.gold or 10
    local rScore = sk.raid or 5
    local pScore = sk.private or 0
    if rScore >= gScore and rScore >= pScore then
        return "raid", "八宝粥摸金币", 10.5 + rScore * 0.18
    elseif pScore > gScore and pScore > rScore then
        return "private", "一刀元宝", 11.5 + pScore * 0.20
    else
        return "gold", "毒奶粉无色币", 11.0 + gScore * 0.18
    end
end

local function resolveAuthorityTitle(sc)
    local iron = (sc and sc.iron) or 0
    local favor = (sc and sc.favor) or 0
    local chill = (sc and sc.chill) or 0
    if iron >= 2 and iron >= favor and iron >= chill then
        return "拔网线判官", "iron"
    elseif favor >= 2 and favor >= iron and favor >= chill then
        return "夜场人情王", "favor"
    elseif chill >= 2 and chill >= iron and chill >= favor then
        return "摸鱼太上皇", "chill"
    end
    return "极速夜班长", "balanced"
end

function NightShift.Finish(s, advanceMinutesFn, rng)
    local ns = NightShift.Ensure(s)
    local act = ns and ns.active
    if not act then return nil end

    ns.doneDay = act.startDay or s.day or 1
    ns.totalDone = (ns.totalDone or 0) + 1

    local score = act.score or 0
    local grade, bonus = "B", 0
    if score >= 95 then
        grade, bonus = "S", 50
        ns.sRankCount = (ns.sRankCount or 0) + 1
        Skills.AddStat(s, "nightShiftsGood", 1)
    elseif score >= 68 then
        grade, bonus = "A", 25
        Skills.AddStat(s, "nightShiftsGood", 1)
    end

    local authTitle, authStyle = resolveAuthorityTitle(act.styleCounts)
    local basePay = NightShift.PreviewPay(s)
    local tips = act.tips or 0
    local cashTotal = basePay + bonus + tips

    -- 吧台副机挂机红利（摸鱼太上皇额外 +35% + 整活路线加币）
    local curKey, curName, baseWan = bestGoldCurrencyForSidePc(s)
    local macroMul = 1.0 + Skills.GetLevel(s, "macro_ops") * 0.08
    local chillMul = (authStyle == "chill") and 1.35 or 1.0
    local jRand = 0.92 + ((rng and rng:Next() or 0.5) * 0.16)
    local sideWan = math.floor((baseWan * macroMul * chillMul * jRand + (act.extraCoinWan or 0)) * 10 + 0.5) / 10
    Market.AddCurrency(s, curKey, sideWan)
    State.RecordGoldEarned(s, curKey, sideWan)

    -- 推进时间 5 小时（安全期间自动保持免包夜，且先设置好顶班标记避免23点弹出包夜框）
    s.p1.nightPass = true
    s.p1.askedNight = true
    if advanceMinutesFn then
        advanceMinutesFn(NightShift.DURATION_MIN)
    else
        s.minute = (s.minute or 0) + NightShift.DURATION_MIN
        while s.minute >= 1440 do
            s.minute = s.minute - 1440
            s.day = (s.day or 1) + 1
        end
    end

    ns.doneDay = act.startDay or s.day or 1

    -- 消耗精力与身体，同时享受行使网管权力带来的解压心情净回血！
    local rawEnDrain = math.max(12, math.floor(22 * Skills.EnDrainMul(s) + 0.5))
    local enDrain = (authStyle == "chill") and math.max(8, rawEnDrain - 4) or rawEnDrain
    local heDrain = math.max(1, math.floor(4 * Skills.LateNightHealthMul(s) + 0.5))
    local moodBonus = math.max(4, (act.moodGain or 8))
    local extraTrust = (authStyle == "favor") and 2 or 0
    local extraFame = ((authStyle == "iron") and 1 or 0) + (act.fameGain or 0)

    Needs.ApplyFx(s, {
        en = -enDrain,
        fu = -15,
        he = -heDrain,
        mo = moodBonus,
        trust_xiaoliu = 3 + extraTrust,
        trust_laowang = (grade == "S" and 4 or 2) + extraTrust,
    })
    if s.p1.suwanqing then
        local sqBonus = ((grade == "S" or grade == "A") and 5 or 3) + extraTrust
        s.p1.suwanqing.trust = State.Clamp((s.p1.suwanqing.trust or 18) + sqBonus, 0, 100)
        if s.p1.suwanqing.trust >= 75 then
            s.p1.suwanqing.retainUnlocked = true
        end
    end

    s.cash = (s.cash or 0) + cashTotal
    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + cashTotal
    ns.profitTotal = (ns.profitTotal or 0) + cashTotal
    State.RecordIncome(s, cashTotal, "shift", string.format("夜班[%s]+¥%d", authTitle, cashTotal))
    Skills.AddStat(s, "nightShiftsDone", 1)
    State.AddFame(s, (grade == "S" and 2 or 1) + extraFame)
    if grade == "S" or grade == "A" then
        local okCol, Collection = pcall(require, "phase1/Collection")
        if okCol and Collection and Collection.Record then
            Collection.Record(s, "ng_su", score)
        end
    end

    local summary = {
        grade = grade,
        score = score,
        authority = act.authority or 0,
        authorityTitle = authTitle,
        authorityStyle = authStyle,
        basePay = basePay,
        bonus = bonus,
        tips = tips,
        cashTotal = cashTotal,
        curName = curName,
        sideWan = sideWan,
        enDrain = enDrain,
        heDrain = heDrain,
        moodGain = moodBonus,
    }
    act.summary = summary
    Audio.Play("wb_bigdrop")
    State.Toast(string.format("【%s】%s级收工 +¥%d · 副机 %s %.1f万！", authTitle, grade, cashTotal, curName, sideWan))
    State.AddLog(s, string.format("顶夜班获评「%s」(%s级) 赚¥%d + 副机%.1f万", authTitle, grade, cashTotal, sideWan))
    State.Bump(s)
    return summary
end

function NightShift.ClearActive(s)
    local ns = NightShift.Ensure(s)
    if ns then ns.active = nil end
end

return NightShift
