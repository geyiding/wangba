-- ============================================================================
-- SkillModal: 视觉图标优先技能养成与成就里程碑（图标+等级条+精简数值，去大段描述）
--   * zIndex = 62，保留 Open / Close / IsOpen / Refresh 接口
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local SkillModal = {}

local stateRef = nil
local onActionCb = nil
local overlay_ = nil
local isOpen_ = false
local activeCat_ = "life" -- "life" | "work" | "social" | "ach"
local achPage_ = 1
local ACH_PER_PAGE = 5

local SKILL_ICONS = {
    iron_body     = "Textures/ui_hd/icons/nav_sleep.png",
    iron_stomach  = "Textures/ui_hd/icons/item_noodle_egg.png",
    frugal_living = "Textures/ui_hd/icons/cash.png",
    fast_recovery = "Textures/ui_hd/icons/item_redbull.png",
    apm_master    = "Textures/ui_hd/gear/gear_mouse.png",
    macro_ops     = "Textures/ui_hd/gear/gear_monitor.png",
    rank_carry    = "Textures/ui_hd/icons/cover_boost.png",
    market_sense  = "Textures/ui_hd/icons/market.png",
    sweet_talk    = "Textures/ui_hd/icons/phone.png",
    team_leader   = "Textures/ui_hd/icons/nav_staff.png",
    boss_network  = "Textures/ui_hd/icons/gold.png",
    abiao_shield  = "Textures/ui_hd/icons/complaint.png",
}

local refs = {
    card = nil,
    ptsLbl = nil,
    sumLbl = nil,
    tabBtns = {},
    tabDots = {},
    skillsView = nil,
    achView = nil,
    cards = {},
    achCards = {},
    achPageLbl = nil,
    achPrevBtn = nil,
    achNextBtn = nil,
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function notifyDirty()
    if onActionCb then onActionCb() end
end

local SkillIconBox = UI.Widget:Extend("SkillIconThumbV2")
function SkillIconBox:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/icons/star.png"
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
end
function SkillIconBox:SetSource(src)
    self._src = UITheme.ResolvePath(src or "Textures/ui_hd/icons/star.png")
end
function SkillIconBox:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local r = math.min(10, l.w * 0.22)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
    nvgFillColor(nvg, nvgRGBA(38, 46, 66, 235))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, self._src, l.x + 5, l.y + 5, l.w - 10, l.h - 10, 1.0, "contain")
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(146, 168, 208, 105))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

local LevelBar = UI.Widget:Extend("SkillLevelBarV2")
function LevelBar:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._lv = 0
    self._maxLv = 5
end
function LevelBar:SetLevel(lv, maxLv)
    self._lv = lv or 0
    self._maxLv = maxLv or 5
end
function LevelBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 2 then return end
    local n = math.max(1, self._maxLv or 5)
    local gap = 4
    local pipW = (l.w - gap * (n - 1)) / n
    for i = 1, n do
        local px = l.x + (i - 1) * (pipW + gap)
        local filled = i <= (self._lv or 0)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, px, l.y, pipW, l.h, 2.5)
        if filled then
            nvgFillColor(nvg, nvgRGBA(252, 206, 86, 248))
        else
            nvgFillColor(nvg, nvgRGBA(46, 54, 72, 210))
        end
        nvgFill(nvg)
    end
end

function SkillModal.Build(getStateFn, onAction)
    stateRef = getStateFn
    onActionCb = onAction

    local titleLbl = UI.Label {
        text = "技能养成", fontSize = 17, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.ptsLbl = UI.Label {
        text = "技能点 0", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); SkillModal.Close() end,
    }

    refs.sumLbl = UI.Label {
        text = "总等级 Lv.0/60 · 成就 0/24", fontSize = 11.5, color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    local sumPill = UI.Panel {
        width = "100%", height = 26, paddingHorizontal = 8, justifyContent = "center", alignItems = "center",
        flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "pill", accent = "cyan" }, refs.sumLbl },
    }

    local tabNodes = {}
    for ti, cat in ipairs(Skills.CATEGORIES) do
        local dot = UITheme.RedDot { right = 2, top = 2 }
        local b = UITheme.Button {
            text = cat.name, variant = (ti == 1) and "gold" or "slate",
            width = "100%", height = 32, fontSize = 11.5, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                activeCat_ = cat.id
                SkillModal.Refresh()
            end,
        }
        local wrap = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 32, borderWidth = 0,
            backgroundColor = UITheme.C.transparent, overflow = "visible",
            children = { b, dot },
        }
        refs.tabBtns[cat.id] = b
        refs.tabDots[cat.id] = dot
        tabNodes[ti] = wrap
    end
    local tabBar = UI.Row {
        width = "100%", height = 32, gap = 6, paddingHorizontal = 2, flexShrink = 0,
        children = tabNodes,
    }

    -- 1. 技能卡片（48x48 图标 + 名称等级 + 进度格 + 1行核心属性 + 升级按钮）
    local cardNodes = {}
    for ci = 1, 4 do
        local iconBox = SkillIconBox { src = "Textures/ui_hd/icons/star.png", width = 48, height = 48, flexShrink = 0 }
        local nm = UI.Label { text = "", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local lvL = UI.Label { text = "Lv.0/5", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local bar = LevelBar { width = "100%", height = 6, flexShrink = 0 }
        local effL = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.green, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
        local btn = UITheme.Button {
            text = "升 1点", variant = "gold", width = 72, height = 36, fontSize = 12, paddingHorizontal = 3, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local list = Skills.GetByCategory(activeCat_)
                local d = list[ci]
                if s and d and Skills.Upgrade(s, d.id) then
                    notifyDirty()
                    SkillModal.Refresh()
                end
            end,
        }
        local box = UI.Panel {
            width = "100%", height = 84, paddingHorizontal = 10, paddingVertical = 7, gap = 9,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                iconBox,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 5,
                    children = {
                        UI.Row { width = "100%", gap = 4, alignItems = "center", children = { nm, lvL } },
                        bar,
                        effL,
                    },
                },
                btn,
            },
        }
        refs.cards[ci] = { box = box, iconBox = iconBox, nm = nm, lvL = lvL, bar = bar, effL = effL, btn = btn }
        cardNodes[ci] = box
    end
    refs.skillsView = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 7, children = cardNodes } },
    }

    -- 2. 成就里程碑卡片（40x40 奖杯/星标 + 标题进度 + 精简目标 + 领点钮）
    local achNodes = {}
    for ai = 1, ACH_PER_PAGE do
        local aIcon = SkillIconBox { src = "Textures/ui_hd/icons/achieve.png", width = 40, height = 40, flexShrink = 0 }
        local aName = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local aProg = UI.Label { text = "0/1", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local aDesc = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local aBtn = UITheme.Button {
            text = "领 +1点", variant = "gold", width = 72, height = 34, fontSize = 11.5, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                if not s then return end
                local sorted = Skills.GetSortedMilestones(s)
                local idx = (achPage_ - 1) * ACH_PER_PAGE + ai
                local item = sorted[idx]
                if item and Skills.ClaimMilestone(s, item.cfg.id) then
                    notifyDirty()
                    SkillModal.Refresh()
                end
            end,
        }
        local box = UI.Panel {
            width = "100%", height = 60, paddingHorizontal = 9, paddingVertical = 6, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                aIcon,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3,
                    children = {
                        UI.Row { width = "100%", gap = 4, alignItems = "center", children = { aName, aProg } },
                        aDesc,
                    },
                },
                aBtn,
            },
        }
        refs.achCards[ai] = { box = box, aIcon = aIcon, aName = aName, aProg = aProg, aDesc = aDesc, aBtn = aBtn }
        achNodes[ai] = box
    end

    refs.achPrevBtn = UITheme.Button {
        text = "上页", variant = "slate", width = 76, height = 30, fontSize = 12, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            if achPage_ > 1 then achPage_ = achPage_ - 1; SkillModal.Refresh() end
        end,
    }
    refs.achPageLbl = UI.Label {
        text = "1 / 5", fontSize = 12, color = UITheme.C.textSub,
        flexGrow = 1, flexBasis = 0, textAlign = "center", whiteSpace = "nowrap",
    }
    refs.achNextBtn = UITheme.Button {
        text = "下页", variant = "slate", width = 76, height = 30, fontSize = 12, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            local totalPages = math.max(1, math.ceil(#Skills.MILESTONES / ACH_PER_PAGE))
            if achPage_ < totalPages then achPage_ = achPage_ + 1; SkillModal.Refresh() end
        end,
    }

    refs.achView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                children = { UI.Column { width = "100%", gap = 6, children = achNodes } },
            },
            UI.Row {
                width = "100%", height = 30, gap = 6, paddingHorizontal = 2, alignItems = "center", flexShrink = 0,
                children = { refs.achPrevBtn, refs.achPageLbl, refs.achNextBtn },
            },
        },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 358, height = 516, padding = 12, gap = 8,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 32, paddingHorizontal = 2, alignItems = "center", gap = 6, children = { titleLbl, refs.ptsLbl, closeBtn } },
            sumPill,
            tabBar,
            refs.skillsView,
            refs.achView,
        },
    }
    refs.card = card

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 62, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function() Audio.Play("wb_click"); SkillModal.Close() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function SkillModal.Open(cat)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    Skills.Ensure(s)
    if cat == "life" or cat == "work" or cat == "social" or cat == "ach" then
        activeCat_ = cat
    elseif Skills.CountClaimableMilestones(s) > 0 and (Skills.Ensure(s).pts or 0) == 0 then
        activeCat_ = "ach"
    else
        activeCat_ = activeCat_ or "life"
    end
    achPage_ = 1
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    SkillModal.Refresh()
end

function SkillModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
end

function SkillModal.IsOpen()
    return isOpen_
end

function SkillModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    local tl = Skills.Ensure(s)
    local totLv, totMax = Skills.GetTotalLevel(s)
    local readyAch, claimedAch = Skills.CountClaimableMilestones(s)

    refs.ptsLbl:SetText("技能点 " .. tostring(math.floor(tl.pts or 0)))
    refs.sumLbl:SetText(string.format("Lv.%d/%d · 成就 %d/%d%s", totLv, totMax, claimedAch, #Skills.MILESTONES, readyAch > 0 and (" · 可领" .. readyAch) or ""))

    for _, cat in ipairs(Skills.CATEGORIES) do
        local b = refs.tabBtns[cat.id]
        local dot = refs.tabDots[cat.id]
        if b then
            if cat.id == "ach" then
                b:SetLabel(readyAch > 0 and ("成就(" .. readyAch .. ")") or "成就")
            else
                local curC, maxC = Skills.GetTotalLevel(s, cat.id)
                b:SetLabel(string.format("%s%d/%d", cat.name:sub(1, 6), curC, maxC))
            end
            b:SetVariant((activeCat_ == cat.id) and "gold" or "slate")
        end
        if dot then
            if cat.id == "ach" then
                dot:SetVisible(readyAch > 0)
            else
                dot:SetVisible(Skills.HasUpgradeable(s, cat.id))
            end
        end
    end

    local inAch = (activeCat_ == "ach")
    setVis(refs.skillsView, not inAch)
    setVis(refs.achView, inAch)

    if not inAch then
        local list = Skills.GetByCategory(activeCat_)
        for ci = 1, 4 do
            local row = refs.cards[ci]
            local d = list[ci]
            if d then
                setVis(row.box, true)
                local lv = Skills.GetLevel(s, d.id)
                local maxLv = d.maxLv or 5
                local canUp = Skills.CanUpgrade(s, d.id)
                local needPts = Skills.GetUpgradeCost(s, d.id)
                row.iconBox:SetSource(SKILL_ICONS[d.id] or "Textures/ui_hd/icons/star.png")
                row.nm:SetText(d.name)
                row.lvL:SetText(string.format("Lv.%d/%d", lv, maxLv))
                row.lvL:SetFontColor(lv >= maxLv and UITheme.C.gold or UITheme.C.cyan)
                row.bar:SetLevel(lv, maxLv)
                local curText = ""
                if lv <= 0 then
                    curText = "下级：" .. (d.effShort and d.effShort(1) or "")
                elseif lv >= maxLv then
                    curText = "已满：" .. (d.effShort and d.effShort(lv) or "")
                else
                    curText = string.format("当前：%s\n下级：%s", d.effShort and d.effShort(lv) or "", d.effShort and d.effShort(lv + 1) or "")
                end
                row.effL:SetText(curText)
                row.effL:SetFontColor(lv > 0 and UITheme.C.green or UITheme.C.cyan)
                if lv >= maxLv then
                    row.btn:SetLabel("满级")
                    row.btn:SetVariant("slate")
                    row.btn:SetBtnDisabled(true)
                elseif canUp then
                    row.btn:SetLabel("升 " .. needPts .. "点")
                    row.btn:SetVariant("gold")
                    row.btn:SetBtnDisabled(false)
                else
                    row.btn:SetLabel("需" .. needPts .. "点")
                    row.btn:SetVariant("slate")
                    row.btn:SetBtnDisabled(true)
                end
            else
                setVis(row.box, false)
            end
        end
    else
        local sorted = Skills.GetSortedMilestones(s)
        local totalPages = math.max(1, math.ceil(#sorted / ACH_PER_PAGE))
        achPage_ = math.max(1, math.min(totalPages, achPage_))
        local startIdx = (achPage_ - 1) * ACH_PER_PAGE
        for ai = 1, ACH_PER_PAGE do
            local row = refs.achCards[ai]
            local st = sorted[startIdx + ai]
            if st then
                setVis(row.box, true)
                local m = st.cfg
                row.aIcon:SetSource((st.ready or st.claimed) and "Textures/ui_hd/icons/achieve.png" or "Textures/ui_hd/icons/star.png")
                row.aName:SetText(m.name)
                row.aProg:SetText(string.format("%d/%d", st.cur, st.target))
                row.aProg:SetFontColor(st.ready and UITheme.C.green or (st.claimed and UITheme.C.textDim or UITheme.C.cyan))
                row.aDesc:SetText(UITheme.Utf8Trunc(m.desc, 16))
                if st.claimed then
                    row.aBtn:SetLabel("已领")
                    row.aBtn:SetVariant("slate")
                    row.aBtn:SetBtnDisabled(true)
                elseif st.ready then
                    row.aBtn:SetLabel("领 +" .. m.rewardPts .. "点")
                    row.aBtn:SetVariant("gold")
                    row.aBtn:SetBtnDisabled(false)
                else
                    row.aBtn:SetLabel("+" .. m.rewardPts .. "点")
                    row.aBtn:SetVariant("slate")
                    row.aBtn:SetBtnDisabled(true)
                end
            else
                setVis(row.box, false)
            end
        end
        refs.achPageLbl:SetText(string.format("%d / %d", achPage_, totalPages))
        refs.achPrevBtn:SetBtnDisabled(achPage_ <= 1)
        refs.achNextBtn:SetBtnDisabled(achPage_ >= totalPages)
    end
end

return SkillModal
