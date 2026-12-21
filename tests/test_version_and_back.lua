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
    local gridOverlay = ModalGrid.Build()
    local clubOverlay = EsportsMatchModal.Build(function() end, function() end)
    local sysOverlays = SystemModals.BuildAll(function() changed = changed + 1 end)
    root = UI.Panel { width = "100%", height = "100%", children = { gridOverlay, clubOverlay, sysOverlays[1] } }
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

    -- 2) 打开经营管理·商业扩张（用户截图1）
    ModalRouter.OpenManage(2)
    V.assert(ModalGrid.IsOpen(), "2.1 经营管理网格打开")
    V.assert(not ModalNav.HasBack(), "2.2 根入口无返回栈")
end)

-- 布局生效后，走真实点击链路：选中网吧杯 → 点确定 → 进俱乐部
V.atFrame(8, function()
    -- 3) 设置弹窗已关（早前验证过），网格第5格 = 网吧杯
    tap("gridCell5")
    tap("gridOkBtn")
    V.assert(EsportsMatchModal.IsOpen() and not ModalGrid.IsOpen(), "3.1 真实点击网吧杯进入俱乐部")
    V.assert(ModalNav.HasBack(), "3.2 返回栈已记录（修复外层兜底关闭后不被清空）")
end)

V.atFrame(12, function()
    -- 4) 点俱乐部右上角 ×（栈非空时为「‹ 返回」）应回到经营管理网格
    tap("clubCloseBtn")
    V.assert(ModalGrid.IsOpen() and not EsportsMatchModal.IsOpen(), "4.1 点右上角返回经营管理网格")
    V.assert(not ModalNav.HasBack(), "4.2 返回后栈清空")
    ModalGrid.Close()

    -- 5) 无栈场景（从主界面直接进俱乐部）：返回按钮常显，点击=关闭回主界面
    EsportsMatchModal.Open()
    local backBtn = assert(root:FindById("clubNavBack"), "5.1 clubNavBack 存在")
    V.assert(backBtn:IsVisible(), "5.2 无栈时返回按钮常显")
end)

V.atFrame(16, function()
    tap("clubNavBack")
    V.assert(not EsportsMatchModal.IsOpen() and not ModalGrid.IsOpen(), "5.3 无栈点返回直接关闭")
    print("VERSION_AND_BACK_OK")
end)
