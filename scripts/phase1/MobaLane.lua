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

function MobaLane.SkillBtnCenter(idx, x, y, w, h)
    local spacing = min(46, max(36, w * 0.13))
    local baseX = x + w - spacing * (4.5 - idx) - 8
    local by = y + h - 28
    local cr = (idx == 4) and 19 or 16
    return baseX, by, cr
end

local function spawnPop(wx, wy, val, style)
    if not S.floatPool then return end
    local px = max(S.view.x + 74, min(S.view.x + S.view.w - 78, wx + randF(-8, 8)))
    S.floatPool:Spawn(style or "normal", -floor(val), px, wy - 18, {
        height = (style == "crit") and 30 or 22,
        vy = -44,
        gravity = 70,
        duration = 0.78,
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
        Audio.Play("wb_mythic")
    else
        loadStage(S.stageIdx + 1)
        Audio.Play("wb_cash")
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
        Audio.Play(skillIdx >= 3 and "wb_bigdrop" or "wb_click")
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

    -- 警告圈存在时，点击左区走位闪避
    if S.warnT > 0 and wx < x + w * 0.44 then
        S.warnT = 0
        S.heroX = 0.15
        S.heroFrame = 2
        S.heroAnimT = 0.35
        S.dodgeMsgT = 1.0
        Audio.Play("wb_click")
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

local function drawMobaHud(nvg, x, y, w, t)
    -- 顶部蓝红记分牌徽章
    local cw, ch = min(w - 20, 248), 44
    local cx = x + (w - cw) * 0.5
    ManualUiChrome.DrawStretch(nvg, "moba_crest_top", cx, y + 2, cw, ch, 0.98)

    local def = STAGES[S.stageIdx] or STAGES[1]
    setFont(nvg, 11.5, { 118, 214, 255 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, cx + cw * 0.41, y + 19, tostring(S.blueKills), nil)

    setFont(nvg, 11.5, { 255, 112, 118 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, cx + cw * 0.59, y + 19, tostring(S.redKills), nil)

    setFont(nvg, 9.5, { 242, 236, 210 }, 245)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, x + w * 0.5, y + 36, string.format("%d/%d · %s", S.stageIdx, MAX_STAGES, def.name), nil)

    -- 关键目标雕花金框血条
    local focus = nil
    for _, e in ipairs(S.enemies) do
        if e.hp > 0 and e.isObj then focus = e; break end
    end
    if focus then
        local bw = min(w * 0.52, 186)
        local bx, by = x + (w - bw) * 0.5, y + 48
        local pct = max(0, min(1, focus.hp / max(1, focus.maxHp)))
        nvgBeginPath(nvg)
        nvgRect(nvg, bx + 10, by + 6, bw - 20, 8)
        nvgFillColor(nvg, nvgRGBA(12, 14, 24, 228))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, bx + 10, by + 6, max(4, (bw - 20) * pct), 8)
        nvgFillColor(nvg, (focus.kind == "dragon" and pct <= 0.36) and nvgRGBA(255, 206, 68, 250) or nvgRGBA(232, 68, 86, 245))
        nvgFill(nvg)
        ManualUiChrome.DrawStretch(nvg, "moba_bar_frame", bx, by, bw, 20, 0.98)
        setFont(nvg, 9, { 255, 244, 218 }, 245)
        nvgText(nvg, x + w * 0.5, by + 26, string.format("%s %d%%", focus.name, floor(pct * 100 + 0.5)), nil)
    end

    if S.stageIdx < MAX_STAGES and not S.dragonStolen then
        setFont(nvg, 8.8, { 255, 224, 138 }, 230)
        nvgText(nvg, x + w * 0.5, y + 76, "老板悬赏：抢下主宰加发双倍红包!", nil)
    end

    -- 连杀/抢龙翼徽横幅
    if S.bannerT > 0 and S.bannerTxt ~= "" then
        local bw, bh = min(w * 0.68, 218), 44
        local bx = x + (w - bw) * 0.5
        local by = y + 74
        local a = min(1, S.bannerT * 2)
        ManualUiChrome.DrawStretch(nvg, "moba_kill_banner", bx, by, bw, bh, a)
        setFont(nvg, 13, { 255, 232, 128 }, floor(255 * a))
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
    nvgFillColor(nvg, nvgRGBA(8, 12, 24, 48))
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
            nvgText(nvg, wx, wy + 20, "点左侧或突刺走位!", nil)
        end

        -- 敌方单位与塔/龙/水晶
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

                -- 头顶极简血条
                if not e.isObj then
                    local bbw = 46
                    local bbx, bby = ex - bbw * 0.5, ey - sz * 0.48
                    nvgBeginPath(nvg)
                    nvgRoundedRect(nvg, bbx, bby, bbw, 5, 2.5)
                    nvgFillColor(nvg, nvgRGBA(10, 12, 18, 220))
                    nvgFill(nvg)
                    nvgBeginPath(nvg)
                    nvgRoundedRect(nvg, bbx + 1, bby + 1, max(2, (bbw - 2) * (e.hp / e.maxHp)), 3, 1.5)
                    nvgFillColor(nvg, nvgRGBA(246, 86, 98, 245))
                    nvgFill(nvg)
                end
            end
        end

        -- 我方蓝白双枪刺客序列帧
        local hx = x + w * S.heroX
        local hy = y + h * 0.62
        local hsz = 96
        SpriteSheet.DrawFrame(nvg, HERO_SPR, S.heroFrame or 0, 2, 2, hx - hsz * 0.5, hy - hsz * 0.55, hsz, hsz)
        if S.dragonBuff then
            setFont(nvg, 9.5, { 255, 220, 96 }, 245)
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgText(nvg, hx, hy - hsz * 0.56, "主宰先锋加持!", nil)
        end
        if S.dodgeMsgT > 0 then
            setFont(nvg, 11, { 112, 238, 255 }, floor(255 * min(1, S.dodgeMsgT)))
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgText(nvg, hx, hy - hsz * 0.66, "走位躲伤!", nil)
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
        -- 左下我方雕花红血球 + 右下 4 技能圆环键
        ManualUiChrome.DrawOrb(nvg, "dnf_orb_hp", x + 24, y + h - 24, 34, S.hp / max(1, S.maxHp),
            { 82, 224, 148 }, { 24, 130, 82 }, tostring(floor(S.hp)), 9)

        for i, sk in ipairs(SKILLS) do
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
                subFontSize = 9,
            })
        end
    end

    nvgRestore(nvg)
end

return MobaLane
