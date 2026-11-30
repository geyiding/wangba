-- ============================================================================
-- 网吧搬砖模拟器 (Wangba Zhuangban Simulator)
-- 空项目骨架：手机竖屏 + urhox-libs/UI
-- ============================================================================

local UI = require("urhox-libs/UI")

local CONFIG = {
    Title = "网吧搬砖模拟器",
    Subtitle = "项目已就绪",
}

---@type Widget|nil
local uiRoot_ = nil

-- ============================================================================
-- 生命周期
-- ============================================================================

function Start()
    graphics.windowTitle = CONFIG.Title

    ApplyPortraitOrientation()
    InitUI()
    CreateUI()

    print("[main] === Game Started: " .. CONFIG.Title .. " ===")
end

function Stop()
    UI.Shutdown()
end

-- ============================================================================
-- 初始化
-- ============================================================================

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

function InitUI()
    UI.Init({
        theme = "default-dark",
        fonts = {
            { family = "sans", weights = {
                normal = "Fonts/MiSans-Regular.ttf",
            } },
        },
        scale = UI.Scale.DEFAULT,
    })
end

-- ============================================================================
-- UI
-- ============================================================================

function CreateUI()
    uiRoot_ = UI.Panel {
        id = "gameUI",
        width = "100%",
        height = "100%",
        backgroundColor = { 18, 22, 32, 255 },
        children = {
            UI.SafeAreaView {
                width = "100%",
                height = "100%",
                justifyContent = "center",
                alignItems = "center",
                children = {
                    UI.Panel {
                        width = "88%",
                        maxWidth = 420,
                        padding = 24,
                        gap = 10,
                        backgroundColor = { 30, 35, 50, 235 },
                        borderRadius = 16,
                        borderWidth = 1,
                        borderColor = { 80, 90, 120, 100 },
                        alignItems = "center",
                        children = {
                            UI.Label {
                                text = CONFIG.Title,
                                fontSize = 22,
                                fontColor = { 255, 255, 255, 255 },
                                textAlign = "center",
                            },
                            UI.Label {
                                text = CONFIG.Subtitle,
                                fontSize = 13,
                                fontColor = { 140, 160, 200, 200 },
                                textAlign = "center",
                            },
                        },
                    },
                },
            },
        },
    }

    UI.SetRoot(uiRoot_)
end
