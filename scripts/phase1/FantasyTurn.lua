-- ============================================================================
-- FantasyTurn: 《梦幻东游》2.5D 回合制捉鬼 + 长安雕花鉴宝出无级别
--   * Stage 1-2：经典斜角对阵（剑侠客 + 龙宫法师 + 变异瑞兽 vs 灯笼鬼/千年鬼王）
--   * 4 枚仙侠雕花指令槽（横扫千军 3连击 / 龙卷雨击 / 宝宝连击 / 晶清全队回血）
--   * Stage 3：切景「长安鉴宝坛」，4 件未鉴定神兵点开爆出 150 无级别 + 黄金成就横幅
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local ManualUiChrome = require("ui/ManualUiChrome")
local Audio = require("core/AudioService")

local FantasyTurn = {}

local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi

local BG_BATTLE  = "Textures/ui_hd/pc/scene_account.png"
local BG_FORGE   = "Textures/ui_hd/pc/scene_account_forge.png"
local PARTY_SPR  = "Textures/ui_hd/pc/manual/mhxy_party_sheet.png"
local MOBS_SPR   = "Textures/ui_hd/pc/manual/mhxy_mobs_sheet.png"
local LOOT_SPR   = "Textures/ui_hd/pc/manual/mhxy_loot_sheet.png"
local SKILLS_SPR = "Textures/ui_hd/pc/manual/mhxy_skills_sheet.png"
local VFX_SLASH  = "Textures/ui_hd/pc/vfx/vfx_slash.png"
local VFX_FIRE   = "Textures/ui_hd/pc/vfx/vfx_fire.png"
local VFX_BURST  = "Textures/ui_hd/pc/vfx/vfx_burst.png"

local STEP_EN_COST = 2
local UNSEAL_CATALOG = {
    { iconIdx = 2, name = "150无级别刃", tier = "red",    col = { 255, 84, 96 },   w = 6  },
    { iconIdx = 3, name = "翡翠晶清链", tier = "gold",   col = { 255, 208, 76 },  w = 14 },
    { iconIdx = 6, name = "变异神兽珠", tier = "purple", col = { 212, 128, 255 }, w = 22 },
    { iconIdx = 5, name = "高阶魔兽诀", tier = "blue",   col = { 96, 198, 255 },  w = 30 },
    { iconIdx = 4, name = "五宝藏宝图", tier = "gray",   col = { 216, 224, 236 }, w = 28 },
}

local COMMANDS = {
    { key = "sweep",  name = "横扫", cd = 1.6, hits = 3, dmg = 260, aoe = false, heroIdx = 2, vfx = VFX_SLASH },
    { key = "dragon", name = "龙卷", cd = 2.8, hits = 1, dmg = 420, aoe = true,  heroIdx = 4, vfx = VFX_BURST },
    { key = "pet",    name = "连击", cd = 1.2, hits = 2, dmg = 240, aoe = false, heroIdx = 6, vfx = VFX_SLASH },
    { key = "heal",   name = "晶清", cd = 4.5, hits = 1, heal = 26, aoe = true,  heroIdx = 4, vfx = VFX_FIRE  },
}
FantasyTurn.COMMANDS = COMMANDS

local ALLIES = {
    { name = "剑侠客", rx = 0.68, ry = 0.44, idle = 1, atk = 2 },
    { name = "龙宫娘", rx = 0.78, ry = 0.54, idle = 3, atk = 4 },
    { name = "金麒麟", rx = 0.62, ry = 0.59, idle = 5, atk = 6 },
}

local S = {
    phase = "wave1", -- wave1 | wave2 | wave3 | enemy_turn | forge | done
    waveIdx = 1,
    turnNum = 1,
    partyHp = 100,
    partyMaxHp = 100,
    targetIdx = 1,
    enemyTurnT = 0,
    forgeCd = 0,
    activeAlly = 0,
    activeAnimT = 0,
    cds = { 0, 0, 0, 0 },
    mobs = {},
    forgeSlots = {},
    achieveTxt = "",
    achieveT = 0,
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

local function spawnWave(wIdx)
    S.waveIdx = wIdx
    S.mobs = {}
    if wIdx == 1 then
        S.mobs[#S.mobs + 1] = { name = "幽灵小鬼", isBoss = false, hp = 920, maxHp = 920, rx = 0.22, ry = 0.34, hitT = 0, atkT = 0 }
        S.mobs[#S.mobs + 1] = { name = "巡游夜叉", isBoss = false, hp = 980, maxHp = 980, rx = 0.34, ry = 0.44, hitT = 0, atkT = 0 }
        S.mobs[#S.mobs + 1] = { name = "提灯幽鬼", isBoss = false, hp = 900, maxHp = 900, rx = 0.20, ry = 0.53, hitT = 0, atkT = 0 }
    elseif wIdx == 2 then
        S.mobs[#S.mobs + 1] = { name = "牛头先锋", isBoss = false, hp = 1150, maxHp = 1150, rx = 0.21, ry = 0.33, hitT = 0, atkT = 0 }
        S.mobs[#S.mobs + 1] = { name = "精英马面", isBoss = false, hp = 1580, maxHp = 1580, rx = 0.33, ry = 0.44, hitT = 0, atkT = 0 }
        S.mobs[#S.mobs + 1] = { name = "地府判官", isBoss = false, hp = 1150, maxHp = 1150, rx = 0.21, ry = 0.55, hitT = 0, atkT = 0 }
    else
        S.mobs[#S.mobs + 1] = { name = "护法小鬼", isBoss = false, hp = 1050, maxHp = 1050, rx = 0.20, ry = 0.33, hitT = 0, atkT = 0 }
        S.mobs[#S.mobs + 1] = { name = "千年鬼王", isBoss = true,  hp = 2950, maxHp = 2950, rx = 0.32, ry = 0.44, hitT = 0, atkT = 0 }
        S.mobs[#S.mobs + 1] = { name = "黑无常",   isBoss = false, hp = 1080, maxHp = 1080, rx = 0.20, ry = 0.56, hitT = 0, atkT = 0 }
    end
    S.targetIdx = (wIdx >= 2) and 2 or 1
end

local function initForge()
    S.forgeSlots = {}
    for i = 1, 4 do
        S.forgeSlots[i] = {
            idx = i,
            unsealed = false,
            item = nil,
            popT = 0,
        }
    end
end

function FantasyTurn.Reset()
    S.phase = "wave1"
    S.waveIdx = 1
    S.turnNum = 1
    S.partyHp = 100
    S.partyMaxHp = 100
    S.enemyTurnT = 0
    S.forgeCd = 0
    S.activeAlly = 0
    S.activeAnimT = 0
    S.cds = { 0, 0, 0, 0 }
    S.achieveTxt = ""
    S.achieveT = 0
    S.vfxList = {}
    S.shakeT = 0
    S.floatPool = NumberFont.CreateFloatPool(24)
    spawnWave(1)
    initForge()
end

function FantasyTurn.SetCallbacks(onStepSettle, onRefresh, rng, canAffordFn)
    S.onSettle = onStepSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAffordFn = canAffordFn
end

function FantasyTurn.GetState()
    return S
end

function FantasyTurn.CmdRect(idx, x, y, w, h)
    local bw, bh = 52, 48
    local gap = 6
    local totalW = bw * 4 + gap * 3
    local sx = x + (w - totalW) * 0.5 + (idx - 1) * (bw + gap)
    local sy = y + h - bh - 4
    return sx, sy, bw, bh
end

function FantasyTurn.ForgeCardRect(idx, x, y, w, h)
    local cols, gap = 4, 6
    local padX = 12
    local cw = min(74, floor((w - padX * 2 - gap * (cols - 1)) / cols))
    local ch = floor(cw * 1.38)
    local totalW = cw * cols + gap * (cols - 1)
    local sx = x + (w - totalW) * 0.5 + (idx - 1) * (cw + gap)
    local sy = y + floor(h * 0.36)
    return sx, sy, cw, ch
end

local function firstAliveMob()
    if S.mobs[S.targetIdx] and S.mobs[S.targetIdx].hp > 0 then
        return S.targetIdx
    end
    for i, m in ipairs(S.mobs) do
        if m.hp > 0 then return i end
    end
    return nil
end

local function spawnPop(wx, wy, numVal, style)
    if not S.floatPool then return end
    local px = max(S.view.x + 76, min(S.view.x + S.view.w - 76, wx + randF(-6, 6)))
    S.floatPool:Spawn(style or "normal", floor(numVal), px, wy - 16, {
        height = (style == "crit") and 30 or 22,
        vy = -42,
        gravity = 64,
        duration = 0.85,
    })
end

function FantasyTurn.ExecuteCommand(cmdIdx)
    if S.phase == "forge" or S.phase == "done" then
        return FantasyTurn.AppraiseNext()
    end
    if S.phase == "enemy_turn" then return false end
    local cmd = COMMANDS[cmdIdx]
    if not cmd then return false end
    if (S.cds[cmdIdx] or 0) > 0 then return false end
    if S.canAffordFn and not S.canAffordFn(1) then return false end

    S.cds[cmdIdx] = cmd.cd
    S.turnNum = S.turnNum + 1
    S.activeAlly = (cmdIdx == 2 or cmdIdx == 4) and 2 or (cmdIdx == 3 and 3 or 1)
    S.activeAnimT = 0.45

    if cmd.heal then
        S.partyHp = min(S.partyMaxHp, S.partyHp + cmd.heal)
        local a = ALLIES[1]
        spawnPop(S.view.x + S.view.w * a.rx, S.view.y + S.view.h * a.ry, cmd.heal, "heal")
        S.vfxList[#S.vfxList + 1] = { sheet = cmd.vfx, x = S.view.x + S.view.w * 0.70, y = S.view.y + S.view.h * 0.52, t = 0, dur = 0.4, sz = 92 }
        Audio.Play("wb_cash")
    else
        local focus = firstAliveMob()
        for i, m in ipairs(S.mobs) do
            if m.hp > 0 and (cmd.aoe or i == focus) then
                local sx = S.view.x + S.view.w * m.rx
                local sy = S.view.y + S.view.h * m.ry
                for hIdx = 1, (cmd.hits or 1) do
                    local dmg = floor(cmd.dmg * (1 + (hIdx - 1) * 0.18) * randF(0.92, 1.15))
                    m.hp = max(0, m.hp - dmg)
                    spawnPop(sx + (i - 1) * 20 + (hIdx - 1) * 14, sy - (i - 1) * 12 - (hIdx - 1) * 12, -dmg, (hIdx >= 2 or cmdIdx == 2) and "crit" or "normal")
                end
                m.hitT = 0.30
                S.vfxList[#S.vfxList + 1] = { sheet = cmd.vfx, x = sx, y = sy, t = 0, dur = 0.36, sz = 86 }
            end
        end
        S.shakeT = 0.16
        Audio.Play(cmdIdx <= 2 and "wb_bigdrop" or "wb_click")
    end

    -- Check wave cleared
    local anyAlive = false
    for _, m in ipairs(S.mobs) do
        if m.hp > 0 then anyAlive = true; break end
    end
    if not anyAlive then
        if S.phase == "wave1" then
            if S.onSettle then S.onSettle({ chargeEn = STEP_EN_COST, yieldMul = 0.68, fxX = 0.28, fxY = 0.46 }) end
            S.phase = "wave2"
            spawnWave(2)
        elseif S.phase == "wave2" then
            if S.onSettle then S.onSettle({ chargeEn = STEP_EN_COST, yieldMul = 0.82, fxX = 0.28, fxY = 0.46 }) end
            S.phase = "wave3"
            spawnWave(3)
            S.achieveTxt = "千年鬼王携150神兵现身!"
            S.achieveT = 2.4
        else
            if S.onSettle then S.onSettle({ chargeEn = STEP_EN_COST, yieldMul = 0.96, tierBonus = 1, fxX = 0.28, fxY = 0.46 }) end
            S.phase = "forge"
            S.forgeCd = 0
            initForge()
        end
    else
        S.phase = "enemy_turn"
        S.enemyTurnT = 0.78
        local fa = firstAliveMob()
        if fa and S.mobs[fa] then S.mobs[fa].atkT = 0.35 end
    end
    if S.onRefresh then S.onRefresh() end
    return true
end

local function pickLootItem()
    local total = 0
    for _, it in ipairs(UNSEAL_CATALOG) do total = total + it.w end
    local r = randF(0, total)
    local acc = 0
    for _, it in ipairs(UNSEAL_CATALOG) do
        acc = acc + it.w
        if r <= acc then return it end
    end
    return UNSEAL_CATALOG[5]
end

function FantasyTurn.AppraiseSlot(idx)
    if S.phase == "done" then
        if S.canAffordFn and not S.canAffordFn(STEP_EN_COST, true) then return false end
        FantasyTurn.Reset()
        if S.onRefresh then S.onRefresh() end
        return true
    end
    if S.phase ~= "forge" then return false end
    if S.forgeCd > 0 then return false end
    local sl = S.forgeSlots[idx]
    if not sl or sl.unsealed then return false end
    S.forgeCd = 0.55
    local item = pickLootItem()
    sl.unsealed = true
    sl.item = item
    sl.popT = 0.55

    local cx, cy, cw, ch = FantasyTurn.ForgeCardRect(idx, S.view.x, S.view.y, S.view.w, S.view.h)
    S.vfxList[#S.vfxList + 1] = { sheet = VFX_FIRE, x = cx + cw * 0.5, y = cy + ch * 0.4, t = 0, dur = 0.45, sz = 92 }

    if item.tier == "red" or item.tier == "gold" then
        S.achieveTxt = (item.tier == "red") and "成就 · 无级别限制!!" or "成就 · 珍品双蓝字!!"
        S.achieveT = 2.5
        Audio.Play("wb_mythic")
    elseif item.tier == "purple" then
        S.achieveTxt = "珍品出货 · 小赚一笔!"
        S.achieveT = 1.9
        Audio.Play("wb_cash")
    else
        S.achieveTxt = "国标白板 · 继续冲下一件!"
        S.achieveT = 1.5
        Audio.Play("wb_click")
    end

    local allDone = true
    local bestBonus = 0
    for _, fs in ipairs(S.forgeSlots) do
        if not fs.unsealed then allDone = false end
        if fs.item and fs.item.tier == "red" then bestBonus = max(bestBonus, 2)
        elseif fs.item and fs.item.tier == "gold" then bestBonus = max(bestBonus, 1) end
    end
    if allDone then S.phase = "done" end
    if S.onSettle then
        local vx, vy = S.view.x or 0, S.view.y or 0
        local vw, vh = max(1, S.view.w or 320), max(1, S.view.h or 264)
        local itemMul = (item.tier == "red" and 0.95)
            or (item.tier == "gold" and 0.72)
            or (item.tier == "purple" and 0.46)
            or 0.26
        S.onSettle({
            chargeEn = allDone and STEP_EN_COST or 0,
            forceTier = item.tier,
            yieldMul = itemMul,
            tierBonus = allDone and bestBonus or 0,
            fxX = (cx + cw * 0.5 - vx) / vw,
            fxY = (cy + ch * 0.4 - vy) / vh,
            fxLabel = item.name,
            isRoundEnd = allDone,
        })
    end
    if S.onRefresh then S.onRefresh() end
    return true
end

function FantasyTurn.AppraiseNext()
    if S.phase == "done" then
        return FantasyTurn.AppraiseSlot(1)
    end
    for i, sl in ipairs(S.forgeSlots) do
        if not sl.unsealed then
            return FantasyTurn.AppraiseSlot(i)
        end
    end
    return false
end

function FantasyTurn.PrimaryAction()
    if S.phase == "forge" or S.phase == "done" then
        return FantasyTurn.AppraiseNext()
    end
    for _, idx in ipairs({ 1, 2, 3, 4 }) do
        if (S.cds[idx] or 0) <= 0 then
            return FantasyTurn.ExecuteCommand(idx)
        end
    end
    return false
end

function FantasyTurn.TapCanvas(wx, wy, x, y, w, h)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    if S.phase == "done" then
        return FantasyTurn.AppraiseSlot(1)
    end
    if S.phase == "forge" then
        for i = 1, 4 do
            local cx, cy, cw, ch = FantasyTurn.ForgeCardRect(i, x, y, w, h)
            if wx >= cx and wx <= cx + cw and wy >= cy and wy <= cy + ch then
                return FantasyTurn.AppraiseSlot(i)
            end
        end
        return FantasyTurn.AppraiseNext()
    end

    -- 点左下 4 枚指令按钮
    for i = 1, 4 do
        local bx, by, bw, bh = FantasyTurn.CmdRect(i, x, y, w, h)
        if wx >= bx and wx <= bx + bw and wy >= by and wy <= by + bh then
            return FantasyTurn.ExecuteCommand(i)
        end
    end

    -- 点具体敌人切换集火并出手
    for idx, m in ipairs(S.mobs) do
        if m.hp > 0 then
            local mx, my = x + w * m.rx, y + h * m.ry
            if abs(wx - mx) < 38 and abs(wy - my) < 42 then
                S.targetIdx = idx
                return FantasyTurn.ExecuteCommand(1)
            end
        end
    end
    return FantasyTurn.PrimaryAction()
end

function FantasyTurn.OnExit()
    if S.phase == "forge" and S.onSettle then
        for _, sl in ipairs(S.forgeSlots) do
            if sl.unsealed then
                S.onSettle({ chargeEn = 0, yieldMul = 0.55, silent = true })
                return
            end
        end
    end
end

function FantasyTurn.GetHudStatus()
    if S.phase == "wave1" then
        return string.format("第%d回合 · 巡游捉鬼 1/3", S.turnNum), "横扫清怪", "gold"
    elseif S.phase == "wave2" then
        return string.format("第%d回合 · 精英勾魂 2/3", S.turnNum), "连击破阵", "gold"
    elseif S.phase == "wave3" or S.phase == "enemy_turn" then
        local wStr = (S.waveIdx == 1 and "巡游捉鬼 1/3") or (S.waveIdx == 2 and "精英勾魂 2/3") or "千年鬼王 3/3"
        return string.format("第%d回合 · %s", S.turnNum, wStr), "爆发收割", "gold"
    elseif S.phase == "forge" then
        local left = 0
        for _, sl in ipairs(S.forgeSlots) do if not sl.unsealed then left = left + 1 end end
        if S.forgeCd > 0 then
            return string.format("长安鉴宝 · 剩%d件", left), "施法中…", "cyan"
        end
        return string.format("长安鉴宝 · 剩%d件", left), "一键开鉴", "gold"
    end
    return "神装入袋 · 鉴宝完毕", "再抓一轮", "gold"
end

function FantasyTurn.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.shakeT > 0 then S.shakeT = max(0, S.shakeT - step) end
    if S.achieveT > 0 then S.achieveT = max(0, S.achieveT - step) end
    if S.forgeCd > 0 then
        S.forgeCd = max(0, S.forgeCd - step)
        if S.forgeCd <= 0 and S.onRefresh then S.onRefresh() end
    end
    for i = 1, 4 do
        if (S.cds[i] or 0) > 0 then S.cds[i] = max(0, S.cds[i] - step) end
    end
    if S.activeAnimT > 0 then
        S.activeAnimT = max(0, S.activeAnimT - step)
        if S.activeAnimT <= 0 then S.activeAlly = 0 end
    end
    for _, m in ipairs(S.mobs) do
        if m.hitT > 0 then m.hitT = max(0, m.hitT - step) end
        if m.atkT > 0 then m.atkT = max(0, m.atkT - step) end
    end
    for _, sl in ipairs(S.forgeSlots) do
        if sl.popT > 0 then sl.popT = max(0, sl.popT - step) end
    end
    if S.phase == "enemy_turn" then
        S.enemyTurnT = S.enemyTurnT - step
        if S.enemyTurnT <= 0 then
            S.partyHp = max(25, S.partyHp - 7)
            S.phase = "wave" .. tostring(S.waveIdx or 1)
            if S.onRefresh then S.onRefresh() end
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

local function drawHeader(nvg, x, y, w)
    local bw, bh = min(w - 16, 256), 44
    local bx = x + (w - bw) * 0.5
    ManualUiChrome.DrawStretch(nvg, "mhxy_header_bar", bx, y + 1, bw, bh, 0.98)
    setFont(nvg, 11, { 255, 238, 178 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    local title = (S.phase == "forge" or S.phase == "done")
        and "长安铁匠铺 · 140神兵开鉴"
        or string.format("捉鬼第%d回合 · 队血 %d%%", S.turnNum, floor(S.partyHp))
    nvgText(nvg, x + w * 0.5, y + 25, title, nil)
end

local function drawForgeStage(nvg, x, y, w, h, t)
    for i = 1, 4 do
        local sl = S.forgeSlots[i]
        local cx, cy, cw, ch = FantasyTurn.ForgeCardRect(i, x, y, w, h)
        ManualUiChrome.DrawNineSlice(nvg, "mhxy_panel", cx, cy, cw, ch)
        if sl and sl.unsealed and sl.item then
            local col = sl.item.col
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx + cw * 0.5, cy + ch * 0.40, cw * 0.36)
            nvgFillPaint(nvg, nvgRadialGradient(nvg, cx + cw * 0.5, cy + ch * 0.40, 2, cw * 0.36,
                nvgRGBA(col[1], col[2], col[3], 130), nvgRGBA(col[1], col[2], col[3], 0)))
            nvgFill(nvg)
            local iconSz = min(cw * 0.66, ch * 0.48)
            SpriteSheet.DrawGridIcon(nvg, LOOT_SPR, sl.item.iconIdx, 3, 2,
                cx + (cw - iconSz) * 0.5, cy + 6, iconSz, iconSz)
            setFont(nvg, 9.5, col, 255)
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgText(nvg, cx + cw * 0.5, cy + ch - 20, sl.item.name, nil)
        else
            local pulse = 0.76 + 0.24 * sin(t * 4 + i)
            local iconSz = min(cw * 0.66, ch * 0.48)
            SpriteSheet.DrawGridIcon(nvg, LOOT_SPR, 1, 3, 2,
                cx + (cw - iconSz) * 0.5, cy + 6, iconSz, iconSz, { alpha = pulse })
            setFont(nvg, 9.5, { 255, 224, 138 }, 240)
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgText(nvg, cx + cw * 0.5, cy + ch - 20, "点此开鉴", nil)
        end
    end

    if S.phase == "forge" then
        local bw, bh = 148, 36
        ManualUiChrome.DrawNineSlice(nvg, "mhxy_btn_gold", x + (w - bw) * 0.5, y + h - 44, bw, bh)
        setFont(nvg, 11.5, { 255, 246, 224 }, 255)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, x + w * 0.5, y + h - 26, "朱砂神符开鉴", nil)
    end
end

function FantasyTurn.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    local sx = (S.shakeT > 0) and sin(t * 70) * 4.5 or 0
    local sy = (S.shakeT > 0) and cos(t * 58) * 3 or 0
    nvgTranslate(nvg, sx, sy)

    local isForge = (S.phase == "forge" or S.phase == "done")
    UITheme.DrawImageFit(nvg, isForge and BG_FORGE or BG_BATTLE, x, y, w, h, 1.0, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(8, 12, 18, isForge and 52 or 38))
    nvgFill(nvg)

    if isForge then
        drawForgeStage(nvg, x, y, w, h, t)
    else
        -- 左上鬼怪阵
        local focusIdx = firstAliveMob()
        for idx, m in ipairs(S.mobs) do
            if m.hp > 0 then
                local mx = x + w * m.rx + (m.hitT > 0 and sin(t * 58) * 4 or 0)
                local my = y + h * m.ry
                local sz = m.isBoss and 112 or 82
                local f0 = m.isBoss and ((m.hitT > 0) and 3 or 2) or ((m.hitT > 0) and 1 or 0)
                SpriteSheet.DrawFrame(nvg, MOBS_SPR, f0, 2, 2, mx - sz * 0.5, my - sz * 0.54, sz, sz)
                if idx == focusIdx then
                    ManualUiChrome.DrawContain(nvg, "raid_reticle", mx - 18, my - 18, 36, 36, 0.88, t * 1.1)
                end
                local bbw = m.isBoss and 68 or 44
                nvgBeginPath(nvg)
                nvgRoundedRect(nvg, mx - bbw * 0.5, my - sz * 0.48, bbw, 5, 2.5)
                nvgFillColor(nvg, nvgRGBA(10, 12, 18, 225))
                nvgFill(nvg)
                nvgBeginPath(nvg)
                nvgRoundedRect(nvg, mx - bbw * 0.5 + 1, my - sz * 0.48 + 1, max(2, (bbw - 2) * (m.hp / m.maxHp)), 3, 1.5)
                nvgFillColor(nvg, m.isBoss and nvgRGBA(255, 198, 72, 245) or nvgRGBA(238, 76, 86, 245))
                nvgFill(nvg)
            end
        end

        -- 右下剑侠客 + 龙宫 + 瑞兽阵
        for i, a in ipairs(ALLIES) do
            local isAct = (S.activeAlly == i and S.activeAnimT > 0)
            local ax = x + w * (a.rx - (isAct and 0.14 or 0))
            local ay = y + h * (a.ry - (isAct and 0.08 or 0))
            local sz = (i == 3) and 76 or 88
            ManualUiChrome.DrawContain(nvg, "mhxy_status_ring", ax - 24, ay + 14, 48, 20, 0.72)
            SpriteSheet.DrawGridIcon(nvg, PARTY_SPR, isAct and a.atk or a.idle, 3, 2, ax - sz * 0.5, ay - sz * 0.54, sz, sz)
        end

        -- 底部 4 枚仙侠雕花指令槽
        for i, cmd in ipairs(COMMANDS) do
            local bx, by, bw, bh = FantasyTurn.CmdRect(i, x, y, w, h)
            local cd = S.cds[i] or 0
            local ready = (cd <= 0.05) and (S.phase ~= "enemy_turn")
            ManualUiChrome.DrawSkillMedallion(nvg, {
                frameType = "nine",
                frameKey = "mhxy_cmd_slot",
                iconSheet = SKILLS_SPR,
                iconIdx = i,
                cols = 2,
                rows = 2,
                x = bx,
                y = by,
                w = bw,
                h = bh,
                iconPad = 5,
                ready = ready,
                subText = (cd > 0.05) and string.format("%.1fs", cd) or cmd.name,
                subCol = ready and { 255, 244, 206 } or { 215, 224, 240 },
                subFontSize = 9.5,
            })
        end
    end

    for _, vf in ipairs(S.vfxList) do
        local fi = floor((vf.t / vf.dur) * 15)
        SpriteSheet.DrawAdditiveFrame(nvg, vf.sheet, fi, 4, 4, vf.x - vf.sz * 0.5, vf.y - vf.sz * 0.5, vf.sz, vf.sz)
    end

    if S.floatPool then S.floatPool:Render(nvg) end

    drawHeader(nvg, x, y, w)

    -- 标志性黄金云纹「成就解锁」横幅
    if S.achieveT > 0 and S.achieveTxt ~= "" then
        local bw, bh = min(w * 0.78, 250), 58
        local bx, by = x + (w - bw) * 0.5, y + 46
        ManualUiChrome.DrawStretch(nvg, "mhxy_achieve_banner", bx, by, bw, bh, min(1, S.achieveT * 2))
        setFont(nvg, 11.5, { 88, 36, 12 }, 255)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, x + w * 0.5, by + bh * 0.44, S.achieveTxt, nil)
    end

    nvgRestore(nvg)
end

return FantasyTurn
