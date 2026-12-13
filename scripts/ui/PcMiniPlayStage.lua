-- ============================================================================
-- PcMiniPlayStage: 电脑显示器内嵌 6 款高波动盲盒手操舞台（零切屏 · 无脑爽感）
--   * 点击电脑画面任意游戏即可缩放展开；支持直接点选格盘宝箱 / 连点残血斩杀
--   * 每次开箱/斩杀必爆高落差盲盒（白/蓝/紫/金/大红光柱）+ 金币飞入累计特效 + 5秒读条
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
local ManualPlay = require("phase1/ManualPlay")

local PcMiniPlayStage = {}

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
}

local ICON_TEX = {
    gold      = "Textures/ui_hd/icons/cover_gold.png",
    raid      = "Textures/ui_hd/icons/cover_raid.png",
    boost     = "Textures/ui_hd/icons/cover_boost.png",
    companion = "Textures/ui_hd/icons/cover_companion.png",
    private   = "Textures/ui_hd/icons/cover_private.png",
    account   = "Textures/ui_hd/icons/cover_account.png",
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

-- 交互模式：raid = 亲自搜刮（三角洲式容器搜索）；gold = 翻格搬砖；private = 技能连招斩杀
-- 其余游戏为 nil，走原「点屏加速」演出
local MANUAL_MODES = { raid = "raid", gold = "gold", private = "private" }
local interactiveMode_ = nil
local manualEmbedded_ = false
local pointerDown_ = false
local pointerDragged_ = false
local downX_, downY_ = 0, 0

local refs = {
    gameIcon = nil,
    titleLbl = nil,
    tallyLbl = nil,
    statusLbl = nil,
    actionBtn = nil,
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

--- 把点击转给当前专属玩法
local function manualTap(wx, wy, cw, ch)
    if interactiveMode_ == "raid" then
        return RaidScavenge.TapCanvas(wx, wy, 0, 0, cw, ch)
    elseif interactiveMode_ == "gold" then
        return DungeonLoot.TapCanvas(wx, wy, 0, 0, cw, ch)
    elseif interactiveMode_ == "private" then
        return PrivateBlade.TapCanvas(wx, wy, 0, 0, cw, ch)
    end
    return false
end

--- 当前专属玩法的阶段名（驱动按钮文案）
local function manualPhase()
    if interactiveMode_ == "raid" then
        local st = RaidScavenge.GetState().spot
        return st and st.phase or "idle"
    elseif interactiveMode_ == "gold" then
        return DungeonLoot.GetState().phase
    elseif interactiveMode_ == "private" then
        return PrivateBlade.GetState().phase
    end
    return "idle"
end

--- 当前专属玩法的主按钮动作
local function manualPrimary()
    if interactiveMode_ == "raid" then
        return RaidScavenge.PrimaryAction()
    elseif interactiveMode_ == "gold" then
        return DungeonLoot.PrimaryAction()
    elseif interactiveMode_ == "private" then
        return PrivateBlade.PrimaryAction()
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
        if interactiveMode_ == "raid" then
            RaidScavenge.Render(nvg, l.x, l.y, l.w, l.h, animT_)
        elseif interactiveMode_ == "gold" then
            DungeonLoot.Render(nvg, l.x, l.y, l.w, l.h, animT_)
        else
            PrivateBlade.Render(nvg, l.x, l.y, l.w, l.h, animT_)
        end
        drawParticles(nvg, l.x, l.y)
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
        State.Toast(reason or "需先接QQ派单才能打农药")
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

function PcMiniPlayStage.Build(getStateFn, onActionFn)
    stateRef = getStateFn
    onActionCb = onActionFn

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
        end,
        onPointerMove = function(event, w)
            if not interactiveMode_ or not pointerDown_ then return end
            if not event or not event.y then return end
            if not pointerDragged_ then
                local dx = event.x - downX_
                local ddy = event.y - downY_
                if dx * dx + ddy * ddy > 36 then pointerDragged_ = true end
            end
        end,
        onPointerUp = function(event, w)
            pointerDown_ = false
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
                local l = w and w:GetAbsoluteLayout()
                local cw = (l and l.w > 8) and l.w or 320
                local ch = (l and l.h > 8) and l.h or 264
                if ev and ev.x and ev.y then
                    manualTap(ev.x, ev.y, cw, ch)
                else
                    manualPrimary()
                end
                return
            end
            local l = w and w:GetAbsoluteLayout()
            local cw = (l and l.w > 8) and l.w or 320
            local ch = (l and l.h > 8) and l.h or 264
            local pickedSlot = nil
            if sess_.mode == "grid" and ev and ev.x and ev.y then
                local cfg = MiniPlayEngine.GetConfig(sess_.gameKey)
                local cols, rows = cfg.cols or 3, cfg.rows or 2
                for idx = 1, cols * rows do
                    local gx, gy, gw, gh = calcGridCellRect(cw, ch, idx, cols, rows)
                    if ev.x >= gx and ev.x <= gx + gw and ev.y >= gy and ev.y <= gy + gh then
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
        width = 112, flexShrink = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.actionBtn = UITheme.Button {
        text = "搜刮物资", variant = "gold", flexGrow = 1, flexBasis = 0, height = 42, fontSize = 14,
        onClick = function()
            ManualPlay.NotifyAction()
            if interactiveMode_ then
                manualPrimary()
                return
            end
            PcMiniPlayStage.TapPrimary(nil)
        end,
    }
    refs.autoBtn = UITheme.Button {
        text = "切自动", variant = "slate", width = 64, height = 42, fontSize = 12, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            PcMiniPlayStage.SwitchToAuto()
        end,
    }
    -- 手操时右上角的 × 不显眼，这里给一个明确的「换游戏」入口：关掉手操回到游戏选单
    refs.switchBtn = UITheme.Button {
        text = "换游戏", variant = "slate", width = 64, height = 42, fontSize = 12, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            PcMiniPlayStage.Close()
            if onSwitchGameCb then onSwitchGameCb() end
        end,
    }
    refs.idleLbl = UI.Label {
        text = "", fontSize = 10, fontWeight = "normal", color = UITheme.C.textDim,
        width = "100%", height = 12, textAlign = "center", whiteSpace = "nowrap",
    }
    -- 嵌入模式下弹窗标题栏不在屏上：用这一行显示本场收益
    refs.embedTallyLbl = UI.Label {
        text = "本场 +0.0万", fontSize = 22, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", height = 30, textAlign = "center", whiteSpace = "nowrap",
    }

    -- 画布 / 控制条各占一个「槽」，手操时整槽被挪进显示器，退出时挪回弹窗卡片
    popupCanvasSlot_ = UI.Panel {
        width = "100%", height = 264, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { canvas_ },
    }
    popupBarSlot_ = UI.Panel {
        width = "100%", height = 46, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        flexDirection = "column", children = {
            refs.embedTallyLbl,
            UI.Row {
                width = "100%", height = 42, gap = 8, alignItems = "center",
                children = { refs.statusLbl, refs.actionBtn, refs.autoBtn, refs.switchBtn },
            },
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
            sess_.orderTitle = bw.orderTitle or bw.modeName or "QQ派单"
        end
    end
    isOpen_ = true
    shakeT_ = 0
    revealT_ = 0
    hitFlashT_ = 0
    particles_ = {}
    displayYield_ = 0
    pointerDown_ = false
    if interactiveMode_ then
        ManualPlay.Begin(key)
        local onRefresh = function()
            PcMiniPlayStage.Refresh()
            if onActionCb then onActionCb() end
        end
        if interactiveMode_ == "raid" then
            RaidScavenge.Reset()
            RaidScavenge.SetCallbacks(function(spotDef)
                -- 每处搜刮扣一次手操精力；精力不够则返回 nil，由 Resolve 中止这一处
                if not ManualPlay.ChargeEnergy(s) then return nil end
                local drop = MiniPlayEngine.RollLoot(s, "raid", GameEngine.rng, true)
                MiniPlayEngine.BoostDropTier(drop, spotDef.tierBonus or 0)
                MiniPlayEngine.ApplyDrop(s, "raid", drop, 0)
                sess_.totalYield = (sess_.totalYield or 0) + (drop.amount or 0)
                sess_.roundsDone = (sess_.roundsDone or 0) + 1
                if (MiniPlayEngine.TIER_ORDER[drop.tier] or 1) > (MiniPlayEngine.TIER_ORDER[sess_.bestTier] or 1) then
                    sess_.bestTier = drop.tier
                end
                return drop.tier
            end, onRefresh, GameEngine.rng, function()
                local sNow = stateRef and stateRef()
                return ManualPlay.CanAfford(sNow)
            end)
        elseif interactiveMode_ == "gold" then
            DungeonLoot.Reset()
            DungeonLoot.SetCallbacks(function()
                if not ManualPlay.ChargeEnergy(s) then return nil end
                local drop = MiniPlayEngine.RollLoot(s, "gold", GameEngine.rng, true)
                MiniPlayEngine.ApplyDrop(s, "gold", drop, 0)
                sess_.totalYield = (sess_.totalYield or 0) + (drop.amount or 0)
                sess_.roundsDone = (sess_.roundsDone or 0) + 1
                if (MiniPlayEngine.TIER_ORDER[drop.tier] or 1) > (MiniPlayEngine.TIER_ORDER[sess_.bestTier] or 1) then
                    sess_.bestTier = drop.tier
                end
                return drop.tier
            end, onRefresh, GameEngine.rng)
        elseif interactiveMode_ == "private" then
            PrivateBlade.Reset()
            PrivateBlade.SetCallbacks(function(skill)
                if not ManualPlay.ChargeEnergy(s) then return nil end
                local drop = MiniPlayEngine.RollLoot(s, "private", GameEngine.rng, true)
                MiniPlayEngine.BoostDropTier(drop, skill.bonus or 0)
                MiniPlayEngine.ApplyDrop(s, "private", drop, 0)
                sess_.totalYield = (sess_.totalYield or 0) + (drop.amount or 0)
                sess_.roundsDone = (sess_.roundsDone or 0) + 1
                if (MiniPlayEngine.TIER_ORDER[drop.tier] or 1) > (MiniPlayEngine.TIER_ORDER[sess_.bestTier] or 1) then
                    sess_.bestTier = drop.tier
                end
                return drop.tier
            end, onRefresh)
        end
    end
    PcMiniPlayStage._mount()
    if root_ then root_:SetVisible(not manualEmbedded_) end
    PcMiniPlayStage.Refresh()
end

--- 把画布/控制条挂到当前宿主：嵌入模式进显示器，否则回弹窗卡片
function PcMiniPlayStage._mount()
    local hosts = PcMiniPlayStage.embedHosts
    if manualEmbedded_ and hosts then
        hosts.screenHost:AddChild(popupCanvasSlot_)
        hosts.barHost:AddChild(popupBarSlot_)
        popupCanvasSlot_:SetStyle({ height = "100%" })
        popupBarSlot_:SetStyle({ height = 100 })
        canvas_:SetStyle({ height = "100%" })
        refs.embedTallyLbl:SetVisible(true)
        refs.idleLbl:SetHeight(14)
        -- 嵌入模式下弹窗标题栏（含 ×）不在屏上，靠这个按钮回游戏选单
        refs.switchBtn:SetVisible(true)
    else
        popupCard_:AddChild(popupCanvasSlot_)
        popupCard_:AddChild(popupBarSlot_)
        popupCanvasSlot_:SetStyle({ height = 264 })
        popupBarSlot_:SetStyle({ height = 46 })
        canvas_:SetStyle({ height = 264 })
        refs.embedTallyLbl:SetVisible(false)
        refs.idleLbl:SetHeight(12)
        refs.switchBtn:SetVisible(false)
    end
    if hosts and hosts.onModeChange then hosts.onModeChange(manualEmbedded_ == true) end
end

--- 切回自动挂机：手操结束，窗口恢复原来的自动战斗画面
function PcMiniPlayStage.SwitchToAuto()
    if not isOpen_ then return end
    PcMiniPlayStage.Close()
end

function PcMiniPlayStage.Close()
    local wasEmbedded = manualEmbedded_
    isOpen_ = false
    interactiveMode_ = nil
    manualEmbedded_ = false
    PcMiniPlayStage._lastRaidPhase = nil
    ManualPlay.End()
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
    if onActionCb then onActionCb() end
end

function PcMiniPlayStage.IsManualEmbedded()
    return isOpen_ and manualEmbedded_ == true
end

function PcMiniPlayStage.IsOpen()
    return isOpen_
end

function PcMiniPlayStage.Tick(dt)
    if not isOpen_ or not sess_ then return end
    local step = min(0.05, max(0, dt or 0))
    animT_ = animT_ + step
    if shakeT_ > 0 then shakeT_ = max(0, shakeT_ - step) end
    if revealT_ > 0 then revealT_ = max(0, revealT_ - step) end
    if hitFlashT_ > 0 then hitFlashT_ = max(0, hitFlashT_ - step) end

    -- 现实挂机保护：60 秒无操作自动切回挂机
    if manualEmbedded_ then
        if ManualPlay.Tick(step) then
            PcMiniPlayStage.Close()
            return
        end
        local left = ManualPlay.GetIdleLeft()
        if left <= 15 then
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

    local targetY = sess_.totalYield or 0
    if displayYield_ < targetY then
        displayYield_ = min(targetY, displayYield_ + max(0.2, (targetY - displayYield_) * min(1, step * 9)))
    else
        displayYield_ = targetY
    end

    -- 交互模式：交给专属玩法推进
    if interactiveMode_ then
        if interactiveMode_ == "raid" then
            RaidScavenge.Tick(step)
        elseif interactiveMode_ == "gold" then
            DungeonLoot.Tick(step)
        else
            PrivateBlade.Tick(step)
        end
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

    -- 交互模式：文案随阶段变化
    if interactiveMode_ then
        refs.tallyLbl:SetText(string.format("本场 +%.1f万", displayYield_))
        refs.tallyLbl:SetFontColor(#particles_ > 0 and UITheme.C.gold or UITheme.C.cyan)
        refs.embedTallyLbl:SetText(string.format("本场 +%.1f万", displayYield_))
        refs.statusLbl:SetWidth(118)

        local lbl, variant = "开始", "gold"
        if interactiveMode_ == "raid" then
            local st = RaidScavenge.GetState().spot
            local phase = st and st.phase or "idle"
            -- 嵌入模式下弹窗标题栏不在屏上，状态行带上搜刮点信息
            refs.statusLbl:SetText(string.format("第%d处·%s", RaidScavenge.GetState().spotIdx, st and st.def.name or ""))
            if phase == "idle" then
                lbl, variant = "搜刮这里", "gold"
            elseif phase == "crack" then
                if st.crackState == "ok" then
                    lbl, variant = "破解成功", "green"
                elseif st.crackState == "fail" then
                    lbl, variant = "重试中…", "danger"
                else
                    lbl, variant = "锁定该列", "cyan"
                end
            elseif phase == "seek" then
                lbl, variant = "探索中…", "cyan"
            elseif phase == "scan" then
                lbl, variant = "翻找中…", "cyan"
            elseif phase == "reveal" then
                lbl, variant = "收下", "green"
            end
        elseif interactiveMode_ == "gold" then
            local phase = DungeonLoot.GetState().phase
            refs.statusLbl:SetText("深渊宝箱群")
            if phase == "idle" then
                lbl, variant = "翻格搬砖", "gold"
            elseif phase == "seek" then
                lbl, variant = "探索中…", "cyan"
            elseif phase == "scan" then
                lbl, variant = "翻找中…", "cyan"
            elseif phase == "reveal" then
                lbl, variant = "收下", "green"
            end
        else
            local phase = PrivateBlade.GetState().phase
            local sk = PrivateBlade.SKILLS[PrivateBlade.GetState().skillIdx] --[[@as BladeSkill?]]
            refs.statusLbl:SetText(sk and sk.name or "技能盘")
            if phase == "idle" then
                lbl, variant = "释放技能", "gold"
            elseif phase == "charge" then
                lbl, variant = "蓄力中…", "cyan"
            elseif phase == "reveal" then
                lbl, variant = "收下", "green"
            end
        end
        refs.actionBtn:SetLabel(lbl)
        refs.actionBtn:SetVariant(variant)
        refs.autoBtn:SetVisible(true)
        return
    end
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
        refs.statusLbl:SetText(string.format("胜率%d%% · %s", winPct, UITheme.Utf8Trunc(sess_.orderTitle or "QQ派单", 6)))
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
