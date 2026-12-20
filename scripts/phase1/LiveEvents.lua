-- ============================================================================
-- LiveEvents: 局内实况突发抉择(102+池+防连抽) / 网吧二手捡漏 / 极速杯水友赛
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Seats = require("config/Seats")
local Market = require("phase1/Market")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local LiveEvents = {}

local function randInt(rng, lo, hi)
    if rng and rng.Int then return rng:Int(lo, hi) end
    return math.random(lo, hi)
end

LiveEvents.POOL = {
    gold = {
        {
            id = "gold_gab", gameKey = "gold", title = "黑商加布现身",
            icon = "Textures/ui_hd/icons/mat_scroll.png",
            body = "暗门黑商卖高爆图纸，¥15 买不买？",
            choices = {
                { label = "¥15买图纸", cost = 15, fx = { gold = 6.5, skill = 2, mo = 4 }, outcome = "图纸转手秒清，+6.5万币！" },
                { label = "专注清图", cost = 0, fx = { gold = 2.2, mo = 2 }, outcome = "稳刷两把图，+2.2万币。" },
                { label = "3精扫货", enCost = 3, fx = { gold = 4.2, cash = 12 }, outcome = "倒卖材料+¥12，+4.2万币！" },
            },
        },
        {
            id = "gold_epic", gameKey = "gold", title = "BOSS闪金光",
            icon = "Textures/ui_hd/pc/sprites/spr_gold_mob.png",
            body = "BOSS房闪金柱！老板出 ¥20 摸宝？",
            choices = {
                { label = "收¥20让宝", cost = 0, fx = { cash = 20, mo = 3 }, outcome = "老板真出货！秒转 ¥20 红利。" },
                { label = "自己单吃", enCost = 4, fx = { gold = 5.4, skill = 3 }, outcome = "亲手拆出狗眼，+5.4万币！" },
            },
        },
        {
            id = "gold_mentor", gameKey = "gold", title = "退坑甩晶体",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "公屏老哥 ¥12 急甩满包无色，接不接？",
            choices = {
                { label = "¥12全吃下", cost = 12, fx = { gold = 14.0, skill = 1, mo = 4 }, outcome = "拆完晶体血赚 +14.0万币！" },
                { label = "专心刷图", cost = 0, fx = { gold = 2.6, skill = 2 }, outcome = "稳刷本轮图，+2.6万币。" },
            },
        },
        {
            id = "gold_carry", gameKey = "gold", title = "水友求带图",
            icon = "Textures/ui_hd/portraits/patron_02.png",
            body = "邻桌萌新出 ¥18 求带一把远古图。",
            choices = {
                { label = "3精顺手带", enCost = 3, fx = { cash = 18, gold = 3.0, skill = 2, mo = 3 }, outcome = "轻松带飞！+¥18，+3.0万币。" },
                { label = "专打自己号", cost = 0, fx = { gold = 3.2, mo = 1 }, outcome = "专注清疲劳，+3.2万币。" },
            },
        },
        {
            id = "gold_double", gameKey = "gold", title = "深渊双黄闪",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "一把闪出两张粉卡坯，拍卖正紧俏！",
            choices = {
                { label = "立刻变现", enCost = 4, fx = { gold = 6.8, cash = 14, skill = 3 }, outcome = "双黄秒卖！+¥14 +6.8万币。" },
                { label = "拆材料存", cost = 0, fx = { gold = 4.6, mo = 3 }, outcome = "稳收 +4.6万无色金币。" },
            },
        },
        {
            id = "gold_ah_snipe", gameKey = "gold", title = "拍卖行漏价",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "有人少打个零挂低价强化券，抢不抢？",
            choices = {
                { label = "¥14秒拍转", cost = 14, fx = { cash = 32, mo = 4 }, outcome = "手速秒拍转卖，净赚 ¥18！" },
                { label = "专心搬砖", cost = 0, fx = { gold = 2.8, skill = 1 }, outcome = "稳住节奏，+2.8万币。" },
            },
        },
        {
            id = "gold_raid_fill", gameKey = "gold", title = "团本缺主C",
            icon = "Textures/ui_hd/pc/sprites/spr_gold_hero.png",
            body = "流水团开团少个主C，给 ¥22 红包补位！",
            choices = {
                { label = "4精进团带", enCost = 4, fx = { cash = 22, gold = 3.6, skill = 3 }, outcome = "一波带通关！+¥22 +3.6万币。" },
                { label = "婉拒单刷", cost = 0, fx = { gold = 3.0, mo = 2 }, outcome = "单刷不等人，+3.0万币。" },
            },
        },
        {
            id = "gold_pad", gameKey = "gold", title = "胚子冲十成",
            icon = "Textures/ui_hd/icons/mat_protect.png",
            body = "仓库多出两把+9白板坯，试手冲+10？",
            choices = {
                { label = "3精冲一把", enCost = 3, fx = { gold = 7.4, skill = 2, mo = 5 }, outcome = "金光成了！甩卖 +7.4万币。" },
                { label = "直接挂店", cost = 0, fx = { gold = 2.5, mo = 1 }, outcome = "白板稳出，+2.5万币。" },
            },
        },
        {
            id = "gold_double_drop", gameKey = "gold", title = "网吧双倍时段",
            icon = "Textures/ui_hd/icons/mat_ticket.png",
            body = "官方开启一小时特权双倍掉率！",
            choices = {
                { label = "4精冲全图", enCost = 4, fx = { gold = 7.8, skill = 3, mo = 4 }, outcome = "掉率拉满！净收 +7.8万币。" },
                { label = "按原速刷", cost = 0, fx = { gold = 3.8, mo = 2 }, outcome = "顺带多掉一包，+3.8万币。" },
            },
        },
        {
            id = "gold_guild_bonus", gameKey = "gold", title = "公会战分红",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "公会拿下领地税收，群里正在发分红！",
            choices = {
                { label = "领分红币", cost = 0, fx = { gold = 4.4, mo = 4 }, outcome = "领到公会分红 +4.4万币！" },
                { label = "折现领茶费", cost = 0, fx = { cash = 14, mo = 3 }, outcome = "折算领到 ¥14 红包！" },
            },
        },
        {
            id = "gold_cube_craft", gameKey = "gold", title = "晶体紧缺涨价",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "跨区大佬扫红字材料，无色瞬间抢空！",
            choices = {
                { label = "3精连夜拆", enCost = 3, fx = { gold = 6.2, skill = 2 }, outcome = "连拆两车装备，+6.2万币！" },
                { label = "把手头出了", cost = 0, fx = { cash = 16, mo = 3 }, outcome = "趁高价甩一波，+¥16！" },
            },
        },
        {
            id = "gold_ancient", gameKey = "gold", title = "远古门闪红",
            icon = "Textures/ui_hd/pc/sprites/spr_gold_mob.png",
            body = "隐藏远古BOSS破门而入，爆高价传说！",
            choices = {
                { label = "4精秒BOSS", enCost = 4, fx = { gold = 8.0, skill = 3, mo = 5 }, outcome = "暴掉传说坯子，+8.0万币！" },
                { label = "风筝磨血", cost = 0, fx = { gold = 3.4, skill = 2 }, outcome = "稳过远古图，+3.4万币。" },
            },
        },
        {
            id = "gold_amp", gameKey = "gold", title = "老板请垫红字",
            icon = "Textures/ui_hd/portraits/boss_03.png",
            body = "邻桌老板冲红字手抖，出 ¥18 请你点。",
            choices = {
                { label = "接单帮点", cost = 0, fx = { cash = 18, mo = 4 }, outcome = "手稳一次成！老板转来 ¥18。" },
                { label = "专心清疲劳", cost = 0, fx = { gold = 3.1, skill = 1 }, outcome = "不沾手气因果，+3.1万币。" },
            },
        },
        {
            id = "gold_abyss_wish", gameKey = "gold", title = "深渊许愿爆珠",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "免费门票刷出深渊宝珠礼盒，开吗？",
            choices = {
                { label = "自己开礼盒", enCost = 2, fx = { gold = 5.8, mo = 5 }, outcome = "开出可交易宝珠！+5.8万币。" },
                { label = "直接挂拍卖", cost = 0, fx = { cash = 15, mo = 2 }, outcome = "礼盒秒出 +¥15 稳收！" },
            },
        },
        {
            id = "gold_vip_bus", gameKey = "gold", title = "老板包车连刷",
            icon = "Textures/ui_hd/portraits/boss_04.png",
            body = "老板开小号站街求连拖十把升级图！",
            choices = {
                { label = "5精接包车", enCost = 5, fx = { cash = 26, gold = 3.5, skill = 3 }, outcome = "十把速通！到账 ¥26 +3.5万。" },
                { label = "婉拒保手速", cost = 0, fx = { gold = 3.4, skill = 2 }, outcome = "单人清图节奏极稳，+3.4万。" },
            },
        },
        {
            id = "gold_lag_save", gameKey = "gold", title = "险些掉线丢牌",
            icon = "Textures/ui_hd/pc/sprites/spr_gold_hero.png",
            body = "翻牌瞬间网络红字延迟，快抢点拾取！",
            choices = {
                { label = "2精连按捡", enCost = 2, fx = { gold = 4.9, skill = 2, mo = 4 }, outcome = "卡秒抢出黄金牌！+4.9万币。" },
                { label = "等自动邮寄", cost = 0, fx = { gold = 2.1, mo = -1 }, outcome = "系统邮回基本材料，+2.1万。" },
            },
        },
        {
            id = "gold_pink_card", gameKey = "gold", title = "搬砖图爆粉卡",
            icon = "Textures/ui_hd/icons/mat_keycard.png",
            body = "普通格栅门小怪居然掉出一张热门粉卡！",
            choices = {
                { label = "3精升满再卖", enCost = 3, fx = { gold = 7.6, cash = 12, skill = 2 }, outcome = "满属性秒拍！+7.6万 +¥12！" },
                { label = "原卡直接甩", cost = 0, fx = { gold = 4.5, mo = 3 }, outcome = "原坯落袋 +4.5万无色币！" },
            },
        },
        {
            id = "gold_pm_scam", gameKey = "gold", title = "公屏收金私聊",
            icon = "Textures/ui_hd/portraits/npc_abiao.png",
            body = "陌生人私聊双倍收币，发来不明链接。",
            choices = {
                { label = "拉黑不理会", cost = 0, fx = { gold = 2.6, mo = 3 }, outcome = "避坑稳一手，专心刷图 +2.6万。" },
                { label = "走正规集市", enCost = 2, fx = { cash = 16, gold = 1.8 }, outcome = "挂正规摊位秒出，+¥16！" },
            },
        },
        {
            id = "gold_event_box", gameKey = "gold", title = "站街签到礼盒",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "在线时长达标！弹出周末补给箱。",
            choices = {
                { label = "领疲劳药刷", enCost = 2, fx = { gold = 5.2, skill = 2, mo = 3 }, outcome = "喝药多刷一轮，+5.2万币！" },
                { label = "拆成代币卖", cost = 0, fx = { gold = 3.0, mo = 2 }, outcome = "顺手落袋 +3.0万无色币。" },
            },
        },
        {
            id = "gold_bar_duo", gameKey = "gold", title = "同网吧凑四黑",
            icon = "Textures/ui_hd/portraits/patron_05.png",
            body = "后排三个老哥喊同区组队，有网吧经验！",
            choices = {
                { label = "3精凑车刷", enCost = 3, fx = { gold = 6.0, skill = 3, mo = 5 }, outcome = "四人连刷超解压，+6.0万币！" },
                { label = "挂机不凑队", cost = 0, fx = { gold = 2.7, mo = 1 }, outcome = "安安静静稳刷，+2.7万币。" },
            },
        },
        {
            id = "gold_fatigue_pot", gameKey = "gold", title = "邮件送疲劳药",
            icon = "Textures/ui_hd/icons/mat_scroll.png",
            body = "回归活动邮箱躺着三瓶30点疲劳药，刷不刷？",
            choices = {
                { label = "3精连喝刷光", enCost = 3, fx = { gold = 5.6, skill = 2, mo = 3 }, outcome = "一口气清光三轮图！+5.6万币。" },
                { label = "留着明天用", cost = 0, fx = { gold = 2.2, mo = 2 }, outcome = "先把常规图收尾，+2.2万币。" },
            },
        },
        {
            id = "gold_pet_egg", gameKey = "gold", title = "副本掉小宠物蛋",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "稀有绿名怪爆了个可交易附魔宠物蛋！",
            choices = {
                { label = "挂高价拍卖", enCost = 2, fx = { cash = 20, gold = 2.5 }, outcome = "跨区土豪秒拍走！+¥20 +2.5万币。" },
                { label = "拆成材料卖", cost = 0, fx = { gold = 3.4, mo = 1 }, outcome = "直接换无色稳进账 +3.4万币。" },
            },
        },
        {
            id = "gold_patch_fix", gameKey = "gold", title = "维护前急清号",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "公告提示2小时后停机维护，抓紧清号吗？",
            choices = {
                { label = "4精提速清完", enCost = 4, fx = { gold = 7.2, skill = 2, mo = 2 }, outcome = "赶在停服前全清！+7.2万币。" },
                { label = "先清主号", cost = 0, fx = { gold = 3.2, mo = 1 }, outcome = "稳收主号疲劳，+3.2万币。" },
            },
        },
        {
            id = "gold_guild_loan", gameKey = "gold", title = "熟人借钱垫图",
            icon = "Textures/ui_hd/portraits/patron_07.png",
            body = "公会老熟人差 ¥16 买门票，转头给你返分红。",
            choices = {
                { label = "¥16垫票带图", cost = 16, fx = { cash = 28, gold = 4.0, mo = 4 }, outcome = "出货分你大头！回款 ¥28 +4.0万币。" },
                { label = "专注自己刷", cost = 0, fx = { gold = 2.9 }, outcome = "不借钱专心刷自己号，+2.9万币。" },
            },
        },
        {
            id = "gold_white_cube", gameKey = "gold", title = "黑商批量收无色",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "同城工作室喊话现结小额无色，省去手续费。",
            choices = {
                { label = "3精凑一车出", enCost = 3, fx = { cash = 26, skill = 2, mo = 3 }, outcome = "当场微转收款！+¥26。" },
                { label = "留着攒大单", cost = 0, fx = { gold = 3.5, mo = 1 }, outcome = "继续屯货等高价，+3.5万币。" },
            },
        },
        {
            id = "gold_storm_palace", gameKey = "gold", title = "风暴航路暴走",
            minSkill = 20, minDay = 3,
            icon = "Textures/ui_hd/pc/sprites/spr_gold_hero.png",
            body = "熟练够高解锁高难搬砖图，产出大涨！",
            choices = {
                { label = "4精速通航路", enCost = 4, fx = { gold = 8.4, skill = 3, mo = 4 }, outcome = "熟练手法丝滑清屏！+8.4万币。" },
                { label = "低配混经验", cost = 0, fx = { gold = 4.2, skill = 2 }, outcome = "安稳熟图落袋 +4.2万币。" },
            },
        },
        {
            id = "gold_hero_card", gameKey = "gold", title = "竞拍出属强宝珠",
            minSkill = 28, minDay = 4,
            icon = "Textures/ui_hd/market/mkt_dnf_card.png",
            body = "团本翻牌竟进了稀有属强卡竞拍环节！",
            choices = {
                { label = "¥22抢拍转手", cost = 22, fx = { cash = 48, gold = 3.0, mo = 5 }, outcome = "转头加价甩出净赚！+¥48 +3.0万币。" },
                { label = "吃竞拍分红", cost = 0, fx = { gold = 4.8, mo = 3 }, outcome = "坐收队友竞拍分红 +4.8万币。" },
            },
        },
        {
            id = "gold_hell_ticket", gameKey = "gold", title = "门票涨价小行情",
            minSkill = 32, minDay = 5,
            icon = "Textures/ui_hd/icons/mat_ticket.png",
            body = "新版本预告一出，深渊票瞬间涨了30%！",
            choices = {
                { label = "3精全刷出票", enCost = 3, fx = { gold = 8.0, cash = 16, skill = 2 }, outcome = "票价巅峰套现！+¥16 +8.0万币。" },
                { label = "稳刷普通图", cost = 0, fx = { gold = 4.0, mo = 2 }, outcome = "稳刷保底收益 +4.0万币。" },
            },
        },
        {
            id = "gold_dual_macro", gameKey = "gold", title = "双开按键顺手期",
            minSkill = 38, minDay = 6,
            icon = "Textures/ui_hd/pc/sprites/spr_gold_mob.png",
            body = "两个屏幕角色技能CD刚好错开，节奏完美！",
            choices = {
                { label = "4精极限双线", enCost = 4, fx = { gold = 9.2, skill = 3, mo = 5 }, outcome = "左右手同步清图！+9.2万币。" },
                { label = "切单屏省心", cost = 0, fx = { gold = 4.4, mo = 2 }, outcome = "稳妥清图落袋 +4.4万币。" },
            },
        },
        {
            id = "gold_boss_rush", gameKey = "gold", title = "军团本老板包车",
            minSkill = 45, minDay = 7,
            icon = "Textures/ui_hd/icons/cash.png",
            body = "大区老板喊 ¥34 包军团本金卡车，接吗？",
            choices = {
                { label = "5精一拖三带", enCost = 5, fx = { cash = 38, gold = 5.0, skill = 3, mo = 5 }, outcome = "十分钟速通交车！+¥38 +5.0万币。" },
                { label = "继续刷日常", cost = 0, fx = { gold = 4.6, skill = 1 }, outcome = "踏实搬自己账号 +4.6万币。" },
            },
        },
    },
    raid = {
        {
            id = "raid_steps", gameKey = "raid", title = "撤离点有脚步",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
            body = "撤离剩40秒，满编队正往撤离点摸过来！",
            choices = {
                { label = "4精卡点打", enCost = 4, fx = { raid = 5.8, skill = 3, mo = 5 }, outcome = "放倒两人舔满包！+5.8万摸金币。" },
                { label = "布障绕撤", cost = 0, fx = { raid = 2.0, mo = 2 }, outcome = "布障安全上车，+2.0万摸金币。" },
            },
        },
        {
            id = "raid_drop", gameKey = "raid", title = "天降加密空投",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_loot.png",
            body = "加密空投砸在面前，四周枪声四起！",
            choices = {
                { label = "5精偷空投", enCost = 5, fx = { raid = 7.2, cash = 18, mo = 6 }, outcome = "拔出高价芯片溜走！+7.2万 +¥18" },
                { label = "架点收包", cost = 0, fx = { raid = 2.8, skill = 2 }, outcome = "收俩跑刀包，+2.8万摸金币。" },
            },
        },
        {
            id = "raid_safe", gameKey = "raid", title = "未开经理保险",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "经理室保险灯还绿着，小心对面钓鱼！",
            choices = {
                { label = "4精丢闪开", enCost = 4, fx = { raid = 6.5, skill = 3, mo = 4 }, outcome = "闪晕伏地魔拿金表！+6.5万币。" },
                { label = "搜外围撤", cost = 0, fx = { raid = 2.5, mo = 2 }, outcome = "扫完散件安全撤，+2.5万币。" },
            },
        },
        {
            id = "raid_dogtag", gameKey = "raid", title = "捡满配红改枪",
            icon = "Textures/ui_hd/portraits/boss_05.png",
            body = "孤狼大哥掉满配枪，喊加好友 ¥22 赎回。",
            choices = {
                { label = "¥22丢还他", cost = 0, fx = { cash = 22, mo = 4 }, outcome = "讲究江湖道义！大哥秒转 ¥22。" },
                { label = "拆配件带", enCost = 3, fx = { raid = 6.0, skill = 2 }, outcome = "热成像塞安全箱，+6.0万币！" },
            },
        },
        {
            id = "raid_boss", gameKey = "raid", title = "男团巡逻路过",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
            body = "金卡钥匙男团正走过门前，接不接团？",
            choices = {
                { label = "5精清男团", enCost = 5, fx = { raid = 8.4, skill = 4, mo = 5 }, outcome = "卡角清光男团！+8.4万摸金币。" },
                { label = "静步躲过", cost = 0, fx = { raid = 1.8, skill = 1 }, outcome = "静步摸密码箱，+1.8万币。" },
            },
        },
        {
            id = "raid_bridge", gameKey = "raid", title = "大桥收费卡点",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
            body = "唯一过桥点有人架狙，手里背着金砖！",
            choices = {
                { label = "4精强攻桥", enCost = 4, fx = { raid = 6.6, skill = 3 }, outcome = "反狙击清桥成功！+6.6万币。" },
                { label = "下水绕道", cost = 0, fx = { raid = 2.6, mo = 2 }, outcome = "潜水摸到河岸撤离，+2.6万币。" },
            },
        },
        {
            id = "raid_vault", gameKey = "raid", title = "刷出暗室门卡",
            icon = "Textures/ui_hd/icons/mat_keycard.png",
            body = "文件柜摸出一张一次性的红卡钥匙！",
            choices = {
                { label = "3精直冲房", enCost = 3, fx = { raid = 7.4, skill = 2, mo = 5 }, outcome = "暗室刷出呼吸机！+7.4万币。" },
                { label = "把红卡塞箱", cost = 0, fx = { cash = 20, mo = 3 }, outcome = "稳塞保险出局卖，+¥20！" },
            },
        },
        {
            id = "raid_flare", gameKey = "raid", title = "天际红信号弹",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "邻队打完信号弹还没赶到落点！",
            choices = {
                { label = "4精截空投", enCost = 4, fx = { raid = 6.8, cash = 12, skill = 3 }, outcome = "截胡金包秒溜！+6.8万 +¥12。" },
                { label = "绕背抓散兵", cost = 0, fx = { raid = 3.0, skill = 2 }, outcome = "侧翼捡俩散装包，+3.0万币。" },
            },
        },
        {
            id = "raid_medic", gameKey = "raid", title = "残血独狼求饶",
            icon = "Textures/ui_hd/portraits/patron_06.png",
            body = "楼下独狼开麦喊「哥给个止血带留命」！",
            choices = {
                { label = "丢药结伴撤", cost = 0, fx = { cash = 16, raid = 2.2, mo = 4 }, outcome = "哥们送了金表谢礼！+¥16 +2.2万。" },
                { label = "稳一手补掉", enCost = 2, fx = { raid = 4.6, mo = 1 }, outcome = "谨慎清场舔包，+4.6万摸金币。" },
            },
        },
        {
            id = "raid_decode", gameKey = "raid", title = "曼德尔破译台",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_loot.png",
            body = "密码终端剩半分钟完成破译，有人靠近！",
            choices = {
                { label = "4精守终端", enCost = 4, fx = { raid = 7.6, skill = 3, mo = 4 }, outcome = "成功带出曼德尔核！+7.6万币。" },
                { label = "放弃核溜走", cost = 0, fx = { raid = 2.4, mo = 1 }, outcome = "保命优先顺走小件，+2.4万币。" },
            },
        },
        {
            id = "raid_decoy", gameKey = "raid", title = "房区诱饵枪声",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
            body = "楼上响起假人诱饵雷声，真人在隔壁吗？",
            choices = {
                { label = "3精听声抓", enCost = 3, fx = { raid = 5.5, skill = 3 }, outcome = "反抓隔壁老六！+5.5万摸金币。" },
                { label = "趁乱摸隔壁", cost = 0, fx = { raid = 2.9, mo = 2 }, outcome = "顺走一楼机箱显卡，+2.9万币。" },
            },
        },
        {
            id = "raid_sniper", gameKey = "raid", title = "高塔对狙博弈",
            icon = "Textures/ui_hd/portraits/npc_kshen.png",
            body = "对面高塔红点亮了，抢制高点还是撤？",
            choices = {
                { label = "3精先手点", enCost = 3, fx = { raid = 6.2, skill = 3, mo = 4 }, outcome = "一枪爆头收热瞄！+6.2万币。" },
                { label = "走暗道避战", cost = 0, fx = { raid = 2.3, mo = 2 }, outcome = "避开狙线安稳撤，+2.3万币。" },
            },
        },
        {
            id = "raid_convoy", gameKey = "raid", title = "机密车队刷新",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_loot.png",
            body = "公路刷出装甲运钞车，满车金条箱！",
            choices = {
                { label = "5精炸车门", enCost = 5, fx = { raid = 8.8, skill = 4, mo = 5 }, outcome = "扛两条大金条撤离！+8.8万币。" },
                { label = "等混战捡漏", cost = 0, fx = { raid = 3.2, mo = 2 }, outcome = "混战后摸个漏掉的盒，+3.2万。" },
            },
        },
        {
            id = "raid_tunnel", gameKey = "raid", title = "地下暗道捷径",
            icon = "Textures/ui_hd/icons/mat_keycard.png",
            body = "发现一条少人走的排水渠暗道通撤离点。",
            choices = {
                { label = "2精顺暗道搜", enCost = 2, fx = { raid = 4.8, skill = 2 }, outcome = "暗道藏着武器箱！+4.8万币。" },
                { label = "速穿撤离", cost = 0, fx = { raid = 2.2, mo = 3 }, outcome = "零遭遇安全上车，+2.2万币。" },
            },
        },
        {
            id = "raid_mine", gameKey = "raid", title = "雷区边缘金箱",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "警示牌外一米躺着个闪光航空箱！",
            choices = {
                { label = "3精踩点摸", enCost = 3, fx = { raid = 6.1, skill = 2, mo = 4 }, outcome = "极限边沿摸出高价值，+6.1万！" },
                { label = "不冒雷区险", cost = 0, fx = { raid = 2.0, mo = 1 }, outcome = "转身搜路边背包，+2.0万币。" },
            },
        },
        {
            id = "raid_timer", gameKey = "raid", title = "全图仅剩百秒",
            icon = "Textures/ui_hd/icons/mat_ticket.png",
            body = "丢包撤离点已亮灯，背包格刚好塞满！",
            choices = {
                { label = "2精再顺一格", enCost = 2, fx = { raid = 4.4, mo = 3 }, outcome = "倒数三秒换上金杯，+4.4万币！" },
                { label = "踩灯稳稳撤", cost = 0, fx = { raid = 2.7, mo = 2 }, outcome = "稳妥带货落袋，+2.7万币。" },
            },
        },
        {
            id = "raid_heavy", gameKey = "raid", title = "负重红字超载",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_loot.png",
            body = "背了两套六甲重到走不动，扔甲还是打针？",
            choices = {
                { label = "打针强背走", enCost = 4, fx = { raid = 7.0, skill = 2 }, outcome = "肌肉针一扎硬扛撤！+7.0万币。" },
                { label = "拆配件轻装", cost = 0, fx = { raid = 3.3, skill = 1 }, outcome = "留最贵配件疾跑撤，+3.3万币。" },
            },
        },
        {
            id = "raid_audio", gameKey = "raid", title = "精准听声辩位",
            icon = "Textures/ui_hd/portraits/patron_09.png",
            body = "隔墙传来打药清脆声，对面正在打大药！",
            choices = {
                { label = "3精破门抓", enCost = 3, fx = { raid = 5.9, skill = 3, mo = 4 }, outcome = "抓药秒收满改枪！+5.9万币。" },
                { label = "架门口等", cost = 0, fx = { raid = 3.1, skill = 2 }, outcome = "守株待兔稳稳拿下，+3.1万币。" },
            },
        },
        {
            id = "raid_smoke_revive", gameKey = "raid", title = "掩体后抢舔包",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_loot.png",
            body = "前队交火倒两个，掩体快散了要不要摸？",
            choices = {
                { label = "3精借掩体舔走", enCost = 3, fx = { raid = 5.6, skill = 2, mo = 4 }, outcome = "摸走满改M4直接溜！+5.6万币。" },
                { label = "远处收残局", cost = 0, fx = { raid = 2.9, skill = 2 }, outcome = "收点零碎配件撤退，+2.9万币。" },
            },
        },
        {
            id = "raid_boss_guard", gameKey = "raid", title = "巡逻卫队刷脸",
            icon = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
            body = "BOSS副官带队从走廊迎面走来！",
            choices = {
                { label = "4精先手爆头", enCost = 4, fx = { raid = 6.6, skill = 3, mo = 4 }, outcome = "连穿两套四级甲！+6.6万币。" },
                { label = "贴墙放过他", cost = 0, fx = { raid = 2.6, mo = 2 }, outcome = "静步绕开保住战利品，+2.6万币。" },
            },
        },
        {
            id = "raid_vault_code", gameKey = "raid", title = "墙角捡到密码条",
            icon = "Textures/ui_hd/icons/mat_keycard.png",
            body = "办公桌抽屉里竟藏着地下军火库密码！",
            choices = {
                { label = "3精冲库摸金", enCost = 3, fx = { raid = 6.2, skill = 2, mo = 5 }, outcome = "开库抱走整箱金配件！+6.2万币。" },
                { label = "搜外围稳撤", cost = 0, fx = { raid = 3.0, mo = 2 }, outcome = "稳妥带货落袋，+3.0万币。" },
            },
        },
        {
            id = "raid_night_nvg", gameKey = "raid", title = "夜战断电突围",
            icon = "Textures/ui_hd/icons/mat_protect.png",
            body = "地图触发停电机制，没戴夜视仪的人全瞎了！",
            choices = {
                { label = "¥16租夜视镜", cost = 16, fx = { raid = 13.5, skill = 2, mo = 5 }, outcome = "夜视清场满包肥撤！+13.5万币。" },
                { label = "摸墙边直撤", cost = 0, fx = { raid = 2.8, mo = 1 }, outcome = "沿墙稳稳撤出，+2.8万币。" },
            },
        },
        {
            id = "raid_heli_drop", gameKey = "raid", title = "空投砸在百米外",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "绿色空投信号柱刚升起，周围暂时还没枪声。",
            choices = {
                { label = "4精抢空投箱", enCost = 4, fx = { raid = 7.4, skill = 3, mo = 4 }, outcome = "抢先抱走空投物资！+7.4万币。" },
                { label = "绕道摸野区", cost = 0, fx = { raid = 3.2, mo = 2 }, outcome = "避开中心混战稳撤，+3.2万币。" },
            },
        },
        {
            id = "raid_ammo_short", gameKey = "raid", title = "高穿弹药见底",
            icon = "Textures/ui_hd/icons/mat_ticket.png",
            body = "刚拼完一队，五级穿甲弹只剩半匣了！",
            choices = {
                { label = "2精搜包补弹", enCost = 2, fx = { raid = 4.6, skill = 2, mo = 3 }, outcome = "顺便摸出块高纯金条！+4.6万币。" },
                { label = "切副枪速撤", cost = 0, fx = { raid = 2.9, mo = 2 }, outcome = "见好就收安全撤离，+2.9万币。" },
            },
        },
        {
            id = "raid_red_card_room", gameKey = "raid", title = "绝密航天总裁室",
            minSkill = 22, minDay = 3,
            icon = "Textures/ui_hd/market/mkt_raid_goldbar.png",
            body = "总裁室大门居然没人刷卡！保险柜还在闪灯！",
            choices = {
                { label = "4精刷卡清柜", enCost = 4, fx = { raid = 8.6, skill = 3, mo = 5 }, outcome = "保险柜连出两件金货！+8.6万币。" },
                { label = "只搜大厅走", cost = 0, fx = { raid = 3.8, mo = 2 }, outcome = "速摸茶几配件就溜，+3.8万币。" },
            },
        },
        {
            id = "raid_sniper_duel", gameKey = "raid", title = "塔楼狙击对枪",
            minSkill = 28, minDay = 4,
            icon = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
            body = "雷达塔楼有人架狙盯撤离路，手里正好有大狙。",
            choices = {
                { label = "4精反架秒掉", enCost = 4, fx = { raid = 8.2, skill = 4, mo = 5 }, outcome = "一枪放倒带走满改狙！+8.2万币。" },
                { label = "绕地下管道", cost = 0, fx = { raid = 3.6, mo = 2 }, outcome = "走下水道安全回家，+3.6万币。" },
            },
        },
        {
            id = "raid_lab_server", gameKey = "raid", title = "机房刀片服务器",
            minSkill = 34, minDay = 5,
            icon = "Textures/ui_hd/market/mkt_cs_case.png",
            body = "机房角落刷出超高单价军用服务器阵列！",
            choices = {
                { label = "3精塞进保险箱", enCost = 3, fx = { raid = 7.8, cash = 16, skill = 2 }, outcome = "安全箱保底带出值钱货！+¥16 +7.8万。" },
                { label = "拎小件速撤", cost = 0, fx = { raid = 4.0, mo = 2 }, outcome = "轻装奔跑安全撤离，+4.0万币。" },
            },
        },
        {
            id = "raid_escort_boss", gameKey = "raid", title = "带老板跑全装图",
            minSkill = 40, minDay = 6,
            icon = "Textures/ui_hd/icons/cash.png",
            body = "熟客老板出 ¥32 让你带跑绝密全装清一图。",
            choices = {
                { label = "5精护航撤离", enCost = 5, fx = { cash = 36, raid = 5.4, skill = 3, mo = 5 }, outcome = "双双百万撤离！+¥36 +5.4万币。" },
                { label = "单人稳刷一局", cost = 0, fx = { raid = 4.2, skill = 2 }, outcome = "专注保胜率，+4.2万币。" },
            },
        },
        {
            id = "raid_dam_bridge", gameKey = "raid", title = "大坝闸门最后30秒",
            minSkill = 46, minDay = 7,
            icon = "Textures/ui_hd/market/mkt_raid_suit.png",
            body = "闸门拉响全图警报，还剩两箱绝密物资未开！",
            choices = {
                { label = "4精卡秒踩灯", enCost = 4, fx = { raid = 9.8, skill = 3, mo = 6 }, outcome = "最后一秒踏进撤离圈！+9.8万币。" },
                { label = "先撤保本金", cost = 0, fx = { raid = 4.6, mo = 2 }, outcome = "不贪最后一格稳赚 +4.6万币。" },
            },
        },
        {
            id = "raid_tunnel_cache", gameKey = "raid", title = "隧道暗门物资箱",
            minSkill = 15, minDay = 2,
            icon = "Textures/ui_hd/market/mkt_cs_case.png",
            body = "地下隧道岔口闪着微弱蓝光，居然是未搜过的军用箱！",
            choices = {
                { label = "3精搬空物资", enCost = 3, fx = { raid = 6.4, skill = 2, mo = 4 }, outcome = "抱走整盒精密配件！+6.4万币。" },
                { label = "拎轻件速撤", cost = 0, fx = { raid = 3.2, mo = 2 }, outcome = "顺手揣走配件就撤，+3.2万币。" },
            },
        },
    },
    boost = {
        {
            id = "boost_tilt", gameKey = "boost", title = "队友公屏吵架",
            icon = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
            body = "射手打野互喷快挂机，马上要掉星！",
            choices = {
                { label = "3精开麦稳", enCost = 3, fx = { skill = 4, mo = 3, cash = 15 }, outcome = "指挥抢龙翻盘！老板赏 ¥15。" },
                { label = "静音带线", cost = 0, fx = { skill = 2, mo = 1 }, outcome = "屏蔽杂音专心牵制，熟练 +2。" },
            },
        },
        {
            id = "boost_boss", gameKey = "boost", title = "老板加要五杀",
            icon = "Textures/ui_hd/portraits/boss_01.png",
            body = "号主私聊求五杀秀截图，成单另发红包！",
            choices = {
                { label = "5精冲五杀", enCost = 5, fx = { cash = 26, skill = 3, mo = 5 }, outcome = "高地五杀收割！老板秒发 ¥26。" },
                { label = "稳推水晶", cost = 0, fx = { cash = 8, mo = 2 }, outcome = "稳赢优先保星，+¥8 辛苦费。" },
            },
        },
        {
            id = "boost_banpick", gameKey = "boost", title = "撞车市标车队",
            icon = "Textures/ui_hd/pc/sprites/spr_boost_enemy.png",
            body = "对面三个省标连体，号主慌得不行！",
            choices = {
                { label = "4精锁绝活", enCost = 4, fx = { cash = 24, skill = 4, mo = 4 }, outcome = "反烂野区13分平推！赏 ¥24。" },
                { label = "拖后期翻", cost = 0, fx = { skill = 3, mo = 2 }, outcome = "守高地反一波翻盘，熟练 +3。" },
            },
        },
        {
            id = "boost_medal", gameKey = "boost", title = "冲省标差80分",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "老板盯紧战力线：打进前五十加发 ¥22！",
            choices = {
                { label = "4精拿MVP", enCost = 4, fx = { cash = 22, skill = 3, mo = 5 }, outcome = "16.0金牌带飞！秒发 ¥22！" },
                { label = "保分稳推", cost = 0, fx = { cash = 6, skill = 2 }, outcome = "零失误稳赢，收 ¥6 茶水费。" },
            },
        },
        {
            id = "boost_stream", gameKey = "boost", title = "局内撞大主播",
            icon = "Textures/ui_hd/portraits/patron_06.png",
            body = "对面撞车百万粉主播，赢下弹幕全刷你！",
            choices = {
                { label = "3精单杀秀", enCost = 3, fx = { skill = 4, cash = 16, mo = 6 }, outcome = "丝血反杀炸裂弹幕！+¥16。" },
                { label = "跟团推塔", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "运营拿塔稳胜，熟练 +2。" },
            },
        },
        {
            id = "boost_invade", gameKey = "boost", title = "开局反烂蓝区",
            icon = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
            body = "辅助卡视野失误，野区全被三人入侵！",
            choices = {
                { label = "3精换野止损", enCost = 3, fx = { cash = 14, skill = 3, mo = 3 }, outcome = "反拿对面双buff反超！+¥14。" },
                { label = "先清边线", cost = 0, fx = { skill = 2, mo = 1 }, outcome = "发育补刀追回经济，熟练 +2。" },
            },
        },
        {
            id = "boost_dragon", gameKey = "boost", title = "风暴龙王决战",
            icon = "Textures/ui_hd/pc/sprites/spr_boost_enemy.png",
            body = "20分钟龙坑十人集结，一锤定音！",
            choices = {
                { label = "4精卡帧惩", enCost = 4, fx = { cash = 20, skill = 4, mo = 5 }, outcome = "抢龙一波带走！老板赏 ¥20。" },
                { label = "拉扯先秒C", cost = 0, fx = { skill = 3, mo = 2 }, outcome = "切掉双C稳拿龙，熟练 +3。" },
            },
        },
        {
            id = "boost_backdoor", gameKey = "boost", title = "劣势偷家机会",
            icon = "Textures/ui_hd/icons/mat_ticket.png",
            body = "正面打不过，对面五人全露在中路带线！",
            choices = {
                { label = "4精兵线偷家", enCost = 4, fx = { cash = 22, skill = 3, mo = 6 }, outcome = "拆光水晶戏剧翻盘！赏 ¥22。" },
                { label = "回家守塔", cost = 0, fx = { skill = 2, mo = 1 }, outcome = "守住高地拖复活，熟练 +2。" },
            },
        },
        {
            id = "boost_spectate", gameKey = "boost", title = "号主老板观战",
            icon = "Textures/ui_hd/portraits/boss_02.png",
            body = "右上角亮起「好友观战中」，老板看操作！",
            choices = {
                { label = "3精秀一波", enCost = 3, fx = { cash = 18, skill = 3, mo = 4 }, outcome = "越塔双杀帅翻！老板打赏 ¥18。" },
                { label = "稳健控节奏", cost = 0, fx = { cash = 8, skill = 2 }, outcome = "零死亡MVP带躺，+¥8 小费。" },
            },
        },
        {
            id = "boost_outplay", gameKey = "boost", title = "残血一秀三",
            icon = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
            body = "草丛蹲出三个半血追兵，技能刚好转好！",
            choices = {
                { label = "4精拉满反杀", enCost = 4, fx = { cash = 20, skill = 4, mo = 5 }, outcome = "金身躲控反收三杀！+¥20。" },
                { label = "闪现撤退", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "保住全队赏金，熟练 +2。" },
            },
        },
        {
            id = "boost_streak", gameKey = "boost", title = "十连胜晋级赛",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "离老板目标段位只差最后一场晋级赛！",
            choices = {
                { label = "4精全力拿下", enCost = 4, fx = { cash = 24, skill = 3, mo = 5 }, outcome = "12分钟速推晋级！秒结 ¥24。" },
                { label = "平心稳打", cost = 0, fx = { skill = 3, mo = 2 }, outcome = "稳妥赢下晋级局，熟练 +3。" },
            },
        },
        {
            id = "boost_addon", gameKey = "boost", title = "老板临时加钟",
            icon = "Textures/ui_hd/portraits/npc_feijie.png",
            body = "打完顺手问：顺带帮清两把日常加 ¥18？",
            choices = {
                { label = "3精顺手清", enCost = 3, fx = { cash = 18, skill = 2, mo = 3 }, outcome = "五分钟顺手清完，多拿 ¥18！" },
                { label = "先交本单", cost = 0, fx = { skill = 2, mo = 1 }, outcome = "按时交单口碑+1，熟练 +2。" },
            },
        },
        {
            id = "boost_draft", gameKey = "boost", title = "队友秒选脆皮",
            icon = "Textures/ui_hd/pc/sprites/spr_boost_enemy.png",
            body = "五楼补位全选射手，阵容零前排开团！",
            choices = {
                { label = "3精转肉开团", enCost = 3, fx = { cash = 16, skill = 3, mo = 3 }, outcome = "硬切半肉强行开团赢！+¥16。" },
                { label = "带线避正面", cost = 0, fx = { skill = 2, mo = 1 }, outcome = "四一分推偷塔取胜，熟练 +2。" },
            },
        },
        {
            id = "boost_dc", gameKey = "boost", title = "对面中单掉线",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "对线期发现对面中路站塔发呆三分钟！",
            choices = {
                { label = "3精滚穿中路", enCost = 3, fx = { cash = 16, skill = 2, mo = 4 }, outcome = "10分钟速破高地！+¥16。" },
                { label = "稳推控龙", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "不浪稳收局，熟练 +2。" },
            },
        },
        {
            id = "boost_defend", gameKey = "boost", title = "三路超级兵",
            icon = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
            body = "水晶剩一丝血，三路超级兵兵临城下！",
            choices = {
                { label = "5精极限守家", enCost = 5, fx = { cash = 28, skill = 4, mo = 6 }, outcome = "守家团灭反推水晶！+¥28。" },
                { label = "清兵拖CD", cost = 0, fx = { skill = 3, mo = 1 }, outcome = "稳住清线拖到翻盘，熟练 +3。" },
            },
        },
        {
            id = "boost_exact", gameKey = "boost", title = "精准控分接力",
            icon = "Textures/ui_hd/icons/mat_protect.png",
            body = "老板要求只打到指定段位，千万别超！",
            choices = {
                { label = "2精精准停", enCost = 2, fx = { cash = 14, skill = 2, mo = 3 }, outcome = "星数一分不差！老板打赏 ¥14。" },
                { label = "核对交单", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "准点截图验收，熟练 +2。" },
            },
        },
        {
            id = "boost_bp_counter", gameKey = "boost", title = "BP选人针锋相对",
            icon = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
            body = "对面锁了绝活连体婴，一楼让选克制阵！",
            choices = {
                { label = "3精换绝活位", enCost = 3, fx = { cash = 18, skill = 3, mo = 4 }, outcome = "对位打爆三路！老板赏 ¥18。" },
                { label = "拿工具人稳住", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "配合节奏拿下胜局，熟练 +2。" },
            },
        },
        {
            id = "boost_invade", gameKey = "boost", title = "一级反野大乱斗",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "对面三人直奔蓝区反野，拿捏这波节奏！",
            choices = {
                { label = "3精包抄三杀", enCost = 3, fx = { cash = 20, skill = 3, mo = 5 }, outcome = "三级直接起飞推塔！+¥20。" },
                { label = "换野区发育", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "互换资源不亏经济，熟练 +2。" },
            },
        },
        {
            id = "boost_steal_dragon", gameKey = "boost", title = "盲视野抢风暴龙",
            icon = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
            body = "逆风局对面五人抱团开龙，只差一次惩戒！",
            choices = {
                { label = "4精卡血抢龙", enCost = 4, fx = { cash = 26, skill = 3, mo = 6 }, outcome = "龙坑抢下翻盘推基地！+¥26。" },
                { label = "偷拆高地塔", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "换掉双高地拖住节奏，熟练 +2。" },
            },
        },
        {
            id = "boost_duo_boss", gameKey = "boost", title = "老板要求开麦双排",
            icon = "Textures/ui_hd/portraits/boss_03.png",
            body = "女老板发语音要跟着你混躺赢，喊加小费！",
            choices = {
                { label = "3精全程指挥", enCost = 3, fx = { cash = 24, skill = 2, mo = 5 }, outcome = "带出金牌辅助评，红包 +¥24。" },
                { label = "打字稳配合", cost = 0, fx = { cash = 10, skill = 2 }, outcome = "安静带赢一局，+¥10 熟练+2。" },
            },
        },
        {
            id = "boost_ping_spike", gameKey = "boost", title = "团战前网线小抖",
            icon = "Textures/ui_hd/icons/mat_protect.png",
            body = "延迟突然跳红到120ms，大龙团一触即发！",
            choices = {
                { label = "3精预判走位", enCost = 3, fx = { cash = 16, skill = 3, mo = 2 }, outcome = "凭手感躲掉致命控！+¥16。" },
                { label = "等稳再开团", cost = 0, fx = { skill = 2, mo = 1 }, outcome = "避开卡顿期保住胜率，熟练 +2。" },
            },
        },
        {
            id = "boost_smurf_crash", gameKey = "boost", title = "撞车对面也是代",
            icon = "Textures/ui_hd/portraits/patron_08.png",
            body = "看ID对面野辅双排也是同平台接单高手！",
            choices = {
                { label = "4精细节拉满", enCost = 4, fx = { cash = 28, skill = 4, mo = 5 }, outcome = "算准野怪刷新反压！+¥28。" },
                { label = "保C位发育", cost = 0, fx = { skill = 3, mo = 2 }, outcome = "稳扎稳打熬到后期，熟练 +3。" },
            },
        },
        {
            id = "boost_promo_bo5", gameKey = "boost", title = "晋级赛生死局",
            minSkill = 20, minDay = 3,
            icon = "Textures/ui_hd/icons/cash.png",
            body = "老板号正打到关键晋级赛最后一颗星！",
            choices = {
                { label = "4精掏压箱绝活", enCost = 4, fx = { cash = 30, skill = 3, mo = 6 }, outcome = "12分钟平推晋级！老板发 ¥30。" },
                { label = "稳打运营局", cost = 0, fx = { skill = 3, mo = 3 }, outcome = "不冒险稳拿胜场，熟练 +3。" },
            },
        },
        {
            id = "boost_province_badge", gameKey = "boost", title = "冲省标百强战力",
            minSkill = 28, minDay = 4,
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "周日结算前两小时，还差80分上省级标志！",
            choices = {
                { label = "4精连拿金牌", enCost = 4, fx = { cash = 32, skill = 3, mo = 5 }, outcome = "压哨挤进省前五十！+¥32。" },
                { label = "保基础分", cost = 0, fx = { cash = 14, skill = 2 }, outcome = "保住区标交付验收，+¥14。" },
            },
        },
        {
            id = "boost_win_streak", gameKey = "boost", title = "十四连胜不败金身",
            minSkill = 34, minDay = 5,
            icon = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
            body = "战绩已十四连胜，平台派单费额外加码！",
            choices = {
                { label = "3精冲十五连胜", enCost = 3, fx = { cash = 28, skill = 3, mo = 5 }, outcome = "十五连胜横扫全服！+¥28。" },
                { label = "稳住基本盘", cost = 0, fx = { cash = 12, skill = 2 }, outcome = "稳妥推进交单，+¥12。" },
            },
        },
        {
            id = "boost_coach_live", gameKey = "boost", title = "复盘教学额外加钱",
            minSkill = 38, minDay = 5,
            icon = "Textures/ui_hd/portraits/boss_04.png",
            body = "老板看你操作丝滑，出钱买30分钟兵线教学。",
            choices = {
                { label = "3精拆解细节", enCost = 3, fx = { cash = 30, skill = 3, mo = 4 }, outcome = "老板直呼学废了！+¥30。" },
                { label = "发两段攻略", cost = 0, fx = { cash = 12, mo = 2 }, outcome = "简洁指点几句，小费 +¥12。" },
            },
        },
        {
            id = "boost_top100_peak", gameKey = "boost", title = "巅峰赛撞主播车",
            minSkill = 44, minDay = 6,
            icon = "Textures/ui_hd/icons/cash.png",
            body = "高分段排到当红技术主播，弹幕全在看！",
            choices = {
                { label = "5精秀翻全场", enCost = 5, fx = { cash = 38, skill = 4, mo = 6 }, outcome = "残血反杀拿MVP！平台加赏 ¥38。" },
                { label = "稳拿分赢下", cost = 0, fx = { skill = 3, mo = 3 }, outcome = "团队配合拿走胜利，熟练 +3。" },
            },
        },
        {
            id = "boost_rush_deadline", gameKey = "boost", title = "凌晨截单冲刺",
            minSkill = 48, minDay = 7,
            icon = "Textures/ui_hd/icons/mat_ticket.png",
            body = "距离交单倒计时还剩一把，必须速推！",
            choices = {
                { label = "4精拆塔速通", enCost = 4, fx = { cash = 34, skill = 3, mo = 5 }, outcome = "9分钟推平水晶！加急费 +¥34。" },
                { label = "申请延半小时", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "老板爽快同意稳赢，熟练 +2。" },
            },
        },
        {
            id = "boost_champ_cup", gameKey = "boost", title = "赏金赛十连绝世",
            minSkill = 52, minDay = 8,
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "帮客户打十连冠赏金杯赛，差最后一座奖杯！",
            choices = {
                { label = "4精拿下十冠", enCost = 4, fx = { cash = 40, skill = 4, mo = 6 }, outcome = "金杯到手老板狂喜！+¥40。" },
                { label = "先拿九胜保底", cost = 0, fx = { cash = 18, skill = 2 }, outcome = "稳收保底赏金，+¥18。" },
            },
        },
        {
            id = "boost_lane_freeze", gameKey = "boost", title = "极限控线压崩对位",
            icon = "Textures/ui_hd/icons/mat_protect.png",
            body = "卡住两波炮车线，对面边路五分钟不敢出塔！",
            choices = {
                { label = "3精越塔单杀", enCost = 3, fx = { cash = 20, skill = 3, mo = 4 }, outcome = "对位打穿三路崩盘！+¥20。" },
                { label = "稳拿镀层塔皮", cost = 0, fx = { skill = 2, mo = 2 }, outcome = "经济碾压平稳推进，熟练 +2。" },
            },
        },
    },
    companion = {
        {
            id = "comp_meme", gameKey = "companion", title = "水友起哄点歌",
            icon = "Textures/ui_hd/pc/sprites/spr_comp_host.png",
            body = "公屏刷满起哄点歌，接梗就能炸礼物！",
            choices = {
                { label = "4精卖力整活", enCost = 4, fx = { cash = 22, fans = 18, mo = -2 }, outcome = "效果拉满！+¥22 打赏 +18 粉。" },
                { label = "温和唠嗑", cost = 0, fx = { fans = 10, mo = 4 }, outcome = "陪聊半天稳涨 +10 粉。" },
            },
        },
        {
            id = "comp_troll", gameKey = "companion", title = "弹幕来黑粉",
            icon = "Textures/ui_hd/portraits/patron_07.png",
            body = "路人在公屏阴阳带节奏，怎么接最圈粉？",
            choices = {
                { label = "幽默反接梗", enCost = 2, fx = { fans = 16, cash = 15, skill = 2 }, outcome = "逗乐全房路转粉！+¥15 +16 粉。" },
                { label = "低调拉黑", cost = 0, fx = { fans = 6, mo = 2 }, outcome = "干净拉黑保氛围，涨 +6 粉。" },
            },
        },
        {
            id = "comp_pk", gameKey = "companion", title = "女主播邀PK",
            icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png",
            body = "邻房连麦邀打五分钟礼物PK，赢导流量！",
            choices = {
                { label = "4精拉满氛围", enCost = 4, fx = { cash = 25, fans = 24, skill = 2 }, outcome = "险胜拿下PK！+¥25 +24 粉。" },
                { label = "合麦聊家常", cost = 0, fx = { fans = 12, mo = 4 }, outcome = "和气互导流量，涨 12 粉。" },
            },
        },
        {
            id = "comp_custom", gameKey = "companion", title = "富哥定制点歌",
            icon = "Textures/ui_hd/portraits/boss_03.png",
            body = "贵宾点了首怀旧老歌，还指名要网吧味。",
            choices = {
                { label = "3精清唱配音", enCost = 3, fx = { cash = 28, fans = 12, mo = 3 }, outcome = "富哥听上头了！秒赏 ¥28。" },
                { label = "放伴奏聊", cost = 0, fx = { cash = 10, fans = 8 }, outcome = "舒适陪听半小时，+¥10。" },
            },
        },
        {
            id = "comp_duo", gameKey = "companion", title = "水友组队五排",
            icon = "Textures/ui_hd/portraits/patron_03.png",
            body = "四个萌新喊上车娱乐，正好做一期专场！",
            choices = {
                { label = "3精兜底带飞", enCost = 3, fx = { cash = 18, fans = 20, skill = 3 }, outcome = "五连胜带躺！+¥18 +20 粉。" },
                { label = "观战复盘", cost = 0, fx = { fans = 10, skill = 2 }, outcome = "语音指导赢团战，+10 粉。" },
            },
        },
        {
            id = "comp_vip", gameKey = "companion", title = "榜一空降房",
            icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png",
            body = "刚进房的神秘金主直接先点个大墨镜！",
            choices = {
                { label = "3精重点宠粉", enCost = 3, fx = { cash = 32, fans = 20, mo = 5 }, outcome = "榜一顺手补两发礼炮！+¥32。" },
                { label = "礼貌致谢", cost = 0, fx = { cash = 14, fans = 10 }, outcome = "大方谢礼圈一波好感，+¥14。" },
            },
        },
        {
            id = "comp_queue", gameKey = "companion", title = "麦序排队爆满",
            icon = "Textures/ui_hd/pc/sprites/spr_comp_host.png",
            body = "排麦列表排起长队，水友催开快速局！",
            choices = {
                { label = "4精连麦八轮", enCost = 4, fx = { cash = 24, fans = 22, skill = 2 }, outcome = "节奏拉满不断档！+¥24 +22 粉。" },
                { label = "按序慢聊", cost = 0, fx = { fans = 12, mo = 3 }, outcome = "口碑稳稳提升，+12 粉。" },
            },
        },
        {
            id = "comp_story", gameKey = "companion", title = "深夜情感树洞",
            icon = "Textures/ui_hd/portraits/patron_08.png",
            body = "失恋大哥连麦聊人生，弹幕刷「听歌」。",
            choices = {
                { label = "3精走心开导", enCost = 3, fx = { cash = 26, fans = 16, mo = 4 }, outcome = "大哥破涕为笑点个大飞机！+¥26。" },
                { label = "静静伴听", cost = 0, fx = { cash = 12, fans = 9 }, outcome = "温柔陪聊半钟头，+¥12。" },
            },
        },
        {
            id = "comp_rank", gameKey = "companion", title = "双排带妹上分",
            icon = "Textures/ui_hd/portraits/patron_10.png",
            body = "富婆老板约双排冲段位，不赢不要紧。",
            choices = {
                { label = "3精猛C带赢", enCost = 3, fx = { cash = 24, fans = 15, skill = 2 }, outcome = "连赢三把超开心！赏 ¥24。" },
                { label = "逗趣陪玩", cost = 0, fx = { cash = 12, fans = 10 }, outcome = "气氛极佳，稳收 ¥12 订单费。" },
            },
        },
        {
            id = "comp_mic", gameKey = "companion", title = "麦爆电流杂音",
            icon = "Textures/ui_hd/pc/sprites/spr_comp_host.png",
            body = "网吧插线松了突爆麦，弹幕刷「天雷」！",
            choices = {
                { label = "2精速调声卡", enCost = 2, fx = { fans = 14, skill = 2, mo = 3 }, outcome = "机智自嘲救场！反涨 +14 粉。" },
                { label = "重插换接口", cost = 0, fx = { fans = 6, mo = 1 }, outcome = "顺手稳住麦序，+6 粉。" },
            },
        },
        {
            id = "comp_regular", gameKey = "companion", title = "老粉回归续单",
            icon = "Textures/ui_hd/portraits/patron_11.png",
            body = "上次连过的老顾客上线点名续两小时！",
            choices = {
                { label = "3精专属伺候", enCost = 3, fx = { cash = 28, fans = 14, mo = 5 }, outcome = "老粉直接预付续钟！+¥28。" },
                { label = "正常接单", cost = 0, fx = { cash = 14, fans = 8 }, outcome = "老客熟门熟路，+¥14。" },
            },
        },
        {
            id = "comp_meme2", gameKey = "companion", title = "抽象热梗刷屏",
            icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png",
            body = "全网新热梗空降弹幕，快接住这波流量！",
            choices = {
                { label = "3精现场二创", enCost = 3, fx = { cash = 20, fans = 26, skill = 2 }, outcome = "切片被传火！暴涨 +26 粉 +¥20。" },
                { label = "微笑附和", cost = 0, fx = { fans = 11, mo = 3 }, outcome = "顺流蹭了一波热度，+11 粉。" },
            },
        },
        {
            id = "comp_collab", gameKey = "companion", title = "大区连麦串门",
            icon = "Textures/ui_hd/portraits/patron_12.png",
            body = "隔壁热门房主播顺道过来串门聊天。",
            choices = {
                { label = "3精热情互动", enCost = 3, fx = { fans = 25, cash = 16, mo = 4 }, outcome = "对面水友全点关注！+25 粉。" },
                { label = "礼貌互关", cost = 0, fx = { fans = 12, mo = 2 }, outcome = "互换名片稳涨 +12 粉。" },
            },
        },
        {
            id = "comp_hall_buy", gameKey = "companion", title = "大佬包场点歌",
            icon = "Textures/ui_hd/portraits/boss_06.png",
            body = "进房土豪喊「今晚歌单我包了」刷起礼物！",
            choices = {
                { label = "4精连唱五首", enCost = 4, fx = { cash = 34, fans = 20, mo = 4 }, outcome = "嗓子都值了！到账 ¥34 红包。" },
                { label = "挑拿手两首", cost = 0, fx = { cash = 16, fans = 10 }, outcome = "轻松拿下打赏 +¥16。" },
            },
        },
        {
            id = "comp_duet", gameKey = "companion", title = "水友神仙合唱",
            icon = "Textures/ui_hd/portraits/patron_04.png",
            body = "随机连上个麦霸水友音色绝佳，公屏刷「再唱」！",
            choices = {
                { label = "3精完美和声", enCost = 3, fx = { cash = 22, fans = 24, mo = 5 }, outcome = "双人神配合炸房！+¥22 +24 粉。" },
                { label = "捧场鼓掌", cost = 0, fx = { fans = 14, mo = 4 }, outcome = "弹幕气氛超好，+14 粉。" },
            },
        },
        {
            id = "comp_late", gameKey = "companion", title = "深夜水友加钟",
            icon = "Textures/ui_hd/portraits/boss_07.png",
            body = "夜深人静，守着房间的几个老哥舍不得走。",
            choices = {
                { label = "3精陪唠加钟", enCost = 3, fx = { cash = 24, fans = 15, mo = 3 }, outcome = "夜猫老哥众筹礼物！+¥24。" },
                { label = "互道晚安", cost = 0, fx = { fans = 9, mo = 4 }, outcome = "留住高粘性铁粉，+9 粉。" },
            },
        },
        {
            id = "comp_story", gameKey = "companion", title = "老哥树洞连线",
            icon = "Textures/ui_hd/portraits/patron_06.png",
            body = "有位深夜加班的哥们连麦讲职场烦心事。",
            choices = {
                { label = "3精耐心开导", enCost = 3, fx = { cash = 20, fans = 18, mo = 4 }, outcome = "感动全房刷赞！打赏 ¥20 +18粉。" },
                { label = "送首歌安慰", cost = 0, fx = { fans = 12, mo = 3 }, outcome = "弹幕直呼暖心，涨粉 +12。" },
            },
        },
        {
            id = "comp_dialect", gameKey = "companion", title = "方言配音名场面",
            icon = "Textures/ui_hd/pc/sprites/spr_comp_host.png",
            body = "水友花钱点名让你用家乡话念中二台词！",
            choices = {
                { label = "2精放飞演技", enCost = 2, fx = { cash = 18, fans = 20, mo = 6 }, outcome = "整活切片火了！+¥18 +20粉。" },
                { label = "普通话朗诵", cost = 0, fx = { cash = 8, fans = 8 }, outcome = "小逗笑一波，+¥8 +8粉。" },
            },
        },
        {
            id = "comp_pk_rematch", gameKey = "companion", title = "隔壁主播喊连线PK",
            icon = "Textures/ui_hd/portraits/boss_02.png",
            body = "粉丝量相近的主播邀你打一局五分钟才艺PK。",
            choices = {
                { label = "4精拉满整活", enCost = 4, fx = { cash = 30, fans = 25, mo = 5 }, outcome = "大哥卡秒偷塔险胜！+¥30 +25粉。" },
                { label = "友好互串门", cost = 0, fx = { fans = 14, mo = 3 }, outcome = "双向导流涨粉 +14。" },
            },
        },
        {
            id = "comp_fan_badge", gameKey = "companion", title = "老粉点亮灯牌",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "前排十来个水友凑热闹集体续灯牌冲榜！",
            choices = {
                { label = "2精点名感谢", enCost = 2, fx = { cash = 16, fans = 16, mo = 4 }, outcome = "老粉很有面子加刷！+¥16 +16粉。" },
                { label = "公屏打字谢", cost = 0, fx = { cash = 8, fans = 9 }, outcome = "稳稳维持粉丝群活跃，+¥8。" },
            },
        },
        {
            id = "comp_bgm_jam", gameKey = "companion", title = "网吧背景杂音整活",
            icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png",
            body = "后排大叔喊老板加泡面的声音被麦收进去了！",
            choices = {
                { label = "2精顺势接梗", enCost = 2, fx = { cash = 15, fans = 22, mo = 5 }, outcome = "弹幕笑成一片刷礼物！+¥15 +22粉。" },
                { label = "一键静音处理", cost = 0, fx = { fans = 10, mo = 2 }, outcome = "稳住专业人设，+10 粉。" },
            },
        },
        {
            id = "comp_blind_song", gameKey = "companion", title = "听前奏猜歌挑战",
            icon = "Textures/ui_hd/icons/mat_scroll.png",
            body = "水友刷小礼物考你老歌库，猜对加倍打赏！",
            choices = {
                { label = "3精全接下来", enCost = 3, fx = { cash = 24, fans = 18, mo = 4 }, outcome = "十首全中震惊弹幕！+¥24。" },
                { label = "随缘猜几首", cost = 0, fx = { cash = 10, fans = 9 }, outcome = "猜中几首气氛不错，+¥10。" },
            },
        },
        {
            id = "comp_vip_birthday", gameKey = "companion", title = "铁粉生日包场庆",
            minSkill = 20, minDay = 3,
            icon = "Textures/ui_hd/portraits/boss_05.png",
            body = "群里老大哥过生日，包一小时排面！",
            choices = {
                { label = "4精专属生日曲", enCost = 4, fx = { cash = 38, fans = 22, mo = 5 }, outcome = "大哥感动连刷礼花！+¥38 +22粉。" },
                { label = "群里发祝福", cost = 0, fx = { cash = 14, fans = 12 }, outcome = "大哥意思了一下 +¥14。" },
            },
        },
        {
            id = "comp_hot_clip", gameKey = "companion", title = "昨夜高光上热榜",
            minSkill = 26, minDay = 4,
            icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png",
            body = "水友剪的昨夜连麦切片上了同类推荐榜！",
            choices = {
                { label = "3精接住新流量", enCost = 3, fx = { cash = 28, fans = 32, mo = 5 }, outcome = "直播间涌进百人新粉！+¥28 +32粉。" },
                { label = "照常流程聊", cost = 0, fx = { fans = 18, mo = 3 }, outcome = "自然转化留下一批铁粉 +18粉。" },
            },
        },
        {
            id = "comp_brand_shout", gameKey = "companion", title = "外设小店口播单",
            minSkill = 32, minDay = 5,
            icon = "Textures/ui_hd/icons/cash.png",
            body = "本地外设小老板出 ¥35 让你口播一条耳机折扣。",
            choices = {
                { label = "3精自然植入", enCost = 3, fx = { cash = 35, skill = 2, mo = 3 }, outcome = "丝滑念完广告不掉粉！+¥35。" },
                { label = "只接纯点歌", cost = 0, fx = { fans = 16, mo = 4 }, outcome = "保住直播间纯净体验，+16 粉。" },
            },
        },
        {
            id = "comp_midnight_radio", gameKey = "companion", title = "零点网吧电台专场",
            minSkill = 38, minDay = 6,
            icon = "Textures/ui_hd/portraits/boss_01.png",
            body = "夜深声卡状态极佳，路人点进来都不走了。",
            choices = {
                { label = "4精做满专场", enCost = 4, fx = { cash = 42, fans = 28, mo = 5 }, outcome = "深夜电台礼物刷屏！+¥42 +28粉。" },
                { label = "早点收播休息", cost = 0, fx = { cash = 16, fans = 14 }, outcome = "稳稳收尾，+¥16 +14粉。" },
            },
        },
        {
            id = "comp_duo_game", gameKey = "companion", title = "老板雇车开黑暖场",
            minSkill = 44, minDay = 7,
            icon = "Textures/ui_hd/portraits/boss_08.png",
            body = "老板花 ¥40 约你在暖心接一单高价连麦带玩。",
            choices = {
                { label = "4精全程高情商", enCost = 4, fx = { cash = 44, skill = 3, mo = 5 }, outcome = "老板五星好评加小费！+¥44。" },
                { label = "接短时半小时", cost = 0, fx = { cash = 20, fans = 10 }, outcome = "轻松完成短单，+¥20。" },
            },
        },
        {
            id = "comp_guild_gala", gameKey = "companion", title = "公会歌会压轴位",
            minSkill = 50, minDay = 8,
            icon = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png",
            body = "语音厅管理排你做今晚压轴节目，流量最大！",
            choices = {
                { label = "5精全力压轴", enCost = 5, fx = { cash = 52, fans = 36, skill = 3, mo = 6 }, outcome = "全场火箭刷屏登榜首！+¥52 +36粉。" },
                { label = "唱一首收工", cost = 0, fx = { cash = 22, fans = 16 }, outcome = "拿稳压轴保底分成，+¥22。" },
            },
        },
        {
            id = "comp_mic_test", gameKey = "companion", title = "声卡调试出神效",
            icon = "Textures/ui_hd/gear/gear_mic.png",
            body = "调完新声卡混响参数，公屏水友惊呼质感拉满！",
            choices = {
                { label = "3精连唱试音", enCost = 3, fx = { cash = 20, fans = 20, skill = 2, mo = 4 }, outcome = "试音收到一堆打赏！+¥20 +20粉。" },
                { label = "正常播完时段", cost = 0, fx = { fans = 12, mo = 3 }, outcome = "音质稳住新水友，+12 粉。" },
            },
        },
        {
            id = "comp_team_cheer", gameKey = "companion", title = "水友组团冲榜点歌",
            minSkill = 18, minDay = 3,
            icon = "Textures/ui_hd/icons/cash.png",
            body = "老水友拉了五个人进房点合唱串烧！",
            choices = {
                { label = "3精连麦合唱", enCost = 3, fx = { cash = 26, fans = 24, mo = 5 }, outcome = "合唱气氛超燃礼物飞起！+¥26 +24粉。" },
                { label = "清唱一首答谢", cost = 0, fx = { cash = 10, fans = 12 }, outcome = "稳收心意打赏 +¥10 +12粉。" },
            },
        },
    },
    private = {
        {
            id = "priv_boss", gameKey = "private", title = "沙城BOSS混战",
            icon = "Textures/ui_hd/pc/sprites/spr_priv_boss.png",
            body = "大行会跨服清场，地上散落无主元宝！",
            choices = {
                { label = "4精隐身偷捡", enCost = 4, fx = { private = 9.0, cash = 16 }, outcome = "混战边缘顺走元宝！+9.0万 +¥16。" },
                { label = "蹲安全刷新", cost = 0, fx = { private = 3.5, mo = 2 }, outcome = "安稳刷精英怪，+3.5万元宝。" },
            },
        },
        {
            id = "priv_stall", gameKey = "private", title = "退坑甩货清仓",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "土豪退游全仓元宝 ¥18 骨折清出！",
            choices = {
                { label = "¥18全收", cost = 18, fx = { private = 18.0, mo = 4 }, outcome = "秒吃下！净赚 +18万元宝！" },
                { label = "绕道避坑", cost = 0, fx = { private = 2.0 }, outcome = "避坑专心打怪，+2万元宝。" },
            },
        },
        {
            id = "priv_forge", gameKey = "private", title = "大佬借欧点刀",
            icon = "Textures/ui_hd/portraits/boss_08.png",
            body = "行会大佬冲屠龙最后一级，出 ¥20 请你点。",
            choices = {
                { label = "收¥20帮按", cost = 0, fx = { cash = 20, mo = 5 }, outcome = "金光一次成了！大佬秒转 ¥20。" },
                { label = "继续蹲怪", enCost = 3, fx = { private = 7.5, skill = 2 }, outcome = "连蹲两只教主，+7.5万元宝。" },
            },
        },
        {
            id = "priv_siege", gameKey = "private", title = "暗殿爆特戒碎",
            icon = "Textures/ui_hd/pc/sprites/spr_priv_hero.png",
            body = "地下密道无人看守，地上亮着特戒碎片！",
            choices = {
                { label = "4精抢包瞬飞", enCost = 4, fx = { private = 10.5, cash = 12 }, outcome = "瞬飞回城！+10.5万元宝 +¥12。" },
                { label = "清外圈小怪", cost = 0, fx = { private = 3.2, mo = 2 }, outcome = "稳清外圈小怪，+3.2万元宝。" },
            },
        },
        {
            id = "priv_firstkill", gameKey = "private", title = "教主首杀红榜",
            icon = "Textures/ui_hd/pc/sprites/spr_priv_boss.png",
            body = "刚开服的新地图教主没人抢，首杀有奖！",
            choices = {
                { label = "4精单卡首杀", enCost = 4, fx = { private = 11.5, skill = 2, mo = 5 }, outcome = "全服公告首杀！+11.5万元宝。" },
                { label = "打外围精英", cost = 0, fx = { private = 4.0, mo = 2 }, outcome = "外围小怪照爆，+4.0万元宝。" },
            },
        },
        {
            id = "priv_guild_pay", gameKey = "private", title = "行会攻城发薪",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "昨晚攻沙胜利，行会正在统计在场分红！",
            choices = {
                { label = "领元宝分红", cost = 0, fx = { private = 7.2, mo = 4 }, outcome = "分红进包 +7.2万元宝！" },
                { label = "折算领绿泡泡", cost = 0, fx = { cash = 15, mo = 3 }, outcome = "会长直接发来 ¥15 红包！" },
            },
        },
        {
            id = "priv_merge", gameKey = "private", title = "跨区合服福利",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "合服补偿邮箱发来大批绑元和双倍卷！",
            choices = {
                { label = "3精趁双倍刷", enCost = 3, fx = { private = 9.5, skill = 2 }, outcome = "狂爆一波材料，+9.5万元宝。" },
                { label = "拆盒保底吃", cost = 0, fx = { private = 4.2, mo = 2 }, outcome = "安稳领走 +4.2万元宝。" },
            },
        },
        {
            id = "priv_pk_drop", gameKey = "private", title = "野外红名爆装",
            icon = "Textures/ui_hd/pc/sprites/spr_priv_hero.png",
            body = "桥头两个红名大佬同归于尽，装备掉一地！",
            choices = {
                { label = "3精冲上前捡", enCost = 3, fx = { private = 10.0, cash = 10, mo = 4 }, outcome = "顺手捞走战靴！+10万元宝。" },
                { label = "捡边角药水", cost = 0, fx = { private = 3.6, mo = 1 }, outcome = "拾点散装回收，+3.6万元宝。" },
            },
        },
        {
            id = "priv_whale_buy", gameKey = "private", title = "老板急收元宝",
            icon = "Textures/ui_hd/portraits/boss_04.png",
            body = "行会土豪冲战力榜，现收一口价元宝！",
            choices = {
                { label = "3精连夜刷供", enCost = 3, fx = { cash = 22, private = 3.0 }, outcome = "现结出给老板！+¥22 +3万元宝。" },
                { label = "留着自己用", cost = 0, fx = { private = 5.0, mo = 2 }, outcome = "自己收编强化，+5.0万元宝。" },
            },
        },
        {
            id = "priv_siege_war", gameKey = "private", title = "限时皇宫夺旗",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "皇宫门口人仰马翻，旗手血线见底！",
            choices = {
                { label = "4精护旗到底", enCost = 4, fx = { private = 9.8, cash = 14, mo = 5 }, outcome = "守到读秒结束！+9.8万 +¥14。" },
                { label = "边缘打输出", cost = 0, fx = { private = 4.0, mo = 2 }, outcome = "混满参与奖，+4.0万元宝。" },
            },
        },
        {
            id = "priv_secret", gameKey = "private", title = "秘境刷双倍柱",
            icon = "Textures/ui_hd/icons/mat_scroll.png",
            body = "挂机图偶遇隐藏传送门，掉率翻倍！",
            choices = {
                { label = "4精清光秘境", enCost = 4, fx = { private = 11.0, skill = 2 }, outcome = "满包金条回城！+11.0万元宝。" },
                { label = "挂门口捡", cost = 0, fx = { private = 4.1, mo = 2 }, outcome = "顺带蹭了几只怪，+4.1万元宝。" },
            },
        },
        {
            id = "priv_recycle", gameKey = "private", title = "装备限时回收",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "官方限时开启首爆现金回收活动！",
            choices = {
                { label = "3精冲首爆", enCost = 3, fx = { cash = 24, private = 4.5, mo = 5 }, outcome = "抢到首爆名额！+¥24 +4.5万。" },
                { label = "换元宝袋", cost = 0, fx = { private = 5.2, mo = 2 }, outcome = "回收换出 +5.2万元宝。" },
            },
        },
        {
            id = "priv_rebirth", gameKey = "private", title = "转生材料紧俏",
            icon = "Textures/ui_hd/icons/mat_protect.png",
            body = "全服卡三转材料，拍卖一口价秒空！",
            choices = {
                { label = "3精蹲材料", enCost = 3, fx = { private = 8.6, cash = 12 }, outcome = "连出三个转生石！+8.6万 +¥12。" },
                { label = "摆摊随缘", cost = 0, fx = { private = 3.8, mo = 1 }, outcome = "摆摊顺卖出去，+3.8万元宝。" },
            },
        },
        {
            id = "priv_clear", gameKey = "private", title = "挂机清场风波",
            icon = "Textures/ui_hd/pc/sprites/spr_priv_boss.png",
            body = "有陌生小队来你挂机点清人抢怪！",
            choices = {
                { label = "3精反杀保点", enCost = 3, fx = { private = 8.0, skill = 2, mo = 4 }, outcome = "把对面赶回安全区！+8.0万。" },
                { label = "换条线挂", cost = 0, fx = { private = 3.0, mo = 1 }, outcome = "换线清净继续挂，+3.0万元宝。" },
            },
        },
        {
            id = "priv_flag", gameKey = "private", title = "跨服夺旗战",
            icon = "Textures/ui_hd/pc/sprites/spr_priv_hero.png",
            body = "跨服战场开启，帮派指挥喊全员支援！",
            choices = {
                { label = "4精冲锋夺旗", enCost = 4, fx = { private = 9.5, cash = 14, mo = 4 }, outcome = "扛旗回阵赢了！+9.5万 +¥14。" },
                { label = "蹲家守点", cost = 0, fx = { private = 4.4, mo = 2 }, outcome = "稳拿守旗功勋，+4.4万元宝。" },
            },
        },
        {
            id = "priv_rank", gameKey = "private", title = "战力冲榜结算",
            icon = "Textures/ui_hd/icons/mat_ticket.png",
            body = "距离午夜榜结算差10分钟，抢前十吗？",
            choices = {
                { label = "3精偷榜名次", enCost = 3, fx = { private = 8.8, mo = 5 }, outcome = "卡秒挤进前十！+8.8万元宝。" },
                { label = "保底领低保", cost = 0, fx = { private = 4.0, mo = 2 }, outcome = "省药安稳领低保，+4.0万元宝。" },
            },
        },
        {
            id = "priv_boss_spawn", gameKey = "private", title = "暗之教主刚刷新",
            icon = "Textures/ui_hd/pc/sprites/spr_priv_boss.png",
            body = "全服公告暗之祖玛教主在三层拐角刷了！",
            choices = {
                { label = "4精卡点抢怪", enCost = 4, fx = { private = 10.2, skill = 2, mo = 4 }, outcome = "独吞满地金光柱！+10.2万元宝。" },
                { label = "继续挂外围", cost = 0, fx = { private = 4.2, mo = 1 }, outcome = "避开红名混战稳刷，+4.2万元宝。" },
            },
        },
        {
            id = "priv_red_name", gameKey = "private", title = "红名大佬爆装备",
            icon = "Textures/ui_hd/pc/sprites/spr_priv_hero.png",
            body = "安全区外两个红名互相劈砍，快残血了！",
            choices = {
                { label = "3精补刀捡装", enCost = 3, fx = { private = 9.4, mo = 5 }, outcome = "捡到极品麻痹坯转手！+9.4万元宝。" },
                { label = "站安全区看", cost = 0, fx = { private = 3.5, mo = 2 }, outcome = "不凑热闹稳挂机，+3.5万元宝。" },
            },
        },
        {
            id = "priv_merge_rush", gameKey = "private", title = "合区前元宝抢购",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "听小道消息今晚要合区，土豪全在扫元宝！",
            choices = {
                { label = "3精连挂加出", enCost = 3, fx = { cash = 20, private = 5.0, mo = 4 }, outcome = "趁涨价出一笔现货！+¥20 +5.0万。" },
                { label = "留着等攻城", cost = 0, fx = { private = 4.5, mo = 2 }, outcome = "等攻城战再吃高价，+4.5万元宝。" },
            },
        },
        {
            id = "priv_bless_oil", gameKey = "private", title = "祝福油连喝上七",
            icon = "Textures/ui_hd/icons/mat_scroll.png",
            body = "包里攒了十瓶祝福油，武器正好+6幸运！",
            choices = {
                { label = "2精连点冲七", enCost = 2, fx = { private = 8.4, skill = 2, mo = 5 }, outcome = "幸运+7刀刀最高攻！+8.4万元宝。" },
                { label = "直接卖油瓶", cost = 0, fx = { cash = 12, private = 2.0 }, outcome = "卖油稳赚不冒风险，+¥12 +2.0万。" },
            },
        },
        {
            id = "priv_guild_call", gameKey = "private", title = "沙巴克密道偷袭",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "行会老大语音喊所有人走密道摸进皇宫！",
            choices = {
                { label = "4精冲皇宫拿赏", enCost = 4, fx = { cash = 18, private = 7.5, mo = 5 }, outcome = "帮派守住皇宫发分红！+¥18 +7.5万。" },
                { label = "外围守复活点", cost = 0, fx = { private = 4.3, mo = 2 }, outcome = "捡了波残局元宝，+4.3万元宝。" },
            },
        },
        {
            id = "priv_escort_car", gameKey = "private", title = "双倍押镖时段",
            icon = "Textures/ui_hd/icons/mat_ticket.png",
            body = "双倍押镖开启，不过路上专蹲劫镖红名！",
            choices = {
                { label = "3精找大号护送", enCost = 3, fx = { private = 9.0, skill = 2, mo = 3 }, outcome = "平安交镖领双倍！+9.0万元宝。" },
                { label = "领单倍安全镖", cost = 0, fx = { private = 4.2, mo = 2 }, outcome = "稳妥落袋不冒风险，+4.2万元宝。" },
            },
        },
        {
            id = "priv_wing_upgrade", gameKey = "private", title = "熔炼出高阶魂石",
            icon = "Textures/ui_hd/icons/mat_protect.png",
            body = "分解一包紫装居然熔出两颗极品魂石！",
            choices = {
                { label = "2精喊价甩行会", enCost = 2, fx = { cash = 16, private = 4.6, mo = 4 }, outcome = "行会土豪直接秒！+¥16 +4.6万。" },
                { label = "挂拍卖慢慢出", cost = 0, fx = { private = 4.8, mo = 2 }, outcome = "稳定挂单入账 +4.8万元宝。" },
            },
        },
        {
            id = "priv_tower_floor9", gameKey = "private", title = "通天塔顶层连刷",
            minSkill = 20, minDay = 3,
            icon = "Textures/ui_hd/pc/sprites/spr_priv_boss.png",
            body = "全服只有两队能爬上通天塔九层！",
            choices = {
                { label = "4精速清九层", enCost = 4, fx = { private = 11.8, skill = 3, mo = 5 }, outcome = "独占顶层双BOSS！+11.8万元宝。" },
                { label = "刷七层稳产出", cost = 0, fx = { private = 4.9, skill = 1 }, outcome = "省大药稳步搬砖，+4.9万元宝。" },
            },
        },
        {
            id = "priv_vip_pack", gameKey = "private", title = "区霸包月供元宝",
            minSkill = 28, minDay = 4,
            icon = "Textures/ui_hd/icons/cash.png",
            body = "本区第一战士密你长期现结收元宝货！",
            choices = {
                { label = "4精交一波大货", enCost = 4, fx = { cash = 28, private = 6.5, mo = 5 }, outcome = "老板痛快转款立大客！+¥28 +6.5万。" },
                { label = "先清零散挂单", cost = 0, fx = { private = 5.0, mo = 2 }, outcome = "稳打稳算不压货，+5.0万元宝。" },
            },
        },
        {
            id = "priv_cross_boss", gameKey = "private", title = "跨服魔龙岭抢首杀",
            minSkill = 34, minDay = 5,
            icon = "Textures/ui_hd/pc/sprites/spr_priv_hero.png",
            body = "跨服首杀赏金高达几十万元宝，两服混战！",
            choices = {
                { label = "4精摸尾刀抢红", enCost = 4, fx = { private = 13.0, cash = 16, skill = 3 }, outcome = "最后一道烈火劈出首杀！+¥16 +13.0万。" },
                { label = "清周边小精英", cost = 0, fx = { private = 5.4, mo = 2 }, outcome = "安全捞走边角料 +5.4万元宝。" },
            },
        },
        {
            id = "priv_dual_farm", gameKey = "private", title = "双号卡屏刷幻境",
            minSkill = 40, minDay = 6,
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "法道双开卡好卡怪点，半小时一包元宝！",
            choices = {
                { label = "3精双线引怪", enCost = 3, fx = { private = 12.2, skill = 3, mo = 4 }, outcome = "满屏火墙烧不停！+12.2万元宝。" },
                { label = "挂单号自动拾", cost = 0, fx = { private = 5.5, mo = 2 }, outcome = "轻松挂机省心 +5.5万元宝。" },
            },
        },
        {
            id = "priv_gm_rebate", gameKey = "private", title = "攻城返利稳出金",
            minSkill = 46, minDay = 7,
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "趁着服还稳，行会老板催你赶紧变现一波。",
            choices = {
                { label = "3精连夜拆出", enCost = 3, fx = { cash = 32, private = 6.0, mo = 5 }, outcome = "提前落袋为安最香！+¥32 +6.0万。" },
                { label = "再多刷一轮", cost = 0, fx = { private = 6.0, skill = 2 }, outcome = "继续滚大元宝池，+6.0万元宝。" },
            },
        },
        {
            id = "priv_top_artifact", gameKey = "private", title = "神兵锻造出极品",
            minSkill = 50, minDay = 8,
            icon = "Textures/ui_hd/market/mkt_priv_blade.png",
            body = "免费攒的锻造铁刚好打出一把极品暴击刀！",
            choices = {
                { label = "4精挂行会竞拍", enCost = 4, fx = { cash = 36, private = 8.0, mo = 6 }, outcome = "两位土豪竞价抬高！+¥36 +8.0万。" },
                { label = "直接换元宝", cost = 0, fx = { private = 7.2, mo = 3 }, outcome = "秒换大量元宝，+7.2万。" },
            },
        },
        {
            id = "priv_night_raid", gameKey = "private", title = "午夜摸尸抢遗落装",
            icon = "Textures/ui_hd/pc/sprites/spr_priv_hero.png",
            body = "沙城外墙火拼刚停，地上一堆没人捡的药和卷轴！",
            choices = {
                { label = "3精全扫进包", enCost = 3, fx = { private = 8.6, skill = 2, mo = 4 }, outcome = "白捡一包祝福油和元宝！+8.6万。" },
                { label = "只捡元宝撤", cost = 0, fx = { private = 4.2, mo = 2 }, outcome = "不贪装备见好就收，+4.2万。" },
            },
        },
    },
    account = {
        {
            id = "acc_pet", gameKey = "account", title = "藏宝楼漏价胚",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "秒表刷到少打一位的多技胚子，仅 ¥35！",
            choices = {
                { label = "¥35秒拍转", cost = 35, fx = { cash = 78, skill = 2, mo = 8 }, outcome = "抢拍转卖 +¥78，净赚 ¥43！" },
                { label = "带队抓鬼", cost = 0, fx = { cash = 18, mo = 2 }, outcome = "多刷一轮环任务，+¥18。" },
            },
        },
        {
            id = "acc_boss", gameKey = "account", title = "五开触发秘境",
            icon = "Textures/ui_hd/pc/sprites/spr_acc_hero1.png",
            body = "副本弹窗刷出隐藏秘境门，冲不冲？",
            choices = {
                { label = "4精冲隐藏", enCost = 4, fx = { cash = 38, skill = 3, mo = 5 }, outcome = "爆双特技书和内丹！+¥38！" },
                { label = "领常规箱", cost = 0, fx = { cash = 14, mo = 1 }, outcome = "速通开普通箱，+¥14。" },
            },
        },
        {
            id = "acc_guild", gameKey = "account", title = "帮战缺五开队",
            icon = "Textures/ui_hd/portraits/patron_04.png",
            body = "邻帮帮战掉线，喊 ¥32 急招敏五开救场！",
            choices = {
                { label = "4精进场救", enCost = 4, fx = { cash = 32, skill = 3, mo = 4 }, outcome = "三回合点杀主力！秒结 ¥32！" },
                { label = "清日常环", cost = 0, fx = { cash = 16, skill = 1 }, outcome = "清空二十环师门，+¥16。" },
            },
        },
        {
            id = "acc_box", gameKey = "account", title = "掉落五份五宝",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "降妖伏魔一次出五宝！挖图还是甩摊？",
            choices = {
                { label = "高价甩摆摊", cost = 0, fx = { cash = 28, mo = 3 }, outcome = "溢价五宝秒清！+¥28。" },
                { label = "3精挖高图", enCost = 3, fx = { cash = 44, skill = 2 }, outcome = "挖出高偷袭秒卖！+¥44！" },
            },
        },
        {
            id = "acc_book", gameKey = "account", title = "副本出高兽诀",
            icon = "Textures/ui_hd/icons/mat_scroll.png",
            body = "五个号开宝箱同时闪光出高级魔诀！",
            choices = {
                { label = "3精挂藏宝楼", enCost = 3, fx = { cash = 46, skill = 2, mo = 5 }, outcome = "藏宝楼秒拍变现！+¥46。" },
                { label = "摆摊现结", cost = 0, fx = { cash = 24, mo = 2 }, outcome = "建邺摆摊秒出，+¥24。" },
            },
        },
        {
            id = "acc_shimen", gameKey = "account", title = "师门双倍突袭",
            icon = "Textures/ui_hd/pc/sprites/spr_acc_hero2.png",
            body = "五个号刚好全刷出双倍奖励的示威怪！",
            choices = {
                { label = "3精五开清", enCost = 3, fx = { cash = 34, skill = 3, mo = 3 }, outcome = "10分钟全清双倍！+¥34。" },
                { label = "自动挂完", cost = 0, fx = { cash = 16, mo = 1 }, outcome = "自动打完收工，+¥16。" },
            },
        },
        {
            id = "acc_ghost", gameKey = "account", title = "抓鬼遇变异",
            icon = "Textures/ui_hd/pc/sprites/spr_acc_mob.png",
            body = "第10环主怪刷新出高价值变异幽灵！",
            choices = {
                { label = "4精防反抓", enCost = 4, fx = { cash = 40, skill = 3, mo = 5 }, outcome = "稳稳爆出80级环装+¥40！" },
                { label = "直接秒过", cost = 0, fx = { cash = 18, mo = 2 }, outcome = "速清拿基础奖励，+¥18。" },
            },
        },
        {
            id = "acc_qi", gameKey = "account", title = "触发奇遇任务",
            icon = "Textures/ui_hd/icons/mat_keycard.png",
            body = "路过长安桥五个号同步触发奇遇门！",
            choices = {
                { label = "3精做完奇遇", enCost = 3, fx = { cash = 36, skill = 2, mo = 4 }, outcome = "奇遇宝箱出大五宝！+¥36。" },
                { label = "先放着刷鬼", cost = 0, fx = { cash = 15, mo = 1 }, outcome = "稳刷本轮抓鬼，+¥15。" },
            },
        },
        {
            id = "acc_stall_wipe", gameKey = "account", title = "土豪扫光货架",
            icon = "Textures/ui_hd/portraits/boss_05.png",
            body = "建邺城摊位刚摆满，一位老板全收走！",
            choices = {
                { label = "2精速补货", enCost = 2, fx = { cash = 32, skill = 2, mo = 4 }, outcome = "再补一仓库环装！+¥32。" },
                { label = "收款走人", cost = 0, fx = { cash = 20, mo = 3 }, outcome = "摊位清空落袋 +¥20。" },
            },
        },
        {
            id = "acc_boss_buy", gameKey = "account", title = "老板收炼妖胚",
            icon = "Textures/ui_hd/portraits/boss_01.png",
            body = "区里老板公屏喊高价收一组炼妖主宠！",
            choices = {
                { label = "3精现凑一组", enCost = 3, fx = { cash = 38, skill = 2, mo = 4 }, outcome = "打包塞给老板秒结 +¥38！" },
                { label = "卖手头散胚", cost = 0, fx = { cash = 18, mo = 2 }, outcome = "顺手甩两只散胚，+¥18。" },
            },
        },
        {
            id = "acc_ring_hot", gameKey = "account", title = "环装行情暴涨",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "周末跑环人群暴增，80环武器翻倍涨！",
            choices = {
                { label = "3精清仓库甩", enCost = 3, fx = { cash = 42, skill = 2, mo = 4 }, outcome = "清空一车80武器！+¥42。" },
                { label = "卖几件现的", cost = 0, fx = { cash = 20, mo = 2 }, outcome = "小赚一笔行情差，+¥20。" },
            },
        },
        {
            id = "acc_fuse", gameKey = "account", title = "合出八技宝宝",
            icon = "Textures/ui_hd/pc/sprites/spr_acc_hero1.png",
            body = "顺手点一下日常炼妖，居然弹出成就！",
            choices = {
                { label = "4精打两本书", enCost = 4, fx = { cash = 48, skill = 3, mo = 6 }, outcome = "全红雏形秒卖！大赚 +¥48！" },
                { label = "白板直接挂", cost = 0, fx = { cash = 24, mo = 3 }, outcome = "稳妥白板挂阁，+¥24。" },
            },
        },
        {
            id = "acc_guild_cut", gameKey = "account", title = "帮派迷宫分宝",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "帮派迷宫破关，全员摇骰子分大箱子！",
            choices = {
                { label = "3精双开进箱", enCost = 3, fx = { cash = 34, skill = 2, mo = 4 }, outcome = "连摸两个大金箱！+¥34。" },
                { label = "领参与箱", cost = 0, fx = { cash = 16, mo = 2 }, outcome = "保底打开礼袋落袋 +¥16。" },
            },
        },
        {
            id = "acc_cross", gameKey = "account", title = "跨服代刷神速",
            icon = "Textures/ui_hd/pc/sprites/spr_acc_hero2.png",
            body = "邻服老哥慕名出 ¥30 求带五开速通！",
            choices = {
                { label = "4精切队带", enCost = 4, fx = { cash = 36, skill = 3, mo = 4 }, outcome = "十分钟平推交差！+¥36。" },
                { label = "专刷本服", cost = 0, fx = { cash = 16, skill = 1 }, outcome = "稳稳清完本服环，+¥16。" },
            },
        },
        {
            id = "acc_weekend", gameKey = "account", title = "十八门派飙车",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "周末十八门派闯关开始，五开冲关榜！",
            choices = {
                { label = "4精全速冲关", enCost = 4, fx = { cash = 44, skill = 3, mo = 5 }, outcome = "冲破80关大丰收！+¥44！" },
                { label = "佛系刷一轮", cost = 0, fx = { cash = 20, mo = 2 }, outcome = "轻松刷完领奖励，+¥20。" },
            },
        },
        {
            id = "acc_id", gameKey = "account", title = "鉴定出特技腰",
            icon = "Textures/ui_hd/icons/mat_protect.png",
            body = "副本掉的未鉴定腰带居然带愤怒特效！",
            choices = {
                { label = "3精打石卖", enCost = 3, fx = { cash = 45, skill = 2, mo = 6 }, outcome = "愤怒特效秒拍！入账 ¥45。" },
                { label = "直接摆摊", cost = 0, fx = { cash = 24, mo = 3 }, outcome = "极品蓝字秒出，+¥24。" },
            },
        },
        {
            id = "acc_ghost_10", gameKey = "account", title = "大小鬼连环变异",
            icon = "Textures/ui_hd/pc/sprites/spr_acc_hero2.png",
            body = "第十环抓鬼突然刷出变异僵尸，带队友打吗？",
            choices = {
                { label = "3精一回合秒", enCost = 3, fx = { cash = 38, skill = 2, mo = 4 }, outcome = "五只全红须弥秒过！+¥38。" },
                { label = "正常清完环", cost = 0, fx = { cash = 18, mo = 2 }, outcome = "稳拿十环保底金币 +¥18。" },
            },
        },
        {
            id = "acc_star_earth", gameKey = "account", title = "抢到四星地煞",
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "五开队居然卡点抢到了整点四星地煞！",
            choices = {
                { label = "4精切耐攻杀", enCost = 4, fx = { cash = 46, skill = 3, mo = 5 }, outcome = "出高级连击兽诀！+¥46。" },
                { label = "卖坑位老板", cost = 0, fx = { cash = 26, mo = 2 }, outcome = "切一坑给土豪老板，收 ¥26。" },
            },
        },
        {
            id = "acc_ring_eq", gameKey = "account", title = "灵饰鉴定三属性",
            icon = "Textures/ui_hd/market/mkt_cbg_ring.png",
            body = "副本送的灵饰书铁顺手打出一枚三法伤戒指！",
            choices = {
                { label = "3精挂藏宝楼", enCost = 3, fx = { cash = 52, skill = 2, mo = 6 }, outcome = "跨服老板秒下！+¥52。" },
                { label = "同区速出", cost = 0, fx = { cash = 26, mo = 2 }, outcome = "本区商人秒收，+¥26。" },
            },
        },
        {
            id = "acc_bell_rain", gameKey = "account", title = "降妖伏魔炼铃铛",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "周六铃铛攒了85个，五开集中点炼化！",
            choices = {
                { label = "3精五开同炼", enCost = 3, fx = { cash = 42, skill = 2, mo = 5 }, outcome = "连转出定魂珠金刚石！+¥42。" },
                { label = "零散点完走", cost = 0, fx = { cash = 20, mo = 2 }, outcome = "五宝稳落袋，+¥20。" },
            },
        },
        {
            id = "acc_merit_sell", gameKey = "account", title = "帮贡满点换高图",
            icon = "Textures/ui_hd/icons/mat_scroll.png",
            body = "五个号帮贡刷满，换牌子还是代点技能？",
            choices = {
                { label = "2精倒卖牌子", enCost = 2, fx = { cash = 36, skill = 2, mo = 4 }, outcome = "五个特赦令牌秒售！+¥36。" },
                { label = "打成符摆摊", cost = 0, fx = { cash = 20, mo = 1 }, outcome = "满级伤害符清光，+¥20。" },
            },
        },
        {
            id = "acc_dungeons_combo", gameKey = "account", title = "天命副本连出金",
            icon = "Textures/ui_hd/pc/sprites/spr_acc_hero1.png",
            body = "乌鸡国和通天河副本刚通，金豆子满仓！",
            choices = {
                { label = "3精双本通刷", enCost = 3, fx = { cash = 44, skill = 3, mo = 4 }, outcome = "附魔宝珠到手秒卖！+¥44。" },
                { label = "只清短本", cost = 0, fx = { cash = 22, mo = 2 }, outcome = "半小时轻松过，+¥22。" },
            },
        },
        {
            id = "acc_cat_shop", gameKey = "account", title = "夜市收环装倒卖",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "商会70环装缺货，正好手头囤了两车。",
            choices = {
                { label = "2精提价清仓", enCost = 2, fx = { cash = 34, mo = 4 }, outcome = "一车环装赚差价！+¥34。" },
                { label = "正常挂商会", cost = 0, fx = { cash = 18, mo = 2 }, outcome = "平稳周转，+¥18。" },
            },
        },
        {
            id = "acc_hard_sky", gameKey = "account", title = "秘境降妖冲十一关",
            minSkill = 20, minDay = 3,
            icon = "Textures/ui_hd/pc/sprites/spr_acc_hero2.png",
            body = "五开敏法队伤害够高，可以冲秘境十一关了！",
            choices = {
                { label = "4精速刷十一关", enCost = 4, fx = { cash = 50, skill = 3, mo = 5 }, outcome = "十一关连爆兽诀特赦！+¥50。" },
                { label = "九关就退", cost = 0, fx = { cash = 24, skill = 1 }, outcome = "保蓝保耐力稳赚 +¥24。" },
            },
        },
        {
            id = "acc_cross_gold", gameKey = "account", title = "新区金价飙升窗口",
            minSkill = 28, minDay = 4,
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "刚接单兼顾的合区金价破新高，抓紧扫日常！",
            choices = {
                { label = "4精满效率出菜", enCost = 4, fx = { cash = 54, skill = 3, mo = 5 }, outcome = "菜价高点出完稳赚！+¥54。" },
                { label = "留部分做储备", cost = 0, fx = { cash = 26, mo = 2 }, outcome = "保底变现 +¥26。" },
            },
        },
        {
            id = "acc_beast_tome", gameKey = "account", title = "轮回境过BOSS分宝",
            minSkill = 34, minDay = 5,
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "终极剧情轮回境开团，五开效率冠绝全区！",
            choices = {
                { label = "4精一轮带过", enCost = 4, fx = { cash = 58, skill = 3, mo = 5 }, outcome = "150制造书秒变现！+¥58。" },
                { label = "单人清支线", cost = 0, fx = { cash = 28, mo = 2 }, outcome = "支线稳稳进账 +¥28。" },
            },
        },
        {
            id = "acc_boss_rush_cbg", gameKey = "account", title = "藏宝楼指定大买家",
            minSkill = 40, minDay = 6,
            icon = "Textures/ui_hd/icons/cash.png",
            body = "藏宝楼收藏你货架的老主顾发来还价单。",
            choices = {
                { label = "3精成套打包出", enCost = 3, fx = { cash = 60, skill = 2, mo = 5 }, outcome = "成套高价直拍成功！+¥60。" },
                { label = "拆件零售稳出", cost = 0, fx = { cash = 28, mo = 2 }, outcome = "保留散件慢慢卖，+¥28。" },
            },
        },
        {
            id = "acc_arena_hero", gameKey = "account", title = "群雄逐鹿代操作",
            minSkill = 46, minDay = 7,
            icon = "Textures/ui_hd/icons/mat_banner.png",
            body = "区内战队喊高薪五开操盘手打两场海选赛！",
            choices = {
                { label = "5精精确控速", enCost = 5, fx = { cash = 68, skill = 4, mo = 6 }, outcome = "两连胜出线！指挥费 +¥68。" },
                { label = "接热身练习单", cost = 0, fx = { cash = 30, skill = 2 }, outcome = "稳拿热身劳务费 +¥30。" },
            },
        },
        {
            id = "acc_150_jade", gameKey = "account", title = "150神兵鉴定保底王",
            minSkill = 50, minDay = 8,
            icon = "Textures/ui_hd/market/mkt_cbg_blade_god.png",
            body = "五开攒足军火自产书铁，打出一把双加高伤！",
            choices = {
                { label = "4精上藏宝楼", enCost = 4, fx = { cash = 72, skill = 3, mo = 6 }, outcome = "物理系大神秒拍走！+¥72。" },
                { label = "当任务神装卖", cost = 0, fx = { cash = 34, mo = 3 }, outcome = "保底高伤武器秒出，+¥34。" },
            },
        },
        {
            id = "acc_daily_bounty", gameKey = "account", title = "五开连环除暴抢首轮",
            icon = "Textures/ui_hd/pc/sprites/spr_acc_hero2.png",
            body = "刚过整点系统刷出双倍储备金补贴任务！",
            choices = {
                { label = "3精速清双倍", enCost = 3, fx = { cash = 38, skill = 2, mo = 4 }, outcome = "五开秒推连出宝图！+¥38。" },
                { label = "挂自动清一轮", cost = 0, fx = { cash = 18, mo = 2 }, outcome = "安稳混满奖励，+¥18。" },
            },
        },
    },
    tetris = {
        {
            id = "tet_rush", gameKey = "tetris", title = "四连清仓加急单",
            icon = "Textures/ui_hd/icons/cover_tetris.png",
            body = "仓库爆满，老板悬赏三分钟内清仓！",
            choices = {
                { label = "3精连消赶单", enCost = 3, fx = { cash = 26, skill = 2, mo = 3 }, outcome = "四连清仓拿下加赏！+¥26。" },
                { label = "稳步码货", cost = 0, fx = { cash = 12, mo = 1 }, outcome = "安稳交差进账 +¥12。" },
            },
        },
        {
            id = "tet_vip", gameKey = "tetris", title = "贵重货柜调箱",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "老板花 ¥10 买了整排清仓卡，顺手赚？",
            choices = {
                { label = "¥10买卡翻倍", cost = 10, fx = { cash = 28, skill = 2, mo = 4 }, outcome = "一波清空货柜！净赚 +¥18。" },
                { label = "纯手动整理", cost = 0, fx = { cash = 13, skill = 1 }, outcome = "省成本稳赚 +¥13。" },
            },
        },
        {
            id = "tet_chain", gameKey = "tetris", title = "消行赛榜单冲刺",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "水友约战方块消行榜，赢了包红包！",
            choices = {
                { label = "3精冲榜首", enCost = 3, fx = { cash = 24, skill = 3, mo = 4 }, outcome = "手速碾压夺冠！+¥24。" },
                { label = "稳打自己单", cost = 0, fx = { cash = 11 }, outcome = "不凑热闹稳收 +¥11。" },
            },
        },
    },
    siege = {
        {
            id = "siege_bounty", gameKey = "siege", title = "金库首杀悬赏",
            icon = "Textures/ui_hd/icons/cover_siege.png",
            body = "金主加悬赏：少弹拆光城楼给加钱！",
            choices = {
                { label = "3精瞄爆TNT", enCost = 3, fx = { cash = 28, skill = 2, mo = 4 }, outcome = "一弹轰塌全城！+¥28。" },
                { label = "稳炸普通箱", cost = 0, fx = { cash = 12, mo = 1 }, outcome = "拆光箱子进账 +¥12。" },
            },
        },
        {
            id = "siege_phoenix", gameKey = "siege", title = "借用烈焰火弹",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "花 ¥8 租一发特级凤凰弹轰重石堡？",
            choices = {
                { label = "¥8租弹轰穿", cost = 8, fx = { cash = 26, skill = 2, mo = 3 }, outcome = "连穿双堡爆满金！+¥26。" },
                { label = "用普通弹拆", cost = 0, fx = { cash = 12 }, outcome = "稳扎稳打收 +¥12。" },
            },
        },
        {
            id = "siege_vault", gameKey = "siege", title = "秘密金库加关",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "刷出隐藏双宝箱关卡，打不打？",
            choices = {
                { label = "3精全破宝箱", enCost = 3, fx = { cash = 25, skill = 3, mo = 3 }, outcome = "双宝箱碎金四溅！+¥25。" },
                { label = "见好就收", cost = 0, fx = { cash = 11, mo = 1 }, outcome = "稳拿低保 +¥11。" },
            },
        },
    },
    miner = {
        {
            id = "miner_vein", gameKey = "miner", title = "深矿双钻露头",
            icon = "Textures/ui_hd/icons/cover_miner.png",
            body = "矿底闪出两颗巨型青钻，老板追赏！",
            choices = {
                { label = "3精连钩青钻", enCost = 3, fx = { cash = 27, skill = 2, mo = 4 }, outcome = "双钻入袋秒结 +¥27！" },
                { label = "先捞近处金", cost = 0, fx = { cash = 12, mo = 1 }, outcome = "稳钩金块收 +¥12。" },
            },
        },
        {
            id = "miner_tnt", gameKey = "miner", title = "补买随身炸药",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "矿道口 ¥8 甩卖生力水与炸药包，买吗？",
            choices = {
                { label = "¥8清石挖宝", cost = 8, fx = { cash = 24, skill = 2, mo = 3 }, outcome = "清掉顽石拽出大金！+¥24。" },
                { label = "纯凭准度钩", cost = 0, fx = { cash = 12, skill = 1 }, outcome = "绕石勾金稳赚 +¥12。" },
            },
        },
        {
            id = "miner_rush", gameKey = "miner", title = "矿车加急装车",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "工头喊着赶最后班车，凑指标加奖金！",
            choices = {
                { label = "3精冲刺交矿", enCost = 3, fx = { cash = 24, skill = 3, mo = 3 }, outcome = "提前凑齐指标！+¥24。" },
                { label = "按节奏掘金", cost = 0, fx = { cash = 11 }, outcome = "按常规进度收 +¥11。" },
            },
        },
    },
    merge = {
        {
            id = "merge_seal", gameKey = "merge", title = "金凤冠冲刺单",
            icon = "Textures/ui_hd/icons/cover_merge.png",
            body = "老板紧盯屏幕，合出大金冠立刻加赏！",
            choices = {
                { label = "3精连合冲阶", enCost = 3, fx = { cash = 28, skill = 2, mo = 4 }, outcome = "金冠落位满堂喝彩！+¥28。" },
                { label = "稳稳铺铜钱", cost = 0, fx = { cash = 12, mo = 1 }, outcome = "稳扎稳打合宝 +¥12。" },
            },
        },
        {
            id = "merge_shake", gameKey = "merge", title = "古玩摊挑宝胚",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "花 ¥10 直接换一枚高阶红宝石入罐？",
            choices = {
                { label = "¥10换红宝石", cost = 10, fx = { cash = 27, skill = 2, mo = 3 }, outcome = "落罐连合成蓝钻！+¥27。" },
                { label = "从低阶攒起", cost = 0, fx = { cash = 12 }, outcome = "靠自己叠满稳赚 +¥12。" },
            },
        },
        {
            id = "merge_rush", gameKey = "merge", title = "战力单倒计时",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "罐子快见顶了，再挤合一波能涨大赏！",
            choices = {
                { label = "3精找缝连合", enCost = 3, fx = { cash = 25, skill = 3, mo = 3 }, outcome = "惊险连环消空罐！+¥25。" },
                { label = "保守收罐", cost = 0, fx = { cash = 11 }, outcome = "稳妥结单收 +¥11。" },
            },
        },
    },
    match3 = {
        {
            id = "match3_bird", gameKey = "match3", title = "魔力鸟冲榜单",
            icon = "Textures/ui_hd/icons/cover_match3.png",
            body = "富婆急单剩最后几步，合鸟就能冲省榜！",
            choices = {
                { label = "3精拼五消鸟", enCost = 3, fx = { cash = 29, skill = 2, mo = 4 }, outcome = "魔力鸟清屏冲榜！+¥29。" },
                { label = "稳刷普通连消", cost = 0, fx = { cash = 13, mo = 1 }, outcome = "稳过指标收 +¥13。" },
            },
        },
        {
            id = "match3_hammer", gameKey = "match3", title = "道具刷新特惠",
            icon = "Textures/ui_hd/icons/cash.png",
            body = "商城限时 ¥9 买一把点消小锤，用不用？",
            choices = {
                { label = "¥9买锤救场", cost = 9, fx = { cash = 26, skill = 2, mo = 3 }, outcome = "敲碎关键格爆连消！+¥26。" },
                { label = "手动洗牌过", cost = 0, fx = { cash = 12, skill = 1 }, outcome = "手眼并用稳过 +¥12。" },
            },
        },
        {
            id = "match3_streak", gameKey = "match3", title = "闺蜜追加订单",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "富婆看你手感火热，喊闺蜜一起下单！",
            choices = {
                { label = "3精双单齐清", enCost = 3, fx = { cash = 25, skill = 3, mo = 4 }, outcome = "连下两单口碑炸裂！+¥25。" },
                { label = "先交好这单", cost = 0, fx = { cash = 11 }, outcome = "稳稳拿钱 +¥11。" },
            },
        },
    },
    brick = {
        {
            id = "brick_multi", gameKey = "brick", title = "红箱三球连锁",
            icon = "Textures/ui_hd/icons/cover_brick.png",
            body = "正中央红箱松动了，接胶囊直接爆屏！",
            choices = {
                { label = "3精抢接三球", enCost = 3, fx = { cash = 28, skill = 2, mo = 4 }, outcome = "三球齐飞清光金砖！+¥28。" },
                { label = "单球稳接稳打", cost = 0, fx = { cash = 12, mo = 1 }, outcome = "不漏球稳赢 +¥12。" },
            },
        },
        {
            id = "brick_fire", gameKey = "brick", title = "充能贯穿火球",
            icon = "Textures/ui_hd/icons/mat_chest.png",
            body = "花 ¥8 给弹珠充上 6 秒贯穿烈焰，值不值？",
            choices = {
                { label = "¥8充烈焰球", cost = 8, fx = { cash = 25, skill = 2, mo = 3 }, outcome = "直穿硬砖一排爆！+¥25。" },
                { label = "靠走位慢磨", cost = 0, fx = { cash = 12 }, outcome = "稳稳控板过关 +¥12。" },
            },
        },
        {
            id = "brick_clear", gameKey = "brick", title = "二层金壁加奖",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            body = "快清盘了！不掉命通关还有额外赏钱！",
            choices = {
                { label = "3精极限保球", enCost = 3, fx = { cash = 24, skill = 3, mo = 3 }, outcome = "无伤清盘领满分赏！+¥24。" },
                { label = "正常破壁收工", cost = 0, fx = { cash = 11 }, outcome = "顺利清砖收 +¥11。" },
            },
        },
    },
}

local function ensureRhythm(s)
    local p1 = s and s.p1
    if not p1 then return nil end
    p1._liveRhythm = p1._liveRhythm or { activeMins = 0, nextTargetMin = 40, totalShown = 0 }
    return p1._liveRhythm
end

function LiveEvents.OnSessionStarted(s, rng)
    local r = ensureRhythm(s)
    if not r then return end
    r.activeMins = 0
    if (r.totalShown or 0) == 0 then
        -- 玩家刚开机进游戏的前 ~18-23 秒（36-46 游戏分钟）安静让其看画面、懂收益，注意力找下一个焦点时弹出首事件
        r.nextTargetMin = randInt(rng, 36, 46)
    else
        r.nextTargetMin = randInt(rng, 48, 66)
    end
end

function LiveEvents.DrawEvent(s, gameKey, rng)
    local p1 = s and s.p1
    if not p1 or not gameKey then return nil end
    local pool = LiveEvents.POOL[gameKey] or LiveEvents.POOL.gold
    if not pool or #pool == 0 then return nil end

    p1._recentLiveEventsByGame = p1._recentLiveEventsByGame or {}
    local gameHist = p1._recentLiveEventsByGame[gameKey]
    if not gameHist then
        gameHist = {}
        p1._recentLiveEventsByGame[gameKey] = gameHist
    end
    local recentSet = {}
    for _, rid in ipairs(gameHist) do
        recentSet[rid] = true
    end

    local sk = (p1.skill and p1.skill[gameKey]) or 5
    local day = s.day or 1
    local eligible = {}
    for _, item in ipairs(pool) do
        local okSkill = (not item.minSkill) or (sk >= item.minSkill)
        local okDay = (not item.minDay) or (day >= item.minDay)
        if okSkill and okDay then
            eligible[#eligible + 1] = item
        end
    end
    if #eligible == 0 then eligible = pool end

    local candidates = {}
    for _, item in ipairs(eligible) do
        if not recentSet[item.id] then
            candidates[#candidates + 1] = item
        end
    end
    if #candidates == 0 then
        -- 整轮防重历史已转满一整圈后重置历史，仍绝不连续触发同一条
        local lastId = gameHist[1]
        gameHist = {}
        p1._recentLiveEventsByGame[gameKey] = gameHist
        for _, item in ipairs(eligible) do
            if item.id ~= lastId then
                candidates[#candidates + 1] = item
            end
        end
        if #candidates == 0 then candidates = eligible end
    end

    local idx = randInt(rng, 1, #candidates)
    local tmpl = candidates[idx] or eligible[1]

    table.insert(gameHist, 1, tmpl.id)
    local cap = math.max(1, #eligible - 1)
    while #gameHist > cap do
        table.remove(gameHist)
    end

    p1._recentLiveEvents = p1._recentLiveEvents or {}
    table.insert(p1._recentLiveEvents, 1, tmpl.id)
    while #p1._recentLiveEvents > 12 do
        table.remove(p1._recentLiveEvents)
    end

    local g = Games.Get(gameKey)
    return {
        id = tmpl.id,
        gameKey = gameKey,
        gameName = g and g.name or "电脑游戏",
        gameShort = g and g.short or "游戏",
        icon = tmpl.icon or ("Textures/ui_hd/icons/cover_" .. tostring(gameKey) .. ".png"),
        title = tmpl.title,
        body = tmpl.body,
        choices = tmpl.choices,
    }
end

function LiveEvents.TickMinute(s, gameKey, rng)
    local p1 = s and s.p1
    if not p1 or p1._disableLiveEvents or p1.sleeping or not p1.pcOnline or not gameKey then
        return nil
    end
    if State.runtime.pendingLiveEvent or State.runtime.pendingDeskAlert or State.runtime.activeEvent then
        return nil
    end
    local r = ensureRhythm(s)
    r.activeMins = (r.activeMins or 0) + 1
    if r.activeMins < (r.nextTargetMin or 40) then
        return nil
    end

    local ev = LiveEvents.DrawEvent(s, gameKey, rng)
    if not ev then return nil end

    r.activeMins = 0
    r.totalShown = (r.totalShown or 0) + 1
    -- D1：拉长事件间隔至 200-300 游戏分钟（1x 约 100-150 秒），整轮30卡全部轮转后再复用
    r.nextTargetMin = randInt(rng, 200, 300)

    State.runtime.pendingLiveEvent = ev
    Audio.Play("wb_phone")
    return ev
end

function LiveEvents.TryTrigger(s, gameKey, rng)
    local p1 = s and s.p1
    if not p1 or p1._disableLiveEvents then return nil end
    if (p1._liveEventCdSlices or 0) > 0 then
        p1._liveEventCdSlices = p1._liveEventCdSlices - 1
        return nil
    end
    local ev = LiveEvents.DrawEvent(s, gameKey, rng)
    if not ev then return nil end
    p1._liveEventCdSlices = 5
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
-- 网吧二手捡漏（选货 -> 花2精验机 -> 3档现场砍价 -> 咸鱼/熟人变现）
-- ============================================================================
LiveEvents.FLIP_TEMPLATES = {
    { id = "mon144",  name = "九成新144Hz显示器", ask = 180, baseVal = 245, icon = "ui_hd/gear/gear_monitor.png",  desc = "隔壁桌哥们回老家急转的电竞屏" },
    { id = "mechkb",  name = "客制化红轴键盘", ask = 85,  baseVal = 122, icon = "ui_hd/gear/gear_keyboard.png", desc = "按键手感干脆，看着成色挺新" },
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
    State.Toast(string.format("%s售出 ¥%d（%s¥%d）", channel == "xianyu" and "咸鱼" or "熟人", salePrice, profit >= 0 and "净赚+" or "亏", math.abs(profit)))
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
            act.logText = string.format("第%d轮胜（奖金 ¥%d）！下轮【%s】见好就收或再冲", rIdx, wonPrize, act.oppName)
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
    State.AddDailyStat(s, "tourneyRounds", 1)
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
        local okCol, Collection = pcall(require, "phase1/Collection")
        if okCol and Collection and Collection.Record then
            Collection.Record(s, "st_champ", math.max(100, prize))
        end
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
