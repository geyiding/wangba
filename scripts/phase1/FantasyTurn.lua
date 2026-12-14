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
local BG_SMITHY  = "Textures/ui_hd/pc/scene_account_smithy.png"
local PARTY_SPR  = "Textures/ui_hd/pc/manual/mhxy_party_sheet.png"
local MOBS_SPR   = "Textures/ui_hd/pc/manual/mhxy_mobs_sheet.png"
local LOOT_SPR   = "Textures/ui_hd/pc/manual/mhxy_loot_sheet.png"
local BAG_ITEMS_SPR = "Textures/ui_hd/pc/manual/mhxy_bag_items_sheet.png"
local SKILLS_SPR = "Textures/ui_hd/pc/manual/mhxy_skills_sheet.png"
local VFX_SLASH  = "Textures/ui_hd/pc/vfx/vfx_slash.png"
local VFX_FIRE   = "Textures/ui_hd/pc/vfx/vfx_fire.png"
local VFX_BURST  = "Textures/ui_hd/pc/vfx/vfx_burst.png"

local STEP_EN_COST = 2
local UNSEAL_CATALOG = {
    { iconIdx = 1, name = "150无级别刃", tier = "red",    col = { 255, 84, 96 },   w = 6  },
    { iconIdx = 3, name = "翡翠晶清链", tier = "gold",   col = { 255, 208, 76 },  w = 14 },
    { iconIdx = 4, name = "双加神威装", tier = "purple", col = { 212, 128, 255 }, w = 22 },
    { iconIdx = 2, name = "国标高伤兵", tier = "blue",   col = { 96, 198, 255 },  w = 30 },
    { iconIdx = 4, name = "五宝藏宝图", tier = "gray",   col = { 216, 224, 236 }, w = 28 },
}

local FORGE_SLOT_DEFS = {
    { iconIdx = 1, baseName = "霜冷九州", kind = "weapon", lvTxt = "装备条件：等级150" },
    { iconIdx = 2, baseName = "斩妖狂刀", kind = "weapon", lvTxt = "装备条件：等级150" },
    { iconIdx = 3, baseName = "翡翠灵链", kind = "neck",   lvTxt = "装备条件：等级150" },
    { iconIdx = 4, baseName = "沧海玉带", kind = "belt",   lvTxt = "装备条件：等级150" },
}

local BAG_SHOWCASE_DEFS = {
    [5] = {
        iconIdx = 5, name = "凤翅金盔", lvTxt = "装备条件：等级140", tier = "gold",
        col = { 255, 208, 76 }, baseL = "防御 +92", baseR = "魔法 +160",
        bonusL = nil, bonusR = nil, effectLine = "特效：永不磨损", skillLine = "特技：破血狂攻",
        cbgPrice = "藏宝阁估价 +¥240",
    },
    [6] = {
        iconIdx = 6, name = "踏云战靴", lvTxt = "装备条件：等级140", tier = "purple",
        col = { 212, 128, 255 }, baseL = "防御 +86", baseR = "敏捷 +52",
        bonusL = nil, bonusR = nil, effectLine = "特效：精致", skillLine = "特技：野兽之力",
        cbgPrice = "藏宝阁估价 +¥130",
    },
    [7] = {
        iconIdx = 7, name = "逍遥玉扇", lvTxt = "装备条件：等级130", tier = "blue",
        col = { 96, 198, 255 }, baseL = "命中 +548", baseR = "伤害 +472",
        bonusL = "魔力 +24", bonusR = "体质 +19", effectLine = "特效：神佑", skillLine = nil,
        cbgPrice = "藏宝阁估价 +¥75",
    },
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
    selectedBagIdx = 1,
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
        local def = FORGE_SLOT_DEFS[i]
        S.forgeSlots[i] = {
            idx = i,
            unsealed = false,
            item = nil,
            stats = nil,
            baseDef = def,
            popT = 0,
        }
    end
    S.selectedBagIdx = 1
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
    S.selectedBagIdx = 1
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

local function forgeLayout(x, y, w, h)
    local topY = y + 54
    local padX = 6
    local gapMid = 6
    local availW = max(240, w - padX * 2 - gapMid)
    local tipW = floor(availW * 0.49)
    local bagW = availW - tipW
    local tipH = max(168, h - 60)
    local tipX, tipY = x + padX, topY
    local bagX = tipX + tipW + gapMid
    local cellGap = 4
    local innerPad = 9
    local cellSz = min(38, floor((bagW - innerPad * 2 - cellGap * 3) / 4))
    local gridW = cellSz * 4 + cellGap * 3
    local gridH = cellSz * 2 + cellGap
    local bagH = max(110, min(tipH - 42, 32 + gridH + 10))
    local bagY = tipY + 6
    local gridX = bagX + floor((bagW - gridW) * 0.5)
    local gridY = bagY + floor((bagH - 22 - gridH) * 0.5) + 20
    local btnW = min(bagW - 4, 140)
    local btnH = 30
    local btnX = bagX + floor((bagW - btnW) * 0.5)
    local btnY = min(y + h - btnH - 6, bagY + bagH + 8)
    return {
        tipX = tipX, tipY = tipY, tipW = tipW, tipH = tipH,
        bagX = bagX, bagY = bagY, bagW = bagW, bagH = bagH,
        gridX = gridX, gridY = gridY, cellSz = cellSz, cellGap = cellGap,
        btnX = btnX, btnY = btnY, btnW = btnW, btnH = btnH,
    }
end

function FantasyTurn.ForgeCardRect(idx, x, y, w, h)
    local lay = forgeLayout(x, y, w, h)
    local i0 = max(0, min(7, (idx or 1) - 1))
    local col = i0 % 4
    local row = floor(i0 / 4)
    local sx = lay.gridX + col * (lay.cellSz + lay.cellGap)
    local sy = lay.gridY + row * (lay.cellSz + lay.cellGap)
    return sx, sy, lay.cellSz, lay.cellSz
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
        Audio.Play("sfx_magic_cast")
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
        Audio.Play(cmdIdx <= 2 and "sfx_magic_cast" or "sfx_sword_clash")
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

local SKILL_ROLLS = { "特技：晶清诀", "特技：罗汉金钟", "特技：破血狂攻" }
local EFFECT_GOLD = { "特效：永不磨损", "特效：愤怒", "特效：神佑" }

local function buildForgeStats(idx, item)
    local def = FORGE_SLOT_DEFS[idx] or FORGE_SLOT_DEFS[1]
    local tier = item.tier or "gray"
    local isHigh = (tier == "red" or tier == "gold")
    local baseL, baseR
    if def.kind == "weapon" then
        local hit = isHigh and floor(randF(620, 705)) or floor(randF(525, 610))
        local atk = isHigh and floor(randF(540, 618)) or floor(randF(452, 532))
        baseL = string.format("命中 +%d", hit)
        baseR = string.format("伤害 +%d", atk)
    elseif def.kind == "neck" then
        local spr = isHigh and floor(randF(228, 266)) or floor(randF(192, 224))
        baseL = string.format("初始灵力 +%d", spr)
        baseR = nil
    else
        local armor = isHigh and floor(randF(92, 108)) or floor(randF(76, 90))
        local hp = isHigh and floor(randF(355, 412)) or floor(randF(295, 348))
        baseL = string.format("防御 +%d", armor)
        baseR = string.format("气血 +%d", hp)
    end
    local bonusL, bonusR = nil, nil
    if tier == "red" or tier == "gold" or tier == "purple" then
        bonusL = string.format("力量 +%d", floor(randF(24, 36)))
        bonusR = string.format("敏捷 +%d", floor(randF(22, 34)))
    end
    local effectLine, skillLine = nil, nil
    if tier == "red" then
        effectLine = "特效：无级别限制"
        skillLine = SKILL_ROLLS[((idx - 1) % #SKILL_ROLLS) + 1]
    elseif tier == "gold" then
        effectLine = EFFECT_GOLD[((idx - 1) % #EFFECT_GOLD) + 1]
        skillLine = SKILL_ROLLS[(idx % #SKILL_ROLLS) + 1]
    elseif tier == "purple" then
        effectLine = "特效：简易"
    end
    local cbg = (tier == "red" and floor(randF(780, 1280)))
        or (tier == "gold" and floor(randF(260, 480)))
        or (tier == "purple" and floor(randF(95, 180)))
        or (tier == "blue" and floor(randF(42, 78)))
        or floor(randF(24, 48))
    return {
        iconIdx = def.iconIdx,
        name = def.baseName,
        lvTxt = def.lvTxt,
        tier = tier,
        col = item.col,
        baseL = baseL,
        baseR = baseR,
        bonusL = bonusL,
        bonusR = bonusR,
        effectLine = effectLine,
        skillLine = skillLine,
        cbgPrice = string.format("藏宝阁估价 +¥%d", cbg),
    }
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
    sl.stats = buildForgeStats(idx, item)
    sl.popT = 0.55
    S.selectedBagIdx = idx

    local cx, cy, cw, ch = FantasyTurn.ForgeCardRect(idx, S.view.x, S.view.y, S.view.w, S.view.h)
    S.vfxList[#S.vfxList + 1] = { sheet = VFX_FIRE, x = cx + cw * 0.5, y = cy + ch * 0.5, t = 0, dur = 0.45, sz = 78 }

    Audio.Play("sfx_anvil_forge")
    if item.tier == "red" then
        S.achieveTxt = "牛了！无级别啊"
        S.achieveT = 2.8
        Audio.Play("wb_mythic")
    elseif item.tier == "gold" then
        S.achieveTxt = "成就 · 双蓝字珍品!"
        S.achieveT = 2.5
        Audio.Play("wb_mythic")
    elseif item.tier == "purple" then
        S.achieveTxt = "珍品出货 · 小赚!"
        S.achieveT = 1.9
        Audio.Play("wb_cash")
    else
        S.achieveTxt = "国标白板 · 继续冲!"
        S.achieveT = 1.5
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
        local lay = forgeLayout(x, y, w, h)
        if wx >= lay.btnX and wx <= lay.btnX + lay.btnW and wy >= lay.btnY and wy <= lay.btnY + lay.btnH then
            return FantasyTurn.AppraiseSlot(1)
        end
        for i = 1, 7 do
            local cx, cy, cw, ch = FantasyTurn.ForgeCardRect(i, x, y, w, h)
            if wx >= cx and wx <= cx + cw and wy >= cy and wy <= cy + ch then
                S.selectedBagIdx = i
                Audio.Play("wb_click")
                if S.onRefresh then S.onRefresh() end
                return true
            end
        end
        return FantasyTurn.AppraiseSlot(1)
    end
    if S.phase == "forge" then
        for i = 1, 4 do
            local cx, cy, cw, ch = FantasyTurn.ForgeCardRect(i, x, y, w, h)
            if wx >= cx and wx <= cx + cw and wy >= cy and wy <= cy + ch then
                local sl = S.forgeSlots[i]
                if sl and sl.unsealed then
                    S.selectedBagIdx = i
                    Audio.Play("wb_click")
                    if S.onRefresh then S.onRefresh() end
                    return true
                end
                return FantasyTurn.AppraiseSlot(i)
            end
        end
        for i = 5, 7 do
            local cx, cy, cw, ch = FantasyTurn.ForgeCardRect(i, x, y, w, h)
            if wx >= cx and wx <= cx + cw and wy >= cy and wy <= cy + ch then
                S.selectedBagIdx = i
                Audio.Play("wb_click")
                if S.onRefresh then S.onRefresh() end
                return true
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

local function drawMhxyTargetMarker(nvg, mx, my, t)
    local bob = sin(t * 6.5) * 2.5
    local cy = my - 56 + bob
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, mx, cy + 10)
    nvgLineTo(nvg, mx - 8, cy)
    nvgLineTo(nvg, mx + 8, cy)
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(255, 214, 72, 245))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(120, 48, 12, 255))
    nvgStroke(nvg)
end

local function drawHeader(nvg, x, y, w)
    local bw, bh = min(w - 16, 256), 44
    local bx = x + (w - bw) * 0.5
    ManualUiChrome.DrawStretch(nvg, "mhxy_header_bar", bx, y + 1, bw, bh, 0.98)
    setFont(nvg, 11, { 255, 238, 178 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    local title = string.format("捉鬼第%d回合 · 队血 %d%%", S.turnNum, floor(S.partyHp))
    nvgText(nvg, x + w * 0.5, y + 25, title, nil)
end

local function getTooltipData(bagIdx)
    local idx = max(1, min(8, bagIdx or S.selectedBagIdx or 1))
    if idx >= 1 and idx <= 4 then
        local sl = S.forgeSlots[idx]
        if sl and sl.unsealed and sl.stats then
            return sl.stats, true
        end
        local def = FORGE_SLOT_DEFS[idx] or FORGE_SLOT_DEFS[1]
        return {
            iconIdx = def.iconIdx,
            name = def.baseName,
            lvTxt = def.lvTxt,
            tier = "gray",
            col = { 216, 224, 236 },
            baseL = "未鉴定 · 150神兵",
            effectLine = "概率出：无级别限制",
            skillLine = "点右侧神兵开鉴",
            cbgPrice = "待鉴定神兵",
        }, false
    elseif idx >= 5 and idx <= 7 then
        return BAG_SHOWCASE_DEFS[idx], true
    end
    return {
        iconIdx = 8,
        name = "150神兵图鉴",
        lvTxt = "长安铁匠铺开鉴",
        tier = "gold",
        col = { 255, 208, 76 },
        baseL = "朱砂神符点开神兵",
        effectLine = "极品可出：无级别+晶清",
        cbgPrice = "点击快捷开鉴",
    }, false
end

local function drawForgeStage(nvg, x, y, w, h, t)
    local lay = forgeLayout(x, y, w, h)

    -- 1. 顶部双龙卷轴成就横幅 / 长安铁匠铺标题条
    if S.achieveT > 0 and S.achieveTxt ~= "" then
        local sw, sh = min(w * 0.86, 282), 52
        local sx, sy = x + (w - sw) * 0.5, y + 2
        local a = min(1, S.achieveT * 2)
        ManualUiChrome.DrawStretch(nvg, "mhxy_scroll_banner", sx, sy, sw, sh, a)
        setFont(nvg, 13.5, { 255, 234, 128 }, floor(255 * a))
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, sx + sw * 0.57, sy + sh * 0.49, S.achieveTxt, nil)
    else
        local bw, bh = min(w - 18, 250), 42
        ManualUiChrome.DrawStretch(nvg, "mhxy_header_bar", x + (w - bw) * 0.5, y + 2, bw, bh, 0.98)
        setFont(nvg, 11, { 255, 238, 178 }, 255)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, x + w * 0.5, y + 24, "长安铁匠铺 · 150神兵开鉴", nil)
    end

    -- 2. 左侧经典暗底金边属性悬停卡（回纹金角 + 黄绿蓝三色极品词条 + 藏宝阁估价）
    ManualUiChrome.DrawNineSlice(nvg, "mhxy_tooltip_frame", lay.tipX, lay.tipY, lay.tipW, lay.tipH, nil, nil, nil, nil, 0.96)
    local td = getTooltipData(S.selectedBagIdx)
    local iconBox = 38
    local ix0, iy0 = lay.tipX + 9, lay.tipY + 9
    ManualUiChrome.DrawNineSlice(nvg, (td.tier == "red" or td.tier == "gold") and "raid_slot_gold" or "mhxy_cmd_slot", ix0, iy0, iconBox, iconBox)
    SpriteSheet.DrawGridIcon(nvg, BAG_ITEMS_SPR, td.iconIdx or 1, 4, 2, ix0 + 3, iy0 + 3, iconBox - 6, iconBox - 6)

    local txInfo = ix0 + iconBox + 6
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    setFont(nvg, 12, { 255, 224, 118 }, 255)
    nvgText(nvg, txInfo, iy0 + 12, td.name or "150神兵", nil)
    setFont(nvg, 8.8, { 222, 228, 240 }, 240)
    nvgText(nvg, txInfo, iy0 + 28, td.lvTxt or "等级150", nil)

    local divY = iy0 + iconBox + 7
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, lay.tipX + 10, divY)
    nvgLineTo(nvg, lay.tipX + lay.tipW - 10, divY)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(186, 146, 68, 175))
    nvgStroke(nvg)

    local lineY = divY + 13
    local xL = lay.tipX + 10
    local xR = lay.tipX + floor(lay.tipW * 0.52)
    setFont(nvg, 9.5, { 255, 214, 92 }, 255)
    if td.baseL then nvgText(nvg, xL, lineY, td.baseL, nil) end
    if td.baseR then nvgText(nvg, xR, lineY, td.baseR, nil) end
    lineY = lineY + 16

    if td.bonusL or td.bonusR then
        setFont(nvg, 9.5, { 112, 236, 138 }, 255)
        if td.bonusL then nvgText(nvg, xL, lineY, td.bonusL, nil) end
        if td.bonusR then nvgText(nvg, xR, lineY, td.bonusR, nil) end
        lineY = lineY + 16
    end
    if td.effectLine then
        setFont(nvg, 9.5, { 116, 206, 255 }, 255)
        nvgText(nvg, xL, lineY, td.effectLine, nil)
        lineY = lineY + 16
    end
    if td.skillLine then
        setFont(nvg, 9.5, { 116, 206, 255 }, 255)
        nvgText(nvg, xL, lineY, td.skillLine, nil)
    end

    local footY = lay.tipY + lay.tipH - 27
    local footW = lay.tipW - 20
    ManualUiChrome.DrawNineSlice(nvg, "mhxy_cmd_slot", xL, footY, footW, 20)
    setFont(nvg, 9.2, { 255, 224, 128 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, lay.tipX + lay.tipW * 0.5, footY + 10, td.cbgPrice or "待鉴定", nil)

    -- 3. 右侧红木雕花「道具行囊」4x2 格子
    ManualUiChrome.DrawNineSlice(nvg, "mhxy_bag_frame", lay.bagX, lay.bagY, lay.bagW, lay.bagH, nil, nil, nil, nil, 0.98)
    setFont(nvg, 10.5, { 255, 236, 178 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, lay.bagX + lay.bagW * 0.5, lay.bagY + 15, "道具行囊", nil)

    for i = 1, 8 do
        local cx, cy, cw, ch = FantasyTurn.ForgeCardRect(i, x, y, w, h)
        local isSel = (i == S.selectedBagIdx)
        local iconIdx, alpha, glowCol = i, 1.0, nil
        if i <= 4 then
            local sl = S.forgeSlots[i]
            if sl and sl.unsealed and sl.stats then
                glowCol = sl.stats.col
            else
                alpha = 0.65
            end
        elseif i == 8 then
            glowCol = { 255, 206, 76 }
            alpha = 0.88 + 0.12 * sin(t * 4.5)
        end

        ManualUiChrome.DrawNineSlice(nvg, isSel and "raid_slot_gold" or "mhxy_cmd_slot", cx, cy, cw, ch)
        if glowCol then
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx + cw * 0.5, cy + ch * 0.5, cw * 0.44)
            nvgFillPaint(nvg, nvgRadialGradient(nvg, cx + cw * 0.5, cy + ch * 0.5, 2, cw * 0.44,
                nvgRGBA(glowCol[1], glowCol[2], glowCol[3], isSel and 135 or 72),
                nvgRGBA(glowCol[1], glowCol[2], glowCol[3], 0)))
            nvgFill(nvg)
        end
        SpriteSheet.DrawGridIcon(nvg, BAG_ITEMS_SPR, iconIdx, 4, 2, cx + 3, cy + 3, cw - 6, ch - 6, { alpha = alpha })
    end

    -- 4. 经典黄金剑头手势光标（悬浮在选中行囊格右下角）
    local curX, curY, curW, curH = FantasyTurn.ForgeCardRect(S.selectedBagIdx or 1, x, y, w, h)
    local bob = sin(t * 5) * 1.5
    ManualUiChrome.DrawContain(nvg, "mhxy_cursor_arrow", curX + curW * 0.48, curY + curH * 0.48 + bob, 24, 24, 0.98)

    -- 5. 行囊下方动作牌匾按钮
    ManualUiChrome.DrawNineSlice(nvg, "mhxy_btn_gold", lay.btnX, lay.btnY, lay.btnW, lay.btnH)
    setFont(nvg, 11, { 255, 246, 224 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, lay.btnX + lay.btnW * 0.5, lay.btnY + lay.btnH * 0.5, S.phase == "done" and "再捉一轮" or "朱砂神符开鉴", nil)
end

function FantasyTurn.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    local sx = (S.shakeT > 0) and sin(t * 70) * 4.5 or 0
    local sy = (S.shakeT > 0) and cos(t * 58) * 3 or 0
    nvgTranslate(nvg, sx, sy)

    local isForge = (S.phase == "forge" or S.phase == "done")
    UITheme.DrawImageFit(nvg, isForge and BG_SMITHY or BG_BATTLE, x, y, w, h, 1.0, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(8, 12, 18, isForge and 26 or 38))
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
                    drawMhxyTargetMarker(nvg, mx, my, t)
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

    if not isForge then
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
    end

    nvgRestore(nvg)
end

return FantasyTurn
