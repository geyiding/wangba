-- ============================================================================
-- SceneView：第一阶段主场景（等距网吧，玩家是坐在机位上的精神小伙）
--   绘制顺序：背景（地面/墙，烘焙光照） → 精灵实例（清单里已按等距深度排好序）
--             → 包厢门牌 → 辉光（叠加）→ 粒子（烟/雨/水花/热气）→ 玩家头顶（箭头/状态气泡/飘字）
--   玩家：清单里有三个"玩家座位"实例（大厅/电竞区/包厢），只画当前座位；屏幕画面跟着在玩的游戏变
--   交互：点玩家看效率；屏幕比设计稿矮时可上下拖动
--   约定：只在 Init 里分配对象；粒子、气泡都用固定大小的对象池，每帧不建表、不拼字符串
-- ============================================================================

local UI = require("urhox-libs/UI")
local Art = require("wangba/ArtManifest")
local Pix = require("wangba/PixelKit")
local D = require("wangba/DemoState")

local floor, sin, random = math.floor, math.sin, math.random

local MAX_PARTS = 220
local ZONE = { hall = "normal", esports = "esports", booth = "booth" }
local KINDS = { "dungeon", "fps", "moba", "login" }

local SceneView = UI.Widget:Extend("SceneView")

function SceneView:Init(props)
    props = props or {}
    props.onClick = function(widget, event) widget:HandleTap(event.x, event.y) end
    props.onPanMove = function(event, widget) widget:Pan(event.deltaY or 0) end
    UI.Widget.Init(self, props)

    self.t = 0
    self.camY = 0
    self.ox, self.oy = 0, 0
    self.viewW, self.viewH = Art.bg.viewW, Art.bg.viewH

    -- 精灵帧率：屏幕 5 帧/秒，人物打字 3 帧/秒
    self.fps = {}
    for name, _ in pairs(Art.sprites) do
        self.fps[name] = (name:sub(1, 4) == "scr_") and 5 or 3
    end

    -- 粒子池
    self.parts = {}
    for i = 1, MAX_PARTS do
        self.parts[i] = { alive = false, x = 0, y = 0, vx = 0, vy = 0, life = 0, max = 1, kind = 0 }
    end
    self.partCursor = 1
    self.smokeT = 0
    self.rainT = 0

    -- 玩家座位上的屏幕精灵名（预先拼好，渲染时不拼字符串）
    self.scrName = {}
    for slot, zone in pairs(ZONE) do
        self.scrName[slot] = {}
        for _, k in ipairs(KINDS) do self.scrName[slot][k] = "scr_" .. zone .. "_" .. k end
    end
    self.steamT = 0
    print("[SceneView] 精灵实例 " .. #Art.inst .. " 个")
end

-- ---------------------------------------------------------------------------
-- 粒子
-- ---------------------------------------------------------------------------
local K_SMOKE, K_RAIN, K_SPLASH, K_SPARK = 1, 2, 3, 4

function SceneView:Emit(kind, x, y, vx, vy, life)
    local p = self.parts[self.partCursor]
    self.partCursor = self.partCursor % MAX_PARTS + 1
    p.alive, p.kind, p.x, p.y, p.vx, p.vy, p.life, p.max = true, kind, x, y, vx, vy, life, life
end

--- 背景图坐标是否落在门外街道上（地面平面近似）
local function IsStreet(bx, by)
    local st = Art.street
    local u = bx - st.ox            -- x - y
    local v = 2 * (by - st.oy)      -- x + y
    local x, y = (u + v) * 0.5, (v - u) * 0.5
    return x > st.L or y > st.L
end

function SceneView:HandleTap(x, y)
    local slot = Art.slots[D.state.seat]
    if not slot then return end
    local px, py = self.ox + slot.char.x, self.oy + slot.char.y
    if math.abs(x - px) < 24 and y > py - 30 and y < py + 30 then
        D.Toast(string.format("精神小伙 · 效率 %d%%", floor(D.Efficiency() * 100 + 0.5)))
    end
end

function SceneView:Pan(dy)
    self.camY = self.camY - dy
end

-- ---------------------------------------------------------------------------
-- 更新（main.lua 每帧调用，dt 已钳制）
-- ---------------------------------------------------------------------------
function SceneView:Tick(dt)
    self.t = self.t + dt

    -- 泡面热气（吃完 1 小时内）
    local st = D.state
    self.steamT = self.steamT - dt
    if self.steamT <= 0 then
        self.steamT = 0.3
        local slot = Art.slots[st.seat]
        local now = st.day * 1440 + st.minute
        if slot and now - st.ateAt < 60 and not (st.sleeping and st.sleepKind == "bath") then
            self:Emit(K_SMOKE, slot.desk.x + random(-1, 1), slot.desk.y - 6, (random() - 0.5) * 3, -9, 1.2)
        end
    end

    -- 烟
    self.smokeT = self.smokeT - dt
    if self.smokeT <= 0 then
        self.smokeT = 0.35
        for _, e in ipairs(Art.smoke) do
            self:Emit(K_SMOKE, e.x + random(-1, 1), e.y, (random() - 0.5) * 6, -7 - random() * 3, 2.4)
        end
    end

    -- 雨：只落在门外街道（在当前可见范围里随机撒点）
    self.rainT = self.rainT - dt
    while self.rainT <= 0 do
        self.rainT = self.rainT + 0.005
        local bx = random(0, Art.bg.w - 1)
        local by = random(floor(-self.oy), floor(-self.oy + self.viewH))
        if IsStreet(bx, by) then
            self:Emit(K_RAIN, bx, by - 8, -12, 150, 0.08)
        end
    end

    for i = 1, MAX_PARTS do
        local p = self.parts[i]
        if p.alive then
            p.life = p.life - dt
            if p.life <= 0 then
                p.alive = false
                if p.kind == K_RAIN then
                    self:Emit(K_SPLASH, p.x, p.y, 0, 0, 0.12)
                end
            else
                p.x = p.x + p.vx * dt
                p.y = p.y + p.vy * dt
                if p.kind == K_SMOKE then
                    p.vx = p.vx + sin(self.t * 2 + i) * 4 * dt
                elseif p.kind == K_SPARK then
                    p.vy = p.vy + 120 * dt
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- 绘制
-- ---------------------------------------------------------------------------
function SceneView:Render(nvg)
    local l = self:GetAbsoluteLayout()
    local bg = Art.bg
    self.viewW, self.viewH = l.w, l.h
    local maxCam = math.max(0, bg.h - bg.viewY - l.h)
    if self.camY < 0 then self.camY = 0 elseif self.camY > maxCam then self.camY = maxCam end
    local ox = floor(l.x + l.w * 0.5 - (bg.viewX + bg.viewW * 0.5))
    local oy = floor(l.y - bg.viewY - self.camY)
    self.ox, self.oy = ox, oy

    local C = Pix.C
    Pix.Rect(nvg, l.x, l.y, l.w, l.h, C.night0)
    Pix.Blit(nvg, Pix.Image(nvg, bg.file, bg.w, bg.h), 0, 0, bg.w, bg.h, ox, oy, 1)

    -- 玩家座位地面框（先画，桌椅会盖住框的内侧）
    local t = self.t
    self:DrawSeatMark(nvg, ox, oy, t)

    -- 精灵实例
    local st = D.state
    local away = st.sleeping and st.sleepKind == "bath"
    local playing = st.activity and D.GAMES[st.activity].screen or "login"
    for _, e in ipairs(Art.inst) do
        local name = e.t
        if e.slot then
            local here = (e.slot == st.seat) and not away
            if name == "char_player" then
                name = here and (st.sleeping and "char_player_sleep" or "char_player") or nil
            else
                name = self.scrName[e.slot][(here and not st.sleeping) and playing or "login"]
            end
        end
        if name then self:DrawInst(nvg, e, name, ox, oy, t) end
    end

    -- 辉光（叠加混合；绑定不支持时退化为半透明）
    local gimg = Pix.Image(nvg, Art.glow.file, bg.w, bg.h)
    local pulse = 0.85 + 0.15 * sin(t * 1.7)
    if Pix.BeginAdditive(nvg) then
        Pix.Blit(nvg, gimg, 0, 0, bg.w, bg.h, ox, oy, 1, pulse)
        Pix.EndAdditive(nvg)
    else
        Pix.Blit(nvg, gimg, 0, 0, bg.w, bg.h, ox, oy, 1, 0.45 * pulse)
    end

    -- 粒子
    for i = 1, MAX_PARTS do
        local p = self.parts[i]
        if p.alive then
            local a = p.life / p.max
            local px, py = ox + p.x, oy + p.y
            if p.kind == K_SMOKE then
                local sz = (a < 0.5) and 2 or 1
                Pix.Rect(nvg, px, py, sz, sz, C.smoke, floor(120 * a))
            elseif p.kind == K_RAIN then
                Pix.Rect(nvg, px, py, 1, 3, C.rain, 110)
            elseif p.kind == K_SPLASH then
                Pix.Rect(nvg, px - 1, py + 2, 3, 1, C.rain, floor(150 * a))
            else
                Pix.Rect(nvg, px, py, 1, 1, C.amber, floor(255 * a))
            end
        end
    end

    self:DrawPlayerOverlay(nvg, ox, oy, t)
end

function SceneView:DrawInst(nvg, e, name, ox, oy, t)
    local C = Pix.C
    local s = Art.sprites[name]
    if not s then return end
    local img = Pix.Image(nvg, s.file, s.w * s.frames, s.h)
    local f = 0
    if s.frames > 1 then
        f = floor(t * self.fps[name] + (e.ph or 0)) % s.frames
    end
    local x = e.flip and (e.x - (s.w - s.ax)) or (e.x - s.ax)
    Pix.Blit(nvg, img, f * s.w, 0, s.w, s.h, ox + x, oy + e.y - s.ay, 1, 1, e.flip)
    if e.lbl then
        Pix.Text(nvg, ox + e.lx + (e.flip and -3 or 3), oy + e.ly - 9, e.lbl, 12, e.lon and C.amber or C.dim, "center")
    end
end

--- 玩家座位地面的等距框，呼吸闪烁
function SceneView:DrawSeatMark(nvg, ox, oy, t)
    local st = D.state
    local slot = Art.slots[st.seat]
    if not slot or (st.sleeping and st.sleepKind == "bath") then return end
    local a = floor(150 + 90 * sin(t * 4))
    local f = slot.foot
    if nvgMoveTo and nvgLineTo and nvgStroke and nvgStrokeColor and nvgStrokeWidth then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, ox + f[1].x + 0.5, oy + f[1].y + 0.5)
        for i = 2, 4 do nvgLineTo(nvg, ox + f[i].x + 0.5, oy + f[i].y + 0.5) end
        nvgClosePath(nvg)
        nvgStrokeColor(nvg, Pix.rgba(Pix.C.amber, a))
        nvgStrokeWidth(nvg, 1)
        nvgStroke(nvg)
    else
        for i = 1, 4 do
            local p = f[i]
            Pix.Rect(nvg, ox + p.x - 1, oy + p.y - 1, 3, 3, Pix.C.amber, a)
        end
    end
end

--- 玩家头顶：箭头、状态气泡、Zzz、飘字
function SceneView:DrawPlayerOverlay(nvg, ox, oy, t)
    local C = Pix.C
    local st = D.state
    local slot = Art.slots[st.seat]
    if not slot then return end
    if st.sleeping and st.sleepKind == "bath" then
        Pix.Text(nvg, ox + slot.char.x, oy + slot.char.y - 26, "去洗浴中心了", 12, C.dim, "center")
        return
    end
    local px, py = ox + slot.char.x, oy + slot.char.y - 8
    if st.sleeping then
        for k = 0, 2 do
            local ph = (t * 0.6 + k / 3) % 1
            Pix.Text(nvg, px + 6 + floor(ph * 8), py - 6 - floor(ph * 16), "Z", 12, C.lilac or C.dim, "left",
                floor(255 * (1 - ph)))
        end
    else
        -- 箭头
        local b = floor(t * 2.5) % 2
        local ay = py - 12 + b
        Pix.Rect(nvg, px - 4, ay - 1, 9, 6, C.ink)
        Pix.Rect(nvg, px - 3, ay, 7, 1, C.amber)
        Pix.Rect(nvg, px - 2, ay + 1, 5, 1, C.amber)
        Pix.Rect(nvg, px - 1, ay + 2, 3, 1, C.amber)
        Pix.Rect(nvg, px, ay + 3, 1, 1, C.amber)
        -- 状态气泡：饿 / 困 / 脏
        local need = (st.st.fu < 25 and "food") or (st.st.en < 20 and "energy") or (st.st.hy < 25 and "clean") or nil
        if need then
            local bx, by = px - 24, py - 22 + b
            Pix.Panel(nvg, bx, by, 15, 14, { fill = C.night0, alpha = 240, hi = C.red })
            Pix.Icon(nvg, need, bx + 3, by + 3, 1)
        end
    end
    -- 飘字
    for _, f in ipairs(D.floats) do
        local a = (f.t < 1.0) and 255 or floor(255 * (1 - (f.t - 1.0) / 0.4))
        local col = (f.color == "amber") and C.amber or (f.color == "red") and C.red or C.green
        Pix.Text(nvg, px, py - 22 - floor(f.t * 16), f.text, 12, col, "center", math.max(0, a))
    end
end

return SceneView
