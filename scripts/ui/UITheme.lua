-- ============================================================================
-- UITheme: 高透科技灯光线条玻璃 UI 系统（1:1 复刻《推币机的狂欢》Skin.lua 切角烟熏玻璃 + 细光线语言）
--   * 切角高透烟熏玻璃面板/卡片/胶囊 + 顶部1px高光线 + 亮青L形角标 + 底部渐隐霓虹光条 + 柔和外发光
--   * 保留 HD 图标 / 立绘加载器（ui_hd/icons, ui_hd/portraits）与通用交互反馈
-- ============================================================================
local UI = require("urhox-libs/UI")

local UITheme = {}

UITheme.C = {
    transparent   = { 0, 0, 0, 0 },
    backdrop      = { 6, 8, 18, 120 },     -- ~47% 高透微暗遮罩（同步 Skin.UI.overlay），保留底层网吧清晰可见
    text          = { 244, 248, 255, 255 },
    textSub       = { 196, 214, 244, 255 },
    textDim       = { 146, 162, 198, 255 },
    gold          = { 255, 210, 64, 255 },
    amber         = { 255, 184, 68, 255 },
    cyan          = { 80, 220, 255, 255 },
    green         = { 96, 240, 160, 255 },
    red           = { 255, 100, 110, 255 },
    neonPink      = { 255, 96, 196, 255 },
    divider       = { 70, 190, 255, 85 },
    barBg         = { 8, 10, 24, 210 },
    darkText      = { 255, 236, 170, 255 }, -- 主色提亮发光金字（绝不用暗黑字）
    white         = { 244, 248, 255, 255 },
}

-- 按钮/主题语义变体（完全对标《推币机的狂欢》Skin.VARIANTS & Widgets.BTN_TEXT）
UITheme.VARIANTS = {
    gold    = { line = { 255, 204, 72 },  tint = { 120, 84, 16 },  glow = { 255, 190, 60 },  text = { 255, 236, 170, 255 } },
    primary = { line = { 255, 204, 72 },  tint = { 120, 84, 16 },  glow = { 255, 190, 60 },  text = { 255, 236, 170, 255 } },
    cyan    = { line = { 80, 220, 255 },  tint = { 18, 86, 120 },  glow = { 60, 200, 255 },  text = { 205, 245, 255, 255 } },
    magenta = { line = { 255, 96, 196 },  tint = { 110, 24, 84 },  glow = { 255, 80, 190 },  text = { 255, 214, 240, 255 } },
    green   = { line = { 96, 240, 160 },  tint = { 20, 96, 60 },   glow = { 80, 230, 150 },  text = { 205, 255, 225, 255 } },
    danger  = { line = { 255, 100, 110 }, tint = { 110, 24, 34 },  glow = { 255, 80, 90 },   text = { 255, 214, 218, 255 } },
    slate   = { line = { 110, 150, 210 }, tint = { 26, 34, 56 },   glow = { 90, 140, 220 },  text = { 205, 216, 240, 255 } },
    dark    = { line = { 110, 150, 210 }, tint = { 26, 34, 56 },   glow = { 90, 140, 220 },  text = { 205, 216, 240, 255 } },
}

function UITheme.ButtonTextColor(variant)
    local v = UITheme.VARIANTS[variant or "slate"] or UITheme.VARIANTS.slate
    return v.text
end

-- ---------------------------------------------------------------------------
-- NanoVG 切角高透烟熏玻璃基础原语（1:1 复刻《推币机的狂欢》Skin.lua）
-- ---------------------------------------------------------------------------
local GLASS_TOP  = { 22, 28, 46 }
local GLASS_BOT  = { 10, 13, 24 }
local PANEL_TOP  = { 17, 21, 36 }
local PANEL_BOT  = { 8, 10, 19 }
local PANEL_LINE = { 70, 190, 255 }
local PANEL_TICK = { 150, 235, 255 }
local CARD_TOP   = { 22, 27, 44 }
local CARD_BOT   = { 13, 16, 28 }
local CARD_LINE  = { 46, 58, 90 }
local SEL_GOLD   = { 255, 206, 80 }
local SHADOW_COL = { 4, 5, 14 }
local WHITE_RGB  = { 244, 248, 255 }

local function clampAlpha(a, opacity)
    local v = math.floor((a or 255) * (opacity or 1) + 0.5)
    if v < 0 then return 0 elseif v > 255 then return 255 end
    return v
end

local function rgba(col, a, opacity)
    return nvgRGBA(col[1] or 255, col[2] or 255, col[3] or 255, clampAlpha(a ~= nil and a or col[4], opacity))
end

local function Additive(nvg, on)
    if type(nvgGlobalCompositeOperation) == "function" and NVG_LIGHTER ~= nil then
        nvgGlobalCompositeOperation(nvg, on and NVG_LIGHTER or (NVG_SOURCE_OVER or 0))
    end
end

--- 切角矩形路径（左上 / 右下 45 度切角，同《推币机的狂欢》Skin.TechPath）
local function TechPath(nvg, x, y, w, h, c)
    c = math.min(c or 8, w * 0.3, h * 0.45)
    nvgMoveTo(nvg, x + c, y)
    nvgLineTo(nvg, x + w, y)
    nvgLineTo(nvg, x + w, y + h - c)
    nvgLineTo(nvg, x + w - c, y + h)
    nvgLineTo(nvg, x, y + h)
    nvgLineTo(nvg, x, y + c)
    nvgClosePath(nvg)
end
UITheme.TechPath = TechPath

--- 中间亮、两端渐隐的水平光线（同《推币机的狂欢》Skin.LightLine）
local function LightLine(nvg, x, y, w, th, col, a, opacity)
    if w <= 0.5 then return end
    local half = w * 0.5
    local col0 = rgba(col, 0, opacity)
    local colA = rgba(col, a, opacity)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, half, th)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + half, y, col0, colA))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, x + half, y, half, th)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x + half, y, x + w, y, colA, col0))
    nvgFill(nvg)
end
UITheme.LightLine = LightLine

local PRESET_TO_BTN_VARIANT = {
    btn_gold    = "gold",
    nav_sel     = "gold",
    btn_cyan    = "cyan",
    btn_magenta = "magenta",
    btn_green   = "green",
    btn_danger  = "danger",
    btn_slate   = "slate",
}

local function drawGlassButton(nvg, x, y, w, h, variant, opt, op)
    local v = UITheme.VARIANTS[variant or "gold"] or UITheme.VARIANTS.gold
    local isDark = (variant == "slate" or variant == "dark")
    local acc = (isDark and opt.accent and UITheme.VARIANTS[opt.accent]) or v
    local c = math.min(9, h * 0.28)
    local yOff = opt.pressed and 1.5 or 0
    local by = y + yOff

    -- 柔和外发光（非暗色且未禁用）
    if not isDark and not opt.disabled then
        Additive(nvg, true)
        nvgBeginPath(nvg)
        nvgRect(nvg, x - 10, by - 8, w + 20, h + 16)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, by, w, h, c, 12,
            rgba(v.glow, opt.pressed and 95 or 65, op), rgba(v.glow, 0, op)))
        nvgFill(nvg)
        Additive(nvg, false)
    end

    -- 高透烟熏玻璃底（亮色按钮主色微染，暗色按钮深烟熏透玻，透出底层网吧场景）
    nvgBeginPath(nvg)
    TechPath(nvg, x, by, w, h, c)
    if isDark then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + h,
            rgba(GLASS_TOP, 178, op), rgba(GLASS_BOT, 198, op)))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + h,
            rgba(v.tint, 195, op), rgba(GLASS_BOT, 208, op)))
    end
    nvgFill(nvg)

    -- 由下往上的主色内发光（让激活按键底部“亮着”）
    if not isDark then
        nvgBeginPath(nvg)
        TechPath(nvg, x, by, w, h, c)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by + h, x, by + h * 0.35,
            rgba(v.line, opt.pressed and 120 or 92, op), rgba(v.line, 0, op)))
        nvgFill(nvg)
    end

    -- 顶部 1px 玻璃高光线
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + c + 2, by + 1.5)
    nvgLineTo(nvg, x + w - 3, by + 1.5)
    nvgStrokeColor(nvg, rgba(WHITE_RGB, opt.disabled and 20 or 60, op))
    nvgStrokeWidth(nvg, 1)
    nvgStroke(nvg)

    -- 切角细光线描边
    nvgBeginPath(nvg)
    TechPath(nvg, x + 0.5, by + 0.5, w - 1, h - 1, c)
    nvgStrokeColor(nvg, rgba(isDark and acc.line or v.line, isDark and 130 or 240, op))
    nvgStrokeWidth(nvg, isDark and 1.0 or 1.4)
    nvgStroke(nvg)

    -- 底部渐隐光条
    LightLine(nvg, x + w * 0.12, by + h - 2.5, w * 0.76, 2,
        isDark and acc.line or v.line, isDark and 165 or 255, op)
end

--- 绘制高透切角烟熏玻璃框体（同步《推币机的狂欢》Skin.Draw）
function UITheme.DrawGlass(nvg, presetName, x, y, w, h, opt)
    if w <= 0 or h <= 0 then return end
    opt = opt or {}
    local op = opt.opacity ~= nil and opt.opacity or 1

    local btnVar = PRESET_TO_BTN_VARIANT[presetName]
    if btnVar then
        drawGlassButton(nvg, x, y, w, h, btnVar, opt, op)
        return
    end

    if presetName == "dock" then
        -- 底部高透玻璃托条：顶部渐隐亮线 + 向上青蓝柔光（同 Skin.Draw "cloth"）
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            rgba(PANEL_TOP, 188, op), rgba(PANEL_BOT, 215, op)))
        nvgFill(nvg)
        LightLine(nvg, x, y, w, 1.5, PANEL_LINE, 230, op)
        Additive(nvg, true)
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, 10)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + 10,
            rgba(PANEL_LINE, 44, op), rgba(PANEL_LINE, 0, op)))
        nvgFill(nvg)
        Additive(nvg, false)
        return
    end

    if presetName == "pill" then
        -- 信息胶囊 / 横幅（同 Skin.Draw "banner"）
        local c = math.min(8, h * 0.30)
        local acc = (opt.accent and UITheme.VARIANTS[opt.accent] and UITheme.VARIANTS[opt.accent].line) or PANEL_LINE
        nvgBeginPath(nvg)
        TechPath(nvg, x, y, w, h, c)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            rgba(GLASS_TOP, 176, op), rgba(GLASS_BOT, 198, op)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        TechPath(nvg, x + 0.5, y + 0.5, w - 1, h - 1, c)
        nvgStrokeColor(nvg, rgba(acc, 220, op))
        nvgStrokeWidth(nvg, 1.2)
        nvgStroke(nvg)
        LightLine(nvg, x + w * 0.12, y + h - 2, w * 0.76, 1.8, acc, 250, op)
        return
    end

    if presetName == "cell" or presetName == "cell_sel" then
        -- 卡片 / 格子（同 Skin.Draw "card"：顶部光条 + 极淡底色染色 + 选中金框内发光）
        local isSel = (presetName == "cell_sel")
        local acc = isSel and SEL_GOLD
            or (opt.accent and UITheme.VARIANTS[opt.accent] and UITheme.VARIANTS[opt.accent].line)
            or PANEL_LINE
        local c = math.min(8, h * 0.18)
        local yOff = opt.pressed and 1.2 or 0
        local by = y + yOff
        local bh = math.max(4, h - yOff)

        nvgBeginPath(nvg)
        TechPath(nvg, x, by, w, bh, c)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
            rgba(CARD_TOP, isSel and 196 or 176, op),
            rgba(CARD_BOT, isSel and 212 or 198, op)))
        nvgFill(nvg)

        -- 顶部淡染光晕 + 顶部光条
        nvgBeginPath(nvg)
        TechPath(nvg, x, by, w, bh, c)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh * 0.6,
            rgba(acc, isSel and 36 or 26, op), rgba(acc, 0, op)))
        nvgFill(nvg)
        LightLine(nvg, x + c, by + 0.5, w - c * 2, 2, acc, isSel and 245 or 220, op)

        if opt.bottomLine then
            LightLine(nvg, x + w * 0.14, by + bh - 2.2, w * 0.72, 2, acc, 225, op)
        end

        nvgBeginPath(nvg)
        TechPath(nvg, x + 0.5, by + 0.5, w - 1, bh - 1, c)
        nvgStrokeColor(nvg, rgba(isSel and SEL_GOLD or CARD_LINE, isSel and 255 or 225, op))
        nvgStrokeWidth(nvg, isSel and 1.8 or 1.0)
        nvgStroke(nvg)

        if isSel then
            nvgBeginPath(nvg)
            TechPath(nvg, x + 1, by + 1, w - 2, bh - 2, c)
            nvgFillPaint(nvg, nvgBoxGradient(nvg, x, by, w, bh, c, math.min(w, bh) * 0.3,
                rgba(SEL_GOLD, 0, op), rgba(SEL_GOLD, 62, op)))
            nvgFill(nvg)
        end
        return
    end

    -- 弹窗 / 浮空 HUD 容器（同 Skin.Draw "panel"：切角烟熏玻璃 + 极淡扫描纹 + 细青描边 + 亮青L形角标 + 顶光条）
    local isHud = (presetName == "hud_panel")
    local c = math.min(isHud and 10 or 16, w * 0.06, h * 0.28)

    nvgBeginPath(nvg)
    TechPath(nvg, x, y + 4, w, h, c)
    nvgFillColor(nvg, rgba(SHADOW_COL, isHud and 95 or 145, op))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    TechPath(nvg, x, y, w, h, c)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        rgba(PANEL_TOP, isHud and 170 or 214, op),
        rgba(PANEL_BOT, isHud and 194 or 228, op)))
    nvgFill(nvg)

    if not isHud and h >= 72 then
        nvgBeginPath(nvg)
        for ly = y + 6, y + h - 4, 6 do
            nvgRect(nvg, x + 3, ly, w - 6, 1)
        end
        nvgFillColor(nvg, rgba(WHITE_RGB, 6, op))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    TechPath(nvg, x + 0.5, y + 0.5, w - 1, h - 1, c)
    nvgStrokeColor(nvg, rgba(PANEL_LINE, isHud and 125 or 115, op))
    nvgStrokeWidth(nvg, 1)
    nvgStroke(nvg)

    local tk = math.min(isHud and 12 or 22, w * 0.08, h * 0.25)
    if tk >= 4 then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + c * 0.3, y + c + tk)
        nvgLineTo(nvg, x + 0.5, y + c)
        nvgLineTo(nvg, x + c, y + 0.5)
        nvgLineTo(nvg, x + c + tk, y + 0.5)
        nvgMoveTo(nvg, x + w - c - tk, y + h - 0.5)
        nvgLineTo(nvg, x + w - c, y + h - 0.5)
        nvgLineTo(nvg, x + w - 0.5, y + h - c)
        nvgLineTo(nvg, x + w - 0.5, y + h - c - tk)
        nvgStrokeColor(nvg, rgba(PANEL_TICK, isHud and 220 or 240, op))
        nvgStrokeWidth(nvg, isHud and 1.6 or 2.0)
        nvgStroke(nvg)
    end

    LightLine(nvg, x + w * 0.2, y + 0.5, w * 0.6, 1.5, PANEL_TICK, 205, op)
end

function UITheme.DrawNineSlice(nvg, presetName, x, y, w, h, tint, opacity, opt)
    local o = opt and {
        opacity    = opacity,
        accent     = opt.accent,
        pressed    = opt.pressed,
        disabled   = opt.disabled,
        bottomLine = opt.bottomLine,
    } or { opacity = opacity }
    UITheme.DrawGlass(nvg, presetName, x, y, w, h, o)
end

-- ---------------------------------------------------------------------------
-- HD 图标与立绘加载器（保留 ui_hd/icons 与 ui_hd/portraits）
-- ---------------------------------------------------------------------------
local hdImages = {}
local hdFailed = {}
local hdRetries = {}

function UITheme.ResolvePath(path)
    if type(path) ~= "string" or path == "" then return "" end
    local sub = (path:sub(1, 9) == "Textures/") and path:sub(10) or path
    if sub:sub(1, 6) == "icons/" or sub:sub(1, 10) == "portraits/" or sub:sub(1, 7) == "frames/" then
        return "Textures/ui_hd/" .. sub
    end
    if path:sub(1, 9) == "Textures/" then return path end
    if path:sub(1, 6) == "ui_hd/" or path:sub(1, 7) == "wangba/" then
        return "Textures/" .. path
    end
    return path
end

function UITheme.LoadHDImage(nvg, path)
    path = UITheme.ResolvePath(path)
    if path == "" then return nil end
    local rec = hdImages[path]
    if rec then
        if nvgImageSize then
            local w, h = nvgImageSize(nvg, rec.handle)
            if w and w > 0 and h and h > 0 then
                rec.w, rec.h = w, h
            end
        end
        return rec
    end
    if hdFailed[path] then return nil end
    local handle = nvgCreateImage(nvg, path, 0)
    if not handle or handle <= 0 then
        local prev = hdRetries[path] or 0
        if prev == 0 and cache and cache.GetResource then
            pcall(function() cache:GetResource("Texture2D", path) end)
        end
        local tries = prev + 1
        hdRetries[path] = tries
        if tries >= 240 then hdFailed[path] = true end
        return nil
    end
    local iw, ih = 16, 16
    if nvgImageSize then
        local w, h = nvgImageSize(nvg, handle)
        if w and w > 0 and h and h > 0 then iw, ih = w, h end
    end
    rec = { handle = handle, w = iw, h = ih }
    hdImages[path] = rec
    return rec
end

function UITheme.DrawImageFit(nvg, path, x, y, w, h, alpha, fit)
    local img = UITheme.LoadHDImage(nvg, path)
    if not img or w <= 0 or h <= 0 then return end
    local scale = (fit == "cover") and math.max(w / img.w, h / img.h) or math.min(w / img.w, h / img.h)
    local dw, dh = img.w * scale, img.h * scale
    local dx, dy = x + (w - dw) * 0.5, y + (h - dh) * 0.5
    local pat = nvgImagePattern(nvg, dx, dy, dw, dh, 0, img.handle, alpha or 1)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, pat)
    nvgFill(nvg)
end

-- ---------------------------------------------------------------------------
-- 通用高透玻璃背景子控件（始终挂在容器底层 pointerEvents="none"）
-- ---------------------------------------------------------------------------
local NineSlice = UI.Widget:Extend("NineSliceBg")

function NineSlice:Init(props)
    props = props or {}
    local preset = props.preset or "panel"
    local tint = props.tint
    local alpha = props.opacity or 1
    local accent = props.accent
    local bottomLine = props.bottomLine
    props.preset = nil
    props.tint = nil
    props.opacity = nil
    props.accent = nil
    props.bottomLine = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._preset = preset
    self._tint = tint
    self._alpha = alpha
    self._accent = accent
    self._bottomLine = bottomLine
    self._pressed = false
    self._disabled = false
end

function NineSlice:SetPreset(preset, tint, opacity, accent)
    self._preset = preset or self._preset
    if tint ~= nil then self._tint = tint end
    if opacity ~= nil then self._alpha = opacity end
    if accent ~= nil then self._accent = accent end
end

function NineSlice:Render(nvg)
    local l = self:GetAbsoluteLayout()
    UITheme.DrawGlass(nvg, self._preset, l.x, l.y, l.w, l.h, {
        opacity    = self._alpha,
        accent     = self._accent,
        pressed    = self._pressed,
        disabled   = self._disabled,
        bottomLine = self._bottomLine,
    })
end
UITheme.NineSlice = NineSlice

-- ---------------------------------------------------------------------------
-- HDImage 控件（线性平滑彩绘图标与立绘）
-- ---------------------------------------------------------------------------
local HDImage = UI.Widget:Extend("HDImage")

function HDImage:Init(props)
    props = props or {}
    local src = UITheme.ResolvePath(props.src or "")
    local alpha = props.alpha or 1
    local fit = props.fit or "contain"
    props.src = nil
    props.alpha = nil
    props.fit = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self._src = src
    self._alpha = alpha
    self._fit = fit
end

function HDImage:SetSource(src, alpha)
    self._src = UITheme.ResolvePath(src or "")
    if alpha ~= nil then self._alpha = alpha end
end

function HDImage:Render(nvg)
    if self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, self._alpha, self._fit)
end
UITheme.HDImage = HDImage

-- ---------------------------------------------------------------------------
-- 精致 NanoVG 程序化矢量图标（替代 Emoji，零缺字/高锐度霓虹科技质感）
-- ---------------------------------------------------------------------------
local VectorIcon = UI.Widget:Extend("VectorIcon")

function VectorIcon:Init(props)
    props = props or {}
    local kind = props.kind or "shield"
    local color = props.color
    props.kind = nil
    props.color = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self._kind = kind
    self._color = color
end

function VectorIcon:SetKind(kind)
    if self._kind ~= kind then self._kind = kind end
end

function VectorIcon:SetColor(col)
    self._color = col
end

function VectorIcon:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 2 or l.h <= 2 then return end
    local cx = l.x + l.w * 0.5
    local cy = l.y + l.h * 0.5
    local s = math.min(l.w, l.h) * 0.44
    local k = self._kind

    if k == "diamond" then
        local cTop = self._color or nvgRGBA(130, 238, 255, 255)
        local cBot = nvgRGBA(255, 212, 82, 255)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.62, cy - s * 0.80)
        nvgLineTo(nvg, cx + s * 0.62, cy - s * 0.80)
        nvgLineTo(nvg, cx + s * 1.00, cy - s * 0.16)
        nvgLineTo(nvg, cx, cy + s * 0.96)
        nvgLineTo(nvg, cx - s * 1.00, cy - s * 0.16)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - s, cx, cy + s, cTop, cBot))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.1)
        nvgStrokeColor(nvg, nvgRGBA(235, 250, 255, 240))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.96, cy - s * 0.16)
        nvgLineTo(nvg, cx + s * 0.96, cy - s * 0.16)
        nvgMoveTo(nvg, cx - s * 0.36, cy - s * 0.78)
        nvgLineTo(nvg, cx, cy + s * 0.92)
        nvgLineTo(nvg, cx + s * 0.36, cy - s * 0.78)
        nvgStrokeWidth(nvg, 0.85)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 165))
        nvgStroke(nvg)
    elseif k == "shield" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy - s * 0.96)
        nvgLineTo(nvg, cx + s * 0.84, cy - s * 0.62)
        nvgLineTo(nvg, cx + s * 0.72, cy + s * 0.24)
        nvgLineTo(nvg, cx, cy + s * 0.98)
        nvgLineTo(nvg, cx - s * 0.72, cy + s * 0.24)
        nvgLineTo(nvg, cx - s * 0.84, cy - s * 0.62)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - s, cx, cy + s,
            nvgRGBA(255, 118, 128, 255), nvgRGBA(184, 34, 52, 255)))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.15)
        nvgStrokeColor(nvg, nvgRGBA(255, 224, 150, 240))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.12, cy - s * 0.44, s * 0.24, s * 0.56, s * 0.10)
        nvgCircle(nvg, cx, cy + s * 0.36, s * 0.13)
        nvgFillColor(nvg, nvgRGBA(255, 248, 232, 250))
        nvgFill(nvg)
    elseif k == "flame" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx + s * 0.12, cy - s * 0.98)
        nvgBezierTo(nvg, cx + s * 0.92, cy - s * 0.24, cx + s * 0.84, cy + s * 0.86, cx, cy + s * 0.96)
        nvgBezierTo(nvg, cx - s * 0.84, cy + s * 0.86, cx - s * 0.86, cy + s * 0.02, cx - s * 0.30, cy - s * 0.44)
        nvgBezierTo(nvg, cx - s * 0.22, cy - s * 0.14, cx - s * 0.04, cy - s * 0.18, cx + s * 0.12, cy - s * 0.98)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - s, cx, cy + s,
            nvgRGBA(255, 226, 98, 255), nvgRGBA(246, 96, 38, 255)))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 0.9)
        nvgStrokeColor(nvg, nvgRGBA(255, 244, 185, 225))
        nvgStroke(nvg)
    elseif k == "bolt" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx + s * 0.22, cy - s * 0.96)
        nvgLineTo(nvg, cx - s * 0.68, cy + s * 0.10)
        nvgLineTo(nvg, cx - s * 0.04, cy + s * 0.10)
        nvgLineTo(nvg, cx - s * 0.24, cy + s * 0.96)
        nvgLineTo(nvg, cx + s * 0.68, cy - s * 0.10)
        nvgLineTo(nvg, cx + s * 0.04, cy - s * 0.10)
        nvgClosePath(nvg)
        local c = self._color
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - s, cx, cy + s,
            c or nvgRGBA(120, 240, 255, 255), c or nvgRGBA(255, 214, 72, 255)))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 0.85)
        nvgStrokeColor(nvg, nvgRGBA(240, 252, 255, 220))
        nvgStroke(nvg)
    elseif k == "warn" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy - s * 0.92)
        nvgLineTo(nvg, cx + s * 0.94, cy + s * 0.80)
        nvgLineTo(nvg, cx - s * 0.94, cy + s * 0.80)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - s, cx, cy + s,
            nvgRGBA(255, 206, 76, 255), nvgRGBA(232, 92, 68, 255)))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(255, 242, 186, 235))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.10, cy - s * 0.34, s * 0.20, s * 0.56, s * 0.08)
        nvgCircle(nvg, cx, cy + s * 0.44, s * 0.12)
        nvgFillColor(nvg, nvgRGBA(36, 18, 8, 250))
        nvgFill(nvg)
    elseif k == "clock" then
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, s * 0.84)
        nvgFillColor(nvg, nvgRGBA(22, 46, 78, 220))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.35)
        nvgStrokeColor(nvg, self._color or nvgRGBA(98, 224, 255, 245))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy - s * 0.46)
        nvgLineTo(nvg, cx, cy + s * 0.02)
        nvgLineTo(nvg, cx + s * 0.38, cy + s * 0.22)
        nvgStrokeWidth(nvg, 1.35)
        nvgStrokeColor(nvg, nvgRGBA(244, 250, 255, 245))
        nvgStroke(nvg)
    else -- "play"
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.52, cy - s * 0.78)
        nvgLineTo(nvg, cx + s * 0.78, cy)
        nvgLineTo(nvg, cx - s * 0.52, cy + s * 0.78)
        nvgClosePath(nvg)
        nvgFillColor(nvg, self._color or nvgRGBA(46, 22, 4, 245))
        nvgFill(nvg)
    end
end
UITheme.VectorIcon = VectorIcon

-- ---------------------------------------------------------------------------
-- 极小未读红点角标（<=14px 圆形红点，带白边）
-- ---------------------------------------------------------------------------
local RedDot = UI.Widget:Extend("RedDotBadge")

function RedDot:Init(props)
    props = props or {}
    local sz = props.size or 13
    props.position = "absolute"
    props.right = props.right or -3
    props.top = props.top or -3
    props.width = sz
    props.height = sz
    props.zIndex = 25
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function RedDot:Render(nvg)
    local l = self:GetAbsoluteLayout()
    local cx, cy, r = l.x + l.w * 0.5, l.y + l.h * 0.5, math.min(l.w, l.h) * 0.48
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, r)
    nvgFillColor(nvg, nvgRGBA(255, 58, 82, 255))
    nvgFill(nvg)
    nvgStrokeColor(nvg, nvgRGBA(255, 236, 240, 255))
    nvgStrokeWidth(nvg, 1.4)
    nvgStroke(nvg)
end
UITheme.RedDot = RedDot

-- ---------------------------------------------------------------------------
-- 高透切角灯光线条按钮工厂（1:1 复刻《推币机的狂欢》NeoButton）
-- ---------------------------------------------------------------------------
local function variantToPreset(v)
    if v == "gold" or v == "primary" then return "btn_gold" end
    if v == "cyan" then return "btn_cyan" end
    if v == "magenta" then return "btn_magenta" end
    if v == "green" then return "btn_green" end
    if v == "danger" then return "btn_danger" end
    return "btn_slate"
end

function UITheme.Button(opts)
    local variant = opts.variant or "slate"
    local frameBg = NineSlice { preset = variantToPreset(variant), accent = opts.accent }
    local lbl = UI.Label {
        text = opts.text or "确定",
        fontSize = opts.fontSize or 15,
        fontWeight = "bold",
        color = UITheme.ButtonTextColor(variant),
        textAlign = "center",
        width = "100%",
        whiteSpace = "nowrap",
        overflow = "hidden",
        pointerEvents = "none",
    }
    local btn
    btn = UI.Panel {
        id = opts.id,
        width = opts.width,
        minWidth = opts.minWidth,
        height = opts.height or 36,
        flexGrow = opts.flexGrow or 0,
        flexBasis = opts.flexBasis or "auto",
        flexShrink = opts.flexShrink,
        alignSelf = opts.alignSelf,
        paddingHorizontal = opts.paddingHorizontal or 10,
        paddingBottom = opts.paddingBottom or ((opts.height and opts.height <= 34) and 1 or 2),
        justifyContent = "center",
        alignItems = "center",
        borderWidth = 0,
        backgroundColor = UITheme.C.transparent,
        transition = "scale 0.1s easeOut",
        overflow = "visible",
        children = { frameBg, lbl },
        onPointerDown = function(_, w)
            if not btn._disabled then
                frameBg._pressed = true
                w:SetStyle({ scale = 0.94 })
                lbl:SetStyle({ translateY = 1.5 })
            end
        end,
        onPointerUp = function(_, w)
            frameBg._pressed = false
            w:SetStyle({ scale = 1.0 })
            lbl:SetStyle({ translateY = 0 })
        end,
        onPointerLeave = function(_, w)
            frameBg._pressed = false
            w:SetStyle({ scale = 1.0 })
            lbl:SetStyle({ translateY = 0 })
        end,
        onClick = function(w, ev)
            if btn._disabled then return end
            if opts.onClick then opts.onClick(w, ev) end
        end,
    }
    btn._frameBg = frameBg
    btn._label = lbl
    btn._disabled = false
    btn._variant = variant
    function btn:SetLabel(txt)
        lbl:SetText(txt)
    end
    function btn:SetVariant(v)
        btn._variant = v or "slate"
        if btn._disabled then
            frameBg:SetPreset("btn_slate", nil, 0.50)
            lbl:SetFontColor(UITheme.C.textDim)
        else
            frameBg:SetPreset(variantToPreset(btn._variant), nil, 1.0)
            lbl:SetFontColor(UITheme.ButtonTextColor(btn._variant))
        end
    end
    function btn:SetBtnDisabled(dis)
        btn._disabled = not not dis
        frameBg._disabled = btn._disabled
        frameBg:SetPreset(btn._disabled and "btn_slate" or variantToPreset(btn._variant), nil, btn._disabled and 0.50 or 1.0)
        lbl:SetFontColor(btn._disabled and UITheme.C.textDim or UITheme.ButtonTextColor(btn._variant))
    end
    return btn
end

-- ---------------------------------------------------------------------------
-- 辅助文本格式化
-- ---------------------------------------------------------------------------
function UITheme.FormatCash(v)
    local n = math.floor((v or 0) + 0.5)
    local neg = n < 0
    if neg then n = -n end
    local s
    if n >= 10000000 then
        s = string.format("%.1f千万", n / 10000000)
    elseif n >= 100000 then
        s = string.format("%.1f万", n / 10000)
    else
        s = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
        if s:sub(1, 1) == "," then s = s:sub(2) end
    end
    return (neg and "-¥" or "¥") .. s
end

function UITheme.Utf8Trunc(str, maxChars)
    if type(str) ~= "string" then return "" end
    local len = utf8.len(str)
    if not len or len <= maxChars then return str end
    local off = utf8.offset(str, maxChars)
    if not off then return str end
    return str:sub(1, off - 1) .. "…"
end

return UITheme
