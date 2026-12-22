-- ============================================================================
-- PcMiniPlayStage: 电脑显示器内嵌 6 款高波动礼袋手操舞台（零切屏 · 无脑爽感）
--   * 点击电脑画面任意游戏即可缩放展开；支持直接点选格盘宝箱 / 连点残血斩杀
--   * 每次拆封/斩杀必爆高落差礼袋（白/蓝/紫/金/大红光柱）+ 金币飞入累计特效 + 5秒读条
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local MiniPlayEngine = require("phase1/MiniPlayEngine")
local Work = require("phase1/Work")
local State = require("core/State")
local Audio = require("core/AudioService")
local GameEngine = require("core/GameEngine")
local RaidScavenge = require("phase1/RaidScavenge")
local DungeonLoot = require("phase1/DungeonLoot")
local PrivateBlade = require("phase1/PrivateBlade")
local MobaLane = require("phase1/MobaLane")
local FantasyTurn = require("phase1/FantasyTurn")
local LivePkStage = require("phase1/LivePkStage")
local ArcadeTetris = require("phase1/ArcadeTetris")
local ArcadeSiege  = require("phase1/ArcadeSiege")
local ArcadeMiner  = require("phase1/ArcadeMiner")
local ArcadeMerge  = require("phase1/ArcadeMerge")
local ArcadeMatch3 = require("phase1/ArcadeMatch3")
local ArcadeBrick  = require("phase1/ArcadeBrick")
local ManualUiChrome = require("ui/ManualUiChrome")
local ManualPlay = require("phase1/ManualPlay")
local Needs = require("phase1/Needs")
local GameAlgoService = require("core/GameAlgoService")

local PcMiniPlayStage = {}

-- 当前手操小游戏尝试（用于 level_start / level_end 关联）
local levelAttempt_ = nil
local function levelModeName(key)
    local cfg = MiniPlayEngine.GetConfig(key)
    return (cfg and cfg.title) or tostring(key or "搬砖")
end

-- 嵌入模式：手操画面直接画在电脑显示器里（而不是弹窗），由 PcDesktopModal 提供挂载点
--   screenHost  = 显示器画面容器（画布挂这里）
--   barHost     = 显示器下方控制条容器（阶段按钮 / 切自动 挂这里）
--   onModeChange(manualActive) = 手操开/关时回调，让桌面切换版面
PcMiniPlayStage.embedHosts = nil
local popupCard_ = nil
local popupCanvasSlot_ = nil
local popupBarSlot_ = nil

local abs = math.abs
local sin = math.sin
local cos = math.cos
local floor = math.floor
local max = math.max
local min = math.min
local pi = math.pi

local SCENE_TEX = {
    gold      = "Textures/ui_hd/pc/scene_gold.png",
    raid      = "Textures/ui_hd/pc/scene_raid.png",
    boost     = "Textures/ui_hd/pc/scene_boost.png",
    companion = "Textures/ui_hd/pc/scene_companion.png",
    private   = "Textures/ui_hd/pc/scene_private.png",
    account   = "Textures/ui_hd/pc/scene_account.png",
    tetris    = "Textures/ui_hd/pc/scene_tetris.jpg",
    siege     = "Textures/ui_hd/pc/scene_siege.jpg",
    miner     = "Textures/ui_hd/pc/scene_miner.jpg",
    merge     = "Textures/ui_hd/pc/scene_merge.jpg",
    match3    = "Textures/ui_hd/pc/scene_match3.jpg",
    brick     = "Textures/ui_hd/pc/scene_brick.jpg",
}

local ICON_TEX = {
    gold      = "Textures/ui_hd/icons/cover_gold.png",
    raid      = "Textures/ui_hd/icons/cover_raid.png",
    boost     = "Textures/ui_hd/icons/cover_boost.png",
    companion = "Textures/ui_hd/icons/cover_companion.png",
    private   = "Textures/ui_hd/icons/cover_private.png",
    account   = "Textures/ui_hd/icons/cover_account.png",
    tetris    = "Textures/ui_hd/icons/cover_tetris.png",
    siege     = "Textures/ui_hd/icons/cover_siege.png",
    miner     = "Textures/ui_hd/icons/cover_miner.png",
    merge     = "Textures/ui_hd/icons/cover_merge.png",
    match3    = "Textures/ui_hd/icons/cover_match3.png",
    brick     = "Textures/ui_hd/icons/cover_brick.png",
}

local SPR_TEX = {
    gold_hero   = "Textures/ui_hd/pc/sprites/spr_gold_hero.png",
    gold_mob    = "Textures/ui_hd/pc/sprites/spr_gold_mob.png",
    raid_loot   = "Textures/ui_hd/pc/sprites/spr_raid_loot.png",
    raid_enemy  = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
    boost_hero  = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
    boost_enemy = "Textures/ui_hd/pc/sprites/spr_boost_enemy.png",
    comp_host   = "Textures/ui_hd/pc/sprites/spr_comp_host.png",
    comp_rocket = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png",
    priv_hero   = "Textures/ui_hd/pc/sprites/spr_priv_hero.png",
    priv_boss   = "Textures/ui_hd/pc/sprites/spr_priv_boss.png",
    acc_hero1   = "Textures/ui_hd/pc/sprites/spr_acc_hero1.png",
    acc_hero2   = "Textures/ui_hd/pc/sprites/spr_acc_hero2.png",
    chest       = "Textures/ui_hd/icons/mat_chest.png",
    scroll      = "Textures/ui_hd/icons/mat_scroll.png",
    keycard     = "Textures/ui_hd/icons/mat_keycard.png",
    protect     = "Textures/ui_hd/icons/mat_protect.png",
    ticket      = "Textures/ui_hd/icons/mat_ticket.png",
    coin        = "Textures/ui_hd/pc/pc_coin_pile.png",
}

local stateRef = nil
local onActionCb = nil
local onSwitchGameCb = nil
local root_ = nil
local isOpen_ = false
local sess_ = nil
local canvas_ = nil

local animT_ = 0
---@type number
local shakeT_ = 0
local revealT_ = 0
local hitFlashT_ = 0
local lastCritOriginX_ = 0.65
local particles_ = {}
local displayYield_ = 0
local lastFxAudioT_ = -1.0
local actionBannerT_ = 0
local actionBannerText_ = ""
local actionBannerCol_ = { 255, 214, 72 }

-- 全 12 款搬砖玩法均已接入专属原作级手操长循环
local MANUAL_MODES = {
    raid      = "raid",
    gold      = "gold",
    private   = "private",
    boost     = "boost",
    account   = "account",
    companion = "companion",
    tetris    = "tetris",
    siege     = "siege",
    miner     = "miner",
    merge     = "merge",
    match3    = "match3",
    brick     = "brick",
}
local ARCADE_MODES = {
    tetris = true,
    siege  = true,
    miner  = true,
    merge  = true,
    match3 = true,
    brick  = true,
}
local interactiveMode_ = nil
local manualEmbedded_ = false
local closing_ = false
local pointerDown_ = false
local pointerDragged_ = false
local downX_, downY_ = 0, 0
local syncInteractiveTally

local refs = {
    gameIcon = nil,
    titleLbl = nil,
    tallyLbl = nil,
    statusLbl = nil,
    embedInfoRow = nil,
    embedStatusLbl = nil,
    embedTallyLbl = nil,
    arcadeAutoBtn = nil,
    arcadeSwitchBtn = nil,
    mmoActionRow = nil,
    arcadeCtrlRow = nil,
    arcadeBtns = {},
    actionBtn = nil,
    autoBtn = nil,
    switchBtn = nil,
    idleLbl = nil,
}

local function additiveBegin(nvg)
    if nvgGlobalCompositeOperation and NVG_LIGHTER then
        nvgGlobalCompositeOperation(nvg, NVG_LIGHTER)
    end
end

local function additiveEnd(nvg)
    if nvgGlobalCompositeOperation then
        nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER or 0)
    end
end

local function calcGridCellRect(w, h, idx, cols, rows)
    local padX, padTop, padBot = 10, 10, 38
    local gapX, gapY = 8, 8
    local availW = max(120, w - padX * 2 - gapX * (cols - 1))
    local availH = max(80, h - padTop - padBot - gapY * (rows - 1))
    local cw = availW / cols
    local ch = availH / rows
    local c = (idx - 1) % cols
    local r = floor((idx - 1) / cols)
    local x = padX + c * (cw + gapX)
    local y = padTop + r * (ch + gapY)
    return x, y, cw, ch
end

local function spawnCoinParticles(originX, originY, tier, targetX, targetY)
    local cnt = (tier == "red" and 20) or (tier == "gold" and 15) or (tier == "purple" and 11) or 7
    local col = (MiniPlayEngine.TIER_META[tier] and MiniPlayEngine.TIER_META[tier].color) or { 255, 212, 72 }
    for i = 1, cnt do
        local angle = (i / cnt) * pi * 2 + (i % 3) * 0.4
        local spread = 16 + (i % 5) * 9
        particles_[#particles_ + 1] = {
            sx = originX + cos(angle) * spread * 0.5,
            sy = originY + sin(angle) * spread * 0.5,
            cx = (originX + targetX) * 0.5 + cos(angle) * 44,
            cy = min(originY, targetY) - 24 - (i % 4) * 10,
            tx = targetX,
            ty = targetY,
            delay = (i - 1) * 0.022,
            t = 0,
            dur = 0.56,
            size = (tier == "red" or tier == "gold") and 4.6 or 3.6,
            col = (i % 2 == 0) and { 255, 218, 82 } or col,
        }
    end
end

local function spawnFxForResult(kind, drop, slotIdx, w, h)
    local cw = w or 320
    local ch = h or 264
    local cfg = MiniPlayEngine.GetConfig(sess_ and sess_.gameKey or "gold")
    if kind == "hit" then
        hitFlashT_ = 0.24
        shakeT_ = 0.14
        lastCritOriginX_ = 0.58 + (((sess_.taps or 1) % 3) - 1) * 0.08
    elseif kind == "revealed" and drop then
        revealT_ = 2.35
        shakeT_ = (drop.tier == "red" or drop.tier == "gold") and 0.34 or 0.18
        local ox, oy = cw * 0.5, ch * 0.46
        if slotIdx and sess_ and sess_.mode == "grid" then
            local cx, cy, cellW, cellH = calcGridCellRect(cw, ch, slotIdx, cfg.cols or 3, cfg.rows or 2)
            ox = cx + cellW * 0.5
            oy = cy + cellH * 0.5
        end
        spawnCoinParticles(ox, oy, drop.tier, cw * 0.62, 6)
    end
end

-- ============================================================================
-- NanoVG 交互式实机游玩画布
-- ============================================================================
local MiniPlayCanvas = UI.Widget:Extend("PcMiniPlayCanvasV1")
function MiniPlayCanvas:Init(props)
    props = props or {}
    props.pointerEvents = "auto"
    UI.Widget.Init(self, props)
end

local function drawUnitBar(nvg, cx, topY, bw, ratio, col)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - bw * 0.5, topY, bw, 7, 3.5)
    nvgFillColor(nvg, nvgRGBA(8, 12, 22, 225))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - bw * 0.5 + 1, topY + 1, max(3, (bw - 2) * max(0, min(1, ratio))), 5, 2.5)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 245))
    nvgFill(nvg)
end

local function drawGridScene(nvg, x, y, w, h, sess, cfg)
    local cols = cfg.cols or 3
    local rows = cfg.rows or 2
    local isAcc = (sess.gameKey == "account")
    local crateIcons = { SPR_TEX.chest, SPR_TEX.keycard, SPR_TEX.protect }

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    for idx, sl in ipairs(sess.slots or {}) do
        local cx, cy, cw, ch = calcGridCellRect(w, h, idx, cols, rows)
        local sx, sy = x + cx, y + cy
        local opened = sl.opened
        local loot = sl.loot
        local col = (opened and loot and loot.color) or { 105, 175, 245 }
        local pulse = 0.5 + 0.5 * sin(animT_ * 3.4 + idx * 0.9)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, sy, cw, ch, 8)
        if opened and loot then
            nvgFillColor(nvg, nvgRGBA(floor(col[1] * 0.16), floor(col[2] * 0.16), floor(col[3] * 0.18), 220))
        else
            nvgFillColor(nvg, nvgRGBA(16, 26, 46, 215))
        end
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx + 0.8, sy + 0.8, cw - 1.6, ch - 1.6, 8)
        nvgStrokeWidth(nvg, opened and 1.8 or (1.1 + pulse * 0.5))
        nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], opened and 235 or floor(145 + pulse * 90)))
        nvgStroke(nvg)

        if opened and loot then
            local iconSz = min(cw, ch) * 0.48
            local iy = sy + (ch - iconSz) * 0.34
            UITheme.DrawImageFit(nvg, loot.icon, sx + (cw - iconSz) * 0.5, iy, iconSz, iconSz, 1.0, "contain")
            nvgFontSize(nvg, 11.5)
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 255))
            nvgText(nvg, sx + cw * 0.5, sy + ch - 25, loot.name, nil)
            nvgFontSize(nvg, 12.5)
            nvgFillColor(nvg, nvgRGBA(255, 232, 130, 255))
            nvgText(nvg, sx + cw * 0.5, sy + ch - 10, loot.text, nil)
        else
            local cIcon = isAcc and ((idx % 2 == 1) and SPR_TEX.scroll or SPR_TEX.acc_hero1)
                or (crateIcons[sl.crateStyle or 1] or SPR_TEX.chest)
            local iconSz = min(cw, ch) * (isAcc and 0.46 or 0.52) + pulse * 2
            UITheme.DrawImageFit(nvg, cIcon, sx + (cw - iconSz) * 0.5, sy + (ch - iconSz) * 0.38, iconSz, iconSz, 1.0, "contain")
            nvgFontSize(nvg, 10.5)
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgFillColor(nvg, nvgRGBA(230, 240, 255, 235))
            nvgText(nvg, sx + cw * 0.5, sy + ch - 13, sl.label or "物资箱", nil)
        end
    end
end

local function drawBossScene(nvg, x, y, w, h, sess, cfg)
    local gk = sess.gameKey
    local isHype = (cfg.mode == "hype")
    local hitShift = (hitFlashT_ > 0) and sin(animT_ * 45) * 5 or 0

    local heroSpr = (gk == "gold" and SPR_TEX.gold_hero)
        or (gk == "boost" and SPR_TEX.boost_hero)
        or (gk == "private" and SPR_TEX.priv_hero)
        or SPR_TEX.comp_host
    local enemySpr = (gk == "gold" and SPR_TEX.gold_mob)
        or (gk == "boost" and SPR_TEX.boost_enemy)
        or (gk == "private" and SPR_TEX.priv_boss)
        or SPR_TEX.comp_rocket

    if isHype then
        -- 直播 PK 冲刺画面：女主播居中偏右 + 刷屏礼物火箭 + 热度条
        local hx, hy = x + w * 0.58, y + h * 0.48 - abs(sin(animT_ * 3.2)) * 4
        UITheme.DrawImageFit(nvg, heroSpr, hx - 66, hy - 66, 132, 132, 1.0, "contain")
        for r = 1, 2 do
            local fly = (animT_ * 0.65 + r * 0.48) % 1.0
            local rx = x + w * (0.14 + fly * 0.30)
            local ry = y + h * (0.66 - fly * 0.40)
            UITheme.DrawImageFit(nvg, enemySpr, rx - 22, ry - 22, 44, 44, 1.0 - fly * 0.3, "contain")
        end
        local fillPct = min(1.0, (sess.taps or 0) / max(1, sess.tapsNeeded or 4))
        drawUnitBar(nvg, x + w * 0.5, y + 20, w * 0.68, max(0.08, fillPct), { 255, 105, 205 })
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 12)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(255, 224, 245, 245))
        nvgText(nvg, x + w * 0.5, y + 36, string.format("PK 倒计时 · 点屏拉满热度 (%d/%d)", sess.taps or 0, sess.tapsNeeded or 4), nil)
    else
        local lunge = (hitFlashT_ > 0) and (hitFlashT_ / 0.24) * 18 or 0
        local hx, hy = x + w * 0.28 + lunge, y + h * 0.53 - abs(sin(animT_ * 4.2)) * 4
        local ex, ey = x + w * 0.71 + hitShift, y + h * 0.49 - abs(cos(animT_ * 3.0)) * 3

        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, ex, ey, 46)
        nvgFillColor(nvg, nvgRGBA(255, 86, 78, hitFlashT_ > 0 and 130 or 55))
        nvgFill(nvg)
        additiveEnd(nvg)

        UITheme.DrawImageFit(nvg, enemySpr, ex - 56, ey - 56, 112, 112, 1.0, "contain")
        UITheme.DrawImageFit(nvg, heroSpr, hx - 54, hy - 54, 108, 108, 1.0, "contain")

        -- 残血视觉条（展示“残血15%只差最后几下”）
        local startPct = (cfg.startHpPct or 15) / 100
        local curHp = max(0, startPct * (sess.hpRatio or 1.0))
        drawUnitBar(nvg, ex, ey - 62, 108, curHp, { 255, 76, 86 })
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 11)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(255, 224, 130, 245))
        nvgText(nvg, ex, ey - 74, string.format("残血 %.0f%% · 连点斩杀!", curHp * 100), nil)

        if hitFlashT_ > 0 then
            local p = 1 - (hitFlashT_ / 0.24)
            additiveBegin(nvg)
            nvgBeginPath(nvg)
            nvgArc(nvg, ex - 12, ey, 34 + p * 18, -1.1 + p * 1.4, 0.5 + p * 1.4, NVG_CW or 2)
            nvgStrokeWidth(nvg, 5)
            nvgStrokeColor(nvg, nvgRGBA(255, 214, 72, floor(240 * (1 - p))))
            nvgStroke(nvg)
            additiveEnd(nvg)
            nvgFontSize(nvg, 18)
            nvgFillColor(nvg, nvgRGBA(255, 226, 68, floor(255 * (1 - p * 0.4))))
            nvgText(nvg, x + w * lastCritOriginX_, ey - 32 - p * 24, cfg.critText or "-99999", nil)
        end
    end
end

local function drawLootExplosion(nvg, x, y, w, h, drop)
    if revealT_ <= 0 or not drop then return end
    local alphaRatio = min(1.0, revealT_ / 0.45)
    local alpha = floor(255 * alphaRatio)
    local col = drop.color or { 255, 212, 72 }
    local isMega = (drop.tier == "red" or drop.tier == "gold")
    local cx, cy = x + w * 0.5, y + h * 0.44

    -- 通天爆装光柱
    additiveBegin(nvg)
    local beamW = isMega and 96 or 58
    nvgBeginPath(nvg)
    nvgRect(nvg, cx - beamW * 0.5, y, beamW, h - 32)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, y, cx, y + h - 32,
        nvgRGBA(col[1], col[2], col[3], 0),
        nvgRGBA(col[1], col[2], col[3], floor((isMega and 150 or 95) * alphaRatio))))
    nvgFill(nvg)

    local rad = isMega and 90 or 64
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, rad)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, cx, cy, 8, rad,
        nvgRGBA(col[1], col[2], col[3], floor(210 * alphaRatio)),
        nvgRGBA(col[1], col[2], col[3], 0)))
    nvgFill(nvg)
    additiveEnd(nvg)

    -- 暗底托牌保证掉落字体清晰可读
    local cardW, cardH = 184, 128
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - cardW * 0.5, cy - cardH * 0.5 + 8, cardW, cardH, 12)
    nvgFillColor(nvg, nvgRGBA(8, 12, 24, floor(222 * alphaRatio)))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, isMega and 2.2 or 1.4)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], alpha))
    nvgStroke(nvg)

    local popScale = 1.0 + max(0, (revealT_ - 2.05) / 0.30) * 0.22
    local sz = 62 * popScale
    UITheme.DrawImageFit(nvg, drop.icon, cx - sz * 0.5, cy - 42, sz, sz, alphaRatio, "contain")

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFontSize(nvg, 14)
    nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], alpha))
    nvgText(nvg, cx, cy + 32, drop.name, nil)

    nvgFontSize(nvg, isMega and 19 or 16)
    nvgFillColor(nvg, nvgRGBA(255, 236, 120, alpha))
    nvgText(nvg, cx, cy + 54, drop.text, nil)
end

local function drawParticles(nvg, x, y)
    for _, pt in ipairs(particles_) do
        if pt.t >= pt.delay then
            local u = min(1.0, (pt.t - pt.delay) / pt.dur)
            local inv = 1 - u
            local px = x + inv * inv * pt.sx + 2 * inv * u * pt.cx + u * u * pt.tx
            local py = y + inv * inv * pt.sy + 2 * inv * u * pt.cy + u * u * pt.ty
            nvgBeginPath(nvg)
            nvgCircle(nvg, px, py, pt.size)
            nvgFillColor(nvg, nvgRGBA(pt.col[1], pt.col[2], pt.col[3], floor(245 * (1 - u * 0.25))))
            nvgFill(nvg)
        end
    end
end

local function drawCooldownStrip(nvg, x, y, w, h, sess, cfg)
    local bx, by, bw, bh = x + 12, y + h - 28, w - 24, 20
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, by, bw, bh, 6)
    nvgFillColor(nvg, nvgRGBA(6, 10, 22, 228))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(125, 175, 245, 110))
    nvgStroke(nvg)

    if sess.phase == "cooldown" then
        local ratio = 1.0 - max(0, min(1.0, (sess.cooldownLeft or 0) / MiniPlayEngine.COOLDOWN_SEC))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 2, by + 2, max(8, (bw - 4) * ratio), bh - 4, 4)
        nvgFillColor(nvg, nvgRGBA(255, 198, 66, 215))
        nvgFill(nvg)
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 11)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(255, 250, 232, 255))
        nvgText(nvg, bx + bw * 0.5, by + bh * 0.5,
            string.format("%s %.1fs", cfg.cdText or "搜寻中", max(0, sess.cooldownLeft or 0)), nil)
    else
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 11)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(135, 238, 255, 240))
        nvgText(nvg, bx + bw * 0.5, by + bh * 0.5,
            sess.mode == "grid" and "点任意格盘直接搜刮物资" or "点屏幕或下方按钮连击爆装", nil)
    end
end

--- 返回当前交互玩法模块
local function manualModule()
    if interactiveMode_ == "raid" then
        return RaidScavenge
    elseif interactiveMode_ == "gold" then
        return DungeonLoot
    elseif interactiveMode_ == "private" then
        return PrivateBlade
    elseif interactiveMode_ == "boost" then
        return MobaLane
    elseif interactiveMode_ == "account" then
        return FantasyTurn
    elseif interactiveMode_ == "companion" then
        return LivePkStage
    elseif interactiveMode_ == "tetris" then
        return ArcadeTetris
    elseif interactiveMode_ == "siege" then
        return ArcadeSiege
    elseif interactiveMode_ == "miner" then
        return ArcadeMiner
    elseif interactiveMode_ == "merge" then
        return ArcadeMerge
    elseif interactiveMode_ == "match3" then
        return ArcadeMatch3
    elseif interactiveMode_ == "brick" then
        return ArcadeBrick
    end
    return nil
end

--- 把按下/点击/滑动/抬起转给当前专属玩法
-- UI 已做 DPI 和变换的逆映射，坐标仍含画布在父界面中的偏移。
-- 所有手操模块都以 (0,0) 为原点，按下、拖动和点击共用该转换。
local function canvasPoint(widget, x, y)
    local rect=widget:GetAbsoluteLayout()
    return x-rect.x, y-rect.y, rect.w, rect.h
end

local function manualDown(wx, wy, cw, ch)
    local mod = manualModule()
    if mod and mod.OnPointerDown then
        return mod.OnPointerDown(wx, wy, 0, 0, cw, ch)
    end
    return false
end

local function manualTap(wx, wy, cw, ch)
    local mod = manualModule()
    if mod and mod.TapCanvas then
        return mod.TapCanvas(wx, wy, 0, 0, cw, ch)
    end
    return false
end

local function manualMove(wx, wy, cw, ch)
    local mod = manualModule()
    if mod and mod.OnPointerMove then
        return mod.OnPointerMove(wx, wy, 0, 0, cw, ch)
    end
    return false
end

local function manualUp(wx, wy, cw, ch)
    local mod = manualModule()
    if mod and mod.OnPointerUp then
        return mod.OnPointerUp(wx, wy, 0, 0, cw, ch)
    end
    return false
end

--- 当前专属玩法的阶段名（驱动刷新触发）
local function manualPhase()
    if interactiveMode_ == "raid" then
        local st = RaidScavenge.GetState()
        return string.format("%s:%d", st.spot and st.spot.phase or st.phase or "idle", st.threat or 0)
    elseif interactiveMode_ == "gold" then
        local st = DungeonLoot.GetState()
        return string.format("%s:%d:%d", st.phase or "idle", st.roomIdx or 1, st.combo or 0)
    elseif interactiveMode_ == "private" then
        local st = PrivateBlade.GetState()
        return string.format("%s:%d", st.phase or "idle", st.floorIdx or 1)
    elseif interactiveMode_ == "boost" then
        local st = MobaLane.GetState()
        return string.format("%s:%d:%d", st.phase or "fight", st.stageIdx or 1, st.blueKills or 0)
    elseif interactiveMode_ == "account" then
        local st = FantasyTurn.GetState()
        return string.format("%s:%d", st.phase or "wave1", st.turnNum or 1)
    elseif interactiveMode_ == "companion" then
        local st = LivePkStage.GetState()
        return string.format("%s:%d:%d", st.phase or "warm_pk", st.roundIdx or 1, st.mult or 1)
    elseif interactiveMode_ == "tetris" then
        local st = ArcadeTetris.GetState()
        return string.format("%s:%d:%d", st.phase or "play", st.lines or 0, st.score or 0)
    elseif interactiveMode_ == "siege" then
        local st = ArcadeSiege.GetState()
        return string.format("%s:%d:%d", st.phase or "aim", st.stage or 1, st.shellsLeft or 0)
    elseif interactiveMode_ == "miner" then
        local st = ArcadeMiner.GetState()
        return string.format("%s:%d:%d", st.phase or "swing", st.wave or 1, st.score or 0)
    elseif interactiveMode_ == "merge" then
        local st = ArcadeMerge.GetState()
        return string.format("%s:%d:%d", st.phase or "play", st.maxTier or 1, st.dropsLeft or 0)
    elseif interactiveMode_ == "match3" then
        local st = ArcadeMatch3.GetState()
        return string.format("%s:%d:%d", st.phase or "idle", st.stage or 1, st.movesLeft or 0)
    elseif interactiveMode_ == "brick" then
        local st = ArcadeBrick.GetState()
        return string.format("%s:%d:%d", st.phase or "ready", st.stage or 1, st.lives or 0)
    end
    return "idle"
end

local function isRoundFinishedPhase()
    if not interactiveMode_ then return true end
    local mod = manualModule()
    local st = mod and mod.GetState and mod.GetState()
    if not st then return true end
    local ph = (interactiveMode_ == "raid" and st.spot and st.spot.phase) or st.phase or "idle"
    return ph == "extracted" or ph == "failed" or ph == "done" or ph == "victory"
end

local function isInActiveRound()
    if not isOpen_ or not interactiveMode_ then return false end
    if isRoundFinishedPhase() then return false end
    if interactiveMode_ == "raid" then
        local rs = RaidScavenge.GetState()
        local ph = (rs.spot and rs.spot.phase) or rs.phase or "idle"
        if (rs.spotsCleared or 0) <= 0 and ph == "idle" then
            return false
        end
    end
    return true
end

--- 当前专属玩法的主按钮动作
local function manualPrimary()
    local sNow = stateRef and stateRef()
    if isRoundFinishedPhase() and (ManualPlay.IsExhaustedGrace() or (sNow and sNow.p1 and sNow.p1.st and (sNow.p1.st.en or 0) <= 0)) then
        Audio.Play("wb_click")
        PcMiniPlayStage.Close()
        return true
    end
    local mod = manualModule()
    if mod and mod.PrimaryAction then
        return mod.PrimaryAction()
    end
    return false
end

function MiniPlayCanvas:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 or not sess_ then return end
    local cfg = MiniPlayEngine.GetConfig(sess_.gameKey)

    -- 交互模式：全屏交给专属玩法绘制
    if interactiveMode_ then
        nvgSave(nvg)
        local mod = manualModule()
        if mod and mod.Render then
            mod.Render(nvg, l.x, l.y, l.w, l.h, animT_)
        end
        drawParticles(nvg, l.x, l.y)
        if actionBannerT_ > 0 and actionBannerText_ ~= "" then
            local alphaR = math.min(1.0, actionBannerT_ / 0.35)
            local a = math.floor(235 * alphaR)
            local bc = actionBannerCol_ or { 255, 214, 72 }
            local bw = math.min(l.w - 28, 224)
            local bx = l.x + (l.w - bw) * 0.5
            local by = l.y + 32
            if not ManualUiChrome.DrawNineSlice(nvg, "deck_pill", bx, by, bw, 22, nil, nil, nil, nil, alphaR) then
                nvgBeginPath(nvg)
                nvgRoundedRect(nvg, bx, by, bw, 22, 11)
                nvgFillColor(nvg, nvgRGBA(12, 16, 30, a))
                nvgFill(nvg)
            end
            nvgFontFace(nvg, UITheme.fontFace or "sans")
            nvgFontSize(nvg, 11)
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgFillColor(nvg, nvgRGBA(255, 242, 178, math.floor(255 * alphaR)))
            nvgText(nvg, bx + bw * 0.5, by + 11, actionBannerText_, nil)
        end
        nvgRestore(nvg)
        return
    end

    local sx = (shakeT_ > 0) and sin(animT_ * 68) * (shakeT_ / 0.34) * 5 or 0
    local sy = (shakeT_ > 0) and cos(animT_ * 54) * (shakeT_ / 0.34) * 3 or 0

    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    UITheme.DrawImageFit(nvg, SCENE_TEX[sess_.gameKey] or SCENE_TEX.gold, l.x + sx, l.y + sy, l.w, l.h, 1.0, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, l.h)
    nvgFillColor(nvg, nvgRGBA(6, 10, 22, 76))
    nvgFill(nvg)

    if sess_.mode == "grid" then
        drawGridScene(nvg, l.x + sx, l.y + sy, l.w, l.h, sess_, cfg)
    else
        drawBossScene(nvg, l.x + sx, l.y + sy, l.w, l.h, sess_, cfg)
    end
    drawLootExplosion(nvg, l.x + sx, l.y + sy, l.w, l.h, sess_.lastDrop)
    drawParticles(nvg, l.x, l.y)
    drawCooldownStrip(nvg, l.x, l.y, l.w, l.h, sess_, cfg)
    nvgRestore(nvg)
end

-- ============================================================================
-- 公共控制流（既被按钮/画布调用，也支持自动化验收直接触发）
-- ============================================================================
function PcMiniPlayStage.TapPrimary(slotIdx, canvasW, canvasH)
    local s = stateRef and stateRef()
    if not s or not sess_ then return false end
    local ok, kind, drop, hitSlotIdx, reason = MiniPlayEngine.TapTarget(s, sess_, slotIdx, GameEngine.rng)
    if not ok and kind == "no_order" then
        State.Toast(reason or "需先接企聊派单才能打农药")
        PcMiniPlayStage.Close()
        return false, kind
    end
    if ok then
        local w, h = canvasW, canvasH
        if (not w or not h) and canvas_ then
            local l = canvas_:GetAbsoluteLayout()
            if l and l.w > 8 then w, h = l.w, l.h end
        end
        spawnFxForResult(kind, drop, hitSlotIdx, w or 320, h or 264)
        PcMiniPlayStage.Refresh()
        if onActionCb then onActionCb() end
    end
    return ok, kind, drop
end

function PcMiniPlayStage.GetSession()
    return sess_
end

--- 注册「换游戏」回调：手操控制条上点「换游戏」时触发，由宿主决定回到哪个选单
function PcMiniPlayStage.SetOnSwitchGame(cb)
    onSwitchGameCb = cb
end

local MANUAL_PREWARM_ASSETS = {
    "Textures/ui_hd/pc/scene_raid.png",
    "Textures/ui_hd/pc/scene_gold.png",
    "Textures/ui_hd/pc/scene_gold_power.jpg",
    "Textures/ui_hd/pc/scene_gold_abyss.jpg",
    "Textures/ui_hd/pc/scene_private.png",
    "Textures/ui_hd/pc/scene_private_molong.jpg",
    "Textures/ui_hd/pc/scene_boost.png",
    "Textures/ui_hd/pc/scene_account.png",
    "Textures/ui_hd/pc/scene_account_forge.jpg",
    "Textures/ui_hd/pc/scene_account_smithy.jpg",
    "Textures/ui_hd/pc/scene_companion.png",
    "Textures/ui_hd/pc/manual/mhxy_bag_items_sheet.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_bag_frame.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_tooltip_frame.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_scroll_banner.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_cursor_arrow.png",
    "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
    "Textures/ui_hd/pc/manual/raid_loot_sheet1.png",
    "Textures/ui_hd/pc/manual/raid_loot_sheet2.png",
    "Textures/ui_hd/pc/manual/raid_containers_sheet.png",
    "Textures/ui_hd/pc/manual/dnf_hero_sheet.png",
    "Textures/ui_hd/pc/manual/dnf_mobs_sheet.png",
    "Textures/ui_hd/pc/manual/dnf_drops_sheet.png",
    "Textures/ui_hd/pc/manual/dnf_skills_sheet.png",
    "Textures/ui_hd/pc/manual/priv_hero_sheet.png",
    "Textures/ui_hd/pc/manual/priv_boss_sheet.png",
    "Textures/ui_hd/pc/manual/priv_loot_sheet.png",
    "Textures/ui_hd/pc/manual/priv_skills_sheet.png",
    "Textures/ui_hd/pc/manual/moba_hero_sheet.png",
    "Textures/ui_hd/pc/manual/moba_enemies_sheet.png",
    "Textures/ui_hd/pc/manual/moba_skills_sheet.png",
    "Textures/ui_hd/pc/manual/mhxy_party_sheet.png",
    "Textures/ui_hd/pc/manual/mhxy_mobs_sheet.png",
    "Textures/ui_hd/pc/manual/mhxy_loot_sheet.png",
    "Textures/ui_hd/pc/manual/mhxy_skills_sheet.png",
    "Textures/ui_hd/pc/manual/chrome/dnf_boss_bar_frame.png",
    "Textures/ui_hd/pc/manual/chrome/dnf_rank_crest.png",
    "Textures/ui_hd/pc/manual/chrome/leg_yinyang_orb.png",
    "Textures/ui_hd/pc/manual/chrome/leg_dock_bar.png",
    "Textures/ui_hd/pc/manual/chrome/moba_minimap_bg.png",
    "Textures/ui_hd/pc/manual/chrome/moba_joystick_pad.png",
    "Textures/ui_hd/pc/manual/chrome/moba_attack_btn.png",
    "Textures/ui_hd/pc/manual/chrome/dnf_card_back_q.png",
    "Textures/ui_hd/pc/manual/comp_hosts_sheet.png",
    "Textures/ui_hd/pc/manual/comp_gifts_sheet.png",
    "Textures/ui_hd/pc/vfx/vfx_slash.png",
    "Textures/ui_hd/pc/vfx/vfx_fire.png",
    "Textures/ui_hd/pc/vfx/vfx_burst.png",
    "Textures/ui_hd/pc/vfx/vfx_poison.png",
    "Textures/ui_hd/number_fonts/num_normal.png",
    "Textures/ui_hd/number_fonts/num_crit.png",
    "Textures/ui_hd/number_fonts/num_heal.png",
    "Textures/ui_hd/number_fonts/num_shield.png",
    "Textures/ui_hd/number_fonts/num_poison.png",
    "Textures/ui_hd/pc/manual/chrome/deck_panel.png",
    "Textures/ui_hd/pc/manual/chrome/deck_btn_gold.png",
    "Textures/ui_hd/pc/manual/chrome/deck_btn_slate.png",
    "Textures/ui_hd/pc/manual/chrome/deck_pill.png",
    "Textures/ui_hd/pc/manual/chrome/dnf_orb_hp.png",
    "Textures/ui_hd/pc/manual/chrome/dnf_orb_mp.png",
    "Textures/ui_hd/pc/manual/chrome/dnf_slot.png",
    "Textures/ui_hd/pc/manual/chrome/dnf_dock.png",
    "Textures/ui_hd/pc/manual/chrome/dnf_card_gold.png",
    "Textures/ui_hd/pc/manual/chrome/dnf_card_abyss.png",
    "Textures/ui_hd/pc/manual/chrome/leg_orb_hp.png",
    "Textures/ui_hd/pc/manual/chrome/leg_orb_mp.png",
    "Textures/ui_hd/pc/manual/chrome/leg_skill_ring.png",
    "Textures/ui_hd/pc/manual/chrome/leg_boss_bar.png",
    "Textures/ui_hd/pc/manual/chrome/leg_panel.png",
    "Textures/ui_hd/pc/manual/chrome/leg_btn.png",
    "Textures/ui_hd/pc/manual/chrome/raid_panel.png",
    "Textures/ui_hd/pc/manual/chrome/raid_slot.png",
    "Textures/ui_hd/pc/manual/chrome/raid_slot_gold.png",
    "Textures/ui_hd/pc/manual/chrome/raid_btn_blue.png",
    "Textures/ui_hd/pc/manual/chrome/raid_btn_green.png",
    "Textures/ui_hd/pc/manual/chrome/raid_reticle.png",
    "Textures/ui_hd/pc/manual/chrome/moba_crest_top.png",
    "Textures/ui_hd/pc/manual/chrome/moba_skill_ring.png",
    "Textures/ui_hd/pc/manual/chrome/moba_ult_ring.png",
    "Textures/ui_hd/pc/manual/chrome/moba_kill_banner.png",
    "Textures/ui_hd/pc/manual/chrome/moba_bar_frame.png",
    "Textures/ui_hd/pc/manual/chrome/moba_panel.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_panel.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_cmd_slot.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_achieve_banner.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_header_bar.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_status_ring.png",
    "Textures/ui_hd/pc/manual/chrome/mhxy_btn_gold.png",
    "Textures/ui_hd/pc/manual/chrome/live_cam_pink.png",
    "Textures/ui_hd/pc/manual/chrome/live_cam_cyan.png",
    "Textures/ui_hd/pc/manual/chrome/live_vs_bar.png",
    "Textures/ui_hd/pc/manual/chrome/live_card_btn.png",
    "Textures/ui_hd/pc/manual/chrome/live_hype_banner.png",
    "Textures/ui_hd/pc/manual/chrome/live_win_panel.png",
    "Textures/ui_hd/pc/scene_tetris.jpg",
    "Textures/ui_hd/pc/scene_siege.jpg",
    "Textures/ui_hd/pc/scene_miner.jpg",
    "Textures/ui_hd/pc/scene_merge.jpg",
    "Textures/ui_hd/pc/scene_match3.jpg",
    "Textures/ui_hd/pc/scene_brick.jpg",
    "Textures/ui_hd/icons/cover_tetris.png",
    "Textures/ui_hd/icons/cover_siege.png",
    "Textures/ui_hd/icons/cover_miner.png",
    "Textures/ui_hd/icons/cover_merge.png",
    "Textures/ui_hd/icons/cover_match3.png",
    "Textures/ui_hd/icons/cover_brick.png",
    "Textures/ui_hd/pc/manual/arcade_tetris_blocks.png",
    "Textures/ui_hd/pc/manual/arcade_siege_sprites.png",
    "Textures/ui_hd/pc/manual/arcade_siege_blocks.png",
    "Textures/ui_hd/pc/manual/arcade_miner_sprites.png",
    "Textures/ui_hd/pc/manual/arcade_merge_tiers.png",
    "Textures/ui_hd/pc/manual/arcade_match3_gems.png",
    "Textures/ui_hd/pc/manual/arcade_brick_sprites.png",
}

local function prewarmBatch1Assets()
    if not cache then return end
    pcall(function()
        if cache.DownloadResources then
            cache:DownloadResources(MANUAL_PREWARM_ASSETS)
        elseif cache.DownloadResource then
            for _, p in ipairs(MANUAL_PREWARM_ASSETS) do
                cache:DownloadResource(p)
            end
        end
    end)
end

function PcMiniPlayStage.Build(getStateFn, onActionFn)
    stateRef = getStateFn
    onActionCb = onActionFn
    ManualPlay.SetCloseHook(PcMiniPlayStage.Close)
    ManualPlay.SetRoundActiveFn(isInActiveRound)
    prewarmBatch1Assets()

    refs.gameIcon = UITheme.HDImage { src = ICON_TEX.raid, width = 20, height = 20, flexShrink = 0 }
    refs.titleLbl = UI.Label {
        text = "八宝粥 · 搜刮", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold,
        flexShrink = 0, whiteSpace = "nowrap",
    }
    refs.tallyLbl = UI.Label {
        text = "本场 +0.0万", fontSize = 13, fontWeight = "bold", color = UITheme.C.cyan,
        flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden",
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 26, fontSize = 13, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            PcMiniPlayStage.Close()
        end,
    }

    canvas_ = MiniPlayCanvas {
        width = "100%", height = 264, flexShrink = 0,
        onPointerDown = function(event, w)
            if not interactiveMode_ then return end
            ManualPlay.NotifyAction()
            pointerDown_ = true
            pointerDragged_ = false
            downX_ = event and event.x or 0
            downY_ = event and event.y or 0
            manualDown(canvasPoint(w, downX_, downY_))
        end,
        onPointerMove = function(event, w)
            if not interactiveMode_ or not pointerDown_ then return end
            if not event or not event.y then return end
            if not pointerDragged_ then
                local dx = event.x - downX_
                local ddy = event.y - downY_
                if dx * dx + ddy * ddy > 36 then pointerDragged_ = true end
            end
            manualMove(canvasPoint(w,event.x,event.y))
        end,
        onPointerUp = function(event, w)
            pointerDown_ = false
            if interactiveMode_ and event and event.x and event.y then
                manualUp(canvasPoint(w,event.x,event.y))
            end
        end,
        onClick = function(w, ev)
            if not sess_ then return end
            if interactiveMode_ then
                ManualPlay.NotifyAction()
                -- 拖动后的松手不再当作点击
                if pointerDragged_ then
                    pointerDragged_ = false
                    return
                end
                if ev and ev.x and ev.y then
                    manualTap(canvasPoint(w,ev.x,ev.y))
                else
                    manualPrimary()
                end
                return
            end
            local px,py,cw,ch = canvasPoint(w,ev and ev.x or 0,ev and ev.y or 0)
            local pickedSlot = nil
            if sess_.mode == "grid" and ev and ev.x and ev.y then
                local cfg = MiniPlayEngine.GetConfig(sess_.gameKey)
                local cols, rows = cfg.cols or 3, cfg.rows or 2
                for idx = 1, cols * rows do
                    local gx, gy, gw, gh = calcGridCellRect(cw, ch, idx, cols, rows)
                    if px >= gx and px <= gx + gw and py >= gy and py <= gy + gh then
                        pickedSlot = idx
                        break
                    end
                end
            end
            PcMiniPlayStage.TapPrimary(pickedSlot, cw, ch)
        end,
    }

    refs.statusLbl = UI.Label {
        text = "第1轮 · 就绪", fontSize = 12, fontWeight = "normal", color = UITheme.C.textSub,
        width = 112, height = 18, flexShrink = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.actionBtn = ManualUiChrome.CreateButton {
        text = "搜刮物资", variant = "gold", flexGrow = 1, flexBasis = 0, height = 44, fontSize = 14,
        onClick = function()
            ManualPlay.NotifyAction()
            if interactiveMode_ then
                manualPrimary()
                return
            end
            PcMiniPlayStage.TapPrimary(nil)
        end,
    }
    refs.autoBtn = ManualUiChrome.CreateButton {
        text = "切自动", variant = "slate", width = 76, paddingHorizontal = 6, height = 44, fontSize = 12, flexShrink = 0,
        onClick = function()
            if interactiveMode_=="raid" and not RaidScavenge.ConfirmLeave("auto") then return end
            Audio.Play("wb_click")
            PcMiniPlayStage.SwitchToAuto()
        end,
    }
    -- 手操时右上角的 × 不显眼，这里给一个明确的「换游戏」入口：关掉手操回到游戏选单
    refs.switchBtn = ManualUiChrome.CreateButton {
        text = "换游戏", variant = "slate", width = 76, paddingHorizontal = 6, height = 44, fontSize = 12, flexShrink = 0,
        onClick = function()
            if interactiveMode_=="raid" and not RaidScavenge.ConfirmLeave("switch") then return end
            Audio.Play("wb_click")
            PcMiniPlayStage.Close()
            if onSwitchGameCb then onSwitchGameCb() end
        end,
    }
    refs.idleLbl = UI.Label {
        text = "", fontSize = 10, fontWeight = "normal", color = UITheme.C.textDim,
        width = "100%", height = 16, textAlign = "center", whiteSpace = "nowrap",
    }
    -- 嵌入模式下弹窗标题栏不在屏上：顶行左收益右状态，街机模式附带切自动/换游戏小钮
    refs.embedTallyLbl = UI.Label {
        text = "本场 +0.0万", fontSize = 15.5, fontWeight = "bold", color = UITheme.C.gold,
        height = 24, flexShrink = 0, textAlign = "left", whiteSpace = "nowrap",
    }
    refs.embedStatusLbl = UI.Label {
        text = "就绪", fontSize = 11, fontWeight = "normal", color = UITheme.C.textSub,
        flexGrow = 1, flexBasis = 0, minWidth = 0, height = 20, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.arcadeAutoBtn = ManualUiChrome.CreateButton {
        text = "切自动", variant = "slate", width = 50, paddingHorizontal = 4, height = 24, fontSize = 10, flexShrink = 0,
        visible = false,
        onClick = function()
            Audio.Play("wb_click")
            PcMiniPlayStage.SwitchToAuto()
        end,
    }
    refs.arcadeSwitchBtn = ManualUiChrome.CreateButton {
        text = "换游戏", variant = "slate", width = 50, paddingHorizontal = 4, height = 24, fontSize = 10, flexShrink = 0,
        visible = false,
        onClick = function()
            Audio.Play("wb_click")
            PcMiniPlayStage.Close()
            if onSwitchGameCb then onSwitchGameCb() end
        end,
    }
    refs.embedInfoRow = UI.Row {
        width = "100%", height = 30, gap = 6, alignItems = "center", flexShrink = 0,
        children = { refs.embedTallyLbl, refs.embedStatusLbl, refs.arcadeAutoBtn, refs.arcadeSwitchBtn },
    }
    refs.mmoActionRow = UI.Row {
        width = "100%", height = 44, gap = 8, alignItems = "center", flexShrink = 0,
        children = { refs.statusLbl, refs.actionBtn, refs.autoBtn, refs.switchBtn },
    }
    refs.arcadeBtns = {}
    for bi = 1, 4 do
        local btnIdx = bi
        refs.arcadeBtns[bi] = ManualUiChrome.CreateButton {
            text = "操作", variant = "slate", flexGrow = 1, flexBasis = 0, minWidth = 0,
            paddingHorizontal = 2, height = 44, fontSize = 12, visible = false,
            onClick = function()
                ManualPlay.NotifyAction()
                local btn = refs.arcadeBtns[btnIdx]
                if btn and btn._exhaustedClose then
                    Audio.Play("wb_click")
                    PcMiniPlayStage.Close()
                    return
                end
                local mod = manualModule()
                if mod and mod.OnControl and btn and btn._ctrlId then
                    mod.OnControl(btn._ctrlId)
                    PcMiniPlayStage.Refresh()
                end
            end,
        }
    end
    refs.arcadeCtrlRow = UI.Row {
        width = "100%", height = 44, gap = 6, alignItems = "center", flexShrink = 0, visible = false,
        children = refs.arcadeBtns,
    }

    -- 画布 / 控制条各占一个「槽」，手操时整槽被挪进显示器，退出时挪回弹窗卡片
    popupCanvasSlot_ = UI.Panel {
        width = "100%", height = 264, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { canvas_ },
    }
    popupBarSlot_ = UI.Panel {
        width = "100%", height = 46, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        flexDirection = "column", justifyContent = "center", gap = 6, children = {
            refs.embedInfoRow,
            refs.mmoActionRow,
            refs.arcadeCtrlRow,
            refs.idleLbl,
        },
    }

    local card = UI.Panel {
        width = "94%", padding = 10, gap = 8, flexDirection = "column", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "gold" },
            UI.Row {
                width = "100%", height = 30, gap = 6, alignItems = "center",
                children = { refs.gameIcon, refs.titleLbl, refs.tallyLbl, closeBtn },
            },
            popupCanvasSlot_,
            popupBarSlot_,
        },
    }
    popupCard_ = card

    root_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 64, backgroundColor = { 5, 9, 20, 214 },
        justifyContent = "center", alignItems = "center", paddingBottom = 18,
        onClick = function() end,
        children = { card },
    }
    root_:SetVisible(false)
    return root_
end

function PcMiniPlayStage.Open(gameKey, opts)
    local key = gameKey or "gold"
    sess_ = MiniPlayEngine.CreateSession(key, GameEngine.rng)
    if levelAttempt_ then
        GameAlgoService.LevelEnd(levelAttempt_.id, "mini_" .. tostring(levelAttempt_.key), nil, levelAttempt_.mode, "quit")
        levelAttempt_ = nil
    end
    local modeName = levelModeName(key)
    local attemptId = GameAlgoService.LevelStart("mini_" .. key, nil, modeName, { game_key = key })
    levelAttempt_ = { id = attemptId, key = key, mode = modeName, roundsAtStart = 0 }
    local s = stateRef and stateRef()
    -- 三款游戏各有专属手操玩法；其余游戏保持原「点屏加速」演出
    interactiveMode_ = MANUAL_MODES[key] or nil
    manualEmbedded_ = (interactiveMode_ ~= nil) and (PcMiniPlayStage.embedHosts ~= nil)
        and not (opts and opts.forcePopup)
    if key == "boost" and s then
        local bw = MiniPlayEngine.FindActiveBoostWindow(s)
        if bw then
            local hasSquad = s.p1 and (s.p1.buddySlicesLeft or 0) > 0
            sess_.orderLeft = bw.boostLeft or bw.roundSlices or 2
            sess_.orderWinPct = floor(Work.CalcBoostWinRate(s, bw, hasSquad) * 100 + 0.5)
            sess_.orderTitle = bw.orderTitle or bw.modeName or "企聊派单"
        end
    end
    isOpen_ = true
    shakeT_ = 0
    revealT_ = 0
    hitFlashT_ = 0
    particles_ = {}
    displayYield_ = 0
    lastFxAudioT_ = -1.0
    actionBannerT_ = 0
    actionBannerText_ = ""
    sess_.roundEarned = 0
    sess_.paidRoundEn = false
    pointerDown_ = false
    if interactiveMode_ then
        ManualPlay.Begin(key)
        local onRefresh = function()
            PcMiniPlayStage.Refresh()
            if onActionCb then onActionCb() end
        end
        local function makeStepSettle(gameKey)
            return function(stepOpts)
                local optsTbl = (type(stepOpts) == "table") and stepOpts or {}
                local chargeEn = optsTbl.chargeEn
                if chargeEn == nil then
                    chargeEn = (optsTbl.directCash ~= nil) and 0 or ManualPlay.MANUAL_EN_COST
                end
                local sNow = stateRef and stateRef() or s
                if chargeEn > 0 then
                    if not ManualPlay.ChargeEnergyStep(sNow, chargeEn, optsTbl.silent, true) then
                        return nil
                    end
                    sess_.paidRoundEn = true
                elseif not sess_.paidRoundEn then
                    if not ManualPlay.ChargeEnergyStep(sNow, ManualPlay.MANUAL_EN_COST, optsTbl.silent, true) then
                        return nil
                    end
                    sess_.paidRoundEn = true
                end

                local drop
                if optsTbl.directCash ~= nil then
                    drop = MiniPlayEngine.BuildDirectDrop(sNow, gameKey, optsTbl)
                else
                    drop = MiniPlayEngine.RollLoot(sNow, gameKey, GameEngine.rng, true, optsTbl.forceTier, gameKey == "gold")
                    local tierBonus = optsTbl.tierBonus or (optsTbl.bonus) or 0
                    if tierBonus ~= 0 then
                        MiniPlayEngine.BoostDropTier(drop, tierBonus)
                    end
                    if optsTbl.minTier and MiniPlayEngine.TIER_ORDER[drop.tier] and MiniPlayEngine.TIER_ORDER[optsTbl.minTier] then
                        if MiniPlayEngine.TIER_ORDER[drop.tier] < MiniPlayEngine.TIER_ORDER[optsTbl.minTier] then
                            local delta = MiniPlayEngine.TIER_ORDER[optsTbl.minTier] - MiniPlayEngine.TIER_ORDER[drop.tier]
                            MiniPlayEngine.BoostDropTier(drop, delta)
                        end
                    end
                    if gameKey == "gold" then MiniPlayEngine.PriceDungeonDrop(drop) end
                    local yMul = optsTbl.yieldMul or 1.0
                    if yMul ~= 1.0 and drop.amount then
                        if drop.unitLabel == "元" then
                            drop.amount = math.max(1, math.floor(drop.amount * yMul + 0.5))
                        else
                            drop.amount = math.floor(drop.amount * yMul * 10 + 0.5) / 10
                            if drop.amount < 0.1 then drop.amount = 0.1 end
                        end
                        drop.text = (drop.unitLabel == "元")
                            and string.format("+¥%d", math.floor(drop.amount + 0.5))
                            or string.format("+%.1f万", drop.amount)
                    end
                end

                -- 按单窗单轮校准低运气局，不承诺超过多开总产出
                if optsTbl.isRoundEnd then
                    local baseAuto = MiniPlayEngine.CalcAutoRoundBaseline(sNow, gameKey)
                    local floorTotal = baseAuto * 1.28
                    local already = sess_.roundEarned or 0
                    if already + (drop.amount or 0) < floorTotal then
                        local topUp = math.max(drop.amount or 0, floorTotal - already)
                        if drop.unitLabel == "元" then
                            drop.amount = math.max(1, math.floor(topUp + 0.5))
                            drop.text = string.format("+¥%d", drop.amount)
                        else
                            drop.amount = math.max(0.2, math.floor(topUp * 10 + 0.5) / 10)
                            drop.text = string.format("+%.1f万", drop.amount)
                        end
                        if (MiniPlayEngine.TIER_ORDER[drop.tier] or 1) < 2 then
                            local bm = MiniPlayEngine.TIER_META.blue
                            drop.tier = "blue"
                            drop.tierLabel = bm.label
                            drop.color = bm.color
                        end
                    end
                    sess_.roundEarned = 0
                    sess_.paidRoundEn = false
                else
                    sess_.roundEarned = (sess_.roundEarned or 0) + (drop.amount or 0)
                end

                MiniPlayEngine.ApplyDrop(sNow, gameKey, drop, 0)
                if optsTbl.advanceBoostOrder and gameKey == "boost" then
                    local boostWin = MiniPlayEngine.FindActiveBoostWindow(sNow)
                    if boostWin then
                        local stepRes = Work.AdvanceBoostOrderOneStep(sNow, boostWin, drop.winBonus or 0.02, GameEngine.rng, optsTbl.isRoundEnd)
                        sess_.orderFinished = stepRes.finished == true
                        sess_.orderLeft = stepRes.leftSlices or 0
                        sess_.orderWinPct = stepRes.winPct or 78
                    end
                end
                sess_.totalYield = (sess_.totalYield or 0) + (drop.amount or 0)
                sess_.totalFans = (sess_.totalFans or 0) + (drop.fans or 0)
                sess_.roundsDone = (sess_.roundsDone or 0) + 1
                if (MiniPlayEngine.TIER_ORDER[drop.tier] or 1) > (MiniPlayEngine.TIER_ORDER[sess_.bestTier] or 1) then
                    sess_.bestTier = drop.tier
                end

                -- 与实操动作绑定的实时飞币特效 + 分级爆装音效 + 大额惊喜提示
                if not optsTbl.silent and ((drop.amount or 0) > 0 or drop.tier == "gold" or drop.tier == "red") then
                    local cw, ch = 320, 264
                    if canvas_ then
                        local l = canvas_:GetAbsoluteLayout()
                        if l and l.w > 8 then cw, ch = l.w, l.h end
                    end
                    local fxRatioX = optsTbl.fxX or 0.5
                    local fxRatioY = optsTbl.fxY or 0.45
                    local ox = max(14, min(cw - 14, cw * fxRatioX))
                    local oy = max(14, min(ch - 14, ch * fxRatioY))
                    local tx = cw * 0.16
                    local ty = manualEmbedded_ and (ch - 4) or 6
                    spawnCoinParticles(ox, oy, drop.tier, tx, ty)

                    local isBigTier = (drop.tier == "red" or drop.tier == "gold")
                    if isBigTier or (animT_ - lastFxAudioT_ >= 0.08) then
                        lastFxAudioT_ = animT_
                        if drop.tier == "red" then
                            Audio.Play("wb_mythic")
                        elseif drop.tier == "gold" then
                            Audio.Play("wb_bigdrop")
                        elseif drop.tier == "purple" then
                            Audio.Play("wb_cash")
                        else
                            Audio.Play("wb_cash")
                        end
                    end

                    if isBigTier then
                        shakeT_ = (drop.tier == "red") and 0.28 or 0.16
                        actionBannerT_ = 1.45
                        actionBannerCol_ = drop.color or { 255, 214, 72 }
                        actionBannerText_ = string.format("%s %s!", drop.name or "爆出极品", drop.text or "")
                        if drop.unitLabel == "元" and (drop.amount or 0) >= 24 and State.runtime and State.runtime.cashFxQueue then
                            State.runtime.cashFxQueue[#State.runtime.cashFxQueue + 1] = {
                                amount = math.floor(drop.amount + 0.5),
                                label = string.format("%s %s", drop.name or "暴赚", drop.text or ""),
                            }
                        end
                    end
                    syncInteractiveTally(MiniPlayEngine.GetConfig(gameKey))
                end
                return drop.tier, drop
            end
        end
        local function canAffordFn(cost, forNewContent)
            local sNow = stateRef and stateRef()
            if forNewContent then
                return ManualPlay.CanStartNewContent(sNow, cost)
            end
            if ManualPlay.IsExhaustedGrace() and not (State.runtime and State.runtime.manualGraceSettled) then
                return true
            end
            return ManualPlay.CanAffordStep(sNow, cost)
        end
        local mod = manualModule()
        if mod then
            if key == "raid" then
                -- 搜刮中的报价和落袋分开。藏品保留实物，不再作为币重复发放。
                RaidScavenge.SetCallbacks(function(result)
                    sess_.totalYield = (sess_.totalYield or 0) + result.gold
                    sess_.roundsDone = (sess_.roundsDone or 0) + 1
                    if result.reds > 0 then sess_.bestTier = "red" end
                    if result.gold > 0 then spawnCoinParticles(145,115,"gold",48,245) end
                    syncInteractiveTally(MiniPlayEngine.GetConfig("raid"))
                end, onRefresh, GameEngine.rng, canAffordFn, s)
            elseif mod.SetCallbacks then
                mod.SetCallbacks(makeStepSettle(key), onRefresh, GameEngine.rng, canAffordFn)
            end
            if mod.Reset then mod.Reset() end
        end
    end
    PcMiniPlayStage._mount()
    if root_ then root_:SetVisible(not manualEmbedded_) end
    PcMiniPlayStage.Refresh()
end

--- 把画布/控制条挂到当前宿主：嵌入模式进显示器，否则回弹窗卡片
function PcMiniPlayStage._mount()
    local hosts = PcMiniPlayStage.embedHosts
    local isArcade = ARCADE_MODES[interactiveMode_] == true
    if manualEmbedded_ and hosts then
        hosts.screenHost:AddChild(popupCanvasSlot_)
        hosts.barHost:AddChild(popupBarSlot_)
        popupCanvasSlot_:SetStyle({ height = "100%" })
        popupBarSlot_:SetStyle({ height = 110 })
        canvas_:SetStyle({ height = "100%" })
        refs.embedInfoRow:SetVisible(true)
        refs.statusLbl:SetVisible(false)
        refs.idleLbl:SetHeight(16)
        refs.mmoActionRow:SetVisible(not isArcade)
        refs.arcadeCtrlRow:SetVisible(isArcade)
        refs.arcadeAutoBtn:SetVisible(isArcade)
        refs.arcadeSwitchBtn:SetVisible(isArcade)
        -- 嵌入模式下弹窗标题栏（含 ×）不在屏上，靠这个按钮回游戏选单
        refs.switchBtn:SetVisible(not isArcade)
    else
        popupCard_:AddChild(popupCanvasSlot_)
        popupCard_:AddChild(popupBarSlot_)
        popupCanvasSlot_:SetStyle({ height = 264 })
        popupBarSlot_:SetStyle({ height = 46 })
        canvas_:SetStyle({ height = 264 })
        refs.embedInfoRow:SetVisible(false)
        refs.statusLbl:SetVisible(true)
        refs.idleLbl:SetHeight(16)
        refs.mmoActionRow:SetVisible(not isArcade)
        refs.arcadeCtrlRow:SetVisible(isArcade)
        refs.arcadeAutoBtn:SetVisible(false)
        refs.arcadeSwitchBtn:SetVisible(false)
        refs.switchBtn:SetVisible(false)
    end
    if hosts and hosts.onModeChange then hosts.onModeChange(manualEmbedded_ == true) end
end

--- 切回自动挂机：手操结束，窗口恢复原来的自动战斗画面
function PcMiniPlayStage.CanLeaveDesktop()
    return not isOpen_ or interactiveMode_~="raid" or RaidScavenge.ConfirmLeave("desktop")
end

function PcMiniPlayStage.SwitchToAuto()
    if not isOpen_ then return end
    local sNow = stateRef and stateRef()
    PcMiniPlayStage.Close()
    if sNow and sNow.phase == 1 and sNow.p1 then
        sNow.p1.seenTips = sNow.p1.seenTips or {}
        if not sNow.p1.seenTips.auto_bg_toast then
            sNow.p1.seenTips.auto_bg_toast = true
            State.Toast("已切自动，点后台挂机照常产金！")
        end
    end
end

function PcMiniPlayStage.Close()
    if closing_ then return end
    closing_ = true
    local wasOpen = isOpen_
    if levelAttempt_ then
        local att = levelAttempt_
        levelAttempt_ = nil
        local rounds = (sess_ and sess_.roundsDone) or 0
        local result = "quit"
        if rounds > (att.roundsAtStart or 0) then
            result = "win"
        end
        GameAlgoService.LevelEnd(att.id, "mini_" .. tostring(att.key), nil, att.mode, result,
            { rounds_done = rounds })
    end
    local wasEmbedded = manualEmbedded_
    local mod = manualModule()
    if mod and mod.OnExit then pcall(mod.OnExit) end
    isOpen_ = false
    interactiveMode_ = nil
    manualEmbedded_ = false
    PcMiniPlayStage._lastRaidPhase = nil
    ManualPlay.End()
    if refs.mmoActionRow then refs.mmoActionRow:SetVisible(true) end
    if refs.arcadeCtrlRow then refs.arcadeCtrlRow:SetVisible(false) end
    if refs.arcadeAutoBtn then refs.arcadeAutoBtn:SetVisible(false) end
    if refs.arcadeSwitchBtn then refs.arcadeSwitchBtn:SetVisible(false) end
    if root_ then root_:SetVisible(false) end
    -- 先通知桌面恢复版面（会把宿主容器隐藏），再把槽位挪回弹窗卡片
    local hosts = PcMiniPlayStage.embedHosts
    if hosts and hosts.onModeChange then hosts.onModeChange(false) end
    if wasEmbedded and popupCard_ then
        if popupCanvasSlot_ and popupCanvasSlot_.parent ~= popupCard_ then popupCard_:AddChild(popupCanvasSlot_) end
        if popupBarSlot_ and popupBarSlot_.parent ~= popupCard_ then popupCard_:AddChild(popupBarSlot_) end
        popupCanvasSlot_:SetStyle({ height = 264 })
        popupBarSlot_:SetStyle({ height = 46 })
        canvas_:SetStyle({ height = 264 })
    end
    closing_ = false
    local sNow = stateRef and stateRef()
    if ManualPlay.IsExhaustedGrace() and sNow and sNow.p1 and not sNow.p1.sleeping and ((sNow.p1.st and sNow.p1.st.en) or 0) <= 0 then
        Needs.FinalizeExhaustedCollapse(sNow, GameEngine.rng)
    end
    if wasOpen and onActionCb then onActionCb() end
end

function PcMiniPlayStage.IsManualEmbedded()
    return isOpen_ and manualEmbedded_ == true
end

function PcMiniPlayStage.IsOpen()
    return isOpen_
end

function PcMiniPlayStage.GetArcadeControlIds()
    local out = {}
    for i = 1, 4 do
        local b = refs.arcadeBtns[i]
        if b and b:IsVisible() and b._ctrlId then
            out[#out + 1] = b._ctrlId
        end
    end
    return out
end

syncInteractiveTally = function(cfg)
    if not cfg or not refs.tallyLbl then return end
    local tallyStr = (cfg.unitLabel == "元")
        and string.format("本场 +¥%d", floor(displayYield_ + 0.5))
        or string.format("本场 +%.1f万", displayYield_)
    refs.tallyLbl:SetText(tallyStr)
    refs.tallyLbl:SetFontColor(#particles_ > 0 and UITheme.C.gold or UITheme.C.cyan)
    if refs.embedTallyLbl then refs.embedTallyLbl:SetText(tallyStr) end
end

function PcMiniPlayStage.Tick(dt)
    if not isOpen_ or not sess_ then return end
    local step = min(0.05, max(0, dt or 0))
    animT_ = animT_ + step
    if shakeT_ > 0 then shakeT_ = max(0, shakeT_ - step) end
    if revealT_ > 0 then revealT_ = max(0, revealT_ - step) end
    if hitFlashT_ > 0 then hitFlashT_ = max(0, hitFlashT_ - step) end
    if actionBannerT_ > 0 then actionBannerT_ = max(0, actionBannerT_ - step) end

    -- 现实挂机保护：60 秒无操作自动切回挂机
    if manualEmbedded_ then
        if ManualPlay.Tick(step) then
            PcMiniPlayStage.Close()
            return
        end
        local left = ManualPlay.GetIdleLeft()
        if ManualPlay.IsExhaustedGrace() then
            refs.idleLbl:SetText("精力已见底 · 打完本轮将自动下机休息")
            refs.idleLbl:SetFontColor(UITheme.C.amber)
        elseif left <= 15 then
            refs.idleLbl:SetText(string.format("%d 秒无操作将切回自动", math.ceil(left)))
            refs.idleLbl:SetFontColor(UITheme.C.amber)
        elseif refs.idleLbl:GetText() ~= "" then
            refs.idleLbl:SetText("")
        end
    end

    for i = #particles_, 1, -1 do
        local pt = particles_[i]
        pt.t = pt.t + step
        if pt.t >= pt.delay + pt.dur then
            table.remove(particles_, i)
        end
    end

    local prevDisp = displayYield_
    local targetY = sess_.totalYield or 0
    if displayYield_ < targetY then
        displayYield_ = min(targetY, displayYield_ + max(0.2, (targetY - displayYield_) * min(1, step * 9)))
    else
        displayYield_ = targetY
    end
    if interactiveMode_ and sess_ and math.abs(displayYield_ - prevDisp) > 0.001 then
        syncInteractiveTally(MiniPlayEngine.GetConfig(sess_.gameKey))
    end

    -- 交互模式：交给专属玩法推进
    if interactiveMode_ then
        local mod = manualModule()
        if mod and mod.Tick then mod.Tick(step) end
        local phaseNow = manualPhase()
        if phaseNow ~= PcMiniPlayStage._lastRaidPhase then
            PcMiniPlayStage._lastRaidPhase = phaseNow
            PcMiniPlayStage.Refresh()
        end
        return
    end

    local prevCd = floor((sess_.cooldownLeft or 0) * 10)
    local readyNow = MiniPlayEngine.Tick(sess_, step, GameEngine.rng)
    local nextCd = floor((sess_.cooldownLeft or 0) * 10)
    if readyNow and sess_.gameKey == "boost" then
        local s = stateRef and stateRef()
        if sess_.orderFinished or not (s and MiniPlayEngine.FindActiveBoostWindow(s)) then
            PcMiniPlayStage.Close()
            return
        end
    end
    if readyNow or prevCd ~= nextCd then
        PcMiniPlayStage.Refresh()
    end
end

function PcMiniPlayStage.Refresh()
    if not isOpen_ or not sess_ then return end
    local s = stateRef and stateRef()
    local cfg = MiniPlayEngine.GetConfig(sess_.gameKey)
    refs.gameIcon:SetSource(ICON_TEX[sess_.gameKey] or ICON_TEX.gold, 1.0)
    refs.titleLbl:SetText(cfg.title or "实机开玩")

    -- 交互模式：文案随玩法 GetHudStatus 动态切换
    if interactiveMode_ then
        local tallyStr = (cfg.unitLabel == "元")
            and string.format("本场 +¥%d", floor(displayYield_ + 0.5))
            or string.format("本场 +%.1f万", displayYield_)
        refs.tallyLbl:SetText(tallyStr)
        refs.tallyLbl:SetFontColor(#particles_ > 0 and UITheme.C.gold or UITheme.C.cyan)
        refs.embedTallyLbl:SetText(tallyStr)
        refs.statusLbl:SetWidth(112)

        local mod = manualModule()
        local isArcade = ARCADE_MODES[interactiveMode_] == true
        local stTxt, lbl, variant = "就绪", "开始", "gold"
        if mod and mod.GetHudStatus then
            stTxt, lbl, variant = mod.GetHudStatus()
        end
        local exhaustedEnd = isRoundFinishedPhase() and (ManualPlay.IsExhaustedGrace() or (s and s.p1 and s.p1.st and (s.p1.st.en or 0) <= 0))
        if exhaustedEnd then
            lbl = "精力见底·收工休息"
            variant = "danger"
        end
        refs.statusLbl:SetText(stTxt or "就绪")
        if refs.embedStatusLbl then refs.embedStatusLbl:SetText(stTxt or "就绪") end
        if isArcade then
            refs.mmoActionRow:SetVisible(false)
            refs.arcadeCtrlRow:SetVisible(true)
            refs.arcadeAutoBtn:SetVisible(manualEmbedded_ == true)
            refs.arcadeSwitchBtn:SetVisible(manualEmbedded_ == true)
            local ctrls = (mod and mod.GetControls and mod.GetControls()) or {}
            if exhaustedEnd then
                ctrls = { { id = "exhausted", label = "精力见底·收工休息", variant = "danger", exhausted = true } }
            end
            for i = 1, 4 do
                local btn = refs.arcadeBtns[i]
                local c = ctrls[i]
                if btn then
                    if c then
                        btn:SetVisible(true)
                        btn:SetLabel(c.label or "操作")
                        btn:SetVariant(c.variant or "slate")
                        btn._ctrlId = c.id
                        btn._exhaustedClose = (c.exhausted == true)
                    else
                        btn:SetVisible(false)
                        btn._ctrlId = nil
                        btn._exhaustedClose = false
                    end
                end
            end
        else
            refs.mmoActionRow:SetVisible(true)
            refs.arcadeCtrlRow:SetVisible(false)
            refs.arcadeAutoBtn:SetVisible(false)
            refs.arcadeSwitchBtn:SetVisible(false)
            refs.actionBtn:SetLabel(lbl or "开始")
            refs.actionBtn:SetVariant(variant or "gold")
            refs.autoBtn:SetVisible(true)
        end
        return
    end
    if refs.mmoActionRow then refs.mmoActionRow:SetVisible(true) end
    if refs.arcadeCtrlRow then refs.arcadeCtrlRow:SetVisible(false) end
    if refs.arcadeAutoBtn then refs.arcadeAutoBtn:SetVisible(false) end
    if refs.arcadeSwitchBtn then refs.arcadeSwitchBtn:SetVisible(false) end
    refs.autoBtn:SetVisible(false)

    local valShow = displayYield_
    if (sess_.totalYield or 0) > 0 and valShow < (sess_.totalYield or 0) * 0.2 then
        valShow = sess_.totalYield
    end
    if sess_.gameKey == "boost" then
        local bw = s and MiniPlayEngine.FindActiveBoostWindow(s)
        local leftSlices = (bw and bw.boostLeft) or sess_.orderLeft or 0
        local winPct = sess_.orderWinPct or 78
        if bw then
            local p1Now = s.p1 --[[@as table|nil]]
            local hasSquad = p1Now and (p1Now.buddySlicesLeft or 0) > 0
            winPct = floor(Work.CalcBoostWinRate(s, bw, hasSquad) * 100 + 0.5)
        end
        refs.tallyLbl:SetText(sess_.orderFinished and "本单完结!"
            or string.format("剩%d局 · 赏¥%d", leftSlices, floor(valShow + 0.5)))
        refs.statusLbl:SetText(string.format("胜率%d%% · %s", winPct, UITheme.Utf8Trunc(sess_.orderTitle or "企聊派单", 6)))
    else
        if cfg.unitLabel == "元" then
            refs.tallyLbl:SetText(string.format("本场 +¥%d", floor(valShow + 0.5)))
        else
            refs.tallyLbl:SetText(string.format("本场 +%.1f万", valShow))
        end
        if sess_.mode == "grid" then
            refs.statusLbl:SetText(string.format("第%d轮 · 已开%d个", sess_.roomNum or 1, sess_.roundsDone or 0))
        else
            refs.statusLbl:SetText(string.format("第%d轮 · 爆装%d次", sess_.roomNum or 1, sess_.roundsDone or 0))
        end
    end
    refs.tallyLbl:SetFontColor((revealT_ > 1.3 or #particles_ > 0 or sess_.orderFinished) and UITheme.C.gold or UITheme.C.cyan)

    if sess_.phase == "cooldown" then
        refs.actionBtn:SetLabel(sess_.orderFinished and "本单完结" or string.format("读条 %.1fs", max(0, sess_.cooldownLeft or 0)))
        refs.actionBtn:SetVariant("slate")
    else
        refs.actionBtn:SetLabel(cfg.cta or "搜刮物资")
        refs.actionBtn:SetVariant("gold")
    end
end

return PcMiniPlayStage
