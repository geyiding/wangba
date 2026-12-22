-- ============================================================================
-- DungeonLoot: 《毒奶粉·搬砖记》2.5D 横版过图打深渊 + 4+4 通关翻牌
--   * 4 间递进地下城房间：格蓝迪外围 -> 熔岩发电站 -> 深渊裂隙(深渊柱) -> 紫晶领主房
--   * 真序列帧英雄与怪物（红眼狂战 4 动作 + 紫晶哥布林/深渊柱/领主）+ pixelfx 特效 + NumberFont 爆击大字
--   * 4 技能冷切热键栏（X 连斩 / Z 上挑 / Q 崩山 / E 觉醒）+ SSS 连击评级 + 经典 4+4 翻牌
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local ManualUiChrome = require("ui/ManualUiChrome")
local Audio = require("core/AudioService")

local DungeonLoot = {}

local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi

local BG_POWER  = "Textures/ui_hd/pc/scene_gold_power.jpg"
local BG_RIFT   = "Textures/ui_hd/pc/scene_gold.png"
local BG_ABYSS  = "Textures/ui_hd/pc/scene_gold_abyss.jpg"
local HERO_SPR  = "Textures/ui_hd/pc/manual/dnf_hero_sheet.png"
local MOBS_SPR  = "Textures/ui_hd/pc/manual/dnf_mobs_sheet.png"
local DROPS_SPR = "Textures/ui_hd/pc/manual/dnf_drops_sheet.png"
local SKILLS_SPR = "Textures/ui_hd/pc/manual/dnf_skills_sheet.png"
local VFX_SLASH = "Textures/ui_hd/pc/vfx/vfx_slash.png"
local VFX_FIRE  = "Textures/ui_hd/pc/vfx/vfx_fire.png"
local VFX_BURST = "Textures/ui_hd/pc/vfx/vfx_burst.png"

local ROOM_EN_COST = 2
local MAX_ROOMS = 5

local ROOM_DEFS = {
    { idx = 1, name = "格蓝迪外围", bg = BG_POWER, yieldMul = 0.72, tierBonus = 0, mobs = { "goblin", "goblin", "goblin" } },
    { idx = 2, name = "熔岩能源站", bg = BG_POWER, yieldMul = 0.88, tierBonus = 0, mobs = { "goblin", "elite", "goblin" } },
    { idx = 3, name = "电站核心室", bg = BG_POWER, yieldMul = 1.05, tierBonus = 1, mobs = { "elite", "goblin", "elite" } },
    { idx = 4, name = "深渊裂隙",   bg = BG_RIFT,  yieldMul = 1.35, tierBonus = 2, mobs = { "goblin", "pillar", "goblin" } },
    { idx = 5, name = "紫晶领主房", bg = BG_ABYSS, yieldMul = 1.65, tierBonus = 2, mobs = { "boss" } },
}

local SKILLS = {
    { key = "X", name = "连斩", cd = 0.36, mpCost = 0,  mpGain = 10, dmg = 165,  aoe = false, stagger = 0.35, frame = 2, vfx = VFX_SLASH, col = { 235, 92, 86 } },
    { key = "Z", name = "上挑", cd = 2.3,  mpCost = 10, mpGain = 0,  dmg = 290,  aoe = false, stagger = 0.90, frame = 2, vfx = VFX_SLASH, col = { 96, 206, 255 } },
    { key = "Q", name = "崩山", cd = 4.8,  mpCost = 18, mpGain = 0,  dmg = 490,  aoe = true,  stagger = 1.35, frame = 3, vfx = VFX_FIRE,  col = { 255, 118, 64 } },
    { key = "E", name = "觉醒", cd = 9.0,  mpCost = 28, mpGain = 0,  dmg = 980,  aoe = true,  stagger = 1.90, frame = 3, vfx = VFX_BURST, col = { 255, 204, 72 } },
}
DungeonLoot.SKILLS = SKILLS

local DROP_NAMES = { "荒古遗愿", "骨戒粉卡", "无色+金币", "史诗双黄闪" }
local TIER_COL = {
    gray   = { 176, 188, 206 },
    blue   = {  96, 190, 255 },
    purple = { 210, 130, 255 },
    gold   = { 255, 206,  84 },
    red    = { 255,  86,  96 },
}
DungeonLoot.TIER_COL = TIER_COL

local S = {
    phase = "combat",   -- combat | clear_door | cards | done
    roomIdx = 1,
    runIdx = 1,
    hp = 100,
    maxHp = 100,
    mp = 100,
    maxMp = 100,
    combo = 0,
    comboTimer = 0,
    heroX = 0.24,       -- 0.14 .. 0.72 normalized
    heroFrame = 0,
    heroActT = 0,
    heroSkillIdx = 1,
    cds = { 0.0, 0.0, 0.0, 0.0 } --[[@as number[] ]],
    mobs = {},
    vfx = {},
    beams = {},
    drops = {},         -- ground cubes/gold icons inside cleared room
    cards = {},         -- 8 cards for 4+4 flip (row1: 1..4 free, row2: 5..8 abyss)
    topPicked = false,
    botPicked = false,
    settledRooms = 0,
    omen = nil,
    parryBonus = 0,
    runHaul = { gray = 0, blue = 0, purple = 0, gold = 0, red = 0 },
    lootBanner = nil,
    hintCardIdx = 5,
    elapsedRunT = 0,
    shakeT = 0.0,
    flashT = 0,
    flashCol = { 255, 210, 86 },
    bossWarnT = 0,
    floatPool = NumberFont.CreateFloatPool(40),
    view = { x = 0, y = 0, w = 320, h = 296 },
    onSettle = nil,
    onRefresh = nil,
    rng = nil,
    canAfford = nil,
}

local function nextInt(lo, hi)
    local rng = S.rng
    if rng and rng.Int then return rng:Int(lo, hi) end
    return math.random(lo, hi)
end

local function setFont(nvg, size, col, a)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, size)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], a == nil and 255 or a))
end

local function calcRank(combo)
    if combo >= 32 then return "SSS", 2, { 255, 206, 72 }
    elseif combo >= 22 then return "SS", 1, { 255, 168, 76 }
    elseif combo >= 14 then return "S", 1, { 236, 126, 255 }
    elseif combo >= 8 then return "A", 0, { 96, 205, 255 }
    elseif combo >= 4 then return "B", 0, { 130, 232, 168 }
    else return "C", 0, { 196, 208, 224 } end
end

local function spawnRoomMobs(roomIdx)
    local def = ROOM_DEFS[roomIdx] or ROOM_DEFS[1]
    local list = {}
    local n = #def.mobs
    for i, kind in ipairs(def.mobs) do
        local rx = (n == 1) and 0.72 or (0.56 + (i - 1) * (0.26 / max(1, n - 1)))
        local ry = (kind == "boss") and 0.56 or (kind == "pillar" and 0.50 or (0.50 + ((i % 2 == 0) and 0.08 or -0.04)))
        local maxHp = (kind == "boss") and 3950 or (kind == "pillar" and 1950 or (kind == "elite" and 920 or 520))
        list[#list + 1] = {
            kind = kind,
            rx = rx,
            ry = ry,
            hp = maxHp,
            maxHp = maxHp,
            hitT = 0,
            atkT = 0,
            airT = 0,
            atkCd = (kind == "boss") and 4.0 or (2.6 + i * 0.5),
            isBoss = (kind == "boss"),
            isPillar = (kind == "pillar"),
            isElite = (kind == "elite"),
        }
    end
    S.mobs = list
    S.heroX = 0.22
    S.heroFrame = 0
    S.heroActT = 0
    S.drops = {}
    S.bossWarnT = 0
end

local function buildFlipCards()
    local cards = {}
    for i = 1, 8 do
        local isAbyss = (i > 4)
        local iconIdx = isAbyss and nextInt(1, 2) or nextInt(2, 3)
        cards[i] = {
            idx = i,
            row = isAbyss and 2 or 1,
            flipped = false,
            iconIdx = iconIdx,
            tier = "gray",
            label = DROP_NAMES[iconIdx] or "金币礼",
            amountText = "",
        }
    end
    S.cards = cards
    S.topPicked = false
    S.botPicked = false
end

function DungeonLoot._refresh()
    if S.onRefresh then S.onRefresh() end
end

local OMEN_POOL = {
    { w = 55, key = "normal", title = "4房深渊柱 · 概率闪粉卡",         col = { 132, 198, 255 }, minTier = nil,    bonus = 0 },
    { w = 32, key = "gold",   title = "★ 金光异象 · 深渊必爆金货!",      col = { 255, 208,  76 }, minTier = "gold", bonus = 1 },
    { w = 13, key = "red",    title = "★★ 太初红柱异象 · 大红爆率飙升!", col = { 255,  92, 108 }, minTier = "gold", bonus = 2 },
}

local function rollAbyssOmen()
    local total = 0
    for _, o in ipairs(OMEN_POOL) do total = total + o.w end
    local r = nextInt(1, total)
    local acc = 0
    for _, o in ipairs(OMEN_POOL) do
        acc = acc + o.w
        if r <= acc then return o end
    end
    return OMEN_POOL[1]
end

local function recordSettleDrop(tier, drop, sourceLabel)
    if not tier then return end
    S.runHaul = S.runHaul or { gray = 0, blue = 0, purple = 0, gold = 0, red = 0 }
    S.runHaul[tier] = (S.runHaul[tier] or 0) + 1
    local nameStr = (drop and drop.name) or "深渊战利"
    local valStr = (drop and drop.text) or ""
    if tier == "red" or tier == "gold" then
        S.lootBanner = {
            text = (tier == "red" and "★★ 史诗大爆!! " or "★ 闪金出货!! ") .. nameStr .. " " .. valStr,
            col = TIER_COL[tier] or TIER_COL.gold,
            t = 2.3,
        }
        S.flashT = 0.55
        S.flashCol = TIER_COL[tier] or TIER_COL.gold
    elseif tier == "purple" then
        S.lootBanner = {
            text = "★ 紫光一闪! " .. nameStr .. " " .. valStr,
            col = TIER_COL.purple,
            t = 2.0,
        }
    else
        S.lootBanner = {
            text = (sourceLabel or "常规掉落") .. " · " .. nameStr .. " " .. valStr,
            col = TIER_COL[tier] or TIER_COL.gray,
            t = 1.6,
        }
    end
end

function DungeonLoot.Reset()
    S.phase = "combat"
    S.roomIdx = 1
    S.runIdx = 1
    S.hp = 100
    S.mp = 100
    S.combo = 0
    S.comboTimer = 0
    S.cds = { 0.0, 0.0, 0.0, 0.0 }
    S.vfx = {}
    S.beams = {}
    S.cards = {}
    S.topPicked = false
    S.botPicked = false
    S.settledRooms = 0
    S.omen = rollAbyssOmen()
    S.parryBonus = 0
    S.runHaul = { gray = 0, blue = 0, purple = 0, gold = 0, red = 0 }
    S.lootBanner = nil
    S.hintCardIdx = nextInt(5, 8)
    S.elapsedRunT = 0
    S.shakeT = 0
    S.flashT = 0
    S.floatPool = NumberFont.CreateFloatPool(40)
    spawnRoomMobs(1)
end

function DungeonLoot.GetState()
    return S
end

function DungeonLoot.SetCallbacks(onSettle, onRefresh, rng, canAfford)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAfford = canAfford
end

function DungeonLoot.OnExit()
    -- 若刷到 Boss 房后尚未翻完卡离开，自动兑现一次基础牌奖金，不亏玩家体力
    if S.phase == "cards" and not S.topPicked and S.onSettle then
        S.onSettle({ chargeEn = 0, tierBonus = 1, yieldMul = 1.25 })
        S.topPicked = true
    end
end

function DungeonLoot.GetHudStatus()
    local def = ROOM_DEFS[S.roomIdx] or ROOM_DEFS[1]
    local rank = calcRank(S.combo)
    local stTxt = string.format("%d/%d图·%s(%s)", S.roomIdx, MAX_ROOMS, def.name, rank)
    if S.phase == "combat" then
        if S.bossWarnT > 0 then
            return "Boss蓄力·左闪或Z破", "上挑打断", "cyan"
        end
        return stTxt, (S.cds[4] <= 0 and S.mp >= 28) and "释放觉醒" or (S.cds[3] <= 0 and S.mp >= 18 and "崩山重击" or "连斩清怪"), "gold"
    elseif S.phase == "clear_door" then
        return string.format("第%d图通关·点蓝门", S.roomIdx), (S.roomIdx >= MAX_ROOMS) and "通关翻牌" or "进下一图", "green"
    elseif S.phase == "cards" then
        return "通关翻牌(上+下)", "自动翻牌", "gold"
    elseif S.phase == "done" then
        return string.format("本图评级 %s", rank), "再刷一图", "gold"
    end
    return stTxt, "连斩清怪", "gold"
end

-- ---------------------------------------------------------------------------
-- 几何定位
-- ---------------------------------------------------------------------------
local function dockMetrics(x, y, w, h)
    local dockW = min(w - 10, 294)
    local dockH = 44
    local dockX = x + (w - dockW) * 0.5
    local dockY = y + h - dockH - 14
    local orbD = 40
    local barX = dockX + 43
    local barW = max(120, dockW - 86)
    return dockX, dockY, dockW, dockH, orbD, barX, dockY + 3, barW, 38
end

function DungeonLoot.SkillBarRect(x, y, w, h)
    local _, _, _, _, _, bx, by, bw, bh = dockMetrics(x, y, w, h)
    return bx, by, bw, bh
end

function DungeonLoot.SkillBtnRect(idx, x, y, w, h)
    local bx, by, bw, bh = DungeonLoot.SkillBarRect(x, y, w, h)
    local gap = 5
    local sw = (bw - gap * 3) / 4
    return bx + (idx - 1) * (sw + gap), by, sw, bh
end

function DungeonLoot.PortalRect(x, y, w, h)
    return x + w * 0.80, y + 66, w * 0.18, h - 124
end

function DungeonLoot.CardRect(idx, x, y, w, h)
    local col = (idx - 1) % 4
    local row = floor((idx - 1) / 4)
    local padX = 14
    local gapX, gapY = 8, 22
    local cw = floor((w - padX * 2 - gapX * 3) / 4)
    local ch = floor((h - 86 - gapY) / 2)
    return x + padX + col * (cw + gapX), y + 64 + row * (ch + gapY), cw, ch
end

-- ---------------------------------------------------------------------------
-- 核心战斗操作
-- ---------------------------------------------------------------------------
local function completeRoom()
    S.phase = "clear_door"
    S.bossWarnT = 0
    -- 地上爆出金币/无色道具光点
    for i = 1, 4 do
        S.drops[#S.drops + 1] = {
            rx = 0.50 + i * 0.08,
            ry = 0.62 + ((i % 2) * 0.06),
            t = 0,
        }
    end
    Audio.Play("wb_bigdrop")
    DungeonLoot._refresh()
end

function DungeonLoot.CastSkill(skillIdx)
    if S.phase ~= "combat" then return false end
    if S.canAfford and not S.canAfford(ROOM_EN_COST, false) then
        Audio.Play("wb_alert")
        return false
    end
    local sk = SKILLS[skillIdx]
    if not sk then return false end
    if (S.cds[skillIdx] or 0) > 0 then
        -- 技能在冷却则自动降级用普攻 X
        if skillIdx ~= 1 and (S.cds[1] or 0) <= 0 then
            skillIdx = 1
            sk = SKILLS[1]
        else
            return false
        end
    end
    if S.mp < sk.mpCost then
        skillIdx = 1
        sk = SKILLS[1]
    end

    S.cds[skillIdx] = sk.cd
    S.mp = min(S.maxMp, max(0, S.mp - sk.mpCost + (sk.mpGain or 0)))
    S.heroSkillIdx = skillIdx
    S.heroFrame = sk.frame
    S.heroActT = 0.34
    S.comboTimer = 4.0

    -- 寻找目标并向前突进
    local view = S.view
    local firstAlive = nil
    for _, m in ipairs(S.mobs) do
        if m.hp > 0 then firstAlive = m; break end
    end
    if not firstAlive then
        completeRoom()
        return true
    end
    S.heroX = min(0.62, max(0.24, firstAlive.rx - 0.16))

    local rank, rankBonus = calcRank(S.combo)
    local killedPillar = false
    local killedBoss = false
    local anyHit = false

    for _, m in ipairs(S.mobs) do
        if m.hp > 0 and (sk.aoe or m == firstAlive or abs(m.rx - firstAlive.rx) <= 0.14) then
            anyHit = true
            local isCrit = (skillIdx >= 3) or (nextInt(1, 100) <= 36)
            local dmg = floor(sk.dmg * (isCrit and 1.65 or 1.0) * (1 + rankBonus * 0.12) + nextInt(-18, 28))
            m.hp = max(0, m.hp - dmg)
            m.hitT = 0.28
            if skillIdx == 2 and not m.isBoss and not m.isPillar then
                m.airT = 0.45
            end
            -- Z/Q 打断领主紫雷蓄力：奖励爆率提升
            if m.isBoss and (skillIdx == 2 or skillIdx == 3) and S.bossWarnT > 0 then
                S.bossWarnT = 0
                S.parryBonus = min(2, (S.parryBonus or 0) + 1)
                S.lootBanner = {
                    text = string.format("★ 破招打断! 领主爆率+%d档!", S.parryBonus),
                    col = { 96, 232, 255 },
                    t = 2.1,
                }
            end
            S.combo = S.combo + (sk.aoe and 3 or 2)
            local mx = view.x + view.w * m.rx
            local my = view.y + view.h * m.ry
            if S.floatPool then
                S.floatPool:Spawn(isCrit and "crit" or "normal", -dmg, mx + nextInt(-14, 14), my - 34)
            end
            S.vfx[#S.vfx + 1] = {
                sheet = sk.vfx, x = mx, y = my - 10, t = 0, dur = 0.44, scale = isCrit and 1.15 or 0.9,
            }
            if m.hp <= 0 then
                if m.isPillar then killedPillar = true end
                if m.isBoss then killedBoss = true end
            end
        end
    end

    if anyHit then
        S.shakeT = (skillIdx >= 3) and 0.26 or 0.12
        Audio.Play(skillIdx >= 3 and "sfx_explosion" or "sfx_sword_swing")
    end

    if killedPillar then
        S.flashT = 0.65
        S.flashCol = { 255, 206, 72 }
        local vx, vw = view.x, view.w
        local dropTag = "[史诗] 荒古遗愿"
        Audio.Play("wb_mythic")
        if S.onSettle then
            local omen = S.omen or {}
            local tOut, dOut = S.onSettle({
                chargeEn = 0, -- 第三房已扣过精力
                tierBonus = math.min(2, 1 + (omen.bonus or 0) + (S.parryBonus or 0)),
                minTier = omen.minTier,
                yieldMul = 1.55,
                fxX = 0.68,
                fxY = 0.48,
            })
            if dOut and dOut.name then
                local prefix = (tOut == "red" or tOut == "gold") and "[史诗] " or "[粉] "
                dropTag = prefix .. dOut.name
            end
            recordSettleDrop(tOut, dOut, "深渊柱")
            S.settledRooms = S.settledRooms + 1
        end
        S.beams[#S.beams + 1] = { x = vx + vw * 0.68, col = { 255, 206, 72 }, t = 0, dur = 2.0, tag = dropTag }
    end

    local aliveCount = 0
    for _, m in ipairs(S.mobs) do
        if m.hp > 0 then aliveCount = aliveCount + 1 end
    end
    if aliveCount == 0 then
        if killedBoss then
            S.flashT = 0.65
            S.flashCol = { 255, 198, 72 }
            local _, rBonus = calcRank(S.combo)
            if S.onSettle then
                local omen = S.omen or {}
                local tOut, dOut = S.onSettle({
                    chargeEn = ROOM_EN_COST,
                    tierBonus = math.min(2, 1 + rBonus + (omen.bonus or 0) + (S.parryBonus or 0)),
                    minTier = omen.minTier,
                    yieldMul = 1.75 + rBonus * 0.22,
                    fxX = 0.72,
                    fxY = 0.46,
                })
                recordSettleDrop(tOut, dOut, "领主通关")
                S.settledRooms = S.settledRooms + 1
            end
            S.phase = "cards"
            buildFlipCards()
            Audio.Play("sfx_victory")
        else
            completeRoom()
        end
    end
    DungeonLoot._refresh()
    return anyHit
end

function DungeonLoot.EnterNextRoom()
    if S.phase ~= "clear_door" then return false end
    if S.canAfford and not S.canAfford(ROOM_EN_COST, false) then
        Audio.Play("wb_alert")
        return false
    end
    local def = ROOM_DEFS[S.roomIdx] or ROOM_DEFS[1]
    if S.roomIdx ~= 4 and S.onSettle then
        local tOut, dOut = S.onSettle({
            chargeEn = S.roomIdx == 2 and 0 or ROOM_EN_COST,
            tierBonus = def.tierBonus or 0,
            yieldMul = def.yieldMul or 1.0,
            fxX = 0.85,
            fxY = 0.45,
        })
        if not tOut then
            -- 体力不足时安全直通结算翻牌，不卡死
            S.phase = "cards"
            buildFlipCards()
            DungeonLoot._refresh()
            return true
        end
        recordSettleDrop(tOut, dOut, def.name)
        S.settledRooms = S.settledRooms + 1
    end
    if S.roomIdx >= MAX_ROOMS then
        S.phase = "cards"
        buildFlipCards()
        DungeonLoot._refresh()
        return true
    end
    S.roomIdx = S.roomIdx + 1
    S.phase = "combat"
    S.hp = min(S.maxHp, S.hp + 15)
    S.mp = min(S.maxMp, S.mp + 25)
    spawnRoomMobs(S.roomIdx)
    Audio.Play("sfx_dash")
    DungeonLoot._refresh()
    return true
end

function DungeonLoot.FlipCard(cardIdx)
    if S.phase ~= "cards" then return false end
    local card = S.cards[cardIdx]
    if not card or card.flipped then return false end
    if card.row == 1 and S.topPicked then return false end
    if card.row == 2 and S.botPicked then return false end

    local _, rBonus = calcRank(S.combo)
    local charge = (card.row == 2) and 1 or 0
    if charge > 0 and S.canAfford and not S.canAfford(charge, false) then
        Audio.Play("wb_alert")
        return false
    end
    local bothDone = (card.row == 1 and true or S.topPicked) and (card.row == 2 and true or S.botPicked)
    local tier, drop = "purple", nil
    if S.onSettle then
        local colPos = ((cardIdx - 1) % 4)
        local tOut, dOut = S.onSettle({
            chargeEn = charge,
            tierBonus = math.min(2, (card.row == 2 and 1 or 0) + rBonus),
            minTier = (card.row == 2) and "gold" or "purple",
            yieldMul = card.row == 2 and 1.35 or 0.90,
            fxX = 0.20 + colPos * 0.20,
            fxY = card.row == 1 and 0.38 or 0.68,
            isRoundEnd = bothDone,
        })
        if not tOut then
            Audio.Play("wb_alert")
            return false
        end
        tier, drop = tOut, dOut
    end
    card.flipped = true
    if card.row == 1 then S.topPicked = true else S.botPicked = true end
    card.tier = tier or "purple"
    card.label = (drop and drop.name) or card.label
    card.amountText = (drop and drop.amount) and string.format("+%.1f万", drop.amount) or "+好货"
    recordSettleDrop(tier, drop, card.row == 2 and "深渊牌" or "金卡")
    Audio.Play(card.row == 2 and "wb_mythic" or "sfx_card_flip")

    if bothDone then
        S.phase = "done"
    end
    DungeonLoot._refresh()
    return true
end

function DungeonLoot.FlipNextCard()
    if S.phase ~= "cards" then return false end
    if not S.topPicked then return DungeonLoot.FlipCard(nextInt(1, 4)) end
    if not S.botPicked then return DungeonLoot.FlipCard(nextInt(5, 8)) end
    return false
end

function DungeonLoot.StartNewRun()
    if S.canAfford and not S.canAfford(ROOM_EN_COST, true) then
        Audio.Play("wb_alert")
        DungeonLoot._refresh()
        return false
    end
    local nextRun = (S.runIdx or 1) + 1
    DungeonLoot.Reset()
    S.runIdx = nextRun
    DungeonLoot._refresh()
    return true
end

function DungeonLoot.DodgeLeft()
    if S.phase ~= "combat" then return false end
    S.heroX = 0.16
    S.heroFrame = 1
    S.heroActT = 0.28
    if S.bossWarnT > 0 then
        S.parryBonus = min(2, (S.parryBonus or 0) + 1)
        S.lootBanner = {
            text = string.format("★ 极限闪避! 领主爆率+%d档!", S.parryBonus),
            col = { 96, 232, 255 },
            t = 2.0,
        }
    end
    S.bossWarnT = 0
    Audio.Play("sfx_dash")
    return true
end

function DungeonLoot.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "combat" then
        local bx, by, bw, bh = DungeonLoot.SkillBarRect(x, y, w, h)
        if wy >= by - 4 and wy <= by + bh + 6 and wx >= bx - 4 and wx <= bx + bw + 4 then
            for i = 1, 4 do
                local sx, sy, sw, sh = DungeonLoot.SkillBtnRect(i, x, y, w, h)
                if wx >= sx and wx <= sx + sw then
                    return DungeonLoot.CastSkill(i)
                end
            end
        end
        if S.bossWarnT > 0 and wx < x + w * 0.28 then
            return DungeonLoot.DodgeLeft()
        end
        return DungeonLoot.CastSkill(1)
    elseif S.phase == "clear_door" then
        return DungeonLoot.EnterNextRoom()
    elseif S.phase == "cards" then
        for i = 1, 8 do
            local cx, cy, cw, ch = DungeonLoot.CardRect(i, x, y, w, h)
            if wx >= cx and wx <= cx + cw and wy >= cy and wy <= cy + ch then
                return DungeonLoot.FlipCard(i)
            end
        end
        return DungeonLoot.FlipNextCard()
    elseif S.phase == "done" then
        return DungeonLoot.StartNewRun()
    end
    return false
end

function DungeonLoot.PrimaryAction()
    if S.phase == "combat" then
        if S.cds[4] <= 0 and S.mp >= 28 then return DungeonLoot.CastSkill(4)
        elseif S.cds[3] <= 0 and S.mp >= 18 then return DungeonLoot.CastSkill(3)
        elseif S.cds[2] <= 0 and S.mp >= 10 then return DungeonLoot.CastSkill(2)
        else return DungeonLoot.CastSkill(1) end
    elseif S.phase == "clear_door" then
        return DungeonLoot.EnterNextRoom()
    elseif S.phase == "cards" then
        return DungeonLoot.FlipNextCard()
    elseif S.phase == "done" then
        return DungeonLoot.StartNewRun()
    end
    return false
end

function DungeonLoot.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.phase ~= "done" then
        S.elapsedRunT = (S.elapsedRunT or 0) + step
    end
    if S.shakeT > 0 then S.shakeT = max(0, S.shakeT - step) end
    if S.flashT > 0 then S.flashT = max(0, S.flashT - step) end
    if S.lootBanner then
        S.lootBanner.t = S.lootBanner.t - step
        if S.lootBanner.t <= 0 then S.lootBanner = nil end
    end
    if S.floatPool then S.floatPool:Update(step) end

    for i = 1, 4 do
        if S.cds[i] > 0 then S.cds[i] = max(0, S.cds[i] - step) end
    end
    if S.heroActT > 0 then
        S.heroActT = max(0, S.heroActT - step)
        if S.heroActT == 0 then S.heroFrame = 0 end
    end
    if S.combo > 0 then
        S.comboTimer = S.comboTimer - step
        if S.comboTimer <= 0 then S.combo = 0 end
    end
    S.mp = min(S.maxMp, S.mp + step * 3.5)

    for i = #S.vfx, 1, -1 do
        local vf = S.vfx[i]
        vf.t = vf.t + step
        if vf.t >= vf.dur then table.remove(S.vfx, i) end
    end
    for i = #S.beams, 1, -1 do
        local bm = S.beams[i]
        bm.t = bm.t + step
        if bm.t >= bm.dur then table.remove(S.beams, i) end
    end

    if S.phase ~= "combat" then return end

    if S.bossWarnT > 0 then
        S.bossWarnT = S.bossWarnT - step
        if S.bossWarnT <= 0 and S.heroX > 0.24 then
            S.hp = max(12, S.hp - 18)
            S.shakeT = 0.22
            if S.floatPool then
                S.floatPool:Spawn("normal", -18, S.view.x + S.view.w * S.heroX, S.view.y + S.view.h * 0.45)
            end
        end
    end

    for _, m in ipairs(S.mobs) do
        if m.hp > 0 then
            if m.hitT > 0 then m.hitT = max(0, m.hitT - step) end
            if m.atkT > 0 then m.atkT = max(0, m.atkT - step) end
            if m.airT > 0 then m.airT = max(0, m.airT - step) end
            if not m.isPillar then
                m.atkCd = m.atkCd - step
                if m.atkCd <= 0 then
                    m.atkCd = m.isBoss and 5.2 or 3.6
                    m.atkT = 0.40
                    if m.isBoss then
                        S.bossWarnT = 1.6
                    else
                        S.hp = max(18, S.hp - 4)
                    end
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- 渲染（纯 2.5D DNF 原作视效：底栏血蓝双球技能坞 + 魔狱Boss条 + 格状牛头小地图 + 4+4翻牌）
-- ---------------------------------------------------------------------------
local function drawBossHornGlyph(nvg, cx, cy, col)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, cx - 4.5, cy - 3.5)
    nvgLineTo(nvg, cx - 2.5, cy - 0.5)
    nvgLineTo(nvg, cx + 2.5, cy - 0.5)
    nvgLineTo(nvg, cx + 4.5, cy - 3.5)
    nvgLineTo(nvg, cx + 3.2, cy + 2.8)
    nvgLineTo(nvg, cx, cy + 4.2)
    nvgLineTo(nvg, cx - 3.2, cy + 2.8)
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 245))
    nvgFill(nvg)
end

local function drawMinimap(nvg, x, y, w)
    local mapW, mapH = 92, 46
    local mx, my = x + w - mapW - 6, y + 6
    ManualUiChrome.DrawNineSlice(nvg, "dnf_slot", mx, my, mapW, mapH, nil, nil, nil, nil, 0.92)

    local cw, ch, gap = 14, 12, 2
    local ox = mx + 6
    local cy = my + 17
    -- 上下探索支路灰格（还原阿拉德地下城多分支网格）
    for _, br in ipairs({ { 3, -1 }, { 3, 1 } }) do
        local bx = ox + (br[1] - 1) * (cw + gap)
        local by = cy + br[2] * (ch + 1)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, bx + cw * 0.5, cy + ch * 0.5)
        nvgLineTo(nvg, bx + cw * 0.5, by + ch * 0.5)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(110, 128, 165, 130))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 2, by + 1, cw - 4, ch - 2, 1.5)
        nvgFillColor(nvg, nvgRGBA(32, 40, 58, 175))
        nvgFill(nvg)
    end

    for r = 1, MAX_ROOMS do
        local rx = ox + (r - 1) * (cw + gap)
        local ry = cy
        local cur = (r == S.roomIdx)
        local cleared = (r < S.roomIdx) or (cur and S.phase ~= "combat")
        if r < MAX_ROOMS then
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, rx + cw - 1, ry + ch * 0.5)
            nvgLineTo(nvg, rx + cw + gap + 1, ry + ch * 0.5)
            nvgStrokeWidth(nvg, 1.6)
            nvgStrokeColor(nvg, cleared and nvgRGBA(92, 212, 245, 210) or nvgRGBA(130, 155, 195, 160))
            nvgStroke(nvg)
        end
        ManualUiChrome.DrawNineSlice(nvg, cur and "raid_slot_gold" or "dnf_slot", rx, ry, cw, ch, nil, nil, nil, nil, cur and 1.0 or 0.88)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, rx + 2.5, ry + 2.5, cw - 5, ch - 5, 1.5)
        nvgFillColor(nvg, cur and nvgRGBA(255, 208, 72, 245)
            or (cleared and nvgRGBA(68, 208, 238, 225)
            or (r == MAX_ROOMS and nvgRGBA(198, 42, 56, 235) or nvgRGBA(36, 46, 66, 185))))
        nvgFill(nvg)
        if r == MAX_ROOMS then
            drawBossHornGlyph(nvg, rx + cw * 0.5, ry + ch * 0.5, { 255, 234, 214 })
        end
    end
end

local function drawDnfHud(nvg, x, y, w, t)
    -- 1. 左上雕花魔角 Boss 多管血条
    local focus = nil
    for _, m in ipairs(S.mobs) do
        if m.hp > 0 and (m.isBoss or m.isPillar or m.isElite) then focus = m; break end
    end
    if not focus then
        for _, m in ipairs(S.mobs) do if m.hp > 0 then focus = m; break end end
    end
    local fW = min(w * 0.56, 178)
    local fH = 52
    local fx, fy = x + 6, y + 4
    ManualUiChrome.DrawContain(nvg, "dnf_boss_bar_frame", fx, fy, fW, fH, 0.98)

    local def = ROOM_DEFS[S.roomIdx] or ROOM_DEFS[1]
    local targetName = (focus and (focus.isBoss and "紫晶领主" or (focus.isPillar and "深渊晶柱" or (focus.isElite and "熔岩精英" or "深渊魔物")))) or def.name
    local totalBars = (focus and focus.isBoss and 28) or (focus and focus.isPillar and 18) or 8
    local ratio = focus and max(0, min(1, focus.hp / max(1, focus.maxHp))) or 0
    local curBar = max(1, floor(ratio * totalBars + 0.999))
    local segFill = (ratio * totalBars) - (curBar - 1)
    if ratio >= 0.999 then segFill = 1 end
    if ratio <= 0 then curBar = 0; segFill = 0 end

    local barX = fx + fW * 0.365
    local barY = fy + fH * 0.42
    local barW = fW * 0.55
    local barH = max(7, floor(fH * 0.16))
    nvgBeginPath(nvg)
    nvgRect(nvg, barX, barY, barW, barH)
    nvgFillColor(nvg, nvgRGBA(16, 12, 22, 230))
    nvgFill(nvg)
    if curBar > 1 then
        nvgBeginPath(nvg)
        nvgRect(nvg, barX + 1, barY + 1, barW - 2, barH - 2)
        nvgFillColor(nvg, (curBar % 2 == 0) and nvgRGBA(210, 128, 42, 165) or nvgRGBA(168, 48, 172, 165))
        nvgFill(nvg)
    end
    if segFill > 0 then
        nvgBeginPath(nvg)
        nvgRect(nvg, barX + 1, barY + 1, max(3, (barW - 2) * segFill), barH - 2)
        nvgFillColor(nvg, (focus and focus.isPillar) and nvgRGBA(216, 108, 255, 250) or nvgRGBA(242, 68, 62, 250))
        nvgFill(nvg)
    end

    setFont(nvg, 9.2, { 255, 232, 186 }, 250)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, barX, fy + fH * 0.25, targetName, nil)
    setFont(nvg, 9.2, { 255, 212, 92 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + NVG_ALIGN_MIDDLE)
    nvgText(nvg, fx + fW * 0.94, fy + fH * 0.25, string.format("×%d", curBar), nil)

    local omen = S.omen
    setFont(nvg, 8.8, (omen and omen.col) or { 152, 212, 255 }, 240)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x + 10, fy + fH + 4, string.format("%d/%d %s", S.roomIdx, MAX_ROOMS, def.name), nil)

    -- 2. 右上 5 格牛头小地图
    drawMinimap(nvg, x, y, w)

    -- 3. 右中黄金羽翼 SSS 评分徽章 + 连击计数
    local rank, _, rCol = calcRank(S.combo)
    local pulse = (S.combo > 0) and (1 + 0.06 * sin(t * 9)) or 1
    local crW, crH = 66 * pulse, 46 * pulse
    local crX = x + w - crW * 0.5 - 38
    local crY = y + 54
    ManualUiChrome.DrawContain(nvg, "dnf_rank_crest", crX, crY, crW, crH, 0.96)
    setFont(nvg, floor(15.5 * pulse), rCol, 255)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, crX + crW * 0.5, crY + crH * 0.49, rank, nil)
    if S.combo > 0 then
        setFont(nvg, 10, { 255, 224, 118 }, 250)
        nvgText(nvg, crX + crW * 0.5, crY + crH + 7, string.format("%d连击", S.combo), nil)
    end
end

local function drawSkillBar(nvg, x, y, w, h)
    local dockX, dockY, dockW, dockH, orbD, bx, by, bw, bh = dockMetrics(x, y, w, h)
    ManualUiChrome.DrawNineSlice(nvg, "dnf_dock", dockX + 18, dockY + 1, dockW - 36, dockH - 2, nil, nil, nil, nil, 0.97)

    -- 底栏左红血球 / 右蓝魔球（经典阿拉德双晶球坞站）
    ManualUiChrome.DrawOrb(nvg, "dnf_orb_hp", dockX + 22, dockY + dockH * 0.5, orbD, S.hp / max(1, S.maxHp),
        { 238, 54, 68 }, { 120, 14, 24 }, tostring(floor(S.hp)), 9.5)
    ManualUiChrome.DrawOrb(nvg, "dnf_orb_mp", dockX + dockW - 22, dockY + dockH * 0.5, orbD, S.mp / max(1, S.maxMp),
        { 68, 174, 255 }, { 16, 62, 175 }, tostring(floor(S.mp)), 9.5)

    for i, sk in ipairs(SKILLS) do
        local sx, sy, sw, sh = DungeonLoot.SkillBtnRect(i, x, y, w, h)
        local ready = (S.cds[i] or 0) <= 0 and S.mp >= sk.mpCost
        ManualUiChrome.DrawSkillMedallion(nvg, {
            frameType = "nine",
            frameKey = "dnf_slot",
            iconSheet = SKILLS_SPR,
            iconIdx = i,
            cols = 2,
            rows = 2,
            x = sx,
            y = sy,
            w = sw,
            h = sh,
            iconPad = 6,
            ready = ready,
            keyText = sk.key,
            subText = ready and sk.name or string.format("%.1fs", S.cds[i]),
            subCol = ready and { 255, 240, 200 } or { 220, 228, 244 },
            subFontSize = 8.8,
        })
    end

    -- 最底疲劳/经验条
    local expW = dockW - 44
    local expX = dockX + 22
    local expY = dockY + dockH + 2
    local expPct = max(0.08, min(1.0, (S.settledRooms or 0) / 5 + 0.18))
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, expX, expY, expW, 7, 3)
    nvgFillColor(nvg, nvgRGBA(12, 14, 22, 232))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, expX + 1, expY + 1, max(6, (expW - 2) * expPct), 5, 2)
    nvgFillColor(nvg, nvgRGBA(246, 188, 62, 240))
    nvgFill(nvg)
    setFont(nvg, 7.5, { 248, 238, 206 }, 235)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, expX + expW * 0.5, expY + 3.5, "EXP / 疲劳值", nil)
end

local function drawCardsPhase(nvg, x, y, w, h, t)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(8, 10, 18, 185))
    nvgFill(nvg)

    -- 左上角 SSS 黄金羽翼奖章 + 耗时牌
    local rank, _, rCol = calcRank(S.combo)
    ManualUiChrome.DrawContain(nvg, "dnf_rank_crest", x + 8, y + 4, 52, 36, 0.98)
    setFont(nvg, 13, rCol, 255)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x + 34, y + 21, rank, nil)

    local secs = floor(S.elapsedRunT or 48)
    local timeStr = string.format("%02d:%02d", floor(secs / 60), secs % 60)
    ManualUiChrome.DrawNineSlice(nvg, "dnf_slot", x + 64, y + 12, 48, 20)
    setFont(nvg, 9.5, { 236, 242, 255 }, 245)
    nvgText(nvg, x + 88, y + 22, timeStr, nil)

    setFont(nvg, 12.5, { 255, 220, 102 }, 255)
    nvgText(nvg, x + w * 0.64, y + 22, S.phase == "done" and "翻牌完成 · 再刷一图" or "通关翻牌 · 上下各选1张", nil)

    -- 上下排分类行标（免费翻牌 / 深渊金牌）
    local _, c1y = DungeonLoot.CardRect(1, x, y, w, h)
    local _, c5y = DungeonLoot.CardRect(5, x, y, w, h)
    setFont(nvg, 9.5, { 255, 224, 138 }, 245)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x + 16, c1y - 10, "免费翻牌", nil)
    setFont(nvg, 9.5, { 226, 152, 255 }, 245)
    nvgText(nvg, x + 16, c5y - 10, "深渊金牌", nil)

    for i, card in ipairs(S.cards) do
        local cx, cy, cw, ch = DungeonLoot.CardRect(i, x, y, w, h)
        local rowLocked = (card.row == 1 and S.topPicked) or (card.row == 2 and S.botPicked)
        local col = card.flipped and (TIER_COL[card.tier] or TIER_COL.purple)
            or (card.row == 2 and { 236, 146, 255 } or { 255, 206, 84 })
        local cardAlpha = (rowLocked and not card.flipped) and 0.42 or 1.0

        if card.flipped then
            local frameKey = (card.row == 2) and "dnf_card_abyss" or "dnf_card_gold"
            ManualUiChrome.DrawStretch(nvg, frameKey, cx, cy, cw, ch, cardAlpha)
            nvgBeginPath(nvg)
            nvgCircle(nvg, cx + cw * 0.5, cy + ch * 0.40, min(cw, ch) * 0.30)
            nvgFillPaint(nvg, nvgRadialGradient(nvg, cx + cw * 0.5, cy + ch * 0.40, 2, min(cw, ch) * 0.30,
                nvgRGBA(col[1], col[2], col[3], 145), nvgRGBA(col[1], col[2], col[3], 0)))
            nvgFill(nvg)

            local iconSz = min(cw * 0.56, ch * 0.40)
            SpriteSheet.DrawGridIcon(nvg, DROPS_SPR, card.iconIdx, 2, 2,
                cx + (cw - iconSz) * 0.5, cy + ch * 0.13, iconSz, iconSz)
            setFont(nvg, 8.2, col, 255)
            nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            nvgText(nvg, cx + cw * 0.5, cy + ch - 25, card.label, nil)
            setFont(nvg, 9.2, { 255, 238, 130 }, 255)
            nvgText(nvg, cx + cw * 0.5, cy + ch - 13, card.amountText, nil)
        else
            if card.row == 1 then
                ManualUiChrome.DrawStretch(nvg, "dnf_card_back_q", cx, cy, cw, ch, cardAlpha)
            else
                ManualUiChrome.DrawStretch(nvg, "dnf_card_abyss", cx, cy, cw, ch, cardAlpha)
                ManualUiChrome.DrawNineSlice(nvg, "dnf_slot", cx + 8, cy + ch * 0.5 - 12, cw - 16, 24, nil, nil, nil, nil, cardAlpha)
                setFont(nvg, 10.5, { 255, 218, 108 }, rowLocked and 110 or 255)
                nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
                nvgText(nvg, cx + cw * 0.5, cy + ch * 0.5, "金牌", nil)
            end
            if not rowLocked and card.idx == S.hintCardIdx then
                local shimmer = 0.25 + 0.25 * sin((t or 0) * 4 + (card.idx or 1))
                ManualUiChrome.DrawNineSlice(nvg, "raid_slot_gold", cx - 1, cy - 1, cw + 2, ch + 2, nil, nil, nil, nil, shimmer + 0.35)
            end
        end
    end
end

function DungeonLoot.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    local def = ROOM_DEFS[S.roomIdx] or ROOM_DEFS[1]

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    local sx = (S.shakeT > 0) and sin(t * 72) * 5 * (S.shakeT / 0.26) or 0
    local sy = (S.shakeT > 0) and cos(t * 58) * 3 * (S.shakeT / 0.26) or 0
    nvgTranslate(nvg, sx, sy)

    UITheme.DrawImageFit(nvg, def.bg or BG_POWER, x, y, w, h, 1.0, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(8, 10, 18, 46))
    nvgFill(nvg)

    -- 史诗爆闪光柱 + 经典阿拉德橙框地面装备名牌
    for _, bm in ipairs(S.beams) do
        local u = 1 - (bm.t / bm.dur)
        if nvgGlobalCompositeOperation and NVG_LIGHTER then nvgGlobalCompositeOperation(nvg, NVG_LIGHTER) end
        nvgBeginPath(nvg)
        nvgRect(nvg, bm.x - 36, y, 72, h * 0.72)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, bm.x, y, bm.x, y + h * 0.72,
            nvgRGBA(bm.col[1], bm.col[2], bm.col[3], 10),
            nvgRGBA(bm.col[1], bm.col[2], bm.col[3], floor(215 * u))))
        nvgFill(nvg)
        if nvgGlobalCompositeOperation then nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER or 0) end

        if bm.tag then
            local py = y + h * 0.68
            local pw = min(132, max(88, #bm.tag * 4.5))
            ManualUiChrome.DrawNineSlice(nvg, "raid_slot_gold", bm.x - pw * 0.5, py, pw, 20, nil, nil, nil, nil, 0.96)
            setFont(nvg, 9.2, { 255, 198, 72 }, floor(255 * min(1, u * 2)))
            nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            nvgText(nvg, bm.x, py + 10, bm.tag, nil)
        end
    end

    if S.phase == "cards" or S.phase == "done" then
        drawCardsPhase(nvg, x, y, w, h, t)
        nvgRestore(nvg)
        return
    end

    -- 过图提示光圈与蓝色传送门标识
    if S.phase == "clear_door" then
        local px, py, pw, ph = DungeonLoot.PortalRect(x, y, w, h)
        local pulse = 0.75 + 0.25 * sin(t * 6)
        ManualUiChrome.DrawNineSlice(nvg, "raid_btn_blue", px, py + ph * 0.22, pw, 30, nil, nil, nil, nil, pulse)
        setFont(nvg, 11, { 226, 248, 255 }, 255)
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, px + pw * 0.5, py + ph * 0.22 + 15, (S.roomIdx >= MAX_ROOMS) and "翻牌 ›" or "进下房 ›", nil)

        for i, d in ipairs(S.drops) do
            local dx, dy = x + w * d.rx, y + h * d.ry
            SpriteSheet.DrawGridIcon(nvg, DROPS_SPR, (i % 2 == 0) and 3 or 2, 2, 2, dx - 15, dy - 15, 30, 30)
        end
    end

    -- Boss 预警地面红圈
    if S.bossWarnT > 0 then
        local wx = x + w * S.heroX
        local wy = y + h * 0.68
        nvgBeginPath(nvg)
        nvgEllipse(nvg, wx, wy, 44, 16)
        nvgFillColor(nvg, nvgRGBA(210, 48, 86, 85))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.8)
        nvgStrokeColor(nvg, nvgRGBA(255, 92, 128, 240))
        nvgStroke(nvg)
        setFont(nvg, 10, { 255, 224, 232 }, 255)
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, wx, wy + 22, "点左侧闪避 / Z上挑破招!", nil)
    end

    -- 怪物 / 深渊柱 / 领主序列帧
    for _, m in ipairs(S.mobs) do
        if m.hp > 0 then
            local mx = x + w * m.rx + (m.hitT > 0 and sin(t * 60) * 5 or 0)
            local my = y + h * m.ry - (m.airT > 0 and sin((m.airT / 0.45) * pi) * 26 or 0)
            local sz = m.isBoss and 152 or (m.isPillar and 144 or (m.isElite and 112 or 96))
            local frameIdx0 = 0
            if m.isPillar then
                frameIdx0 = 2
            elseif m.isBoss then
                frameIdx0 = (m.hitT > 0 and 5) or (m.atkT > 0 and 4 or 3)
            else
                frameIdx0 = (m.hitT > 0) and 1 or 0
            end
            SpriteSheet.DrawFrame(nvg, MOBS_SPR, frameIdx0, 3, 2, mx - sz * 0.5, my - sz * 0.52, sz, sz)

            -- 头顶血条
            local bw = m.isBoss and 92 or (m.isPillar and 78 or 52)
            local bx, by = mx - bw * 0.5, my - sz * 0.46
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, bx, by, bw, 6, 3)
            nvgFillColor(nvg, nvgRGBA(10, 12, 20, 220))
            nvgFill(nvg)
            local ratio = max(0, min(1, m.hp / max(1, m.maxHp)))
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, bx + 1, by + 1, max(2, (bw - 2) * ratio), 4, 2)
            nvgFillColor(nvg, m.isPillar and nvgRGBA(218, 122, 255, 245) or nvgRGBA(248, 72, 82, 245))
            nvgFill(nvg)
            if m.isPillar or m.isBoss then
                setFont(nvg, 9.5, { 255, 232, 160 }, 245)
                nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
                nvgText(nvg, mx, by - 7, m.isPillar and "深渊柱" or "紫晶领主", nil)
            end
        end
    end

    -- 红眼英雄序列帧
    local hx = x + w * S.heroX
    local hy = y + h * 0.56 - abs(sin(t * 3.8)) * 2
    local hSz = 132
    SpriteSheet.DrawFrame(nvg, HERO_SPR, S.heroFrame, 2, 2, hx - hSz * 0.5, hy - hSz * 0.52, hSz, hSz)

    -- 像素战斗刀光/爆闪特效
    for _, vf in ipairs(S.vfx) do
        local fi = floor((vf.t / vf.dur) * 15)
        local vsz = 112 * (vf.scale or 1)
        SpriteSheet.DrawAdditiveFrame(nvg, vf.sheet, fi, 4, 4, vf.x - vsz * 0.5, vf.y - vsz * 0.5, vsz, vsz)
    end

    if S.floatPool then S.floatPool:Render(nvg) end
    drawDnfHud(nvg, x, y, w, t)
    if S.phase == "combat" then drawSkillBar(nvg, x, y, w, h) end

    if S.lootBanner then
        local lb = S.lootBanner
        local a = min(1, lb.t * 1.8)
        local bw, bh = min(w - 28, 256), 28
        local bx, by = x + (w - bw) * 0.5, y + 54
        ManualUiChrome.DrawNineSlice(nvg, "dnf_slot", bx, by, bw, bh, nil, nil, nil, nil, 0.94 * a)
        setFont(nvg, 10, lb.col or TIER_COL.gold, floor(255 * a))
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, x + w * 0.5, by + bh * 0.5, lb.text, nil)
    end

    if S.flashT > 0 then
        local a = floor(105 * (S.flashT / 0.65))
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillColor(nvg, nvgRGBA(S.flashCol[1], S.flashCol[2], S.flashCol[3], a))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

return DungeonLoot
