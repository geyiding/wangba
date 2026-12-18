-- ============================================================================
-- ConsumeModal: 吧台点餐实时进食/饮用弹窗（3~10秒进度条读取完毕结算，防重复连点）
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")
local Needs = require("phase1/Needs")

local ConsumeModal = {}

local overlay_ = nil
local active_ = false
local stateRef = nil
local onDoneCb = nil
local curPayload = nil
local curDur = 5.0
local curElapsed = 0
local lastTimerStr_ = ""

local refs = {
    icon = nil,
    title = nil,
    desc = nil,
    bar = nil,
    timerLbl = nil,
    fxLbl = nil,
}

-- 居中大物品舞台背景
local ConsumeHeroBg = UI.Widget:Extend("ConsumeHeroBg")
function ConsumeHeroBg:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = ""
end
function ConsumeHeroBg:SetSource(src)
    self._src = UITheme.ResolvePath(src or "")
end
function ConsumeHeroBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    nvgSave(nvg)
    local cx, cy = l.x + l.w * 0.5, l.y + l.h * 0.5
    local g = nvgRadialGradient(nvg, cx, cy, 4, l.w * 0.48,
        nvgRGBA(255, 200, 96, 78), nvgRGBA(255, 160, 40, 0))
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 1, l.y + 1, l.w - 2, l.h - 2, 10)
    nvgFillPaint(nvg, g)
    nvgFill(nvg)
    if self._src ~= "" then
        UITheme.DrawImageRounded(nvg, self._src, l.x + 10, l.y + 8, l.w - 20, l.h - 16, 8, 1.0, "contain")
    end
    nvgRestore(nvg)
end

-- 平滑霓虹倒计时进度条
local ConsumeBar = UI.Widget:Extend("ConsumeProgressBar")
function ConsumeBar:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._ratio = 0
end
function ConsumeBar:SetRatio(r)
    self._ratio = math.max(0, math.min(1, r or 0))
end
function ConsumeBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 6 or l.h <= 4 then return end
    local r = l.h * 0.5
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
    nvgFillColor(nvg, nvgRGBA(8, 13, 28, 235))
    nvgFill(nvg)
    local fw = math.max(0, l.w * self._ratio)
    if fw > 2 then
        local drawW = math.min(l.w, math.max(l.h, fw))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, drawW, l.h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + drawW, l.y,
            nvgRGBA(46, 204, 154, 255), nvgRGBA(255, 208, 86, 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x + 2, l.y + 1.5, math.max(0, drawW - 4), l.h * 0.42, r)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 78))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(98, 212, 255, 190))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

local function refreshText()
    local ratio = math.max(0, math.min(1, curElapsed / math.max(0.1, curDur)))
    local rem = math.max(0, curDur - curElapsed)
    if refs.bar then refs.bar:SetRatio(ratio) end
    if refs.timerLbl then
        local txt = string.format("进度 %d%% · 剩余 %.1f 秒", math.floor(ratio * 100 + 0.5), rem)
        if txt ~= lastTimerStr_ then
            lastTimerStr_ = txt
            refs.timerLbl:SetText(txt)
        end
    end
end

local function completeNow()
    if not active_ then return end
    active_ = false
    if overlay_ then overlay_:SetVisible(false) end
    local s = stateRef and stateRef()
    local p = curPayload
    curPayload = nil
    if s and p then
        Needs.FinishConsume(s, p)
    end
    if onDoneCb then onDoneCb() end
end

function ConsumeModal.Build(getStateFn, cb)
    stateRef = getStateFn
    onDoneCb = cb

    refs.title = UI.Label {
        text = "正在享用美食", fontSize = 16, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.icon = ConsumeHeroBg { width = 128, height = 112, alignSelf = "center", flexShrink = 0 }
    refs.desc = UI.Label {
        text = "", fontSize = 12.5, color = UITheme.C.text, lineHeight = 1.4,
        width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    refs.fxLbl = UI.Label {
        text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.green,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.bar = ConsumeBar { width = "100%", height = 16, flexShrink = 0 }
    refs.timerLbl = UI.Label {
        text = "进度 0% · 剩余 5.0 秒", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }

    local card = UI.Panel {
        width = 324, padding = 14, gap = 10,
        flexDirection = "column", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            refs.title,
            refs.icon,
            refs.desc,
            refs.fxLbl,
            refs.bar,
            refs.timerLbl,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, right = 0, bottom = 0, zIndex = 66,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        onClick = function() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function ConsumeModal.Start(payload, customSec, customTitle, customText)
    if not payload or not overlay_ then return false end
    local item = payload.item
    curPayload = payload
    curDur = customSec or (item and item.consumeSec) or 5.0
    curElapsed = 0
    lastTimerStr_ = ""
    active_ = true

    local src = item and item.icon or "icons/item_noodle.png"
    if not src:find("ui_hd/") then src = "ui_hd/" .. src end
    refs.icon:SetSource("Textures/" .. src)
    refs.title:SetText(customTitle or ("正在享用 · " .. ((item and item.name) or "补给")))
    refs.desc:SetText(customText or (item and item.consumeText) or "稍微歇口气，细细享用眼前的网吧热食…")
    refs.fxLbl:SetText("完成后生效：" .. Needs.FormatFx(payload.fxCopy or {}))
    refreshText()
    Audio.Play("wb_click")
    overlay_:SetVisible(true)
    return true
end

function ConsumeModal.Update(dt)
    if not active_ then return end
    curElapsed = curElapsed + math.min(math.max(dt or 0, 0), 0.1)
    refreshText()
    if curElapsed >= curDur then
        completeNow()
    end
end

function ConsumeModal.IsOpen()
    return active_
end

function ConsumeModal.CancelSilent()
    active_ = false
    curPayload = nil
    if overlay_ then overlay_:SetVisible(false) end
end

return ConsumeModal
