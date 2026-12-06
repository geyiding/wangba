-- ============================================================================
-- LootDropOverlay: 脱离显示器屏幕束缚的居中大爆装庆贺卡片 + 自动缩飞入金币动画
--   * 0 按钮免点击：屏幕中央弹出正式九宫格金框大爆装卡片展示 1.0 秒，
--     随后平滑缩小并按二次贝塞尔弧线飞向「金币/资产区」，最后触发金色波纹
--   * 严禁裸几何紫框：外框与金条完全复用 UITheme.DrawNineSlice("panel" / "btn_gold")
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local LootDropOverlay = {}

local abs = math.abs
local sin = math.sin
local cos = math.cos
local floor = math.floor
local max = math.max
local min = math.min
local pi = math.pi

local POP_DUR  = 0.16
local HOLD_DUR = 1.00
local FLY_DUR  = 0.68
local TOTAL_DUR = POP_DUR + HOLD_DUR + FLY_DUR -- 1.84s

local TIER_RANK = { gray = 1, blue = 2, purple = 3, gold = 4, red = 5 }

local overlay_ = nil
local canvas_ = nil
local active_ = nil
local queue_ = {}
local ripples_ = {}
local targetX_, targetY_ = nil, nil

local function clamp01(v)
    if v < 0 then return 0 end
    if v > 1 then return 1 end
    return v
end

local function easeOutBack(t)
    local c1 = 1.70158
    local c3 = c1 + 1
    local u = t - 1
    return 1 + c3 * u * u * u + c1 * u * u
end

local function bezier2(p0, p1, p2, t)
    local u = 1.0 - t
    return u * u * p0 + 2.0 * u * t * p1 + t * t * p2
end

local function startNextFromQueue()
    if active_ or #queue_ == 0 then return end
    local card = table.remove(queue_, 1)
    card.t = 0
    card.arrived = false
    active_ = card
end

function LootDropOverlay.Enqueue(card)
    if not card or not card.name then return false end
    local rank = TIER_RANK[card.tier or "purple"] or 3
    if not active_ then
        local c = {
            header = card.header or "恭喜通关副本",
            name = card.name,
            icon = card.icon or "Textures/ui_hd/market/mkt_dnf_mythic.png",
            tier = card.tier or "gold",
            estCash = tonumber(card.estCash) or 0,
            subText = card.subText or "",
            color = card.color or { 255, 204, 68 },
            t = 0,
            arrived = false,
        }
        active_ = c
        return true
    end
    -- 队列最多压 1 张，优先保留更高品阶爆装
    if #queue_ == 0 then
        queue_[1] = {
            header = card.header or "恭喜通关副本",
            name = card.name,
            icon = card.icon or "Textures/ui_hd/market/mkt_dnf_mythic.png",
            tier = card.tier or "gold",
            estCash = tonumber(card.estCash) or 0,
            subText = card.subText or "",
            color = card.color or { 255, 204, 68 },
        }
    elseif rank > (TIER_RANK[queue_[1].tier or "purple"] or 3) then
        queue_[1] = {
            header = card.header or "恭喜通关副本",
            name = card.name,
            icon = card.icon or "Textures/ui_hd/market/mkt_dnf_mythic.png",
            tier = card.tier or "gold",
            estCash = tonumber(card.estCash) or 0,
            subText = card.subText or "",
            color = card.color or { 255, 204, 68 },
        }
    end
    return true
end

function LootDropOverlay.Clear()
    active_ = nil
    queue_ = {}
    ripples_ = {}
    if overlay_ then overlay_:SetVisible(false) end
end

function LootDropOverlay.IsActive()
    return active_ ~= nil or #queue_ > 0 or #ripples_ > 0
end

-- QA 截图 / 单测专用预览设置
function LootDropOverlay.ForcePreview(card, elapsedSec, tx, ty)
    active_ = {
        header = (card and card.header) or "恭喜打败【格兰迪领主】",
        name = (card and card.name) or "+13强增幅券",
        icon = (card and card.icon) or "Textures/ui_hd/market/mkt_dnf_mythic.png",
        tier = (card and card.tier) or "gold",
        estCash = (card and tonumber(card.estCash)) or 48.5,
        subText = (card and card.subText) or "+2.4万无色晶块",
        color = (card and card.color) or { 255, 204, 68 },
        t = tonumber(elapsedSec) or 0.55,
        arrived = false,
    }
    queue_ = {}
    if tx and ty then targetX_, targetY_ = tx, ty end
    if overlay_ then overlay_:SetVisible(true) end
end

function LootDropOverlay.Update(dt, tx, ty)
    local step = min(max(dt or 0, 0), 0.05)
    if tx and ty then
        targetX_, targetY_ = tx, ty
    end

    for i = #ripples_, 1, -1 do
        local rp = ripples_[i]
        rp.t = rp.t + step
        if rp.t >= rp.dur then
            table.remove(ripples_, i)
        end
    end

    if active_ then
        active_.t = active_.t + step
        if active_.t >= TOTAL_DUR and not active_.arrived then
            active_.arrived = true
            local rx = targetX_ or 80
            local ry = targetY_ or 440
            ripples_[#ripples_ + 1] = { x = rx, y = ry, t = 0, dur = 0.42 }
            Audio.Play("wb_cash")
            active_ = nil
            startNextFromQueue()
        end
    else
        startNextFromQueue()
    end

    if overlay_ then
        overlay_:SetVisible(LootDropOverlay.IsActive())
    end
end

local LootDropCanvas = UI.Widget:Extend("LootDropOverlayCanvas")
function LootDropCanvas:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

local function drawSunburst(nvg, cx, cy, rMax, t, col, alpha)
    if alpha <= 0.02 then return end
    if nvgGlobalCompositeOperation and NVG_LIGHTER then
        nvgGlobalCompositeOperation(nvg, NVG_LIGHTER)
    end
    -- 柔和径向光晕底座（0内框，通透立绘感）
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, rMax * 0.85)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, 4, rMax * 0.85,
        nvgRGBA(col[1], col[2], col[3], floor(108 * alpha)),
        nvgRGBA(col[1], col[2], col[3], 0)))
    nvgFill(nvg)

    -- 旋转射线
    local rays = 10
    local rot0 = t * 0.55
    for i = 1, rays do
        local a0 = rot0 + (i - 1) * (pi * 2 / rays)
        local span = 0.14
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy)
        nvgLineTo(nvg, cx + cos(a0 - span) * rMax, cy + sin(a0 - span) * rMax)
        nvgLineTo(nvg, cx + cos(a0 + span) * rMax, cy + sin(a0 + span) * rMax)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, 8, rMax,
            nvgRGBA(255, 224, 130, floor(64 * alpha)),
            nvgRGBA(255, 210, 96, 0)))
        nvgFill(nvg)
    end
    if nvgGlobalCompositeOperation then
        nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER or 0)
    end
end

local function drawSparkle(nvg, sx, sy, r, alpha)
    if alpha <= 0.02 then return end
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, sx, sy - r)
    nvgLineTo(nvg, sx + r * 0.28, sy - r * 0.28)
    nvgLineTo(nvg, sx + r, sy)
    nvgLineTo(nvg, sx + r * 0.28, sy + r * 0.28)
    nvgLineTo(nvg, sx, sy + r)
    nvgLineTo(nvg, sx - r * 0.28, sy + r * 0.28)
    nvgLineTo(nvg, sx - r, sy)
    nvgLineTo(nvg, sx - r * 0.28, sy - r * 0.28)
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(255, 240, 165, floor(235 * alpha)))
    nvgFill(nvg)
end

function LootDropCanvas:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 10 or l.h <= 10 then return end

    -- 1. 落地冲击波纹
    for _, rp in ipairs(ripples_) do
        local p = clamp01(rp.t / rp.dur)
        local a = (1 - p) * 210
        nvgBeginPath(nvg)
        nvgCircle(nvg, rp.x, rp.y, 10 + 34 * p)
        nvgStrokeWidth(nvg, 2.8 * (1 - p) + 0.6)
        nvgStrokeColor(nvg, nvgRGBA(255, 214, 92, floor(a)))
        nvgStroke(nvg)
    end

    local card = active_
    if not card then return end

    local t = card.t or 0
    local startCx = l.x + l.w * 0.5
    local startCy = l.y + l.h * 0.43
    local dstX = targetX_ or (l.x + l.w * 0.22)
    local dstY = targetY_ or (l.y + l.h * 0.62)

    local cx, cy = startCx, startCy
    local sc = 1.0
    local alpha = 1.0

    if t < POP_DUR then
        local p = clamp01(t / POP_DUR)
        sc = 0.55 + 0.45 * easeOutBack(p)
        alpha = clamp01(p * 1.6)
    elseif t < (POP_DUR + HOLD_DUR) then
        sc = 1.0 + 0.018 * sin((t - POP_DUR) * 5.2)
        alpha = 1.0
    else
        local p = clamp01((t - POP_DUR - HOLD_DUR) / FLY_DUR)
        local moveE = p * p * (3 - 2 * p)
        local ctrlX = (startCx + dstX) * 0.5 + (dstX >= startCx and 42 or -42)
        local ctrlY = min(startCy, dstY) - 48
        cx = bezier2(startCx, ctrlX, dstX, moveE)
        cy = bezier2(startCy, ctrlY, dstY, moveE)
        sc = max(0.16, 1.0 - 0.84 * (moveE ^ 0.92))
        alpha = (p < 0.72) and 1.0 or clamp01((1.0 - p) / 0.28)
    end

    if alpha <= 0.02 then return end

    local cardW, cardH = 248, 286
    local x0, y0 = -cardW * 0.5, -cardH * 0.5
    local col = card.color or { 255, 204, 68 }

    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)
    nvgScale(nvg, sc, sc)

    -- A. 正式项目金边毛玻璃面板外框
    UITheme.DrawNineSlice(nvg, "panel", x0, y0, cardW, cardH, nil, alpha, { accent = "gold" })

    -- 内侧细 champagne 金线框边（呼应概念图）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x0 + 6, y0 + 6, cardW - 12, cardH - 12, 10)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(248, 210, 118, floor(150 * alpha)))
    nvgStroke(nvg)

    -- B. 顶部金色胜利丝带条（「恭喜打败【xxx】」）
    local ribW, ribH = cardW - 18, 30
    local ribX, ribY = -ribW * 0.5, y0 + 11
    UITheme.DrawNineSlice(nvg, "btn_gold", ribX, ribY, ribW, ribH, nil, alpha)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFontSize(nvg, 13.5)
    nvgFillColor(nvg, nvgRGBA(44, 24, 6, floor(250 * alpha)))
    nvgSave(nvg)
    nvgIntersectScissor(nvg, ribX + 6, ribY, ribW - 12, ribH)
    nvgText(nvg, 0, ribY + ribH * 0.5, card.header or "恭喜通关副本", nil)
    nvgRestore(nvg)

    -- C. 中部无框超大核心掉落主图（126×126，占卡片视觉焦点 > 45%，0 内框）
    local artCy = -22
    drawSunburst(nvg, 0, artCy, 94, t, col, alpha)
    local artSz = 126
    UITheme.DrawImageFit(nvg, card.icon, -artSz * 0.5, artCy - artSz * 0.5, artSz, artSz, alpha, "contain")

    -- 四周闪烁星芒点缀
    drawSparkle(nvg, -64, artCy - 36, 6.5, alpha * (0.6 + 0.4 * abs(sin(t * 7))))
    drawSparkle(nvg,  66, artCy - 24, 5.5, alpha * (0.6 + 0.4 * abs(sin(t * 7 + 1.4))))
    drawSparkle(nvg, -54, artCy + 42, 5.0, alpha * (0.6 + 0.4 * abs(sin(t * 7 + 2.5))))
    drawSparkle(nvg,  60, artCy + 38, 6.0, alpha * (0.6 + 0.4 * abs(sin(t * 7 + 3.6))))

    -- D. 物品大名称 + 金色「约合 ¥xx.x」价签胶囊 + 晶块数量（底部无任何确认键）
    local nameY = y0 + 196
    nvgFontSize(nvg, 19)
    nvgFillColor(nvg, nvgRGBA(0, 0, 0, floor(150 * alpha)))
    nvgText(nvg, 0, nameY + 1.5, card.name or "稀世战利品", nil)
    nvgFillColor(nvg, nvgRGBA(255, 250, 236, floor(255 * alpha)))
    nvgText(nvg, 0, nameY, card.name or "稀世战利品", nil)

    local estCash = tonumber(card.estCash) or 0
    local valText = (estCash >= 100)
        and string.format("约合 ¥%.0f", estCash)
        or string.format("约合 ¥%.1f", max(0.5, estCash))
    local valW, valH = 154, 34
    local valX, valY = -valW * 0.5, y0 + 216
    UITheme.DrawNineSlice(nvg, "btn_gold", valX, valY, valW, valH, nil, alpha)

    nvgFontSize(nvg, 16)
    nvgFillColor(nvg, nvgRGBA(44, 24, 6, floor(255 * alpha)))
    nvgText(nvg, 0, valY + valH * 0.5, valText, nil)

    if card.subText and card.subText ~= "" then
        nvgFontSize(nvg, 12)
        nvgFillColor(nvg, nvgRGBA(118, 228, 255, floor(245 * alpha)))
        nvgText(nvg, 0, y0 + 266, card.subText, nil)
    end

    nvgRestore(nvg)
end

function LootDropOverlay.Build()
    canvas_ = LootDropCanvas {}
    overlay_ = UI.Panel {
        position = "absolute",
        left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 92,
        pointerEvents = "none",
        backgroundColor = UITheme.C.transparent,
        children = { canvas_ },
    }
    overlay_:SetVisible(false)
    return overlay_
end

return LootDropOverlay
