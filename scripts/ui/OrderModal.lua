-- ============================================================================
-- OrderModal: 视觉优先订单交付中心（封面大图 + 极大收益数字 + 零大段说明）
--   * zIndex = 61，保留 Open / Close / IsOpen / Refresh 接口
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local Crew = require("phase1/Crew")
local Studio = require("phase1/Studio")
local Skills = require("phase1/Skills")
local Work = require("phase1/Work")
local PrivateBoss = require("phase1/PrivateBoss")
local Audio = require("core/AudioService")

local OrderModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local embeddedOpen_ = false
local embeddedView_ = nil
local phoneRedirectFn_ = nil
local assignOrderUid_ = nil
local qqTargetNpcId_ = "order_group"

local GAME_COVERS = {
    gold      = "Textures/ui_hd/icons/cover_gold.png",
    boost     = "Textures/ui_hd/icons/cover_boost.png",
    raid      = "Textures/ui_hd/icons/cover_raid.png",
    companion = "Textures/ui_hd/icons/cover_companion.png",
    private   = "Textures/ui_hd/icons/cover_private.png",
    account   = "Textures/ui_hd/icons/cover_account.png",
}

local RoundedCover = UI.Widget:Extend("OrderModalCoverThumb")
function RoundedCover:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/icons/cover_gold.png"
    local r = props.radius or 8
    props.src = nil
    props.radius = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._r = r
end
function RoundedCover:SetSource(src)
    self._src = UITheme.ResolvePath(src or "Textures/ui_hd/icons/cover_gold.png")
end
function RoundedCover:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local r = self._r or 10
    nvgSave(nvg)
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

local refs = {
    fameLbl = nil,
    mainView = nil,
    assignView = nil,
    qqAvatar = nil,
    qqHeadLbl = nil,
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

local function buildOrderCore(forPhone)
    local closeOrBack = function()
        if forPhone then
            if callbacksRef.onClosePhone then callbacksRef.onClosePhone() end
        else
            OrderModal.Close()
        end
    end

    -- 1. 顶部派单群直通卡
    refs.qqAvatar = RoundedCover { src = "Textures/ui_hd/portraits/npc_feijie.png", width = 44, height = 44, radius = 10, flexShrink = 0 }
    refs.qqHeadLbl = UI.Label {
        text = "企聊派单群", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.qqOfferLbl = UI.Label {
        text = "蹲单中", fontSize = 11, color = UITheme.C.textSub,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.qqGoBtn = UITheme.Button {
        text = "进群", variant = "gold", width = 76, height = 34, fontSize = 12.5, paddingHorizontal = 4, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            if callbacksRef.onOpenQQ then
                callbacksRef.onOpenQQ(qqTargetNpcId_)
            end
        end,
    }
    local qqStatusCard = UI.Panel {
        width = "100%", height = 62, paddingHorizontal = 10, paddingVertical = 6, gap = 9,
        flexDirection = "row", alignItems = "center", flexShrink = 0, overflow = "hidden",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            refs.qqAvatar,
            UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { refs.qqHeadLbl, refs.qqOfferLbl } },
            refs.qqGoBtn,
        },
    }

    refs.mySecLbl = UI.Label {
        text = "我的订单 (0/3)", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    if not refs.fameLbl then
        refs.fameLbl = UI.Label {
            text = "名气 8", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan,
            whiteSpace = "nowrap", flexShrink = 0,
        }
    end
    local secRightChildren = {}
    if forPhone then
        secRightChildren[#secRightChildren + 1] = refs.fameLbl
    end
    secRightChildren[#secRightChildren + 1] = UI.Label {
        text = "押金成退败赔", fontSize = 10.5, color = UITheme.C.textDim, whiteSpace = "nowrap", flexShrink = 0,
    }
    local secRow = UI.Row {
        width = "100%", height = 20, paddingHorizontal = 2, alignItems = "center", gap = 6, flexShrink = 0,
        children = { refs.mySecLbl, table.unpack(secRightChildren) },
    }

    -- 2. 已接订单视觉卡片（56x56 游戏封面 + 粗金收益 + 1行精简参数 + 亲打/派人）
    local myNodes = {}
    for mi = 1, 3 do
        local mCover = RoundedCover { src = "Textures/ui_hd/icons/cover_gold.png", width = 56, height = 56, radius = 9, flexShrink = 0 }
        local mTitle = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local mPay = UI.Label { text = "¥0", fontSize = 16.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap", flexShrink = 0 }
        local mState = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.cyan, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local mMeta = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local bSelf = UITheme.Button {
            text = "亲打", variant = "gold", width = 62, height = 30, fontSize = 11.5, paddingHorizontal = 2,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local ord = cr and cr.acceptedOrders and cr.acceptedOrders[mi]
                if not ord then return end
                local ok = (ord.status == "running" and ord.runner == "self") or Crew.StartSelfOrder(s, ord.uid)
                notifyDirty()
                if ok and callbacksRef.onOpenPcLive then
                    closeOrBack()
                    callbacksRef.onOpenPcLive()
                else
                    OrderModal.Refresh()
                end
            end,
        }
        local bCrew = UITheme.Button {
            text = "派人", variant = "cyan", width = 62, height = 28, fontSize = 11, paddingHorizontal = 2,
            onClick = function()
                local s = stateRef and stateRef()
                local cr = Crew.Ensure(s)
                local ord = cr and cr.acceptedOrders and cr.acceptedOrders[mi]
                if not ord or ord.status ~= "waiting" then return end
                if #(cr.members or {}) == 0 then
                    State.Toast("尚未签约小弟，先自己上机打单")
                    return
                end
                Audio.Play("wb_click")
                assignOrderUid_ = ord.uid
                OrderModal.Refresh()
            end,
        }
        local card = UI.Panel {
            width = "100%", height = 84, paddingHorizontal = 9, paddingVertical = 7, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0, overflow = "hidden",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                mCover,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, justifyContent = "center",
                    children = {
                        mTitle,
                        UI.Row { width = "100%", gap = 6, alignItems = "center", children = { mPay, mState } },
                        mMeta,
                    },
                },
                UI.Column { width = 62, gap = 5, flexShrink = 0, children = { bSelf, bCrew } },
            },
        }
        refs.myCards[mi] = { card = card, mCover = mCover, mTitle = mTitle, mPay = mPay, mState = mState, mMeta = mMeta, bSelf = bSelf, bCrew = bCrew }
        myNodes[mi] = card
    end

    refs.myEmptyCard = UI.Panel {
        width = "100%", height = 216, padding = 16, gap = 10,
        flexDirection = "column", alignItems = "center", justifyContent = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.HDImage { src = "Textures/ui_hd/phone_apps/app_qq.png", width = 60, height = 60 },
            UI.Label { text = "暂无已接订单", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap" },
            UITheme.Button {
                text = "进企聊群抢单", variant = "gold", width = "66%", height = 42, fontSize = 14.5, fontWeight = "bold",
                onClick = function()
                    Audio.Play("wb_click")
                    if callbacksRef.onOpenQQ then
                        callbacksRef.onOpenQQ("order_group")
                    end
                end,
            },
        },
    }
    myNodes[#myNodes + 1] = refs.myEmptyCard

    local myScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 7, children = myNodes } },
    }

    refs.mainView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 8,
        children = { qqStatusCard, secRow, myScroll },
    }

    -- 3. 指派小弟子页（带头像 + 留成大数字）
    refs.assignTitle = UI.Label { text = "", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.assignPayLbl = UI.Label { text = "", fontSize = 11, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    local assignNodes = {}
    for ai = 1, 6 do
        local aAvatar = RoundedCover { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 44, height = 44, radius = 9, flexShrink = 0 }
        local aName = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local aCut = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap", flexShrink = 0 }
        local aSub = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local aBtn = UITheme.Button {
            text = "派他", variant = "gold", width = 62, height = 32, fontSize = 12, paddingHorizontal = 2, flexShrink = 0,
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
            width = "100%", height = 60, paddingHorizontal = 9, paddingVertical = 6, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                aAvatar,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", gap = 4, alignItems = "center", children = { aName, aCut } },
                        aSub,
                    },
                },
                aBtn,
            },
        }
        refs.assignRows[ai] = { card = ac, aAvatar = aAvatar, aName = aName, aCut = aCut, aSub = aSub, aBtn = aBtn }
        assignNodes[ai] = ac
    end
    refs.assignView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 7,
        children = {
            UI.Panel {
                width = "100%", padding = 9, gap = 2, flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "cell_sel" }, refs.assignTitle, refs.assignPayLbl },
            },
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                children = { UI.Column { width = "100%", gap = 6, children = assignNodes } },
            },
            UITheme.Button {
                text = "返回列表", variant = "slate", width = "100%", height = 36, fontSize = 13, flexShrink = 0,
                onClick = function() Audio.Play("wb_click"); assignOrderUid_ = nil; OrderModal.Refresh() end,
            },
        },
    }
end

function OrderModal.BuildEmbedded(getStateFn, callbacks)
    stateRef = getStateFn
    callbacksRef = callbacks or {}
    refs.fameLbl = UI.Label {
        text = "名气 8", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    buildOrderCore(true)
    embeddedView_ = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 8,
        paddingTop = 2,
        children = { refs.mainView, refs.assignView },
    }
    return {
        view = embeddedView_,
        open = function()
            local s = stateRef and stateRef()
            if not s or s.phase ~= 1 then return end
            Crew.Ensure(s)
            Crew.MarkOrdersRead(s)
            assignOrderUid_ = nil
            embeddedOpen_ = true
            OrderModal.Refresh()
        end,
        close = function()
            embeddedOpen_ = false
            assignOrderUid_ = nil
        end,
        refresh = function()
            embeddedOpen_ = true
            OrderModal.Refresh()
        end,
    }
end

function OrderModal.SetPhoneRedirect(fn)
    phoneRedirectFn_ = fn
end

function OrderModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    if callbacks and not embeddedView_ then
        callbacksRef = callbacks
    end
    if embeddedView_ then
        -- 手机内置模式为主容器时，返回轻量空占位防外部叠加双重弹框
        overlay_ = UI.Panel { width = 0, height = 0, pointerEvents = "none", backgroundColor = UITheme.C.transparent }
        overlay_:SetVisible(false)
        return overlay_
    end

    local titleLbl = UI.Label {
        text = "订单中心", fontSize = 17, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.fameLbl = UI.Label {
        text = "名气 8", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); OrderModal.Close() end,
    }
    buildOrderCore(false)

    local card = UI.Panel {
        width = "92%", maxWidth = 358, height = 436, padding = 12, gap = 9,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 32, paddingHorizontal = 2, alignItems = "center", gap = 6, children = { titleLbl, refs.fameLbl, closeBtn } },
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
    if phoneRedirectFn_ then
        phoneRedirectFn_()
        return
    end
    Crew.Ensure(s)
    Crew.MarkOrdersRead(s)
    notifyDirty()
    assignOrderUid_ = nil
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    OrderModal.Refresh()
end

function OrderModal.Close()
    local wasEmbedded = embeddedOpen_
    isOpen_ = false
    embeddedOpen_ = false
    assignOrderUid_ = nil
    if overlay_ then overlay_:SetVisible(false) end
    if wasEmbedded and callbacksRef.onClosePhone then
        callbacksRef.onClosePhone()
    end
end

function OrderModal.IsOpen()
    return isOpen_ or embeddedOpen_
end

function OrderModal.Refresh()
    if not isOpen_ and not embeddedOpen_ then return end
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
        if not ord or ord.status ~= "waiting" then
            assignOrderUid_ = nil
            return OrderModal.Refresh()
        end
        refs.assignTitle:SetText(string.format("%s · ¥%d", ord.title, ord.bossPay))
        refs.assignPayLbl:SetText(ord.seriesDay and string.format("三日约 %d/3 · 免押 · 完约奖 ¥%d", ord.seriesDay, ord.bossPay)
            or string.format("押金 ¥%d · 成单退押", ord.deposit or 0))
        for ai = 1, 6 do
            local row = refs.assignRows[ai]
            local m = members[ai]
            if m and ord then
                setVis(row.card, true)
                local wage = Crew.CalcContractWage(m.contractId, ord.bossPay)
                local net = ord.bossPay - wage
                local speed, chance, training = Crew.DispatchStats(s, m, ord)
                local mins = math.ceil(ord.duration / speed)
                local lost = Studio.EstimateAway(s, m, mins)
                local busy = (m.activeOrder ~= nil) or (m.strike == true)
                row.aAvatar:SetSource("Textures/" .. (m.portrait or "ui_hd/portraits/buddy_ajie.png"))
                row.aName:SetText((m.name or "小弟") .. (ord.preferred == m.id and " · 点名" or ""))
                row.aCut:SetText(busy and "" or ("留¥" .. net))
                local detail = lost > 0 and ("少挂¥" .. lost) or ("熟练" .. training .. "/5")
                row.aSub:SetText(busy and (m.strike and "待结工资" or "正在打单")
                    or string.format("%d%% · %d分 · %s", math.floor(chance * 100 + 0.5), mins, detail))
                row.aBtn:SetLabel(m.strike and "罢工" or (m.activeOrder and "忙" or "派他"))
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
            refs.qqAvatar:SetSource("Textures/ui_hd/portraits/npc_feijie.png")
            refs.qqHeadLbl:SetText(string.format("派单群 · %d单待抢", #offers))
            refs.qqHeadLbl:SetFontColor(UITheme.C.gold)
            refs.qqOfferLbl:SetText(string.format("%s · 赚¥%d", firstOffer.gameShort or "急单", firstOffer.reward or 0))
            refs.qqGoBtn:SetLabel("进群抢")
            refs.qqGoBtn:SetVariant("gold")
        elseif #pbReqs > 0 or pbActive then
            qqTargetNpcId_ = (pbActive and pbActive.id) or (pbReqs[1] and pbReqs[1].id) or "feijie"
            refs.qqAvatar:SetSource("Textures/" .. ((pbActive and pbActive.portrait) or (pbReqs[1] and pbReqs[1].portrait) or "ui_hd/portraits/npc_feijie.png"))
            refs.qqHeadLbl:SetText("水吧私客来单")
            refs.qqHeadLbl:SetFontColor(UITheme.C.gold)
            refs.qqOfferLbl:SetText((pbActive and pbActive.name) or pbReqs[1].name)
            refs.qqGoBtn:SetLabel("去谈价")
            refs.qqGoBtn:SetVariant("gold")
        else
            qqTargetNpcId_ = "order_group"
            refs.qqAvatar:SetSource("Textures/ui_hd/portraits/npc_feijie.png")
            refs.qqHeadLbl:SetText("企聊派单群 · 蹲单中")
            refs.qqHeadLbl:SetFontColor(UITheme.C.cyan)
            refs.qqOfferLbl:SetText(string.format("客源Lv.%d · 等单-%d%%", netLv, cdSavePct))
            refs.qqGoBtn:SetLabel("进群")
            refs.qqGoBtn:SetVariant("cyan")
        end

        refs.mySecLbl:SetText(string.format("我的订单 (%d/3)", #accepted))
        setVis(refs.myEmptyCard, #accepted == 0)
        for mi = 1, 3 do
            local mc = refs.myCards[mi]
            local ord = accepted[mi]
            if ord then
                setVis(mc.card, true)
                local coverSrc = GAME_COVERS[ord.gameKey] or GAME_COVERS.gold
                mc.mCover:SetSource(coverSrc)
                local gs = ord.gameShort or ord.gameKey or "代练"
                mc.mTitle:SetText(ord.seriesDay and string.format("三日约 %d/3 · %s", ord.seriesDay, gs)
                    or ("[" .. gs .. "] " .. (ord.title or "订单")))
                mc.mPay:SetText("¥" .. tostring(math.floor(ord.bossPay or 0)))
                local winPct = calcOrderWinPct(s, ord)
                local runner = ord.runner and ord.runner ~= "self" and Crew.GetMember(s, ord.runner)
                if runner and runner.activeOrder then
                    local _, p = Crew.DispatchStats(s, runner, runner.activeOrder)
                    winPct = math.floor(p * 100 + 0.5)
                end
                local term = "押¥" .. math.floor(ord.deposit or 0)
                if ord.seriesDay then
                    term = ord.preferred == "self" and "点名你" or "免押"
                    if ord.seriesDay == 3 then term = "奖¥" .. ord.bossPay end
                end
                mc.mMeta:SetText(string.format("%d分 · %d%% · %s", math.floor(ord.duration or 60), winPct, term))
                setVis(mc.bSelf, ord.status ~= "reserved" and not runner)
                setVis(mc.bCrew, ord.status == "waiting")
                if ord.status == "reserved" then
                    local prev = ord.preferred ~= "self" and Crew.GetMember(s, ord.preferred)
                    mc.mState:SetText(string.format("%02d:%02d 开放", (ord.opensAt // 60) % 24, ord.opensAt % 60))
                    mc.mState:SetFontColor(UITheme.C.cyan)
                    mc.mMeta:SetText(string.format("第%d天 · %s", ord.opensAt // 1440, prev and ("点名" .. prev.name) or
                        (ord.preferred == "self" and "点名你" or "可换人")))
                    mc.bSelf:SetBtnDisabled(true)
                    mc.bCrew:SetBtnDisabled(true)
                elseif ord.status == "running" then
                    local el = math.floor(ord.elapsed or 0)
                    local tot = math.floor(ord.duration or 60)
                    local who = runner and runner.name or "亲打"
                    mc.mState:SetText(string.format("%s %d%%", who, math.min(100, math.floor(el * 100 / tot))))
                    if ord.seriesDay and ord.gameKey == "boost" and ord.runner == "self" then
                        mc.mMeta:SetText(ord.manualClear and "已通关 · 保单" or (winPct .. "% · 手操通关保单"))
                    end
                    mc.mState:SetFontColor(UITheme.C.green)
                    mc.bSelf:SetLabel(ord.runner == "self" and "继续" or "运行中")
                    mc.bSelf:SetBtnDisabled(ord.runner ~= "self")
                    mc.bCrew:SetLabel("忙")
                    mc.bCrew:SetBtnDisabled(true)
                else
                    local rem = math.max(0, (ord.deadlineMin or absMin) - absMin)
                    mc.mState:SetText(rem >= 60 and string.format("剩%d时%02d分", rem // 60, rem % 60) or ("剩" .. rem .. "分"))
                    mc.mState:SetFontColor(UITheme.C.amber)
                    mc.bSelf:SetLabel("亲打")
                    mc.bSelf:SetBtnDisabled(false)
                    mc.bCrew:SetLabel("派人")
                    mc.bCrew:SetBtnDisabled(#members == 0)
                end
            else
                setVis(mc.card, false)
            end
        end
    end
end

return OrderModal
