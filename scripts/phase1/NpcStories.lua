-- ============================================================================
-- NpcStories: C3 五条核心 NPC 剧情线 + 10日不重样闲聊 + 16段状态化妈妈来电 + 结局后日谈
-- ============================================================================
local State = require("core/State")

local NpcStories = {}

function NpcStories.Ensure(s)
    if not s then return nil end
    if type(s.story) ~= "table" then
        s.story = { flags = {}, seenNodes = {}, seenChats = {}, momSeen = {}, lastMomDay = 0 }
    end
    local st = s.story
    st.flags = st.flags or {}
    st.seenNodes = st.seenNodes or {}
    st.seenChats = st.seenChats or {}
    st.momSeen = st.momSeen or {}
    st.lastMomDay = tonumber(st.lastMomDay) or 0
    return st
end

-- 5 位核心角色剧情节点（全口语精简 <=20 字，无小说旁白）
NpcStories.NODES = {
    laoli = {
        {
            id = "laoli_n1", minDay = 2, minTrust = 0,
            npcLine = "兄弟，手头差 ¥100 凑房租，过三天准还！",
            choices = {
                { text = "二话不说借¥100", reply = "“够意思！回头有肥单先招呼你。”", cost = 100, trustDelta = 8, fx = { mo = 5 }, storyFlag = "laoli_lent" },
                { text = "我也紧，只够吃面", reply = "“成，理解理解，各自熬着吧。”", trustDelta = -2, fx = { mo = 0 }, storyFlag = "laoli_refused" },
            },
        },
        {
            id = "laoli_n2", minDay = 5, reqFlag = "laoli_lent",
            npcLine = "连本带利还你 ¥120，外加一条急单门路！",
            choices = {
                { text = "收下还钱记下情报", reply = "“言而有信！盘下工作室记得叫老哥！”", trustDelta = 8, fx = { cash = 120, mo = 6 }, storyFlag = "laoli_repaid" },
                { text = "服务费免了留着喝水", reply = "“你这小伙交定了！”（只收回¥100）", trustDelta = 12, fx = { cash = 100, mo = 8, fame = 2 }, storyFlag = "laoli_repaid" },
            },
        },
        {
            id = "laoli_n2_alt", minDay = 5, reqFlag = "laoli_refused",
            npcLine = "又在门口蹲零工碰上了，这阵混得不大顺。",
            choices = {
                { text = "递瓶水让他进大厅坐", reply = "“谢了兄弟，混口饭真不容易。”", trustDelta = 5, fx = { mo = 4 }, storyFlag = "laoli_met_again" },
                { text = "点头继续赶自己进度", reply = "老李摆摆手转身去忙零活了。", trustDelta = 0, fx = { mo = 0 }, storyFlag = "laoli_met_again" },
            },
        },
        {
            id = "laoli_n3", minDay = 9, minTrust = 20,
            npcLine = "年纪大了熬不动夜班，真想找个稳当去处。",
            choices = {
                { text = "以后进我工作室当副手", reply = "“一言为定！看场找单我全包！”", trustDelta = 10, fx = { mo = 6 }, storyFlag = "laoli_hired" },
                { text = "劝他回老家跟妻儿团圆", reply = "“听你劝，熬完这阵就买票回家。”", trustDelta = 8, fx = { mo = 5, fame = 2 }, storyFlag = "laoli_home" },
            },
        },
    },
    xiaoliu = {
        {
            id = "liu_n1", minDay = 2, minTrust = 0,
            npcLine = "替我顶夜班，先记住查身份证和防断电两条！",
            choices = {
                { text = "拿出本子认真记下", reply = "“有心！熟了把吧台钥匙分你半把。”", trustDelta = 8, fx = { mo = 4 }, storyFlag = "liu_taught" },
                { text = "递支冰红茶拉近乎", reply = "“上道，夜里巡场多罩着你。”", trustDelta = 6, fx = { mo = 4 }, storyFlag = "liu_taught" },
            },
        },
        {
            id = "liu_n2", minDay = 6, minTrust = 25,
            npcLine = "我夜里在背网络工程考纲，想考个证拼一把！",
            choices = {
                { text = "鼓励先考证留店管线", reply = "“有你这话不慌！以后全店升万兆。”", trustDelta = 8, fx = { mo = 6 }, storyFlag = "liu_cert" },
                { text = "支持他去大城市闯两年", reply = "“等我攒够路费就北上见世面！”", trustDelta = 6, fx = { mo = 4 }, storyFlag = "liu_roam" },
            },
        },
        {
            id = "liu_n3", minDay = 10, minCh = 3,
            npcLine = "听说你要入股接手极速，下一步算我一个不？",
            choices = {
                { text = "留下来给我当正职店长", reply = "“妥！我哪都不去，把夜班替你守死！”", trustDelta = 10, fx = { mo = 8 }, storyFlag = "liu_stay" },
                { text = "放手祝他独立奔前程", reply = "“谢栽培，成架构师了常来喝茶！”", trustDelta = 6, fx = { mo = 5 }, storyFlag = "liu_depart" },
            },
        },
    },
    suwanqing = {
        {
            id = "sq_n1", minDay = 2, minTrust = 0,
            npcLine = "白天算水吧账，夜里我还抽空刷专升本真题。",
            choices = {
                { text = "原来晚晴姐这么拼！佩服", reply = "“各自加油呗，一面熬夜一面攒明天。”", trustDelta = 8, fx = { mo = 5 }, storyFlag = "sq_know" },
                { text = "夸她收银快准从不出错", reply = "“老王店里半本账全靠我撑着呢~”", trustDelta = 6, fx = { mo = 4 }, storyFlag = "sq_praised" },
            },
        },
        {
            id = "sq_n2", minDay = 6, minTrust = 35,
            npcLine = "糟了，晚高峰 POS 机对不上 ¥200 差额！",
            choices = {
                { text = "陪她翻流水逐笔核对(精-6)", reply = "找回两笔漏扫单！“太谢谢你啦…”", trustDelta = 12, fx = { en = -6, mo = 8 }, storyFlag = "sq_helped" },
                { text = "先借 ¥50 帮先垫上稳老王", reply = "“月底我立马双倍还你，记一辈人情！”", cost = 50, trustDelta = 10, fx = { mo = 6 }, storyFlag = "sq_covered" },
            },
        },
        {
            id = "sq_n3", minDay = 11, minTrust = 55,
            npcLine = "等真盘下极速那天，你打算怎么安排老前台？",
            choices = {
                { text = "留你管财务和吧台分红", reply = "“只要是你当家，姐就留下来陪店！”", trustDelta = 10, fx = { mo = 10 }, storyFlag = "sq_partner" },
                { text = "真想深造考试我全力支持", reply = "“谢体谅…开张那天一定回来剪彩！”", trustDelta = 8, fx = { mo = 6 }, storyFlag = "sq_dream" },
            },
        },
    },
    ajie = {
        {
            id = "ajie_n1", minDay = 2, minTrust = 0,
            npcLine = "这批代肝熟起来了，跟我练成双排王牌不？",
            choices = {
                { text = "练！稳赚双排口碑", reply = "“爽快！有好本好单我第一个喊你。”", trustDelta = 8, fx = { mo = 5 }, storyFlag = "ajie_duo" },
                { text = "先各自稳产别拖节奏", reply = "“行，各自打磨手速照样顶。”", trustDelta = 4, fx = { mo = 3 }, storyFlag = "ajie_steady" },
            },
        },
        {
            id = "ajie_n2", minDay = 7, minTrust = 35,
            npcLine = "家里催回厂里拧螺丝，可我真想打一次城市赛…",
            choices = {
                { text = "支持拼一届城市赛拿成绩", reply = "“有你撑腰，我今年打进四强给你看！”", trustDelta = 10, fx = { mo = 8 }, storyFlag = "ajie_esports" },
                { text = "劝他先靠搬砖稳住生活本", reply = "“也是，兜里有底气才敢谈梦想。”", trustDelta = 6, fx = { mo = 4 }, storyFlag = "ajie_safe" },
            },
        },
        {
            id = "ajie_n3", minDay = 12, minTrust = 50,
            npcLine = "真要建战队或带搬砖大团，你选我干哪块？",
            choices = {
                { text = "当我战队首发打城市赛", reply = "“冠军奖杯一定替你抬进咱店！”", trustDelta = 10, fx = { mo = 8 }, storyFlag = "ajie_pro" },
                { text = "带大厅代肝组做稳现金流", reply = "“有我在一天，手速大团永不散伙。”", trustDelta = 8, fx = { mo = 5 }, storyFlag = "ajie_lead" },
            },
        },
    },
}

-- 每位常互动 NPC 10 条互不重复闲聊（均 <=20 字）
NpcStories.DAILY_CHATS = {
    suwanqing = {
        { npcLine = "眼皮打架了没？刷图别忘看卡里余额。", choices = { { text = "谢姐提醒！帮理桌面", reply = "卡里多留点底，省得打BOSS突然黑屏。", trustDelta = 5, fx = { mo = 4 } }, { text = "问晚晴推荐哪个区", reply = "大厅省钱，稳帧加产早点换电竞区。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "几点了还泡机房？少啃泡面多喝热汤。", choices = { { text = "有姐盯着踏实多啦", reply = "好感50打9折、65充卡加赠15%网费！", trustDelta = 6, fx = { mo = 5 } }, { text = "夸她热饭手艺喷香", reply = "给熟客专门留的火候蛋，可不白给。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "老王刚才又在吧台核上个月电费单。", choices = { { text = "真想早点攒钱入股", reply = "持股10%免网费，达30%就能进管理层啦。", trustDelta = 6, fx = { mo = 5 } }, { text = "帮吧台擦擦玻璃柜", reply = "手脚真麻利，绝对能省半个帮工。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "刚有迷糊大叔把身份证忘读卡器上了。", choices = { { text = "快帮喊住退还人家", reply = "多亏眼尖，不然人家赶车就麻烦了。", trustDelta = 6, fx = { mo = 5, fame = 1 } }, { text = "顺手提醒大伙看包", reply = "夜深人多确实得常提醒几句。", trustDelta = 4, fx = { mo = 3 } } } },
        { npcLine = "新到两箱冰柠檬茶，要不要带瓶回去？", choices = { { text = "好感攒够直接蹭一口", reply = "少贫嘴，注意别熬到精力见底哦。", trustDelta = 5, fx = { mo = 5 } }, { text = "聊起今晚包夜人数", reply = "今晚电竞区快满座了，夜班挺忙。", trustDelta = 4, fx = { mo = 3 } } } },
        { npcLine = "对门又换灯箱，整条街就咱家灯光最暖。", choices = { { text = "极速胜在老客有人情", reply = "以后换你装修，一定把这份暖意留住。", trustDelta = 6, fx = { mo = 6 } }, { text = "打听对手那边定价", reply = "听熟客说那家贵两块还禁自带水。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "最近好几个大红藏品都在大厅传开了！", choices = { { text = "运气加手速一起发力", reply = "珍宝大红别急着卖，等高行情日再出。", trustDelta = 5, fx = { mo = 5 } }, { text = "改天请吧台吃夜宵", reply = "当上股东请全店喝奶茶才叫派头！", trustDelta = 6, fx = { mo = 5 } } } },
        { npcLine = "专升本英语单词我背完第三轮啦~", choices = { { text = "祝晚晴姐逢考必过", reply = "谢吉言！你也先攒破五万再冲连锁。", trustDelta = 6, fx = { mo = 6 } }, { text = "交流几句熬夜护眼法", reply = "少揉眼睛多眨眼，两小时起身走两步。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "雨夜湿冷冷的，门口风灌进来好凉。", choices = { { text = "帮忙把门帘挂严实", reply = "细心多啦，大厅一下暖和好几度。", trustDelta = 6, fx = { mo = 5 } }, { text = "递杯热白开给晚晴", reply = "心里暖呼呼的，谢谢你啦。", trustDelta = 6, fx = { mo = 6 } } } },
        { npcLine = "总见你准时结账不拖欠，挺佩服的。", choices = { { text = "踏实赚钱才稳当翻身", reply = "等你当大老板，姐做你最铁的合伙人！", trustDelta = 7, fx = { mo = 6 } }, { text = "互相鼓励早日上岸", reply = "都会越来越好的，加油！", trustDelta = 5, fx = { mo = 5 } } } },
    },
    ajie = {
        { npcLine = "大厅老机别开高画质，稳 60 帧最要紧。", choices = { { text = "杰哥经验就是实在", reply = "稳搬全图！好感45喊我双排加25%产金。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "今早无色行情稳中有升，多盯出金点。", choices = { { text = "谢报信！去市场瞅瞅", reply = "高抛低吸比瞎点快得多。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "刚才抢大红差点没撤出来，手心全是汗。", choices = { { text = "贪刀是摸金大忌啊", reply = "半装稳赢局其实比瞎莽赚得多。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "街口新开家猪脚饭，加蛋才 ¥13。", choices = { { text = "收工一起整一份", reply = "搬完这三波咱就去打牙祭！", trustDelta = 5, fx = { mo = 5 } } } },
        { npcLine = "刚练出切屏快捷键，手速又快 15%。", choices = { { text = "求教键位配置方案", reply = "重点先清桌面垃圾，别让机子卡顿。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "昨儿飞姐群里一口气甩了五张包赔大单！", choices = { { text = "真肥，够吃好几天", reply = "高胜率接急单比傻刷图来钱快。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "我妈昨晚又问我啥时候回家考编。", choices = { { text = "先靠双手攒出底气", reply = "每月能往家寄钱，腰杆就硬三分。", trustDelta = 6, fx = { mo = 5 } } } },
        { npcLine = "隔壁小伙居然一发摸出颗非洲之心！", choices = { { text = "迟早咱图鉴也能全亮", reply = "集5种大红能拿网吧奖杯呢，冲！", trustDelta = 5, fx = { mo = 5 } } } },
        { npcLine = "WASD 键帽都磨包浆了，想换机械轴。", choices = { { text = "咸鱼淘货碰碰好物", reply = "我也常在闲置捡漏半价新轴体。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "这阵多亏搭手，咱哥俩算大厅双煞啦！", choices = { { text = "开大店还找你带队", reply = "一言为定！随叫随到。", trustDelta = 6, fx = { mo = 6 } } } },
    },
    dapeng = {
        { npcLine = "嘘——听声辨位呢！楼下有人踩水声。", choices = { { text = "大鹏哥这耳朵绝了", reply = "跑刀就靠耳朵和见好就收的胆识！", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "今儿撤离点人杂，先用半装探水。", choices = { { text = "懂了，分段配装稳", reply = "满配局虽猛，得兜里有底仓再上！", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "藏品袋囤了两块金条，等破 1.6x 再出。", choices = { { text = "囤红等高溢价血赚", reply = "高溢价日甩一张顶三天辛苦活。", trustDelta = 5, fx = { mo = 5 } } } },
        { npcLine = "昨晚通宵忘关麦，打呼全队听见了…", choices = { { text = "哈哈哈社死名场面", reply = "快别笑，今天必须去包厢睡整觉！", trustDelta = 5, fx = { mo = 6 } } } },
        { npcLine = "换 144Hz 鼠标垫甩枪丝滑好多。", choices = { { text = "外设到位效率立涨", reply = "赚到第一桶金先把生产力换上来。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "听说对门网吧这周末要搞试玩打折？", choices = { { text = "咱不虚，口碑摆在这", reply = "我就爱待在极速这种熟客圈里。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "上次你那手沙城连招跟谁学的？挺秀。", choices = { { text = "亲自上手摸的手感", reply = "手操两波比纯挂机带感一百倍！", trustDelta = 5, fx = { mo = 5 } } } },
        { npcLine = "多备两瓶能量饮，冲撤离点精神不能垮。", choices = { { text = "注意健康别猛灌", reply = "行，干完这单就去洗脸歇会儿。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "昨儿凑齐五种大红摆件，看着就舒坦！", choices = { { text = "桌上还会亮出金奖杯", reply = "全网吧数咱桌上那个金杯最亮。", trustDelta = 5, fx = { mo = 5 } } } },
        { npcLine = "哪天成二老板了，大厅给哥留个跑刀角！", choices = { { text = "一定留专属电竞座", reply = "够意思！回头拉一车熟客充年卡。", trustDelta = 6, fx = { mo = 6 } } } },
    },
    xiaoya = {
        { npcLine = "今儿开麦状态超稳，连赢四把收打赏~", choices = { { text = "小雅声音稳人脉广", reply = "心情高开麦特别吸粉，保持心情喔！", trustDelta = 5, fx = { mo = 5 } } } },
        { npcLine = "飞姐刚在群里喊缺急单救场，快瞅 企聊。", choices = { { text = "谢通报！马上去抢", reply = "胜率高了就敢接高额包赔单啦。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "电竞区这批新降噪耳麦隔音真心不错。", choices = { { text = "我也准备凑一套外设", reply = "降噪麦能加速涨粉，连麦党必入。", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "榜一大哥豪哥今晚说不定来巡房哦~", choices = { { text = "提前把直播心情调满", reply = "稳住别冷场，豪哥开心刷大火箭！", trustDelta = 5, fx = { mo = 5 } } } },
        { npcLine = "刚被嘴臭路人破防，真想把耳机甩了。", choices = { { text = "请她喝瓶冰奶消消气", reply = "谢谢~ 陪完这波咱去吃烤冷面。", trustDelta = 6, fx = { mo = 6 } } } },
        { npcLine = "周末城市女队拉练，来凑局陪练吗？", choices = { { text = "随时捧场顺便练配合", reply = "就喜欢你这种手稳不抢话的搭档。", trustDelta = 5, fx = { mo = 5 } } } },
        { npcLine = "刚刚看你在论坛发闲置贴被秒拍了？", choices = { { text = "验货熟手了不会看走眼", reply = "会淘还会卖才是真本事！", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "熬夜久了头发油，中场得洗洗再来。", choices = { { text = "清洁度低确实掉效率", reply = "体体面面搬砖才能走得长远~", trustDelta = 5, fx = { mo = 4 } } } },
        { npcLine = "听说你已经开始认购极速股份啦？", choices = { { text = "还在攒，离大老板远着", reply = "先拿10%免网费，30%接管管事滚雪球！", trustDelta = 5, fx = { mo = 5 } } } },
        { npcLine = "不管搬砖开店，都要当网吧技术担当！", choices = { { text = "合作愉快一路顺风", reply = "干杯~ 下局继续连胜！", trustDelta = 6, fx = { mo = 6 } } } },
    },
}

-- 妈妈 16 段状态感知来电（全句 <=20 字，按玩家状态智能匹配且绝不重复）
NpcStories.MOM_CALLS = {
    { id = "mom_low_cash", cond = function(s) return (s.cash or 0) < 150 end,
      opener = "手头紧吧？绿泡泡留了 ¥200，别饿着。",
      choices = {
          { text = "妈够花！正跑熟单呢", meReply = "账上留着活钱呢，马上周转上来！", momReply = "有骨气！但饿了别省热乎饭。" },
          { text = "交完网费稳着来就好", meReply = "先跑大厅稳单，很快缓过来！", momReply = "别乱借钱，不行回家歇几天。" },
      } },
    { id = "mom_low_health", cond = function(s) return s.p1 and s.p1.st and (s.p1.st.he or 80) < 55 end,
      opener = "声音咋这么哑？又连熬通宵没睡吧！",
      choices = {
          { text = "今晚去宾馆睡整觉", meReply = "听您的，下机就去补觉洗热水澡。", momReply = "这还差不多！记得喝杯热牛奶。" },
          { text = "收尾这单马上去休息", meReply = "绝不拿身体拼命，放心吧！", momReply = "记住说的话，明早视频查岗！" },
      } },
    { id = "mom_first_remit", cond = function(s) return (s.p1 and s.p1.totalSentMom or 0) > 0 end,
      opener = "收到你寄的钱了！你爸偷乐好久呢。",
      choices = {
          { text = "赚大了给您俩添新衣", meReply = "等盘下店一定接您和爸过来逛！", momReply = "妈不图钱，留好本金干正经事！" },
          { text = "爸腰疼记得买膏药贴", meReply = "别替我省，家里吃好喝好我有劲！", momReply = "好好好，顾好自己我们就安稳。" },
      } },
    { id = "mom_pandian", cond = function(s) return (s.chapter or 0) >= 4 or (s.pandian and (s.pandian.sharePct or 0) >= 10) end,
      opener = "真入股管起网吧了？和气生财讲规矩。",
      choices = {
          { text = "做正经买卖最重口碑", meReply = "证照全货色正，老客员工都顾着！", momReply = "图长远，人心稳比啥都强。" },
          { text = "还在攒股份冲控股呢", meReply = "拿稳极速这一家，再一步步往外扩！", momReply = "稳扎稳打好！妈给你祈福顺利。" },
      } },
    { id = "mom_phase2", cond = function(s) return s.phase == 2 end,
      opener = "当老板忙坏了吧？按点吃饭别只喝凉的！",
      choices = {
          { text = "店里正轨啦营收稳", meReply = "有晚晴和小刘搭手，比从前轻松多！", momReply = "懂用人就是好老板，回来炖鸡汤。" },
          { text = "街对门正抢客，盯紧呢", meReply = "升级机器护口碑，绝不瞎降价！", momReply = "生意场难免磕绊，沉住气应对。" },
      } },
    { id = "mom_night", cond = function(s) return s.p1 and s.p1.nightShift and (s.p1.nightShift.totalDone or 0) > 0 end,
      opener = "夜里帮店顶班注意安全，远离醉酒客。",
      choices = {
          { text = "有监控呢，我有分寸", meReply = "咱按制度说话，从不跟人硬碰硬！", momReply = "机灵点好，平安比啥都贵重。" },
          { text = "免包夜还顺便学管店", meReply = "也算替自己将来开店攒经验！", momReply = "有脑子！白班记得补够觉啊。" },
      } },
    { id = "mom_d1", opener = "冬至啦！南城吃不到饺子也记得买碗吃。", choices = { { text = "今晚下楼吃碗热饺子", meReply = "加醋加蒜，吃出老家味儿！", momReply = "热汤热面才暖胃，别凑合。" }, { text = "忙完这单点份热饺子", meReply = "趁热吃完继续回店盯单！", momReply = "嗯，比啃干饼子强多啦。" } } },
    { id = "mom_d2", opener = "邻居大婶总问你在外头做啥大事呢！", choices = { { text = "哈哈成气候给您长脸", meReply = "干出模样过年风光回家转一趟！", momReply = "难处也跟妈说，别光报喜。" }, { text = "才刚起步还是低调些", meReply = "闷声攒本金，不虚张声势！", momReply = "踏实不飘，妈最喜欢你这点。" } } },
    { id = "mom_d3", opener = "爸今早拎了两条鱼，念叨等你吃糖醋鱼。", choices = { { text = "记着了！忙完这阵就回", meReply = "真馋爸手艺，回去连干三碗饭！", momReply = "家里永远给你留双热筷子。" }, { text = "叫爸少折腾多买现成的", meReply = "您俩平时轻松点，少跑早市！", momReply = "他闲不住嘛，天天惦记着你。" } } },
    { id = "mom_d4", opener = "外头降温了！记得添件厚卫衣别受凉。", choices = { { text = "明儿就去买件加绒外套", meReply = "钱够花，绝不省衣食感冒！", momReply = "省啥别省吃穿，病倒两天全白干。" }, { text = "大厅暖气足不太冷的", meReply = "套两件卫衣，进出小心风口！", momReply = "温差大最易着凉，还是穿暖点。" } } },
    { id = "mom_d5", opener = "阳台那盆君子兰开花啦，拍照发你瞧！", choices = { { text = "真喜庆！赚了换大花盆", meReply = "老花养得比花店都精神！", momReply = "老物件有灵气，愿你事事顺畅。" }, { text = "手头忙完立马点大图看", meReply = "收尾这局就打开相册夸一夸！", momReply = "不急不急，晚上闲了慢慢看。" } } },
    { id = "mom_d6", opener = "看天气预报南方有暴雨，店里没进水吧？", choices = { { text = "地势高排水好，放心吧", meReply = "门口还垫了防滑板，一点没淹！", momReply = "那就安稳，雨天别摸湿插座。" }, { text = "雨大待在店里不出门", meReply = "水吧热面管够，屋里最安全！", momReply = "踏实待室内少瞎跑就好。" } } },
    { id = "mom_d7", opener = "夜里睡觉记得盖严实肚子，别踢被子。", choices = { { text = "早大人啦会照顾自己", meReply = "床单常换卫生满格，放心吧！", momReply = "再大在妈眼里也总让人操心。" }, { text = "包夜眯会也披厚外套", meReply = "从不吹冷风，心里有数着呢！", momReply = "养成好习惯比啥都管用。" } } },
    { id = "mom_d8", opener = "表弟吵着学装机，问表哥是不是大神。", choices = { { text = "哈哈主板显卡全摸熟啦", meReply = "亲手攒过主力机比书上学得快！", momReply = "学门手艺一辈子有饭吃。" }, { text = "先劝他好好念书少泡吧", meReply = "别学咱熬夜摸黑，念好书稳当！", momReply = "还是当哥的讲道理明是非。" } } },
    { id = "mom_d9", opener = "庙里求了枚平安扣，顺快递寄给你戴。", choices = { { text = "谢谢妈，平安比啥都强", meReply = "一定戴好，干顺顺当当的！", momReply = "有妈念叨着，外头风雨不伤身。" }, { text = "破费啦留钱自己买补品", meReply = "以后赚大了给您打金镯子！", momReply = "图个心里安稳，不值几个钱。" } } },
    { id = "mom_d10", opener = "在南城历练这么多天，说话沉稳好多。", choices = { { text = "磨出来的！天天长本事", meReply = "识人算账跑流程，越来越能扛事！", momReply = "儿子真长大了，妈比啥都高兴。" }, { text = "多亏一路贵人熟人帮衬", meReply = "晚晴姐、老王和搭子们挺照应我！", momReply = "记住恩情，出息了懂得回报人。" } } },
}

function NpcStories.PickDailyChat(s, npcId)
    if not s then return nil end
    local st = NpcStories.Ensure(s)
    local nodes = NpcStories.NODES[npcId]
    local trust = 0
    if npcId == "suwanqing" then
        trust = (s.p1 and s.p1.suwanqing and s.p1.suwanqing.trust) or 18
    elseif s.npcs and s.npcs[npcId] then
        trust = s.npcs[npcId].trust or 15
    elseif s.p1 and s.p1.buddies and s.p1.buddies[npcId] then
        trust = s.p1.buddies[npcId].trust or 15
    end
    if nodes then
        for _, nd in ipairs(nodes) do
            local unseen = not st.seenNodes[nd.id]
            local dayOk = (s.day or 1) >= (nd.minDay or 1)
            local chOk = (not nd.minCh) or ((s.chapter or 0) >= nd.minCh)
            local trustOk = trust >= (nd.minTrust or 0)
            local flagOk = (not nd.reqFlag) or (st.flags[nd.reqFlag] == true)
            if unseen and dayOk and chOk and trustOk and flagOk then
                return {
                    isStory = true,
                    nodeId = nd.id,
                    npcLine = nd.npcLine,
                    choices = nd.choices,
                }
            end
        end
    end

    local pool = NpcStories.DAILY_CHATS[npcId]
    if not pool or #pool == 0 then return nil end
    st.seenChats[npcId] = st.seenChats[npcId] or {}
    local seen = st.seenChats[npcId]
    local avail = {}
    for idx = 1, #pool do
        if not seen[idx] then avail[#avail + 1] = idx end
    end
    if #avail == 0 then
        seen = {}
        st.seenChats[npcId] = seen
        for idx = 1, #pool do avail[#avail + 1] = idx end
    end
    local pickIdx = avail[1]
    seen[pickIdx] = true
    local sc = pool[pickIdx]
    return {
        isStory = false,
        chatIdx = pickIdx,
        npcLine = sc.npcLine,
        choices = sc.choices,
    }
end

function NpcStories.ApplyChoice(s, npcId, nodeId, choice)
    if not s then return false end
    local st = NpcStories.Ensure(s)
    if choice and choice.cost and choice.cost > 0 then
        if (s.cash or 0) < choice.cost then
            State.Toast("手头现金不足 ¥" .. choice.cost)
            return false
        end
        s.cash = s.cash - choice.cost
        if s.phase == 1 then State.RecordExpense(s, choice.cost, "social") end
    end
    if nodeId and nodeId ~= "" then
        st.seenNodes[nodeId] = true
    end
    if choice then
        if choice.trustDelta and choice.trustDelta ~= 0 then
            if npcId == "suwanqing" and s.p1 and s.p1.suwanqing then
                s.p1.suwanqing.trust = State.Clamp((s.p1.suwanqing.trust or 18) + choice.trustDelta, 0, 100)
            elseif s.npcs and s.npcs[npcId] then
                s.npcs[npcId].trust = State.Clamp((s.npcs[npcId].trust or 15) + choice.trustDelta, 0, 100)
            elseif s.p1 and s.p1.buddies and s.p1.buddies[npcId] then
                s.p1.buddies[npcId].trust = State.Clamp((s.p1.buddies[npcId].trust or 15) + choice.trustDelta, 0, 100)
            end
        end
        if choice.fx then
            local okN, Needs = pcall(require, "phase1/Needs")
            if okN and Needs and Needs.ApplyFx then Needs.ApplyFx(s, choice.fx) end
        end
        if choice.storyFlag then
            st.flags[choice.storyFlag] = choice.flagVal or true
        end
    end
    State.Bump(s)
    return true
end

function NpcStories.PickMomCall(s)
    local st = s and NpcStories.Ensure(s) or { momSeen = {}, lastMomDay = 0 }
    local chosen = nil
    for _, c in ipairs(NpcStories.MOM_CALLS) do
        if not st.momSeen[c.id] and (not c.cond or c.cond(s)) then
            chosen = c
            break
        end
    end
    if not chosen then
        st.momSeen = {}
        for _, c in ipairs(NpcStories.MOM_CALLS) do
            if not c.cond or c.cond(s) then chosen = c; break end
        end
    end
    chosen = chosen or NpcStories.MOM_CALLS[#NpcStories.MOM_CALLS]
    if s then
        st.momSeen[chosen.id] = true
        st.lastMomDay = s.day or 1
    end
    return chosen
end

function NpcStories.BuildEpilogue(s)
    if not s then return "" end
    local st = NpcStories.Ensure(s)
    local f = st.flags or {}
    local lines = { "【人物后日谈】" }

    -- 1. 老李 (每行 <=20 字)
    if f.laoli_hired then
        lines[#lines + 1] = "• 老李：进你工作室管班组，衣食无忧。"
    elseif f.laoli_home then
        lines[#lines + 1] = "• 老李：回老家团圆，常给你寄土特产。"
    elseif f.laoli_repaid then
        lines[#lines + 1] = "• 老李：守信另谋生计，偶尔回来喝茶。"
    else
        lines[#lines + 1] = "• 老李：仍在南城老网吧间辗转打零工。"
    end

    -- 2. 小刘
    if (s.p2 and s.p2.xiaoliuManager) or f.liu_stay or f.liu_pro then
        lines[#lines + 1] = "• 小刘：任极速正职店长，算账巡场俱稳。"
    elseif f.liu_cert then
        lines[#lines + 1] = "• 小刘：考过网工证书，任万兆机房总监。"
    elseif f.liu_depart or f.liu_roam then
        lines[#lines + 1] = "• 小刘：进大厂运维组，回来总留包厢座。"
    else
        lines[#lines + 1] = "• 小刘：继续守着夜班网线送客进天亮。"
    end

    -- 3. 苏晚晴
    local sqT = (s.p1 and s.p1.suwanqing and s.p1.suwanqing.trust) or 18
    if f.sq_partner or f.sq_cafe_lead or sqT >= 75 then
        lines[#lines + 1] = "• 晚晴：任吧台兼财务合伙人，打理稳妥。"
    elseif f.sq_dream then
        lines[#lines + 1] = "• 晚晴：考上心仪会计系，周末回来对账。"
    else
        lines[#lines + 1] = "• 晚晴：笑着守住吧台，给熬夜人留热面。"
    end

    -- 4. 阿杰
    if f.ajie_pro or f.ajie_esports then
        lines[#lines + 1] = "• 阿杰：披战袍坐进城市赛主力席拿奖杯。"
    elseif f.ajie_lead or f.ajie_duo then
        lines[#lines + 1] = "• 阿杰：成大厅代肝团队长，带队稳赚钱。"
    else
        lines[#lines + 1] = "• 阿杰：窝37号攒钱后回乡开了间便利店。"
    end

    -- 5. 妈妈
    local sentMom = (s.p1 and s.p1.totalSentMom) or 0
    local momT = (s.npcs and s.npcs.mom and s.npcs.mom.trust) or 50
    if sentMom >= 400 and momT >= 65 then
        lines[#lines + 1] = "• 妈妈：客厅挂满合影，逢人便夸你孝顺。"
    elseif sentMom >= 200 or momT >= 60 then
        lines[#lines + 1] = "• 妈妈：逢人夸你走正道成器，盼过年回。"
    else
        lines[#lines + 1] = "• 妈妈：留着阳台灯，总念叨你顾好身体。"
    end

    -- 6. 莉莉
    local gf = s.p1 and s.p1.girlfriend
    local sketch = require("phase1/LilyBook").Epilogue(gf)
    if sketch then
        lines[#lines + 1] = "• "..sketch
    elseif gf and not gf.brokenUp and (gf.trust or 0) >= 80 then
        lines[#lines + 1] = "• 莉莉：陪你从网吧走来，成了店里老板娘。"
    elseif gf and not gf.brokenUp then
        lines[#lines + 1] = "• 莉莉：总爱挽着你巡店，吧台常备两杯奶茶。"
    else
        lines[#lines + 1] = "• 莉莉：各自奔赴新生活，偶尔朋友圈点个赞。"
    end

    return "\n\n" .. table.concat(lines, "\n")
end

return NpcStories
