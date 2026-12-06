-- ============================================================================
-- MarketDeskWidgets: 游戏交易大厅共用 NanoVG 高清视觉控件库
--   * 遵循 minigame-ui-spec：网格内严格 0 字纯图、无框大主图+光晕、零框中框
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")

local W = {}

W.COL_UP   = { 246, 94, 102 }
W.COL_DN   = { 46, 226, 138 }
W.COL_FLAT = { 176, 190, 214 }
W.COL_GOLD = { 252, 206, 86 }
W.COL_CYAN = { 96, 214, 246 }

local ALIGN_L = NVG_ALIGN_LEFT or 1
local ALIGN_C = NVG_ALIGN_CENTER or 2
local ALIGN_R = NVG_ALIGN_RIGHT or 4
local ALIGN_T = NVG_ALIGN_TOP or 8
local ALIGN_M = NVG_ALIGN_MIDDLE or 16
local ALIGN_B = NVG_ALIGN_BOTTOM or 32

W.HALL_BANNER = "Textures/ui_hd/market/mkt_hall_banner.png"
W.HALL_BADGE  = "Textures/ui_hd/market/mkt_hall_badge.png"
W.VAULT_ICON  = "Textures/ui_hd/market/mkt_owned_vault.png"
W.SWORD_ICON  = "Textures/ui_hd/market/mkt_priv_blade.png"
W.MAT_ICON    = "Textures/ui_hd/icons/mat_protect.png"
W.SNIPER_ICON = "Textures/ui_hd/icons/id_short.png"

W.COIN_ICONS = {
    gold    = "Textures/ui_hd/market/mkt_coin_gold.png",
    raid    = "Textures/ui_hd/market/mkt_coin_raid.png",
    private = "Textures/ui_hd/market/mkt_coin_private.png",
}

W.COIN_GLOW = {
    gold    = { 252, 206, 86 },
    raid    = { 72, 224, 148 },
    private = { 255, 146, 78 },
}

W.RARITY_GLOW = {
    common = { 106, 224, 178 },
    blue   = { 92, 192, 255 },
    purple = { 192, 118, 255 },
    orange = { 255, 166, 68 },
    mythic = { 255, 104, 88 },
}

function W.setVis(w, vis)
    if not w then return end
    if w.SetVisible then w:SetVisible(not not vis) end
    if w.SetStyle then w:SetStyle({ display = vis and "flex" or "none" }) end
end

function W.dirColor(dirOrDelta)
    if dirOrDelta == "up" or (type(dirOrDelta) == "number" and dirOrDelta > 0.0001) then
        return W.COL_UP
    elseif dirOrDelta == "down" or (type(dirOrDelta) == "number" and dirOrDelta < -0.0001) then
        return W.COL_DN
    end
    return W.COL_FLAT
end

function W.fmtShort(p, isIntScale)
    local v = tonumber(p) or 0
    if not isIntScale and v < 10 then
        return string.format("¥%.2f", v)
    elseif v >= 10000 then
        return string.format("¥%.1f万", v / 10000)
    elseif v >= 1000 then
        return string.format("¥%.1fk", v / 1000)
    elseif v >= 10 then
        return string.format("¥%.0f", v)
    else
        return string.format("¥%.1f", v)
    end
end

function W.fmtAxis(p, isIntScale)
    local v = tonumber(p) or 0
    if not isIntScale and v < 10 then
        return string.format("%.2f", v)
    elseif v >= 10000 then
        return string.format("%.1f万", v / 10000)
    elseif v >= 1000 then
        return string.format("%.1fk", v / 1000)
    elseif v >= 10 then
        return string.format("%.0f", v)
    else
        return string.format("%.1f", v)
    end
end

function W.fmtFull(p, isIntScale)
    local v = tonumber(p) or 0
    if not isIntScale and v < 10 then
        return string.format("¥%.2f", v)
    elseif v >= 1000 then
        return UITheme.FormatCash(v)
    elseif v >= 100 then
        return string.format("¥%.0f", v)
    else
        return string.format("¥%.1f", v)
    end
end

local function drawDashedH(nvg, x1, x2, y, col, a)
    local step, dash = 7, 4
    nvgBeginPath(nvg)
    local x = x1
    while x < x2 do
        nvgMoveTo(nvg, x, y)
        nvgLineTo(nvg, math.min(x2, x + dash), y)
        x = x + step
    end
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], a or 190))
    nvgStroke(nvg)
end

local function buildSmoothCurvePath(nvg, pts)
    local n = #pts
    if n < 2 then return end
    nvgMoveTo(nvg, pts[1].x, pts[1].y)
    if n == 2 then
        nvgLineTo(nvg, pts[2].x, pts[2].y)
        return
    end
    for i = 1, n - 2 do
        local mx = (pts[i].x + pts[i + 1].x) * 0.5
        local my = (pts[i].y + pts[i + 1].y) * 0.5
        nvgQuadTo(nvg, pts[i].x, pts[i].y, mx, my)
    end
    nvgQuadTo(nvg, pts[n - 1].x, pts[n - 1].y, pts[n].x, pts[n].y)
end

-- ---------------------------------------------------------------------------
-- 1) 带图页签按钮工厂（主分页与4类子分类共用）
-- ---------------------------------------------------------------------------
function W.makeIconTabButton(opts)
    local variant = opts.variant or "slate"
    local preset = (variant == "gold") and "btn_gold" or "btn_slate"
    local bg = UITheme.NineSlice { preset = preset }
    local iconSz = opts.iconSize or 17
    local ico = UITheme.HDImage {
        src = opts.icon or W.HALL_BADGE,
        width = iconSz, height = iconSz,
        fit = "contain", flexShrink = 0,
        pointerEvents = "none",
    }
    local lbl = UI.Label {
        text = opts.text or "",
        fontSize = opts.fontSize or 11.5,
        fontWeight = (variant == "gold") and "bold" or "normal",
        color = UITheme.ButtonTextColor(variant),
        whiteSpace = "nowrap",
        overflow = "hidden",
        flexShrink = 1,
        pointerEvents = "none",
    }
    local btn
    btn = UI.Panel {
        width = opts.width,
        flexGrow = opts.flexGrow or 0,
        flexBasis = opts.flexBasis or "auto",
        flexShrink = opts.flexShrink,
        height = opts.height or 30,
        flexDirection = "row",
        justifyContent = "center",
        alignItems = "center",
        gap = opts.gap or 5,
        paddingHorizontal = opts.paddingHorizontal or 5,
        borderWidth = 0,
        backgroundColor = UITheme.C.transparent,
        transition = "scale 0.1s easeOut",
        overflow = "visible",
        children = { bg, ico, lbl },
        onPointerDown = function(_, w)
            bg._pressed = true
            w:SetStyle({ scale = 0.95 })
        end,
        onPointerUp = function(_, w)
            bg._pressed = false
            w:SetStyle({ scale = 1.0 })
        end,
        onPointerLeave = function(_, w)
            bg._pressed = false
            w:SetStyle({ scale = 1.0 })
        end,
        onClick = function(w, ev)
            if opts.onClick then opts.onClick(w, ev) end
        end,
    }
    function btn:SetVariant(v)
        local isG = (v == "gold")
        bg:SetPreset(isG and "btn_gold" or "btn_slate", nil, 1.0)
        lbl:SetFontColor(UITheme.ButtonTextColor(v))
        lbl:SetStyle({ fontWeight = isG and "bold" or "normal" })
    end
    function btn:SetLabel(txt)
        lbl:SetText(txt or "")
    end
    function btn:SetIcon(src)
        ico:SetSource(src or "")
    end
    return btn
end

-- ---------------------------------------------------------------------------
-- 2) 交易大厅单行氛围横幅（藏宝阁实景 + 左侧现金 + 右侧下轮调价时刻）
-- ---------------------------------------------------------------------------
local HallBannerWidget = UI.Widget:Extend("HallBannerStripV2")

function HallBannerWidget:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._cashTxt = "现金 ¥0"
    self._nextTxt = "下次调价 20:00"
end

function HallBannerWidget:SetMeta(cashTxt, nextTxt)
    self._cashTxt = cashTxt or "现金 ¥0"
    self._nextTxt = nextTxt or "下次调价 20:00"
end

function HallBannerWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 16 or l.h <= 14 then return end
    local x, y, w, h, r = l.x, l.y, l.w, l.h, 8
    local face = UITheme.fontFace or "sans"

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(14, 20, 36, 248))
    nvgFill(nvg)

    UITheme.DrawImageRounded(nvg, W.HALL_BANNER, x, y, w, h, r, 0.88, "cover")

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + w, y,
        nvgRGBA(10, 15, 28, 195), nvgRGBA(12, 18, 32, 130)))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, y + 0.8)
    nvgLineTo(nvg, x + w - r, y + 0.8)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(255, 230, 166, 155))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(246, 198, 86, 115))
    nvgStroke(nvg)

    local midY = y + h * 0.5
    local icSz = math.min(20, h - 8)
    UITheme.DrawImageFit(nvg, W.HALL_BADGE, x + 8, midY - icSz * 0.5, icSz, icSz, 1.0, "contain")

    nvgFontFace(nvg, face)
    nvgTextAlign(nvg, ALIGN_L + ALIGN_M)
    nvgFontSize(nvg, 11.8)
    nvgFillColor(nvg, nvgRGBA(W.COL_GOLD[1], W.COL_GOLD[2], W.COL_GOLD[3], 255))
    nvgText(nvg, x + 8 + icSz + 6, midY, self._cashTxt)

    nvgTextAlign(nvg, ALIGN_R + ALIGN_M)
    nvgFontSize(nvg, 9.6)
    nvgFillColor(nvg, nvgRGBA(158, 232, 190, 242))
    nvgText(nvg, x + w - 9, midY, self._nextTxt)
    nvgRestore(nvg)
end
W.HallBannerWidget = HallBannerWidget

-- ---------------------------------------------------------------------------
-- 3) 纯图展示格（严格 0 行文字：透明大图 + 品阶径向光晕 + 趋势/持仓/风声角点）
-- ---------------------------------------------------------------------------
local ShowcaseTileArt = UI.Widget:Extend("MarketShowcaseTileArtV2")

function ShowcaseTileArt:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._empty = true
    self._icon = ""
    self._glowCol = W.COL_GOLD
    self._selected = false
    self._trendDir = 0
    self._pipCount = 0
    self._dimmed = false
    self._badgeDotCol = nil
end

function ShowcaseTileArt:SetData(d)
    if not d or d.empty then
        self._empty = true
        self._icon = ""
        self._selected = false
        self._trendDir = 0
        self._pipCount = 0
        self._dimmed = false
        self._badgeDotCol = nil
        return
    end
    self._empty = false
    self._icon = d.icon or ""
    self._glowCol = d.glowCol or W.COL_GOLD
    self._selected = not not d.selected
    self._trendDir = d.trendDir or 0
    self._pipCount = math.max(0, math.min(3, math.floor(d.pipCount or 0)))
    self._dimmed = not not d.dimmed
    self._badgeDotCol = d.badgeDotCol
end

function ShowcaseTileArt:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 10 or l.h <= 10 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 9

    nvgSave(nvg)
    if self._empty then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, r)
        nvgFillColor(nvg, nvgRGBA(16, 22, 36, 118))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, r)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(110, 134, 174, 52))
        nvgStroke(nvg)

        local cx, cy = x + w * 0.5, y + h * 0.5
        local arm = 5.5
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - arm, cy)
        nvgLineTo(nvg, cx + arm, cy)
        nvgMoveTo(nvg, cx, cy - arm)
        nvgLineTo(nvg, cx, cy + arm)
        nvgStrokeWidth(nvg, 1.4)
        nvgStrokeColor(nvg, nvgRGBA(138, 158, 192, 68))
        nvgStroke(nvg)
        nvgRestore(nvg)
        return
    end

    local gc = self._glowCol or W.COL_GOLD
    local sel = self._selected

    if sel then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 3, y - 3, w + 6, h + 6, r + 2)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, r, 8,
            nvgRGBA(W.COL_GOLD[1], W.COL_GOLD[2], W.COL_GOLD[3], 92),
            nvgRGBA(W.COL_GOLD[1], W.COL_GOLD[2], W.COL_GOLD[3], 0)))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        sel and nvgRGBA(44, 42, 34, 246) or nvgRGBA(24, 33, 52, 236),
        sel and nvgRGBA(22, 22, 26, 250) or nvgRGBA(12, 18, 32, 246)))
    nvgFill(nvg)

    nvgIntersectScissor(nvg, x, y, w, h)

    local cx, cy = x + w * 0.5, y + h * 0.48
    local rad = math.max(w, h) * 0.56
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, rad)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, rad * 0.08, rad,
        nvgRGBA(gc[1], gc[2], gc[3], sel and 112 or (self._dimmed and 28 or 66)),
        nvgRGBA(gc[1], gc[2], gc[3], 0)))
    nvgFill(nvg)

    if self._icon ~= "" then
        local pad = 4
        UITheme.DrawImageFit(nvg, self._icon, x + pad, y + pad,
            math.max(8, w - pad * 2), math.max(8, h - pad * 2 - 2),
            self._dimmed and 0.42 or 1.0, "contain")
    end

    nvgBeginPath(nvg)
    nvgRect(nvg, x + 6, y + h - 3.2, math.max(4, w - 12), 2.4)
    nvgFillColor(nvg, nvgRGBA(gc[1], gc[2], gc[3], sel and 245 or 145))
    nvgFill(nvg)

    nvgResetScissor(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, r)
    if sel then
        nvgStrokeWidth(nvg, 1.8)
        nvgStrokeColor(nvg, nvgRGBA(W.COL_GOLD[1], W.COL_GOLD[2], W.COL_GOLD[3], 245))
    else
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(gc[1], gc[2], gc[3], 92))
    end
    nvgStroke(nvg)

    if sel then
        local cl = 8
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + 1, y + cl); nvgLineTo(nvg, x + 1, y + 1); nvgLineTo(nvg, x + cl, y + 1)
        nvgMoveTo(nvg, x + w - cl, y + 1); nvgLineTo(nvg, x + w - 1, y + 1); nvgLineTo(nvg, x + w - 1, y + cl)
        nvgMoveTo(nvg, x + 1, y + h - cl); nvgLineTo(nvg, x + 1, y + h - 1); nvgLineTo(nvg, x + cl, y + h - 1)
        nvgMoveTo(nvg, x + w - cl, y + h - 1); nvgLineTo(nvg, x + w - 1, y + h - 1); nvgLineTo(nvg, x + w - 1, y + h - cl)
        nvgStrokeWidth(nvg, 1.8)
        nvgStrokeColor(nvg, nvgRGBA(255, 244, 188, 240))
        nvgStroke(nvg)
    end

    local td = self._trendDir
    if td ~= 0 then
        local dc = (td > 0) and W.COL_UP or W.COL_DN
        local dx, dy = x + w - 8, y + 8
        nvgBeginPath(nvg)
        nvgCircle(nvg, dx, dy, 5.2)
        nvgFillColor(nvg, nvgRGBA(dc[1], dc[2], dc[3], 68))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, dx, dy, 2.7)
        nvgFillColor(nvg, nvgRGBA(dc[1], dc[2], dc[3], 250))
        nvgFill(nvg)
    end

    if self._pipCount > 0 then
        for i = 1, self._pipCount do
            local px = x + 8 + (i - 1) * 7
            local py = y + 8
            local s = 2.6
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, px, py - s)
            nvgLineTo(nvg, px + s, py)
            nvgLineTo(nvg, px, py + s)
            nvgLineTo(nvg, px - s, py)
            nvgClosePath(nvg)
            nvgFillColor(nvg, nvgRGBA(W.COL_GOLD[1], W.COL_GOLD[2], W.COL_GOLD[3], 245))
            nvgFill(nvg)
        end
    end

    if self._badgeDotCol then
        local bc = self._badgeDotCol
        local bx, by = x + 8, y + h - 9
        nvgBeginPath(nvg)
        nvgCircle(nvg, bx, by, 5.0)
        nvgFillColor(nvg, nvgRGBA(bc[1], bc[2], bc[3], 72))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, bx, by, 2.8)
        nvgFillColor(nvg, nvgRGBA(bc[1], bc[2], bc[3], 250))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

function W.makeShowcaseTile(onClickFn)
    local art = ShowcaseTileArt {}
    local tile
    tile = UI.Panel {
        flexGrow = 1,
        flexBasis = 0,
        height = "100%",
        borderWidth = 0,
        backgroundColor = UITheme.C.transparent,
        transition = "scale 0.1s easeOut",
        overflow = "visible",
        children = { art },
        onPointerDown = function(_, w)
            if not art._empty then
                w:SetStyle({ scale = 0.94 })
            end
        end,
        onPointerUp = function(_, w)
            w:SetStyle({ scale = 1.0 })
        end,
        onPointerLeave = function(_, w)
            w:SetStyle({ scale = 1.0 })
        end,
        onClick = function()
            if not art._empty and onClickFn then
                onClickFn()
            end
        end,
    }
    tile._art = art
    return tile
end

-- ---------------------------------------------------------------------------
-- 4) 详情主舞台 + 平滑波动曲线卡（兼容 游戏币/装备/材料/靓号 四类资产）
-- ---------------------------------------------------------------------------
local HeroCurveWidget = UI.Widget:Extend("MarketHeroCurveWidgetV2")

function HeroCurveWidget:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._category = "coin"
    self._activeId = "gold"
    self._icon = W.COIN_ICONS.gold
    self._glowCol = W.COL_GOLD
    self._title = "无色金币"
    self._tag = "地下城"
    self._price = 1.25
    self._unitLabel = nil
    self._chgPct = 0
    self._pillText = nil
    self._pillCol = nil
    self._rightTopTxt = nil
    self._high = 1.32
    self._low = 1.18
    self._avgCost = 0
    self._showCost = false
    self._heldTxt = ""
    self._points = {}
    self._news = { text = "每日08:00与20:00随市价调整两次", targetId = "gold", dir = "flat" }
    self._pulse = 0.0
    self._flashDir = 0
    self._phase = 0.0
    self._stamp = nil
    self._stampT = 0
end

function HeroCurveWidget:SetData(d)
    self._category = d.category or "coin"
    self._activeId = d.activeId or "gold"
    self._icon = d.icon or ""
    self._glowCol = d.glowCol or W.COL_GOLD
    self._title = d.title or ""
    self._tag = d.tag or ""
    self._price = d.price or 1.25
    self._unitLabel = d.unitLabel
    self._chgPct = d.chgPct or 0
    self._pillText = d.pillText
    self._pillCol = d.pillCol
    self._rightTopTxt = d.rightTopTxt
    self._high = d.high or self._price
    self._low = d.low or self._price
    self._avgCost = d.avgCost or 0
    self._showCost = not not d.showCost
    self._heldTxt = d.heldTxt or ""
    self._points = d.points or {}
    self._news = d.news or { text = "每日08:00与20:00随市价调整两次", targetId = self._activeId, dir = "flat" }
end

function HeroCurveWidget:TriggerTickFlash(dir)
    self._flashDir = dir or 0
    self._pulse = 1.0
end

function HeroCurveWidget:ShowTradeStamp(text, tone)
    self._stamp = { text = text, tone = tone or "gold" }
    self._stampT = 2.0
end

function HeroCurveWidget:StepAnim(dt)
    self._phase = (self._phase + (dt or 0) * 3.0) % 6.283
    if self._pulse > 0 then
        self._pulse = math.max(0, self._pulse - (dt or 0) * 1.5)
    end
    if self._stampT > 0 then
        self._stampT = math.max(0, self._stampT - (dt or 0))
        if self._stampT <= 0 then self._stamp = nil end
    end
end

function HeroCurveWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 16 or l.h <= 40 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 10
    local face = UITheme.fontFace or "sans"
    local isIntScale = (self._category ~= "coin")
    local gc = self._glowCol or W.COL_GOLD

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(18, 26, 44, 250), nvgRGBA(10, 16, 28, 252)))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(gc[1], gc[2], gc[3], 122))
    nvgStroke(nvg)

    nvgIntersectScissor(nvg, x, y, w, h)

    local padX = 10
    local heroH = 62
    local newsY = y + heroH + 2
    local newsH = 19
    local chartTop = newsY + newsH + 7
    local chartBot = y + h - 8
    local chartL = x + padX
    local chartR = x + w - 44
    local cw = math.max(40, chartR - chartL)
    local ch = math.max(28, chartBot - chartTop)

    local isUp = self._chgPct >= 0.01
    local isDn = self._chgPct <= -0.01
    local rateCol = isUp and W.COL_UP or (isDn and W.COL_DN or W.COL_CYAN)

    if self._pulse > 0.02 then
        local fc = (self._flashDir >= 0) and W.COL_UP or W.COL_DN
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 4, y + 3, w - 8, heroH - 4, 8)
        nvgFillColor(nvg, nvgRGBA(fc[1], fc[2], fc[3], math.floor(38 * self._pulse)))
        nvgFill(nvg)
    end

    local artSz = 54
    local artX = x + padX
    local artY = y + 4
    local acx, acy = artX + artSz * 0.5, artY + artSz * 0.5
    nvgBeginPath(nvg)
    nvgCircle(nvg, acx, acy, 33)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, acx, acy, 4, 33,
        nvgRGBA(gc[1], gc[2], gc[3], 112), nvgRGBA(gc[1], gc[2], gc[3], 0)))
    nvgFill(nvg)
    if self._icon ~= "" then
        UITheme.DrawImageFit(nvg, self._icon, artX, artY, artSz, artSz, 1.0, "contain")
    end

    local midX = artX + artSz + 10
    nvgFontFace(nvg, face)
    nvgFontSize(nvg, 13.0)
    nvgTextAlign(nvg, ALIGN_L + ALIGN_M)
    nvgFillColor(nvg, nvgRGBA(246, 245, 242, 255))
    local titleStr = UITheme.Utf8Trunc(self._title, 7)
    nvgText(nvg, midX, y + 17, titleStr)

    if self._tag ~= "" then
        local tagX = midX + math.min(82, #titleStr * 5.0 + 12)
        local tagTxt = UITheme.Utf8Trunc(self._tag, 8)
        local tagW = math.min(82, math.max(46, #tagTxt * 4.5 + 14))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, tagX, y + 9, tagW, 16, 4)
        nvgFillColor(nvg, nvgRGBA(gc[1], gc[2], gc[3], 34))
        nvgFill(nvg)
        nvgFontSize(nvg, 8.8)
        nvgTextAlign(nvg, ALIGN_C + ALIGN_M)
        nvgFillColor(nvg, nvgRGBA(gc[1], gc[2], gc[3], 242))
        nvgText(nvg, tagX + tagW * 0.5, y + 17, tagTxt)
    end

    nvgFontSize(nvg, 17.0)
    nvgTextAlign(nvg, ALIGN_L + ALIGN_M)
    nvgFillColor(nvg, nvgRGBA(rateCol[1], rateCol[2], rateCol[3], 255))
    local pTxt = W.fmtFull(self._price or 0, isIntScale)
    nvgText(nvg, midX, y + 41, pTxt)

    local unitTxt = self._unitLabel
        or ((self._category == "coin" and "/万")
        or (self._category == "mat" and "/份")
        or (self._category == "sniper" and "/抢")
        or "/件")
    local unitX = midX + math.max(44, #pTxt * 9.3)
    nvgFontSize(nvg, 9.2)
    nvgFillColor(nvg, nvgRGBA(168, 180, 206, 225))
    nvgText(nvg, unitX, y + 42, unitTxt)

    local pillX = math.min(x + w - 118, unitX + 20)
    local pillW = 54
    local pCol = self._pillCol or rateCol
    local pillLbl = self._pillText
    if not pillLbl then
        local sign = self._chgPct >= 0 and "+" or ""
        local arrow = isUp and "↑" or (isDn and "↓" or "")
        pillLbl = string.format("%s%.1f%%%s", sign, self._chgPct, arrow)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, pillX, y + 33, pillW, 16, 4)
    nvgFillColor(nvg, nvgRGBA(pCol[1], pCol[2], pCol[3], 42))
    nvgFill(nvg)
    nvgFontSize(nvg, 9.0)
    nvgTextAlign(nvg, ALIGN_C + ALIGN_M)
    nvgFillColor(nvg, nvgRGBA(pCol[1], pCol[2], pCol[3], 255))
    nvgText(nvg, pillX + pillW * 0.5, y + 41, pillLbl)

    nvgTextAlign(nvg, ALIGN_R + ALIGN_M)
    nvgFontSize(nvg, 9.0)
    nvgFillColor(nvg, nvgRGBA(168, 178, 202, 225))
    local rtTxt = self._rightTopTxt or string.format("高%s 低%s", W.fmtAxis(self._high, isIntScale), W.fmtAxis(self._low, isIntScale))
    nvgText(nvg, x + w - padX, y + 17, rtTxt)

    nvgFontSize(nvg, 9.6)
    nvgFillColor(nvg, nvgRGBA(W.COL_GOLD[1], W.COL_GOLD[2], W.COL_GOLD[3], 242))
    nvgText(nvg, x + w - padX, y + 41, self._heldTxt)

    local nObj = self._news or {}
    local isThis = (nObj.targetId == self._activeId)
    local nCol = W.dirColor(nObj.dir)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + padX, newsY, w - padX * 2, newsH, 5)
    nvgFillColor(nvg, (isThis and nObj.dir ~= "flat")
        and nvgRGBA(nCol[1], nCol[2], nCol[3], 34)
        or nvgRGBA(28, 38, 60, 215))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + padX, newsY, 3, newsH, 1.5)
    nvgFillColor(nvg, nvgRGBA(nCol[1], nCol[2], nCol[3], isThis and 235 or 125))
    nvgFill(nvg)

    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, ALIGN_L + ALIGN_M)
    nvgFillColor(nvg, isThis and nvgRGBA(246, 245, 242, 245) or nvgRGBA(174, 184, 208, 225))
    local newsTxt = nObj.text or "每日08:00与20:00随市价调整两次"
    if not isThis and nObj.prefix and nObj.prefix ~= "" then
        newsTxt = nObj.prefix .. " " .. newsTxt
    end
    nvgText(nvg, x + padX + 8, newsY + newsH * 0.5, UITheme.Utf8Trunc(newsTxt, 25))

    local ptsRaw = self._points or {}
    local count = #ptsRaw
    if count >= 2 then
        local pMin, pMax = ptsRaw[1], ptsRaw[1]
        for i = 2, count do
            if ptsRaw[i] < pMin then pMin = ptsRaw[i] end
            if ptsRaw[i] > pMax then pMax = ptsRaw[i] end
        end
        local showCost = self._showCost and (self._avgCost or 0) > 0
        if showCost then
            if self._avgCost < pMin then pMin = self._avgCost end
            if self._avgCost > pMax then pMax = self._avgCost end
        end
        local minSpan = isIntScale and math.max(6, (self._price or 20) * 0.08) or 0.14
        local span = math.max(minSpan, pMax - pMin)
        local padP = span * 0.14
        local yMin = math.max(isIntScale and 1 or 0.10, pMin - padP)
        local yMax = pMax + padP
        local ySpan = math.max(minSpan, yMax - yMin)

        local function priceToY(p)
            return chartTop + (1 - (p - yMin) / ySpan) * ch
        end

        local curTagY = math.max(chartTop + 8, math.min(chartBot - 8, priceToY(ptsRaw[count])))
        nvgFontSize(nvg, 8.8)
        nvgTextAlign(nvg, ALIGN_R + ALIGN_M)
        for g = 0, 2 do
            local frac = g * 0.5
            local gy = chartTop + frac * ch
            local gp = yMax - frac * ySpan
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, chartL, gy)
            nvgLineTo(nvg, chartR, gy)
            nvgStrokeWidth(nvg, 0.8)
            nvgStrokeColor(nvg, nvgRGBA(72, 94, 138, 72))
            nvgStroke(nvg)

            if math.abs(gy - curTagY) >= 13 then
                nvgFillColor(nvg, nvgRGBA(144, 158, 186, 200))
                nvgText(nvg, x + w - 5, gy, W.fmtAxis(gp, isIntScale))
            end
        end

        local screenPts = {}
        for i = 1, count do
            local px = chartL + ((i - 1) / (count - 1)) * cw
            local py = priceToY(ptsRaw[i])
            screenPts[i] = { x = px, y = py }
        end

        nvgBeginPath(nvg)
        buildSmoothCurvePath(nvg, screenPts)
        nvgLineTo(nvg, screenPts[count].x, chartBot)
        nvgLineTo(nvg, screenPts[1].x, chartBot)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, chartL, chartTop, chartL, chartBot,
            nvgRGBA(rateCol[1], rateCol[2], rateCol[3], 64),
            nvgRGBA(rateCol[1], rateCol[2], rateCol[3], 4)))
        nvgFill(nvg)

        if showCost then
            local ay = priceToY(self._avgCost)
            drawDashedH(nvg, chartL, chartR, ay, W.COL_GOLD, 210)
            local costLbl = "均价 " .. W.fmtShort(self._avgCost, isIntScale)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, chartL + 2, ay - 12, 80, 12, 3)
            nvgFillColor(nvg, nvgRGBA(36, 28, 12, 224))
            nvgFill(nvg)
            nvgFontSize(nvg, 8.5)
            nvgTextAlign(nvg, ALIGN_L + ALIGN_M)
            nvgFillColor(nvg, nvgRGBA(W.COL_GOLD[1], W.COL_GOLD[2], W.COL_GOLD[3], 245))
            nvgText(nvg, chartL + 6, ay - 6, costLbl)
        end

        nvgBeginPath(nvg)
        buildSmoothCurvePath(nvg, screenPts)
        nvgStrokeWidth(nvg, 2.2)
        nvgStrokeColor(nvg, nvgRGBA(rateCol[1], rateCol[2], rateCol[3], 245))
        nvgStroke(nvg)

        for i = 1, count - 1 do
            nvgBeginPath(nvg)
            nvgCircle(nvg, screenPts[i].x, screenPts[i].y, 2.0)
            nvgFillColor(nvg, nvgRGBA(rateCol[1], rateCol[2], rateCol[3], 150))
            nvgFill(nvg)
        end

        local lastPt = screenPts[count]
        local curY = lastPt.y
        drawDashedH(nvg, chartL, chartR, curY, rateCol, 150)

        local haloR = 5.5 + 2.5 * (0.5 + 0.5 * math.sin(self._phase))
        nvgBeginPath(nvg)
        nvgCircle(nvg, lastPt.x, lastPt.y, haloR)
        nvgFillColor(nvg, nvgRGBA(rateCol[1], rateCol[2], rateCol[3], 64))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, lastPt.x, lastPt.y, 3.4)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 250))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, lastPt.x, lastPt.y, 2.1)
        nvgFillColor(nvg, nvgRGBA(rateCol[1], rateCol[2], rateCol[3], 255))
        nvgFill(nvg)

        local tagY = math.max(chartTop + 8, math.min(chartBot - 8, curY))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, chartR + 2, tagY - 8, 38, 16, 3)
        nvgFillColor(nvg, nvgRGBA(rateCol[1], rateCol[2], rateCol[3], 242))
        nvgFill(nvg)
        nvgFontSize(nvg, 9)
        nvgTextAlign(nvg, ALIGN_C + ALIGN_M)
        nvgFillColor(nvg, nvgRGBA(12, 16, 26, 255))
        nvgText(nvg, chartR + 21, tagY, W.fmtAxis(ptsRaw[count], isIntScale))
    end

    if self._stamp and self._stampT > 0 then
        local a = math.min(1.0, self._stampT * 1.5)
        local tc = (self._stamp.tone == "up") and W.COL_UP
            or ((self._stamp.tone == "dn") and W.COL_DN or W.COL_GOLD)
        local sw, sh = 180, 24
        local sx, sy = x + (w - sw) * 0.5, chartTop + 4
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, sy, sw, sh, 6)
        nvgFillColor(nvg, nvgRGBA(14, 20, 34, math.floor(236 * a)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, sy, sw, sh, 6)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(tc[1], tc[2], tc[3], math.floor(235 * a)))
        nvgStroke(nvg)
        nvgFontSize(nvg, 10.5)
        nvgTextAlign(nvg, ALIGN_C + ALIGN_M)
        nvgFillColor(nvg, nvgRGBA(tc[1], tc[2], tc[3], math.floor(255 * a)))
        nvgText(nvg, sx + sw * 0.5, sy + sh * 0.5, self._stamp.text)
    end

    nvgRestore(nvg)
end
W.HeroCurveWidget = HeroCurveWidget

-- ---------------------------------------------------------------------------
-- 5) 我购买的 · 持仓金库头（金库大图 + 暗幕增强 + 3 列估值/盈亏/现金）
-- ---------------------------------------------------------------------------
local OwnedVaultHeader = UI.Widget:Extend("OwnedVaultHeaderV3")

function OwnedVaultHeader:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._cols = {
        { k = "持仓估值", v = "¥0", c = W.COL_GOLD },
        { k = "浮动盈亏", v = "--", c = W.COL_FLAT },
        { k = "可用现金", v = "¥0", c = W.COL_GOLD },
    }
end

function OwnedVaultHeader:SetCols(cols)
    self._cols = cols or self._cols
end

function OwnedVaultHeader:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 16 or l.h <= 16 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 9
    local face = UITheme.fontFace or "sans"

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(18, 26, 44, 246))
    nvgFill(nvg)
    UITheme.DrawImageRounded(nvg, W.HALL_BANNER, x, y, w, h, r, 0.34, "cover")
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(12, 18, 32, 140))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(246, 198, 86, 105))
    nvgStroke(nvg)

    local icSz = 34
    local icX, icY = x + 7, y + (h - icSz) * 0.5
    nvgBeginPath(nvg)
    nvgCircle(nvg, icX + icSz * 0.5, icY + icSz * 0.5, 22)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, icX + icSz * 0.5, icY + icSz * 0.5, 2, 22,
        nvgRGBA(W.COL_GOLD[1], W.COL_GOLD[2], W.COL_GOLD[3], 90), nvgRGBA(W.COL_GOLD[1], W.COL_GOLD[2], W.COL_GOLD[3], 0)))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, W.VAULT_ICON, icX, icY, icSz, icSz, 1.0, "contain")

    local cols = self._cols
    local startX = x + 46
    local cw = (w - 50) / 3
    nvgFontFace(nvg, face)
    for i = 1, 3 do
        local col = cols[i] or { k = "", v = "--", c = W.COL_FLAT }
        local cx = startX + (i - 0.5) * cw
        local sx = startX + (i - 1) * cw
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, sx, y + 9)
        nvgLineTo(nvg, sx, y + h - 9)
        nvgStrokeWidth(nvg, 0.8)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 30))
        nvgStroke(nvg)

        nvgFontSize(nvg, 8.8)
        nvgTextAlign(nvg, ALIGN_C + ALIGN_T)
        nvgFillColor(nvg, nvgRGBA(168, 180, 208, 232))
        nvgText(nvg, cx, y + 6, col.k or "")

        local vc = col.c or W.COL_FLAT
        nvgFontSize(nvg, 11.2)
        nvgTextAlign(nvg, ALIGN_C + ALIGN_B)
        nvgFillColor(nvg, nvgRGBA(vc[1], vc[2], vc[3], 255))
        nvgText(nvg, cx, y + h - 6, col.v or "--")
    end
    nvgRestore(nvg)
end
W.OwnedVaultHeader = OwnedVaultHeader

return W
