-- ============================================================================
-- PcDesktopModal: 全屏沉浸式网吧机位桌 + 单层统一柔光玻璃主屏 + 破框实体配件
--   * 全百分比响应式锁定设计比例（width="95%"，彻底杜绝窄预览窗口被物理像素压窄裁切）
--   * 全屏底层 PcDeskBackdrop（无外边框贴图割裂，自带深夜网吧散景光晕与底部RGB机械键盘）
--   * 单层统一玻璃主屏（liveView 与 desktopView 严格等高 442px，0 像素跳变）
--   * 桌边破框实体带接触阴影与柔隐过渡：金币堆温暖背光、苏晚晴破框肖像
-- ============================================================================
local UI = require("urhox-libs/UI")
local Games = require("config/Games")
local Seats = require("config/Seats")
local Npcs = require("config/Npcs")
local Clock = require("core/Clock")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
local Market = require("phase1/Market")
local Browser = require("phase1/Browser")
local PrivateBoss = require("phase1/PrivateBoss")
local Crew = require("phase1/Crew")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local PcDesktopModal = {}

local abs = math.abs
local sin = math.sin
local cos = math.cos
local floor = math.floor
local max = math.max
local min = math.min
local pi = math.pi

local SCENE_TEX = {
    gold      = "Textures/ui_hd/pc/scene_gold.png",
    raid      = "Textures/ui_hd/pc/scene_raid.png",
    boost     = "Textures/ui_hd/pc/scene_boost.png",
    companion = "Textures/ui_hd/pc/scene_companion.png",
    private   = "Textures/ui_hd/pc/scene_private.png",
    account   = "Textures/ui_hd/pc/scene_account.png",
}

local DESK_BG_TEX = "Textures/ui_hd/pc/pc_shell_bg.png"
local COIN_TEX    = "Textures/ui_hd/pc/pc_coin_pile.png"
local SQ_BUST_TEX = "Textures/ui_hd/pc/pc_suwanqing_bust.png"

local function additiveBegin(nvg)
    if nvgGlobalCompositeOperation and NVG_LIGHTER then
        nvgGlobalCompositeOperation(nvg, NVG_LIGHTER)
    end
end

local function additiveEnd(nvg)
    if nvgGlobalCompositeOperation then
        nvgGlobalCompositeOperation(nvg, NVG_SOURCE_OVER or 0)
    end
end

-- ============================================================================
-- 1. 全屏底层网吧机位桌氛围底图（100% 铺满，无矩形画框切边，自带中心暗角护眼）
-- ============================================================================
local PcDeskBackdrop = UI.Widget:Extend("PcDeskBackdrop")
function PcDeskBackdrop:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function PcDeskBackdrop:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, l.h)
    nvgFillColor(nvg, nvgRGBA(7, 10, 22, 255))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, DESK_BG_TEX, l.x, l.y, l.w, l.h, 1.0, "cover")
    -- 上中柔和暗角增强顶部状态栏与主玻璃面板可读性，同时保留底部 RGB 机械键盘全亮
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, l.h * 0.78)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + l.h * 0.78,
        nvgRGBA(6, 10, 22, 132), nvgRGBA(6, 10, 22, 18)))
    nvgFill(nvg)
    nvgRestore(nvg)
end

-- ============================================================================
-- 2. 单层统一主屏幕磨砂玻璃外框（青紫极细冷光边 + 顶部玻璃高光 + 柔阴影）
-- ============================================================================
local UnifiedGlassFrame = UI.Widget:Extend("PcUnifiedGlassFrame")
function UnifiedGlassFrame:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function UnifiedGlassFrame:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 14

    -- 外侧极柔和环境投影
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 3, y - 2, w + 6, h + 7, r + 3)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, r, 16,
        nvgRGBA(4, 8, 20, 175), nvgRGBA(4, 8, 20, 0)))
    nvgFill(nvg)

    -- 主半透暗夜玻璃机身
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(14, 21, 40, 210), nvgRGBA(7, 11, 24, 232)))
    nvgFill(nvg)

    -- 顶部柔和微冷青玻璃反光
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, y + 1.0)
    nvgLineTo(nvg, x + w - r, y + 1.0)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, nvgRGBA(165, 228, 255, 115))
    nvgStroke(nvg)

    -- 统一青→紫霓虹细边框（绝不嵌套双框）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.15)
    nvgStrokePaint(nvg, nvgLinearGradient(nvg, x, y, x + w, y + h,
        nvgRGBA(78, 212, 255, 150), nvgRGBA(175, 92, 255, 130)))
    nvgStroke(nvg)
end

-- ============================================================================
-- 3. 内层柔边玻璃子卡片 / 药丸 / 按钮底色
-- ============================================================================
local SoftGlassBox = UI.Widget:Extend("PcSoftGlassBox")
function SoftGlassBox:Init(props)
    props = props or {}
    local tone = props.tone or "slate"
    props.tone = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._tone = tone
    self._selected = false
end
function SoftGlassBox:SetTone(tone, sel)
    if tone then self._tone = tone end
    if sel ~= nil then self._selected = sel end
end
function SoftGlassBox:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = (self._tone == "pill") and (h * 0.5) or 9

    local topCol = nvgRGBA(20, 30, 56, 178)
    local botCol = nvgRGBA(11, 17, 34, 206)
    local rimCol = nvgRGBA(120, 178, 255, 48)
    local rimW = 1.0

    if self._tone == "hero" then
        topCol = nvgRGBA(28, 36, 62, 195)
        botCol = nvgRGBA(14, 19, 36, 222)
        rimCol = nvgRGBA(255, 210, 115, 88)
    elseif self._tone == "pill" then
        topCol = nvgRGBA(16, 26, 48, 208)
        botCol = nvgRGBA(10, 16, 32, 228)
        rimCol = nvgRGBA(98, 196, 255, 76)
    elseif self._tone == "btn_blue" then
        topCol = nvgRGBA(36, 62, 108, 212)
        botCol = nvgRGBA(18, 32, 60, 232)
        rimCol = nvgRGBA(115, 198, 255, 105)
    elseif self._tone == "btn_teal" then
        topCol = nvgRGBA(24, 68, 86, 212)
        botCol = nvgRGBA(13, 38, 52, 232)
        rimCol = nvgRGBA(92, 232, 218, 98)
    elseif self._tone == "btn_red" then
        topCol = nvgRGBA(88, 28, 40, 210)
        botCol = nvgRGBA(48, 14, 24, 232)
        rimCol = nvgRGBA(252, 106, 122, 112)
    elseif self._selected then
        topCol = nvgRGBA(36, 54, 88, 216)
        botCol = nvgRGBA(18, 28, 52, 234)
        rimCol = nvgRGBA(255, 208, 92, 225)
        rimW = 1.4
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h, topCol, botCol))
    nvgFill(nvg)

    -- 产出 hero 卡片左侧金币堆温暖辐射光晕
    if self._tone == "hero" then
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, x + 44, y + h * 0.5, 42)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, x + 44, y + h * 0.5, 6, 42,
            nvgRGBA(255, 196, 64, 78), nvgRGBA(255, 175, 40, 0)))
        nvgFill(nvg)
        additiveEnd(nvg)
    end

    if self._tone ~= "pill" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + r, y + 0.9)
        nvgLineTo(nvg, x + w - r, y + 0.9)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(240, 248, 255, self._selected and 85 or 38))
        nvgStroke(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, rimW)
    nvgStrokeColor(nvg, rimCol)
    nvgStroke(nvg)
end

-- ============================================================================
-- 4. 鎏金主视觉双层泛光按钮（「去出金 »」 / 「▶ 启动游戏」）
-- ============================================================================
local GoldGlowBtnBg = UI.Widget:Extend("PcGoldGlowBtnBg")
function GoldGlowBtnBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._disabled = false
end
function GoldGlowBtnBg:SetDisabled(dis)
    self._disabled = not not dis
end
function GoldGlowBtnBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 10

    if not self._disabled then
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 6, y - 5, w + 12, h + 10, r + 5)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x - 1, y - 1, w + 2, h + 2, r + 1, 10,
            nvgRGBA(255, 198, 56, 85), nvgRGBA(255, 170, 30, 0)))
        nvgFill(nvg)
        additiveEnd(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    if self._disabled then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(44, 52, 72, 224), nvgRGBA(26, 32, 46, 240)))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(255, 232, 128, 255), nvgRGBA(228, 152, 28, 255)))
    end
    nvgFill(nvg)

    if not self._disabled then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 1.5, w - 4, h * 0.44, r - 2)
        nvgFillColor(nvg, nvgRGBA(255, 252, 232, 92))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, r)
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, self._disabled and nvgRGBA(120, 140, 175, 95) or nvgRGBA(255, 246, 192, 245))
    nvgStroke(nvg)
end

-- ============================================================================
-- 5. 多开实机缩略图窗签背景
-- ============================================================================
local ThumbTabBg = UI.Widget:Extend("PcThumbTabBg")
function ThumbTabBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._tex = SCENE_TEX.gold
    self._sel = false
    self._prog = 0
end
function ThumbTabBg:SetState(tex, sel, prog)
    self._tex = tex or SCENE_TEX.gold
    self._sel = not not sel
    self._prog = math.max(0, math.min(1, prog or 0))
end
function ThumbTabBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 7

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(12, 18, 34, 235))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, self._tex, x + 1, y + 1, w - 2, h - 2, self._sel and 0.98 or 0.64, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - 22, w, 22)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h - 22, x, y + h,
        nvgRGBA(8, 12, 24, 0), nvgRGBA(8, 12, 24, 235)))
    nvgFill(nvg)
    if self._prog > 0.005 then
        local pw = math.max(3, (w - 4) * self._prog)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + h - 4, pw, 2.5, 1.2)
        nvgFillColor(nvg, self._sel and nvgRGBA(255, 214, 92, 245) or nvgRGBA(72, 236, 188, 225))
        nvgFill(nvg)
    end
    nvgRestore(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.7, y + 0.7, w - 1.4, h - 1.4, r)
    nvgStrokeWidth(nvg, self._sel and 1.6 or 1.0)
    nvgStrokeColor(nvg, self._sel and nvgRGBA(255, 212, 92, 245) or nvgRGBA(120, 175, 245, 78))
    nvgStroke(nvg)
end

-- 周期/交单进度条控件
local CycleBar = UI.Widget:Extend("PcCycleBar")
function CycleBar:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._ratio = 0
    self._col = { 72, 226, 208 }
end
function CycleBar:SetProgress(r, col)
    self._ratio = math.max(0, math.min(1, r or 0))
    if col then self._col = col end
end
function CycleBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 2 then return end
    local rad = l.h * 0.5
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, rad)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + l.h,
        nvgRGBA(10, 16, 34, 228), nvgRGBA(18, 28, 54, 228)))
    nvgFill(nvg)
    local fw = l.w * self._ratio
    if fw >= 1.5 then
        local c = self._col
        local dw = math.min(l.w, math.max(l.h, fw))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, dw, l.h, rad)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + dw, l.y,
            nvgRGBA(math.floor(c[1] * 0.55), math.floor(c[2] * 0.55), math.floor(c[3] * 0.65), 255),
            nvgRGBA(c[1], c[2], c[3], 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x + 1, l.y + 0.8, math.max(0, dw - 2), l.h * 0.42, rad)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 76))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, rad)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(88, 154, 232, 165))
    nvgStroke(nvg)
end

-- ============================================================================
-- 6. 破框透明实体控件（支持底部椭圆桌面投影 shadow 与底部柔隐 bottomFade）
-- ============================================================================
local PropArtWidget = UI.Widget:Extend("PcPropArtWidget")
function PropArtWidget:Init(props)
    props = props or {}
    local src = props.src or ""
    local sh = props.shadow == true
    local fade = props.bottomFade == true
    props.src = nil
    props.shadow = nil
    props.bottomFade = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self._src = src
    self._alpha = 1.0
    self._shadow = sh
    self._bottomFade = fade
end
function PropArtWidget:SetSource(src, alpha)
    self._src = src or ""
    if alpha then self._alpha = alpha end
end
function PropArtWidget:Render(nvg)
    if not self._src or self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    if self._shadow then
        nvgBeginPath(nvg)
        nvgEllipse(nvg, l.x + l.w * 0.5, l.y + l.h - 2, l.w * 0.44, 5.5)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, l.x + l.w * 0.5, l.y + l.h - 2, 2, l.w * 0.44,
            nvgRGBA(2, 4, 12, 188), nvgRGBA(2, 4, 12, 0)))
        nvgFill(nvg)
    end
    UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, self._alpha, "contain")
    if self._bottomFade then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y + l.h - 10, l.w, 10)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y + l.h - 10, l.x, l.y + l.h,
            nvgRGBA(18, 32, 60, 0), nvgRGBA(18, 32, 60, 165)))
        nvgFill(nvg)
    end
end

-- ============================================================================
-- 7. 极简矢量图标（目录 / QQ / 音乐 / 战绩 / 挂机屏幕 / 电源）
-- ============================================================================
local PcMiniIcon = UI.Widget:Extend("PcMiniIcon")
function PcMiniIcon:Init(props)
    props = props or {}
    local kind = props.kind or "folder"
    props.kind = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._kind = kind
end
function PcMiniIcon:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local cx, cy = x + w * 0.5, y + h * 0.5
    local k = self._kind
    if k == "folder" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + w * 0.12, y + h * 0.16, w * 0.34, h * 0.16, 1.5)
        nvgRoundedRect(nvg, x + w * 0.10, y + h * 0.28, w * 0.80, h * 0.56, 2.5)
        nvgFillColor(nvg, nvgRGBA(248, 198, 72, 245))
        nvgFill(nvg)
    elseif k == "qq" then
        nvgBeginPath(nvg)
        nvgEllipse(nvg, cx, cy + h * 0.06, w * 0.28, h * 0.34)
        nvgFillColor(nvg, nvgRGBA(26, 36, 58, 250))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgEllipse(nvg, cx, cy + h * 0.10, w * 0.18, h * 0.22)
        nvgFillColor(nvg, nvgRGBA(242, 248, 255, 245))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - w * 0.25, cy - h * 0.06, w * 0.50, h * 0.10, 2)
        nvgFillColor(nvg, nvgRGBA(235, 58, 72, 250))
        nvgFill(nvg)
    elseif k == "bgm" then
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, min(w, h) * 0.38)
        nvgFillColor(nvg, nvgRGBA(36, 178, 118, 240))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, min(w, h) * 0.13)
        nvgFillColor(nvg, nvgRGBA(225, 255, 240, 245))
        nvgFill(nvg)
    elseif k == "log" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 2, w - 4, h - 4, 2)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(130, 212, 255, 225))
        nvgStroke(nvg)
        for i = 1, 3 do
            local ly = y + 4.5 + (i - 1) * 3
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, x + 4.5, ly)
            nvgLineTo(nvg, x + w - (i == 3 and 7 or 4.5), ly)
            nvgStroke(nvg)
        end
    elseif k == "monitor" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 1.5, y + 2, w - 3, h - 6, 2)
        nvgStrokeWidth(nvg, 1.3)
        nvgStrokeColor(nvg, nvgRGBA(110, 236, 226, 245))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - 3, y + h - 2)
        nvgLineTo(nvg, cx + 3, y + h - 2)
        nvgStroke(nvg)
    elseif k == "power" then
        local r = min(w, h) * 0.36
        nvgBeginPath(nvg)
        nvgArc(nvg, cx, cy + 0.5, r, -0.9, pi + 0.9, NVG_CW or 2)
        nvgStrokeWidth(nvg, 1.5)
        nvgStrokeColor(nvg, nvgRGBA(255, 112, 128, 245))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy - r - 1)
        nvgLineTo(nvg, cx, cy + 1)
        nvgStroke(nvg)
    end
end

-- ============================================================================
-- 8. 桌面图标选框底色（含快捷方式小箭头）
-- ============================================================================
local DesktopIconBg = UI.Widget:Extend("DesktopIconBg")
function DesktopIconBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._selected = false
    self._running = false
    self._src = ""
end
function DesktopIconBg:SetStateFlags(sel, run, locked, src)
    self._selected = not not sel
    self._running = not not run
    if src then self._src = UITheme.ResolvePath(src) end
end
function DesktopIconBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local pad = 2
    local rx, ry, rw, rh = x + pad, y + pad, w - pad * 2, h - pad * 2
    local r = 9

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx, ry, rw, rh, r)
    nvgIntersectScissor(nvg, rx, ry, rw, rh)
    if self._src ~= "" then
        UITheme.DrawImageFit(nvg, self._src, rx, ry, rw, rh, 1.0, "cover")
    else
        nvgFillColor(nvg, nvgRGBA(20, 28, 48, 240))
        nvgFill(nvg)
    end
    nvgRestore(nvg)

    -- 圆角选中/运行态金属边框
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx + 0.6, ry + 0.6, rw - 1.2, rh - 1.2, r)
    if self._selected then
        nvgStrokeWidth(nvg, 2.2)
        nvgStrokeColor(nvg, nvgRGBA(255, 214, 96, 250))
    elseif self._running then
        nvgStrokeWidth(nvg, 1.8)
        nvgStrokeColor(nvg, nvgRGBA(88, 244, 172, 240))
    else
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(120, 175, 245, 130))
    end
    nvgStroke(nvg)
end

-- 黑屏待机刷卡开机画面底板（微弱CRT扫描线+右上电源呼吸灯+居中蓝金光晕）
local BootBlackMonitorBg = UI.Widget:Extend("BootBlackMonitorBg")
function BootBlackMonitorBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function BootBlackMonitorBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 12 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 10
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(6, 9, 16, 252), nvgRGBA(3, 5, 10, 255)))
    nvgFill(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    nvgBeginPath(nvg)
    nvgCircle(nvg, x + w * 0.5, y + h * 0.44, w * 0.52)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, x + w * 0.5, y + h * 0.44, 10, w * 0.52,
        nvgRGBA(38, 92, 168, 38), nvgRGBA(6, 10, 20, 0)))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 0.7)
    nvgStrokeColor(nvg, nvgRGBA(85, 145, 225, 16))
    for ly = y + 8, y + h - 8, 12 do
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + 6, ly)
        nvgLineTo(nvg, x + w - 6, ly)
        nvgStroke(nvg)
    end
    nvgBeginPath(nvg)
    nvgCircle(nvg, x + w - 16, y + 16, 3.6)
    nvgFillColor(nvg, nvgRGBA(255, 142, 64, 225))
    nvgFill(nvg)
    nvgRestore(nvg)
end

-- ============================================================================
-- 9. NanoVG 实机游戏画面监视器（大图高清晰 + 实时动效叠加，信息移至标题栏更清爽）
-- ============================================================================
local PcGameCanvas = UI.Widget:Extend("PcGameCanvas")
function PcGameCanvas:Init(props)
    props = props or {}
    local getState = props.getState
    props.getState = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self.t = 0
    self.getState = getState
end
function PcGameCanvas:Tick(dt)
    self.t = self.t + (dt or 0.016)
end

local function drawSkillHotbar(nvg, x, y, w, h, t)
    local barW = 152
    local bx0 = x + (w - barW) * 0.5
    local by0 = y + h - 25

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx0 - 4, by0 - 2, barW + 8, 21, 5)
    nvgFillColor(nvg, nvgRGBA(8, 12, 24, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(120, 175, 245, 95))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, bx0 - 16, by0 + 8.5, 7.5)
    nvgFillColor(nvg, nvgRGBA(215, 42, 62, 235))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, bx0 + barW + 16, by0 + 8.5, 7.5)
    nvgFillColor(nvg, nvgRGBA(32, 135, 245, 235))
    nvgFill(nvg)

    local keys = { "Q", "W", "E", "R", "A", "S" }
    local cols = {
        { 255, 175, 55 }, { 80, 215, 255 }, { 255, 96, 175 },
        { 185, 115, 255 }, { 96, 235, 155 }, { 255, 215, 85 },
    }
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    for i = 1, 6 do
        local sx = bx0 + (i - 1) * 24 + 4
        local col = cols[i]
        local cd = (t * (0.4 + i * 0.13)) % 1.0
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, by0 + 1, 18, 15, 2.5)
        nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 150))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, sx, by0 + 1, 18, 15 * cd)
        nvgFillColor(nvg, nvgRGBA(6, 10, 22, 155))
        nvgFill(nvg)
        nvgFontSize(nvg, 8.5)
        nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        nvgFillColor(nvg, nvgRGBA(248, 252, 255, 240))
        nvgText(nvg, sx + 9, by0 + 8.5, keys[i], nil)
    end
end

local function drawHeroSilhouette(nvg, hx, hy, scale, primaryCol, slashPhase)
    nvgBeginPath(nvg)
    nvgEllipse(nvg, hx, hy + 13 * scale, 12 * scale, 3.8 * scale)
    nvgFillColor(nvg, nvgRGBA(0, 0, 0, 150))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, hx - 4 * scale, hy - 12 * scale)
    nvgLineTo(nvg, hx - 16 * scale, hy + 4 * scale)
    nvgLineTo(nvg, hx - 5 * scale, hy + 5 * scale)
    nvgClosePath(nvg)
    nvgFillColor(nvg, nvgRGBA(220, 48, 65, 225))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, hx - 5.5 * scale, hy - 13 * scale, 11 * scale, 19 * scale, 3)
    nvgFillColor(nvg, nvgRGBA(primaryCol[1], primaryCol[2], primaryCol[3], 245))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, hx, hy - 19 * scale, 5.5 * scale)
    nvgFillColor(nvg, nvgRGBA(245, 224, 204, 250))
    nvgFill(nvg)
    if slashPhase < 0.65 then
        local a1 = -1.0 + slashPhase * 1.45
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgArc(nvg, hx + 9 * scale, hy - 6 * scale, (24 + slashPhase * 14) * scale, a1, a1 + 1.45, NVG_CW or 2)
        nvgStrokeWidth(nvg, 4.5 * scale)
        nvgStrokeColor(nvg, nvgRGBA(255, 195, 68, floor(220 * (1 - slashPhase))))
        nvgStroke(nvg)
        additiveEnd(nvg)
    end
end

local function overlayGoldDungeon(nvg, x, y, w, h, t, s, win)
    local p1 = s and s.p1
    local dual = p1 and p1.dualOpen
    local wm = (win and win.mode) or (p1 and p1.workMode and p1.workMode.gold) or 1
    local tt = t * ((wm == 2) and 1.35 or ((wm == 3) and 1.55 or 1.0))

    for m = 1, 3 do
        local cycle = (tt * 0.55 + m * 0.31) % 1.0
        local mx = x + w * (0.82 - cycle * 0.36)
        local my = y + h * (0.58 + (m - 2) * 0.08) + abs(sin(tt * 6 + m)) * -4
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, mx - 8, my - 11, 16, 18, 4)
        nvgFillColor(nvg, (cycle > 0.62) and nvgRGBA(255, 224, 145, 235) or nvgRGBA(145, 62, 130, 230))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, mx - 10, my - 16, max(2, 20 * (1 - cycle * 0.85)), 3)
        nvgFillColor(nvg, nvgRGBA(255, 76, 86, 245))
        nvgFill(nvg)
    end
    for c = 1, (dual and 2 or 1) do
        drawHeroSilhouette(nvg, x + w * (c == 1 and 0.31 or 0.21) + sin(tt * 4 + c) * 6,
            y + h * (c == 1 and 0.63 or 0.70), c == 1 and 1.05 or 0.92,
            c == 1 and { 62, 175, 245 } or { 245, 185, 64 }, (tt * 2.2 + c * 0.5) % 1.0)
    end
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 13)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    local dmgY = y + h * 0.34 - ((tt * 24) % 16)
    nvgFillColor(nvg, nvgRGBA(255, 200, 62, 245))
    nvgText(nvg, x + w * 0.64, dmgY, "-18427", nil)
    drawSkillHotbar(nvg, x, y, w, h, tt)
end

local function overlayRaidFps(nvg, x, y, w, h, t, s, win)
    local p1 = s and s.p1
    local tier = (win and win.raidTier) or (p1 and p1.raidTier) or 1
    local rx, ry, rr = x + w - 36, y + 36, 22
    nvgBeginPath(nvg)
    nvgCircle(nvg, rx, ry, rr)
    nvgFillColor(nvg, nvgRGBA(8, 28, 20, 200))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, nvgRGBA(90, 240, 160, 185))
    nvgStroke(nvg)
    local ang = (t * 2.6) % (pi * 2)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, rx, ry)
    nvgLineTo(nvg, rx + cos(ang) * rr, ry + sin(ang) * rr)
    nvgStrokeWidth(nvg, 2)
    nvgStrokeColor(nvg, nvgRGBA(96, 255, 175, 235))
    nvgStroke(nvg)

    local cx, cy = x + w * 0.45 + sin(t * 2.0) * 10, y + h * 0.49 + cos(t * 3.1) * 4
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, 13)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(255, 86, 92, 165))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, 2.2)
    nvgFillColor(nvg, nvgRGBA(255, 95, 95, 250))
    nvgFill(nvg)
    additiveEnd(nvg)

    local prog = (t * 0.35) % 1.0
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 12, y + h - 27, 152, 18, 4)
    nvgFillColor(nvg, nvgRGBA(8, 20, 18, 215))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 14, y + h - 14, 148 * prog, 3, 1.5)
    nvgFillColor(nvg, nvgRGBA(255, 206, 72, 235))
    nvgFill(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(165, 248, 195, 240))
    local tNames = { "裸跑刀", "四级半装", "六套满改" }
    nvgText(nvg, x + 16, y + h - 21, "开箱搜刮中 · " .. (tNames[tier] or "裸跑刀"), nil)
end

local function overlayMobaArena(nvg, x, y, w, h, t, s, win)
    local p1 = s and s.p1
    local p1x, p1y = x + w * 0.36 + sin(t * 3.1) * 14, y + h * 0.56 + cos(t * 2.3) * 8
    local p2x, p2y = x + w * 0.68 + cos(t * 2.8) * 10, y + h * 0.36 + sin(t * 2.1) * 8
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, p1x, p1y, 13)
    nvgFillColor(nvg, nvgRGBA(72, 210, 255, 185))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, p2x, p2y, 13)
    nvgFillColor(nvg, nvgRGBA(255, 92, 118, 185))
    nvgFill(nvg)
    additiveEnd(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 11)
    nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_TOP)
    nvgFillColor(nvg, nvgRGBA(255, 224, 110, 245))
    local leftM = floor(((win and win.boostLeft) or (p1 and p1.boostLeft) or 4) * 30)
    nvgText(nvg, x + w - 10, y + 12, string.format("巅峰推塔中 · 剩 %d分交单", leftM), nil)
    drawSkillHotbar(nvg, x, y, w, h, t)
end

local function overlayCompanionVoice(nvg, x, y, w, h, t)
    local totalW = w * 0.78
    local startX = x + (w - totalW) * 0.5
    local bw = totalW / 18 - 2.5
    for i = 1, 18 do
        local bh = 6 + 22 * abs(sin(t * 6.8 + i * 0.52) * cos(t * 2.3 - i * 0.31))
        local bx = startX + (i - 1) * (bw + 2.5)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, y + h * 0.88 - bh, bw, bh, 2)
        nvgFillColor(nvg, (i % 2 == 0) and nvgRGBA(255, 105, 205, 215) or nvgRGBA(80, 225, 255, 215))
        nvgFill(nvg)
    end
end

local function overlayPrivateSabak(nvg, x, y, w, h, t)
    drawHeroSilhouette(nvg, x + w * 0.34, y + h * 0.62, 1.05, { 255, 192, 64 }, (t * 2.5) % 1.0)
    local dmgY = y + h * 0.28 - ((t * 24) % 14)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 14)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(255, 224, 72, 250))
    nvgText(nvg, x + w * 0.68, dmgY, "烈火暴击 99999!", nil)
    drawSkillHotbar(nvg, x, y, w, h, t)
end

local function overlayAccountTeam(nvg, x, y, w, h, t, s, win)
    local p1 = s and s.p1
    local acc = p1 and p1.accounts and p1.accounts[1]
    if win and win.accountId and p1 and p1.accounts then
        for _, cand in ipairs(p1.accounts) do
            if cand.id == win.accountId then acc = cand; break end
        end
    end
    local prog = acc and (acc.progress / max(1, acc.target)) or 0.1
    local bx, by, bw = x + 16, y + h - 22, w - 32
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, by, bw, 8, 4)
    nvgFillColor(nvg, nvgRGBA(10, 16, 28, 225))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx, by, max(8, bw * prog), 8, 4)
    nvgFillColor(nvg, nvgRGBA(96, 240, 160, 245))
    nvgFill(nvg)
end

function PcGameCanvas:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local s = self.getState and self.getState()
    local win = Work.GetActiveWindow(s)
    local act = (win and win.key) or (s and s.p1 and s.p1.activity) or "gold"
    local seatId = (s and s.p1 and s.p1.seat) or "hall"
    local en = (s and s.p1 and s.p1.st and s.p1.st.en) or 80

    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)

    UITheme.DrawImageFit(nvg, SCENE_TEX[act] or SCENE_TEX.gold, l.x, l.y, l.w, l.h, 1.0, "cover")
    if seatId == "hall" then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillColor(nvg, nvgRGBA(255, 196, 108, 12))
        nvgFill(nvg)
    end

    if act == "gold" then overlayGoldDungeon(nvg, l.x, l.y, l.w, l.h, self.t, s, win)
    elseif act == "raid" then overlayRaidFps(nvg, l.x, l.y, l.w, l.h, self.t, s, win)
    elseif act == "boost" then overlayMobaArena(nvg, l.x, l.y, l.w, l.h, self.t, s, win)
    elseif act == "companion" then overlayCompanionVoice(nvg, l.x, l.y, l.w, l.h, self.t)
    elseif act == "private" then overlayPrivateSabak(nvg, l.x, l.y, l.w, l.h, self.t)
    elseif act == "account" then overlayAccountTeam(nvg, l.x, l.y, l.w, l.h, self.t, s, win) end

    if en < 28 then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, l.x + 26, l.y + 20, l.w - 52, l.h - 40, 14, 42,
            nvgRGBA(4, 6, 14, 0), nvgRGBA(4, 6, 14, 140)))
        nvgFill(nvg)
    end

    -- 内框极微柔暗描边融进主屏幕
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, 8)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(120, 185, 255, 62))
    nvgStroke(nvg)

    nvgRestore(nvg)
end

-- ============================================================================
-- Modal 主体状态与全百分比高兼容版面（严格锁定设计宽 95% × 高 576px）
-- ============================================================================
local stateRef = nil
local actionsRef = {}
local overlay_ = nil
local isOpen_ = false
local viewMode_ = "boot"   -- "boot" | "desktop" | "live"
local subView_ = "explorer"   -- "explorer" | "qq"
local selectedKey_ = "gold"
local selectedQqId_ = "teacher"

local bootView_ = nil
local topStrip_ = nil
local bottomRow_ = nil
local liveView_ = nil
local desktopView_ = nil
local liveCanvas_ = nil

local refs = {
    topSeatLbl = nil,
    topCardLbl = nil,
    topCashLbl = nil,
    topEnLbl = nil,
    bootZoneCards = {},
    bootZoneTitleLbl = nil,
    bootPriceBigLbl = nil,
    bootZoneDescLbl = nil,
    bootCardBalLbl = nil,
    bootActionBtn = nil,
    bootActionBg = nil,
    bootActionLbl = nil,
    bootGoRechargeBtn = nil,

    winTabs = {},
    addWinBtn = nil,
    addWinBox = nil,
    addWinLbl = nil,
    folderTabBtn = nil,
    folderTabBox = nil,
    browserTabBtn = nil,
    browserTabDot = nil,

    railGameBtn = nil,
    railQqBtn = nil,
    railQqDot = nil,
    railBrowserBtn = nil,
    railBrowserDot = nil,
    railTiebaBtn = nil,
    railTiebaLbl = nil,
    railTiebaDot = nil,
    cleanTrashBtn = nil,
    explorerWin = nil,
    qqWin = nil,
    qqRows = {},
    qqHeaderLbl = nil,
    qqBodyLbl = nil,
    qqReplyBtns = {},
    gameCells = {},

    deckGameTitle = nil,
    deckRateTag = nil,
    deckSkillLbl = nil,
    modeCards = {},
    selModeDesc = nil,
    practiceName = nil,
    practiceBtn = nil,
    startBtn = nil,
    startBtnBg = nil,
    startBtnIcon = nil,
    startBtnLbl = nil,

    liveClientIcon = nil,
    liveClientTitle = nil,
    liveClockLbl = nil,
    liveSeatCashLbl = nil,
    liveHeroImg = nil,
    liveYieldIcon = nil,
    liveYieldLbl = nil,
    liveEstValLbl = nil,
    liveRateLbl = nil,
    liveEffSubLbl = nil,
    cashOutBtn = nil,
    cashOutBg = nil,
    cashOutLbl = nil,
    liveLogHeadLbl = nil,
    liveEnvBadgeLbl = nil,
    fixLagBtn = nil,
    liveLogLbls = {},
    ambientChatterLbl = nil,

    deckMultiTag = nil,
    featBadge = nil,
    featDesc = nil,
    skillBar = nil,
    skillScalingLbl = nil,

    hideActionLbl = nil,
    stopActionBtn = nil,
    stopActionLbl = nil,
}

local function setVis(w, vis)
    if not w then return end
    w:SetVisible(vis)
    w:SetStyle({ display = vis and "flex" or "none" })
end

local function prewarmPcTextures()
    if not cache or not cache.GetResource then return end
    local paths = { DESK_BG_TEX, COIN_TEX, SQ_BUST_TEX }
    for _, p in pairs(SCENE_TEX) do paths[#paths + 1] = p end
    for _, gk in ipairs(Games.ORDER or {}) do
        local g = Games.Get(gk)
        if g and g.icon then
            paths[#paths + 1] = UITheme.ResolvePath("Textures/" .. g.icon)
        end
    end
    for _, p in ipairs(paths) do
        pcall(function() cache:GetResource("Texture2D", p) end)
    end
end

function PcDesktopModal.Build(getStateFn, actions)
    stateRef = getStateFn
    actionsRef = actions or {}
    prewarmPcTextures()

    -- Layer 1: 机位沉浸顶部状态条 (左上显示 区域·38号机 · 本次时长 · 卡余额)
    refs.topSeatLbl = UI.Label {
        text = "大厅·38号机 00:00", fontSize = 10, fontWeight = "bold", color = UITheme.C.text,
        height = 15, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.topCardLbl = UI.Label {
        text = "卡¥0", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan,
        height = 15, whiteSpace = "nowrap",
    }
    local seatPill = UI.Panel {
        height = 28, paddingHorizontal = 8, gap = 5, flexDirection = "row", alignItems = "center",
        flexShrink = 1, minWidth = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "pill" },
            UI.Panel { width = 6, height = 6, borderRadius = 3, backgroundColor = UITheme.C.green, flexShrink = 0 },
            refs.topSeatLbl,
            refs.topCardLbl,
        },
    }

    refs.topCashLbl = UI.Label {
        text = "¥68", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold,
        height = 15, whiteSpace = "nowrap",
    }
    local cashPill = UI.Panel {
        height = 28, paddingHorizontal = 7, gap = 3, flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "pill" },
            UITheme.HDImage { src = "Textures/ui_hd/icons/cash.png", width = 12, height = 12 },
            refs.topCashLbl,
        },
    }

    refs.topEnLbl = UI.Label {
        text = "68", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan,
        height = 15, whiteSpace = "nowrap",
    }
    local enPill = UI.Panel {
        height = 28, paddingHorizontal = 7, gap = 3, flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "pill" },
            UITheme.VectorIcon { kind = "bolt", width = 11, height = 11, flexShrink = 0 },
            refs.topEnLbl,
        },
    }

    local closeCircleBtn = UI.Panel {
        width = 28, height = 28, flexShrink = 0, justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "pill" },
            UI.Label { text = "×", fontSize = 15, fontWeight = "bold", color = UITheme.C.text },
        },
        onClick = function() Audio.Play("wb_click"); PcDesktopModal.Close() end,
    }

    local topStatusBar = UI.Row {
        width = "95%", height = 34, flexShrink = 0, gap = 4, alignItems = "center", justifyContent = "space-between",
        children = {
            seatPill,
            UI.Row { height = 28, gap = 4, flexShrink = 0, alignItems = "center", children = { cashPill, enPill, closeCircleBtn } },
        },
    }

    -- A. 顶部多开实机缩略图切换条 (height = 56 FIXED)
    local topBarKids = {}
    for wIdx = 1, 4 do
        local thumbBg = ThumbTabBg {}
        local tLbl = UI.Label {
            text = "窗口" .. wIdx, fontSize = 9.5, fontWeight = "bold", color = UITheme.C.white,
            width = "100%", height = 13, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        }
        local yLbl = UI.Label {
            text = "", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.green,
            width = "100%", height = 12, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        }
        local closeTiny = UI.Panel {
            position = "absolute", right = 3, top = 3, width = 14, height = 14,
            justifyContent = "center", alignItems = "center", borderRadius = 7,
            backgroundColor = { 10, 14, 26, 200 },
            children = { UI.Label { text = "×", fontSize = 9, color = UITheme.C.text } },
            onClick = function()
                if actionsRef.onCloseWindow then actionsRef.onCloseWindow(wIdx) end
                local s2 = stateRef and stateRef()
                if not s2 or #(s2.p1.windows or {}) == 0 then viewMode_ = "desktop" end
                PcDesktopModal.Refresh()
            end,
        }
        local tabCard = UI.Panel {
            flexGrow = 1.25, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 54,
            paddingHorizontal = 3, paddingBottom = 3, gap = 0, flexDirection = "column", justifyContent = "flex-end",
            borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
            children = { thumbBg, tLbl, yLbl, closeTiny },
            onClick = function()
                if actionsRef.onSwitchWindow then actionsRef.onSwitchWindow(wIdx) end
                viewMode_ = "live"
                PcDesktopModal.Refresh()
            end,
        }
        refs.winTabs[wIdx] = { panel = tabCard, bg = thumbBg, lbl = tLbl, yieldLbl = yLbl }
        topBarKids[#topBarKids + 1] = tabCard
    end

    refs.addWinBox = SoftGlassBox { tone = "slate" }
    refs.addWinLbl = UI.Label {
        text = "+ 新建", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.text,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.addWinBtn = UI.Panel {
        flexGrow = 0.85, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 54,
        justifyContent = "center", alignItems = "center", paddingHorizontal = 2,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.addWinBox, refs.addWinLbl },
        onClick = function()
            Audio.Play("wb_click")
            viewMode_ = "desktop"
            subView_ = "explorer"
            PcDesktopModal.Refresh()
        end,
    }
    topBarKids[#topBarKids + 1] = refs.addWinBtn

    refs.folderTabBox = SoftGlassBox { tone = "slate" }
    refs.folderTabBtn = UI.Panel {
        width = 44, height = 54, flexShrink = 0, paddingVertical = 5, paddingHorizontal = 2, gap = 2,
        flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.folderTabBox,
            PcMiniIcon { kind = "folder", width = 18, height = 16 },
            UI.Label { text = "游戏", fontSize = 9, fontWeight = "bold", color = UITheme.C.text, width = "100%", textAlign = "center", whiteSpace = "nowrap" },
        },
        onClick = function()
            Audio.Play("wb_click")
            viewMode_ = "desktop"
            subView_ = "explorer"
            PcDesktopModal.Refresh()
        end,
    }
    topBarKids[#topBarKids + 1] = refs.folderTabBtn

    refs.browserTabDot = UITheme.RedDot { right = 2, top = 2, size = 10 }
    refs.browserTabDot:SetVisible(false)
    refs.browserTabBtn = UI.Panel {
        width = 50, height = 54, flexShrink = 0, paddingVertical = 5, paddingHorizontal = 2, gap = 2,
        flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = {
            SoftGlassBox { tone = "btn_blue" },
            UITheme.HDImage { src = "Textures/ui_hd/icons/market.png", width = 18, height = 17 },
            UI.Label { text = "闲鱼贴吧", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", textAlign = "center", whiteSpace = "nowrap" },
            refs.browserTabDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            if actionsRef.onOpenBrowser then
                actionsRef.onOpenBrowser("xianyu")
            end
        end,
    }
    topBarKids[#topBarKids + 1] = refs.browserTabBtn

    local topStrip = UI.Row {
        width = "100%", height = 56, flexShrink = 0, gap = 4, alignItems = "center",
        children = topBarKids,
    }

    -- B. LIVE 运行主视图 (height = 442 FIXED)
    refs.liveClientIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/game_dungeon.png", width = 18, height = 18 }
    refs.liveClientTitle = UI.Label {
        text = "《三角行动：摸金》", fontSize = 12, fontWeight = "bold", color = UITheme.C.white,
        height = 18, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveClockLbl = UI.Label {
        text = "LIVE 18:31 · 60 FPS", fontSize = 10, fontWeight = "bold", color = UITheme.C.textSub,
        height = 15, whiteSpace = "nowrap",
    }
    refs.liveSeatCashLbl = UI.Label {
        text = "窗1/1", fontSize = 10, fontWeight = "bold", color = UITheme.C.green,
        height = 15, whiteSpace = "nowrap",
    }
    local liveTopBar = UI.Row {
        width = "100%", height = 24, flexShrink = 0, paddingHorizontal = 2, gap = 6, alignItems = "center",
        children = {
            refs.liveClientIcon,
            refs.liveClientTitle,
            UI.Row {
                height = 20, flexShrink = 0, paddingHorizontal = 7, gap = 5, alignItems = "center",
                borderRadius = 6, backgroundColor = { 12, 18, 34, 195 },
                children = {
                    UI.Panel { width = 6, height = 6, borderRadius = 3, backgroundColor = UITheme.C.red, flexShrink = 0 },
                    refs.liveClockLbl,
                    UI.Label { text = "|", fontSize = 9.5, color = UITheme.C.textDim },
                    refs.liveSeatCashLbl,
                },
            },
        },
    }

    liveCanvas_ = PcGameCanvas { width = "100%", height = 168, getState = stateRef }
    local gameScreenBox = UI.Panel {
        width = "100%", height = 168, flexShrink = 0, borderRadius = 8, overflow = "hidden",
        children = { liveCanvas_ },
    }

    -- 明显周期进度条卡 (height = 36)
    refs.liveCycleLbl = UI.Label {
        text = "本轮进度 0/60分", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan,
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 14, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveCyclePctLbl = UI.Label {
        text = "0% · 满轮结算", fontSize = 10, fontWeight = "bold", color = UITheme.C.gold,
        height = 14, whiteSpace = "nowrap",
    }
    refs.liveCycleBar = CycleBar { width = "100%", height = 9 }
    local liveCycleCard = UI.Panel {
        width = "100%", height = 36, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 4, gap = 3,
        flexDirection = "column", justifyContent = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "slate" },
            UI.Row { width = "100%", height = 14, paddingHorizontal = 2, gap = 4, alignItems = "center", children = { refs.liveCycleLbl, refs.liveCyclePctLbl } },
            refs.liveCycleBar,
        },
    }

    -- 金币堆 + 大字产出 + 汇价 + 鎏金「出金」按钮 (height = 92)
    refs.liveHeroImg = PropArtWidget { src = COIN_TEX, width = 60, height = 60, flexShrink = 0 }
    refs.liveYieldIcon = UITheme.VectorIcon { kind = "shield", width = 14, height = 14, flexShrink = 0 }
    refs.liveYieldIcon:SetVisible(false)
    refs.liveYieldLbl = UI.Label {
        text = "+6.4万 哈夫摸金币", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 21, whiteSpace = "nowrap", overflow = "hidden",
    }
    local liveYieldRow = UI.Row {
        width = "100%", height = 21, paddingHorizontal = 2, gap = 4, alignItems = "center",
        children = { refs.liveYieldIcon, refs.liveYieldLbl },
    }
    refs.liveEstValLbl = UI.Label {
        text = "估值 ≈ ¥9.2 · 库存 6.4万", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text,
        width = "100%", height = 16, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveRateLbl = UI.Label {
        text = "汇价 ¥1.42/万 · 摸金热潮↑", fontSize = 10, color = UITheme.C.green,
        width = "100%", height = 15, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveEffSubLbl = UI.Label {
        text = "效72% · 多开100% · 稳健跑图中", fontSize = 9, color = UITheme.C.textSub,
        width = "100%", height = 14, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.cashOutBg = GoldGlowBtnBg {}
    refs.cashOutLbl = UI.Label {
        text = "去出金 »", fontSize = 13, fontWeight = "bold", color = { 46, 22, 4, 255 },
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.cashOutBtn = UI.Panel {
        width = 80, height = 42, flexShrink = 0, justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.cashOutBg, refs.cashOutLbl },
        onClick = function()
            Audio.Play("wb_click")
            local s2 = stateRef and stateRef()
            local aw = s2 and Work.GetActiveWindow(s2)
            local actKey = (aw and aw.key) or (s2 and s2.p1 and s2.p1.activity) or selectedKey_
            local curKey = (actKey == "gold" or actKey == "raid" or actKey == "private") and actKey or nil
            if curKey then
                PcDesktopModal.Close()
                if actionsRef.onOpenMarket then actionsRef.onOpenMarket(curKey) end
            else
                viewMode_ = "desktop"
                subView_ = "explorer"
                PcDesktopModal.Refresh()
            end
        end,
    }
    local currencyHeroCard = UI.Panel {
        width = "100%", height = 92, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 5, gap = 8,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "hero" },
            refs.liveHeroImg,
            UI.Column {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, gap = 2, justifyContent = "center",
                children = { liveYieldRow, refs.liveEstValLbl, refs.liveRateLbl, refs.liveEffSubLbl },
            },
            refs.cashOutBtn,
        },
    }

    -- 实时战绩卡 (height = 102)：标题 + 常驻「清桌」+ 机区「清内存」/「高配稳帧」+ 3行战报 + 邻桌
    refs.liveLogHeadLbl = UI.Label {
        text = "实时战绩", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text,
        height = 16, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveCleanDeskBtn = UITheme.Button {
        text = "桌面净", variant = "slate", width = 56, height = 18, fontSize = 8.5,
        paddingHorizontal = 3, paddingBottom = 1, flexShrink = 0,
        onClick = function()
            if actionsRef.onCleanTrash then actionsRef.onCleanTrash() end
            PcDesktopModal.Refresh()
        end,
    }
    refs.liveEnvBadgeLbl = UI.Label {
        text = "高配·免清内存", fontSize = 9.5, color = UITheme.C.cyan,
        height = 16, whiteSpace = "nowrap", flexShrink = 0,
    }
    refs.fixLagBtn = UITheme.Button {
        text = "清内存", variant = "slate", width = 76, height = 18, fontSize = 8.5,
        paddingHorizontal = 3, paddingBottom = 1, flexShrink = 0,
        onClick = function()
            if actionsRef.onFixHallLag then actionsRef.onFixHallLag() end
            PcDesktopModal.Refresh()
        end,
    }
    for i = 1, 3 do
        refs.liveLogLbls[i] = UI.Label {
            text = "", fontSize = 10.5, height = 15,
            color = (i == 1) and UITheme.C.text or UITheme.C.textSub,
            width = "100%", flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
    end
    refs.ambientChatterLbl = UI.Label {
        text = "", fontSize = 10, height = 15, color = UITheme.C.amber,
        width = "100%", flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local liveLogCard = UI.Panel {
        width = "100%", height = 102, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 6, gap = 2,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "slate" },
            UI.Row {
                width = "100%", height = 20, flexShrink = 0, paddingHorizontal = 2, alignItems = "center", gap = 4,
                children = { PcMiniIcon { kind = "log", width = 14, height = 14 }, refs.liveLogHeadLbl, refs.liveCleanDeskBtn, refs.liveEnvBadgeLbl, refs.fixLagBtn },
            },
            refs.liveLogLbls[1],
            refs.liveLogLbls[2],
            refs.liveLogLbls[3],
            refs.ambientChatterLbl,
        },
    }

    liveView_ = UI.Column {
        width = "100%", height = 442, flexShrink = 0, gap = 5,
        children = { liveTopBar, gameScreenBox, liveCycleCard, currencyHeroCard, liveLogCard },
    }

    -- C. 游戏文件夹 / 企鹅 QQ / 闲鱼贴吧 桌面视图 (height = 442 FIXED，严锁与 liveView 等高)
    refs.railGameBtn = UI.Panel {
        width = 50, height = 45, gap = 2, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 7, backgroundColor = { 58, 155, 245, 58 },
        children = {
            PcMiniIcon { kind = "folder", width = 20, height = 18 },
            UI.Label { text = "游戏", fontSize = 9, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
        },
        onClick = function() Audio.Play("wb_click"); subView_ = "explorer"; PcDesktopModal.Refresh() end,
    }
    refs.railQqDot = UITheme.RedDot { right = 4, top = 2, size = 10 }
    refs.railQqBtn = UI.Panel {
        width = 50, height = 45, gap = 2, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 7, overflow = "visible",
        children = {
            PcMiniIcon { kind = "qq", width = 20, height = 18 },
            UI.Label { text = "企鹅QQ", fontSize = 9, color = UITheme.C.white, whiteSpace = "nowrap" },
            refs.railQqDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            if actionsRef.onOpenQQ then
                actionsRef.onOpenQQ()
            else
                subView_ = "qq"
                PcDesktopModal.Refresh()
            end
        end,
    }
    refs.railBrowserDot = UITheme.RedDot { right = 4, top = 2, size = 10 }
    refs.railBrowserDot:SetVisible(false)
    refs.railBrowserBtn = UI.Panel {
        width = 50, height = 45, gap = 2, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 7, backgroundColor = { 34, 110, 148, 65 }, overflow = "visible",
        children = {
            UITheme.HDImage { src = "Textures/ui_hd/icons/market.png", width = 18, height = 18 },
            UI.Label { text = "闲鱼", fontSize = 9, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" },
            refs.railBrowserDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            if actionsRef.onOpenBrowser then actionsRef.onOpenBrowser("xianyu") end
        end,
    }
    refs.railTiebaDot = UITheme.RedDot { right = 4, top = 2, size = 10 }
    refs.railTiebaDot:SetVisible(false)
    refs.railTiebaLbl = UI.Label { text = "贴吧", fontSize = 9, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.railTiebaBtn = UI.Panel {
        width = 50, height = 45, gap = 2, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 7, backgroundColor = { 68, 54, 24, 65 }, overflow = "visible",
        children = {
            UITheme.HDImage { src = "Textures/ui_hd/icons/notice.png", width = 18, height = 18 },
            refs.railTiebaLbl,
            refs.railTiebaDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            if actionsRef.onOpenBrowser then actionsRef.onOpenBrowser("tieba") end
        end,
    }
    refs.cleanTrashBtn = UITheme.Button {
        text = "清桌面", variant = "green", width = 50, height = 38, fontSize = 9, paddingHorizontal = 2,
        onClick = function() if actionsRef.onCleanTrash then actionsRef.onCleanTrash() end; PcDesktopModal.Refresh() end,
    }

    local desktopRail = UI.Column {
        width = 52, height = 252, flexShrink = 0, justifyContent = "space-between", alignItems = "center",
        children = { refs.railGameBtn, refs.railQqBtn, refs.railBrowserBtn, refs.railTiebaBtn, refs.cleanTrashBtn },
    }

    -- 3×2 全景带封面标题大图标网格（直接呈现带字全背景封面，无需额外拆 .exe 文案）
    local exeRows = {}
    for rowIdx = 1, 2 do
        local rowKids = {}
        for colIdx = 1, 3 do
            local idx = (rowIdx - 1) * 3 + colIdx
            local gKey = Games.ORDER[idx]
            local g = Games.Get(gKey)
            local iconBg = DesktopIconBg {}
            local tagIcon = UITheme.VectorIcon { kind = "flame", width = 10, height = 10, flexShrink = 0 }
            tagIcon:SetVisible(false)
            local tagL = UI.Label {
                text = "", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.white,
                whiteSpace = "nowrap",
            }
            local tagBadge = UI.Panel {
                position = "absolute", left = 5, top = 5, height = 16, paddingHorizontal = 5, gap = 3,
                flexDirection = "row", justifyContent = "center", alignItems = "center", borderRadius = 4,
                backgroundColor = { 8, 12, 24, 215 },
                children = { tagIcon, tagL },
            }
            local runDot = UI.Panel {
                position = "absolute", right = 6, top = 6, height = 16, paddingHorizontal = 5,
                justifyContent = "center", alignItems = "center", borderRadius = 4,
                backgroundColor = { 16, 130, 82, 235 },
                children = { UI.Label { id = "run_lbl_" .. idx, text = "运行", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" } },
            }
            local runLbl = runDot:FindById("run_lbl_" .. idx)
            runDot:SetVisible(false)

            local cell = UI.Panel {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 96,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { iconBg, tagBadge, runDot },
                onClick = function() Audio.Play("wb_click"); selectedKey_ = gKey; PcDesktopModal.Refresh() end,
            }
            refs.gameCells[idx] = { key = gKey, panel = cell, bg = iconBg, tagIcon = tagIcon, tagL = tagL, runDot = runDot, runLbl = runLbl }
            rowKids[#rowKids + 1] = cell
        end
        exeRows[#exeRows + 1] = UI.Row { width = "100%", height = 96, gap = 5, children = rowKids }
    end

    refs.explorerWin = UI.Panel {
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 252, padding = 8, gap = 6,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "slate" },
            UI.Row {
                width = "100%", height = 22, flexShrink = 0, alignItems = "center", gap = 6,
                children = {
                    PcMiniIcon { kind = "folder", width = 14, height = 14 },
                    UI.Label { text = "此电脑 > 游戏 > 搬砖合集", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, whiteSpace = "nowrap", overflow = "hidden" },
                    UI.Panel {
                        width = 20, height = 20, justifyContent = "center", alignItems = "center",
                        borderRadius = 5, backgroundColor = { 30, 44, 72, 185 },
                        children = { UI.Label { text = "×", fontSize = 11.5, color = UITheme.C.text } },
                        onClick = function()
                            local s = stateRef and stateRef()
                            if s and #(s.p1.windows or {}) > 0 then viewMode_ = "live"; PcDesktopModal.Refresh()
                            else PcDesktopModal.Close() end
                        end,
                    },
                },
            },
            exeRows[1],
            exeRows[2],
        },
    }

    -- 企鹅 QQ 2014 聊天视图
    local qqLeftNodes = {}
    for _, msg in ipairs(Npcs.QQ_MESSAGES or {}) do
        local nameL = UI.Label { text = msg.sender, fontSize = 9, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local tagL = UI.Label { text = msg.tag, fontSize = 8, color = UITheme.C.textDim, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local uDot = UI.Panel { width = 5, height = 5, borderRadius = 3, backgroundColor = UITheme.C.red }
        local rowP = UI.Panel {
            width = "100%", height = 44, paddingHorizontal = 5, paddingVertical = 4, gap = 2,
            flexDirection = "column", justifyContent = "center", borderRadius = 5, backgroundColor = { 20, 32, 54, 180 },
            children = { UI.Row { width = "100%", alignItems = "center", gap = 3, children = { nameL, uDot } }, tagL },
            onClick = function() Audio.Play("wb_click"); selectedQqId_ = msg.id; PcDesktopModal.Refresh() end,
        }
        refs.qqRows[#refs.qqRows + 1] = { id = msg.id, panel = rowP, name = nameL, dot = uDot }
        qqLeftNodes[#qqLeftNodes + 1] = rowP
    end
    refs.qqHeaderLbl = UI.Label { text = "", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", height = 16, whiteSpace = "nowrap", overflow = "hidden" }
    refs.qqBodyLbl = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.3 }
    for rIdx = 1, 2 do
        refs.qqReplyBtns[rIdx] = UITheme.Button {
            text = "", variant = "cyan", width = "100%", height = 24, fontSize = 9.5, paddingHorizontal = 4,
            onClick = function() if actionsRef.onReplyQq then actionsRef.onReplyQq(selectedQqId_, rIdx) end; PcDesktopModal.Refresh() end,
        }
    end
    refs.qqWin = UI.Panel {
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 252, padding = 8, gap = 6,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "slate" },
            UI.Row {
                width = "100%", height = 22, alignItems = "center", gap = 6,
                children = {
                    PcMiniIcon { kind = "qq", width = 14, height = 14 },
                    UI.Label { text = "企鹅 2014 · 极速网吧在线", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1 },
                    UI.Panel {
                        width = 20, height = 20, justifyContent = "center", alignItems = "center", borderRadius = 5, backgroundColor = { 30, 44, 72, 185 },
                        children = { UI.Label { text = "×", fontSize = 11.5, color = UITheme.C.text } },
                        onClick = function() Audio.Play("wb_click"); subView_ = "explorer"; PcDesktopModal.Refresh() end,
                    },
                },
            },
            UI.Row {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
                children = {
                    UI.Column { width = 92, height = "100%", gap = 4, children = qqLeftNodes },
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = "100%", gap = 4,
                        children = {
                            refs.qqHeaderLbl,
                            UI.Panel { flexGrow = 1, flexShrink = 1, minHeight = 0, width = "100%", padding = 6, borderRadius = 6, backgroundColor = { 16, 26, 48, 210 }, children = { refs.qqBodyLbl } },
                            UI.Column { width = "100%", height = 52, flexShrink = 0, gap = 4, children = refs.qqReplyBtns },
                        },
                    },
                },
            },
        },
    }

    -- 底部特色玩法详情与熟练成长控台 (height = 188，去流派选择改为清晰唯一特色展示)
    refs.deckGameTitle = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, height = 18, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.deckRateTag = UI.Label { text = "", fontSize = 10, color = UITheme.C.cyan, height = 16, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.deckMultiTag = UI.Label { text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.amber, height = 16, whiteSpace = "nowrap", flexShrink = 0 }

    refs.featBadge = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 15, whiteSpace = "nowrap", overflow = "hidden" }
    refs.deckSkillLbl = UI.Label { text = "", fontSize = 10, fontWeight = "bold", color = UITheme.C.green, height = 15, whiteSpace = "nowrap", flexShrink = 0 }
    refs.featDesc = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.textSub, width = "100%", height = 20, lineHeight = 1.25, whiteSpace = "normal", overflow = "hidden" }

    local skillBarFill = UI.Panel { width = "10%", height = "100%", borderRadius = 3, backgroundColor = UITheme.C.cyan }
    refs.skillBar = UI.Panel {
        width = 86, height = 6, flexShrink = 0, borderRadius = 3, backgroundColor = { 12, 18, 34, 220 }, overflow = "hidden",
        children = { skillBarFill },
    }
    refs._skillBarFill = skillBarFill
    refs.skillScalingLbl = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.cyan, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 15, whiteSpace = "nowrap", overflow = "hidden" }

    refs.practiceName = UI.Label { text = "", fontSize = 10, color = UITheme.C.text, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 15, whiteSpace = "nowrap", overflow = "hidden" }
    refs.practiceBtn = UITheme.Button {
        text = "练习", variant = "cyan", width = 64, height = 23, fontSize = 10, paddingHorizontal = 4,
        onClick = function() if actionsRef.onPractice then actionsRef.onPractice(selectedKey_) end; PcDesktopModal.Refresh() end,
    }

    refs.startBtnBg = GoldGlowBtnBg {}
    refs.startBtnIcon = UITheme.VectorIcon { kind = "play", width = 14, height = 14, flexShrink = 0 }
    refs.startBtnLbl = UI.Label { text = "启动游戏", fontSize = 12.5, fontWeight = "bold", color = { 46, 22, 4, 255 }, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.startBtn = UI.Panel {
        width = "100%", height = 38, flexShrink = 0, flexDirection = "row", gap = 5, justifyContent = "center", alignItems = "center",
        paddingHorizontal = 6, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.startBtnBg, refs.startBtnIcon, refs.startBtnLbl },
        onClick = function()
            local sNow = stateRef and stateRef()
            if selectedKey_ == "boost" and sNow and sNow.p1 then
                local crNow = sNow.p1.crew
                for _, ao in ipairs((crNow and crNow.acceptedOrders) or {}) do
                    if ao.gameKey == "boost" and ao.status == "waiting" then
                        if Crew.StartSelfOrder(sNow, ao.uid) then
                            viewMode_ = "live"
                            if actionsRef.onAction then actionsRef.onAction() end
                            PcDesktopModal.Refresh()
                            return
                        end
                    end
                end
            end
            local canOpenNow = sNow and Work.CanOpenWindow(sNow, selectedKey_)
            local hasBoostOffer = false
            if sNow and sNow.p1 and sNow.p1.boostDispatch then
                local bdNow = sNow.p1.boostDispatch
                if bdNow.active and (bdNow.active.gameKey or "boost") == "boost" then
                    hasBoostOffer = true
                else
                    for _, o in ipairs(bdNow.offers or {}) do
                        if (o.gameKey or "boost") == "boost" then hasBoostOffer = true; break end
                    end
                end
            end
            if (not canOpenNow) and selectedKey_ == "boost" and hasBoostOffer then
                if actionsRef.onAcceptBoostOrder and actionsRef.onAcceptBoostOrder(true) then
                    viewMode_ = "live"
                    PcDesktopModal.Refresh()
                    return
                end
            end
            local fn = actionsRef.onOpenWindow or actionsRef.onStartWork
            if fn then
                local ok = fn(selectedKey_)
                if ok then viewMode_ = "live"; PcDesktopModal.Refresh() end
            end
        end,
    }

    local strategyCard = UI.Panel {
        width = "100%", height = 184, flexShrink = 0, paddingHorizontal = 9, paddingVertical = 6, gap = 4,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "slate" },
            UI.Row { id = "pc_deck_title_row", width = "100%", height = 18, paddingHorizontal = 2, flexShrink = 0, gap = 4, alignItems = "center", children = { refs.deckGameTitle, refs.deckRateTag, refs.deckMultiTag } },
            UI.Panel {
                width = "100%", height = 48, flexShrink = 0, paddingHorizontal = 8, paddingVertical = 5, gap = 3,
                flexDirection = "column", justifyContent = "flex-start", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    SoftGlassBox { tone = "hero" },
                    UI.Row { width = "100%", height = 15, flexShrink = 0, gap = 6, alignItems = "center", children = { refs.featBadge, refs.deckSkillLbl } },
                    refs.featDesc,
                },
            },
            UI.Row { id = "pc_deck_skill_row", width = "100%", height = 18, paddingHorizontal = 2, flexShrink = 0, gap = 5, alignItems = "center", children = { refs.skillBar, refs.skillScalingLbl } },
            UI.Row {
                width = "100%", height = 28, flexShrink = 0, paddingHorizontal = 7, gap = 6, alignItems = "center",
                borderRadius = 6, backgroundColor = { 16, 26, 48, 195 },
                children = { refs.practiceName, refs.practiceBtn },
            },
            refs.startBtn,
        },
    }

    desktopView_ = UI.Column {
        width = "100%", height = 442, flexShrink = 0, gap = 6,
        children = {
            UI.Row { width = "100%", height = 252, flexShrink = 0, gap = 6, alignItems = "center", children = { desktopRail, refs.explorerWin, refs.qqWin } },
            strategyCard,
        },
    }

    -- D. 底部三键动作区 (height = 46, 全 flexGrow 自适应绝不挤压文字)
    local btnBar = UI.Panel {
        flexGrow = 1.15, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 44, paddingLeft = 50, paddingRight = 6,
        justifyContent = "center", alignItems = "flex-start", flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = {
            SoftGlassBox { tone = "btn_blue" },
            PropArtWidget { src = SQ_BUST_TEX, bottomFade = true, position = "absolute", left = 1, bottom = 0, width = 50, height = 54 },
            UI.Row {
                width = "100%", alignItems = "center", justifyContent = "space-between",
                children = {
                    UI.Label { text = "呼苏晚晴", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
                    UI.Label { text = "›", fontSize = 12, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                },
            },
            UI.Label { text = "吧台补给", fontSize = 9.5, color = UITheme.C.cyan, whiteSpace = "nowrap" },
        },
        onClick = function()
            Audio.Play("wb_click")
            PcDesktopModal.Close()
            if actionsRef.onOpenReception then actionsRef.onOpenReception(1)
            elseif actionsRef.onOpenBar then actionsRef.onOpenBar() end
        end,
    }

    refs.hideActionLbl = UI.Label {
        text = "后台挂机 ›", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.white,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    local btnHide = UI.Panel {
        flexGrow = 1.10, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 44, paddingHorizontal = 6, gap = 5,
        flexDirection = "row", justifyContent = "center", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { SoftGlassBox { tone = "btn_teal" }, PcMiniIcon { kind = "monitor", width = 14, height = 14 }, refs.hideActionLbl },
        onClick = function() Audio.Play("wb_click"); PcDesktopModal.Close() end,
    }

    refs.stopActionLbl = UI.Label {
        text = "结账下机 ›", fontSize = 11.5, fontWeight = "bold", color = { 255, 224, 224, 255 },
        whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.stopActionBtn = UI.Panel {
        flexGrow = 0.92, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 44, paddingHorizontal = 6, gap = 4,
        flexDirection = "row", justifyContent = "center", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { SoftGlassBox { tone = "btn_red" }, PcMiniIcon { kind = "power", width = 13, height = 13 }, refs.stopActionLbl },
        onClick = function()
            if actionsRef.onCheckoutPc then actionsRef.onCheckoutPc()
            elseif actionsRef.onStopWork then actionsRef.onStopWork() end
            viewMode_ = "boot"
            PcDesktopModal.Refresh()
        end,
    }

    local bottomRow = UI.Row {
        width = "100%", height = 46, flexShrink = 0, gap = 7, alignItems = "center", overflow = "visible",
        children = { btnBar, btnHide, refs.stopActionBtn },
    }
    topStrip_ = topStrip
    bottomRow_ = bottomRow

    -- E. 未上机黑屏待机登录界面 (height = 556 FIXED，正中显眼区域单价 + 区域选择 + 刷卡上机)
    local zoneBtns = {}
    for idx, zKey in ipairs(Seats.ORDER or { "hall", "esports", "booth" }) do
        local stCfg = Seats.Get(zKey)
        local bg = UITheme.NineSlice { preset = "cell" }
        local zNameL = UI.Label { text = stCfg.name, fontSize = 12, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" }
        local zPriceL = UI.Label { text = "¥" .. stCfg.price .. "/h", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
        local zHintL = UI.Label { text = stCfg.dualAllowed and "可双开" or "单机稳", fontSize = 9.5, color = UITheme.C.cyan, whiteSpace = "nowrap" }
        local cardP = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 78, padding = 6, gap = 2,
            flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            onClick = function()
                Audio.Play("wb_click")
                if actionsRef.onSwitchSeat then actionsRef.onSwitchSeat(zKey) end
                PcDesktopModal.Refresh()
            end,
            children = { bg, zNameL, zPriceL, zHintL },
        }
        refs.bootZoneCards[idx] = { key = zKey, bg = bg, nameL = zNameL }
        zoneBtns[#zoneBtns + 1] = cardP
    end

    refs.bootZoneTitleLbl = UI.Label { text = "极速网吧 · 大厅区", fontSize = 14, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    refs.bootPriceBigLbl = UI.Label { text = "¥4 / 小时", fontSize = 30, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.bootZoneDescLbl = UI.Label { text = "", fontSize = 11, color = UITheme.C.textSub, lineHeight = 1.38, width = "100%", textAlign = "center", whiteSpace = "normal" }
    refs.bootCardBalLbl = UI.Label { text = "上网卡余额：¥0.0", fontSize = 13, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }

    refs.bootActionBg = GoldGlowBtnBg {}
    refs.bootActionLbl = UI.Label { text = "刷卡上机 · 开机", fontSize = 15, fontWeight = "bold", color = { 46, 22, 4, 255 }, whiteSpace = "nowrap" }
    refs.bootActionBtn = UI.Panel {
        width = "100%", height = 46, justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.bootActionBg, refs.bootActionLbl },
        onClick = function()
            if actionsRef.onBootPc then
                local ok, reason = actionsRef.onBootPc()
                if ok then
                    viewMode_ = "desktop"
                    PcDesktopModal.Refresh()
                elseif reason == "no_card" then
                    PcDesktopModal.Close()
                    if actionsRef.onOpenReception then actionsRef.onOpenReception(2) end
                end
            end
        end,
    }
    refs.bootGoRechargeBtn = UITheme.Button {
        text = "卡费不足？去前台充值 ›", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            PcDesktopModal.Close()
            if actionsRef.onOpenReception then actionsRef.onOpenReception(2) end
        end,
    }

    bootView_ = UI.Panel {
        width = "100%", height = 556, flexShrink = 0, padding = 14, gap = 12,
        flexDirection = "column", justifyContent = "space-between", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            BootBlackMonitorBg {},
            UI.Row {
                width = "100%", height = 24, alignItems = "center", justifyContent = "space-between",
                children = {
                    UI.Label { text = "WIN-CAFE · 待机未上机", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.textSub, whiteSpace = "nowrap" },
                    UI.Label { text = "刷卡计时 · 下机结算", fontSize = 11, color = UITheme.C.cyan, whiteSpace = "nowrap" },
                },
            },
            UI.Column {
                width = "100%", alignItems = "center", gap = 6,
                children = {
                    refs.bootZoneTitleLbl,
                    refs.bootPriceBigLbl,
                    refs.bootZoneDescLbl,
                },
            },
            UI.Column {
                width = "100%", gap = 6,
                children = {
                    UI.Label { text = "选择区域直接切换上机：", fontSize = 11, fontWeight = "bold", color = UITheme.C.textSub, whiteSpace = "nowrap" },
                    UI.Row { width = "100%", height = 78, gap = 8, children = zoneBtns },
                },
            },
            UI.Panel {
                width = "100%", height = 38, paddingHorizontal = 12, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill", accent = "cyan" }, refs.bootCardBalLbl },
            },
            UI.Column {
                width = "100%", gap = 8,
                children = {
                    refs.bootActionBtn,
                    UI.Row {
                        width = "100%", height = 36, gap = 8,
                        children = {
                            refs.bootGoRechargeBtn,
                            UITheme.Button {
                                text = "暂不上机", variant = "slate", flexGrow = 0.85, flexBasis = 0, height = 36, fontSize = 12,
                                onClick = function() Audio.Play("wb_click"); PcDesktopModal.Close() end,
                            },
                        },
                    },
                },
            },
        },
    }

    local glassMonitor = UI.Panel {
        id = "pc_physical_rig", width = "95%", height = 576, flexShrink = 0,
        padding = 10, gap = 6, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        onClick = function() end,
        children = {
            UnifiedGlassFrame {},
            bootView_,
            topStrip,
            liveView_,
            desktopView_,
            bottomRow,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0,
        zIndex = 55, backgroundColor = UITheme.C.transparent,
        flexDirection = "column", justifyContent = "flex-start", alignItems = "center",
        paddingTop = 10, gap = 6,
        onClick = function() end,
        children = {
            PcDeskBackdrop {},
            topStatusBar,
            glassMonitor,
        },
    }
    overlay_:SetVisible(false)
    setVis(liveView_, false)
    setVis(refs.qqWin, false)
    setVis(refs.fixLagBtn, false)
    return overlay_
end

function PcDesktopModal.Open(forceView)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    if not s.p1.pcOnline then
        viewMode_ = "boot"
    else
        local actWin = Work.GetActiveWindow(s)
        if actWin then
            selectedKey_ = actWin.key
            viewMode_ = forceView or "live"
        elseif s.p1.activity then
            selectedKey_ = s.p1.activity
            viewMode_ = forceView or "live"
        else
            viewMode_ = forceView or "desktop"
        end
    end
    subView_ = "explorer"
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    PcDesktopModal.Refresh()
end

function PcDesktopModal.OpenQQ()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    if actionsRef and actionsRef.onOpenQQ then
        actionsRef.onOpenQQ()
        return
    end
    viewMode_ = "desktop"
    subView_ = "qq"
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    PcDesktopModal.Refresh()
end

function PcDesktopModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
end

function PcDesktopModal.IsOpen()
    return isOpen_
end

function PcDesktopModal.IsLiveRunning()
    local s = stateRef and stateRef()
    if not isOpen_ or viewMode_ ~= "live" or not s or s.phase ~= 1 or not s.p1 then return false end
    return (#(s.p1.windows or {}) > 0) or (s.p1.activity ~= nil)
end

function PcDesktopModal.SelectGame(key, forceView)
    selectedKey_ = key or "gold"
    if forceView then viewMode_ = forceView end
    PcDesktopModal.Refresh()
end

function PcDesktopModal.Tick(dt)
    if isOpen_ and viewMode_ == "live" and liveCanvas_ then
        liveCanvas_:Tick(dt)
    end
end

function PcDesktopModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    Market.SyncGold(s)
    local p1 = s.p1
    local wins = p1.windows or {}
    local actWin, actIdx = Work.GetActiveWindow(s)
    local hasAnyWork = (#wins > 0) or (p1.activity ~= nil)

    -- 顶部机位、本次上机时长与卡余额动态同步
    local seatCfg = Seats.Get(p1.seat or "hall")
    local seatName = (seatCfg and seatCfg.name) or "大厅"
    local seatNo = p1.seatNo or 38
    local sessMins = math.floor(p1.pcSessionMinutes or 0)
    local cardBal = p1.cardBalance or 0
    if p1.pcOnline then
        refs.topSeatLbl:SetText(string.format("%s·%d号 %02d:%02d", seatName, seatNo, math.floor(sessMins / 60), sessMins % 60))
    else
        refs.topSeatLbl:SetText(string.format("%s·%d号 未开机", seatName, seatNo))
    end
    refs.topCardLbl:SetText(string.format("卡¥%.0f", cardBal))
    refs.topCardLbl:SetFontColor(cardBal < 4 and UITheme.C.red or UITheme.C.cyan)
    refs.topCashLbl:SetText(string.format("¥%.0f", s.cash or 0))
    local enVal = floor((p1.st and p1.st.en) or 0)
    refs.topEnLbl:SetText(string.format("%d", enVal))
    refs.topEnLbl:SetFontColor(enVal < 25 and UITheme.C.red or UITheme.C.cyan)

    if not p1.pcOnline then
        viewMode_ = "boot"
    elseif viewMode_ == "boot" then
        viewMode_ = hasAnyWork and "live" or "desktop"
    elseif viewMode_ == "live" and not hasAnyWork then
        viewMode_ = "desktop"
    end

    local isBoot = (viewMode_ == "boot")
    local isLive = (viewMode_ == "live")
    setVis(bootView_, isBoot)
    setVis(topStrip_, not isBoot)
    setVis(bottomRow_, not isBoot)
    setVis(liveView_, (not isBoot) and isLive)
    setVis(desktopView_, (not isBoot) and (not isLive))

    if isBoot then
        for _, zc in ipairs(refs.bootZoneCards) do
            local isSelZ = (zc.key == (p1.seat or "hall"))
            zc.bg:SetPreset(isSelZ and "cell_sel" or "cell")
            zc.nameL:SetFontColor(isSelZ and UITheme.C.gold or UITheme.C.white)
        end
        refs.bootZoneTitleLbl:SetText(string.format("极速网吧 · %s %d号机", seatName, seatNo))
        refs.bootPriceBigLbl:SetText(string.format("¥%d / 小时", seatCfg and seatCfg.price or 4))
        refs.bootZoneDescLbl:SetText((seatCfg and seatCfg.desc) or "")
        refs.bootCardBalLbl:SetText(string.format("当前上网卡余额：¥%.1f（扣卡费 · 现金 ¥%.0f 留吃喝）", cardBal, s.cash or 0))
        refs.bootCardBalLbl:SetFontColor(cardBal >= 1 and UITheme.C.green or UITheme.C.red)
        local canBoot = (cardBal >= 1 or (p1.nightPass and Clock.IsOvernightWindow(s.minute)))
        refs.bootActionBg:SetDisabled(not canBoot)
        refs.bootActionLbl:SetText(canBoot and string.format("刷卡上机 · %s开机", seatName) or "上网卡余额不足，点下方充卡 ›")
        refs.bootActionLbl:SetFontColor(canBoot and { 46, 22, 4, 255 } or UITheme.C.textSub)
        return
    end

    setVis(refs.stopActionBtn, true)
    refs.stopActionLbl:SetText("结账下机 ›")

    -- 顶部缩略图多开窗签同步（实时显示每个窗口各自的累积收益，消除多开怀疑）
    for i = 1, 4 do
        local tab = refs.winTabs[i]
        local w = wins[i]
        if w then
            setVis(tab.panel, true)
            local wg = Games.Get(w.key)
            local isSelTab = isLive and (i == actIdx)
            local _, _, wRatio = Work.GetWindowProgress(w)
            tab.bg:SetState(SCENE_TEX[wg.key] or SCENE_TEX.gold, isSelTab, wRatio)
            tab.lbl:SetText(w.label or wg.short)
            tab.lbl:SetFontColor(isSelTab and UITheme.C.gold or UITheme.C.white)
            if wg.currencyKey then
                tab.yieldLbl:SetText(string.format("+%.1f万", w.sessionGold or 0))
                tab.yieldLbl:SetFontColor(UITheme.C.gold)
            else
                tab.yieldLbl:SetText(string.format("+¥%.0f", w.sessionCash or 0))
                tab.yieldLbl:SetFontColor(UITheme.C.green)
            end
        else
            setVis(tab.panel, false)
        end
    end
    local maxW = Games.MAX_WINDOWS or 4
    if #wins >= maxW then
        refs.addWinLbl:SetText("已满")
        refs.addWinLbl:SetFontColor(UITheme.C.textDim)
        refs.addWinBox:SetTone("slate", false)
    else
        refs.addWinLbl:SetText("+ 新建")
        refs.addWinLbl:SetFontColor(UITheme.C.white)
        refs.addWinBox:SetTone("slate", not isLive and subView_ == "explorer")
    end
    refs.folderTabBox:SetTone("slate", not isLive)
    local br = p1.browser
    local pbAlert = PrivateBoss.HasAlert(s)
    local hasBrUnread = Browser.HasUnread(s) or pbAlert
    if refs.browserTabDot then refs.browserTabDot:SetVisible(hasBrUnread) end
    if refs.railBrowserDot then refs.railBrowserDot:SetVisible(br ~= nil and br.unreadOffers == true) end
    if refs.railTiebaDot then refs.railTiebaDot:SetVisible((br ~= nil and br.unreadIntel == true) or pbAlert) end

    if not isLive then
        local showQq = false
        setVis(refs.explorerWin, true)
        setVis(refs.qqWin, false)
        refs.railGameBtn:SetStyle({ backgroundColor = { 58, 155, 245, 72 } })
        refs.railQqBtn:SetStyle({ backgroundColor = UITheme.C.transparent })
        local hasQqAlert = (actionsRef.hasQqAlert and actionsRef.hasQqAlert()) or false
        if refs.railQqDot then refs.railQqDot:SetVisible(hasQqAlert) end

        local postLive = PrivateBoss.HasActivePost(s)
        refs.railTiebaBtn:SetStyle({ backgroundColor = postLive and { 28, 132, 168, 92 } or { 68, 54, 24, 65 } })
        refs.railTiebaLbl:SetText(postLive and "贴吧·招" or "贴吧")
        refs.railTiebaLbl:SetFontColor(postLive and UITheme.C.cyan or UITheme.C.gold)

        local trash = p1.deskTrash or 0
        refs.cleanTrashBtn:SetVisible(true)
        if trash > 0 then
            refs.cleanTrashBtn:SetVariant("gold")
            refs.cleanTrashBtn:SetLabel("清桌(" .. trash .. ")")
        else
            refs.cleanTrashBtn:SetVariant("slate")
            refs.cleanTrashBtn:SetLabel("桌干净")
        end

        do
            for _, cell in ipairs(refs.gameCells) do
                local g = Games.Get(cell.key)
                local isSel = (cell.key == selectedKey_)
                local runCnt = Work.CountWindows(s, cell.key)
                local isRun = (runCnt > 0) or (p1.activity == cell.key)
                cell.bg:SetStateFlags(isSel, isRun, false, "Textures/" .. g.icon)
                local heat = Market.GetGameHeatSummary(s, cell.key)
                local toneCol = (heat.tone == "gold" and UITheme.C.gold)
                    or (heat.tone == "green" and UITheme.C.green)
                    or (heat.tone == "red" and UITheme.C.red)
                    or UITheme.C.cyan
                if cell.key == "boost" then
                    local bd = p1.boostDispatch
                    local ord = nil
                    if bd then
                        for _, o in ipairs(bd.offers or {}) do
                            if (o.gameKey or "boost") == "boost" then ord = o; break end
                        end
                        if not ord and bd.active and (bd.active.gameKey or "boost") == "boost" then ord = bd.active end
                    end
                    if ord and ord.tier == "gamble" then
                        if cell.tagIcon then cell.tagIcon:SetKind("shield"); cell.tagIcon:SetVisible(true) end
                        cell.tagL:SetText("包赔")
                        cell.tagL:SetFontColor(UITheme.C.red)
                    elseif ord and ord.tier == "whale" then
                        if cell.tagIcon then cell.tagIcon:SetKind("diamond"); cell.tagIcon:SetVisible(true) end
                        cell.tagL:SetText("肥单")
                        cell.tagL:SetFontColor(UITheme.C.gold)
                    elseif ord then
                        if cell.tagIcon then cell.tagIcon:SetKind("flame"); cell.tagIcon:SetVisible(true) end
                        cell.tagL:SetText("急单")
                        cell.tagL:SetFontColor(UITheme.C.gold)
                    else
                        if cell.tagIcon then cell.tagIcon:SetVisible(heat.tone == "gold") end
                        if cell.tagIcon and heat.tone == "gold" then cell.tagIcon:SetKind("flame") end
                        cell.tagL:SetText(heat.tag ~= "平稳" and heat.tag or "断单中")
                        cell.tagL:SetFontColor(heat.tag ~= "平稳" and toneCol or UITheme.C.textDim)
                    end
                else
                    if cell.tagIcon then
                        if heat.tone == "gold" then
                            cell.tagIcon:SetKind("flame")
                            cell.tagIcon:SetVisible(true)
                        else
                            cell.tagIcon:SetVisible(false)
                        end
                    end
                    cell.tagL:SetText(heat.tag)
                    cell.tagL:SetFontColor(toneCol)
                end
                cell.runDot:SetVisible(isRun)
                if isRun and cell.runLbl then
                    cell.runLbl:SetText((runCnt > 1) and ("●×" .. runCnt) or "●运行")
                end
            end
        end

        local g = Games.Get(selectedKey_)
        local skVal = floor(p1.skill[selectedKey_] or 5)
        refs.deckGameTitle:SetText(g.name)
        local boostOrd = nil
        if selectedKey_ == "boost" and p1.boostDispatch then
            for _, o in ipairs(p1.boostDispatch.offers or {}) do
                if (o.gameKey or "boost") == "boost" then boostOrd = o; break end
            end
            if not boostOrd and p1.boostDispatch.active and (p1.boostDispatch.active.gameKey or "boost") == "boost" then
                boostOrd = p1.boostDispatch.active
            end
        end
        local selHeat = Market.GetGameHeatSummary(s, selectedKey_)
        if g.currencyKey then
            refs.deckRateTag:SetText(string.format("%s¥%.2f · 单价%.2fx", g.currencyShort, Market.GetPrice(s, g.currencyKey), selHeat.boomMul or 1.0))
        elseif selectedKey_ == "boost" then
            local remMin = Work.GetBoostOrderRemainingMin(s)
            if boostOrd and remMin then
                local prefix = (boostOrd.tier == "gamble") and "包赔单" or ((boostOrd.tier == "whale") and "大老板" or "限时单")
                refs.deckRateTag:SetText(string.format("%s 剩%d分 · %.2fx", prefix, remMin, selHeat.boomMul or 1.0))
            else
                refs.deckRateTag:SetText(string.format("今日单价 %.2fx", selHeat.boomMul or 1.0))
            end
        else
            refs.deckRateTag:SetText(string.format("今日单价 %.2fx · 现金", selHeat.boomMul or 1.0))
        end
        if selectedKey_ == "boost" then
            if boostOrd and boostOrd.tier == "gamble" then
                refs.deckMultiTag:SetText("输赔押金")
                refs.deckMultiTag:SetFontColor(UITheme.C.red)
            elseif boostOrd and boostOrd.tier == "whale" then
                refs.deckMultiTag:SetText("大老板单")
                refs.deckMultiTag:SetFontColor(UITheme.C.gold)
            elseif boostOrd then
                refs.deckMultiTag:SetText("限时单")
                refs.deckMultiTag:SetFontColor(UITheme.C.amber)
            else
                refs.deckMultiTag:SetText("QQ派单")
                refs.deckMultiTag:SetFontColor(UITheme.C.amber)
            end
        else
            refs.deckMultiTag:SetText(g.exclusive and "独占" or (g.multiMode == "multi" and ("≤" .. (g.maxSame or 2) .. "窗") or "单开"))
            refs.deckMultiTag:SetFontColor(g.exclusive and UITheme.C.red or UITheme.C.amber)
        end

        refs.featBadge:SetText("★ " .. (g.featureTag or g.tag or ""))
        refs.deckSkillLbl:SetText(string.format("熟练 %d/100", skVal))
        refs.featDesc:SetText(g.featureSummary or g.desc or "")

        if refs._skillBarFill then
            refs._skillBarFill:SetStyle({ width = tostring(math.max(4, skVal)) .. "%" })
        end
        if selectedKey_ == "boost" then
            local ord = boostOrd
            if ord then
                local winPct = floor(Work.CalcBoostWinRate(s, ord, false) * 100 + 0.5)
                if ord.tier == "gamble" then
                    refs.skillScalingLbl:SetText(string.format("押¥%d(成退败赔) 赚¥%d · %d%%", ord.deposit, ord.reward, winPct))
                    refs.skillScalingLbl:SetFontColor(UITheme.C.red)
                elseif ord.tier == "whale" then
                    refs.skillScalingLbl:SetText(string.format("%s · 押¥%d(成退败赔) 赚¥%d · %d%%", ord.priceNote or "大老板", ord.deposit, ord.reward, winPct))
                    refs.skillScalingLbl:SetFontColor(UITheme.C.gold)
                else
                    refs.skillScalingLbl:SetText(string.format("押¥%d(成退败赔) 赚¥%d · %d%%", ord.deposit, ord.reward, winPct))
                    refs.skillScalingLbl:SetFontColor(UITheme.C.cyan)
                end
            else
                refs.skillScalingLbl:SetText("去企鹅QQ盯飞姐派单")
                refs.skillScalingLbl:SetFontColor(UITheme.C.cyan)
            end
        else
            refs.skillScalingLbl:SetFontColor(UITheme.C.cyan)
            if selectedKey_ == "raid" then
                local mulNow = 0.42 + (skVal / 100) * 1.38
                local redPct = 3.2 + skVal * 0.025
                refs.skillScalingLbl:SetText(string.format("倍率 %.2fx · 大红 %.1f%%", mulNow, redPct))
            elseif selectedKey_ == "gold" then
                refs.skillScalingLbl:SetText(string.format("熟练 +%d%% · 60分/轮", floor(skVal * 0.65)))
            elseif selectedKey_ == "account" then
                local accCost, hasDisc = Work.GetAccountBuyCost(s)
                refs.skillScalingLbl:SetText(string.format("号组 %d/2 · ¥%d · 90分/轮", p1.accountTeams or 0, accCost))
            elseif selectedKey_ == "private" then
                refs.skillScalingLbl:SetText(string.format("赞助¥800 · %s", (p1.privateInvest or 0) > 0 and "已进服" or "未进服"))
            else
                local fans = p1.companionFans or 0
                local tier = Work.GetCompanionTier(fans)
                refs.skillScalingLbl:SetText(string.format("粉丝 %d · %s", fans, tier.label))
            end
        end

        local pr = g.practice
        if pr then
            local costTxt = (pr.cost or 0) > 0 and ("¥" .. pr.cost) or "免费"
            refs.practiceName:SetText(string.format("%s (%s · 精%d 熟+%d)", pr.name, costTxt, pr.en or 0, pr.skillGain or 0))
            refs.practiceBtn:SetBtnDisabled(p1.st.en < 15 or s.cash < (pr.cost or 0))
        end

        local canOpen, blockReason = Work.CanOpenWindow(s, selectedKey_)
        local hasWaitingCrewBoost = false
        if selectedKey_ == "boost" and p1.pcOnline and p1.crew then
            for _, ao in ipairs(p1.crew.acceptedOrders or {}) do
                if ao.gameKey == "boost" and ao.status == "waiting" then hasWaitingCrewBoost = true; break end
            end
        end
        if hasWaitingCrewBoost then canOpen = true end
        local canForceBoost = (not canOpen) and selectedKey_ == "boost" and p1.pcOnline
            and (boostOrd ~= nil)
            and (Work.CountSingleModeWindows(s) > 0 or Work.CountWindows(s, "raid") > 0 or #wins >= (Games.MAX_WINDOWS or 4))
            and (p1.st.en >= 10 and p1.st.fu > 5 and p1.st.he >= 20)
        refs.startBtnBg:SetDisabled((not canOpen) and (not canForceBoost))
        if canForceBoost then
            local ord = boostOrd
            if ord and ord.tier == "gamble" then
                refs.startBtnIcon:SetKind("shield")
                refs.startBtnLbl:SetText(string.format("强切接包赔 · 押¥%d", ord.deposit))
            else
                refs.startBtnIcon:SetKind("bolt")
                refs.startBtnLbl:SetText(string.format("强切抢单 · 赚¥%d", (ord and ord.reward) or 68))
            end
            refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetFontColor({ 46, 22, 4, 255 })
        elseif not canOpen then
            refs.startBtnIcon:SetVisible(false)
            refs.startBtnLbl:SetText(blockReason or "当前无法多开")
            refs.startBtnLbl:SetFontColor(UITheme.C.textDim)
        elseif selectedKey_ == "boost" and boostOrd then
            local ord = boostOrd
            if ord.tier == "gamble" then
                refs.startBtnIcon:SetKind("shield")
                refs.startBtnLbl:SetText(string.format("接包赔 · 押¥%d赚¥%d", ord.deposit, ord.reward))
            elseif ord.tier == "whale" then
                refs.startBtnIcon:SetKind("diamond")
                refs.startBtnLbl:SetText(string.format("抢肥单 · 赚¥%d", ord.reward))
            else
                refs.startBtnIcon:SetKind("flame")
                refs.startBtnLbl:SetText(string.format("抢急单 · 赚¥%d", ord.reward))
            end
            refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetFontColor({ 46, 22, 4, 255 })
        elseif selectedKey_ == "account" and Work.CountWindows(s, "account") >= (p1.accountTeams or 0) then
            local accCost = Work.GetAccountBuyCost(s)
            refs.startBtnIcon:SetKind("play")
            refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetText(string.format("买号开刷 · ¥%d", accCost))
            refs.startBtnLbl:SetFontColor({ 46, 22, 4, 255 })
        elseif selectedKey_ == "private" and (p1.privateInvest or 0) == 0 then
            refs.startBtnIcon:SetKind("play")
            refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetText("赞助进服 · ¥800")
            refs.startBtnLbl:SetFontColor({ 46, 22, 4, 255 })
        elseif #wins > 0 then
            refs.startBtnIcon:SetKind("play")
            refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetText(string.format("新建窗%d · %s", #wins + 1, g.short))
            refs.startBtnLbl:SetFontColor({ 46, 22, 4, 255 })
        else
            refs.startBtnIcon:SetKind("play")
            refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetText("启动 " .. g.short)
            refs.startBtnLbl:SetFontColor({ 46, 22, 4, 255 })
        end
        refs.hideActionLbl:SetText(hasAnyWork and "后台挂机 ›" or "离开电脑 ›")
    else
        local actKey = (actWin and actWin.key) or p1.activity or selectedKey_
        local actG = Games.Get(actKey)
        local effPct = floor(Needs.Efficiency(s) * 100 + 0.5)
        local winEff, fpsTxt = Work.WindowEfficiency(s)
        local winEffPct = floor(winEff * 100 + 0.5)

        refs.liveClientIcon:SetSource("Textures/" .. actG.icon, 1.0)
        refs.liveClientTitle:SetText(actG.name)

        refs.liveClockLbl:SetText(string.format("LIVE %s · %s", Clock.FormatTime(s.minute or 0), fpsTxt or "60 FPS"))
        refs.liveSeatCashLbl:SetText((#wins > 0) and string.format("窗%d/%d", actIdx or 1, #wins) or "运行中")
        refs.liveSeatCashLbl:SetFontColor(UITheme.C.green)

        local winGold = actWin and actWin.sessionGold or p1.sessionGold or 0
        local winCash = actWin and actWin.sessionCash or p1.sessionCash or 0
        local squadTag = ""
        if (p1.buddySlicesLeft or 0) > 0 and p1.activeBuddy and Npcs.BuddyMatchesGame(p1.activeBuddy, actKey) then
            local bCfg = Npcs.BUDDIES[p1.activeBuddy]
            if bCfg then
                squadTag = string.format(" · 组队%s+%d%%(%d分)", bCfg.name, floor((bCfg.squadBonus or 0.22) * 100), p1.buddySlicesLeft * 30)
            end
        end
        local roundTag = ""
        if actWin then
            local elMin, totMin, ratio = Work.GetWindowProgress(actWin)
            local pct = floor(ratio * 100 + 0.5)
            local remMin = math.max(0, totMin - elMin)
            if actKey == "boost" then
                refs.liveCycleLbl:SetText(string.format("交单进度 %d/%d分 · 剩%d分", elMin, totMin, remMin))
                refs.liveCyclePctLbl:SetText(string.format("%d%% · 成退败赔", pct))
                refs.liveCycleBar:SetProgress(ratio, { 255, 198, 72 })
                roundTag = string.format(" · 剩%d分", remMin)
            else
                refs.liveCycleLbl:SetText(string.format("本轮进度 %d/%d分 · 剩%d分", elMin, totMin, remMin))
                refs.liveCyclePctLbl:SetText(string.format("%d%% · 满轮结算", pct))
                refs.liveCycleBar:SetProgress(ratio, { 72, 226, 208 })
                roundTag = string.format(" · 本轮%d/%d分", elMin, totMin)
            end
        else
            refs.liveCycleLbl:SetText("本轮进度 0/60分")
            refs.liveCyclePctLbl:SetText("0%")
            refs.liveCycleBar:SetProgress(0, { 72, 226, 208 })
        end
        local pb = Browser.GetPeripheralBonuses(s)
        local periphTag = ((pb.effBonus or 0) > 0) and string.format("(+%.0f%%)", pb.effBonus * 100) or ""
        refs.liveEffSubLbl:SetText(string.format("效%d%%%s · 窗%d%%%s%s", effPct, periphTag, winEffPct, roundTag, squadTag))

        local actHeat = Market.GetGameHeatSummary(s, actG.key)
        if actG.key == "gold" or actG.key == "raid" or actG.key == "private" then
            local cName = actG.currencyName or "游戏币"
            local cBal = Market.GetWallet(s, actG.key)
            local cPrice = Market.GetPrice(s, actG.key)
            local cTrend = Market.GetTrend(s, actG.key)
            local cVal = cBal * cPrice
            refs.liveHeroImg:SetSource(COIN_TEX, 1.0)
            refs.liveYieldIcon:SetVisible(false)
            refs.liveYieldLbl:SetText(string.format("+%.1f万 %s", winGold, cName))
            refs.liveYieldLbl:SetFontColor(UITheme.C.gold)
            refs.liveEstValLbl:SetText(string.format("估值 ≈ ¥%.1f · 库存 %.1f万", cVal, cBal))
            refs.liveRateLbl:SetText(string.format("汇¥%.2f · 产%.2fx · %s", cPrice, actHeat.boomMul or 1.0, actHeat.tag))
            refs.liveRateLbl:SetFontColor(actHeat.tone == "red" and UITheme.C.red or (actHeat.tone == "gold" and UITheme.C.gold or UITheme.C.green))
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("出金")
            refs.cashOutLbl:SetFontColor({ 46, 22, 4, 255 })
        elseif actG.key == "account" then
            refs.liveHeroImg:SetSource("Textures/ui_hd/icons/cash.png", 1.0)
            refs.liveYieldIcon:SetVisible(false)
            refs.liveYieldLbl:SetText(string.format("本窗 +¥%.0f", winCash))
            refs.liveYieldLbl:SetFontColor(UITheme.C.green)
            refs.liveEstValLbl:SetText(string.format("五开组 %d/2 · 日常高薪", p1.accountTeams or 1))
            refs.liveRateLbl:SetText(string.format("概率出神装 · 熟练 %d/100", floor(p1.skill[actG.key] or 5)))
            refs.liveRateLbl:SetFontColor(UITheme.C.cyan)
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("切游戏")
            refs.cashOutLbl:SetFontColor({ 46, 22, 4, 255 })
        elseif actG.key == "companion" then
            local fans = p1.companionFans or 0
            local tier = Work.GetCompanionTier(fans)
            refs.liveHeroImg:SetSource("Textures/ui_hd/icons/cash.png", 1.0)
            refs.liveYieldIcon:SetVisible(false)
            refs.liveYieldLbl:SetText(string.format("本窗 +¥%.0f", winCash))
            refs.liveYieldLbl:SetFontColor(UITheme.C.green)
            refs.liveEstValLbl:SetText(string.format("粉丝 %d · %s", fans, tier.label))
            refs.liveRateLbl:SetText(tier.nextFans and string.format("距下档打赏差 %d 粉", tier.nextFans - fans) or "头部人气 · 大哥常驻")
            refs.liveRateLbl:SetFontColor(UITheme.C.cyan)
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("切游戏")
            refs.cashOutLbl:SetFontColor({ 46, 22, 4, 255 })
        elseif actG.key == "boost" then
            local bTier = (actWin and actWin.boostTier) or p1.boostTier or "normal"
            local bDep = (actWin and actWin.boostDeposit) or p1.boostDeposit or 35
            local bRew = (actWin and actWin.boostReward) or p1.boostReward or 68
            local bSquad = (p1.buddySlicesLeft or 0) > 0 and p1.activeBuddy and Npcs.BuddyMatchesGame(p1.activeBuddy, "boost")
            local bWinPct = floor(Work.CalcBoostWinRate(s, actWin or p1, bSquad) * 100 + 0.5)
            refs.liveHeroImg:SetSource("Textures/ui_hd/icons/cash.png", 1.0)
            refs.liveYieldIcon:SetKind(bTier == "gamble" and "shield" or (bTier == "whale" and "diamond" or "flame"))
            refs.liveYieldIcon:SetVisible(true)
            refs.liveYieldLbl:SetText(string.format("%s · +¥%d", bTier == "gamble" and "包赔硬单" or (bTier == "whale" and "大老板" or "急单"), bRew))
            refs.liveYieldLbl:SetFontColor(bTier == "gamble" and UITheme.C.red or (bTier == "whale" and UITheme.C.gold or UITheme.C.green))
            refs.liveEstValLbl:SetText(string.format("押¥%d(成退败赔) · 约%d分交单", bDep, actWin and (actWin.totalMin or 120) or 120))
            refs.liveRateLbl:SetText(string.format("胜率 %d%% · 熟练 %d/100", bWinPct, floor(p1.skill.boost or 5)))
            refs.liveRateLbl:SetFontColor(bWinPct >= 75 and UITheme.C.green or (bWinPct >= 55 and UITheme.C.amber or UITheme.C.red))
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("切游戏")
            refs.cashOutLbl:SetFontColor({ 46, 22, 4, 255 })
        else
            refs.liveHeroImg:SetSource("Textures/ui_hd/icons/cash.png", 1.0)
            refs.liveYieldIcon:SetVisible(false)
            refs.liveYieldLbl:SetText(string.format("本窗 +¥%.0f", winCash))
            refs.liveYieldLbl:SetFontColor(UITheme.C.green)
            refs.liveEstValLbl:SetText("现金直结 · 实时到账")
            refs.liveRateLbl:SetText(string.format("熟练 %d/100", floor(p1.skill[actG.key] or 5)))
            refs.liveRateLbl:SetFontColor(UITheme.C.cyan)
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("切游戏")
            refs.cashOutLbl:SetFontColor({ 46, 22, 4, 255 })
        end

        local trash = p1.deskTrash or 0
        if refs.liveCleanDeskBtn then
            refs.liveCleanDeskBtn:SetVariant(trash > 0 and "gold" or "slate")
            refs.liveCleanDeskBtn:SetLabel(trash > 0 and ("清桌(" .. trash .. ")") or "桌面净")
        end
        local lagProne = (seatCfg and seatCfg.lagProne == true)
        local lag = lagProne and (p1.hallLagActive == true)
        setVis(refs.fixLagBtn, lagProne)
        setVis(refs.liveEnvBadgeLbl, not lagProne)
        if lagProne then
            refs.fixLagBtn:SetVariant(lag and "danger" or "slate")
            refs.fixLagBtn:SetLabel(lag and "卡顿·清内存" or "清内存")
        else
            refs.liveEnvBadgeLbl:SetText((seatCfg and seatCfg.hwLabel) or "高配·免清内存")
        end

        local logs = (actWin and actWin.sessionLogs) or p1.sessionLogs or {}
        for i = 1, 3 do
            refs.liveLogLbls[i]:SetText(logs[i] or (i == 1 and "正在同步当前窗口实时战况..." or ""))
        end

        local chatList = Npcs.CAFE_CHATTER or {}
        local chatIdx = (floor((s.minute or 0) / 15) % max(1, #chatList)) + 1
        refs.ambientChatterLbl:SetText("[邻桌] " .. (chatList[chatIdx] or ""))
        refs.hideActionLbl:SetText("后台挂机 ›")
    end
end

return PcDesktopModal
