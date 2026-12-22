-- 两阶段共用的主界面图标与导航。24×24 圆角描边，不依赖贴图或字体字形。
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")

local HudControls = {}
local colors = {
    icon = { 194, 224, 248, 255 },
    label = { 224, 233, 246, 255 },
    surface = { 18, 26, 45, 240 },
    edge = { 154, 188, 226, 68 },
    dock = { 15, 22, 38, 247 },
    active = { 63, 55, 44, 255 },
    activeEdge = { 252, 206, 86, 135 },
    pressed = { 38, 53, 78, 248 },
}

---@param nvg NVGContextWrapper
---@param points number[]
local function line(nvg, points)
    nvgMoveTo(nvg, points[1] or 0, points[2] or 0)
    for i = 3, #points, 2 do nvgLineTo(nvg, points[i] or 0, points[i + 1] or 0) end
end

---@type table<string, fun(nvg: NVGContextWrapper)>
local glyphs = {
    monitor = function(g)
        nvgRoundedRect(g, 3, 4, 18, 12, 2)
        line(g, { 12, 16, 12, 20 })
        line(g, { 8, 20, 16, 20 })
        line(g, { 6.8, 10, 8.8, 10 })
    end,
    sleep = function(g)
        nvgMoveTo(g, 12, 3)
        nvgBezierTo(g, 8, 9, 14, 17, 21, 14)
        nvgBezierTo(g, 20, 18, 17, 21, 12, 21)
        nvgBezierTo(g, 2, 21, 0, 7, 12, 3)
        nvgClosePath(g)
        line(g, { 18, 3, 18, 8 })
        line(g, { 15.5, 5.5, 20.5, 5.5 })
    end,
    task = function(g)
        nvgRoundedRect(g, 4, 4, 16, 17, 2)
        line(g, { 9, 4, 9, 2.5 })
        line(g, { 15, 4, 15, 2.5 })
        line(g, { 7.5, 11, 9.5, 13, 13, 9 })
        line(g, { 8, 17, 16, 17 })
    end,
    phone = function(g)
        nvgRoundedRect(g, 6, 2.5, 12, 19, 2.5)
        line(g, { 10, 18.5, 14, 18.5 })
    end,
    skill = function(g)
        line(g, { 13.5, 2.5, 4.5, 13.5, 11, 13.5, 10.5, 21.5, 19.5, 10.5, 13, 10.5, 13.5, 2.5 })
        nvgClosePath(g)
    end,
    exit = function(g)
        line(g, { 12, 3.5, 4, 3.5, 4, 20.5, 12, 20.5 })
        line(g, { 9, 12, 21, 12 })
        line(g, { 17, 8, 21, 12, 17, 16 })
    end,
    news = function(g)
        nvgRoundedRect(g, 3.5, 4, 17, 16, 2)
        nvgRoundedRect(g, 7, 8, 4, 4, 0.5)
        line(g, { 14, 8, 17, 8 })
        line(g, { 14, 12, 17, 12 })
        line(g, { 7, 16, 17, 16 })
    end,
    storefront = function(g)
        line(g, { 3, 9, 5, 4, 19, 4, 21, 9 })
        line(g, { 3, 9, 21, 9 })
        line(g, { 5, 9, 5, 20, 19, 20, 19, 9 })
        line(g, { 9, 20, 9, 14, 15, 14, 15, 20 })
    end,
    shares = function(g)
        nvgMoveTo(g, 11, 3)
        nvgBezierTo(g, 5.8, 3, 3, 6.8, 3, 11.8)
        nvgBezierTo(g, 3, 22, 19.8, 24.4, 21, 13)
        line(g, { 21, 13, 11, 13, 11, 3 })
        nvgMoveTo(g, 14.5, 3)
        nvgQuadTo(g, 20, 4, 21, 9.5)
        nvgLineTo(g, 14.5, 9.5)
        nvgClosePath(g)
    end,
    settings = function(g)
        -- 单一闭合齿轮轮廓，中心圆保持镂空。
        line(g, { 10, 3, 14, 3, 14.8, 5.8, 17.5, 5.6, 20.2, 8.3, 19, 11, 21, 13,
            19.5, 16.7, 16.6, 17, 15.8, 20, 12, 21.3, 10, 19.1, 7.2, 19.8, 4.5, 17.1,
            5, 14.2, 2.8, 12.2, 4.1, 8.5, 7, 7.7, 7.6, 4.9, 10, 3 })
        nvgClosePath(g)
        nvgCircle(g, 12, 12, 3)
    end,
    boss = function(g)
        nvgRoundedRect(g, 2.5, 4, 19, 13, 2)
        line(g, { 6, 12, 9, 9, 12, 11, 17, 7.5 })
        line(g, { 9, 20, 15, 20 })
    end,
    reserve = function(g)
        nvgRoundedRect(g, 7, 3.5, 10, 9, 2)
        nvgRoundedRect(g, 4.5, 12.5, 15, 4.5, 1.5)
        line(g, { 7, 17, 7, 21 })
        line(g, { 17, 17, 17, 21 })
    end,
    rival = function(g)
        line(g, { 3, 8, 20, 8, 16, 4 })
        line(g, { 21, 16, 4, 16, 8, 20 })
    end,
    team = function(g)
        nvgMoveTo(g, 12, 3)
        nvgQuadTo(g, 15, 5.5, 20, 6)
        nvgLineTo(g, 20, 11)
        nvgQuadTo(g, 20, 17, 12, 21)
        nvgQuadTo(g, 4, 17, 4, 11)
        nvgLineTo(g, 4, 6)
        nvgQuadTo(g, 9, 5.5, 12, 3)
        nvgClosePath(g)
        line(g, { 9, 10, 12, 13, 15, 10 })
        line(g, { 12, 13, 12, 16 })
    end,
    more = function(g)
        for y = 4, 14, 10 do
            for x = 4, 14, 10 do nvgRoundedRect(g, x, y, 6, 6, 1.35) end
        end
    end,
    checkin = function(g)
        nvgRoundedRect(g, 3.5, 5, 17, 16, 2)
        line(g, { 3.5, 9.5, 20.5, 9.5 })
        line(g, { 8, 3, 8, 6.5 })
        line(g, { 16, 3, 16, 6.5 })
        line(g, { 8.5, 15, 11, 17.5, 16, 13 })
    end,
    complaint = function(g)
        nvgMoveTo(g, 5, 4.5)
        nvgQuadTo(g, 3, 4.5, 3, 6.5)
        line(g, { 3, 6.5, 3, 20.5, 7.5, 17, 19, 17 })
        nvgQuadTo(g, 21, 17, 21, 15)
        nvgLineTo(g, 21, 6.5)
        nvgQuadTo(g, 21, 4.5, 19, 4.5)
        nvgClosePath(g)
        line(g, { 12, 8, 12, 10.5 })
        line(g, { 12, 14, 12, 14.1 })
    end,
    notice = function(g)
        nvgMoveTo(g, 6, 12)
        nvgBezierTo(g, 6, 3, 18, 3, 18, 12)
        nvgQuadTo(g, 18, 15, 21, 17)
        nvgLineTo(g, 3, 17)
        nvgQuadTo(g, 6, 15, 6, 12)
        nvgClosePath(g)
        line(g, { 12, 3, 12, 5.3 })
        nvgMoveTo(g, 9.5, 20)
        nvgQuadTo(g, 12, 23, 14.5, 20)
    end,
    medal = function(g)
        nvgCircle(g, 12, 9, 6)
        nvgCircle(g, 12, 9, 2.4)
        line(g, { 7, 13, 4, 21, 8.5, 19, 11, 21, 12, 15 })
        line(g, { 17, 13, 20, 21, 15.5, 19, 13, 21, 12, 15 })
    end,
    expand = function(g)
        line(g, { 3, 9, 3, 3, 9, 3 })
        line(g, { 15, 3, 21, 3, 21, 9 })
        line(g, { 21, 15, 21, 21, 15, 21 })
        line(g, { 9, 21, 3, 21, 3, 15 })
        line(g, { 8.5, 12, 15.5, 12 })
        line(g, { 12, 8.5, 12, 15.5 })
    end,
    upgrade = function(g)
        line(g, { 3.5, 13, 8.5, 8, 12, 11.5, 20.5, 3.5 })
        line(g, { 15, 3.5, 20.5, 3.5, 20.5, 9 })
        line(g, { 5, 20.5, 5, 17 })
        line(g, { 11.5, 20.5, 11.5, 15.5 })
        line(g, { 18, 20.5, 18, 13 })
    end,
    staff = function(g)
        nvgCircle(g, 9.5, 7, 3.3)
        nvgMoveTo(g, 2.5, 20)
        nvgBezierTo(g, 2.5, 12, 16.5, 12, 16.5, 20)
        nvgMoveTo(g, 16.5, 4.5)
        nvgBezierTo(g, 20.5, 4.5, 20.5, 10, 16.5, 10)
        nvgMoveTo(g, 17.5, 14)
        nvgQuadTo(g, 21.5, 15.5, 21.5, 20)
    end,
    marketing = function(g)
        line(g, { 3, 9, 8, 9, 17, 4.5, 17, 16.5, 8, 13, 3, 13, 3, 9 })
        nvgClosePath(g)
        line(g, { 6, 13, 8, 20, 11, 20, 9, 13.4 })
        line(g, { 20.5, 8, 22, 6.5 })
        line(g, { 20.5, 13, 22, 14.5 })
    end,
    shop = function(g)
        nvgRoundedRect(g, 4, 8, 16, 13, 2)
        nvgMoveTo(g, 8, 11)
        nvgLineTo(g, 8, 7)
        nvgBezierTo(g, 8, 1.7, 16, 1.7, 16, 7)
        nvgLineTo(g, 16, 11)
    end,
    wallet = function(g)
        nvgRoundedRect(g, 3, 5, 18, 14, 2.5)
        nvgMoveTo(g, 21, 9)
        nvgLineTo(g, 15, 9)
        nvgBezierTo(g, 11, 9, 11, 15, 15, 15)
        nvgLineTo(g, 21, 15)
        line(g, { 15.6, 12, 15.8, 12 })
    end,
    star = function(g)
        line(g, { 12, 2.5, 15, 8.5, 21.5, 9.5, 16.8, 14, 18, 20.5, 12, 17.4,
            6, 20.5, 7.2, 14, 2.5, 9.5, 9, 8.5, 12, 2.5 })
        nvgClosePath(g)
    end,
    trophy = function(g)
        line(g, { 7, 6, 3, 6, 3, 9 })
        nvgQuadTo(g, 3, 13, 8.5, 13)
        line(g, { 17, 6, 21, 6, 21, 9 })
        nvgQuadTo(g, 21, 13, 15.5, 13)
        line(g, { 7, 3.5, 17, 3.5, 17, 9.5 })
        nvgBezierTo(g, 17, 17, 7, 17, 7, 9.5)
        nvgClosePath(g)
        line(g, { 12, 15.2, 12, 20.5 })
        line(g, { 8, 20.5, 16, 20.5 })
    end,
}

---@class HudGlyphProps : WidgetProps
---@field kind string
---@field tint integer[]?

---@class HudGlyph : Widget
---@overload fun(props: HudGlyphProps): HudGlyph
local Icon = UI.Widget:Extend("HudGlyph")

---@param props HudGlyphProps
function Icon:Init(props)
    self._kind = props.kind
    self._tint = props.tint or colors.icon
    props.kind, props.tint = nil, nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

---@param kind string
function Icon:SetKind(kind)
    self._kind = kind
end

---@param tint integer[]
function Icon:SetTint(tint)
    self._tint = tint
end

---@param nvg NVGContextWrapper
function Icon:Render(nvg)
    local l = self:GetAbsoluteLayout()
    local draw = glyphs[self._kind]
    if not draw or not (l.w > 0 and l.h > 0) then return end
    local scale = math.min(l.w, l.h) / 24
    local c = self._tint
    nvgSave(nvg)
    nvgTranslate(nvg, l.x + (l.w - 24 * scale) * 0.5, l.y + (l.h - 24 * scale) * 0.5)
    nvgScale(nvg, scale, scale)
    nvgBeginPath(nvg)
    draw(nvg)
    nvgStrokeWidth(nvg, scale < 0.8 and 2.05 or 1.75)
    nvgLineCap(nvg, NVG_ROUND)
    nvgLineJoin(nvg, NVG_ROUND)
    nvgStrokeColor(nvg, nvgRGBA(c[1] or 255, c[2] or 255, c[3] or 255, c[4] or 255))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

HudControls.Icon = Icon

---@class HudButtonOptions
---@field icon string
---@field label string
---@field width number?
---@field height number?
---@field dock boolean?
---@field active boolean?
---@field hasDot boolean?
---@field onClick function?
---@field id string?

---@param opts HudButtonOptions
function HudControls.Button(opts)
    local inDock = opts.dock == true
    local active, pressed = opts.active == true, false
    local size = inDock and 26 or 23
    local icon = Icon { kind = opts.icon, width = size, height = size, flexShrink = 0 }
    local lbl = UI.Label {
        text = opts.label, fontSize = inDock and 11.5 or 10.5, fontWeight = inDock and "bold" or "normal",
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        color = colors.label, pointerEvents = "none",
    }
    local dot = opts.hasDot and UITheme.RedDot { size = 9, right = inDock and 5 or -1, top = inDock and 3 or -1 } or nil
    ---@param btn Widget
    local function updateSurface(btn)
        btn:SetStyle({
            backgroundColor = pressed and colors.pressed or (active and colors.active or (inDock and UITheme.C.transparent or colors.surface)),
            borderColor = active and colors.activeEdge or (inDock and UITheme.C.transparent or colors.edge),
        })
    end
    ---@param btn Widget
    local function release(_, btn)
        if not pressed then return end
        pressed = false
        updateSurface(btn)
    end
    local btn = UI.Panel {
        id = opts.id,
        width = opts.width, flexGrow = opts.width and 0 or 1, flexBasis = opts.width and "auto" or 0, minWidth = 0,
        height = opts.height or 48, flexShrink = 0,
        borderWidth = 1, borderRadius = inDock and 9 or 10,
        backgroundColor = UITheme.C.transparent, borderColor = UITheme.C.transparent,
        paddingHorizontal = 1, gap = inDock and 3 or 1,
        flexDirection = "column", alignItems = "center", justifyContent = "center", overflow = "visible",
        children = { icon, lbl, dot },
        onClick = function() if opts.onClick then opts.onClick() end end,
        onPointerDown = function(_, widget)
            pressed = true
            updateSurface(widget)
        end,
        onPointerUp = release, onPointerLeave = release, onPointerCancel = release,
    }
    ---@param value boolean
    local function setActive(value)
        active = value == true
        icon:SetTint(active and UITheme.C.gold or colors.icon)
        lbl:SetFontColor(active and UITheme.C.gold or colors.label)
        updateSurface(btn)
    end
    setActive(active)
    return { btn = btn, icon = icon, lbl = lbl, dot = dot, setActive = setActive }
end

---@param height number
---@param buttons Widget[]
function HudControls.Dock(height, buttons)
    return UI.Panel {
        width = "100%", height = height, paddingHorizontal = 5, paddingVertical = 3, gap = 4,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderRadius = 13, borderWidth = 1, borderColor = colors.edge, backgroundColor = colors.dock,
        overflow = "visible", children = buttons,
    }
end

return HudControls
