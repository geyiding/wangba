-- ============================================================================
-- PhoneModal: 真实智能手机实体交互框（定稿自 concept_phone_modal.png）
--   * 仿真全面屏磨砂玻璃机身 + 顶部灵动岛听筒 + 5G/信号/电量/实时时钟状态栏
--   * 内置双态切换：微信联系人列表（大头像+未读红点+实时动态预览）<-> 聊天对话界面
--   * 支持：给妈寄钱/视频、问阿彪今日各游戏汇价、与老王谈盘店、全员互动涨好感
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Npcs = require("config/Npcs")
local Clock = require("core/Clock")
local Market = require("phase1/Market")
local State = require("core/State")
local Audio = require("core/AudioService")

local PhoneModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local viewMode_ = "list" -- "list" | "chat"
local selectedNpcId_ = "mom"

local refs = {
    listView = nil,
    chatView = nil,
    contactRows = {},
    chatTitle = nil,
    chatTrust = nil,
    chatAvatar = nil,
    chatRole = nil,
    bubbleIn = nil,
    bubbleOut = nil,
    btnPrimary = nil,
    btnSecondary = nil,
}

local function setVis(w, v)
    if not w then return end
    w:SetVisible(v)
    w:SetStyle({ display = v and "flex" or "none" })
end

-- ---------------------------------------------------------------------------
-- 1. NanoVG 仿真智能手机机身外框（含灵动岛、5G/信号/电量、底部小白条）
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

    -- 外部阴影光晕
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 3, y - 3, w + 6, h + 6, r + 3)
    nvgFillColor(nvg, nvgRGBA(2, 6, 18, 175))
    nvgFill(nvg)

    -- 金属拉丝钛灰边框外壳
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + w, y + h,
        nvgRGBA(68, 84, 118, 255), nvgRGBA(28, 36, 56, 255)))
    nvgFill(nvg)

    -- 机身外缘高光边
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.8, y + 0.8, w - 1.6, h - 1.6, r - 0.5)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(135, 195, 255, 165))
    nvgStroke(nvg)

    -- 右侧电源键 & 左侧音量键实体凸起
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + w - 0.5, y + 112, 3.2, 46, 1.5)
    nvgRoundedRect(nvg, x - 2.7, y + 96, 3.2, 30, 1.5)
    nvgRoundedRect(nvg, x - 2.7, y + 134, 3.2, 30, 1.5)
    nvgFillColor(nvg, nvgRGBA(105, 145, 210, 220))
    nvgFill(nvg)

    -- 内部全面屏黑玻底板
    local sx, sy, sw, sh = x + 6, y + 6, w - 12, h - 12
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, r - 5)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + sh,
        nvgRGBA(14, 20, 36, 252), nvgRGBA(9, 13, 24, 254)))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(36, 54, 88, 210))
    nvgStroke(nvg)

    -- 顶部听筒 + 灵动岛前置镜头
    local nw, nh = 86, 17
    local nx, ny = x + (w - nw) * 0.5, sy + 7
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, nx, ny, nw, nh, 8.5)
    nvgFillColor(nvg, nvgRGBA(4, 6, 12, 255))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 0.9)
    nvgStrokeColor(nvg, nvgRGBA(58, 76, 112, 160))
    nvgStroke(nvg)
    -- 摄像头镜片高光
    nvgBeginPath(nvg)
    nvgCircle(nvg, nx + nw - 15, ny + nh * 0.5, 3.6)
    nvgFillColor(nvg, nvgRGBA(24, 48, 92, 255))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, nx + nw - 16, ny + nh * 0.5 - 1, 1.3)
    nvgFillColor(nvg, nvgRGBA(120, 210, 255, 220))
    nvgFill(nvg)

    -- 顶部状态栏：游戏实时时间（左） & 5G 信号 电量（右）
    local s = self.getState and self.getState()
    local clk = s and Clock.FormatTime(s.minute or 0) or "18:30"
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 10.5)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(236, 244, 255, 245))
    nvgText(nvg, sx + 16, ny + nh * 0.5 + 0.5, clk)

    -- 右侧信号柱 + 5G + 电池
    local rx = sx + sw - 16
    local cy = ny + nh * 0.5
    -- 电池框
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 18, cy - 5, 16, 10, 2)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, nvgRGBA(225, 238, 255, 225))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, rx - 2, cy - 2, 2, 4)
    nvgFillColor(nvg, nvgRGBA(225, 238, 255, 225))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 16, cy - 3, 10.5, 6, 1)
    nvgFillColor(nvg, nvgRGBA(96, 238, 168, 245))
    nvgFill(nvg)

    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(225, 238, 255, 235))
    nvgText(nvg, rx - 22, cy + 0.5, "5G")

    local sigX = rx - 48
    for i = 1, 4 do
        nvgBeginPath(nvg)
        nvgRect(nvg, sigX + (i - 1) * 3, cy + 4 - i * 2.1, 2, i * 2.1)
        nvgFillColor(nvg, nvgRGBA(225, 242, 255, i <= 3 and 240 or 120))
        nvgFill(nvg)
    end

    -- 底部手机导航小白条
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + (w - 104) * 0.5, y + h - 14, 104, 4, 2)
    nvgFillColor(nvg, nvgRGBA(215, 228, 250, 175))
    nvgFill(nvg)
end

-- 圆角无缝肖像（用于手机微信联系人列表与聊天头部）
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

-- ---------------------------------------------------------------------------
-- 2. 联系人动态消息文案生成（贴合当前局内状态与独立币种行情）
-- ---------------------------------------------------------------------------
local function getContactPreviewAndDialog(s, nid)
    local p1 = s and s.p1 or {}
    local st = (s and s.npcs and s.npcs[nid]) or { trust = 10 }
    local trust = math.floor(st.trust or 10)
    local bestK, bestP = Market.GetBestCurrency(s)
    local bestName = Market.GetCurrencyName(bestK)

    if nid == "mom" then
        local sent = p1.totalSentMom or 0
        if sent > 0 then
            return "钱妈收到了，自己按时吃饭别熬太晚",
                "「钱妈收到啦，你自己在外头省着点但别舍不得买饭吃，夜里凉盖好外套！」",
                "「妈你放心，我这阵子手头正顺呢，少操心早点睡！」"
        end
        return "在外面吃好没？缺钱了跟妈说声",
            "「孩子，这几天降温了，在外面住得习惯吗？别天天光啃泡面，按时吃点热饭。」",
            "「妈我挺好的，这几天在网吧打单存着钱呢，过两天给你转生活费！」"
    elseif nid == "abiao" then
        return string.format("今日%s高收 ¥%.2f/万", bestName, bestP),
            string.format("「兄弟，今儿【%s】紧俏，收金 ¥%.2f/万！满 0.5 万直接来「出金」找我秒结算，信誉到30还能先款。」", bestName, bestP),
            string.format("「彪哥实在！我盯着 %s 多刷几趟就来找你出货。」", bestName)
    elseif nid == "laowang" then
        if (s.chapter or 0) >= 4 or (s.pandian and s.pandian.unlocked) then
            return "极速网吧28台机器我想脱手了，来聊聊？",
                "「老弟，我这腰扛不住熬通宵了。极速网吧28台机子我想一口价盘出去，你有兴趣就点下面直接跟我谈价！」",
                "「王哥你开个实诚价，这片客人我都熟，只要账目清我真考虑接！」"
        end
        return "店里机子还顺手吧？包夜找晚晴就行",
            "「小伙子手脚挺勤快啊，好好干！过阵子攒出规模了，老哥有些生意经跟你说说。」",
            "「谢王哥关照！大厅机子够用，攒够钱我也想换电竞区冲一波。」"
    elseif nid == "xiaoliu" then
        return "后半夜老板查得松，有卡顿喊我重连",
            "「哥们，38号机刚才那根网线我给你重新压了个水晶头！顺便告诉你，王老板最近真在联系下家盘店了。」",
            "「太谢了小刘！要是真能盘下来，店长位置我第一个留给你！」"
    elseif nid == "laoli" then
        return "大厅空调风口下面那排最凉快…",
            "「小老弟，省钱秘籍记住了：23点办包夜比按小时省一半！真缺电脑使唤记得攒钱买二手机开工作室。」",
            "「稳的李哥，等我租了城中村单间就拉你一块干！」"
    elseif nid == "qiangge" then
        return "缺急钱来我工作室日结 ¥120 包泡面",
            "「小伙子听说你多开挺溜？缺现金就来我这儿顶班，¥120/天保底还教你双开防封的野路子。」",
            "「谢强哥路子，等我真周转不开了肯定去搭把手！」"
    elseif nid == "bosslady" then
        return "今晚缺会聊能带飞的男陪玩，心情好就来",
            "「小帅哥，只要你心情≥45别丧着嗓子，我这大把点单老板发大红包，打赏可比纯搬砖香多了~」",
            "「没问题姐！嗓子一润好我就上线接单！」"
    end
    return "最近网吧手气如何？", "「最近搬砖还顺不？」", "「还行，正在肝呢！」"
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
        local avatar = PhoneAvatar { src = "Textures/" .. cfg.portrait, width = 46, height = 46, flexShrink = 0 }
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
                local s = stateRef and stateRef()
                if s and s.npcs and s.npcs[nid] then
                    s.npcs[nid].unread = false
                end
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
    refs.chatTitle = UI.Label {
        text = "老家妈妈", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.chatTrust = UI.Label { text = "好感50", fontSize = 11, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.chatAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_mom.png", width = 52, height = 52, flexShrink = 0 }
    refs.chatRole = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.3 }
    refs.bubbleIn = UI.Label { text = "", fontSize = 12, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.38 }
    refs.bubbleOut = UI.Label { text = "", fontSize = 12, color = { 218, 255, 232, 255 }, width = "100%", whiteSpace = "normal", lineHeight = 1.38 }

    refs.btnSecondary = UITheme.Button {
        text = "发消息聊聊", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            local s = stateRef and stateRef()
            if not s then return end
            local st = s.npcs[selectedNpcId_]
            if st then
                st.unread = false
                st.trust = State.Clamp((st.trust or 10) + 3)
            end
            State.Toast("跟" .. Npcs.Get(selectedNpcId_).name .. "寒暄了几句（好感+3）")
            State.Bump(s)
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
    }
    refs.btnPrimary = UITheme.Button {
        text = "主要操作", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 36, fontSize = 12,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            local st = s.npcs[selectedNpcId_]
            if st then st.unread = false end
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
                    st.trust = State.Clamp((st.trust or 50) + 3)
                    Audio.Play("wb_click")
                    State.Toast("给妈发视频报了平安，妈妈叮嘱记得好好吃饭（好感+3）")
                end
            elseif selectedNpcId_ == "abiao" then
                PhoneModal.Close()
                local bestK = Market.GetBestCurrency(s)
                if callbacksRef.onOpenMarket then callbacksRef.onOpenMarket(bestK) end
                return
            elseif selectedNpcId_ == "laowang" and ((s.chapter or 0) >= 4 or (s.pandian and s.pandian.unlocked)) then
                PhoneModal.Close()
                if callbacksRef.onOpenPanDian then callbacksRef.onOpenPanDian() end
                return
            else
                if st then st.trust = State.Clamp((st.trust or 10) + 4) end
                Audio.Play("wb_click")
                State.Toast("和" .. Npcs.Get(selectedNpcId_).name .. "互赞朋友圈走动关系（好感+4）")
            end
            State.Bump(s)
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
    }

    refs.chatView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 7,
        children = {
            UI.Row {
                width = "100%", height = 30, alignItems = "center", gap = 6,
                children = {
                    UITheme.Button {
                        text = "◀ 返回", variant = "slate", accent = "cyan", width = 62, height = 28, fontSize = 11, paddingHorizontal = 4,
                        onClick = function() Audio.Play("wb_click"); viewMode_ = "list"; PhoneModal.Refresh() end,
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
                width = "100%", height = 74, padding = 7, gap = 8, flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell" },
                    refs.chatAvatar,
                    UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, height = "100%", scrollY = true, children = { refs.chatRole } },
                },
            },
            UI.Panel {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, padding = 8, gap = 8,
                flexDirection = "column", borderWidth = 0, backgroundColor = { 8, 12, 22, 220 }, borderRadius = 8,
                children = {
                    UI.Panel {
                        width = "92%", alignSelf = "flex-start", padding = 9, borderWidth = 0,
                        backgroundColor = { 24, 34, 56, 235 }, borderRadius = 8,
                        children = { refs.bubbleIn },
                    },
                    UI.Panel {
                        width = "90%", alignSelf = "flex-end", padding = 9, borderWidth = 0,
                        backgroundColor = { 20, 92, 68, 225 }, borderRadius = 8,
                        children = { refs.bubbleOut },
                    },
                },
            },
            UI.Row {
                width = "100%", height = 38, gap = 6,
                children = { refs.btnSecondary, refs.btnPrimary },
            },
        },
    }

    local phoneBody = UI.Panel {
        width = 334, height = 528, flexShrink = 0,
        paddingLeft = 14, paddingRight = 14, paddingTop = 34, paddingBottom = 22,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            PhoneChassisBg { getState = stateRef },
            refs.listView,
            refs.chatView,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 55, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
        children = { phoneBody },
    }
    overlay_:SetVisible(false)
    setVis(refs.chatView, false)
    return overlay_
end

function PhoneModal.Open(npcId)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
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
    setVis(refs.listView, not isChat)
    setVis(refs.chatView, isChat)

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
        local _, inMsg, outMsg = getContactPreviewAndDialog(s, selectedNpcId_)
        refs.chatTitle:SetText(cfg.name)
        refs.chatTrust:SetText("好感 " .. tostring(math.floor(st.trust or 10)))
        refs.chatAvatar:SetSource("Textures/" .. cfg.portrait)
        refs.chatRole:SetText(cfg.role .. " · " .. cfg.desc)
        refs.bubbleIn:SetText(inMsg)
        refs.bubbleOut:SetText(outMsg)

        if selectedNpcId_ == "mom" then
            refs.btnPrimary:SetLabel(s.cash >= 200 and "给妈转 ¥200" or "视频报平安")
            refs.btnPrimary:SetVariant(s.cash >= 200 and "gold" or "green")
        elseif selectedNpcId_ == "abiao" then
            refs.btnPrimary:SetLabel("去「出金」卖币")
            refs.btnPrimary:SetVariant("gold")
        elseif selectedNpcId_ == "laowang" and ((s.chapter or 0) >= 4 or (s.pandian and s.pandian.unlocked)) then
            refs.btnPrimary:SetLabel("谈盘店接手")
            refs.btnPrimary:SetVariant("gold")
        else
            refs.btnPrimary:SetLabel("点个赞(+4好感)")
            refs.btnPrimary:SetVariant("green")
        end
    end
end

return PhoneModal
