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
                msgOk = "卡了之后还在自动走位！实锤外挂秒踢太解压+3.2万。",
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
        desc = "监控闪红警！角落35号机端口异常猛涨，疑似装私服插件！",
        choices = {
            {
                label = "后台直接断电踢机·拉黑入档案",
                powerTag = "断电查杀", style = "iron", kind = "repair",
                baseProb = 0.74, scoreOk = 40, scoreFail = 10, tipOk = 0, tipFail = 0,
                moOk = 5, moFail = 1, coinBonus = 0, fameOk = 1, enCost = 2,
                msgOk = "一秒掐断保护全网吧IP不被封！网吧安全卫士非你莫属。",
                msgFail = "对方拔了U盘就溜，好在没给主板留后门木马。",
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
        active = nil,
    }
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

function NightShift.Start(s, rng)
    local ok, reason = NightShift.CanStart(s)
    if not ok then
        State.Toast(reason or "暂不满足顶夜班条件")
        return nil, reason
    end
    local ns = NightShift.Ensure(s)
    local pool = {}
    for i = 1, #NightShift.EVENTS do pool[i] = NightShift.EVENTS[i] end
    local picked = {}
    for round = 1, 3 do
        local idx = (rng and rng:Int(1, #pool)) or ((round % #pool) + 1)
        picked[#picked + 1] = pool[idx]
        table.remove(pool, idx)
    end
    local act = {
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

    ns.doneDay = s.day or 1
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

    ns.doneDay = s.day or 1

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
