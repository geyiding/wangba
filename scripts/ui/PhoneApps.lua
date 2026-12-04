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
local Audio = require("core/AudioService")

local PhoneApps = {}

-- ---------------------------------------------------------------------------
-- 1. 手机主屏桌面（5 大功能 App 图标网格 + 后台状态条）
-- ---------------------------------------------------------------------------
function PhoneApps.BuildHome(getStateFn, callbacks)
    callbacks = callbacks or {}
    local r = { appCards = {} }

    r.dayTimeLbl = UI.Label { text = "第1天 · 18:00", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    r.walletLbl  = UI.Label { text = "现金 ¥68 · 卡 ¥0 · 仓 0.0万 · 精68", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }

    local topStatusCard = UI.Panel {
        width = "100%", height = 56, paddingHorizontal = 10, paddingVertical = 7, gap = 4, flexShrink = 0,
        flexDirection = "column", justifyContent = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UI.Row {
                width = "100%", alignItems = "center", justifyContent = "space-between", gap = 6,
                children = {
                    UI.Label { text = "智能机 · 极速网吧专网", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" },
                    r.dayTimeLbl,
                },
            },
            r.walletLbl,
        },
    }

    local appSpecs = {
        { id = "qq",     title = "企鹅 QQ",  icon = "Textures/ui_hd/icons/phone.png",    sub = "派单·私客·打手", hasDot = true,  accent = "cyan" },
        { id = "market", title = "行情出金", icon = "Textures/ui_hd/icons/nav_sell.png", sub = "汇价变现",        hasDot = false, accent = "gold" },
        { id = "xianyu", title = "闲鱼淘货", icon = "Textures/ui_hd/icons/market.png",   sub = "外设·倒卖",      hasDot = true,  accent = "cyan" },
        { id = "tieba",  title = "贴吧招单", icon = "Textures/ui_hd/icons/notice.png",   sub = "发帖引客·情报",  hasDot = true,  accent = "gold" },
        { id = "ledger", title = "收支账本", icon = "Textures/ui_hd/icons/checkin.png",  sub = "今日流水",        hasDot = false, accent = "green" },
    }

    local function makeAppTile(sp)
        local bg = UITheme.NineSlice { preset = "cell" }
        local dot = sp.hasDot and UITheme.RedDot { right = 5, top = 5, size = 10 } or nil
        if dot then dot:SetVisible(false) end
        local titleL = UI.Label {
            text = sp.title, fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text,
            width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
        }
        local subL = UI.Label {
            text = sp.sub, fontSize = 9, color = UITheme.C.cyan,
            width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
        }
        local tile
        tile = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 96, paddingHorizontal = 4, paddingVertical = 8, gap = 4,
            flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
            transition = "scale 0.1s easeOut",
            children = {
                bg,
                UITheme.HDImage { src = sp.icon, width = 36, height = 36 },
                titleL,
                subL,
                dot,
            },
            onPointerDown = function(_, w) w:SetStyle({ scale = 0.95 }) end,
            onPointerUp = function(_, w) w:SetStyle({ scale = 1.0 }) end,
            onPointerLeave = function(_, w) w:SetStyle({ scale = 1.0 }) end,
            onClick = function()
                Audio.Play("wb_click")
                if callbacks.onOpenApp then callbacks.onOpenApp(sp.id) end
            end,
        }
        r.appCards[sp.id] = { tile = tile, subL = subL, dot = dot }
        return tile
    end

    local row1 = UI.Row {
        width = "100%", height = 96, gap = 7, flexShrink = 0, overflow = "visible",
        children = { makeAppTile(appSpecs[1]), makeAppTile(appSpecs[2]), makeAppTile(appSpecs[3]) },
    }
    local row2 = UI.Row {
        width = "100%", height = 96, gap = 7, flexShrink = 0, overflow = "visible",
        children = { makeAppTile(appSpecs[4]), makeAppTile(appSpecs[5]) },
    }

    r.livePcLbl   = UI.Label { text = "电脑未开机 · 点底部「开机/看电脑」启动", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    r.crewInfoLbl = UI.Label { text = "我的订单 0/3 · 签约打手 0/6", fontSize = 10, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }

    local liveCard = UI.Panel {
        width = "100%", height = 74, paddingHorizontal = 10, paddingVertical = 7, gap = 3, flexShrink = 0,
        flexDirection = "column", justifyContent = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UI.Label { text = "当前后台挂机与业务概览（看手机不暂停电脑）", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.amber, width = "100%", whiteSpace = "nowrap", overflow = "hidden" },
            r.livePcLbl,
            r.crewInfoLbl,
        },
    }

    local closeBtn = UITheme.Button {
        text = "收起手机 ›", variant = "slate", width = "100%", height = 36, fontSize = 12, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onClose then callbacks.onClose() end
        end,
    }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 8, justifyContent = "space-between",
        children = {
            topStatusCard,
            UI.Column { width = "100%", gap = 8, flexShrink = 0, overflow = "visible", children = { row1, row2 } },
            liveCard,
            closeBtn,
        },
    }

    local function refresh()
        local s = getStateFn and getStateFn()
        if not s or not s.p1 then return end
        local p1 = s.p1
        Market.SyncGold(s)
        r.dayTimeLbl:SetText(string.format("第%d天 · %s", math.floor(s.day or 1), Clock.FormatTime(s.minute or 0)))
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
        if r.appCards.qq.dot then r.appCards.qq.dot:SetVisible(hasQq) end

        -- 2. 行情副标题
        local bestK, bestP = Market.GetBestCurrency(s)
        local totVal = Market.CalcValue(s, "all")
        if totVal >= 1 then
            r.appCards.market.subL:SetText(string.format("待出 ≈¥%.0f", totVal))
        else
            r.appCards.market.subL:SetText(string.format("%s ¥%.2f", Market.GetCurrencyName(bestK), bestP or 1.25))
        end

        -- 3. 闲鱼红点
        local br = p1.browser
        if r.appCards.xianyu.dot then r.appCards.xianyu.dot:SetVisible(br ~= nil and br.unreadOffers == true) end

        -- 4. 贴吧红点 + 状态
        local pbAlert = PrivateBoss and PrivateBoss.HasAlert and PrivateBoss.HasAlert(s)
        if r.appCards.tieba.dot then
            r.appCards.tieba.dot:SetVisible((br ~= nil and br.unreadIntel == true) or pbAlert == true)
        end
        if PrivateBoss and PrivateBoss.HasActivePost and PrivateBoss.HasActivePost(s) then
            r.appCards.tieba.subL:SetText("招单帖引流中")
        else
            r.appCards.tieba.subL:SetText("发帖引客·情报")
        end

        -- 5. 账本副标题
        State.EnsureDailyLedger(s)
        local snap = p1.dailyLedger or {}
        local netVal = math.floor((snap.income or 0) - (snap.expense or 0))
        r.appCards.ledger.subL:SetText(string.format("今日 %s¥%d", netVal >= 0 and "+" or "", netVal))

        -- 后台电脑与小队摘要
        local wins = p1.windows or {}
        if #wins > 0 then
            local aw = Work.GetActiveWindow(s)
            local elM, totM = Work.GetWindowProgress(aw)
            local g = Games.Get(aw and aw.key or p1.activity)
            r.livePcLbl:SetText(string.format("运行中(%d窗)：%s %d/%d分", #wins, g and g.short or "搬砖", elM, totM))
            r.livePcLbl:SetFontColor(UITheme.C.green)
        elseif p1.pcOnline then
            r.livePcLbl:SetText("已开机待命中 · 可切「看电脑」启动游戏")
            r.livePcLbl:SetFontColor(UITheme.C.cyan)
        else
            r.livePcLbl:SetText("当前未开机 · 可先点底部「开机」上机")
            r.livePcLbl:SetFontColor(UITheme.C.textSub)
        end
        local cr = Crew.Ensure(s)
        local accCnt = cr and #(cr.acceptedOrders or {}) or 0
        local memCnt = cr and #(cr.members or {}) or 0
        local payCnt = cr and #(cr.pendingPayouts or {}) or 0
        r.crewInfoLbl:SetText(string.format("我的订单 %d/3 · 打手 %d/6 · 待结薪 %d", accCnt, memCnt, payCnt))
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
