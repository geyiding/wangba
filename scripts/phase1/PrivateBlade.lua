-- ============================================================================
-- PrivateBlade: 《一刀999·贪玩》热血传奇 · 5层打宝砍教主 + 满屏冲天光柱
--   * 5 层递进沙城Boss塔：猪洞七层 -> 祖玛阁 -> 赤月魔穴 -> 魔龙血域 -> 沙巴克皇宫
--   * 45° 等距殿堂底图 + 真序列帧屠龙战士/魔龙教主/祖玛卫士 + 红蓝双晶球 + 4 圆形绝学
--   * 施毒禁疗回血 + 躲红圈反击 + 开天斩 -999999 + 满屏 9~12 道冲天光柱点划扫捡
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local ManualUiChrome = require("ui/ManualUiChrome")
local Audio = require("core/AudioService")

local PrivateBlade = {}

local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi

local BG_SABAK  = "Textures/ui_hd/pc/scene_private.png"
local BG_MOLONG = "Textures/ui_hd/pc/scene_private_molong.jpg"
local HERO_SPR  = "Textures/ui_hd/pc/manual/priv_hero_sheet.png"
local BOSS_SPR  = "Textures/ui_hd/pc/manual/priv_boss_sheet.png"
local LOOT_SPR  = "Textures/ui_hd/pc/manual/priv_loot_sheet.png"
local SKILLS_SPR = "Textures/ui_hd/pc/manual/priv_skills_sheet.png"
local VFX_SLASH = "Textures/ui_hd/pc/vfx/vfx_slash.png"
local VFX_FIRE  = "Textures/ui_hd/pc/vfx/vfx_fire.png"
local VFX_BURST = "Textures/ui_hd/pc/vfx/vfx_burst.png"
local VFX_POIS  = "Textures/ui_hd/pc/vfx/vfx_poison.png"

local FLOOR_EN_COST = 2
local MAX_FLOORS = 5

local FLOORS = {
    { idx = 1, name = "猪洞七层·白野猪", bg = BG_SABAK,  bars = 3, bossHp = 2300, tierBonus = 0, yieldMul = 0.82 },
    { idx = 2, name = "祖玛阁·祖玛教主", bg = BG_SABAK,  bars = 3, bossHp = 3200, tierBonus = 1, yieldMul = 1.05 },
    { idx = 3, name = "赤月魔穴·血魔",   bg = BG_SABAK,  bars = 4, bossHp = 4300, tierBonus = 1, yieldMul = 1.32 },
    { idx = 4, name = "魔龙血域·魔龙神", bg = BG_MOLONG, bars = 4, bossHp = 5600, tierBonus = 2, yieldMul = 1.68 },
    { idx = 5, name = "沙巴克·终极教主", bg = BG_MOLONG, bars = 5, bossHp = 7200, tierBonus = 3, yieldMul = 2.28 },
}

local SKILLS = {
    { key = "fire",   name = "烈火", cd = 1.8, mpCost = 0,  dmg = 340, aoe = false, frame = 2, vfx = VFX_SLASH, col = { 255, 146, 54 } },
    { key = "half",   name = "半月", cd = 2.9, mpCost = 10, dmg = 420, aoe = true,  frame = 2, vfx = VFX_FIRE,  col = { 255, 212, 76 } },
    { key = "sky",    name = "开天", cd = 5.2, mpCost = 20, dmg = 920, aoe = true,  frame = 3, vfx = VFX_BURST, col = { 255, 76, 86 } },
    { key = "poison", name = "施毒", cd = 4.6, mpCost = 12, dmg = 210, aoe = false, frame = 1, vfx = VFX_POIS,  col = { 82, 232, 146 } },
}
PrivateBlade.SKILLS = SKILLS

local LOOT_CATALOG = {
    { iconIdx = 5, name = "金元宝",   tier = "gray",   col = { 232, 236, 245 }, w = 26 },
    { iconIdx = 4, name = "裁决之杖", tier = "blue",   col = { 86, 198, 255 },  w = 24 },
    { iconIdx = 3, name = "圣战宝甲", tier = "purple", col = { 214, 126, 255 }, w = 22 },
    { iconIdx = 6, name = "龙纹宝箱", tier = "purple", col = { 130, 238, 178 }, w = 14 },
    { iconIdx = 2, name = "麻痹特戒", tier = "gold",   col = { 255, 206, 72 },  w = 10 },
    { iconIdx = 1, name = "屠龙至尊", tier = "red",    col = { 255, 78, 92 },   w = 4  },
}

local TIER_RANK = { gray = 1, blue = 2, purple = 3, gold = 4, red = 5 }
local BAR_COLORS = {
    { 235, 62, 74 },
    { 255, 152, 56 },
    { 246, 214, 72 },
    { 92, 214, 128 },
    { 182, 118, 255 },
}

local S = {
    phase = "fight",     -- fight | loot | floor_choice | done
    floorIdx = 1,
    runIdx = 1,
    skillIdx = 1,
    hp = 100,
    maxHp = 100,
    mp = 100,
    maxMp = 100,
    cds = { 0, 0, 0, 0 },
    heroX = 0.25,
    heroFrame = 0,
    heroActT = 0,
    bossHp = 1800,
    bossMaxHp = 1800,
    bossFrame = 0,
    bossHitT = 0,
    bossAtkT = 0,
    poisonT = 0,
    poisonTickT = 0,
    guardHp = 480,
    guardMaxHp = 480,
    guardHitT = 0,
    warnT = 0,
    warnCd = 5.5,
    vfx = {},
    beams = {},          -- { rx, ry, startX, startY, t, popDur, picked, iconIdx, name, tier, col }
    pickedCount = 0,
    settledFloor = false,
    banked = false,
    isMutant = false,
    floorSummary = { gray = 0, blue = 0, purple = 0, gold = 0, red = 0, bestName = "" },
    dropBanner = nil,
    sysTicker = "[系统] 沙城魔龙殿刷新中!",
    shakeT = 0,
    flashT = 0,
    flashCol = { 255, 212, 72 },
    floatPool = NumberFont.CreateFloatPool(44),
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

local function nextFloat(lo, hi)
    local rng = S.rng
    if rng and rng.Next then return lo + rng:Next() * (hi - lo) end
    return lo + math.random() * (hi - lo)
end

local function setFont(nvg, size, col, a)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, size)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], a == nil and 255 or a))
end

local function setupFloor(idx)
    local fdef = FLOORS[idx] or FLOORS[1]
    S.floorIdx = idx
    S.phase = "fight"
    S.heroX = 0.25
    S.heroFrame = 0
    S.heroActT = 0
    local mChance = (idx >= 4 and 55) or (idx == 3 and 35) or 20
    S.isMutant = (nextInt(1, 100) <= mChance)
    S.bossMaxHp = floor(fdef.bossHp * (S.isMutant and 1.15 or 1.0))
    S.bossHp = S.bossMaxHp
    S.bossFrame = 0
    S.bossHitT = 0
    S.bossAtkT = 0
    S.poisonT = 0
    S.poisonTickT = 0
    S.guardMaxHp = 580 + idx * 180
    S.guardHp = S.guardMaxHp
    S.guardHitT = 0
    S.warnT = 0
    S.warnCd = 5.0
    S.beams = {}
    S.pickedCount = 0
    S.settledFloor = false
    S.banked = false
    S.floorSummary = { gray = 0, blue = 0, purple = 0, gold = 0, red = 0, bestName = "" }
    S.dropBanner = S.isMutant and {
        text = "★★ 变异红名教主降临! 必爆双极品光柱!!",
        col = { 255, 88, 98 },
        t = 2.6,
    } or nil
    S.sysTicker = S.isMutant
        and "[系统] 红名变异教主现身!"
        or string.format("[系统] %s刷新 · 必爆极品", (FLOORS[idx] and FLOORS[idx].name) or "魔龙殿")
end

local function rollLootEntry(floorBoost)
    local total = 0
    for _, item in ipairs(LOOT_CATALOG) do total = total + item.w end
    local r = nextFloat(0, total)
    local chosen = LOOT_CATALOG[1]
    for _, item in ipairs(LOOT_CATALOG) do
        r = r - item.w
        if r <= 0 then chosen = item; break end
    end
    -- 高层必有至少1-2道极品红/金光柱
    if floorBoost and chosen.tier == "gray" and nextInt(1, 100) <= 55 then
        chosen = LOOT_CATALOG[nextInt(5, 6)]
    end
    return chosen
end

local function spawnGroundPillars(tierFromSettle)
    local list = {}
    local sum = { gray = 0, blue = 0, purple = 0, gold = 0, red = 0, bestName = "" }
    local bestRank = 0
    local cnt = min(12, 8 + S.floorIdx + (S.isMutant and 1 or 0))
    for i = 1, cnt do
        local isHigh = (i == 1) or (i == 2 and (S.floorIdx >= 3 or S.isMutant))
        local item = rollLootEntry(isHigh)
        if i == 1 and (tierFromSettle == "red" or tierFromSettle == "gold") then
            item = LOOT_CATALOG[tierFromSettle == "red" and 6 or 5]
        elseif i == 2 and S.isMutant and (TIER_RANK[item.tier] or 1) < 4 then
            item = LOOT_CATALOG[nextInt(5, 6)]
        end
        sum[item.tier] = (sum[item.tier] or 0) + 1
        if (TIER_RANK[item.tier] or 1) > bestRank then
            bestRank = TIER_RANK[item.tier] or 1
            sum.bestName = item.name
        end
        local colN = ((i - 1) % 4)
        local rowN = floor((i - 1) / 4)
        local rx = min(0.88, max(0.16, 0.24 + colN * 0.19 + nextFloat(-0.04, 0.04)))
        local ry = min(0.76, max(0.42, 0.44 + rowN * 0.14 + nextFloat(-0.02, 0.02)))
        list[#list + 1] = {
            rx = rx,
            ry = ry,
            startX = 0.68,
            startY = 0.46,
            t = 0,
            popDur = 0.28 + (i % 3) * 0.06,
            picked = false,
            iconIdx = item.iconIdx,
            name = item.name,
            tier = item.tier,
            col = item.col,
        }
    end
    S.beams = list
    S.pickedCount = 0
    S.floorSummary = sum
    if sum.red > 0 then
        S.dropBanner = { text = "【全服播报】大红爆柱 · " .. sum.bestName .. "!!", col = { 255, 86, 98 }, t = 2.6 }
        S.sysTicker = "[系统] 爆出【" .. sum.bestName .. "】!"
    elseif sum.gold > 0 then
        S.dropBanner = { text = "【出极品】金色神装 · " .. sum.bestName .. "!", col = { 255, 214, 76 }, t = 2.4 }
        S.sysTicker = "[系统] 爆出【" .. sum.bestName .. "】!"
    elseif sum.purple > 0 then
        S.dropBanner = { text = "★ 紫光闪耀 · " .. sum.bestName, col = { 214, 132, 255 }, t = 2.0 }
        S.sysTicker = "[系统] 掉落紫装 " .. sum.bestName
    else
        S.dropBanner = { text = "本层仅出元宝散件 · 下层爆率↑", col = { 186, 206, 226 }, t = 1.8 }
        S.sysTicker = "[系统] 掉落元宝 · 下层爆率↑"
    end
end

function PrivateBlade._refresh()
    if S.onRefresh then S.onRefresh() end
end

function PrivateBlade.Reset()
    S.runIdx = 1
    S.skillIdx = 1
    S.hp = 100
    S.mp = 100
    S.cds = { 0, 0, 0, 0 }
    S.vfx = {}
    S.shakeT = 0
    S.flashT = 0
    S.floatPool = NumberFont.CreateFloatPool(44)
    S.banked = false
    setupFloor(1)
end

function PrivateBlade.GetState()
    return S
end

function PrivateBlade.SetCallbacks(onSettle, onRefresh, rng, canAfford)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAfford = canAfford
end

function PrivateBlade.OnExit()
    if S.phase == "loot" then
        PrivateBlade.SweepAllLoot()
    end
end

function PrivateBlade.GetHudStatus()
    local fdef = FLOORS[S.floorIdx] or FLOORS[1]
    local stTxt = string.format("%d/%d层·%s", S.floorIdx, MAX_FLOORS, fdef.name)
    if S.phase == "fight" then
        if S.warnT > 0 then
            return "教主怒击·点左侧闪避", "侧闪反击", "cyan"
        end
        local cta = (S.cds[3] <= 0 and S.mp >= 20) and "开天一击"
            or (S.poisonT <= 0.5 and S.cds[4] <= 0 and "施毒禁疗" or "烈火连砍")
        return stTxt, cta, "gold"
    elseif S.phase == "loot" then
        return string.format("光柱爆装 %d/%d", S.pickedCount, #S.beams), "一键扫光", "green"
    elseif S.phase == "floor_choice" then
        local canUp = (S.floorIdx < MAX_FLOORS) and (not S.canAfford or S.canAfford(FLOOR_EN_COST, true))
        return stTxt, canUp and "传送下层" or "回城落袋", canUp and "gold" or "green"
    elseif S.phase == "done" then
        return "沙巴克通关·大爆!", "再砍一轮", "gold"
    end
    return stTxt, "烈火连砍", "gold"
end

-- ---------------------------------------------------------------------------
-- 几何布局（底部 48px 传奇经典太极阴阳血蓝球 + 左右各 2 枚圆形技能）
-- ---------------------------------------------------------------------------
function PrivateBlade.SkillCircleCenter(idx, x, y, w, h)
    local cy = y + h - 24
    local cxMid = x + w * 0.5
    local offIn = min(51, max(41, w * 0.156))
    local offOut = min(92, max(75, w * 0.285))
    local offsets = { -offOut, -offIn, offIn, offOut }
    return cxMid + (offsets[idx] or 0), cy, 15.5
end

function PrivateBlade.ChoiceRects(x, y, w, h)
    local bw, bh = min(114, (w - 46) * 0.5), 34
    local gap = 12
    local sx = x + (w - bw * 2 - gap) * 0.5
    local sy = y + h * 0.62
    return {
        nextBtn = { x = sx, y = sy, w = bw, h = bh },
        bankBtn = { x = sx + bw + gap, y = sy, w = bw, h = bh },
    }
end

-- ---------------------------------------------------------------------------
-- 动作触发
-- ---------------------------------------------------------------------------
local function killBoss()
    local fdef = FLOORS[S.floorIdx] or FLOORS[1]
    S.bossHp = 0
    S.guardHp = 0
    S.warnT = 0
    S.flashT = 0.65
    S.flashCol = { 255, 206, 72 }
    S.shakeT = 0.34
    local settleTier = "gold"
    if S.onSettle and not S.settledFloor then
        local canCharge = (not S.canAfford) or S.canAfford(FLOOR_EN_COST)
        local tOut = S.onSettle({
            chargeEn = canCharge and FLOOR_EN_COST or 0,
            tierBonus = (fdef.tierBonus or 0) + (S.isMutant and 1 or 0),
            minTier = S.isMutant and "gold" or nil,
            yieldMul = canCharge and (fdef.yieldMul or 1.0) or 0.55,
            fxX = 0.72,
            fxY = 0.46,
        })
        if tOut then settleTier = tOut end
        S.settledFloor = true
    end
    S.phase = "loot"
    spawnGroundPillars(settleTier)
    Audio.Play("wb_mythic")
    PrivateBlade._refresh()
end

function PrivateBlade.CastSkill(idx)
    if S.phase ~= "fight" then return false end
    local sk = SKILLS[idx]
    if not sk then return false end
    if (S.cds[idx] or 0) > 0 or S.mp < sk.mpCost then
        if idx ~= 1 and (S.cds[1] or 0) <= 0 then
            idx = 1
            sk = SKILLS[1]
        else
            return false
        end
    end

    S.skillIdx = idx
    S.cds[idx] = sk.cd
    S.mp = min(S.maxMp, max(0, S.mp - sk.mpCost + (idx == 1 and 8 or 0)))
    S.heroX = 0.36
    S.heroFrame = sk.frame
    S.heroActT = 0.36

    local view = S.view
    local bx = view.x + view.w * 0.72
    local by = view.y + view.h * 0.52
    local isMega = (idx == 3)
    local dmg = floor(sk.dmg * (1 + (S.floorIdx - 1) * 0.14) + nextInt(-30, 50))
    S.bossHp = max(0, S.bossHp - dmg)
    S.bossHitT = 0.30
    S.bossFrame = 2

    if idx == 4 then
        S.poisonT = 6.0
        S.poisonTickT = 0.8
    elseif idx == 2 then
        local healAmt = 14
        S.hp = min(S.maxHp, S.hp + healAmt)
        if S.floatPool then
            S.floatPool:Spawn("heal", healAmt, view.x + view.w * S.heroX, view.y + view.h * 0.42)
        end
    end

    if (sk.aoe or S.guardHp > 0) and S.guardHp > 0 then
        local gDmg = floor(dmg * (sk.aoe and 0.9 or 0.4))
        S.guardHp = max(0, S.guardHp - gDmg)
        S.guardHitT = 0.28
    end

    -- 视觉超爽传奇跳字：将真实千级扣血视觉映射为 99999 / 999999 爽感大字，X 约束在画布内防右侧裁切
    local showDmg = (idx == 3) and 999999 or (idx == 1 and 99999 or dmg * 100)
    if S.floatPool then
        local popX = min(view.x + view.w - 86, max(view.x + 82, bx + nextInt(-26, -6)))
        S.floatPool:Spawn(idx == 4 and "poison" or "crit", -showDmg, popX, by - (idx == 4 and 18 or 42))
    end
    S.vfx[#S.vfx + 1] = { sheet = sk.vfx, x = bx, y = by - 8, t = 0, dur = 0.46, scale = isMega and 1.25 or 0.95 }
    S.shakeT = isMega and 0.30 or 0.14
    Audio.Play(isMega and "sfx_explosion" or "sfx_sword_clash")

    if S.bossHp <= 0 then
        killBoss()
    else
        PrivateBlade._refresh()
    end
    return true
end

function PrivateBlade.DodgeLeft()
    if S.phase ~= "fight" then return false end
    S.heroX = 0.16
    S.heroFrame = 1
    S.heroActT = 0.30
    S.warnT = 0
    S.cds[1] = 0 -- 闪避刷新烈火剑法
    Audio.Play("sfx_dash")
    PrivateBlade._refresh()
    return true
end

local function pickBeam(beam)
    if not beam or beam.picked then return false end
    beam.picked = true
    S.pickedCount = S.pickedCount + 1
    local allPicked = (S.pickedCount >= #S.beams)
    local isFinal = allPicked and (S.floorIdx >= MAX_FLOORS)
    if S.onSettle and (beam.tier == "red" or beam.tier == "gold" or beam.tier == "purple" or isFinal) then
        local bMul = (beam.tier == "red" and 0.55)
            or (beam.tier == "gold" and 0.35)
            or (beam.tier == "purple" and 0.20)
            or 0.15
        S.onSettle({
            chargeEn = 0,
            forceTier = beam.tier,
            yieldMul = bMul,
            fxX = beam.rx or 0.65,
            fxY = beam.ry or 0.52,
            fxLabel = beam.name,
            isRoundEnd = isFinal,
        })
    end
    Audio.Play((beam.tier == "red" or beam.tier == "gold") and "wb_bigdrop" or "wb_cash")
    if allPicked then
        -- 全部捡完
        if S.floorIdx >= MAX_FLOORS then
            S.phase = "done"
        else
            S.phase = "floor_choice"
        end
    end
    PrivateBlade._refresh()
    return true
end

function PrivateBlade.PickLootAt(wx, wy, x, y, w, h, radius)
    if S.phase ~= "loot" then return false end
    local rHit = radius or 24
    local hitAny = false
    for _, bm in ipairs(S.beams) do
        if not bm.picked then
            local bx, by = x + w * bm.rx, y + h * bm.ry
            local dx, dy = wx - bx, wy - by
            if dx * dx + dy * dy <= rHit * rHit then
                if pickBeam(bm) then hitAny = true end
            end
        end
    end
    return hitAny
end

function PrivateBlade.SweepAllLoot()
    if S.phase ~= "loot" then return false end
    local anyPicked = false
    for _, bm in ipairs(S.beams) do
        if not bm.picked then
            if pickBeam(bm) then anyPicked = true end
        end
    end
    if not anyPicked and S.phase == "loot" then
        S.pickedCount = #S.beams
        Audio.Play("wb_bigdrop")
        if S.floorIdx >= MAX_FLOORS then
            S.phase = "done"
        else
            S.phase = "floor_choice"
        end
        PrivateBlade._refresh()
    end
    return true
end

function PrivateBlade.NextFloor()
    if S.phase ~= "floor_choice" then return false end
    if S.floorIdx >= MAX_FLOORS then
        S.phase = "done"
        PrivateBlade._refresh()
        return true
    end
    if S.canAfford and not S.canAfford(FLOOR_EN_COST, true) then
        return PrivateBlade.BankAndFinish()
    end
    setupFloor(S.floorIdx + 1)
    S.hp = min(S.maxHp, S.hp + 20)
    S.mp = min(S.maxMp, S.mp + 30)
    Audio.Play("wb_eat")
    PrivateBlade._refresh()
    return true
end

function PrivateBlade.BankAndFinish()
    if S.phase ~= "floor_choice" and S.phase ~= "done" then return false end
    if not S.banked and S.onSettle then
        S.banked = true
        S.onSettle({
            chargeEn = 0,
            tierBonus = min(2, S.floorIdx - 1),
            yieldMul = 0.25 * S.floorIdx,
            fxX = 0.5,
            fxY = 0.5,
            isRoundEnd = true,
        })
    end
    if S.canAfford and not S.canAfford(FLOOR_EN_COST, true) then
        S.phase = "done"
        Audio.Play("wb_cash")
        PrivateBlade._refresh()
        return false
    end
    local nextRun = (S.runIdx or 1) + 1
    setupFloor(1)
    S.banked = false
    S.runIdx = nextRun
    Audio.Play("wb_cash")
    PrivateBlade._refresh()
    return true
end

function PrivateBlade.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "fight" then
        for i = 1, 4 do
            local cx, cy, cr = PrivateBlade.SkillCircleCenter(i, x, y, w, h)
            local dx, dy = wx - cx, wy - cy
            if dx * dx + dy * dy <= (cr + 8) * (cr + 8) then
                return PrivateBlade.CastSkill(i)
            end
        end
        if S.warnT > 0 and wx < x + w * 0.30 then
            return PrivateBlade.DodgeLeft()
        end
        return PrivateBlade.CastSkill(1)
    elseif S.phase == "loot" then
        if PrivateBlade.PickLootAt(wx, wy, x, y, w, h, 26) then
            return true
        end
        return PrivateBlade.SweepAllLoot()
    elseif S.phase == "floor_choice" then
        local rects = PrivateBlade.ChoiceRects(x, y, w, h)
        local b1, b2 = rects.nextBtn, rects.bankBtn
        if wx >= b1.x and wx <= b1.x + b1.w and wy >= b1.y and wy <= b1.y + b1.h then
            return PrivateBlade.NextFloor()
        elseif wx >= b2.x and wx <= b2.x + b2.w and wy >= b2.y and wy <= b2.y + b2.h then
            return PrivateBlade.BankAndFinish()
        end
        return PrivateBlade.NextFloor()
    elseif S.phase == "done" then
        return PrivateBlade.BankAndFinish()
    end
    return false
end

function PrivateBlade.OnPointerMove(wx, wy, x, y, w, h)
    if S.phase == "loot" then
        return PrivateBlade.PickLootAt(wx, wy, x, y, w, h, 28)
    end
    return false
end

function PrivateBlade.PrimaryAction()
    if S.phase == "fight" then
        if S.cds[3] <= 0 and S.mp >= 20 then return PrivateBlade.CastSkill(3)
        elseif S.poisonT <= 0.5 and S.cds[4] <= 0 and S.mp >= 12 then return PrivateBlade.CastSkill(4)
        elseif S.cds[2] <= 0 and S.mp >= 10 then return PrivateBlade.CastSkill(2)
        else return PrivateBlade.CastSkill(1) end
    elseif S.phase == "loot" then
        return PrivateBlade.SweepAllLoot()
    elseif S.phase == "floor_choice" then
        return PrivateBlade.NextFloor()
    elseif S.phase == "done" then
        return PrivateBlade.BankAndFinish()
    end
    return false
end

function PrivateBlade.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.shakeT > 0 then S.shakeT = max(0, S.shakeT - step) end
    if S.flashT > 0 then S.flashT = max(0, S.flashT - step) end
    if S.dropBanner then
        S.dropBanner.t = S.dropBanner.t - step
        if S.dropBanner.t <= 0 then S.dropBanner = nil end
    end
    if S.floatPool then S.floatPool:Update(step) end

    for i = 1, 4 do
        if S.cds[i] > 0 then S.cds[i] = max(0, S.cds[i] - step) end
    end
    if S.heroActT > 0 then
        S.heroActT = max(0, S.heroActT - step)
        if S.heroActT == 0 then
            S.heroFrame = 0
            S.heroX = 0.25
        end
    end
    S.mp = min(S.maxMp, S.mp + step * 4.0)

    for i = #S.vfx, 1, -1 do
        local vf = S.vfx[i]
        vf.t = vf.t + step
        if vf.t >= vf.dur then table.remove(S.vfx, i) end
    end

    if S.phase == "loot" then
        for _, bm in ipairs(S.beams) do
            if bm.t < bm.popDur then bm.t = min(bm.popDur, bm.t + step) end
        end
        return
    end

    if S.phase ~= "fight" then return end

    if S.bossHitT > 0 then
        S.bossHitT = max(0, S.bossHitT - step)
        if S.bossHitT == 0 then S.bossFrame = 0 end
    end
    if S.bossAtkT > 0 then
        S.bossAtkT = max(0, S.bossAtkT - step)
        if S.bossAtkT == 0 then S.bossFrame = 0 end
    end
    if S.guardHitT > 0 then S.guardHitT = max(0, S.guardHitT - step) end

    -- 施毒禁疗与持续跳毒
    if S.poisonT > 0 then
        S.poisonT = max(0, S.poisonT - step)
        S.poisonTickT = S.poisonTickT - step
        if S.poisonTickT <= 0 and S.bossHp > 0 then
            S.poisonTickT = 0.85
            local pDmg = 85 + S.floorIdx * 25
            S.bossHp = max(1, S.bossHp - pDmg)
            if S.floatPool then
                S.floatPool:Spawn("poison", -(pDmg * 80), S.view.x + S.view.w * 0.72, S.view.y + S.view.h * 0.36)
            end
        end
    elseif S.bossHp > 0 and S.bossHp < S.bossMaxHp then
        -- 没上毒时教主微幅回血，鼓励玩家挂毒
        S.bossHp = min(S.bossMaxHp, S.bossHp + S.bossMaxHp * 0.018 * step)
    end

    -- 教主重击红圈预警
    S.warnCd = S.warnCd - step
    if S.warnCd <= 0 and S.warnT <= 0 then
        S.warnT = 1.85
        S.warnCd = 6.2
        S.bossFrame = 1
        S.bossAtkT = 0.55
    end
    if S.warnT > 0 then
        S.warnT = S.warnT - step
        if S.warnT <= 0 and S.heroX > 0.20 then
            S.hp = max(15, S.hp - 16)
            S.shakeT = 0.24
            if S.floatPool then
                S.floatPool:Spawn("normal", -16, S.view.x + S.view.w * S.heroX, S.view.y + S.view.h * 0.48)
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- 渲染（沙城 / 魔龙大殿 + 多管教主血条 + 双晶球4圆技 + 满屏冲天光柱）
-- ---------------------------------------------------------------------------
local function drawBossHpBar(nvg, x, y, w, fdef)
    local bw = min(w - 116, 194)
    local bx, by = x + (w - bw) * 0.5 - 14, y + 6
    local bars = fdef.bars or 3
    local ratio = max(0, min(1, S.bossHp / max(1, S.bossMaxHp)))
    local totalUnits = ratio * bars
    local activeIdx = min(bars, max(1, floor(totalUnits) + ((totalUnits % 1 > 0 or totalUnits == 0) and 1 or 0)))
    if totalUnits == bars then activeIdx = bars end
    local curFill = totalUnits - (activeIdx - 1)
    if curFill > 1 then curFill = 1 end
    if ratio <= 0 then curFill = 0 end

    setFont(nvg, 10, { 255, 222, 132 }, 255)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, bx + bw * 0.5, by + 4, string.format("%s ×%d", fdef.name, activeIdx), nil)

    local barY = by + 13
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, barY, bw, 11, 4)
    nvgFillColor(nvg, nvgRGBA(18, 12, 16, 236))
    nvgFill(nvg)
    if activeIdx > 1 then
        local backC = BAR_COLORS[((activeIdx - 2) % #BAR_COLORS) + 1]
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 2, barY + 2, bw - 4, 7, 3)
        nvgFillColor(nvg, nvgRGBA(backC[1], backC[2], backC[3], 170))
        nvgFill(nvg)
    end
    local fgC = BAR_COLORS[((activeIdx - 1) % #BAR_COLORS) + 1]
    if curFill > 0 then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 2, barY + 2, max(4, (bw - 4) * curFill), 7, 3)
        nvgFillColor(nvg, nvgRGBA(fgC[1], fgC[2], fgC[3], 252))
        nvgFill(nvg)
    end
    -- 传奇雕花双龙压金血条外壳
    ManualUiChrome.DrawStretch(nvg, "leg_boss_bar", bx - 14, barY - 10, bw + 28, 31, 0.98)

    if S.poisonT > 0 then
        setFont(nvg, 9.2, { 96, 240, 152 }, 250)
        nvgText(nvg, bx + bw * 0.5, barY + 22, string.format("施毒禁疗 %.1fs", S.poisonT), nil)
    elseif S.isMutant then
        setFont(nvg, 9.0, { 255, 110, 118 }, 245)
        nvgText(nvg, bx + bw * 0.5, barY + 22, "★ 变异红名教主 · 必爆双金/红柱!", nil)
    else
        setFont(nvg, 8.6, { 228, 210, 168 }, 220)
        nvgText(nvg, bx + bw * 0.5, barY + 22, "必爆：麻痹特戒 / 屠龙至尊", nil)
    end
end

local function drawMiniHallMap(nvg, x, y, w)
    local mw, mh = 52, 42
    local mx, my = x + w - mw - 6, y + 6
    ManualUiChrome.DrawNineSlice(nvg, "leg_panel", mx, my, mw, mh, nil, nil, nil, nil, 0.92)
    nvgBeginPath(nvg)
    nvgRect(nvg, mx + 6, my + 6, mw - 12, mh - 18)
    nvgFillColor(nvg, nvgRGBA(18, 12, 12, 210))
    nvgFill(nvg)
    -- 我方金点 & 教主红点
    nvgBeginPath(nvg)
    nvgCircle(nvg, mx + 16, my + 19, 2.8)
    nvgFillColor(nvg, nvgRGBA(110, 236, 130, 255))
    nvgFill(nvg)
    if S.bossHp > 0 then
        nvgBeginPath(nvg)
        nvgCircle(nvg, mx + mw - 15, my + 16, 3.2)
        nvgFillColor(nvg, nvgRGBA(255, 76, 86, 255))
        nvgFill(nvg)
    end
    setFont(nvg, 7.6, { 216, 206, 178 }, 225)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, mx + mw * 0.5, my + mh - 7, string.format("12%d,145", S.floorIdx or 1), nil)
end

local function drawLegendHud(nvg, x, y, w, h)
    -- 1. 左下角[系统]滚字爆装提示条（高还原经典微端左下信息区）
    local tkW = min(w * 0.54, 172)
    local tkX, tkY = x + 6, y + h - 72
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, tkX, tkY, tkW, 19, 4)
    nvgFillColor(nvg, nvgRGBA(10, 8, 8, 178))
    nvgFill(nvg)
    setFont(nvg, 8.6, { 255, 196, 86 }, 248)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, tkX + 6, tkY + 9.5, S.sysTicker or "[系统] 魔龙殿爆装中", nil)

    -- 2. 底部双龙青铜坞底座
    local dockW = min(w - 6, 304)
    local dockH = 44
    local dockX = x + (w - dockW) * 0.5
    local dockY = y + h - dockH - 2
    ManualUiChrome.DrawStretch(nvg, "leg_dock_bar", dockX, dockY, dockW, dockH, 0.98)

    -- 3. 左右各 2 枚绝学圆环键
    for i, sk in ipairs(SKILLS) do
        local cx, cy, cr = PrivateBlade.SkillCircleCenter(i, x, y, w, h)
        local ready = (S.cds[i] or 0) <= 0 and S.mp >= sk.mpCost
        local d = cr * 2 + 4
        ManualUiChrome.DrawSkillMedallion(nvg, {
            frameType = "circle",
            frameKey = "leg_skill_ring",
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
            subCol = ready and { 255, 242, 206 } or { 225, 232, 245 },
            subFontSize = 8.8,
        })
    end

    -- 4. 底栏正中经典太极阴阳血蓝球（左红HP / 右蓝MP）
    local cxMid = x + w * 0.5
    local orbY = y + h - 26
    ManualUiChrome.DrawContain(nvg, "leg_yinyang_orb", cxMid - 24, orbY - 24, 48, 48, 1.0)
    setFont(nvg, 7.8, { 255, 224, 218 }, 245)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + NVG_ALIGN_MIDDLE)
    nvgText(nvg, cxMid - 2, orbY + 12, tostring(floor(S.hp)), nil)
    setFont(nvg, 7.8, { 206, 238, 255 }, 245)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgText(nvg, cxMid + 2, orbY + 12, tostring(floor(S.mp)), nil)
end

local function drawLootPillars(nvg, x, y, w, h, t)
    local unpicked = 0
    for _, bm in ipairs(S.beams) do
        if not bm.picked then
            unpicked = unpicked + 1
            local ease = 1 - (1 - min(1, bm.t / bm.popDur)) ^ 2
            local ix = x + w * (bm.startX + (bm.rx - bm.startX) * ease)
            local iy = y + h * (bm.startY + (bm.ry - bm.startY) * ease) - sin(ease * pi) * 24
            local col = bm.col
            local isBig = (bm.tier == "red" or bm.tier == "gold")
            local beamW = isBig and 22 or 12

            -- 满屏冲天光柱（直接拉通至画面顶端）
            if ease > 0.72 then
                if nvgGlobalCompositeOperation and NVG_LIGHTER then nvgGlobalCompositeOperation(nvg, NVG_LIGHTER) end
                local pulse = 0.78 + 0.22 * sin(t * 7 + bm.rx * 12)
                nvgBeginPath(nvg)
                nvgRect(nvg, ix - beamW * 0.5, y, beamW, iy - y + 6)
                nvgFillPaint(nvg, nvgLinearGradient(nvg, ix, y, ix, iy,
                    nvgRGBA(col[1], col[2], col[3], 6),
                    nvgRGBA(col[1], col[2], col[3], floor((isBig and 215 or 145) * pulse))))
                nvgFill(nvg)
                nvgBeginPath(nvg)
                nvgRect(nvg, ix - 2, y, 4, iy - y)
                nvgFillColor(nvg, nvgRGBA(255, 255, 240, floor((isBig and 165 or 95) * pulse)))
                nvgFill(nvg)
                nvgBeginPath(nvg)
                nvgEllipse(nvg, ix, iy + 8, isBig and 18 or 12, 6)
                nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(160 * pulse)))
                nvgFill(nvg)
                if nvgGlobalCompositeOperation then nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER or 0) end
            end

            local iconSz = isBig and 34 or 26
            SpriteSheet.DrawGridIcon(nvg, LOOT_SPR, bm.iconIdx, 3, 2,
                ix - iconSz * 0.5, iy - iconSz * 0.5, iconSz, iconSz)

            -- 传奇招牌黑底高对比地面装备名牌
            if isBig or bm.tier == "purple" or bm.tier == "blue" then
                local tagW = isBig and 58 or 48
                nvgBeginPath(nvg)
                nvgRect(nvg, ix - tagW * 0.5, iy - 28, tagW, 14)
                nvgFillColor(nvg, nvgRGBA(10, 8, 12, 222))
                nvgFill(nvg)
                setFont(nvg, isBig and 9.2 or 8.2, col, 255)
                nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
                nvgText(nvg, ix, iy - 21, bm.name, nil)
            end
        end
    end

    ManualUiChrome.DrawNineSlice(nvg, "leg_panel", x + w * 0.14, y + 6, w * 0.72, 30, nil, nil, nil, nil, 0.94)
    setFont(nvg, 11.5, { 255, 224, 96 }, 255)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, x + w * 0.5, y + 21, string.format("光柱满屏! 点划拾取 (%d件)", unpicked), nil)
end

local function drawFloorChoice(nvg, x, y, w, h)
    local bw, bh = min(w * 0.84, 276), 144
    local cx, cy = x + w * 0.5, y + h * 0.5
    ManualUiChrome.DrawNineSlice(nvg, "leg_panel", cx - bw * 0.5, cy - bh * 0.5, bw, bh, nil, nil, nil, nil, 0.98)

    local sum = S.floorSummary or {}
    local haulStr = string.format("本层爆出：%d大红 · %d金装 · %d紫装", sum.red or 0, sum.gold or 0, sum.purple or 0)
    local nextDef = FLOORS[S.floorIdx + 1]
    local canUp = nextDef and (not S.canAfford or S.canAfford(FLOOR_EN_COST, true))
    local subStr = S.phase == "done"
        and "神装满包 · 点下方再砍一轮"
        or (canUp and string.format("下层[%s] 红柱↑ · 耗%d精", nextDef.name, FLOOR_EN_COST) or "精力见底 · 点下方回城安全落袋")

    setFont(nvg, 14, { 255, 218, 96 }, 255)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgText(nvg, cx, cy - 42, S.phase == "done" and "沙巴克通关 · 全场清扫!" or string.format("第 %d 层教主已爆光柱", S.floorIdx), nil)
    setFont(nvg, 10.5, ((sum.red or 0) > 0 and { 255, 108, 118 } or ((sum.gold or 0) > 0 and { 255, 224, 112 } or { 208, 222, 242 })), 248)
    nvgText(nvg, cx, cy - 22, haulStr, nil)
    setFont(nvg, 10, { 216, 226, 242 }, 235)
    nvgText(nvg, cx, cy - 4, subStr, nil)

    if S.phase == "floor_choice" then
        local rects = PrivateBlade.ChoiceRects(x, y, w, h)
        local function drawChoiceBtn(r, text, btnKey)
            ManualUiChrome.DrawNineSlice(nvg, btnKey, r.x, r.y, r.w, r.h)
            setFont(nvg, 11.5, { 255, 248, 232 }, 255)
            nvgText(nvg, r.x + r.w * 0.5, r.y + r.h * 0.5, text, nil)
        end
        drawChoiceBtn(rects.nextBtn, "传送下层", "leg_btn")
        drawChoiceBtn(rects.bankBtn, "回城落袋", "mhxy_btn_gold")
    end
end

function PrivateBlade.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    local fdef = FLOORS[S.floorIdx] or FLOORS[1]

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    local sx = (S.shakeT > 0) and sin(t * 76) * 5.5 * (S.shakeT / 0.34) or 0
    local sy = (S.shakeT > 0) and cos(t * 62) * 3.5 * (S.shakeT / 0.34) or 0
    nvgTranslate(nvg, sx, sy)

    UITheme.DrawImageFit(nvg, fdef.bg or BG_SABAK, x, y, w, h, 1.0, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(12, 8, 8, 56))
    nvgFill(nvg)

    if S.phase == "fight" then
        -- 教主重击地面红圈
        if S.warnT > 0 then
            local wx, wy = x + w * S.heroX, y + h * 0.66
            nvgBeginPath(nvg)
            nvgEllipse(nvg, wx, wy, 44, 16)
            nvgFillColor(nvg, nvgRGBA(225, 38, 48, 95))
            nvgFill(nvg)
            nvgStrokeWidth(nvg, 1.8)
            nvgStrokeColor(nvg, nvgRGBA(255, 112, 92, 245))
            nvgStroke(nvg)
            setFont(nvg, 10, { 255, 230, 198 }, 255)
            nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            nvgText(nvg, wx, wy + 22, "点左侧空地闪避!", nil)
        end

        -- 祖玛卫士护卫（站 Boss 前下方）
        if S.guardHp > 0 then
            local gx = x + w * 0.56 + (S.guardHitT > 0 and 4 or 0)
            local gy = y + h * 0.62
            SpriteSheet.DrawFrame(nvg, BOSS_SPR, 3, 2, 2, gx - 48, gy - 50, 96, 96)
        end

        -- 魔龙/沙巴克教主 + 头顶红条名牌
        if S.bossHp > 0 then
            local bx = x + w * 0.74 + (S.bossHitT > 0 and sin(t * 65) * 5 or 0)
            local by = y + h * 0.50
            if S.isMutant then
                nvgBeginPath(nvg)
                nvgEllipse(nvg, bx, by + 34, 48, 16)
                nvgFillColor(nvg, nvgRGBA(255, 58, 72, floor(82 + 42 * sin(t * 6))))
                nvgFill(nvg)
            end
            SpriteSheet.DrawFrame(nvg, BOSS_SPR, S.bossFrame, 2, 2, bx - 74, by - 76, 148, 148)
            nvgBeginPath(nvg)
            nvgRect(nvg, bx - 27, by - 58, 54, 5)
            nvgFillColor(nvg, nvgRGBA(12, 10, 14, 220))
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgRect(nvg, bx - 26, by - 57, max(3, 52 * (S.bossHp / max(1, S.bossMaxHp))), 3)
            nvgFillColor(nvg, nvgRGBA(236, 56, 68, 250))
            nvgFill(nvg)
            setFont(nvg, 8.8, { 255, 198, 180 }, 245)
            nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            nvgText(nvg, bx, by - 66, fdef.name:match("·(.+)") or fdef.name, nil)
        end

        -- 屠龙战士序列帧 + 头顶沙城称号与绿血条
        local hx = x + w * S.heroX
        local hy = y + h * 0.54 - abs(sin(t * 3.5)) * 2
        SpriteSheet.DrawFrame(nvg, HERO_SPR, S.heroFrame, 2, 2, hx - 66, hy - 68, 132, 132)
        nvgBeginPath(nvg)
        nvgRect(nvg, hx - 23, hy - 54, 46, 6)
        nvgFillColor(nvg, nvgRGBA(10, 14, 14, 220))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, hx - 22, hy - 53, max(3, 44 * (S.hp / max(1, S.maxHp))), 3)
        nvgFillColor(nvg, nvgRGBA(68, 228, 112, 250))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, hx - 22, hy - 49.5, max(2, 44 * (S.mp / max(1, S.maxMp))), 1.5)
        nvgFillColor(nvg, nvgRGBA(76, 178, 255, 240))
        nvgFill(nvg)
        setFont(nvg, 8.5, { 255, 214, 88 }, 250)
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, hx, hy - 63, "[沙城霸主]", nil)

        for _, vf in ipairs(S.vfx) do
            local fi = floor((vf.t / vf.dur) * 15)
            local vsz = 116 * (vf.scale or 1)
            SpriteSheet.DrawAdditiveFrame(nvg, vf.sheet, fi, 4, 4, vf.x - vsz * 0.5, vf.y - vsz * 0.5, vsz, vsz)
        end

        if S.floatPool then S.floatPool:Render(nvg) end
        drawBossHpBar(nvg, x, y, w, fdef)
        drawMiniHallMap(nvg, x, y, w)
        drawLegendHud(nvg, x, y, w, h)
    elseif S.phase == "loot" then
        local hx = x + w * 0.22
        local hy = y + h * 0.54
        SpriteSheet.DrawFrame(nvg, HERO_SPR, 0, 2, 2, hx - 58, hy - 60, 116, 116)
        drawLootPillars(nvg, x, y, w, h, t)
    else
        drawFloorChoice(nvg, x, y, w, h)
    end

    if S.dropBanner and S.phase ~= "floor_choice" then
        local db = S.dropBanner
        local a = min(1, db.t * 1.8)
        local bw, bh = min(w - 28, 252), 28
        local bx, by = x + (w - bw) * 0.5, y + 48
        ManualUiChrome.DrawNineSlice(nvg, "leg_panel", bx, by, bw, bh, nil, nil, nil, nil, 0.94 * a)
        setFont(nvg, 10, db.col or { 255, 224, 96 }, floor(255 * a))
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgText(nvg, x + w * 0.5, by + bh * 0.5, db.text, nil)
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

return PrivateBlade
