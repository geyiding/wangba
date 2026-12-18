-- ============================================================================
-- LivePkStage: 《暖心连麦》双人同框霓虹 PK + 接礼物 + 超级火箭偷塔冲刺
--   * 左粉金主播框 vs 右电光青赛博 DJ 框（随战况实时切换微笑/演唱/惊恐表情）
--   * 顶部粉青对冲 PK 血条 + 弹幕飘屏 + 可点击掉落豪礼（小花/墨镜/跑车/皇冠/火箭）
--   * Phase 1 才艺控场三选一叠加倍数 -> Phase 2 15秒双倍冲刺火箭偷塔 -> Phase 3 PK胜利领奖
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local ManualUiChrome = require("ui/ManualUiChrome")
local Audio = require("core/AudioService")

local LivePkStage = {}

local floor, min, max, sin, cos, abs = math.floor, math.min, math.max, math.sin, math.cos, math.abs

local BG_LIVE    = "Textures/ui_hd/pc/scene_companion.png"
local HOSTS_SPR  = "Textures/ui_hd/pc/manual/comp_hosts_sheet.png"
local GIFTS_SPR  = "Textures/ui_hd/pc/manual/comp_gifts_sheet.png"
local VFX_FIRE   = "Textures/ui_hd/pc/vfx/vfx_fire.png"
local VFX_BURST  = "Textures/ui_hd/pc/vfx/vfx_burst.png"

local STEP_EN_COST = 2

local TALENT_POOL = {
    { label = "甜美卖萌", pts = 1800, giftIdx = 1 },
    { label = "高音翻唱", pts = 2600, giftIdx = 3 },
    { label = "宠粉连招", pts = 3200, giftIdx = 5 },
}

local DANMAKU_LINES = {
    "榜一大哥进场了!",
    "这高音直接起飞",
    "快上超级火箭!!",
    "对面慌了哈哈哈",
    "猫耳主播冲第一!",
    "再来一首甜歌~",
}

local S = {
    phase = "warm_pk", -- warm_pk | sprint_pk | done
    roundIdx = 1,
    ourScore = 2400,
    rivalScore = 3100,
    mult = 1,
    timeLeft = 36.0,
    performCd = 0,
    rocketCd = 0,
    rivalBurstT = 2.4,
    hotChoice = 2,
    ourExpr = 1,   -- 1..3
    rivalExpr = 4, -- 4..6
    exprT = 0,
    gifts = {},
    spawnT = 0.4,
    danmaku = {},
    dmSpawnT = 0.2,
    vfxList = {},
    rocketBannerT = 0,
    bannerText = "超级火箭升空 · 双倍冲刺!",
    climaxFired = false,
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

local function randI(lo, hi)
    return floor(randF(lo, hi + 0.9999))
end

local function spawnGiftOrb(isBig)
    local gIdx = isBig and randI(4, 6) or randI(1, 5)
    local pts = (gIdx == 6 and 6800) or (gIdx == 5 and 3600) or (gIdx == 4 and 2400) or (gIdx == 3 and 1800) or 780
    S.gifts[#S.gifts + 1] = {
        giftIdx = gIdx,
        pts = pts,
        rx = randF(0.18, 0.82),
        ry = randF(0.46, 0.64),
        vy = -randF(0.03, 0.07),
        life = 4.2,
        t = 0,
        big = (gIdx >= 5),
    }
end

function LivePkStage.Reset()
    S.phase = "warm_pk"
    S.roundIdx = 1
    S.ourScore = 2400
    S.rivalScore = 3100
    S.mult = 1
    S.timeLeft = 36.0
    S.performCd = 0
    S.rocketCd = 0
    S.rivalBurstT = 2.4
    S.hotChoice = 2
    S.ourExpr = 1
    S.rivalExpr = 4
    S.exprT = 0
    S.gifts = {}
    S.danmaku = {}
    S.vfxList = {}
    S.rocketBannerT = 0
    S.bannerText = "超级火箭升空 · 双倍冲刺!"
    S.climaxFired = false
    S.spawnT = 0.3
    S.dmSpawnT = 0.1
    S.floatPool = NumberFont.CreateFloatPool(24)
    spawnGiftOrb(false)
    spawnGiftOrb(false)
    spawnGiftOrb(true)
end

function LivePkStage.SetCallbacks(onStepSettle, onRefresh, rng, canAffordFn)
    S.onSettle = onStepSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAffordFn = canAffordFn
end

function LivePkStage.GetState()
    return S
end

function LivePkStage.TalentCardRect(idx, x, y, w, h)
    local bw, bh = min(88, floor((w - 28) / 3)), 38
    local gap = 6
    local totalW = bw * 3 + gap * 2
    local sx = x + (w - totalW) * 0.5 + (idx - 1) * (bw + gap)
    local sy = y + h - bh - 6
    return sx, sy, bw, bh
end

local function spawnPop(wx, wy, val, style)
    if not S.floatPool then return end
    local cx = min((S.view.x or 0) + (S.view.w or 320) - 68, max((S.view.x or 0) + 68, wx))
    S.floatPool:Spawn(style or "crit", string.format("[icon]+%d!", floor(val)), cx, wy, {
        height = (style == "crit") and 22 or 18,
        vy = -44,
        gravity = 60,
        duration = 0.85,
    })
end

local function updateExpressions()
    if S.ourScore > S.rivalScore + 1500 then
        S.rivalExpr = 6 -- 惊恐失态
        if S.exprT <= 0 then S.ourExpr = 3 end
    elseif S.ourScore > S.rivalScore then
        S.rivalExpr = 5
        if S.exprT <= 0 then S.ourExpr = 2 end
    else
        S.rivalExpr = 4
        if S.exprT <= 0 then S.ourExpr = 1 end
    end
end

local function addOurPoints(basePts, cx, cy, isRocket)
    local pts = floor(basePts * S.mult * (S.phase == "sprint_pk" and 2 or 1))
    S.ourScore = S.ourScore + pts
    S.ourExpr = isRocket and 3 or 2
    S.exprT = 1.1
    updateExpressions()
    spawnPop(cx, cy, pts, isRocket and "crit" or "heal")
end

function LivePkStage.PickTalent(idx)
    if S.phase == "done" then
        if S.canAffordFn and not S.canAffordFn(STEP_EN_COST, true) then return false end
        LivePkStage.Reset()
        if S.onRefresh then S.onRefresh() end
        return true
    end
    if S.phase == "sprint_pk" then
        return LivePkStage.HypeRocket()
    end
    if S.performCd > 0 then return false end
    if S.canAffordFn and not S.canAffordFn(1) then return false end

    local tDef = TALENT_POOL[idx] or TALENT_POOL[1]
    local isHot = (idx == S.hotChoice)
    if isHot then S.mult = min(3, S.mult + 1) end

    local sx, sy, sw, sh = LivePkStage.TalentCardRect(idx, S.view.x, S.view.y, S.view.w, S.view.h)
    addOurPoints(tDef.pts * (isHot and 1.5 or 1.0), sx + sw * 0.5, sy - 10, isHot)
    S.vfxList[#S.vfxList + 1] = { sheet = VFX_BURST, x = sx + sw * 0.5, y = sy - 14, t = 0, dur = 0.36, sz = 78 }
    spawnGiftOrb(isHot)
    spawnGiftOrb(false)

    if S.roundIdx < 3 then
        S.roundIdx = S.roundIdx + 1
        S.performCd = 2.5
        S.hotChoice = (S.hotChoice % 3) + 1
        local fxX = (sx + sw * 0.5 - (S.view.x or 0)) / max(1, S.view.w or 320)
        if S.onSettle then S.onSettle({ chargeEn = STEP_EN_COST, yieldMul = 0.68, fxX = fxX, fxY = 0.65 }) end
        Audio.Play("sfx_party_pop")
    else
        S.phase = "sprint_pk"
        S.timeLeft = 16.0
        S.rocketCd = 0
        S.rivalBurstT = 2.2
        S.rocketBannerT = 2.6
        local fxX = (sx + sw * 0.5 - (S.view.x or 0)) / max(1, S.view.w or 320)
        if S.onSettle then S.onSettle({ chargeEn = STEP_EN_COST, yieldMul = 0.80, fxX = fxX, fxY = 0.65 }) end
        spawnGiftOrb(true)
        spawnGiftOrb(true)
        Audio.Play("sfx_cheer")
    end
    if S.onRefresh then S.onRefresh() end
    return true
end

function LivePkStage.HypeRocket()
    if S.phase == "done" then
        return LivePkStage.PickTalent(1)
    end
    if S.rocketCd > 0 then return false end
    if S.canAffordFn and not S.canAffordFn(1) then return false end

    local cx, cy = S.view.x + S.view.w * 0.24, S.view.y + S.view.h * 0.42
    local isClimax = (S.phase == "sprint_pk" and (S.timeLeft or 16) <= 6.0)
    addOurPoints(isClimax and 3840 or 2400, cx, cy, true)
    S.rocketCd = 2.6
    S.bannerText = isClimax and "★ 终局双倍暴击! 超级火箭升空!" or "超级火箭升空 · 双倍冲刺!"
    S.rocketBannerT = 1.6
    S.vfxList[#S.vfxList + 1] = { sheet = VFX_FIRE, x = cx, y = cy, t = 0, dur = 0.44, sz = 108 }
    Audio.Play("sfx_rocket")
    if S.onRefresh then S.onRefresh() end
    return true
end

function LivePkStage.CatchGift(idx)
    local g = S.gifts[idx]
    if not g then return false end
    local gx, gy = S.view.x + S.view.w * g.rx, S.view.y + S.view.h * g.ry
    addOurPoints(g.pts, gx, gy, g.big)
    S.vfxList[#S.vfxList + 1] = { sheet = VFX_BURST, x = gx, y = gy, t = 0, dur = 0.34, sz = 72 }
    table.remove(S.gifts, idx)
    Audio.Play(g.big and "sfx_party_pop" or "wb_cash")
    if S.onRefresh then S.onRefresh() end
    return true
end

function LivePkStage.PrimaryAction()
    if S.phase == "done" then
        return LivePkStage.PickTalent(1)
    elseif S.phase == "sprint_pk" then
        if S.rocketCd > 0 and #S.gifts > 0 then
            return LivePkStage.CatchGift(#S.gifts)
        end
        return LivePkStage.HypeRocket()
    end
    if S.performCd > 0 and #S.gifts > 0 then
        return LivePkStage.CatchGift(#S.gifts)
    end
    return LivePkStage.PickTalent(S.hotChoice or 2)
end

function LivePkStage.TapCanvas(wx, wy, x, y, w, h)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    if S.phase == "done" then
        return LivePkStage.PickTalent(1)
    end

    -- 优先检测接礼物球
    for i = #S.gifts, 1, -1 do
        local g = S.gifts[i]
        local gx, gy = x + w * g.rx, y + h * g.ry
        if abs(wx - gx) < 26 and abs(wy - gy) < 26 then
            return LivePkStage.CatchGift(i)
        end
    end

    if S.phase == "warm_pk" then
        for i = 1, 3 do
            local cx, cy, cw, ch = LivePkStage.TalentCardRect(i, x, y, w, h)
            if wx >= cx and wx <= cx + cw and wy >= cy and wy <= cy + ch then
                return LivePkStage.PickTalent(i)
            end
        end
    end
    return LivePkStage.PrimaryAction()
end

function LivePkStage.OnExit()
    if S.phase ~= "done" and S.ourScore > 2400 and S.onSettle then
        S.onSettle({ chargeEn = 0, yieldMul = 0.45, silent = true })
    end
end

function LivePkStage.GetHudStatus()
    if S.phase == "done" then
        return (S.ourScore >= S.rivalScore) and "PK完胜 · 榜一打赏" or "PK结束 · 遗憾惜败", "下场连麦", "gold"
    elseif S.phase == "sprint_pk" then
        local btnLbl = (S.rocketCd > 0) and string.format("充能 %.1fs", S.rocketCd) or "狂刷火箭"
        return string.format("双倍冲刺 %ds · ×%d热度", floor(S.timeLeft + 0.5), S.mult), btnLbl, (S.rocketCd > 0) and "cyan" or "gold"
    end
    local btnLbl = (S.performCd > 0) and string.format("演出 %.1fs", S.performCd) or "选热榜技"
    return string.format("才艺拉票 %d/3 · ×%d热度", S.roundIdx, S.mult), btnLbl, (S.performCd > 0) and "cyan" or "gold"
end

function LivePkStage.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.rocketBannerT > 0 then S.rocketBannerT = max(0, S.rocketBannerT - step) end
    if S.performCd > 0 then
        S.performCd = max(0, S.performCd - step)
        if S.performCd <= 0 and S.onRefresh then S.onRefresh() end
    end
    if S.rocketCd > 0 then
        S.rocketCd = max(0, S.rocketCd - step)
        if S.rocketCd <= 0 and S.onRefresh then S.onRefresh() end
    end
    if S.exprT > 0 then
        S.exprT = max(0, S.exprT - step)
        if S.exprT <= 0 then updateExpressions() end
    end

    if S.phase == "warm_pk" or S.phase == "sprint_pk" then
        S.timeLeft = max(0, S.timeLeft - step)
        S.rivalScore = S.rivalScore + floor(step * (S.phase == "sprint_pk" and 420 or 180))
        if S.phase == "sprint_pk" then
            S.rivalBurstT = S.rivalBurstT - step
            if S.rivalBurstT <= 0 then
                S.rivalBurstT = 2.4
                local catchup = (S.ourScore > S.rivalScore + 6000) and 3200 or 1800
                S.rivalScore = S.rivalScore + catchup
                updateExpressions()
            end
            if S.timeLeft <= 6.0 and not S.climaxFired then
                S.climaxFired = true
                S.bannerText = "★ 榜一大哥空降! 最后6秒火箭暴击!"
                S.rocketBannerT = 2.5
                spawnGiftOrb(true)
            end
            if S.timeLeft <= 0 then
                S.phase = "done"
                S.rocketBannerT = 0
                local won = S.ourScore >= S.rivalScore
                if S.onSettle then
                    S.onSettle({
                        chargeEn = STEP_EN_COST,
                        yieldMul = won and 1.25 or 0.78,
                        tierBonus = won and 1 or 0,
                        fxX = 0.5,
                        fxY = 0.42,
                        isRoundEnd = true,
                    })
                end
                Audio.Play("sfx_cheer")
                if S.onRefresh then S.onRefresh() end
            end
        elseif S.phase == "warm_pk" and S.timeLeft <= 0 then
            S.phase = "sprint_pk"
            S.timeLeft = 16.0
            S.rocketCd = 0
            S.rivalBurstT = 2.2
            S.rocketBannerT = 2.6
            spawnGiftOrb(true)
            Audio.Play("sfx_cheer")
            if S.onRefresh then S.onRefresh() end
        end

        S.spawnT = S.spawnT - step
        if S.spawnT <= 0 and #S.gifts < 5 then
            S.spawnT = (S.phase == "sprint_pk") and 0.9 or 1.6
            spawnGiftOrb(S.phase == "sprint_pk")
        end

        S.dmSpawnT = S.dmSpawnT - step
        if S.dmSpawnT <= 0 and #S.danmaku < 4 then
            S.dmSpawnT = 1.4
            S.danmaku[#S.danmaku + 1] = {
                text = DANMAKU_LINES[randI(1, #DANMAKU_LINES)],
                rx = 1.05,
                ry = randF(0.48, 0.72),
                spd = randF(0.16, 0.24),
            }
        end
    end

    for i = #S.gifts, 1, -1 do
        local g = S.gifts[i]
        g.t = g.t + step
        g.ry = g.ry + g.vy * step
        if g.t >= g.life then table.remove(S.gifts, i) end
    end
    for i = #S.danmaku, 1, -1 do
        local d = S.danmaku[i]
        d.rx = d.rx - d.spd * step
        if d.rx < -0.35 then table.remove(S.danmaku, i) end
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

local function drawVsBar(nvg, x, y, w)
    local bw, bh = min(w - 14, 286), 38
    local bx, by = x + (w - bw) * 0.5, y + 3
    local total = max(1, S.ourScore + S.rivalScore)
    local pct = max(0.12, min(0.88, S.ourScore / total))

    -- 内部粉红 vs 电青对冲条
    local innerX, innerY, innerW, innerH = bx + 20, by + 12, bw - 40, 14
    nvgBeginPath(nvg)
    nvgRect(nvg, innerX, innerY, innerW * pct, innerH)
    nvgFillColor(nvg, nvgRGBA(245, 76, 152, 238))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, innerX + innerW * pct, innerY, innerW * (1 - pct), innerH)
    nvgFillColor(nvg, nvgRGBA(48, 186, 255, 238))
    nvgFill(nvg)

    ManualUiChrome.DrawStretch(nvg, "live_vs_bar", bx, by, bw, bh, 0.98)

    setFont(nvg, 9.5, { 255, 244, 250 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, innerX + 6, by + bh * 0.5, tostring(S.ourScore), nil)

    setFont(nvg, 9.5, { 236, 250, 255 }, 255)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_MIDDLE or 16))
    nvgText(nvg, innerX + innerW - 6, by + bh * 0.5, tostring(S.rivalScore), nil)
end

local function drawCamFrame(nvg, cx, cy, cw, ch, camKey, hostIdx)
    -- 深色直播间底景 + 剪裁立绘 + 整框霓虹相机压边（保持四角桃心/机甲装饰比例不畸变）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx + 12, cy + 10, cw - 24, ch - 20, 6)
    nvgFillColor(nvg, nvgRGBA(18, 12, 32, 225))
    nvgFill(nvg)

    nvgSave(nvg)
    nvgIntersectScissor(nvg, cx + 12, cy + 10, max(4, cw - 24), max(4, ch - 20))
    SpriteSheet.DrawGridIcon(nvg, HOSTS_SPR, hostIdx, 3, 2, cx + 8, cy + 6, cw - 16, ch - 12)
    nvgRestore(nvg)

    ManualUiChrome.DrawStretch(nvg, camKey, cx, cy, cw, ch, 1.0)
end

function LivePkStage.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    UITheme.DrawImageFit(nvg, BG_LIVE, x, y, w, h, 1.0, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(10, 6, 22, 62))
    nvgFill(nvg)

    -- 双主播同框镜头
    local camW = min(floor((w - 26) * 0.5), 148)
    local camH = floor(camW * 0.72)
    local camY = y + 46
    drawCamFrame(nvg, x + 8, camY, camW, camH, "live_cam_pink", S.ourExpr or 1)
    drawCamFrame(nvg, x + w - 8 - camW, camY, camW, camH, "live_cam_cyan", S.rivalExpr or 4)

    -- 飘屏弹幕与礼物仅在进行中展示（结算态聚焦胜出面板）
    if S.phase ~= "done" then
        nvgSave(nvg)
        nvgIntersectScissor(nvg, x + 6, y + 6, max(10, w - 12), max(10, h - 12))
        for _, dm in ipairs(S.danmaku) do
            setFont(nvg, 10, { 255, 240, 250 }, 220)
            nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
            local dx = min(x + w - 72, x + w * dm.rx)
            nvgText(nvg, dx, y + h * dm.ry, dm.text, nil)
        end
        nvgRestore(nvg)

        for _, g in ipairs(S.gifts) do
            local gx, gy = x + w * g.rx, y + h * g.ry
            local bob = sin(t * 4 + g.rx * 10) * 3
            local sz = g.big and 40 or 32
            nvgBeginPath(nvg)
            nvgCircle(nvg, gx, gy + bob, sz * 0.55)
            nvgFillPaint(nvg, nvgRadialGradient(nvg, gx, gy + bob, 2, sz * 0.55,
                g.big and nvgRGBA(255, 118, 212, 130) or nvgRGBA(120, 218, 255, 100), nvgRGBA(0, 0, 0, 0)))
            nvgFill(nvg)
            SpriteSheet.DrawGridIcon(nvg, GIFTS_SPR, g.giftIdx, 3, 2, gx - sz * 0.5, gy - sz * 0.5 + bob, sz, sz)
        end
    end

    if S.phase == "warm_pk" then
        -- 底部 3 张才艺控场霓虹牌
        local busy = S.performCd > 0
        for i, td in ipairs(TALENT_POOL) do
            local cx, cy, cw, ch = LivePkStage.TalentCardRect(i, x, y, w, h)
            local isHot = (i == S.hotChoice)
            ManualUiChrome.DrawNineSlice(nvg, (isHot and not busy) and "deck_btn_gold" or "live_card_btn", cx, cy, cw, ch, nil, nil, nil, nil, busy and 0.68 or 1.0)
            setFont(nvg, 10.5, (isHot and not busy) and { 38, 22, 6 } or { 255, 232, 248 }, 255)
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgText(nvg, cx + cw * 0.5, cy + ch * 0.42, td.label, nil)
            setFont(nvg, 8.5, (isHot and not busy) and { 112, 48, 8 } or { 255, 198, 232 }, 240)
            local subLbl = busy and string.format("演出 %.1fs", S.performCd) or (isHot and "热榜 ×2" or "拉票")
            nvgText(nvg, cx + cw * 0.5, cy + ch * 0.74, subLbl, nil)
        end
    elseif S.phase == "sprint_pk" then
        local bw, bh = min(w - 28, 240), 42
        local bx, by = x + (w - bw) * 0.5, y + h - 50
        ManualUiChrome.DrawNineSlice(nvg, "live_card_btn", bx, by, bw, bh)
        setFont(nvg, 12.5, { 255, 226, 112 }, 255)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, x + w * 0.5, by + bh * 0.5, "速点礼物或疯狂刷火箭偷塔!", nil)
    else
        local bw, bh = min(w * 0.84, 266), 112
        local cx, cy = x + w * 0.5, y + h - 68
        local won = (S.ourScore >= S.rivalScore)
        ManualUiChrome.DrawNineSlice(nvg, "live_win_panel", cx - bw * 0.5, cy - bh * 0.5, bw, bh)
        setFont(nvg, 14.5, { 255, 226, 116 }, 255)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, cx, cy - 14, won and "连麦PK完胜!" or "PK惜败 · 人气提升", nil)
        setFont(nvg, 11, { 255, 212, 236 }, 245)
        nvgText(nvg, cx, cy + 6, string.format("总热度 %d vs %d", S.ourScore, S.rivalScore), nil)
        setFont(nvg, 9.5, { 236, 224, 248 }, 235)
        nvgText(nvg, cx, cy + 24, "点屏幕或下方开启下场连麦", nil)
    end

    if S.phase ~= "done" and S.rocketBannerT > 0 then
        local bw, bh = min(w * 0.78, 248), 48
        local bx, by = x + (w - bw) * 0.5, y + camH + 46
        ManualUiChrome.DrawStretch(nvg, "live_hype_banner", bx, by, bw, bh, min(1, S.rocketBannerT * 2))
        setFont(nvg, 11.5, { 255, 248, 224 }, 255)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgText(nvg, x + w * 0.56, by + bh * 0.5, S.bannerText or "超级火箭升空 · 双倍冲刺!", nil)
    end

    for _, vf in ipairs(S.vfxList) do
        local fi = floor((vf.t / vf.dur) * 15)
        SpriteSheet.DrawAdditiveFrame(nvg, vf.sheet, fi, 4, 4, vf.x - vf.sz * 0.5, vf.y - vf.sz * 0.5, vf.sz, vf.sz)
    end

    if S.floatPool then S.floatPool:Render(nvg) end

    drawVsBar(nvg, x, y, w)

    nvgRestore(nvg)
end

return LivePkStage
