-- ============================================================================
-- PixelKit：像素风绘制工具（NanoVG）
--   * 图片按最近邻采样加载，整数坐标贴图，保证像素锐利
--   * UI 的基准像素 = 美术像素（main.lua 里把 UI.Scale 设成整数倍放大）
--   * 面板 / 按钮 / 进度条全部用 1px 像素描边绘制，不用圆角和渐变
-- ============================================================================

local Art = require("wangba/ArtManifest")

local Pix = {}

-- ---------------------------------------------------------------------------
-- 调色板（与 art/build_art.py 保持一致，只列 UI 用到的）
-- ---------------------------------------------------------------------------
Pix.C = {
    ink      = { 7, 6, 13 },
    night0   = { 12, 10, 23 },
    night1   = { 18, 15, 34 },
    night2   = { 25, 21, 46 },
    night3   = { 33, 27, 59 },
    plum     = { 53, 43, 88 },
    plumHi   = { 84, 68, 122 },
    lilac    = { 136, 120, 174 },
    text     = { 230, 230, 240 },
    dim      = { 146, 146, 168 },
    amber    = { 255, 210, 126 },
    amberDk  = { 212, 132, 58 },
    neon     = { 238, 82, 148 },
    neonDk   = { 126, 31, 102 },
    cyan     = { 98, 212, 188 },
    cyanDk   = { 31, 114, 118 },
    green    = { 126, 200, 106 },
    red      = { 216, 68, 78 },
    blue     = { 114, 168, 240 },
}

local function rgba(c, a)
    return nvgRGBA(c[1], c[2], c[3], a or 255)
end
Pix.rgba = rgba

local floor = math.floor

-- ---------------------------------------------------------------------------
-- 图片
-- ---------------------------------------------------------------------------
local images = {}          -- path -> { handle, w, h }
local failed = {}

local function ImageFlags()
    -- NanoVG C API 的 NVG_IMAGE_NEAREST = 1<<5；绑定里没导出常量时用数值兜底
    return NVG_IMAGE_NEAREST or 32
end

--- 加载图片（每个路径只加载一次）。w/h 取自素材清单，避免依赖 nvgImageSize。
function Pix.Image(nvg, path, w, h)
    local img = images[path]
    if img then return img end
    if failed[path] then return nil end
    local handle = nvgCreateImage(nvg, path, ImageFlags())
    if (not handle or handle <= 0) and cache and cache.GetResourceFileName then
        local full = cache:GetResourceFileName(path)
        if full and full ~= "" then
            handle = nvgCreateImage(nvg, full, ImageFlags())
        end
    end
    if not handle or handle <= 0 then
        failed[path] = true
        print("[PixelKit] 图片加载失败: " .. tostring(path))
        return nil
    end
    img = { handle = handle, w = w, h = h }
    images[path] = img
    print("[PixelKit] 图片已加载: " .. path .. " handle=" .. tostring(handle))
    return img
end

--- 从图集中贴一块：源矩形 (sx,sy,sw,sh) → 目标 (dx,dy)，scale 为整数倍
function Pix.Blit(nvg, img, sx, sy, sw, sh, dx, dy, scale, alpha)
    if not img then return end
    scale = scale or 1
    dx, dy = floor(dx + 0.5), floor(dy + 0.5)
    local pat = nvgImagePattern(nvg, dx - sx * scale, dy - sy * scale, img.w * scale, img.h * scale, 0,
        img.handle, alpha or 1)
    nvgBeginPath(nvg)
    nvgRect(nvg, dx, dy, sw * scale, sh * scale)
    nvgFillPaint(nvg, pat)
    nvgFill(nvg)
end

--- 整张图
function Pix.Draw(nvg, img, dx, dy, scale, alpha)
    if not img then return end
    Pix.Blit(nvg, img, 0, 0, img.w, img.h, dx, dy, scale, alpha)
end

-- 叠加混合（辉光）。绑定里没有该 API 时退化为普通透明混合。
function Pix.BeginAdditive(nvg)
    if nvgGlobalCompositeOperation and NVG_LIGHTER then
        nvgGlobalCompositeOperation(nvg, NVG_LIGHTER)
        return true
    end
    return false
end

function Pix.EndAdditive(nvg)
    if nvgGlobalCompositeOperation and NVG_SOURCE_OVER then
        nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER)
    end
end

-- ---------------------------------------------------------------------------
-- 基础图形
-- ---------------------------------------------------------------------------
function Pix.Rect(nvg, x, y, w, h, c, a)
    if w <= 0 or h <= 0 then return end
    nvgBeginPath(nvg)
    nvgRect(nvg, floor(x + 0.5), floor(y + 0.5), floor(w + 0.5), floor(h + 0.5))
    nvgFillColor(nvg, rgba(c, a))
    nvgFill(nvg)
end

--- 像素面板：外黑边 + 左上高光 + 右下阴影 + 半透明底 + 可选霓虹顶线
function Pix.Panel(nvg, x, y, w, h, opt)
    opt = opt or {}
    local R = Pix.Rect
    local C = Pix.C
    x, y, w, h = floor(x), floor(y), floor(w), floor(h)
    R(nvg, x + 1, y, w - 2, h, C.ink)
    R(nvg, x, y + 1, w, h - 2, C.ink)
    R(nvg, x + 1, y + 1, w - 2, h - 2, opt.fill or C.night1, opt.alpha or 236)
    R(nvg, x + 2, y + 1, w - 4, 1, opt.hi or C.plum)
    R(nvg, x + 1, y + 2, 1, h - 4, opt.hi or C.plum)
    R(nvg, x + 2, y + h - 2, w - 4, 1, C.night0)
    R(nvg, x + w - 2, y + 2, 1, h - 4, C.night0)
    if opt.accent then
        R(nvg, x + 3, y + 1, w - 6, 1, opt.accent)
        R(nvg, x + 3, y + 2, 10, 1, opt.accent, 120)
    end
end

--- 像素按钮。state: "normal" | "pressed" | "disabled"；kind: "primary" | "secondary"
function Pix.ButtonFrame(nvg, x, y, w, h, state, kind)
    local C, R = Pix.C, Pix.Rect
    x, y, w, h = floor(x), floor(y), floor(w), floor(h)
    local face, hi, lo
    if kind == "primary" then
        face, hi, lo = { 136, 74, 44 }, { 242, 169, 74 }, { 71, 36, 26 }
    else
        face, hi, lo = C.night3, C.plumHi, C.night0
    end
    if state == "disabled" then
        face, hi, lo = C.night2, C.night3, C.night0
    end
    local dy = (state == "pressed") and 2 or 0
    -- 底部厚边（按下时被压平）
    R(nvg, x + 1, y + 2, w - 2, h - 2, C.ink)
    R(nvg, x, y + 3, w, h - 4, C.ink)
    if state ~= "pressed" then
        R(nvg, x + 1, y + h - 4, w - 2, 3, lo)
    end
    -- 按钮面
    local fy, fh = y + dy, h - 4
    R(nvg, x + 1, fy, w - 2, fh, C.ink)
    R(nvg, x, fy + 1, w, fh - 2, C.ink)
    R(nvg, x + 1, fy + 1, w - 2, fh - 2, face)
    R(nvg, x + 2, fy + 1, w - 4, 1, hi)
    R(nvg, x + 1, fy + 2, 1, fh - 4, hi)
    R(nvg, x + 2, fy + fh - 2, w - 4, 1, lo)
    return dy
end

--- 分段像素进度条
function Pix.SegBar(nvg, x, y, w, h, v, col)
    local C, R = Pix.C, Pix.Rect
    R(nvg, x, y, w, h, C.ink)
    local inner = w - 2
    local segs = math.max(1, floor((inner + 1) / 3))
    local on = floor(math.max(0, math.min(1, v)) * segs + 0.5)
    for i = 0, segs - 1 do
        local c = (i < on) and col or C.night3
        R(nvg, x + 1 + i * 3, y + 1, 2, h - 2, c)
    end
end

-- ---------------------------------------------------------------------------
-- 文字（Fusion Pixel 12px，只用 12 / 24 两档，保证整数倍锐利）
-- ---------------------------------------------------------------------------
local fontFace = "pixel"
local fontSizeFn = nil

function Pix.SetFont(face, sizeFn)
    fontFace = face or "pixel"
    fontSizeFn = sizeFn
end

local function FontSize(px)
    if fontSizeFn then return fontSizeFn(px) end
    return px
end

--- align: "left" | "center" | "right"；y 为文字顶部
function Pix.Text(nvg, x, y, str, size, col, align, alpha)
    size = size or 12
    nvgFontFace(nvg, fontFace)
    nvgFontSize(nvg, FontSize(size))
    local h = NVG_ALIGN_LEFT
    if align == "center" then h = NVG_ALIGN_CENTER elseif align == "right" then h = NVG_ALIGN_RIGHT end
    nvgTextAlign(nvg, h + (NVG_ALIGN_TOP or 0))
    x, y = floor(x + 0.5), floor(y + 0.5)
    if not NVG_ALIGN_TOP then y = y + size * 0.8 end
    -- 1px 投影，深色背景上更清楚
    nvgFillColor(nvg, rgba(Pix.C.ink, alpha or 255))
    nvgText(nvg, x, y + 1, str)
    nvgFillColor(nvg, rgba(col or Pix.C.text, alpha or 255))
    nvgText(nvg, x, y, str)
end

--- 估算文字宽度（像素字体等宽：中文 = size，ASCII ≈ size/2）
function Pix.TextWidth(str, size)
    size = size or 12
    local w = 0
    for _, cp in utf8.codes(str) do
        w = w + ((cp < 128) and (size // 2) or size)
    end
    return w
end

-- ---------------------------------------------------------------------------
-- 图标（UI 图集 / 道具图集）
-- ---------------------------------------------------------------------------
function Pix.Icon(nvg, name, x, y, scale)
    local ui = Art.ui
    local r = ui.rects[name]
    if not r then return end
    local img = Pix.Image(nvg, ui.file, ui.w, ui.h)
    Pix.Blit(nvg, img, r.x, r.y, r.w, r.h, x, y, scale or 1)
end

function Pix.IconSize(name)
    local r = Art.ui.rects[name]
    if not r then return 0, 0 end
    return r.w, r.h
end

function Pix.Item(nvg, index, x, y, scale)
    local it = Art.items
    local img = Pix.Image(nvg, it.file, it.size * #it.names, it.size)
    Pix.Blit(nvg, img, (index - 1) * it.size, 0, it.size, it.size, x, y, scale or 1)
end

--- 关闭按钮的叉（字体里不一定有 ✕，直接画）
function Pix.Cross(nvg, cx, cy, col)
    for i = -3, 3 do
        Pix.Rect(nvg, cx + i, cy + i, 1, 1, col)
        Pix.Rect(nvg, cx + i, cy - i, 1, 1, col)
        Pix.Rect(nvg, cx + i + 1, cy + i, 1, 1, col)
        Pix.Rect(nvg, cx + i + 1, cy - i, 1, 1, col)
    end
end

return Pix
