-- ============================================================================
-- PhoneApps: 智能手机主屏 + 内置 App（行情出金 / 收支账本）
--   * 与 PhoneModal（企鹅QQ + 打手小弟）、BrowserModal（闲鱼 + 贴吧）统一集成在同一手机机身内切换
--   * 全部静态文本使用 UI.Label，0 静态 nvgText，固定高度防 360x667 裁剪
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local Clock = require("core/Clock")
local Games = require("config/Games")
local Market = require("phase1/Market")
local Work = require("phase1/Work")
local Browser = require("phase1/Browser")
local Crew = require("phase1/Crew")
local PrivateBoss = require("phase1/PrivateBoss")
local QQBus = require("phase1/QQBus")
local OrderGroup = require("phase1/OrderGroup")
local IdSniper = require("phase1/IdSniper")
local AuctionFlip = require("phase1/AuctionFlip")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local PhoneApps = {}

-- ---------------------------------------------------------------------------
-- 1. 写实智能手机主屏桌面（概念参考图 1:1 复刻：大时钟 + 毛玻璃实况组件 + 圆角App + Dock）
-- ---------------------------------------------------------------------------
local PhoneClockWidget = UI.Widget:Extend("PhoneClockWidgetV1")
function PhoneClockWidget:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._timeStr = "18:00"
end
function PhoneClockWidget:SetTimeText(txt)
    local s = tostring(txt or "18:00")
    if self._timeStr ~= s then self._timeStr = s end
end
function PhoneClockWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 10 or l.h <= 10 then return end
    local cx = l.x + l.w * 0.5
    local cy = l.y + l.h * 0.5 + 1
    nvgSave(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 38)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(0, 0, 0, 118))
    nvgText(nvg, cx, cy + 2, self._timeStr)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 244))
    nvgText(nvg, cx, cy, self._timeStr)
    nvgRestore(nvg)
end

local PhoneGlassCard = UI.Widget:Extend("PhoneGlassCardV1")
function PhoneGlassCard:Init(props)
    props = props or {}
    local mode = props.mode or "widget"
    local radius = props.radius or (mode == "dock" and 22 or 16)
    props.mode = nil
    props.radius = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._mode = mode
    self._r = radius
end
function PhoneGlassCard:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 6 or l.h <= 6 then return end
    local x, y, w, h, r = l.x, l.y, l.w, l.h, self._r
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y + 2, w, h, r)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, r, 10,
        nvgRGBA(4, 8, 16, 110), nvgRGBA(4, 8, 16, 0)))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    if self._mode == "dock" then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(48, 56, 74, 152), nvgRGBA(26, 32, 46, 168)))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(34, 42, 60, 146), nvgRGBA(18, 24, 38, 164)))
    end
    nvgFill(nvg)

    -- 顶部柔和白色毛玻璃高光线
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, y + 0.8)
    nvgLineTo(nvg, x + w - r, y + 0.8)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, self._mode == "dock" and 92 or 76))
    nvgStroke(nvg)

    if self._mode == "widget" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + 12, y + h * 0.5)
        nvgLineTo(nvg, x + w - 12, y + h * 0.5)
        nvgStrokeWidth(nvg, 0.8)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 34))
        nvgStroke(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, self._mode == "dock" and 68 or 50))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

local function fmtPhoneCash(v)
    local n = math.floor((v or 0) + 0.5)
    local neg = n < 0
    if neg then n = -n end
    if n >= 100000 then
        return string.format("%s¥%.1f万", neg and "-" or "", n / 10000)
    end
    return string.format("%s¥%d", neg and "-" or "", n)
end

local PhoneAppIconWidget = UI.Widget:Extend("PhoneAppIconWidgetV1")
function PhoneAppIconWidget:Init(props)
    props = props or {}
    local src = props.src or ""
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
end
function PhoneAppIconWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 6 or l.h <= 6 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = math.min(w, h) * 0.22
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 1, y + 3, w - 2, h - 2, r)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, x + 1, y + 2, w - 2, h - 2, r, 6,
        nvgRGBA(0, 0, 0, 118), nvgRGBA(0, 0, 0, 0)))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, self._src, x, y, w, h, 1.0, "contain")
    nvgRestore(nvg)
end

local PhonePageDotsWidget = UI.Widget:Extend("PhonePageDotsWidgetV1")
function PhonePageDotsWidget:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function PhonePageDotsWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 4 then return end
    local cx, cy = l.x + l.w * 0.5, l.y + l.h * 0.5
    nvgSave(nvg)
    for i = 1, 3 do
        local dx = cx + (i - 2) * 10
        nvgBeginPath(nvg)
        nvgCircle(nvg, dx, cy, i == 1 and 2.6 or 2.2)
        nvgFillColor(nvg, i == 1 and nvgRGBA(255, 255, 255, 240) or nvgRGBA(255, 255, 255, 105))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

function PhoneApps.BuildHome(getStateFn, callbacks)
    callbacks = callbacks or {}
    local r = { appCards = {} }

    r.bigClock = PhoneClockWidget { width = "100%", height = 38, flexShrink = 0 }
    r.dayTimeLbl = UI.Label {
        text = "第1天 · 极速网吧专网",
        fontSize = 11, fontWeight = "bold", color = { 246, 250, 255, 240 },
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    local clockHeader = UI.Column {
        width = "100%", height = 54, gap = 1, alignItems = "center", justifyContent = "center",
        flexShrink = 0, pointerEvents = "none",
        children = { r.bigClock, r.dayTimeLbl },
    }

    -- 顶部大字号双行核心看板（精简去精力：上行 现金/网费卡/金仓，下行 订单/打手/待结或挂机）
    local function makeKpiItem(tag, tagColor, valText, valColor, grow)
        local tagLbl = UI.Label {
            text = tag, fontSize = 11.5, fontWeight = "bold", color = tagColor,
            flexShrink = 0, whiteSpace = "nowrap",
        }
        local valLbl = UI.Label {
            text = valText, fontSize = 17, fontWeight = "bold", color = valColor,
            flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
        local row = UI.Row {
            flexGrow = grow or 1, flexBasis = 0, minWidth = 0, height = "100%",
            gap = 4, alignItems = "center", justifyContent = "center",
            children = { tagLbl, valLbl },
        }
        return row, tagLbl, valLbl
    end

    local cashRow, _, cashValLbl = makeKpiItem("现金", { 246, 224, 168, 215 }, "¥68", { 255, 228, 118, 255 }, 1.25)
    local cardRow, _, cardValLbl = makeKpiItem("卡",   { 156, 226, 255, 215 }, "¥0",  { 122, 236, 255, 255 }, 0.85)
    local goldRow, _, goldValLbl = makeKpiItem("仓",   { 218, 230, 248, 215 }, "0.0万", { 255, 255, 255, 255 }, 1.0)
    r.cashValLbl, r.cardValLbl, r.goldValLbl = cashValLbl, cardValLbl, goldValLbl

    local op1Row, op1TagLbl, op1ValLbl = makeKpiItem("订单", { 226, 238, 255, 215 }, "0/3", UITheme.C.white, 1)
    local op2Row, op2TagLbl, op2ValLbl = makeKpiItem("打手", { 166, 224, 255, 215 }, "0/6", { 146, 228, 255, 255 }, 1)
    local op3Row, op3TagLbl, op3ValLbl = makeKpiItem("待结", { 246, 224, 168, 215 }, "0",   UITheme.C.gold, 0.9)
    r.op1Row, r.op1TagLbl, r.op1ValLbl = op1Row, op1TagLbl, op1ValLbl
    r.op2Row, r.op2TagLbl, r.op2ValLbl = op2Row, op2TagLbl, op2ValLbl
    r.op3Row, r.op3TagLbl, r.op3ValLbl = op3Row, op3TagLbl, op3ValLbl
    op3Row:SetVisible(false)

    local liveWidget = UI.Panel {
        width = "100%", height = 74, paddingHorizontal = 12, paddingVertical = 5,
        flexDirection = "column", justifyContent = "space-between", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            PhoneGlassCard { mode = "widget", radius = 16 },
            UI.Row {
                width = "100%", height = 28, gap = 6, alignItems = "center",
                children = { cashRow, cardRow, goldRow },
            },
            UI.Row {
                width = "100%", height = 28, gap = 6, alignItems = "center",
                children = { op1Row, op2Row, op3Row },
            },
        },
    }

    local function makeAppTile(sp)
        local dot = sp.hasDot and UITheme.RedDot { right = 0, top = -2, size = 11 } or nil
        if dot then dot:SetVisible(false) end
        local iconSize = sp.iconSize or 56
        local iconBox = UI.Panel {
            width = iconSize, height = iconSize, borderWidth = 0, backgroundColor = UITheme.C.transparent,
            overflow = "visible", flexShrink = 0, pointerEvents = "none",
            children = {
                PhoneAppIconWidget { src = sp.icon, width = iconSize, height = iconSize },
                dot,
            },
        }
        local titleL = UI.Label {
            text = sp.title, fontSize = sp.fontSize or 11.8, fontWeight = "bold", color = { 248, 252, 255, 248 },
            width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
        }
        local tile
        tile = UI.Panel {
            flexGrow = sp.fixedWidth and 0 or 1,
            flexBasis = sp.fixedWidth and "auto" or 0,
            width = sp.fixedWidth,
            minWidth = 0,
            height = sp.tileHeight or 66,
            gap = 3,
            flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
            transition = "scale 0.1s easeOut",
            children = { iconBox, titleL },
            onPointerDown = function(_, w) w:SetStyle({ scale = 0.92 }) end,
            onPointerUp = function(_, w) w:SetStyle({ scale = 1.0 }) end,
            onPointerLeave = function(_, w) w:SetStyle({ scale = 1.0 }) end,
            onClick = function()
                Audio.Play("wb_click")
                if callbacks.onOpenApp then callbacks.onOpenApp(sp.id) end
            end,
        }
        r.appCards[sp.id] = { tile = tile, titleL = titleL, dot = dot }
        return tile
    end

    -- 上排桌面应用（4枚大图标对称排满手机宽度：闲鱼淘货 / 贴吧招单 / 抢注靓号 / 拍卖倒爷）
    local upperRow = UI.Row {
        width = "100%", height = 84, gap = 6, paddingHorizontal = 6, justifyContent = "space-between", alignItems = "center",
        flexShrink = 0, overflow = "visible",
        children = {
            makeAppTile({ id = "xianyu",  title = "闲鱼淘货", icon = "Textures/ui_hd/phone_apps/app_xianyu.png",  hasDot = true, iconSize = 58, tileHeight = 82, fontSize = 11.8 }),
            makeAppTile({ id = "tieba",   title = "贴吧招单", icon = "Textures/ui_hd/phone_apps/app_tieba.png",   hasDot = true, iconSize = 58, tileHeight = 82, fontSize = 11.8 }),
            makeAppTile({ id = "sniper",  title = "抢注靓号", icon = "Textures/ui_hd/phone_apps/app_sniper.png",  hasDot = true, iconSize = 58, tileHeight = 82, fontSize = 11.8 }),
            makeAppTile({ id = "auction", title = "拍卖倒爷", icon = "Textures/ui_hd/phone_apps/app_auction.png", hasDot = true, iconSize = 58, tileHeight = 82, fontSize = 11.8 }),
        },
    }

    -- 底部毛玻璃 Dock 栏（4大核心 App 对齐上排撑满边框：企鹅QQ / 订单中心 / 行情出金 / 收支账本）
    local dockBar = UI.Panel {
        width = "100%", height = 94, paddingHorizontal = 6, paddingVertical = 6,
        flexDirection = "row", alignItems = "center", justifyContent = "space-between", gap = 6,
        flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = {
            PhoneGlassCard { mode = "dock", radius = 22 },
            makeAppTile({ id = "qq",     title = "企鹅QQ",   icon = "Textures/ui_hd/phone_apps/app_qq.png",     hasDot = true,  iconSize = 58, tileHeight = 82, fontSize = 11.8 }),
            makeAppTile({ id = "orders", title = "订单中心", icon = "Textures/ui_hd/phone_apps/app_orders.png", hasDot = true,  iconSize = 58, tileHeight = 82, fontSize = 11.8 }),
            makeAppTile({ id = "market", title = "行情出金", icon = "Textures/ui_hd/phone_apps/app_market.png", hasDot = false, iconSize = 58, tileHeight = 82, fontSize = 11.8 }),
            makeAppTile({ id = "ledger", title = "收支账本", icon = "Textures/ui_hd/phone_apps/app_ledger.png", hasDot = false, iconSize = 58, tileHeight = 82, fontSize = 11.8 }),
        },
    }

    -- 底部点击白色横条区可顺手收起手机
    local homeBarCloseZone = UI.Panel {
        width = "100%", height = 10, flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onClose then callbacks.onClose() end
        end,
    }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 4,
        children = {
            clockHeader,
            liveWidget,
            UI.Panel {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 40,
                borderWidth = 0, backgroundColor = UITheme.C.transparent, pointerEvents = "none",
            },
            upperRow,
            PhonePageDotsWidget { width = "100%", height = 8, flexShrink = 0 },
            dockBar,
            homeBarCloseZone,
        },
    }

    local function refresh()
        local s = getStateFn and getStateFn()
        if not s or not s.p1 then return end
        local p1 = s.p1
        Market.SyncGold(s)
        local dayNum = math.max(1, math.floor(s.day or 1))
        r.bigClock:SetTimeText(Clock.FormatTime(s.minute or 0))
        r.dayTimeLbl:SetText(string.format("第%d天 · 极速网吧专网", dayNum))

        r.cashValLbl:SetText(fmtPhoneCash(s.cash))
        local cardBal = math.floor((p1.cardBalance or 0) + 0.5)
        r.cardValLbl:SetText(string.format("¥%d", cardBal))
        r.cardValLbl:SetFontColor(cardBal < 4 and UITheme.C.red or { 122, 236, 255, 255 })
        r.goldValLbl:SetText(string.format("%.1f万", p1.gold or 0))

        -- 1. QQ 红点（仅真实未读消息 / 待处理好友申请，绝不因可选抢单常亮）
        local hasQq = false
        if OrderGroup and OrderGroup.HasUnread and OrderGroup.HasUnread(s) then hasQq = true end
        if not hasQq and QQBus and QQBus.HasAnyUnread and QQBus.HasAnyUnread(s) then hasQq = true end
        if not hasQq and PrivateBoss and PrivateBoss.HasAlert and PrivateBoss.HasAlert(s) then hasQq = true end
        if not hasQq then
            for _, st in pairs(s.npcs or {}) do
                if (st.added and st.unread) or ((not st.added) and st.requestPending) then
                    hasQq = true
                    break
                end
            end
        end
        if r.appCards.qq and r.appCards.qq.dot then r.appCards.qq.dot:SetVisible(hasQq) end

        -- 2. 闲鱼 / 贴吧 / 抢注靓号均为自由可选玩法，绝不强挂逼人点的红点
        if r.appCards.xianyu and r.appCards.xianyu.dot then r.appCards.xianyu.dot:SetVisible(false) end
        if r.appCards.tieba and r.appCards.tieba.dot then r.appCards.tieba.dot:SetVisible(false) end
        if r.appCards.sniper and r.appCards.sniper.dot then r.appCards.sniper.dot:SetVisible(false) end

        -- 3. 拍卖倒爷（仅持仓遇版本更新可出货时亮一次，点开即消）& 订单中心（新单未看时亮一次，点开即消）
        if r.appCards.auction and r.appCards.auction.dot then
            r.appCards.auction.dot:SetVisible(AuctionFlip and AuctionFlip.HasAlert and AuctionFlip.HasAlert(s) or false)
        end
        if r.appCards.orders and r.appCards.orders.dot then
            r.appCards.orders.dot:SetVisible(Crew.HasOrderAlert(s))
        end

        -- 4. 实时后台状态与核心业务大字 KPI 汇总
        local cr = Crew.Ensure(s)
        local accCnt = cr and #(cr.acceptedOrders or {}) or 0
        local memCnt = cr and #(cr.members or {}) or 0
        local payCnt = cr and #(cr.pendingPayouts or {}) or 0
        local wins = p1.windows or {}
        if #wins > 0 then
            r.op1TagLbl:SetText("挂机")
            r.op1TagLbl:SetFontColor({ 160, 240, 185, 220 })
            r.op1ValLbl:SetText(string.format("%d窗", #wins))
            r.op1ValLbl:SetFontColor(UITheme.C.green)

            r.op2TagLbl:SetText("订单")
            r.op2TagLbl:SetFontColor({ 226, 238, 255, 215 })
            r.op2ValLbl:SetText(string.format("%d/3", accCnt))
            r.op2ValLbl:SetFontColor(accCnt > 0 and { 255, 224, 102, 255 } or UITheme.C.white)

            r.op3Row:SetVisible(true)
            if payCnt > 0 then
                r.op3TagLbl:SetText("待结")
                r.op3TagLbl:SetFontColor({ 246, 224, 168, 215 })
                r.op3ValLbl:SetText(tostring(payCnt))
                r.op3ValLbl:SetFontColor({ 255, 206, 86, 255 })
            else
                r.op3TagLbl:SetText("打手")
                r.op3TagLbl:SetFontColor({ 166, 224, 255, 215 })
                r.op3ValLbl:SetText(string.format("%d/6", memCnt))
                r.op3ValLbl:SetFontColor({ 146, 228, 255, 255 })
            end
        else
            r.op1TagLbl:SetText("订单")
            r.op1TagLbl:SetFontColor({ 226, 238, 255, 215 })
            r.op1ValLbl:SetText(string.format("%d/3", accCnt))
            r.op1ValLbl:SetFontColor(accCnt > 0 and { 255, 224, 102, 255 } or UITheme.C.white)

            r.op2TagLbl:SetText("打手")
            r.op2TagLbl:SetFontColor({ 166, 224, 255, 215 })
            r.op2ValLbl:SetText(string.format("%d/6", memCnt))
            r.op2ValLbl:SetFontColor({ 146, 228, 255, 255 })

            if payCnt > 0 then
                r.op3Row:SetVisible(true)
                r.op3TagLbl:SetText("待结")
                r.op3TagLbl:SetFontColor({ 246, 224, 168, 215 })
                r.op3ValLbl:SetText(tostring(payCnt))
                r.op3ValLbl:SetFontColor({ 255, 206, 86, 255 })
            else
                r.op3Row:SetVisible(false)
            end
        end
    end

    return { view = view, refresh = refresh }
end

-- ---------------------------------------------------------------------------
-- 2. 手机内置 App：游戏币汇价走势与炒汇出金
-- ---------------------------------------------------------------------------
local PhoneMarketChart = UI.Widget:Extend("PhoneMarketChartV1")
function PhoneMarketChart:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._history = { 1.18, 1.22, 1.15, 1.20, 1.28, 1.24, 1.25 }
    self._minP = 0.5
    self._maxP = 2.3
    self._fmt = "%.2f"
end
function PhoneMarketChart:SetHistory(h, minP, maxP, fmt)
    if type(h) == "table" and #h > 0 then self._history = h end
    self._minP = minP or 0.5
    self._maxP = maxP or 2.3
    self._fmt = fmt or "%.2f"
end
function PhoneMarketChart:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    UITheme.DrawNineSlice(nvg, "light_card", l.x, l.y, l.w, l.h, nil, 1)
    local h = self._history
    local n = #h
    if n < 2 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    local minP = self._minP or 0.5
    local maxP = math.max(minP + 0.1, self._maxP or 2.3)
    local padX, padY = 16, 15
    local cw, ch = l.w - padX * 2, l.h - padY * 2

    for row = 0, 2 do
        local gy = l.y + padY + row * (ch * 0.5)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, l.x + padX, gy)
        nvgLineTo(nvg, l.x + l.w - padX, gy)
        nvgStrokeColor(nvg, nvgRGBA(198, 214, 236, 160))
        nvgStrokeWidth(nvg, 1)
        nvgStroke(nvg)
    end

    nvgBeginPath(nvg)
    for i = 1, n do
        local x = l.x + padX + ((i - 1) / (n - 1)) * cw
        local y = l.y + padY + (1 - (h[i] - minP) / (maxP - minP)) * ch
        if i == 1 then nvgMoveTo(nvg, x, y) else nvgLineTo(nvg, x, y) end
    end
    nvgStrokeColor(nvg, nvgRGBA(26, 134, 236, 250))
    nvgStrokeWidth(nvg, 2.2)
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_BOTTOM or 32))
    for i = 1, n do
        local x = l.x + padX + ((i - 1) / (n - 1)) * cw
        local y = l.y + padY + (1 - (h[i] - minP) / (maxP - minP)) * ch
        nvgBeginPath(nvg)
        nvgCircle(nvg, x, y, i == n and 4.2 or 2.8)
        nvgFillColor(nvg, i == n and nvgRGBA(232, 152, 20, 255) or nvgRGBA(26, 134, 236, 255))
        nvgFill(nvg)
        if i == 1 or i == n or i == 4 then
            nvgFillColor(nvg, nvgRGBA(28, 42, 68, 235))
            nvgText(nvg, x, y - 4, string.format(self._fmt or "%.2f", h[i]))
        end
    end
    nvgRestore(nvg)
end

function PhoneApps.BuildMarketApp(getStateFn, callbacks)
    callbacks = callbacks or {}
    local curKey = "gold"
    local mktRefs = { tabs = {} }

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
            height = 28, fontSize = 10.5, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                curKey = tm.key
                refresh()
            end,
        }
        mktRefs.tabs[idx] = { key = tm.key, label = tm.label, btn = tb }
        tabBtns[idx] = tb
    end

    mktRefs.rateBanner = UI.Label { text = "", fontSize = 11, fontWeight = "bold", color = UITheme.PL.gold, width = "100%", height = 16, whiteSpace = "nowrap", overflow = "hidden" }
    mktRefs.chart = PhoneMarketChart { width = "100%", height = 94, flexShrink = 0 }
    mktRefs.info = UI.Label { text = "", fontSize = 11, color = UITheme.PL.text, lineHeight = 1.32, width = "100%", whiteSpace = "normal" }

    mktRefs.btnBuy5 = UITheme.Button {
        text = "抄底买5万", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "light_blue", lightSurface = true, paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if s and Market.BuyCurrency(s, curKey, 5) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnBuy10 = UITheme.Button {
        text = "抄底买10万", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "gold", lightSurface = true, paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if s and Market.BuyCurrency(s, curKey, 10) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnPlat = UITheme.Button {
        text = "易金阁挂单(安全)", width = "100%", height = 31, fontSize = 11.5, variant = "light_blue", lightSurface = true,
        onClick = function()
            if GameEngine.SellGold("plat", curKey) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnAfter = UITheme.Button {
        text = "阿彪·先货后款", flexGrow = 1, flexBasis = 0, height = 31, fontSize = 11, variant = "gold", lightSurface = true, paddingHorizontal = 2,
        onClick = function()
            if GameEngine.SellGold("offline_after", curKey) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnFirst = UITheme.Button {
        text = "阿彪·先款后货", flexGrow = 1, flexBasis = 0, height = 31, fontSize = 11, variant = "magenta", lightSurface = true, paddingHorizontal = 2,
        onClick = function()
            if GameEngine.SellGold("offline_first", curKey) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnAll = UITheme.Button {
        text = "一键阿彪全卖", width = "100%", height = 31, fontSize = 11.5, variant = "light_green", lightSurface = true,
        onClick = function()
            if GameEngine.SellGold("offline_after", "all") then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            UI.Row { width = "100%", height = 28, gap = 4, flexShrink = 0, children = tabBtns },
            mktRefs.rateBanner,
            mktRefs.chart,
            UI.Panel {
                width = "100%", padding = 9, flexShrink = 0, flexDirection = "column",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "light_card" },
                    mktRefs.info,
                },
            },
            UI.Row { width = "100%", height = 28, gap = 5, flexShrink = 0, children = { mktRefs.btnBuy5, mktRefs.btnBuy10 } },
            mktRefs.btnPlat,
            UI.Row { width = "100%", height = 31, gap = 5, flexShrink = 0, children = { mktRefs.btnAfter, mktRefs.btnFirst } },
            mktRefs.btnAll,
        },
    }

    refresh = function()
        local s = getStateFn and getStateFn()
        if not s then return end
        Market.SyncGold(s)
        local meta = Market.GetMeta(curKey)
        local price = Market.GetPrice(s, curKey)
        local trend = Market.GetTrend(s, curKey)
        local hist = Market.GetHistory(s, curKey)
        local bal = Market.GetWallet(s, curKey)
        local val = bal * price
        local totalAllVal, totalAllWan = Market.CalcValue(s, "all")

        for _, t in ipairs(mktRefs.tabs) do
            local isSel = (t.key == curKey)
            local tp = Market.GetPrice(s, t.key)
            t.btn:SetLabel(string.format("%s %.2f", Market.GetMeta(t.key).short, tp))
            t.btn:SetVariant(isSel and "light_blue" or "light_slate")
        end

        local bestK, bestP = Market.GetBestCurrency(s)
        local bestTag = (bestK == curKey) and "【今日最高汇】" or ("最肥:" .. Market.GetCurrencyName(bestK) .. string.format("%.2f", bestP))
        local heat = Market.GetGameHeatSummary(s, meta.gameKey)
        mktRefs.rateBanner:SetText(string.format("%s ¥%.2f/万（%s）· %s", meta.name, price, trend, bestTag))
        mktRefs.chart:SetHistory(hist)

        local rate, scam, firstOk = Market.AbiaoStats(s)
        local avg = Market.GetAvgCost(s, curKey)
        local avgStr = (avg > 0 and bal > 0.05) and string.format(" | 均价 ¥%.2f", avg) or ""
        local txt = string.format(
            "持有：%s %.1f万(估值 ¥%.1f%s) · 全仓 %.1f万(¥%.1f)\n今日波动：%s\n易金阁：扣8%%手续费次日10点到账（丢手机不可用）\n阿彪先货：溢价%.0f%%即时拿钱（风控风险%.1f%%）\n阿彪先款：%s（需信誉≥30，当前%d）",
            meta.name, bal, val, avgStr, totalAllWan, totalAllVal,
            (heat and heat.detailText) or "平稳",
            (rate - 1) * 100, scam * 100,
            firstOk and ("已解锁(¥" .. string.format("%.1f", val * 1.05) .. ")") or "未解锁",
            math.floor((s.npcs and s.npcs.abiao and s.npcs.abiao.trust) or 10)
        )
        mktRefs.info:SetText(txt)

        local c5 = math.max(1, math.floor(5 * price + 0.5))
        mktRefs.btnBuy5:SetLabel("买5万 ¥" .. c5)
        mktRefs.btnBuy5:SetBtnDisabled((s.cash or 0) < c5)
        local c10 = math.max(1, math.floor(10 * price + 0.5))
        mktRefs.btnBuy10:SetLabel("买10万 ¥" .. c10)
        mktRefs.btnBuy10:SetBtnDisabled((s.cash or 0) < c10)

        local emptyCur = bal < 0.5
        local emptyAll = totalAllWan < 0.5
        mktRefs.btnPlat:SetLabel(string.format("易金阁出%s（¥%.1f）", meta.short, val * 0.92))
        mktRefs.btnAfter:SetLabel(string.format("阿彪先货（¥%.1f）", val * rate))
        mktRefs.btnFirst:SetLabel(firstOk and string.format("阿彪先款（¥%.1f）", val * 1.05) or "先款(需信誉30)")
        mktRefs.btnPlat:SetBtnDisabled(emptyCur or (s.p1 and (s.p1.phoneLostDays or 0) > 0))
        mktRefs.btnAfter:SetBtnDisabled(emptyCur)
        mktRefs.btnFirst:SetBtnDisabled(emptyCur or not firstOk)
        mktRefs.btnAll:SetLabel(emptyAll and "暂无可卖游戏币" or string.format("一键阿彪全卖（%.1f万·约¥%.1f）", totalAllWan, totalAllVal * rate))
        mktRefs.btnAll:SetBtnDisabled(emptyAll)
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

    return { view = view, refresh = refresh, setCurrency = setCurrency }
end

-- ---------------------------------------------------------------------------
-- 3. 手机内置 App：今日/昨日收支流水账本
-- ---------------------------------------------------------------------------
function PhoneApps.BuildLedgerApp(getStateFn)
    local curMode = "today"
    local sumRefs = {}
    local refresh

    sumRefs.tabToday = UITheme.Button {
        text = "今日实时流水", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11,
        onClick = function() Audio.Play("wb_click"); curMode = "today"; refresh() end,
    }
    sumRefs.tabYest = UITheme.Button {
        text = "昨日结算总结", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11,
        onClick = function() Audio.Play("wb_click"); curMode = "yesterday"; refresh() end,
    }
    sumRefs.subTitle = UI.Label { text = "", fontSize = 10.5, color = UITheme.PL.blue, width = "100%", height = 16, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
    sumRefs.kpiInc = UI.Label { text = "+¥0", fontSize = 14, fontWeight = "bold", color = UITheme.PL.green, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    sumRefs.kpiExp = UI.Label { text = "-¥0", fontSize = 14, fontWeight = "bold", color = UITheme.PL.red, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    sumRefs.kpiNet = UI.Label { text = "¥0", fontSize = 14, fontWeight = "bold", color = UITheme.PL.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap" }

    local function kpiCard(titleTxt, valLbl)
        return UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 46, paddingHorizontal = 4, paddingVertical = 4, gap = 2,
            flexDirection = "column", justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "light_card" },
                UI.Label { text = titleTxt, fontSize = 10, color = UITheme.PL.textSub, whiteSpace = "nowrap" },
                valLbl,
            },
        }
    end

    sumRefs.incDetail = UI.Label { text = "", fontSize = 10.5, color = UITheme.PL.text, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }
    sumRefs.expDetail = UI.Label { text = "", fontSize = 10.5, color = UITheme.PL.text, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }
    sumRefs.footNote  = UI.Label { text = "", fontSize = 10.5, color = UITheme.PL.gold, lineHeight = 1.32, width = "100%", whiteSpace = "normal" }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            UI.Row { width = "100%", height = 28, gap = 6, flexShrink = 0, children = { sumRefs.tabToday, sumRefs.tabYest } },
            sumRefs.subTitle,
            UI.Row {
                width = "100%", height = 46, gap = 5, flexShrink = 0,
                children = { kpiCard("收入", sumRefs.kpiInc), kpiCard("支出", sumRefs.kpiExp), kpiCard("净结余", sumRefs.kpiNet) },
            },
            UI.Row {
                width = "100%", flexShrink = 0, gap = 6, alignItems = "stretch",
                children = {
                    UI.Panel {
                        flexGrow = 1, flexBasis = 0, padding = 9, gap = 4, minHeight = 74,
                        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "light_card" },
                            UI.Label { text = "收入明细", fontSize = 11, fontWeight = "bold", color = UITheme.PL.green, whiteSpace = "nowrap" },
                            sumRefs.incDetail,
                        },
                    },
                    UI.Panel {
                        flexGrow = 1, flexBasis = 0, padding = 9, gap = 4, minHeight = 74,
                        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "light_card" },
                            UI.Label { text = "支出明细", fontSize = 11, fontWeight = "bold", color = UITheme.PL.red, whiteSpace = "nowrap" },
                            sumRefs.expDetail,
                        },
                    },
                },
            },
            UI.Panel {
                width = "100%", paddingHorizontal = 10, paddingVertical = 8, flexShrink = 0, justifyContent = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "light_card" }, sumRefs.footNote },
            },
        },
    }

    refresh = function()
        local s = getStateFn and getStateFn()
        if not s or not s.p1 then return end
        State.EnsureDailyLedger(s)
        local isToday = (curMode == "today") or (s.p1.lastDailySummary == nil)
        local snap = isToday and s.p1.dailyLedger or s.p1.lastDailySummary
        local hasYest = (s.p1.lastDailySummary ~= nil)

        sumRefs.tabToday:SetVariant(isToday and "light_blue" or "light_slate")
        sumRefs.tabYest:SetVariant((not isToday) and "light_blue" or "light_slate")
        sumRefs.tabYest:SetBtnDisabled(not hasYest)
        sumRefs.tabYest:SetLabel(hasYest and string.format("第%d天总结", s.p1.lastDailySummary.day or 1) or "暂无昨日账单")

        local dNum = (snap and snap.day) or (s.day or 1)
        local incTotal = math.floor((snap and snap.income) or 0)
        local expTotal = math.floor((snap and snap.expense) or 0)
        local netVal = incTotal - expTotal

        sumRefs.subTitle:SetText(isToday and string.format("第 %d 天开局至此刻实时收支", dNum) or string.format("第 %d 天全天结算流水", dNum))
        sumRefs.kpiInc:SetText(string.format("+¥%d", incTotal))
        sumRefs.kpiExp:SetText(string.format("-¥%d", expTotal))
        sumRefs.kpiNet:SetText((netVal >= 0 and "+" or "") .. string.format("¥%d", netVal))
        sumRefs.kpiNet:SetFontColor(netVal >= 0 and UITheme.PL.gold or UITheme.PL.red)

        local incMap = (snap and snap.inc) or {}
        local expMap = (snap and snap.exp) or {}
        local incRows = {
            { label = "出金变现",   val = math.floor((incMap.sell or 0) + 0.5) },
            { label = "梦幻东游",   val = math.floor((incMap.account or 0) + 0.5) },
            { label = "代练订单",   val = math.floor((incMap.boost or 0) + 0.5) },
            { label = "比心连麦",   val = math.floor((incMap.companion or 0) + 0.5) },
            { label = "夜班顶班",   val = math.floor((incMap.shift or 0) + 0.5) },
            { label = "靓号转手",   val = math.floor((incMap.sniper or 0) + 0.5) },
            { label = "拍卖倒爷",   val = math.floor((incMap.auction or 0) + 0.5) },
            { label = "日结零工",   val = math.floor((incMap.job or 0) + 0.5) },
            { label = "借款入账",   val = math.floor((incMap.loan or 0) + 0.5) },
            { label = "其他收入",   val = math.floor(((incMap.studio or 0) + (incMap.other or 0)) + 0.5) },
        }
        local incLines = {}
        for _, r in ipairs(incRows) do
            if r.val > 0 then incLines[#incLines + 1] = string.format("%s +¥%d", r.label, r.val) end
        end
        sumRefs.incDetail:SetText(#incLines > 0 and table.concat(incLines, "\n") or "暂无现金收入")

        local expRows = {
            { label = "充上网卡", val = math.floor((expMap.card or 0) + 0.5) },
            { label = "水吧吃喝", val = math.floor((expMap.food or 0) + 0.5) },
            { label = "过夜休息", val = math.floor((expMap.sleep or 0) + 0.5) },
            { label = "押金房租", val = math.floor((expMap.invest or 0) + 0.5) },
            { label = "淘外设",   val = math.floor((expMap.gear or 0) + 0.5) },
            { label = "机位网费", val = math.floor((expMap.seat or 0) + 0.5) },
            { label = "请客发薪", val = math.floor(((expMap.social or 0) + (expMap.studio or 0) + (expMap.other or 0)) + 0.5) },
        }
        local expLines = {}
        for _, r in ipairs(expRows) do
            if r.val > 0 then expLines[#expLines + 1] = string.format("%s -¥%d", r.label, r.val) end
        end
        sumRefs.expDetail:SetText(#expLines > 0 and table.concat(expLines, "\n") or "暂无现金支出")

        local gMap = (snap and snap.gold) or {}
        local bigReds = (snap and snap.bigReds) or 0
        local coinParts = {}
        if (gMap.gold or 0) >= 0.05 then coinParts[#coinParts + 1] = string.format("无色%.1f万", gMap.gold) end
        if (gMap.raid or 0) >= 0.05 then coinParts[#coinParts + 1] = string.format("摸金%.1f万", gMap.raid) end
        if (gMap.private or 0) >= 0.05 then coinParts[#coinParts + 1] = string.format("元宝%.1f万", gMap.private) end
        if bigReds > 0 then coinParts[#coinParts + 1] = string.format("大红%d次", bigReds) end
        local cardSpent = (snap and snap.cardSpent) or 0
        if cardSpent >= 0.5 then coinParts[#coinParts + 1] = string.format("扣卡¥%.1f", cardSpent) end
        local line1 = (#coinParts > 0) and ("产出: " .. table.concat(coinParts, " · ")) or "暂无打币或扣卡记录"
        local cashShow = isToday and (s.cash or 0) or (snap.cashEnd or s.cash or 0)
        local cardShow = isToday and (s.p1.cardBalance or 0) or (snap.cardEnd or s.p1.cardBalance or 0)
        sumRefs.footNote:SetText(string.format("%s\n现金 ¥%.0f · 网费卡 ¥%.0f · 总资产 %s",
            line1, cashShow, cardShow, UITheme.FormatCash(State.TotalAssets(s))))
    end

    local function setMode(showToday)
        curMode = (showToday ~= false) and "today" or "yesterday"
        refresh()
    end

    return { view = view, refresh = refresh, setMode = setMode }
end

-- ---------------------------------------------------------------------------
-- 4. 手机内置 App：新游抢注（极品短ID / 热服靓号 / 初始号）
--    * 3x2 主从纯图网格（0行格内文字 + 顶部3px热度/分类细色条）+ 底部1px线分详情
-- ---------------------------------------------------------------------------
local AppCellArtWidget = UI.Widget:Extend("PhoneAppCellArtV1")
function AppCellArtWidget:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = ""
    self._alpha = 1.0
end
function AppCellArtWidget:SetArt(src, alpha)
    self._src = UITheme.ResolvePath(src or "")
    self._alpha = alpha or 1.0
end
function AppCellArtWidget:Render(nvg)
    if self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, self._alpha, "contain")
    nvgRestore(nvg)
end

local AppCellBgWidget = UI.Widget:Extend("PhoneAppCellBgV1")
function AppCellBgWidget:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._selected = false
    self._stripe = nil
end
function AppCellBgWidget:SetStateStyle(selected, stripeCol)
    self._selected = not not selected
    self._stripe = stripeCol
end
function AppCellBgWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, 10)
    if self._selected then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(255, 246, 214, 248), nvgRGBA(248, 232, 184, 248)))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(246, 250, 255, 235), nvgRGBA(228, 238, 252, 235)))
    end
    nvgFill(nvg)

    if self._stripe then
        local sc = self._stripe
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 12, y + 3, math.max(8, w - 24), 3, 1.5)
        nvgFillColor(nvg, nvgRGBA(sc[1], sc[2], sc[3], 235))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.8, y + 0.8, w - 1.6, h - 1.6, 10)
    nvgStrokeWidth(nvg, self._selected and 2.2 or 1.0)
    nvgStrokeColor(nvg, self._selected and nvgRGBA(232, 166, 24, 255) or nvgRGBA(168, 194, 228, 200))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

function PhoneApps.BuildSniperApp(getStateFn, callbacks)
    callbacks = callbacks or {}
    local curTab = "offers" -- "offers" | "holdings"
    local selIdx = 1
    local sr = { cells = {} }
    local refresh

    sr.tabOffers = UITheme.Button {
        text = "开服狙击 (6)", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, lightSurface = true,
        onClick = function() Audio.Play("wb_click"); curTab = "offers"; selIdx = 1; refresh() end,
    }
    sr.tabVault = UITheme.Button {
        text = "我的号库 (0/8)", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, lightSurface = true,
        onClick = function() Audio.Play("wb_click"); curTab = "holdings"; selIdx = 1; refresh() end,
    }
    sr.fiberLbl = UI.Label {
        text = "当前机位光纤 +0% · 技能已联动", fontSize = 10, fontWeight = "bold", color = UITheme.PL.blue,
        width = "100%", height = 16, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    -- 3x2 纯大图网格（0 行格内文字，彻底防拥挤）
    local gridRows = {}
    for row = 1, 2 do
        local kids = {}
        for col = 1, 3 do
            local idx = (row - 1) * 3 + col
            local bg = AppCellBgWidget {}
            local art = AppCellArtWidget { position = "absolute", left = 8, right = 8, top = 8, bottom = 6 }
            local cell = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 98,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { bg, art },
                onClick = function()
                    if not sr.cells[idx]._empty then
                        Audio.Play("wb_click")
                        selIdx = idx
                        refresh()
                    end
                end,
            }
            sr.cells[idx] = { root = cell, bg = bg, art = art, _empty = true }
            kids[col] = cell
        end
        gridRows[row] = UI.Row { width = "100%", height = 98, gap = 6, flexShrink = 0, children = kids }
    end
    local gridBox = UI.Column { width = "100%", height = 202, gap = 6, flexShrink = 0, children = gridRows }

    -- 底部无框详情底座（左图右文 + 1px 细线）
    sr.detArt = AppCellArtWidget { width = 62, height = 62, flexShrink = 0 }
    sr.detTitle = UI.Label {
        text = "选择目标", fontSize = 12.5, fontWeight = "bold", color = UITheme.PL.text,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    sr.detBadge = UI.Label {
        text = "", fontSize = 11, fontWeight = "bold", color = UITheme.PL.gold, whiteSpace = "nowrap",
    }
    sr.detSub = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.PL.blue, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    sr.detDesc = UI.Label {
        text = "", fontSize = 10, color = UITheme.PL.textSub, width = "100%", height = 28, whiteSpace = "normal",
    }

    sr.btnLeft = UITheme.Button {
        text = "查热度 2精", flexGrow = 0.9, flexBasis = 0, height = 34, fontSize = 11.5, variant = "light_blue", lightSurface = true,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local sn = IdSniper.Ensure(s, callbacks.getRng and callbacks.getRng())
            if curTab == "offers" then
                local o = sn and sn.offers and sn.offers[selIdx]
                if o then IdSniper.ProbeOffer(s, o.uid, callbacks.getRng and callbacks.getRng()) end
            else
                local h = sn and sn.holdings and sn.holdings[selIdx]
                if h then IdSniper.PolishAccount(s, h.uid) end
            end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    sr.btnRight = UITheme.Button {
        text = "立即抢注", flexGrow = 1.2, flexBasis = 0, height = 34, fontSize = 12, variant = "gold", lightSurface = true,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local rng = callbacks.getRng and callbacks.getRng()
            local sn = IdSniper.Ensure(s, rng)
            if curTab == "offers" then
                local o = sn and sn.offers and sn.offers[selIdx]
                if o then IdSniper.AttemptSnipe(s, o.uid, rng) end
            else
                local h = sn and sn.holdings and sn.holdings[selIdx]
                if h then IdSniper.SellHolding(s, h.uid, rng) end
            end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            UI.Row { width = "100%", height = 28, gap = 6, flexShrink = 0, children = { sr.tabOffers, sr.tabVault } },
            sr.fiberLbl,
            gridBox,
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.PL.divider, flexShrink = 0 },
            UI.Row {
                width = "100%", height = 74, gap = 8, alignItems = "center", flexShrink = 0, paddingHorizontal = 2,
                children = {
                    sr.detArt,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3,
                        children = {
                            UI.Row { width = "100%", height = 18, alignItems = "center", gap = 6, children = { sr.detTitle, sr.detBadge } },
                            sr.detSub,
                            sr.detDesc,
                        },
                    },
                },
            },
            UI.Row { width = "100%", height = 34, gap = 8, flexShrink = 0, children = { sr.btnLeft, sr.btnRight } },
        },
    }

    refresh = function()
        local s = getStateFn and getStateFn()
        if not s then return end
        local sn = IdSniper.Ensure(s, callbacks.getRng and callbacks.getRng())
        local offers = sn.offers or {}
        local holdings = sn.holdings or {}

        sr.tabOffers:SetVariant(curTab == "offers" and "light_blue" or "light_slate")
        sr.tabVault:SetVariant(curTab == "holdings" and "light_blue" or "light_slate")
        sr.tabOffers:SetLabel(string.format("开服狙击 (%d)", #offers))
        sr.tabVault:SetLabel(string.format("我的号库 (%d/%d)", #holdings, IdSniper.MAX_HOLDINGS))

        local fiber = math.floor(IdSniper.GetSeatFiberBonus(s) * 100 + 0.5)
        local apmLv = Skills.GetLevel(s, "apm_master")
        local shieldLv = Skills.GetLevel(s, "abiao_shield")
        sr.fiberLbl:SetText(string.format("机位光纤+%d%% · 手速Lv%d · 防坑Lv%d · 净赚¥%d",
            fiber, apmLv, shieldLv, math.floor(sn.profitTotal or 0)))

        local list = (curTab == "offers") and offers or holdings
        if selIdx > #list then selIdx = math.max(1, #list) end

        for i = 1, 6 do
            local c = sr.cells[i]
            local it = list[i]
            if it then
                c._empty = false
                c.root:SetVisible(true)
                c.bg:SetVisible(true)
                c.art:SetVisible(true)
                local stripe
                if curTab == "offers" then
                    if it.sniped then
                        stripe = { 130, 142, 160 }
                    elseif it.probed and not it.probeFailed then
                        stripe = (it.hype == "hot") and { 235, 162, 22 } or ((it.hype == "cold") and { 220, 66, 72 } or { 46, 178, 96 })
                    else
                        stripe = { 72, 148, 232 }
                    end
                    c.art:SetArt(it.icon, it.sniped and 0.42 or 1.0)
                else
                    stripe = (it.hype == "hot") and { 235, 162, 22 } or ((it.hype == "cold") and { 220, 66, 72 } or { 46, 178, 96 })
                    c.art:SetArt(it.icon, 1.0)
                end
                c.bg:SetStateStyle(i == selIdx, stripe)
            else
                c._empty = true
                c.root:SetVisible(true)
                c.bg:SetVisible(false)
                c.art:SetVisible(false)
            end
        end

        local sel = list[selIdx]
        if not sel then
            sr.detArt:SetArt("", 0)
            sr.detTitle:SetText(curTab == "holdings" and "号库空空 · 先抢新游席位" or "今日目标已刷空")
            sr.detBadge:SetText("")
            sr.detSub:SetText("去「开服狙击」挑高热度短ID或靓号抢注")
            sr.detDesc:SetText("提示：爆款号囤第2-3天往往能翻倍溢价出手！")
            sr.btnLeft:SetLabel("暂无操作"); sr.btnLeft:SetBtnDisabled(true)
            sr.btnRight:SetLabel("暂无账号"); sr.btnRight:SetBtnDisabled(true)
            return
        end

        sr.detArt:SetArt(sel.icon, 1.0)
        if curTab == "offers" then
            local prob, note = IdSniper.CalcOfferWinRate(s, sel)
            sr.detTitle:SetText(sel.title or "")
            sr.detBadge:SetText(string.format("费¥%d · 估¥%d", sel.cost or 0, sel.estVal or 0))
            sr.detSub:SetText(string.format("%s · 成率%d%%（%s）", sel.catLabel or "抢注", math.floor(prob * 100 + 0.5), note))
            local hypeMsg = sel.probed and ("侦察：" .. (sel.probeNote or "已查")) or ("表象：" .. (sel.surfaceHint or "待查"))
            sr.detDesc:SetText(sel.sniped and "本席位今日已抢注处理完毕。" or (hypeMsg .. "（未抢到退40%款）"))

            sr.btnLeft:SetLabel(sel.probed and "已侦察" or "查热度(2精)")
            sr.btnLeft:SetBtnDisabled(sel.probed or sel.sniped)
            sr.btnRight:SetLabel(sel.sniped and "已处理" or ("立即抢注 ¥" .. (sel.cost or 0)))
            sr.btnRight:SetBtnDisabled(sel.sniped or (s.cash or 0) < (sel.cost or 0))
        else
            local netSell, tax, freeTax = IdSniper.CalcSellBreakdown(s, sel)
            local diff = netSell - (sel.cost or 0)
            sr.detTitle:SetText(sel.title or "")
            sr.detBadge:SetText(string.format("现估 ¥%d", netSell))
            sr.detSub:SetText(string.format("持有第%d天 · 成本¥%d · %s · %s",
                sel.ageDays or 1, sel.cost or 0, sel.hypeLabel or "热度发酵", freeTax and "老赵免税" or ("扣税¥" .. tax)))
            sr.detDesc:SetText(string.format("此刻卖出预计%s ¥%d。%s",
                diff >= 0 and "净赚" or "净亏", math.abs(diff),
                sel.polished and "已完成养号镀金！" or "可花¥10+5精「养号镀金」抬估价。"))

            sr.btnLeft:SetLabel(sel.polished and "已镀金" or "养号镀金 ¥10")
            sr.btnLeft:SetBtnDisabled(sel.polished or (s.cash or 0) < 10)
            sr.btnRight:SetLabel(string.format("卖出 +¥%d", netSell))
            sr.btnRight:SetBtnDisabled(false)
        end
    end

    local function markRead()
        local s = getStateFn and getStateFn()
        if s and s.p1 and s.p1.idSniper then s.p1.idSniper.unread = false end
        refresh()
    end

    return { view = view, refresh = refresh, markRead = markRead }
end

-- ---------------------------------------------------------------------------
-- 5. 手机内置 App：拍卖行大宗材料倒爷
--    * 3x2 纯图网格（6种材料，0行格内文字）+ 底部左迷你K线右信息 + 两行快捷钮
-- ---------------------------------------------------------------------------
function PhoneApps.BuildAuctionApp(getStateFn, callbacks)
    callbacks = callbacks or {}
    local selIdx = 1
    local ar = { cells = {} }
    local refresh

    ar.statusLbl = UI.Label {
        text = "仓位 0/30 · 交易税 6% · 距更新 2天", fontSize = 10.5, fontWeight = "bold", color = UITheme.PL.blue,
        width = "100%", height = 18, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    local gridRows = {}
    for row = 1, 2 do
        local kids = {}
        for col = 1, 3 do
            local idx = (row - 1) * 3 + col
            local bg = AppCellBgWidget {}
            local art = AppCellArtWidget { position = "absolute", left = 8, right = 8, top = 8, bottom = 6 }
            local cell = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 90,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { bg, art },
                onClick = function()
                    Audio.Play("wb_click")
                    selIdx = idx
                    refresh()
                end,
            }
            ar.cells[idx] = { root = cell, bg = bg, art = art }
            kids[col] = cell
        end
        gridRows[row] = UI.Row { width = "100%", height = 90, gap = 6, flexShrink = 0, children = kids }
    end
    local gridBox = UI.Column { width = "100%", height = 186, gap = 6, flexShrink = 0, children = gridRows }

    ar.chart = PhoneMarketChart { width = 128, height = 84, flexShrink = 0 }
    ar.detName = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.PL.text, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    ar.detPrice = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.PL.gold, whiteSpace = "nowrap" }
    ar.detHold = UI.Label { text = "", fontSize = 10, color = UITheme.PL.blue, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    ar.detRumor = UI.Label { text = "", fontSize = 10, color = UITheme.PL.textSub, width = "100%", height = 40, whiteSpace = "normal" }

    local function doBuy(qty)
        local s = getStateFn and getStateFn()
        local cfg = AuctionFlip.CATALOG[selIdx]
        if s and cfg then
            AuctionFlip.Buy(s, cfg.id, qty, callbacks.getRng and callbacks.getRng())
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end
    end
    local function doSell(mode)
        local s = getStateFn and getStateFn()
        local cfg = AuctionFlip.CATALOG[selIdx]
        if s and cfg then
            AuctionFlip.Sell(s, cfg.id, mode, callbacks.getRng and callbacks.getRng())
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end
    end

    ar.btnInspect = UITheme.Button {
        text = "验盘2精", flexGrow = 1.1, flexBasis = 0, height = 30, fontSize = 10.5, variant = "light_blue", lightSurface = true, paddingHorizontal = 2,
        onClick = function()
            local s = getStateFn and getStateFn()
            local cfg = AuctionFlip.CATALOG[selIdx]
            if s and cfg then
                AuctionFlip.InspectRumor(s, cfg.id, callbacks.getRng and callbacks.getRng())
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    ar.btnBuy1 = UITheme.Button { text = "买1", flexGrow = 0.85, flexBasis = 0, height = 30, fontSize = 10.5, variant = "light_green", lightSurface = true, paddingHorizontal = 2, onClick = function() doBuy(1) end }
    ar.btnBuy5 = UITheme.Button { text = "买5", flexGrow = 0.85, flexBasis = 0, height = 30, fontSize = 10.5, variant = "light_green", lightSurface = true, paddingHorizontal = 2, onClick = function() doBuy(5) end }
    ar.btnBuy10 = UITheme.Button { text = "买10", flexGrow = 0.9, flexBasis = 0, height = 30, fontSize = 10.5, variant = "light_green", lightSurface = true, paddingHorizontal = 2, onClick = function() doBuy(10) end }

    ar.btnSell1 = UITheme.Button { text = "卖1", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11, variant = "gold", lightSurface = true, paddingHorizontal = 2, onClick = function() doSell(1) end }
    ar.btnSellHalf = UITheme.Button { text = "卖半仓", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11, variant = "gold", lightSurface = true, paddingHorizontal = 2, onClick = function() doSell("half") end }
    ar.btnSellAll = UITheme.Button { text = "全清仓", flexGrow = 1.1, flexBasis = 0, height = 30, fontSize = 11, variant = "gold", lightSurface = true, paddingHorizontal = 2, onClick = function() doSell("all") end }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            ar.statusLbl,
            gridBox,
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.PL.divider, flexShrink = 0 },
            UI.Row {
                width = "100%", height = 86, gap = 8, alignItems = "center", flexShrink = 0,
                children = {
                    ar.chart,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3,
                        children = {
                            UI.Row { width = "100%", height = 18, alignItems = "center", gap = 4, children = { ar.detName, ar.detPrice } },
                            ar.detHold,
                            ar.detRumor,
                        },
                    },
                },
            },
            UI.Row { width = "100%", height = 30, gap = 5, flexShrink = 0, children = { ar.btnInspect, ar.btnBuy1, ar.btnBuy5, ar.btnBuy10 } },
            UI.Row { width = "100%", height = 30, gap = 6, flexShrink = 0, children = { ar.btnSell1, ar.btnSellHalf, ar.btnSellAll } },
        },
    }

    refresh = function()
        local s = getStateFn and getStateFn()
        if not s then return end
        local au = AuctionFlip.Ensure(s, callbacks.getRng and callbacks.getRng())
        local used, capMax = AuctionFlip.GetCapacity(s)
        local taxPct = math.floor(Skills.AuctionTaxRate(s) * 100 + 0.5)
        local daysLeft = math.max(1, (au.nextPatchDay or 3) - (s.day or 1))
        ar.statusLbl:SetText(string.format("仓位 %d/%d · 税 %d%% · 版本落地剩%d天 · 累计赚¥%d",
            used, capMax, taxPct, daysLeft, math.floor(au.profitTotal or 0)))

        for i = 1, 6 do
            local cfg = AuctionFlip.CATALOG[i]
            local c = ar.cells[i]
            if cfg and c then
                local held = AuctionFlip.GetHolding(s, cfg.id)
                local rum = au.rumors and au.rumors[cfg.id]
                local stItem = au.items[cfg.id]
                local stripe
                if rum and rum.verified and not rum.verifyFailed then
                    local realUp = (rum.isTrue and rum.dir == "up") or ((not rum.isTrue) and rum.dir == "down")
                    stripe = realUp and { 235, 162, 22 } or { 220, 66, 72 }
                elseif held > 0 then
                    stripe = { 46, 178, 96 }
                elseif rum then
                    stripe = { 164, 98, 232 }
                elseif stItem and (stItem.price or 0) > (stItem.prevPrice or 0) then
                    stripe = { 56, 152, 236 }
                end
                c.art:SetArt(cfg.icon, 1.0)
                c.bg:SetStateStyle(i == selIdx, stripe)
            end
        end

        local cfg = AuctionFlip.CATALOG[selIdx] or AuctionFlip.CATALOG[1]
        local stItem = au.items[cfg.id]
        local px = (stItem and stItem.price) or cfg.basePrice
        local held, avg = AuctionFlip.GetHolding(s, cfg.id)
        local rum = au.rumors and au.rumors[cfg.id]

        ar.detName:SetText(string.format("%s·%s", cfg.gameShort, cfg.short))
        ar.detPrice:SetText(string.format("¥%d", px))
        ar.detHold:SetText(string.format("%s · %s",
            (stItem and stItem.trend) or "平稳",
            held > 0 and string.format("持%d件(均¥%.1f)", held, avg) or "空仓未持有"))
        if rum then
            local rawTxt = rum.text or ""
            if rum.verified and not rum.verifyFailed then
                if rum.verifiedBy == "tieba" then
                    ar.detRumor:SetText(rawTxt:find("贴吧实锤") and rawTxt or ("【贴吧实锤】" .. rawTxt))
                else
                    local realUp = (rum.isTrue and rum.dir == "up") or ((not rum.isTrue) and rum.dir == "down")
                    ar.detRumor:SetText(string.format("【%s】%s", realUp and "实锤利好" or "实锤利空", rawTxt))
                end
            elseif rum.verified then
                ar.detRumor:SetText("【验盘未明】" .. rawTxt)
            else
                ar.detRumor:SetText("【风声】" .. rawTxt)
            end
        else
            ar.detRumor:SetText(cfg.desc or "")
        end

        -- 迷你 K 线图自动适配区间并显示真实整数单价
        local hist = (stItem and stItem.history) or { px, px }
        local minV, maxV = px, px
        for _, v in ipairs(hist) do
            if v < minV then minV = v end
            if v > maxV then maxV = v end
        end
        local pad = math.max(4, math.floor((maxV - minV) * 0.25))
        ar.chart:SetHistory(hist, math.max(1, minV - pad), maxV + pad, "¥%.0f")

        local insPct = math.floor(AuctionFlip.GetInspectRate(s, cfg.id) * 100 + 0.5)
        ar.btnInspect:SetLabel((rum and not rum.verified) and ("验盘" .. insPct .. "%") or (rum and "已验盘" or "无风声"))
        ar.btnInspect:SetBtnDisabled((not rum) or rum.verified)

        local canBuy = (used < capMax) and ((s.cash or 0) >= px)
        ar.btnBuy1:SetBtnDisabled(not canBuy)
        ar.btnBuy5:SetBtnDisabled(not canBuy)
        ar.btnBuy10:SetBtnDisabled(not canBuy)
        ar.btnSell1:SetBtnDisabled(held <= 0)
        ar.btnSellHalf:SetBtnDisabled(held <= 0)
        ar.btnSellAll:SetBtnDisabled(held <= 0)
    end

    local function markRead()
        local s = getStateFn and getStateFn()
        if s and s.p1 and s.p1.auction then s.p1.auction.unread = false end
        refresh()
    end

    return { view = view, refresh = refresh, markRead = markRead }
end

return PhoneApps
