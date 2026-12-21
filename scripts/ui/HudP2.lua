-- ============================================================================
-- HudP2: 第二阶段（网吧老板篇）精简高清 HUD
--   * 顶栏 1 行（老板头像/身份 + 现金，右上留空 104px 避让平台胶囊）
--   * 顶栏下方单条横贯 KPI 玻璃条（星级 | 在座 | 分红倒计时 | 估值排行）
--   * 左上默认 1 行可折叠「今日任务 X/3 ▾」，点击展开明细，完整让出网吧主场景
--   * 右侧仅留 4 枚单层无框满图按钮（老板台/早报/商战/更多）+ 2×3 更多抽屉
--   * 底部 5 枚单层满图标签导航（经营/升级/员工/宣传/商店）+ 左钱右柱营业额卡
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local Clock = require("core/Clock")
local UpdateNotes = require("data/UpdateNotes")
local SaveService = require("core/SaveService")
local Expansion = require("phase2/Expansion")
local EsportsClub = require("phase2/EsportsClub")
local P2GoalBlueprintModal = require("ui/P2GoalBlueprintModal")
local DailyLucky = require("phase1/DailyLucky")
local CornerAds = require("phase1/CornerAds")
local CafeSim = require("phase2/CafeSim")

local HudP2 = {}
local rootPanel
local refs = {}
local lastVer = -1
local taskRows = {}
local tasksExpanded_ = false
local moreOpen_ = false
local taskSummaryBase_ = "任务 0/3"

-- 单层全幅圆角图标按钮控件（彻底消除「小框套字再套大框」多层嵌套）
local HudIconTile = UI.Widget:Extend("HudIconTile")
function HudIconTile:Init(props)
    props = props or {}
    local src = props.src or ""
    local label = props.label or ""
    local active = (props.active == true)
    local radius = props.radius or 10
    local labelSize = props.labelSize or 10.5
    props.src = nil
    props.label = nil
    props.active = nil
    props.radius = nil
    props.labelSize = nil
    props.pointerEvents = props.pointerEvents or "none"
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._label = label
    self._active = active
    self._radius = radius
    self._labelSize = labelSize
    self._pressed = false
end

function HudIconTile:SetActive(active)
    self._active = (active == true)
end

function HudIconTile:SetContent(src, label)
    if src and src ~= "" then self._src = UITheme.ResolvePath(src) end
    if label and label ~= "" then self._label = label end
end

function HudIconTile:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 6 or l.h <= 6 then return end
    UITheme.DrawIconTile(nvg, self._src, l.x, l.y, l.w, l.h, self._label, self._active, self._pressed, self._radius, self._labelSize)
end

-- 营业额卡：左侧金额+涨跌，右侧独立 5 根青蓝柱图（零叠字）
local RevMiniCard = UI.Widget:Extend("RevMiniCard")
function RevMiniCard:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._revText = "¥0"
    self._deltaText = "+0%"
    self._deltaUp = true
    self._bars = { 4, 4, 4, 4, 4 }
end
function RevMiniCard:SetData(revTxt, deltaTxt, up)
    self._revText, self._deltaText, self._deltaUp = revTxt, deltaTxt, up
end
function RevMiniCard:SetBars(bars)
    if type(bars) ~= "table" then return end
    local mx = 0
    for i = 1, #bars do
        local v = tonumber(bars[i]) or 0
        if v > mx then mx = v end
    end
    ---@type number[]
    local out = { 4.0, 4.0, 4.0, 4.0, 4.0 }
    if mx > 0 then
        for i = 1, 5 do
            local v = tonumber(bars[i]) or 0
            out[i] = 4 + (math.max(0, v) / mx) * 24
        end
    end
    self._bars = out
end
function RevMiniCard:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    UITheme.DrawNineSlice(nvg, "hud_panel", l.x, l.y, l.w, l.h, nil, 1)
    nvgFontFace(nvg, UITheme.fontFace or "sans")

    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_TOP or 8))
    nvgFontSize(nvg, 10)
    nvgFillColor(nvg, nvgRGBA(208, 224, 248, 238))
    nvgText(nvg, l.x + 11, l.y + 7, "今日营业额")

    nvgFontSize(nvg, 16)
    nvgFillColor(nvg, nvgRGBA(255, 222, 98, 255))
    nvgText(nvg, l.x + 11, l.y + 21, self._revText)

    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_BOTTOM or 32))
    nvgFontSize(nvg, 10.5)
    local c = self._deltaUp and { 96, 240, 160 } or { 255, 96, 110 }
    nvgFillColor(nvg, nvgRGBA(c[1], c[2], c[3], 255))
    nvgText(nvg, l.x + 11, l.y + l.h - 7, self._deltaText)

    -- 柱图独立右半区（与左侧金额彻底隔离）
    local bx0 = l.x + l.w - 46
    local by0 = l.y + l.h - 9
    for i = 1, 5 do
        local bh = self._bars[i] or 4
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx0 + (i - 1) * 7, by0 - bh, 5, bh, 1.5)
        nvgFillColor(nvg, nvgRGBA(82, 220, 255, 138 + i * 23))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

local function makeTileBtn(opts)
    local tile = HudIconTile {
        src = opts.icon,
        label = opts.label,
        active = opts.active,
        radius = opts.radius or 10,
        labelSize = opts.labelSize or 10.5,
    }
    local dot = opts.hasDot and UITheme.RedDot { right = -2, top = -2 } or nil
    local panelProps = {
        height = opts.height or 48,
        padding = 0,
        borderWidth = 0,
        backgroundColor = UITheme.C.transparent,
        overflow = "visible",
        transition = "scale 0.1s easeOut",
        children = dot and { tile, dot } or { tile },
        onPointerDown = function(_, w) tile._pressed = true; w:SetStyle({ scale = 0.93 }) end,
        onPointerUp = function(_, w) tile._pressed = false; w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(_, w) tile._pressed = false; w:SetStyle({ scale = 1.0 }) end,
        onClick = function()
            if opts.onClick then opts.onClick() end
        end,
    }
    if opts.width then
        panelProps.width = opts.width
    else
        panelProps.flexGrow = opts.flexGrow or 1
        panelProps.flexBasis = 0
        panelProps.minWidth = 0
    end
    local btn = UI.Panel(panelProps)
    return { btn = btn, tile = tile, dot = dot }
end

local function setMoreOpen(open)
    moreOpen_ = (open == true)
    if refs.moreMenu then
        refs.moreMenu:SetVisible(moreOpen_)
    end
    if refs.moreTile then
        refs.moreTile:SetActive(moreOpen_)
    end
end

local function setTasksExpanded(exp)
    tasksExpanded_ = (exp == true)
    if refs.taskCard then
        refs.taskCard:SetVisible(tasksExpanded_)
        refs.taskCard:SetStyle({ display = tasksExpanded_ and "flex" or "none" })
    end
    if refs.taskSummaryLbl then
        refs.taskSummaryLbl:SetText(taskSummaryBase_ .. (tasksExpanded_ and " ×" or " ›"))
    end
end

local function makeKpiDivider()
    return UI.Panel {
        width = 1, height = 14, flexShrink = 0,
        backgroundColor = { 138, 178, 226, 72 },
        pointerEvents = "none",
    }
end

function HudP2.Build(actions)
    actions = actions or {}
    local function wrapCloseMore(fn)
        return function(...)
            setMoreOpen(false)
            if fn then fn(...) end
        end
    end

    refs.cafeName = UI.Label { text = "极速网吧", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.lvLbl    = UI.Label { text = "Lv.1 · 管理", fontSize = 10, color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.cashLbl  = UI.Label { text = "公 ¥0", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.green, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.personalLbl = UI.Label { text = "私 ¥0", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }

    -- 顶栏下方单条 KPI 玻璃条数据标签
    refs.starLbl   = UI.Label { text = "3.2", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap", overflow = "hidden" }
    refs.seatsLbl  = UI.Label { text = "0/28", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", overflow = "hidden" }
    refs.shareLbl  = UI.Label { text = "5日分红›", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap", overflow = "hidden" }
    refs.empireLbl = UI.Label { text = "¥0›", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", overflow = "hidden" }

    -- 今日任务 + 阶段目标（默认 1 行折叠胶囊 + 点击展开明细与《帝国与冠军蓝图》直达）
    refs.taskSummaryLbl = UI.Label {
        text = "阶1 · 0/3 ›", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.text,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    taskSummaryBase_ = "阶1 · 0/3"
    local taskChip = UI.Panel {
        width = 118, height = 26, paddingHorizontal = 8, gap = 5,
        flexDirection = "row", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function()
            setMoreOpen(false)
            setTasksExpanded(not tasksExpanded_)
        end,
        children = {
            UITheme.NineSlice { preset = "pill" },
            UITheme.HDImage { src = "Textures/ui_hd/icons/cafe/hud_checkin.jpg", width = 15, height = 15 },
            refs.taskSummaryLbl,
        },
    }

    refs.stageGoalLbl = UI.Label {
        text = "① 站稳脚跟", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    for i = 1, 3 do
        local nameL = UI.Label { text = "今日任务", fontSize = 11, color = UITheme.C.textSub, flexGrow = 1, flexBasis = 0, minWidth = 0, height = 18, whiteSpace = "nowrap", overflow = "hidden" }
        local progL = UI.Label { text = "0/1", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, height = 18, whiteSpace = "nowrap" }
        taskRows[i] = {
            row = UI.Row { width = "100%", height = 18, alignItems = "center", gap = 4, overflow = "hidden", children = { nameL, progL } },
            nameL = nameL, progL = progL,
        }
    end
    local blueprintBtn = UITheme.Button {
        text = "帝国与冠军蓝图 ›", variant = "gold", width = "100%", height = 26, fontSize = 10.5, paddingHorizontal = 4,
        onClick = wrapCloseMore(actions.onBlueprint),
    }
    refs.taskCard = UI.Panel {
        width = 176, paddingHorizontal = 10, paddingVertical = 8, gap = 3,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UI.Label { text = "阶段与今日目标", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap" },
            refs.stageGoalLbl,
            taskRows[1].row, taskRows[2].row, taskRows[3].row,
            blueprintBtn,
        },
    }
    refs.taskCard:SetVisible(false)
    refs.taskCard:SetStyle({ display = "none" })

    -- 右侧 4 枚单层全幅无框按钮（老板台 / 早报 / 商战 / 更多）
    local btnBossOps = makeTileBtn { icon = "icons/cafe/hud_boss.jpg", label = "老板台", width = 48, height = 48, hasDot = true, onClick = wrapCloseMore(actions.onBossOps) }
    local btnDaily   = makeTileBtn { icon = "icons/cafe/hud_news.jpg", label = "早报",   width = 48, height = 48, hasDot = true, onClick = wrapCloseMore(actions.onDaily) }
    local btnRival   = makeTileBtn {
        icon = "icons/cafe/rival_v2.jpg", label = "商战", width = 48, height = 48, hasDot = true,
        onClick = wrapCloseMore(function()
            local sNow = GameEngine.state
            if sNow and sNow.p2 and sNow.p2.competitor and sNow.p2.competitor.acquired then
                if actions.onEsportsClub then actions.onEsportsClub() end
            else
                if actions.onRivalWar then actions.onRivalWar() end
            end
        end),
    }
    local btnMore    = makeTileBtn { icon = "icons/cafe/hud_more.jpg", label = "更多",   width = 48, height = 48, hasDot = true, onClick = function() setMoreOpen(not moreOpen_) end }
    refs.bossDot  = btnBossOps.dot
    refs.dailyDot = btnDaily.dot
    refs.rivalDot = btnRival.dot
    refs.rivalTile = btnRival.tile
    refs.moreDot  = btnMore.dot
    refs.moreTile = btnMore.tile

    -- 「更多」抽屉：2×3 单层无框按钮（签到 / 投诉 / 公告 / 成就 / 扩张 / 设置）
    local mCheckin = makeTileBtn { icon = "icons/cafe/hud_checkin.jpg",   label = "签到", width = 48, height = 48, hasDot = true, onClick = wrapCloseMore(actions.onCheckin) }
    local mComp    = makeTileBtn { icon = "icons/cafe/hud_complaint.jpg", label = "投诉", width = 48, height = 48, hasDot = true, onClick = wrapCloseMore(actions.onComplaints) }
    local mNotice  = makeTileBtn { icon = "icons/cafe/bell.jpg",          label = "公告", width = 48, height = 48, hasDot = true, onClick = wrapCloseMore(actions.onNotice) }
    local mAchieve = makeTileBtn { icon = "icons/cafe/medal.jpg",         label = "成就", width = 48, height = 48, onClick = wrapCloseMore(actions.onAchieve) }
    local mExpand  = makeTileBtn { icon = "icons/cafe/branch.jpg",        label = "扩张", width = 48, height = 48, onClick = wrapCloseMore(actions.onExpand) }
    local mSet     = makeTileBtn { icon = "icons/cafe/hud_settings.jpg",  label = "设置", width = 48, height = 48, onClick = wrapCloseMore(actions.onSettings) }
    refs.checkinDot = mCheckin.dot
    refs.compDot    = mComp.dot
    refs.noticeDot  = mNotice.dot

    refs.moreMenu = UI.Panel {
        position = "absolute", right = 60, top = 90, width = 120, padding = 8, gap = 8,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        zIndex = 32, overflow = "visible",
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "cyan" },
            UI.Row { width = "100%", gap = 8, justifyContent = "center", overflow = "visible", children = { mCheckin.btn, mComp.btn } },
            UI.Row { width = "100%", gap = 8, justifyContent = "center", overflow = "visible", children = { mNotice.btn, mAchieve.btn } },
            UI.Row { width = "100%", gap = 8, justifyContent = "center", overflow = "visible", children = { mExpand.btn, mSet.btn } },
        },
    }
    refs.moreMenu:SetVisible(false)

    -- 底部信息 + 营业额卡
    refs.dayLbl = UI.Label { text = "营1天 09:00·1x", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
    refs.stageBtn = UITheme.Button {
        text = "开门营业", variant = "gold", width = 134, height = 32, fontSize = 12.5,
        onClick = wrapCloseMore(actions.onToggleBusiness),
    }
    refs.revCard = RevMiniCard { width = 158, height = 58, onClick = wrapCloseMore(actions.onReport) }

    -- 底部 5 格单层无嵌套满图导航
    local navBiz  = makeTileBtn { icon = "icons/cafe/nav_biz.jpg",   label = "经营", active = true, height = 54, labelSize = 11, radius = 10, onClick = wrapCloseMore(actions.onManage) }
    local navUpg  = makeTileBtn { icon = "icons/cafe/nav_upg.jpg",   label = "升级", height = 54, labelSize = 11, radius = 10, onClick = wrapCloseMore(actions.onUpgrade) }
    local navStf  = makeTileBtn { icon = "icons/cafe/nav_staff.jpg", label = "员工", height = 54, labelSize = 11, radius = 10, onClick = wrapCloseMore(actions.onStaff) }
    local navMkt  = makeTileBtn { icon = "icons/cafe/nav_mkt.jpg",   label = "宣传", height = 54, labelSize = 11, radius = 10, onClick = wrapCloseMore(actions.onMarketing) }
    local navShop = makeTileBtn { icon = "icons/cafe/nav_shop.jpg",  label = "商店", height = 54, labelSize = 11, radius = 10, onClick = wrapCloseMore(actions.onShop) }

    refs.cashBox = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 34, paddingHorizontal = 8, gap = 5,
        flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = wrapCloseMore(actions.onFinance or actions.onShares),
        children = {
            UITheme.NineSlice { preset = "pill" },
            UITheme.HDImage { src = "Textures/ui_hd/icons/cafe/cashdesk.jpg", width = 18, height = 18 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 0, justifyContent = "center",
                children = { refs.cashLbl, refs.personalLbl },
            },
        },
    }

    local kpiBar = UI.Panel {
        width = "100%", height = 28, paddingHorizontal = 6, gap = 4,
        flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "pill", accent = "gold" },
            UI.Row {
                width = 48, gap = 3, alignItems = "center", justifyContent = "center", flexShrink = 0,
                children = {
                    UITheme.HDImage { src = "Textures/ui_hd/icons/star.png", width = 14, height = 14 },
                    refs.starLbl,
                },
            },
            makeKpiDivider(),
            UI.Row {
                width = 64, gap = 3, alignItems = "center", justifyContent = "center", flexShrink = 0,
                children = {
                    UITheme.HDImage { src = "Textures/ui_hd/icons/seat_cnt.png", width = 14, height = 14 },
                    refs.seatsLbl,
                },
            },
            makeKpiDivider(),
            UI.Row {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3, alignItems = "center", justifyContent = "center",
                onClick = wrapCloseMore(actions.onShares),
                children = {
                    UITheme.HDImage { src = "Textures/ui_hd/icons/cafe/mkt_recharge.jpg", width = 14, height = 14 },
                    refs.shareLbl,
                },
            },
            makeKpiDivider(),
            UI.Row {
                flexGrow = 1.15, flexBasis = 0, minWidth = 0, gap = 3, alignItems = "center", justifyContent = "center",
                onClick = wrapCloseMore(actions.onLeaderboard),
                children = {
                    UITheme.HDImage { src = "Textures/ui_hd/icons/cafe/trophy.jpg", width = 14, height = 14 },
                    refs.empireLbl,
                },
            },
        },
    }

    rootPanel = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        pointerEvents = "box-none",
        children = {
            UI.SafeAreaView {
                nativeMenuInset = false, width = "100%", height = "100%",
                paddingHorizontal = 6, paddingTop = 4, paddingBottom = 6,
                flexDirection = "column", pointerEvents = "box-none",
                children = {
                    -- 顶栏第 1 行：老板头像卡 + 现金胶囊（右侧严格留空 104px）
                    UI.Row {
                        width = "100%", height = 46, paddingRight = 104, alignItems = "center", gap = 6,
                        pointerEvents = "box-none",
                        children = {
                            UI.Panel {
                                width = 136, height = 44, padding = 4, gap = 6,
                                flexDirection = "row", alignItems = "center",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                onClick = wrapCloseMore(actions.onShares),
                                children = {
                                    UITheme.NineSlice { preset = "hud_panel" },
                                    UITheme.HDImage { src = "Textures/ui_hd/portraits/avatar_p2.png", width = 34, height = 34 },
                                    UI.Column {
                                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1,
                                        children = { refs.cafeName, refs.lvLbl },
                                    },
                                },
                            },
                            refs.cashBox,
                        },
                    },

                    -- 顶栏第 2 行：单条横贯 KPI 玻璃条
                    UI.Panel {
                        width = "100%", paddingTop = 4, backgroundColor = UITheme.C.transparent,
                        children = { kpiBar },
                    },

                    -- 中间主舞台（左侧仅留 1 行折叠任务条，右侧仅留 4 枚精简无框图标）
                    UI.Row {
                        width = "100%", flexGrow = 1, flexBasis = 0, paddingTop = 6,
                        pointerEvents = "box-none",
                        children = {
                            UI.Column {
                                width = 166, gap = 5, pointerEvents = "box-none",
                                children = { taskChip, refs.taskCard },
                            },
                            UI.Panel { flexGrow = 1, pointerEvents = "none", backgroundColor = UITheme.C.transparent },
                            UI.Column {
                                width = 50, gap = 7, alignItems = "center", overflow = "visible", pointerEvents = "box-none",
                                children = { btnBossOps.btn, btnDaily.btn, btnRival.btn, btnMore.btn },
                            },
                        },
                    },

                    -- 底部状态与营业额卡
                    UI.Row {
                        width = "100%", height = 62, paddingBottom = 4, alignItems = "flex-end", justifyContent = "space-between",
                        pointerEvents = "box-none",
                        children = {
                            UI.Column {
                                gap = 4,
                                children = {
                                    UI.Panel {
                                        width = 134, height = 24, paddingHorizontal = 6, justifyContent = "center",
                                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        onClick = function()
                                            local s = GameEngine.state
                                            if s then GameEngine.SetSpeed(s.speedMul == 2 and 1 or 2) end
                                        end,
                                        children = { UITheme.NineSlice { preset = "pill" }, refs.dayLbl },
                                    },
                                    refs.stageBtn,
                                },
                            },
                            refs.revCard,
                        },
                    },

                    -- 底部简洁单层导航坞（5 枚满图圆角键，零框中框）
                    UI.Panel {
                        width = "100%", height = 64, paddingHorizontal = 6, paddingVertical = 4, gap = 7,
                        flexDirection = "row", alignItems = "center",
                        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
                        children = {
                            UITheme.NineSlice { preset = "dock" },
                            navBiz.btn, navUpg.btn, navStf.btn, navMkt.btn, navShop.btn,
                        },
                    },
                },
            },
            refs.moreMenu,
        },
    }

    return rootPanel
end

function HudP2.Refresh()
    local s = GameEngine.state
    if not s or s.phase ~= 2 or not rootPanel then return end
    if lastVer == s.uiVer then return end
    lastVer = s.uiVer

    local p2 = s.p2
    local pd = s.pandian or {}
    local sharePct = pd.sharePct or 30
    local divDaysLeft = math.max(1, 5 - (pd.dividendDays or 0))
    refs.cafeName:SetText(p2.cafeName or "极速网吧")
    if sharePct >= 100 then
        refs.lvLbl:SetText(string.format("Lv.%d · 独资老板", math.floor(p2.level or 1)))
    elseif sharePct > 50 then
        refs.lvLbl:SetText(string.format("Lv.%d · 老板(%d%%)", math.floor(p2.level or 1), sharePct))
    else
        refs.lvLbl:SetText(string.format("Lv.%d · 管理(%d%%)", math.floor(p2.level or 1), sharePct))
    end
    if refs.shareLbl then
        refs.shareLbl:SetText(string.format("%d日分红›", divDaysLeft))
    end
    refs.cashLbl:SetText("公 " .. UITheme.FormatCash(State.GetCompanyCash(s)))
    if refs.personalLbl then
        refs.personalLbl:SetText("私 " .. UITheme.FormatCash(s.cash))
    end
    refs.starLbl:SetText(string.format("%.1f", p2.reputation or 3.0))
    if refs.empireLbl then
        local val = Expansion.CalcEmpireValuation(s)
        local tierCode = Expansion.GetEmpireTier(s)
        local prefix = (tierCode ~= "P2" and tierCode ~= "P1") and (tierCode .. "·") or ""
        refs.empireLbl:SetText(string.format("%s%s›", prefix, UITheme.FormatCash(val)))
        refs.empireLbl:SetFontColor((tierCode ~= "P2" and tierCode ~= "P1") and UITheme.C.gold or UITheme.C.cyan)
    end

    local d = p2.daily
    local infOn = CornerAds.IsP2InfluencerActive(s)
    refs.seatsLbl:SetText(string.format(infOn and "%d/%d·爆" or "%d/%d", math.floor(d.occNow or 0), math.floor(d.occCap or 28)))
    refs.seatsLbl:SetFontColor(infOn and UITheme.C.gold or UITheme.C.cyan)

    local doneCnt = 0
    for i = 1, 3 do
        local t = p2.tasks and p2.tasks[i]
        local row = taskRows[i]
        if t then
            row.nameL:SetText(UITheme.Utf8Trunc(t.text, 8))
            if t.done then
                doneCnt = doneCnt + 1
                row.progL:SetText("✓")
                row.progL:SetFontColor(UITheme.C.green)
            else
                row.progL:SetText(t.id == "rep" and string.format("%.1f/%.1f", (t.cur or 0) / 10, (t.target or 36) / 10) or string.format("%d/%d", math.floor(t.cur or 0), math.floor(t.target or 1)))
                row.progL:SetFontColor(UITheme.C.cyan)
            end
        else
            row.nameL:SetText("准备开门营业")
            row.progL:SetText("--")
        end
    end
    local stShort, stFull = P2GoalBlueprintModal.GetSummaryText(s)
    if refs.stageGoalLbl then
        refs.stageGoalLbl:SetText(stFull)
    end
    if refs.taskSummaryLbl then
        taskSummaryBase_ = string.format("%s · %d/3", stShort, doneCnt)
        refs.taskSummaryLbl:SetText(taskSummaryBase_ .. (tasksExpanded_ and " ×" or " ›"))
    end

    local hasComp = p2.stage == "running" and #(d.complaints or {}) > 0
    local canCheckin = CafeSim.CanClaimCheckinToday(s)
    local hasNotice = UpdateNotes.HasUnread(s, SaveService.prefs)
    if refs.compDot then refs.compDot:SetVisible(hasComp) end
    if refs.bossDot then refs.bossDot:SetVisible(p2.mystery ~= nil or p2.pendingBox ~= nil) end
    if refs.dailyDot then refs.dailyDot:SetVisible(DailyLucky.HasRedDot(s)) end
    local rc = p2.competitor or {}
    if rc.acquired then
        if refs.rivalTile then
            refs.rivalTile:SetContent("icons/cafe/exp_team.jpg", "战队")
        end
        if refs.rivalDot then
            local canClub = (p2.expansion and p2.expansion.esportsTeam and EsportsClub.CanPlayToday(s)) or false
            refs.rivalDot:SetVisible(canClub)
        end
    else
        if refs.rivalTile then
            refs.rivalTile:SetContent("icons/cafe/rival_v2.jpg", (s.chapter < 7 and not rc.active) and "留座" or "商战")
        end
        if refs.rivalDot then
            refs.rivalDot:SetVisible(rc.active and ((rc.priceWarDays or 0) > 0 or (rc.reviewAttackDays or 0) > 0))
        end
    end
    if refs.checkinDot then refs.checkinDot:SetVisible(canCheckin) end
    if refs.noticeDot then refs.noticeDot:SetVisible(hasNotice) end
    if refs.moreDot then refs.moreDot:SetVisible(hasComp or canCheckin or hasNotice) end

    refs.dayLbl:SetText(string.format("营%d天 %s·%dx", math.floor(p2.cafeDay or 1), Clock.FormatTime(p2.minute), math.floor(s.speedMul or 1)))
    if p2.stage == "prep" then
        refs.stageBtn:SetLabel("开门营业")
        refs.stageBtn:SetVariant("gold")
    elseif p2.stage == "running" then
        refs.stageBtn:SetLabel(s.paused and "继续营业" or "营业中(暂停)")
        refs.stageBtn:SetVariant("cyan")
    else
        refs.stageBtn:SetLabel("下一天")
        refs.stageBtn:SetVariant("gold")
    end

    local rev = (d.revSeat or 0) + (d.revBar or 0) + (d.revOther or 0)
    if rev == 0 and d.lastReport then rev = d.lastReport.grossRev or 0 end
    local pct = d.revDeltaPct or 12
    refs.revCard:SetData(UITheme.FormatCash(rev), (pct >= 0 and "+" or "") .. tostring(pct) .. "%", pct >= 0)
    local hist = p2.reportHistory or {}
    local bars = {}
    local startIdx = math.max(1, #hist - 4)
    for i = startIdx, #hist do
        bars[#bars + 1] = hist[i].grossRev or 0
    end
    if #bars < 5 and rev > 0 then bars[#bars + 1] = rev end
    while #bars < 5 do table.insert(bars, 1, 0) end
    if #bars > 5 then
        for i = 1, 5 do bars[i] = bars[#bars - 5 + i] end
    end
    refs.revCard:SetBars(bars)
end

function HudP2.SetMoreOpen(open)
    setMoreOpen(open)
end

function HudP2.SetTasksExpanded(exp)
    setTasksExpanded(exp)
end

function HudP2.GetCashTarget()
    if refs.cashLbl and refs.cashLbl.GetAbsoluteLayout then
        local l = refs.cashLbl:GetAbsoluteLayout()
        if l and (l.w or 0) > 0 then
            return l.x + l.w * 0.5, l.y + l.h * 0.5
        end
    end
    if refs.cashBox and refs.cashBox.GetAbsoluteLayout then
        local l = refs.cashBox:GetAbsoluteLayout()
        if l and (l.w or 0) > 0 then
            return l.x + l.w * 0.5, l.y + l.h * 0.5
        end
    end
    return 216, 28
end

function HudP2.GetPersonalCashTarget()
    if refs.personalLbl and refs.personalLbl.GetAbsoluteLayout then
        local l = refs.personalLbl:GetAbsoluteLayout()
        if l and (l.w or 0) > 0 then
            return l.x + l.w * 0.5, l.y + l.h * 0.5
        end
    end
    return HudP2.GetCashTarget()
end

function HudP2.SetVisible(vis)
    if rootPanel then rootPanel:SetVisible(vis) end
    if not vis then setMoreOpen(false) end
    if vis then lastVer = -1; HudP2.Refresh() end
end

return HudP2
