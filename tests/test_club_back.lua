-- UrhoX validation entry: 经营管理 → 网吧杯(俱乐部) 返回路径回归。
--   * 进入俱乐部后 clubNavBack 可见且有布局；点右上角 ×（已变为返回）能回到经营管理网格。
local UI = require("urhox-libs/UI")
local ModalNav = require("ui/ModalNav")
local ModalGrid = require("ui/ModalGrid")
local ModalRouter = require("ui/ModalRouter")
local EsportsMatchModal = require("ui/EsportsMatchModal")
local EsportsClub = require("phase2/EsportsClub")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local SaveService = require("core/SaveService")

local root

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
    root = UI.Panel { width = "100%", height = "100%", children = { clubOverlay } }
    UI.SetRoot(root)

    local s = State.New()
    s.phase, s.chapter, s.day, s.pandian.sharePct = 2, 8, 8, 100
    s.cash, s.p2.companyCash = 5000, 300000
    s.p2.level = 4
    EsportsClub.FormClub(s, {})
    GameEngine.state = s

    -- 1) 打开经营管理·商业扩张（用户截图1），再点「网吧杯」进入俱乐部（真实 Navigate 路径）
    ModalRouter.OpenManage(2)
    V.assert(ModalGrid.IsOpen(), "1.1 经营管理网格打开")
    V.assert(not ModalNav.HasBack(), "1.2 根入口无返回栈")
    ModalNav.Navigate(function() ModalGrid.Close() end,
        function() ModalRouter.OpenManage(2) end,
        function() EsportsMatchModal.Open() end, "manage")
    V.assert(EsportsMatchModal.IsOpen() and not ModalGrid.IsOpen(), "1.3 俱乐部打开且网格关闭")
    V.assert(ModalNav.HasBack(), "1.4 存在返回点")
end)

-- 隔几帧让 Yoga 布局生效后再验证与点击
V.atFrame(8, function()
    -- 2) 返回按钮可见且有布局（用户截图2 应看到的「‹ 返回」）
    local backBtn = assert(root:FindById("clubNavBack"), "2.1 clubNavBack 存在")
    V.assert(backBtn:IsVisible(), "2.2 clubNavBack 可见")
    local box = backBtn:GetAbsoluteLayout()
    V.assert(box.w == box.w and box.w > 40 and box.h > 20,
        "2.3 clubNavBack 有布局 " .. tostring(box.w) .. "x" .. tostring(box.h))

    -- 3) 点右上角 ×（有栈时已变「‹ 返回」）应回到经营管理
    tap("clubCloseBtn")
    V.assert(ModalGrid.IsOpen() and not EsportsMatchModal.IsOpen(), "3.1 点右上角返回到经营管理")
    V.assert(not ModalNav.HasBack(), "3.2 返回后栈清空")
    ModalGrid.Close()

    -- 4) 无栈时 × 保持全关行为
    EsportsMatchModal.Open()
    V.assert(EsportsMatchModal.IsOpen() and not ModalNav.HasBack(), "4.1 直接进入俱乐部无栈")
end)

V.atFrame(12, function()
    tap("clubCloseBtn")
    V.assert(not EsportsMatchModal.IsOpen() and not ModalGrid.IsOpen(), "4.2 无栈时 × 全关")
    print("CLUB_BACK_OK")
end)
