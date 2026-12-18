-- ============================================================================
-- OrderGroupChatView: 企鹅 QQ · 「极速搬砖派单抢单群」高质感图文群聊（复刻概念图）
--   * 真实动漫/网吧人物头像 + 彩色群头衔徽章（群主 / 抢单王 / LV.16 / 搬砖手）
--   * 富图文派单卡：高清游戏封面方图 + 大号金币收益 + 斜角挂牌（高收益/拼手速/没人抢）+ 倾斜红印章
--   * 拟真手机聊天底栏（圆角输入喊单框 + 右侧快捷订单钮），告别纯文字灰框墙
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Origins = require("config/Origins")
local OrderGroup = require("phase1/OrderGroup")
local Crew = require("phase1/Crew")
local Audio = require("core/AudioService")

local OrderGroupChatView = {}

local MAX_SLOTS = 14

local function setVis(w, show)
    if not w then return end
    local v = not not show
    if w._cachedVis == v then return end
    w._cachedVis = v
    w:SetVisible(v)
    w:SetStyle({ display = v and "flex" or "none" })
end

local function findOpenOffer(s, uid)
    local bd = s and s.p1 and s.p1.boostDispatch
    if not bd or not bd.offers or not uid then return nil end
    for _, o in ipairs(bd.offers) do
        if o.uid == uid then return o end
    end
    return nil
end

local function badgePalette(badge)
    if badge == "群主" or badge == "金主" then
        return { 184, 134, 34, 240 }, { 255, 246, 214, 255 }
    elseif badge == "抢单王" or badge == "大神" or badge == "老板娘" or badge == "陪玩姐" then
        return { 126, 62, 174, 240 }, { 246, 232, 255, 255 }
    elseif badge == "我" then
        return { 34, 128, 86, 240 }, { 226, 255, 238, 255 }
    end
    return { 44, 118, 186, 240 }, { 232, 246, 255, 255 }
end

-- 圆形高清人物头像控件
local GroupAvatarWidget = UI.Widget:Extend("OrderGroupAvatarV2")
function GroupAvatarWidget:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/portraits/npc_feijie.png"
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._ringGold = false
end
function GroupAvatarWidget:SetAvatar(src, ringGold)
    if src and src ~= "" then self._src = UITheme.ResolvePath(src) end
    if ringGold ~= nil then self._ringGold = not not ringGold end
end
function GroupAvatarWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local r = math.min(l.w, l.h) * 0.5
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, l.x + l.w * 0.5, l.y + l.h * 0.5, r)
    nvgFillColor(nvg, self._ringGold and nvgRGBA(255, 240, 200, 255) or nvgRGBA(216, 234, 255, 255))
    nvgFill(nvg)
    UITheme.DrawImageRounded(nvg, self._src, l.x + 1, l.y + 1, l.w - 2, l.h - 2, math.max(2, r - 1), 1.0, "contain")
    nvgRestore(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, l.x + l.w * 0.5, l.y + l.h * 0.5, r - 0.5)
    nvgStrokeWidth(nvg, self._ringGold and 1.5 or 1.2)
    nvgStrokeColor(nvg, self._ringGold and nvgRGBA(232, 162, 32, 250) or nvgRGBA(140, 176, 226, 235))
    nvgStroke(nvg)
end

-- 卡片左侧高清游戏封面缩略图
local GameCoverThumb = UI.Widget:Extend("OrderGroupCoverV2")
function GameCoverThumb:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/icons/cover_boost.png"
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._alpha = 1.0
    self._tag = "代练"
end
function GameCoverThumb:SetCover(src, alpha, tag)
    if src and src ~= "" then self._src = UITheme.ResolvePath(src) end
    self._alpha = alpha or 1.0
    if tag then self._tag = tag end
end
function GameCoverThumb:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 6 or l.h <= 6 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 8
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(224, 238, 255, 255))
    nvgFill(nvg)

    UITheme.DrawImageRounded(nvg, self._src, x + 2, y + 2, w - 4, h - 16, math.max(2, r - 2), self._alpha, "contain")

    -- 底部清晰标签条
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, x, y + h - 16, w, 16, 0, 0, r, r)
    nvgFillColor(nvg, nvgRGBA(28, 42, 68, 205))
    nvgFill(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, math.floor(245 * (0.4 + 0.6 * self._alpha))))
    nvgText(nvg, x + w * 0.5, y + h - 7.5, self._tag or "", nil)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, nvgRGBA(166, 194, 232, math.floor(235 * (0.4 + 0.6 * self._alpha))))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

-- 右上角折角标签（高收益 / 拼手速 / 没人抢）
local OrderCornerRibbon = UI.Widget:Extend("OrderCornerRibbonV2")
function OrderCornerRibbon:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._mode = "lightning"
    self._visibleFlag = true
end
function OrderCornerRibbon:SetMode(mode, visible)
    self._mode = mode or "race"
    self._visibleFlag = (visible ~= false)
end
function OrderCornerRibbon:Render(nvg)
    if not self._visibleFlag then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 10 or l.h <= 10 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h

    local bgA, bgB, txtCol, txt
    if self._mode == "lightning" then
        bgA = nvgRGBA(252, 212, 102, 245)
        bgB = nvgRGBA(218, 152, 36, 245)
        txtCol = nvgRGBA(44, 22, 6, 255)
        txt = "高收益"
    elseif self._mode == "race" then
        bgA = nvgRGBA(112, 206, 246, 235)
        bgB = nvgRGBA(58, 146, 204, 235)
        txtCol = nvgRGBA(12, 28, 46, 255)
        txt = "拼手速"
    else
        bgA = nvgRGBA(92, 96, 108, 220)
        bgB = nvgRGBA(64, 68, 78, 220)
        txtCol = nvgRGBA(224, 226, 232, 245)
        txt = "没人抢"
    end

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, 7)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + w, y + h, bgA, bgB))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 0.8)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 90))
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, txtCol)
    nvgText(nvg, x + w * 0.5, y + h * 0.5, txt, nil)
    nvgRestore(nvg)
end

-- 已结束订单右上角倾斜盖章印记（已被XXX抢走 / ✓ 已抢下 / 已流单）
local OrderStampOverlay = UI.Widget:Extend("OrderStampOverlayV2")
function OrderStampOverlay:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._show = false
    self._text = ""
    self._col = { 246, 92, 98 }
end
function OrderStampOverlay:SetStamp(show, text, col)
    self._show = not not show
    self._text = text or ""
    if col then self._col = col end
end
function OrderStampOverlay:Render(nvg)
    if not self._show or self._text == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 40 or l.h <= 24 then return end
    local c = self._col or { 246, 92, 98 }
    local cx = l.x + l.w - 58
    local cy = l.y + l.h * 0.50

    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)
    nvgRotate(nvg, -0.22)

    local sw, sh = 98, 28
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, -sw * 0.5, -sh * 0.5, sw, sh, 4)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 228))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.8)
    nvgStrokeColor(nvg, nvgRGBA(c[1], c[2], c[3], 235))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, -sw * 0.5 + 3, -sh * 0.5 + 3, sw - 6, sh - 6, 2.5)
    nvgStrokeWidth(nvg, 0.8)
    nvgStrokeColor(nvg, nvgRGBA(c[1], c[2], c[3], 150))
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 11.5)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(c[1], c[2], c[3], 248))
    nvgText(nvg, 0, 0, self._text, nil)
    nvgRestore(nvg)
end

-- 顶栏闪电群图标圆章
local GroupBadgeCircle = UI.Widget:Extend("OrderGroupBadgeCircleV2")
function GroupBadgeCircle:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function GroupBadgeCircle:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local cx, cy, r = l.x + l.w * 0.5, l.y + l.h * 0.5, math.min(l.w, l.h) * 0.5
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, l.y, cx, l.y + l.h,
        nvgRGBA(68, 62, 46, 255), nvgRGBA(36, 34, 30, 255)))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(248, 206, 98, 235))
    nvgStroke(nvg)
    local s = r * 0.62
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, cx + s * 0.18, cy - s * 0.85)
    nvgLineTo(nvg, cx - s * 0.58, cy + s * 0.08)
    nvgLineTo(nvg, cx - s * 0.02, cy + s * 0.08)
    nvgLineTo(nvg, cx - s * 0.22, cy + s * 0.88)
    nvgLineTo(nvg, cx + s * 0.60, cy - s * 0.10)
    nvgLineTo(nvg, cx + s * 0.02, cy - s * 0.10)
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(252, 214, 98, 255))
    nvgFill(nvg)
    nvgRestore(nvg)
end

function OrderGroupChatView.Build(getStateFn, callbacks)
    callbacks = callbacks or {}
    local slots = {}
    local activeOrderRefs = {}
    local lastScrollCount = -1
    local pendingScrollFrames = 0
    local tickSecAccum = 0

    local backBtn = UITheme.Button {
        text = "◀ 返回", variant = "light_slate", width = 62, height = 26, fontSize = 10.5, paddingHorizontal = 3,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onBack then callbacks.onBack() end
        end,
    }
    local titleLbl = UI.Label {
        text = "极速搬砖·派单群(286)", fontSize = 12, fontWeight = "bold", color = UITheme.PL.text,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local openCntLbl = UI.Label {
        text = "蹲单中", fontSize = 10.5, fontWeight = "normal", color = UITheme.PL.blue,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    local homeBtn = UITheme.Button {
        text = "桌面", variant = "light_slate", width = 36, height = 26, fontSize = 10, paddingHorizontal = 2,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onHome then callbacks.onHome() end
        end,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "light_slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onClose then callbacks.onClose() end
        end,
    }
    local topRow = UI.Row {
        width = "100%", height = 30, paddingHorizontal = 2, alignItems = "center", gap = 4, flexShrink = 0,
        children = { backBtn, GroupBadgeCircle { width = 22, height = 22, flexShrink = 0 }, titleLbl, openCntLbl, homeBtn, closeBtn },
    }

    local slotNodes = {}
    for si = 1, MAX_SLOTS do
        -- 模式1：系统条
        local sysLbl = UI.Label {
            text = "", fontSize = 10, fontWeight = "normal", color = UITheme.PL.textSub,
            width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.25,
        }
        local sysPill = UI.Panel {
            width = "90%", maxWidth = "90%", paddingHorizontal = 10, paddingVertical = 4,
            borderRadius = 10, backgroundColor = UITheme.PL.sysPillBg,
            children = { sysLbl },
        }
        local sysRow = UI.Row {
            width = "100%", justifyContent = "center",
            children = { sysPill },
        }

        -- 模式2 / 3 共用左侧（或右侧）人物头像与群昵称行
        local avatarLeft = GroupAvatarWidget { width = 34, height = 34, flexShrink = 0 }
        local avatarRight = GroupAvatarWidget { width = 34, height = 34, flexShrink = 0 }
        setVis(avatarRight, false)

        local roleBadgeLbl = UI.Label {
            text = "群主", fontSize = 9, fontWeight = "normal", color = { 255, 246, 214, 255 },
            whiteSpace = "nowrap",
        }
        local roleBadgePill = UI.Panel {
            height = 15, paddingHorizontal = 5, borderRadius = 4, flexShrink = 0,
            justifyContent = "center", alignItems = "center",
            backgroundColor = { 184, 134, 34, 240 },
            children = { roleBadgeLbl },
        }
        local senderNameLbl = UI.Label {
            text = "飞姐", fontSize = 11, fontWeight = "normal", color = UITheme.PL.textSub,
            flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
        local msgTimeLbl = UI.Label {
            text = "19:26", fontSize = 9.5, fontWeight = "normal", color = UITheme.PL.textDim,
            whiteSpace = "nowrap", flexShrink = 0,
        }
        local senderRow = UI.Row {
            width = "100%", height = 16, alignItems = "center", gap = 5,
            children = { senderNameLbl, roleBadgePill, msgTimeLbl },
        }

        -- 聊天气泡
        local chatTextLbl = UI.Label {
            text = "", fontSize = 11.5, fontWeight = "normal", color = UITheme.PL.text,
            width = "100%", whiteSpace = "normal", lineHeight = 1.32,
        }
        local chatBubble = UI.Panel {
            width = "100%", paddingHorizontal = 10, paddingVertical = 7,
            flexDirection = "column", borderRadius = 11,
            backgroundColor = UITheme.PL.bubbleOtherBg,
            borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
            children = { chatTextLbl },
        }

        -- 富图文派单抢单卡片（亮白金边卡片 + 左高清游戏徽章 + 右大金币价格 + 倒计时）
        local cardBg = UITheme.NineSlice { preset = "light_card_sel" }
        local ribbon = OrderCornerRibbon { position = "absolute", right = 6, top = 6, width = 46, height = 18 }
        local coverThumb = GameCoverThumb { width = 56, height = 56, flexShrink = 0 }
        local cardTitleLbl = UI.Label {
            text = "[毒奶粉] 团本带老板", fontSize = 12, fontWeight = "bold", color = UITheme.PL.text,
            width = "100%", paddingRight = 48, whiteSpace = "nowrap", overflow = "hidden",
        }
        local cardSubLbl = UI.Label {
            text = "日常代肝 · 60分 · 成率86%", fontSize = 10, fontWeight = "normal", color = UITheme.PL.textSub,
            width = "100%", whiteSpace = "nowrap", overflow = "hidden",
        }
        local coinIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/gold.png", width = 16, height = 16, flexShrink = 0 }
        local cardRewardLbl = UI.Label {
            text = "¥174", fontSize = 17.5, fontWeight = "bold", color = UITheme.PL.gold,
            whiteSpace = "nowrap", flexShrink = 0,
        }
        local cardDepositLbl = UI.Label {
            text = "押¥60", fontSize = 10.5, fontWeight = "normal", color = UITheme.PL.textSub,
            flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }

        local clockIcon = UITheme.VectorIcon { kind = "clock", width = 12, height = 12, flexShrink = 0 }
        local cdTimeLbl = UI.Label {
            text = "00:09", fontSize = 10.5, fontWeight = "bold", color = UITheme.PL.gold,
            whiteSpace = "nowrap", flexShrink = 0,
        }
        local barFill = UI.Panel {
            width = "100%", height = "100%", borderRadius = 2.5, backgroundColor = UITheme.PL.gold,
        }
        local barTrack = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 5, borderRadius = 2.5,
            backgroundColor = { 214, 226, 244, 255 }, overflow = "hidden",
            children = { barFill },
        }
        local coldHintLbl = UI.Label {
            text = "无人竞争 · 随时可接", fontSize = 10, fontWeight = "normal", color = UITheme.PL.textDim,
            flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
        local grabBtn = UITheme.Button {
            text = "扣1抢单", variant = "gold", width = 88, height = 28, fontSize = 11.5, paddingHorizontal = 4,
            onClick = function()
                local slot = slots[si]
                local sNow = getStateFn and getStateFn()
                if not sNow or not slot or not slot._orderUid then return end
                local ok = Crew.ClaimQQOrder(sNow, slot._orderUid)
                if ok then
                    Audio.Play("wb_upgrade")
                    if callbacks.onClaimSuccess then callbacks.onClaimSuccess() end
                end
            end,
        }
        local cardFooter = UI.Row {
            width = "100%", height = 28, gap = 6, alignItems = "center",
            children = { clockIcon, cdTimeLbl, barTrack, coldHintLbl, grabBtn },
        }
        local stampOverlay = OrderStampOverlay {
            position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        }
        local orderCard = UI.Panel {
            width = "100%", paddingHorizontal = 8, paddingVertical = 8, gap = 6,
            flexDirection = "column", flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                cardBg,
                ribbon,
                UI.Row {
                    width = "100%", gap = 8, alignItems = "center",
                    children = {
                        coverThumb,
                        UI.Column {
                            flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, justifyContent = "center",
                            children = {
                                cardTitleLbl,
                                cardSubLbl,
                                UI.Row {
                                    width = "100%", height = 22, gap = 4, alignItems = "center",
                                    children = { coinIcon, cardRewardLbl, cardDepositLbl },
                                },
                            },
                        },
                    },
                },
                cardFooter,
                stampOverlay,
            },
        }

        local contentCol = UI.Column {
            flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4,
            children = { senderRow, chatBubble, orderCard },
        }
        local msgRow = UI.Row {
            width = "100%", gap = 7, alignItems = "flex-start",
            children = { avatarLeft, contentCol, avatarRight },
        }

        local slotWrap = UI.Column {
            width = "100%", flexShrink = 0,
            children = { sysRow, msgRow },
        }
        setVis(slotWrap, false)

        slots[si] = {
            wrap = slotWrap,
            sysRow = sysRow, sysLbl = sysLbl,
            msgRow = msgRow, avatarLeft = avatarLeft, avatarRight = avatarRight,
            senderRow = senderRow, senderNameLbl = senderNameLbl, roleBadgePill = roleBadgePill, roleBadgeLbl = roleBadgeLbl, msgTimeLbl = msgTimeLbl,
            chatBubble = chatBubble, chatTextLbl = chatTextLbl,
            orderCard = orderCard, cardBg = cardBg, ribbon = ribbon, coverThumb = coverThumb,
            cardTitleLbl = cardTitleLbl, cardSubLbl = cardSubLbl, cardRewardLbl = cardRewardLbl, cardDepositLbl = cardDepositLbl,
            cardFooter = cardFooter, clockIcon = clockIcon, cdTimeLbl = cdTimeLbl, barTrack = barTrack, barFill = barFill,
            coldHintLbl = coldHintLbl, grabBtn = grabBtn, stampOverlay = stampOverlay,
            _orderUid = nil,
        }
        slotNodes[si] = slotWrap
    end

    local scroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 56, scrollY = true,
        paddingHorizontal = 2, paddingVertical = 2,
        children = { UI.Column { width = "100%", gap = 8, children = slotNodes } },
    }

    -- 底部拟真聊天输入栏（亮白胶囊喊单框 + 右侧快捷订单钮）
    local shoutInputPill = UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, height = 34, paddingHorizontal = 10, gap = 6,
        flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "light_pill" },
            UITheme.VectorIcon { kind = "bolt", width = 13, height = 13, color = UITheme.PL.gold, flexShrink = 0 },
            UI.Label {
                text = "群里喊单，催飞姐甩新货...", fontSize = 11, fontWeight = "normal", color = UITheme.PL.textSub,
                flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
            },
        },
        onClick = function()
            local sNow = getStateFn and getStateFn()
            if not sNow then return end
            Audio.Play("wb_click")
            local rng = callbacks.getRng and callbacks.getRng()
            OrderGroup.ShoutInGroup(sNow, rng, callbacks.spawnOrder)
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    local myOrdersBtn = UITheme.Button {
        text = "订单 0/3", variant = "light_slate", width = 90, height = 34, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onOpenOrders then callbacks.onOpenOrders() end
        end,
    }
    local bottomBar = UI.Row {
        width = "100%", height = 36, gap = 6, alignItems = "center", flexShrink = 0,
        children = { shoutInputPill, myOrdersBtn },
    }

    local view = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 5,
        children = { topRow, scroll, bottomBar },
    }

    local api = { view = view }

    --- 打开群聊时强制滚到最新消息（消息数未变时不会自动触发滚动，需显式调用）
    function api.scrollToBottom()
        pendingScrollFrames = 3
        if scroll.UpdateContentSize then scroll:UpdateContentSize() end
        if scroll.ScrollToBottom then scroll:ScrollToBottom() end
    end

    local function updateOpenOrderSlotCountdown(slot, offer)
        if not slot or not offer then return end
        local tier = offer.competeTier or "race"
        if tier == "cold" then
            setVis(slot.clockIcon, false)
            setVis(slot.cdTimeLbl, false)
            setVis(slot.barTrack, false)
            setVis(slot.coldHintLbl, true)
            slot.coldHintLbl:SetText("无人竞争 · 随时可接")
            return
        end
        local total = math.max(1, offer.snatchRealSecTotal or 18)
        local left = math.max(0, offer.snatchRealSecLeft or total)
        local ratio = math.max(0.02, math.min(1, left / total))
        local secInt = math.max(1, math.ceil(left))
        local pct = math.floor(ratio * 100 + 0.5)
        local accentCol = (tier == "lightning") and UITheme.PL.gold or UITheme.PL.blue
        setVis(slot.clockIcon, true)
        setVis(slot.cdTimeLbl, true)
        setVis(slot.barTrack, true)
        setVis(slot.coldHintLbl, false)
        if slot._lastSec ~= secInt or slot._lastTier ~= tier then
            slot._lastSec = secInt
            slot._lastTier = tier
            slot.cdTimeLbl:SetText(string.format("00:%02d", secInt))
            slot.cdTimeLbl:SetFontColor(accentCol)
        end
        if slot._lastPct ~= pct or slot._lastFillTier ~= tier then
            slot._lastPct = pct
            slot._lastFillTier = tier
            slot.barFill:SetStyle({
                width = string.format("%d%%", pct),
                backgroundColor = accentCol,
            })
        end
    end

    function api.refresh()
        local s = getStateFn and getStateFn()
        if not s or not s.p1 then return end
        local og = OrderGroup.EnsureSeeded(s)
        OrderGroup.MarkRead(s)

        local cr = Crew.Ensure(s)
        local accCnt = #(cr and cr.acceptedOrders or {})
        local openCnt = OrderGroup.CountOpenOffers(s)
        local orig = Origins.Get(s.originId)
        local mePortrait = (orig and orig.portrait) and ("Textures/" .. orig.portrait) or "Textures/ui_hd/portraits/avatar_street.png"

        openCntLbl:SetText(openCnt > 0 and string.format("%d单待抢", openCnt) or "蹲单中")
        openCntLbl:SetFontColor(openCnt > 0 and UITheme.PL.gold or UITheme.PL.green)
        myOrdersBtn:SetLabel(string.format("订单 %d/3", accCnt))
        myOrdersBtn:SetVariant(accCnt > 0 and "light_blue" or "light_slate")

        activeOrderRefs = {}
        local msgs = og.messages or {}
        local startIdx = math.max(1, #msgs - MAX_SLOTS + 1)

        for si = 1, MAX_SLOTS do
            local slot = slots[si]
            local entry = msgs[startIdx + si - 1]
            if not entry then
                slot._orderUid = nil
                setVis(slot.wrap, false)
            else
                setVis(slot.wrap, true)
                local k = entry.kind or "chat"
                local isSys = (k == "sys")
                setVis(slot.sysRow, isSys)
                setVis(slot.msgRow, not isSys)

                if isSys then
                    slot._orderUid = nil
                    slot.sysLbl:SetText(entry.text or "")
                else
                    local isMe = (entry.from == "me")
                    local senderText = (entry.sender or "群友"):gsub("【群主】", "")
                    local badgeText = entry.roleBadge or (isMe and "我" or OrderGroup.GetBadge(senderText))
                    local avatarPath = isMe and mePortrait or (entry.avatar or OrderGroup.GetAvatar(senderText))
                    local isHost = (badgeText == "群主" or badgeText == "金主")

                    setVis(slot.avatarLeft, not isMe)
                    setVis(slot.avatarRight, isMe)
                    if isMe then
                        slot.avatarRight:SetAvatar(avatarPath, false)
                        slot.senderRow:SetStyle({ justifyContent = "flex-end" })
                    else
                        slot.avatarLeft:SetAvatar(avatarPath, isHost)
                        slot.senderRow:SetStyle({ justifyContent = "flex-start" })
                    end

                    local bBg, bFg = badgePalette(badgeText)
                    slot.roleBadgePill:SetStyle({ backgroundColor = bBg })
                    slot.roleBadgeLbl:SetText(badgeText)
                    slot.roleBadgeLbl:SetFontColor(bFg)
                    slot.senderNameLbl:SetText(senderText)
                    slot.msgTimeLbl:SetText(entry.timeStr or "")

                    setVis(slot.chatBubble, k == "chat")
                    setVis(slot.orderCard, k == "order")

                    if k == "chat" then
                        slot._orderUid = nil
                        if isMe then
                            slot.chatBubble:SetStyle({
                                backgroundColor = UITheme.PL.bubbleMeBg,
                                borderWidth = 0,
                            })
                            slot.chatTextLbl:SetFontColor(UITheme.PL.white)
                        else
                            slot.chatBubble:SetStyle({
                                backgroundColor = UITheme.PL.bubbleOtherBg,
                                borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
                            })
                            slot.chatTextLbl:SetFontColor(UITheme.PL.text)
                        end
                        slot.chatTextLbl:SetText(entry.text or "")
                    elseif k == "order" and entry.orderSnap then
                        local snap = entry.orderSnap
                        local uid = entry.orderUid or snap.uid
                        slot._orderUid = uid
                        local liveOffer = (entry.status == "open") and findOpenOffer(s, uid) or nil
                        local effStatus = entry.status
                        if effStatus == "open" and not liveOffer then
                            effStatus = "expired"
                        end

                        local coverPath = snap.cover or OrderGroup.GetGameCover(snap.gameKey)
                        slot.cardTitleLbl:SetText(snap.title or "群内急单")
                        slot.cardSubLbl:SetText(string.format("%s · %d分 · 成率%d%%", snap.gameShort or "代练", snap.duration or 60, snap.winPct or 80))
                        slot.cardRewardLbl:SetText(string.format("¥%d", snap.reward or 68))
                        slot.cardDepositLbl:SetText(string.format("押¥%d", snap.deposit or 30))

                        if effStatus == "open" and liveOffer then
                            local tier = liveOffer.competeTier or snap.competeTier or "race"
                            local isCold = (tier == "cold")
                            slot.cardBg:SetPreset(isCold and "light_card" or "light_card_sel", nil, 1.0)
                            slot.coverThumb:SetCover(coverPath, 1.0, snap.gameShort or "代练")
                            slot.ribbon:SetMode(tier, true)
                            slot.stampOverlay:SetStamp(false)
                            slot.cardTitleLbl:SetFontColor(UITheme.PL.text)
                            slot.cardRewardLbl:SetFontColor(UITheme.PL.gold)

                            setVis(slot.cardFooter, true)
                            updateOpenOrderSlotCountdown(slot, liveOffer)
                            slot.grabBtn:SetLabel("扣1抢单")
                            slot.grabBtn:SetVariant(isCold and "light_slate" or "gold")
                            slot.grabBtn:SetBtnDisabled(false)
                            if not isCold then
                                activeOrderRefs[#activeOrderRefs + 1] = { slot = slot, uid = uid }
                            end
                        else
                            slot.cardBg:SetPreset("light_card", nil, 0.85)
                            slot.coverThumb:SetCover(coverPath, 0.56, snap.gameShort or "代练")
                            slot.ribbon:SetMode("cold", false)
                            setVis(slot.cardFooter, false)
                            slot.cardTitleLbl:SetFontColor(UITheme.PL.textSub)
                            slot.cardRewardLbl:SetFontColor(UITheme.PL.textDim)

                            if effStatus == "claimed_me" then
                                slot.stampOverlay:SetStamp(true, "✓ 已抢下", { 20, 152, 86 })
                            elseif effStatus == "snatched_npc" then
                                slot.stampOverlay:SetStamp(true, string.format("已被%s抢走", entry.snatchedBy or "同行"), { 216, 48, 60 })
                            else
                                slot.stampOverlay:SetStamp(true, "超时流单", { 128, 142, 166 })
                            end
                        end
                    end
                end
            end
        end

        if #msgs ~= lastScrollCount then
            lastScrollCount = #msgs
            pendingScrollFrames = 3
            if scroll.ScrollToBottom then
                scroll:ScrollToBottom()
            end
        end
    end

    function api.tickLive(dt)
        if pendingScrollFrames > 0 then
            pendingScrollFrames = pendingScrollFrames - 1
            if scroll.UpdateContentSize then scroll:UpdateContentSize() end
            if scroll.ScrollToBottom then scroll:ScrollToBottom() end
        end
        if #activeOrderRefs == 0 then return end
        tickSecAccum = tickSecAccum + (dt or 0)
        if tickSecAccum < 0.1 then return end
        tickSecAccum = 0
        local s = getStateFn and getStateFn()
        if not s then return end
        for _, item in ipairs(activeOrderRefs) do
            local offer = findOpenOffer(s, item.uid)
            if offer then
                updateOpenOrderSlotCountdown(item.slot, offer)
            end
        end
    end

    return api
end

return OrderGroupChatView
