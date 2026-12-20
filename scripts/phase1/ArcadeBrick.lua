-- ============================================================================
-- ArcadeBrick: 《霓虹破壁 · 弹珠爆装》纯净 2D 霓虹打砖块玩法
--   * 2 关 7x5 霓虹晶石壁垒（晶石砖 / 金块砖 / 绯红宝箱砖），0 磁能自吸作弊
--   * 3 种可接实效增益胶囊：×3 多球分裂、宽幅挡板(10s)、贯穿火焰球(6s)
--   * 纯手动操控：1:1 拖拽接球反弹，或底部「左移 / 发射·冲刺 / 右移」街机三键
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local Audio = require("core/AudioService")

local ArcadeBrick = {}

local floor, min, max, abs, sqrt = math.floor, math.min, math.max, math.abs, math.sqrt

local BG_TEX    = "Textures/ui_hd/pc/scene_brick.jpg"
local SPR_TEX   = "Textures/ui_hd/pc/manual/arcade_brick_sprites.png"
local VFX_BURST = "Textures/ui_hd/pc/vfx/vfx_burst.png"
local VFX_FIRE  = "Textures/ui_hd/pc/vfx/vfx_fire.png"

local AW, AH = 320, 264
local B_COLS, B_ROWS = 7, 5
local TOTAL_STAGES = 2
local STEP_EN_COST = 3

-- arcade_brick_sprites.png (3x2) 紧边距，确保砖块与挡板 1:1 铺满碰撞矩形
local BRICK_CELL_UV = {
    [1] = { ox = 0.0813, oy = 0.3531, fw = 0.8344, fh = 0.2906 }, -- 能量挡板
    [2] = { ox = 0.1062, oy = 0.1094, fw = 0.7906, fh = 0.7812 }, -- 弹珠
    [3] = { ox = 0.0813, oy = 0.3000, fw = 0.8344, fh = 0.4000 }, -- 青晶砖
    [4] = { ox = 0.0813, oy = 0.3063, fw = 0.8313, fh = 0.3875 }, -- 黄金砖
    [5] = { ox = 0.0844, oy = 0.2906, fw = 0.8281, fh = 0.4219 }, -- 绯红宝箱砖
    [6] = { ox = 0.1500, oy = 0.0938, fw = 0.6937, fh = 0.8125 }, -- ×3胶囊
}

local S = {
    phase = "ready", -- "ready" | "play" | "done"
    stage = 1,
    lives = 3,
    score = 0,
    bricksBroken = 0,
    redBroken = 0,
    paddleX = 0.5,   -- 0.10..0.90 normalized inside arena
    wideT = 0,
    fireT = 0,
    balls = {},      -- { x, y, vx, vy } in arena 320x264 coords
    bricks = {},     -- { r, c, hp, maxHp, spr }
    capsules = {},   -- { x, y, vy, kind } ("multiball" | "wide" | "fire")
    bannerT = 0,
    bannerText = "",
    settled = false,
    lastPayout = nil,
    vfxList = {},
    floatPool = nil,
    onSettle = nil,
    onRefresh = nil,
    rng = nil,
    canAffordFn = nil,
    view = { x = 0, y = 0, w = AW, h = AH },
}

local function notifyRefresh()
    if S.onRefresh then S.onRefresh() end
end

local function paddleRect()
    local pw = (S.wideT > 0) and 98 or 72
    local ph = 14
    local px = max(8, min(AW - pw - 8, AW * S.paddleX - pw * 0.5))
    local py = AH - 26
    return px, py, pw, ph
end

local function brickRect(r, c)
    local padX = 12
    local gap = 3
    local bw = floor((AW - padX * 2 - gap * (B_COLS - 1)) / B_COLS)
    local bh = 17
    local bx = padX + (c - 1) * (bw + gap)
    local by = 34 + (r - 1) * (bh + gap)
    return bx, by, bw, bh
end

local function spawnDockedBall()
    local px, py, pw = paddleRect()
    S.balls = {
        { x = px + pw * 0.5, y = py - 8, vx = 148, vy = -215 },
    }
    S.phase = "ready"
end

local function setupStage(stageNum)
    S.stage = stageNum
    S.bricks = {}
    S.capsules = {}
    for r = 1, B_ROWS do
        for c = 1, B_COLS do
            local spr, hp = 3, 1
            if r == 1 and (c == 2 or c == 4 or c == 6) then
                spr, hp = 5, 3 -- 绯红宝箱砖
            elseif r <= 2 or (stageNum == 2 and r == 3) then
                spr, hp = 4, 2 -- 金砖
            end
            S.bricks[#S.bricks + 1] = { r = r, c = c, hp = hp, maxHp = hp, spr = spr }
        end
    end
    spawnDockedBall()
    notifyRefresh()
end

local function settleRound(won)
    if not S.settled and S.onSettle then
        S.settled = true
        local yMul = min(2.20, 0.50 + S.bricksBroken * 0.015 + S.redBroken * 0.12 + (won and 0.40 or 0))
        local minTier = (won and S.redBroken >= 2) and "gold" or (S.bricksBroken >= 18 and "purple" or "blue")
        local _, drop = S.onSettle({
            chargeEn = STEP_EN_COST,
            yieldMul = yMul,
            minTier = minTier,
            isRoundEnd = true,
            fxX = 0.5,
            fxY = 0.45,
        })
        if drop then S.lastPayout = drop end
    end
end

function ArcadeBrick.Reset()
    S.phase = "ready"
    S.stage = 1
    S.lives = 3
    S.score = 0
    S.bricksBroken = 0
    S.redBroken = 0
    S.paddleX = 0.5
    S.wideT = 0
    S.fireT = 0
    S.settled = false
    S.lastPayout = nil
    S.vfxList = {}
    if not S.floatPool then
        S.floatPool = NumberFont.CreateFloatPool()
    else
        S.floatPool:Clear()
    end
    setupStage(1)
    S.bannerText = "拖拽或左右键移板接球 · 红箱必落强力胶囊!"
    S.bannerT = 2.0
    notifyRefresh()
end

function ArcadeBrick.SetCallbacks(onSettle, onRefresh, rng, canAffordFn)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAffordFn = canAffordFn
end

function ArcadeBrick.GetState()
    return S
end

function ArcadeBrick.GetHudStatus()
    if S.phase == "done" then
        local txt = (S.lastPayout and S.lastPayout.text) or string.format("%d分", floor(S.score + 0.5))
        return string.format("破%d砖 · %s", S.bricksBroken, txt), "再来一局", "gold"
    end
    return string.format("%d/2关·%d球·破%d砖", S.stage, #S.balls, S.bricksBroken),
        (S.phase == "ready" and "发射能量球" or "冲刺加速"), "gold"
end

function ArcadeBrick.GetControls()
    if S.phase == "done" then
        return {
            { id = "restart", label = "再来一局", variant = "gold" },
        }
    end
    return {
        { id = "left",   label = "◀ 左移", variant = "slate" },
        { id = "launch", label = (S.phase == "ready") and "发射能量球" or "冲刺加速", variant = "gold" },
        { id = "right",  label = "右移 ▶", variant = "slate" },
    }
end

local function launchOrBoost()
    if S.phase == "done" then
        ArcadeBrick.Reset()
        return true
    end
    if S.phase == "ready" then
        if S.bricksBroken == 0 and S.canAffordFn and not S.canAffordFn(STEP_EN_COST, true) then
            return false
        end
        S.phase = "play"
        Audio.Play("sfx_ball_bounce")
        notifyRefresh()
        return true
    end
    -- 手动微加速（绝不追踪瞬移挡板）
    for _, b in ipairs(S.balls) do
        local spd = sqrt(b.vx * b.vx + b.vy * b.vy)
        if spd > 10 and spd < 340 then
            b.vx = b.vx * 1.12
            b.vy = b.vy * 1.12
        end
    end
    S.bannerText = "能量球微加速!"
    S.bannerT = 0.9
    Audio.Play("sfx_dash")
    return true
end

function ArcadeBrick.OnControl(ctrlId)
    if S.phase == "done" and ctrlId == "restart" then
        ArcadeBrick.Reset()
        return true
    end
    if ctrlId == "left" then
        S.paddleX = max(0.11, S.paddleX - 0.14)
        if S.phase == "ready" and S.balls[1] then
            local px, py, pw = paddleRect()
            S.balls[1].x = px + pw * 0.5
        end
        Audio.Play("wb_click")
        return true
    elseif ctrlId == "right" then
        S.paddleX = min(0.89, S.paddleX + 0.14)
        if S.phase == "ready" and S.balls[1] then
            local px, py, pw = paddleRect()
            S.balls[1].x = px + pw * 0.5
        end
        Audio.Play("wb_click")
        return true
    elseif ctrlId == "launch" then
        return launchOrBoost()
    end
    return false
end

function ArcadeBrick.PrimaryAction()
    return launchOrBoost()
end

local function updatePaddleFromPointer(wx, x, w)
    S.paddleX = max(0.11, min(0.89, (wx - x) / max(1, w)))
    if S.phase == "ready" and S.balls[1] then
        local px, py, pw = paddleRect()
        S.balls[1].x = px + pw * 0.5
    end
end

function ArcadeBrick.OnPointerDown(wx, wy, x, y, w, h)
    if S.phase == "done" then
        ArcadeBrick.Reset()
        return true
    end
    updatePaddleFromPointer(wx, x, w)
    if S.phase == "ready" then launchOrBoost() end
    return true
end

function ArcadeBrick.OnPointerMove(wx, wy, x, y, w, h)
    updatePaddleFromPointer(wx, x, w)
    return true
end

function ArcadeBrick.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "done" then
        ArcadeBrick.Reset()
        return true
    end
    updatePaddleFromPointer(wx, x, w)
    if S.phase == "ready" then launchOrBoost() end
    return true
end

local function applyCapsule(kind, cx, cy)
    if kind == "multiball" then
        local extras = {}
        for _, b in ipairs(S.balls) do
            if #S.balls + #extras < 5 then
                extras[#extras + 1] = { x = b.x, y = b.y, vx = -abs(b.vx) - 24, vy = -210 }
                extras[#extras + 1] = { x = b.x, y = b.y, vx = abs(b.vx) + 24,  vy = -210 }
            end
            break
        end
        for _, nb in ipairs(extras) do S.balls[#S.balls + 1] = nb end
        S.bannerText = "接住 ×3 分裂胶囊 · 三球连轰!"
    elseif kind == "wide" then
        S.wideT = 10.0
        S.bannerText = "接住宽板增益 · 挡板加宽 10秒!"
    else
        S.fireT = 6.0
        S.bannerText = "接住贯穿火球 · 6秒直穿硬砖!"
    end
    S.bannerT = 1.6
    S.score = S.score + 120
    S.vfxList[#S.vfxList + 1] = { kind = "fire", x = cx, y = cy, t = 0, dur = 0.42, sz = 52 }
    Audio.Play("sfx_gem_sparkle")
    notifyRefresh()
end

function ArcadeBrick.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.bannerT > 0 then S.bannerT = max(0, S.bannerT - step) end
    if S.wideT > 0 then S.wideT = max(0, S.wideT - step) end
    if S.fireT > 0 then S.fireT = max(0, S.fireT - step) end
    if S.floatPool then S.floatPool:Update(step) end

    for i = #S.vfxList, 1, -1 do
        local vf = S.vfxList[i]
        vf.t = vf.t + step
        if vf.t >= vf.dur then table.remove(S.vfxList, i) end
    end

    if S.phase ~= "play" then return end

    local px, py, pw, ph = paddleRect()

    -- 1. 胶囊下落接取
    for i = #S.capsules, 1, -1 do
        local cp = S.capsules[i]
        cp.y = cp.y + cp.vy * step
        if cp.x >= px - 10 and cp.x <= px + pw + 10 and cp.y >= py - 10 and cp.y <= py + ph + 8 then
            applyCapsule(cp.kind, cp.x, cp.y)
            table.remove(S.capsules, i)
        elseif cp.y > AH + 14 then
            table.remove(S.capsules, i)
        end
    end

    -- 2. 能量球运动、碰壁、反弹与破砖
    for i = #S.balls, 1, -1 do
        local b = S.balls[i]
        b.x = b.x + b.vx * step
        b.y = b.y + b.vy * step

        if b.x <= 8 then b.x = 8; b.vx = abs(b.vx)
        elseif b.x >= AW - 8 then b.x = AW - 8; b.vx = -abs(b.vx) end
        if b.y <= 32 then b.y = 32; b.vy = abs(b.vy) end

        -- 挡板反弹（按击中横向偏移决定反弹角度，纯手感控制）
        if b.vy > 0 and b.y >= py - 6 and b.y <= py + ph and b.x >= px - 6 and b.x <= px + pw + 6 then
            local offset = ((b.x - (px + pw * 0.5)) / max(10, pw * 0.5))
            b.vx = max(-240, min(240, offset * 215))
            b.vy = -abs(b.vy)
            b.y = py - 7
            Audio.Play("sfx_ball_bounce")
        end

        -- 砖块碰撞
        for j = #S.bricks, 1, -1 do
            local br = S.bricks[j]
            local bx, by, bw, bh = brickRect(br.r, br.c)
            if b.x >= bx - 6 and b.x <= bx + bw + 6 and b.y >= by - 6 and b.y <= by + bh + 6 then
                if S.fireT <= 0 then
                    local cx = bx + bw * 0.5
                    local cy = by + bh * 0.5
                    if abs(b.x - cx) / max(1, bw * 0.5) > abs(b.y - cy) / max(1, bh * 0.5) then
                        b.vx = -b.vx
                    else
                        b.vy = -b.vy
                    end
                end
                br.hp = br.hp - (S.fireT > 0 and 3 or 1)
                if br.hp <= 0 then
                    S.bricksBroken = S.bricksBroken + 1
                    local pts = (br.spr == 5 and 160) or (br.spr == 4 and 90) or 45
                    S.score = S.score + pts
                    local dropKind = nil
                    if br.spr == 5 then
                        S.redBroken = S.redBroken + 1
                        local rot = (S.redBroken % 3)
                        dropKind = (rot == 1 and "multiball") or (rot == 2 and "wide") or "fire"
                    elseif S.bricksBroken % 8 == 0 then
                        dropKind = "wide"
                    end
                    if dropKind then
                        S.capsules[#S.capsules + 1] = {
                            x = bx + bw * 0.5, y = by + bh * 0.5, vy = 102, kind = dropKind,
                        }
                    end
                    local payCash = (br.spr == 5 and 15) or (br.spr == 4 and 4) or 1
                    local payTier = (br.spr == 5 and "gold") or (br.spr == 4 and "blue") or "gray"
                    local payName = (br.spr == 5 and "绯红宝箱") or (br.spr == 4 and "金块砖") or "晶石碎片"
                    local shownAmt = payCash
                    if S.onSettle then
                        local _, drop = S.onSettle({
                            chargeEn = 0,
                            directCash = payCash,
                            tier = payTier,
                            fxLabel = payName,
                            fxX = (bx + bw * 0.5) / AW,
                            fxY = (by + bh * 0.5) / AH,
                        })
                        if drop then
                            S.lastPayout = drop
                            shownAmt = floor((drop.amount or 0) + 0.5)
                        end
                    end
                    S.vfxList[#S.vfxList + 1] = {
                        kind = "burst", x = bx + bw * 0.5, y = by + bh * 0.5, t = 0, dur = 0.34, sz = 36,
                    }
                    if S.floatPool then
                        S.floatPool:Spawn(br.spr >= 4 and "crit" or "heal", shownAmt, bx + bw * 0.5, by, {
                            prefix = "",
                            sign = true,
                            suffix = "",
                            height = br.spr == 5 and 24 or 19,
                        })
                    end
                    table.remove(S.bricks, j)
                    Audio.Play(br.spr == 5 and "sfx_glass_break" or "sfx_crate_smash")
                else
                    Audio.Play("sfx_ball_bounce", 0.85, 1.16)
                end
                break
            end
        end

        if b.y > AH + 12 then
            table.remove(S.balls, i)
        end
    end

    if #S.balls == 0 then
        S.lives = S.lives - 1
        if S.lives <= 0 then
            S.phase = "done"
            settleRound(false)
            S.bannerText = "能量球耗尽 · 结算本局战果"
            S.bannerT = 2.6
            notifyRefresh()
        else
            S.bannerText = string.format("失球! 剩余 %d 条命", S.lives)
            S.bannerT = 1.4
            spawnDockedBall()
            notifyRefresh()
        end
        return
    end

    if #S.bricks == 0 then
        if S.stage < TOTAL_STAGES then
            S.score = S.score + 400
            S.bannerText = "第1关破壁成功! 进入第2层金库!"
            S.bannerT = 1.8
            setupStage(S.stage + 1)
        else
            S.phase = "done"
            S.score = S.score + 600
            settleRound(true)
            S.bannerText = "两关壁垒全破 · 爆仓满贯!"
            S.bannerT = 2.6
            notifyRefresh()
        end
    end
end

local function drawSubCellBox(nvg, sheetPath, cols, rows, idx, uv, dx, dy, dw, dh, alpha)
    local rec = UITheme.LoadHDImage(nvg, sheetPath)
    if not rec or not rec.handle or rec.handle <= 0 or (rec.w or 0) <= 4 then return false end
    local c = (idx - 1) % cols
    local r = floor((idx - 1) / cols)
    local sx = (c + uv.ox) / cols * rec.w
    local sy = (r + uv.oy) / rows * rec.h
    local sw = (uv.fw / cols) * rec.w
    local sh = (uv.fh / rows) * rec.h
    if sw <= 1 or sh <= 1 then return false end
    local kx, ky = dw / sw, dh / sh
    local paint = nvgImagePattern(nvg, dx - sx * kx, dy - sy * ky, rec.w * kx, rec.h * ky, 0, rec.handle, alpha or 1.0)
    nvgBeginPath(nvg)
    nvgRect(nvg, dx, dy, dw, dh)
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
    return true
end

function ArcadeBrick.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    local scX, scY = w / AW, h / AH
    local function sx(ax) return x + ax * scX end
    local function sy(ay) return y + ay * scY end

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    UITheme.DrawImageFit(nvg, BG_TEX, x, y, w, h, 1.0, "cover")

    -- 1. 简约霓虹顶条（与 scene_brick.png 合成器波风格一体，0重金属外框）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 8, y + 6, w - 16, 22, 10)
    nvgFillColor(nvg, nvgRGBA(10, 14, 34, 215))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, nvgRGBA(76, 224, 255, 195))
    nvgStroke(nvg)

    local buffTxt = (S.fireT > 0 and string.format("贯穿火%.0fs", S.fireT))
        or (S.wideT > 0 and string.format("宽板%.0fs", S.wideT))
        or string.format("余%d球", #S.balls)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 11)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(198, 245, 255, 255))
    nvgText(nvg, x + w * 0.5, y + 17,
        string.format("第%d/2关 · %d分 · 命×%d · %s", S.stage, floor(S.score + 0.5), S.lives, buffTxt), nil)

    -- 2. 霓虹砖阵（紧边界 1:1 铺满砖块矩形）
    for _, br in ipairs(S.bricks) do
        local bx, by, bw, bh = brickRect(br.r, br.c)
        local alpha = (br.hp < br.maxHp) and 0.65 or 1.0
        if not drawSubCellBox(nvg, SPR_TEX, 3, 2, br.spr, BRICK_CELL_UV[br.spr], sx(bx), sy(by), bw * scX, bh * scY, alpha) then
            SpriteSheet.DrawGridIcon(nvg, SPR_TEX, br.spr, 3, 2, sx(bx), sy(by), bw * scX, bh * scY, { alpha = alpha })
        end
    end

    -- 3. 增益胶囊（×3金蛋 / 青宽板 / 烈焰火）
    for _, cp in ipairs(S.capsules) do
        local cx, cy = sx(cp.x), sy(cp.y)
        if cp.kind == "multiball" then
            SpriteSheet.DrawGridIcon(nvg, SPR_TEX, 6, 3, 2, cx - 10 * scX, cy - 10 * scY, 20 * scX, 20 * scY)
        else
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, cx - 11 * scX, cy - 7 * scY, 22 * scX, 14 * scY, 7)
            nvgFillColor(nvg, cp.kind == "fire" and nvgRGBA(255, 108, 48, 235) or nvgRGBA(58, 224, 255, 235))
            nvgFill(nvg)
            nvgFontSize(nvg, 9.5)
            nvgFillColor(nvg, nvgRGBA(12, 16, 28, 255))
            nvgText(nvg, cx, cy, cp.kind == "fire" and "火" or "宽", nil)
        end
    end

    -- 4. 能量挡板与弹珠
    local px, py, pw, ph = paddleRect()
    if not drawSubCellBox(nvg, SPR_TEX, 3, 2, 1, BRICK_CELL_UV[1], sx(px), sy(py), pw * scX, ph * scY, 1.0) then
        SpriteSheet.DrawGridIcon(nvg, SPR_TEX, 1, 3, 2, sx(px), sy(py), pw * scX, ph * scY)
    end

    for _, b in ipairs(S.balls) do
        local bx, by = sx(b.x), sy(b.y)
        local r = (S.fireT > 0) and 10 or 8
        if S.fireT > 0 then
            nvgBeginPath(nvg)
            nvgCircle(nvg, bx, by, 10.5 * scX)
            nvgFillColor(nvg, nvgRGBA(255, 118, 42, 140))
            nvgFill(nvg)
        end
        SpriteSheet.DrawGridIcon(nvg, SPR_TEX, 2, 3, 2, bx - r * scX, by - r * scY, r * 2 * scX, r * 2 * scY)
    end

    for _, vf in ipairs(S.vfxList) do
        local fi = max(0, min(15, floor((vf.t / vf.dur) * 15)))
        SpriteSheet.DrawAdditiveFrame(nvg, vf.kind == "fire" and VFX_FIRE or VFX_BURST, fi, 4, 4,
            sx(vf.x) - vf.sz * 0.5 * scX, sy(vf.y) - vf.sz * 0.5 * scY, vf.sz * scX, vf.sz * scY)
    end
    if S.floatPool then
        nvgSave(nvg)
        nvgTranslate(nvg, x, y)
        nvgScale(nvg, scX, scY)
        S.floatPool:Render(nvg)
        nvgRestore(nvg)
    end

    if S.bannerT > 0 and S.bannerText ~= "" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + w * 0.12, sy(142), w * 0.76, 20, 10)
        nvgFillColor(nvg, nvgRGBA(10, 16, 38, 224))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(96, 232, 255, 225))
        nvgStroke(nvg)
        nvgFontSize(nvg, 10)
        nvgFillColor(nvg, nvgRGBA(255, 238, 152, 255))
        nvgText(nvg, x + w * 0.5, sy(152), S.bannerText, nil)
    end

    nvgRestore(nvg)
end

function ArcadeBrick.OnExit()
    if S.floatPool then S.floatPool:Clear() end
end

return ArcadeBrick
