-- ============================================================================
-- SleepCutsceneOverlay: 每日休息全屏渐变过场动画（入睡 -> 1.0秒平滑淡入淡出转场 -> 晨起回网吧）
--   * 覆盖全部休息点：网吧趴着休息 / 青旅床位 / 快捷酒店 / 城中村单间 / 莉莉那
--   * zIndex = 96，完全遮盖底屏并暂停世界演进，过场结束后淡出切回网吧
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")
local SleepCfg = require("config/Sleep")
local ModalNav = require("ui/ModalNav")

local SleepCutsceneOverlay = {}

local overlay_ = nil
local canvas_ = nil
local isOpen_ = false
local optId_ = "seat"
local stage_ = "idle" -- "idle" | "fade_in" | "night" | "crossfade" | "morning" | "fade_out"
local elapsed_ = 0
local totalT_ = 0
local recoveryTxt_ = "精力已回满 · 新的一天开工"
local onFinishCb_ = nil

-- 阶段时长设计（总计 5.40s）
local T_FADE_IN   = 0.45
local T_NIGHT     = 1.80 -- 0.45 -> 2.25
local T_CROSSFADE = 1.00 -- 2.25 -> 3.25（平滑交叉渐变）
local T_MORNING   = 1.70 -- 3.25 -> 4.95
local T_FADE_OUT  = 0.45 -- 4.95 -> 5.40
local T_TOTAL     = T_FADE_IN + T_NIGHT + T_CROSSFADE + T_MORNING + T_FADE_OUT

local SCENES = {
    phase2 = {
        place = "极速网吧 · 接班时刻",
        nightImg = "Textures/ui_hd/wallpapers/wp_21.jpg",
        morningImg = "Textures/ui_hd/wallpapers/wp_21.jpg",
        nightText = "钥匙落在掌心，旧日的打工时光在身后合上了门",
        morningText = "从今天起，这家网吧的灯火由你亲手点亮",
        defaultRec = "管理员权限已开启 · 经营、升级、员工与奇案全部解锁",
    },
    seat = {
        place = "网吧大厅 · 38号座",
        nightImg = "Textures/ui_hd/sleep/sleep_seat_night.jpg",
        morningImg = "Textures/ui_hd/sleep/sleep_seat_morning.jpg",
        nightText = "机房渐渐安静下来，趴在桌前闭眼小憩",
        morningText = "清晨阳光透过百叶窗，揉揉眼继续搬砖",
        defaultRec = "精力回满 100 · 回到网吧机位",
    },
    hostel = {
        place = "街角青年旅社",
        nightImg = "Textures/ui_hd/sleep/sleep_hostel_night.jpg",
        morningImg = "Textures/ui_hd/sleep/sleep_hostel_morning.jpg",
        nightText = "拉上暖黄床帘，在干净床铺里踏实休息",
        morningText = "晨光洒进宿舍冲了热水澡，精神抖擞",
        defaultRec = "精力回满 100 · 5h休息 · 卫生 +40",
    },
    hotel = {
        place = "安心快捷酒店",
        nightImg = "Textures/ui_hd/sleep/sleep_hotel_night.jpg",
        morningImg = "Textures/ui_hd/sleep/sleep_hotel_morning.jpg",
        nightText = "洗完热水澡洗个热水澡，好好休息恢复状态",
        morningText = "享用完热乎酒店早餐，精神百倍出门",
        defaultRec = "精力回满 100 · 5h休息 · 早餐吃饱卫生满",
    },
    home = {
        place = "城中村温暖单间",
        nightImg = "Textures/ui_hd/sleep/sleep_home_night.jpg",
        morningImg = "Textures/ui_hd/sleep/sleep_home_morning.jpg",
        nightText = "关上出租屋台灯，终于有了安稳落脚地",
        morningText = "阳光照进自家阳台，斗志满满出门冲刺",
        defaultRec = "精力回满 100 · 卫生满格心情大涨",
    },
    lily = {
        place = "莉莉的温馨小屋",
        nightImg = "Textures/ui_hd/lily/cg_sleep.jpg",
        morningImg = "Textures/ui_hd/lily/cg_sleep_morning.jpg",
        nightText = "窝在一起聊完天，安稳休息到天亮",
        morningText = "清晨暖阳洒进房间，她笑着道声早安",
        defaultRec = "精力回满 100 · 10h陪伴 · 卫生+60 心情+16 好感+3",
    },
    home_lily = {
        place = "城中村二人小窝",
        nightImg = "Textures/ui_hd/lily/cg_sleep.jpg",
        morningImg = "Textures/ui_hd/lily/cg_sleep_morning.jpg",
        nightText = "关掉小窝台灯，有她在身边格外踏实",
        morningText = "一起在晨光里醒来，新一天满血出发",
        defaultRec = "精力回满 100 · 卫生满 心情+18 好感+2",
    },
}

local refs = {
    placeLbl = nil,
    timeLbl = nil,
    captionLbl = nil,
    recPill = nil,
    recLbl = nil,
    skipBtn = nil,
    bottomPanel = nil,
}

local function clamp01(v)
    if v < 0 then return 0 elseif v > 1 then return 1 end
    return v
end

local function smoothstep(v)
    local t = clamp01(v)
    return t * t * (3 - 2 * t)
end

local function setVis(w, vis)
    if not w then return end
    local show = not not vis
    if w.SetVisible then w:SetVisible(show) end
    if w.SetStyle then w:SetStyle({ display = show and "flex" or "none" }) end
end

local function prewarmImages()
    if not cache then return end
    for _, sc in pairs(SCENES) do
        pcall(function() cache:GetResource("Texture2D", sc.nightImg) end)
        pcall(function() cache:GetResource("Texture2D", sc.morningImg) end)
    end
end

local function computeStageAndWeights(t)
    local sc = SCENES[optId_] or SCENES.seat
    if t < T_FADE_IN then
        local p = smoothstep(t / T_FADE_IN)
        return "fade_in", p, 0, p, sc
    elseif t < T_FADE_IN + T_NIGHT then
        return "night", 1.0, 0, 1.0, sc
    elseif t < T_FADE_IN + T_NIGHT + T_CROSSFADE then
        local u = (t - T_FADE_IN - T_NIGHT) / T_CROSSFADE
        local e = smoothstep(u)
        return "crossfade", 1.0 - e, e, 1.0, sc
    elseif t < T_TOTAL - T_FADE_OUT then
        return "morning", 0, 1.0, 1.0, sc
    else
        local u = (t - (T_TOTAL - T_FADE_OUT)) / T_FADE_OUT
        local outA = 1.0 - smoothstep(u)
        return "fade_out", 0, outA, outA, sc
    end
end

local function syncCaptions()
    local st, _, _, _, sc = computeStageAndWeights(elapsed_)
    stage_ = st
    if refs.placeLbl then refs.placeLbl:SetText(sc.place) end
    if st == "fade_in" or st == "night" then
        if refs.timeLbl then
            refs.timeLbl:SetText("深夜入眠")
            refs.timeLbl:SetFontColor(UITheme.C.cyan)
        end
        if refs.captionLbl then refs.captionLbl:SetText(sc.nightText) end
        setVis(refs.recPill, false)
    elseif st == "crossfade" then
        if refs.timeLbl then
            refs.timeLbl:SetText("夜去晨来")
            refs.timeLbl:SetFontColor(UITheme.C.amber)
        end
        if refs.captionLbl then refs.captionLbl:SetText("长夜渐渐褪去，第一缕晨光洒落窗前") end
        setVis(refs.recPill, false)
    else
        if refs.timeLbl then
            refs.timeLbl:SetText("清晨醒来")
            refs.timeLbl:SetFontColor(UITheme.C.gold)
        end
        if refs.captionLbl then refs.captionLbl:SetText(sc.morningText) end
        if refs.recLbl then refs.recLbl:SetText(recoveryTxt_ or sc.defaultRec) end
        setVis(refs.recPill, true)
    end
end

-- ---------------------------------------------------------------------------
-- NanoVG 全屏渐变绘本画布
-- ---------------------------------------------------------------------------
local SleepCutsceneCanvas = UI.Widget:Extend("SleepCutsceneCanvas")

function SleepCutsceneCanvas:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

local function drawScaledCover(nvg, path, x, y, w, h, alpha, zoom)
    if alpha <= 0.01 or not path or path == "" then return end
    local img = UITheme.LoadHDImage(nvg, path)
    if not img then return end
    local scale = math.max(w / img.w, h / img.h) * (zoom or 1.0)
    local dw, dh = img.w * scale, img.h * scale
    local dx, dy = x + (w - dw) * 0.5, y + (h - dh) * 0.5
    local pat = nvgImagePattern(nvg, dx, dy, dw, dh, 0, img.handle, alpha)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, pat)
    nvgFill(nvg)
end

function SleepCutsceneCanvas:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local st, nAlpha, mAlpha, masterAlpha, sc = computeStageAndWeights(elapsed_)

    nvgSave(nvg)
    -- 1. 电影黑底渐变遮罩（淡入淡出时自然压黑）
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(4, 6, 12, math.floor(245 * clamp01(masterAlpha * 1.15))))
    nvgFill(nvg)

    -- 2. 入睡图（轻微缓进推镜）
    local nZoom = 1.0 + 0.05 * clamp01(elapsed_ / (T_FADE_IN + T_NIGHT + T_CROSSFADE))
    if nAlpha > 0.01 then
        drawScaledCover(nvg, sc.nightImg, x, y, w, h, nAlpha, nZoom)
    end

    -- 3. 晨起图（交叉渐变叠加 + 缓慢推镜）
    local mStart = T_FADE_IN + T_NIGHT
    local mZoom = 1.0 + 0.05 * clamp01((elapsed_ - mStart) / (T_CROSSFADE + T_MORNING))
    if mAlpha > 0.01 then
        drawScaledCover(nvg, sc.morningImg, x, y, w, h, mAlpha, mZoom)
    end

    -- 4. 交叉渐变瞬间叠加温暖晨曦光晕，过渡丝滑无断层
    if st == "crossfade" then
        local u = (elapsed_ - T_FADE_IN - T_NIGHT) / T_CROSSFADE
        local bell = math.sin(clamp01(u) * math.pi)
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, x + w * 0.5, y + h * 0.35, 10, math.max(w, h) * 0.8,
            nvgRGBA(255, 224, 146, math.floor(88 * bell)),
            nvgRGBA(255, 196, 112, 0)))
        nvgFill(nvg)
    end

    -- 5. 底部暗色字幕渐隐带（保证文字清晰可读，无硬框）
    local gradH = h * 0.40
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - gradH, w, gradH)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h - gradH, x, y + h,
        nvgRGBA(6, 8, 16, 0), nvgRGBA(6, 8, 16, math.floor(236 * masterAlpha))))
    nvgFill(nvg)
    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- Build & Public API
-- ---------------------------------------------------------------------------
function SleepCutsceneOverlay.Build()
    prewarmImages()

    canvas_ = SleepCutsceneCanvas {}

    refs.placeLbl = UI.Label {
        text = "网吧大厅 · 38号座", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
    }
    refs.timeLbl = UI.Label {
        text = "深夜入眠", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap",
    }
    local topTagRow = UI.Row {
        width = "100%", justifyContent = "space-between", alignItems = "center",
        children = {
            UI.Panel {
                height = 24, paddingHorizontal = 10, borderRadius = 12,
                backgroundColor = { 12, 18, 32, 200 },
                justifyContent = "center", alignItems = "center",
                children = { refs.placeLbl },
            },
            UI.Panel {
                height = 24, paddingHorizontal = 10, borderRadius = 12,
                backgroundColor = { 12, 18, 32, 200 },
                justifyContent = "center", alignItems = "center",
                children = { refs.timeLbl },
            },
        },
    }

    refs.captionLbl = UI.Label {
        text = "机房渐渐安静下来，趴在桌前闭眼小憩",
        fontSize = 15, fontWeight = "bold", color = UITheme.C.white,
        width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    refs.recLbl = UI.Label {
        text = "精力回满 100 · 新的一天",
        fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap",
    }
    refs.recPill = UI.Panel {
        height = 26, paddingHorizontal = 12, borderRadius = 13,
        backgroundColor = { 46, 36, 12, 220 },
        justifyContent = "center", alignItems = "center",
        children = { refs.recLbl },
    }
    refs.recPill:SetVisible(false)

    refs.skipBtn = UITheme.Button {
        text = "跳过过场", variant = "slate", width = 102, height = 30, fontSize = 11.5,
        onClick = function()
            Audio.Play("wb_click")
            SleepCutsceneOverlay.Skip()
        end,
    }

    refs.bottomPanel = UI.Column {
        position = "absolute", left = 0, bottom = 0, width = "100%",
        paddingHorizontal = 18, paddingBottom = 26, paddingTop = 14,
        gap = 10, alignItems = "center", pointerEvents = "box-none",
        children = {
            topTagRow,
            refs.captionLbl,
            refs.recPill,
            refs.skipBtn,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 96, pointerEvents = "auto",
        backgroundColor = UITheme.C.transparent,
        children = { canvas_, refs.bottomPanel },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function SleepCutsceneOverlay.Play(optId, extraInfo, onFinish)
    if optId == "bath" then optId = "hotel" end
    optId_ = SCENES[optId] and optId or "seat"
    local sc = SCENES[optId_]
    local opt = SleepCfg.Get(optId_)
    if type(extraInfo) == "string" and extraInfo ~= "" then
        recoveryTxt_ = extraInfo
    elseif opt then
        if optId_ == "lily" or optId_ == "home_lily" then
            recoveryTxt_ = sc.defaultRec
        elseif optId_ == "hotel" then
            recoveryTxt_ = "精力回满100 · 5h休息 · 吃饱+卫生满"
        elseif optId_ == "hostel" then
            recoveryTxt_ = "精力回满100 · 5h休息 · 卫生+40 心情+4"
        elseif optId_ == "home" then
            recoveryTxt_ = "精力回满100 · 卫生满 心情+12"
        else
            recoveryTxt_ = "精力回满100 · 清晨回网吧开工"
        end
    else
        recoveryTxt_ = sc.defaultRec
    end
    onFinishCb_ = onFinish
    elapsed_ = 0
    totalT_ = T_TOTAL
    isOpen_ = true
    stage_ = "fade_in"
    ModalNav.Reset() -- 跨天过场后所有弹窗返回栈失效，直接清空
    syncCaptions()
    if overlay_ then overlay_:SetVisible(true) end
    Audio.Play("wb_click")
    return true
end

function SleepCutsceneOverlay.Update(dt)
    if not isOpen_ then return end
    local step = math.min(math.max(dt or 0, 0), 0.1)
    elapsed_ = elapsed_ + step
    if elapsed_ >= totalT_ then
        SleepCutsceneOverlay.Skip()
        return
    end
    syncCaptions()
end

function SleepCutsceneOverlay.Skip()
    if not isOpen_ then return end
    isOpen_ = false
    stage_ = "idle"
    elapsed_ = 0
    if overlay_ then overlay_:SetVisible(false) end
    local cb = onFinishCb_
    onFinishCb_ = nil
    if cb then cb() end
end

function SleepCutsceneOverlay.Close()
    isOpen_ = false
    stage_ = "idle"
    elapsed_ = 0
    onFinishCb_ = nil
    if overlay_ then overlay_:SetVisible(false) end
end

function SleepCutsceneOverlay.IsOpen()
    return isOpen_
end

function SleepCutsceneOverlay.GetStage()
    return stage_
end

function SleepCutsceneOverlay.GetSceneMeta(optId)
    return SCENES[optId] or SCENES.seat
end

return SleepCutsceneOverlay
