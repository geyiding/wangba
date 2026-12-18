-- ============================================================================
-- ArcadeSiege: 《攻城弹弹堂 · 代拆金库》真物理 2D 弹弓攻城玩法（愤怒的小鸟风）
--   * 真实 2D 刚体重力、叠放、倾倒与压垮物理（木梁/石块/脆冰/红TNT/哥布林/宝箱）
--   * 纯手动操作：画布直接拖拽弹弓蓄力，或使用底部四键微调仰角/力度/发射/空中特技
--   * 0 自动瞄准作弊按钮；全程配套明亮卡通草地 2D 美术与木质弹弓贴图
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local Audio = require("core/AudioService")

local ArcadeSiege = {}

local floor, min, max, sin, cos, sqrt, abs, rad =
    math.floor, math.min, math.max, math.sin, math.cos, math.sqrt, math.abs, math.rad
local atan2 = math.atan

local BG_TEX     = "Textures/ui_hd/pc/scene_siege.png"
local SPR_TEX    = "Textures/ui_hd/pc/manual/arcade_siege_sprites.png"
local BLOCK_TEX  = "Textures/ui_hd/pc/manual/arcade_siege_blocks.png"
local VFX_FIRE   = "Textures/ui_hd/pc/vfx/vfx_fire.png"
local VFX_BURST  = "Textures/ui_hd/pc/vfx/vfx_burst.png"

-- 固定虚拟物理坐标系（精确匹配 scene_siege.png 左侧土坡与右侧水平草地）
local AW, AH = 320, 264
local GROUND_Y = 214
local SLING_X, SLING_Y = 50, 174
local SLING_BASE_X, SLING_BASE_Y = 50, 198
local GRAVITY = 290.0
local STEP_EN_COST = 3
local TOTAL_STAGES = 3

-- arcade_siege_blocks.png (3x2) 实测紧密内容边界，保证物理箱体与贴图零缝隙对齐
local BLOCK_CELL_UV = {
    [1] = { ox = 0.0594, oy = 0.3812, fw = 0.8812, fh = 0.2375 }, -- 横木梁
    [2] = { ox = 0.3937, oy = 0.0594, fw = 0.2094, fh = 0.8812 }, -- 竖木柱
    [3] = { ox = 0.0594, oy = 0.2594, fw = 0.8812, fh = 0.4781 }, -- 石块
    [4] = { ox = 0.0594, oy = 0.3625, fw = 0.8812, fh = 0.2719 }, -- 冰/玻璃梁
    [5] = { ox = 0.0688, oy = 0.0594, fw = 0.8625, fh = 0.8812 }, -- TNT炸药箱
    [6] = { ox = 0.2094, oy = 0.0594, fw = 0.5813, fh = 0.8812 }, -- 实木Y型弹弓
}

local BLOCK_DEFS = {
    plank  = { tex = "block", cell = 1, hp = 1.6, mass = 1.1, score = 45,  col = { 210, 145, 72 } },
    pillar = { tex = "block", cell = 2, hp = 1.5, mass = 1.1, score = 45,  col = { 210, 145, 72 } },
    stone  = { tex = "block", cell = 3, hp = 3.6, mass = 2.6, score = 90,  col = { 160, 168, 178 } },
    glass  = { tex = "block", cell = 4, hp = 0.75, mass = 0.65, score = 40, col = { 135, 222, 255 } },
    tnt    = { tex = "block", cell = 5, hp = 0.65, mass = 0.9, score = 120, col = { 255, 92, 68 }, explosive = true },
    goblin = { tex = "spr",   cell = 4, hp = 1.0, mass = 0.95, score = 180, col = { 125, 225, 110 }, target = true },
    chest  = { tex = "spr",   cell = 6, hp = 1.3, mass = 1.3, score = 260, col = { 255, 215, 78 }, target = true },
}

local SHELL_TYPES = {
    { idx = 1, name = "爆破弹", speed = 1.00, dmg = 1.6, radius = 34, abilityName = "冲击爆破!" },
    { idx = 2, name = "三分裂", speed = 1.04, dmg = 1.2, radius = 24, abilityName = "三分裂!", canSplit = true },
    { idx = 3, name = "凤凰火", speed = 1.10, dmg = 2.3, radius = 38, abilityName = "烈焰俯冲!", canDive = true },
}

local S = {
    phase = "aim", -- "aim" | "flying" | "stage_clear" | "done"
    stage = 1,
    shotsUsed = 0,
    shellsLeft = 4,
    nextShellIdx = 1,
    aimAngleDeg = 38,
    aimPower = 85, -- 45..105%
    dragDist = 0,
    dragOriginX = SLING_X,
    dragOriginY = SLING_Y,
    dragNearSling = true,
    dragging = false,
    score = 0,
    targetsTotal = 0,
    targetsBroken = 0,
    chestsBroken = 0,
    totalCleared = 0,
    blocks = {},
    projectiles = {},
    launchGraceT = 0,
    stageWaitT = 0,
    settleIdleT = 0,
    bannerT = 0,
    bannerText = "",
    settledStages = 0,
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

local function spawnVfx(kind, ax, ay, sz, col)
    S.vfxList[#S.vfxList + 1] = {
        kind = kind,
        x = ax, y = ay,
        t = 0, dur = 0.44,
        sz = sz or 44,
        col = col or { 255, 198, 72 },
    }
end

local function addFloat(textVal, style, ax, ay, prefix, suffix)
    if S.floatPool then
        S.floatPool:Spawn(style or "crit", textVal, ax, ay, {
            prefix = prefix or "",
            sign = (prefix == nil or prefix == ""),
            suffix = suffix or "",
            height = (style == "crit") and 24 or 20,
        })
    end
end

local function countTargetsRemaining()
    local c = 0
    for _, b in ipairs(S.blocks) do
        if b.alive and b.target then c = c + 1 end
    end
    return c
end

local function addBlock(cx, bottomY, w, h, kind)
    local def = BLOCK_DEFS[kind] or BLOCK_DEFS.plank
    S.blocks[#S.blocks + 1] = {
        x = cx,
        y = bottomY - h * 0.5,
        w = w,
        h = h,
        vx = 0, vy = 0,
        ang = 0, angVel = 0,
        kind = kind,
        tex = def.tex,
        cell = def.cell,
        hp = def.hp,
        maxHp = def.hp,
        mass = def.mass,
        score = def.score,
        col = def.col,
        target = def.target == true,
        explosive = def.explosive == true,
        alive = true,
    }
end

local function setupStage(stageNum)
    S.stage = stageNum
    S.phase = "aim"
    S.shotsUsed = 0
    S.shellsLeft = 4
    S.nextShellIdx = ((stageNum - 1) % 3) + 1
    S.aimAngleDeg = (stageNum == 1 and 36) or (stageNum == 2 and 40) or 44
    S.aimPower = 85
    S.dragging = false
    S.projectiles = {}
    S.settleIdleT = 0
    S.launchGraceT = 0
    S.blocks = {}

    if stageNum == 1 then
        -- 1关：经典双柱木棚 + 冰窗护宝，打断左柱上方横梁压垮哥布林
        addBlock(192, GROUND_Y,       13, 44, "pillar")
        addBlock(238, GROUND_Y,       13, 44, "pillar")
        addBlock(215, GROUND_Y - 44,  68, 13, "plank")
        addBlock(215, GROUND_Y,       24, 24, "goblin")
        addBlock(215, GROUND_Y - 57,  24, 24, "chest")
        addBlock(274, GROUND_Y,       42, 12, "glass")
        addBlock(274, GROUND_Y - 12,  24, 24, "goblin")
        S.bannerText = "第1堡 · 打断木柱可压垮守卫!"
    elseif stageNum == 2 then
        -- 2关：中央红色 TNT 炸药箱 + 双层木石碉堡
        addBlock(184, GROUND_Y,       13, 44, "pillar")
        addBlock(216, GROUND_Y,       26, 26, "tnt")
        addBlock(248, GROUND_Y,       13, 44, "pillar")
        addBlock(216, GROUND_Y - 44,  82, 13, "plank")
        addBlock(198, GROUND_Y - 57,  24, 24, "goblin")
        addBlock(234, GROUND_Y - 57,  26, 26, "chest")
        addBlock(276, GROUND_Y,       36, 20, "stone")
        addBlock(276, GROUND_Y - 20,  24, 24, "goblin")
        S.bannerText = "第2堡 · 引爆中央TNT一锅端!"
    else
        -- 3关：外石盾 + 内爆破箱 + 双层宝箱要塞
        addBlock(168, GROUND_Y,       36, 22, "stone")
        addBlock(168, GROUND_Y - 22,  36, 22, "glass")
        addBlock(208, GROUND_Y,       13, 46, "pillar")
        addBlock(238, GROUND_Y,       26, 26, "tnt")
        addBlock(268, GROUND_Y,       13, 46, "pillar")
        addBlock(238, GROUND_Y - 46,  78, 13, "plank")
        addBlock(218, GROUND_Y - 59,  24, 24, "goblin")
        addBlock(254, GROUND_Y - 59,  28, 28, "chest")
        addBlock(292, GROUND_Y,       24, 24, "chest")
        S.bannerText = "第3堡 · 越过石盾或裂冰清场!"
    end

    S.targetsTotal = countTargetsRemaining()
    S.targetsBroken = 0
    S.bannerT = 2.4
    notifyRefresh()
end

function ArcadeSiege.Reset()
    S.score = 0
    S.chestsBroken = 0
    S.totalCleared = 0
    S.settledStages = 0
    S.lastPayout = nil
    S.vfxList = {}
    if not S.floatPool then
        S.floatPool = NumberFont.CreateFloatPool()
    else
        S.floatPool:Clear()
    end
    setupStage(1)
end

function ArcadeSiege.SetCallbacks(onSettle, onRefresh, rng, canAffordFn)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAffordFn = canAffordFn
end

function ArcadeSiege.GetState()
    return S
end

function ArcadeSiege.GetHudStatus()
    if S.phase == "done" then
        local txt = (S.lastPayout and S.lastPayout.text) or string.format("%d分", floor(S.score + 0.5))
        return string.format("破%d堡 · %s", S.totalCleared, txt), "再来一局", "gold"
    elseif S.phase == "stage_clear" then
        return string.format("%d/3堡攻破", S.stage), "下一堡", "gold"
    end
    local sh = SHELL_TYPES[S.nextShellIdx] or SHELL_TYPES[1]
    return string.format("%d/3堡·余%d弹·%d°", S.stage, S.shellsLeft, floor(S.aimAngleDeg + 0.5)),
        (S.phase == "flying" and sh.abilityName or "拉弓发射"), "gold"
end

function ArcadeSiege.GetControls()
    if S.phase == "done" then
        return {
            { id = "restart", label = "再来一局", variant = "gold" },
        }
    end
    local sh = SHELL_TYPES[S.nextShellIdx] or SHELL_TYPES[1]
    if S.phase == "flying" then
        local anyAbility = false
        for _, p in ipairs(S.projectiles) do
            if not p.usedAbility then anyAbility = true break end
        end
        return {
            { id = "ang_down",  label = "仰角 -", variant = "slate" },
            { id = "ang_up",    label = "仰角 +", variant = "slate" },
            { id = "ability",   label = anyAbility and sh.abilityName or "已触发", variant = anyAbility and "gold" or "slate" },
            { id = "fast_settle", label = "快速结算", variant = "cyan" },
        }
    end
    return {
        { id = "ang_down",  label = "仰角 -", variant = "slate" },
        { id = "ang_up",    label = "仰角 +", variant = "slate" },
        { id = "pow_cycle", label = string.format("力度 %d%%", floor(S.aimPower + 0.5)), variant = "cyan" },
        { id = "fire",      label = "拉弓发射", variant = "gold" },
    }
end

local function computeLaunchVel(angleDeg, powerPct, speedMult)
    local sp = (195 + (powerPct - 40) * 2.55) * (speedMult or 1.0)
    local a = rad(angleDeg)
    return cos(a) * sp, -sin(a) * sp
end

local function fireProjectile()
    if S.phase ~= "aim" or S.shellsLeft <= 0 then return false end
    if S.shotsUsed == 0 and S.canAffordFn and not S.canAffordFn(STEP_EN_COST, S.stage == 1) then
        return false
    end

    local sh = SHELL_TYPES[S.nextShellIdx] or SHELL_TYPES[1]
    local vx, vy = computeLaunchVel(S.aimAngleDeg, S.aimPower, sh.speed)

    S.shotsUsed = S.shotsUsed + 1
    S.shellsLeft = S.shellsLeft - 1
    S.phase = "flying"
    S.settleIdleT = 0
    S.launchGraceT = 0.14
    S.projectiles = {
        {
            x = SLING_X, y = SLING_Y,
            vx = vx, vy = vy,
            shellIdx = sh.idx,
            dmg = sh.dmg,
            radius = sh.radius,
            usedAbility = false,
            alive = true,
            trail = {},
            t = 0,
        },
    }
    Audio.Play("sfx_bow_shot")
    notifyRefresh()
    return true
end

local function onBlockDestroyed(b)
    if not b then return end
    b.alive = false
    S.score = S.score + b.score
    if b.target then
        S.targetsBroken = S.targetsBroken + 1
        if b.kind == "chest" then S.chestsBroken = S.chestsBroken + 1 end
    end
    local payCash, payTier, payName
    if b.kind == "chest" then payCash, payTier, payName = 20, "gold", "黄金宝箱"
    elseif b.kind == "goblin" then payCash, payTier, payName = 10, "purple", "击飞守卫"
    elseif b.kind == "tnt" then payCash, payTier, payName = 6, "blue", "引爆TNT"
    elseif b.kind == "glass" then payCash, payTier, payName = 1, "gray", "碎冰赏金"
    else payCash, payTier, payName = 2, "gray", "破墙碎块" end

    local shownAmt = payCash
    if S.onSettle then
        local _, drop = S.onSettle({
            chargeEn = 0,
            directCash = payCash,
            tier = payTier,
            fxLabel = payName,
            fxX = max(0.08, min(0.92, b.x / AW)),
            fxY = max(0.08, min(0.92, b.y / AH)),
        })
        if drop then
            S.lastPayout = drop
            shownAmt = floor((drop.amount or 0) + 0.5)
        end
    end
    addFloat(shownAmt, b.target and "crit" or "heal", max(18, min(AW - 18, b.x)), max(28, min(GROUND_Y - 12, b.y - 8)))
end

local function detonateAt(cx, cy, radius, dmg, isFire)
    spawnVfx(isFire and "fire" or "burst", cx, cy, radius * 1.9, isFire and { 255, 132, 48 } or { 255, 212, 72 })
    local chainedTnt = {}
    for _, b in ipairs(S.blocks) do
        if b.alive then
            local dx = b.x - cx
            local dy = b.y - cy
            local d = sqrt(dx * dx + dy * dy)
            if d <= radius + max(b.w, b.h) * 0.52 then
                local falloff = max(0.35, 1.0 - d / (radius + 32))
                local hitDmg = dmg * falloff * (b.kind == "glass" and 1.6 or 1.0)
                b.hp = b.hp - hitDmg
                local nx = (d > 1) and (dx / d) or 0.6
                local ny = (d > 1) and (dy / d) or -0.7
                local imp = (130 / b.mass) * falloff
                b.vx = b.vx + nx * imp
                b.vy = b.vy + ny * imp - 45
                b.angVel = b.angVel + nx * 3.4
                if b.hp <= 0 then
                    onBlockDestroyed(b)
                    if b.explosive then
                        chainedTnt[#chainedTnt + 1] = { x = b.x, y = b.y }
                    end
                end
            end
        end
    end
    for _, tnt in ipairs(chainedTnt) do
        detonateAt(tnt.x, tnt.y, 68, 2.8, true)
    end
end

local function triggerMidairAbility()
    if S.phase ~= "flying" then return false end
    local acted = false
    local newList = {}
    for _, p in ipairs(S.projectiles) do
        if p.alive and not p.usedAbility then
            p.usedAbility = true
            acted = true
            if p.shellIdx == 2 then
                for k = -1, 1, 2 do
                    newList[#newList + 1] = {
                        x = p.x, y = p.y,
                        vx = p.vx + k * 24,
                        vy = p.vy + k * 54,
                        shellIdx = 2, dmg = p.dmg * 0.85, radius = 22,
                        usedAbility = true, alive = true, trail = {}, t = 0,
                    }
                end
            elseif p.shellIdx == 3 then
                p.vx = p.vx * 1.16
                p.vy = max(140, p.vy + 210)
                p.dmg = p.dmg * 1.45
                p.radius = 44
                spawnVfx("fire", p.x, p.y, 46, { 255, 130, 50 })
            else
                detonateAt(p.x, p.y, 44, 1.35, false)
                p.alive = false
            end
            Audio.Play("sfx_explosion")
        end
    end
    for _, np in ipairs(newList) do
        S.projectiles[#S.projectiles + 1] = np
    end
    if acted then notifyRefresh() end
    return acted
end

function ArcadeSiege.OnControl(ctrlId)
    if S.phase == "done" and ctrlId == "restart" then
        ArcadeSiege.Reset()
        return true
    end
    if ctrlId == "ang_down" then
        S.aimAngleDeg = max(10, S.aimAngleDeg - 5)
        Audio.Play("wb_click")
        notifyRefresh()
        return true
    elseif ctrlId == "ang_up" then
        S.aimAngleDeg = min(74, S.aimAngleDeg + 5)
        Audio.Play("wb_click")
        notifyRefresh()
        return true
    elseif ctrlId == "pow_cycle" then
        local steps = { 55, 70, 85, 100 }
        local nextVal = steps[1]
        for i, v in ipairs(steps) do
            if abs(S.aimPower - v) < 5 then
                nextVal = steps[(i % #steps) + 1]
                break
            end
        end
        S.aimPower = nextVal
        Audio.Play("wb_click")
        notifyRefresh()
        return true
    elseif ctrlId == "fire" then
        return fireProjectile()
    elseif ctrlId == "ability" then
        return triggerMidairAbility()
    elseif ctrlId == "fast_settle" and S.phase == "flying" then
        for _, p in ipairs(S.projectiles) do p.alive = false end
        S.settleIdleT = 0.65
        return true
    end
    return false
end

function ArcadeSiege.PrimaryAction()
    if S.phase == "done" then
        ArcadeSiege.Reset()
        return true
    elseif S.phase == "flying" then
        return triggerMidairAbility()
    else
        return fireProjectile()
    end
end

local function canvasToArena(wx, wy, x, y, w, h)
    return (wx - x) * (AW / max(1, w)), (wy - y) * (AH / max(1, h))
end

local function updateDragAim(ax, ay)
    local ox = S.dragNearSling and SLING_X or S.dragOriginX
    local oy = S.dragNearSling and SLING_Y or S.dragOriginY
    local dx = ox - ax
    local dy = oy - ay
    local d = sqrt(dx * dx + dy * dy)
    S.dragDist = d
    if d >= 8 then
        -- 往左下拽发射向右上
        if dx < 4 then dx = 4 end
        if dy > -3 then dy = -3 end
        local deg = atan2(-dy, dx) * (180 / math.pi)
        local newAng = floor(max(10, min(74, deg)) + 0.5)
        local newPow = floor(max(45, min(105, 42 + min(52, d) * 1.25)) + 0.5)
        if newAng ~= S.aimAngleDeg or newPow ~= S.aimPower then
            S.aimAngleDeg = newAng
            S.aimPower = newPow
            notifyRefresh()
        end
    end
end

function ArcadeSiege.OnPointerDown(wx, wy, x, y, w, h)
    if S.phase == "aim" then
        S.dragging = true
        local ax, ay = canvasToArena(wx, wy, x, y, w, h)
        S.dragOriginX = ax
        S.dragOriginY = ay
        S.dragNearSling = (ax < AW * 0.42)
        S.dragDist = 0
        if S.dragNearSling then
            updateDragAim(ax, ay)
        end
        return true
    elseif S.phase == "flying" and S.launchGraceT <= 0 then
        return triggerMidairAbility()
    elseif S.phase == "done" then
        ArcadeSiege.Reset()
        return true
    end
    return false
end

function ArcadeSiege.OnPointerMove(wx, wy, x, y, w, h)
    if S.dragging and S.phase == "aim" then
        local ax, ay = canvasToArena(wx, wy, x, y, w, h)
        updateDragAim(ax, ay)
        return true
    end
    return false
end

function ArcadeSiege.OnPointerUp(wx, wy, x, y, w, h)
    if S.dragging then
        S.dragging = false
        if S.phase == "aim" then
            fireProjectile()
            return true
        end
    end
    return false
end

function ArcadeSiege.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "flying" and S.launchGraceT <= 0 then
        return triggerMidairAbility()
    elseif S.phase == "done" then
        ArcadeSiege.Reset()
        return true
    end
    return false
end

local function settleStageReward(clearedAll)
    S.settledStages = S.settledStages + 1
    local bonusMult = 1.0
    if clearedAll then
        S.totalCleared = S.totalCleared + 1
        if S.shotsUsed <= 2 then
            bonusMult = 1.65
            S.score = S.score + 300
        else
            bonusMult = 1.25
            S.score = S.score + 120
        end
    end
    local isFinalStage = (S.stage >= TOTAL_STAGES)
    local yMul = min(2.4, (0.38 + S.targetsBroken * 0.16 + S.chestsBroken * 0.12) * bonusMult)
    if S.onSettle then
        local _, drop = S.onSettle({
            chargeEn = isFinalStage and STEP_EN_COST or 1,
            yieldMul = yMul,
            minTier = (bonusMult >= 1.6 and "gold") or (clearedAll and "purple") or "blue",
            isRoundEnd = isFinalStage,
            fxX = 0.68,
            fxY = 0.65,
        })
        if drop then S.lastPayout = drop end
    end
end

local function stepBlockPhysics(sub)
    -- 1. 积分与地面碰撞
    for _, b in ipairs(S.blocks) do
        if b.alive then
            b.vy = b.vy + GRAVITY * sub
            b.x = b.x + b.vx * sub
            b.y = b.y + b.vy * sub
            b.ang = b.ang + b.angVel * sub

            -- 出界销毁
            if b.x > AW + 40 or b.x < -30 then
                onBlockDestroyed(b)
            elseif b.y + b.h * 0.5 >= GROUND_Y - 0.01 then
                local impact = b.vy
                if impact > 75 then
                    local fallDmg = (impact - 75) * 0.014 * b.mass
                    b.hp = b.hp - fallDmg
                end
                b.y = GROUND_Y - b.h * 0.5
                b.vy = -b.vy * 0.12
                if abs(b.vy) < 12 then b.vy = 0 end
                b.vx = b.vx * (1 - min(0.85, sub * 7.5))
                b.angVel = b.angVel * (1 - min(0.85, sub * 8))
                -- 扁长物体落平，高瘦木柱受倾倒角速度影响可摔倒横卧
                if abs(b.ang) < 0.35 then
                    b.ang = b.ang * (1 - min(0.9, sub * 6))
                elseif abs(b.ang) > 0.55 and b.w < b.h then
                    -- 木柱彻底倾倒压地伤害
                    if abs(b.angVel) > 1.2 then b.hp = b.hp - 0.35 * sub * 10 end
                end
                if b.hp <= 0 then
                    onBlockDestroyed(b)
                    if b.explosive then detonateAt(b.x, b.y, 68, 2.8, true) end
                end
            end
        end
    end

    -- 2. 刚体间叠放支撑 + 压垮碾压 + 偏心倾倒扭矩
    local n = #S.blocks
    for i = 1, n do
        local a = S.blocks[i]
        if a.alive then
            for j = i + 1, n do
                local b = S.blocks[j]
                if b.alive then
                    local dx = a.x - b.x
                    local dy = a.y - b.y
                    local ox = (a.w + b.w) * 0.5 - abs(dx)
                    local oy = (a.h + b.h) * 0.5 - abs(dy)
                    if ox > 1.0 and oy > 0.01 then
                        if oy <= ox then
                            -- 纵向叠放：确定上方块 top / 下方块 bot
                            local top, bot = a, b
                            if a.y > b.y then top, bot = b, a end
                            top.y = top.y - oy
                            local relVy = top.vy - bot.vy
                            if relVy > 58 then
                                local crush = (relVy - 58) * 0.017 * top.mass
                                bot.hp = bot.hp - crush
                                top.hp = top.hp - crush * 0.32
                                if bot.hp <= 0 then
                                    onBlockDestroyed(bot)
                                    if bot.explosive then detonateAt(bot.x, bot.y, 68, 2.8, true) end
                                end
                                if top.hp <= 0 then
                                    onBlockDestroyed(top)
                                    if top.explosive then detonateAt(top.x, top.y, 68, 2.8, true) end
                                end
                            end
                            top.vy = bot.vy * 0.25
                            -- 偏心失衡：跨双柱的宽横梁不自倾；仅单体悬空重心越界才滑落
                            local overhang = top.x - bot.x
                            if top.w <= bot.w * 1.35 and abs(overhang) > bot.w * 0.54 then
                                local dir = overhang > 0 and 1 or -1
                                top.vx = top.vx + dir * 48 * sub
                                top.angVel = top.angVel + dir * 2.4 * sub * 8
                            else
                                top.vx = top.vx * (1 - min(0.8, sub * 6))
                            end
                        else
                            -- 横向推挤撞击
                            local push = (dx > 0) and ox * 0.5 or -ox * 0.5
                            a.x = a.x + push
                            b.x = b.x - push
                            local avgVx = (a.vx * a.mass + b.vx * b.mass) / (a.mass + b.mass)
                            local relVx = abs(a.vx - b.vx)
                            a.vx = avgVx + (a.vx - avgVx) * 0.3
                            b.vx = avgVx + (b.vx - avgVx) * 0.3
                            if relVx > 65 then
                                local sideDmg = (relVx - 65) * 0.012
                                a.hp = a.hp - sideDmg
                                b.hp = b.hp - sideDmg
                                if a.hp <= 0 then
                                    onBlockDestroyed(a)
                                    if a.explosive then detonateAt(a.x, a.y, 68, 2.8, true) end
                                end
                                if b.hp <= 0 then
                                    onBlockDestroyed(b)
                                    if b.explosive then detonateAt(b.x, b.y, 68, 2.8, true) end
                                end
                            end
                            -- 被侧面撞到高柱上端时产生旋转倾倒力矩
                            if abs(a.vx) > 35 and b.h > b.w then
                                b.angVel = b.angVel + (a.vx > 0 and 2.5 or -2.5) * sub * 10
                            elseif abs(b.vx) > 35 and a.h > a.w then
                                a.angVel = a.angVel + (b.vx > 0 and 2.5 or -2.5) * sub * 10
                            end
                        end
                    end
                end
            end
        end
    end
end

function ArcadeSiege.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.bannerT > 0 then S.bannerT = max(0, S.bannerT - step) end
    if S.launchGraceT > 0 then S.launchGraceT = max(0, S.launchGraceT - step) end
    if S.floatPool then S.floatPool:Update(step) end

    for i = #S.vfxList, 1, -1 do
        local vf = S.vfxList[i]
        vf.t = vf.t + step
        if vf.t >= vf.dur then table.remove(S.vfxList, i) end
    end

    if S.phase == "stage_clear" then
        S.stageWaitT = S.stageWaitT - step
        if S.stageWaitT <= 0 then
            if S.stage < TOTAL_STAGES then
                setupStage(S.stage + 1)
            else
                S.phase = "done"
                notifyRefresh()
            end
        end
        return
    end

    -- 双子步推进 2D 刚体物理与抛射物
    local sub = step * 0.5
    for _ = 1, 2 do
        stepBlockPhysics(sub)

        if S.phase == "flying" then
            for _, p in ipairs(S.projectiles) do
                if p.alive then
                    p.t = p.t + sub
                    p.vy = p.vy + GRAVITY * sub
                    p.x = p.x + p.vx * sub
                    p.y = p.y + p.vy * sub
                    if floor(p.t * 36) > #p.trail and #p.trail < 26 then
                        p.trail[#p.trail + 1] = { x = p.x, y = p.y }
                    end

                    -- 碰块直击引爆
                    for _, b in ipairs(S.blocks) do
                        if b.alive and abs(p.x - b.x) <= (b.w * 0.5 + 9) and abs(p.y - b.y) <= (b.h * 0.5 + 9) then
                            b.vx = b.vx + p.vx * (0.48 / b.mass)
                            b.vy = b.vy + p.vy * (0.36 / b.mass)
                            detonateAt(p.x, p.y, p.radius, p.dmg, p.shellIdx == 3)
                            p.alive = false
                            Audio.Play(p.shellIdx == 3 and "sfx_explosion" or "sfx_crate_smash")
                            break
                        end
                    end

                    -- 落地或出界
                    if p.alive and (p.y >= GROUND_Y - 5 or p.x > AW + 18 or p.x < -20) then
                        detonateAt(min(AW - 8, p.x), min(GROUND_Y - 4, p.y), p.radius * 0.85, p.dmg * 0.8, p.shellIdx == 3)
                        p.alive = false
                    end
                end
            end
        end
    end

    if S.phase == "flying" then
        local anyBallAlive = false
        for _, p in ipairs(S.projectiles) do
            if p.alive then anyBallAlive = true break end
        end
        local movingBlocks = false
        for _, b in ipairs(S.blocks) do
            if b.alive and (abs(b.vx) > 8 or abs(b.vy) > 10 or abs(b.angVel) > 0.35) then
                movingBlocks = true
                break
            end
        end
        if not anyBallAlive and not movingBlocks then
            S.settleIdleT = S.settleIdleT + step
        elseif not anyBallAlive then
            S.settleIdleT = S.settleIdleT + step * 0.35
        end

        local remTargets = countTargetsRemaining()
        if S.settleIdleT >= 0.42 then
            if remTargets == 0 then
                settleStageReward(true)
                S.phase = "stage_clear"
                S.stageWaitT = 1.05
                S.bannerText = string.format("第%d堡全清! %s", S.stage, S.shotsUsed <= 2 and "神箭首杀赏!" or "完美破城!")
                S.bannerT = 1.6
                notifyRefresh()
            elseif S.shellsLeft <= 0 then
                settleStageReward(false)
                S.phase = "stage_clear"
                S.stageWaitT = 1.05
                S.bannerText = string.format("第%d堡弹尽 · 转战下一堡", S.stage)
                S.bannerT = 1.5
                notifyRefresh()
            else
                S.nextShellIdx = (S.nextShellIdx % 3) + 1
                S.phase = "aim"
                notifyRefresh()
            end
        end
    end
end

local function drawSubCellBox(nvg, sheetPath, cols, rows, idx, uv, dx, dy, dw, dh, alpha)
    local rec = UITheme.LoadHDImage(nvg, sheetPath)
    if not rec or not rec.handle or rec.handle <= 0 or (rec.w or 0) <= 4 then return false end
    local c = (idx - 1) % cols
    local r = floor((idx - 1) / cols)
    local ox = (uv and uv.ox) or 0.04
    local oy = (uv and uv.oy) or 0.04
    local fw = (uv and uv.fw) or 0.92
    local fh = (uv and uv.fh) or 0.92
    local sx = (c + ox) / cols * rec.w
    local sy = (r + oy) / rows * rec.h
    local sw = (fw / cols) * rec.w
    local sh = (fh / rows) * rec.h
    if sw <= 1 or sh <= 1 then return false end
    local kx = dw / sw
    local ky = dh / sh
    local paint = nvgImagePattern(nvg, dx - sx * kx, dy - sy * ky, rec.w * kx, rec.h * ky, 0, rec.handle, alpha or 1.0)
    nvgBeginPath(nvg)
    nvgRect(nvg, dx, dy, dw, dh)
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
    return true
end

function ArcadeSiege.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    local scX, scY = w / AW, h / AH
    local function sx(ax) return x + ax * scX end
    local function sy(ay) return y + ay * scY end

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    UITheme.DrawImageFit(nvg, BG_TEX, x, y, w, h, 1.0, "cover")

    -- 1. 城堡物理刚体块（与物理箱体 1:1 严丝合缝贴合 + 旋转倾倒）
    for _, b in ipairs(S.blocks) do
        if b.alive then
            local bx, by = sx(b.x), sy(b.y)
            local bw, bh = b.w * scX, b.h * scY
            nvgSave(nvg)
            nvgTranslate(nvg, bx, by)
            if abs(b.ang) > 0.01 then nvgRotate(nvg, b.ang) end
            if b.tex == "block" then
                drawSubCellBox(nvg, BLOCK_TEX, 3, 2, b.cell, BLOCK_CELL_UV[b.cell], -bw * 0.5, -bh * 0.5, bw, bh, 1.0)
            else
                SpriteSheet.DrawGridIcon(nvg, SPR_TEX, b.cell, 3, 2, -bw * 0.54, -bh * 0.54, bw * 1.08, bh * 1.08)
            end
            -- 裂痕受损反馈
            if b.hp < b.maxHp * 0.85 then
                nvgBeginPath(nvg)
                nvgRect(nvg, -bw * 0.36, -bh * 0.5 - 5, bw * 0.72 * max(0, b.hp / b.maxHp), 3)
                nvgFillColor(nvg, nvgRGBA(255, 214, 72, 230))
                nvgFill(nvg)
            end
            nvgRestore(nvg)
        end
    end

    -- 2. 实木 Y 型弹弓与双股橡皮筋 + 待发小鸟
    local forkW, forkH = 26 * scX, 46 * scY
    drawSubCellBox(nvg, BLOCK_TEX, 3, 2, 6, BLOCK_CELL_UV[6],
        sx(SLING_BASE_X) - forkW * 0.5, sy(GROUND_Y) - forkH + 4, forkW, forkH, 1.0)

    local pullX, pullY = sx(SLING_X), sy(SLING_Y)
    if S.phase == "aim" then
        local aRad = rad(S.aimAngleDeg)
        local pullR = (8 + (S.aimPower - 45) * 0.35) * scX
        pullX = sx(SLING_X) - cos(aRad) * pullR
        pullY = sy(SLING_Y) + sin(aRad) * pullR

        -- 后橡皮筋
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, sx(SLING_X + 4), sy(SLING_Y))
        nvgLineTo(nvg, pullX, pullY)
        nvgStrokeWidth(nvg, 3.0)
        nvgStrokeColor(nvg, nvgRGBA(72, 38, 18, 240))
        nvgStroke(nvg)

        -- 抛物线虚线预瞄（实时反映玩家手调角度/力度）
        local sh = SHELL_TYPES[S.nextShellIdx] or SHELL_TYPES[1]
        local pvx, pvy = computeLaunchVel(S.aimAngleDeg, S.aimPower, sh.speed)
        for i = 1, 14 do
            local pt = i * 0.068
            local gx = SLING_X + pvx * pt
            local gy = SLING_Y + pvy * pt + 0.5 * GRAVITY * pt * pt
            if gy >= GROUND_Y or gx > AW then break end
            nvgBeginPath(nvg)
            nvgCircle(nvg, sx(gx), sy(gy), max(1.8, 3.3 - i * 0.12))
            nvgFillColor(nvg, nvgRGBA(255, 252, 232, floor(230 - i * 11)))
            nvgFill(nvg)
        end

        -- 炮弹小鸟
        SpriteSheet.DrawGridIcon(nvg, SPR_TEX, S.nextShellIdx, 3, 2, pullX - 13 * scX, pullY - 13 * scY, 26 * scX, 26 * scY)

        -- 前橡皮筋
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, sx(SLING_X - 5), sy(SLING_Y + 1))
        nvgLineTo(nvg, pullX, pullY)
        nvgStrokeWidth(nvg, 3.0)
        nvgStrokeColor(nvg, nvgRGBA(98, 52, 24, 250))
        nvgStroke(nvg)
    end

    -- 3. 飞行抛射物与尾迹
    for _, p in ipairs(S.projectiles) do
        for ti, tr in ipairs(p.trail) do
            nvgBeginPath(nvg)
            nvgCircle(nvg, sx(tr.x), sy(tr.y), 2.1)
            nvgFillColor(nvg, nvgRGBA(255, 248, 220, min(200, 60 + ti * 6)))
            nvgFill(nvg)
        end
        if p.alive then
            local bsz = 24 * scX
            SpriteSheet.DrawGridIcon(nvg, SPR_TEX, p.shellIdx, 3, 2, sx(p.x) - bsz * 0.5, sy(p.y) - bsz * 0.5, bsz, bsz)
        end
    end

    -- 4. 爆炸/火焰序列帧
    for _, vf in ipairs(S.vfxList) do
        local fi = max(0, min(15, floor((vf.t / vf.dur) * 15)))
        SpriteSheet.DrawAdditiveFrame(nvg, vf.kind == "fire" and VFX_FIRE or VFX_BURST, fi, 4, 4,
            sx(vf.x) - vf.sz * 0.5 * scX, sy(vf.y) - vf.sz * 0.5 * scY, vf.sz * scX, vf.sz * scY)
    end

    -- 5. 协调卡通木质/天蓝顶栏（0借用暗黑网游边框）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 8, y + 7, w - 16, 22, 11)
    nvgFillColor(nvg, nvgRGBA(36, 24, 14, 185))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(244, 198, 108, 215))
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 11)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(255, 242, 205, 255))
    nvgText(nvg, x + w * 0.5, y + 18,
        string.format("第%d/%d堡 · 仰角%d° · 战果%d分 · 剩%d目标",
            S.stage, TOTAL_STAGES, floor(S.aimAngleDeg + 0.5), floor(S.score + 0.5), countTargetsRemaining()), nil)

    -- 排队候发小鸟指示
    for q = 1, min(3, S.shellsLeft - (S.phase == "aim" and 1 or 0)) do
        local qi = ((S.nextShellIdx + q - 1) % 3) + 1
        SpriteSheet.DrawGridIcon(nvg, SPR_TEX, qi, 3, 2, x + 10 + (q - 1) * 18, y + h - 34, 17, 17)
    end

    -- 6. 跳字映射至真实屏幕坐标
    if S.floatPool then
        nvgSave(nvg)
        nvgTranslate(nvg, x, y)
        nvgScale(nvg, scX, scY)
        S.floatPool:Render(nvg)
        nvgRestore(nvg)
    end

    -- 7. 战报横幅
    if S.bannerT > 0 and S.bannerText ~= "" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + w * 0.14, y + 36, w * 0.72, 22, 10)
        nvgFillColor(nvg, nvgRGBA(48, 26, 12, 220))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.4)
        nvgStrokeColor(nvg, nvgRGBA(255, 212, 82, 235))
        nvgStroke(nvg)
        nvgFontSize(nvg, 11)
        nvgFillColor(nvg, nvgRGBA(255, 238, 152, 255))
        nvgText(nvg, x + w * 0.5, y + 47, S.bannerText, nil)
    end

    nvgRestore(nvg)
end

function ArcadeSiege.OnExit()
    if S.floatPool then S.floatPool:Clear() end
end

return ArcadeSiege
