-- ============================================================================
-- PixelKit：像素风绘制工具（NanoVG）
--   * UI 基准像素 = 美术像素（main.lua 把 UI.Scale 设为整数倍），图片最近邻采样
--   * 面板 / 按钮 / 进度条都是 1px 像素描边，坐标全部取整，保证锐利
--   * 只依赖 NanoVG C API 同名函数；绑定里可能缺的常量都做了兜底
-- ============================================================================

local Pix = {}

local floor = math.floor

-- 调色板（与 art/build_art.py 一致）
Pix.C = {
    ink     = { 7, 6, 13 },
    night0  = { 12, 10, 23 },
    night1  = { 18, 15, 34 },
    night2  = { 25, 21, 46 },
    night3  = { 33, 27, 59 },
    plum    = { 53, 43, 88 },
    plumHi  = { 84, 68, 122 },
    text    = { 230, 230, 240 },
    dim     = { 146, 146, 168 },
    amber   = { 255, 210, 126 },
    amberDk = { 212, 132, 58 },
    neon    = { 238, 82, 148 },
    cyan    = { 98, 212, 188 },
    cyanDk  = { 31, 114, 118 },
    green   = { 126, 200, 106 },
    red     = { 216, 68, 78 },
    white   = { 255, 255, 255 },
    rain    = { 142, 170, 180 },
    smoke   = { 188, 188, 204 },
}

local function rgba(c, a)
    return nvgRGBA(c[1], c[2], c[3], a or 255)
end
Pix.rgba = rgba

-- ---------------------------------------------------------------------------
-- 图片
-- ---------------------------------------------------------------------------
local images, failed = {}, {}

local function ImageFlags()
    return NVG_IMAGE_NEAREST or 32     -- NanoVG: NVG_IMAGE_NEAREST = 1 << 5
end

--- 加载图片（每个路径只加载一次）。w/h 来自素材清单。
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
    return img
end

--- 贴图集中的一块：源 (sx,sy,sw,sh) → 目标 (dx,dy)，scale 整数倍；flip=true 时水平翻转
function Pix.Blit(nvg, img, sx, sy, sw, sh, dx, dy, scale, alpha, flip)
    if not img then return end
    scale = scale or 1
    dx, dy = floor(dx + 0.5), floor(dy + 0.5)
    local w, h = sw * scale, sh * scale
    if flip then
        nvgSave(nvg)
        nvgTranslate(nvg, dx + w, dy)
        nvgScale(nvg, -1, 1)
        dx, dy = 0, 0
    end
    local pat = nvgImagePattern(nvg, dx - sx * scale, dy - sy * scale, img.w * scale, img.h * scale, 0,
        img.handle, alpha or 1)
    nvgBeginPath(nvg)
    nvgRect(nvg, dx, dy, w, h)
    nvgFillPaint(nvg, pat)
    nvgFill(nvg)
    if flip then nvgRestore(nvg) end
end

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

--- 像素面板：外黑边（切角）+ 左上高光 + 右下阴影 + 半透明底 + 可选顶部强调线
function Pix.Panel(nvg, x, y, w, h, opt)
    opt = opt or {}
    local R, C = Pix.Rect, Pix.C
    x, y, w, h = floor(x), floor(y), floor(w), floor(h)
    R(nvg, x + 1, y, w - 2, h, C.ink)
    R(nvg, x, y + 1, w, h - 2, C.ink)
    R(nvg, x + 1, y + 1, w - 2, h - 2, opt.fill or C.night1, opt.alpha or 232)
    local hi = opt.hi or C.plum
    R(nvg, x + 2, y + 1, w - 4, 1, hi)
    R(nvg, x + 1, y + 2, 1, h - 4, hi)
    R(nvg, x + 2, y + h - 2, w - 4, 1, C.night0)
    R(nvg, x + w - 2, y + 2, 1, h - 4, C.night0)
    if opt.accent then
        R(nvg, x + 3, y + 1, w - 6, 1, opt.accent)
    end
end

--- 像素按钮。kind: "normal" | "primary" | "active"；pressed 时按钮面下沉 2px
function Pix.Button(nvg, x, y, w, h, kind, pressed)
    local R, C = Pix.Rect, Pix.C
    x, y, w, h = floor(x), floor(y), floor(w), floor(h)
    local face, hi, lo
    if kind == "primary" or kind == "active" then
        face, hi, lo = { 136, 74, 44 }, (kind == "active") and C.amber or { 242, 169, 74 }, { 71, 36, 26 }
    else
        face, hi, lo = C.night3, C.plumHi, C.night0
    end
    local dy = pressed and 2 or 0
    R(nvg, x + 1, y + 2, w - 2, h - 2, C.ink)
    R(nvg, x, y + 3, w, h - 4, C.ink)
    if not pressed then R(nvg, x + 1, y + h - 4, w - 2, 3, lo) end
    local fy, fh = y + dy, h - 3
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
    local R, C = Pix.Rect, Pix.C
    R(nvg, x, y, w, h, C.ink)
    local segs = math.max(1, (w - 1) // 3)
    local on = floor(math.max(0, math.min(1, v)) * segs + 0.5)
    for i = 0, segs - 1 do
        R(nvg, x + 1 + i * 3, y + 1, 2, h - 2, (i < on) and col or C.night3)
    end
end

--- 红点
function Pix.Dot(nvg, x, y)
    local R, C = Pix.Rect, Pix.C
    R(nvg, x - 2, y - 3, 5, 7, C.ink)
    R(nvg, x - 3, y - 2, 7, 5, C.ink)
    R(nvg, x - 2, y - 2, 5, 5, C.red)
    R(nvg, x - 1, y - 1, 1, 1, { 255, 170, 170 })
end

-- ---------------------------------------------------------------------------
-- 文字（Fusion Pixel 12px：只用 12 / 24 两档）
-- ---------------------------------------------------------------------------
local fontFace = "pixel"
local fontSizeFn = nil

function Pix.SetFont(face, sizeFn)
    fontFace = face or "pixel"
    fontSizeFn = sizeFn
end

--- align: "left" | "center" | "right"；y 是文字顶部
function Pix.Text(nvg, x, y, str, size, col, align, alpha)
    size = size or 12
    nvgFontFace(nvg, fontFace)
    nvgFontSize(nvg, fontSizeFn and fontSizeFn(size) or size)
    local ha = NVG_ALIGN_LEFT
    if align == "center" then ha = NVG_ALIGN_CENTER elseif align == "right" then ha = NVG_ALIGN_RIGHT end
    local va = NVG_ALIGN_TOP
    if va == nil then
        va = NVG_ALIGN_BASELINE or 0
        y = y + size * 0.85
    end
    nvgTextAlign(nvg, ha + va)
    x, y = floor(x + 0.5), floor(y + 0.5)
    nvgFillColor(nvg, rgba(Pix.C.ink, alpha or 255))
    nvgText(nvg, x, y + 1, str)
    nvgFillColor(nvg, rgba(col or Pix.C.text, alpha or 255))
    nvgText(nvg, x, y, str)
end

--- 像素字体等宽估算：中文 = size，ASCII = size / 2
function Pix.TextWidth(str, size)
    size = size or 12
    local w = 0
    for _, cp in utf8.codes(str) do
        w = w + ((cp < 128) and (size // 2) or size)
    end
    return w
end

-- ---------------------------------------------------------------------------
-- 图标（UI 图集，16x16）
-- ---------------------------------------------------------------------------
local uiAtlas = nil

function Pix.SetUIAtlas(ui)
    uiAtlas = ui
end

function Pix.Icon(nvg, name, x, y, scale)
    if not uiAtlas then return end
    local r = uiAtlas.rects[name]
    if not r then return end
    local img = Pix.Image(nvg, uiAtlas.file, uiAtlas.w, uiAtlas.h)
    Pix.Blit(nvg, img, r.x, r.y, r.w, r.h, x, y, scale or 1)
end

--- 千分位
function Pix.Thousands(n)
    local s = tostring(floor(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if out:sub(1, 1) == "," then out = out:sub(2) end
    return out
end

return Pix
