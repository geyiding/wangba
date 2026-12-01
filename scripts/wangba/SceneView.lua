-- ============================================================================
-- SceneView：主界面场景（等距网吧）
--   绘制顺序：背景（地面/墙，烘焙光照） → 精灵实例（清单里已按等距深度排好序）
--             → 包厢门牌 → 辉光（叠加）→ 粒子（烟/雨/水花）→ 气泡 → 飘字
--   交互：点击金币气泡收钱、点击投诉气泡看投诉；屏幕比设计稿矮时可上下拖动
--   约定：只在 Init 里分配对象；粒子、气泡都用固定大小的对象池，每帧不建表、不拼字符串
-- ============================================================================

local UI = require("urhox-libs/UI")
local Art = require("wangba/ArtManifest")
local Pix = require("wangba/PixelKit")
local D = require("wangba/DemoState")

local floor, sin, random = math.floor, math.sin, math.random

local MAX_PARTS = 220
local MAX_BUBBLES = 6
local COIN_VALUES = { "+6", "+8", "+9", "+10", "+12", "+15", "+18" }
local COMPLAINTS = { "机器太卡了！", "空调不凉快", "旁边的人太吵", "耳机坏了", "键盘有泡面渣" }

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

    -- 气泡池：kind 1 = 金币，2 = 投诉
    self.bubbles = {}
    for i = 1, MAX_BUBBLES do
        self.bubbles[i] = { alive = false, kind = 1, seat = 1, label = "", value = 0, t = 0 }
    end
    self.coinT = 0.5
    self.alertT = 8
    print("[SceneView] 精灵实例 " .. #Art.inst .. " 个，座位 " .. #Art.seats .. " 个")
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

-- ---------------------------------------------------------------------------
-- 气泡
-- ---------------------------------------------------------------------------
function SceneView:SeatTaken(seat)
    for i = 1, MAX_BUBBLES do
        local b = self.bubbles[i]
        if b.alive and b.seat == seat then return true end
    end
    return false
end

function SceneView:Spawn(kind)
    local nSeats = #Art.seats
    if nSeats == 0 then return end
    for i = 1, MAX_BUBBLES do
        local b = self.bubbles[i]
        if not b.alive then
            local seat = random(1, nSeats)
            for _ = 1, 6 do
                if not self:SeatTaken(seat) then break end
                seat = random(1, nSeats)
            end
            b.alive, b.kind, b.seat, b.t = true, kind, seat, 0
            if kind == 1 then
                local k = random(1, #COIN_VALUES)
                b.label = COIN_VALUES[k]
                b.value = tonumber(b.label:sub(2))
            else
                b.label = COMPLAINTS[random(1, #COMPLAINTS)]
                b.value = 0
            end
            return
        end
    end
end

function SceneView:CountBubbles(kind)
    local n = 0
    for i = 1, MAX_BUBBLES do
        local b = self.bubbles[i]
        if b.alive and b.kind == kind then n = n + 1 end
    end
    return n
end

--- 气泡在背景图坐标里的矩形
local function BubbleRect(b)
    local s = Art.seats[b.seat]
    local bob = floor(sin(b.t * 3) * 1.5 + 0.5)
    if b.kind == 1 then
        local w = 14 + Pix.TextWidth(b.label, 12) + 4
        return s.x - w // 2, s.y - 22 + bob, w, 16
    end
    return s.x - 8, s.y - 26 + bob, 16, 18
end

function SceneView:HandleTap(x, y)
    local bx, by = x - self.ox, y - self.oy
    for i = 1, MAX_BUBBLES do
        local b = self.bubbles[i]
        if b.alive then
            local rx, ry, rw, rh = BubbleRect(b)
            -- 点击区域外扩到至少 44x44（手指友好）
            local padX, padY = math.max(4, (44 - rw) // 2), math.max(6, (44 - rh) // 2)
            if bx >= rx - padX and bx <= rx + rw + padX and by >= ry - padY and by <= ry + rh + padY then
                local s = Art.seats[b.seat]
                b.alive = false
                if b.kind == 1 then
                    D.Collect(b.value, s.x, s.y - 24)
                    for _ = 1, 6 do
                        self:Emit(K_SPARK, s.x, s.y - 16, (random() - 0.5) * 50, -20 - random() * 30, 0.5)
                    end
                else
                    D.Toast("投诉：" .. b.label)
                end
                return
            end
        end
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

    -- 金币气泡：保持场上 4 个左右；投诉气泡：每 15~25 秒一个
    self.coinT = self.coinT - dt
    if self.coinT <= 0 then
        self.coinT = 1.6 + random() * 1.4
        if self:CountBubbles(1) < 4 then self:Spawn(1) end
    end
    self.alertT = self.alertT - dt
    if self.alertT <= 0 then
        self.alertT = 15 + random() * 10
        if self:CountBubbles(2) < 1 then self:Spawn(2) end
    end
    for i = 1, MAX_BUBBLES do
        local b = self.bubbles[i]
        if b.alive then b.t = b.t + dt end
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

    -- 精灵实例
    local t = self.t
    local sprites = Art.sprites
    for _, e in ipairs(Art.inst) do
        local s = sprites[e.t]
        local img = Pix.Image(nvg, s.file, s.w * s.frames, s.h)
        local f = 0
        if s.frames > 1 then
            f = floor(t * self.fps[e.t] + (e.ph or 0)) % s.frames
        end
        local x = e.flip and (e.x - (s.w - s.ax)) or (e.x - s.ax)
        Pix.Blit(nvg, img, f * s.w, 0, s.w, s.h, ox + x, oy + e.y - s.ay, 1, 1, e.flip)
        if e.lbl then
            Pix.Text(nvg, ox + e.lx + (e.flip and -3 or 3), oy + e.ly - 9, e.lbl, 12, e.lon and C.amber or C.dim, "center")
        end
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

    -- 气泡
    for i = 1, MAX_BUBBLES do
        local b = self.bubbles[i]
        if b.alive then
            local rx, ry, rw, rh = BubbleRect(b)
            rx, ry = ox + rx, oy + ry
            if b.kind == 1 then
                Pix.Panel(nvg, rx, ry, rw, rh - 1, { fill = C.night0, alpha = 235, hi = C.amberDk })
                Pix.Rect(nvg, rx + 4, ry + 4, 6, 7, C.amber)
                Pix.Rect(nvg, rx + 3, ry + 5, 8, 5, C.amber)
                Pix.Rect(nvg, rx + 5, ry + 5, 1, 1, C.white)
                Pix.Rect(nvg, rx + 9, ry + 6, 1, 4, C.amberDk)
                Pix.Text(nvg, rx + 13, ry + 1, b.label, 12, C.amber)
                Pix.Rect(nvg, rx + rw // 2 - 2, ry + rh - 1, 5, 1, C.ink)
                Pix.Rect(nvg, rx + rw // 2 - 1, ry + rh, 3, 1, C.ink)
            else
                Pix.Panel(nvg, rx, ry, rw, rh - 1, { fill = { 136, 74, 44 }, alpha = 255, hi = C.amber })
                Pix.Text(nvg, rx + rw // 2, ry + 2, "!", 12, C.white, "center")
                Pix.Rect(nvg, rx + rw // 2 - 2, ry + rh - 1, 5, 1, C.ink)
                Pix.Rect(nvg, rx + rw // 2 - 1, ry + rh, 3, 1, C.ink)
            end
        end
    end

    -- 飘字
    for _, f in ipairs(D.floats) do
        local a = (f.t < 0.8) and 255 or floor(255 * (1 - (f.t - 0.8) / 0.4))
        local col = (f.color == "amber") and C.amber or C.green
        Pix.Text(nvg, ox + f.x, oy + f.y - floor(f.t * 18), f.text, 12, col, "center", math.max(0, a))
    end
end

return SceneView
