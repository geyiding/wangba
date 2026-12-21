-- ============================================================================
-- HudP1: 第一阶段（挂壁搬砖篇）高清彩绘玻璃 HUD
--   * SafeAreaView nativeMenuInset=false；顶栏右侧留空 106px 避让 TapTap 退出胶囊
--   * 全控件树仅建一次，按 uiVer 增量更新属性；全框体使用 NineSlice 材质套件
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local Clock = require("core/Clock")
local Seats = require("config/Seats")
local Games = require("config/Games")
local Chapters = require("config/Chapters")
local Origins = require("config/Origins")
local Npcs = require("config/Npcs")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
local Skills = require("phase1/Skills")
local Tasks = require("phase1/Tasks")
local Crew = require("phase1/Crew")
local UpdateNotes = require("data/UpdateNotes")
local SaveService = require("core/SaveService")
local DailyLucky = require("phase1/DailyLucky")
local PanDian = require("phase1/PanDian")
local PhoneModal = require("ui/PhoneModal")

local HudP1 = {}
local rootPanel
local dockOverlay
local refs = {}
local lastVer = -1
local statBars = {}

-- NanoVG 平滑条形进度条控件
local SmoothBar = UI.Widget:Extend("SmoothBarP1")
function SmoothBar:Init(props)
    props = props or {}
    local ratio = props.ratio or 0.5
    local barCol = props.color or UITheme.C.gold
    props.ratio = nil
    props.color = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._ratio = ratio
    self._barCol = barCol
end
function SmoothBar:SetProgress(r, col)
    self._ratio = math.max(0, math.min(1, r or 0))
    if col then self._barCol = col end
end
function SmoothBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if l.w <= 0 or l.h <= 0 then return end
    local r = l.h * 0.5
    -- 温润浅透磨砂进度条轨道
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 36))
    nvgFill(nvg)
    local fw = math.max(0, l.w * self._ratio)
    if fw > 1 then
        local c = self._barCol
        local darkC = nvgRGBA(math.floor(c[1] * 0.68), math.floor(c[2] * 0.62), math.floor(c[3] * 0.56), 255)
        local midC  = nvgRGBA(c[1], c[2], c[3], 255)
        local drawW = math.min(l.w, math.max(l.h, fw))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, drawW, l.h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + drawW, l.y, darkC, midC))
        nvgFill(nvg)
        -- 上半 42% 玻璃高光折射带
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x + 1, l.y + 0.8, math.max(0, drawW - 2), l.h * 0.42, r)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 68))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 56))
    nvgStrokeWidth(nvg, 0.9)
    nvgStroke(nvg)
end

local function makeRightToolBtn(iconPath, labelText, hasDot, accent, onClickFn)
    local bg = UITheme.NineSlice { preset = "btn_slate" }
    local dot = hasDot and UITheme.RedDot { right = -2, top = -2 } or nil
    local lbl = UI.Label {
        text = labelText, fontSize = 11.5, fontWeight = "normal", color = UITheme.ButtonTextColor("slate"),
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        pointerEvents = "none",
    }
    local btn
    btn = UI.Panel {
        width = 48, height = 45, paddingVertical = 3, paddingHorizontal = 2,
        flexDirection = "column", alignItems = "center", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        overflow = "visible", transition = "scale 0.1s easeOut",
        children = {
            bg,
            UITheme.HDImage { src = iconPath, width = 22, height = 22 },
            lbl,
            dot,
        },
        onPointerDown = function(_, w) bg._pressed = true; w:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(_, w) bg._pressed = false; w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(_, w) bg._pressed = false; w:SetStyle({ scale = 1.0 }) end,
        onClick = function() if onClickFn then onClickFn() end end,
    }
    return { btn = btn, bg = bg, lbl = lbl, dot = dot }
end

local function makeNavBtn(iconPath, text, isPrimary, accent, onClickFn, hasDot)
    local bg = UITheme.NineSlice {
        preset = isPrimary and "nav_sel" or "btn_slate",
    }
    local dot = hasDot and UITheme.RedDot { right = 2, top = 2 } or nil
    local lbl = UI.Label {
        text = text, fontSize = 11.5, fontWeight = isPrimary and "bold" or "normal",
        color = isPrimary and UITheme.C.gold or UITheme.C.white,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        pointerEvents = "none",
    }
    local w
    w = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 60, paddingVertical = 4, paddingHorizontal = 2,
        flexDirection = "column", alignItems = "center", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        overflow = "visible", transition = "scale 0.1s easeOut",
        children = {
            bg,
            UITheme.HDImage { src = iconPath, width = 28, height = 28 },
            lbl,
            dot,
        },
        onPointerDown = function(_, obj) bg._pressed = true; obj:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(_, obj) bg._pressed = false; obj:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(_, obj) bg._pressed = false; obj:SetStyle({ scale = 1.0 }) end,
        onClick = function() if onClickFn then onClickFn() end end,
    }
    return { btn = w, bg = bg, lbl = lbl, dot = dot }
end

function HudP1.Build(actions)
    actions = actions or {}

    -- 顶栏：左侧头像 + 现金胶囊 + 上网卡胶囊（右侧预留 ~102px 给平台胶囊）
    refs.avatarName = UI.Label { text = "精神小伙", fontSize = 12, fontWeight = "bold", color = UITheme.C.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.avatarDay  = UI.Label { text = "第1天 · 搬砖篇", fontSize = 10, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.cashLbl    = UI.Label { text = "¥68", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden" }
    refs.cardLbl    = UI.Label { text = "¥0", fontSize = 13, fontWeight = "bold", color = UITheme.C.cyan, flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden" }
    refs.goldLbl    = UI.Label { text = "0.0万", fontSize = 13, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden" }

    -- 左侧 6 状态卡（精力/饱腹/心情/健康/卫生/名气）
    local statDefs = {
        { key = "en", name = "精力", col = { 255, 206, 86 } },
        { key = "fu", name = "饱腹", col = { 242, 152, 74 } },
        { key = "mo", name = "心情", col = { 108, 224, 126 } },
        { key = "he", name = "健康", col = { 244, 98, 156 } },
        { key = "hy", name = "卫生", col = { 84, 218, 212 } },
        { key = "fm", name = "名气", col = { 214, 148, 255 } },
    }
    local statRows = {}
    for i, sd in ipairs(statDefs) do
        local bar = SmoothBar { flexGrow = 1, flexBasis = 0, minWidth = 0, height = 7, color = sd.col }
        local num = UI.Label { text = "60", fontSize = 11, fontWeight = "bold", color = UITheme.C.text, width = 32, textAlign = "right", whiteSpace = "nowrap" }
        statBars[sd.key] = { bar = bar, num = num, col = sd.col }
        statRows[i] = UI.Row {
            width = "100%", height = 16, alignItems = "center", gap = 4,
            children = {
                UI.Label { text = sd.name, fontSize = 11, color = UITheme.C.textSub, width = 26, whiteSpace = "nowrap" },
                bar,
                num,
            },
        }
    end

    -- 盘店蓄力进度条
    refs.goalTitle = UI.Label { text = "盘店目标", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.goalText  = UI.Label { text = "¥68/5.3万", fontSize = 11, color = UITheme.C.textSub, flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden" }
    refs.goalBar   = SmoothBar { width = "100%", height = 7, color = UITheme.C.neonPink }

    refs.warnBadge = UI.Panel {
        width = 156, paddingVertical = 4, paddingHorizontal = 10, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "pill" },
            UI.Label { id = "p1_warn_txt", text = "", fontSize = 11, color = UITheme.C.red, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" },
        },
    }
    refs.warnLbl = refs.warnBadge:FindById("p1_warn_txt") --[[@as Label]]
    refs.warnBadge:SetVisible(false)

    -- 右侧工具按钮栏（早报 / 网吧 / 股份 / 设置）
    local btnDaily  = makeRightToolBtn("Textures/ui_hd/icons/cafe/news.jpg", "早报", true, "gold", actions.onDaily)
    local btnCrew   = makeRightToolBtn("Textures/ui_hd/icons/nav_sheet/nav_2.png", "网吧", true, "cyan", actions.onCrew or actions.onStudioOrPanDian)
    local btnGoal   = makeRightToolBtn("Textures/ui_hd/icons/nav_sheet/nav_7.png", "股份", false, "gold", actions.onChapterGoal)
    local btnSet    = makeRightToolBtn("Textures/ui_hd/icons/nav_sheet/nav_8.png", "设置", true, "cyan", actions.onSettings)
    refs.ordersBtn  = nil
    refs.ordersDot  = nil
    refs.dailyBtn   = btnDaily
    refs.dailyDot   = btnDaily.dot
    refs.studioBtn  = btnCrew
    refs.goalBtn    = btnGoal
    refs.crewDot    = btnCrew.dot
    refs.settingsDot = btnSet.dot

    -- 信息行：时间倍速 + 当前机位状态卡
    refs.timeLbl = UI.Label { text = "D1 18:00 · 1x", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
    refs.seatLbl = UI.Label { text = "大厅 ¥4/h", fontSize = 12, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.effLbl  = UI.Label { text = "效率80%", fontSize = 11, color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.rateLbl = UI.Label { text = "实收 ¥0/h", fontSize = 11, fontWeight = "bold", color = UITheme.C.textSub, whiteSpace = "nowrap" }
    refs.actLbl  = UI.Label { text = "空闲 · 点下方开工赚钱", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }

    -- 底部 5 格常驻导航（开机 / 任务 / 手机 / 技能 / 出门）
    local navWork  = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_0.png", "开机", true, "gold", actions.onWork)
    local navTask  = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_5.png", "任务", false, "cyan", actions.onTask, true)
    local navPhone = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_6.png", "手机", false, "cyan", actions.onPhoneHome or actions.onPhone, true)
    local navSkill = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_1.png", "技能", false, "amber", actions.onSkill, true)
    local navOut   = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_4.png", "出门", false, "magenta", actions.onOut)
    refs.navWork = navWork
    refs.navTask = navTask
    refs.taskDot = navTask.dot
    refs.navPhone = navPhone
    refs.phoneDot = navPhone.dot
    refs.skillDot = navSkill.dot
    refs.bootGuideBadge = UI.Panel {
        position = "absolute", right = -2, top = -10, width = 76, height = 20,
        justifyContent = "center", alignItems = "center", borderWidth = 0,
        backgroundColor = UITheme.C.transparent, pointerEvents = "none",
        children = {
            UITheme.NineSlice { preset = "pill", accent = "gold" },
            UI.Label { text = "点此开机", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
        },
    }
    refs.bootGuideBadge:SetVisible(false)
    navWork.btn:AddChild(refs.bootGuideBadge)

    rootPanel = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        pointerEvents = "box-none",
        children = {
            UI.SafeAreaView {
                nativeMenuInset = false, width = "100%", height = "100%",
                paddingHorizontal = 6, paddingTop = 4, paddingBottom = 6,
                flexDirection = "column", pointerEvents = "box-none",
                children = {
                    -- 顶栏（右侧严格留出 102px 避让平台胶囊；头像卡+单行现金/卡胶囊防折行）
                    UI.Row {
                        width = "100%", height = 44, paddingRight = 102, alignItems = "center", gap = 4,
                        pointerEvents = "box-none",
                        children = {
                            UI.Panel {
                                width = 114, height = 42, padding = 4, gap = 4,
                                flexDirection = "row", alignItems = "center",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                children = {
                                    UITheme.NineSlice { preset = "hud_panel" },
                                    (function()
                                        refs.avatarImg = UITheme.HDImage { src = "Textures/ui_hd/portraits/avatar_street.png", width = 30, height = 30 }
                                        return refs.avatarImg
                                    end)(),
                                    UI.Column {
                                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1,
                                        children = { refs.avatarName, refs.avatarDay },
                                    },
                                },
                            },
                            (function()
                                refs.cashPill = UI.Panel {
                                    flexGrow = 1.25, flexBasis = 0, height = 32, paddingHorizontal = 5, gap = 2,
                                    flexDirection = "row", alignItems = "center",
                                    borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                    children = {
                                        UITheme.NineSlice { preset = "pill" },
                                        UITheme.HDImage { src = "Textures/ui_hd/icons/cafe/cashdesk.jpg", width = 13, height = 13 },
                                        refs.cashLbl,
                                    },
                                }
                                return refs.cashPill
                            end)(),
                            UI.Panel {
                                flexGrow = 0.9, flexBasis = 0, height = 32, paddingHorizontal = 5, gap = 2,
                                flexDirection = "row", alignItems = "center",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                onClick = function()
                                    if actions.onRecharge then actions.onRecharge() end
                                end,
                                children = {
                                    UITheme.NineSlice { preset = "pill", accent = "cyan" },
                                    UI.Label { text = "卡", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" },
                                    refs.cardLbl,
                                },
                            },
                        },
                    },

                    -- 中间主舞台（左状态+金仓、中穿透像素网吧、右工具）
                    UI.Row {
                        width = "100%", flexGrow = 1, flexBasis = 0, paddingTop = 4,
                        pointerEvents = "box-none",
                        children = {
                            UI.Column {
                                width = 156, gap = 5, pointerEvents = "box-none",
                                children = {
                                    UI.Panel {
                                        width = 156, height = 28, paddingHorizontal = 10, gap = 4,
                                        flexDirection = "row", alignItems = "center",
                                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        onClick = actions.onSell,
                                        children = {
                                            UITheme.NineSlice { preset = "pill" },
                                            UITheme.HDImage { src = "Textures/ui_hd/icons/gold.png", width = 16, height = 16 },
                                            UI.Label { text = "仓库", fontSize = 11, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                                            refs.goldLbl,
                                        },
                                    },
                                    UI.Panel {
                                        width = 156, paddingHorizontal = 10, paddingVertical = 7, gap = 2,
                                        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        onClick = actions.onStatGuide,
                                        children = {
                                            UITheme.NineSlice { preset = "cell" },
                                            UI.Row {
                                                width = "100%", height = 14, alignItems = "center", justifyContent = "space-between",
                                                children = {
                                                    UI.Label { text = "当前状态", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" },
                                                    (function()
                                                        refs.freezeBadge = UI.Label { text = "点击护体?", fontSize = 9, color = UITheme.C.textDim, whiteSpace = "nowrap" }
                                                        return refs.freezeBadge
                                                    end)(),
                                                },
                                            },
                                            statRows[1], statRows[2], statRows[3], statRows[4], statRows[5], statRows[6],
                                        },
                                    },
                                    (function()
                                        refs.goalCard = UI.Panel {
                                            width = 156, paddingHorizontal = 10, paddingVertical = 8, gap = 4,
                                            flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                            onClick = actions.onChapterGoal,
                                            children = {
                                                UITheme.NineSlice { preset = "cell" },
                                                UI.Row { width = "100%", alignItems = "center", gap = 4, children = { refs.goalTitle, refs.goalText } },
                                                refs.goalBar,
                                            },
                                        }
                                        return refs.goalCard
                                    end)(),
                                    refs.warnBadge,
                                },
                            },
                            UI.Panel { flexGrow = 1, pointerEvents = "none", backgroundColor = UITheme.C.transparent },
                            UI.Column {
                                width = 48, gap = 5, alignItems = "center", overflow = "visible", pointerEvents = "box-none",
                                children = { btnDaily.btn, btnCrew.btn, btnGoal.btn, btnSet.btn },
                            },
                        },
                    },

                    -- 信息行
                    UI.Row {
                        width = "100%", height = 46, paddingBottom = 4, alignItems = "flex-end", justifyContent = "space-between",
                        pointerEvents = "box-none",
                        children = {
                            UI.Panel {
                                width = 122, height = 30, paddingHorizontal = 6, gap = 4,
                                flexDirection = "row", alignItems = "center",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                onClick = function()
                                    local s = GameEngine.state
                                    if s then GameEngine.SetSpeed(s.speedMul == 2 and 1 or 2) end
                                end,
                                children = {
                                    UITheme.NineSlice { preset = "pill" },
                                    refs.timeLbl,
                                },
                            },
                            UI.Panel {
                                width = 200, height = 44, paddingHorizontal = 9, paddingVertical = 5, gap = 2,
                                flexDirection = "column", justifyContent = "center",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                onClick = actions.onSeat,
                                children = {
                                    UITheme.NineSlice { preset = "hud_panel" },
                                    UI.Row { width = "100%", alignItems = "center", gap = 6, children = { refs.seatLbl, refs.rateLbl, refs.effLbl } },
                                    refs.actLbl,
                                },
                            },
                        },
                    },

                    -- 底部 5 格导航占位（实体悬浮层 dockOverlay zIndex=58 常驻于电脑界面上方）
                    UI.Panel { width = "100%", height = 68, flexShrink = 0, pointerEvents = "none", backgroundColor = UITheme.C.transparent },
                },
            },
        },
    }

    local bottomDockCard = UI.Panel {
        width = "100%", height = 68, padding = 5, gap = 5,
        flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = {
            UITheme.NineSlice { preset = "dock" },
            navWork.btn, navTask.btn, navPhone.btn, navSkill.btn, navOut.btn,
        },
    }
    dockOverlay = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 58, pointerEvents = "box-none",
        children = {
            UI.SafeAreaView {
                nativeMenuInset = false, width = "100%", height = "100%",
                paddingHorizontal = 6, paddingBottom = 6,
                flexDirection = "column", justifyContent = "flex-end", pointerEvents = "box-none",
                children = { bottomDockCard },
            },
        },
    }

    if refs.goalCard then refs.goalCard:SetVisible(false) end
    return rootPanel
end

function HudP1.GetDockOverlay()
    return dockOverlay
end

function HudP1.Refresh()
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not rootPanel then return end
    if lastVer == s.uiVer then return end
    lastVer = s.uiVer

    local p1 = s.p1
    local ch = Chapters.Get(s.chapter)
    local ori = Origins.Get(s.originId)
    if refs.avatarImg and ori and ori.portrait then
        refs.avatarImg:SetSource("Textures/" .. ori.portrait)
    end
    refs.avatarName:SetText(s.playerName or "精神小伙")
    refs.avatarDay:SetText(string.format("第%d天 · 搬砖篇", math.floor(s.day or 1)))
    local cashInt = math.floor((s.cash or 0) + 0.5)
    if math.abs(cashInt) >= 10000 then
        refs.cashLbl:SetText(string.format("%s¥%.1f万", cashInt < 0 and "-" or "", math.abs(cashInt) / 10000))
    else
        refs.cashLbl:SetText(string.format("%s¥%d", cashInt < 0 and "-" or "", math.abs(cashInt)))
    end
    local seatFactor = Needs.GetSeatCostFactor(s)
    local free = seatFactor == 0
    refs.cardLbl:SetText(free and "免网费" or string.format("¥%.0f", p1.cardBalance or 0))
    refs.cardLbl:SetFontColor(not free and (p1.cardBalance or 0) < 4 and UITheme.C.red or UITheme.C.cyan)
    refs.goldLbl:SetText(string.format("%.1f万", p1.gold or 0))

    local ab = State.EnsureAdBuffs(s)
    local fDays = ab and (ab.needFreezeDays or 0) or 0
    if refs.freezeBadge then
        if fDays > 0 then
            refs.freezeBadge:SetText(string.format("护体剩%d天", fDays))
            refs.freezeBadge:SetFontColor(UITheme.C.gold)
        else
            refs.freezeBadge:SetText("点击护体?")
            refs.freezeBadge:SetFontColor(UITheme.C.textDim)
        end
    end

    for _, sd in ipairs({ "en", "fu", "mo", "he", "hy", "fm" }) do
        local raw = (sd == "fm") and State.GetFame(s) or (p1.st[sd] or 0)
        local v = math.floor(raw + 0.5)
        local sb = statBars[sd]
        if sd == "fm" then
            sb.bar:SetProgress(v / 100, (v >= 60) and UITheme.C.gold or sb.col)
            sb.num:SetText(tostring(v))
            sb.num:SetFontColor((v >= 60) and UITheme.C.gold or UITheme.C.text)
        elseif sd == "mo" and Needs.IsMoodFrozen and Needs.IsMoodFrozen(s) then
            sb.bar:SetProgress(v / 100, UITheme.C.textDim)
            sb.num:SetText("定格")
            sb.num:SetFontColor(UITheme.C.textDim)
        elseif sd == "mo" and Needs.GetMoodBonusMul and Needs.GetMoodBonusMul(s) >= 1.25 then
            local pinkCol = UITheme.C.neonPink
            sb.bar:SetProgress(v / 100, pinkCol)
            sb.num:SetText(tostring(v))
            sb.num:SetFontColor(pinkCol)
        else
            sb.bar:SetProgress(v / 100, (v < 25) and UITheme.C.red or sb.col)
            sb.num:SetText(tostring(v))
            sb.num:SetFontColor((v < 25) and UITheme.C.red or UITheme.C.text)
        end
    end

    local assets = State.TotalAssets(s)
    local pd = s.pandian or {}
    local sharePct = pd.sharePct or 0
    local target = pd.managerTargetCost or pd.negotiatedDown or 150000
    local mgrMin = PanDian.MANAGER_SHARE_MIN or 30
    if sharePct > 0 then
        local daysLeft = math.max(1, 5 - (pd.dividendDays or 0))
        refs.goalTitle:SetText(string.format("持股%d%%·%d日分红›", sharePct, daysLeft))
        if sharePct < 10 then
            refs.goalText:SetText(string.format("%d/10%%免网费", sharePct))
            refs.goalBar:SetProgress(math.max(0.05, sharePct / 10))
        else
            refs.goalText:SetText(string.format("%d/%d%%冲管理", sharePct, mgrMin))
            refs.goalBar:SetProgress(math.max(0.08, sharePct / mgrMin))
        end
    else
        refs.goalTitle:SetText((s.chapter >= 4 or pd.unlocked) and "可入股›" or "入股目标›")
        local tgtWan = target / 10000
        refs.goalText:SetText(string.format("%s/%.1f万", UITheme.FormatCash(assets), tgtWan))
        refs.goalBar:SetProgress(math.max(0.03, assets / math.max(1, target)))
    end

    local warns = {}
    if p1.st and (p1.st.fu or 50) < 20 then warns[#warns + 1] = "饥饿耗精×2" end
    if (p1.phoneLostDays or 0) > 0 then warns[#warns + 1] = "丢手机" end
    if (p1.bankFrozenDays or 0) > 0 then warns[#warns + 1] = "冻卡" .. p1.bankFrozenDays .. "天" end
    if (p1.banWaveDays or 0) > 0 then warns[#warns + 1] = "封号潮" end
    if #warns > 0 then
        refs.warnBadge:SetVisible(true)
        refs.warnLbl:SetText("警报：" .. table.concat(warns, " · "))
    else
        refs.warnBadge:SetVisible(false)
    end

    -- 手机统一红点与桌面 App 单一真源严格一致（外面亮里面必有、里面消外面必灭）
    local hasPhoneAlert = PhoneModal.HasAnyAppAlert(s)
    if refs.phoneDot then refs.phoneDot:SetVisible(hasPhoneAlert) end
    if refs.dailyDot then refs.dailyDot:SetVisible(DailyLucky.HasRedDot(s)) end
    refs.settingsDot:SetVisible(UpdateNotes.HasUnread(s, SaveService.prefs))
    if refs.taskDot then refs.taskDot:SetVisible(Tasks.HasNavAlert(s)) end
    if refs.skillDot then refs.skillDot:SetVisible(Skills.HasNavAlert(s)) end
    if refs.ordersDot then refs.ordersDot:SetVisible(Crew.HasOrderAlert(s)) end

    -- 网吧在场人员与小队按钮（有待发薪订单/待收挂机账≥10时琥珀金框+红点醒目提醒）
    local cr = p1.crew
    local hasPayAlert = (cr ~= nil) and (#(cr.pendingPayouts or {}) > 0)
    local studioVault = (s.studio and s.studio.unlocked and (s.studio.vaultCash or 0)) or 0
    local idlePool = math.floor((p1.idlePool or 0) + studioVault + 0.5)
    local hasIdleCollect = idlePool >= 10
    if hasIdleCollect and not hasPayAlert then
        refs.studioBtn.lbl:SetText(idlePool < 1000 and ("收¥" .. idlePool) or "收账")
    else
        refs.studioBtn.lbl:SetText("网吧")
    end
    refs.studioBtn.bg:SetPreset((hasPayAlert or hasIdleCollect) and "nav_sel" or "btn_slate", nil, 1.0)
    refs.studioBtn.lbl:SetFontColor((hasPayAlert or hasIdleCollect) and UITheme.C.gold or UITheme.C.white)
    if refs.crewDot then refs.crewDot:SetVisible(hasPayAlert or hasIdleCollect) end

    if p1.sleeping then
        refs.timeLbl:SetText(string.format("%s · 休息中", Clock.FormatTime(s.minute)))
        refs.timeLbl:SetFontColor(UITheme.C.green)
    elseif GameEngine.IsTimeFlowing(s) then
        refs.timeLbl:SetText(string.format("%s · %dx", Clock.FormatTime(s.minute), math.floor(s.speedMul or 1)))
        refs.timeLbl:SetFontColor(UITheme.C.cyan)
    else
        refs.timeLbl:SetText(string.format("%s · 待机", Clock.FormatTime(s.minute)))
        refs.timeLbl:SetFontColor(UITheme.C.amber)
    end
    local seat = Seats.Get(p1.seat)
    local eff = math.floor(Needs.Efficiency(s) * 100 + 0.5)
    local recentRate = State.GetRecentNetPerHour(s)
    refs.seatLbl:SetText(seat.name .. (p1.dualOpen and "·双开" or (" " .. Needs.SeatRateText(seat, seatFactor))))
    if refs.rateLbl then
        refs.rateLbl:SetText(string.format("实收 ¥%d/h", recentRate))
        refs.rateLbl:SetFontColor(recentRate > 0 and UITheme.C.green or (recentRate < 0 and UITheme.C.red or UITheme.C.textSub))
    end
    local buddyTag = ""
    if (p1.buddySlicesLeft or 0) > 0 and p1.activeBuddy and Npcs.BUDDIES[p1.activeBuddy] then
        buddyTag = " · 组队" .. Npcs.BUDDIES[p1.activeBuddy].name
    end
    local lagTag = p1.hallLagActive and "(卡顿)" or ""
    local sweetTag = (p1.girlfriend and (not p1.girlfriend.brokenUp) and (p1.girlfriend.todayDone or 0) >= 1) and "(甜)" or ""
    local doubleTag = (p1.adBuffs and (p1.adBuffs.doubleYieldMins or 0) > 0) and "·2×" or ""
    refs.effLbl:SetText((p1.nightPass and "包夜" or ("效率" .. eff .. "%" .. lagTag .. sweetTag .. doubleTag)) .. buddyTag)
    refs.effLbl:SetFontColor(p1.hallLagActive and UITheme.C.red or (doubleTag ~= "" and UITheme.C.gold or (p1.nightPass and UITheme.C.green or (eff < 60 and UITheme.C.red or UITheme.C.green))))

    if p1.strongDaysLeft > 0 then
        refs.actLbl:SetText("强哥工作室打工 剩" .. p1.strongDaysLeft .. "天")
        refs.actLbl:SetFontColor(UITheme.C.gold)
        refs.navWork.lbl:SetText("打工中")
    elseif p1.sleeping then
        refs.actLbl:SetText("休息中 · 恢复满精力")
        refs.actLbl:SetFontColor(UITheme.C.textSub)
        refs.navWork.lbl:SetText("开机")
    elseif p1.mustRest then
        refs.actLbl:SetText("精力耗尽 · 点下方去休息回满")
        refs.actLbl:SetFontColor(UITheme.C.red)
        refs.navWork.lbl:SetText("去休息")
    elseif p1.activity then
        local wins = p1.windows or {}
        local actWin = Work.GetActiveWindow(s)
        local elM, totM = Work.GetWindowProgress(actWin)
        if #wins >= 2 then
            refs.actLbl:SetText(string.format("多开(%d窗) %d/%d分 · 看电脑", #wins, elM, totM))
            refs.navWork.lbl:SetText(string.format("看电脑(%d)", #wins))
        else
            local g = Games.Get(p1.activity)
            if p1.activity == "boost" then
                refs.actLbl:SetText(string.format("代练中 %d/%d分", elM, totM))
            else
                refs.actLbl:SetText(string.format("%s %d/%d分", g.short, elM, totM))
            end
            refs.navWork.lbl:SetText("看电脑")
        end
        refs.actLbl:SetFontColor(UITheme.C.gold)
    elseif p1.pcOnline then
        local mins = math.floor(p1.pcSessionMinutes or 0)
        refs.actLbl:SetText(string.format("待机暂停 %02d:%02d · 点看电脑开工", math.floor(mins / 60), mins % 60))
        refs.actLbl:SetFontColor(UITheme.C.green)
        refs.navWork.lbl:SetText("看电脑")
    else
        refs.actLbl:SetText((s.tutorialStep == 4) and "引导：点下方「开机」上机" or "待机暂停 · 点「开机」上机")
        refs.actLbl:SetFontColor((s.tutorialStep == 4) and UITheme.C.gold or UITheme.C.cyan)
        refs.navWork.lbl:SetText("开机")
    end

    if refs.bootGuideBadge then
        refs.bootGuideBadge:SetVisible(s.tutorialStep == 4)
    end
end

local pulseT = 0
local cashPulseT = 0

function HudP1.PulseCash()
    cashPulseT = 0.34
end

function HudP1.GetCashTarget()
    if refs.cashPill and refs.cashPill.GetAbsoluteLayout then
        local l = refs.cashPill:GetAbsoluteLayout()
        if l and l.w > 0 and l.h > 0 then
            return l.x + l.w * 0.5, l.y + l.h * 0.5
        end
    end
    return nil, nil
end

function HudP1.Update(dt)
    local step = math.min(math.max(dt or 0, 0), 0.05)
    if cashPulseT > 0 and refs.cashPill then
        cashPulseT = math.max(0, cashPulseT - step)
        local sc = 1.0 + 0.14 * math.sin((cashPulseT / 0.34) * math.pi)
        refs.cashPill:SetStyle({ scale = sc })
    end
    local s = GameEngine.state
    if not s or s.phase ~= 1 or not refs.navWork or not refs.navWork.btn then return end
    if s.tutorialStep == 4 then
        pulseT = pulseT + step * 5.2
        local sc = 1.0 + 0.06 * math.sin(pulseT)
        refs.navWork.btn:SetStyle({ scale = sc })
        if refs.bootGuideBadge then refs.bootGuideBadge:SetVisible(true) end
    else
        if pulseT ~= 0 then
            pulseT = 0
            refs.navWork.btn:SetStyle({ scale = 1.0 })
        end
        if refs.bootGuideBadge then refs.bootGuideBadge:SetVisible(false) end
    end
end

function HudP1.SetVisible(vis)
    if rootPanel then rootPanel:SetVisible(vis) end
    if dockOverlay then dockOverlay:SetVisible(vis) end
    if vis then lastVer = -1; HudP1.Refresh() end
end

return HudP1
