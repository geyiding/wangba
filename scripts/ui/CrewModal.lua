-- ============================================================================
-- CrewModal: 网吧小队（招小弟谈分成 / 多渠道派单大厅 / 老板先打款后发薪克扣博弈）
--   * zIndex = 60，全阶段独立交互画页，严禁一弹窗总结
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Crew = require("phase1/Crew")
local Audio = require("core/AudioService")

local CrewModal = {}

local stateRef = nil
local onActionCb = nil
local overlay_ = nil
local isOpen_ = false
local activeTab_ = "team" -- "team" | "orders" | "payout"
local subStage_ = nil     -- nil | "negotiate" | "assign"
local negCandId_ = "ajie"
local assignOrderUid_ = nil

local refs = {
    repLbl = nil,
    tabTeam = nil,
    tabOrders = nil,
    tabPayout = nil,
    payoutDot = nil,
    teamView = nil,
    ordersView = nil,
    payoutView = nil,
    negView = nil,
    assignView = nil,
    memberCards = {},
    candCards = {},
    orderCards = {},
    negPortrait = nil,
    negName = nil,
    negTrust = nil,
    negLine = nil,
    negTreatBtn = nil,
    negContractCards = {},
    assignTitle = nil,
    assignPayLbl = nil,
    assignRows = {},
    payoutPortrait = nil,
    payoutHead = nil,
    payoutSpeech = nil,
    payoutDetail = nil,
    payoutCountLbl = nil,
    payoutWinBtns = {},
    payoutFailBtns = {},
    payoutEmptyLbl = nil,
    payoutCardBox = nil,
}

local CrewPortrait = UI.Widget:Extend("CrewPortraitBox")
function CrewPortrait:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/portraits/buddy_ajie.png"
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
end
function CrewPortrait:SetSource(src)
    self._src = UITheme.ResolvePath(src or "")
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
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(255, 206, 98, 180))
    nvgStroke(nvg)
end

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function notifyDirty()
    if onActionCb then onActionCb() end
end

function CrewModal.Build(getStateFn, onAction)
    stateRef = getStateFn
    onActionCb = onAction
    if cache and cache.GetResource then
        for _, c in ipairs(Crew.CANDIDATES) do
            pcall(function() cache:GetResource("Texture2D", "Textures/" .. c.portrait) end)
        end
    end

    refs.repLbl = UI.Label {
        text = "口碑 10", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local titleLbl = UI.Label {
        text = "网吧小队 · 派单生财", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 30, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); CrewModal.Close() end,
    }

    -- 3 tabs
    refs.tabTeam = UITheme.Button {
        text = "我的小队", variant = "gold", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function() Audio.Play("wb_click"); subStage_ = nil; activeTab_ = "team"; CrewModal.Refresh() end,
    }
    refs.tabOrders = UITheme.Button {
        text = "接单大厅", variant = "slate", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function() Audio.Play("wb_click"); subStage_ = nil; activeTab_ = "orders"; CrewModal.Refresh() end,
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
        width = "100%", height = 30, gap = 5, paddingHorizontal = 2, flexShrink = 0,
        children = { refs.tabTeam, refs.tabOrders, payoutWrap },
    }

    -- 1. Team & Candidates view
    local teamKids = {}
    teamKids[#teamKids + 1] = UI.Label {
        text = "在岗小弟（自动打单 · 完单老板先打全款给你）", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    for i = 1, 4 do
        local pic = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 46, height = 46, flexShrink = 0 }
        local nm = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local tag = UI.Label { text = "", fontSize = 10, color = UITheme.C.green, whiteSpace = "nowrap", flexShrink = 0 }
        local stL = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local ordL = UI.Label { text = "", fontSize = 10, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local btnAct = UITheme.Button {
            text = "派单", variant = "cyan", width = 62, height = 26, fontSize = 10.5, paddingHorizontal = 3, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local m = cr and cr.members[i]
                if not m then return end
                if (m.owedWage or 0) > 0 and m.strike then
                    Crew.PayOwedWage(s, m.id)
                    notifyDirty()
                    CrewModal.Refresh()
                elseif m.activeOrder then
                    Crew.CareMember(s, m.id)
                    notifyDirty()
                    CrewModal.Refresh()
                else
                    subStage_ = nil
                    activeTab_ = "orders"
                    CrewModal.Refresh()
                end
            end,
        }
        local card = UI.Panel {
            width = "100%", height = 62, paddingHorizontal = 8, paddingVertical = 5, gap = 7,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell_sel" },
                pic,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1,
                    children = {
                        UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { nm, tag } },
                        stL,
                        ordL,
                    },
                },
                btnAct,
            },
        }
        refs.memberCards[i] = { card = card, pic = pic, nm = nm, tag = tag, stL = stL, ordL = ordL, btnAct = btnAct }
        teamKids[#teamKids + 1] = card
    end

    refs.teamEmptyLbl = UI.Label {
        text = "暂无签约小弟。去「邻桌/QQ」刷高熟人好感，下方即可面对面谈分成招募！",
        fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.3,
    }
    teamKids[#teamKids + 1] = refs.teamEmptyLbl

    teamKids[#teamKids + 1] = UI.Label {
        text = "── 网吧可招募熟人 ──", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", paddingTop = 2,
    }

    for idx, c in ipairs(Crew.CANDIDATES) do
        local pic = CrewPortrait { src = "Textures/" .. c.portrait, width = 44, height = 44, flexShrink = 0 }
        local nm = UI.Label { text = c.name .. " · " .. c.seatLabel, fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local trL = UI.Label { text = "", fontSize = 10, color = UITheme.C.amber, whiteSpace = "nowrap", flexShrink = 0 }
        local spL = UI.Label { text = "专精：" .. c.specialtyName, fontSize = 10, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local btnNeg = UITheme.Button {
            text = "谈分成", variant = "gold", width = 62, height = 26, fontSize = 10.5, paddingHorizontal = 3, flexShrink = 0,
            onClick = function()
                Audio.Play("wb_click")
                negCandId_ = c.id
                subStage_ = "negotiate"
                CrewModal.Refresh()
            end,
        }
        local cCard = UI.Panel {
            width = "100%", height = 56, paddingHorizontal = 8, paddingVertical = 5, gap = 7,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                pic,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { nm, trL } },
                        spL,
                    },
                },
                btnNeg,
            },
        }
        refs.candCards[idx] = { cfg = c, card = cCard, trL = trL, btnNeg = btnNeg }
        teamKids[#teamKids + 1] = cCard
    end

    refs.teamView = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 5, children = teamKids } },
    }

    -- 2. Negotiation subview (talk -> treat RedBull -> choose contract)
    refs.negPortrait = CrewPortrait { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 62, height = 62, flexShrink = 0 }
    refs.negName = UI.Label { text = "阿杰", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.negTrust = UI.Label { text = "好感 35", fontSize = 11, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
    refs.negLine = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.28 }
    refs.negTreatBtn = UITheme.Button {
        text = "请喝红牛 ¥12 (+5好感 · 助签约)", variant = "cyan", width = "100%", height = 30, fontSize = 11, flexShrink = 0,
        onClick = function()
            local s = stateRef and stateRef()
            if s then Crew.TreatBeforeTalk(s, negCandId_) end
            notifyDirty()
            CrewModal.Refresh()
        end,
    }
    local contractKids = {}
    for ci, ct in ipairs(Crew.CONTRACTS) do
        local cTitle = UI.Label { text = ct.name, fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local cTag = UI.Label { text = ct.tag, fontSize = 10, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local cDesc = UI.Label { text = ct.desc, fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
        local cBtn = UITheme.Button {
            text = "签下此约", variant = "gold", width = 74, height = 28, fontSize = 10.5, paddingHorizontal = 3, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                if not s then return end
                local ok = Crew.Recruit(s, negCandId_, ct.id)
                if ok then
                    subStage_ = nil
                    activeTab_ = "team"
                    notifyDirty()
                    CrewModal.Refresh()
                end
            end,
        }
        local box = UI.Panel {
            width = "100%", paddingHorizontal = 8, paddingVertical = 6, gap = 6,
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
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3,
                        children = {
                            UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { refs.negName, refs.negTrust } },
                            refs.negLine,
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
                text = "‹ 返回小队", variant = "slate", width = "100%", height = 32, fontSize = 11.5, flexShrink = 0,
                onClick = function() Audio.Play("wb_click"); subStage_ = nil; CrewModal.Refresh() end,
            },
        },
    }

    -- 3. Order Pool view
    local ordActionRow = UI.Row {
        width = "100%", height = 30, gap = 5, paddingHorizontal = 2, flexShrink = 0,
        children = {
            UITheme.Button {
                text = "花¥10发帖揽单", variant = "gold", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 10.5, paddingHorizontal = 2,
                onClick = function()
                    local s = stateRef and stateRef()
                    if s then Crew.PostAdForOrders(s, nil, false) end
                    notifyDirty(); CrewModal.Refresh()
                end,
            },
            UITheme.Button {
                text = "耗5精刷单", variant = "cyan", flexGrow = 0.85, flexBasis = 0, height = 30, fontSize = 10.5, paddingHorizontal = 2,
                onClick = function()
                    local s = stateRef and stateRef()
                    if s then Crew.PostAdForOrders(s, nil, true) end
                    notifyDirty(); CrewModal.Refresh()
                end,
            },
            UITheme.Button {
                text = "熟人要肥单", variant = "magenta", flexGrow = 0.9, flexBasis = 0, height = 30, fontSize = 10.5, paddingHorizontal = 2,
                onClick = function()
                    local s = stateRef and stateRef()
                    if s then Crew.RequestNpcOrder(s) end
                    notifyDirty(); CrewModal.Refresh()
                end,
            },
        },
    }
    local orderCardNodes = {}
    for oi = 1, 6 do
        local oTitle = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local oSrc = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local oMeta = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local oBtn = UITheme.Button {
            text = "派给小弟", variant = "gold", width = 68, height = 28, fontSize = 10.5, paddingHorizontal = 3, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local ord = cr and cr.orderPool[oi]
                if not ord then return end
                Audio.Play("wb_click")
                assignOrderUid_ = ord.uid
                subStage_ = "assign"
                CrewModal.Refresh()
            end,
        }
        local oc = UI.Panel {
            width = "100%", height = 56, paddingHorizontal = 8, paddingVertical = 5, gap = 6,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { oTitle, oSrc } },
                        oMeta,
                    },
                },
                oBtn,
            },
        }
        refs.orderCards[oi] = { card = oc, oTitle = oTitle, oSrc = oSrc, oMeta = oMeta, oBtn = oBtn }
        orderCardNodes[oi] = oc
    end
    refs.ordersEmptyLbl = UI.Label {
        text = "派单池空了！点上方「花¥10发帖」或「熟人要肥单」立刻进新单。",
        fontSize = 11, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal",
    }
    orderCardNodes[#orderCardNodes + 1] = refs.ordersEmptyLbl
    refs.ordersView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            ordActionRow,
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                children = { UI.Column { width = "100%", gap = 5, children = orderCardNodes } },
            },
        },
    }

    -- 4. Assign order subview (choose which member + see exact cut!)
    refs.assignTitle = UI.Label { text = "", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.assignPayLbl = UI.Label { text = "", fontSize = 11, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    local assignListNodes = {}
    for ai = 1, 4 do
        local aName = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local aCut = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.green, whiteSpace = "nowrap", flexShrink = 0 }
        local aSub = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local aBtn = UITheme.Button {
            text = "派他接", variant = "gold", width = 62, height = 28, fontSize = 10.5, paddingHorizontal = 3, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local m = cr and cr.members[ai]
                if m and assignOrderUid_ and Crew.AssignOrder(s, m.id, assignOrderUid_) then
                    subStage_ = nil
                    activeTab_ = "team"
                    notifyDirty()
                    CrewModal.Refresh()
                end
            end,
        }
        local ac = UI.Panel {
            width = "100%", height = 56, paddingHorizontal = 8, paddingVertical = 5, gap = 6,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { aName, aCut } },
                        aSub,
                    },
                },
                aBtn,
            },
        }
        refs.assignRows[ai] = { card = ac, aName = aName, aCut = aCut, aSub = aSub, aBtn = aBtn }
        assignListNodes[ai] = ac
    end
    refs.assignView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            UI.Panel {
                width = "100%", padding = 8, gap = 2, flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "cell_sel" }, refs.assignTitle, refs.assignPayLbl },
            },
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                children = { UI.Column { width = "100%", gap = 5, children = assignListNodes } },
            },
            UITheme.Button {
                text = "‹ 返回订单池", variant = "slate", width = "100%", height = 32, fontSize = 11.5, flexShrink = 0,
                onClick = function() Audio.Play("wb_click"); subStage_ = nil; CrewModal.Refresh() end,
            },
        },
    }

    -- 5. Payout / Skim / Owe subview (boss paid you -> deal with member!)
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
                    notifyDirty()
                    CrewModal.Refresh()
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
                    notifyDirty()
                    CrewModal.Refresh()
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
        text = "当前暂无待结账单。招募小弟并派单后，老板打款进你账户即可来此发薪！",
        fontSize = 11.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.4,
    }
    refs.payoutView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, justifyContent = "center",
        children = { refs.payoutCardBox, refs.payoutEmptyLbl },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 358, height = 508, padding = 10, gap = 8,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 30, paddingHorizontal = 2, alignItems = "center", gap = 6, children = { titleLbl, refs.repLbl, closeBtn } },
            tabBar,
            refs.teamView,
            refs.ordersView,
            refs.payoutView,
            refs.negView,
            refs.assignView,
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
    Crew.RefreshOrders(s)
    subStage_ = stage
    if tab then
        activeTab_ = tab
    elseif cr and #(cr.pendingPayouts or {}) > 0 then
        activeTab_ = "payout"
    else
        activeTab_ = "team"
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
    local payouts = cr.pendingPayouts or {}
    local orders = cr.orderPool or {}

    refs.repLbl:SetText("口碑 " .. tostring(math.floor(cr.rep or 10)))
    refs.tabTeam:SetLabel(string.format("我的小队(%d)", #(cr.members or {})))
    refs.tabOrders:SetLabel(string.format("接单大厅(%d)", #orders))
    refs.tabPayout:SetLabel(#payouts > 0 and string.format("发薪(%d)", #payouts) or "发薪结账")
    refs.payoutDot:SetVisible(#payouts > 0)

    local inNeg = (subStage_ == "negotiate")
    local inAssign = (subStage_ == "assign")
    refs.tabTeam:SetVariant((not inNeg and not inAssign and activeTab_ == "team") and "gold" or "slate")
    refs.tabOrders:SetVariant((not inNeg and not inAssign and activeTab_ == "orders") and "gold" or "slate")
    refs.tabPayout:SetVariant((not inNeg and not inAssign and activeTab_ == "payout") and "gold" or "slate")

    setVis(refs.negView, inNeg)
    setVis(refs.assignView, inAssign)
    setVis(refs.teamView, (not inNeg) and (not inAssign) and activeTab_ == "team")
    setVis(refs.ordersView, (not inNeg) and (not inAssign) and activeTab_ == "orders")
    setVis(refs.payoutView, (not inNeg) and (not inAssign) and activeTab_ == "payout")

    if inNeg then
        local cand = Crew.CANDIDATES[1]
        for _, c in ipairs(Crew.CANDIDATES) do
            if c.id == negCandId_ then cand = c; break end
        end
        local trust = Crew.GetCandidateTrust(s, cand)
        local tb = (cr.treatBonus and cr.treatBonus[cand.id]) or 0
        refs.negPortrait:SetSource("Textures/" .. cand.portrait)
        refs.negName:SetText(cand.name .. " · " .. cand.specialtyName)
        refs.negTrust:SetText(string.format("好感 %d%s", math.floor(trust), tb > 0 and ("+" .. tb) or ""))
        refs.negLine:SetText("「" .. cand.intro .. "」")
        refs.negTreatBtn:SetBtnDisabled(tb >= 12 or (s.cash or 0) < 12)
        for _, row in ipairs(refs.negContractCards) do
            local ok, reason = Crew.CanNegotiate(s, cand.id, row.ct.id)
            row.btn:SetLabel(ok and "签下此约" or (reason or "条件不足"))
            row.btn:SetBtnDisabled(not ok)
        end
    elseif inAssign then
        local ord = nil
        for _, o in ipairs(orders) do
            if o.uid == assignOrderUid_ then ord = o; break end
        end
        if ord then
            refs.assignTitle:SetText(string.format("派单：%s（%d分）", ord.title, ord.duration))
            refs.assignPayLbl:SetText(string.format("老板全款 ¥%d · 选择接单小弟与抽成：", ord.bossPay))
        else
            refs.assignTitle:SetText("订单已失效")
            refs.assignPayLbl:SetText("")
        end
        for ai = 1, 4 do
            local row = refs.assignRows[ai]
            local m = cr.members[ai]
            if m and ord then
                setVis(row.card, true)
                local wage = Crew.CalcContractWage(m.contractId, ord.bossPay)
                local net = ord.bossPay - wage
                local specMatch = (m.specialty == "all" or m.specialty == ord.gameKey)
                row.aName:SetText(string.format("%s（%s）", m.name, m.contractName))
                row.aCut:SetText(string.format("你留 ¥%d", net))
                row.aSub:SetText(string.format("小弟拿¥%d · %s · 忠诚%d", wage, specMatch and "专精+8%" or "跨界-4%", math.floor(m.loyalty or 65)))
                local busy = (m.activeOrder ~= nil) or (m.strike == true)
                row.aBtn:SetLabel(m.strike and "罢工中" or (m.activeOrder and "打单中" or "派他接"))
                row.aBtn:SetBtnDisabled(busy)
            else
                setVis(row.card, false)
            end
        end
    elseif activeTab_ == "team" then
        local members = cr.members or {}
        setVis(refs.teamEmptyLbl, #members == 0)
        for i = 1, 4 do
            local mc = refs.memberCards[i]
            local m = members[i]
            if m then
                setVis(mc.card, true)
                mc.pic:SetSource("Textures/" .. m.portrait)
                mc.nm:SetText(m.name .. " · " .. m.contractName)
                mc.tag:SetText(m.strike and "罢工!" or string.format("忠%d 士%d", math.floor(m.loyalty or 60), math.floor(m.morale or 70)))
                mc.tag:SetFontColor(m.strike and UITheme.C.red or UITheme.C.green)
                mc.stL:SetText(string.format("%s · 已完%d单%s", m.specialtyName, m.doneCount or 0, (m.owedWage or 0) > 0 and (" · 欠¥" .. m.owedWage) or ""))
                if m.activeOrder then
                    local el = math.floor(m.activeOrder.elapsed or 0)
                    local tot = math.floor(m.activeOrder.duration or 60)
                    mc.ordL:SetText(string.format("打单中：%s %d/%d分", m.activeOrder.title, el, tot))
                    mc.btnAct:SetLabel("送面¥8")
                    mc.btnAct:SetVariant("green")
                    mc.btnAct:SetBtnDisabled((s.cash or 0) < 8)
                elseif m.strike then
                    mc.ordL:SetText("欠薪停工中，补清工资立即复工")
                    mc.btnAct:SetLabel("补¥" .. (m.owedWage or 0))
                    mc.btnAct:SetVariant("danger")
                    mc.btnAct:SetBtnDisabled((s.cash or 0) < (m.owedWage or 0))
                else
                    mc.ordL:SetText("空闲待命，去「接单大厅」指派任务")
                    mc.btnAct:SetLabel("去派单")
                    mc.btnAct:SetVariant("cyan")
                    mc.btnAct:SetBtnDisabled(false)
                end
            else
                setVis(mc.card, false)
            end
        end
        for _, cc in ipairs(refs.candCards) do
            local joined = Crew.GetMember(s, cc.cfg.id) ~= nil
            setVis(cc.card, not joined)
            if not joined then
                local tr = Crew.GetCandidateTrust(s, cc.cfg)
                cc.trL:SetText(string.format("情%d/%d", math.floor(tr), cc.cfg.reqTrust or 35))
                cc.trL:SetFontColor(tr >= (cc.cfg.reqTrust or 35) and UITheme.C.green or UITheme.C.amber)
            end
        end
    elseif activeTab_ == "orders" then
        setVis(refs.ordersEmptyLbl, #orders == 0)
        for oi = 1, 6 do
            local oc = refs.orderCards[oi]
            local ord = orders[oi]
            if ord then
                setVis(oc.card, true)
                oc.oTitle:SetText(ord.title)
                oc.oSrc:SetText(ord.sourceTag or "急单")
                oc.oMeta:SetText(string.format("%s · 全款¥%d · %d分钟", ord.gameShort, ord.bossPay, ord.duration))
                oc.oBtn:SetBtnDisabled(#(cr.members or {}) == 0)
            else
                setVis(oc.card, false)
            end
        end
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
