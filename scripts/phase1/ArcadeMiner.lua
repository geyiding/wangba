-- ============================================================================
-- ArcadeMiner: 《怀旧矿洞 · 掘金冲榜》经典黄金矿工抓矿玩法
--   * 2 轮矿洞冲榜（每轮 34 秒，目标 $650 / $1150），木梁黄铜绞盘摆钩（-68°~+68°）
--   * 真实重量牵引速率 + TNT 炸药桶连锁清石 + 每轮配备 2 枚「随身炸药」可炸断重石
--   * 纯手动操控：轻点画布或「放钩掘金」出钩；误抓沉重顽石可点「炸石」立刻脱钩抢时间
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local Audio = require("core/AudioService")

local ArcadeMiner = {}

local floor, min, max, sin, cos, sqrt, rad = math.floor, math.min, math.max, math.sin, math.cos, math.sqrt, math.rad

local BG_TEX    = "Textures/ui_hd/pc/scene_miner.jpg"
local SPR_TEX   = "Textures/ui_hd/pc/manual/arcade_miner_sprites.png"
local VFX_BURST = "Textures/ui_hd/pc/vfx/vfx_burst.png"
local VFX_FIRE  = "Textures/ui_hd/pc/vfx/vfx_fire.png"

local AW, AH = 320, 264
local PIVOT_X, PIVOT_Y = 160, 56
local WAVE_SEC = 34.0
local STEP_EN_COST = 3
local QUOTAS = { 650, 1150 }

local S = {
    phase = "swing", -- "swing" | "extend" | "retract" | "done"
    wave = 1,
    timeLeft = WAVE_SEC,
    score = 0,
    quota = QUOTAS[1],
    angle = 0,
    angDir = 1,
    ropeLen = 22,
    grabbed = nil,
    dynamites = 2,
    items = {},
    bannerT = 0,
    bannerText = "",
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

local function populateWave(waveNum)
    S.wave = waveNum
    S.phase = "swing"
    S.timeLeft = WAVE_SEC
    S.quota = QUOTAS[waveNum] or QUOTAS[#QUOTAS]
    S.ropeLen = 22
    S.grabbed = nil
    S.dynamites = 2

    -- 矿脉点位（固定 320x264 虚拟坐标系，永不溢出且构图均衡）
    if waveNum == 1 then
        S.items = {
            { x = 76,  y = 148, sz = 32, spr = 2, val = 240, weight = 2.0, kind = "gold" },
            { x = 248, y = 142, sz = 36, spr = 2, val = 320, weight = 2.4, kind = "gold" },
            { x = 158, y = 210, sz = 30, spr = 3, val = 480, weight = 1.2, kind = "diamond" },
            { x = 114, y = 188, sz = 30, spr = 4, val = 300, weight = 1.3, kind = "bag" },
            { x = 205, y = 184, sz = 34, spr = 5, val = 25,  weight = 3.8, kind = "rock" },
            { x = 50,  y = 202, sz = 32, spr = 5, val = 30,  weight = 3.9, kind = "rock" },
            { x = 266, y = 204, sz = 28, spr = 6, val = 120, weight = 1.0, kind = "tnt" },
            { x = 160, y = 134, sz = 24, spr = 2, val = 150, weight = 1.3, kind = "gold" },
        }
        S.bannerText = "第1层矿洞 · 瞄准大金与青钻放钩!"
    else
        S.items = {
            { x = 58,  y = 164, sz = 28, spr = 3, val = 520, weight = 1.2, kind = "diamond" },
            { x = 258, y = 156, sz = 30, spr = 3, val = 560, weight = 1.2, kind = "diamond" },
            { x = 158, y = 168, sz = 38, spr = 2, val = 420, weight = 2.6, kind = "gold" },
            { x = 104, y = 216, sz = 30, spr = 4, val = 360, weight = 1.3, kind = "bag" },
            { x = 212, y = 216, sz = 28, spr = 6, val = 160, weight = 1.0, kind = "tnt" },
            { x = 96,  y = 136, sz = 32, spr = 5, val = 25,  weight = 3.8, kind = "rock" },
            { x = 222, y = 136, sz = 32, spr = 5, val = 25,  weight = 3.8, kind = "rock" },
            { x = 160, y = 226, sz = 26, spr = 2, val = 220, weight = 1.5, kind = "gold" },
        }
        S.bannerText = "第2层深矿 · 双青钻现身! 误抓重石快炸石!"
    end
    S.bannerT = 2.0
    notifyRefresh()
end

function ArcadeMiner.Reset()
    S.score = 0
    S.angle = -26
    S.angDir = 1
    S.lastPayout = nil
    S.vfxList = {}
    if not S.floatPool then
        S.floatPool = NumberFont.CreateFloatPool()
    else
        S.floatPool:Clear()
    end
    populateWave(1)
end

function ArcadeMiner.SetCallbacks(onSettle, onRefresh, rng, canAffordFn)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAffordFn = canAffordFn
end

function ArcadeMiner.GetState()
    return S
end

function ArcadeMiner.GetHudStatus()
    if S.phase == "done" then
        local txt = (S.lastPayout and S.lastPayout.text) or string.format("$%d", floor(S.score + 0.5))
        return string.format("总采$%d · %s", floor(S.score + 0.5), txt), "再来一局", "gold"
    end
    return string.format("%d/2层·$%d·%ds", S.wave, floor(S.score + 0.5), max(0, floor(S.timeLeft + 0.5))),
        (S.phase == "swing" and "放钩掘金" or "收钩中..."), "gold"
end

function ArcadeMiner.GetControls()
    if S.phase == "done" then
        return {
            { id = "restart", label = "再来一局", variant = "gold" },
        }
    end
    local canBomb = (S.dynamites > 0 and S.phase == "retract" and S.grabbed ~= nil)
    return {
        { id = "hook", label = (S.phase == "swing") and "放钩掘金" or "收钩中...", variant = (S.phase == "swing") and "gold" or "slate" },
        { id = "dynamite", label = string.format("炸石 ×%d", S.dynamites), variant = canBomb and "danger" or "cyan" },
    }
end

local function launchHook()
    if S.phase == "done" then
        ArcadeMiner.Reset()
        return true
    end
    if S.phase ~= "swing" then return false end
    if S.score == 0 and S.wave == 1 and S.canAffordFn and not S.canAffordFn(STEP_EN_COST, true) then
        return false
    end
    S.phase = "extend"
    Audio.Play("sfx_chain_hook")
    notifyRefresh()
    return true
end

local function useDynamite()
    if S.phase ~= "retract" or not S.grabbed or S.dynamites <= 0 then
        if S.phase == "swing" then
            S.bannerText = "拉到慢重石时点「炸石」可秒炸脱钩!"
            S.bannerT = 1.4
        end
        return false
    end
    S.dynamites = S.dynamites - 1
    local tipX = PIVOT_X + sin(rad(S.angle)) * S.ropeLen
    local tipY = PIVOT_Y + cos(rad(S.angle)) * S.ropeLen
    S.vfxList[#S.vfxList + 1] = { kind = "fire", x = tipX, y = tipY, t = 0, dur = 0.42, sz = 56 }
    S.grabbed = nil
    S.bannerText = "炸药脱钩! 立刻飞速收爪!"
    S.bannerT = 1.4
    Audio.Play("sfx_explosion")
    notifyRefresh()
    return true
end

function ArcadeMiner.OnControl(ctrlId)
    if S.phase == "done" and ctrlId == "restart" then
        ArcadeMiner.Reset()
        return true
    end
    if ctrlId == "hook" then return launchHook()
    elseif ctrlId == "dynamite" then return useDynamite()
    end
    return false
end

function ArcadeMiner.PrimaryAction()
    return launchHook()
end

function ArcadeMiner.OnPointerDown()
    return false
end

function ArcadeMiner.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "done" then
        ArcadeMiner.Reset()
        return true
    end
    -- 拉回时轻点画布也能直接触发随身炸石或提示
    if S.phase == "retract" and S.grabbed and S.dynamites > 0 then
        return useDynamite()
    end
    return launchHook()
end

local function triggerTntBlast(cx, cy)
    S.vfxList[#S.vfxList + 1] = { kind = "fire", x = cx, y = cy, t = 0, dur = 0.45, sz = 78 }
    for i = #S.items, 1, -1 do
        local it = S.items[i]
        local d = sqrt((it.x - cx) ^ 2 + (it.y - cy) ^ 2)
        if d <= 72 and it.kind == "rock" then
            S.score = S.score + 60
            table.remove(S.items, i)
        end
    end
    if S.onSettle then
        S.onSettle({
            chargeEn = 0,
            directCash = 8,
            tier = "blue",
            fxLabel = "TNT爆破",
            fxX = cx / AW,
            fxY = cy / AH,
        })
    end
    S.bannerText = "TNT 炸药桶引爆 · 顽石全清空!"
    S.bannerT = 1.6
    Audio.Play("sfx_explosion")
end

local function settleWaveReward(won)
    if S.onSettle then
        local ratio = min(1.5, S.score / max(1, S.quota))
        local isFinal = (S.wave >= #QUOTAS)
        local yMul = min(2.20, (0.45 + ratio * 0.55) * (won and 1.25 or 0.90))
        local _, drop = S.onSettle({
            chargeEn = STEP_EN_COST,
            yieldMul = yMul,
            minTier = (won and ratio >= 1.15 and "gold") or (won and "purple") or "blue",
            isRoundEnd = isFinal,
            fxX = 0.5,
            fxY = 0.35,
        })
        if drop then S.lastPayout = drop end
    end
end

function ArcadeMiner.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.bannerT > 0 then S.bannerT = max(0, S.bannerT - step) end
    if S.floatPool then S.floatPool:Update(step) end

    for i = #S.vfxList, 1, -1 do
        local vf = S.vfxList[i]
        vf.t = vf.t + step
        if vf.t >= vf.dur then table.remove(S.vfxList, i) end
    end

    if S.phase == "done" then return end

    S.timeLeft = max(0, S.timeLeft - step)
    if S.timeLeft <= 0 or #S.items == 0 then
        local won = S.score >= S.quota
        settleWaveReward(won)
        if S.wave < #QUOTAS then
            populateWave(S.wave + 1)
        else
            S.phase = "done"
            S.bannerText = won and "矿洞采满双指标 · 大胜归来!" or "矿车发车 · 本局结算!"
            S.bannerT = 2.6
            notifyRefresh()
        end
        return
    end

    if S.phase == "swing" then
        S.angle = S.angle + S.angDir * 72 * step
        if S.angle >= 68 then S.angle = 68; S.angDir = -1
        elseif S.angle <= -68 then S.angle = -68; S.angDir = 1 end
    elseif S.phase == "extend" then
        S.ropeLen = S.ropeLen + 235 * step
        local tipX = PIVOT_X + sin(rad(S.angle)) * S.ropeLen
        local tipY = PIVOT_Y + cos(rad(S.angle)) * S.ropeLen

        for i = #S.items, 1, -1 do
            local it = S.items[i]
            local d = sqrt((tipX - it.x) ^ 2 + (tipY - it.y) ^ 2)
            if d <= it.sz * 0.48 + 7 then
                table.remove(S.items, i)
                if it.kind == "tnt" then
                    S.score = S.score + it.val
                    triggerTntBlast(it.x, it.y)
                    S.phase = "retract"
                    S.grabbed = nil
                else
                    S.grabbed = it
                    S.phase = "retract"
                end
                Audio.Play("sfx_metal_grab")
                notifyRefresh()
                break
            end
        end

        if S.phase == "extend" and (tipX <= 8 or tipX >= AW - 8 or tipY >= AH - 10) then
            S.phase = "retract"
            S.grabbed = nil
            notifyRefresh()
        end
    elseif S.phase == "retract" then
        local pullSpeed = S.grabbed and (195 / max(1.0, S.grabbed.weight)) or 265
        S.ropeLen = max(22, S.ropeLen - pullSpeed * step)
        if S.ropeLen <= 22 then
            if S.grabbed then
                S.score = S.score + S.grabbed.val
                local gKind = S.grabbed.kind
                local payCash, payTier, payName
                if gKind == "diamond" then payCash, payTier, payName = 34, "gold", "巨型青钻"
                elseif gKind == "bag" then payCash, payTier, payName = 14, "purple", "神秘宝袋"
                elseif gKind == "gold" then
                    if (S.grabbed.val or 0) >= 300 then payCash, payTier, payName = 16, "purple", "特大金块"
                    else payCash, payTier, payName = 9, "blue", "足金矿块" end
                else
                    payCash, payTier, payName = 1, "gray", "碎石矿渣"
                end
                local shownAmt = payCash
                if S.onSettle then
                    local _, drop = S.onSettle({
                        chargeEn = 0,
                        directCash = payCash,
                        tier = payTier,
                        fxLabel = payName,
                        fxX = PIVOT_X / AW,
                        fxY = (PIVOT_Y + 8) / AH,
                    })
                    if drop then
                        S.lastPayout = drop
                        shownAmt = floor((drop.amount or 0) + 0.5)
                    end
                end
                if S.floatPool then
                    S.floatPool:Spawn(S.grabbed.val >= 300 and "crit" or "heal", shownAmt, PIVOT_X + 26, PIVOT_Y + 6, {
                        prefix = "",
                        sign = true,
                        suffix = "",
                        height = S.grabbed.val >= 300 and 24 or 20,
                    })
                end
                S.vfxList[#S.vfxList + 1] = {
                    kind = "burst", x = PIVOT_X, y = PIVOT_Y + 8, t = 0, dur = 0.36, sz = 46,
                }
                Audio.Play(S.grabbed.val >= 300 and "wb_bigdrop" or "wb_cash")
            end
            S.grabbed = nil
            S.phase = "swing"
            notifyRefresh()
        end
    end
end

function ArcadeMiner.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    local scX, scY = w / AW, h / AH
    local function sx(ax) return x + ax * scX end
    local function sy(ay) return y + ay * scY end

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    UITheme.DrawImageFit(nvg, BG_TEX, x, y, w, h, 1.0, "cover")

    -- 1. 统一木矿梁顶栏与黄铜绞盘轴座（匹配 scene_miner.png 暖金木矿画风）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 8, y + 7, w - 16, 22, 10)
    nvgFillColor(nvg, nvgRGBA(44, 28, 14, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(228, 178, 86, 210))
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 11)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(255, 232, 158, 255))
    nvgText(nvg, x + w * 0.5, y + 18,
        string.format("第%d/2层 · 进度 $%d / $%d · 余 %d 秒",
            S.wave, floor(S.score + 0.5), S.quota, max(0, floor(S.timeLeft + 0.5))), nil)

    -- 矿井绞盘木框与黄铜转轮
    local px, py = sx(PIVOT_X), sy(PIVOT_Y)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, px - 22, py - 12, 44, 14, 4)
    nvgFillColor(nvg, nvgRGBA(88, 52, 24, 240))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(218, 168, 72, 230))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, px, py - 2, 7.5)
    nvgFillColor(nvg, nvgRGBA(214, 166, 68, 250))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.5)
    nvgStrokeColor(nvg, nvgRGBA(72, 42, 18, 250))
    nvgStroke(nvg)

    -- 2. 地下宝矿
    for _, it in ipairs(S.items) do
        local isz = it.sz * scX
        SpriteSheet.DrawGridIcon(nvg, SPR_TEX, it.spr, 3, 2, sx(it.x) - isz * 0.5, sy(it.y) - isz * 0.5, isz, isz)
    end

    -- 3. 钢绳 + 摇摆铁爪 + 抓回物体
    local tipAx = PIVOT_X + sin(rad(S.angle)) * S.ropeLen
    local tipAy = PIVOT_Y + cos(rad(S.angle)) * S.ropeLen
    local tipX, tipY = sx(tipAx), sy(tipAy)

    nvgBeginPath(nvg)
    nvgMoveTo(nvg, px, py)
    nvgLineTo(nvg, tipX, tipY)
    nvgStrokeWidth(nvg, 2.3)
    nvgStrokeColor(nvg, nvgRGBA(72, 48, 26, 250))
    nvgStroke(nvg)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(232, 210, 162, 200))
    nvgStroke(nvg)

    nvgSave(nvg)
    nvgTranslate(nvg, tipX, tipY)
    nvgRotate(nvg, -rad(S.angle))
    local cs = 22 * scX
    SpriteSheet.DrawGridIcon(nvg, SPR_TEX, 1, 3, 2, -cs * 0.5, -cs * 0.2, cs, cs)
    nvgRestore(nvg)

    if S.grabbed then
        local gsz = S.grabbed.sz * scX
        SpriteSheet.DrawGridIcon(nvg, SPR_TEX, S.grabbed.spr, 3, 2, tipX - gsz * 0.5, tipY - gsz * 0.15, gsz, gsz)
    end

    for _, vf in ipairs(S.vfxList) do
        local fi = max(0, min(15, floor((vf.t / vf.dur) * 15)))
        SpriteSheet.DrawAdditiveFrame(nvg, vf.kind == "fire" and VFX_FIRE or VFX_BURST, fi, 4, 4,
            sx(vf.x) - vf.sz * 0.5 * scX, sy(vf.y) - vf.sz * 0.5 * scY, vf.sz * scX, vf.sz * scY)
    end
    if S.floatPool then
        nvgSave(nvg)
        nvgTranslate(nvg, x, y)
        nvgScale(nvg, scX, scY)
        S.floatPool:Render(nvg)
        nvgRestore(nvg)
    end

    if S.bannerT > 0 and S.bannerText ~= "" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + w * 0.14, y + 34, w * 0.72, 20, 10)
        nvgFillColor(nvg, nvgRGBA(44, 26, 12, 224))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(244, 198, 96, 230))
        nvgStroke(nvg)
        nvgFontSize(nvg, 10.5)
        nvgFillColor(nvg, nvgRGBA(255, 236, 145, 255))
        nvgText(nvg, x + w * 0.5, y + 44, S.bannerText, nil)
    end

    nvgRestore(nvg)
end

function ArcadeMiner.OnExit()
    if S.floatPool then S.floatPool:Clear() end
end

return ArcadeMiner
