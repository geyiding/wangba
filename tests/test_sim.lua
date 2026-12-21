-- ============================================================================
-- tests/test_sim.lua: 全路径回归 + 云防覆盖 + N=60 蒙特卡洛数值对标 + UI 几何防裁巡检
--   由 `taptap-maker.cmd preview validate --mode validate --validate-test ...` 在真引擎内执行
-- ============================================================================
local W = _G.__WANGBA or {}
local Rng = require("core/Rng")
local State = W.State or require("core/State")
local SaveService = W.SaveService or require("core/SaveService")
local GameEngine = W.GameEngine or require("core/GameEngine")
local Origins = require("config/Origins")
local Items = require("config/Items")
local Games = require("config/Games")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
local Market = require("phase1/Market")
local ItemMarket = require("phase1/ItemMarket")
local Studio = require("phase1/Studio")
local PanDian = require("phase1/PanDian")
local Crew = W.Crew or require("phase1/Crew")
local LiveEvents = W.LiveEvents or require("phase1/LiveEvents")
local Skills = W.Skills or require("phase1/Skills")
local Tasks = W.Tasks or require("phase1/Tasks")
local ShortVideo = W.ShortVideo or require("phase1/ShortVideo")
local Browser = W.Browser or require("phase1/Browser")
local PrivateBoss = W.PrivateBoss or require("phase1/PrivateBoss")
local NightShift = W.NightShift or require("phase1/NightShift")
local IdSniper = W.IdSniper or require("phase1/IdSniper")
local AuctionFlip = W.AuctionFlip or require("phase1/AuctionFlip")
local CafeSim = W.CafeSim or require("phase2/CafeSim")
local Expansion = W.Expansion or require("phase2/Expansion")
local UpdateNotes = require("data/UpdateNotes")
local HudP1 = W.HudP1 or require("ui/HudP1")
local HudP2 = W.HudP2 or require("ui/HudP2")
local TitleScreen = W.TitleScreen or require("ui/TitleScreen")
local ModalGrid = W.ModalGrid or require("ui/ModalGrid")
local NarrativeModals = W.NarrativeModals or require("ui/NarrativeModals")
local SystemModals = W.SystemModals or require("ui/SystemModals")
local ReceptionModal = W.ReceptionModal or require("ui/ReceptionModal")
local SocialModal = W.SocialModal or require("ui/SocialModal")
local PhoneModal = W.PhoneModal or require("ui/PhoneModal")
local CrewModal = W.CrewModal or require("ui/CrewModal")
local OrderModal = W.OrderModal or require("ui/OrderModal")
local SidePlayModal = W.SidePlayModal or require("ui/SidePlayModal")
local NightShiftModal = W.NightShiftModal or require("ui/NightShiftModal")
local CornerPopupOverlay = W.CornerPopupOverlay or require("ui/CornerPopupOverlay")
local SkillModal = W.SkillModal or require("ui/SkillModal")
local TaskModal = W.TaskModal or require("ui/TaskModal")
local BrowserModal = W.BrowserModal or require("ui/BrowserModal")
local PcDesktopModal = W.PcDesktopModal or require("ui/PcDesktopModal")
local PcAutoLootShow = W.PcAutoLootShow or require("ui/PcAutoLootShow")
local PcMiniPlayStage = W.PcMiniPlayStage or require("ui/PcMiniPlayStage")
local ManualPlay = W.ManualPlay or require("phase1/ManualPlay")
local TutorialGuide = W.TutorialGuide or require("ui/TutorialGuide")
local ConsumeModal = W.ConsumeModal or require("ui/ConsumeModal")
local DialogChatModal = W.DialogChatModal or require("ui/DialogChatModal")
local ModalRouter = W.ModalRouter or require("ui/ModalRouter")
local Npcs = W.Npcs or require("config/Npcs")
local UI = require("urhox-libs/UI")

local origPrefsJson = cjson.encode(SaveService.prefs)
local memFs = {}
SaveService.SetMocks({ read = function(k) return memFs[k] end, write = function(k, v) memFs[k] = v; return true end }, nil)

-- 1) 全路径回归测试（含身份证开卡、充值卡扣费、上下机计时、禁烟水吧、视频通话、Ch0->Ch8 + 4结局）
do
    -- 验证无烟网吧已清理所有香烟商品
    for _, it in ipairs(Items.BAR) do
        V.assert(it.id ~= "bar_smoke" and not tostring(it.name):find("烟"), "禁烟网吧竟然仍存在香烟商品!")
    end

    local s = GameEngine.StartNewGame("street")
    V.assert(s and s.cash == 68 and s.phase == 1 and s.chapter == 0 and s.tutorialStep == 1, "开局初始化失败")
    V.assert(s.p1.cardBalance == 0 and s.p1.pcOnline == false and s.p1.idVerified == false, "开局应未验卡且未上机")
    V.assert(GameEngine.BootPc() == false, "未充卡时竟然允许开机上机!")

    -- 苏晚晴前台三步教学：验身份证 -> 首充¥50送10得60 -> 介绍价目后高亮开机
    V.assert(GameEngine.VerifyIdCard() and s.p1.idVerified == true and s.tutorialStep == 2, "验身份证步骤失败")
    V.assert(GameEngine.RechargeCard("r50") and s.cash == 18 and s.p1.cardBalance == 60 and s.tutorialStep == 3, "充¥50送¥10失败")
    V.assert(GameEngine.FinishOnboardingTalk() and s.tutorialStep == 4, "教学完未激活底部开机高亮状态(step 4)")
    V.assert(GameEngine.BootPc() and s.p1.pcOnline == true and s.tutorialStep == 0, "刷卡开机失败或未清除引导")

    -- 一阶段计时与上网卡纯扣卡、直切区域自动下机、买泡面进食计时结算
    V.assert(Work.OpenWindow(s, "gold"), "开机后打开《毒奶粉》失败")
    GameEngine.AdvanceMinutes(60)
    V.assert((s.p1.pcSessionMinutes or 0) == 60, "上机时长未累计为60分钟: " .. tostring(s.p1.pcSessionMinutes))
    local expectCard = 60 - 4 * Needs.PACE_YIELD_MUL
    V.assert(math.abs((s.p1.cardBalance or 0) - expectCard) < 0.01, "大厅1小时网费应只从卡内按节奏扣费，现余:" .. tostring(s.p1.cardBalance))
    V.assert(s.cash == 18, "上网费竟然误扣了现金!")

    -- 切换电竞区：应自动结账下机，再次刷卡开机后支持双开
    V.assert(GameEngine.SwitchSeatDirect("esports"), "直切电竞区失败")
    V.assert(s.p1.pcOnline == false and s.p1.seat == "esports", "直切区域未自动下机")
    s.cash = 400
    V.assert(GameEngine.BootPc() and GameEngine.StartWork("raid"), "电竞区重新开机跑摸金失败")
    GameEngine.AdvanceMinutes(60)
    V.assert(s.p1.gold > 0, "打金/摸金未产出金币")

    -- 水吧购入延迟进食结算校验
    local okBuy, payItem = Needs.BuyItem(s, Items.BAR[1], false, nil, true)
    V.assert(okBuy and payItem ~= nil, "延迟进食扣款失败")
    V.assert(Needs.FinishConsume(s, payItem), "进食完毕结算失败")

    -- 验证老家妈妈视频报平安（每日限1次，非无限点赞）
    V.assert(PhoneModal.StartMomVideoCall() == true, "发起妈妈视频通话失败")
    PhoneModal.FinishMomVideoCall()
    V.assert(PhoneModal.StartMomVideoCall() == false, "同一天竟然允许重复视频刷好感!")

    -- 补齐各游戏窗口 + QQ限时急单 + 一轮未完强退作废 + 0粉比心连麦 + ¥5800五开测试
    s.cash = 1000
    s.p1.cardBalance = 200
    s.day = 2
    s.chapter = 2
    s.p1.boostDispatch = { active = nil, offers = {}, drySpell = false, nextSpawnAt = (s.day or 1) * 1440 + (s.minute or 0) + 10, seq = 0 }
    V.assert(Games.CURRENCY_META.boost == nil, "《农药峡谷》不应再存在游戏币/出金配置!")
    V.assert(Work.CanOpenWindow(s, "boost") == false, "无QQ派单时竟然允许强开《农药峡谷》!")

    -- 验证：常规现金单 vs 大老板溢价单 vs 高危对赌单（浮价/胜率/赔押金/赢爆赚 + 全品类/名气联动）
    do
        local nOrd = GameEngine.RollBoostOrder(s, "normal", "boost")
        local wOrd = GameEngine.RollBoostOrder(s, "whale")
        local gOrd = GameEngine.RollBoostOrder(s, "gamble", "boost")
        local goldOrd = GameEngine.RollBoostOrder(s, nil, "gold")
        V.assert(nOrd and wOrd and gOrd and goldOrd, "全品类QQ派单生成失败")
        V.assert(wOrd.priceMul >= 1.20, "大老板单未体现溢价波动: " .. tostring(wOrd.priceMul))
        V.assert(gOrd.deposit >= 100 and gOrd.reward >= 200, "高危对赌单高押金/高回报配置异常")
        local nWr = Work.CalcBoostWinRate(s, nOrd, false)
        local gWr = Work.CalcBoostWinRate(s, gOrd, false)
        V.assert(gWr < nWr and gWr <= 0.80, "高危对赌单胜率应显著低于常规单")

        -- 验证：名气与「大老板客源网」技能联动缩短QQ断单CD并解锁多渠道并发
        local profBase = GameEngine.GetOrderDispatchProfile(s)
        local prevFame = State.GetFame(s)
        State.AddFame(s, 52)
        s.p1.talents.levels.boss_network = 3
        local prevFeijieAdded = s.npcs.feijie.added
        local prevKshenAdded = s.npcs.kshen.added
        s.npcs.feijie.added = true
        s.npcs.kshen.added = true
        local profHigh = GameEngine.GetOrderDispatchProfile(s)
        V.assert(profHigh.cdMul < profBase.cdMul and profHigh.cdMul >= 0.38, "名气/客源技能未缩短QQ派单间隔或跌破下限")
        V.assert(profHigh.maxOffers >= 2 and profHigh.whaleMul > profBase.whaleMul, "高名气与客源技能未抬升并发/肥单权重")
        s.p1.talents.levels.boss_network = 0
        s.npcs.feijie.added = prevFeijieAdded
        s.npcs.kshen.added = prevKshenAdded
        State.AddFame(s, prevFame - State.GetFame(s))

        -- 验证：游戏熟练度跨20档自动提升名气
        local famePreSk = State.GetFame(s)
        s.p1.skill.gold = 19.5
        s.p1.skillFameTier.gold = 0
        Work.Practice(s, "gold")
        V.assert(State.GetFame(s) >= famePreSk + 3, "游戏熟练度突破20档未提升名气")

        -- 强制模拟对赌赢与对赌输
        local winCash0 = s.cash
        s.p1.boostDispatch.offers = { gOrd }
        s.p1.boostDispatch.active = gOrd
        V.assert(GameEngine.AcceptBoostOrder(true), "接高危对赌单失败")
        local gWin = s.p1.windows[#s.p1.windows]
        gWin.boostLeft = 1
        local prevRngNext = GameEngine.rng.Next
        GameEngine.rng.Next = function() return 0.01 end -- 必胜
        Work.StepSlice(s, GameEngine.rng)
        V.assert(s.cash > winCash0 + 150, "对赌大胜后现金增长不足: " .. tostring(s.cash - winCash0))
        V.assert(State.runtime.pendingOrderResult and State.runtime.pendingOrderResult.win == true and State.runtime.pendingOrderResult.reward > 0, "胜单未生成结单结果弹窗数据")
        State.runtime.pendingOrderResult = nil

        local lossCash0 = s.cash
        local gOrdLoss = GameEngine.RollBoostOrder(s, "gamble", "boost")
        s.p1.boostDispatch.offers = { gOrdLoss }
        s.p1.boostDispatch.active = gOrdLoss
        V.assert(GameEngine.AcceptBoostOrder(true), "接第二次对赌单失败")
        local gWinLoss = s.p1.windows[#s.p1.windows]
        gWinLoss.boostLeft = 1
        GameEngine.rng.Next = function() return 0.99 end -- 必输
        Work.StepSlice(s, GameEngine.rng)
        GameEngine.rng.Next = prevRngNext
        V.assert(math.abs((lossCash0 - s.cash) - gOrdLoss.deposit) <= 1, "对赌翻车未正确扣赔押金!")
        V.assert(State.runtime.pendingOrderResult and State.runtime.pendingOrderResult.win == false and State.runtime.pendingOrderResult.deposit == gOrdLoss.deposit, "败单未生成结单结果弹窗数据")
        State.runtime.pendingOrderResult = nil
        GameEngine.StopAllWork()
        s.p1.boostDispatch = { active = nil, offers = {}, drySpell = false, nextSpawnAt = (s.day or 1) * 1440 + (s.minute or 0) + 10, seq = 0 }
    end

    -- 测试：先开陪玩(single, 60m/轮)跑30m(半轮未结算)，期间QQ急单到来，强切抢单应作废陪玩半轮收益！
    -- 先清空前序对赌章节顺带触发的NPC消息，隔离验证仅靠QQ急单不会强亮QQ红点
    for _, n in pairs(s.npcs or {}) do n.unread = false; n.requestPending = false end
    for _, lf in pairs(s.p1.lifeFriends or {}) do lf.unread = false end
    s.p1.st.en = 95; s.p1.st.mo = 90; s.p1.st.fu = 85; s.p1.sleeping = false
    s.p1.companionFans = 0
    local cashBeforeSemi = s.cash
    V.assert(GameEngine.StartWork("companion"), "《比心连麦》开工失败")
    GameEngine.AdvanceMinutes(30)
    V.assert(s.cash == cashBeforeSemi, "《比心连麦》未打完一轮(30/60分)竟然提前发了收益!")
    V.assert(s.p1.boostDispatch.active ~= nil, "到点未自动刷新QQ急单!")
    V.assert(#(s.p1.boostDispatch.offers or {}) >= 1, "到点未生成QQ群待抢单!")
    -- 陪玩途中可能解锁「老板娘」好友申请(属真实可操作红点)，此处清空NPC标志以隔离验证“仅群内可选抢单”不亮QQ红点
    for _, n in pairs(s.npcs or {}) do n.unread = false; n.requestPending = false end
    for _, lf in pairs(s.p1.lifeFriends or {}) do lf.unread = false end
    -- 隔离证明：清掉期间真实玩法自然产生的跑友/熟人私聊提醒，仅保留“群内可选抢单”状态
    for _, pf in pairs(s.p1.patronFriends or {}) do pf.unread = false; pf.requestPending = false end
    for k in pairs(s.p1.qqUnreadCrew or {}) do s.p1.qqUnreadCrew[k] = nil end
    if s.p1.orderGroup then s.p1.orderGroup.unread = false; s.p1.orderGroup.unreadCount = 0 end
    if s.p1.redPacketGroup then s.p1.redPacketGroup.unread = false end
    if s.p1.girlfriend then s.p1.girlfriend.unread = false; s.p1.girlfriend.activeReq = nil end
    if s.p1.privateBoss and s.p1.privateBoss.bosses then
        for _, b in ipairs(s.p1.privateBoss.bosses) do b.unread = false; b.requestPending = false end
    end
    V.assert(PhoneModal.HasAlert(s) == false, "群内可选抢单不应强挂QQ红点逼玩家接单")
    -- 用《农药》QQ单测强切打断（同时测试全品类单进ClaimQQOrder）
    local boostCut = GameEngine.RollBoostOrder(s, "normal", "boost")
    s.p1.boostDispatch.offers = { boostCut }
    s.p1.boostDispatch.active = boostCut
    V.assert(GameEngine.AcceptBoostOrder(true), "强切抢QQ急单失败!")
    V.assert(Work.CountWindows(s, "companion") == 0 and s.cash <= cashBeforeSemi, "强切抢单未清理或误结算未完轮!")
    GameEngine.AdvanceMinutes(180)
    -- 验证《比心连麦》0粉起号：3小时(180分)几乎赚不到钱但稳步涨粉
    s.p1.st.en = 95; s.p1.st.mo = 90; s.p1.st.fu = 85; s.p1.sleeping = false
    s.p1.companionFans = 0
    local cashBeforeComp = s.cash
    V.assert(GameEngine.StartWork("companion"), "《比心连麦》开工失败")
    GameEngine.AdvanceMinutes(180)
    local compGain = s.cash - cashBeforeComp
    V.assert(compGain <= 35, "0粉《比心连麦》3小时收益过高: ¥" .. tostring(compGain))
    V.assert((s.p1.companionFans or 0) >= 22, "《比心连麦》3小时涨粉不足: " .. tostring(s.p1.companionFans))
    -- 验证粉丝破120解锁榜一大哥豪哥 + 老赵88折券买¥5800梦幻五开号
    s.p1.companionFans = 130
    GameEngine.CheckFriendUnlocks(s)
    V.assert(s.npcs.haoge.requestPending == true, "粉丝达130未触发豪哥好友申请")
    V.assert(GameEngine.AcceptFriend("haoge") and s.npcs.haoge.added == true, "通过豪哥好友失败")
    s.cash = 6000
    V.assert(GameEngine.StartWork("account"), "《梦幻东游》买号开工失败")
    V.assert((s.p1.accountTeams or 0) >= 1, "未记录永久五开账号组")
    GameEngine.AdvanceMinutes(120)

    -- 豹哥高利贷借还 + 净资产扣减负债 + 微信真时间线回复顺序校验
    s.day = math.max(s.day, 4)
    GameEngine.CheckFriendUnlocks(s)
    V.assert(s.npcs.baoge.requestPending == true or s.npcs.baoge.added == true, "第4天未解锁豹哥好友申请")
    V.assert(GameEngine.AcceptFriend("baoge"), "添加豹哥失败")
    local assetsPreLoan = State.TotalAssets(s)
    local cashPreLoan = s.cash
    V.assert(GameEngine.BorrowLoan("l500") == true, "向豹哥借¥500失败")
    V.assert(s.cash == cashPreLoan + 450 and s.p1.loan.totalOwed == 500, "豹哥高利贷砍头息实到/欠款额异常")
    V.assert(math.abs(State.TotalAssets(s) - math.max(0, assetsPreLoan - 50)) <= 1, "总资产未扣除欠款负债")
    local bLogs = s.p1.phoneLogs.baoge or {}
    V.assert(#bLogs >= 2 and bLogs[#bLogs - 1].from == "me" and bLogs[#bLogs].from == "npc", "微信聊天气泡时间线顺序错乱")
    GameEngine.TickLoanDaily(s)
    V.assert(s.p1.loan.totalOwed > 500, "高利贷每日计息未滚利")
    local owedNow = s.p1.loan.totalOwed
    s.cash = s.cash + owedNow
    V.assert(GameEngine.RepayLoan(owedNow) and s.p1.loan.totalOwed == 0, "全额还清豹哥高利贷失败")

    -- 验证单开类独占 + 多开仅限同款 + 组队时间片不加速 + 一刀999命名/副窗公平性/后台微额掉落 + 旧档迁移清洗
    s.cash = 4000
    s.p1.st.en = 95; s.p1.st.fu = 90; s.p1.st.he = 90; s.p1.st.mo = 90; s.p1.sleeping = false
    V.assert(GameEngine.StartWork("raid"), "启动摸金失败")
    V.assert(GameEngine.OpenWorkWindow("gold") == false, "摸金运行时竟然允许再开别的窗口!")
    GameEngine.StopAllWork()
    V.assert(GameEngine.StartWork("companion"), "启动暖心连麦失败")
    V.assert(GameEngine.OpenWorkWindow("gold") == false, "连麦运行时竟然允许加开其他游戏!")
    V.assert(GameEngine.OpenWorkWindow("companion") == false, "连麦竟然允许同款多开!")
    GameEngine.StopAllWork()
    V.assert(GameEngine.StartWork("tetris"), "启动经典代打失败")
    V.assert(GameEngine.OpenWorkWindow("gold") == false, "经典代打运行时竟然允许加开挂机窗!")
    GameEngine.StopAllWork()

    V.assert(GameEngine.StartWork("gold"), "启动代肝失败")
    V.assert(GameEngine.OpenWorkWindow("raid") == false, "已有其他窗口时竟然允许再开摸金!")
    V.assert(GameEngine.OpenWorkWindow("companion") == false, "多开类运行时竟然允许加开连麦!")
    V.assert(GameEngine.OpenWorkWindow("tetris") == false, "多开类运行时竟然允许加开经典代打!")
    V.assert(GameEngine.OpenWorkWindow("private") == false, "多开竟然允许毒奶粉混开一刀999!")
    V.assert(GameEngine.OpenWorkWindow("account") == false, "多开竟然允许毒奶粉混开梦幻东游!")
    V.assert(GameEngine.InteractBuddy("ajie", "squad") == false, "初遇低好感竟然允许组队!")
    s.p1.buddies.ajie.trust = 50
    V.assert(GameEngine.InteractBuddy("ajie", "squad"), "达标后阿杰组队失败")
    V.assert(s.p1.buddySlicesLeft == 6, "组队初始化时间片应为6")
    V.assert(GameEngine.OpenWorkWindow("gold"), "同款加开第2个《毒奶粉》失败")
    V.assert(s.p1.windows[1].label == "毒奶粉" and s.p1.windows[2].label == "毒奶粉·2", "同款多开标签应为 毒奶粉 / 毒奶粉·2")
    s.p1.wallets.gold = 0; Market.SyncGold(s)
    GameEngine.AdvanceMinutes(60)
    V.assert(#s.p1.windows == 2, "多开窗口数异常")
    V.assert((s.p1.windows[1].sessionGold or 0) > 0 and (s.p1.windows[2].sessionGold or 0) > 0, "同款多开时前置或后置窗口未各自累计收益!")
    V.assert(Market.GetWallet(s, "gold") > 0, "同款多开时钱包未增长!")
    V.assert(s.p1.buddySlicesLeft == 4, "多开2窗60分钟应只扣2个组队时间片，实际剩余:" .. tostring(s.p1.buddySlicesLeft))

    -- ForceAcceptBoostOrder 在双开毒奶粉下应先清空多开窗再开农药单
    local boostCutMulti = GameEngine.RollBoostOrder(s, "normal", "boost")
    s.p1.boostDispatch.offers = { boostCutMulti }
    s.p1.boostDispatch.active = boostCutMulti
    V.assert(Work.ForceAcceptBoostOrder(s) == true, "双开毒奶粉时强切抢QQ急单失败!")
    V.assert(#s.p1.windows == 1 and s.p1.windows[1].key == "boost", "强切抢单未清空旧多开窗口或未打开农药窗!")
    GameEngine.StopAllWork()
    s.p1.boostDispatch.active = nil
    s.p1.boostDispatch.offers = {}

    -- 一刀999：双开命名(一刀999 / 一刀999·2) + 关窗1后重命名 + 副窗0.85x公平折损 + 后台微额同步
    s.cash = 2000; s.p1.st.en = 95; s.p1.st.fu = 90; s.p1.st.mo = 90
    V.assert(GameEngine.StartWork("private"), "开第1个一刀999失败")
    V.assert(GameEngine.OpenWorkWindow("private"), "开第2个一刀999失败")
    V.assert(s.p1.windows[1].label == "一刀999" and s.p1.windows[2].label == "一刀999·2",
        "一刀999双开命名错误，实际:" .. tostring(s.p1.windows[1].label) .. "," .. tostring(s.p1.windows[2].label))
    V.assert(GameEngine.CloseWorkWindow(1) == true, "关闭第1个一刀999失败")
    V.assert(#s.p1.windows == 1 and s.p1.windows[1].label == "一刀999", "关窗1后剩余一刀999未重编号为 一刀999!")
    V.assert(GameEngine.OpenWorkWindow("private"), "补开第2个一刀999失败")
    V.assert(s.p1.windows[1].label == "一刀999" and s.p1.windows[2].label == "一刀999·2", "补开后未规范为 一刀999 / 一刀999·2")

    local prevPrivRng = GameEngine.rng.Next
    GameEngine.rng.Next = function() return 0.5 end
    s.p1.windows[1].sessionGold = 0; s.p1.windows[2].sessionGold = 0
    s.p1.windows[1].roundProgress = 0; s.p1.windows[2].roundProgress = 0
    Work.StepSlice(s, GameEngine.rng, false)
    Work.StepSlice(s, GameEngine.rng, false)
    GameEngine.rng.Next = prevPrivRng
    local g1 = s.p1.windows[1].sessionGold or 0
    local g2 = s.p1.windows[2].sessionGold or 0
    V.assert(g1 > 0 and g2 > 0, "一刀999双开满轮收益未结算")
    V.assert(math.abs((g2 / g1) - 0.85) < 0.03,
        string.format("一刀999首窗应拿1.0x、次窗拿0.85x，实际 g1=%.2f g2=%.2f ratio=%.3f", g1, g2, g2 / g1))

    -- 后台同款窗口也应同步获得 PcAutoLootShow 微额掉落（且不产生前台飞币/音频）
    PcAutoLootShow.ResetAll()
    s.p1.windows[1].pendingVisualDrop = nil; s.p1.windows[2].pendingVisualDrop = nil
    s.p1.windows[1].sessionGold = 0; s.p1.windows[2].sessionGold = 0
    s.p1.windows[1].autoLootCount = 0; s.p1.windows[2].autoLootCount = 0
    s.p1.windows[1]._lastAutoRewardMin = -1; s.p1.windows[2]._lastAutoRewardMin = -1
    s.minute = (s.minute or 600) + 2
    for stepTick = 1, 60 do
        PcAutoLootShow.Tick(0.08, s, s.p1.windows[1], GameEngine.rng, false)
        PcAutoLootShow.Tick(0.08, s, s.p1.windows[2], GameEngine.rng, true)
        if (s.p1.windows[1].autoLootCount or 0) >= 1 and (s.p1.windows[2].autoLootCount or 0) >= 1 then
            break
        end
    end
    V.assert((s.p1.windows[2].autoLootCount or 0) >= 1 and (s.p1.windows[2].sessionGold or 0) > 0,
        "后台同款窗口未同步获得 PcAutoLootShow 微额掉落!")
    PcAutoLootShow.ResetAll()

    -- State.Migrate 旧档混开清洗 + 退还被清boost押金 + 修正 一刀9992 命名
    local dirtyA = State.DeepCopy(s)
    dirtyA.cash = 1000
    dirtyA.p1.windows = {
        { id = 1, key = "account", label = "梦幻东游" },
        { id = 2, key = "companion", label = "暖心连麦" },
        { id = 3, key = "boost", label = "农药峡谷", boostLeft = 2, boostDeposit = 55 },
        { id = 4, key = "private", label = "一刀9992" },
    }
    dirtyA.p1.activeWinIdx = 2
    local migA = State.Migrate(dirtyA)
    V.assert(#migA.p1.windows == 1 and migA.p1.windows[1].key == "companion" and migA.p1.activeWinIdx == 1,
        "Migrate 聚焦单开窗时未清洗其余冲突窗口")
    V.assert(migA.cash == 1055, "Migrate 清理未完结 boost 窗时未退还押金!")

    local dirtyB = State.DeepCopy(s)
    dirtyB.p1.windows = {
        { id = 1, key = "account", label = "梦幻东游" },
        { id = 2, key = "private", label = "一刀999" },
        { id = 3, key = "private", label = "一刀9992" },
        { id = 4, key = "private", label = "一刀9993" },
    }
    dirtyB.p1.activeWinIdx = 3
    local migB = State.Migrate(dirtyB)
    V.assert(#migB.p1.windows == 2 and migB.p1.windows[1].key == "private" and migB.p1.windows[2].key == "private",
        "Migrate 聚焦多开窗时未按同款与上限(2)清洗!")
    V.assert(migB.p1.windows[1].label == "一刀999" and migB.p1.windows[2].label == "一刀999·2",
        "Migrate 未规范 一刀9992 为 一刀999·2!")

    State.EnsureDailyLedger(s)
    V.assert((s.p1.dailyLedger.income or 0) > 0 and (s.p1.dailyLedger.expense or 0) > 0, "每日账本未记录当日收支")
    State.RolloverDailyLedger(s)
    V.assert(s.p1.lastDailySummary ~= nil and s.p1.pendingDailySummary == true, "零点日结算未生成昨日总结")
    s.p1.pendingDailySummary = false
    GameEngine.StopAllWork()
    s.p1.st.en = 90; s.p1.st.fu = 80; s.p1.sleeping = false
    V.assert(Work.DoDayJob(s, "flyer"), "日结零工失败")
    -- 验证体力/饱腹不足时禁止接日结 & 余额不足禁止换高阶包厢区
    s.day = s.day + 1
    s.p1.st.en = 0; s.p1.st.fu = 0
    V.assert(Work.DoDayJob(s, "flyer") == false, "0精力0饱腹时竟然允许接日结!")
    s.p1.st.en = 85; s.p1.st.fu = 75
    s.cash = 800
    s.p1.cardBalance = 120
    GameEngine.BootPc("hall")
    V.assert(Work.DoDayJob(s, "flyer"), "测试打工自动下机前先接单")
    V.assert(s.p1.pcOnline == false, "出门打工后电脑竟然未自动结账下机!")
    s.day = s.day + 1
    s.cash = 800
    s.p1.cardBalance = 120
    GameEngine.BootPc("hall")

    -- 验证分游戏独立货币产出与独立出金
    s.p1.gold = 0
    s.p1.wallets = { gold = 0, raid = 0, private = 0 }
    Market.AddCurrency(s, "gold", 12)
    Market.AddCurrency(s, "raid", 8)
    Market.AddCurrency(s, "private", 15)
    V.assert(math.abs(s.p1.gold - 35) < 0.01, "独立货币汇总未同步至p1.gold")
    V.assert(GameEngine.SellGold("offline_after", "raid"), "哈夫摸金币单独出金失败")
    V.assert(Market.GetWallet(s, "raid") < 0.01 and Market.GetWallet(s, "gold") >= 11.9, "单币出金误清空了其他游戏币!")
    V.assert(GameEngine.SellGold("plat", "all"), "全部游戏币一键出金失败")
    V.assert(s.p1.gold < 0.01, "一键全清后仓库未归零")

    s.p1.gold = 40
    V.assert(GameEngine.SellGold("plat"), "易金阁挂单失败")
    s.p1.gold = 20
    V.assert(GameEngine.SellGold("offline_after"), "阿彪线下出金失败")
    s.p1.sleeping = false
    V.assert(Needs.Sleep(s, "bath", GameEngine.rng), "洗浴中心休息失败")
    GameEngine.AdvanceMinutes(480)

    -- Ch3 包厢工作室（租单间不自动解锁；需3名铁杆好感≥82小弟+¥3200）& Ch4 盘店
    s.cash = 200000
    s.npcs.xiaoliu.trust = 55
    s.npcs.abiao.trust = 40
    V.assert(Needs.RentRoom(s), "租城中村单间失败")
    V.assert(s.studio.unlocked == false, "租城中村单间不应自动解锁VIP包厢工作室!")
    State.AddFame(s, 70)
    for _, cid in ipairs({ "ajie", "dapeng", "xiaoya" }) do
        Crew.AddCandidateTrust(s, cid, 90)
        Crew.Recruit(s, cid, "fair", GameEngine.rng)
    end
    V.assert(Studio.UnlockBooth(s), "包下VIP包厢开启工作室失败")
    local hYield = Studio.TickHour(s, Rng.New(77))
    V.assert(hYield > 0 and s.studio.vaultCash > 0, "包厢工作室每小时未产菜")
    local rep = Studio.SettleDaily(s, Rng.New(77))
    V.assert(rep ~= nil and type(rep.gross) == "number", "包厢工作室日结失败")
    V.assert(Studio.CollectVault(s), "VIP包厢一键收菜失败")

    s.chapter = 4
    for _, key in ipairs({ "ledger", "pcs", "xiaoliu", "lease" }) do
        V.assert(PanDian.Investigate(s, key), "盘店尽调失败: " .. key)
    end
    V.assert(GameEngine.CompletePanDian("installment"), "盘店签合同失败")
    V.assert(s.phase == 2 and s.chapter == 5, "未切入二阶段 Ch5")
    V.assert(s.p2.xiaoliuManager == true and s.p2.policyAbiaoDesk == true, "一阶段遗产未正确继承")

    -- 二阶段营业全流程 + 升级/员工/水吧/活动/对手/扩张/4结局
    s.cash = 600000
    V.assert(CafeSim.AdjustPrice(s, "hall", "day", 1), "调价失败")
    for i = 1, 3 do CafeSim.BuyUpgrade(s, i == 1 and "pc" or (i == 2 and "monitor" or "chair")) end
    CafeSim.UnlockZone(s, "fiveStack")
    CafeSim.HireStaff(s, "barista_c")
    CafeSim.RestockBar(s, "drinks")
    CafeSim.RunMarketing(s, "license")
    CafeSim.RunMarketing(s, "promo_recharge")
    V.assert(s.p2.memberLiability > 0, "充值送30%未计入会员负债")
    CafeSim.ClaimCheckin(s)
    CafeSim.StartDay(s)
    for _ = 1, 15 do
        s.p2.minute = s.p2.minute + 60
        CafeSim.StepHour(s, GameEngine.rng)
    end
    local dRep = CafeSim.FinishDay(s, GameEngine.rng)
    V.assert(dRep and dRep.guests > 0 and dRep.grossRev > 0, "二阶段营业日报异常")

    -- 测试 4 大结局分支条件与二周目继承
    s.chapter = 8
    s.p2.expansion.branches = 5
    local e1 = Expansion.CheckEnding(s)
    V.assert(e1 and e1.id == "chain", "未触发连锁老板结局")

    s.p2.expansion.branches = 1
    s.p2.expansion.teamWins = 3
    local e2 = Expansion.CheckEnding(s)
    V.assert(e2 and e2.id == "esports", "未触发电竞战队结局")

    s.p2.expansion.teamWins = 0
    s.p2.reputation = 4.85
    s.p2.cafeDay = 12
    local e3 = Expansion.CheckEnding(s)
    V.assert(e3 and e3.id == "keeper", "未触发守店人结局")

    s.p2.companyCash = -3000
    s.p2.overdraftDays = 2
    local e4 = Expansion.CheckEnding(s)
    V.assert(e4 and e4.id == "bankrupt", "未触发破产隐藏结局")

    Expansion.TriggerEnding(s, e1, SaveService.prefs)
    local ng = Expansion.StartNewGamePlus(s, "coder", SaveService.prefs)
    V.assert(ng.ngPlusUnlocked and ng.ngPlusCount >= 1 and ng.cash == 480, "二周目继承失败")
    print("[PASS] 全路径 Ch0->Ch8 + 4结局 + 二周目继承回归通过")
end

-- 1B) v12 新特性专项测试（活动驱动时间 / 精力阶梯与强制休息 / 机区清内存 / 慢节奏 / 周期进度）
do
    local s = GameEngine.StartNewGame("street")
    V.assert(GameEngine.BootPc() == false, "未充卡禁开机")
    GameEngine.VerifyIdCard()
    GameEngine.RechargeCard("r50")
    GameEngine.BootPc("hall")
    local m0, d0 = s.minute, s.day
    for _ = 1, 20 do
        GameEngine.Update(0.05, false)
    end
    V.assert(s.minute == m0 and s.day == d0, "未分配精力空闲时游戏时间竟然偷跑!")

    -- Day 1 慢节奏检查：不刷农药急单，也不刷爆新好友
    GameEngine.AdvanceMinutes(120)
    V.assert(s.p1.boostDispatch.active == nil, "第1天不应主动推送《农药峡谷》急单!")
    V.assert(GameEngine.CheckFriendUnlocks(s) == 0, "第1天开局不应一股脑解锁QQ好友!")

    -- 开启游戏后时间随后台/前台推进且周期进度增长
    V.assert(Work.OpenWindow(s, "gold"), "开启《毒奶粉》失败")
    local w0 = Work.GetActiveWindow(s)
    local beforeWorkMin = s.minute
    for _ = 1, 25 do
        GameEngine.Update(0.05, false)
    end
    V.assert(s.minute ~= beforeWorkMin, "分配精力运行游戏时游戏时间未推进!")
    local elM, totM = Work.GetWindowProgress(w0)
    V.assert(elM >= 1 and totM == 60, "周期分钟进度未同步累加: " .. tostring(elM))

    -- 精力阶梯与机区清内存
    local mulLow, lblLow = Needs.EnergyTier(25)
    V.assert(math.abs(mulLow - 0.80) < 0.001 and lblLow == "疲惫", "精力<30效率阶梯未落到8成")
    s.p1.st.en = 80; s.p1.st.fu = 100; s.p1.st.mo = 100; s.p1.st.he = 100; s.p1.st.hy = 100
    s.p1.hallLagActive = false
    local effNormal = Needs.Efficiency(s)
    s.p1.hallLagActive = true
    local effLag = Needs.Efficiency(s)
    V.assert(effLag < effNormal * 0.82, "大厅老机卡顿未明显降低效率")
    V.assert(GameEngine.FixHallLag() == true and s.p1.hallLagActive == false, "大厅清内存未恢复卡顿状态")
    V.assert(Needs.Efficiency(s) >= effNormal, "清内存后效率未恢复")

    -- 电竞区免卡顿
    GameEngine.SwitchSeatDirect("esports")
    GameEngine.BootPc()
    Work.OpenWindow(s, "gold")
    s.p1.hallLagActive = true
    Work.StepSlice(s, GameEngine.rng)
    V.assert(s.p1.hallLagActive == false, "高配电竞区未自动免疫卡顿/清内存状态")

    -- 精力耗尽强制停工休息 -> 休息结束满精力100
    s.p1.st.en = 1
    s.p1.st.he = 90
    s.p1.sleeping = false
    Needs.StepSlice(s, GameEngine.rng)
    V.assert(s.p1.st.en == 0 and s.p1.mustRest == true and State.runtime.pendingRestPrompt == true, "精力归零未触发强制休息状态")
    V.assert(Work.CanOpenWindow(s, "gold") == false, "精力归零强制休息期间竟然允许继续开工!")
    V.assert(GameEngine.StartSleep("seat") == true, "选择网吧趴睡休息失败")
    for _ = 1, 50 do
        if not s.p1.sleeping then break end
        GameEngine.AdvanceMinutes(10)
    end
    V.assert(s.p1.sleeping == false and s.p1.st.en == 100 and s.p1.mustRest == false, "休息结束后精力未回满至100: " .. tostring(s.p1.st.en))
    State.ClearRuntime()
    print("[PASS] v12 活动驱动时间/精力阶梯/强制休息/机区清内存/慢节奏专项通过")
end

-- 1C) v13 深度玩法与 Bug 修复回归（清内存2~3次 / 饥饿耗精翻倍 / 自动下机周期结算 / 豪哥保底火箭 / 小弟派单发薪克扣 / 炒汇 / 实况抉择 / 捡漏砍价 / 水友赛）
do
    local s = GameEngine.StartNewGame("street")
    s.cash = 400
    GameEngine.VerifyIdCard()
    local okRec = GameEngine.RechargeCard("r100")
    V.assert(okRec, "test_sim 充网卡失败")
    s.p1.cardBalance = 200
    local okBoot = GameEngine.BootPc("hall")
    V.assert(okBoot, "test_sim 大厅上机失败")
    s.p1._disableLiveEvents = true

    -- 清内存频率测试：大厅运行36个时间片（约1精力周期）最多只需清2~3次
    s.p1.st.en = 100; s.p1.st.fu = 90; s.p1.st.he = 95
    s.p1.memLoad = 0; s.p1.hallLagActive = false
    local okOpen = Work.OpenWindow(s, "gold")
    V.assert(okOpen, "test_sim 开毒奶粉窗口失败")
    local lagTriggers = 0
    for _ = 1, 36 do
        s.p1.st.en = 90; s.p1.st.fu = 80 -- 维持运行检查纯内存积累
        Work.StepSlice(s, GameEngine.rng)
        if s.p1.hallLagActive then
            lagTriggers = lagTriggers + 1
            GameEngine.FixHallLag()
        end
    end
    V.assert(lagTriggers >= 2 and lagTriggers <= 3, "大厅1精力周期内触发卡顿次数异常(应为2~3次): " .. tostring(lagTriggers))

    -- 饱腹<20时精力消耗翻倍
    s.p1.st.en = 80; s.p1.st.fu = 60
    Needs.StepSlice(s, GameEngine.rng)
    local drainNormal = 80 - s.p1.st.en
    s.p1.st.en = 80; s.p1.st.fu = 12
    Needs.StepSlice(s, GameEngine.rng)
    local drainHungry = 80 - s.p1.st.en
    V.assert(math.abs(drainHungry - drainNormal * 2.0) < 0.05, string.format("饱腹<20未使耗精翻倍: norm=%.2f hungry=%.2f", drainNormal, drainHungry))

    -- 精力归零强制自动下机 + 周期结算 + RestAndAdvance 立即回满100
    s.p1.pcOnline = true
    s.p1.st.en = 1; s.p1.st.fu = 60; s.p1.st.he = 90; s.p1.sleeping = false
    State.RecordIncome(s, 88, "boost")
    Needs.StepSlice(s, GameEngine.rng)
    V.assert(s.p1.pcOnline == false and s.p1.mustRest == true and s.p1.lastCycleSummary ~= nil, "精力归零未强制下机或未生成周期结算!")
    V.assert((s.p1.lastCycleSummary.income or 0) >= 88, "周期结算账目金额丢失!")
    local tBeforeRest = (s.day * 1440) + s.minute
    V.assert(GameEngine.RestAndAdvance("hostel") == true, "RestAndAdvance休息推进失败")
    local tAfterRest = (s.day * 1440) + s.minute
    V.assert(tAfterRest > tBeforeRest and s.p1.st.en == 100 and s.p1.mustRest == false, "休息后未推进时间或精力未回满100!")

    -- 豪哥2小时仅连麦消耗且必刷至少1发大火箭
    s.p1.companionFans = 150
    s.p1.phoneBuffs.haogeSlices = 4
    s.p1.phoneBuffs.haogeRocketGiven = false
    GameEngine.BootPc("hall")
    Work.OpenWindow(s, "gold")
    Work.StepSlice(s, GameEngine.rng)
    V.assert(s.p1.phoneBuffs.haogeSlices == 4, "未开《比心连麦》却误扣豪哥2小时时长!")
    GameEngine.StopAllWork()
    s.p1.st.mo = 90; s.p1.st.en = 90; s.p1.st.fu = 90
    Work.OpenWindow(s, "companion")
    for _ = 1, 4 do
        s.p1.st.mo = 90; s.p1.st.en = 90
        Work.StepSlice(s, GameEngine.rng)
    end
    V.assert(s.p1.phoneBuffs.haogeRocketGiven == true and s.p1.phoneBuffs.haogeSlices == 0, "豪哥2小时连麦保底大火箭未触发!")
    GameEngine.StopAllWork()

    -- 唯一QQ高价单流：已取消接单大厅，抢QQ单扣押金进「我的订单」-> 亲自打完退押+全款+涨名气 -> 招小弟 -> 小弟完单先打款 -> 黑心克扣
    s.cash = 5
    local qqDeny = GameEngine.SpawnBoostOrder("normal", "gold")
    V.assert(qqDeny ~= nil and not Crew.ClaimQQOrder(s, qqDeny.uid), "现金不够押金时不应允许白嫖抢单!")
    s.cash = 300
    Crew.RefreshOrders(s)
    V.assert(#(s.p1.crew.orderPool or {}) == 0 and not Crew.PostAdForOrders(s), "接单大厅免费刷单应彻底禁用")
    local okClaimSelf, selfOrd = Crew.ClaimQQOrder(s, qqDeny.uid)
    V.assert(okClaimSelf and selfOrd ~= nil, "从QQ扣押抢单进入「我的订单」失败")
    V.assert(s.cash == 300 - (selfOrd.deposit or 0), "抢QQ单未按单扣除押金")
    GameEngine.BootPc("hall")
    local cashPreSelf = s.cash
    local famePreSelf = State.GetFame(s)
    local prevNextSelf = GameEngine.rng.Next
    GameEngine.rng.Next = function() return 0.05 end -- 必胜交付
    V.assert(Crew.StartSelfOrder(s, selfOrd.uid), "亲自去打QQ订单启动失败")
    for _ = 1, (selfOrd.duration or 60) + 2 do
        Crew.TickMinute(s, GameEngine.rng)
    end
    GameEngine.rng.Next = prevNextSelf
    V.assert(s.cash >= cashPreSelf + (selfOrd.deposit or 0) + selfOrd.bossPay, "亲自打单交付未退押并到账全款!")
    V.assert(State.GetFame(s) > famePreSelf, "亲自完单后名气未增长")
    V.assert((s.p1.talents.stats.ordersSelfDone or 0) >= 1, "亲自打单统计未增长")

    -- 验证阶梯招募门槛：仅考核名气与好感（不卡天数与亲手单数），未达标拒签，达标即签约
    s.p1.buddies.ajie.trust = 80
    Crew.AddCandidateTrust(s, "ajie", 80)
    State.AddFame(s, 10 - State.GetFame(s))
    local okEarly, earlyReason = Crew.CanNegotiate(s, "ajie", "fair")
    V.assert(okEarly == false and earlyReason == "需名气20", "名气未达20不应提前解锁招募小弟!")
    State.AddFame(s, 22 - State.GetFame(s))
    local okRec, mAjie = Crew.Recruit(s, "ajie", "fair", GameEngine.rng)
    V.assert(okRec and mAjie and mAjie.contractId == "fair", "名气与好感达标后招募阿杰签五五分成失败")

    -- 验证网吧流动访客：过天数后未签约访客离开，但已签约常驻不走
    s.p1.crew.visitors.akai.present = true
    s.p1.crew.visitors.akai.stayLeft = 1
    s.day = s.day + 1
    Crew.OnNewDay(s, GameEngine.rng)
    V.assert(Crew.IsPresent(s, "akai") == false and Crew.IsPresent(s, "ajie") == true, "流动过客离场或已签约常驻校验失败")

    -- 派单给小弟：QQ抢单(扣押) -> 转派小弟 -> 老板先退押并打全款 -> 黑心克扣
    local qqCrew = GameEngine.SpawnBoostOrder("normal", "gold")
    local okClaimCrew, ord = Crew.ClaimQQOrder(s, qqCrew.uid)
    V.assert(okClaimCrew and ord ~= nil and Crew.AssignOrder(s, "ajie", ord.uid), "小队派QQ单给阿杰失败")
    local cashBeforeBossPay = s.cash
    local prevNext = GameEngine.rng.Next
    GameEngine.rng.Next = function() return 0.05 end -- 必胜完单
    Crew.TickMinute(s, GameEngine.rng)
    for _ = 1, 150 do
        if #s.p1.crew.pendingPayouts > 0 then break end
        Crew.TickMinute(s, GameEngine.rng)
    end
    GameEngine.rng.Next = prevNext
    V.assert(#s.p1.crew.pendingPayouts == 1, "小弟完单未进入待发薪列表")
    local po = s.p1.crew.pendingPayouts[1]
    local expectedReturn = (ord.deposit or 0) + po.bossPay
    V.assert(math.abs((s.cash - cashBeforeBossPay) - expectedReturn) <= 1, "老板未先把退押+全款打进玩家现金!")
    -- 测试黑心克扣一半：口袋多留钱但忠诚与名气下降
    local loyBefore = mAjie.loyalty
    local cashBeforeSkim = s.cash
    V.assert(Crew.ResolvePayout(s, po.uid, "skim"), "执行黑心克扣发薪失败")
    local paidHalf = math.floor((po.contractWage or 28) * 0.5)
    V.assert(math.abs((cashBeforeSkim - s.cash) - paidHalf) <= 1 and mAjie.loyalty < loyBefore, "黑心克扣扣款或掉忠诚逻辑异常")

    -- 抄底炒汇买入与卖出
    local cashPreBuy = s.cash
    V.assert(Market.BuyCurrency(s, "gold", 5) == true and s.cash < cashPreBuy and Market.GetAvgCost(s, "gold") > 0, "抄底炒汇买入游戏币失败")

    -- 局内实况抉择 + 二手验货砍价 + 水友赛3轮夺冠
    s.p1._disableLiveEvents = false
    s.p1._liveEventCdSlices = 0
    local ev = LiveEvents.POOL.gold[1]
    local resEv = LiveEvents.ResolveChoice(s, ev, 2)
    V.assert(resEv and resEv.outcome ~= nil, "实况突发抉择结算失败")

    local fl = LiveEvents.RefreshFlips(s, GameEngine.rng, true)
    local offer = fl.offers[1]
    s.p1.st.en = 50; s.cash = 500
    V.assert(LiveEvents.InspectFlip(s, offer.uid) == true and offer.inspected == true, "二手验机失败")
    LiveEvents.HaggleFlip(s, offer.uid, "buy")
    V.assert(#fl.inventory >= 1 and LiveEvents.SellFlipItem(s, fl.inventory[1].uid, "buddy", GameEngine.rng), "二手货转卖变现失败")

    s.p1.st.en = 50; s.cash = 100
    V.assert(LiveEvents.StartTournament(s, "gold") == true, "夜场水友赛报名失败")
    GameEngine.rng.Next = function() return 0.05 end
    for _ = 1, 3 do
        LiveEvents.PlayTournamentRound(s, "steady", GameEngine.rng)
    end
    GameEngine.rng.Next = prevNext
    V.assert(s.p1.tournament.active.status == "champion", "水友赛3轮全胜未夺冠")
    local cashPrePrize = s.cash
    V.assert(LiveEvents.CashOutTournament(s) and s.cash > cashPrePrize, "水友赛领奖失败")

    State.ClearRuntime()
    print("[PASS] v13 降频清内存/饥饿翻倍/周期结算/豪哥保底/小队派单发薪/炒汇/实况捡漏比赛全部通过")
end

-- 1D) v14-v16 导航栏三系技能（纯技能点升级 + 成就里程碑领取）
do
    local s = GameEngine.StartNewGame("street")
    local tl = Skills.Ensure(s)
    V.assert(tl and tl.pts == 0, "开局应为0技能点，须靠成就获得")
    s.p1.st.en = 90
    s.p1.st.fu = 80

    -- 成就领取技能点：完成3轮搬砖领取「初入网吧门」+1技能点
    Skills.AddStat(s, "roundsDone", 3)
    V.assert(Skills.ClaimMilestone(s, "m_round_3") == true and tl.pts == 1, "领取初入网吧门成就技能点失败")
    V.assert(Skills.ClaimMilestone(s, "m_round_3") == false, "同一成就不可重复领取!")

    -- 周期结算不再直接白送点数
    local ptsKeep = tl.pts
    State.RolloverCycleLedger(s)
    V.assert(tl.pts == ptsKeep, "周期结算不应再白送技能点")

    -- 生活系：消费1技能点直接升级熬夜养生术并降低耗精（现金不动）
    local cashBeforeUp = s.cash
    local prevEn = s.p1.st.en
    Needs.StepSlice(s, GameEngine.rng)
    local drainBefore = prevEn - s.p1.st.en
    V.assert(Skills.Upgrade(s, "iron_body") == true and Skills.GetLevel(s, "iron_body") == 1, "技能点升级熬夜养生术失败")
    V.assert(s.cash == cashBeforeUp and tl.pts == 0, "技能升级应只扣技能点不扣现金")
    s.p1.st.en = 90; s.p1.st.fu = 80
    Needs.StepSlice(s, GameEngine.rng)
    local drainAfter = 90 - s.p1.st.en
    V.assert(drainAfter < drainBefore, "升级熬夜养生术未降低耗精")

    -- 搬砖与人脉系：再领成就点升级极速手速流/盘口嗅觉/防坑眼光验证实战增益
    Skills.AddStat(s, "ordersSelfDone", 8)
    V.assert(Skills.ClaimMilestone(s, "m_self_1") and Skills.ClaimMilestone(s, "m_self_8"), "领取亲手接单成就失败")
    local _, wanBefore = Work.GoldPerHour(s)
    V.assert(Skills.Upgrade(s, "apm_master") == true, "升级极速手速流失败")
    local _, wanAfter = Work.GoldPerHour(s)
    V.assert(wanAfter > wanBefore, "升级极速手速流未提升产金")

    V.assert(Skills.Upgrade(s, "market_sense") == true, "升级盘口嗅觉失败")
    V.assert(Skills.PlatNetRate(s) > 0.92 and Skills.BuyCurrencyMul(s) < 1.0, "盘口嗅觉未生效")
    local rateBefore, scamBefore = Market.AbiaoStats(s)
    V.assert(Skills.Upgrade(s, "abiao_shield") == true, "升级江湖防坑眼光失败")
    local rateAfter, scamAfter = Market.AbiaoStats(s)
    V.assert(rateAfter > rateBefore and scamAfter < scamBefore, "江湖防坑眼光未优化阿彪汇率与风控")

    State.ClearRuntime()
    print("[PASS] v16 纯技能点升级/24成就里程碑/全实战加成全部通过")
end

-- 2) 双端存档 + 换设备云读取失败防覆盖 + 兑换码 + 更新公告红点测试
do
    local s = GameEngine.StartNewGame("street")
    s.cash = 1234
    s.savedAt = 1700000100
    SaveService.SaveLocal(s, { keepTimestamp = true })
    s.cash = 1345
    SaveService.SaveLocal(s, { keepTimestamp = true })
    SaveService.SavePrefs()
    local bakSaveRaw = memFs["wangba_save.json.bak"]
    V.assert(bakSaveRaw and bakSaveRaw:find("1234"), "SavePrefs 误覆盖了 wangba_save.json.bak!")
    local sumLocal = SaveService.PeekLocalSummary()
    V.assert(sumLocal and sumLocal.cash == 1345, "PeekLocalSummary 未返回最新现金")
    local loaded = SaveService.PeekLocal()
    V.assert(loaded and loaded.cash == 1345 and loaded.savedAt == 1700000100, "本地保存回读时间或数值不一致")

    -- 模拟无本地档 + 云读取超时（防覆盖红线）
    local mem = {}
    SaveService.SetMocks(
        { read = function(k) return mem[k] end, write = function(k, v) mem[k] = v; return true end },
        {
            userId = 999,
            BatchGet = function()
                local b = {}
                function b:Key() return b end
                function b:Fetch(ev) ev.timeout() end
                return b
            end,
        }
    )
    local resOut = nil
    SaveService.StartupSync(function(res) resOut = res end)
    V.assert(resOut and resOut.needDecision and SaveService.status.needCloudDecision == true, "云失败未触发防覆盖弹窗保护")
    V.assert(SaveService.status.cloudUnlocked == false, "云失败时错误解锁了自动云上传")

    local ok1 = GameEngine.RedeemCode("wangba68")
    local ok2 = GameEngine.RedeemCode("WANGBA68")
    V.assert(ok1 == true and ok2 == false, "兑换码幂等防重复校验失败")

    SaveService.prefs.seenUpdateNoteId = ""
    s.seenUpdateNoteId = ""
    V.assert(UpdateNotes.HasUnread(s, SaveService.prefs) == true, "未读公告应为true")
    V.assert(UpdateNotes.MarkRead(s, SaveService.prefs) == true, "标记已读失败")
    V.assert(UpdateNotes.HasUnread(s, SaveService.prefs) == false, "标记已读后未消红点")
    SaveService.SetMocks({ read = function(k) return memFs[k] end, write = function(k, v) memFs[k] = v; return true end }, nil)
    SaveService.prefs = cjson.decode(origPrefsJson)
    SaveService.status.needCloudDecision = false
    SaveService.status.hasLocalSave = false
    GameEngine.mode = "title"
    GameEngine.state = nil
    print("[PASS] 双端存档防覆盖、兑换码幂等、公告红点测试通过")
end

-- 3) N=60 蒙特卡洛经济曲线与流派对标（4策略各15局，每局模拟10天）
do
    local function simStrategy(mode, seed)
        local rng = Rng.New(seed)
        local s = State.New(Origins.Get("street"))
        s.chapter = 2
        s.tutorialStep = 0
        s.p1.idVerified = true
        s.p1.hasEverBooted = true
        s.p1.cardBalance = 60
        s.p1.pcOnline = true
        if mode == "esports_dual" then
            s.p1.seat = "esports"
            s.p1.dualOpen = true
        end
        for day = 1, 10 do
            s.day = day
            s.p1.pcOnline = true
            Market.RollDailyPrice(s, rng)
            for slice = 1, 24 do -- 每天12小时白+夜活跃搬砖
                s.minute = (10 * 60 + slice * 30) % 1440
                Market.ProcessDuePayouts(s)
                if (s.p1.cardBalance or 0) < 8 and s.cash >= 50 then
                    s.cash = s.cash - 50
                    State.RecordExpense(s, 50, "card")
                    s.p1.cardBalance = (s.p1.cardBalance or 0) + 60
                elseif (s.p1.cardBalance or 0) < 6 and s.cash >= 20 then
                    s.cash = s.cash - 20
                    State.RecordExpense(s, 20, "card")
                    s.p1.cardBalance = (s.p1.cardBalance or 0) + 22
                end
                if not s.p1.pcOnline and (s.p1.cardBalance or 0) >= 2 then
                    s.p1.pcOnline = true
                end
                if s.p1.st.fu < 35 and s.cash >= 6 then
                    Needs.BuyItem(s, Items.BAR[1], false)
                end
                if s.p1.st.mo < 48 and s.cash >= 15 then
                    Needs.BuyItem(s, Items.BAR[6], false) -- 冰可乐稳心情
                end
                if s.p1.st.en < 18 and s.cash >= 22 then
                    Needs.BuyItem(s, Items.BAR[5], false) -- 红牛续命防过劳进诊所
                end
                if s.p1.sleeping then
                    -- wait for sleep end
                elseif not s.p1.pcOnline then
                    -- waiting for card recharge
                elseif mode == "gold_plat" then
                    s.p1.activity = "gold"
                elseif mode == "raid_offline" then
                    s.p1.raidTier = (s.cash >= 80) and 2 or 1
                    s.p1.activity = "raid"
                elseif mode == "esports_dual" then
                    if s.p1.activity ~= "boost" then
                        if slice % 12 == 1 and s.cash >= 65 then
                            s.p1.boostDispatch = s.p1.boostDispatch or {}
                            s.p1.boostDispatch.active = {
                                uid = slice, id = "star_promo", title = "急单",
                                deposit = 35, reward = 68, slices = 4, expireMin = 45,
                                expiresAt = (s.day * 1440) + s.minute + 45,
                            }
                            Work.Start(s, "boost")
                        else
                            s.p1.activity = "gold"
                        end
                    end
                elseif mode == "companion_acc" then
                    if s.p1.st.mo >= 46 and (s.cash >= 35 or (s.p1.companionFans or 0) >= 100) then
                        s.p1.activity = "companion"
                    else
                        s.p1.activity = "gold"
                    end
                end
                Needs.StepSlice(s, rng)
                Work.StepSlice(s, rng)
            end
            if s.p1.gold >= 1 then
                Market.Sell(s, (mode == "raid_offline") and "offline_after" or "plat", rng)
            end
            -- 夜间收工睡眠（经济合算选青旅¥35，否则网吧趴睡）
            if not s.p1.sleeping then
                local sleepMode = (s.cash >= 50) and "hostel" or "seat"
                Needs.Sleep(s, sleepMode, rng)
            end
            while s.p1.sleeping and (s.p1.sleepLeft or 0) > 0 do
                s.minute = (s.minute + 30) % 1440
                Needs.StepSlice(s, rng)
                Market.ProcessDuePayouts(s)
            end
        end
        s.day = 11
        s.minute = 11 * 60
        Market.ProcessDuePayouts(s)
        return State.TotalAssets(s), s.p1.clinicCount
    end

    local strats = { "gold_plat", "raid_offline", "esports_dual", "companion_acc" }
    local medians = {}
    local buckets = {}
    for idx, stName in ipairs(strats) do
        buckets[stName] = { vals = {}, clinics = 0 }
        local baseFrame = (idx - 1) * 2 + 2
        V.atFrame(baseFrame, function()
            local b = buckets[stName]
            for run = 1, 8 do
                local v, c = simStrategy(stName, 1000 + run * 37)
                V.assert(v == v and v >= 0, "模拟产生NaN或负资产")
                b.vals[#b.vals + 1] = v
                b.clinics = b.clinics + c
            end
        end)
        V.atFrame(baseFrame + 1, function()
            local b = buckets[stName]
            for run = 9, 15 do
                local v, c = simStrategy(stName, 1000 + run * 37)
                V.assert(v == v and v >= 0, "模拟产生NaN或负资产")
                b.vals[#b.vals + 1] = v
                b.clinics = b.clinics + c
            end
            table.sort(b.vals)
            medians[stName] = b.vals[8]
            print(string.format("[MonteCarlo %s] N=15 中位总资产=¥%.0f, P95=¥%.0f, 诊所=%.2f次",
                stName, b.vals[8], b.vals[15], b.clinics / 15))
        end)
    end
    V.atFrame(10, function()
        local minM, maxM = 1e9, 0
        for _, v in pairs(medians) do
            if v < minM then minM = v end
            if v > maxM then maxM = v end
        end
        V.assert(minM >= 150, string.format("玩法中位总资产过低无法生存: min=%.0f", minM))
        V.assert(maxM / math.max(1, minM) <= 3.0, string.format("玩法收益严重失衡: max/min = %.2f", maxM / math.max(1, minM)))
        print("[PASS] N=60 蒙特卡洛数值平衡达标")
    end)
end

-- 3.5) v17 闲鱼贴吧浏览器 + 仅限外设自用 + 双重行情波动 + 桌面抢修回归测试
do
    local rng = Rng.New(20261203)
    local s = State.New()
    s.cash = 2000
    s.day = 4
    s.p1.st.en = 100
    Browser.RefreshOffers(s, rng, true, false)
    local br = Browser.Ensure(s)
    V.assert(#br.offers == 12, "闲鱼应刷出12件4赛道同城二手")

    -- 1. 外设自用替换校验 vs 硬件禁止上桌校验
    local perOffer, hwOffer = nil, nil
    for _, o in ipairs(br.offers) do
        if o.isPeripheral and not perOffer then perOffer = o end
        if (not o.isPeripheral) and not hwOffer then hwOffer = o end
    end
    if not hwOffer then
        Browser.RefreshOffers(s, rng, true, false)
        for _, o in ipairs(br.offers) do
            if o.isPeripheral and not perOffer then perOffer = o end
            if (not o.isPeripheral) and not hwOffer then hwOffer = o end
        end
    end
    V.assert(perOffer ~= nil and hwOffer ~= nil, "应包含外设与硬件品类")

    local baseEff = Needs.Efficiency(s)
    V.assert(Browser.ProbeOffer(s, perOffer.uid), "盘道验机失败")
    local okBuyP, invP = Browser.BuyOffer(s, perOffer.uid)
    V.assert(okBuyP and invP, "购买外设失败")
    local okEq, eqErr = Browser.EquipPeripheral(s, invP.uid)
    V.assert(okEq and eqErr == nil, "外设装上桌失败: " .. tostring(eqErr))
    local boostedEff = Needs.Efficiency(s)
    local pb = Browser.GetPeripheralBonuses(s)
    V.assert(pb.equippedCount == 1 and boostedEff >= baseEff, "外设装上桌应提升面板效率")

    local okBuyH, invH = Browser.BuyOffer(s, hwOffer.uid)
    V.assert(okBuyH and invH, "购买硬件失败")
    local okEqH, eqHErr = Browser.EquipPeripheral(s, invH.uid)
    V.assert(not okEqH and eqHErr ~= nil, "非外设硬件竟然允许装上网吧桌!")

    -- 2. 硬件翻新 + 生成买家出价 + 成交变现
    Browser.InspectInventory(s, invH.uid)
    if invH.quality == "minor" or invH.quality == "good" then
        local preVal = invH.marketVal
        V.assert(Browser.RefurbishItem(s, invH.uid), "清灰翻新失败")
        V.assert(invH.marketVal > preVal, "清灰翻新后估价未提升")
    end
    local bids = Browser.GenerateBids(s, invH.uid, rng)
    V.assert(bids and #bids == 2, "生成闲鱼买家出价失败")
    local cashBefore = s.cash
    local okSell, profit = Browser.AcceptBid(s, invH.uid, 1)
    V.assert(okSell and s.cash > cashBefore and type(profit) == "number", "闲鱼买家成交收款失败")

    -- 3. 贴吧情报查证 + 采纳联动次日暴涨 + 6游戏双重波动
    Browser.RefreshIntel(s, rng, true)
    V.assert(#br.intel == 3, "贴吧每日应刷出3条情报")
    local mktPost = br.intel[1]
    mktPost.isTrue = true
    mktPost.targetGame = "gold"
    mktPost.dir = "up"
    V.assert(Browser.VerifyIntel(s, mktPost.id), "贴吧查证发帖记录失败")
    V.assert(Browser.AdoptIntel(s, mktPost.id), "采纳实锤情报失败")
    Market.RollDailyPrice(s, rng)
    local gBoom, _, gTier = Market.GetGameBoom(s, "gold")
    V.assert(gBoom >= 1.25 and gTier == "hot", "采纳看涨情报后次日《毒奶粉》未进入红利爆涨期: " .. tostring(gBoom))
    local heat = Market.GetGameHeatSummary(s, "gold")
    V.assert(heat and heat.combinedMul and heat.tag ~= "", "双重波动摘要计算异常")

    -- 4. 桌面轻抢修弹窗（任务管理器杀流氓进程 & 防骗弹窗）
    local alert = {
        kind = "taskmgr", title = "任务管理器", subtitle = "测试",
        procs = {
            { id = "game", name = "Game_Client.exe", cpu = 22, rogue = false },
            { id = "rogue", name = "Miner_Update.exe", cpu = 97, rogue = true },
        },
    }
    s.p1.memLoad = 60
    s.p1.hallLagActive = true
    local rTask = Browser.ResolveDeskAlert(s, alert, "rogue")
    V.assert(rTask and rTask.ok and not s.p1.hallLagActive and s.p1.memLoad < 60, "结束流氓进程未清空卡顿与内存压力")

    local scam = { kind = "scam_ad", title = "诈骗弹窗", subtitle = "高价回收" }
    local repBefore = s.p1.crew and s.p1.crew.rep or 10
    local rScam = Browser.ResolveDeskAlert(s, scam, "block")
    V.assert(rScam and rScam.ok and (s.p1.crew.rep or 0) == repBefore + 1, "识破诈骗弹窗未加口碑")

    -- 5. N=60 闲鱼精明验机+翻新倒卖投资回报率(ROI)蒙特卡洛验算
    local roiSum = 0
    for run = 1, 60 do
        local rs = State.New()
        local rRng = Rng.New(7000 + run * 19)
        rs.cash = 1500
        rs.day = 4
        rs.p1.st.en = 100
        local spent, rev = 0, 0
        for _ = 1, 3 do
            Browser.RefreshOffers(rs, rRng, true, false)
            local picked = rs.p1.browser.offers[1]
            if picked then
                Browser.ProbeOffer(rs, picked.uid)
                if picked.quality ~= "flaw" then
                    Browser.HaggleOffer(rs, picked.uid, "cut15", rRng)
                    local pay = Browser.GetOfferPayPrice(rs, picked)
                    local okB, inv = Browser.BuyOffer(rs, picked.uid)
                    if okB and inv then
                        spent = spent + pay
                        if (inv.quality == "minor" or inv.quality == "good") and rs.p1.st.en >= 3 then
                            if Browser.RefurbishItem(rs, inv.uid) then
                                spent = spent + Browser.REFURBISH_COST
                            end
                        end
                        local bds = Browser.GenerateBids(rs, inv.uid, rRng)
                        local bestIdx = (bds[2] and bds[2].price > bds[1].price) and 2 or 1
                        local got = bds[bestIdx].price
                        Browser.AcceptBid(rs, inv.uid, bestIdx)
                        rev = rev + got
                    end
                end
            end
        end
        roiSum = roiSum + ((spent > 0) and ((rev - spent) / spent) or 0)
    end
    local avgRoi = roiSum / 60
    V.assert(avgRoi >= 0.12 and avgRoi <= 0.85, string.format("闲鱼精明倒卖平均ROI越界: %.2f%%", avgRoi * 100))
    print(string.format("[PASS] v17 闲鱼外设/贴吧风向/双波动/桌面抢修通过 (N=60 精明倒卖平均ROI=+%.1f%%)", avgRoi * 100))
end

-- 3.6) v20 贴吧发帖周期引流私人老板 + 名气判定差距 + QQ多步报价谈单 + 网吧24人大扩张回归测试
do
    local sLow = State.New()
    sLow.p1.st.fm = 8
    sLow.p1.skill.gold = 10
    local cLow = PrivateBoss.CalcRollChance(sLow, "gold", "free", 0)

    local sHigh = State.New()
    sHigh.p1.st.fm = 85
    sHigh.p1.skill.gold = 30
    local cHigh = PrivateBoss.CalcRollChance(sHigh, "gold", "pinned", 0)
    V.assert(cHigh > cLow * 2.0, string.format("高名气+置顶引客率应远超低名气白帖: high=%.3f vs low=%.3f", cHigh, cLow))

    local s = State.New()
    local rng = Rng.New(20261204)
    s.cash = 500
    s.day = 3
    s.minute = 12 * 60
    s.p1.st.en = 100
    State.AddFame(s, 70) -- 名气=78

    -- 1. 贴吧发帖：创建瞬间绝不立刻出老板（必须靠后续时间周期触发）
    local okP, post = PrivateBoss.CreatePost(s, "gold", "pinned", rng)
    V.assert(okP and post and post.rollCount == 0, "贴吧发帖瞬间不应立即完成判定!")
    V.assert(#PrivateBoss.GetPendingRequests(s) == 0, "贴吧发帖瞬间不应直接触发好友申请!")

    -- 2. 周期推进时间（每 45 分钟判 1 次），直至引来至少 1 位私人老板加QQ
    local prevS = GameEngine.state
    local prevRng = GameEngine.rng
    GameEngine.state = s
    GameEngine.rng = rng
    local gotReq = false
    for step = 1, 16 do
        for _ = 1, 45 do
            s.minute = s.minute + 1
            if s.minute >= 1440 then s.minute = 0; s.day = s.day + 1 end
            PrivateBoss.TickMinute(s, rng)
        end
        if #PrivateBoss.GetPendingRequests(s) > 0 then
            gotReq = true
            break
        end
    end
    V.assert(post.rollCount >= 1 and gotReq, "推进周期后高名气贴吧招单应周期触发私人老板QQ申请")

    -- 3. 通过QQ申请 -> 接单确认 -> 高报价触发砍价或直接成交 -> 进统一OrderModal交付完单涨信任
    local reqBoss = PrivateBoss.GetPendingRequests(s)[1]
    V.assert(PrivateBoss.AcceptFriend(s, reqBoss.id), "通过私人老板QQ好友失败")
    V.assert(reqBoss.added == true and reqBoss.inquiry.stage == "ask_take", "通过后未进入问单阶段")
    V.assert(PrivateBoss.AnswerTake(s, reqBoss.id, true), "确认接单进入报价阶段失败")
    V.assert(reqBoss.inquiry.stage == "ask_price", "确认接单后未展开三档报价")

    local okQ, qRes = PrivateBoss.SubmitQuote(s, reqBoss.id, "mid", rng)
    V.assert(okQ, "公道报价提交失败")
    if qRes == "haggle" and reqBoss.inquiry.stage == "haggle" then
        local okH = PrivateBoss.ResolveHaggle(s, reqBoss.id, true, rng)
        V.assert(okH, "接受老板还价成交失败")
    end
    V.assert(reqBoss.inquiry.stage == "agreed", "谈单完成后阶段未进入 agreed")
    local cr = Crew.Ensure(s)
    local lastOrd = cr.acceptedOrders[#cr.acceptedOrders]
    V.assert(lastOrd and lastOrd.isPrivateBoss == true and lastOrd.privateBossId == reqBoss.id, "私单未进入统一订单池")

    local tBefore = reqBoss.trust or 12
    local fBefore = State.GetFame(s)
    PrivateBoss.OnOrderResolved(s, lastOrd, true, rng)
    V.assert(reqBoss.trust > tBefore and State.GetFame(s) >= fBefore + 1, "私单完单后老板信任或名气未增长")

    GameEngine.state = prevS
    GameEngine.rng = prevRng

    -- 4. 网吧人群大幅扩张校验：24 位顾客 + 初始≥16人在场 + 24人均入 Npcs.BUDDIES
    V.assert(#Crew.ROSTER == 24, "网吧顾客池应扩展至 24 人，实际=" .. tostring(#Crew.ROSTER))
    local cs = State.New()
    Crew.InitRoster(cs, rng)
    local pCnt = 0
    for _, rp in ipairs(Crew.ROSTER) do
        V.assert(Npcs.BUDDIES[rp.id] ~= nil, "顾客未同步至 Npcs.BUDDIES: " .. tostring(rp.id))
        if Crew.IsPresent(cs, rp.id) then pCnt = pCnt + 1 end
    end
    V.assert(pCnt >= 16 and pCnt <= 24, "网吧初始在场人数应大扩充(>=16)，实际=" .. tostring(pCnt))
    print(string.format("[PASS] v20 贴吧周期引私客(high=%.0f%%>low=%.0f%%)/QQ谈价/网吧%d人在场(共%d席)全部通过",
        cHigh * 100, cLow * 100, pCnt, #Crew.ROSTER))
end

-- 3.7) v21 实况去重与现金到账特效 + 小弟四维数值与体力循环 + 订单/网吧/QQ红点隔离校验
do
    local rng = Rng.New(20261205)

    -- 1. 实况事件池扩容 + 冷却与去重 + 现金到账队列
    local totalPool = 0
    for _, list in pairs(LiveEvents.POOL) do
        totalPool = totalPool + #list
    end
    V.assert(totalPool >= 26 and #(LiveEvents.POOL.gold or {}) >= 4, "实况突发事件池未按预期扩容: total=" .. tostring(totalPool))

    local s = State.New()
    s.phase = 1
    s.cash = 100
    s.p1.st.en = 80
    State.runtime.cashFxQueue = {}
    s.p1._liveEventCdSlices = 0
    local gotIds = {}
    for round = 1, 3 do
        s.p1._liveEventCdSlices = 0
        local ev = nil
        for _ = 1, 80 do
            s.p1._liveEventCdSlices = 0
            ev = LiveEvents.TryTrigger(s, "gold", rng)
            if ev then break end
        end
        V.assert(ev ~= nil, "第" .. round .. "次实况事件未能触发")
        V.assert(s.p1._liveEventCdSlices == 5, "实况事件冷却应为 5 个时间片，实际=" .. tostring(s.p1._liveEventCdSlices))
        V.assert(not gotIds[ev.id], "近3次实况事件出现重复触发: " .. tostring(ev.id))
        gotIds[ev.id] = true
    end

    -- 验证现金选择触发飞币到账特效队列
    State.runtime.cashFxQueue = {}
    local evGold = LiveEvents.POOL.gold[2] -- gold_epic: 接¥20玄学包
    local resEv = LiveEvents.ResolveChoice(s, evGold, 1)
    V.assert(resEv ~= nil and #(State.runtime.cashFxQueue or {}) >= 1, "实况现金收益未入队 CashFx 到账特效")

    -- 2. 小弟四维（专精/技术/素质/体力）与空闲恢复、泡面回体、成单扣体与口碑加成
    local cs = State.New()
    cs.phase = 1
    cs.cash = 800
    cs.day = 5
    cs.p1.talents.stats.ordersSelfDone = 8
    State.AddFame(cs, 40)
    local cr = Crew.Ensure(cs)
    Crew.InitRoster(cs, rng)
    Crew.AddCandidateTrust(cs, "ajie", 80)
    local okRec, mAjie = Crew.Recruit(cs, "ajie", "split_55")
    V.assert(okRec and mAjie ~= nil, "招募阿杰失败")
    local st = Crew.GetPersonStats(mAjie)
    V.assert(st.specScore >= 80 and st.tech >= 80 and st.quality >= 82 and st.stamina == 100,
        "小弟入队四维属性异常")

    -- 模拟打完 1 单（用极高胜率订单并固定步数推进至完成）
    local ord = {
        uid = 9001,
        gameKey = "gold",
        title = "全图疲劳代肝",
        tier = "normal",
        deposit = 10,
        bossPay = 60,
        duration = 60,
        baseWinRate = 0.99,
        diff = 0,
        status = "waiting",
        elapsed = 0,
    }
    cr.acceptedOrders[#cr.acceptedOrders + 1] = ord
    local okAssign = Crew.AssignAcceptedOrder(cs, mAjie.id, ord.uid)
    V.assert(okAssign, "转派订单给阿杰失败")

    local fameBefore = State.GetFame(cs)
    local winRng = { Next = function() return 0.01 end }
    for _ = 1, 90 do
        Crew.TickMinute(cs, winRng)
        if not mAjie.activeOrder then break end
    end
    V.assert(mAjie.activeOrder == nil, "阿杰订单未在预期分钟内完成")
    V.assert(mAjie.stamina == 84, "完单后阿杰体力应从100扣16至84，实际=" .. tostring(mAjie.stamina))
    V.assert(State.GetFame(cs) == fameBefore + 3, "高素质(>=82)小弟完单应额外+1名气(共+3)")

    -- 空闲10分钟恢复体力 (+0.10/min => +1.0)
    local stAfterDone = mAjie.stamina
    for _ = 1, 10 do
        Crew.TickMinute(cs, winRng)
    end
    V.assert(mAjie.stamina > stAfterDone, "空闲分钟推进未恢复小弟体力")

    -- 空闲送泡面回体 (+35，封顶100)
    local okCare = Crew.CareMember(cs, mAjie.id)
    V.assert(okCare and mAjie.stamina == 100, "空闲送热泡面回体未恢复到100，实际=" .. tostring(mAjie.stamina))

    -- 3. 红点严格隔离断言：pendingPayouts 不再污染「订单」红点；打开订单中心即清空未读角标
    V.assert(#(cr.pendingPayouts or {}) == 1, "应存在1条待发薪账单")
    V.assert(CrewModal.HasAlert(cs) == true, "待发薪应点亮「网吧」红点")
    V.assert(Crew.HasOrderAlert(cs) == false, "待发薪绝不能误点亮「订单」红点")

    local sRed = State.New()
    sRed.phase = 1
    sRed.cash = 300
    local prevEngS = GameEngine.state
    GameEngine.state = sRed
    Crew.Ensure(sRed)
    sRed.p1.boostDispatch = sRed.p1.boostDispatch or {}
    sRed.p1.boostDispatch.offers = {
        { uid = 777, gameKey = "gold", title = "红点测试单", tier = "normal", deposit = 10, reward = 48, slices = 2, baseWinRate = 0.85 },
    }
    V.assert(Crew.HasOrderAlert(sRed) == false, "未接的QQ派单不能污染「订单」红点")
    local okClaim = Crew.ClaimQQOrder(sRed, 777)
    V.assert(okClaim and Crew.HasOrderAlert(sRed) == true, "抢下新订单后「订单」红点应点亮")
    OrderModal.Open()
    V.assert(Crew.HasOrderAlert(sRed) == false, "打开「订单中心」后「订单」红点必须立即消掉，即使我的订单里仍有待打订单")
    V.assert(#(sRed.p1.crew.acceptedOrders or {}) == 1, "消掉红点不应误删我的订单")
    OrderModal.Close()
    GameEngine.state = prevEngS

    print("[PASS] v21 实况飞币特效 + 小弟四维体力 + 订单/网吧/QQ红点隔离校验通过")
end

-- 4) B7 自动化 UI 树几何裁剪巡检（切遍标题页/一阶段/二阶段/主要弹窗）
local function assertNoClippedLabels(root)
    local issues = {}
    local function walk(w, clipRect)
        if not w or (w.IsVisible and not w:IsVisible()) then return end
        local l = w.GetAbsoluteLayout and w:GetAbsoluteLayout() or nil
        if w.__name == "Label" or (w.GetText and w.props and w.props.text ~= nil) then
            local txt = w.GetText and w:GetText() or ""
            if txt ~= "" and l and clipRect then
                if l.x < clipRect.x - 2 or l.y < clipRect.y - 2
                    or (l.x + l.w) > (clipRect.x + clipRect.w + 2)
                    or (l.y + l.h) > (clipRect.y + clipRect.h + 2) then
                    issues[#issues + 1] = string.format("Label溢出[%s]: (%.0f,%.0f,%.0f,%.0f) > clip(%.0f,%.0f,%.0f,%.0f)",
                        txt, l.x, l.y, l.w, l.h, clipRect.x, clipRect.y, clipRect.w, clipRect.h)
                end
            end
        end
        local nextClip = clipRect
        local isScroll = (w.state and w.state.scrollY ~= nil) or w.ScrollToTop ~= nil or w.__name == "ScrollView"
        if l and w.props and w.props.overflow == "hidden" and not isScroll then
            nextClip = l
        end
        for _, ch in ipairs(w.children or {}) do
            walk(ch, nextClip)
        end
    end
    walk(root, nil)
    return issues
end

V.atFrame(12, function()
    local root = UI.GetRoot()
    V.assert(root ~= nil, "UI.GetRoot() 为空")
    local i0 = assertNoClippedLabels(root)
    V.assert(#i0 == 0, "标题页存在裁字: " .. table.concat(i0, "; "))

    GameEngine.StartNewGame("street")
    if W.SyncScreens then W.SyncScreens() end
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(16, function()
    local i1 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i1 == 0, "前台教学Step1或一阶段HUD存在裁字: " .. table.concat(i1, "; "))
    GameEngine.VerifyIdCard()
    GameEngine.RechargeCard("r50")
    GameEngine.FinishOnboardingTalk()
    if W.RefreshAllHud then W.RefreshAllHud() end
    ModalRouter.OpenBar(1)
end)

V.atFrame(20, function()
    local i2 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i2 == 0, "网格弹窗存在裁字: " .. table.concat(i2, "; "))
    ModalGrid.Close()
    GameEngine.state.phase = 2
    GameEngine.state.chapter = 5
    CafeSim.StartDay(GameEngine.state)
    if W.SyncScreens then W.SyncScreens() end
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(26, function()
    local i3 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i3 == 0, "二阶段HUD存在裁字: " .. table.concat(i3, "; "))
    SystemModals.OpenSettings()
end)

V.atFrame(32, function()
    local i4 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i4 == 0, "总设置存在裁字: " .. table.concat(i4, "; "))
    SystemModals.OpenUpdateNotes()
end)

V.atFrame(38, function()
    local i5 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i5 == 0, "更新公告存在裁字: " .. table.concat(i5, "; "))
    SystemModals.CloseAll()
    GameEngine.state.phase = 1
    GameEngine.state.chapter = 1
    GameEngine.state.p1.wallets = { gold = 6.5, raid = 9.9, private = 12.0 }
    Market.SyncGold(GameEngine.state)
    if W.SyncScreens then W.SyncScreens() end
    if W.RefreshAllHud then W.RefreshAllHud() end
    PhoneModal.Open()
end)

V.atFrame(44, function()
    local i6 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i6 == 0, "仿真手机列表存在裁字: " .. table.concat(i6, "; "))
    PhoneModal.Open("abiao")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(50, function()
    local i7 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i7 == 0, "仿真手机聊天存在裁字: " .. table.concat(i7, "; "))
    PhoneModal.Close()
    NarrativeModals.OpenNightAsk()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(56, function()
    local i8 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i8 == 0, "23点包夜弹窗存在裁字: " .. table.concat(i8, "; "))
    NarrativeModals.OpenMarket("raid")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(62, function()
    local i9 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i9 == 0, "多币种出金行情存在裁字: " .. table.concat(i9, "; "))
    NarrativeModals.Close()
    ModalRouter.OpenOut()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(68, function()
    local i10 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i10 == 0, "出门办事网格存在裁字: " .. table.concat(i10, "; "))
    ModalGrid.Close()
    NarrativeModals.OpenP1DailySummary(true)
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(74, function()
    local i11 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i11 == 0, "每日账本总结存在裁字: " .. table.concat(i11, "; "))
    NarrativeModals.OpenStatGuide()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(80, function()
    local i12 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i12 == 0, "身体状态说明弹窗存在裁字: " .. table.concat(i12, "; "))
    NarrativeModals.Close()
    SocialModal.Open()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(86, function()
    local i13 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i13 == 0, "邻桌交友弹窗存在裁字: " .. table.concat(i13, "; "))
    SocialModal.Close()
    GameEngine.state.p1.pcOnline = false
    PcDesktopModal.Open()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(92, function()
    local i14 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i14 == 0, "电脑黑屏待机上机页存在裁字: " .. table.concat(i14, "; "))
    V.assert(PcDesktopModal.GetViewMode() == "boot", "未上机时 PcDesktopModal 应处于 boot 态")
    -- 验证三档机区切换时硬件外观标识正确联动
    GameEngine.SwitchSeatDirect("esports")
    PcDesktopModal.Refresh()
    V.assert(PcDesktopModal.GetMonitorTier() == "esports", "切电竞区后显示器应切至 esports 档位")
    GameEngine.SwitchSeatDirect("booth")
    PcDesktopModal.Refresh()
    V.assert(PcDesktopModal.GetMonitorTier() == "booth", "切包厢后显示器应切至 booth 档位")
    GameEngine.SwitchSeatDirect("hall")
    GameEngine.state.p1.cardBalance = 60
    GameEngine.BootPc()
    PcDesktopModal.Open("desktop")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(98, function()
    local i15 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i15 == 0, "电脑桌面封面页存在裁字: " .. table.concat(i15, "; "))
    PcDesktopModal.OpenQQ()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(103, function()
    V.assert(PhoneModal.IsOpen() == true, "PC端企鹅QQ未联动打开统一联系人弹窗")
    local iQq = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iQq == 0, "统一企鹅QQ界面存在裁字: " .. table.concat(iQq, "; "))
    PhoneModal.Close()
    PcDesktopModal.Close()
    PhoneModal.Open("mom")
    PhoneModal.StartMomVideoCall()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(108, function()
    local i16 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i16 == 0, "视频报平安通话页存在裁字: " .. table.concat(i16, "; "))
    PhoneModal.Close()
    GameEngine.CheckFriendUnlocks(GameEngine.state)
    PhoneModal.OpenRequests()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(112, function()
    local iReq = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iReq == 0, "新的朋友申请页存在裁字: " .. table.concat(iReq, "; "))
    GameEngine.AcceptFriend("baoge")
    PhoneModal.Open("baoge")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(116, function()
    local iLoan = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iLoan == 0, "豹哥放款微信页存在裁字: " .. table.concat(iLoan, "; "))
    PhoneModal.Close()
    ConsumeModal.Start({ item = Items.BAR[1], fxCopy = Items.BAR[1].fx })
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(121, function()
    local i17 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i17 == 0, "进食进度条弹窗存在裁字: " .. table.concat(i17, "; "))
    ConsumeModal.CancelSilent()
    DialogChatModal.Open({
        name = "苏晚晴",
        role = "极速网吧前台",
        portrait = "portraits/npc_suwanqing.png",
        npcLine = Npcs.SUWANQING_CHATS[1].npcLine,
        choices = Npcs.SUWANQING_CHATS[1].choices,
    })
end)

V.atFrame(126, function()
    local i18 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#i18 == 0, "面对面聊天对话弹窗存在裁字: " .. table.concat(i18, "; "))
    DialogChatModal.Close()
    GameEngine.StartNewGame("street")
    GameEngine.VerifyIdCard()
    GameEngine.RechargeCard("r50")
    GameEngine.BootPc("hall")
    Work.OpenWindow(GameEngine.state, "gold")
    GameEngine.state.p1.deskTrash = 2
    GameEngine.state.p1.hallLagActive = true
    PcDesktopModal.Open("live")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(130, function()
    local iLive = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iLive == 0, "电脑LIVE进度条/清桌/清内存存在裁字: " .. table.concat(iLive, "; "))
    V.assert(PcDesktopModal.GetViewMode() == "live" and PcDesktopModal.GetMonitorTier() == "hall", "实况态或大厅档位状态不符")
    PcDesktopModal.Close()
    NarrativeModals.OpenOrderResult({
        kind = "boost", win = false, tier = "normal", title = "星耀晋级加急单",
        deposit = 30, reward = 0, totalReturned = 0, winPct = 90, note = "冲分未达标，所交押金已赔付不退",
    })
end)

V.atFrame(134, function()
    local iOrd = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iOrd == 0, "农药结单弹窗存在裁字: " .. table.concat(iOrd, "; "))
    NarrativeModals.OpenRestPrompt()
end)

V.atFrame(138, function()
    local iRest = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iRest == 0, "精力耗尽周期结算休息弹窗存在裁字: " .. table.concat(iRest, "; "))
    NarrativeModals.Close()
    GameEngine.state.cash = 500
    GameEngine.SpawnBoostOrder("normal", "gold")
    Crew.ClaimQQOrder(GameEngine.state)
    GameEngine.SpawnBoostOrder("whale", "boost")
    OrderModal.Open()
end)

V.atFrame(142, function()
    local iOrdTab = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iOrdTab == 0, "订单中心弹窗存在裁字: " .. table.concat(iOrdTab, "; "))
    OrderModal.Close()
    NarrativeModals.OpenStatGuide()
end)

V.atFrame(144, function()
    local iStat = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iStat == 0, "状态与名气指南弹窗存在裁字: " .. table.concat(iStat, "; "))
    NarrativeModals.Close()
    CrewModal.Open("map")
end)

V.atFrame(146, function()
    local iMap = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iMap == 0, "网吧俯视图人员弹窗存在裁字: " .. table.concat(iMap, "; "))
    local s = GameEngine.state
    s.day = 10
    s.cash = 600
    s.p1.talents.stats.ordersSelfDone = 20
    State.AddFame(s, 50)
    Crew.AddCandidateTrust(s, "ajie", 85)
    Crew.Recruit(s, "ajie", "split_55")
    Crew.AddCandidateTrust(s, "xiaoya", 85)
    Crew.Recruit(s, "xiaoya", "split_55")
    CrewModal.Open("payout")
end)

V.atFrame(148, function()
    local iRoster = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iRoster == 0, "打手·发薪四维面板存在裁字: " .. table.concat(iRoster, "; "))
    CrewModal.Open("map", "negotiate")
end)

V.atFrame(150, function()
    local iNeg = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iNeg == 0, "小弟谈分成弹窗存在裁字: " .. table.concat(iNeg, "; "))
    CrewModal.Close()
    SidePlayModal.OpenLiveEvent(LiveEvents.POOL.gold[1])
end)

V.atFrame(154, function()
    local iLiveEv = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iLiveEv == 0, "实况突发抉择弹窗存在裁字: " .. table.concat(iLiveEv, "; "))
    SidePlayModal.OpenFlipMarket()
end)

V.atFrame(158, function()
    local iFlip = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iFlip == 0, "二手捡漏弹窗存在裁字: " .. table.concat(iFlip, "; "))
    SidePlayModal.OpenTournament()
end)

V.atFrame(162, function()
    local iTourn = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iTourn == 0, "夜场水友赛弹窗存在裁字: " .. table.concat(iTourn, "; "))
    SidePlayModal.Close()
    SkillModal.Open("life")
end)

V.atFrame(166, function()
    local iSkillList = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iSkillList == 0, "技能养成列表弹窗存在裁字: " .. table.concat(iSkillList, "; "))
    SkillModal.Close()
    TaskModal.Open("daily")
end)

V.atFrame(168, function()
    local iTaskDaily = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iTaskDaily == 0, "网吧任务每日页弹窗存在裁字: " .. table.concat(iTaskDaily, "; "))
    TaskModal.Open("milestone")
end)

V.atFrame(170, function()
    local iTaskMile = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iTaskMile == 0, "网吧任务里程碑页弹窗存在裁字: " .. table.concat(iTaskMile, "; "))
    TaskModal.Close()

    -- v17 电脑双波动桌面 + 闲鱼贴吧浏览器全标签页 + 桌面抢修弹窗 B7 巡检
    GameEngine.state.cash = 1800
    GameEngine.state.day = 4
    GameEngine.state.p1.cardBalance = 80
    GameEngine.BootPc("hall")
    Work.OpenWindow(GameEngine.state, "gold")
    Browser.OnNewDay(GameEngine.state, GameEngine.rng)
    PcDesktopModal.Open("desktop")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(174, function()
    local iPcDesk = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iPcDesk == 0, "电脑双波动桌面存在裁字: " .. table.concat(iPcDesk, "; "))
    BrowserModal.Open("xianyu")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(178, function()
    local iXianyu = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iXianyu == 0, "闲鱼淘货页存在裁字: " .. table.concat(iXianyu, "; "))
    -- 实测挂机不暂停：打开闲鱼贴吧浏览器期间，后台搬砖窗口时间照常往前推进
    local s = GameEngine.state
    local minBefore = s.minute or 0
    local elBefore = (s.p1.windows and s.p1.windows[1] and s.p1.windows[1].elapsedMin) or 0
    local fakeEvt = { TimeStep = { GetFloat = function() return 0.05 end } }
    for _ = 1, 25 do
        if _G.HandleUpdate then _G.HandleUpdate("Update", fakeEvt) end
    end
    local minAfter = s.minute or 0
    local elAfter = (s.p1.windows and s.p1.windows[1] and s.p1.windows[1].elapsedMin) or 0
    V.assert(minAfter ~= minBefore or elAfter > elBefore, "打开闲鱼贴吧期间后台搬砖被意外暂停!")

    local br = Browser.Ensure(s)
    if br.offers[1] then
        Browser.BuyOffer(s, br.offers[1].uid)
    end
    if br.offers[1] and br.offers[1].isPeripheral then
        Browser.BuyOffer(s, br.offers[1].uid)
    end
    BrowserModal.Open("inv")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(182, function()
    local iInv = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iInv == 0, "我的货架页存在裁字: " .. table.concat(iInv, "; "))
    local s = GameEngine.state
    local br = Browser.Ensure(s)
    for _, inv in ipairs(br.inventory) do
        if inv.isPeripheral then
            Browser.EquipPeripheral(s, inv.uid)
            break
        end
    end
    BrowserModal.Open("tieba")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(186, function()
    local iTieba = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iTieba == 0, "贴吧情报页存在裁字: " .. table.concat(iTieba, "; "))
    BrowserModal.Open("desk")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(190, function()
    local iDesk = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iDesk == 0, "桌边外设页存在裁字: " .. table.concat(iDesk, "; "))
    -- v20 贴吧发帖招单与私人老板 QQ 报价面板 B7 巡检
    local s = GameEngine.state
    State.AddFame(s, 60)
    PrivateBoss.CreatePost(s, "gold", "pinned", GameEngine.rng)
    BrowserModal.Open("tieba")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(193, function()
    local iTbPost = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iTbPost == 0, "贴吧发帖招单页存在裁字: " .. table.concat(iTbPost, "; "))
    local s = GameEngine.state
    for _ = 1, 180 do
        s.minute = s.minute + 1
        if s.minute >= 1440 then s.minute = 0; s.day = s.day + 1 end
        PrivateBoss.TickMinute(s, GameEngine.rng)
    end
    local pend = PrivateBoss.GetPendingRequests(s)
    if #pend > 0 then
        PrivateBoss.AcceptFriend(s, pend[1].id)
        PrivateBoss.AnswerTake(s, pend[1].id, true)
        PhoneModal.Open(pend[1].id)
    else
        PhoneModal.Open(nil, "requests")
    end
    BrowserModal.Close()
end)

V.atFrame(196, function()
    local iPbChat = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iPbChat == 0, "私人老板QQ报价谈单页存在裁字: " .. table.concat(iPbChat, "; "))
    PhoneModal.Close()

    -- v22 专项测试：电脑界面底部导航常驻 + 智能手机五App切换 + QQ打手小弟分组与直接派单
    local dock = W.HudP1 and W.HudP1.GetDockOverlay and W.HudP1.GetDockOverlay()
    V.assert(dock ~= nil and PcDesktopModal.IsOpen(), "PC桌面与底栏悬浮层应同时可见")
    PhoneModal.OpenHome()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(200, function()
    local iHome = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iHome == 0, "手机主屏5-App页面存在裁字: " .. table.concat(iHome, "; "))
    V.assert(PhoneModal.GetActiveApp() == "home", "PhoneModal 应处于 home 主屏")
    -- v25 专项测试：40张美女壁纸每3天切换 + 写实手机桌面校验
    local UITheme = require("ui/UITheme")
    V.assert(UITheme.PHONE_WALLPAPER_COUNT == 40, "壁纸总数应为40张")
    V.assert(UITheme.GetPhoneWallpaperIndex(1) == 1 and UITheme.GetPhoneWallpaperIndex(3) == 1, "第1~3天应保持第1张壁纸")
    V.assert(UITheme.GetPhoneWallpaperIndex(4) == 2 and UITheme.GetPhoneWallpaperIndex(6) == 2, "第4~6天应切换第2张壁纸")
    V.assert(UITheme.GetPhoneWallpaperIndex(7) == 3, "第7天应切换第3张壁纸")
    V.assert(UITheme.GetPhoneWallpaperIndex(120) == 40 and UITheme.GetPhoneWallpaperIndex(121) == 1, "第120/121天壁纸40张循环映射错误")
    V.assert(UITheme.GetPhoneWallpaperPath(4) == "Textures/ui_hd/wallpapers/wp_02.jpg", "第4天壁纸路径拼接错误")
    local origDay = GameEngine.state.day
    GameEngine.state.day = 4
    PhoneModal.Refresh()
    V.assert(PhoneModal.GetCurrentWallpaperIndex() == 2, "切至第4天时 PhoneModal 壁纸索引未同步更新")
    GameEngine.state.day = origDay
    PhoneModal.Refresh()

    PhoneModal.OpenApp("market", "gold")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(203, function()
    local iMkt = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iMkt == 0, "手机内置行情出金App存在裁字: " .. table.concat(iMkt, "; "))
    V.assert(PhoneModal.GetActiveApp() == "market", "PhoneModal 应处于 market App")
    PhoneModal.OpenApp("ledger", true)
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(206, function()
    local iLed = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iLed == 0, "手机内置收支账本App存在裁字: " .. table.concat(iLed, "; "))
    V.assert(PhoneModal.GetActiveApp() == "ledger", "PhoneModal 应处于 ledger App")
    local s = GameEngine.state
    s.cash = math.max(s.cash or 0, 800)
    local Crew = require("phase1/Crew")
    local cr = Crew.Ensure(s)
    if #(cr.members or {}) == 0 then
        s.day = math.max(s.day or 1, 5)
        s.p1.talents = s.p1.talents or {}
        s.p1.talents.stats = s.p1.talents.stats or {}
        s.p1.talents.stats.ordersSelfDone = math.max(s.p1.talents.stats.ordersSelfDone or 0, 8)
        State.AddFame(s, 30)
        s.p1.buddies = s.p1.buddies or {}
        s.p1.buddies.ajie = { trust = 95 }
        Crew.Recruit(s, "ajie", "fair", GameEngine.rng)
    end
    local m = Crew.GetMembers(s)[1]
    V.assert(m ~= nil, "QQ打手小弟测试招募失败")
    table.insert(cr.acceptedOrders, {
        uid = "qa_qq_disp_1", gameKey = "gold", title = "深渊包天速通",
        tier = "normal", bossPay = 100, deposit = 10, duration = 60,
        baseWinRate = 0.85, diff = 0, status = "waiting",
    })
    PhoneModal.OpenApp("qq")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(209, function()
    local iQQList = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iQQList == 0, "QQ好友分组(打手小弟)列表存在裁字: " .. table.concat(iQQList, "; "))
    local Crew = require("phase1/Crew")
    local m = Crew.GetMembers(GameEngine.state)[1]
    PhoneModal.Open(m.id)
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(212, function()
    local iCrewChat = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iCrewChat == 0, "QQ打手小弟聊单与直接派单页存在裁字: " .. table.concat(iCrewChat, "; "))
    local s = GameEngine.state
    local Crew = require("phase1/Crew")
    local m = Crew.GetMembers(s)[1]
    local okDisp = Crew.AssignAcceptedOrder(s, m.id, "qa_qq_disp_1")
    V.assert(okDisp == true and m.activeOrder ~= nil, "QQ小弟直接派单失败")

    -- v23 专项测试：小弟完工发 QQ 催薪 + 亲密度达标解锁任意 NPC 加好友
    local QQBus = require("phase1/QQBus")
    local Npcs = require("config/Npcs")
    for _ = 1, 80 do
        if not m.activeOrder then break end
        Crew.TickMinute(s, GameEngine.rng)
    end
    local cr2 = Crew.Ensure(s)
    V.assert(#(cr2.pendingPayouts or {}) > 0, "小弟打单未产生待结账单据")
    V.assert(QQBus.IsCrewUnread(s, m.id) == true, "小弟完工未发送 QQ 未读催薪消息")
    PhoneModal.Open(m.id)
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(215, function()
    local iPayout = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iPayout == 0, "QQ小弟直接结账页存在裁字: " .. table.concat(iPayout, "; "))
    local s = GameEngine.state
    local Crew = require("phase1/Crew")
    local QQBus = require("phase1/QQBus")
    local Npcs = require("config/Npcs")
    local cr2 = Crew.Ensure(s)
    local po = cr2.pendingPayouts[1]
    V.assert(Crew.ResolvePayout(s, po.uid, "full") == true, "QQ内直结小弟工资失败")

    -- 任意 NPC（苏晚晴 + 网吧熟客 + 豹哥）亲密度达到 25 即可发来 QQ 好友申请
    s.p1.suwanqing.trust = 28
    s.npcs.baoge.trust = 26
    local uCnt = GameEngine.CheckFriendUnlocks(s)
    Crew.AddCandidateTrust(s, "sutang", 26)
    V.assert(uCnt >= 1 or QQBus.GetPatronState(s, "suwanqing").requestPending == true or QQBus.GetPatronState(s, "suwanqing").added == true, "亲密度>=25未触发QQ好友申请")
    V.assert(QQBus.GetPatronState(s, "suwanqing").requestPending == true or QQBus.GetPatronState(s, "suwanqing").added == true, "苏晚晴好感达标未触发QQ申请")
    V.assert(QQBus.GetPatronState(s, "sutang").requestPending == true or QQBus.GetPatronState(s, "sutang").added == true, "网吧熟客苏糖好感达标未触发QQ申请")
    V.assert(QQBus.AcceptPatronFriend(s, "suwanqing", Crew, Npcs) == true, "通过苏晚晴QQ好友申请失败")
    V.assert(QQBus.AcceptPatronFriend(s, "sutang", Crew, Npcs) == true, "通过苏糖QQ好友申请失败")
    PhoneModal.Open("suwanqing")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(218, function()
    local iPatron = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iPatron == 0, "QQ网吧熟人(苏晚晴)对话页存在裁字: " .. table.concat(iPatron, "; "))
    PhoneModal.Open(nil, "requests")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(221, function()
    local iReqs = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iReqs == 0, "QQ新朋友(含亲密度解锁申请)页存在裁字: " .. table.concat(iReqs, "; "))
    PhoneModal.Close()
    BrowserModal.OpenDeskAlert({
        kind = "taskmgr",
        title = "任务管理器 · 后台卡顿预警",
        subtitle = "有流氓进程狂吃CPU，揪出并结束它（误杀游戏扣10分）",
        rogueCpu = 96,
        procs = {
            { id = "game", name = "Game_Client.exe", desc = "当前搬砖游戏主程序", path = "C:\\Games\\DNF\\Client.exe", signer = "正版数字签名", memMb = 1120, cpu = 22, rogue = false },
            { id = "rogue", name = "Miner_Update.exe", desc = "后台偷跑挖矿弹窗进程", path = "C:\\Users\\Temp\\svch0st_miner.exe", signer = "未知来源 · 高危", memMb = 880, cpu = 96, rogue = true },
            { id = "qq", name = "QQ_2014.exe", desc = "企鹅聊天与派单客户端", path = "C:\\Program Files\\Tencent\\QQ.exe", signer = "Tencent 验证签名", memMb = 210, cpu = 4, rogue = false },
            { id = "audio", name = "Audio_Svc.exe", desc = "网抑云背景音乐服务", path = "C:\\Windows\\System32\\AudioSvc.exe", signer = "Microsoft Windows", memMb = 64, cpu = 3, rogue = false },
        },
    })
end)

V.atFrame(225, function()
    local iAlert = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iAlert == 0, "任务管理器弹窗存在裁字: " .. table.concat(iAlert, "; "))
    -- v24 专项测试：右下角真实角标弹窗 -> 打开多步交互 -> 结果回执卡
    local InteractiveAlertModal = W.InteractiveAlertModal
    local resKill = InteractiveAlertModal.ResolveAction("rogue")
    V.assert(resKill and resKill.ok == true and InteractiveAlertModal.GetStep() == "result", "任务管理器强杀毒进程未切换至结果回执页")
    InteractiveAlertModal.Close()

    local CornerPopupOverlay = W.CornerPopupOverlay
    CornerPopupOverlay.Show({
        kind = "ad",
        tag = "广告弹窗 · 限时高价",
        title = "¥3.90/万 秒收无色/摸金币！",
        sub = "【渠道直收】免手续费秒到微信，名额仅剩3位 ›",
        openLabel = "打开看看",
        closeLabel = "关闭",
        onOpen = function()
            InteractiveAlertModal.Open({
                kind = "scam_ad",
                title = "极速秒收宝 · 官方高价回收",
                subtitle = "点击一键估价，高于市场价 220% 直接兑现",
                fakeUrl = "http://vip-gold888.xyz/cash",
                step1Headline = "全场最高 ¥3.90/万 通道已开启！",
                step1Body = "系统检测到你仓库可兑换游戏币：本店承诺无视行情波动秒打款！",
                step1Btn = "立即一键高价估价 ›",
                step2Headline = "恭喜匹配「秒到通道」！需先交验资保证金",
                step2Clue = "红旗线索：地址栏显示【不安全 .xyz 域名】，底部注明「保证金不退」",
                depositFee = 18,
                realLucky = false,
            })
        end,
    })
    V.assert(CornerPopupOverlay.IsOpen() == true, "右下角弹窗未展示")
end)

V.atFrame(229, function()
    local iCorner = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iCorner == 0, "右下角角标弹窗存在裁字: " .. table.concat(iCorner, "; "))
    W.CornerPopupOverlay.OpenCurrent()
    V.assert(W.InteractiveAlertModal.IsOpen() == true and W.InteractiveAlertModal.GetStep() == 1, "点击角标打开多步广告失败")
    W.InteractiveAlertModal.AdvanceStep2()
end)

V.atFrame(233, function()
    local iScam2 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iScam2 == 0, "高仿广告第2步验资陷阱存在裁字: " .. table.concat(iScam2, "; "))
    local resBlock = W.InteractiveAlertModal.ResolveAction("block")
    V.assert(resBlock and resBlock.ok == true and W.InteractiveAlertModal.GetStep() == "result", "识破假广告未进入结果回执")
end)

V.atFrame(237, function()
    local iScamRes = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iScamRes == 0, "高仿广告结果回执卡存在裁字: " .. table.concat(iScamRes, "; "))
    W.InteractiveAlertModal.Close()

    local EventsP1 = require("config/EventsP1")
    local ev = EventsP1.LIST and EventsP1.LIST[1]
    V.assert(ev ~= nil, "EventsP1 事件池为空")
    State.runtime.activeEvent = ev
    NarrativeModals.OpenEvent(ev)
end)

V.atFrame(241, function()
    local iEv1 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iEv1 == 0, "突发事件选项页存在裁字: " .. table.concat(iEv1, "; "))
    local resEv = NarrativeModals.PickEventChoice(1)
    V.assert(resEv and resEv.ok == true and resEv.badges ~= nil, "突发事件选择未返回结果回执")
    local iEv2 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iEv2 == 0, "突发事件第2步结果回执卡存在裁字: " .. table.concat(iEv2, "; "))
    NarrativeModals.Close()
    BrowserModal.Close()
    PcDesktopModal.Close()

    -- v29 专项测试：企鹅QQ派单抢单群三档生态（秒抢肥单 / 拼手速急单 / 冷门无人抢）
    local OrderGroup = W.OrderGroup or require("phase1/OrderGroup")
    local s = GameEngine.state
    s.day = math.max(s.day or 1, 4)
    s.minute = 19 * 60 + 20
    s.cash = 900
    s.p1.boostDispatch = { active = nil, offers = {}, drySpell = false, nextSpawnAt = 999999, seq = 0 }
    s.p1.orderGroup = { messages = {}, unread = false, unreadCount = 0, lastShoutAt = -999, seq = 0, seeded = false }
    local crOg = Crew.Ensure(s)
    crOg.acceptedOrders = {}

    local oCold = GameEngine.SpawnBoostOrder("normal", "gold")
    if oCold then
        oCold.cold = true
        OrderGroup.ClassifyOrder(s, oCold, GameEngine.rng)
    end
    V.assert(oCold ~= nil and oCold.competeTier == "cold" and oCold.snatchGameAt == nil, "冷门单未正确归类为没人抢(cold)")

    local oLight = GameEngine.SpawnBoostOrder("whale", "boost")
    V.assert(oLight ~= nil and oLight.competeTier == "lightning" and (oLight.snatchRealSecLeft or 0) <= 12, "肥单未正确归类为秒抢档(lightning)")

    local oRace = GameEngine.SpawnBoostOrder("normal", "raid")
    if oRace and oRace.competeTier == "cold" then
        oRace.cold = false
        oRace.priceMul = 1.05
        OrderGroup.ClassifyOrder(s, oRace, GameEngine.rng)
    end
    V.assert(oRace ~= nil and oRace.competeTier == "race" and (oRace.snatchRealSecLeft or 0) >= 14, "常规急单未正确归类为拼手速档(race)")

    -- 推进实时计时让肥单被 NPC 抢走，验证冷门单绝不被抢
    local lightUid = oLight.uid
    for _ = 1, 60 do
        OrderGroup.TickReal(s, 0.25, true, GameEngine.rng)
    end
    local stillHasLight, stillHasCold = false, false
    for _, o in ipairs(s.p1.boostDispatch.offers or {}) do
        if o.uid == lightUid then stillHasLight = true end
        if o.uid == oCold.uid then stillHasCold = true end
    end
    V.assert(not stillHasLight, "⚡秒抢肥单倒计时耗尽后未被NPC抢走")
    V.assert(stillHasCold, "冷门无人抢单竟然被NPC抢走了!")

    -- 验证游戏分钟推进亦绝不抢走冷门单
    s.minute = s.minute + 15
    OrderGroup.TickMinute(s, GameEngine.rng)
    local coldAfterMin = false
    for _, o in ipairs(s.p1.boostDispatch.offers or {}) do
        if o.uid == oCold.uid then coldAfterMin = true end
    end
    V.assert(coldAfterMin, "冷门无人抢单在离线分钟推进后被误抢")

    -- 玩家扣1抢下冷门捡漏单 + 群里喊单冷却验证
    V.assert(Crew.ClaimQQOrder(s, oCold.uid) == true, "群内扣1接冷门单失败")
    local ogState = OrderGroup.Ensure(s)
    local hasClaimedMe = false
    for _, msg in ipairs(ogState.messages or {}) do
        if msg.kind == "order" and msg.orderUid == oCold.uid and msg.status == "claimed_me" then
            hasClaimedMe = true
        end
    end
    V.assert(hasClaimedMe, "玩家抢单后群内卡片未更新为「✓ 你已抢下」")
    V.assert(OrderGroup.ShoutInGroup(s, GameEngine.rng, GameEngine.SpawnBoostOrder) == true, "群里喊单首次应成功")
    V.assert(OrderGroup.ShoutInGroup(s, GameEngine.rng, GameEngine.SpawnBoostOrder) == false, "群里喊单60分钟内应进入冷却")

    -- 重新派发1单以检测群聊界面全控件无裁字
    GameEngine.SpawnBoostOrder("whale", "gold")
    PhoneModal.OpenGroup()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(245, function()
    local iGroup = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iGroup == 0, "企鹅QQ派单抢单群界面存在裁字: " .. table.concat(iGroup, "; "))
    PhoneModal.Close()
    GameEngine.ReturnToTitle()
    if W.SyncScreens then W.SyncScreens() end
    TitleScreen.OpenIntroStory(1)
end)

V.atFrame(250, function()
    local iIntro1 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iIntro1 == 0, "开局故事序幕第1幕存在裁字: " .. table.concat(iIntro1, "; "))
    TitleScreen.CloseIntroStory()

    -- ========================================================================
    -- B8: 弹窗防撞队列、三大新玩法全链路、技能联动与 N=60 蒙特卡洛平衡对标
    -- ========================================================================
    -- 1) CornerPopupOverlay 防撞队列与去重/冷却测试
    CornerPopupOverlay.ClearAll()
    CornerPopupOverlay.Enqueue({ kind = "event", priority = 4, dedupeKey = "ev_1", title = "低优事件" }, false)
    V.assert(CornerPopupOverlay.IsOpen() == true, "首个角标入队应立即展示")
    V.assert(CornerPopupOverlay.GetQueueSize() == 0, "展示中队列应为0")
    -- 在展示期间连续推入低优、重复、和高优角标
    CornerPopupOverlay.Enqueue({ kind = "auction", priority = 3, dedupeKey = "auc", title = "拍卖旧" }, false)
    CornerPopupOverlay.Enqueue({ kind = "auction", priority = 3, dedupeKey = "auc", title = "拍卖新" }, false)
    CornerPopupOverlay.Enqueue({ kind = "sys", priority = 1, dedupeKey = "sys_1", title = "高优系统" }, false)
    V.assert(CornerPopupOverlay.GetQueueSize() == 2, "同dedupeKey应去重合并为2条排队: " .. tostring(CornerPopupOverlay.GetQueueSize()))
    -- 关闭当前角标后应进入6秒全局冷却，冷却未完前即使Update也不应直接顶出
    CornerPopupOverlay.Dismiss(false)
    V.assert(CornerPopupOverlay.IsOpen() == false and CornerPopupOverlay.GetCooldown() > 5.0, "关闭后未进入6秒全局冷却")
    for _ = 1, 20 do CornerPopupOverlay.Update(0.1, false) end
    V.assert(CornerPopupOverlay.IsOpen() == false, "全局冷却未结束就提前抢弹!")
    -- 若处于阻塞模态 pauseSim=true，即便推进时间也不得弹出
    for _ = 1, 80 do CornerPopupOverlay.Update(0.1, true) end
    V.assert(CornerPopupOverlay.IsOpen() == false, "阻塞弹窗期间竟然弹出了角标!")
    -- 解除阻塞再推进5秒，优先级最高的 sys_1 应出队
    for _ = 1, 50 do CornerPopupOverlay.Update(0.1, false) end
    local curPop = CornerPopupOverlay.GetCurrentPayload()
    V.assert(CornerPopupOverlay.IsOpen() == true and curPop and curPop.dedupeKey == "sys_1", "冷却结束后未按最高优先级出队!")
    CornerPopupOverlay.ClearByKey("auc")
    V.assert(CornerPopupOverlay.GetQueueSize() == 0, "ClearByKey未能清理队列内待弹条目")
    CornerPopupOverlay.ClearAll()

    -- 2) 顶夜班网管 / 抢注靓号 / 拍卖倒爷 全链路 + 技能联动 + 存档往返
    local s3 = GameEngine.StartNewGame("street")
    s3.tutorialStep = 0
    s3.day = 3
    s3.minute = 21 * 60 + 30
    s3.cash = 800
    s3.p1.hasEverBooted = true
    s3.p1.st.en = 90
    s3.npcs.xiaoliu.trust = 25
    s3.p1.suwanqing.trust = 36

    -- 技能联动对比：未加点 vs 加点后概率/税率/仓位变化
    local basePay0 = NightShift.PreviewPay(s3)
    local baseProb0 = NightShift.GetChoiceWinRate(s3, NightShift.EVENTS[1].choices[1])
    local baseTax0 = Skills.AuctionTaxRate(s3)
    local _, baseCap0 = AuctionFlip.GetCapacity(s3)
    local snOffer0 = IdSniper.Ensure(s3, GameEngine.rng).offers[1]
    local snProb0 = IdSniper.CalcOfferWinRate(s3, snOffer0)

    Skills.AddPoints(s3, 25)
    V.assert(Skills.Upgrade(s3, "sweet_talk") and Skills.Upgrade(s3, "apm_master"), "技能加点失败")
    V.assert(Skills.Upgrade(s3, "market_sense") and Skills.Upgrade(s3, "frugal_living"), "经济技能加点失败")
    local basePay1 = NightShift.PreviewPay(s3)
    local baseProb1 = NightShift.GetChoiceWinRate(s3, NightShift.EVENTS[1].choices[1])
    local baseTax1 = Skills.AuctionTaxRate(s3)
    local _, baseCap1 = AuctionFlip.GetCapacity(s3)
    local snProb1 = IdSniper.CalcOfferWinRate(s3, snOffer0)
    V.assert(basePay1 > basePay0, "顶夜班底薪未与社牛/精打细算联动")
    V.assert(baseProb1 > baseProb0, "顶夜班修机胜率未与极速手速流联动")
    V.assert(baseTax1 < baseTax0 and baseCap1 > baseCap0, "拍卖税率与仓位未与盘口嗅觉/精打细算联动")
    V.assert(snProb1 > snProb0, "抢注成率未与极速手速流联动")

    -- 执行一次完整 3 轮顶夜班
    local actShift, errShift = NightShift.Start(s3, GameEngine.rng)
    V.assert(actShift ~= nil, "符合条件却无法开始顶夜班: " .. tostring(errShift))
    V.assert(s3.p1.nightPass == true and s3.p1.askedNight == true, "顶夜班未自动免包夜与防23点重复询问")
    for _ = 1, 3 do
        NightShift.ResolveRound(s3, 1, GameEngine.rng)
    end
    local cashBeforeShift = s3.cash
    local shiftSummary = NightShift.Finish(s3, function(mins) GameEngine.AdvanceMinutes(mins) end, GameEngine.rng)
    V.assert(shiftSummary and shiftSummary.cashTotal > 0 and s3.cash > cashBeforeShift, "顶夜班完结未入账")
    V.assert(s3.p1.talents.stats.nightShiftsDone >= 1, "顶夜班统计未递增")
    NightShift.ClearActive(s3)

    -- 抢注靓号：包厢光纤高于大厅 -> 侦察 -> 强抢入库 -> 养号镀金 -> 存档往返 -> 卖出
    s3.p1.seat = "hall"
    local pHall = IdSniper.CalcOfferWinRate(s3, snOffer0)
    s3.p1.seat = "booth"
    local pBooth = IdSniper.CalcOfferWinRate(s3, snOffer0)
    V.assert(pBooth > pHall, "包厢光纤未提升抢注胜率")
    V.assert(IdSniper.ProbeOffer(s3, snOffer0.uid, GameEngine.rng), "抢注侦察失败")
    snOffer0.baseProb = 1.0 -- 确定性入库验镀金与总资产守恒
    local okSn, gotSn = IdSniper.AttemptSnipe(s3, snOffer0.uid, GameEngine.rng)
    V.assert(okSn and gotSn and #s3.p1.idSniper.holdings == 1, "抢注成功未写入号库")
    local hItem = s3.p1.idSniper.holdings[1]
    local valBeforePolish = hItem.curVal
    V.assert(IdSniper.PolishAccount(s3, hItem.uid) and hItem.curVal > valBeforePolish, "养号镀金未抬升估价")
    local assetsWithHolding = State.TotalAssets(s3)
    V.assert(assetsWithHolding >= s3.cash + hItem.curVal, "TotalAssets未计入号库持仓估值")

    -- 拍卖倒爷 + 贴吧联动实锤 + 买入/卖出
    local au = AuctionFlip.Ensure(s3, GameEngine.rng)
    local hitHints = AuctionFlip.ApplyTiebaHint(s3, "gold", "up")
    V.assert(hitHints >= 1 and au.rumors.mat_protect and au.rumors.mat_protect.verifiedBy == "tieba", "贴吧情报未联动至拍卖行实锤")
    local okBuyMat = AuctionFlip.Buy(s3, "mat_protect", 4, GameEngine.rng)
    V.assert(okBuyMat, "拍卖行买入材料失败")
    local heldQty = AuctionFlip.GetHolding(s3, "mat_protect")
    V.assert(heldQty == 4, "拍卖行持仓数量不符: " .. tostring(heldQty))

    -- 存档 JSON 往返验证
    local rawSer = State.Serialize(s3)
    local mig = State.Deserialize(cjson.decode(cjson.encode(rawSer)))
    V.assert(mig.p1.nightShift.totalDone == s3.p1.nightShift.totalDone, "夜班记录存档往返丢失")
    V.assert(#mig.p1.idSniper.holdings == 1, "抢注号库存档往返丢失")
    V.assert(mig.p1.auction.holdings.mat_protect.qty == 4, "拍卖持仓存档往返丢失")

    V.assert(AuctionFlip.Sell(s3, "mat_protect", "all", GameEngine.rng), "拍卖行全清失败")
    V.assert(IdSniper.SellHolding(s3, hItem.uid, GameEngine.rng), "号库卖出失败")

    -- 3) N=60 蒙特卡洛数值平衡对标（验证不一边倒碾压、无0风险套利）
    local mcRng = Rng.New(888777)
    local shiftProfits, sniperProfits, sniperLosses = {}, {}, 0
    local auctionProfits, auctionLosses = {}, 0

    for i = 1, 60 do
        local simS = State.New(Origins.Get("street"))
        simS.day = 3; simS.minute = 21 * 60 + 15; simS.cash = 1000; simS.p1.st.en = 95
        simS.npcs.xiaoliu.trust = 25
        simS.p1.suwanqing.trust = 36
        NightShift.Start(simS, mcRng)
        for _ = 1, 3 do NightShift.ResolveRound(simS, 1, mcRng) end
        local sm = NightShift.Finish(simS, nil, mcRng)
        shiftProfits[i] = sm.cashTotal or 0

        -- 抢注1单并持有2天后卖出（含失败沉没成本）
        local snSim = State.New(Origins.Get("street"))
        snSim.day = 2; snSim.cash = 500; snSim.p1.st.en = 90
        local offs = IdSniper.Ensure(snSim, mcRng).offers
        local pick = offs[((i - 1) % #offs) + 1]
        local c0 = snSim.cash
        IdSniper.AttemptSnipe(snSim, pick.uid, mcRng)
        if #snSim.p1.idSniper.holdings > 0 then
            IdSniper.OnNewDay(snSim, mcRng)
            IdSniper.OnNewDay(snSim, mcRng)
            IdSniper.SellHolding(snSim, snSim.p1.idSniper.holdings[1].uid, mcRng)
        end
        local sp = snSim.cash - c0
        sniperProfits[i] = sp
        if sp < 0 then sniperLosses = sniperLosses + 1 end

        -- 拍卖行模拟：跟随风声买入5件等一次版本结算后清仓
        local auSim = State.New(Origins.Get("street"))
        auSim.day = 2; auSim.cash = 1500
        local auData = AuctionFlip.Ensure(auSim, mcRng)
        local targetId = "mat_protect"
        for k, _ in pairs(auData.rumors or {}) do targetId = k; break end
        local ac0 = auSim.cash
        AuctionFlip.Buy(auSim, targetId, 5, mcRng)
        auSim.day = auData.nextPatchDay
        auSim.minute = 8 * 60
        AuctionFlip.TickSlot(auSim, mcRng)
        AuctionFlip.Sell(auSim, targetId, "all", mcRng)
        local ap = auSim.cash - ac0
        auctionProfits[i] = ap
        if ap < 0 then auctionLosses = auctionLosses + 1 end
    end

    local function avgArr(arr)
        local sum = 0
        for _, v in ipairs(arr) do sum = sum + v end
        return sum / math.max(1, #arr)
    end
    local avgShift = avgArr(shiftProfits)
    local avgSniper = avgArr(sniperProfits)
    local avgAuction = avgArr(auctionProfits)
    print(string.format("[MC N=60] 夜班均赚¥%.1f(约¥%.1f/h) | 抢注均赚¥%.1f(亏率%.0f%%) | 拍卖5件均赚¥%.1f(亏率%.0f%%)",
        avgShift, avgShift / 5.0, avgSniper, sniperLosses / 60 * 100, avgAuction, auctionLosses / 60 * 100))
    V.assert(avgShift >= 75 and avgShift <= 185, "夜班5h收益偏离合理区间: " .. tostring(avgShift))
    V.assert(sniperLosses >= 4, "抢注竟然毫无亏损风险!")
    V.assert(auctionLosses >= 3, "拍卖倒爷盲买竟然毫无亏损风险!")
    print("[PASS] B8 新玩法全链路 + 防撞队列 + 技能联动 + N=60平衡验证通过")

    -- 准备进入实机 UI 打开与几何巡检（重切为游玩模式）
    local sUi = GameEngine.StartNewGame("street")
    sUi.tutorialStep = 0
    sUi.day = 3
    sUi.minute = 22 * 60
    sUi.cash = 888
    sUi.p1.hasEverBooted = true
    sUi.p1.st.en = 90
    sUi.npcs.xiaoliu.trust = 25
    sUi.p1.suwanqing.trust = 36
    IdSniper.Ensure(sUi, GameEngine.rng)
    AuctionFlip.Ensure(sUi, GameEngine.rng)
    if W.SyncScreens then W.SyncScreens() end
    ReceptionModal.OpenNightShiftEntry()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(254, function()
    local iRec = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iRec == 0, "前台第4栏(晚晴/顶班)存在裁字: " .. table.concat(iRec, "; "))
    ReceptionModal.Close()
    NightShiftModal.Open()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(258, function()
    local iNs = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iNs == 0, "顶夜班网管弹窗存在裁字: " .. table.concat(iNs, "; "))
    NightShiftModal.Close()
    PhoneModal.OpenHome()
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(262, function()
    local iHome = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iHome == 0, "手机主屏4App桌面存在裁字: " .. table.concat(iHome, "; "))
    PhoneModal.OpenApp("sniper")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(266, function()
    local iSn = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iSn == 0, "手机「抢注靓号」App存在裁字: " .. table.concat(iSn, "; "))
    PhoneModal.OpenApp("auction")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(270, function()
    local iAu = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iAu == 0, "手机「拍卖倒爷」App存在裁字: " .. table.concat(iAu, "; "))
    PhoneModal.Close()
    CrewModal.Open("studio")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(274, function()
    local iStu = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iStu == 0, "网吧「包厢工作室」页签存在裁字: " .. table.concat(iStu, "; "))
    CrewModal.Close()
    PhoneModal.OpenApp("xianyu", "gacha")
    if W.RefreshAllHud then W.RefreshAllHud() end
end)

V.atFrame(278, function()
    local iXg = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iXg == 0, "闲鱼「盲盒/修」分类页面存在裁字: " .. table.concat(iXg, "; "))
    PhoneModal.Close()

    -- B10) v39 六项体验优化自动化断言
    -- 1. 更新公告极简字数检验
    local Notes = require("data/UpdateNotes")
    V.assert(#Notes.entries >= 10, "历史更新公告期数不应丢失")
    for _, ent in ipairs(Notes.entries) do
        for _, itemTxt in ipairs(ent.items or {}) do
            local charLen = utf8.len(itemTxt) or #itemTxt
            V.assert(charLen <= 30, string.format("更新公告条目过长(%d字): %s", charLen, itemTxt))
        end
    end

    -- 2. 右下角弹窗与随机事件白名单情景断言
    local isAllowed = W.IsCornerPopupAllowed
    V.assert(type(isAllowed) == "function", "缺少 IsCornerPopupAllowed 白名单接口")
    V.assert(isAllowed() == true, "外主界面应允许右下角随机事件弹出")

    PcDesktopModal.Open("desktop")
    V.assert(isAllowed() == true, "电脑挂机界面应允许右下角随机事件弹出")
    PcDesktopModal.Close()

    PhoneModal.OpenHome()
    V.assert(isAllowed() == false, "浏览手机界面时严禁弹出右下角随机事件")
    local qBlocked = CornerPopupOverlay.Enqueue({ kind = "event", dedupeKey = "qa_block", title = "测试抑制", sub = "应挂起" }, not isAllowed())
    V.assert(qBlocked == true and CornerPopupOverlay.IsOpen() == false and CornerPopupOverlay.GetQueueSize() >= 1, "手机界面下角标必须入队挂起而非立刻展示")
    PhoneModal.Close()

    SkillModal.Open("life")
    V.assert(isAllowed() == false, "浏览技能界面时严禁弹出右下角随机事件")
    SkillModal.Close()

    ReceptionModal.Open(1)
    V.assert(isAllowed() == false, "浏览前台界面时严禁弹出右下角随机事件")
    ReceptionModal.Close()

    BrowserModal.Open("xianyu")
    V.assert(isAllowed() == false, "浏览闲鱼/贴吧界面时严禁弹出右下角随机事件")
    BrowserModal.Close()

    -- 当玩家回到外主界面并推进帧时，挂起的角标可以恢复弹出
    V.assert(isAllowed() == true, "关掉非白名单页面回到主界面后应允许恢复")
    CornerPopupOverlay.ClearAll()

    -- 3. 订单移入手机 App 断言
    OrderModal.Open()
    V.assert(PhoneModal.IsOpen() and PhoneModal.GetActiveApp() == "orders", "打开订单中心应统一进入手机「订单中心」App")
    local sNow = GameEngine.state
    if sNow then
        sNow.p1.crew = sNow.p1.crew or {}
        sNow.p1.crew.unreadOrder = true
        V.assert(PhoneModal.HasAnyAppAlert(sNow) == true, "手机总红点应包含未读新订单提醒")
        sNow.p1.crew.unreadOrder = false
    end
end)

V.atFrame(274, function()
    local iOrdInPhone = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iOrdInPhone == 0, "手机内置「订单中心」App存在裁字: " .. table.concat(iOrdInPhone, "; "))
    PhoneModal.Close()

    -- 4. 设置页取消震动 + 重置游戏两次红色警告确认与清空存档校验
    SystemModals.OpenSettings()
end)

V.atFrame(278, function()
    local iSet = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iSet == 0, "新版总设置弹窗存在裁字: " .. table.concat(iSet, "; "))

    local wiped = false
    SystemModals.OpenDoubleResetConfirm({
        onConfirm = function()
            SaveService.ResetAllSaves()
            wiped = true
        end,
    })
    V.assert(SystemModals.IsResetConfirmOpen() == true and SystemModals.GetResetConfirmStep() == 1, "首次应处于第1次红色警告确认(1/2)")
    -- 验证第1步确认进入第2步，绝不跳过第2次红字警告直接清档
    SystemModals.ConfirmResetStep()
    V.assert(wiped == false and SystemModals.IsResetConfirmOpen() == true and SystemModals.GetResetConfirmStep() == 2, "点1次确认后必须进入第2次最终红色警告(2/2)")
end)

V.atFrame(282, function()
    local iWarn2 = assertNoClippedLabels(UI.GetRoot())
    V.assert(#iWarn2 == 0, "第2次红色警告确认弹窗存在裁字: " .. table.concat(iWarn2, "; "))
    SystemModals.CloseResetConfirm()
    V.assert(SystemModals.IsResetConfirmOpen() == false and SystemModals.GetResetConfirmStep() == 0, "取消后应安全关闭")

    -- 验证 ResetAllSaves 真能清干净本地存档并保留 prefs
    local memFs = {}
    SaveService.SetMocks({
        read = function(p) return memFs[p] end,
        write = function(p, c) memFs[p] = c; return true end,
        delete = function(p) memFs[p] = nil; return true end,
    }, nil)
    SaveService.prefs.bgmOn = false
    SaveService.SaveLocal(GameEngine.state)
    V.assert(SaveService.PeekLocal() ~= nil, "保存后应读到本地存档")
    SaveService.ResetAllSaves()
    V.assert(SaveService.PeekLocal() == nil and SaveService.status.hasLocalSave == false, "ResetAllSaves 应彻底清空本地存档")
    V.assert(SaveService.prefs.bgmOn == false, "ResetAllSaves 应保留独立 prefs 偏好设置")

    SystemModals.CloseAll()
    SaveService.SetMocks(nil, nil)
    print("[PASS] B10 v39 六项优化全量校验通过")

    -- B11) 强迫症友好红点严格审查：可选玩法绝不亮红点，真实待办点开即消
    local redS = GameEngine.StartNewGame("street")
    V.assert(PhoneModal.HasAlert(redS) == false and PhoneModal.HasAnyAppAlert(redS) == false, "新档开局绝不能有任何初始假红点")
    V.assert(Skills.HasNavAlert(redS) == false, "新档无技能点与成就奖励时不该亮技能红点")
    V.assert(CrewModal.HasAlert(redS) == false, "新档无待结薪订单时不该亮网吧红点")

    -- 1. 刷出闲鱼/贴吧/抢注新榜/空仓拍卖更新/QQ派单群可选单：一律保持 0 红点
    Browser.RefreshOffers(redS, GameEngine.rng, true, false)
    Browser.RefreshIntel(redS, GameEngine.rng, true)
    IdSniper.RefreshDaily(redS, GameEngine.rng, true)
    local auR = AuctionFlip.Ensure(redS, GameEngine.rng)
    redS.day = auR.nextPatchDay
    AuctionFlip.TickSlot(redS, GameEngine.rng) -- 空仓更新不该亮红点
    GameEngine.SpawnBoostOrder("normal", "boost") -- 群里可选抢单不该亮红点
    V.assert(Browser.HasUnread(redS) == false, "闲鱼/贴吧自由刷新不应亮红点")
    V.assert(redS.p1.idSniper.unread == false, "抢注靓号自由刷榜不应亮红点")
    V.assert(AuctionFlip.HasAlert(redS) == false, "拍卖空仓版本更新不应亮红点")
    V.assert(PhoneModal.HasAnyAppAlert(redS) == false, "可选自由玩法刷出后手机总红点仍必须为 false")

    -- 2. 触发未添加核心NPC(强哥)好友申请 -> 亮红点 -> 通过后立即清零
    redS.npcs.qiangge.requestPending = true
    V.assert(PhoneModal.HasAlert(redS) == true and PhoneModal.HasAnyAppAlert(redS) == true, "有真实好友申请时QQ与手机红点应点亮")
    GameEngine.AcceptFriend("qiangge")
    V.assert(PhoneModal.HasAlert(redS) == false and PhoneModal.HasAnyAppAlert(redS) == false, "通过好友申请后应立即消零红点")

    -- 3. 贴吧私客通过并进入问单期：有未读消息时亮红点，打开查看后即使暂不接单也立即消零红点
    PrivateBoss.CreatePost(redS, "gold", "free", GameEngine.rng)
    local pb = PrivateBoss.Ensure(redS)
    local testBoss = pb.bosses and pb.bosses[1]
    if testBoss then
        testBoss.requestPending = true
        V.assert(PrivateBoss.HasAlert(redS) == true and PhoneModal.HasAlert(redS) == true, "贴吧私客申请应点亮QQ红点")
        PrivateBoss.AcceptFriend(redS, testBoss.id)
        V.assert(PrivateBoss.HasAlert(redS) == true, "私客刚发来首句消息(unread=true)时应亮红点")
        testBoss.unread = false
        V.assert(PrivateBoss.HasAlert(redS) == false and PhoneModal.HasAlert(redS) == false, "打开看过私客消息后即使暂不接单，红点也必须立即消失")
    end

    -- 4. 拍卖行真实持仓遇版本更新(08:00开盘更新) -> 亮红点 -> 点进拍卖行标已读后立即消零
    redS.cash = 1000
    AuctionFlip.Buy(redS, "mat_protect", 2, GameEngine.rng)
    redS.day = AuctionFlip.Ensure(redS, GameEngine.rng).nextPatchDay
    redS.minute = 8 * 60
    AuctionFlip.TickSlot(redS, GameEngine.rng)
    V.assert(AuctionFlip.HasAlert(redS) == true and PhoneModal.HasAnyAppAlert(redS) == true, "持仓遇版本大更新应点亮拍卖倒爷红点")
    redS.p1.auction.unread = false
    V.assert(AuctionFlip.HasAlert(redS) == false and PhoneModal.HasAnyAppAlert(redS) == false, "打开拍卖行后红点应立即消零")

    -- 5. 抢下新单 -> 订单红点亮 -> 进手机订单中心立即消零
    Crew.ClaimQQOrder(redS)
    V.assert(Crew.HasOrderAlert(redS) == true and PhoneModal.HasAnyAppAlert(redS) == true, "抢下新订单后应点亮手机与订单红点")
    PhoneModal.OpenApp("orders")
    V.assert(Crew.HasOrderAlert(redS) == false and PhoneModal.HasAnyAppAlert(redS) == false, "进入手机订单中心后订单与手机红点应立即消零")
    PhoneModal.Close()

    print("[PASS] B11 强迫症友好红点严格审查全部通过")
end)

-- 12) 五大激励广告占位点 + 大佬庆功红包群全链路验证
do
    local AdService = W.AdService or require("core/AdService")
    local RedPacketGroup = W.RedPacketGroup or require("phase1/RedPacketGroup")
    local OrderGroup = require("phase1/OrderGroup")

    local s = GameEngine.StartNewGame("street")
    GameEngine.VerifyIdCard()
    GameEngine.RechargeCard("r50")
    GameEngine.FinishOnboardingTalk()
    GameEngine.BootPc()
    s.cash = 1000
    s.p1.cardBalance = 500
    AdService.SetMockAutoComplete(true)

    -- 1. 广告点1：5天不掉饱腹/心情/卫生
    local fu0, mo0, hy0 = 62, 66, 70
    s.p1.st.fu, s.p1.st.mo, s.p1.st.hy, s.p1.st.en = fu0, mo0, hy0, 90
    local fired1 = false
    AdService.ShowRewardAd("need_freeze", nil, function()
        GameEngine.ActivateNeedFreezeAd()
        fired1 = true
    end)
    V.assert(fired1 and State.EnsureAdBuffs(s).needFreezeDays == 5, "护体广告激活失败")
    Needs.ApplyFx(s, { fu = -15, mo = -12, hy = -10, en = -5 })
    Needs.StepSlice(s, GameEngine.rng)
    V.assert(s.p1.st.fu == fu0 and s.p1.st.mo == mo0 and s.p1.st.hy == hy0, "5天护体期不应扣饱腹/心情/卫生")
    V.assert(s.p1.st.en < 90, "5天护体期精力仍应正常消耗")

    -- 2. 广告点2：大佬爆神装发红包雨 + 抢红包(¥5-100) + 手气最佳 + 精力周期结束解散
    local inv = RedPacketGroup.TriggerInvite(s, GameEngine.rng, 1)
    V.assert(inv ~= nil and State.runtime.pendingRedPacketInvite ~= nil, "大佬爆装邀请未生成")
    State.runtime.pendingRedPacketInvite = nil
    AdService.ShowRewardAd("redpacket_group", nil, function()
        RedPacketGroup.JoinAfterAd(s, GameEngine.rng)
    end)
    local rp = RedPacketGroup.Ensure(s)
    V.assert(rp.status == "active" and rp.totalRounds >= 10 and rp.totalRounds <= 20, "进群后轮数应在10-20之间")
    V.assert(#rp.packets >= 1, "进群首轮应立即发包")
    local pkt1 = rp.packets[1]
    local cashBefore = s.cash
    local claimRes = RedPacketGroup.ClaimPacket(s, pkt1.id, GameEngine.rng)
    V.assert(claimRes.ok and claimRes.amount >= 5 and claimRes.amount <= 100, "抢红包金额应在5-100元")
    V.assert(s.cash == cashBefore + claimRes.amount, "抢到红包后应立即存入随身现金")
    V.assert(pkt1.luckiestName ~= "" and pkt1.luckiestAmount > 0, "抢包后应算出手气最佳与总金额")
    -- 不在群里发第2轮应推送右下角提醒
    local pkt2 = RedPacketGroup.DropPacket(s, GameEngine.rng, true)
    V.assert(pkt2 ~= nil and State.runtime.pendingRedPacketDrop ~= nil, "群外应推送红包右下角弹窗提醒")
    State.runtime.pendingRedPacketDrop = nil
    RedPacketGroup.SendThanks(s, GameEngine.rng)
    -- 周期结束睡醒：群自动解散且熄灭红点
    local oldCycle = State.EnsureAdBuffs(s).energyCycleId
    RedPacketGroup.OnEnergyCycleEnd(s)
    V.assert(rp.status == "dissolved" and RedPacketGroup.HasAlert(s) == false, "下个精力周期开始后群聊应显示已解散")
    V.assert(State.EnsureAdBuffs(s).energyCycleId == oldCycle + 1, "精力周期序号应递增")

    -- 4. 广告点4：每日总结加班费 (固定50%, 日限1次)
    local cashPreBonus = s.cash
    local bonusRes = nil
    AdService.ShowRewardAd("daily_bonus", nil, function()
        bonusRes = GameEngine.ClaimDailySummaryAdBonus(s.day, 200)
    end)
    V.assert(bonusRes and bonusRes.ok and bonusRes.pct == 50 and bonusRes.amount == 100, "每日总结加班费应固定发 50% (¥100)")
    V.assert(s.cash == cashPreBonus + bonusRes.amount, "每日总结红包未入账")
    local dupRes = GameEngine.ClaimDailySummaryAdBonus(s.day, 200)
    V.assert(dupRes and dupRes.ok == false, "同一天总结红包不应重复领取")

    -- 5. 广告点5：飞姐青睐5天优先私发好单 + 接不了转群里
    AdService.ShowRewardAd("feijie_favor", nil, function() GameEngine.ActivateFeijieFavorAd() end)
    V.assert(State.EnsureAdBuffs(s).feijieFavorDays == 5, "飞姐青睐5天激活失败")
    s.p1.boostDispatch = { active = nil, offers = {}, drySpell = false, nextSpawnAt = 999999, seq = 0 }
    local favOrd = GameEngine.SpawnBoostOrder("whale", "boost")
    V.assert(favOrd and favOrd.privateToPlayer == true and State.runtime.pendingFeijiePrivNotice ~= nil, "飞姐青睐期大单应优先私发玩家")
    State.runtime.pendingFeijiePrivNotice = nil
    local ogBefore = #(OrderGroup.EnsureSeeded(s).messages or {})
    local passed = GameEngine.PassFeijiePrivateOrder(favOrd.uid)
    V.assert(passed and favOrd.privateToPlayer == false, "接不了转群应释放privateToPlayer并转入派单群")
    V.assert(#(OrderGroup.EnsureSeeded(s).messages or {}) > ogBefore, "转群后应在派单群发出订单消息")

    AdService.SetMockAutoComplete(false)
    print("[PASS] B12 五大激励广告占位点与大佬红包群全链路验证通过")
end

-- 13) v48 修复红包群缺图迁移 + 局内实况池扩充与人类注意力节奏 + 多开合计校验
do
    local LiveEvents = require("phase1/LiveEvents")
    local RedPacketGroup = W.RedPacketGroup or require("phase1/RedPacketGroup")

    -- 1. RedPacketGroup 头像迁移校验
    local migS = GameEngine.StartNewGame("street")
    local rp = RedPacketGroup.Ensure(migS)
    rp.bossAvatar = "Textures/ui_hd/portraits/boss_private_01.png"
    rp.messages = { { kind = "text", avatar = "Textures/ui_hd/portraits/boss_private_02.png", text = "hi" } }
    rp.packets = { { id = 1, bossAvatar = "Textures/ui_hd/portraits/boss_private_01.png" } }
    local fixed = RedPacketGroup.Ensure(migS)
    V.assert(fixed.bossAvatar == "Textures/ui_hd/portraits/boss_01.png", "旧存档 boss_private_01 应自动迁移至 boss_01")
    V.assert(fixed.messages[1].avatar == "Textures/ui_hd/portraits/boss_02.png", "消息头像 boss_private_02 应自动迁移至 boss_02")
    V.assert(fixed.packets[1].bossAvatar == "Textures/ui_hd/portraits/boss_01.png", "红包条目头像应自动迁移至 boss_01")
    for bossIdx = 1, 5 do
        local inv = RedPacketGroup.TriggerInvite(migS, GameEngine.rng, bossIdx)
        V.assert(inv and not tostring(inv.bossAvatar):find("boss_private_", 1, true), "BOSS_POOL 不得再含 boss_private 缺失路径")
    end
    State.runtime.pendingRedPacketInvite = nil

    -- 2. LiveEvents 100+ 池容量与 14 连抽 0 重复校验
    local totalEv = 0
    for _, gk in ipairs({ "gold", "raid", "boost", "companion", "private", "account" }) do
        local pool = LiveEvents.POOL[gk]
        V.assert(pool and #pool >= 16, gk .. " 实况事件池不足 16 条")
        totalEv = totalEv + #pool
    end
    V.assert(totalEv >= 100, "局内实况事件总池应 >= 100 条")

    local drawS = GameEngine.StartNewGame("street")
    local seen = {}
    for i = 1, 14 do
        local ev = LiveEvents.DrawEvent(drawS, "gold", GameEngine.rng)
        V.assert(ev ~= nil and ev.id ~= nil, "DrawEvent 不应为空")
        V.assert(not seen[ev.id], "连续 14 次抽取毒奶粉实况事件不应重复: " .. tostring(ev.id))
        seen[ev.id] = true
    end

    -- 3. 刚开机留白 + 注意力节奏调度校验 (Day 1 18:00->23:00)
    local rhyS = GameEngine.StartNewGame("street")
    GameEngine.VerifyIdCard()
    GameEngine.RechargeCard("r50")
    GameEngine.FinishOnboardingTalk()
    rhyS.cash = 500
    rhyS.p1.cardBalance = 500
    GameEngine.BootPc()
    Work.OpenWindow(rhyS, "gold")
    local earlyTriggered = 0
    for _ = 1, 30 do
        GameEngine.AdvanceMinutes(1, true)
        if State.runtime.pendingLiveEvent then
            earlyTriggered = earlyTriggered + 1
            State.runtime.pendingLiveEvent = nil
        end
    end
    V.assert(earlyTriggered == 0, "刚开机前30游戏分钟第一波观察期内不应立刻弹窗")

    local day1Count = 0
    for _ = 1, 270 do
        GameEngine.AdvanceMinutes(1, true)
        if State.runtime.pendingLiveEvent then
            day1Count = day1Count + 1
            State.runtime.pendingLiveEvent = nil
        end
        if State.runtime.pendingDeskAlert then
            State.runtime.pendingDeskAlert = nil
        end
    end
    V.assert(day1Count >= 1 and day1Count <= 3, "Day1 18:00-23:00 拉长间隔后应自然触发 1-3 次实况弹窗，实得 " .. tostring(day1Count))

    -- 4. 三开毒奶粉总产出等于三个窗口 sessionGold 之和
    local mwS = GameEngine.StartNewGame("street")
    GameEngine.VerifyIdCard()
    GameEngine.RechargeCard("r50")
    GameEngine.FinishOnboardingTalk()
    mwS.cash = 500
    mwS.p1.cardBalance = 500
    mwS.p1.st.en = 100; mwS.p1.st.fu = 100; mwS.p1.st.he = 100; mwS.p1.st.mo = 100
    GameEngine.BootPc()
    Work.OpenWindow(mwS, "gold")
    Work.OpenWindow(mwS, "gold")
    Work.OpenWindow(mwS, "gold")
    V.assert(#mwS.p1.windows == 3, "大厅应支持3开毒奶粉")
    for _ = 1, 4 do
        Work.StepSlice(mwS, GameEngine.rng, false)
    end
    local sumWinGold = 0
    for _, w in ipairs(mwS.p1.windows) do
        sumWinGold = sumWinGold + (w.sessionGold or 0)
    end
    V.assert(sumWinGold > 0, "3开毒奶粉满轮后窗口累计金币应 > 0")

    print("[PASS] B13 v48 红包缺图迁移 + 102实况事件节奏 + 三开合计验证通过")
end

-- 14) v49 6款核心搬砖游戏无脑高波动盲盒手操回路全链路验证
do
    local MiniPlayEngine = W.MiniPlayEngine or require("phase1/MiniPlayEngine")
    local s = GameEngine.StartNewGame("street")
    GameEngine.VerifyIdCard()
    GameEngine.RechargeCard("r50")
    GameEngine.FinishOnboardingTalk()
    s.cash = 1000
    s.p1.cardBalance = 500
    s.p1.st.en = 100; s.p1.st.fu = 100; s.p1.st.he = 100; s.p1.st.mo = 100
    GameEngine.BootPc()

    -- 1. 波动梯度检查：red / gray >= 40x，5阶梯严格递增
    local tm = MiniPlayEngine.TIER_META
    V.assert(tm.red.mulMin > tm.gold.mulMax and tm.gold.mulMin > tm.purple.mulMax
        and tm.purple.mulMin > tm.blue.mulMax and tm.blue.mulMin > tm.gray.mulMax,
        "盲盒5档倍率必须严格递进")
    V.assert((tm.red.mulMax / tm.gray.mulMin) >= 40, "盲盒高低极差应 >= 40倍，制造剧烈波动爽感")

    -- 2. 八宝粥(raid) 3x2 格盘开箱 -> 5秒读条 -> 读条期间锁定 -> 完条解锁 -> 6格开满自动换房
    Work.OpenWindow(s, "raid")
    local raidSess = MiniPlayEngine.CreateSession("raid", GameEngine.rng)
    V.assert(raidSess.mode == "grid" and #raidSess.slots == 6, "八宝粥应为6格格盘")
    local wBefore = Market.GetWallet(s, "raid")
    local ok1, kind1, drop1 = MiniPlayEngine.TapTarget(s, raidSess, 1, GameEngine.rng)
    V.assert(ok1 and kind1 == "revealed" and drop1 and drop1.amount > 0, "开箱1号格应直接爆出盲盒收益")
    V.assert(raidSess.phase == "cooldown" and math.abs(raidSess.cooldownLeft - 5.0) < 0.01, "开箱后应进入5秒读条")
    V.assert(Market.GetWallet(s, "raid") > wBefore, "开箱收益应真实入账摸金币仓库")
    local okBlocked, blkReason = MiniPlayEngine.TapTarget(s, raidSess, 2, GameEngine.rng)
    V.assert(okBlocked == false and blkReason == "cooldown", "5秒读条期间不可连点下个箱子")
    MiniPlayEngine.Tick(raidSess, 5.05, GameEngine.rng)
    V.assert(raidSess.phase == "ready", "读条满5秒后应回到ready状态")
    for idx = 2, 6 do
        MiniPlayEngine.TapTarget(s, raidSess, idx, GameEngine.rng)
        MiniPlayEngine.Tick(raidSess, 5.05, GameEngine.rng)
    end
    V.assert(raidSess.roomNum == 2, "6个箱子全开完读条后应自动切换第2轮新房间")
    for _, sl in ipairs(raidSess.slots) do
        V.assert(sl.opened == false, "新房间应全部重置为未开箱")
    end

    -- 3. 毒奶粉(gold) 残血BOSS连点4下斩杀 -> 5秒读条 -> 入账gold
    s.p1.windows = {}
    Work.OpenWindow(s, "gold")
    local goldSess = MiniPlayEngine.CreateSession("gold", GameEngine.rng)
    local goldBefore = Market.GetWallet(s, "gold")
    for t = 1, 3 do
        local okH, kH = MiniPlayEngine.TapTarget(s, goldSess, nil, GameEngine.rng)
        V.assert(okH and kH == "hit" and goldSess.phase == "ready", "前3下斩杀不应提前结束")
    end
    local okKill, kKill, dropKill = MiniPlayEngine.TapTarget(s, goldSess, nil, GameEngine.rng)
    V.assert(okKill and kKill == "revealed" and dropKill and goldSess.phase == "cooldown", "第4下斩杀应爆盲盒并进5秒读条")
    V.assert(Market.GetWallet(s, "gold") > goldBefore, "毒奶粉斩杀盲盒应入账无色币")
    MiniPlayEngine.Tick(goldSess, 5.05, GameEngine.rng)
    V.assert(goldSess.phase == "ready" and goldSess.roomNum == 2, "读条结束应进入第2个深渊BOSS")

    -- 4. 农药(boost) 必须先有QQ派单才允许打，且手操推进订单局数/提胜率直至真实结算
    local canNoOrd, noOrdReason = MiniPlayEngine.CanPlay(s, "boost")
    V.assert(canNoOrd == false and noOrdReason ~= nil, "未接QQ派单时严禁开打农药赚现金")
    local cashNoOrd = s.cash
    local boostSessNoOrd = MiniPlayEngine.CreateSession("boost", GameEngine.rng)
    local okNoOrd, kindNoOrd = MiniPlayEngine.TapTarget(s, boostSessNoOrd, nil, GameEngine.rng)
    V.assert(okNoOrd == false and kindNoOrd == "no_order" and s.cash == cashNoOrd, "无单状态下TapTarget必须拦截且0收益")

    -- 接下真实2局农药派单后允许开玩并推进进度
    s.p1.windows = {}
    V.assert(Work.OpenWindow(s, "boost", {
        bypassBoostCheck = true, deposit = 35, bossPay = 68, duration = 60, orderTitle = "星耀晋级单",
    }), "接单开启农药窗口失败")
    local canWithOrd = MiniPlayEngine.CanPlay(s, "boost")
    V.assert(canWithOrd == true, "已接单开启农药窗口后应允许手操打水晶")
    local bw = MiniPlayEngine.FindActiveBoostWindow(s)
    local pct0 = bw.boostBaseWinRate or 0.78
    State.runtime.pendingOrderResult = nil
    local boostSess = MiniPlayEngine.CreateSession("boost", GameEngine.rng)
    for _ = 1, 4 do MiniPlayEngine.TapTarget(s, boostSess, nil, GameEngine.rng) end
    V.assert(boostSess.phase == "cooldown" and boostSess.orderLeft == 1 and (bw.boostBaseWinRate or 0) > pct0,
        "打爆第1把水晶应推进一步(剩1局)并提高本单胜率")
    V.assert(boostSess.orderFinished == false and State.runtime.pendingOrderResult == nil, "剩1局时订单尚未结单")
    MiniPlayEngine.Tick(boostSess, 5.05, GameEngine.rng)
    for _ = 1, 4 do MiniPlayEngine.TapTarget(s, boostSess, nil, GameEngine.rng) end
    V.assert(boostSess.orderFinished == true and State.runtime.pendingOrderResult ~= nil,
        "打爆最后1把水晶应触发真实QQ订单结单弹窗")
    State.runtime.pendingOrderResult = nil
    s.p1.windows = {}

    local fansBefore = s.p1.companionFans or 0
    local cashCompBefore = s.cash
    local compSess = MiniPlayEngine.CreateSession("companion", GameEngine.rng)
    for _ = 1, 4 do MiniPlayEngine.TapTarget(s, compSess, nil, GameEngine.rng) end
    V.assert(compSess.phase == "cooldown" and s.cash > cashCompBefore and (s.p1.companionFans or 0) > fansBefore, "连麦PK盲盒应加现金与粉丝")

    local privBefore = Market.GetWallet(s, "private")
    local privSess = MiniPlayEngine.CreateSession("private", GameEngine.rng)
    for _ = 1, 4 do MiniPlayEngine.TapTarget(s, privSess, nil, GameEngine.rng) end
    V.assert(privSess.phase == "cooldown" and Market.GetWallet(s, "private") > privBefore, "一刀999盲盒应入账贪玩元宝")

    local cashAccBefore = s.cash
    local accSess = MiniPlayEngine.CreateSession("account", GameEngine.rng)
    V.assert(accSess.mode == "grid" and #accSess.slots == 3, "梦幻鉴宝应为3x1格盘")
    MiniPlayEngine.TapTarget(s, accSess, 1, GameEngine.rng)
    V.assert(accSess.phase == "cooldown" and s.cash > cashAccBefore, "梦幻一键鉴定盲盒应入账现金")

    print("[PASS] B14 v49 6款游戏盲盒手操回路全链路验证通过")
end

-- ============================================================================
-- B15. v54 游戏交易大厅 · 游戏币区（每日 08/20 点两次调价 / 20场曲线 / 五重防套利）
-- ============================================================================
do
    GameEngine.StartNewGame()
    local s = GameEngine.state
    s.cash = 2000

    local sr = Market.GetLiveSeries(s, "gold")
    V.assert(sr and sr.points and #sr.points == 14, "币种波动曲线应初始化14场(7天早晚)点位")
    local goldMeta = Market.GetMeta("gold")
    for _, p in ipairs(sr.points) do
        V.assert(p >= goldMeta.rateMin and p <= goldMeta.rateMax,
            "初始波动曲线点位必须在币种兑换比例合法区间内")
    end

    -- 验证：壁钟 TickLive 不再高频跳价，仅每日 08:00 / 20:00 两次调价并控窗 20 场
    local seq0 = Market.GetSessionSeq(s)
    local liveTicked = Market.TickLive(s, 1.0, GameEngine.rng)
    V.assert(liveTicked == false and Market.GetSessionSeq(s) == seq0, "壁钟TickLive不得再高频跳价刷复利")

    s.minute = 10 * 60
    V.assert(Market.GetNextSessionText(s) == "下次调价 20:00", "白天应提示下次调价 20:00")
    s.minute = 21 * 60
    V.assert(Market.GetNextSessionText(s) == "下次调价 08:00", "晚盘后应提示下次调价 08:00")

    local newsCount = 0
    for _ = 1, 6 do
        local _, nw = Market.TickSession(s, "evening")
        if nw then newsCount = newsCount + 1 end
        Market.RollDailyPrice(s, GameEngine.rng)
    end
    local srAfter = Market.GetLiveSeries(s, "gold")
    V.assert(#srAfter.points == 20 and Market.GetSessionSeq(s) > seq0, "连续早晚调价后曲线应稳控在20个节点")
    V.assert(newsCount >= 1, "早晚调价节点期间应触发游戏金商快讯")

    -- 防漏洞1：同价即买即卖（即便满级盘口嗅觉）必亏双边点差，禁止无风险套利
    Skills.Ensure(s).levels.market_sense = 5
    V.assert(Market.GetSpotSpread(s) <= 0.0151, "满级盘口嗅觉下点差应降至1.5%底线")
    s.market.prices.gold = 1.25
    s.p1.wallets.gold = 0; s.market.avgCost.gold = 0; s.market.boughtWan.gold = 0; Market.SyncGold(s)
    local c0 = s.cash
    local okBuy0, buyRes0 = Market.SpotBuy(s, "gold", 10)
    V.assert(okBuy0 and buyRes0 and math.abs(Market.GetWallet(s, "gold") - 10) < 0.01, "T+0买入10万应成功")
    V.assert(math.abs(Market.GetBoughtWan(s, "gold") - 10) < 0.01, "boughtWan应精确记录买入仓位")
    local okSell0, sellRes0 = Market.SpotSell(s, "gold", 10)
    V.assert(okSell0 and sellRes0 and sellRes0.net < buyRes0.cost and sellRes0.pnl < 0 and s.cash < c0,
        "满级盘口嗅觉下同价买卖仍必须亏损点差，严禁套利")
    V.assert(Market.GetWallet(s, "gold") == 0 and Market.GetAvgCost(s, "gold") == 0 and Market.GetBoughtWan(s, "gold") == 0,
        "清仓后仓位、均价与boughtWan应同时归零")

    -- 防漏洞2：禁止买币转卖阿彪白嫖+24%线下溢价（纯手打币保留全部阿彪溢价）
    s.npcs.abiao.trust = 100
    s.market.prices.gold = 1.25
    local cCross0 = s.cash
    V.assert(Market.SpotBuy(s, "gold", 20) == true, "跨渠道防套利买入失败")
    local safeAbiaoRng = { Next = function() return 0.99 end } -- 不触发被骗与冻卡，纯测数值闭环
    V.assert(Market.Sell(s, "offline_after", safeAbiaoRng, "gold") == true, "阿彪收金应成功")
    V.assert(s.cash < cCross0, "买来的币卖给阿彪禁止吃高溢价，跨渠道倒卖必须亏损")
    V.assert(Market.SpotBuy(s, "gold", 20) == true, "二次买入用于测试先款渠道")
    local cFirstBefore = s.cash
    V.assert(Market.Sell(s, "offline_first", safeAbiaoRng, "gold") == true, "阿彪先款渠道应成功")
    V.assert(s.cash - cFirstBefore < 20 * 1.25, "买来的币走阿彪先款也不能大于原价套利")

    -- 验证纯手打搬砖币仍正常享受阿彪高价溢价
    s.p1.wallets.gold = 0; s.market.boughtWan.gold = 0; Market.SyncGold(s)
    Market.AddCurrency(s, "gold", 20)
    V.assert(Market.GetFarmedWan(s, "gold") >= 19.9, "手打产币应计入手打仓位")
    local cFarmBefore = s.cash
    V.assert(Market.Sell(s, "offline_after", safeAbiaoRng, "gold") == true, "纯手打币卖阿彪失败")
    V.assert(s.cash - cFarmBefore > 20 * 1.25 * 1.10, "纯手打搬砖币应继续享受阿彪线下溢价")

    -- 防漏洞3：旧 BuyCurrency 在满级盘口嗅觉下不得低于现价打折买入
    local cOld0 = s.cash
    V.assert(Market.BuyCurrency(s, "gold", 10) == true, "旧BuyCurrency接口回归测试失败")
    local oldCostPaid = cOld0 - s.cash
    V.assert(oldCostPaid > 10 * 1.25, "满级盘口嗅觉下BuyCurrency成本不得低于现价")
    local _, sellOldRes = Market.SpotSell(s, "gold", 10)
    V.assert(sellOldRes and sellOldRes.net < oldCostPaid, "BuyCurrency买入后立刻SpotSell不得套利")

    -- 防漏洞4：大单滑点机制验证（>50万触发滑点）
    V.assert(Market.GetOrderSlippage(40) == 0 and Market.GetOrderSlippage(80) > 0, "超过50万大单应触发滑点保护")

    -- 低吸高抛波段盈利全流程（部分卖出 + 清仓）
    Skills.Ensure(s).levels.market_sense = 0
    s.cash = 800
    s.market.prices.raid = 1.20
    local okB, resB = Market.SpotBuy(s, "raid", 20)
    V.assert(okB and resB, "低位买入20万摸金币失败")
    s.market.prices.raid = 1.60 -- 上涨 +33%
    local okS1, resS1 = Market.SpotSell(s, "raid", 10)
    V.assert(okS1 and resS1 and resS1.pnl > 0 and math.abs(Market.GetWallet(s, "raid") - 10) < 0.05,
        "高位卖半仓应实现止盈且保留剩余仓位")
    local okS2, resS2 = Market.SpotSell(s, "raid", 10)
    V.assert(okS2 and resS2 and resS2.pnl > 0 and Market.GetWallet(s, "raid") == 0 and Market.GetAvgCost(s, "raid") == 0,
        "二次清仓后应止盈落袋并归零持仓")
    V.assert(Market.GetLiveStats(s).pnlDay > 0 and Market.GetLiveStats(s).tradesDay >= 4, "日内盈亏与成交笔数应累计")

    -- 防漏洞5：日内买入额度上限与次日重置验证
    s.cash = 5000
    local _, _, remBefore = Market.GetDailyBuyQuota(s)
    V.assert(Market.SpotBuy(s, "private", remBefore) == true, "买入剩余全部日内额度应成功")
    local _, _, remAfter = Market.GetDailyBuyQuota(s)
    V.assert(remAfter < 0.1 and Market.SpotBuy(s, "private", 5) == false, "日内额度耗尽后应拒绝继续买入")

    Market.RollDailyPrice(s, GameEngine.rng)
    V.assert(Market.GetLiveStats(s).pnlDay == 0 and Market.GetLiveStats(s).tradesDay == 0 and Market.GetLiveStats(s).boughtTodayWan == 0,
        "次日开盘应重置日内盈亏、成交笔数与今日买入额度")

    print("[PASS] B15 v52 实时比例交易行(波动曲线/全服快讯/五重防套利封堵)全链路验证通过")
end

-- ============================================================================
-- B16. v56 游戏交易大厅 · 24档跨游戏装备梯度（¥18 ~ ¥88,000 · 08/20调价 · 单件买卖）
-- ============================================================================
do
    GameEngine.StartNewGame()
    local s = GameEngine.state
    s.cash = 200000

    V.assert(#ItemMarket.ITEMS == 24, "装备道具区应囊括24档跨游戏梯度装备")
    V.assert(ItemMarket.ITEMS[1].base <= 25 and ItemMarket.ITEMS[#ItemMarket.ITEMS].base >= 80000,
        "装备价位梯度应从二十元档平滑跨度到八万元级神兵")
    for idx = 2, #ItemMarket.ITEMS do
        V.assert(ItemMarket.ITEMS[idx].base > ItemMarket.ITEMS[idx - 1].base,
            "24档装备基准价应严格递增: " .. ItemMarket.ITEMS[idx].id)
    end
    V.assert(ItemMarket.GetMeta("cbg_neck").base >= 30000 and ItemMarket.GetMeta("cbg_blade_god").base >= 80000,
        "高阶神装应囊括至数万元级一件")

    for _, cfg in ipairs(ItemMarket.ITEMS) do
        local sr = ItemMarket.GetSeries(s, cfg.id)
        V.assert(sr and sr.points and #sr.points == 14, "装备道具应初始化14场历史曲线: " .. cfg.id)
        for _, p in ipairs(sr.points) do
            V.assert(p >= cfg.minP and p <= cfg.maxP, "初始道具价格超出合法区间: " .. cfg.id)
        end
    end

    -- 验证：壁钟 TickLive 不再高频跳价，每日 08:00 / 20:00 两次调价并控窗 20 场
    local seq0 = ItemMarket.GetSessionSeq(s)
    V.assert(ItemMarket.TickLive(s, 1.0) == false and ItemMarket.GetSessionSeq(s) == seq0,
        "装备区壁钟TickLive不得再高频跳价")

    local newsHits = 0
    for _ = 1, 6 do
        local _, nw = ItemMarket.TickSession(s, "evening")
        if nw then newsHits = newsHits + 1 end
        ItemMarket.RollDaily(s)
    end
    local srDlore = ItemMarket.GetSeries(s, "cs_dlore")
    V.assert(#srDlore.points == 20 and ItemMarket.GetSessionSeq(s) > seq0, "连续调价后装备曲线应稳控在20个点")
    V.assert(newsHits >= 1, "早晚调价期间应触发跨游戏装备快讯")

    -- 防套利：满级盘口嗅觉下同价买1件+卖1件纪念龙狙必亏佣金点差
    Skills.Ensure(s).levels.market_sense = 5
    srDlore.price = 22000
    local cBefore = s.cash
    local okB0, resB0 = ItemMarket.Buy(s, "cs_dlore", 1)
    V.assert(okB0 and resB0 and ItemMarket.GetHolding(s, "cs_dlore") == 1, "买入1件纪念龙狙失败")
    local okS0, resS0 = ItemMarket.Sell(s, "cs_dlore", 1)
    V.assert(okS0 and resS0 and resS0.net < resB0.cost and resS0.pnl < 0 and s.cash < cBefore,
        "满级盘口嗅觉下高价神装同价单件买卖仍必须亏损点差，禁止套利")

    -- 平价入门(¥18) + 中阶神宠(¥2600) + 高阶千伤剑(¥88000) 三档跨游戏单件买入与实时估值
    Skills.Ensure(s).levels.market_sense = 0
    s.cash = 150000
    local srCase = ItemMarket.GetSeries(s, "cs_case")
    local srPet = ItemMarket.GetSeries(s, "cbg_pet")
    local srGod = ItemMarket.GetSeries(s, "cbg_blade_god")
    srCase.price = 18
    srPet.price = 2600
    srGod.price = 88000
    V.assert(ItemMarket.Buy(s, "cs_case", 1) == true, "买入1件平价武器箱钥匙失败")
    V.assert(ItemMarket.Buy(s, "cbg_pet", 1) == true, "买入1件中阶满技能神兽失败")
    V.assert(ItemMarket.Buy(s, "cbg_blade_god", 1) == true, "买入1件8.8万绝世千伤剑失败")
    local heldList = ItemMarket.GetHeldList(s)
    V.assert(#heldList == 3, "我购买的区应同时收录三档已购装备")
    local assetsWithGear = State.TotalAssets(s)
    V.assert(assetsWithGear > s.cash + 80000, "State.TotalAssets应计入八万元级神兵实时估值")

    -- 晚盘调涨后单件止盈出手
    srGod.price = 114400 -- +30%
    local okSell1, sell1 = ItemMarket.Sell(s, "cbg_blade_god", 1)
    local leftQty, leftAvg = ItemMarket.GetHolding(s, "cbg_blade_god")
    V.assert(okSell1 and sell1 and sell1.pnl > 15000 and leftQty == 0 and leftAvg == 0,
        "顶级神兵单件止盈出手后应真实盈利入账并归零")
    V.assert(ItemMarket.GetStats(s).pnlDay > 0, "装备区日内已实现盈亏应大于0")

    -- 仓库上限(12件) & 日内限购重置
    s.cash = 50000
    s.p1.st.en = 100
    local _, _, remBag = ItemMarket.GetBagUsage(s)
    V.assert(remBag == 10, "持有2件跨档装备时基础12件仓库应剩余10件")
    local srAk = ItemMarket.GetSeries(s, "cs_ak")
    srAk.price = 50
    for _ = 1, 10 do
        V.assert(ItemMarket.Buy(s, "cs_ak", 1) == true, "逐件买入填满12件仓库失败")
    end
    V.assert(ItemMarket.Buy(s, "cs_ak", 1) == false, "仓库满12件后必须禁止继续买入")

    ItemMarket.RollDaily(s)
    local stAfter = ItemMarket.GetStats(s)
    V.assert(stAfter.pnlDay == 0 and stAfter.tradesDay == 0 and stAfter.boughtTodayQty == 0,
        "次日08:00应重置装备区日内盈亏与限购额度")

    print("[PASS] B16 v56 游戏交易大厅24档装备梯度(¥18~¥8.8万/08&20点调价/单件买卖)全链路验证通过")
end

-- ---------------------------------------------------------------------------
-- B17) v58 闲鱼多分类(22品/4赛道) + 拆盲盒 + 烤机精修台专项测试
-- ---------------------------------------------------------------------------
do
    local s = State.New(Origins.Get("lucky"))
    local rng = Rng.New(202658)
    s.day = 4; s.cash = 8000; s.p1.st.en = 100
    Browser.RefreshOffers(s, rng, true, false)
    local br = Browser.Ensure(s)
    V.assert(#br.offers == 12, "闲鱼每次应刷出12件4赛道货品，实际=" .. tostring(#br.offers))

    local cntPer, cntSt, cntBox, cntRf = 0, 0, 0, 0
    local boxOffer, rfOffer, stOffer = nil, nil, nil
    for _, o in ipairs(br.offers) do
        if o.cat == "periph" then cntPer = cntPer + 1
        elseif o.cat == "steady" then cntSt = cntSt + 1; stOffer = stOffer or o
        elseif o.cat == "blindbox" then cntBox = cntBox + 1; boxOffer = boxOffer or o
        elseif o.cat == "refurb" then cntRf = cntRf + 1; rfOffer = rfOffer or o
        end
        if o.steady then
            V.assert(o.quality ~= "flaw", "确定性稳健商品不应出生即暗病坑人: " .. tostring(o.id))
        end
    end
    V.assert(cntPer == 3 and cntSt == 4 and cntBox == 3 and cntRf == 2,
        string.format("闲鱼4赛道配比异常: periph=%d steady=%d box=%d rf=%d", cntPer, cntSt, cntBox, cntRf))

    -- 清仓整箱先验货看区间 + 拍下 -> 未清点不可卖 -> 当场清点
    V.assert(Browser.ProbeOffer(s, boxOffer.uid) and boxOffer.probed and boxOffer.inspectBand ~= nil, "清仓整箱验货应揭示成色区间")
    local okBuyBox, invBox = Browser.BuyOffer(s, boxOffer.uid)
    V.assert(okBuyBox and invBox and invBox.isBlindBox and not invBox.unboxed, "拍下清仓箱状态异常")
    local bFail, errFail = Browser.GenerateBids(s, invBox.uid, rng)
    V.assert(bFail == nil and errFail ~= nil, "未清点整箱竟然允许直接生成买家出价!")
    local okUnbox, _, tier = Browser.UnboxItem(s, invBox.uid, { Next = function() return 0.01 end })
    V.assert(okUnbox and invBox.unboxed and tier == "bigfind" and invBox.marketVal > invBox.cost * 2, "清仓箱淘出大漏收益异常")
    local bOk = Browser.GenerateBids(s, invBox.uid, rng)
    V.assert(bOk and #bOk == 2, "拆封后的盲盒货物应可正常上架卖")

    -- 待翻新捡漏件 -> 烤机精修台救活/升级验证
    local okBuyRf, invRf = Browser.BuyOffer(s, rfOffer.uid)
    V.assert(okBuyRf and invRf and invRf.isRefurbDeal, "买入待翻新件失败")
    Browser.InspectInventory(s, invRf.uid)
    local preValRf = invRf.marketVal
    local okDeep = Browser.RefurbishItem(s, invRf.uid, "deep", { Next = function() return 0.10 end })
    V.assert(okDeep and invRf.refurbished and invRf.marketVal > preValRf + 40, "烤机精修台成功后估价未大幅跃升")

    -- N=60 盲盒拆箱期望蒙特卡洛验算（均值0.90x~1.50x，且存在bigfind与brick分化）
    local totCost, totVal, jCnt, brCnt = 0, 0, 0, 0
    local bRng = Rng.New(9958)
    for _ = 1, 60 do
        local bs = State.New(Origins.Get("street"))
        bs.cash = 1000
        Browser.RefreshOffers(bs, bRng, true, false)
        for _, o in ipairs(bs.p1.browser.offers) do
            if o.isBlindBox then
                local _, bi = Browser.BuyOffer(bs, o.uid)
                local _, _, t = Browser.UnboxItem(bs, bi.uid, bRng)
                totCost = totCost + bi.cost
                totVal = totVal + bi.marketVal
                if t == "bigfind" then jCnt = jCnt + 1
                elseif t == "brick" then brCnt = brCnt + 1 end
                break
            end
        end
    end
    local ratio = totVal / math.max(1, totCost)
    V.assert(ratio >= 0.85 and ratio <= 1.65 and jCnt >= 2 and brCnt >= 2,
        string.format("清仓箱N=60分布/回报异常: ratio=%.2f bigfind=%d brick=%d", ratio, jCnt, brCnt))
    print(string.format("[PASS] B17 v58 闲鱼22品4赛道+拆盲盒+烤机精修通过 (N=60盲盒均返=%.2fx 漏%d/砖%d)", ratio, jCnt, brCnt))
end

-- ---------------------------------------------------------------------------
-- B18) v59 顶夜班12奇葩事件 + 3路线网管特权称号 + 解压正心情回血
-- ---------------------------------------------------------------------------
do
    V.assert(#NightShift.EVENTS >= 30, "顶夜班奇葩事件池数量应>=30，实际=" .. tostring(#NightShift.EVENTS))
    for i, ev in ipairs(NightShift.EVENTS) do
        V.assert(#(ev.choices or {}) == 3, string.format("夜班事件#%d选项数应为3", i))
    end
    local ns = State.New(Origins.Get("lucky"))
    ns.day = 3; ns.minute = 21 * 60 + 20; ns.cash = 500; ns.p1.st.en = 95; ns.p1.st.mo = 50
    ns.npcs.xiaoliu.trust = 25
    ns.p1.suwanqing.trust = 36
    local winRng = { Next = function() return 0.05 end }
    NightShift.Start(ns, GameEngine.rng)
    for _ = 1, 3 do
        local stp = NightShift.ResolveRound(ns, 1, winRng)
        V.assert(stp and stp.powerTag and stp.authAdd > 0, "夜班回合未生成网管特权标签与威望")
    end
    local sm = NightShift.Finish(ns, nil, winRng)
    V.assert(sm and sm.authorityTitle == "拔网线判官" and sm.authority >= 60 and sm.moodGain >= 4,
        "全走铁腕特权路线未获评「拔网线判官」或未正回心情")
    V.assert(ns.p1.st.mo > 50, "行使网管权力收工后心情未净增长")
    print("[PASS] B18 v59 顶夜班12奇葩事件与网管特权称号验证通过")
end

-- ---------------------------------------------------------------------------
-- B19) v60 双层好感度门槛(招小弟低门 vs VIP包厢≥82) + 包厢挂机收菜回主线
-- ---------------------------------------------------------------------------
do
    local s60 = State.New(Origins.Get("lucky"))
    s60.day = 4; s60.cash = 20000
    State.AddFame(s60, 60)
    -- 仅需 48 好感即可招募第 1 位小弟，但不能立刻进包厢或解锁工作室
    Crew.AddCandidateTrust(s60, "ajie", 48 - Crew.GetCandidateTrust(s60, "ajie"))
    V.assert(Crew.Recruit(s60, "ajie", "fair", GameEngine.rng) ~= nil, "好感48应满足低门槛招第1小弟")
    Crew.AddCandidateTrust(s60, "dapeng", 56 - Crew.GetCandidateTrust(s60, "dapeng"))
    V.assert(Crew.Recruit(s60, "dapeng", "fair", GameEngine.rng) ~= nil, "好感56应满足招第2小弟")
    Crew.AddCandidateTrust(s60, "xiaoya", 66 - Crew.GetCandidateTrust(s60, "xiaoya"))
    V.assert(Crew.Recruit(s60, "xiaoya", "fair", GameEngine.rng) ~= nil, "好感66应满足招第3小弟")

    local eligLow = Studio.GetEligibility(s60)
    V.assert(eligLow.crewCount == 3 and eligLow.eliteCount == 0 and eligLow.canUnlock == false,
        "3名小弟好感未满85时严禁解锁VIP包厢工作室!")
    V.assert(Studio.UnlockBooth(s60) == false, "未达85好感双层门槛应拦截开包厢")

    -- 将 3 人好感提升至 >= 85，解锁 VIP 包厢并验证 24h 上限与一键收菜、存档往返
    Crew.AddCandidateTrust(s60, "ajie", 42)
    Crew.AddCandidateTrust(s60, "dapeng", 35)
    Crew.AddCandidateTrust(s60, "xiaoya", 25)
    local eligOk = Studio.GetEligibility(s60)
    V.assert(eligOk.eliteCount == 3 and eligOk.canUnlock == true, "3名铁杆达82后应可开启包厢工作室")
    local cashPreBooth = s60.cash
    V.assert(Studio.UnlockBooth(s60) and s60.studio.unlocked and #s60.studio.assignedIds == 3, "开启VIP包厢失败")
    V.assert(s60.cash == cashPreBooth - Studio.BOOTH_DEPOSIT, "包厢押金扣款不准")

    for _ = 1, 26 do
        Studio.TickHour(s60, { Next = function() return 0.9 end })
    end
    V.assert(s60.studio.vaultHours == Studio.VAULT_CAP_HOURS and s60.studio.vaultCash > 200,
        "包厢挂机应封顶24小时并累计待收菜资金")
    V.assert(State.TotalAssets(s60) >= s60.cash + math.floor(s60.studio.vaultCash) - 1,
        "TotalAssets应实时计入包厢待收菜余额")

    local ser = State.Deserialize(cjson.decode(cjson.encode(State.Serialize(s60))))
    V.assert(ser.studio.unlocked and #ser.studio.assignedIds == 3 and math.floor(ser.studio.vaultCash) == math.floor(s60.studio.vaultCash),
        "VIP包厢工作室存档JSON往返丢失")

    local preColCash = s60.cash
    local okCol, gotCol = Studio.CollectVault(s60)
    V.assert(okCol and gotCol > 200 and s60.cash == preColCash + gotCol and s60.studio.vaultCash == 0,
        "包厢一键收菜入账与清零失败")
    print(string.format("[PASS] B19 v60 双层好感门槛与VIP包厢收菜验证通过 (24h收菜=¥%d)", gotCol))
end

-- ---------------------------------------------------------------------------
-- B20) v61 移动端音频手势唤醒 + 电脑屏幕内嵌零点击自动战斗爆装奇观
-- ---------------------------------------------------------------------------
do
    local AudioService = W.AudioService or require("core/AudioService")
    local PcAutoLootShow = W.PcAutoLootShow or require("ui/PcAutoLootShow")
    local MiniPlayEngine = W.MiniPlayEngine or require("phase1/MiniPlayEngine")

    local stPre = AudioService.GetDebugStatus()
    V.assert(type(stPre) == "table" and stPre.inited ~= nil, "AudioService.GetDebugStatus 应返回调试状态表")
    AudioService.SetPaused(true)
    V.assert(AudioService.GetDebugStatus().paused == true, "SetPaused(true) 应标记 paused=true")
    AudioService.OnUserGesture()
    local stAfter = AudioService.GetDebugStatus()
    V.assert(stAfter.paused == false and (not stAfter.inited or (stAfter.unlocked and stAfter.gestureAwake)),
        "OnUserGesture 必须清除移动端静默暂停标志并解锁音频")
    AudioService.Play("wb_click")

    -- B8：复活点击小游戏作为可选"亲自上手"玩法（精力守卫 + 正常开闭）
    local sMp = GameEngine.StartNewGame("street")
    sMp.p1.st.en = 5
    V.assert(PcDesktopModal.OpenMiniPlay("gold") == false and PcDesktopModal.HasMiniPlayOpen() == false,
        "B8: 精力不足12时应拒绝进入亲自上手小游戏")
    sMp.p1.st.en = 90
    V.assert(PcDesktopModal.OpenMiniPlay("gold") == true and PcDesktopModal.HasMiniPlayOpen() == true,
        "B8: 精力充足时应允许从电脑打开亲自上手小游戏")
    V.assert(PcMiniPlayStage.IsManualEmbedded() == false, "B8: 无专属手操玩法的游戏仍走原弹窗，不嵌入显示器")
    PcDesktopModal.CloseMiniPlay()
    V.assert(PcDesktopModal.HasMiniPlayOpen() == false, "B8: CloseMiniPlay 应正常关闭手操舞台")

    -- 八宝粥有专属手操：开窗后默认进手操，且画在显示器里（不是弹窗）
    sMp.p1.cardBalance = 500; sMp.p1.pcOnline = true
    V.assert(Work.OpenWindow(sMp, "raid") == true, "B8: 八宝粥窗口应能打开")
    V.assert(PcDesktopModal.OpenMiniPlay("raid") == true, "B8: 八宝粥应能进入亲自上手")
    V.assert(PcMiniPlayStage.IsManualEmbedded() == true, "B8: 八宝粥手操应嵌入电脑显示器")
    V.assert(ManualPlay.IsActive() == true and ManualPlay.GetKey() == "raid", "B8: 手操协调器应记为 raid")
    PcMiniPlayStage.SwitchToAuto()
    V.assert(PcDesktopModal.HasMiniPlayOpen() == false and ManualPlay.IsActive() == false, "B8: 切自动后手操应结束")
    V.assert(#sMp.p1.windows == 1, "B8: 切自动只退手操，窗口继续挂机")
    Work.CloseWindow(sMp, 1)

    -- 验证毒奶粉自动循环演出：fight -> burst -> loot -> vacuum -> 第2波
    local s61 = GameEngine.StartNewGame("street")
    GameEngine.VerifyIdCard()
    GameEngine.RechargeCard("r50")
    GameEngine.FinishOnboardingTalk()
    s61.cash = 1000
    s61.p1.cardBalance = 200
    s61.p1.st.en = 100; s61.p1.st.fu = 100; s61.p1.st.he = 100; s61.p1.st.mo = 100
    GameEngine.BootPc()
    Work.OpenWindow(s61, "gold")
    local win = Work.GetActiveWindow(s61)
    V.assert(win ~= nil, "应成功打开毒奶粉窗口")

    PcAutoLootShow.ResetAll()
    local sawBurst, sawLoot, sawVacuum = false, false, false
    local maxItems = 0
    for _ = 1, 70 do
        local stShow = PcAutoLootShow.Tick(0.10, s61, win, GameEngine.rng)
        if stShow.phase == "burst" then sawBurst = true end
        if stShow.phase == "loot" then
            sawLoot = true
            maxItems = math.max(maxItems, #(stShow.lootItems or {}))
        end
        if stShow.phase == "vacuum" then sawVacuum = true end
        if stShow.waveNum >= 2 and stShow.phase == "fight" then break end
    end
    local finalShow = PcAutoLootShow.GetShowState(win, "gold")
    V.assert(sawBurst and sawLoot and sawVacuum, "自动战斗演出未完整走完 burst -> loot -> vacuum 阶段")
    V.assert(maxItems >= 4, "爆装阶段应在地上散落至少4件战利品道具")
    V.assert((win.autoLootCount or 0) >= 1 and win.lastAutoDrop ~= nil, "爆装后应记录 autoLootCount 与 lastAutoDrop")
    V.assert(finalShow and finalShow.waveNum >= 2, "自动吸金结束后应自动切换第2波怪物")

    -- 验证 Work 满轮真实结算会写入 pendingVisualDrop 并立即同步到 PcAutoLootShow 爆出
    Work.StepSlice(s61, GameEngine.rng, false)
    Work.StepSlice(s61, GameEngine.rng, false)
    V.assert(win.pendingVisualDrop ~= nil and win.pendingVisualDrop.name ~= nil,
        "Work 满轮结算应生成 pendingVisualDrop 供屏幕同步爆装展示")
    local stSync = PcAutoLootShow.Tick(0.05, s61, win, GameEngine.rng)
    V.assert(stSync.phase == "burst" and stSync.headlineDrop and stSync.headlineDrop.name == win.pendingVisualDrop.name,
        "PcAutoLootShow 应立即消费 pendingVisualDrop 并爆出对应装备光柱")

    print("[PASS] B20 v61 移动端音频手势唤醒与零点击自动爆装展示全链路验证通过")
end

-- ---------------------------------------------------------------------------
-- B21) v62 苏晚晴深度好感留任 + 盘店多维继承 + 二阶段四大爽点玩法与商战闭环
-- ---------------------------------------------------------------------------
do
    local CafeMystery = W.CafeMystery or require("phase2/CafeMystery")
    local Competitor = W.Competitor or require("phase2/Competitor")
    local Expansion = W.Expansion or require("phase2/Expansion")
    local EventsP2 = require("config/EventsP2")
    local BossOpsModal = W.BossOpsModal or require("ui/BossOpsModal")
    local RivalWarModal = W.RivalWarModal or require("ui/RivalWarModal")
    local EsportsMatchModal = W.EsportsMatchModal or require("ui/EsportsMatchModal")

    local s62 = GameEngine.StartNewGame("street")
    s62.cash = 250000
    s62.p1.st.en = 100; s62.p1.st.fu = 100; s62.p1.st.mo = 100

    -- 1. 苏晚晴好感长线节拍（每天限2次+放慢涨幅：chat+2/gift+4/shelf+3/pos+3/supper+5）+ 65加赠 + 75留任
    V.assert(GameEngine.InteractSuWanqing("chat") == true, "苏晚晴chat应成功")
    V.assert(GameEngine.InteractSuWanqing("gift") == true, "苏晚晴gift应成功")
    V.assert(GameEngine.InteractSuWanqing("shelf") == false, "苏晚晴同天第3次有好感互动应被节拍限制拦下")
    V.assert((s62.p1.suwanqing.trust or 0) == 24, "chat+2与gift+4后晚晴好感应为24（实际=" .. tostring(s62.p1.suwanqing.trust) .. "）")
    s62.day = s62.day + 1
    V.assert(GameEngine.InteractSuWanqing("shelf") == true, "次日苏晚晴帮理货架应成功")
    V.assert(GameEngine.InteractSuWanqing("pos") == true, "次日苏晚晴修收银机应成功")
    s62.day = s62.day + 1
    V.assert(GameEngine.InteractSuWanqing("supper") == true, "第3日苏晚晴捎夜宵应成功")
    V.assert((s62.p1.suwanqing.trust or 0) == 35, "放慢曲线3日互动后好感应精准到达35（实际=" .. tostring(s62.p1.suwanqing.trust) .. "）")
    V.assert(GameEngine.InteractSuWanqing("tea") == true, "好感>=35后红枣热茶应可用（不占每日2次好感次数）")

    s62.p1.suwanqing.trust = 66
    local preCardBal = s62.p1.cardBalance or 0
    V.assert(GameEngine.RechargeCard("r50") == true, "好感>=65充卡r50应成功")
    local gotCard = (s62.p1.cardBalance or 0) - preCardBal
    V.assert(gotCard > 65, "晚晴好感>=65时充r50应额外赠送15%网费（实得=" .. tostring(gotCard) .. "）")

    s62.p1.suwanqing.trust = 78
    s62.p1.suwanqing.retainUnlocked = true
    s62.studio.unlocked = true
    s62.p1.buddies.ajie.trust = 60
    s62.p1.gear.mouse = true
    s62.p1.gear.headset = true

    -- 2. 盘店4线索全破额外折价¥40,000 + 完整二阶段继承
    s62.cash = 800000
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do
        PanDian.Investigate(s62, inv.key)
    end
    PanDian.RecomputeTerms(s62)
    V.assert(s62.pandian.allCluesDone == true, "查清4项线索后应解锁全破底牌折价")
    local clueSum = 0
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do clueSum = clueSum + inv.discount end
    V.assert(s62.pandian.negotiatedPrice <= s62.pandian.askPrice - clueSum - 40000, "全破底牌额外¥40,000应准确计入盘店价")

    V.assert(GameEngine.CompletePanDian("full") == true, "盘店接手极速网吧应成功")
    V.assert(s62.phase == 2 and s62.p2.suwanqingRetained == true, "盘店后苏晚晴应自动留任")
    V.assert(s62.p2.xp >= 240 and s62.p2.expansion.studioDiscount == 0.25, "修复studio.unlocked继承后应得经验且享训练基地75折")
    V.assert((s62.p2.inheritedCrew or 0) >= 1 and (s62.p2.upgrades.periph or 1) >= 2, "一阶段高好感熟客与外设应继承入二阶段")
    local sqFound = false
    for _, st in ipairs(s62.p2.staff) do
        if st.id == "suwanqing_mgr" and st.wage == 0 then sqFound = true end
    end
    V.assert(sqFound, "留任的苏晚晴(主管)应在职且日薪为0")

    -- 3. 真实收银/奇案气泡 + 打烊85%代收
    s62.p2.daily.bubbles = {
        { id = 9001, x = 0.4, y = 0.5, kind = "coin", label = "充卡", toastFmt = "熟客前台充卡 +¥%d", amount = 50, ttl = 14 },
        { id = 9002, x = 0.5, y = 0.5, kind = "coin", label = "包夜", toastFmt = "包夜柜台结账 +¥%d", amount = 40, ttl = 14 },
        { id = 9003, x = 0.6, y = 0.5, kind = "mystery", label = "奇案", title = "奇案线索", ttl = 14 },
    }
    local cashPreB = State.GetCompanyCash(s62)
    local okB1, kindB1 = CafeSim.CollectBubble(s62, 9001, GameEngine.rng)
    V.assert(okB1 and kindB1 == "coin" and State.GetCompanyCash(s62) == cashPreB + 50, "点击充卡收银气泡应精准到公司账¥50")
    local okB3, kindB3 = CafeSim.CollectBubble(s62, 9003, GameEngine.rng)
    V.assert(okB3 and kindB3 == "mystery" and s62.p2.mystery ~= nil, "点击奇案气泡应生成奇案并在runtime标记开启")
    State.runtime.openBossMystery = false

    -- 4. 水吧9折一键补齐与自动补货开关
    s62.p2.barStock = { drinks = 5, noodles = 4, meals = 2 }
    V.assert(CafeSim.CanAutoRestock(s62) == true, "留任苏晚晴后应解锁水吧自动补货")
    local cashPreR = State.GetCompanyCash(s62)
    local okAll, costAll = CafeSim.RestockAll(s62)
    V.assert(okAll and costAll == math.floor((55 + 70 + 110) * 0.90 + 0.5) and State.GetCompanyCash(s62) == cashPreR - costAll, "水吧一键9折补齐扣款与入库异常")
    V.assert(s62.p2.barStock.drinks == 30 and s62.p2.barStock.noodles == 24 and s62.p2.barStock.meals == 17, "一键补齐库存数量不匹配")

    -- 5. 硬件盲盒（开启 + 装机/折现 + 日限3次）
    local prePcLv = s62.p2.upgrades.pc
    local drop = CafeSim.OpenHardwareBox(s62, "gpu_box", { Next = function() return 0.92 end })
    V.assert(drop ~= nil and s62.p2.pendingBox ~= nil and drop.upgradeKey == "pc", "拆显卡盲盒应能开出主机直装硬件")
    local okRes, modeRes = CafeSim.ResolveHardwareBox(s62, "install")
    V.assert(okRes and modeRes == "installed" and s62.p2.upgrades.pc == prePcLv + 1 and s62.p2.pendingBox == nil, "盲盒装机应直接提升对应硬件等级")
    local drop2 = CafeSim.OpenHardwareBox(s62, "diy_box", { Next = function() return 0.1 end })
    V.assert(drop2 ~= nil, "第2次拆盲盒应成功")
    local cashPreSell = State.GetCompanyCash(s62)
    local okSell, modeSell = CafeSim.ResolveHardwareBox(s62, "sell")
    V.assert(okSell and modeSell == "sold" and State.GetCompanyCash(s62) == cashPreSell + drop2.sellCash, "盲盒折现应全额入账")

    -- 6. 奇案线索排查与破案指认
    local mys = s62.p2.mystery
    V.assert(mys ~= nil and mys.revealedCount == 1, "奇案初始应显示第1条线索")
    V.assert(CafeMystery.RevealClue(s62) == true and mys.revealedCount == 2, "查线索应推进至第2条")
    local cashPreMys = State.GetCompanyCash(s62)
    local authPreMys = s62.p2.authority or 15
    local accRes = CafeMystery.Accuse(s62, mys.culpritIdx)
    V.assert(accRes and accRes.win == true and State.GetCompanyCash(s62) == cashPreMys + mys.rewardCash and s62.p2.authority == authPreMys + mys.rewardAuth,
        "指认正确真凶应奖励公司公账与威望")

    -- 7. 二阶段45条风味事件已全部升级为2选一威望抉择
    local flavor2Choices = 0
    for _, ev in ipairs(EventsP2.LIST) do
        if type(ev.id) == "string" and ev.id:match("^p2_f%d+$") then
            V.assert(#(ev.choices or {}) == 2 and (ev.choices[1].fx and ev.choices[1].fx.authority) and (ev.choices[2].fx and ev.choices[2].fx.authority),
                "二阶段风味事件 " .. tostring(ev.id) .. " 必须拥有2个带威望的老板抉择")
            flavor2Choices = flavor2Choices + 1
        end
    end
    V.assert(flavor2Choices == 45, "二阶段45条风味事件数量应完整无缺")

    -- 8. 常规出招不直接计击退；守住三次受攻击的留座再收购。
    s62.chapter = 7
    s62.p2.competitor.active = true
    s62.p2.competitor.threat = 45
    s62.p2.competitor.priceWarDays = 2
    s62.p2.competitor.reviewAttackDays = 2
    s62.p2.competitor.actionDay = 0
    s62.p2.companyCash = 200000
    V.assert(Competitor.ExecuteAction(s62, "member_coupon") == true and s62.p2.competitor.priceWarDays == 0, "夜宵会员礼应解除价格战")
    s62.day = s62.day + 1
    V.assert(Competitor.ExecuteAction(s62, "esports_show") == true and s62.p2.competitor.reviewAttackDays == 0, "主播表演赛应消除水军差评")
    s62.day = s62.day + 1
    V.assert(Competitor.ExecuteAction(s62, "license_banner") == true, "正版合规宣应降威胁")
    V.assert(s62.p2.competitor.countered == 0, "只出招不应累计击退")
    local Regulars = require("phase2/Regulars")
    for i = 1, 3 do
        s62.day = s62.day + 1
        CafeSim.StartDay(s62)
        s62.p2.competitor.priceWarDays = 1
        V.assert(Regulars.Reserve(s62, "ajie", 1) and Competitor.ExecuteAction(s62, "member_coupon"), "稳住阿杰")
        for hr = 19, 22 do
            s62.p2.minute = hr * 60
            CafeSim.StepHour(s62, nil)
        end
    end
    local snap = Competitor.GetSnapshot(s62)
    V.assert(snap.countered == 3 and snap.threat <= 25, "三次守客后应达收购条件（threat=" .. tostring(snap.threat) .. "）")
    s62.p2.companyCash = 90000
    local preBr = s62.p2.expansion.branches or 1
    V.assert(Competitor.ExecuteAction(s62, "acquire_rival") == true and s62.p2.competitor.acquired == true, "达标后收购星耀馆应成功")
    V.assert(s62.p2.expansion.branches == preBr + 1, "收购星耀馆后连锁分店数应+1")

    -- 9. 城市联赛三局播报夺冠 + 弹窗实例状态无报错
    s62.chapter = 8
    s62.p2.level = 4
    s62.p2.companyCash = 160000
    V.assert(Expansion.Buy(s62, "team") == true and s62.p2.expansion.esportsTeam == true, "组建极速电竞战队应成功")
    local md = Expansion.PrepareTournamentMatch(s62, "carry", { Next = function() return 0.1 end })
    V.assert(md ~= nil and #md.rounds == 3 and md.won == true, "城市赛三局预演在高胜率下应全胜")
    V.assert(Expansion.CommitTournamentResult(s62, md) == true and s62.p2.expansion.teamWins == 1, "提交城市赛战果应推进冠军进度至1/3")

    BossOpsModal.Open(1)
    V.assert(BossOpsModal.IsOpen(), "BossOpsModal 应能正常打开")
    BossOpsModal.Close()
    RivalWarModal.Open()
    V.assert(RivalWarModal.IsOpen(), "RivalWarModal 应能正常打开")
    RivalWarModal.Close()
    EsportsMatchModal.Open()
    V.assert(EsportsMatchModal.IsOpen(), "EsportsMatchModal 应能正常打开")
    EsportsMatchModal.Close()

    -- 10. 首次饱腹 < 20 警示弹窗仅触发一次 + 弹窗控制检验
    local sHunger = State.New(Origins.LIST[1])
    V.assert(sHunger.p1.seenLowHungerAlert == false, "初始 seenLowHungerAlert 应为 false")
    State.runtime.pendingLowHungerAlert = false
    Needs.ApplyFx(sHunger, { fu = -30 }) -- 45 -> 15 (< 20)
    V.assert(sHunger.p1.seenLowHungerAlert == true and State.runtime.pendingLowHungerAlert == true,
        "首次饱腹跌破 20 应置位 seenLowHungerAlert 与 pendingLowHungerAlert")
    State.runtime.pendingLowHungerAlert = false
    Needs.ApplyFx(sHunger, { fu = -5 })  -- 15 -> 10 (< 20 again)
    V.assert(State.runtime.pendingLowHungerAlert == false, "第二次饱腹低于 20 不应重复弹提醒")
    NarrativeModals.OpenLowHungerAlert()
    V.assert(NarrativeModals.IsOpen() == true, "OpenLowHungerAlert 应能打开")
    NarrativeModals.Close()

    -- 11. 居中免点击大爆装飞卡 LootDropOverlay 验证
    local LootDropOverlay = W.LootDropOverlay or require("ui/LootDropOverlay")
    LootDropOverlay.Clear()
    V.assert(LootDropOverlay.Enqueue({
        header = "恭喜打败【格兰迪领主】",
        name = "+13强增幅券",
        icon = "Textures/ui_hd/market/mkt_dnf_mythic.png",
        tier = "gold",
        estCash = 48.5,
        subText = "+2.4万无色",
    }) == true, "LootDropOverlay.Enqueue 应入队成功")
    LootDropOverlay.Update(0.05, 80, 440)
    V.assert(LootDropOverlay.IsActive() == true, "0.05s 时爆装大卡应在屏幕居中展示")
    for _ = 1, 50 do
        LootDropOverlay.Update(0.05, 80, 440)
    end
    V.assert(LootDropOverlay.IsActive() == false, "飞入金币且波纹消散后 LootDropOverlay 应自动归静")

    print("[PASS] B21 v62 苏晚晴深度留任、二阶段四大爽点玩法与星耀商战全链路验证通过")
end

-- ---------------------------------------------------------------------------
-- B22) v66 手机【电竞赛事 APP】报名、倒计时提醒、3轮淘汰树与奖励闭环
-- ---------------------------------------------------------------------------
do
    local EsportsApp = W.EsportsApp or require("phase1/EsportsApp")
    local CornerPopupOverlay = W.CornerPopupOverlay or require("ui/CornerPopupOverlay")
    local PhoneModal = W.PhoneModal or require("ui/PhoneModal")
    local Skills = require("phase1/Skills")

    local sE = GameEngine.StartNewGame("street")
    sE.cash = 500
    sE.p1.skill.gold = 95
    sE.p1.talents.levels.apm_master = 5
    sE.p1.talents.levels.macro_ops = 5
    sE.p1.talents.levels.rank_carry = 5

    -- 1. 报名扣费与8强半区生成
    local preCash = sE.cash
    local okReg, br = EsportsApp.Register(sE, "gold", { Int = function(_, lo, hi) return lo end })
    V.assert(okReg == true and br ~= nil, "EsportsApp.Register 应成功生成8强签表")
    V.assert(sE.cash == preCash - 50, "报名毒奶粉争霸赛应扣除 ¥50")
    V.assert(br.playerSlot == 3 and br.slots[3].isPlayer == true and #br.slots == 8, "应固定8名参赛选手且玩家在3号位")
    V.assert(br.drama == "死亡半区" or br.drama == "硬仗半区" or br.drama == "天胡上签", "应计算半区节目效果标签")
    V.assert(br.status == "registered" and EsportsApp.HasAlert(sE) == false, "刚报名应处于倒计时等待状态")

    -- 2. 推进 65 分钟触发 TickMinute -> ready + 推送右下角角标
    State.runtime.pendingEsportsNotice = nil
    GameEngine.AdvanceMinutes(65)
    V.assert(br.status == "ready" and EsportsApp.HasAlert(sE) == true, "65分钟后比赛应变为 ready 且亮起红点")
    V.assert(State.runtime.pendingEsportsNotice ~= nil, "到点应写入 pendingEsportsNotice")
    CornerPopupOverlay.Enqueue({
        kind = "esports",
        dedupeKey = "esports_ready",
        title = State.runtime.pendingEsportsNotice.title,
        sub = State.runtime.pendingEsportsNotice.sub,
    }, false)
    V.assert(CornerPopupOverlay.GetCurrentPayload() ~= nil and CornerPopupOverlay.GetCurrentPayload().kind == "esports",
        "右下角应成功弹出 esports 赛事提醒角标")
    CornerPopupOverlay.ClearAll()

    -- 3. 满战力横扫 8强 -> 半决赛 -> 总决赛夺冠
    local highRollRng = { Int = function(_, lo, hi) return hi end }
    local okR1 = EsportsApp.PlayCurrentRound(sE, highRollRng)
    V.assert(okR1 == true and br.round == 2 and br.qfWinners[2] == 3 and br.status == "playing", "8强赛胜出应晋级半决赛")
    local okR2 = EsportsApp.PlayCurrentRound(sE, highRollRng)
    V.assert(okR2 == true and br.round == 3 and br.sfWinners[1] == 3, "半决赛胜出应晋级总决赛")
    local cashBeforeFin = sE.cash
    local fameBeforeFin = State.GetFame(sE)
    sE.collection = sE.collection or { items = {}, claimedSets = {} }
    sE.collection.items.st_champ = { count = 1, firstDay = 1, bestValue = 150 }
    local okR3 = EsportsApp.PlayCurrentRound(sE, highRollRng)
    V.assert(okR3 == true and br.status == "done" and br.championSlot == 3 and br.placement == "冠军", "总决赛胜出应夺冠完赛")
    V.assert(sE.cash == cashBeforeFin + 1200 and State.GetFame(sE) == fameBeforeFin + 10, "夺冠应到账 ¥1200 与 +10 名气")
    V.assert(sE.p1.esports.titlesWon == 1 and sE.p1.tournament.titlesWon == 1, "夺冠次数与成就统计应同步累加")

    -- 4. 第4天自动开启下一届轮替，低战力首轮出局也能完整推演赛程
    sE.day = 4
    sE.p1.skill.boost = 5
    sE.p1.talents.levels.apm_master = 0
    sE.p1.talents.levels.macro_ops = 0
    sE.p1.talents.levels.rank_carry = 0
    local esNew = EsportsApp.Ensure(sE)
    V.assert(esNew.cycleIndex == 2 and esNew.bracket == nil, "第4天应自动刷新至第2届并允许新报名")
    local okReg2, br2 = EsportsApp.Register(sE, "boost", highRollRng)
    V.assert(okReg2 == true and br2 ~= nil, "第2届报名王者荣耀杯应成功")
    GameEngine.AdvanceMinutes(65)
    -- 仅对玩家给极低点(1)，AI全给90+确保稳健出局检验完整赛程树
    local seq = 0
    local loseRng = {
        Int = function(_, lo, hi)
            seq = seq + 1
            return (seq == 3) and lo or hi
        end,
    }
    -- 强制将4号位设为魔王级，确保即使第1/2滚点玩家也必然惜败
    br2.slots[4].strength = 95
    local okLose = EsportsApp.PlayCurrentRound(sE, { Int = function(_, lo, hi) return 50 end })
    V.assert(okLose == true and br2.status == "done" and br2.placement == "八强止步", "首轮惜败应直接完赛并推演完整赛程")
    V.assert(br2.sfWinners[1] ~= nil and br2.sfWinners[2] ~= nil and br2.championSlot ~= nil, "八强出局后半决赛与决赛胜者均应完整填充")

    -- 5. PhoneModal 打开/切页/关闭不报错（含未报名空态与待决出态调色板零nil检查）
    local UITheme = require("ui/UITheme")
    V.assert(type(UITheme.C.muted) == "table" and type(UITheme.C.textDim) == "table", "UITheme.C.muted / textDim 不可为 nil")
    V.assert(type(UITheme.PL.amber) == "table" and type(UITheme.PL.divider) == "table", "UITheme.PL.amber / divider 不可为 nil")

    local sEmpty = GameEngine.StartNewGame("street")
    PhoneModal.OpenApp("esports", "bracket")
    V.assert(PhoneModal.IsOpen() == true and PhoneModal.GetActiveApp() == "esports", "未报名时直达分组赛程应正常打开无nil")
    sEmpty.cash = 500
    EsportsApp.Register(sEmpty, "gold", { Int = function(_, lo, hi) return lo end })
    PhoneModal.OpenApp("esports", "bracket")
    V.assert(PhoneModal.GetActiveApp() == "esports", "报名后未开打状态（半决赛待决出）刷新赛程应无nil")

    PhoneModal.OpenApp("esports", "signup")
    V.assert(PhoneModal.IsOpen() == true and PhoneModal.GetActiveApp() == "esports", "PhoneModal 应能直达电竞赛事 APP")
    PhoneModal.OpenApp("esports", "bracket")
    V.assert(PhoneModal.GetActiveApp() == "esports", "切换分组赛程应保持正常打开")
    PhoneModal.Close()

    print("[PASS] B22 v66 电竞赛事 APP 逻辑、提醒与双页签 UI 闭环验证通过")
end

-- ---------------------------------------------------------------------------
-- B23) v67 每日精力分配与全副业精力消耗 + 防软死锁闭环校验
-- ---------------------------------------------------------------------------
do
    local EsportsApp = W.EsportsApp or require("phase1/EsportsApp")
    local fixedRng = { Int = function(_, lo, hi) return hi end, Next = function() return 0.1 end }

    -- 1. 闲鱼淘货：砍价(-2) -> 买入(-4) -> 卖出(-4软扣) + 低精力买单拦截
    local sBr = GameEngine.StartNewGame("street")
    sBr.cash = 2000
    sBr.p1.st.en = 50
    local br = Browser.Ensure(sBr)
    Browser.RefreshOffers(sBr, Rng.New(6701), true, false)
    local offer1 = br.offers[1]
    local preEn = sBr.p1.st.en
    Browser.HaggleOffer(sBr, offer1.uid, "cut15", Rng.New(6702))
    V.assert(sBr.p1.st.en == preEn - 2, "闲鱼砍价应消耗 2 点精力")
    if offer1.closed then offer1 = br.offers[2] end
    preEn = sBr.p1.st.en
    local okBrBuy, invBr = Browser.BuyOffer(sBr, offer1.uid)
    V.assert(okBrBuy and invBr, "闲鱼精力充足应成功买入")
    V.assert(sBr.p1.st.en == preEn - 4, "闲鱼下单买入应消耗 4 点精力")
    if invBr.isBlindBox and not invBr.unboxed then Browser.UnboxItem(sBr, invBr.uid, Rng.New(6703)) end
    local bidsBr = Browser.GenerateBids(sBr, invBr.uid, Rng.New(6704))
    V.assert(bidsBr and #bidsBr >= 1, "生成买家出价应成功")
    preEn = sBr.p1.st.en
    V.assert(Browser.AcceptBid(sBr, invBr.uid, 1) == true, "闲鱼卖出应成功")
    V.assert(sBr.p1.st.en == preEn - 4, "闲鱼卖出交割应消耗 4 点精力")

    -- 低精力拦截闲鱼买入，但不拦截0精力卖出防软死锁
    sBr.p1.st.en = 3
    local okBrLow = Browser.BuyOffer(sBr, br.offers[#br.offers].uid)
    V.assert(okBrLow == false, "精力不足 4 时必须拦截闲鱼下单买入")
    sBr.p1.st.en = 50
    local okBrBuy2, invBr2 = Browser.BuyOffer(sBr, br.offers[#br.offers].uid)
    V.assert(okBrBuy2 and invBr2, "恢复精力后闲鱼买入应成功")
    if invBr2.isBlindBox and not invBr2.unboxed then Browser.UnboxItem(sBr, invBr2.uid, Rng.New(6705)) end
    Browser.GenerateBids(sBr, invBr2.uid, Rng.New(6706))
    sBr.p1.st.en = 0
    V.assert(Browser.AcceptBid(sBr, invBr2.uid, 1) == true and sBr.p1.st.en == 0, "0精力时闲鱼卖出变现必须放行防软死锁")

    -- 2. 币行现货(SpotBuy -5 / SpotSell -2) + 旧接口(BuyCurrency -5 / Sell -2) + 防死锁
    local sMk = GameEngine.StartNewGame("street")
    sMk.cash = 2000
    sMk.p1.st.en = 50
    V.assert(Market.SpotBuy(sMk, "gold", 5) == true, "SpotBuy 应成功")
    V.assert(sMk.p1.st.en == 45, "币行 SpotBuy 应消耗 5 点精力")
    V.assert(Market.SpotSell(sMk, "gold", 2) == true, "SpotSell 应成功")
    V.assert(sMk.p1.st.en == 43, "币行 SpotSell 应消耗 2 点精力")
    sMk.p1.st.en = 4
    V.assert(Market.SpotBuy(sMk, "gold", 2) == false, "精力不足 5 时 SpotBuy 应被拦截")
    sMk.p1.st.en = 0
    V.assert(Market.SpotSell(sMk, "gold", 2) == true and sMk.p1.st.en == 0, "0精力时 SpotSell 变现必须放行")

    -- 3. 装备行(Buy -6 / Sell -3) + 拍卖行(Rumor -3 / Buy -6 / Sell -3) + 抢注(Snipe -6 / Sell -3)
    local sIm = GameEngine.StartNewGame("street")
    sIm.cash = 5000
    sIm.p1.st.en = 50
    V.assert(ItemMarket.Buy(sIm, "cs_case", 1) == true and sIm.p1.st.en == 44, "装备行 Buy 应消耗 6 点精力")
    V.assert(ItemMarket.Sell(sIm, "cs_case", 1) == true and sIm.p1.st.en == 41, "装备行 Sell 应消耗 3 点精力")
    sIm.p1.st.en = 5
    V.assert(ItemMarket.Buy(sIm, "cs_case", 1) == false, "精力不足 6 时装备行买入应被拦截")
    sIm.p1.st.en = 50
    ItemMarket.Buy(sIm, "cs_case", 1)
    sIm.p1.st.en = 0
    V.assert(ItemMarket.Sell(sIm, "cs_case", 1) == true and sIm.p1.st.en == 0, "0精力时装备行卖出变现必须放行")

    local sAu = GameEngine.StartNewGame("street")
    sAu.cash = 3000
    sAu.p1.st.en = 50
    local auD = AuctionFlip.Ensure(sAu, Rng.New(6707))
    local rumId = nil
    for k, _ in pairs(auD.rumors or {}) do rumId = k; break end
    if rumId then
        V.assert(AuctionFlip.InspectRumor(sAu, rumId, Rng.New(6708)) == true and sAu.p1.st.en == 47, "拍卖行查风声应消耗 3 点精力")
    end
    sAu.p1.st.en = 50
    V.assert(AuctionFlip.Buy(sAu, "mat_protect", 2, Rng.New(6709)) == true and sAu.p1.st.en == 44, "拍卖行买入应消耗 6 点精力")
    V.assert(AuctionFlip.Sell(sAu, "mat_protect", "all", Rng.New(6710)) == true and sAu.p1.st.en == 41, "拍卖行卖出应消耗 3 点精力")
    sAu.p1.st.en = 5
    V.assert(AuctionFlip.Buy(sAu, "mat_protect", 2, Rng.New(6711)) == false, "精力不足 6 时拍卖行买入应被拦截")
    sAu.p1.st.en = 50
    AuctionFlip.Buy(sAu, "mat_protect", 1, Rng.New(6712))
    sAu.p1.st.en = 0
    V.assert(AuctionFlip.Sell(sAu, "mat_protect", "all", Rng.New(6713)) == true and sAu.p1.st.en == 0, "0精力时拍卖行清仓变现必须放行")

    local sSn = GameEngine.StartNewGame("street")
    sSn.cash = 1500
    sSn.p1.st.en = 50
    local snD = IdSniper.Ensure(sSn, Rng.New(6714))
    local snCostPre = sSn.p1.st.en
    IdSniper.AttemptSnipe(sSn, snD.offers[1].uid, { Next = function() return 0.01 end })
    V.assert(sSn.p1.st.en == snCostPre - 6, "新游抢注 AttemptSnipe 应消耗 6 点精力")
    if #sSn.p1.idSniper.holdings > 0 then
        sSn.p1.st.en = 0
        V.assert(IdSniper.SellHolding(sSn, sSn.p1.idSniper.holdings[1].uid, fixedRng) == true and sSn.p1.st.en == 0,
            "0精力时抢注卖号变现必须放行")
    end
    sSn.p1.st.en = 5
    V.assert(IdSniper.AttemptSnipe(sSn, snD.offers[2].uid, fixedRng) == false, "精力不足 6 时抢注应被拦截")

    -- 4. 电竞赛事每轮出战精力扣除 (-12 / -14 / -16) 与低精力拦截
    local sEs = GameEngine.StartNewGame("street")
    sEs.cash = 500
    sEs.p1.skill.gold = 95
    sEs.p1.talents.levels.apm_master = 5
    sEs.p1.talents.levels.macro_ops = 5
    sEs.p1.talents.levels.rank_carry = 5
    local _, brEs = EsportsApp.Register(sEs, "gold", { Int = function(_, lo, hi) return lo end })
    GameEngine.AdvanceMinutes(65)
    sEs.p1.st.en = 10
    local okLowEs, errLowEs = EsportsApp.PlayCurrentRound(sEs, fixedRng)
    V.assert(okLowEs == false and errLowEs == "精力不足" and brEs.round == 1, "8强战精力不足12应拒绝出战并保留轮次")
    sEs.p1.st.en = 50
    V.assert(EsportsApp.PlayCurrentRound(sEs, fixedRng) == true and sEs.p1.st.en == 38, "8强赛出战应精准扣除 12 点精力")
    V.assert(EsportsApp.PlayCurrentRound(sEs, fixedRng) == true and sEs.p1.st.en == 24, "半决赛出战应精准扣除 14 点精力")
    V.assert(EsportsApp.PlayCurrentRound(sEs, fixedRng) == true and sEs.p1.st.en == 8,  "总决赛出战应精准扣除 16 点精力")

    -- 5. 闲鱼每日限购(3+广告1) + 刷新3次上限(-3精) + 阶梯精力 + 拍卖批量/装备高价/抢注退65%
    local AdService = W.AdService or require("core/AdService")
    local sLim = GameEngine.StartNewGame("street")
    sLim.day = 5
    sLim.cash = 50000
    sLim.p1.st.en = 100
    local brLim = Browser.Ensure(sLim)
    Browser.RefreshOffers(sLim, Rng.New(6715), true, false)

    -- 验证主动换一批 3 次上限及每次扣 3 精力
    for k = 1, 3 do
        local e0 = sLim.p1.st.en
        local rOk = Browser.RefreshOffers(sLim, Rng.New(6720 + k), true, true)
        V.assert(rOk ~= nil and sLim.p1.st.en == e0 - 3, "第" .. k .. "次换一批应扣 3 精力")
    end
    local rBlock, rMsg = Browser.RefreshOffers(sLim, Rng.New(6729), true, true)
    V.assert(rBlock == nil and rMsg == "刷新次数已用完", "第4次换一批必须被每日上限拦截")

    -- 每日限淘 3 次 + 第 4 次被拦（旧看广告扩容额度接口已随广告整改下线）
    sLim.p1.st.en = 100
    for k = 1, 3 do
        local okK = Browser.BuyOffer(sLim, brLim.offers[1].uid)
        V.assert(okK == true, "第" .. k .. "单基础限额内应成功买入")
    end
    local u0, c0, rem0 = Browser.GetDailyBuyQuota(sLim)
    V.assert(u0 == 3 and c0 == 3 and rem0 == 0, "买满3单后日限额应显示 3/3")
    local okOver3, msgOver3 = Browser.BuyOffer(sLim, brLim.offers[1].uid)
    V.assert(okOver3 == false and msgOver3 == "日限已满", "第4单应被每日限额拦截")

    -- 闲鱼大件高阶精力 + 拍卖行批量精力 + 装备行高值精力 + 抢注失败退 65%
    V.assert(Browser.GetBuyEnergyCost(300) == 4 and Browser.GetBuyEnergyCost(800) == 8 and Browser.GetBuyEnergyCost(1500) == 12,
        "闲鱼按货值阶梯耗精档位异常")
    V.assert(AuctionFlip.GetBuyEnergyCost(12) == 10, "拍卖行扫货12件应需 10 精力")
    sAu.p1.st.en = 50
    V.assert(AuctionFlip.Buy(sAu, "mat_protect", 12, Rng.New(6730)) == true and sAu.p1.st.en == 40, "拍卖扫12件应实扣10精力")
    V.assert(ItemMarket.GetBuyEnergyCost(2600) == 12 and ItemMarket.GetBuyEnergyCost(15000) == 18, "装备行按货值分档精力异常")
    sIm.p1.st.en = 50
    local srPet2 = ItemMarket.GetSeries(sIm, "cbg_pet"); srPet2.price = 2600
    V.assert(ItemMarket.Buy(sIm, "cbg_pet", 1) == true and sIm.p1.st.en == 38, "买入 ¥2600 神兽应扣除 12 精力")

    local sSnFail = GameEngine.StartNewGame("street")
    sSnFail.cash = 1000; sSnFail.p1.st.en = 50
    local snO = IdSniper.Ensure(sSnFail, Rng.New(6731)).offers[1]
    local preFailCash = sSnFail.cash
    local _, wonSn = IdSniper.AttemptSnipe(sSnFail, snO.uid, { Next = function() return 0.99 end })
    local expRefund = math.floor(snO.cost * 0.65 + 0.5)
    V.assert(wonSn == false and sSnFail.cash == preFailCash - (snO.cost - expRefund),
        "新游抢注失败应退回 65% 准备金(仅损35%渠道费)")

    print("[PASS] B23 v67 全副业每日精力消耗梯度、限额广告加购与防死锁闭环验证通过")
end

-- ---------------------------------------------------------------------------
-- B24) v68 红包群解散清角标回归 + 电竞赛事仪式感对战弹窗与胜负反馈闭环
-- ---------------------------------------------------------------------------
do
    local RedPacketGroup = W.RedPacketGroup
    local CornerPopupOverlay = W.CornerPopupOverlay
    local EsportsApp = W.EsportsApp
    local EsportsBattleModal = W.EsportsBattleModal
    local State = W.State
    local Rng = { New = function(seed)
        local x = seed or 12345
        return {
            Next = function()
                x = (x * 1664525 + 1013904223) % 4294967296
                return x / 4294967296
            end,
            Int = function(_, lo, hi)
                x = (x * 1664525 + 1013904223) % 4294967296
                local u = x / 4294967296
                return lo + math.floor(u * (hi - lo + 1))
            end,
        }
    end }

    -- 1. 红包群解散后绝不残留 rp_drop 右下角弹窗（含排队中被阻塞场景）
    CornerPopupOverlay.ClearAll()
    State.ClearRuntime()
    local sRp = GameEngine.StartNewGame("street")
    sRp.day = 3; sRp.minute = 14 * 60
    RedPacketGroup.JoinAfterAd(sRp, Rng.New(6801))
    local pkt1 = RedPacketGroup.DropPacket(sRp, Rng.New(6802), true)
    V.assert(pkt1 ~= nil and RedPacketGroup.HasOpenPacket(sRp) == true, "发包后应存在待领红包")
    V.assert(State.runtime.pendingRedPacketDrop ~= nil, "应产生 pendingRedPacketDrop")
    State.runtime.pendingRedPacketDrop = nil
    CornerPopupOverlay.Enqueue({
        kind = "phone", priority = 1, dedupeKey = "rp_drop",
        tag = "大佬庆功群 · 新红包", title = "测试包", sub = "抢包",
    }, true) -- 阻塞态入队
    V.assert(CornerPopupOverlay.GetQueueSize() >= 1, "阻塞态下 rp_drop 应暂存队列")

    RedPacketGroup.OnEnergyCycleEnd(sRp)
    V.assert(RedPacketGroup.HasOpenPacket(sRp) == false, "周期解散后 HasOpenPacket 必须为 false")
    V.assert(State.runtime.pendingRedPacketDrop == nil and State.runtime.clearRpDropPopup == true,
        "周期解散后必须清除待推红包并标记清角标")
    if State.runtime.clearRpDropPopup or not RedPacketGroup.HasOpenPacket(sRp) then
        State.runtime.clearRpDropPopup = false
        CornerPopupOverlay.ClearByKey("rp_drop")
    end
    CornerPopupOverlay.Update(0.1, false)
    V.assert(CornerPopupOverlay.GetQueueSize() == 0 and CornerPopupOverlay.GetCurrentPayload() == nil,
        "解散并解除阻塞后绝不可再弹出残留 rp_drop")

    -- 2. 超时过期场景（末轮发出后不再发新包）同样清空 unread 与角标标记
    State.ClearRuntime()
    local sExp = GameEngine.StartNewGame("street")
    sExp.day = 3; sExp.minute = 14 * 60
    RedPacketGroup.JoinAfterAd(sExp, Rng.New(6803))
    local pktExp = RedPacketGroup.DropPacket(sExp, Rng.New(6804), true)
    V.assert(pktExp ~= nil and RedPacketGroup.HasOpenPacket(sExp) == true, "开包后应有活跃红包")
    sExp.p1.redPacketGroup.sentRounds = sExp.p1.redPacketGroup.totalRounds
    sExp.minute = 16 * 60
    RedPacketGroup.TickMinute(sExp, Rng.New(6805), false)
    V.assert(RedPacketGroup.HasOpenPacket(sExp) == false and sExp.p1.redPacketGroup.unread == false,
        "红包超时过期后 unread 与 HasOpenPacket 均应归零")
    V.assert(State.runtime.clearRpDropPopup == true, "红包全过期应置 clearRpDropPopup")
    State.ClearRuntime()

    -- 3. EsportsApp PrepareRoundBattle / CommitRoundBattle 悬念分段与逐轮名气验证
    local sB = GameEngine.StartNewGame("street")
    sB.cash = 1000
    sB.p1.st.en = 100
    sB.p1.skill.gold = 95
    sB.p1.talents.levels.apm_master = 5
    sB.p1.talents.levels.macro_ops = 5
    sB.p1.talents.levels.rank_carry = 5
    local hiRng = { Int = function(_, lo, hi) return hi end }
    local okReg, brB = EsportsApp.Register(sB, "gold", hiRng)
    V.assert(okReg and brB ~= nil, "v68 毒奶粉报名应成功")
    GameEngine.AdvanceMinutes(65)

    local f0 = State.GetFame(sB)
    local okP1, plan1 = EsportsApp.PrepareRoundBattle(sB, hiRng)
    V.assert(okP1 and plan1 and #(plan1.phases or {}) == 3, "8强战应生成 3 阶段悬念脚本")
    local okC1 = EsportsApp.CommitRoundBattle(sB, plan1)
    V.assert(okC1 and brB.round == 2 and State.GetFame(sB) == f0 + 2, "8强胜出应立即增加 +2 名气")
    -- 幂等重提交不得重复加名气
    EsportsApp.CommitRoundBattle(sB, plan1)
    V.assert(State.GetFame(sB) == f0 + 2, "CommitRoundBattle 二次调用不得重复发奖")

    -- 4. UI 对战弹窗 Update(dt) 自动推进与 Skip 闭环
    V.assert(EsportsBattleModal ~= nil, "main.lua 应导出 EsportsBattleModal")
    local okOpen, modalPlan = EsportsBattleModal.OpenBattle(sB, hiRng)
    V.assert(okOpen and modalPlan and EsportsBattleModal.IsOpen() and EsportsBattleModal.GetStage() == "fighting",
        "打开半决赛对战弹窗应处于 fighting 态")
    for _ = 1, 50 do
        EsportsBattleModal.Update(0.1)
    end
    V.assert(EsportsBattleModal.GetStage() == "result", "推进 5 秒后对战弹窗应自动进入 result 态")
    V.assert(brB.round == 3 and State.GetFame(sB) == f0 + 5, "半决赛胜出应再增 +3 名气并进决赛")
    EsportsBattleModal.Close()
    V.assert(EsportsBattleModal.IsOpen() == false, "关闭对战弹窗后 IsOpen 应为 false")

    -- 决赛使用 Skip 直接快进拿冠
    local cashPre3 = sB.cash
    local famePre3 = State.GetFame(sB)
    sB.collection = sB.collection or { items = {}, claimedSets = {} }
    sB.collection.items.st_champ = { count = 1, firstDay = 1, bestValue = 150 }
    local okOpen3 = EsportsBattleModal.OpenBattle(sB, hiRng)
    V.assert(okOpen3 and EsportsBattleModal.GetStage() == "fighting", "决赛应成功拉起战斗弹窗")
    EsportsBattleModal.Skip()
    V.assert(EsportsBattleModal.GetStage() == "result" and brB.status == "done" and brB.placement == "冠军",
        "Skip 应直达冠军结算态")
    V.assert(sB.cash == cashPre3 + 1200 and State.GetFame(sB) == famePre3 + 10,
        "总决赛夺冠应结算 ¥1200 与 +10 名气")
    EsportsBattleModal.Close()

    -- 5. 落败提分建议精准诊断验证
    local sL = GameEngine.StartNewGame("street")
    sL.day = 4; sL.cash = 1000; sL.p1.st.en = 100
    sL.p1.skill.boost = 12
    sL.p1.talents.levels.apm_master = 0
    sL.p1.talents.levels.macro_ops = 2
    sL.p1.talents.levels.rank_carry = 3
    local _, brL = EsportsApp.Register(sL, "boost", hiRng)
    GameEngine.AdvanceMinutes(65)
    brL.slots[4].strength = 96
    local okPL, planL = EsportsApp.PrepareRoundBattle(sL, { Int = function() return 50 end })
    V.assert(okPL and planL.won == false and #(planL.tips or {}) >= 2, "落败应生成至少 2 条提分建议")
    V.assert(string.find(planL.tips[1], "农药峡谷", 1, true) ~= nil, "建议1应指向当前比赛游戏熟练度")
    V.assert(string.find(planL.tips[2], "极速手速流", 1, true) ~= nil, "建议2应指向最低技能项")
    EsportsApp.CommitRoundBattle(sL, planL)
    V.assert(brL.status == "done" and brL.placement == "八强止步", "首轮落败提交后应完赛")

    print("[PASS] B24 v68 红包解散清角标 + 电竞赛事仪式感对战过程与胜负反馈闭环验证通过")
end

-- ---------------------------------------------------------------------------
-- B25) v69 7项体验升级与Bugfix（网卡入卡、爆装分档、我的资产、夜班门槛、过场动画、派单清角标、盘店进度）
-- ---------------------------------------------------------------------------
do
    local EventsP1 = require("config/EventsP1")
    local OrderGroup = W.OrderGroup or require("phase1/OrderGroup")
    local LootDropOverlay = W.LootDropOverlay or require("ui/LootDropOverlay")
    local SleepCutsceneOverlay = W.SleepCutsceneOverlay
    local PanDianGoalModal = W.PanDianGoalModal
    local NightShift = W.NightShift or require("phase1/NightShift")
    local CornerPopupOverlay = W.CornerPopupOverlay

    -- 1. 捡到网卡选择充自己卡上必须增加 cardBalance 而非 cash
    local cardEv = nil
    for _, ev in ipairs(EventsP1.LIST or {}) do
        if ev.id == "p1_found_card" then cardEv = ev; break end
    end
    V.assert(cardEv ~= nil and cardEv.choices and cardEv.choices[2], "缺少 p1_found_card 事件")
    local sCard = GameEngine.StartNewGame("street")
    local cash0, card0 = sCard.cash, sCard.p1.cardBalance
    State.runtime.activeEvent = cardEv
    GameEngine.ResolveEventChoice(2)
    V.assert(sCard.p1.cardBalance == card0 + 22 and sCard.cash == cash0,
        "捡到网卡充卡上必须增加 cardBalance +22 且现金不变")

    -- 2. 爆装价值分档 + 弹窗互斥避让
    V.assert(LootDropOverlay.ClassifyTierLevel("purple", 18) == 1, "¥18紫装应归1档")
    V.assert(LootDropOverlay.ClassifyTierLevel("gold", 68) == 2, "¥68金装应归2档")
    V.assert(LootDropOverlay.ClassifyTierLevel("red", 240) == 3, "¥240大红神装应归3档")
    LootDropOverlay.ForcePreview({ name = "神兵", tier = "red", estCash = 240 }, 0.4)
    LootDropOverlay.SetSuppressed(true)
    V.assert(LootDropOverlay.IsSuppressed() == true, "非独占电脑屏时爆装层应被抑制避让")
    LootDropOverlay.SetSuppressed(false)
    LootDropOverlay.Clear()
    W.AudioService.Play("wb_mythic")

    -- 3. 去出金直达「我的资产」且按钮文本已更名
    local sMkt = GameEngine.StartNewGame("street")
    sMkt.p1.wallets.gold = 25
    PhoneModal.OpenApp("market", "owned", "gold")
    V.assert(PhoneModal.IsOpen() and PhoneModal.GetActiveApp() == "market", "OpenApp market/owned 应打开行情页")
    PhoneModal.Close()

    -- 4. 顶夜班网管第1-2天及好感未达标(35)不可顶班
    local sNs = GameEngine.StartNewGame("street")
    sNs.day = 1; sNs.minute = 21 * 60 + 30; sNs.p1.st.en = 90
    local okD1 = NightShift.CanStart(sNs)
    V.assert(okD1 == false, "第1天开局绝不可直接顶夜班")
    sNs.day = 3; sNs.p1.suwanqing.trust = 24
    local okLowT = NightShift.CanStart(sNs)
    V.assert(okLowT == false, "第3天晚晴好感<35不可顶夜班")
    sNs.p1.suwanqing.trust = 35
    local okPassT = NightShift.CanStart(sNs)
    V.assert(okPassT == true, "第3天晚晴好感>=35夜间应开放顶夜班")

    -- 5. 全屏渐变休息过场动画状态机（4地点 + 5阶段流转）
    for _, loc in ipairs({ "seat", "hostel", "bath", "home" }) do
        local scMeta = SleepCutsceneOverlay.GetSceneMeta(loc)
        V.assert(scMeta and scMeta.nightImg and scMeta.morningImg, "缺少休息过场双图: " .. loc)
    end
    local cbFired = false
    SleepCutsceneOverlay.Play("bath", nil, function() cbFired = true end)
    V.assert(SleepCutsceneOverlay.IsOpen() == true, "Play 后应打开休息过场")
    for _ = 1, 25 do SleepCutsceneOverlay.Update(0.1) end
    V.assert(SleepCutsceneOverlay.GetStage() == "crossfade", "2.5s 处应处于平滑交叉渐变阶段")
    for _ = 1, 15 do SleepCutsceneOverlay.Update(0.1) end
    V.assert(SleepCutsceneOverlay.GetStage() == "morning", "4.0s 处应处于晨起阶段")
    for _ = 1, 20 do SleepCutsceneOverlay.Update(0.1) end
    V.assert(SleepCutsceneOverlay.IsOpen() == false and cbFired == true, "过场完结应自动关闭并回调")

    -- 6. QQ 派单群最后1单被抢后清角标，且进群保护手速窗 >= 6s
    CornerPopupOverlay.ClearAll()
    State.ClearRuntime()
    local sOg = GameEngine.StartNewGame("street")
    sOg.day = 3; sOg.minute = 15 * 60
    local fakeOrd = { uid = 9991, title = "测试急单", gameKey = "boost", reward = 88, deposit = 20, duration = 60, winPct = 85 }
    sOg.p1.boostDispatch.offers = { fakeOrd }
    OrderGroup.OnOrderPosted(sOg, fakeOrd, { Int = function(_, lo) return lo end })
    CornerPopupOverlay.Enqueue({ kind = "phone", priority = 2, dedupeKey = "qq_group", tag = "派单", title = "急单", sub = "抢" }, true)
    OrderGroup.SnatchByNpc(sOg, fakeOrd, { Int = function(_, lo) return lo end })
    V.assert(OrderGroup.CountOpenOffers(sOg) == 0 and State.runtime.clearGroupOrderPopup == true,
        "群内无剩余急单时必须标记 clearGroupOrderPopup")
    if State.runtime.clearGroupOrderPopup or OrderGroup.CountOpenOffers(sOg) == 0 then
        State.runtime.clearGroupOrderPopup = false
        CornerPopupOverlay.ClearByKey("qq_group")
    end
    V.assert(CornerPopupOverlay.GetQueueSize() == 0, "清空后排队 qq_group 角标应归零")

    -- 7. 盘店蓝图每日资产快照与弹窗开闭零报错
    local sPg = GameEngine.StartNewGame("street")
    V.assert(#(sPg.p1.assetHistory or {}) >= 1, "开局应初始化第1天资产快照")
    sPg.day = 2; sPg.cash = 4200; State.RecordAssetSnapshot(sPg)
    sPg.day = 3; sPg.cash = 12800; State.RecordAssetSnapshot(sPg)
    V.assert(#sPg.p1.assetHistory == 3, "跨3天应累积3条每日资产成长记录")
    V.assert(PanDianGoalModal.Open() == true and PanDianGoalModal.IsOpen() == true, "盘店进度弹窗应正常打开")
    PanDianGoalModal.Refresh()
    PanDianGoalModal.Close()
    V.assert(PanDianGoalModal.IsOpen() == false, "盘店进度弹窗应正常关闭")

    print("[PASS] B25 v69 7项体验升级与防碰撞闭环验证通过")
end

-- ---------------------------------------------------------------------------
-- B26) v70 股份制入股、>10%管理员进二阶段、>50%晋升老板与每5天分红闭环
-- ---------------------------------------------------------------------------
do
    local PanDian = W.PanDian or require("phase1/PanDian")
    local CafeSim = W.CafeSim or require("phase2/CafeSim")
    local PanDianGoalModal = W.PanDianGoalModal

    -- 1. 参考估值100万/老股60%，满尽调好感可谈至70万底线（1%约¥4,200，履历4档再减¥200）
    local s = GameEngine.StartNewGame("street")
    PanDian.RecomputeTerms(s)
    V.assert(s.pandian.askPrice == 1000000 and s.pandian.negotiatedPrice == 1000000, "网吧开局参考估值应为100万")
    s.npcs.laowang.trust = 100
    s.cash = 100000
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do
        PanDian.Investigate(s, inv.key)
    end
    PanDian.RecomputeTerms(s)
    local driftNow = s.pandian.valuationDrift or 0
    V.assert(s.pandian.negotiatedPrice == 700000 + driftNow and s.pandian.pricePerShare == 4200,
        "全线索+满好感谈后估值应触底70万底线、1%老股¥4,200，实际=" .. tostring(s.pandian.negotiatedPrice) .. "/" .. tostring(s.pandian.pricePerShare))

    -- 隔离图鉴首发现/套装奖励，仅校验股份认购扣款本身
    for _, it in ipairs(require("phase1/Collection").ITEMS) do
        s.collection.items[it.id] = { count = 1, firstDay = 1, bestValue = 1 }
    end
    local cashBefore = s.cash
    local ok1, info1 = GameEngine.BuyCafeShares(5)
    V.assert(ok1 and info1.sharePct == 5 and s.phase == 1, "持股5%(<10%)应仍留在一阶段")
    V.assert(s.cash == cashBefore - 5 * 4200, "认购5%应准确扣除 ¥21,000")
    V.assert(State.TotalAssets(s) >= s.cash + 5 * s.pandian.marketPricePerShare, "总资产必须按每股参考市值计入已购网吧股权")

    -- 2. 一阶段每 5 天分红与同日防重入
    local divTotal = 0
    for d = 2, 5 do
        s.day = d
        local paid, amt = PanDian.OnDayPassed(s, 0, nil)
        V.assert(not paid and amt == 0, "第1..4天不应提前发分红，day=" .. d)
    end
    s.day = 6
    local cPreDiv = s.cash
    -- 使用固定随机倍率0.9167（24000*(0.92+0.9167*0.16)=24200, 5%=1210）确保可复现
    local fixedRng = { Next = function() return 0.5 end }
    local paid5, amt5 = PanDian.OnDayPassed(s, 0, fixedRng)
    local expectDiv = math.floor(math.floor(PanDian.P1_DIVIDEND_POOL * 1.0 + 0.5) * 5 / 100 + 0.5)
    V.assert(paid5 and amt5 == expectDiv, "5%持股一阶段第5天应派发精准分红 ¥" .. expectDiv .. "，实际=" .. tostring(amt5))
    V.assert(s.cash == cPreDiv + expectDiv, "分红现金必须精确到账")
    divTotal = divTotal + amt5
    local dupPaid, dupAmt = PanDian.OnDayPassed(s, 0, nil)
    V.assert(not dupPaid and dupAmt == 0, "同一游戏日多次调用 OnDayPassed 不得重复分红")

    -- 3. 增持至30%触发管理员二阶段，持股5%→30%需补25%
    s.cash = 500000
    local okMgr, infoMgr = GameEngine.BuyCafeShares(25)
    V.assert(okMgr and infoMgr.sharePct == 30 and infoMgr.enteredPhase2 == true,
        "持股从5%增至30%必须触发进入二阶段")
    V.assert(s.phase == 2 and s.chapter == 5, "进二阶段后 phase=2, chapter=5")
    V.assert(s.pandian.bossPromoted == false and PanDian.GetRoleInfo(s).id == "manager",
        "30%应为网吧管理员而非老板")
    V.assert(CafeSim.GetBossTitle(s) == "网吧管理员", "管理期头衔应为网吧管理员")
    s.p2.companyCash = 100000
    V.assert(CafeSim.AdjustPrice(s, "hall", "day", 1) == true, "管理员二阶段可正常调价")
    V.assert(CafeSim.BuyUpgrade(s, "periph") == true, "管理员二阶段可正常买升级")
    V.assert(CafeSim.HireStaff(s, "clerk_a") == true, "管理员二阶段可正常雇员工")

    -- 4. 二阶段管理期老王抽成 & 5 日分红核算（从公司公账派发）
    local cutMgr = PanDian.GetLaoWangCutRate(s)
    V.assert(math.abs(cutMgr - (0.70 * 0.35)) < 0.001, "30%管理期老王抽成率应为 (1-30%)*35%")
    local gotDivP2 = false
    for i = 1, 5 do
        CafeSim.StartDay(s)
        s.p2.daily.revSeat = 4000
        local rep = CafeSim.FinishDay(s, GameEngine.rng)
        if rep.dividendPaid and rep.dividendPaid > 0 then
            gotDivP2 = true
            V.assert(rep.dividendPaid >= 100, "二阶段5日分红到账应 >= ¥100")
        end
    end
    V.assert(gotDivP2, "二阶段连续营业5天内应触发一次5日分红")

    -- 5. 二阶段增持至 >50%（51%）晋升老板、老王抽成骤降、100% 独资 0 抽成
    s.cash = 500000
    local okBoss, infoBoss = GameEngine.BuyCafeShares(21)
    V.assert(okBoss and infoBoss.sharePct == 51 and infoBoss.promotedBoss == true,
        "持股从30%增至51%(>50%)必须触发晋升网吧老板")
    V.assert(s.pandian.bossPromoted == true and s.achievements.new_boss == true, "晋升老板后必须激活 bossPromoted 与 new_boss 成就")
    local cutBoss = PanDian.GetLaoWangCutRate(s)
    V.assert(math.abs(cutBoss - (0.49 * 0.20)) < 0.001, "51%老板期老王抽成率应骤降至 (1-51%)*20%")

    local okFull, infoFull = GameEngine.BuyCafeShares(49)
    V.assert(okFull and infoFull.sharePct == 100 and PanDian.GetLaoWangCutRate(s) == 0,
        "增持至100%独资后老王抽成必须归零")

    -- 6. PanDianGoalModal 一二阶段均可用 & 旧存档迁移兼容
    V.assert(PanDianGoalModal.Open() == true and PanDianGoalModal.IsOpen() == true,
        "二阶段也可打开极速网吧股份蓝图弹窗")
    PanDianGoalModal.Refresh()
    PanDianGoalModal.Close()

    local oldSaveP2 = State.New()
    oldSaveP2.phase = 2
    oldSaveP2.pandian.sharePct = nil
    oldSaveP2.pandian.debtLeft = 10000
    local migrated = State.Migrate(oldSaveP2)
    V.assert(migrated.pandian.sharePct == 51 and migrated.pandian.debtLeft == 0 and migrated.pandian.bossPromoted == true,
        "旧版有余债二阶段存档迁移后应视为51%控股老板且余债清零")

    print("[PASS] B26 v70 股份制入股/管理晋升/老板控股与5日分红闭环通过")
end

-- ---------------------------------------------------------------------------
-- B27) 整改方案 Batch 1 回归测试（P0-1, P0-3, P0-4, B1, D1, B7）
-- ---------------------------------------------------------------------------
do
    local P2Data = require("config/Phase2Data")
    local MiniPlayEngine = require("phase1/MiniPlayEngine")
    local RedPacketGroup = require("phase1/RedPacketGroup")

    -- 1. P0-1: 二阶段无盘系统/扩店区 1 级起步 + 购买真扣 7500/55000 + 旧档迁移兼容
    local sP01 = GameEngine.StartNewGame("street")
    GameEngine.state = sP01
    sP01.cash = 500000
    V.assert(GameEngine.BuyCafeShares(51) == true and sP01.phase == 2, "P0-1: 认购51%股份进入二阶段应成功")
    sP01.p2.companyCash = 100000
    V.assert(sP01.p2.upgrades.diskless == 1 and sP01.p2.upgrades.expand == 1,
        "P0-1: 新开二阶段 diskless 与 expand 必须从 1 级起步")
    local cashPreD = State.GetCompanyCash(sP01)
    V.assert(CafeSim.BuyUpgrade(sP01, "diskless") == true, "P0-1: 购买无盘系统应成功")
    V.assert(cashPreD - State.GetCompanyCash(sP01) == 7500, "P0-1: 购买无盘系统应精准扣除 ¥7,500")
    local cashPreE = State.GetCompanyCash(sP01)
    V.assert(CafeSim.BuyUpgrade(sP01, "expand") == true, "P0-1: 购买扩店区应成功")
    V.assert(cashPreE - State.GetCompanyCash(sP01) == 55000, "P0-1: 购买扩店区应精准扣除 ¥55,000")
    local legSave = State.New()
    legSave.phase = 2
    legSave.p2 = legSave.p2 or {}
    legSave.p2.upgrades = { pc = 1, periph = 1, monitor = 1, ac = 1, diskless = 0, expand = 1 }
    legSave.p2._upgSchemaV2 = nil
    local migLeg = State.Migrate(legSave)
    V.assert(migLeg.p2.upgrades.diskless == 1 and migLeg.p2.upgrades.expand == 2 and migLeg.p2._upgSchemaV2 == true,
        "P0-1: 旧版升级档迁移应将 diskless/expand 各顺延 +1 并打上 schemaV2 标记")

    -- 2. P0-3: 工作室加餐 12 小时额外产出必须大于加餐花费
    local sStu = GameEngine.StartNewGame("street")
    sStu.cash = 50000
    Crew.Ensure(sStu)
    local mStu = Crew.CANDIDATES[1]
    sStu.p1.crew.members = { {
        id = mStu.id, name = mStu.name, spec = mStu.spec, specScore = 82, tech = 82,
        morale = 80, stamina = 80, maxStamina = 100, loyalty = 90,
        contract = "fair", share = 0.50,
    } }
    local stStu = Studio.Ensure(sStu)
    stStu.unlocked = true
    stStu.seats = 1
    stStu.assignedIds = { mStu.id }
    stStu.moraleBuffHours = 0
    local rateBase = Studio.CalcHourlyRate(sStu)
    local cPreFeed = sStu.cash
    V.assert(Studio.FeedWorkers(sStu) == true, "P0-3: 工作室加餐应成功")
    local feedCost = cPreFeed - sStu.cash
    local rateBuff = Studio.CalcHourlyRate(sStu)
    V.assert((rateBuff - rateBase) * 12 > feedCost,
        string.format("P0-3: 12h加餐增量 %.1f 必须大于加餐成本 %.1f", (rateBuff - rateBase) * 12, feedCost))

    -- 3. P0-4: 押金在途不计入收支，成单仅将 pay 计为收入、支出=0
    local sDep = GameEngine.StartNewGame("street")
    sDep.cash = 500
    sDep.p1.cardBalance = 200
    sDep.p1.pcOnline = true
    sDep.p1.st = { en = 100, fu = 100, mo = 90, he = 100, hy = 100 }
    sDep.p1.dailyLedger = nil
    State.EnsureDailyLedger(sDep)
    sDep.p1.boostDispatch = {
        offers = {},
        active = {
            id = "qa_p04", gameKey = "boost", title = "QA测试代练单",
            deposit = 40, reward = 90, duration = 60, slices = 1,
            baseWinRate = 1.0, winPct = 100, expiresAt = 99999,
        },
        nextOfferAt = 99999,
    }
    local cashPreOrder = sDep.cash
    V.assert(Work.OpenWindow(sDep, "boost") == true, "P0-4: 接下代练单开窗应成功")
    V.assert(State.GetHeldDeposits(sDep) == 40, "P0-4: 进行中订单在途押金应为 ¥40")
    V.assert(math.floor(sDep.p1.dailyLedger.expense or 0) == 0, "P0-4: 暂扣押金不得记入当日支出")
    local wDep = sDep.p1.windows[1]
    V.assert(wDep ~= nil, "P0-4: 应成功打开代练窗口")
    Work.AdvanceBoostOrderOneStep(sDep, wDep, 0, { Next = function() return 0.01 end })
    local actualPay = sDep.cash - cashPreOrder
    V.assert(State.GetHeldDeposits(sDep) == 0, "P0-4: 完单退押后在途押金应归零")
    V.assert(actualPay >= 90 and math.floor(sDep.p1.dailyLedger.income or 0) == actualPay,
        string.format("P0-4: 成单退押时当日收入应精确等于纯报酬 ¥%d（不含押金¥40），实际=%d", actualPay, math.floor(sDep.p1.dailyLedger.income or 0)))
    V.assert(math.floor(sDep.p1.dailyLedger.expense or 0) == 0,
        "P0-4: 成单退押时当日支出应为 ¥0，实际=" .. tostring(sDep.p1.dailyLedger.expense))

    -- 4. B1: 装饰自动掉落封顶紫色，严禁金/红或大红物品名
    local bigRedSet = {}
    for _, nm in ipairs(Games.RAID_BIG_REDS or {}) do bigRedSet[nm] = true end
    local sB1 = GameEngine.StartNewGame("street")
    local rngB1 = Rng.New(2026)
    for i = 1, 200 do
        local drop = MiniPlayEngine.RollAutoShowDrop(sB1, "raid", rngB1)
        V.assert(drop.tier ~= "gold" and drop.tier ~= "red",
            "B1: 装饰自动掉落严禁出金卡/红卡，第" .. i .. "次=" .. tostring(drop.tier))
        V.assert(not bigRedSet[drop.name],
            "B1: 装饰自动掉落禁止复用大红名，发现=" .. tostring(drop.name))
    end

    -- 5. D1: 6大游戏实况事件池均>=30条且连续20抽不重复
    local gKeys = { "gold", "raid", "boost", "companion", "private", "account" }
    local sD1 = GameEngine.StartNewGame("street")
    sD1.day = 15
    local rngD1 = Rng.New(3030)
    for _, gk in ipairs(gKeys) do
        local pool = LiveEvents.POOL[gk]
        V.assert(pool and #pool >= 30, "D1: LiveEvents.POOL." .. gk .. " 必须 >= 30 条，实际=" .. tostring(pool and #pool or 0))
        local seen = {}
        for k = 1, 20 do
            local ev = LiveEvents.DrawEvent(sD1, gk, rngD1)
            V.assert(ev and not seen[ev.id], "D1: " .. gk .. " 连续20次实况不得重复: " .. tostring(ev and ev.id))
            seen[ev.id] = true
        end
    end

    -- 6. B7: 加班费广告固定50% · 装备赞助/红包群日限3次 · 二阶段硬件批发EV在[-5%,0%]
    GameEngine.state = sDep
    sDep.day = 5
    sDep.p1.dailyLedger.day = 5
    sDep.p1.dailyLedger.income = 200
    local adRes = GameEngine.ClaimDailySummaryAdBonus(5, 200)
    V.assert(adRes and adRes.ok and adRes.pct == 50 and adRes.amount == 100,
        "B7: 每日加班费广告应固定发 50% (¥100)")
    -- 旧八宝粥装备赞助广告位已下线，由双倍爆金/角落广告位替代（见下方广告位校验）

    local sRp = GameEngine.StartNewGame("street")
    for k = 1, 3 do
        V.assert(RedPacketGroup.JoinAfterAd(sRp, Rng.New(400 + k)) ~= nil, "B7: 红包群进群第" .. k .. "次应成功")
    end
    V.assert(RedPacketGroup.JoinAfterAd(sRp, Rng.New(404)) == nil, "B7: 红包群第4次看广告进群应被日上限拦截")

    for _, box in ipairs(P2Data.HARDWARE_BOXES or {}) do
        local totalW, sumCash = 0, 0
        for _, it in ipairs(box.pool or {}) do
            totalW = totalW + (it.w or 0)
            sumCash = sumCash + (it.w or 0) * (it.sellCash or 0)
        end
        local ev = sumCash / math.max(1, totalW)
        local ratio = (ev - box.cost) / box.cost
        V.assert(ratio >= -0.055 and ratio <= 0.001,
            string.format("B7: 二阶段硬件批发[%s] EV率 %.4f 必须在 [-5%%, 0%%] 之间", box.id, ratio))
    end

    print("[PASS] B27 整改方案 Batch 1 回归测试全部通过 (P0-1/P0-3/P0-4/B1/D1/B7)")
end

-- ---------------------------------------------------------------------------
-- B28) 整改方案 Batch 2 回归测试（A1-A6 核心逻辑闭环）
-- ---------------------------------------------------------------------------
do
    local Needs = W.Needs or require("phase1/Needs")
    local Work = W.Work or require("phase1/Work")
    local Studio = W.Studio or require("phase1/Studio")
    local Crew = W.Crew or require("phase1/Crew")
    local PanDian = W.PanDian or require("phase1/PanDian")
    local CafeSim = W.CafeSim or require("phase2/CafeSim")
    local Competitor = W.Competitor or require("phase2/Competitor")
    local P2Data = W.P2Data or require("config/Phase2Data")
    local Seats = W.Seats or require("config/Seats")

    -- 1. A1: 实时滑窗 + 只读纯估算
    local s = GameEngine.StartNewGame("street")
    V.assert(State.GetRecentNetPerHour(s) == 0, "A1: 初始最近2h实收速度应为0")
    s.day = 2; s.minute = 60
    State.RecordIncome(s, 50, "gold", false)
    s.minute = 120
    State.RecordExpense(s, 10, "food")
    local netRate = State.GetRecentNetPerHour(s)
    V.assert(netRate == 40, "A1: 1h内净收40应得 ¥40/h，实际=" .. tostring(netRate))

    local cashSnap = s.cash
    local h0 = State.EstimateIncomePerHour(s)
    local hGear = State.EstimateIncomePerHour(s, { gearId = "dualBox" })
    local hRig = State.EstimateIncomePerHour(s, { customRig = true })
    local hBooth = State.EstimateIncomePerHour(s, { seat = "booth" })
    V.assert(s.cash == cashSnap and not s.p1.customRig and not s.p1.gear.dualBox,
        "A1: EstimateIncomePerHour 必须严格只读无副作用")
    V.assert(hGear > h0 and hRig > h0 and hBooth > h0,
        string.format("A1: 外设/主力机/包厢预估收益应严格高于基线 base=%d gear=%d rig=%d booth=%d", h0, hGear, hRig, hBooth))

    -- 2. A2: ¥2600 自配主力机 / 工作室收益倍率 / P1>=1%股东特权
    s.cash = 5000
    s.p1.hallLagActive = true
    local baseWin = Work.GetMaxWindows(s)
    local _, baseWan = Work.GoldPerHour(s)
    V.assert(Needs.BuyCustomRig(s) == true, "A2: 买 ¥2600 自配主力机应成功")
    V.assert(s.p1.customRig == true and s.p1.hallLagActive == false, "A2: 主力机应立刻清除大厅卡顿标记")
    V.assert(State.runtime.sceneFlash ~= nil and State.runtime.sceneFlash.kind == "rig", "A2: 装机应触发场景闪烁标记")
    V.assert(Work.GetMaxWindows(s) == baseWin + 1, "A2: 主力机应使最大窗口数 +1")
    local _, rigWan = Work.GoldPerHour(s)
    V.assert(rigWan > baseWan * 1.4, "A2: 主力机消除卡顿+1.30x应显著提升出金速度")

    local factor0 = Needs.GetSeatCostFactor(s)
    local night0 = Needs.GetNightCost(s, Seats.Get("hall"))
    s.pandian.sharePct = 2
    local factor1 = Needs.GetSeatCostFactor(s)
    local night1 = Needs.GetNightCost(s, Seats.Get("hall"))
    V.assert(math.abs(factor1 - factor0 * 0.80) < 0.001, "A2: P1持股>=1%机位扣卡应享8折")
    V.assert(night1 < night0, "A2: P1持股>=1%包夜费应更便宜")

    Crew.InitRoster(s, Rng.New(88))
    local st = Studio.Ensure(s)
    st.unlocked = true
    st.seats = 3
    for i = 1, 3 do
        local m = Crew.ROSTER[i]
        table.insert(s.p1.crew.members, {
            id = m.id, name = m.name, tech = 85, specScore = 85, quality = 85, morale = 90, loyalty = 85,
        })
        table.insert(st.assignedIds, m.id)
    end
    local stRate = Studio.CalcHourlyRate(s)
    V.assert(stRate >= 75, "A2: 3席工作室时产应提升至 >= ¥75/h，实际=" .. tostring(stRate))

    -- 3. A3: 实时挂机池 + 一键收账 + 离线收益防倒流
    s.p1.idlePool = 0
    s.studio.vaultCash = 30
    local addedPool = GameEngine.TickRealTimeIdlePool(s, 30)
    V.assert(addedPool > 0 and s.p1.idlePool > 0, "A3: TickRealTimeIdlePool 应实时累计待收池")
    local cashPreCol = s.cash
    local okCol, gotCol = GameEngine.CollectIdlePool(s)
    V.assert(okCol and gotCol >= 30 and math.floor(s.p1.idlePool) == 0 and math.floor(s.studio.vaultCash) == 0,
        "A3: CollectIdlePool 应同时结算小弟实时池与工作室金库")
    V.assert(s.cash == cashPreCol + gotCol, "A3: 收账现金应精准入袋")

    s.lastSavedAt = 1700000000
    V.assert(GameEngine.ComputeOfflineEarnings(s, 1700000000 - 100) == nil, "A3: 时钟回拨必须返回 nil")
    V.assert(GameEngine.ComputeOfflineEarnings(s, 1700000100) == nil, "A3: 离线不足5分钟不得发放")
    local repOff = GameEngine.ComputeOfflineEarnings(s, 1700000000 + 20 * 3600)
    V.assert(repOff ~= nil and math.abs(repOff.hours - 8.0) < 0.01 and repOff.amount > 0,
        "A3: 离线超过8小时应精准封顶8小时按50%结算")
    GameEngine.state = s
    local preClaimCash = s.cash
    local claimed = GameEngine.ClaimOfflineReport()
    V.assert(claimed == repOff.amount and s.cash == preClaimCash + repOff.amount and State.runtime.pendingOfflineReport == nil,
        "A3: ClaimOfflineReport 应精准发钱并清空弹窗标记")

    -- 4. A4: DailyLedger 单笔最高与单日纪录
    State.RecordIncome(s, 288, "boost", false)
    local snap4 = State.RolloverDailyLedger(s)
    V.assert(snap4 and snap4.bestSingle >= 288 and snap4.isNewRecord == true and (s.p1.bestDayIncome or 0) >= snap4.income,
        "A4: 每日结算快照必须记录最高单笔与历史单日最佳")

    -- 5. A5 & A6: P2 签到缩水+真实自然日锁 / 按利润分红 / 分区开关与客群弹性 / 商战周度节奏
    local expectedChk = { 80, 110, 140, 170, 200, 240, 320 }
    for idx, expVal in ipairs(expectedChk) do
        V.assert(P2Data.CHECKIN_REWARDS[idx] and P2Data.CHECKIN_REWARDS[idx].cash == expVal,
            "A5: CHECKIN_REWARDS 第" .. idx .. "日应为 ¥" .. expVal)
    end
    V.assert(require("phase2/Finance").Dividend(s, 0) == 0, "A5: 无利润不得分红")

    local s2 = State.New()
    s2.phase = 2; s2.chapter = 6; s2.cash = 20000; s2.p2.companyCash = 20000
    V.assert(CafeSim.ClaimCheckin(s2, "2026-12-07") == true, "A5: 首次真实自然日签到应成功")
    s2.day = s2.day + 1
    V.assert(CafeSim.ClaimCheckin(s2, "2026-12-07") == false, "A5: 同一真实自然日即使推游戏天也不可重复签到")
    V.assert(CafeSim.ClaimCheckin(s2, "2026-12-08") == true, "A5: 次日真实自然日签到应恢复允许")

    local baseP2Net = State.EstimateP2DailyNet(s2)
    local upgP2Net = State.EstimateP2DailyNet(s2, { upgId = "pc" })
    V.assert(upgP2Net > baseP2Net, "A1: 升级二阶段硬件应提升日均净利润估算")

    local capAll = CafeSim.Capacity(s2)
    V.assert(CafeSim.SetZoneOpen(s2, "esports", false) == true, "A6: 关闭电竞区应成功")
    V.assert(CafeSim.Capacity(s2) < capAll, "A6: 关闭电竞区后总接待容量应下降")
    V.assert(CafeSim.SetZoneOpen(s2, "hall", false) == false, "A6: 不允许关闭最后一个营业分区")
    CafeSim.SetZoneOpen(s2, "esports", true)

    -- 验证价格弹性与分区营收追踪
    s2.p2.stage = "running"; s2.p2.minute = 20 * 60
    s2.p2.daily.zoneRev = { hall = 0, esports = 0, booth = 0 }
    CafeSim.StepHour(s2, Rng.New(101))
    V.assert((s2.p2.daily.zoneRev.hall or 0) > 0, "A6: StepHour 应分别记录分区收入 zoneRev")
    local fairOcc = s2.p2.daily.occNow or 0

    local s2High = State.DeepCopy(s2)
    s2High.p2.prices.hall.night = 35
    s2High.p2.prices.esports.night = 35
    CafeSim.StepHour(s2High, Rng.New(101))
    V.assert((s2High.p2.daily.occNow or 0) < fairOcc, "A6: 定价过高应因客群价格弹性导致在座人数锐减")

    s2.chapter = 7
    s2.p2.cafeDay = 7
    s2.p2.competitor.active = true
    s2.p2.competitor.threat = 45
    Competitor.TickDaily(s2, Rng.New(777))
    V.assert((s2.p2.competitor.threat or 45) > 45, "A6: 第7天星耀商战应主动发起周度攻势提升压力")

    print("[PASS] B28 整改方案 Batch 2 回归测试全部通过 (A1-A6)")
end

-- ---------------------------------------------------------------------------
-- B29. 整改方案 Batch 3 回归验证：B2(惊喜分级) / B3(摸金3档+门票+实体大红) / B4(梦幻低频高值) / B5-B6(图鉴+珍宝袋) / B8(亲自上手)
-- ---------------------------------------------------------------------------
do
    local Collection = W.Collection or require("phase1/Collection")
    local ItemMarket = W.ItemMarket or require("phase1/ItemMarket")
    local LootDropOverlay = W.LootDropOverlay or require("ui/LootDropOverlay")
    local CashFxOverlay = W.CashFxOverlay or require("ui/CashFxOverlay")
    local MiniPlayEngine = W.MiniPlayEngine or require("phase1/MiniPlayEngine")
    local RedPacketGroup = require("phase1/RedPacketGroup")
    local ModalRouter = require("ui/ModalRouter")
    local Games = require("config/Games")

    -- 1. B5 & B6: Collection 首发现奖 + 5大红解锁桌角奖杯与+5%产出 + 珍宝袋波动估值
    local s3 = GameEngine.StartNewGame("street")
    s3.cash = 500
    s3.day = 4
    Collection.Ensure(s3)
    local baseAssets = State.TotalAssets(s3)
    local bagItem = ItemMarket.AddBigRed(s3, "非洲之心", "Textures/ui_hd/market/mkt_raid_heart.png", 320, "red_heart")
    V.assert(bagItem ~= nil and #s3.p1.bigRedBag == 1, "B6: AddBigRed 应将实体大红存入背包")
    local curPrice, curMul = ItemMarket.GetBigRedPrice(s3, bagItem)
    V.assert(curPrice >= 200 and curMul >= 0.78 and curMul <= 1.45, "B6: 实体大红应随行情波动定价")
    V.assert(State.TotalAssets(s3) == baseAssets + curPrice, "B6: State.TotalAssets 必须计入大红背包当前估值")

    local cashBeforeCol = s3.cash
    local rec1 = Collection.Record(s3, "非洲之心", 320)
    V.assert(rec1 and rec1.isNew == true and rec1.reward == 88 and s3.cash == cashBeforeCol + 88,
        "B5: 首次点亮图鉴必须发放首发现现金奖")
    local recDup = Collection.Record(s3, "非洲之心", 400)
    V.assert(recDup and recDup.isNew == false and recDup.reward == 0 and s3.cash == cashBeforeCol + 88,
        "B5: 重复获取同一图鉴条目不得重复发首发现奖")

    local fiveReds = { "满改纯金条", "海洋之泪", "复苏呼吸机", "曼德尔超算核" }
    for _, nm in ipairs(fiveReds) do
        Collection.Record(s3, nm, 250)
    end
    V.assert(Collection.HasTrophy(s3) == true, "B5: 集齐5种大红应解锁一阶段桌角奖杯")
    V.assert(math.abs(Collection.GetYieldBonus(s3) - 0.05) < 0.001, "B5: 集齐5种大红应提供 +5% 永久产出加成")

    State.ClearRuntime()
    s3.market.prices.raid = 2.00 -- 拉高行情触发高溢价出货金卡
    local okSell, soldCash = ItemMarket.SellBigRed(s3, bagItem.uid)
    V.assert(okSell and soldCash > 0 and #s3.p1.bigRedBag == 0, "B6: SellBigRed 应移除背包道具并结算现金")
    V.assert(#(State.runtime.pendingSurpriseCards or {}) >= 1, "B6: 高溢价大红出货应推入惊喜卡队列")

    -- 2. B3: 八宝粥 3 档门票切换 / 低现金自动降级裸跑 / 免票赞助 / 爆率封顶12%与实体大红入袋
    Work.SetRaidTier(s3, 99)
    V.assert(s3.p1.raidTier == 3, "B3: Work.SetRaidTier 应钳位至最高档 3(满配)")
    Work.SetRaidTier(s3, 2)
    V.assert(s3.p1.raidTier == 2, "B3: Work.SetRaidTier(2) 应选中半装档")
    V.assert(#Games.RAID_BIG_REDS == 12 and #Games.RAID_TIERS == 3, "B3: 应配置12种大红与3档门票")

    -- 测试满配局：必定撤离且必定摸红（zeroRng 返回 0.0）时扣¥60门票、大红进包不秒变现、且含高估值
    local sRaid = GameEngine.StartNewGame("street")
    GameEngine.VerifyIdCard()
    GameEngine.FinishOnboardingTalk()
    sRaid.cash = 500
    sRaid.p1.cardBalance = 100
    sRaid.p1.pcOnline = true
    sRaid.p1.st.en = 100; sRaid.p1.st.fu = 100; sRaid.p1.st.he = 100; sRaid.p1.st.mo = 100
    Work.SetRaidTier(sRaid, 3)
    State.ClearRuntime()
    local zeroRng = { Next = function() return 0.0 end, Int = function(_, lo) return lo end }
    V.assert(Work.OpenWindow(sRaid, "raid") == true, "B3: 应成功打开八宝粥摸金窗")
    Work.StepSlice(sRaid, zeroRng, false)
    Work.StepSlice(sRaid, zeroRng, false)
    V.assert(sRaid.cash < 500 or #(sRaid.p1.bigRedBag or {}) == 1,
        "B3: 满配局撤离摸出大红应装入实体大红背包，并扣除门票与记录图鉴")
    V.assert(#(sRaid.p1.bigRedBag or {}) == 1 and sRaid.p1.bigRedBag[1].baseVal >= 180,
        "B3: 满配大红估值应按时金x20核算并保留在背包")

    -- 低现金选满配自动降级为裸跑（不扣成负现金）
    local sPoor = GameEngine.StartNewGame("street")
    GameEngine.VerifyIdCard()
    GameEngine.FinishOnboardingTalk()
    sPoor.cash = 10
    sPoor.p1.cardBalance = 100
    sPoor.p1.pcOnline = true
    sPoor.p1.st.en = 100; sPoor.p1.st.fu = 100; sPoor.p1.st.he = 100; sPoor.p1.st.mo = 100
    Work.SetRaidTier(sPoor, 3)
    V.assert(Work.OpenWindow(sPoor, "raid") == true, "B3: 低现金也应可打开八宝粥窗")
    Work.StepSlice(sPoor, zeroRng, false)
    Work.StepSlice(sPoor, zeroRng, false)
    V.assert(sPoor.cash >= 10, "B3: 现金不足门票时应自动按裸跑入场，绝不可倒扣成负现金")

    -- 3. B4: 梦幻五开极品概率 <= 2.5% 且单次极品价值在 ¥960~2,040（按图鉴加成缩放）
    local sAcc = GameEngine.StartNewGame("street")
    GameEngine.VerifyIdCard()
    GameEngine.FinishOnboardingTalk()
    sAcc.cash = 1000
    sAcc.p1.cardBalance = 100
    sAcc.p1.pcOnline = true
    sAcc.p1.accountTeams = 1
    sAcc.p1.skill.account = 50
    sAcc.p1.st.en = 100; sAcc.p1.st.fu = 100; sAcc.p1.st.he = 100; sAcc.p1.st.mo = 100
    State.ClearRuntime()
    local justBelow25 = { Next = function() return 0.024 end, Int = function(_, lo) return lo end }
    V.assert(Work.OpenWindow(sAcc, "account") == true, "B4: 应成功打开梦幻五开窗")
    local accSlices = (Games.Get("account").roundSlices or 3)
    local cashA0 = sAcc.cash
    for _ = 1, accSlices do Work.StepSlice(sAcc, justBelow25, false) end
    local gainedRare = sAcc.cash - cashA0
    V.assert(gainedRare >= 960, "B4: u=0.024 (<2.5%) 时应命中低频高值五开极品神装 (>=¥960)")

    local justAbove25 = { Next = function() return 0.026 end, Int = function(_, lo) return lo end }
    local cashA1 = sAcc.cash
    for _ = 1, accSlices do Work.StepSlice(sAcc, justAbove25, false) end
    V.assert((sAcc.cash - cashA1) < 250, "B4: u=0.026 (>=2.5%) 时不得触发极品神装（严控低频2.5%）")

    -- 4. B2: LootDropOverlay 金红只进队不丢弃 + 大红蓄力与点击跳过
    LootDropOverlay.Clear()
    for q = 1, 10 do
        LootDropOverlay.Enqueue({ header = "测", name = "蓝装" .. q, tier = "blue", estCash = 10 })
    end
    LootDropOverlay.Enqueue({ header = "必保留", name = "绝世非洲之心", tier = "red", estCash = 888, isNew = true })
    V.assert(LootDropOverlay.IsActive() == true, "B2: 队列满时金红惊喜卡绝不可被丢弃")
    LootDropOverlay.Clear()
    LootDropOverlay.Enqueue({ header = "红演", name = "海洋之泪", tier = "red", estCash = 666, isNew = true })
    V.assert(LootDropOverlay.IsActive() == true, "B2: 红卡演出入队后应处于活跃状态")
    V.assert(LootDropOverlay.SkipActive() == true, "B2: 红卡支持点击 SkipActive 快进完成")
    LootDropOverlay.Update(0.1, 180, 60)

    -- B2: CashFxOverlay 按时薪比例无报错更新
    CashFxOverlay.SpawnTest(300, "+¥300", 40)
    CashFxOverlay.Update(0.05, 180, 60, 40)

    -- 5. B5+B6 UI: ModalRouter.OpenCollection 翻页开启与关闭
    GameEngine.state = s3
    ModalRouter.OpenCollection(1)
    V.assert(ModalGrid.IsOpen() == true, "B5: ModalRouter.OpenCollection 应成功打开收藏图鉴弹窗")
    ModalGrid.Close()

    -- 6. B8: 亲自上手引擎扣精力 + 金红推进惊喜队列
    local sPlay = GameEngine.StartNewGame("street")
    sPlay.cash = 500; sPlay.p1.st.en = 80
    local sessPlay = MiniPlayEngine.CreateSession("gold", zeroRng)
    for _ = 1, 4 do
        MiniPlayEngine.TapTarget(sPlay, sessPlay, nil, zeroRng)
    end
    V.assert(sPlay.p1.st.en < 80 and (sessPlay.roundsDone or 0) >= 1, "B8: 亲自上手结算后应消耗精力并产金")

    State.ClearRuntime()
    LootDropOverlay.Clear()
    print("[PASS] B29 整改方案 Batch 3 回归测试全部通过 (B2-B6, B8)")
end

-- ---------------------------------------------------------------------------
-- B30. 整改方案 Batch 4 回归与全流程节奏测试：D4(事件选择率) / D2(夜班32池+8班0重复) / D3(子目标) / C3(5剧情线+后日谈) / D5(3流派全通)
-- ---------------------------------------------------------------------------
do
    local EventsP1 = require("config/EventsP1")
    local NightShift = require("phase1/NightShift")
    local Chapters = require("config/Chapters")
    local NpcStories = require("phase1/NpcStories")
    local Crew = require("phase1/Crew")
    local PanDian = require("phase1/PanDian")
    local CafeSim = require("phase2/CafeSim")
    local Expansion = require("phase2/Expansion")
    local ItemMarket = W.ItemMarket or require("phase1/ItemMarket")

    -- 1. D4: 一阶段事件池 >=80 且 >=80% 带至少 2 个选项
    local evTotal = #EventsP1.LIST
    local evMulti = 0
    for _, ev in ipairs(EventsP1.LIST) do
        if ev.choices and #ev.choices >= 2 then evMulti = evMulti + 1 end
    end
    V.assert(evTotal >= 80, "D4: EventsP1 事件总数应 >= 80（当前 " .. evTotal .. "）")
    V.assert((evMulti / evTotal) >= 0.80,
        string.format("D4: 多选事件占比应 >= 80%%（当前 %d/%d = %.1f%%）", evMulti, evTotal, (evMulti / evTotal) * 100))

    -- 2. D2: 夜班剧本 >=30 且连续 8 个夜班 (24场) 零重复
    V.assert(#NightShift.EVENTS >= 30, "D2: NightShift.EVENTS 应 >= 30（当前 " .. #NightShift.EVENTS .. "）")
    local sNs = GameEngine.StartNewGame("street")
    sNs.day = 5
    sNs.chapter = 3
    sNs.minute = 22 * 60
    sNs.p1.st.en = 100
    sNs.p1.suwanqing.trust = 50
    local seenNsIds = {}
    local uniqueNs = 0
    for shift = 1, 8 do
        sNs.day = 5 + shift
        sNs.minute = 22 * 60
        sNs.p1.st.en = 100
        sNs.p1.mustRest = false
        local ns = NightShift.Ensure(sNs)
        ns.doneDay = 0
        ns.active = nil
        local act, errNs = NightShift.Start(sNs, Rng.New(8100 + shift))
        V.assert(act ~= nil and #(act.events or {}) == 3, "D2: 第" .. shift .. "班夜班应抽出3个剧本: " .. tostring(errNs))
        for _, ev in ipairs(act.events) do
            V.assert(not seenNsIds[ev.id], "D2: 连续8个夜班不得出现重复剧本: " .. tostring(ev.id))
            seenNsIds[ev.id] = true
            uniqueNs = uniqueNs + 1
        end
    end
    V.assert(uniqueNs == 24, "D2: 连续8班应累计抽取24个互不重复的夜班剧本")

    -- 3. D3: Chapters 0-8 每章至少 2 个子目标 + GetSubGoalProgress / GetGoalText
    for ch = 0, 8 do
        local c = Chapters.Get(ch)
        V.assert(c and c.subGoals and #c.subGoals >= 2, "D3: 第" .. ch .. "章应至少配置 2 个子目标")
    end
    local sCh = GameEngine.StartNewGame("street")
    local prog0 = Chapters.GetSubGoalProgress(0, sCh)
    V.assert(prog0.total >= 2 and prog0.done == 0, "D3: 新开局第0章完成子目标数应为0")
    sCh.p1.idVerified = true
    local prog0b = Chapters.GetSubGoalProgress(0, sCh)
    V.assert(prog0b.done == 1, "D3: 核验身份后第0章子目标进度应升为1/" .. prog0b.total)

    -- 4. C3: 10日不重样闲聊 + 16段妈妈来电 + 5NPC结局后日谈分支 + 24常客故事
    local sC3 = GameEngine.StartNewGame("street")
    for _, npcId in ipairs({ "suwanqing", "ajie" }) do
        local chatSeen = {}
        local chatCount = 0
        for d = 1, 10 do
            sC3.day = d
            local sc = NpcStories.PickDailyChat(sC3, npcId)
            V.assert(sc ~= nil and sc.npcLine ~= nil, "C3: 第" .. d .. "天闲聊应返回有效文本: " .. npcId)
            V.assert(not chatSeen[sc.npcLine], "C3: 连续10天与 " .. npcId .. " 聊天不得重复")
            chatSeen[sc.npcLine] = true
            chatCount = chatCount + 1
            if sc.nodeId and sc.choices and sc.choices[1] then
                NpcStories.ApplyChoice(sC3, npcId, sc.nodeId, sc.choices[1])
            end
        end
        V.assert(chatCount == 10, "C3: " .. npcId .. " 10日对话全部去重通过")
    end

    local momSeen = {}
    local momCount = 0
    for k = 1, 16 do
        sC3.day = k
        if k == 1 then sC3.cash = 80 else sC3.cash = 1000 end
        if k == 2 then sC3.p1.st.he = 40 else sC3.p1.st.he = 90 end
        if k == 3 then sC3.p1.totalSentMom = 300 end
        if k == 4 then sC3.chapter = 4 end
        if k == 5 then sC3.phase = 2 else sC3.phase = 1 end
        if k == 6 then sC3.p1.nightShift = { totalDone = 1 } end
        local mc = NpcStories.PickMomCall(sC3)
        V.assert(mc ~= nil and not momSeen[mc.id], "C3: 妈妈来电第" .. k .. "通不应重复")
        momSeen[mc.id] = true
        momCount = momCount + 1
    end
    V.assert(momCount >= 15, "C3: 妈妈状态化来电至少应有 15 段不重复脚本")

    local sEpiA = GameEngine.StartNewGame("street")
    NpcStories.ApplyChoice(sEpiA, "laoli", "laoli_n3", { storyFlag = "laoli_hired" })
    NpcStories.ApplyChoice(sEpiA, "ajie", "ajie_n3", { storyFlag = "ajie_pro" })
    sEpiA.p1.totalSentMom = 500; sEpiA.npcs.mom.trust = 75
    local epiA = NpcStories.BuildEpilogue(sEpiA)

    local sEpiB = GameEngine.StartNewGame("street")
    NpcStories.ApplyChoice(sEpiB, "laoli", "laoli_n3", { storyFlag = "laoli_home" })
    local epiB = NpcStories.BuildEpilogue(sEpiB)
    V.assert(epiA ~= epiB and epiA:find("城市赛") ~= nil and epiB:find("回老家") ~= nil,
        "C3: 不同剧情选择必须输出差异化的人物后日谈")

    V.assert(#Crew.ROSTER == 24, "C3: Crew.ROSTER 应有 24 位常客")
    for _, mem in ipairs(Crew.ROSTER) do
        V.assert(type(mem.story) == "string" and #mem.story > 6, "C3: 常客 " .. mem.id .. " 必须配齐个人故事")
    end

    -- 5. D5: 三流派全流程多窗口模拟（开局 -> 11%入股二阶段 -> 经营至结局，N=6/流派）
    local function simFullRun(strategy, seed)
        local rng = Rng.New(seed)
        local s = GameEngine.StartNewGame("street")
        s.tutorialStep = 0
        s.p1.idVerified = true
        s.p1.hasEverBooted = true
        s.p1.cardBalance = 80
        s.p1.pcOnline = true
        s.p1.skill.gold = 25; s.p1.skill.raid = 25; s.p1.skill.boost = 25
        local reqMgrPct = PanDian.MANAGER_SHARE_MIN or 11

        local p1Days, p2Days = 0, 0
        local nextBoostAt = 0
        for day = 1, 220 do
            s.day = day
            p1Days = day
            if (s.p1.phoneLostDays or 0) > 0 then
                s.p1.phoneLostDays = s.p1.phoneLostDays - 1
            end
            Market.RollDailyPrice(s, rng)
            if (s.p1.seat == "hall") and s.cash >= 650 then
                s.p1.seat = "esports"
            end
            if not s.p1.customRig and s.cash >= (Needs.CUSTOM_RIG_COST + 400) then
                Needs.BuyCustomRig(s)
            end
            if day >= 5 and s.cash >= 200 then
                for _, inv in ipairs(PanDian.INVESTIGATIONS or {}) do
                    if s.pandian and s.pandian.investigated and not s.pandian.investigated[inv.key] then
                        PanDian.Investigate(s, inv.key)
                    end
                end
            end
            for sl = 1, 32 do
                s.minute = (8 * 60 + sl * 30) % 1440
                Market.ProcessDuePayouts(s)
                if s.p1.sleeping then
                    Needs.StepSlice(s, rng)
                else
                    if (s.p1.st.en or 0) < 20 or s.p1.mustRest then
                        Needs.Sleep(s, (s.cash >= 40) and "hostel" or "seat", rng)
                        Needs.StepSlice(s, rng)
                    else
                        if (s.p1.cardBalance or 0) < 10 and s.cash >= 50 then
                            s.cash = s.cash - 50
                            State.RecordExpense(s, 50, "card")
                            s.p1.cardBalance = (s.p1.cardBalance or 0) + 60
                        end
                        if (s.p1.st.fu or 0) < 35 and s.cash >= 10 then
                            Needs.BuyItem(s, Items.BAR[1], false)
                        end
                        if (s.p1.st.mo or 0) < 48 and s.cash >= 15 then
                            Needs.BuyItem(s, Items.BAR[6], false)
                        end
                        if not s.p1.pcOnline and (s.p1.cardBalance or 0) > 2 then s.p1.pcOnline = true end

                        if strategy == "steady_gold" then
                            while Work.CanOpenWindow(s, "gold") do Work.OpenWindow(s, "gold") end
                        elseif strategy == "boost_order" then
                            local nowMin = (s.day * 1440) + s.minute
                            if Work.CountWindows(s, "boost") == 0 and (s.cash >= 40) and nowMin >= nextBoostAt then
                                s.p1.boostDispatch = s.p1.boostDispatch or {}
                                s.p1.boostDispatch.offers = s.p1.boostDispatch.offers or {}
                                s.p1.boostDispatch.active = {
                                    uid = day * 100 + sl, id = "star_promo", gameKey = "boost",
                                    deposit = 35, reward = 78, slices = 4, expireMin = 90,
                                    expiresAt = nowMin + 90,
                                }
                                if Work.ForceAcceptBoostOrder(s) then
                                    nextBoostAt = nowMin + 180
                                end
                            end
                            if Work.CountWindows(s, "boost") == 0 then
                                while Work.CanOpenWindow(s, "gold") do Work.OpenWindow(s, "gold") end
                            end
                        elseif strategy == "raid_high" then
                            if (s.p1.skill.raid or 25) >= 35 and s.cash >= 900 then
                                Work.SetRaidTier(s, 3)
                            elseif s.cash >= 250 then
                                Work.SetRaidTier(s, 2)
                            else
                                Work.SetRaidTier(s, 1)
                            end
                            if Work.CountWindows(s, "raid") == 0 then
                                Work.OpenWindow(s, "raid")
                            end
                        end
                        Work.StepSlice(s, rng, false)
                        Needs.StepSlice(s, rng)
                    end
                end
            end
            PanDian.RecomputeTerms(s)
            local gKey = (strategy == "raid_high") and "raid" or "gold"
            local baseP = (Games.Get(gKey) and Games.Get(gKey).baseRate) or 1.25
            local curP = Market.GetPrice(s, gKey)
            local estVal = select(1, Market.CalcValue(s, "all")) or 0
            local pps = (s.pandian and s.pandian.pricePerShare) or 4200
            if curP >= baseP or s.cash < 260 or (s.cash + estVal * 0.90) >= (pps + 180) then
                Market.Sell(s, "plat", rng, "all")
            end
            local bag = s.p1.bigRedBag or {}
            for i = #bag, 1, -1 do
                ItemMarket.SellBigRed(s, bag[i].uid)
            end
            while (s.pandian.sharePct or 0) < reqMgrPct and s.cash >= (s.pandian.pricePerShare or 4200) + 180 do
                if not PanDian.BuyShares(s, 1) then break end
            end
            if s.phase == 2 then break end
        end

        local reachedP2 = (s.phase == 2)
        local bizRevSum, nonBizSum = 0, 0
        local endingReached = nil
        if reachedP2 then
            local p2Upgrades = { "pc", "monitor", "chair", "periph", "diskless", "net", "expand" }
            local p2Staff = { "clerk_a", "tech_b", "barista_c" }
            for d2 = 1, 100 do
                p2Days = d2
                s.day = p1Days + d2
                if d2 <= 5 then
                    local c0 = State.GetCompanyCash(s)
                    if CafeSim.ClaimCheckin(s, "2026-12-" .. string.format("%02d", d2)) then
                        nonBizSum = nonBizSum + math.max(0, State.GetCompanyCash(s) - c0)
                    end
                end
                CafeSim.StartDay(s)
                for _ = 1, 12 do
                    CafeSim.StepHour(s, rng)
                end
                local rep = CafeSim.FinishDay(s, rng)
                if rep then
                    bizRevSum = bizRevSum + math.max(0, rep.netProfit or 0)
                end
                CafeSim.RestockAll(s, true)
                for _, uk in ipairs(p2Upgrades) do
                    if State.GetCompanyCash(s) >= 4200 then CafeSim.BuyUpgrade(s, uk) end
                end
                for _, sid in ipairs(p2Staff) do
                    if State.GetCompanyCash(s) >= 2500 and #(s.p2.staff or {}) < 3 then CafeSim.HireStaff(s, sid) end
                end
                if s.chapter == 5 and (s.p2.upgradesDone or 0) >= 3 and s.p2.reputation >= 3.6 then s.chapter = 6 end
                if s.chapter == 6 and s.p2.level >= 3 and s.p2.reputation >= 4.0 then s.chapter = 7 end
                if s.chapter == 7 and s.p2.reputation >= 4.1 then s.chapter = 8 end
                if s.chapter >= 8 and State.GetCompanyCash(s) >= 16000 then Expansion.Buy(s, "branch") end
                endingReached = Expansion.CheckEnding(s)
                if endingReached then break end
            end
        end
        local totalP2 = bizRevSum + nonBizSum
        local p2NetShare = (totalP2 > 0) and (bizRevSum / totalP2) or 1.0
        return {
            reachedP2 = reachedP2,
            ending = endingReached and endingReached.id or nil,
            p1Days = p1Days,
            p2Days = p2Days,
            realHours = (p1Days + p2Days) * 0.22,
            p2NetShare = p2NetShare,
        }
    end

    local strategies = { "steady_gold", "boost_order", "raid_high" }
    local stratP1Med = {}
    print("--- [D5 全流程 3 流派节奏对比时间线 (N=6/流派)] ---")
    for si, sk in ipairs(strategies) do
        local p1List, p2List, hrList, netList = {}, {}, {}, {}
        for k = 1, 6 do
            local r = simFullRun(sk, 9400 + si * 100 + k)
            V.assert(r.reachedP2, "D5: 流派 " .. sk .. " 第" .. k .. "局必须顺利入股进入二阶段")
            p1List[#p1List + 1] = r.p1Days
            p2List[#p2List + 1] = r.p2Days
            hrList[#hrList + 1] = r.realHours
            netList[#netList + 1] = r.p2NetShare
        end
        table.sort(p1List); table.sort(p2List); table.sort(hrList); table.sort(netList)
        local medP1 = p1List[3]
        local medP2 = p2List[3]
        local medHr = hrList[3]
        local medNet = netList[3]
        stratP1Med[#stratP1Med + 1] = medP1
        print(string.format("  %-12s | P1中位:%2d天 | P2中位:%2d天 | 折算1x时长:%.1fh | 二阶段经营占比:%.0f%%",
            sk, medP1, medP2, medHr, medNet * 100))
        V.assert(medNet >= 0.70, "D5: " .. sk .. " 二阶段经营净利占比应 >= 70%")
    end
    local minP1, maxP1 = stratP1Med[1], stratP1Med[1]
    for _, v in ipairs(stratP1Med) do
        if v < minP1 then minP1 = v end
        if v > maxP1 then maxP1 = v end
    end
    local ratio = maxP1 / math.max(1, minP1)
    print(string.format("  流派盘店时长极差比: %.2fx (门槛 <= 1.50x)", ratio))
    V.assert(ratio <= 1.50, "D5: 三流派抵达二阶段时长比应 <= 1.50（当前 " .. string.format("%.2f", ratio) .. "）")

    print("[PASS] B30 整改方案 Batch 4 全量与全流程节奏测试通过 (D4/D2/D3/C3/D5)")
end

-- ---------------------------------------------------------------------------
-- B31: 招募名气+好感双门槛、好感命名统一、慢节奏(+1/+2)、每日限请客1次与灰态点击提醒
-- ---------------------------------------------------------------------------
do
    local s31 = GameEngine.StartNewGame("street")
    Crew.InitRoster(s31, GameEngine.rng)
    s31.cash = 500
    s31.day = 3

    -- 1) 初始好感慢起步：过客=0，非搭子常驻(胖虎)=3，阿杰=4，大鹏=3，小雅=2
    V.assert(Crew.GetCandidateTrust(s31, "sutang") == 0, "B31: 过客苏糖初始好感应为 0")
    V.assert(Crew.GetCandidateTrust(s31, "panghu") == 3, "B31: 非搭子常驻(胖虎)初始好感应为 3")
    V.assert(Crew.GetCandidateTrust(s31, "ajie") == 4, "B31: 阿杰初始好感应为 4")

    -- 2) 聊聊 +1 / 请红牛 +2 且同日限请客1次（含跨入口共用 treatedDay）
    s31.p1.crew.visitors.sutang.present = true
    local okChat = Crew.InteractPerson(s31, "sutang", "chat")
    V.assert(okChat == true and Crew.GetCandidateTrust(s31, "sutang") == 1, "B31: 聊聊应仅增加 1 点好感")
    local okChat2 = Crew.InteractPerson(s31, "sutang", "chat")
    V.assert(okChat2 == false, "B31: 同日同一人只能闲聊 1 次")

    local cashBeforeTreat = s31.cash
    local okTreat = Crew.TreatBeforeTalk(s31, "sutang")
    V.assert(okTreat == true and s31.cash == cashBeforeTreat - 12, "B31: 请喝红牛应扣 ¥12")
    V.assert(Crew.GetCandidateTrust(s31, "sutang") == 3, "B31: 请喝红牛应增加 2 点好感 (1+2=3)")
    local okTreat2 = Crew.TreatBeforeTalk(s31, "sutang")
    local okTreatBar = Crew.InteractPerson(s31, "sutang", "treat")
    V.assert(okTreat2 == false and okTreatBar == false, "B31: 同一人每日只能请客 1 次")

    s31.day = 4
    local okNextDay = Crew.TreatBeforeTalk(s31, "sutang")
    V.assert(okNextDay == true and Crew.GetCandidateTrust(s31, "sutang") == 5, "B31: 次日应刷新每日请客次数并好感+2")

    -- 3) 名气+好感双门槛检验：两者皆缺 / 仅缺名气 / 仅缺好感
    State.AddFame(s31, 17 - State.GetFame(s31))
    local okBoth, rBoth = Crew.CanNegotiate(s31, "sutang", "fair")
    V.assert(okBoth == false and rBoth == "需名气20·好感48", "B31: 名气与好感均不足时应提示双门槛: " .. tostring(rBoth))

    Crew.AddCandidateTrust(s31, "sutang", 48 - Crew.GetCandidateTrust(s31, "sutang"))
    local okRepOnly, rRepOnly = Crew.CanNegotiate(s31, "sutang", "fair")
    V.assert(okRepOnly == false and rRepOnly == "需名气20", "B31: 仅缺名气时应提示需名气20: " .. tostring(rRepOnly))

    State.AddFame(s31, 22 - State.GetFame(s31))
    local okTrustSkim, rTrustSkim = Crew.CanNegotiate(s31, "sutang", "skim")
    V.assert(okTrustSkim == false and rTrustSkim == "需好感58", "B31: 名气够但三五分成好感不够时应提示需好感58: " .. tostring(rTrustSkim))
    Crew.AddCandidateTrust(s31, "sutang", 10)
    V.assert(Crew.CanNegotiate(s31, "sutang", "skim") == true, "B31: 名气22+好感58应允许签三五分成")

    -- 4) 置灰按钮点击回调提醒 (UITheme.Button SetDisabledHint / SetOnDisabledClick)
    local UIThemeMod = require("ui/UITheme")
    local testBtn = UIThemeMod.Button { text = "测试", disabledHint = "需先达到名气20" }
    testBtn:SetBtnDisabled(true)
    V.assert(testBtn._disabled == true and testBtn._disabledHint == "需先达到名气20", "B31: 置灰按钮应绑定 disabledHint 提醒文案")
    local clickFn = (type(testBtn.onClick) == "function" and testBtn.onClick)
        or (testBtn.props and testBtn.props.onClick)
        or (testBtn._props and testBtn._props.onClick)
    if clickFn then
        State.runtime.toast.text = ""
        clickFn(testBtn, {})
        V.assert(State.runtime.toast.text == "需先达到名气20", "B31: 置灰按钮点击应触发 disabledHint Toast 提醒")
    end

    -- 5) 契约与文案无单字「情」歧义简称
    for _, ct in ipairs(Crew.CONTRACTS) do
        V.assert(not tostring(ct.tag or ""):find("情"), "B31: 合约标签不得使用易混淆简称「情」: " .. tostring(ct.tag))
    end

    print("[PASS] B31 小弟双门槛、好感明晰命名、慢节奏请客限制与置灰提醒测试通过")
end

-- ============================================================================
-- B32: 毒奶粉掉落飞向金币 / 吃喝联动清桌 / 23点包夜提醒 / 置灰对比度与累倒快捷出金
-- ============================================================================
do
    GameEngine.StartNewGame("street")
    local s = GameEngine.state
    s.p1.idVerified = true
    s.tutorialStep = 0

    -- 1) PcAutoLootShow 爆出道具进入飞向金币队列并可正常飞抵归零
    local PcAutoLootShow = require("ui/PcAutoLootShow")
    PcAutoLootShow.ResetAll()
    PcAutoLootShow.SetCanvasRect(20, 40, 320, 180)
    local fakeWin = { id = 99, key = "gold", mode = 1, active = true }
    -- Tick 钳制 dt <= 0.10，循环 60 次 = 6.0s > 2.60 + 0.45 + 2.45 = 5.50s
    for _ = 1, 60 do
        PcAutoLootShow.Tick(0.10, s, fakeWin, GameEngine.rng)
    end
    local flyBefore = PcAutoLootShow.GetFlyingCount()
    V.assert(flyBefore > 0, "B32: 毒奶粉爆装退场后应转入屏幕级飞向金币队列, got " .. tostring(flyBefore))
    local arrivedCount = 0
    for _ = 1, 20 do
        PcAutoLootShow.TickFlying(0.10, 48, 360, function()
            arrivedCount = arrivedCount + 1
        end)
    end
    V.assert(arrivedCount > 0 and PcAutoLootShow.GetFlyingCount() == 0,
        "B32: 飞行掉落物应在规定时间内飞抵金币图标并触发回调, arrived=" .. tostring(arrivedCount)
        .. ", left=" .. tostring(PcAutoLootShow.GetFlyingCount()))
    PcAutoLootShow.ResetAll()

    -- 2) 清桌与吃东西/喝水挂钩：纯挂机不产生垃圾，吃喝后产生垃圾且 CleanDeskTrash 可清理
    s.p1.deskTrash = 0
    s.p1.pcOnline = true
    s.p1.st.en = 80
    s.p1.st.fu = 80
    s.p1.st.mo = 80
    for _ = 1, 8 do
        Needs.StepSlice(s, GameEngine.rng)
    end
    V.assert((s.p1.deskTrash or 0) == 0, "B32: 仅坐着不上食饮不应自动产生桌面垃圾, got " .. tostring(s.p1.deskTrash))
    V.assert(GameEngine.CleanDeskTrash() == false, "B32: 桌面干净时 CleanDeskTrash 应返回 false")

    s.cash = 200
    local foodItem = Items.BAR[1]
    V.assert(foodItem ~= nil, "B32: Items.BAR[1] 应存在")
    local okBuy = Needs.BuyItem(s, foodItem, false)
    V.assert(okBuy == true and (s.p1.deskTrash or 0) >= 1, "B32: 吃喝消费后桌面应产生待清理包装垃圾")
    local okClean = GameEngine.CleanDeskTrash()
    V.assert(okClean == true and (s.p1.deskTrash or 0) == 0, "B32: CleanDeskTrash 应清空桌面垃圾")

    -- 3) 23:00 包夜提醒在 2x 跳过整点(23:02)仍必触发，且拒绝后当晚不再重复弹窗
    GameEngine.StartNewGame("street")
    s = GameEngine.state
    s.p1.idVerified = true
    s.tutorialStep = 0
    s.phase = 1
    s.p1.pcOnline = true
    s.p1.cardBalance = 30
    s.p1.activity = "gold"
    s.p1.nightPass = false
    s.p1.askedNight = false
    s.p1.sleeping = false
    s.p1.inShift = false
    s.p1.st.en = 75
    s.p1.st.fu = 75
    s.p1.st.mo = 75
    s.p1.st.he = 85
    s.speedMul = 2
    s.minute = 23 * 60 + 2
    local sigNight = nil
    for _ = 1, 15 do
        local sig = GameEngine.Update(0.05, false, true)
        if sig == "ask_night" then
            sigNight = sig
            break
        end
    end
    V.assert(sigNight == "ask_night" and s.p1.askedNight == true and State.runtime.pendingNightAsk == true,
        "B32: 23:02 2倍速越过整点仍应触发 ask_night 并标记 askedNight, sig=" .. tostring(sigNight))
    GameEngine.AnswerNight(false)
    V.assert(s.p1.askedNight == true and State.runtime.pendingNightAsk == false,
        "B32: 拒绝包夜后应保持 askedNight=true 且清空 pendingNightAsk")
    s.minute = 23 * 60 + 25
    local reaskFound = false
    for _ = 1, 15 do
        if GameEngine.Update(0.05, false, true) == "ask_night" then
            reaskFound = true
            break
        end
    end
    V.assert(not reaskFound, "B32: 拒绝包夜后当晚不应反复弹窗提醒")

    -- 4) UITheme 置灰按钮对比度 + NarrativeModals 累倒界面平台快捷出金解锁青旅/洗浴
    local UIThemeMod = require("ui/UITheme")
    local disBtn = UIThemeMod.Button { text = "不可点", variant = "slate" }
    disBtn:SetBtnDisabled(true)
    V.assert(disBtn._disabled == true and disBtn._frameBg._disabled == true,
        "B32: 暗色主题置灰按钮应同步设置 _disabled 与底框 _disabled 状态")

    GameEngine.StartNewGame("street")
    s = GameEngine.state
    s.p1.idVerified = true
    s.tutorialStep = 0
    s.cash = 26
    s.p1.wallets.gold = 184.1
    s.p1.gold = 184.1
    NarrativeModals.OpenRestPrompt()
    local spotNet, spotWan = Market.CalcSpotSellAll(s)
    V.assert((spotWan or 0) >= 184 and (spotNet or 0) > 50,
        "B32: 累倒时应正确估算可秒到账的现价出金额度")
    local okSell, gotCash = Market.SpotSellAll(s)
    V.assert(okSell == true and (gotCash or 0) > 50,
        "B32: 累倒时现价出金应立即变现到账现金, gotCash=" .. tostring(gotCash))
    NarrativeModals.OpenRestPrompt()
    V.assert(s.cash >= 48 and (s.p1.gold or 0) < 0.5,
        "B32: 现价出金后现金应立即足以解锁青旅/洗浴且清空已售币, cash=" .. tostring(s.cash))

    print("[PASS] B32 飞向金币 / 吃喝清桌 / 23点包夜提醒 / 置灰对比与累倒快捷出金测试通过")
end

-- ============================================================================
-- B33: 手机「短视频」App（24条/上滑无限刷/每日回精力上限10）& QQ 三段式/生活好友/主动联系频率
-- ============================================================================
do
    local ShortVideoData = require("data/ShortVideoData")
    local ShortVideo = W.ShortVideo or require("phase1/ShortVideo")
    local LifeFriends = W.LifeFriends or require("phase1/LifeFriends")
    local QQBus = require("phase1/QQBus")

    GameEngine.StartNewGame("street")
    local s = GameEngine.state
    s.p1.idVerified = true
    s.tutorialStep = 0
    s.p1.hasEverBooted = true

    -- 1) 短视频数据校验 + 上滑无限循环 + 每日回复精力上限 10
    V.assert(#(ShortVideoData.LIST or {}) == 24, "B33: ShortVideoData 应包含 24 条短视频, got " .. tostring(#(ShortVideoData.LIST or {})))
    s.p1.st.en = 50
    local firstEntry = ShortVideo.GetEntryAt(s, 0)
    V.assert(firstEntry and firstEntry.id and firstEntry.img, "B33: ShortVideo.GetEntryAt(0) 应返回有效短视频条目")

    -- 同一条当天重复领取只能 +1 一次
    local g1, tot1, dup1 = ShortVideo.ClaimWatchEnergy(s, firstEntry.id)
    V.assert(g1 == 1 and tot1 == 1 and dup1 == false and s.p1.st.en == 51,
        "B33: 首条未看短视频应 +1 精力, en=" .. tostring(s.p1.st.en))
    local gDup, totDup, isDup = ShortVideo.ClaimWatchEnergy(s, firstEntry.id)
    V.assert(gDup == 0 and totDup == 1 and isDup == true and s.p1.st.en == 51,
        "B33: 当天重复看同一条不应重复回精力")

    -- 连续上滑 30 次（超过24条，验证无限循环），每日回精力严格封顶 10
    for _ = 1, 30 do
        local nxt = ShortVideo.Advance(s, 1, GameEngine.rng)
        V.assert(nxt and nxt.id, "B33: 上滑循环切换应始终返回有效短视频")
        ShortVideo.ClaimWatchEnergy(s, nxt.id)
    end
    local enToday, enCap = ShortVideo.GetDailyProgress(s)
    V.assert(enCap == 10 and enToday == 10 and s.p1.st.en == 60,
        string.format("B33: 当日刷短视频最多回复 10 精力, enToday=%s, en=%s", tostring(enToday), tostring(s.p1.st.en)))

    -- 点赞切换
    V.assert(ShortVideo.ToggleLike(s, firstEntry.id) == true, "B33: ToggleLike 应置为已赞")
    V.assert(ShortVideo.ToggleLike(s, firstEntry.id) == false, "B33: 再次 ToggleLike 应取消赞")

    -- 跨天后每日额度清零刷新
    s.day = (s.day or 1) + 1
    ShortVideo.Ensure(s, GameEngine.rng)
    local enNextDay = ShortVideo.GetDailyProgress(s)
    V.assert(enNextDay == 0, "B33: 跨天后短视频当日已回精力应清零, got " .. tostring(enNextDay))

    -- 2) QQ 三段式（群聊 / 常用联系人 / 好友）、8位生活好友默认在好友栏、主动发消息才升入常用联系人
    GameEngine.StartNewGame("street")
    s = GameEngine.state
    V.assert(PhoneModal.HasAlert(s) == false and PhoneModal.HasAnyAppAlert(s) == false,
        "B33: 新档开局不得因新增生活好友而出现初始假红点")
    V.assert(#(LifeFriends.ORDER or {}) == 8, "B33: 应恰好配置 8 位生活化普通好友")

    for _, fid in ipairs(LifeFriends.ORDER) do
        local lf = s.p1.lifeFriends and s.p1.lifeFriends[fid]
        V.assert(lf and lf.added == true and lf.unread == false,
            "B33: 生活好友应默认已加在好友栏且初始未亮红点: " .. tostring(fid))
        V.assert(QQBus.IsFrequentContact(s, "life:" .. fid) == false,
            "B33: 开局所有生活好友均不得预先进入常用联系人: " .. tostring(fid))
    end
    V.assert(QQBus.IsFrequentContact(s, "npc:mom") == false and QQBus.IsFrequentContact(s, "npc:xiaoliu") == false,
        "B33: 开局所有 NPC 均应先在好友栏，玩家主动联系后才进常用联系人")

    -- 第2天被动收到好友消息 -> 只增加未读，不进入常用联系人
    s.day = 2
    s.p1.hasEverBooted = true
    s.tutorialStep = 0
    local sentCnt = LifeFriends.TickProactive(s, GameEngine.rng)
    V.assert(sentCnt >= 1 and LifeFriends.HasUnread(s) == true,
        "B33: 第2天应有生活好友主动发来日常消息并点亮未读")
    local pingFid = nil
    for _, fid in ipairs(LifeFriends.ORDER) do
        local rec = s.p1.lifeFriends[fid]
        if rec and rec.pendingPing then
            pingFid = fid
            break
        end
    end
    V.assert(pingFid ~= nil, "B33: 应存在带 pendingPing 选项的待回复好友")
    V.assert(QQBus.IsFrequentContact(s, "life:" .. pingFid) == false,
        "B33: 仅对方发来消息而玩家未主动回复时，不得升入常用联系人")

    -- 玩家第2天主动选择第2个选项（没空/礼貌回复）+ 第3天再主动聊一次 -> 连续每日联系，升入常用联系人
    V.assert(LifeFriends.ReplyPing(s, pingFid, 2, GameEngine.rng) == true, "B33: 选择「没空」档回复应正常完成")
    V.assert(QQBus.IsFrequentContact(s, "life:" .. pingFid) == false,
        "B33: 仅单日联系 1 次尚不足以升入常用联系人")
    s.day = 3
    V.assert(LifeFriends.SendCasualChat(s, pingFid, 1) == true, "B33: 第3天主动发消息聊聊应成功")
    V.assert(QQBus.IsFrequentContact(s, "life:" .. pingFid) == true,
        "B33: 连续两天主动发消息联系后，该好友应自动升入常用联系人")

    -- 连续数日不联系后自动退出常用联系人
    s.day = 8
    V.assert(QQBus.IsFrequentContact(s, "life:" .. pingFid) == false,
        "B33: 多日未主动联系后，该好友应自动回落回好友栏")

    -- 3) UI 打开/切页/打开生活好友聊天与短视频 App 无 nil 报错
    PhoneModal.OpenApp("shortvideo")
    V.assert(PhoneModal.IsOpen() == true and PhoneModal.GetActiveApp() == "shortvideo", "B33: 手机应可打开短视频 App")
    PhoneModal.OpenApp("qq")
    V.assert(PhoneModal.GetActiveApp() == "qq", "B33: 应正常切换至企鹅QQ")
    PhoneModal.Open(pingFid)
    local _, vm = PhoneModal.GetQQViewState()
    V.assert(vm == "life_chat", "B33: 打开生活好友应进入 life_chat 聊天界面, got " .. tostring(vm))
    PhoneModal.Close()

    print("[PASS] B33 手机短视频(24条/回精力10) & QQ三段式/8生活好友/主动联系频率测试通过")
end

-- B34) 底部「任务」体系（每日4桶任务+满勤箱+里程碑迁入+南城上位履历6档干股+自由度双轨闭环）
do
    -- 1) 技能弹窗彻底去成就化：仅剩 3 个分类；成就可领不亮技能红点，改亮任务红点
    V.assert(#Skills.CATEGORIES == 3, "B34: Skills.CATEGORIES 应仅保留生活/搬砖/人脉 3 系")
    for _, c in ipairs(Skills.CATEGORIES) do
        V.assert(c.id ~= "ach", "B34: 技能养成不应再包含成就分页")
    end

    GameEngine.StartNewGame("street")
    local s = GameEngine.state
    local tk = Tasks.Ensure(s)
    V.assert(tk ~= nil and #(Tasks.GetDailyTasks(s)) == 4, "B34: 每日任务应按4桶抽满4项")
    V.assert(Tasks.HasNavAlert(s) == false and Skills.HasNavAlert(s) == false, "B34: 新档开局任务与技能均不应亮假红点")

    -- 达成 1 项里程碑 -> 仅任务亮红点，技能红点不亮；领取后获技能点 -> 技能亮红点
    Skills.AddStat(s, "roundsDone", 3)
    local _, _, mileReady = Tasks.CountAlerts(s)
    V.assert(mileReady >= 1 and Tasks.HasNavAlert(s) == true, "B34: 里程碑可领时任务图标必须亮红点")
    V.assert(Skills.HasNavAlert(s) == false, "B34: 未领技能点前，成就红点不得再亮在技能按钮上")

    local fameBefore = State.GetFame(s)
    local cardBefore = s.p1.cardBalance or 0
    local xpBefore = tk.xp or 0
    V.assert(Skills.ClaimMilestone(s, "m_round_3") == true, "B34: 里程碑领奖失败")
    V.assert((tk.xp or 0) == xpBefore + 15, "B34: 1点里程碑应额外发放 +15 历练")
    V.assert(State.GetFame(s) >= fameBefore + 1, "B34: 1点里程碑应额外发放 +1 名气")
    V.assert(Skills.HasNavAlert(s) == true, "B34: 获得1技能点后技能按钮应亮起")

    -- 2) 每日全天实质日程（核心/副业/创收/精力4桶）+ 自动耗精统计 + 满勤箱 + 跨天刷新校验
    local dailyList = Tasks.GetDailyTasks(s)
    V.assert(#dailyList == 4
        and dailyList[1].cfg.id == "d_grind_4"
        and dailyList[2].cfg.id == "d_day_job"
        and dailyList[3].cfg.id == "d_earn_120"
        and dailyList[4].cfg.id == "d_spend_65",
        "B34: Day1 应固定抽出 4 项实质全天日程（搬砖4轮/跑零工/创收120/消耗65精）")
    Skills.AddStat(s, "roundsDone", 1) -- 前面已+3，凑齐4轮
    State.AddDailyStat(s, "dayJobs", 1)
    State.RecordIncome(s, 130, "other")
    -- 验证 State.Bump 自动累计日常精力消耗（非睡眠降精65）
    s.p1.st.en = 90
    State.Bump(s)
    s.p1.st.en = 25
    State.Bump(s)

    local claimedToday = 0
    for _, it in ipairs(Tasks.GetDailyTasks(s)) do
        if it.ready and Tasks.ClaimDaily(s, it.cfg.id) then
            V.assert(Tasks.ClaimDaily(s, it.cfg.id) == false, "B34: 同一每日任务不可重复领取")
            claimedToday = claimedToday + 1
        end
    end
    V.assert(claimedToday == 4, "B34: 完成实质全天日程后应可全领 4 项每日任务, got " .. tostring(claimedToday))
    local chestSt = Tasks.GetChestStatus(s)
    V.assert(chestSt.ready == true, "B34: 领满3项日常后满勤箱应就绪")
    local lwBeforeChest = s.npcs.laowang.trust or 15
    local ptsBeforeChest = Skills.Ensure(s).pts or 0
    V.assert(Tasks.ClaimDailyChest(s) == true, "B34: 领取每日满勤箱失败")
    V.assert(Tasks.ClaimDailyChest(s) == false, "B34: 每日满勤箱不可重复领取")
    V.assert((Skills.Ensure(s).pts or 0) == ptsBeforeChest + 1 and (s.npcs.laowang.trust or 0) >= lwBeforeChest + 4,
        "B34: 每日满勤箱应额外发放 +1 技能点与老王好感 +4")

    -- 跨天清零每日状态但保留累计历练与履历档位
    local keepXp = tk.xp
    s.day = 2
    Tasks.Ensure(s)
    V.assert((tk.xp or 0) == keepXp and tk.chestClaimed == false and #(Tasks.GetDailyTasks(s)) == 4,
        "B34: 跨天应刷新今日4项实质日程与满勤箱并保留累计历练值")

    -- 3) 自由度校验：仅靠 30 项里程碑产出的总历练必须 >= 满档 620
    local totalMileXp = 0
    for _, m in ipairs(Skills.MILESTONES) do
        totalMileXp = totalMileXp + (Skills.GetMilestoneBonus(m).xp or 0)
    end
    V.assert(totalMileXp >= 620, "B34: 仅靠里程碑总历练(" .. tostring(totalMileXp) .. ")必须覆盖履历满档620")

    -- 4) 南城上位履历 6 档实效校验（效率+5%、白揭尽调、股价-¥200、1%+2%干股与二阶段继承）
    GameEngine.StartNewGame("street")
    local sTier = GameEngine.state
    local tkT = Tasks.Ensure(sTier)
    sTier.p1.st.en = 90; sTier.p1.st.fu = 80; sTier.p1.st.mo = 80
    local effBefore = Needs.Efficiency(sTier)

    tkT.xp = 650
    -- 1档：网吧熟面孔（晚晴+10情、网费+30）
    local sqT0 = sTier.p1.suwanqing.trust or 18
    local card0 = sTier.p1.cardBalance or 0
    V.assert(Tasks.ClaimTier(sTier, 1) == true, "B34: 领1档履历失败")
    V.assert((sTier.p1.suwanqing.trust or 0) >= sqT0 + 10 and (sTier.p1.cardBalance or 0) >= card0 + 30,
        "B34: 1档未正确发晚晴好感与网费")
    -- 2档：大厅技术流（效率+5%）
    V.assert(Tasks.ClaimTier(sTier, 2) == true, "B34: 领2档履历失败")
    V.assert(Needs.Efficiency(sTier) > effBefore * 1.04, "B34: 2档永久+5%搬砖效率未生效")
    -- 3档：极速自己人（白揭1项尽调）
    V.assert(Tasks.ClaimTier(sTier, 3) == true, "B34: 领3档履历失败")
    local invDone = 0
    for _, v in pairs(sTier.pandian.investigated or {}) do if v then invDone = invDone + 1 end end
    V.assert(invDone == 1, "B34: 3档应免费揭开1项盘店尽调")
    -- 4档：南城扛把子（每股再减¥200，即便满尽调也能减至¥3400）
    sTier.npcs.laowang.trust = 100
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do sTier.pandian.investigated[inv.key] = true end
    PanDian.RecomputeTerms(sTier)
    local ppsBefore = sTier.pandian.pricePerShare
    V.assert(Tasks.ClaimTier(sTier, 4) == true, "B34: 领4档履历失败")
    V.assert(sTier.pandian.pricePerShare == ppsBefore - 200, "B34: 4档每股认购价必须真实下降 ¥200")
    -- 5档：准合伙人（赠 1% 干股）
    local sh0 = sTier.pandian.sharePct or 0
    V.assert(Tasks.ClaimTier(sTier, 5) == true and sTier.pandian.sharePct == sh0 + 1 and sTier.pandian.unlocked == true,
        "B34: 5档应赠予 1% 干股并提前解锁盘店")
    -- 6档：极速接班人（再赠 2% 干股；且当持有至 >=11% 触发二阶段时附带额外口碑权威）
    V.assert(Tasks.ClaimTier(sTier, 6) == true and sTier.pandian.sharePct == sh0 + 3,
        "B34: 6档应再赠 2% 干股")
    local okGr, grRes = PanDian.GrantFreeShares(sTier, 27, "测试补齐")
    V.assert(okGr and grRes and grRes.enteredPhase2 == true and sTier.phase == 2 and sTier.pandian.sharePct >= 30,
        "B34: 免费干股合计满30%应正常切入二阶段管理员")
    V.assert(sTier.p2.reputation >= 3.4 and sTier.p2.authority >= 25,
        "B34: 6档履历二阶段开局口碑+0.2与权威+10未生效")

    -- 5) UI 打开与切换无 nil 报错
    GameEngine.StartNewGame("street")
    TaskModal.Open("daily")
    V.assert(TaskModal.IsOpen() == true and TaskModal.GetActiveTab() == "daily", "B34: TaskModal 默认应打开每日任务页")
    TaskModal.Open("milestone")
    V.assert(TaskModal.GetActiveTab() == "milestone", "B34: TaskModal 应可切至里程碑页")
    TaskModal.Close()
    SkillModal.Open("ach")
    V.assert(SkillModal.IsOpen() == true, "B34: SkillModal 传入旧 ach 参数时应安全回退打开技能页")
    SkillModal.Close()

    -- 6) 「出门办事」去手机咸鱼 + 新增社区诊所理疗校验
    GameEngine.StartNewGame("street")
    local sOut = GameEngine.state
    sOut.cash = 100
    sOut.p1.st.he = 50; sOut.p1.st.hy = 40; sOut.p1.st.mo = 40
    sOut.p1.chronic = { cervical = 45, stomach = 30, insomnia = 25 }
    local advMin = 0
    V.assert(Needs.VisitClinic(sOut, function(m) advMin = advMin + m end) == true, "B34: 社区诊所理疗应成功")
    V.assert(sOut.cash == 72 and advMin == 60 and sOut.p1.st.he == 72 and sOut.p1.chronic.cervical == 25,
        "B34: 社区诊所理疗扣费/耗时/回血/降劳损数值异常")
    V.assert(Needs.VisitClinic(sOut, function() end) == false, "B34: 社区诊所同日不可重复理疗")
    ModalRouter.OpenOut()
    V.assert(ModalGrid.IsOpen() == true, "B34: ModalRouter.OpenOut() 应正常开启出门办事弹窗")
    ModalGrid.Close()

    print("[PASS] B34 底部「任务」体系(每日4桶/满勤箱/里程碑/履历6档干股)全量测试通过")
end
