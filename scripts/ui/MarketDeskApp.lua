-- ============================================================================
-- MarketDeskApp: 实时跳价盯盘（简易游戏币股市玩法 · 28根OHLC实时K线 + T+0买卖）
--   * 遵循 minigame-ui-spec：无Emoji / 无涉赌违禁词 / 无框中框 / 图大字少
--   * 保留易金阁与阿彪线下出金入口（切页直达），零破坏现有存档与渠道
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local Games = require("config/Games")
local Market = require("phase1/Market")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local MarketDeskApp = {}

-- 股市红涨绿跌配色
local COL_UP        = { 246, 90, 100 }
local COL_UP_SOFT   = { 246, 90, 100, 44 }
local COL_DN        = { 46, 226, 138 }
local COL_DN_SOFT   = { 46, 226, 138, 44 }
local COL_FLAT      = { 176, 190, 214 }
local COL_GOLD      = { 252, 206, 86 }
local COL_MA        = { 250, 184, 72 }

local ALIGN_L = NVG_ALIGN_LEFT or 1
local ALIGN_C = NVG_ALIGN_CENTER or 2
local ALIGN_R = NVG_ALIGN_RIGHT or 4
local ALIGN_T = NVG_ALIGN_TOP or 8
local ALIGN_M = NVG_ALIGN_MIDDLE or 16
local ALIGN_B = NVG_ALIGN_BOTTOM or 32

local function setVis(w, vis)
    if not w then return end
    if w.SetVisible then w:SetVisible(not not vis) end
    if w.SetStyle then w:SetStyle({ display = vis and "flex" or "none" }) end
end

local function dirColor(dirOrDelta)
    if dirOrDelta == "up" or (type(dirOrDelta) == "number" and dirOrDelta > 0.0001) then
        return COL_UP
    elseif dirOrDelta == "down" or (type(dirOrDelta) == "number" and dirOrDelta < -0.0001) then
        return COL_DN
    end
    return COL_FLAT
end

local function drawDashedH(nvg, x1, x2, y, col, a)
    local step, dash = 7, 4
    nvgBeginPath(nvg)
    local x = x1
    while x < x2 do
        nvgMoveTo(nvg, x, y)
        nvgLineTo(nvg, math.min(x2, x + dash), y)
        x = x + step
    end
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], a or 190))
    nvgStroke(nvg)
end

-- ---------------------------------------------------------------------------
-- 1) NanoVG 实时 K 线 + 均线 + 持仓成本线 + 成交量 + 快讯条终端组件
-- ---------------------------------------------------------------------------
local LiveStockChartWidget = UI.Widget:Extend("LiveStockChartWidgetV1")

function LiveStockChartWidget:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._curKey = "gold"
    self._curName = "无色金币"
    self._price = 1.25
    self._chgPct = 0
    self._high = 1.32
    self._low = 1.18
    self._avgCost = 0
    self._bal = 0
    self._candles = {}
    self._news = { text = "盘口开盘，三币实时撮合", curKey = "gold", dir = "flat" }
    self._pulse = 0.0
    self._flashDir = 0
    self._stamp = nil
    self._stampT = 0
end

function LiveStockChartWidget:SetData(d)
    self._curKey = d.curKey or "gold"
    self._curName = d.curName or "无色金币"
    self._price = d.price or 1.25
    self._chgPct = d.chgPct or 0
    self._high = d.high or self._price
    self._low = d.low or self._price
    self._avgCost = d.avgCost or 0
    self._bal = d.bal or 0
    self._candles = d.candles or {}
    self._news = d.news or { text = "盘口开盘，三币实时撮合", curKey = self._curKey, dir = "flat" }
end

function LiveStockChartWidget:TriggerTickFlash(dir)
    self._flashDir = dir or 0
    self._pulse = 1.0
end

function LiveStockChartWidget:ShowTradeStamp(text, tone)
    self._stamp = { text = text, tone = tone or "gold" }
    self._stampT = 2.2
end

function LiveStockChartWidget:StepAnim(dt)
    if self._pulse > 0 then
        self._pulse = math.max(0, self._pulse - dt * 1.4)
    end
    if self._stampT > 0 then
        self._stampT = math.max(0, self._stampT - dt)
        if self._stampT <= 0 then self._stamp = nil end
    end
end

function LiveStockChartWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 16 or l.h <= 40 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 10
    local face = UITheme.fontFace or "sans"

    nvgSave(nvg)
    -- 终端深蓝黑渐变底板
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(16, 22, 38, 250), nvgRGBA(10, 14, 24, 252)))
    nvgFill(nvg)

    -- 外边框 + 顶高光
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(92, 134, 206, 118))
    nvgStroke(nvg)

    nvgIntersectScissor(nvg, x, y, w, h)

    local padX = 10
    local topH = 38
    local newsY = y + topH + 2
    local newsH = 22
    local chartTop = newsY + newsH + 6
    local chartBot = y + h - 32
    local volTop = chartBot + 4
    local volBot = y + h - 6
    local chartL = x + padX
    local chartR = x + w - 42
    local cw = math.max(40, chartR - chartL)
    local ch = math.max(40, chartBot - chartTop)

    -- 1. 顶部行情抬头：现价 + 涨跌幅 + 最高最低 + 实时脉冲灯
    local isUp = self._chgPct >= 0.01
    local isDn = self._chgPct <= -0.01
    local priceCol = isUp and COL_UP or (isDn and COL_DN or COL_FLAT)

    if self._pulse > 0.02 then
        local fc = (self._flashDir >= 0) and COL_UP or COL_DN
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 4, y + 3, 128, topH - 2, 7)
        nvgFillColor(nvg, nvgRGBA(fc[1], fc[2], fc[3], math.floor(42 * self._pulse)))
        nvgFill(nvg)
    end

    nvgFontFace(nvg, face)
    nvgFontSize(nvg, 20)
    nvgTextAlign(nvg, ALIGN_L + ALIGN_M)
    nvgFillColor(nvg, nvgRGBA(priceCol[1], priceCol[2], priceCol[3], 255))
    local priceStr = string.format("¥%.2f", self._price or 1.25)
    nvgText(nvg, x + padX, y + 18, priceStr)

    -- 涨跌幅胶囊
    local pillX = x + padX + 76
    local pillW = 64
    local pillY = y + 8
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, pillX, pillY, pillW, 20, 5)
    nvgFillColor(nvg, isUp and nvgRGBA(COL_UP_SOFT[1], COL_UP_SOFT[2], COL_UP_SOFT[3], 56)
        or (isDn and nvgRGBA(COL_DN_SOFT[1], COL_DN_SOFT[2], COL_DN_SOFT[3], 56) or nvgRGBA(120, 136, 168, 46)))
    nvgFill(nvg)
    nvgFontSize(nvg, 11)
    nvgTextAlign(nvg, ALIGN_C + ALIGN_M)
    nvgFillColor(nvg, nvgRGBA(priceCol[1], priceCol[2], priceCol[3], 255))
    local sign = self._chgPct >= 0 and "+" or ""
    local arrow = isUp and "↑" or (isDn and "↓" or "")
    nvgText(nvg, pillX + pillW * 0.5, pillY + 10, string.format("%s%.1f%%%s", sign, self._chgPct, arrow))

    -- 右侧：实时灯 + 日内高低
    local dotAlpha = 155 + math.floor(100 * math.abs(math.sin((self._pulse or 0) * 3.14)))
    nvgBeginPath(nvg)
    nvgCircle(nvg, x + w - 50, y + 11, 3.2)
    nvgFillColor(nvg, nvgRGBA(COL_DN[1], COL_DN[2], COL_DN[3], dotAlpha))
    nvgFill(nvg)

    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, ALIGN_R + ALIGN_M)
    nvgFillColor(nvg, nvgRGBA(158, 226, 186, 235))
    nvgText(nvg, x + w - padX, y + 11, "实时")

    nvgFontSize(nvg, 9.5)
    nvgFillColor(nvg, nvgRGBA(168, 178, 202, 220))
    nvgText(nvg, x + w - padX, y + 26, string.format("高%.2f 低%.2f", self._high or self._price, self._low or self._price))

    -- 2. 快讯横幅条（当前币种高亮，异币种静音提醒）
    local nObj = self._news or {}
    local isThisCur = (nObj.curKey == self._curKey)
    local nCol = dirColor(nObj.dir)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + padX, newsY, w - padX * 2, newsH, 5)
    if isThisCur and nObj.dir ~= "flat" then
        nvgFillColor(nvg, nvgRGBA(nCol[1], nCol[2], nCol[3], 34))
    else
        nvgFillColor(nvg, nvgRGBA(32, 42, 66, 210))
    end
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + padX, newsY, 3, newsH, 1.5)
    nvgFillColor(nvg, nvgRGBA(nCol[1], nCol[2], nCol[3], isThisCur and 235 or 125))
    nvgFill(nvg)

    nvgFontSize(nvg, 10.5)
    nvgTextAlign(nvg, ALIGN_L + ALIGN_M)
    nvgFillColor(nvg, isThisCur and nvgRGBA(246, 245, 242, 245) or nvgRGBA(174, 184, 208, 225))
    local newsTxt = nObj.text or "盘口实时撮合中"
    if not isThisCur and nObj.curKey then
        local otherShort = Market.GetMeta(nObj.curKey).short
        newsTxt = otherShort .. " " .. newsTxt
    end
    nvgText(nvg, x + padX + 8, newsY + newsH * 0.5, UITheme.Utf8Trunc(newsTxt, 28))

    -- 3. K线视窗上下限与网格
    local candles = self._candles or {}
    local count = #candles
    if count >= 2 then
        local pMin, pMax = candles[1].l, candles[1].h
        local vMax = candles[1].v or 10
        for i = 2, count do
            local c = candles[i]
            if c.l < pMin then pMin = c.l end
            if c.h > pMax then pMax = c.h end
            if (c.v or 0) > vMax then vMax = c.v or 10 end
        end
        if self._bal > 0.05 and self._avgCost > 0 then
            if self._avgCost < pMin then pMin = self._avgCost end
            if self._avgCost > pMax then pMax = self._avgCost end
        end
        local span = math.max(0.18, pMax - pMin)
        local padP = span * 0.12
        local yMin = math.max(0.10, pMin - padP)
        local yMax = pMax + padP
        local ySpan = math.max(0.18, yMax - yMin)

        local function priceToY(p)
            return chartTop + (1 - (p - yMin) / ySpan) * ch
        end

        -- 横向3档网格线 + 右侧刻度
        nvgFontSize(nvg, 9)
        nvgTextAlign(nvg, ALIGN_R + ALIGN_M)
        for g = 0, 2 do
            local frac = g * 0.5
            local gy = chartTop + frac * ch
            local gp = yMax - frac * ySpan
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, chartL, gy)
            nvgLineTo(nvg, chartR, gy)
            nvgStrokeWidth(nvg, 0.8)
            nvgStrokeColor(nvg, nvgRGBA(72, 92, 134, 72))
            nvgStroke(nvg)

            nvgFillColor(nvg, nvgRGBA(144, 156, 184, 195))
            nvgText(nvg, x + w - 6, gy, string.format("%.2f", gp))
        end

        -- 持仓成本虚线
        if self._bal > 0.05 and self._avgCost > 0 then
            local ay = priceToY(self._avgCost)
            drawDashedH(nvg, chartL, chartR, ay, COL_GOLD, 210)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, chartL + 2, ay - 13, 68, 12, 3)
            nvgFillColor(nvg, nvgRGBA(36, 28, 12, 215))
            nvgFill(nvg)
            nvgFontSize(nvg, 8.5)
            nvgTextAlign(nvg, ALIGN_L + ALIGN_M)
            nvgFillColor(nvg, nvgRGBA(COL_GOLD[1], COL_GOLD[2], COL_GOLD[3], 245))
            nvgText(nvg, chartL + 5, ay - 7, string.format("成本 ¥%.2f", self._avgCost))
        end

        -- 逐根绘制 K 线蜡烛 & 底部成交量柱
        local slotW = cw / count
        local bodyW = math.max(3.5, math.min(8.5, slotW * 0.62))
        local volH = math.max(10, volBot - volTop)

        for i = 1, count do
            local c = candles[i]
            local cx = chartL + (i - 0.5) * slotW
            local bull = (c.c >= c.o)
            local col = bull and COL_UP or COL_DN
            local yh = priceToY(c.h)
            local yl = priceToY(c.l)
            local yo = priceToY(c.o)
            local yc = priceToY(c.c)

            -- 影线
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, cx, yh)
            nvgLineTo(nvg, cx, yl)
            nvgStrokeWidth(nvg, 1.2)
            nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], 230))
            nvgStroke(nvg)

            -- 实体柱
            local topY = math.min(yo, yc)
            local bh = math.max(2.0, math.abs(yc - yo))
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, cx - bodyW * 0.5, topY, bodyW, bh, 1.0)
            nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], (i == count) and 255 or 225))
            nvgFill(nvg)

            -- 成交量柱
            local vh = math.max(2.0, ((c.v or 10) / math.max(1, vMax)) * volH)
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, cx - bodyW * 0.45, volBot - vh, bodyW * 0.9, vh, 1.0)
            nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 130))
            nvgFill(nvg)
        end

        -- MA5 均线
        if count >= 3 then
            nvgBeginPath(nvg)
            for i = 1, count do
                local sum, cnt = 0, 0
                for j = math.max(1, i - 4), i do
                    sum = sum + candles[j].c
                    cnt = cnt + 1
                end
                local ma = sum / math.max(1, cnt)
                local mx = chartL + (i - 0.5) * slotW
                local my = priceToY(ma)
                if i == 1 then nvgMoveTo(nvg, mx, my) else nvgLineTo(nvg, mx, my) end
            end
            nvgStrokeWidth(nvg, 1.35)
            nvgStrokeColor(nvg, nvgRGBA(COL_MA[1], COL_MA[2], COL_MA[3], 205))
            nvgStroke(nvg)
        end

        -- 现价水平虚线 + 右侧高亮现价标签
        local curY = priceToY(self._price)
        drawDashedH(nvg, chartL, chartR, curY, priceCol, 155)
        local tagY = math.max(chartTop + 7, math.min(chartBot - 7, curY))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, chartR + 2, tagY - 8, 36, 16, 3)
        nvgFillColor(nvg, nvgRGBA(priceCol[1], priceCol[2], priceCol[3], 240))
        nvgFill(nvg)
        nvgFontSize(nvg, 9.5)
        nvgTextAlign(nvg, ALIGN_C + ALIGN_M)
        nvgFillColor(nvg, nvgRGBA(12, 16, 26, 255))
        nvgText(nvg, chartR + 20, tagY, string.format("%.2f", self._price))
    end

    -- 4. 成交回执浮动提示印章（止盈 / 止损 / 建仓）
    if self._stamp and self._stampT > 0 then
        local a = math.min(1.0, self._stampT * 1.4)
        local tc = (self._stamp.tone == "up") and COL_UP
            or ((self._stamp.tone == "dn") and COL_DN or COL_GOLD)
        local sw, sh = 166, 24
        local sx, sy = x + (w - sw) * 0.5, chartTop + 6
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, sy, sw, sh, 6)
        nvgFillColor(nvg, nvgRGBA(14, 20, 34, math.floor(236 * a)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, sy, sw, sh, 6)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(tc[1], tc[2], tc[3], math.floor(235 * a)))
        nvgStroke(nvg)
        nvgFontSize(nvg, 11)
        nvgTextAlign(nvg, ALIGN_C + ALIGN_M)
        nvgFillColor(nvg, nvgRGBA(tc[1], tc[2], tc[3], math.floor(255 * a)))
        nvgText(nvg, sx + sw * 0.5, sy + sh * 0.5, self._stamp.text)
    end

    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- 2) 紧凑四列持仓与浮盈状态栏（避免框中框）
-- ---------------------------------------------------------------------------
local LivePositionBar = UI.Widget:Extend("LivePositionBarV1")

function LivePositionBar:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._cols = {
        { k = "持仓", v = "0.0万", c = COL_FLAT },
        { k = "均价", v = "--",    c = COL_FLAT },
        { k = "浮盈", v = "--",    c = COL_FLAT },
        { k = "现金", v = "¥0",    c = COL_GOLD },
    }
end

function LivePositionBar:SetCols(cols)
    self._cols = cols or self._cols
end

function LivePositionBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 16 or l.h <= 16 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local face = UITheme.fontFace or "sans"

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, 8)
    nvgFillColor(nvg, nvgRGBA(22, 29, 46, 240))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, 8)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(106, 134, 184, 88))
    nvgStroke(nvg)

    local cols = self._cols
    local n = math.max(1, #cols)
    local cw = w / n
    nvgFontFace(nvg, face)
    for i = 1, n do
        local col = cols[i]
        local cx = x + (i - 0.5) * cw
        if i > 1 then
            local sx = x + (i - 1) * cw
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, sx, y + 9)
            nvgLineTo(nvg, sx, y + h - 9)
            nvgStrokeWidth(nvg, 0.8)
            nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 34))
            nvgStroke(nvg)
        end
        nvgFontSize(nvg, 9.5)
        nvgTextAlign(nvg, ALIGN_C + ALIGN_T)
        nvgFillColor(nvg, nvgRGBA(158, 170, 198, 230))
        nvgText(nvg, cx, y + 6, col.k or "")

        local vc = col.c or COL_FLAT
        nvgFontSize(nvg, 11.5)
        nvgTextAlign(nvg, ALIGN_C + ALIGN_B)
        nvgFillColor(nvg, nvgRGBA(vc[1], vc[2], vc[3], 255))
        nvgText(nvg, cx, y + h - 6, col.v or "--")
    end
    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- 3) 主控面板构建
-- ---------------------------------------------------------------------------
function MarketDeskApp.Build(getStateFn, callbacks)
    callbacks = callbacks or {}
    local curKey = "gold"
    local panelMode = "spot" -- "spot" | "offline"
    local refs = { tabs = {} }

    local tabMeta = {
        { key = "gold",    label = "无色" },
        { key = "raid",    label = "摸金" },
        { key = "private", label = "元宝" },
    }
    local tabBtns = {}
    local refresh

    for idx, tm in ipairs(tabMeta) do
        local tb = UITheme.Button {
            text = tm.label, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0,
            height = 30, fontSize = 11, paddingHorizontal = 3,
            onClick = function()
                Audio.Play("wb_click")
                curKey = tm.key
                refresh()
            end,
        }
        refs.tabs[idx] = { key = tm.key, label = tm.label, btn = tb }
        tabBtns[idx] = tb
    end

    refs.chart = LiveStockChartWidget { width = "100%", height = 228, flexShrink = 0 }
    refs.posBar = LivePositionBar { width = "100%", height = 44, flexShrink = 0 }

    refs.btnModeSpot = UITheme.Button {
        text = "实时盯盘", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, variant = "gold", paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            panelMode = "spot"
            refresh()
        end,
    }
    refs.btnModeOffline = UITheme.Button {
        text = "线下出金", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, variant = "slate", paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            panelMode = "offline"
            refresh()
        end,
    }
    refs.btnSpeed = UITheme.Button {
        text = "1x速", width = 62, flexShrink = 0, height = 28, fontSize = 11, variant = "cyan", paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            local s = getStateFn and getStateFn()
            if not s then return end
            local st = Market.GetLiveStats(s)
            Market.SetLiveSpeed(s, (st.speedMul == 2) and 1 or 2)
            refresh()
        end,
    }

    local function afterTrade(ok, res, isBuy)
        if ok and res then
            if isBuy then
                refs.chart:ShowTradeStamp(string.format("买入+%.1f万 @%.2f", res.wan or 0, res.price or 0), "gold")
            elseif res.hadAvg then
                local sign = res.pnl >= 0 and "+" or "-"
                local prefix = res.pnl >= 0 and "止盈 " or "止损 "
                refs.chart:ShowTradeStamp(
                    string.format("%s%s¥%.1f (%s%.1f%%)", prefix, sign, math.abs(res.pnl), sign, math.abs(res.pnlPct)),
                    res.pnl >= 0 and "up" or "dn"
                )
            else
                refs.chart:ShowTradeStamp(string.format("出金 +¥%.1f", res.net or 0), "gold")
            end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end
    end

    local function calcBuyUnit(s, price)
        local feeRate = Market.GetSpotFeeRate(s)
        return math.max(0.1, price * (1 + feeRate * 0.5))
    end

    refs.btnBuyFixed = UITheme.Button {
        text = "买5万", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5, variant = "danger", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local u = calcBuyUnit(s, Market.GetPrice(s, curKey))
            local wan = ((s.cash or 0) >= math.ceil(5 * u * 10) / 10) and 5 or 1
            local ok, res = Market.SpotBuy(s, curKey, wan)
            afterTrade(ok, res, true)
        end,
    }
    refs.btnBuyHalf = UITheme.Button {
        text = "半仓买", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5, variant = "danger", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local u = calcBuyUnit(s, Market.GetPrice(s, curKey))
            local maxWan = math.floor(((s.cash or 0) / u) * 10) / 10
            local wan = math.max(0.5, math.floor((maxWan * 0.5) * 10) / 10)
            local ok, res = Market.SpotBuy(s, curKey, wan)
            afterTrade(ok, res, true)
        end,
    }
    refs.btnBuyFull = UITheme.Button {
        text = "满仓买", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5, variant = "gold", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local u = calcBuyUnit(s, Market.GetPrice(s, curKey))
            local wan = math.floor(((s.cash or 0) / u) * 10) / 10
            if wan < 0.5 then wan = 0.5 end
            local ok, res = Market.SpotBuy(s, curKey, wan)
            afterTrade(ok, res, true)
        end,
    }

    refs.btnSellFixed = UITheme.Button {
        text = "卖5万", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5, variant = "green", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local bal = Market.GetWallet(s, curKey)
            local wan = (bal >= 5) and 5 or ((bal >= 1) and 1 or bal)
            local ok, res = Market.SpotSell(s, curKey, wan)
            afterTrade(ok, res, false)
        end,
    }
    refs.btnSellHalf = UITheme.Button {
        text = "卖半仓", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5, variant = "green", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local bal = Market.GetWallet(s, curKey)
            local wan = math.max(0.5, math.floor((bal * 0.5) * 10) / 10)
            local ok, res = Market.SpotSell(s, curKey, wan)
            afterTrade(ok, res, false)
        end,
    }
    refs.btnSellAll = UITheme.Button {
        text = "一键清", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5, variant = "cyan", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local bal = Market.GetWallet(s, curKey)
            local ok, res = Market.SpotSell(s, curKey, bal)
            afterTrade(ok, res, false)
        end,
    }

    refs.spotFooter = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    refs.spotBox = UI.Column {
        width = "100%", gap = 6, flexShrink = 0,
        children = {
            UI.Row { width = "100%", height = 34, gap = 6, children = { refs.btnBuyFixed, refs.btnBuyHalf, refs.btnBuyFull } },
            UI.Row { width = "100%", height = 34, gap = 6, children = { refs.btnSellFixed, refs.btnSellHalf, refs.btnSellAll } },
            refs.spotFooter,
        },
    }

    -- 线下/平台原有出金通道（保留零破坏）
    refs.btnPlat = UITheme.Button {
        text = "易金阁挂单", width = "100%", height = 32, fontSize = 11.5, variant = "cyan",
        onClick = function()
            if GameEngine.SellGold("plat", curKey) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    refs.btnAfter = UITheme.Button {
        text = "阿彪先货", flexGrow = 1, flexBasis = 0, height = 32, fontSize = 11.5, variant = "gold", paddingHorizontal = 3,
        onClick = function()
            if GameEngine.SellGold("offline_after", curKey) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    refs.btnFirst = UITheme.Button {
        text = "阿彪先款", flexGrow = 1, flexBasis = 0, height = 32, fontSize = 11.5, variant = "magenta", paddingHorizontal = 3,
        onClick = function()
            if GameEngine.SellGold("offline_first", curKey) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    refs.btnAll = UITheme.Button {
        text = "全卖清仓", width = "100%", height = 32, fontSize = 11.5, variant = "green",
        onClick = function()
            if GameEngine.SellGold("offline_after", "all") then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    refs.offlineFooter = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    refs.offlineBox = UI.Column {
        width = "100%", gap = 6, flexShrink = 0,
        children = {
            refs.btnPlat,
            UI.Row { width = "100%", height = 32, gap = 6, children = { refs.btnAfter, refs.btnFirst } },
            refs.btnAll,
            refs.offlineFooter,
        },
    }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            UI.Row { width = "100%", height = 30, gap = 5, flexShrink = 0, children = tabBtns },
            refs.chart,
            refs.posBar,
            UI.Row { width = "100%", height = 28, gap = 5, flexShrink = 0, children = { refs.btnModeSpot, refs.btnModeOffline, refs.btnSpeed } },
            refs.spotBox,
            refs.offlineBox,
        },
    }
    setVis(refs.offlineBox, false)

    refresh = function()
        local s = getStateFn and getStateFn()
        if not s then return end
        Market.SyncGold(s)

        local meta = Market.GetMeta(curKey)
        local price = Market.GetPrice(s, curKey)
        local sr = Market.GetLiveSeries(s, curKey)
        local chgPct = Market.GetLiveChangePct(s, curKey)
        local news = Market.GetLiveNews(s)
        local stats = Market.GetLiveStats(s)
        local bal = Market.GetWallet(s, curKey)
        local avg = Market.GetAvgCost(s, curKey)
        local feeRate = stats.feeRate or 0.015

        for _, t in ipairs(refs.tabs) do
            local isSel = (t.key == curKey)
            local tp = Market.GetPrice(s, t.key)
            local tc = Market.GetLiveChangePct(s, t.key)
            local arrow = (tc > 0.05) and "↑" or ((tc < -0.05) and "↓" or "")
            local shortTag = (t.key == "gold" and "无色") or ((t.key == "raid" and "摸金") or "元宝")
            t.btn:SetLabel(string.format("%s%.2f%s", shortTag, tp, arrow))
            t.btn:SetVariant(isSel and "gold" or "slate")
        end

        refs.chart:SetData({
            curKey = curKey,
            curName = meta.name,
            price = price,
            chgPct = chgPct,
            high = (sr and sr.high) or price,
            low = (sr and sr.low) or price,
            avgCost = avg,
            bal = bal,
            candles = (sr and sr.candles) or {},
            news = news,
        })

        -- 持仓与浮动盈亏（扣除实时卖出点差）
        local posStr = string.format("%.1f万", bal)
        local avgStr = (avg > 0 and bal >= 0.05) and string.format("¥%.2f", avg) or "--"
        local pnlStr, pnlCol = "--", COL_FLAT
        if bal >= 0.05 and avg > 0 then
            local netPrice = price * (1 - feeRate)
            local floatPnl = (netPrice - avg) * bal
            if floatPnl >= 0.05 then
                pnlStr = string.format("+¥%.1f", floatPnl)
                pnlCol = COL_UP
            elseif floatPnl <= -0.05 then
                pnlStr = string.format("-¥%.1f", math.abs(floatPnl))
                pnlCol = COL_DN
            else
                pnlStr = "¥0.0"
            end
        elseif bal >= 0.05 then
            pnlStr = string.format("估¥%.0f", bal * price)
            pnlCol = COL_GOLD
        end

        refs.posBar:SetCols({
            { k = "持仓", v = posStr, c = (bal >= 0.05) and COL_GOLD or COL_FLAT },
            { k = "均价", v = avgStr, c = COL_FLAT },
            { k = "浮盈", v = pnlStr, c = pnlCol },
            { k = "现金", v = UITheme.FormatCash(s.cash or 0), c = COL_GOLD },
        })

        local isSpot = (panelMode == "spot")
        setVis(refs.spotBox, isSpot)
        setVis(refs.offlineBox, not isSpot)
        refs.btnModeSpot:SetVariant(isSpot and "gold" or "slate")
        refs.btnModeOffline:SetVariant((not isSpot) and "gold" or "slate")
        refs.btnSpeed:SetLabel((stats.speedMul == 2) and "2x速" or "1x速")
        refs.btnSpeed:SetVariant((stats.speedMul == 2) and "gold" or "cyan")

        if isSpot then
            local u = calcBuyUnit(s, price)
            local cash = s.cash or 0
            local cost5 = math.ceil(5 * u * 10) / 10
            local cost1 = math.ceil(1 * u * 10) / 10
            local minCost = math.max(0.5, math.ceil(0.5 * u * 10) / 10)
            local canBuy5 = cash + 1e-6 >= cost5
            local canBuy1 = cash + 1e-6 >= cost1
            local canBuyMin = cash + 1e-6 >= minCost

            refs.btnBuyFixed:SetLabel(canBuy5 and "买5万" or "买1万")
            refs.btnBuyFixed:SetBtnDisabled(not (canBuy5 or canBuy1))
            refs.btnBuyHalf:SetBtnDisabled(not canBuyMin)
            refs.btnBuyFull:SetBtnDisabled(not canBuyMin)

            local canSell = bal >= 0.5
            refs.btnSellFixed:SetLabel((bal >= 5) and "卖5万" or ((bal >= 1) and "卖1万" or "卖半万"))
            refs.btnSellFixed:SetBtnDisabled(not canSell)
            refs.btnSellHalf:SetBtnDisabled(not canSell)
            refs.btnSellAll:SetBtnDisabled(not canSell)

            local feePct = string.format("%.1f%%", feeRate * 100)
            if (stats.tradesDay or 0) > 0 then
                local pSign = (stats.pnlDay or 0) >= 0 and "+" or "-"
                refs.spotFooter:SetText(string.format("今日 %s¥%.1f (%d笔) · 手续费%s",
                    pSign, math.abs(stats.pnlDay or 0), stats.tradesDay or 0, feePct))
            else
                refs.spotFooter:SetText(string.format("买5万约¥%.0f · 手续费%s · 低吸高抛", cost5, feePct))
            end
        else
            local val = bal * price
            local totalAllVal, totalAllWan = Market.CalcValue(s, "all")
            local rate, scam, firstOk = Market.AbiaoStats(s)
            local emptyCur = bal < 0.5
            local emptyAll = totalAllWan < 0.5
            local platVal = val * (Skills and Skills.PlatNetRate and Skills.PlatNetRate(s) or 0.92)
            refs.btnPlat:SetLabel(string.format("易金阁 ¥%.0f", platVal))
            refs.btnAfter:SetLabel(string.format("先货 ¥%.0f", val * rate))
            refs.btnFirst:SetLabel(firstOk and string.format("先款 ¥%.0f", val * 1.05) or "先款需30")
            refs.btnPlat:SetBtnDisabled(emptyCur or (s.p1 and (s.p1.phoneLostDays or 0) > 0))
            refs.btnAfter:SetBtnDisabled(emptyCur)
            refs.btnFirst:SetBtnDisabled(emptyCur or not firstOk)
            refs.btnAll:SetLabel(emptyAll and "暂无可卖" or string.format("全卖 ¥%.0f", totalAllVal * rate))
            refs.btnAll:SetBtnDisabled(emptyAll)
            refs.offlineFooter:SetText(string.format("阿彪信誉%d · 先货+%.0f%% 风险%.1f%%",
                math.floor((s.npcs and s.npcs.abiao and s.npcs.abiao.trust) or 10),
                (rate - 1) * 100, scam * 100))
        end
    end

    local function setCurrency(focusKey)
        local s = getStateFn and getStateFn()
        if focusKey and Games.CURRENCY_META[focusKey] then
            curKey = focusKey
        elseif s then
            local maxKey, maxBal = nil, 0.49
            for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
                local b = Market.GetWallet(s, k)
                if b > maxBal then maxKey, maxBal = k, b end
            end
            curKey = maxKey or Market.GetBestCurrency(s) or "gold"
        end
        refresh()
    end

    local function setMode(mode)
        panelMode = (mode == "offline") and "offline" or "spot"
        refresh()
    end

    local function tickLive(dt, ticked)
        if ticked then
            local s = getStateFn and getStateFn()
            local sr = s and Market.GetLiveSeries(s, curKey)
            local lastC = sr and sr.candles and sr.candles[#sr.candles]
            local dir = lastC and ((lastC.c >= lastC.o) and 1 or -1) or 0
            refs.chart:TriggerTickFlash(dir)
        end
        refs.chart:StepAnim(dt or 0)
    end

    return {
        view = view,
        refresh = refresh,
        setCurrency = setCurrency,
        setMode = setMode,
        tickLive = tickLive,
    }
end

return MarketDeskApp
