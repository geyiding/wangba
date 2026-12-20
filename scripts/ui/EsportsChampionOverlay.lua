-- ============================================================================
-- EsportsChampionOverlay: 职业联赛夺冠 3 幕高仪式感金色雨捧杯庆典
--   * Act 1 (act1_goldrain): 9:16 决赛场馆金色雨 CG + 慢推镜 + 银龙杯/召唤师杯大标题 + 1.0s 防误触
--   * Act 2 (act2_roster): 背景柔暗 + 彩带爆发 + 冠军五人同框 + FMVP 高光卡 + 网吧永久光环 + 头版预告
--   * Act 3 (fade_out): 幕布淡出载誉归返极速网吧
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local EsportsChampionOverlay = {}

local CG_PATH = "image/esports_champion_arena_cg.png"
local T_ACT1_LOCK = 1.00
local T_ACT2_LOCK = 0.45
local T_FADE_OUT = 0.48
local MAX_RAIN = 56
local MAX_BURST = 44

local overlay_ = nil
local act1Top_ = nil
local act1Bot_ = nil
local act2Wrap_ = nil

local isOpen_ = false
local stage_ = "idle" -- "idle" | "act1_goldrain" | "act2_roster" | "fade_out"
local totalT_ = 0
local stageT_ = 0
local dimAlpha_ = 0
local curtainAlpha_ = 0
local payload_ = nil
local onFinish_ = nil

local rain_ = {}
local burst_ = {}

local refs = {
    badgeLbl = nil,
    titleLbl = nil,
    subLbl = nil,
    act1Hint = nil,
    act1Btn = nil,
    act2Title = nil,
    act2Sub = nil,
    playerIcons = {},
    playerNames = {},
    mvpIcon = nil,
    mvpTitle = nil,
    mvpStat = nil,
    haloVals = {},
    act2Btn = nil,
}

local function clamp01(v)
    if v < 0 then return 0 elseif v > 1 then return 1 end
    return v
end

local function setVis(w, v)
    if not w then return end
    local show = not not v
    if w.SetVisible then w:SetVisible(show) end
    if w.SetStyle then w:SetStyle({ display = show and "flex" or "none" }) end
end

local function initRain()
    rain_ = {}
    local colors = {
        { 255, 214, 107 }, -- 金
        { 255, 238, 178 }, -- 亮金
        { 92,  242, 255 }, -- 霓虹青
    }
    for i = 1, MAX_RAIN do
        local c = colors[(i % #colors == 0) and 3 or ((i % 2) + 1)]
        rain_[i] = {
            nx = ((i * 67) % 100) / 100,
            ny = ((i * 37) % 100) / 100,
            spd = 0.08 + ((i * 19) % 12) * 0.012,
            sway = 0.012 + (i % 5) * 0.004,
            phase = i * 0.63,
            len = 5 + (i % 4) * 2.5,
            wid = 2.0 + (i % 3) * 0.8,
            col = c,
        }
    end
end

local function spawnBurst()
    burst_ = {}
    local pal = {
        { 255, 214, 107 },
        { 92,  242, 255 },
        { 255, 248, 224 },
        { 255, 138, 176 },
        { 120, 245, 180 },
    }
    for i = 1, MAX_BURST do
        local ang = -math.pi * (0.1 + ((i - 1) / MAX_BURST) * 0.8) + (((i * 23) % 9) - 4) * 0.03
        local spd = 120 + ((i * 47) % 190)
        burst_[i] = {
            x = 0.5 + (((i * 17) % 19) - 9) * 0.015,
            y = 0.44,
            vx = math.cos(ang) * spd,
            vy = math.sin(ang) * spd - 30,
            sz = 2.6 + (i % 3) * 1.1,
            t = 0,
            life = 1.1 + (i % 5) * 0.16,
            col = pal[(i % #pal) + 1],
        }
    end
end

local function enterAct2()
    if stage_ ~= "act1_goldrain" then return end
    stage_ = "act2_roster"
    stageT_ = 0
    spawnBurst()
    Audio.Play("sfx_party_pop")
    Audio.Play("wb_bigdrop")
    setVis(act1Top_, false)
    setVis(act1Bot_, false)
    setVis(act2Wrap_, true)
    if act2Wrap_ then act2Wrap_:SetStyle({ opacity = 0.0 }) end
    if refs.act2Btn then
        refs.act2Btn:SetBtnDisabled(true)
        refs.act2Btn:SetStyle({ opacity = 0.65 })
    end
end

local function beginFadeOut()
    if stage_ ~= "act2_roster" then return end
    stage_ = "fade_out"
    stageT_ = 0
    Audio.Play("sfx_cheer")
end

-- 全屏 NanoVG 画布：9:16 冠军场馆 CG + 体积光呼吸 + 金色雨粒子（不含手绘圆角边框）
local ArenaCanvas = UI.Widget:Extend("EsportsArenaCanvasV1")

function ArenaCanvas:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function ArenaCanvas:Render(nvg)
    if not isOpen_ then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(8, 12, 26, 255))
    nvgFill(nvg)

    local img = UITheme.LoadHDImage(nvg, CG_PATH)
    if img and img.w > 0 and img.h > 0 then
        local kb = clamp01(totalT_ / 9.0)
        local zoom = 1.0 + 0.065 * kb
        local scale = math.max(w / img.w, h / img.h) * zoom
        local dw, dh = img.w * scale, img.h * scale
        local dx = x + (w - dw) * 0.5
        local dy = y + (h - dh) * 0.5 - 4.0 + 10.0 * kb
        local pat = nvgImagePattern(nvg, dx, dy, dw, dh, 0, img.handle, 1.0)
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillPaint(nvg, pat)
        nvgFill(nvg)
    end

    -- 顶部 / 底部柔暗托底（突出标题与操作按钮，不遮奖杯）
    local topH = h * 0.30
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, topH)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + topH, nvgRGBA(6, 10, 22, 210), nvgRGBA(6, 10, 22, 0)))
    nvgFill(nvg)

    local botH = h * 0.25
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - botH, w, botH)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h - botH, x, y + h, nvgRGBA(6, 10, 22, 0), nvgRGBA(6, 10, 22, 220)))
    nvgFill(nvg)

    -- 中心奖杯金色呼吸辉光
    local pulse = 0.72 + 0.28 * math.sin(totalT_ * 2.5)
    local gx, gy = x + w * 0.5, y + h * 0.48
    local gr = math.max(w, h) * 0.42
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, gx, gy, 10, gr,
        nvgRGBA(255, 214, 107, math.floor(46 * pulse)),
        nvgRGBA(255, 196, 70, 0)))
    nvgFill(nvg)

    -- Act 2 柔暗层
    if dimAlpha_ > 0.01 then
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillColor(nvg, nvgRGBA(6, 10, 24, math.floor(dimAlpha_ * 205)))
        nvgFill(nvg)
    end

    -- 持续飘落金色雨彩带
    for i = 1, #rain_ do
        local p = rain_[i]
        local px = x + ((p.nx + math.sin(totalT_ * 1.4 + p.phase) * p.sway) % 1.0) * w
        local py = y + ((p.ny + totalT_ * p.spd) % 1.08 - 0.04) * h
        local tw = 0.5 + 0.5 * math.sin(totalT_ * 4.2 + p.phase)
        nvgBeginPath(nvg)
        nvgRect(nvg, px, py, p.wid, p.len)
        nvgFillColor(nvg, nvgRGBA(p.col[1], p.col[2], p.col[3], math.floor((145 + 100 * tw) * (1 - dimAlpha_ * 0.45))))
        nvgFill(nvg)
    end

    -- Act 2 爆发彩纸
    for i = 1, #burst_ do
        local b = burst_[i]
        local ratio = clamp01(b.t / b.life)
        if ratio < 1.0 then
            local bx = x + b.x * w + b.vx * b.t * 0.65
            local by = y + b.y * h + b.vy * b.t * 0.65 + 140 * b.t * b.t
            local alpha = math.floor(245 * (1.0 - ratio))
            nvgBeginPath(nvg)
            nvgCircle(nvg, bx, by, b.sz)
            nvgFillColor(nvg, nvgRGBA(b.col[1], b.col[2], b.col[3], alpha))
            nvgFill(nvg)
        end
    end

    -- Act 3 退场幕布
    if curtainAlpha_ > 0.01 then
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillColor(nvg, nvgRGBA(6, 10, 24, math.floor(curtainAlpha_ * 255)))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

function EsportsChampionOverlay.Build()
    initRain()

    refs.badgeLbl = UI.Label { text = "★ 称霸全国 · 银龙杯 ★", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.titleLbl = UI.Label { text = "我们是全国总冠军！", fontSize = 22, fontWeight = "bold", color = UITheme.C.white, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.subLbl   = UI.Label { text = "3 : 2 力克强敌 · 金色雨落下！", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", textAlign = "center", whiteSpace = "nowrap" }

    act1Top_ = UI.Column {
        position = "absolute", top = 46, left = 12, right = 12, zIndex = 2,
        alignItems = "center", gap = 8, pointerEvents = "none",
        children = {
            UI.Panel {
                height = 24, paddingHorizontal = 12, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, refs.badgeLbl },
            },
            refs.titleLbl,
            refs.subLbl,
        },
    }

    refs.act1Hint = UI.Label { text = "金色雨洒下中...", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.act1Btn = UITheme.Button {
        text = "高举冠军奖杯 ›", variant = "gold", width = 220, height = 40, fontSize = 14,
        onClick = function()
            if stage_ == "act1_goldrain" and stageT_ >= T_ACT1_LOCK then
                Audio.Play("wb_click")
                enterAct2()
            end
        end,
    }
    act1Bot_ = UI.Column {
        position = "absolute", bottom = 36, left = 16, right = 16, zIndex = 3,
        alignItems = "center", gap = 6,
        children = { refs.act1Btn, refs.act1Hint },
    }

    -- Act 2：五人冠军阵容 + FMVP 高光 + 网吧光环反哺
    refs.act2Title = UI.Label { text = "极速冠军五人组", fontSize = 16, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.act2Sub   = UI.Label { text = "已荣登明日《极速早报》头版头条！", fontSize = 10, color = UITheme.C.cyan, width = "100%", textAlign = "center", whiteSpace = "nowrap" }

    local rosterKids = {}
    for i = 1, 5 do
        local ic = UITheme.HeroBanner { src = "portraits/buddy_ajie.png", width = 44, height = 44, radius = 8, scrim = false, fit = "contain", flexShrink = 0 }
        local nm = UI.Label { text = "选手", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.white, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
        refs.playerIcons[i] = ic
        refs.playerNames[i] = nm
        rosterKids[i] = UI.Column {
            flexGrow = 1, flexBasis = 0, minWidth = 0, alignItems = "center", gap = 3,
            children = { ic, nm },
        }
    end

    refs.mvpIcon  = UITheme.HeroBanner { src = "portraits/npc_kshen.png", width = 48, height = 48, radius = 9, scrim = false, fit = "contain", flexShrink = 0 }
    refs.mvpTitle = UI.Label { text = "总决赛 FMVP · K神", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.mvpStat  = UI.Label { text = "KDA 11/1/9 · 参团率 82%", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    local mvpCard = UI.Panel {
        width = "100%", padding = 8, gap = 8, flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            refs.mvpIcon,
            UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { refs.mvpTitle, refs.mvpStat } },
        },
    }

    local haloLabels = { "网吧客流", "包厢定价", "每日赞助" }
    local haloKids = {}
    for i = 1, 3 do
        local vLbl = UI.Label { text = "+0%", fontSize = 12, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
        refs.haloVals[i] = vLbl
        haloKids[i] = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 42, paddingHorizontal = 4, paddingVertical = 4, gap = 2,
            flexDirection = "column", justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "pill" },
                UI.Label { text = haloLabels[i], fontSize = 9, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                vLbl,
            },
        }
    end

    refs.act2Btn = UITheme.Button {
        text = "载誉归返极速网吧", variant = "gold", width = "100%", height = 40, fontSize = 14,
        onClick = function()
            if stage_ == "act2_roster" and stageT_ >= T_ACT2_LOCK then
                Audio.Play("wb_click")
                beginFadeOut()
            end
        end,
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 368, padding = 12, gap = 9, flexDirection = "column", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            refs.act2Title,
            refs.act2Sub,
            UI.Row { width = "100%", gap = 4, children = rosterKids },
            mvpCard,
            UI.Row { width = "100%", gap = 5, children = haloKids },
            refs.act2Btn,
        },
    }

    act2Wrap_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0, zIndex = 4,
        justifyContent = "center", alignItems = "center", paddingHorizontal = 6,
        children = { card },
    }
    setVis(act2Wrap_, false)

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0, zIndex = 86,
        backgroundColor = UITheme.C.transparent,
        onClick = function()
            if stage_ == "act1_goldrain" and stageT_ >= T_ACT1_LOCK then
                Audio.Play("wb_click")
                enterAct2()
            end
        end,
        children = { ArenaCanvas {}, act1Top_, act1Bot_, act2Wrap_ },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function EsportsChampionOverlay.Play(payload, onFinish)
    if not overlay_ or not payload then return false end
    payload_ = payload
    onFinish_ = onFinish
    isOpen_ = true
    stage_ = "act1_goldrain"
    totalT_ = 0
    stageT_ = 0
    dimAlpha_ = 0
    curtainAlpha_ = 0
    burst_ = {}

    if payload.isWorlds then
        refs.badgeLbl:SetText("★ 世界之巅 · 召唤师杯 ★")
        refs.titleLbl:SetText("我们是世界总冠军！")
    elseif payload.isNational then
        refs.badgeLbl:SetText("★ 称霸全国 · 银龙杯 ★")
        refs.titleLbl:SetText("我们是全国总冠军！")
    else
        refs.badgeLbl:SetText("★ 荣誉捧杯时刻 ★")
        refs.titleLbl:SetText(payload.trophyTitle or "勇夺总冠军！")
    end
    refs.subLbl:SetText(string.format("%s 力克 %s · 金色雨落下！", payload.finalScore or "3 : 0", payload.rivalName or "强敌"))
    refs.act1Btn:SetBtnDisabled(true)
    refs.act1Btn:SetStyle({ opacity = 0.55 })
    refs.act1Hint:SetText("金色雨洒下中...")

    refs.act2Title:SetText((payload.trophyTitle or "冠军") .. " · 五人同框")
    local roster = payload.roster or {}
    for i = 1, 5 do
        local info = roster[i]
        if info then
            refs.playerIcons[i]:SetSource(info.icon)
            refs.playerNames[i]:SetText(info.displayName)
        end
    end
    local mvp = payload.mvp
    if mvp then
        refs.mvpIcon:SetSource(mvp.icon)
        refs.mvpTitle:SetText(string.format("%s · %s(%s)", mvp.label or "FMVP", mvp.name or "选手", mvp.roleName or ""))
        refs.mvpStat:SetText(string.format("KDA %s · 参团率 %d%% · 奖金+%s", mvp.kda or "9/1/8", mvp.kp or 76, UITheme.FormatCash(payload.prize or 0)))
    end
    local halo = payload.halo or {}
    refs.haloVals[1]:SetText(string.format("+%d%%", math.floor(((halo.trafficMul or 1) - 1) * 100 + 0.5)))
    refs.haloVals[2]:SetText(string.format("+%d%%", math.floor(((halo.priceMul or 1) - 1) * 100 + 0.5)))
    refs.haloVals[3]:SetText(UITheme.FormatCash(halo.sponsorDaily or 0))

    setVis(act1Top_, true)
    setVis(act1Bot_, true)
    setVis(act2Wrap_, false)
    overlay_:SetVisible(true)
    Audio.Play("wb_mythic")
    Audio.Play("sfx_cheer")
    return true
end

function EsportsChampionOverlay.JumpToAct2ForPreview()
    if not isOpen_ then return end
    stage_ = "act1_goldrain"
    stageT_ = T_ACT1_LOCK + 0.1
    enterAct2()
    stageT_ = T_ACT2_LOCK + 0.1
    dimAlpha_ = 1.0
    if act2Wrap_ then act2Wrap_:SetStyle({ opacity = 1.0 }) end
    if refs.act2Btn then
        refs.act2Btn:SetBtnDisabled(false)
        refs.act2Btn:SetStyle({ opacity = 1.0 })
    end
end

function EsportsChampionOverlay.Update(dt)
    if not isOpen_ then return end
    local step = math.min(0.05, math.max(0, dt or 0))
    totalT_ = totalT_ + step
    stageT_ = stageT_ + step

    if stage_ == "act1_goldrain" then
        local unlocked = (stageT_ >= T_ACT1_LOCK)
        if refs.act1Btn then
            refs.act1Btn:SetBtnDisabled(not unlocked)
            refs.act1Btn:SetStyle({ opacity = unlocked and 1.0 or 0.55 })
        end
        if refs.act1Hint then
            refs.act1Hint:SetText(unlocked and "点击按钮或画面高举奖杯" or "金色雨洒下中...")
        end
    elseif stage_ == "act2_roster" then
        dimAlpha_ = clamp01(stageT_ / 0.35)
        if act2Wrap_ then act2Wrap_:SetStyle({ opacity = clamp01(stageT_ / 0.32) }) end
        local unlocked = (stageT_ >= T_ACT2_LOCK)
        if refs.act2Btn then
            refs.act2Btn:SetBtnDisabled(not unlocked)
            refs.act2Btn:SetStyle({ opacity = unlocked and 1.0 or 0.65 })
        end
        for i = 1, #burst_ do
            burst_[i].t = burst_[i].t + step
        end
    elseif stage_ == "fade_out" then
        curtainAlpha_ = clamp01(stageT_ / T_FADE_OUT)
        if stageT_ >= T_FADE_OUT then
            local cb = onFinish_
            EsportsChampionOverlay.Close()
            if cb then cb() end
        end
    end
end

function EsportsChampionOverlay.IsOpen()
    return isOpen_
end

function EsportsChampionOverlay.Close()
    isOpen_ = false
    stage_ = "idle"
    payload_ = nil
    onFinish_ = nil
    if overlay_ then overlay_:SetVisible(false) end
end

return EsportsChampionOverlay
