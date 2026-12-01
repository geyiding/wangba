-- ============================================================================
-- Hud：主界面 UI（像素风）
--   布局：SafeAreaView 内四行 —— 顶栏 / 中间（左侧任务+按钮、右侧功能按钮）/ 信息行 / 底部导航
--   规则：控件树在 Build 里一次性创建；绘制用 PixBox（叶子控件 + draw 函数），
--         显示用的字符串按 DemoState.version 缓存，数据不变就不重算
--   顶部右侧留空，避让小游戏平台的胶囊按钮
-- ============================================================================

local UI = require("urhox-libs/UI")
local Pix = require("wangba/PixelKit")
local D = require("wangba/DemoState")

local Hud = {}
local C = Pix.C
local floor = math.floor

-- ---------------------------------------------------------------------------
-- PixBox：叶子控件，Render 调用 props.draw(self, nvg, layout)；可点击的自动带按下态
-- ---------------------------------------------------------------------------
local PixBox = UI.Widget:Extend("PixBox")

function PixBox:Init(props)
    props = props or {}
    if props.onClick then
        props.onPointerDown = function(event, widget) widget.pressed = true end
        props.onPointerUp = function(event, widget) widget.pressed = false end
        props.onPointerLeave = function(event, widget) widget.pressed = false end
    end
    UI.Widget.Init(self, props)
    self.pressed = false
end

function PixBox:Render(nvg)
    local draw = self.props.draw
    if draw then draw(self, nvg, self:GetAbsoluteLayout()) end
end

Hud.PixBox = PixBox

local function NotYet()
    D.Toast("Demo 暂未开放")
end

-- ---------------------------------------------------------------------------
-- 显示缓存（按 version 刷新）
-- ---------------------------------------------------------------------------
local view = { ver = -1 }

local function RefreshView()
    local s = D.state
    if view.ver == s.version then return view end
    view.ver = s.version
    view.cash = Pix.Thousands(s.cash)
    view.star = string.format("%.1f", s.star)
    view.lv = "Lv." .. s.level
    view.day = "第" .. s.day .. "天"
    view.time = string.format("%02d:%02d", s.minute // 60, s.minute % 60)
    view.revenue = "¥" .. Pix.Thousands(s.revenue)
    view.trend = "+" .. s.revenueTrend .. "%"
    view.seats = s.seatsUsed .. "/" .. s.seatsTotal
    view.tasks = view.tasks or {}
    for i, t in ipairs(s.tasks) do
        view.tasks[i] = view.tasks[i] or {}
        view.tasks[i].text = t.text
        view.tasks[i].count = t.cur .. "/" .. t.max
        view.tasks[i].done = t.cur >= t.max
    end
    return view
end

-- ---------------------------------------------------------------------------
-- 各块绘制
-- ---------------------------------------------------------------------------
local function DrawAvatar(w, nvg, l)
    local v = RefreshView()
    Pix.Panel(nvg, l.x, l.y, l.w, l.h, { accent = C.neon })
    Pix.Rect(nvg, l.x + 4, l.y + 4, 32, 32, C.ink)
    Pix.Rect(nvg, l.x + 5, l.y + 5, 30, 30, C.night3)
    Pix.Icon(nvg, "face", l.x + 4, l.y + 4, 2)
    Pix.Text(nvg, l.x + 40, l.y + 4, D.state.name, 12, C.text)
    Pix.Text(nvg, l.x + 40, l.y + 20, v.lv, 12, C.amber)
    Pix.SegBar(nvg, l.x + 68, l.y + 24, l.w - 72, 6, D.state.exp, C.cyan)
end

local function DrawPill(icon, key, col, plus)
    return function(w, nvg, l)
        local v = RefreshView()
        Pix.Panel(nvg, l.x, l.y, l.w, l.h, { fill = C.night0, alpha = 230 })
        Pix.Icon(nvg, icon, l.x + 2, l.y + 2, 1)
        Pix.Text(nvg, l.x + 20, l.y + 3, v[key], 12, col)
        if plus then
            local bx, by = l.x + l.w - 17, l.y + 1
            local dy = Pix.Button(nvg, bx, by, 16, l.h - 2, "primary", w.pressed)
            Pix.Rect(nvg, bx + 5, by + 7 + dy, 7, 2, C.white)
            Pix.Rect(nvg, bx + 7, by + 5 + dy, 2, 6, C.white)
        end
    end
end

local function DrawTasks(w, nvg, l)
    local v = RefreshView()
    Pix.Panel(nvg, l.x, l.y, l.w, l.h)
    Pix.Text(nvg, l.x + 6, l.y + 4, "今日任务", 12, C.amber)
    Pix.Text(nvg, l.x + l.w - 6, l.y + 4, ">", 12, C.dim, "right")
    for i, t in ipairs(v.tasks) do
        local y = l.y + 20 + (i - 1) * 16
        Pix.Rect(nvg, l.x + 6, y + 5, 2, 2, t.done and C.green or C.cyan)
        Pix.Text(nvg, l.x + 11, y, t.text, 12, t.done and C.dim or C.text)
        Pix.Text(nvg, l.x + l.w - 6, y, t.count, 12, t.done and C.green or C.dim, "right")
    end
end

local function DrawIconButton(icon, label, red)
    return function(w, nvg, l)
        local bs = l.w
        local dy = w.pressed and 1 or 0
        Pix.Panel(nvg, l.x, l.y + dy, bs, bs, { fill = w.pressed and C.night2 or C.night1, alpha = 238, hi = C.plumHi })
        Pix.Icon(nvg, icon, l.x + (bs - 16) // 2, l.y + (bs - 16) // 2 + dy, 1)
        Pix.Text(nvg, l.x + bs // 2, l.y + bs + 1, label, 12, C.text, "center")
        if red then Pix.Dot(nvg, l.x + bs - 3, l.y + 3) end
    end
end

local function DrawTime(w, nvg, l)
    local v = RefreshView()
    Pix.Panel(nvg, l.x, l.y, l.w, l.h, { fill = C.night0, alpha = 230 })
    Pix.Text(nvg, l.x + 6, l.y + 5, v.day, 12, C.cyan)
    Pix.Text(nvg, l.x + l.w - 6, l.y + 5, v.time, 12, C.text, "right")
end

local BARS = { 4, 6, 5, 8, 7, 10 }
local function DrawRevenue(w, nvg, l)
    local v = RefreshView()
    Pix.Panel(nvg, l.x, l.y, l.w, l.h, { accent = C.green })
    Pix.Text(nvg, l.x + 6, l.y + 4, "今日营业额", 12, C.dim)
    Pix.Icon(nvg, "seat", l.x + l.w - 52, l.y + 3, 1)
    Pix.Text(nvg, l.x + l.w - 6, l.y + 4, v.seats, 12, C.dim, "right")
    Pix.Text(nvg, l.x + 6, l.y + 22, v.revenue, 12, C.amber)
    for i, h in ipairs(BARS) do
        Pix.Rect(nvg, l.x + l.w - 70 + (i - 1) * 4, l.y + l.h - 6 - h, 3, h, (i == #BARS) and C.green or C.cyanDk)
    end
    Pix.Text(nvg, l.x + l.w - 6, l.y + 22, v.trend, 12, C.green, "right")
end

local function DrawNavBg(w, nvg, l)
    Pix.Panel(nvg, l.x, l.y, l.w, l.h + 4, { fill = C.night1, alpha = 245, accent = C.neon })
end

local function DrawNavButton(icon, label, active, red)
    return function(w, nvg, l)
        local dy = Pix.Button(nvg, l.x, l.y, l.w, l.h, active and "active" or "normal", w.pressed)
        Pix.Icon(nvg, icon, l.x + (l.w - 32) // 2, l.y + 5 + dy, 2)
        Pix.Text(nvg, l.x + l.w // 2, l.y + 39 + dy, label, 12, active and C.amber or C.text, "center")
        if red then Pix.Dot(nvg, l.x + l.w - 6, l.y + 5 + dy) end
    end
end

local function DrawToast(w, nvg, l)
    local t = D.toast
    if t.t <= 0 then return end
    local a = (t.t > 0.3) and 255 or floor(255 * t.t / 0.3)
    local tw = Pix.TextWidth(t.text, 12) + 20
    local x = l.x + (l.w - tw) // 2
    Pix.Panel(nvg, x, l.y, tw, 22, { fill = C.night0, alpha = floor(235 * a / 255), accent = C.amber })
    Pix.Text(nvg, x + tw // 2, l.y + 5, t.text, 12, C.text, "center", a)
end

-- ---------------------------------------------------------------------------
-- 构建（只调用一次）
-- ---------------------------------------------------------------------------
local function Box(props)
    props.pointerEvents = props.pointerEvents or (props.onClick and "auto" or "none")
    return PixBox(props)
end

local function Layout(props)
    props.pointerEvents = props.pointerEvents or "box-none"
    return UI.Panel(props)
end

function Hud.Build(scene)
    local right = {
        { "gift", "签到", true }, { "trophy", "成就", false }, { "wheel", "活动", true }, { "gear", "设置", false },
    }
    local rightCol = {}
    for i, r in ipairs(right) do
        rightCol[i] = Box { width = 32, height = 46, onClick = NotYet, draw = DrawIconButton(r[1], r[2], r[3]) }
    end

    local nav = {
        { "monitor", "经营", true, false }, { "wrench", "升级", false, true }, { "staff", "员工", false, false },
        { "horn", "营销", false, false }, { "shop", "商店", false, false },
    }
    local navChildren = { Box { position = "absolute", left = 0, top = 0, right = 0, bottom = 0, draw = DrawNavBg } }
    for _, n in ipairs(nav) do
        navChildren[#navChildren + 1] = Box {
            flexGrow = 1, flexBasis = 0, height = 58,
            onClick = n[3] and function() D.Toast("经营中") end or NotYet,
            draw = DrawNavButton(n[1], n[2], n[3], n[4]),
        }
    end

    local root = UI.Panel {
        id = "root", width = "100%", height = "100%", backgroundColor = { 12, 10, 23, 255 },
        children = {
            scene,
            UI.SafeAreaView {
                position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
                pointerEvents = "box-none", flexDirection = "column",
                children = {
                    -- 顶栏：头像 + 资源（右侧留给平台胶囊）
                    Layout {
                        flexDirection = "row", width = "100%", height = 46, paddingLeft = 4, paddingTop = 4, gap = 4,
                        alignItems = "flex-start",
                        children = {
                            Box { width = 112, height = 40, onClick = NotYet, draw = DrawAvatar },
                            Layout {
                                flexDirection = "row", gap = 4, paddingTop = 6,
                                children = {
                                    Box { width = 82, height = 20, onClick = function() D.Toast("充值 Demo 暂未开放") end,
                                        draw = DrawPill("cash", "cash", C.amber, true) },
                                    Box { width = 46, height = 20, draw = DrawPill("star", "star", C.amber, false) },
                                },
                            },
                        },
                    },
                    -- 中间：左侧任务 + 公告/投诉，右侧功能按钮
                    Layout {
                        flexDirection = "row", width = "100%", flexGrow = 1, paddingLeft = 4, paddingRight = 4, paddingTop = 4,
                        children = {
                            Layout {
                                flexDirection = "column", width = 128, gap = 6,
                                children = {
                                    Box { width = 128, height = 70, onClick = NotYet, draw = DrawTasks },
                                    Box { width = 34, height = 48, onClick = NotYet, draw = DrawIconButton("horn", "公告", true) },
                                    Box { width = 34, height = 48, onClick = NotYet, draw = DrawIconButton("chat", "投诉", true) },
                                },
                            },
                            Layout { flexGrow = 1 },
                            Layout { flexDirection = "column", width = 32, gap = 6, children = rightCol },
                        },
                    },
                    -- 信息行：时间 + 营业额
                    Layout {
                        flexDirection = "row", width = "100%", height = 50, paddingLeft = 4, paddingRight = 4, paddingBottom = 4,
                        alignItems = "flex-end",
                        children = {
                            Box { width = 96, height = 22, draw = DrawTime },
                            Layout { flexGrow = 1 },
                            Box { width = 128, height = 44, draw = DrawRevenue },
                        },
                    },
                    -- 底部导航
                    Layout {
                        flexDirection = "row", width = "100%", height = 70, paddingLeft = 4, paddingRight = 4, paddingTop = 6,
                        gap = 4, pointerEvents = "auto",
                        children = navChildren,
                    },
                },
            },
            -- 提示条（不拦截点击）
            Box { position = "absolute", left = 0, right = 0, top = 128, height = 24, draw = DrawToast },
        },
    }
    return root
end

return Hud
