-- ============================================================================
-- RaidScavenge: 《八宝粥行动》三角洲·烽火地带搜打撤（精修长循环版）
--   * 写实军事掩体底图 + HD 写实容器与 18 种战术战利品图集（零几何占位）
--   * 4 列滚轮破译 -> 放大镜逐件扫描 -> 2x2 钛金安全箱保底 -> 巡逻兵压枪拦截 -> 呼叫撤离落袋
--   * 彻底修复旧版底排提示条遮挡 97/97 耐久字的重合 Bug
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local ManualUiChrome = require("ui/ManualUiChrome")
local Audio = require("core/AudioService")

local RaidScavenge = {}

local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi
local TAU = pi * 2

local BG_TEX = "Textures/ui_hd/pc/scene_raid.png"
local CONT_SHEET = "Textures/ui_hd/pc/manual/raid_containers_sheet.png"
local LOOT_SHEET1 = "Textures/ui_hd/pc/manual/raid_loot_sheet1.png"
local LOOT_SHEET2 = "Textures/ui_hd/pc/manual/raid_loot_sheet2.png"
local ENEMY_TEX = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png"
local VFX_BURST = "Textures/ui_hd/pc/vfx/vfx_burst.png"

local GRID_COLS, GRID_ROWS = 4, 3
local REEL_COUNT, REEL_ROWS = 4, 3
local CHARSET = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }
local REEL_SEQ_LEN = 6
local MAX_SPOTS_PER_RUN = 4
local SPOT_EN_COST = 3

local TIER_COL = {
    gray   = { 176, 188, 206 },
    blue   = {  96, 190, 255 },
    purple = { 210, 130, 255 },
    gold   = { 255, 206,  84 },
    red    = { 255,  86,  96 },
}
RaidScavenge.TIER_COL = TIER_COL

local TIER_RANK = { gray = 1, blue = 2, purple = 3, gold = 4, red = 5 }
local TIER_DELTA_BG = {
    gray   = { 110, 123, 139 },
    blue   = {  47, 124, 246 },
    purple = { 148,  78, 245 },
    gold   = { 232, 156,  28 },
    red    = { 220,  62,  60 },
}
local TIER_VAL_RANGE = {
    gray   = { 8, 18 },    -- ¥0.8万 ~ ¥1.8万 -> 展示为 ¥1.2万 等
    blue   = { 24, 52 },
    purple = { 85, 165 },
    gold   = { 280, 560 },
    red    = { 1280, 2680 },
}
local PATROL_COVERS = {
    { name = "左箱",   rx = 0.18, ry = 0.59 },
    { name = "中门",   rx = 0.50, ry = 0.47 },
    { name = "右袋",   rx = 0.82, ry = 0.58 },
    { name = "左高台", rx = 0.29, ry = 0.37 },
    { name = "右高台", rx = 0.71, ry = 0.38 },
}
local SCAN_DUR = { gray = 0.52, blue = 0.68, purple = 0.90, gold = 1.18, red = 1.55 }
local SEEK_DUR = 1.95

local SECONDARY_W = { { "gray", 48 }, { "blue", 30 }, { "purple", 15 }, { "gold", 5 }, { "red", 2 } }

-- 18 种战利品映射到 2 张 3x3 图集
local ART_MAP = {
    rifle       = { sheet = LOOT_SHEET1, idx = 1, name = "突击步枪" },
    helmet      = { sheet = LOOT_SHEET1, idx = 2, name = "战术头盔" },
    vest        = { sheet = LOOT_SHEET1, idx = 3, name = "防弹背心" },
    medkit      = { sheet = LOOT_SHEET1, idx = 4, name = "战地急救包" },
    ammo        = { sheet = LOOT_SHEET1, idx = 5, name = "穿甲弹箱" },
    gold        = { sheet = LOOT_SHEET1, idx = 6, name = "纯金金条" },
    keycard     = { sheet = LOOT_SHEET1, idx = 7, name = "航天门禁卡" },
    doc         = { sheet = LOOT_SHEET1, idx = 8, name = "绝密军情" },
    cash        = { sheet = LOOT_SHEET1, idx = 9, name = "美钞现金捆" },
    diamond     = { sheet = LOOT_SHEET2, idx = 1, name = "非洲之心" },
    watch       = { sheet = LOOT_SHEET2, idx = 2, name = "机械金表" },
    radio       = { sheet = LOOT_SHEET2, idx = 3, name = "加密电台" },
    laptop      = { sheet = LOOT_SHEET2, idx = 4, name = "加密笔记本" },
    gpu         = { sheet = LOOT_SHEET2, idx = 5, name = "旗舰显卡" },
    ssd         = { sheet = LOOT_SHEET2, idx = 6, name = "军用固态盘" },
    stim        = { sheet = LOOT_SHEET2, idx = 7, name = "肾上腺素" },
    ocean_tear  = { sheet = LOOT_SHEET2, idx = 8, name = "海洋之泪" },
    mandel_core = { sheet = LOOT_SHEET2, idx = 9, name = "曼德尔超算" },
}

RaidScavenge.SPOTS = {
    {
        key = "safe", name = "核心保险箱", sub = "高爆大红 · 需破译", tierBonus = 2, crack = true,
        contIdx = 1, threatAdd = 32, color = { 255, 196, 84 },
        items = {
            { art = "doc",         gw = 2, gh = 1, col = 1, row = 1 },
            { art = "keycard",     gw = 1, gh = 1, col = 3, row = 1 },
            { art = "watch",       gw = 1, gh = 1, col = 4, row = 1 },
            { art = "gold",        gw = 1, gh = 1, col = 1, row = 2 },
            { art = "cash",        gw = 1, gh = 1, col = 2, row = 2 },
            { art = "mandel_core", gw = 1, gh = 1, col = 3, row = 2 },
            { art = "medkit",      gw = 1, gh = 1, col = 4, row = 2 },
            { art = "diamond",     gw = 2, gh = 1, col = 1, row = 3 },
        },
    },
    {
        key = "ammo", name = "军需弹药箱", sub = "枪械装备补给", tierBonus = 0, crack = false,
        contIdx = 2, threatAdd = 22, color = { 150, 205, 136 },
        items = {
            { art = "rifle",  gw = 2, gh = 1, col = 1, row = 1 },
            { art = "ammo",   gw = 2, gh = 1, col = 3, row = 1 },
            { art = "helmet", gw = 1, gh = 1, col = 1, row = 2 },
            { art = "vest",   gw = 1, gh = 1, col = 2, row = 2 },
            { art = "medkit", gw = 1, gh = 1, col = 3, row = 2 },
            { art = "stim",   gw = 1, gh = 1, col = 4, row = 2 },
            { art = "radio",  gw = 1, gh = 1, col = 1, row = 3 },
            { art = "gpu",    gw = 2, gh = 1, col = 2, row = 3 },
        },
    },
    {
        key = "downed", name = "特战包搜刮", sub = "摸对手一身装备", tierBonus = 1, crack = false,
        contIdx = 3, threatAdd = 26, color = { 235, 118, 118 },
        items = {
            { art = "rifle",  gw = 2, gh = 1, col = 1, row = 1 },
            { art = "helmet", gw = 1, gh = 1, col = 3, row = 1 },
            { art = "vest",   gw = 1, gh = 1, col = 4, row = 1 },
            { art = "radio",  gw = 1, gh = 1, col = 1, row = 2 },
            { art = "medkit", gw = 1, gh = 1, col = 2, row = 2 },
            { art = "cash",   gw = 1, gh = 1, col = 3, row = 2 },
            { art = "watch",  gw = 1, gh = 1, col = 4, row = 2 },
            { art = "gold",   gw = 2, gh = 1, col = 3, row = 3 },
        },
    },
    {
        key = "medic", name = "医疗急救箱", sub = "搜索针剂与物资", tierBonus = 0, crack = false,
        contIdx = 4, threatAdd = 20, color = { 120, 226, 210 },
        items = {
            { art = "medkit",     gw = 1, gh = 1, col = 1, row = 1 },
            { art = "stim",       gw = 1, gh = 1, col = 2, row = 1 },
            { art = "stim",       gw = 1, gh = 1, col = 3, row = 1 },
            { art = "radio",      gw = 1, gh = 1, col = 4, row = 1 },
            { art = "doc",        gw = 2, gh = 1, col = 1, row = 2 },
            { art = "cash",       gw = 1, gh = 1, col = 3, row = 2 },
            { art = "ocean_tear", gw = 1, gh = 1, col = 4, row = 2 },
            { art = "gold",       gw = 1, gh = 1, col = 1, row = 3 },
        },
    },
    {
        key = "cargo", name = "机密航空箱", sub = "重型高价值 · 需破译", tierBonus = 2, crack = true,
        contIdx = 5, threatAdd = 34, color = { 150, 178, 240 },
        items = {
            { art = "laptop",     gw = 2, gh = 2, col = 1, row = 1 },
            { art = "gpu",        gw = 2, gh = 1, col = 3, row = 1 },
            { art = "ssd",        gw = 1, gh = 1, col = 3, row = 2 },
            { art = "radio",      gw = 1, gh = 1, col = 4, row = 2 },
            { art = "ammo",       gw = 2, gh = 1, col = 1, row = 3 },
            { art = "ocean_tear", gw = 1, gh = 1, col = 3, row = 3 },
            { art = "diamond",    gw = 1, gh = 1, col = 4, row = 3 },
        },
    },
    {
        key = "laptop", name = "野战电脑箱", sub = "破译曼德尔数据", tierBonus = 1, crack = false,
        contIdx = 6, threatAdd = 24, color = { 188, 210, 232 },
        items = {
            { art = "laptop",      gw = 2, gh = 2, col = 1, row = 1 },
            { art = "ssd",         gw = 1, gh = 1, col = 3, row = 1 },
            { art = "gpu",         gw = 2, gh = 1, col = 3, row = 2 },
            { art = "doc",         gw = 2, gh = 1, col = 1, row = 3 },
            { art = "cash",        gw = 1, gh = 1, col = 3, row = 3 },
            { art = "mandel_core", gw = 1, gh = 1, col = 4, row = 3 },
        },
    },
}

local S = {
    spot = nil,
    spotIdx = 0,
    spotsCleared = 0,
    runIdx = 1,
    hp = 100,
    maxHp = 100,
    threat = 15,
    safeBox = {},          -- 最多 4 格受保护珍宝
    bagCount = 0,
    phase = "idle",        -- synced with spot.phase or run-level patrol/extract/extracted/failed
    patrol = nil,          -- { goalKills, kills, spawnT, wantExtract, slots, vfxList, missPops, hintT }
    extract = nil,         -- { timer, dur, wantContinue, resultText, settled }
    findBanner = nil,      -- { text, col, t }
    sparks = {},
    floatPool = NumberFont.CreateFloatPool(24),
    view = { x = 0, y = 0, w = 320, h = 296 },
    onSettle = nil,
    onRefresh = nil,
    rng = nil,
    canAfford = nil,
}

local function nextInt(lo, hi)
    local rng = S.rng
    if rng and rng.Int then return rng:Int(lo, hi) end
    return math.random(lo, hi)
end

local function nextFloat(lo, hi)
    local rng = S.rng
    if rng and rng.Next then return lo + rng:Next() * (hi - lo) end
    return lo + math.random() * (hi - lo)
end

local function pickSecondaryTier()
    local total = 0
    for _, e in ipairs(SECONDARY_W) do total = total + e[2] end
    local roll = nextFloat(0, total)
    for _, e in ipairs(SECONDARY_W) do
        roll = roll - e[2]
        if roll <= 0 then return e[1] end
    end
    return "gray"
end

local function setFont(nvg, size, col, a)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, size)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], a == nil and 255 or a))
end

local function formatHaulVal(tier)
    local r = TIER_VAL_RANGE[tier] or TIER_VAL_RANGE.gray
    local raw = nextInt(r[1], r[2])
    if raw >= 100 then
        return string.format("¥%d万", floor(raw / 10 + 0.5))
    end
    return string.format("¥%.1f万", raw / 10)
end

local function buildItems(def)
    local list = {}
    for i, tpl in ipairs(def.items) do
        local meta = ART_MAP[tpl.art] or ART_MAP.gold
        list[i] = {
            art = tpl.art, gw = tpl.gw, gh = tpl.gh, col = tpl.col, row = tpl.row,
            tier = "gray", name = meta.name, valText = formatHaulVal("gray"),
            dur = nextInt(48, 99), revealed = false, revealT = 0, secured = false,
        }
    end
    return list
end

local function buildReels()
    local reels = {}
    for i = 1, REEL_COUNT do
        local target = CHARSET[nextInt(1, #CHARSET)]
        local pool = {}
        for _, c in ipairs(CHARSET) do
            if c ~= target then pool[#pool + 1] = c end
        end
        local targetIdx = nextInt(2, REEL_SEQ_LEN - 1)
        local seq = {}
        for k = 1, REEL_SEQ_LEN do
            if k == targetIdx then
                seq[k] = target
            else
                local pi = nextInt(1, #pool)
                seq[k] = table.remove(pool, pi)
            end
        end
        reels[i] = {
            seq = seq,
            pos = nextFloat(0, REEL_SEQ_LEN),
            speed = 2.05 + (i % 3) * 0.34,
            targetIdx = targetIdx,
            locked = false,
            lockOk = false,
            flash = 0,
        }
    end
    return reels
end

local function newSpotState(idx)
    local def = RaidScavenge.SPOTS[((idx - 1) % #RaidScavenge.SPOTS) + 1]
    return {
        idx = idx,
        def = def,
        phase = "idle",
        items = buildItems(def),
        scanIdx = 1,
        scanT = 0,
        scanDur = SCAN_DUR.gray,
        seekT = 0,
        seekDur = SEEK_DUR,
        mainTier = "gray",
        reels = {},
        judgeT = 0,
        crackState = "roll",
        magX = 0,
        magY = 0,
        magInit = false,
        magFade = 1,
        magRot = 0,
        openT = 0,
        shakeT = 0,
        flashT = 0,
        flashCol = { 255, 255, 255 },
    }
end

local function spawnSparks(cx, cy, tier)
    local col = TIER_COL[tier] or TIER_COL.gray
    local cnt = (tier == "red" and 16) or (tier == "gold" and 12) or (tier == "purple" and 9) or 6
    for i = 1, cnt do
        local a = (i / cnt) * TAU + nextFloat(-0.3, 0.3)
        local sp = nextFloat(38, 120)
        S.sparks[#S.sparks + 1] = {
            x = cx, y = cy,
            vx = cos(a) * sp, vy = sin(a) * sp - 26,
            t = 0, life = nextFloat(0.35, 0.7),
            col = col, r = nextFloat(1.3, 2.7),
        }
    end
end

function RaidScavenge._refresh()
    if S.onRefresh then S.onRefresh() end
end

function RaidScavenge.Reset()
    S.spotIdx = 0
    S.spotsCleared = 0
    S.runIdx = 1
    S.hp = 100
    S.maxHp = 100
    S.threat = 15
    S.safeBox = {}
    S.bagCount = 0
    S.patrol = nil
    S.extract = nil
    S.findBanner = nil
    S.sparks = {}
    S.floatPool = NumberFont.CreateFloatPool(24)
    RaidScavenge.NextSpot()
end

function RaidScavenge.NextSpot()
    S.spotIdx = S.spotIdx + 1
    S.spot = newSpotState(S.spotIdx)
    S.phase = "idle"
end

function RaidScavenge.GetState()
    return S
end

function RaidScavenge.SetCallbacks(onSettle, onRefresh, rng, canAfford)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAfford = canAfford
end

--- 退出保护：中途切自动或返回桌面时结算安全箱未领取的保底奖励
function RaidScavenge.OnExit()
    if S.extract and S.extract.settled then return end
    if #S.safeBox > 0 and S.onSettle then
        local bestTier = 0
        for _, sb in ipairs(S.safeBox) do
            bestTier = max(bestTier, (TIER_RANK[sb.tier] or 1) - 1)
        end
        S.onSettle({ chargeEn = 0, tierBonus = bestTier, yieldMul = 0.25 * #S.safeBox })
        S.safeBox = {}
    end
end

--- 统一底栏文案反馈给 PcMiniPlayStage
function RaidScavenge.GetHudStatus()
    local st = S.spot
    local ph = (st and st.phase) or S.phase
    local statusText = string.format("搜点%d/%d·威胁%d%%", min(MAX_SPOTS_PER_RUN, max(1, S.spotIdx)), MAX_SPOTS_PER_RUN, floor(S.threat))
    if ph == "idle" then
        return statusText, "搜刮这里", "gold"
    elseif ph == "crack" then
        if st and st.crackState == "ok" then
            return "保险柜解锁", "破解成功", "green"
        elseif st and st.crackState == "fail" then
            return "密码校验错", "重试中…", "danger"
        end
        return "绿字停中线点锁", "锁定该列", "cyan"
    elseif ph == "seek" or ph == "scan" then
        return statusText, "检索中…", "cyan"
    elseif ph == "reveal" then
        if S.spotsCleared >= MAX_SPOTS_PER_RUN then
            return "已搜满4点", "呼叫撤离", "green"
        end
        return string.format("安全箱 %d/4", #S.safeBox), "继续深入", "gold"
    elseif ph == "patrol" then
        local pt = S.patrol
        local kills = pt and (pt.kills or 0) or 0
        local goal = pt and (pt.goalKills or 5) or 5
        return string.format("狙杀敌兵 %d/%d", kills, goal), "点画面敌兵", "danger"
    elseif ph == "extract" then
        return "直升机进近中", "掩护撤离", "green"
    elseif ph == "extracted" or ph == "failed" then
        return ph == "extracted" and "撤离大胜" or "安全箱保底", "再开一局", "gold"
    end
    return statusText, "搜刮这里", "gold"
end

-- ---------------------------------------------------------------------------
-- 几何布局（严格消除重合，右栏托管安全箱与双动作键）
-- ---------------------------------------------------------------------------
function RaidScavenge.HeaderHeight()
    return 24
end

function RaidScavenge.GridGeom(x, y, w, h)
    local topY = y + 46
    local bodyH = h - 48
    local pad = 5
    local rightW = max(92, floor(w * 0.30))
    local leftW = w - rightW - pad * 2
    local gap = 2
    local cell = min((leftW - gap * (GRID_COLS - 1)) / GRID_COLS, (bodyH - pad - gap * (GRID_ROWS - 1)) / GRID_ROWS)
    cell = max(22, floor(cell))
    local gw = cell * GRID_COLS + gap * (GRID_COLS - 1)
    local gh = cell * GRID_ROWS + gap * (GRID_ROWS - 1)
    local gx = x + pad + (leftW - gw) * 0.5
    local gy = topY + (bodyH - gh) * 0.5
    return cell, gx, gy, gw, gh, gap
end

function RaidScavenge.SafePanelRect(x, y, w, h)
    local rightW = max(92, floor(w * 0.30))
    local px = x + w - rightW - 4
    local py = y + 28
    local pw = rightW
    local ph = h - 34
    return px, py, pw, ph
end

function RaidScavenge.RevealButtonRects(x, y, w, h)
    local px, py, pw, ph = RaidScavenge.SafePanelRect(x, y, w, h)
    local btnH = 26
    local gap = 6
    local b2y = py + ph - btnH - 2
    local b1y = b2y - btnH - gap
    return {
        nextBtn    = { x = px + 4, y = b1y, w = pw - 8, h = btnH },
        extractBtn = { x = px + 4, y = b2y, w = pw - 8, h = btnH },
    }
end

function RaidScavenge.ItemRect(st, it, x, y, w, h)
    local cell, gx, gy, _, _, gap = RaidScavenge.GridGeom(x, y, w, h)
    return gx + (it.col - 1) * (cell + gap), gy + (it.row - 1) * (cell + gap),
        it.gw * cell + gap * (it.gw - 1), it.gh * cell + gap * (it.gh - 1)
end

function RaidScavenge.ItemCenter(st, it, x, y, w, h)
    local sx, sy, sw, sh = RaidScavenge.ItemRect(st, it, x, y, w, h)
    return sx + sw * 0.5, sy + sh * 0.5
end

function RaidScavenge.ReelRect(x, y, w, h)
    local rw = min(w * 0.62, 232)
    local rh = min(h * 0.58, 166)
    return x + w * 0.04, y + 32 + (h - 38 - rh) * 0.5, rw, rh
end

local function putInSafeBox(it)
    if not it or not it.revealed or it.secured then return false end
    if #S.safeBox >= 4 then
        -- 若安全箱已满，替出最低阶物品
        local minIdx, minR = nil, TIER_RANK[it.tier] or 1
        for k, sb in ipairs(S.safeBox) do
            local r = TIER_RANK[sb.tier] or 1
            if r < minR then minR = r; minIdx = k end
        end
        if not minIdx then
            Audio.Play("wb_alert")
            return false
        end
        S.safeBox[minIdx] = { art = it.art, tier = it.tier, name = it.name }
    else
        S.safeBox[#S.safeBox + 1] = { art = it.art, tier = it.tier, name = it.name }
    end
    it.secured = true
    Audio.Play("sfx_lock_latch")
    RaidScavenge._refresh()
    return true
end

-- ---------------------------------------------------------------------------
-- 状态机流转：搜点 -> 扫描 -> 安全箱 -> 巡逻兵 -> 撤离
-- ---------------------------------------------------------------------------
function RaidScavenge.BeginScan(st)
    local spotTierBonus = (st.def.tierBonus or 0) + max(0, S.spotsCleared)
    local yieldMul = 1.0 + S.spotsCleared * 0.30
    local tier = S.onSettle and S.onSettle({
        chargeEn = SPOT_EN_COST,
        tierBonus = spotTierBonus,
        yieldMul = yieldMul,
        fxX = 0.5,
        fxY = 0.48,
    }) or nil
    if not tier then
        st.phase = "idle"
        st.openT = 0
        RaidScavenge._refresh()
        return false
    end
    st.mainTier = tier
    for i, it in ipairs(st.items) do
        local tVal = (i == #st.items) and tier or pickSecondaryTier()
        it.tier = tVal
        it.valText = formatHaulVal(tVal)
        it.revealed = false
        it.revealT = 0
        it.secured = false
    end
    st.phase = "seek"
    S.phase = "seek"
    st.seekT = 0
    st.seekDur = SEEK_DUR
    st.scanIdx = 1
    st.scanT = 0
    st.scanDur = SCAN_DUR[st.items[1].tier] or SCAN_DUR.gray
    st.magInit = false
    st.magFade = 1
    st.openT = 0.001
    S.threat = min(100, S.threat + (st.def.threatAdd or 24))
    Audio.Play("sfx_chest_open")
    RaidScavenge._refresh()
    return true
end

function RaidScavenge.TapScene()
    local st = S.spot
    if not st or st.phase ~= "idle" then return false end
    if S.canAfford and not S.canAfford(SPOT_EN_COST, true) then
        Audio.Play("wb_alert")
        if S.spotsCleared > 0 then
            RaidScavenge.StartExtract()
        end
        RaidScavenge._refresh()
        return false
    end
    if st.def.crack then
        st.phase = "crack"
        S.phase = "crack"
        st.crackState = "roll"
        st.reels = buildReels()
        st.judgeT = 0
        Audio.Play("sfx_lock_latch", 0.75)
    else
        RaidScavenge.BeginScan(st)
    end
    RaidScavenge._refresh()
    return true
end

function RaidScavenge.LockReel(idx)
    local st = S.spot
    if not st or st.phase ~= "crack" or st.crackState ~= "roll" then return false end
    local reel = st.reels[idx]
    if not reel or reel.locked then return false end
    local base = floor(reel.pos)
    local frac = reel.pos - base
    local nearest = (base + (frac >= 0.5 and 1 or 0)) % REEL_SEQ_LEN + 1
    reel.locked = true
    reel.lockOk = (nearest == reel.targetIdx)
    reel.flash = 1
    reel.pos = nearest - 1

    if not reel.lockOk then
        -- 输错 1 位立刻触发密码错重置，无需强行点完后 3 位
        st.crackState = "fail"
        st.judgeT = 0
        st.flashT = 0.42
        st.flashCol = { 246, 86, 92 }
        st.shakeT = 0.28
        Audio.Play("wb_alert")
        RaidScavenge._refresh()
        return false
    end

    local lockedCount = 0
    local all = true
    for _, r in ipairs(st.reels) do
        if r.locked then lockedCount = lockedCount + 1 else all = false end
    end
    Audio.Play("sfx_lock_latch", 0.85, 1.0 + lockedCount * 0.08)
    if all then
        st.crackState = "ok"
        st.judgeT = 0
        st.flashT = 0.40
        st.flashCol = { 110, 240, 170 }
        Audio.Play("sfx_chest_open")
    end
    RaidScavenge._refresh()
    return true
end

function RaidScavenge.LockNextReel()
    local st = S.spot
    if not st or st.phase ~= "crack" then return false end
    for i, r in ipairs(st.reels) do
        if not r.locked then return RaidScavenge.LockReel(i) end
    end
    return false
end

local function popPatrolEnemy(pt)
    if not pt or not pt.slots then return false end
    local free = {}
    for i, sl in ipairs(pt.slots) do
        if not sl.active then free[#free + 1] = i end
    end
    if #free == 0 then return false end
    local pick = free[nextInt(1, #free)]
    local sl = pt.slots[pick]
    sl.active = true
    sl.popT = 0
    sl.dur = 2.2
    sl.hitT = 0
    return true
end

local function startPatrol(wantExtractAfter)
    local st = S.spot
    if not st then return end
    st.phase = "patrol"
    S.phase = "patrol"
    local slots = {}
    for i, cv in ipairs(PATROL_COVERS) do
        slots[i] = { name = cv.name, rx = cv.rx, ry = cv.ry, active = false, popT = 0, dur = 2.2, hitT = 0 }
    end
    S.patrol = {
        goalKills = 5,
        kills = 0,
        spawnT = 0.25,
        wantExtract = wantExtractAfter == true,
        slots = slots,
        vfxList = {},
        missPops = {},
        hintT = 0,
    }
    popPatrolEnemy(S.patrol)
    Audio.Play("wb_alert")
    RaidScavenge._refresh()
end

function RaidScavenge.ShootPatrol(slotIdx)
    local st = S.spot
    local pt = S.patrol
    if not st or st.phase ~= "patrol" or not pt or not pt.slots then return false end
    local sl = slotIdx and pt.slots[slotIdx] or nil
    if not slotIdx then
        for _, cand in ipairs(pt.slots) do
            if cand.active then sl = cand; break end
        end
    end
    if not sl or not sl.active then return false end
    sl.active = false
    sl.hitT = 0.38
    pt.kills = (pt.kills or 0) + 1
    local view = S.view
    local ex = view.x + view.w * sl.rx
    local ey = view.y + view.h * sl.ry - 10
    pt.vfxList[#pt.vfxList + 1] = { x = ex, y = ey, t = 0, dur = 0.48 }
    S.floatPool:Spawn("crit", -nextInt(320, 520), ex, ey - 14)
    st.shakeT = 0.16
    Audio.Play("sfx_gun_shot")

    if pt.kills >= pt.goalKills then
        S.threat = max(12, S.threat - 28)
        st.flashT = 0.45
        st.flashCol = { 100, 238, 175 }
        local bName = "战利品"
        local bTier = "blue"
        if S.onSettle then
            local tOut, dropOut = S.onSettle({
                chargeEn = 0,
                tierBonus = 2,
                yieldMul = 0.85,
                minTier = "blue",
                fxX = sl.rx or 0.5,
                fxY = sl.ry or 0.48,
            })
            if tOut then bTier = tOut end
            if dropOut and dropOut.name then bName = dropOut.name end
        end
        S.findBanner = {
            text = "★ 全歼巡逻队! 缴获 " .. bName .. "!",
            col = TIER_COL[bTier] or TIER_COL.gold,
            t = 2.4,
        }
        S.patrol = nil
        if pt.wantExtract then
            RaidScavenge.StartExtract()
        else
            RaidScavenge.NextSpot()
        end
    else
        popPatrolEnemy(pt)
    end
    RaidScavenge._refresh()
    return true
end

function RaidScavenge.StartExtract()
    local st = S.spot
    if not st then return false end
    st.phase = "extract"
    S.phase = "extract"
    S.extract = { timer = 0, dur = 4.2, settled = false }
    Audio.Play("sfx_gun_reload")
    RaidScavenge._refresh()
    return true
end

local function finishExtractSuccess()
    local st = S.spot
    if not st or not S.extract or S.extract.settled then return end
    S.extract.settled = true
    st.phase = "extracted"
    S.phase = "extracted"
    st.flashT = 0.55
    st.flashCol = { 110, 245, 165 }
    local bonusMul = 0.35 + (#S.safeBox * 0.22) + (S.spotsCleared * 0.18)
    if S.onSettle then
        S.onSettle({
            chargeEn = 0,
            tierBonus = min(3, S.spotsCleared),
            yieldMul = bonusMul,
            fxX = 0.5,
            fxY = 0.42,
            isRoundEnd = true,
        })
    end
    S.safeBox = {}
    Audio.Play("sfx_victory")
    RaidScavenge._refresh()
end

--- 继续深入下一个搜刮点
function RaidScavenge.AdvanceNextSpot()
    local st = S.spot
    if not st or st.phase ~= "reveal" then return false end
    -- 自动顺手装入本箱最高阶且尚未进安全箱的一件货
    local best = nil
    for _, it in ipairs(st.items) do
        if it.revealed and not it.secured then
            if not best or (TIER_RANK[it.tier] or 1) > (TIER_RANK[best.tier] or 1) then
                best = it
            end
        end
    end
    if best and #S.safeBox < 4 and (TIER_RANK[best.tier] or 1) >= 3 then
        putInSafeBox(best)
    end

    if S.spotsCleared >= MAX_SPOTS_PER_RUN or (S.canAfford and not S.canAfford(SPOT_EN_COST, true)) then
        if S.threat >= 68 then
            startPatrol(true)
        else
            RaidScavenge.StartExtract()
        end
        return true
    end
    if S.threat >= 55 then
        startPatrol(false)
    else
        RaidScavenge.NextSpot()
        RaidScavenge._refresh()
    end
    return true
end

--- 收下/行动
function RaidScavenge.Collect()
    return RaidScavenge.AdvanceNextSpot()
end

function RaidScavenge.StartNewRun()
    if S.canAfford and not S.canAfford(SPOT_EN_COST, true) then
        Audio.Play("wb_alert")
        RaidScavenge._refresh()
        return false
    end
    local prevRun = S.runIdx or 1
    RaidScavenge.Reset()
    S.runIdx = prevRun + 1
    RaidScavenge._refresh()
    return true
end

function RaidScavenge.TapCanvas(wx, wy, x, y, w, h)
    local st = S.spot
    if not st then return false end
    if st.phase == "crack" then
        local rx, ry, rw, rh = RaidScavenge.ReelRect(x, y, w, h)
        if wx >= rx and wx <= rx + rw and wy >= ry and wy <= ry + rh then
            local i = floor((wx - rx) / rw * REEL_COUNT) + 1
            return RaidScavenge.LockReel(min(REEL_COUNT, max(1, i)))
        end
        return false
    elseif st.phase == "idle" then
        -- 若已搜过至少1点，允许点右侧撤离快捷钮
        if S.spotsCleared > 0 and wx > x + w * 0.62 and wy > y + h - 62 then
            return RaidScavenge.StartExtract()
        end
        return RaidScavenge.TapScene()
    elseif st.phase == "reveal" or st.phase == "scan" then
        if st.phase == "reveal" then
            local btns = RaidScavenge.RevealButtonRects(x, y, w, h)
            local b1, b2 = btns.nextBtn, btns.extractBtn
            if wx >= b1.x and wx <= b1.x + b1.w and wy >= b1.y and wy <= b1.y + b1.h then
                return RaidScavenge.AdvanceNextSpot()
            end
            if wx >= b2.x and wx <= b2.x + b2.w and wy >= b2.y and wy <= b2.y + b2.h then
                if S.threat >= 70 then
                    startPatrol(true)
                    return true
                end
                return RaidScavenge.StartExtract()
            end
        end
        -- 点已扫出的格子直接放入安全箱
        for _, it in ipairs(st.items) do
            if it.revealed then
                local sx, sy, sw, sh = RaidScavenge.ItemRect(st, it, x, y, w, h)
                if wx >= sx and wx <= sx + sw and wy >= sy and wy <= sy + sh then
                    return putInSafeBox(it)
                end
            end
        end
        return false
    elseif st.phase == "patrol" and S.patrol then
        local pt = S.patrol
        for i, sl in ipairs(pt.slots or {}) do
            if sl.active then
                local rise = min(1, (sl.popT or 0) / 0.18)
                local ex, ey = x + w * sl.rx, y + h * sl.ry - rise * 12
                if abs(wx - ex) <= 38 and abs(wy - ey) <= 46 then
                    return RaidScavenge.ShootPatrol(i)
                end
            end
        end
        pt.missPops[#pt.missPops + 1] = { x = wx, y = wy, t = 0, dur = 0.45 }
        Audio.Play("sfx_gun_reload", 0.72)
        return false
    elseif st.phase == "extracted" or st.phase == "failed" then
        return RaidScavenge.StartNewRun()
    end
    return false
end

function RaidScavenge.PrimaryAction()
    local st = S.spot
    if not st then return false end
    if st.phase == "idle" then
        return RaidScavenge.TapScene()
    elseif st.phase == "crack" then
        return RaidScavenge.LockNextReel()
    elseif st.phase == "reveal" then
        if S.spotsCleared >= MAX_SPOTS_PER_RUN or (S.canAfford and not S.canAfford(SPOT_EN_COST, true)) then
            if S.threat >= 70 then
                startPatrol(true)
                return true
            end
            return RaidScavenge.StartExtract()
        end
        return RaidScavenge.AdvanceNextSpot()
    elseif st.phase == "patrol" and S.patrol then
        S.patrol.hintT = 0.8
        Audio.Play("wb_click")
        return false
    elseif st.phase == "extracted" or st.phase == "failed" then
        return RaidScavenge.StartNewRun()
    end
    return false
end

function RaidScavenge.Tick(dt)
    local st = S.spot
    if not st then return end
    local step = min(0.05, max(0, dt or 0))
    st.magRot = (st.magRot or 0) + step * 3.8
    if st.shakeT > 0 then st.shakeT = max(0, st.shakeT - step) end
    if st.flashT > 0 then st.flashT = max(0, st.flashT - step) end
    if st.openT > 0 then st.openT = min(1, st.openT + step * 3.6) end
    if S.findBanner then
        S.findBanner.t = S.findBanner.t - step
        if S.findBanner.t <= 0 then S.findBanner = nil end
    end
    if S.floatPool then S.floatPool:Update(step) end

    for i = #S.sparks, 1, -1 do
        local sp = S.sparks[i]
        sp.t = sp.t + step
        if sp.t >= sp.life then
            table.remove(S.sparks, i)
        else
            sp.x = sp.x + sp.vx * step
            sp.y = sp.y + sp.vy * step
            sp.vy = sp.vy + 150 * step
        end
    end

    if st.phase == "crack" then
        for _, reel in ipairs(st.reels) do
            if reel.flash > 0 then reel.flash = max(0, reel.flash - step * 2.4) end
            if st.crackState == "roll" and not reel.locked then
                reel.pos = (reel.pos + reel.speed * step) % REEL_SEQ_LEN
            end
        end
        if st.crackState == "judge" then
            st.judgeT = st.judgeT + step
            if st.judgeT >= 0.35 then
                local ok = true
                for _, r in ipairs(st.reels) do
                    if not r.lockOk then ok = false; break end
                end
                st.crackState = ok and "ok" or "fail"
                st.judgeT = 0
            end
        elseif st.crackState == "ok" then
            st.judgeT = st.judgeT + step
            if st.judgeT >= 0.42 then
                RaidScavenge.BeginScan(st)
            end
        elseif st.crackState == "fail" then
            st.judgeT = st.judgeT + step
            if st.judgeT >= 0.58 then
                st.reels = buildReels()
                st.crackState = "roll"
                st.judgeT = 0
                RaidScavenge._refresh()
            end
        end
        return
    end

    if st.phase == "seek" then
        st.seekT = st.seekT + step
        if st.seekT >= st.seekDur then
            st.phase = "scan"
            S.phase = "scan"
            st.scanT = 0
            st.magInit = false
            Audio.Play("wb_click")
            RaidScavenge._refresh()
        end
        return
    end

    if st.phase == "patrol" and S.patrol then
        local pt = S.patrol
        if pt.hintT > 0 then pt.hintT = max(0, pt.hintT - step) end
        for i = #pt.vfxList, 1, -1 do
            local vf = pt.vfxList[i]
            vf.t = vf.t + step
            if vf.t >= vf.dur then table.remove(pt.vfxList, i) end
        end
        for i = #pt.missPops, 1, -1 do
            local mp = pt.missPops[i]
            mp.t = mp.t + step
            if mp.t >= mp.dur then table.remove(pt.missPops, i) end
        end

        local activeCnt = 0
        for _, sl in ipairs(pt.slots or {}) do
            if sl.hitT > 0 then sl.hitT = max(0, sl.hitT - step) end
            if sl.active then
                activeCnt = activeCnt + 1
                sl.popT = sl.popT + step
                if sl.popT >= sl.dur then
                    sl.active = false
                    S.hp = max(0, S.hp - 12)
                    st.shakeT = 0.24
                    st.flashT = 0.35
                    st.flashCol = { 255, 76, 86 }
                    Audio.Play("wb_alert")
                    local vx, vy, vw, vh = S.view.x, S.view.y, S.view.w, S.view.h
                    S.floatPool:Spawn("normal", -12, vx + vw * sl.rx, vy + vh * sl.ry - 24)
                    if S.hp <= 0 then
                        S.patrol = nil
                        st.phase = "failed"
                        S.phase = "failed"
                        S.extract = { timer = 0, dur = 1, settled = true }
                        if #S.safeBox > 0 and S.onSettle then
                            S.onSettle({ chargeEn = 0, tierBonus = 1, yieldMul = 0.25 * #S.safeBox, fxX = 0.5, fxY = 0.5, isRoundEnd = true })
                            S.safeBox = {}
                        end
                        RaidScavenge._refresh()
                        return
                    end
                end
            end
        end

        pt.spawnT = (pt.spawnT or 0) - step
        if activeCnt == 0 or (activeCnt < 2 and pt.spawnT <= 0) then
            if popPatrolEnemy(pt) then
                pt.spawnT = 0.88
            end
        end
        return
    end

    if st.phase == "extract" and S.extract then
        S.extract.timer = S.extract.timer + step
        if S.extract.timer >= S.extract.dur then
            finishExtractSuccess()
        end
        return
    end

    if st.phase ~= "scan" and st.phase ~= "reveal" then return end

    for _, it in ipairs(st.items) do
        if it.revealed and it.revealT < 1 then
            it.revealT = min(1, it.revealT + step * 4.6)
        end
    end

    if st.phase == "scan" then
        local it = st.items[st.scanIdx]
        if it then
            local view = S.view
            local tx, ty = RaidScavenge.ItemCenter(st, it, view.x, view.y, view.w, view.h)
            if not st.magInit then
                st.magX, st.magY, st.magInit = tx, ty, true
            else
                st.magX = st.magX + (tx - st.magX) * min(1, step * 14)
                st.magY = st.magY + (ty - st.magY) * min(1, step * 14)
            end
            st.scanT = st.scanT + step
            if st.scanT >= st.scanDur then
                it.revealed = true
                it.revealT = 0
                S.bagCount = S.bagCount + 1
                local ix, iy, iw, ih = RaidScavenge.ItemRect(st, it, view.x, view.y, view.w, view.h)
                spawnSparks(ix + iw * 0.5, iy + ih * 0.5, it.tier)
                if S.onSettle and (it.tier == "red" or it.tier == "gold" or it.tier == "purple") then
                    local vw, vh = max(1, view.w or 320), max(1, view.h or 264)
                    S.onSettle({
                        chargeEn = 0,
                        forceTier = it.tier,
                        yieldMul = (it.tier == "red" and 0.58) or (it.tier == "gold" and 0.36) or 0.20,
                        fxX = (ix + iw * 0.5 - view.x) / vw,
                        fxY = (iy + ih * 0.5 - view.y) / vh,
                        fxLabel = it.name,
                    })
                end
                if it.tier == "red" or it.tier == "gold" then
                    S.findBanner = {
                        text = (it.tier == "red")
                            and ("★★ 发现大红 · " .. it.name .. "! 快锁入安全箱!")
                            or ("★ 发现金货 · " .. it.name .. "!"),
                        col = TIER_COL[it.tier],
                        t = 2.4,
                    }
                    st.flashT = 0.36
                    st.flashCol = TIER_COL[it.tier]
                end
                Audio.Play((it.tier == "red" or it.tier == "gold") and "sfx_gem_sparkle"
                    or (it.tier == "purple" and "wb_cash" or "wb_click"))
                st.scanIdx = st.scanIdx + 1
                local nextIt = st.items[st.scanIdx]
                if not nextIt then
                    st.phase = "reveal"
                    S.phase = "reveal"
                    S.spotsCleared = S.spotsCleared + 1
                    st.magFade = 1
                    Audio.Play("wb_mythic")
                    RaidScavenge._refresh()
                else
                    st.scanT = 0
                    st.scanDur = SCAN_DUR[nextIt.tier] or SCAN_DUR.gray
                end
            end
        end
    else
        st.magFade = max(0, st.magFade - step * 2.2)
    end
end

-- ---------------------------------------------------------------------------
-- 绘制辅助
-- ---------------------------------------------------------------------------
local function drawTopHudBar(nvg, x, y, w, st, t)
    local hh = RaidScavenge.HeaderHeight()
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, hh)
    nvgFillColor(nvg, nvgRGBA(10, 14, 22, 232))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x, y + hh)
    nvgLineTo(nvg, x + w, y + hh)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(92, 162, 148, 120))
    nvgStroke(nvg)

    setFont(nvg, 10.5, { 120, 238, 178 }, 245)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x + 8, y + hh * 0.5, string.format("搜点 %d/%d · %s", min(MAX_SPOTS_PER_RUN, max(1, S.spotIdx)), MAX_SPOTS_PER_RUN, st.def.name), nil)

    -- 血条
    local hpW = 46
    local hpX = x + w - 122
    local hpY = y + hh * 0.5 - 3
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, hpX, hpY, hpW, 6, 3)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 28))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, hpX, hpY, max(2, hpW * (S.hp / max(1, S.maxHp))), 6, 3)
    nvgFillColor(nvg, nvgRGBA(88, 232, 148, 240))
    nvgFill(nvg)

    -- 威胁雷达角标
    local highThreat = S.threat >= 55
    local pulse = highThreat and (0.65 + 0.35 * sin(t * 7)) or 1
    setFont(nvg, 10, highThreat and { 255, 102, 108 } or { 196, 212, 230 }, floor(245 * pulse))
    nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x + w - 8, y + hh * 0.5, string.format("威胁 %d%%", floor(S.threat)), nil)
end

local function drawHatchSlot(nvg, sx, sy, sw, sh, alpha)
    local a = (alpha or 220) / 255
    nvgBeginPath(nvg)
    nvgRect(nvg, sx, sy, sw, sh)
    nvgFillColor(nvg, nvgRGBA(20, 26, 34, floor(228 * a)))
    nvgFill(nvg)

    nvgSave(nvg)
    nvgIntersectScissor(nvg, sx + 1, sy + 1, max(2, sw - 2), max(2, sh - 2))
    nvgBeginPath(nvg)
    local stepPx = 6
    local span = sw + sh
    for d = -sh, span, stepPx do
        nvgMoveTo(nvg, sx + d, sy + sh)
        nvgLineTo(nvg, sx + d + sh, sy)
    end
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(136, 154, 176, floor(22 * a)))
    nvgStroke(nvg)
    nvgRestore(nvg)

    nvgBeginPath(nvg)
    nvgRect(nvg, sx + 0.5, sy + 0.5, max(1, sw - 1), max(1, sh - 1))
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(72, 86, 102, floor(145 * a)))
    nvgStroke(nvg)
end

local function drawScanningCell(nvg, sx, sy, sw, sh, prog, col, t)
    nvgBeginPath(nvg)
    nvgRect(nvg, sx, sy, sw, sh)
    nvgFillColor(nvg, nvgRGBA(24, 34, 42, 236))
    nvgFill(nvg)

    nvgSave(nvg)
    nvgIntersectScissor(nvg, sx + 1, sy + 1, max(2, sw - 2), max(2, sh - 2))
    local scanY = sy + ((t * 1.45) % 1) * sh
    nvgBeginPath(nvg)
    nvgRect(nvg, sx, scanY - 8, sw, 16)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, scanY - 8, sx, scanY + 8,
        nvgRGBA(110, 238, 198, 0), nvgRGBA(110, 238, 198, 72)))
    nvgFill(nvg)
    nvgRestore(nvg)

    nvgBeginPath(nvg)
    nvgRect(nvg, sx + 0.5, sy + 0.5, max(1, sw - 1), max(1, sh - 1))
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 210))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgRect(nvg, sx + 2, sy + sh - 4, max(2, (sw - 4) * prog), 2.5)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 245))
    nvgFill(nvg)
end

--- 三角洲原版式：放大镜本身保持朝右下斜柄正立，仅围绕中心点做平稳圆周轨道巡检（不自转）
local function drawMagnifier(nvg, cx, cy, r, orbitPhase, alpha)
    local orbitR = max(5.5, min(r * 0.78, 10))
    local ox = cx + cos(orbitPhase) * orbitR
    local oy = cy + sin(orbitPhase) * orbitR

    nvgSave(nvg)
    nvgGlobalAlpha(nvg, alpha)
    nvgTranslate(nvg, ox, oy)

    -- 镜片底部轻微探索光斑
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, r * 1.15)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, 0, 0, 1, r * 1.15,
        nvgRGBA(160, 238, 255, 70), nvgRGBA(0, 0, 0, 0)))
    nvgFill(nvg)

    -- 正立斜柄（右下 45°，永不旋转）
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, r * 0.62, r * 0.62)
    nvgLineTo(nvg, r * 1.28, r * 1.28)
    nvgStrokeWidth(nvg, max(2.8, r * 0.24))
    nvgLineCap(nvg, NVG_ROUND)
    nvgStrokeColor(nvg, nvgRGBA(48, 58, 72, 245))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, r * 0.62, r * 0.62)
    nvgLineTo(nvg, r * 1.24, r * 1.24)
    nvgStrokeWidth(nvg, max(1.6, r * 0.14))
    nvgLineCap(nvg, NVG_ROUND)
    nvgStrokeColor(nvg, nvgRGBA(186, 206, 224, 240))
    nvgStroke(nvg)

    -- 透明玻璃镜片 + 高光弧
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, r * 0.84)
    nvgFillColor(nvg, nvgRGBA(188, 234, 255, 58))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgArc(nvg, 0, 0, r * 0.56, pi * 1.05, pi * 1.55, NVG_CW)
    nvgStrokeWidth(nvg, max(1.2, r * 0.10))
    nvgStrokeColor(nvg, nvgRGBA(245, 252, 255, 195))
    nvgStroke(nvg)

    -- 外层钛金属镜框
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, r * 0.84)
    nvgStrokeWidth(nvg, max(1.8, r * 0.16))
    nvgStrokeColor(nvg, nvgRGBA(218, 232, 246, 248))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

local function drawHdItem(nvg, it, sx, sy, sw, sh, t)
    local dCol = TIER_DELTA_BG[it.tier] or TIER_DELTA_BG.gray
    local col = TIER_COL[it.tier] or TIER_COL.gray
    local a = max(0.05, it.revealT or 1)
    local meta = ART_MAP[it.art] or ART_MAP.gold
    local isHigh = (it.tier == "gold" or it.tier == "red")

    -- 1) 三角洲原版品阶半透明底色洗染
    nvgBeginPath(nvg)
    nvgRect(nvg, sx, sy, sw, sh)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + sh,
        nvgRGBA(dCol[1], dCol[2], dCol[3], floor((isHigh and 142 or 98) * a)),
        nvgRGBA(floor(dCol[1] * 0.45), floor(dCol[2] * 0.45), floor(dCol[3] * 0.45), floor((isHigh and 112 or 76) * a))))
    nvgFill(nvg)

    -- 2) 内部物资立绘（居略偏下，避让左上物资名）
    nvgSave(nvg)
    nvgIntersectScissor(nvg, sx + 2, sy + 2, max(2, sw - 4), max(2, sh - 4))
    local topSpace = (sh >= 36) and 11 or 6
    local pad = 4
    local availW = max(12, sw - pad * 2)
    local availH = max(12, sh - topSpace - 8)
    local iconSz = min(availW, availH)
    SpriteSheet.DrawGridIcon(nvg, meta.sheet, meta.idx, 3, 3,
        sx + (sw - iconSz) * 0.5, sy + topSpace + (availH - iconSz) * 0.5, iconSz, iconSz, { alpha = a })
    nvgRestore(nvg)

    -- 3) 锐利品阶外框（大红/大金带微弱呼吸高光）
    local pulse = isHigh and (0.78 + 0.22 * sin((t or 0) * 6)) or 1.0
    nvgBeginPath(nvg)
    nvgRect(nvg, sx + 0.5, sy + 0.5, max(1, sw - 1), max(1, sh - 1))
    nvgStrokeWidth(nvg, isHigh and 1.4 or 1.0)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(225 * a * pulse)))
    nvgStroke(nvg)

    -- 4) 左上角白色物资名 + 右下角哈夫币估值 / 安全箱角标
    if sw >= 34 and a > 0.55 then
        local maxChars = (sw >= 76) and 6 or (sw >= 52 and 4 or 3)
        setFont(nvg, 8.2, { 244, 248, 255 }, floor(242 * a))
        nvgTextAlign(nvg, NVG_ALIGN_LEFT + (NVG_ALIGN_TOP or 8))
        nvgText(nvg, sx + 3, sy + 2, UITheme.Utf8Trunc(it.name or meta.name, maxChars), nil)

        setFont(nvg, 8.0, isHigh and { 255, 238, 150 } or { 216, 228, 240 }, floor(235 * a))
        nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
        nvgText(nvg, sx + sw - 3, sy + sh - 6, it.secured and "已锁" or (it.valText or ""), nil)
    end
end

local function drawSafePanel(nvg, x, y, w, h, st)
    local px, py, pw, ph = RaidScavenge.SafePanelRect(x, y, w, h)
    ManualUiChrome.DrawNineSlice(nvg, "raid_panel", px, py, pw, ph)

    setFont(nvg, 10, { 255, 214, 112 }, 245)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, px + pw * 0.5, py + 14, string.format("钛金安全箱 %d/4", #S.safeBox), nil)

    local sGap = 4
    local slotSz = min(floor((pw - 18 - sGap) * 0.5), 40)
    local gridW = slotSz * 2 + sGap
    local gx = px + (pw - gridW) * 0.5
    local gy = py + 26
    for i = 1, 4 do
        local c = (i - 1) % 2
        local r = floor((i - 1) / 2)
        local sx = gx + c * (slotSz + sGap)
        local sy = gy + r * (slotSz + sGap)
        local sb = S.safeBox[i]
        if sb then
            local col = TIER_COL[sb.tier] or TIER_COL.gold
            local meta = ART_MAP[sb.art] or ART_MAP.gold
            ManualUiChrome.DrawNineSlice(nvg, "raid_slot_gold", sx, sy, slotSz, slotSz)
            nvgBeginPath(nvg)
            nvgRect(nvg, sx + 3, sy + 3, slotSz - 6, slotSz - 6)
            nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 42))
            nvgFill(nvg)
            SpriteSheet.DrawGridIcon(nvg, meta.sheet, meta.idx, 3, 3, sx + 4, sy + 4, slotSz - 8, slotSz - 8)
        else
            drawHatchSlot(nvg, sx, sy, slotSz, slotSz, 175)
        end
    end

    if st.phase == "reveal" then
        setFont(nvg, 10.5, { 218, 234, 252 }, 245)
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, px + pw * 0.5, gy + slotSz * 2 + sGap + 12, "点左格锁入好货", nil)

        local btns = RaidScavenge.RevealButtonRects(x, y, w, h)
        local function drawMiniBtn(r, text, btnKey, txtC)
            ManualUiChrome.DrawNineSlice(nvg, btnKey, r.x, r.y, r.w, r.h)
            setFont(nvg, 11, txtC, 255)
            nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            nvgText(nvg, r.x + r.w * 0.5, r.y + r.h * 0.5, text, nil)
        end
        local canNext = S.spotsCleared < MAX_SPOTS_PER_RUN and (not S.canAfford or S.canAfford(SPOT_EN_COST, true))
        drawMiniBtn(btns.nextBtn, canNext and "继续深入" or ((S.spotsCleared < MAX_SPOTS_PER_RUN) and "精力见底" or "已满4点"),
            canNext and "raid_btn_blue" or "deck_btn_slate",
            { 242, 248, 255 })
        drawMiniBtn(btns.extractBtn, "呼叫撤离", "raid_btn_green", { 236, 255, 242 })
    else
        setFont(nvg, 9.5, { 155, 178, 204 }, 215)
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, px + pw * 0.5, py + ph - 16, "撤离落袋+35%", nil)
    end
end

local function drawClosedContainer(nvg, x, y, w, h, st, t)
    local def = st.def
    local col = def.color
    local pulse = 0.5 + 0.5 * sin(t * 2.8)
    local topY = y + 28
    local bodyH = h - 32
    local cx, cy = x + w * 0.34, topY + bodyH * 0.44
    local boxSz = min(w * 0.44, bodyH * 0.62)

    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, boxSz * 0.56)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, 8, boxSz * 0.56,
        nvgRGBA(col[1], col[2], col[3], floor(70 + pulse * 35)), nvgRGBA(0, 0, 0, 0)))
    nvgFill(nvg)

    SpriteSheet.DrawGridIcon(nvg, CONT_SHEET, def.contIdx or 1, 3, 2,
        cx - boxSz * 0.5, cy - boxSz * 0.5, boxSz, boxSz)

    setFont(nvg, 13, { 246, 250, 255 }, 250)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, cx, cy + boxSz * 0.52 + 12, def.name, nil)
    setFont(nvg, 10.5, col, 235)
    nvgText(nvg, cx, cy + boxSz * 0.52 + 28, def.sub, nil)

    -- 右侧战术状态概览卡
    local rx, ry, rw, rh = x + w * 0.63, topY + 6, w * 0.34, bodyH - 12
    ManualUiChrome.DrawNineSlice(nvg, "raid_panel", rx, ry, rw, rh)

    setFont(nvg, 11, { 126, 228, 255 }, 245)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, rx + rw * 0.5, ry + 18, string.format("第 %d 局搜索", S.runIdx), nil)
    setFont(nvg, 10, { 205, 220, 238 }, 235)
    nvgText(nvg, rx + rw * 0.5, ry + 42, string.format("已搜 %d/%d 点", S.spotsCleared, MAX_SPOTS_PER_RUN), nil)
    nvgText(nvg, rx + rw * 0.5, ry + 62, string.format("安全箱 %d/4", #S.safeBox), nil)
    nvgText(nvg, rx + rw * 0.5, ry + 82, string.format("背包 %d 件", S.bagCount), nil)

    if S.spotsCleared > 0 then
        local bx, by, bw, bh = rx + 8, ry + rh - 36, rw - 16, 28
        ManualUiChrome.DrawNineSlice(nvg, "raid_btn_green", bx, by, bw, bh)
        setFont(nvg, 11, { 240, 255, 245 }, 255)
        nvgText(nvg, bx + bw * 0.5, by + bh * 0.5, "立即撤离", nil)
    else
        setFont(nvg, 10, { 172, 188, 210 }, 210)
        nvgText(nvg, rx + rw * 0.5, ry + rh - 18, "点箱开搜", nil)
    end
end

local function drawDeltaGridHeader(nvg, gx, gy, gw, st)
    local hy = gy - 20
    nvgBeginPath(nvg)
    nvgRect(nvg, gx - 3, hy, gw + 6, 17)
    nvgFillColor(nvg, nvgRGBA(22, 28, 36, 235))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, gx - 3, hy, 3, 17)
    nvgFillColor(nvg, nvgRGBA(72, 212, 162, 235))
    nvgFill(nvg)
    local revealed = 0
    for _, it in ipairs(st.items or {}) do if it.revealed then revealed = revealed + 1 end end
    setFont(nvg, 9.5, { 232, 240, 248 }, 245)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, gx + 4, hy + 8.5, st.def.name, nil)
    setFont(nvg, 8.8, { 154, 176, 198 }, 235)
    nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, gx + gw, hy + 8.5, string.format("已搜 %d/%d", revealed, #(st.items or {})), nil)
end

local function drawOpenContainer(nvg, x, y, w, h, st, t)
    local cell, gx, gy, gw, gh, gap = RaidScavenge.GridGeom(x, y, w, h)
    local pad = 4
    nvgBeginPath(nvg)
    nvgRect(nvg, gx - pad, gy - pad, gw + pad * 2, gh + pad * 2)
    nvgFillColor(nvg, nvgRGBA(12, 16, 22, 240))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, gx - pad + 0.5, gy - pad + 0.5, gw + pad * 2 - 1, gh + pad * 2 - 1)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(78, 96, 114, 160))
    nvgStroke(nvg)
    drawDeltaGridHeader(nvg, gx, gy, gw, st)

    for r = 1, GRID_ROWS do
        for c = 1, GRID_COLS do
            drawHatchSlot(nvg, gx + (c - 1) * (cell + gap), gy + (r - 1) * (cell + gap), cell, cell, 150)
        end
    end

    for i, it in ipairs(st.items) do
        local sx, sy, sw, sh = RaidScavenge.ItemRect(st, it, x, y, w, h)
        if it.revealed then
            drawHdItem(nvg, it, sx, sy, sw, sh, t)
        elseif i == st.scanIdx and st.phase == "scan" then
            drawScanningCell(nvg, sx, sy, sw, sh, min(1, st.scanT / st.scanDur), TIER_COL[it.tier] or TIER_COL.gray, t)
        else
            drawHatchSlot(nvg, sx, sy, sw, sh, 215)
        end
    end

    if st.phase == "scan" or st.magFade > 0 then
        local alpha = (st.phase == "scan") and 1 or st.magFade
        if alpha > 0.01 then
            drawMagnifier(nvg, st.magX, st.magY, min(cell * 0.32, 13), st.magRot, alpha)
        end
    end

    drawSafePanel(nvg, x, y, w, h, st)
end

local function drawSeeking(nvg, x, y, w, h, st)
    local cell, gx, gy, gw, gh, gap = RaidScavenge.GridGeom(x, y, w, h)
    local def = st.def
    local prog = min(1, (st.seekT or 0) / (st.seekDur or 1))

    nvgBeginPath(nvg)
    nvgRect(nvg, gx - 4, gy - 4, gw + 8, gh + 8)
    nvgFillColor(nvg, nvgRGBA(12, 16, 22, 240))
    nvgFill(nvg)
    drawDeltaGridHeader(nvg, gx, gy, gw, st)
    for r = 1, GRID_ROWS do
        for c = 1, GRID_COLS do
            drawHatchSlot(nvg, gx + (c - 1) * (cell + gap), gy + (r - 1) * (cell + gap), cell, cell, 195)
        end
    end
    local cx, cy = gx + gw * 0.5, gy + gh * 0.5
    drawMagnifier(nvg, cx, cy, min(cell * 0.30, 12), (st.seekT or 0) * 4.2, 1)

    local bw, bh = min(gw * 0.84, 186), 44
    local bx, by = cx - bw * 0.5, cy - bh * 0.5
    ManualUiChrome.DrawNineSlice(nvg, "raid_panel", bx, by, bw, bh, nil, nil, nil, nil, 0.96)
    setFont(nvg, 10.5, { 236, 244, 255 }, 245)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, bx + 12, by + 14, "正在检索…", nil)
    nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, bx + bw - 12, by + 14, string.format("%d%%", floor(prog * 100 + 0.5)), nil)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx + 12, by + 27, bw - 24, 6, 3)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 26))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx + 12, by + 27, max(4, (bw - 24) * prog), 6, 3)
    nvgFillColor(nvg, nvgRGBA(def.color[1], def.color[2], def.color[3], 240))
    nvgFill(nvg)

    drawSafePanel(nvg, x, y, w, h, st)
end

local function drawCrackPanel(nvg, x, y, w, h, st, t)
    local rx, ry, rw, rh = RaidScavenge.ReelRect(x, y, w, h)
    local judgeBad = (st.crackState == "fail")
    local judgeOk = (st.crackState == "ok")

    setFont(nvg, 10.5, { 188, 214, 238 }, 240)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x + 10, y + 36, "绿色数字滚至中线时点该列锁定", nil)

    ManualUiChrome.DrawNineSlice(nvg, "raid_panel", rx - 8, ry - 8, rw + 16, rh + 16)

    local rowH = rh / REEL_ROWS
    local midY = ry + rowH * ((REEL_ROWS - 1) / 2)
    local colW = rw / REEL_COUNT

    nvgBeginPath(nvg)
    nvgRect(nvg, rx, midY - rowH * 0.5, rw, rowH)
    nvgFillColor(nvg, nvgRGBA(140, 175, 210, 34))
    nvgFill(nvg)

    for i = 1, REEL_COUNT do
        local reel = st.reels[i]
        if reel then
            local cx = rx + colW * (i - 0.5)
            nvgSave(nvg)
            nvgIntersectScissor(nvg, rx + colW * (i - 1), ry, colW, rh)
            local base = floor(reel.pos)
            for k = -2, 2 do
                local idx = ((base + k) % REEL_SEQ_LEN + REEL_SEQ_LEN) % REEL_SEQ_LEN + 1
                local ch = reel.seq[idx]
                local py = midY + (k - (reel.pos - base)) * rowH
                local isTarget = (idx == reel.targetIdx)
                local dist = abs(py - midY) / (rh * 0.5)
                local a = floor(255 * max(0.18, 1 - dist * 0.92))
                setFont(nvg, isTarget and 18 or 16, isTarget and { 70, 236, 144 } or { 184, 200, 222 }, a)
                nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
                nvgText(nvg, cx, py, ch, nil)
            end
            nvgRestore(nvg)

            if reel.locked then
                nvgBeginPath(nvg)
                nvgRect(nvg, rx + colW * (i - 1), midY - rowH * 0.5, colW, rowH)
                nvgFillColor(nvg, nvgRGBA(reel.lockOk and 70 or 240, reel.lockOk and 232 or 90, reel.lockOk and 140 or 90, 56))
                nvgFill(nvg)
            end
            if i < REEL_COUNT then
                nvgBeginPath(nvg)
                nvgMoveTo(nvg, rx + colW * i, ry + 2)
                nvgLineTo(nvg, rx + colW * i, ry + rh - 2)
                nvgStrokeWidth(nvg, 1)
                nvgStrokeColor(nvg, nvgRGBA(150, 170, 195, 50))
                nvgStroke(nvg)
            end
        end
    end

    local sideX = rx + rw + 12
    local sideW = x + w - 10 - sideX
    if sideW > 56 then
        local scx, scy = sideX + sideW * 0.5, ry + rh * 0.5
        local srr = min(sideW, rh) * 0.34
        local locked = 0
        for _, r in ipairs(st.reels) do if r.locked then locked = locked + 1 end end
        local ringCol = judgeOk and { 70, 232, 140 } or (judgeBad and { 246, 114, 118 } or { 110, 200, 170 })
        nvgBeginPath(nvg)
        nvgCircle(nvg, scx, scy, srr)
        nvgStrokeWidth(nvg, 1.6)
        nvgStrokeColor(nvg, nvgRGBA(ringCol[1], ringCol[2], ringCol[3], 195))
        nvgStroke(nvg)
        for k = 0, 3 do
            local a0 = t * 1.6 + k * pi * 0.5
            nvgBeginPath(nvg)
            nvgArc(nvg, scx, scy, srr * 0.84, a0, a0 + 0.65, NVG_CW)
            nvgStrokeWidth(nvg, 2)
            nvgStrokeColor(nvg, nvgRGBA(ringCol[1], ringCol[2], ringCol[3], 215))
            nvgStroke(nvg)
        end
        setFont(nvg, 11, ringCol, 250)
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, scx, scy - 2, judgeOk and "已破译" or (judgeBad and "密码错" or string.format("%d/%d锁", locked, REEL_COUNT)), nil)
        setFont(nvg, 9.5, { 166, 186, 208 }, 225)
        nvgText(nvg, scx, scy + 16, judgeOk and "正在开启" or (judgeBad and "错1位重置" or "点列锁定"), nil)
    end
end

local function drawPatrol(nvg, x, y, w, h, st, t)
    local pt = S.patrol
    if not pt then return end

    -- 威胁警报横幅
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + w * 0.14, y + 30, w * 0.72, 22, 6)
    nvgFillColor(nvg, nvgRGBA(168, 28, 38, 232))
    nvgFill(nvg)
    setFont(nvg, 10.8, { 255, 236, 236 }, 255)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x + w * 0.5, y + 41, string.format("巡逻伏击 · 打地鼠点杀现身敌兵 (%d/%d)", pt.kills or 0, pt.goalKills or 5), nil)

    -- 5 处掩体与冒头敌兵（带反击计时圈 + 全息准星）
    for _, sl in ipairs(pt.slots or {}) do
        local sx, sy = x + w * sl.rx, y + h * sl.ry
        -- 掩体暗影轮廓（敌兵从掩体后冒出）
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx - 28, sy + 10, 56, 20, 4)
        nvgFillColor(nvg, nvgRGBA(14, 18, 26, 228))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx - 28, sy + 10, 56, 4, 2)
        nvgFillColor(nvg, nvgRGBA(92, 114, 138, 175))
        nvgFill(nvg)

        if sl.active then
            local rise = min(1, (sl.popT or 0) / 0.18)
            local ey = sy - rise * 12
            local sz = 74
            UITheme.DrawImageFit(nvg, ENEMY_TEX, sx - sz * 0.5, ey - sz * 0.55, sz, sz, 0.98, "contain")

            local pulse = (pt.hintT > 0) and (1.16 + 0.12 * sin(t * 14)) or (1 + 0.08 * sin(t * 8))
            local rSz = 42 * pulse
            ManualUiChrome.DrawContain(nvg, "raid_reticle", sx - rSz * 0.5, ey - rSz * 0.5, rSz, rSz, 0.94, t * 0.9)

            local leftRatio = max(0, 1 - (sl.popT or 0) / (sl.dur or 2.2))
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, sx - 20, ey - 38, 40, 4, 2)
            nvgFillColor(nvg, nvgRGBA(10, 12, 18, 220))
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, sx - 20, ey - 38, max(3, 40 * leftRatio), 4, 2)
            nvgFillColor(nvg, nvgRGBA(255, leftRatio < 0.35 and 76 or 192, 86, 245))
            nvgFill(nvg)
        else
            setFont(nvg, 8.2, { 142, 162, 184 }, 118)
            nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            nvgText(nvg, sx, sy + 21, sl.hitT > 0 and "已击倒!" or sl.name, nil)
        end
    end

    for _, mp in ipairs(pt.missPops or {}) do
        local a = floor(240 * max(0, 1 - mp.t / mp.dur))
        setFont(nvg, 10, { 255, 138, 120 }, a)
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, mp.x, mp.y - mp.t * 28, "打偏!", nil)
    end

    for _, vf in ipairs(pt.vfxList) do
        local fi = floor((vf.t / vf.dur) * 15)
        SpriteSheet.DrawAdditiveFrame(nvg, VFX_BURST, fi, 4, 4, vf.x - 42, vf.y - 42, 84, 84)
    end
end

local function drawExtractOrEnd(nvg, x, y, w, h, st)
    local cx, cy = x + w * 0.5, y + h * 0.5
    local bw, bh = min(w * 0.82, 260), 138
    ManualUiChrome.DrawNineSlice(nvg, "raid_panel", cx - bw * 0.5, cy - bh * 0.5 + 8, bw, bh, nil, nil, nil, nil, 0.98)
    local isFail = (st.phase == "failed")
    local col = isFail and { 255, 96, 104 } or { 96, 236, 158 }

    setFont(nvg, 15, col, 255)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    if st.phase == "extract" and S.extract then
        local prog = min(1, S.extract.timer / S.extract.dur)
        nvgText(nvg, cx, cy - 22, "绿烟撤离读秒中…", nil)
        setFont(nvg, 11, { 216, 232, 244 }, 235)
        nvgText(nvg, cx, cy, string.format("搜点 %d · 安全箱 %d 格落袋", S.spotsCleared, #S.safeBox), nil)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - bw * 0.4, cy + 20, bw * 0.8, 10, 5)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 30))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - bw * 0.4, cy + 20, max(6, bw * 0.8 * prog), 10, 5)
        nvgFillColor(nvg, nvgRGBA(96, 236, 158, 245))
        nvgFill(nvg)
    elseif st.phase == "extracted" then
        nvgText(nvg, cx, cy - 22, "直升机撤离成功!", nil)
        setFont(nvg, 11.5, { 255, 224, 118 }, 245)
        nvgText(nvg, cx, cy + 2, string.format("共摸 %d 处 · 获撤离+35%%加成", S.spotsCleared), nil)
        setFont(nvg, 10.5, { 166, 236, 198 }, 225)
        nvgText(nvg, cx, cy + 28, "点击屏幕或下方「再开一局」", nil)
    else
        nvgText(nvg, cx, cy - 22, "掩体失手 · 撤离失败", nil)
        setFont(nvg, 11, { 236, 206, 206 }, 235)
        nvgText(nvg, cx, cy + 2, "背包遗落 · 安全箱已保底入账", nil)
        setFont(nvg, 10.5, { 255, 204, 128 }, 225)
        nvgText(nvg, cx, cy + 28, "点击屏幕或下方「再开一局」", nil)
    end
end

function RaidScavenge.Render(nvg, x, y, w, h, t)
    local st = S.spot
    if not st then return end
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    -- 军事掩体写实底图 + 暗角遮罩
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(10, 14, 20, 255))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, BG_TEX, x, y, w, h, 0.44, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(8, 12, 18, 95), nvgRGBA(8, 12, 18, 175)))
    nvgFill(nvg)

    local shakeX = (st.shakeT > 0) and sin(t * 76) * 5 * (st.shakeT / 0.32) or 0
    local shakeY = (st.shakeT > 0) and cos(t * 61) * 3 * (st.shakeT / 0.32) or 0
    nvgTranslate(nvg, shakeX, shakeY)

    drawTopHudBar(nvg, x, y, w, st, t)

    if st.phase == "idle" then
        drawClosedContainer(nvg, x, y, w, h, st, t)
    elseif st.phase == "crack" then
        drawCrackPanel(nvg, x, y, w, h, st, t)
    elseif st.phase == "seek" then
        drawSeeking(nvg, x, y, w, h, st)
    elseif st.phase == "patrol" then
        drawPatrol(nvg, x, y, w, h, st, t)
    elseif st.phase == "extract" or st.phase == "extracted" or st.phase == "failed" then
        drawExtractOrEnd(nvg, x, y, w, h, st)
    else
        drawOpenContainer(nvg, x, y, w, h, st, t)
    end

    for _, sp in ipairs(S.sparks) do
        local a = 1 - sp.t / sp.life
        nvgBeginPath(nvg)
        nvgCircle(nvg, sp.x, sp.y, sp.r * (0.5 + a * 0.5))
        nvgFillColor(nvg, nvgRGBA(sp.col[1], sp.col[2], sp.col[3], floor(255 * a)))
        nvgFill(nvg)
    end

    if S.findBanner then
        local fb = S.findBanner
        local a = min(1, fb.t * 1.8)
        local bw, bh = min(w - 28, 250), 30
        local bx, by = x + (w - bw) * 0.5, y + 28
        ManualUiChrome.DrawNineSlice(nvg, "raid_slot_gold", bx, by, bw, bh, nil, nil, nil, nil, 0.95 * a)
        setFont(nvg, 10.5, fb.col or TIER_COL.gold, floor(255 * a))
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, x + w * 0.5, by + bh * 0.5, fb.text, nil)
    end

    if S.floatPool then S.floatPool:Render(nvg) end

    if st.flashT > 0 then
        local a = floor(105 * (st.flashT / 0.5))
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillColor(nvg, nvgRGBA(st.flashCol[1], st.flashCol[2], st.flashCol[3], a))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

return RaidScavenge
