-- ============================================================================
-- WorkModeGuideModal: 搬砖方式对比引导弹窗（非界面常驻，首次上手/挂机时弹出一次）
--   * 直观对比「亲自手打（高收益、耗精力）」vs「切自动挂机（后台照赚、可去做别的事）」
--   * 图大字少、左右双卡结构，读完点击任一按钮即持久化到 p1.seenTips.work_mode_guide
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local WorkModeGuideModal = {}

local MANUAL_ART = "Textures/ui_hd/guide/guide_manual_play.png"
local AUTO_ART   = "Textures/ui_hd/guide/guide_auto_bg.png"

local stateRef = nil
local actionsRef = {}
local overlay_ = nil
local isOpen_ = false
local curMode_ = "manual"
local curOverrides_ = nil

local refs = {
    leftBtn = nil,
    rightBtn = nil,
}

local GuideArtImg = UI.Widget:Extend("WorkModeGuideArtImg")
function GuideArtImg:Init(props)
    props = props or {}
    local src = UITheme.ResolvePath(props.src or "")
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = src
end
function GuideArtImg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 or self._src == "" then return end
    UITheme.DrawImageRounded(nvg, self._src, l.x, l.y, l.w, l.h, 8, 1.0, "cover")
end

local function markSeen()
    local s = stateRef and stateRef()
    if s and s.p1 then
        s.p1.seenTips = s.p1.seenTips or {}
        s.p1.seenTips.work_mode_guide = true
    end
end

local function makeCompareCard(opts)
    return UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0,
        padding = 8, gap = 5, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = opts.selected and "cell_sel" or "cell" },
            GuideArtImg { src = opts.img, width = "100%", height = 108, flexShrink = 0 },
            UI.Label {
                text = opts.title, fontSize = 13.5, fontWeight = "bold", color = opts.titleCol,
                width = "100%", textAlign = "center", whiteSpace = "nowrap",
            },
            UI.Label {
                text = opts.sub, fontSize = 11.5, fontWeight = "bold", color = opts.subCol,
                width = "100%", textAlign = "center", whiteSpace = "nowrap",
            },
            UI.Label {
                text = opts.b1, fontSize = 10.5, color = UITheme.C.text, lineHeight = 1.35,
                width = "100%", whiteSpace = "normal",
            },
            UI.Label {
                text = opts.b2, fontSize = 10.5, color = UITheme.C.textSub, lineHeight = 1.35,
                width = "100%", whiteSpace = "normal",
            },
        },
    }
end

function WorkModeGuideModal.Build(getStateFn, actions)
    stateRef = getStateFn
    actionsRef = actions or {}

    local leftCard = makeCompareCard({
        selected = true,
        img = MANUAL_ART,
        title = "亲自手打",
        titleCol = UITheme.C.gold,
        sub = "收益更高 · 必超挂机",
        subCol = UITheme.C.green,
        b1 = "• 打得越好赚越多，保底也超挂机",
        b2 = "• 专注本窗口手操，更耗精力",
    })
    local rightCard = makeCompareCard({
        selected = false,
        img = AUTO_ART,
        title = "切自动挂机",
        titleCol = UITheme.C.cyan,
        sub = "后台照赚 · 去做别的事",
        subCol = UITheme.C.cyan,
        b1 = "• 切自动后点「后台挂机」可离屏",
        b2 = "• 电脑照常产金，可刷手机/跑前台/出门",
    })

function WorkModeGuideModal.ConfirmSide(side)
    local mode = curMode_
    local ov = curOverrides_
    markSeen()
    WorkModeGuideModal.Close()
    if side == "left" and mode == "manual" then
        local fn = (ov and ov.onSwitchAuto) or actionsRef.onSwitchAuto
        if fn then fn() end
    elseif side == "right" and mode == "auto" then
        local fn = (ov and ov.onStartManual) or actionsRef.onStartManual
        if fn then fn() end
    end
    if actionsRef.onAction then actionsRef.onAction() end
end

    refs.leftBtn = UITheme.Button {
        text = "先切自动挂机", variant = "slate",
        flexGrow = 1, flexBasis = 0, height = 38, fontSize = 12.5,
        onClick = function()
            Audio.Play("wb_click")
            WorkModeGuideModal.ConfirmSide("left")
        end,
    }
    refs.rightBtn = UITheme.Button {
        text = "继续亲自手打", variant = "gold",
        flexGrow = 1.15, flexBasis = 0, height = 38, fontSize = 13, fontWeight = "bold",
        onClick = function()
            Audio.Play("wb_click")
            WorkModeGuideModal.ConfirmSide("right")
        end,
    }

    local card = UI.Panel {
        width = 344, maxWidth = "95%", padding = 14, gap = 10,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "gold" },
            UI.Row {
                width = "100%", height = 24, alignItems = "center", gap = 6, flexShrink = 0,
                children = {
                    UI.Label {
                        text = "搬砖方式 · 选对更赚", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
                        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap",
                    },
                    UI.Label {
                        text = "随时可自由切换", fontSize = 11, color = UITheme.C.textSub,
                        flexShrink = 0, whiteSpace = "nowrap",
                    },
                },
            },
            UI.Row {
                width = "100%", gap = 8, alignItems = "stretch", flexShrink = 0,
                children = { leftCard, rightCard },
            },
            UI.Label {
                text = "手打随时可点「切自动」；挂机也可随时点「亲自上手」",
                fontSize = 10.5, color = UITheme.C.amber, lineHeight = 1.35,
                width = "100%", textAlign = "center", whiteSpace = "normal",
            },
            UI.Row {
                width = "100%", height = 38, gap = 8, flexShrink = 0,
                children = { refs.leftBtn, refs.rightBtn },
            },
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0,
        zIndex = 76,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 6, paddingVertical = 6,
        onClick = function() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function WorkModeGuideModal.Open(mode, overrides)
    curMode_ = (mode == "auto") and "auto" or "manual"
    curOverrides_ = overrides
    if refs.leftBtn then
        refs.leftBtn:SetLabel(curMode_ == "auto" and "保持自动挂机" or "先切自动挂机")
    end
    if refs.rightBtn then
        refs.rightBtn:SetLabel(curMode_ == "auto" and "去亲自手打" or "继续亲自手打")
    end
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
end

function WorkModeGuideModal.TryOpenFirstTime(s, mode, overrides)
    if not s or s.phase ~= 1 or not s.p1 then return false end
    if (s.tutorialStep or 0) > 0 then return false end
    s.p1.seenTips = s.p1.seenTips or {}
    if s.p1.seenTips.work_mode_guide then return false end
    if isOpen_ then return false end
    WorkModeGuideModal.Open(mode, overrides)
    return true
end

function WorkModeGuideModal.Close()
    isOpen_ = false
    curOverrides_ = nil
    if overlay_ then overlay_:SetVisible(false) end
end

function WorkModeGuideModal.IsOpen()
    return isOpen_
end

return WorkModeGuideModal
