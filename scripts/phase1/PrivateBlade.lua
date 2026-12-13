-- ============================================================================
-- PrivateBlade: 《一刀999·贪玩》亲自砍 Boss（传奇式技能连招）
--   同一块画布内完成：挑技能 → 蓄力读条 → 斩击结算 → 收下
--   * 底部是 4 格技能盘（烈火剑法 / 逐日剑法 / 开天斩 / 施毒术），各有品质与蓄力时长
--   * 选中的技能先走一段蓄力读条（剑气聚拢），读完才结算伤害与掉落
--   * 伤害数字、品质色、刀光弧线全部按搜刮那套标准绘制
-- ============================================================================
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local PrivateBlade = {}

local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi
local TAU = pi * 2

local TIER_COL = {
    gray   = { 176, 188, 206 },
    blue   = {  96, 190, 255 },
    purple = { 210, 130, 255 },
    gold   = { 255, 206,  84 },
    red    = { 255,  86,  96 },
}
PrivateBlade.TIER_COL = TIER_COL

-- 技能盘：品质越高蓄力越久、加成越高
---@class BladeSkill
---@field key string
---@field name string
---@field tier string
---@field charge number   蓄力秒数
---@field bonus integer   掉落档位加成
---@field art string      程序化图形名
---@type BladeSkill[]
local SKILLS = {
    { key = "fire",  name = "烈火剑法", tier = "blue",   charge = 1.5, bonus = 0, art = "fire" },
    { key = "sun",   name = "逐日剑法", tier = "purple", charge = 2.0, bonus = 1, art = "sun" },
    { key = "sky",   name = "开天斩",   tier = "gold",   charge = 2.6, bonus = 2, art = "sky" },
    { key = "poison", name = "施毒术",  tier = "gray",   charge = 1.2, bonus = 0, art = "poison" },
}
PrivateBlade.SKILLS = SKILLS

---@class BladeState
---@field phase string          idle | charge | reveal
---@field skillIdx integer
---@field chargeT number
---@field chargeDur number
---@field hp number             0~1
---@field hitT number
---@field dmg number
---@field dmgTier string
---@field sparks table[]
---@field onSettle (fun(skill: BladeSkill): string|nil)|nil
---@field onRefresh (fun())|nil
local S = {
    phase = "idle",
    skillIdx = 1,
    chargeT = 0,
    chargeDur = 2.0,
    hp = 1.0,
    hitT = 0,
    dmg = 0,
    dmgTier = "gray",
    sparks = {},
    onSettle = nil,
    onRefresh = nil,
}

function PrivateBlade.Reset()
    S.phase = "idle"
    S.skillIdx = 1
    S.chargeT = 0
    S.hp = 1.0
    S.hitT = 0
    S.dmg = 0
    S.sparks = {}
end

function PrivateBlade.GetState()
    return S
end

function PrivateBlade.SetCallbacks(onSettle, onRefresh)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
end

local function refresh()
    if S.onRefresh then S.onRefresh() end
end

--- 点第 idx 格技能：进入蓄力
function PrivateBlade.PickSkill(idx)
    if S.phase ~= "idle" then return false end
    local sk = SKILLS[idx]
    if not sk then return false end
    S.skillIdx = idx
    S.phase = "charge"
    S.chargeT = 0
    S.chargeDur = sk.charge
    Audio.Play("wb_click")
    refresh()
    return true
end

--- 蓄力读完：结算伤害与掉落
function PrivateBlade.Resolve()
    if S.phase ~= "charge" then return false end
    local sk = SKILLS[S.skillIdx]
    local tier = S.onSettle and S.onSettle(sk) or nil
    if not tier then
        S.phase = "idle"
        S.chargeT = 0
        refresh()
        return false
    end
    -- 伤害量随品质放大，数字上也要有「一刀999」的爽感
    local base = { gray = 999, blue = 9999, purple = 99999, gold = 999999, red = 9999999 }
    S.dmg = base[tier] or 999
    S.dmgTier = tier
    S.hp = max(0, S.hp - (sk.bonus >= 2 and 1.0 or 0.45))
    S.hitT = 0.45
    S.phase = "reveal"
    S.sparks = {}
    Audio.Play((tier == "red" or tier == "gold") and "wb_bigdrop" or "wb_cash")
    refresh()
    return true
end

--- 收下：回技能盘（Boss 没死就继续，死了重置）
function PrivateBlade.Collect()
    if S.phase ~= "reveal" then return false end
    S.phase = "idle"
    S.chargeT = 0
    if S.hp <= 0 then
        S.hp = 1.0
    end
    Audio.Play("wb_click")
    refresh()
    return true
end

--- 画布点击：技能盘区域选技能，其余按当前阶段推进
function PrivateBlade.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "idle" then
        local rx, ry, rw, rh = PrivateBlade.SkillRect(x, y, w, h)
        if wx >= rx and wx <= rx + rw and wy >= ry and wy <= ry + rh then
            local i = floor((wx - rx) / rw * #SKILLS) + 1
            return PrivateBlade.PickSkill(min(#SKILLS, max(1, i)))
        end
        return false
    end
    if S.phase == "reveal" then
        return PrivateBlade.Collect()
    end
    return false
end

function PrivateBlade.PrimaryAction()
    if S.phase == "idle" then
        return PrivateBlade.PickSkill(S.skillIdx)
    elseif S.phase == "reveal" then
        return PrivateBlade.Collect()
    end
    return false
end

--- 技能盘区域（画布底部）
function PrivateBlade.SkillRect(x, y, w, h)
    local rh = min(h * 0.26, 52)
    return x + w * 0.06, y + h - rh - 8, w * 0.88, rh
end

-- ---------------------------------------------------------------------------
-- 更新
-- ---------------------------------------------------------------------------
local function spawnSparks(cx, cy, tier, cnt)
    local col = TIER_COL[tier] or TIER_COL.gray
    for i = 1, cnt do
        local a = (i / cnt) * TAU + (i % 3) * 0.4
        local sp = 60 + (i % 5) * 28
        S.sparks[#S.sparks + 1] = {
            x = cx, y = cy,
            vx = cos(a) * sp, vy = sin(a) * sp - 30,
            t = 0, life = 0.4 + (i % 4) * 0.08,
            col = col, r = 1.4 + (i % 3) * 0.6,
        }
    end
end

function PrivateBlade.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.hitT > 0 then S.hitT = max(0, S.hitT - step) end
    for i = #S.sparks, 1, -1 do
        local sp = S.sparks[i]
        sp.t = sp.t + step
        if sp.t >= sp.life then
            table.remove(S.sparks, i)
        else
            sp.x = sp.x + sp.vx * step
            sp.y = sp.y + sp.vy * step
            sp.vy = sp.vy + 180 * step
        end
    end
    if S.phase == "charge" then
        S.chargeT = S.chargeT + step
        if S.chargeT >= S.chargeDur then
            local view = S.view
            if view then spawnSparks(view.x + view.w * 0.62, view.y + view.h * 0.46, S.dmgTier, 18) end
            PrivateBlade.Resolve()
        end
    end
end

-- ---------------------------------------------------------------------------
-- 程序化绘制
-- ---------------------------------------------------------------------------
local function setFont(nvg, size, col, a)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, size)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], a == nil and 255 or a))
end

--- 技能图标：全部矢量绘制，按 art 区分
local function drawSkillArt(nvg, art, cx, cy, s, col, a)
    local lite = { min(255, col[1] * 1.35), min(255, col[2] * 1.35), min(255, col[3] * 1.35) }
    nvgLineCap(nvg, NVG_ROUND)
    nvgLineJoin(nvg, NVG_ROUND)
    if art == "fire" then
        -- 烈火：剑身 + 环绕火焰
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.16, cy + s * 0.52)
        nvgLineTo(nvg, cx - s * 0.10, cy - s * 0.40)
        nvgLineTo(nvg, cx, cy - s * 0.60)
        nvgLineTo(nvg, cx + s * 0.10, cy - s * 0.40)
        nvgLineTo(nvg, cx + s * 0.16, cy + s * 0.52)
        nvgClosePath(nvg)
        nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], a))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.46, cy + s * 0.56)
        nvgLineTo(nvg, cx + s * 0.46, cy + s * 0.56)
        nvgStrokeWidth(nvg, s * 0.14)
        nvgStrokeColor(nvg, nvgRGBA(lite[1], lite[2], lite[3], a))
        nvgStroke(nvg)
        for k = -1, 1 do
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, cx + k * s * 0.26, cy - s * 0.20)
            nvgQuadTo(nvg, cx + k * s * 0.42, cy - s * 0.46, cx + k * s * 0.18, cy - s * 0.62)
            nvgStrokeWidth(nvg, s * 0.09)
            nvgStrokeColor(nvg, nvgRGBA(255, 150, 60, floor(a * 0.9)))
            nvgStroke(nvg)
        end
    elseif art == "sun" then
        -- 逐日：太阳 + 放射
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, s * 0.34)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, s * 0.05, s * 0.34,
            nvgRGBA(255, 250, 220, a), nvgRGBA(col[1], col[2], col[3], a)))
        nvgFill(nvg)
        for i = 0, 7 do
            local ang = i / 8 * TAU
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, cx + cos(ang) * s * 0.44, cy + sin(ang) * s * 0.44)
            nvgLineTo(nvg, cx + cos(ang) * s * 0.66, cy + sin(ang) * s * 0.66)
            nvgStrokeWidth(nvg, s * 0.10)
            nvgStrokeColor(nvg, nvgRGBA(lite[1], lite[2], lite[3], a))
            nvgStroke(nvg)
        end
    elseif art == "sky" then
        -- 开天斩：竖劈剑气
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy - s * 0.68)
        nvgLineTo(nvg, cx + s * 0.20, cy + s * 0.10)
        nvgLineTo(nvg, cx, cy + s * 0.68)
        nvgLineTo(nvg, cx - s * 0.20, cy + s * 0.10)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - s * 0.68, cx, cy + s * 0.68,
            nvgRGBA(255, 250, 210, a), nvgRGBA(col[1], col[2], col[3], floor(a * 0.6))))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.52, cy)
        nvgLineTo(nvg, cx + s * 0.52, cy)
        nvgStrokeWidth(nvg, s * 0.12)
        nvgStrokeColor(nvg, nvgRGBA(lite[1], lite[2], lite[3], a))
        nvgStroke(nvg)
    else
        -- 施毒：毒瓶
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.30, cy - s * 0.16, s * 0.60, s * 0.62, s * 0.12)
        nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(a * 0.9)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.12, cy - s * 0.46, s * 0.24, s * 0.32, s * 0.05)
        nvgFillColor(nvg, nvgRGBA(lite[1], lite[2], lite[3], a))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx - s * 0.10, cy + s * 0.14, s * 0.09)
        nvgCircle(nvg, cx + s * 0.14, cy + s * 0.28, s * 0.06)
        nvgFillColor(nvg, nvgRGBA(220, 255, 160, a))
        nvgFill(nvg)
    end
end

--- 技能盘
local function drawSkillBar(nvg, x, y, w, h, t)
    local rx, ry, rw, rh = PrivateBlade.SkillRect(x, y, w, h)
    local gap = 5
    local cw = (rw - gap * (#SKILLS - 1)) / #SKILLS

    for i, sk in ipairs(SKILLS) do
        local col = TIER_COL[sk.tier] or TIER_COL.gray
        local sx = rx + (i - 1) * (cw + gap)
        local sel = (i == S.skillIdx)
        local pulse = 0.5 + 0.5 * sin(t * 4 + i)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, ry, cw, rh, 5)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, ry, sx, ry + rh,
            nvgRGBA(col[1], col[2], col[3], sel and 70 or 34),
            nvgRGBA(12, 14, 20, 240)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, ry, cw, rh, 5)
        nvgStrokeWidth(nvg, sel and 2 or 1.1)
        nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], sel and (200 + pulse * 55) or 110))
        nvgStroke(nvg)

        drawSkillArt(nvg, sk.art, sx + cw * 0.5, ry + rh * 0.42, min(cw, rh) * 0.46, col, 255)
        setFont(nvg, max(8, min(10.5, cw * 0.24)), sel and col or { 190, 200, 216 }, sel and 255 or 200)
        nvgText(nvg, sx + cw * 0.5, ry + rh - 9, sk.name, nil)
    end
end

--- 蓄力：剑气向角色聚拢 + 环形读条
local function drawCharging(nvg, x, y, w, h, t)
    local sk = SKILLS[S.skillIdx]
    local col = TIER_COL[sk.tier] or TIER_COL.gray
    local prog = min(1, S.chargeT / S.chargeDur)
    -- 蓄力环整体上移，给底部技能盘留出净空
    local hx, hy = x + w * 0.30, y + h * 0.30
    local ex, ey = x + w * 0.72, y + h * 0.34

    -- 剑气从四周聚向主角
    for i = 1, 12 do
        local ang = i / 12 * TAU + t * 1.4
        local dist = (1 - prog) * min(w, h) * 0.42 + 8
        local px, py = hx + cos(ang) * dist, hy + sin(ang) * dist * 0.8
        nvgBeginPath(nvg)
        nvgCircle(nvg, px, py, 1.6 + prog * 1.6)
        nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(140 + prog * 110)))
        nvgFill(nvg)
    end

    -- 环形蓄力条
    local rr = min(w * 0.22, h * 0.30)
    nvgBeginPath(nvg)
    nvgCircle(nvg, hx, hy, rr)
    nvgStrokeWidth(nvg, 5)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 26))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgArc(nvg, hx, hy, rr, -pi * 0.5, -pi * 0.5 + TAU * prog, NVG_CW)
    nvgStrokeWidth(nvg, 5)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 245))
    nvgStroke(nvg)

    -- 蓄力光核
    nvgBeginPath(nvg)
    nvgCircle(nvg, hx, hy, rr * 0.72)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, hx, hy, 2, rr * 0.72,
        nvgRGBA(col[1], col[2], col[3], floor(60 + prog * 130)), nvgRGBA(col[1], col[2], col[3], 0)))
    nvgFill(nvg)

    drawSkillArt(nvg, sk.art, hx, hy, rr * 0.85, col, 255)

    -- 文案放环右侧的空地：顶部被画布边框吃掉，环下方要留给技能盘
    setFont(nvg, 11.5, col, 250)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, ex - 44, ey - 34,
        sk.name .. " 蓄力中", nil)
    setFont(nvg, 18, { 255, 236, 150 }, 255)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, ex - 44, ey - 12, string.format("%d%%", floor(prog * 100 + 0.5)), nil)
    -- 敌人
    setFont(nvg, 10.5, { 220, 226, 238 }, 230)
    nvgText(nvg, ex, ey + 46, "魔龙教主", nil)
end

--- 结算：刀光弧线 + 伤害数字
local function drawReveal(nvg, x, y, w, h, t)
    local col = TIER_COL[S.dmgTier] or TIER_COL.gray
    local p = 1 - (S.hitT / 0.45)
    local hx, hy = x + w * 0.34, y + h * 0.44
    local ex, ey = x + w * 0.66, y + h * 0.44

    -- 刀光弧线
    nvgBeginPath(nvg)
    nvgArc(nvg, hx + 20, hy, min(w, h) * (0.20 + p * 0.16), -1.2 + p * 0.6, 0.9 + p * 0.6, NVG_CW)
    nvgStrokeWidth(nvg, max(1, 8 * (1 - p)))
    nvgStrokeColor(nvg, nvgRGBA(255, 244, 190, floor(240 * (1 - p))))
    nvgStroke(nvg)

    -- 伤害数字
    local rise = p * 34
    setFont(nvg, 26 + (1 - p) * 6, { 255, 236, 120 }, floor(255 * (1 - p * 0.3)))
    nvgText(nvg, ex, ey - 30 - rise, "-" .. tostring(S.dmg), nil)
    setFont(nvg, 10.5, col, floor(220 * (1 - p)))
    nvgText(nvg, ex, ey - 6 - rise, SKILLS[S.skillIdx].name, nil)

    -- Boss 血条
    local bw, bh = w * 0.46, 9
    local bx, by = x + (w - bw) * 0.5, y + h * 0.12
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, by, bw, bh, 4.5)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 24))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, by, max(3, bw * S.hp), bh, 4.5)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, bx, by, bx + bw, by,
        nvgRGBA(246, 114, 118, 245), nvgRGBA(255, 196, 84, 245)))
    nvgFill(nvg)
    setFont(nvg, 9.5, { 220, 226, 238 }, 220)
    nvgText(nvg, x + w * 0.5, by - 10, string.format("魔龙教主 %.0f%%", S.hp * 100), nil)

    if S.hitT <= 0 then
        local pw = min(w * 0.58, 210)
        local px, py = x + (w - pw) * 0.5, y + h - 34
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, px, py, pw, 26, 6)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, px, py, px, py + 26,
            nvgRGBA(col[1], col[2], col[3], 60), nvgRGBA(10, 13, 20, 220)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, px, py, pw, 26, 6)
        nvgStrokeWidth(nvg, 1.1)
        nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 210))
        nvgStroke(nvg)
        setFont(nvg, 11.5, col, 250)
        nvgText(nvg, x + w * 0.5, py + 13, "点击收下战利品", nil)
    end
end

function PrivateBlade.Render(nvg, x, y, w, h, t)
    S.view = { x = x, y = y, w = w, h = h }
    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    -- 战场底色：熔岩地宫
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(44, 20, 16, 255), nvgRGBA(14, 8, 8, 255)))
    nvgFill(nvg)
    -- 地面砖缝
    nvgBeginPath(nvg)
    local gt = 30
    for i = 0, floor(w / gt) + 1 do
        nvgMoveTo(nvg, x + i * gt, y + h * 0.55)
        nvgLineTo(nvg, x + i * gt + 18, y + h)
    end
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(255, 140, 70, 16))
    nvgStroke(nvg)
    -- 熔岩辉光
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h * 0.6, w, h * 0.4)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h, x, y + h * 0.6,
        nvgRGBA(255, 120, 40, 46), nvgRGBA(255, 120, 40, 0)))
    nvgFill(nvg)

    if S.phase == "idle" then
        -- 主角与 Boss 对峙
        local hx, hy = x + w * 0.28, y + h * 0.42
        local ex, ey = x + w * 0.70, y + h * 0.42
        local bobA = abs(sin(t * 3.4)) * 3
        local bobB = abs(cos(t * 2.8)) * 4
        nvgBeginPath(nvg)
        nvgEllipse(nvg, hx, hy + 34, 22, 7)
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, 110))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgEllipse(nvg, ex, ey + 38, 30, 9)
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, 130))
        nvgFill(nvg)
        -- 主角：战神剪影（金甲）
        nvgBeginPath(nvg)
        nvgCircle(nvg, hx, hy - 20 - bobA, 11)
        nvgFillColor(nvg, nvgRGBA(246, 206, 86, 255))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, hx - 15, hy - 8 - bobA, 30, 40, 8)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, hx, hy - 8 - bobA, hx, hy + 32 - bobA,
            nvgRGBA(255, 226, 130, 255), nvgRGBA(150, 96, 24, 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, hx + 16, hy - 6 - bobA)
        nvgLineTo(nvg, hx + 44, hy - 34 - bobA)
        nvgStrokeWidth(nvg, 4)
        nvgStrokeColor(nvg, nvgRGBA(255, 246, 210, 255))
        nvgStroke(nvg)
        -- Boss：魔龙（赤红）
        nvgBeginPath(nvg)
        nvgCircle(nvg, ex, ey - 26 - bobB, 17)
        nvgFillColor(nvg, nvgRGBA(220, 60, 50, 255))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, ex - 24, ey - 10 - bobB, 48, 52, 10)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, ex, ey - 10 - bobB, ex, ey + 42 - bobB,
            nvgRGBA(160, 40, 34, 255), nvgRGBA(60, 14, 12, 255)))
        nvgFill(nvg)
        for k = -1, 1, 2 do
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, ex + k * 14, ey - 40 - bobB)
            nvgLineTo(nvg, ex + k * 26, ey - 62 - bobB)
            nvgStrokeWidth(nvg, 5)
            nvgStrokeColor(nvg, nvgRGBA(255, 180, 90, 255))
            nvgStroke(nvg)
        end
        setFont(nvg, 10.5, { 255, 226, 160 }, 240)
        nvgText(nvg, hx, hy + 52, "战神", nil)
        setFont(nvg, 10.5, { 255, 150, 130 }, 240)
        nvgText(nvg, ex, ey + 58, "魔龙教主", nil)

        -- Boss 血条
        local bw, bh = w * 0.46, 9
        local bx, by = x + (w - bw) * 0.5, y + h * 0.1
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, by, bw, bh, 4.5)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 24))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, by, max(3, bw * S.hp), bh, 4.5)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, bx, by, bx + bw, by,
            nvgRGBA(246, 114, 118, 245), nvgRGBA(255, 196, 84, 245)))
        nvgFill(nvg)
        setFont(nvg, 9.5, { 230, 210, 200 }, 220)
        nvgText(nvg, x + w * 0.5, by - 10, string.format("魔龙教主 %.0f%%", S.hp * 100), nil)

        drawSkillBar(nvg, x, y, w, h, t)
    elseif S.phase == "charge" then
        drawCharging(nvg, x, y, w, h, t)
        drawSkillBar(nvg, x, y, w, h, t)
    else
        drawReveal(nvg, x, y, w, h, t)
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

return PrivateBlade
