-- ============================================================================
-- RaidScavenge: 《八宝粥行动》亲自搜刮（三角洲式容器搜索）
--   全程在同一块画布内完成，不切界面：
--   点容器 →（保险箱先滚轮破译）→ 放大镜逐件扫描 → 收下
--   * 容器是带格位的面板，物品按 1x1 / 2x1 / 1x2 / 2x2 占位，未扫到的格子是斜纹空槽
--   * 放大镜停在「正在扫描的那件物品」正中心自转，扫完滑到下一件继续转
--   * 密码盘是 5 列纵向滚轮：目标字符全程发绿，滚到中央亮带时点该列锁定；
--     五列全锁自动判定，对=绿、错=红并整盘重滚
-- ============================================================================
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local RaidScavenge = {}

local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi
local TAU = pi * 2

-- 容器格位：4 列 × 3 行基础格，物品按 1x1 / 2x1 / 2x2 占位，空位保留斜纹空槽
local GRID_COLS, GRID_ROWS = 4, 3
-- 密码盘：4 列滚轮，每列可见 3 行
local REEL_COUNT, REEL_ROWS = 4, 3
-- 滚轮字符集：只留数字，滚太快时字母符号反而看不清
local CHARSET = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9" }
local REEL_SEQ_LEN = 6

local TIER_COL = {
    gray   = { 176, 188, 206 },
    blue   = {  96, 190, 255 },
    purple = { 210, 130, 255 },
    gold   = { 255, 206,  84 },
    red    = { 255,  86,  96 },
}
RaidScavenge.TIER_COL = TIER_COL

local TIER_NAME = { gray = "普通", blue = "精良", purple = "稀有", gold = "传说", red = "神话" }

-- 品质越高扫得越久（原作「转圈越慢越可能是好货」的预期管理）
local SCAN_DUR = { gray = 0.62, blue = 0.76, purple = 0.95, gold = 1.15, red = 1.4 }
-- 「探索中」总读条时长：点击后先读完这一段，才开始逐件扫出
local SEEK_DUR = 2.2

-- 非主角件的品质权重：一箱子里多数是碎件，偶尔夹一件好货
local SECONDARY_W = { { "gray", 52 }, { "blue", 30 }, { "purple", 14 }, { "gold", 3 }, { "red", 1 } }

local ART_NAME = {
    rifle = "突击步枪", helmet = "战术头盔", vest = "防弹背心", medkit = "急救包",
    ammo = "弹药箱", gold = "金条", keycard = "门禁卡", doc = "机密文件",
    cash = "现金捆", diamond = "裸钻", watch = "军用表", radio = "对讲机",
    laptop = "笔记本", gpu = "显卡", ssd = "加密盘", stim = "肾上腺素",
}

-- ---------------------------------------------------------------------------
-- 搜刮点 / 容器蓝图（items 按扫描顺序排列，最后一件是本箱主货）
-- ---------------------------------------------------------------------------
---@class RaidItemTpl
---@field art string
---@field gw integer
---@field gh integer
---@field col integer
---@field row integer

---@class RaidSpotDef
---@field key string
---@field name string
---@field sub string
---@field tierBonus integer
---@field crack boolean
---@field color number[]
---@field items RaidItemTpl[]

---@type RaidSpotDef[]
RaidScavenge.SPOTS = {
    {
        key = "safe", name = "保险箱", sub = "高价值 · 需破译", tierBonus = 3, crack = true,
        color = { 255, 196, 84 },
        items = {
            { art = "doc",     gw = 2, gh = 1, col = 1, row = 1 },
            { art = "keycard", gw = 1, gh = 1, col = 3, row = 1 },
            { art = "watch",   gw = 1, gh = 1, col = 4, row = 1 },
            { art = "gold",    gw = 1, gh = 1, col = 1, row = 2 },
            { art = "cash",    gw = 1, gh = 1, col = 2, row = 2 },
            { art = "diamond", gw = 1, gh = 1, col = 3, row = 2 },
            { art = "medkit",  gw = 1, gh = 1, col = 4, row = 2 },
            { art = "diamond", gw = 1, gh = 1, col = 1, row = 3 },
        },
    },
    {
        key = "ammo", name = "弹药箱", sub = "常规物资", tierBonus = 0, crack = false,
        color = { 150, 190, 130 },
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
        key = "downed", name = "倒地对手", sub = "摸他一身好货", tierBonus = 1, crack = false,
        color = { 232, 110, 110 },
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
        key = "medic", name = "医疗箱", sub = "搜急救物资", tierBonus = 0, crack = false,
        color = { 120, 226, 210 },
        items = {
            { art = "medkit", gw = 1, gh = 1, col = 1, row = 1 },
            { art = "medkit", gw = 1, gh = 1, col = 2, row = 1 },
            { art = "stim",   gw = 1, gh = 1, col = 3, row = 1 },
            { art = "stim",   gw = 1, gh = 1, col = 4, row = 1 },
            { art = "doc",    gw = 2, gh = 1, col = 1, row = 2 },
            { art = "radio",  gw = 1, gh = 1, col = 3, row = 2 },
            { art = "cash",   gw = 1, gh = 1, col = 4, row = 2 },
            { art = "gold",   gw = 1, gh = 1, col = 1, row = 3 },
        },
    },
    {
        key = "cargo", name = "航空箱", sub = "军需大件", tierBonus = 2, crack = true,
        color = { 150, 170, 230 },
        items = {
            { art = "laptop", gw = 2, gh = 2, col = 1, row = 1 },
            { art = "gpu",    gw = 2, gh = 1, col = 3, row = 1 },
            { art = "ssd",    gw = 1, gh = 1, col = 3, row = 2 },
            { art = "radio",  gw = 1, gh = 1, col = 4, row = 2 },
            { art = "ammo",   gw = 2, gh = 1, col = 1, row = 3 },
            { art = "diamond", gw = 1, gh = 1, col = 3, row = 3 },
            { art = "gold",   gw = 1, gh = 1, col = 4, row = 3 },
        },
    },
    {
        key = "laptop", name = "笔记本", sub = "数据值钱", tierBonus = 1, crack = false,
        color = { 190, 200, 220 },
        items = {
            { art = "laptop", gw = 2, gh = 2, col = 1, row = 1 },
            { art = "ssd",    gw = 1, gh = 1, col = 3, row = 1 },
            { art = "gpu",    gw = 2, gh = 1, col = 3, row = 2 },
            { art = "doc",    gw = 2, gh = 1, col = 1, row = 3 },
            { art = "cash",   gw = 1, gh = 1, col = 3, row = 3 },
            { art = "diamond", gw = 1, gh = 1, col = 4, row = 3 },
        },
    },
}

-- ---------------------------------------------------------------------------
-- 状态
-- ---------------------------------------------------------------------------
---@class RaidItem
---@field art string
---@field gw integer
---@field gh integer
---@field col integer
---@field row integer
---@field tier string
---@field name string
---@field dur integer
---@field revealed boolean
---@field revealT number

---@class RaidReel
---@field seq string[]
---@field pos number
---@field speed number
---@field targetIdx integer
---@field locked boolean
---@field lockOk boolean
---@field flash number

---@class RaidSpark
---@field x number
---@field y number
---@field vx number
---@field vy number
---@field t number
---@field life number
---@field col number[]
---@field r number

---@class RaidSpotState
---@field idx integer
---@field def RaidSpotDef
---@field phase string
---@field items RaidItem[]
---@field scanIdx integer
---@field scanT number
---@field scanDur number
---@field seekT number
---@field seekDur number
---@field mainTier string
---@field reels RaidReel[]
---@field judgeT number
---@field crackState string
---@field magX number
---@field magY number
---@field magInit boolean
---@field magFade number
---@field magRot number
---@field openT number
---@field shakeT number
---@field flashT number
---@field flashCol number[]

---@class RaidState
---@field spot RaidSpotState|nil
---@field spotIdx integer
---@field sparks RaidSpark[]
---@field view { x: number, y: number, w: number, h: number }
---@field onSettle fun(def: RaidSpotDef): string|nil
---@field onRefresh (fun())|nil
---@field rng table|nil
---@field canAfford (fun(): boolean)|nil
local S = {
    spot = nil,
    spotIdx = 0,
    sparks = {},
    view = { x = 0, y = 0, w = 320, h = 264 },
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

local function buildItems(def)
    ---@type RaidItem[]
    local list = {}
    for i, tpl in ipairs(def.items) do
        list[i] = {
            art = tpl.art, gw = tpl.gw, gh = tpl.gh, col = tpl.col, row = tpl.row,
            tier = "gray", name = ART_NAME[tpl.art] or "物资",
            dur = nextInt(41, 99), revealed = false, revealT = 0,
        }
    end
    return list
end

local function buildReels()
    ---@type RaidReel[]
    local reels = {}
    for i = 1, REEL_COUNT do
        local target = CHARSET[nextInt(1, #CHARSET)]
        local pool = {}
        for _, c in ipairs(CHARSET) do
            if c ~= target then pool[#pool + 1] = c end
        end
        local targetIdx = nextInt(2, REEL_SEQ_LEN - 1)
        ---@type string[]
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
    ---@type RaidSpotDef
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

function RaidScavenge.Reset()
    S.spotIdx = 0
    S.spot = nil
    S.sparks = {}
    RaidScavenge.NextSpot()
end

function RaidScavenge.NextSpot()
    S.spotIdx = S.spotIdx + 1
    S.spot = newSpotState(S.spotIdx)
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

-- ---------------------------------------------------------------------------
-- 流程
-- ---------------------------------------------------------------------------
function RaidScavenge._refresh()
    if S.onRefresh then S.onRefresh() end
end

--- 开始搜刮：先结算（扣精力 + 定主货品质），再进入「探索中」读条
function RaidScavenge.BeginScan(st)
    local tier = S.onSettle and S.onSettle(st.def) or nil
    if not tier then
        st.phase = "idle"
        st.openT = 0
        RaidScavenge._refresh()
        return false
    end
    st.mainTier = tier
    for i, it in ipairs(st.items) do
        it.tier = (i == #st.items) and tier or pickSecondaryTier()
        it.revealed = false
        it.revealT = 0
    end
    st.phase = "seek"
    st.seekT = 0
    st.seekDur = SEEK_DUR
    st.scanIdx = 1
    st.scanT = 0
    st.scanDur = SCAN_DUR[st.items[1].tier] or SCAN_DUR.gray
    st.magInit = false
    st.magFade = 1
    st.openT = 0.001
    Audio.Play("wb_click")
    RaidScavenge._refresh()
    return true
end

--- 点容器：保险箱先破译，其余直接开扫
function RaidScavenge.TapScene()
    local st = S.spot
    if not st or st.phase ~= "idle" then return false end
    if S.canAfford and not S.canAfford() then
        Audio.Play("wb_alert")
        RaidScavenge._refresh()
        return false
    end
    if st.def.crack then
        st.phase = "crack"
        st.crackState = "roll"
        st.reels = buildReels()
        st.judgeT = 0
        Audio.Play("wb_click")
    else
        RaidScavenge.BeginScan(st)
    end
    RaidScavenge._refresh()
    return true
end

--- 锁定指定列；返回是否命中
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
    reel.pos = nearest - 1   -- 对齐到整行，字符停在亮带正中
    Audio.Play(reel.lockOk and "wb_cash" or "wb_alert")

    local all = true
    for _, r in ipairs(st.reels) do
        if not r.locked then all = false; break end
    end
    if all then
        st.crackState = "judge"
        st.judgeT = 0
    end
    RaidScavenge._refresh()
    return reel.lockOk
end

--- 锁定最左边还没锁的列（底部按钮 / 空格的等价操作）
function RaidScavenge.LockNextReel()
    local st = S.spot
    if not st or st.phase ~= "crack" then return false end
    for i, r in ipairs(st.reels) do
        if not r.locked then return RaidScavenge.LockReel(i) end
    end
    return false
end

--- 画布点击分发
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
    end
    if st.phase == "idle" then
        return RaidScavenge.TapScene()
    end
    if st.phase == "reveal" then
        return RaidScavenge.Collect()
    end
    return false
end

--- 底部主按钮
function RaidScavenge.PrimaryAction()
    local st = S.spot
    if not st then return false end
    if st.phase == "idle" then
        return RaidScavenge.TapScene()
    elseif st.phase == "crack" then
        return RaidScavenge.LockNextReel()
    elseif st.phase == "reveal" then
        return RaidScavenge.Collect()
    end
    return false
end

--- 收下并切下一个搜刮点
function RaidScavenge.Collect()
    local st = S.spot
    if not st or st.phase ~= "reveal" then return false end
    Audio.Play("wb_click")
    RaidScavenge.NextSpot()
    RaidScavenge._refresh()
    return true
end

-- ---------------------------------------------------------------------------
-- 更新
-- ---------------------------------------------------------------------------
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
            col = col, r = nextFloat(1.2, 2.6),
        }
    end
end

function RaidScavenge.Tick(dt)
    local st = S.spot
    if not st then return end
    local step = min(0.05, max(0, dt or 0))
    st.magRot = (st.magRot or 0) + step * 4.6
    if st.shakeT > 0 then st.shakeT = max(0, st.shakeT - step) end
    if st.flashT > 0 then st.flashT = max(0, st.flashT - step) end
    if st.openT > 0 then st.openT = min(1, st.openT + step * 3.4) end

    -- 火花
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
            if st.judgeT >= 0.55 then
                local ok = true
                for _, r in ipairs(st.reels) do
                    if not r.lockOk then ok = false; break end
                end
                if ok then
                    st.crackState = "ok"
                    st.judgeT = 0
                    st.flashT = 0.5
                    st.flashCol = { 110, 240, 170 }
                    Audio.Play("wb_bigdrop")
                else
                    st.crackState = "fail"
                    st.judgeT = 0
                    st.flashT = 0.5
                    st.flashCol = { 246, 114, 118 }
                    st.shakeT = 0.32
                    Audio.Play("wb_alert")
                end
            end
        elseif st.crackState == "ok" then
            st.judgeT = st.judgeT + step
            if st.judgeT >= 0.5 then
                RaidScavenge.BeginScan(st)
            end
        elseif st.crackState == "fail" then
            st.judgeT = st.judgeT + step
            if st.judgeT >= 0.85 then
                st.reels = buildReels()
                st.crackState = "roll"
                st.judgeT = 0
                RaidScavenge._refresh()
            end
        end
        return
    end

    if st.phase == "seek" then
        -- 探索读条：放大镜绕着容器外圈巡游，读完才开始逐件扫出
        st.seekT = st.seekT + step
        st.magRot = st.magRot + step * 4.6
        if st.seekT >= st.seekDur then
            st.phase = "scan"
            st.scanT = 0
            st.magInit = false
            Audio.Play("wb_click")
            RaidScavenge._refresh()
        end
        return
    end

    if st.phase ~= "scan" and st.phase ~= "reveal" then return end

    for _, it in ipairs(st.items) do
        if it.revealed and it.revealT < 1 then
            it.revealT = min(1, it.revealT + step * 4.2)
        end
    end

    if st.phase == "scan" then
        local it = st.items[st.scanIdx]
        if it then
            -- 放大镜滑向当前物品中心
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
                local view = S.view
                local ix, iy, iw, ih = RaidScavenge.ItemRect(st, it, view.x, view.y, view.w, view.h)
                spawnSparks(ix + iw * 0.5, iy + ih * 0.5, it.tier)
                Audio.Play((it.tier == "red" or it.tier == "gold") and "wb_bigdrop"
                    or (it.tier == "purple" and "wb_cash" or "wb_click"))
                st.scanIdx = st.scanIdx + 1
                local nextIt = st.items[st.scanIdx]
                if not nextIt then
                    st.phase = "reveal"
                    st.magFade = 1
                    Audio.Play("wb_mythic")
                    RaidScavenge._refresh()
                else
                    st.scanT = 0
                    st.scanDur = SCAN_DUR[nextIt.tier] or SCAN_DUR.gray
                end
            end
        end
        if st.phase == "reveal" then st.magFade = 1 end
    else
        st.magFade = max(0, st.magFade - step * 2.2)
    end
end

-- ---------------------------------------------------------------------------
-- 布局
-- ---------------------------------------------------------------------------
local PANEL_PAD = 9
local GRID_GAP = 4

--- 容器格位几何：格子保持正方形，整体在画布内居中
---@param x number
---@param y number
---@param w number
---@param h number
---@return number cell, number gx, number gy, number gw, number gh
function RaidScavenge.GridGeom(x, y, w, h)
    local availW = w - PANEL_PAD * 2 - GRID_GAP * (GRID_COLS - 1)
    local availH = h - PANEL_PAD * 2 - GRID_GAP * (GRID_ROWS - 1)
    local cell = min(availW / GRID_COLS, availH / GRID_ROWS)
    local gw = cell * GRID_COLS + GRID_GAP * (GRID_COLS - 1)
    local gh = cell * GRID_ROWS + GRID_GAP * (GRID_ROWS - 1)
    return cell, x + (w - gw) * 0.5, y + (h - gh) * 0.5, gw, gh
end

--- 单件物品在画布上的矩形
---@param st RaidSpotState
---@param it RaidItem
---@param x number
---@param y number
---@param w number
---@param h number
---@return number sx, number sy, number sw, number sh
function RaidScavenge.ItemRect(st, it, x, y, w, h)
    local cell, gx, gy = RaidScavenge.GridGeom(x, y, w, h)
    return gx + (it.col - 1) * (cell + GRID_GAP), gy + (it.row - 1) * (cell + GRID_GAP),
        it.gw * cell + GRID_GAP * (it.gw - 1), it.gh * cell + GRID_GAP * (it.gh - 1)
end

--- 单件物品中心（放大镜停留点）
---@param st RaidSpotState
---@param it RaidItem
---@param x number
---@param y number
---@param w number
---@param h number
---@return number cx, number cy
function RaidScavenge.ItemCenter(st, it, x, y, w, h)
    local sx, sy, sw, sh = RaidScavenge.ItemRect(st, it, x, y, w, h)
    return sx + sw * 0.5, sy + sh * 0.5
end

--- 密码盘滚轮区域
---@param x number
---@param y number
---@param w number
---@param h number
---@return number rx, number ry, number rw, number rh
function RaidScavenge.ReelRect(x, y, w, h)
    local rw = min(w * 0.6, 340)
    local rh = min(h * 0.62, 168)
    return x + w * 0.045, y + (h - rh) * 0.5 + h * 0.04, rw, rh
end

-- ---------------------------------------------------------------------------
-- 程序化物品图（占位美术，全部矢量绘制）
-- ---------------------------------------------------------------------------
local function fillC(nvg, c, a)
    nvgFillColor(nvg, nvgRGBA(c[1], c[2], c[3], a == nil and 255 or a))
end

local function strokeC(nvg, c, a, wdt)
    nvgStrokeWidth(nvg, wdt or 1)
    nvgStrokeColor(nvg, nvgRGBA(c[1], c[2], c[3], a == nil and 255 or a))
end

local function shade(c, k)
    return { min(255, c[1] * k), min(255, c[2] * k), min(255, c[3] * k) }
end

local function drawArt(nvg, art, cx, cy, s, col, a)
    local dark = shade(col, 0.42)
    local lite = shade(col, 1.35)
    nvgLineJoin(nvg, NVG_ROUND)
    nvgLineCap(nvg, NVG_ROUND)
    if art == "rifle" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.98, cy - s * 0.10, s * 1.42, s * 0.22, s * 0.05)
        fillC(nvg, dark, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx + s * 0.44, cy - s * 0.09)
        nvgLineTo(nvg, cx + s * 0.98, cy - s * 0.20)
        nvgLineTo(nvg, cx + s * 0.98, cy + s * 0.16)
        nvgLineTo(nvg, cx + s * 0.44, cy + s * 0.11)
        nvgClosePath(nvg)
        fillC(nvg, col, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.12, cy + s * 0.09, s * 0.26, s * 0.46, s * 0.04)
        nvgLineTo(nvg, cx + s * 0.02, cy + s * 0.5)
        fillC(nvg, shade(col, 0.7), a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.58, cy - s * 0.30, s * 0.44, s * 0.16, s * 0.04)
        fillC(nvg, lite, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.98, cy)
        nvgLineTo(nvg, cx - s * 1.22, cy)
        strokeC(nvg, lite, a, s * 0.10)
        nvgStroke(nvg)
    elseif art == "helmet" then
        nvgBeginPath(nvg)
        nvgArc(nvg, cx, cy + s * 0.06, s * 0.62, pi, TAU, NVG_CW)
        nvgClosePath(nvg)
        fillC(nvg, col, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.72, cy + s * 0.02, s * 1.44, s * 0.16, s * 0.07)
        fillC(nvg, dark, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgArc(nvg, cx, cy + s * 0.06, s * 0.44, pi * 1.12, pi * 1.62, NVG_CW)
        strokeC(nvg, lite, (a or 255) * 0.75, s * 0.10)
        nvgStroke(nvg)
    elseif art == "vest" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.52, cy - s * 0.58)
        nvgLineTo(nvg, cx + s * 0.52, cy - s * 0.58)
        nvgLineTo(nvg, cx + s * 0.62, cy + s * 0.56)
        nvgLineTo(nvg, cx - s * 0.62, cy + s * 0.56)
        nvgClosePath(nvg)
        fillC(nvg, col, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.14, cy - s * 0.62, s * 0.28, s * 1.22, s * 0.05)
        fillC(nvg, dark, a)
        nvgFill(nvg)
        for k = -1, 1, 2 do
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, cx + k * s * 0.30 - s * 0.09, cy - s * 0.44, s * 0.18, s * 0.34, s * 0.04)
            fillC(nvg, lite, a)
            nvgFill(nvg)
        end
    elseif art == "medkit" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.60, cy - s * 0.46, s * 1.20, s * 0.94, s * 0.10)
        fillC(nvg, col, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.28, cy - s * 0.10, s * 0.56, s * 0.20, s * 0.03)
        nvgRoundedRect(nvg, cx - s * 0.10, cy - s * 0.28, s * 0.20, s * 0.56, s * 0.03)
        fillC(nvg, { 250, 250, 250 }, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.22, cy - s * 0.58, s * 0.44, s * 0.14, s * 0.05)
        fillC(nvg, dark, a)
        nvgFill(nvg)
    elseif art == "ammo" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.62, cy - s * 0.10, s * 1.24, s * 0.62, s * 0.07)
        fillC(nvg, dark, a)
        nvgFill(nvg)
        for k = -1, 1 do
            local bx = cx + k * s * 0.36
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, bx - s * 0.10, cy - s * 0.52, s * 0.20, s * 0.48, s * 0.06)
            fillC(nvg, col, a)
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgArc(nvg, bx, cy - s * 0.52, s * 0.10, pi, TAU, NVG_CW)
            fillC(nvg, lite, a)
            nvgFill(nvg)
        end
    elseif art == "gold" then
        for k = 0, 2 do
            local by = cy + s * 0.30 - k * s * 0.30
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, cx - s * 0.60 + k * s * 0.06, by)
            nvgLineTo(nvg, cx - s * 0.44 + k * s * 0.06, by - s * 0.24)
            nvgLineTo(nvg, cx + s * 0.44 + k * s * 0.06, by - s * 0.24)
            nvgLineTo(nvg, cx + s * 0.60 + k * s * 0.06, by)
            nvgClosePath(nvg)
            fillC(nvg, k == 2 and col or shade(col, 0.62 + k * 0.18), a)
            nvgFill(nvg)
        end
    elseif art == "keycard" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.56, cy - s * 0.36, s * 1.12, s * 0.72, s * 0.07)
        fillC(nvg, col, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.42, cy - s * 0.20, s * 0.28, s * 0.22, s * 0.03)
        fillC(nvg, lite, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, cx - s * 0.56, cy + s * 0.14, s * 1.12, s * 0.10)
        fillC(nvg, dark, a)
        nvgFill(nvg)
    elseif art == "doc" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.58, cy - s * 0.44)
        nvgLineTo(nvg, cx + s * 0.32, cy - s * 0.44)
        nvgLineTo(nvg, cx + s * 0.58, cy - s * 0.18)
        nvgLineTo(nvg, cx + s * 0.58, cy + s * 0.44)
        nvgLineTo(nvg, cx - s * 0.58, cy + s * 0.44)
        nvgClosePath(nvg)
        fillC(nvg, { 236, 240, 246 }, a)
        nvgFill(nvg)
        for k = 0, 2 do
            nvgBeginPath(nvg)
            nvgRect(nvg, cx - s * 0.44, cy - s * 0.20 + k * s * 0.20, s * 0.78, s * 0.07)
            fillC(nvg, shade(col, 0.55), a)
            nvgFill(nvg)
        end
    elseif art == "cash" then
        for k = 2, 0, -1 do
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, cx - s * 0.52, cy - s * 0.12 - k * s * 0.14, s * 1.04, s * 0.30, s * 0.05)
            fillC(nvg, k == 0 and col or shade(col, 0.58), a)
            nvgFill(nvg)
        end
        nvgBeginPath(nvg)
        nvgRect(nvg, cx - s * 0.10, cy - s * 0.12, s * 0.20, s * 0.30)
        fillC(nvg, dark, a)
        nvgFill(nvg)
    elseif art == "diamond" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy + s * 0.52)
        nvgLineTo(nvg, cx - s * 0.60, cy - s * 0.06)
        nvgLineTo(nvg, cx - s * 0.30, cy - s * 0.44)
        nvgLineTo(nvg, cx + s * 0.30, cy - s * 0.44)
        nvgLineTo(nvg, cx + s * 0.60, cy - s * 0.06)
        nvgClosePath(nvg)
        fillC(nvg, col, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.60, cy - s * 0.06)
        nvgLineTo(nvg, cx + s * 0.60, cy - s * 0.06)
        strokeC(nvg, lite, (a or 255) * 0.7, s * 0.06)
        nvgStroke(nvg)
    elseif art == "watch" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.14, cy - s * 0.62, s * 0.28, s * 1.24, s * 0.06)
        fillC(nvg, dark, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, s * 0.44)
        fillC(nvg, col, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, s * 0.32)
        fillC(nvg, { 24, 30, 44 }, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy)
        nvgLineTo(nvg, cx, cy - s * 0.22)
        nvgMoveTo(nvg, cx, cy)
        nvgLineTo(nvg, cx + s * 0.16, cy + s * 0.06)
        strokeC(nvg, lite, a, s * 0.06)
        nvgStroke(nvg)
    elseif art == "radio" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.44, cy - s * 0.30, s * 0.88, s * 0.86, s * 0.08)
        fillC(nvg, col, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx + s * 0.28, cy - s * 0.30)
        nvgLineTo(nvg, cx + s * 0.46, cy - s * 0.86)
        strokeC(nvg, dark, a, s * 0.08)
        nvgStroke(nvg)
        for k = 0, 2 do
            nvgBeginPath(nvg)
            nvgRect(nvg, cx - s * 0.32, cy - s * 0.16 + k * s * 0.22, s * 0.30, s * 0.09)
            fillC(nvg, dark, a)
            nvgFill(nvg)
        end
    elseif art == "laptop" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.72, cy - s * 0.58, s * 1.44, s * 0.86, s * 0.06)
        fillC(nvg, dark, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.62, cy - s * 0.48, s * 1.24, s * 0.66, s * 0.04)
        fillC(nvg, shade(col, 0.55), a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.90, cy + s * 0.30)
        nvgLineTo(nvg, cx + s * 0.90, cy + s * 0.30)
        nvgLineTo(nvg, cx + s * 0.80, cy + s * 0.60)
        nvgLineTo(nvg, cx - s * 0.80, cy + s * 0.60)
        nvgClosePath(nvg)
        fillC(nvg, col, a)
        nvgFill(nvg)
    elseif art == "gpu" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.96, cy - s * 0.40, s * 1.92, s * 0.80, s * 0.06)
        fillC(nvg, dark, a)
        nvgFill(nvg)
        for k = -1, 1, 2 do
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx + k * s * 0.46, cy, s * 0.28)
            fillC(nvg, shade(col, 0.62), a)
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx + k * s * 0.46, cy, s * 0.10)
            fillC(nvg, col, a)
            nvgFill(nvg)
        end
    elseif art == "ssd" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.56, cy - s * 0.34, s * 1.12, s * 0.68, s * 0.05)
        fillC(nvg, col, a)
        nvgFill(nvg)
        for k = 0, 3 do
            nvgBeginPath(nvg)
            nvgRect(nvg, cx + s * 0.16, cy - s * 0.26 + k * s * 0.15, s * 0.34, s * 0.07)
            fillC(nvg, dark, a)
            nvgFill(nvg)
        end
    elseif art == "stim" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.46, cy - s * 0.14, s * 0.80, s * 0.28, s * 0.05)
        fillC(nvg, col, a)
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx + s * 0.34, cy)
        nvgLineTo(nvg, cx + s * 0.72, cy)
        strokeC(nvg, lite, a, s * 0.07)
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.62, cy - s * 0.20, s * 0.12, s * 0.40, s * 0.03)
        fillC(nvg, dark, a)
        nvgFill(nvg)
    else
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.5, cy - s * 0.5, s, s, s * 0.1)
        fillC(nvg, col, a)
        nvgFill(nvg)
    end
end

-- ---------------------------------------------------------------------------
-- 容器 / 格位绘制
-- ---------------------------------------------------------------------------
local function setFont(nvg, size, col, a)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, size)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], a == nil and 255 or a))
end

--- 斜纹空槽：未扫描到的格位
local function drawHatchSlot(nvg, sx, sy, sw, sh, baseA)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 3)
    nvgFillColor(nvg, nvgRGBA(26, 30, 40, baseA or 200))
    nvgFill(nvg)
    nvgSave(nvg)
    nvgIntersectScissor(nvg, sx, sy, sw, sh)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(120, 130, 150, 34))
    nvgBeginPath(nvg)
    local step = 7
    local start = sx - sh
    local d = start
    while d < sx + sw do
        nvgMoveTo(nvg, d, sy + sh)
        nvgLineTo(nvg, d + sh, sy)
        d = d + step
    end
    nvgStroke(nvg)
    nvgRestore(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 3)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(150, 162, 184, 44))
    nvgStroke(nvg)
end

--- 扫描中的格位：品质色呼吸底 + 随进度绕行的高亮边
local function drawScanningCell(nvg, sx, sy, sw, sh, prog, col, t)
    local pulse = 0.5 + 0.5 * sin((t or 0) * 9)
    -- 呼吸底色
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 3)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, sx + sw * 0.5, sy + sh * 0.5, 2, max(sw, sh) * 0.75,
        nvgRGBA(col[1], col[2], col[3], floor(52 + pulse * 46)), nvgRGBA(col[1], col[2], col[3], 8)))
    nvgFill(nvg)
    -- 常驻边框
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 3)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 150))
    nvgStroke(nvg)
    -- 进度：沿边框绕行的高亮段
    local perim = 2 * (sw + sh)
    local trav = perim * max(0, min(1, prog))
    local px, py = sx, sy
    if trav <= sw then
        px, py = sx + trav, sy
    elseif trav <= sw + sh then
        px, py = sx + sw, sy + (trav - sw)
    elseif trav <= sw * 2 + sh then
        px, py = sx + sw - (trav - sw - sh), sy + sh
    else
        px, py = sx, sy + sh - (trav - sw * 2 - sh)
    end
    nvgBeginPath(nvg)
    nvgCircle(nvg, px, py, 3.2 + pulse * 1.4)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, px, py, 0.5, 9,
        nvgRGBA(255, 255, 255, 240), nvgRGBA(col[1], col[2], col[3], 0)))
    nvgFill(nvg)
end

--- 放大镜：镜片 + 镜柄，绕自身中心旋转扫描
local function drawMagnifier(nvg, cx, cy, r, rot, alpha, glow)
    nvgSave(nvg)
    nvgGlobalAlpha(nvg, alpha)
    -- 镜片外发光
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, r * 2.1)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, r * 0.4, r * 2.1,
        nvgRGBA(255, 255, 255, 52), nvgRGBA(255, 255, 255, 0)))
    nvgFill(nvg)

    nvgTranslate(nvg, cx, cy)
    nvgRotate(nvg, rot)

    -- 扫描线：镜片内一条来回摆动的亮带，模拟正在检索
    local sweep = sin(rot * 2.3) * r * 0.55
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, r * 0.86)
    nvgScissor(nvg, -r, sweep - r * 0.06, r * 2, r * 0.12)
    nvgIntersectScissor(nvg, -r, sweep - r * 0.06, r * 2, r * 0.12)
    nvgBeginPath(nvg)
    nvgRect(nvg, -r, sweep - r * 0.06, r * 2, r * 0.12)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 150))
    nvgFill(nvg)
    nvgRestore(nvg)

    -- 镜片（高透，不遮挡下面的物品）
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, r * 0.86)
    nvgFillColor(nvg, nvgRGBA(200, 226, 255, 34))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, r * 0.86)
    nvgStrokeWidth(nvg, max(1.6, r * 0.13))
    nvgStrokeColor(nvg, nvgRGBA(250, 252, 255, 245))
    nvgStroke(nvg)
    -- 高光
    nvgBeginPath(nvg)
    nvgArc(nvg, 0, 0, r * 0.58, pi * 1.05, pi * 1.45, NVG_CW)
    nvgStrokeWidth(nvg, max(1.1, r * 0.07))
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 150))
    nvgStroke(nvg)
    -- 镜柄
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, r * 0.64, r * 0.64)
    nvgLineTo(nvg, r * 1.16, r * 1.16)
    nvgStrokeWidth(nvg, max(2.4, r * 0.18))
    nvgLineCap(nvg, NVG_ROUND)
    nvgStrokeColor(nvg, nvgRGBA(250, 252, 255, 245))
    nvgStroke(nvg)

    if glow then
        nvgBeginPath(nvg)
        nvgCircle(nvg, 0, 0, r * 0.95)
        nvgStrokeWidth(nvg, 2)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 90))
        nvgStroke(nvg)
    end
    nvgRestore(nvg)
end

--- 单件已扫出的物品
local function drawItem(nvg, it, sx, sy, sw, sh)
    local col = TIER_COL[it.tier] or TIER_COL.gray
    local a = it.revealT
    local pop = 0.82 + 0.18 * min(1, a * 1.8)
    local cx, cy = sx + sw * 0.5, sy + sh * 0.5
    local s = min(sw, sh) * 0.52 * pop

    -- 刚扫出的瞬间：由中心炸开的一圈品质色光环
    if a < 1 then
        local burstR = max(sw, sh) * (0.35 + 0.75 * a)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, burstR)
        nvgStrokeWidth(nvg, max(1, 5 * (1 - a)))
        nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(220 * (1 - a))))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, burstR * 0.8)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, burstR * 0.2, burstR * 0.8,
            nvgRGBA(255, 255, 255, floor(120 * (1 - a))), nvgRGBA(255, 255, 255, 0)))
        nvgFill(nvg)
    end

    nvgSave(nvg)
    nvgIntersectScissor(nvg, sx, sy, sw, sh)
    -- 不透明深底先盖掉下层斜纹，品质色才不会被压暗
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 3)
    nvgFillColor(nvg, nvgRGBA(14, 17, 24, 255))
    nvgFill(nvg)
    -- 品质色底：参考原作「物品格按稀有度铺底色」
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 3)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + sh,
        nvgRGBA(col[1], col[2], col[3], floor(105 * a)), nvgRGBA(col[1], col[2], col[3], floor(40 * a))))
    nvgFill(nvg)
    drawArt(nvg, it.art, cx, cy, s, col, floor(255 * a))
    nvgRestore(nvg)

    -- 品质描边 + 底部条
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 3)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(150 * a)))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, sx + 1, sy + sh - 3, sw - 2, 2)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(230 * a)))
    nvgFill(nvg)
    -- 耐久
    if sw > 30 and a > 0.6 then
        setFont(nvg, max(8, min(10, sw * 0.2)), { 226, 232, 242 }, floor(210 * a))
        nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
        nvgText(nvg, sx + sw - 3, sy + sh - 9, tostring(it.dur) .. "/" .. tostring(it.dur), nil)
    end
end

--- 容器待开：有厚度的军规箱 + 呼吸提示
local function drawClosedContainer(nvg, x, y, w, h, st, t)
    local def = st.def
    local cx, cy = x + w * 0.5, y + h * 0.44
    local bw = min(w * 0.5, h * 0.78)
    local bh = bw * 0.62
    local pulse = 0.5 + 0.5 * sin(t * 2.6)
    local k = bw / 120
    local col = def.color
    local L = cx - bw * 0.5
    local T = cy - bh * 0.5
    local bevel = 7 * k   -- 立体斜面深度

    -- 外发光
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, L - 14, T - 18, bw + 28, bh + 36, 10)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, L - 14, T - 18, bw + 28, bh + 36, 14, 22,
        nvgRGBA(col[1], col[2], col[3], 44 + pulse * 30), nvgRGBA(0, 0, 0, 0)))
    nvgFill(nvg)

    -- 箱体投影（垫在右下方，制造离地厚度）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, L + 5 * k, T + 8 * k, bw, bh, 6 * k)
    nvgFillColor(nvg, nvgRGBA(0, 0, 0, 130))
    nvgFill(nvg)

    -- 箱身（侧面）
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, L, T + bevel, bw, bh, 6 * k, 6 * k, 3 * k, 3 * k)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, L, T, L, T + bh,
        nvgRGBA(52, 57, 70, 255), nvgRGBA(26, 29, 38, 255)))
    nvgFill(nvg)

    -- 箱盖（顶面略窄，前缘压出高光）
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, L, T, bw, bh * 0.42, 6 * k, 6 * k, 2 * k, 2 * k)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, L, T, L, T + bh * 0.42,
        nvgRGBA(104, 112, 128, 255), nvgRGBA(62, 68, 82, 255)))
    nvgFill(nvg)
    -- 顶面高光线
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, L + 6 * k, T + 2 * k)
    nvgLineTo(nvg, L + bw - 6 * k, T + 2 * k)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 60))
    nvgStroke(nvg)

    -- 四角包边钢条
    local cornerLen = 16 * k
    for _, cxk in ipairs({ L, L + bw }) do
        local dir = (cxk == L) and 1 or -1
        for _, cyk in ipairs({ T, T + bh }) do
            local dirY = (cyk == T) and 1 or -1
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, cxk + dir * 2 * k, cyk + dirY * cornerLen)
            nvgLineTo(nvg, cxk + dir * 2 * k, cyk + dirY * 2 * k)
            nvgLineTo(nvg, cxk + dir * cornerLen, cyk + dirY * 2 * k)
            nvgStrokeWidth(nvg, 3.2 * k)
            nvgStrokeColor(nvg, nvgRGBA(150, 158, 174, 210))
            nvgLineCap(nvg, NVG_ROUND)
            nvgStroke(nvg)
        end
    end

    -- 横向加强筋
    for i = 0, 1 do
        local ry = T + bh * (0.58 + i * 0.22)
        nvgBeginPath(nvg)
        nvgRect(nvg, L + 8 * k, ry, bw - 16 * k, 3.5 * k)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, L, ry, L, ry + 3.5 * k,
            nvgRGBA(120, 128, 144, 120), nvgRGBA(40, 44, 54, 160)))
        nvgFill(nvg)
    end

    -- 提手
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - 15 * k, T - 9 * k, 30 * k, 11 * k, 4 * k)
    nvgFillColor(nvg, nvgRGBA(78, 84, 98, 255))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - 11 * k, T - 6 * k, 22 * k, 6 * k, 3 * k)
    nvgFillColor(nvg, nvgRGBA(24, 27, 34, 255))
    nvgFill(nvg)

    -- 中央锁具：需破译的画密码旋钮，其余画搭扣
    if def.crack then
        local dialR = 13 * k
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, T + bh * 0.46, dialR + 4 * k)
        nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 52))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, T + bh * 0.46, dialR)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, T + bh * 0.46, 1, dialR,
            nvgRGBA(228, 232, 240, 255), nvgRGBA(120, 128, 144, 255)))
        nvgFill(nvg)
        -- 旋钮刻度
        for i = 0, 7 do
            local a = i / 8 * TAU
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, cx + cos(a) * dialR * 0.62, T + bh * 0.46 + sin(a) * dialR * 0.62)
            nvgLineTo(nvg, cx + cos(a) * dialR * 0.88, T + bh * 0.46 + sin(a) * dialR * 0.88)
            nvgStrokeWidth(nvg, 1.3 * k)
            nvgStrokeColor(nvg, nvgRGBA(40, 44, 54, 220))
            nvgStroke(nvg)
        end
        -- 呼吸指针
        local pa = t * 0.9
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, T + bh * 0.46)
        nvgLineTo(nvg, cx + cos(pa) * dialR * 0.82, T + bh * 0.46 + sin(pa) * dialR * 0.82)
        nvgStrokeWidth(nvg, 2.2 * k)
        nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 200 + pulse * 55))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, T + bh * 0.46, 3 * k)
        nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 255))
        nvgFill(nvg)
    else
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - 9 * k, T + bh * 0.34, 18 * k, 16 * k, 3 * k)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, T + bh * 0.34, cx, T + bh * 0.34 + 16 * k,
            nvgRGBA(232, 236, 244, 255), nvgRGBA(130, 138, 154, 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, T + bh * 0.46, 3.4 * k)
        nvgFillColor(nvg, nvgRGBA(28, 31, 38, 255))
        nvgFill(nvg)
    end

    -- 品质色轮廓
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, L, T, bw, bh + bevel, 6 * k, 6 * k, 3 * k, 3 * k)
    nvgStrokeWidth(nvg, 1.8)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 130 + pulse * 95))
    nvgStroke(nvg)

    -- 铭牌
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, L + 10 * k, T + bh * 0.68, 34 * k, 11 * k, 2 * k)
    nvgFillColor(nvg, nvgRGBA(18, 21, 28, 220))
    nvgFill(nvg)
    setFont(nvg, 6.5 * k, col, 235)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, L + 27 * k, T + bh * 0.68 + 5.5 * k, def.crack and "SAFE-01" or "SUPPLY", nil)

    setFont(nvg, 13, { 240, 246, 255 }, 250)
    nvgText(nvg, cx, T + bh + bevel + 24, def.name, nil)
    setFont(nvg, 10.5, col, 235)
    nvgText(nvg, cx, T + bh + bevel + 40, def.sub, nil)
    setFont(nvg, 10.5, { 160, 176, 198 }, 170 + pulse * 60)
    nvgText(nvg, cx, y + h - 16, def.crack and "点击破译密码盘" or "点击打开容器", nil)
end

--- 打开后的容器：格位 + 已扫出的物品 + 放大镜
local function drawOpenContainer(nvg, x, y, w, h, st, t)
    local cell, gx, gy, gw, gh = RaidScavenge.GridGeom(x, y, w, h)
    local def = st.def
    st.openT = st.openT or 0
    local openE = min(1, st.openT)
    local ease = 1 - (1 - openE) * (1 - openE)

    -- 容器外壳（开盖时从中心展开）
    local pad = 7
    local vx = gx - pad + (gw + pad * 2) * (1 - ease) * 0.5
    local vy = gy - pad + (gh + pad * 2) * (1 - ease) * 0.5
    local vw = (gw + pad * 2) * ease
    local vh = (gh + pad * 2) * ease
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, vx, vy, vw, vh, 6)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, vx, vy, vx, vy + vh,
        nvgRGBA(30, 34, 44, 252), nvgRGBA(16, 19, 26, 252)))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, vx, vy, vw, vh, 6)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(def.color[1], def.color[2], def.color[3], 150))
    nvgStroke(nvg)

    if ease < 0.98 then
        setFont(nvg, 11, def.color, floor(255 * (1 - ease)))
        nvgText(nvg, x + w * 0.5, y + h * 0.5, def.name, nil)
        return
    end

    -- 全部格位先铺斜纹空槽
    for r = 1, GRID_ROWS do
        for c = 1, GRID_COLS do
            local sx = gx + (c - 1) * (cell + GRID_GAP)
            local sy = gy + (r - 1) * (cell + GRID_GAP)
            drawHatchSlot(nvg, sx, sy, cell, cell, 150)
        end
    end

    -- 物品：按占位覆盖在格位上
    for i, it in ipairs(st.items) do
        local sx, sy, sw, sh = RaidScavenge.ItemRect(st, it, x, y, w, h)
        if it.revealed then
            drawItem(nvg, it, sx, sy, sw, sh)
        elseif i == st.scanIdx and st.phase == "scan" then
            local col = TIER_COL[it.tier] or TIER_COL.gray
            drawScanningCell(nvg, sx, sy, sw, sh, min(1, st.scanT / st.scanDur), col, t)
        else
            drawHatchSlot(nvg, sx, sy, sw, sh, 210)
        end
    end

    -- 放大镜：停在当前扫描物品的正中心（位置插值在 Tick 里推进）
    if st.phase == "scan" or st.magFade > 0 then
        local alpha = (st.phase == "scan") and 1 or st.magFade
        if alpha > 0.01 then
            drawMagnifier(nvg, st.magX, st.magY, min(cell * 0.34, 15), st.magRot, alpha, true)
        end
    end
end

--- 探索中：容器已打开但全是空槽，放大镜绕外圈巡游 + 中央进度条
local function drawSeeking(nvg, x, y, w, h, st, t)
    local def = st.def
    local cell, gx, gy, gw, gh = RaidScavenge.GridGeom(x, y, w, h)
    local prog = min(1, (st.seekT or 0) / (st.seekDur or 1))

    -- 容器外壳
    local pad = 7
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, gx - pad, gy - pad, gw + pad * 2, gh + pad * 2, 6)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, gx, gy, gx, gy + gh,
        nvgRGBA(30, 34, 44, 252), nvgRGBA(16, 19, 26, 252)))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, gx - pad, gy - pad, gw + pad * 2, gh + pad * 2, 6)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(def.color[1], def.color[2], def.color[3], 150))
    nvgStroke(nvg)

    -- 全部格位都是斜纹空槽
    for r = 1, GRID_ROWS do
        for c = 1, GRID_COLS do
            drawHatchSlot(nvg, gx + (c - 1) * (cell + GRID_GAP), gy + (r - 1) * (cell + GRID_GAP), cell, cell, 190)
        end
    end

    -- 放大镜沿容器内框绕圈巡游，模拟「翻找中」
    local cx, cy = gx + gw * 0.5, gy + gh * 0.5
    -- 巡游椭圆压在容器内框里，放大镜不会跑出画布
    local orbitX, orbitY = gw * 0.36, gh * 0.34
    local ang = (st.seekT or 0) * 2.6 - pi * 0.5
    drawMagnifier(nvg, cx + cos(ang) * orbitX, cy + sin(ang) * orbitY,
        min(cell * 0.26, 12), st.magRot, 1, true)

    -- 中央半透明读条卡
    local bw = min(w * 0.56, 210)
    local bh = 44
    local bx, by = x + (w - bw) * 0.5, y + h * 0.5 - bh * 0.5
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, by, bw, bh, 7)
    nvgFillColor(nvg, nvgRGBA(10, 13, 20, 214))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, by, bw, bh, 7)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(def.color[1], def.color[2], def.color[3], 150))
    nvgStroke(nvg)

    setFont(nvg, 11, { 226, 234, 246 }, 245)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, bx + 12, by + 13, "正在探索…", nil)
    setFont(nvg, 10, { 200, 214, 232 }, 235)
    nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, bx + bw - 12, by + 13, string.format("%d%%", floor(prog * 100 + 0.5)), nil)

    -- 进度条
    local px, py = bx + 12, by + 27
    local pw, ph = bw - 24, 7
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, px, py, pw, ph, 3.5)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 26))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, px, py, max(3, pw * prog), ph, 3.5)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, px, py, px + pw, py,
        nvgRGBA(def.color[1], def.color[2], def.color[3], 235),
        nvgRGBA(255, 236, 160, 255)))
    nvgFill(nvg)
    -- 进度条前端亮点
    nvgBeginPath(nvg)
    nvgCircle(nvg, px + pw * prog, py + ph * 0.5, 4)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, px + pw * prog, py + ph * 0.5, 0.5, 7,
        nvgRGBA(255, 255, 255, 230), nvgRGBA(def.color[1], def.color[2], def.color[3], 0)))
    nvgFill(nvg)
end

-- ---------------------------------------------------------------------------
-- 密码盘（滚轮，目标字符发绿）
-- ---------------------------------------------------------------------------
local function drawCrackPanel(nvg, x, y, w, h, st, t)
    local rx, ry, rw, rh = RaidScavenge.ReelRect(x, y, w, h)
    local judgeBad = (st.crackState == "fail")
    local judgeOk = (st.crackState == "ok")

    setFont(nvg, 10.5, { 176, 192, 212 }, 235)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x + 10, y + 13, "破解方法：当绿色的字符滚到中央时，点击该列锁定", nil)

    -- 面板
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 6, ry - 6, rw + 12, rh + 12, 4)
    nvgFillColor(nvg, nvgRGBA(22, 28, 38, 245))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 6, ry - 6, rw + 12, rh + 12, 4)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(120, 150, 175, 110))
    nvgStroke(nvg)

    local rowH = rh / REEL_ROWS
    local midY = ry + rowH * ((REEL_ROWS - 1) / 2)
    local colW = rw / REEL_COUNT

    -- 中央亮带
    nvgBeginPath(nvg)
    nvgRect(nvg, rx, midY - rowH * 0.5, rw, rowH)
    nvgFillColor(nvg, nvgRGBA(140, 170, 200, 30))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, rx, midY - rowH * 0.5)
    nvgLineTo(nvg, rx + rw, midY - rowH * 0.5)
    nvgMoveTo(nvg, rx, midY + rowH * 0.5)
    nvgLineTo(nvg, rx + rw, midY + rowH * 0.5)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(150, 180, 210, 70))
    nvgStroke(nvg)

    -- 上下渐隐遮罩在字符之后画，这里先记下位置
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
                local a = floor(255 * max(0.15, 1 - dist * 0.95))
                if isTarget then
                    setFont(nvg, 17, { 70, 232, 140 }, a)
                else
                    setFont(nvg, 16, { 176, 192, 212 }, a)
                end
                nvgText(nvg, cx, py, ch, nil)
            end
            nvgRestore(nvg)

            -- 已锁定列：底色 + 对错色
            if reel.locked then
                nvgBeginPath(nvg)
                nvgRect(nvg, rx + colW * (i - 1), midY - rowH * 0.5, colW, rowH)
                nvgFillColor(nvg, nvgRGBA(reel.lockOk and 70 or 240, reel.lockOk and 232 or 90,
                    reel.lockOk and 140 or 90, 46))
                nvgFill(nvg)
                nvgBeginPath(nvg)
                nvgRect(nvg, rx + colW * (i - 1), midY - rowH * 0.5, colW, 2)
                nvgRect(nvg, rx + colW * (i - 1), midY + rowH * 0.5 - 2, colW, 2)
                nvgFillColor(nvg, nvgRGBA(reel.lockOk and 70 or 240, reel.lockOk and 232 or 90,
                    reel.lockOk and 140 or 90, 235))
                nvgFill(nvg)
                if reel.flash > 0 then
                    nvgBeginPath(nvg)
                    nvgRect(nvg, rx + colW * (i - 1), ry, colW, rh)
                    nvgFillColor(nvg, nvgRGBA(reel.lockOk and 70 or 240, reel.lockOk and 232 or 90,
                        reel.lockOk and 140 or 90, floor(70 * reel.flash)))
                    nvgFill(nvg)
                end
            end

            -- 列分隔线
            if i < REEL_COUNT then
                nvgBeginPath(nvg)
                nvgMoveTo(nvg, rx + colW * i, ry + 2)
                nvgLineTo(nvg, rx + colW * i, ry + rh - 2)
                nvgStrokeWidth(nvg, 1)
                nvgStrokeColor(nvg, nvgRGBA(150, 170, 195, 46))
                nvgStroke(nvg)
            end
        end
    end

    -- 上下渐隐
    nvgBeginPath(nvg)
    nvgRect(nvg, rx, ry, rw, rowH * 1.15)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, rx, ry, rx, ry + rowH * 1.15,
        nvgRGBA(22, 28, 38, 250), nvgRGBA(22, 28, 38, 0)))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, rx, ry + rh - rowH * 1.15, rw, rowH * 1.15)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, rx, ry + rh, rx, ry + rh - rowH * 1.15,
        nvgRGBA(22, 28, 38, 250), nvgRGBA(22, 28, 38, 0)))
    nvgFill(nvg)

    -- 右侧状态圆盘
    local sideX = rx + rw + 10
    local sideW = x + w - 10 - sideX
    if sideW > 60 then
        local scx, scy = sideX + sideW * 0.5, ry + rh * 0.5
        local srr = min(sideW, rh) * 0.34
        local locked = 0
        for _, r in ipairs(st.reels) do
            if r.locked then locked = locked + 1 end
        end
        local ringCol = judgeOk and { 70, 232, 140 } or (judgeBad and { 246, 114, 118 } or { 110, 200, 170 })
        nvgBeginPath(nvg)
        nvgCircle(nvg, scx, scy, srr)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, scx, scy, srr * 0.1, srr,
            nvgRGBA(ringCol[1], ringCol[2], ringCol[3], 70), nvgRGBA(ringCol[1], ringCol[2], ringCol[3], 8)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, scx, scy, srr)
        nvgStrokeWidth(nvg, 1.4)
        nvgStrokeColor(nvg, nvgRGBA(ringCol[1], ringCol[2], ringCol[3], 180))
        nvgStroke(nvg)
        -- 转动的四段弧
        for k = 0, 3 do
            local a0 = t * 1.6 + k * pi * 0.5
            nvgBeginPath(nvg)
            nvgArc(nvg, scx, scy, srr * 0.86, a0, a0 + 0.6, NVG_CW)
            nvgStrokeWidth(nvg, 2)
            nvgStrokeColor(nvg, nvgRGBA(ringCol[1], ringCol[2], ringCol[3], 200))
            nvgStroke(nvg)
        end
        setFont(nvg, 11, judgeOk and { 70, 232, 140 } or (judgeBad and { 246, 114, 118 } or { 210, 226, 240 }), 245)
        nvgText(nvg, scx, scy - 2,
            judgeOk and "破解成功" or (judgeBad and "密码错误" or string.format("已锁定 %d/%d", locked, REEL_COUNT)), nil)
        setFont(nvg, 9.5, { 150, 168, 190 }, 210)
        nvgText(nvg, scx, scy + 16, judgeOk and "正在开启…" or (judgeBad and "重新滚动中…" or "点列锁定"), nil)

        -- 底部进度条（自动解码进度）
        local pw, ph = sideW, 5
        local px, py = sideX, ry + rh - 2
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, px, py, pw, ph, 2.5)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 24))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, px, py, max(2, pw * (locked / REEL_COUNT)), ph, 2.5)
        nvgFillColor(nvg, nvgRGBA(ringCol[1], ringCol[2], ringCol[3], 230))
        nvgFill(nvg)
    end
end

-- ---------------------------------------------------------------------------
-- 主渲染
-- ---------------------------------------------------------------------------
function RaidScavenge.Render(nvg, x, y, w, h, t)
    local st = S.spot
    if not st then return end
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    -- 背景：暗底 + 细网格
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(16, 20, 28, 255), nvgRGBA(8, 10, 16, 255)))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    local gt = 26
    for i = 0, floor(w / gt) + 1 do
        nvgMoveTo(nvg, x + i * gt, y)
        nvgLineTo(nvg, x + i * gt, y + h)
    end
    for j = 0, floor(h / gt) + 1 do
        nvgMoveTo(nvg, x, y + j * gt)
        nvgLineTo(nvg, x + w, y + j * gt)
    end
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(120, 140, 170, 14))
    nvgStroke(nvg)

    local shakeX = (st.shakeT > 0) and sin(t * 76) * 5 * (st.shakeT / 0.32) or 0
    local shakeY = (st.shakeT > 0) and cos(t * 61) * 3 * (st.shakeT / 0.32) or 0
    nvgTranslate(nvg, shakeX, shakeY)

    if st.phase == "idle" then
        drawClosedContainer(nvg, x, y, w, h, st, t)
    elseif st.phase == "crack" then
        drawCrackPanel(nvg, x, y, w, h, st, t)
    elseif st.phase == "seek" then
        drawSeeking(nvg, x, y, w, h, st, t)
    else
        drawOpenContainer(nvg, x, y, w, h, st, t)
        if st.phase == "reveal" then
            -- 扫完停在「发现战利品」，等玩家主动收下
            local col = TIER_COL[st.mainTier] or TIER_COL.gray
            local bw = min(w * 0.62, 230)
            local bx, by = x + (w - bw) * 0.5, y + h - 34
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, bx, by, bw, 26, 6)
            nvgFillPaint(nvg, nvgLinearGradient(nvg, bx, by, bx, by + 26,
                nvgRGBA(col[1], col[2], col[3], 60), nvgRGBA(10, 13, 20, 220)))
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, bx, by, bw, 26, 6)
            nvgStrokeWidth(nvg, 1.1)
            nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 210))
            nvgStroke(nvg)
            setFont(nvg, 11.5, col, 250)
            nvgText(nvg, x + w * 0.5, by + 13, "发现战利品 · 点击收下", nil)
        end
    end

    -- 火花
    for _, sp in ipairs(S.sparks) do
        local a = 1 - sp.t / sp.life
        nvgBeginPath(nvg)
        nvgCircle(nvg, sp.x, sp.y, sp.r * (0.5 + a * 0.5))
        nvgFillColor(nvg, nvgRGBA(sp.col[1], sp.col[2], sp.col[3], floor(255 * a)))
        nvgFill(nvg)
    end

    -- 全屏闪色（成功 / 失败）
    if st.flashT > 0 then
        local a = floor(110 * (st.flashT / 0.5))
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillColor(nvg, nvgRGBA(st.flashCol[1], st.flashCol[2], st.flashCol[3], a))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

return RaidScavenge
