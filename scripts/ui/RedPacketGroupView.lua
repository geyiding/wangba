-- ============================================================================
-- RedPacketGroupView: 企鹅 QQ · 大佬庆功红包雨群（仿真实手气红包体验）
--   * 群聊界面：橙红拼手气红包气泡（未拆鲜橙亮金 / 已拆或领完浅桃色）+ 群友刷屏感谢
--   * 拆包仪式：大红封面 + 可旋转金币圆形「抢」钮 (0.68s) -> 入账+手气最佳全员列表
--   * 周期联动：精力周期结束再点开时，底部明确显示「该群聊已解散」
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local RedPacketGroup = require("phase1/RedPacketGroup")
local Audio = require("core/AudioService")

local RedPacketGroupView = {}

local MAX_SLOTS = 16
local MAX_CLAIM_SLOTS = 10

local function setVis(w, show)
    if not w then return end
    local v = not not show
    w:SetVisible(v)
    w:SetStyle({ display = v and "flex" or "none" })
end

-- 圆形头像控件
local RpAvatarWidget = UI.Widget:Extend("RpGroupAvatarV1")
function RpAvatarWidget:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/portraits/npc_haoge.png"
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._goldRing = (props.goldRing == true)
    props.goldRing = nil
end
function RpAvatarWidget:SetAvatar(src, goldRing)
    if src and src ~= "" then self._src = UITheme.ResolvePath(src) end
    if goldRing ~= nil then self._goldRing = not not goldRing end
end
function RpAvatarWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local r = math.min(l.w, l.h) * 0.5
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, l.x + l.w * 0.5, l.y + l.h * 0.5, r)
    nvgFillColor(nvg, self._goldRing and nvgRGBA(255, 240, 200, 255) or nvgRGBA(224, 236, 255, 255))
    nvgFill(nvg)
    UITheme.DrawImageRounded(nvg, self._src, l.x + 1, l.y + 1, l.w - 2, l.h - 2, math.max(2, r - 1), 1.0, "contain")
    nvgRestore(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, l.x + l.w * 0.5, l.y + l.h * 0.5, r - 0.5)
    nvgStrokeWidth(nvg, self._goldRing and 1.5 or 1.0)
    nvgStrokeColor(nvg, self._goldRing and nvgRGBA(240, 178, 52, 250) or nvgRGBA(168, 196, 232, 210))
    nvgStroke(nvg)
end

-- 微信/QQ 群内拼手气红包气泡背景（含左侧小红包封皮图标 + 底白条）
local RedPacketCardBg = UI.Widget:Extend("RedPacketBubbleCardV1")
function RedPacketCardBg:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    props.position = "absolute"
    props.left = 0; props.top = 0; props.right = 0; props.bottom = 0
    UI.Widget.Init(self, props)
    self._opened = false
end
function RedPacketCardBg:SetOpened(opened)
    self._opened = not not opened
end
function RedPacketCardBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 12 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 9
    local footerH = 19

    -- 橙红主卡身
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, self._opened and nvgRGBA(248, 204, 152, 255) or nvgRGBA(248, 156, 46, 255))
    nvgFill(nvg)

    -- 底白署名栏
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, x, y + h - footerH, w, footerH, 0, 0, r, r)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 248))
    nvgFill(nvg)

    -- 左侧小红包封皮符号
    local ix, iy, iw, ih = x + 10, y + 9, 28, 36
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, ix, iy, iw, ih, 4)
    nvgFillColor(nvg, self._opened and nvgRGBA(224, 118, 96, 240) or nvgRGBA(218, 46, 38, 255))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, ix, iy + 11)
    nvgQuadTo(nvg, ix + iw * 0.5, iy + 18, ix + iw, iy + 11)
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, nvgRGBA(255, 222, 130, 235))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, ix + iw * 0.5, iy + 15, 4.8)
    nvgFillColor(nvg, nvgRGBA(255, 214, 92, 255))
    nvgFill(nvg)

    -- 卡片描边
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, self._opened and nvgRGBA(225, 185, 145, 215) or nvgRGBA(235, 130, 32, 235))
    nvgStroke(nvg)
end

-- 大红包拆包大红封面背景（顶部深红弧形盖 + 金丝描边）
local CoverBackdropWidget = UI.Widget:Extend("RedPacketCoverBgV1")
function CoverBackdropWidget:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    props.position = "absolute"
    props.left = 0; props.top = 0; props.right = 0; props.bottom = 0
    UI.Widget.Init(self, props)
end
function CoverBackdropWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 20 or l.h <= 20 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 16
    local flapY = y + h * 0.62

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(202, 46, 38, 255))
    nvgFill(nvg)

    -- 上半扇形红包盖（稍浅正红）
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, x, y, w, flapY - y, r, r, 0, 0)
    nvgFillColor(nvg, nvgRGBA(226, 62, 50, 255))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x, flapY - 12)
    nvgQuadTo(nvg, x + w * 0.5, flapY + 34, x + w, flapY - 12)
    nvgLineTo(nvg, x + w, y + r)
    nvgLineTo(nvg, x, y + r)
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(226, 62, 50, 255))
    nvgFill(nvg)

    -- 金线封口弧线
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + 2, flapY - 12)
    nvgQuadTo(nvg, x + w * 0.5, flapY + 35, x + w - 2, flapY - 12)
    nvgStrokeWidth(nvg, 2.0)
    nvgStrokeColor(nvg, nvgRGBA(248, 208, 122, 235))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.5)
    nvgStrokeColor(nvg, nvgRGBA(252, 212, 128, 180))
    nvgStroke(nvg)
end

-- 详情弹窗红色弧顶头部背景
local DetailHeaderBg = UI.Widget:Extend("RedPacketDetailHeaderV1")
function DetailHeaderBg:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    props.position = "absolute"
    props.left = 0; props.top = 0; props.right = 0; props.bottom = 0
    UI.Widget.Init(self, props)
end
function DetailHeaderBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 20 or l.h <= 20 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, x, y, w, h - 14, 14, 14, 0, 0)
    nvgFillColor(nvg, nvgRGBA(218, 56, 46, 255))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x, y + h - 14)
    nvgQuadTo(nvg, x + w * 0.5, y + h + 12, x + w, y + h - 14)
    nvgFillColor(nvg, nvgRGBA(218, 56, 46, 255))
    nvgFill(nvg)
end

-- 圆形金币「抢」按键（点击后水平绕 Y 轴 3D 旋转）
local GrabCoinWidget = UI.Widget:Extend("RedPacketGrabCoinV1")
function GrabCoinWidget:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._spinning = false
    self._spinT = 0
end
function GrabCoinWidget:SetSpinning(spinning, t)
    self._spinning = not not spinning
    self._spinT = t or 0
end
function GrabCoinWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local cx, cy = l.x + l.w * 0.5, l.y + l.h * 0.5
    local rad = math.min(l.w, l.h) * 0.46
    local sx = self._spinning and math.cos(self._spinT * 16.0) or 1.0
    if math.abs(sx) < 0.14 then sx = (sx >= 0) and 0.14 or -0.14 end

    -- 柔金外光环
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, rad + 6)
    nvgFillColor(nvg, nvgRGBA(255, 224, 128, self._spinning and 110 or 55))
    nvgFill(nvg)

    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)
    nvgScale(nvg, sx, 1.0)
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, rad)
    nvgFillColor(nvg, nvgRGBA(246, 206, 114, 255))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, 0, 0, rad - 4)
    nvgStrokeWidth(nvg, 1.5)
    nvgStrokeColor(nvg, nvgRGBA(224, 168, 58, 220))
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 28)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(136, 48, 12, 255))
    nvgText(nvg, 0, 1, "抢", nil)
    nvgRestore(nvg)
end

function RedPacketGroupView.Build(stateRef, callbacks)
    callbacks = callbacks or {}
    local refs = { slots = {}, claimSlots = {} }
    local overlayStage_ = "none" -- "none" | "cover" | "detail"
    local activePacketId_ = nil
    local spinning_ = false
    local spinElapsed_ = 0
    local pendingScrollBottomFrames_ = 0
    local lastMsgCount_ = 0

    local titleLbl = UI.Label {
        text = "大佬庆功红包群", fontSize = 12.5, fontWeight = "bold", color = UITheme.PL.text,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local statePillLbl = UI.Label {
        text = "抢包中", fontSize = 10, fontWeight = "bold", color = UITheme.PL.green, whiteSpace = "nowrap", flexShrink = 0,
    }
    local hdrRow = UI.Row {
        width = "100%", height = 28, paddingHorizontal = 2, alignItems = "center", gap = 4, flexShrink = 0,
        children = {
            UITheme.Button {
                text = "◀ 返回", variant = "light_slate", width = 64, height = 25, fontSize = 10.5, paddingHorizontal = 4,
                onClick = function() Audio.Play("wb_click"); if callbacks.onBack then callbacks.onBack() end end,
            },
            titleLbl,
            statePillLbl,
            UITheme.Button {
                text = "桌面", variant = "light_slate", width = 38, height = 25, fontSize = 10, paddingHorizontal = 2,
                onClick = function() Audio.Play("wb_click"); if callbacks.onHome then callbacks.onHome() end end,
            },
            UITheme.Button {
                text = "×", variant = "light_slate", width = 25, height = 25, fontSize = 14, paddingHorizontal = 0,
                onClick = function() Audio.Play("wb_click"); if callbacks.onClose then callbacks.onClose() end end,
            },
        },
    }

    -- 群公告/状态横幅
    refs.bannerAvatar = RpAvatarWidget { width = 26, height = 26, flexShrink = 0, goldRing = true }
    refs.bannerMainLbl = UI.Label {
        text = "豪哥爆出神装", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.darkText,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.bannerRoundLbl = UI.Label {
        text = "1/15轮", fontSize = 10.5, fontWeight = "bold", color = { 188, 96, 14, 255 }, whiteSpace = "nowrap", flexShrink = 0,
    }
    refs.bannerCard = UI.Panel {
        width = "100%", height = 34, paddingHorizontal = 8, gap = 6, flexShrink = 0,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "light_card_sel" },
            refs.bannerAvatar,
            refs.bannerMainLbl,
            refs.bannerRoundLbl,
        },
    }

    -- 消息流容器
    local msgNodes = {}
    for i = 1, MAX_SLOTS do
        local sysLbl = UI.Label {
            text = "", fontSize = 10, color = UITheme.PL.textSub, whiteSpace = "nowrap", overflow = "hidden",
        }
        local sysRow = UI.Panel {
            width = "100%", height = 22, justifyContent = "center", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UI.Panel {
                    height = 18, paddingHorizontal = 9, borderRadius = 9, justifyContent = "center", alignItems = "center",
                    backgroundColor = { 210, 218, 230, 175 },
                    children = { sysLbl },
                },
            },
        }

        -- 普通文本行（支持左侧群友与右侧自己）
        local txtAvL = RpAvatarWidget { width = 30, height = 30, flexShrink = 0 }
        local txtAvR = RpAvatarWidget { width = 30, height = 30, flexShrink = 0 }
        local txtBadge = UI.Label { text = "", fontSize = 8.5, fontWeight = "bold", color = UITheme.PL.blue, whiteSpace = "nowrap" }
        local txtSender = UI.Label { text = "", fontSize = 10, fontWeight = "bold", color = UITheme.PL.textSub, whiteSpace = "nowrap" }
        local txtBody = UI.Label { text = "", fontSize = 11.5, color = UITheme.PL.text, lineHeight = 1.32, width = "100%", whiteSpace = "normal" }
        local txtBubble = UI.Panel {
            width = "100%", paddingHorizontal = 9, paddingVertical = 6,
            borderRadius = 8, backgroundColor = UITheme.PL.bubbleOtherBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
            children = { txtBody },
        }
        local txtRow = UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "flex-start", gap = 6, flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                txtAvL,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { gap = 4, alignItems = "center", children = { txtBadge, txtSender } },
                        txtBubble,
                    },
                },
                txtAvR,
            },
        }

        -- 大佬发出的真实拼手气红包气泡行
        local pktAv = RpAvatarWidget { width = 32, height = 32, flexShrink = 0, goldRing = true }
        local pktSender = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.PL.textSub, whiteSpace = "nowrap" }
        local pktBg = RedPacketCardBg {}
        local pktBless = UI.Label {
            text = "恭喜发财，大吉大利", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.white,
            width = "100%", whiteSpace = "nowrap", overflow = "hidden",
        }
        local pktStatus = UI.Label {
            text = "点击领取红包", fontSize = 10, color = { 255, 244, 214, 240 },
            width = "100%", whiteSpace = "nowrap", overflow = "hidden",
        }
        local pktFootLbl = UI.Label {
            text = "QQ庆功红包", fontSize = 9.5, color = { 130, 138, 152, 235 },
            flexGrow = 1, flexBasis = 0, whiteSpace = "nowrap",
        }
        local pktTimeLbl = UI.Label { text = "18:00", fontSize = 9.5, color = { 150, 158, 170, 220 }, whiteSpace = "nowrap" }

        local pktSlot = { boundPktId = nil }
        local pktCard = UI.Panel {
            width = 216, height = 74, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
            flexDirection = "column", justifyContent = "space-between",
            children = {
                pktBg,
                UI.Panel {
                    width = "100%", height = 54, paddingLeft = 46, paddingRight = 10, paddingTop = 10, gap = 2,
                    flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = { pktBless, pktStatus },
                },
                UI.Row {
                    width = "100%", height = 19, paddingHorizontal = 10, alignItems = "center",
                    children = { pktFootLbl, pktTimeLbl },
                },
            },
            onClick = function()
                if not pktSlot.boundPktId then return end
                local sNow = stateRef and stateRef()
                local pkt = sNow and RedPacketGroup.GetPacket(sNow, pktSlot.boundPktId)
                if not pkt then return end
                Audio.Play("wb_click")
                activePacketId_ = pkt.id
                spinning_ = false
                spinElapsed_ = 0
                if pkt.status == "open" and (sNow.p1.redPacketGroup.status == "active") then
                    overlayStage_ = "cover"
                else
                    overlayStage_ = "detail"
                end
                RedPacketGroupView.Refresh()
            end,
        }
        local pktRow = UI.Panel {
            width = "100%", flexDirection = "row", alignItems = "flex-start", gap = 6, flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                pktAv,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3,
                    children = { pktSender, pktCard },
                },
            },
        }

        local slotWrap = UI.Panel {
            width = "100%", flexDirection = "column", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { sysRow, txtRow, pktRow },
        }
        setVis(slotWrap, false)
        pktSlot.wrap = slotWrap
        pktSlot.sysRow = sysRow; pktSlot.sysLbl = sysLbl
        pktSlot.txtRow = txtRow; pktSlot.txtAvL = txtAvL; pktSlot.txtAvR = txtAvR
        pktSlot.txtBadge = txtBadge; pktSlot.txtSender = txtSender; pktSlot.txtBody = txtBody; pktSlot.txtBubble = txtBubble
        pktSlot.pktRow = pktRow; pktSlot.pktAv = pktAv; pktSlot.pktSender = pktSender
        pktSlot.pktBg = pktBg; pktSlot.pktBless = pktBless; pktSlot.pktStatus = pktStatus; pktSlot.pktTimeLbl = pktTimeLbl
        refs.slots[i] = pktSlot
        msgNodes[i] = slotWrap
    end

    local feedScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        paddingHorizontal = 2, paddingVertical = 4, gap = 7,
        children = msgNodes,
    }

    -- 底部操作栏（感谢老板 / 群已解散提示）
    refs.thanksBtn = UITheme.Button {
        text = "谢谢老板！", variant = "gold", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12,
        onClick = function()
            local sNow = stateRef and stateRef()
            local rng = callbacks.getRng and callbacks.getRng()
            if sNow and RedPacketGroup.SendThanks(sNow, rng) then
                RedPacketGroupView.Refresh()
                if callbacks.onAction then callbacks.onAction() end
            end
        end,
    }
    refs.openLatestBtn = UITheme.Button {
        text = "抢最新包", variant = "cyan", width = 96, height = 34, fontSize = 11.5,
        onClick = function()
            local sNow = stateRef and stateRef()
            local rp = sNow and RedPacketGroup.Ensure(sNow)
            if not rp then return end
            local targetPkt = nil
            for idx = #rp.packets, 1, -1 do
                if rp.packets[idx].status == "open" then targetPkt = rp.packets[idx]; break end
            end
            targetPkt = targetPkt or rp.packets[#rp.packets]
            if not targetPkt then
                State.Toast("暂无红包可看")
                return
            end
            Audio.Play("wb_click")
            activePacketId_ = targetPkt.id
            spinning_ = false
            spinElapsed_ = 0
            overlayStage_ = (targetPkt.status == "open" and rp.status == "active") and "cover" or "detail"
            RedPacketGroupView.Refresh()
        end,
    }
    refs.activeFootRow = UI.Row {
        width = "100%", height = 34, gap = 6, flexShrink = 0,
        children = { refs.thanksBtn, refs.openLatestBtn },
    }
    refs.dissolvedFootBar = UI.Panel {
        width = "100%", height = 34, flexShrink = 0, borderRadius = 8,
        backgroundColor = { 214, 220, 232, 230 }, justifyContent = "center", alignItems = "center",
        children = {
            UI.Label { text = "当前周期已结束 · 该群聊已解散", fontSize = 11.5, fontWeight = "bold", color = UITheme.PL.textSub, whiteSpace = "nowrap" },
        },
    }

    -- -----------------------------------------------------------------------
    -- 弹窗 1：大红包封皮 + 旋转金币「抢」按钮
    -- -----------------------------------------------------------------------
    refs.covAvatar = RpAvatarWidget { width = 52, height = 52, goldRing = true }
    refs.covSenderLbl = UI.Label { text = "豪哥 的红包", fontSize = 13.5, fontWeight = "bold", color = { 255, 228, 172, 255 }, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.covBlessLbl = UI.Label { text = "恭喜发财，大吉大利", fontSize = 13.5, fontWeight = "bold", color = { 255, 214, 128, 255 }, width = "100%", textAlign = "center", whiteSpace = "normal" }
    refs.covGrabCoin = GrabCoinWidget {
        width = 76, height = 76,
        onClick = function()
            if spinning_ then return end
            local sNow = stateRef and stateRef()
            local rp = sNow and RedPacketGroup.Ensure(sNow)
            local pkt = sNow and activePacketId_ and RedPacketGroup.GetPacket(sNow, activePacketId_)
            if not pkt or pkt.status ~= "open" or not rp or rp.status ~= "active" then
                overlayStage_ = "detail"
                RedPacketGroupView.Refresh()
                return
            end
            Audio.Play("wb_click")
            spinning_ = true
            spinElapsed_ = 0
            refs.covGrabCoin:SetSpinning(true, 0)
        end,
    }
    local coverModal = UI.Panel {
        width = 248, height = 326, paddingHorizontal = 16, paddingTop = 26, paddingBottom = 16,
        flexDirection = "column", alignItems = "center", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            CoverBackdropWidget {},
            UI.Column {
                width = "100%", alignItems = "center", gap = 8,
                children = { refs.covAvatar, refs.covSenderLbl, refs.covBlessLbl },
            },
            UI.Column {
                width = "100%", alignItems = "center", gap = 10,
                children = {
                    refs.covGrabCoin,
                    UITheme.Button {
                        text = "×", variant = "light_slate", width = 34, height = 28, fontSize = 14, paddingHorizontal = 0,
                        onClick = function() spinning_ = false; overlayStage_ = "none"; RedPacketGroupView.Refresh() end,
                    },
                },
            },
        },
    }

    -- -----------------------------------------------------------------------
    -- 弹窗 2：拆包入账 & 手气最佳详情页
    -- -----------------------------------------------------------------------
    refs.detAvatar = RpAvatarWidget { width = 38, height = 38, goldRing = true }
    refs.detTitleLbl = UI.Label { text = "豪哥 的庆功红包", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" }
    refs.detAmtLbl = UI.Label { text = "¥48", fontSize = 30, fontWeight = "bold", color = { 214, 146, 22, 255 }, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.detSubLbl = UI.Label { text = "已存入随身现金，可直接花用", fontSize = 10.5, color = UITheme.PL.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.detSummaryLbl = UI.Label { text = "共 8 个红包 · 总金额 ¥320", fontSize = 10.5, fontWeight = "bold", color = UITheme.PL.textSub, width = "100%", whiteSpace = "nowrap" }

    local claimRows = {}
    for ci = 1, MAX_CLAIM_SLOTS do
        local av = RpAvatarWidget { width = 28, height = 28, flexShrink = 0 }
        local nm = UI.Label { text = "", fontSize = 11, fontWeight = "bold", color = UITheme.PL.text, whiteSpace = "nowrap" }
        local tm = UI.Label { text = "", fontSize = 9.5, color = UITheme.PL.textSub, whiteSpace = "nowrap" }
        local am = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.PL.text, whiteSpace = "nowrap" }
        local best = UI.Label { text = "手气最佳", fontSize = 9.5, fontWeight = "bold", color = { 218, 138, 18, 255 }, whiteSpace = "nowrap" }
        local row = UI.Panel {
            width = "100%", height = 38, paddingHorizontal = 6, gap = 7, flexShrink = 0,
            flexDirection = "row", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "light_card" },
                av,
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1, children = { nm, tm } },
                UI.Column { alignItems = "flex-end", gap = 1, flexShrink = 0, children = { am, best } },
            },
        }
        setVis(row, false)
        refs.claimSlots[ci] = { row = row, av = av, nm = nm, tm = tm, am = am, best = best }
        claimRows[ci] = row
    end

    local detailModal = UI.Panel {
        width = 284, height = 430, flexDirection = "column", borderWidth = 0,
        borderRadius = 14, backgroundColor = { 248, 250, 254, 255 }, overflow = "hidden",
        onClick = function() end,
        children = {
            UI.Panel {
                width = "100%", height = 66, paddingHorizontal = 10, paddingTop = 8,
                flexDirection = "row", alignItems = "center", gap = 8, flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    DetailHeaderBg {},
                    refs.detAvatar,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, children = { refs.detTitleLbl } },
                    UITheme.Button {
                        text = "×", variant = "light_slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
                        onClick = function() overlayStage_ = "none"; RedPacketGroupView.Refresh() end,
                    },
                },
            },
            UI.Column {
                width = "100%", paddingHorizontal = 12, paddingVertical = 8, gap = 2, flexShrink = 0,
                children = { refs.detAmtLbl, refs.detSubLbl },
            },
            UI.Panel { width = "100%", height = 1, backgroundColor = { 222, 228, 238, 255 } },
            UI.Panel {
                width = "100%", paddingHorizontal = 12, paddingVertical = 5, flexShrink = 0,
                borderWidth = 0, backgroundColor = { 240, 243, 248, 255 },
                children = { refs.detSummaryLbl },
            },
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                paddingHorizontal = 8, paddingVertical = 6, gap = 5,
                children = claimRows,
            },
            UI.Panel {
                width = "100%", paddingHorizontal = 12, paddingVertical = 8, flexShrink = 0,
                children = {
                    UITheme.Button {
                        text = "收下", variant = "gold", width = "100%", height = 34, fontSize = 12.5,
                        onClick = function() overlayStage_ = "none"; RedPacketGroupView.Refresh() end,
                    },
                },
            },
        },
    }

    local popupBackdrop = UI.Panel {
        position = "absolute", left = 0, top = 0, right = 0, bottom = 0,
        zIndex = 20, backgroundColor = { 8, 12, 24, 175 },
        justifyContent = "center", alignItems = "center",
        onClick = function()
            if spinning_ then return end
            overlayStage_ = "none"
            RedPacketGroupView.Refresh()
        end,
        children = { coverModal, detailModal },
    }
    setVis(popupBackdrop, false)

    local root = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0,
        flexDirection = "column", gap = 5, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            hdrRow,
            refs.bannerCard,
            feedScroll,
            refs.activeFootRow,
            refs.dissolvedFootBar,
            popupBackdrop,
        },
    }

    local function completeSpinClaim()
        local sNow = stateRef and stateRef()
        local rng = callbacks.getRng and callbacks.getRng()
        if sNow and activePacketId_ then
            RedPacketGroup.ClaimPacket(sNow, activePacketId_, rng)
        end
        spinning_ = false
        spinElapsed_ = 0
        if refs.covGrabCoin then refs.covGrabCoin:SetSpinning(false, 0) end
        overlayStage_ = "detail"
        RedPacketGroupView.Refresh()
        if callbacks.onAction then callbacks.onAction() end
    end

    function RedPacketGroupView.TickLive(dt)
        if pendingScrollBottomFrames_ > 0 and feedScroll then
            if feedScroll.UpdateContentSize then feedScroll:UpdateContentSize() end
            if feedScroll.ScrollToBottom then feedScroll:ScrollToBottom() end
            pendingScrollBottomFrames_ = pendingScrollBottomFrames_ - 1
        end
        if not spinning_ then return end
        spinElapsed_ = spinElapsed_ + math.min(math.max(dt or 0, 0), 0.05)
        if refs.covGrabCoin then refs.covGrabCoin:SetSpinning(true, spinElapsed_) end
        if spinElapsed_ >= 0.68 then
            completeSpinClaim()
        end
    end

    function RedPacketGroupView.ScrollToBottom()
        pendingScrollBottomFrames_ = 5
    end

    function RedPacketGroupView.OpenPacketModal(pktId, stage)
        activePacketId_ = pktId
        spinning_ = false
        spinElapsed_ = 0
        overlayStage_ = stage or "cover"
        RedPacketGroupView.Refresh()
    end

    function RedPacketGroupView.Refresh()
        local sNow = stateRef and stateRef()
        if not sNow or not sNow.p1 then return end
        local rp = RedPacketGroup.Ensure(sNow)
        if not rp then return end
        local dissolved = (rp.status == "dissolved")

        titleLbl:SetText(rp.groupName or "大佬庆功红包群")
        statePillLbl:SetText(dissolved and "已解散" or string.format("%d人", rp.memberCount or 46))
        statePillLbl:SetFontColor(dissolved and UITheme.C.red or UITheme.PL.green)
        refs.bannerAvatar:SetAvatar(rp.bossAvatar, true)
        refs.bannerMainLbl:SetText(dissolved and "上个周期结束，群聊已自动解散"
            or string.format("%s爆出【%s】发包庆功", rp.bossName or "大佬", rp.bossDropItem or "神装"))
        refs.bannerRoundLbl:SetText(dissolved and "已结束"
            or string.format("%d/%d轮", rp.sentRounds or 0, rp.totalRounds or 12))

        local msgs = rp.messages or {}
        if #msgs ~= lastMsgCount_ then
            lastMsgCount_ = #msgs
            pendingScrollBottomFrames_ = math.max(pendingScrollBottomFrames_, 4)
        end
        local startIdx = math.max(1, #msgs - MAX_SLOTS + 1)
        for i = 1, MAX_SLOTS do
            local sl = refs.slots[i]
            local m = msgs[startIdx + i - 1]
            if not m then
                sl.boundPktId = nil
                setVis(sl.wrap, false)
            else
                setVis(sl.wrap, true)
                setVis(sl.sysRow, m.kind == "sys")
                setVis(sl.txtRow, m.kind == "text")
                setVis(sl.pktRow, m.kind == "packet")
                if m.kind == "sys" then
                    sl.sysLbl:SetText(m.text or "")
                elseif m.kind == "text" then
                    local isMe = (m.from == "me")
                    setVis(sl.txtAvL, not isMe)
                    setVis(sl.txtAvR, isMe)
                    if isMe then
                        sl.txtAvR:SetAvatar(m.avatar, false)
                        sl.txtBubble:SetStyle({ backgroundColor = UITheme.PL.bubbleMeBg, borderWidth = 0 })
                        sl.txtBody:SetFontColor(UITheme.PL.white)
                    else
                        sl.txtAvL:SetAvatar(m.avatar, m.from == "boss")
                        sl.txtBubble:SetStyle({ backgroundColor = UITheme.PL.bubbleOtherBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder })
                        sl.txtBody:SetFontColor(UITheme.PL.text)
                    end
                    sl.txtBadge:SetText("[" .. (m.roleBadge or "群友") .. "]")
                    sl.txtBadge:SetFontColor(m.from == "boss" and UITheme.PL.amber or (isMe and UITheme.PL.green or UITheme.PL.blue))
                    sl.txtSender:SetText(m.sender or "群友")
                    sl.txtBody:SetText(m.text or "")
                elseif m.kind == "packet" then
                    local pkt = RedPacketGroup.GetPacket(sNow, m.packetId)
                    sl.boundPktId = m.packetId
                    sl.pktAv:SetAvatar(m.avatar, true)
                    sl.pktSender:SetText((m.sender or "大佬") .. " · 发出第" .. (pkt and pkt.round or 1) .. "轮红包")
                    local opened = (not pkt) or (pkt.status ~= "open") or dissolved
                    sl.pktBg:SetOpened(opened)
                    sl.pktBless:SetText((pkt and pkt.blessing) or "恭喜发财，大吉大利")
                    if pkt and pkt.claimedByPlayer then
                        sl.pktStatus:SetText(string.format("已领取 ¥%d · 点看手气最佳", pkt.playerAmount or 0))
                    elseif dissolved or (pkt and pkt.status == "empty") then
                        sl.pktStatus:SetText("已被领完 · 点看手气排行")
                    else
                        sl.pktStatus:SetText("点击抢手气红包 (¥5~¥100)")
                    end
                    sl.pktTimeLbl:SetText(m.timeStr or "18:00")
                end
            end
        end

        setVis(refs.activeFootRow, not dissolved)
        setVis(refs.dissolvedFootBar, dissolved)

        local pkt = activePacketId_ and RedPacketGroup.GetPacket(sNow, activePacketId_) or nil
        if overlayStage_ == "none" or not pkt then
            setVis(popupBackdrop, false)
        else
            setVis(popupBackdrop, true)
            setVis(coverModal, overlayStage_ == "cover")
            setVis(detailModal, overlayStage_ == "detail")
            if overlayStage_ == "cover" then
                refs.covAvatar:SetAvatar(pkt.bossAvatar, true)
                refs.covSenderLbl:SetText((pkt.bossName or "大佬") .. " 的庆功红包")
                refs.covBlessLbl:SetText(pkt.blessing or "大红暴富，人人有份！")
                if not spinning_ then
                    refs.covGrabCoin:SetSpinning(false, 0)
                end
            elseif overlayStage_ == "detail" then
                refs.detAvatar:SetAvatar(pkt.bossAvatar, true)
                refs.detTitleLbl:SetText((pkt.bossName or "大佬") .. " 的庆功红包")
                if pkt.claimedByPlayer then
                    refs.detAmtLbl:SetText(string.format("¥%d", pkt.playerAmount or 0))
                    refs.detAmtLbl:SetFontColor({ 214, 146, 22, 255 })
                    refs.detSubLbl:SetText("恭喜抢到红包！已存入随身现金")
                else
                    refs.detAmtLbl:SetText("手慢了")
                    refs.detAmtLbl:SetFontColor(UITheme.PL.textSub)
                    refs.detSubLbl:SetText("手快有手慢无 · 本包已被领完")
                end
                local claims = pkt.claims or {}
                refs.detSummaryLbl:SetText(string.format("共 %d 个红包 · 总额 ¥%d · 手气最佳:%s",
                    pkt.totalCount or #claims, pkt.totalAmount or 0, pkt.luckiestName or "待揭晓"))
                for ci = 1, MAX_CLAIM_SLOTS do
                    local c = claims[ci]
                    local cs = refs.claimSlots[ci]
                    if c then
                        setVis(cs.row, true)
                        cs.av:SetAvatar(c.avatar, c.isBest)
                        cs.nm:SetText(c.name or "群友")
                        cs.nm:SetFontColor(c.isMe and UITheme.PL.green or UITheme.PL.text)
                        cs.tm:SetText(c.timeStr or "18:00")
                        cs.am:SetText(string.format("¥%d", c.amount or 0))
                        setVis(cs.best, c.isBest == true)
                    else
                        setVis(cs.row, false)
                    end
                end
            end
        end
    end

    return {
        view = root,
        refresh = RedPacketGroupView.Refresh,
        tickLive = RedPacketGroupView.TickLive,
        scrollToBottom = RedPacketGroupView.ScrollToBottom,
        openPacketModal = RedPacketGroupView.OpenPacketModal,
        closePopup = function() spinning_ = false; overlayStage_ = "none"; RedPacketGroupView.Refresh() end,
    }
end

return RedPacketGroupView
