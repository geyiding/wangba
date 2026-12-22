-- ============================================================================
-- PhoneModal: 真实智能手机交互 + 绿泡泡好友申请解锁 + 真实时间线回复 + 豹哥应急周转 + 视频报平安
--   * 1. 分「好友列表」与「新的朋友」双标签页：仅展示已加好友；随游戏进度触发好友申请，支持手动「通过验证」或「扩列」
--   * 2. 修复消息顺序错乱问题：维护分联系人真实时间线聊天记录 phoneLogs，发出消息立刻在其下方收到真实回复
--   * 3. 周转帮手·豹哥：服务费+按日费用应急周转，支持部分还款/全额结清，到期自动提醒
--   * 4. 全新可解锁行业大佬：榜一大哥豪哥 / 派单飞姐 / 摸金K神 / 五开号商老赵 / 老板娘 / 老李 / 强哥
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Npcs = require("config/Npcs")
local Origins = require("config/Origins")
local Clock = require("core/Clock")
local Market = require("phase1/Market")
local ItemMarket = require("phase1/ItemMarket")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
local State = require("core/State")
local Skills = require("phase1/Skills")
local PrivateBoss = require("phase1/PrivateBoss")
local Crew = require("phase1/Crew")
local Browser = require("phase1/Browser")
local NpcStories = require("phase1/NpcStories")
local QQBus = require("phase1/QQBus")
local LifeFriends = require("phase1/LifeFriends")
local ShortVideo = require("phase1/ShortVideo")
local Girlfriend = require("phase1/Girlfriend")
local GirlfriendData = require("config/GirlfriendData")
local GirlfriendView = require("ui/GirlfriendView")
local OrderGroup = require("phase1/OrderGroup")
local Games = require("config/Games")
local PhoneApps = require("ui/PhoneApps")
local ShortVideoView = require("ui/ShortVideoView")
local BrowserModal = require("ui/BrowserModal")
local OrderModal = require("ui/OrderModal")
local OrderGroupChatView = require("ui/OrderGroupChatView")
local RedPacketGroup = require("phase1/RedPacketGroup")
local RedPacketGroupView = require("ui/RedPacketGroupView")
local EsportsApp = require("phase1/EsportsApp")
local EsportsAppView = require("ui/EsportsAppView")
local AdService = require("core/AdService")
local AuctionFlip = require("phase1/AuctionFlip")
local CornerPopupOverlay = require("ui/CornerPopupOverlay")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")

local PhoneModal = {}

local function ge()
    return require("core/GameEngine")
end

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local activeApp_ = "home" -- "home" | "qq" | "market" | "ledger" | "xianyu" | "tieba" | "shortvideo"
local viewMode_ = "list" -- "list" | "chat" | "crew_chat" | "patron_chat" | "life_chat" | "girlfriend" | "group" | "videocall"
local listTab_ = "friends" -- "friends" | "requests"
local selectedNpcId_ = "mom"
local selectedCrewId_ = nil
local selectedPatronId_ = nil
local selectedLifeId_ = nil
local pickingTopic_ = false
local lifeTopicOpen_ = false
local loanPanelOpen_ = false

local homeAppApi_ = nil
local marketAppApi_ = nil
local lastMktSeq_ = -1
local ledgerAppApi_ = nil
local browserAppApi_ = nil
local ordersAppApi_ = nil
local esportsAppApi_ = nil
local shortVideoApi_ = nil
local groupChatApi_ = nil
local seriesPreview_ = nil
local rpGroupApi_ = nil
local girlfriendApi_ = nil
local storyApi_ = nil

local vcActive_ = false
local vcElapsed_ = 0
local vcResponded_ = false
local vcReplyMom_ = ""
local vcReplyMe_ = ""
local vcScript_ = nil

local MAX_CHAT_SLOTS = 12
local MAX_PB_SLOTS = 6
local MAX_PB_REQ_SLOTS = 4
local MAX_CREW_SLOTS = 6
local MAX_CREW_CHAT_SLOTS = 8
local MAX_CREW_DISPATCH_SLOTS = 3
local MAX_PATRON_SLOTS = 10
local MAX_PATRON_REQ_SLOTS = 6
local MAX_PATRON_CHAT_SLOTS = 8
local MAX_LIFE_CHAT_SLOTS = 10

local refs = {
    appTopBar = nil,
    appBackBtn = nil,
    appCloseBtn = nil,
    appTitleLbl = nil,
    qqRootView = nil,
    listView = nil,
    chatView = nil,
    crewChatView = nil,
    patronChatView = nil,
    lifeChatView = nil,
    videoView = nil,
    lilyEntryHdr = nil,
    lilyEntryDot = nil,
    lilyEntryAvatar = nil,
    lilyEntryTag = nil,
    tabFriendsBtn = nil,
    tabReqBtn = nil,
    tabReqDot = nil,
    friendsScroll = nil,
    requestsPanel = nil,
    reqEmptyLbl = nil,
    lockedHeaderLbl = nil,
    freqGroupHdr = nil,
    freqEmptyLbl = nil,
    friendGroupHdr = nil,
    freqGrid = nil,
    friendGrid = nil,
    lockedGrid = nil,
    reqCards = {},
    pbReqCards = {},
    patronReqCards = {},

    lifeChatTitle = nil,
    lifeChatTrust = nil,
    lifeChatAvatar = nil,
    lifeChatSub = nil,
    lifeChatSlots = {},
    lifePingBox = nil,
    lifePingBtns = {},
    lifePingHint = nil,
    lifeIdleRow = nil,
    lifeTopicBox = nil,
    lifeTopicBtns = {},
    btnLifeChat = nil,

    crewChatTitle = nil,
    crewChatStatus = nil,
    crewChatAvatar = nil,
    crewChatSub = nil,
    crewChatStats = nil,
    crewChatSlots = {},
    crewDispatchBox = nil,
    crewDispatchHdr = nil,
    crewDispatchRows = {},
    crewPayoutCard = nil,
    crewPayoutTitle = nil,
    crewPayoutBtns = {},
    crewPayoutUid = nil,
    crewPayoutChoices = {},
    crewNoOrderLbl = nil,
    crewWorkingLbl = nil,
    crewPayAlertBtn = nil,
    btnCrewCare = nil,
    btnCrewAlt = nil,

    patronChatTitle = nil,
    patronChatTrust = nil,
    patronChatAvatar = nil,
    patronChatSub = nil,
    patronChatStats = nil,
    patronChatSlots = {},
    btnPatronChat = nil,
    btnPatronTreat = nil,

    chatTitle = nil,
    chatTrust = nil,
    chatAvatar = nil,
    chatRole = nil,
    chatScroll = nil,
    chatSlots = {} --[[@as {row: Panel, bubble: Panel, lbl: Label}[] ]],
    loanBanner = nil,
    pbNegBox = nil,
    pbChoiceBtns = {},
    loanBannerIcon = nil,
    loanBannerLbl = nil,
    loanPanel = nil,
    loanBorrowBtns = {},
    loanRepayPartBtn = nil,
    loanRepayAllBtn = nil,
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
-- 1. NanoVG 仿真旗舰智能手机机身 + 满屏美女壁纸（每3天自动轮换）
-- ---------------------------------------------------------------------------
local PhoneChassisBg = UI.Widget:Extend("PhoneChassisBg")
function PhoneChassisBg:Init(props)
    props = props or {}
    local getState = props.getState
    local isHome = props.isHome
    local isLightApp = props.isLightApp
    props.getState = nil
    props.isHome = nil
    props.isLightApp = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.getState = getState
    self.isHome = isHome
    self.isLightApp = isLightApp
end
function PhoneChassisBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 20 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 30
    local s = self.getState and self.getState()
    local homeMode = self.isHome and self.isHome()
    local lightMode = (not homeMode) and (self.isLightApp and self.isLightApp())
    local day = (s and s.day) or 1
    local wpPath = UITheme.GetPhoneWallpaperPath(day)
    local clk = s and Clock.FormatTime(s.minute or 0) or "18:30"
    local hasLivePc = s and s.p1 and (#(s.p1.windows or {}) > 0)

    nvgSave(nvg)

    -- 机身外侧柔和投影
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 5, y - 3, w + 10, h + 11, r + 4)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, r, 18,
        nvgRGBA(2, 4, 12, 200), nvgRGBA(2, 4, 12, 0)))
    nvgFill(nvg)

    -- 侧面实体金属按键（左音量/静音键 + 右电源键）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 2.2, y + 96, 2.5, 22, 1.2)
    nvgRoundedRect(nvg, x - 2.2, y + 132, 2.5, 42, 1.2)
    nvgRoundedRect(nvg, x - 2.2, y + 184, 2.5, 42, 1.2)
    nvgRoundedRect(nvg, x + w - 0.3, y + 148, 2.5, 58, 1.2)
    nvgFillColor(nvg, nvgRGBA(138, 146, 162, 240))
    nvgFill(nvg)

    -- 钛金属圆角中框
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + w, y + h,
        nvgRGBA(146, 154, 170, 255), nvgRGBA(58, 63, 76, 255)))
    nvgFill(nvg)

    -- 中框金属高光倒角
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.8, y + 0.8, w - 1.6, h - 1.6, r - 0.5)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, nvgRGBA(232, 238, 248, 165))
    nvgStroke(nvg)

    -- 内嵌深黑屏幕边框
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 3.2, y + 3.2, w - 6.4, h - 6.4, r - 3)
    nvgFillColor(nvg, nvgRGBA(8, 10, 15, 255))
    nvgFill(nvg)

    -- 屏幕圆角内容区
    local sx, sy, sw, sh = x + 6, y + 6, w - 12, h - 12
    local sr = r - 5.5
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, sr)
    nvgIntersectScissor(nvg, sx, sy, sw, sh)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, sr)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + sh,
        nvgRGBA(22, 28, 42, 255), nvgRGBA(11, 14, 24, 255)))
    nvgFill(nvg)

    if homeMode then
        UITheme.DrawImageRounded(nvg, wpPath, sx, sy, sw, sh, sr, 1.0, "cover")
        -- 顶部极轻渐隐暗层（护住白色时钟与状态栏可读性，绝不遮挡画面中心）
        nvgBeginPath(nvg)
        nvgRoundedRectVarying(nvg, sx, sy, sw, 145, sr, sr, 0, 0)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + 145,
            nvgRGBA(6, 9, 18, 138), nvgRGBA(6, 9, 18, 0)))
        nvgFill(nvg)
        -- 底部柔和渐隐暗层（护住桌面图标名称与毛玻璃Dock，保持中部人像清晰透亮）
        nvgBeginPath(nvg)
        nvgRoundedRectVarying(nvg, sx, sy + sh - 190, sw, 190, 0, 0, sr, sr)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy + sh - 190, sx, sy + sh,
            nvgRGBA(6, 9, 18, 0), nvgRGBA(6, 9, 18, 178)))
        nvgFill(nvg)
    elseif lightMode then
        -- 真实手机亮白冰蓝内屏底色：通透冰蓝->瓷白渐变 + 白色顶栏导航区
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, sy, sw, sh, sr)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + sh,
            nvgRGBA(224, 238, 255, 255), nvgRGBA(244, 248, 254, 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRectVarying(nvg, sx, sy, sw, 68, sr, sr, 0, 0)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + 68,
            nvgRGBA(255, 255, 255, 242), nvgRGBA(246, 250, 255, 232)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, sx, sy + 68)
        nvgLineTo(nvg, sx + sw, sy + 68)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(192, 210, 234, 220))
        nvgStroke(nvg)
    else
        -- 视频通话 / 咸鱼水吧论坛仍维持深色干净微光底
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, sy, sw, sh, sr)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + sh,
            nvgRGBA(34, 42, 62, 255), nvgRGBA(24, 30, 46, 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRectVarying(nvg, sx, sy, sw, sh * 0.55, sr, sr, 0, 0)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, sx + sw * 0.5, sy + 56, 18, sw * 0.72,
            nvgRGBA(92, 134, 210, 34), nvgRGBA(92, 134, 210, 0)))
        nvgFill(nvg)
    end
    nvgRestore(nvg)

    -- 屏幕玻璃极细内沿反光
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx + 0.5, sy + 0.5, sw - 1, sh - 1, sr)
    nvgStrokeWidth(nvg, 0.9)
    nvgStrokeColor(nvg, lightMode and nvgRGBA(255, 255, 255, 190) or nvgRGBA(255, 255, 255, homeMode and 48 or 34))
    nvgStroke(nvg)

    -- 灵动岛胶囊 + 摄像头蓝光镜片 + 后台挂机绿点
    local nw, nh = 86, 17.5
    local nx, ny = x + (w - nw) * 0.5, sy + 7
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, nx, ny, nw, nh, 8.75)
    nvgFillColor(nvg, nvgRGBA(4, 6, 10, 255))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, nx + 0.5, ny + 0.5, nw - 1, nh - 1, 8.25)
    nvgStrokeWidth(nvg, 0.7)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 24))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, nx + nw - 15, ny + nh * 0.5, 3.6)
    nvgFillColor(nvg, nvgRGBA(20, 42, 82, 255))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, nx + nw - 16, ny + nh * 0.5 - 1, 1.1)
    nvgFillColor(nvg, nvgRGBA(120, 195, 255, 195))
    nvgFill(nvg)
    if hasLivePc then
        nvgBeginPath(nvg)
        nvgCircle(nvg, nx + 13, ny + nh * 0.5, 2.7)
        nvgFillColor(nvg, nvgRGBA(86, 242, 152, 245))
        nvgFill(nvg)
    end

    -- 顶部真实状态栏：左上时间（浅色内屏切换为深墨色字）
    local cy = ny + nh * 0.5
    local inkCol = lightMode and nvgRGBA(24, 34, 52, 238) or nvgRGBA(250, 252, 255, 250)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 10.5)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    if not lightMode then
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, 130))
        nvgText(nvg, sx + 17, cy + 1.3, clk)
    end
    nvgFillColor(nvg, inkCol)
    nvgText(nvg, sx + 16, cy + 0.5, clk)

    -- 顶部右侧：4格信号 + 5G + 实心绿色电池
    local rx = sx + sw - 16
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 19, cy - 5, 17, 10, 2.4)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, lightMode and nvgRGBA(24, 34, 52, 210) or nvgRGBA(244, 248, 255, 230))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, rx - 1.5, cy - 2.1, 1.8, 4.2)
    nvgFillColor(nvg, lightMode and nvgRGBA(24, 34, 52, 200) or nvgRGBA(244, 248, 255, 200))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 17, cy - 3.1, 12.5, 6.2, 1.2)
    nvgFillColor(nvg, lightMode and nvgRGBA(34, 188, 102, 250) or nvgRGBA(88, 236, 148, 250))
    nvgFill(nvg)

    nvgFontSize(nvg, 9.2)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_MIDDLE or 16))
    if not lightMode then
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, 120))
        nvgText(nvg, rx - 22.5, cy + 1.2, "5G")
    end
    nvgFillColor(nvg, inkCol)
    nvgText(nvg, rx - 23, cy + 0.5, "5G")

    local sigX = rx - 49
    for bi = 1, 4 do
        local bh = 2.5 + bi * 1.6
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sigX + (bi - 1) * 3.1, cy + 4.2 - bh, 2.1, bh, 0.6)
        nvgFillColor(nvg, inkCol)
        nvgFill(nvg)
    end

    -- 底部圆角手势横条 (Home Indicator)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + (w - 106) * 0.5, y + h - 13, 106, 4, 2)
    nvgFillColor(nvg, lightMode and nvgRGBA(24, 34, 52, 165) or nvgRGBA(246, 250, 255, homeMode and 220 or 180))
    nvgFill(nvg)

    nvgRestore(nvg)
end

local SHORT_NPC_NAMES = {
    mom = "老家妈妈",
    baoge = "豹哥",
    xiaoliu = "网管小刘",
    abiao = "收金阿彪",
    laowang = "老板老王",
    bosslady = "老板娘",
    haoge = "榜一豪哥",
    feijie = "派单飞姐",
    kshen = "摸金K神",
    laoli = "挂壁老李",
    laozhao = "号商老赵",
    qiangge = "强哥",
}

local function shortContactName(nid, raw)
    return SHORT_NPC_NAMES[nid] or UITheme.Utf8Trunc(raw or "", 5)
end

local PhoneAvatar = UI.Widget:Extend("PhoneAvatarWidget")
function PhoneAvatar:Init(props)
    props = props or {}
    local src = props.src or ""
    local alpha = props.alpha or 1.0
    local locked = props.locked or false
    local urgent = props.urgent or false
    props.src = nil
    props.alpha = nil
    props.locked = nil
    props.urgent = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._alpha = alpha
    self._locked = locked
    self._urgent = urgent
end
function PhoneAvatar:SetSource(src, alpha, locked, urgent)
    self._src = UITheme.ResolvePath(src or "")
    if alpha ~= nil then self._alpha = alpha end
    if locked ~= nil then self._locked = locked end
    if urgent ~= nil then self._urgent = urgent end
end
function PhoneAvatar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local r = math.min(12, l.w * 0.22)
    nvgSave(nvg)
    -- 柔和浅蓝灰阴影
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y + 1.5, l.w, l.h, r)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, l.x, l.y, l.w, l.h, r, 6,
        nvgRGBA(36, 66, 118, 42), nvgRGBA(36, 66, 118, 0)))
    nvgFill(nvg)

    -- 清晰明亮的彩色柔光圆角底托，完美衬托日系透明二次元立绘
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
    if self._locked then
        nvgFillColor(nvg, nvgRGBA(222, 230, 242, 230))
    elseif self._urgent then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + l.h,
            nvgRGBA(255, 244, 212, 255), nvgRGBA(255, 230, 178, 255)))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + l.h,
            nvgRGBA(208, 228, 255, 255), nvgRGBA(236, 245, 255, 255)))
    end
    nvgFill(nvg)

    UITheme.DrawImageRounded(nvg, self._src, l.x + 1, l.y + 1, l.w - 2, l.h - 2, math.max(2, r - 1), self._alpha or 1.0, "contain")
    if self._locked then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
        nvgFillColor(nvg, nvgRGBA(212, 222, 238, 128))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeWidth(nvg, 1.5)
    if self._locked then
        nvgStrokeColor(nvg, nvgRGBA(178, 192, 214, 215))
    elseif self._urgent then
        nvgStrokeColor(nvg, nvgRGBA(236, 162, 28, 255))
    else
        nvgStrokeColor(nvg, nvgRGBA(140, 176, 226, 248))
    end
    nvgStroke(nvg)
end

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
    UITheme.DrawImageRounded(nvg, self._src, x, y, w, h, r, 1.0, "cover")
    if self._warm then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, r)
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
-- 2. 联系人动态消息 & 真实聊天记录初始化
-- ---------------------------------------------------------------------------
local function getContactPreviewAndDefaultOpener(s, nid)
    local p1 = s and s.p1 or {}
    local bestK, bestP = Market.GetBestCurrency(s)
    local bestName = Market.GetCurrencyName(bestK)
    local loan = p1.loan or {}

    if nid == "mom" then
        if (p1.totalSentMom or 0) > 0 then
            return "钱收到啦，在外面按时吃热饭",
                "「钱妈收到啦，别舍不得吃热饭！」"
        end
        return "降温了，在外面别总啃泡面",
            "「降温啦，按时吃点热饭，早点睡。」"
    elseif nid == "baoge" then
        if (loan.totalOwed or 0) > 0 then
            return string.format("待还 ¥%d（按日服务费）", math.floor(loan.totalOwed), (loan.dailyRate or 0.12) * 100),
                string.format("「账上还欠 ¥%d，第%d天到期，抓紧还！」", math.floor(loan.totalOwed), loan.dueDay or (s.day + 3))
        end
        return "手头紧随时周转，分钟到账",
            "「手头紧随时借几百周转，服务费按规矩走！」"
    elseif nid == "abiao" then
        return string.format("今日%s高收 ¥%.2f/万", bestName, bestP),
            string.format("「今儿【%s】紧俏 ¥%.2f/万！满0.5万找我秒结。」", bestName, bestP)
    elseif nid == "laowang" then
        if (s.chapter or 0) >= 4 or (s.pandian and s.pandian.unlocked) then
            return "28台机我想转手盘出，来聊聊？",
                "「腰扛不住了，28台机想一口价盘出，详谈！」"
        end
        return "包夜走卡划算，好好搬砖攒本金",
            "「好好干！攒够本金我教你店里的生意经。」"
    elseif nid == "xiaoliu" then
        return "机子卡顿喊我，给你切专线",
            "「哪台掉帧喊我，给你切千兆专线！」"
    elseif nid == "bosslady" then
        return string.format("暖心连麦 · 粉丝 %d", p1.companionFans or 0),
            "「嗓子稳住！攒够120粉就有大哥刷礼物！」"
    elseif nid == "haoge" then
        return "开播喊哥，给你刷火箭顶榜",
            "「粉丝起来后提前摇我，哥来你直播间刷火箭！」"
    elseif nid == "feijie" then
        return "每天给你留一单+30%高价急单",
            "「每天找我领+30%高价急单，别连跪丢押金。」"
    elseif nid == "kshen" then
        return "今天摸金高产路线发你？",
            "「八宝粥单开专注玩，开局问我领隐藏点位！」"
    elseif nid == "laoli" then
        return "淘咸鱼外设找我领85折券",
            "「买外设前找我领85折内购券！」"
    elseif nid == "laozhao" then
        return "《梦幻》五开号给你内部88折",
            "「五开成品号原价¥5800，找我拿88折直省¥696！」"
    elseif nid == "qiangge" then
        return "多开注意防封间隔，别硬顶",
            "「防封重在分屏错峰，别硬顶封号潮！」"
    end
    return "最近搬砖手气如何？", "「最近在极速网吧搬砖还顺吗？」"
end

local function ensureChatSeeded(s, nid)
    if not s or not s.p1 or not nid then return {} end
    s.p1.phoneLogs = s.p1.phoneLogs or {}
    local logs = s.p1.phoneLogs[nid]
    if not logs or #logs == 0 then
        local _, opener = getContactPreviewAndDefaultOpener(s, nid)
        local script = Npcs.PHONE_CHATS and Npcs.PHONE_CHATS[nid]
        local line = (script and script.npcLine) and ("「" .. script.npcLine .. "」") or opener
        logs = { { from = "npc", text = line } }
        s.p1.phoneLogs[nid] = logs
    end
    return logs
end

local function appendChat(s, nid, from, text)
    if not s or not s.p1 or not nid or not text then return end
    ensureChatSeeded(s, nid)
    local logs = s.p1.phoneLogs[nid]
    logs[#logs + 1] = { from = from, text = tostring(text) }
    while #logs > MAX_CHAT_SLOTS do table.remove(logs, 1) end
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

    local scr = vcScript_ or Npcs.MOM_VIDEO_SCRIPT
    if vcResponded_ then
        refs.vcSubLbl:SetText(string.format("你：%s\n妈：%s", vcReplyMe_, vcReplyMom_))
        setVis(refs.vcReplyBox, false)
        setVis(refs.vcDoneNote, true)
    else
        refs.vcSubLbl:SetText("妈：" .. (scr.opener or Npcs.MOM_VIDEO_SCRIPT.opener))
        for ci, btn in ipairs(refs.vcChoiceBtns or {}) do
            local ch = scr.choices and scr.choices[ci]
            if ch and btn.SetLabel then btn:SetLabel(ch.text) end
        end
        setVis(refs.vcReplyBox, true)
        setVis(refs.vcDoneNote, false)
    end
end

function PhoneModal.StartMomVideoCall()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return false end
    local rec = ensureDailyRec(s, "mom")
    if rec.videoDay == s.day then
        State.Toast("今天已视频报过平安")
        return false
    end
    vcActive_ = true
    vcElapsed_ = 1.0
    vcResponded_ = false
    vcReplyMom_ = ""
    vcReplyMe_ = ""
    vcScript_ = NpcStories.PickMomCall(s)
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
            QQBus.RecordPlayerContact(s, "npc:mom")
            s.npcs.mom.trust = State.Clamp((s.npcs.mom.trust or 50) + 5)
            Needs.ApplyFx(s, { mo = 8 })
            appendChat(s, "mom", "sys", "视频通话结束 · 已报平安")
            appendChat(s, "mom", "npc", "「你精神足妈就安心！早点歇。」")
            Audio.Play("wb_click")
            State.Float("视频报平安 心情+8", "green")
            State.Toast("报过平安（心情+8，好感+5）")
            State.Bump(s)
            if callbacksRef.onAction then callbacksRef.onAction() end
        end
    end
    viewMode_ = "chat"
    PhoneModal.Refresh()
end

local function findOfferForNpc(s, nid)
    local bd = s and s.p1 and s.p1.boostDispatch
    if not bd then return nil end
    for _, o in ipairs(bd.offers or {}) do
        if (o.senderId or "feijie") == nid then return o end
    end
    if bd.active and (bd.active.senderId or "feijie") == nid then
        return bd.active
    end
    return nil
end

local pbPreloaded_ = false
local BOSS_PORTRAITS = {
    "Textures/ui_hd/portraits/boss_01.png",
    "Textures/ui_hd/portraits/boss_02.png",
    "Textures/ui_hd/portraits/boss_03.png",
    "Textures/ui_hd/portraits/boss_04.png",
    "Textures/ui_hd/portraits/boss_05.png",
    "Textures/ui_hd/portraits/boss_06.png",
    "Textures/ui_hd/portraits/boss_07.png",
    "Textures/ui_hd/portraits/boss_08.png",
}

function PhoneModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    callbacksRef = callbacks or {}

    -- -----------------------------------------------------------------------
    -- 1. 联系人 & 新好友申请 双Tab列表视图 (viewMode_ = "list")
    -- -----------------------------------------------------------------------
    local titleListLbl = UI.Label {
        text = "企聊 · 联系人", fontSize = 14.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap",
    }
    local closeListBtn = UITheme.Button {
        text = "×", variant = "slate", accent = "cyan", width = 28, height = 28, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
    }

    refs.tabFriendsBtn = UITheme.Button {
        text = "好友 (4)", variant = "light_blue", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); listTab_ = "friends"; PhoneModal.Refresh() end,
    }
    refs.tabReqDot = UITheme.RedDot { right = 4, top = 2 }
    refs.tabReqBtn = UITheme.Button {
        text = "新朋友", variant = "light_slate", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); listTab_ = "requests"; PhoneModal.Refresh() end,
    }
    local reqBtnWrap = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 30, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = { refs.tabReqBtn, refs.tabReqDot },
    }
    local storiesBtn = UITheme.Button {
        id = "qqStories", text = "小剧场", variant = "light_pink", flexGrow = 1, flexBasis = 0,
        height = 30, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function()
            Audio.Play("wb_click")
            viewMode_ = "stories"
            storyApi_.open()
            PhoneModal.Refresh()
        end,
    }
    local listTabBar = UI.Row {
        width = "100%", height = 30, gap = 6, flexShrink = 0,
        children = { refs.tabFriendsBtn, reqBtnWrap, storiesBtn },
    }

    local friendNodes = {}
    local reqNodes = {}
    local lockedNodes = {}

    local function makeGroupHdr(txt, col)
        return UI.Label {
            text = txt, fontSize = 11, fontWeight = "bold", color = col or UITheme.PL.blue,
            width = "100%", paddingHorizontal = 4, paddingTop = 4, paddingBottom = 1, whiteSpace = "nowrap", overflow = "hidden",
        }
    end

    -- 分组 -1（特别关心置顶）：女友莉莉
    refs.lilyEntryHdr = makeGroupHdr("▼ 特别关心 (1)", UITheme.PL.pink)
    friendNodes[#friendNodes + 1] = refs.lilyEntryHdr
    refs.lilyEntryDot = UITheme.RedDot { right = -3, top = -3 }
    refs.lilyEntryAvatar = PhoneAvatar { src = GirlfriendData.AVATAR, width = 40, height = 40, urgent = false }
    refs.lilyEntryTag = UI.Label { text = "恋爱中", fontSize = 11, fontWeight = "bold", color = UITheme.PL.pink, whiteSpace = "nowrap", flexShrink = 0 }
    local lilyEntryRow = UI.Panel {
        id = "qqLily",
        width = "100%", height = 52, paddingHorizontal = 10, paddingVertical = 4, gap = 9,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "light_card_pink" },
            UI.Panel {
                width = 40, height = 40, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible", flexShrink = 0,
                children = {
                    refs.lilyEntryAvatar,
                    refs.lilyEntryDot,
                },
            },
            UI.Label {
                text = "莉莉 · 女友", fontSize = 13, fontWeight = "bold", color = UITheme.PL.text,
                flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
            },
            refs.lilyEntryTag,
        },
        onClick = function()
            Audio.Play("wb_click")
            local s = stateRef and stateRef()
            if s then Girlfriend.MarkRead(s) end
            viewMode_ = "girlfriend"
            if girlfriendApi_ and girlfriendApi_.openChat then girlfriendApi_.openChat() end
            PhoneModal.Refresh()
            if callbacksRef.onAction then callbacksRef.onAction() end
        end,
    }
    friendNodes[#friendNodes + 1] = lilyEntryRow

    -- 分组 0（置顶）：群聊（派单群 / 红包群）
    refs.activeGroupHdr = makeGroupHdr("▼ 群聊 (1)", UITheme.PL.blue)
    friendNodes[#friendNodes + 1] = refs.activeGroupHdr
    refs.groupEntryDot = UITheme.RedDot { right = -3, top = -3 }
    refs.groupEntryTag = UI.Label { text = "286人", fontSize = 11, fontWeight = "bold", color = UITheme.PL.green, whiteSpace = "nowrap", flexShrink = 0 }
    local groupEntryRow = UI.Panel {
        width = "100%", height = 52, paddingHorizontal = 10, paddingVertical = 4, gap = 9,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "light_card_sel" },
            UI.Panel {
                width = 40, height = 40, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible", flexShrink = 0,
                children = {
                    PhoneAvatar { src = "Textures/ui_hd/portraits/npc_feijie.png", width = 40, height = 40, urgent = true },
                    refs.groupEntryDot,
                },
            },
            UI.Label {
                text = "极速搬砖·派单群", fontSize = 13, fontWeight = "bold", color = UITheme.PL.text,
                flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
            },
            refs.groupEntryTag,
        },
        onClick = function()
            Audio.Play("wb_click")
            local s = stateRef and stateRef()
            if s then OrderGroup.MarkRead(s) end
            viewMode_ = "group"
            PhoneModal.Refresh()
            if callbacksRef.onAction then callbacksRef.onAction() end
        end,
    }
    friendNodes[#friendNodes + 1] = groupEntryRow

    refs.rpGroupEntryDot = UITheme.RedDot { right = -3, top = -3 }
    refs.rpGroupEntryAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_haoge.png", width = 40, height = 40, urgent = false }
    refs.rpGroupEntryName = UI.Label {
        text = "极速大佬·庆功群", fontSize = 13, fontWeight = "bold", color = UITheme.PL.text,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.rpGroupEntryTag = UI.Label { text = "红包中", fontSize = 11, fontWeight = "bold", color = UITheme.PL.amber, whiteSpace = "nowrap", flexShrink = 0 }
    refs.rpGroupEntryRow = UI.Panel {
        width = "100%", height = 52, paddingHorizontal = 10, paddingVertical = 4, gap = 9,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "light_card" },
            UI.Panel {
                width = 40, height = 40, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible", flexShrink = 0,
                children = {
                    refs.rpGroupEntryAvatar,
                    refs.rpGroupEntryDot,
                },
            },
            refs.rpGroupEntryName,
            refs.rpGroupEntryTag,
        },
        onClick = function()
            Audio.Play("wb_click")
            PhoneModal.OpenRedPacketGroup()
            if callbacksRef.onAction then callbacksRef.onAction() end
        end,
    }
    setVis(refs.rpGroupEntryRow, false)
    friendNodes[#friendNodes + 1] = refs.rpGroupEntryRow

    -- 4列无边框极简头像网格（仅头像 + 1行短名 + 红点/角标，点进聊天才看详情）
    local function buildAvatarGrid(maxSlots, onSlotClick, opts)
        local rowCount = math.max(1, math.ceil(maxSlots / 4))
        local rows, slots = {}, {}
        for r = 1, rowCount do
            local cols = {}
            for c = 1, 4 do
                local idx = (r - 1) * 4 + c
                local avatar = PhoneAvatar {
                    src = "Textures/ui_hd/portraits/npc_mom.png",
                    width = 56, height = 56,
                    alpha = (opts and opts.locked) and 0.44 or 1.0,
                    locked = (opts and opts.locked) or false,
                }
                local dot = UITheme.RedDot { right = -2, top = -2, size = 11 }
                dot:SetVisible(false)
                local tagLbl = UI.Label { text = "", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" }
                local tagPill = UI.Panel {
                    position = "absolute", left = 2, bottom = 2, height = 13, paddingHorizontal = 4, borderRadius = 4,
                    backgroundColor = { 188, 48, 52, 234 }, justifyContent = "center", alignItems = "center",
                    children = { tagLbl },
                }
                tagPill:SetVisible(false)
                local avatarWrap = UI.Panel {
                    width = 56, height = 56, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    overflow = "visible", flexShrink = 0, pointerEvents = "none",
                    children = { avatar, dot, tagPill },
                }
                local nameLbl = UI.Label {
                    text = "", fontSize = 11, fontWeight = "normal",
                    color = (opts and opts.locked) and UITheme.PL.textDim or UITheme.PL.text,
                    width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden", pointerEvents = "none",
                }
                local slot = { _empty = true, avatar = avatar, dot = dot, tagPill = tagPill, tagLbl = tagLbl, nameLbl = nameLbl }
                local cell = UI.Panel {
                    flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 78,
                    paddingTop = 2, paddingBottom = 2, paddingHorizontal = 2, gap = 4,
                    flexDirection = "column", alignItems = "center", justifyContent = "flex-start",
                    borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = { avatarWrap, nameLbl },
                    onClick = function()
                        if slot._empty or not onSlotClick then return end
                        onSlotClick(slot)
                    end,
                }
                slot.cell = cell
                cols[c] = cell
                slots[idx] = slot
            end
            local rowPanel = UI.Row { width = "100%", height = 78, gap = 6, flexShrink = 0, children = cols }
            rows[r] = rowPanel
        end
        return { rows = rows, slots = slots }
    end

    local function openContactSlot(slot)
        local kind = slot and slot._kind
        if not kind then return end
        local s = stateRef and stateRef()
        Audio.Play("wb_click")
        pickingTopic_ = false
        lifeTopicOpen_ = false
        loanPanelOpen_ = false
        if kind == "crew" then
            selectedCrewId_ = slot._memberId
            if s then QQBus.MarkCrewRead(s, selectedCrewId_) end
            viewMode_ = "crew_chat"
        elseif kind == "pb" then
            selectedNpcId_ = slot._bossId
            local b = s and PrivateBoss.GetBoss(s, selectedNpcId_)
            if b then b.unread = false end
            viewMode_ = "chat"
        elseif kind == "patron" then
            selectedPatronId_ = slot._patronId
            if s then QQBus.MarkPatronRead(s, selectedPatronId_) end
            viewMode_ = "patron_chat"
        elseif kind == "life" then
            selectedLifeId_ = slot._lifeId
            if s then LifeFriends.MarkRead(s, selectedLifeId_) end
            viewMode_ = "life_chat"
        elseif kind == "npc" then
            selectedNpcId_ = slot._npcId
            loanPanelOpen_ = (selectedNpcId_ == "baoge")
            if s and s.npcs and s.npcs[selectedNpcId_] then s.npcs[selectedNpcId_].unread = false end
            viewMode_ = "chat"
        end
        PhoneModal.Refresh()
        if callbacksRef.onAction then callbacksRef.onAction() end
    end

    -- 分组 1：常用联系人（仅玩家主动连续/高频发消息才会升入此处）
    refs.freqGroupHdr = makeGroupHdr("▼ 常用联系人 (0)", UITheme.PL.gold)
    friendNodes[#friendNodes + 1] = refs.freqGroupHdr
    refs.freqEmptyLbl = UI.Label {
        text = "常主动发消息的好友会自动升入此处",
        fontSize = 11, color = UITheme.PL.textDim, width = "100%", paddingHorizontal = 6, paddingVertical = 4,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    friendNodes[#friendNodes + 1] = refs.freqEmptyLbl
    refs.freqGrid = buildAvatarGrid(20, openContactSlot)
    for _, rp in ipairs(refs.freqGrid.rows) do friendNodes[#friendNodes + 1] = rp end

    -- 分组 2：好友（所有普通生活好友、网吧熟人、打手、老板与行业联系人）
    refs.friendGroupHdr = makeGroupHdr("▼ 好友 (0)", UITheme.PL.blue)
    friendNodes[#friendNodes + 1] = refs.friendGroupHdr
    refs.friendGrid = buildAvatarGrid(56, openContactSlot)
    for _, rp in ipairs(refs.friendGrid.rows) do friendNodes[#friendNodes + 1] = rp end

    local npcGridCap = math.max(12, math.ceil(#(Npcs.ORDER or {}) / 4) * 4)

    -- 新朋友标签页：精简白卡申请 + 待解锁4列头像图鉴
    for ri = 1, MAX_PB_REQ_SLOTS do
        local rAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/boss_01.png", width = 44, height = 44, flexShrink = 0 }
        local rName = UI.Label { text = "私人老板", fontSize = 13, fontWeight = "bold", color = UITheme.PL.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local rFrom = UI.Label { text = "水吧私客申请", fontSize = 10.5, color = UITheme.PL.blue, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local accBtn = UITheme.Button {
            text = "通过", variant = "light_blue", width = 58, height = 30, fontSize = 12, fontWeight = "bold", paddingHorizontal = 4, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local card = refs.pbReqCards[ri]
                if s and card and card._bossId and PrivateBoss.AcceptFriend(s, card._bossId) then
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        local ignBtn = UITheme.Button {
            text = "忽略", variant = "light_slate", width = 48, height = 30, fontSize = 11, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local card = refs.pbReqCards[ri]
                if s and card and card._bossId then
                    PrivateBoss.IgnoreFriend(s, card._bossId)
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        local reqCard = UI.Panel {
            width = "100%", height = 60, paddingHorizontal = 8, paddingVertical = 6, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "light_card" },
                rAvatar,
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { rName, rFrom } },
                UI.Row { gap = 4, flexShrink = 0, children = { accBtn, ignBtn } },
            },
        }
        refs.pbReqCards[ri] = { card = reqCard, rAvatar = rAvatar, rName = rName, rFrom = rFrom, _bossId = nil }
        reqNodes[#reqNodes + 1] = reqCard
    end

    for pi = 1, MAX_PATRON_REQ_SLOTS do
        local rAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_suwanqing.png", width = 44, height = 44, flexShrink = 0 }
        local rName = UI.Label { text = "网吧熟人", fontSize = 13, fontWeight = "bold", color = UITheme.PL.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local rFrom = UI.Label { text = "亲密度达标", fontSize = 10.5, color = UITheme.PL.blue, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local accBtn = UITheme.Button {
            text = "通过", variant = "light_blue", width = 62, height = 32, fontSize = 12, fontWeight = "bold", paddingHorizontal = 4, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local slot = refs.patronReqCards[pi]
                if not s or not slot or not slot._patronId then return end
                if QQBus.AcceptPatronFriend(s, slot._patronId, Crew, Npcs) then
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        local reqCard = UI.Panel {
            width = "100%", height = 60, paddingHorizontal = 8, paddingVertical = 6, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "light_card" },
                rAvatar,
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { rName, rFrom } },
                accBtn,
            },
        }
        refs.patronReqCards[pi] = { card = reqCard, rAvatar = rAvatar, rName = rName, rFrom = rFrom, _patronId = nil }
        reqNodes[#reqNodes + 1] = reqCard
    end

    for _, nid in ipairs(Npcs.ORDER or {}) do
        local cfg = Npcs.Get(nid)
        local rAvatar = PhoneAvatar { src = "Textures/ui_hd/" .. cfg.portrait, width = 44, height = 44, flexShrink = 0 }
        local rName = UI.Label { text = cfg.name, fontSize = 13, fontWeight = "bold", color = UITheme.PL.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local rFrom = UI.Label { text = cfg.role or "行业人脉", fontSize = 10.5, color = UITheme.PL.blue, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local acceptBtn = UITheme.Button {
            text = "通过", variant = "light_blue", width = 62, height = 32, fontSize = 12, fontWeight = "bold", paddingHorizontal = 4, flexShrink = 0,
            onClick = function()
                if ge().AcceptFriend(nid) then
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        local reqCard = UI.Panel {
            width = "100%", height = 60, paddingHorizontal = 8, paddingVertical = 6, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "light_card" },
                rAvatar,
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { rName, rFrom } },
                acceptBtn,
            },
        }
        refs.reqCards[nid] = reqCard
        reqNodes[#reqNodes + 1] = reqCard
    end

    refs.lockedGrid = buildAvatarGrid(npcGridCap, function(slot)
        if not slot._unlockHint then return end
        State.Toast(slot._npcName .. "：" .. slot._unlockHint)
    end, { locked = true })
    for _, rp in ipairs(refs.lockedGrid.rows) do lockedNodes[#lockedNodes + 1] = rp end

    refs.friendsScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 6, children = friendNodes } },
    }

    refs.reqEmptyLbl = UI.Label {
        text = "暂无新申请",
        fontSize = 11.5, color = UITheme.PL.textSub, width = "100%", textAlign = "center", paddingVertical = 6,
    }
    refs.lockedHeaderLbl = UI.Label {
        text = "▼ 未解锁人脉（点头像看条件）",
        fontSize = 11, fontWeight = "bold", color = UITheme.PL.gold, width = "100%", paddingHorizontal = 4, paddingTop = 4,
    }
    local reqScrollKids = {}
    for _, c in ipairs(reqNodes) do reqScrollKids[#reqScrollKids + 1] = c end
    reqScrollKids[#reqScrollKids + 1] = refs.reqEmptyLbl
    reqScrollKids[#reqScrollKids + 1] = refs.lockedHeaderLbl
    for _, c in ipairs(lockedNodes) do reqScrollKids[#reqScrollKids + 1] = c end

    refs.requestsPanel = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 6,
        children = {
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                children = { UI.Column { width = "100%", gap = 6, children = reqScrollKids } },
            },
            UITheme.Button {
                text = "企聊群扩列（每日1次）", variant = "light_blue", width = "100%", height = 38, fontSize = 13, fontWeight = "bold", flexShrink = 0,
                onClick = function()
                    ge().ShakeForNewFriend()
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end,
            },
        },
    }

    refs.listView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 6,
        children = {
            listTabBar,
            refs.friendsScroll,
            refs.requestsPanel,
        },
    }

    -- -----------------------------------------------------------------------
    -- 2. 真实时间线多气泡对话子界面 + 豹哥应急周转面板 (viewMode_ = "chat")
    -- -----------------------------------------------------------------------
    refs.chatTitle = UI.Label { text = "老家妈妈", fontSize = 13.5, fontWeight = "bold", color = UITheme.PL.text, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.chatTrust = UI.Label { text = "好感50", fontSize = 10.5, fontWeight = "bold", color = UITheme.PL.green, whiteSpace = "nowrap" }
    refs.chatAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_mom.png", width = 44, height = 44, flexShrink = 0 }
    refs.chatRole = UI.Label { text = "", fontSize = 9.5, color = UITheme.PL.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }

    local chatSlotRows = {}
    for si = 1, MAX_CHAT_SLOTS do
        local lbl = UI.Label { text = "", fontSize = 11, color = UITheme.PL.text, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
        local bubble = UI.Panel {
            width = "92%", maxWidth = "92%", paddingHorizontal = 9, paddingVertical = 6,
            borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
            borderRadius = 10, backgroundColor = UITheme.PL.bubbleOtherBg,
            children = { lbl },
        }
        local row = UI.Row {
            width = "100%", flexShrink = 0, justifyContent = "flex-start",
            children = { bubble },
        }
        refs.chatSlots[si] = { row = row, bubble = bubble, lbl = lbl }
        chatSlotRows[si] = row
    end

    refs.chatScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        borderRadius = 10, backgroundColor = UITheme.PL.chatBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
        children = { UI.Column { width = "100%", padding = 6, gap = 6, children = chatSlotRows } },
    }

    -- 豹哥应急周转欠款提示条 / 飞姐派单横幅
    refs.loanBannerIcon = UITheme.VectorIcon { kind = "warn", width = 13, height = 13, flexShrink = 0 }
    refs.loanBannerLbl = UI.Label {
        text = "无待还 · 含10%服务费 · 按日计费", fontSize = 10, fontWeight = "bold", color = UITheme.PL.red,
        flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.loanBanner = UI.Panel {
        width = "100%", height = 24, paddingHorizontal = 6, gap = 5, flexDirection = "row", justifyContent = "center", alignItems = "center", flexShrink = 0,
        borderRadius = 6, borderWidth = 1, borderColor = { 226, 98, 108, 210 }, backgroundColor = { 255, 236, 238, 250 },
        children = { refs.loanBannerIcon, refs.loanBannerLbl },
    }

    local borrowRowBtns = {}
    for bi, tier in ipairs({
        { id = "l500",  lbl = "借¥500(实450)" },
        { id = "l1500", lbl = "借¥1.5k(实1350)" },
        { id = "l4000", lbl = "借¥4k(实3600)" },
    }) do
        local tId = tier.id
        local btn = UITheme.Button {
            text = tier.lbl, variant = "gold", flexGrow = 1, flexBasis = 0, minWidth = 0, height = 30, fontSize = 9.5, paddingHorizontal = 2,
            onClick = function()
                if ge().BorrowLoan(tId) then
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        refs.loanBorrowBtns[bi] = { id = tId, btn = btn }
        borrowRowBtns[bi] = btn
    end
    refs.loanRepayPartBtn = UITheme.Button {
        text = "还 ¥300", variant = "light_blue", flexGrow = 1, flexBasis = 0, minWidth = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            if ge().RepayLoan(300) then
                if callbacksRef.onAction then callbacksRef.onAction() end
                PhoneModal.Refresh()
            end
        end,
    }
    refs.loanRepayAllBtn = UITheme.Button {
        text = "全额结清欠款", variant = "light_green", flexGrow = 1.2, flexBasis = 0, minWidth = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            local owed = s and s.p1 and s.p1.loan and s.p1.loan.totalOwed or 0
            if owed > 0 and ge().RepayLoan(owed) then
                if callbacksRef.onAction then callbacksRef.onAction() end
                PhoneModal.Refresh()
            end
        end,
    }
    refs.loanPanel = UI.Column {
        width = "100%", gap = 4, padding = 5, flexShrink = 0,
        borderRadius = 8, backgroundColor = { 255, 245, 247, 252 }, borderWidth = 1, borderColor = { 226, 98, 108, 210 },
        children = {
            UI.Row { width = "100%", gap = 4, children = borrowRowBtns },
            UI.Row { width = "100%", gap = 5, children = { refs.loanRepayPartBtn, refs.loanRepayAllBtn } },
        },
    }

    for ti = 1, 2 do
        local idx = ti
        refs.topicBtns[idx] = UITheme.Button {
            text = "话题" .. idx, variant = (idx == 1) and "light_blue" or "gold", width = "100%", height = 30, fontSize = 10.5, paddingHorizontal = 6,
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
                QQBus.RecordPlayerContact(s, "npc:" .. tostring(selectedNpcId_))
                local gainTr = math.max(1, math.floor((ch.trustDelta or 4) * Skills.TrustGainMul(s) + 0.5))
                if s.npcs[selectedNpcId_] then
                    s.npcs[selectedNpcId_].trust = State.Clamp((s.npcs[selectedNpcId_].trust or 10) + gainTr)
                end
                if ch.fx then Needs.ApplyFx(s, ch.fx) end
                -- 真实时间线：先压入玩家发出的消息，紧接在下方压入对方回复！
                appendChat(s, selectedNpcId_, "me", "「" .. ch.text .. "」")
                appendChat(s, selectedNpcId_, "npc", "「" .. ch.reply .. "」")
                pickingTopic_ = false
                Audio.Play("wb_click")
                State.Toast(string.format("%s已回复你（好感+%d）", Npcs.Get(selectedNpcId_).name, gainTr))
                State.Bump(s)
                if callbacksRef.onAction then callbacksRef.onAction() end
                PhoneModal.Refresh()
            end,
        }
    end
    refs.topicBox = UI.Column { width = "100%", gap = 4, flexShrink = 0, children = refs.topicBtns }

    refs.btnSecondary = UITheme.Button {
        text = "发消息聊聊", variant = "light_blue", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            local rec = ensureDailyRec(s, selectedNpcId_)
            if rec.chatDay == s.day then
                State.Toast("今天跟" .. Npcs.Get(selectedNpcId_).name .. "已经聊过近况了，明天再来")
                return
            end
            Audio.Play("wb_click")
            loanPanelOpen_ = false
            pickingTopic_ = not pickingTopic_
            PhoneModal.Refresh()
        end,
    }
    refs.btnPrimary = UITheme.Button {
        text = "主要操作", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            local st = s.npcs[selectedNpcId_]
            if st then st.unread = false end
            local rec = ensureDailyRec(s, selectedNpcId_)

            if selectedNpcId_ == "feijie" or selectedNpcId_ == "kshen" or selectedNpcId_ == "bosslady" or selectedNpcId_ == "haoge" then
                local ordNow = findOfferForNpc(s, selectedNpcId_)
                if ordNow then
                    if callbacksRef.onClaimQQOrder then
                        callbacksRef.onClaimQQOrder(ordNow.uid)
                    elseif callbacksRef.onAcceptBoostOrder then
                        callbacksRef.onAcceptBoostOrder(true)
                    end
                    return
                end
            end

            if selectedNpcId_ == "mom" then
                if s.cash >= 200 then
                    QQBus.RecordPlayerContact(s, "npc:mom")
                    s.cash = s.cash - 200
                    s.p1.totalSentMom = (s.p1.totalSentMom or 0) + 200
                    local trGain = math.max(1, math.floor(15 * Skills.TrustGainMul(s) + 0.5))
                    st.trust = State.Clamp((st.trust or 50) + trGain)
                    s.p1.st.mo = State.Clamp(s.p1.st.mo + 18)
                    appendChat(s, "mom", "me", "「妈，给你转 ¥200 买点水果！」")
                    appendChat(s, "mom", "npc", "「收到啦！自己多留着钱吃热饭！」")
                    Audio.Play("wb_cash")
                    State.Float("孝心 +¥200", "amber")
                    State.Toast("已给妈转 ¥200，心情+18")
                else
                    PhoneModal.StartMomVideoCall()
                    return
                end
            elseif selectedNpcId_ == "baoge" then
                Audio.Play("wb_click")
                pickingTopic_ = false
                loanPanelOpen_ = not loanPanelOpen_
                PhoneModal.Refresh()
                return
            elseif selectedNpcId_ == "abiao" then
                local bestK = Market.GetBestCurrency(s)
                PhoneModal.OpenApp("market", bestK)
                return
            elseif selectedNpcId_ == "laowang" then
                if (s.chapter or 0) >= 4 or (s.pandian and s.pandian.unlocked) then
                    ModalNav.Navigate(function() PhoneModal.Close() end,
                        function() PhoneModal.Open("laowang") end,
                        function()
                            if callbacksRef.onOpenPanDian then callbacksRef.onOpenPanDian() end
                        end, "phone")
                    return
                elseif rec.actDay == s.day then
                    State.Toast("今天已经向王哥打听过店情啦")
                    return
                else
                    rec.actDay = s.day
                    QQBus.RecordPlayerContact(s, "npc:laowang")
                    local trGain = math.max(1, math.floor(4 * Skills.TrustGainMul(s) + 0.5))
                    st.trust = State.Clamp((st.trust or 15) + trGain)
                    Needs.ApplyFx(s, { mo = 4 })
                    appendChat(s, "laowang", "me", "「王哥，网吧上座率咋稳住的？」")
                    appendChat(s, "laowang", "npc", "「留住回头客，做好水吧补给就行（好感+" .. trGain .. "）。」")
                    Audio.Play("wb_click")
                    State.Toast("向王哥请教经营（好感+" .. trGain .. "）")
                end
            elseif selectedNpcId_ == "xiaoliu" then
                if rec.actDay == s.day then
                    State.Toast("今日专线已生效")
                    return
                end
                rec.actDay = s.day
                QQBus.RecordPlayerContact(s, "npc:" .. tostring(selectedNpcId_))
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.liuBoostSlices = 4
                local trGain = math.max(1, math.floor(3 * Skills.TrustGainMul(s) + 0.5))
                st.trust = State.Clamp((st.trust or 20) + trGain)
                appendChat(s, "xiaoliu", "me", "「刘哥，帮我切条千兆专线呗！」")
                appendChat(s, "xiaoliu", "npc", "「搞定！2小时全游戏效率 +8%！」")
                Audio.Play("wb_upgrade")
                State.Float("专线提速 +8%", "cyan")
                State.Toast("专线已开：2小时搬砖效率 +8%")
            elseif selectedNpcId_ == "bosslady" then
                if rec.actDay == s.day then
                    State.Toast("今日推流已开启")
                    return
                end
                rec.actDay = s.day
                QQBus.RecordPlayerContact(s, "npc:" .. tostring(selectedNpcId_))
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.bossladySlices = 4
                local trGain = math.max(1, math.floor(3 * Skills.TrustGainMul(s) + 0.5))
                st.trust = State.Clamp((st.trust or 10) + trGain)
                appendChat(s, "bosslady", "me", "「姐，帮《暖心》推点新观众进房呗！」")
                appendChat(s, "bosslady", "npc", "「置顶 2 小时！涨粉速度 +40%！」")
                Audio.Play("wb_bigdrop")
                State.Float("连麦引流 +40%", "amber")
                State.Toast("推流已开：2小时涨粉 +40%")
            elseif selectedNpcId_ == "haoge" then
                if rec.actDay == s.day then
                    State.Toast("豪哥今天已蹲房")
                    return
                end
                rec.actDay = s.day
                QQBus.RecordPlayerContact(s, "npc:" .. tostring(selectedNpcId_))
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.haogeSlices = 4
                s.p1.phoneBuffs.haogeRocketGiven = false
                st.trust = State.Clamp((st.trust or 10) + 4)
                appendChat(s, "haoge", "me", "「豪哥，一会儿我《暖心》开麦踩踩房！」")
                appendChat(s, "haoge", "npc", "「妥了！开播2小时流量+60%并刷大火箭！」")
                Audio.Play("wb_bigdrop")
                State.Float("豪哥蹲房! 涨粉+60%", "amber")
                State.Toast("豪哥就位：连麦涨粉+60%，必刷火箭")
            elseif selectedNpcId_ == "feijie" then
                local bd = s.p1.boostDispatch and s.p1.boostDispatch.active
                if bd then
                    if callbacksRef.onAcceptBoostOrder then
                        callbacksRef.onAcceptBoostOrder(true)
                        return
                    end
                elseif rec.actDay == s.day then
                    State.Toast("今日已领过加价券")
                    return
                elseif s.p1.phoneBuffs and s.p1.phoneBuffs.feijieBoostOrder then
                    State.Toast("已有+30%加价券，下笔急单生效")
                    return
                else
                    rec.actDay = s.day
                    QQBus.RecordPlayerContact(s, "npc:feijie")
                    s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                    s.p1.phoneBuffs.feijieBoostOrder = true
                    st.trust = State.Clamp((st.trust or 10) + 3)
                    appendChat(s, "feijie", "me", "「飞姐，下趟急单加点价呗！」")
                    appendChat(s, "feijie", "npc", "「行！下笔《农药》+30%，盯紧企聊群！」")
                    Audio.Play("wb_upgrade")
                    State.Float("下笔急单 +30%", "cyan")
                    State.Toast("飞姐备忘：下笔《农药》奖励 +30%")
                end
            elseif selectedNpcId_ == "kshen" then
                if rec.actDay == s.day then
                    State.Toast("今日已领摸金航线")
                    return
                end
                rec.actDay = s.day
                QQBus.RecordPlayerContact(s, "npc:" .. tostring(selectedNpcId_))
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.kshenSlices = 4
                st.trust = State.Clamp((st.trust or 10) + 4)
                appendChat(s, "kshen", "me", "「K神，今儿《八宝粥》哪肥？」")
                appendChat(s, "kshen", "npc", "「走地二配电房！2小时撤离+6%、大红+3.5%。」")
                Audio.Play("wb_bigdrop")
                State.Float("八宝粥点位+掉率UP", "amber")
                State.Toast("K神路线：2小时撤离+6%，大红+3.5%")
            elseif selectedNpcId_ == "laoli" then
                if (st.trust or 0) < 25 then
                    State.Toast("需老李好感≥25才给咸鱼85折券")
                    return
                elseif s.p1.phoneBuffs and s.p1.phoneBuffs.gearDiscount then
                    State.Toast("已有咸鱼85折券，先去使用")
                    return
                elseif rec.actDay == s.day then
                    State.Toast("今日已领过渠道券")
                    return
                end
                rec.actDay = s.day
                QQBus.RecordPlayerContact(s, "npc:" .. tostring(selectedNpcId_))
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.gearDiscount = true
                appendChat(s, "laoli", "me", "「李哥，外设推个内部渠道呗！」")
                appendChat(s, "laoli", "npc", "「发你了！出门外设店直接 85 折。」")
                Audio.Play("wb_click")
                State.Toast("获得外设 85 折熟人券")
            elseif selectedNpcId_ == "laozhao" then
                if s.p1.phoneBuffs and s.p1.phoneBuffs.laozhaoDiscount then
                    State.Toast("已有《梦幻》五开88折券")
                    return
                elseif rec.actDay == s.day then
                    State.Toast("今日已领过五开折扣")
                    return
                end
                rec.actDay = s.day
                QQBus.RecordPlayerContact(s, "npc:" .. tostring(selectedNpcId_))
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.laozhaoDiscount = true
                st.trust = State.Clamp((st.trust or 10) + 4)
                appendChat(s, "laozhao", "me", "「赵哥，《梦幻》五开号给个内部价呗！」")
                appendChat(s, "laozhao", "npc", "「批了！88折券到手，立省 ¥696！」")
                Audio.Play("wb_upgrade")
                State.Float("梦幻五开88折券!", "amber")
                State.Toast("获得老赵《梦幻》88折内购券")
            elseif selectedNpcId_ == "qiangge" then
                if rec.actDay == s.day then
                    State.Toast("今日已请教过防封经验")
                    return
                end
                rec.actDay = s.day
                QQBus.RecordPlayerContact(s, "npc:qiangge")
                st.trust = State.Clamp((st.trust or 5) + 3)
                Needs.ApplyFx(s, { mo = 3 })
                appendChat(s, "qiangge", "me", "「强哥，多开咋避开封号潮？」")
                appendChat(s, "qiangge", "npc", "「错峰+分屏隔离，别顶着封号潮三开（好感+3）。」")
                Audio.Play("wb_click")
                State.Toast("习得防封技巧（好感+3）")
            end
            State.Bump(s)
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
    }
    refs.btnRow = UI.Row { width = "100%", height = 34, gap = 6, flexShrink = 0, children = { refs.btnSecondary, refs.btnPrimary } }

    -- 私人老板多步谈单报价按钮区（接不接 -> 报三档价 -> 砍价回击 -> 去订单）
    local pbBtns = {}
    for pbi = 1, 3 do
        local idx = pbi
        local b = UITheme.Button {
            text = "选项", variant = (idx == 1) and "gold" or "cyan",
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 34, fontSize = 10, paddingHorizontal = 2,
            onClick = function()
                local s = stateRef and stateRef()
                local boss = s and PrivateBoss.GetBoss(s, selectedNpcId_)
                local inq = boss and boss.inquiry
                if not s or not boss then return end
                local rng = (callbacksRef.getRng and callbacksRef.getRng()) or ge().rng
                local stage = inq and inq.stage
                if stage == "ask_take" then
                    if seriesPreview_ == inq then
                        if idx == 1 and PrivateBoss.SignSeries(s, boss.id) then
                            QQBus.RecordPlayerContact(s, "pb:" .. tostring(boss.id))
                        end
                        seriesPreview_ = nil
                    elseif idx == 3 then
                        if PrivateBoss.CanOfferSeries(s, boss) then seriesPreview_ = inq end
                    else
                        QQBus.RecordPlayerContact(s, "pb:" .. tostring(boss.id))
                        PrivateBoss.AnswerTake(s, boss.id, idx == 1)
                    end
                elseif stage == "ask_price" then
                    QQBus.RecordPlayerContact(s, "pb:" .. tostring(boss.id))
                    local tKey = (idx == 1 and "low") or ((idx == 2) and "mid") or "high"
                    PrivateBoss.SubmitQuote(s, boss.id, tKey, rng)
                elseif stage == "haggle" then
                    QQBus.RecordPlayerContact(s, "pb:" .. tostring(boss.id))
                    PrivateBoss.ResolveHaggle(s, boss.id, idx == 1, rng)
                elseif stage == "agreed" then
                    PhoneModal.Close()
                    if callbacksRef.onOpenOrders then callbacksRef.onOpenOrders() end
                    return
                else
                    Audio.Play("wb_click")
                    viewMode_ = "list"
                end
                if callbacksRef.onAction then callbacksRef.onAction() end
                PhoneModal.Refresh()
            end,
        }
        refs.pbChoiceBtns[idx] = b
        pbBtns[idx] = b
    end
    refs.pbNegBox = UI.Row { width = "100%", height = 34, gap = 4, flexShrink = 0, children = pbBtns }

    refs.feijieFavorLbl = UI.Label {
        text = "5天好单先私发", fontSize = 10.5, fontWeight = "bold", color = UITheme.PL.textSub,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.feijieFavorBtn = UITheme.Button {
        text = "青睐5天", variant = "light_blue", width = 76, height = 24, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            local ab = s and State.EnsureAdBuffs(s)
            if ab and (ab.feijieFavorDays or 0) > 0 then
                State.Toast("飞姐青睐生效中（剩" .. ab.feijieFavorDays .. "天）")
                return
            end
            AdService.ShowRewardAd("feijie_favor", "5天内肥单优先私发给你", function()
                ge().ActivateFeijieFavorAd()
                PhoneModal.Refresh()
                if callbacksRef.onAction then callbacksRef.onAction() end
            end)
        end,
    }
    refs.feijieFavorBar = UI.Panel {
        width = "100%", height = 30, paddingHorizontal = 8, gap = 6, flexShrink = 0,
        flexDirection = "row", alignItems = "center", borderRadius = 8,
        backgroundColor = { 255, 248, 228, 245 }, borderWidth = 1, borderColor = { 236, 186, 86, 200 },
        children = { refs.feijieFavorLbl, refs.feijieFavorBtn },
    }
    setVis(refs.feijieFavorBar, false)

    refs.feijiePrivTitle = UI.Label {
        text = "【私发肥单】", fontSize = 10.5, fontWeight = "bold", color = { 186, 84, 18, 255 },
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.feijiePrivSub = UI.Label {
        text = "押¥0 · 赚¥0", fontSize = 10, color = UITheme.PL.textSub, whiteSpace = "nowrap",
    }
    refs.feijiePrivTakeBtn = UITheme.Button {
        text = "私下接单", variant = "gold", width = 64, height = 26, fontSize = 10, paddingHorizontal = 3,
        onClick = function()
            if callbacksRef.onAcceptBoostOrder then callbacksRef.onAcceptBoostOrder(true) end
        end,
    }
    refs.feijiePrivPassBtn = UITheme.Button {
        text = "转群里", variant = "light_slate", width = 52, height = 26, fontSize = 10, paddingHorizontal = 3,
        onClick = function()
            local sNow = stateRef and stateRef()
            local ordNow = sNow and findOfferForNpc(sNow, "feijie")
            if ordNow and ordNow.privateToPlayer then
                ge().PassFeijiePrivateOrder(ordNow.uid)
                PhoneModal.Refresh()
                if callbacksRef.onAction then callbacksRef.onAction() end
            end
        end,
    }
    refs.feijiePrivCard = UI.Panel {
        width = "100%", height = 48, paddingHorizontal = 8, paddingVertical = 4, gap = 5, flexShrink = 0,
        flexDirection = "row", alignItems = "center", borderRadius = 8,
        backgroundColor = { 255, 240, 224, 250 }, borderWidth = 1, borderColor = { 228, 128, 48, 225 },
        children = {
            UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { refs.feijiePrivTitle, refs.feijiePrivSub } },
            refs.feijiePrivTakeBtn,
            refs.feijiePrivPassBtn,
        },
    }
    setVis(refs.feijiePrivCard, false)

    refs.chatView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 5,
        children = {
            UI.Row {
                id = "phone_chat_header", width = "100%", height = 28, paddingHorizontal = 2, alignItems = "center", gap = 4, flexShrink = 0,
                children = {
                    UITheme.Button {
                        text = "◀ 返回", variant = "light_slate", width = 64, height = 26, fontSize = 10.5, paddingHorizontal = 4,
                        onClick = function() Audio.Play("wb_click"); pickingTopic_ = false; loanPanelOpen_ = false; viewMode_ = "list"; PhoneModal.Refresh() end,
                    },
                    refs.chatTitle,
                    refs.chatTrust,
                    UITheme.Button {
                        text = "桌面", variant = "light_slate", width = 38, height = 26, fontSize = 10, paddingHorizontal = 2,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.OpenHome() end,
                    },
                    UITheme.Button {
                        text = "×", variant = "light_slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
                    },
                },
            },
            UI.Panel {
                width = "100%", height = 58, padding = 5, gap = 8, flexDirection = "row", alignItems = "center", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "light_card" },
                    refs.chatAvatar,
                    UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, height = "100%", scrollY = true, children = { refs.chatRole } },
                },
            },
            refs.feijieFavorBar,
            refs.feijiePrivCard,
            refs.loanBanner,
            refs.chatScroll,
            refs.loanPanel,
            refs.topicBox,
            refs.btnRow,
            refs.pbNegBox,
        },
    }

    -- -----------------------------------------------------------------------
    -- 3. 老家妈妈模拟真实视频通话子界面 (viewMode_ = "videocall")
    -- -----------------------------------------------------------------------
    refs.vcMomStage = VideoFrameWidget { src = "Textures/ui_hd/portraits/npc_mom.png", width = "100%", height = 210, radius = 12, warmTint = true }
    refs.vcPipStage = VideoFrameWidget { src = "Textures/ui_hd/portraits/avatar_street.png", width = 62, height = 80, radius = 8 }
    refs.vcTimeLbl = UI.Label { text = "● 视频通话中 · 00:01", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.vcSubLbl = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.text, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }

    for ci, ch in ipairs(Npcs.MOM_VIDEO_SCRIPT.choices or {}) do
        local choiceIdx = ci
        refs.vcChoiceBtns[ci] = UITheme.Button {
            text = ch.text, variant = (ci == 1) and "gold" or "cyan", width = "100%", height = 34, fontSize = 11.5,
            onClick = function()
                Audio.Play("wb_click")
                local scr = vcScript_ or Npcs.MOM_VIDEO_SCRIPT
                local activeCh = (scr.choices and scr.choices[choiceIdx]) or ch
                vcResponded_ = true
                vcReplyMe_ = activeCh.meReply
                vcReplyMom_ = activeCh.momReply
                PhoneModal.Refresh()
            end,
        }
    end
    refs.vcReplyBox = UI.Column { width = "100%", gap = 6, children = refs.vcChoiceBtns }
    refs.vcDoneNote = UI.Label {
        text = "妈妈安心啦（点下方红色挂断结束通话）",
        fontSize = 10.5, fontWeight = "bold", color = UITheme.C.amber, width = "100%", textAlign = "center", whiteSpace = "normal",
    }

    refs.videoView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 8,
        children = {
            UI.Panel {
                width = "100%", height = 210, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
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
                        text = "麦已开", variant = "slate", flexGrow = 0.7, flexBasis = 0, height = 38, fontSize = 11,
                        onClick = function() State.Toast("麦克风降噪开启中，妈妈听得很清楚") end,
                    },
                    UITheme.Button {
                        text = "挂断并结算", variant = "red", flexGrow = 1.4, flexBasis = 0, height = 38, fontSize = 12.5,
                        onClick = function() PhoneModal.FinishMomVideoCall() end,
                    },
                },
            },
        },
    }

    -- -----------------------------------------------------------------------
    -- 打手小弟专属聊单与直接派单视图 (crewChatView)
    -- -----------------------------------------------------------------------
    refs.crewChatTitle = UI.Label {
        text = "打手小弟", fontSize = 12.5, fontWeight = "bold", color = UITheme.PL.text,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.crewChatStatus = UI.Label {
        text = "空闲待命", fontSize = 10, fontWeight = "bold", color = UITheme.PL.green, whiteSpace = "nowrap",
    }
    refs.crewChatAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 44, height = 44, flexShrink = 0 }
    refs.crewChatSub = UI.Label {
        text = "专精 · 契约", fontSize = 10, color = UITheme.PL.blue, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.crewChatStats = UI.Label {
        text = "专精80 · 技术80 · 素质80 · 体力100", fontSize = 10, fontWeight = "bold", color = UITheme.PL.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }

    local crewChatSlotsNodes = {}
    for ci = 1, MAX_CREW_CHAT_SLOTS do
        local lbl = UI.Label { text = "", fontSize = 11, color = UITheme.PL.text, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
        local bubble = UI.Panel {
            maxWidth = "92%", paddingHorizontal = 9, paddingVertical = 6,
            borderRadius = 10, backgroundColor = UITheme.PL.bubbleOtherBg,
            borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
            children = { lbl },
        }
        local row = UI.Row { width = "100%", justifyContent = "flex-start", children = { bubble } }
        row:SetVisible(false)
        refs.crewChatSlots[ci] = { row = row, bubble = bubble, lbl = lbl }
        crewChatSlotsNodes[ci] = row
    end

    local crewChatScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 56, scrollY = true,
        paddingHorizontal = 5, paddingVertical = 5, borderRadius = 10,
        backgroundColor = UITheme.PL.chatBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
        children = { UI.Column { width = "100%", gap = 5, children = crewChatSlotsNodes } },
    }

    refs.crewDispatchHdr = UI.Label {
        text = "直接派单（待派订单）", fontSize = 10.5, fontWeight = "bold", color = UITheme.PL.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.crewWorkingLbl = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.PL.blue, width = "100%", whiteSpace = "normal", lineHeight = 1.3,
    }
    refs.crewNoOrderLbl = UI.Label {
        text = "暂无待派订单，先去 企聊 抢单",
        fontSize = 10, color = UITheme.PL.textDim, width = "100%", whiteSpace = "normal", lineHeight = 1.3,
    }
    refs.crewPayAlertBtn = UITheme.Button {
        text = "立即补清欠薪", variant = "danger", width = "100%", height = 28, fontSize = 11,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedCrewId_ then return end
            if Crew.PayOwedWage(s, selectedCrewId_) then
                if callbacksRef.onAction then callbacksRef.onAction() end
                PhoneModal.Refresh()
            end
        end,
    }

    refs.crewPayoutTitle = UI.Label {
        text = "待结账单据", fontSize = 10.5, fontWeight = "bold", color = UITheme.PL.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    local payoutBtns = {}
    for bi = 1, 3 do
        local b = UITheme.Button {
            text = "结账", variant = (bi == 1) and "gold" or ((bi == 2) and "light_green" or "light_slate"),
            flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10, paddingHorizontal = 2,
            onClick = function()
                local s = stateRef and stateRef()
                local uid = refs.crewPayoutUid
                local ch = refs.crewPayoutChoices[bi]
                if not s or not uid or not ch then return end
                if Crew.ResolvePayout(s, uid, ch) then
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        refs.crewPayoutBtns[bi] = b
        payoutBtns[bi] = b
    end
    refs.crewPayoutCard = UI.Panel {
        width = "100%", paddingHorizontal = 7, paddingVertical = 6, gap = 4,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "light_card" },
            refs.crewPayoutTitle,
            UI.Row { width = "100%", height = 28, gap = 4, children = payoutBtns },
        },
    }

    local crewDispatchNodes = { refs.crewDispatchHdr, refs.crewPayoutCard, refs.crewWorkingLbl, refs.crewNoOrderLbl }
    for di = 1, MAX_CREW_DISPATCH_SLOTS do
        local oTitle = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.PL.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local oSub = UI.Label { text = "", fontSize = 9.5, color = UITheme.PL.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local oBtn = UITheme.Button {
            text = "直接派单", variant = "light_blue", width = 66, height = 26, fontSize = 10, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local slot = refs.crewDispatchRows[di]
                if not s or not selectedCrewId_ or not slot or not slot._orderUid then return end
                local ok = Crew.AssignAcceptedOrder(s, selectedCrewId_, slot._orderUid)
                if ok then
                    QQBus.RecordPlayerContact(s, "crew:" .. tostring(selectedCrewId_))
                    s.p1 = s.p1 or {}
                    s.p1.phoneLogs = s.p1.phoneLogs or {}
                    local ck = "crew_" .. tostring(selectedCrewId_)
                    s.p1.phoneLogs[ck] = s.p1.phoneLogs[ck] or {}
                    local logs = s.p1.phoneLogs[ck]
                    logs[#logs + 1] = { from = "me", text = "「直接派单」" .. (slot._orderTitle or "代练单") .. "交给你了，稳稳拿下！" }
                    logs[#logs + 1] = { from = "npc", text = "「收到老板！」马上上号开刷，打完第一时间报喜。" }
                    while #logs > MAX_CREW_CHAT_SLOTS do table.remove(logs, 1) end
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        local dRow = UI.Panel {
            width = "100%", height = 36, paddingHorizontal = 6, paddingVertical = 3, gap = 6,
            flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "light_card" },
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1, justifyContent = "center", children = { oTitle, oSub } },
                oBtn,
            },
        }
        refs.crewDispatchRows[di] = { row = dRow, titleL = oTitle, subL = oSub, btn = oBtn, _orderUid = nil, _orderTitle = nil }
        crewDispatchNodes[#crewDispatchNodes + 1] = dRow
    end
    crewDispatchNodes[#crewDispatchNodes + 1] = refs.crewPayAlertBtn

    refs.crewDispatchBox = UI.Panel {
        width = "100%", paddingHorizontal = 8, paddingVertical = 6, gap = 4, flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "light_card_sel" },
            table.unpack(crewDispatchNodes),
        },
    }

    refs.btnCrewCare = UITheme.Button {
        text = "送热泡面 ¥8", variant = "light_green", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedCrewId_ then return end
            if Crew.CareMember(s, selectedCrewId_) then
                QQBus.RecordPlayerContact(s, "crew:" .. tostring(selectedCrewId_))
                s.p1 = s.p1 or {}
                s.p1.phoneLogs = s.p1.phoneLogs or {}
                local ck = "crew_" .. tostring(selectedCrewId_)
                s.p1.phoneLogs[ck] = s.p1.phoneLogs[ck] or {}
                local logs = s.p1.phoneLogs[ck]
                logs[#logs + 1] = { from = "me", text = "「给你点了桶热泡面加火腿，注意体力！」" }
                logs[#logs + 1] = { from = "npc", text = "「谢老板投喂！」吃饱继续干，状态拉满！" }
                while #logs > MAX_CREW_CHAT_SLOTS do table.remove(logs, 1) end
                if callbacksRef.onAction then callbacksRef.onAction() end
                PhoneModal.Refresh()
            end
        end,
    }
    refs.btnCrewAlt = UITheme.Button {
        text = "订单中心 ›", variant = "light_blue", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5,
        onClick = function()
            Audio.Play("wb_click")
            if callbacksRef.onOpenOrders then callbacksRef.onOpenOrders() end
        end,
    }

    refs.crewChatView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 5,
        children = {
            UI.Row {
                id = "phone_crew_header", width = "100%", height = 28, paddingHorizontal = 2, alignItems = "center", gap = 4, flexShrink = 0,
                children = {
                    UITheme.Button {
                        text = "◀ 返回", variant = "light_slate", width = 64, height = 26, fontSize = 10.5, paddingHorizontal = 4,
                        onClick = function() Audio.Play("wb_click"); viewMode_ = "list"; PhoneModal.Refresh() end,
                    },
                    refs.crewChatTitle,
                    refs.crewChatStatus,
                    UITheme.Button {
                        text = "桌面", variant = "light_slate", width = 38, height = 26, fontSize = 10, paddingHorizontal = 2,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.OpenHome() end,
                    },
                    UITheme.Button {
                        text = "×", variant = "light_slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
                    },
                },
            },
            UI.Panel {
                width = "100%", paddingHorizontal = 8, paddingVertical = 6, gap = 8, flexShrink = 0,
                flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "light_card" },
                    refs.crewChatAvatar,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                        children = { refs.crewChatSub, refs.crewChatStats },
                    },
                },
            },
            crewChatScroll,
            refs.crewDispatchBox,
            UI.Row {
                width = "100%", height = 34, gap = 6, flexShrink = 0,
                children = { refs.btnCrewCare, refs.btnCrewAlt },
            },
        },
    }

    -- -----------------------------------------------------------------------
    -- 网吧熟人 / 前台苏晚晴 企聊 对话视图 (patronChatView)
    -- -----------------------------------------------------------------------
    refs.patronChatTitle = UI.Label {
        text = "苏晚晴", fontSize = 12.5, fontWeight = "bold", color = UITheme.PL.text,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.patronChatTrust = UI.Label {
        text = "好感25", fontSize = 10, fontWeight = "bold", color = UITheme.PL.green, whiteSpace = "nowrap",
    }
    refs.patronChatAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_suwanqing.png", width = 44, height = 44, flexShrink = 0 }
    refs.patronChatSub = UI.Label {
        text = "", fontSize = 10, color = UITheme.PL.blue, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.patronChatStats = UI.Label {
        text = "", fontSize = 10, fontWeight = "bold", color = UITheme.PL.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }

    local patronSlotNodes = {}
    for ci = 1, MAX_PATRON_CHAT_SLOTS do
        local lbl = UI.Label { text = "", fontSize = 11, color = UITheme.PL.text, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
        local bubble = UI.Panel {
            maxWidth = "92%", paddingHorizontal = 9, paddingVertical = 6,
            borderRadius = 10, backgroundColor = UITheme.PL.bubbleOtherBg,
            borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
            children = { lbl },
        }
        local row = UI.Row { width = "100%", justifyContent = "flex-start", children = { bubble } }
        row:SetVisible(false)
        refs.patronChatSlots[ci] = { row = row, bubble = bubble, lbl = lbl }
        patronSlotNodes[ci] = row
    end

    refs.btnPatronChat = UITheme.Button {
        text = "去企聊聊几句", variant = "light_blue", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedPatronId_ then return end
            local pf = QQBus.GetPatronState(s, selectedPatronId_)
            local curDay = s.day or 1
            if pf and pf.chattedDay == curDay then
                State.Toast("今天已经在 企聊 上聊过近况了")
                return
            end
            if pf then pf.chattedDay = curDay end
            QQBus.RecordPlayerContact(s, "patron:" .. tostring(selectedPatronId_))
            if selectedPatronId_ == "suwanqing" then
                s.p1.suwanqing = s.p1.suwanqing or { trust = 18 }
                s.p1.suwanqing.trust = State.Clamp((s.p1.suwanqing.trust or 18) + 5, 0, 100)
                QQBus.AppendLog(s, "patron_suwanqing", "me", "「晚晴姐，吧台忙不忙？晚点去续杯！」")
                QQBus.AppendLog(s, "patron_suwanqing", "npc", "「马上忙完，有需要随时喊我（好感+5）~」")
                Audio.Play("wb_click")
                State.Toast("企聊陪苏晚晴闲聊（好感+5）")
            else
                local p = Crew.GetRosterPerson and Crew.GetRosterPerson(selectedPatronId_)
                if p then
                    Crew.AddCandidateTrust(s, p, 4)
                    QQBus.AppendLog(s, "patron_" .. p.id, "me", string.format("「%s，《%s》出货咋样？改天来我队里干！」", p.name, p.specialtyName or "游戏"))
                    QQBus.AppendLog(s, "patron_" .. p.id, "npc", "「妥！有你带肯定稳（好感+4）！」")
                    Audio.Play("wb_click")
                    State.Toast(string.format("企聊闲聊：%s 好感+4", p.name))
                end
            end
            State.Bump(s)
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
    }
    refs.btnPatronTreat = UITheme.Button {
        text = "请喝能量饮 ¥10", variant = "gold", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedPatronId_ then return end
            if selectedPatronId_ == "suwanqing" then
                if ge().InteractSuWanqing("gift") then
                    QQBus.RecordPlayerContact(s, "patron:suwanqing")
                    QQBus.AppendLog(s, "patron_suwanqing", "me", "「点了杯热杨枝甘露送前台，姐歇会儿！」")
                    QQBus.AppendLog(s, "patron_suwanqing", "npc", "「谢啦！嘴上说乱花钱，心里暖着（好感+12）~」")
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            else
                local p = Crew.GetRosterPerson and Crew.GetRosterPerson(selectedPatronId_)
                local pf = QQBus.GetPatronState(s, selectedPatronId_)
                if not p or not pf then return end
                if (pf.treatedDay or 0) == (s.day or 1) then
                    State.Toast("今天已请过" .. p.name)
                    return
                end
                if (s.cash or 0) < 10 then
                    State.Toast("请喝能量饮需 ¥10")
                    return
                end
                s.cash = s.cash - 10
                State.RecordExpense(s, 10, "social")
                pf.treatedDay = s.day or 1
                QQBus.RecordPlayerContact(s, "patron:" .. tostring(selectedPatronId_))
                Crew.AddCandidateTrust(s, p, 6)
                QQBus.AppendLog(s, "patron_" .. p.id, "me", string.format("「给%s送了罐冰能量饮，提提神！」", p.seatLabel or "大厅"))
                QQBus.AppendLog(s, "patron_" .. p.id, "npc", "「能量饮收到！太够意思了（好感+6）！」")
                Audio.Play("wb_eat")
                State.Toast(string.format("给%s买能量饮(-¥10)：好感+6！", p.name))
                State.Bump(s)
                if callbacksRef.onAction then callbacksRef.onAction() end
                PhoneModal.Refresh()
            end
        end,
    }

    refs.patronChatView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 5,
        children = {
            UI.Row {
                id = "phone_patron_header", width = "100%", height = 28, paddingHorizontal = 2, alignItems = "center", gap = 4, flexShrink = 0,
                children = {
                    UITheme.Button {
                        text = "◀ 返回", variant = "light_slate", width = 64, height = 26, fontSize = 10.5, paddingHorizontal = 4,
                        onClick = function() Audio.Play("wb_click"); viewMode_ = "list"; PhoneModal.Refresh() end,
                    },
                    refs.patronChatTitle,
                    refs.patronChatTrust,
                    UITheme.Button {
                        text = "桌面", variant = "light_slate", width = 38, height = 26, fontSize = 10, paddingHorizontal = 2,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.OpenHome() end,
                    },
                    UITheme.Button {
                        text = "×", variant = "light_slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
                    },
                },
            },
            UI.Panel {
                width = "100%", paddingHorizontal = 8, paddingVertical = 6, gap = 8, flexShrink = 0,
                flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "light_card" },
                    refs.patronChatAvatar,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { refs.patronChatSub, refs.patronChatStats } },
                },
            },
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 56, scrollY = true,
                paddingHorizontal = 5, paddingVertical = 5, borderRadius = 10,
                backgroundColor = UITheme.PL.chatBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
                children = { UI.Column { width = "100%", gap = 5, children = patronSlotNodes } },
            },
            UI.Row {
                width = "100%", height = 34, gap = 6, flexShrink = 0,
                children = { refs.btnPatronChat, refs.btnPatronTreat },
            },
        },
    }

    -- -----------------------------------------------------------------------
    -- 生活化普通企聊好友聊天视图 (lifeChatView)
    -- -----------------------------------------------------------------------
    refs.lifeChatTitle = UI.Label {
        text = "普通好友", fontSize = 12.5, fontWeight = "bold", color = UITheme.PL.text,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.lifeChatTrust = UI.Label {
        text = "好感15", fontSize = 10, fontWeight = "bold", color = UITheme.PL.green, whiteSpace = "nowrap",
    }
    refs.lifeChatAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/life_01.png", width = 44, height = 44, flexShrink = 0 }
    refs.lifeChatSub = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.PL.blue, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }

    local lifeSlotNodes = {}
    for ci = 1, MAX_LIFE_CHAT_SLOTS do
        local lbl = UI.Label { text = "", fontSize = 11.5, color = UITheme.PL.text, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
        local bubble = UI.Panel {
            maxWidth = "92%", paddingHorizontal = 9, paddingVertical = 6,
            borderRadius = 10, backgroundColor = UITheme.PL.bubbleOtherBg,
            borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
            children = { lbl },
        }
        local row = UI.Row { width = "100%", justifyContent = "flex-start", children = { bubble } }
        row:SetVisible(false)
        refs.lifeChatSlots[ci] = { row = row, bubble = bubble, lbl = lbl }
        lifeSlotNodes[ci] = row
    end

    local lifePingBtnRow = {}
    refs.lifePingHint = UI.Label {
        text = "不想回可直接返回 · 零惩罚", fontSize = 10, color = UITheme.PL.textDim,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    for pi = 1, 3 do
        local idx = pi
        local b = UITheme.Button {
            text = "回复", variant = (idx == 2) and "light_slate" or ((idx == 1) and "light_blue" or "gold"),
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 34, fontSize = 10.5, paddingHorizontal = 3,
            onClick = function()
                local s = stateRef and stateRef()
                if not s or not selectedLifeId_ then return end
                local rng = (callbacksRef.getRng and callbacksRef.getRng()) or ge().rng
                if LifeFriends.ReplyPing(s, selectedLifeId_, idx, rng) then
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        refs.lifePingBtns[idx] = b
        lifePingBtnRow[idx] = b
    end
    refs.lifePingBox = UI.Column {
        width = "100%", gap = 4, flexShrink = 0,
        children = {
            refs.lifePingHint,
            UI.Row { width = "100%", height = 34, gap = 4, flexShrink = 0, children = lifePingBtnRow },
        },
    }

    local lifeTopicBtns = {}
    for ti = 1, 3 do
        local idx = ti
        local tb = UITheme.Button {
            text = "话题", variant = (idx == 1) and "light_blue" or ((idx == 2) and "gold" or "light_green"),
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 34, fontSize = 10.5, paddingHorizontal = 3,
            onClick = function()
                local s = stateRef and stateRef()
                if not s or not selectedLifeId_ then return end
                if LifeFriends.SendCasualChat(s, selectedLifeId_, idx) then
                    lifeTopicOpen_ = false
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        refs.lifeTopicBtns[idx] = tb
        lifeTopicBtns[idx] = tb
    end
    refs.lifeTopicBox = UI.Row { width = "100%", height = 34, gap = 4, flexShrink = 0, children = lifeTopicBtns }

    refs.btnLifeChat = UITheme.Button {
        text = "发消息聊聊", variant = "light_blue", width = "100%", height = 34, fontSize = 12,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedLifeId_ then return end
            local lfMap = LifeFriends.Ensure(s)
            local rec = lfMap and lfMap[selectedLifeId_]
            if rec and (rec.lastChatDay or 0) == (s.day or 1) then
                State.Toast("今天已经聊过啦，明天再约")
                return
            end
            Audio.Play("wb_click")
            lifeTopicOpen_ = not lifeTopicOpen_
            PhoneModal.Refresh()
        end,
    }
    refs.lifeIdleRow = UI.Row { width = "100%", height = 34, flexShrink = 0, children = { refs.btnLifeChat } }

    refs.lifeChatView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 5,
        children = {
            UI.Row {
                id = "phone_life_header", width = "100%", height = 28, paddingHorizontal = 2, alignItems = "center", gap = 4, flexShrink = 0,
                children = {
                    UITheme.Button {
                        text = "◀ 返回", variant = "light_slate", width = 64, height = 26, fontSize = 10.5, paddingHorizontal = 4,
                        onClick = function() Audio.Play("wb_click"); viewMode_ = "list"; PhoneModal.Refresh() end,
                    },
                    refs.lifeChatTitle,
                    refs.lifeChatTrust,
                    UITheme.Button {
                        text = "桌面", variant = "light_slate", width = 38, height = 26, fontSize = 10, paddingHorizontal = 2,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.OpenHome() end,
                    },
                    UITheme.Button {
                        text = "×", variant = "light_slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
                    },
                },
            },
            UI.Panel {
                width = "100%", paddingHorizontal = 8, paddingVertical = 6, gap = 8, flexShrink = 0,
                flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "light_card" },
                    refs.lifeChatAvatar,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { refs.lifeChatSub } },
                },
            },
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 56, scrollY = true,
                paddingHorizontal = 5, paddingVertical = 5, borderRadius = 10,
                backgroundColor = UITheme.PL.chatBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder,
                children = { UI.Column { width = "100%", gap = 5, children = lifeSlotNodes } },
            },
            refs.lifePingBox,
            refs.lifeTopicBox,
            refs.lifeIdleRow,
        },
    }

    -- -----------------------------------------------------------------------
    -- 智能手机主屏 & 集成 App（行情出金 / 收支账本 / 咸鱼 / 水吧论坛 / 企聊）
    -- -----------------------------------------------------------------------
    homeAppApi_ = PhoneApps.BuildHome(stateRef, {
        onOpenApp = function(appId) PhoneModal.OpenApp(appId) end,
        onClose = function() PhoneModal.Close() end,
    })
    marketAppApi_ = PhoneApps.BuildMarketApp(stateRef, {
        onAction = function()
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
    })
    ledgerAppApi_ = PhoneApps.BuildLedgerApp(stateRef)
    esportsAppApi_ = EsportsAppView.Build(stateRef, {
        onAction = function()
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
        onStartBattle = callbacksRef.onStartEsportsBattle,
    })
    shortVideoApi_ = ShortVideoView.Build(stateRef, {
        onHome = function() PhoneModal.OpenHome() end,
        onClose = function() PhoneModal.Close() end,
        onAction = function()
            if callbacksRef.onAction then callbacksRef.onAction() end
        end,
    })
    ordersAppApi_ = OrderModal.BuildEmbedded(stateRef, {
        onAction = function()
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
        onOpenPcLive = function()
            ModalNav.Navigate(function() PhoneModal.Close() end,
                function() PhoneModal.OpenApp("orders") end,
                function()
                    if callbacksRef.onOpenPcLive then
                        callbacksRef.onOpenPcLive()
                    end
                end, "phone")
        end,
        onClosePhone = function()
            PhoneModal.Close()
        end,
        onOpenQQ = function(npcId)
            if npcId == "order_group" then
                PhoneModal.OpenGroup()
            else
                PhoneModal.Open(npcId or "feijie")
            end
            if callbacksRef.onAction then callbacksRef.onAction() end
        end,
    })
    browserAppApi_ = BrowserModal.BuildEmbedded(stateRef, {
        onAction = function()
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
        getRng = callbacksRef.getRng,
        onSwitchToQQRequests = function()
            local s = stateRef and stateRef()
            local pend = s and PrivateBoss.GetPendingRequests(s) or {}
            if #pend > 0 then
                PhoneModal.OpenApp("qq", nil, "requests")
            else
                local activeB = s and PrivateBoss.GetActiveInquiryBoss(s)
                if activeB then
                    PhoneModal.OpenApp("qq", activeB.id)
                else
                    PhoneModal.OpenApp("qq", nil, "requests")
                end
            end
        end,
        onOpenInPhone = function(tabId)
            PhoneModal.OpenApp(tabId == "tieba" and "tieba" or "xianyu", tabId)
        end,
        onCloseInPhone = function()
            if activeApp_ == "xianyu" or activeApp_ == "tieba" then
                PhoneModal.Close()
            end
        end,
    })

    refs.appBackBtn = UITheme.Button {
        text = "◀ 桌面", variant = "light_slate", width = 58, height = 26, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); PhoneModal.OpenHome() end,
    }
    refs.navBackBtn = ModalNav.CreateBackButton(function() PhoneModal.Close() end,
        { id = "phoneNavBack", text = "‹ 返回", variant = "light_slate", accent = "cyan", width = 56, height = 26, fontSize = 10.5, always = false })
    refs.appTitleLbl = UI.Label {
        text = "企聊 · 联系人", fontSize = 12.5, fontWeight = "bold", color = UITheme.PL.text,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.appCloseBtn = UITheme.Button {
        text = "×", variant = "light_slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
    }
    refs.appTopBar = UI.Row {
        width = "100%", height = 28, alignItems = "center", gap = 5, paddingHorizontal = 2, flexShrink = 0,
        children = {
            refs.appBackBtn,
            refs.navBackBtn,
            refs.appTitleLbl,
            refs.appCloseBtn,
        },
    }

    groupChatApi_ = OrderGroupChatView.Build(stateRef, {
        onBack = function() viewMode_ = "list"; PhoneModal.Refresh() end,
        onHome = function() PhoneModal.OpenHome() end,
        onClose = function() PhoneModal.Close() end,
        onOpenOrders = function()
            if callbacksRef.onOpenOrders then callbacksRef.onOpenOrders() end
        end,
        onClaimSuccess = function()
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
        onAction = function()
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
        getRng = callbacksRef.getRng,
        spawnOrder = function() return ge().SpawnBoostOrder() end,
    })

    rpGroupApi_ = RedPacketGroupView.Build(stateRef, {
        onBack = function() viewMode_ = "list"; PhoneModal.Refresh() end,
        onHome = function() PhoneModal.OpenHome() end,
        onClose = function() PhoneModal.Close() end,
        onAction = function()
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
        getRng = callbacksRef.getRng,
    })

    girlfriendApi_ = GirlfriendView.Build(stateRef, {
        onBack = function() viewMode_ = "list"; PhoneModal.Refresh() end,
        onAction = function()
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
        onSleep = function(optId)
            if callbacksRef.onSleep then
                callbacksRef.onSleep(optId)
            end
        end,
        getRng = callbacksRef.getRng,
    })

    storyApi_ = require("ui/StoryView").Build(stateRef, function()
        viewMode_ = "list"
        PhoneModal.Refresh()
    end, callbacksRef.onAction)

    refs.qqRootView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column",
        children = {
            refs.listView,
            refs.chatView,
            refs.crewChatView,
            refs.patronChatView,
            refs.lifeChatView,
            girlfriendApi_.view,
            storyApi_.view,
            groupChatApi_.view,
            rpGroupApi_.view,
            refs.videoView,
        },
    }

    local phoneBody = UI.Panel {
        width = "95%", maxWidth = 374, height = "94%", maxHeight = 632, flexShrink = 0,
        paddingLeft = 10, paddingRight = 10, paddingTop = 32, paddingBottom = 14,
        flexDirection = "column", gap = 4, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            PhoneChassisBg {
                getState = stateRef,
                isHome = function() return activeApp_ == "home" end,
                isLightApp = function() return (activeApp_ == "qq" and viewMode_ ~= "videocall") or activeApp_ == "ledger" or activeApp_ == "sniper" or activeApp_ == "auction" end,
            },
            refs.appTopBar,
            homeAppApi_.view,
            refs.qqRootView,
            marketAppApi_.view,
            ledgerAppApi_.view,
            browserAppApi_.view,
            ordersAppApi_.view,
            esportsAppApi_.view,
            shortVideoApi_.view,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        paddingTop = 4, paddingBottom = 68,
        zIndex = 65, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function()
            if activeApp_ == "qq" and viewMode_ == "videocall" then return end
            Audio.Play("wb_click")
            PhoneModal.Close()
        end,
        children = { phoneBody },
    }
    overlay_:SetVisible(false)
    setVis(refs.appTopBar, false)
    setVis(refs.qqRootView, false)
    setVis(marketAppApi_.view, false)
    setVis(ledgerAppApi_.view, false)
    setVis(browserAppApi_.view, false)
    setVis(ordersAppApi_.view, false)
    setVis(esportsAppApi_.view, false)
    setVis(shortVideoApi_.view, false)
    setVis(refs.chatView, false)
    setVis(refs.crewChatView, false)
    setVis(refs.patronChatView, false)
    setVis(refs.lifeChatView, false)
    setVis(refs.lifePingBox, false)
    setVis(refs.lifeTopicBox, false)
    if groupChatApi_ and groupChatApi_.view then setVis(groupChatApi_.view, false) end
    if rpGroupApi_ and rpGroupApi_.view then setVis(rpGroupApi_.view, false) end
    setVis(refs.videoView, false)
    setVis(refs.topicBox, false)
    setVis(refs.loanBanner, false)
    setVis(refs.loanPanel, false)
    setVis(refs.pbNegBox, false)
    setVis(refs.requestsPanel, false)
    setVis(refs.vcDoneNote, false)
    return overlay_
end

function PhoneModal.Update(dt)
    if not isOpen_ then return end
    if activeApp_ == "qq" and viewMode_ == "stories" then
        storyApi_.tick(dt)
        return
    end
    if activeApp_ == "shortvideo" then
        if shortVideoApi_ and shortVideoApi_.tickLive then
            shortVideoApi_.tickLive(dt)
        end
        return
    end
    if activeApp_ == "market" then
        local s = stateRef and stateRef()
        if s and s.phase == 1 then
            local seq = (Market.GetSessionSeq and Market.GetSessionSeq(s) or 0)
                + (ItemMarket.GetSessionSeq and ItemMarket.GetSessionSeq(s) or 0)
            local changed = (lastMktSeq_ >= 0 and seq ~= lastMktSeq_)
            lastMktSeq_ = seq
            if marketAppApi_ and marketAppApi_.tickLive then
                marketAppApi_.tickLive(dt, changed)
            end
            if changed and marketAppApi_ and marketAppApi_.refresh then
                marketAppApi_.refresh()
            end
        end
        return
    end
    if activeApp_ == "qq" and viewMode_ == "group" then
        local s = stateRef and stateRef()
        if s and s.phase == 1 then
            local changed = OrderGroup.TickReal(s, dt, true, ge().rng)
            if groupChatApi_ and groupChatApi_.tickLive then
                groupChatApi_.tickLive(dt)
            end
            if changed then
                PhoneModal.Refresh()
                if callbacksRef.onAction then callbacksRef.onAction() end
            end
        end
        return
    end
    if activeApp_ == "qq" and viewMode_ == "redpacket_group" then
        if rpGroupApi_ and rpGroupApi_.tickLive then
            rpGroupApi_.tickLive(dt)
        end
        return
    end
    if activeApp_ == "qq" and viewMode_ == "girlfriend" then
        if girlfriendApi_ and girlfriendApi_.tickLive then
            girlfriendApi_.tickLive(dt)
        end
        return
    end
    if viewMode_ ~= "videocall" or not vcActive_ then return end
    vcElapsed_ = vcElapsed_ + math.min(math.max(dt or 0, 0), 0.1)
    if refs.vcTimeLbl then
        local mins = math.floor(vcElapsed_ / 60)
        local secs = math.floor(vcElapsed_ % 60)
        refs.vcTimeLbl:SetText(string.format("● 视频通话中 · %02d:%02d", mins, secs))
    end
end

local function appendCrewLog(s, mId, from, text)
    if not s then return end
    s.p1 = s.p1 or {}
    s.p1.phoneLogs = s.p1.phoneLogs or {}
    local ck = "crew_" .. tostring(mId)
    s.p1.phoneLogs[ck] = s.p1.phoneLogs[ck] or {}
    local logs = s.p1.phoneLogs[ck]
    logs[#logs + 1] = { from = from, text = text }
    while #logs > MAX_CREW_CHAT_SLOTS do table.remove(logs, 1) end
    return logs
end

local function ensureCrewChatSeeded(s, m)
    if not s or not m then return {} end
    s.p1 = s.p1 or {}
    s.p1.phoneLogs = s.p1.phoneLogs or {}
    local ck = "crew_" .. tostring(m.id)
    local logs = s.p1.phoneLogs[ck]
    if not logs or #logs == 0 then
        local st = Crew.GetPersonStats(m)
        s.p1.phoneLogs[ck] = {
            { from = "npc", text = string.format("「我是%s，专攻%s（专精%d/技术%d），随时派单。」", m.name, m.specialtyName or "代练", st.specScore, st.tech) },
            { from = "sys", text = "直接派单享战力加成，体力低送泡面恢复。" },
        }
        logs = s.p1.phoneLogs[ck]
    end
    return logs
end

local function getWaitingOrders(s)
    local cr = Crew.Ensure(s)
    local out = {}
    for _, ord in ipairs(cr.acceptedOrders or {}) do
        if ord.status == "waiting" then
            out[#out + 1] = ord
        end
    end
    return out
end

function PhoneModal.OpenHome()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    ge().CheckFriendUnlocks(s)
    activeApp_ = "home"
    viewMode_ = "list"
    pickingTopic_ = false
    loanPanelOpen_ = false
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    PhoneModal.Refresh()
end

function PhoneModal.OpenApp(appId, arg1, arg2)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    if appId == "home" then
        PhoneModal.OpenHome()
        return
    elseif appId == "qq" then
        PhoneModal.Open(arg1, arg2)
        return
    elseif appId == "market" then
        activeApp_ = "market"
        local isItemArg = false
        if arg1 then
            for _, it in ipairs(ItemMarket.ITEMS or {}) do
                if it.id == arg1 then isItemArg = true; break end
            end
        end
        if arg1 == "owned" then
            if marketAppApi_ and marketAppApi_.setTopTab then marketAppApi_.setTopTab("owned", arg2) end
        elseif arg1 == "items" or arg1 == "item" then
            if marketAppApi_ and marketAppApi_.setTopTab then marketAppApi_.setTopTab("hall") end
            if marketAppApi_ and marketAppApi_.setHallSub then marketAppApi_.setHallSub("item") end
        elseif arg1 == "mat" or arg1 == "auction" then
            if marketAppApi_ and marketAppApi_.setTopTab then marketAppApi_.setTopTab("hall") end
            if marketAppApi_ and marketAppApi_.setHallSub then marketAppApi_.setHallSub("mat") end
            if arg2 and marketAppApi_ and marketAppApi_.setMaterial then marketAppApi_.setMaterial(arg2) end
        elseif arg1 == "sniper" then
            if marketAppApi_ and marketAppApi_.setTopTab then marketAppApi_.setTopTab("hall") end
            if marketAppApi_ and marketAppApi_.setHallSub then marketAppApi_.setHallSub("sniper") end
            if arg2 and marketAppApi_ and marketAppApi_.setSniper then marketAppApi_.setSniper(arg2) end
        elseif isItemArg then
            if marketAppApi_ and marketAppApi_.setTopTab then marketAppApi_.setTopTab("hall") end
            if marketAppApi_ and marketAppApi_.setHallSub then marketAppApi_.setHallSub("item") end
            if marketAppApi_ and marketAppApi_.setItem then marketAppApi_.setItem(arg1) end
        else
            if marketAppApi_ and marketAppApi_.setTopTab then marketAppApi_.setTopTab("hall") end
            if marketAppApi_ and marketAppApi_.setHallSub then marketAppApi_.setHallSub("coin") end
            if marketAppApi_ and marketAppApi_.setMode and arg2 then marketAppApi_.setMode(arg2) end
            if marketAppApi_ and marketAppApi_.setCurrency then marketAppApi_.setCurrency(arg1) end
        end
    elseif appId == "ledger" then
        activeApp_ = "ledger"
        if ledgerAppApi_ and ledgerAppApi_.setMode then ledgerAppApi_.setMode(arg1 ~= false) end
    elseif appId == "xianyu" then
        activeApp_ = "xianyu"
        if browserAppApi_ and browserAppApi_.openMode then browserAppApi_.openMode("xianyu", arg1) end
    elseif appId == "tieba" then
        activeApp_ = "tieba"
        if browserAppApi_ and browserAppApi_.openMode then browserAppApi_.openMode("tieba", arg1) end
    elseif appId == "sniper" then
        activeApp_ = "market"
        CornerPopupOverlay.ClearByKey("id_sniper")
        if s.p1 and s.p1.idSniper then s.p1.idSniper.unread = false end
        if marketAppApi_ and marketAppApi_.setTopTab then marketAppApi_.setTopTab("hall") end
        if marketAppApi_ and marketAppApi_.setHallSub then marketAppApi_.setHallSub("sniper") end
        if arg1 and marketAppApi_ and marketAppApi_.setSniper then marketAppApi_.setSniper(arg1) end
    elseif appId == "auction" then
        activeApp_ = "market"
        CornerPopupOverlay.ClearByKey("auction_flip")
        if s.p1 and s.p1.auction then s.p1.auction.unread = false end
        if marketAppApi_ and marketAppApi_.setTopTab then marketAppApi_.setTopTab("hall") end
        if marketAppApi_ and marketAppApi_.setHallSub then marketAppApi_.setHallSub("mat") end
        if arg1 and marketAppApi_ and marketAppApi_.setMaterial then marketAppApi_.setMaterial(arg1) end
        if callbacksRef.onAction then callbacksRef.onAction() end
    elseif appId == "orders" then
        activeApp_ = "orders"
        if ordersAppApi_ and ordersAppApi_.open then ordersAppApi_.open() end
        if callbacksRef.onAction then callbacksRef.onAction() end
    elseif appId == "esports" then
        activeApp_ = "esports"
        local es = EsportsApp.Ensure(s)
        if arg1 == "signup" or arg1 == "bracket" then
            if esportsAppApi_ and esportsAppApi_.setTab then esportsAppApi_.setTab(arg1) end
        elseif es and es.bracket then
            if esportsAppApi_ and esportsAppApi_.setTab then esportsAppApi_.setTab("bracket") end
        else
            if esportsAppApi_ and esportsAppApi_.setTab then esportsAppApi_.setTab("signup") end
        end
        if CornerPopupOverlay and CornerPopupOverlay.ClearByKey then
            CornerPopupOverlay.ClearByKey("esports_ready")
        end
        if callbacksRef.onAction then callbacksRef.onAction() end
    elseif appId == "shortvideo" then
        activeApp_ = "shortvideo"
        if shortVideoApi_ and shortVideoApi_.onOpen then shortVideoApi_.onOpen() end
    elseif appId == "rank" then
        ModalNav.Navigate(function() PhoneModal.Close() end,
            function() PhoneModal.OpenHome() end,
            function()
                if callbacksRef.onOpenLeaderboard then callbacksRef.onOpenLeaderboard("valuation") end
            end, "phone")
        return
    else
        PhoneModal.OpenHome()
        return
    end
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    PhoneModal.Refresh()
end

function PhoneModal.GetActiveApp()
    return activeApp_
end

function PhoneModal.GetQQViewState()
    return activeApp_, viewMode_, listTab_
end

function PhoneModal.IsNonBlockingMode()
    return isOpen_ and not (activeApp_ == "qq" and (viewMode_ == "videocall" or viewMode_ == "stories"))
end

function PhoneModal.Open(npcId, listTab)
    seriesPreview_ = nil
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    if not pbPreloaded_ and cache and cache.GetResource then
        pbPreloaded_ = true
        for _, path in ipairs(BOSS_PORTRAITS) do
            pcall(function() cache:GetResource("Texture2D", path) end)
        end
    end
    ge().CheckFriendUnlocks(s)
    activeApp_ = "qq"
    pickingTopic_ = false
    loanPanelOpen_ = false
    local crewMember = npcId and Crew.GetMember(s, npcId) or nil
    local pbBoss = npcId and PrivateBoss.GetBoss(s, npcId) or nil
    local lifeCfg = npcId and LifeFriends.Get(npcId) or nil
    local isPatronId = npcId and (npcId == "suwanqing" or (Crew.GetRosterPerson and Crew.GetRosterPerson(npcId) ~= nil)) or false
    if npcId == "lily" then
        Girlfriend.MarkRead(s)
        viewMode_ = "girlfriend"
        if girlfriendApi_ then
            if listTab == "album" and girlfriendApi_.openAlbum then
                girlfriendApi_.openAlbum()
            elseif girlfriendApi_.openChat then
                girlfriendApi_.openChat()
            end
        end
    elseif crewMember then
        selectedCrewId_ = crewMember.id
        QQBus.MarkCrewRead(s, crewMember.id)
        viewMode_ = "crew_chat"
    elseif lifeCfg then
        selectedLifeId_ = lifeCfg.id
        lifeTopicOpen_ = false
        LifeFriends.MarkRead(s, lifeCfg.id)
        viewMode_ = "life_chat"
    elseif pbBoss then
        if pbBoss.added then
            selectedNpcId_ = pbBoss.id
            pbBoss.unread = false
            viewMode_ = "chat"
        else
            viewMode_ = "list"
            listTab_ = "requests"
        end
    elseif npcId and Npcs.DATA[npcId] then
        local st = s.npcs and s.npcs[npcId]
        if st and st.added then
            selectedNpcId_ = npcId
            viewMode_ = "chat"
            loanPanelOpen_ = (npcId == "baoge")
        else
            viewMode_ = "list"
            listTab_ = "requests"
        end
    elseif isPatronId then
        local pf = QQBus.GetPatronState(s, npcId)
        if pf and pf.added then
            selectedPatronId_ = npcId
            QQBus.MarkPatronRead(s, npcId)
            viewMode_ = "patron_chat"
        else
            viewMode_ = "list"
            listTab_ = "requests"
        end
    else
        viewMode_ = "list"
        listTab_ = listTab or "friends"
    end
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    PhoneModal.Refresh()
end

function PhoneModal.OpenRequests()
    PhoneModal.Open(nil, "requests")
end

function PhoneModal.OpenGroup()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    ge().CheckFriendUnlocks(s)
    OrderGroup.MarkRead(s)
    State.runtime.pendingGroupNotice = nil
    State.runtime.clearGroupOrderPopup = true
    local bd = s.p1 and s.p1.boostDispatch
    if bd and bd.offers then
        for _, o in ipairs(bd.offers) do
            if (o.snatchRealSecLeft or 0) > 0 and (o.snatchRealSecLeft or 0) < 6.0 then
                o.snatchRealSecLeft = 6.0
            end
        end
    end
    activeApp_ = "qq"
    viewMode_ = "group"
    pickingTopic_ = false
    loanPanelOpen_ = false
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    PhoneModal.Refresh()
    -- 打开群聊时强制滚到最新消息：消息数没变（没新消息）时不会自动触发滚动
    if groupChatApi_ and groupChatApi_.scrollToBottom then
        groupChatApi_.scrollToBottom()
    end
end

function PhoneModal.IsViewingGroup()
    return isOpen_ and activeApp_ == "qq" and viewMode_ == "group"
end

function PhoneModal.OpenRedPacketGroup(packetId)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    RedPacketGroup.MarkRead(s)
    State.runtime.pendingRedPacketDrop = nil
    State.runtime.clearRpDropPopup = true
    activeApp_ = "qq"
    viewMode_ = "redpacket_group"
    pickingTopic_ = false
    loanPanelOpen_ = false
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    if packetId and rpGroupApi_ and rpGroupApi_.openPacketModal then
        rpGroupApi_.openPacketModal(packetId, "cover")
    elseif rpGroupApi_ and rpGroupApi_.closePopup then
        rpGroupApi_.closePopup()
    end
    if rpGroupApi_ and rpGroupApi_.scrollToBottom then
        rpGroupApi_.scrollToBottom()
    end
    PhoneModal.Refresh()
end

function PhoneModal.OpenRedPacketDetail(packetId)
    PhoneModal.OpenRedPacketGroup()
    if packetId and rpGroupApi_ and rpGroupApi_.openPacketModal then
        rpGroupApi_.openPacketModal(packetId, "detail")
    end
end

function PhoneModal.IsViewingRedPacketGroup()
    return isOpen_ and activeApp_ == "qq" and viewMode_ == "redpacket_group"
end

function PhoneModal.Close()
    if storyApi_ then storyApi_.run = nil end
    seriesPreview_ = nil
    vcActive_ = false
    pickingTopic_ = false
    loanPanelOpen_ = false
    isOpen_ = false
    if browserAppApi_ and browserAppApi_.close then browserAppApi_.close() end
    if ordersAppApi_ and ordersAppApi_.close then ordersAppApi_.close() end
    if overlay_ then overlay_:SetVisible(false) end
    ModalNav.Clear()
end

function PhoneModal.IsOpen()
    return isOpen_
end

function PhoneModal.HasOrderForNpc(s, nid)
    return findOfferForNpc(s, nid) ~= nil
end

function PhoneModal.HasAlert(s)
    if not s then return false end
    if OrderGroup and OrderGroup.HasUnread and OrderGroup.HasUnread(s) then return true end
    if RedPacketGroup and RedPacketGroup.HasAlert and RedPacketGroup.HasAlert(s) then return true end
    if QQBus and QQBus.HasAnyUnread and QQBus.HasAnyUnread(s) then return true end
    if Girlfriend and Girlfriend.HasUnread and Girlfriend.HasUnread(s) then return true end
    if LifeFriends and LifeFriends.HasUnread and LifeFriends.HasUnread(s) then return true end
    if PrivateBoss and PrivateBoss.HasAlert and PrivateBoss.HasAlert(s) then return true end
    for _, st in pairs(s.npcs or {}) do
        if (st.added and st.unread) or ((not st.added) and st.requestPending) then
            return true
        end
    end
    return false
end

function PhoneModal.HasAnyAppAlert(s)
    if not s then return false end
    if PhoneModal.HasAlert(s) then return true end
    if Crew and Crew.HasOrderAlert and Crew.HasOrderAlert(s) then return true end
    if AuctionFlip and AuctionFlip.HasAlert and AuctionFlip.HasAlert(s) then return true end
    if EsportsApp and EsportsApp.HasAlert and EsportsApp.HasAlert(s) then return true end
    return false
end

local function refreshCrewChatView(s)
    local m = Crew.GetMember(s, selectedCrewId_)
    if not m then
        viewMode_ = "list"
        PhoneModal.Refresh()
        return
    end
    QQBus.MarkCrewRead(s, m.id)
    local st = Crew.GetPersonStats(m)
    local waiting = getWaitingOrders(s)
    local owed = math.floor(m.owedWage or 0)
    local cr = Crew.Ensure(s)
    local pendPo = nil
    for _, poItem in ipairs((cr and cr.pendingPayouts) or {}) do
        if poItem.memberId == m.id then pendPo = poItem; break end
    end

    refs.crewChatTitle:SetText(string.format("%s · %s", m.name, m.contractName or "全职打手"))
    if m.strike then
        refs.crewChatStatus:SetText("欠薪罢工")
        refs.crewChatStatus:SetFontColor(UITheme.PL.red)
    elseif pendPo then
        refs.crewChatStatus:SetText(pendPo.win and "待结薪" or "待复盘")
        refs.crewChatStatus:SetFontColor(UITheme.PL.gold)
    elseif m.activeOrder then
        refs.crewChatStatus:SetText("打单中")
        refs.crewChatStatus:SetFontColor(UITheme.PL.gold)
    else
        refs.crewChatStatus:SetText("空闲待命")
        refs.crewChatStatus:SetFontColor(UITheme.PL.green)
    end
    refs.crewChatAvatar:SetSource("Textures/" .. (m.portrait or "ui_hd/portraits/buddy_ajie.png"))
    refs.crewChatSub:SetText(string.format("%s · 忠%d 士%d · 已成%d单", m.specialtyName or "全能打手", math.floor(m.loyalty or 65), math.floor(m.morale or 75), m.doneCount or m.completedOrders or 0))
    refs.crewChatStats:SetText(string.format("专精%d · 技术%d · 素质%d · 体力%d/%d", st.specScore, st.tech, st.quality, st.stamina, st.maxStamina))

    local logs = ensureCrewChatSeeded(s, m)
    for ci = 1, MAX_CREW_CHAT_SLOTS do
        local slot = refs.crewChatSlots[ci]
        local entry = logs[ci]
        if slot and entry then
            setVis(slot.row, true)
            slot.lbl:SetText(entry.text or "")
            if entry.from == "me" then
                slot.row:SetStyle({ justifyContent = "flex-end" })
                slot.bubble:SetStyle({ width = "90%", maxWidth = "90%", backgroundColor = UITheme.PL.bubbleMeBg, borderWidth = 0, paddingHorizontal = 9, paddingVertical = 6 })
                slot.lbl:SetFontColor(UITheme.PL.white)
                slot.lbl:SetStyle({ textAlign = "left" })
            elseif entry.from == "sys" then
                slot.row:SetStyle({ justifyContent = "center" })
                slot.bubble:SetStyle({ width = "96%", maxWidth = "96%", backgroundColor = UITheme.PL.sysPillBg, borderWidth = 0, paddingHorizontal = 8, paddingVertical = 3 })
                slot.lbl:SetFontColor(UITheme.PL.textSub)
                slot.lbl:SetStyle({ textAlign = "center" })
            else
                slot.row:SetStyle({ justifyContent = "flex-start" })
                slot.bubble:SetStyle({ width = "92%", maxWidth = "92%", backgroundColor = UITheme.PL.bubbleOtherBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder, paddingHorizontal = 9, paddingVertical = 6 })
                slot.lbl:SetFontColor(UITheme.PL.text)
                slot.lbl:SetStyle({ textAlign = "left" })
            end
        elseif slot then
            setVis(slot.row, false)
        end
    end

    if pendPo then
        setVis(refs.crewPayoutCard, true)
        setVis(refs.crewWorkingLbl, false)
        setVis(refs.crewNoOrderLbl, false)
        for di = 1, MAX_CREW_DISPATCH_SLOTS do setVis(refs.crewDispatchRows[di].row, false) end
        refs.crewPayoutUid = pendPo.uid
        if pendPo.win then
            local w = math.floor(pendPo.contractWage or 28)
            refs.crewDispatchHdr:SetText("订单完工待结账 · 在企聊直接发薪")
            refs.crewDispatchHdr:SetFontColor(UITheme.PL.gold)
            refs.crewPayoutTitle:SetText(string.format("已回款退押¥%d+¥%d · 工钱¥%d", pendPo.deposit or 0, pendPo.bossPay or 0, w))
            refs.crewPayoutChoices = { "full", "bonus", "owe" }
            refs.crewPayoutBtns[1]:SetLabel("全额 ¥" .. w); refs.crewPayoutBtns[1]:SetVariant("gold"); refs.crewPayoutBtns[1]:SetBtnDisabled((s.cash or 0) < w)
            refs.crewPayoutBtns[2]:SetLabel("+10红包"); refs.crewPayoutBtns[2]:SetVariant("light_green"); refs.crewPayoutBtns[2]:SetBtnDisabled((s.cash or 0) < (w + 10))
            refs.crewPayoutBtns[3]:SetLabel("先欠着"); refs.crewPayoutBtns[3]:SetVariant("light_slate"); refs.crewPayoutBtns[3]:SetBtnDisabled(false)
        else
            local loss = math.floor(pendPo.lossAmt or 20)
            refs.crewDispatchHdr:SetText("冲单翻车待复盘 · 在企聊决定处置")
            refs.crewDispatchHdr:SetFontColor(UITheme.PL.red)
            refs.crewPayoutTitle:SetText(string.format("【%s】失败损失¥%d", pendPo.orderTitle or "代练单", loss))
            refs.crewPayoutChoices = { "cover", "deduct", "fire" }
            refs.crewPayoutBtns[1]:SetLabel("我兜底"); refs.crewPayoutBtns[1]:SetVariant("light_green"); refs.crewPayoutBtns[1]:SetBtnDisabled(false)
            refs.crewPayoutBtns[2]:SetLabel("扣他分成"); refs.crewPayoutBtns[2]:SetVariant("gold"); refs.crewPayoutBtns[2]:SetBtnDisabled(false)
            refs.crewPayoutBtns[3]:SetLabel("辞退"); refs.crewPayoutBtns[3]:SetVariant("danger"); refs.crewPayoutBtns[3]:SetBtnDisabled(false)
        end
    elseif m.strike then
        setVis(refs.crewPayoutCard, false)
        refs.crewPayoutUid = nil
        refs.crewDispatchHdr:SetText("停工告警 · 需结清欠薪后派单")
        refs.crewDispatchHdr:SetFontColor(UITheme.PL.red)
        setVis(refs.crewWorkingLbl, true)
        refs.crewWorkingLbl:SetText(string.format("当前累计欠薪 ¥%d，补清工资后%s才会重新上号。", owed, m.name))
        setVis(refs.crewNoOrderLbl, false)
        for di = 1, MAX_CREW_DISPATCH_SLOTS do setVis(refs.crewDispatchRows[di].row, false) end
    elseif m.activeOrder then
        setVis(refs.crewPayoutCard, false)
        refs.crewPayoutUid = nil
        local ao = m.activeOrder
        local pct = math.floor(math.min(1, (ao.elapsed or 0) / math.max(1, ao.duration or 60)) * 100 + 0.5)
        refs.crewDispatchHdr:SetText("当前接单进度（打手忙碌中）")
        refs.crewDispatchHdr:SetFontColor(UITheme.PL.gold)
        setVis(refs.crewWorkingLbl, true)
        refs.crewWorkingLbl:SetText(string.format("正在打【%s】· 进度 %d%% · 完工他拿¥%d", ao.title or "代练单", pct, ao.contractWage or 0))
        setVis(refs.crewNoOrderLbl, false)
        for di = 1, MAX_CREW_DISPATCH_SLOTS do setVis(refs.crewDispatchRows[di].row, false) end
    else
        setVis(refs.crewPayoutCard, false)
        refs.crewPayoutUid = nil
        setVis(refs.crewWorkingLbl, false)
        refs.crewDispatchHdr:SetText(string.format("直接派单（待派 %d 单）", #waiting))
        refs.crewDispatchHdr:SetFontColor(UITheme.PL.gold)
        setVis(refs.crewNoOrderLbl, #waiting == 0)
        for di = 1, MAX_CREW_DISPATCH_SLOTS do
            local dRow = refs.crewDispatchRows[di]
            local ord = waiting[di]
            if dRow and ord then
                dRow._orderUid = ord.uid
                dRow._orderTitle = ord.title
                setVis(dRow.row, true)
                local wage = Crew.CalcContractWage(m.contractId, ord.bossPay)
                local speed, chance = Crew.DispatchStats(s, m, ord)
                local mins = math.ceil((ord.duration or 60) / speed)
                local lost = require("phase1/Studio").EstimateAway(s, m, mins)
                local title = ord.seriesDay and ("三日约 " .. ord.seriesDay .. "/3 · " .. ord.gameShort) or ord.title
                dRow.titleL:SetText(string.format("%s · 全款¥%d", title or "代练单", ord.bossPay or 0))
                dRow.subL:SetText(string.format("%d%% · %d分 · 留¥%d", math.floor(chance * 100 + 0.5), mins, ord.bossPay - wage)
                    .. (lost > 0 and (" · 少挂¥" .. lost) or (" · 工钱¥" .. wage)))
            elseif dRow then
                dRow._orderUid = nil
                dRow._orderTitle = nil
                setVis(dRow.row, false)
            end
        end
    end

    setVis(refs.crewPayAlertBtn, owed > 0)
    if owed > 0 then
        refs.crewPayAlertBtn:SetLabel(string.format("立即补清欠薪 ¥%d", owed))
        refs.crewPayAlertBtn:SetBtnDisabled((s.cash or 0) < owed)
    end
    refs.btnCrewCare:SetBtnDisabled((s.cash or 0) < 8)
end

local function refreshPatronChatView(s)
    if not selectedPatronId_ then
        viewMode_ = "list"; PhoneModal.Refresh(); return
    end
    QQBus.MarkPatronRead(s, selectedPatronId_)
    local pf = QQBus.GetPatronState(s, selectedPatronId_)
    local curDay = s.day or 1
    local chatDone = (pf and pf.chattedDay or 0) == curDay

    if selectedPatronId_ == "suwanqing" then
        local sq = (s.p1 and s.p1.suwanqing) or { trust = 18 }
        local t = math.floor(sq.trust or 18)
        refs.patronChatTitle:SetText("苏晚晴 · 极速网吧前台")
        refs.patronChatTrust:SetText("好感 " .. tostring(t))
        refs.patronChatAvatar:SetSource("Textures/ui_hd/portraits/npc_suwanqing.png")
        refs.patronChatSub:SetText("嘴硬心软 · 吧台值班主管")
        refs.patronChatStats:SetText(t >= 50 and "特权：吧台9折 + 免费热茶全开" or (t >= 35 and "特权：已开免费热茶 · 50解锁9折" or "好感35赠热茶 · 好感50享吧台9折"))
        refs.btnPatronTreat:SetLabel((sq.giftedDay == curDay) and "今日已请奶茶" or "请喝奶茶 ¥12")
        refs.btnPatronTreat:SetBtnDisabled(sq.giftedDay == curDay or (s.cash or 0) < 12)
    else
        local p = Crew.GetRosterPerson and Crew.GetRosterPerson(selectedPatronId_)
        if not p then viewMode_ = "list"; PhoneModal.Refresh(); return end
        local t = math.floor(Crew.GetCandidateTrust(s, p))
        local st = Crew.GetPersonStats(p)
        local canRecruit = Crew.CanNegotiate(s, p.id, "fair")
        refs.patronChatTitle:SetText(string.format("%s · %s", p.name, p.seatLabel or "网吧"))
        refs.patronChatTrust:SetText("好感 " .. tostring(t))
        refs.patronChatAvatar:SetSource("Textures/" .. (p.portrait or "ui_hd/portraits/buddy_ajie.png"))
        refs.patronChatSub:SetText(canRecruit and "已达签约门槛 · 可去「网吧」签约进小队！" or ((p.specialtyName or "网吧熟客") .. " · 好感+组队可签约"))
        refs.patronChatStats:SetText(string.format("专精%d · 技术%d · 素质%d · 体力%d", st.specScore, st.tech, st.quality, st.stamina))
        local trDone = (pf and pf.treatedDay or 0) == curDay
        refs.btnPatronTreat:SetLabel(trDone and "今日已请能量饮" or "请喝能量饮 ¥10")
        refs.btnPatronTreat:SetBtnDisabled(trDone or (s.cash or 0) < 10)
    end

    refs.btnPatronChat:SetLabel(chatDone and "今日已聊" or "去企聊聊几句")
    refs.btnPatronChat:SetBtnDisabled(chatDone)

    local logKey = "patron_" .. tostring(selectedPatronId_)
    local logs = (s.p1 and s.p1.phoneLogs and s.p1.phoneLogs[logKey]) or {}
    local pStartIdx = math.max(1, #logs - MAX_PATRON_CHAT_SLOTS + 1)
    for ci = 1, MAX_PATRON_CHAT_SLOTS do
        local slot = refs.patronChatSlots[ci]
        local entry = logs[pStartIdx + ci - 1]
        if slot and entry then
            setVis(slot.row, true)
            local sig = tostring(entry.from) .. "|" .. tostring(entry.text)
            if slot._sig ~= sig then
                slot._sig = sig
                slot.lbl:SetText(entry.text or "")
                if entry.from == "me" then
                    slot.row:SetStyle({ justifyContent = "flex-end" })
                    slot.bubble:SetStyle({ width = "90%", maxWidth = "90%", backgroundColor = UITheme.PL.bubbleMeBg, borderWidth = 0, paddingHorizontal = 9, paddingVertical = 6 })
                    slot.lbl:SetFontColor(UITheme.PL.white)
                    slot.lbl:SetStyle({ textAlign = "left" })
                elseif entry.from == "sys" then
                    slot.row:SetStyle({ justifyContent = "center" })
                    slot.bubble:SetStyle({ width = "96%", maxWidth = "96%", backgroundColor = UITheme.PL.sysPillBg, borderWidth = 0, paddingHorizontal = 8, paddingVertical = 3 })
                    slot.lbl:SetFontColor(UITheme.PL.textSub)
                    slot.lbl:SetStyle({ textAlign = "center" })
                else
                    slot.row:SetStyle({ justifyContent = "flex-start" })
                    slot.bubble:SetStyle({ width = "92%", maxWidth = "92%", backgroundColor = UITheme.PL.bubbleOtherBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder, paddingHorizontal = 9, paddingVertical = 6 })
                    slot.lbl:SetFontColor(UITheme.PL.text)
                    slot.lbl:SetStyle({ textAlign = "left" })
                end
            end
        elseif slot then
            slot._sig = nil
            setVis(slot.row, false)
        end
    end
end

local function refreshLifeChatView(s)
    local cfg = selectedLifeId_ and LifeFriends.Get(selectedLifeId_) or nil
    if not cfg then
        viewMode_ = "list"
        PhoneModal.Refresh()
        return
    end
    local lfMap = LifeFriends.Ensure(s)
    local rec = lfMap and lfMap[cfg.id] or {}
    LifeFriends.MarkRead(s, cfg.id)

    refs.lifeChatTitle:SetText(cfg.name)
    refs.lifeChatTrust:SetText("好感 " .. tostring(math.floor(rec.trust or cfg.initTrust or 15)))
    refs.lifeChatAvatar:SetSource("Textures/" .. (cfg.portrait or "ui_hd/portraits/life_01.png"))
    refs.lifeChatSub:SetText(cfg.role or "日常好友")

    local logKey = "life_" .. tostring(cfg.id)
    local logs = (s.p1 and s.p1.phoneLogs and s.p1.phoneLogs[logKey]) or {}
    local lStartIdx = math.max(1, #logs - MAX_LIFE_CHAT_SLOTS + 1)
    for ci = 1, MAX_LIFE_CHAT_SLOTS do
        local slot = refs.lifeChatSlots[ci]
        local entry = logs[lStartIdx + ci - 1]
        if slot and entry then
            setVis(slot.row, true)
            local sig = tostring(entry.from) .. "|" .. tostring(entry.text)
            if slot._sig ~= sig then
                slot._sig = sig
                slot.lbl:SetText(entry.text or "")
                if entry.from == "me" then
                    slot.row:SetStyle({ justifyContent = "flex-end" })
                    slot.bubble:SetStyle({ width = "90%", maxWidth = "90%", backgroundColor = UITheme.PL.bubbleMeBg, borderWidth = 0, paddingHorizontal = 9, paddingVertical = 6 })
                    slot.lbl:SetFontColor(UITheme.PL.white)
                    slot.lbl:SetStyle({ textAlign = "left" })
                elseif entry.from == "sys" then
                    slot.row:SetStyle({ justifyContent = "center" })
                    slot.bubble:SetStyle({ width = "96%", maxWidth = "96%", backgroundColor = UITheme.PL.sysPillBg, borderWidth = 0, paddingHorizontal = 8, paddingVertical = 3 })
                    slot.lbl:SetFontColor(UITheme.PL.textSub)
                    slot.lbl:SetStyle({ textAlign = "center" })
                else
                    slot.row:SetStyle({ justifyContent = "flex-start" })
                    slot.bubble:SetStyle({ width = "92%", maxWidth = "92%", backgroundColor = UITheme.PL.bubbleOtherBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder, paddingHorizontal = 9, paddingVertical = 6 })
                    slot.lbl:SetFontColor(UITheme.PL.text)
                    slot.lbl:SetStyle({ textAlign = "left" })
                end
            end
        elseif slot then
            slot._sig = nil
            setVis(slot.row, false)
        end
    end

    local pending = rec.pendingPing
    local pObj = pending and cfg.pings and cfg.pings[pending.pingIdx] or nil
    if pObj and pObj.choices then
        setVis(refs.lifePingBox, true)
        setVis(refs.lifeIdleRow, false)
        setVis(refs.lifeTopicBox, false)
        for pi = 1, 3 do
            local b = refs.lifePingBtns[pi]
            local ch = pObj.choices[pi]
            if b and ch then
                setVis(b, true)
                b:SetLabel(ch.label or "回复")
            elseif b then
                setVis(b, false)
            end
        end
    else
        setVis(refs.lifePingBox, false)
        setVis(refs.lifeIdleRow, true)
        local curDay = math.max(1, math.floor(s.day or 1))
        local chatDone = (rec.lastChatDay or 0) == curDay
        refs.btnLifeChat:SetLabel(chatDone and "今天已聊过" or (lifeTopicOpen_ and "收起话题" or "发消息聊聊"))
        refs.btnLifeChat:SetVariant(chatDone and "light_slate" or "light_blue")
        refs.btnLifeChat:SetBtnDisabled(chatDone)
        if lifeTopicOpen_ and not chatDone and cfg.idleTopics then
            setVis(refs.lifeTopicBox, true)
            for ti = 1, 3 do
                local tb = refs.lifeTopicBtns[ti]
                local ch = cfg.idleTopics[ti]
                if tb and ch then
                    setVis(tb, true)
                    tb:SetLabel(ch.label or "聊聊")
                elseif tb then
                    setVis(tb, false)
                end
            end
        else
            setVis(refs.lifeTopicBox, false)
        end
    end
end

function PhoneModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s then return end

    local isHome = (activeApp_ == "home")
    local isQQ = (activeApp_ == "qq")
    local isMarket = (activeApp_ == "market")
    local isLedger = (activeApp_ == "ledger")
    local isBrowser = (activeApp_ == "xianyu" or activeApp_ == "tieba")
    local isOrders = (activeApp_ == "orders")
    local isEsports = (activeApp_ == "esports")
    local isShortVideo = (activeApp_ == "shortvideo")

    if not isOrders and ordersAppApi_ and ordersAppApi_.close then
        ordersAppApi_.close()
    end

    setVis(homeAppApi_ and homeAppApi_.view, isHome)
    setVis(refs.qqRootView, isQQ)
    setVis(marketAppApi_ and marketAppApi_.view, isMarket)
    setVis(ledgerAppApi_ and ledgerAppApi_.view, isLedger)
    setVis(browserAppApi_ and browserAppApi_.view, isBrowser)
    setVis(ordersAppApi_ and ordersAppApi_.view, isOrders)
    setVis(esportsAppApi_ and esportsAppApi_.view, isEsports)
    setVis(shortVideoApi_ and shortVideoApi_.view, isShortVideo)

    local showTopBar = isMarket or isLedger or isBrowser or isOrders or isEsports or (isQQ and (viewMode_ == "list" or viewMode_ == "stories"))
    setVis(refs.appTopBar, showTopBar)
    if showTopBar then
        local lightBar = (not isBrowser) and (not isOrders) and (not isMarket) and (not isEsports)
        if refs.appBackBtn and refs.appBackBtn.SetVariant then refs.appBackBtn:SetVariant(lightBar and "light_slate" or "slate") end
        if refs.navBackBtn and refs.navBackBtn.SetVariant then refs.navBackBtn:SetVariant(lightBar and "light_slate" or "slate") end
        if refs.appCloseBtn and refs.appCloseBtn.SetVariant then refs.appCloseBtn:SetVariant(lightBar and "light_slate" or "slate") end
        refs.appTitleLbl:SetFontColor(lightBar and UITheme.PL.text or UITheme.C.gold)
        if isQQ then
            refs.appTitleLbl:SetText(viewMode_=="stories" and "企聊 · 小剧场" or "企聊 · 群聊与好友")
        elseif isOrders then
            refs.appTitleLbl:SetText("订单中心 · 接单交付")
        elseif isEsports then
            refs.appTitleLbl:SetText("电竞赛事 · 网吧争霸")
        elseif isMarket then
            refs.appTitleLbl:SetText("游戏交易大厅")
        elseif isLedger then
            refs.appTitleLbl:SetText("收支账本 · 流水复盘")
        elseif activeApp_ == "xianyu" then
            refs.appTitleLbl:SetText("咸鱼淘货 · 二手数码")
        else
            refs.appTitleLbl:SetText("水吧招单 · 私客情报")
        end
    end

    if isHome then
        if homeAppApi_ and homeAppApi_.refresh then homeAppApi_.refresh() end
        return
    elseif isShortVideo then
        if shortVideoApi_ and shortVideoApi_.refresh then shortVideoApi_.refresh() end
        return
    elseif isOrders then
        if ordersAppApi_ and ordersAppApi_.refresh then ordersAppApi_.refresh() end
        return
    elseif isEsports then
        if esportsAppApi_ and esportsAppApi_.refresh then esportsAppApi_.refresh() end
        return
    elseif isMarket then
        if marketAppApi_ and marketAppApi_.refresh then marketAppApi_.refresh() end
        return
    elseif isLedger then
        if ledgerAppApi_ and ledgerAppApi_.refresh then ledgerAppApi_.refresh() end
        return
    elseif isBrowser then
        if browserAppApi_ and browserAppApi_.refresh then browserAppApi_.refresh() end
        return
    end

    local isStories = viewMode_ == "stories"
    setVis(storyApi_.view, isStories)
    local isList = (viewMode_ == "list")
    local isChat = (viewMode_ == "chat")
    if not isChat then seriesPreview_ = nil end
    local isCrewChat = (viewMode_ == "crew_chat")
    local isPatronChat = (viewMode_ == "patron_chat")
    local isLifeChat = (viewMode_ == "life_chat")
    local isGirlfriend = (viewMode_ == "girlfriend")
    local isGroup = (viewMode_ == "group")
    local isRpGroup = (viewMode_ == "redpacket_group")
    local isVideo = (viewMode_ == "videocall")
    setVis(refs.listView, isList)
    setVis(refs.chatView, isChat)
    setVis(refs.crewChatView, isCrewChat)
    setVis(refs.patronChatView, isPatronChat)
    setVis(refs.lifeChatView, isLifeChat)
    if girlfriendApi_ and girlfriendApi_.view then setVis(girlfriendApi_.view, isGirlfriend) end
    if groupChatApi_ and groupChatApi_.view then setVis(groupChatApi_.view, isGroup) end
    if rpGroupApi_ and rpGroupApi_.view then setVis(rpGroupApi_.view, isRpGroup) end
    setVis(refs.videoView, isVideo)

    if isStories then return end
    if isVideo then
        refreshVideoCallView(s)
        return
    end
    if isGirlfriend then
        if girlfriendApi_ and girlfriendApi_.refresh then girlfriendApi_.refresh() end
        return
    end
    if isGroup then
        if groupChatApi_ and groupChatApi_.refresh then groupChatApi_.refresh() end
        return
    end
    if isRpGroup then
        if rpGroupApi_ and rpGroupApi_.refresh then rpGroupApi_.refresh() end
        return
    end
    if isCrewChat then
        refreshCrewChatView(s)
        return
    end
    if isPatronChat then
        refreshPatronChatView(s)
        return
    end
    if isLifeChat then
        refreshLifeChatView(s)
        return
    end

    if isList then
        local friendCount = 1
        local reqCount = 0

        local gf = Girlfriend.Ensure(s)
        local gfUnread = Girlfriend.HasUnread(s)
        if refs.lilyEntryDot then refs.lilyEntryDot:SetVisible(gfUnread) end
        if refs.lilyEntryAvatar then refs.lilyEntryAvatar:SetSource(GirlfriendData.AVATAR, 1.0, false, gfUnread) end
        if refs.lilyEntryTag and gf then
            if gf.brokenUp then
                refs.lilyEntryTag:SetText("可复合")
                refs.lilyEntryTag:SetFontColor(UITheme.PL.amber)
            elseif gf.activeReq then
                refs.lilyEntryTag:SetText(gf.activeReq.short or "发来消息")
                refs.lilyEntryTag:SetFontColor(UITheme.PL.red)
            elseif gf.sketchbook.current or Girlfriend.Book.Available(s,gf) then
                local index=#gf.sketchbook.pages+1
                refs.lilyEntryTag:SetText(string.format("手绘本 · 第%d页",index))
                refs.lilyEntryTag:SetFontColor(UITheme.PL.pink)
            else
                local pct = Girlfriend.GetBonusPct(s)
                refs.lilyEntryTag:SetText(pct > 0 and string.format("+%d%%", pct) or "恋爱中")
                refs.lilyEntryTag:SetFontColor(UITheme.PL.pink)
            end
        end

        local openGroupCnt = OrderGroup.CountOpenOffers(s)
        local groupUnread = OrderGroup.HasUnread(s)
        if refs.groupEntryDot then refs.groupEntryDot:SetVisible(groupUnread) end
        if refs.groupEntryTag then
            refs.groupEntryTag:SetText(openGroupCnt > 0 and (openGroupCnt .. "单待抢") or "286人")
            refs.groupEntryTag:SetFontColor(openGroupCnt > 0 and UITheme.PL.gold or UITheme.PL.green)
        end
        local rp = RedPacketGroup.Ensure(s)
        local showRp = rp and (rp.status == "active" or rp.status == "dissolved")
        if refs.activeGroupHdr then
            refs.activeGroupHdr:SetText(showRp and "▼ 群聊 (2)" or "▼ 群聊 (1)")
        end
        if refs.rpGroupEntryRow then
            setVis(refs.rpGroupEntryRow, showRp)
            if showRp then
                local dissolved = (rp.status == "dissolved")
                local rpUnread = RedPacketGroup.HasAlert(s)
                refs.rpGroupEntryAvatar:SetSource(rp.bossAvatar or "Textures/ui_hd/portraits/npc_haoge.png", 1.0, false, rpUnread)
                refs.rpGroupEntryDot:SetVisible(rpUnread)
                refs.rpGroupEntryName:SetText(dissolved and ((rp.groupName or "庆功红包群") .. "(已解散)") or (rp.groupName or "大佬庆功红包群"))
                refs.rpGroupEntryName:SetFontColor(dissolved and UITheme.PL.textSub or UITheme.PL.text)
                refs.rpGroupEntryTag:SetText(dissolved and "已解散" or (rpUnread and "抢红包!" or string.format("%d/%d轮", rp.sentRounds or 0, rp.totalRounds or 12)))
                refs.rpGroupEntryTag:SetFontColor(dissolved and UITheme.PL.textDim or (rpUnread and UITheme.PL.red or UITheme.PL.amber))
            end
        end

        local function fillAvatarGrid(gridObj, items, bindFn)
            if not gridObj then return end
            local count = #items
            local usedRows = (count > 0) and math.ceil(count / 4) or 0
            for ri, rowPanel in ipairs(gridObj.rows or {}) do
                setVis(rowPanel, ri <= usedRows)
            end
            local maxCells = usedRows * 4
            for si, slot in ipairs(gridObj.slots or {}) do
                local item = items[si]
                if item then
                    slot._empty = false
                    slot.avatar:SetVisible(true)
                    slot.nameLbl:SetVisible(true)
                    bindFn(slot, item)
                elseif si <= maxCells then
                    slot._empty = true
                    slot._kind = nil
                    slot._memberId = nil
                    slot._bossId = nil
                    slot._patronId = nil
                    slot._lifeId = nil
                    slot._npcId = nil
                    slot._unlockHint = nil
                    slot.avatar:SetVisible(false)
                    slot.nameLbl:SetVisible(false)
                    slot.dot:SetVisible(false)
                    slot.tagPill:SetVisible(false)
                end
            end
        end

        -- 汇总全量已加联系人，按「玩家主动联系频率」实时划分为「常用联系人」与「好友」
        local allContacts = {}

        -- 1) 打手小弟
        local crewMembers = Crew.GetMembers(s)
        local cr = Crew.Ensure(s)
        local crewPendMap = {}
        for _, poItem in ipairs((cr and cr.pendingPayouts) or {}) do
            if poItem.memberId and not crewPendMap[poItem.memberId] then
                crewPendMap[poItem.memberId] = poItem
            end
        end
        for _, m in ipairs(crewMembers) do
            local po = crewPendMap[m.id]
            local unreadQq = (QQBus.IsCrewUnread(s, m.id) == true)
            local tagTxt, tagBg = nil, nil
            if m.strike then
                tagTxt = "罢工"; tagBg = { 188, 44, 50, 238 }
            elseif po then
                tagTxt = po.win and "结薪" or "复盘"; tagBg = { 176, 120, 22, 238 }
            elseif m.activeOrder then
                tagTxt = "打单"; tagBg = { 34, 126, 86, 234 }
            end
            allContacts[#allContacts + 1] = {
                kind = "crew", id = m.id, contactKey = "crew:" .. tostring(m.id),
                name = UITheme.Utf8Trunc(m.name or "打手", 5),
                portrait = "Textures/" .. (m.portrait or "ui_hd/portraits/buddy_ajie.png"),
                unread = unreadQq, urgent = unreadQq,
                tagText = tagTxt, tagBg = tagBg, nameColor = UITheme.PL.gold, prio = 2,
            }
        end

        -- 2) 水吧私客
        local pbAdded = PrivateBoss.GetAddedBosses(s)
        for _, boss in ipairs(pbAdded) do
            local inq = boss.inquiry
            local activeStage = inq and (inq.stage == "ask_take" or inq.stage == "ask_price" or inq.stage == "haggle")
            local urgent = (boss.unread == true)
            allContacts[#allContacts + 1] = {
                kind = "pb", id = boss.id, contactKey = "pb:" .. tostring(boss.id),
                name = UITheme.Utf8Trunc(boss.name or "私客", 5),
                portrait = "Textures/" .. boss.portrait,
                unread = urgent, urgent = urgent,
                tagText = activeStage and "谈单" or nil, tagBg = { 166, 62, 138, 238 },
                nameColor = UITheme.PL.gold, prio = 3,
            }
        end

        -- 新朋友申请：水吧论坛私客 + 网吧熟人
        local pbReqs = PrivateBoss.GetPendingRequests(s)
        for ri = 1, MAX_PB_REQ_SLOTS do
            local card = refs.pbReqCards[ri]
            local boss = pbReqs[ri]
            if card and boss then
                card._bossId = boss.id
                setVis(card.card, true)
                reqCount = reqCount + 1
                card.rAvatar:SetSource("Textures/" .. boss.portrait, 1.0, false, true)
                card.rName:SetText(boss.name)
                card.rFrom:SetText("水吧私客")
            elseif card then
                card._bossId = nil
                setVis(card.card, false)
            end
        end

        local patronReqs = QQBus.GetPendingPatrons(s, Crew, Npcs)
        for pi = 1, MAX_PATRON_REQ_SLOTS do
            local card = refs.patronReqCards[pi]
            local req = patronReqs[pi]
            if card and req then
                card._patronId = req.id
                setVis(card.card, true)
                reqCount = reqCount + 1
                card.rAvatar:SetSource("Textures/" .. (req.portrait or "ui_hd/portraits/npc_suwanqing.png"), 1.0, false, true)
                card.rName:SetText(req.name)
                card.rFrom:SetText(string.format("好感 %d", math.floor(req.trust or 25)))
            elseif card then
                card._patronId = nil
                setVis(card.card, false)
            end
        end

        -- 3) 网吧熟人
        local patronAdded = QQBus.GetAddedPatrons(s, Crew, Npcs)
        for _, item in ipairs(patronAdded) do
            allContacts[#allContacts + 1] = {
                kind = "patron", id = item.id, contactKey = "patron:" .. tostring(item.id),
                name = UITheme.Utf8Trunc(item.name or "熟人", 5),
                portrait = "Textures/" .. (item.portrait or "ui_hd/portraits/npc_suwanqing.png"),
                unread = (item.unread == true), urgent = (item.unread == true),
                tagText = nil, nameColor = UITheme.PL.text, prio = 4,
            }
        end

        -- 4) 行业联系人（含开局已有妈妈/小刘/老王/阿彪）
        local lockedNpcs = {}
        for _, nid in ipairs(Npcs.ORDER or {}) do
            local cfg = Npcs.Get(nid)
            local st = (s.npcs and s.npcs[nid]) or { trust = 10, unread = false, added = false, requestPending = false }
            local reqC = refs.reqCards[nid]
            if st.added then
                local urgent = (st.unread == true)
                local owes = (nid == "baoge" and s.p1 and s.p1.loan and (s.p1.loan.totalOwed or 0) > 0)
                allContacts[#allContacts + 1] = {
                    kind = "npc", id = nid, contactKey = "npc:" .. tostring(nid),
                    name = shortContactName(nid, cfg.name or nid),
                    portrait = "Textures/ui_hd/" .. cfg.portrait,
                    unread = urgent, urgent = urgent or owes,
                    tagText = owes and "欠款" or nil, tagBg = { 188, 44, 50, 238 },
                    nameColor = owes and UITheme.PL.red or UITheme.PL.text, prio = 5,
                }
                setVis(reqC, false)
            elseif st.requestPending then
                reqCount = reqCount + 1
                setVis(reqC, true)
            else
                lockedNpcs[#lockedNpcs + 1] = { nid = nid, cfg = cfg }
                setVis(reqC, false)
            end
        end

        -- 5) 8位生活化普通好友（默认全在好友栏，隔天找你聊生活）
        local lfMap = LifeFriends.Ensure(s)
        for _, fid in ipairs(LifeFriends.ORDER or {}) do
            local cfg = LifeFriends.Get(fid)
            local rec = lfMap and lfMap[fid]
            if cfg and rec and rec.added then
                local unreadLf = (rec.unread == true)
                allContacts[#allContacts + 1] = {
                    kind = "life", id = fid, contactKey = "life:" .. tostring(fid),
                    name = shortContactName(fid, cfg.shortName or cfg.name or fid),
                    portrait = "Textures/" .. (cfg.portrait or "ui_hd/portraits/life_01.png"),
                    unread = unreadLf, urgent = unreadLf,
                    tagText = (rec.pendingPing ~= nil) and "留言" or nil,
                    tagBg = { 56, 146, 224, 232 },
                    nameColor = UITheme.PL.text, prio = 6,
                }
            end
        end

        local freqItems, normalItems = {}, {}
        for _, item in ipairs(allContacts) do
            local isFreq, stats = QQBus.IsFrequentContact(s, item.contactKey)
            item._freqStats = stats
            if isFreq then
                freqItems[#freqItems + 1] = item
            else
                normalItems[#normalItems + 1] = item
            end
        end
        table.sort(freqItems, function(a, b)
            if a.unread ~= b.unread then return a.unread end
            local sa, sb = a._freqStats or {}, b._freqStats or {}
            if (sa.recentDays or 0) ~= (sb.recentDays or 0) then return (sa.recentDays or 0) > (sb.recentDays or 0) end
            if (sa.total or 0) ~= (sb.total or 0) then return (sa.total or 0) > (sb.total or 0) end
            return (sa.lastDay or 0) > (sb.lastDay or 0)
        end)
        table.sort(normalItems, function(a, b)
            if a.unread ~= b.unread then return a.unread end
            if (a.prio or 9) ~= (b.prio or 9) then return (a.prio or 9) < (b.prio or 9) end
            return (a.name or "") < (b.name or "")
        end)

        local function bindUnifiedContact(slot, item)
            slot._kind = item.kind
            slot._memberId = (item.kind == "crew") and item.id or nil
            slot._bossId = (item.kind == "pb") and item.id or nil
            slot._patronId = (item.kind == "patron") and item.id or nil
            slot._lifeId = (item.kind == "life") and item.id or nil
            slot._npcId = (item.kind == "npc") and item.id or nil
            slot.avatar:SetSource(item.portrait, 1.0, false, item.urgent == true)
            slot.dot:SetVisible(item.unread == true)
            slot.nameLbl:SetText(item.name or "")
            slot.nameLbl:SetFontColor(item.nameColor or UITheme.PL.text)
            if item.tagText then
                slot.tagPill:SetVisible(true)
                slot.tagPill:SetStyle({ backgroundColor = item.tagBg or { 188, 44, 50, 238 } })
                slot.tagLbl:SetText(item.tagText)
            else
                slot.tagPill:SetVisible(false)
            end
        end

        friendCount = friendCount + #allContacts
        refs.freqGroupHdr:SetText(string.format("▼ 常用联系人 (%d)", #freqItems))
        setVis(refs.freqEmptyLbl, #freqItems == 0)
        fillAvatarGrid(refs.freqGrid, freqItems, bindUnifiedContact)

        refs.friendGroupHdr:SetText(string.format("▼ 好友 (%d)", #normalItems))
        fillAvatarGrid(refs.friendGrid, normalItems, bindUnifiedContact)

        fillAvatarGrid(refs.lockedGrid, lockedNpcs, function(slot, rec)
            local cfg = rec.cfg
            slot._npcName = cfg.name
            slot._unlockHint = cfg.unlockHint or "继续经营后自动相遇"
            slot.avatar:SetSource("Textures/ui_hd/" .. cfg.portrait, 0.48, true, false)
            slot.dot:SetVisible(false)
            slot.tagPill:SetVisible(true)
            slot.tagPill:SetStyle({ backgroundColor = { 112, 128, 156, 232 } })
            slot.tagLbl:SetText("未解锁")
            slot.nameLbl:SetText(shortContactName(cfg.id, cfg.name or ""))
            slot.nameLbl:SetFontColor(UITheme.PL.textDim)
        end)

        refs.tabFriendsBtn:SetLabel(string.format("好友 (%d)", friendCount))
        refs.tabFriendsBtn:SetVariant(listTab_ == "friends" and "light_blue" or "light_slate")
        refs.tabReqBtn:SetLabel(reqCount > 0 and string.format("新朋友 (%d)", reqCount) or "新朋友")
        refs.tabReqBtn:SetVariant(listTab_ == "requests" and "light_blue" or "light_slate")
        if refs.tabReqDot then refs.tabReqDot:SetVisible(reqCount > 0) end

        setVis(refs.friendsScroll, listTab_ == "friends")
        setVis(refs.requestsPanel, listTab_ == "requests")
        setVis(refs.reqEmptyLbl, reqCount == 0)
        setVis(refs.lockedHeaderLbl, #lockedNpcs > 0)
    else
        local pbBoss = PrivateBoss.GetBoss(s, selectedNpcId_)
        refs.loanBanner:SetStyle(pbBoss and {
            borderColor = { 157, 204, 191, 255 }, backgroundColor = { 232, 248, 244, 255 },
        } or {
            borderColor = { 226, 98, 108, 210 }, backgroundColor = { 255, 236, 238, 250 },
        })
        if pbBoss then
            pbBoss.unread = false
            refs.chatTitle:SetText(pbBoss.name)
            refs.chatTrust:SetText(string.format("信任 %d · 成%d单", math.floor(pbBoss.trust or 12), pbBoss.completedCount or 0))
            refs.chatAvatar:SetSource("Textures/" .. pbBoss.portrait)
            refs.chatRole:SetText((pbBoss.role or "水吧私人老板") .. " · " .. (pbBoss.personalityTag or ""))

            local logs = pbBoss.chatLogs or {}
            local canSign = PrivateBoss.CanOfferSeries(s, pbBoss)
            if not canSign or seriesPreview_ ~= pbBoss.inquiry then seriesPreview_ = nil end
            if seriesPreview_ then
                logs = {
                    { from = "npc", text = string.format("「%s」每天一单，约%d分钟。", seriesPreview_.title, seriesPreview_.duration) },
                    { from = "npc", text = "占一格，连发三天。每天此时起12小时内开工。" },
                    { from = "npc", text = "逾期或失败就停约，已赚照付，尾款取消。" },
                }
            end
            for si = 1, MAX_CHAT_SLOTS do
                local slot = refs.chatSlots[si]
                local entry = logs[math.max(0, #logs - MAX_CHAT_SLOTS) + si]
                if entry then
                    setVis(slot.row, true)
                    slot.lbl:SetText(entry.text)
                    if entry.from == "me" then
                        slot.row:SetStyle({ justifyContent = "flex-end" })
                        slot.bubble:SetStyle({ width = "90%", maxWidth = "90%", backgroundColor = UITheme.PL.bubbleMeBg, borderWidth = 0, paddingHorizontal = 9, paddingVertical = 6 })
                        slot.lbl:SetFontColor(UITheme.PL.white)
                        slot.lbl:SetStyle({ textAlign = "left" })
                    elseif entry.from == "sys" then
                        slot.row:SetStyle({ justifyContent = "center" })
                        slot.bubble:SetStyle({ width = "96%", maxWidth = "96%", backgroundColor = UITheme.PL.sysPillBg, borderWidth = 0, paddingHorizontal = 8, paddingVertical = 3 })
                        slot.lbl:SetFontColor(UITheme.PL.textSub)
                        slot.lbl:SetStyle({ textAlign = "center" })
                    else
                        slot.row:SetStyle({ justifyContent = "flex-start" })
                        slot.bubble:SetStyle({ width = "92%", maxWidth = "92%", backgroundColor = UITheme.PL.bubbleOtherBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder, paddingHorizontal = 9, paddingVertical = 6 })
                        slot.lbl:SetFontColor(UITheme.PL.text)
                        slot.lbl:SetStyle({ textAlign = "left" })
                    end
                else
                    setVis(slot.row, false)
                end
            end

            setVis(refs.loanPanel, false)
            setVis(refs.topicBox, false)
            setVis(refs.btnRow, false)
            setVis(refs.pbNegBox, true)

            local inq = pbBoss.inquiry
            local stage = inq and inq.stage
            setVis(refs.loanBanner, inq ~= nil)
            if inq then
                refs.loanBannerIcon:SetKind(stage == "agreed" and "diamond" or "flame")
                refs.loanBannerIcon:SetVisible(true)
                local depTxt = inq.depositFree and "免押" or ("押¥" .. math.floor(inq.fairPrice * 0.15))
                if seriesPreview_ then
                    refs.loanBannerLbl:SetText(string.format("每天 ¥%d · 免押 · 全勤再奖 ¥%d", inq.qLow, inq.qLow))
                    refs.loanBannerLbl:SetFontColor(UITheme.PL.green)
                elseif stage == "agreed" then
                    refs.loanBannerLbl:SetText(string.format("已成交·%s %s ¥%d", inq.gameShort, inq.title, inq.agreedPrice or inq.qMid))
                    refs.loanBannerLbl:SetFontColor(UITheme.PL.green)
                elseif stage == "haggle" then
                    refs.loanBannerLbl:SetText(string.format("%s·%s 还价¥%d (%s)", inq.gameShort, inq.title, inq.counterPrice or inq.qMid, depTxt))
                    refs.loanBannerLbl:SetFontColor(UITheme.PL.gold)
                else
                    refs.loanBannerLbl:SetText(string.format("%s·%s 约%d分 (%s)", inq.gameShort, inq.title, inq.duration or 60, depTxt))
                    refs.loanBannerLbl:SetFontColor(UITheme.PL.blue)
                end
            end

            local b1, b2, b3 = refs.pbChoiceBtns[1], refs.pbChoiceBtns[2], refs.pbChoiceBtns[3]
            if seriesPreview_ then
                setVis(b1, true); setVis(b2, true); setVis(b3, false)
                b1:SetLabel("签三日约"); b1:SetVariant("gold")
                b2:SetLabel("返回"); b2:SetVariant("light_slate")
            elseif stage == "ask_take" then
                setVis(b1, true); setVis(b2, true); setVis(b3, canSign)
                b1:SetLabel("单次报价"); b1:SetVariant("gold")
                b2:SetLabel("暂不接"); b2:SetVariant("light_slate")
                b3:SetLabel("看三日约"); b3:SetVariant("light_blue")
            elseif stage == "ask_price" and inq then
                setVis(b1, true); setVis(b2, true); setVis(b3, true)
                b1:SetLabel("稳价 ¥" .. (inq.qLow or 50));  b1:SetVariant("light_green")
                b2:SetLabel("公道 ¥" .. (inq.qMid or 65));  b2:SetVariant("light_blue")
                b3:SetLabel("高报 ¥" .. (inq.qHigh or 85)); b3:SetVariant("gold")
            elseif stage == "haggle" and inq then
                setVis(b1, true); setVis(b2, true); setVis(b3, false)
                b1:SetLabel("成交 ¥" .. (inq.counterPrice or inq.qMid)); b1:SetVariant("gold")
                b2:SetLabel("坚持 ¥" .. (inq.quotedPrice or inq.qHigh));  b2:SetVariant("danger")
            elseif stage == "agreed" then
                setVis(b1, true); setVis(b2, false); setVis(b3, false)
                b1:SetLabel("去「订单」开打/派单 ›"); b1:SetVariant("gold")
            else
                setVis(b1, true); setVis(b2, false); setVis(b3, false)
                b1:SetLabel("返回联系人列表"); b1:SetVariant("light_slate")
            end
            return
        end

        setVis(refs.feijieFavorBar, selectedNpcId_ == "feijie")
        local privOrd = (selectedNpcId_ == "feijie") and findOfferForNpc(s, "feijie") or nil
        local hasPrivCard = (privOrd ~= nil and privOrd.privateToPlayer == true)
        setVis(refs.feijiePrivCard, hasPrivCard)
        if selectedNpcId_ == "feijie" then
            local abFav = State.EnsureAdBuffs(s)
            local fDays = abFav and (abFav.feijieFavorDays or 0) or 0
            if fDays > 0 then
                refs.feijieFavorLbl:SetText(string.format("青睐中 · 剩%d天", fDays))
                refs.feijieFavorBtn:SetLabel("已享特权")
                refs.feijieFavorBtn:SetVariant("light_slate")
                refs.feijieFavorBtn:SetBtnDisabled(true)
            else
                refs.feijieFavorLbl:SetText("5天好单先私发")
                refs.feijieFavorBtn:SetLabel("青睐5天")
                refs.feijieFavorBtn:SetVariant("light_blue")
                refs.feijieFavorBtn:SetBtnDisabled(false)
            end
            if hasPrivCard and privOrd then
                refs.feijiePrivTitle:SetText("【私发】" .. (privOrd.title or "大老板单"))
                refs.feijiePrivSub:SetText(string.format("押¥%d · 赚¥%d · 专属保留中", privOrd.deposit or 30, privOrd.reward or 88))
            end
        end

        setVis(refs.btnRow, true)
        setVis(refs.pbNegBox, false)
        local cfg = Npcs.Get(selectedNpcId_)
        local st = (s.npcs and s.npcs[selectedNpcId_]) or { trust = 10 }
        local rec = ensureDailyRec(s, selectedNpcId_)
        local logs = ensureChatSeeded(s, selectedNpcId_)

        refs.chatTitle:SetText(cfg.name)
        refs.chatTrust:SetText("好感 " .. tostring(math.floor(st.trust or 10)))
        refs.chatAvatar:SetSource("Textures/ui_hd/" .. cfg.portrait)
        refs.chatRole:SetText(cfg.role .. " · " .. cfg.desc)

        -- 渲染真实时间线聊天气泡（按数组顺序，最新发出的在上方，紧跟最新回复在最底！）
        for si = 1, MAX_CHAT_SLOTS do
            local slot = refs.chatSlots[si]
            local entry = logs[si]
            if entry then
                setVis(slot.row, true)
                slot.lbl:SetText(entry.text)
                if entry.from == "me" then
                    slot.row:SetStyle({ justifyContent = "flex-end" })
                    slot.bubble:SetStyle({
                        width = "90%", maxWidth = "90%", backgroundColor = UITheme.PL.bubbleMeBg, borderWidth = 0, paddingHorizontal = 9, paddingVertical = 6,
                    })
                    slot.lbl:SetFontColor(UITheme.PL.white)
                    slot.lbl:SetStyle({ textAlign = "left" })
                elseif entry.from == "sys" then
                    slot.row:SetStyle({ justifyContent = "center" })
                    slot.bubble:SetStyle({
                        width = "96%", maxWidth = "96%", backgroundColor = UITheme.PL.sysPillBg, borderWidth = 0, paddingHorizontal = 8, paddingVertical = 3,
                    })
                    slot.lbl:SetFontColor(UITheme.PL.textSub)
                    slot.lbl:SetStyle({ textAlign = "center" })
                else
                    slot.row:SetStyle({ justifyContent = "flex-start" })
                    slot.bubble:SetStyle({
                        width = "92%", maxWidth = "92%", backgroundColor = UITheme.PL.bubbleOtherBg, borderWidth = 1, borderColor = UITheme.PL.bubbleBorder, paddingHorizontal = 9, paddingVertical = 6,
                    })
                    slot.lbl:SetFontColor(UITheme.PL.text)
                    slot.lbl:SetStyle({ textAlign = "left" })
                end
            else
                setVis(slot.row, false)
            end
        end

        -- 豹哥应急周转面板 & 企聊 限时派单状态条（飞姐 / K神 / 老板娘 / 豪哥）
        local isBaoge = (selectedNpcId_ == "baoge")
        local isOrderContact = (selectedNpcId_ == "feijie" or selectedNpcId_ == "kshen" or selectedNpcId_ == "bosslady" or selectedNpcId_ == "haoge")
        local activeOrd = isOrderContact and findOfferForNpc(s, selectedNpcId_) or nil
        local showOrderBanner = (activeOrd ~= nil) or (selectedNpcId_ == "feijie")
        setVis(refs.loanBanner, isBaoge or showOrderBanner)
        setVis(refs.loanPanel, isBaoge and loanPanelOpen_)
        if isBaoge then
            local loan = (s.p1 and s.p1.loan) or {}
            local owed = math.floor(loan.totalOwed or 0)
            if owed <= 0 then
                refs.loanBannerIcon:SetVisible(false)
                refs.loanBannerLbl:SetText("无待还 · 含10%服务费 · 按日计费")
                refs.loanBannerLbl:SetFontColor(UITheme.PL.gold)
            elseif (loan.overdueDays or 0) > 0 then
                refs.loanBannerIcon:SetKind("warn")
                refs.loanBannerIcon:SetVisible(true)
                refs.loanBannerLbl:SetText(string.format("到期未结%d天 · 待还¥%d", loan.overdueDays, owed))
                refs.loanBannerLbl:SetFontColor(UITheme.PL.red)
            else
                local leftDays = math.max(0, (loan.dueDay or s.day) - (s.day or 1))
                refs.loanBannerIcon:SetKind("warn")
                refs.loanBannerIcon:SetVisible(true)
                refs.loanBannerLbl:SetText(string.format("待还¥%d · 按日服务费 · 剩%d天", owed, (loan.dailyRate or 0.12) * 100, leftDays))
                refs.loanBannerLbl:SetFontColor(UITheme.PL.red)
            end
            for _, bb in ipairs(refs.loanBorrowBtns) do
                local blocked = owed >= 4500 or ((loan.overdueDays or 0) > 0)
                bb.btn:SetBtnDisabled(blocked)
            end
            refs.loanRepayPartBtn:SetBtnDisabled(owed <= 0 or (s.cash or 0) < 1)
            refs.loanRepayPartBtn:SetLabel(owed > 0 and string.format("还 ¥%d", math.min(300, owed)) or "还 ¥300")
            refs.loanRepayAllBtn:SetBtnDisabled(owed <= 0 or (s.cash or 0) < owed)
            refs.loanRepayAllBtn:SetLabel(owed > 0 and ("全清 ¥" .. owed) or "全额结清")
        elseif showOrderBanner then
            local ord = activeOrd
            if ord then
                local absMin = (s.day or 1) * 1440 + (s.minute or 0)
                local rem = math.max(0, (ord.expiresAt or 0) - absMin)
                local winPct = math.floor(Work.CalcOrderWinRate(s, ord, false) * 100 + 0.5)
                local gTag = ord.gameShort or "代练"
                if ord.tier == "gamble" then
                    refs.loanBannerIcon:SetKind("shield")
                    refs.loanBannerIcon:SetVisible(true)
                    refs.loanBannerLbl:SetText(string.format("%s·包赔 押¥%d 赚¥%d %d%% %d分", gTag, ord.deposit, ord.reward, winPct, rem))
                    refs.loanBannerLbl:SetFontColor(UITheme.PL.red)
                elseif ord.tier == "whale" then
                    refs.loanBannerIcon:SetKind("diamond")
                    refs.loanBannerIcon:SetVisible(true)
                    refs.loanBannerLbl:SetText(string.format("%s·肥单 押¥%d 赚¥%d %d%% %d分", gTag, ord.deposit, ord.reward, winPct, rem))
                    refs.loanBannerLbl:SetFontColor(UITheme.PL.gold)
                else
                    refs.loanBannerIcon:SetKind("flame")
                    refs.loanBannerIcon:SetVisible(true)
                    refs.loanBannerLbl:SetText(string.format("%s·急单 押¥%d 赚¥%d %d%% %d分", gTag, ord.deposit, ord.reward, winPct, rem))
                    refs.loanBannerLbl:SetFontColor(UITheme.PL.gold)
                end
            else
                refs.loanBannerIcon:SetKind("clock")
                refs.loanBannerIcon:SetVisible(true)
                refs.loanBannerLbl:SetText("企聊断单中 · 暂无新单，升名气可增频")
                refs.loanBannerLbl:SetFontColor(UITheme.PL.blue)
            end
        end

        local chatDone = (rec.chatDay == s.day)
        refs.btnSecondary:SetLabel(chatDone and "已聊" or (pickingTopic_ and "收起" or "发消息"))
        refs.btnSecondary:SetVariant(chatDone and "light_slate" or "light_blue")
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

        if activeOrd then
            refs.btnPrimary:SetLabel(string.format("押¥%d抢单", activeOrd.deposit or 0))
            refs.btnPrimary:SetVariant(activeOrd.tier == "gamble" and "danger" or "gold")
            refs.btnPrimary:SetBtnDisabled(false)
        elseif selectedNpcId_ == "mom" then
            if s.cash >= 200 then
                refs.btnPrimary:SetLabel("给妈转 ¥200")
                refs.btnPrimary:SetVariant("gold")
                refs.btnPrimary:SetBtnDisabled(false)
            else
                local vDone = (rec.videoDay == s.day)
                refs.btnPrimary:SetLabel(vDone and "今日已视频" or "视频报平安")
                refs.btnPrimary:SetVariant(vDone and "light_slate" or "light_green")
                refs.btnPrimary:SetBtnDisabled(vDone)
            end
        elseif selectedNpcId_ == "baoge" then
            refs.btnPrimary:SetLabel(loanPanelOpen_ and "收起周转面板" or "周转/还款")
            refs.btnPrimary:SetVariant(loanPanelOpen_ and "light_slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(false)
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
                refs.btnPrimary:SetVariant(aDone and "light_slate" or "light_green")
                refs.btnPrimary:SetBtnDisabled(aDone)
            end
        elseif selectedNpcId_ == "xiaoliu" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "已享提速" or "专线提速+8%")
            refs.btnPrimary:SetVariant(aDone and "light_slate" or "light_green")
            refs.btnPrimary:SetBtnDisabled(aDone)
        elseif selectedNpcId_ == "bosslady" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "引流推流中" or "暖心引流+40%")
            refs.btnPrimary:SetVariant(aDone and "light_slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(aDone)
        elseif selectedNpcId_ == "haoge" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "豪哥已在房" or "摇豪哥刷火箭")
            refs.btnPrimary:SetVariant(aDone and "light_slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(aDone)
        elseif selectedNpcId_ == "feijie" then
            local ord = s.p1 and s.p1.boostDispatch and s.p1.boostDispatch.active
            if ord then
                if ord.tier == "gamble" then
                    refs.btnPrimary:SetLabel("接包赔单")
                    refs.btnPrimary:SetVariant("danger")
                elseif ord.tier == "whale" then
                    refs.btnPrimary:SetLabel("抢肥单")
                    refs.btnPrimary:SetVariant("gold")
                else
                    refs.btnPrimary:SetLabel("抢急单")
                    refs.btnPrimary:SetVariant("gold")
                end
                refs.btnPrimary:SetBtnDisabled(false)
            else
                local aDone = (rec.actDay == s.day)
                local hasOrder = s.p1.phoneBuffs and s.p1.phoneBuffs.feijieBoostOrder
                refs.btnPrimary:SetLabel(hasOrder and "加价待用" or (aDone and "今日已领" or "要+30%单"))
                refs.btnPrimary:SetVariant((hasOrder or aDone) and "light_slate" or "gold")
                refs.btnPrimary:SetBtnDisabled(hasOrder or aDone)
            end
        elseif selectedNpcId_ == "kshen" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "点位生效中" or "要大红保险位")
            refs.btnPrimary:SetVariant(aDone and "light_slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(aDone)
        elseif selectedNpcId_ == "laoli" then
            local lowT = (st.trust or 0) < 25
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(lowT and "需好感25" or (aDone and "今日已领" or "外设85折券"))
            refs.btnPrimary:SetVariant((lowT or aDone) and "light_slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(lowT or aDone)
        elseif selectedNpcId_ == "laozhao" then
            local hasD = s.p1.phoneBuffs and s.p1.phoneBuffs.laozhaoDiscount
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(hasD and "88折券待用" or (aDone and "今日已领" or "五开88折券"))
            refs.btnPrimary:SetVariant((hasD or aDone) and "light_slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(hasD or aDone)
        elseif selectedNpcId_ == "qiangge" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "今日已问" or "学防封经验")
            refs.btnPrimary:SetVariant(aDone and "light_slate" or "light_green")
            refs.btnPrimary:SetBtnDisabled(aDone)
        end
    end
end

function PhoneModal.GetCurrentWallpaperIndex()
    local s = stateRef and stateRef()
    return UITheme.GetPhoneWallpaperIndex(s and s.day or 1)
end

function PhoneModal.GetCurrentWallpaperPath()
    local s = stateRef and stateRef()
    return UITheme.GetPhoneWallpaperPath(s and s.day or 1)
end

return PhoneModal
