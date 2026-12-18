-- ============================================================================
-- PcAutoLootShow: 电脑屏幕内嵌「全自动战斗 + 爆一地装备光柱 + 自动吸金」实况演出
--   * 零弹窗、零重复点击：打开游戏即自动循环出怪 -> 斩杀/破箱 -> 爆装备堆+光柱 -> 自动入包
--   * 全数据驱动 6 大题材：毒奶粉 / 八宝粥 / 农药 / 连麦PK / 一刀999 / 梦幻五开
-- ============================================================================
local MiniPlayEngine = require("phase1/MiniPlayEngine")
local Market = require("phase1/Market")
local State = require("core/State")
local SpriteSheet = require("ui/SpriteSheet")
local Audio = require("core/AudioService")
local UITheme = require("ui/UITheme")

local PcAutoLootShow = {}

local abs = math.abs
local sin = math.sin
local cos = math.cos
local floor = math.floor
local max = math.max
local min = math.min
local pi = math.pi

local SPR_TEX = {
    gold_hero   = "Textures/ui_hd/pc/sprites/spr_gold_hero.png",
    gold_mob    = "Textures/ui_hd/pc/sprites/spr_gold_mob.png",
    priv_hero   = "Textures/ui_hd/pc/sprites/spr_priv_hero.png",
    priv_boss   = "Textures/ui_hd/pc/sprites/spr_priv_boss.png",
    boost_hero  = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
    boost_enemy = "Textures/ui_hd/pc/sprites/spr_boost_enemy.png",
    acc_hero1   = "Textures/ui_hd/pc/sprites/spr_acc_hero1.png",
    acc_hero2   = "Textures/ui_hd/pc/sprites/spr_acc_hero2.png",
    acc_mob     = "Textures/ui_hd/pc/sprites/spr_acc_mob.png",
    raid_enemy  = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
    raid_loot   = "Textures/ui_hd/pc/sprites/spr_raid_loot.png",
    comp_host   = "Textures/ui_hd/pc/sprites/spr_comp_host.png",
    comp_rocket = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png",
}

local GAME_SHOW_META = {
    gold = {
        statusFmt = "自动刷图 · %d波",
        headerFmt = "恭喜打败【%s】",
        burstText = "深渊爆闪!",
        targets = { "深渊柱·光头", "格兰迪领主", "牛头械王", "裂隙使徒" },
        dmgPool = { "-18427", "暴击-49200", "-27610", "觉醒-88400!" },
        dmgCol = { 255, 208, 72 },
        slashCol = { 255, 195, 68 },
        heroKey = "gold_hero",
        bossKey = "gold_mob",
        hitInterval = 0.44,
    },
    raid = {
        statusFmt = "自动搜箱 · %d房",
        headerFmt = "恭喜破开【%s】",
        burstText = "破箱出货!",
        targets = { "核心保险柜", "机密军需箱", "黑市航空箱", "总裁暗格" },
        dmgPool = { "破锁中!", "剪开暗扣", "扫描成功", "出货了!!" },
        dmgCol = { 120, 248, 178 },
        slashCol = { 96, 238, 165 },
        heroKey = "raid_loot",
        bossKey = "raid_enemy",
        hitInterval = 0.48,
    },
    boost = {
        statusFmt = "自动上分 · %d局",
        headerFmt = "恭喜推爆【%s】",
        burstText = "水晶爆炸!",
        targets = { "高地水晶塔", "暗影主宰", "风暴龙王", "敌方野王" },
        dmgPool = { "五杀!!", "推塔-3200", "顺风碾压", "水晶爆啦!" },
        dmgCol = { 96, 224, 255 },
        slashCol = { 82, 218, 255 },
        heroKey = "boost_hero",
        bossKey = "boost_enemy",
        hitInterval = 0.42,
    },
    companion = {
        statusFmt = "自动连麦 · %d轮",
        headerFmt = "恭喜炸翻【%s】",
        burstText = "炸场打赏!",
        targets = { "PK连麦榜", "豪哥贵宾席", "水友点歌台", "黄金巅峰赛" },
        dmgPool = { "热度+666", "小心心×99", "榜一来了!", "火箭升空!" },
        dmgCol = { 255, 138, 215 },
        slashCol = { 255, 118, 205 },
        heroKey = "comp_host",
        bossKey = "comp_rocket",
        hitInterval = 0.46,
    },
    private = {
        statusFmt = "自动爆装 · %d波",
        headerFmt = "恭喜斩杀【%s】",
        burstText = "光柱满屏!",
        targets = { "沙巴克教主", "赤月恶魔", "暗之触龙神", "祖玛教皇" },
        dmgPool = { "-99999!", "烈火-18万", "刀刀切割!", "-666666!" },
        dmgCol = { 255, 224, 72 },
        slashCol = { 255, 212, 62 },
        heroKey = "priv_hero",
        bossKey = "priv_boss",
        hitInterval = 0.36,
    },
    account = {
        statusFmt = "五开出货 · %d轮",
        headerFmt = "恭喜通关【%s】",
        burstText = "副本大爆!",
        targets = { "九幽魔王", "千年狐妖", "天罡星首领", "秘境宝箱怪" },
        dmgPool = { "连击-5400", "必杀-9800", "五开集火!", "出无级别?" },
        dmgCol = { 126, 244, 175 },
        slashCol = { 96, 228, 255 },
        heroKey = "acc_hero1",
        bossKey = "acc_mob",
        hitInterval = 0.45,
    },
    tetris = {
        statusFmt = "自动消行 · %d批",
        headerFmt = "恭喜清仓【%s】",
        burstText = "四消爆仓!",
        targets = { "军需一号库", "金砖货柜区", "绝密机密舱", "VIP托管库" },
        dmgPool = { "消1行+¥8", "双连+¥16", "三连爆仓!", "Tetris!" },
        dmgCol = { 96, 228, 255 },
        slashCol = { 96, 228, 255 },
        sheet = "Textures/ui_hd/pc/manual/arcade_tetris_blocks.png",
        cols = 3, rows = 2,
        hitInterval = 0.46,
    },
    siege = {
        statusFmt = "自动轰堡 · %d关",
        headerFmt = "恭喜攻破【%s】",
        burstText = "金库坍塌!",
        targets = { "前哨石堡", "哥布林金库", "皇家主城门", "黑龙宝藏塔" },
        dmgPool = { "轰塌木墙!", "分裂三连!", "烈焰爆破!", "首杀三倍!" },
        dmgCol = { 255, 198, 72 },
        slashCol = { 255, 132, 64 },
        sheet = "Textures/ui_hd/pc/manual/arcade_siege_sprites.png",
        cols = 3, rows = 2,
        hitInterval = 0.48,
    },
    miner = {
        statusFmt = "自动挖矿 · %d轮",
        headerFmt = "恭喜挖到【%s】",
        burstText = "巨钻到手!",
        targets = { "金脉深井", "老矿洞二层", "钻石水晶矿", "地下黑金库" },
        dmgPool = { "大金+380", "巨钻+520!", "盲袋暴击!", "炸桶清石!" },
        dmgCol = { 255, 218, 78 },
        slashCol = { 96, 232, 255 },
        sheet = "Textures/ui_hd/pc/manual/arcade_miner_sprites.png",
        cols = 3, rows = 2,
        hitInterval = 0.48,
    },
    merge = {
        statusFmt = "自动合砖 · %d阶",
        headerFmt = "恭喜合出【%s】",
        burstText = "玉玺出世!",
        targets = { "银锭聚宝盆", "翡翠玉璧台", "皇家凤冠匣", "传国玉玺殿" },
        dmgPool = { "铜合银!", "金砖连合!", "红宝飞升!", "凤冠暴涨!" },
        dmgCol = { 255, 206, 84 },
        slashCol = { 255, 168, 64 },
        sheet = "Textures/ui_hd/pc/manual/arcade_merge_tiers.png",
        cols = 3, rows = 3,
        hitInterval = 0.44,
    },
    match3 = {
        statusFmt = "自动三消 · %d单",
        headerFmt = "恭喜通关【%s】",
        burstText = "魔力清屏!",
        targets = { "省榜急单A", "富婆十连冠", "VIP加急单", "全区第一单" },
        dmgPool = { "三连消!", "四消炸弹!", "Combo×4!", "魔力鸟!" },
        dmgCol = { 255, 145, 230 },
        slashCol = { 255, 125, 215 },
        sheet = "Textures/ui_hd/pc/manual/arcade_match3_gems.png",
        cols = 3, rows = 2,
        hitInterval = 0.42,
    },
    brick = {
        statusFmt = "自动破壁 · %d墙",
        headerFmt = "恭喜轰碎【%s】",
        burstText = "三球齐发!",
        targets = { "晶石结界墙", "黄金暗黑殿", "红箱密室阵", "魔神藏宝壁" },
        dmgPool = { "碎砖+30", "金砖破防!", "接住×3球!", "红箱暴富!" },
        dmgCol = { 255, 98, 118 },
        slashCol = { 96, 228, 255 },
        sheet = "Textures/ui_hd/pc/manual/arcade_brick_sprites.png",
        cols = 3, rows = 2,
        hitInterval = 0.40,
    },
}

local FIGHT_DUR  = 2.60
local BURST_DUR  = 0.45
local LOOT_DUR   = 2.45
local VACUUM_DUR = 0.78

local shows_ = {}
local canvasRect_ = nil
local flyingToCoin_ = {}
local flyPops_ = {}

local function additiveBegin(nvg)
    if nvgGlobalCompositeOperation and NVG_LIGHTER then
        nvgGlobalCompositeOperation(nvg, NVG_LIGHTER)
    end
end

local function additiveEnd(nvg)
    if nvgGlobalCompositeOperation then
        nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER or 0)
    end
end

local function randF(rng, lo, hi)
    local r = (rng and rng.Next) and rng:Next() or math.random()
    return lo + r * (hi - lo)
end

local function randI(rng, lo, hi)
    if rng and rng.Int then return rng:Int(lo, hi) end
    return math.random(lo, hi)
end

local function getShowKey(win, gameKey)
    if win and win.id then return "w_" .. tostring(win.id) end
    return "g_" .. tostring(gameKey or "gold")
end

local function makeShowState(gameKey)
    local meta = GAME_SHOW_META[gameKey] or GAME_SHOW_META.gold
    return {
        gameKey = gameKey or "gold",
        waveNum = 1,
        phase = "fight", -- "fight" | "burst" | "loot" | "vacuum"
        phaseT = 0,
        bossHp = 1.0,
        bossName = meta.targets[1] or "深渊领主",
        dmgFloats = {},
        lootItems = {},
        headlineDrop = nil,
        hitAccum = 0,
        consumedRealSeq = 0,
        shockwaveT = 0,
        screenFlashT = 0,
    }
end

local function spawnDmgFloat(st, meta, rng, customTxt)
    local txt = customTxt or meta.dmgPool[randI(rng, 1, #meta.dmgPool)]
    st.dmgFloats[#st.dmgFloats + 1] = {
        xNorm = randF(rng, 0.56, 0.78),
        yNorm = randF(rng, 0.28, 0.44),
        vx = randF(rng, -0.03, 0.04),
        vy = -0.14,
        text = txt,
        col = meta.dmgCol or { 255, 208, 72 },
        age = 0,
        life = 0.78,
    }
    while #st.dmgFloats > 6 do
        table.remove(st.dmgFloats, 1)
    end
end

local function spawnLootFountain(st, s, win, drop, rng, isRealDrop, isBackground)
    st.headlineDrop = drop
    st.lootItems = {}
    local tier = drop.tier or "purple"
    if not isRealDrop and (tier == "gold" or tier == "red") then
        tier = "purple"
        drop = {
            tier = "purple",
            tierLabel = (MiniPlayEngine.TIER_META.purple and MiniPlayEngine.TIER_META.purple.label) or "紫色",
            color = (MiniPlayEngine.TIER_META.purple and MiniPlayEngine.TIER_META.purple.color) or { 205, 118, 255 },
            name = drop.name,
            icon = drop.icon,
            quip = drop.quip,
            scatterIcons = drop.scatterIcons,
            microAmount = drop.microAmount,
            microFans = drop.microFans,
            unitLabel = drop.unitLabel,
            text = drop.text,
        }
        st.headlineDrop = drop
    end

    if win and s then
        MiniPlayEngine.ApplyAutoShowMicroReward(s, st.gameKey, drop, win)
    end
    if isBackground then
        return
    end

    local tierCol = drop.color or { 205, 118, 255 }
    local count = (tier == "red" and 7) or (tier == "gold" and 6) or (tier == "purple" and 5) or 4
    local scatter = drop.scatterIcons or { drop.icon }

    -- 第 1 件为核心爆出物：落在中央偏右正下方，带大号尺寸与通天光柱
    st.lootItems[1] = {
        isMain = true,
        icon = drop.icon,
        tier = tier,
        color = tierCol,
        x = 0.65,
        y = 0.48,
        vx = randF(rng, -0.05, 0.03),
        vy = -0.44,
        floorY = 0.66,
        size = (tier == "red" and 36) or (tier == "gold" and 33) or 30,
        rot = 0,
        vrot = randF(rng, -3.5, 3.5),
        bounced = 0,
        vacDelay = 0.14,
    }

    -- 周围伴随散落金币/蓝紫材料堆，制造「爆了一地装备」的爽感
    for i = 2, count do
        local spread = (i - 1) - (count - 1) * 0.5
        local iconPath = scatter[((i - 2) % #scatter) + 1] or drop.icon
        local subCol = (i % 2 == 0) and { 255, 208, 72 } or tierCol
        st.lootItems[i] = {
            isMain = false,
            icon = iconPath,
            tier = (i % 3 == 0 and tier == "red") and "gold" or "blue",
            color = subCol,
            x = 0.66,
            y = 0.49,
            vx = spread * 0.068 + randF(rng, -0.03, 0.03),
            vy = randF(rng, -0.52, -0.30),
            floorY = randF(rng, 0.60, 0.74),
            size = randF(rng, 20, 25),
            rot = randF(rng, -0.2, 0.2),
            vrot = randF(rng, -5.0, 5.0),
            bounced = 0,
            vacDelay = (i - 1) * 0.05,
        }
    end
    local tierLevel = (tier == "red") and 3 or ((tier == "gold") and 2 or 1)
    if isRealDrop and (tier == "purple" or tier == "gold" or tier == "red") then
        local meta = GAME_SHOW_META[st.gameKey] or GAME_SHOW_META.gold
        local cfg = MiniPlayEngine.GetConfig(st.gameKey)
        local curKey = cfg and cfg.currency
        local numVal = drop.microAmount or 0
        if numVal <= 0 and drop.text then
            numVal = tonumber(string.match(tostring(drop.text), "[%d%.]+")) or 0
        end
        local estCash = 0
        if numVal > 0 then
            if curKey == "gold" or curKey == "raid" or curKey == "private" then
                estCash = numVal * ((s and Market.GetPrice(s, curKey)) or 1.25)
            else
                estCash = numVal
            end
        end
        estCash = math.max(1.0, estCash)
        if tier == "red" then
            tierLevel = 3
        elseif tier == "gold" then
            tierLevel = 2
        else
            tierLevel = 1
        end
        State.runtime.pendingLootCard = {
            header = string.format(meta.headerFmt or "恭喜打败【%s】", st.bossName or "副本领主"),
            name = drop.name or "稀世战利品",
            icon = drop.icon or "Textures/ui_hd/market/mkt_dnf_mythic.png",
            tier = tier,
            tierLevel = tierLevel,
            estCash = estCash,
            subText = (drop.text and drop.text ~= "") and (drop.text .. (curKey == "gold" and "无色" or ((curKey == "raid" and "摸金币") or ((curKey == "private" and "元宝") or "")))) or "",
            color = tierCol,
        }
    end
    if isRealDrop and tierLevel >= 3 then
        Audio.Play("wb_mythic")
    elseif isRealDrop and (tierLevel == 2 or tier == "gold") then
        Audio.Play("wb_bigdrop")
    elseif tier == "purple" then
        Audio.Play("wb_cash")
    end
end

local function triggerBurst(st, s, win, rng, overrideDrop, isBackground)
    st.phase = "burst"
    st.phaseT = 0
    st.bossHp = 0
    st.shockwaveT = isBackground and 0 or 0
    st.screenFlashT = isBackground and 0 or 0.26
    local meta = GAME_SHOW_META[st.gameKey] or GAME_SHOW_META.gold
    if not isBackground then
        spawnDmgFloat(st, meta, rng, meta.burstText)
    end
    local isRealDrop = (overrideDrop ~= nil)
    local drop = overrideDrop or MiniPlayEngine.RollAutoShowDrop(s, st.gameKey, rng)
    spawnLootFountain(st, s, win, drop, rng, isRealDrop, isBackground)
end

function PcAutoLootShow.GetShowState(win, gameKey)
    local gk = (win and win.key) or gameKey or "gold"
    local sk = getShowKey(win, gk)
    return shows_[sk]
end

function PcAutoLootShow.PruneClosedWindows(s)
    local activeIds = {}
    if s and s.p1 and s.p1.pc and type(s.p1.pc.windows) == "table" then
        for _, w in ipairs(s.p1.pc.windows) do
            if w and w.id then activeIds["w_" .. tostring(w.id)] = true end
        end
    end
    for k, _ in pairs(shows_) do
        if k:sub(1, 2) == "w_" and not activeIds[k] then
            shows_[k] = nil
        end
    end
end

function PcAutoLootShow.ResetAll()
    shows_ = {}
    flyingToCoin_ = {}
    flyPops_ = {}
    canvasRect_ = nil
end

function PcAutoLootShow.SetCanvasRect(x, y, w, h)
    if x and y and w and h and w > 4 and h > 4 then
        canvasRect_ = { x = x, y = y, w = w, h = h }
    end
end

function PcAutoLootShow.GetFlyingCount()
    return #flyingToCoin_
end

function PcAutoLootShow.TickFlying(dt, tx, ty, onArriveFn)
    local step = min(max(dt or 0, 0), 0.05)
    for i = #flyPops_, 1, -1 do
        local p = flyPops_[i]
        p.t = p.t + step
        if p.t >= p.dur then table.remove(flyPops_, i) end
    end
    if not tx or not ty then
        if #flyingToCoin_ > 0 and canvasRect_ then
            tx = canvasRect_.x + canvasRect_.w * 0.14
            ty = canvasRect_.y + canvasRect_.h + 88
        else
            return
        end
    end
    for i = #flyingToCoin_, 1, -1 do
        local f = flyingToCoin_[i]
        f.t = f.t + step
        if f.t >= (f.delay + f.dur) then
            local c = f.color or { 255, 206, 78 }
            flyPops_[#flyPops_ + 1] = { x = tx, y = ty, r0 = f.isMain and 16 or 10, color = c, t = 0, dur = 0.24 }
            if #flyPops_ > 10 then table.remove(flyPops_, 1) end
            if onArriveFn then onArriveFn(f.isMain) end
            table.remove(flyingToCoin_, i)
        else
            f.tx = tx
            f.ty = ty
        end
    end
end

function PcAutoLootShow.RenderFlying(nvg)
    for _, f in ipairs(flyingToCoin_) do
        if f.t >= f.delay and f.tx and f.ty then
            local u = max(0, min(1, (f.t - f.delay) / max(0.01, f.dur)))
            local e = 1 - (1 - u) * (1 - u)
            local mx = (f.sx + f.tx) * 0.5 + (f.arc or 0)
            local my = (f.sy + f.ty) * 0.5 - 22
            local inv = 1 - e
            local px = inv * inv * f.sx + 2 * inv * e * mx + e * e * f.tx
            local py = inv * inv * f.sy + 2 * inv * e * my + e * e * f.ty
            local sz = (f.size or 24) * (1.0 - 0.36 * u)
            local alpha = (u > 0.85) and max(0.25, 1.0 - (u - 0.85) / 0.15 * 0.75) or 1.0
            local c = f.color or { 255, 206, 78 }

            additiveBegin(nvg)
            nvgBeginPath(nvg)
            nvgCircle(nvg, px, py, sz * 0.62)
            nvgFillPaint(nvg, nvgRadialGradient(nvg, px, py, 2, sz * 0.62,
                nvgRGBA(c[1], c[2], c[3], floor(170 * alpha)), nvgRGBA(c[1], c[2], c[3], 0)))
            nvgFill(nvg)
            additiveEnd(nvg)

            if f.icon then
                UITheme.DrawImageFit(nvg, f.icon, px - sz * 0.5, py - sz * 0.5, sz, sz, alpha, "contain")
            end
        end
    end
    for _, p in ipairs(flyPops_) do
        local u = max(0, min(1, p.t / p.dur))
        local c = p.color or { 255, 212, 82 }
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, p.x, p.y, 4 + u * (p.r0 or 14))
        nvgStrokeWidth(nvg, max(0.8, 2.6 * (1 - u)))
        nvgStrokeColor(nvg, nvgRGBA(c[1], c[2], c[3], floor(220 * (1 - u))))
        nvgStroke(nvg)
        additiveEnd(nvg)
    end
end

function PcAutoLootShow.GetPrewarmTextures()
    local seen, out = {}, {}
    local function add(p)
        if p and p ~= "" and not seen[p] then
            seen[p] = true
            out[#out + 1] = p
        end
    end
    for _, p in pairs(SPR_TEX) do add(p) end
    for _, p in ipairs(MiniPlayEngine.GetPrewarmShowTextures() or {}) do add(p) end
    return out
end

function PcAutoLootShow.Tick(dt, s, win, rng, isBackground)
    local step = min(max(dt or 0, 0), 0.10)
    local gk = (win and win.key) or (s and s.p1 and s.p1.activity) or "gold"
    local sk = getShowKey(win, gk)
    local st = shows_[sk]
    if not st or st.gameKey ~= gk then
        local cnt = 0
        for _ in pairs(shows_) do cnt = cnt + 1 end
        if cnt > 12 then
            PcAutoLootShow.PruneClosedWindows(s)
        end
        st = makeShowState(gk)
        shows_[sk] = st
    end

    local meta = GAME_SHOW_META[gk] or GAME_SHOW_META.gold

    -- 推进漂浮伤害数字
    if not isBackground then
        for i = #st.dmgFloats, 1, -1 do
            local f = st.dmgFloats[i]
            f.age = f.age + step
            f.x = (f.x or f.xNorm) + f.vx * step
            f.xNorm = f.x
            f.yNorm = f.yNorm + f.vy * step
            if f.age >= f.life then
                table.remove(st.dmgFloats, i)
            end
        end
        if st.screenFlashT > 0 then
            st.screenFlashT = max(0, st.screenFlashT - step)
        end
    else
        st.screenFlashT = 0
    end

    -- 若真实结算产出 pendingVisualDrop，则立即触发炫酷爆装演出
    if win and win.pendingVisualDrop and (win.pendingVisualDrop.seq or 0) > (st.consumedRealSeq or 0) then
        local vd = win.pendingVisualDrop
        st.consumedRealSeq = vd.seq or (st.consumedRealSeq + 1)
        local tierKey = vd.tier or "gold"
        local tMeta = MiniPlayEngine.TIER_META[tierKey] or MiniPlayEngine.TIER_META.gold
        local fallback = MiniPlayEngine.RollAutoShowDrop(s, gk, rng)
        local merged = {
            tier = tierKey,
            tierLabel = tMeta.label,
            color = tMeta.color,
            name = vd.name or fallback.name,
            icon = vd.icon or fallback.icon,
            quip = vd.quip or fallback.quip,
            scatterIcons = fallback.scatterIcons,
            text = vd.text or fallback.text,
            microAmount = 0,
            microFans = 0,
        }
        triggerBurst(st, s, win, rng, merged, isBackground)
        return st
    end

    st.phaseT = st.phaseT + step

    if st.phase == "fight" then
        local prog = min(1.0, st.phaseT / FIGHT_DUR)
        st.bossHp = max(0.02, 1.0 - prog * 0.96)
        if not isBackground then
            st.hitAccum = st.hitAccum + step
            if st.hitAccum >= meta.hitInterval then
                st.hitAccum = 0
                spawnDmgFloat(st, meta, rng)
            end
        end
        if st.phaseT >= FIGHT_DUR then
            triggerBurst(st, s, win, rng, nil, isBackground)
        end
    elseif st.phase == "burst" then
        st.shockwaveT = min(1.0, st.phaseT / BURST_DUR)
        -- 物品初抛飞溅物理
        for _, it in ipairs(st.lootItems) do
            it.vy = it.vy + 1.95 * step
            it.x = max(0.36, min(0.86, it.x + it.vx * step))
            it.y = it.y + it.vy * step
            it.rot = it.rot + it.vrot * step
            if it.y >= it.floorY then
                it.y = it.floorY
                it.vy = -abs(it.vy) * 0.42
                it.vx = it.vx * 0.55
                it.vrot = it.vrot * 0.45
                it.bounced = it.bounced + 1
            end
        end
        if st.phaseT >= BURST_DUR then
            st.phase = "loot"
            st.phaseT = 0
        end
    elseif st.phase == "loot" then
        for _, it in ipairs(st.lootItems) do
            if it.y < it.floorY or abs(it.vy) > 0.04 then
                it.vy = it.vy + 1.95 * step
                it.x = max(0.36, min(0.86, it.x + it.vx * step))
                it.y = it.y + it.vy * step
                it.rot = it.rot + it.vrot * step
                if it.y >= it.floorY then
                    it.y = it.floorY
                    it.vy = (it.bounced < 2) and (-abs(it.vy) * 0.34) or 0
                    it.vx = it.vx * 0.4
                    it.vrot = 0
                    it.rot = 0
                    it.bounced = it.bounced + 1
                end
            else
                it.rot = it.rot * 0.85
            end
        end
        if st.phaseT >= LOOT_DUR then
            st.phase = "vacuum"
            st.phaseT = 0
            if canvasRect_ and #st.lootItems > 0 then
                for i, it in ipairs(st.lootItems) do
                    flyingToCoin_[#flyingToCoin_ + 1] = {
                        sx = canvasRect_.x + (it.x or 0.65) * canvasRect_.w,
                        sy = canvasRect_.y + (it.y or 0.62) * canvasRect_.h,
                        icon = it.icon,
                        size = (it.size or 24) * 0.92,
                        color = it.color,
                        isMain = (it.isMain == true),
                        delay = it.vacDelay or ((i - 1) * 0.04),
                        t = 0,
                        dur = 0.58,
                        arc = (i % 2 == 0 and -26 or 24),
                    }
                end
                while #flyingToCoin_ > 18 do table.remove(flyingToCoin_, 1) end
                st.lootItems = {}
            end
        end
    elseif st.phase == "vacuum" then
        local vacDestX, vacDestY = 0.14, 1.08
        for _, it in ipairs(st.lootItems) do
            local tLocal = max(0, st.phaseT - (it.vacDelay or 0))
            if tLocal > 0 then
                local pull = min(1.0, step * 7.8)
                it.x = it.x + (vacDestX - it.x) * pull
                it.y = it.y + (vacDestY - it.y) * pull
            end
        end
        if st.phaseT >= VACUUM_DUR then
            st.waveNum = st.waveNum + 1
            st.phase = "fight"
            st.phaseT = 0
            st.bossHp = 1.0
            st.hitAccum = 0
            st.lootItems = {}
            st.headlineDrop = nil
            local tList = meta.targets
            st.bossName = tList[((st.waveNum - 1) % #tList) + 1] or "深渊领主"
        end
    end

    return st
end

-- ============================================================================
-- 公共绘制原语
-- ============================================================================
local function drawSkillHotbar(nvg, x, y, w, h, t)
    local barW = 148
    local bx0 = x + (w - barW) * 0.5
    local by0 = y + h - 22

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx0 - 4, by0 - 2, barW + 8, 18, 5)
    nvgFillColor(nvg, nvgRGBA(8, 12, 24, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(120, 175, 245, 95))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, bx0 - 15, by0 + 7, 6.5)
    nvgFillColor(nvg, nvgRGBA(215, 42, 62, 235))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, bx0 + barW + 15, by0 + 7, 6.5)
    nvgFillColor(nvg, nvgRGBA(32, 135, 245, 235))
    nvgFill(nvg)

    local keys = { "Q", "W", "E", "R", "A", "S" }
    local cols = {
        { 255, 175, 55 }, { 80, 215, 255 }, { 255, 96, 175 },
        { 185, 115, 255 }, { 96, 235, 155 }, { 255, 215, 85 },
    }
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    for i = 1, 6 do
        local sx = bx0 + (i - 1) * 24 + 3
        local col = cols[i]
        local cd = (t * (0.4 + i * 0.13)) % 1.0
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, by0 + 1, 18, 13, 2.5)
        nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 150))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, sx, by0 + 1, 18, 13 * cd)
        nvgFillColor(nvg, nvgRGBA(6, 10, 22, 155))
        nvgFill(nvg)
        nvgFontSize(nvg, 8.2)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(248, 252, 255, 240))
        nvgText(nvg, sx + 9, by0 + 7.5, keys[i], nil)
    end
end

local function drawGameSprite(nvg, key, cx, cy, size, opts)
    opts = opts or {}
    local tex = opts.rawTex or SPR_TEX[key]
    if not tex then return end
    local shadowY = opts.shadowY or (cy + size * 0.41)
    if opts.shadow ~= false then
        nvgBeginPath(nvg)
        nvgEllipse(nvg, cx, shadowY, size * 0.28, max(3, size * 0.08))
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, opts.shadowAlpha or 145))
        nvgFill(nvg)
    end
    if opts.auraCol then
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, size * 0.36)
        nvgFillColor(nvg, nvgRGBA(opts.auraCol[1], opts.auraCol[2], opts.auraCol[3], opts.auraCol[4] or 70))
        nvgFill(nvg)
        additiveEnd(nvg)
    end
    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)
    if opts.rot and opts.rot ~= 0 then
        nvgRotate(nvg, opts.rot)
    end
    local sx = opts.sx or 1.0
    local sy = opts.sy or 1.0
    if sx ~= 1.0 or sy ~= 1.0 then
        nvgScale(nvg, sx, sy)
    end
    UITheme.DrawImageFit(nvg, tex, -size * 0.5, -size * 0.5, size, size, opts.alpha or 1.0, "contain")
    nvgRestore(nvg)
end

local function drawUnitHpBar(nvg, cx, topY, bw, ratio, fillCol, nameTag)
    if nameTag and nameTag ~= "" then
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 8.8)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_BOTTOM or 32))
        nvgFillColor(nvg, nvgRGBA(246, 250, 255, 235))
        nvgText(nvg, cx, topY - 2, nameTag, nil)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - bw * 0.5, topY, bw, 4.5, 2.2)
    nvgFillColor(nvg, nvgRGBA(8, 10, 18, 220))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - bw * 0.5 + 0.5, topY + 0.5, max(2, (bw - 1) * max(0.04, min(1, ratio))), 3.5, 1.8)
    nvgFillColor(nvg, nvgRGBA(fillCol[1], fillCol[2], fillCol[3], 245))
    nvgFill(nvg)
end

local function drawSlashArc(nvg, cx, cy, r, phase, col)
    if phase >= 0.65 then return end
    local a1 = -1.0 + phase * 1.45
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgArc(nvg, cx, cy, r + phase * 14, a1, a1 + 1.45, NVG_CW or 2)
    nvgStrokeWidth(nvg, 4.2)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(220 * (1 - phase))))
    nvgStroke(nvg)
    additiveEnd(nvg)
end

-- ============================================================================
-- 爆装光柱 + 战利品弹跳堆 + 自动吸金特效
-- ============================================================================
local function drawLootExplosionLayer(nvg, x, y, w, h, t, st)
    -- 1. 震波爆点
    if st.phase == "burst" then
        local p = st.shockwaveT or 0
        local cx, cy = x + w * 0.66, y + h * 0.54
        local tierCol = (st.headlineDrop and st.headlineDrop.color) or { 255, 204, 68 }
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, 14 + p * 68)
        nvgStrokeWidth(nvg, max(1.0, 5.0 * (1 - p)))
        nvgStrokeColor(nvg, nvgRGBA(tierCol[1], tierCol[2], tierCol[3], floor(230 * (1 - p))))
        nvgStroke(nvg)
        if st.screenFlashT > 0 then
            nvgBeginPath(nvg)
            nvgRect(nvg, x, y, w, h)
            nvgFillColor(nvg, nvgRGBA(tierCol[1], tierCol[2], tierCol[3], floor(68 * (st.screenFlashT / 0.26))))
            nvgFill(nvg)
        end
        additiveEnd(nvg)
    end

    if st.phase == "fight" then return end

    local vacAlpha = (st.phase == "vacuum") and max(0.15, 1.0 - (st.phaseT / VACUUM_DUR) * 0.85) or 1.0

    -- 2. 通天稀世光柱（紫 / 金 / 红 才亮起明显光柱）
    local mainItem = st.lootItems[1]
    if mainItem and (mainItem.tier == "purple" or mainItem.tier == "gold" or mainItem.tier == "red") then
        local px = x + w * mainItem.x
        local py = y + h * mainItem.y
        local c = mainItem.color
        local beamW = (mainItem.tier == "red" and 26) or (mainItem.tier == "gold" and 20) or 14
        local beamAlpha = floor(((mainItem.tier == "red" and 165) or (mainItem.tier == "gold" and 135) or 98) * vacAlpha)
        local pulse = 0.86 + 0.14 * sin(t * 9.0)

        additiveBegin(nvg)
        -- 竖向渐变光柱直达屏幕顶部
        nvgBeginPath(nvg)
        nvgRect(nvg, px - beamW * 0.5 * pulse, y, beamW * pulse, max(12, py - y + 6))
        nvgFillPaint(nvg, nvgLinearGradient(nvg, px, py, px, y,
            nvgRGBA(c[1], c[2], c[3], beamAlpha), nvgRGBA(c[1], c[2], c[3], 0)))
        nvgFill(nvg)
        -- 中心高光芯线
        nvgBeginPath(nvg)
        nvgRect(nvg, px - 2.2, y + 8, 4.4, max(8, py - y - 2))
        nvgFillPaint(nvg, nvgLinearGradient(nvg, px, py, px, y + 8,
            nvgRGBA(255, 250, 232, floor(beamAlpha * 0.95)), nvgRGBA(255, 255, 255, 0)))
        nvgFill(nvg)
        -- 地面光圈扩散
        nvgBeginPath(nvg)
        nvgEllipse(nvg, px, py + mainItem.size * 0.34, beamW * 0.95 * pulse, 6.5)
        nvgFillColor(nvg, nvgRGBA(c[1], c[2], c[3], floor(beamAlpha * 0.72)))
        nvgFill(nvg)
        additiveEnd(nvg)
    end

    -- 3. 绘制所有物理弹跳掉落装备/金币图标
    for idx = #st.lootItems, 1, -1 do
        local it = st.lootItems[idx]
        local ix = x + w * it.x
        local iy = y + h * it.y
        local fy = y + h * it.floorY
        local c = it.color or { 255, 208, 72 }
        local sz = it.size * ((st.phase == "vacuum") and (0.55 + 0.45 * vacAlpha) or 1.0)

        -- 阴影贴合真实地面高度
        local heightScale = max(0.35, 1.0 - max(0, (fy - iy) / 48))
        nvgBeginPath(nvg)
        nvgEllipse(nvg, ix, fy + sz * 0.28, sz * 0.34 * heightScale, max(2, sz * 0.10 * heightScale))
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, floor(145 * vacAlpha * heightScale)))
        nvgFill(nvg)

        -- 物品光晕环
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, ix, iy, sz * 0.52)
        nvgFillColor(nvg, nvgRGBA(c[1], c[2], c[3], floor((it.isMain and 95 or 48) * vacAlpha)))
        nvgFill(nvg)
        additiveEnd(nvg)

        nvgSave(nvg)
        nvgTranslate(nvg, ix, iy)
        if it.rot and it.rot ~= 0 then nvgRotate(nvg, it.rot) end
        UITheme.DrawImageFit(nvg, it.icon, -sz * 0.5, -sz * 0.5, sz, sz, vacAlpha, "contain")
        nvgRestore(nvg)
    end

    -- 4. 稀世大爆已迁移至屏外居中庆贺大卡（LootDropOverlay），屏内保留吸金阶段轻量飘字
    local hd = st.headlineDrop
    if st.phase == "vacuum" then
        local vx, vy = x + w * 0.27, y + h * 0.27 - (st.phaseT / VACUUM_DUR) * 10
        local vacTxt = "已自动拾取入包 " .. ((hd and hd.text) or "")
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, vx - 64, vy - 9, 128, 18, 6)
        nvgFillColor(nvg, nvgRGBA(10, 14, 24, floor(215 * vacAlpha)))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(255, 212, 84, floor(215 * vacAlpha)))
        nvgStroke(nvg)
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 9.8)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(255, 224, 96, floor(250 * vacAlpha)))
        nvgText(nvg, vx, vy, vacTxt, nil)
    end
end

-- ============================================================================
-- 6 款游戏画面演出主体（与爆装阶段无缝衔接：战斗 -> Boss消散 -> 满屏爆装）
-- ============================================================================
local function renderGoldScene(nvg, x, y, w, h, t, s, win, st)
    local p1 = s and s.p1
    local dual = p1 and p1.dualOpen
    local fighting = (st.phase == "fight")
    local burst = (st.phase == "burst")

    if fighting or burst then
        local shake = burst and sin(t * 58) * 5 or (sin(t * 28) * 1.6)
        local bossAlpha = burst and max(0, 1 - st.shockwaveT * 1.4) or 1.0
        local mx = x + w * 0.70 + shake
        local my = y + h * 0.52 - (burst and st.shockwaveT * 12 or abs(sin(t * 4.5)) * 3)
        drawGameSprite(nvg, "gold_mob", mx, my, 66, {
            alpha = bossAlpha,
            rot = burst and 0.25 or 0.04,
            auraCol = burst and { 255, 210, 72, 130 } or { 155, 70, 235, 65 },
        })
        if fighting then
            drawUnitHpBar(nvg, mx, my - 34, 52, st.bossHp, { 255, 78, 88 }, st.bossName)
        end
    end

    for c = 1, (dual and 2 or 1) do
        local slash = fighting and ((t * 2.3 + c * 0.45) % 1.0) or 0.9
        local lunge = (fighting and slash < 0.35) and sin(slash / 0.35 * pi) * 14 or 0
        local hx = x + w * (c == 1 and 0.28 or 0.17) + lunge
        local hy = y + h * (c == 1 and 0.55 or 0.62) - abs(sin(t * 3.6 + c)) * 3
        local sz = (c == 1) and 68 or 56
        drawGameSprite(nvg, "gold_hero", hx, hy, sz, {
            rot = (fighting and slash < 0.35) and 0.09 or sin(t * 2 + c) * 0.03,
            auraCol = (c == 1) and { 255, 78, 72, 68 } or { 255, 196, 72, 60 },
        })
        if fighting then
            drawSlashArc(nvg, hx + 22, hy - 4, 24, slash, { 255, 195, 68 })
        end
    end

    drawLootExplosionLayer(nvg, x, y, w, h, t, st)
    drawSkillHotbar(nvg, x, y, w, h, t)
end

local function renderRaidScene(nvg, x, y, w, h, t, s, win, st)
    local p1 = s and s.p1
    local tier = (win and win.raidTier) or (p1 and p1.raidTier) or 1
    local fighting = (st.phase == "fight")
    local burst = (st.phase == "burst")

    local lx = x + w * 0.25
    local ly = y + h * 0.56 - abs(sin(t * 2.8)) * 3
    drawGameSprite(nvg, "raid_loot", lx, ly, 44, {
        shadow = false,
        rot = sin(t * 2.4) * 0.06,
        auraCol = { 255, 195, 68, 75 },
    })

    if fighting or burst then
        local ex = x + w * 0.69 + (burst and sin(t * 50) * 4 or sin(t * 2.2) * 5)
        local ey = y + h * 0.51
        local bAlpha = burst and max(0, 1 - st.shockwaveT * 1.3) or 1.0
        drawGameSprite(nvg, "raid_enemy", ex, ey, 68, {
            alpha = bAlpha,
            auraCol = { 255, 92, 80, 72 },
        })
        if fighting then
            drawUnitHpBar(nvg, ex, ey - 35, 52, st.bossHp, { 96, 240, 165 }, st.bossName)
            local cx, cy = ex - 4 + sin(t * 4.0) * 6, ey - 6 + cos(t * 3.1) * 4
            additiveBegin(nvg)
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx, cy, 12)
            nvgStrokeWidth(nvg, 1.4)
            nvgStrokeColor(nvg, nvgRGBA(255, 86, 92, 185))
            nvgStroke(nvg)
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx, cy, 2.2)
            nvgFillColor(nvg, nvgRGBA(255, 95, 95, 250))
            nvgFill(nvg)
            additiveEnd(nvg)
        end
    end

    -- 雷达小圈
    local rx, ry, rr = x + w - 26, y + 42, 14
    nvgBeginPath(nvg)
    nvgCircle(nvg, rx, ry, rr)
    nvgFillColor(nvg, nvgRGBA(8, 28, 20, 200))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(90, 240, 160, 185))
    nvgStroke(nvg)
    local ang = (t * 2.8) % (pi * 2)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, rx, ry)
    nvgLineTo(nvg, rx + cos(ang) * rr, ry + sin(ang) * rr)
    nvgStrokeWidth(nvg, 1.8)
    nvgStrokeColor(nvg, nvgRGBA(96, 255, 175, 235))
    nvgStroke(nvg)

    drawLootExplosionLayer(nvg, x, y, w, h, t, st)

    local tNames = { "裸跑刀", "四级半装", "六套满改" }
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 10, y + h - 22, 148, 16, 4)
    nvgFillColor(nvg, nvgRGBA(8, 20, 18, 215))
    nvgFill(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.0)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(165, 248, 195, 240))
    nvgText(nvg, x + 16, y + h - 14, "战区搜刮 · " .. (tNames[tier] or "裸跑刀"), nil)
end

local function renderBoostScene(nvg, x, y, w, h, t, s, win, st)
    local p1 = s and s.p1
    local fighting = (st.phase == "fight")
    local burst = (st.phase == "burst")
    local p1x, p1y = x + w * 0.28 + sin(t * 2.6) * 8, y + h * 0.54 + cos(t * 2.3) * 4

    drawGameSprite(nvg, "boost_hero", p1x, p1y, 64, {
        rot = sin(t * 3.1) * 0.05,
        auraCol = { 72, 210, 255, 72 },
    })

    if fighting or burst then
        local p2x, p2y = x + w * 0.70 + cos(t * 2.6) * 6, y + h * 0.48
        if fighting then
            local shot = (t * 2.6) % 1.0
            additiveBegin(nvg)
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, p1x + 18, p1y - 4)
            nvgLineTo(nvg, p1x + 18 + (p2x - p1x - 22) * shot, p1y - 4 + (p2y - p1y) * shot)
            nvgStrokeWidth(nvg, 3.0)
            nvgStrokeColor(nvg, nvgRGBA(72, 225, 255, 210))
            nvgStroke(nvg)
            additiveEnd(nvg)
        end
        drawGameSprite(nvg, "boost_enemy", p2x, p2y, 60, {
            alpha = burst and max(0, 1 - st.shockwaveT * 1.4) or 1.0,
            auraCol = { 215, 72, 255, 70 },
        })
        if fighting then
            drawUnitHpBar(nvg, p2x, p2y - 33, 48, st.bossHp, { 255, 92, 118 }, st.bossName)
        end
    end

    local leftM = floor(((win and win.boostLeft) or (p1 and p1.boostLeft) or 4) * 30)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_BOTTOM or 32))
    nvgFillColor(nvg, nvgRGBA(255, 224, 110, 235))
    nvgText(nvg, x + w - 10, y + h - 24, string.format("交单倒计 %d分", leftM), nil)

    drawLootExplosionLayer(nvg, x, y, w, h, t, st)
    drawSkillHotbar(nvg, x, y, w, h, t)
end

local function renderCompanionScene(nvg, x, y, w, h, t, s, win, st)
    local hx = x + w * 0.27
    local hy = y + h * 0.56 - abs(sin(t * 2.5)) * 3
    drawGameSprite(nvg, "comp_host", hx, hy, 82, {
        shadow = false,
        rot = sin(t * 1.8) * 0.03,
        auraCol = { 255, 115, 205, 65 },
    })

    if st.phase == "fight" then
        local fly = (t * 0.65) % 1.0
        local rx = x + w * (0.48 + fly * 0.24)
        local ry = y + h * (0.62 - fly * 0.26)
        drawGameSprite(nvg, "comp_rocket", rx, ry, 34, {
            shadow = false,
            alpha = (fly < 0.85) and 1.0 or (1.0 - (fly - 0.85) / 0.15),
            auraCol = { 255, 205, 88, 72 },
        })
        drawUnitHpBar(nvg, x + w * 0.68, y + h * 0.36, 54, 1.0 - st.bossHp, { 255, 115, 205 }, st.bossName)
    end

    local totalW = w * 0.72
    local startX = x + (w - totalW) * 0.5
    local bw = totalW / 16 - 2.5
    for i = 1, 16 do
        local bh = 5 + 16 * abs(sin(t * 6.8 + i * 0.52) * cos(t * 2.3 - i * 0.31))
        local bx = startX + (i - 1) * (bw + 2.5)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, y + h * 0.92 - bh, bw, bh, 2)
        nvgFillColor(nvg, (i % 2 == 0) and nvgRGBA(255, 105, 205, 205) or nvgRGBA(80, 225, 255, 205))
        nvgFill(nvg)
    end

    drawLootExplosionLayer(nvg, x, y, w, h, t, st)
end

local function renderPrivateScene(nvg, x, y, w, h, t, s, win, st)
    local fighting = (st.phase == "fight")
    local burst = (st.phase == "burst")
    local slash = fighting and ((t * 2.4) % 1.0) or 0.9
    local lunge = (fighting and slash < 0.35) and sin(slash / 0.35 * pi) * 16 or 0
    local hx, hy = x + w * 0.29 + lunge, y + h * 0.54 - abs(sin(t * 3.8)) * 3

    if fighting or burst then
        local bx, by = x + w * 0.70 + (slash < 0.4 and 4 or 0), y + h * 0.50
        drawGameSprite(nvg, "priv_boss", bx, by, 72, {
            alpha = burst and max(0, 1 - st.shockwaveT * 1.4) or 1.0,
            rot = (slash < 0.4) and 0.07 or sin(t * 2) * 0.03,
            auraCol = { 255, 92, 36, 75 },
        })
        if fighting then
            drawUnitHpBar(nvg, bx, by - 36, 52, st.bossHp, { 255, 128, 42 }, st.bossName)
        end
    end

    drawGameSprite(nvg, "priv_hero", hx, hy, 74, {
        rot = (fighting and slash < 0.35) and 0.09 or 0,
        auraCol = { 255, 204, 68, 80 },
    })
    if fighting then
        drawSlashArc(nvg, hx + 24, hy - 6, 26, slash, { 255, 212, 62 })
    end

    drawLootExplosionLayer(nvg, x, y, w, h, t, st)
    drawSkillHotbar(nvg, x, y, w, h, t)
end

local function renderAccountScene(nvg, x, y, w, h, t, s, win, st)
    local p1 = s and s.p1
    local openCnt = (p1 and p1.multiOpen) and min(5, max(3, p1.multiOpen)) or 5
    local fighting = (st.phase == "fight")
    local burst = (st.phase == "burst")

    if fighting or burst then
        local bossX, bossY = x + w * 0.72, y + h * 0.49 - abs(sin(t * 3.1)) * 3
        drawGameSprite(nvg, "acc_mob", bossX, bossY, 64, {
            alpha = burst and max(0, 1 - st.shockwaveT * 1.4) or 1.0,
            rot = sin(t * 4.5) * 0.05,
            auraCol = { 72, 235, 165, 70 },
        })
        if fighting then
            drawUnitHpBar(nvg, bossX, bossY - 32, 50, st.bossHp, { 96, 235, 165 }, st.bossName)
            drawSlashArc(nvg, bossX - 20, bossY - 4, 22, (t * 2.0) % 1.0, { 96, 225, 255 })
        end
    end

    local slots = {
        { 0.14, 0.46 }, { 0.25, 0.39 }, { 0.20, 0.61 }, { 0.33, 0.56 }, { 0.39, 0.43 },
    }
    for i = 1, openCnt do
        local sp = slots[i]
        local key = (i % 2 == 1) and "acc_hero1" or "acc_hero2"
        local hx = x + w * sp[1] + sin(t * 3.2 + i) * 3
        local hy = y + h * sp[2] - abs(sin(t * 4.1 + i * 0.9)) * 3
        drawGameSprite(nvg, key, hx, hy, 40, {
            auraCol = (i % 2 == 1) and { 72, 210, 255, 55 } or { 255, 195, 68, 55 },
        })
    end

    drawLootExplosionLayer(nvg, x, y, w, h, t, st)

    local acc = p1 and p1.accounts and p1.accounts[1]
    local prog = acc and (acc.progress / max(1, acc.target)) or 0.35
    local bx, by, bw = x + 16, y + h - 14, w - 32
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, by, bw, 6, 3)
    nvgFillColor(nvg, nvgRGBA(10, 16, 28, 225))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, by, max(8, bw * prog), 6, 3)
    nvgFillColor(nvg, nvgRGBA(96, 240, 160, 245))
    nvgFill(nvg)
end

local function renderArcadeAutoScene(nvg, x, y, w, h, t, s, win, st)
    local meta = GAME_SHOW_META[st.gameKey]
    if not meta or not meta.sheet then return end
    local cols, rows = meta.cols or 3, meta.rows or 2
    local total = cols * rows
    local fighting = (st.phase == "fight")
    local burst = (st.phase == "burst")

    for i = 1, 5 do
        local cellIdx = ((i + floor(t * 0.7)) % total) + 1
        local px = x + w * (0.16 + (i - 1) * 0.17) + sin(t * 2.4 + i) * 4
        local py = y + h * (0.44 + cos(t * 3.1 + i * 1.1) * 0.08)
        local sz = (i == 3 and 52 or 38) * (burst and 1.12 or 1.0)
        SpriteSheet.DrawGridIcon(nvg, meta.sheet, cellIdx, cols, rows, px - sz * 0.5, py - sz * 0.5, sz, sz, {
            alpha = fighting and 0.96 or 0.85,
            rot = sin(t * 2.1 + i) * 0.12,
        })
    end

    if fighting then
        drawUnitHpBar(nvg, x + w * 0.5, y + 32, min(140, w * 0.46), st.bossHp, meta.dmgCol or { 255, 208, 72 }, st.bossName)
    end
    drawLootExplosionLayer(nvg, x, y, w, h, t, st)
end

-- ============================================================================
-- 总渲染入口（含飘字 + 顶部自动刷怪角标 & 已爆件数计数）
-- ============================================================================
function PcAutoLootShow.Render(nvg, x, y, w, h, t, s, win)
    local act = (win and win.key) or (s and s.p1 and s.p1.activity) or "gold"
    local sk = getShowKey(win, act)
    local st = shows_[sk]
    if not st or st.gameKey ~= act then
        st = makeShowState(act)
        shows_[sk] = st
    end
    local meta = GAME_SHOW_META[act] or GAME_SHOW_META.gold

    if act == "gold" then renderGoldScene(nvg, x, y, w, h, t, s, win, st)
    elseif act == "raid" then renderRaidScene(nvg, x, y, w, h, t, s, win, st)
    elseif act == "boost" then renderBoostScene(nvg, x, y, w, h, t, s, win, st)
    elseif act == "companion" then renderCompanionScene(nvg, x, y, w, h, t, s, win, st)
    elseif act == "private" then renderPrivateScene(nvg, x, y, w, h, t, s, win, st)
    elseif act == "account" then renderAccountScene(nvg, x, y, w, h, t, s, win, st)
    else renderArcadeAutoScene(nvg, x, y, w, h, t, s, win, st)
    end

    -- 飘字伤害/打赏数字
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    for _, f in ipairs(st.dmgFloats) do
        local a = max(0, min(1, 1.0 - (f.age / f.life)))
        nvgFontSize(nvg, 11.5)
        nvgFillColor(nvg, nvgRGBA(f.col[1], f.col[2], f.col[3], floor(245 * a)))
        nvgText(nvg, x + w * f.xNorm, y + h * f.yNorm, f.text, nil)
    end

    -- 左上角极简「自动运行」状态角标（非按钮，替代原「点屏斩杀」弹窗触发器）
    local px, py, pw, ph = x + 8, y + 7, 102, 18
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, px, py, pw, ph, 5.5)
    nvgFillColor(nvg, nvgRGBA(10, 18, 34, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 0.9)
    nvgStrokeColor(nvg, nvgRGBA(108, 232, 168, 175))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, px + 9, py + ph * 0.5, 2.8)
    nvgFillColor(nvg, nvgRGBA(92, 248, 146, floor(180 + 70 * abs(sin(t * 4.5)))))
    nvgFill(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.2)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(228, 246, 255, 245))
    nvgText(nvg, px + 16, py + ph * 0.5, string.format(meta.statusFmt, st.waveNum or 1), nil)

    -- 右上角已爆战利品计数（自动累积，无需手动点收）
    local lootCnt = (win and win.autoLootCount) or 0
    local cx, cy, cw, ch = x + w - 78, y + 7, 70, 18
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx, cy, cw, ch, 5.5)
    nvgFillColor(nvg, nvgRGBA(10, 18, 34, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 0.9)
    nvgStrokeColor(nvg, lootCnt > 0 and nvgRGBA(255, 206, 78, 210) or nvgRGBA(255, 255, 255, 78))
    nvgStroke(nvg)
    nvgFontSize(nvg, 9.2)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, lootCnt > 0 and nvgRGBA(255, 224, 108, 250) or nvgRGBA(205, 216, 232, 225))
    nvgText(nvg, cx + cw * 0.5, cy + ch * 0.5, string.format("已爆 %d 件", lootCnt), nil)
end

return PcAutoLootShow
