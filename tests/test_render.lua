-- ============================================================================
-- 纯 Lua 渲染冒烟测试（不依赖引擎）
--   用 NanoVG / UI 桩把 Start → Update → Render 跑一遍：待机态、交互态（收金币/投诉/提示）、极值态
--   严格模式：任何 nvg 调用收到 nil / NaN 参数立即失败；引用的贴图文件必须存在
-- 运行：lua5.4 tests/test_render.lua   （在仓库根目录）
-- ============================================================================

package.path = "scripts/?.lua;" .. package.path

local calls, errors = 0, 0
local function check(name, ...)
    calls = calls + 1
    local n = select("#", ...)
    for i = 1, n do
        local v = select(i, ...)
        if v == nil then error(name .. ": 第 " .. i .. " 个参数是 nil", 3) end
        if type(v) == "number" and v ~= v then error(name .. ": 第 " .. i .. " 个参数是 NaN", 3) end
    end
end

-- ---------------- NanoVG 桩 ----------------
local imgCount = 0
local loadedPaths = {}
function nvgRGBA(r, g, b, a) check("nvgRGBA", r, g, b, a); return { r, g, b, a } end
function nvgCreateImage(vg, path, flags)
    check("nvgCreateImage", vg, path, flags)
    local f = io.open("assets/" .. path, "rb")
    if not f then error("贴图不存在: assets/" .. path) end
    f:close()
    loadedPaths[path] = true
    imgCount = imgCount + 1
    return imgCount
end
function nvgImagePattern(vg, ox, oy, ex, ey, ang, img, alpha)
    check("nvgImagePattern", vg, ox, oy, ex, ey, ang, img, alpha)
    return { img = img }
end
for _, nm in ipairs({ "nvgBeginPath", "nvgFill", "nvgSave", "nvgRestore" }) do
    _G[nm] = function(vg) check(nm, vg) end
end
function nvgRect(vg, x, y, w, h) check("nvgRect", vg, x, y, w, h) end
function nvgFillColor(vg, c) check("nvgFillColor", vg, c) end
function nvgFillPaint(vg, p) check("nvgFillPaint", vg, p) end
function nvgTranslate(vg, x, y) check("nvgTranslate", vg, x, y) end
function nvgScale(vg, x, y) check("nvgScale", vg, x, y) end
function nvgFontFace(vg, f) check("nvgFontFace", vg, f) end
function nvgFontSize(vg, s) check("nvgFontSize", vg, s) end
function nvgTextAlign(vg, a) check("nvgTextAlign", vg, a) end
function nvgText(vg, x, y, s) check("nvgText", vg, x, y, s) end
function nvgGlobalCompositeOperation(vg, op) check("nvgGlobalCompositeOperation", vg, op) end
NVG_ALIGN_LEFT, NVG_ALIGN_CENTER, NVG_ALIGN_RIGHT, NVG_ALIGN_TOP = 1, 2, 4, 8
NVG_LIGHTER, NVG_SOURCE_OVER = 6, 0

-- ---------------- 引擎全局桩 ----------------
graphics = { windowTitle = "", GetWidth = function() return 1080 end, GetHeight = function() return 2340 end }
cache = { GetResourceFileName = function(_, p) return p end }
local subscribed = {}
function SubscribeToEvent(ev, fn) subscribed[ev] = fn end

-- ---------------- UI 库桩 ----------------
local Widget = {}
Widget.__index = Widget
function Widget:Extend(name)
    local cls = setmetatable({}, { __index = self, __call = function(c, props)
        local o = setmetatable({}, { __index = c })
        o:Init(props)
        return o
    end })
    cls.__name = name
    return cls
end
function Widget:Init(props)
    self.props = props or {}
    self.children = self.props.children or {}
end
function Widget:GetAbsoluteLayout() return self._layout or { x = 0, y = 0, w = 100, h = 40 } end
setmetatable(Widget, { __call = function(c, props) local o = setmetatable({}, { __index = c }); o:Init(props); return o end })

local UI = { Widget = Widget, Theme = { FontFace = function(f) return f end } }
local function Container(props) local o = setmetatable({}, { __index = Widget }); o:Init(props); return o end
UI.Panel, UI.SafeAreaView = Container, Container
UI.Init = function(cfg) assert(type(cfg.scale) == "function" and cfg.scale() >= 1, "scale 必须是整数倍函数") end
local root
UI.SetRoot = function(r) root = r end
UI.Shutdown = function() end
package.preload["urhox-libs/UI"] = function() return UI end

-- ---------------- 运行 ----------------
require("main")
Start()
assert(root, "没有调用 UI.SetRoot")

-- 给控件树分配一个假布局（360x780 美术像素屏），按 props 的数值尺寸
local widgets = {}
local function walk(w, x, y)
    local p = w.props or {}
    local lw = type(p.width) == "number" and p.width or 360
    local lh = type(p.height) == "number" and p.height or 780
    w._layout = { x = x, y = y, w = lw, h = lh }
    widgets[#widgets + 1] = w
    for _, c in ipairs(w.children or {}) do walk(c, x + 4, y + 4) end
end
walk(root, 0, 0)

local vg = {}
local function renderAll(tag)
    local n0 = calls
    for _, w in ipairs(widgets) do
        if w.Render and w.Render ~= Widget.Render then w:Render(vg) end
    end
    print(string.format("[%s] 绘制调用 %d 次", tag, calls - n0))
end

local function step(seconds)
    local ev = { TimeStep = { GetFloat = function() return 1 / 60 end } }
    local fn = subscribed["Update"]
    if type(fn) == "string" then fn = _G[fn] end
    for _ = 1, math.floor(seconds * 60) do fn("Update", ev) end
end

local D = require("wangba/DemoState")
local scene
for _, w in ipairs(widgets) do if w.Tick then scene = w end end
assert(scene, "找不到 SceneView")

-- 1) 待机态
renderAll("待机")

-- 2) 激活态：跑 30 秒，点所有气泡、点所有按钮
step(30)
renderAll("运行30秒")
local tapped = 0
for _, b in ipairs(scene.bubbles) do
    if b.alive then
        local s = require("wangba/ArtManifest").seats[b.seat]
        local cash0 = D.state.cash
        scene:HandleTap(scene.ox + s.x, scene.oy + s.y - 18)
        tapped = tapped + 1
        if b.kind == 1 then assert(D.state.cash > cash0, "点金币气泡没加钱") end
    end
end
for _, w in ipairs(widgets) do
    if w.props and w.props.onClick and w ~= scene then
        if w.props.onPointerDown then w.props.onPointerDown({}, w) end
        renderAll("按下") -- 按下态
        w.props.onClick(w, { x = 0, y = 0 })
        if w.props.onPointerUp then w.props.onPointerUp({}, w) end
    end
end
step(0.5)
renderAll("交互后（提示条 + 飘字）")
print("点中气泡 " .. tapped .. " 个，现金 " .. D.state.cash)

-- 3) 极值态
D.state.cash = 999999999
D.state.revenue = 99999999
D.state.minute = 23 * 60 + 59
D.state.day = 9999
for _, t in ipairs(D.state.tasks) do t.cur = t.max end
D.Bump()
step(2)
scene.camY = 99999
renderAll("极值 + 拖到底")
scene.camY = -99999
renderAll("拖到顶")

local nImg = 0
for _ in pairs(loadedPaths) do nImg = nImg + 1 end
print(string.format("通过：共 %d 次 nvg 调用，加载贴图 %d 张，错误 %d", calls, nImg, errors))
