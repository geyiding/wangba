-- ============================================================================
-- Hud：第一阶段主界面 UI（像素风）
--   布局：SafeAreaView 内四行 —— 顶栏（头像/现金/金币）/ 中间（左：状态+盘店进度，右：出门/手机/行情/设置）
--         / 信息行（时间、当前座位与在干什么）/ 底部操作（开工 吧台 出金 座位 过夜）
--   弹窗：一个 Modal 控件复用所有面板（网格大图标 + 固定高度详情区 + 底部按钮），只在打开时换数据
--   规则：控件树只建一次；字符串按 DemoState.version 缓存；顶部右侧留空避让平台胶囊
-- ============================================================================

local UI = require("urhox-libs/UI")
local Art = require("wangba/ArtManifest")
local Pix = require("wangba/PixelKit")
local D = require("wangba/DemoState")

local Hud = {}
local C = Pix.C
local floor, max, min = math.floor, math.max, math.min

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

-- ---------------------------------------------------------------------------
-- 显示缓存（按 version 刷新）
-- ---------------------------------------------------------------------------
local view = { ver = -1, st = {} }

local function RefreshView()
    local s = D.state
    if view.ver == s.version then return view end
    view.ver = s.version
    local seat = D.SEATS[s.seat]
    view.cash = "¥" .. Pix.Thousands(s.cash)
    view.gold = string.format("%.1f万", s.gold)
    view.day = "第" .. s.day .. "天"
    view.time = string.format("%02d:%02d", s.minute // 60, s.minute % 60)
    view.seat = seat.name .. " ¥" .. seat.price .. "/h"
    view.pass = s.nightPass and "包夜中" or nil
    local eff = floor(D.Efficiency() * 100 + 0.5)
    view.eff = "效率" .. eff .. "%"
    if s.sleeping then
        view.act, view.actCol = (s.sleepKind == "bath") and "在洗浴中心睡觉" or "趴在桌上睡觉", C.dim
    elseif s.activity == "gold" then
        view.act, view.actCol = string.format("打金中 约¥%.1f/h", D.GoldPerHour()), C.amber
    elseif s.activity == "raid" then
        view.act, view.actCol = "跑刀中 看运气", C.amber
    elseif s.activity == "boost" then
        view.act, view.actCol = "代练中 剩" .. (s.boostLeft * 30) .. "分钟", C.amber
    else
        view.act, view.actCol = "空闲 点开工赚钱", C.cyan
    end
    for _, k in ipairs(D.STAT_KEYS) do
        view.st[k] = view.st[k] or {}
        local v = floor(s.st[k] + 0.5)
        view.st[k].num = tostring(v)
        view.st[k].v = v / 100
    end
    local a = D.Assets()
    view.goalV = min(1, a / D.GOAL)
    view.goal = "¥" .. Pix.Thousands(a) .. "/8万"
    view.price = string.format("金价 ¥%.2f/万", s.goldPrice)
    view.workLabel = s.activity and "收工" or "开工"
    return view
end

-- ---------------------------------------------------------------------------
-- 弹窗（单例，复用）
-- ---------------------------------------------------------------------------
local DrawModalFn          -- 前置声明（Modal:Render 里调用）
local Modal = UI.Widget:Extend("PixModal")

function Modal:Init(props)
    UI.Widget.Init(self, props)
    self.hits = {}           -- 命中区域对象池（复用，不在每帧新建）
    self.nHits = 0
end

function Modal:Render(nvg)
    DrawModalFn(self, nvg, self:GetAbsoluteLayout())
end

local function AddHit(w, kind, i, x, y, hw, hh)
    w.nHits = w.nHits + 1
    local h = w.hits[w.nHits]
    if not h then h = {}; w.hits[w.nHits] = h end
    h.kind, h.i, h.x, h.y, h.w, h.h = kind, i, x, y, hw, hh
end
local modal_ = nil
local cur = nil          -- { title, cells = { {icon, item, name, num, desc, fx, action, disabled} }, sel, onPick }

local function OpenModal(spec)
    cur = spec
    cur.sel = cur.sel or 1
    if modal_ then modal_:Show() end
end

local function CloseModal()
    cur = nil
    if modal_ then modal_:Hide() end
end

local function ModalClick(widget, event)
    if not cur then return end
    local x, y = event.x, event.y
    for k = 1, widget.nHits do
        local h = widget.hits[k]
        if x >= h.x and x <= h.x + h.w and y >= h.y and y <= h.y + h.h then
            if h.kind == "cell" then
                cur.sel = h.i
            elseif h.kind == "close" then
                CloseModal()
            elseif h.kind == "ok" then
                local c = cur.cells[cur.sel]
                if c and not c.disabled and cur.onPick then
                    local keep = cur.onPick(cur.sel, c)
                    if not keep then CloseModal() end
                end
            elseif h.kind == "panel" then
                -- 点在面板空白处：什么都不做（不冒泡关闭）
            end
            return
        end
    end
    if not cur.modal then CloseModal() end      -- 点遮罩关闭（询问类弹窗除外）
end

DrawModalFn = function(w, nvg, l)
    w.nHits = 0
    if not cur then return end
    Pix.Rect(nvg, l.x, l.y, l.w, l.h, C.ink, 120)

    local n = #cur.cells
    local cols = min(3, n)
    local pw = min(floor(l.w * 0.92), 340)
    local cellW = floor((pw - 16 - (cols - 1) * 6) / cols)
    local cellH = 92
    local rows = (n + cols - 1) // cols
    local ph = 34 + rows * (cellH + 6) + 58 + 52
    local px = l.x + floor((l.w - pw) / 2)
    local py = l.y + floor((l.h - ph) / 2)
    Pix.Panel(nvg, px, py, pw, ph, { accent = C.neon, alpha = 245 })
    Pix.Text(nvg, px + 8, py + 6, cur.title, 24, C.amber)
    if not cur.modal then
        local cx, cy = px + pw - 26, py + 6
        Pix.Button(nvg, cx, cy, 20, 22, "normal", false)
        Pix.Text(nvg, cx + 10, cy + 3, "X", 12, C.text, "center")
        AddHit(w, "close", 0, cx - 8, cy - 8, 36, 38)
    end

    -- 网格：大图标 + 短名 + 一个数字
    for i, c in ipairs(cur.cells) do
        local col, row = (i - 1) % cols, (i - 1) // cols
        local cx = px + 8 + col * (cellW + 6)
        local cy = py + 34 + row * (cellH + 6)
        local selected = (i == cur.sel)
        Pix.Panel(nvg, cx, cy, cellW, cellH, { fill = selected and C.night3 or C.night0, alpha = 255,
            hi = selected and C.amber or C.plum })
        if selected then
            Pix.Rect(nvg, cx, cy, cellW, 1, C.amber)
            Pix.Rect(nvg, cx, cy + cellH - 1, cellW, 1, C.amber)
            Pix.Rect(nvg, cx, cy, 1, cellH, C.amber)
            Pix.Rect(nvg, cx + cellW - 1, cy, 1, cellH, C.amber)
        end
        if c.item then
            local it = Art.items
            local img = Pix.Image(nvg, it.file, it.size * #it.names, it.size)
            local sc = (cellW >= 70) and 2 or 1
            Pix.Blit(nvg, img, (c.item - 1) * it.size, 0, it.size, it.size,
                cx + floor((cellW - it.size * sc) / 2), cy + 2, sc)
        else
            local sc = 3
            Pix.Icon(nvg, c.icon, cx + floor((cellW - 16 * sc) / 2), cy + 8, sc)
        end
        Pix.Text(nvg, cx + cellW // 2, cy + 64, c.name, 12, c.disabled and C.dim or C.text, "center")
        Pix.Text(nvg, cx + cellW // 2, cy + 77, c.num, 12, c.disabled and C.dim or C.amber, "center")
        AddHit(w, "cell", i, cx, cy, cellW, cellH)
    end

    -- 详情区（固定高度，切换选中项不跳动）
    local dy = py + 34 + rows * (cellH + 6)
    local sel = cur.cells[cur.sel]
    Pix.Rect(nvg, px + 8, dy, pw - 16, 52, C.ink, 200)
    if sel then
        Pix.Text(nvg, px + 14, dy + 5, sel.desc or "", 12, C.text)
        if sel.fx then Pix.Text(nvg, px + 14, dy + 22, sel.fx, 12, C.cyan) end
        if sel.note then Pix.Text(nvg, px + 14, dy + 36, sel.note, 12, C.dim) end
    end

    -- 底部：次要在左，主操作在右
    local by = dy + 58
    local bw1 = floor((pw - 16 - 6) / 3)
    local bw2 = pw - 16 - 6 - bw1
    local secLabel = cur.modal and (cur.noLabel or "算了") or "关闭"
    local d1 = Pix.Button(nvg, px + 8, by, bw1, 44, "normal", false)
    Pix.Text(nvg, px + 8 + bw1 // 2, by + 14 + d1, secLabel, 12, C.text, "center")
    if cur.modal then
        AddHit(w, "ok_no", 0, px + 8, by, bw1, 44)
    else
        AddHit(w, "close", 0, px + 8, by, bw1, 44)
    end
    local okLabel = sel and (sel.action or "确定") or "确定"
    local disabled = sel and sel.disabled
    local d2 = Pix.Button(nvg, px + 14 + bw1, by, bw2, 44, disabled and "normal" or "primary", false)
    Pix.Text(nvg, px + 14 + bw1 + bw2 // 2, by + 14 + d2, okLabel, 12, disabled and C.dim or C.amber, "center")
    AddHit(w, "ok", 0, px + 14 + bw1, by, bw2, 44)
    AddHit(w, "panel", 0, px, py, pw, ph)      -- 最后登记：面板空白处吞掉点击，不冒泡到遮罩
end

-- 询问类弹窗的"算了"
local baseModalClick = ModalClick
ModalClick = function(widget, event)
    if cur and cur.modal then
        for k = 1, widget.nHits do
            local h = widget.hits[k]
            if h.kind == "ok_no" and event.x >= h.x and event.x <= h.x + h.w and event.y >= h.y and event.y <= h.y + h.h then
                local onNo = cur.onNo
                CloseModal()
                if onNo then onNo() end
                return
            end
        end
    end
    baseModalClick(widget, event)
end

-- ---------------------------------------------------------------------------
-- 各面板内容（打开时生成，生成后不再拼字符串）
-- ---------------------------------------------------------------------------
local Panels = {}

function Panels.Work()
    local s = D.state
    if s.sleeping then D.Toast("睡着呢") return end
    local cells = {}
    for i, key in ipairs(D.GAME_ORDER) do
        local g = D.GAMES[key]
        local num = (key == "gold") and string.format("约¥%.1f/h", D.GoldPerHour())
            or (key == "raid" and "撤离率55%" or "到手¥58")
        cells[i] = { icon = g.icon, name = g.name, num = num, desc = g.desc, action = "开始" .. g.name, key = key,
            note = (key == "boost") and "押金 ¥20，中途停下押金没收" or nil }
    end
    OpenModal({ title = "开工", cells = cells, onPick = function(_, c) D.StartGame(c.key) end })
end

function Panels.Bar()
    local cells = {}
    for i, it in ipairs(D.ITEMS) do
        cells[i] = { item = it.icon, name = it.name, num = "¥" .. it.price, desc = it.desc, fx = D.FxText(it.fx),
            action = "购买 ¥" .. it.price, idx = i }
    end
    OpenModal({ title = "吧台", cells = cells, onPick = function(i) D.Buy(i) return true end })
end

function Panels.Sell()
    local s = D.state
    local v = s.gold * s.goldPrice
    local empty = s.gold < 0.5
    local cells = {
        { icon = "monitor", name = "平台", num = string.format("¥%.1f", v * 0.92), key = "plat",
            desc = "易金阁挂单，扣 8% 手续费", fx = "安全，6 小时后到账", action = "挂单", disabled = empty },
        { icon = "chat", name = "线下", num = string.format("¥%.1f", v * 1.08), key = "offline",
            desc = "找收金老哥当面交易，溢价 8%", fx = "马上拿现金，约 12% 被骗", action = "约他", disabled = empty },
    }
    local note = string.format("仓库 %.1f万金 · 金价 ¥%.2f/万", s.gold, s.goldPrice)
    cells[1].note, cells[2].note = note, note
    OpenModal({ title = "出金", cells = cells, onPick = function(_, c) D.Sell(c.key) end })
end

function Panels.Seat()
    local cells = {}
    local sel = 1
    for i, key in ipairs(D.SEAT_ORDER) do
        local seat = D.SEATS[key]
        local here = (D.state.seat == key)
        if here then sel = i end
        cells[i] = { icon = seat.icon, name = seat.name, num = "¥" .. seat.price .. "/h", key = key, desc = seat.desc,
            fx = "效率 ×" .. string.format("%.2f", seat.eff) .. "  包夜 ¥" .. seat.night,
            action = here and "正坐着" or ("换到" .. seat.name), disabled = here }
    end
    OpenModal({ title = "座位", cells = cells, sel = sel, onPick = function(_, c) D.SetSeat(c.key) end })
end

function Panels.Sleep()
    local s = D.state
    if s.sleeping then D.Toast("已经在睡了") return end
    local seat = D.SEATS[s.seat]
    local cells = {
        { icon = "btn_seat", name = "趴着睡", num = s.nightPass and "已包夜" or ("¥" .. seat.price .. "/h"), key = "seat",
            desc = seat.name .. "座位上趴一宿", fx = "精力恢复慢，可能被偷", action = "就这么睡" },
        { icon = "btn_sleep", name = "洗浴中心", num = "¥48", key = "bath",
            desc = "冲个热水澡，有水果自助", fx = "精力恢复快，卫生拉满", action = "去洗浴", disabled = s.cash < 48 },
    }
    OpenModal({ title = "过夜", cells = cells, onPick = function(_, c) D.Sleep(c.key) end })
end

function Panels.Night()
    local seat = D.SEATS[D.state.seat]
    local cells = {
        { icon = "staff", name = "包夜", num = "¥" .. seat.night, desc = "网管小刘：“十一点了，包夜不？”",
            fx = "到早上 8 点不再按小时扣费", action = "包夜 ¥" .. seat.night, disabled = D.state.cash < seat.night },
    }
    OpenModal({ title = "包夜", cells = cells, modal = true, noLabel = "按小时算",
        onPick = function() D.AnswerNight(true) end, onNo = function() D.AnswerNight(false) end })
end

Hud.Panels = Panels

local function NotYet() D.Toast("Demo 暂未开放") end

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
    Pix.Text(nvg, l.x + 40, l.y + 20, v.day, 12, C.cyan)
end

local function DrawPill(icon, key, col, plus, iconY)
    return function(w, nvg, l)
        local v = RefreshView()
        Pix.Panel(nvg, l.x, l.y, l.w, l.h, { fill = C.night0, alpha = 230 })
        Pix.Icon(nvg, icon, l.x + 4, l.y + (iconY or 5), 1)
        Pix.Text(nvg, l.x + 16, l.y + 3, v[key], 12, col)
    end
end

local STAT_COL = { en = C.amber, fu = { 242, 169, 74 }, mo = C.green, he = C.neon, hy = C.cyan }
local function DrawStatus(w, nvg, l)
    local v = RefreshView()
    Pix.Panel(nvg, l.x, l.y, l.w, l.h)
    for i, k in ipairs(D.STAT_KEYS) do
        local y = l.y + 5 + (i - 1) * 15
        local sv = v.st[k]
        Pix.Icon(nvg, D.STAT_ICON[k], l.x + 6, y + 2, 1)
        Pix.Text(nvg, l.x + 18, y, D.STAT_NAME[k], 12, C.dim)
        Pix.SegBar(nvg, l.x + 44, y + 3, l.w - 72, 7, sv.v, (sv.v < 0.25) and C.red or STAT_COL[k])
        Pix.Text(nvg, l.x + l.w - 5, y, sv.num, 12, (sv.v < 0.25) and C.red or C.text, "right")
    end
end

local function DrawGoal(w, nvg, l)
    local v = RefreshView()
    Pix.Panel(nvg, l.x, l.y, l.w, l.h, { accent = C.amber })
    Pix.Text(nvg, l.x + 6, l.y + 4, "盘店首付", 12, C.amber)
    Pix.Text(nvg, l.x + l.w - 5, l.y + 4, v.goal, 12, C.dim, "right")
    Pix.SegBar(nvg, l.x + 6, l.y + 21, l.w - 12, 7, max(0.02, v.goalV), C.neon)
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
    Pix.Icon(nvg, "clock", l.x + 5, l.y + 6, 1)
    Pix.Text(nvg, l.x + 18, l.y + 5, v.day, 12, C.cyan)
    Pix.Text(nvg, l.x + l.w - 6, l.y + 5, v.time, 12, C.text, "right")
end

local function DrawStatusCard(w, nvg, l)
    local v = RefreshView()
    Pix.Panel(nvg, l.x, l.y, l.w, l.h, { accent = v.actCol })
    Pix.Text(nvg, l.x + 6, l.y + 4, v.seat, 12, C.text)
    Pix.Text(nvg, l.x + l.w - 6, l.y + 4, v.pass or v.eff, 12, v.pass and C.green or C.dim, "right")
    Pix.Text(nvg, l.x + 6, l.y + 22, v.act, 12, v.actCol)
end

local function DrawNavBg(w, nvg, l)
    Pix.Panel(nvg, l.x, l.y, l.w, l.h + 4, { fill = C.night1, alpha = 245, accent = C.neon })
end

local function DrawNavButton(icon, label, primary)
    return function(w, nvg, l)
        local v = RefreshView()
        local text = primary and v.workLabel or label
        local kind = primary and "active" or "normal"
        local dy = Pix.Button(nvg, l.x, l.y, l.w, l.h, kind, w.pressed)
        Pix.Icon(nvg, icon, l.x + (l.w - 32) // 2, l.y + 5 + dy, 2)
        Pix.Text(nvg, l.x + l.w // 2, l.y + 39 + dy, text, 12, primary and C.amber or C.text, "center")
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
        { "btn_out", "出门", false, function() D.Toast("出门：便利店 / 闲鱼 / 日结，Demo 暂未开放") end },
        { "chat", "手机", true, function() D.Toast("妈：“在外面吃得好不？”") end },
        { "monitor", "行情", false, function() D.Toast(RefreshView().price) end },
        { "gear", "设置", false, NotYet },
    }
    local rightCol = {}
    for i, r in ipairs(right) do
        rightCol[i] = Box { width = 32, height = 46, onClick = r[4], draw = DrawIconButton(r[1], r[2], r[3]) }
    end

    local nav = {
        { "btn_work", "开工", true, function()
            if D.state.activity then D.StopGame(); D.Toast("收工") else Panels.Work() end
        end },
        { "btn_bar", "吧台", false, Panels.Bar },
        { "btn_cash", "出金", false, Panels.Sell },
        { "btn_seat", "座位", false, Panels.Seat },
        { "btn_sleep", "过夜", false, Panels.Sleep },
    }
    local navChildren = { Box { position = "absolute", left = 0, top = 0, right = 0, bottom = 0, draw = DrawNavBg } }
    for _, n in ipairs(nav) do
        navChildren[#navChildren + 1] = Box {
            flexGrow = 1, flexBasis = 0, height = 58, onClick = n[4], draw = DrawNavButton(n[1], n[2], n[3]),
        }
    end

    modal_ = Modal {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        onClick = function(widget, event) ModalClick(widget, event) end,
    }
    modal_:Hide()

    local root = UI.Panel {
        id = "root", width = "100%", height = "100%", backgroundColor = { 12, 10, 23, 255 },
        children = {
            scene,
            UI.SafeAreaView {
                position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
                pointerEvents = "box-none", flexDirection = "column",
                children = {
                    -- 顶栏：头像 + 现金 + 金币（右侧留给平台胶囊）
                    Layout {
                        flexDirection = "row", width = "100%", height = 46, paddingLeft = 4, paddingTop = 4, gap = 4,
                        alignItems = "flex-start",
                        children = {
                            Box { width = 104, height = 40, draw = DrawAvatar },
                            Layout {
                                flexDirection = "row", gap = 4, paddingTop = 6,
                                children = {
                                    Box { width = 68, height = 20, draw = DrawPill("coin", "cash", C.amber) },
                                    Box { width = 66, height = 20, onClick = Panels.Sell, draw = DrawPill("btn_work", "gold", C.text, false, 2) },
                                },
                            },
                        },
                    },
                    -- 中间：左侧状态 + 盘店进度；右侧功能按钮
                    Layout {
                        flexDirection = "row", width = "100%", flexGrow = 1, paddingLeft = 4, paddingRight = 4, paddingTop = 4,
                        children = {
                            Layout {
                                flexDirection = "column", width = 130, gap = 4,
                                children = {
                                    Box { width = 130, height = 82, draw = DrawStatus },
                                    Box { width = 130, height = 32, draw = DrawGoal },
                                },
                            },
                            Layout { flexGrow = 1 },
                            Layout { flexDirection = "column", width = 32, gap = 6, children = rightCol },
                        },
                    },
                    -- 信息行：时间 + 当前座位/在干什么
                    Layout {
                        flexDirection = "row", width = "100%", height = 50, paddingLeft = 4, paddingRight = 4, paddingBottom = 4,
                        alignItems = "flex-end",
                        children = {
                            Box { width = 92, height = 22, draw = DrawTime },
                            Layout { flexGrow = 1 },
                            Box { width = 158, height = 40, draw = DrawStatusCard },
                        },
                    },
                    -- 底部操作
                    Layout {
                        flexDirection = "row", width = "100%", height = 70, paddingLeft = 4, paddingRight = 4, paddingTop = 6,
                        gap = 4, pointerEvents = "auto",
                        children = navChildren,
                    },
                },
            },
            Box { position = "absolute", left = 0, right = 0, top = 168, height = 24, draw = DrawToast },
            modal_,
        },
    }
    return root
end

--- 每帧检查需要弹窗询问的事件（main.lua 调用）
function Hud.Tick()
    if D.ask == "night" and not cur then
        Panels.Night()
    end
end

Hud.IsModalOpen = function() return cur ~= nil end

return Hud
