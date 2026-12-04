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
    local cy = l.y + l.h * 0.5 + 2
    nvgSave(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 42)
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

local PhoneMiniGlyph = UI.Widget:Extend("PhoneMiniGlyphV1")
function PhoneMiniGlyph:Init(props)
    props = props or {}
    local kind = props.kind or "wallet"
    props.kind = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._kind = kind
end
function PhoneMiniGlyph:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    nvgSave(nvg)
    if self._kind == "wallet" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 1, y + 3, w - 2, h - 5, 3.5)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(92, 186, 255, 255), nvgRGBA(36, 122, 232, 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, x + w - 4.5, y + h * 0.5 + 0.5, 2.1)
        nvgFillColor(nvg, nvgRGBA(255, 214, 82, 255))
        nvgFill(nvg)
    else
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 1, y + 2, w - 2, h - 6, 2.5)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(86, 152, 255, 255), nvgRGBA(36, 86, 204, 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, x + w * 0.35, y + h - 4, w * 0.30, 2.4)
        nvgRoundedRect(nvg, x + w * 0.22, y + h - 2.2, w * 0.56, 1.8, 0.9)
        nvgFillColor(nvg, nvgRGBA(212, 226, 248, 235))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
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

    r.bigClock = PhoneClockWidget { width = "100%", height = 44, flexShrink = 0 }
    r.dayTimeLbl = UI.Label {
        text = "第1天 · 极速网吧专网",
        fontSize = 11, fontWeight = "bold", color = { 246, 250, 255, 240 },
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    local clockHeader = UI.Column {
        width = "100%", height = 64, gap = 2, alignItems = "center", justifyContent = "center",
        flexShrink = 0, pointerEvents = "none",
        children = { r.bigClock, r.dayTimeLbl },
    }

    r.walletLbl = UI.Label {
        text = "现金 ¥68 · 卡 ¥0 · 仓 0.0万 · 精68",
        fontSize = 10.5, fontWeight = "bold", color = { 255, 244, 210, 248 },
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    r.livePcLbl = UI.Label {
        text = "电脑待机 · 订单0/3 · 打手0/6",
        fontSize = 10.2, fontWeight = "bold", color = { 216, 236, 255, 240 },
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }

    local liveWidget = UI.Panel {
        width = "100%", height = 56, paddingHorizontal = 12, paddingVertical = 5,
        flexDirection = "column", justifyContent = "space-between", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            PhoneGlassCard { mode = "widget", radius = 16 },
            UI.Row {
                width = "100%", height = 20, gap = 7, alignItems = "center",
                children = {
                    PhoneMiniGlyph { kind = "wallet", width = 16, height = 16, flexShrink = 0 },
                    r.walletLbl,
                },
            },
            UI.Row {
                width = "100%", height = 20, gap = 7, alignItems = "center",
                children = {
                    PhoneMiniGlyph { kind = "pc", width = 16, height = 16, flexShrink = 0 },
                    r.livePcLbl,
                },
            },
        },
    }

    local function makeAppTile(sp)
        local dot = sp.hasDot and UITheme.RedDot { right = 0, top = -2, size = 11 } or nil
        if dot then dot:SetVisible(false) end
        local iconSize = sp.iconSize or 48
        local iconBox = UI.Panel {
            width = iconSize, height = iconSize, borderWidth = 0, backgroundColor = UITheme.C.transparent,
            overflow = "visible", flexShrink = 0, pointerEvents = "none",
            children = {
                PhoneAppIconWidget { src = sp.icon, width = iconSize, height = iconSize },
                dot,
            },
        }
        local titleL = UI.Label {
            text = sp.title, fontSize = 10.2, fontWeight = "bold", color = { 248, 252, 255, 248 },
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

    -- 上排桌面应用（闲鱼淘货 + 贴吧招单，居中2枚对称留白保持美女壁纸面部/身姿完整透出）
    local upperRow = UI.Row {
        width = "100%", height = 70, gap = 24, justifyContent = "center", alignItems = "center",
        flexShrink = 0, overflow = "visible",
        children = {
            makeAppTile({ id = "xianyu", title = "闲鱼淘货", icon = "Textures/ui_hd/phone_apps/app_xianyu.png", hasDot = true, fixedWidth = 76, iconSize = 48, tileHeight = 68 }),
            makeAppTile({ id = "tieba",  title = "贴吧招单", icon = "Textures/ui_hd/phone_apps/app_tieba.png",  hasDot = true, fixedWidth = 76, iconSize = 48, tileHeight = 68 }),
        },
    }

    -- 底部毛玻璃 Dock 栏（3大高频核心 App：企鹅QQ / 行情出金 / 收支账本）
    local dockBar = UI.Panel {
        width = "100%", height = 78, paddingHorizontal = 18, paddingVertical = 6,
        flexDirection = "row", alignItems = "center", justifyContent = "space-between", gap = 8,
        flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = {
            PhoneGlassCard { mode = "dock", radius = 22 },
            makeAppTile({ id = "qq",     title = "企鹅QQ",   icon = "Textures/ui_hd/phone_apps/app_qq.png",     hasDot = true,  iconSize = 46, tileHeight = 64 }),
            makeAppTile({ id = "market", title = "行情出金", icon = "Textures/ui_hd/phone_apps/app_market.png", hasDot = false, iconSize = 46, tileHeight = 64 }),
            makeAppTile({ id = "ledger", title = "收支账本", icon = "Textures/ui_hd/phone_apps/app_ledger.png", hasDot = false, iconSize = 46, tileHeight = 64 }),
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

        r.walletLbl:SetText(string.format("现金 ¥%.0f · 卡 ¥%.0f · 仓 %.1f万 · 精%d",
            s.cash or 0, p1.cardBalance or 0, p1.gold or 0, math.floor((p1.st and p1.st.en) or 0)))

        -- 1. QQ 红点
        local hasQq = false
        local bd = p1.boostDispatch
        if bd and (#(bd.offers or {}) > 0 or bd.active ~= nil) then hasQq = true end
        if not hasQq and PrivateBoss and PrivateBoss.HasAlert and PrivateBoss.HasAlert(s) then hasQq = true end
        if not hasQq then
            for _, st in pairs(s.npcs or {}) do
                if st.unread or st.requestPending then hasQq = true; break end
            end
        end
        if not hasQq and QQBus and QQBus.HasAnyUnread and QQBus.HasAnyUnread(s) then hasQq = true end
        if not hasQq and OrderGroup and OrderGroup.HasUnread and OrderGroup.HasUnread(s) then hasQq = true end
        if r.appCards.qq and r.appCards.qq.dot then r.appCards.qq.dot:SetVisible(hasQq) end

        -- 2. 闲鱼红点
        local br = p1.browser
        if r.appCards.xianyu and r.appCards.xianyu.dot then
            r.appCards.xianyu.dot:SetVisible(br ~= nil and br.unreadOffers == true)
        end

        -- 3. 贴吧红点
        local pbAlert = PrivateBoss and PrivateBoss.HasAlert and PrivateBoss.HasAlert(s)
        if r.appCards.tieba and r.appCards.tieba.dot then
            r.appCards.tieba.dot:SetVisible((br ~= nil and br.unreadIntel == true) or pbAlert == true)
        end

        -- 4. 实时后台状态与核心业务单行汇总
        local cr = Crew.Ensure(s)
        local accCnt = cr and #(cr.acceptedOrders or {}) or 0
        local memCnt = cr and #(cr.members or {}) or 0
        local payCnt = cr and #(cr.pendingPayouts or {}) or 0
        local wins = p1.windows or {}
        if #wins > 0 then
            local aw = Work.GetActiveWindow(s)
            local elM, totM = Work.GetWindowProgress(aw)
            local g = Games.Get(aw and aw.key or p1.activity)
            r.livePcLbl:SetText(string.format("电脑挂机(%d窗) · %s %d/%d分 · 打手%d/6",
                #wins, g and g.short or "搬砖", elM, totM, memCnt))
            r.livePcLbl:SetFontColor(UITheme.C.green)
        else
            r.livePcLbl:SetText(string.format("订单 %d/3 · 打手 %d/6 · 待结薪 %d", accCnt, memCnt, payCnt))
            r.livePcLbl:SetFontColor({ 218, 238, 255, 245 })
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
end
function PhoneMarketChart:SetHistory(h)
    if type(h) == "table" and #h > 0 then self._history = h end
end
function PhoneMarketChart:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    UITheme.DrawNineSlice(nvg, "cell", l.x, l.y, l.w, l.h, nil, 1)
    local h = self._history
    local n = #h
    if n < 2 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    local minP, maxP = 0.5, 2.3
    local padX, padY = 16, 15
    local cw, ch = l.w - padX * 2, l.h - padY * 2

    for row = 0, 2 do
        local gy = l.y + padY + row * (ch * 0.5)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, l.x + padX, gy)
        nvgLineTo(nvg, l.x + l.w - padX, gy)
        nvgStrokeColor(nvg, nvgRGBA(88, 108, 158, 70))
        nvgStrokeWidth(nvg, 1)
        nvgStroke(nvg)
    end

    nvgBeginPath(nvg)
    for i = 1, n do
        local x = l.x + padX + ((i - 1) / (n - 1)) * cw
        local y = l.y + padY + (1 - (h[i] - minP) / (maxP - minP)) * ch
        if i == 1 then nvgMoveTo(nvg, x, y) else nvgLineTo(nvg, x, y) end
    end
    nvgStrokeColor(nvg, nvgRGBA(82, 226, 216, 240))
    nvgStrokeWidth(nvg, 2.1)
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_BOTTOM or 32))
    for i = 1, n do
        local x = l.x + padX + ((i - 1) / (n - 1)) * cw
        local y = l.y + padY + (1 - (h[i] - minP) / (maxP - minP)) * ch
        nvgBeginPath(nvg)
        nvgCircle(nvg, x, y, i == n and 4.2 or 2.8)
        nvgFillColor(nvg, i == n and nvgRGBA(255, 210, 96, 255) or nvgRGBA(82, 226, 216, 255))
        nvgFill(nvg)
        if i == 1 or i == n or i == 4 then
            nvgFillColor(nvg, nvgRGBA(240, 243, 255, 220))
            nvgText(nvg, x, y - 4, string.format("%.2f", h[i]))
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

    mktRefs.rateBanner = UI.Label { text = "", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold, width = "100%", height = 16, whiteSpace = "nowrap", overflow = "hidden" }
    mktRefs.chart = PhoneMarketChart { width = "100%", height = 94, flexShrink = 0 }
    mktRefs.info = UI.Label { text = "", fontSize = 11, color = UITheme.C.textSub, lineHeight = 1.32, width = "100%", whiteSpace = "normal" }

    mktRefs.btnBuy5 = UITheme.Button {
        text = "抄底买5万", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "cyan", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if s and Market.BuyCurrency(s, curKey, 5) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnBuy10 = UITheme.Button {
        text = "抄底买10万", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "gold", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if s and Market.BuyCurrency(s, curKey, 10) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnPlat = UITheme.Button {
        text = "易金阁挂单(安全)", width = "100%", height = 31, fontSize = 11.5, variant = "cyan",
        onClick = function()
            if GameEngine.SellGold("plat", curKey) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnAfter = UITheme.Button {
        text = "阿彪·先货后款", flexGrow = 1, flexBasis = 0, height = 31, fontSize = 11, variant = "gold", paddingHorizontal = 2,
        onClick = function()
            if GameEngine.SellGold("offline_after", curKey) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnFirst = UITheme.Button {
        text = "阿彪·先款后货", flexGrow = 1, flexBasis = 0, height = 31, fontSize = 11, variant = "magenta", paddingHorizontal = 2,
        onClick = function()
            if GameEngine.SellGold("offline_first", curKey) then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    mktRefs.btnAll = UITheme.Button {
        text = "一键阿彪全卖", width = "100%", height = 31, fontSize = 11.5, variant = "green",
        onClick = function()
            if GameEngine.SellGold("offline_after", "all") then
                refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 5, justifyContent = "space-between",
        children = {
            UI.Row { width = "100%", height = 28, gap = 4, flexShrink = 0, children = tabBtns },
            mktRefs.rateBanner,
            mktRefs.chart,
            UI.Panel {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 76, padding = 7, flexDirection = "column",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell" },
                    UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { mktRefs.info } },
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
            t.btn:SetVariant(isSel and "gold" or "slate")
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
    sumRefs.subTitle = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.cyan, width = "100%", height = 16, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
    sumRefs.kpiInc = UI.Label { text = "+¥0", fontSize = 14, fontWeight = "bold", color = UITheme.C.green, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    sumRefs.kpiExp = UI.Label { text = "-¥0", fontSize = 14, fontWeight = "bold", color = UITheme.C.red, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    sumRefs.kpiNet = UI.Label { text = "¥0", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap" }

    local function kpiCard(titleTxt, valLbl)
        return UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 46, paddingHorizontal = 4, paddingVertical = 4, gap = 2,
            flexDirection = "column", justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Label { text = titleTxt, fontSize = 10, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                valLbl,
            },
        }
    end

    sumRefs.incDetail = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.text, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }
    sumRefs.expDetail = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.text, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }
    sumRefs.footNote  = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.amber, lineHeight = 1.32, width = "100%", whiteSpace = "normal" }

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
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
                children = {
                    UI.Panel {
                        flexGrow = 1, flexBasis = 0, height = "100%", padding = 7, gap = 4,
                        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "cell" },
                            UI.Label { text = "收入明细", fontSize = 11, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" },
                            UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { sumRefs.incDetail } },
                        },
                    },
                    UI.Panel {
                        flexGrow = 1, flexBasis = 0, height = "100%", padding = 7, gap = 4,
                        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "cell" },
                            UI.Label { text = "支出明细", fontSize = 11, fontWeight = "bold", color = UITheme.C.red, whiteSpace = "nowrap" },
                            UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { sumRefs.expDetail } },
                        },
                    },
                },
            },
            UI.Panel {
                width = "100%", height = 50, paddingHorizontal = 8, paddingVertical = 5, flexShrink = 0, justifyContent = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "cell" }, sumRefs.footNote },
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

        sumRefs.tabToday:SetVariant(isToday and "gold" or "slate")
        sumRefs.tabYest:SetVariant((not isToday) and "gold" or "slate")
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
        sumRefs.kpiNet:SetFontColor(netVal >= 0 and UITheme.C.gold or UITheme.C.red)

        local incMap = (snap and snap.inc) or {}
        local expMap = (snap and snap.exp) or {}
        local incRows = {
            { label = "出金变现",   val = math.floor((incMap.sell or 0) + 0.5) },
            { label = "梦幻东游",   val = math.floor((incMap.account or 0) + 0.5) },
            { label = "代练订单",   val = math.floor((incMap.boost or 0) + 0.5) },
            { label = "比心连麦",   val = math.floor((incMap.companion or 0) + 0.5) },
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

return PhoneApps
