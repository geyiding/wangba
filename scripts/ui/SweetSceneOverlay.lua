-- ============================================================================
-- SweetSceneOverlay: 莉莉 9:16 甜蜜幻想CG全屏过场 + 聊天自拍/表情包高清看大图灯箱
--   * 模式 "cg"   : 9:16 竖屏甜蜜 CG 全幅 + Ken Burns 缓推进 + 底部渐隐留白短句
--   * 模式 "photo": 点击自拍/表情包/相册缩略图弹出 88% 宽高清大图预览
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")
local Data = require("config/GirlfriendData")

local SweetSceneOverlay = {}

local overlay_ = nil
local isOpen_ = false
local mode_ = "cg" -- "cg" | "photo"
local imgPath_ = ""
local titleTxt_ = ""
local capTxt_ = ""
local rewardTxt_ = ""
local elapsed_ = 0
local onDoneCb_ = nil

local refs = {
    titleLbl = nil,
    capLbl = nil,
    rewardPill = nil,
    rewardLbl = nil,
    closeBtn = nil,
    cgArea = nil,
    photoCard = nil,
}

local function clamp01(v)
    if v < 0 then return 0 elseif v > 1 then return 1 end
    return v
end

local function setVis(w, vis)
    if not w then return end
    local show = not not vis
    if w.SetVisible then w:SetVisible(show) end
    if w.SetStyle then w:SetStyle({ display = show and "flex" or "none" }) end
end

local function prewarm()
    if not cache then return end
    for _, cg in pairs(Data.CGS) do
        pcall(function() cache:GetResource("Texture2D", cg.img) end)
    end
end

-- 全屏 9:16 CG Ken Burns 画布
local SweetCgCanvas = UI.Widget:Extend("SweetCgCanvasV1")

function SweetCgCanvas:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function SweetCgCanvas:Render(nvg)
    if not isOpen_ or mode_ ~= "cg" or imgPath_ == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local img = UITheme.LoadHDImage(nvg, imgPath_)
    local masterA = clamp01(elapsed_ / 0.40)

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(10, 8, 16, math.floor(244 * masterA)))
    nvgFill(nvg)

    if img then
        local zoom = 1.0 + 0.07 * clamp01(elapsed_ / 7.0)
        local scale = math.max(w / img.w, h / img.h) * zoom
        local dw, dh = img.w * scale, img.h * scale
        local dx, dy = x + (w - dw) * 0.5, y + (h - dh) * 0.5
        local pat = nvgImagePattern(nvg, dx, dy, dw, dh, 0, img.handle, masterA)
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillPaint(nvg, pat)
        nvgFill(nvg)
    end

    local gradH = h * 0.38
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - gradH, w, gradH)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h - gradH, x, y + h,
        nvgRGBA(14, 10, 20, 0), nvgRGBA(14, 10, 20, math.floor(236 * masterA))))
    nvgFill(nvg)
    nvgRestore(nvg)
end

-- 大图预览画布（自拍 / 表情包 / 收藏CG）
local LightboxCanvas = UI.Widget:Extend("LilyLightboxCanvasV1")

function LightboxCanvas:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function LightboxCanvas:Render(nvg)
    if not isOpen_ or mode_ ~= "photo" or imgPath_ == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local img = UITheme.LoadHDImage(nvg, imgPath_)
    if not img or img.w <= 0 or img.h <= 0 then return end
    local scale = math.min(l.w / img.w, l.h / img.h)
    local dw, dh = img.w * scale, img.h * scale
    local dx, dy = l.x + (l.w - dw) * 0.5, l.y + (l.h - dh) * 0.5
    UITheme.DrawImageRounded(nvg, imgPath_, dx, dy, dw, dh, 14, 1.0, "cover")
end

function SweetSceneOverlay.Build()
    prewarm()

    local cgCanvas = SweetCgCanvas {}
    refs.titleLbl = UI.Label {
        text = "晚风逛街", fontSize = 18, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
    }
    refs.rewardLbl = UI.Label {
        text = "好感+5", fontSize = 11.5, color = UITheme.C.white, whiteSpace = "nowrap",
    }
    refs.rewardPill = UI.Panel {
        paddingHorizontal = 10, paddingVertical = 4, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "pill" },
            refs.rewardLbl,
        },
    }
    refs.capLbl = UI.Label {
        text = "夕阳下的小吃街，牵着的手没松开",
        fontSize = 13.5, color = UITheme.C.white, width = "100%", whiteSpace = "normal", lineHeight = 1.38,
    }
    refs.closeBtn = UITheme.Button {
        variant = "light_pink", text = "收下", width = 100, height = 34, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            SweetSceneOverlay.Close()
        end,
    }

    local cgBottom = UI.Column {
        width = "100%", paddingHorizontal = 22, paddingBottom = 26, gap = 8,
        children = {
            UI.Row {
                width = "100%", justifyContent = "space-between", alignItems = "center", gap = 8,
                children = { refs.titleLbl, refs.rewardPill },
            },
            refs.capLbl,
            UI.Row {
                width = "100%", justifyContent = "flex-end", paddingTop = 2,
                children = { refs.closeBtn },
            },
        },
    }

    refs.cgArea = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        justifyContent = "flex-end",
        children = { cgCanvas, cgBottom },
    }

    local lbImg = LightboxCanvas { width = "100%", height = 316 }
    refs.lbCapLbl = UI.Label {
        text = "", fontSize = 13, color = UITheme.PL.text, width = "100%", textAlign = "center",
        whiteSpace = "normal", lineHeight = 1.32,
    }
    local lbCloseBtn = UITheme.Button {
        variant = "light_slate", text = "关闭", width = 96, height = 34, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            SweetSceneOverlay.Close()
        end,
    }
    refs.photoCard = UI.Panel {
        width = "88%", maxWidth = 396, paddingHorizontal = 14, paddingVertical = 14,
        flexDirection = "column", alignItems = "center", gap = 10,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "light_card" },
            lbImg,
            refs.lbCapLbl,
            lbCloseBtn,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 94, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function()
            Audio.Play("wb_click")
            SweetSceneOverlay.Close()
        end,
        children = { refs.cgArea, refs.photoCard },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function SweetSceneOverlay.Play(cgPath, title, caption, rewardText, onDone)
    mode_ = "cg"
    imgPath_ = cgPath or ""
    titleTxt_ = title or "心动时刻"
    capTxt_ = caption or ""
    rewardTxt_ = rewardText or ""
    elapsed_ = 0
    onDoneCb_ = onDone
    isOpen_ = true

    if refs.titleLbl then refs.titleLbl:SetText(titleTxt_) end
    if refs.capLbl then refs.capLbl:SetText(capTxt_) end
    if refs.rewardLbl then refs.rewardLbl:SetText(rewardTxt_) end
    setVis(refs.rewardPill, rewardTxt_ ~= "")
    setVis(refs.cgArea, true)
    setVis(refs.photoCard, false)
    if overlay_ then overlay_:SetVisible(true) end
end

function SweetSceneOverlay.OpenPhoto(imgPath, caption, onDone)
    mode_ = "photo"
    imgPath_ = imgPath or ""
    capTxt_ = caption or ""
    onDoneCb_ = onDone
    isOpen_ = true

    if refs.lbCapLbl then
        refs.lbCapLbl:SetText(capTxt_)
        setVis(refs.lbCapLbl, capTxt_ ~= "")
    end
    setVis(refs.cgArea, false)
    setVis(refs.photoCard, true)
    if overlay_ then overlay_:SetVisible(true) end
end

function SweetSceneOverlay.Update(dt)
    if not isOpen_ or mode_ ~= "cg" then return end
    elapsed_ = elapsed_ + math.min(math.max(dt or 0, 0), 0.05)
end

function SweetSceneOverlay.Close()
    if not isOpen_ then return end
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    local cb = onDoneCb_
    onDoneCb_ = nil
    if cb then cb() end
end

function SweetSceneOverlay.IsOpen()
    return isOpen_
end

return SweetSceneOverlay
