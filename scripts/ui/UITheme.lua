-- ============================================================================
-- UITheme: 高透科技灯光线条玻璃 UI 系统（1:1 复刻《推币机的狂欢》Skin.lua 切角暗金玻璃 + 细光线语言）
--   * 切角高透暗金玻璃面板/卡片/胶囊 + 顶部1px高光线 + 亮青L形角标 + 底部渐隐霓虹光条 + 柔和外发光
--   * 保留 HD 图标 / 立绘加载器（ui_hd/icons, ui_hd/portraits）与通用交互反馈
-- ============================================================================
local UI = require("urhox-libs/UI")

local UITheme = {}

UITheme.C = {
    transparent   = { 0, 0, 0, 0 },
    backdrop      = { 4, 6, 12, 186 },     -- 强分离暗底遮罩，让前景弹窗与底层画面泾渭分明
    backdropDeep  = { 2, 4, 10, 214 },     -- 叠层弹窗（手机/桌面之上）加深遮罩，彻底隔绝底字干扰
    text          = { 246, 245, 242, 255 },  -- 柔暖象牙白（告别刺眼冷白）
    textSub       = { 212, 214, 222, 255 },  -- 高可读暖银灰
    textDim       = { 168, 172, 184, 255 },  -- 柔中灰
    muted         = { 168, 172, 184, 255 },  -- 兼容别名：同 textDim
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

-- 真实手机亮白冰蓝浅色系统调色板（企聊 / 绿泡泡 / 行情 / 账本手机内屏专属）
UITheme.PL = {
    text          = { 24, 34, 52, 255 },
    textSub       = { 84, 100, 126, 255 },
    textDim       = { 128, 142, 166, 255 },
    blue          = { 26, 114, 232, 255 },
    blueSoft      = { 226, 240, 255, 255 },
    gold          = { 192, 122, 12, 255 },
    amber         = { 216, 128, 22, 255 },
    green         = { 20, 144, 84, 255 },
    red           = { 210, 50, 62, 255 },
    pink          = { 184, 56, 132, 255 },
    pinkSoft      = { 255, 236, 244, 255 },
    white         = { 255, 255, 255, 255 },
    divider       = { 202, 214, 232, 185 },
    chatBg        = { 232, 240, 252, 255 },
    bubbleMeBg    = { 40, 138, 248, 255 },
    bubbleOtherBg = { 255, 255, 255, 255 },
    bubbleBorder  = { 196, 212, 234, 235 },
    sysPillBg     = { 216, 228, 244, 230 },
}

-- 按钮/主题语义变体（温润透亮雾面磨砂 + 唯一实心暖金焦点 + 手机浅色系按钮）
UITheme.VARIANTS = {
    gold        = { line = { 255, 232, 156 }, tint = { 246, 206, 98 }, glow = { 246, 194, 68 }, text = { 42, 22, 6, 255 } },
    primary     = { line = { 255, 232, 156 }, tint = { 246, 206, 98 }, glow = { 246, 194, 68 }, text = { 42, 22, 6, 255 } },
    cyan        = { line = { 132, 214, 246 }, tint = { 54, 78, 96 },   glow = { 122, 212, 246 }, text = { 232, 246, 255, 255 } },
    magenta     = { line = { 232, 146, 196 }, tint = { 82, 54, 76 },   glow = { 232, 146, 196 }, text = { 248, 234, 244, 255 } },
    green       = { line = { 122, 224, 162 }, tint = { 44, 82, 66 },   glow = { 116, 226, 158 }, text = { 228, 252, 236, 255 } },
    danger      = { line = { 246, 126, 128 }, tint = { 96, 48, 52 },   glow = { 246, 114, 118 }, text = { 255, 234, 234, 255 } },
    slate       = { line = { 255, 255, 255 }, tint = { 66, 68, 76 },   glow = { 255, 255, 255 }, text = { 242, 241, 238, 255 } },
    dark        = { line = { 255, 255, 255 }, tint = { 66, 68, 76 },   glow = { 255, 255, 255 }, text = { 242, 241, 238, 255 } },
    light_slate = { line = { 176, 196, 224 }, tint = { 255, 255, 255 }, glow = { 210, 226, 248 }, text = { 32, 46, 70, 255 } },
    light_blue  = { line = { 108, 178, 255 }, tint = { 36, 132, 246 },  glow = { 56, 152, 255 },  text = { 255, 255, 255, 255 } },
    light_green = { line = { 94, 206, 146 },  tint = { 30, 166, 98 },   glow = { 46, 186, 114 },  text = { 255, 255, 255, 255 } },
    light_pink  = { line = { 248, 152, 188 }, tint = { 236, 86, 146 },  glow = { 244, 118, 172 }, text = { 255, 255, 255, 255 } },
}

function UITheme.ButtonTextColor(variant)
    local v = UITheme.VARIANTS[variant or "slate"] or UITheme.VARIANTS.slate
    return v.text
end

-- ---------------------------------------------------------------------------
-- NanoVG 温润雾面磨砂玻璃基础原语（清爽高级质感，柔和圆角 + 顶高光）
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
    btn_gold        = "gold",
    btn_cyan        = "cyan",
    btn_magenta     = "magenta",
    btn_green       = "green",
    btn_danger      = "danger",
    btn_slate       = "slate",
    btn_light_slate = "light_slate",
    btn_light_blue  = "light_blue",
    btn_light_green = "light_green",
    btn_light_pink  = "light_pink",
}

local function drawGlassButton(nvg, x, y, w, h, variant, opt, op)
    local v = UITheme.VARIANTS[variant or "gold"] or UITheme.VARIANTS.gold
    local isGold = (variant == "gold" or variant == "primary")
    local isDark = (variant == "slate" or variant == "dark")
    local isLightSurface = (variant == "light_slate" or variant == "light_blue" or variant == "light_green" or variant == "light_pink")
    local r = math.min(10, h * 0.28)
    local yOff = opt.pressed and 1.2 or 0
    local by = y + yOff
    local bh = math.max(4, h - yOff)

    if isLightSurface then
        if not opt.disabled and variant ~= "light_slate" then
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, x, by + 1.5, w, bh, r)
            nvgFillPaint(nvg, nvgBoxGradient(nvg, x, by, w, bh, r, 6,
                rgba(v.glow, 48, op), rgba(v.glow, 0, op)))
            nvgFill(nvg)
        end
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, by, w, bh, r)
        if opt.disabled then
            nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
                nvgRGBA(206, 212, 224, clampAlpha(182, op)),
                nvgRGBA(192, 198, 212, clampAlpha(186, op))))
        elseif variant == "light_slate" then
            nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
                nvgRGBA(255, 255, 255, clampAlpha(252, op)),
                nvgRGBA(236, 243, 252, clampAlpha(252, op))))
        elseif variant == "light_blue" then
            nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
                nvgRGBA(48, 148, 255, clampAlpha(255, op)),
                nvgRGBA(24, 112, 232, clampAlpha(255, op))))
        elseif variant == "light_pink" then
            nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
                nvgRGBA(246, 108, 162, clampAlpha(255, op)),
                nvgRGBA(224, 68, 132, clampAlpha(255, op))))
        else
            nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
                nvgRGBA(40, 180, 108, clampAlpha(255, op)),
                nvgRGBA(22, 146, 84, clampAlpha(255, op))))
        end
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.5, by + 0.5, w - 1, bh - 1, r)
        nvgStrokeColor(nvg, rgba(v.line, opt.disabled and 90 or 240, op))
        nvgStrokeWidth(nvg, 1.1)
        nvgStroke(nvg)
        return
    end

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
    if opt.disabled then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
            nvgRGBA(28, 30, 36, clampAlpha(148, op)),
            nvgRGBA(20, 22, 28, clampAlpha(168, op))))
    elseif isDark then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
            nvgRGBA(66, 78, 104, clampAlpha(214, op)),
            nvgRGBA(46, 55, 76, clampAlpha(232, op))))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by, x, by + bh,
            rgba(v.tint, 210, op),
            nvgRGBA(44, 46, 54, clampAlpha(220, op))))
    end
    nvgFill(nvg)

    -- 顶部 1px 清晰柔白高光线（置灰态不亮高光，拉大可点与灰态视觉区隔）
    if not opt.disabled then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + r, by + 0.8)
        nvgLineTo(nvg, x + w - r, by + 0.8)
        nvgStrokeColor(nvg, rgba(WHITE_RGB, isDark and 148 or 136, op))
        nvgStrokeWidth(nvg, 0.9)
        nvgStroke(nvg)
    end

    -- 清晰细边框（置灰沉暗无光，可点态描边亮且清晰）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, by + 0.5, w - 1, bh - 1, r)
    if opt.disabled then
        nvgStrokeColor(nvg, nvgRGBA(112, 118, 130, clampAlpha(52, op)))
    elseif isDark then
        nvgStrokeColor(nvg, rgba(WHITE_RGB, 142, op))
    else
        nvgStrokeColor(nvg, rgba(v.line, 215, op))
    end
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)
end

--- 绘制温润雾面磨砂玻璃框体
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

    if presetName == "light_card" or presetName == "light_card_sel" or presetName == "light_card_pink" then
        local isSel = (presetName == "light_card_sel")
        local isPink = (presetName == "light_card_pink")
        local r = math.min(12, h * 0.22)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y + 1.5, w, h, r)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, r, 7,
            isPink and nvgRGBA(190, 68, 128, clampAlpha(30, op)) or nvgRGBA(40, 72, 124, clampAlpha(34, op)),
            nvgRGBA(40, 72, 124, 0)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, r)
        if isPink then
            nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
                nvgRGBA(255, 248, 251, clampAlpha(255, op)),
                nvgRGBA(255, 234, 243, clampAlpha(255, op))))
        elseif isSel then
            nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
                nvgRGBA(255, 253, 244, clampAlpha(255, op)),
                nvgRGBA(255, 246, 222, clampAlpha(255, op))))
        else
            nvgFillColor(nvg, nvgRGBA(255, 255, 255, clampAlpha(252, op)))
        end
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
        nvgStrokeColor(nvg,
            isPink and nvgRGBA(242, 170, 198, clampAlpha(248, op))
            or (isSel and nvgRGBA(232, 162, 32, clampAlpha(248, op)) or nvgRGBA(186, 204, 230, clampAlpha(245, op))))
        nvgStrokeWidth(nvg, (isSel or isPink) and 1.4 or 1.2)
        nvgStroke(nvg)
        return
    end

    if presetName == "light_pill" then
        local r = math.min(14, h * 0.48)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, r)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, clampAlpha(252, op)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
        nvgStrokeColor(nvg, nvgRGBA(178, 198, 226, clampAlpha(245, op)))
        nvgStrokeWidth(nvg, 1.2)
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

    -- 弹窗 / 浮空 HUD 容器（普通 HUD 保持通透；弹窗采用高不透厚实底面+重投影+亮高光外框与背景强分离）
    local isHud = (presetName == "hud_panel")
    local r = isHud and 11 or 15

    if isHud then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y + 3, w, h, r)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y + 2, w, h, r, 12,
            rgba(SHADOW_COL, 95, op), rgba(SHADOW_COL, 0, op)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            rgba(PANEL_TOP, 182, op), rgba(PANEL_BOT, 200, op)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + r, y + 0.8)
        nvgLineTo(nvg, x + w - r, y + 0.8)
        nvgStrokeColor(nvg, rgba(WHITE_RGB, 125, op))
        nvgStrokeWidth(nvg, 1.0)
        nvgStroke(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
        nvgStrokeColor(nvg, rgba(PANEL_LINE, 88, op))
        nvgStrokeWidth(nvg, 1.0)
        nvgStroke(nvg)
        return
    end

    -- 弹窗：宽幅深外投影
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 5, y + 4, w + 10, h + 12, r + 4)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y + 4, w, h, r, 22,
        rgba(SHADOW_COL, 220, op), rgba(SHADOW_COL, 0, op)))
    nvgFill(nvg)

    -- 外侧极细深黑割线（防浅底发糊）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 0.6, y - 0.6, w + 1.2, h + 1.2, r + 0.5)
    nvgStrokeColor(nvg, nvgRGBA(0, 0, 0, clampAlpha(205, op)))
    nvgStrokeWidth(nvg, 1.2)
    nvgStroke(nvg)

    -- 高不透厚实深灰蓝玻璃底面（隔绝底层手机/网吧场景文字干扰）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(52, 56, 68, clampAlpha(248, op)),
        nvgRGBA(28, 32, 42, clampAlpha(252, op))))
    nvgFill(nvg)

    -- 顶部锐利亮白高光边
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, y + 1.0)
    nvgLineTo(nvg, x + w - r, y + 1.0)
    nvgStrokeColor(nvg, rgba(WHITE_RGB, 195, op))
    nvgStrokeWidth(nvg, 1.3)
    nvgStroke(nvg)

    -- 清晰高亮外轮廓描边
    local acc = opt.accent and UITheme.VARIANTS[opt.accent] and UITheme.VARIANTS[opt.accent].line
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.75, y + 0.75, w - 1.5, h - 1.5, r)
    nvgStrokeColor(nvg, acc and rgba(acc, 205, op) or nvgRGBA(255, 246, 224, clampAlpha(165, op)))
    nvgStrokeWidth(nvg, 1.5)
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
local hdRequested = {}
local hdUseSeq = 0
local MAX_HD_CACHE = 180

local function isAssetReady(path)
    if not cache then return true end
    local hasExists = (cache.Exists ~= nil)
    local hasState = (cache.GetDownloadState ~= nil and DOWNLOAD_COMPLETED ~= nil)
    if not hasExists and not hasState then return true end
    if hasExists then
        local okExists, exists = pcall(function() return cache:Exists(path) end)
        if okExists and exists then return true end
    end
    if hasState then
        local okState, st = pcall(function() return cache:GetDownloadState(path) end)
        if okState and st == DOWNLOAD_COMPLETED then return true end
    end
    if not hdRequested[path] then
        hdRequested[path] = true
        pcall(function()
            if cache.DownloadResource then
                cache:DownloadResource(path)
            elseif cache.GetResource then
                cache:GetResource("Texture2D", path)
            end
        end)
    end
    return false
end

function UITheme.ResolvePath(path)
    if type(path) ~= "string" or path == "" then return "" end
    local sub = (path:sub(1, 9) == "Textures/") and path:sub(10) or path
    if sub:sub(1, 6) == "icons/" or sub:sub(1, 10) == "portraits/" or sub:sub(1, 7) == "frames/"
        or sub:sub(1, 3) == "pc/" or sub:sub(1, 5) == "gear/" or sub:sub(1, 6) == "daily/"
        or sub:sub(1, 10) == "reception/" or sub:sub(1, 6) == "guide/" then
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
        hdUseSeq = hdUseSeq + 1
        rec.lastUsed = hdUseSeq
        if nvgImageSize then
            local w, h = nvgImageSize(nvg, rec.handle)
            if w and w > 0 and h and h > 0 then
                rec.w, rec.h = w, h
            end
        end
        return rec
    end
    if hdFailed[path] then return nil end
    if not isAssetReady(path) then return nil end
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
    local iw, ih = 0, 0
    if nvgImageSize then
        local w, h = nvgImageSize(nvg, handle)
        if w and w > 0 and h and h > 0 then iw, ih = w, h end
    end
    if iw <= 0 or ih <= 0 then
        if nvgDeleteImage then pcall(nvgDeleteImage, nvg, handle) end
        return nil
    end
    hdUseSeq = hdUseSeq + 1
    rec = { handle = handle, w = iw, h = ih, lastUsed = hdUseSeq }
    hdImages[path] = rec
    local total = 0
    for _ in pairs(hdImages) do total = total + 1 end
    while total > MAX_HD_CACHE do
        local oldKey, oldRec = nil, nil
        for k, v in pairs(hdImages) do
            if k ~= path and (not oldRec or (v.lastUsed or 0) < (oldRec.lastUsed or 0)) then
                oldKey, oldRec = k, v
            end
        end
        if not oldKey then break end
        hdImages[oldKey] = nil
        if nvgDeleteImage and oldRec and oldRec.handle then
            pcall(nvgDeleteImage, nvg, oldRec.handle)
        end
        total = total - 1
    end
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

function UITheme.DrawSquareCellArt(nvg, path, x, y, w, h, selected, disabled)
    if not nvg or w <= 4 or h <= 4 then return end
    local r = 10
    nvgSave(nvg)

    if selected then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 3, y - 3, w + 6, h + 6, r + 3)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, r, 7,
            nvgRGBA(252, 206, 86, 95), nvgRGBA(252, 206, 86, 0)))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(20, 24, 34, 236))
    nvgFill(nvg)

    if path and path ~= "" then
        local inset = selected and 1.8 or 1.2
        local imgR = math.max(4, r - inset * 0.6)
        local alpha = disabled and 0.44 or 1.0
        UITheme.DrawImageRounded(nvg, path, x + inset, y + inset, w - inset * 2, h - inset * 2, imgR, alpha, "cover")
    end

    if disabled then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 1, y + 1, w - 2, h - 2, r - 1)
        nvgFillColor(nvg, nvgRGBA(10, 14, 22, 118))
        nvgFill(nvg)
    elseif not selected then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + r, y + 1.0)
        nvgLineTo(nvg, x + w - r, y + 1.0)
        nvgStrokeWidth(nvg, 0.9)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 130))
        nvgStroke(nvg)
    end

    nvgBeginPath(nvg)
    if selected then
        nvgRoundedRect(nvg, x + 1.0, y + 1.0, w - 2.0, h - 2.0, r)
        nvgStrokeWidth(nvg, 2.2)
        nvgStrokeColor(nvg, nvgRGBA(252, 212, 92, 255))
    elseif disabled then
        nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, r)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(110, 118, 136, 76))
    else
        nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, r)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(232, 238, 250, 142))
    end
    nvgStroke(nvg)
    nvgRestore(nvg)
end

-- 单层全幅圆角图标按钮渲染（供主界面右侧工具栏与底部导航栏复用，零嵌套框）
function UITheme.DrawIconTile(nvg, path, x, y, w, h, label, active, pressed, radius, labelSize)
    if not nvg or w <= 6 or h <= 6 then return end
    local r = math.min(radius or 10, math.min(w, h) * 0.28)
    local yOff = pressed and 1.0 or 0
    local by = y + yOff
    local bh = math.max(6, h - yOff)
    local innerR = math.max(3, r - 0.5)

    nvgSave(nvg)
    -- 柔和外投影
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 2, by + 1, w + 4, bh + 4, r + 2)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, x, by + 2, w, bh, r, 7,
        nvgRGBA(4, 8, 20, 145), nvgRGBA(4, 8, 20, 0)))
    nvgFill(nvg)

    -- 选中态金色柔光
    if active then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 2.5, by - 2.5, w + 5, bh + 5, r + 2.5)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, by, w, bh, r, 6,
            nvgRGBA(252, 206, 86, 98), nvgRGBA(252, 206, 86, 0)))
        nvgFill(nvg)
    end

    -- 全幅圆角深蓝霓虹原画
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.8, by + 0.8, w - 1.6, bh - 1.6, innerR)
    nvgFillColor(nvg, nvgRGBA(12, 20, 42, 240))
    nvgFill(nvg)

    if path and path ~= "" then
        UITheme.DrawImageRounded(nvg, path, x + 0.8, by + 0.8, w - 1.6, bh - 1.6, innerR, pressed and 0.88 or 1.0, "cover")
    end

    -- 底部丝滑暗渐变托起文字
    if label and label ~= "" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.8, by + 0.8, w - 1.6, bh - 1.6, innerR)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, by + bh * 0.44, x, by + bh - 0.8,
            nvgRGBA(6, 11, 24, 0), nvgRGBA(6, 11, 24, 228)))
        nvgFill(nvg)

        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, labelSize or 10.5)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_BOTTOM or 32))
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, 210))
        nvgText(nvg, x + w * 0.5, by + bh - 2.6, label)
        if active then
            nvgFillColor(nvg, nvgRGBA(255, 224, 108, 255))
        else
            nvgFillColor(nvg, nvgRGBA(246, 250, 255, 255))
        end
        nvgText(nvg, x + w * 0.5, by + bh - 3.6, label)
    end

    -- 顶部微高光
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, by + 1.2)
    nvgLineTo(nvg, x + w - r, by + 1.2)
    nvgStrokeWidth(nvg, 0.85)
    nvgStrokeColor(nvg, active and nvgRGBA(255, 236, 168, 180) or nvgRGBA(220, 238, 255, 118))
    nvgStroke(nvg)

    -- 唯一单层细轮廓描边
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.75, by + 0.75, w - 1.5, bh - 1.5, r)
    if active then
        nvgStrokeWidth(nvg, 1.8)
        nvgStrokeColor(nvg, nvgRGBA(252, 212, 92, 255))
    else
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(138, 186, 242, 132))
    end
    nvgStroke(nvg)
    nvgRestore(nvg)
end

function UITheme.DrawTrustBar(nvg, x, y, w, h, ratio)
    if not nvg or w <= 4 or h <= 2 then return end
    local r = h * 0.5
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(8, 12, 26, 220))
    nvgFill(nvg)
    local fw = math.max(0, w * math.max(0, math.min(1, ratio or 0)))
    if fw > 1 then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, math.min(w, math.max(h, fw)), h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + fw, y,
            nvgRGBA(185, 58, 145, 255), nvgRGBA(255, 118, 206, 255)))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(255, 120, 205, 165))
    nvgStroke(nvg)
    nvgRestore(nvg)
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
-- 戏剧化圆角大图横幅（HeroBanner：cover 全幅铺满 + 可选底部可读暗渐隐 + 玻璃亮边）
-- ---------------------------------------------------------------------------
local HeroBanner = UI.Widget:Extend("UIThemeHeroBanner")

function HeroBanner:Init(props)
    props = props or {}
    local src = UITheme.ResolvePath(props.src or "")
    local radius = props.radius or 10
    local scrim = (props.scrim ~= false)
    local fit = props.fit or "cover"
    local alpha = props.alpha or 1.0
    props.src = nil
    props.radius = nil
    props.scrim = nil
    props.fit = nil
    props.alpha = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self._src = src
    self._radius = radius
    self._scrim = scrim
    self._fit = fit
    self._alpha = alpha
end

function HeroBanner:SetSource(src, alpha)
    self._src = UITheme.ResolvePath(src or "")
    if alpha ~= nil then self._alpha = alpha end
end

function HeroBanner:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h, r = l.x, l.y, l.w, l.h, self._radius
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(16, 20, 32, 245))
    nvgFill(nvg)

    if self._src ~= "" then
        UITheme.DrawImageRounded(nvg, self._src, x, y, w, h, r, self._alpha, self._fit)
    end

    if self._scrim then
        local sh = h * 0.56
        nvgBeginPath(nvg)
        nvgRoundedRectVarying(nvg, x, y + h - sh, w, sh, 0, 0, r, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h - sh, x, y + h,
            nvgRGBA(12, 16, 26, 0), nvgRGBA(10, 14, 24, 232)))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, y + 0.8)
    nvgLineTo(nvg, x + w - r, y + 0.8)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 130))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, nvgRGBA(255, 242, 204, 128))
    nvgStroke(nvg)
    nvgRestore(nvg)
end
UITheme.HeroBanner = HeroBanner

-- ---------------------------------------------------------------------------
-- 弹窗结果戏剧化大徽章（ok 翠绿盾勾 / warn 红警三角 / gold 鎏金奖杯星芒）
-- ---------------------------------------------------------------------------
local ResultStamp = UI.Widget:Extend("UIThemeResultStamp")

function ResultStamp:Init(props)
    props = props or {}
    local kind = props.kind or "ok"
    props.kind = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._kind = kind
end

function ResultStamp:SetKind(kind)
    self._kind = kind or "ok"
end

function ResultStamp:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 12 then return end
    local cx, cy = l.x + l.w * 0.5, l.y + l.h * 0.5
    local rad = math.min(l.w, l.h) * 0.42
    local k = self._kind

    local glowCol = (k == "warn") and nvgRGBA(246, 86, 92, 95)
        or ((k == "gold") and nvgRGBA(252, 206, 86, 98) or nvgRGBA(86, 226, 152, 95))
    local ringCol = (k == "warn") and nvgRGBA(246, 114, 118, 240)
        or ((k == "gold") and nvgRGBA(252, 206, 86, 245) or nvgRGBA(116, 226, 158, 245))
    local fillTop = (k == "warn") and nvgRGBA(146, 44, 52, 245)
        or ((k == "gold") and nvgRGBA(148, 108, 32, 245) or nvgRGBA(36, 112, 76, 245))
    local fillBot = (k == "warn") and nvgRGBA(88, 24, 30, 250)
        or ((k == "gold") and nvgRGBA(92, 62, 16, 250) or nvgRGBA(20, 68, 46, 250))

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, rad * 1.45)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, rad * 0.25, rad * 1.45, glowCol, nvgRGBA(0, 0, 0, 0)))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, rad)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - rad, cx, cy + rad, fillTop, fillBot))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 2.2)
    nvgStrokeColor(nvg, ringCol)
    nvgStroke(nvg)

    if k == "warn" then
        local s = rad * 0.56
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy - s * 0.92)
        nvgLineTo(nvg, cx + s * 0.92, cy + s * 0.74)
        nvgLineTo(nvg, cx - s * 0.92, cy + s * 0.74)
        nvgClosePath(nvg)
        nvgFillColor(nvg, nvgRGBA(255, 212, 92, 245))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - s * 0.11, cy - s * 0.34, s * 0.22, s * 0.54, 2)
        nvgCircle(nvg, cx, cy + s * 0.42, s * 0.13)
        nvgFillColor(nvg, nvgRGBA(58, 16, 18, 255))
        nvgFill(nvg)
    elseif k == "gold" then
        local rOut, rIn = rad * 0.62, rad * 0.28
        nvgBeginPath(nvg)
        for i = 0, 9 do
            local ang = -math.pi * 0.5 + i * math.pi / 5
            local rr = (i % 2 == 0) and rOut or rIn
            local px = cx + math.cos(ang) * rr
            local py = cy + math.sin(ang) * rr
            if i == 0 then nvgMoveTo(nvg, px, py) else nvgLineTo(nvg, px, py) end
        end
        nvgClosePath(nvg)
        nvgFillColor(nvg, nvgRGBA(255, 232, 128, 255))
        nvgFill(nvg)
    else
        local s = rad * 0.52
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - s * 0.75, cy + s * 0.04)
        nvgLineTo(nvg, cx - s * 0.16, cy + s * 0.62)
        nvgLineTo(nvg, cx + s * 0.82, cy - s * 0.54)
        nvgStrokeWidth(nvg, 4.0)
        nvgLineCap(nvg, NVG_ROUND or 1)
        nvgLineJoin(nvg, NVG_ROUND or 1)
        nvgStrokeColor(nvg, nvgRGBA(236, 255, 244, 255))
        nvgStroke(nvg)
    end
    nvgRestore(nvg)
end
UITheme.ResultStamp = ResultStamp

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
    if v == "light_slate" then return "btn_light_slate" end
    if v == "light_blue" then return "btn_light_blue" end
    if v == "light_green" then return "btn_light_green" end
    if v == "light_pink" then return "btn_light_pink" end
    return "btn_slate"
end

local function isLightVariant(v)
    return v == "light_slate" or v == "light_blue" or v == "light_green" or v == "light_pink"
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
            if btn._disabled then
                if btn._onDisabledClick then
                    btn._onDisabledClick(w, ev)
                elseif btn._disabledHint then
                    local msg = type(btn._disabledHint) == "function" and btn._disabledHint(w) or btn._disabledHint
                    if type(msg) == "string" and msg ~= "" then
                        local okA, Audio = pcall(require, "core/AudioService")
                        if okA and Audio and Audio.Play then Audio.Play("wb_click") end
                        local okS, State = pcall(require, "core/State")
                        if okS and State and State.Toast then State.Toast(msg) end
                    end
                end
                return
            end
            if opts.onClick then opts.onClick(w, ev) end
        end,
    }
    btn._frameBg = frameBg
    btn._label = lbl
    btn._disabled = false
    btn._onDisabledClick = opts.onDisabledClick
    btn._disabledHint = opts.disabledHint
    btn._variant = variant
    btn._isLight = opts.lightSurface or isLightVariant(variant)
    function btn:SetLabel(txt)
        lbl:SetText(txt)
    end
    function btn:SetOnDisabledClick(fn)
        btn._onDisabledClick = fn
    end
    function btn:SetDisabledHint(hintOrFn)
        btn._disabledHint = hintOrFn
    end
    function btn:SetVariant(v)
        btn._variant = v or "slate"
        local lightMode = btn._isLight or isLightVariant(btn._variant)
        local disPreset = lightMode and "btn_light_slate" or "btn_slate"
        local disTxt = lightMode and { 136, 146, 162, 200 } or { 112, 118, 134, 205 }
        if btn._disabled then
            frameBg:SetPreset(disPreset, nil, lightMode and 0.84 or 0.56)
            lbl:SetFontColor(disTxt)
        else
            frameBg:SetPreset(variantToPreset(btn._variant), nil, 1.0)
            lbl:SetFontColor(UITheme.ButtonTextColor(btn._variant))
        end
    end
    function btn:SetBtnDisabled(dis)
        btn._disabled = not not dis
        frameBg._disabled = btn._disabled
        local lightMode = btn._isLight or isLightVariant(btn._variant)
        local disPreset = lightMode and "btn_light_slate" or "btn_slate"
        local disTxt = lightMode and { 136, 146, 162, 200 } or { 112, 118, 134, 205 }
        frameBg:SetPreset(btn._disabled and disPreset or variantToPreset(btn._variant), nil, btn._disabled and (lightMode and 0.84 or 0.56) or 1.0)
        lbl:SetFontColor(btn._disabled and disTxt or UITheme.ButtonTextColor(btn._variant))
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
