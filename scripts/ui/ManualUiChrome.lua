-- ============================================================================
-- ManualUiChrome: 原作级搬砖手操共用 UI 贴图套件与零接缝九宫格渲染器
--   * 严格遵循九宫格零接缝铁律：
--     1. 绘制前 nvgSave + nvgShapeAntiAlias(nvg, 0) + 完毕后 nvgRestore
--     2. 共边整数网格，由内向外绘制：中心 -> 四边 -> 四角
--     3. 拉伸轴源 UV 内缩 0.5px 消双线性采样渗色，不透明核心内缝 ov=0.75px
--     4. 全流程走 UITheme.LoadHDImage (内置 DWP 就绪保护)
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")

local floor = math.floor
local max = math.max
local min = math.min

local ManualUiChrome = {}

local CHROME_BASE = "Textures/ui_hd/pc/manual/chrome/"

-- 各套件贴图实测九宫格安全切线（跨过角饰与圆角过渡带，落入中心纯平区）
ManualUiChrome.SLICES = {
    deck_panel      = { 64, 40, 64, 40 },
    deck_btn_gold   = { 44, 20, 44, 20 },
    deck_btn_slate  = { 44, 20, 44, 20 },
    deck_pill       = { 42, 16, 42, 16 },
    raid_panel      = { 82, 56, 82, 56 },
    raid_slot       = { 52, 52, 52, 52 },
    raid_slot_gold  = { 54, 54, 54, 54 },
    raid_btn_blue   = { 54, 22, 54, 22 },
    raid_btn_green  = { 54, 22, 54, 22 },
    dnf_slot        = { 54, 56, 54, 56 },
    dnf_dock        = { 76, 48, 76, 48 },
    dnf_card_gold   = { 38, 62, 38, 62 },
    dnf_card_abyss  = { 40, 62, 40, 62 },
    leg_panel       = { 84, 54, 84, 54 },
    leg_btn         = { 56, 28, 56, 28 },
    moba_panel      = { 82, 46, 82, 46 },
    mhxy_panel      = { 88, 54, 88, 54 },
    mhxy_cmd_slot   = { 56, 60, 56, 60 },
    mhxy_btn_gold   = { 52, 40, 52, 40 },
    mhxy_bag_frame  = { 74, 58, 74, 58 },
    mhxy_tooltip_frame = { 44, 42, 44, 42 },
    live_card_btn   = { 54, 18, 54, 18 },
    live_win_panel  = { 86, 52, 86, 52 },
    live_cam_pink   = { 68, 54, 68, 54 },
    live_cam_cyan   = { 68, 54, 68, 54 },
}

function ManualUiChrome.Path(key)
    if key:find("/") then return key end
    return CHROME_BASE .. key .. ".png"
end

local function blitSlice(nvg, img, iw, ih, sx, sy, sw, sh, dx, dy, dw, dh, alpha, insetX, insetY, padL, padT, padR, padB)
    if sw <= 0 or sh <= 0 or dw <= 0 or dh <= 0 then return end
    if insetX and sw >= 4 then
        sx = sx + 0.5
        sw = sw - 1
    end
    if insetY and sh >= 4 then
        sy = sy + 0.5
        sh = sh - 1
    end
    local kx = dw / sw
    local ky = dh / sh
    local paint = nvgImagePattern(nvg, dx - sx * kx, dy - sy * ky, iw * kx, ih * ky, 0, img, alpha)
    nvgBeginPath(nvg)
    nvgRect(nvg, dx - (padL or 0), dy - (padT or 0), dw + (padL or 0) + (padR or 0), dh + (padT or 0) + (padB or 0))
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
end

--- 无接缝九宫格绘制
function ManualUiChrome.DrawNineSlice(nvg, pathOrKey, x, y, w, h, sl, st, sr, sb, alpha)
    if not nvg or w <= 2 or h <= 2 then return false end
    local rec = UITheme.LoadHDImage(nvg, ManualUiChrome.Path(pathOrKey))
    if not rec or not rec.handle or rec.handle <= 0 or (rec.w or 0) <= 4 or (rec.h or 0) <= 4 then
        return false
    end
    local iw, ih = rec.w, rec.h
    local presets = ManualUiChrome.SLICES[pathOrKey]
    local l = sl or (presets and presets[1]) or floor(iw * 0.18)
    local t = st or (presets and presets[2]) or floor(ih * 0.18)
    local r = sr or (presets and presets[3]) or floor(iw * 0.18)
    local b = sb or (presets and presets[4]) or floor(ih * 0.18)

    l = min(l, floor(iw * 0.44))
    r = min(r, floor(iw * 0.44))
    t = min(t, floor(ih * 0.44))
    b = min(b, floor(ih * 0.44))

    local a = alpha ~= nil and alpha or 1.0
    -- Hi-res chrome sheets (256/384px) must scale borders gracefully onto mobile widgets (~40-330px)
    local dpScale = min(0.45, min(w / max(1, iw * 0.65), h / max(1, ih * 0.65)))
    dpScale = max(0.24, dpScale)
    local dl = min(floor(w * 0.24), max(6, floor(l * dpScale + 0.5)))
    local dr = min(floor(w * 0.24), max(6, floor(r * dpScale + 0.5)))
    local dt = min(floor(h * 0.30), max(6, floor(t * dpScale + 0.5)))
    local db = min(floor(h * 0.30), max(6, floor(b * dpScale + 0.5)))

    local x0 = floor(x + 0.5)
    local x3 = floor(x + w + 0.5)
    local x1 = x0 + dl
    local x2 = x3 - dr
    if x2 < x1 then
        local mid = floor((x0 + x3) * 0.5)
        x1, x2 = mid, mid
    end

    local y0 = floor(y + 0.5)
    local y3 = floor(y + h + 0.5)
    local y1 = y0 + dt
    local y2 = y3 - db
    if y2 < y1 then
        local mid = floor((y0 + y3) * 0.5)
        y1, y2 = mid, mid
    end

    local cw = max(0, x2 - x1)
    local ch = max(0, y2 - y1)
    local scw = max(1, iw - l - r)
    local sch = max(1, ih - t - b)
    local ov = (a >= 0.99) and 0.75 or 0

    nvgSave(nvg)
    if nvgShapeAntiAlias then nvgShapeAntiAlias(nvg, 0) end

    -- 1. 中心区（拉伸 + 接缝微重叠）
    if cw > 0 and ch > 0 then
        blitSlice(nvg, rec.handle, iw, ih, l, t, scw, sch, x1, y1, cw, ch, a, true, true, ov, ov, ov, ov)
    end
    -- 2. 四边条（沿拉伸轴 UV 内缩 0.5px）
    if cw > 0 then
        blitSlice(nvg, rec.handle, iw, ih, l, 0, scw, t, x1, y0, cw, y1 - y0, a, true, false, ov, 0, ov, ov)
        blitSlice(nvg, rec.handle, iw, ih, l, ih - b, scw, b, x1, y2, cw, y3 - y2, a, true, false, ov, ov, ov, 0)
    end
    if ch > 0 then
        blitSlice(nvg, rec.handle, iw, ih, 0, t, l, sch, x0, y1, x1 - x0, ch, a, false, true, 0, ov, ov, ov)
        blitSlice(nvg, rec.handle, iw, ih, iw - r, t, r, sch, x2, y1, x3 - x2, ch, a, false, true, ov, ov, 0, ov)
    end
    -- 3. 四角帽（不缩 UV、不外扩）
    blitSlice(nvg, rec.handle, iw, ih, 0, 0, l, t, x0, y0, x1 - x0, y1 - y0, a, false, false)
    blitSlice(nvg, rec.handle, iw, ih, iw - r, 0, r, t, x2, y0, x3 - x2, y1 - y0, a, false, false)
    blitSlice(nvg, rec.handle, iw, ih, 0, ih - b, l, b, x0, y2, x1 - x0, y3 - y2, a, false, false)
    blitSlice(nvg, rec.handle, iw, ih, iw - r, ih - b, r, b, x2, y2, x3 - x2, y3 - y2, a, false, false)

    nvgRestore(nvg)
    return true
end

--- 整张拉伸/自适应绘制（适合徽章、顶栏牌匾、圆形底座）
function ManualUiChrome.DrawStretch(nvg, pathOrKey, x, y, w, h, alpha)
    if not nvg or w <= 2 or h <= 2 then return false end
    local rec = UITheme.LoadHDImage(nvg, ManualUiChrome.Path(pathOrKey))
    if not rec or not rec.handle or rec.handle <= 0 then return false end
    local a = alpha ~= nil and alpha or 1.0
    nvgSave(nvg)
    if nvgShapeAntiAlias then nvgShapeAntiAlias(nvg, 0) end
    local paint = nvgImagePattern(nvg, x, y, w, h, 0, rec.handle, a)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
    nvgRestore(nvg)
    return true
end

--- 按比例保持宽高比居中绘制（用于瞄准镜准星、头像环、图标）
function ManualUiChrome.DrawContain(nvg, pathOrKey, x, y, w, h, alpha, rot)
    if not nvg or w <= 2 or h <= 2 then return false end
    local rec = UITheme.LoadHDImage(nvg, ManualUiChrome.Path(pathOrKey))
    if not rec or not rec.handle or rec.handle <= 0 then return false end
    local iw, ih = max(1, rec.w or w), max(1, rec.h or h)
    local sc = min(w / iw, h / ih)
    local dw, dh = iw * sc, ih * sc
    local dx, dy = x + (w - dw) * 0.5, y + (h - dh) * 0.5
    local a = alpha ~= nil and alpha or 1.0
    nvgSave(nvg)
    if rot and rot ~= 0 then
        local cx, cy = x + w * 0.5, y + h * 0.5
        nvgTranslate(nvg, cx, cy)
        nvgRotate(nvg, rot)
        dx, dy = -dw * 0.5, -dh * 0.5
    end
    local paint = nvgImagePattern(nvg, dx, dy, dw, dh, 0, rec.handle, a)
    nvgBeginPath(nvg)
    nvgRect(nvg, dx, dy, dw, dh)
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
    nvgRestore(nvg)
    return true
end

--- 绘制雕花玻璃血球 / 蓝球：底层雕花球体 + 实感液位遮罩与高光
function ManualUiChrome.DrawOrb(nvg, orbKey, cx, cy, sz, ratio, colTop, colBot, label, fontSize)
    local r = sz * 0.5
    local innerR = r * 0.66
    local pct = max(0, min(1, ratio or 1))
    local loaded = UITheme.LoadHDImage(nvg, ManualUiChrome.Path(orbKey))

    if loaded then
        ManualUiChrome.DrawContain(nvg, orbKey, cx - r, cy - r, sz, sz, 1.0)
        -- 耗血/耗蓝时，在球腔上半截叠加暗色透明半遮罩体现真实水位下降
        if pct < 0.99 then
            local emptyH = innerR * 2 * (1 - pct)
            nvgSave(nvg)
            nvgIntersectScissor(nvg, cx - innerR, cy - innerR, innerR * 2, emptyH)
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx, cy, innerR)
            nvgFillColor(nvg, nvgRGBA(8, 10, 16, 188))
            nvgFill(nvg)
            nvgRestore(nvg)
        end
        if pct > 0.06 and pct < 0.96 then
            local lineY = cy + innerR - innerR * 2 * pct
            nvgSave(nvg)
            nvgIntersectScissor(nvg, cx - innerR, lineY - 2, innerR * 2, 4)
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx, cy, innerR)
            nvgFillColor(nvg, nvgRGBA(255, 245, 220, 120))
            nvgFill(nvg)
            nvgRestore(nvg)
        end
    else
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, innerR)
        nvgFillColor(nvg, nvgRGBA(12, 14, 22, 238))
        nvgFill(nvg)
        if pct > 0.01 then
            nvgSave(nvg)
            nvgIntersectScissor(nvg, cx - innerR, cy + innerR - innerR * 2 * pct, innerR * 2, innerR * 2 * pct + 1)
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx, cy, innerR)
            nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, cy - innerR, cx, cy + innerR,
                nvgRGBA(colTop[1], colTop[2], colTop[3], 245),
                nvgRGBA(colBot[1], colBot[2], colBot[3], 248)))
            nvgFill(nvg)
            nvgRestore(nvg)
        end
    end

    if label and label ~= "" then
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, fontSize or 9.5)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, 210))
        nvgText(nvg, cx + 0.8, cy + 1.0, label, nil)
        nvgFillColor(nvg, nvgRGBA(255, 248, 240, 255))
        nvgText(nvg, cx, cy, label, nil)
    end
end

--- 绘制带雕花底框/圆环的技能按钮（2x2 技能图集 + 冷却暗幕 + 短标签）
function ManualUiChrome.DrawSkillMedallion(nvg, opts)
    local x, y, w, h = opts.x, opts.y, opts.w, opts.h
    local ready = opts.ready ~= false
    local alpha = ready and 1.0 or 0.62
    if opts.frameType == "circle" then
        ManualUiChrome.DrawContain(nvg, opts.frameKey, x, y, w, h, alpha)
    else
        ManualUiChrome.DrawNineSlice(nvg, opts.frameKey, x, y, w, h, nil, nil, nil, nil, alpha)
    end

    -- 内部手绘技能图标
    local iconPad = opts.iconPad or (min(w, h) * 0.16)
    if opts.iconSheet and opts.iconIdx then
        SpriteSheet.DrawGridIcon(nvg, opts.iconSheet, opts.iconIdx, opts.cols or 2, opts.rows or 2,
            x + iconPad, y + iconPad, w - iconPad * 2, h - iconPad * 2,
            { alpha = ready and 0.96 or 0.42 })
    end

    -- 冷却遮罩与倒计时
    if not ready then
        nvgBeginPath(nvg)
        if opts.frameType == "circle" then
            nvgCircle(nvg, x + w * 0.5, y + h * 0.5, min(w, h) * 0.36)
        else
            nvgRoundedRect(nvg, x + 4, y + 4, w - 8, h - 8, 4)
        end
        nvgFillColor(nvg, nvgRGBA(8, 10, 16, 155))
        nvgFill(nvg)
    end

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))

    -- 键位徽章（如 X / Z / Q / E）
    if opts.keyText and opts.keyText ~= "" then
        nvgFontSize(nvg, 9.5)
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, 210))
        nvgText(nvg, x + 11, y + 10, opts.keyText, nil)
        nvgFillColor(nvg, ready and nvgRGBA(255, 238, 178, 255) or nvgRGBA(165, 172, 188, 220))
        nvgText(nvg, x + 10, y + 9, opts.keyText, nil)
    end

    -- 底部技能短名或 CD 秒数
    local sub = opts.subText or ""
    if sub ~= "" then
        local ty = (opts.frameType == "circle") and (y + h * 0.64) or (y + h - 8)
        nvgFontSize(nvg, ready and (opts.subFontSize or 9.5) or 10.5)
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, 225))
        nvgText(nvg, x + w * 0.5 + 0.8, ty + 0.8, sub, nil)
        local tc = opts.subCol or (ready and { 255, 245, 218 } or { 225, 232, 244 })
        nvgFillColor(nvg, nvgRGBA(tc[1], tc[2], tc[3], 255))
        nvgText(nvg, x + w * 0.5, ty, sub, nil)
    end
end

-- ============================================================================
-- Yoga Widget 控件：替换外接控制底座与按键的纯贴图边框
-- ============================================================================
local CyberDeckBg = UI.Widget:Extend("ManualCyberDeckBg")
function CyberDeckBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function CyberDeckBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    if not ManualUiChrome.DrawNineSlice(nvg, "deck_panel", l.x, l.y, l.w, l.h, nil, nil, nil, nil, 0.98) then
        UITheme.DrawGlass(nvg, "panel", l.x, l.y, l.w, l.h)
    end
end

local CyberPillBg = UI.Widget:Extend("ManualCyberPillBg")
function CyberPillBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function CyberPillBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    if not ManualUiChrome.DrawNineSlice(nvg, "deck_pill", l.x, l.y, l.w, l.h, nil, nil, nil, nil, 0.96) then
        UITheme.DrawGlass(nvg, "pill", l.x, l.y, l.w, l.h)
    end
end

local CyberBtnBg = UI.Widget:Extend("ManualCyberBtnBg")
function CyberBtnBg:Init(props)
    props = props or {}
    local variant = props.variant or "slate"
    props.variant = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._variant = variant
    self._pressed = false
    self._disabled = false
end
function CyberBtnBg:SetVariant(v)
    self._variant = v or "slate"
end
function CyberBtnBg:SetPressed(p)
    self._pressed = not not p
end
function CyberBtnBg:SetDisabled(d)
    self._disabled = not not d
end
function CyberBtnBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local v = self._variant
    local key = "deck_btn_slate"
    if v == "gold" then
        key = "deck_btn_gold"
    elseif v == "green" then
        key = "raid_btn_green"
    elseif v == "red" then
        key = "leg_btn"
    elseif v == "blue" or v == "cyan" then
        key = "raid_btn_blue"
    end
    local yOff = self._pressed and 1.2 or 0
    local a = self._disabled and 0.45 or 1.0
    if not ManualUiChrome.DrawNineSlice(nvg, key, l.x, l.y + yOff, l.w, max(4, l.h - yOff), nil, nil, nil, nil, a) then
        UITheme.DrawGlass(nvg, v == "gold" and "btn_gold" or "btn_slate", l.x, l.y, l.w, l.h, {
            pressed = self._pressed,
            disabled = self._disabled,
        })
    end
end

function ManualUiChrome.CreateButton(opts)
    opts = opts or {}
    local variant = opts.variant or "slate"
    local bg = CyberBtnBg { variant = variant }
    local lbl = UI.Label {
        text = opts.text or "确认",
        fontSize = opts.fontSize or 14,
        fontWeight = "normal",
        color = (variant == "gold") and UITheme.C.ink or UITheme.C.white,
        whiteSpace = "nowrap",
        overflow = "hidden",
    }
    local btn = UI.Panel {
        id = opts.id,
        width = opts.width,
        height = opts.height or 44,
        flexGrow = opts.flexGrow,
        flexShrink = opts.flexShrink,
        flexBasis = opts.flexBasis,
        paddingHorizontal = opts.paddingHorizontal or 10,
        justifyContent = "center",
        alignItems = "center",
        borderWidth = 0,
        backgroundColor = UITheme.C.transparent,
        overflow = "visible",
        children = { bg, lbl },
        onPointerDown = function()
            if not bg._disabled then bg:SetPressed(true) end
        end,
        onPointerUp = function()
            bg:SetPressed(false)
        end,
        onClick = function(...)
            bg:SetPressed(false)
            if bg._disabled then return end
            if opts.onClick then opts.onClick(...) end
        end,
    }
    function btn:SetLabel(txt)
        lbl:SetText(txt or "")
    end
    function btn:SetVariant(v)
        v = v or "slate"
        bg:SetVariant(v)
        lbl:SetFontColor((v == "gold") and UITheme.C.ink or UITheme.C.white)
    end
    function btn:SetDisabled(d)
        bg:SetDisabled(d)
        if d then
            lbl:SetFontColor(UITheme.C.textDim)
        else
            lbl:SetFontColor((bg._variant == "gold") and UITheme.C.ink or UITheme.C.white)
        end
    end
    return btn
end

ManualUiChrome.CyberDeckBg = CyberDeckBg
ManualUiChrome.CyberPillBg = CyberPillBg
ManualUiChrome.CyberBtnBg = CyberBtnBg

return ManualUiChrome
