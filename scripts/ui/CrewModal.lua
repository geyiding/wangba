-- ============================================================================
-- CrewModal: 极速网吧 24 座分区分页俯视图 + 20h高门槛谈分成收小弟 + 发薪博弈
--   * zIndex = 60；顶部 4 分区筛选（全部 / 包厢 / 电竞 / 大厅）+ 3x4 定高俯视格网 + 显式翻页
--   * 严格遵循 minigame-ui-spec：0 原生 nvgText、0 刷新重建、0px 标签/翻页高度抖动
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Crew = require("phase1/Crew")
local Audio = require("core/AudioService")

local CrewModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local preloaded_ = false
local activeTab_ = "map"        -- "map" | "payout"
local subStage_ = nil           -- nil | "negotiate"
local zoneFilter_ = "all"       -- "all" | "booth" | "esports" | "hall"
local curPage_ = 1
local selectedPersonId_ = "ajie"
local selectedMemberId_ = nil
local payoutSubView_ = "member" -- "payout" | "member"

local ZONE_META = {
    booth   = { short = "包厢", barCol = { 215, 110, 255, 225 }, tagCol = UITheme.C.neonPink },
    esports = { short = "电竞", barCol = { 80, 215, 255, 225 },  tagCol = UITheme.C.cyan },
    hall    = { short = "大厅", barCol = { 255, 206, 92, 225 },  tagCol = UITheme.C.gold },
}
local ZONE_ORDER = { booth = 1, esports = 2, hall = 3 }

local refs = {
    repLbl = nil,
    tabMap = nil,
    tabPayout = nil,
    payoutDot = nil,
    mapView = nil,
    payoutView = nil,
    negView = nil,
    zoneBtns = {},
    seatCells = {},
    pagePrevBtn = nil,
    pageLbl = nil,
    pageNextBtn = nil,
    selPortrait = nil,
    selName = nil,
    selTag = nil,
    selSpec = nil,
    selStats = nil,
    selInfo = nil,
    btnChat = nil,
    btnTreat = nil,
    btnSquad = nil,
    btnRecruit = nil,
    negPortrait = nil,
    negName = nil,
    negTrust = nil,
    negGateLbl = nil,
    negLine = nil,
    negTreatBtn = nil,
    negContractCards = {},
    payoutRosterBox = nil,
    payoutRosterGrid = nil,
    payoutMemberSlots = {},
    payoutEmptyRosterLbl = nil,
    payoutSwitchBar = nil,
    btnShowPayoutBill = nil,
    btnShowMemberStats = nil,
    payoutInspectorBox = nil,
    inspectorPortrait = nil,
    inspectorName = nil,
    inspectorStatus = nil,
    inspectorSub = nil,
    payoutStatRows = {},
    btnRosterCare = nil,
    btnRosterAssign = nil,
    payoutPortrait = nil,
    payoutHead = nil,
    payoutSpeech = nil,
    payoutDetail = nil,
    payoutCountLbl = nil,
    payoutWinBtns = {},
    payoutFailBtns = {},
    payoutEmptyLbl = nil,
    payoutCardBox = nil,
    payoutWinBox = nil,
    payoutFailBox = nil,
}

local CrewStatBar = UI.Widget:Extend("CrewStatBarV1")
function CrewStatBar:Init(props)
    props = props or {}
    local ratio = props.ratio or 0.5
    local barCol = props.color or UITheme.C.cyan
    props.ratio = nil
    props.color = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._ratio = ratio
    self._barCol = barCol
end
function CrewStatBar:SetProgress(r, col)
    self._ratio = math.max(0, math.min(1, r or 0))
    if col then self._barCol = col end
end
function CrewStatBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 2 or l.h <= 2 then return end
    local r = l.h * 0.5
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
    nvgFillColor(nvg, nvgRGBA(10, 16, 34, 220))
    nvgFill(nvg)
    local fw = math.max(0, l.w * self._ratio)
    if fw > 1 then
        local c = self._barCol
        local darkC = nvgRGBA(math.floor(c[1] * 0.48), math.floor(c[2] * 0.48), math.floor(c[3] * 0.58), 255)
        local midC  = nvgRGBA(c[1], c[2], c[3], 255)
        local drawW = math.min(l.w, math.max(l.h, fw))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, drawW, l.h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + drawW, l.y, darkC, midC))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeColor(nvg, nvgRGBA(86, 152, 232, 145))
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)
    nvgRestore(nvg)
end

local CrewPortrait = UI.Widget:Extend("CrewPortraitBoxV2")
function CrewPortrait:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/portraits/buddy_ajie.png"
    local borderCol = props.borderCol
    props.src = nil
    props.borderCol = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._borderCol = borderCol or nvgRGBA(255, 206, 98, 185)
end
function CrewPortrait:SetSource(src, borderCol)
    self._src = UITheme.ResolvePath(src or "")
    if borderCol then self._borderCol = borderCol end
end
function CrewPortrait:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x + 1, l.y + 1, l.w - 2, l.h - 2)
    UITheme.DrawImageFit(nvg, self._src, l.x + 1, l.y + 1, l.w - 2, l.h - 2, 1.0, "cover")
    nvgRestore(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, 6)
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, self._borderCol)
    nvgStroke(nvg)
end

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function notifyDirty()
    if callbacksRef.onAction then callbacksRef.onAction() end
end

function CrewModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    if type(callbacks) == "function" then
        callbacksRef = { onAction = callbacks }
    else
        callbacksRef = callbacks or {}
    end

    local titleLbl = UI.Label {
        text = "极速网吧 · 全场 24 机位", fontSize = 14.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.repLbl = UI.Label {
        text = "名气 8", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 30, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); CrewModal.Close() end,
    }

    refs.tabMap = UITheme.Button {
        text = "网吧俯视图(0)", variant = "gold", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function() Audio.Play("wb_click"); subStage_ = nil; activeTab_ = "map"; CrewModal.Refresh() end,
    }
    refs.payoutDot = UITheme.RedDot { right = 6, top = 4 }
    refs.tabPayout = UITheme.Button {
        text = "打手·发薪", variant = "slate", width = "100%", height = 30, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function()
            Audio.Play("wb_click")
            subStage_ = nil
            activeTab_ = "payout"
            local s = stateRef and stateRef()
            local cr = s and s.p1 and s.p1.crew
            payoutSubView_ = (cr and #(cr.pendingPayouts or {}) > 0) and "payout" or "member"
            CrewModal.Refresh()
        end,
    }
    local payoutWrap = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 30, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = { refs.tabPayout, refs.payoutDot },
    }
    local tabBar = UI.Row {
        width = "100%", height = 30, gap = 6, paddingHorizontal = 2, flexShrink = 0,
        children = { refs.tabMap, payoutWrap },
    }

    -- -----------------------------------------------------------------------
    -- 1. 24 机位分区分页俯视图 + 底部人物资料互动栏
    -- -----------------------------------------------------------------------
    local zoneSpecs = {
        { id = "all",     label = "全部" },
        { id = "booth",   label = "包厢" },
        { id = "esports", label = "电竞" },
        { id = "hall",    label = "大厅" },
    }
    local zoneFilterBtns = {}
    for zi, sp in ipairs(zoneSpecs) do
        local zId = sp.id
        local zb = UITheme.Button {
            text = sp.label, variant = (zi == 1) and "cyan" or "slate",
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 26, fontSize = 10, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                zoneFilter_ = zId
                curPage_ = 1
                CrewModal.Refresh()
            end,
        }
        refs.zoneBtns[zId] = zb
        zoneFilterBtns[zi] = zb
    end
    local zoneFilterRow = UI.Row {
        width = "100%", height = 26, gap = 4, flexShrink = 0,
        children = zoneFilterBtns,
    }

    -- 3x4 = 12 固定俯视机位卡槽 (height = 290 FIXED)
    local seatGridRows = {}
    for r = 1, 3 do
        local rowCards = {}
        for c = 1, 4 do
            local idx = (r - 1) * 4 + c
            local ring = UITheme.NineSlice { preset = "cell" }
            local deskBar = UI.Panel {
                width = "100%", height = 3, borderRadius = 2, backgroundColor = { 80, 215, 255, 200 }, flexShrink = 0,
            }
            local pic = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 36, height = 36, flexShrink = 0 }
            local nm = UI.Label {
                text = "阿杰", fontSize = 10, fontWeight = "bold", color = UITheme.C.text,
                width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
            }
            local tg = UI.Label {
                text = "常客", fontSize = 8.5, color = UITheme.C.cyan,
                width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
            }
            local emptyLbl = UI.Label {
                text = "空机位", fontSize = 9, color = UITheme.C.textDim,
                width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.25, pointerEvents = "none",
            }
            local cardCell = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 80, paddingHorizontal = 3, paddingVertical = 4, gap = 2,
                flexDirection = "column", alignItems = "center", justifyContent = "space-between",
                borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
                children = {
                    ring,
                    deskBar,
                    UI.Panel {
                        flexGrow = 1, flexBasis = 0, minHeight = 0, width = "100%",
                        justifyContent = "center", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = { pic, emptyLbl },
                    },
                    nm,
                    tg,
                },
                onClick = function()
                    local s = stateRef and stateRef()
                    local cellData = refs.seatCells[idx] and refs.seatCells[idx]._person
                    if s and cellData and Crew.IsPresent(s, cellData.id) then
                        Audio.Play("wb_click")
                        selectedPersonId_ = cellData.id
                        CrewModal.Refresh()
                    elseif cellData then
                        Audio.Play("wb_click")
                        State.Toast(string.format("%s（%s）当前空座待轮换上机", cellData.seatLabel or "", cellData.name or ""))
                    end
                end,
            }
            refs.seatCells[idx] = {
                panel = cardCell, ring = ring, deskBar = deskBar, pic = pic, nm = nm, tg = tg, emptyLbl = emptyLbl, _person = nil,
            }
            rowCards[c] = cardCell
        end
        seatGridRows[r] = UI.Row { width = "100%", height = 80, gap = 5, children = rowCards }
    end

    refs.pagePrevBtn = UITheme.Button {
        text = "◀ 上页", variant = "slate", width = 66, height = 22, fontSize = 10, paddingHorizontal = 3,
        onClick = function()
            if curPage_ > 1 then
                Audio.Play("wb_click")
                curPage_ = curPage_ - 1
                CrewModal.Refresh()
            end
        end,
    }
    refs.pageLbl = UI.Label {
        text = "1/2 页 · 在场 18/24", fontSize = 10, fontWeight = "bold", color = UITheme.C.textSub,
        flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.pageNextBtn = UITheme.Button {
        text = "下页 ▶", variant = "slate", width = 66, height = 22, fontSize = 10, paddingHorizontal = 3,
        onClick = function()
            Audio.Play("wb_click")
            curPage_ = curPage_ + 1
            CrewModal.Refresh()
        end,
    }
    local pageRow = UI.Row {
        width = "100%", height = 22, gap = 6, alignItems = "center", flexShrink = 0,
        children = { refs.pagePrevBtn, refs.pageLbl, refs.pageNextBtn },
    }

    local mapStage = UI.Panel {
        width = "100%", height = 290, padding = 6, gap = 5,
        flexDirection = "column", justifyContent = "space-between", flexShrink = 0, overflow = "hidden",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "cell" }, seatGridRows[1], seatGridRows[2], seatGridRows[3], pageRow },
    }

    refs.selPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 54, height = 54, flexShrink = 0 }
    refs.selName = UI.Label { text = "阿杰 · 大厅37号", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.selTag = UI.Label { text = "常驻", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    refs.selSpec = UI.Label { text = "", fontSize = 10, color = UITheme.C.green, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.selStats = UI.Label { text = "", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.selInfo = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 34, whiteSpace = "normal", lineHeight = 1.26, overflow = "hidden" }

    refs.btnChat = UITheme.Button {
        text = "聊聊", variant = "slate", flexGrow = 0.8, flexBasis = 0, height = 32, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if s then Crew.InteractPerson(s, selectedPersonId_, "chat") end
            notifyDirty(); CrewModal.Refresh()
        end,
    }
    refs.btnTreat = UITheme.Button {
        text = "请客¥10", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 32, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if s then Crew.InteractPerson(s, selectedPersonId_, "treat") end
            notifyDirty(); CrewModal.Refresh()
        end,
    }
    refs.btnSquad = UITheme.Button {
        text = "组队开黑", variant = "slate", flexGrow = 1, flexBasis = 0, height = 32, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if s then Crew.InteractPerson(s, selectedPersonId_, "squad") end
            notifyDirty(); CrewModal.Refresh()
        end,
    }
    refs.btnRecruit = UITheme.Button {
        text = "收为小弟", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 32, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            local m = Crew.GetMember(s, selectedPersonId_)
            if m then
                if m.strike and (m.owedWage or 0) > 0 then
                    Crew.PayOwedWage(s, m.id)
                    notifyDirty(); CrewModal.Refresh()
                elseif m.activeOrder then
                    Crew.CareMember(s, m.id)
                    notifyDirty(); CrewModal.Refresh()
                else
                    CrewModal.Close()
                    if callbacksRef.onOpenOrders then callbacksRef.onOpenOrders("my") end
                end
            else
                Audio.Play("wb_click")
                subStage_ = "negotiate"
                CrewModal.Refresh()
            end
        end,
    }

    local detailBox = UI.Panel {
        width = "100%", height = 152, flexShrink = 0, padding = 7, gap = 4,
        flexDirection = "column", justifyContent = "space-between", overflow = "hidden",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UI.Row {
                width = "100%", gap = 8, alignItems = "center",
                children = {
                    refs.selPortrait,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                        children = {
                            UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { refs.selName, refs.selTag } },
                            refs.selSpec,
                            refs.selStats,
                        },
                    },
                },
            },
            refs.selInfo,
            UI.Row {
                width = "100%", height = 32, gap = 4, paddingHorizontal = 2,
                children = { refs.btnChat, refs.btnTreat, refs.btnSquad, refs.btnRecruit },
            },
        },
    }

    refs.mapView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = { zoneFilterRow, mapStage, detailBox },
    }

    -- -----------------------------------------------------------------------
    -- 2. 谈分成收小弟子页（显式展示 20h 四维招募门槛）
    -- -----------------------------------------------------------------------
    refs.negPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 56, height = 56, flexShrink = 0 }
    refs.negName = UI.Label { text = "阿杰", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.negTrust = UI.Label { text = "好感 10", fontSize = 11, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    refs.negLine = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
    refs.negGateLbl = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.amber, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
    refs.negTreatBtn = UITheme.Button {
        text = "请喝红牛 ¥12 (+好感 · 每日1次)", variant = "cyan", width = "100%", height = 30, fontSize = 11, flexShrink = 0,
        onClick = function()
            local s = stateRef and stateRef()
            if s then Crew.TreatBeforeTalk(s, selectedPersonId_) end
            notifyDirty(); CrewModal.Refresh()
        end,
    }
    local contractKids = {}
    for ci, ct in ipairs(Crew.CONTRACTS) do
        local cTitle = UI.Label { text = ct.name, fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local cTag = UI.Label { text = ct.tag, fontSize = 10, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local cDesc = UI.Label { text = ct.desc, fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
        local cBtn = UITheme.Button {
            text = "签下此约", variant = "gold", width = 76, height = 28, fontSize = 10.5, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                if not s then return end
                if Crew.Recruit(s, selectedPersonId_, ct.id) then
                    subStage_ = nil
                    activeTab_ = "map"
                    notifyDirty()
                    CrewModal.Refresh()
                end
            end,
        }
        local box = UI.Panel {
            width = "100%", paddingHorizontal = 8, paddingVertical = 5, gap = 6,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { cTitle, cTag } },
                        cDesc,
                    },
                },
                cBtn,
            },
        }
        refs.negContractCards[ci] = { ct = ct, box = box, btn = cBtn }
        contractKids[ci] = box
    end
    refs.negView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            UI.Panel {
                width = "100%", padding = 8, gap = 8, flexDirection = "row", alignItems = "center", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    refs.negPortrait,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                        children = {
                            UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { refs.negName, refs.negTrust } },
                            refs.negLine,
                            refs.negGateLbl,
                        },
                    },
                },
            },
            refs.negTreatBtn,
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                children = { UI.Column { width = "100%", gap = 5, children = contractKids } },
            },
            UITheme.Button {
                text = "‹ 返回网吧俯视图", variant = "slate", width = "100%", height = 32, fontSize = 11.5, flexShrink = 0,
                onClick = function() Audio.Play("wb_click"); subStage_ = nil; CrewModal.Refresh() end,
            },
        },
    }

    -- -----------------------------------------------------------------------
    -- 3. 常驻小弟队伍（点击看四维） + 发薪 / 克扣 / 欠薪博弈页
    -- -----------------------------------------------------------------------
    local rosterRows = {}
    for r = 1, 2 do
        local rowCards = {}
        for c = 1, 3 do
            local idx = (r - 1) * 3 + c
            local ring = UITheme.NineSlice { preset = "cell" }
            local pic = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 32, height = 32, flexShrink = 0 }
            local nm = UI.Label {
                text = "空位", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.textDim,
                width = "100%", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
            }
            local stLbl = UI.Label {
                text = "未签约", fontSize = 8.5, color = UITheme.C.textSub,
                width = "100%", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
            }
            local slotPanel
            slotPanel = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 46, paddingHorizontal = 5, paddingVertical = 4,
                gap = 5, flexDirection = "row", alignItems = "center", overflow = "hidden",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    ring,
                    pic,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1, children = { nm, stLbl } },
                },
                onClick = function()
                    if slotPanel._memberId then
                        Audio.Play("wb_click")
                        selectedMemberId_ = slotPanel._memberId
                        payoutSubView_ = "member"
                        CrewModal.Refresh()
                    end
                end,
            }
            refs.payoutMemberSlots[idx] = { panel = slotPanel, ring = ring, pic = pic, nm = nm, stLbl = stLbl }
            rowCards[c] = slotPanel
        end
        rosterRows[r] = UI.Row { width = "100%", height = 46, gap = 5, children = rowCards }
    end

    refs.payoutEmptyRosterLbl = UI.Label {
        text = "当前暂无签约打手，先去「网吧俯视图」提升好感并收为小弟（最多6人）",
        fontSize = 10.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.35,
    }
    refs.payoutRosterGrid = UI.Column {
        width = "100%", gap = 4,
        children = { rosterRows[1], rosterRows[2] },
    }
    refs.payoutRosterBox = UI.Panel {
        width = "100%", height = 104, padding = 4, gap = 4, flexShrink = 0,
        flexDirection = "column", justifyContent = "center", overflow = "hidden",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "cell" }, refs.payoutRosterGrid, refs.payoutEmptyRosterLbl },
    }

    refs.btnShowPayoutBill = UITheme.Button {
        text = "待结账单(1)", variant = "gold", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); payoutSubView_ = "payout"; CrewModal.Refresh() end,
    }
    refs.btnShowMemberStats = UITheme.Button {
        text = "打手四维详情", variant = "slate", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); payoutSubView_ = "member"; CrewModal.Refresh() end,
    }
    refs.payoutSwitchBar = UI.Row {
        width = "100%", height = 28, gap = 6, flexShrink = 0,
        children = { refs.btnShowPayoutBill, refs.btnShowMemberStats },
    }

    -- 4-Stat Inspector Card for the selected recruited crew member
    refs.inspectorPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 48, height = 48, flexShrink = 0 }
    refs.inspectorName = UI.Label { text = "阿杰 · 大厅37号", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.inspectorStatus = UI.Label { text = "空闲待命", fontSize = 10, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap", flexShrink = 0 }
    refs.inspectorSub = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }

    local statSpecs = {
        { key = "spec",    title = "游戏专精", col = UITheme.C.cyan,     effect = "专长单提速且+胜率，>=85额外+3%稳度" },
        { key = "tech",    title = "游戏技术", col = UITheme.C.gold,     effect = "直接决定基础打单胜率，越高越稳不易赔押" },
        { key = "quality", title = "职业素质", col = UITheme.C.neonPink, effect = ">=82成单额外名气+1，且提高欠薪/克扣容忍" },
        { key = "stamina", title = "当前体力", col = UITheme.C.green,    effect = "每单耗16~28，低于35降速22%·胜率-10%，空闲恢复" },
    }
    local statRowPanels = {}
    for si, sp in ipairs(statSpecs) do
        local titleW = UI.Label { text = sp.title, fontSize = 10.5, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap" }
        local valW = UI.Label { text = "80 / 100", fontSize = 10.5, fontWeight = "bold", color = sp.col, whiteSpace = "nowrap", flexShrink = 0 }
        local barW = CrewStatBar { width = "100%", height = 7, ratio = 0.8, color = sp.col }
        local effW = UI.Label { text = sp.effect, fontSize = 9, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        refs.payoutStatRows[sp.key] = { val = valW, bar = barW, eff = effW, defaultCol = sp.col }
        statRowPanels[si] = UI.Column {
            width = "100%", gap = 2, flexShrink = 0,
            children = {
                UI.Row { width = "100%", alignItems = "center", children = { titleW, valW } },
                barW,
                effW,
            },
        }
    end

    refs.btnRosterCare = UITheme.Button {
        text = "送热泡面 ¥8 (+35体)", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if s and selectedMemberId_ then
                Crew.CareMember(s, selectedMemberId_)
                notifyDirty(); CrewModal.Refresh()
            end
        end,
    }
    refs.btnRosterAssign = UITheme.Button {
        text = "去订单派活", variant = "gold", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedMemberId_ then return end
            local m = Crew.GetMember(s, selectedMemberId_)
            if m and m.strike and (m.owedWage or 0) > 0 then
                Crew.PayOwedWage(s, m.id)
                notifyDirty(); CrewModal.Refresh()
            else
                CrewModal.Close()
                if callbacksRef.onOpenOrders then callbacksRef.onOpenOrders("my") end
            end
        end,
    }

    refs.payoutInspectorBox = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6, justifyContent = "space-between",
        children = {
            UI.Panel {
                width = "100%", height = 62, padding = 7, gap = 8, flexDirection = "row", alignItems = "center", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    refs.inspectorPortrait,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                        children = {
                            UI.Row { width = "100%", gap = 4, alignItems = "center", children = { refs.inspectorName, refs.inspectorStatus } },
                            refs.inspectorSub,
                        },
                    },
                },
            },
            UI.Panel {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, padding = 8, gap = 5,
                flexDirection = "column", justifyContent = "space-between", overflow = "hidden",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell" },
                    statRowPanels[1],
                    statRowPanels[2],
                    statRowPanels[3],
                    statRowPanels[4],
                },
            },
            UI.Row {
                width = "100%", height = 34, gap = 6, flexShrink = 0,
                children = { refs.btnRosterCare, refs.btnRosterAssign },
            },
        },
    }

    refs.payoutPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 48, height = 48, flexShrink = 0 }
    refs.payoutHead = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.payoutCountLbl = UI.Label { text = "", fontSize = 10, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    refs.payoutSpeech = UI.Label { text = "", fontSize = 10, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
    refs.payoutDetail = UI.Label { text = "", fontSize = 11, fontWeight = "bold", color = UITheme.C.green, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }

    local winSpecs = {
        { id = "full",  text = "全额发薪", variant = "gold" },
        { id = "bonus", text = "多发¥10红包", variant = "green" },
        { id = "skim",  text = "黑心克扣一半", variant = "danger" },
        { id = "owe",   text = "先欠着画大饼", variant = "slate" },
    }
    local winBtnRow1, winBtnRow2 = {}, {}
    for wi, sp in ipairs(winSpecs) do
        local b = UITheme.Button {
            text = sp.text, variant = sp.variant, flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 3,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local po = cr and cr.pendingPayouts[1]
                if po then
                    Crew.ResolvePayout(s, po.uid, sp.id)
                    notifyDirty(); CrewModal.Refresh()
                end
            end,
        }
        refs.payoutWinBtns[sp.id] = b
        if wi <= 2 then winBtnRow1[#winBtnRow1 + 1] = b else winBtnRow2[#winBtnRow2 + 1] = b end
    end

    local failSpecs = {
        { id = "cover",  text = "自己兜底保名气", variant = "gold" },
        { id = "deduct", text = "扣小弟分担", variant = "slate" },
        { id = "fire",   text = "直接辞退", variant = "danger" },
    }
    local failBtns = {}
    for fi, sp in ipairs(failSpecs) do
        local b = UITheme.Button {
            text = sp.text, variant = sp.variant, flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, paddingHorizontal = 2,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local po = cr and cr.pendingPayouts[1]
                if po then
                    Crew.ResolvePayout(s, po.uid, sp.id)
                    notifyDirty(); CrewModal.Refresh()
                end
            end,
        }
        refs.payoutFailBtns[sp.id] = b
        failBtns[fi] = b
    end

    refs.payoutWinBox = UI.Column {
        width = "100%", gap = 6,
        children = {
            UI.Row { width = "100%", height = 34, gap = 6, paddingHorizontal = 2, children = winBtnRow1 },
            UI.Row { width = "100%", height = 34, gap = 6, paddingHorizontal = 2, children = winBtnRow2 },
        },
    }
    refs.payoutFailBox = UI.Row { width = "100%", height = 34, gap = 5, paddingHorizontal = 2, children = failBtns }
    refs.payoutCardBox = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 7, justifyContent = "space-between",
        children = {
            UI.Panel {
                width = "100%", padding = 8, gap = 8, flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    refs.payoutPortrait,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3,
                        children = {
                            UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { refs.payoutHead, refs.payoutCountLbl } },
                            refs.payoutSpeech,
                        },
                    },
                },
            },
            UI.Panel {
                width = "100%", padding = 9, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "cell" }, refs.payoutDetail },
            },
            refs.payoutWinBox,
            refs.payoutFailBox,
        },
    }
    refs.payoutEmptyLbl = UI.Label {
        text = "当前暂无待发薪账单，可先去「网吧俯视图」招募并签下打手，派单后即可在此查看四维与结薪。",
        fontSize = 11, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.4,
    }
    refs.payoutView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = { refs.payoutRosterBox, refs.payoutSwitchBar, refs.payoutCardBox, refs.payoutInspectorBox, refs.payoutEmptyLbl },
    }

    local card = UI.Panel {
        width = "94%", maxWidth = 368, height = 572, padding = 10, gap = 6,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 30, paddingHorizontal = 2, alignItems = "center", gap = 6, children = { titleLbl, refs.repLbl, closeBtn } },
            tabBar,
            refs.mapView,
            refs.payoutView,
            refs.negView,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 60, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function() Audio.Play("wb_click"); CrewModal.Close() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function CrewModal.Open(tab, stage)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    if not preloaded_ and cache and cache.GetResource then
        preloaded_ = true
        for _, p in ipairs(Crew.ROSTER) do
            pcall(function() cache:GetResource("Texture2D", "Textures/" .. p.portrait) end)
        end
    end
    local cr = Crew.Ensure(s)
    Crew.InitRoster(s)
    subStage_ = (stage == "negotiate") and "negotiate" or nil
    if tab == "payout" then
        activeTab_ = "payout"
    elseif tab == "map" or tab == "team" then
        activeTab_ = "map"
    elseif cr and #(cr.pendingPayouts or {}) > 0 then
        activeTab_ = "payout"
    else
        activeTab_ = "map"
    end
    payoutSubView_ = (cr and #(cr.pendingPayouts or {}) > 0) and "payout" or "member"
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    CrewModal.Refresh()
end

function CrewModal.Close()
    isOpen_ = false
    subStage_ = nil
    if overlay_ then overlay_:SetVisible(false) end
end

function CrewModal.IsOpen()
    return isOpen_
end

function CrewModal.HasAlert(s)
    local cr = s and s.p1 and s.p1.crew
    return cr ~= nil and #(cr.pendingPayouts or {}) > 0
end

function CrewModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    local cr = Crew.Ensure(s)
    Crew.InitRoster(s)
    local payouts = cr.pendingPayouts or {}

    local totalCnt = #Crew.ROSTER
    local presentCnt = 0
    local zoneCounts = { all = 0, booth = 0, esports = 0, hall = 0 }
    for _, p in ipairs(Crew.ROSTER) do
        if Crew.IsPresent(s, p.id) then
            presentCnt = presentCnt + 1
            zoneCounts.all = zoneCounts.all + 1
            if zoneCounts[p.zone] ~= nil then
                zoneCounts[p.zone] = zoneCounts[p.zone] + 1
            end
        end
    end

    refs.repLbl:SetText("名气 " .. tostring(math.floor(cr.rep or 8)))
    refs.tabMap:SetLabel(string.format("网吧俯视图(%d/%d)", presentCnt, totalCnt))
    refs.tabPayout:SetLabel(#payouts > 0 and string.format("打手·发薪(%d)", #payouts) or "打手·发薪")
    refs.payoutDot:SetVisible(#payouts > 0)

    local inNeg = (subStage_ == "negotiate")
    refs.tabMap:SetVariant((not inNeg and activeTab_ == "map") and "gold" or "slate")
    refs.tabPayout:SetVariant((not inNeg and activeTab_ == "payout") and "gold" or "slate")

    setVis(refs.negView, inNeg)
    setVis(refs.mapView, (not inNeg) and activeTab_ == "map")
    setVis(refs.payoutView, (not inNeg) and activeTab_ == "payout")

    if inNeg then
        local cand = Crew.GetRosterPerson(selectedPersonId_) or Crew.ROSTER[1]
        local trust = Crew.GetCandidateTrust(s, cand)
        local gate = Crew.GetRecruitGate(s)
        local selfDone = (s.p1 and s.p1.talents and s.p1.talents.stats and s.p1.talents.stats.ordersSelfDone) or 0
        refs.negPortrait:SetSource("Textures/" .. cand.portrait)
        refs.negName:SetText(cand.name .. " · " .. cand.specialtyName)
        refs.negTrust:SetText(string.format("好感 %d", math.floor(trust)))
        refs.negLine:SetText("「" .. cand.intro .. "」")
        refs.negGateLbl:SetText(string.format("入队条件：第%d天(%d) · 亲打%d单(%d) · 名气%d(%d) · 好感%d",
            gate.minDay, s.day or 1, gate.minOrders, selfDone, gate.minRep, math.floor(cr.rep or 8), gate.trust))
        local vs = Crew.GetVisitorState(s, cand.id)
        refs.negTreatBtn:SetBtnDisabled(((vs and vs.treatedDay) == (s.day or 1)) or (s.cash or 0) < 12)
        for _, row in ipairs(refs.negContractCards) do
            local ok, reason = Crew.CanNegotiate(s, cand.id, row.ct.id)
            row.btn:SetLabel(ok and "签下此约" or (reason or "条件不足"))
            row.btn:SetBtnDisabled(not ok)
        end
    elseif activeTab_ == "map" then
        local zLabels = {
            all     = string.format("全部(%d)", zoneCounts.all),
            booth   = string.format("包厢(%d)", zoneCounts.booth),
            esports = string.format("电竞(%d)", zoneCounts.esports),
            hall    = string.format("大厅(%d)", zoneCounts.hall),
        }
        for zid, btn in pairs(refs.zoneBtns) do
            btn:SetLabel(zLabels[zid] or zid)
            btn:SetVariant((zoneFilter_ == zid) and "cyan" or "slate")
        end

        local entries = {}
        for idx, p in ipairs(Crew.ROSTER) do
            if zoneFilter_ == "all" or p.zone == zoneFilter_ then
                entries[#entries + 1] = { p = p, pres = Crew.IsPresent(s, p.id), origIdx = idx }
            end
        end
        table.sort(entries, function(a, b)
            if a.pres ~= b.pres then return a.pres end
            local za = ZONE_ORDER[a.p.zone] or 9
            local zb = ZONE_ORDER[b.p.zone] or 9
            if za ~= zb then return za < zb end
            return a.origIdx < b.origIdx
        end)

        local perPage = 12
        local maxPage = math.max(1, math.ceil(#entries / perPage))
        if curPage_ > maxPage then curPage_ = maxPage end
        if curPage_ < 1 then curPage_ = 1 end

        local startIdx = (curPage_ - 1) * perPage + 1
        for slotIdx = 1, 12 do
            local cell = refs.seatCells[slotIdx]
            local item = entries[startIdx + slotIdx - 1]
            if item then
                local p = item.p
                local pres = item.pres
                local zm = ZONE_META[p.zone] or ZONE_META.hall
                cell._person = p
                setVis(cell.panel, true)
                cell.deskBar:SetStyle({ backgroundColor = pres and zm.barCol or { 72, 82, 108, 120 } })
                setVis(cell.pic, pres)
                setVis(cell.emptyLbl, not pres)
                if pres then
                    local hired = Crew.GetMember(s, p.id) ~= nil
                    local isSel = (selectedPersonId_ == p.id)
                    local vs = Crew.GetVisitorState(s, p.id)
                    cell.ring:SetPreset(isSel and "cell_sel" or "cell", nil, 1.0)
                    local bCol = hired and nvgRGBA(88, 232, 148, 220)
                        or (p.permanent and nvgRGBA(92, 206, 255, 200) or nvgRGBA(240, 128, 220, 210))
                    cell.pic:SetSource("Textures/" .. p.portrait, bCol)
                    cell.nm:SetText(p.name)
                    cell.nm:SetFontColor(isSel and UITheme.C.gold or UITheme.C.text)
                    if hired then
                        cell.tg:SetText("已签约")
                        cell.tg:SetFontColor(UITheme.C.green)
                    elseif p.permanent then
                        cell.tg:SetText("常·情" .. math.floor(Crew.GetCandidateTrust(s, p)))
                        cell.tg:SetFontColor(zm.tagCol or UITheme.C.cyan)
                    else
                        cell.tg:SetText("剩" .. math.max(1, (vs and vs.stayLeft) or 1) .. "天")
                        cell.tg:SetFontColor(UITheme.C.neonPink)
                    end
                else
                    cell.ring:SetPreset("cell", nil, 0.35)
                    cell.emptyLbl:SetText("空座")
                    cell.nm:SetText(p.seatLabel)
                    cell.nm:SetFontColor(UITheme.C.textDim)
                    cell.tg:SetText(zm.short)
                    cell.tg:SetFontColor(UITheme.C.textDim)
                end
            else
                cell._person = nil
                setVis(cell.panel, true)
                cell.deskBar:SetStyle({ backgroundColor = { 40, 50, 72, 60 } })
                cell.ring:SetPreset("cell", nil, 0.10)
                setVis(cell.pic, false)
                setVis(cell.emptyLbl, false)
                cell.nm:SetText("")
                cell.tg:SetText("")
            end
        end

        refs.pagePrevBtn:SetBtnDisabled(curPage_ <= 1)
        refs.pageNextBtn:SetBtnDisabled(curPage_ >= maxPage)
        local zTag = (zoneFilter_ == "all") and "全场" or (ZONE_META[zoneFilter_] and ZONE_META[zoneFilter_].short or "")
        local zPres = zoneCounts[zoneFilter_] or presentCnt
        refs.pageLbl:SetText(string.format("%d/%d 页 · %s %d/%d", curPage_, maxPage, zTag, zPres, #entries))

        local selP = Crew.GetRosterPerson(selectedPersonId_) or Crew.ROSTER[1]
        if not Crew.IsPresent(s, selP.id) then
            for _, it in ipairs(entries) do
                if it.pres then
                    selP = it.p
                    selectedPersonId_ = selP.id
                    break
                end
            end
        end
        local member = Crew.GetMember(s, selP.id)
        local vs = Crew.GetVisitorState(s, selP.id)
        local trust = math.floor(Crew.GetCandidateTrust(s, selP))

        local st = Crew.GetPersonStats(member or selP)
        refs.selPortrait:SetSource("Textures/" .. selP.portrait)
        refs.selName:SetText(selP.name .. " · " .. selP.seatLabel)
        refs.selStats:SetText(string.format("专精%d · 技术%d · 素质%d · 体力%d/%d",
            st.specScore, st.tech, st.quality, math.floor(st.stamina + 0.5), st.maxStamina))
        if member then
            refs.selTag:SetText(member.strike and "罢工中!" or "已常驻")
            refs.selTag:SetFontColor(member.strike and UITheme.C.red or UITheme.C.green)
            refs.selSpec:SetText(string.format("%s · %s · 忠%d 士%d", member.specialtyName, member.contractName, math.floor(member.loyalty or 65), math.floor(member.morale or 70)))
            if member.activeOrder then
                refs.selInfo:SetText(string.format("正在打单【%s】%d/%d分，完单后老板打款进你账户", member.activeOrder.title, math.floor(member.activeOrder.elapsed or 0), math.floor(member.activeOrder.duration or 60)))
            else
                refs.selInfo:SetText(string.format("已完 %d 单 · 空闲待命，可前往「订单」给他派活", member.doneCount or 0))
            end
            refs.btnRecruit:SetLabel(member.strike and ("补¥" .. (member.owedWage or 0)) or (member.activeOrder and "送面¥8" or "去派活"))
            refs.btnRecruit:SetVariant(member.strike and "danger" or (member.activeOrder and "green" or "gold"))
            refs.btnRecruit:SetBtnDisabled(false)
        else
            local tagTxt = selP.permanent and ("常驻 · 好感" .. trust) or ("过客剩" .. math.max(1, (vs and vs.stayLeft) or 1) .. "天 · 情" .. trust)
            refs.selTag:SetText(tagTxt)
            refs.selTag:SetFontColor(selP.permanent and UITheme.C.cyan or UITheme.C.neonPink)
            refs.selSpec:SetText("专精：" .. selP.specialtyName .. (selP.permanent and "" or "（到期离开，签约常驻）"))
            refs.selInfo:SetText("「" .. selP.intro .. "」")
            refs.btnRecruit:SetLabel("收为小弟")
            refs.btnRecruit:SetVariant("gold")
            refs.btnRecruit:SetBtnDisabled(false)
        end
        refs.btnChat:SetBtnDisabled((vs and vs.chattedDay) == (s.day or 1))
        refs.btnTreat:SetBtnDisabled(((vs and vs.treatedDay) == (s.day or 1)) or (s.cash or 0) < 10)
        refs.btnSquad:SetBtnDisabled(trust < 30 or (s.p1.buddySlicesLeft or 0) > 0)
    elseif activeTab_ == "payout" then
        local members = cr.members or {}
        setVis(refs.payoutRosterGrid, #members > 0)
        setVis(refs.payoutEmptyRosterLbl, #members == 0)

        local selM = selectedMemberId_ and Crew.GetMember(s, selectedMemberId_) or nil
        if not selM and #members > 0 then
            selM = members[1]
            selectedMemberId_ = selM.id
        end

        if #members > 0 then
            for slotIdx = 1, 6 do
                local slot = refs.payoutMemberSlots[slotIdx]
                local m = members[slotIdx]
                if m then
                    local isSel = (selM and selM.id == m.id)
                    local stVal = math.floor((m.stamina or 100) + 0.5)
                    slot.panel._memberId = m.id
                    slot.ring:SetPreset(isSel and "cell_sel" or "cell", nil, 1.0)
                    setVis(slot.pic, true)
                    local bCol = m.strike and nvgRGBA(255, 92, 108, 225)
                        or (m.activeOrder and nvgRGBA(80, 215, 255, 225) or nvgRGBA(88, 232, 148, 215))
                    slot.pic:SetSource("Textures/" .. (m.portrait or "ui_hd/portraits/buddy_ajie.png"), bCol)
                    slot.nm:SetText(m.name)
                    slot.nm:SetFontColor(isSel and UITheme.C.gold or UITheme.C.text)
                    if m.strike then
                        slot.stLbl:SetText("罢工!")
                        slot.stLbl:SetFontColor(UITheme.C.red)
                    elseif m.activeOrder then
                        slot.stLbl:SetText("打单·体" .. stVal)
                        slot.stLbl:SetFontColor(UITheme.C.cyan)
                    else
                        slot.stLbl:SetText("空闲·体" .. stVal)
                        slot.stLbl:SetFontColor((stVal < 35) and UITheme.C.red or UITheme.C.green)
                    end
                else
                    slot.panel._memberId = nil
                    slot.ring:SetPreset("cell", nil, 0.25)
                    setVis(slot.pic, false)
                    slot.nm:SetText("空位")
                    slot.nm:SetFontColor(UITheme.C.textDim)
                    slot.stLbl:SetText("待招募")
                    slot.stLbl:SetFontColor(UITheme.C.textDim)
                end
            end
        end

        local po = payouts[1]
        setVis(refs.payoutSwitchBar, po ~= nil)
        if po then
            refs.btnShowPayoutBill:SetLabel(string.format("待结账单(%d)", #payouts))
            refs.btnShowPayoutBill:SetVariant(payoutSubView_ == "payout" and "gold" or "slate")
            refs.btnShowMemberStats:SetVariant(payoutSubView_ == "member" and "gold" or "slate")
        end

        local showBill = (po ~= nil and (payoutSubView_ == "payout" or #members == 0))
        local showInspector = (not showBill and selM ~= nil)
        local showEmpty = (not showBill and not showInspector)
        setVis(refs.payoutCardBox, showBill)
        setVis(refs.payoutInspectorBox, showInspector)
        setVis(refs.payoutEmptyLbl, showEmpty)

        if showBill and po then
            refs.payoutPortrait:SetSource("Textures/" .. (po.portrait or "ui_hd/portraits/buddy_ajie.png"))
            refs.payoutCountLbl:SetText("待结 " .. #payouts)
            setVis(refs.payoutWinBox, po.win == true)
            setVis(refs.payoutFailBox, po.win ~= true)
            if po.win then
                local wage = po.contractWage or 28
                local net = (po.bossPay or 50) - wage
                refs.payoutHead:SetText(po.memberName .. " · 完单待发薪")
                refs.payoutSpeech:SetText(string.format("「老板把 ¥%d 全款打你账上了，按【%s】该发我 ¥%d！」", po.bossPay, po.contractName or "合同", wage))
                refs.payoutDetail:SetText(string.format("单名：%s\n老板已打全款：+¥%d  |  合同应付：¥%d\n按约发放你净留：+¥%d", po.orderTitle, po.bossPay, wage, net))
                refs.payoutDetail:SetFontColor(UITheme.C.green)
                refs.payoutWinBtns.full:SetLabel("全额 ¥" .. wage)
                refs.payoutWinBtns.bonus:SetLabel("红包 ¥" .. (wage + 10))
                refs.payoutWinBtns.skim:SetLabel("克扣只发¥" .. math.floor(wage * 0.5))
            else
                refs.payoutHead:SetText(po.memberName .. " · 冲单翻车")
                refs.payoutSpeech:SetText(string.format("「这把【%s】翻车了，老板索赔 ¥%d，哥你看怎么处分…」", po.orderTitle, po.lossAmt or 20))
                refs.payoutDetail:SetText(string.format("翻车索赔：¥%d\n可选自己兜底保名气，或扣小弟赔偿/辞退。", po.lossAmt or 20))
                refs.payoutDetail:SetFontColor(UITheme.C.red)
            end
        elseif showInspector and selM then
            local mst = Crew.GetPersonStats(selM)
            refs.inspectorPortrait:SetSource("Textures/" .. (selM.portrait or "ui_hd/portraits/buddy_ajie.png"))
            refs.inspectorName:SetText(selM.name .. " · " .. (selM.seatLabel or ""))
            if selM.strike then
                refs.inspectorStatus:SetText("欠薪罢工")
                refs.inspectorStatus:SetFontColor(UITheme.C.red)
            elseif selM.activeOrder then
                refs.inspectorStatus:SetText(string.format("打单 %d/%d分", math.floor(selM.activeOrder.elapsed or 0), math.floor(selM.activeOrder.duration or 60)))
                refs.inspectorStatus:SetFontColor(UITheme.C.cyan)
            else
                refs.inspectorStatus:SetText("空闲待命")
                refs.inspectorStatus:SetFontColor(UITheme.C.green)
            end
            refs.inspectorSub:SetText(string.format("%s · %s · 忠%d 士%d · 完%d单",
                selM.specialtyName or "", selM.contractName or "", math.floor(selM.loyalty or 65), math.floor(selM.morale or 70), selM.doneCount or 0))

            local rowSpec = refs.payoutStatRows.spec
            rowSpec.val:SetText(string.format("%d / 100", mst.specScore))
            rowSpec.bar:SetProgress(mst.specScore / 100, rowSpec.defaultCol)

            local rowTech = refs.payoutStatRows.tech
            rowTech.val:SetText(string.format("%d / 100", mst.tech))
            rowTech.bar:SetProgress(mst.tech / 100, rowTech.defaultCol)

            local rowQual = refs.payoutStatRows.quality
            rowQual.val:SetText(string.format("%d / 100", mst.quality))
            rowQual.bar:SetProgress(mst.quality / 100, rowQual.defaultCol)

            local rowSt = refs.payoutStatRows.stamina
            local stVal = math.floor(mst.stamina + 0.5)
            local stCol = (stVal < 35) and UITheme.C.red or rowSt.defaultCol
            rowSt.val:SetText(string.format("%d / %d%s", stVal, mst.maxStamina, (stVal < 35) and " 疲劳" or ""))
            rowSt.val:SetFontColor(stCol)
            rowSt.bar:SetProgress(stVal / mst.maxStamina, stCol)

            refs.btnRosterCare:SetBtnDisabled((s.cash or 0) < 8 or stVal >= mst.maxStamina)
            if selM.strike and (selM.owedWage or 0) > 0 then
                refs.btnRosterAssign:SetLabel("补清欠薪 ¥" .. selM.owedWage)
                refs.btnRosterAssign:SetVariant("danger")
            else
                refs.btnRosterAssign:SetLabel(selM.activeOrder and "查看订单进度" or "去订单派活")
                refs.btnRosterAssign:SetVariant("gold")
            end
        end
    end
end

return CrewModal