-- UrhoX validation entry: 设置弹窗版本号显示 + 网吧杯返回路径（合并烟测）。
local UI = require("urhox-libs/UI")
local ModalNav = require("ui/ModalNav")
local ModalGrid = require("ui/ModalGrid")
local ModalRouter = require("ui/ModalRouter")
local EsportsMatchModal = require("ui/EsportsMatchModal")
local EsportsClub = require("phase2/EsportsClub")
local SystemModals = require("ui/SystemModals")
local GameVersion = require("data/GameVersion")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local SaveService = require("core/SaveService")

local root
local changed = 0

local function tap(id)
    local box = assert(root:FindById(id), id):GetAbsoluteLayout()
    assert(box.w > 0 and box.h > 0 and box.w == box.w, id .. " layout")
    local function event()
        return { x = (box.x + box.w / 2) * UI.GetScale(), y = (box.y + box.h / 2) * UI.GetScale(),
            pointerId = 1, isPrimary = true, pointerType = "touch" }
    end
    UI.HandlePointerDown(event())
    UI.HandlePointerUp(event())
end

V.atFrame(3, function()
    SaveService.SetMocks({ read = function() return nil end, write = function() return true end }, { userId = 0 })
    UI.Init({ theme = "default-dark", scale = UI.Scale.DESIGN_RESOLUTION(390, 680),
        fonts = { { family = "sans", weights = { normal = "Fonts/MiSans-Regular.ttf", bold = "Fonts/MiSans-Bold.ttf" } } } })
    UI.Theme.SetFontScale(0.75)
    GameEngine.Init()
    ModalGrid.Build()
    local clubOverlay = EsportsMatchModal.Build(function() end, function() end)
    local sysOverlays = SystemModals.BuildAll(function() changed = changed + 1 end)
    root = UI.Panel { width = "100%", height = "100%", children = { clubOverlay, sysOverlays[1] } }
    UI.SetRoot(root)

    -- 1) 版本号常量
    V.assert(GameVersion.VERSION ~= nil and GameVersion.VERSION ~= "", "1.1 GameVersion.VERSION 存在")
    V.assert(GameVersion.BUILD ~= nil and GameVersion.BUILD ~= "", "1.2 GameVersion.BUILD 存在")
    print("GAME_VERSION", GameVersion.VERSION, GameVersion.BUILD)

    local s = State.New()
    s.phase, s.chapter, s.day, s.pandian.sharePct = 2, 8, 8, 100
    s.cash, s.p2.companyCash = 5000, 300000
    s.p2.level = 4
    EsportsClub.FormClub(s, {})
    GameEngine.state = s

    -- 2) 打开设置弹窗（含版本号的界面）
    SystemModals.OpenSettings()
    V.assert(SystemModals.IsOpen(), "2.1 设置弹窗打开")
end)

V.atFrame(7, function()
    -- 3) 设置弹窗仍打开（版本号行随界面渲染；具体文本由 GAME_VERSION 打印对版）
    V.assert(SystemModals.IsOpen(), "3.1 设置弹窗仍打开（版本号随界面渲染）")
    SystemModals.CloseAll()

    -- 4) 网吧杯返回路径：经营管理 → 俱乐部 → 点右上角返回
    ModalRouter.OpenManage(2)
    V.assert(ModalGrid.IsOpen(), "4.1 经营管理网格打开")
    ModalNav.Navigate(function() ModalGrid.Close() end,
        function() ModalRouter.OpenManage(2) end,
        function() EsportsMatchModal.Open() end, "manage")
    V.assert(EsportsMatchModal.IsOpen() and ModalNav.HasBack(), "4.2 俱乐部打开且有返回点")
end)

V.atFrame(11, function()
    local backBtn = assert(root:FindById("clubNavBack"), "5.1 clubNavBack 存在")
    V.assert(backBtn:IsVisible(), "5.2 clubNavBack 可见")
    local box = backBtn:GetAbsoluteLayout()
    V.assert(box.w == box.w and box.w > 40 and box.h > 20, "5.3 clubNavBack 有布局")
    tap("clubCloseBtn")
    V.assert(ModalGrid.IsOpen() and not EsportsMatchModal.IsOpen(), "5.4 点右上角返回经营管理")
    V.assert(not ModalNav.HasBack(), "5.5 返回后栈清空")
    ModalGrid.Close()

    -- 6) 无栈场景（从主界面直接进俱乐部）：返回按钮常显，点击=关闭回主界面
    EsportsMatchModal.Open()
    V.assert(backBtn:IsVisible(), "6.1 无栈时返回按钮常显")
end)

V.atFrame(15, function()
    tap("clubNavBack")
    V.assert(not EsportsMatchModal.IsOpen() and not ModalGrid.IsOpen(), "6.2 无栈点返回直接关闭")
    print("VERSION_AND_BACK_OK")
end)
