-- ============================================================================
-- LootDropOverlay: 脱离显示器屏幕束缚的居中大爆装庆贺卡片 + 自动缩飞入金币动画
--   * 0 按钮免点击：屏幕中央弹出正式九宫格大爆装卡片展示，随后平滑飞向金币/资产区
--   * 三档价值差异化光效与音效：
--       1档(普通紫 <¥35)：青紫柔光 + 6道微光射线 + 轻快音效(wb_cash)
--       2档(高阶金 ¥35-149)：鎏金边框 + 10道金芒星辉 + 清脆大掉(wb_bigdrop)
--       3档(天价大红 >=¥150)：双层绯金星芒 + 全屏冲击光环 + 24颗金红礼花 + 彗星尾迹 + 史诗神装音(wb_mythic)
--   * SetSuppressed(bool)：当其他全屏/二级弹窗打开时自动避让隐藏，绝不互相遮挡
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

local TIER_TIMINGS = {
    [1] = { pop = 0.14, hold = 0.72, fly = 0.62 }, -- 1.48s 轻快
    [2] = { pop = 0.16, hold = 1.00, fly = 0.68 }, -- 1.84s 标准
    [3] = { pop = 0.18, hold = 1.28, fly = 0.74 }, -- 2.20s 天价史诗
}

local TIER_RANK = { gray = 1, blue = 2, purple = 3, gold = 4, red = 5 }

local overlay_ = nil
local canvas_ = nil
local active_ = nil
local queue_ = {}
local ripples_ = {}
local targetX_, targetY_ = nil, nil
local suppressed_ = false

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

function LootDropOverlay.ClassifyTierLevel(tier, estCash)
    local val = tonumber(estCash) or 0
    if tier == "red" or val >= 150 then
        return 3
    elseif tier == "gold" or val >= 35 then
        return 2
    end
    return 1
end

local function normalizeCard(card)
    local est = tonumber(card.estCash) or 0
    local tl = card.tierLevel or LootDropOverlay.ClassifyTierLevel(card.tier or "gold", est)
    local tm = TIER_TIMINGS[tl] or TIER_TIMINGS[2]
    return {
        header = card.header or "恭喜通关副本",
        name = card.name,
        icon = card.icon or "Textures/ui_hd/market/mkt_dnf_mythic.png",
        tier = card.tier or "gold",
        tierLevel = tl,
        popDur = tm.pop,
        holdDur = tm.hold,
        flyDur = tm.fly,
        totalDur = tm.pop + tm.hold + tm.fly,
        estCash = est,
        subText = card.subText or "",
        color = card.color or (tl == 3 and { 255, 118, 92 } or (tl == 2 and { 255, 204, 68 } or { 166, 138, 255 })),
        t = 0,
        arrived = false,
    }
end

local function startNextFromQueue()
    if active_ or #queue_ == 0 then return end
    local card = table.remove(queue_, 1)
    card.t = 0
    card.arrived = false
    active_ = card
end

function LootDropOverlay.SetSuppressed(flag)
    suppressed_ = (flag == true)
    if overlay_ and suppressed_ then
        overlay_:SetVisible(false)
    end
end

function LootDropOverlay.IsSuppressed()
    return suppressed_
end

function LootDropOverlay.Enqueue(card)
    if not card or not card.name then return false end
    local norm = normalizeCard(card)
    local rank = TIER_RANK[norm.tier] or 3
    if not active_ then
        active_ = norm
        return true
    end
    -- 队列最多压 1 张，优先保留更高品阶爆装
    if #queue_ == 0 then
        queue_[1] = norm
    elseif rank > (TIER_RANK[queue_[1].tier or "purple"] or 3)
        or (norm.tierLevel or 1) > (queue_[1].tierLevel or 1) then
        queue_[1] = norm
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
    local norm = normalizeCard({
        header = (card and card.header) or "恭喜打败【格兰迪领主】",
        name = (card and card.name) or "+13强增幅券",
        icon = (card and card.icon) or "Textures/ui_hd/market/mkt_dnf_mythic.png",
        tier = (card and card.tier) or "gold",
        tierLevel = card and card.tierLevel,
        estCash = (card and tonumber(card.estCash)) or 48.5,
        subText = (card and card.subText) or "+2.4万无色晶块",
        color = card and card.color,
    })
    norm.t = tonumber(elapsedSec) or 0.55
    active_ = norm
    queue_ = {}
    suppressed_ = false
    if tx and ty then targetX_, targetY_ = tx, ty end
    if overlay_ then overlay_:SetVisible(true) end
end

function LootDropOverlay.Update(dt, tx, ty)
    local step = min(max(dt or 0, 0), 0.05)
    if tx and ty then
        targetX_, targetY_ = tx, ty
    end

    if suppressed_ then
        if overlay_ then overlay_:SetVisible(false) end
        return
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
        if active_.t >= (active_.totalDur or 1.84) and not active_.arrived then
            active_.arrived = true
            local rx = targetX_ or 80
            local ry = targetY_ or 440
            local tl = active_.tierLevel or 2
            ripples_[#ripples_ + 1] = {
                x = rx, y = ry, t = 0,
                dur = (tl >= 3) and 0.62 or 0.42,
                tierLevel = tl,
            }
            Audio.Play(tl >= 3 and "wb_bigdrop" or "wb_cash")
            active_ = nil
            startNextFromQueue()
        end
    else
        startNextFromQueue()
    end

    if overlay_ then
        overlay_:SetVisible(LootDropOverlay.IsActive() and not suppressed_)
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

local function drawSunburst(nvg, cx, cy, rMax, t, col, alpha, tierLevel)
    if alpha <= 0.02 then return end
    if nvgGlobalCompositeOperation and NVG_LIGHTER then
        nvgGlobalCompositeOperation(nvg, NVG_LIGHTER)
    end
    local haloAlpha = (tierLevel >= 3) and 146 or ((tierLevel == 2) and 108 or 78)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, rMax * 0.90)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, 4, rMax * 0.90,
        nvgRGBA(col[1], col[2], col[3], floor(haloAlpha * alpha)),
        nvgRGBA(col[1], col[2], col[3], 0)))
    nvgFill(nvg)

    local rays = (tierLevel >= 3) and 16 or ((tierLevel == 2) and 10 or 6)
    local rot0 = t * ((tierLevel >= 3) and 0.72 or 0.55)
    local raySpan = (tierLevel >= 3) and 0.11 or 0.14
    local rayAlpha = (tierLevel >= 3) and 92 or ((tierLevel == 2) and 64 or 42)
    for i = 1, rays do
        local a0 = rot0 + (i - 1) * (pi * 2 / rays)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy)
        nvgLineTo(nvg, cx + cos(a0 - raySpan) * rMax, cy + sin(a0 - raySpan) * rMax)
        nvgLineTo(nvg, cx + cos(a0 + raySpan) * rMax, cy + sin(a0 + raySpan) * rMax)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, 6, rMax,
            nvgRGBA(255, tierLevel >= 3 and 212 or 224, tierLevel >= 3 and 112 or 130, floor(rayAlpha * alpha)),
            nvgRGBA(255, 200, 92, 0)))
        nvgFill(nvg)
    end

    -- 3档天价大红神装：反向次级绯金射线层 + 内外爆裂环
    if tierLevel >= 3 then
        local rot1 = -t * 0.48
        for i = 1, 8 do
            local a1 = rot1 + (i - 1) * (pi * 2 / 8)
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, cx, cy)
            nvgLineTo(nvg, cx + cos(a1 - 0.08) * (rMax * 1.15), cy + sin(a1 - 0.08) * (rMax * 1.15))
            nvgLineTo(nvg, cx + cos(a1 + 0.08) * (rMax * 1.15), cy + sin(a1 + 0.08) * (rMax * 1.15))
            nvgClosePath(nvg)
            nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, 10, rMax * 1.15,
                nvgRGBA(255, 118, 96, floor(68 * alpha)),
                nvgRGBA(255, 92, 72, 0)))
            nvgFill(nvg)
        end
    end

    if nvgGlobalCompositeOperation then
        nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER or 0)
    end
end

local function drawSparkle(nvg, sx, sy, r, alpha, col)
    if alpha <= 0.02 then return end
    local c = col or { 255, 240, 165 }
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
    nvgFillColor(nvg, nvgRGBA(c[1], c[2], c[3], floor(235 * alpha)))
    nvgFill(nvg)
end

function LootDropCanvas:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 10 or l.h <= 10 or suppressed_ then return end

    -- 1. 落地冲击波纹（天价大红神装双圈波纹）
    for _, rp in ipairs(ripples_) do
        local p = clamp01(rp.t / rp.dur)
        local a = (1 - p) * 215
        nvgBeginPath(nvg)
        nvgCircle(nvg, rp.x, rp.y, 10 + 38 * p)
        nvgStrokeWidth(nvg, 2.8 * (1 - p) + 0.6)
        nvgStrokeColor(nvg, nvgRGBA(255, 214, 92, floor(a)))
        nvgStroke(nvg)
        if (rp.tierLevel or 1) >= 3 then
            nvgBeginPath(nvg)
            nvgCircle(nvg, rp.x, rp.y, 18 + 52 * p)
            nvgStrokeWidth(nvg, 2.0 * (1 - p) + 0.4)
            nvgStrokeColor(nvg, nvgRGBA(255, 118, 92, floor(a * 0.85)))
            nvgStroke(nvg)
        end
    end

    local card = active_
    if not card then return end

    local t = card.t or 0
    local tl = card.tierLevel or 2
    local popD = card.popDur or 0.16
    local holdD = card.holdDur or 1.00
    local flyD = card.flyDur or 0.68

    local startCx = l.x + l.w * 0.5
    local startCy = l.y + l.h * 0.43
    local dstX = targetX_ or (l.x + l.w * 0.22)
    local dstY = targetY_ or (l.y + l.h * 0.62)

    local cx, cy = startCx, startCy
    local sc = 1.0
    local alpha = 1.0
    local isFlying = false
    local flyP = 0

    if t < popD then
        local p = clamp01(t / popD)
        sc = 0.52 + 0.48 * easeOutBack(p)
        alpha = clamp01(p * 1.7)
    elseif t < (popD + holdD) then
        local pulseAmp = (tl >= 3) and 0.026 or 0.016
        sc = 1.0 + pulseAmp * sin((t - popD) * 5.6)
        alpha = 1.0
    else
        isFlying = true
        flyP = clamp01((t - popD - holdD) / flyD)
        local moveE = flyP * flyP * (3 - 2 * flyP)
        local ctrlX = (startCx + dstX) * 0.5 + (dstX >= startCx and 42 or -42)
        local ctrlY = min(startCy, dstY) - 48
        cx = bezier2(startCx, ctrlX, dstX, moveE)
        cy = bezier2(startCy, ctrlY, dstY, moveE)
        sc = max(0.16, 1.0 - 0.84 * (moveE ^ 0.92))
        alpha = (flyP < 0.72) and 1.0 or clamp01((1.0 - flyP) / 0.28)

        -- 3档天价大红飞入资产区金色彗星尾迹
        if tl >= 3 and alpha > 0.05 then
            for tr = 1, 5 do
                local tp = max(0, moveE - tr * 0.045)
                local tx2 = bezier2(startCx, ctrlX, dstX, tp)
                local ty2 = bezier2(startCy, ctrlY, dstY, tp)
                nvgBeginPath(nvg)
                nvgCircle(nvg, tx2, ty2, max(2, (12 - tr * 1.8) * sc))
                nvgFillColor(nvg, nvgRGBA(255, 198, 86, floor(145 * alpha * (1 - tr * 0.16))))
                nvgFill(nvg)
            end
        end
    end

    if alpha <= 0.02 then return end

    -- 3档天价大红开场全屏绯金冲击光环 + 爆裂星火
    if tl >= 3 and not isFlying then
        local ringP = clamp01(t / 0.55)
        if ringP < 1.0 then
            nvgBeginPath(nvg)
            nvgCircle(nvg, startCx, startCy, 50 + 185 * ringP)
            nvgStrokeWidth(nvg, 5.0 * (1 - ringP) + 0.8)
            nvgStrokeColor(nvg, nvgRGBA(255, 186, 86, floor(190 * (1 - ringP))))
            nvgStroke(nvg)
        end
    end

    local cardW = (tl >= 3) and 262 or 248
    local cardH = (tl >= 3) and 298 or 286
    local x0, y0 = -cardW * 0.5, -cardH * 0.5
    local col = card.color or { 255, 204, 68 }
    local accent = (tl >= 2) and "gold" or "cyan"

    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)
    nvgScale(nvg, sc, sc)

    -- 3档外圈呼吸神装光晕
    if tl >= 3 then
        local glowA = 0.65 + 0.35 * sin(t * 9)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x0 - 7, y0 - 7, cardW + 14, cardH + 14, 18)
        nvgFillColor(nvg, nvgRGBA(255, 128, 72, floor(58 * glowA * alpha)))
        nvgFill(nvg)
    end

    -- A. 正式项目切角玻璃面板外框
    UITheme.DrawNineSlice(nvg, "panel", x0, y0, cardW, cardH, nil, alpha, { accent = accent })

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x0 + 6, y0 + 6, cardW - 12, cardH - 12, 10)
    nvgStrokeWidth(nvg, (tl >= 3) and 1.6 or 1.0)
    if tl >= 3 then
        nvgStrokeColor(nvg, nvgRGBA(255, 146, 98, floor(195 * alpha)))
    elseif tl == 2 then
        nvgStrokeColor(nvg, nvgRGBA(248, 210, 118, floor(150 * alpha)))
    else
        nvgStrokeColor(nvg, nvgRGBA(134, 214, 248, floor(135 * alpha)))
    end
    nvgStroke(nvg)

    -- B. 顶部丝带条（「恭喜打败【xxx】」）
    local ribW, ribH = cardW - 18, 30
    local ribX, ribY = -ribW * 0.5, y0 + 11
    UITheme.DrawNineSlice(nvg, tl >= 2 and "btn_gold" or "btn_cyan", ribX, ribY, ribW, ribH, nil, alpha)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFontSize(nvg, 13.5)
    nvgFillColor(nvg, tl >= 2 and nvgRGBA(44, 24, 6, floor(250 * alpha)) or nvgRGBA(240, 248, 255, floor(250 * alpha)))
    nvgSave(nvg)
    nvgIntersectScissor(nvg, ribX + 6, ribY, ribW - 12, ribH)
    nvgText(nvg, 0, ribY + ribH * 0.5, card.header or "恭喜通关副本", nil)
    nvgRestore(nvg)

    -- C. 中部无框超大核心掉落主图（按品阶差异化尺寸与星芒礼花）
    local artCy = -22
    local rayR = (tl >= 3) and 112 or ((tl == 2) and 94 or 76)
    drawSunburst(nvg, 0, artCy, rayR, t, col, alpha, tl)
    local artSz = (tl >= 3) and 138 or ((tl == 2) and 126 or 112)
    UITheme.DrawImageFit(nvg, card.icon, -artSz * 0.5, artCy - artSz * 0.5, artSz, artSz, alpha, "contain")

    if tl >= 2 then
        drawSparkle(nvg, -64, artCy - 36, 6.5, alpha * (0.6 + 0.4 * abs(sin(t * 7))))
        drawSparkle(nvg,  66, artCy - 24, 5.5, alpha * (0.6 + 0.4 * abs(sin(t * 7 + 1.4))))
        drawSparkle(nvg, -54, artCy + 42, 5.0, alpha * (0.6 + 0.4 * abs(sin(t * 7 + 2.5))))
        drawSparkle(nvg,  60, artCy + 38, 6.0, alpha * (0.6 + 0.4 * abs(sin(t * 7 + 3.6))))
    end

    -- 3档天价大红：24 颗金红礼花粒子从中心喷涌飞舞
    if tl >= 3 then
        for sp = 1, 24 do
            local ang = sp * 0.2618 + t * ((sp % 2 == 0) and 0.65 or -0.55)
            local dist = 36 + ((sp * 17 + floor(t * 85)) % 88)
            local px = cos(ang) * dist
            local py = artCy + sin(ang) * dist * 0.85
            local sCol = (sp % 3 == 0) and { 255, 118, 92 } or ((sp % 3 == 1) and { 255, 224, 112 } or { 255, 250, 220 })
            drawSparkle(nvg, px, py, 3.2 + (sp % 3) * 1.4, alpha * (0.55 + 0.45 * abs(sin(t * 9 + sp))), sCol)
        end
    end

    -- D. 物品大名称 + 价签胶囊 + 副标题
    local nameY = y0 + (tl >= 3 and 206 or 196)
    nvgFontSize(nvg, tl >= 3 and 20 or 19)
    nvgFillColor(nvg, nvgRGBA(0, 0, 0, floor(160 * alpha)))
    nvgText(nvg, 0, nameY + 1.5, card.name or "稀世战利品", nil)
    nvgFillColor(nvg, tl >= 3 and nvgRGBA(255, 236, 178, floor(255 * alpha)) or nvgRGBA(255, 250, 236, floor(255 * alpha)))
    nvgText(nvg, 0, nameY, card.name or "稀世战利品", nil)

    local estCash = tonumber(card.estCash) or 0
    local valText = (estCash >= 100)
        and string.format("约合 ¥%.0f", estCash)
        or string.format("约合 ¥%.1f", max(0.5, estCash))
    local valW, valH = 158, 34
    local valX, valY = -valW * 0.5, y0 + (tl >= 3 and 226 or 216)
    UITheme.DrawNineSlice(nvg, tl >= 2 and "btn_gold" or "btn_cyan", valX, valY, valW, valH, nil, alpha)

    nvgFontSize(nvg, 16)
    nvgFillColor(nvg, tl >= 2 and nvgRGBA(44, 24, 6, floor(255 * alpha)) or nvgRGBA(240, 248, 255, floor(255 * alpha)))
    nvgText(nvg, 0, valY + valH * 0.5, valText, nil)

    if card.subText and card.subText ~= "" then
        nvgFontSize(nvg, 12)
        nvgFillColor(nvg, nvgRGBA(118, 228, 255, floor(245 * alpha)))
        nvgText(nvg, 0, y0 + (tl >= 3 and 276 or 266), card.subText, nil)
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
