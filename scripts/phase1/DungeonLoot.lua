-- ============================================================================
-- DungeonLoot: 《毒奶粉·搬砖记》亲自搬砖（地下城式翻格寻宝）
--   同一块画布内完成：翻格 → 探索读条 → 逐件扫出 → 收下
--   * 复用搜刮那套「带格位的容器 + 放大镜逐件扫描」美术标准
--   * 地下城特色：格子是「深渊宝箱」，翻开后有品质色底 + 耐久，主货在最后一格
--   * 每次搬砖翻 6 格（2 行 × 3 列），比搜刮的 4×3 更扁，适配怪物掉落的横排布局
-- ============================================================================
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local DungeonLoot = {}

local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi
local TAU = pi * 2

local COLS, ROWS = 3, 2
local SEEK_DUR = 1.8

local TIER_COL = {
    gray   = { 176, 188, 206 },
    blue   = {  96, 190, 255 },
    purple = { 210, 130, 255 },
    gold   = { 255, 206,  84 },
    red    = { 255,  86,  96 },
}
DungeonLoot.TIER_COL = TIER_COL

local SCAN_DUR = { gray = 0.5, blue = 0.62, purple = 0.8, gold = 0.98, red = 1.2 }

local SECONDARY_W = { { "gray", 54 }, { "blue", 30 }, { "purple", 12 }, { "gold", 3 }, { "red", 1 } }

-- 地下城物资：全部程序化矢量，按 art 区分
local ART_NAME = {
    sword = "无影剑", armor = "史诗板甲", ring = "骨戒", bead = "灵魂晶石",
    potion = "顶级体力药剂", card = "粉卡", scroll = "传承卷轴", gem = "纯洁之魂",
    cube = "矛盾的结晶", eye = "深渊窥视之瞳",
}

---@class DungeonCell
---@field art string
---@field tier string
---@field name string
---@field dur integer
---@field revealed boolean
---@field revealT number

---@class DungeonState
---@field phase string       idle | seek | scan | reveal
---@field cells DungeonCell[]
---@field scanIdx integer
---@field scanT number
---@field scanDur number
---@field seekT number
---@field mainTier string
---@field magX number
---@field magY number
---@field magInit boolean
---@field magFade number
---@field magRot number
---@field sparks table[]
---@field onSettle (fun(): string|nil)|nil
---@field onRefresh (fun())|nil
local S = {
    phase = "idle",
    cells = {},
    scanIdx = 1,
    scanT = 0,
    scanDur = 0.5,
    seekT = 0,
    mainTier = "gray",
    magX = 0,
    magY = 0,
    magInit = false,
    magFade = 1,
    magRot = 0,
    sparks = {},
    onSettle = nil,
    onRefresh = nil,
}

local nextInt = function(lo, hi) return math.random(lo, hi) end

function DungeonLoot.Reset()
    S.phase = "idle"
    S.cells = {}
    S.scanIdx = 1
    S.seekT = 0
    S.sparks = {}
    S.magInit = false
    DungeonLoot._buildCells()
end

function DungeonLoot._buildCells()
    local arts = { "potion", "scroll", "card", "ring", "gem", "bead" }
    ---@type DungeonCell[]
    local cells = {}
    for i = 1, COLS * ROWS do
        local art = arts[i] or "bead"
        cells[i] = {
            art = art, tier = "gray", name = ART_NAME[art] or "物资",
            dur = nextInt(38, 100), revealed = false, revealT = 0,
        }
    end
    S.cells = cells
end

function DungeonLoot.GetState()
    return S
end

function DungeonLoot.SetCallbacks(onSettle, onRefresh, rng)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    if rng and rng.Int then
        nextInt = function(lo, hi) return rng:Int(lo, hi) end
    end
end

local function refresh()
    if S.onRefresh then S.onRefresh() end
end

local function pickSecondary()
    local total = 0
    for _, e in ipairs(SECONDARY_W) do total = total + e[2] end
    local roll = math.random() * total
    for _, e in ipairs(SECONDARY_W) do
        roll = roll - e[2]
        if roll <= 0 then return e[1] end
    end
    return "gray"
end

--- 开始搬砖：先结算，再进探索读条
function DungeonLoot.Begin()
    if S.phase ~= "idle" then return false end
    local tier = S.onSettle and S.onSettle() or nil
    if not tier then return false end
    S.mainTier = tier
    for i, c in ipairs(S.cells) do
        c.tier = (i == #S.cells) and tier or pickSecondary()
        c.revealed = false
        c.revealT = 0
    end
    S.phase = "seek"
    S.seekT = 0
    S.scanIdx = 1
    S.scanT = 0
    S.scanDur = SCAN_DUR[S.cells[1].tier] or SCAN_DUR.gray
    S.magInit = false
    S.magFade = 1
    Audio.Play("wb_click")
    refresh()
    return true
end

function DungeonLoot.Collect()
    if S.phase ~= "reveal" then return false end
    Audio.Play("wb_click")
    DungeonLoot.Reset()
    refresh()
    return true
end

function DungeonLoot.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "idle" then
        return DungeonLoot.Begin()
    end
    if S.phase == "reveal" then
        return DungeonLoot.Collect()
    end
    return false
end

function DungeonLoot.PrimaryAction()
    if S.phase == "idle" then
        return DungeonLoot.Begin()
    elseif S.phase == "reveal" then
        return DungeonLoot.Collect()
    end
    return false
end

--- 格位几何
function DungeonLoot.GridGeom(x, y, w, h)
    local gap = 6
    local padX, padTop, padBot = 10, 34, 10
    local availW = w - padX * 2 - gap * (COLS - 1)
    local availH = h - padTop - padBot - gap * (ROWS - 1)
    local cw = availW / COLS
    local ch = availH / ROWS
    local gx = x + (w - (cw * COLS + gap * (COLS - 1))) * 0.5
    local gy = y + padTop
    return cw, ch, gx, gy, gap
end

function DungeonLoot.CellRect(i, x, y, w, h)
    local cw, ch, gx, gy, gap = DungeonLoot.GridGeom(x, y, w, h)
    local c = (i - 1) % COLS
    local r = floor((i - 1) / COLS)
    return gx + c * (cw + gap), gy + r * (ch + gap), cw, ch
end

-- ---------------------------------------------------------------------------
-- 更新
-- ---------------------------------------------------------------------------
local function spawnSparks(cx, cy, tier, cnt)
    local col = TIER_COL[tier] or TIER_COL.gray
    for i = 1, cnt do
        local a = (i / cnt) * TAU + (i % 3) * 0.4
        local sp = 40 + (i % 5) * 26
        S.sparks[#S.sparks + 1] = {
            x = cx, y = cy,
            vx = cos(a) * sp, vy = sin(a) * sp - 24,
            t = 0, life = 0.35 + (i % 4) * 0.07,
            col = col, r = 1.2 + (i % 3) * 0.5,
        }
    end
end

function DungeonLoot.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    S.magRot = S.magRot + step * 4.6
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
    if S.phase == "seek" then
        S.seekT = S.seekT + step
        if S.seekT >= SEEK_DUR then
            S.phase = "scan"
            S.scanT = 0
            S.magInit = false
            Audio.Play("wb_click")
            refresh()
        end
        return
    end
    if S.phase ~= "scan" and S.phase ~= "reveal" then return end

    for _, c in ipairs(S.cells) do
        if c.revealed and c.revealT < 1 then
            c.revealT = min(1, c.revealT + step * 4.2)
        end
    end

    if S.phase == "scan" then
        local c = S.cells[S.scanIdx]
        if c then
            local view = S.view
            if view then
                local sx, sy, sw, sh = DungeonLoot.CellRect(S.scanIdx, view.x, view.y, view.w, view.h)
                local tx, ty = sx + sw * 0.5, sy + sh * 0.5
                if not S.magInit then
                    S.magX, S.magY, S.magInit = tx, ty, true
                else
                    S.magX = S.magX + (tx - S.magX) * min(1, step * 14)
                    S.magY = S.magY + (ty - S.magY) * min(1, step * 14)
                end
            end
            S.scanT = S.scanT + step
            if S.scanT >= S.scanDur then
                c.revealed = true
                c.revealT = 0
                local view = S.view
                if view then
                    local sx, sy, sw, sh = DungeonLoot.CellRect(S.scanIdx, view.x, view.y, view.w, view.h)
                    spawnSparks(sx + sw * 0.5, sy + sh * 0.5, c.tier,
                        (c.tier == "red" or c.tier == "gold") and 16 or 8)
                end
                Audio.Play((c.tier == "red" or c.tier == "gold") and "wb_bigdrop" or "wb_click")
                S.scanIdx = S.scanIdx + 1
                local nxt = S.cells[S.scanIdx]
                if not nxt then
                    S.phase = "reveal"
                    S.magFade = 1
                    Audio.Play("wb_mythic")
                    refresh()
                else
                    S.scanT = 0
                    S.scanDur = SCAN_DUR[nxt.tier] or SCAN_DUR.gray
                end
            end
        end
    else
        S.magFade = max(0, S.magFade - step * 2.2)
    end
end

-- ---------------------------------------------------------------------------
-- 绘制
-- ---------------------------------------------------------------------------
local function setFont(nvg, size, col, a)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, size)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], a == nil and 255 or a))
end

--- 物品图：全部矢量绘制
local function drawArt(nvg, art, cx, cy, s, col, a)
    local lite = { min(255, col[1] * 1.4), min(255, col[2] * 1.4), min(255, col[3] * 1.4) }
    nvgLineCap(nvg, NVG_ROUND)
    nvgLineJoin(nvg, NVG_ROUND)
    if art == "potion" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.10, cy - s * 0.62, s * 0.20, s * 0.26, s * 0.04)
        nvgFillColor(nvg, nvgRGBA(lite[1], lite[2], lite[3], a))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy + s * 0.16, s * 0.40)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, cx - s * 0.12, cy, s * 0.05, s * 0.40,
            nvgRGBA(255, 255, 255, floor(a * 0.8)), nvgRGBA(col[1], col[2], col[3], a)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgArc(nvg, cx, cy + s * 0.16, s * 0.24, pi * 1.1, pi * 1.5, NVG_CW)
        nvgStrokeWidth(nvg, s * 0.07)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, floor(a * 0.6)))
        nvgStroke(nvg)
    elseif art == "scroll" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.30, cy - s * 0.52, s * 0.60, s * 1.04, s * 0.08)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - s * 0.52, cx, cy + s * 0.52,
            nvgRGBA(240, 226, 180, a), nvgRGBA(160, 130, 70, a)))
        nvgFill(nvg)
        for k = 0, 2 do
            nvgBeginPath(nvg)
            nvgRect(nvg, cx - s * 0.18, cy - s * 0.24 + k * s * 0.20, s * 0.36, s * 0.06)
            nvgFillColor(nvg, nvgRGBA(90, 60, 20, floor(a * 0.8)))
            nvgFill(nvg)
        end
    elseif art == "card" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.36, cy - s * 0.50, s * 0.72, s * 1.00, s * 0.07)
        nvgFillColor(nvg, nvgRGBA(250, 220, 240, a))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.28, cy - s * 0.40, s * 0.56, s * 0.56, s * 0.05)
        nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], a))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy - s * 0.12, s * 0.16)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, floor(a * 0.8)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, cx - s * 0.28, cy + s * 0.24, s * 0.56, s * 0.12)
        nvgFillColor(nvg, nvgRGBA(200, 60, 140, floor(a * 0.9)))
        nvgFill(nvg)
    elseif art == "ring" then
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy + s * 0.12, s * 0.34)
        nvgStrokeWidth(nvg, s * 0.16)
        nvgStrokeColor(nvg, nvgRGBA(255, 226, 130, a))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy - s * 0.28, s * 0.18)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, cx - s * 0.05, cy - s * 0.32, s * 0.02, s * 0.18,
            nvgRGBA(255, 255, 255, a), nvgRGBA(col[1], col[2], col[3], a)))
        nvgFill(nvg)
    elseif art == "gem" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy + s * 0.50)
        nvgLineTo(nvg, cx - s * 0.42, cy + s * 0.06)
        nvgLineTo(nvg, cx, cy - s * 0.50)
        nvgLineTo(nvg, cx + s * 0.42, cy + s * 0.06)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - s * 0.5, cx, cy + s * 0.5,
            nvgRGBA(lite[1], lite[2], lite[3], a), nvgRGBA(col[1], col[2], col[3], a)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.42, cy + s * 0.06)
        nvgLineTo(nvg, cx + s * 0.42, cy + s * 0.06)
        nvgStrokeWidth(nvg, s * 0.05)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, floor(a * 0.6)))
        nvgStroke(nvg)
    else
        -- bead 灵魂晶石：多面体
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, s * 0.42)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, cx - s * 0.1, cy - s * 0.1, s * 0.04, s * 0.42,
            nvgRGBA(255, 255, 255, a), nvgRGBA(col[1], col[2], col[3], a)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, s * 0.30)
        nvgStrokeWidth(nvg, s * 0.05)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, floor(a * 0.5)))
        nvgStroke(nvg)
    end
end

--- 斜纹空槽
local function drawHatchSlot(nvg, sx, sy, sw, sh, baseA)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 4)
    nvgFillColor(nvg, nvgRGBA(24, 28, 38, baseA or 200))
    nvgFill(nvg)
    nvgSave(nvg)
    nvgIntersectScissor(nvg, sx, sy, sw, sh)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(120, 130, 150, 32))
    nvgBeginPath(nvg)
    local d = sx - sh
    while d < sx + sw do
        nvgMoveTo(nvg, d, sy + sh)
        nvgLineTo(nvg, d + sh, sy)
        d = d + 8
    end
    nvgStroke(nvg)
    nvgRestore(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 4)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(150, 162, 184, 44))
    nvgStroke(nvg)
end

--- 放大镜（与搜刮同款）
local function drawMagnifier(nvg, cx, cy, r, rot, alpha)
    nvgSave(nvg)
    nvgGlobalAlpha(nvg, alpha)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, r * 2.1)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, r * 0.4, r * 2.1,
        nvgRGBA(255, 255, 255, 52), nvgRGBA(255, 255, 255, 0)))
    nvgFill(nvg)
    nvgTranslate(nvg, cx, cy)
    nvgRotate(nvg, rot)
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
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, r * 0.86)
    nvgFillColor(nvg, nvgRGBA(200, 226, 255, 34))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, r * 0.86)
    nvgStrokeWidth(nvg, max(1.6, r * 0.13))
    nvgStrokeColor(nvg, nvgRGBA(250, 252, 255, 245))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgArc(nvg, 0, 0, r * 0.58, pi * 1.05, pi * 1.45, NVG_CW)
    nvgStrokeWidth(nvg, max(1.1, r * 0.07))
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 150))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, r * 0.64, r * 0.64)
    nvgLineTo(nvg, r * 1.16, r * 1.16)
    nvgStrokeWidth(nvg, max(2.4, r * 0.18))
    nvgLineCap(nvg, NVG_ROUND)
    nvgStrokeColor(nvg, nvgRGBA(250, 252, 255, 245))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

--- 扫描中的格位
local function drawScanningCell(nvg, sx, sy, sw, sh, prog, col, t)
    local pulse = 0.5 + 0.5 * sin((t or 0) * 9)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 4)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, sx + sw * 0.5, sy + sh * 0.5, 2, max(sw, sh) * 0.75,
        nvgRGBA(col[1], col[2], col[3], floor(52 + pulse * 46)), nvgRGBA(col[1], col[2], col[3], 8)))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 4)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 150))
    nvgStroke(nvg)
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

--- 已扫出的物品
local function drawCell(nvg, c, sx, sy, sw, sh)
    local col = TIER_COL[c.tier] or TIER_COL.gray
    local a = c.revealT
    local pop = 0.82 + 0.18 * min(1, a * 1.8)
    local cx, cy = sx + sw * 0.5, sy + sh * 0.5
    local s = min(sw, sh) * 0.46 * pop

    if a < 1 then
        local burstR = max(sw, sh) * (0.35 + 0.75 * a)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, burstR)
        nvgStrokeWidth(nvg, max(1, 5 * (1 - a)))
        nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(220 * (1 - a))))
        nvgStroke(nvg)
    end

    nvgSave(nvg)
    nvgIntersectScissor(nvg, sx, sy, sw, sh)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 4)
    nvgFillColor(nvg, nvgRGBA(14, 17, 24, 255))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 4)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + sh,
        nvgRGBA(col[1], col[2], col[3], floor(105 * a)), nvgRGBA(col[1], col[2], col[3], floor(40 * a))))
    nvgFill(nvg)
    drawArt(nvg, c.art, cx, cy, s, col, floor(255 * a))
    nvgRestore(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 4)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(150 * a)))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, sx + 1, sy + sh - 3, sw - 2, 2)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(230 * a)))
    nvgFill(nvg)
    if sw > 34 and a > 0.6 then
        setFont(nvg, max(8, min(10, sw * 0.18)), { 226, 232, 242 }, floor(210 * a))
        nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
        nvgText(nvg, sx + sw - 3, sy + sh - 9, tostring(c.dur), nil)
    end
end

function DungeonLoot.Render(nvg, x, y, w, h, t)
    S.view = { x = x, y = y, w = w, h = h }
    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    -- 地下城底色：幽蓝洞穴
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(16, 22, 38, 255), nvgRGBA(6, 9, 18, 255)))
    nvgFill(nvg)
    -- 洞顶钟乳石剪影
    nvgBeginPath(nvg)
    for i = 0, 7 do
        local bx = x + w * (i / 7) + 10
        local bw2 = 16 + (i % 3) * 8
        nvgMoveTo(nvg, bx, y)
        nvgLineTo(nvg, bx + bw2 * 0.5, y + 18 + (i % 4) * 8)
        nvgLineTo(nvg, bx + bw2, y)
        nvgClosePath(nvg)
    end
    nvgFillColor(nvg, nvgRGBA(10, 14, 26, 255))
    nvgFill(nvg)

    local cw, ch, gx, gy, gap = DungeonLoot.GridGeom(x, y, w, h)

    -- 容器外壳
    local pad = 6
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, gx - pad, gy - pad, cw * COLS + gap * (COLS - 1) + pad * 2,
        ch * ROWS + gap * (ROWS - 1) + pad * 2, 6)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, gx, gy, gx, gy + ch * ROWS,
        nvgRGBA(26, 32, 48, 252), nvgRGBA(12, 16, 26, 252)))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, gx - pad, gy - pad, cw * COLS + gap * (COLS - 1) + pad * 2,
        ch * ROWS + gap * (ROWS - 1) + pad * 2, 6)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(96, 140, 210, 150))
    nvgStroke(nvg)

    if S.phase == "idle" then
        -- 待开：全部空槽 + 中央提示
        for i = 1, COLS * ROWS do
            local sx, sy, sw, sh = DungeonLoot.CellRect(i, x, y, w, h)
            drawHatchSlot(nvg, sx, sy, sw, sh, 190)
        end
        local pulse = 0.5 + 0.5 * sin(t * 2.6)
        setFont(nvg, 12, { 226, 234, 246 }, 200)
        nvgText(nvg, x + w * 0.5, y + h * 0.5 - 8, "深渊宝箱群", nil)
        setFont(nvg, 10.5, { 150, 180, 220 }, 170 + pulse * 60)
        nvgText(nvg, x + w * 0.5, y + h * 0.5 + 12, "点击翻格搬砖", nil)
    else
        for i, c in ipairs(S.cells) do
            local sx, sy, sw, sh = DungeonLoot.CellRect(i, x, y, w, h)
            if c.revealed then
                drawCell(nvg, c, sx, sy, sw, sh)
            elseif i == S.scanIdx and S.phase == "scan" then
                drawScanningCell(nvg, sx, sy, sw, sh, min(1, S.scanT / S.scanDur),
                    TIER_COL[c.tier] or TIER_COL.gray, t)
            else
                drawHatchSlot(nvg, sx, sy, sw, sh, 210)
            end
        end

        -- 放大镜
        local alpha = (S.phase == "scan") and 1 or S.magFade
        if S.phase ~= "idle" and alpha > 0.01 then
            if S.phase == "seek" then
                -- 探索读条阶段：绕容器巡游
                local cx0 = gx + (cw * COLS + gap * (COLS - 1)) * 0.5
                local cy0 = gy + (ch * ROWS + gap * (ROWS - 1)) * 0.5
                -- 巡游椭圆压在容器内框里，放大镜不会跑出画布
                local orbitX = (cw * COLS + gap * (COLS - 1)) * 0.34
                local orbitY = (ch * ROWS + gap * (ROWS - 1)) * 0.30
                local ang = S.seekT * 2.6 - pi * 0.5
                drawMagnifier(nvg, cx0 + cos(ang) * orbitX, cy0 + sin(ang) * orbitY,
                    min(cw, ch) * 0.22, S.magRot, 1)
            else
                drawMagnifier(nvg, S.magX, S.magY, min(cw, ch) * 0.24, S.magRot, alpha)
            end
        end

        -- 探索读条卡
        if S.phase == "seek" then
            local prog = min(1, S.seekT / SEEK_DUR)
            local bw = min(w * 0.56, 200)
            local bh = 42
            local bx, by = x + (w - bw) * 0.5, y + h * 0.5 - bh * 0.5
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, bx, by, bw, bh, 7)
            nvgFillColor(nvg, nvgRGBA(8, 11, 20, 216))
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, bx, by, bw, bh, 7)
            nvgStrokeWidth(nvg, 1.2)
            nvgStrokeColor(nvg, nvgRGBA(96, 140, 210, 150))
            nvgStroke(nvg)
            setFont(nvg, 11, { 226, 234, 246 }, 245)
            nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
            nvgText(nvg, bx + 12, by + 12, "探索深渊…", nil)
            setFont(nvg, 10, { 200, 214, 232 }, 235)
            nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
            nvgText(nvg, bx + bw - 12, by + 12, string.format("%d%%", floor(prog * 100 + 0.5)), nil)
            local px, py = bx + 12, by + 26
            local pw, ph = bw - 24, 7
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, px, py, pw, ph, 3.5)
            nvgFillColor(nvg, nvgRGBA(255, 255, 255, 26))
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, px, py, max(3, pw * prog), ph, 3.5)
            nvgFillPaint(nvg, nvgLinearGradient(nvg, px, py, px + pw, py,
                nvgRGBA(96, 190, 255, 235), nvgRGBA(190, 230, 255, 255)))
            nvgFill(nvg)
        end

        -- 扫完提示
        if S.phase == "reveal" then
            local col = TIER_COL[S.mainTier] or TIER_COL.gray
            local pw = min(w * 0.62, 220)
            local px, py = x + (w - pw) * 0.5, y + h - 32
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, px, py, pw, 25, 6)
            nvgFillPaint(nvg, nvgLinearGradient(nvg, px, py, px, py + 25,
                nvgRGBA(col[1], col[2], col[3], 60), nvgRGBA(10, 13, 20, 220)))
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, px, py, pw, 25, 6)
            nvgStrokeWidth(nvg, 1.1)
            nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 210))
            nvgStroke(nvg)
            setFont(nvg, 11.5, col, 250)
            nvgText(nvg, x + w * 0.5, py + 12, "搬空了 · 点击收下", nil)
        end
    end

    for _, sp in ipairs(S.sparks) do
        local a = 1 - sp.t / sp.life
        nvgBeginPath(nvg)
        nvgCircle(nvg, sp.x, sp.y, sp.r * (0.5 + a * 0.5))
        nvgFillColor(nvg, nvgRGBA(sp.col[1], sp.col[2], sp.col[3], floor(255 * a)))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

return DungeonLoot
