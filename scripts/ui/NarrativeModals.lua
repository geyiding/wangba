-- ============================================================================
-- NarrativeModals: 事件对话 / 7日金价行情与出金 / Ch3工作室 / Ch4盘店 / 日报 / 定价 / 结局
--   * 所有面板在初始化时一次性建树并挂载，切换仅通过 SetVisible + 刷新属性完成
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local Chapters = require("config/Chapters")
local Npcs = require("config/Npcs")
local Studio = require("phase1/Studio")
local PanDian = require("phase1/PanDian")
local Market = require("phase1/Market")
local CafeSim = require("phase2/CafeSim")
local Expansion = require("phase2/Expansion")
local Audio = require("core/AudioService")

local NarrativeModals = {}

local activeKind = nil
local overlays = {}
local evRefs, mktRefs, stuRefs, pdRefs, repRefs, prcRefs, endRefs = {}, {}, {}, {}, {}, {}, {}

local function closeAll()
    activeKind = nil
    for _, ov in pairs(overlays) do ov:SetVisible(false) end
end

local function makeShell(kind, titleText, widthVal, heightVal, bodyChildren, footerChildren, noBackdropClose)
    local titleLbl = UI.Label { text = titleText, fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", accent = "cyan", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); closeAll() end,
    }
    if noBackdropClose then closeBtn:SetVisible(false) end

    local allChildren = {
        UITheme.NineSlice { preset = "panel" },
        UI.Row { width = "100%", height = 32, alignItems = "center", gap = 8, children = { titleLbl, closeBtn } },
    }
    for _, ch in ipairs(bodyChildren) do allChildren[#allChildren + 1] = ch end
    if footerChildren and #footerChildren > 0 then
        allChildren[#allChildren + 1] = UI.Row { width = "100%", height = 38, gap = 8, children = footerChildren }
    end

    local ov = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdrop, justifyContent = "center", alignItems = "center",
        zIndex = 52,
        onClick = function() if not noBackdropClose then closeAll() end end,
        children = {
            UI.Panel {
                width = widthVal or "92%", maxWidth = 358, height = heightVal,
                padding = 12, gap = 8, flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = allChildren,
            },
        },
    }
    ov:SetVisible(false)
    overlays[kind] = ov
    return ov, titleLbl
end

-- ---------------------------------------------------------------------------
-- 1) 7 日金价走势 NanoVG 图表控件
-- ---------------------------------------------------------------------------
local MarketChart = UI.Widget:Extend("MarketChartWidget")
function MarketChart:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._history = { 1.18, 1.22, 1.15, 1.20, 1.28, 1.24, 1.25 }
end
function MarketChart:SetHistory(h)
    if type(h) == "table" and #h > 0 then self._history = h end
end
function MarketChart:Render(nvg)
    local l = self:GetAbsoluteLayout()
    UITheme.DrawNineSlice(nvg, "cell", l.x, l.y, l.w, l.h, nil, 1)
    local h = self._history
    local n = #h
    if n < 2 then return end
    local minP, maxP = 0.5, 2.3
    local padX, padY = 16, 16
    local cw, ch = l.w - padX * 2, l.h - padY * 2

    -- 网格辅助线
    for row = 0, 2 do
        local gy = l.y + padY + row * (ch * 0.5)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, l.x + padX, gy)
        nvgLineTo(nvg, l.x + l.w - padX, gy)
        nvgStrokeColor(nvg, nvgRGBA(88, 108, 158, 70))
        nvgStrokeWidth(nvg, 1)
        nvgStroke(nvg)
    end

    -- 折线
    nvgBeginPath(nvg)
    for i = 1, n do
        local x = l.x + padX + ((i - 1) / (n - 1)) * cw
        local y = l.y + padY + (1 - (h[i] - minP) / (maxP - minP)) * ch
        if i == 1 then nvgMoveTo(nvg, x, y) else nvgLineTo(nvg, x, y) end
    end
    nvgStrokeColor(nvg, nvgRGBA(82, 226, 216, 240))
    nvgStrokeWidth(nvg, 2.2)
    nvgStroke(nvg)

    -- 节点与价位标注
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 10)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_BOTTOM or 32))
    for i = 1, n do
        local x = l.x + padX + ((i - 1) / (n - 1)) * cw
        local y = l.y + padY + (1 - (h[i] - minP) / (maxP - minP)) * ch
        nvgBeginPath(nvg)
        nvgCircle(nvg, x, y, i == n and 4.5 or 3)
        nvgFillColor(nvg, i == n and nvgRGBA(255, 210, 96, 255) or nvgRGBA(82, 226, 216, 255))
        nvgFill(nvg)
        if i == 1 or i == n or i == 4 then
            nvgFillColor(nvg, nvgRGBA(240, 243, 255, 220))
            nvgText(nvg, x, y - 5, string.format("%.2f", h[i]))
        end
    end
end

-- ---------------------------------------------------------------------------
-- 2) 构建全部 Narrative 弹窗
-- ---------------------------------------------------------------------------
function NarrativeModals.BuildAll(onActionRefresh)
    local built = {}

    -- A. 事件/电话弹窗
    evRefs.portrait = UITheme.HDImage { src = "Textures/ui_hd/portraits/npc_mom.png", width = 76, height = 76 }
    evRefs.body = UI.Label { text = "", fontSize = 14, color = UITheme.C.text, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }
    evRefs.choices = {}
    local choiceBtns = {}
    for i = 1, 3 do
        choiceBtns[i] = UITheme.Button {
            text = "选项", width = "100%", height = 36, fontSize = 14,
            variant = (i == 1) and "gold" or ((i == 2) and "cyan" or "slate"),
            onClick = function()
                Audio.Play("wb_click")
                closeAll()
                GameEngine.ResolveEventChoice(i)
                if onActionRefresh then onActionRefresh() end
            end,
        }
        evRefs.choices[i] = choiceBtns[i]
    end
    local evOv, evTitle = makeShell("event", "突发事件", "92%", 390, {
        UI.Row {
            width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 10, alignItems = "flex-start",
            children = {
                UI.Panel {
                    width = 86, height = 86, padding = 4, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    justifyContent = "center", alignItems = "center",
                    children = { UITheme.NineSlice { preset = "cell" }, evRefs.portrait },
                },
                UI.Panel {
                    flexGrow = 1, flexBasis = 0, height = "100%", padding = 8, flexDirection = "column",
                    borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = {
                        UITheme.NineSlice { preset = "cell" },
                        UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { evRefs.body } },
                    },
                },
            },
        },
        UI.Column { width = "100%", gap = 6, children = choiceBtns },
    }, nil, true)
    evRefs.title = evTitle
    built[#built + 1] = evOv

    -- B. 7日金价行情与出金弹窗
    mktRefs.chart = MarketChart { width = "100%", height = 146 }
    mktRefs.info = UI.Label { text = "", fontSize = 12, color = UITheme.C.textSub, lineHeight = 1.36, width = "100%", whiteSpace = "normal" }
    mktRefs.btnPlat = UITheme.Button {
        text = "易金阁挂单(安全)", width = "100%", height = 36, fontSize = 13, variant = "cyan",
        onClick = function()
            if GameEngine.SellGold("plat") then closeAll(); if onActionRefresh then onActionRefresh() end end
        end,
    }
    mktRefs.btnAfter = UITheme.Button {
        text = "阿彪·先货后款", width = "100%", height = 36, fontSize = 13, variant = "gold",
        onClick = function()
            if GameEngine.SellGold("offline_after") then closeAll(); if onActionRefresh then onActionRefresh() end end
        end,
    }
    mktRefs.btnFirst = UITheme.Button {
        text = "阿彪·先款后货", width = "100%", height = 36, fontSize = 13, variant = "magenta",
        onClick = function()
            if GameEngine.SellGold("offline_first") then closeAll(); if onActionRefresh then onActionRefresh() end end
        end,
    }
    built[#built + 1] = makeShell("market", "7日金价走势 · 出金", "92%", 484, {
        mktRefs.chart,
        UI.Panel {
            width = "100%", height = 114, padding = 10, flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { mktRefs.info } },
            },
        },
        UI.Column { width = "100%", gap = 6, children = { mktRefs.btnPlat, mktRefs.btnAfter, mktRefs.btnFirst } },
    }, nil, false)

    -- C. Ch3 小工作室管理台
    stuRefs.summary = UI.Label { text = "", fontSize = 13, color = UITheme.C.cyan, lineHeight = 1.35, width = "100%", whiteSpace = "normal" }
    stuRefs.workers = {}
    local wRows = {}
    for i = 1, 4 do
        local nm = UI.Label { text = "空工位", fontSize = 12, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local st = UI.Label { text = "--", fontSize = 12, color = UITheme.C.gold, whiteSpace = "nowrap" }
        local row = UI.Panel {
            width = "100%", height = 34, paddingHorizontal = 8, flexDirection = "row", alignItems = "center", gap = 8,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "cell" }, nm, st },
        }
        stuRefs.workers[i] = { row = row, nm = nm, st = st }
        wRows[i] = row
    end
    stuRefs.buyPcBtn = UITheme.Button { text = "买二手机¥1500", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12, variant = "gold",
        onClick = function() Studio.BuyPC(GameEngine.state); NarrativeModals.RefreshStudio(); if onActionRefresh then onActionRefresh() end end }
    stuRefs.hireBtn = UITheme.Button { text = "雇挂壁哥¥100/日", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12, variant = "cyan",
        onClick = function() Studio.HireWorker(GameEngine.state); NarrativeModals.RefreshStudio(); if onActionRefresh then onActionRefresh() end end }
    stuRefs.feedBtn = UITheme.Button { text = "请加餐稳士气", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12, variant = "green",
        onClick = function() Studio.FeedWorkers(GameEngine.state); NarrativeModals.RefreshStudio(); if onActionRefresh then onActionRefresh() end end }
    stuRefs.spreadBtn = UITheme.Button { text = "分散号池¥300", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12, variant = "magenta",
        onClick = function() Studio.ToggleSpread(GameEngine.state); NarrativeModals.RefreshStudio(); if onActionRefresh then onActionRefresh() end end }
    built[#built + 1] = makeShell("studio", "Ch3 城中村工作室", "92%", 436, {
        UI.Panel {
            width = "100%", height = 84, padding = 8, flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { stuRefs.summary } },
            },
        },
        UI.Column { width = "100%", gap = 6, children = wRows },
        UI.Row { width = "100%", gap = 8, children = { stuRefs.buyPcBtn, stuRefs.hireBtn } },
        UI.Row { width = "100%", gap = 8, children = { stuRefs.feedBtn, stuRefs.spreadBtn } },
    }, nil, false)

    -- D. Ch4 盘店尽调与谈价台
    pdRefs.summary = UI.Label { text = "", fontSize = 13, color = UITheme.C.text, lineHeight = 1.35, width = "100%", whiteSpace = "normal" }
    pdRefs.invBtns = {}
    local invList = {}
    for i, inv in ipairs(PanDian.INVESTIGATIONS) do
        local b = UITheme.Button {
            text = inv.name, width = "100%", height = 34, fontSize = 12, variant = "slate",
            onClick = function()
                local ok, finding = PanDian.Investigate(GameEngine.state, inv.key)
                if ok and finding then pdRefs.findingText = finding end
                NarrativeModals.RefreshPanDian()
                if onActionRefresh then onActionRefresh() end
            end,
        }
        pdRefs.invBtns[i] = { cfg = inv, btn = b }
        invList[i] = b
    end
    pdRefs.btnInst = UITheme.Button {
        text = "首付分期盘下", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 13, variant = "gold",
        onClick = function()
            if GameEngine.CompletePanDian("installment") then
                closeAll()
                if onActionRefresh then onActionRefresh() end
            end
        end,
    }
    pdRefs.btnFull = UITheme.Button {
        text = "全款买断", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 13, variant = "cyan",
        onClick = function()
            if GameEngine.CompletePanDian("full") then
                closeAll()
                if onActionRefresh then onActionRefresh() end
            end
        end,
    }
    built[#built + 1] = makeShell("pandian", "Ch4 盘店尽调与谈价", "92%", 496, {
        UI.Row {
            width = "100%", height = 112, gap = 8,
            children = {
                UI.Panel {
                    width = 86, height = 112, padding = 4, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    justifyContent = "center", alignItems = "center",
                    children = { UITheme.NineSlice { preset = "cell" }, UITheme.HDImage { src = "Textures/ui_hd/portraits/npc_laowang.png", width = 76, height = 76 } },
                },
                UI.Panel {
                    flexGrow = 1, flexBasis = 0, height = 112, padding = 10, flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = {
                        UITheme.NineSlice { preset = "cell" },
                        UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { pdRefs.summary } },
                    },
                },
            },
        },
        UI.Label { text = "尽调老王的店（发现问题可压价）：", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, width = "100%" },
        UI.Column { width = "100%", gap = 6, children = invList },
    }, { pdRefs.btnFull, pdRefs.btnInst }, false)

    -- E. 二阶段每日营业日报
    repRefs.body = UI.Label { text = "", fontSize = 13, color = UITheme.C.text, lineHeight = 1.42, width = "100%", whiteSpace = "normal" }
    built[#built + 1] = makeShell("report", "今日营业日报", "92%", 420, {
        UI.Panel {
            width = "100%", flexGrow = 1, flexBasis = 0, padding = 10, flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { repRefs.body } },
            },
        },
    }, {
        UITheme.Button {
            text = "确认收账", variant = "gold", flexGrow = 1, flexBasis = 0, height = 38,
            onClick = function()
                local s = GameEngine.state
                if s and s.phase == 2 and s.p2.stage == "report" then
                    s.p2.stage = "prep"
                    s.p2.minute = 9 * 60
                    State.Bump(s)
                end
                closeAll()
                if onActionRefresh then onActionRefresh() end
            end,
        },
    }, false)

    -- F. 二阶段分区分时定价 + 经营政策弹窗
    prcRefs.rows = {}
    local priceZones = {
        { key = "hall",    name = "大厅机位" },
        { key = "esports", name = "电竞高刷区" },
        { key = "booth",   name = "私密包厢" },
    }
    local prcChildren = {}
    for i, pz in ipairs(priceZones) do
        local dayL = UI.Label { text = "¥5", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, width = 34, textAlign = "center" }
        local ngtL = UI.Label { text = "¥6", fontSize = 13, fontWeight = "bold", color = UITheme.C.cyan, width = 34, textAlign = "center" }
        local ovnL = UI.Label { text = "¥20", fontSize = 13, fontWeight = "bold", color = UITheme.C.green, width = 38, textAlign = "center" }
        prcRefs.rows[pz.key] = { dayL = dayL, ngtL = ngtL, ovnL = ovnL }

        local function stepBtn(txt, slot, delta)
            return UITheme.Button {
                text = txt, width = 26, height = 26, fontSize = 12, paddingHorizontal = 0,
                onClick = function()
                    CafeSim.AdjustPrice(GameEngine.state, pz.key, slot, delta)
                    NarrativeModals.RefreshPricing()
                    if onActionRefresh then onActionRefresh() end
                end,
            }
        end

        prcChildren[i] = UI.Panel {
            width = "100%", padding = 8, gap = 6, flexDirection = "column",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Label { text = pz.name, fontSize = 13, fontWeight = "bold", color = UITheme.C.text, width = "100%" },
                UI.Row {
                    width = "100%", alignItems = "center", justifyContent = "space-between",
                    children = {
                        UI.Label { text = "白天:", fontSize = 12, color = UITheme.C.textSub },
                        UI.Row { alignItems = "center", gap = 3, children = { stepBtn("-", "day", -1), dayL, stepBtn("+", "day", 1) } },
                        UI.Label { text = "夜晚:", fontSize = 12, color = UITheme.C.textSub },
                        UI.Row { alignItems = "center", gap = 3, children = { stepBtn("-", "night", -1), ngtL, stepBtn("+", "night", 1) } },
                    },
                },
                UI.Row {
                    width = "100%", alignItems = "center", gap = 6,
                    children = {
                        UI.Label { text = "包夜价(23-8点):", fontSize = 12, color = UITheme.C.textSub },
                        stepBtn("-", "overnight", -2), ovnL, stepBtn("+", "overnight", 2),
                    },
                },
            },
        }
    end
    prcRefs.policyLbl = UI.Label { text = "", fontSize = 12, color = UITheme.C.cyan, width = "100%", whiteSpace = "normal" }
    prcChildren[#prcChildren + 1] = prcRefs.policyLbl
    built[#built + 1] = makeShell("pricing", "分区分时定价与政策", "92%", 450, prcChildren, {
        UITheme.Button { text = "完成设置", variant = "gold", flexGrow = 1, flexBasis = 0, height = 38, onClick = function() closeAll() end },
    }, false)

    -- G. 结局 / 二周目弹窗
    endRefs.badge = UI.Label { text = "", fontSize = 13, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", textAlign = "center" }
    endRefs.body  = UI.Label { text = "", fontSize = 14, color = UITheme.C.text, lineHeight = 1.42, width = "100%", whiteSpace = "normal" }
    local endOv, endTitle = makeShell("ending", "传奇达成", "92%", 390, {
        endRefs.badge,
        UI.Panel {
            width = "100%", flexGrow = 1, flexBasis = 0, padding = 10, flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { endRefs.body } },
            },
        },
    }, {
        UITheme.Button {
            text = "无尽经营", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38,
            onClick = function()
                local s = GameEngine.state
                if s then s.ended = false; s.endlessMode = true; State.Bump(s) end
                closeAll()
                if onActionRefresh then onActionRefresh() end
            end,
        },
        UITheme.Button {
            text = "开启二周目", variant = "gold", flexGrow = 1.2, flexBasis = 0, height = 38,
            onClick = function()
                closeAll()
                GameEngine.ReturnToTitle()
                if onActionRefresh then onActionRefresh("title") end
            end,
        },
    }, true)
    endRefs.title = endTitle
    built[#built + 1] = endOv

    return built
end

function NarrativeModals.OpenEvent(ev)
    if not ev then return end
    closeAll()
    activeKind = "event"
    evRefs.title:SetText(ev.title or "突发事件")
    evRefs.portrait:SetSource("Textures/" .. (ev.portrait or "ui_hd/portraits/avatar_p1.png"))
    evRefs.body:SetText(ev.body or "")
    for i = 1, 3 do
        local ch = ev.choices and ev.choices[i]
        if ch then
            evRefs.choices[i]:SetVisible(true)
            evRefs.choices[i]:SetLabel(ch.label)
        else
            evRefs.choices[i]:SetVisible(false)
        end
    end
    overlays.event:SetVisible(true)
end

function NarrativeModals.OpenMarket()
    local s = GameEngine.state
    if not s then return end
    closeAll()
    activeKind = "market"
    mktRefs.chart:SetHistory(s.market.history)
    local rate, scam, firstOk = Market.AbiaoStats(s)
    local val = s.p1.gold * s.market.goldPrice
    local txt = string.format(
        "当前金价：¥%.2f/万（%s）\n仓库游戏币：%.1f万金（估值 ¥%.1f）\n易金阁：扣8%%手续费次日10点到账（丢手机不可用）\n阿彪先货：溢价%.0f%%即时拿钱（风险%.1f%%）\n阿彪先款：%s（需信誉≥30，当前%d）",
        s.market.goldPrice, s.market.trendLabel or "平稳",
        s.p1.gold, val, (rate - 1) * 100, scam * 100,
        firstOk and "已解锁(¥" .. string.format("%.1f", val * 1.05) .. ")" or "未解锁",
        math.floor(s.npcs.abiao.trust or 10)
    )
    mktRefs.info:SetText(txt)
    local empty = s.p1.gold < 0.5
    mktRefs.btnPlat:SetBtnDisabled(empty or (s.p1.phoneLostDays or 0) > 0)
    mktRefs.btnAfter:SetBtnDisabled(empty)
    mktRefs.btnFirst:SetBtnDisabled(empty or not firstOk)
    overlays.market:SetVisible(true)
end

function NarrativeModals.RefreshStudio()
    local s = GameEngine.state
    if not s then return end
    local st = s.studio
    local r = st.lastReport
    local rTxt = r and string.format("昨日结算：毛产¥%d - 工资¥%d - 水电¥%d = 净¥%d（%s）",
        math.floor(r.gross or 0), math.floor(r.wages or 0), math.floor(r.utility or 0), math.floor(r.net or 0), r.note)
        or "雇佣挂壁哥并配备二手机后，每日零点自动结算打金流水。"
    stuRefs.summary:SetText(string.format("二手主机：%d / %d 台  |  雇员：%d 人  |  分散号池：%s\n%s",
        math.floor(st.pcs or 0), Studio.MAX_PCS, #st.workers, st.spreadAccounts and "已开启(防封)" or "未开启", rTxt))
    for i = 1, 4 do
        local w = st.workers[i]
        local row = stuRefs.workers[i]
        if w then
            row.nm:SetText(w.name .. " (忠" .. math.floor(w.loyalty or 0) .. ")")
            row.st:SetText(string.format("精力%d · 心情%d", math.floor(w.energy or 0), math.floor(w.mood or 0)))
        else
            row.nm:SetText(i <= st.pcs and "空余工位（可招人）" or "未装机器")
            row.st:SetText("--")
        end
    end
    stuRefs.spreadBtn:SetLabel(st.spreadAccounts and "分散号池(已开)" or "分散号池¥300")
end

function NarrativeModals.OpenStudio()
    closeAll()
    activeKind = "studio"
    NarrativeModals.RefreshStudio()
    overlays.studio:SetVisible(true)
end

function NarrativeModals.RefreshPanDian()
    local s = GameEngine.state
    if not s then return end
    PanDian.RecomputeTerms(s)
    local pd = s.pandian
    local extra = pdRefs.findingText and ("\n线索：" .. pdRefs.findingText) or ""
    pdRefs.summary:SetText(string.format(
        "老王原开价：¥120,000（首付 ¥80,000）\n当前议价：全款 %s | 首付分期 %s（余款日利15%%偿还）\n老王信任：%d · 当前现金：%s%s",
        UITheme.FormatCash(pd.negotiatedPrice), UITheme.FormatCash(pd.negotiatedDown),
        math.floor(s.npcs.laowang.trust or 15), UITheme.FormatCash(s.cash), extra
    ))
    for _, item in ipairs(pdRefs.invBtns) do
        local done = pd.investigated[item.cfg.key]
        item.btn:SetLabel(done and ("✓ " .. item.cfg.name .. "（已探明）") or (item.cfg.name .. (item.cfg.cost > 0 and (" ¥" .. item.cfg.cost) or " (免费)")))
        item.btn:SetBtnDisabled(done)
    end
    pdRefs.btnInst:SetLabel("首付" .. UITheme.FormatCash(pd.negotiatedDown) .. "盘下")
    pdRefs.btnFull:SetLabel("全款" .. UITheme.FormatCash(pd.negotiatedPrice))
end

function NarrativeModals.OpenPanDian()
    closeAll()
    activeKind = "pandian"
    pdRefs.findingText = nil
    NarrativeModals.RefreshPanDian()
    overlays.pandian:SetVisible(true)
end

function NarrativeModals.OpenDailyReport(rep)
    local s = GameEngine.state
    if not s then return end
    rep = rep or s.p2.daily.lastReport
    if not rep then
        State.Toast("今日尚未打烊，营业结束后自动生成日报")
        return
    end
    closeAll()
    activeKind = "report"
    local txt = string.format(
        "【第 %d 天营业结算】\n" ..
        "机位收入：+¥%d  |  水吧收入：+¥%d\n" ..
        "其他/扩张收入：+¥%d  |  会员充值预收：¥%d\n" ..
        "总运营成本：-¥%d（含房租/工资/维修/分期）\n" ..
        "今日净利润：%s¥%d\n" ..
        "--------------------------\n" ..
        "接待客流：%d 人  |  嫌贵走掉：%d 人\n" ..
        "会员余额（负债）：¥%d\n" ..
        "老王盘店余债：¥%d\n" ..
        "店铺星级：%.2f★（%+.2f★）",
        rep.cafeDay or 1, rep.revSeat, rep.revBar, rep.revOther, rep.revRecharge,
        rep.totalCost, rep.netProfit >= 0 and "+" or "", rep.netProfit,
        rep.guests, rep.walkedAway, rep.memberLiability, rep.debtLeft, rep.rep, rep.repDelta or 0
    )
    repRefs.body:SetText(txt)
    overlays.report:SetVisible(true)
end

function NarrativeModals.RefreshPricing()
    local s = GameEngine.state
    if not s then return end
    for k, row in pairs(prcRefs.rows) do
        local p = s.p2.prices[k]
        row.dayL:SetText("¥" .. p.day)
        row.ngtL:SetText("¥" .. p.night)
        row.ovnL:SetText("¥" .. p.overnight)
    end
    local p2 = s.p2
    local tags = {}
    if p2.policyBrickFriendly then tags[#tags + 1] = "搬砖党之家(稳流)" end
    if p2.policyAbiaoDesk then tags[#tags + 1] = "阿彪收金点(+¥350/日)" end
    if p2.xiaoliuManager then tags[#tags + 1] = "小刘店长(防未成年)" end
    prcRefs.policyLbl:SetText("一阶段遗产政策：" .. (#tags > 0 and table.concat(tags, " · ") or "常规直营模式"))
end

function NarrativeModals.OpenPricing()
    closeAll()
    activeKind = "pricing"
    NarrativeModals.RefreshPricing()
    overlays.pricing:SetVisible(true)
end

function NarrativeModals.OpenEnding(ending)
    if not ending then return end
    closeAll()
    activeKind = "ending"
    local s = GameEngine.state
    endRefs.title:SetText(ending.title)
    endRefs.badge:SetText(ending.badge or "")
    local momInfo = (s and s.p1.totalSentMom >= 200) and "\n\n【家书回音】妈妈在城里看到你寄回去的钱和如今的模样，逢人就夸自家孩子出息了。" or ""
    endRefs.body:SetText(ending.desc .. "\n\n" .. ending.subtitle .. momInfo ..
        string.format("\n\n总历时：%d 天 | 最终资产：%s | 口碑：%.2f★",
            s and s.day or 1, UITheme.FormatCash(s and s.cash or 0), s and s.p2.reputation or 3.0))
    overlays.ending:SetVisible(true)
end

function NarrativeModals.Close()
    closeAll()
end

function NarrativeModals.IsOpen()
    return activeKind ~= nil
end

return NarrativeModals
