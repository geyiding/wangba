-- ============================================================================
-- PhoneModal: 真实智能手机实体交互框 + 微信多轮真对话 + 妈视频报平安真模拟通话
--   * 彻底取消“无限点赞”刷好感水玩法；改为每日有限次数真对话 + 实用人脉增益
--   * 支持 3 视图：联系人列表 ("list") / 多轮对话 ("chat") / 真实模拟视频通话 ("videocall")
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Npcs = require("config/Npcs")
local Origins = require("config/Origins")
local Clock = require("core/Clock")
local Market = require("phase1/Market")
local Needs = require("phase1/Needs")
local State = require("core/State")
local Audio = require("core/AudioService")

local PhoneModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local viewMode_ = "list" -- "list" | "chat" | "videocall"
local selectedNpcId_ = "mom"
local pickingTopic_ = false
local activeCustomIn_ = nil
local activeCustomOut_ = nil

local vcActive_ = false
local vcElapsed_ = 0
local vcResponded_ = false
local vcReplyMom_ = ""
local vcReplyMe_ = ""

local refs = {
    listView = nil,
    chatView = nil,
    videoView = nil,
    contactRows = {},
    chatTitle = nil,
    chatTrust = nil,
    chatAvatar = nil,
    chatRole = nil,
    bubbleIn = nil,
    bubbleOut = nil,
    topicBox = nil,
    topicBtns = {},
    btnRow = nil,
    btnPrimary = nil,
    btnSecondary = nil,

    vcMomStage = nil,
    vcPipStage = nil,
    vcTimeLbl = nil,
    vcSubLbl = nil,
    vcReplyBox = nil,
    vcChoiceBtns = {},
    vcDoneNote = nil,
}

local function setVis(w, v)
    if not w then return end
    w:SetVisible(v)
    w:SetStyle({ display = v and "flex" or "none" })
end

local function ensureDailyRec(s, nid)
    if not s or not s.p1 then return {} end
    s.p1.npcDaily = s.p1.npcDaily or {}
    local rec = s.p1.npcDaily[nid]
    if not rec then
        rec = { chatDay = 0, actDay = 0, videoDay = 0 }
        s.p1.npcDaily[nid] = rec
    end
    return rec
end

-- ---------------------------------------------------------------------------
-- 1. NanoVG 仿真智能手机机身外框
-- ---------------------------------------------------------------------------
local PhoneChassisBg = UI.Widget:Extend("PhoneChassisBg")
function PhoneChassisBg:Init(props)
    props = props or {}
    local getState = props.getState
    props.getState = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.getState = getState
end
function PhoneChassisBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 20 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 28

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 3, y - 3, w + 6, h + 6, r + 3)
    nvgFillColor(nvg, nvgRGBA(2, 6, 18, 175))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + w, y + h,
        nvgRGBA(68, 84, 118, 255), nvgRGBA(28, 36, 56, 255)))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.8, y + 0.8, w - 1.6, h - 1.6, r - 0.5)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(135, 195, 255, 165))
    nvgStroke(nvg)

    local sx, sy, sw, sh = x + 6, y + 6, w - 12, h - 12
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, r - 5)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + sh,
        nvgRGBA(14, 20, 36, 252), nvgRGBA(9, 13, 24, 254)))
    nvgFill(nvg)

    local nw, nh = 86, 17
    local nx, ny = x + (w - nw) * 0.5, sy + 7
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, nx, ny, nw, nh, 8.5)
    nvgFillColor(nvg, nvgRGBA(4, 6, 12, 255))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, nx + nw - 15, ny + nh * 0.5, 3.6)
    nvgFillColor(nvg, nvgRGBA(24, 48, 92, 255))
    nvgFill(nvg)

    local s = self.getState and self.getState()
    local clk = s and Clock.FormatTime(s.minute or 0) or "18:30"
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 10.5)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(236, 244, 255, 245))
    nvgText(nvg, sx + 16, ny + nh * 0.5 + 0.5, clk)

    local rx = sx + sw - 16
    local cy = ny + nh * 0.5
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 18, cy - 5, 16, 10, 2)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, nvgRGBA(225, 238, 255, 225))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 16, cy - 3, 10.5, 6, 1)
    nvgFillColor(nvg, nvgRGBA(96, 238, 168, 245))
    nvgFill(nvg)
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(225, 238, 255, 235))
    nvgText(nvg, rx - 22, cy + 0.5, "5G")

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + (w - 104) * 0.5, y + h - 14, 104, 4, 2)
    nvgFillColor(nvg, nvgRGBA(215, 228, 250, 175))
    nvgFill(nvg)
end

local PhoneAvatar = UI.Widget:Extend("PhoneAvatarWidget")
function PhoneAvatar:Init(props)
    props = props or {}
    local src = props.src or ""
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
end
function PhoneAvatar:SetSource(src)
    self._src = UITheme.ResolvePath(src or "")
end
function PhoneAvatar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, 1.0, "cover")
    nvgRestore(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, 6)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, nvgRGBA(255, 206, 98, 175))
    nvgStroke(nvg)
end

-- 视频通话主画面 & 右上画中画自拍框
local VideoFrameWidget = UI.Widget:Extend("PhoneVideoFrameWidget")
function VideoFrameWidget:Init(props)
    props = props or {}
    local src = props.src or ""
    local r = props.radius or 10
    local warm = props.warmTint
    props.src = nil
    props.radius = nil
    props.warmTint = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._r = r
    self._warm = warm
end
function VideoFrameWidget:SetSource(src)
    self._src = UITheme.ResolvePath(src or "")
end
function VideoFrameWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 6 or l.h <= 6 then return end
    local x, y, w, h, r = l.x, l.y, l.w, l.h, self._r
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgIntersectScissor(nvg, x, y, w, h)
    UITheme.DrawImageFit(nvg, self._src, x, y, w, h, 1.0, "cover")
    if self._warm then
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(255, 198, 128, 22), nvgRGBA(16, 12, 8, 118)))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, r)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(135, 225, 255, 175))
    nvgStroke(nvg)
end

-- ---------------------------------------------------------------------------
-- 2. 联系人动态消息文案
-- ---------------------------------------------------------------------------
local function getContactPreviewAndDialog(s, nid)
    local p1 = s and s.p1 or {}
    local bestK, bestP = Market.GetBestCurrency(s)
    local bestName = Market.GetCurrencyName(bestK)

    if nid == "mom" then
        if (p1.totalSentMom or 0) > 0 then
            return "钱妈收到了，自己按时吃饭别熬太晚",
                "「钱妈收到啦，你自己在外头别舍不得买热饭吃，夜里凉盖好外套！」",
                "「妈你放心，我这阵子手头正顺，少操心早点睡！」"
        end
        return "在外面吃好没？得空打个视频给妈看眼",
            "「孩子，这几天降温了，在外面住得习惯吗？别总光啃泡面，按时吃点热饭。」",
            "「妈我挺好的，这就给你打个视频报个平安！」"
    elseif nid == "abiao" then
        return string.format("今日%s高收 ¥%.2f/万", bestName, bestP),
            string.format("「兄弟，今儿【%s】紧俏，收金 ¥%.2f/万！满 0.5 万点「去出金」找我秒结。」", bestName, bestP),
            string.format("「彪哥实在！我盯着 %s 多刷几趟就找你出货。」", bestName)
    elseif nid == "laowang" then
        if (s.chapter or 0) >= 4 or (s.pandian and s.pandian.unlocked) then
            return "极速网吧28台机器我想脱手了，来聊聊？",
                "「老弟，我这腰扛不住了。28台机子我想一口价盘出去，有兴趣直接跟我谈！」",
                "「王哥开个实诚价，这片客人我都熟！」"
        end
        return "店里机子还顺手吧？包夜走卡划算",
            "「小伙子手脚挺勤快啊，好好干！将来攒够本金老哥有些生意经跟你说。」",
            "「谢王哥关照！我正稳步攒钱呢！」"
    elseif nid == "xiaoliu" then
        return "后半夜机子卡顿跟我说，给你清后台提速",
            "「哥们，有哪台机子帧率波动或者网口虚接直接微信喊我，给你切一条专线！」",
            "「太谢了小刘！正缺稳定流畅不掉帧！」"
    elseif nid == "laoli" then
        return "教你省钱套路：淘闲鱼外设先领我内购券",
            "「小老弟，省钱记住了：晚上包夜走卡省一半，手头有闲钱买外设前先找我拿85折券。」",
            "「稳的李哥，淘外设肯定提前喊你！」"
    elseif nid == "qiangge" then
        return "缺急钱来工作室顶班 ¥120/天",
            "「小伙子听说你多开手速溜？平时自己肝注意分屏防封，真缺本金再找我。」",
            "「明白强哥，我就自己稳稳攒！」"
    elseif nid == "bosslady" then
        return "高心情《比心连麦》多给大红包",
            "「小帅哥，只要心情稳住45以上，我给你塞高打赏老板连麦名单里！」",
            "「没问题姐，语音状态在线随时接单！」"
    end
    return "最近搬砖手气如何？", "「最近搬砖还顺不？」", "「还行，正在肝呢！」"
end

local function refreshVideoCallView(s)
    local orig = Origins.Get(s and s.originId)
    local pSrc = (orig and orig.portrait) or "portraits/avatar_street.png"
    if not pSrc:find("ui_hd/") then pSrc = "ui_hd/" .. pSrc end
    refs.vcMomStage:SetSource("Textures/ui_hd/portraits/npc_mom.png")
    refs.vcPipStage:SetSource("Textures/" .. pSrc)

    local mins = math.floor(vcElapsed_ / 60)
    local secs = math.floor(vcElapsed_ % 60)
    refs.vcTimeLbl:SetText(string.format("● 视频通话中 · %02d:%02d", mins, secs))

    if vcResponded_ then
        refs.vcSubLbl:SetText(string.format("你：%s\n妈：%s", vcReplyMe_, vcReplyMom_))
        setVis(refs.vcReplyBox, false)
        setVis(refs.vcDoneNote, true)
    else
        refs.vcSubLbl:SetText("妈：" .. Npcs.MOM_VIDEO_SCRIPT.opener)
        setVis(refs.vcReplyBox, true)
        setVis(refs.vcDoneNote, false)
    end
end

function PhoneModal.StartMomVideoCall()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return false end
    local rec = ensureDailyRec(s, "mom")
    if rec.videoDay == s.day then
        State.Toast("今天已经跟妈妈视频报过平安啦，别太打扰她休息")
        return false
    end
    vcActive_ = true
    vcElapsed_ = 1.0
    vcResponded_ = false
    vcReplyMom_ = ""
    vcReplyMe_ = ""
    viewMode_ = "videocall"
    Audio.Play("wb_phone")
    PhoneModal.Refresh()
    return true
end

function PhoneModal.FinishMomVideoCall()
    local s = stateRef and stateRef()
    vcActive_ = false
    if s and s.phase == 1 then
        local rec = ensureDailyRec(s, "mom")
        if rec.videoDay ~= s.day then
            rec.videoDay = s.day
            s.npcs.mom.trust = State.Clamp((s.npcs.mom.trust or 50) + 5)
            Needs.ApplyFx(s, { mo = 8 })
            Audio.Play("wb_click")
            State.Float("视频报平安 心情+8", "green")
            State.Toast("挂断妈妈的视频通话，心里踏实又暖洋洋的（心情+8，好感+5）")
            State.Bump(s)
            if callbacksRef.onAction then callbacksRef.onAction() end
        end
    end
    viewMode_ = "chat"
    PhoneModal.Refresh()
end

function PhoneModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    callbacksRef = callbacks or {}

    local titleListLbl = UI.Label {
        text = "微信 · 联系人", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap",
    }
    local closeListBtn = UITheme.Button {
        text = "×", variant = "slate", accent = "cyan", width = 28, height = 28, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
    }

    local rowNodes = {}
    for _, nid in ipairs(Npcs.ORDER or {}) do
        local cfg = Npcs.Get(nid)
        local avatar = PhoneAvatar { src = "Textures/ui_hd/" .. cfg.portrait, width = 46, height = 46, flexShrink = 0 }
        local dot = UITheme.RedDot { right = -3, top = -3 }
        local avatarWrap = UI.Panel {
            width = 46, height = 46, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible", flexShrink = 0,
            children = { avatar, dot },
        }
        local nameLbl = UI.Label { text = cfg.name, fontSize = 13, fontWeight = "bold", color = UITheme.C.text, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local trustLbl = UI.Label { text = "好感15", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        local roleLbl = UI.Label { text = cfg.role, fontSize = 9.5, color = UITheme.C.amber, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local previewLbl = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }

        local row = UI.Panel {
            width = "100%", height = 58, paddingHorizontal = 8, paddingVertical = 5, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                avatarWrap,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1, justifyContent = "center",
                    children = {
                        UI.Row { width = "100%", alignItems = "center", justifyContent = "space-between", gap = 4, children = { nameLbl, trustLbl } },
                        roleLbl,
                        previewLbl,
                    },
                },
            },
            onClick = function()
                Audio.Play("wb_click")
                selectedNpcId_ = nid
                pickingTopic_ = false
                activeCustomIn_ = nil
                activeCustomOut_ = nil
                local s = stateRef and stateRef()
                if s and s.npcs and s.npcs[nid] then s.npcs[nid].unread = false end
                viewMode_ = "chat"
                PhoneModal.Refresh()
            end,
        }
        refs.contactRows[nid] = { row = row, avatar = avatar, dot = dot, trustLbl = trustLbl, previewLbl = previewLbl }
        rowNodes[#rowNodes + 1] = row
    end

    refs.listView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 6,
        children = {
            UI.Row {
                width = "100%", height = 30, alignItems = "center", gap = 6, paddingHorizontal = 4,
                children = {
                    UITheme.HDImage { src = "Textures/ui_hd/icons/phone.png", width = 18, height = 18 },
                    titleListLbl,
                    closeListBtn,
                },
            },
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                children = { UI.Column { width = "100%", gap = 5, children = rowNodes } },
            },
        },
    }

    -- 聊天对话子界面
    refs.chatTitle = UI.Label { text = "老家妈妈", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.chatTrust = UI.Label { text = "好感50", fontSize = 11, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.chatAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_mom.png", width = 48, height = 48, flexShrink = 0 }
    refs.chatRole = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.28 }
    refs.bubbleIn = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.36 }
    refs.bubbleOut = UI.Label { text = "", fontSize = 11.5, color = { 218, 255, 232, 255 }, width = "100%", whiteSpace = "normal", lineHeight = 1.36 }

    for ti = 1, 2 do
        local idx = ti
        refs.topicBtns[idx] = UITheme.Button {
            text = "话题" .. idx, variant = (idx == 1) and "cyan" or "gold", width = "100%", height = 32, fontSize = 11, paddingHorizontal = 6,
            onClick = function()
                local s = stateRef and stateRef()
                if not s then return end
                local script = Npcs.PHONE_CHATS and Npcs.PHONE_CHATS[selectedNpcId_]
                local ch = script and script.choices and script.choices[idx]
                if not ch then return end
                local rec = ensureDailyRec(s, selectedNpcId_)
                if rec.chatDay == s.day then
                    pickingTopic_ = false
                    PhoneModal.Refresh()
                    return
                end
                rec.chatDay = s.day
                if s.npcs[selectedNpcId_] then
                    s.npcs[selectedNpcId_].trust = State.Clamp((s.npcs[selectedNpcId_].trust or 10) + (ch.trustDelta or 4))
                end
                if ch.fx then Needs.ApplyFx(s, ch.fx) end
                activeCustomOut_ = "「" .. ch.text .. "」"
                activeCustomIn_ = "「" .. ch.reply .. "」"
                pickingTopic_ = false
                Audio.Play("wb_click")
                State.Toast(string.format("%s好感+%d", Npcs.Get(selectedNpcId_).name, ch.trustDelta or 4))
                State.Bump(s)
                if callbacksRef.onAction then callbacksRef.onAction() end
                PhoneModal.Refresh()
            end,
        }
    end
    refs.topicBox = UI.Column { width = "100%", gap = 5, children = refs.topicBtns }

    refs.btnSecondary = UITheme.Button {
        text = "发消息聊聊", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            local rec = ensureDailyRec(s, selectedNpcId_)
            if rec.chatDay == s.day then
                State.Toast("今天跟" .. Npcs.Get(selectedNpcId_).name .. "已经聊过近况了，明天再来")
                return
            end
            Audio.Play("wb_click")
            pickingTopic_ = not pickingTopic_
            PhoneModal.Refresh()
        end,
    }
    refs.btnPrimary = UITheme.Button {
        text = "主要操作", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 36, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            local st = s.npcs[selectedNpcId_]
            if st then st.unread = false end
            local rec = ensureDailyRec(s, selectedNpcId_)

            if selectedNpcId_ == "mom" then
                if s.cash >= 200 then
                    s.cash = s.cash - 200
                    s.p1.totalSentMom = (s.p1.totalSentMom or 0) + 200
                    st.trust = State.Clamp((st.trust or 50) + 15)
                    s.p1.st.mo = State.Clamp(s.p1.st.mo + 18)
                    Audio.Play("wb_cash")
                    State.Float("孝心 +¥200", "amber")
                    State.Toast("给妈转了 ¥200，心情+18，家里安心了！")
                else
                    PhoneModal.StartMomVideoCall()
                    return
                end
            elseif selectedNpcId_ == "abiao" then
                PhoneModal.Close()
                local bestK = Market.GetBestCurrency(s)
                if callbacksRef.onOpenMarket then callbacksRef.onOpenMarket(bestK) end
                return
            elseif selectedNpcId_ == "laowang" then
                if (s.chapter or 0) >= 4 or (s.pandian and s.pandian.unlocked) then
                    PhoneModal.Close()
                    if callbacksRef.onOpenPanDian then callbacksRef.onOpenPanDian() end
                    return
                elseif rec.actDay == s.day then
                    State.Toast("今天已经向王哥打听过店情啦")
                    return
                else
                    rec.actDay = s.day
                    st.trust = State.Clamp((st.trust or 15) + 4)
                    Needs.ApplyFx(s, { mo = 4 })
                    Audio.Play("wb_click")
                    State.Toast("向王哥请教了网吧成本与上座率，老王很看好你（好感+4）")
                end
            elseif selectedNpcId_ == "xiaoliu" then
                if rec.actDay == s.day then
                    State.Toast("今天小刘已经帮你调好线路优化了")
                    return
                end
                rec.actDay = s.day
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.liuBoostSlices = 4
                st.trust = State.Clamp((st.trust or 20) + 3)
                Audio.Play("wb_upgrade")
                State.Float("专线提速 +8%", "cyan")
                State.Toast("小刘帮你分配了专享网线：未来 2 小时全游戏搬砖效率 +8%！")
            elseif selectedNpcId_ == "laoli" then
                if (st.trust or 0) < 25 then
                    State.Toast("需先和老李好感≥25，他才会分享闲鱼熟人85折内购券")
                    return
                elseif s.p1.phoneBuffs and s.p1.phoneBuffs.gearDiscount then
                    State.Toast("身上已经有一张闲鱼85折内购券，先去「出门-闲鱼外设」用掉吧")
                    return
                elseif rec.actDay == s.day then
                    State.Toast("今天已经找李哥领过渠道券了")
                    return
                end
                rec.actDay = s.day
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.gearDiscount = true
                Audio.Play("wb_click")
                State.Toast("老李推了个熟人闲鱼号：下次淘「闲鱼外设」享 85 折优惠！")
            elseif selectedNpcId_ == "qiangge" then
                if rec.actDay == s.day then
                    State.Toast("今天强哥已经指点过一次多开防封经验了")
                    return
                end
                rec.actDay = s.day
                st.trust = State.Clamp((st.trust or 5) + 3)
                Needs.ApplyFx(s, { mo = 3 })
                Audio.Play("wb_click")
                State.Toast("记下强哥的多开防封间隔经验，稳住节奏不盲目堆窗（好感+3）")
            elseif selectedNpcId_ == "bosslady" then
                if rec.actDay == s.day then
                    State.Toast("今天老板娘已经把你排进高打赏优推队列啦")
                    return
                end
                rec.actDay = s.day
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.bossladySlices = 4
                st.trust = State.Clamp((st.trust or 10) + 3)
                Audio.Play("wb_bigdrop")
                State.Float("老板连麦优推!", "amber")
                State.Toast("老板娘给你优先派高额打赏老板：未来 2 小时《比心连麦》红包率 +15%！")
            end
            State.Bump(s)
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
    }
    refs.btnRow = UI.Row { width = "100%", height = 38, gap = 6, children = { refs.btnSecondary, refs.btnPrimary } }

    refs.chatView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 6,
        children = {
            UI.Row {
                width = "100%", height = 30, alignItems = "center", gap = 6,
                children = {
                    UITheme.Button {
                        text = "◀ 返回", variant = "slate", accent = "cyan", width = 62, height = 28, fontSize = 11, paddingHorizontal = 4,
                        onClick = function() Audio.Play("wb_click"); pickingTopic_ = false; viewMode_ = "list"; PhoneModal.Refresh() end,
                    },
                    refs.chatTitle,
                    refs.chatTrust,
                    UITheme.Button {
                        text = "×", variant = "slate", accent = "cyan", width = 28, height = 28, fontSize = 15, paddingHorizontal = 0,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
                    },
                },
            },
            UI.Panel {
                width = "100%", height = 66, padding = 6, gap = 8, flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell" },
                    refs.chatAvatar,
                    UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, height = "100%", scrollY = true, children = { refs.chatRole } },
                },
            },
            UI.Panel {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, padding = 8, gap = 7,
                flexDirection = "column", borderWidth = 0, backgroundColor = { 8, 12, 22, 220 }, borderRadius = 8,
                children = {
                    UI.Panel {
                        width = "92%", alignSelf = "flex-start", padding = 8, borderWidth = 0,
                        backgroundColor = { 24, 34, 56, 235 }, borderRadius = 8,
                        children = { refs.bubbleIn },
                    },
                    UI.Panel {
                        width = "90%", alignSelf = "flex-end", padding = 8, borderWidth = 0,
                        backgroundColor = { 20, 92, 68, 225 }, borderRadius = 8,
                        children = { refs.bubbleOut },
                    },
                },
            },
            refs.topicBox,
            refs.btnRow,
        },
    }

    -- -----------------------------------------------------------------------
    -- 3. 老家妈妈模拟真实视频通话子界面 (viewMode_ = "videocall")
    -- -----------------------------------------------------------------------
    refs.vcMomStage = VideoFrameWidget { src = "Textures/ui_hd/portraits/npc_mom.png", width = "100%", height = 216, radius = 12, warmTint = true }
    refs.vcPipStage = VideoFrameWidget { src = "Textures/ui_hd/portraits/avatar_street.png", width = 62, height = 80, radius = 8 }
    refs.vcTimeLbl = UI.Label { text = "● 视频通话中 · 00:01", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.vcSubLbl = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.text, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }

    for ci, ch in ipairs(Npcs.MOM_VIDEO_SCRIPT.choices or {}) do
        local choice = ch
        refs.vcChoiceBtns[ci] = UITheme.Button {
            text = choice.text, variant = (ci == 1) and "gold" or "cyan", width = "100%", height = 34, fontSize = 11.5,
            onClick = function()
                Audio.Play("wb_click")
                vcResponded_ = true
                vcReplyMe_ = choice.meReply
                vcReplyMom_ = choice.momReply
                PhoneModal.Refresh()
            end,
        }
    end
    refs.vcReplyBox = UI.Column { width = "100%", gap = 6, children = refs.vcChoiceBtns }
    refs.vcDoneNote = UI.Label {
        text = "💬 妈妈看你气色不错彻底安心啦（点下方红色挂断结束通话）",
        fontSize = 10.5, fontWeight = "bold", color = UITheme.C.amber, width = "100%", textAlign = "center", whiteSpace = "normal",
    }

    refs.videoView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 8,
        children = {
            UI.Panel {
                width = "100%", height = 216, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    refs.vcMomStage,
                    UI.Panel {
                        position = "absolute", left = 8, top = 8, height = 22, paddingHorizontal = 8,
                        justifyContent = "center", alignItems = "center", borderRadius = 10,
                        backgroundColor = { 8, 12, 22, 195 },
                        children = { refs.vcTimeLbl },
                    },
                    UI.Panel {
                        position = "absolute", right = 8, top = 8, width = 62, height = 80,
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            refs.vcPipStage,
                            UI.Label {
                                text = "我", position = "absolute", right = 4, bottom = 3, fontSize = 9, fontWeight = "bold",
                                color = UITheme.C.white, whiteSpace = "nowrap",
                            },
                        },
                    },
                    UI.Label {
                        text = "老家妈妈 · 家中厨房", position = "absolute", left = 10, bottom = 8,
                        fontSize = 12, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
                    },
                },
            },
            UI.Panel {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, padding = 9,
                flexDirection = "column", justifyContent = "center",
                borderRadius = 8, backgroundColor = { 16, 22, 38, 228 },
                children = { refs.vcSubLbl },
            },
            refs.vcReplyBox,
            refs.vcDoneNote,
            UI.Row {
                width = "100%", height = 40, gap = 8, alignItems = "center",
                children = {
                    UITheme.Button {
                        text = "🔇 麦已开", variant = "slate", flexGrow = 0.7, flexBasis = 0, height = 38, fontSize = 11,
                        onClick = function() State.Toast("麦克风降噪开启中，妈妈听得很清楚") end,
                    },
                    UITheme.Button {
                        text = "📞 挂断并结算", variant = "red", flexGrow = 1.4, flexBasis = 0, height = 38, fontSize = 12.5,
                        onClick = function() PhoneModal.FinishMomVideoCall() end,
                    },
                },
            },
        },
    }

    local phoneBody = UI.Panel {
        width = 334, height = 532, flexShrink = 0,
        paddingLeft = 14, paddingRight = 14, paddingTop = 34, paddingBottom = 22,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            PhoneChassisBg { getState = stateRef },
            refs.listView,
            refs.chatView,
            refs.videoView,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 55, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function()
            if viewMode_ == "videocall" then return end
            Audio.Play("wb_click")
            PhoneModal.Close()
        end,
        children = { phoneBody },
    }
    overlay_:SetVisible(false)
    setVis(refs.chatView, false)
    setVis(refs.videoView, false)
    setVis(refs.topicBox, false)
    setVis(refs.vcDoneNote, false)
    return overlay_
end

function PhoneModal.Update(dt)
    if not isOpen_ or viewMode_ ~= "videocall" or not vcActive_ then return end
    vcElapsed_ = vcElapsed_ + math.min(math.max(dt or 0, 0), 0.1)
    if refs.vcTimeLbl then
        local mins = math.floor(vcElapsed_ / 60)
        local secs = math.floor(vcElapsed_ % 60)
        refs.vcTimeLbl:SetText(string.format("● 视频通话中 · %02d:%02d", mins, secs))
    end
end

function PhoneModal.Open(npcId)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    pickingTopic_ = false
    activeCustomIn_ = nil
    activeCustomOut_ = nil
    if npcId and Npcs.DATA[npcId] then
        selectedNpcId_ = npcId
        viewMode_ = "chat"
    else
        viewMode_ = "list"
    end
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    PhoneModal.Refresh()
end

function PhoneModal.Close()
    vcActive_ = false
    pickingTopic_ = false
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
end

function PhoneModal.IsOpen()
    return isOpen_
end

function PhoneModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s then return end

    local isChat = (viewMode_ == "chat")
    local isVideo = (viewMode_ == "videocall")
    setVis(refs.listView, (not isChat) and (not isVideo))
    setVis(refs.chatView, isChat)
    setVis(refs.videoView, isVideo)

    if isVideo then
        refreshVideoCallView(s)
        return
    end

    if not isChat then
        for _, nid in ipairs(Npcs.ORDER or {}) do
            local rn = refs.contactRows[nid]
            local st = (s.npcs and s.npcs[nid]) or { trust = 10, unread = false }
            if rn then
                rn.dot:SetVisible(st.unread == true)
                rn.trustLbl:SetText("好感" .. tostring(math.floor(st.trust or 10)))
                local prev = getContactPreviewAndDialog(s, nid)
                rn.previewLbl:SetText(prev)
            end
        end
    else
        local cfg = Npcs.Get(selectedNpcId_)
        local st = (s.npcs and s.npcs[selectedNpcId_]) or { trust = 10 }
        local rec = ensureDailyRec(s, selectedNpcId_)
        local _, defIn, defOut = getContactPreviewAndDialog(s, selectedNpcId_)
        refs.chatTitle:SetText(cfg.name)
        refs.chatTrust:SetText("好感 " .. tostring(math.floor(st.trust or 10)))
        refs.chatAvatar:SetSource("Textures/ui_hd/" .. cfg.portrait)
        refs.chatRole:SetText(cfg.role .. " · " .. cfg.desc)
        refs.bubbleIn:SetText(activeCustomIn_ or defIn)
        refs.bubbleOut:SetText(activeCustomOut_ or defOut)

        local chatDone = (rec.chatDay == s.day)
        refs.btnSecondary:SetLabel(chatDone and "今日已聊" or (pickingTopic_ and "收起话题" or "聊近况(+4)"))
        refs.btnSecondary:SetVariant(chatDone and "slate" or "cyan")
        refs.btnSecondary:SetBtnDisabled(chatDone)

        local script = Npcs.PHONE_CHATS and Npcs.PHONE_CHATS[selectedNpcId_]
        if pickingTopic_ and script and script.choices and not chatDone then
            for ti = 1, 2 do
                if script.choices[ti] then
                    refs.topicBtns[ti]:SetLabel(script.choices[ti].text)
                    setVis(refs.topicBtns[ti], true)
                else
                    setVis(refs.topicBtns[ti], false)
                end
            end
            setVis(refs.topicBox, true)
        else
            setVis(refs.topicBox, false)
        end

        if selectedNpcId_ == "mom" then
            if s.cash >= 200 then
                refs.btnPrimary:SetLabel("给妈转 ¥200")
                refs.btnPrimary:SetVariant("gold")
                refs.btnPrimary:SetBtnDisabled(false)
            else
                local vDone = (rec.videoDay == s.day)
                refs.btnPrimary:SetLabel(vDone and "今日已视频" or "📹 视频报平安")
                refs.btnPrimary:SetVariant(vDone and "slate" or "green")
                refs.btnPrimary:SetBtnDisabled(vDone)
            end
        elseif selectedNpcId_ == "abiao" then
            refs.btnPrimary:SetLabel("去「出金」卖币")
            refs.btnPrimary:SetVariant("gold")
            refs.btnPrimary:SetBtnDisabled(false)
        elseif selectedNpcId_ == "laowang" then
            if (s.chapter or 0) >= 4 or (s.pandian and s.pandian.unlocked) then
                refs.btnPrimary:SetLabel("谈盘店接手")
                refs.btnPrimary:SetVariant("gold")
                refs.btnPrimary:SetBtnDisabled(false)
            else
                local aDone = (rec.actDay == s.day)
                refs.btnPrimary:SetLabel(aDone and "今日已请教" or "请教管店(+4)")
                refs.btnPrimary:SetVariant(aDone and "slate" or "green")
                refs.btnPrimary:SetBtnDisabled(aDone)
            end
        elseif selectedNpcId_ == "xiaoliu" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "已享提速" or "专线提速+8%")
            refs.btnPrimary:SetVariant(aDone and "slate" or "green")
            refs.btnPrimary:SetBtnDisabled(aDone)
        elseif selectedNpcId_ == "laoli" then
            local lowT = (st.trust or 0) < 25
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(lowT and "需好感25" or (aDone and "今日已领" or "外设85折券"))
            refs.btnPrimary:SetVariant((lowT or aDone) and "slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(lowT or aDone)
        elseif selectedNpcId_ == "qiangge" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "今日已问" or "学防封经验")
            refs.btnPrimary:SetVariant(aDone and "slate" or "green")
            refs.btnPrimary:SetBtnDisabled(aDone)
        elseif selectedNpcId_ == "bosslady" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "优推生效中" or "连麦优推+15%")
            refs.btnPrimary:SetVariant(aDone and "slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(aDone)
        end
    end
end

return PhoneModal
