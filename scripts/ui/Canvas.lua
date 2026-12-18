-- ============================================================================
-- Canvas: 手机竖屏 + 平板/横屏居中画布与暗夜霓虹侧边栏适配模块
--   * 设计基准：390 × 680（UI.Scale.DESIGN_RESOLUTION(390, 680)）
--   * 宽屏 / 平板（aspect > 0.62 或逻辑宽 > 430）自动居中 390px 竖屏画布并铺设暗夜氛围侧边栏
-- ============================================================================
local UI = require("urhox-libs/UI")

local Canvas = {}

Canvas.DESIGN_W = 390
Canvas.MIN_H = 680
Canvas.WIDE_ASPECT_THRESHOLD = 0.62

function Canvas.GetMetrics()
    local gw = (graphics and graphics.width) or 390
    local gh = (graphics and graphics.height) or 844
    if gh <= 0 then gh = 680 end
    local scale = math.min(gw / Canvas.DESIGN_W, gh / Canvas.MIN_H)
    if scale <= 0 then scale = 1.0 end
    local rootW = math.floor(gw / scale + 0.5)
    local rootH = math.floor(gh / scale + 0.5)
    local aspect = gw / gh
    local isWide = (aspect > Canvas.WIDE_ASPECT_THRESHOLD) and (rootW > Canvas.DESIGN_W + 24)
    local canvasW = isWide and Canvas.DESIGN_W or rootW
    local sideW = isWide and math.max(0, math.floor((rootW - canvasW) * 0.5)) or 0
    return {
        scale = scale,
        rootW = rootW,
        rootH = rootH,
        canvasW = canvasW,
        sideW = sideW,
        isWide = isWide,
        isCompact = (rootW < 380 or rootH < 700),
        safeTop = (rootH < 700) and 4 or 6,
        safeBottom = (rootH < 700) and 4 or 6,
    }
end

local SideBarCanvas = UI.Widget:Extend("SideBarCanvas")
function SideBarCanvas:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function SideBarCanvas:Render(nvg)
    local m = Canvas.GetMetrics()
    if not m.isWide or m.sideW <= 8 then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 0 or l.h <= 0 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local cx = x + w * 0.5
    local half = m.canvasW * 0.5
    local leftEdge = cx - half
    local rightEdge = cx + half

    nvgSave(nvg)
    -- 两侧暗夜网格与霓虹收边高光线
    for _, side in ipairs({ { x, math.max(0, leftEdge - x), leftEdge, -1 }, { rightEdge, math.max(0, x + w - rightEdge), rightEdge, 1 } }) do
        local sx, sw, rimX, dir = side[1], side[2], side[3], side[4]
        if sw > 2 then
            nvgBeginPath(nvg)
            nvgRect(nvg, sx, y, sw, h)
            local x0 = (dir < 0) and sx or rimX
            local x1 = (dir < 0) and rimX or (sx + sw)
            local cEdge = (dir < 0) and nvgRGBA(8, 12, 26, 255) or nvgRGBA(18, 24, 52, 255)
            local cInner = (dir < 0) and nvgRGBA(18, 24, 52, 255) or nvgRGBA(8, 12, 26, 255)
            nvgFillPaint(nvg, nvgLinearGradient(nvg, x0, y, x1, y, cEdge, cInner))
            nvgFill(nvg)

            -- 细微赛博斜光条装饰
            nvgBeginPath(nvg)
            nvgRect(nvg, rimX - (dir < 0 and 2 or 0), y, 2, h)
            nvgFillColor(nvg, nvgRGBA(80, 220, 255, 110))
            nvgFill(nvg)
        end
    end
    nvgRestore(nvg)
end

Canvas.SideBarCanvas = SideBarCanvas

function Canvas.ApplyScale()
    local m = Canvas.GetMetrics()
    if UI and UI.SetScale then
        if UI.Scale and UI.Scale.DESIGN_RESOLUTION then
            UI.SetScale(UI.Scale.DESIGN_RESOLUTION(Canvas.DESIGN_W, Canvas.MIN_H))
        else
            UI.SetScale(m.scale)
        end
    end
    if UI and UI.MarkLayoutDirty then UI.MarkLayoutDirty() end
    return m
end

function Canvas.ApplyHostStyle(hostPanel)
    if not hostPanel then return Canvas.GetMetrics() end
    local m = Canvas.GetMetrics()
    if m.isWide then
        hostPanel:SetStyle({ width = m.canvasW, height = "100%", alignSelf = "center", overflow = "hidden" })
    else
        hostPanel:SetStyle({ width = "100%", height = "100%", alignSelf = "center", overflow = "hidden" })
    end
    if UI and UI.MarkLayoutDirty then UI.MarkLayoutDirty() end
    return m
end

return Canvas
