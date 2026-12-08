-- ============================================================================
-- TaskModal: 「网吧任务」弹窗（南城上位履历 6 档 + 每日任务/满勤箱 + 30 项里程碑）
--   * 固定外框高度 548px，切页签 / 翻页 0px 高度跳变；严格复用 NineSlice 正式控件体系
--   * zIndex = 62，提供 Open / Close / IsOpen / Refresh / GetActiveTab 接口
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Tasks = require("phase1/Tasks")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local TaskModal = {}

local stateRef = nil
local callbacks = {}
local overlay_ = nil
local isOpen_ = false
local activeTab_ = "daily" -- "daily" | "milestone"
local milePage_ = 1
local MILE_PER_PAGE = 5

local refs = {
    card = nil,
    xpLbl = nil,
    tierBox = nil,
    tierBg = nil,
    tierTitleLbl = nil,
    tierRankLbl = nil,
    tierBar = nil,
    tierNextLbl = nil,
    tierBtn = nil,
    tabBtns = {},
    tabDots = {},
    dailyView = nil,
    mileView = nil,
    dailyRows = {},
    chestBg = nil,
    chestTitle = nil,
    chestDesc = nil,
    chestBtn = nil,
    mileRows = {},
    milePageLbl = nil,
    milePrevBtn = nil,
    mileNextBtn = nil,
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function notifyDirty(meta)
    if callbacks and callbacks.onAction then
        callbacks.onAction(meta)
    end
end

-- 40~44px 方形任务图标容器（与 SkillIconThumbV2 同风格）
local TaskIconBox = UI.Widget:Extend("TaskIconThumb")
function TaskIconBox:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/icons/nav_task.png"
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
end
function TaskIconBox:SetSource(src)
    self._src = UITheme.ResolvePath(src or "Textures/ui_hd/icons/nav_task.png")
end
function TaskIconBox:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local r = math.min(10, l.w * 0.22)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
    nvgFillColor(nvg, nvgRGBA(38, 46, 66, 235))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, self._src, l.x + 4, l.y + 4, l.w - 8, l.h - 8, 1.0, "contain")
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(146, 168, 208, 105))
    nvgStroke(nvg)
end

-- NanoVG 渐变履历进度条
local TaskXpBar = UI.Widget:Extend("TaskXpBar")
function TaskXpBar:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._ratio = 0
end
function TaskXpBar:SetRatio(r)
    self._ratio = math.max(0, math.min(1, tonumber(r) or 0))
end
function TaskXpBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 2 then return end
    local r = l.h * 0.5
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
    nvgFillColor(nvg, nvgRGBA(24, 30, 46, 230))
    nvgFill(nvg)
    local fw = math.max(self._ratio > 0.01 and l.h or 0, l.w * self._ratio)
    if fw > 1 then
        local drawW = math.min(l.w, fw)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, drawW, l.h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + drawW, l.y,
            nvgRGBA(78, 206, 248, 250), nvgRGBA(252, 206, 86, 255)))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeWidth(nvg, 0.8)
    nvgStrokeColor(nvg, nvgRGBA(168, 198, 238, 90))
    nvgStroke(nvg)
end

function TaskModal.Build(getStateFn, cbs)
    stateRef = getStateFn
    callbacks = cbs or {}

    local titleLbl = UI.Label {
        text = "网吧任务", fontSize = 17, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.xpLbl = UI.Label {
        text = "历练 0", fontSize = 13, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); TaskModal.Close() end,
    }

    -- 顶部「南城上位履历」主视觉卡片（84×84 无框透明主徽章 + 进度 + 领档）
    local heroBadge = UITheme.HDImage {
        src = "Textures/ui_hd/icons/task_resume.png", width = 84, height = 84, flexShrink = 0,
    }
    refs.tierTitleLbl = UI.Label {
        text = "南城新人", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.tierRankLbl = UI.Label {
        text = "0/6档", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    refs.tierBar = TaskXpBar { width = "100%", height = 8, flexShrink = 0 }
    refs.tierNextLbl = UI.Label {
        text = "晚晴+10情 · 网费+¥30", fontSize = 10, color = UITheme.C.green,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.tierBtn = UITheme.Button {
        text = "领档", variant = "gold", width = 60, height = 36, fontSize = 11.5, paddingHorizontal = 2, flexShrink = 0,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            local ok, res = Tasks.ClaimTier(s)
            if ok then
                notifyDirty(res)
                if not (res and res.enteredPhase2) then
                    TaskModal.Refresh()
                end
            end
        end,
    }
    refs.tierBg = UITheme.NineSlice { preset = "cell" }
    refs.tierBox = UI.Panel {
        width = "100%", height = 98, paddingHorizontal = 8, paddingVertical = 6, gap = 7,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.tierBg,
            heroBadge,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 5,
                children = {
                    UI.Row { width = "100%", gap = 4, alignItems = "center", children = { refs.tierTitleLbl, refs.tierRankLbl } },
                    refs.tierBar,
                    refs.tierNextLbl,
                },
            },
            refs.tierBtn,
        },
    }

    -- 页签切换（每日任务 / 里程碑）
    local tabDefs = {
        { id = "daily",     label = "每日任务" },
        { id = "milestone", label = "里程碑" },
    }
    local tabNodes = {}
    for ti, td in ipairs(tabDefs) do
        local dot = UITheme.RedDot { right = 2, top = 2 }
        local b = UITheme.Button {
            text = td.label, variant = (ti == 1) and "gold" or "slate",
            width = "100%", height = 32, fontSize = 12, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                activeTab_ = td.id
                TaskModal.Refresh()
            end,
        }
        local wrap = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 32, borderWidth = 0,
            backgroundColor = UITheme.C.transparent, overflow = "visible",
            children = { b, dot },
        }
        refs.tabBtns[td.id] = b
        refs.tabDots[td.id] = dot
        tabNodes[ti] = wrap
    end
    local tabBar = UI.Row {
        width = "100%", height = 32, gap = 6, paddingHorizontal = 2, flexShrink = 0,
        children = tabNodes,
    }

    -- 页签 1：每日任务（4 行固定卡片 + 底部满勤箱，总高固定 338px）
    local dailyCards = {}
    for di = 1, 4 do
        local icon = TaskIconBox { src = "Textures/ui_hd/icons/nav_work.png", width = 44, height = 44, flexShrink = 0 }
        local nameL = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local progL = UI.Label { text = "0/1", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local descL = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local rwdL  = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.green, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local bg    = UITheme.NineSlice { preset = "cell" }
        local btn   = UITheme.Button {
            text = "前往", variant = "slate", width = 58, height = 34, fontSize = 11.5, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                if not s then return end
                local list = Tasks.GetDailyTasks(s)
                local item = list[di]
                if not item then return end
                if item.ready then
                    if Tasks.ClaimDaily(s, item.cfg.id) then
                        notifyDirty()
                        TaskModal.Refresh()
                    end
                elseif not item.claimed and item.cfg.goRoute then
                    Audio.Play("wb_click")
                    TaskModal.Close()
                    if callbacks.onJumpRoute then
                        callbacks.onJumpRoute(item.cfg.goRoute)
                    end
                end
            end,
        }
        local box = UI.Panel {
            width = "100%", height = 66, paddingHorizontal = 8, paddingVertical = 5, gap = 7,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                bg,
                icon,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", gap = 4, alignItems = "center", children = { nameL, progL } },
                        descL,
                        rwdL,
                    },
                },
                btn,
            },
        }
        refs.dailyRows[di] = { box = box, bg = bg, icon = icon, nameL = nameL, progL = progL, descL = descL, rwdL = rwdL, btn = btn }
        dailyCards[di] = box
    end

    refs.chestBg = UITheme.NineSlice { preset = "cell" }
    refs.chestTitle = UI.Label {
        text = "每日满勤箱 0/3", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.chestDesc = UI.Label {
        text = "+30历练·+1点·老王+4·名+3", fontSize = 10, color = UITheme.C.cyan,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.chestBtn = UITheme.Button {
        text = "领箱", variant = "slate", width = 58, height = 34, fontSize = 11.5, paddingHorizontal = 2, flexShrink = 0,
        onClick = function()
            local s = stateRef and stateRef()
            if s and Tasks.ClaimDailyChest(s) then
                notifyDirty()
                TaskModal.Refresh()
            end
        end,
    }
    local chestBox = UI.Panel {
        width = "100%", height = 52, paddingHorizontal = 8, paddingVertical = 5, gap = 7,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.chestBg,
            UITheme.HDImage { src = "Textures/ui_hd/icons/task_chest.png", width = 40, height = 40, flexShrink = 0 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                children = { refs.chestTitle, refs.chestDesc },
            },
            refs.chestBtn,
        },
    }

    refs.dailyView = UI.Column {
        width = "100%", height = 338, gap = 6, flexShrink = 0,
        children = { dailyCards[1], dailyCards[2], dailyCards[3], dailyCards[4], chestBox },
    }

    -- 页签 2：里程碑（5 行定高卡片 + 显式上下翻页栏，总高同样 338px，零高度跳变）
    local mileCards = {}
    for mi = 1, MILE_PER_PAGE do
        local mBg   = UITheme.NineSlice { preset = "cell" }
        local mIcon = TaskIconBox { src = "Textures/ui_hd/icons/achieve.png", width = 40, height = 40, flexShrink = 0 }
        local mName = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local mProg = UI.Label { text = "0/1", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local mDesc = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local mBonus = UI.Label { text = "", fontSize = 10, color = UITheme.C.green, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local mBtn  = UITheme.Button {
            text = "领+1点", variant = "gold", width = 62, height = 32, fontSize = 11, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                if not s then return end
                local sorted = Skills.GetSortedMilestones(s)
                local idx = (milePage_ - 1) * MILE_PER_PAGE + mi
                local item = sorted[idx]
                if item and Skills.ClaimMilestone(s, item.cfg.id) then
                    notifyDirty()
                    TaskModal.Refresh()
                end
            end,
        }
        local rowContent = UI.Row {
            width = "100%", height = "100%", gap = 7, alignItems = "center",
            children = {
                mIcon,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", gap = 4, alignItems = "center", children = { mName, mProg } },
                        mDesc,
                        mBonus,
                    },
                },
                mBtn,
            },
        }
        local box = UI.Panel {
            width = "100%", height = 58, paddingHorizontal = 8, paddingVertical = 4,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { mBg, rowContent },
        }
        refs.mileRows[mi] = {
            box = box, bg = mBg, content = rowContent,
            mIcon = mIcon, mName = mName, mProg = mProg, mDesc = mDesc, mBonus = mBonus, mBtn = mBtn,
        }
        mileCards[mi] = box
    end

    refs.milePrevBtn = UITheme.Button {
        text = "上页", variant = "slate", width = 76, height = 28, fontSize = 12, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            if milePage_ > 1 then milePage_ = milePage_ - 1; TaskModal.Refresh() end
        end,
    }
    refs.milePageLbl = UI.Label {
        text = "1 / 6", fontSize = 12, color = UITheme.C.textSub,
        flexGrow = 1, flexBasis = 0, textAlign = "center", whiteSpace = "nowrap",
    }
    refs.mileNextBtn = UITheme.Button {
        text = "下页", variant = "slate", width = 76, height = 28, fontSize = 12, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            local totalPages = math.max(1, math.ceil(#Skills.MILESTONES / MILE_PER_PAGE))
            if milePage_ < totalPages then milePage_ = milePage_ + 1; TaskModal.Refresh() end
        end,
    }

    refs.mileView = UI.Column {
        width = "100%", height = 338, gap = 4, flexShrink = 0,
        children = {
            UI.Column { width = "100%", height = 306, gap = 4, flexShrink = 0, children = mileCards },
            UI.Row {
                width = "100%", height = 28, gap = 6, paddingHorizontal = 2, alignItems = "center", flexShrink = 0,
                children = { refs.milePrevBtn, refs.milePageLbl, refs.mileNextBtn },
            },
        },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 358, height = 548, padding = 12, gap = 8,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 32, paddingHorizontal = 2, alignItems = "center", gap = 6, children = { titleLbl, refs.xpLbl, closeBtn } },
            refs.tierBox,
            tabBar,
            refs.dailyView,
            refs.mileView,
        },
    }
    refs.card = card

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 62, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function() Audio.Play("wb_click"); TaskModal.Close() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    setVis(refs.mileView, false)
    return overlay_
end

function TaskModal.Open(tab)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    Tasks.Ensure(s)
    if tab == "daily" or tab == "milestone" then
        activeTab_ = tab
    else
        local _, dailyReady, mileReady = Tasks.CountAlerts(s)
        if dailyReady > 0 then
            activeTab_ = "daily"
        elseif mileReady > 0 then
            activeTab_ = "milestone"
        else
            activeTab_ = activeTab_ or "daily"
        end
    end
    milePage_ = 1
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    TaskModal.Refresh()
end

function TaskModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
end

function TaskModal.IsOpen()
    return isOpen_
end

function TaskModal.GetActiveTab()
    return activeTab_
end

function TaskModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end

    local _, dailyReady, mileReady = Tasks.CountAlerts(s)
    local ov = Tasks.GetTierOverview(s)

    refs.xpLbl:SetText("历练 " .. tostring(ov.xp or 0))
    refs.tierTitleLbl:SetText(ov.displayTitle or "南城新人")
    refs.tierRankLbl:SetText(string.format("%d/%d档", ov.displayRank or 0, #Tasks.TIERS))

    if ov.allClaimed then
        refs.tierBar:SetRatio(1.0)
        refs.tierNextLbl:SetText("南城履历已全满 · 干股分红进行中")
        refs.tierNextLbl:SetFontColor(UITheme.C.gold)
        refs.tierBg:SetPreset("cell", nil, 1.0)
        refs.tierBtn:SetLabel("已满档")
        refs.tierBtn:SetVariant("slate")
        refs.tierBtn:SetBtnDisabled(true)
    else
        local t = ov.claimableTier or ov.nextTier
        local req = math.max(1, (t and t.xpReq) or 30)
        refs.tierBar:SetRatio((ov.xp or 0) / req)
        refs.tierNextLbl:SetText(UITheme.Utf8Trunc((t and t.rewardText) or "", 22))
        if ov.claimableTier then
            refs.tierNextLbl:SetFontColor(UITheme.C.gold)
            refs.tierBg:SetPreset("cell_sel", nil, 1.0)
            refs.tierBtn:SetLabel("领档")
            refs.tierBtn:SetVariant("gold")
            refs.tierBtn:SetBtnDisabled(false)
        else
            refs.tierNextLbl:SetFontColor(UITheme.C.green)
            refs.tierBg:SetPreset("cell", nil, 1.0)
            refs.tierBtn:SetLabel(string.format("%d/%d", math.min(req, ov.xp or 0), req))
            refs.tierBtn:SetVariant("slate")
            refs.tierBtn:SetBtnDisabled(true)
        end
    end

    if refs.tabBtns.daily then
        refs.tabBtns.daily:SetLabel(dailyReady > 0 and ("每日(" .. dailyReady .. ")") or "每日任务")
        refs.tabBtns.daily:SetVariant(activeTab_ == "daily" and "gold" or "slate")
    end
    if refs.tabBtns.milestone then
        refs.tabBtns.milestone:SetLabel(mileReady > 0 and ("里程碑(" .. mileReady .. ")") or "里程碑")
        refs.tabBtns.milestone:SetVariant(activeTab_ == "milestone" and "gold" or "slate")
    end
    if refs.tabDots.daily then refs.tabDots.daily:SetVisible(dailyReady > 0) end
    if refs.tabDots.milestone then refs.tabDots.milestone:SetVisible(mileReady > 0) end

    local inDaily = (activeTab_ == "daily")
    setVis(refs.dailyView, inDaily)
    setVis(refs.mileView, not inDaily)

    if inDaily then
        local list = Tasks.GetDailyTasks(s)
        for di = 1, 4 do
            local row = refs.dailyRows[di]
            local it = list[di]
            if it then
                row.icon:SetSource(it.cfg.icon or "Textures/ui_hd/icons/nav_task.png")
                row.nameL:SetText(it.cfg.name or "")
                row.progL:SetText(string.format("%d/%d", it.cur, it.target))
                row.progL:SetFontColor(it.ready and UITheme.C.green or (it.claimed and UITheme.C.textDim or UITheme.C.cyan))
                row.descL:SetText(UITheme.Utf8Trunc(it.cfg.desc or "", 15))
                row.rwdL:SetText(UITheme.Utf8Trunc(it.cfg.rewardText or "", 16))
                row.bg:SetPreset(it.ready and "cell_sel" or "cell", nil, 1.0)
                if it.claimed then
                    row.btn:SetLabel("已领")
                    row.btn:SetVariant("slate")
                    row.btn:SetBtnDisabled(true)
                elseif it.ready then
                    row.btn:SetLabel("领奖")
                    row.btn:SetVariant("gold")
                    row.btn:SetBtnDisabled(false)
                else
                    row.btn:SetLabel("前往")
                    row.btn:SetVariant("cyan")
                    row.btn:SetBtnDisabled(false)
                end
            end
        end

        local chest = Tasks.GetChestStatus(s)
        refs.chestTitle:SetText(string.format("每日满勤箱  %d/%d", math.min(chest.req, chest.doneCount), chest.req))
        refs.chestDesc:SetText(UITheme.Utf8Trunc(chest.rewardText or "", 24))
        refs.chestBg:SetPreset(chest.ready and "cell_sel" or "cell", nil, 1.0)
        if chest.claimed then
            refs.chestBtn:SetLabel("已领")
            refs.chestBtn:SetVariant("slate")
            refs.chestBtn:SetBtnDisabled(true)
        elseif chest.ready then
            refs.chestBtn:SetLabel("领箱")
            refs.chestBtn:SetVariant("gold")
            refs.chestBtn:SetBtnDisabled(false)
        else
            refs.chestBtn:SetLabel(string.format("%d/%d", chest.doneCount, chest.req))
            refs.chestBtn:SetVariant("slate")
            refs.chestBtn:SetBtnDisabled(true)
        end
    else
        local sorted = Skills.GetSortedMilestones(s)
        local totalPages = math.max(1, math.ceil(#sorted / MILE_PER_PAGE))
        milePage_ = math.max(1, math.min(totalPages, milePage_))
        local startIdx = (milePage_ - 1) * MILE_PER_PAGE
        for mi = 1, MILE_PER_PAGE do
            local row = refs.mileRows[mi]
            local st = sorted[startIdx + mi]
            if st then
                local m = st.cfg
                local bonus = Skills.GetMilestoneBonus(m)
                row.bg:SetVisible(true)
                row.content:SetVisible(true)
                row.bg:SetPreset(st.ready and "cell_sel" or "cell", nil, 1.0)
                row.mIcon:SetSource((st.ready or st.claimed) and "Textures/ui_hd/icons/achieve.png" or "Textures/ui_hd/icons/star.png")
                row.mName:SetText(m.name or "")
                row.mProg:SetText(string.format("%d/%d", st.cur, st.target))
                row.mProg:SetFontColor(st.ready and UITheme.C.green or (st.claimed and UITheme.C.textDim or UITheme.C.cyan))
                row.mDesc:SetText(UITheme.Utf8Trunc(m.desc or "", 16))
                row.mBonus:SetText(UITheme.Utf8Trunc(string.format("+%d点 · %s", m.rewardPts or 1, bonus.text or ""), 17))
                if st.claimed then
                    row.mBtn:SetLabel("已领")
                    row.mBtn:SetVariant("slate")
                    row.mBtn:SetBtnDisabled(true)
                elseif st.ready then
                    row.mBtn:SetLabel("领+" .. (m.rewardPts or 1) .. "点")
                    row.mBtn:SetVariant("gold")
                    row.mBtn:SetBtnDisabled(false)
                else
                    row.mBtn:SetLabel("+" .. (m.rewardPts or 1) .. "点")
                    row.mBtn:SetVariant("slate")
                    row.mBtn:SetBtnDisabled(true)
                end
            else
                row.bg:SetVisible(false)
                row.content:SetVisible(false)
            end
        end
        refs.milePageLbl:SetText(string.format("%d / %d", milePage_, totalPages))
        refs.milePrevBtn:SetBtnDisabled(milePage_ <= 1)
        refs.mileNextBtn:SetBtnDisabled(milePage_ >= totalPages)
    end
end

return TaskModal
