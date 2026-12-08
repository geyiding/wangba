-- ============================================================================
-- LifeFriends: 8 位生活化普通QQ好友（开黑/八卦/吐槽/关心，隔天随缘发消息）
--   * 默认全员一开始都在 QQ「好友」栏；玩家仅主动作答/主动发消息才计入活跃频率
--   * 玩家可回（含“没空”等三选一）也可不回直接划走，无惩罚
--   * 全部可见文案严格 <=20 汉字、按钮 <=6 汉字、零 Emoji、零小说旁白
-- ============================================================================
local State = require("core/State")
local QQBus = require("phase1/QQBus")
local Needs = require("phase1/Needs")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local LifeFriends = {}

LifeFriends.ORDER = {
    "life_pangzi",
    "life_ajun",
    "life_xiaomei",
    "life_chenge",
    "life_laomao",
    "life_ali",
    "life_dazhi",
    "life_fangdong",
}

LifeFriends.DATA = {
    life_pangzi = {
        id = "life_pangzi",
        name = "发小胖子",
        shortName = "胖子",
        role = "铁哥们 · 烧烤摊常客",
        portrait = "ui_hd/portraits/life_01.png",
        initTrust = 18,
        greeting = "在网吧猫着呢？得空喊我去吃烤腰子",
        pings = {
            {
                id = "pz_1",
                msg = "今晚五排开黑缺个辅助，上不上号？",
                choices = {
                    { label = "忙完这就上", me = "这会手头紧，忙完这单拉我", reply = "行！给你留位置，别太拼", trust = 4, mood = 4 },
                    { label = "没空改天吧", me = "今天没空开黑，你们先开", reply = "妥，那我先叫阿俊顶一下", trust = 2, mood = 1 },
                    { label = "上次坑惨我", me = "上次你亚索零杠十我还没忘", reply = "哈哈那把网卡！下把绝对C", trust = 4, mood = 5 },
                },
            },
            {
                id = "pz_2",
                msg = "刚路过炸串摊买两份，顺便给你留串？",
                choices = {
                    { label = "帮带份面筋", me = "帮我留十块钱面筋，转你", reply = "客气啥，放极速前台啦", trust = 5, mood = 5 },
                    { label = "刚吃过谢啦", me = "刚垫过肚子，哥们先谢了", reply = "中，那我替你多炫两串", trust = 2, mood = 2 },
                    { label = "少辣多孜然", me = "记着少放辣，上次辣冒汗了", reply = "懂你的老规矩！", trust = 4, mood = 4 },
                },
            },
            {
                id = "pz_3",
                msg = "听说隔壁班长闪婚了，份子钱都要五百",
                choices = {
                    { label = "这么突然啊", me = "真假的？前阵子不还单身吗", reply = "说是相亲认识半月就定下来了", trust = 4, mood = 4 },
                    { label = "搬砖没空去", me = "我现在兜比脸干净，先装死", reply = "我也是，打算拼单包个两百", trust = 3, mood = 3 },
                    { label = "随个心意吧", me = "随份子量力而行，别打肿脸", reply = "有道理，面子哪有吃饭重要", trust = 4, mood = 4 },
                },
            },
            {
                id = "pz_4",
                msg = "老李昨晚打游戏睡着，口水糊一键盘",
                choices = {
                    { label = "太真实了吧", me = "这画面太美，网管不得骂人", reply = "小刘顺手拿纸巾帮他擦了", trust = 4, mood = 5 },
                    { label = "忙着回头聊", me = "我这手头有事，晚点聊", reply = "行你先忙，别累垮喽", trust = 2, mood = 1 },
                    { label = "熬夜注意歇", me = "咱几个也别硬熬，注意身体", reply = "听你的，今晚早点滚去睡", trust = 5, mood = 4 },
                },
            },
        },
        idleTopics = {
            { label = "约改天撸串", me = "等这周忙完，请你吃大排档", reply = "一言为定，你请大串我带可乐", trust = 3, mood = 3 },
            { label = "问最近新游", me = "最近有啥新上线的联机不", reply = "就几个老游戏，有空叫你双排", trust = 2, mood = 2 },
            { label = "问候近况", me = "这两天厂里加班累不累", reply = "累成狗，还是你网吧自在点", trust = 3, mood = 3 },
        },
    },
    life_ajun = {
        id = "life_ajun",
        name = "同学阿俊",
        shortName = "阿俊",
        role = "大学室友 · 摸鱼先锋",
        portrait = "ui_hd/portraits/life_02.png",
        initTrust = 15,
        greeting = "天天坐办公室写日报，羡慕你在网吧自由",
        pings = {
            {
                id = "aj_1",
                msg = "工位摸鱼看新番，下班来双排两把不？",
                choices = {
                    { label = "晚点拉我吧", me = "行，晚上八点后我看下空档", reply = "稳！上线直接微信喊我", trust = 4, mood = 4 },
                    { label = "没空赶单呢", me = "这阵子没空打匹配，赶单呢", reply = "牛啊这么卷，那你先忙钱事", trust = 2, mood = 1 },
                    { label = "当心主管看", me = "工位看番小心主管站你背后", reply = "吓一跳，刚才差点真被抓包", trust = 4, mood = 5 },
                },
            },
            {
                id = "aj_2",
                msg = "咱群里那谁发朋友圈买新车，真假啊",
                choices = {
                    { label = "按揭供着吧", me = "八成首付三成慢慢还呢", reply = "透彻！看着风光其实月月吃土", trust = 4, mood = 4 },
                    { label = "顾好自己吧", me = "各过各的，咱攒自己的本钱", reply = "这话实在，踏实攒钱才靠谱", trust = 5, mood = 4 },
                    { label = "忙着没空看", me = "还没刷朋友圈，先忙正事", reply = "行，忙完再跟你细聊八卦", trust = 2, mood = 1 },
                },
            },
            {
                id = "aj_3",
                msg = "昨天喝多点外卖多送两份鸭脖，笑死",
                choices = {
                    { label = "分我一盒呀", me = "正好嘴馋，留一盒我过去拿", reply = "放小区门卫了，路过自己拿", trust = 5, mood = 5 },
                    { label = "少喝点伤胃", me = "少喝冰啤，熬夜本就伤肠胃", reply = "记住了，以后改喝热豆浆", trust = 4, mood = 3 },
                    { label = "经典小翻车", me = "醒来看见一冰箱鸭脖是吧", reply = "对！啃三天都啃不完", trust = 3, mood = 4 },
                },
            },
            {
                id = "aj_4",
                msg = "周末学校附近夜市重新开了，去逛逛不？",
                choices = {
                    { label = "抽空去转圈", me = "听着不错，得空去整碗冷面", reply = "叫上我，那家烤冷面还开着", trust = 4, mood = 4 },
                    { label = "抽不开身呀", me = "这周没空出门，下回一定去", reply = "没事，攒够假了再一起逛", trust = 2, mood = 1 },
                    { label = "替我尝鱿鱼", me = "老摊铁板鱿鱼还是那味不", reply = "还是那个大叔，香得很！", trust = 4, mood = 4 },
                },
            },
        },
        idleTopics = {
            { label = "吐槽打工人", me = "今天老板又画啥新大饼没", reply = "别提了，说今年年底发大红包", trust = 3, mood = 3 },
            { label = "聊学校旧事", me = "前阵路过南门老面馆还开着", reply = "改天必须回去再炫两碗拌面", trust = 3, mood = 4 },
            { label = "聊电脑配置", me = "你家里那台老显卡换了没", reply = "没换，还在等着捡漏降价呢", trust = 2, mood = 2 },
        },
    },
    life_xiaomei = {
        id = "life_xiaomei",
        name = "表妹小美",
        shortName = "小美",
        role = "大二表妹 · 奶茶达人",
        portrait = "ui_hd/portraits/life_03.png",
        initTrust = 16,
        greeting = "哥！在网吧记得按时吃热饭别光啃泡面",
        pings = {
            {
                id = "xm_1",
                msg = "学校门口奶茶店买一送一，哥喝不喝？",
                choices = {
                    { label = "来杯少冰甜", me = "要少冰少糖，谢谢我好妹妹", reply = "给你骑手顺路放网吧前台啦", trust = 5, mood = 5 },
                    { label = "正在减肥呢", me = "喝不动奶茶了，你多喝两口", reply = "哈哈行，那我买两杯自己享", trust = 3, mood = 3 },
                    { label = "正忙没空拿", me = "正忙着单子呢，改天再喝", reply = "好嘞哥你先忙，别饿着肚子", trust = 2, mood = 2 },
                },
            },
            {
                id = "xm_2",
                msg = "我室友被渣男放鸽子，正听我疯狂吐槽",
                choices = {
                    { label = "远离不靠谱", me = "这种人趁早分，别留着过年", reply = "我也这么劝她，还是哥清醒", trust = 4, mood = 4 },
                    { label = "带她吃顿好", me = "带她出去吃顿火锅立刻回血", reply = "这就订座去，还是哥有办法", trust = 4, mood = 5 },
                    { label = "忙着先安慰", me = "哥这边有点事，替我安慰两句", reply = "好呀哥你忙，有空我再讲瓜", trust = 2, mood = 1 },
                },
            },
            {
                id = "xm_3",
                msg = "妈又在家族群转发奇怪的养生小视频",
                choices = {
                    { label = "顺手点个赞", me = "点个大拇指长辈就开心半天", reply = "笑死，我也学会这一招了", trust = 4, mood = 4 },
                    { label = "没敢打开看", me = "一打开全是震耳背景音乐", reply = "对对对！每次外放社死现场", trust = 4, mood = 5 },
                    { label = "忙着没看群", me = "刚才一直在忙没翻家族群", reply = "幸好你没看，全是九十九加", trust = 2, mood = 2 },
                },
            },
            {
                id = "xm_4",
                msg = "哥你那能帮忙打个巅峰赛定级嘛？",
                choices = {
                    { label = "下机免费打", me = "自家人算啥钱，闲了给你打", reply = "太爱你了哥！请你吃大餐", trust = 5, mood = 5 },
                    { label = "今天排太满", me = "今天手头全是单，改天帮你看", reply = "不急不急，本来就是随便问问", trust = 2, mood = 1 },
                    { label = "练软辅很快", me = "你拿软辅跟紧射手就能躺赢", reply = "行，今晚我就按哥教的试试", trust = 4, mood = 3 },
                },
            },
        },
        idleTopics = {
            { label = "问校园趣事", me = "学校最近有啥有趣社团活动", reply = "昨晚操场还有人露营唱歌呢", trust = 3, mood = 4 },
            { label = "叮嘱早点睡", me = "大二少熬夜看剧小心黑眼圈", reply = "知道啦哥，你也别熬太晚", trust = 3, mood = 3 },
            { label = "问考证复习", me = "四六级准备得心里有底没", reply = "单词背到一半又点外卖了", trust = 2, mood = 3 },
        },
    },
    life_chenge = {
        id = "life_chenge",
        name = "前同事陈哥",
        shortName = "陈哥",
        role = "老单位搭档 · 钓鱼佬",
        portrait = "ui_hd/portraits/life_04.png",
        initTrust = 14,
        greeting = "离职也好，省得天天跟那个傻冒组长受气",
        pings = {
            {
                id = "cg_1",
                msg = "河边蹲一上午空军三条小虾米，笑不活",
                choices = {
                    { label = "永不空军哥", me = "好歹呼吸一下新鲜江边空气", reply = "哈哈就指着这句安慰自己呢", trust = 4, mood = 4 },
                    { label = "顺路买鲈鱼", me = "顺路菜市场拎条鲈鱼充个数", reply = "经典操作，不然回家被媳妇笑", trust = 4, mood = 5 },
                    { label = "没空先搬砖", me = "哥在钓鱼呀，我先忙活两把", reply = "忙正事好，有空咱俩喝两杯", trust = 2, mood = 1 },
                },
            },
            {
                id = "cg_2",
                msg = "听人说之前那个黑心组长被调走写材料了",
                choices = {
                    { label = "大快人心啊", me = "早该这样！以前净整些虚的", reply = "今天全组人暗地里开心半天", trust = 5, mood = 6 },
                    { label = "自己干更爽", me = "职场就那回事，还是自己干爽", reply = "实在！靠手艺挣钱不用看脸色", trust = 4, mood = 4 },
                    { label = "忙着不管他", me = "过去的事不管了，我现在挺好", reply = "好心态，祝你越挣越稳当", trust = 3, mood = 3 },
                },
            },
            {
                id = "cg_3",
                msg = "有空找个大排档吃炒田螺喝冰啤不？",
                choices = {
                    { label = "下回我请客", me = "等手头宽裕约南街那家大排档", reply = "不急！兄弟俩聚聚不在乎钱", trust = 4, mood = 4 },
                    { label = "夜里忙没空", me = "最近晚上都在网吧守着没空", reply = "理解，赚起步钱最熬人，撑住", trust = 3, mood = 2 },
                    { label = "配花生毛豆", me = "必须整盘辣炒田螺配毛豆", reply = "哈哈老搭档口味还是没变", trust = 4, mood = 4 },
                },
            },
            {
                id = "cg_4",
                msg = "帮亲戚看台旧电脑，装机要注意啥坑？",
                choices = {
                    { label = "当心翻新卡", me = "重点查显卡和杂牌二手电源", reply = "受教！差点就被商家忽悠了", trust = 5, mood = 4 },
                    { label = "买品牌省心", me = "图省心还是选带保修的品牌机", reply = "有道理，老一辈图个少折腾", trust = 4, mood = 3 },
                    { label = "晚点列单子", me = "我这会忙，晚点发你配置参考", reply = "不着急，你先顾好自己事儿", trust = 2, mood = 2 },
                },
            },
        },
        idleTopics = {
            { label = "问钓鱼装备", me = "陈哥又换新鱼竿没，中大鱼了", reply = "鱼没见着几条，装备花掉三百", trust = 3, mood = 4 },
            { label = "聊老伙计们", me = "老部门那几个小年轻还好不", reply = "天天加班抱怨，还是你跑得快", trust = 3, mood = 3 },
            { label = "提醒护腰椎", me = "坐河边一蹲半天注意护护老腰", reply = "行，买了个折叠小马扎好多了", trust = 3, mood = 3 },
        },
    },
    life_laomao = {
        id = "life_laomao",
        name = "损友老猫",
        shortName = "老猫",
        role = "发小损友 · 梗王",
        portrait = "ui_hd/portraits/life_05.png",
        initTrust = 16,
        greeting = "在网吧称王称霸呢？啥时候请哥们洗脚",
        pings = {
            {
                id = "lm_1",
                msg = "刚刷到一个沙雕视频笑得差点呛死",
                choices = {
                    { label = "快甩过来看", me = "快甩链接，让我也乐呵两秒", reply = "转你短视频关注了，自己刷", trust = 4, mood = 5 },
                    { label = "上班别偷笑", me = "大白天笑出鹅叫小心被老板盯", reply = "晚了，刚才已经假装在咳嗽", trust = 4, mood = 5 },
                    { label = "正忙没空看", me = "眼都盯酸了，回头有空再看", reply = "行吧铁人，注意歇歇眼睛", trust = 2, mood = 1 },
                },
            },
            {
                id = "lm_2",
                msg = "街口新开那家螺蛳粉臭出二里地，吃不？",
                choices = {
                    { label = "闻臭吃着香", me = "加个炸蛋泡进去绝了，改天去", reply = "懂行！炸蛋必须泡满红油才行", trust = 4, mood = 5 },
                    { label = "别带进网吧", me = "网吧吃螺蛳粉全厅人都得撵人", reply = "哈哈苏晚晴估计直接给你断网", trust = 4, mood = 4 },
                    { label = "没空先不吃", me = "刚吃饱没空去，下次拉上你", reply = "行，那我独自承受这份快乐", trust = 2, mood = 2 },
                },
            },
            {
                id = "lm_3",
                msg = "我昨天理发叫他修一点，结果推成平头",
                choices = {
                    { label = "经典理发坑", me = "「修一点」三个字含金量太足", reply = "戴三天帽子了，风吹头皮凉", trust = 4, mood = 6 },
                    { label = "凉快省洗发", me = "夏天快到了凉快省洗发水", reply = "谢谢安慰，不过确实省事好多", trust = 4, mood = 4 },
                    { label = "发图我笑笑", me = "快拍张平头照让兄弟开心开心", reply = "想得美，死也不露脸发群里", trust = 3, mood = 4 },
                },
            },
            {
                id = "lm_4",
                msg = "兄弟今晚要不要出去溜达吹吹夜风？",
                choices = {
                    { label = "下班去溜达", me = "等下机确实该透透气散散步", reply = "成，叫上胖子一起买冰西瓜", trust = 5, mood = 5 },
                    { label = "没空要冲单", me = "今天晚上没空，得盯紧网吧这边", reply = "懂！发财别忘了请兄弟喝茶", trust = 2, mood = 1 },
                    { label = "夜市去捡漏", me = "去夜市顺便淘淘二手老玩意", reply = "走着，咱俩砍价配合天下第一", trust = 4, mood = 4 },
                },
            },
        },
        idleTopics = {
            { label = "互怼吹牛", me = "最近又闹啥大乌龙没有，老实交代", reply = "昨晚把牙膏当洗面奶糊半天", trust = 3, mood = 5 },
            { label = "聊夜宵硬菜", me = "深夜最想念巷口哪家炒粉摊", reply = "必须老头炒河粉多放酸豆角", trust = 3, mood = 4 },
            { label = "打听街面事", me = "附近有没有啥新盘下店的风声", reply = "听说西街那家奶茶店也在转让", trust = 2, mood = 3 },
        },
    },
    life_ali = {
        id = "life_ali",
        name = "发小阿丽",
        shortName = "阿丽",
        role = "邻居发小 · 八卦雷达",
        portrait = "ui_hd/portraits/life_06.png",
        initTrust = 15,
        greeting = "搬砖小老板好久不见，听说你在极速当大神",
        pings = {
            {
                id = "al_1",
                msg = "小学同学群突然吵起来了，惊天大瓜！",
                choices = {
                    { label = "前排快细说", me = "快讲两句，我买好瓜子听着呢", reply = "两个当年同桌因为借钱十块翻脸", trust = 4, mood = 5 },
                    { label = "群早屏蔽啦", me = "那群早就屏蔽，天天晒娃广告", reply = "算你聪明，看半天都是鸡毛蒜皮", trust = 3, mood = 3 },
                    { label = "忙着没空听", me = "今天手头没空看群，先干活", reply = "行，等你闲下来我直接语音总结", trust = 2, mood = 1 },
                },
            },
            {
                id = "al_2",
                msg = "我妈老问我啥时候买房，烦得要死",
                choices = {
                    { label = "别太焦虑呀", me = "咱这一步步攒总比乱背债稳", reply = "还是你会劝人，聊两句顺心多", trust = 5, mood = 4 },
                    { label = "以后带飞你", me = "你就说兄弟正努力，以后好着呢", reply = "借你吉言！将来带老街坊发财", trust = 4, mood = 5 },
                    { label = "别往心里去", me = "听听就行别往心里去影响心情", reply = "对，我转身去喝杯冰美式消消气", trust = 3, mood = 3 },
                },
            },
            {
                id = "al_3",
                msg = "看见一只巨肥橘猫卡在小区栏杆里哈哈哈",
                choices = {
                    { label = "平时蹭烤肠", me = "小区大爷大妈肯定天天喂烤肠", reply = "可不，刚才保安拿油抹半天才出来", trust = 4, mood = 6 },
                    { label = "太有画面感", me = "橘猫界一贯宗旨十只里面九个胖", reply = "对对对！走道肚子都擦地皮", trust = 4, mood = 5 },
                    { label = "替我摸猫头", me = "我这会忙着呢，替我摸两下猫头", reply = "摸啦，人家还嫌弃哼了一声", trust = 2, mood = 3 },
                },
            },
            {
                id = "al_4",
                msg = "周末要不要一起找几个人玩桌游放松？",
                choices = {
                    { label = "有空凑一局", me = "好主意，总盯屏幕都快成木头人", reply = "那约好下周选个清闲晚上", trust = 4, mood = 4 },
                    { label = "没空老呆着", me = "这两天实在抽不出半天整时间", reply = "没事，等你有闲了再一起约", trust = 2, mood = 1 },
                    { label = "带胖子一起", me = "把胖子拉上气氛绝对炒得热乎", reply = "哈哈必须有他，玩狼人杀贼搞笑", trust = 4, mood = 5 },
                },
            },
        },
        idleTopics = {
            { label = "问街坊近况", me = "咱们老巷子最近拆迁风声真假的", reply = "听着又是传言，门面房稳着呢", trust = 3, mood = 3 },
            { label = "聊下饭新剧", me = "最近有啥下饭好剧推荐两部不", reply = "刚看个悬疑短剧反转挺过瘾的", trust = 2, mood = 4 },
            { label = "提醒多添衣", me = "换季早晚凉，坐班别忘了添衣", reply = "知道啦，你网吧空调也别开太冷", trust = 3, mood = 3 },
        },
    },
    life_dazhi = {
        id = "life_dazhi",
        name = "球友大志",
        shortName = "大志",
        role = "篮球球友 · 健身狂",
        portrait = "ui_hd/portraits/life_07.png",
        initTrust = 14,
        greeting = "天天坐电脑前别驼背了，得空来场半场！",
        pings = {
            {
                id = "dz_1",
                msg = "晚七点体育场三缺一，来投几个三分不？",
                choices = {
                    { label = "有空去出汗", me = "这两天找个傍晚过来流身汗", reply = "随时欢迎！穿双防滑点球鞋", trust = 4, mood = 4 },
                    { label = "没空正搬砖", me = "这阵太忙真没空上场，替我投", reply = "成，你稳住精力别太累颈椎", trust = 2, mood = 1 },
                    { label = "多喝盐汽水", me = "刚打完多补水，别一下喝冰的", reply = "专业！还是哥们细心提醒我", trust = 4, mood = 3 },
                },
            },
            {
                id = "dz_2",
                msg = "刚在球场看到个大叔勾手十连中，太狠了",
                choices = {
                    { label = "大爷扫地僧", me = "公园球场的大爷从来不能小瞧", reply = "是啊，把几个体育生都给投服了", trust = 4, mood = 4 },
                    { label = "改天去偷师", me = "回头有空去请大爷教两手勾手", reply = "我帮你占好场子，咱俩一起练", trust = 4, mood = 5 },
                    { label = "先忙不看球", me = "手头还有一单，回头再唠球事", reply = "行你先挣大钱，有闲了联系", trust = 2, mood = 1 },
                },
            },
            {
                id = "dz_3",
                msg = "久坐脖子疼的话每小时站起来扭十下",
                choices = {
                    { label = "确实该活动", me = "坐久了肩膀发紧，这就起来晃晃", reply = "坚持两周比去按摩管用得多", trust = 5, mood = 4 },
                    { label = "谢哥们提醒", me = "谢了兄弟，多亏你时常盯我一把", reply = "哥们间客气啥，身体才是本钱", trust = 4, mood = 4 },
                    { label = "忙完去拉伸", me = "等下机清完桌一定站起来拉会儿", reply = "说话算话啊，别又一坐五小时", trust = 3, mood = 2 },
                },
            },
            {
                id = "dz_4",
                msg = "明天周六约夜跑五公里要不要带一个？",
                choices = {
                    { label = "陪跑三公里", me = "五公里撑不住，跑三公里陪你", reply = "起步三公里够意思了，等你消息", trust = 4, mood = 4 },
                    { label = "夜里没空跑", me = "夜里得赶黄金档订单，真没空跑", reply = "明白，注意少喝功能饮料熬狠了", trust = 2, mood = 1 },
                    { label = "跑完喝辣汤", me = "跑完早起去喝口胡辣汤才带劲", reply = "哈哈这动机很真实，我请油条", trust = 4, mood = 5 },
                },
            },
        },
        idleTopics = {
            { label = "问球赛胜率", me = "上周街球赛你们那队拿第几了", reply = "拿了个季军，赢两箱运动饮料", trust = 3, mood = 4 },
            { label = "问肩颈放松", me = "久坐盯屏幕脖子僵咋快速放松", reply = "双手十指交叉上举拉伸十秒很灵", trust = 3, mood = 3 },
            { label = "约吃烤鸡腿", me = "练完陪我吃顿去皮照烧大鸡腿", reply = "加个水煮蛋，高蛋白正经搭配", trust = 2, mood = 3 },
        },
    },
    life_fangdong = {
        id = "life_fangdong",
        name = "房东王姨",
        shortName = "王姨",
        role = "热心老房东 · 煮饺子",
        portrait = "ui_hd/portraits/life_08.png",
        initTrust = 18,
        greeting = "小伙子外面拼别饿着，天凉了多盖被子",
        pings = {
            {
                id = "fd_1",
                msg = "下午刚包好韭菜猪肉饺，路过楼下来吃？",
                choices = {
                    { label = "马上谢王姨", me = "王姨包的手工饺太香，留碗汤", reply = "稳着点路不急，锅里一直热着", trust = 5, mood = 6 },
                    { label = "正忙走不开", me = "今晚忙着赶单没空回来，姨多吃", reply = "行，我拿保鲜盒装好放门卫室", trust = 3, mood = 3 },
                    { label = "蘸蒜泥陈醋", me = "姨给我备半碟蒜泥醋最下饭", reply = "早剥好蒜捣碎啦，孩子嘴真刁", trust = 5, mood = 5 },
                },
            },
            {
                id = "fd_2",
                msg = "明天说降温十度，薄外套可扛不住风",
                choices = {
                    { label = "明早套卫衣", me = "谢谢王姨提醒，出门一定套厚点", reply = "外头拼最怕感冒，看病又花钱", trust = 4, mood = 4 },
                    { label = "网吧里暖和", me = "网吧里倒挺暖和，路上我穿严实", reply = "夜里出门风硬，包好领子准没错", trust = 4, mood = 4 },
                    { label = "姨您也保重", me = "王姨自己早起买菜也穿厚实点", reply = "哎，听你这话心里热乎得很", trust = 5, mood = 5 },
                },
            },
            {
                id = "fd_3",
                msg = "听说极速网吧老王年纪大了打算找接班？",
                choices = {
                    { label = "正攒钱入股", me = "我还真在攒本钱想入个股试试", reply = "小伙子有志气！实在肯干准能成", trust = 5, mood = 5 },
                    { label = "先稳吃饭钱", me = "先踏实挣点安稳钱再看大机会", reply = "踏实好，不急功近利慢慢来", trust = 4, mood = 3 },
                    { label = "忙着没打听", me = "没怎么多问，先把眼下干活弄稳", reply = "挺好，稳扎稳打比啥都实在", trust = 3, mood = 2 },
                },
            },
            {
                id = "fd_4",
                msg = "家里晾了一袋自晒红薯干，改天给你带",
                choices = {
                    { label = "熬夜正好垫", me = "红薯干耐嚼，夜里搬砖正好垫口", reply = "明早下楼放桌边，吃完了再拿", trust = 5, mood = 5 },
                    { label = "姨留自己吃", me = "您留着和孙子一块当零嘴吃呗", reply = "家里多着呢，年轻孩子在外不容易", trust = 4, mood = 4 },
                    { label = "闲了来看您", me = "等这阵忙完拎盒水果上去看您", reply = "买啥东西乱花钱，人过来聊天就行", trust = 5, mood = 5 },
                },
            },
        },
        idleTopics = {
            { label = "问候身体好", me = "王姨最近膝盖逢阴天还酸不酸", reply = "按你教的热水袋敷好多了，没事", trust = 3, mood = 3 },
            { label = "聊小区菜价", me = "最近菜市场排骨和青菜便宜没", reply = "早市青菜两块多挺水灵，别光吃泡面", trust = 2, mood = 3 },
            { label = "汇报近况好", me = "我在外面都挺好的，没少吃热饭", reply = "那就好，年轻人稳着来别太熬身子", trust = 3, mood = 4 },
        },
    },
}

function LifeFriends.Get(fid)
    return LifeFriends.DATA[fid]
end

function LifeFriends.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.lifeFriends = s.p1.lifeFriends or {}
    local curDay = math.max(1, math.floor(s.day or 1))
    for idx, fid in ipairs(LifeFriends.ORDER) do
        local cfg = LifeFriends.DATA[fid]
        local rec = s.p1.lifeFriends[fid]
        if not rec then
            rec = {
                added = true,
                trust = cfg.initTrust or 15,
                unread = false,
                pendingPing = nil,
                nextPingDay = 2 + ((idx - 1) % 2),
                lastChatDay = 0,
                usedPings = {},
                lastGiftDay = 0,
            }
            s.p1.lifeFriends[fid] = rec
        else
            if rec.added == nil then rec.added = true end
            rec.trust = rec.trust or cfg.initTrust or 15
            rec.usedPings = rec.usedPings or {}
            rec.nextPingDay = rec.nextPingDay or (curDay + 1)
            rec.lastChatDay = rec.lastChatDay or 0
            rec.lastGiftDay = rec.lastGiftDay or 0
        end
        QQBus.Ensure(s)
        local logs = s.p1.phoneLogs["life_" .. fid]
        if not logs or #logs == 0 then
            QQBus.AppendLog(s, "life_" .. fid, "npc", "「" .. cfg.greeting .. "」")
        end
    end
    return s.p1.lifeFriends
end

function LifeFriends.HasUnread(s)
    local lfMap = s and s.p1 and s.p1.lifeFriends
    if not lfMap then return false end
    for _, fid in ipairs(LifeFriends.ORDER) do
        local rec = lfMap[fid]
        if rec and rec.unread == true then
            return true
        end
    end
    return false
end

function LifeFriends.MarkRead(s, fid)
    local lfMap = LifeFriends.Ensure(s)
    local rec = lfMap and lfMap[fid]
    if rec then
        rec.unread = false
    end
end

function LifeFriends.TickProactive(s, rng)
    if not s or s.phase ~= 1 or not s.p1 then return 0 end
    if (s.day or 1) < 2 or not s.p1.hasEverBooted or (s.tutorialStep or 0) > 0 then
        return 0
    end
    local lfMap = LifeFriends.Ensure(s)
    local curDay = math.max(1, math.floor(s.day or 1))
    local candidates = {}
    for _, fid in ipairs(LifeFriends.ORDER) do
        local rec = lfMap[fid]
        if rec and rec.added and not rec.unread and not rec.pendingPing and (rec.nextPingDay or 2) <= curDay then
            candidates[#candidates + 1] = fid
        end
    end
    if #candidates == 0 then return 0 end
    local sent = 0
    local maxSend = math.min(2, #candidates)
    for k = 1, maxSend do
        local pickPos = rng and rng:Int(1, #candidates) or 1
        local fid = table.remove(candidates, pickPos)
        local cfg = LifeFriends.DATA[fid]
        local rec = lfMap[fid]
        local pings = (cfg and cfg.pings) or {}
        if #pings > 0 then
            local unused = {}
            for pi = 1, #pings do
                if not rec.usedPings[pi] then unused[#unused + 1] = pi end
            end
            if #unused == 0 then
                rec.usedPings = {}
                for pi = 1, #pings do unused[#unused + 1] = pi end
            end
            local pIdx = unused[rng and rng:Int(1, #unused) or 1] or 1
            rec.usedPings[pIdx] = true
            local pObj = pings[pIdx]
            rec.pendingPing = { pingIdx = pIdx, day = curDay }
            rec.unread = true
            rec.nextPingDay = curDay + (rng and rng:Int(1, 2) or 2)
            QQBus.AppendLog(s, "life_" .. fid, "npc", "「" .. pObj.msg .. "」")
            sent = sent + 1
        end
    end
    return sent
end

function LifeFriends.ReplyPing(s, fid, choiceIdx, rng)
    local lfMap = LifeFriends.Ensure(s)
    local cfg = LifeFriends.DATA[fid]
    local rec = lfMap and lfMap[fid]
    if not cfg or not rec or not rec.pendingPing then return false end
    local pObj = cfg.pings and cfg.pings[rec.pendingPing.pingIdx]
    local ch = pObj and pObj.choices and pObj.choices[choiceIdx or 1]
    if not ch then return false end

    QQBus.RecordPlayerContact(s, "life:" .. fid)
    QQBus.AppendLog(s, "life_" .. fid, "me", "「" .. ch.me .. "」")
    QQBus.AppendLog(s, "life_" .. fid, "npc", "「" .. ch.reply .. "」")
    rec.pendingPing = nil
    rec.unread = false

    local trGain = math.max(1, math.floor((ch.trust or 3) * Skills.TrustGainMul(s) + 0.5))
    rec.trust = State.Clamp((rec.trust or 15) + trGain, 0, 100)
    if ch.mood and ch.mood > 0 then
        Needs.ApplyFx(s, { mo = ch.mood })
    end

    local curDay = math.max(1, math.floor(s.day or 1))
    if rec.trust >= 35 and (curDay - (rec.lastGiftDay or 0)) >= 4 and rng and rng:Next() < 0.28 then
        rec.lastGiftDay = curDay
        local gift = rng:Int(8, 22)
        s.cash = (s.cash or 0) + gift
        State.RecordIncome(s, gift, "other")
        QQBus.AppendLog(s, "life_" .. fid, "sys", string.format("%s顺手给你发了个小红包 ¥%d", cfg.name, gift))
        State.Float("+¥" .. gift, "amber")
        State.Toast(string.format("%s塞来红包 +¥%d（好感+%d）", cfg.shortName or cfg.name, gift, trGain))
    else
        State.Toast(string.format("%s回复了你（好感+%d）", cfg.shortName or cfg.name, trGain))
    end

    Audio.Play("wb_click")
    State.AddDailyStat(s, "qqChats", 1)
    State.Bump(s)
    return true
end

function LifeFriends.DismissPing(s, fid)
    local lfMap = LifeFriends.Ensure(s)
    local rec = lfMap and lfMap[fid]
    if not rec then return false end
    rec.unread = false
    rec.pendingPing = nil
    State.Bump(s)
    return true
end

function LifeFriends.SendCasualChat(s, fid, topicIdx)
    local lfMap = LifeFriends.Ensure(s)
    local cfg = LifeFriends.DATA[fid]
    local rec = lfMap and lfMap[fid]
    if not cfg or not rec then return false end
    local curDay = math.max(1, math.floor(s.day or 1))
    if (rec.lastChatDay or 0) == curDay then
        State.Toast("今天已经跟" .. (cfg.shortName or cfg.name) .. "聊过啦")
        return false
    end
    local ch = cfg.idleTopics and cfg.idleTopics[topicIdx or 1]
    if not ch then return false end

    rec.lastChatDay = curDay
    rec.unread = false
    QQBus.RecordPlayerContact(s, "life:" .. fid)
    QQBus.AppendLog(s, "life_" .. fid, "me", "「" .. ch.me .. "」")
    QQBus.AppendLog(s, "life_" .. fid, "npc", "「" .. ch.reply .. "」")

    local trGain = math.max(1, math.floor((ch.trust or 3) * Skills.TrustGainMul(s) + 0.5))
    rec.trust = State.Clamp((rec.trust or 15) + trGain, 0, 100)
    if ch.mood and ch.mood > 0 then
        Needs.ApplyFx(s, { mo = ch.mood })
    end
    Audio.Play("wb_click")
    State.AddDailyStat(s, "qqChats", 1)
    State.Toast(string.format("%s好感+%d · 心情+%d", cfg.shortName or cfg.name, trGain, ch.mood or 3))
    State.Bump(s)
    return true
end

return LifeFriends
