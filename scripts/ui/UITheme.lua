-- ============================================================================
-- UITheme: 高透科技灯光线条玻璃 UI 系统（1:1 复刻《推币机的狂欢》Skin.lua 切角烟熏玻璃 + 细光线语言）
--   * 切角高透烟熏玻璃面板/卡片/胶囊 + 顶部1px高光线 + 亮青L形角标 + 底部渐隐霓虹光条 + 柔和外发光
--   * 保留 HD 图标 / 立绘加载器（ui_hd/icons, ui_hd/portraits）与通用交互反馈
-- ============================================================================
local UI = require("urhox-libs/UI")

local UITheme = {}

UITheme.C = {
    transparent   = { 0, 0, 0, 0 },
    backdrop      = { 10, 12, 18, 128 },     -- 通透柔暗背景遮罩
    text          = { 246, 245, 242, 255 },  -- 柔暖象牙白（告别刺眼冷白）
    textSub       = { 212, 214, 222, 255 },  -- 高可读暖银灰
    textDim       = { 168, 172, 184, 255 },  -- 柔中灰
    gold          = { 252, 206, 86, 255 },   -- 温润哑光金
    amber         = { 246, 178, 84, 255 },
    cyan          = { 122, 212, 246, 255 },  -- 柔和清透天蓝
    green         = { 116, 226, 158, 255 },  -- 清透薄荷绿
    red           = { 246, 114, 118, 255 },  -- 柔和珊瑚红
    neonPink      = { 236, 134, 188, 255 },
    divider       = { 255, 255, 255, 58 },   -- 纯净半透白细分隔线
    barBg         = { 255, 255, 255, 38 },
    darkText      = { 42, 22, 6, 255 },      -- 暖金主按钮高对比深棕文字
    white         = { 246, 245, 242, 255 },
}

-- 按钮/主题语义变体（温润透亮烟灰磨砂 + 唯一实心暖金焦点）
UITheme.VARIANTS = {
    gold    = { line = { 255, 232, 156 }, tint = { 246, 206, 98 }, glow = { 246, 194, 68 }, text = { 42, 22, 6, 255 } },
    primary = { line = { 255, 232, 156 }, tint = { 246, 206, 98 }, glow = { 246, 194, 68 }, text = { 42, 22, 6, 255 } },
    cyan    = { line = { 132, 214, 246 }, tint = { 54, 78, 96 },   glow = { 122, 212, 246 }, text = { 232, 246, 255, 255 } },
    magenta = { line = { 232, 146, 196 }, tint = { 82, 54, 76 },   glow = { 232, 146, 196 }, text = { 248, 234, 244, 255 } },
    green   = { line = { 122, 224, 162 }, tint = { 44, 82, 66 },   glow = { 116, 226, 158 }, text = { 228, 252, 236, 255 } },
    danger  = { line = { 246, 126, 128 }, tint = { 96, 48, 52 },   glow = { 246, 114, 118 }, text = { 255, 234, 234, 255 } },
    slate   = { line = { 255, 255, 255 }, tint = { 66, 68, 76 },   glow = { 255, 255, 255 }, text = { 242, 241, 238, 255 } },
    dark    = { line = { 255, 255, 255 }, tint = { 66, 68, 76 },   glow = { 255, 255, 255 }, text = { 242, 241, 238, 255 } },
}

function UITheme.ButtonTextColor(variant)
    local v = UITheme.VARIANTS[variant or "slate"] or UITheme.VARIANTS.slate
    return v.text
end

-- ---------------------------------------------------------------------------
-- NanoVG 温润烟灰磨砂玻璃基础原语（清爽高级质感，柔和圆角 + 顶高光）
-- ---------------------------------------------------------------------------
local GLASS_TOP  = { 74, 74, 82 }
local GLASS_BOT  = { 46, 48, 56 }
local PANEL_TOP  = { 56, 58, 66 }
local PANEL_BOT  = { 34, 36, 44 }
local PANEL_LINE = { 255, 255, 255 }
local PANEL_TICK = { 248, 206, 98 }
local CARD_TOP   = { 72, 72, 80 }
local CARD_BOT   = { 46, 48, 56 }
local CARD_LINE  = { 255, 255, 255 }
local SEL_GOLD   = { 248, 206, 98 }
local SHADOW_COL = { 4, 6, 12 }
local WHITE_RGB  = { 255, 255, 255 }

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
    btn_cyan    = "cyan",
    btn_magenta = "magenta",
    btn_green   = "green",
    btn_danger  = "danger",
    btn_slate   = "slate",
}

local function drawGlassButton(nvg, x, y, w, h, variant, opt, op)
    local v = UITheme.VARIANTS[variant or "gold"] or UITheme.VARIANTS.gold
    local isGold = (variant == "gold" or variant == "primary")
    local isDark = (variant == "slate" or variant == "dark")
    local r = math.min(10, h * 0.28)
    local yOff = opt.pressed and 1.2 or 0
    local by = y + yOff
    local bh = math.max(4, h - yOff)

    if isGold and not opt.disabled then
        Additive(nvg, true)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 4, by - 3, w + 8, bh + 6, r + 3)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, by, w, bh, r, 8,
            rgba(v.glow, opt.pressed and 64 or 42, op), rgba(v.glow, 0, op)))
        nvgFill(nvg)
        Additive(nvg, false)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, by, w, bh, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
            nvgRGBA(250, 214, 108, clampAlpha(255, op)),
            nvgRGBA(224, 158, 42, clampAlpha(255, op))))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, by + 1.2, math.max(0, w - 4), bh * 0.42, math.max(2, r - 2))
        nvgFillColor(nvg, nvgRGBA(255, 252, 236, clampAlpha(78, op)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.5, by + 0.5, w - 1, bh - 1, r)
        nvgStrokeColor(nvg, nvgRGBA(255, 244, 198, clampAlpha(220, op)))
        nvgStrokeWidth(nvg, 1.0)
        nvgStroke(nvg)
        return
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, by, w, bh, r)
    if isDark or opt.disabled then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
            nvgRGBA(76, 76, 84, clampAlpha(opt.disabled and 130 or 186, op)),
            nvgRGBA(50, 52, 60, clampAlpha(opt.disabled and 150 or 204, op))))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
            rgba(v.tint, 192, op),
            nvgRGBA(44, 46, 54, clampAlpha(210, op))))
    end
    nvgFill(nvg)

    -- 顶部 1px 清晰柔白高光线
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, by + 0.8)
    nvgLineTo(nvg, x + w - r, by + 0.8)
    nvgStrokeColor(nvg, rgba(WHITE_RGB, opt.disabled and 48 or 120, op))
    nvgStrokeWidth(nvg, 0.9)
    nvgStroke(nvg)

    -- 清晰细边框（中性或克制语义）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, by + 0.5, w - 1, bh - 1, r)
    if isDark or opt.disabled then
        nvgStrokeColor(nvg, rgba(WHITE_RGB, opt.disabled and 42 or 88, op))
    else
        nvgStrokeColor(nvg, rgba(v.line, 185, op))
    end
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)
end

--- 绘制温润烟灰磨砂玻璃框体
function UITheme.DrawGlass(nvg, presetName, x, y, w, h, opt)
    if w <= 0 or h <= 0 then return end
    opt = opt or {}
    local op = opt.opacity ~= nil and opt.opacity or 1

    local btnVar = PRESET_TO_BTN_VARIANT[presetName]
    if btnVar then
        drawGlassButton(nvg, x, y, w, h, btnVar, opt, op)
        return
    end

    if presetName == "nav_sel" then
        local r = math.min(10, h * 0.28)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(92, 80, 56, clampAlpha(204, op)),
            nvgRGBA(54, 48, 38, clampAlpha(218, op))))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + r, y + 0.8)
        nvgLineTo(nvg, x + w - r, y + 0.8)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, clampAlpha(115, op)))
        nvgStrokeWidth(nvg, 0.9)
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
        nvgStrokeColor(nvg, rgba(SEL_GOLD, 225, op))
        nvgStrokeWidth(nvg, 1.2)
        nvgStroke(nvg)
        return
    end

    if presetName == "dock" then
        local r = math.min(12, h * 0.22)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(42, 44, 52, clampAlpha(210, op)),
            nvgRGBA(24, 26, 32, clampAlpha(228, op))))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + r, y + 0.8)
        nvgLineTo(nvg, x + w - r, y + 0.8)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, clampAlpha(92, op)))
        nvgStrokeWidth(nvg, 1.0)
        nvgStroke(nvg)
        return
    end

    if presetName == "pill" then
        local r = math.min(12, h * 0.48)
        local acc = opt.accent and UITheme.VARIANTS[opt.accent] and UITheme.VARIANTS[opt.accent].line
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            rgba(GLASS_TOP, 186, op), rgba(GLASS_BOT, 202, op)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + r, y + 0.8)
        nvgLineTo(nvg, x + w - r, y + 0.8)
        nvgStrokeColor(nvg, rgba(WHITE_RGB, 118, op))
        nvgStrokeWidth(nvg, 0.9)
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
        nvgStrokeColor(nvg, acc and rgba(acc, 165, op) or rgba(WHITE_RGB, 95, op))
        nvgStrokeWidth(nvg, 1.0)
        nvgStroke(nvg)
        return
    end

    if presetName == "cell" or presetName == "cell_sel" then
        local isSel = (presetName == "cell_sel")
        local r = math.min(11, h * 0.22)
        local yOff = opt.pressed and 1.0 or 0
        local by = y + yOff
        local bh = math.max(4, h - yOff)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, by, w, bh, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
            rgba(CARD_TOP, isSel and 198 or 182, op),
            rgba(CARD_BOT, isSel and 212 or 198, op)))
        nvgFill(nvg)

        if isSel then
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, x, by, w, bh, r)
            nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh * 0.65,
                rgba(SEL_GOLD, 26, op), rgba(SEL_GOLD, 0, op)))
            nvgFill(nvg)
        end

        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + r, by + 0.8)
        nvgLineTo(nvg, x + w - r, by + 0.8)
        nvgStrokeColor(nvg, rgba(WHITE_RGB, isSel and 140 or 115, op))
        nvgStrokeWidth(nvg, 0.9)
        nvgStroke(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.5, by + 0.5, w - 1, bh - 1, r)
        nvgStrokeColor(nvg, isSel and rgba(SEL_GOLD, 235, op) or rgba(CARD_LINE, 82, op))
        nvgStrokeWidth(nvg, isSel and 1.35 or 0.95)
        nvgStroke(nvg)
        return
    end

    -- 弹窗 / 浮空 HUD 容器（温润平滑圆角烟灰磨砂 + 顶部玻璃高光）
    local isHud = (presetName == "hud_panel")
    local r = isHud and 11 or 14

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y + 3, w, h, r)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y + 2, w, h, r, 12,
        rgba(SHADOW_COL, isHud and 95 or 145, op), rgba(SHADOW_COL, 0, op)))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        rgba(PANEL_TOP, isHud and 182 or 224, op),
        rgba(PANEL_BOT, isHud and 200 or 236, op)))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, y + 0.8)
    nvgLineTo(nvg, x + w - r, y + 0.8)
    nvgStrokeColor(nvg, rgba(WHITE_RGB, 125, op))
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeColor(nvg, rgba(PANEL_LINE, isHud and 88 or 96, op))
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)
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

function UITheme.DrawImageRounded(nvg, path, x, y, w, h, radius, alpha, fit)
    local img = UITheme.LoadHDImage(nvg, path)
    if not img or w <= 0 or h <= 0 then return false end
    local scale = (fit == "cover") and math.max(w / img.w, h / img.h) or math.min(w / img.w, h / img.h)
    local dw, dh = img.w * scale, img.h * scale
    local dx, dy = x + (w - dw) * 0.5, y + (h - dh) * 0.5
    local pat = nvgImagePattern(nvg, dx, dy, dw, dh, 0, img.handle, alpha or 1)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, radius or 0)
    nvgFillPaint(nvg, pat)
    nvgFill(nvg)
    return true
end

UITheme.PHONE_WALLPAPERS = {
    "Textures/ui_hd/wallpapers/wp_01.jpg", "Textures/ui_hd/wallpapers/wp_02.jpg",
    "Textures/ui_hd/wallpapers/wp_03.jpg", "Textures/ui_hd/wallpapers/wp_04.jpg",
    "Textures/ui_hd/wallpapers/wp_05.jpg", "Textures/ui_hd/wallpapers/wp_06.jpg",
    "Textures/ui_hd/wallpapers/wp_07.jpg", "Textures/ui_hd/wallpapers/wp_08.jpg",
    "Textures/ui_hd/wallpapers/wp_09.jpg", "Textures/ui_hd/wallpapers/wp_10.jpg",
    "Textures/ui_hd/wallpapers/wp_11.jpg", "Textures/ui_hd/wallpapers/wp_12.jpg",
    "Textures/ui_hd/wallpapers/wp_13.jpg", "Textures/ui_hd/wallpapers/wp_14.jpg",
    "Textures/ui_hd/wallpapers/wp_15.jpg", "Textures/ui_hd/wallpapers/wp_16.jpg",
    "Textures/ui_hd/wallpapers/wp_17.jpg", "Textures/ui_hd/wallpapers/wp_18.jpg",
    "Textures/ui_hd/wallpapers/wp_19.jpg", "Textures/ui_hd/wallpapers/wp_20.jpg",
    "Textures/ui_hd/wallpapers/wp_21.jpg", "Textures/ui_hd/wallpapers/wp_22.jpg",
    "Textures/ui_hd/wallpapers/wp_23.jpg", "Textures/ui_hd/wallpapers/wp_24.jpg",
    "Textures/ui_hd/wallpapers/wp_25.jpg", "Textures/ui_hd/wallpapers/wp_26.jpg",
    "Textures/ui_hd/wallpapers/wp_27.jpg", "Textures/ui_hd/wallpapers/wp_28.jpg",
    "Textures/ui_hd/wallpapers/wp_29.jpg", "Textures/ui_hd/wallpapers/wp_30.jpg",
    "Textures/ui_hd/wallpapers/wp_31.jpg", "Textures/ui_hd/wallpapers/wp_32.jpg",
    "Textures/ui_hd/wallpapers/wp_33.jpg", "Textures/ui_hd/wallpapers/wp_34.jpg",
    "Textures/ui_hd/wallpapers/wp_35.jpg", "Textures/ui_hd/wallpapers/wp_36.jpg",
    "Textures/ui_hd/wallpapers/wp_37.jpg", "Textures/ui_hd/wallpapers/wp_38.jpg",
    "Textures/ui_hd/wallpapers/wp_39.jpg", "Textures/ui_hd/wallpapers/wp_40.jpg",
}
UITheme.PHONE_WALLPAPER_COUNT = #UITheme.PHONE_WALLPAPERS

function UITheme.GetPhoneWallpaperIndex(day)
    local d = math.max(1, math.floor(tonumber(day) or 1))
    return (math.floor((d - 1) / 3) % UITheme.PHONE_WALLPAPER_COUNT) + 1
end

function UITheme.GetPhoneWallpaperPath(day)
    return UITheme.PHONE_WALLPAPERS[UITheme.GetPhoneWallpaperIndex(day)]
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
        fontWeight = opts.fontWeight or ((variant == "gold" or variant == "primary") and "bold" or "normal"),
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
