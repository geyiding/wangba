-- ============================================================================
-- MobaLane: 《农药峡谷》3 段式 MOBA 推进长循环（中路推塔 -> 河道抢龙 -> 高地拆水晶）
--   * 真透明英雄/敌军/防御塔/主宰/水晶序列帧 + 雕花蓝金赛博 HUD + 4 技能冷却球
--   * 塔前红圈闪避反击 + 龙坑 30% 血量「惩击」抢龙翻盘 + 五连绝世高光条幅
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local ManualUiChrome = require("ui/ManualUiChrome")
local Audio = require("core/AudioService")

local MobaLane = {}

local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi

local BG_MOBA    = "Textures/ui_hd/pc/scene_boost.png"
local HERO_SPR   = "Textures/ui_hd/pc/manual/moba_hero_sheet.png"
local ENEMY_SPR  = "Textures/ui_hd/pc/manual/moba_enemies_sheet.png"
local SKILLS_SPR = "Textures/ui_hd/pc/manual/moba_skills_sheet.png"
local VFX_SLASH  = "Textures/ui_hd/pc/vfx/vfx_slash.png"
local VFX_FIRE   = "Textures/ui_hd/pc/vfx/vfx_fire.png"
local VFX_BURST  = "Textures/ui_hd/pc/vfx/vfx_burst.png"

local STAGE_EN_COST = 2
local MAX_STAGES = 4

local STAGES = {
    { idx = 1, name = "中路推一塔", yieldMul = 0.65, tierBonus = 0 },
    { idx = 2, name = "河道争暴君", yieldMul = 0.80, tierBonus = 0 },
    { idx = 3, name = "龙坑抢主宰", yieldMul = 0.96, tierBonus = 1 },
    { idx = 4, name = "高地拆水晶", yieldMul = 1.22, tierBonus = 1 },
}

local SKILLS = {
    { key = "1", name = "突刺", cd = 1.6, dmg = 260, aoe = false, dash = true,  stun = 0,   frame = 2, vfx = VFX_SLASH, ring = "moba_skill_ring" },
    { key = "2", name = "冰控", cd = 3.6, dmg = 340, aoe = true,  dash = false, stun = 1.8, frame = 1, vfx = VFX_FIRE,  ring = "moba_skill_ring" },
    { key = "3", name = "绝杀", cd = 6.0, dmg = 780, aoe = true,  dash = false, stun = 0.6, frame = 3, vfx = VFX_BURST, ring = "moba_skill_ring" },
    { key = "F", name = "惩击", cd = 6.8, dmg = 920, aoe = false, smite = true,             frame = 1, vfx = VFX_BURST, ring = "moba_ult_ring" },
}
MobaLane.SKILLS = SKILLS

local KILL_STREAKS = { "第一滴血!", "双杀!", "三连决胜!", "四连超凡!", "五连绝世!" }

local S = {
    phase = "fight", -- fight | victory
    stageIdx = 1,
    blueKills = 3,
    redKills = 2,
    streak = 0,
    matchSec = 480,
    bannerTxt = "",
    bannerT = 0,
    hp = 100,
    maxHp = 100,
    heroX = 0.28,
    heroFrame = 0,
    heroAnimT = 0,
    dragonBuff = false,
    dragonStolen = false,
    warnT = 0,
    warnCooldown = 4.0,
    dodgeMsgT = 0,
    cds = { 0, 0, 0, 0 },
    enemies = {},
    vfxList = {},
    shakeT = 0,
    floatPool = nil,
    onSettle = nil,
    onRefresh = nil,
    rng = nil,
    canAffordFn = nil,
    view = { x = 0, y = 0, w = 320, h = 264 },
}

local function randF(lo, hi)
    local r = (S.rng and S.rng.rand) and S.rng:rand() or math.random()
    return lo + (hi - lo) * r
end

local function makeEnemy(kind, name, hp, rx, ry, isObj)
    return {
        kind = kind,
        name = name,
        hp = hp,
        maxHp = hp,
        rx = rx,
        ry = ry,
        isObj = isObj == true,
        hitT = 0,
        stunT = 0,
        atkT = 0,
    }
end

local function loadStage(idx)
    S.stageIdx = idx
    S.phase = "fight"
    S.heroX = 0.26
    S.heroFrame = 0
    S.warnT = 0
    S.warnCooldown = 3.2
    S.enemies = {}
    if idx == 1 then
        S.enemies[#S.enemies + 1] = makeEnemy("minion", "近战兵", 760, 0.54, 0.56, false)
        S.enemies[#S.enemies + 1] = makeEnemy("hero",   "影刃刺客", 1380, 0.66, 0.49, false)
        S.enemies[#S.enemies + 1] = makeEnemy("tower",  "中路一塔", 2450, 0.80, 0.44, true)
    elseif idx == 2 then
        S.enemies[#S.enemies + 1] = makeEnemy("hero",   "红方射手", 1350, 0.54, 0.57, false)
        S.enemies[#S.enemies + 1] = makeEnemy("hero",   "红方辅助", 1250, 0.66, 0.62, false)
        S.enemies[#S.enemies + 1] = makeEnemy("tyrant", "暗影暴君", 2850, 0.76, 0.44, true)
    elseif idx == 3 then
        S.enemies[#S.enemies + 1] = makeEnemy("hero",   "红方打野", 1480, 0.54, 0.57, false)
        S.enemies[#S.enemies + 1] = makeEnemy("hero",   "红方中单", 1380, 0.66, 0.62, false)
        S.enemies[#S.enemies + 1] = makeEnemy("dragon", "暗影主宰", 3650, 0.76, 0.44, true)
    else
        S.enemies[#S.enemies + 1] = makeEnemy("minion", "超级兵", 1180, 0.54, 0.56, false)
        S.enemies[#S.enemies + 1] = makeEnemy("hero",   "守家刺客", 1620, 0.66, 0.54, false)
        S.enemies[#S.enemies + 1] = makeEnemy("crystal","敌方水晶", 4600, 0.80, 0.43, true)
    end
end

function MobaLane.Reset()
    S.stageIdx = 1
    S.blueKills = 3
    S.redKills = 2
    S.streak = 0
    S.matchSec = 480
    S.bannerTxt = ""
    S.bannerT = 0
    S.hp = 100
    S.maxHp = 100
    S.dragonBuff = false
    S.dragonStolen = false
    S.cds = { 0, 0, 0, 0 }
    S.vfxList = {}
    S.shakeT = 0
    S.dodgeMsgT = 0
    S.floatPool = NumberFont.CreateFloatPool(24)
    loadStage(1)
end

function MobaLane.SetCallbacks(onStepSettle, onRefresh, rng, canAffordFn)
    S.onSettle = onStepSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAffordFn = canAffordFn
end

function MobaLane.GetState()
    return S
end

function MobaLane.AttackBtnCenter(x, y, w, h)
    return x + w - 28, y + h - 28, 22
end

function MobaLane.RecallBtnCenter(x, y, w, h)
    return x + 80, y + h - 22, 13
end

function MobaLane.SkillBtnCenter(idx, x, y, w, h)
    if idx == 4 then
        return x + 112, y + h - 22, 14
    end
    local ax, ay = MobaLane.AttackBtnCenter(x, y, w, h)
    local R = 54
    local angles = { pi * 0.98, pi * 0.74, pi * 0.50 }
    local a = angles[idx] or angles[1]
    return ax + cos(a) * R, ay - sin(a) * R, 15
end

local function spawnPop(wx, wy, val, style)
    if not S.floatPool then return end
    local px = max(S.view.x + 74, min(S.view.x + S.view.w - 78, wx + randF(-8, 8)))
    S.floatPool:Spawn(style or "normal", -floor(val), px, wy - 16, {
        height = (style == "crit") and 21 or 16,
        vy = -42,
        gravity = 70,
        duration = 0.74,
    })
end

local function triggerKill(e)
    if e.kind == "hero" or e.kind == "tyrant" or e.kind == "dragon" or e.kind == "crystal" then
        S.blueKills = S.blueKills + 1
        S.streak = min(#KILL_STREAKS, S.streak + 1)
        S.bannerTxt = (e.kind == "dragon" and S.dragonStolen) and "老板狂喜加赏!! 抢龙成功!" or (KILL_STREAKS[S.streak] or "五连绝世!")
        S.bannerT = 2.1
        if e.kind == "dragon" and S.dragonStolen and S.onSettle then
            S.onSettle({
                chargeEn = 0,
                forceTier = "gold",
                yieldMul = 0.45,
                fxX = e.rx or 0.72,
                fxY = e.ry or 0.45,
                fxLabel = "抢龙加赏",
            })
        end
    end
end

local function finishStage()
    local def = STAGES[S.stageIdx] or STAGES[1]
    local isFinal = (S.stageIdx >= MAX_STAGES)
    if S.onSettle then
        S.onSettle({
            chargeEn = STAGE_EN_COST,
            yieldMul = def.yieldMul,
            tierBonus = (def.tierBonus or 0) + (isFinal and S.dragonStolen and 1 or 0),
            advanceBoostOrder = isFinal,
            fxX = 0.74,
            fxY = 0.45,
            isRoundEnd = isFinal,
        })
    end
    if isFinal then
        S.phase = "victory"
        Audio.Play("sfx_victory")
    else
        loadStage(S.stageIdx + 1)
        Audio.Play("sfx_glass_break")
    end
    if S.onRefresh then S.onRefresh() end
end

local function checkStageClear()
    for _, e in ipairs(S.enemies) do
        if e.hp > 0 then return false end
    end
    finishStage()
    return true
end

function MobaLane.CastSkill(skillIdx, targetEnemyIdx)
    if S.phase == "victory" then
        if S.canAffordFn and not S.canAffordFn(STAGE_EN_COST, true) then return false end
        MobaLane.Reset()
        if S.onRefresh then S.onRefresh() end
        return true
    end
    local sk = SKILLS[skillIdx]
    if not sk then return false end
    if (S.cds[skillIdx] or 0) > 0 then return false end
    if S.canAffordFn and not S.canAffordFn(1) then return false end

    S.cds[skillIdx] = sk.cd
    S.heroFrame = sk.frame or 1
    S.heroAnimT = 0.34
    if sk.dash then
        S.heroX = (S.warnT > 0) and 0.16 or 0.42
        if S.warnT > 0 then
            S.warnT = 0
            S.dodgeMsgT = 1.0
        end
    else
        S.heroX = 0.38
    end

    local mul = S.dragonBuff and 1.45 or 1.0
    local hits = 0
    local firstAlive = nil
    for i, e in ipairs(S.enemies) do
        if e.hp > 0 and not firstAlive then firstAlive = i end
    end
    local focusIdx = (targetEnemyIdx and S.enemies[targetEnemyIdx] and S.enemies[targetEnemyIdx].hp > 0)
        and targetEnemyIdx or firstAlive
    -- Smite prioritizes objective (dragon/tower/crystal)
    if sk.smite then
        for i, e in ipairs(S.enemies) do
            if e.hp > 0 and e.isObj then focusIdx = i; break end
        end
    end

    for i, e in ipairs(S.enemies) do
        if e.hp > 0 and (sk.aoe or i == focusIdx) then
            local dmg = floor(sk.dmg * mul * randF(0.92, 1.14))
            local isCrit = (skillIdx >= 3) or (S.dragonBuff and i == focusIdx)
            if sk.smite and e.kind == "dragon" and e.hp <= e.maxHp * 0.36 then
                dmg = e.hp + 200
                S.dragonBuff = true
                S.dragonStolen = true
                S.bannerTxt = "老板狂喜加赏!! 抢龙成功!"
                S.bannerT = 2.5
                isCrit = true
            end
            e.hp = max(0, e.hp - dmg)
            e.hitT = 0.24
            if (sk.stun or 0) > 0 and not e.isObj then e.stunT = max(e.stunT, sk.stun) end
            local sx = S.view.x + S.view.w * e.rx
            local sy = S.view.y + S.view.h * e.ry
            spawnPop(sx + (hits % 2 == 0 and -10 or 10), sy - hits * 11, dmg, isCrit and "crit" or "normal")
            S.vfxList[#S.vfxList + 1] = {
                sheet = sk.vfx,
                x = sx,
                y = sy - 6,
                t = 0,
                dur = 0.34,
                sz = (skillIdx >= 3) and 98 or 72,
            }
            if e.hp <= 0 then triggerKill(e) end
            hits = hits + 1
        end
    end

    if hits > 0 then
        S.shakeT = (skillIdx >= 3) and 0.24 or 0.12
        Audio.Play(skillIdx >= 3 and "sfx_magic_cast" or "sfx_sword_swing")
        checkStageClear()
        if S.onRefresh then S.onRefresh() end
    end
    return hits > 0
end

function MobaLane.PrimaryAction()
    if S.phase == "victory" then
        return MobaLane.CastSkill(1)
    end
    -- Smart Smite when dragon/crystal is in kill range!
    for _, e in ipairs(S.enemies) do
        if e.hp > 0 and e.kind == "dragon" and e.hp <= e.maxHp * 0.35 and (S.cds[4] or 0) <= 0 then
            return MobaLane.CastSkill(4)
        end
    end
    for _, i in ipairs({ 3, 2, 1, 4 }) do
        if (S.cds[i] or 0) <= 0 then
            return MobaLane.CastSkill(i)
        end
    end
    return false
end

function MobaLane.TapCanvas(wx, wy, x, y, w, h)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    if S.phase == "victory" then
        return MobaLane.PrimaryAction()
    end

    -- 4 个技能圆形按键命中
    for i = 1, 4 do
        local cx, cy, cr = MobaLane.SkillBtnCenter(i, x, y, w, h)
        local dx, dy = wx - cx, wy - cy
        if dx * dx + dy * dy <= (cr + 8) * (cr + 8) then
            return MobaLane.CastSkill(i)
        end
    end

    -- 右下普攻大剑键命中
    local ax, ay, ar = MobaLane.AttackBtnCenter(x, y, w, h)
    if (wx - ax) * (wx - ax) + (wy - ay) * (wy - ay) <= (ar + 8) * (ar + 8) then
        return MobaLane.PrimaryAction()
    end

    -- 左下「回城/闪避」小键命中
    local rx, ry, rr = MobaLane.RecallBtnCenter(x, y, w, h)
    if (wx - rx) * (wx - rx) + (wy - ry) * (wy - ry) <= (rr + 8) * (rr + 8) then
        if S.warnT > 0 then
            S.warnT = 0
            S.heroX = 0.15
            S.dodgeMsgT = 1.0
        else
            S.hp = min(S.maxHp, S.hp + 6)
            S.dodgeMsgT = 0.9
        end
        Audio.Play("sfx_magic_cast", 0.72)
        return true
    end

    -- 警告圈存在时，点击左区走位闪避
    if S.warnT > 0 and wx < x + w * 0.44 then
        S.warnT = 0
        S.heroX = 0.15
        S.heroFrame = 2
        S.heroAnimT = 0.35
        S.dodgeMsgT = 1.0
        Audio.Play("sfx_dash")
        return true
    end

    -- 点具体敌人集火释放可用普攻/技能
    for idx, e in ipairs(S.enemies) do
        if e.hp > 0 then
            local ex, ey = x + w * e.rx, y + h * e.ry
            if abs(wx - ex) < 42 and abs(wy - ey) < 48 then
                for _, si in ipairs({ 1, 2, 3, 4 }) do
                    if (S.cds[si] or 0) <= 0 then
                        return MobaLane.CastSkill(si, idx)
                    end
                end
            end
        end
    end
    return MobaLane.PrimaryAction()
end

function MobaLane.OnExit()
    if S.phase == "fight" and (S.stageIdx > 1 or S.streak > 0) and S.onSettle then
        S.onSettle({ chargeEn = 0, yieldMul = 0.42, silent = true })
    end
end

function MobaLane.GetHudStatus()
    local def = STAGES[S.stageIdx] or STAGES[1]
    if S.phase == "victory" then
        return "水晶已爆 · MVP完胜", "再开一局", "gold"
    end
    for _, e in ipairs(S.enemies) do
        if e.hp > 0 and e.kind == "dragon" and e.hp <= e.maxHp * 0.35 and (S.cds[4] or 0) <= 0 then
            return def.name .. " · 惩击抢龙!", "惩击抢龙", "gold"
        end
    end
    if (S.cds[3] or 0) <= 0 then
        return def.name .. (S.dragonBuff and " · 龙Buff" or ""), "开大爆发", "gold"
    end
    return def.name .. (S.dragonBuff and " · 龙Buff" or ""), "突刺输出", "gold"
end

function MobaLane.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.phase ~= "victory" then
        S.matchSec = (S.matchSec or 480) + step * 3
    end
    if S.shakeT > 0 then S.shakeT = max(0, S.shakeT - step) end
    if S.bannerT > 0 then S.bannerT = max(0, S.bannerT - step) end
    if S.dodgeMsgT > 0 then S.dodgeMsgT = max(0, S.dodgeMsgT - step) end

    for i = 1, 4 do
        if (S.cds[i] or 0) > 0 then S.cds[i] = max(0, S.cds[i] - step) end
    end
    if S.heroAnimT > 0 then
        S.heroAnimT = max(0, S.heroAnimT - step)
        if S.heroAnimT <= 0 then
            S.heroFrame = 0
            S.heroX = 0.28
        end
    end

    if S.phase == "fight" then
        S.warnCooldown = S.warnCooldown - step
        if S.warnCooldown <= 0 then
            S.warnCooldown = 4.6
            S.warnT = 1.45
        end
        if S.warnT > 0 then
            S.warnT = S.warnT - step
            if S.warnT <= 0 then
                S.hp = max(18, S.hp - 12)
            end
        end
        for _, e in ipairs(S.enemies) do
            if e.hitT > 0 then e.hitT = max(0, e.hitT - step) end
            if e.stunT > 0 then e.stunT = max(0, e.stunT - step) end
        end
    end

    for i = #S.vfxList, 1, -1 do
        local vf = S.vfxList[i]
        vf.t = vf.t + step
        if vf.t >= vf.dur then table.remove(S.vfxList, i) end
    end
    if S.floatPool then S.floatPool:Update(step) end
end

local function setFont(nvg, sz, col, a)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, sz)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], a or 255))
end

local function drawMobaUnitBar(nvg, cx, cy, bw, ratio, isAlly, showMana, levelNum, highlightGold)
    local pct = max(0, min(1, ratio or 0))
    local bh = isAlly and 5.5 or 5.0
    local bx = cx - bw * 0.5
    local by = cy - bh * 0.5
    nvgBeginPath(nvg)
    nvgRect(nvg, bx - 1, by - 1, bw + 2, bh + (showMana and 4.5 or 2))
    nvgFillColor(nvg, nvgRGBA(10, 14, 22, 225))
    nvgFill(nvg)

    local fgCol = isAlly and { 72, 232, 112 } or (highlightGold and { 255, 206, 68 } or { 238, 62, 76 })
    if pct > 0 then
        nvgBeginPath(nvg)
        nvgRect(nvg, bx, by, max(3, bw * pct), bh)
        nvgFillColor(nvg, nvgRGBA(fgCol[1], fgCol[2], fgCol[3], 250))
        nvgFill(nvg)
    end
    for seg = 1, 3 do
        local sx = bx + bw * (seg / 4)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, sx, by)
        nvgLineTo(nvg, sx, by + bh)
        nvgStrokeWidth(nvg, 0.9)
        nvgStrokeColor(nvg, nvgRGBA(10, 14, 22, 185))
        nvgStroke(nvg)
    end
    if showMana then
        nvgBeginPath(nvg)
        nvgRect(nvg, bx, by + bh + 1, bw, 2)
        nvgFillColor(nvg, nvgRGBA(68, 178, 255, 235))
        nvgFill(nvg)
    end
    if levelNum then
        local lx, ly = bx - 6, by + bh * 0.5 + 1
        nvgBeginPath(nvg)
        nvgCircle(nvg, lx, ly, 6.5)
        nvgFillColor(nvg, nvgRGBA(18, 28, 46, 240))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(246, 204, 96, 240))
        nvgStroke(nvg)
        setFont(nvg, 7.2, { 255, 242, 198 }, 255)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, lx, ly, tostring(levelNum), nil)
    end
end

local function drawMobaHud(nvg, x, y, w, t)
    -- 1. 左上角正方形 3 路峡谷战术小地图（实时红蓝双方点与龙坑坐标）
    local mmSz = 54
    local mmX, mmY = x + 6, y + 6
    ManualUiChrome.DrawContain(nvg, "moba_minimap_bg", mmX, mmY, mmSz, mmSz, 0.96)
    local hU = 0.24 + ((S.stageIdx or 1) - 1) * 0.16
    nvgBeginPath(nvg)
    nvgCircle(nvg, mmX + mmSz * hU, mmY + mmSz * (1.0 - hU), 3.4)
    nvgFillColor(nvg, nvgRGBA(72, 224, 255, 255))
    nvgFill(nvg)
    for idx, e in ipairs(S.enemies or {}) do
        if e.hp > 0 and idx <= 2 then
            nvgBeginPath(nvg)
            nvgCircle(nvg, mmX + mmSz * (0.64 + idx * 0.08), mmY + mmSz * (0.34 - idx * 0.06), 2.5)
            nvgFillColor(nvg, nvgRGBA(255, 76, 86, 245))
            nvgFill(nvg)
        end
    end
    if S.stageIdx == 2 or S.stageIdx == 3 then
        local dp = 2.6 + 0.8 * sin(t * 7)
        nvgBeginPath(nvg)
        nvgCircle(nvg, mmX + mmSz * 0.36, mmY + mmSz * 0.34, dp)
        nvgFillColor(nvg, nvgRGBA(255, 212, 68, 245))
        nvgFill(nvg)
    end

    -- 2. 顶部蓝红 KDA 记分牌 + 对局时间（避让左上角小地图）
    local leftPad = mmX + mmSz + 4
    local rightW = max(168, x + w - leftPad - 6)
    local cw = min(rightW, 214)
    local ch = 42
    local cx = leftPad + (rightW - cw) * 0.5
    ManualUiChrome.DrawStretch(nvg, "moba_crest_top", cx, y + 3, cw, ch, 0.98)

    local def = STAGES[S.stageIdx] or STAGES[1]
    local sec = floor(S.matchSec or 480)
    local tStr = string.format("%02d:%02d", floor(sec / 60), sec % 60)

    setFont(nvg, 11, { 118, 214, 255 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, cx + cw * 0.36, y + 21, tostring(S.blueKills), nil)

    setFont(nvg, 11, { 255, 112, 118 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, cx + cw * 0.64, y + 21, tostring(S.redKills), nil)

    setFont(nvg, 8.6, { 242, 236, 210 }, 245)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, cx + cw * 0.5, y + 34, string.format("%s · %s", tStr, def.name), nil)

    -- 3. 目标单位血条（居中于右半区，不挡左上小地图）
    local focus = nil
    for _, e in ipairs(S.enemies) do
        if e.hp > 0 and e.isObj then focus = e; break end
    end
    if focus then
        local bw = min(rightW - 12, 166)
        local bx, by = leftPad + (rightW - bw) * 0.5, y + 46
        local pct = max(0, min(1, focus.hp / max(1, focus.maxHp)))
        nvgBeginPath(nvg)
        nvgRect(nvg, bx + 10, by + 6, bw - 20, 7)
        nvgFillColor(nvg, nvgRGBA(12, 14, 24, 228))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, bx + 10, by + 6, max(4, (bw - 20) * pct), 7)
        nvgFillColor(nvg, (focus.kind == "dragon" and pct <= 0.36) and nvgRGBA(255, 206, 68, 250) or nvgRGBA(232, 68, 86, 245))
        nvgFill(nvg)
        ManualUiChrome.DrawStretch(nvg, "moba_bar_frame", bx, by, bw, 19, 0.98)
        setFont(nvg, 8.8, { 255, 244, 218 }, 245)
        nvgText(nvg, bx + bw * 0.5, by + 24, string.format("%s %d%%", focus.name, floor(pct * 100 + 0.5)), nil)
    end

    -- 4. 连杀/抢龙翼徽横幅
    if S.bannerT > 0 and S.bannerTxt ~= "" then
        local bw, bh = min(w * 0.64, 208), 42
        local bx = x + (w - bw) * 0.5
        local by = y + 78
        local a = min(1, S.bannerT * 2)
        ManualUiChrome.DrawStretch(nvg, "moba_kill_banner", bx, by, bw, bh, a)
        setFont(nvg, 12.5, { 255, 232, 128 }, floor(255 * a))
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, x + w * 0.5, by + bh * 0.48, S.bannerTxt, nil)
    end
end

function MobaLane.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    local sx = (S.shakeT > 0) and sin(t * 72) * 5 * (S.shakeT / 0.24) or 0
    local sy = (S.shakeT > 0) and cos(t * 58) * 3 * (S.shakeT / 0.24) or 0
    nvgTranslate(nvg, sx, sy)

    UITheme.DrawImageFit(nvg, BG_MOBA, x, y, w, h, 1.0, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(8, 12, 24, 42))
    nvgFill(nvg)

    if S.phase == "fight" then
        -- 塔/大龙红圈危险预警
        if S.warnT > 0 then
            local wx, wy = x + w * S.heroX, y + h * 0.68
            nvgBeginPath(nvg)
            nvgEllipse(nvg, wx, wy, 42, 15)
            nvgFillColor(nvg, nvgRGBA(230, 42, 62, 92))
            nvgFill(nvg)
            setFont(nvg, 10, { 255, 224, 224 }, 255)
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgText(nvg, wx, wy + 20, "走位或回城躲圈!", nil)
        end

        -- 敌方单位与塔/龙/水晶（统一分段红血条）
        for _, e in ipairs(S.enemies) do
            if e.hp > 0 then
                local ex = x + w * e.rx + (e.hitT > 0 and sin(t * 56) * 4 or 0)
                local ey = y + h * e.ry
                local idx1 = 1
                local sz = 82
                if e.kind == "hero" then
                    idx1 = (e.hitT > 0) and 3 or 2
                    sz = 92
                elseif e.kind == "tyrant" then
                    idx1 = 4; sz = 114
                elseif e.kind == "dragon" then
                    idx1 = 4; sz = 128
                elseif e.kind == "tower" then
                    idx1 = 5; sz = 114
                elseif e.kind == "crystal" then
                    idx1 = 6; sz = 124
                end
                SpriteSheet.DrawGridIcon(nvg, ENEMY_SPR, idx1, 3, 2, ex - sz * 0.5, ey - sz * 0.56, sz, sz)

                local smiteHot = (e.kind == "dragon" and (e.hp / max(1, e.maxHp)) <= 0.36)
                drawMobaUnitBar(nvg, ex, ey - sz * 0.52, e.isObj and 60 or 44, e.hp / max(1, e.maxHp), false, false, nil, smiteHot)
            end
        end

        -- 我方蓝白双枪刺客序列帧 + 头顶分段亮绿血条/蓝条/12级圆标
        local hx = x + w * S.heroX
        local hy = y + h * 0.62
        local hsz = 96
        SpriteSheet.DrawFrame(nvg, HERO_SPR, S.heroFrame or 0, 2, 2, hx - hsz * 0.5, hy - hsz * 0.55, hsz, hsz)
        drawMobaUnitBar(nvg, hx + 4, hy - hsz * 0.53, 52, S.hp / max(1, S.maxHp), true, true, 12, false)
        if S.dragonBuff then
            setFont(nvg, 9.2, { 255, 220, 96 }, 245)
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgText(nvg, hx, hy - hsz * 0.66, "主宰先锋!", nil)
        end
        if S.dodgeMsgT > 0 then
            setFont(nvg, 10.5, { 112, 238, 255 }, floor(255 * min(1, S.dodgeMsgT)))
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgText(nvg, hx, hy - hsz * 0.72, "走位躲伤!", nil)
        end
    else
        -- 水晶爆炸与 VICTORY MVP 雕花结算框
        local bw, bh = min(w * 0.82, 260), 132
        local cx, cy = x + w * 0.5, y + h * 0.52
        ManualUiChrome.DrawNineSlice(nvg, "moba_panel", cx - bw * 0.5, cy - bh * 0.5, bw, bh)
        setFont(nvg, 16, { 255, 222, 92 }, 255)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, cx, cy - 26, "VICTORY · 水晶已破!", nil)
        setFont(nvg, 11, { 196, 226, 255 }, 245)
        nvgText(nvg, cx, cy + 2, string.format("战绩 %d 杀 · %s", S.blueKills, S.dragonStolen and "惩击抢龙MVP" or "全场MVP"), nil)
        setFont(nvg, 10.5, { 255, 234, 148 }, 235)
        nvgText(nvg, cx, cy + 30, "点屏幕或下方开启下一把", nil)
    end

    for _, vf in ipairs(S.vfxList) do
        local fi = floor((vf.t / vf.dur) * 15)
        SpriteSheet.DrawAdditiveFrame(nvg, vf.sheet, fi, 4, 4, vf.x - vf.sz * 0.5, vf.y - vf.sz * 0.5, vf.sz, vf.sz)
    end

    if S.floatPool then S.floatPool:Render(nvg) end

    drawMobaHud(nvg, x, y, w, t)

    if S.phase == "fight" then
        -- 左下 MOBA 半透方向轮盘 + 「回城」「惩击」召唤师技能小键
        ManualUiChrome.DrawContain(nvg, "moba_joystick_pad", x + 10, y + h - 62, 54, 54, 0.86)

        local rx, ry, rr = MobaLane.RecallBtnCenter(x, y, w, h)
        local rd = rr * 2 + 2
        ManualUiChrome.DrawContain(nvg, "moba_skill_ring", rx - rd * 0.5, ry - rd * 0.5, rd, rd, 0.92)
        setFont(nvg, 8.2, { 196, 236, 255 }, 250)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, rx, ry, "回城", nil)

        local sx4, sy4, sr4 = MobaLane.SkillBtnCenter(4, x, y, w, h)
        local d4 = sr4 * 2 + 4
        local ready4 = (S.cds[4] or 0) <= 0
        ManualUiChrome.DrawSkillMedallion(nvg, {
            frameType = "circle",
            frameKey = "moba_ult_ring",
            iconSheet = SKILLS_SPR,
            iconIdx = 4,
            cols = 2,
            rows = 2,
            x = sx4 - d4 * 0.5,
            y = sy4 - d4 * 0.5,
            w = d4,
            h = d4,
            iconPad = d4 * 0.16,
            ready = ready4,
            subText = ready4 and SKILLS[4].name or string.format("%.1f", S.cds[4]),
            subCol = ready4 and { 255, 240, 178 } or { 225, 232, 245 },
            subFontSize = 8.4,
        })

        -- 右下 MOBA 大普攻金剑 + 弧形三技能轮盘
        local ax, ay, ar = MobaLane.AttackBtnCenter(x, y, w, h)
        ManualUiChrome.DrawContain(nvg, "moba_attack_btn", ax - ar, ay - ar, ar * 2, ar * 2, 0.98)

        for i = 1, 3 do
            local sk = SKILLS[i]
            local cx, cy, cr = MobaLane.SkillBtnCenter(i, x, y, w, h)
            local ready = (S.cds[i] or 0) <= 0
            local d = cr * 2 + 4
            ManualUiChrome.DrawSkillMedallion(nvg, {
                frameType = "circle",
                frameKey = sk.ring,
                iconSheet = SKILLS_SPR,
                iconIdx = i,
                cols = 2,
                rows = 2,
                x = cx - d * 0.5,
                y = cy - d * 0.5,
                w = d,
                h = d,
                iconPad = d * 0.16,
                ready = ready,
                subText = ready and sk.name or string.format("%.1f", S.cds[i]),
                subCol = ready and { 255, 246, 218 } or { 225, 232, 245 },
                subFontSize = 8.5,
            })
        end
    end

    nvgRestore(nvg)
end

return MobaLane
