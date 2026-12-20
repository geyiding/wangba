-- ============================================================================
-- PcLiveEventPopup: 电脑挂机界面内嵌局内突发弹窗（强沉浸感 · 图大字少）
--   * 直接浮于 PcDesktopModal 显示器与主操作台上方，无需切出桌面
--   * 无框通透主图舞台 + 短标题 + 1句情境 + 动作按钮，决断完秒回挂机
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local LiveEvents = require("phase1/LiveEvents")
local Audio = require("core/AudioService")
local State = require("core/State")

local PcLiveEventPopup = {}

local SCENE_BY_GAME = {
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

local ICON_BY_GAME = {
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

local stateRef = nil
local onActionCb = nil
local root_ = nil
local isOpen_ = false
local currentEv_ = nil
local result_ = nil

local refs = {
    gameIcon = nil,
    gameTag = nil,
    banner = nil,
    heroArt = nil,
    titleLbl = nil,
    bodyLbl = nil,
    choiceBox = nil,
    btns = {},
    resultBox = nil,
    stamp = nil,
    outcomeLbl = nil,
    fxLbl = nil,
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

-- 主视觉背光层（柔金聚光 + 玻璃内缘，零小框）
local EventHeroGlow = UI.Widget:Extend("PcLiveEventHeroGlowV1")
function EventHeroGlow:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function EventHeroGlow:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 12 then return end
    local cx, cy = l.x + l.w * 0.5, l.y + l.h * 0.5
    local rad = math.min(l.w, l.h) * 0.52
    local paint = nvgRadialGradient(nvg, cx, cy, rad * 0.10, rad, nvgRGBA(255, 206, 86, 118), nvgRGBA(255, 180, 48, 0))
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, rad)
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
end

function PcLiveEventPopup.SelectChoice(ci)
    local s = stateRef and stateRef()
    if not s or not currentEv_ then return false end
    local res = LiveEvents.ResolveChoice(s, currentEv_, ci)
    if res then
        result_ = res
        PcLiveEventPopup.Refresh()
        if onActionCb then onActionCb() end
        return true
    end
    return false
end

function PcLiveEventPopup.Build(getStateFn, onActionFn)
    stateRef = getStateFn
    onActionCb = onActionFn

    refs.gameIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/cover_gold.png", width = 18, height = 18, flexShrink = 0 }
    refs.gameTag = UI.Label {
        text = "毒奶粉 · 局内突发", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 26, height = 24, fontSize = 13, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            PcLiveEventPopup.Close()
        end,
    }

    refs.banner = UITheme.HeroBanner {
        src = "Textures/ui_hd/pc/scene_gold.png",
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        radius = 8, scrim = true,
    }
    refs.heroArt = UITheme.HDImage {
        src = "Textures/ui_hd/pc/pc_coin_pile.png",
        width = 88, height = 88, flexShrink = 0,
    }
    local heroStage = UI.Panel {
        width = "100%", height = 104, flexShrink = 0,
        borderRadius = 8, overflow = "hidden",
        justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.banner,
            EventHeroGlow { position = "absolute", left = 0, top = 0, width = "100%", height = "100%" },
            refs.heroArt,
        },
    }

    refs.titleLbl = UI.Label {
        text = "局内突发", fontSize = 17, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.bodyLbl = UI.Label {
        text = "前方发生突发事件", fontSize = 14, fontWeight = "normal", color = UITheme.C.white,
        width = "100%", textAlign = "center", whiteSpace = "normal", lineHeight = 1.38,
    }

    local btnNodes = {}
    for ci = 1, 3 do
        local b = UITheme.Button {
            text = "选择",
            variant = (ci == 1) and "gold" or ((ci == 2) and "cyan" or "slate"),
            width = "100%", height = 38, fontSize = 13.5,
            onClick = function()
                PcLiveEventPopup.SelectChoice(ci)
            end,
        }
        refs.btns[ci] = b
        btnNodes[ci] = b
    end
    refs.choiceBox = UI.Column { width = "100%", gap = 7, children = btnNodes }

    refs.stamp = UITheme.ResultStamp { kind = "ok", width = 42, height = 42, flexShrink = 0 }
    refs.outcomeLbl = UI.Label {
        text = "处理完成", fontSize = 13.5, fontWeight = "normal", color = UITheme.C.white,
        width = "100%", whiteSpace = "normal", lineHeight = 1.35,
    }
    refs.fxLbl = UI.Label {
        text = "", fontSize = 14, fontWeight = "bold", color = UITheme.C.green,
        width = "100%", whiteSpace = "normal",
    }
    refs.resultBox = UI.Column {
        width = "100%", gap = 9,
        children = {
            UI.Row {
                width = "100%", paddingHorizontal = 4, paddingVertical = 4, gap = 10, alignItems = "center",
                children = {
                    refs.stamp,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3, children = { refs.outcomeLbl, refs.fxLbl } },
                },
            },
            UITheme.Button {
                text = "继续挂机", variant = "gold", width = "100%", height = 38, fontSize = 14,
                onClick = function()
                    Audio.Play("wb_click")
                    PcLiveEventPopup.Close()
                end,
            },
        },
    }

    local card = UI.Panel {
        width = "88%", padding = 12, gap = 8, flexDirection = "column", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "gold" },
            UI.Row { width = "100%", height = 24, gap = 6, alignItems = "center", children = { refs.gameIcon, refs.gameTag, closeBtn } },
            heroStage,
            refs.titleLbl,
            refs.bodyLbl,
            refs.choiceBox,
            refs.resultBox,
        },
    }

    root_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 20, backgroundColor = { 4, 8, 18, 174 },
        justifyContent = "center", alignItems = "center", paddingBottom = 46,
        onClick = function() end,
        children = { card },
    }
    root_:SetVisible(false)
    return root_
end

function PcLiveEventPopup.Open(ev)
    if not ev then return end
    currentEv_ = ev
    result_ = nil
    isOpen_ = true
    if root_ then root_:SetVisible(true) end
    PcLiveEventPopup.Refresh()
end

function PcLiveEventPopup.Close()
    isOpen_ = false
    currentEv_ = nil
    result_ = nil
    if State and State.runtime and State.runtime.pendingLiveEvent then
        State.runtime.pendingLiveEvent = nil
    end
    if root_ then root_:SetVisible(false) end
    if onActionCb then onActionCb() end
end

function PcLiveEventPopup.IsOpen()
    return isOpen_
end

function PcLiveEventPopup.Refresh()
    if not isOpen_ or not currentEv_ then return end
    local gKey = currentEv_.gameKey or "gold"
    local gShort = currentEv_.gameShort or "电脑游戏"
    refs.gameIcon:SetSource(ICON_BY_GAME[gKey] or ICON_BY_GAME.gold, 1.0)
    refs.gameTag:SetText(gShort .. " · 局内突发")
    refs.banner:SetSource(SCENE_BY_GAME[gKey] or SCENE_BY_GAME.gold, 1.0)
    refs.heroArt:SetSource(currentEv_.icon or ICON_BY_GAME[gKey] or "Textures/ui_hd/pc/pc_coin_pile.png", 1.0)
    refs.titleLbl:SetText(currentEv_.title or "局内突发")
    refs.bodyLbl:SetText(currentEv_.body or "")

    if result_ then
        setVis(refs.choiceBox, false)
        setVis(refs.resultBox, true)
        refs.stamp:SetKind("ok")
        refs.outcomeLbl:SetText(result_.outcome or "处理完成")
        refs.fxLbl:SetText(result_.fxText or "")
    else
        setVis(refs.choiceBox, true)
        setVis(refs.resultBox, false)
        for ci = 1, 3 do
            local ch = currentEv_.choices and currentEv_.choices[ci]
            if ch then
                setVis(refs.btns[ci], true)
                refs.btns[ci]:SetLabel(ch.label)
            else
                setVis(refs.btns[ci], false)
            end
        end
    end
end

return PcLiveEventPopup
