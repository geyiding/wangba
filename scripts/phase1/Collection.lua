-- ============================================================================
-- Collection: B5 图鉴收集与首发现奖励 + 套装永久加成（45 条目 · 6 大类）
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local Collection = {}

Collection.CATEGORIES = {
    { key = "raid_red",     name = "禁区大红", setBonusDesc = "集齐5种：搬砖产出+5%+桌角奖杯", setReward = 180 },
    { key = "account_rare", name = "五开神装", setBonusDesc = "集齐全套：全产+2%",             setReward = 240 },
    { key = "xianyu_gem",   name = "咸鱼极品", setBonusDesc = "集齐全套：全产+2%",             setReward = 160 },
    { key = "p2_hardware",  name = "镇店硬件", setBonusDesc = "集齐全套：全产+2%",             setReward = 260 },
    { key = "night_guest",  name = "夜班奇遇", setBonusDesc = "集齐全套：全产+2%",             setReward = 140 },
    { key = "story_end",    name = "网吧履历", setBonusDesc = "集齐全套：全产+2%",             setReward = 200 },
}

Collection.ITEMS = {
    -- 1. 禁区大红 (12)
    { id = "red_heart",      cat = "raid_red", name = "非洲之心",     icon = "Textures/ui_hd/market/mkt_raid_heart.png",   reward = 88,  hint = "禁区撤离概率摸出高阶大红" },
    { id = "red_goldbar",    cat = "raid_red", name = "满改纯金条",   icon = "Textures/ui_hd/market/mkt_raid_goldbar.png", reward = 68,  hint = "禁区撤离保险箱大红" },
    { id = "red_ocean",      cat = "raid_red", name = "海洋之泪",     icon = "Textures/ui_hd/market/mkt_raid_heart.png",   reward = 98,  hint = "禁区撤离高价值蓝宝石" },
    { id = "red_resp",       cat = "raid_red", name = "复苏呼吸机",   icon = "Textures/ui_hd/market/mkt_raid_goldbar.png", reward = 78,  hint = "医疗区罕见撤离物资" },
    { id = "red_core",       cat = "raid_red", name = "曼德尔超算核", icon = "Textures/ui_hd/gear/gear_box_gpu.png",       reward = 108, hint = "满配局大红最高档珍宝" },
    { id = "red_watch",      cat = "raid_red", name = "机械金表",     icon = "Textures/ui_hd/icons/cash.png",              reward = 45,  hint = "裸跑/半装也有机会摸到" },
    { id = "red_ssd",        cat = "raid_red", name = "军用加密盘",   icon = "Textures/ui_hd/gear/gear_keyboard.png",      reward = 52,  hint = "机房搜刮区稀有红卡" },
    { id = "red_blade",      cat = "raid_red", name = "黑鹰匕首",     icon = "Textures/ui_hd/market/mkt_priv_blade.png",   reward = 58,  hint = "高风险区近战藏品" },
    { id = "red_crown",      cat = "raid_red", name = "鎏金王冠",     icon = "Textures/ui_hd/market/mkt_priv_crown.png",   reward = 72,  hint = "首领房保险柜出品" },
    { id = "red_lens",       cat = "raid_red", name = "热成像仪",     icon = "Textures/ui_hd/gear/gear_mouse.png",         reward = 62,  hint = "战备装备大红藏品" },
    { id = "red_seal",       cat = "raid_red", name = "黑金印章",     icon = "Textures/ui_hd/icons/achieve.png",           reward = 80,  hint = "指挥官随身信物" },
    { id = "red_chip",       cat = "raid_red", name = "量子密钥",     icon = "Textures/ui_hd/market/mkt_dnf_mythic.png",   reward = 118, hint = "绝密实验室终极芯片" },

    -- 2. 五开神装 (6)
    { id = "acc_wjb",        cat = "account_rare", name = "130级无级别限制武器", icon = "Textures/ui_hd/market/mkt_cbg_blade_god.png", reward = 120, hint = "五开副本鉴定无级别" },
    { id = "acc_bisha",      cat = "account_rare", name = "高级必杀兽诀",       icon = "Textures/ui_hd/market/mkt_dnf_mythic.png",    reward = 90,  hint = "五开日常抓鬼概率掉落" },
    { id = "acc_armor",      cat = "account_rare", name = "双加高伤简易铠甲",   icon = "Textures/ui_hd/market/mkt_cbg_armor.png",     reward = 100, hint = "五开鉴定极品简易装" },
    { id = "acc_ring",       cat = "account_rare", name = "三法伤灵饰",         icon = "Textures/ui_hd/market/mkt_cbg_ring.png",      reward = 110, hint = "藏宝楼秒出的高价灵饰" },
    { id = "acc_dragon",     cat = "account_rare", name = "暗金龙鳞刀",         icon = "Textures/ui_hd/market/mkt_cs_dlore.png",      reward = 128, hint = "神兽号附带稀世武器" },
    { id = "acc_mabi",       cat = "account_rare", name = "特级麻痹宝戒",       icon = "Textures/ui_hd/market/mkt_priv_ring.png",     reward = 85,  hint = "老区神号概率爆出" },

    -- 3. 咸鱼极品 (8)
    { id = "xy_kb",          cat = "xianyu_gem", name = "退役银轴机械键盘",   icon = "Textures/ui_hd/gear/gear_keyboard.png", reward = 40,  hint = "咸鱼淘货/清仓整箱捡漏" },
    { id = "xy_mouse",       cat = "xianyu_gem", name = "赛事微动无线鼠",     icon = "Textures/ui_hd/gear/gear_mouse.png",    reward = 40,  hint = "咸鱼淘货高刷外设" },
    { id = "xy_headset",     cat = "xianyu_gem", name = "网咖降噪大耳麦",     icon = "Textures/ui_hd/gear/gear_headset.png",  reward = 45,  hint = "咸鱼淘货降噪款" },
    { id = "xy_gpu_box",     cat = "xianyu_gem", name = "原封网咖备用卡",     icon = "Textures/ui_hd/gear/gear_box_gpu.png",  reward = 75,  hint = "清仓整箱验货后出好卡" },
    { id = "xy_gold_ticket", cat = "xianyu_gem", name = "古董点卡合集",       icon = "Textures/ui_hd/icons/cash.png",         reward = 55,  hint = "咸鱼翻新转卖大赚" },
    { id = "xy_ak",          cat = "xianyu_gem", name = "崭新纪念暗金皮肤",   icon = "Textures/ui_hd/market/mkt_cs_ak.png",     reward = 65,  hint = "清仓整箱开出饰品" },
    { id = "xy_dlore",       cat = "xianyu_gem", name = "纪念龙狙模型摆件",   icon = "Textures/ui_hd/market/mkt_cs_dlore.png",  reward = 90,  hint = "整箱捡漏顶配藏品" },
    { id = "xy_rig_part",    cat = "xianyu_gem", name = "拆机稳压电源",       icon = "Textures/ui_hd/icons/studio.png",       reward = 50,  hint = "咸鱼整箱捡漏硬件" },

    -- 4. 镇店硬件 (6)
    { id = "p2_4070",        cat = "p2_hardware", name = "全新质保甜品卡",     icon = "Textures/ui_hd/gear/gear_box_gpu.png",  reward = 120, hint = "二阶段二手显卡整批捡漏" },
    { id = "p2_ram",         cat = "p2_hardware", name = "高频双通道条",       icon = "Textures/ui_hd/gear/gear_keyboard.png", reward = 80,  hint = "二阶段二手散件整批捡漏" },
    { id = "p2_oled",        cat = "p2_hardware", name = "高刷电竞面板",       icon = "Textures/ui_hd/gear/gear_mouse.png",    reward = 110, hint = "二阶段批发检验好货" },
    { id = "p2_nas",         cat = "p2_hardware", name = "无盘万兆主控",       icon = "Textures/ui_hd/icons/studio.png",       reward = 140, hint = "二阶段装机批出稀缺件" },
    { id = "p2_chair_vip",   cat = "p2_hardware", name = "人体工学头等椅",     icon = "Textures/ui_hd/icons/nav_seat.png",     reward = 95,  hint = "二阶段升级/批发概率解锁" },
    { id = "p2_router",      cat = "p2_hardware", name = "双线企业路由",       icon = "Textures/ui_hd/icons/achieve.png",      reward = 100, hint = "二阶段稳定网速核心" },

    -- 5. 夜班奇遇 (7)
    { id = "ng_sleeper",     cat = "night_guest", name = "包夜呼噜大王",       icon = "Textures/ui_hd/icons/nav_sleep.png",    reward = 30,  hint = "顶夜班时处理熟睡客" },
    { id = "ng_noodle",      cat = "night_guest", name = "双蛋加肠夜宵客",   icon = "Textures/ui_hd/icons/shift_badge.png",  reward = 35,  hint = "夜班吧台加餐订单" },
    { id = "ng_card_lost",   cat = "night_guest", name = "粗心忘拔卡老哥",   icon = "Textures/ui_hd/icons/cash.png",         reward = 40,  hint = "夜班巡查帮忙保管卡" },
    { id = "ng_boss",        cat = "night_guest", name = "微醺出手阔老板",   icon = "Textures/ui_hd/portraits/patron_01.png", reward = 60, hint = "夜班稳妥接待豪客" },
    { id = "ng_pair",        cat = "night_guest", name = "通宵双排小情侣",   icon = "Textures/ui_hd/portraits/patron_02.png", reward = 45, hint = "夜班推荐包厢上座" },
    { id = "ng_insp",        cat = "night_guest", name = "深夜突击巡检",     icon = "Textures/ui_hd/icons/achieve.png",      reward = 55,  hint = "夜班完美应对检查" },
    { id = "ng_su",          cat = "night_guest", name = "晚晴夜班夸奖",     icon = "Textures/ui_hd/portraits/npc_suwanqing.png", reward = 50, hint = "高分完成一次顶夜班" },

    -- 6. 网吧履历 (6)
    { id = "st_first_pot",   cat = "story_end",   name = "第一桶金纪念",     icon = "Textures/ui_hd/icons/cash.png",         reward = 50,  hint = "总资产首次突破 ¥1,000" },
    { id = "st_custom_rig",  cat = "story_end",   name = "自配神机证书",     icon = "Textures/ui_hd/gear/gear_box_gpu.png",  reward = 80,  hint = "攒钱组装第一台主力机" },
    { id = "st_studio",      cat = "story_end",   name = "包厢工头牌匾",     icon = "Textures/ui_hd/icons/studio.png",       reward = 100, hint = "包下VIP包厢带队产金" },
    { id = "st_share_mgr",   cat = "story_end",   name = "网吧管理聘书",     icon = "Textures/ui_hd/portraits/npc_laowang.png", reward = 120, hint = "持股达30%就任管理员" },
    { id = "st_share_boss",  cat = "story_end",   name = "极速老板勋章",     icon = "Textures/ui_hd/icons/achieve.png",      reward = 180, hint = "持股超50%晋升大老板" },
    { id = "st_champ",       cat = "story_end",   name = "城市网吧赛杯",     icon = "Textures/ui_hd/icons/achieve.png",      reward = 150, hint = "夺得夜场/城市赛冠军" },
}

local BY_ID, BY_NAME = {}, {}
for _, it in ipairs(Collection.ITEMS) do
    BY_ID[it.id] = it
    BY_NAME[it.name] = it
end

function Collection.Ensure(s)
    if not s then return nil end
    if type(s.collection) ~= "table" then
        s.collection = { items = {}, claimedSets = {}, trophyUnlocked = false }
    end
    local col = s.collection
    col.items = col.items or {}
    col.claimedSets = col.claimedSets or {}
    col.trophyUnlocked = (col.trophyUnlocked == true)
    return col
end

function Collection.GetStats(s, catKey)
    local col = Collection.Ensure(s)
    local disc, total = 0, 0
    for _, it in ipairs(Collection.ITEMS) do
        if (not catKey) or it.cat == catKey then
            total = total + 1
            if col and col.items[it.id] and (col.items[it.id].count or 0) > 0 then
                disc = disc + 1
            end
        end
    end
    return { discovered = disc, total = total, completed = (total > 0 and disc >= total) }
end

function Collection.HasTrophy(s)
    local col = s and s.collection
    return col ~= nil and col.trophyUnlocked == true
end

function Collection.GetYieldBonus(s)
    local col = s and s.collection
    if not col then return 0 end
    local bonus = 0
    if col.trophyUnlocked then bonus = bonus + 0.05 end
    for _, cat in ipairs(Collection.CATEGORIES) do
        if cat.key ~= "raid_red" and col.claimedSets and col.claimedSets[cat.key] then
            bonus = bonus + 0.02
        end
    end
    return math.min(0.15, bonus)
end

local function addCollectionReward(s, catKey, amt)
    if not s or (tonumber(amt) or 0) <= 0 then return end
    local v = math.floor(tonumber(amt) or 0)
    -- 图鉴/收藏是老板个人探索奖励（不属于网吧经营营收），始终进入个人钱包。
    s.cash = (s.cash or 0) + v
    if s.phase == 1 then
        State.RecordIncome(s, v, "other", false)
    end
end

function Collection.Record(s, idOrName, value)
    if not s or not idOrName then return nil end
    local col = Collection.Ensure(s)
    local cfg = BY_ID[idOrName] or BY_NAME[idOrName]
    if not cfg then return nil end

    local rec = col.items[cfg.id]
    local isNew = (rec == nil) or ((rec.count or 0) <= 0)
    local val = math.floor((tonumber(value) or 0) + 0.5)
    if not rec then
        rec = { count = 0, firstDay = s.day or 1, bestValue = 0 }
        col.items[cfg.id] = rec
    end
    rec.count = (rec.count or 0) + 1
    if val > (rec.bestValue or 0) then rec.bestValue = val end

    local firstReward = 0
    local setCompleted = nil
    if isNew then
        firstReward = cfg.reward or 0
        if firstReward > 0 then
            addCollectionReward(s, cfg.cat, firstReward)
        end
        State.AddLog(s, string.format("图鉴点亮【%s】！首次发现奖 +¥%d", cfg.name, firstReward))
        State.Toast(string.format("图鉴上新：%s (+¥%d)", cfg.name, firstReward))

        local st = Collection.GetStats(s, cfg.cat)
        if cfg.cat == "raid_red" and st.discovered >= 5 and not col.trophyUnlocked then
            col.trophyUnlocked = true
            if not col.claimedSets.raid_red then
                col.claimedSets.raid_red = true
                local bonusCash = 180
                addCollectionReward(s, cfg.cat, bonusCash)
                setCompleted = "raid_red"
                Audio.Play("wb_bigdrop")
                State.Toast("集齐5种大红！解锁奖杯+产出+5%")
            end
        elseif cfg.cat ~= "raid_red" and st.completed and not col.claimedSets[cfg.cat] then
            col.claimedSets[cfg.cat] = true
            local setReward = 160
            for _, c in ipairs(Collection.CATEGORIES) do
                if c.key == cfg.cat then setReward = c.setReward or 160; break end
            end
            addCollectionReward(s, cfg.cat, setReward)
            setCompleted = cfg.cat
            Audio.Play("wb_bigdrop")
            State.Toast("图鉴套装集齐！永久全产+2%")
        end
        State.Bump(s)
    end

    return {
        isNew = isNew,
        reward = firstReward,
        setCompleted = setCompleted,
        item = cfg,
        record = rec,
    }
end

function Collection.CheckStoryMilestones(s)
    if not s then return end
    local col = Collection.Ensure(s)
    if not col or not col.items then return end
    if not (col.items.st_first_pot and (col.items.st_first_pot.count or 0) > 0) then
        local assets = State.TotalAssets and State.TotalAssets(s) or (s.cash or 0)
        if assets >= 1000 then Collection.Record(s, "st_first_pot", math.floor(assets)) end
    end
    if not (col.items.st_custom_rig and (col.items.st_custom_rig.count or 0) > 0) then
        if s.p1 and s.p1.customRig then Collection.Record(s, "st_custom_rig", 2600) end
    end
    if not (col.items.st_studio and (col.items.st_studio.count or 0) > 0) then
        if s.studio and s.studio.unlocked then Collection.Record(s, "st_studio", 900) end
    end
    local pct = s.pandian and (s.pandian.sharePct or 0) or 0
    if not (col.items.st_share_mgr and (col.items.st_share_mgr.count or 0) > 0) and pct >= 10 then
        Collection.Record(s, "st_share_mgr", pct)
    end
    if not (col.items.st_share_boss and (col.items.st_share_boss.count or 0) > 0) and pct >= 50 then
        Collection.Record(s, "st_share_boss", pct)
    end
end

return Collection
