-- ============================================================================
-- PhoneModal: 真实智能手机交互 + 微信好友申请解锁 + 真实时间线回复 + 豹哥高利贷 + 视频报平安
--   * 1. 分「好友列表」与「新的朋友」双标签页：仅展示已加好友；随游戏进度触发好友申请，支持手动「通过验证」或「扩列」
--   * 2. 修复消息顺序错乱问题：维护分联系人真实时间线聊天记录 phoneLogs，发出消息立刻在其下方收到真实回复
--   * 3. 放款大哥·豹哥：高砍头息+日息12%应急借钱，支持部分还款/全额结清，逾期强催收
--   * 4. 全新可解锁行业大佬：榜一大哥豪哥 / 派单飞姐 / 摸金K神 / 五开号商老赵 / 老板娘 / 老李 / 强哥
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Npcs = require("config/Npcs")
local Origins = require("config/Origins")
local Clock = require("core/Clock")
local Market = require("phase1/Market")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
local State = require("core/State")
local Skills = require("phase1/Skills")
local PrivateBoss = require("phase1/PrivateBoss")
local Crew = require("phase1/Crew")
local Browser = require("phase1/Browser")
local QQBus = require("phase1/QQBus")
local OrderGroup = require("phase1/OrderGroup")
local Games = require("config/Games")
local PhoneApps = require("ui/PhoneApps")
local BrowserModal = require("ui/BrowserModal")
local OrderGroupChatView = require("ui/OrderGroupChatView")
local Audio = require("core/AudioService")

local PhoneModal = {}

local function ge()
    return require("core/GameEngine")
end

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local activeApp_ = "home" -- "home" | "qq" | "market" | "ledger" | "xianyu" | "tieba"
local viewMode_ = "list" -- "list" | "chat" | "crew_chat" | "patron_chat" | "group" | "videocall"
local listTab_ = "friends" -- "friends" | "requests"
local selectedNpcId_ = "mom"
local selectedCrewId_ = nil
local selectedPatronId_ = nil
local pickingTopic_ = false
local loanPanelOpen_ = false

local homeAppApi_ = nil
local marketAppApi_ = nil
local ledgerAppApi_ = nil
local browserAppApi_ = nil
local groupChatApi_ = nil

local vcActive_ = false
local vcElapsed_ = 0
local vcResponded_ = false
local vcReplyMom_ = ""
local vcReplyMe_ = ""

local MAX_CHAT_SLOTS = 12
local MAX_PB_SLOTS = 6
local MAX_PB_REQ_SLOTS = 4
local MAX_CREW_SLOTS = 6
local MAX_CREW_CHAT_SLOTS = 8
local MAX_CREW_DISPATCH_SLOTS = 3
local MAX_PATRON_SLOTS = 10
local MAX_PATRON_REQ_SLOTS = 6
local MAX_PATRON_CHAT_SLOTS = 8

local refs = {
    appTopBar = nil,
    appBackBtn = nil,
    appTitleLbl = nil,
    qqRootView = nil,
    listView = nil,
    chatView = nil,
    crewChatView = nil,
    patronChatView = nil,
    videoView = nil,
    tabFriendsBtn = nil,
    tabReqBtn = nil,
    tabReqDot = nil,
    friendsScroll = nil,
    requestsPanel = nil,
    reqEmptyLbl = nil,
    lockedHeaderLbl = nil,
    crewGroupHdr = nil,
    crewGroupEmptyLbl = nil,
    pbGroupHdr = nil,
    patronGroupHdr = nil,
    npcGroupHdr = nil,
    crewFriendRows = {},
    contactRows = {},
    pbFriendRows = {},
    patronFriendRows = {},
    reqCards = {},
    pbReqCards = {},
    patronReqCards = {},
    lockedCards = {},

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
    chatSlots = {},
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
    props.getState = nil
    props.isHome = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.getState = getState
    self.isHome = isHome
end
function PhoneChassisBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 20 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 30
    local s = self.getState and self.getState()
    local homeMode = self.isHome and self.isHome()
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
        nvgRect(nvg, sx, sy, sw, 145)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy, sx, sy + 145,
            nvgRGBA(6, 9, 18, 138), nvgRGBA(6, 9, 18, 0)))
        nvgFill(nvg)
        -- 底部柔和渐隐暗层（护住桌面图标名称与毛玻璃Dock，保持中部人像清晰透亮）
        nvgBeginPath(nvg)
        nvgRect(nvg, sx, sy + sh - 190, sw, 190)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, sx, sy + sh - 190, sx, sy + sh,
            nvgRGBA(6, 9, 18, 0), nvgRGBA(6, 9, 18, 178)))
        nvgFill(nvg)
    else
        UITheme.DrawImageRounded(nvg, wpPath, sx, sy, sw, sh, sr, 0.20, "cover")
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, sy, sw, sh, sr)
        nvgFillColor(nvg, nvgRGBA(11, 15, 26, 224))
        nvgFill(nvg)
    end
    nvgRestore(nvg)

    -- 屏幕玻璃极细内沿反光
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx + 0.5, sy + 0.5, sw - 1, sh - 1, sr)
    nvgStrokeWidth(nvg, 0.9)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, homeMode and 48 or 34))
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

    -- 顶部真实状态栏：左上时间（带轻阴影）
    local cy = ny + nh * 0.5
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 10.5)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(0, 0, 0, 130))
    nvgText(nvg, sx + 17, cy + 1.3, clk)
    nvgFillColor(nvg, nvgRGBA(250, 252, 255, 250))
    nvgText(nvg, sx + 16, cy + 0.5, clk)

    -- 顶部右侧：4格信号 + 5G + 实心绿色电池
    local rx = sx + sw - 16
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 19, cy - 5, 17, 10, 2.4)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, nvgRGBA(244, 248, 255, 230))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, rx - 1.5, cy - 2.1, 1.8, 4.2)
    nvgFillColor(nvg, nvgRGBA(244, 248, 255, 200))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx - 17, cy - 3.1, 12.5, 6.2, 1.2)
    nvgFillColor(nvg, nvgRGBA(88, 236, 148, 250))
    nvgFill(nvg)

    nvgFontSize(nvg, 9.2)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(0, 0, 0, 120))
    nvgText(nvg, rx - 22.5, cy + 1.2, "5G")
    nvgFillColor(nvg, nvgRGBA(246, 250, 255, 245))
    nvgText(nvg, rx - 23, cy + 0.5, "5G")

    local sigX = rx - 49
    for bi = 1, 4 do
        local bh = 2.5 + bi * 1.6
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sigX + (bi - 1) * 3.1, cy + 4.2 - bh, 2.1, bh, 0.6)
        nvgFillColor(nvg, nvgRGBA(246, 250, 255, 238))
        nvgFill(nvg)
    end

    -- 底部白色圆角手势横条 (Home Indicator)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + (w - 106) * 0.5, y + h - 13, 106, 4, 2)
    nvgFillColor(nvg, nvgRGBA(246, 250, 255, homeMode and 220 or 180))
    nvgFill(nvg)

    nvgRestore(nvg)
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
-- 2. 联系人动态消息 & 真实聊天记录初始化
-- ---------------------------------------------------------------------------
local function getContactPreviewAndDefaultOpener(s, nid)
    local p1 = s and s.p1 or {}
    local bestK, bestP = Market.GetBestCurrency(s)
    local bestName = Market.GetCurrencyName(bestK)
    local loan = p1.loan or {}

    if nid == "mom" then
        if (p1.totalSentMom or 0) > 0 then
            return "钱妈收到了，自己按时吃饭别熬太晚",
                "「钱妈收到啦，你自己在外头别舍不得买热饭吃，夜里凉盖好外套！」"
        end
        return "在外面吃好没？得空打个视频给妈看眼",
            "「孩子，这几天降温了，在外面住得习惯吗？别总光啃泡面，按时吃点热饭。」"
    elseif nid == "baoge" then
        if (loan.totalOwed or 0) > 0 then
            return string.format("当前欠款 ¥%d（日息%.0f%%）", math.floor(loan.totalOwed), (loan.dailyRate or 0.12) * 100),
                string.format("「老弟，你账上还欠哥 ¥%d 呢，第 %d 天到期，抓紧还上！」", math.floor(loan.totalOwed), loan.dueDay or (s.day + 3))
        end
        return "手头紧随时说话，分钟下款周转",
            "「老弟，混南城总有断粮的时候。借个几百几千顶两三天随时跟我开口，就是利息得按社会规矩走！」"
    elseif nid == "abiao" then
        return string.format("今日%s高收 ¥%.2f/万", bestName, bestP),
            string.format("「兄弟，今儿【%s】紧俏，收金 ¥%.2f/万！满 0.5 万点「去出金」找我秒结。」", bestName, bestP)
    elseif nid == "laowang" then
        if (s.chapter or 0) >= 4 or (s.pandian and s.pandian.unlocked) then
            return "极速网吧28台机器我想脱手了，来聊聊？",
                "「老弟，我这腰扛不住了。28台机子我想一口价盘出去，有兴趣直接跟我谈！」"
        end
        return "店里机子还顺手吧？包夜走卡划算",
            "「小伙子手脚挺勤快啊，好好干！将来攒够本金老哥有些生意经跟你说。」"
    elseif nid == "xiaoliu" then
        return "后半夜机子卡顿跟我说，给你切专线提速",
            "「哥们，有哪台机子帧率波动或者网口虚接直接QQ喊我，给你切一条专线！」"
    elseif nid == "bosslady" then
        return string.format("比心连麦 · 当前粉丝 %d", p1.companionFans or 0),
            "「小帅哥嗓子稳住！0粉冷启动先把心情和粉丝养上去，过120粉就有金主大哥留意你啦！」"
    elseif nid == "haoge" then
        return "今晚比心开播前喊哥，给你刷火箭顶榜",
            "「小老弟声音挺上头啊，攒到好粉丝团了提前QQ摇我，哥去你直播间豪刷一轮！」"
    elseif nid == "feijie" then
        return "天天留一单+30%高价代练急单给你",
            "「群里看你峡谷技术稳，以后每天找姐领一单+30%高价急单，别连跪丢押金就行。」"
    elseif nid == "kshen" then
        return "今天摸金隐藏保险箱刷新路线发你？",
            "「八宝粥行动记住只开单窗专注玩，每天开麦前点下面问我要个高爆点位！」"
    elseif nid == "laoli" then
        return "淘闲鱼外设前找我领85折熟人券",
            "「小老弟，手头宽裕想添鼠标耳机前记得点下面领我的85折内购券，省一点是一点！」"
    elseif nid == "laozhao" then
        return "藏宝阁《梦幻》五开号我给你打88折",
            "「一组五开成品号正经买要 ¥5,800，你找我老赵拿内部88折券直接能省 ¥696！」"
    elseif nid == "qiangge" then
        return "多开注意防封间隔，别硬怼老机子",
            "「小伙子多开手速不错，防封最看机器分屏隔离，千万别图省事硬顶风险！」"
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
            appendChat(s, "mom", "sys", "你已结束视频通话 · 报了平安")
            appendChat(s, "mom", "npc", "「妈看见你精神头足就安心啦！照顾好自己，早点休息！」")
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
        text = "企鹅 QQ · 联系人", fontSize = 14.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap",
    }
    local closeListBtn = UITheme.Button {
        text = "×", variant = "slate", accent = "cyan", width = 28, height = 28, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
    }

    refs.tabFriendsBtn = UITheme.Button {
        text = "好友 (4)", variant = "gold", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); listTab_ = "friends"; PhoneModal.Refresh() end,
    }
    refs.tabReqDot = UITheme.RedDot { right = 4, top = 2 }
    refs.tabReqBtn = UITheme.Button {
        text = "新朋友", variant = "slate", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); listTab_ = "requests"; PhoneModal.Refresh() end,
    }
    local reqBtnWrap = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 30, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = { refs.tabReqBtn, refs.tabReqDot },
    }
    local listTabBar = UI.Row {
        width = "100%", height = 30, gap = 6, flexShrink = 0,
        children = { refs.tabFriendsBtn, reqBtnWrap },
    }

    local friendNodes = {}
    local reqNodes = {}
    local lockedNodes = {}

    local function makeGroupHdr(txt, col)
        return UI.Label {
            text = txt, fontSize = 10.5, fontWeight = "bold", color = col or UITheme.C.cyan,
            width = "100%", paddingHorizontal = 4, paddingTop = 4, paddingBottom = 1, whiteSpace = "nowrap", overflow = "hidden",
        }
    end

    -- 分组 0（置顶）：活跃群聊 · 极速搬砖派单群
    refs.activeGroupHdr = makeGroupHdr("▼ 活跃群聊 (1)", UITheme.C.cyan)
    friendNodes[#friendNodes + 1] = refs.activeGroupHdr
    refs.groupEntryDot = UITheme.RedDot { right = -3, top = -3 }
    refs.groupEntryTag = UI.Label { text = "286人·蹲单", fontSize = 10, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.groupEntryPreview = UI.Label { text = "群内实时派单 · 肥单拼手速", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    local groupEntryRow = UI.Panel {
        width = "100%", height = 56, paddingHorizontal = 8, paddingVertical = 4, gap = 8,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UI.Panel {
                width = 44, height = 44, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible", flexShrink = 0,
                children = {
                    PhoneAvatar { src = "Textures/ui_hd/portraits/npc_feijie.png", width = 44, height = 44 },
                    refs.groupEntryDot,
                },
            },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, justifyContent = "center",
                children = {
                    UI.Row {
                        width = "100%", alignItems = "center", justifyContent = "space-between", gap = 4,
                        children = {
                            UI.Label { text = "极速搬砖·派单群", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" },
                            refs.groupEntryTag,
                        },
                    },
                    UI.Label { text = "肥单秒抢 · 急单拼手速 · 冷门无人抢", fontSize = 9.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" },
                    refs.groupEntryPreview,
                },
            },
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

    -- 分组 1：打手小弟（点击进入对话与直接派单/喂面）
    refs.crewGroupHdr = makeGroupHdr("▼ 打手小弟 (0/6)", UITheme.C.gold)
    friendNodes[#friendNodes + 1] = refs.crewGroupHdr
    for ci = 1, MAX_CREW_SLOTS do
        local avatar = PhoneAvatar { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 44, height = 44, flexShrink = 0 }
        local dot = UITheme.RedDot { right = -3, top = -3 }
        local avatarWrap = UI.Panel {
            width = 44, height = 44, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible", flexShrink = 0,
            children = { avatar, dot },
        }
        local nameLbl = UI.Label { text = "打手", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local statTag = UI.Label { text = "空闲·体100", fontSize = 10, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
        local roleLbl = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local previewLbl = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local row = UI.Panel {
            width = "100%", height = 56, paddingHorizontal = 8, paddingVertical = 4, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell_sel" },
                avatarWrap,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1, justifyContent = "center",
                    children = {
                        UI.Row { width = "100%", alignItems = "center", justifyContent = "space-between", gap = 4, children = { nameLbl, statTag } },
                        roleLbl,
                        previewLbl,
                    },
                },
            },
            onClick = function()
                local slot = refs.crewFriendRows[ci]
                if not slot or not slot._memberId then return end
                Audio.Play("wb_click")
                selectedCrewId_ = slot._memberId
                viewMode_ = "crew_chat"
                PhoneModal.Refresh()
            end,
        }
        refs.crewFriendRows[ci] = { row = row, avatar = avatar, dot = dot, nameLbl = nameLbl, statTag = statTag, roleLbl = roleLbl, previewLbl = previewLbl, _memberId = nil }
        friendNodes[#friendNodes + 1] = row
    end
    refs.crewGroupEmptyLbl = UI.Label {
        text = "暂未签约小弟（可在「网吧」提升好感签约，入队后可在此直接派单）",
        fontSize = 10, color = UITheme.C.textDim, width = "100%", paddingHorizontal = 6, paddingVertical = 4,
        whiteSpace = "normal", lineHeight = 1.3,
    }
    friendNodes[#friendNodes + 1] = refs.crewGroupEmptyLbl

    -- 分组 2：贴吧私人老板
    refs.pbGroupHdr = makeGroupHdr("▼ 贴吧私客 (0)", UITheme.C.neonPink)
    friendNodes[#friendNodes + 1] = refs.pbGroupHdr

    -- 私人老板动态卡槽（预分配，绝不重建）
    for pi = 1, MAX_PB_SLOTS do
        local avatar = PhoneAvatar { src = "Textures/ui_hd/portraits/boss_01.png", width = 44, height = 44, flexShrink = 0 }
        local dot = UITheme.RedDot { right = -3, top = -3 }
        local avatarWrap = UI.Panel {
            width = 44, height = 44, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible", flexShrink = 0,
            children = { avatar, dot },
        }
        local nameLbl = UI.Label { text = "私人老板", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local trustLbl = UI.Label { text = "私客·信12", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        local roleLbl = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.amber, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local previewLbl = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local row = UI.Panel {
            width = "100%", height = 56, paddingHorizontal = 8, paddingVertical = 4, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell_sel" },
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
                local slotData = refs.pbFriendRows[pi]
                if not slotData or not slotData._bossId then return end
                Audio.Play("wb_click")
                selectedNpcId_ = slotData._bossId
                pickingTopic_ = false
                loanPanelOpen_ = false
                local s = stateRef and stateRef()
                local b = s and PrivateBoss.GetBoss(s, selectedNpcId_)
                if b then b.unread = false end
                viewMode_ = "chat"
                PhoneModal.Refresh()
            end,
        }
        refs.pbFriendRows[pi] = { row = row, avatar = avatar, dot = dot, nameLbl = nameLbl, trustLbl = trustLbl, roleLbl = roleLbl, previewLbl = previewLbl, _bossId = nil }
        friendNodes[#friendNodes + 1] = row
    end

    for ri = 1, MAX_PB_REQ_SLOTS do
        local rAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/boss_01.png", width = 42, height = 42, flexShrink = 0 }
        local rName = UI.Label { text = "私人老板", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local rFrom = UI.Label { text = "来自贴吧招单帖", fontSize = 9.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local rMsg = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
        local accBtn = UITheme.Button {
            text = "通过", variant = "green", width = 52, height = 26, fontSize = 10.5, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local card = refs.pbReqCards[ri]
                if s and card and card._bossId and PrivateBoss.AcceptFriend(s, card._bossId) then
                    selectedNpcId_ = card._bossId
                    listTab_ = "friends"
                    loanPanelOpen_ = false
                    viewMode_ = "chat"
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        local ignBtn = UITheme.Button {
            text = "拒绝", variant = "slate", width = 52, height = 22, fontSize = 9.5, paddingHorizontal = 2, flexShrink = 0,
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
            width = "100%", paddingHorizontal = 8, paddingVertical = 7, gap = 7,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell_sel" },
                rAvatar,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = { rName, rFrom, rMsg },
                },
                UI.Column { width = 52, gap = 4, flexShrink = 0, children = { accBtn, ignBtn } },
            },
        }
        refs.pbReqCards[ri] = { card = reqCard, rAvatar = rAvatar, rName = rName, rFrom = rFrom, rMsg = rMsg, _bossId = nil }
        reqNodes[#reqNodes + 1] = reqCard
    end

    -- 亲密度达标解锁的网吧熟人/前台好友申请（苏晚晴 & 24位网吧常客）
    for pi = 1, MAX_PATRON_REQ_SLOTS do
        local rAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_suwanqing.png", width = 42, height = 42, flexShrink = 0 }
        local rName = UI.Label { text = "网吧熟人", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local rFrom = UI.Label { text = "极速网吧 · 亲密度达标", fontSize = 9.5, color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local rMsg = UI.Label { text = "请求加你为QQ好友", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
        local accBtn = UITheme.Button {
            text = "通过", variant = "green", width = 56, height = 28, fontSize = 11, paddingHorizontal = 4, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local slot = refs.patronReqCards[pi]
                if not s or not slot or not slot._patronId then return end
                if QQBus.AcceptPatronFriend(s, slot._patronId, Crew, Npcs) then
                    selectedPatronId_ = slot._patronId
                    listTab_ = "friends"
                    viewMode_ = "patron_chat"
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        local reqCard = UI.Panel {
            width = "100%", paddingHorizontal = 8, paddingVertical = 7, gap = 7,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell_sel" },
                rAvatar,
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { rName, rFrom, rMsg } },
                accBtn,
            },
        }
        refs.patronReqCards[pi] = { card = reqCard, rAvatar = rAvatar, rName = rName, rFrom = rFrom, rMsg = rMsg, _patronId = nil }
        reqNodes[#reqNodes + 1] = reqCard
    end

    -- 分组 3：网吧熟人（亲密度>=25 解锁加好友：苏晚晴 + 24位常客/访客）
    refs.patronGroupHdr = makeGroupHdr("▼ 网吧熟人 (0)", UITheme.C.green)
    friendNodes[#friendNodes + 1] = refs.patronGroupHdr
    for pi = 1, MAX_PATRON_SLOTS do
        local avatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_suwanqing.png", width = 44, height = 44, flexShrink = 0 }
        local dot = UITheme.RedDot { right = -3, top = -3 }
        local avatarWrap = UI.Panel {
            width = 44, height = 44, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible", flexShrink = 0,
            children = { avatar, dot },
        }
        local nameLbl = UI.Label { text = "熟人", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.text, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local trustLbl = UI.Label { text = "好感25", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        local roleLbl = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.amber, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local previewLbl = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local row = UI.Panel {
            width = "100%", height = 56, paddingHorizontal = 8, paddingVertical = 4, gap = 8,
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
                local slot = refs.patronFriendRows[pi]
                if not slot or not slot._patronId then return end
                Audio.Play("wb_click")
                selectedPatronId_ = slot._patronId
                local s = stateRef and stateRef()
                if s then QQBus.MarkPatronRead(s, selectedPatronId_) end
                viewMode_ = "patron_chat"
                PhoneModal.Refresh()
            end,
        }
        refs.patronFriendRows[pi] = { row = row, avatar = avatar, dot = dot, nameLbl = nameLbl, trustLbl = trustLbl, roleLbl = roleLbl, previewLbl = previewLbl, _patronId = nil }
        friendNodes[#friendNodes + 1] = row
    end

    refs.npcGroupHdr = makeGroupHdr("▼ 常用联系人 (0)", UITheme.C.cyan)
    friendNodes[#friendNodes + 1] = refs.npcGroupHdr
    for _, nid in ipairs(Npcs.ORDER or {}) do
        local cfg = Npcs.Get(nid)
        -- 好友行
        local avatar = PhoneAvatar { src = "Textures/ui_hd/" .. cfg.portrait, width = 44, height = 44, flexShrink = 0 }
        local dot = UITheme.RedDot { right = -3, top = -3 }
        local avatarWrap = UI.Panel {
            width = 44, height = 44, borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible", flexShrink = 0,
            children = { avatar, dot },
        }
        local nameLbl = UI.Label { text = cfg.name, fontSize = 12.5, fontWeight = "bold", color = UITheme.C.text, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local trustLbl = UI.Label { text = "好感15", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        local roleLbl = UI.Label { text = cfg.role, fontSize = 9.5, color = UITheme.C.amber, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local previewLbl = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }

        local row = UI.Panel {
            width = "100%", height = 56, paddingHorizontal = 8, paddingVertical = 4, gap = 8,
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
                loanPanelOpen_ = (nid == "baoge")
                local s = stateRef and stateRef()
                if s and s.npcs and s.npcs[nid] then s.npcs[nid].unread = false end
                viewMode_ = "chat"
                PhoneModal.Refresh()
            end,
        }
        refs.contactRows[nid] = { row = row, avatar = avatar, dot = dot, trustLbl = trustLbl, previewLbl = previewLbl }
        friendNodes[#friendNodes + 1] = row

        -- 好友申请行（仅待通过的显示）
        local rAvatar = PhoneAvatar { src = "Textures/ui_hd/" .. cfg.portrait, width = 42, height = 42, flexShrink = 0 }
        local rName = UI.Label { text = cfg.name, fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local rFrom = UI.Label { text = cfg.requestFrom or "网吧附近的人", fontSize = 9.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local rMsg = UI.Label { text = cfg.requestMsg or "请求加你为QQ好友", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
        local acceptBtn = UITheme.Button {
            text = "通过", variant = "green", width = 58, height = 28, fontSize = 11, paddingHorizontal = 4, flexShrink = 0,
            onClick = function()
                if ge().AcceptFriend(nid) then
                    selectedNpcId_ = nid
                    listTab_ = "friends"
                    loanPanelOpen_ = (nid == "baoge")
                    viewMode_ = "chat"
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            end,
        }
        local reqCard = UI.Panel {
            width = "100%", paddingHorizontal = 8, paddingVertical = 7, gap = 7,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell_sel" },
                rAvatar,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = { rName, rFrom, rMsg },
                },
                acceptBtn,
            },
        }
        refs.reqCards[nid] = reqCard
        reqNodes[#reqNodes + 1] = reqCard

        -- 待解锁人脉线索行
        local lCard = UI.Panel {
            width = "100%", paddingHorizontal = 8, paddingVertical = 6, gap = 2,
            flexDirection = "column", flexShrink = 0,
            borderRadius = 6, backgroundColor = { 16, 22, 38, 195 },
            borderWidth = 1, borderColor = { 56, 74, 112, 135 },
            children = {
                UI.Row {
                    width = "100%", justifyContent = "space-between", alignItems = "center", gap = 4,
                    children = {
                        UI.Label { text = "[未解锁] " .. cfg.name, fontSize = 11, fontWeight = "bold", color = UITheme.C.textDim, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" },
                        UI.Label { text = cfg.role, fontSize = 9.5, color = UITheme.C.amber, whiteSpace = "nowrap" },
                    },
                },
                UI.Label { text = "解锁条件：" .. (cfg.unlockHint or "随着天数与资产自动相遇"), fontSize = 10, color = UITheme.C.cyan, width = "100%", whiteSpace = "normal", lineHeight = 1.25 },
            },
        }
        refs.lockedCards[nid] = lCard
        lockedNodes[#lockedNodes + 1] = lCard
    end

    refs.friendsScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 5, children = friendNodes } },
    }

    refs.reqEmptyLbl = UI.Label {
        text = "暂无待通过的新好友申请；多玩对应游戏或提升天数后会自动推送给你！",
        fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.35, paddingVertical = 4,
    }
    refs.lockedHeaderLbl = UI.Label {
        text = "── 待解锁行业人脉线索 ──",
        fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", paddingTop = 4,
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
                children = { UI.Column { width = "100%", gap = 5, children = reqScrollKids } },
            },
            UITheme.Button {
                text = "逛网吧QQ群扩列（每日1次）", variant = "cyan", width = "100%", height = 34, fontSize = 11.5, flexShrink = 0,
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
    -- 2. 真实时间线多气泡对话子界面 + 豹哥高利贷面板 (viewMode_ = "chat")
    -- -----------------------------------------------------------------------
    refs.chatTitle = UI.Label { text = "老家妈妈", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.chatTrust = UI.Label { text = "好感50", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.chatAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_mom.png", width = 44, height = 44, flexShrink = 0 }
    refs.chatRole = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }

    local chatSlotRows = {}
    for si = 1, MAX_CHAT_SLOTS do
        local lbl = UI.Label { text = "", fontSize = 11, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
        local bubble = UI.Panel {
            width = "92%", maxWidth = "92%", paddingHorizontal = 8, paddingVertical = 6, borderWidth = 0,
            borderRadius = 8, backgroundColor = { 24, 34, 56, 235 },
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
        borderRadius = 8, backgroundColor = { 8, 12, 22, 225 },
        children = { UI.Column { width = "100%", padding = 6, gap = 6, children = chatSlotRows } },
    }

    -- 豹哥高利贷欠款提示条 / 飞姐派单横幅
    refs.loanBannerIcon = UITheme.VectorIcon { kind = "warn", width = 13, height = 13, flexShrink = 0 }
    refs.loanBannerLbl = UI.Label {
        text = "无欠款 · 砍头息10% 日息12%", fontSize = 10, fontWeight = "bold", color = UITheme.C.amber,
        flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.loanBanner = UI.Panel {
        width = "100%", height = 24, paddingHorizontal = 6, gap = 5, flexDirection = "row", justifyContent = "center", alignItems = "center", flexShrink = 0,
        borderRadius = 5, borderWidth = 1, borderColor = { 235, 86, 98, 165 }, backgroundColor = { 46, 14, 22, 210 },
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
        text = "还 ¥300", variant = "cyan", flexGrow = 1, flexBasis = 0, minWidth = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            if ge().RepayLoan(300) then
                if callbacksRef.onAction then callbacksRef.onAction() end
                PhoneModal.Refresh()
            end
        end,
    }
    refs.loanRepayAllBtn = UITheme.Button {
        text = "全额结清欠款", variant = "green", flexGrow = 1.2, flexBasis = 0, minWidth = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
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
        borderRadius = 6, backgroundColor = { 24, 14, 24, 232 }, borderWidth = 1, borderColor = { 235, 90, 105, 165 },
        children = {
            UI.Row { width = "100%", gap = 4, children = borrowRowBtns },
            UI.Row { width = "100%", gap = 5, children = { refs.loanRepayPartBtn, refs.loanRepayAllBtn } },
        },
    }

    for ti = 1, 2 do
        local idx = ti
        refs.topicBtns[idx] = UITheme.Button {
            text = "话题" .. idx, variant = (idx == 1) and "cyan" or "gold", width = "100%", height = 30, fontSize = 10.5, paddingHorizontal = 6,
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
        text = "发消息聊聊", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 4,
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
                    s.cash = s.cash - 200
                    s.p1.totalSentMom = (s.p1.totalSentMom or 0) + 200
                    local trGain = math.max(1, math.floor(15 * Skills.TrustGainMul(s) + 0.5))
                    st.trust = State.Clamp((st.trust or 50) + trGain)
                    s.p1.st.mo = State.Clamp(s.p1.st.mo + 18)
                    appendChat(s, "mom", "me", "「妈，给你转了 ¥200 生活费，买点排骨水果！」")
                    appendChat(s, "mom", "npc", "「收到啦儿子！你在外面别舍不得吃穿，自己兜里多留着钱！」")
                    Audio.Play("wb_cash")
                    State.Float("孝心 +¥200", "amber")
                    State.Toast("给妈转了 ¥200，心情+18，家里安心了！")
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
                    PhoneModal.Close()
                    if callbacksRef.onOpenPanDian then callbacksRef.onOpenPanDian() end
                    return
                elseif rec.actDay == s.day then
                    State.Toast("今天已经向王哥打听过店情啦")
                    return
                else
                    rec.actDay = s.day
                    local trGain = math.max(1, math.floor(4 * Skills.TrustGainMul(s) + 0.5))
                    st.trust = State.Clamp((st.trust or 15) + trGain)
                    Needs.ApplyFx(s, { mo = 4 })
                    appendChat(s, "laowang", "me", "「王哥，咱极速网吧平时上座率咋稳住的？」")
                    appendChat(s, "laowang", "npc", "「多留心回头客和夜场水吧补给，等你摸透了咱店门道就水到渠成（好感+" .. trGain .. "）。」")
                    Audio.Play("wb_click")
                    State.Toast("向王哥请教了网吧经营之道（好感+" .. trGain .. "）")
                end
            elseif selectedNpcId_ == "xiaoliu" then
                if rec.actDay == s.day then
                    State.Toast("今天小刘已经帮你调好线路优化了")
                    return
                end
                rec.actDay = s.day
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.liuBoostSlices = 4
                local trGain = math.max(1, math.floor(3 * Skills.TrustGainMul(s) + 0.5))
                st.trust = State.Clamp((st.trust or 20) + trGain)
                appendChat(s, "xiaoliu", "me", "「刘哥，帮我把机位主网线往千兆专线并一下呗！」")
                appendChat(s, "xiaoliu", "npc", "「搞定！接下来 2 小时给你挂稳专线，全游戏搬砖效率 +8%！」")
                Audio.Play("wb_upgrade")
                State.Float("专线提速 +8%", "cyan")
                State.Toast("小刘帮你分配了专享网线：未来 2 小时全游戏搬砖效率 +8%！")
            elseif selectedNpcId_ == "bosslady" then
                if rec.actDay == s.day then
                    State.Toast("今天老板娘已经把你排进推流名单啦")
                    return
                end
                rec.actDay = s.day
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.bossladySlices = 4
                local trGain = math.max(1, math.floor(3 * Skills.TrustGainMul(s) + 0.5))
                st.trust = State.Clamp((st.trust or 10) + trGain)
                appendChat(s, "bosslady", "me", "「姐，今天麻烦帮我《比心连麦》推点新观众进房呗！」")
                appendChat(s, "bosslady", "npc", "「没问题！已把你置顶推荐位 2 小时，直播涨粉速度直接 +40%！」")
                Audio.Play("wb_bigdrop")
                State.Float("连麦引流 +40%", "amber")
                State.Toast("老板娘开启推流扶持：未来 2 小时《比心连麦》涨粉速度 +40%！")
            elseif selectedNpcId_ == "haoge" then
                if rec.actDay == s.day then
                    State.Toast("豪哥今天已经在直播间榜单挂着了")
                    return
                end
                rec.actDay = s.day
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.haogeSlices = 4
                s.p1.phoneBuffs.haogeRocketGiven = false
                st.trust = State.Clamp((st.trust or 10) + 4)
                appendChat(s, "haoge", "me", "「豪哥在忙不？一会儿我《比心》开麦啦，过来踩踩房！」")
                appendChat(s, "haoge", "npc", "「妥了！哥只算你开播那 2 小时，吸 60% 流量外加保底给你刷发大火箭！」")
                Audio.Play("wb_bigdrop")
                State.Float("豪哥蹲房! 涨粉+60%", "amber")
                State.Toast("豪哥就位：仅连麦耗时长，必刷火箭！")
            elseif selectedNpcId_ == "feijie" then
                local bd = s.p1.boostDispatch and s.p1.boostDispatch.active
                if bd then
                    if callbacksRef.onAcceptBoostOrder then
                        callbacksRef.onAcceptBoostOrder(true)
                        return
                    end
                elseif rec.actDay == s.day then
                    State.Toast("今天已经从飞姐那接过加价券啦")
                    return
                elseif s.p1.phoneBuffs and s.p1.phoneBuffs.feijieBoostOrder then
                    State.Toast("手上已有飞姐加价+30%特权，下笔急单自动加成！")
                    return
                else
                    rec.actDay = s.day
                    s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                    s.p1.phoneBuffs.feijieBoostOrder = true
                    st.trust = State.Clamp((st.trust or 10) + 3)
                    appendChat(s, "feijie", "me", "「飞姐，下趟急单记得给我加点价呗！」")
                    appendChat(s, "feijie", "npc", "「行！已给你挂好下一笔《农药峡谷》+30%加价，盯紧QQ别错过限时派单！」")
                    Audio.Play("wb_upgrade")
                    State.Float("下笔急单 +30%", "cyan")
                    State.Toast("飞姐已备注：下一笔《农药峡谷》派单奖金额外 +30%！")
                end
            elseif selectedNpcId_ == "kshen" then
                if rec.actDay == s.day then
                    State.Toast("今天已经拿过 K神 的摸金航线啦")
                    return
                end
                rec.actDay = s.day
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.kshenSlices = 4
                st.trust = State.Clamp((st.trust or 10) + 4)
                appendChat(s, "kshen", "me", "「K神，今儿《八宝粥》哪个保险箱点位肥啊？」")
                appendChat(s, "kshen", "npc", "「地下二层配电房转管道撤离最稳！2小时内撤离率+6%、大红爆率+3.5%，去单开干吧。」")
                Audio.Play("wb_bigdrop")
                State.Float("八宝粥点位+爆率UP", "amber")
                State.Toast("拿到 K神 摸金路线：未来 2 小时《八宝粥行动》撤离率+6%，大红率+3.5%！")
            elseif selectedNpcId_ == "laoli" then
                if (st.trust or 0) < 25 then
                    State.Toast("需先和老李好感≥25（多聊近况），他才会分享闲鱼熟人85折券")
                    return
                elseif s.p1.phoneBuffs and s.p1.phoneBuffs.gearDiscount then
                    State.Toast("身上已经有一张闲鱼85折券，先去「出门-闲鱼外设」用掉吧")
                    return
                elseif rec.actDay == s.day then
                    State.Toast("今天已经找李哥领过渠道券了")
                    return
                end
                rec.actDay = s.day
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.gearDiscount = true
                appendChat(s, "laoli", "me", "「李哥，最近想添套外设，推个靠谱渠道呗！」")
                appendChat(s, "laoli", "npc", "「券发你了！去「出门-闲鱼外设」报我名字直接打 85 折。」")
                Audio.Play("wb_click")
                State.Toast("老李送了熟人闲鱼号：下次淘「闲鱼外设」享 85 折优惠！")
            elseif selectedNpcId_ == "laozhao" then
                if s.p1.phoneBuffs and s.p1.phoneBuffs.laozhaoDiscount then
                    State.Toast("身上已有老赵的《梦幻东游》88折券，买五开号自动生效！")
                    return
                elseif rec.actDay == s.day then
                    State.Toast("今天已经找赵哥询过五开折扣啦")
                    return
                end
                rec.actDay = s.day
                s.p1.phoneBuffs = s.p1.phoneBuffs or {}
                s.p1.phoneBuffs.laozhaoDiscount = true
                st.trust = State.Clamp((st.trust or 10) + 4)
                appendChat(s, "laozhao", "me", "「赵哥，攒够钱我想整一组《梦幻》五开号，给个内部价呗！」")
                appendChat(s, "laozhao", "npc", "「好说！给你开了 88 折批价券，下次买五开号从 ¥5,800 直降到 ¥5,104！」")
                Audio.Play("wb_upgrade")
                State.Float("梦幻五开88折券!", "amber")
                State.Toast("获得老赵 88 折内购券：买《梦幻东游》五开号直省 ¥696！")
            elseif selectedNpcId_ == "qiangge" then
                if rec.actDay == s.day then
                    State.Toast("今天强哥已经指点过一次多开防封经验了")
                    return
                end
                rec.actDay = s.day
                st.trust = State.Clamp((st.trust or 5) + 3)
                Needs.ApplyFx(s, { mo = 3 })
                appendChat(s, "qiangge", "me", "「强哥，多开几个号怎么控时间不容易封号？」")
                appendChat(s, "qiangge", "npc", "「错峰上下号+分屏隔离，记住别顶着全服封号潮强行三开（好感+3）。」")
                Audio.Play("wb_click")
                State.Toast("记下强哥的多开防封间隔经验（好感+3）")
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
                    PrivateBoss.AnswerTake(s, boss.id, idx == 1)
                elseif stage == "ask_price" then
                    local tKey = (idx == 1 and "low") or ((idx == 2) and "mid") or "high"
                    PrivateBoss.SubmitQuote(s, boss.id, tKey, rng)
                elseif stage == "haggle" then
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

    refs.chatView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column", gap = 5,
        children = {
            UI.Row {
                id = "phone_chat_header", width = "100%", height = 28, paddingHorizontal = 2, alignItems = "center", gap = 4, flexShrink = 0,
                children = {
                    UITheme.Button {
                        text = "◀ 返回", variant = "slate", accent = "cyan", width = 56, height = 26, fontSize = 10.5, paddingHorizontal = 4,
                        onClick = function() Audio.Play("wb_click"); pickingTopic_ = false; loanPanelOpen_ = false; viewMode_ = "list"; PhoneModal.Refresh() end,
                    },
                    refs.chatTitle,
                    refs.chatTrust,
                    UITheme.Button {
                        text = "桌面", variant = "slate", accent = "cyan", width = 38, height = 26, fontSize = 10, paddingHorizontal = 2,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.OpenHome() end,
                    },
                    UITheme.Button {
                        text = "×", variant = "slate", accent = "cyan", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
                    },
                },
            },
            UI.Panel {
                width = "100%", height = 58, padding = 5, gap = 8, flexDirection = "row", alignItems = "center", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell" },
                    refs.chatAvatar,
                    UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, height = "100%", scrollY = true, children = { refs.chatRole } },
                },
            },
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
        text = "妈妈看你气色不错彻底安心啦（点下方红色挂断结束通话）",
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
        text = "打手小弟", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.crewChatStatus = UI.Label {
        text = "空闲待命", fontSize = 10, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap",
    }
    refs.crewChatAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/buddy_ajie.png", width = 44, height = 44, flexShrink = 0 }
    refs.crewChatSub = UI.Label {
        text = "专精 · 契约", fontSize = 10, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.crewChatStats = UI.Label {
        text = "专精80 · 技术80 · 素质80 · 体力100", fontSize = 10, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }

    local crewChatSlotsNodes = {}
    for ci = 1, MAX_CREW_CHAT_SLOTS do
        local lbl = UI.Label { text = "", fontSize = 11, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
        local bubble = UI.Panel {
            maxWidth = "92%", paddingHorizontal = 9, paddingVertical = 6,
            borderRadius = 8, backgroundColor = { 24, 34, 56, 238 },
            borderWidth = 1, borderColor = { 56, 78, 120, 175 },
            children = { lbl },
        }
        local row = UI.Row { width = "100%", justifyContent = "flex-start", children = { bubble } }
        row:SetVisible(false)
        refs.crewChatSlots[ci] = { row = row, bubble = bubble, lbl = lbl }
        crewChatSlotsNodes[ci] = row
    end

    local crewChatScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 56, scrollY = true,
        paddingHorizontal = 2, paddingVertical = 2,
        children = { UI.Column { width = "100%", gap = 5, children = crewChatSlotsNodes } },
    }

    refs.crewDispatchHdr = UI.Label {
        text = "直接派单（待派订单）", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.crewWorkingLbl = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "normal", lineHeight = 1.3,
    }
    refs.crewNoOrderLbl = UI.Label {
        text = "当前暂无空闲待派订单，可先在 QQ 抢单后再派给小弟",
        fontSize = 10, color = UITheme.C.textDim, width = "100%", whiteSpace = "normal", lineHeight = 1.3,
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
        text = "待结账单据", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    local payoutBtns = {}
    for bi = 1, 3 do
        local b = UITheme.Button {
            text = "结账", variant = (bi == 1) and "gold" or ((bi == 2) and "green" or "slate"),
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
            UITheme.NineSlice { preset = "cell" },
            refs.crewPayoutTitle,
            UI.Row { width = "100%", height = 28, gap = 4, children = payoutBtns },
        },
    }

    local crewDispatchNodes = { refs.crewDispatchHdr, refs.crewPayoutCard, refs.crewWorkingLbl, refs.crewNoOrderLbl }
    for di = 1, MAX_CREW_DISPATCH_SLOTS do
        local oTitle = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local oSub = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.amber, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local oBtn = UITheme.Button {
            text = "直接派单", variant = "gold", width = 66, height = 26, fontSize = 10, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local slot = refs.crewDispatchRows[di]
                if not s or not selectedCrewId_ or not slot or not slot._orderUid then return end
                local ok = Crew.AssignAcceptedOrder(s, selectedCrewId_, slot._orderUid)
                if ok then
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
                UITheme.NineSlice { preset = "cell" },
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
            UITheme.NineSlice { preset = "cell_sel" },
            table.unpack(crewDispatchNodes),
        },
    }

    refs.btnCrewCare = UITheme.Button {
        text = "送热泡面 ¥8", variant = "green", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedCrewId_ then return end
            if Crew.CareMember(s, selectedCrewId_) then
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
        text = "订单中心 ›", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5,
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
                        text = "◀ 返回", variant = "slate", accent = "cyan", width = 56, height = 26, fontSize = 10.5, paddingHorizontal = 4,
                        onClick = function() Audio.Play("wb_click"); viewMode_ = "list"; PhoneModal.Refresh() end,
                    },
                    refs.crewChatTitle,
                    refs.crewChatStatus,
                    UITheme.Button {
                        text = "桌面", variant = "slate", accent = "cyan", width = 38, height = 26, fontSize = 10, paddingHorizontal = 2,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.OpenHome() end,
                    },
                    UITheme.Button {
                        text = "×", variant = "slate", accent = "cyan", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
                    },
                },
            },
            UI.Panel {
                width = "100%", paddingHorizontal = 8, paddingVertical = 6, gap = 8, flexShrink = 0,
                flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell" },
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
    -- 网吧熟人 / 前台苏晚晴 QQ 对话视图 (patronChatView)
    -- -----------------------------------------------------------------------
    refs.patronChatTitle = UI.Label {
        text = "苏晚晴", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.patronChatTrust = UI.Label {
        text = "好感25", fontSize = 10, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap",
    }
    refs.patronChatAvatar = PhoneAvatar { src = "Textures/ui_hd/portraits/npc_suwanqing.png", width = 44, height = 44, flexShrink = 0 }
    refs.patronChatSub = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.patronChatStats = UI.Label {
        text = "", fontSize = 10, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }

    local patronSlotNodes = {}
    for ci = 1, MAX_PATRON_CHAT_SLOTS do
        local lbl = UI.Label { text = "", fontSize = 11, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
        local bubble = UI.Panel {
            maxWidth = "92%", paddingHorizontal = 9, paddingVertical = 6,
            borderRadius = 8, backgroundColor = { 24, 34, 56, 238 },
            borderWidth = 1, borderColor = { 56, 78, 120, 175 },
            children = { lbl },
        }
        local row = UI.Row { width = "100%", justifyContent = "flex-start", children = { bubble } }
        row:SetVisible(false)
        refs.patronChatSlots[ci] = { row = row, bubble = bubble, lbl = lbl }
        patronSlotNodes[ci] = row
    end

    refs.btnPatronChat = UITheme.Button {
        text = "QQ聊几句", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedPatronId_ then return end
            local pf = QQBus.GetPatronState(s, selectedPatronId_)
            local curDay = s.day or 1
            if pf and pf.chattedDay == curDay then
                State.Toast("今天已经在 QQ 上聊过近况了")
                return
            end
            if pf then pf.chattedDay = curDay end
            if selectedPatronId_ == "suwanqing" then
                s.p1.suwanqing = s.p1.suwanqing or { trust = 18 }
                s.p1.suwanqing.trust = State.Clamp((s.p1.suwanqing.trust or 18) + 5, 0, 100)
                QQBus.AppendLog(s, "patron_suwanqing", "me", "「晚晴姐，最近吧台忙不忙？等会儿通宵再来找你续杯！」")
                QQBus.AppendLog(s, "patron_suwanqing", "npc", "「忙完这波就清闲了，机位卡顿或者想喝热的直接跟我说（好感+5）~」")
                Audio.Play("wb_click")
                State.Toast("在QQ陪苏晚晴聊了几句（好感+5）")
            else
                local p = Crew.GetRosterPerson and Crew.GetRosterPerson(selectedPatronId_)
                if p then
                    Crew.AddCandidateTrust(s, p, 4)
                    QQBus.AppendLog(s, "patron_" .. p.id, "me", string.format("「%s最近《%s》出货咋样？改天凑齐好感来我队里干大单！」", p.name, p.specialtyName or "游戏"))
                    QQBus.AppendLog(s, "patron_" .. p.id, "npc", string.format("「妥妥的老铁！有你带飞肯定稳，今天好感直接拉近一截（好感+4）！」"))
                    Audio.Play("wb_click")
                    State.Toast(string.format("QQ闲聊拉近关系：%s 好感+4", p.name))
                end
            end
            State.Bump(s)
            if callbacksRef.onAction then callbacksRef.onAction() end
            PhoneModal.Refresh()
        end,
    }
    refs.btnPatronTreat = UITheme.Button {
        text = "请喝红牛 ¥10", variant = "gold", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not selectedPatronId_ then return end
            if selectedPatronId_ == "suwanqing" then
                if ge().InteractSuWanqing("gift") then
                    QQBus.AppendLog(s, "patron_suwanqing", "me", "「外卖点了杯热杨枝甘露送前台了，晚晴姐喝点甜的歇会儿！」")
                    QQBus.AppendLog(s, "patron_suwanqing", "npc", "「哎呀破费了！嘴上说你乱花钱，心里暖着呢（好感+12）~」")
                    if callbacksRef.onAction then callbacksRef.onAction() end
                    PhoneModal.Refresh()
                end
            else
                local p = Crew.GetRosterPerson and Crew.GetRosterPerson(selectedPatronId_)
                local pf = QQBus.GetPatronState(s, selectedPatronId_)
                if not p or not pf then return end
                if (pf.treatedDay or 0) == (s.day or 1) then
                    State.Toast("今天已经请过" .. p.name .. "喝红牛啦")
                    return
                end
                if (s.cash or 0) < 10 then
                    State.Toast("下单请喝冰红牛需要 ¥10")
                    return
                end
                s.cash = s.cash - 10
                State.RecordExpense(s, 10, "social")
                pf.treatedDay = s.day or 1
                Crew.AddCandidateTrust(s, p, 6)
                QQBus.AppendLog(s, "patron_" .. p.id, "me", string.format("「给%s的机位点了一罐冰红牛，提提神稳稳打！」", p.seatLabel or "大厅"))
                QQBus.AppendLog(s, "patron_" .. p.id, "npc", "「冰红牛收到！老板太够意思了，好感+6，签约门槛快够了吧！」")
                Audio.Play("wb_eat")
                State.Toast(string.format("给%s买红牛(-¥10)：好感+6！", p.name))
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
                        text = "◀ 返回", variant = "slate", accent = "cyan", width = 56, height = 26, fontSize = 10.5, paddingHorizontal = 4,
                        onClick = function() Audio.Play("wb_click"); viewMode_ = "list"; PhoneModal.Refresh() end,
                    },
                    refs.patronChatTitle,
                    refs.patronChatTrust,
                    UITheme.Button {
                        text = "桌面", variant = "slate", accent = "cyan", width = 38, height = 26, fontSize = 10, paddingHorizontal = 2,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.OpenHome() end,
                    },
                    UITheme.Button {
                        text = "×", variant = "slate", accent = "cyan", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
                        onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
                    },
                },
            },
            UI.Panel {
                width = "100%", paddingHorizontal = 8, paddingVertical = 6, gap = 8, flexShrink = 0,
                flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell" },
                    refs.patronChatAvatar,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { refs.patronChatSub, refs.patronChatStats } },
                },
            },
            UI.ScrollView {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 56, scrollY = true,
                paddingHorizontal = 2, paddingVertical = 2,
                children = { UI.Column { width = "100%", gap = 5, children = patronSlotNodes } },
            },
            UI.Row {
                width = "100%", height = 34, gap = 6, flexShrink = 0,
                children = { refs.btnPatronChat, refs.btnPatronTreat },
            },
        },
    }

    -- -----------------------------------------------------------------------
    -- 智能手机主屏 & 集成 App（行情出金 / 收支账本 / 闲鱼 / 贴吧 / 企鹅QQ）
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
        text = "◀ 桌面", variant = "slate", accent = "cyan", width = 58, height = 26, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function() Audio.Play("wb_click"); PhoneModal.OpenHome() end,
    }
    refs.appTitleLbl = UI.Label {
        text = "企鹅 QQ · 联系人", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.appTopBar = UI.Row {
        width = "100%", height = 28, alignItems = "center", gap = 5, paddingHorizontal = 2, flexShrink = 0,
        children = {
            refs.appBackBtn,
            refs.appTitleLbl,
            UITheme.Button {
                text = "×", variant = "slate", accent = "cyan", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0,
                onClick = function() Audio.Play("wb_click"); PhoneModal.Close() end,
            },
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

    refs.qqRootView = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, flexDirection = "column",
        children = {
            refs.listView,
            refs.chatView,
            refs.crewChatView,
            refs.patronChatView,
            groupChatApi_.view,
            refs.videoView,
        },
    }

    local phoneBody = UI.Panel {
        width = "94%", maxWidth = 368, height = 582, flexShrink = 0,
        paddingLeft = 12, paddingRight = 12, paddingTop = 32, paddingBottom = 16,
        flexDirection = "column", gap = 4, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            PhoneChassisBg { getState = stateRef, isHome = function() return activeApp_ == "home" end },
            refs.appTopBar,
            homeAppApi_.view,
            refs.qqRootView,
            marketAppApi_.view,
            ledgerAppApi_.view,
            browserAppApi_.view,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        paddingBottom = 64,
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
    setVis(refs.chatView, false)
    setVis(refs.crewChatView, false)
    setVis(refs.patronChatView, false)
    if groupChatApi_ and groupChatApi_.view then setVis(groupChatApi_.view, false) end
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
            { from = "npc", text = string.format("「老板好！我是%s，专攻%s（专精%d/技术%d），有单随时QQ甩我。」", m.name, m.specialtyName or "代练", st.specScore, st.tech) },
            { from = "sys", text = "提示：直接派单立享小弟战力加成；体力低时记得点下方「送热泡面」恢复。" },
        }
        logs = s.p1.phoneLogs[ck]
    end
    return logs
end

local function getWaitingOrders(s)
    local cr = Crew.Ensure(s)
    local out = {}
    for _, ord in ipairs(cr.acceptedOrders or {}) do
        if ord.status ~= "running" then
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
        if marketAppApi_ and marketAppApi_.setCurrency then marketAppApi_.setCurrency(arg1) end
    elseif appId == "ledger" then
        activeApp_ = "ledger"
        if ledgerAppApi_ and ledgerAppApi_.setMode then ledgerAppApi_.setMode(arg1 ~= false) end
    elseif appId == "xianyu" then
        activeApp_ = "xianyu"
        if browserAppApi_ and browserAppApi_.openMode then browserAppApi_.openMode("xianyu", arg1) end
    elseif appId == "tieba" then
        activeApp_ = "tieba"
        if browserAppApi_ and browserAppApi_.openMode then browserAppApi_.openMode("tieba", arg1) end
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

function PhoneModal.IsNonBlockingMode()
    return isOpen_ and not (activeApp_ == "qq" and viewMode_ == "videocall")
end

function PhoneModal.Open(npcId, listTab)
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
    local isPatronId = npcId and (npcId == "suwanqing" or (Crew.GetRosterPerson and Crew.GetRosterPerson(npcId) ~= nil)) or false
    if crewMember then
        selectedCrewId_ = crewMember.id
        QQBus.MarkCrewRead(s, crewMember.id)
        viewMode_ = "crew_chat"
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
    activeApp_ = "qq"
    viewMode_ = "group"
    pickingTopic_ = false
    loanPanelOpen_ = false
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    PhoneModal.Refresh()
end

function PhoneModal.IsViewingGroup()
    return isOpen_ and activeApp_ == "qq" and viewMode_ == "group"
end

function PhoneModal.Close()
    vcActive_ = false
    pickingTopic_ = false
    loanPanelOpen_ = false
    isOpen_ = false
    if browserAppApi_ and browserAppApi_.close then browserAppApi_.close() end
    if overlay_ then overlay_:SetVisible(false) end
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
    if QQBus and QQBus.HasAnyUnread and QQBus.HasAnyUnread(s) then return true end
    if PrivateBoss and PrivateBoss.HasAlert and PrivateBoss.HasAlert(s) then return true end
    local bd = s.p1 and s.p1.boostDispatch
    if bd and (#(bd.offers or {}) > 0 or bd.active) then return true end
    for _, st in pairs(s.npcs or {}) do
        if st.unread or st.requestPending then return true end
    end
    return false
end

function PhoneModal.HasAnyAppAlert(s)
    if not s then return false end
    if PhoneModal.HasAlert(s) then return true end
    if Browser and Browser.HasUnread and Browser.HasUnread(s) then return true end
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
        refs.crewChatStatus:SetFontColor(UITheme.C.red)
    elseif pendPo then
        refs.crewChatStatus:SetText(pendPo.win and "待结薪" or "待复盘")
        refs.crewChatStatus:SetFontColor(UITheme.C.gold)
    elseif m.activeOrder then
        refs.crewChatStatus:SetText("打单中")
        refs.crewChatStatus:SetFontColor(UITheme.C.gold)
    else
        refs.crewChatStatus:SetText("空闲待命")
        refs.crewChatStatus:SetFontColor(UITheme.C.green)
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
                slot.bubble:SetStyle({ width = "90%", maxWidth = "90%", backgroundColor = { 20, 96, 68, 232 }, paddingHorizontal = 9, paddingVertical = 6 })
                slot.lbl:SetFontColor({ 220, 255, 234, 255 })
                slot.lbl:SetStyle({ textAlign = "left" })
            elseif entry.from == "sys" then
                slot.row:SetStyle({ justifyContent = "center" })
                slot.bubble:SetStyle({ width = "96%", maxWidth = "96%", backgroundColor = { 30, 38, 56, 175 }, paddingHorizontal = 8, paddingVertical = 3 })
                slot.lbl:SetFontColor(UITheme.C.textDim)
                slot.lbl:SetStyle({ textAlign = "center" })
            else
                slot.row:SetStyle({ justifyContent = "flex-start" })
                slot.bubble:SetStyle({ width = "92%", maxWidth = "92%", backgroundColor = { 24, 34, 56, 238 }, paddingHorizontal = 9, paddingVertical = 6 })
                slot.lbl:SetFontColor(UITheme.C.text)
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
            refs.crewDispatchHdr:SetText("订单完工待结账 · 在QQ直接发薪")
            refs.crewDispatchHdr:SetFontColor(UITheme.C.gold)
            refs.crewPayoutTitle:SetText(string.format("已回款退押¥%d+¥%d · 工钱¥%d", pendPo.deposit or 0, pendPo.bossPay or 0, w))
            refs.crewPayoutChoices = { "full", "bonus", "owe" }
            refs.crewPayoutBtns[1]:SetLabel("全额 ¥" .. w); refs.crewPayoutBtns[1]:SetVariant("gold"); refs.crewPayoutBtns[1]:SetBtnDisabled((s.cash or 0) < w)
            refs.crewPayoutBtns[2]:SetLabel("+10红包"); refs.crewPayoutBtns[2]:SetVariant("green"); refs.crewPayoutBtns[2]:SetBtnDisabled((s.cash or 0) < (w + 10))
            refs.crewPayoutBtns[3]:SetLabel("先欠着"); refs.crewPayoutBtns[3]:SetVariant("slate"); refs.crewPayoutBtns[3]:SetBtnDisabled(false)
        else
            local loss = math.floor(pendPo.lossAmt or 20)
            refs.crewDispatchHdr:SetText("冲单翻车待复盘 · 在QQ决定处置")
            refs.crewDispatchHdr:SetFontColor(UITheme.C.red)
            refs.crewPayoutTitle:SetText(string.format("【%s】失败损失¥%d", pendPo.orderTitle or "代练单", loss))
            refs.crewPayoutChoices = { "cover", "deduct", "fire" }
            refs.crewPayoutBtns[1]:SetLabel("我兜底"); refs.crewPayoutBtns[1]:SetVariant("green"); refs.crewPayoutBtns[1]:SetBtnDisabled(false)
            refs.crewPayoutBtns[2]:SetLabel("扣他分成"); refs.crewPayoutBtns[2]:SetVariant("gold"); refs.crewPayoutBtns[2]:SetBtnDisabled(false)
            refs.crewPayoutBtns[3]:SetLabel("辞退"); refs.crewPayoutBtns[3]:SetVariant("danger"); refs.crewPayoutBtns[3]:SetBtnDisabled(false)
        end
    elseif m.strike then
        setVis(refs.crewPayoutCard, false)
        refs.crewPayoutUid = nil
        refs.crewDispatchHdr:SetText("停工告警 · 需结清欠薪后派单")
        refs.crewDispatchHdr:SetFontColor(UITheme.C.red)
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
        refs.crewDispatchHdr:SetFontColor(UITheme.C.gold)
        setVis(refs.crewWorkingLbl, true)
        refs.crewWorkingLbl:SetText(string.format("正在打【%s】· 进度 %d%% · 完工他拿¥%d", ao.title or "代练单", pct, ao.contractWage or 0))
        setVis(refs.crewNoOrderLbl, false)
        for di = 1, MAX_CREW_DISPATCH_SLOTS do setVis(refs.crewDispatchRows[di].row, false) end
    else
        setVis(refs.crewPayoutCard, false)
        refs.crewPayoutUid = nil
        setVis(refs.crewWorkingLbl, false)
        refs.crewDispatchHdr:SetText(string.format("直接派单（待派 %d 单）", #waiting))
        refs.crewDispatchHdr:SetFontColor(UITheme.C.gold)
        setVis(refs.crewNoOrderLbl, #waiting == 0)
        for di = 1, MAX_CREW_DISPATCH_SLOTS do
            local dRow = refs.crewDispatchRows[di]
            local ord = waiting[di]
            if dRow and ord then
                dRow._orderUid = ord.uid
                dRow._orderTitle = ord.title
                setVis(dRow.row, true)
                local wage = Crew.CalcContractWage(m.contractId, ord.bossPay)
                local specMatch = (m.specialty == "all" or m.specialty == ord.gameKey)
                dRow.titleL:SetText(string.format("%s · 全款¥%d", ord.title or "代练单", ord.bossPay or 0))
                dRow.subL:SetText(string.format("%d分 · 你留¥%d / 他拿¥%d · %s", ord.duration or 60, (ord.bossPay or 0) - wage, wage, specMatch and "专精+8%" or "跨界-4%"))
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
        refs.btnPatronTreat:SetLabel(trDone and "今日已请红牛" or "请喝红牛 ¥10")
        refs.btnPatronTreat:SetBtnDisabled(trDone or (s.cash or 0) < 10)
    end

    refs.btnPatronChat:SetLabel(chatDone and "今日已聊" or "QQ聊几句")
    refs.btnPatronChat:SetBtnDisabled(chatDone)

    local logKey = "patron_" .. tostring(selectedPatronId_)
    local logs = (s.p1 and s.p1.phoneLogs and s.p1.phoneLogs[logKey]) or {}
    for ci = 1, MAX_PATRON_CHAT_SLOTS do
        local slot = refs.patronChatSlots[ci]
        local entry = logs[ci]
        if slot and entry then
            setVis(slot.row, true)
            slot.lbl:SetText(entry.text or "")
            if entry.from == "me" then
                slot.row:SetStyle({ justifyContent = "flex-end" })
                slot.bubble:SetStyle({ width = "90%", maxWidth = "90%", backgroundColor = { 20, 96, 68, 232 }, paddingHorizontal = 9, paddingVertical = 6 })
                slot.lbl:SetFontColor({ 220, 255, 234, 255 })
                slot.lbl:SetStyle({ textAlign = "left" })
            elseif entry.from == "sys" then
                slot.row:SetStyle({ justifyContent = "center" })
                slot.bubble:SetStyle({ width = "96%", maxWidth = "96%", backgroundColor = { 30, 38, 56, 175 }, paddingHorizontal = 8, paddingVertical = 3 })
                slot.lbl:SetFontColor(UITheme.C.textDim)
                slot.lbl:SetStyle({ textAlign = "center" })
            else
                slot.row:SetStyle({ justifyContent = "flex-start" })
                slot.bubble:SetStyle({ width = "92%", maxWidth = "92%", backgroundColor = { 24, 34, 56, 238 }, paddingHorizontal = 9, paddingVertical = 6 })
                slot.lbl:SetFontColor(UITheme.C.text)
                slot.lbl:SetStyle({ textAlign = "left" })
            end
        elseif slot then
            setVis(slot.row, false)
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

    setVis(homeAppApi_ and homeAppApi_.view, isHome)
    setVis(refs.qqRootView, isQQ)
    setVis(marketAppApi_ and marketAppApi_.view, isMarket)
    setVis(ledgerAppApi_ and ledgerAppApi_.view, isLedger)
    setVis(browserAppApi_ and browserAppApi_.view, isBrowser)

    local showTopBar = isMarket or isLedger or isBrowser or (isQQ and viewMode_ == "list")
    setVis(refs.appTopBar, showTopBar)
    if showTopBar then
        if isQQ then
            refs.appTitleLbl:SetText("企鹅 QQ · 联系人与打手")
        elseif isMarket then
            refs.appTitleLbl:SetText("行情出金 · 实时盘口")
        elseif isLedger then
            refs.appTitleLbl:SetText("收支账本 · 流水复盘")
        elseif activeApp_ == "xianyu" then
            refs.appTitleLbl:SetText("闲鱼淘货 · 二手数码")
        else
            refs.appTitleLbl:SetText("贴吧招单 · 私客情报")
        end
    end

    if isHome then
        if homeAppApi_ and homeAppApi_.refresh then homeAppApi_.refresh() end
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

    local isList = (viewMode_ == "list")
    local isChat = (viewMode_ == "chat")
    local isCrewChat = (viewMode_ == "crew_chat")
    local isPatronChat = (viewMode_ == "patron_chat")
    local isGroup = (viewMode_ == "group")
    local isVideo = (viewMode_ == "videocall")
    setVis(refs.listView, isList)
    setVis(refs.chatView, isChat)
    setVis(refs.crewChatView, isCrewChat)
    setVis(refs.patronChatView, isPatronChat)
    if groupChatApi_ and groupChatApi_.view then setVis(groupChatApi_.view, isGroup) end
    setVis(refs.videoView, isVideo)

    if isVideo then
        refreshVideoCallView(s)
        return
    end
    if isGroup then
        if groupChatApi_ and groupChatApi_.refresh then groupChatApi_.refresh() end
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

    if isList then
        local friendCount = 1
        local reqCount = 0
        local lockedCount = 0
        local npcAddedCount = 0

        local openGroupCnt = OrderGroup.CountOpenOffers(s)
        local groupUnread = OrderGroup.HasUnread(s)
        if refs.groupEntryDot then refs.groupEntryDot:SetVisible(groupUnread or openGroupCnt > 0) end
        if refs.groupEntryTag then
            refs.groupEntryTag:SetText(openGroupCnt > 0 and (openGroupCnt .. "单待抢") or "286人·蹲单")
            refs.groupEntryTag:SetFontColor(openGroupCnt > 0 and UITheme.C.gold or UITheme.C.green)
        end
        if refs.groupEntryPreview then
            refs.groupEntryPreview:SetText(OrderGroup.GetLatestPreview(s))
        end

        -- 分组 1：打手小弟
        local crewMembers = Crew.GetMembers(s)
        local waitingCnt = #getWaitingOrders(s)
        local cr = Crew.Ensure(s)
        local crewPendMap = {}
        for _, poItem in ipairs((cr and cr.pendingPayouts) or {}) do
            if poItem.memberId and not crewPendMap[poItem.memberId] then
                crewPendMap[poItem.memberId] = poItem
            end
        end
        refs.crewGroupHdr:SetText(string.format("▼ 打手小弟 (%d/%d)", #crewMembers, Crew.MAX_MEMBERS or 6))
        setVis(refs.crewGroupEmptyLbl, #crewMembers == 0)
        for ci = 1, MAX_CREW_SLOTS do
            local slot = refs.crewFriendRows[ci]
            local m = crewMembers[ci]
            if slot and m then
                slot._memberId = m.id
                setVis(slot.row, true)
                friendCount = friendCount + 1
                local st = Crew.GetPersonStats(m)
                local po = crewPendMap[m.id]
                local unreadQq = QQBus.IsCrewUnread(s, m.id)
                slot.avatar:SetSource("Textures/" .. (m.portrait or "ui_hd/portraits/buddy_ajie.png"))
                slot.dot:SetVisible(unreadQq or (po ~= nil) or (m.owedWage or 0) > 0 or m.strike == true or (not m.activeOrder and waitingCnt > 0))
                slot.nameLbl:SetText(string.format("%s（%s）", m.name, m.contractName or "打手"))
                if m.strike then
                    slot.statTag:SetText("欠薪罢工")
                    slot.statTag:SetFontColor(UITheme.C.red)
                elseif po then
                    slot.statTag:SetText(po.win and "待结薪" or "待复盘")
                    slot.statTag:SetFontColor(UITheme.C.gold)
                elseif m.activeOrder then
                    slot.statTag:SetText("打单中")
                    slot.statTag:SetFontColor(UITheme.C.gold)
                else
                    slot.statTag:SetText("空闲·体" .. st.stamina)
                    slot.statTag:SetFontColor(UITheme.C.green)
                end
                slot.roleLbl:SetText(string.format("%s · 专%d 技%d 素%d", m.specialtyName or "全能", st.specScore, st.tech, st.quality))
                local cLogs = s.p1 and s.p1.phoneLogs and s.p1.phoneLogs["crew_" .. tostring(m.id)]
                local lastCLog = (cLogs and #cLogs > 0) and cLogs[#cLogs] or nil
                if unreadQq and lastCLog and lastCLog.text then
                    slot.previewLbl:SetText(lastCLog.text:gsub("「", ""):gsub("」", ""))
                elseif po then
                    slot.previewLbl:SetText(po.win and string.format("完工待结薪 ¥%d · 点头像在QQ直接发薪", math.floor(po.contractWage or 28)) or "冲单翻车待复盘 · 点头像处理")
                elseif m.strike then
                    slot.previewLbl:SetText(string.format("累计欠薪 ¥%d · 点击结清或沟通", math.floor(m.owedWage or 0)))
                elseif m.activeOrder then
                    slot.previewLbl:SetText("正在打：" .. (m.activeOrder.title or "代练单") .. " · 点击喂面提胜率")
                elseif waitingCnt > 0 then
                    slot.previewLbl:SetText(string.format("当前有 %d 个待派单 · 点击头像直接派单", waitingCnt))
                else
                    slot.previewLbl:SetText("空闲待命 · 点击头像查看四维或投喂")
                end
            elseif slot then
                slot._memberId = nil
                setVis(slot.row, false)
            end
        end

        -- 私人老板动态好友列表（贴吧引流添加的私人老板）
        local pbAdded = PrivateBoss.GetAddedBosses(s)
        setVis(refs.pbGroupHdr, #pbAdded > 0)
        refs.pbGroupHdr:SetText(string.format("▼ 贴吧私客 (%d)", #pbAdded))
        for pi = 1, MAX_PB_SLOTS do
            local slot = refs.pbFriendRows[pi]
            local boss = pbAdded[pi]
            if slot and boss then
                slot._bossId = boss.id
                setVis(slot.row, true)
                friendCount = friendCount + 1
                slot.avatar:SetSource("Textures/" .. boss.portrait)
                local inq = boss.inquiry
                local activeStage = inq and (inq.stage == "ask_take" or inq.stage == "ask_price" or inq.stage == "haggle")
                slot.dot:SetVisible(boss.unread == true or activeStage == true)
                slot.nameLbl:SetText(boss.name)
                slot.trustLbl:SetText(string.format("私客·信%d", math.floor(boss.trust or 12)))
                if activeStage and inq then
                    slot.roleLbl:SetText(string.format("[谈单中] 《%s》%s", inq.gameShort, inq.title))
                else
                    slot.roleLbl:SetText(boss.role or "贴吧私客")
                end
                local logs = boss.chatLogs or {}
                local lastLog = (#logs > 0) and logs[#logs] or nil
                local prev = (lastLog and lastLog.text and lastLog.text:gsub("「", ""):gsub("」", "")) or "点击进入聊单"
                slot.previewLbl:SetText(prev)
            elseif slot then
                slot._bossId = nil
                setVis(slot.row, false)
            end
        end

        -- 私人老板动态好友申请（来自贴吧定时招单命中）
        local pbReqs = PrivateBoss.GetPendingRequests(s)
        for ri = 1, MAX_PB_REQ_SLOTS do
            local card = refs.pbReqCards[ri]
            local boss = pbReqs[ri]
            if card and boss then
                card._bossId = boss.id
                setVis(card.card, true)
                reqCount = reqCount + 1
                card.rAvatar:SetSource("Textures/" .. boss.portrait)
                card.rName:SetText("【贴吧私客】" .. boss.name)
                card.rFrom:SetText(boss.requestFrom or "来自贴吧招单帖")
                card.rMsg:SetText(boss.requestMsg or "请求加你为QQ好友")
            elseif card then
                card._bossId = nil
                setVis(card.card, false)
            end
        end

        -- 亲密度达标解锁的网吧熟人/前台好友申请与已加列表
        local patronReqs = QQBus.GetPendingPatrons(s, Crew, Npcs)
        for pi = 1, MAX_PATRON_REQ_SLOTS do
            local card = refs.patronReqCards[pi]
            local req = patronReqs[pi]
            if card and req then
                card._patronId = req.id
                setVis(card.card, true)
                reqCount = reqCount + 1
                card.rAvatar:SetSource("Textures/" .. (req.portrait or "ui_hd/portraits/npc_suwanqing.png"))
                card.rName:SetText(string.format("【好感%d】%s", math.floor(req.trust or 25), req.name))
                card.rFrom:SetText(req.requestFrom or "极速网吧熟人")
                card.rMsg:SetText(req.requestMsg or "请求加你为QQ好友")
            elseif card then
                card._patronId = nil
                setVis(card.card, false)
            end
        end

        local patronAdded = QQBus.GetAddedPatrons(s, Crew, Npcs)
        setVis(refs.patronGroupHdr, #patronAdded > 0)
        refs.patronGroupHdr:SetText(string.format("▼ 网吧熟人 (%d)", #patronAdded))
        for pi = 1, MAX_PATRON_SLOTS do
            local slot = refs.patronFriendRows[pi]
            local item = patronAdded[pi]
            if slot and item then
                slot._patronId = item.id
                setVis(slot.row, true)
                friendCount = friendCount + 1
                slot.avatar:SetSource("Textures/" .. (item.portrait or "ui_hd/portraits/npc_suwanqing.png"))
                slot.dot:SetVisible(item.unread == true)
                slot.nameLbl:SetText(item.name)
                slot.trustLbl:SetText("好感" .. tostring(math.floor(item.trust or 25)))
                slot.roleLbl:SetText(item.role or "网吧熟人")
                local pLogs = s.p1 and s.p1.phoneLogs and s.p1.phoneLogs["patron_" .. tostring(item.id)]
                local lastPLog = (pLogs and #pLogs > 0) and pLogs[#pLogs] or nil
                local prevTxt = (lastPLog and lastPLog.text and lastPLog.text:gsub("「", ""):gsub("」", "")) or "点击在QQ聊近况或请喝饮品"
                slot.previewLbl:SetText(prevTxt)
            elseif slot then
                slot._patronId = nil
                setVis(slot.row, false)
            end
        end

        for _, nid in ipairs(Npcs.ORDER or {}) do
            local st = (s.npcs and s.npcs[nid]) or { trust = 10, unread = false, added = false, requestPending = false }
            local rn = refs.contactRows[nid]
            if rn then
                setVis(rn.row, st.added == true)
                if st.added then
                    friendCount = friendCount + 1
                    npcAddedCount = npcAddedCount + 1
                    rn.dot:SetVisible(st.unread == true or findOfferForNpc(s, nid) ~= nil)
                    rn.trustLbl:SetText("好感" .. tostring(math.floor(st.trust or 10)))
                    local logs = s.p1 and s.p1.phoneLogs and s.p1.phoneLogs[nid]
                    local prev = getContactPreviewAndDefaultOpener(s, nid)
                    if nid == "baoge" and s.p1 and s.p1.loan and (s.p1.loan.totalOwed or 0) > 0 then
                        -- 保持欠款醒目提示
                    elseif logs and #logs > 0 then
                        local last = logs[#logs]
                        if last and last.text and last.text ~= "" then
                            prev = last.text:gsub("「", ""):gsub("」", "")
                        end
                    end
                    rn.previewLbl:SetText(prev)
                end
            end

            local reqC = refs.reqCards[nid]
            local lckC = refs.lockedCards[nid]
            if st.added then
                setVis(reqC, false)
                setVis(lckC, false)
            elseif st.requestPending then
                reqCount = reqCount + 1
                setVis(reqC, true)
                setVis(lckC, false)
            else
                lockedCount = lockedCount + 1
                setVis(reqC, false)
                setVis(lckC, true)
            end
        end

        refs.npcGroupHdr:SetText(string.format("▼ 常用联系人 (%d)", npcAddedCount))
        refs.tabFriendsBtn:SetLabel(string.format("好友 (%d)", friendCount))
        refs.tabFriendsBtn:SetVariant(listTab_ == "friends" and "gold" or "slate")
        refs.tabReqBtn:SetLabel(reqCount > 0 and string.format("新朋友 (%d)", reqCount) or "新朋友")
        refs.tabReqBtn:SetVariant(listTab_ == "requests" and "gold" or "slate")
        if refs.tabReqDot then refs.tabReqDot:SetVisible(reqCount > 0) end

        setVis(refs.friendsScroll, listTab_ == "friends")
        setVis(refs.requestsPanel, listTab_ == "requests")
        setVis(refs.reqEmptyLbl, reqCount == 0)
        setVis(refs.lockedHeaderLbl, lockedCount > 0)
    else
        local pbBoss = PrivateBoss.GetBoss(s, selectedNpcId_)
        if pbBoss then
            pbBoss.unread = false
            refs.chatTitle:SetText(pbBoss.name)
            refs.chatTrust:SetText(string.format("信任 %d · 成%d单", math.floor(pbBoss.trust or 12), pbBoss.completedCount or 0))
            refs.chatAvatar:SetSource("Textures/" .. pbBoss.portrait)
            refs.chatRole:SetText((pbBoss.role or "贴吧私人老板") .. " · " .. (pbBoss.personalityTag or ""))

            local logs = pbBoss.chatLogs or {}
            for si = 1, MAX_CHAT_SLOTS do
                local slot = refs.chatSlots[si]
                local entry = logs[si]
                if entry then
                    setVis(slot.row, true)
                    slot.lbl:SetText(entry.text)
                    if entry.from == "me" then
                        slot.row:SetStyle({ justifyContent = "flex-end" })
                        slot.bubble:SetStyle({ width = "90%", maxWidth = "90%", backgroundColor = { 20, 96, 68, 232 }, paddingHorizontal = 9, paddingVertical = 6 })
                        slot.lbl:SetFontColor({ 220, 255, 234, 255 })
                        slot.lbl:SetStyle({ textAlign = "left" })
                    elseif entry.from == "sys" then
                        slot.row:SetStyle({ justifyContent = "center" })
                        slot.bubble:SetStyle({ width = "96%", maxWidth = "96%", backgroundColor = { 30, 38, 56, 175 }, paddingHorizontal = 8, paddingVertical = 3 })
                        slot.lbl:SetFontColor(UITheme.C.textDim)
                        slot.lbl:SetStyle({ textAlign = "center" })
                    else
                        slot.row:SetStyle({ justifyContent = "flex-start" })
                        slot.bubble:SetStyle({ width = "92%", maxWidth = "92%", backgroundColor = { 24, 34, 56, 238 }, paddingHorizontal = 9, paddingVertical = 6 })
                        slot.lbl:SetFontColor(UITheme.C.text)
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
                if stage == "agreed" then
                    refs.loanBannerLbl:SetText(string.format("已成交·%s %s ¥%d", inq.gameShort, inq.title, inq.agreedPrice or inq.qMid))
                    refs.loanBannerLbl:SetFontColor(UITheme.C.green)
                elseif stage == "haggle" then
                    refs.loanBannerLbl:SetText(string.format("%s·%s 还价¥%d (%s)", inq.gameShort, inq.title, inq.counterPrice or inq.qMid, depTxt))
                    refs.loanBannerLbl:SetFontColor(UITheme.C.gold)
                else
                    refs.loanBannerLbl:SetText(string.format("%s·%s 约%d分 (%s)", inq.gameShort, inq.title, inq.duration or 60, depTxt))
                    refs.loanBannerLbl:SetFontColor(UITheme.C.cyan)
                end
            end

            local b1, b2, b3 = refs.pbChoiceBtns[1], refs.pbChoiceBtns[2], refs.pbChoiceBtns[3]
            if stage == "ask_take" then
                setVis(b1, true); setVis(b2, true); setVis(b3, false)
                b1:SetLabel("接！我来报价"); b1:SetVariant("gold")
                b2:SetLabel("暂不接此单"); b2:SetVariant("slate")
            elseif stage == "ask_price" and inq then
                setVis(b1, true); setVis(b2, true); setVis(b3, true)
                b1:SetLabel("稳价 ¥" .. (inq.qLow or 50));  b1:SetVariant("green")
                b2:SetLabel("公道 ¥" .. (inq.qMid or 65));  b2:SetVariant("cyan")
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
                b1:SetLabel("返回联系人列表"); b1:SetVariant("slate")
            end
            return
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
                        width = "90%", maxWidth = "90%", backgroundColor = { 20, 96, 68, 232 }, paddingHorizontal = 9, paddingVertical = 6,
                    })
                    slot.lbl:SetFontColor({ 220, 255, 234, 255 })
                    slot.lbl:SetStyle({ textAlign = "left" })
                elseif entry.from == "sys" then
                    slot.row:SetStyle({ justifyContent = "center" })
                    slot.bubble:SetStyle({
                        width = "96%", maxWidth = "96%", backgroundColor = { 30, 38, 56, 175 }, paddingHorizontal = 8, paddingVertical = 3,
                    })
                    slot.lbl:SetFontColor(UITheme.C.textDim)
                    slot.lbl:SetStyle({ textAlign = "center" })
                else
                    slot.row:SetStyle({ justifyContent = "flex-start" })
                    slot.bubble:SetStyle({
                        width = "92%", maxWidth = "92%", backgroundColor = { 24, 34, 56, 238 }, paddingHorizontal = 9, paddingVertical = 6,
                    })
                    slot.lbl:SetFontColor(UITheme.C.text)
                    slot.lbl:SetStyle({ textAlign = "left" })
                end
            else
                setVis(slot.row, false)
            end
        end

        -- 豹哥高利贷面板 & QQ 限时派单状态条（飞姐 / K神 / 老板娘 / 豪哥）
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
                refs.loanBannerLbl:SetText("无欠款 · 砍头息10% 日息12%")
                refs.loanBannerLbl:SetFontColor(UITheme.C.amber)
            elseif (loan.overdueDays or 0) > 0 then
                refs.loanBannerIcon:SetKind("warn")
                refs.loanBannerIcon:SetVisible(true)
                refs.loanBannerLbl:SetText(string.format("逾期%d天 · 欠¥%d", loan.overdueDays, owed))
                refs.loanBannerLbl:SetFontColor(UITheme.C.red)
            else
                local leftDays = math.max(0, (loan.dueDay or s.day) - (s.day or 1))
                refs.loanBannerIcon:SetKind("warn")
                refs.loanBannerIcon:SetVisible(true)
                refs.loanBannerLbl:SetText(string.format("欠¥%d · 日息%.0f%% · 剩%d天", owed, (loan.dailyRate or 0.12) * 100, leftDays))
                refs.loanBannerLbl:SetFontColor(UITheme.C.red)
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
                    refs.loanBannerLbl:SetFontColor(UITheme.C.red)
                elseif ord.tier == "whale" then
                    refs.loanBannerIcon:SetKind("diamond")
                    refs.loanBannerIcon:SetVisible(true)
                    refs.loanBannerLbl:SetText(string.format("%s·肥单 押¥%d 赚¥%d %d%% %d分", gTag, ord.deposit, ord.reward, winPct, rem))
                    refs.loanBannerLbl:SetFontColor(UITheme.C.gold)
                else
                    refs.loanBannerIcon:SetKind("flame")
                    refs.loanBannerIcon:SetVisible(true)
                    refs.loanBannerLbl:SetText(string.format("%s·急单 押¥%d 赚¥%d %d%% %d分", gTag, ord.deposit, ord.reward, winPct, rem))
                    refs.loanBannerLbl:SetFontColor(UITheme.C.gold)
                end
            else
                refs.loanBannerIcon:SetKind("clock")
                refs.loanBannerIcon:SetVisible(true)
                refs.loanBannerLbl:SetText("QQ断单中 · 暂无新单，升名气可增频")
                refs.loanBannerLbl:SetFontColor(UITheme.C.cyan)
            end
        end

        local chatDone = (rec.chatDay == s.day)
        refs.btnSecondary:SetLabel(chatDone and "已聊" or (pickingTopic_ and "收起" or "发消息"))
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
                refs.btnPrimary:SetVariant(vDone and "slate" or "green")
                refs.btnPrimary:SetBtnDisabled(vDone)
            end
        elseif selectedNpcId_ == "baoge" then
            refs.btnPrimary:SetLabel(loanPanelOpen_ and "收起借贷面板" or "借钱/还款")
            refs.btnPrimary:SetVariant(loanPanelOpen_ and "slate" or "gold")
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
                refs.btnPrimary:SetVariant(aDone and "slate" or "green")
                refs.btnPrimary:SetBtnDisabled(aDone)
            end
        elseif selectedNpcId_ == "xiaoliu" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "已享提速" or "专线提速+8%")
            refs.btnPrimary:SetVariant(aDone and "slate" or "green")
            refs.btnPrimary:SetBtnDisabled(aDone)
        elseif selectedNpcId_ == "bosslady" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "引流推流中" or "比心引流+40%")
            refs.btnPrimary:SetVariant(aDone and "slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(aDone)
        elseif selectedNpcId_ == "haoge" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "豪哥已在房" or "摇豪哥刷火箭")
            refs.btnPrimary:SetVariant(aDone and "slate" or "gold")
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
                refs.btnPrimary:SetVariant((hasOrder or aDone) and "slate" or "gold")
                refs.btnPrimary:SetBtnDisabled(hasOrder or aDone)
            end
        elseif selectedNpcId_ == "kshen" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "点位生效中" or "要大红保险位")
            refs.btnPrimary:SetVariant(aDone and "slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(aDone)
        elseif selectedNpcId_ == "laoli" then
            local lowT = (st.trust or 0) < 25
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(lowT and "需好感25" or (aDone and "今日已领" or "外设85折券"))
            refs.btnPrimary:SetVariant((lowT or aDone) and "slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(lowT or aDone)
        elseif selectedNpcId_ == "laozhao" then
            local hasD = s.p1.phoneBuffs and s.p1.phoneBuffs.laozhaoDiscount
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(hasD and "88折券待用" or (aDone and "今日已领" or "五开88折券"))
            refs.btnPrimary:SetVariant((hasD or aDone) and "slate" or "gold")
            refs.btnPrimary:SetBtnDisabled(hasD or aDone)
        elseif selectedNpcId_ == "qiangge" then
            local aDone = (rec.actDay == s.day)
            refs.btnPrimary:SetLabel(aDone and "今日已问" or "学防封经验")
            refs.btnPrimary:SetVariant(aDone and "slate" or "green")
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
