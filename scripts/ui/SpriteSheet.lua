-- ============================================================================
-- SpriteSheet: 序列帧 / 宫格合图 NanoVG 裁剪绘制器
--   * 支持 cols x rows 均分网格裁剪（含 0-based frameIdx 或 1-based col/row）
--   * 支持水平镜像 flipX、透明度、contain / cover 适配与加色叠加 DrawAdditiveFrame
-- ============================================================================
local UITheme = require("ui/UITheme")

local SpriteSheet = {}

local floor, max, min = math.floor, math.max, math.min

--- 绘制 cols x rows 图集中的第 (col0, row0) 格（均为 0-based）
function SpriteSheet.DrawCell(nvg, path, col0, row0, cols, rows, dx, dy, dw, dh, opts)
    if not nvg or dw <= 0 or dh <= 0 then return false end
    local img = UITheme.LoadHDImage(nvg, path)
    if not img then return false end

    cols = max(1, floor(cols or 1))
    rows = max(1, floor(rows or 1))
    col0 = max(0, min(cols - 1, floor(col0 or 0)))
    row0 = max(0, min(rows - 1, floor(row0 or 0)))

    local alpha = opts and opts.alpha or 1.0
    local fit = opts and opts.fit or "contain"
    local flipX = opts and opts.flipX == true
    local rot = opts and opts.rot or 0

    local cellW = img.w / cols
    local cellH = img.h / rows
    local scale = (fit == "cover") and max(dw / cellW, dh / cellH) or min(dw / cellW, dh / cellH)
    if opts and opts.scale then scale = scale * opts.scale end

    local renderW = cellW * scale
    local renderH = cellH * scale
    local totalW = img.w * scale
    local totalH = img.h * scale

    local anchorY = opts and opts.anchorY or 0.5
    local offX = (dw - renderW) * 0.5
    local offY = (dh - renderH) * anchorY

    nvgSave(nvg)
    if opts and opts.additive and nvgGlobalCompositeOperation and NVG_LIGHTER then
        nvgGlobalCompositeOperation(nvg, NVG_LIGHTER)
    end
    if flipX or rot ~= 0 then
        local cx, cy = dx + dw * 0.5, dy + dh * 0.5
        nvgTranslate(nvg, cx, cy)
        if rot ~= 0 then nvgRotate(nvg, rot) end
        if flipX then nvgScale(nvg, -1, 1) end
        local rx = -dw * 0.5 + offX
        local ry = -dh * 0.5 + offY
        nvgIntersectScissor(nvg, rx, ry, renderW, renderH)
        local imgX = rx - col0 * renderW
        local imgY = ry - row0 * renderH
        local pat = nvgImagePattern(nvg, imgX, imgY, totalW, totalH, 0, img.handle, alpha)
        nvgBeginPath(nvg)
        nvgRect(nvg, rx, ry, renderW, renderH)
        nvgFillPaint(nvg, pat)
        nvgFill(nvg)
    else
        local rx = dx + offX
        local ry = dy + offY
        nvgIntersectScissor(nvg, rx, ry, renderW, renderH)
        local imgX = rx - col0 * renderW
        local imgY = ry - row0 * renderH
        local pat = nvgImagePattern(nvg, imgX, imgY, totalW, totalH, 0, img.handle, alpha)
        nvgBeginPath(nvg)
        nvgRect(nvg, rx, ry, renderW, renderH)
        nvgFillPaint(nvg, pat)
        nvgFill(nvg)
    end
    if opts and opts.additive and nvgGlobalCompositeOperation then
        nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER or 0)
    end
    nvgRestore(nvg)
    return true
end

--- 按 0-based frameIdx 绘制序列帧
function SpriteSheet.DrawFrame(nvg, path, frameIdx0, cols, rows, dx, dy, dw, dh, opts)
    cols = max(1, floor(cols or 1))
    rows = max(1, floor(rows or 1))
    local total = cols * rows
    local idx = max(0, floor(frameIdx0 or 0)) % total
    local col0 = idx % cols
    local row0 = floor(idx / cols)
    return SpriteSheet.DrawCell(nvg, path, col0, row0, cols, rows, dx, dy, dw, dh, opts)
end

--- 按 1-based cellIdx（从左到右、从上到下）绘制图集道具
function SpriteSheet.DrawGridIcon(nvg, path, cellIdx1, cols, rows, dx, dy, dw, dh, opts)
    cols = max(1, floor(cols or 1))
    rows = max(1, floor(rows or 1))
    local idx0 = max(0, floor((cellIdx1 or 1) - 1))
    local col0 = idx0 % cols
    local row0 = floor(idx0 / cols)
    return SpriteSheet.DrawCell(nvg, path, col0, row0, cols, rows, dx, dy, dw, dh, opts)
end

--- 叠加态序列帧（用于刀光/爆闪/毒雾特效）
function SpriteSheet.DrawAdditiveFrame(nvg, path, frameIdx0, cols, rows, dx, dy, dw, dh, opts)
    local o = {}
    if opts then
        for k, v in pairs(opts) do o[k] = v end
    end
    o.additive = true
    return SpriteSheet.DrawFrame(nvg, path, frameIdx0, cols, rows, dx, dy, dw, dh, o)
end

return SpriteSheet
