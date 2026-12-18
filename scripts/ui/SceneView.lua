-- ============================================================================
-- SceneView: 保留用户高度认可的深夜像素风等距网吧场景，并叠加一/二阶段实时互动表现
--   * 一阶段：玩家发光机位框、头顶箭头、泡面热气、状态红标与彩绘飘字
--   * 二阶段：按实际在座人数动态点亮顾客机位、可点击金色金币气泡(+¥)与橙色投诉(!)气泡
-- ============================================================================
local UI = require("urhox-libs/UI")
local Art = require("wangba/ArtManifest")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local Clock = require("core/Clock")
local Games = require("config/Games")
local Seats = require("config/Seats")
local CafeSim = require("phase2/CafeSim")
local Collection = require("phase1/Collection")
local UITheme = require("ui/UITheme")

local floor, sin, random = math.floor, math.sin, math.random

local MAX_PARTS = 220
local ZONE = { hall = "normal", esports = "esports", booth = "booth" }
local KINDS = { "dungeon", "fps", "moba", "login" }
local K_SMOKE, K_RAIN, K_SPLASH = 1, 2, 3

local SceneView = UI.Widget:Extend("SceneView")

-- 像素图像缓存（强制 NVG_IMAGE_NEAREST=32 保持锐利像素）
local pixImgs, pixRetries = {}, {}
local function loadPixImage(nvg, path)
    if pixImgs[path] then return pixImgs[path] end
    local r = pixRetries[path] or 0
    if r > 0 and (r % 180) ~= 0 then
        pixRetries[path] = r + 1
        return nil
    end
    local h = nvgCreateImage(nvg, path, NVG_IMAGE_NEAREST or 32)
    if not h or h <= 0 then
        pixRetries[path] = r + 1
        return nil
    end
    pixRetries[path] = nil
    pixImgs[path] = h
    return h
end

local function pixBlit(nvg, handle, imgW, imgH, sx, sy, sw, sh, dx, dy, alpha, flip)
    if not handle then return end
    dx, dy = floor(dx + 0.5), floor(dy + 0.5)
    if flip then
        nvgSave(nvg)
        nvgTranslate(nvg, dx + sw, dy)
        nvgScale(nvg, -1, 1)
        dx, dy = 0, 0
    end
    local pat = nvgImagePattern(nvg, dx - sx, dy - sy, imgW, imgH, 0, handle, alpha or 1)
    nvgBeginPath(nvg)
    nvgRect(nvg, dx, dy, sw, sh)
    nvgFillPaint(nvg, pat)
    nvgFill(nvg)
    if flip then nvgRestore(nvg) end
end

local function isStreet(bx, by)
    local st = Art.street
    local u = bx - st.ox
    local v = 2 * (by - st.oy)
    local x, y = (u + v) * 0.5, (v - u) * 0.5
    return x > st.L or y > st.L
end

function SceneView:Init(props)
    props = props or {}
    local onOpenRec = props.onOpenReception
    local onOpenSoc = props.onOpenSocial
    local onOpenWork = props.onOpenWork
    local onOpenMystery = props.onOpenMystery
    local onOpenP2Zone = props.onOpenP2Zone
    local onSelectZone = props.onSelectZone
    props.onOpenReception = nil
    props.onOpenSocial = nil
    props.onOpenWork = nil
    props.onOpenMystery = nil
    props.onOpenP2Zone = nil
    props.onSelectZone = nil
    props.onClick = function(widget, event) widget:HandleTap(event.x, event.y) end
    props.onPanMove = function(event, widget) widget:Pan(event.deltaY or 0) end
    UI.Widget.Init(self, props)
    self.onOpenReception = onOpenRec
    self.onOpenSocial = onOpenSoc
    self.onOpenWork = onOpenWork
    self.onOpenMystery = onOpenMystery
    self.onOpenP2Zone = onOpenP2Zone
    self.onSelectZone = onSelectZone
    self.plaqueRects = {}

    self.t = 0
    self.camY = nil
    self.ox, self.oy, self.sc = 0, 0, 1
    self.lastLayout = { x = 0, y = 0, w = 390, h = 680 }

    self.fps = {}
    for name, _ in pairs(Art.sprites) do
        self.fps[name] = (name:sub(1, 4) == "scr_") and 5 or 3
    end

    self.parts = {}
    for i = 1, MAX_PARTS do
        self.parts[i] = { alive = false, x = 0, y = 0, vx = 0, vy = 0, life = 0, max = 1, kind = 0 }
    end
    self.partCursor = 1
    self.smokeT = 0
    self.rainT = 0
    self.steamT = 0

    self.scrName = {}
    for slot, zone in pairs(ZONE) do
        self.scrName[slot] = {}
        for _, k in ipairs(KINDS) do self.scrName[slot][k] = "scr_" .. zone .. "_" .. k end
    end

    -- 预先统计可替换客人的座位列表，方便二阶段按占用率动态展示客人
    self.guestInsts = {}
    local guestOrder = 0
    for idx, e in ipairs(Art.inst) do
        if type(e.t) == "string" and e.t:sub(1, 5) == "char_" and e.t ~= "char_player" and not e.slot then
            guestOrder = guestOrder + 1
            self.guestInsts[idx] = guestOrder
        end
    end
    self.totalGuestsSlots = guestOrder
end

function SceneView:Emit(kind, x, y, vx, vy, life)
    local p = self.parts[self.partCursor]
    self.partCursor = self.partCursor % MAX_PARTS + 1
    p.alive, p.kind, p.x, p.y, p.vx, p.vy, p.life, p.max = true, kind, x, y, vx, vy, life, life
end

function SceneView:Pan(dy)
    if self.camY == nil then return end
    self.camY = self.camY - dy / math.max(1, self.sc)
end

function SceneView:HandleTap(x, y)
    local s = GameEngine.state
    if not s then return end
    local l = self.lastLayout

    if s.phase == 2 then
        local bs = s.p2.daily.bubbles or {}
        for _, b in ipairs(bs) do
            local bx = l.x + b.x * l.w
            local by = l.y + b.y * l.h
            if math.abs(x - bx) < 42 and math.abs(y - by) < 26 then
                local ok, bkind = CafeSim.CollectBubble(s, b.id, GameEngine.rng)
                if ok and bkind == "mystery" and self.onOpenMystery then
                    self.onOpenMystery()
                end
                return
            end
        end
        return
    end

    -- 1. 优先响应高透玻璃铭牌点击（前台 / 包厢区 / 大厅区 / 电竞区 -> 直接切换区域上机）
    for _, pr in ipairs(self.plaqueRects or {}) do
        if x >= pr.x - 10 and x <= pr.x + pr.w + 10 and y >= pr.y - 10 and y <= pr.y + pr.h + 10 then
            if s.phase == 2 then
                if self.onOpenP2Zone then self.onOpenP2Zone(pr.key) end
                return
            end
            if pr.key == "frontdesk" then
                if self.onOpenReception then self.onOpenReception(1) end
                return
            elseif s.p1 and s.p1.seat == pr.key then
                if self.onOpenWork then self.onOpenWork() end
                return
            else
                if self.onSelectZone then
                    self.onSelectZone(pr.key)
                elseif self.onOpenWork then
                    self.onOpenWork()
                end
                return
            end
        end
    end

    -- 2. 点击当前已就座的人物或所在分区核心区域 -> 直接打开电脑上机界面
    local slot = Art.slots[s.p1.seat]
    if slot then
        local px = self.ox + slot.char.x * self.sc
        local py = self.oy + slot.char.y * self.sc
        if math.abs(x - px) < 38 and math.abs(y - py) < 40 then
            if self.onOpenWork then self.onOpenWork() end
            return
        elseif math.abs(x - px) < 105 and math.abs(y - py) < 62 then
            if self.onOpenSocial then self.onOpenSocial() end
            return
        end
    end

    -- 3. 点击其他分区机位坐标范围 -> 直接自动下机切换区域并弹出开机屏
    for zKey, zSlot in pairs(Art.slots or {}) do
        if zKey ~= s.p1.seat then
            local zx = self.ox + zSlot.char.x * self.sc
            local zy = self.oy + zSlot.char.y * self.sc
            if math.abs(x - zx) < 52 and math.abs(y - zy) < 44 then
                if self.onSelectZone then
                    self.onSelectZone(zKey)
                elseif self.onOpenWork then
                    self.onOpenWork()
                end
                return
            end
        end
    end

    -- 4. 点击前台实体吧台区域 -> 打开前台·苏晚晴
    if x < l.x + l.w * 0.52 and y > l.y + l.h * 0.68 and y < l.y + l.h * 0.88 then
        if self.onOpenReception then self.onOpenReception(1) end
    end
end

function SceneView:Tick(dt)
    local cdt = math.min(math.max(dt or 0, 0), 0.05)
    self.t = self.t + cdt

    if State.runtime.sceneFlash then
        State.runtime.sceneFlash.t = (State.runtime.sceneFlash.t or 0) - cdt
        if State.runtime.sceneFlash.t <= 0 then
            State.runtime.sceneFlash = nil
        end
    end

    local s = GameEngine.state
    self.steamT = self.steamT - cdt
    if self.steamT <= 0 and s and s.phase == 1 then
        self.steamT = 0.30
        local slot = Art.slots[s.p1.seat]
        local now = s.day * 1440 + s.minute
        if slot and now - (s.p1.ateAt or -999) < 60 and not (s.p1.sleeping and s.p1.sleepKind ~= "seat") then
            self:Emit(K_SMOKE, slot.desk.x + random(-1, 1), slot.desk.y - 6, (random() - 0.5) * 3, -9, 1.2)
        end
    end

    self.smokeT = self.smokeT - cdt
    if self.smokeT <= 0 then
        self.smokeT = 0.35
        for _, e in ipairs(Art.smoke) do
            self:Emit(K_SMOKE, e.x + random(-1, 1), e.y, (random() - 0.5) * 6, -7 - random() * 3, 2.4)
        end
    end

    self.rainT = self.rainT - cdt
    while self.rainT <= 0 do
        self.rainT = self.rainT + 0.008
        local bx = random(0, Art.bg.w - 1)
        local by = random(60, Art.bg.h - 40)
        if isStreet(bx, by) then
            self:Emit(K_RAIN, bx, by - 8, -12, 150, 0.08)
        end
    end

    for i = 1, MAX_PARTS do
        local p = self.parts[i]
        if p.alive then
            p.life = p.life - cdt
            if p.life <= 0 then
                p.alive = false
                if p.kind == K_RAIN then
                    self:Emit(K_SPLASH, p.x, p.y, 0, 0, 0.12)
                end
            else
                p.x = p.x + p.vx * cdt
                p.y = p.y + p.vy * cdt
                if p.kind == K_SMOKE then
                    p.vx = p.vx + sin(self.t * 2 + i) * 4 * cdt
                end
            end
        end
    end
end

function SceneView:Render(nvg)
    local l = self:GetAbsoluteLayout()
    self.lastLayout = l
    local bg = Art.bg
    local sc = l.w / bg.w
    self.sc = sc
    local defaultCam = -math.max(125, math.min(176, 130 + (l.h - 722) * 0.35))
    if self.camY == nil then self.camY = defaultCam end
    local minCam = defaultCam - 20
    local maxCam = math.max(0, bg.h - (l.h / sc))
    if self.camY < minCam then self.camY = minCam elseif self.camY > maxCam then self.camY = maxCam end

    local ox = l.x + (l.w - bg.w * sc) * 0.5
    local oy = l.y - self.camY * sc
    self.ox, self.oy = ox, oy

    -- 底色铺与 bg.png 底边无缝衔接的暮蓝夜色，并在 oy > l.y 时绘制无缝衔接顶延暮蓝渐变
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, l.h)
    nvgFillColor(nvg, nvgRGBA(33, 40, 99, 255))
    nvgFill(nvg)
    if oy > l.y then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, oy - l.y + 2)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, oy + 2,
            nvgRGBA(28, 32, 88, 255), nvgRGBA(43, 42, 111, 255)))
        nvgFill(nvg)
    end

    nvgSave(nvg)
    nvgTranslate(nvg, ox, oy)
    nvgScale(nvg, sc, sc)

    local bgH = loadPixImage(nvg, bg.file)
    pixBlit(nvg, bgH, bg.w, bg.h, 0, 0, bg.w, bg.h, 0, 0, 1, false)

    local s = GameEngine.state
    local t = self.t

    -- 一阶段高亮座位框
    if s and s.phase == 1 then
        local slot = Art.slots[s.p1.seat]
        if slot and not (s.p1.sleeping and s.p1.sleepKind ~= "seat") then
            local a = floor(150 + 90 * sin(t * 4))
            local f = slot.foot
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, f[1].x + 0.5, f[1].y + 0.5)
            for i = 2, 4 do nvgLineTo(nvg, f[i].x + 0.5, f[i].y + 0.5) end
            nvgClosePath(nvg)
            nvgStrokeColor(nvg, nvgRGBA(255, 210, 126, a))
            nvgStrokeWidth(nvg, 1.2)
            nvgStroke(nvg)
        end
    end

    -- 二阶段按在座人数控制客满度
    local occRatio = 0.72
    if s and s.phase == 2 then
        local cap = math.max(1, s.p2.daily.occCap or 28)
        occRatio = math.max(0.25, math.min(1.0, (s.p2.daily.occNow or 12) / cap))
    end

    local away = s and s.phase == 1 and s.p1.sleeping and (s.p1.sleepKind ~= "seat")
    local actKey = s and s.phase == 1 and s.p1.activity or nil
    local playing = actKey and (Games.Get(actKey).screen or "login") or "login"

    for idx, e in ipairs(Art.inst) do
        local name = e.t
        local skip = false
        if e.slot then
            if s and s.phase == 1 then
                local here = (e.slot == s.p1.seat) and not away
                if name == "char_player" then
                    name = here and (s.p1.sleeping and "char_player_sleep" or "char_player") or nil
                else
                    name = self.scrName[e.slot][(here and not s.p1.sleeping) and playing or "login"]
                end
            else
                if name == "char_player" then skip = true
                else name = self.scrName[e.slot][playing] end
            end
        elseif s and s.phase == 2 and self.guestInsts[idx] then
            local gOrder = self.guestInsts[idx]
            if (gOrder / math.max(1, self.totalGuestsSlots)) > occRatio then
                skip = true
            end
        end

        if not skip and name then
            local sp = Art.sprites[name]
            if sp then
                local img = loadPixImage(nvg, sp.file)
                local f = (sp.frames > 1) and (floor(t * (self.fps[name] or 3) + (e.ph or 0)) % sp.frames) or 0
                local sx = e.flip and (e.x - (sp.w - sp.ax)) or (e.x - sp.ax)
                pixBlit(nvg, img, sp.w * sp.frames, sp.h, f * sp.w, 0, sp.w, sp.h, sx, e.y - sp.ay, 1, e.flip)
            end
        end
    end

    -- 夜间霓虹屏幕辉光叠加
    local gImg = loadPixImage(nvg, Art.glow.file)
    local curMin = s and ((s.phase == 1) and s.minute or s.p2.minute) or (23 * 60)
    local nightAmt = Clock.NightAmbientAlpha(curMin)
    local glowAlpha = (0.58 + 0.42 * nightAmt) * (0.88 + 0.12 * sin(t * 1.7))
    if gImg then
        if nvgGlobalCompositeOperation and NVG_LIGHTER then
            nvgGlobalCompositeOperation(nvg, NVG_LIGHTER)
            pixBlit(nvg, gImg, bg.w, bg.h, 0, 0, bg.w, bg.h, 0, 0, glowAlpha, false)
            nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER or 0)
        else
            pixBlit(nvg, gImg, bg.w, bg.h, 0, 0, bg.w, bg.h, 0, 0, 0.40 * glowAlpha, false)
        end
    end

    -- A7: 一阶段自配主力机 RGB 光效 & 二阶段硬件/分区/员工可视化状态叠加
    if s and GameEngine.mode == "playing" then
        if s.phase == 1 and s.p1 and s.p1.customRig then
            local slot = Art.slots[s.p1.seat]
            if slot then
                local r = floor(128 + 127 * sin(t * 3.1))
                local g = floor(128 + 127 * sin(t * 3.1 + 2.1))
                local b = floor(128 + 127 * sin(t * 3.1 + 4.2))
                local dx, dy = slot.desk.x, slot.desk.y
                nvgBeginPath(nvg)
                nvgCircle(nvg, dx, dy, 13 + 2 * sin(t * 4))
                nvgFillColor(nvg, nvgRGBA(r, g, b, 58))
                nvgFill(nvg)
                nvgBeginPath(nvg)
                nvgRoundedRect(nvg, dx - 6, dy - 3, 12, 5, 1.5)
                nvgStrokeColor(nvg, nvgRGBA(r, g, b, 230))
                nvgStrokeWidth(nvg, 1.3)
                nvgStroke(nvg)
            end
        end
        if s.phase == 1 and s.p1 and Collection.HasTrophy(s) then
            local slot = Art.slots[s.p1.seat]
            if slot then
                local tx, ty = slot.desk.x + 11, slot.desk.y - 7
                local glow = 160 + floor(75 * sin(t * 3.8))
                nvgBeginPath(nvg)
                nvgCircle(nvg, tx, ty - 2, 7)
                nvgFillColor(nvg, nvgRGBA(255, 208, 72, 46))
                nvgFill(nvg)
                -- 金杯底座 + 奖杯杯身
                nvgBeginPath(nvg)
                nvgRect(nvg, tx - 3, ty + 2, 6, 2)
                nvgRect(nvg, tx - 1, ty, 2, 2.5)
                nvgRoundedRect(nvg, tx - 3.5, ty - 4.5, 7, 5, 1.5)
                nvgFillColor(nvg, nvgRGBA(255, 214, 78, 240))
                nvgFill(nvg)
                nvgStrokeColor(nvg, nvgRGBA(120, 72, 12, 220))
                nvgStrokeWidth(nvg, 0.8)
                nvgStroke(nvg)
                -- 闪烁星点
                nvgBeginPath(nvg)
                nvgCircle(nvg, tx + 4, ty - 6, 1.3)
                nvgFillColor(nvg, nvgRGBA(255, 248, 190, glow))
                nvgFill(nvg)
            end
        end
        if s.phase == 2 and s.p2 then
            local upg = s.p2.upgrades or {}
            local zones = s.p2.zones or {}
            local zOpen = s.p2.zoneOpen or { hall = true, esports = true, booth = true }
            local baySpots = {
                { key = "booth",   x = 264, y = 132, w = 88, h = 54, col = { 255, 206, 92 } },
                { key = "hall",    x = 232, y = 256, w = 128, h = 76, col = { 80, 220, 255 } },
                { key = "esports", x = 192, y = 412, w = 104, h = 64, col = { 255, 96, 196 } },
            }
            local hwSum = math.max(0, (upg.pc or 1) - 1) + (upg.monitor or 0) + (upg.chair or 0) + math.max(0, (upg.expand or 1) - 1)
            for _, bay in ipairs(baySpots) do
                if zOpen[bay.key] == false then
                    nvgBeginPath(nvg)
                    nvgRoundedRect(nvg, bay.x - bay.w * 0.5, bay.y - bay.h * 0.5, bay.w, bay.h, 8)
                    nvgFillColor(nvg, nvgRGBA(8, 10, 18, 138))
                    nvgFill(nvg)
                elseif hwSum > 0 then
                    local pulse = 36 + math.min(90, hwSum * 12) + floor(18 * sin(t * 2.5 + bay.x))
                    nvgBeginPath(nvg)
                    nvgRoundedRect(nvg, bay.x - bay.w * 0.44, bay.y - bay.h * 0.40, bay.w * 0.88, bay.h * 0.80, 6)
                    nvgStrokeColor(nvg, nvgRGBA(bay.col[1], bay.col[2], bay.col[3], math.max(24, math.min(200, pulse))))
                    nvgStrokeWidth(nvg, 1.2)
                    nvgStroke(nvg)
                end
            end
            if zones.fiveStack then
                nvgBeginPath(nvg)
                nvgCircle(nvg, 282, 118, 14)
                nvgFillColor(nvg, nvgRGBA(255, 206, 92, 48))
                nvgFill(nvg)
            end
            if zones.stream then
                nvgBeginPath(nvg)
                nvgCircle(nvg, 240, 148, 12)
                nvgFillColor(nvg, nvgRGBA(255, 96, 196, 52))
                nvgFill(nvg)
            end
            -- 在岗员工巡场光点
            local stSpots = {
                { x = 112, y = 408 }, { x = 165, y = 372 }, { x = 218, y = 290 },
                { x = 252, y = 210 }, { x = 260, y = 158 }, { x = 148, y = 328 },
            }
            for si, _ in ipairs(s.p2.staff or {}) do
                local pt = stSpots[((si - 1) % #stSpots) + 1]
                local bobX = pt.x + sin(t * 1.4 + si * 1.9) * 6
                local bobY = pt.y + sin(t * 1.1 + si * 2.3) * 3
                nvgBeginPath(nvg)
                nvgCircle(nvg, bobX, bobY, 3.6)
                nvgFillColor(nvg, nvgRGBA(88, 240, 175, 220))
                nvgFill(nvg)
                nvgStrokeColor(nvg, nvgRGBA(16, 26, 36, 220))
                nvgStrokeWidth(nvg, 1.0)
                nvgStroke(nvg)
            end
        end
        if State.runtime.sceneFlash then
            local fl = State.runtime.sceneFlash
            local ratio = math.max(0, math.min(1, fl.t or 0))
            local fx, fy = bg.w * 0.52, bg.h * 0.50
            if s.phase == 1 and fl.kind == "rig" and Art.slots[s.p1.seat] then
                fx = Art.slots[s.p1.seat].desk.x
                fy = Art.slots[s.p1.seat].desk.y
            end
            local rad = 18 + (1 - ratio) * 72
            nvgBeginPath(nvg)
            nvgCircle(nvg, fx, fy, rad)
            nvgStrokeColor(nvg, nvgRGBA(255, 220, 96, floor(220 * ratio)))
            nvgStrokeWidth(nvg, 2.5 * ratio + 0.5)
            nvgStroke(nvg)
            nvgBeginPath(nvg)
            nvgCircle(nvg, fx, fy, rad * 0.55)
            nvgFillColor(nvg, nvgRGBA(120, 235, 255, floor(95 * ratio)))
            nvgFill(nvg)
        end
    end

    -- 粒子（烟雾 / 街雨）
    for i = 1, MAX_PARTS do
        local p = self.parts[i]
        if p.alive then
            local a = p.life / p.max
            nvgBeginPath(nvg)
            if p.kind == K_SMOKE then
                nvgRect(nvg, p.x, p.y, (a < 0.5) and 2 or 1, (a < 0.5) and 2 or 1)
                nvgFillColor(nvg, nvgRGBA(188, 188, 204, floor(110 * a)))
            elseif p.kind == K_RAIN then
                nvgRect(nvg, p.x, p.y, 1, 3)
                nvgFillColor(nvg, nvgRGBA(142, 170, 180, 110))
            else
                nvgRect(nvg, p.x - 1, p.y + 2, 3, 1)
                nvgFillColor(nvg, nvgRGBA(142, 170, 180, floor(145 * a)))
            end
            nvgFill(nvg)
        end
    end

    nvgRestore(nvg)

    -- 四大功能区域高透晶体玻璃铭牌（包厢区 / 大厅区 / 电竞区 / 前台·苏晚晴，仅在游玩时显示）
    self.plaqueRects = {}
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    if s and GameEngine.mode == "playing" then
        local zones = {
            { key = "booth",     wx = 264, wy = 132, dot = { 255, 206, 92 },  name = "包厢区" },
            { key = "hall",      wx = 232, wy = 256, dot = { 80, 220, 255 },  name = "大厅区" },
            { key = "esports",   wx = 192, wy = 412, dot = { 255, 96, 196 },  name = "电竞区" },
            { key = "frontdesk", wx = 136, wy = 548, dot = { 96, 240, 175 },  name = "前台·苏晚晴", clampVisible = true },
        }
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        for _, z in ipairs(zones) do
            local zx = ox + z.wx * sc
            local zy = oy + z.wy * sc
            if z.clampVisible then
                zy = math.max(l.y + 62, math.min(l.y + l.h - 132, zy))
            end
            if zy > l.y + 52 and zy < l.y + l.h - 115 then
                local activeSeat = (s.phase == 1 and s.p1 and s.p1.seat == z.key)
                local txt = z.name
                local pw = 66
                if z.key == "frontdesk" then
                    txt = (s.phase == 2) and "吧台前台" or "前台·苏晚晴"
                    pw = (s.phase == 2) and 70 or 86
                elseif s.phase == 2 and s.p2 and s.p2.prices and s.p2.prices[z.key] then
                    local isZOn = not (s.p2.zoneOpen and s.p2.zoneOpen[z.key] == false)
                    txt = isZOn and (z.name .. " ¥" .. tostring(math.floor(s.p2.prices[z.key].day or 0))) or (z.name .. "·暂停")
                    pw = 86
                elseif activeSeat then
                    txt = z.name .. "·在座"
                    pw = 86
                end
                local ph = 22
                local px0, py0 = zx - pw * 0.5, zy - ph * 0.5
                local c = math.min(6, ph * 0.28)
                local rim = activeSeat and { 255, 204, 72 } or z.dot

                self.plaqueRects[#self.plaqueRects + 1] = { key = z.key, x = px0, y = py0, w = pw, h = ph }

                nvgBeginPath(nvg)
                UITheme.TechPath(nvg, px0, py0, pw, ph, c)
                nvgFillPaint(nvg, nvgLinearGradient(nvg, px0, py0, px0, py0 + ph,
                    nvgRGBA(22, 28, 46, 186), nvgRGBA(10, 13, 24, 208)))
                nvgFill(nvg)

                -- 顶部 1px 玻璃高光线
                nvgBeginPath(nvg)
                nvgMoveTo(nvg, px0 + c + 2, py0 + 1.2)
                nvgLineTo(nvg, px0 + pw - 3, py0 + 1.2)
                nvgStrokeColor(nvg, nvgRGBA(244, 248, 255, 58))
                nvgStrokeWidth(nvg, 1.0)
                nvgStroke(nvg)

                -- 切角霓虹细边
                nvgBeginPath(nvg)
                UITheme.TechPath(nvg, px0 + 0.5, py0 + 0.5, pw - 1, ph - 1, c)
                nvgStrokeColor(nvg, nvgRGBA(rim[1], rim[2], rim[3], activeSeat and 245 or 195))
                nvgStrokeWidth(nvg, activeSeat and 1.5 or 1.15)
                nvgStroke(nvg)

                -- 底部渐隐光条
                UITheme.LightLine(nvg, px0 + pw * 0.14, py0 + ph - 2.0, pw * 0.72, 1.6, rim, activeSeat and 255 or 210, 1)

                nvgBeginPath(nvg)
                nvgCircle(nvg, px0 + 10, zy, 3.2)
                nvgFillColor(nvg, nvgRGBA(z.dot[1], z.dot[2], z.dot[3], 255))
                nvgFill(nvg)

                nvgFontSize(nvg, 10.5)
                nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
                nvgFillColor(nvg, activeSeat and nvgRGBA(255, 232, 144, 255) or nvgRGBA(244, 248, 255, 255))
                nvgText(nvg, px0 + 17, zy + 0.5, txt)
            end
        end
    end

    -- 高清空间叠加：玩家头顶箭头/飘字 & 二阶段互动气泡
    if s and s.phase == 1 then
        local slot = Art.slots[s.p1.seat]
        if slot then
            local px = ox + slot.char.x * sc
            local py = oy + (slot.char.y - 10) * sc
            if s.p1.sleeping then
                for k = 0, 2 do
                    local ph = (t * 0.6 + k / 3) % 1
                    nvgFontFace(nvg, UITheme.fontFace or "sans")
                    nvgFontSize(nvg, 13)
                    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
                    nvgFillColor(nvg, nvgRGBA(180, 210, 255, floor(240 * (1 - ph))))
                    nvgText(nvg, px + 6 + ph * 10, py - 8 - ph * 18, "Z")
                end
            else
                local bob = sin(t * 4) * 3
                nvgBeginPath(nvg)
                nvgMoveTo(nvg, px - 6, py - 24 + bob)
                nvgLineTo(nvg, px + 6, py - 24 + bob)
                nvgLineTo(nvg, px, py - 15 + bob)
                nvgClosePath(nvg)
                nvgFillColor(nvg, nvgRGBA(255, 210, 80, 245))
                nvgFill(nvg)
            end
            for _, fl in ipairs(State.runtime.floats) do
                local a = (fl.t < 1.0) and 255 or floor(255 * (1 - (fl.t - 1.0) / 0.4))
                local fy = py - 28 - fl.t * 24
                nvgFontFace(nvg, UITheme.fontFace or "sans")
                nvgFontSize(nvg, 14)
                nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
                nvgFillColor(nvg, nvgRGBA(10, 12, 24, math.max(0, a)))
                nvgText(nvg, px, fy + 1, fl.text)
                local col = (fl.color == "red") and { 246, 92, 104 } or (fl.color == "green") and { 112, 226, 126 } or { 255, 215, 96 }
                nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], math.max(0, a)))
                nvgText(nvg, px, fy, fl.text)
            end
        end
    elseif s and s.phase == 2 then
        -- 真实网吧结账收银气泡 / 金色奇案线索气泡 / 投诉处理气泡
        for _, b in ipairs(s.p2.daily.bubbles or {}) do
            local bx = l.x + b.x * l.w
            local by = l.y + b.y * l.h + sin(t * 3 + b.id) * 2.5
            if b.kind == "coin" then
                local bw, bh = 74, 22
                nvgBeginPath(nvg)
                nvgRoundedRect(nvg, bx - bw * 0.5, by - bh * 0.5, bw, bh, 11)
                nvgFillColor(nvg, nvgRGBA(248, 249, 255, 242))
                nvgFill(nvg)
                nvgStrokeColor(nvg, nvgRGBA(36, 44, 72, 220))
                nvgStrokeWidth(nvg, 1.4)
                nvgStroke(nvg)
                UITheme.DrawImageFit(nvg, "Textures/ui_hd/icons/cash.png", bx - 33, by - 8, 16, 16, 1, "contain")
                nvgFontFace(nvg, UITheme.fontFace or "sans")
                nvgFontSize(nvg, 11)
                nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
                nvgFillColor(nvg, nvgRGBA(32, 34, 48, 255))
                nvgText(nvg, bx - 15, by, (b.label or "收银") .. "+" .. tostring(b.amount))
            elseif b.kind == "mystery" then
                local bw, bh = 62, 24
                nvgBeginPath(nvg)
                nvgRoundedRect(nvg, bx - bw * 0.5, by - bh * 0.5, bw, bh, 12)
                nvgFillColor(nvg, nvgRGBA(255, 214, 92, 248))
                nvgFill(nvg)
                nvgStrokeColor(nvg, nvgRGBA(120, 62, 12, 235))
                nvgStrokeWidth(nvg, 1.6)
                nvgStroke(nvg)
                UITheme.DrawImageFit(nvg, "Textures/ui_hd/gear/gear_box_vault.png", bx - 27, by - 9, 18, 18, 1, "contain")
                nvgFontFace(nvg, UITheme.fontFace or "sans")
                nvgFontSize(nvg, 11.5)
                nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
                nvgFillColor(nvg, nvgRGBA(48, 24, 6, 255))
                nvgText(nvg, bx - 6, by, "奇案")
            else
                UITheme.DrawImageFit(nvg, "Textures/ui_hd/icons/complaint.png", bx - 16, by - 16, 32, 32, 1, "contain")
            end
        end
    end
    nvgRestore(nvg)
end

return SceneView
