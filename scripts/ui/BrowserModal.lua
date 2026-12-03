-- ============================================================================
-- BrowserModal: 电脑内置【闲鱼淘货 + 我的货架 + 贴吧情报 + 桌边外设】+ 桌面轻抢修弹窗
--   * 严格遵循 minigame-ui-spec：无暗底内框通透大图、3x2 固定格网 + 底部定高左图右文详情底座
--   * 挂机不暂停：打开本窗口期间后台挂机/代练游戏进度条继续走，顶部实时显示挂机状态
--   * zIndex = 62 (主浏览器), alertOverlay zIndex = 69 (挂机桌面微抢修弹窗)
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Games = require("config/Games")
local Work = require("phase1/Work")
local Browser = require("phase1/Browser")
local Audio = require("core/AudioService")

local BrowserModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local alertOverlay_ = nil
local isOpen_ = false
local isAlertOpen_ = false

local activeTab_ = "xianyu"      -- "xianyu" | "inv" | "tieba" | "desk"
local filterMode_ = "all"        -- "all" | "periph" | "hw" (or tieba: "all" | "market" | "tip")
local curPage_ = 1
local selectedKey_ = nil         -- uid / slot / postId
local bidModeUid_ = nil          -- 我的货架展开买家出价的 uid
local currentAlert_ = nil

local refs = {
    liveBadgeLbl = nil,
    cashLbl = nil,
    enLbl = nil,
    tabBtns = {},
    tabDots = {},
    filterBtns = {},
    subRightBtn = nil,
    subRightLbl = nil,
    gridStage = nil,
    tiebaStage = nil,
    cells = {},
    pagePrevBtn = nil,
    pageLbl = nil,
    pageNextBtn = nil,
    tiebaCards = {},
    detImg = nil,
    detBadge = nil,
    detTitle = nil,
    detPrice = nil,
    detDesc = nil,
    detStat = nil,
    actRows = {},
    -- 闲鱼按钮
    btnProbe = nil,
    btnCut15 = nil,
    btnCut32 = nil,
    btnBuy = nil,
    btnRefreshBottom = nil,
    -- 货架按钮
    btnInspectOrRefurb = nil,
    btnSellMode = nil,
    btnEquip = nil,
    invHintLbl = nil,
    -- 出价按钮
    btnBid1 = nil,
    btnBid2 = nil,
    btnBidBack = nil,
    -- 贴吧按钮
    btnVerify = nil,
    btnAdopt = nil,
    tiebaHintLbl = nil,
    -- 桌边外设按钮
    btnUnequip = nil,
    btnGoBuy = nil,
    deskHintLbl = nil,
    -- 桌面抢修预警弹窗
    alertTitle = nil,
    alertSub = nil,
    procBox = nil,
    procRows = {},
    scamBox = nil,
    scamBtns = {},
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function notifyDirty()
    if callbacksRef.onAction then callbacksRef.onAction() end
end

local function getRng()
    if callbacksRef and callbacksRef.getRng then
        local r = callbacksRef.getRng()
        if r then return r end
    end
    return _G.__WANGBA and _G.__WANGBA.GameEngine and _G.__WANGBA.GameEngine.rng or nil
end

local SoftRadialGlow = UI.Widget:Extend("BrowserSoftRadialGlow")
function SoftRadialGlow:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._color = props.color or { 80, 220, 255 }
end
function SoftRadialGlow:SetColor(col)
    if col then self._color = col end
end
function SoftRadialGlow:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local cx, cy = l.x + l.w * 0.5, l.y + l.h * 0.48
    local r = math.min(l.w, l.h) * 0.48
    local c = self._color or { 80, 220, 255 }
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, r)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, 2, r,
        nvgRGBA(c[1], c[2], c[3], 82), nvgRGBA(c[1], c[2], c[3], 0)))
    nvgFill(nvg)
end

local function buildAlertOverlay()
    refs.alertTitle = UI.Label {
        text = "任务管理器 · 后台卡顿预警", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local alertCloseBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 28, fontSize = 14, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            isAlertOpen_ = false
            currentAlert_ = nil
            if alertOverlay_ then alertOverlay_:SetVisible(false) end
        end,
    }
    refs.alertSub = UI.Label {
        text = "", fontSize = 11.5, color = UITheme.C.textSub, width = "100%",
        whiteSpace = "normal", lineHeight = 1.35,
    }

    local procNodes = {}
    for i = 1, 4 do
        local nameL = UI.Label { text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local descL = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local cpuL = UI.Label { text = "0%", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan, width = 54, textAlign = "right", whiteSpace = "nowrap", flexShrink = 0 }
        local killBtn = UITheme.Button {
            text = "结束", variant = "danger", width = 58, height = 28, fontSize = 11, paddingHorizontal = 4, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local pr = currentAlert_ and currentAlert_.procs and currentAlert_.procs[i]
                if not s or not pr then return end
                Browser.ResolveDeskAlert(s, currentAlert_, pr.id)
                isAlertOpen_ = false
                currentAlert_ = nil
                if alertOverlay_ then alertOverlay_:SetVisible(false) end
                notifyDirty()
                if isOpen_ then BrowserModal.Refresh() end
            end,
        }
        local rowP = UI.Panel {
            width = "100%", height = 44, paddingHorizontal = 8, paddingVertical = 4, gap = 6,
            flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1, children = { nameL, descL } },
                cpuL,
                killBtn,
            },
        }
        refs.procRows[i] = { panel = rowP, nameL = nameL, descL = descL, cpuL = cpuL, btn = killBtn }
        procNodes[i] = rowP
    end
    refs.procBox = UI.Column { width = "100%", gap = 6, children = procNodes }

    local scamBtns = {}
    for i = 1, 2 do
        local b = UITheme.Button {
            text = "选项", variant = (i == 1) and "green" or "danger",
            flexGrow = 1, flexBasis = 0, height = 38, fontSize = 12, paddingHorizontal = 6,
            onClick = function()
                local s = stateRef and stateRef()
                local ch = currentAlert_ and currentAlert_.choices and currentAlert_.choices[i]
                if not s or not ch then return end
                Browser.ResolveDeskAlert(s, currentAlert_, ch.id)
                isAlertOpen_ = false
                currentAlert_ = nil
                if alertOverlay_ then alertOverlay_:SetVisible(false) end
                notifyDirty()
                if isOpen_ then BrowserModal.Refresh() end
            end,
        }
        refs.scamBtns[i] = b
        scamBtns[i] = b
    end
    refs.scamBox = UI.Row { width = "100%", gap = 8, children = scamBtns }

    alertOverlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 69, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function() end,
        children = {
            UI.Panel {
                width = "90%", maxWidth = 344, padding = 12, gap = 8,
                flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    UI.Row { width = "100%", height = 28, gap = 6, alignItems = "center", children = { refs.alertTitle, alertCloseBtn } },
                    UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider },
                    refs.alertSub,
                    refs.procBox,
                    refs.scamBox,
                },
            },
        },
    }
    alertOverlay_:SetVisible(false)
    return alertOverlay_
end

function BrowserModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    callbacksRef = callbacks or {}
    if cache and cache.GetResource then
        for _, item in ipairs(Browser.CATALOG or {}) do
            if item.icon then pcall(function() cache:GetResource("Texture2D", UITheme.ResolvePath(item.icon)) end) end
        end
    end

    local titleIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/nav_work.png", width = 18, height = 18, flexShrink = 0 }
    local titleLbl = UI.Label {
        text = "闲鱼 · 贴吧", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold,
        flexShrink = 0, whiteSpace = "nowrap",
    }
    refs.liveBadgeLbl = UI.Label {
        text = "待机中", fontSize = 10, fontWeight = "bold", color = UITheme.C.green,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local livePill = UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, height = 24, paddingHorizontal = 7, gap = 4,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "pill", accent = "green" },
            UI.Panel { width = 6, height = 6, borderRadius = 3, backgroundColor = UITheme.C.green, flexShrink = 0 },
            refs.liveBadgeLbl,
        },
    }
    refs.cashLbl = UI.Label { text = "¥0", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap", flexShrink = 0 }
    refs.enLbl = UI.Label { text = "精100", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 28, fontSize = 15, paddingHorizontal = 0, flexShrink = 0,
        onClick = function() Audio.Play("wb_click"); BrowserModal.Close() end,
    }
    local headerRow = UI.Row {
        width = "100%", height = 28, flexShrink = 0, gap = 5, alignItems = "center",
        children = { titleIcon, titleLbl, livePill, refs.cashLbl, refs.enLbl, closeBtn },
    }

    -- 4 个平级主标签：闲鱼淘货 / 我的货架 / 贴吧情报 / 桌边外设
    local tabSpecs = {
        { id = "xianyu", label = "闲鱼淘货", hasDot = true },
        { id = "inv",    label = "我的货架", hasDot = false },
        { id = "tieba",  label = "贴吧情报", hasDot = true },
        { id = "desk",   label = "桌边外设", hasDot = false },
    }
    local tabNodes = {}
    for i, sp in ipairs(tabSpecs) do
        local b = UITheme.Button {
            text = sp.label, variant = (i == 1) and "cyan" or "slate",
            width = "100%", height = 30, fontSize = 11, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                activeTab_ = sp.id
                filterMode_ = "all"
                curPage_ = 1
                selectedKey_ = nil
                bidModeUid_ = nil
                local s = stateRef and stateRef()
                if s then Browser.MarkTabRead(s, sp.id) end
                notifyDirty()
                BrowserModal.Refresh()
            end,
        }
        local dot = sp.hasDot and UITheme.RedDot { right = 2, top = 2, size = 10 } or nil
        if dot then dot:SetVisible(false) end
        refs.tabBtns[sp.id] = b
        refs.tabDots[sp.id] = dot
        local kids = dot and { b, dot } or { b }
        tabNodes[i] = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 30,
            borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
            children = kids,
        }
    end
    local tabRow = UI.Row { width = "100%", height = 30, flexShrink = 0, gap = 5, children = tabNodes }

    -- 分类筛选条 + 右侧刷新/总效统计 (height = 26)
    local filterNodes = {}
    for fi = 1, 3 do
        local fb = UITheme.Button {
            text = "全部", variant = (fi == 1) and "gold" or "slate",
            width = 56, height = 24, fontSize = 10.5, paddingHorizontal = 4, flexShrink = 0,
            onClick = function()
                Audio.Play("wb_click")
                if activeTab_ == "tieba" then
                    filterMode_ = (fi == 1) and "all" or ((fi == 2) and "market" or "tip")
                else
                    filterMode_ = (fi == 1) and "all" or ((fi == 2) and "periph" or "hw")
                end
                curPage_ = 1
                selectedKey_ = nil
                BrowserModal.Refresh()
            end,
        }
        refs.filterBtns[fi] = fb
        filterNodes[fi] = fb
    end
    refs.subRightLbl = UI.Label {
        text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.subRightBtn = UITheme.Button {
        text = "换一批 ¥5", variant = "cyan", width = 82, height = 24, fontSize = 10.5, paddingHorizontal = 4, flexShrink = 0,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            Browser.RefreshOffers(s, getRng(), true, true)
            selectedKey_ = nil
            curPage_ = 1
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    local subRow = UI.Row {
        width = "100%", height = 26, flexShrink = 0, gap = 5, alignItems = "center",
        children = { filterNodes[1], filterNodes[2], filterNodes[3], refs.subRightLbl, refs.subRightBtn },
    }

    -- 主展示舞台 (height = 270 FIXED)：3×2 通透大图网格 + 翻页条 / 贴吧3卡情报流
    local gridRows = {}
    for r = 1, 2 do
        local rowKids = {}
        for c = 1, 3 do
            local idx = (r - 1) * 3 + c
            local bg = UITheme.NineSlice { preset = "cell" }
            local glow = SoftRadialGlow { color = { 80, 220, 255 } }
            local img = UITheme.HDImage { src = "Textures/ui_hd/gear/gear_keyboard.png", width = 62, height = 62 }
            local tagL = UI.Label {
                text = "外设", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.cyan,
                whiteSpace = "nowrap",
            }
            local tagPill = UI.Panel {
                position = "absolute", left = 4, top = 4, height = 14, paddingHorizontal = 4,
                justifyContent = "center", alignItems = "center", borderRadius = 3,
                backgroundColor = { 10, 18, 36, 220 },
                children = { tagL },
            }
            local stateL = UI.Label {
                text = "未验", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.textSub,
                whiteSpace = "nowrap",
            }
            local statePill = UI.Panel {
                position = "absolute", right = 4, top = 4, height = 14, paddingHorizontal = 4,
                justifyContent = "center", alignItems = "center", borderRadius = 3,
                backgroundColor = { 10, 18, 36, 220 },
                children = { stateL },
            }
            local nameL = UI.Label {
                text = "", fontSize = 10, fontWeight = "bold", color = UITheme.C.text,
                width = "100%", height = 14, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
            }
            local priceL = UI.Label {
                text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold,
                width = "100%", height = 14, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
            }
            local nameplate = UI.Panel {
                width = "100%", height = 31, paddingHorizontal = 3, paddingVertical = 1,
                flexDirection = "column", justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, nameL, priceL },
            }
            local cell = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 118, padding = 4,
                flexDirection = "column", alignItems = "center", justifyContent = "space-between",
                borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
                children = {
                    bg,
                    UI.Panel {
                        width = "100%", height = 74, justifyContent = "center", alignItems = "center",
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = { glow, img },
                    },
                    tagPill,
                    statePill,
                    nameplate,
                },
                onClick = function()
                    local cellData = refs.cells[idx] and refs.cells[idx]._data
                    if not cellData then return end
                    Audio.Play("wb_click")
                    selectedKey_ = cellData.selectKey
                    bidModeUid_ = nil
                    BrowserModal.Refresh()
                end,
            }
            refs.cells[idx] = {
                panel = cell, bg = bg, glow = glow, img = img,
                tagPill = tagPill, tagL = tagL, statePill = statePill, stateL = stateL,
                nameplate = nameplate, nameL = nameL, priceL = priceL, _data = nil,
            }
            rowKids[c] = cell
        end
        gridRows[r] = UI.Row { width = "100%", height = 118, gap = 6, children = rowKids }
    end

    refs.pagePrevBtn = UITheme.Button {
        text = "◀ 上页", variant = "slate", width = 68, height = 22, fontSize = 10, paddingHorizontal = 4,
        onClick = function()
            if curPage_ > 1 then
                Audio.Play("wb_click")
                curPage_ = curPage_ - 1
                selectedKey_ = nil
                BrowserModal.Refresh()
            end
        end,
    }
    refs.pageLbl = UI.Label {
        text = "1/1 页", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.textSub,
        flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "center", whiteSpace = "nowrap",
    }
    refs.pageNextBtn = UITheme.Button {
        text = "下页 ▶", variant = "slate", width = 68, height = 22, fontSize = 10, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            curPage_ = curPage_ + 1
            selectedKey_ = nil
            BrowserModal.Refresh()
        end,
    }
    local pageRow = UI.Row {
        width = "100%", height = 22, gap = 6, alignItems = "center",
        children = { refs.pagePrevBtn, refs.pageLbl, refs.pageNextBtn },
    }
    refs.gridStage = UI.Column {
        width = "100%", height = 270, flexShrink = 0, gap = 6,
        children = { gridRows[1], gridRows[2], pageRow },
    }

    -- 贴吧 3 张等高情报卡片 (3*84 + 2*6 = 264)
    local tbNodes = {}
    for ti = 1, 3 do
        local bg = UITheme.NineSlice { preset = "cell" }
        local boardL = UI.Label { text = "行情吧", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        local boardPill = UI.Panel {
            height = 18, paddingHorizontal = 6, justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent, flexShrink = 0,
            children = { UITheme.NineSlice { preset = "pill", accent = "cyan" }, boardL },
        }
        local titleL = UI.Label {
            text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold,
            flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
        local stL = UI.Label { text = "待查", fontSize = 10, fontWeight = "bold", color = UITheme.C.amber, whiteSpace = "nowrap", flexShrink = 0 }
        local bodyL = UI.Label {
            text = "", fontSize = 11, color = UITheme.C.textSub, width = "100%", height = 42,
            lineHeight = 1.32, whiteSpace = "normal", overflow = "hidden",
        }
        local card = UI.Panel {
            width = "100%", height = 84, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 7, gap = 4,
            flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
            children = {
                bg,
                UI.Row { width = "100%", height = 20, gap = 6, alignItems = "center", children = { boardPill, titleL, stL } },
                bodyL,
            },
            onClick = function()
                local td = refs.tiebaCards[ti] and refs.tiebaCards[ti]._data
                if not td then return end
                Audio.Play("wb_click")
                selectedKey_ = td.id
                BrowserModal.Refresh()
            end,
        }
        refs.tiebaCards[ti] = { panel = card, bg = bg, boardL = boardL, titleL = titleL, stL = stL, bodyL = bodyL, _data = nil }
        tbNodes[ti] = card
    end
    refs.tiebaStage = UI.Column {
        width = "100%", height = 270, flexShrink = 0, gap = 6,
        children = tbNodes,
    }

    -- 底部定高左图右文详情底座 (height = 166 FIXED, 0 滚动同屏收净)
    refs.detImg = UITheme.HDImage { src = "Textures/ui_hd/gear/gear_keyboard.png", width = 72, height = 72 }
    refs.detBadge = UI.Label {
        text = "待验机", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    local leftPreview = UI.Column {
        width = 86, height = "100%", flexShrink = 0, alignItems = "center", justifyContent = "center", gap = 6,
        children = {
            UI.Panel {
                width = 82, height = 86, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { SoftRadialGlow { color = { 80, 220, 255 } }, refs.detImg },
            },
            UI.Panel {
                width = "100%", height = 22, paddingHorizontal = 4, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, refs.detBadge },
            },
        },
    }

    refs.detTitle = UI.Label {
        text = "暂未选中", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.detPrice = UI.Label {
        text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    refs.detDesc = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 38,
        lineHeight = 1.28, whiteSpace = "normal", overflow = "hidden",
    }
    refs.detStat = UI.Label {
        text = "", fontSize = 10, fontWeight = "bold", color = UITheme.C.green,
        width = "100%", height = 16, whiteSpace = "nowrap", overflow = "hidden",
    }

    -- 动作行组（全部预先建好、按状态切换显示，绝不动态建控件）
    refs.btnProbe = UITheme.Button {
        text = "盘道 2精", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            Browser.ProbeOffer(s, selectedKey_)
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnCut15 = UITheme.Button {
        text = "小刀15%", variant = "slate", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            Browser.HaggleOffer(s, selectedKey_, "cut15", getRng())
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnCut32 = UITheme.Button {
        text = "狠砍32%", variant = "danger", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            Browser.HaggleOffer(s, selectedKey_, "cut32", getRng())
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnBuy = UITheme.Button {
        text = "拍下", variant = "gold", flexGrow = 1.4, flexBasis = 0, height = 28, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            local ok = Browser.BuyOffer(s, selectedKey_)
            if ok then selectedKey_ = nil end
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnRefreshBottom = UITheme.Button {
        text = "换一批 ¥5", variant = "slate", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            Browser.RefreshOffers(s, getRng(), true, true)
            selectedKey_ = nil
            curPage_ = 1
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.actRows.xianyu = UI.Column {
        width = "100%", height = 64, gap = 3,
        children = {
            UI.Row { width = "100%", height = 28, gap = 4, children = { refs.btnProbe, refs.btnCut15, refs.btnCut32 } },
            UI.Row { width = "100%", height = 28, gap = 4, children = { refs.btnBuy, refs.btnRefreshBottom } },
        },
    }

    -- 货架操作行
    refs.btnInspectOrRefurb = UITheme.Button {
        text = "清灰翻新", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            local br = Browser.Ensure(s)
            local inv = nil
            for _, it in ipairs(br.inventory or {}) do
                if it.uid == selectedKey_ then inv = it; break end
            end
            if not inv then return end
            if not inv.inspected then
                Browser.InspectInventory(s, inv.uid)
            else
                Browser.RefurbishItem(s, inv.uid)
            end
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnSellMode = UITheme.Button {
        text = "上架卖", variant = "gold", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            Browser.GenerateBids(s, selectedKey_, getRng())
            bidModeUid_ = selectedKey_
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnEquip = UITheme.Button {
        text = "装上桌", variant = "green", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            local ok = Browser.EquipPeripheral(s, selectedKey_)
            if ok then selectedKey_ = nil end
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.invHintLbl = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textDim, width = "100%", height = 22, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.actRows.inv = UI.Column {
        width = "100%", height = 64, gap = 3, justifyContent = "space-between",
        children = {
            UI.Row { width = "100%", height = 28, gap = 4, children = { refs.btnInspectOrRefurb, refs.btnEquip, refs.btnSellMode } },
            refs.invHintLbl,
        },
    }

    -- 买家出价选择行
    refs.btnBid1 = UITheme.Button {
        text = "痛快哥", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 3,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not bidModeUid_ then return end
            Browser.AcceptBid(s, bidModeUid_, 1)
            bidModeUid_ = nil
            selectedKey_ = nil
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnBid2 = UITheme.Button {
        text = "高价客", variant = "gold", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 3,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not bidModeUid_ then return end
            Browser.AcceptBid(s, bidModeUid_, 2)
            bidModeUid_ = nil
            selectedKey_ = nil
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnBidBack = UITheme.Button {
        text = "暂不卖 · 返回", variant = "slate", width = "100%", height = 28, fontSize = 10.5, paddingHorizontal = 6,
        onClick = function() Audio.Play("wb_click"); bidModeUid_ = nil; BrowserModal.Refresh() end,
    }
    refs.actRows.bids = UI.Column {
        width = "100%", height = 64, gap = 3,
        children = {
            UI.Row { width = "100%", height = 28, gap = 4, children = { refs.btnBid1, refs.btnBid2 } },
            refs.btnBidBack,
        },
    }

    -- 贴吧操作行
    refs.btnVerify = UITheme.Button {
        text = "查发帖 2精", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            Browser.VerifyIntel(s, selectedKey_)
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnAdopt = UITheme.Button {
        text = "采纳情报", variant = "gold", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            Browser.AdoptIntel(s, selectedKey_)
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.tiebaHintLbl = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textDim, width = "100%", height = 22, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.actRows.tieba = UI.Column {
        width = "100%", height = 64, gap = 3, justifyContent = "space-between",
        children = {
            UI.Row { width = "100%", height = 28, gap = 6, children = { refs.btnVerify, refs.btnAdopt } },
            refs.tiebaHintLbl,
        },
    }

    -- 桌边外设操作行
    refs.btnUnequip = UITheme.Button {
        text = "卸下回货架", variant = "slate", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            Browser.UnequipPeripheral(s, selectedKey_)
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnGoBuy = UITheme.Button {
        text = "去闲鱼淘", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            activeTab_ = "xianyu"
            filterMode_ = "periph"
            curPage_ = 1
            selectedKey_ = nil
            BrowserModal.Refresh()
        end,
    }
    refs.deskHintLbl = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textDim, width = "100%", height = 22, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.actRows.desk = UI.Column {
        width = "100%", height = 64, gap = 3, justifyContent = "space-between",
        children = {
            UI.Row { width = "100%", height = 28, gap = 6, children = { refs.btnUnequip, refs.btnGoBuy } },
            refs.deskHintLbl,
        },
    }

    local detailDock = UI.Panel {
        width = "100%", height = 172, flexShrink = 0, padding = 8, gap = 8,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            leftPreview,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", justifyContent = "space-between", gap = 2,
                children = {
                    UI.Row { width = "100%", height = 18, gap = 6, alignItems = "center", children = { refs.detTitle, refs.detPrice } },
                    refs.detDesc,
                    refs.detStat,
                    refs.actRows.xianyu,
                    refs.actRows.inv,
                    refs.actRows.bids,
                    refs.actRows.tieba,
                    refs.actRows.desk,
                },
            },
        },
    }

    local card = UI.Panel {
        width = "95%", maxWidth = 374, height = 576, padding = 10, gap = 6,
        flexDirection = "column", flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            headerRow,
            tabRow,
            subRow,
            refs.gridStage,
            refs.tiebaStage,
            detailDock,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 62, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function() BrowserModal.Close() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    setVis(refs.tiebaStage, false)
    setVis(refs.actRows.inv, false)
    setVis(refs.actRows.bids, false)
    setVis(refs.actRows.tieba, false)
    setVis(refs.actRows.desk, false)

    buildAlertOverlay()
    return { overlay_, alertOverlay_ }
end

function BrowserModal.Open(tabId)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    Browser.Ensure(s)
    local rng = getRng()
    if #(s.p1.browser.offers or {}) == 0 then
        Browser.RefreshOffers(s, rng, true, false)
    end
    if #(s.p1.browser.intel or {}) == 0 then
        Browser.RefreshIntel(s, rng, true)
    end
    activeTab_ = tabId or activeTab_ or "xianyu"
    filterMode_ = "all"
    curPage_ = 1
    selectedKey_ = nil
    bidModeUid_ = nil
    Browser.MarkTabRead(s, activeTab_)
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    BrowserModal.Refresh()
    notifyDirty()
end

function BrowserModal.Close()
    isOpen_ = false
    bidModeUid_ = nil
    if overlay_ then overlay_:SetVisible(false) end
end

function BrowserModal.IsOpen()
    return isOpen_
end

function BrowserModal.IsAlertOpen()
    return isAlertOpen_
end

function BrowserModal.OpenDeskAlert(alert)
    if not alert or not alertOverlay_ then return end
    currentAlert_ = alert
    isAlertOpen_ = true
    refs.alertTitle:SetText(alert.title or "桌面预警")
    refs.alertSub:SetText(alert.subtitle or "")
    if alert.kind == "taskmgr" then
        setVis(refs.procBox, true)
        setVis(refs.scamBox, false)
        for i = 1, 4 do
            local pr = alert.procs and alert.procs[i]
            local row = refs.procRows[i]
            if pr and row then
                setVis(row.panel, true)
                row.nameL:SetText(pr.name or "")
                row.descL:SetText(pr.desc or "")
                row.cpuL:SetText(string.format("%d%% CPU", pr.cpu or 0))
                row.cpuL:SetFontColor((pr.cpu or 0) >= 80 and UITheme.C.red or UITheme.C.cyan)
            elseif row then
                setVis(row.panel, false)
            end
        end
    else
        setVis(refs.procBox, false)
        setVis(refs.scamBox, true)
        for i = 1, 2 do
            local ch = alert.choices and alert.choices[i]
            if refs.scamBtns[i] and ch then
                refs.scamBtns[i]:SetLabel(ch.label or "确定")
            end
        end
    end
    alertOverlay_:SetVisible(true)
end

function BrowserModal.CloseAlert()
    isAlertOpen_ = false
    currentAlert_ = nil
    if alertOverlay_ then alertOverlay_:SetVisible(false) end
end

local function showOnlyActionRow(kind)
    for k, box in pairs(refs.actRows) do
        setVis(box, k == kind)
    end
end

local function populateGrid(entries, emptyName)
    local total = #entries
    local maxPage = math.max(1, math.ceil(total / 6))
    if curPage_ > maxPage then curPage_ = maxPage end
    if curPage_ < 1 then curPage_ = 1 end

    -- 若当前未选中或选中已不在筛选集内，自动选中当前页第 1 项（防底部留空）
    local firstKey = nil
    local foundSel = false
    local startIdx = (curPage_ - 1) * 6 + 1
    for slotIdx = 1, 6 do
        local e = entries[startIdx + slotIdx - 1]
        if e then
            if not firstKey then firstKey = e.selectKey end
            if e.selectKey == selectedKey_ then foundSel = true end
        end
    end
    if not foundSel then selectedKey_ = firstKey end

    local selEntry = nil
    for slotIdx = 1, 6 do
        local cell = refs.cells[slotIdx]
        local e = entries[startIdx + slotIdx - 1]
        if e then
            cell._data = e
            setVis(cell.panel, true)
            cell.img:SetVisible(true)
            cell.glow:SetVisible(true)
            cell.tagPill:SetVisible(true)
            cell.statePill:SetVisible(true)
            if cell.nameplate then cell.nameplate:SetVisible(true) end
            local isSel = (e.selectKey == selectedKey_)
            if isSel then selEntry = e end
            cell.bg:SetPreset(isSel and "cell_sel" or "cell")
            cell.glow:SetColor(isSel and { 255, 206, 80 } or (e.glowCol or { 80, 220, 255 }))
            cell.img:SetSource(e.icon or "Textures/ui_hd/gear/gear_keyboard.png", e.alpha or 1.0)
            cell.tagL:SetText(e.tagText or "数码")
            cell.tagL:SetFontColor(e.tagCol or UITheme.C.cyan)
            cell.stateL:SetText(e.stateText or "")
            cell.stateL:SetFontColor(e.stateCol or UITheme.C.textSub)
            cell.nameL:SetText(e.shortName or "")
            cell.priceL:SetText(e.priceText or "")
            cell.priceL:SetFontColor(e.priceCol or UITheme.C.gold)
        else
            cell._data = nil
            cell.bg:SetPreset("cell", nil, 0.12)
            cell.img:SetVisible(false)
            cell.glow:SetVisible(false)
            cell.tagPill:SetVisible(false)
            cell.statePill:SetVisible(false)
            if cell.nameplate then cell.nameplate:SetVisible(slotIdx == 1 and total == 0) end
            cell.nameL:SetText(slotIdx == 1 and total == 0 and (emptyName or "暂无") or "")
            cell.priceL:SetText("")
            setVis(cell.panel, true)
        end
    end

    refs.pagePrevBtn:SetBtnDisabled(curPage_ <= 1)
    refs.pageNextBtn:SetBtnDisabled(curPage_ >= maxPage)
    refs.pageLbl:SetText(string.format("%d/%d 页 · 共 %d 件", curPage_, maxPage, total))
    return selEntry
end

function BrowserModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    local br = Browser.Ensure(s)
    local p1 = s.p1

    -- 顶栏：挂机状态 + 现金 + 精力
    local aw = Work.GetActiveWindow(s)
    if aw then
        local wg = Games.Get(aw.key)
        local _, _, ratio = Work.GetWindowProgress(aw)
        refs.liveBadgeLbl:SetText(string.format("挂机中·%s %d%%", wg.short, math.floor(ratio * 100 + 0.5)))
        refs.liveBadgeLbl:SetFontColor(UITheme.C.green)
    elseif p1.pcOnline then
        refs.liveBadgeLbl:SetText("已开机 · 待命")
        refs.liveBadgeLbl:SetFontColor(UITheme.C.cyan)
    else
        refs.liveBadgeLbl:SetText("未上机浏览")
        refs.liveBadgeLbl:SetFontColor(UITheme.C.textSub)
    end
    refs.cashLbl:SetText(string.format("¥%.0f", s.cash or 0))
    refs.enLbl:SetText(string.format("精%.0f", (p1.st and p1.st.en) or 0))

    -- 4 个主标签高亮与红点
    for id, btn in pairs(refs.tabBtns) do
        btn:SetVariant((id == activeTab_) and "cyan" or "slate")
    end
    if refs.tabDots.xianyu then refs.tabDots.xianyu:SetVisible(br.unreadOffers == true and activeTab_ ~= "xianyu") end
    if refs.tabDots.tieba then refs.tabDots.tieba:SetVisible(br.unreadIntel == true and activeTab_ ~= "tieba") end

    local isTieba = (activeTab_ == "tieba")
    setVis(refs.gridStage, not isTieba)
    setVis(refs.tiebaStage, isTieba)

    -- SubRow 筛选条动态同步
    if activeTab_ == "desk" then
        for i = 1, 3 do setVis(refs.filterBtns[i], false) end
        setVis(refs.subRightBtn, false)
        setVis(refs.subRightLbl, true)
        local pb = Browser.GetPeripheralBonuses(s)
        refs.subRightLbl:SetText(string.format("仅外设可上桌 · 总效率+%.1f%%（%d/5槽）", (pb.effBonus or 0) * 100, pb.equippedCount))
        refs.subRightLbl:SetFontColor(UITheme.C.gold)
    elseif activeTab_ == "tieba" then
        local tLabels = { "全部", "行情风向", "捡漏避坑" }
        local tKeys = { "all", "market", "tip" }
        for i = 1, 3 do
            setVis(refs.filterBtns[i], true)
            refs.filterBtns[i]:SetLabel(tLabels[i])
            refs.filterBtns[i]:SetVariant((filterMode_ == tKeys[i]) and "gold" or "slate")
        end
        setVis(refs.subRightBtn, false)
        setVis(refs.subRightLbl, true)
        local hasPending = s.market and s.market.pendingForecast and next(s.market.pendingForecast) ~= nil
        refs.subRightLbl:SetText(hasPending and "已锁定明早风向" or (br.flipCoupon and "持有85折捡漏券" or "点帖查真伪赚信息差"))
        refs.subRightLbl:SetFontColor(hasPending and UITheme.C.gold or UITheme.C.cyan)
    else
        local gLabels = { "全部", "外设", "硬件" }
        local gKeys = { "all", "periph", "hw" }
        for i = 1, 3 do
            setVis(refs.filterBtns[i], true)
            refs.filterBtns[i]:SetLabel(gLabels[i])
            refs.filterBtns[i]:SetVariant((filterMode_ == gKeys[i]) and "gold" or "slate")
        end
        setVis(refs.subRightBtn, activeTab_ == "xianyu")
        setVis(refs.subRightLbl, true)
        if activeTab_ == "xianyu" then
            refs.subRightLbl:SetText(br.flipCoupon and "85折券生效中" or string.format("货架 %d/%d", #(br.inventory or {}), Browser.MAX_INV))
            refs.subRightLbl:SetFontColor(br.flipCoupon and UITheme.C.gold or UITheme.C.textSub)
            refs.subRightBtn:SetBtnDisabled((s.cash or 0) < Browser.REFRESH_COST)
        else
            refs.subRightLbl:SetText(string.format("仓%d/%d · 净赚¥%d", #(br.inventory or {}), Browser.MAX_INV, math.floor(br.profitTotal or 0)))
            refs.subRightLbl:SetFontColor(UITheme.C.green)
        end
    end

    -- -----------------------------------------------------------------------
    -- Tab 1: 闲鱼淘货
    -- -----------------------------------------------------------------------
    if activeTab_ == "xianyu" then
        showOnlyActionRow("xianyu")
        local entries = {}
        for _, o in ipairs(br.offers or {}) do
            local match = (filterMode_ == "all")
                or (filterMode_ == "periph" and o.isPeripheral)
                or (filterMode_ == "hw" and not o.isPeripheral)
            if match then
                local payP = Browser.GetOfferPayPrice(s, o)
                entries[#entries + 1] = {
                    raw = o,
                    selectKey = o.uid,
                    icon = o.icon,
                    alpha = o.closed and 0.35 or 1.0,
                    tagText = o.isPeripheral and "外设" or "硬件",
                    tagCol = o.isPeripheral and UITheme.C.cyan or UITheme.C.amber,
                    stateText = o.closed and "已黑" or (o.probed and (o.qualityShort or "已验") or "未验"),
                    stateCol = o.closed and UITheme.C.red or (o.probed and (o.quality == "flaw" and UITheme.C.red or UITheme.C.green) or UITheme.C.textDim),
                    shortName = o.shortName,
                    priceText = o.closed and "已关闭" or ("¥" .. payP),
                    priceCol = o.closed and UITheme.C.textDim or UITheme.C.gold,
                    glowCol = o.isPeripheral and { 80, 220, 255 } or { 255, 190, 72 },
                }
            end
        end
        local sel = populateGrid(entries, "暂无在售")
        local o = sel and sel.raw
        if o then
            local payP, hasCoupon = Browser.GetOfferPayPrice(s, o)
            refs.detImg:SetSource(o.icon, o.closed and 0.4 or 1.0)
            refs.detBadge:SetText(o.probed and o.qualityLabel or ("信用 " .. tostring(o.credit or 750)))
            refs.detBadge:SetFontColor(o.probed and (o.quality == "flaw" and UITheme.C.red or UITheme.C.green) or UITheme.C.cyan)
            refs.detTitle:SetText(o.name)
            refs.detPrice:SetText(o.closed and "已下架" or (hasCoupon and ("85折 ¥" .. payP) or ("¥" .. payP)))
            refs.detPrice:SetFontColor(o.closed and UITheme.C.red or UITheme.C.gold)
            refs.detDesc:SetText("卖家：" .. (o.pitch or ""))
            refs.detStat:SetText("线索：" .. (o.clue or "") .. (o.probed and string.format("（估¥%d）", o.marketVal) or ""))
            refs.detStat:SetFontColor(o.probed and UITheme.C.gold or UITheme.C.amber)

            refs.btnProbe:SetLabel(o.probed and "已盘道" or "盘道 2精")
            refs.btnProbe:SetBtnDisabled(o.closed or o.probed or ((p1.st and p1.st.en) or 0) < 2)
            refs.btnCut15:SetBtnDisabled(o.closed or o.haggled)
            refs.btnCut32:SetBtnDisabled(o.closed or o.haggled)
            refs.btnBuy:SetLabel(o.closed and "已关闭" or ("拍下 ¥" .. payP))
            refs.btnBuy:SetBtnDisabled(o.closed or (s.cash or 0) < payP or #(br.inventory or {}) >= Browser.MAX_INV)
            refs.btnRefreshBottom:SetBtnDisabled((s.cash or 0) < Browser.REFRESH_COST)
        else
            refs.detImg:SetSource("Textures/ui_hd/gear/gear_keyboard.png", 0.25)
            refs.detBadge:SetText("空货架")
            refs.detTitle:SetText("这批已被你扫空啦")
            refs.detPrice:SetText("")
            refs.detDesc:SetText("点击「换一批 ¥5」立刻刷出 6 件最新同城二手数码，也可去我的货架翻新出货。")
            refs.detStat:SetText("")
            refs.btnProbe:SetBtnDisabled(true)
            refs.btnCut15:SetBtnDisabled(true)
            refs.btnCut32:SetBtnDisabled(true)
            refs.btnBuy:SetLabel("暂无可拍")
            refs.btnBuy:SetBtnDisabled(true)
            refs.btnRefreshBottom:SetBtnDisabled((s.cash or 0) < Browser.REFRESH_COST)
        end

    -- -----------------------------------------------------------------------
    -- Tab 2: 我的货架
    -- -----------------------------------------------------------------------
    elseif activeTab_ == "inv" then
        local entries = {}
        for _, inv in ipairs(br.inventory or {}) do
            local match = (filterMode_ == "all")
                or (filterMode_ == "periph" and inv.isPeripheral)
                or (filterMode_ == "hw" and not inv.isPeripheral)
            if match then
                entries[#entries + 1] = {
                    raw = inv,
                    selectKey = inv.uid,
                    icon = inv.icon,
                    alpha = 1.0,
                    tagText = inv.isPeripheral and "外设" or "硬件",
                    tagCol = inv.isPeripheral and UITheme.C.cyan or UITheme.C.amber,
                    stateText = inv.refurbished and "已翻新" or (inv.inspected and (inv.qualityShort or "已验") or "待验"),
                    stateCol = inv.refurbished and UITheme.C.gold or (inv.inspected and (inv.quality == "flaw" and UITheme.C.red or UITheme.C.green) or UITheme.C.textSub),
                    shortName = inv.shortName,
                    priceText = inv.inspected and ("估¥" .. (inv.marketVal or 0)) or ("进¥" .. (inv.cost or 0)),
                    priceCol = inv.inspected and UITheme.C.gold or UITheme.C.cyan,
                    glowCol = inv.isPeripheral and { 96, 240, 160 } or { 255, 190, 72 },
                }
            end
        end
        local sel = populateGrid(entries, "空空如也")
        local inv = sel and sel.raw
        if not inv then bidModeUid_ = nil end

        if inv and bidModeUid_ == inv.uid and inv.bids then
            showOnlyActionRow("bids")
            local b1 = inv.bids[1]
            local b2 = inv.bids[2]
            refs.detImg:SetSource(inv.icon, 1.0)
            refs.detBadge:SetText(inv.qualityLabel or "已验机")
            refs.detTitle:SetText(inv.name .. " · 买家出价")
            refs.detPrice:SetText("成本 ¥" .. (inv.cost or 0))
            refs.detDesc:SetText(string.format("1) %s：%s\n2) %s：%s",
                b1.buyer, b1.msg, b2.buyer, b2.msg))
            refs.detStat:SetText("选一位买家直接成交收款！")
            refs.detStat:SetFontColor(UITheme.C.gold)
            refs.btnBid1:SetLabel(string.format("痛快哥 ¥%d", b1.price))
            refs.btnBid2:SetLabel(string.format("%s ¥%d", b2.kind == "high" and "高价客" or "刀客", b2.price))
            refs.btnBid2:SetVariant(b2.kind == "high" and "gold" or "slate")
        elseif inv then
            showOnlyActionRow("inv")
            refs.detImg:SetSource(inv.icon, 1.0)
            refs.detBadge:SetText(inv.inspected and (inv.qualityLabel or "已验") or "待烤机验货")
            refs.detBadge:SetFontColor(inv.inspected and (inv.quality == "flaw" and UITheme.C.red or UITheme.C.green) or UITheme.C.amber)
            refs.detTitle:SetText(inv.name)
            refs.detPrice:SetText(inv.inspected and ("估¥" .. inv.marketVal .. " (本¥" .. inv.cost .. ")") or ("进价 ¥" .. inv.cost))
            refs.detPrice:SetFontColor(UITheme.C.gold)
            refs.detDesc:SetText(Browser.GetItemSpecText(inv))
            if not inv.inspected then
                refs.detStat:SetText("提示：先花1点精力烤机验明真实成色与行价")
                refs.detStat:SetFontColor(UITheme.C.cyan)
                refs.btnInspectOrRefurb:SetLabel("验机 1精")
                refs.btnInspectOrRefurb:SetBtnDisabled(((p1.st and p1.st.en) or 0) < 1)
            elseif inv.refurbished or inv.quality == "mint" or inv.quality == "flaw" then
                local stTxt = (inv.quality == "flaw") and "暗病件建议尽快挂出止损"
                    or (inv.refurbished and "已完成清灰换硅脂升档，售价大涨！" or "已是九九新极品成色！")
                refs.detStat:SetText(stTxt)
                refs.detStat:SetFontColor(inv.quality == "flaw" and UITheme.C.red or UITheme.C.green)
                refs.btnInspectOrRefurb:SetLabel(inv.quality == "flaw" and "不可翻新" or "已顶配")
                refs.btnInspectOrRefurb:SetBtnDisabled(true)
            else
                refs.detStat:SetText("可花3精+¥8清灰换硅脂翻新，估价可再涨约18%！")
                refs.detStat:SetFontColor(UITheme.C.amber)
                refs.btnInspectOrRefurb:SetLabel("翻新 ¥8")
                refs.btnInspectOrRefurb:SetBtnDisabled(((p1.st and p1.st.en) or 0) < 3 or (s.cash or 0) < Browser.REFURBISH_COST)
            end

            refs.btnSellMode:SetBtnDisabled(false)
            if inv.isPeripheral then
                refs.btnEquip:SetLabel("装上桌")
                refs.btnEquip:SetVariant("green")
                refs.btnEquip:SetBtnDisabled(false)
                refs.invHintLbl:SetText("外设：可点「装上桌」替换网吧外设提效率，或「上架卖」套现")
            else
                refs.btnEquip:SetLabel("仅卖")
                refs.btnEquip:SetVariant("slate")
                refs.btnEquip:SetBtnDisabled(true)
                refs.invHintLbl:SetText("非外设硬件不可装网吧机台，请翻新后高价转卖赚差价")
            end
        else
            showOnlyActionRow("inv")
            refs.detImg:SetSource("Textures/ui_hd/gear/gear_keyboard.png", 0.25)
            refs.detBadge:SetText("货架为空")
            refs.detTitle:SetText("还没有囤货")
            refs.detPrice:SetText("")
            refs.detDesc:SetText("去「闲鱼淘货」盘道砍价捡漏，买回来既能清灰翻新倒卖，外设还能直接装上桌！")
            refs.detStat:SetText("")
            refs.btnInspectOrRefurb:SetLabel("验机/翻新")
            refs.btnInspectOrRefurb:SetBtnDisabled(true)
            refs.btnEquip:SetLabel("装上桌")
            refs.btnEquip:SetBtnDisabled(true)
            refs.btnSellMode:SetBtnDisabled(true)
            refs.invHintLbl:SetText("")
        end

    -- -----------------------------------------------------------------------
    -- Tab 3: 贴吧情报
    -- -----------------------------------------------------------------------
    elseif activeTab_ == "tieba" then
        showOnlyActionRow("tieba")
        local posts = {}
        for _, post in ipairs(br.intel or {}) do
            local m = (filterMode_ == "all")
                or (filterMode_ == "market" and post.kind == "market")
                or (filterMode_ == "tip" and post.kind ~= "market")
            if m then posts[#posts + 1] = post end
        end

        local selPost = nil
        local foundP = false
        for _, p in ipairs(posts) do
            if p.id == selectedKey_ then foundP = true; break end
        end
        if not foundP and posts[1] then selectedKey_ = posts[1].id end

        for ti = 1, 3 do
            local p = posts[ti]
            local c = refs.tiebaCards[ti]
            if p then
                c._data = p
                setVis(c.panel, true)
                local isSel = (p.id == selectedKey_)
                if isSel then selPost = p end
                c.bg:SetPreset(isSel and "cell_sel" or "cell")
                c.boardL:SetText(p.board or "贴吧")
                c.titleL:SetText(p.title or "")
                c.bodyL:SetText(p.teaser or "")
                if p.adopted then
                    c.stL:SetText("已处置")
                    c.stL:SetFontColor(UITheme.C.textDim)
                elseif p.verified then
                    c.stL:SetText(p.isTrue and "实锤可信" or "钓鱼假帖")
                    c.stL:SetFontColor(p.isTrue and UITheme.C.green or UITheme.C.red)
                else
                    c.stL:SetText("待查真伪")
                    c.stL:SetFontColor(UITheme.C.amber)
                end
            else
                c._data = nil
                setVis(c.panel, false)
            end
        end

        if selPost then
            local iconPath = (selPost.kind == "market") and "Textures/ui_hd/icons/market.png"
                or ((selPost.kind == "flip") and "Textures/ui_hd/gear/gear_gpu.png" or "Textures/ui_hd/icons/notice.png")
            refs.detImg:SetSource(iconPath, 1.0)
            refs.detBadge:SetText(selPost.board or "贴吧")
            refs.detTitle:SetText(selPost.title or "")
            refs.detPrice:SetText(selPost.verified and (selPost.isTrue and "实锤" or "钓鱼") or "未查证")
            refs.detPrice:SetFontColor(selPost.verified and (selPost.isTrue and UITheme.C.green or UITheme.C.red) or UITheme.C.amber)
            refs.detDesc:SetText(selPost.verified and selPost.verdictText or selPost.teaser)
            refs.detStat:SetText(selPost.adopted and "本贴已处置完成，明早08:00刷新热帖" or "先花2精查发帖背景再采纳，谨防假消息！")
            refs.detStat:SetFontColor(selPost.adopted and UITheme.C.textDim or UITheme.C.cyan)

            refs.btnVerify:SetLabel(selPost.verified and "已查证" or "查发帖 2精")
            refs.btnVerify:SetBtnDisabled(selPost.verified or selPost.adopted or ((p1.st and p1.st.en) or 0) < 2)
            local adoptTxt = "采纳情报"
            if selPost.adopted then
                adoptTxt = "已处置"
            elseif selPost.verified and not selPost.isTrue then
                adoptTxt = "举报避坑"
            end
            refs.btnAdopt:SetLabel(adoptTxt)
            refs.btnAdopt:SetVariant((selPost.verified and not selPost.isTrue) and "green" or "gold")
            refs.btnAdopt:SetBtnDisabled(selPost.adopted)
            refs.tiebaHintLbl:SetText("实锤行情贴可提前锁定明日大涨/大跌游戏风向！")
        else
            refs.detTitle:SetText("今日贴吧暂无新帖")
            refs.detDesc:SetText("每天早上 08:00 贴吧都会刷出新版本风声与同城避坑帖。")
            refs.detStat:SetText("")
            refs.btnVerify:SetBtnDisabled(true)
            refs.btnAdopt:SetBtnDisabled(true)
            refs.tiebaHintLbl:SetText("")
        end

    -- -----------------------------------------------------------------------
    -- Tab 4: 桌边外设（仅限外设自用替换网吧配置）
    -- -----------------------------------------------------------------------
    else
        showOnlyActionRow("desk")
        local per = p1.peripherals or {}
        local slotIcons = {
            keyboard = "Textures/ui_hd/gear/gear_keyboard.png",
            mouse    = "Textures/ui_hd/gear/gear_mouse.png",
            headset  = "Textures/ui_hd/gear/gear_headset.png",
            cooler   = "Textures/ui_hd/gear/gear_cooler.png",
            mic      = "Textures/ui_hd/gear/gear_mic.png",
        }
        local entries = {}
        for _, slot in ipairs(Browser.SLOT_ORDER) do
            local eq = per[slot]
            local sName = Browser.SLOT_LABELS[slot] or slot
            if eq then
                entries[#entries + 1] = {
                    raw = eq,
                    slot = slot,
                    selectKey = slot,
                    icon = eq.icon,
                    alpha = 1.0,
                    tagText = sName,
                    tagCol = UITheme.C.green,
                    stateText = eq.qualityShort or "已装",
                    stateCol = UITheme.C.gold,
                    shortName = eq.shortName,
                    priceText = "已上桌提效",
                    priceCol = UITheme.C.green,
                    glowCol = { 96, 240, 160 },
                }
            else
                entries[#entries + 1] = {
                    raw = nil,
                    slot = slot,
                    selectKey = slot,
                    icon = slotIcons[slot] or "Textures/ui_hd/gear/gear_keyboard.png",
                    alpha = 0.25,
                    tagText = sName,
                    tagCol = UITheme.C.textDim,
                    stateText = "网吧原装",
                    stateCol = UITheme.C.textDim,
                    shortName = sName .. "(空)",
                    priceText = "未替换",
                    priceCol = UITheme.C.textDim,
                    glowCol = { 60, 80, 110 },
                }
            end
        end

        local sel = populateGrid(entries, "暂无外设")
        local eq = sel and sel.raw
        local slot = (sel and sel.slot) or "keyboard"
        local slotName = Browser.SLOT_LABELS[slot] or "外设位"
        local pb = Browser.GetPeripheralBonuses(s)

        if eq then
            refs.detImg:SetSource(eq.icon, 1.0)
            refs.detBadge:SetText(slotName .. " · " .. (eq.qualityShort or "已装"))
            refs.detBadge:SetFontColor(UITheme.C.green)
            refs.detTitle:SetText(eq.name)
            refs.detPrice:SetText("生效中")
            refs.detPrice:SetFontColor(UITheme.C.green)
            refs.detDesc:SetText(Browser.GetItemSpecText(eq))
            refs.detStat:SetText("总计：" .. (pb.summaryText or ""))
            refs.detStat:SetFontColor(UITheme.C.gold)
            refs.btnUnequip:SetBtnDisabled(#(br.inventory or {}) >= Browser.MAX_INV)
        else
            refs.detImg:SetSource(slotIcons[slot] or "Textures/ui_hd/gear/gear_keyboard.png", 0.35)
            refs.detBadge:SetText(slotName .. " · 原装")
            refs.detBadge:SetFontColor(UITheme.C.textDim)
            refs.detTitle:SetText("网吧公用" .. slotName .. "（无加成）")
            refs.detPrice:SetText("可替换")
            refs.detPrice:SetFontColor(UITheme.C.cyan)
            refs.detDesc:SetText("从闲鱼淘到机械键盘/鼠标/耳机/散热底座/声卡麦后，可在我的货架直接装上桌提高搬砖效率。")
            refs.detStat:SetText("注：仅限外设上桌，显卡/显示器/固态/掌机专供倒卖！")
            refs.detStat:SetFontColor(UITheme.C.amber)
            refs.btnUnequip:SetBtnDisabled(true)
        end
        refs.deskHintLbl:SetText(string.format("当前搬砖外设加成：总效率 +%.1f%%（已装 %d/5 槽）",
            (pb.effBonus or 0) * 100, pb.equippedCount))
    end
end

return BrowserModal
