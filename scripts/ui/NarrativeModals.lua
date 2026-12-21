-- ============================================================================
-- NarrativeModals: 事件对话 / 7日金价行情与出金 / Ch3工作室 / Ch4盘店 / 日报 / 定价 / 结局
--   * 所有面板在初始化时一次性建树并挂载，切换仅通过 SetVisible + 刷新属性完成
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local AdService = require("core/AdService")
local Chapters = require("config/Chapters")
local Games = require("config/Games")
local Seats = require("config/Seats")
local SleepCfg = require("config/Sleep")
local Npcs = require("config/Npcs")
local Skills = require("phase1/Skills")
local Studio = require("phase1/Studio")
local PanDian = require("phase1/PanDian")
local NpcStories = require("phase1/NpcStories")
local Needs = require("phase1/Needs")
local Girlfriend = require("phase1/Girlfriend")
local Market = require("phase1/Market")
local CafeSim = require("phase2/CafeSim")
local Expansion = require("phase2/Expansion")
local CycleLedgerWidget = require("ui/CycleLedgerWidget")
local SleepCutsceneOverlay = require("ui/SleepCutsceneOverlay")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")

local NarrativeModals = {}

local activeKind = nil
local overlays = {}
local evRefs, mktRefs, nightRefs, stuRefs, pdRefs, repRefs, prcRefs, endRefs = {}, {}, {}, {}, {}, {}, {}, {}
local sumRefs, statRefs, ordRefs, restRefs, offlineRefs = {}, {}, {}, {}, {}
local curMarketKey = "gold"
local curSummaryMode = "today"
local sumAnim = { active = false, t = 0, dur = 0.85, inc = 0, exp = 0, net = 0 }

-- 全幅无缝 cover 立绘控件（铁律4：最大化肖像展示，无内框挤压）
local CoverPortrait = UI.Widget:Extend("NarrativeCoverPortrait")
function CoverPortrait:Init(props)
    props = props or {}
    local src = props.src or ""
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
end
function CoverPortrait:SetSource(src)
    self._src = UITheme.ResolvePath(src or "")
end
function CoverPortrait:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    UITheme.DrawImageRounded(nvg, self._src, l.x + 2, l.y + 2, l.w - 4, l.h - 4, 9, 1.0, "contain")
    nvgRestore(nvg)
end

-- 休息过夜极简三列 KPI 横条（本轮收入 / 本轮支出 / 持有现金）
local RestKpiStrip = UI.Widget:Extend("NarrativeRestKpiStrip")
function RestKpiStrip:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._inc = 0
    self._exp = 0
    self._cash = 0
end
function RestKpiStrip:SetData(inc, exp, cash)
    self._inc = math.floor((inc or 0) + 0.5)
    self._exp = math.floor((exp or 0) + 0.5)
    self._cash = math.floor((cash or 0) + 0.5)
end
function RestKpiStrip:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, 10)
    nvgFillColor(nvg, nvgRGBA(18, 28, 48, 185))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 42))
    nvgStroke(nvg)

    local cw = l.w / 3
    for i = 1, 2 do
        local sx = l.x + cw * i
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, sx, l.y + 9)
        nvgLineTo(nvg, sx, l.y + l.h - 9)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 36))
        nvgStroke(nvg)
    end

    local cols = {
        { lbl = "本轮收入", val = string.format("+¥%d", math.max(0, self._inc)), col = { 92, 228, 162 } },
        { lbl = "本轮支出", val = string.format("-¥%d", math.max(0, self._exp)), col = { 255, 118, 126 } },
        { lbl = "持有现金", val = string.format("¥%d", self._cash), col = { 255, 214, 96 } },
    }
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    for i, item in ipairs(cols) do
        local cx = l.x + cw * (i - 0.5)
        nvgFontSize(nvg, 10.5)
        nvgFillColor(nvg, nvgRGBA(190, 206, 232, 225))
        nvgText(nvg, cx, l.y + 15, item.lbl, nil)
        nvgFontSize(nvg, 15.5)
        nvgFillColor(nvg, nvgRGBA(item.col[1], item.col[2], item.col[3], 255))
        nvgText(nvg, cx, l.y + 34, item.val, nil)
    end
    nvgRestore(nvg)
end

-- 休息过夜立绘选卡（复用夜景插画全幅铺底 + 柔和暗角渐变 + 金边高亮勾标）
local RestChoiceCard = UI.Widget:Extend("NarrativeRestChoiceCard")
function RestChoiceCard:Init(props)
    props = props or {}
    props.pointerEvents = "auto"
    UI.Widget.Init(self, props)
    self._img = UITheme.ResolvePath(props.img or "Textures/ui_hd/sleep/sleep_seat_night.jpg")
    self._title = props.title or ""
    self._price = props.price or "免费"
    self._tag = props.tag or ""
    self._lockTag = "现金不足"
    self._badge = ""
    self._isFree = props.isFree == true
    self._selected = false
    self._disabled = false
    self._accent = props.accent or { 145, 175, 215 }
end
function RestChoiceCard:SetCardData(d)
    if not d then return end
    if d.img then self._img = UITheme.ResolvePath(d.img) end
    self._title = d.title or ""
    self._price = d.price or ""
    self._tag = d.tag or ""
    self._lockTag = d.lockTag or "现金不足"
    self._badge = d.badge or ""
    self._isFree = d.isFree == true
    self._selected = d.selected == true
    self._disabled = d.disabled == true
    if d.accent then self._accent = d.accent end
end
function RestChoiceCard:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local r = 10
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)

    if not UITheme.DrawImageRounded(nvg, self._img, l.x, l.y, l.w, l.h, r, self._disabled and 0.44 or 1.0, "cover") then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
        nvgFillColor(nvg, nvgRGBA(24, 34, 58, 225))
        nvgFill(nvg)
    end

    -- 底部柔和压暗遮罩确保夜景文字一目了然
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y + l.h * 0.42, l.w, l.h * 0.58, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y + l.h * 0.44, l.x, l.y + l.h,
        nvgRGBA(8, 12, 24, 0), nvgRGBA(8, 12, 24, 244)))
    nvgFill(nvg)

    -- 边框：选中为耀金高亮框，其余轻柔描边
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 1, l.y + 1, l.w - 2, l.h - 2, r)
    if self._selected then
        nvgStrokeWidth(nvg, 2.3)
        nvgStrokeColor(nvg, (self._badge ~= "" and nvgRGBA(248, 126, 176, 252)) or nvgRGBA(255, 212, 86, 250))
    elseif self._disabled then
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(135, 145, 165, 90))
    else
        nvgStrokeWidth(nvg, 1.1)
        nvgStrokeColor(nvg, nvgRGBA(self._accent[1], self._accent[2], self._accent[3], 135))
    end
    nvgStroke(nvg)

    -- 右上角选中矢量对勾圆标
    if self._selected then
        local bx, by = l.x + l.w - 13, l.y + 13
        nvgBeginPath(nvg)
        nvgCircle(nvg, bx, by, 8.5)
        nvgFillColor(nvg, nvgRGBA(248, 204, 82, 252))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, bx - 4.0, by + 0.2)
        nvgLineTo(nvg, bx - 1.0, by + 3.2)
        nvgLineTo(nvg, bx + 4.4, by - 3.2)
        nvgStrokeWidth(nvg, 2.0)
        nvgStrokeColor(nvg, nvgRGBA(28, 20, 8, 255))
        nvgStroke(nvg)
    elseif self._disabled then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x + 6, l.y + 6, 58, 16, 8)
        nvgFillColor(nvg, nvgRGBA(168, 38, 46, 224))
        nvgFill(nvg)
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 9.5)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(255, 232, 232, 255))
        nvgText(nvg, l.x + 35, l.y + 14, self._lockTag, nil)
    end
    if (not self._disabled) and self._badge ~= "" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x + 6, l.y + 6, 36, 16, 8)
        nvgFillColor(nvg, nvgRGBA(232, 78, 138, 228))
        nvgFill(nvg)
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 9.5)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(255, 246, 250, 255))
        nvgText(nvg, l.x + 24, l.y + 14, self._badge, nil)
    end

    -- 底部渠道名、价签、核心增益徽章
    local cx = l.x + l.w * 0.5
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFontSize(nvg, 13)
    nvgFillColor(nvg, nvgRGBA(255, 250, 238, self._disabled and 190 or 255))
    nvgText(nvg, cx, l.y + l.h - 46, self._title, nil)

    nvgFontSize(nvg, 13.5)
    if self._isFree then
        nvgFillColor(nvg, nvgRGBA(98, 232, 168, self._disabled and 180 or 255))
    else
        nvgFillColor(nvg, self._disabled and nvgRGBA(255, 138, 145, 235) or nvgRGBA(255, 214, 92, 255))
    end
    nvgText(nvg, cx, l.y + l.h - 29, self._price, nil)

    if self._tag ~= "" then
        local pw = math.min(l.w - 8, 86)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - pw * 0.5, l.y + l.h - 19, pw, 14, 7)
        nvgFillColor(nvg, nvgRGBA(28, 42, 68, 205))
        nvgFill(nvg)
        nvgFontSize(nvg, 9.5)
        nvgFillColor(nvg, nvgRGBA(198, 224, 255, 240))
        nvgText(nvg, cx, l.y + l.h - 12, self._tag, nil)
    end

    nvgRestore(nvg)
end

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function closeAll()
    activeKind = nil
    for _, ov in pairs(overlays) do ov:SetVisible(false) end
    ModalNav.Clear()
end

local function makeShell(kind, titleText, widthVal, heightVal, bodyChildren, footerChildren, noBackdropClose, zIndexVal)
    local titleLbl = UI.Label { text = titleText, fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    local backBtn = ModalNav.CreateBackButton(function() closeAll() end, { id = "navBack_" .. kind, always = true })
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", accent = "cyan", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); closeAll() end,
    }
    if noBackdropClose then closeBtn:SetVisible(false) end

    local allChildren = {
        UITheme.NineSlice { preset = "panel" },
        UI.Row { width = "100%", height = 32, paddingHorizontal = 2, alignItems = "center", gap = 8, children = { titleLbl, backBtn, closeBtn } },
    }
    for _, ch in ipairs(bodyChildren) do allChildren[#allChildren + 1] = ch end
    if footerChildren and #footerChildren > 0 then
        allChildren[#allChildren + 1] = UI.Row { width = "100%", height = 38, gap = 8, children = footerChildren }
    end

    local ov = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdropDeep, justifyContent = "center", alignItems = "center",
        zIndex = zIndexVal or 63,
        onClick = function() if not noBackdropClose then closeAll() end end,
        children = {
            UI.Panel {
                width = widthVal or "92%", maxWidth = 358, height = heightVal, maxHeight = "92%",
                padding = 12, gap = 8, flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = allChildren,
            },
        },
    }
    ov:SetVisible(false)
    overlays[kind] = ov
    return ov, titleLbl
end

-- ---------------------------------------------------------------------------
-- 1) 7 日金价走势 NanoVG 图表控件
-- ---------------------------------------------------------------------------
local MarketChart = UI.Widget:Extend("MarketChartWidget")
function MarketChart:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._history = { 1.18, 1.22, 1.15, 1.20, 1.28, 1.24, 1.25 }
end
function MarketChart:SetHistory(h)
    if type(h) == "table" and #h > 0 then self._history = h end
end
function MarketChart:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    UITheme.DrawNineSlice(nvg, "cell", l.x, l.y, l.w, l.h, nil, 1)
    local h = self._history
    local n = #h
    if n < 2 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    local minP, maxP = 0.5, 2.3
    local padX, padY = 16, 16
    local cw, ch = l.w - padX * 2, l.h - padY * 2

    -- 网格辅助线
    for row = 0, 2 do
        local gy = l.y + padY + row * (ch * 0.5)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, l.x + padX, gy)
        nvgLineTo(nvg, l.x + l.w - padX, gy)
        nvgStrokeColor(nvg, nvgRGBA(88, 108, 158, 70))
        nvgStrokeWidth(nvg, 1)
        nvgStroke(nvg)
    end

    -- 折线
    nvgBeginPath(nvg)
    for i = 1, n do
        local x = l.x + padX + ((i - 1) / (n - 1)) * cw
        local y = l.y + padY + (1 - (h[i] - minP) / (maxP - minP)) * ch
        if i == 1 then nvgMoveTo(nvg, x, y) else nvgLineTo(nvg, x, y) end
    end
    nvgStrokeColor(nvg, nvgRGBA(82, 226, 216, 240))
    nvgStrokeWidth(nvg, 2.2)
    nvgStroke(nvg)

    -- 节点与价位标注
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 10)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_BOTTOM or 32))
    for i = 1, n do
        local x = l.x + padX + ((i - 1) / (n - 1)) * cw
        local y = l.y + padY + (1 - (h[i] - minP) / (maxP - minP)) * ch
        nvgBeginPath(nvg)
        nvgCircle(nvg, x, y, i == n and 4.5 or 3)
        nvgFillColor(nvg, i == n and nvgRGBA(255, 210, 96, 255) or nvgRGBA(82, 226, 216, 255))
        nvgFill(nvg)
        if i == 1 or i == n or i == 4 then
            nvgFillColor(nvg, nvgRGBA(240, 243, 255, 220))
            nvgText(nvg, x, y - 5, string.format("%.2f", h[i]))
        end
    end
    nvgRestore(nvg)
end

-- 休息过夜极简三列 KPI 横条（本轮收入 / 本轮支出 / 持有现金）
local RestKpiStrip = UI.Widget:Extend("NarrativeRestKpiStrip")
function RestKpiStrip:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._inc = 0
    self._exp = 0
    self._cash = 0
end
function RestKpiStrip:SetData(inc, exp, cash)
    self._inc = math.floor((inc or 0) + 0.5)
    self._exp = math.floor((exp or 0) + 0.5)
    self._cash = math.floor((cash or 0) + 0.5)
end
function RestKpiStrip:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, 10)
    nvgFillColor(nvg, nvgRGBA(18, 28, 48, 185))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 42))
    nvgStroke(nvg)

    local cw = l.w / 3
    for i = 1, 2 do
        local sx = l.x + cw * i
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, sx, l.y + 9)
        nvgLineTo(nvg, sx, l.y + l.h - 9)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 36))
        nvgStroke(nvg)
    end

    local cols = {
        { lbl = "本轮收入", val = string.format("+¥%d", math.max(0, self._inc)), col = { 92, 228, 162 } },
        { lbl = "本轮支出", val = string.format("-¥%d", math.max(0, self._exp)), col = { 255, 118, 126 } },
        { lbl = "持有现金", val = string.format("¥%d", self._cash), col = { 255, 214, 96 } },
    }
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    for i, item in ipairs(cols) do
        local cx = l.x + cw * (i - 0.5)
        nvgFontSize(nvg, 10.5)
        nvgFillColor(nvg, nvgRGBA(190, 206, 232, 225))
        nvgText(nvg, cx, l.y + 15, item.lbl, nil)
        nvgFontSize(nvg, 15.5)
        nvgFillColor(nvg, nvgRGBA(item.col[1], item.col[2], item.col[3], 255))
        nvgText(nvg, cx, l.y + 34, item.val, nil)
    end
    nvgRestore(nvg)
end

-- 休息过夜立绘选卡（复用夜景插画全幅铺底 + 柔和暗角渐变 + 金边高亮勾标）
local RestChoiceCard = UI.Widget:Extend("NarrativeRestChoiceCard")
function RestChoiceCard:Init(props)
    props = props or {}
    props.pointerEvents = "auto"
    UI.Widget.Init(self, props)
    self._img = UITheme.ResolvePath(props.img or "Textures/ui_hd/sleep/sleep_seat_night.jpg")
    self._title = props.title or ""
    self._price = props.price or "免费"
    self._tag = props.tag or ""
    self._lockTag = "现金不足"
    self._badge = ""
    self._isFree = props.isFree == true
    self._selected = false
    self._disabled = false
    self._accent = props.accent or { 145, 175, 215 }
end
function RestChoiceCard:SetCardData(d)
    if not d then return end
    if d.img then self._img = UITheme.ResolvePath(d.img) end
    self._title = d.title or ""
    self._price = d.price or ""
    self._tag = d.tag or ""
    self._lockTag = d.lockTag or "现金不足"
    self._badge = d.badge or ""
    self._isFree = d.isFree == true
    self._selected = d.selected == true
    self._disabled = d.disabled == true
    if d.accent then self._accent = d.accent end
end
function RestChoiceCard:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local r = 10
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)

    if not UITheme.DrawImageRounded(nvg, self._img, l.x, l.y, l.w, l.h, r, self._disabled and 0.44 or 1.0, "cover") then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
        nvgFillColor(nvg, nvgRGBA(24, 34, 58, 225))
        nvgFill(nvg)
    end

    -- 底部柔和压暗遮罩确保夜景文字一目了然
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y + l.h * 0.42, l.w, l.h * 0.58, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y + l.h * 0.44, l.x, l.y + l.h,
        nvgRGBA(8, 12, 24, 0), nvgRGBA(8, 12, 24, 244)))
    nvgFill(nvg)

    -- 边框：选中为耀金高亮框，其余轻柔描边
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 1, l.y + 1, l.w - 2, l.h - 2, r)
    if self._selected then
        nvgStrokeWidth(nvg, 2.3)
        nvgStrokeColor(nvg, (self._badge ~= "" and nvgRGBA(248, 126, 176, 252)) or nvgRGBA(255, 212, 86, 250))
    elseif self._disabled then
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(135, 145, 165, 90))
    else
        nvgStrokeWidth(nvg, 1.1)
        nvgStrokeColor(nvg, nvgRGBA(self._accent[1], self._accent[2], self._accent[3], 135))
    end
    nvgStroke(nvg)

    -- 右上角选中矢量对勾圆标
    if self._selected then
        local bx, by = l.x + l.w - 13, l.y + 13
        nvgBeginPath(nvg)
        nvgCircle(nvg, bx, by, 8.5)
        nvgFillColor(nvg, nvgRGBA(248, 204, 82, 252))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, bx - 4.0, by + 0.2)
        nvgLineTo(nvg, bx - 1.0, by + 3.2)
        nvgLineTo(nvg, bx + 4.4, by - 3.2)
        nvgStrokeWidth(nvg, 2.0)
        nvgStrokeColor(nvg, nvgRGBA(28, 20, 8, 255))
        nvgStroke(nvg)
    elseif self._disabled then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x + 6, l.y + 6, 58, 16, 8)
        nvgFillColor(nvg, nvgRGBA(168, 38, 46, 224))
        nvgFill(nvg)
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 9.5)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(255, 232, 232, 255))
        nvgText(nvg, l.x + 35, l.y + 14, self._lockTag, nil)
    end
    if (not self._disabled) and self._badge ~= "" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x + 6, l.y + 6, 36, 16, 8)
        nvgFillColor(nvg, nvgRGBA(232, 78, 138, 228))
        nvgFill(nvg)
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 9.5)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(255, 246, 250, 255))
        nvgText(nvg, l.x + 24, l.y + 14, self._badge, nil)
    end

    -- 底部渠道名、价签、核心增益徽章
    local cx = l.x + l.w * 0.5
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFontSize(nvg, 13)
    nvgFillColor(nvg, nvgRGBA(255, 250, 238, self._disabled and 190 or 255))
    nvgText(nvg, cx, l.y + l.h - 46, self._title, nil)

    nvgFontSize(nvg, 13.5)
    if self._isFree then
        nvgFillColor(nvg, nvgRGBA(98, 232, 168, self._disabled and 180 or 255))
    else
        nvgFillColor(nvg, self._disabled and nvgRGBA(255, 138, 145, 235) or nvgRGBA(255, 214, 92, 255))
    end
    nvgText(nvg, cx, l.y + l.h - 29, self._price, nil)

    if self._tag ~= "" then
        local pw = math.min(l.w - 8, 86)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - pw * 0.5, l.y + l.h - 19, pw, 14, 7)
        nvgFillColor(nvg, nvgRGBA(28, 42, 68, 205))
        nvgFill(nvg)
        nvgFontSize(nvg, 9.5)
        nvgFillColor(nvg, nvgRGBA(198, 224, 255, 240))
        nvgText(nvg, cx, l.y + l.h - 12, self._tag, nil)
    end

    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- 2) 构建全部 Narrative 弹窗
-- ---------------------------------------------------------------------------
function NarrativeModals.BuildAll(onActionRefresh)
    local built = {}
    if cache then
        local prewarm = {
            "Textures/ui_hd/sleep/sleep_seat_night.jpg",
            "Textures/ui_hd/sleep/sleep_hostel_night.jpg",
            "Textures/ui_hd/sleep/sleep_hotel_night.jpg",
            "Textures/ui_hd/sleep/sleep_home_night.jpg",
            "Textures/ui_hd/lily/cg_sleep.jpg",
            "Textures/ui_hd/lily/cg_sleep_morning.jpg",
            "Textures/ui_hd/lily/selfie_08.jpg",
            "Textures/ui_hd/icons/nav_sleep.png",
            "Textures/ui_hd/icons/gold.png",
        }
        pcall(function()
            if cache.DownloadResources then
                cache:DownloadResources(prewarm)
            elseif cache.GetResource then
                for _, tex in ipairs(prewarm) do cache:GetResource("Texture2D", tex) end
            end
        end)
    end

    -- A. 事件/电话弹窗（最大化立绘 108×108 cover 直出 + 第2步结果回执卡）
    evRefs.portrait = CoverPortrait { src = "Textures/ui_hd/portraits/npc_mom.png", width = 108, height = 108, flexShrink = 0 }
    evRefs.body = UI.Label { text = "", fontSize = 13.5, color = UITheme.C.text, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }
    evRefs.choices = {}
    evRefs.resStamp = UITheme.ResultStamp { kind = "ok", width = 40, height = 40, flexShrink = 0 }
    evRefs.resTitle = UI.Label { text = "事件处理结果", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    evRefs.resOutcome = UI.Label { text = "", fontSize = 12, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.4 }
    evRefs.resBadges = UI.Label { text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.green, width = "100%", whiteSpace = "normal", lineHeight = 1.3 }
    evRefs.resultBox = UI.Column {
        width = "100%", gap = 8,
        children = {
            UI.Panel {
                width = "100%", padding = 10, gap = 8, flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    evRefs.resStamp,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, children = { evRefs.resTitle, evRefs.resOutcome, evRefs.resBadges } },
                },
            },
            UITheme.Button {
                text = "我知道了", variant = "gold", width = "100%", height = 38, fontSize = 13,
                onClick = function()
                    Audio.Play("wb_click")
                    closeAll()
                    if onActionRefresh then onActionRefresh() end
                end,
            },
        },
    }
    function NarrativeModals.PickEventChoice(choiceIdx)
        Audio.Play("wb_click")
        local res = GameEngine.ResolveEventChoice(choiceIdx)
        if res then
            setVis(evRefs.choiceBox, false)
            setVis(evRefs.resultBox, true)
            evRefs.resTitle:SetText("【" .. (res.choiceLabel or "已选") .. "】处理完成")
            evRefs.resOutcome:SetText(res.outcome or "")
            local bTxt = (res.badges and #res.badges > 0) and table.concat(res.badges, " · ") or "事件影响已生效"
            evRefs.resBadges:SetText(bTxt)
            if onActionRefresh then onActionRefresh() end
        end
        return res
    end
    local choiceBtns = {}
    for i = 1, 3 do
        choiceBtns[i] = UITheme.Button {
            text = "选项", width = "100%", height = 36, fontSize = 13.5,
            variant = (i == 1) and "gold" or ((i == 2) and "cyan" or "slate"),
            onClick = function()
                NarrativeModals.PickEventChoice(i)
            end,
        }
        evRefs.choices[i] = choiceBtns[i]
    end
    evRefs.choiceBox = UI.Column { width = "100%", gap = 6, children = choiceBtns }
    local evOv, evTitle = makeShell("event", "突发事件", "92%", nil, {
        UI.Row {
            width = "100%", height = 122, flexShrink = 0, gap = 8, alignItems = "stretch",
            children = {
                evRefs.portrait,
                UI.Panel {
                    flexGrow = 1, flexBasis = 0, height = "100%", padding = 4, flexDirection = "column",
                    borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = {
                        UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { evRefs.body } },
                    },
                },
            },
        },
        evRefs.choiceBox,
        evRefs.resultBox,
    }, nil, true)
    setVis(evRefs.resultBox, false)
    evRefs.title = evTitle
    built[#built + 1] = evOv

    -- B. 分币种 7日汇价走势与出金弹窗
    mktRefs.tabs = {}
    local tabMeta = {
        { key = "gold",    label = "无色金币" },
        { key = "raid",    label = "八宝摸金币" },
        { key = "private", label = "贪玩元宝" },
    }
    local tabBtns = {}
    for idx, tm in ipairs(tabMeta) do
        local tb = UITheme.Button {
            text = tm.label, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0,
            height = 30, fontSize = 11, paddingHorizontal = 3,
            onClick = function()
                Audio.Play("wb_click")
                curMarketKey = tm.key
                NarrativeModals.RefreshMarket()
            end,
        }
        mktRefs.tabs[idx] = { key = tm.key, label = tm.label, btn = tb }
        tabBtns[idx] = tb
    end

    mktRefs.rateBanner = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    mktRefs.chart = MarketChart { width = "100%", height = 118 }
    mktRefs.info = UI.Label { text = "", fontSize = 12, color = UITheme.C.textSub, lineHeight = 1.35, width = "100%", whiteSpace = "normal" }
    mktRefs.btnPlat = UITheme.Button {
        text = "易金阁挂单(安全)", width = "100%", height = 34, fontSize = 12.5, variant = "cyan",
        onClick = function()
            if GameEngine.SellGold("plat", curMarketKey) then closeAll(); if onActionRefresh then onActionRefresh() end end
        end,
    }
    mktRefs.btnAfter = UITheme.Button {
        text = "阿彪·先货后款", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12, variant = "gold",
        onClick = function()
            if GameEngine.SellGold("offline_after", curMarketKey) then closeAll(); if onActionRefresh then onActionRefresh() end end
        end,
    }
    mktRefs.btnFirst = UITheme.Button {
        text = "阿彪·先款后货", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12, variant = "magenta",
        onClick = function()
            if GameEngine.SellGold("offline_first", curMarketKey) then closeAll(); if onActionRefresh then onActionRefresh() end end
        end,
    }
    mktRefs.btnAll = UITheme.Button {
        text = "一键阿彪清全部币", width = "100%", height = 32, fontSize = 12, variant = "green",
        onClick = function()
            if GameEngine.SellGold("offline_after", "all") then closeAll(); if onActionRefresh then onActionRefresh() end end
        end,
    }
    mktRefs.btnBuy5 = UITheme.Button {
        text = "抄底买5万", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, variant = "cyan",
        onClick = function()
            if Market.BuyCurrency(GameEngine.state, curMarketKey, 5) then
                NarrativeModals.RefreshMarket()
                if onActionRefresh then onActionRefresh() end
            end
        end,
    }
    mktRefs.btnBuy10 = UITheme.Button {
        text = "抄底买10万", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, variant = "gold",
        onClick = function()
            if Market.BuyCurrency(GameEngine.state, curMarketKey, 10) then
                NarrativeModals.RefreshMarket()
                if onActionRefresh then onActionRefresh() end
            end
        end,
    }
    built[#built + 1] = makeShell("market", "游戏币汇价与炒汇出金", "92%", 552, {
        UI.Row { width = "100%", height = 30, gap = 4, paddingHorizontal = 1, children = tabBtns },
        mktRefs.rateBanner,
        mktRefs.chart,
        UI.Panel {
            width = "100%", height = 108, padding = 4, flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { mktRefs.info } },
            },
        },
        UI.Row { width = "100%", height = 30, gap = 6, children = { mktRefs.btnBuy5, mktRefs.btnBuy10 } },
        UI.Column {
            width = "100%", gap = 5,
            children = {
                mktRefs.btnPlat,
                UI.Row { width = "100%", gap = 6, children = { mktRefs.btnAfter, mktRefs.btnFirst } },
                mktRefs.btnAll,
            },
        },
    }, nil, false)

    -- B2. 23:00 包夜提醒（紧凑可关闭、苏晚晴大立绘、清晰双按钮）
    local function dismissNightAsk()
        Audio.Play("wb_click")
        closeAll()
        GameEngine.AnswerNight(false)
        if onActionRefresh then onActionRefresh() end
    end
    nightRefs.desc = UI.Label {
        text = "", fontSize = 12.5, color = UITheme.C.text, lineHeight = 1.4, width = "100%", whiteSpace = "normal",
    }
    nightRefs.seatNote = UI.Label {
        text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "normal",
    }
    nightRefs.btnNo = UITheme.Button {
        text = "暂不包夜(按小时)", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 12.5,
        onClick = dismissNightAsk,
    }
    nightRefs.btnYes = UITheme.Button {
        text = "办理包夜 ¥18", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 38, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            closeAll()
            GameEngine.AnswerNight(true)
            if onActionRefresh then onActionRefresh() end
        end,
    }
    local nightOv = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdropDeep, justifyContent = "center", alignItems = "center",
        zIndex = 63,
        onClick = dismissNightAsk,
        children = {
            UI.Panel {
                width = 340, height = 324, padding = 12, gap = 8,
                flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    UI.Row {
                        width = "100%", height = 32, alignItems = "center", gap = 8,
                        children = {
                            UI.Label { text = "23:00 包夜提醒", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0 },
                            UITheme.Button { text = "×", variant = "slate", accent = "cyan", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0, onClick = dismissNightAsk },
                        },
                    },
                    UI.Row {
                        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 10, alignItems = "stretch",
                        children = {
                            CoverPortrait { src = "Textures/ui_hd/portraits/npc_suwanqing.png", width = 148, height = 196, flexShrink = 0 },
                            UI.Panel {
                                flexGrow = 1, flexBasis = 0, height = "100%", padding = 4, gap = 6,
                                flexDirection = "column", justifyContent = "space-between",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                children = {
                                    UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { nightRefs.desc } },
                                    UI.Panel {
                                        width = "100%", paddingHorizontal = 7, paddingVertical = 6,
                                        borderWidth = 0, backgroundColor = { 16, 28, 48, 220 }, borderRadius = 4,
                                        children = { nightRefs.seatNote },
                                    },
                                },
                            },
                        },
                    },
                    UI.Row { width = "100%", height = 38, gap = 8, children = { nightRefs.btnNo, nightRefs.btnYes } },
                },
            },
        },
    }
    nightOv:SetVisible(false)
    overlays.nightAsk = nightOv
    built[#built + 1] = nightOv

    -- C. Ch3 小工作室管理台
    stuRefs.summary = UI.Label { text = "", fontSize = 12.5, color = UITheme.C.cyan, lineHeight = 1.35, width = "100%", whiteSpace = "normal" }
    stuRefs.workers = {}
    local stuWorkerAvatars = {
        "Textures/ui_hd/portraits/patron_01.png",
        "Textures/ui_hd/portraits/patron_02.png",
        "Textures/ui_hd/portraits/patron_03.png",
        "Textures/ui_hd/portraits/patron_04.png",
    }
    local wRows = {}
    for i = 1, 4 do
        local av = UITheme.HDImage { src = stuWorkerAvatars[i], width = 26, height = 26, flexShrink = 0 }
        local nm = UI.Label { text = "空工位", fontSize = 12, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local st = UI.Label { text = "--", fontSize = 12, color = UITheme.C.gold, whiteSpace = "nowrap" }
        local row = UI.Panel {
            width = "100%", height = 36, paddingHorizontal = 8, flexDirection = "row", alignItems = "center", gap = 8,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "cell" }, av, nm, st },
        }
        stuRefs.workers[i] = { row = row, av = av, nm = nm, st = st }
        wRows[i] = row
    end
    stuRefs.buyPcBtn = UITheme.Button { text = "买二手机¥2200", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12, variant = "gold",
        onClick = function() Studio.BuyPC(GameEngine.state); NarrativeModals.RefreshStudio(); if onActionRefresh then onActionRefresh() end end }
    stuRefs.hireBtn = UITheme.Button { text = "雇挂壁哥¥100/日", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12, variant = "cyan",
        onClick = function() Studio.HireWorker(GameEngine.state); NarrativeModals.RefreshStudio(); if onActionRefresh then onActionRefresh() end end }
    stuRefs.feedBtn = UITheme.Button { text = "请加餐稳士气", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12, variant = "green",
        onClick = function() Studio.FeedWorkers(GameEngine.state); NarrativeModals.RefreshStudio(); if onActionRefresh then onActionRefresh() end end }
    stuRefs.spreadBtn = UITheme.Button { text = "分散号池¥300", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12, variant = "magenta",
        onClick = function() Studio.ToggleSpread(GameEngine.state); NarrativeModals.RefreshStudio(); if onActionRefresh then onActionRefresh() end end }
    built[#built + 1] = makeShell("studio", "城中村小工作室", "92%", 444, {
        UI.Panel {
            width = "100%", height = 80, padding = 4, gap = 8, flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.HDImage { src = "Textures/ui_hd/icons/studio.png", width = 34, height = 34, flexShrink = 0 },
                UI.ScrollView { flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", scrollY = true, children = { stuRefs.summary } },
            },
        },
        UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider },
        UI.Column { width = "100%", gap = 6, children = wRows },
        UI.Row { width = "100%", gap = 8, children = { stuRefs.buyPcBtn, stuRefs.hireBtn } },
        UI.Row { width = "100%", gap = 8, children = { stuRefs.feedBtn, stuRefs.spreadBtn } },
    }, nil, false)

    -- D. Ch4 盘店尽调与谈价台
    pdRefs.summary = UI.Label { text = "", fontSize = 13, color = UITheme.C.text, lineHeight = 1.35, width = "100%", whiteSpace = "normal" }
    pdRefs.invBtns = {}
    local invList = {}
    for i, inv in ipairs(PanDian.INVESTIGATIONS) do
        local b = UITheme.Button {
            text = inv.name, width = "100%", height = 34, fontSize = 12, variant = "slate",
            onClick = function()
                local ok, finding = PanDian.Investigate(GameEngine.state, inv.key)
                if ok and finding then pdRefs.findingText = finding end
                NarrativeModals.RefreshPanDian()
                if onActionRefresh then onActionRefresh() end
            end,
        }
        pdRefs.invBtns[i] = { cfg = inv, btn = b }
        invList[i] = b
    end
    pdRefs.btnInst = UITheme.Button {
        text = "冲30%当管理", flexGrow = 1.2, flexBasis = 0, height = 38, fontSize = 12.5, variant = "gold",
        onClick = function()
            local ok, info = GameEngine.BuyCafeShares(pdRefs.milePct or 11)
            if ok then
                if info and info.enteredPhase2 then
                    closeAll()
                else
                    NarrativeModals.RefreshPanDian()
                end
                if onActionRefresh then onActionRefresh() end
            end
        end,
    }
    pdRefs.btnFull = UITheme.Button {
        text = "认购 +1%", flexGrow = 0.9, flexBasis = 0, height = 38, fontSize = 12.5, variant = "cyan",
        onClick = function()
            local ok, info = GameEngine.BuyCafeShares(1)
            if ok then
                if info and info.enteredPhase2 then
                    closeAll()
                else
                    NarrativeModals.RefreshPanDian()
                end
                if onActionRefresh then onActionRefresh() end
            end
        end,
    }
    built[#built + 1] = makeShell("pandian", "网吧尽调与股份认购", "92%", 496, {
        UI.Row {
            width = "100%", height = 116, gap = 8,
            children = {
                CoverPortrait { src = "Textures/ui_hd/portraits/npc_laowang.png", width = 108, height = 116, flexShrink = 0 },
                UI.Panel {
                    flexGrow = 1, flexBasis = 0, height = 116, padding = 4, flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = {
                        UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { pdRefs.summary } },
                    },
                },
            },
        },
        UI.Label { text = "尽调老王的店（发现问题可压价）：", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, width = "100%" },
        UI.Column { width = "100%", gap = 6, children = invList },
    }, { pdRefs.btnFull, pdRefs.btnInst }, false, 68)

    -- E. 二阶段每日营业日报（支持翻看最近 7 天）
    repRefs.body = UI.Label { text = "", fontSize = 13, color = UITheme.C.text, lineHeight = 1.42, width = "100%", whiteSpace = "normal" }
    repRefs.pageLbl = UI.Label {
        text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold,
        width = 110, textAlign = "center", whiteSpace = "nowrap",
    }
    local function repPageBtn(txt, delta)
        return UITheme.Button {
            text = txt, width = 34, height = 28, fontSize = 13, paddingHorizontal = 0,
            onClick = function()
                local hist = GameEngine.state and GameEngine.state.p2 and GameEngine.state.p2.reportHistory or {}
                if #hist == 0 then return end
                repRefs.pageIdx = ((repRefs.pageIdx or #hist) + delta - 1) % #hist + 1
                NarrativeModals.OpenDailyReport(hist[repRefs.pageIdx])
            end,
        }
    end
    built[#built + 1] = makeShell("report", "营业日报", "92%", 420, {
        UI.Row {
            width = "100%", height = 30, alignItems = "center", justifyContent = "center", gap = 6,
            children = {
                repPageBtn("◀", -1), repRefs.pageLbl, repPageBtn("▶", 1),
            },
        },
        UI.Panel {
            width = "100%", flexGrow = 1, flexBasis = 0, padding = 4, flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { repRefs.body } },
            },
        },
    }, {
        UITheme.Button {
            text = "确认收账", variant = "gold", flexGrow = 1, flexBasis = 0, height = 38,
            onClick = function()
                local s = GameEngine.state
                if s and s.phase == 2 and s.p2.stage == "report" then
                    s.p2.stage = "prep"
                    s.p2.minute = 9 * 60
                    State.Bump(s)
                end
                closeAll()
                if onActionRefresh then onActionRefresh() end
            end,
        },
    }, false)

    -- F. 二阶段分区分时定价 + 经营政策弹窗
    prcRefs.rows = {}
    local priceZones = {
        { key = "hall",    name = "大厅机位",   thumb = "Textures/ui_hd/pc/pc_desk_hall.jpg" },
        { key = "esports", name = "电竞高刷区", thumb = "Textures/ui_hd/pc/pc_desk_esports.jpg" },
        { key = "booth",   name = "私密包厢",   thumb = "Textures/ui_hd/pc/pc_desk_booth.jpg" },
    }
    local prcChildren = {}
    for i, pz in ipairs(priceZones) do
        local dayL = UI.Label { text = "¥5", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, width = 34, textAlign = "center" }
        local ngtL = UI.Label { text = "¥6", fontSize = 13, fontWeight = "bold", color = UITheme.C.cyan, width = 34, textAlign = "center" }
        local ovnL = UI.Label { text = "¥20", fontSize = 13, fontWeight = "bold", color = UITheme.C.green, width = 38, textAlign = "center" }
        prcRefs.rows[pz.key] = { dayL = dayL, ngtL = ngtL, ovnL = ovnL }

        local function stepBtn(txt, slot, delta)
            return UITheme.Button {
                text = txt, width = 26, height = 26, fontSize = 12, paddingHorizontal = 0,
                onClick = function()
                    CafeSim.AdjustPrice(GameEngine.state, pz.key, slot, delta)
                    NarrativeModals.RefreshPricing()
                    if onActionRefresh then onActionRefresh() end
                end,
            }
        end

        prcChildren[i] = UI.Panel {
            width = "100%", padding = 8, gap = 6, flexDirection = "column",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Row {
                    width = "100%", gap = 6, alignItems = "center",
                    children = {
                        UITheme.HDImage { src = pz.thumb, width = 32, height = 24, flexShrink = 0 },
                        UI.Label { text = pz.name, fontSize = 13, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexBasis = 0, minWidth = 0 },
                    },
                },
                UI.Row {
                    width = "100%", alignItems = "center", justifyContent = "space-between",
                    children = {
                        UI.Label { text = "白天:", fontSize = 12, color = UITheme.C.textSub },
                        UI.Row { alignItems = "center", gap = 3, children = { stepBtn("-", "day", -1), dayL, stepBtn("+", "day", 1) } },
                        UI.Label { text = "夜晚:", fontSize = 12, color = UITheme.C.textSub },
                        UI.Row { alignItems = "center", gap = 3, children = { stepBtn("-", "night", -1), ngtL, stepBtn("+", "night", 1) } },
                    },
                },
                UI.Row {
                    width = "100%", alignItems = "center", gap = 6,
                    children = {
                        UI.Label { text = "包夜价(23-8点):", fontSize = 12, color = UITheme.C.textSub },
                        stepBtn("-", "overnight", -2), ovnL, stepBtn("+", "overnight", 2),
                    },
                },
            },
        }
    end
    prcRefs.policyLbl = UI.Label { text = "", fontSize = 12, color = UITheme.C.cyan, width = "100%", whiteSpace = "normal" }
    prcChildren[#prcChildren + 1] = prcRefs.policyLbl
    built[#built + 1] = makeShell("pricing", "分区分时定价与政策", "92%", 450, prcChildren, {
        UITheme.Button { text = "完成设置", variant = "gold", flexGrow = 1, flexBasis = 0, height = 38, onClick = function() closeAll() end },
    }, false)

    -- G. 结局 / 二周目弹窗
    endRefs.banner = UITheme.HeroBanner { src = "Textures/ui_hd/pc/scene_boost.png", width = "100%", height = 150, radius = 10, scrim = true, flexShrink = 0 }
    endRefs.badge = UI.Label { text = "", fontSize = 13, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", textAlign = "center" }
    endRefs.body  = UI.Label { text = "", fontSize = 13, color = UITheme.C.text, lineHeight = 1.30, width = "100%", whiteSpace = "normal" }
    local endOv, endTitle = makeShell("ending", "传奇达成", "92%", 528, {
        endRefs.banner,
        endRefs.badge,
        UI.Panel {
            width = "100%", flexGrow = 1, flexBasis = 0, padding = 4, paddingBottom = 8, flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { endRefs.body } },
            },
        },
    }, {
        UITheme.Button {
            text = "无尽经营", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38,
            onClick = function()
                local s = GameEngine.state
                if s then s.ended = false; s.endlessMode = true; State.Bump(s) end
                closeAll()
                if onActionRefresh then onActionRefresh() end
            end,
        },
        UITheme.Button {
            text = "再开一局", variant = "gold", flexGrow = 1.2, flexBasis = 0, height = 38,
            onClick = function()
                closeAll()
                GameEngine.ReturnToTitle()
                if onActionRefresh then onActionRefresh("title") end
            end,
        },
    }, true, 68)
    endRefs.title = endTitle
    built[#built + 1] = endOv

    -- H. 一阶段当日 / 昨日收支总结账单（无滚动条清晰看板）
    sumRefs.tabToday = UITheme.Button {
        text = "今日流水", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 12,
        onClick = function() Audio.Play("wb_click"); curSummaryMode = "today"; NarrativeModals.RefreshP1DailySummary() end,
    }
    sumRefs.tabYest = UITheme.Button {
        text = "昨日总结", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 12,
        onClick = function() Audio.Play("wb_click"); curSummaryMode = "yesterday"; NarrativeModals.RefreshP1DailySummary() end,
    }
    sumRefs.subTitle = UI.Label { text = "", fontSize = 13, color = UITheme.C.cyan, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
    sumRefs.kpiInc = UI.Label { text = "+¥0", fontSize = 16, fontWeight = "bold", color = UITheme.C.green, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    sumRefs.kpiExp = UI.Label { text = "-¥0", fontSize = 16, fontWeight = "bold", color = UITheme.C.red, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    sumRefs.kpiNet = UI.Label { text = "¥0", fontSize = 16, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap" }

    local function kpiCard(titleTxt, valLbl)
        return UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 56, paddingHorizontal = 6, paddingVertical = 6, gap = 2,
            flexDirection = "column", justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Label { text = titleTxt, fontSize = 13, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                valLbl,
            },
        }
    end

    sumRefs.incDetail = UI.Label { text = "", fontSize = 13, color = UITheme.C.text, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }
    sumRefs.expDetail = UI.Label { text = "", fontSize = 13, color = UITheme.C.textSub, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }
    sumRefs.footNote = UI.Label { text = "", fontSize = 13, color = UITheme.C.gold, lineHeight = 1.32, width = "100%", whiteSpace = "normal" }

    sumRefs.btnAdBonus = UITheme.Button {
        text = "当日红包", variant = "cyan", flexGrow = 1.2, flexBasis = 0, height = 38, fontSize = 11.5,
        onClick = function()
            local s = GameEngine.state
            if not s or not s.p1 then return end
            local isToday = (curSummaryMode == "today") or (s.p1.lastDailySummary == nil)
            local snap = isToday and s.p1.dailyLedger or s.p1.lastDailySummary
            local dNum = (snap and snap.day) or (s.day or 1)
            local incTotal = math.floor((snap and snap.income) or 0)
            local ab = State.EnsureAdBuffs(s)
            if ab and (ab.dailyBonusClaimedDay or 0) == dNum then
                State.Toast("第" .. dNum .. "天加班费已领过")
                return
            end
            AdService.ShowRewardAd("daily_bonus", string.format("领第%d天加班费（当日收入50%%）", dNum), function()
                local res = GameEngine.ClaimDailySummaryAdBonus(dNum, incTotal)
                if res and res.ok then
                    NarrativeModals.RefreshP1DailySummary()
                    if sumRefs.footNote then
                        sumRefs.footNote:SetText(string.format("已领今日加班费 50%% · +¥%d 已存随身现金！", res.amount or 15))
                    end
                end
            end)
        end,
    }
    local sumOv, sumTitle = makeShell("p1_summary", "今日收工", "92%", nil, {
        UI.Row { width = "100%", height = 30, gap = 8, children = { sumRefs.tabToday, sumRefs.tabYest } },
        sumRefs.subTitle,
        UI.Row {
            width = "100%", height = 52, gap = 6,
            children = {
                kpiCard("总收入", sumRefs.kpiInc),
                kpiCard("总支出", sumRefs.kpiExp),
                kpiCard("净结余", sumRefs.kpiNet),
            },
        },
        UI.Row {
            width = "100%", flexShrink = 0, gap = 8, alignItems = "stretch",
            children = {
                UI.Panel {
                    flexGrow = 1, flexBasis = 0, minHeight = 84, padding = 9, gap = 4,
                    flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = {
                        UITheme.NineSlice { preset = "cell" },
                        UI.Label { text = "收入明细", fontSize = 13, fontWeight = "bold", color = UITheme.C.green, width = "100%" },
                        sumRefs.incDetail,
                    },
                },
                UI.Panel {
                    flexGrow = 1, flexBasis = 0, minHeight = 84, padding = 9, gap = 4,
                    flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = {
                        UITheme.NineSlice { preset = "cell" },
                        UI.Label { text = "支出明细", fontSize = 13, fontWeight = "bold", color = UITheme.C.red, width = "100%" },
                        sumRefs.expDetail,
                    },
                },
            },
        },
        UI.Panel {
            width = "100%", paddingHorizontal = 4, paddingVertical = 4, gap = 4, flexShrink = 0,
            flexDirection = "column", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider },
                sumRefs.footNote,
            },
        },
    }, {
        sumRefs.btnAdBonus,
        UITheme.Button { text = "合上账本", variant = "gold", flexGrow = 1, flexBasis = 0, height = 38, onClick = function() closeAll() end },
    }, false)
    sumRefs.title = sumTitle
    built[#built + 1] = sumOv

    -- I. 左上角五维状态条交互说明弹窗（严格复刻概念图：纯属性含义解释，无道具罗列）
    local STAT_GUIDE_META = {
        { key = "en", name = "精力", icon = "Textures/ui_hd/icons/stat_en.png",
          desc = "干活体力，过低降速，归零强制休息。" },
        { key = "fu", name = "饱腹", icon = "Textures/ui_hd/icons/stat_fu.png",
          desc = "饥饿程度，过低持续掉健康甚至饿晕。" },
        { key = "mo", name = "心情", icon = "Textures/ui_hd/icons/stat_mo.png",
          desc = "恋爱享搬砖加成，分手后心情定格。" },
        { key = "he", name = "健康", icon = "Textures/ui_hd/icons/stat_he.png",
          desc = "身体底子，过低效率大跌需看病花钱。" },
        { key = "hy", name = "卫生", icon = "Textures/ui_hd/icons/stat_hy.png",
          desc = "整洁度，过低降全效率并易触发卡顿。" },
        { key = "fm", name = "名气", icon = "Textures/ui_hd/icons/stat_fm.png",
          desc = "江湖口碑，越高大单越多且早收小弟。" },
    }
    statRefs.rows = {}
    local statListBody = {}
    for idx, gm in ipairs(STAT_GUIDE_META) do
        local vLbl = UI.Label { text = "68", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
        local maxLbl = UI.Label { text = "/100", fontSize = 11, color = UITheme.C.textDim, whiteSpace = "nowrap" }
        local bar = CycleLedgerWidget.StatGaugeBar {
            statKey = gm.key, value = 0.68, flexGrow = 1, flexBasis = 0, height = 10,
        }
        local dLbl = UI.Label { text = gm.desc, fontSize = 11.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        statRefs.rows[gm.key] = { lbl = vLbl, maxLbl = maxLbl, bar = bar, descLbl = dLbl }
        statListBody[#statListBody + 1] = UI.Row {
            width = "100%", height = 50, gap = 10, alignItems = "center",
            children = {
                UITheme.HDImage { src = gm.icon, width = 36, height = 36, flexShrink = 0 },
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, justifyContent = "center",
                    children = {
                        UI.Row {
                            width = "100%", height = 18, alignItems = "center", gap = 8,
                            children = {
                                UI.Label { text = gm.name, fontSize = 14, fontWeight = "bold", color = UITheme.C.white, width = 32, flexShrink = 0, whiteSpace = "nowrap" },
                                bar,
                                UI.Row {
                                    alignItems = "baseline", flexShrink = 0,
                                    children = { vLbl, maxLbl },
                                },
                            },
                        },
                        dLbl,
                    },
                },
            },
        }
        if idx < #STAT_GUIDE_META then
            statListBody[#statListBody + 1] = UI.Panel { width = "100%", height = 1, backgroundColor = { 110, 148, 206, 48 } }
        end
    end
    statRefs.btnAdFreeze = UITheme.Button {
        text = "5天护体", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 12,
        onClick = function()
            AdService.ShowRewardAd("need_freeze", "连续5天不掉饱腹/心情/卫生", function()
                GameEngine.ActivateNeedFreezeAd()
                NarrativeModals.OpenStatGuide()
            end)
        end,
    }
    built[#built + 1] = makeShell("stat_guide", "状态与名气说明", "92%", nil, statListBody, {
        statRefs.btnAdFreeze,
        UITheme.Button { text = "知道了", variant = "gold", flexGrow = 1, flexBasis = 0, height = 38, onClick = function() closeAll() end },
    }, false)

    -- J. 《农药峡谷》代练结单结果弹窗（成功/失败明晰账目与押金规则）
    ordRefs.icon = UITheme.HDImage { src = "Textures/ui_hd/icons/cover_boost.png", width = 28, height = 28, flexShrink = 0 }
    ordRefs.stamp = UITheme.ResultStamp { kind = "ok", width = 34, height = 34, flexShrink = 0 }
    ordRefs.orderTitle = UI.Label {
        text = "星耀晋级加急单", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.white,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    ordRefs.tierTag = UI.Label {
        text = "现金急单", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    ordRefs.row1Lbl = UI.Label { text = "退还押金", fontSize = 12, color = UITheme.C.textSub, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap" }
    ordRefs.row1Val = UI.Label { text = "+¥30", fontSize = 13, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    ordRefs.row2Lbl = UI.Label { text = "完单佣金", fontSize = 12, color = UITheme.C.textSub, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap" }
    ordRefs.row2Val = UI.Label { text = "+¥62", fontSize = 13, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    ordRefs.row3Lbl = UI.Label { text = "实到现金", fontSize = 13, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap" }
    ordRefs.row3Val = UI.Label { text = "+¥92", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    ordRefs.ruleNote = UI.Label {
        text = "成单率 90% · 押金规则：成退败赔", fontSize = 11, color = UITheme.C.textSub,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    local ordOv, ordTitle = makeShell("order_result", "代练完单成功", "88%", 294, {
        UI.Panel {
            width = "100%", height = 44, paddingHorizontal = 10, gap = 7,
            flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell_sel" },
                ordRefs.icon,
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1, children = { ordRefs.orderTitle, ordRefs.tierTag } },
                ordRefs.stamp,
            },
        },
        UI.Panel {
            width = "100%", flexGrow = 1, flexBasis = 0, paddingHorizontal = 6, paddingVertical = 4, gap = 6,
            flexDirection = "column", justifyContent = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UI.Row { width = "100%", height = 22, paddingHorizontal = 2, alignItems = "center", children = { ordRefs.row1Lbl, ordRefs.row1Val } },
                UI.Row { width = "100%", height = 22, paddingHorizontal = 2, alignItems = "center", children = { ordRefs.row2Lbl, ordRefs.row2Val } },
                UI.Panel { width = "100%", height = 1, backgroundColor = { 88, 120, 178, 110 } },
                UI.Row { width = "100%", height = 24, paddingHorizontal = 2, alignItems = "center", children = { ordRefs.row3Lbl, ordRefs.row3Val } },
            },
        },
        ordRefs.ruleNote,
    }, {
        UITheme.Button {
            text = "知道了", variant = "gold", flexGrow = 1, flexBasis = 0, height = 38,
            onClick = function()
                Audio.Play("wb_click")
                closeAll()
                if onActionRefresh then onActionRefresh() end
            end,
        },
    }, true, 70)
    ordRefs.title = ordTitle
    built[#built + 1] = ordOv

    -- K. 精力归零周期结算 + 极简 3 列 KPI + 急售出金条 + 并排立绘选卡过夜弹窗
    restRefs.title = UI.Label {
        text = "今晚怎么休息", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    restRefs.netLbl = UI.Label {
        text = "净赚 +¥0", fontSize = 12, fontWeight = "normal", color = UITheme.C.gold, whiteSpace = "nowrap",
    }
    local netBadge = UI.Panel {
        height = 26, paddingHorizontal = 10, justifyContent = "center", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "pill" }, restRefs.netLbl },
    }
    restRefs.kpiStrip = RestKpiStrip { width = "100%", height = 50, flexShrink = 0 }
    restRefs.sellInfoLbl = UI.Label {
        text = "仓库暂无可出金", fontSize = 12.5, fontWeight = "normal", color = UITheme.C.text,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    restRefs.sellBtn = UITheme.Button {
        text = "现价出金", width = 94, height = 28, fontSize = 11.5, paddingHorizontal = 6, flexShrink = 0,
        variant = "gold",
        onClick = function()
            local s = GameEngine.state
            if not s then return end
            if Market.SpotSellAll(s) then
                Audio.Play("wb_cash")
                NarrativeModals.OpenRestPrompt()
                if onActionRefresh then onActionRefresh() end
            end
        end,
    }
    local sellBar = UI.Row {
        width = "100%", height = 38, paddingHorizontal = 10, gap = 8, alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = { 22, 32, 56, 185 }, borderRadius = 9,
        children = {
            UITheme.HDImage { src = "Textures/ui_hd/icons/gold.png", width = 20, height = 20, flexShrink = 0 },
            restRefs.sellInfoLbl,
            restRefs.sellBtn,
        },
    }

    restRefs.selectedId = "seat"
    restRefs.hasCoins = false
    restRefs.use4 = false
    restRefs.cardMeta = {}
    restRefs.cards3 = {}
    restRefs.cards4 = {}
    restRefs.confirmBtn = UITheme.Button {
        text = "去休息", width = "100%", height = 42, fontSize = 14, paddingHorizontal = 12,
        variant = "gold",
        onClick = function()
            local sel = restRefs.selectedId or "seat"
            local s = GameEngine.state
            local selMeta = nil
            for _, m in ipairs(restRefs.cardMeta or {}) do
                if m.id == sel then selMeta = m; break end
            end
            if selMeta and selMeta.disabled then
                State.Toast(selMeta.lockHint or (restRefs.hasCoins and "现金不足，先点现价出金" or "现金不足，请选网吧趴着休息"))
                return
            end
            local opt = SleepCfg.Get(sel)
            local dis = s and ((opt.cost or 0) > 0 and (s.cash or 0) < opt.cost)
            if dis then
                State.Toast(restRefs.hasCoins and "现金不足，先点现价出金" or "现金不足，请选网吧趴着休息")
                return
            end
            if GameEngine.RestAndAdvance(sel) then
                local sceneId = State.runtime.lastSleepScene or sel
                State.runtime.lastSleepScene = nil
                closeAll()
                SleepCutsceneOverlay.Play(sceneId, nil, function()
                    if onActionRefresh then onActionRefresh() end
                end)
                if onActionRefresh then onActionRefresh() end
            end
        end,
    }

    local function syncRestConfirmUi()
        local sel = restRefs.selectedId or "seat"
        local activeCards = restRefs.use4 and restRefs.cards4 or restRefs.cards3
        for i = 1, #restRefs.cardMeta do
            local meta = restRefs.cardMeta[i]
            local card = activeCards[i]
            if meta and card then
                meta.selected = (meta.id == sel)
                card:SetCardData(meta)
                if meta.selected and restRefs.confirmBtn then
                    if meta.id == "lily" then
                        restRefs.confirmBtn:SetLabel("陪莉莉休息·免费")
                        restRefs.confirmBtn:SetVariant("light_pink")
                    elseif meta.id == "home" and meta.isLilyHome then
                        restRefs.confirmBtn:SetLabel("陪莉莉休息·免费")
                        restRefs.confirmBtn:SetVariant("light_pink")
                    else
                        local shortAction = (meta.id == "hotel" and "住酒店")
                            or (meta.id == "hostel" and "住青旅")
                            or (meta.id == "home" and "回单间")
                            or "趴睡"
                        restRefs.confirmBtn:SetLabel(string.format("%s·%s", shortAction, meta.price))
                        restRefs.confirmBtn:SetVariant(meta.id == "hotel" and "gold" or (meta.id == "hostel" and "cyan" or "slate"))
                    end
                    restRefs.confirmBtn:SetBtnDisabled(meta.disabled == true)
                end
            end
        end
    end
    restRefs.syncConfirmUi = syncRestConfirmUi

    local function makeRestCard(slotIdx, h)
        return RestChoiceCard {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = h,
            onClick = function()
                local meta = restRefs.cardMeta[slotIdx]
                if not meta then return end
                if meta.disabled then
                    Audio.Play("wb_click")
                    State.Toast(meta.lockHint or (restRefs.hasCoins and "现金不足，先点现价出金" or "现金不足，可选网吧趴着休息"))
                    return
                end
                Audio.Play("wb_click")
                restRefs.selectedId = meta.id
                syncRestConfirmUi()
            end,
        }
    end
    for idx = 1, 3 do
        restRefs.cards3[idx] = makeRestCard(idx, 178)
    end
    for idx = 1, 4 do
        restRefs.cards4[idx] = makeRestCard(idx, 128)
    end
    restRefs.row3 = UI.Row { width = "100%", height = 178, gap = 8, flexShrink = 0, children = restRefs.cards3 }
    restRefs.grid4 = UI.Column {
        width = "100%", height = 264, gap = 8, flexShrink = 0,
        children = {
            UI.Row { width = "100%", height = 128, gap = 8, children = { restRefs.cards4[1], restRefs.cards4[2] } },
            UI.Row { width = "100%", height = 128, gap = 8, children = { restRefs.cards4[3], restRefs.cards4[4] } },
        },
    }
    setVis(restRefs.grid4, false)

    local restCard = UI.Panel {
        width = "92%", maxWidth = 440, padding = 14, gap = 10, flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row {
                width = "100%", height = 30, alignItems = "center", gap = 8,
                children = {
                    UITheme.HDImage { src = "Textures/ui_hd/icons/nav_sleep.png", width = 22, height = 22, flexShrink = 0 },
                    restRefs.title,
                    netBadge,
                },
            },
            restRefs.kpiStrip,
            sellBar,
            restRefs.row3,
            restRefs.grid4,
            restRefs.confirmBtn,
        },
    }
    local restOv = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdropDeep, justifyContent = "center", alignItems = "center",
        zIndex = 70,
        children = { restCard },
    }
    restOv:SetVisible(false)
    overlays.must_rest = restOv
    built[#built + 1] = restOv

    -- L. 首次饱腹低于 20 警示弹窗（精力双倍扣除提示 + 一键去前台）
    if cache and cache.GetResource then
        pcall(function() cache:GetResource("Texture2D", "Textures/ui_hd/icons/stat_fu.png") end)
    end
    built[#built + 1] = makeShell("low_hunger", "肚子饿瘪了", "88%", nil, {
        UI.Column {
            width = "100%", paddingVertical = 4, gap = 8, alignItems = "center",
            children = {
                UITheme.HDImage { src = "Textures/ui_hd/icons/stat_fu.png", width = 96, height = 96, flexShrink = 0 },
                UI.Label {
                    text = "饱腹低于 20，精力双倍扣除！",
                    fontSize = 15, fontWeight = "bold", color = UITheme.C.red,
                    width = "100%", textAlign = "center", whiteSpace = "normal",
                },
                UI.Label {
                    text = "快去前台吃口热饭稳住状态",
                    fontSize = 13.5, fontWeight = "normal", color = UITheme.C.textSub,
                    width = "100%", textAlign = "center", whiteSpace = "normal",
                },
            },
        },
    }, {
        UITheme.Button {
            text = "稍后再说", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38,
            onClick = function() Audio.Play("wb_click"); closeAll() end,
        },
        UITheme.Button {
            text = "去前台", variant = "gold", flexGrow = 1.2, flexBasis = 0, height = 38,
            onClick = function()
                Audio.Play("wb_click")
                closeAll()
                if onActionRefresh then onActionRefresh("reception") end
            end,
        },
    }, false, 68)

    -- M. A3: 离线挂机收益结算弹窗（「离店收益」）
    offlineRefs.subLbl = UI.Label {
        text = "离店挂机收益已为你攒好", fontSize = 13, color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    offlineRefs.amtLbl = UI.Label {
        text = "+¥0", fontSize = 24, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    offlineRefs.noteLbl = UI.Label {
        text = "按离线期间 50% 效率折算", fontSize = 13, color = UITheme.C.textSub,
        width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    built[#built + 1] = makeShell("offline_report", "你不在的时候", "86%", nil, {
        UI.Column {
            width = "100%", paddingVertical = 8, gap = 8, alignItems = "center",
            children = {
                UITheme.HDImage { src = "Textures/ui_hd/icons/cash.png", width = 64, height = 64, flexShrink = 0 },
                offlineRefs.subLbl,
                offlineRefs.amtLbl,
                offlineRefs.noteLbl,
            },
        },
    }, {
        UITheme.Button {
            text = "收下收益", variant = "gold", flexGrow = 1, flexBasis = 0, height = 38,
            onClick = function()
                GameEngine.ClaimOfflineReport()
                closeAll()
                if onActionRefresh then onActionRefresh() end
            end,
        },
    }, false, 72)

    return built
end

function NarrativeModals.OpenEvent(ev)
    if not ev then return end
    closeAll()
    activeKind = "event"
    setVis(evRefs.choiceBox, true)
    setVis(evRefs.resultBox, false)
    evRefs.title:SetText(ev.title or "突发事件")
    evRefs.portrait:SetSource("Textures/" .. (ev.portrait or "ui_hd/portraits/avatar_p1.png"))
    evRefs.body:SetText(ev.body or "")
    local sNow = GameEngine.state
    for i = 1, 3 do
        local ch = ev.choices and ev.choices[i]
        if ch then
            evRefs.choices[i]:SetVisible(true)
            evRefs.choices[i]:SetLabel(ch.label)
            if evRefs.choices[i].SetBtnDisabled then
                local okCond = (not ch.cond) or (sNow ~= nil and ch.cond(sNow) == true)
                local availCash = 0
                if sNow then availCash = (sNow.phase == 2) and State.GetCompanyCash(sNow) or (sNow.cash or 0) end
                local okCost = (not ch.cost or ch.cost <= 0) or (sNow ~= nil and availCash >= ch.cost)
                evRefs.choices[i]:SetBtnDisabled(not (okCond and okCost))
            end
        else
            evRefs.choices[i]:SetVisible(false)
        end
    end
    overlays.event:SetVisible(true)
end

function NarrativeModals.RefreshMarket()
    local s = GameEngine.state
    if not s then return end
    Market.SyncGold(s)
    local meta = Market.GetMeta(curMarketKey)
    local price = Market.GetPrice(s, curMarketKey)
    local trend = Market.GetTrend(s, curMarketKey)
    local hist = Market.GetHistory(s, curMarketKey)
    local bal = Market.GetWallet(s, curMarketKey)
    local val = bal * price
    local totalAllVal, totalAllWan = Market.CalcValue(s, "all")

    for _, t in ipairs(mktRefs.tabs or {}) do
        local isSel = (t.key == curMarketKey)
        local tp = Market.GetPrice(s, t.key)
        t.btn:SetLabel(string.format("%s %.2f", Market.GetMeta(t.key).short, tp))
        t.btn:SetVariant(isSel and "gold" or "slate")
    end

    local bestK, bestP = Market.GetBestCurrency(s)
    local bestTag = (bestK == curMarketKey) and "【今日最高汇价】" or ("今日最肥：" .. Market.GetCurrencyName(bestK) .. string.format(" ¥%.2f/万", bestP))
    local heat = Market.GetGameHeatSummary(s, meta.gameKey)
    mktRefs.rateBanner:SetText(string.format("%s · ¥%.2f/万（%s）· %s", meta.name, price, trend, bestTag))
    mktRefs.chart:SetHistory(hist)

    local rate, scam, firstOk = Market.AbiaoStats(s)
    local avg = Market.GetAvgCost(s, curMarketKey)
    local avgStr = (avg > 0 and bal > 0.05) and string.format(" | 持仓均价 ¥%.2f/万", avg) or ""
    local txt = string.format(
        "%s %.1f万(¥%.1f%s) · 全仓 %.1f万(¥%.1f) | %s\n易金阁 -8%%(次日) | 先货+%.0f%%(风险%.1f%%) | 先款%s(信誉%d)",
        meta.name, bal, val, avgStr,
        totalAllWan, totalAllVal,
        (heat and heat.detailText) or "平稳",
        (rate - 1) * 100, scam * 100,
        firstOk and ("¥" .. string.format("%.1f", val * 1.05)) or "未锁",
        math.floor(s.npcs.abiao.trust or 10)
    )
    mktRefs.info:SetText(txt)
    if mktRefs.btnBuy5 then
        local c5 = math.max(1, math.floor(5 * price + 0.5))
        mktRefs.btnBuy5:SetLabel("买5万 ¥" .. c5)
        mktRefs.btnBuy5:SetBtnDisabled((s.cash or 0) < c5)
    end
    if mktRefs.btnBuy10 then
        local c10 = math.max(1, math.floor(10 * price + 0.5))
        mktRefs.btnBuy10:SetLabel("买10万 ¥" .. c10)
        mktRefs.btnBuy10:SetBtnDisabled((s.cash or 0) < c10)
    end

    local emptyCur = bal < 0.5
    local emptyAll = totalAllWan < 0.5
    mktRefs.btnPlat:SetLabel(string.format("易金阁出%s（¥%.1f）", meta.short, val * 0.92))
    mktRefs.btnAfter:SetLabel(string.format("阿彪先货（¥%.1f）", val * rate))
    mktRefs.btnFirst:SetLabel(firstOk and string.format("阿彪先款（¥%.1f）", val * 1.05) or "先款(需信誉30)")
    mktRefs.btnPlat:SetBtnDisabled(emptyCur or (s.p1.phoneLostDays or 0) > 0)
    mktRefs.btnAfter:SetBtnDisabled(emptyCur)
    mktRefs.btnFirst:SetBtnDisabled(emptyCur or not firstOk)
    mktRefs.btnAll:SetLabel(emptyAll and "暂无可卖游戏币" or string.format("一键阿彪全卖（共%.1f万 · 约¥%.1f）", totalAllWan, totalAllVal * rate))
    mktRefs.btnAll:SetBtnDisabled(emptyAll)
end

function NarrativeModals.OpenMarket(focusKey)
    local s = GameEngine.state
    if not s then return end
    closeAll()
    activeKind = "market"
    Market.SyncGold(s)
    if focusKey and Games.CURRENCY_META[focusKey] then
        curMarketKey = focusKey
    else
        -- 优先聚焦玩家当前持有最多的币种，否则默认显示今日汇价最高币种
        local maxKey, maxBal = nil, 0.49
        for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
            local b = Market.GetWallet(s, k)
            if b > maxBal then maxKey, maxBal = k, b end
        end
        if maxKey then
            curMarketKey = maxKey
        else
            local bestK = Market.GetBestCurrency(s)
            curMarketKey = bestK or "gold"
        end
    end
    NarrativeModals.RefreshMarket()
    overlays.market:SetVisible(true)
end

function NarrativeModals.OpenNightAsk()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    closeAll()
    activeKind = "nightAsk"
    local seat = Seats.Get(s.p1.seat)
    local cost = Needs.GetNightCost(s, seat)
    local cardBal = s.p1.cardBalance or 0
    local cash = s.cash or 0
    local canPay = (cardBal >= cost) or (cash >= cost)
    nightRefs.desc:SetText("「23点了，包夜到明早 8 点免时费！」")
    nightRefs.seatNote:SetText(string.format("%s · 包夜 ¥%d（卡¥%d/现¥%d）", seat.name, cost, math.floor(cardBal), math.floor(cash)))
    nightRefs.btnYes:SetLabel(canPay and ("办理包夜 ¥" .. cost) or ("余额不足 ¥" .. cost))
    nightRefs.btnYes:SetBtnDisabled(not canPay)
    nightRefs.btnYes:SetDisabledHint(string.format("卡内与现金均不足 ¥%d，可先出金或充卡", cost))
    overlays.nightAsk:SetVisible(true)
end

function NarrativeModals.RefreshStudio()
    local s = GameEngine.state
    if not s then return end
    local st = s.studio
    local r = st.lastReport
    local rTxt = r and string.format("昨日结算：毛产¥%d - 工资¥%d - 水电¥%d = 净¥%d（%s）",
        math.floor(r.gross or 0), math.floor(r.wages or 0), math.floor(r.utility or 0), math.floor(r.net or 0), r.note)
        or "配机招人后每日零点自动发薪结算"
    stuRefs.summary:SetText(string.format("二手主机：%d / %d 台  |  雇员：%d 人  |  分散号池：%s\n%s",
        math.floor(st.pcs or 0), Studio.MAX_PCS, #st.workers, st.spreadAccounts and "已开启(防封)" or "未开启", rTxt))
    for i = 1, 4 do
        local w = st.workers[i]
        local row = stuRefs.workers[i]
        if w then
            row.nm:SetText(w.name .. " (忠" .. math.floor(w.loyalty or 0) .. ")")
            row.st:SetText(string.format("精力%d · 心情%d", math.floor(w.energy or 0), math.floor(w.mood or 0)))
        else
            row.nm:SetText(i <= st.pcs and "空余工位（可招人）" or "未装机器")
            row.st:SetText("--")
        end
    end
    stuRefs.spreadBtn:SetLabel(st.spreadAccounts and "分散号池(已开)" or "分散号池¥300")
end

function NarrativeModals.OpenStudio()
    local CrewModal = require("ui/CrewModal")
    CrewModal.Open("studio")
end

function NarrativeModals.RefreshPanDian()
    local s = GameEngine.state
    if not s then return end
    PanDian.RecomputeTerms(s)
    local pd = s.pandian
    local extra = pdRefs.findingText and ("\n线索：" .. pdRefs.findingText) or ""
    local allBonus = pd.allCluesDone and " · 四线索再减4万" or ""
    local sharePct = pd.sharePct or 0
    local role = PanDian.GetRoleInfo(s)
    local pricePer = pd.pricePerShare or math.floor((pd.negotiatedPrice or 1000000) * 0.60 / 100)
    local askVal = pd.askPrice or pd.negotiatedPrice or 1000000
    local negVal = pd.negotiatedPrice or askVal
    local valLine = (negVal < askVal)
        and string.format("参考估值%s | 谈后%s | 1%%老股%s%s", UITheme.FormatCash(askVal), UITheme.FormatCash(negVal), UITheme.FormatCash(pricePer), allBonus)
        or string.format("参考估值%s | 1%%老股%s%s", UITheme.FormatCash(askVal), UITheme.FormatCash(pricePer), allBonus)
    pdRefs.summary:SetText(string.format(
        "%s\n%s · 老王信任%d · 个人现金%s%s",
        valLine, role.label, math.floor(s.npcs.laowang.trust or 15), UITheme.FormatCash(s.cash or 0), extra
    ))
    for _, item in ipairs(pdRefs.invBtns) do
        local done = pd.investigated[item.cfg.key]
        item.btn:SetLabel(done and ("✓ " .. item.cfg.name .. "（已压价）") or (item.cfg.name .. (item.cfg.cost > 0 and (" ¥" .. item.cfg.cost) or " (免费)")))
        item.btn:SetBtnDisabled(done)
    end
    local avail = math.max(0, 100 - sharePct)
    if avail <= 0 then
        pdRefs.btnFull:SetLabel("已满股")
        pdRefs.btnFull:SetBtnDisabled(true)
        pdRefs.btnInst:SetLabel("100%独资老板")
        pdRefs.btnInst:SetBtnDisabled(true)
    else
        pdRefs.btnFull:SetLabel("认购+1% " .. UITheme.FormatCash(pricePer))
        pdRefs.btnFull:SetBtnDisabled((s.cash or 0) < pricePer)
        local targetPct, prefix = 100, "全收"
        if sharePct < PanDian.MANAGER_SHARE_MIN then
            targetPct, prefix = PanDian.MANAGER_SHARE_MIN, "冲30%管理"
        elseif sharePct < PanDian.BOSS_SHARE_MIN then
            targetPct, prefix = PanDian.BOSS_SHARE_MIN, "升51%老板"
        end
        local needPct = math.max(1, targetPct - sharePct)
        pdRefs.milePct = needPct
        pdRefs.btnInst:SetLabel(string.format("%s(%s)", prefix, UITheme.FormatCash(needPct * pricePer)))
        pdRefs.btnInst:SetBtnDisabled(false)
    end
end

function NarrativeModals.OpenPanDian()
    closeAll()
    activeKind = "pandian"
    pdRefs.findingText = nil
    NarrativeModals.RefreshPanDian()
    overlays.pandian:SetVisible(true)
end

function NarrativeModals.OpenDailyReport(rep)
    local s = GameEngine.state
    if not s then return end
    rep = rep or s.p2.daily.lastReport
    if not rep then
        State.Toast("今日尚未打烊，营业结束后自动生成日报")
        return
    end
    closeAll()
    activeKind = "report"

    -- 页码：在历史里定位当前这份日报；无参打开时停在最新一天
    local hist = s.p2.reportHistory or {}
    local idx = 0
    for i, r in ipairs(hist) do
        if r == rep then idx = i; break end
    end
    if idx == 0 then idx = #hist end
    if #hist == 0 then idx = 1 end
    repRefs.pageIdx = idx
    if repRefs.pageLbl then
        repRefs.pageLbl:SetText(#hist > 0 and string.format("第 %d 天（%d/%d）", rep.cafeDay or 1, idx, #hist)
            or string.format("第 %d 天", rep.cafeDay or 1))
    end

    local divLine = ((rep.dividendPaid or 0) > 0)
        and string.format("分红 +¥%d", rep.dividendPaid)
        or string.format("距分红 %d 天", rep.dividendDaysLeft or 5)
    if rep.managerPay then divLine = "绩效 +¥" .. rep.managerPay .. "  |  " .. divLine end
    local extLine = ""
    if (rep.extIncome or 0) > 0 then
        extLine = string.format("营业外入账：+¥%d（赛事/赞助等，不计入营业额）\n", rep.extIncome)
    end
    local txt = string.format(
        "%s\n" ..
        "机位收入：+¥%d  |  水吧收入：+¥%d\n" ..
        "其他/扩张收入：+¥%d  |  会员充值预收：¥%d\n" ..
        "%s" ..
        "运营成本：-¥%d（含老王股权分成 ¥%d）\n" ..
        "今日净留存：%s¥%d\n" ..
        "%s\n" ..
        "当前持股：%d%%  |  %s\n" ..
        "接待客流：%d 人  |  未入座：%d 人\n" ..
        "会员余额（负债）：¥%d  |  公账：¥%d\n" ..
        "个人现金：¥%d  |  店铺星级：%.2f★（%+.2f★）",
        rep.rushNote or string.format("【第 %d 天营业结算】", rep.cafeDay or 1), rep.revSeat, rep.revBar, rep.revOther, rep.revRecharge,
        extLine,
        rep.totalCost, rep.ownerCut or 0, rep.netProfit >= 0 and "+" or "", rep.netProfit,
        rep.regularNote or "--------------------------",
        rep.sharePct or (s.pandian and s.pandian.sharePct) or 100, divLine,
        rep.guests, rep.walkedAway, rep.memberLiability, math.floor(State.GetCompanyCash(s)), math.floor(s.cash or 0), rep.rep, rep.repDelta or 0
    )
    repRefs.body:SetText(txt)
    overlays.report:SetVisible(true)
end

function NarrativeModals.RefreshPricing()
    local s = GameEngine.state
    if not s then return end
    for k, row in pairs(prcRefs.rows) do
        local p = s.p2.prices[k]
        row.dayL:SetText("¥" .. p.day)
        row.ngtL:SetText("¥" .. p.night)
        row.ovnL:SetText("¥" .. p.overnight)
    end
    local p2 = s.p2
    local tags = {}
    if p2.policyBrickFriendly then tags[#tags + 1] = "搬砖党之家(稳流)" end
    if p2.policyAbiaoDesk then tags[#tags + 1] = "阿彪收金点(+¥350/日)" end
    if p2.xiaoliuManager then tags[#tags + 1] = "小刘店长(实名核验)" end
    prcRefs.policyLbl:SetText("一阶段遗产政策：" .. (#tags > 0 and table.concat(tags, " · ") or "常规直营模式"))
end

function NarrativeModals.OpenPricing()
    closeAll()
    activeKind = "pricing"
    NarrativeModals.RefreshPricing()
    overlays.pricing:SetVisible(true)
end

function NarrativeModals.OpenEnding(ending)
    if not ending then return end
    closeAll()
    activeKind = "ending"
    local s = GameEngine.state
    endRefs.title:SetText(UITheme.Utf8Trunc(ending.title or "传奇达成", 6))
    endRefs.badge:SetText(ending.badge or "")
    local epilogue = s and NpcStories.BuildEpilogue(s) or ""
    local epText = (epilogue or ""):gsub("^\n+", "")
    local statsLine = string.format("总历时 %d天 · 个人资产 %s · 公司余额 %s · 口碑 %.2f★",
        s and s.day or 1, UITheme.FormatCash(State.TotalAssets(s)), UITheme.FormatCash(State.GetCompanyCash(s)), s and s.p2 and s.p2.reputation or 3.0)
    local parts = { ending.desc or "", ending.subtitle or "" }
    if epText ~= "" then parts[#parts + 1] = epText end
    parts[#parts + 1] = statsLine
    endRefs.body:SetText(table.concat(parts, "\n"))
    overlays.ending:SetVisible(true)
end

function NarrativeModals.RefreshP1DailySummary()
    local s = GameEngine.state
    if not s or not s.p1 then return end
    State.EnsureDailyLedger(s)
    local isToday = (curSummaryMode == "today") or (s.p1.lastDailySummary == nil)
    if not isToday and not s.p1.lastDailySummary then isToday = true end

    local snap = isToday and s.p1.dailyLedger or s.p1.lastDailySummary
    local hasYest = (s.p1.lastDailySummary ~= nil)

    sumRefs.tabToday:SetVariant(isToday and "gold" or "slate")
    sumRefs.tabYest:SetVariant((not isToday) and "gold" or "slate")
    sumRefs.tabYest:SetBtnDisabled(not hasYest)
    sumRefs.tabYest:SetLabel(hasYest and string.format("第%d天", s.p1.lastDailySummary.day or 1) or "昨日账单")

    local dNum = (snap and snap.day) or (s.day or 1)
    local incTotal = math.floor((snap and snap.income) or 0)
    local expTotal = math.floor((snap and snap.expense) or 0)
    local netVal = incTotal - expTotal
    local bestSingle = math.floor((snap and snap.bestSingle) or 0)

    local isNewRecord = (snap and snap.isNewRecord == true)
    if not isToday and incTotal > 0 and incTotal > (s.p1.bestDayIncome or 0) then
        s.p1.bestDayIncome = incTotal
        isNewRecord = true
    end
    if isNewRecord and not isToday then
        Audio.Play("wb_bigdrop")
    elseif incTotal > 0 and incTotal >= (s.p1.bestDayIncome or 0) and (s.p1.bestDayIncome or 0) > 0 then
        isNewRecord = true
    end

    local recordTag = isNewRecord and "★新纪录 · " or ""
    sumRefs.title:SetText(isToday and "实时账本" or "今日收工")
    sumRefs.subTitle:SetText(recordTag .. (isToday and string.format("第%d天 开局至今流水", dNum) or string.format("第%d天 00:00~24:00 汇总", dNum)))
    sumAnim = { active = true, t = 0, dur = 0.80, inc = incTotal, exp = expTotal, net = netVal }
    sumRefs.kpiInc:SetText("+¥0")
    sumRefs.kpiExp:SetText("-¥0")
    sumRefs.kpiNet:SetText("¥0")
    sumRefs.kpiNet:SetFontColor(netVal >= 0 and UITheme.C.gold or UITheme.C.red)

    local incMap = (snap and snap.inc) or {}
    local expMap = (snap and snap.exp) or {}
    local incRows = {
        { label = "出金变现",   val = math.floor((incMap.sell or 0) + 0.5) },
        { label = "梦幻东游",   val = math.floor((incMap.account or 0) + 0.5) },
        { label = "农药峡谷",   val = math.floor((incMap.boost or 0) + 0.5) },
        { label = "暖心连麦",   val = math.floor((incMap.companion or 0) + 0.5) },
        { label = "日结零工",   val = math.floor((incMap.job or 0) + 0.5) },
        { label = "应急周转金",   val = math.floor((incMap.loan or 0) + 0.5) },
        { label = "工作室/分红", val = math.floor(((incMap.studio or 0) + (incMap.dividend or 0) + (incMap.other or 0)) + 0.5) },
    }
    local incLines = {}
    for _, r in ipairs(incRows) do
        if r.val > 0 then
            incLines[#incLines + 1] = string.format("%s：+¥%d", r.label, r.val)
        end
    end
    sumRefs.incDetail:SetText(#incLines > 0 and table.concat(incLines, "\n") or "今日暂无现金收入")

    local expRows = {
        { label = "充上网卡",     val = math.floor((expMap.card or 0) + 0.5) },
        { label = "水吧吃喝",     val = math.floor((expMap.food or 0) + 0.5) },
        { label = "晚间休息",     val = math.floor((expMap.sleep or 0) + 0.5) },
        { label = "入股/没收/房租", val = math.floor((expMap.invest or 0) + 0.5) },
        { label = "淘外设",       val = math.floor((expMap.gear or 0) + 0.5) },
        { label = "机位网费",     val = math.floor((expMap.seat or 0) + 0.5) },
        { label = "请客/诊所等",  val = math.floor(((expMap.social or 0) + (expMap.studio or 0) + (expMap.other or 0)) + 0.5) },
    }
    local expLines = {}
    for _, r in ipairs(expRows) do
        if r.val > 0 then
            expLines[#expLines + 1] = string.format("%s：-¥%d", r.label, r.val)
        end
    end
    local heldDep = isToday and State.GetHeldDeposits(s) or 0
    if heldDep > 0 then
        expLines[#expLines + 1] = string.format("押金在途：¥%d(暂扣)", heldDep)
    end
    sumRefs.expDetail:SetText(#expLines > 0 and table.concat(expLines, "\n") or "今日暂无现金支出")

    local gMap = (snap and snap.gold) or {}
    local bigReds = (snap and snap.bigReds) or 0
    local coinParts = {}
    if (gMap.gold or 0) >= 0.05 then coinParts[#coinParts + 1] = string.format("无色币%.1f万", gMap.gold) end
    if (gMap.raid or 0) >= 0.05 then coinParts[#coinParts + 1] = string.format("摸金币%.1f万", gMap.raid) end
    if (gMap.private or 0) >= 0.05 then coinParts[#coinParts + 1] = string.format("元宝%.1f万", gMap.private) end
    if bigReds > 0 then coinParts[#coinParts + 1] = string.format("大红%d次", bigReds) end
    local cardSpent = (snap and snap.cardSpent) or 0
    if cardSpent >= 0.5 then coinParts[#coinParts + 1] = string.format("扣卡¥%.1f", cardSpent) end
    local deltaPart = ""
    if isToday and s.p1.lastDailySummary and (s.p1.lastDailySummary.income or 0) > 0 then
        local yInc = s.p1.lastDailySummary.income
        local diffPct = math.floor((incTotal - yInc) * 100 / yInc + 0.5)
        deltaPart = string.format("较昨日 %s%d%% · ", diffPct >= 0 and "+" or "", diffPct)
    elseif not isToday and (s.p1.bestDayIncome or 0) > 0 then
        deltaPart = string.format("历史最佳 ¥%d · ", math.floor(s.p1.bestDayIncome or 0))
    end
    local bestPart = bestSingle > 0 and string.format("最高一笔 ¥%d", bestSingle) or "暂未有高额单笔"
    local line1 = (#coinParts > 0) and ("产出: " .. table.concat(coinParts, " · ")) or "暂无打币或扣卡"
    local cashShow = isToday and (s.cash or 0) or (snap.cashEnd or s.cash or 0)
    local cardShow = isToday and (s.p1.cardBalance or 0) or (snap.cardEnd or s.p1.cardBalance or 0)
    sumRefs.footNote:SetText(string.format(
        "%s%s\n%s · 现¥%.0f 卡¥%.0f",
        deltaPart, bestPart, line1, cashShow, cardShow
    ))
    local ab = State.EnsureAdBuffs(s)
    if sumRefs.btnAdBonus and ab then
        local claimed = ((ab.dailyBonusClaimedDay or 0) == dNum)
        sumRefs.btnAdBonus:SetBtnDisabled(claimed)
        sumRefs.btnAdBonus:SetVariant(claimed and "slate" or "cyan")
        sumRefs.btnAdBonus:SetLabel(claimed and ("已领 +¥" .. (ab.dailyBonusLastAmt or 0)) or "当日红包")
    end
end

function NarrativeModals.OpenP1DailySummary(showToday)
    local s = GameEngine.state
    if not s or not s.p1 then return end
    closeAll()
    activeKind = "p1_summary"
    curSummaryMode = (showToday or not s.p1.lastDailySummary) and "today" or "yesterday"
    NarrativeModals.RefreshP1DailySummary()
    overlays.p1_summary:SetVisible(true)
end

function NarrativeModals.OpenStatGuide()
    local s = GameEngine.state
    if not s or not s.p1 then return end
    closeAll()
    activeKind = "stat_guide"
    local st = s.p1.st or {}
    for k, row in pairs(statRefs.rows or {}) do
        local raw = (k == "fm") and State.GetFame(s) or (st[k] or 0)
        local v = math.max(0, math.min(100, math.floor(raw + 0.5)))
        if k == "mo" and Needs.IsMoodFrozen(s) then
            if row.lbl then
                row.lbl:SetText("定格")
                row.lbl:SetFontColor(UITheme.C.textDim)
            end
            if row.maxLbl then row.maxLbl:SetVisible(false) end
            if row.descLbl then row.descLbl:SetText("已定格（无惩罚），企聊复合后重新生效。") end
        else
            if row.maxLbl then row.maxLbl:SetVisible(true) end
            if row.lbl then
                if k == "mo" then
                    local pct = math.max(0, math.floor((Needs.GetMoodBonusMul(s) - 1.0) * 100 + 0.5))
                    row.lbl:SetText(tostring(v))
                    row.lbl:SetFontColor(pct >= 25 and UITheme.C.neonPink or (v < 50 and UITheme.C.amber or UITheme.C.green))
                    if row.descLbl then row.descLbl:SetText(string.format("恋爱加成：搬砖+%d%%（最高+45%%）。", pct)) end
                elseif k == "fm" then
                    row.lbl:SetText(tostring(v))
                    row.lbl:SetFontColor(v >= 60 and UITheme.C.gold or UITheme.C.cyan)
                elseif v < 25 then
                    row.lbl:SetText(tostring(v))
                    row.lbl:SetFontColor(UITheme.C.red)
                elseif v < 50 then
                    row.lbl:SetText(tostring(v))
                    row.lbl:SetFontColor(UITheme.C.amber)
                else
                    row.lbl:SetText(tostring(v))
                    row.lbl:SetFontColor(UITheme.C.green)
                end
            end
        end
        if row.bar and row.bar.SetValue then
            row.bar:SetValue(v / 100)
        end
    end
    local ab = State.EnsureAdBuffs(s)
    if statRefs.btnAdFreeze and ab then
        local fDays = ab.needFreezeDays or 0
        statRefs.btnAdFreeze:SetBtnDisabled(fDays > 0)
        statRefs.btnAdFreeze:SetVariant(fDays > 0 and "slate" or "cyan")
        statRefs.btnAdFreeze:SetLabel(fDays > 0 and ("护体剩" .. fDays .. "天") or "5天护体")
    end
    overlays.stat_guide:SetVisible(true)
end

function NarrativeModals.OpenOrderResult(res)
    if not res then return end
    closeAll()
    activeKind = "order_result"
    local isWin = (res.win == true)
    local dep = math.floor(res.deposit or 30)
    local rew = math.floor(res.reward or 0)
    local tot = math.floor(res.totalReturned or (isWin and (dep + rew) or 0))
    local tierTag = (res.tier == "gamble") and "包赔硬单" or ((res.tier == "whale") and "大老板单" or "现金急单")

    ordRefs.title:SetText(isWin and "代练完单成功" or "代练冲分失败")
    ordRefs.title:SetFontColor(isWin and UITheme.C.gold or UITheme.C.red)
    if ordRefs.stamp then ordRefs.stamp:SetKind(isWin and "ok" or "warn") end
    ordRefs.orderTitle:SetText(res.title or "农药峡谷急单")
    ordRefs.tierTag:SetText(res.seriesDay and ("三日约 " .. res.seriesDay .. "/3") or tierTag)
    ordRefs.tierTag:SetFontColor(isWin and UITheme.C.gold or UITheme.C.red)

    if isWin then
        local bonus = res.seriesBonus or 0
        ordRefs.row1Lbl:SetText(bonus > 0 and "完约尾款" or "退还押金")
        ordRefs.row1Val:SetText("+¥" .. tostring(bonus > 0 and bonus or dep))
        ordRefs.row1Val:SetFontColor(UITheme.C.cyan)
        ordRefs.row2Lbl:SetText("完单佣金")
        ordRefs.row2Val:SetText("+¥" .. tostring(rew))
        ordRefs.row2Val:SetFontColor(UITheme.C.green)
        ordRefs.row3Lbl:SetText("实到现金")
        ordRefs.row3Val:SetText("+¥" .. tostring(tot))
        ordRefs.row3Val:SetFontColor(UITheme.C.gold)
    else
        ordRefs.row1Lbl:SetText("押金赔付（不退）")
        ordRefs.row1Val:SetText("-¥" .. tostring(dep))
        ordRefs.row1Val:SetFontColor(UITheme.C.red)
        ordRefs.row2Lbl:SetText("本单佣金")
        ordRefs.row2Val:SetText("¥0")
        ordRefs.row2Val:SetFontColor(UITheme.C.textDim)
        ordRefs.row3Lbl:SetText("本单净损")
        ordRefs.row3Val:SetText("-¥" .. tostring(dep))
        ordRefs.row3Val:SetFontColor(UITheme.C.red)
    end
    ordRefs.ruleNote:SetText(string.format("成单率 %d%% · %s", math.floor(res.winPct or 85), res.note or "押金成退败赔"))
    overlays.order_result:SetVisible(true)
end

function NarrativeModals.OpenRestPrompt()
    local s = GameEngine.state
    if not s or not s.p1 then return end
    closeAll()
    activeKind = "must_rest"
    local p1 = s.p1
    local snap = p1.lastCycleSummary or p1.dailyLedger or {}
    local incTotal = math.floor(snap.income or 0)
    local expTotal = math.floor(snap.expense or 0)
    local net = incTotal - expTotal
    local cashNow = s.cash or 0

    restRefs.title:SetText("今晚怎么休息")
    restRefs.netLbl:SetText(string.format("%s %s¥%d", net >= 0 and "净赚" or "净亏", net >= 0 and "+" or "-", math.abs(net)))
    restRefs.netLbl:SetFontColor(net >= 0 and UITheme.C.gold or UITheme.C.red)

    if restRefs.kpiStrip and restRefs.kpiStrip.SetData then
        restRefs.kpiStrip:SetData(incTotal, expTotal, cashNow)
    end

    local spotNet, spotWan = Market.CalcSpotSellAll(s)
    local hasCoins = (spotWan or 0) >= 0.5 and (spotNet or 0) > 0
    restRefs.hasCoins = hasCoins
    if restRefs.sellInfoLbl then
        if hasCoins then
            restRefs.sellInfoLbl:SetText(string.format("仓库可出金 ¥%d", math.floor(spotNet + 0.5)))
            restRefs.sellInfoLbl:SetFontColor(UITheme.C.text)
        else
            restRefs.sellInfoLbl:SetText("仓库暂无可出金存货")
            restRefs.sellInfoLbl:SetFontColor(UITheme.C.textDim)
        end
    end
    if restRefs.sellBtn then
        setVis(restRefs.sellBtn, hasCoins)
    end

    local slot1Opt = p1.hasHome and SleepCfg.Get("home") or SleepCfg.Get("seat")
    local slot2Opt = SleepCfg.Get("hostel")
    local slot3Opt = SleepCfg.Get("hotel")
    local lilyOpt  = SleepCfg.Get("lily")
    local gf = Girlfriend.Ensure(s)
    local dating = (gf ~= nil and not gf.brokenUp)

    local function buildMeta(opt, imgPath, shortTitle, tagTxt, accentCol)
        local cost = opt.cost or 0
        local isFree = cost <= 0
        local dis = (cost > 0 and cashNow < cost)
        return {
            id = opt.id,
            img = imgPath,
            title = shortTitle,
            price = isFree and "免费" or ("¥" .. tostring(cost)),
            isFree = isFree,
            tag = tagTxt,
            lockTag = "现金不足",
            badge = "",
            disabled = dis,
            selected = false,
            accent = accentCol,
        }
    end

    if p1.hasHome then
        local homeCard = dating
            and buildMeta(slot1Opt, "Textures/ui_hd/lily/cg_sleep.jpg", "回单间休息", "7h·情+2·心+18", { 244, 122, 174 })
            or  buildMeta(slot1Opt, "Textures/ui_hd/sleep/sleep_home_night.jpg", "租房单间", "7h·卫生满", { 112, 224, 175 })
        if dating then
            homeCard.badge = "双人"
            homeCard.isLilyHome = true
        end
        restRefs.cardMeta = {
            homeCard,
            buildMeta(slot2Opt, "Textures/ui_hd/sleep/sleep_hostel_night.jpg", "青旅床位", "5h·卫生+40", { 96, 205, 255 }),
            buildMeta(slot3Opt, "Textures/ui_hd/sleep/sleep_hotel_night.jpg", "快捷酒店", "5h·吃饱卫生满", { 248, 202, 92 }),
        }
    elseif dating then
        local okL, lockTagL, lockHintL = Girlfriend.CanSleepTogether(s)
        local costL = lilyOpt.cost or 0
        local lilyCard = buildMeta(lilyOpt, "Textures/ui_hd/lily/cg_sleep.jpg", "陪莉莉休息", "10h·情+3·心+16", { 244, 122, 174 })
        lilyCard.disabled = (not okL) or (cashNow < costL)
        lilyCard.lockTag = (not okL) and (lockTagL or "未解锁") or "现金不足"
        lilyCard.lockHint = (not okL) and lockHintL or (hasCoins and "现金不足，先点现价出金" or "现金不足，可选网吧趴着休息")
        lilyCard.badge = "甜蜜"
        restRefs.cardMeta = {
            buildMeta(slot1Opt, "Textures/ui_hd/sleep/sleep_seat_night.jpg", "网吧趴着休息", "6h回满", { 145, 175, 215 }),
            lilyCard,
            buildMeta(slot2Opt, "Textures/ui_hd/sleep/sleep_hostel_night.jpg", "青旅床位", "5h·卫生+40", { 96, 205, 255 }),
            buildMeta(slot3Opt, "Textures/ui_hd/sleep/sleep_hotel_night.jpg", "快捷酒店", "5h·吃饱卫生满", { 248, 202, 92 }),
        }
    else
        restRefs.cardMeta = {
            buildMeta(slot1Opt, "Textures/ui_hd/sleep/sleep_seat_night.jpg", "网吧趴着休息", "6h回满", { 145, 175, 215 }),
            buildMeta(slot2Opt, "Textures/ui_hd/sleep/sleep_hostel_night.jpg", "青旅床位", "5h·卫生+40", { 96, 205, 255 }),
            buildMeta(slot3Opt, "Textures/ui_hd/sleep/sleep_hotel_night.jpg", "快捷酒店", "5h·吃饱卫生满", { 248, 202, 92 }),
        }
    end

    restRefs.use4 = (#restRefs.cardMeta == 4)
    setVis(restRefs.row3, not restRefs.use4)
    setVis(restRefs.grid4, restRefs.use4)

    -- 默认自动选中（已租单间 > 莉莉解锁 > 酒店 > 青旅 > 趴睡）
    local cardById = {}
    for _, m in ipairs(restRefs.cardMeta) do cardById[m.id] = m end
    if p1.hasHome then
        restRefs.selectedId = "home"
    elseif cardById.lily and not cardById.lily.disabled then
        restRefs.selectedId = "lily"
    elseif cardById.hotel and not cardById.hotel.disabled then
        restRefs.selectedId = "hotel"
    elseif cardById.hostel and not cardById.hostel.disabled then
        restRefs.selectedId = "hostel"
    else
        restRefs.selectedId = "seat"
    end
    if restRefs.syncConfirmUi then restRefs.syncConfirmUi() end

    overlays.must_rest:SetVisible(true)
end

function NarrativeModals.OpenLowHungerAlert()
    closeAll()
    activeKind = "low_hunger"
    if overlays.low_hunger then overlays.low_hunger:SetVisible(true) end
end

function NarrativeModals.OpenOfflineReport(rep)
    if not rep then return end
    closeAll()
    activeKind = "offline_report"
    if offlineRefs.subLbl then
        offlineRefs.subLbl:SetText(string.format("离店 %.1f 小时期间团队持续搬砖", rep.hours or 0))
    end
    if offlineRefs.amtLbl then
        offlineRefs.amtLbl:SetText(string.format("+¥%d", math.floor(rep.amount or 0)))
    end
    if offlineRefs.noteLbl then
        offlineRefs.noteLbl:SetText(rep.note or "按离线期间 50% 挂机效率折算")
    end
    if overlays.offline_report then overlays.offline_report:SetVisible(true) end
end

function NarrativeModals.Update(dt)
    if activeKind == "p1_summary" and sumAnim.active then
        local cdt = math.min(math.max(dt or 0, 0), 0.05)
        sumAnim.t = math.min(sumAnim.dur, sumAnim.t + cdt)
        local p = (sumAnim.dur > 0) and (sumAnim.t / sumAnim.dur) or 1
        local e = 1 - (1 - p) * (1 - p)
        local incNow = math.floor(sumAnim.inc * e + 0.5)
        local expNow = math.floor(sumAnim.exp * e + 0.5)
        local netNow = math.floor(sumAnim.net * e + 0.5)
        if sumRefs.kpiInc then sumRefs.kpiInc:SetText(string.format("+¥%d", incNow)) end
        if sumRefs.kpiExp then sumRefs.kpiExp:SetText(string.format("-¥%d", expNow)) end
        if sumRefs.kpiNet then
            sumRefs.kpiNet:SetText((netNow >= 0 and "+" or "") .. string.format("¥%d", netNow))
        end
        if p >= 1 then sumAnim.active = false end
    end
end

function NarrativeModals.Close()
    closeAll()
end

function NarrativeModals.IsOpen()
    return activeKind ~= nil
end

return NarrativeModals
