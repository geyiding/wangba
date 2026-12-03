-- ============================================================================
-- CrewModal: 极速网吧俯视图人员互动 + 20h高门槛谈分成收小弟 + 老板先打款发薪博弈
--   * zIndex = 60，合并原「邻桌」，在网吧俯视图中直接点选包厢/电竞/大厅在场人员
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
local activeTab_ = "map" -- "map" | "payout"
local subStage_ = nil    -- nil | "negotiate"
local selectedPersonId_ = "ajie"

local refs = {
    repLbl = nil,
    tabMap = nil,
    tabPayout = nil,
    payoutDot = nil,
    mapView = nil,
    payoutView = nil,
    negView = nil,
    mapNodes = {},
    selPortrait = nil,
    selName = nil,
    selTag = nil,
    selSpec = nil,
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

-- 网吧俯视图平面图渲染器（包厢区 / 电竞区 / 大厅区 分层机位底图）
local TopDownFloorBg = UI.Widget:Extend("TopDownFloorBg")
function TopDownFloorBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function TopDownFloorBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 20 or l.h <= 20 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h

    UITheme.DrawNineSlice(nvg, "cell", x, y, w, h, nil, 0.95)

    local bands = {
        { top = 4,   bh = 70, name = "包厢区", col = nvgRGBA(225, 110, 255, 42), line = nvgRGBA(225, 110, 255, 130), labelCol = nvgRGBA(235, 150, 255, 200) },
        { top = 78,  bh = 70, name = "电竞区", col = nvgRGBA(68, 195, 255, 36),  line = nvgRGBA(80, 210, 255, 130),  labelCol = nvgRGBA(110, 220, 255, 200) },
        { top = 152, bh = 70, name = "大厅区", col = nvgRGBA(255, 198, 76, 30),  line = nvgRGBA(255, 206, 86, 120),  labelCol = nvgRGBA(255, 212, 115, 200) },
    }
    for _, b in ipairs(bands) do
        local bx, by, bw, bh = x + 5, y + b.top, w - 10, b.bh
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, by, bw, bh, 6)
        nvgFillColor(nvg, b.col)
        nvgFill(nvg)
        nvgStrokeColor(nvg, b.line)
        nvgStrokeWidth(nvg, 0.9)
        nvgStroke(nvg)

        -- 机位排桌装饰网格线
        nvgBeginPath(nvg)
        for dx = 36, bw - 20, 56 do
            nvgRoundedRect(nvg, bx + dx, by + 6, 34, 8, 2)
        end
        nvgFillColor(nvg, nvgRGBA(18, 26, 48, 150))
        nvgFill(nvg)

        if UITheme.fontFace then
            nvgFontFaceId(nvg, UITheme.fontFace)
        end
        nvgFontSize(nvg, 10)
        nvgFillColor(nvg, b.labelCol)
        nvgText(nvg, bx + 6, by + 16, b.name, nil)
    end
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

local MAP_SLOTS = {
    dayong  = { leftPct = "24%", top = 6 },
    alin    = { leftPct = "58%", top = 6 },
    xiaoya  = { leftPct = "10%", top = 80 },
    akai    = { leftPct = "41%", top = 80 },
    yanjing = { leftPct = "72%", top = 80 },
    ajie    = { leftPct = "10%", top = 154 },
    dapeng  = { leftPct = "41%", top = 154 },
    laoli   = { leftPct = "72%", top = 154 },
}

function CrewModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    if type(callbacks) == "function" then
        callbacksRef = { onAction = callbacks }
    else
        callbacksRef = callbacks or {}
    end

    if cache and cache.GetResource then
        for _, p in ipairs(Crew.ROSTER) do
            pcall(function() cache:GetResource("Texture2D", "Textures/" .. p.portrait) end)
        end
    end

    local titleLbl = UI.Label {
        text = "极速网吧 · 在场人员", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.repLbl = UI.Label {
        text = "口碑 10", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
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
    refs.payoutDot = UITheme.RedDot { right = 3, top = 2 }
    refs.tabPayout = UITheme.Button {
        text = "发薪结账", variant = "slate", width = "100%", height = 30, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function() Audio.Play("wb_click"); subStage_ = nil; activeTab_ = "payout"; CrewModal.Refresh() end,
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
    -- 1. 网吧俯视图主舞台 + 选中人物资料与多路径互动栏
    -- -----------------------------------------------------------------------
    local mapChildren = { TopDownFloorBg {} }
    for _, p in ipairs(Crew.ROSTER) do
        local slot = MAP_SLOTS[p.id] or { leftPct = "10%", top = 149 }
        local ring = UITheme.NineSlice { preset = "cell" }
        local pic = CrewPortrait { src = "Textures/" .. p.portrait, width = 34, height = 34, flexShrink = 0 }
        local nm = UI.Label {
            text = p.name, fontSize = 9.5, fontWeight = "bold", color = UITheme.C.text,
            width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
        }
        local tg = UI.Label {
            text = p.permanent and "常客" or "过客", fontSize = 8.5, color = UITheme.C.cyan,
            width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
        }
        local node = UI.Panel {
            position = "absolute", left = slot.leftPct, top = slot.top,
            width = 58, height = 66, padding = 2, gap = 1,
            flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            onClick = function()
                Audio.Play("wb_click")
                selectedPersonId_ = p.id
                CrewModal.Refresh()
            end,
            children = { ring, pic, nm, tg },
        }
        refs.mapNodes[p.id] = { cfg = p, node = node, ring = ring, pic = pic, nm = nm, tg = tg }
        mapChildren[#mapChildren + 1] = node
    end
    local mapStage = UI.Panel {
        width = "100%", height = 226, flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = mapChildren,
    }

    refs.selPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 52, height = 52, flexShrink = 0 }
    refs.selName = UI.Label { text = "阿杰 · 大厅37号机", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.selTag = UI.Label { text = "常驻", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    refs.selSpec = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.green, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.selInfo = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.28 }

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
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, padding = 8, gap = 6,
        flexDirection = "column", justifyContent = "space-between",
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
                            refs.selInfo,
                        },
                    },
                },
            },
            UI.Row {
                width = "100%", height = 32, gap = 4, paddingHorizontal = 2,
                children = { refs.btnChat, refs.btnTreat, refs.btnSquad, refs.btnRecruit },
            },
        },
    }

    refs.mapView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = { mapStage, detailBox },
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
    -- 3. 发薪 / 克扣 / 欠薪博弈页
    -- -----------------------------------------------------------------------
    refs.payoutPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 56, height = 56, flexShrink = 0 }
    refs.payoutHead = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.payoutCountLbl = UI.Label { text = "", fontSize = 10, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    refs.payoutSpeech = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.28 }
    refs.payoutDetail = UI.Label { text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.green, width = "100%", whiteSpace = "normal", lineHeight = 1.35 }

    local winSpecs = {
        { id = "full",  text = "全额发薪", variant = "gold" },
        { id = "bonus", text = "多发¥10红包", variant = "green" },
        { id = "skim",  text = "黑心克扣一半", variant = "danger" },
        { id = "owe",   text = "先欠着画大饼", variant = "slate" },
    }
    local winBtnRow1, winBtnRow2 = {}, {}
    for wi, sp in ipairs(winSpecs) do
        local b = UITheme.Button {
            text = sp.text, variant = sp.variant, flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11.5, paddingHorizontal = 3,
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
        { id = "cover",  text = "自己兜底保口碑", variant = "gold" },
        { id = "deduct", text = "扣小弟分担", variant = "slate" },
        { id = "fire",   text = "直接辞退", variant = "danger" },
    }
    local failBtns = {}
    for fi, sp in ipairs(failSpecs) do
        local b = UITheme.Button {
            text = sp.text, variant = sp.variant, flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11, paddingHorizontal = 2,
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
        width = "100%", flexGrow = 1, flexBasis = 0, gap = 8, justifyContent = "space-between",
        children = {
            UI.Panel {
                width = "100%", padding = 9, gap = 8, flexDirection = "row", alignItems = "center",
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
                width = "100%", padding = 10, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "cell" }, refs.payoutDetail },
            },
            refs.payoutWinBox,
            refs.payoutFailBox,
        },
    }
    refs.payoutEmptyLbl = UI.Label {
        text = "当前暂无待发薪账单。招募小弟并转派订单完成后，老板全款打进你账户再回来结账。",
        fontSize = 11.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.4,
    }
    refs.payoutView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, justifyContent = "center",
        children = { refs.payoutCardBox, refs.payoutEmptyLbl },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 358, height = 532, padding = 10, gap = 8,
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

    local presentCnt = 0
    for _, p in ipairs(Crew.ROSTER) do
        if Crew.IsPresent(s, p.id) then presentCnt = presentCnt + 1 end
    end

    refs.repLbl:SetText("口碑 " .. tostring(math.floor(cr.rep or 10)))
    refs.tabMap:SetLabel(string.format("网吧俯视图(%d)", presentCnt))
    refs.tabPayout:SetLabel(#payouts > 0 and string.format("发薪(%d)", #payouts) or "发薪结账")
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
        refs.negGateLbl:SetText(string.format("入队条件：第%d天(%d) · 亲打%d单(%d) · 口碑%d(%d) · 好感%d",
            gate.minDay, s.day or 1, gate.minOrders, selfDone, gate.minRep, math.floor(cr.rep or 10), gate.trust))
        local vs = Crew.GetVisitorState(s, cand.id)
        refs.negTreatBtn:SetBtnDisabled(((vs and vs.treatedDay) == (s.day or 1)) or (s.cash or 0) < 12)
        for _, row in ipairs(refs.negContractCards) do
            local ok, reason = Crew.CanNegotiate(s, cand.id, row.ct.id)
            row.btn:SetLabel(ok and "签下此约" or (reason or "条件不足"))
            row.btn:SetBtnDisabled(not ok)
        end
    elseif activeTab_ == "map" then
        for _, p in ipairs(Crew.ROSTER) do
            local slot = refs.mapNodes[p.id]
            if slot then
                local present = Crew.IsPresent(s, p.id)
                slot.node:SetVisible(present)
                if present then
                    local hired = Crew.GetMember(s, p.id) ~= nil
                    local isSel = (selectedPersonId_ == p.id)
                    local vs = Crew.GetVisitorState(s, p.id)
                    slot.ring:SetPreset(isSel and "cell_sel" or "cell")
                    local bCol = hired and nvgRGBA(88, 232, 148, 220)
                        or (p.permanent and nvgRGBA(92, 206, 255, 200) or nvgRGBA(240, 128, 220, 210))
                    slot.pic:SetSource("Textures/" .. p.portrait, bCol)
                    slot.nm:SetFontColor(isSel and UITheme.C.gold or UITheme.C.text)
                    if hired then
                        slot.tg:SetText("已签约")
                        slot.tg:SetFontColor(UITheme.C.green)
                    elseif p.permanent then
                        slot.tg:SetText("情" .. math.floor(Crew.GetCandidateTrust(s, p)))
                        slot.tg:SetFontColor(UITheme.C.cyan)
                    else
                        slot.tg:SetText("剩" .. math.max(1, (vs and vs.stayLeft) or 1) .. "天")
                        slot.tg:SetFontColor(UITheme.C.neonPink)
                    end
                end
            end
        end

        local selP = Crew.GetRosterPerson(selectedPersonId_) or Crew.ROSTER[1]
        if not Crew.IsPresent(s, selP.id) then
            for _, p in ipairs(Crew.ROSTER) do
                if Crew.IsPresent(s, p.id) then
                    selP = p
                    selectedPersonId_ = p.id
                    break
                end
            end
        end
        local member = Crew.GetMember(s, selP.id)
        local vs = Crew.GetVisitorState(s, selP.id)
        local trust = math.floor(Crew.GetCandidateTrust(s, selP))

        refs.selPortrait:SetSource("Textures/" .. selP.portrait)
        refs.selName:SetText(selP.name .. " · " .. selP.seatLabel)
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
            refs.selSpec:SetText("专精：" .. selP.specialtyName .. (selP.permanent and "" or "（到期会离开，签约可常驻）"))
            refs.selInfo:SetText("「" .. selP.intro .. "」")
            refs.btnRecruit:SetLabel("收为小弟")
            refs.btnRecruit:SetVariant("gold")
            refs.btnRecruit:SetBtnDisabled(false)
        end
        refs.btnChat:SetBtnDisabled((vs and vs.chattedDay) == (s.day or 1))
        refs.btnTreat:SetBtnDisabled(((vs and vs.treatedDay) == (s.day or 1)) or (s.cash or 0) < 10)
        refs.btnSquad:SetBtnDisabled(trust < 30 or (s.p1.buddySlicesLeft or 0) > 0)
    elseif activeTab_ == "payout" then
        local po = payouts[1]
        setVis(refs.payoutCardBox, po ~= nil)
        setVis(refs.payoutEmptyLbl, po == nil)
        if po then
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
                refs.payoutDetail:SetText(string.format("翻车索赔：¥%d\n可选自己兜底保口碑，或扣小弟赔偿/辞退。", po.lossAmt or 20))
                refs.payoutDetail:SetFontColor(UITheme.C.red)
            end
        end
    end
end

return CrewModal
