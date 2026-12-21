-- ============================================================================
-- CrewModal: 极速网吧 24 座分区分页俯视图 + 大立绘谈分成招募 + 1行切人&2x2四维看板
--   * zIndex = 60；遵循 minigame-ui-spec §3.3A：
--     1. 24 位网吧常客全部配备高辨识度独立半身头像
--     2. 详情/招募主视觉一律无外框透明直立 + 柔和背景光晕（≥160px 主舞台）
--     3. 自明数值与方案 0 说明书废话，4 属性压缩进 2x2 紧凑矩阵，招募门槛仅考名气+好感
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local GameEngine = require("core/GameEngine")
local Crew = require("phase1/Crew")
local Studio = require("phase1/Studio")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")

local CrewModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local preloaded_ = false
local activeTab_ = "map"           -- "map" | "payout"
local subStage_ = nil              -- nil | "negotiate"
local zoneFilter_ = "all"          -- "all" | "booth" | "esports" | "hall"
local curPage_ = 1
local selectedPersonId_ = "ajie"
local selectedMemberId_ = nil
local selectedContractId_ = "fair" -- "fair" | "skim" | "fixed"
local payoutSubView_ = "member"    -- "payout" | "member"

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
    tabStudio = nil,
    payoutDot = nil,
    studioDot = nil,
    mapView = nil,
    payoutView = nil,
    studioView = nil,
    negView = nil,
    stuLockBox = nil,
    stuRunBox = nil,
    stuUnlockBtn = nil,
    stuProgRows = {},
    stuCandRows = {},
    stuVaultAmtLbl = nil,
    stuVaultMetaLbl = nil,
    stuCollectBtn = nil,
    stuSeatRows = {},
    stuExpandBtn = nil,
    stuFeedBtn = nil,
    stuSpreadBtn = nil,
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
    negSpec = nil,
    negStats = nil,
    negGateRepLbl = nil,
    negGateTrustLbl = nil,
    negTreatBtn = nil,
    negSignBtn = nil,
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
    inspectorSeat = nil,
    inspectorStatus = nil,
    inspectorSub = nil,
    inspectorKpi = nil,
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

local CrewStatBar = UI.Widget:Extend("CrewStatBarV2")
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
        local darkC = nvgRGBA(math.floor(c[1] * 0.45), math.floor(c[2] * 0.45), math.floor(c[3] * 0.58), 255)
        local midC  = nvgRGBA(c[1], c[2], c[3], 255)
        local drawW = math.min(l.w, math.max(l.h, fw))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, drawW, l.h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + drawW, l.y, darkC, midC))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeColor(nvg, nvgRGBA(86, 152, 232, 130))
    nvgStrokeWidth(nvg, 1.0)
    nvgStroke(nvg)
    nvgRestore(nvg)
end

local CrewPortrait = UI.Widget:Extend("CrewPortraitBoxV3")
function CrewPortrait:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/portraits/buddy_ajie.png"
    local glow = (props.glow == true)
    local glowCol = props.glowCol
    props.src = nil
    props.borderCol = nil
    props.glow = nil
    props.glowCol = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._glow = glow
    self._glowCol = glowCol or { 80, 198, 255 }
end
function CrewPortrait:SetSource(src, _, glowCol)
    self._src = UITheme.ResolvePath(src or "")
    if glowCol then self._glowCol = glowCol end
end
function CrewPortrait:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    if self._glow then
        local gc = self._glowCol or { 80, 198, 255 }
        local cx = l.x + l.w * 0.5
        local cy = l.y + l.h * 0.52
        local maxR = math.max(l.w, l.h) * 0.58
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, maxR)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, maxR * 0.12, maxR,
            nvgRGBA(gc[1], gc[2], gc[3], 68), nvgRGBA(gc[1], gc[2], gc[3], 0)))
        nvgFill(nvg)
    end
    UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, 1.0, "contain")
    nvgRestore(nvg)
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
        text = "名气 8", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 30, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); CrewModal.Close() end,
    }

    refs.tabMap = UITheme.Button {
        text = "机位(0)", variant = "gold", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11, paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); subStage_ = nil; activeTab_ = "map"; CrewModal.Refresh() end,
    }
    refs.payoutDot = UITheme.RedDot { right = 4, top = 4 }
    refs.tabPayout = UITheme.Button {
        text = "打手·发薪", variant = "slate", width = "100%", height = 30, fontSize = 11, paddingHorizontal = 2,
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
    refs.studioDot = UITheme.RedDot { right = 4, top = 4 }
    refs.tabStudio = UITheme.Button {
        text = "包厢工作室", variant = "slate", width = "100%", height = 30, fontSize = 11, paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); subStage_ = nil; activeTab_ = "studio"; CrewModal.Refresh() end,
    }
    local studioWrap = UI.Panel {
        flexGrow = 1.08, flexBasis = 0, height = 30, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = { refs.tabStudio, refs.studioDot },
    }
    local tabBar = UI.Row {
        width = "100%", height = 30, gap = 5, paddingHorizontal = 2, flexShrink = 0,
        children = { refs.tabMap, payoutWrap, studioWrap },
    }

    -- -----------------------------------------------------------------------
    -- 1. 24 机位分区分页俯视图（格内 0 字纯高辨识度头像 + 下方大图速览底座）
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
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 26, fontSize = 10.5, paddingHorizontal = 2,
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

    local seatGridRows = {}
    for r = 1, 3 do
        local rowCards = {}
        for c = 1, 4 do
            local idx = (r - 1) * 4 + c
            local ring = UITheme.NineSlice { preset = "cell" }
            local deskBar = UI.Panel {
                width = "100%", height = 3, borderRadius = 2, backgroundColor = { 80, 215, 255, 200 }, flexShrink = 0,
            }
            local pic = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = "100%", height = "100%" }
            local emptyLbl = UI.Label {
                text = "空座", fontSize = 10, color = UITheme.C.textDim,
                width = "100%", textAlign = "center", whiteSpace = "nowrap", pointerEvents = "none",
            }
            local cardCell = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 80, paddingHorizontal = 4, paddingVertical = 4, gap = 2,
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
                panel = cardCell, ring = ring, deskBar = deskBar, pic = pic, emptyLbl = emptyLbl, _person = nil,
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
        width = "100%", height = 290, padding = 2, gap = 5,
        flexDirection = "column", justifyContent = "space-between", flexShrink = 0, overflow = "hidden",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { seatGridRows[1], seatGridRows[2], seatGridRows[3], pageRow },
    }

    -- 底部大图速览底座（零框中框，左侧放大无框透明立绘 96x96 + 右侧紧凑数值）
    refs.selPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 96, height = 96, flexShrink = 0, glow = true }
    refs.selName = UI.Label { text = "阿杰 · 大厅37号", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.selTag = UI.Label { text = "常驻 · 好感0", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    refs.selSpec = UI.Label { text = "专精 · 毒奶粉代肝", fontSize = 11, color = UITheme.C.green, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.selStats = UI.Label { text = "专86 · 技84 · 素88 · 体100", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.selInfo = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", minHeight = 24, whiteSpace = "normal", lineHeight = 1.24, overflow = "hidden" }

    refs.btnChat = UITheme.Button {
        text = "聊聊", variant = "slate", flexGrow = 0.8, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if s then Crew.InteractPerson(s, selectedPersonId_, "chat") end
            notifyDirty(); CrewModal.Refresh()
        end,
    }
    refs.btnTreat = UITheme.Button {
        text = "请客¥10", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if s then Crew.InteractPerson(s, selectedPersonId_, "treat") end
            notifyDirty(); CrewModal.Refresh()
        end,
    }
    refs.btnSquad = UITheme.Button {
        text = "组队开黑", variant = "slate", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if s then Crew.InteractPerson(s, selectedPersonId_, "squad") end
            notifyDirty(); CrewModal.Refresh()
        end,
    }
    refs.btnRecruit = UITheme.Button {
        text = "收为小弟", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 2,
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
                    ModalNav.Navigate(function() CrewModal.Close() end,
                        function() CrewModal.Open(activeTab_) end,
                        function()
                            if callbacksRef.onOpenOrders then callbacksRef.onOpenOrders("my") end
                        end, "crew")
                end
            else
                Audio.Play("wb_click")
                subStage_ = "negotiate"
                CrewModal.Refresh()
            end
        end,
    }

    local detailBox = UI.Panel {
        width = "100%", height = 152, flexShrink = 0, paddingHorizontal = 2, paddingVertical = 3, gap = 4,
        flexDirection = "column", justifyContent = "space-between", overflow = "hidden",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            UI.Row {
                width = "100%", height = 98, gap = 8, alignItems = "center", flexShrink = 0,
                children = {
                    refs.selPortrait,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, justifyContent = "center",
                        children = {
                            UI.Row { width = "100%", gap = 4, alignItems = "center", children = { refs.selName, refs.selTag } },
                            refs.selSpec,
                            refs.selStats,
                            refs.selInfo,
                        },
                    },
                },
            },
            UI.Row {
                width = "100%", height = 34, gap = 4, paddingHorizontal = 2, flexShrink = 0,
                children = { refs.btnChat, refs.btnTreat, refs.btnSquad, refs.btnRecruit },
            },
        },
    }

    refs.mapView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = { zoneFilterRow, mapStage, detailBox },
    }

    -- -----------------------------------------------------------------------
    -- 2. 谈分成收小弟子页（大图主舞台 + 名气/好感双门槛 + 三卡并排大数字合约，0 废话）
    -- -----------------------------------------------------------------------
    refs.negPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 164, height = 164, flexShrink = 0, glow = true, glowCol = { 255, 168, 224 } }
    refs.negName = UI.Label { text = "阿杰", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.negSpec = UI.Label { text = "毒奶粉代肝", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.negStats = UI.Label { text = "专86 · 技84 · 素88", fontSize = 11, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.negGateRepLbl = UI.Label { text = "名气 8 / 20", fontSize = 12, fontWeight = "bold", color = UITheme.C.amber, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.negGateTrustLbl = UI.Label { text = "好感 10 / 60", fontSize = 12, fontWeight = "bold", color = UITheme.C.neonPink, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.negTreatBtn = UITheme.Button {
        text = "请能量饮¥12 +2好感", variant = "cyan", width = "100%", height = 30, fontSize = 11, paddingHorizontal = 4, flexShrink = 0,
        onClick = function()
            local s = stateRef and stateRef()
            if s then Crew.TreatBeforeTalk(s, selectedPersonId_) end
            notifyDirty(); CrewModal.Refresh()
        end,
    }

    local negHeroStage = UI.Row {
        width = "100%", height = 174, gap = 8, alignItems = "center", paddingHorizontal = 2, flexShrink = 0,
        children = {
            refs.negPortrait,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", gap = 5, justifyContent = "center",
                children = {
                    refs.negName,
                    refs.negSpec,
                    refs.negStats,
                    UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
                    refs.negGateRepLbl,
                    refs.negGateTrustLbl,
                    refs.negTreatBtn,
                },
            },
        },
    }

    local contractIcons = { "Textures/ui_hd/icons/cash.png", "Textures/ui_hd/icons/gold.png", "Textures/ui_hd/icons/star.png" }
    local contractKids = {}
    for ci, ct in ipairs(Crew.CONTRACTS) do
        local cId = ct.id
        local cRing = UITheme.NineSlice { preset = (ci == 1) and "cell_sel" or "cell" }
        local cIcon = UITheme.HDImage { src = contractIcons[ci] or "Textures/ui_hd/icons/cash.png", width = 34, height = 34, flexShrink = 0 }
        local cTitle = UI.Label { text = ct.name, fontSize = 12, fontWeight = "bold", color = UITheme.C.text, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
        local cBigVal = UI.Label { text = ct.ratioTxt or "50%", fontSize = 21, fontWeight = "bold", color = (ci == 1) and UITheme.C.gold or UITheme.C.cyan, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
        local cTag = UI.Label { text = ct.tag or "", fontSize = 10, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
        local card = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 136, paddingHorizontal = 4, paddingVertical = 10,
            flexDirection = "column", alignItems = "center", justifyContent = "space-between",
            borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
            children = { cRing, cIcon, cTitle, cBigVal, cTag },
            onClick = function()
                Audio.Play("wb_click")
                selectedContractId_ = cId
                CrewModal.Refresh()
            end,
        }
        refs.negContractCards[ci] = { ct = ct, ring = cRing, bigVal = cBigVal, tag = cTag, card = card }
        contractKids[ci] = card
    end

    local negContractSection = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 8, justifyContent = "center",
        children = {
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            UI.Label {
                text = "点击选择签约方案", fontSize = 11.5, color = UITheme.C.textSub,
                width = "100%", textAlign = "center", whiteSpace = "nowrap", flexShrink = 0,
            },
            UI.Row {
                width = "100%", height = 136, gap = 6, alignItems = "center", flexShrink = 0,
                children = contractKids,
            },
        },
    }

    refs.negSignBtn = UITheme.Button {
        text = "签下合约", variant = "gold", flexGrow = 1.6, flexBasis = 0, height = 38, fontSize = 13, paddingHorizontal = 6,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            if Crew.Recruit(s, selectedPersonId_, selectedContractId_) then
                subStage_ = nil
                activeTab_ = "map"
                notifyDirty()
                CrewModal.Refresh()
            end
        end,
    }
    local negBtnRow = UI.Row {
        width = "100%", height = 38, gap = 8, flexShrink = 0,
        children = {
            UITheme.Button {
                text = "返回", variant = "slate", flexGrow = 0.75, flexBasis = 0, height = 38, fontSize = 12,
                onClick = function() Audio.Play("wb_click"); subStage_ = nil; CrewModal.Refresh() end,
            },
            refs.negSignBtn,
        },
    }

    refs.negView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 8, justifyContent = "space-between",
        children = { negHeroStage, negContractSection, negBtnRow },
    }

    -- -----------------------------------------------------------------------
    -- 3. 常驻小弟队伍（1 行 6 槽切人条 + 无框 168px 大主舞台 + 2x2 零废话四维）
    -- -----------------------------------------------------------------------
    local slotRowCards = {}
    for idx = 1, 6 do
        local ring = UITheme.NineSlice { preset = "cell" }
        local pic = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = "100%", height = "100%" }
        local emptyLbl = UI.Label {
            text = "+", fontSize = 15, color = UITheme.C.textDim,
            width = "100%", textAlign = "center", pointerEvents = "none",
        }
        local slotPanel
        slotPanel = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 50, padding = 3,
            flexDirection = "row", justifyContent = "center", alignItems = "center", overflow = "hidden",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { ring, pic, emptyLbl },
            onClick = function()
                if slotPanel._memberId then
                    Audio.Play("wb_click")
                    selectedMemberId_ = slotPanel._memberId
                    payoutSubView_ = "member"
                    CrewModal.Refresh()
                end
            end,
        }
        refs.payoutMemberSlots[idx] = { panel = slotPanel, ring = ring, pic = pic, emptyLbl = emptyLbl }
        slotRowCards[idx] = slotPanel
    end

    refs.payoutEmptyRosterLbl = UI.Label {
        text = "暂无打手，先去俯视图招募（最多6人）",
        fontSize = 11, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.35,
    }
    refs.payoutRosterGrid = UI.Row {
        width = "100%", height = 50, gap = 5, alignItems = "center",
        children = slotRowCards,
    }
    refs.payoutRosterBox = UI.Panel {
        width = "100%", height = 52, padding = 1, flexShrink = 0,
        flexDirection = "column", justifyContent = "center", overflow = "hidden",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.payoutRosterGrid, refs.payoutEmptyRosterLbl },
    }

    refs.btnShowPayoutBill = UITheme.Button {
        text = "待结账单(1)", variant = "gold", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); payoutSubView_ = "payout"; CrewModal.Refresh() end,
    }
    refs.btnShowMemberStats = UITheme.Button {
        text = "打手详情", variant = "slate", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); payoutSubView_ = "member"; CrewModal.Refresh() end,
    }
    refs.payoutSwitchBar = UI.Row {
        width = "100%", height = 28, gap = 6, flexShrink = 0,
        children = { refs.btnShowPayoutBill, refs.btnShowMemberStats },
    }

    -- 成员大图主舞台 + 右侧核心状态徽章（彻底无外框、无废话说明书）
    refs.inspectorPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 166, height = 166, flexShrink = 0, glow = true, glowCol = { 80, 215, 255 } }
    refs.inspectorName = UI.Label { text = "阿杰", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.inspectorSeat = UI.Label { text = "大厅37号", fontSize = 11, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.inspectorStatus = UI.Label { text = "空闲待命", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.green, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.inspectorSub = UI.Label { text = "毒奶粉代肝 · 五五分成", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.inspectorKpi = UI.Label { text = "忠100  士100  完5单", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }

    local inspectorHeroStage = UI.Row {
        width = "100%", height = 172, gap = 8, alignItems = "center", paddingHorizontal = 2, flexShrink = 0,
        children = {
            refs.inspectorPortrait,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", gap = 6, justifyContent = "center",
                children = {
                    refs.inspectorName,
                    refs.inspectorSeat,
                    refs.inspectorStatus,
                    UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
                    refs.inspectorSub,
                    refs.inspectorKpi,
                },
            },
        },
    }

    -- 2×2 紧凑四维进度条矩阵（零解释长句，数字大而醒目）
    local statSpecs = {
        { key = "spec",    title = "游戏专精", col = UITheme.C.cyan },
        { key = "tech",    title = "游戏技术", col = UITheme.C.gold },
        { key = "quality", title = "职业素质", col = UITheme.C.neonPink },
        { key = "stamina", title = "当前体力", col = UITheme.C.green },
    }
    local statCells = {}
    for si, sp in ipairs(statSpecs) do
        local titleW = UI.Label { text = sp.title, fontSize = 11.5, color = UITheme.C.textSub, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap" }
        local valW = UI.Label { text = "86", fontSize = 16, fontWeight = "bold", color = sp.col, whiteSpace = "nowrap", flexShrink = 0 }
        local barW = CrewStatBar { width = "100%", height = 8, ratio = 0.8, color = sp.col }
        refs.payoutStatRows[sp.key] = { val = valW, bar = barW, defaultCol = sp.col }
        statCells[si] = UI.Column {
            flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, paddingHorizontal = 4, paddingVertical = 2,
            children = {
                UI.Row { width = "100%", alignItems = "center", children = { titleW, valW } },
                barW,
            },
        }
    end

    local statMatrixBox = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 82, gap = 10, justifyContent = "center",
        children = {
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            UI.Row { width = "100%", gap = 12, alignItems = "center", children = { statCells[1], statCells[2] } },
            UI.Row { width = "100%", gap = 12, alignItems = "center", children = { statCells[3], statCells[4] } },
        },
    }

    refs.btnRosterCare = UITheme.Button {
        text = "送泡面 ¥8 (+35体)", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if s and selectedMemberId_ then
                Crew.CareMember(s, selectedMemberId_)
                notifyDirty(); CrewModal.Refresh()
            end
        end,
    }
    refs.btnRosterAssign = UITheme.Button {
        text = "去订单派活", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 36, fontSize = 12, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedMemberId_ then return end
            local m = Crew.GetMember(s, selectedMemberId_)
            if m and m.strike and (m.owedWage or 0) > 0 then
                Crew.PayOwedWage(s, m.id)
                notifyDirty(); CrewModal.Refresh()
            else
                ModalNav.Navigate(function() CrewModal.Close() end,
                    function() CrewModal.Open(activeTab_) end,
                    function()
                        if callbacksRef.onOpenOrders then callbacksRef.onOpenOrders("my") end
                    end, "crew")
            end
        end,
    }

    refs.payoutInspectorBox = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6, justifyContent = "space-between",
        children = {
            inspectorHeroStage,
            statMatrixBox,
            UI.Row {
                width = "100%", height = 36, gap = 8, flexShrink = 0,
                children = { refs.btnRosterCare, refs.btnRosterAssign },
            },
        },
    }

    -- 待发薪结算卡（左无框大立绘 116px + 精简账目 + 结薪按钮）
    refs.payoutPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 116, height = 116, flexShrink = 0, glow = true, glowCol = { 255, 206, 86 } }
    refs.payoutHead = UI.Label { text = "", fontSize = 14.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.payoutCountLbl = UI.Label { text = "", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    refs.payoutSpeech = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.28 }
    refs.payoutDetail = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.green, width = "100%", whiteSpace = "normal", lineHeight = 1.38 }

    local winSpecs = {
        { id = "full",  text = "全额发薪", variant = "gold" },
        { id = "bonus", text = "多发¥10红包", variant = "green" },
        { id = "skim",  text = "黑心克扣一半", variant = "danger" },
        { id = "owe",   text = "先欠着画大饼", variant = "slate" },
    }
    local winBtnRow1, winBtnRow2 = {}, {}
    for wi, sp in ipairs(winSpecs) do
        local b = UITheme.Button {
            text = sp.text, variant = sp.variant, flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11, paddingHorizontal = 3,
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
            text = sp.text, variant = sp.variant, flexGrow = 1, flexBasis = 0, height = 36, fontSize = 10.5, paddingHorizontal = 2,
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
            UI.Row { width = "100%", height = 36, gap = 6, paddingHorizontal = 2, children = winBtnRow1 },
            UI.Row { width = "100%", height = 36, gap = 6, paddingHorizontal = 2, children = winBtnRow2 },
        },
    }
    refs.payoutFailBox = UI.Row { width = "100%", height = 36, gap = 5, paddingHorizontal = 2, children = failBtns }
    refs.payoutCardBox = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 8, justifyContent = "space-between",
        children = {
            UI.Row {
                width = "100%", height = 120, gap = 10, alignItems = "center", paddingHorizontal = 2, flexShrink = 0,
                children = {
                    refs.payoutPortrait,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, justifyContent = "center",
                        children = {
                            UI.Row { width = "100%", gap = 4, alignItems = "center", children = { refs.payoutHead, refs.payoutCountLbl } },
                            refs.payoutSpeech,
                        },
                    },
                },
            },
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            UI.Panel {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, justifyContent = "center",
                paddingHorizontal = 4, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { refs.payoutDetail },
            },
            refs.payoutWinBox,
            refs.payoutFailBox,
        },
    }
    refs.payoutEmptyLbl = UI.Label {
        text = "当前暂无签约打手或待结算账单",
        fontSize = 12, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.4,
    }
    refs.payoutView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = { refs.payoutRosterBox, refs.payoutSwitchBar, refs.payoutCardBox, refs.payoutInspectorBox, refs.payoutEmptyLbl },
    }

    -- -----------------------------------------------------------------------
    -- 3. 网吧 VIP 包厢打金工作室（双层好感门槛 ≥82 · 挂机收菜回买网吧主线）
    -- -----------------------------------------------------------------------
    local stuHero = UI.Row {
        width = "100%", height = 84, gap = 10, alignItems = "center", paddingHorizontal = 4, flexShrink = 0,
        children = {
            UI.Panel {
                width = 76, height = 76, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent, flexShrink = 0,
                children = { UITheme.HDImage { src = "Textures/ui_hd/icons/studio.png", width = 68, height = 68 } },
            },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, justifyContent = "center",
                children = {
                    UI.Label { text = "网吧 VIP 包厢工作室", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" },
                    UI.Label { text = "3位好感≥85小弟进包厢自动收菜！", fontSize = 10.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "normal", lineHeight = 1.3 },
                },
            },
        },
    }

    local progSpecs = {
        { key = "crew",  label = "在编小弟", col = UITheme.C.cyan },
        { key = "elite", label = "铁杆好感≥85", col = UITheme.C.neonPink },
        { key = "cash",  label = "VIP包厢押金", col = UITheme.C.gold },
    }
    local progNodes = {}
    for pi, sp in ipairs(progSpecs) do
        local pLbl = UI.Label { text = sp.label, fontSize = 10.5, color = UITheme.C.textSub, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap" }
        local pVal = UI.Label { text = "0/3", fontSize = 11, fontWeight = "bold", color = sp.col, whiteSpace = "nowrap", flexShrink = 0 }
        local pBar = CrewStatBar { width = "100%", height = 6, ratio = 0.0, color = sp.col }
        refs.stuProgRows[sp.key] = { val = pVal, bar = pBar, defaultCol = sp.col }
        progNodes[pi] = UI.Column {
            width = "100%", gap = 2,
            children = { UI.Row { width = "100%", alignItems = "center", children = { pLbl, pVal } }, pBar },
        }
    end

    local candNodes = {}
    for ci = 1, 4 do
        local av = UITheme.HDImage { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 26, height = 26, flexShrink = 0 }
        local nm = UI.Label { text = "", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local trL = UI.Label { text = "好感 0/82", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.neonPink, whiteSpace = "nowrap", flexShrink = 0 }
        local actBtn = UITheme.Button {
            text = "请能量饮¥12", variant = "cyan", width = 76, height = 24, fontSize = 9.5, paddingHorizontal = 3, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local row = refs.stuCandRows[ci]
                if s and row and row._memberId then
                    Crew.TreatBeforeTalk(s, row._memberId)
                    notifyDirty(); CrewModal.Refresh()
                end
            end,
        }
        local rowP = UI.Panel {
            width = "100%", height = 34, paddingHorizontal = 8, paddingVertical = 3, gap = 6,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "cell" }, av, nm, trL, actBtn },
        }
        refs.stuCandRows[ci] = { panel = rowP, av = av, nm = nm, trL = trL, btn = actBtn, _memberId = nil }
        candNodes[ci] = rowP
    end

    refs.stuUnlockBtn = UITheme.Button {
        text = string.format("包下VIP包厢 · 开工作室 (¥%d)", Studio.BOOTH_DEPOSIT), variant = "gold", width = "100%", height = 40, fontSize = 12,
        onClick = function()
            local s = stateRef and stateRef()
            if s and Studio.UnlockBooth(s) then
                notifyDirty(); CrewModal.Refresh()
            end
        end,
    }

    refs.stuLockCollectBtn = UITheme.Button {
        text = "一键收账", variant = "cyan", width = "100%", height = 32, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if s and GameEngine.CollectIdlePool(s) then
                notifyDirty(); CrewModal.Refresh()
            end
        end,
    }

    refs.stuLockBox = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 7, justifyContent = "space-between",
        children = {
            stuHero,
            UI.Column { width = "100%", gap = 6, paddingHorizontal = 2, flexShrink = 0, children = progNodes },
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            UI.Column { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 4, children = candNodes },
            refs.stuLockCollectBtn,
            refs.stuUnlockBtn,
        },
    }

    refs.stuVaultAmtLbl = UI.Label {
        text = "待收菜 ¥0", fontSize = 17, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.stuVaultMetaLbl = UI.Label {
        text = "时产 ¥0/h · 0/5席 · 囤菜 0/24h", fontSize = 10.5, color = UITheme.C.cyan,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.stuCollectBtn = UITheme.Button {
        text = "一键收账", variant = "gold", width = 88, height = 38, fontSize = 12, paddingHorizontal = 4, flexShrink = 0,
        onClick = function()
            local s = stateRef and stateRef()
            if s and GameEngine.CollectIdlePool(s) then
                notifyDirty(); CrewModal.Refresh()
            end
        end,
    }
    local vaultCard = UI.Panel {
        width = "100%", height = 74, paddingHorizontal = 10, paddingVertical = 8, gap = 8,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UITheme.HDImage { src = "Textures/ui_hd/icons/studio.png", width = 46, height = 46, flexShrink = 0 },
            UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3, children = { refs.stuVaultAmtLbl, refs.stuVaultMetaLbl } },
            refs.stuCollectBtn,
        },
    }

    local seatNodes = {}
    for si = 1, 6 do
        local av = UITheme.HDImage { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 28, height = 28, flexShrink = 0 }
        local nm = UI.Label { text = "", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local stL = UI.Label { text = "", fontSize = 10, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap", flexShrink = 0 }
        local btn = UITheme.Button {
            text = "进包厢", variant = "cyan", width = 72, height = 26, fontSize = 10, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local row = refs.stuSeatRows[si]
                if not s or not row or not row._memberId then return end
                if row._action == "treat" then
                    Crew.TreatBeforeTalk(s, row._memberId)
                else
                    Studio.ToggleAssign(s, row._memberId)
                end
                notifyDirty(); CrewModal.Refresh()
            end,
        }
        local rp = UI.Panel {
            width = "100%", height = 38, paddingHorizontal = 8, paddingVertical = 4, gap = 6,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "cell" }, av, nm, stL, btn },
        }
        refs.stuSeatRows[si] = { panel = rp, av = av, nm = nm, stL = stL, btn = btn, _memberId = nil, _action = "assign" }
        seatNodes[si] = rp
    end

    refs.stuExpandBtn = UITheme.Button {
        text = "扩席 ¥1800", variant = "slate", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if s and Studio.ExpandSeat(s) then notifyDirty(); CrewModal.Refresh() end
        end,
    }
    refs.stuFeedBtn = UITheme.Button {
        text = "宵夜 +20%", variant = "green", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if s and Studio.FeedWorkers(s) then notifyDirty(); CrewModal.Refresh() end
        end,
    }
    refs.stuSpreadBtn = UITheme.Button {
        text = "防封号 ¥300", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = stateRef and stateRef()
            if s and Studio.ToggleSpread(s) then notifyDirty(); CrewModal.Refresh() end
        end,
    }

    refs.stuRunBox = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6, justifyContent = "space-between",
        children = {
            vaultCard,
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                children = { UI.Column { width = "100%", gap = 4, children = seatNodes } },
            },
            UI.Row {
                width = "100%", height = 34, gap = 5, flexShrink = 0,
                children = { refs.stuExpandBtn, refs.stuFeedBtn, refs.stuSpreadBtn },
            },
        },
    }

    refs.studioView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = { refs.stuLockBox, refs.stuRunBox },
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
            refs.studioView,
            refs.negView,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 60, backgroundColor = UITheme.C.backdropDeep,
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
    elseif tab == "studio" then
        activeTab_ = "studio"
    elseif tab == "map" or tab == "team" then
        activeTab_ = "map"
    elseif cr and #(cr.pendingPayouts or {}) > 0 then
        activeTab_ = "payout"
    elseif Studio.HasCollectAlert(s) then
        activeTab_ = "studio"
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
    ModalNav.Clear()
end

function CrewModal.IsOpen()
    return isOpen_
end

function CrewModal.HasAlert(s)
    local cr = s and s.p1 and s.p1.crew
    if cr ~= nil and #(cr.pendingPayouts or {}) > 0 then return true end
    return Studio.HasCollectAlert(s)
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
    refs.tabMap:SetLabel(string.format("机位(%d/%d)", presentCnt, totalCnt))
    refs.tabPayout:SetLabel(#payouts > 0 and string.format("发薪(%d)", #payouts) or "打手·发薪")
    refs.payoutDot:SetVisible(#payouts > 0)
    local stuAlert = Studio.HasCollectAlert(s)
    local stObj = Studio.Ensure(s)
    local idlePoolAmt = math.floor((s.p1 and s.p1.idlePool or 0) + 0.5)
    local totalVault = idlePoolAmt + ((stObj and stObj.unlocked) and math.floor(stObj.vaultCash or 0) or 0)
    if refs.studioDot then refs.studioDot:SetVisible(stuAlert or totalVault >= 10) end
    if totalVault >= 1 then
        refs.tabStudio:SetLabel(string.format("收账¥%d", totalVault))
    else
        refs.tabStudio:SetLabel("包厢工作室")
    end

    local inNeg = (subStage_ == "negotiate")
    refs.tabMap:SetVariant((not inNeg and activeTab_ == "map") and "gold" or "slate")
    refs.tabPayout:SetVariant((not inNeg and activeTab_ == "payout") and "gold" or "slate")
    refs.tabStudio:SetVariant((not inNeg and activeTab_ == "studio") and "gold" or "slate")

    setVis(refs.negView, inNeg)
    setVis(refs.mapView, (not inNeg) and activeTab_ == "map")
    setVis(refs.payoutView, (not inNeg) and activeTab_ == "payout")
    setVis(refs.studioView, (not inNeg) and activeTab_ == "studio")

    if inNeg then
        local cand = Crew.GetRosterPerson(selectedPersonId_) or Crew.ROSTER[1]
        local trust = math.floor(Crew.GetCandidateTrust(s, cand))
        local rep = math.floor(cr.rep or 8)
        local gate = Crew.GetRecruitGate(s)
        local cst = Crew.GetPersonStats(cand)
        local zm = ZONE_META[cand.zone] or ZONE_META.hall
        local selCt = Crew.CONTRACTS[1]
        for _, cRow in ipairs(Crew.CONTRACTS) do
            if cRow.id == selectedContractId_ then selCt = cRow break end
        end
        local needTrust = math.min(100, (gate.trust or 60) + (selCt.reqExtra or 0))
        local repOk = (rep >= gate.minRep)
        local trustOk = (trust >= needTrust)

        refs.negPortrait:SetSource("Textures/" .. cand.portrait, nil, { zm.barCol[1], zm.barCol[2], zm.barCol[3] })
        refs.negName:SetText(cand.name .. " · " .. (cand.seatLabel or ""))
        refs.negSpec:SetText("专精 · " .. cand.specialtyName)
        refs.negStats:SetText(string.format("专%d  技%d  素%d", cst.specScore, cst.tech, cst.quality))

        refs.negGateRepLbl:SetText(string.format("名气 %d / %d%s", rep, gate.minRep, repOk and " ✓" or ""))
        refs.negGateRepLbl:SetFontColor(repOk and UITheme.C.green or UITheme.C.amber)
        refs.negGateTrustLbl:SetText(string.format("好感 %d / %d%s", trust, needTrust, trustOk and " ✓" or ""))
        refs.negGateTrustLbl:SetFontColor(trustOk and UITheme.C.green or UITheme.C.neonPink)

        local vs = Crew.GetVisitorState(s, cand.id)
        local negTreated = (vs and vs.treatedDay) == (s.day or 1)
        refs.negTreatBtn:SetLabel(negTreated and "今日已请(限1次)" or "请能量饮¥12 +2好感")
        refs.negTreatBtn:SetBtnDisabled(negTreated or (s.cash or 0) < 12)
        refs.negTreatBtn:SetDisabledHint(negTreated
            and ("每人每日限请客1次，今天已请过" .. cand.name .. "，明天再来")
            or "请喝冰能量饮需要 ¥12，当前随身现金不足")

        for _, row in ipairs(refs.negContractCards) do
            local isSel = (row.ct.id == selectedContractId_)
            row.ring:SetPreset(isSel and "cell_sel" or "cell", nil, 1.0)
            row.bigVal:SetFontColor(isSel and UITheme.C.gold or UITheme.C.cyan)
        end

        local okSign, reason = Crew.CanNegotiate(s, cand.id, selectedContractId_)
        refs.negSignBtn:SetLabel(okSign and ("签下【" .. selCt.name .. "】") or (reason or "条件不足"))
        refs.negSignBtn:SetBtnDisabled(not okSign)
        if not okSign then
            if #(cr.members or {}) >= (Crew.MAX_MEMBERS or 6) then
                refs.negSignBtn:SetDisabledHint("核心班底最多招募 6 位兄弟")
            else
                local dRep = math.max(0, (gate.minRep or 20) - rep)
                local dTrust = math.max(0, needTrust - trust)
                if dRep > 0 and dTrust > 0 then
                    refs.negSignBtn:SetDisabledHint(string.format("还差名气%d、好感%d（需名气%d·好感%d）", dRep, dTrust, gate.minRep, needTrust))
                elseif dRep > 0 then
                    refs.negSignBtn:SetDisabledHint(string.format("还差名气%d（需%d），多打单比赛涨名气", dRep, gate.minRep))
                elseif dTrust > 0 then
                    refs.negSignBtn:SetDisabledHint(string.format("还差好感%d（需%d），聊聊请客涨好感", dTrust, needTrust))
                else
                    refs.negSignBtn:SetDisabledHint(reason or "暂不满足签约条件")
                end
            end
        else
            refs.negSignBtn:SetDisabledHint(nil)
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
                    local isSel = (selectedPersonId_ == p.id)
                    cell.ring:SetPreset(isSel and "cell_sel" or "cell", nil, 1.0)
                    cell.pic:SetSource("Textures/" .. p.portrait)
                else
                    cell.ring:SetPreset("cell", nil, 0.35)
                    cell.emptyLbl:SetText("空座")
                end
            else
                cell._person = nil
                setVis(cell.panel, true)
                cell.deskBar:SetStyle({ backgroundColor = UITheme.C.transparent })
                cell.ring:SetPreset("cell", nil, 0.0)
                setVis(cell.pic, false)
                setVis(cell.emptyLbl, false)
            end
        end

        refs.pagePrevBtn:SetBtnDisabled(curPage_ <= 1)
        refs.pagePrevBtn:SetDisabledHint("已经是第一页了")
        refs.pageNextBtn:SetBtnDisabled(curPage_ >= maxPage)
        refs.pageNextBtn:SetDisabledHint("已经是最后一页了")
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
        local zmSel = ZONE_META[selP.zone] or ZONE_META.hall
        local st = Crew.GetPersonStats(member or selP)

        refs.selPortrait:SetSource("Textures/" .. selP.portrait, nil, { zmSel.barCol[1], zmSel.barCol[2], zmSel.barCol[3] })
        refs.selName:SetText(selP.name .. " · " .. selP.seatLabel)
        refs.selStats:SetText(string.format("专%d · 技%d · 素%d · 体%d",
            st.specScore, st.tech, st.quality, math.floor(st.stamina + 0.5)))
        if member then
            refs.selTag:SetText(member.strike and "罢工中!" or "已常驻")
            refs.selTag:SetFontColor(member.strike and UITheme.C.red or UITheme.C.green)
            refs.selSpec:SetText(string.format("%s · %s · 忠%d 士%d", member.specialtyName, member.contractName, math.floor(member.loyalty or 65), math.floor(member.morale or 70)))
            if member.activeOrder then
                refs.selInfo:SetText(string.format("打单【%s】%d/%d分", member.activeOrder.title, math.floor(member.activeOrder.elapsed or 0), math.floor(member.activeOrder.duration or 60)))
            else
                refs.selInfo:SetText(string.format("已完 %d 单 · 空闲待命", member.doneCount or 0))
            end
            refs.btnRecruit:SetLabel(member.strike and ("补¥" .. (member.owedWage or 0)) or (member.activeOrder and "送面¥8" or "去派活"))
            refs.btnRecruit:SetVariant(member.strike and "danger" or (member.activeOrder and "green" or "gold"))
            refs.btnRecruit:SetBtnDisabled(false)
        else
            local tagTxt = selP.permanent and ("常驻 · 好感" .. trust) or ("过客" .. math.max(1, (vs and vs.stayLeft) or 1) .. "天 · 好感" .. trust)
            refs.selTag:SetText(tagTxt)
            refs.selTag:SetFontColor(selP.permanent and UITheme.C.cyan or UITheme.C.neonPink)
            refs.selSpec:SetText("专精 · " .. selP.specialtyName)
            refs.selInfo:SetText(selP.intro)
            refs.btnRecruit:SetLabel("收为小弟")
            refs.btnRecruit:SetVariant("gold")
            refs.btnRecruit:SetBtnDisabled(false)
        end
        local chattedToday = (vs and vs.chattedDay) == (s.day or 1)
        local treatedToday = (vs and vs.treatedDay) == (s.day or 1)
        refs.btnChat:SetLabel(chattedToday and "今日已聊" or "聊聊")
        refs.btnChat:SetBtnDisabled(chattedToday)
        refs.btnChat:SetDisabledHint("今天已经跟" .. selP.name .. "聊过近况（每日限1次）")
        refs.btnTreat:SetLabel(treatedToday and "今日已请" or "请客¥10")
        refs.btnTreat:SetBtnDisabled(treatedToday or (s.cash or 0) < 10)
        refs.btnTreat:SetDisabledHint(treatedToday
            and ("每人每日限请客1次，今天已请过" .. selP.name .. "，明天再来")
            or "请客买水请饮料需要 ¥10，当前随身现金不足")
        refs.btnSquad:SetBtnDisabled(trust < 30 or (s.p1.buddySlicesLeft or 0) > 0)
        refs.btnSquad:SetDisabledHint((trust < 30)
            and string.format("好感满 30 才肯双排开黑（还差%d）", 30 - trust)
            or "已有开黑搭子在车上，先打完当前3小时")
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
                    slot.panel._memberId = m.id
                    slot.ring:SetPreset(isSel and "cell_sel" or "cell", nil, 1.0)
                    setVis(slot.pic, true)
                    if slot.emptyLbl then setVis(slot.emptyLbl, false) end
                    slot.pic:SetSource("Textures/" .. (m.portrait or "ui_hd/portraits/buddy_ajie.png"))
                else
                    slot.panel._memberId = nil
                    slot.ring:SetPreset("cell", nil, 0.25)
                    setVis(slot.pic, false)
                    if slot.emptyLbl then setVis(slot.emptyLbl, true) end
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
                refs.payoutHead:SetText(po.memberName .. " · 完单发薪")
                refs.payoutSpeech:SetText(string.format("「老板已打款 ¥%d，按【%s】应付 ¥%d！」", po.bossPay, po.contractName or "合同", wage))
                refs.payoutDetail:SetText(string.format("【%s】\n全款 +¥%d   |   应付 ¥%d   |   净赚 +¥%d", po.orderTitle, po.bossPay, wage, net))
                refs.payoutDetail:SetFontColor(UITheme.C.green)
                refs.payoutWinBtns.full:SetLabel("全额 ¥" .. wage)
                refs.payoutWinBtns.bonus:SetLabel("红包 ¥" .. (wage + 10))
                refs.payoutWinBtns.skim:SetLabel("克扣只发¥" .. math.floor(wage * 0.5))
            else
                refs.payoutHead:SetText(po.memberName .. " · 冲单翻车")
                refs.payoutSpeech:SetText(string.format("「【%s】翻车索赔 ¥%d，哥怎么处理？」", po.orderTitle, po.lossAmt or 20))
                refs.payoutDetail:SetText(string.format("翻车索赔：¥%d", po.lossAmt or 20))
                refs.payoutDetail:SetFontColor(UITheme.C.red)
            end
        elseif showInspector and selM then
            local mst = Crew.GetPersonStats(selM)
            local rp = Crew.GetRosterPerson(selM.id)
            local zmM = ZONE_META[rp and rp.zone or "hall"] or ZONE_META.hall
            refs.inspectorPortrait:SetSource("Textures/" .. (selM.portrait or "ui_hd/portraits/buddy_ajie.png"), nil, { zmM.barCol[1], zmM.barCol[2], zmM.barCol[3] })
            refs.inspectorName:SetText(selM.name)
            refs.inspectorSeat:SetText(selM.seatLabel or "")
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
            refs.inspectorSub:SetText((selM.specialtyName or "") .. " · " .. (selM.contractName or ""))
            refs.inspectorKpi:SetText(string.format("忠%d  士%d  完%d单",
                math.floor(selM.loyalty or 65), math.floor(selM.morale or 70), selM.doneCount or 0))

            local rowSpec = refs.payoutStatRows.spec
            rowSpec.val:SetText(tostring(mst.specScore))
            rowSpec.bar:SetProgress(mst.specScore / 100, rowSpec.defaultCol)

            local rowTech = refs.payoutStatRows.tech
            rowTech.val:SetText(tostring(mst.tech))
            rowTech.bar:SetProgress(mst.tech / 100, rowTech.defaultCol)

            local rowQual = refs.payoutStatRows.quality
            rowQual.val:SetText(tostring(mst.quality))
            rowQual.bar:SetProgress(mst.quality / 100, rowQual.defaultCol)

            local rowSt = refs.payoutStatRows.stamina
            local stVal = math.floor(mst.stamina + 0.5)
            local stCol = (stVal < 35) and UITheme.C.red or rowSt.defaultCol
            rowSt.val:SetText(tostring(stVal))
            rowSt.val:SetFontColor(stCol)
            rowSt.bar:SetProgress(stVal / mst.maxStamina, stCol)

            refs.btnRosterCare:SetBtnDisabled((s.cash or 0) < 8 or stVal >= mst.maxStamina)
            refs.btnRosterCare:SetDisabledHint((stVal >= mst.maxStamina)
                and "当前体力已满，无需补充"
                or "泡面补体力需 ¥8，随身现金不足")
            if selM.strike and (selM.owedWage or 0) > 0 then
                refs.btnRosterAssign:SetLabel("补清欠薪 ¥" .. selM.owedWage)
                refs.btnRosterAssign:SetVariant("danger")
            else
                refs.btnRosterAssign:SetLabel(selM.activeOrder and "查看进度" or "去订单派活")
                refs.btnRosterAssign:SetVariant("gold")
            end
        end
    elseif activeTab_ == "studio" then
        local st = Studio.Ensure(s)
        local elig = Studio.GetEligibility(s)
        setVis(refs.stuLockBox, not st.unlocked)
        setVis(refs.stuRunBox, st.unlocked)

        if not st.unlocked then
            local rCrew = refs.stuProgRows.crew
            rCrew.val:SetText(string.format("%d/%d%s", elig.crewCount, elig.needCrew, elig.crewCount >= elig.needCrew and " ✓" or ""))
            rCrew.val:SetFontColor(elig.crewCount >= elig.needCrew and UITheme.C.green or rCrew.defaultCol)
            rCrew.bar:SetProgress(elig.crewCount / elig.needCrew, elig.crewCount >= elig.needCrew and UITheme.C.green or rCrew.defaultCol)

            local rEl = refs.stuProgRows.elite
            rEl.val:SetText(string.format("%d/%d%s", elig.eliteCount, elig.needCrew, elig.eliteCount >= elig.needCrew and " ✓" or ""))
            rEl.val:SetFontColor(elig.eliteCount >= elig.needCrew and UITheme.C.green or rEl.defaultCol)
            rEl.bar:SetProgress(elig.eliteCount / elig.needCrew, elig.eliteCount >= elig.needCrew and UITheme.C.green or rEl.defaultCol)

            local rCash = refs.stuProgRows.cash
            local cashVal = math.floor(s.cash or 0)
            rCash.val:SetText(string.format("¥%d/%d%s", math.min(cashVal, elig.deposit), elig.deposit, elig.cashOk and " ✓" or ""))
            rCash.val:SetFontColor(elig.cashOk and UITheme.C.green or rCash.defaultCol)
            rCash.bar:SetProgress(cashVal / elig.deposit, elig.cashOk and UITheme.C.green or rCash.defaultCol)

            local rows = elig.memberRows or {}
            for ci = 1, 4 do
                local crRow = refs.stuCandRows[ci]
                local mr = rows[ci]
                if mr then
                    local m = mr.member
                    setVis(crRow.panel, true)
                    crRow._memberId = m.id
                    crRow.av:SetSource("Textures/" .. (m.portrait or "ui_hd/portraits/buddy_ajie.png"))
                    crRow.nm:SetText(m.name .. " · " .. (m.specialtyName or "小弟"))
                    crRow.trL:SetText(string.format("好感 %d/%d", mr.trust, Studio.MIN_MEMBER_TRUST or 85))
                    crRow.trL:SetFontColor(mr.trustOk and UITheme.C.green or UITheme.C.neonPink)
                    setVis(crRow.btn, true)
                    if mr.trustOk then
                        crRow.btn:SetLabel("已达铁杆 ✓")
                        crRow.btn:SetVariant("green")
                        crRow.btn:SetBtnDisabled(true)
                        crRow.btn:SetDisabledHint("已达到包厢铁杆好感门槛")
                    else
                        local vs = Crew.GetVisitorState(s, m.id)
                        local treated = (vs and vs.treatedDay == (s.day or 1))
                        crRow.btn:SetLabel(treated and "今日已请" or "请能量饮¥12")
                        crRow.btn:SetVariant("cyan")
                        crRow.btn:SetBtnDisabled(treated or (s.cash or 0) < 12)
                        crRow.btn:SetDisabledHint(treated
                            and ("今天已请过" .. m.name .. "，每日限1次")
                            or "请喝能量饮需 ¥12，随身现金不足")
                    end
                elseif ci == 1 and #rows == 0 then
                    setVis(crRow.panel, true)
                    crRow._memberId = nil
                    crRow.av:SetSource("Textures/ui_hd/portraits/buddy_ajie.png")
                    crRow.nm:SetText("先去「机位」招收小弟")
                    crRow.trL:SetText("需名气20·好感48")
                    crRow.trL:SetFontColor(UITheme.C.amber)
                    setVis(crRow.btn, false)
                else
                    crRow._memberId = nil
                    setVis(crRow.panel, false)
                end
            end

            local poolAmt = math.floor((s.p1 and s.p1.idlePool or 0) + 0.5)
            if refs.stuLockCollectBtn then
                setVis(refs.stuLockCollectBtn, poolAmt >= 1)
                if poolAmt >= 1 then
                    refs.stuLockCollectBtn:SetLabel("收账 ¥" .. poolAmt)
                end
            end
            refs.stuUnlockBtn:SetLabel(elig.canUnlock and string.format("包下VIP包厢 · 开工作室 (¥%d)", Studio.BOOTH_DEPOSIT) or (elig.reason or "条件不足"))
            refs.stuUnlockBtn:SetBtnDisabled(not elig.canUnlock)
            refs.stuUnlockBtn:SetDisabledHint(elig.reason or "暂未满足开启工作室条件")
        else
            local rate, activeCnt = Studio.CalcHourlyRate(s)
            local poolAmt = math.floor((s.p1 and s.p1.idlePool or 0) + 0.5)
            local vaultAmt = math.floor((st.vaultCash or 0) + poolAmt + 0.5)
            refs.stuVaultAmtLbl:SetText(string.format("待收账 ¥%d", vaultAmt))
            refs.stuVaultMetaLbl:SetText(string.format("时产 ¥%.0f/h · %d/%d席 · 囤 %d/24h%s",
                rate, activeCnt, st.seats or 3, math.floor(st.vaultHours or 0),
                (st.moraleBuffHours or 0) > 0 and " · 宵夜+40%" or ""))
            refs.stuCollectBtn:SetLabel(vaultAmt > 0 and ("收账 ¥" .. vaultAmt) or "产币中")
            refs.stuCollectBtn:SetBtnDisabled(vaultAmt <= 0)
            refs.stuCollectBtn:SetDisabledHint("包厢工作室暂无待收收益，挂机中")

            local rows = elig.memberRows or {}
            for si = 1, 6 do
                local sr = refs.stuSeatRows[si]
                local mr = rows[si]
                if mr then
                    local m = mr.member
                    setVis(sr.panel, true)
                    sr._memberId = m.id
                    sr.av:SetSource("Textures/" .. (m.portrait or "ui_hd/portraits/buddy_ajie.png"))
                    sr.nm:SetText(string.format("%s（好感%d）", m.name, mr.trust))
                    if mr.inBooth then
                        sr._action = "assign"
                        sr.stL:SetText(m.strike and "罢工停机" or (m.activeOrder and "出单中 · 留座" or "包厢挂机中"))
                        sr.stL:SetFontColor((m.strike or m.activeOrder) and UITheme.C.textSub or UITheme.C.gold)
                        sr.btn:SetLabel("撤出")
                        sr.btn:SetVariant("slate")
                        sr.btn:SetBtnDisabled(false)
                    elseif mr.trustOk then
                        sr._action = "assign"
                        sr.stL:SetText("铁杆待命")
                        sr.stL:SetFontColor(UITheme.C.green)
                        sr.btn:SetLabel("进包厢")
                        sr.btn:SetVariant("gold")
                        sr.btn:SetBtnDisabled(#(st.assignedIds or {}) >= (st.seats or 3))
                        sr.btn:SetDisabledHint("包厢席位已满，请先扩席或撤出")
                    else
                        sr._action = "treat"
                        sr.stL:SetText("需好感≥" .. tostring(Studio.MIN_MEMBER_TRUST or 85))
                        sr.stL:SetFontColor(UITheme.C.neonPink)
                        local vs = Crew.GetVisitorState(s, m.id)
                        local treated = (vs and vs.treatedDay == (s.day or 1))
                        sr.btn:SetLabel(treated and "已请水" or "请能量饮¥12")
                        sr.btn:SetVariant("cyan")
                        sr.btn:SetBtnDisabled(treated or (s.cash or 0) < 12)
                        sr.btn:SetDisabledHint(treated
                            and ("今天已请过" .. m.name .. "，每日限1次")
                            or "请喝能量饮需 ¥12，随身现金不足")
                    end
                else
                    sr._memberId = nil
                    setVis(sr.panel, false)
                end
            end

            local canExp = (st.seats or 3) < Studio.MAX_SEATS and (s.cash or 0) >= Studio.SEAT_PRICE
            local curStSeats = st.seats or 3
            refs.stuExpandBtn:SetLabel(curStSeats >= Studio.MAX_SEATS and "已满5席" or ("扩席 ¥" .. Studio.SEAT_PRICE))
            refs.stuExpandBtn:SetBtnDisabled(not canExp)
            refs.stuExpandBtn:SetDisabledHint((curStSeats >= Studio.MAX_SEATS)
                and "工作室包厢已达最大席位"
                or string.format("扩建包厢席位需 ¥%d，现金不足", Studio.SEAT_PRICE))

            local feedCost = math.max(1, #(st.assignedIds or {})) * (Studio.FEED_COST_PER_SEAT or 10)
            refs.stuFeedBtn:SetLabel("宵夜 ¥" .. feedCost)
            refs.stuFeedBtn:SetBtnDisabled(#(st.assignedIds or {}) == 0 or (s.cash or 0) < feedCost)
            refs.stuFeedBtn:SetDisabledHint((#(st.assignedIds or {}) == 0)
                and "请先安排小弟进包厢坐班"
                or string.format("请全员宵夜需 ¥%d，随身现金不足", feedCost))

            refs.stuSpreadBtn:SetLabel(st.spreadAccounts and "防封池(已开)" or "防封池 ¥300")
            refs.stuSpreadBtn:SetVariant(st.spreadAccounts and "slate" or "cyan")
            refs.stuSpreadBtn:SetBtnDisabled(not st.spreadAccounts and (s.cash or 0) < 300)
            refs.stuSpreadBtn:SetDisabledHint(st.spreadAccounts
                and "已开启多号防封分散池"
                or "开启防封池需 ¥300，随身现金不足")
        end
    end
end

return CrewModal
