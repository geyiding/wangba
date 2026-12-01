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
function nvgMoveTo(vg, x, y) check("nvgMoveTo", vg, x, y) end
function nvgLineTo(vg, x, y) check("nvgLineTo", vg, x, y) end
function nvgClosePath(vg) check("nvgClosePath", vg) end
function nvgStroke(vg) check("nvgStroke", vg) end
function nvgStrokeColor(vg, c) check("nvgStrokeColor", vg, c) end
function nvgStrokeWidth(vg, w) check("nvgStrokeWidth", vg, w) end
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
function Widget:Show() self.visible = true end
function Widget:Hide() self.visible = false end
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
local Hud = require("wangba/Hud")
local Art = require("wangba/ArtManifest")
local scene, modal
for _, w in ipairs(widgets) do
    if w.Tick then scene = w end
    if w.nHits ~= nil then modal = w end
end
assert(scene, "找不到 SceneView")
assert(modal, "找不到弹窗控件")

-- 在弹窗里点某一类命中区域（先渲染一次拿到命中框）
local function clickModal(kind, idx)
    modal:Render(vg)
    for k = 1, modal.nHits do
        local h = modal.hits[k]
        if h.kind == kind and (idx == nil or h.i == idx) then
            modal.props.onClick(modal, { x = h.x + h.w / 2, y = h.y + h.h / 2 })
            return true
        end
    end
    return false
end

-- 1) 待机态
renderAll("待机")

-- 2) 交互：每个座位、每种游戏、每个面板（从中午开始，避免中途弹出 23 点包夜询问）
D.state.minute = 12 * 60
D.Bump()
for _, seat in ipairs({ "esports", "booth", "hall" }) do
    Hud.Panels.Seat()
    local idx = ({ hall = 1, esports = 2, booth = 3 })[seat]
    assert(clickModal("cell", idx) and clickModal("ok"), "座位弹窗点不到")
    assert(D.state.seat == seat, "换座失败: " .. seat)
    renderAll("座位 " .. seat)
end
for gi, g in ipairs({ "gold", "raid", "boost" }) do
    Hud.Panels.Work()
    clickModal("cell", gi); clickModal("ok")
    assert(D.state.activity == g, "开工失败: " .. g)
    step(20)
    renderAll("开工 " .. g)
    if D.state.activity then D.StopGame() end
end
assert(D.state.gold > 0, "打金/跑刀没产出金币")
Hud.Panels.Bar()
for i = 1, 6 do clickModal("cell", i); clickModal("ok") end
renderAll("吧台（弹窗开着）")
clickModal("close")
assert(not Hud.IsModalOpen(), "关闭按钮无效")
Hud.Panels.Bar(); modal.props.onClick(modal, { x = 1, y = 1 })
assert(not Hud.IsModalOpen(), "点遮罩没关闭")
local cash0 = D.state.cash
Hud.Panels.Sell(); clickModal("cell", 1); clickModal("ok")
assert(D.state.pending > 0, "平台出金没进待到账")
D.state.gold = 30
Hud.Panels.Sell(); clickModal("cell", 2); clickModal("ok")
step(5)
renderAll("出金后")
-- 包夜询问
D.state.cash = 500
D.state.minute = 22 * 60 + 58
D.state.askedNight = false
step(3)
Hud.Tick()
assert(Hud.IsModalOpen(), "23 点没弹包夜")
renderAll("包夜询问")
clickModal("ok")
assert(D.state.nightPass, "包夜失败")
-- 过夜：趴睡 + 洗浴
Hud.Panels.Sleep(); clickModal("cell", 1); clickModal("ok")
assert(D.state.sleeping, "没睡着")
renderAll("趴睡")
step(30)
renderAll("睡醒后")
Hud.Panels.Sleep(); clickModal("cell", 2); clickModal("ok")
renderAll("洗浴中心")
step(30)
-- 精力耗尽强制睡
D.state.st.en = 1; D.state.sleeping = false
Hud.Panels.Work(); clickModal("cell", 1); clickModal("ok")
step(60)
renderAll("精力耗尽")
-- 点玩家
local sl = Art.slots[D.state.seat]
scene:HandleTap(scene.ox + sl.char.x, scene.oy + sl.char.y)
for _, w in ipairs(widgets) do
    if w.props and w.props.onClick and w ~= scene and w ~= modal then
        if w.props.onPointerDown then w.props.onPointerDown({}, w) end
        w.props.onClick(w, { x = 0, y = 0 })
        renderAll("按钮")
        if Hud.IsModalOpen() then clickModal("close") end
    end
end
print("现金 " .. D.state.cash .. "，金币 " .. string.format("%.1f", D.state.gold) .. "万")

-- 3) 极值态
D.state.cash = 999999999
D.state.gold = 99999
for _, k in ipairs(D.STAT_KEYS) do D.state.st[k] = 0 end
D.state.day = 9999
D.Bump()
renderAll("极值（状态全 0）")
for _, k in ipairs(D.STAT_KEYS) do D.state.st[k] = 100 end
D.Bump()
scene.camY = 99999
renderAll("极值 + 拖到底")
scene.camY = -99999
renderAll("拖到顶")

local nImg = 0
for _ in pairs(loadedPaths) do nImg = nImg + 1 end
print(string.format("通过：共 %d 次 nvg 调用，加载贴图 %d 张，错误 %d", calls, nImg, errors))
