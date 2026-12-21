-- UrhoX validation entry: 弹窗返回栈 ModalNav 回归（栈语义 + 真实 UI 流）。
local UI = require("urhox-libs/UI")
local ModalNav = require("ui/ModalNav")
local ModalGrid = require("ui/ModalGrid")
local ModalRouter = require("ui/ModalRouter")
local NarrativeModals = require("ui/NarrativeModals")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local SaveService = require("core/SaveService")

V.atFrame(3, function()
    SaveService.SetMocks({ read = function() return nil end, write = function() return true end }, { userId = 0 })
    UI.Init({ theme = "default-dark", scale = UI.Scale.DESIGN_RESOLUTION(390, 680),
        fonts = { { family = "sans", weights = { normal = "Fonts/MiSans-Regular.ttf", bold = "Fonts/MiSans-Bold.ttf" } } } })
    UI.Theme.SetFontScale(0.75)
    GameEngine.Init()
    ModalGrid.Build()
    NarrativeModals.BuildAll(function() end)

    -- 1) 基础栈语义：Push 去重 / Back 弹栈恢复 / 空栈安全
    V.assert(not ModalNav.HasBack(), "1.1 初始无返回")
    local restored = 0
    ModalNav.Push(function() restored = restored + 1 end, "t")
    ModalNav.Push(function() restored = restored + 1 end, "t")
    V.assert(ModalNav.Depth() == 1, "1.2 同 tag 入栈去重")
    V.assert(ModalNav.Back() == true and restored == 1, "1.3 Back 弹栈并恢复一次")
    V.assert(not ModalNav.HasBack(), "1.4 弹空后无返回")
    V.assert(ModalNav.Back() == true, "1.5 空栈 Back 退化为直接关闭(无closeFn)")

    -- 2) Navigate 过程中的关闭动作不清栈
    ModalNav.Reset()
    ModalNav.Push(function() end, "keep")
    ModalNav.Navigate(function() ModalNav.Clear() end, function() end, function() end, "nav")
    V.assert(ModalNav.Depth() == 2, "2.1 Navigate 期间 Clear 被抑制")
    ModalNav.Reset()

    -- 3) 真实 UI 流：经营管理 → 分时定价 → 返回
    local s = State.New()
    s.phase, s.chapter, s.day, s.pandian.sharePct = 2, 7, 8, 30
    s.cash, s.p2.companyCash = 5000, 50000
    GameEngine.state = s
    ModalRouter.OpenManage(1)
    V.assert(ModalGrid.IsOpen(), "3.1 经营管理网格打开")
    V.assert(not ModalNav.HasBack(), "3.2 根入口不产生返回栈")
    ModalNav.Navigate(function() ModalGrid.Close() end,
        function() ModalRouter.OpenManage(1) end,
        function() NarrativeModals.OpenPricing() end, "manage")
    V.assert(NarrativeModals.IsOpen() and not ModalGrid.IsOpen(), "3.3 子界面打开且父关闭")
    V.assert(ModalNav.HasBack(), "3.4 子界面存在返回点")
    ModalNav.Back(function() NarrativeModals.Close() end)
    V.assert(ModalGrid.IsOpen() and not NarrativeModals.IsOpen(), "3.5 返回后父界面恢复")
    V.assert(not ModalNav.HasBack(), "3.6 返回后栈清空")
    ModalGrid.Close()

    -- 4) 子界面被直接关闭时应清空返回栈
    ModalNav.Navigate(function() ModalGrid.Close() end,
        function() ModalRouter.OpenManage(1) end,
        function() NarrativeModals.OpenDailyReport() end, "manage")
    V.assert(ModalNav.HasBack(), "4.1 再次进入子界面有返回点")
    NarrativeModals.Close()
    V.assert(not ModalNav.HasBack(), "4.2 直接关闭子界面清空返回栈")

    print("MODAL_NAV_OK")
end)
