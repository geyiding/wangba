-- ============================================================================
-- ArcadeMerge: 《合大金砖 · 聚宝满罐》2D 物理落球合成玩法（合成大西瓜风）
--   * 8 阶珍宝进化：古铜钱 -> 银元宝 -> 翡翠璧 -> 金砖锭 -> 红宝石 -> 蓝钻球 -> 金凤冠 -> 传国玉玺
--   * 温暖木纹与琉璃罐一体化 2D 画面 + 右侧「下个预告 + 1~8阶合成表」一目了然
--   * 纯手动操作：画布拖拽/轻点瞄准落点，或用底部三键「左移 / 投放! / 右移」精准入罐
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local Audio = require("core/AudioService")

local ArcadeMerge = {}

local floor, min, max, sqrt, abs, sin = math.floor, math.min, math.max, math.sqrt, math.abs, math.sin

local BG_TEX    = "Textures/ui_hd/pc/scene_merge.png"
local SPR_TEX   = "Textures/ui_hd/pc/manual/arcade_merge_tiers.png"
local VFX_BURST = "Textures/ui_hd/pc/vfx/vfx_burst.png"

local AW, AH = 320, 264
local JAR_L, JAR_R, JAR_T, JAR_B = 14, 206, 40, 250
local JAR_W = JAR_R - JAR_L
local DANGER_Y = 58
local MAX_DROPS = 28
local ROUND_SEC = 70.0
local STEP_EN_COST = 3
local GRAVITY = 420.0

local TIERS = {
    { id = 1, name = "古铜钱",   r = 10, pts = 15 },
    { id = 2, name = "银元宝",   r = 13, pts = 35 },
    { id = 3, name = "翡翠璧",   r = 16, pts = 75 },
    { id = 4, name = "金砖锭",   r = 20, pts = 140 },
    { id = 5, name = "红宝石",   r = 24, pts = 260 },
    { id = 6, name = "蓝钻球",   r = 28, pts = 480 },
    { id = 7, name = "金凤冠",   r = 32, pts = 880 },
    { id = 8, name = "传国玉玺", r = 37, pts = 1680 },
}

local S = {
    phase = "play", -- "play" | "done"
    balls = {},     -- { x, y, vx, vy, tier, age } in arena coords
    curTier = 1,
    nextTier = 2,
    aimX = 0.5,     -- 0.08..0.92 across jar interior
    dropCd = 0,
    dropsLeft = MAX_DROPS,
    timeLeft = ROUND_SEC,
    score = 0,
    maxTier = 1,
    merges = 0,
    overflowT = 0,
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

local function randInt(lo, hi)
    if S.rng and S.rng.Int then return S.rng:Int(lo, hi) end
    local r = (S.rng and S.rng.Next) and S.rng:Next() or math.random()
    return lo + floor(r * (hi - lo + 0.9999))
end

local function rollSpawnTier()
    local r = randInt(1, 100)
    if r <= 42 then return 1
    elseif r <= 76 then return 2
    elseif r <= 94 then return 3
    else return 4 end
end

local MERGE_CASH = { [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 34, [7] = 72, [8] = 168 }
local MERGE_TIER = { [2] = "gray", [3] = "blue", [4] = "blue", [5] = "purple", [6] = "gold", [7] = "gold", [8] = "red" }

local function finishRound(reasonText)
    if S.phase == "done" then return end
    S.phase = "done"
    S.bannerText = reasonText or "合宝结算 · 本局结束!"
    S.bannerT = 2.6

    if not S.settled and S.onSettle then
        S.settled = true
        local yMul = min(2.40, 0.45 + S.merges * 0.04 + (S.maxTier - 1) * 0.16)
        local minTier = (S.maxTier >= 7 and "red")
            or (S.maxTier >= 6 and "gold")
            or (S.maxTier >= 4 and "purple")
            or "blue"
        local _, drop = S.onSettle({
            chargeEn = STEP_EN_COST,
            yieldMul = yMul,
            minTier = minTier,
            isRoundEnd = true,
            fxX = 0.35,
            fxY = 0.55,
        })
        if drop then S.lastPayout = drop end
    end
    notifyRefresh()
end

local function dropBallAtAim()
    if S.phase ~= "play" or S.dropCd > 0 or S.dropsLeft <= 0 then return false end
    if S.dropsLeft == MAX_DROPS and S.canAffordFn and not S.canAffordFn(STEP_EN_COST, true) then
        return false
    end

    local tier = S.curTier
    local tInfo = TIERS[tier] or TIERS[1]
    local r = tInfo.r
    local px = max(JAR_L + r + 2, min(JAR_R - r - 2, JAR_L + JAR_W * S.aimX))
    local py = JAR_T - 6

    S.balls[#S.balls + 1] = {
        x = px, y = py,
        vx = (randInt(-6, 6)), vy = 35,
        tier = tier,
        age = 0,
    }
    S.dropsLeft = S.dropsLeft - 1
    S.dropCd = 0.28
    S.curTier = S.nextTier
    S.nextTier = rollSpawnTier()
    Audio.Play("sfx_bubble_pop", 0.75, 0.90)
    notifyRefresh()

    if S.dropsLeft <= 0 then
        S.timeLeft = min(S.timeLeft, 3.2)
    end
    return true
end

function ArcadeMerge.Reset()
    S.phase = "play"
    -- 开局预先放入 2 枚基础宝物，让玩家一眼识别合球规律
    S.balls = {
        { x = JAR_L + JAR_W * 0.36, y = JAR_B - 14, vx = 0, vy = 0, tier = 1, age = 2.0 },
        { x = JAR_L + JAR_W * 0.64, y = JAR_B - 17, vx = 0, vy = 0, tier = 2, age = 2.0 },
    }
    S.curTier = 1
    S.nextTier = 2
    S.aimX = 0.5
    S.dropCd = 0
    S.dropsLeft = MAX_DROPS
    S.timeLeft = ROUND_SEC
    S.score = 0
    S.maxTier = 2
    S.merges = 0
    S.overflowT = 0
    S.bannerText = "同阶碰撞合成大宝物 · 目标传国玉玺!"
    S.bannerT = 2.2
    S.settled = false
    S.lastPayout = nil
    S.vfxList = {}
    if not S.floatPool then
        S.floatPool = NumberFont.CreateFloatPool()
    else
        S.floatPool:Clear()
    end
    notifyRefresh()
end

function ArcadeMerge.SetCallbacks(onSettle, onRefresh, rng, canAffordFn)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAffordFn = canAffordFn
end

function ArcadeMerge.GetState()
    return S
end

function ArcadeMerge.GetHudStatus()
    if S.phase == "done" then
        local txt = (S.lastPayout and S.lastPayout.text) or string.format("%d分", floor(S.score + 0.5))
        return string.format("最高%s · %s", (TIERS[S.maxTier] and TIERS[S.maxTier].name) or "珍宝", txt), "再来一局", "gold"
    end
    local maxName = (TIERS[S.maxTier] and TIERS[S.maxTier].name) or "古铜钱"
    return string.format("%s·余%d投·%ds", maxName, S.dropsLeft, max(0, floor(S.timeLeft + 0.5))),
        "投放!", "gold"
end

function ArcadeMerge.GetControls()
    if S.phase == "done" then
        return {
            { id = "restart", label = "再来一局", variant = "gold" },
        }
    end
    return {
        { id = "left",  label = "◀ 左移", variant = "slate" },
        { id = "drop",  label = "投放!",  variant = "gold" },
        { id = "right", label = "右移 ▶", variant = "slate" },
    }
end

function ArcadeMerge.OnControl(ctrlId)
    if S.phase == "done" and ctrlId == "restart" then
        ArcadeMerge.Reset()
        return true
    end
    if ctrlId == "left" then
        S.aimX = max(0.08, S.aimX - 0.10)
        Audio.Play("wb_click")
        return true
    elseif ctrlId == "right" then
        S.aimX = min(0.92, S.aimX + 0.10)
        Audio.Play("wb_click")
        return true
    elseif ctrlId == "drop" then
        return dropBallAtAim()
    end
    return false
end

function ArcadeMerge.PrimaryAction()
    if S.phase == "done" then
        ArcadeMerge.Reset()
        return true
    end
    return dropBallAtAim()
end

local function updateAimFromCanvasX(wx, x, w)
    local ax = (wx - x) * (AW / max(1, w))
    S.aimX = max(0.08, min(0.92, (ax - JAR_L) / JAR_W))
end

function ArcadeMerge.OnPointerDown(wx, wy, x, y, w, h)
    if S.phase == "done" then
        ArcadeMerge.Reset()
        return true
    end
    updateAimFromCanvasX(wx, x, w)
    return true
end

function ArcadeMerge.OnPointerMove(wx, wy, x, y, w, h)
    if S.phase ~= "play" then return false end
    updateAimFromCanvasX(wx, x, w)
    return true
end

function ArcadeMerge.OnPointerUp(wx, wy, x, y, w, h)
    if S.phase == "play" then
        updateAimFromCanvasX(wx, x, w)
        dropBallAtAim()
        return true
    end
    return false
end

function ArcadeMerge.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "done" then
        ArcadeMerge.Reset()
        return true
    end
    -- 若已由 OnPointerUp 投出（dropCd > 0.22），不再重复投放
    if S.dropCd > 0.20 then return true end
    updateAimFromCanvasX(wx, x, w)
    return dropBallAtAim()
end

function ArcadeMerge.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.bannerT > 0 then S.bannerT = max(0, S.bannerT - step) end
    if S.dropCd > 0 then S.dropCd = max(0, S.dropCd - step) end
    if S.floatPool then S.floatPool:Update(step) end

    for i = #S.vfxList, 1, -1 do
        local vf = S.vfxList[i]
        vf.t = vf.t + step
        if vf.t >= vf.dur then table.remove(S.vfxList, i) end
    end

    if S.phase ~= "play" then return end

    S.timeLeft = max(0, S.timeLeft - step)
    if S.timeLeft <= 0 then
        finishRound(S.dropsLeft <= 0 and "满投收罐 · 盘点丰收!" or "时间到 · 聚宝结算!")
        return
    end

    -- 2 子步圆球物理碰撞 + 同阶合成
    local sub = step * 0.5
    for _ = 1, 2 do
        for _, b in ipairs(S.balls) do
            b.age = (b.age or 0) + sub
            b.vy = b.vy + GRAVITY * sub
            b.x = b.x + b.vx * sub
            b.y = b.y + b.vy * sub
            b.vx = b.vx * (1 - min(0.5, sub * 1.4))

            local r = (TIERS[b.tier] and TIERS[b.tier].r) or 14
            if b.x - r < JAR_L then b.x = JAR_L + r; b.vx = abs(b.vx) * 0.30 end
            if b.x + r > JAR_R then b.x = JAR_R - r; b.vx = -abs(b.vx) * 0.30 end
            if b.y + r > JAR_B then
                b.y = JAR_B - r
                b.vy = -abs(b.vy) * 0.16
                if abs(b.vy) < 10 then b.vy = 0 end
                b.vx = b.vx * 0.84
            end
        end

        local mergedPairs = {}
        local n = #S.balls
        for i = 1, n do
            local a = S.balls[i]
            if a and not a._dead then
                local ra = TIERS[a.tier].r
                for j = i + 1, n do
                    local b = S.balls[j]
                    if b and not b._dead then
                        local rb = TIERS[b.tier].r
                        local dx = b.x - a.x
                        local dy = b.y - a.y
                        local distSq = dx * dx + dy * dy
                        local minD = ra + rb
                        if distSq < minD * minD then
                            if a.tier == b.tier and a.tier < 8 then
                                a._dead = true
                                b._dead = true
                                mergedPairs[#mergedPairs + 1] = {
                                    x = (a.x + b.x) * 0.5,
                                    y = (a.y + b.y) * 0.5,
                                    tier = a.tier + 1,
                                }
                                break
                            else
                                local dist = max(0.01, sqrt(distSq))
                                local nx, ny = dx / dist, dy / dist
                                local overlap = (minD - dist) * 0.5
                                a.x = a.x - nx * overlap
                                a.y = a.y - ny * overlap
                                b.x = b.x + nx * overlap
                                b.y = b.y + ny * overlap
                                local rvx = b.vx - a.vx
                                local rvy = b.vy - a.vy
                                local velAlongN = rvx * nx + rvy * ny
                                if velAlongN < 0 then
                                    local imp = -velAlongN * 0.55
                                    a.vx = a.vx - imp * nx
                                    a.vy = a.vy - imp * ny
                                    b.vx = b.vx + imp * nx
                                    b.vy = b.vy + imp * ny
                                end
                            end
                        end
                    end
                end
            end
        end

        if #mergedPairs > 0 then
            for i = #S.balls, 1, -1 do
                if S.balls[i]._dead then table.remove(S.balls, i) end
            end
            for _, mp in ipairs(mergedPairs) do
                local tInfo = TIERS[mp.tier]
                S.balls[#S.balls + 1] = {
                    x = max(JAR_L + tInfo.r, min(JAR_R - tInfo.r, mp.x)),
                    y = min(JAR_B - tInfo.r, mp.y),
                    vx = 0, vy = -45,
                    tier = mp.tier, age = 0,
                }
                S.merges = S.merges + 1
                S.maxTier = max(S.maxTier, mp.tier)
                S.score = S.score + tInfo.pts
                S.vfxList[#S.vfxList + 1] = {
                    x = mp.x, y = mp.y, t = 0, dur = 0.36, sz = tInfo.r * 2.4,
                }
                local paidAmt = tInfo.pts
                if S.onSettle then
                    local _, drop = S.onSettle({
                        chargeEn = 0,
                        directCash = MERGE_CASH[mp.tier] or 2,
                        tier = MERGE_TIER[mp.tier] or "blue",
                        fxLabel = tInfo.name,
                        fxX = mp.x / AW,
                        fxY = mp.y / AH,
                    })
                    if drop then
                        S.lastPayout = drop
                        paidAmt = floor((drop.amount or 0) + 0.5)
                    end
                end
                if S.floatPool then
                    S.floatPool:Spawn(mp.tier >= 5 and "crit" or "heal", paidAmt, mp.x, mp.y - 8, {
                        prefix = "",
                        sign = true,
                        suffix = "",
                        height = mp.tier >= 6 and 26 or 21,
                    })
                end
                if mp.tier >= 6 then
                    S.bannerText = string.format("合成【%s】! +¥%d", tInfo.name, paidAmt)
                    S.bannerT = 1.8
                end
                if mp.tier >= 5 then
                    Audio.Play("sfx_gem_sparkle", 1.0, 0.94 + (mp.tier - 5) * 0.06)
                else
                    Audio.Play("sfx_bubble_pop", 1.0, 0.94 + mp.tier * 0.06)
                end
                notifyRefresh()
            end
        end
    end

    -- 满罐溢出判定
    local overflowing = false
    for _, b in ipairs(S.balls) do
        local r = TIERS[b.tier].r
        if (b.age or 0) > 1.25 and (b.y - r) < DANGER_Y then
            overflowing = true
            break
        end
    end
    if overflowing then
        S.overflowT = S.overflowT + step
        if S.overflowT >= 2.2 then
            finishRound("聚宝满罐封顶 · 结算收益!")
        end
    else
        S.overflowT = max(0, S.overflowT - step * 2)
    end
end

function ArcadeMerge.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    local scX, scY = w / AW, h / AH
    local function sx(ax) return x + ax * scX end
    local function sy(ay) return y + ay * scY end

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    UITheme.DrawImageFit(nvg, BG_TEX, x, y, w, h, 1.0, "cover")

    -- 1. 琉璃聚宝罐与暖木边框（与 scene_merge.png 暖木桌墙一体化）
    local jl, jr, jt, jb = sx(JAR_L), sx(JAR_R), sy(JAR_T), sy(JAR_B)
    local jw, jh = jr - jl, jb - jt
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, jl, jt, jw, jh, 10)
    nvgFillColor(nvg, nvgRGBA(255, 246, 224, 92))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 3.0)
    nvgStrokeColor(nvg, nvgRGBA(138, 86, 42, 235))
    nvgStroke(nvg)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(252, 214, 128, 195))
    nvgStroke(nvg)

    -- 警戒溢流线
    local dy = sy(DANGER_Y)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, jl + 6, dy)
    nvgLineTo(nvg, jr - 6, dy)
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, S.overflowT > 0 and nvgRGBA(235, 65, 55, 225) or nvgRGBA(190, 120, 62, 120))
    nvgStroke(nvg)

    -- 瞄准垂线 + 待投珍宝
    if S.phase == "play" and S.dropsLeft > 0 then
        local tInfo = TIERS[S.curTier] or TIERS[1]
        local aimAx = max(JAR_L + tInfo.r + 2, min(JAR_R - tInfo.r - 2, JAR_L + JAR_W * S.aimX))
        local px = sx(aimAx)
        local py = sy(JAR_T - 12)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, px, py + tInfo.r * scY)
        nvgLineTo(nvg, px, jb - 4)
        nvgStrokeWidth(nvg, 1.1)
        nvgStrokeColor(nvg, nvgRGBA(185, 118, 52, 130))
        nvgStroke(nvg)
        local dSz = tInfo.r * 2.1 * scX
        SpriteSheet.DrawGridIcon(nvg, SPR_TEX, S.curTier, 3, 3, px - dSz * 0.5, py - dSz * 0.5, dSz, dSz)
    end

    -- 罐内所有珍宝
    for _, b in ipairs(S.balls) do
        local tInfo = TIERS[b.tier] or TIERS[1]
        local dSz = tInfo.r * 2.14 * scX
        SpriteSheet.DrawGridIcon(nvg, SPR_TEX, b.tier, 3, 3, sx(b.x) - dSz * 0.5, sy(b.y) - dSz * 0.5, dSz, dSz)
    end

    -- 2. 右侧暖木金边信息列：下一枚 + 1->8 进化图鉴 + 分数次数
    local sideX = sx(214)
    local sideW = sx(310) - sideX
    local sideY = sy(14)
    local sideH = sy(250) - sideY
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sideX, sideY, sideW, sideH, 9)
    nvgFillColor(nvg, nvgRGBA(68, 40, 20, 215))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.5)
    nvgStrokeColor(nvg, nvgRGBA(244, 198, 108, 205))
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    local scx = sideX + sideW * 0.5

    nvgFontSize(nvg, 10.5)
    nvgFillColor(nvg, nvgRGBA(255, 232, 168, 250))
    nvgText(nvg, scx, sideY + 14, "下一枚", nil)
    SpriteSheet.DrawGridIcon(nvg, SPR_TEX, S.nextTier, 3, 3, scx - 15 * scX, sideY + 23, 30 * scX, 30 * scX)

    -- 1~8 阶合成表缩略网格 (2列 x 4行)
    nvgFontSize(nvg, 9.5)
    nvgFillColor(nvg, nvgRGBA(242, 215, 160, 235))
    nvgText(nvg, scx, sideY + 64, "1→8 合成表", nil)
    local gTop = sideY + 74
    local cellW = (sideW - 14) / 2
    local cellH = 22
    for ti = 1, 8 do
        local col = (ti - 1) % 2
        local row = floor((ti - 1) / 2)
        local cx = sideX + 7 + col * cellW
        local cy = gTop + row * cellH
        local achieved = (ti <= S.maxTier)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx + 1, cy + 1, cellW - 2, cellH - 2, 4)
        nvgFillColor(nvg, achieved and nvgRGBA(120, 74, 34, 210) or nvgRGBA(44, 26, 14, 150))
        nvgFill(nvg)
        SpriteSheet.DrawGridIcon(nvg, SPR_TEX, ti, 3, 3, cx + 3, cy + 2, 16, 16)
        nvgFontSize(nvg, 9)
        nvgFillColor(nvg, achieved and nvgRGBA(255, 235, 130, 255) or nvgRGBA(205, 185, 155, 175))
        nvgText(nvg, cx + 28, cy + 11, string.format("%d阶", ti), nil)
    end

    -- 底部实时计数
    local infoY = gTop + cellH * 4 + 10
    nvgFontSize(nvg, 11)
    nvgFillColor(nvg, nvgRGBA(255, 224, 115, 255))
    nvgText(nvg, scx, infoY + 8, string.format("%d 分", floor(S.score + 0.5)), nil)
    nvgFontSize(nvg, 10.5)
    nvgFillColor(nvg, nvgRGBA(255, 244, 218, 240))
    nvgText(nvg, scx, infoY + 26, string.format("余%d投 · %ds", S.dropsLeft, max(0, floor(S.timeLeft + 0.5))), nil)

    for _, vf in ipairs(S.vfxList) do
        local fi = max(0, min(15, floor((vf.t / vf.dur) * 15)))
        SpriteSheet.DrawAdditiveFrame(nvg, VFX_BURST, fi, 4, 4,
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
        nvgRoundedRect(nvg, jl + 6, sy(DANGER_Y + 6), jw - 12, 20, 10)
        nvgFillColor(nvg, nvgRGBA(68, 36, 16, 224))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(255, 214, 96, 225))
        nvgStroke(nvg)
        nvgFontSize(nvg, 10)
        nvgFillColor(nvg, nvgRGBA(255, 238, 152, 255))
        nvgText(nvg, jl + jw * 0.5, sy(DANGER_Y + 16), S.bannerText, nil)
    end

    nvgRestore(nvg)
end

function ArcadeMerge.OnExit()
    if S.floatPool then S.floatPool:Clear() end
end

return ArcadeMerge
