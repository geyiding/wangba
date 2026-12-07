-- ============================================================================
-- CycleLedgerWidget: 状态说明彩色进度条 + 对齐收支对账表（NanoVG 高精渲染）
--   * StatGaugeBar: 暗底细槽 + 渐变流光填充条，紧贴概念图视觉
--   * CycleLedgerTable: 严格列对齐「项目 | 收支明细 | 金额」财务对账表
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")

local CycleLedgerWidget = {}

local GAUGE_PALETTES = {
    en = { { 24, 152, 255 }, { 88, 226, 255 } },
    fu = { { 255, 146, 26 }, { 255, 212, 76 } },
    mo = { { 240, 62, 134 }, { 255, 128, 184 } },
    he = { { 36, 206, 94 },  { 106, 244, 142 } },
    hy = { { 20, 198, 184 }, { 92, 242, 224 } },
    fm = { { 134, 72, 255 }, { 196, 128, 255 } },
}

-- ---------------------------------------------------------------------------
-- 1) StatGaugeBar
-- ---------------------------------------------------------------------------
local StatGaugeBar = UI.Widget:Extend("StatGaugeBarWidget")

function StatGaugeBar:Init(props)
    props = props or {}
    local k = props.statKey or "en"
    local val = props.value or 0.5
    props.statKey = nil
    props.value = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._statKey = k
    self._pct = math.max(0, math.min(1, val))
end

function StatGaugeBar:SetValue(v)
    self._pct = math.max(0, math.min(1, tonumber(v) or 0))
end

function StatGaugeBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = h * 0.5
    local pal = GAUGE_PALETTES[self._statKey] or GAUGE_PALETTES.en
    local c1, c2 = pal[1], pal[2]

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(11, 18, 34, 232))
    nvgFill(nvg)
    nvgStrokeColor(nvg, nvgRGBA(88, 124, 182, 110))
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)

    local fw = math.floor(w * self._pct + 0.5)
    if self._pct > 0.01 and fw < h then fw = math.min(w, h) end
    if fw >= 4 then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 1, y + 1, math.max(2, fw - 2), math.max(2, h - 2), math.max(2, r - 1))
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + fw, y,
            nvgRGBA(c1[1], c1[2], c1[3], 255), nvgRGBA(c2[1], c2[2], c2[3], 255)))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

CycleLedgerWidget.StatGaugeBar = StatGaugeBar

-- ---------------------------------------------------------------------------
-- 2) CycleLedgerTable
-- ---------------------------------------------------------------------------
local CycleLedgerTable = UI.Widget:Extend("CycleLedgerTableWidget")

function CycleLedgerTable:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._data = {
        incRows = { { label = "暂无现金收入", val = 0 } },
        incTotal = 0,
        expRows = { { label = "暂无现金支出", val = 0 } },
        expTotal = 0,
        goldText = "无色币 0.0万  |  摸金币 0.0万  |  元宝 0.0万",
        cashVal = 0,
        cardVal = 0,
    }
end

function CycleLedgerTable:SetData(d)
    if type(d) == "table" then
        self._data = d
    end
end

local function alignLeftMid()   return (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16) end
local function alignCenterMid() return (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16) end
local function alignRightMid()  return (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_MIDDLE or 16) end

local function fillRound(nvg, x, y, w, h, r, rgba, strokeRgba)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(rgba[1], rgba[2], rgba[3], rgba[4]))
    nvgFill(nvg)
    if strokeRgba then
        nvgStrokeColor(nvg, nvgRGBA(strokeRgba[1], strokeRgba[2], strokeRgba[3], strokeRgba[4]))
        nvgStrokeWidth(nvg, 1.0)
        nvgStroke(nvg)
    end
end

local function drawHLine(nvg, x1, x2, y, rgba)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x1, y)
    nvgLineTo(nvg, x2, y)
    nvgStrokeColor(nvg, nvgRGBA(rgba[1], rgba[2], rgba[3], rgba[4]))
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)
end

function CycleLedgerTable:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 20 or l.h <= 60 then return end
    local d = self._data or {}
    local incRows = d.incRows or {}
    local expRows = d.expRows or {}
    if #incRows == 0 then incRows = { { label = "本期暂无收入", val = 0 } } end
    if #expRows == 0 then expRows = { { label = "本期暂无支出", val = 0 } } end

    local x, y, w, h = l.x, l.y, l.w, l.h
    local font = UITheme.fontFace or "sans"
    local hdrH = 26
    local barH = 26
    local gapBar = 5
    local mainTableH = math.max(120, h - (barH * 2 + gapBar * 2))
    local col1W = math.floor(w * 0.25)
    local colRightX = x + col1W
    local colRightW = w - col1W
    local amtX = x + w - 12
    local detX = colRightX + 12

    local incCount = #incRows + 1
    local expCount = #expRows + 1
    local bodyH = math.max(60, mainTableH - hdrH)
    local rowH = bodyH / (incCount + expCount)
    local incH = rowH * incCount
    local expH = rowH * expCount

    nvgSave(nvg)
    nvgFontFace(nvg, font)

    -- 1. 主财务对账表外底（暗蓝玻质感 + 细分割线）
    fillRound(nvg, x, y, w, mainTableH, 7, { 16, 26, 46, 232 }, { 92, 130, 188, 135 })

    -- 表头（项目 | 收支明细 | 金额）
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, x, y, w, hdrH, 7, 7, 0, 0)
    nvgFillColor(nvg, nvgRGBA(40, 62, 102, 225))
    nvgFill(nvg)

    nvgFontSize(nvg, 11.5)
    nvgFillColor(nvg, nvgRGBA(198, 220, 250, 255))
    nvgTextAlign(nvg, alignCenterMid())
    nvgText(nvg, x + col1W * 0.5, y + hdrH * 0.5, "项目")
    nvgTextAlign(nvg, alignLeftMid())
    nvgText(nvg, detX, y + hdrH * 0.5, "收支明细")
    nvgTextAlign(nvg, alignRightMid())
    nvgText(nvg, amtX, y + hdrH * 0.5, "金额")

    local cy = y + hdrH
    -- 收入区底色
    nvgBeginPath(nvg)
    nvgRect(nvg, x + 1, cy, w - 2, incH)
    nvgFillColor(nvg, nvgRGBA(16, 54, 48, 145))
    nvgFill(nvg)
    -- 收入小计底highlight
    nvgBeginPath(nvg)
    nvgRect(nvg, colRightX, cy + (#incRows) * rowH, colRightW - 1, rowH)
    nvgFillColor(nvg, nvgRGBA(24, 88, 68, 175))
    nvgFill(nvg)

    -- 左侧合并「收入项」
    nvgFontSize(nvg, 13.5)
    nvgFillColor(nvg, nvgRGBA(102, 238, 152, 255))
    nvgTextAlign(nvg, alignCenterMid())
    nvgText(nvg, x + col1W * 0.5, cy + incH * 0.5, "收入项")

    for i, r in ipairs(incRows) do
        local ry = cy + (i - 0.5) * rowH
        nvgFontSize(nvg, 12)
        nvgFillColor(nvg, nvgRGBA(226, 238, 252, 245))
        nvgTextAlign(nvg, alignLeftMid())
        nvgText(nvg, detX, ry, r.label or "收入")
        nvgFillColor(nvg, nvgRGBA(110, 242, 156, 255))
        nvgTextAlign(nvg, alignRightMid())
        nvgText(nvg, amtX, ry, string.format("+¥%d", math.floor(r.val or 0)))
        drawHLine(nvg, colRightX, x + w - 1, cy + i * rowH, { 112, 178, 162, 70 })
    end
    -- 收入小计
    local incSubY = cy + (#incRows + 0.5) * rowH
    nvgFontSize(nvg, 12.5)
    nvgFillColor(nvg, nvgRGBA(116, 248, 162, 255))
    nvgTextAlign(nvg, alignLeftMid())
    nvgText(nvg, detX, incSubY, "收入小计")
    nvgTextAlign(nvg, alignRightMid())
    nvgText(nvg, amtX, incSubY, string.format("+¥%d", math.floor(d.incTotal or 0)))

    -- 收入与支出大分隔线
    local ey = cy + incH
    drawHLine(nvg, x + 1, x + w - 1, ey, { 104, 144, 200, 140 })

    -- 支出区底色
    nvgBeginPath(nvg)
    nvgRect(nvg, x + 1, ey, w - 2, expH - 1)
    nvgFillColor(nvg, nvgRGBA(62, 24, 34, 150))
    nvgFill(nvg)
    -- 支出小计底highlight
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, colRightX, ey + (#expRows) * rowH, colRightW - 1, rowH - 1, 0, 0, 6, 0)
    nvgFillColor(nvg, nvgRGBA(96, 32, 42, 180))
    nvgFill(nvg)

    -- 左侧合并「支出项」
    nvgFontSize(nvg, 13.5)
    nvgFillColor(nvg, nvgRGBA(255, 118, 126, 255))
    nvgTextAlign(nvg, alignCenterMid())
    nvgText(nvg, x + col1W * 0.5, ey + expH * 0.5, "支出项")

    for i, r in ipairs(expRows) do
        local ry = ey + (i - 0.5) * rowH
        nvgFontSize(nvg, 12)
        nvgFillColor(nvg, nvgRGBA(226, 238, 252, 245))
        nvgTextAlign(nvg, alignLeftMid())
        nvgText(nvg, detX, ry, r.label or "支出")
        nvgFillColor(nvg, nvgRGBA(255, 126, 132, 255))
        nvgTextAlign(nvg, alignRightMid())
        nvgText(nvg, amtX, ry, string.format("-¥%d", math.floor(r.val or 0)))
        drawHLine(nvg, colRightX, x + w - 1, ey + i * rowH, { 196, 112, 124, 70 })
    end
    -- 支出小计
    local expSubY = ey + (#expRows + 0.5) * rowH
    nvgFontSize(nvg, 12.5)
    nvgFillColor(nvg, nvgRGBA(255, 134, 140, 255))
    nvgTextAlign(nvg, alignLeftMid())
    nvgText(nvg, detX, expSubY, "支出小计")
    nvgTextAlign(nvg, alignRightMid())
    nvgText(nvg, amtX, expSubY, string.format("-¥%d", math.floor(d.expTotal or 0)))

    -- 主表格竖分隔线
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, colRightX, y + 1)
    nvgLineTo(nvg, colRightX, y + mainTableH - 1)
    nvgStrokeColor(nvg, nvgRGBA(96, 134, 192, 120))
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)

    -- 2. 游戏币产出条（金色质感）
    local gY = y + mainTableH + gapBar
    fillRound(nvg, x, gY, w, barH, 6, { 72, 52, 18, 175 }, { 236, 182, 74, 165 })
    nvgFontSize(nvg, 11.5)
    nvgFillColor(nvg, nvgRGBA(255, 214, 96, 255))
    nvgTextAlign(nvg, alignLeftMid())
    nvgText(nvg, x + 10, gY + barH * 0.5, "打币产出")
    nvgFontSize(nvg, 11)
    nvgFillColor(nvg, nvgRGBA(248, 240, 212, 255))
    nvgTextAlign(nvg, alignRightMid())
    nvgText(nvg, x + w - 10, gY + barH * 0.5, d.goldText or "无色 0.0万 · 摸金 0.0万 · 元宝 0.0万")

    -- 3. 当前余额条（青蓝质感）
    local bY = gY + barH + gapBar
    fillRound(nvg, x, bY, w, barH, 6, { 16, 46, 82, 180 }, { 78, 184, 242, 155 })
    nvgFontSize(nvg, 11.5)
    nvgFillColor(nvg, nvgRGBA(120, 220, 255, 255))
    nvgTextAlign(nvg, alignLeftMid())
    nvgText(nvg, x + 10, bY + barH * 0.5, "当前余额")
    nvgFontSize(nvg, 11.5)
    nvgFillColor(nvg, nvgRGBA(242, 248, 255, 255))
    nvgTextAlign(nvg, alignRightMid())
    local balStr = string.format("现金 ¥%d  |  网费卡 ¥%d", math.floor(d.cashVal or 0), math.floor(d.cardVal or 0))
    if (d.heldDeposits or 0) > 0 then
        balStr = balStr .. string.format("  |  在途押金 ¥%d", math.floor(d.heldDeposits))
    end
    nvgText(nvg, x + w - 10, bY + barH * 0.5, balStr)

    nvgRestore(nvg)
end

CycleLedgerWidget.CycleLedgerTable = CycleLedgerTable

return CycleLedgerWidget
