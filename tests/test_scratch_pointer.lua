-- UrhoX validation entry: 早报刮刮卡指针回归（第二阶段鼠标左键与触摸都能刮开）。
local UI = require("urhox-libs/UI")
local Save = require("core/SaveService")
local Engine = require("core/GameEngine")
local State = require("core/State")
local DailyMorningModal = require("ui/DailyMorningModal")

local mem, root = {}, nil

local function dragMouse(box, sc)
    local x1 = (box.x + box.w * 0.2) * sc
    local y1 = (box.y + box.h * 0.5) * sc
    local x2 = (box.x + box.w * 0.8) * sc
    UI.HandleMouseDown(x1, y1, MOUSEB_LEFT)
    for i = 1, 10 do
        local u = i / 10
        UI.HandleMouseMove(x1 + (x2 - x1) * u, y1)
    end
    UI.HandleMouseUp(x2, y1, MOUSEB_LEFT)
end

local function dragTouch(box, sc)
    local x1 = (box.x + box.w * 0.2) * sc
    local y1 = (box.y + box.h * 0.5) * sc
    local x2 = (box.x + box.w * 0.8) * sc
    UI.HandleTouchBegin(7, x1, y1, 1)
    for i = 1, 10 do
        local u = i / 10
        UI.HandleTouchMove(7, x1 + (x2 - x1) * u, y1, 1)
    end
    UI.HandleTouchEnd(7, x2, y1)
end

V.atFrame(3, function()
    Save.SetMocks({ read = function(k) return mem[k] end,
        write = function(k, v) mem[k] = v; return true end }, { userId = 0 })
    UI.Init({ theme = "default-dark", scale = UI.Scale.DESIGN_RESOLUTION(390, 680),
        fonts = { { family = "sans", weights = { normal = "Fonts/MiSans-Regular.ttf", bold = "Fonts/MiSans-Bold.ttf" } } } })
    UI.Theme.SetFontScale(0.75)
    Engine.Init()
    local s = State.New()
    s.phase, s.chapter, s.day, s.pandian.sharePct = 2, 7, 8, 30
    s.cash, s.p2.companyCash = 5000, 50000
    Engine.state = s
    local overlay = DailyMorningModal.Build(function() return Engine.state end, function() end)
    root = UI.Panel { width = "100%", height = "100%", children = { overlay } }
    UI.SetRoot(root)
    DailyMorningModal.Open(1)
end)

V.atFrame(8, function()
    local s = Engine.state
    local canvas = assert(root:FindById("dailyFoil"), "dailyFoil canvas missing")
    local box = canvas:GetAbsoluteLayout()
    local sc = UI.GetScale()
    V.assert(box.w > 0 and box.h > 0, "scratch canvas should have a visible layout")

    dragMouse(box, sc)
    local mouseRatio = s.dailyLucky.scratchProgress or 0
    V.assert(mouseRatio > 0.01, "mouse drag should scratch foil, got " .. tostring(mouseRatio))

    -- 重置当日银漆，单独验证触摸拖动同样生效。
    s.dailyLucky.scratchProgress = 0
    s.dailyLucky.scratchMask = nil
    DailyMorningModal.Open(1)
    dragTouch(box, sc)
    local touchRatio = s.dailyLucky.scratchProgress or 0
    V.assert(touchRatio > 0.01, "touch drag should scratch foil, got " .. tostring(touchRatio))

    print("SCRATCH_POINTER_OK", string.format("%.3f/%.3f", mouseRatio, touchRatio))
end)
