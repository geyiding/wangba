-- ============================================================================
-- OrderModal: 统一订单交付中心（企鹅QQ不定时限时派单 -> 我的订单 -> 亲自去打 / 派给小弟）
--   * zIndex = 61，已取消虚构的「接单大厅 / 一键刷单」，全部高价单唯一源自企鹅QQ派单
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local Crew = require("phase1/Crew")
local Skills = require("phase1/Skills")
local Work = require("phase1/Work")
local PrivateBoss = require("phase1/PrivateBoss")
local Audio = require("core/AudioService")

local OrderModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local assignOrderUid_ = nil
local qqTargetNpcId_ = "feijie"

local refs = {
    fameLbl = nil,
    mainView = nil,
    assignView = nil,
    qqHeadLbl = nil,
    qqLinkLbl = nil,
    qqOfferLbl = nil,
    qqGoBtn = nil,
    mySecLbl = nil,
    myCards = {},
    myEmptyCard = nil,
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

local function calcOrderWinPct(s, ord)
    if Work and Work.CalcOrderWinRate then
        return math.floor(Work.CalcOrderWinRate(s, ord, false) * 100 + 0.5)
    end
    return math.floor(((ord and ord.baseWinRate) or 0.80) * 100 + 0.5)
end

function OrderModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    callbacksRef = callbacks or {}

    local titleLbl = UI.Label {
        text = "订单中心 · QQ派单交付", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.fameLbl = UI.Label {
        text = "名气 8", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 30, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); OrderModal.Close() end,
    }

    -- -----------------------------------------------------------------------
    -- 1. 企鹅QQ实时派单状态卡（唯一订单来源：名气 & 客源技能缩短断单）
    -- -----------------------------------------------------------------------
    refs.qqHeadLbl = UI.Label {
        text = "QQ断单中 · 暂无新单", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.qqLinkLbl = UI.Label {
        text = "名气8 · 客源Lv.0", fontSize = 10, color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    refs.qqOfferLbl = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "normal", lineHeight = 1.25,
    }
    refs.qqGoBtn = UITheme.Button {
        text = "打开QQ", variant = "cyan", width = 76, height = 28, fontSize = 10.5, paddingHorizontal = 2, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            if callbacksRef.onOpenQQ then
                callbacksRef.onOpenQQ(qqTargetNpcId_)
            end
        end,
    }
    local qqStatusCard = UI.Panel {
        width = "100%", height = 66, paddingHorizontal = 9, paddingVertical = 6, gap = 3,
        flexDirection = "column", justifyContent = "space-between", flexShrink = 0, overflow = "hidden",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UI.Row { width = "100%", height = 18, paddingHorizontal = 2, gap = 6, alignItems = "center", children = { refs.qqHeadLbl, refs.qqLinkLbl } },
            UI.Row { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, paddingHorizontal = 2, gap = 6, alignItems = "center", children = { refs.qqOfferLbl, refs.qqGoBtn } },
        },
    }

    refs.mySecLbl = UI.Label {
        text = "我的已接订单 (0/3)", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local secRow = UI.Row {
        width = "100%", height = 18, paddingHorizontal = 2, alignItems = "center", gap = 6, flexShrink = 0,
        children = {
            refs.mySecLbl,
            UI.Label { text = "押金成退败赔 · 亲打/派小弟", fontSize = 9.5, color = UITheme.C.textDim, whiteSpace = "nowrap", flexShrink = 0 },
        },
    }

    -- -----------------------------------------------------------------------
    -- 2. 已接订单列表（最多同时背 3 单，无大厅免费刷单）
    -- -----------------------------------------------------------------------
    local myNodes = {}
    for mi = 1, 3 do
        local mTitle = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local mState = UI.Label { text = "", fontSize = 10, color = UITheme.C.cyan, whiteSpace = "nowrap", flexShrink = 0 }
        local mSpec = UI.Label { text = "", fontSize = 10, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local mMeta = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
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
                    State.Toast("尚未签约小弟，前期先自己上机打单攒名气！")
                    return
                end
                Audio.Play("wb_click")
                assignOrderUid_ = ord.uid
                OrderModal.Refresh()
            end,
        }
        local card = UI.Panel {
            width = "100%", height = 84, paddingHorizontal = 8, paddingVertical = 6, gap = 3,
            flexDirection = "column", justifyContent = "space-between", flexShrink = 0, overflow = "hidden",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Row { width = "100%", height = 18, paddingHorizontal = 2, gap = 4, alignItems = "center", children = { mTitle, mState } },
                mSpec,
                UI.Row { width = "100%", height = 28, paddingHorizontal = 2, gap = 5, alignItems = "center", children = { mMeta, bSelf, bCrew } },
            },
        }
        refs.myCards[mi] = { card = card, mTitle = mTitle, mState = mState, mSpec = mSpec, mMeta = mMeta, bSelf = bSelf, bCrew = bCrew }
        myNodes[mi] = card
    end

    refs.myEmptyCard = UI.Panel {
        width = "100%", padding = 14, gap = 6, flexDirection = "column", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UI.Label { text = "手头暂无已接 QQ 订单", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap" },
            UI.Label {
                text = "高价代练/护航单仅通过【企鹅QQ】不定时派发（需交押金、成退败赔，且会断单）。\n断单期先开普通游戏涨熟练与名气，或在【闲鱼贴吧】淘外设赚外快！",
                fontSize = 10.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.4,
            },
        },
    }
    myNodes[#myNodes + 1] = refs.myEmptyCard

    local myScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 6, children = myNodes } },
    }

    refs.mainView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 7,
        children = { qqStatusCard, secRow, myScroll },
    }

    -- -----------------------------------------------------------------------
    -- 3. 指派小弟子页
    -- -----------------------------------------------------------------------
    refs.assignTitle = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.assignPayLbl = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    local assignNodes = {}
    for ai = 1, 6 do
        local aName = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local aCut = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap", flexShrink = 0 }
        local aSub = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local aBtn = UITheme.Button {
            text = "派他打", variant = "gold", width = 62, height = 28, fontSize = 10.5, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local m = cr and cr.members[ai]
                if m and assignOrderUid_ and Crew.AssignAcceptedOrder(s, m.id, assignOrderUid_) then
                    assignOrderUid_ = nil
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
                text = "‹ 返回订单列表", variant = "slate", width = "100%", height = 32, fontSize = 11.5, flexShrink = 0,
                onClick = function() Audio.Play("wb_click"); assignOrderUid_ = nil; OrderModal.Refresh() end,
            },
        },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 358, height = 432, padding = 10, gap = 8,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 30, paddingHorizontal = 2, alignItems = "center", gap = 6, children = { titleLbl, refs.fameLbl, closeBtn } },
            refs.mainView,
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

function OrderModal.Open()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    Crew.Ensure(s)
    Crew.MarkOrdersRead(s)
    notifyDirty()
    assignOrderUid_ = nil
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
    local members = cr.members or {}
    local fame = State.GetFame(s)

    refs.fameLbl:SetText("名气 " .. tostring(fame))

    local inAssign = (assignOrderUid_ ~= nil)
    setVis(refs.assignView, inAssign)
    setVis(refs.mainView, not inAssign)

    if inAssign then
        local ord = nil
        for _, o in ipairs(accepted) do
            if o.uid == assignOrderUid_ then ord = o; break end
        end
        if ord then
            refs.assignTitle:SetText(string.format("转派：%s（%d分）", ord.title, ord.duration))
            refs.assignPayLbl:SetText(string.format("老板全款 ¥%d · 押¥%d成退 · 选空闲小弟：", ord.bossPay, ord.deposit or 0))
        else
            refs.assignTitle:SetText("订单已结束")
            refs.assignPayLbl:SetText("")
        end
        for ai = 1, 6 do
            local row = refs.assignRows[ai]
            local m = members[ai]
            if m and ord then
                setVis(row.card, true)
                local wage = Crew.CalcContractWage(m.contractId, ord.bossPay)
                local net = ord.bossPay - wage
                local specMatch = (m.specialty == "all" or m.specialty == ord.gameKey)
                local st = Crew.GetPersonStats(m)
                row.aName:SetText(string.format("%s（%s）", m.name, m.contractName))
                row.aCut:SetText("你留¥" .. net)
                row.aSub:SetText(string.format("拿¥%d %s · 专%d 技%d 素%d 体%d", wage, specMatch and "专精+" or "跨界", st.specScore, st.tech, st.quality, st.stamina))
                local busy = (m.activeOrder ~= nil) or (m.strike == true)
                row.aBtn:SetLabel(m.strike and "罢工中" or (m.activeOrder and "打单中" or "派他打"))
                row.aBtn:SetBtnDisabled(busy)
            else
                setVis(row.card, false)
            end
        end
    else
        local absMin = (s.day or 1) * 1440 + (s.minute or 0)
        local bd = s.p1 and s.p1.boostDispatch or {}
        local offers = bd.offers or {}
        if #offers == 0 and bd.active then offers = { bd.active } end
        local netLv = Skills.GetLevel(s, "boss_network")
        local cdSavePct = math.floor((1.0 - math.max(0.38, math.max(0.48, 1.0 - (fame / 100) * 0.42) * Skills.OrderCdMul(s))) * 100 + 0.5)
        refs.qqLinkLbl:SetText(string.format("客源Lv.%d · 等单-%d%%", netLv, cdSavePct))

        local firstOffer = offers[1]
        local pbReqs = PrivateBoss.GetPendingRequests(s)
        local pbAdded = PrivateBoss.GetAddedBosses(s)
        local pbActive = nil
        for _, b in ipairs(pbAdded) do
            if b.inquiry and (b.inquiry.stage == "ask_take" or b.inquiry.stage == "ask_price" or b.inquiry.stage == "haggle") then
                pbActive = b; break
            end
        end

        if firstOffer then
            qqTargetNpcId_ = "order_group"
            local rem = math.max(1, (firstOffer.expiresAt or absMin) - absMin)
            local competeTag = firstOffer.competeTier == "lightning" and "⚡手慢无" or (firstOffer.competeTier == "cold" and "冷门捡漏" or "🔥拼手速")
            refs.qqHeadLbl:SetText(string.format("QQ派单群(%d) · %s · %s", #offers, firstOffer.gameShort or "农药", competeTag))
            refs.qqHeadLbl:SetFontColor(UITheme.C.gold)
            refs.qqOfferLbl:SetText(string.format("【%s】押¥%d 赚¥%d · 剩%d分",
                firstOffer.title or "急单", firstOffer.deposit or 0, firstOffer.reward or 0, rem))
            refs.qqOfferLbl:SetFontColor(UITheme.C.text)
            refs.qqGoBtn:SetLabel("进群抢单")
            refs.qqGoBtn:SetVariant("gold")
        elseif #pbReqs > 0 or pbActive then
            qqTargetNpcId_ = (pbActive and pbActive.id) or (pbReqs[1] and pbReqs[1].id) or "feijie"
            local totalPb = #pbReqs + (pbActive and 1 or 0)
            refs.qqHeadLbl:SetText(string.format("贴吧私客来单(%d) · QQ谈价", totalPb))
            refs.qqHeadLbl:SetFontColor(UITheme.C.gold)
            if pbActive and pbActive.inquiry then
                refs.qqOfferLbl:SetText(string.format("【%s】问《%s》%s，去QQ报价！",
                    pbActive.name, pbActive.inquiry.gameShort, pbActive.inquiry.title))
            else
                refs.qqOfferLbl:SetText(string.format("私人老板【%s】加你QQ了，快通过并报价！", pbReqs[1].name))
            end
            refs.qqOfferLbl:SetFontColor(UITheme.C.text)
            refs.qqGoBtn:SetLabel("去QQ谈价")
            refs.qqGoBtn:SetVariant("gold")
        else
            qqTargetNpcId_ = "order_group"
            refs.qqHeadLbl:SetText(bd.drySpell and "派单群冷淡期 · 暂无单" or "派单群蹲单中 · 暂无新单")
            refs.qqHeadLbl:SetFontColor(UITheme.C.cyan)
            if (s.day or 1) < 2 then
                refs.qqOfferLbl:SetText("第2天起QQ群发急单；也可去桌面「贴吧」发帖招私人老板！")
            else
                refs.qqOfferLbl:SetText("同行竞争激烈，可进群喊单催飞姐或去「贴吧」招私客！")
            end
            refs.qqOfferLbl:SetFontColor(UITheme.C.textSub)
            refs.qqGoBtn:SetLabel("进派单群")
            refs.qqGoBtn:SetVariant("cyan")
        end

        refs.mySecLbl:SetText(string.format("我的已接订单 (%d/3)", #accepted))
        setVis(refs.myEmptyCard, #accepted == 0)
        for mi = 1, 3 do
            local mc = refs.myCards[mi]
            local ord = accepted[mi]
            if ord then
                setVis(mc.card, true)
                local gs = ord.gameShort or ord.gameKey or "代练"
                mc.mTitle:SetText("[" .. gs .. "] " .. (ord.title or "订单"))
                local winPct = calcOrderWinPct(s, ord)
                mc.mSpec:SetText(string.format("发单：%s · 预计%d分 · 押¥%d(成退)",
                    ord.senderName or "飞姐发单群", math.floor(ord.duration or 60), math.floor(ord.deposit or 0)))
                if ord.status == "running" then
                    local el = math.floor(ord.elapsed or 0)
                    local tot = math.floor(ord.duration or 60)
                    local who = (ord.runner == "self") and "亲打中" or "小弟代打"
                    mc.mState:SetText(string.format("%s %d/%d分", who, el, tot))
                    mc.mState:SetFontColor(UITheme.C.green)
                    mc.mMeta:SetText(string.format("全款¥%d · 成单%d%%", ord.bossPay, winPct))
                    mc.bSelf:SetLabel(ord.runner == "self" and "继续打" or "已运行")
                    mc.bSelf:SetBtnDisabled(ord.runner ~= "self")
                    mc.bCrew:SetLabel("进行中")
                    mc.bCrew:SetBtnDisabled(true)
                else
                    local remH = math.max(1, math.floor(((ord.deadlineMin or absMin) - absMin) / 60 + 0.5))
                    mc.mState:SetText("待开打 · 剩" .. remH .. "h")
                    mc.mState:SetFontColor(UITheme.C.amber)
                    mc.mMeta:SetText(string.format("全款¥%d · 成单%d%%", ord.bossPay, winPct))
                    mc.bSelf:SetLabel("亲自去打")
                    mc.bSelf:SetBtnDisabled(false)
                    mc.bCrew:SetLabel(#members > 0 and "派给小弟" or "无小弟")
                    mc.bCrew:SetBtnDisabled(#members == 0)
                end
            else
                setVis(mc.card, false)
            end
        end
    end
end

return OrderModal
