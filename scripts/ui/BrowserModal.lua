-- ============================================================================
-- BrowserModal: 电脑内置【咸鱼淘货 + 我的货架 + 水吧情报 + 桌边外设】+ 桌面轻抢修弹窗
--   * 严格遵循 minigame-ui-spec：无暗底内框通透大图、3x2 固定格网 + 底部定高左图右文详情底座
--   * 挂机不暂停：打开本窗口期间后台挂机/代练游戏进度条继续走，顶部实时显示挂机状态
--   * zIndex = 62 (主浏览器), alertOverlay zIndex = 69 (挂机桌面微抢修弹窗)
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Games = require("config/Games")
local State = require("core/State")
local Work = require("phase1/Work")
local Browser = require("phase1/Browser")
local PrivateBoss = require("phase1/PrivateBoss")
local InteractiveAlertModal = require("ui/InteractiveAlertModal")
local AdService = require("core/AdService")
local Audio = require("core/AudioService")

local BrowserModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local alertOverlay_ = nil
local embeddedRoot_ = nil
local embeddedMode_ = false
local isOpen_ = false
local isAlertOpen_ = false

local activeTab_ = "xianyu"      -- "xianyu" | "inv" | "tieba" | "desk"
local filterMode_ = "all"        -- "all" | "periph" | "hw" (or tieba: "all" | "market" | "tip")
local tiebaSubMode_ = "post"     -- "post" (发帖招私人老板) | "intel" (每日情报)
local postGameKey_ = "gold"
local postStyleId_ = "free"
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
    tiebaPostStage = nil,
    tbPostStatusLbl = nil,
    tbPostMetricsLbl = nil,
    tbPostTimerLbl = nil,
    tbGameBtns = {},
    tbStyleCards = {},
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
    btnDeepRefurb = nil,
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
    btnTiebaPost = nil,
    btnTiebaQQ = nil,
    tiebaPostHintLbl = nil,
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

function BrowserModal.BuildAlertOverlay()
    return InteractiveAlertModal.Build(stateRef, {
        onAction = function()
            notifyDirty()
            if isOpen_ then BrowserModal.Refresh() end
        end,
    })
end

local function buildCoreWidgets(getStateFn, callbacks, isEmbedded)
    stateRef = getStateFn
    callbacksRef = callbacks or {}
    if cache and cache.GetResource then
        for _, item in ipairs(Browser.CATALOG or {}) do
            if item.icon then pcall(function() cache:GetResource("Texture2D", UITheme.ResolvePath(item.icon)) end) end
        end
    end

    local titleIcon = UITheme.HDImage { src = "Textures/ui_hd/phone_apps/app_xianyu.png", width = 18, height = 18, flexShrink = 0 }
    refs.titleIcon = titleIcon
    local titleLbl = UI.Label {
        text = "咸鱼 · 水吧", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold,
        flexShrink = 0, whiteSpace = "nowrap",
    }
    refs.liveBadgeLbl = UI.Label {
        text = "待机中", fontSize = 10, fontWeight = "bold", color = UITheme.C.green,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local livePill = UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, height = 22, paddingHorizontal = 7, gap = 4,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "pill", accent = "green" },
            UI.Panel { width = 6, height = 6, borderRadius = 3, backgroundColor = UITheme.C.green, flexShrink = 0 },
            refs.liveBadgeLbl,
        },
    }
    refs.cashLbl = UI.Label { text = "¥0", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap", flexShrink = 0 }
    refs.enLbl = UI.Label { text = "精100", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 28, fontSize = 15, paddingHorizontal = 0, flexShrink = 0,
        onClick = function() Audio.Play("wb_click"); BrowserModal.Close() end,
    }
    local headerRow
    if isEmbedded then
        headerRow = UI.Row {
            width = "100%", height = 22, flexShrink = 0, gap = 6, alignItems = "center",
            children = { livePill, refs.cashLbl, refs.enLbl },
        }
    else
        headerRow = UI.Row {
            width = "100%", height = 28, flexShrink = 0, gap = 5, alignItems = "center",
            children = { titleIcon, titleLbl, livePill, refs.cashLbl, refs.enLbl, closeBtn },
        }
    end

    -- 4 个平级主标签：咸鱼淘货 / 我的货架 / 水吧论坛 / 桌边外设
    local tabSpecs = {
        { id = "xianyu", label = "咸鱼淘货", hasDot = true },
        { id = "inv",    label = "我的货架", hasDot = false },
        { id = "tieba",  label = "水吧",     hasDot = true },
        { id = "desk",   label = "桌边外设", hasDot = false },
    }
    local tabNodes = {}
    refs.tabWraps = {}
    for i, sp in ipairs(tabSpecs) do
        local b = UITheme.Button {
            text = sp.label, variant = (i == 1) and "cyan" or "slate",
            width = "100%", height = 28, fontSize = 11, paddingHorizontal = 2,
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
        local wrap = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 28,
            borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
            children = kids,
        }
        refs.tabWraps[sp.id] = wrap
        tabNodes[i] = wrap
    end
    refs.tabRow = UI.Row { width = "100%", height = 28, flexShrink = 0, gap = 5, children = tabNodes }
    local tabRow = refs.tabRow

    -- 分类筛选条 + 右侧状态提示 (height = 26)
    local filterNodes = {}
    local filterMap = { "all", "periph", "steady", "gacha" }
    for fi = 1, 4 do
        local fb = UITheme.Button {
            text = "全部", variant = (fi == 1) and "gold" or "slate",
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 24, fontSize = 9.5, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                if activeTab_ == "tieba" then
                    if fi == 1 then
                        tiebaSubMode_ = "post"
                        filterMode_ = "all"
                    elseif fi == 2 then
                        tiebaSubMode_ = "intel"
                        filterMode_ = "all"
                    else
                        tiebaSubMode_ = "intel"
                        filterMode_ = "market"
                    end
                else
                    filterMode_ = filterMap[fi] or "all"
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
        text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold,
        flexShrink = 0, textAlign = "right", whiteSpace = "nowrap",
    }
    refs.subRightBtn = UITheme.Button {
        text = "换一批 ¥5", variant = "cyan", width = 76, height = 24, fontSize = 10, paddingHorizontal = 4, flexShrink = 0,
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
    setVis(refs.subRightBtn, false)
    local subRow = UI.Row {
        width = "100%", height = 26, flexShrink = 0, gap = 4, alignItems = "center",
        children = { filterNodes[1], filterNodes[2], filterNodes[3], filterNodes[4], refs.subRightLbl, refs.subRightBtn },
    }

    -- 主展示舞台 (height = 226 FIXED)：3×2 纯大图主从网格（0行文字，详情全在下方底座呈现） + 翻页条
    local gridRows = {}
    for r = 1, 2 do
        local rowKids = {}
        for c = 1, 3 do
            local idx = (r - 1) * 3 + c
            local bg = UITheme.NineSlice { preset = "cell" }
            local glow = SoftRadialGlow { color = { 80, 220, 255 } }
            local img = UITheme.HDImage { src = "Textures/ui_hd/gear/gear_keyboard.png", width = 76, height = 76 }
            local emptyL = UI.Label {
                text = "暂无", fontSize = 11, color = UITheme.C.textDim,
                width = "100%", textAlign = "center", whiteSpace = "nowrap", pointerEvents = "none",
            }
            local cell = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 98, padding = 4,
                flexDirection = "column", alignItems = "center", justifyContent = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
                children = {
                    bg,
                    glow,
                    img,
                    emptyL,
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
                panel = cell, bg = bg, glow = glow, img = img, emptyL = emptyL, _data = nil,
            }
            rowKids[c] = cell
        end
        gridRows[r] = UI.Row { width = "100%", height = 98, gap = 5, children = rowKids }
    end

    refs.pagePrevBtn = UITheme.Button {
        text = "◀ 上页", variant = "slate", width = 64, height = 20, fontSize = 9.5, paddingHorizontal = 4,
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
        text = "1/1 页", fontSize = 10, fontWeight = "bold", color = UITheme.C.textSub,
        flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "center", whiteSpace = "nowrap",
    }
    refs.pageNextBtn = UITheme.Button {
        text = "下页 ▶", variant = "slate", width = 64, height = 20, fontSize = 9.5, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            curPage_ = curPage_ + 1
            selectedKey_ = nil
            BrowserModal.Refresh()
        end,
    }
    local pageRow = UI.Row {
        width = "100%", height = 20, gap = 6, alignItems = "center",
        children = { refs.pagePrevBtn, refs.pageLbl, refs.pageNextBtn },
    }
    refs.gridStage = UI.Column {
        width = "100%", height = 226, flexShrink = 0, gap = 5,
        children = { gridRows[1], gridRows[2], pageRow },
    }

    -- 贴吧 3 张等高图文情报卡片 (3*72 + 2*5 = 226)
    local tbNodes = {}
    for ti = 1, 3 do
        local bg = UITheme.NineSlice { preset = "cell" }
        local tbIcon = UITheme.HDImage { src = "Textures/ui_hd/phone_apps/app_tieba.png", width = 38, height = 38, flexShrink = 0 }
        local boardL = UI.Label { text = "行情吧", fontSize = 9, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        local boardPill = UI.Panel {
            height = 17, paddingHorizontal = 5, justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent, flexShrink = 0,
            children = { UITheme.NineSlice { preset = "pill", accent = "cyan" }, boardL },
        }
        local titleL = UI.Label {
            text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold,
            flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
        local stL = UI.Label { text = "待查", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.amber, whiteSpace = "nowrap", flexShrink = 0 }
        local bodyL = UI.Label {
            text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 34,
            lineHeight = 1.25, whiteSpace = "normal", overflow = "hidden",
        }
        local card = UI.Panel {
            width = "100%", height = 72, flexShrink = 0, paddingHorizontal = 8, paddingVertical = 5, gap = 7,
            flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
            children = {
                bg,
                tbIcon,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", height = 18, gap = 5, alignItems = "center", children = { boardPill, titleL, stL } },
                        bodyL,
                    },
                },
            },
            onClick = function()
                local td = refs.tiebaCards[ti] and refs.tiebaCards[ti]._data
                if not td then return end
                Audio.Play("wb_click")
                selectedKey_ = td.id
                BrowserModal.Refresh()
            end,
        }
        refs.tiebaCards[ti] = { panel = card, bg = bg, tbIcon = tbIcon, boardL = boardL, titleL = titleL, stL = stL, bodyL = bodyL, _data = nil }
        tbNodes[ti] = card
    end
    refs.tiebaStage = UI.Column {
        width = "100%", height = 226, flexShrink = 0, gap = 5,
        children = tbNodes,
    }

    -- 贴吧·发帖招单工作台 (height = 226 FIXED: 64 状态卡 + 84 选游戏 + 70 选帖子档位 + 8 gap)
    refs.tbPostStatusLbl = UI.Label {
        text = "水吧发帖招单 · 周期按名气引流私人老板", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.tbPostMetricsLbl = UI.Label {
        text = "发帖每45分按名气引流，老板加QQ报价。",
        fontSize = 9.5, color = UITheme.C.textSub, width = "100%", height = 24, whiteSpace = "normal", lineHeight = 1.22, overflow = "hidden",
    }
    refs.tbPostTimerLbl = UI.Label {
        text = "选定游戏与档位后即可发帖", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    local postStatusCard = UI.Panel {
        width = "100%", height = 64, flexShrink = 0, paddingHorizontal = 2, paddingVertical = 3, gap = 1,
        flexDirection = "column", justifyContent = "space-between", borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
        children = { refs.tbPostStatusLbl, refs.tbPostMetricsLbl, refs.tbPostTimerLbl, UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider } },
    }

    local gameKeys = Games.ORDER or { "gold", "raid", "boost", "companion", "private", "account" }
    local tbGameRows = {}
    for gr = 1, 2 do
        local rowBtns = {}
        for gc = 1, 3 do
            local idx = (gr - 1) * 3 + gc
            local gk = gameKeys[idx] or "gold"
            local gCfg = Games.Get(gk)
            local gBg = UITheme.NineSlice { preset = (gk == postGameKey_) and "cell_sel" or "cell" }
            local gIcon = UITheme.HDImage { src = UITheme.ResolvePath((gCfg and gCfg.icon) or "icons/game_dungeon.png"), width = 18, height = 18, flexShrink = 0 }
            local gLbl = UI.Label {
                text = (gCfg and gCfg.short) or gk, fontSize = 10, fontWeight = "bold",
                color = (gk == postGameKey_) and UITheme.C.gold or UITheme.C.text,
                flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
            }
            local gBtnP = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 31, paddingHorizontal = 5, gap = 4,
                flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
                children = { gBg, gIcon, gLbl },
                onClick = function()
                    if refs.tbGameBtns[idx] and refs.tbGameBtns[idx]._disabled then return end
                    Audio.Play("wb_click")
                    postGameKey_ = gk
                    BrowserModal.Refresh()
                end,
            }
            refs.tbGameBtns[idx] = { key = gk, panel = gBtnP, bg = gBg, lbl = gLbl, _disabled = false }
            rowBtns[gc] = gBtnP
        end
        tbGameRows[gr] = UI.Row { width = "100%", height = 31, gap = 5, children = rowBtns }
    end
    local tbGameSec = UI.Column {
        width = "100%", height = 84, flexShrink = 0, gap = 3,
        children = {
            UI.Label { text = "1. 选接单游戏（熟练越高引客越快）", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan, height = 14, whiteSpace = "nowrap" },
            tbGameRows[1],
            tbGameRows[2],
        },
    }

    local tbStyleNodes = {}
    for si, st in ipairs(PrivateBoss.POST_STYLES) do
        local stId = st.id
        local bg = UITheme.NineSlice { preset = (stId == postStyleId_) and "cell_sel" or "cell" }
        local nLbl = UI.Label { text = st.short or st.name, fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
        local subL = UI.Label { text = string.format("%dh · %.2fx", math.floor((st.durationMin or 600) / 60), st.rollMul or 1), fontSize = 9, color = UITheme.C.cyan, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
        local costL = UI.Label { text = string.format("%s · %d精", (st.cost or 0) > 0 and ("¥" .. st.cost) or "免费", st.en or 3), fontSize = 8.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
        local cardP = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 52, padding = 3, gap = 1,
            flexDirection = "column", justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
            children = { bg, nLbl, subL, costL },
            onClick = function()
                Audio.Play("wb_click")
                postStyleId_ = stId
                BrowserModal.Refresh()
            end,
        }
        refs.tbStyleCards[si] = { id = stId, panel = cardP, bg = bg, nLbl = nLbl, subL = subL, costL = costL }
        tbStyleNodes[si] = cardP
    end
    local tbStyleSec = UI.Column {
        width = "100%", height = 70, flexShrink = 0, gap = 3,
        children = {
            UI.Label { text = "2. 选帖子档位（定时每45分判定一次）", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold, height = 14, whiteSpace = "nowrap" },
            UI.Row { width = "100%", height = 52, gap = 5, children = tbStyleNodes },
        },
    }

    refs.tiebaPostStage = UI.Column {
        width = "100%", height = 226, flexShrink = 0, gap = 4,
        children = { postStatusCard, tbGameSec, tbStyleSec },
    }

    -- 底部定高左图右文详情底座 (height = 152 FIXED, 0 滚动同屏收净)
    refs.detImg = UITheme.HDImage { src = "Textures/ui_hd/gear/gear_keyboard.png", width = 62, height = 62 }
    refs.detBadge = UI.Label {
        text = "待验机", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    local leftPreview = UI.Column {
        width = 76, height = "100%", flexShrink = 0, alignItems = "center", justifyContent = "center", gap = 5,
        children = {
            UI.Panel {
                width = 72, height = 74, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { SoftRadialGlow { color = { 80, 220, 255 } }, refs.detImg },
            },
            UI.Panel {
                width = "100%", height = 20, paddingHorizontal = 3, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, refs.detBadge },
            },
        },
    }

    refs.detTitle = UI.Label {
        text = "暂未选中", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.detPrice = UI.Label {
        text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    refs.detDesc = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 34,
        lineHeight = 1.24, whiteSpace = "normal", overflow = "hidden",
    }
    refs.detStat = UI.Label {
        text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.green,
        width = "100%", height = 15, whiteSpace = "nowrap", overflow = "hidden",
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
            if not s then return end
            local _, _, remToday, adUsed, adMax = Browser.GetDailyBuyQuota(s)
            if remToday <= 0 then
                if adUsed < adMax then
                    AdService.ShowRewardAd("xianyu_quota", "今日咸鱼淘货上限 +1 次", function(ok)
                        if ok then
                            Browser.GrantAdBuyQuota(s)
                            notifyDirty()
                            BrowserModal.Refresh()
                        end
                    end)
                else
                    State.Toast("今日咸鱼淘货次数已用完")
                end
                return
            end
            if not selectedKey_ then return end
            local ok = Browser.BuyOffer(s, selectedKey_)
            if ok then selectedKey_ = nil end
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnRefreshBottom = UITheme.Button {
        text = "换一批", variant = "slate", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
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
        text = "清灰翻新", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            local br = Browser.Ensure(s)
            local inv = nil
            for _, it in ipairs(br.inventory or {}) do
                if it.uid == selectedKey_ then inv = it; break end
            end
            if not inv then return end
            if inv.isBlindBox and not inv.unboxed then
                Browser.UnboxItem(s, inv.uid, getRng())
            elseif not inv.inspected then
                Browser.InspectInventory(s, inv.uid)
            else
                Browser.RefurbishItem(s, inv.uid, "clean", getRng())
            end
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnDeepRefurb = UITheme.Button {
        text = "精修 ¥25", variant = "magenta", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            Browser.RefurbishItem(s, selectedKey_, "deep", getRng())
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnSellMode = UITheme.Button {
        text = "上架卖", variant = "gold", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedKey_ then return end
            local bds = Browser.GenerateBids(s, selectedKey_, getRng())
            if bds then bidModeUid_ = selectedKey_ end
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnEquip = UITheme.Button {
        text = "装上桌", variant = "green", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10, paddingHorizontal = 2,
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
            UI.Row { width = "100%", height = 28, gap = 4, children = { refs.btnInspectOrRefurb, refs.btnDeepRefurb, refs.btnEquip, refs.btnSellMode } },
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

    -- 贴吧发帖招单操作行
    refs.btnTiebaPost = UITheme.Button {
        text = "发布招单帖", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            if PrivateBoss.HasActivePost(s) then
                PrivateBoss.BumpPost(s, getRng())
            else
                PrivateBoss.CreatePost(s, postGameKey_, postStyleId_, getRng())
            end
            notifyDirty()
            BrowserModal.Refresh()
        end,
    }
    refs.btnTiebaQQ = UITheme.Button {
        text = "去QQ看私客", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            if embeddedMode_ and callbacksRef.onSwitchToQQRequests then
                callbacksRef.onSwitchToQQRequests()
                return
            end
            BrowserModal.Close()
            if callbacksRef.onOpenQQRequests then
                callbacksRef.onOpenQQRequests()
            end
        end,
    }
    refs.tiebaPostHintLbl = UI.Label {
        text = "", fontSize = 9, color = UITheme.C.textDim, width = "100%", height = 22, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.actRows.tieba_post = UI.Column {
        width = "100%", height = 64, gap = 3, justifyContent = "space-between",
        children = {
            UI.Row { width = "100%", height = 28, gap = 6, children = { refs.btnTiebaPost, refs.btnTiebaQQ } },
            refs.tiebaPostHintLbl,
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
        text = "去咸鱼淘", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 4,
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
        width = "100%", height = 152, flexShrink = 0, paddingHorizontal = 4, paddingVertical = 4, gap = 7,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
        children = {
            leftPreview,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", justifyContent = "space-between", gap = 1,
                children = {
                    UI.Row { width = "100%", height = 18, gap = 5, alignItems = "center", children = { refs.detTitle, refs.detPrice } },
                    refs.detDesc,
                    refs.detStat,
                    refs.actRows.xianyu,
                    refs.actRows.inv,
                    refs.actRows.bids,
                    refs.actRows.tieba,
                    refs.actRows.tieba_post,
                    refs.actRows.desk,
                },
            },
        },
    }

    setVis(refs.tiebaStage, false)
    setVis(refs.tiebaPostStage, false)
    setVis(refs.actRows.inv, false)
    setVis(refs.actRows.bids, false)
    setVis(refs.actRows.tieba, false)
    setVis(refs.actRows.tieba_post, false)
    setVis(refs.actRows.desk, false)

    return UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 5,
        children = {
            headerRow,
            tabRow,
            subRow,
            refs.gridStage,
            refs.tiebaStage,
            refs.tiebaPostStage,
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            detailDock,
        },
    }
end

function BrowserModal.BuildEmbedded(getStateFn, callbacks)
    embeddedMode_ = true
    local contentCol = buildCoreWidgets(getStateFn, callbacks, true)
    embeddedRoot_ = contentCol

    local function openMode(mode, subTab)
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
        if mode == "tieba" or subTab == "tieba" then
            activeTab_ = "tieba"
            if subTab == "intel" then
                tiebaSubMode_ = "intel"
            else
                tiebaSubMode_ = "post"
            end
            filterMode_ = "all"
        else
            activeTab_ = (subTab == "inv" or subTab == "desk") and subTab or "xianyu"
            if subTab == "periph" or subTab == "steady" or subTab == "gacha" then
                filterMode_ = subTab
            else
                filterMode_ = "all"
            end
        end
        curPage_ = 1
        selectedKey_ = nil
        bidModeUid_ = nil
        Browser.MarkTabRead(s, activeTab_)
        isOpen_ = true
        BrowserModal.Refresh()
    end

    local function closeEmbedded()
        isOpen_ = false
        bidModeUid_ = nil
    end

    return {
        view = embeddedRoot_,
        openMode = openMode,
        close = closeEmbedded,
        refresh = BrowserModal.Refresh,
    }
end

function BrowserModal.Build(getStateFn, callbacks)
    embeddedMode_ = false
    local contentCol = buildCoreWidgets(getStateFn, callbacks, false)

    local card = UI.Panel {
        width = "95%", maxWidth = 374, height = 540, padding = 10, gap = 6,
        flexDirection = "column", flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            contentCol,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 62, backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        onClick = function() BrowserModal.Close() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return { overlay_ }
end

function BrowserModal.Open(tabId)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    if embeddedMode_ and callbacksRef.onOpenInPhone then
        callbacksRef.onOpenInPhone(tabId)
        return
    end
    Browser.Ensure(s)
    local rng = getRng()
    if #(s.p1.browser.offers or {}) == 0 then
        Browser.RefreshOffers(s, rng, true, false)
    end
    if #(s.p1.browser.intel or {}) == 0 then
        Browser.RefreshIntel(s, rng, true)
    end
    activeTab_ = tabId or activeTab_ or "xianyu"
    if activeTab_ == "tieba" then
        tiebaSubMode_ = "post"
    end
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
    if embeddedMode_ and callbacksRef.onCloseInPhone then
        isOpen_ = false
        bidModeUid_ = nil
        callbacksRef.onCloseInPhone()
        return
    end
    isOpen_ = false
    bidModeUid_ = nil
    if overlay_ then overlay_:SetVisible(false) end
end

function BrowserModal.IsOpen()
    return isOpen_
end

function BrowserModal.IsAlertOpen()
    return InteractiveAlertModal.IsOpen()
end

function BrowserModal.OpenDeskAlert(alert)
    InteractiveAlertModal.Open(alert)
end

function BrowserModal.CloseAlert()
    InteractiveAlertModal.Close()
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
            cell.emptyL:SetVisible(false)
            local isSel = (e.selectKey == selectedKey_)
            if isSel then selEntry = e end
            cell.bg:SetPreset(isSel and "cell_sel" or "cell")
            cell.glow:SetColor(isSel and { 255, 206, 80 } or (e.glowCol or { 80, 220, 255 }))
            cell.img:SetSource(e.icon or "Textures/ui_hd/gear/gear_keyboard.png", e.alpha or 1.0)
        else
            cell._data = nil
            cell.bg:SetPreset("cell", nil, 0.0)
            cell.img:SetVisible(false)
            cell.glow:SetVisible(false)
            local showEmpty = (slotIdx == 1 and total == 0)
            cell.emptyL:SetVisible(showEmpty)
            if showEmpty then cell.emptyL:SetText(emptyName or "暂无") end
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

    -- 主标签显隐（手机内置模式：闲鱼App显示3个子标签，贴吧App直接切到发帖/情报）
    if refs.tabRow then
        setVis(refs.tabRow, (not embeddedMode_) or (activeTab_ ~= "tieba"))
    end
    if refs.tabWraps and refs.tabWraps.tieba then
        setVis(refs.tabWraps.tieba, not embeddedMode_)
    end
    for id, btn in pairs(refs.tabBtns) do
        btn:SetVariant((id == activeTab_) and "cyan" or "slate")
    end
    if refs.tabDots.xianyu then refs.tabDots.xianyu:SetVisible(br.unreadOffers == true and activeTab_ ~= "xianyu") end
    if refs.tabDots.tieba then refs.tabDots.tieba:SetVisible(br.unreadIntel == true and activeTab_ ~= "tieba") end

    if refs.titleIcon then
        refs.titleIcon:SetSource(activeTab_ == "tieba" and "Textures/ui_hd/phone_apps/app_tieba.png" or "Textures/ui_hd/phone_apps/app_xianyu.png")
    end
    local isTiebaPost = (activeTab_ == "tieba" and tiebaSubMode_ == "post")
    local isTiebaIntel = (activeTab_ == "tieba" and tiebaSubMode_ ~= "post")
    setVis(refs.gridStage, (activeTab_ ~= "tieba"))
    setVis(refs.tiebaStage, isTiebaIntel)
    setVis(refs.tiebaPostStage, isTiebaPost)

    -- SubRow 筛选条动态同步
    if activeTab_ == "desk" then
        for i = 1, 4 do setVis(refs.filterBtns[i], false) end
        setVis(refs.subRightBtn, false)
        setVis(refs.subRightLbl, true)
        local pb = Browser.GetPeripheralBonuses(s)
        refs.subRightLbl:SetText(string.format("仅外设可上桌 · 效率+%.1f%%（%d/5槽）", (pb.effBonus or 0) * 100, pb.equippedCount))
        refs.subRightLbl:SetFontColor(UITheme.C.gold)
    elseif activeTab_ == "tieba" then
        local tLabels = { "发帖招单", "今日情报", "行情线索" }
        local tSel = {
            tiebaSubMode_ == "post",
            tiebaSubMode_ == "intel" and filterMode_ == "all",
            tiebaSubMode_ == "intel" and filterMode_ == "market",
        }
        for i = 1, 3 do
            setVis(refs.filterBtns[i], true)
            refs.filterBtns[i]:SetLabel(tLabels[i])
            refs.filterBtns[i]:SetVariant(tSel[i] and "gold" or "slate")
        end
        setVis(refs.filterBtns[4], false)
        setVis(refs.subRightBtn, false)
        setVis(refs.subRightLbl, true)
        if tiebaSubMode_ == "post" then
            local fame = State.GetFame(s)
            local live = PrivateBoss.HasActivePost(s)
            refs.subRightLbl:SetText(string.format("名气 %d · %s", fame, live and "招单中" or "可发帖"))
            refs.subRightLbl:SetFontColor(live and UITheme.C.green or UITheme.C.gold)
        else
            local hasPending = s.market and s.market.pendingForecast and next(s.market.pendingForecast) ~= nil
            refs.subRightLbl:SetText(hasPending and "已锁明早风向" or (br.flipCoupon and "持有85折券" or "查真伪赚差价"))
            refs.subRightLbl:SetFontColor(hasPending and UITheme.C.gold or UITheme.C.cyan)
        end
    else
        local gLabels = { "全部", "外设", "稳健", "清仓/修" }
        local gKeys = { "all", "periph", "steady", "gacha" }
        for i = 1, 4 do
            setVis(refs.filterBtns[i], true)
            refs.filterBtns[i]:SetLabel(gLabels[i])
            refs.filterBtns[i]:SetVariant((filterMode_ == gKeys[i]) and "gold" or "slate")
        end
        setVis(refs.subRightBtn, false)
        setVis(refs.subRightLbl, true)
        if activeTab_ == "xianyu" then
            local usedToday, capToday, remToday = Browser.GetDailyBuyQuota(s)
            refs.subRightLbl:SetText(br.flipCoupon and "85折券生效中" or string.format("今日淘 %d/%d", usedToday, capToday))
            refs.subRightLbl:SetFontColor(br.flipCoupon and UITheme.C.gold or (remToday <= 0 and UITheme.C.amber or UITheme.C.textSub))
        else
            refs.subRightLbl:SetText(string.format("仓%d/%d · 赚¥%d", #(br.inventory or {}), Browser.MAX_INV, math.floor(br.profitTotal or 0)))
            refs.subRightLbl:SetFontColor(UITheme.C.green)
        end
    end

    local function matchBrowserFilter(it)
        if filterMode_ == "all" then return true end
        local cat = it.cat or (it.isPeripheral and "periph" or "steady")
        if filterMode_ == "periph" then return it.isPeripheral == true end
        if filterMode_ == "steady" then return (not it.isPeripheral) and (cat == "steady") end
        if filterMode_ == "gacha" or filterMode_ == "hw" then
            return (cat == "blindbox" or cat == "refurb" or it.isBlindBox or it.isRefurbDeal)
        end
        return true
    end

    local function pickItemGlow(it)
        if it.isBlindBox then return { 215, 100, 255 } end
        if it.isRefurbDeal then return { 255, 128, 64 } end
        if it.isPeripheral then return { 80, 220, 255 } end
        return { 255, 196, 76 }
    end

    -- -----------------------------------------------------------------------
    -- Tab 1: 闲鱼淘货
    -- -----------------------------------------------------------------------
    if activeTab_ == "xianyu" then
        showOnlyActionRow("xianyu")
        local entries = {}
        for _, o in ipairs(br.offers or {}) do
            if matchBrowserFilter(o) then
                local payP = Browser.GetOfferPayPrice(s, o)
                entries[#entries + 1] = {
                    raw = o,
                    selectKey = o.uid,
                    icon = o.icon,
                    alpha = o.closed and 0.35 or 1.0,
                    shortName = o.shortName,
                    glowCol = pickItemGlow(o),
                    payPrice = payP,
                }
            end
        end
        local sel = populateGrid(entries, "暂无在售")
        local o = sel and sel.raw
        if o then
            local payP, hasCoupon = Browser.GetOfferPayPrice(s, o)
            refs.detImg:SetSource(o.icon, o.closed and 0.4 or 1.0)
            if o.isBlindBox then
                refs.detBadge:SetText(o.probed and (o.qualityLabel or "已验货") or "待验清仓箱")
                refs.detBadge:SetFontColor(o.probed and UITheme.C.gold or UITheme.C.neonPink)
            elseif o.isRefurbDeal then
                refs.detBadge:SetText(o.probed and o.qualityLabel or "待翻新捡漏")
                refs.detBadge:SetFontColor(o.probed and (o.quality == "flaw" and UITheme.C.red or UITheme.C.amber) or UITheme.C.amber)
            else
                refs.detBadge:SetText(o.probed and o.qualityLabel or ("信用 " .. tostring(o.credit or 750)))
                refs.detBadge:SetFontColor(o.probed and (o.quality == "flaw" and UITheme.C.red or UITheme.C.green) or UITheme.C.cyan)
            end
            refs.detTitle:SetText(o.name)
            refs.detPrice:SetText(o.closed and "已下架" or (hasCoupon and ("85折 ¥" .. payP) or ("¥" .. payP)))
            refs.detPrice:SetFontColor(o.closed and UITheme.C.red or UITheme.C.gold)
            refs.detDesc:SetText("卖家：" .. (o.pitch or ""))
            if o.isBlindBox then
                local bandHint = o.probed and (" · " .. (o.qualityLabel or "已验")) or "（先验货看区间）"
                refs.detStat:SetText("清仓整箱 · 拍下回货架当场清点" .. bandHint)
                refs.detStat:SetFontColor(o.probed and UITheme.C.gold or UITheme.C.neonPink)
                refs.btnProbe:SetLabel(o.probed and "已验货" or "验货 2精")
            else
                refs.detStat:SetText("线索：" .. (o.clue or "") .. (o.probed and string.format("（估¥%d）", o.marketVal) or ""))
                refs.detStat:SetFontColor(o.probed and UITheme.C.gold or UITheme.C.amber)
                refs.btnProbe:SetLabel(o.probed and "已盘道" or "盘道 2精")
            end

            local usedToday, capToday, remToday, adUsed, adMax = Browser.GetDailyBuyQuota(s)
            local refLeft = math.max(0, Browser.DAILY_REFRESH_LIMIT - (br.refreshToday or 0))
            refs.btnProbe:SetBtnDisabled(o.closed or o.probed or ((p1.st and p1.st.en) or 0) < 2)
            refs.btnCut15:SetBtnDisabled(o.closed or o.haggled)
            refs.btnCut32:SetBtnDisabled(o.closed or o.haggled)
            if remToday <= 0 then
                if adUsed < adMax then
                    refs.btnBuy:SetLabel("广告加1次")
                    refs.btnBuy:SetVariant("gold")
                    refs.btnBuy:SetBtnDisabled(false)
                else
                    refs.btnBuy:SetLabel("今日已满")
                    refs.btnBuy:SetVariant("slate")
                    refs.btnBuy:SetBtnDisabled(true)
                end
            else
                local needBuyEn = Browser.GetBuyEnergyCost(payP)
                refs.btnBuy:SetLabel(o.closed and "已关闭" or ("拍下 ¥" .. payP))
                refs.btnBuy:SetVariant("gold")
                refs.btnBuy:SetBtnDisabled(o.closed or (s.cash or 0) < payP or #(br.inventory or {}) >= Browser.MAX_INV or ((p1.st and p1.st.en) or 0) < needBuyEn)
            end
            refs.btnRefreshBottom:SetLabel(refLeft > 0 and ("换一批(" .. refLeft .. ")") or "刷新已满")
            refs.btnRefreshBottom:SetBtnDisabled(refLeft <= 0 or (s.cash or 0) < Browser.REFRESH_COST or ((p1.st and p1.st.en) or 0) < Browser.EN_COST.refresh)
        else
            local _, _, remToday, adUsed, adMax = Browser.GetDailyBuyQuota(s)
            local refLeft = math.max(0, Browser.DAILY_REFRESH_LIMIT - (br.refreshToday or 0))
            refs.detImg:SetSource("Textures/ui_hd/gear/gear_keyboard.png", 0.25)
            refs.detBadge:SetText("空货架")
            refs.detTitle:SetText("这批已被你扫空啦")
            refs.detPrice:SetText("")
            refs.detDesc:SetText("点「换一批」刷12件新货，或切货架拆箱翻新")
            refs.detStat:SetText("")
            refs.btnProbe:SetBtnDisabled(true)
            refs.btnCut15:SetBtnDisabled(true)
            refs.btnCut32:SetBtnDisabled(true)
            if remToday <= 0 and adUsed < adMax then
                refs.btnBuy:SetLabel("广告加1次")
                refs.btnBuy:SetVariant("gold")
                refs.btnBuy:SetBtnDisabled(false)
            else
                refs.btnBuy:SetLabel(remToday <= 0 and "今日已满" or "暂无可拍")
                refs.btnBuy:SetBtnDisabled(true)
            end
            refs.btnRefreshBottom:SetLabel(refLeft > 0 and ("换一批(" .. refLeft .. ")") or "刷新已满")
            refs.btnRefreshBottom:SetBtnDisabled(refLeft <= 0 or (s.cash or 0) < Browser.REFRESH_COST or ((p1.st and p1.st.en) or 0) < Browser.EN_COST.refresh)
        end

    -- -----------------------------------------------------------------------
    -- Tab 2: 我的货架
    -- -----------------------------------------------------------------------
    elseif activeTab_ == "inv" then
        local entries = {}
        for _, inv in ipairs(br.inventory or {}) do
            if matchBrowserFilter(inv) then
                entries[#entries + 1] = {
                    raw = inv,
                    selectKey = inv.uid,
                    icon = inv.icon,
                    alpha = 1.0,
                    shortName = inv.shortName,
                    glowCol = pickItemGlow(inv),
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
            local isSealedBox = (inv.isBlindBox == true and not inv.unboxed)
            if isSealedBox then
                refs.detBadge:SetText(inv.probedAtBuy and (inv.qualityLabel or "待清点") or "待清点整箱")
                refs.detBadge:SetFontColor(UITheme.C.neonPink)
                refs.detTitle:SetText(inv.name)
                refs.detPrice:SetText("入手 ¥" .. (inv.cost or 0))
                refs.detPrice:SetFontColor(UITheme.C.cyan)
                refs.detDesc:SetText(Browser.GetItemSpecText(inv))
                refs.detStat:SetText("点击「当场清点！」核验成色并准备挂卖")
                refs.detStat:SetFontColor(UITheme.C.gold)

                refs.btnInspectOrRefurb:SetLabel("当场清点！")
                refs.btnInspectOrRefurb:SetVariant("gold")
                refs.btnInspectOrRefurb:SetBtnDisabled(false)
                setVis(refs.btnDeepRefurb, false)
                setVis(refs.btnEquip, false)
                refs.btnSellMode:SetLabel("先清点")
                refs.btnSellMode:SetBtnDisabled(true)
                refs.invHintLbl:SetText("未清点整箱需当场开封核验后再挂卖或进烤机台")
            else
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
                    refs.btnInspectOrRefurb:SetVariant("cyan")
                    refs.btnInspectOrRefurb:SetBtnDisabled(((p1.st and p1.st.en) or 0) < 1)
                elseif inv.refurbished or inv.quality == "mint" then
                    local stTxt = (inv.quality == "flaw") and "报废/暗病件建议尽快挂出止损"
                        or (inv.refurbished and "已完成清灰/烤机精修升档！" or "已是九九新极品成色！")
                    refs.detStat:SetText(stTxt)
                    refs.detStat:SetFontColor(inv.quality == "flaw" and UITheme.C.red or UITheme.C.green)
                    refs.btnInspectOrRefurb:SetLabel(inv.refurbished and "已精修" or "已顶配")
                    refs.btnInspectOrRefurb:SetVariant("slate")
                    refs.btnInspectOrRefurb:SetBtnDisabled(true)
                elseif inv.quality == "flaw" then
                    refs.detStat:SetText("硬件暗病！普通清灰无效，点「精修 ¥25」抢救翻盘")
                    refs.detStat:SetFontColor(UITheme.C.red)
                    refs.btnInspectOrRefurb:SetLabel("需烤机修")
                    refs.btnInspectOrRefurb:SetVariant("slate")
                    refs.btnInspectOrRefurb:SetBtnDisabled(true)
                else
                    refs.detStat:SetText("清灰¥8稳升一档，或烤机精修¥25搏九九新极品！")
                    refs.detStat:SetFontColor(UITheme.C.amber)
                    refs.btnInspectOrRefurb:SetLabel("清灰 ¥8")
                    refs.btnInspectOrRefurb:SetVariant("cyan")
                    refs.btnInspectOrRefurb:SetBtnDisabled(((p1.st and p1.st.en) or 0) < 3 or (s.cash or 0) < Browser.REFURBISH_COST)
                end

                refs.btnSellMode:SetLabel("上架卖")
                refs.btnSellMode:SetBtnDisabled(false)
                if inv.isPeripheral then
                    setVis(refs.btnDeepRefurb, false)
                    setVis(refs.btnEquip, true)
                    refs.btnEquip:SetLabel("装上桌")
                    refs.btnEquip:SetVariant("green")
                    refs.btnEquip:SetBtnDisabled(false)
                    refs.invHintLbl:SetText("外设：可装上桌提效或上架转卖")
                else
                    setVis(refs.btnEquip, false)
                    setVis(refs.btnDeepRefurb, true)
                    local canDeep = inv.inspected and (not inv.refurbished) and (inv.quality ~= "mint")
                        and ((p1.st and p1.st.en) or 0) >= 4 and (s.cash or 0) >= Browser.DEEP_REFURB_COST
                    refs.btnDeepRefurb:SetLabel("精修 ¥25")
                    refs.btnDeepRefurb:SetBtnDisabled(not canDeep)
                    refs.invHintLbl:SetText("烤机精修 ¥25+4精：可救暗病/冲击极品高价")
                end
            end
        else
            showOnlyActionRow("inv")
            refs.detImg:SetSource("Textures/ui_hd/gear/gear_keyboard.png", 0.25)
            refs.detBadge:SetText("货架为空")
            refs.detTitle:SetText("还没有囤货")
            refs.detPrice:SetText("")
            refs.detDesc:SetText("去「咸鱼淘货」挑稳健硬通货、清仓整箱或待翻新件")
            refs.detStat:SetText("")
            refs.btnInspectOrRefurb:SetLabel("验机/翻新")
            refs.btnInspectOrRefurb:SetVariant("cyan")
            refs.btnInspectOrRefurb:SetBtnDisabled(true)
            setVis(refs.btnDeepRefurb, false)
            setVis(refs.btnEquip, true)
            refs.btnEquip:SetLabel("装上桌")
            refs.btnEquip:SetBtnDisabled(true)
            refs.btnSellMode:SetLabel("上架卖")
            refs.btnSellMode:SetBtnDisabled(true)
            refs.invHintLbl:SetText("")
        end

    -- -----------------------------------------------------------------------
    -- Tab 3: 贴吧（发帖招单私客 / 贴吧情报）
    -- -----------------------------------------------------------------------
    elseif activeTab_ == "tieba" then
        if tiebaSubMode_ == "post" then
            showOnlyActionRow("tieba_post")
            local pb = PrivateBoss.Ensure(s)
            local absNow = (s.day or 1) * 1440 + (s.minute or 0)
            local post = pb and pb.activePost
            local isLive = (post ~= nil) and ((post.expiresAt or 0) > absNow)
            if post and not isLive then post = nil end

            if post then
                local remMin = math.max(0, (post.expiresAt or 0) - absNow)
                local remRoll = math.max(0, (post.nextRollAt or 0) - absNow)
                refs.tbPostStatusLbl:SetText(string.format("招单在线中 · 《%s》%s", post.gameShort, post.styleName))
                refs.tbPostStatusLbl:SetFontColor(UITheme.C.green)
                refs.tbPostMetricsLbl:SetText(string.format("浏览 %d · 回复 %d · 引客 %d 位",
                    post.views or 0, post.replies or 0, post.bossTriggered or 0))
                refs.tbPostTimerLbl:SetText(string.format("帖剩 %d时%d分 · 判定 %d分后",
                    math.floor(remMin / 60), remMin % 60, remRoll))
                refs.tbPostTimerLbl:SetFontColor(UITheme.C.gold)
            else
                refs.tbPostStatusLbl:SetText("未发招单帖 · 靠「名气」引私人老板")
                refs.tbPostStatusLbl:SetFontColor(UITheme.C.gold)
                refs.tbPostMetricsLbl:SetText("发帖后每45分按名气引老板加QQ报价")
                refs.tbPostTimerLbl:SetText("高名气+高熟练=更多肥单私客")
                refs.tbPostTimerLbl:SetFontColor(UITheme.C.cyan)
            end

            for _, gb in ipairs(refs.tbGameBtns) do
                local gCfg = Games.Get(gb.key)
                local sk = (p1.skill and p1.skill[gb.key]) or 5
                local isSelG = (gb.key == postGameKey_)
                gb._disabled = isLive
                if gb.lbl then
                    gb.lbl:SetText(string.format("%s 熟%d", (gCfg and gCfg.short) or gb.key, math.floor(sk)))
                    gb.lbl:SetFontColor(isSelG and UITheme.C.gold or (isLive and UITheme.C.textDim or UITheme.C.text))
                end
                if gb.bg then
                    gb.bg:SetPreset(isSelG and "cell_sel" or "cell", nil, isLive and 0.65 or 1.0)
                end
            end

            for _, sc in ipairs(refs.tbStyleCards) do
                local stId = (isLive and post.styleId) or postStyleId_
                local isSelS = (sc.id == stId)
                sc.bg:SetPreset(isSelS and "cell_sel" or "cell")
                sc.nLbl:SetFontColor(isSelS and UITheme.C.gold or UITheme.C.text)
            end

            local activeG = (isLive and post.gameKey) or postGameKey_
            local activeS = (isLive and post.styleId) or postStyleId_
            local gCfg = Games.Get(activeG)
            local stCfg = nil
            for _, it in ipairs(PrivateBoss.POST_STYLES) do
                if it.id == activeS then stCfg = it; break end
            end
            stCfg = stCfg or PrivateBoss.POST_STYLES[1]
            local chance, brk = PrivateBoss.CalcRollChance(s, activeG, activeS, isLive and (post.bumpBonus or 0) or 0)
            local pendingReqs = PrivateBoss.GetPendingRequests(s)
            local addedBosses = PrivateBoss.GetAddedBosses(s)
            local activeInq = nil
            for _, b in ipairs(addedBosses) do
                if b.inquiry and (b.inquiry.stage == "ask_take" or b.inquiry.stage == "ask_price" or b.inquiry.stage == "haggle") then
                    activeInq = b; break
                end
            end

            local gIcon = (gCfg and gCfg.icon) and ("Textures/" .. gCfg.icon) or "Textures/ui_hd/icons/nav_work.png"
            refs.detImg:SetSource(gIcon, 1.0)
            refs.detBadge:SetText("每45分判定")
            refs.detBadge:SetFontColor(UITheme.C.cyan)
            refs.detTitle:SetText(string.format("%s · %s", (gCfg and gCfg.short) or activeG, stCfg.name))
            refs.detPrice:SetText(string.format("引客率 %d%%", math.floor(chance * 100 + 0.5)))
            refs.detPrice:SetFontColor(UITheme.C.gold)
            refs.detDesc:SetText(string.format("名气%d · %s熟%d · 客源Lv.%d · %.2fx（命中后QQ私聊谈价）",
                math.floor(brk.fame or 8), (gCfg and gCfg.short) or activeG, math.floor(brk.skill or 5), brk.netLv or 0, brk.styleMul or 1))
            if #pendingReqs > 0 then
                refs.detStat:SetText(string.format("有 %d 位老板加你QQ，去「新朋友」通过", #pendingReqs))
                refs.detStat:SetFontColor(UITheme.C.gold)
            elseif activeInq then
                refs.detStat:SetText(string.format("谈单中：%s 正等你QQ回话报价！", activeInq.name))
                refs.detStat:SetFontColor(UITheme.C.green)
            else
                refs.detStat:SetText("谈成进「订单」可亲打/派小弟，熟客复购免押")
                refs.detStat:SetFontColor(UITheme.C.cyan)
            end

            if isLive then
                local canBump = absNow >= (post.nextBumpAt or 0) and (s.cash or 0) >= 5 and ((p1.st and p1.st.en) or 0) >= 1
                refs.btnTiebaPost:SetLabel("顶帖续热 ¥5")
                refs.btnTiebaPost:SetVariant("cyan")
                refs.btnTiebaPost:SetBtnDisabled(not canBump)
            else
                local canPost = (s.cash or 0) >= (stCfg.cost or 0) and ((p1.st and p1.st.en) or 0) >= (stCfg.en or 3)
                refs.btnTiebaPost:SetLabel((stCfg.cost or 0) > 0 and ("发招单 ¥" .. stCfg.cost) or "免费发招单")
                refs.btnTiebaPost:SetVariant("gold")
                refs.btnTiebaPost:SetBtnDisabled(not canPost)
            end

            local alertN = #pendingReqs + (activeInq and 1 or 0)
            refs.btnTiebaQQ:SetLabel(alertN > 0 and string.format("QQ私客(%d) ›", alertN) or "去QQ看私客")
            refs.btnTiebaQQ:SetVariant(alertN > 0 and "gold" or "cyan")
            refs.tiebaPostHintLbl:SetText(string.format("已结识 %d 位私客 · 名气越高越易刷出高预算老板", #addedBosses))
        else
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
                if c.tbIcon then
                    local bStr = tostring(p.board or "")
                    local iSrc = (p.kind == "market") and "Textures/ui_hd/icons/market.png"
                        or ((bStr:find("硬件") or bStr:find("外设") or bStr:find("捡漏")) and "Textures/ui_hd/gear/gear_gpu.png" or "Textures/ui_hd/phone_apps/app_tieba.png")
                    c.tbIcon:SetSource(iSrc)
                end
                c.boardL:SetText(p.board or "水吧")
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
            refs.detBadge:SetText(selPost.board or "水吧")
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
            refs.tiebaHintLbl:SetText("实锤贴可提前锁定明日涨跌风向！")
        else
            refs.detTitle:SetText("今日暂无新帖")
            refs.detDesc:SetText("每天 08:00 刷新行情风声与避坑帖。")
            refs.detStat:SetText("")
            refs.btnVerify:SetBtnDisabled(true)
            refs.btnAdopt:SetBtnDisabled(true)
            refs.tiebaHintLbl:SetText("")
        end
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
            refs.detDesc:SetText("咸鱼淘到外设可在货架装上桌提效。")
            refs.detStat:SetText("仅限外设自用，硬件专供倒卖！")
            refs.detStat:SetFontColor(UITheme.C.amber)
            refs.btnUnequip:SetBtnDisabled(true)
        end
        refs.deskHintLbl:SetText(string.format("外设加成：效率 +%.1f%%（%d/5 槽）",
            (pb.effBonus or 0) * 100, pb.equippedCount))
    end
end

function BrowserModal.SetFilter(fMode)
    filterMode_ = fMode or "all"
    curPage_ = 1
    selectedKey_ = nil
    BrowserModal.Refresh()
end

return BrowserModal
