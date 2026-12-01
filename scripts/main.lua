-- ============================================================================
-- 网吧搬砖模拟器 · 第一阶段 Demo（挂壁篇）
--   玩家是兜里没几个钱的精神小伙，在网吧上网打游戏赚钱：选座 → 开工 → 吃喝 → 出金 → 过夜
--   场景：等距单层网吧铺满竖屏（上半包厢、下半大厅、左下前台），四周是状态与操作
--   像素风：UI 基准像素 = 美术像素，整数倍放大，图片最近邻采样
-- ============================================================================

local UI = require("urhox-libs/UI")
local Art = require("wangba/ArtManifest")
local Pix = require("wangba/PixelKit")
local D = require("wangba/DemoState")
local SceneView = require("wangba/SceneView")
local Hud = require("wangba/Hud")

local CONFIG = {
    Title = "网吧搬砖模拟器",
    DesignWidth = 360,      -- 设计宽度（美术像素）
    DesignHeight = 640,     -- 用来限制横屏 / 平板时的放大倍数
}

local pixScale_ = 3         -- 1 个美术像素 = pixScale_ 个物理像素
---@type Widget|nil
local scene_ = nil

-- ============================================================================
-- 生命周期
-- ============================================================================

function Start()
    graphics.windowTitle = CONFIG.Title
    ApplyPortraitOrientation()

    pixScale_ = ComputePixelScale()
    print("[main] 屏幕 " .. graphics:GetWidth() .. "x" .. graphics:GetHeight() .. "，像素倍数 " .. pixScale_)

    UI.Init({
        theme = "default-dark",
        fonts = {
            { family = "sans", weights = { normal = "Fonts/MiSans-Regular.ttf" } },
            { family = "pixel", weights = { normal = "Fonts/FusionPixel12.ttf" } },
        },
        -- 像素风必须整数倍：基准像素直接等于美术像素
        scale = function() return pixScale_ end,
    })

    local face = "pixel"
    if UI.Theme and UI.Theme.FontFace then
        local ok, f = pcall(UI.Theme.FontFace, "pixel", "normal")
        if ok and f then face = f end
    end
    Pix.SetFont(face, nil)
    Pix.SetUIAtlas(Art.ui)

    scene_ = SceneView { position = "absolute", left = 0, top = 0, width = "100%", height = "100%" }
    UI.SetRoot(Hud.Build(scene_))

    SubscribeToEvent("Update", "HandleUpdate")
    print("[main] === Game Started: " .. CONFIG.Title .. " ===")
end

function Stop()
    UI.Shutdown()
end

function HandleUpdate(eventType, eventData)
    -- 切后台回来时单帧 dt 可能很大，钳制住
    local dt = math.min(eventData["TimeStep"]:GetFloat(), 0.05)
    D.Update(dt)
    Hud.Tick()
    if scene_ then scene_:Tick(dt) end
end

-- ============================================================================
-- 初始化
-- ============================================================================

--- 整数像素倍数：保证 360 美术像素宽能放下，横屏时再用高度限制
function ComputePixelScale()
    local w, h = graphics:GetWidth(), graphics:GetHeight()
    local k = math.floor(math.min(w / CONFIG.DesignWidth, h / CONFIG.DesignHeight))
    return math.max(1, k)
end

--- 手机端锁定竖屏；桌面 / WASM 不支持时忽略
function ApplyPortraitOrientation()
    if not common or not common.setDeviceOrientation then
        return
    end
    common.setDeviceOrientation({
        value = "portrait",
        onSuccess = function()
            print("[main] portrait orientation accepted")
        end,
        onError = function(err)
            print("[main] portrait orientation unsupported: " .. tostring(err and err.errMsg))
        end,
    })
end
