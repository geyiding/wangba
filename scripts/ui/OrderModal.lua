-- ============================================================================
-- OrderModal: 统一订单中心（接单大厅 -> 我的订单 -> 亲自去打 / 派给小弟）
--   * zIndex = 61，前期自己亲手接单为主，后期扩编小弟后可勾选转派分担
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Crew = require("phase1/Crew")
local Audio = require("core/AudioService")

local OrderModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local activeTab_ = "my" -- "my" | "pool"
local assignOrderUid_ = nil

local refs = {
    repLbl = nil,
    tabMy = nil,
    tabPool = nil,
    myDot = nil,
    myView = nil,
    poolView = nil,
    assignView = nil,
    myCards = {},
    myEmptyLbl = nil,
    poolCards = {},
    poolEmptyLbl = nil,
    assignTitle = nil,
    assignPayLbl = nil,
    assignRows = {},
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

function OrderModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    callbacksRef = callbacks or {}

    local titleLbl = UI.Label {
        text = "订单中心 · 接单交付", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.repLbl = UI.Label {
        text = "口碑 10", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 30, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); OrderModal.Close() end,
    }

    refs.myDot = UITheme.RedDot { right = 3, top = 2 }
    refs.tabMy = UITheme.Button {
        text = "我的订单(0)", variant = "gold", width = "100%", height = 30, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function() Audio.Play("wb_click"); assignOrderUid_ = nil; activeTab_ = "my"; OrderModal.Refresh() end,
    }
    local myWrap = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 30, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = { refs.tabMy, refs.myDot },
    }
    refs.tabPool = UITheme.Button {
        text = "接单大厅(0)", variant = "slate", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function() Audio.Play("wb_click"); assignOrderUid_ = nil; activeTab_ = "pool"; OrderModal.Refresh() end,
    }
    local tabBar = UI.Row {
        width = "100%", height = 30, gap = 6, paddingHorizontal = 2, flexShrink = 0,
        children = { myWrap, refs.tabPool },
    }

    -- -----------------------------------------------------------------------
    -- 1. 我的订单（可「亲自去打」或「派给小弟」）
    -- -----------------------------------------------------------------------
    local myNodes = {}
    for mi = 1, 5 do
        local mTitle = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local mState = UI.Label { text = "", fontSize = 10, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local mMeta = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local bSelf = UITheme.Button {
            text = "亲自去打", variant = "gold", width = 68, height = 27, fontSize = 10.5, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local ord = cr and cr.acceptedOrders and cr.acceptedOrders[mi]
                if not ord then return end
                local ok = Crew.StartSelfOrder(s, ord.uid)
                notifyDirty()
                if ok and callbacksRef.onOpenPcLive then
                    OrderModal.Close()
                    callbacksRef.onOpenPcLive()
                else
                    OrderModal.Refresh()
                end
            end,
        }
        local bCrew = UITheme.Button {
            text = "派给小弟", variant = "cyan", width = 68, height = 27, fontSize = 10.5, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local ord = cr and cr.acceptedOrders and cr.acceptedOrders[mi]
                if not ord then return end
                if #(cr.members or {}) == 0 then
                    return
                end
                Audio.Play("wb_click")
                assignOrderUid_ = ord.uid
                OrderModal.Refresh()
            end,
        }
        local card = UI.Panel {
            width = "100%", height = 74, paddingHorizontal = 8, paddingVertical = 6, gap = 4,
            flexDirection = "column", justifyContent = "space-between", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell_sel" },
                UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { mTitle, mState } },
                UI.Row { width = "100%", paddingHorizontal = 2, gap = 5, alignItems = "center", children = {
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, children = { mMeta } },
                    bSelf, bCrew,
                } },
            },
        }
        refs.myCards[mi] = { card = card, mTitle = mTitle, mState = mState, mMeta = mMeta, bSelf = bSelf, bCrew = bCrew }
        myNodes[mi] = card
    end
    refs.myEmptyLbl = UI.Label {
        text = "手头暂无已接订单。去「接单大厅」抢 1 张单，自己上机打或转派小弟赚外快！",
        fontSize = 11.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.4,
    }
    myNodes[#myNodes + 1] = refs.myEmptyLbl
    refs.myView = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 6, children = myNodes } },
    }

    -- -----------------------------------------------------------------------
    -- 2. 接单大厅（去重订单池 + 发帖/刷单/找熟人）
    -- -----------------------------------------------------------------------
    local ordActionRow = UI.Row {
        width = "100%", height = 30, gap = 5, paddingHorizontal = 2, flexShrink = 0,
        children = {
            UITheme.Button {
                text = "¥10发帖揽单", variant = "gold", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 10.5, paddingHorizontal = 2,
                onClick = function()
                    local s = stateRef and stateRef()
                    if s then Crew.PostAdForOrders(s, nil, false) end
                    notifyDirty(); OrderModal.Refresh()
                end,
            },
            UITheme.Button {
                text = "耗5精刷单", variant = "cyan", flexGrow = 0.85, flexBasis = 0, height = 30, fontSize = 10.5, paddingHorizontal = 2,
                onClick = function()
                    local s = stateRef and stateRef()
                    if s then Crew.PostAdForOrders(s, nil, true) end
                    notifyDirty(); OrderModal.Refresh()
                end,
            },
            UITheme.Button {
                text = "熟人要肥单", variant = "magenta", flexGrow = 0.95, flexBasis = 0, height = 30, fontSize = 10.5, paddingHorizontal = 2,
                onClick = function()
                    local s = stateRef and stateRef()
                    if s then Crew.RequestNpcOrder(s) end
                    notifyDirty(); OrderModal.Refresh()
                end,
            },
        },
    }
    local poolNodes = {}
    for pi = 1, 6 do
        local oTitle = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local oSrc = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local oMeta = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local oBtn = UITheme.Button {
            text = "接下此单", variant = "gold", width = 68, height = 28, fontSize = 10.5, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local ord = cr and cr.orderPool[pi]
                if ord and Crew.AcceptOrder(s, ord.uid) then
                    activeTab_ = "my"
                    notifyDirty()
                    OrderModal.Refresh()
                end
            end,
        }
        local oc = UI.Panel {
            width = "100%", height = 58, paddingHorizontal = 8, paddingVertical = 5, gap = 6,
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
        refs.poolCards[pi] = { card = oc, oTitle = oTitle, oSrc = oSrc, oMeta = oMeta, oBtn = oBtn }
        poolNodes[pi] = oc
    end
    refs.poolEmptyLbl = UI.Label {
        text = "当前大厅订单已接光，可花¥10发帖或耗精力刷新。",
        fontSize = 11, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    poolNodes[#poolNodes + 1] = refs.poolEmptyLbl
    refs.poolView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            ordActionRow,
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                children = { UI.Column { width = "100%", gap = 5, children = poolNodes } },
            },
        },
    }

    -- -----------------------------------------------------------------------
    -- 3. 指派小弟子页
    -- -----------------------------------------------------------------------
    refs.assignTitle = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.assignPayLbl = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    local assignNodes = {}
    for ai = 1, 4 do
        local aName = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local aCut = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap", flexShrink = 0 }
        local aSub = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local aBtn = UITheme.Button {
            text = "派他打", variant = "gold", width = 62, height = 28, fontSize = 10.5, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local m = cr and cr.members[ai]
                if m and assignOrderUid_ and Crew.AssignAcceptedOrder(s, m.id, assignOrderUid_) then
                    assignOrderUid_ = nil
                    activeTab_ = "my"
                    notifyDirty()
                    OrderModal.Refresh()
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
        assignNodes[ai] = ac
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
                children = { UI.Column { width = "100%", gap = 5, children = assignNodes } },
            },
            UITheme.Button {
                text = "‹ 返回我的订单", variant = "slate", width = "100%", height = 32, fontSize = 11.5, flexShrink = 0,
                onClick = function() Audio.Play("wb_click"); assignOrderUid_ = nil; OrderModal.Refresh() end,
            },
        },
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
            refs.myView,
            refs.poolView,
            refs.assignView,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 61, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function() Audio.Play("wb_click"); OrderModal.Close() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function OrderModal.Open(tab)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    local cr = Crew.Ensure(s)
    Crew.RefreshOrders(s)
    assignOrderUid_ = nil
    if tab == "my" or tab == "pool" then
        activeTab_ = tab
    elseif cr and #(cr.acceptedOrders or {}) > 0 then
        activeTab_ = "my"
    else
        activeTab_ = "pool"
    end
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    OrderModal.Refresh()
end

function OrderModal.Close()
    isOpen_ = false
    assignOrderUid_ = nil
    if overlay_ then overlay_:SetVisible(false) end
end

function OrderModal.IsOpen()
    return isOpen_
end

function OrderModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    local cr = Crew.Ensure(s)
    local accepted = cr.acceptedOrders or {}
    local pool = cr.orderPool or {}
    local members = cr.members or {}

    refs.repLbl:SetText("口碑 " .. tostring(math.floor(cr.rep or 10)))
    refs.tabMy:SetLabel(string.format("我的订单(%d)", #accepted))
    refs.tabPool:SetLabel(string.format("接单大厅(%d)", #pool))
    refs.myDot:SetVisible(#accepted > 0)

    local inAssign = (assignOrderUid_ ~= nil)
    refs.tabMy:SetVariant((not inAssign and activeTab_ == "my") and "gold" or "slate")
    refs.tabPool:SetVariant((not inAssign and activeTab_ == "pool") and "gold" or "slate")

    setVis(refs.assignView, inAssign)
    setVis(refs.myView, (not inAssign) and activeTab_ == "my")
    setVis(refs.poolView, (not inAssign) and activeTab_ == "pool")

    if inAssign then
        local ord = nil
        for _, o in ipairs(accepted) do
            if o.uid == assignOrderUid_ then ord = o; break end
        end
        if ord then
            refs.assignTitle:SetText(string.format("转派：%s（%d分）", ord.title, ord.duration))
            refs.assignPayLbl:SetText(string.format("老板全款 ¥%d · 选空闲小弟接单：", ord.bossPay))
        else
            refs.assignTitle:SetText("订单已结束")
            refs.assignPayLbl:SetText("")
        end
        for ai = 1, 4 do
            local row = refs.assignRows[ai]
            local m = members[ai]
            if m and ord then
                setVis(row.card, true)
                local wage = Crew.CalcContractWage(m.contractId, ord.bossPay)
                local net = ord.bossPay - wage
                local specMatch = (m.specialty == "all" or m.specialty == ord.gameKey)
                row.aName:SetText(string.format("%s（%s）", m.name, m.contractName))
                row.aCut:SetText("你留¥" .. net)
                row.aSub:SetText(string.format("小弟拿¥%d · %s · 忠诚%d", wage, specMatch and "专精+8%" or "跨界-4%", math.floor(m.loyalty or 65)))
                local busy = (m.activeOrder ~= nil) or (m.strike == true)
                row.aBtn:SetLabel(m.strike and "罢工中" or (m.activeOrder and "打单中" or "派他打"))
                row.aBtn:SetBtnDisabled(busy)
            else
                setVis(row.card, false)
            end
        end
    elseif activeTab_ == "my" then
        setVis(refs.myEmptyLbl, #accepted == 0)
        local absMin = (s.day or 1) * 1440 + (s.minute or 0)
        for mi = 1, 5 do
            local mc = refs.myCards[mi]
            local ord = accepted[mi]
            if ord then
                setVis(mc.card, true)
                mc.mTitle:SetText(ord.title)
                if ord.status == "running" then
                    local el = math.floor(ord.elapsed or 0)
                    local tot = math.floor(ord.duration or 60)
                    local who = (ord.runner == "self") and "亲打中" or "小弟代打中"
                    mc.mState:SetText(string.format("%s %d/%d分", who, el, tot))
                    mc.mState:SetFontColor(UITheme.C.green)
                    mc.mMeta:SetText(string.format("%s · 全款¥%d", ord.gameShort, ord.bossPay))
                    mc.bSelf:SetLabel(ord.runner == "self" and "继续打" or "已运行")
                    mc.bSelf:SetBtnDisabled(ord.runner ~= "self")
                    mc.bCrew:SetLabel("进行中")
                    mc.bCrew:SetBtnDisabled(true)
                else
                    local remH = math.max(1, math.floor(((ord.deadlineMin or absMin) - absMin) / 60 + 0.5))
                    mc.mState:SetText("待开打 · 剩" .. remH .. "h")
                    mc.mState:SetFontColor(UITheme.C.amber)
                    mc.mMeta:SetText(string.format("%s · 全款¥%d · %d分", ord.gameShort, ord.bossPay, ord.duration))
                    mc.bSelf:SetLabel("亲自去打")
                    mc.bSelf:SetBtnDisabled(false)
                    mc.bCrew:SetLabel(#members > 0 and "派给小弟" or "无小弟")
                    mc.bCrew:SetBtnDisabled(#members == 0)
                end
            else
                setVis(mc.card, false)
            end
        end
    else
        setVis(refs.poolEmptyLbl, #pool == 0)
        for pi = 1, 6 do
            local pc = refs.poolCards[pi]
            local ord = pool[pi]
            if ord then
                setVis(pc.card, true)
                pc.oTitle:SetText(ord.title)
                pc.oSrc:SetText(ord.sourceTag or "急单")
                pc.oMeta:SetText(string.format("%s · 全款¥%d · %d分钟", ord.gameShort, ord.bossPay, ord.duration))
                pc.oBtn:SetBtnDisabled(#accepted >= 5)
            else
                setVis(pc.card, false)
            end
        end
    end
end

return OrderModal
