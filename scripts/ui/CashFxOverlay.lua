-- ============================================================================
-- CashFxOverlay: 全游戏通用现金到账飞币粒子 & 飘金横幅特效层
--   * zIndex = 96，pointerEvents = "none"，消费 State.runtime.cashFxQueue
--   * 0 原生 nvgText，纯矢量飞币轨迹 + 光晕星芒 + 预建 Yoga 金光到账横幅胶囊
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")

local CashFxOverlay = {}

local overlay_ = nil
local canvas_ = nil
local banners_ = {}
local activeCoins_ = {}
local activeRipples_ = {}
local activeBanners_ = {}
local pulseCb_ = nil

local MAX_BANNERS = 4

local function bezier2(p0, p1, p2, t)
    local u = 1.0 - t
    return u * u * p0 + 2.0 * u * t * p1 + t * t * p2
end

local function spawnEffect(amount, label, targetX, targetY)
    local amt = math.max(1, math.floor(tonumber(amount) or 20))
    local coinCnt = math.max(6, math.min(12, math.floor(5 + amt / 12)))
    local cx = (canvas_ and canvas_:GetAbsoluteLayout().w or 390) * 0.5
    local cy = (canvas_ and canvas_:GetAbsoluteLayout().h or 680) * 0.52
    local tx = targetX or (cx * 0.92)
    local ty = targetY or 26

    for i = 1, coinCnt do
        local angle = ((i - 1) / coinCnt) * math.pi * 2 + (i * 0.37)
        local spread = 32 + (i % 4) * 14
        local sx = cx + math.cos(angle) * spread * 0.65
        local sy = cy + math.sin(angle) * spread * 0.45
        local ctrlX = cx + math.cos(angle) * (76 + (i % 3) * 28)
        local ctrlY = math.min(cy - 30, (sy + ty) * 0.5 + ((i % 2 == 0) and -45 or 35))
        activeCoins_[#activeCoins_ + 1] = {
            t = -((i - 1) * 0.032),
            dur = 0.56 + (i % 3) * 0.06,
            sx = sx, sy = sy,
            cx = ctrlX, cy = ctrlY,
            tx = tx, ty = ty,
            phase = i * 1.1,
            radius = (amt >= 80) and 8.5 or 7.2,
            pulsed = false,
        }
    end

    activeRipples_[#activeRipples_ + 1] = {
        t = 0,
        dur = 0.55,
        x = cx, y = cy,
        maxR = 64,
    }

    -- 找一个空闲或最老的胶囊展示醒目到账提示
    local slotIdx = 1
    for i = 1, MAX_BANNERS do
        if not activeBanners_[i] or activeBanners_[i].t >= activeBanners_[i].dur then
            slotIdx = i
            break
        end
    end
    activeBanners_[slotIdx] = {
        t = 0,
        dur = 1.25,
        text = label or string.format("+¥%d 到账!", amt),
        startBottom = math.floor(cy * 0.68) + (slotIdx - 1) * 34,
    }
    if banners_[slotIdx] then
        banners_[slotIdx].lbl:SetText(activeBanners_[slotIdx].text)
        banners_[slotIdx].panel:SetVisible(true)
    end
end

local CoinCanvas = UI.Widget:Extend("CashFxVectorCanvas")
function CoinCanvas:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function CoinCanvas:Render(nvg)
    if #activeCoins_ == 0 and #activeRipples_ == 0 then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)

    -- 1. 中心爆发与现金栏命中波纹环
    for _, rp in ipairs(activeRipples_) do
        local p = math.max(0, math.min(1, rp.t / rp.dur))
        local alpha = math.floor((1.0 - p) * 185)
        local r = 8 + rp.maxR * p
        nvgBeginPath(nvg)
        nvgCircle(nvg, l.x + rp.x, l.y + rp.y, r)
        nvgStrokeWidth(nvg, 2.4 * (1.0 - p) + 0.6)
        nvgStrokeColor(nvg, nvgRGBA(255, 214, 92, alpha))
        nvgStroke(nvg)
    end

    -- 2. 飞币矢量硬币与金色光尾
    for _, c in ipairs(activeCoins_) do
        if c.t >= 0 and c.t <= c.dur then
            local p = c.t / c.dur
            local ease = 1.0 - (1.0 - p) * (1.0 - p) * 0.28
            if p < 0.5 then
                ease = 0.72 * p * 2.0
            else
                local k = (p - 0.5) * 2.0
                ease = 0.72 + 0.28 * (k * k)
            end
            ease = math.max(0, math.min(1, p * p * (3 - 2 * p)))
            local px = l.x + bezier2(c.sx, c.cx, c.tx, ease)
            local py = l.y + bezier2(c.sy, c.cy, c.ty, ease)
            local fade = (p > 0.85) and ((1.0 - p) / 0.15) or 1.0
            local a = math.floor(255 * math.max(0, math.min(1, fade)))
            local spin = 0.45 + 0.55 * math.abs(math.cos(c.t * 14 + c.phase))
            local rad = c.radius

            -- 拖尾星点
            local prevE = math.max(0, ease - 0.08)
            local tx2 = l.x + bezier2(c.sx, c.cx, c.tx, prevE)
            local ty2 = l.y + bezier2(c.sy, c.cy, c.ty, prevE)
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, tx2, ty2)
            nvgLineTo(nvg, px, py)
            nvgStrokeWidth(nvg, 2.6)
            nvgStrokeColor(nvg, nvgRGBA(255, 224, 110, math.floor(a * 0.45)))
            nvgStroke(nvg)

            -- 外圈柔光
            nvgBeginPath(nvg)
            nvgCircle(nvg, px, py, rad * 1.9)
            nvgFillPaint(nvg, nvgRadialGradient(nvg, px, py, 1, rad * 1.9,
                nvgRGBA(255, 212, 86, math.floor(a * 0.42)), nvgRGBA(255, 200, 60, 0)))
            nvgFill(nvg)

            -- 硬币本体（随旋转做水平压扁透视）
            nvgBeginPath(nvg)
            nvgEllipse(nvg, px, py, math.max(2.0, rad * spin), rad)
            nvgFillColor(nvg, nvgRGBA(255, 198, 56, a))
            nvgFill(nvg)
            nvgStrokeWidth(nvg, 1.4)
            nvgStrokeColor(nvg, nvgRGBA(255, 244, 175, a))
            nvgStroke(nvg)

            -- 中央内凹高光方孔线
            nvgBeginPath(nvg)
            nvgEllipse(nvg, px - rad * 0.16 * spin, py - rad * 0.22, math.max(1.0, rad * 0.34 * spin), rad * 0.34)
            nvgFillColor(nvg, nvgRGBA(255, 250, 218, math.floor(a * 0.72)))
            nvgFill(nvg)
        end
    end

    nvgRestore(nvg)
end

function CashFxOverlay.Build(onArrivePulseFn)
    pulseCb_ = onArrivePulseFn
    canvas_ = CoinCanvas {}

    local kids = { canvas_ }
    for i = 1, MAX_BANNERS do
        local lbl = UI.Label {
            text = "+¥20 到账!", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold,
            whiteSpace = "nowrap", pointerEvents = "none",
        }
        local panel = UI.Panel {
            position = "absolute", left = "24%", width = "52%", bottom = 260, height = 34,
            paddingHorizontal = 12, gap = 6, flexDirection = "row",
            justifyContent = "center", alignItems = "center", pointerEvents = "none",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "pill", accent = "gold" },
                UITheme.HDImage { src = "Textures/ui_hd/icons/cash.png", width = 18, height = 18 },
                lbl,
            },
        }
        panel:SetVisible(false)
        banners_[i] = { panel = panel, lbl = lbl }
        kids[#kids + 1] = panel
    end

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 96, pointerEvents = "none", backgroundColor = UITheme.C.transparent,
        children = kids,
    }
    return overlay_
end

function CashFxOverlay.SpawnTest(amount, label)
    spawnEffect(amount or 20, label)
end

function CashFxOverlay.Update(dt, targetX, targetY)
    local step = math.min(math.max(dt or 0, 0), 0.05)
    local q = State.runtime and State.runtime.cashFxQueue
    if q and #q > 0 then
        for _, item in ipairs(q) do
            spawnEffect(item.amount, item.label, targetX, targetY)
        end
        State.runtime.cashFxQueue = {}
    end

    for i = #activeCoins_, 1, -1 do
        local c = activeCoins_[i]
        c.t = c.t + step
        if not c.pulsed and c.t >= c.dur * 0.88 then
            c.pulsed = true
            activeRipples_[#activeRipples_ + 1] = {
                t = 0, dur = 0.36, x = c.tx, y = c.ty, maxR = 26,
            }
            if pulseCb_ then pulseCb_() end
        end
        if c.t > c.dur + 0.05 then
            table.remove(activeCoins_, i)
        end
    end

    for i = #activeRipples_, 1, -1 do
        local r = activeRipples_[i]
        r.t = r.t + step
        if r.t > r.dur then
            table.remove(activeRipples_, i)
        end
    end

    for i = 1, MAX_BANNERS do
        local ab = activeBanners_[i]
        local b = banners_[i]
        if ab and b then
            ab.t = ab.t + step
            if ab.t >= ab.dur then
                activeBanners_[i] = nil
                b.panel:SetVisible(false)
            else
                local p = ab.t / ab.dur
                local lift = math.floor(p * 64)
                local sc = (p < 0.14) and (0.86 + (p / 0.14) * 0.22) or ((p < 0.26) and (1.08 - ((p - 0.14) / 0.12) * 0.08) or 1.0)
                local op = (p > 0.72) and ((1.0 - p) / 0.28) or 1.0
                b.panel:SetStyle({
                    bottom = ab.startBottom + lift,
                    scale = sc,
                    opacity = math.max(0, math.min(1, op)),
                })
                b.panel:SetVisible(true)
            end
        end
    end
end

return CashFxOverlay