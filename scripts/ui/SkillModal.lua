-- ============================================================================
-- SkillModal: 三系可升级技能养成界面（生活生存 / 搬砖技艺 / 人脉经营）
--   * zIndex = 62，列表浏览 + 独立进修详情双阶段，支持「常规升级」与「耗精省钱苦练」
--   * 全控件复用，增量刷新，严禁 Emoji 与截断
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
local activeCat_ = "life" -- "life" | "work" | "social"
local selectedId_ = nil

local refs = {
    card = nil,
    ptsLbl = nil,
    sumLbl = nil,
    tabBtns = {},
    tabDots = {},
    listView = nil,
    detailView = nil,
    cards = {},
    detTitle = nil,
    detCatTag = nil,
    detLvTag = nil,
    detDesc = nil,
    detCurLbl = nil,
    detNextLbl = nil,
    detMaxLbl = nil,
    detBtnNormal = nil,
    detBtnFocus = nil,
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

local LevelBar = UI.Widget:Extend("SkillLevelBar")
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
    local gap = 3
    local pipW = (l.w - gap * (n - 1)) / n
    for i = 1, n do
        local px = l.x + (i - 1) * (pipW + gap)
        local filled = i <= (self._lv or 0)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, px, l.y, pipW, l.h, 2)
        if filled then
            nvgFillColor(nvg, nvgRGBA(255, 206, 86, 240))
        else
            nvgFillColor(nvg, nvgRGBA(38, 52, 86, 200))
        end
        nvgFill(nvg)
    end
end

function SkillModal.Build(getStateFn, onAction)
    stateRef = getStateFn
    onActionCb = onAction

    local titleLbl = UI.Label {
        text = "技能养成 · 实力进修", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.ptsLbl = UI.Label {
        text = "历练 2", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 30, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); SkillModal.Close() end,
    }

    refs.sumLbl = UI.Label {
        text = "总等级 Lv.0/60 · 现金 ¥68", fontSize = 11, fontWeight = "bold", color = UITheme.C.text,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    local sumPill = UI.Panel {
        width = "100%", height = 26, paddingHorizontal = 8, justifyContent = "center", alignItems = "center",
        flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "pill", accent = "cyan" }, refs.sumLbl },
    }

    local tabNodes = {}
    for ti, cat in ipairs(Skills.CATEGORIES) do
        local dot = UITheme.RedDot { right = 3, top = 2 }
        local b = UITheme.Button {
            text = cat.name, variant = (ti == 1) and "gold" or "slate",
            width = "100%", height = 30, fontSize = 11, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                selectedId_ = nil
                activeCat_ = cat.id
                SkillModal.Refresh()
            end,
        }
        local wrap = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 30, borderWidth = 0,
            backgroundColor = UITheme.C.transparent, overflow = "visible",
            children = { b, dot },
        }
        refs.tabBtns[cat.id] = b
        refs.tabDots[cat.id] = dot
        tabNodes[ti] = wrap
    end
    local tabBar = UI.Row {
        width = "100%", height = 30, gap = 5, paddingHorizontal = 2, flexShrink = 0,
        children = tabNodes,
    }

    -- -----------------------------------------------------------------------
    -- Stage A: 技能列表（每系固定4项卡片复用，零重造）
    -- -----------------------------------------------------------------------
    local cardNodes = {}
    for ci = 1, 4 do
        local nm = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local lvL = UI.Label { text = "Lv.0/5", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local bar = LevelBar { width = "100%", height = 5, flexShrink = 0 }
        local effL = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local btn = UITheme.Button {
            text = "进修", variant = "gold", width = 70, height = 30, fontSize = 11, paddingHorizontal = 3, flexShrink = 0,
            onClick = function()
                local list = Skills.GetByCategory(activeCat_)
                local d = list[ci]
                if d then
                    Audio.Play("wb_click")
                    selectedId_ = d.id
                    SkillModal.Refresh()
                end
            end,
        }
        local box = UI.Panel {
            width = "100%", height = 74, paddingHorizontal = 9, paddingVertical = 6, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            onClick = function()
                local list = Skills.GetByCategory(activeCat_)
                local d = list[ci]
                if d then
                    Audio.Play("wb_click")
                    selectedId_ = d.id
                    SkillModal.Refresh()
                end
            end,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4,
                    children = {
                        UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { nm, lvL } },
                        bar,
                        effL,
                    },
                },
                btn,
            },
        }
        refs.cards[ci] = { box = box, nm = nm, lvL = lvL, bar = bar, effL = effL, btn = btn }
        cardNodes[ci] = box
    end
    refs.listView = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 6, children = cardNodes } },
    }

    -- -----------------------------------------------------------------------
    -- Stage B: 独立升级详情画页（自由选：常规升级 vs 耗精苦练省钱）
    -- -----------------------------------------------------------------------
    refs.detTitle = UI.Label { text = "", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.detLvTag = UI.Label { text = "Lv.0 / 5", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    refs.detCatTag = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.amber, width = "100%", whiteSpace = "nowrap" }
    refs.detDesc = UI.Label { text = "", fontSize = 11, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.35 }

    refs.detCurLbl = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
    refs.detNextLbl = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.green, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
    refs.detMaxLbl = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.amber, width = "100%", whiteSpace = "normal", lineHeight = 1.3 }

    refs.detBtnNormal = UITheme.Button {
        text = "常规升级", variant = "gold", width = "100%", height = 38, fontSize = 11.5, flexShrink = 0,
        onClick = function()
            local s = stateRef and stateRef()
            if s and selectedId_ and Skills.Upgrade(s, selectedId_, false) then
                notifyDirty()
                SkillModal.Refresh()
            end
        end,
    }
    refs.detBtnFocus = UITheme.Button {
        text = "耗6精苦练省钱", variant = "cyan", width = "100%", height = 38, fontSize = 11.5, flexShrink = 0,
        onClick = function()
            local s = stateRef and stateRef()
            if s and selectedId_ and Skills.Upgrade(s, selectedId_, true) then
                notifyDirty()
                SkillModal.Refresh()
            end
        end,
    }

    refs.detailView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 8, justifyContent = "space-between",
        children = {
            UI.Panel {
                width = "100%", padding = 10, gap = 4, flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    UI.Row { width = "100%", paddingHorizontal = 2, gap = 6, alignItems = "center", children = { refs.detTitle, refs.detLvTag } },
                    refs.detCatTag,
                    refs.detDesc,
                },
            },
            UI.Panel {
                width = "100%", padding = 10, gap = 5, flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell" },
                    refs.detCurLbl,
                    refs.detNextLbl,
                    refs.detMaxLbl,
                },
            },
            UI.Column {
                width = "100%", gap = 6, flexShrink = 0,
                children = { refs.detBtnNormal, refs.detBtnFocus },
            },
            UITheme.Button {
                text = "‹ 返回技能列表", variant = "slate", width = "100%", height = 32, fontSize = 11.5, flexShrink = 0,
                onClick = function()
                    Audio.Play("wb_click")
                    selectedId_ = nil
                    SkillModal.Refresh()
                end,
            },
        },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 358, height = 508, padding = 10, gap = 7,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 30, paddingHorizontal = 2, alignItems = "center", gap = 6, children = { titleLbl, refs.ptsLbl, closeBtn } },
            sumPill,
            tabBar,
            refs.listView,
            refs.detailView,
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

function SkillModal.Open(catOrId)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    Skills.Ensure(s)
    if catOrId and Skills.GetDef(catOrId) then
        local d = Skills.GetDef(catOrId)
        activeCat_ = d.cat
        selectedId_ = d.id
    elseif catOrId == "life" or catOrId == "work" or catOrId == "social" then
        activeCat_ = catOrId
        selectedId_ = nil
    else
        selectedId_ = nil
    end
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    SkillModal.Refresh()
end

function SkillModal.Close()
    isOpen_ = false
    selectedId_ = nil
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

    refs.ptsLbl:SetText("历练 " .. tostring(math.floor(tl.pts or 0)))
    refs.sumLbl:SetText(string.format("总等级 Lv.%d/%d · 现金 %s · 精力%d", totLv, totMax, UITheme.FormatCash(s.cash), math.floor(s.p1.st.en or 0)))

    for _, cat in ipairs(Skills.CATEGORIES) do
        local curC, maxC = Skills.GetTotalLevel(s, cat.id)
        local b = refs.tabBtns[cat.id]
        local dot = refs.tabDots[cat.id]
        if b then
            b:SetLabel(string.format("%s %d/%d", cat.name:sub(1, 6), curC, maxC))
            b:SetVariant((not selectedId_ and activeCat_ == cat.id) and "gold" or "slate")
        end
        if dot then
            dot:SetVisible(Skills.HasUpgradeable(s, cat.id))
        end
    end

    local inDetail = (selectedId_ ~= nil)
    setVis(refs.listView, not inDetail)
    setVis(refs.detailView, inDetail)

    if not inDetail then
        local list = Skills.GetByCategory(activeCat_)
        for ci = 1, 4 do
            local row = refs.cards[ci]
            local d = list[ci]
            if d then
                setVis(row.box, true)
                local lv = Skills.GetLevel(s, d.id)
                local maxLv = d.maxLv or 5
                local canUp = Skills.CanUpgrade(s, d.id, false)
                local cCost, pCost = Skills.GetUpgradeCost(s, d.id, false)
                row.nm:SetText(d.name)
                row.lvL:SetText(string.format("Lv.%d/%d", lv, maxLv))
                row.lvL:SetFontColor(lv >= maxLv and UITheme.C.gold or UITheme.C.cyan)
                row.bar:SetLevel(lv, maxLv)
                row.effL:SetText(Skills.FormatEffect(d, lv))
                row.effL:SetFontColor(lv > 0 and UITheme.C.green or UITheme.C.textSub)
                if lv >= maxLv then
                    row.btn:SetLabel("已满级")
                    row.btn:SetVariant("slate")
                elseif canUp then
                    row.btn:SetLabel("升 ¥" .. cCost)
                    row.btn:SetVariant("gold")
                else
                    row.btn:SetLabel(pCost > (tl.pts or 0) and ("需历" .. pCost) or "进修")
                    row.btn:SetVariant("slate")
                end
            else
                setVis(row.box, false)
            end
        end
    else
        local d = Skills.GetDef(selectedId_)
        if not d then
            selectedId_ = nil
            SkillModal.Refresh()
            return
        end
        local lv = Skills.GetLevel(s, d.id)
        local maxLv = d.maxLv or 5
        local catName = "生活生存"
        for _, c in ipairs(Skills.CATEGORIES) do
            if c.id == d.cat then catName = c.name; break end
        end
        refs.detTitle:SetText(d.name)
        refs.detLvTag:SetText(string.format("Lv.%d / %d", lv, maxLv))
        refs.detCatTag:SetText("所属分支：" .. catName .. "（每完成1轮搬砖/周期结算自动得历练）")
        refs.detDesc:SetText(d.desc)
        refs.detCurLbl:SetText("当前生效：" .. Skills.FormatEffect(d, lv))
        if lv < maxLv then
            refs.detNextLbl:SetText("下级预览：" .. Skills.FormatEffect(d, lv + 1))
            refs.detNextLbl:SetFontColor(UITheme.C.green)
        else
            refs.detNextLbl:SetText("已达本技能最高境界！")
            refs.detNextLbl:SetFontColor(UITheme.C.gold)
        end
        refs.detMaxLbl:SetText("满级效果：" .. Skills.FormatEffect(d, maxLv))

        if lv >= maxLv then
            refs.detBtnNormal:SetLabel("已满级")
            refs.detBtnNormal:SetBtnDisabled(true)
            refs.detBtnFocus:SetLabel("无需继续进修")
            refs.detBtnFocus:SetBtnDisabled(true)
        else
            local okN, reasonN = Skills.CanUpgrade(s, d.id, false)
            local cN, pN = Skills.GetUpgradeCost(s, d.id, false)
            refs.detBtnNormal:SetLabel(string.format("常规升级 · ¥%d + %d历练%s", cN, pN, okN and "" or ("(" .. (reasonN or "") .. ")")))
            refs.detBtnNormal:SetBtnDisabled(not okN)

            local okF, reasonF = Skills.CanUpgrade(s, d.id, true)
            local cF, pF, enF = Skills.GetUpgradeCost(s, d.id, true)
            refs.detBtnFocus:SetLabel(string.format("耗%d精省钱苦练 · ¥%d + %d历练%s", enF, cF, pF, okF and "" or ("(" .. (reasonF or "") .. ")")))
            refs.detBtnFocus:SetBtnDisabled(not okF)
        end
    end
end

return SkillModal
