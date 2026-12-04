-- ============================================================================
-- CornerPopupOverlay: 电脑/手机右下角沉浸式角标弹窗（先弹出，再点开真实多步交互）
--   * zIndex = 70，外层 pointerEvents = "box-none"，绝不阻塞主画面或挂机
--   * 支持 5 种题材风格：ad(电脑弹窗广告) / sys(系统管家警报) / phone(手机推送)
--                       live(局内实况突发) / event(网吧日常动态)
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local CornerPopupOverlay = {}

local overlay_ = nil
local card_ = nil
local isOpen_ = false
local payload_ = nil
local timeLeft_ = 0
local duration_ = 22

local refs = {
    tagPill = nil,
    tagLbl = nil,
    thumbWrap = nil,
    thumbImg = nil,
    titleLbl = nil,
    subLbl = nil,
    btnOpen = nil,
    btnClose = nil,
    timerFill = nil,
}

local KIND_STYLE = {
    ad = {
        defaultTag = "广告推荐 · 限时弹窗",
        tagBg = { 160, 108, 18, 235 },
        tagCol = UITheme.C.gold,
        openTxt = "打开看看",
        closeTxt = "关闭",
        openVar = "gold",
        fillCol = UITheme.C.gold,
    },
    sys = {
        defaultTag = "电脑管家 · 安全预警",
        tagBg = { 155, 36, 48, 235 },
        tagCol = UITheme.C.red,
        openTxt = "打开排查",
        closeTxt = "忽略",
        openVar = "danger",
        fillCol = UITheme.C.red,
    },
    phone = {
        defaultTag = "手机短信 · 新推送",
        tagBg = { 24, 118, 128, 235 },
        tagCol = UITheme.C.cyan,
        openTxt = "打开查看",
        closeTxt = "关闭",
        openVar = "cyan",
        fillCol = UITheme.C.cyan,
    },
    live = {
        defaultTag = "实况突发 · 机位动态",
        tagBg = { 112, 54, 168, 235 },
        tagCol = UITheme.C.gold,
        openTxt = "立即处理",
        closeTxt = "忽略",
        openVar = "gold",
        fillCol = UITheme.C.gold,
    },
    event = {
        defaultTag = "网吧动态 · 突发事件",
        tagBg = { 26, 98, 152, 235 },
        tagCol = UITheme.C.cyan,
        openTxt = "过去看看",
        closeTxt = "不理会",
        openVar = "cyan",
        fillCol = UITheme.C.cyan,
    },
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

function CornerPopupOverlay.Build()
    refs.tagLbl = UI.Label {
        text = "广告推荐 · 限时弹窗", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.white,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.tagPill = UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, height = 20, paddingHorizontal = 7,
        borderRadius = 4, backgroundColor = { 160, 108, 18, 235 },
        justifyContent = "center", alignItems = "flex-start",
        children = { refs.tagLbl },
    }
    local miniClose = UITheme.Button {
        text = "×", variant = "slate", width = 22, height = 20, fontSize = 12, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            CornerPopupOverlay.Dismiss(true)
        end,
    }

    refs.thumbImg = UITheme.HDImage { src = "Textures/ui_hd/icons/market.png", width = 38, height = 38 }
    refs.thumbWrap = UI.Panel {
        width = 40, height = 40, padding = 1, flexShrink = 0,
        borderRadius = 6, backgroundColor = { 18, 26, 46, 220 },
        borderWidth = 1, borderColor = { 82, 130, 198, 160 },
        justifyContent = "center", alignItems = "center",
        children = { refs.thumbImg },
    }

    refs.titleLbl = UI.Label {
        text = "热点提示", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.subLbl = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub,
        width = "100%", whiteSpace = "normal", lineHeight = 1.28,
    }

    refs.btnOpen = UITheme.Button {
        text = "打开看看", variant = "gold", flexGrow = 1.25, flexBasis = 0, height = 28, fontSize = 11, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            CornerPopupOverlay.OpenCurrent()
        end,
    }
    refs.btnClose = UITheme.Button {
        text = "关闭", variant = "slate", flexGrow = 0.85, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            CornerPopupOverlay.Dismiss(true)
        end,
    }

    refs.timerFill = UI.Panel {
        width = "100%", height = 3, borderRadius = 2, backgroundColor = UITheme.C.gold,
    }
    local timerTrack = UI.Panel {
        width = "100%", height = 3, borderRadius = 2, backgroundColor = { 24, 34, 58, 210 },
        children = { refs.timerFill },
    }

    card_ = UI.Panel {
        position = "absolute", right = 8, bottom = 78, width = 252,
        padding = 9, gap = 5, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 20, gap = 5, alignItems = "center", children = { refs.tagPill, miniClose } },
            UI.Row {
                width = "100%", gap = 7, alignItems = "center",
                children = {
                    refs.thumbWrap,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { refs.titleLbl, refs.subLbl } },
                },
            },
            UI.Row { width = "100%", height = 28, gap = 6, children = { refs.btnOpen, refs.btnClose } },
            timerTrack,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 76, pointerEvents = "box-none", backgroundColor = UITheme.C.transparent,
        children = { card_ },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function CornerPopupOverlay.Show(payload)
    if not overlay_ or not payload then return false end
    local ks = KIND_STYLE[payload.kind] or KIND_STYLE.ad
    payload_ = payload
    duration_ = math.max(6, tonumber(payload.duration) or 22)
    timeLeft_ = duration_
    isOpen_ = true

    refs.tagPill:SetStyle({ backgroundColor = ks.tagBg })
    refs.tagLbl:SetText(payload.tag or ks.defaultTag)
    refs.titleLbl:SetText(payload.title or "突发动态")
    refs.titleLbl:SetFontColor(ks.tagCol)
    refs.subLbl:SetText(payload.sub or "")

    if payload.icon and payload.icon ~= "" then
        setVis(refs.thumbWrap, true)
        refs.thumbImg:SetSource(payload.icon)
    else
        setVis(refs.thumbWrap, false)
    end

    refs.btnOpen:SetLabel(payload.openLabel or ks.openTxt)
    refs.btnOpen:SetVariant(ks.openVar)
    refs.btnClose:SetLabel(payload.closeLabel or ks.closeTxt)
    refs.timerFill:SetStyle({ width = "100%", backgroundColor = ks.fillCol })

    overlay_:SetVisible(true)
    Audio.Play(payload.kind == "sys" and "wb_alert" or "wb_phone")
    return true
end

function CornerPopupOverlay.Dismiss(runCallback)
    local p = payload_
    payload_ = nil
    isOpen_ = false
    timeLeft_ = 0
    if overlay_ then overlay_:SetVisible(false) end
    if runCallback and p and p.onDismiss then
        p.onDismiss()
    end
end

function CornerPopupOverlay.OpenCurrent()
    local p = payload_
    payload_ = nil
    isOpen_ = false
    timeLeft_ = 0
    if overlay_ then overlay_:SetVisible(false) end
    if p and p.onOpen then
        p.onOpen()
    end
end

function CornerPopupOverlay.IsOpen()
    return isOpen_
end

function CornerPopupOverlay.Update(dt, paused)
    if not isOpen_ or not overlay_ then return end
    if paused then return end
    timeLeft_ = timeLeft_ - math.min(math.max(dt or 0, 0), 0.1)
    local pct = math.max(0, math.min(100, math.floor((timeLeft_ / math.max(1, duration_)) * 100 + 0.5)))
    if refs.timerFill then
        refs.timerFill:SetStyle({ width = tostring(pct) .. "%" })
    end
    if timeLeft_ <= 0 then
        CornerPopupOverlay.Dismiss(true)
    end
end

return CornerPopupOverlay
