-- ============================================================================
-- LiveEvents: 局内实况突发抉择 / 网吧二手捡漏验货砍价 / 极速杯夜场水友赛
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Seats = require("config/Seats")
local Market = require("phase1/Market")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local LiveEvents = {}

LiveEvents.POOL = {
    gold = {
        {
            id = "gold_gab",
            gameKey = "gold",
            title = "神秘黑商加布里埃尔现身！",
            body = "深渊通关门前刷出隐藏黑商，手里捏着一张高爆率设计图，要价 ¥15 现金，买不买？",
            choices = {
                { label = "掏¥15买图纸", cost = 15, fx = { gold = 6.5, skill = 2, mo = 4 }, outcome = "图纸转手就被同行抢走，顺带白嫖了一波材料！" },
                { label = "专注清图稳赚", cost = 0, fx = { gold = 2.2, mo = 2 }, outcome = "稳扎稳打多刷两把白图，入袋 +2.2万无色币。" },
                { label = "花3精力顺手扫货", enCost = 3, fx = { gold = 4.2, cash = 12 }, outcome = "快手低价收下材料转卖摊位，净赚 ¥12 与 +4.2万币！" },
            },
        },
        {
            id = "gold_epic",
            gameKey = "gold",
            title = "史诗金光突降BOSS房",
            body = "地上闪出一团金柱！隔壁老板喊着加 ¥20 让你把掉落让给他摸一下玄学。",
            choices = {
                { label = "接¥20玄学包", cost = 0, fx = { cash = 20, mo = 3 }, outcome = "老板真出了毕业装备！爽快微信转来 ¥20 红利。" },
                { label = "自己单吃爆率", enCost = 4, fx = { gold = 5.4, skill = 3 }, outcome = "亲手拾取分解出高价狗眼，无色币 +5.4万！" },
            },
        },
        {
            id = "gold_mentor",
            gameKey = "gold",
            title = "退坑老哥半价清仓无色仓",
            body = "公屏有个退坑玩家喊着 ¥12 甩卖满背包无色晶体，看着像急着下号变现。",
            choices = {
                { label = "¥12秒吃晶体包", cost = 12, fx = { gold = 14.0, skill = 1, mo = 4 }, outcome = "血赚！清仓材料拆完直入 +14.0万无色币！" },
                { label = "不接私易专心刷", cost = 0, fx = { gold = 2.6, skill = 2 }, outcome = "稳妥刷完本轮图，入袋 +2.6万无色币。" },
            },
        },
        {
            id = "gold_carry",
            gameKey = "gold",
            title = "邻桌水友喊带一次遗迹远古图",
            body = "隔壁萌新自己单刷总是交复活币，愿意出 ¥18 请你双开顺手拖他一把。",
            choices = {
                { label = "耗3精顺手拖过", enCost = 3, fx = { cash = 18, gold = 3.0, skill = 2, mo = 3 }, outcome = "三下五除二带通关！收车费 ¥18 外加 +3.0万币。" },
                { label = "婉拒专打自己号", cost = 0, fx = { gold = 3.2, mo = 1 }, outcome = "少操心多刷两把疲劳，入袋 +3.2万无色币。" },
            },
        },
        {
            id = "gold_double",
            gameKey = "gold",
            title = "深渊柱子触发双黄奇观！",
            body = "同一把图直接闪出两件可交易粉卡坯子，拍卖行正好有人求购！",
            choices = {
                { label = "全吃下立即变现", enCost = 4, fx = { gold = 6.8, cash = 14, skill = 3 }, outcome = "双黄出货快！部分直售收 ¥14 + 6.8万币。" },
                { label = "全拆分解存材料", cost = 0, fx = { gold = 4.6, mo = 3 }, outcome = "稳妥落袋 +4.6万无色金币。" },
            },
        },
    },
    raid = {
        {
            id = "raid_steps",
            gameKey = "raid",
            title = "撤离点草丛传出脚步声！",
            body = "还有40秒撤离，附近满编小队正往丢包撤离点摸过来，你的背包里已经塞了不少货。",
            choices = {
                { label = "花4精卡点反打", enCost = 4, fx = { raid = 5.8, skill = 3, mo = 5 }, outcome = "听声辨位先手放倒两人！顺包舔走高价值物资 +5.8万摸金币。" },
                { label = "封烟稳妥绕撤", cost = 0, fx = { raid = 2.0, mo = 2 }, outcome = "两颗烟雾封死视野安全上车，稳赚 +2.0万摸金币。" },
            },
        },
        {
            id = "raid_drop",
            gameKey = "raid",
            title = "天降加密军需空投箱",
            body = "正前方百米落下加密空投，破译需要几秒钟硬直，附近枪声大作。",
            choices = {
                { label = "搏一把偷空投", enCost = 5, fx = { raid = 7.2, cash = 18, mo = 6 }, outcome = "极限读条拔出高价值芯片顺利溜走！+7.2万币 +¥18" },
                { label = "架点收过路费", cost = 0, fx = { raid = 2.8, skill = 2 }, outcome = "卡住斜坡收了两个跑刀仔的包，+2.8万摸金币。" },
            },
        },
        {
            id = "raid_safe",
            gameKey = "raid",
            title = "行政楼保险箱居然没被撬！",
            body = "开局都过去十分钟了，二楼经理室保险箱灯还绿着，多半附近有人在阴着钓鱼。",
            choices = {
                { label = "耗4精丢闪硬撬", enCost = 4, fx = { raid = 6.5, skill = 3, mo = 4 }, outcome = "瞬爆闪震晕伏地魔后拿满金表撤离，+6.5万摸金币！" },
                { label = "搜外围稳吃一锅", cost = 0, fx = { raid = 2.5, mo = 2 }, outcome = "不贪险资源，扫完办公室散件安全撤 +2.5万摸金币。" },
            },
        },
        {
            id = "raid_dogtag",
            gameKey = "raid",
            title = "捡到孤狼大哥掉的高改满配枪",
            body = "交火区外留着两个倒地盒子，配件全红还没人舔，对面麦里喊着加微信 ¥22 赎枪。",
            choices = {
                { label = "收¥22丢还他撤离", cost = 0, fx = { cash = 22, mo = 4 }, outcome = "讲究江湖道义！大哥爽快转了 ¥22 还互相点了赞。" },
                { label = "拆配件自己吃下", enCost = 3, fx = { raid = 6.0, skill = 2 }, outcome = "热成像与消音器拆干净塞安全箱，+6.0万摸金币！" },
            },
        },
        {
            id = "raid_boss",
            gameKey = "raid",
            title = "巡逻指挥官小队恰好路过",
            body = "带着金卡钥匙扣的男团巡逻兵从门前走过，单吃需要一套精准提前枪。",
            choices = {
                { label = "耗5精单挑清男团", enCost = 5, fx = { raid = 8.4, skill = 4, mo = 5 }, outcome = "卡墙角逐个点名带走红卡与高价值配件，+8.4万摸金币！" },
                { label = "趴静步放过去", cost = 0, fx = { raid = 1.8, skill = 1 }, outcome = "隐蔽保存状态顺手搜了个密码箱，+1.8万摸金币。" },
            },
        },
    },
    boost = {
        {
            id = "boost_tilt",
            gameKey = "boost",
            title = "逆风局队友公屏吵架！",
            body = "水晶快保不住了，打野和射手在麦里互喷要挂机，这一把关系到这单能不能赢。",
            choices = {
                { label = "花3精开麦指挥", enCost = 3, fx = { skill = 4, mo = 3, cash = 15 }, outcome = "你冷静报点带节奏抢下风暴龙王！翻盘拿MVP并获老板 ¥15 小费。" },
                { label = "静音专心带线", cost = 0, fx = { skill = 2, mo = 1 }, outcome = "屏蔽全员专注单带牵制，稳住局势熟练度 +2。" },
            },
        },
        {
            id = "boost_boss",
            gameKey = "boost",
            title = "号主老板临时加需求",
            body = "老板在后台问这把能不能顺带拿一次五杀成就，成了额外发红包！",
            choices = {
                { label = "花5精切装硬冲", enCost = 5, fx = { cash = 26, skill = 3, mo = 5 }, outcome = "全输出装进场收割拿下五杀！老板爽快发来 ¥26 红包。" },
                { label = "稳赢优先保星", cost = 0, fx = { cash = 8, mo = 2 }, outcome = "劝住老板稳扎稳打推水晶，拿了 ¥8 辛苦费。" },
            },
        },
        {
            id = "boost_banpick",
            gameKey = "boost",
            title = "对面撞车职业陪练小分队",
            body = "加载界面看到对面三个市标连体，号主慌了让你必须把这把牌面撑住。",
            choices = {
                { label = "耗4精锁绝活野核", enCost = 4, fx = { cash = 24, skill = 4, mo = 4 }, outcome = "前期反烂野区三路带飞13分钟平推！老板发 ¥24 嘉奖！" },
                { label = "打太极拖后期稳胜", cost = 0, fx = { skill = 3, mo = 2 }, outcome = "四保一拖到大后期反一波翻盘，熟练度 +3。" },
            },
        },
        {
            id = "boost_medal",
            gameKey = "boost",
            title = "战力冲榜只差最后 80 分！",
            body = "老板半夜盯着省标线喊急：打进省排名前50当场多加 ¥22 红包！",
            choices = {
                { label = "耗4精拿金牌MVP", enCost = 4, fx = { cash = 22, skill = 3, mo = 5 }, outcome = "16.0评分金牌带飞上榜！老板秒发 ¥22 惊喜红包！" },
                { label = "正常保分稳推塔", cost = 0, fx = { cash = 6, skill = 2 }, outcome = "稳步拿分零失误，收 ¥6 茶水费。" },
            },
        },
        {
            id = "boost_stream",
            gameKey = "boost",
            title = "同局撞见平台百万粉主播",
            body = "对面撞见热门主播正在开播，打赢这把在弹幕区能露一回脸。",
            choices = {
                { label = "耗3精拉满操作单杀", enCost = 3, fx = { skill = 4, cash = 16, mo = 6 }, outcome = "极限丝血反杀引爆弹幕！号主乐坏打赏 ¥16！" },
                { label = "老实跟团推高地", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "稳定运营拿下胜利，熟练度 +2。" },
            },
        },
    },
    companion = {
        {
            id = "comp_meme",
            gameKey = "companion",
            title = "直播间水友起哄整活",
            body = "公屏刷满起哄点歌，气氛突然热起来，顺着接梗很有机会炸出一波礼物。",
            choices = {
                { label = "耗4精卖力整活", enCost = 4, fx = { cash = 22, fans = 18, mo = -2 }, outcome = "节目效果拉满！收到 +¥22 打赏，新涨 18 粉丝！" },
                { label = "温和互动唠嗑", cost = 0, fx = { fans = 10, mo = 4 }, outcome = "细水长流陪聊半天，粉丝稳涨 +10，心情还回升了。" },
            },
        },
        {
            id = "comp_troll",
            gameKey = "companion",
            title = "弹幕来了个阴阳怪气黑粉",
            body = "有个路人在房里挑刺带节奏，怎么应对最圈粉？",
            choices = {
                { label = "高情商幽默接招", enCost = 2, fx = { fans = 16, cash = 15, skill = 2 }, outcome = "反手把梗抛回去逗乐全房，路人转粉直刷 +¥15！" },
                { label = "低调拉黑继续唱", cost = 0, fx = { fans = 6, mo = 2 }, outcome = "房管干净处理，保持直播间舒适氛围，+6 粉。" },
            },
        },
        {
            id = "comp_pk",
            gameKey = "companion",
            title = "邻房连麦主播连线邀请PK",
            body = "人气相近的小姐姐麦手喊你来一局五分钟礼物PK，赢了对方粉全导流过来。",
            choices = {
                { label = "耗4精拉满节目氛围", enCost = 4, fx = { cash = 25, fans = 24, skill = 2 }, outcome = "气氛拉爆逆风守塔拿下PK！净入 ¥25 + 24 新粉！" },
                { label = "合麦友好聊天吸路人", cost = 0, fx = { fans = 12, mo = 4 }, outcome = "和气联动互相导流，稳涨 12 粉心情+4。" },
            },
        },
        {
            id = "comp_custom",
            gameKey = "companion",
            title = "神秘富哥定制深夜电台点歌",
            body = "老板在贵宾席点了两首怀旧老歌，点名要带一点网吧敲键盘的ASMR底噪。",
            choices = {
                { label = "耗3精清唱加配音", enCost = 3, fx = { cash = 28, fans = 12, mo = 3 }, outcome = "富哥听得太上头！当场打赏 ¥28 红包。" },
                { label = "放伴奏温和聊天", cost = 0, fx = { cash = 10, fans = 8 }, outcome = "舒适陪听半小时，收到 ¥10 小花。" },
            },
        },
        {
            id = "comp_duo",
            gameKey = "companion",
            title = "水友组队五排缺个报点位",
            body = "房里四个萌新喊着上车组排，正好顺势做一期水友娱乐车队专场。",
            choices = {
                { label = "耗3精开麦兜底带躺", enCost = 3, fx = { cash = 18, fans = 20, skill = 3 }, outcome = "五连胜直接给水友打服气，+¥18 +20 粉丝！" },
                { label = "语音观战指导复盘", cost = 0, fx = { fans = 10, skill = 2 }, outcome = "嘴皮子指导拿下几波团战，+10 粉熟练+2。" },
            },
        },
    },
    private = {
        {
            id = "priv_boss",
            gameKey = "private",
            title = "世界BOSS红名抢夺战",
            body = "土豪行会在跨服沙巴克清场，地上散落大量无主元宝和麻痹碎片。",
            choices = {
                { label = "耗4精隐身偷捡", enCost = 4, fx = { private = 9.0, cash = 16 }, outcome = "混战边缘顺走满地散落装备，贪玩元宝 +9.0万 + ¥16！" },
                { label = "老实蹲安全刷新", cost = 0, fx = { private = 3.5, mo = 2 }, outcome = "安稳收割小怪精英，元宝 +3.5万。" },
            },
        },
        {
            id = "priv_stall",
            gameKey = "private",
            title = "摆摊区偶遇退坑甩货",
            body = "有玩家喊着清号退游，全仓元宝打骨折 ¥18 出手。",
            choices = {
                { label = "¥18全吃下来", cost = 18, fx = { private = 18.0, mo = 4 }, outcome = "秒收！光这波折价套利就净入 +18万贪玩元宝！" },
                { label = "算了防骗绕道", cost = 0, fx = { private = 2.0 }, outcome = "谨慎避开私下交易坑，专心刷怪 +2万元宝。" },
            },
        },
        {
            id = "priv_forge",
            gameKey = "private",
            title = "行会大佬喊借运气垫刀升星",
            body = "土豪打造屠龙宝刀卡在最后一级，喊你帮他点一下强化按键沾沾欧气。",
            choices = {
                { label = "接¥20喜钱按下去", cost = 0, fx = { cash = 20, mo = 5 }, outcome = "金光一闪直接成了！大佬乐开花秒转 ¥20 喜钱！" },
                { label = "婉拒继续蹲精英怪", enCost = 3, fx = { private = 7.5, skill = 2 }, outcome = "稳蹲出两只暗之教主，入袋 +7.5万元宝！" },
            },
        },
        {
            id = "priv_siege",
            gameKey = "private",
            title = "午夜暗殿爆出罕见特戒碎片",
            body = "跨服地下密道门口正好无人看守，爆出的高阶元宝袋亮得刺眼。",
            choices = {
                { label = "耗4精抢包瞬飞回城", enCost = 4, fx = { private = 10.5, cash = 12 }, outcome = "赶在大部队合围前随机卷飞回城，净入 +10.5万元宝+¥12！" },
                { label = "在外圈清小怪保稳", cost = 0, fx = { private = 3.2, mo = 2 }, outcome = "安稳清空外圈怪群，+3.2万元宝。" },
            },
        },
    },
    account = {
        {
            id = "acc_pet",
            gameKey = "account",
            title = "藏宝阁刷出极品低价胚子",
            body = "秒表刷到一只少打一位数的多技能召唤兽，摆价仅 ¥35，手快就能捡漏！",
            choices = {
                { label = "掏¥35抢拍倒卖", cost = 35, fx = { cash = 78, skill = 2, mo = 8 }, outcome = "跨服抢购成功转手摆出！净入账 ¥78，净赚 ¥43！" },
                { label = "专心带队抓鬼", cost = 0, fx = { cash = 18, mo = 2 }, outcome = "多刷一轮铃铛环任务，现金入账 +¥18。" },
            },
        },
        {
            id = "acc_boss",
            gameKey = "account",
            title = "五开副本触发隐藏分支",
            body = "队长弹窗提示出现隐藏秘境入口，进不进？（进门需耗少许精力操控走位）",
            choices = {
                { label = "耗4精冲隐藏关", enCost = 4, fx = { cash = 38, skill = 3, mo = 5 }, outcome = "爆出双特技书和高级内丹！现金 +¥38！" },
                { label = "直接领常规箱子", cost = 0, fx = { cash = 14, mo = 1 }, outcome = "快速通关开普通宝箱 +¥14。" },
            },
        },
        {
            id = "acc_guild",
            gameKey = "account",
            title = "邻服帮派临战缺个满速五开队",
            body = "周末帮战半途有人掉线，帮主公屏喊 ¥32 急找一组全敏固伤五开火速支援！",
            choices = {
                { label = "耗4精切队伍进场兜底", enCost = 4, fx = { cash = 32, skill = 3, mo = 4 }, outcome = "三回合点杀对方主力！帮主秒结 ¥32 支援费！" },
                { label = "留在原服清完日常环", cost = 0, fx = { cash = 16, skill = 1 }, outcome = "安稳清空二十环师门抓鬼，+¥16。" },
            },
        },
        {
            id = "acc_box",
            gameKey = "account",
            title = "周末降妖伏魔掉出五份大五宝",
            body = "五个号一起炼妖还是直接挂摊摆掉，手里正好缺现金流。",
            choices = {
                { label = "直接打包高价甩摊", cost = 0, fx = { cash = 28, mo = 3 }, outcome = "不赌脸稳吃溢价！五宝秒清进账 ¥28！" },
                { label = "耗3精跑环挖高图", enCost = 3, fx = { cash = 44, skill = 2 }, outcome = "挖出高级偷袭兽决顺手卖掉！赚 +¥44！" },
            },
        },
    },
}

function LiveEvents.TryTrigger(s, gameKey, rng)
    local p1 = s and s.p1
    if not p1 or p1._disableLiveEvents then return nil end
    if (p1._liveEventCdSlices or 0) > 0 then
        p1._liveEventCdSlices = p1._liveEventCdSlices - 1
        return nil
    end
    local pool = LiveEvents.POOL[gameKey] or LiveEvents.POOL.gold
    if not pool or #pool == 0 then return nil end
    -- 降低高频打扰：每2.5小时最多1次，单slice命中率 0.22
    if rng and rng:Next() > 0.22 then return nil end

    p1._recentLiveEvents = p1._recentLiveEvents or {}
    local recentSet = {}
    for _, rid in ipairs(p1._recentLiveEvents) do
        recentSet[rid] = true
    end
    local candidates = {}
    for _, item in ipairs(pool) do
        if not recentSet[item.id] then
            candidates[#candidates + 1] = item
        end
    end
    if #candidates == 0 then candidates = pool end

    local idx = rng and rng:Int(1, #candidates) or 1
    local tmpl = candidates[idx] or pool[1]
    table.insert(p1._recentLiveEvents, 1, tmpl.id)
    while #p1._recentLiveEvents > 3 do
        table.remove(p1._recentLiveEvents)
    end

    local g = Games.Get(gameKey)
    local ev = {
        id = tmpl.id,
        gameKey = gameKey,
        gameName = g and g.name or "电脑游戏",
        title = tmpl.title,
        body = tmpl.body,
        choices = tmpl.choices,
    }
    p1._liveEventCdSlices = 5 -- 5个时间片 = 2.5 游戏小时冷却，避免同事件反复弹
    State.runtime.pendingLiveEvent = ev
    Audio.Play("wb_phone")
    return ev
end

function LiveEvents.ResolveChoice(s, ev, choiceIdx)
    if not s or not s.p1 or not ev then return nil end
    local ch = ev.choices and ev.choices[choiceIdx]
    if not ch then return nil end
    if (ch.cost or 0) > 0 and (s.cash or 0) < ch.cost then
        State.Toast("现金不足 ¥" .. ch.cost)
        return nil, "现金不足"
    end
    if (ch.enCost or 0) > 0 and (s.p1.st.en or 0) < ch.enCost then
        State.Toast("精力不足 " .. ch.enCost)
        return nil, "精力不足"
    end
    if (ch.cost or 0) > 0 then
        s.cash = s.cash - ch.cost
        State.RecordExpense(s, ch.cost, "other")
    end
    if (ch.enCost or 0) > 0 then
        s.p1.st.en = State.Clamp((s.p1.st.en or 0) - ch.enCost)
    end
    local fx = ch.fx or {}
    local parts = {}
    if fx.cash and fx.cash > 0 then
        s.cash = (s.cash or 0) + fx.cash
        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + fx.cash
        State.RecordIncome(s, fx.cash, "other", string.format("+¥%d 现金到账!", math.floor(fx.cash)))
        parts[#parts + 1] = string.format("现金+¥%d", fx.cash)
    end
    if fx.gold and fx.gold > 0 then
        Market.AddCurrency(s, "gold", fx.gold)
        State.RecordGoldEarned(s, "gold", fx.gold)
        parts[#parts + 1] = string.format("无色币+%.1f万", fx.gold)
    end
    if fx.raid and fx.raid > 0 then
        Market.AddCurrency(s, "raid", fx.raid)
        State.RecordGoldEarned(s, "raid", fx.raid)
        parts[#parts + 1] = string.format("摸金币+%.1f万", fx.raid)
    end
    if fx.private and fx.private > 0 then
        Market.AddCurrency(s, "private", fx.private)
        State.RecordGoldEarned(s, "private", fx.private)
        parts[#parts + 1] = string.format("元宝+%.1f万", fx.private)
    end
    if fx.fans and fx.fans > 0 then
        s.p1.companionFans = (s.p1.companionFans or 0) + fx.fans
        parts[#parts + 1] = string.format("粉丝+%d", fx.fans)
    end
    if fx.skill and fx.skill > 0 and ev.gameKey and s.p1.skill then
        s.p1.skill[ev.gameKey] = math.min(100, (s.p1.skill[ev.gameKey] or 5) + fx.skill)
        parts[#parts + 1] = string.format("熟练+%d", fx.skill)
    end
    if fx.mo and fx.mo ~= 0 then
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + fx.mo)
        parts[#parts + 1] = string.format("心情%s%d", fx.mo > 0 and "+" or "", fx.mo)
    end
    Skills.AddStat(s, "liveEvents", 1)
    Audio.Play("wb_cash")
    State.Bump(s)
    return {
        title = ev.title,
        choiceLabel = ch.label,
        outcome = ch.outcome or "操作完成！",
        fxText = (#parts > 0) and table.concat(parts, " · ") or "过程平稳无波澜",
    }
end

-- ============================================================================
-- 网吧二手捡漏（选货 -> 花2精验机 -> 3档现场砍价 -> 闲鱼/熟人变现）
-- ============================================================================
LiveEvents.FLIP_TEMPLATES = {
    { id = "mon144",  name = "九成新144Hz显示器", ask = 180, baseVal = 245, icon = "ui_hd/gear/gear_monitor.png",  desc = "隔壁桌哥们回老家急转的电竞屏" },
    { id = "mechkb",  name = "客制化樱桃红轴键盘", ask = 85,  baseVal = 122, icon = "ui_hd/gear/gear_keyboard.png", desc = "按键手感干脆，看着成色挺新" },
    { id = "accbox",  name = "脱坑双开成品老号",   ask = 135, baseVal = 188, icon = "ui_hd/icons/cover_account.png",desc = "附带半年历史交易记录的成品号" },
    { id = "gpu2060", name = "拆机甜品级显卡",     ask = 260, baseVal = 355, icon = "ui_hd/gear/gear_gpu.png",      desc = "自用拆下未进矿场的二手显卡" },
    { id = "mickit",  name = "主播声卡电容麦套装", ask = 110, baseVal = 158, icon = "ui_hd/gear/gear_mic.png",      desc = "配齐悬臂架与声卡，适合连麦" },
}

function LiveEvents.EnsureFlips(s)
    if not s or not s.p1 then return nil end
    s.p1.flips = s.p1.flips or { offers = {}, inventory = {}, lastCycle = 0, seq = 0, profitTotal = 0 }
    local fl = s.p1.flips
    fl.offers = fl.offers or {}
    fl.inventory = fl.inventory or {}
    fl.seq = fl.seq or 0
    return fl
end

function LiveEvents.RefreshFlips(s, rng, force)
    local fl = LiveEvents.EnsureFlips(s)
    if not fl then return nil end
    local cyc = (s.p1 and s.p1.cycleIndex) or 1
    if (not force) and fl.lastCycle == cyc and #fl.offers > 0 then
        return fl
    end
    fl.lastCycle = cyc
    fl.offers = {}
    for _ = 1, 2 do
        local idx = rng and rng:Int(1, #LiveEvents.FLIP_TEMPLATES) or 1
        local tmpl = LiveEvents.FLIP_TEMPLATES[idx]
        local rollQ = rng and rng:Next() or 0.5
        local quality, qLabel, qMul
        if rollQ < 0.50 then
            quality, qLabel, qMul = "mint", "极品无暗病", 1.15
        elseif rollQ < 0.85 then
            quality, qLabel, qMul = "minor", "微瑕可用", 0.96
        else
            quality, qLabel, qMul = "flaw", "暗病返修货", 0.62
        end
        fl.seq = fl.seq + 1
        fl.offers[#fl.offers + 1] = {
            uid = fl.seq,
            name = tmpl.name,
            icon = tmpl.icon,
            desc = tmpl.desc,
            askPrice = tmpl.ask,
            curPrice = tmpl.ask,
            marketVal = math.floor(tmpl.baseVal * qMul + 0.5),
            quality = quality,
            qualityLabel = qLabel,
            inspected = false,
            stage = "offer", -- "offer" | "counter" | "gone"
            sellerMsg = "哥们急出回血，要的话 ¥" .. tmpl.ask .. " 直接拿走！",
        }
    end
    return fl
end

function LiveEvents.InspectFlip(s, uid)
    local fl = LiveEvents.EnsureFlips(s)
    if not fl then return false end
    for _, o in ipairs(fl.offers) do
        if o.uid == uid then
            if o.inspected then
                State.Toast("已验过货，心中有数")
                return false
            end
            if (s.p1.st.en or 0) < 2 then
                State.Toast("验机需要 2 点精力")
                return false
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 2)
            o.inspected = true
            o.sellerMsg = string.format("仔细查了一遍：%s，行内估价约 ¥%d。", o.qualityLabel, o.marketVal)
            Audio.Play("wb_click")
            State.Toast("验货完毕：" .. o.qualityLabel)
            State.Bump(s)
            return true
        end
    end
    return false
end

function LiveEvents.HaggleFlip(s, uid, mode, rng)
    local fl = LiveEvents.EnsureFlips(s)
    if not fl then return false, "数据异常" end
    local idx, o = nil, nil
    for i, item in ipairs(fl.offers) do
        if item.uid == uid then idx = i; o = item; break end
    end
    if not o or o.stage == "gone" then return false, "卖家已走" end

    if mode == "buy" then
        local price = o.curPrice or o.askPrice
        if (s.cash or 0) < price then
            State.Toast("现金不足 ¥" .. price)
            return false, "现金不足"
        end
        s.cash = s.cash - price
        State.RecordExpense(s, price, "invest")
        Skills.AddStat(s, "flipsBought", 1)
        table.remove(fl.offers, idx)
        fl.seq = fl.seq + 1
        fl.inventory[#fl.inventory + 1] = {
            uid = fl.seq,
            name = o.name,
            icon = o.icon,
            cost = price,
            marketVal = o.marketVal,
            qualityLabel = o.qualityLabel,
        }
        Audio.Play("wb_cash")
        State.Toast(string.format("¥%d 拿下【%s】！", price, o.name))
        State.Bump(s)
        return true, "bought"
    elseif mode == "cut25" or mode == "cut40" then
        local pct = (mode == "cut40") and 0.60 or 0.75
        local bid = math.max(20, math.floor(o.askPrice * pct + 0.5))
        local succProb = (mode == "cut40") and (o.inspected and 0.42 or 0.25) or (o.inspected and 0.76 or 0.58)
        succProb = math.min(0.92, succProb + Skills.HaggleBonus(s))
        local r = rng and rng:Next() or 0.5
        if r < succProb then
            o.curPrice = bid
            o.stage = "counter"
            o.sellerMsg = string.format("行吧看你是老哥，就按 ¥%d 交个朋友！点收下就成交。", bid)
            Audio.Play("wb_click")
            State.Toast("砍价成功！底价 ¥" .. bid)
            State.Bump(s)
            return true, "accepted"
        elseif r < succProb + 0.28 then
            local mid = math.floor((o.askPrice + bid) * 0.5 + 0.5)
            o.curPrice = mid
            o.stage = "counter"
            o.sellerMsg = string.format("太狠了老哥，最多让到 ¥%d，再砍真出不了！", mid)
            Audio.Play("wb_click")
            State.Toast("对方还价 ¥" .. mid)
            State.Bump(s)
            return true, "counter"
        else
            o.stage = "gone"
            o.sellerMsg = "算了算了砍这么狠，我挂网上慢慢卖吧。"
            Audio.Play("wb_alert")
            State.Toast("砍太狠卖家收摊走了")
            State.Bump(s)
            return false, "walked"
        end
    end
    return false, "unknown"
end

function LiveEvents.SellFlipItem(s, uid, channel, rng)
    local fl = LiveEvents.EnsureFlips(s)
    if not fl then return false end
    local idx, item = nil, nil
    for i, it in ipairs(fl.inventory) do
        if it.uid == uid then idx = i; item = it; break end
    end
    if not item then return false end
    table.remove(fl.inventory, idx)
    local salePrice
    if channel == "xianyu" then
        local goodDeal = (not rng) or (rng:Next() < 0.85)
        salePrice = math.floor(item.marketVal * (goodDeal and 1.12 or 0.86) + 0.5)
    else
        salePrice = math.floor(item.marketVal * 0.92 + 0.5)
    end
    local profit = salePrice - (item.cost or 0)
    s.cash = (s.cash or 0) + salePrice
    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + math.max(0, profit)
    fl.profitTotal = (fl.profitTotal or 0) + profit
    State.RecordIncome(s, salePrice, "other")
    s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + (profit >= 0 and 6 or -5))
    Audio.Play(profit >= 0 and "wb_bigdrop" or "wb_alert")
    State.Toast(string.format("%s售出 ¥%d（%s¥%d）", channel == "xianyu" and "闲鱼" or "熟人", salePrice, profit >= 0 and "净赚+" or "亏", math.abs(profit)))
    State.Bump(s)
    return true, salePrice, profit
end

-- ============================================================================
-- 极速杯夜场水友赛（报名 ¥25 -> 3轮战术选择对抗 -> 随时领奖撤或冲冠）
-- ============================================================================
LiveEvents.TOURNAMENT_TRACKS = {
    { key = "gold",  name = "毒奶粉竞速赛", icon = "ui_hd/icons/cover_gold.png",  fee = 25, prizes = { 48, 96, 188 } },
    { key = "raid",  name = "八宝粥摸金赛", icon = "ui_hd/icons/cover_raid.png",  fee = 25, prizes = { 52, 108, 210 } },
    { key = "boost", name = "农药SOLO争霸", icon = "ui_hd/icons/cover_boost.png", fee = 25, prizes = { 50, 102, 198 } },
}

local OPPONENTS = { "网吧红眼哥", "电竞区战神", "通宵路人王" }

function LiveEvents.StartTournament(s, trackKey)
    if not s or not s.p1 then return false end
    local cr = s.p1.crew
    s.p1.tournament = s.p1.tournament or { active = nil, lastCycle = 0, titlesWon = 0 }
    local tr = s.p1.tournament
    if tr.active then
        State.Toast("本场水友赛尚未打完")
        return true
    end
    local cyc = s.p1.cycleIndex or 1
    if (tr.lastCycle or 0) == cyc then
        State.Toast("本精力周期已打过水友赛")
        return false
    end
    local track = nil
    for _, t in ipairs(LiveEvents.TOURNAMENT_TRACKS) do
        if t.key == trackKey then track = t; break end
    end
    if not track then return false end
    if (s.cash or 0) < track.fee then
        State.Toast("报名费需 ¥" .. track.fee)
        return false
    end
    if (s.p1.st.en or 0) < 6 then
        State.Toast("精力太低打不了比赛")
        return false
    end
    s.cash = s.cash - track.fee
    State.RecordExpense(s, track.fee, "other")
    tr.lastCycle = cyc
    tr.active = {
        trackKey = track.key,
        trackName = track.name,
        round = 1,
        maxRounds = 3,
        prizes = track.prizes,
        currentPrize = 0,
        status = "playing", -- "playing" | "eliminated" | "champion"
        logText = "已交报名费 ¥25，首轮对手：" .. OPPONENTS[1] .. "！请选择战术。",
        oppName = OPPONENTS[1],
    }
    Audio.Play("wb_upgrade")
    State.Bump(s)
    return true
end

function LiveEvents.PlayTournamentRound(s, tacticId, rng)
    local tr = s and s.p1 and s.p1.tournament
    local act = tr and tr.active
    if not act or act.status ~= "playing" then return false end
    local p1 = s.p1
    local sk = (p1.skill and p1.skill[act.trackKey]) or 8
    local seat = Seats.Get(p1.seat)
    local baseWin = 0.56 + sk * 0.003 + ((seat.techBonus or 1.0) - 1.0) * 0.25 - (act.round - 1) * 0.08

    if tacticId == "focus" then
        if (p1.st.en or 0) < 4 then
            State.Toast("精力不足 4，切其他战术")
            return false
        end
        p1.st.en = State.Clamp((p1.st.en or 0) - 4)
        baseWin = baseWin + 0.16
    elseif tacticId == "rush" then
        baseWin = baseWin + 0.06
    end
    local winRate = math.max(0.28, math.min(0.96, baseWin + Skills.TournWinBonus(s)))
    local won = (not rng) or (rng:Next() < winRate)
    local rIdx = act.round

    if won then
        local wonPrize = act.prizes[rIdx] or 50
        act.currentPrize = wonPrize
        p1.skill[act.trackKey] = math.min(100, sk + 2)
        if rIdx >= act.maxRounds then
            act.status = "champion"
            Skills.AddStat(s, "tournWins", 1)
            act.logText = string.format("决赛横扫【%s】夺冠！奖金锁定 ¥%d！", act.oppName, wonPrize)
            Audio.Play("wb_bigdrop")
        else
            act.round = rIdx + 1
            act.oppName = OPPONENTS[act.round] or "神秘高手"
            act.logText = string.format("第%d轮胜出（奖金升至 ¥%d）！下轮对阵【%s】，可选见好就收或继续冲。", rIdx, wonPrize, act.oppName)
            Audio.Play("wb_cash")
        end
    else
        local consolation = math.floor(act.currentPrize * 0.35)
        act.currentPrize = consolation
        act.status = "eliminated"
        act.logText = string.format("第%d轮惜败【%s】，仅保底退回安慰奖 ¥%d。", rIdx, act.oppName, consolation)
        p1.st.mo = State.Clamp((p1.st.mo or 50) - 4)
        Audio.Play("wb_alert")
    end
    State.Bump(s)
    return true, won
end

function LiveEvents.CashOutTournament(s)
    local tr = s and s.p1 and s.p1.tournament
    local act = tr and tr.active
    if not act then return false end
    local prize = act.currentPrize or 0
    if prize > 0 then
        s.cash = (s.cash or 0) + prize
        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + prize
        State.RecordIncome(s, prize, "other")
    end
    if act.status == "champion" then
        tr.titlesWon = (tr.titlesWon or 0) + 1
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 12)
        State.AddFame(s, 4)
        State.AddLog(s, string.format("夺得极速杯【%s】冠军，领奖 ¥%d（名气+4）", act.trackName, prize))
    elseif prize > 0 then
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 4)
        State.AddLog(s, string.format("极速杯水友赛落袋 ¥%d", prize))
    end
    tr.active = nil
    Audio.Play("wb_bigdrop")
    State.Toast(prize > 0 and ("领走奖金 +¥" .. prize) or "赛事已结束")
    State.Bump(s)
    return true, prize
end

return LiveEvents
