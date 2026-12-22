-- ============================================================================
-- 网吧搬砖模拟器 · 主入口（正式商业完整版 Ch0 - Ch8）
--   * 场景：保留深夜等距像素风网吧核心舞台，周围全量换装参考图同款彩绘玻璃高清 UI
--   * 分辨率：UI.Scale.DESIGN_RESOLUTION(390, 680) + 默认 pixel 字体模式（0.75 倍点转像素校准）
--   * 基础设施：双端自动存档（30s本地 / 120s云端）+ 换设备防覆盖 + 切后台暂停存盘
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Canvas = require("ui/Canvas")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local SaveService = require("core/SaveService")
local Audio = require("core/AudioService")
local AdService = require("core/AdService")
local GameAlgoService = require("core/GameAlgoService")
local Needs = require("phase1/Needs")
local MiniPlayEngine = require("phase1/MiniPlayEngine")
local Crew = require("phase1/Crew")
local LiveEvents = require("phase1/LiveEvents")
local Skills = require("phase1/Skills")
local Browser = require("phase1/Browser")
local Collection = require("phase1/Collection")
local ItemMarket = require("phase1/ItemMarket")
local NpcStories = require("phase1/NpcStories")
local OrderGroup = require("phase1/OrderGroup")
local RedPacketGroup = require("phase1/RedPacketGroup")
local NightShift = require("phase1/NightShift")
local IdSniper = require("phase1/IdSniper")
local AuctionFlip = require("phase1/AuctionFlip")
local EsportsApp = require("phase1/EsportsApp")
local LifeFriends = require("phase1/LifeFriends")
local ShortVideo = require("phase1/ShortVideo")
local Girlfriend = require("phase1/Girlfriend")
local CornerAds = require("phase1/CornerAds")
local Tasks = require("phase1/Tasks")
local CafeSim = require("phase2/CafeSim")
local CafeMystery = require("phase2/CafeMystery")
local Competitor = require("phase2/Competitor")
local Expansion = require("phase2/Expansion")
local CafeGuidance = require("phase2/CafeGuidance")
local SceneView = require("ui/SceneView")
local TitleScreen = require("ui/TitleScreen")
local HudP1 = require("ui/HudP1")
local HudP2 = require("ui/HudP2")
local ModalGrid = require("ui/ModalGrid")
local NarrativeModals = require("ui/NarrativeModals")
local SystemModals = require("ui/SystemModals")
local PcDesktopModal = require("ui/PcDesktopModal")
local PcMiniPlayStage = require("ui/PcMiniPlayStage")
local WorkModeGuideModal = require("ui/WorkModeGuideModal")
local ManualPlay = require("phase1/ManualPlay")
local ReceptionModal = require("ui/ReceptionModal")
local SocialModal = require("ui/SocialModal")
local PhoneModal = require("ui/PhoneModal")
local CrewModal = require("ui/CrewModal")
local OrderModal = require("ui/OrderModal")
local SidePlayModal = require("ui/SidePlayModal")
local NightShiftModal = require("ui/NightShiftModal")
local SkillModal = require("ui/SkillModal")
local TaskModal = require("ui/TaskModal")
local BrowserModal = require("ui/BrowserModal")
local BossOpsModal = require("ui/BossOpsModal")
local RivalWarModal = require("ui/RivalWarModal")
local EsportsMatchModal = require("ui/EsportsMatchModal")
local EsportsBattleModal = require("ui/EsportsBattleModal")
local SweetSceneOverlay = require("ui/SweetSceneOverlay")
local SleepCutsceneOverlay = require("ui/SleepCutsceneOverlay")
local PanDianGoalModal = require("ui/PanDianGoalModal")
local TutorialGuide = require("ui/TutorialGuide")
local ConsumeModal = require("ui/ConsumeModal")
local MultiOpenModal = require("ui/MultiOpenModal")
local DialogChatModal = require("ui/DialogChatModal")
local CashFxOverlay = require("ui/CashFxOverlay")
local LootDropOverlay = require("ui/LootDropOverlay")
local CornerPopupOverlay = require("ui/CornerPopupOverlay")
local InteractiveAlertModal = require("ui/InteractiveAlertModal")
local Npcs = require("config/Npcs")
local LeaderboardService = require("core/LeaderboardService")
local LeaderboardModal = require("ui/LeaderboardModal")
local DailyLucky = require("phase1/DailyLucky")
local DailyMorningModal = require("ui/DailyMorningModal")
local ModalRouter = require("ui/ModalRouter")
local ModalNav = require("ui/ModalNav")
local PanDian = require("phase1/PanDian")
local Phase2TransitionOverlay = require("ui/Phase2TransitionOverlay")
local P2GoalBlueprintModal = require("ui/P2GoalBlueprintModal")
local EsportsClub = require("phase2/EsportsClub")
local EsportsChampionOverlay = require("ui/EsportsChampionOverlay")

local CONFIG = {
    Title = "我要买下这个网吧",
    DesignW = 390,
    DesignH = 680,
}

local scene_
local hostPanel_, sideBarCanvas_
local lastScreenW_, lastScreenH_ = 0, 0
local toastPanel_, toastLbl_
local lastToastModal = false
local bannerPanel_, bannerTitle_, bannerSub_
local lastBannerBottom_ = 186
local p2ContentNudgeCooldown_ = 16.0
local p2ContentNudgeIndex_ = 0
local lastToastText = ""

local function ApplyPortraitOrientation()
    if not common or not common.setDeviceOrientation then return end
    common.setDeviceOrientation({
        value = "portrait",
        onSuccess = function() print("[main] portrait orientation accepted") end,
        onError = function(err) print("[main] portrait unsupported: " .. tostring(err and err.errMsg)) end,
    })
end

local syncingScreens_ = false

local function SyncScreens()
    if syncingScreens_ then return end
    syncingScreens_ = true
    ModalNav.Reset() -- 场景/阶段切换时返回栈整体失效
    local ok, err = pcall(function()
    if GameEngine.mode == "title" then
        PcDesktopModal.Close()
        WorkModeGuideModal.Close()
        ReceptionModal.Close()
        SocialModal.Close()
        PhoneModal.Close()
        CrewModal.Close()
        OrderModal.Close()
        SidePlayModal.Close()
        NightShiftModal.Close()
        SkillModal.Close()
        TaskModal.Close()
        BrowserModal.Close()
        BrowserModal.CloseAlert()
        CornerPopupOverlay.ClearAll()
        LootDropOverlay.Clear()
        CashFxOverlay.Clear()
        ConsumeModal.CancelSilent()
        MultiOpenModal.Close()
        DialogChatModal.Close()
        BossOpsModal.Close()
        RivalWarModal.Close()
        EsportsMatchModal.Close()
        EsportsBattleModal.Close()
        SweetSceneOverlay.Close()
        SleepCutsceneOverlay.Close()
        PanDianGoalModal.Close()
        LeaderboardModal.Close()
        DailyMorningModal.Close()
        P2GoalBlueprintModal.Close()
        Phase2TransitionOverlay.Close()
        TitleScreen.SetVisible(true)
        HudP1.SetVisible(false)
        HudP2.SetVisible(false)
        TutorialGuide.Refresh(true)
    else
        TitleScreen.SetVisible(false)
        local s = GameEngine.state
        local p2 = (s and s.phase == 2)
        if p2 then
            PcDesktopModal.Close()
            WorkModeGuideModal.Close()
            ReceptionModal.Close()
            SocialModal.Close()
            PhoneModal.Close()
            CrewModal.Close()
            OrderModal.Close()
            SidePlayModal.Close()
            NightShiftModal.Close()
            SkillModal.Close()
            TaskModal.Close()
            BrowserModal.Close()
            BrowserModal.CloseAlert()
            ConsumeModal.CancelSilent()
            DialogChatModal.Close()
            EsportsBattleModal.Close()
            SweetSceneOverlay.Close()
            SleepCutsceneOverlay.Close()
            PanDianGoalModal.Close()
        else
            BossOpsModal.Close()
            RivalWarModal.Close()
            EsportsMatchModal.Close()
            P2GoalBlueprintModal.Close()
            EsportsChampionOverlay.Close()
        end
        HudP1.SetVisible(not p2)
        HudP2.SetVisible(p2)
    end
    end)
    syncingScreens_ = false
    if not ok then error(err) end
end

-- ---------------------------------------------------------------------------
-- 弹窗清单（单一事实来源）
--   四个判定函数共用一张表，避免手抄多份后漏加新弹窗导致互相漂移。
--   每项是 function(): boolean，统一在 AnyModalOpen 里求值。
-- ---------------------------------------------------------------------------
local MODAL_GUARDS = {
    function() return ModalGrid.IsOpen() end,
    function() return NarrativeModals.IsOpen() end,
    function() return SystemModals.IsOpen() end,
    function() return PcDesktopModal.IsOpen() end,
    function() return ReceptionModal.IsOpen() end,
    function() return SocialModal.IsOpen() end,
    function() return PhoneModal.IsOpen() end,
    function() return CrewModal.IsOpen() end,
    function() return OrderModal.IsOpen() end,
    function() return SidePlayModal.IsOpen() end,
    function() return NightShiftModal.IsOpen() end,
    function() return SkillModal.IsOpen() end,
    function() return TaskModal.IsOpen() end,
    function() return BrowserModal.IsOpen() end,
    function() return BrowserModal.IsAlertOpen() end,
    function() return InteractiveAlertModal.IsOpen() end,
    function() return BossOpsModal.IsOpen() end,
    function() return RivalWarModal.IsOpen() end,
    function() return EsportsMatchModal.IsOpen() end,
    function() return EsportsBattleModal.IsOpen() end,
    function() return SweetSceneOverlay.IsOpen() end,
    function() return SleepCutsceneOverlay.IsOpen() end,
    function() return PanDianGoalModal.IsOpen() end,
    function() return ConsumeModal.IsOpen() end,
    function() return MultiOpenModal.IsOpen() end,
    function() return DialogChatModal.IsOpen() end,
    function() return TutorialGuide.IsBlockingModalOpen() end,
    function() return LeaderboardModal.IsOpen() end,
    function() return DailyMorningModal.IsOpen() end,
    function() return WorkModeGuideModal.IsOpen() end,
    function() return Phase2TransitionOverlay.IsOpen() end,
    function() return P2GoalBlueprintModal.IsOpen() end,
    function() return EsportsChampionOverlay.IsOpen() end,
}

--- 逐项求值；skip 指定要跳过的判断（用于「桌面本身不算遮挡」这类场景）
local function AnyModalOpen(skip)
    for i = 1, #MODAL_GUARDS do
        if i ~= skip and MODAL_GUARDS[i]() then return true end
    end
    return false
end

local PC_DESKTOP_GUARD_IDX = 4
local TUTORIAL_GUARD_IDX = 27

local function IsAnyModalOpen()
    return AnyModalOpen(nil)
end

-- 仅当玩家当前「独占浏览网吧电脑屏」且上方没有任何覆盖弹窗时返回 true（用于隔离爆装浮窗，绝不抢占其他界面）
local function IsPcDesktopExclusive()
    if GameEngine.mode ~= "playing" or not PcDesktopModal.IsOpen() then return false end
    if AnyModalOpen(PC_DESKTOP_GUARD_IDX) then return false end
    if AdService.IsShowing() then return false end
    return true
end

local function IsSurpriseModalBlocked()
    if GameEngine.mode ~= "playing" then return true end
    return AnyModalOpen(nil) or AdService.IsShowing()
end

-- 右下角随机事件与提示角标情景白名单：
--   * 仅允许在「外主界面（无弹窗）」或「电脑挂机界面（PcDesktopModal）」时触发和显示；
--   * 玩家正在浏览手机、咸鱼/水吧论坛、技能、前台（或其它非白名单弹窗）时一律抑制弹出并隐藏当前角标。
local function IsCornerPopupAllowed()
    if GameEngine.mode ~= "playing" then return false end
    if (PcDesktopModal.HasMiniPlayOpen and PcDesktopModal.HasMiniPlayOpen())
        or (PcDesktopModal.HasInlineLiveEvent and PcDesktopModal.HasInlineLiveEvent())
    then
        return false
    end
    -- 电脑桌面本身是允许的场景，跳过对它的遮挡判断
    return not AnyModalOpen(PC_DESKTOP_GUARD_IDX)
end

-- 非 HUD 模块的 Refresh 依赖 uiVer 门控：只有状态真正变化（State.Bump）时才重算，
-- 避免打开手机/浏览器等重界面时每帧 60 次全量重建控件内容。
local lastRefreshUiVer_ = -1
local lastRefreshPhase_ = 0
local lastRefreshMode_ = ""
local lastRefreshModals_ = -1

--- 当前弹窗开关状态的指纹；任一弹窗打开/关闭都会变化，用于强制刷新
local function ModalFingerprint()
    local mask = 0
    for i = 1, #MODAL_GUARDS do
        if MODAL_GUARDS[i]() then
            mask = mask | (1 << (i - 1))
        end
    end
    return mask
end

--- 强制下一次 RefreshAllHud 无视门控（切场景、重载存档等场合调用）
local function InvalidateHudRefresh()
    lastRefreshUiVer_ = -1
    lastRefreshModals_ = -1
end

--- force 默认 true：外部显式调用（打开弹窗/切换界面后）一律立即刷新。
--- 只有 HandleUpdate 末尾的每帧调用传 false，走 uiVer + 弹窗指纹门控。
local function RefreshAllHud(force)
    if force == nil then force = true end
    local s = GameEngine.state
    local ver = s and s.uiVer or 0
    local phase = s and s.phase or 0
    local mode = GameEngine.mode
    local modalSig = ModalFingerprint()
    -- 满足任一条件才刷新：显式 force / 模式或阶段切换 / 弹窗开关变化 / uiVer 变化
    local dirty = force or mode ~= lastRefreshMode_ or phase ~= lastRefreshPhase_
        or lastRefreshUiVer_ < 0 or ver ~= lastRefreshUiVer_ or modalSig ~= lastRefreshModals_
    if not dirty then
        return
    end
    lastRefreshUiVer_ = ver
    lastRefreshPhase_ = phase
    lastRefreshMode_ = mode
    lastRefreshModals_ = modalSig

    if GameEngine.mode == "title" then
        TitleScreen.Refresh()
    elseif GameEngine.state then
        if GameEngine.state.phase == 2 then HudP2.Refresh() else HudP1.Refresh() end
    end
    if PcDesktopModal.IsOpen() then PcDesktopModal.Refresh() end
    if ReceptionModal.IsOpen() then ReceptionModal.Refresh() end
    if SocialModal.IsOpen() then SocialModal.Refresh() end
    if PhoneModal.IsOpen() then PhoneModal.Refresh() end
    if CrewModal.IsOpen() then CrewModal.Refresh() end
    if OrderModal.IsOpen() then OrderModal.Refresh() end
    if SidePlayModal.IsOpen() then SidePlayModal.Refresh() end
    if NightShiftModal.IsOpen() then NightShiftModal.Refresh() end
    if SkillModal.IsOpen() then SkillModal.Refresh() end
    if TaskModal.IsOpen() then TaskModal.Refresh() end
    if BrowserModal.IsOpen() then BrowserModal.Refresh() end
    if BossOpsModal.IsOpen() then BossOpsModal.Refresh() end
    if RivalWarModal.IsOpen() then RivalWarModal.Refresh() end
    if EsportsMatchModal.IsOpen() then EsportsMatchModal.Refresh() end
    if PanDianGoalModal.IsOpen() then PanDianGoalModal.Refresh() end
    if P2GoalBlueprintModal.IsOpen() then P2GoalBlueprintModal.Refresh() end
    if LeaderboardModal.IsOpen() then LeaderboardModal.Refresh() end
    if SystemModals.IsOpen() then SystemModals.Refresh() end
    TutorialGuide.Refresh(AnyModalOpen(TUTORIAL_GUARD_IDX))
end

local function TriggerPhase2HandoverIfNeeded(s, skipSyncIfNotTriggered)
    if s and s.phase == 2 and not (s._phase2CeremonyShown or (s.p2 and s.p2.ceremonyShown)) then
        s._phase2CeremonyShown = true
        if s.p2 then s.p2.ceremonyShown = true end
        LeaderboardService.SubmitProgress(s, true)
        SaveService.SaveLocal(s)
        CornerPopupOverlay.ClearAll()
        if State.runtime then
            State.runtime.chapterBanner = nil
            State.runtime.p2WelcomePending = false
        end
        Phase2TransitionOverlay.Play(s, {
            onMidpointSwap = function()
                DailyMorningModal.Close()
                NarrativeModals.Close()
                ModalGrid.Close()
                SystemModals.CloseAll()
                PanDianGoalModal.Close()
                TaskModal.Close()
                CornerPopupOverlay.ClearAll()
                SyncScreens()
                InvalidateHudRefresh()
                RefreshAllHud(true)
            end,
            onFinish = function()
                local cur = GameEngine.state
                local pct = (cur and cur.pandian and cur.pandian.sharePct) or 0
                local isBoss = pct >= PanDian.BOSS_SHARE_MIN
                if State.runtime then
                    State.runtime.chapterBanner = isBoss and {
                        title = "★ 控股超50% · 正式晋升网吧老板！",
                        subtitle = "一步入主极速网吧，开启完整经营权！",
                        t = 3.6,
                    } or {
                        title = "★ 持股达30% · 出任网吧管理员！",
                        subtitle = "接手定价、装机与商战经营！",
                        t = 3.6,
                    }
                    State.runtime.p2WelcomePending = true
                    State.runtime.p2NudgeCooldown = 0.6
                end
                SyncScreens()
                InvalidateHudRefresh()
                RefreshAllHud(true)
            end,
        })
        return true
    end
    if not skipSyncIfNotTriggered and not Phase2TransitionOverlay.IsOpen() then
        SyncScreens()
        RefreshAllHud()
    end
    return false
end

local function RunStartupCloudSync()
    SaveService.StartupSync(function()
        TitleScreen.Refresh()
    end)
end

local function BuildRootUI()
    scene_ = SceneView {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        onOpenReception = function(tabIdx) ModalRouter.OpenReception(tabIdx) end,
        onOpenSocial = function() ModalRouter.OpenSocial() end,
        onOpenWork = function() ModalRouter.OpenWork() end,
        onOpenMystery = function() ModalRouter.OpenBossOps(2); RefreshAllHud() end,
        onOpenP2Zone = function(zoneKey) ModalRouter.OpenManage(zoneKey == "frontdesk" and "staff" or "pricing"); RefreshAllHud() end,
        onSelectZone = function(zoneKey)
            GameEngine.SwitchSeatDirect(zoneKey)
            ModalRouter.OpenWork()
            RefreshAllHud()
        end,
    }

    local titleRoot = TitleScreen.Build({
        onContinue = function()
            local loaded = SaveService.PeekLocal()
            if loaded then
                GameEngine.LoadStateIntoPlay(loaded)
                SyncScreens()
            else
                State.Toast("未找到本地存档，请点开始闯荡")
            end
        end,
        onNewGame = function(originId)
            GameEngine.StartNewGame(originId)
            GameAlgoService.NewUserPoint(GameAlgoService.POINTS.START_NEW_GAME, { origin = tostring(originId or "street") })
            SyncScreens()
        end,
        onRequestNewGame = function(proceedFn)
            SystemModals.OpenDoubleResetConfirm({
                title1 = "警告：重开新档 (1/2)",
                msg1 = "将永久清除已有本地与云端存档！\n确定重开？",
                btn1 = "继续重开",
                title2 = "最后警告：确认清档 (2/2)",
                msg2 = "最后确认！点击立即彻底清档，无法恢复！",
                btn2 = "彻底清空重开",
                onConfirm = function()
                    SaveService.ResetAllSaves()
                    if proceedFn then proceedFn() end
                end,
            })
        end,
        onRequestForceNewGame = function(proceedFn)
            SystemModals.OpenDoubleResetConfirm({
                title1 = "警告：强制开新档 (1/2)",
                msg1 = "云端拉取失败，强开新档后续将覆盖云端旧档！",
                btn1 = "仍要继续",
                title2 = "最后警告：覆盖云端 (2/2)",
                msg2 = "最后确认！放弃读取并直接重置云端开启新档？",
                btn2 = "确认重置新档",
                onConfirm = function()
                    if proceedFn then proceedFn() end
                end,
            })
        end,
        onRetryCloud = RunStartupCloudSync,
        onOpenSettings = function() SystemModals.OpenSettings() end,
        onOpenLeaderboard = function()
            LeaderboardModal.Open("valuation")
            RefreshAllHud()
        end,
    })

    local hudP1Root = HudP1.Build({
        onWork = function()
            if PcDesktopModal.IsOpen() then
                local covered = PhoneModal.IsOpen() or CrewModal.IsOpen() or OrderModal.IsOpen()
                    or ReceptionModal.IsOpen() or SkillModal.IsOpen() or TaskModal.IsOpen() or ModalGrid.IsOpen()
                    or SidePlayModal.IsOpen()
                PhoneModal.Close(); CrewModal.Close(); OrderModal.Close()
                ReceptionModal.Close(); SkillModal.Close(); TaskModal.Close(); ModalGrid.Close(); SidePlayModal.Close()
                if not covered then PcDesktopModal.Close() end
                RefreshAllHud()
                return
            end
            ModalRouter.OpenWork()
        end,
        onBar = function() ModalRouter.OpenBar(1) end,
        onRecharge = function() ModalRouter.OpenReception(2) end,
        onSell = function(k) PhoneModal.OpenApp("market", "owned", k); RefreshAllHud() end,
        onSeat = ModalRouter.OpenSeat,
        onSleep = ModalRouter.OpenSleep,
        onOut = ModalRouter.OpenOut,
        onSkill = ModalRouter.OpenSkills,
        onTask = ModalRouter.OpenTasks,
        onOrders = ModalRouter.OpenOrders,
        onSocial = ModalRouter.OpenCrew,
        onPhoneHome = function() PhoneModal.OpenHome(); RefreshAllHud() end,
        onPhone = function() PhoneModal.OpenHome(); RefreshAllHud() end,
        onLedger = function() PhoneModal.OpenApp("ledger", true); RefreshAllHud() end,
        onStatGuide = function() NarrativeModals.OpenStatGuide() end,
        onMarket = function(k) PhoneModal.OpenApp("market", k); RefreshAllHud() end,
        onCrew = ModalRouter.OpenCrew,
        onDaily = function() DailyMorningModal.Open(1); RefreshAllHud() end,
        onStudioOrPanDian = ModalRouter.OpenCrew,
        onSettings = SystemModals.OpenSettings,
        onChapterGoal = ModalRouter.OpenChapterGoal,
    })

    local hudP2Root = HudP2.Build({
        onManage = ModalRouter.OpenManage,
        onUpgrade = ModalRouter.OpenUpgrade,
        onStaff = ModalRouter.OpenStaff,
        onMarketing = ModalRouter.OpenMarketing,
        onShop = ModalRouter.OpenShop,
        onShares = function()
            ModalRouter.OpenChapterGoal()
            RefreshAllHud()
        end,
        onFinance = function()
            ModalRouter.OpenFinance()
            RefreshAllHud()
        end,
        onBossOps = function() ModalRouter.OpenBossOps(1) end,
        onRivalWar = ModalRouter.OpenRivalWar,
        onEsportsClub = function() ModalRouter.OpenEsportsMatch(1) end,
        onBlueprint = function() P2GoalBlueprintModal.Open(1); RefreshAllHud() end,
        onDaily = function() DailyMorningModal.Open(1); RefreshAllHud() end,
        onNotice = SystemModals.OpenUpdateNotes,
        onComplaints = ModalRouter.OpenComplaints,
        onReport = function() NarrativeModals.OpenDailyReport() end,
        onCheckin = ModalRouter.OpenCheckin,
        onAchieve = ModalRouter.OpenAchieve,
        onExpand = function()
            ModalRouter.OpenManage(2)
        end,
        onLeaderboard = function()
            LeaderboardModal.Open("valuation")
            RefreshAllHud()
        end,
        onSettings = SystemModals.OpenSettings,
        onToggleBusiness = function()
            local s = GameEngine.state
            if not s or s.phase ~= 2 then return end
            if s.p2.stage == "prep" then
                CafeSim.StartDay(s)
            elseif s.p2.stage == "running" then
                GameEngine.TogglePause()
            elseif s.p2.stage == "report" then
                s.p2.stage = "prep"
                s.p2.minute = 9 * 60
                State.Bump(s)
            end
            RefreshAllHud()
        end,
    })

    local gridModalOverlay = ModalGrid.Build()
    local pcDesktopOverlay = PcDesktopModal.Build(function() return GameEngine.state end, {
        onBootPc = function(seatKey)
            local ok, reason = GameEngine.BootPc(seatKey)
            RefreshAllHud()
            return ok, reason
        end,
        onCheckoutPc = function()
            local ok = GameEngine.CheckoutPc()
            RefreshAllHud()
            return ok
        end,
        onSwitchSeat = function(seatKey)
            local ok = GameEngine.SwitchSeatDirect(seatKey)
            RefreshAllHud()
            return ok
        end,
        onSetMode = function(key, modeId)
            GameEngine.SetWorkMode(key, modeId)
            RefreshAllHud()
        end,
        onPractice = function(key)
            local ok = GameEngine.PracticeWork(key)
            RefreshAllHud()
            return ok
        end,
        onStartWork = function(key, extraOpts)
            local ok = GameEngine.StartWork(key, extraOpts)
            RefreshAllHud()
            return ok
        end,
        onOpenWindow = function(key, extraOpts)
            local ok = GameEngine.OpenWorkWindow(key, extraOpts)
            -- 默认亲自上手：有专属手操玩法的游戏，开窗后直接进手操（画在屏幕里）
            if ok and ManualPlay.HasMode(key) and not PcMiniPlayStage.IsOpen()
                and PcDesktopModal.IsOpen() and not MultiOpenModal.IsOpen() then
                PcDesktopModal.OpenMiniPlay(key)
            end
            RefreshAllHud()
            return ok
        end,
        onSwitchWindow = function(idx)
            local ok = GameEngine.SwitchWorkWindow(idx)
            RefreshAllHud()
            return ok
        end,
        onCloseWindow = function(idx)
            local ok = GameEngine.CloseWorkWindow(idx)
            RefreshAllHud()
            return ok
        end,
        onStopWork = function()
            GameEngine.CheckoutPc()
            RefreshAllHud()
        end,
        onOpenBar = function() ModalRouter.OpenBar(1) end,
        onOpenReception = function(tabIdx) ModalRouter.OpenReception(tabIdx) end,
        onOpenMarket = function(curKey) PhoneModal.OpenApp("market", "owned", curKey); RefreshAllHud() end,
        onCleanTrash = function()
            GameEngine.CleanDeskTrash()
            RefreshAllHud()
        end,
        onToggleBgm = function()
            GameEngine.TogglePcBgm()
            RefreshAllHud()
        end,
        onReplyQq = function(msgId, choiceIdx)
            GameEngine.ReplyQqMessage(msgId, choiceIdx)
            RefreshAllHud()
        end,
        onFixHallLag = function()
            GameEngine.FixHallLag()
            RefreshAllHud()
        end,
        onOpenQQ = function()
            local s2 = GameEngine.state
            local PrivateBoss = require("phase1/PrivateBoss")
            local bd = s2 and s2.p1 and s2.p1.boostDispatch
            local firstOffer = bd and ((bd.offers and bd.offers[1]) or bd.active) or nil
            if firstOffer then
                PhoneModal.Open(firstOffer.senderId or "feijie")
            else
                local pbReqs = s2 and PrivateBoss.GetPendingRequests(s2) or {}
                if #pbReqs > 0 then
                    PhoneModal.Open(nil, "requests")
                else
                    local activeB = s2 and PrivateBoss.GetActiveInquiryBoss(s2)
                    if activeB and activeB.inquiry and (activeB.inquiry.stage == "ask_take" or activeB.inquiry.stage == "ask_price" or activeB.inquiry.stage == "haggle") then
                        PhoneModal.Open(activeB.id)
                    else
                        PhoneModal.Open()
                    end
                end
            end
            RefreshAllHud()
        end,
        hasQqAlert = function()
            return PhoneModal.HasAlert(GameEngine.state)
        end,
        onAcceptBoostOrder = function(forceInterrupt)
            local ok = GameEngine.AcceptBoostOrder(forceInterrupt)
            RefreshAllHud()
            return ok
        end,
        onOpenBrowser = function(tabId)
            PhoneModal.OpenApp(tabId == "tieba" and "tieba" or "xianyu", tabId)
            RefreshAllHud()
        end,
        onOpenCollection = function()
            ModalRouter.OpenCollection()
            RefreshAllHud()
        end,
    })
    local receptionOverlay = ReceptionModal.Build(function() return GameEngine.state end, {
        onOpenDailyLucky = function()
            DailyMorningModal.Open(2)
            RefreshAllHud()
        end,
        onBuyBar = function(cfg)
            local s = GameEngine.state
            if not s then return end
            local ok, payload = Needs.BuyItem(s, cfg, false, nil, true)
            if ok and payload then
                ConsumeModal.Start(payload)
                RefreshAllHud()
            end
        end,
        onRecharge = function(tierId)
            GameEngine.RechargeCard(tierId)
            RefreshAllHud()
        end,
        onSetSeat = function(key)
            GameEngine.SetSeat(key)
            RefreshAllHud()
        end,
        onBuyNight = function()
            GameEngine.AnswerNight(true)
            RefreshAllHud()
        end,
        onSleep = function(optId)
            if GameEngine.RestAndAdvance(optId) then
                local sceneId = State.runtime.lastSleepScene or optId
                State.runtime.lastSleepScene = nil
                SleepCutsceneOverlay.Play(sceneId, nil, RefreshAllHud)
            end
            RefreshAllHud()
        end,
        onOpenSqChat = function()
            local s = GameEngine.state
            if not s or not s.p1 then return end
            local sq = s.p1.suwanqing or { trust = 18 }
            if sq.chattedDay == s.day then
                State.Toast("晚晴忙着对账呢：刚才不是聊过了？明天再聊")
                return
            end
            ReceptionModal.Close()
            local pool = Npcs.SUWANQING_CHATS or {}
            local sc = NpcStories.PickDailyChat(s, "suwanqing") or pool[((s.day - 1) % math.max(1, #pool)) + 1]
            if sc then
                DialogChatModal.Open({
                    name = "苏晚晴",
                    role = "极速网吧前台 · 吧台对话",
                    portrait = "portraits/npc_suwanqing.png",
                    npcLine = sc.npcLine,
                    choices = sc.choices,
                    onChoose = function(ch)
                        NpcStories.ApplyChoice(s, "suwanqing", sc.nodeId, ch)
                        GameEngine.InteractSuWanqing("chat", ch.trustDelta, ch.fx)
                        RefreshAllHud()
                        return string.format("好感+%d · 心情+%d", ch.trustDelta or 6, (ch.fx and ch.fx.mo) or 5)
                    end,
                })
            end
        end,
        onInteractSq = function(action)
            GameEngine.InteractSuWanqing(action)
            RefreshAllHud()
        end,
        onOpenNightShift = function()
            NightShiftModal.Open()
            RefreshAllHud()
        end,
    })
    local socialOverlay = SocialModal.Build(function() return GameEngine.state end, {
        onOpenBuddyChat = function(buddyId)
            local s = GameEngine.state
            if not s or not s.p1 then return end
            local cfg = Npcs.BUDDIES and Npcs.BUDDIES[buddyId]
            if not cfg then return end
            local bd = s.p1.buddies and s.p1.buddies[buddyId]
            if bd and bd.chattedDay == s.day then
                State.Toast(cfg.name .. "正在紧盯屏幕打本呢，今天已经聊过了")
                return
            end
            local pool = Npcs.BUDDY_CHATS and Npcs.BUDDY_CHATS[buddyId]
            local sc = NpcStories.PickDailyChat(s, buddyId) or (pool and pool[1])
            if sc then
                DialogChatModal.Open({
                    name = cfg.name,
                    role = cfg.seatLabel .. " · " .. cfg.role,
                    portrait = cfg.portrait,
                    npcLine = sc.npcLine,
                    choices = sc.choices,
                    onChoose = function(ch)
                        NpcStories.ApplyChoice(s, buddyId, sc.nodeId, ch)
                        GameEngine.InteractBuddy(buddyId, "chat", ch.trustDelta, ch.fx)
                        SocialModal.Refresh()
                        RefreshAllHud()
                        return string.format("%s好感+%d · 心情+%d", cfg.name, ch.trustDelta or 4, (ch.fx and ch.fx.mo) or 4)
                    end,
                })
            else
                GameEngine.InteractBuddy(buddyId, "chat")
                SocialModal.Refresh()
                RefreshAllHud()
            end
        end,
        onInteractBuddy = function(buddyId, action)
            GameEngine.InteractBuddy(buddyId, action)
            RefreshAllHud()
        end,
    })
    local consumeOverlay = ConsumeModal.Build(function() return GameEngine.state end, function()
        RefreshAllHud()
    end)
    local dialogChatOverlay = DialogChatModal.Build()
    local phoneOverlay = PhoneModal.Build(function() return GameEngine.state end, {
        onAction = function() RefreshAllHud() end,
        onSleep = function(optId)
            PhoneModal.Close()
            if GameEngine.RestAndAdvance(optId) then
                local sceneId = State.runtime.lastSleepScene or optId
                State.runtime.lastSleepScene = nil
                SleepCutsceneOverlay.Play(sceneId, nil, RefreshAllHud)
            end
            RefreshAllHud()
        end,
        getRng = function() return GameEngine.rng end,
        onOpenOrders = function()
            PhoneModal.OpenApp("orders")
            RefreshAllHud()
        end,
        onOpenPcLive = function()
            PcDesktopModal.Open("live")
            RefreshAllHud()
        end,
        onOpenMarket = function(curKey) PhoneModal.OpenApp("market", curKey); RefreshAllHud() end,
        onOpenPanDian = function() NarrativeModals.OpenPanDian() end,
        onAcceptBoostOrder = function(forceInterrupt)
            local s2 = GameEngine.state
            if not s2 or not s2.p1 or not s2.p1.pcOnline then
                State.Toast("请先点击「开机」上机，再接急单")
                return false
            end
            if GameEngine.AcceptBoostOrder(forceInterrupt) then
                PhoneModal.Close()
                PcDesktopModal.Open("live")
                RefreshAllHud()
                return true
            end
            return false
        end,
        onClaimQQOrder = function(offerUid)
            local s2 = GameEngine.state
            if not s2 then return false end
            if Crew.ClaimQQOrder(s2, offerUid) then
                PhoneModal.OpenApp("orders")
                RefreshAllHud()
                return true
            end
            return false
        end,
        onStartEsportsBattle = function(s2)
            EsportsBattleModal.OpenBattle(s2, GameEngine.rng)
            RefreshAllHud()
        end,
        onOpenLeaderboard = function(boardId)
            LeaderboardModal.Open(boardId or "valuation")
            RefreshAllHud()
        end,
    })
    local esportsBattleOverlay = EsportsBattleModal.Build(function() return GameEngine.state end, {
        onDirty = function() RefreshAllHud() end,
        onDone = function() RefreshAllHud() end,
        onGoSkills = function()
            ModalNav.Navigate(function() PhoneModal.Close() end,
                function() PhoneModal.OpenApp("esports") end,
                function() ModalRouter.OpenSkills() end, "phone")
            RefreshAllHud()
        end,
    })
    OrderModal.SetPhoneRedirect(function()
        PhoneModal.OpenApp("orders")
        RefreshAllHud()
    end)
    local crewOverlay = CrewModal.Build(function() return GameEngine.state end, {
        onAction = function() RefreshAllHud() end,
        onOpenOrders = function() ModalRouter.OpenOrders() end,
    })
    local orderOverlay = OrderModal.Build(function() return GameEngine.state end, {
        onAction = function() RefreshAllHud() end,
        onOpenPcLive = function()
            PcDesktopModal.Open("live")
            RefreshAllHud()
        end,
        onOpenQQ = function(npcId)
            OrderModal.Close()
            if npcId == "order_group" then
                PhoneModal.OpenGroup()
            else
                PhoneModal.Open(npcId or "feijie")
            end
            RefreshAllHud()
        end,
    })
    local sidePlayOverlay = SidePlayModal.Build(function() return GameEngine.state end, function()
        RefreshAllHud()
    end)
    local nightShiftOverlay = NightShiftModal.Build(function() return GameEngine.state end, {
        onAction = function() RefreshAllHud() end,
        getRng = function() return GameEngine.rng end,
        advanceMinutes = function(mins) GameEngine.AdvanceMinutes(mins) end,
    })
    local skillOverlay = SkillModal.Build(function() return GameEngine.state end, function()
        RefreshAllHud()
    end)
    local taskOverlay = TaskModal.Build(function() return GameEngine.state end, {
        onAction = function(meta)
            if meta and meta.enteredPhase2 then
                TriggerPhase2HandoverIfNeeded(GameEngine.state, true)
            end
            RefreshAllHud()
        end,
        onJumpRoute = function(route)
            ModalRouter.JumpToTaskRoute(route)
            RefreshAllHud()
        end,
    })
    local bossOpsOverlay = BossOpsModal.Build(function() RefreshAllHud() end)
    local rivalWarOverlay = RivalWarModal.Build(function() RefreshAllHud() end)
    local esportsMatchOverlay = EsportsMatchModal.Build(function() RefreshAllHud() end, function(payload)
        EsportsChampionOverlay.Play(payload, function() RefreshAllHud(true) end)
    end)
    local p2GoalBlueprintOverlay = P2GoalBlueprintModal.Build(function() return GameEngine.state end, {
        onOpenShares = function() ModalRouter.OpenChapterGoal(); RefreshAllHud() end,
        onOpenUpgrade = function() ModalRouter.OpenUpgrade(); RefreshAllHud() end,
        onOpenRival = function() ModalRouter.OpenRivalWar(); RefreshAllHud() end,
        onOpenExpand = function() ModalRouter.OpenManage(2); RefreshAllHud() end,
        onOpenClub = function() ModalRouter.OpenEsportsMatch(1); RefreshAllHud() end,
        onOpenLeaderboard = function() LeaderboardModal.Open("valuation"); RefreshAllHud() end,
    })
    local panDianGoalOverlay = PanDianGoalModal.Build(function() return GameEngine.state end, {
        onOpenPanDian = function()
            NarrativeModals.OpenPanDian()
            RefreshAllHud()
        end,
        onOpenEmpireGoal = function()
            P2GoalBlueprintModal.Open(1)
            RefreshAllHud()
        end,
        onBuyShares = function(pct)
            local ok, info = GameEngine.BuyCafeShares(pct)
            RefreshAllHud()
            return ok, info
        end,
    })
    local browserAlertOverlay = BrowserModal.BuildAlertOverlay()
    local tutorialCard = TutorialGuide.Build(function() RefreshAllHud() end)
    local narrativeOverlays = NarrativeModals.BuildAll(function(navTo)
        if navTo == "title" then
            ModalGrid.Close()
            PcMiniPlayStage.Close()
            PcDesktopModal.Close()
            ReceptionModal.Close()
            SocialModal.Close()
            PhoneModal.Close()
            CrewModal.Close()
            OrderModal.Close()
            SidePlayModal.Close()
            NightShiftModal.Close()
            SkillModal.Close()
            TaskModal.Close()
            BrowserModal.Close()
            BrowserModal.CloseAlert()
            BossOpsModal.Close()
            RivalWarModal.Close()
            EsportsMatchModal.Close()
            EsportsBattleModal.Close()
            SweetSceneOverlay.Close()
            SleepCutsceneOverlay.Close()
            PanDianGoalModal.Close()
            LeaderboardModal.Close()
            ConsumeModal.CancelSilent()
            DialogChatModal.Close()
            SystemModals.CloseAll()
            SyncScreens()
        elseif navTo == "reception" then
            ModalRouter.OpenReception(1)
            RefreshAllHud()
        else
            if not Phase2TransitionOverlay.IsOpen() then
                SyncScreens()
            end
            RefreshAllHud()
        end
    end)
    local sysOverlays = SystemModals.BuildAll(function(navTo)
        if navTo == "title" then
            ModalGrid.Close()
            PcMiniPlayStage.Close()
            PcDesktopModal.Close()
            WorkModeGuideModal.Close()
            ReceptionModal.Close()
            SocialModal.Close()
            PhoneModal.Close()
            CrewModal.Close()
            OrderModal.Close()
            SidePlayModal.Close()
            NightShiftModal.Close()
            SkillModal.Close()
            TaskModal.Close()
            BrowserModal.Close()
            BrowserModal.CloseAlert()
            BossOpsModal.Close()
            RivalWarModal.Close()
            EsportsMatchModal.Close()
            EsportsBattleModal.Close()
            SweetSceneOverlay.Close()
            SleepCutsceneOverlay.Close()
            PanDianGoalModal.Close()
            LeaderboardModal.Close()
            ConsumeModal.CancelSilent()
            DialogChatModal.Close()
            NarrativeModals.Close()
            SyncScreens()
        else
            if navTo == "reset" then
                TitleScreen.Refresh()
            end
            RefreshAllHud()
        end
    end)

    -- 非阻断章节达成横幅（pointerEvents="none"，居中避开左右状态栏）
    bannerTitle_ = UI.Label { text = "", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center" }
    bannerSub_ = UI.Label { text = "", fontSize = 12, color = UITheme.C.text, width = "100%", textAlign = "center", whiteSpace = "normal" }
    bannerPanel_ = UI.Panel {
        position = "absolute", left = "12%", width = "76%", bottom = 186, paddingHorizontal = 16, paddingVertical = 10,
        gap = 2, flexDirection = "column", pointerEvents = "none", zIndex = 45,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "cell_sel" }, bannerTitle_, bannerSub_ },
    }
    bannerPanel_:SetVisible(false)

    -- 底部动作区上方轻提示 Toast（located above bottom dock zIndex=75，永不与顶部横幅重叠）
    toastLbl_ = UI.Label {
        text = "", fontSize = 12, fontWeight = "normal", color = UITheme.C.white,
        width = "100%", textAlign = "center", whiteSpace = "normal", pointerEvents = "none",
    }
    toastPanel_ = UI.Panel {
        position = "absolute", left = "12%", width = "76%", bottom = 142, paddingHorizontal = 12, paddingVertical = 5,
        pointerEvents = "none", zIndex = 75,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "pill" }, toastLbl_ },
    }
    toastPanel_:SetVisible(false)

    local leaderboardOverlay = LeaderboardModal.Build(function() return GameEngine.state end)
    local dailyMorningOverlay = DailyMorningModal.Build(function() return GameEngine.state end, function()
        if not TriggerPhase2HandoverIfNeeded(GameEngine.state, true) then
            SyncScreens()
            RefreshAllHud()
        end
    end)
    local pcMiniPlayOverlay = PcMiniPlayStage.Build(function() return GameEngine.state end, function()
        RefreshAllHud()
    end)
    local workModeGuideOverlay = WorkModeGuideModal.Build(function() return GameEngine.state end, {
        onSwitchAuto = function()
            PcMiniPlayStage.SwitchToAuto()
            RefreshAllHud()
        end,
        onStartManual = function()
            PcDesktopModal.OpenMiniPlay()
            RefreshAllHud()
        end,
        onAction = function()
            RefreshAllHud()
        end,
    })
    local dockOverlay = HudP1.GetDockOverlay()
    local rootChildren = { scene_, titleRoot, hudP1Root, hudP2Root, tutorialCard, bannerPanel_, gridModalOverlay, pcDesktopOverlay, pcMiniPlayOverlay, workModeGuideOverlay, dockOverlay, receptionOverlay, socialOverlay, crewOverlay, orderOverlay, skillOverlay, taskOverlay, phoneOverlay, esportsBattleOverlay, panDianGoalOverlay, p2GoalBlueprintOverlay, sidePlayOverlay, nightShiftOverlay, bossOpsOverlay, rivalWarOverlay, esportsMatchOverlay, leaderboardOverlay, dailyMorningOverlay }
    if browserAlertOverlay then rootChildren[#rootChildren + 1] = browserAlertOverlay end
    for _, ov in ipairs(narrativeOverlays) do rootChildren[#rootChildren + 1] = ov end
    rootChildren[#rootChildren + 1] = dialogChatOverlay
    rootChildren[#rootChildren + 1] = consumeOverlay
    rootChildren[#rootChildren + 1] = MultiOpenModal.Build()
    for _, ov in ipairs(sysOverlays) do rootChildren[#rootChildren + 1] = ov end
    rootChildren[#rootChildren + 1] = toastPanel_
    rootChildren[#rootChildren + 1] = Phase2TransitionOverlay.Build()
    rootChildren[#rootChildren + 1] = EsportsChampionOverlay.Build()
    rootChildren[#rootChildren + 1] = CornerPopupOverlay.Build()
    rootChildren[#rootChildren + 1] = LootDropOverlay.Build()
    rootChildren[#rootChildren + 1] = CashFxOverlay.Build(function() HudP1.PulseCash() end)
    rootChildren[#rootChildren + 1] = AdService.BuildOverlay()
    rootChildren[#rootChildren + 1] = SweetSceneOverlay.Build()
    rootChildren[#rootChildren + 1] = SleepCutsceneOverlay.Build()

    hostPanel_ = UI.Panel {
        id = "canvas_host", width = "100%", height = "100%",
        overflow = "hidden", position = "relative",
        backgroundColor = { 28, 32, 88, 255 },
        children = rootChildren,
    }
    Canvas.ApplyHostStyle(hostPanel_)
    sideBarCanvas_ = Canvas.SideBarCanvas {
        position = "absolute", left = 0, top = 0, right = 0, bottom = 0, zIndex = 0,
    }
    return UI.Panel {
        id = "root", width = "100%", height = "100%",
        justifyContent = "center", alignItems = "center",
        backgroundColor = { 8, 12, 26, 255 },
        children = { sideBarCanvas_, hostPanel_ },
    }
end

function Start()
    -- 最早安全启动点初始化 GameGrowth SDK（不阻塞首屏，异常隔离）；后续埋点自行忽略未就绪状态
    GameAlgoService.Init()
    graphics.windowTitle = CONFIG.Title
    ApplyPortraitOrientation()

    UI.Init({
        theme = "default-dark",
        fonts = {
            { family = "sans", weights = { normal = "Fonts/MiSans-Regular.ttf", bold = "Fonts/MiSans-Bold.ttf" } },
        },
        scale = UI.Scale.DESIGN_RESOLUTION(CONFIG.DesignW, CONFIG.DesignH),
    })
    if UI.Theme and UI.Theme.SetFontScale then
        UI.Theme.SetFontScale(0.75) -- 抵消 pixel 模式 96/72 缩放，使字号精确匹配设计像素
    end

    if UI.Theme and UI.Theme.FontFace then
        local ok, f = pcall(UI.Theme.FontFace, "sans", "normal")
        if ok and f then UITheme.fontFace = f end
    end

    GameEngine.Init()
    SaveService.SetCallbacks(
        function() RefreshAllHud() end,
        function() RefreshAllHud() end
    )
    GameEngine.SetHooks({
        onPhaseChanged = function(s)
            TriggerPhase2HandoverIfNeeded(s, false)
        end,
        onOpenEvent = function(ev)
            local sNow = GameEngine.state
            if sNow and sNow.phase == 1 and not NarrativeModals.IsOpen() then
                CornerPopupOverlay.Enqueue({
                    kind = "event",
                    priority = 4,
                    dedupeKey = "event:" .. tostring(ev.id or ev.title or "rand"),
                    tag = "网吧动态 · 突发事件",
                    title = ev.title or "突发事件",
                    sub = ev.body or "点击查看详情与选择应对方式",
                    icon = "Textures/" .. (ev.portrait or "ui_hd/portraits/avatar_p1.png"),
                    openLabel = "过去看看",
                    closeLabel = "不理会",
                    duration = 24,
                    onOpen = function()
                        NarrativeModals.OpenEvent(ev)
                        RefreshAllHud()
                    end,
                    onDismiss = function()
                        GameEngine.DismissActiveEvent()
                        RefreshAllHud()
                    end,
                }, not IsCornerPopupAllowed())
            else
                NarrativeModals.OpenEvent(ev)
            end
        end,
        onEnding = function(ending) NarrativeModals.OpenEnding(ending) end,
    })
    ModalRouter.SetDirtyCallback(RefreshAllHud)
    ModalRouter.SetLeaderboardCallback(function(boardId)
        LeaderboardModal.Open(boardId or "valuation")
        RefreshAllHud()
    end)

    UI.SetRoot(BuildRootUI())
    GameAlgoService.NewUserPoint(GameAlgoService.POINTS.ENTER_TITLE)
    Canvas.ApplyScale()
    Canvas.ApplyHostStyle(hostPanel_)
    lastScreenW_ = graphics and graphics.width or 0
    lastScreenH_ = graphics and graphics.height or 0
    SyncScreens()
    RunStartupCloudSync()

    _G.__WANGBA = {
        GameEngine = GameEngine,
        State = State,
        SaveService = SaveService,
        AudioService = Audio,
        CafeSim = CafeSim,
        CafeGuidance = CafeGuidance,
        CafeMystery = CafeMystery,
        Competitor = Competitor,
        Expansion = Expansion,
        TitleScreen = TitleScreen,
        AdService = AdService,
        CornerAds = CornerAds,
        CornerPopupOverlay = CornerPopupOverlay,
        HudP1 = HudP1,
        HudP2 = HudP2,
        BossOpsModal = BossOpsModal,
        RivalWarModal = RivalWarModal,
        EsportsMatchModal = EsportsMatchModal,
        ModalGrid = ModalGrid,
        PcDesktopModal = PcDesktopModal,
        PcAutoLootShow = require("ui/PcAutoLootShow"),
        MiniPlayEngine = MiniPlayEngine,
        ManualPlay = require("phase1/ManualPlay"),
        PcMiniPlayStage = PcMiniPlayStage,
        Work = require("phase1/Work"),
        RaidScavenge = require("phase1/RaidScavenge"),
        Cargo = require("phase1/RaidCargo"),
        Stories = require("phase1/SideStories"),
        Market = require("phase1/Market"),
        DungeonLoot = require("phase1/DungeonLoot"),
        PrivateBlade = require("phase1/PrivateBlade"),
        MobaLane = require("phase1/MobaLane"),
        FantasyTurn = require("phase1/FantasyTurn"),
        LivePkStage = require("phase1/LivePkStage"),
        ArcadeTetris = require("phase1/ArcadeTetris"),
        ArcadeSiege = require("phase1/ArcadeSiege"),
        ArcadeMiner = require("phase1/ArcadeMiner"),
        ArcadeMerge = require("phase1/ArcadeMerge"),
        ArcadeMatch3 = require("phase1/ArcadeMatch3"),
        ArcadeBrick = require("phase1/ArcadeBrick"),
        ManualUiChrome = require("ui/ManualUiChrome"),
        ReceptionModal = ReceptionModal,
        SocialModal = SocialModal,
        PhoneModal = PhoneModal,
        Crew = Crew,
        CrewModal = CrewModal,
        OrderModal = OrderModal,
        LiveEvents = LiveEvents,
        SidePlayModal = SidePlayModal,
        NightShift = NightShift,
        NightShiftModal = NightShiftModal,
        IdSniper = IdSniper,
        AuctionFlip = AuctionFlip,
        Skills = Skills,
        SkillModal = SkillModal,
        Tasks = Tasks,
        TaskModal = TaskModal,
        Browser = Browser,
        Collection = Collection,
        ItemMarket = ItemMarket,
        NpcStories = NpcStories,
        BrowserModal = BrowserModal,
        TutorialGuide = TutorialGuide,
        ConsumeModal = ConsumeModal,
        MultiOpenModal = MultiOpenModal,
        DialogChatModal = DialogChatModal,
        CashFxOverlay = CashFxOverlay,
        LootDropOverlay = LootDropOverlay,
        InteractiveAlertModal = InteractiveAlertModal,
        NarrativeModals = NarrativeModals,
        SystemModals = SystemModals,
        Npcs = Npcs,
        DailyLucky = DailyLucky,
        DailyMorningModal = DailyMorningModal,
        PrivateBoss = require("phase1/PrivateBoss"),
        OrderGroup = OrderGroup,
        ModalRouter = ModalRouter,
        RedPacketGroup = RedPacketGroup,
        EsportsApp = EsportsApp,
        LifeFriends = LifeFriends,
        ShortVideo = ShortVideo,
        EsportsBattleModal = EsportsBattleModal,
        Needs = Needs,
        Girlfriend = Girlfriend,
        GirlfriendData = require("config/GirlfriendData"),
        SweetSceneOverlay = SweetSceneOverlay,
        SleepCutsceneOverlay = SleepCutsceneOverlay,
        PanDianGoalModal = PanDianGoalModal,
        LeaderboardService = LeaderboardService,
        LeaderboardModal = LeaderboardModal,
        WorkModeGuideModal = WorkModeGuideModal,
        Phase2TransitionOverlay = Phase2TransitionOverlay,
        P2GoalBlueprintModal = P2GoalBlueprintModal,
        EsportsClub = EsportsClub,
        EsportsChampionOverlay = EsportsChampionOverlay,
        TriggerPhase2Handover = TriggerPhase2HandoverIfNeeded,
        IsPcDesktopExclusive = IsPcDesktopExclusive,
        IsCornerPopupAllowed = IsCornerPopupAllowed,
        SyncScreens = SyncScreens,
        RefreshAllHud = RefreshAllHud,
    }

    SubscribeToEvent("Update", "HandleUpdate")
    SubscribeToEvent("InputFocus", "HandleInputFocus")
    SubscribeToEvent("ScreenMode", "HandleScreenMode")
    SubscribeToEvent("AppWillEnterBackground", "HandleAppBackground")
    SubscribeToEvent("KeyDown", "HandleKeyDown")
    print("[main] === 网吧搬砖模拟器 启动成功 ===")
end

function Stop()
    if GameEngine.mode == "playing" and GameEngine.state then
        SaveService.SaveNow(GameEngine.state)
    end
    GameAlgoService.Flush()
    Audio.Shutdown()
    UI.Shutdown()
end

function HandleScreenMode(eventType, eventData)
    local gw = graphics and graphics.width or 0
    local gh = graphics and graphics.height or 0
    lastScreenW_, lastScreenH_ = gw, gh
    Canvas.ApplyScale()
    Canvas.ApplyHostStyle(hostPanel_)
    InvalidateHudRefresh()
    RefreshAllHud(true)
end

function HandleAppBackground(eventType, eventData)
    Audio.SetPaused(true)
    if GameEngine.mode == "playing" and GameEngine.state then
        SaveService.SaveNow(GameEngine.state)
    end
end

function HandleInputFocus(eventType, eventData)
    local focused = eventData["Focus"]:GetBool()
    Audio.SetPaused(not focused)
    if focused and Audio.OnUserGesture then
        Audio.OnUserGesture()
    end
    if not focused and GameEngine.mode == "playing" and GameEngine.state then
        SaveService.SaveNow(GameEngine.state)
    end
end

function HandleKeyDown(eventType, eventData)
    local key = eventData["Key"]:GetInt()
    if key ~= KEY_ESCAPE and (not KEY_AC_BACK or key ~= KEY_AC_BACK) then return end
    if ConsumeModal.IsOpen() or SleepCutsceneOverlay.IsOpen() or SweetSceneOverlay.IsOpen() or AdService.IsShowing() or Phase2TransitionOverlay.IsOpen() or EsportsChampionOverlay.IsOpen() then
        return
    end
    if SystemModals.IsOpen() then SystemModals.CloseAll()
    elseif LeaderboardModal.IsOpen() then LeaderboardModal.Close()
    elseif DailyMorningModal.IsOpen() then DailyMorningModal.Close()
    elseif WorkModeGuideModal.IsOpen() then WorkModeGuideModal.Close()
    elseif InteractiveAlertModal.IsOpen() then InteractiveAlertModal.Close()
    elseif BrowserModal.IsAlertOpen() then BrowserModal.CloseAlert()
    elseif MultiOpenModal.IsOpen() then MultiOpenModal.Close()
    elseif DialogChatModal.IsOpen() then DialogChatModal.Close()
    elseif PanDianGoalModal.IsOpen() then PanDianGoalModal.Close()
    elseif P2GoalBlueprintModal.IsOpen() then P2GoalBlueprintModal.Close()
    elseif EsportsMatchModal.IsOpen() then EsportsMatchModal.Close()
    elseif RivalWarModal.IsOpen() then RivalWarModal.Close()
    elseif BossOpsModal.IsOpen() then BossOpsModal.Close()
    elseif ModalGrid.IsOpen() then ModalGrid.Close()
    elseif NarrativeModals.IsOpen() then NarrativeModals.Close()
    elseif ReceptionModal.IsOpen() then ReceptionModal.Close()
    elseif SocialModal.IsOpen() then SocialModal.Close()
    elseif PhoneModal.IsOpen() then PhoneModal.Close()
    elseif CrewModal.IsOpen() then CrewModal.Close()
    elseif OrderModal.IsOpen() then OrderModal.Close()
    elseif SidePlayModal.IsOpen() then SidePlayModal.Close()
    elseif NightShiftModal.IsOpen() then NightShiftModal.Close()
    elseif SkillModal.IsOpen() then SkillModal.Close()
    elseif TaskModal.IsOpen() then TaskModal.Close()
    elseif BrowserModal.IsOpen() then BrowserModal.Close()
    elseif PcDesktopModal.IsOpen() then PcDesktopModal.Close(true)
    elseif GameEngine.mode == "playing" then SystemModals.OpenSettings()
    end
    InvalidateHudRefresh()
    RefreshAllHud(true)
end

function HandleUpdate(eventType, eventData)
    local dt = math.min(math.max(eventData["TimeStep"]:GetFloat(), 0), 0.05)
    local gw = graphics and graphics.width or 0
    local gh = graphics and graphics.height or 0
    if gw > 0 and gh > 0 and (gw ~= lastScreenW_ or gh ~= lastScreenH_) then
        lastScreenW_, lastScreenH_ = gw, gh
        Canvas.ApplyScale()
        Canvas.ApplyHostStyle(hostPanel_)
        InvalidateHudRefresh()
    end
    local pcOpen = PcDesktopModal.IsOpen()
    local pcLive = PcDesktopModal.IsLiveRunning()
    local sNow = GameEngine.state
    local hasRunningWins = sNow and sNow.p1 and (#(sNow.p1.windows or {}) > 0 or sNow.p1.activity ~= nil)
    local phoneBlocking = PhoneModal.IsOpen() and (not PhoneModal.IsNonBlockingMode())
    local secOpen = ReceptionModal.IsOpen() or SocialModal.IsOpen() or phoneBlocking
        or CrewModal.IsOpen() or SidePlayModal.IsOpen() or NightShiftModal.IsOpen()
        or BossOpsModal.IsOpen() or RivalWarModal.IsOpen() or EsportsMatchModal.IsOpen() or P2GoalBlueprintModal.IsOpen()
        or EsportsBattleModal.IsOpen() or SweetSceneOverlay.IsOpen() or SleepCutsceneOverlay.IsOpen() or PanDianGoalModal.IsOpen()
        or ConsumeModal.IsOpen() or DialogChatModal.IsOpen() or TutorialGuide.IsBlockingModalOpen()
        or LeaderboardModal.IsOpen() or DailyMorningModal.IsOpen() or WorkModeGuideModal.IsOpen()
    local anyModal = IsAnyModalOpen()
    local pauseSim = ModalGrid.IsOpen() or NarrativeModals.IsOpen() or SystemModals.IsOpen()
        or BrowserModal.IsAlertOpen() or InteractiveAlertModal.IsOpen() or AdService.IsShowing() or SweetSceneOverlay.IsOpen()
        or Phase2TransitionOverlay.IsOpen() or EsportsChampionOverlay.IsOpen()
        or (PcDesktopModal.HasInlineLiveEvent and PcDesktopModal.HasInlineLiveEvent())
        or (pcOpen and not pcLive and not (PhoneModal.IsOpen() and hasRunningWins))
        or (PhoneModal.IsOpen() and not hasRunningWins)
        or secOpen
    local popupAllowed = IsCornerPopupAllowed()
    local modalBlocksPopup = not popupAllowed
    State.runtime.viewingRedPacketGroup = PhoneModal.IsViewingRedPacketGroup and PhoneModal.IsViewingRedPacketGroup() or false
    local signal = GameEngine.Update(dt, pauseSim, popupAllowed)

    if scene_ then scene_:Tick(dt) end
    PcDesktopModal.Tick(dt)
    if not WorkModeGuideModal.IsOpen() and not NarrativeModals.IsOpen() then
        PcMiniPlayStage.Tick(dt)
    end
    EsportsMatchModal.Tick(dt)
    DailyMorningModal.Tick(dt)
    ConsumeModal.Update(dt)
    NarrativeModals.Update(dt)
    PhoneModal.Update(dt)
    EsportsBattleModal.Update(dt)
    SleepCutsceneOverlay.Update(dt)
    SweetSceneOverlay.Update(dt)
    Phase2TransitionOverlay.Update(dt)
    EsportsChampionOverlay.Update(dt)
    AdService.Update(dt)
    LeaderboardService.Tick(dt)
    HudP1.Update(dt)
    if State.runtime.openBossMystery then
        State.runtime.openBossMystery = false
        ModalRouter.OpenBossOps(2)
        RefreshAllHud()
    end
    local cx, cy
    if sNow and sNow.phase == 2 and HudP2.GetCashTarget then
        cx, cy = HudP2.GetCashTarget()
    else
        cx, cy = HudP1.GetCashTarget()
    end
    local hrRef = (sNow and sNow.phase == 1) and math.max(15, State.EstimateIncomePerHour(sNow)) or 80
    local px, py = nil, nil
    if sNow and sNow.phase == 2 and HudP2.GetPersonalCashTarget then
        px, py = HudP2.GetPersonalCashTarget()
    end
    CashFxOverlay.Update(dt, cx, cy, hrRef, px and { px, py } or nil)
    local ltx, lty = PcDesktopModal.GetCoinTarget()
    if not ltx then ltx, lty = cx, cy end
    local pcExclusive = IsPcDesktopExclusive()
    local surpriseBlocked = IsSurpriseModalBlocked()
    -- 亲自上手期间：所有掉落卡片（后台窗口的 + 手操自己出的）一律不弹，退出手玩后再按队列处理
    local playingMini = PcMiniPlayStage.IsOpen()
    local function deferLootCard(lc)
        if not lc then return end
        if playingMini then
            State.runtime.deferredLootCards = State.runtime.deferredLootCards or {}
            local dq = State.runtime.deferredLootCards
            if #dq >= 8 then table.remove(dq, 1) end
            dq[#dq + 1] = lc
            return
        end
        LootDropOverlay.Enqueue(lc)
    end
    if State.runtime.pendingLootCard then
        local lc = State.runtime.pendingLootCard
        State.runtime.pendingLootCard = nil
        local isBig = (lc.tier == "gold" or lc.tier == "red" or (lc.tierLevel or 0) >= 2)
        if isBig or (sNow and sNow.phase == 1 and pcExclusive) then
            deferLootCard(lc)
        end
    end
    local surQ = State.runtime.pendingSurpriseCards
    if surQ and #surQ > 0 then
        for _, sc in ipairs(surQ) do
            deferLootCard(sc)
        end
        State.runtime.pendingSurpriseCards = {}
    end
    if playingMini then
        LootDropOverlay.SetSuppressed(true)
    else
        local dq = State.runtime.deferredLootCards
        if dq and #dq > 0 and not surpriseBlocked then
            -- 退出手玩后补弹攒下的卡片，一次只放一张，避免连刷盖屏
            LootDropOverlay.Enqueue(table.remove(dq, 1))
        end
        if surpriseBlocked and not pcExclusive then
            LootDropOverlay.SetSuppressed(true)
        elseif LootDropOverlay.IsSuppressed() and not LootDropOverlay.IsActive() then
            LootDropOverlay.SetSuppressed(false)
        end
    end
    LootDropOverlay.Update(dt, ltx, lty)
    if State.runtime.clearRpDropPopup or (sNow and sNow.phase == 1 and not RedPacketGroup.HasOpenPacket(sNow)) then
        State.runtime.clearRpDropPopup = false
        CornerPopupOverlay.ClearByKey("rp_drop")
    end
    if State.runtime.clearGroupOrderPopup or (sNow and sNow.phase == 1 and OrderGroup.CountOpenOffers(sNow) == 0) then
        State.runtime.clearGroupOrderPopup = false
        CornerPopupOverlay.ClearByKey("qq_group")
    end
    CornerPopupOverlay.Update(dt, modalBlocksPopup)

    local canModalInterrupt = not NarrativeModals.IsOpen() and not SleepCutsceneOverlay.IsOpen() and not SweetSceneOverlay.IsOpen()
        and not PanDianGoalModal.IsOpen() and not EsportsBattleModal.IsOpen()
        and not BossOpsModal.IsOpen() and not RivalWarModal.IsOpen() and not EsportsMatchModal.IsOpen() and not P2GoalBlueprintModal.IsOpen()
        and not DailyMorningModal.IsOpen() and not ConsumeModal.IsOpen() and not DialogChatModal.IsOpen()
        and not WorkModeGuideModal.IsOpen() and not LeaderboardModal.IsOpen() and not MultiOpenModal.IsOpen()
        and not BrowserModal.IsAlertOpen()
        and not AdService.IsShowing() and not InteractiveAlertModal.IsOpen()
        and not Phase2TransitionOverlay.IsOpen() and not EsportsChampionOverlay.IsOpen()
        and not SystemModals.IsOpen() and not ModalGrid.IsOpen()
    if State.runtime.pendingOfflineReport and canModalInterrupt then
        NarrativeModals.OpenOfflineReport(State.runtime.pendingOfflineReport)
    elseif signal == "order_result" and canModalInterrupt and sNow and sNow.phase == 1 then
        local res = State.runtime.pendingOrderResult
        State.runtime.pendingOrderResult = nil
        if res then NarrativeModals.OpenOrderResult(res) end
    elseif signal == "must_rest" and canModalInterrupt and sNow and sNow.phase == 1 then
        State.runtime.pendingRestPrompt = false
        NarrativeModals.OpenRestPrompt()
    elseif signal == "low_hunger" and canModalInterrupt and sNow and sNow.phase == 1 then
        State.runtime.pendingLowHungerAlert = false
        NarrativeModals.OpenLowHungerAlert()
    elseif signal == "live_event" and popupAllowed and sNow and sNow.phase == 1 then
        local ev = State.runtime.pendingLiveEvent
        State.runtime.pendingLiveEvent = nil
        if ev then
            if PcDesktopModal.IsOpen() and hasRunningWins then
                PcDesktopModal.OpenInlineLiveEvent(ev)
                RefreshAllHud()
            else
                CornerPopupOverlay.Enqueue({
                    kind = "live",
                    priority = 1,
                    dedupeKey = "live_event",
                    tag = (ev.gameShort or "游戏") .. " · 局内突发",
                    icon = ev.icon or ("Textures/ui_hd/icons/cover_" .. (ev.gameKey or "boost") .. ".png"),
                    title = ev.title or "实况突发事件",
                    sub = ev.body or "游戏出现临场突发情况",
                    openLabel = "进屏处理",
                    closeLabel = "忽略",
                    duration = 22,
                    onOpen = function()
                        ModalRouter.OpenWork()
                        PcDesktopModal.OpenInlineLiveEvent(ev)
                        RefreshAllHud()
                    end,
                }, modalBlocksPopup)
            end
        end
    elseif signal == "desk_alert" and popupAllowed and sNow and sNow.phase == 1 then
        local al = State.runtime.pendingDeskAlert
        State.runtime.pendingDeskAlert = nil
        if al then
            local cKind = (al.kind == "taskmgr" and "sys") or (al.kind == "phone_push" and "phone") or "ad"
            local cIcon = (al.kind == "taskmgr" and "Textures/ui_hd/alerts/alert_trojan_cpu.jpg")
                or (al.kind == "flash_deal" and "Textures/ui_hd/alerts/alert_flash_deal.jpg")
                or (al.kind == "phone_push" and "Textures/ui_hd/phone_apps/app_qq.png")
                or "Textures/ui_hd/alerts/alert_scam_box.jpg"
            local openTxt = (al.kind == "taskmgr" and "打开排查") or (al.kind == "phone_push" and "打开查看") or "打开看看"
            local closeTxt = (al.kind == "taskmgr" and "忽略") or "关闭"
            CornerPopupOverlay.Enqueue({
                kind = cKind,
                priority = (cKind == "sys" and 1) or (cKind == "phone" and 2) or 4,
                dedupeKey = "desk_" .. tostring(al.kind or "ad"),
                tag = al.cornerTag,
                icon = cIcon,
                title = al.cornerTitle or al.title,
                sub = al.cornerSub or al.subtitle,
                openLabel = openTxt,
                closeLabel = closeTxt,
                duration = 24,
                onOpen = function()
                    InteractiveAlertModal.Open(al)
                    RefreshAllHud()
                end,
                onDismiss = function()
                    local stNow = GameEngine.state
                    if stNow then
                        if al.kind == "scam_ad" then
                            Browser.ResolveDeskAlert(stNow, al, "dismiss")
                        elseif al.kind == "taskmgr" then
                            Browser.ResolveDeskAlert(stNow, al, "ignore")
                        elseif al.kind == "phone_push" or al.kind == "flash_deal" then
                            Browser.ResolveDeskAlert(stNow, al, "skip")
                        end
                    end
                    RefreshAllHud()
                end,
            }, modalBlocksPopup)
        end
    elseif signal == "ask_night" and canModalInterrupt then
        State.runtime.pendingNightAsk = false
        ModalRouter.OpenNightAsk()
    elseif signal == "p1_daily_summary" and not modalBlocksPopup then
        NarrativeModals.OpenP1DailySummary(false)
    elseif signal == "daily_report" and not modalBlocksPopup then
        NarrativeModals.OpenDailyReport()
    end

    local rt = State.runtime
    if rt.pendingGroupNotice then
        local viewingGroup = PhoneModal.IsViewingGroup and PhoneModal.IsViewingGroup()
        local gn = rt.pendingGroupNotice
        rt.pendingGroupNotice = nil
        if sNow and OrderGroup.CountOpenOffers(sNow) > 0 and not viewingGroup then
            local isFlash = (gn.tier == "lightning")
            CornerPopupOverlay.Enqueue({
                kind = "phone",
                priority = 2,
                dedupeKey = "qq_group",
                tag = isFlash and "企聊派单群 · 手慢无" or "企聊派单群 · 新派单",
                icon = "Textures/ui_hd/portraits/npc_feijie.png",
                title = string.format("[%s] %s", gn.gameShort or "代练", gn.title or "群内急单"),
                sub = string.format("%s发群：赚¥%d · 押¥%d（%s）",
                    gn.sender or "飞姐", gn.reward or 68, gn.deposit or 30,
                    isFlash and "同伙盯着秒抢" or "进群拼手速扣1"),
                openLabel = "进群抢单",
                closeLabel = "忽略",
                duration = 12,
                onOpen = function()
                    PhoneModal.OpenGroup()
                    RefreshAllHud()
                end,
            }, modalBlocksPopup)
        end
    end
    if rt.pendingShiftNotice then
        local snN = rt.pendingShiftNotice
        rt.pendingShiftNotice = nil
        if not NightShiftModal.IsOpen() then
            CornerPopupOverlay.Enqueue({
                kind = "shift",
                priority = 3,
                dedupeKey = "night_shift",
                tag = "吧台招顶班 · 21:00起",
                icon = "Textures/ui_hd/icons/shift_badge.png",
                title = string.format("今晚顶夜班网管（保底¥%d+）", snN.pay or 75),
                sub = "免今晚包夜网费 · 兼开吧台副机稳打币",
                openLabel = "去前台顶班",
                closeLabel = "今晚不去",
                duration = 16,
                onOpen = function()
                    ReceptionModal.OpenNightShiftEntry()
                    RefreshAllHud()
                end,
            }, modalBlocksPopup)
        end
    end
    if rt.pendingLilyNotice then
        local ln = rt.pendingLilyNotice
        rt.pendingLilyNotice = nil
        if sNow and not Girlfriend.IsMoodFrozen(sNow) then
            CornerPopupOverlay.Enqueue({
                kind = "lily",
                priority = 4,
                dedupeKey = "lily_msg",
                tag = "特别关心 · 莉莉",
                icon = "Textures/ui_hd/lily/lily_avatar.png",
                title = ln.title or "莉莉发来消息",
                sub = ln.sub or "等你陪她聊两句",
                openLabel = "去看消息",
                closeLabel = "稍后回",
                duration = 15,
                onOpen = function()
                    PhoneModal.Open("lily")
                    RefreshAllHud()
                end,
            }, modalBlocksPopup)
        end
    end
    if rt.pendingMorningNotice then
        rt.pendingMorningNotice = nil
        if sNow and not DailyMorningModal.IsOpen() then
            local tr = DailyLucky.GetTrend(sNow)
            local hasDraw = sNow.dailyLucky and sNow.dailyLucky.todayDraw and not sNow.dailyLucky.todayDraw.claimed
            CornerPopupOverlay.Enqueue({
                kind = "daily",
                priority = 2,
                dedupeKey = "daily_morning",
                tag = "08:00 极速早报",
                icon = "Textures/ui_hd/daily/icon_daily_news.png",
                title = hasDraw and "锦鲤签开奖！刮卡抽干股" or ("早报风口：" .. (tr.name or "开奖送好礼")),
                sub = tr.short or "免费刮刮卡 + 明日幸运签已上新",
                openLabel = "看报领奖",
                closeLabel = "稍后看",
                bottomOffset = (sNow and sNow.phase == 2) and 146 or 78,
                duration = 18,
                onOpen = function()
                    DailyMorningModal.Open(hasDraw and 2 or 1)
                    RefreshAllHud()
                end,
            }, modalBlocksPopup)
        end
    end
    if rt.pendingSniperNotice then
        rt.pendingSniperNotice = nil
        if sNow and sNow.phase == 1 and not (PhoneModal.IsOpen() and PhoneModal.GetActiveApp and PhoneModal.GetActiveApp() == "sniper") then
            CornerPopupOverlay.Enqueue({
                kind = "sniper",
                priority = 2,
                dedupeKey = "id_sniper",
                tag = "开服风口 · 08:00新榜",
                icon = "Textures/ui_hd/phone_apps/app_sniper.png",
                title = "爆款新游今日开服抢注！",
                sub = "短ID/靓号/初始号已上新，手快直接翻倍出",
                openLabel = "进手机抢注",
                closeLabel = "稍后看",
                duration = 14,
                onOpen = function()
                    PhoneModal.OpenApp("sniper")
                    RefreshAllHud()
                end,
            }, modalBlocksPopup)
        end
    end
    if rt.pendingAuctionNotice then
        local anN = rt.pendingAuctionNotice
        rt.pendingAuctionNotice = nil
        if sNow and sNow.phase == 1 and not (PhoneModal.IsOpen() and PhoneModal.GetActiveApp and PhoneModal.GetActiveApp() == "auction") then
            CornerPopupOverlay.Enqueue({
                kind = "auction",
                priority = 3,
                dedupeKey = "auction_flip",
                tag = "拍卖行 · 版本更新落地",
                icon = "Textures/ui_hd/phone_apps/app_auction.png",
                title = "版本大更新！大宗材料洗牌",
                sub = (anN.headline and anN.headline ~= "") and anN.headline or "多款版本材料暴涨暴跌，速进拍卖行出货/抄底",
                openLabel = "进拍卖行",
                closeLabel = "略过",
                duration = 14,
                onOpen = function()
                    PhoneModal.OpenApp("auction")
                    RefreshAllHud()
                end,
            }, modalBlocksPopup)
        end
    end
    if rt.pendingRedPacketInvite then
        local rpi = rt.pendingRedPacketInvite
        rt.pendingRedPacketInvite = nil
        if sNow and sNow.phase == 1 then
        CornerAds.NotifyAdPopupShown()
        CornerPopupOverlay.Enqueue({
            kind = "phone",
            priority = 1,
            dedupeKey = "rp_invite",
            tag = "大佬爆神装 · 撒红包",
            icon = rpi.bossAvatar or "Textures/ui_hd/portraits/npc_haoge.png",
            title = string.format("%s爆【%s】发红包雨！", rpi.bossName or "豪哥", rpi.bossDropItem or "神装"),
            sub = "看广告进群领 ¥5-¥100 老板红包",
            openLabel = "看广告进群",
            closeLabel = "略过",
            duration = 16,
            onDismiss = function()
                local stNow = GameEngine.state
                if stNow then RedPacketGroup.DismissInvite(stNow) end
                CornerAds.NotifyAdPopupClosed()
            end,
            onOpen = function()
                CornerAds.NotifyAdPopupClosed()
                AdService.ShowRewardAd("redpacket_group", "进群畅抢10-20轮大佬红包", function()
                    local stNow = GameEngine.state
                    if stNow then
                        RedPacketGroup.JoinAfterAd(stNow, GameEngine.rng)
                        PhoneModal.OpenRedPacketGroup()
                        RefreshAllHud()
                    end
                end, function()
                    local stNow = GameEngine.state
                    if stNow then RedPacketGroup.DismissInvite(stNow) end
                end)
            end,
        }, modalBlocksPopup)
        end
    end
    if sNow and (sNow.phase == 1 or sNow.phase == 2) then
        CornerAds.Update(sNow, dt, GameEngine.rng, modalBlocksPopup or CornerPopupOverlay.IsOpen() or AdService.IsInFlight())
    end
    if rt.pendingCornerAd then
        local ad = rt.pendingCornerAd
        rt.pendingCornerAd = nil
        if sNow and sNow.phase == 2 and CornerPopupOverlay.IsOpen() then
            rt.pendingCornerAd = ad
        else
        CornerAds.NotifyAdPopupShown()
        CornerPopupOverlay.Enqueue({
            kind = "ad",
            priority = 4,
            dedupeKey = ad.dedupeKey,
            tag = ad.tag,
            icon = ad.icon,
            title = ad.title,
            sub = ad.sub,
            openLabel = ad.openLabel or "查看详情",
            closeLabel = ad.closeLabel or "暂不需要",
            bottomOffset = (sNow and sNow.phase == 2) and 146 or 78,
            duration = 24,
            onDismiss = function()
                CornerAds.NotifyAdPopupClosed()
            end,
            onOpen = function()
                CornerAds.NotifyAdPopupClosed()
                AdService.ShowRewardAd(ad.placementKey, ad.detailDesc, function()
                    local stNow = GameEngine.state
                    if not stNow then return end
                    if ad.placementKey == "double_yield" then
                        CornerAds.ActivateDoubleYield(stNow)
                    elseif ad.placementKey == "warehouse_15x" then
                        CornerAds.ClaimPremiumSell(stNow, ad.quoteBase)
                    elseif ad.placementKey == "cafe_airdrop" then
                        local _, res = CornerAds.ClaimAirdrop(stNow)
                        if res and res.enteredPhase2 then
                            TriggerPhase2HandoverIfNeeded(stNow, false)
                        end
                    elseif ad.placementKey == "p2_influencer" then
                        CornerAds.ClaimP2Influencer(stNow)
                    elseif ad.placementKey == "p2_rival_counter" then
                        CornerAds.ClaimP2RivalCounter(stNow)
                    elseif ad.placementKey == "p2_hw_box" then
                        local okHw, resHw = CornerAds.ClaimP2HardwareBox(stNow, GameEngine.rng)
                        if okHw and resHw and resHw.openedPending then
                            ModalRouter.OpenBossOps(1)
                        end
                    end
                    RefreshAllHud()
                end)
            end,
        }, modalBlocksPopup)
        end
    end
    if sNow and sNow.phase == 2 then
        if rt.p2WelcomePending and sNow.p2 and sNow.p2.stage ~= "prep" then
            rt.p2WelcomePending = false
        end
        if modalBlocksPopup then
            rt.p2WasModalBlocked = true
        else
            if rt.p2WasModalBlocked then
                rt.p2WasModalBlocked = false
                if rt.activeP2Guide and CornerPopupOverlay.IsOpen()
                    and not CafeGuidance.IsStillValid(sNow, rt.activeP2Guide) then
                    CornerPopupOverlay.ClearByKey(rt.activeP2Guide.dedupeKey)
                    rt.activeP2Guide = nil
                end
                rt.p2NudgeCooldown = math.min(rt.p2NudgeCooldown or 2.5, 2.5)
            end
            if rt.activeP2Guide and CornerPopupOverlay.IsOpen() then
                local curPayload = CornerPopupOverlay.GetCurrentPayload()
                if not curPayload or curPayload.dedupeKey ~= rt.activeP2Guide.dedupeKey then
                    rt.activeP2Guide = nil
                elseif not CafeGuidance.IsStillValid(sNow, rt.activeP2Guide) then
                    CornerPopupOverlay.ClearByKey(rt.activeP2Guide.dedupeKey)
                    rt.activeP2Guide = nil
                    rt.p2NudgeCooldown = math.min(rt.p2NudgeCooldown or 2.0, 2.0)
                end
            end
        end
    end
    if sNow and sNow.phase == 2 and not modalBlocksPopup and not AdService.IsInFlight()
        and not rt.pendingCornerAd
        and not sNow.paused and (sNow.p2.stage == "prep" or sNow.p2.stage == "report" or sNow.p2.stage == "running") then
        rt.p2ElapsedSec = (rt.p2ElapsedSec or 0) + dt
        if rt.p2NudgeDay ~= sNow.day then
            rt.p2NudgeDay = sNow.day
            rt.p2NudgeSeen = {}
            rt.p2MicroDay = sNow.day
            rt.p2MicroCount = 0
            rt.p2MicroUsed = {}
            rt.p2NudgeCooldown = math.min(rt.p2NudgeCooldown or 3.5, 3.5)
        end
        rt.p2DismissedUntil = rt.p2DismissedUntil or {}
        local popupReady = not CornerPopupOverlay.IsOpen() and CornerPopupOverlay.GetQueueSize() == 0
        if popupReady then
            rt.activeP2Guide = nil
            rt.p2NudgeCooldown = (rt.p2NudgeCooldown or 0) - dt
        end
        if popupReady and (rt.p2NudgeCooldown or 0) <= 0 then
            rt.p2NudgeIndex = (rt.p2NudgeIndex or 0) + 1
            local guide = CafeGuidance.Make(sNow, rt.p2NudgeIndex, rt.p2DismissedUntil, rt.p2ElapsedSec, rt)
            if guide then
                rt.activeP2Guide = guide
                CornerPopupOverlay.Enqueue({
                    kind = guide.kind or "staff",
                    priority = guide.priority,
                    dedupeKey = guide.dedupeKey,
                    tag = guide.tag,
                    title = guide.title,
                    sub = guide.sub,
                    icon = guide.icon,
                    openLabel = guide.openLabel,
                    closeLabel = guide.closeLabel,
                    duration = guide.duration,
                    bottomOffset = 146,
                    accent = guide.accent,
                    openVar = guide.openVar,
                    tagBg = guide.tagBg,
                    titleCol = guide.titleCol,
                    onOpen = function()
                        rt.activeP2Guide = nil
                        if guide.key == "welcome_open_day" then
                            rt.p2WelcomePending = false
                        end
                        local latest = GameEngine.state
                        if latest and latest.phase == 2 then
                            local ok, meta = CafeGuidance.Resolve(latest, guide, GameEngine.rng, SaveService.prefs, rt)
                            if ok then
                                SaveService.SavePrefs()
                                SaveService.MarkDirty(latest, true)
                                if meta and meta.submitLb then
                                    LeaderboardService.SubmitProgress(latest, true)
                                end
                                if meta and meta.openClubMatch then
                                    EsportsMatchModal.Open(1)
                                end
                                SyncScreens()
                                rt.p2NudgeCooldown = guide.cooldownAfter or 5.0
                            else
                                rt.p2NudgeCooldown = 3.0
                            end
                            RefreshAllHud(true)
                        end
                    end,
                    onDismiss = function()
                        rt.activeP2Guide = nil
                        if guide.key == "welcome_open_day" then
                            rt.p2WelcomePending = false
                        end
                        rt.p2DismissedUntil = rt.p2DismissedUntil or {}
                        rt.p2DismissedUntil[guide.dismissKey or guide.key] = (rt.p2ElapsedSec or 0) + (guide.dismissCooldown or 55.0)
                        rt.p2NudgeCooldown = 6.0
                    end,
                }, false)
                rt.p2NudgeCooldown = guide.cooldownAfter or 5.5
            else
                rt.p2NudgeCooldown = 10.0
            end
        end
    elseif sNow and sNow.phase ~= 2 then
        rt.activeP2Guide = nil
        rt.p2DismissedUntil = {}
        rt.p2WasModalBlocked = false
        rt.p2NudgeSeen = {}
        rt.p2NudgeCooldown = 4.0
    end

    if rt.pendingRedPacketDrop then
        local rpd = rt.pendingRedPacketDrop
        rt.pendingRedPacketDrop = nil
        if sNow and sNow.phase == 1 and RedPacketGroup.HasOpenPacket(sNow) and not (PhoneModal.IsViewingRedPacketGroup and PhoneModal.IsViewingRedPacketGroup()) then
            CornerPopupOverlay.Enqueue({
                kind = "phone",
                priority = 1,
                dedupeKey = "rp_drop",
                tag = "大佬庆功群 · 新红包",
                icon = rpd.bossAvatar or "Textures/ui_hd/portraits/npc_haoge.png",
                title = string.format("%s发出第%d轮庆功红包", rpd.bossName or "老板", rpd.round or 1),
                sub = "点击进群拼手速领 ¥5-¥100 红包",
                openLabel = "进群抢包",
                closeLabel = "稍后",
                duration = 12,
                onOpen = function()
                    PhoneModal.OpenRedPacketGroup()
                    RefreshAllHud()
                end,
            }, modalBlocksPopup)
        end
    end
    if rt.pendingEsportsNotice then
        local en = rt.pendingEsportsNotice
        rt.pendingEsportsNotice = nil
        if sNow and sNow.phase == 1 and not (PhoneModal.IsOpen() and PhoneModal.GetActiveApp and PhoneModal.GetActiveApp() == "esports") then
            CornerPopupOverlay.Enqueue({
                kind = "esports",
                priority = 1,
                dedupeKey = "esports_ready",
                tag = "电竞赛事 · 即将开打",
                icon = "Textures/ui_hd/phone_apps/app_esports.png",
                title = en.title or "网吧争霸赛 · 即将开打",
                sub = en.sub or "轮到你出场！点击立即前往赛程出战",
                openLabel = "前往参赛",
                closeLabel = "稍后",
                duration = 20,
                onOpen = function()
                    PhoneModal.OpenApp("esports", "bracket")
                    RefreshAllHud()
                end,
            }, modalBlocksPopup)
        end
    end
    if rt.pendingFeijiePrivNotice then
        local fp = rt.pendingFeijiePrivNotice
        rt.pendingFeijiePrivNotice = nil
        if sNow and sNow.phase == 1 then
        CornerPopupOverlay.Enqueue({
            kind = "phone",
            priority = 1,
            dedupeKey = "feijie_priv",
            tag = "飞姐青睐 · 私发肥单",
            icon = "Textures/ui_hd/portraits/npc_feijie.png",
            title = string.format("[%s] %s 赚¥%d", fp.gameShort or "代练", fp.title or "大老板单", fp.reward or 88),
            sub = "已优先私发给你，点进私聊接单或转群",
            openLabel = "看飞姐私聊",
            closeLabel = "待会看",
            duration = 14,
            onOpen = function()
                PhoneModal.Open("feijie")
                RefreshAllHud()
            end,
        }, modalBlocksPopup)
        end
    end

    if rt.toast.t > 0 and rt.toast.text ~= "" then
        local toastMode = CornerPopupOverlay.IsOpen() and "corner"
            or (anyModal and ((sNow and sNow.phase == 2) and "modal_p2" or "modal") or (TutorialGuide.IsVisible() and "guide" or "hud"))
        if lastToastModal ~= toastMode then
            lastToastModal = toastMode
            local b = (toastMode == "corner") and 212
                or ((toastMode == "modal") and 80 or ((toastMode == "modal_p2") and 18 or ((toastMode == "guide") and 212 or 142)))
            toastPanel_:SetStyle({ bottom = b })
        end
        if lastToastText ~= rt.toast.text then
            lastToastText = rt.toast.text
            toastLbl_:SetText(rt.toast.text)
        end
        toastPanel_:SetVisible(true)
    else
        toastPanel_:SetVisible(false)
    end

    if rt.chapterBanner then
        local bb = CornerPopupOverlay.IsOpen() and ((sNow and sNow.phase == 2) and 294 or 226) or 186
        if lastBannerBottom_ ~= bb then
            lastBannerBottom_ = bb
            bannerPanel_:SetStyle({ bottom = bb })
        end
        bannerTitle_:SetText(rt.chapterBanner.title or "")
        bannerSub_:SetText(rt.chapterBanner.subtitle or "")
        bannerPanel_:SetVisible(true)
    else
        bannerPanel_:SetVisible(false)
    end

    -- 每帧调用：走 uiVer + 弹窗指纹门控，无变化时不重算任何界面
    RefreshAllHud(false)
end
