-- ============================================================================
-- PcDesktopModal: 商业级一体底板 + 破框实体配件 + 柔边玻璃电脑模拟弹窗
--   * 整窗尺寸放大至 376×608（严格锁定高度 0 跳动，390×844 与 360×667 双屏完美适配）
--   * 底层整张无字氛围底板 pc_shell_bg.png（自带暗夜网吧光晕与底部RGB机械键盘）
--   * 破框透明配件：左热气泡面桶 pc_prop_noodle、右冰镇可乐 pc_prop_cola、左下苏晚晴探头肖像、金币堆主视觉
--   * 全套功能保留：多开实机缩略图切换（≤4窗）、文件管理器、企鹅QQ、网抑云听歌、清桌面、防卡顿、直接去出金
-- ============================================================================
local UI = require("urhox-libs/UI")
local Games = require("config/Games")
local Seats = require("config/Seats")
local Npcs = require("config/Npcs")
local Clock = require("core/Clock")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
local Market = require("phase1/Market")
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

local SHELL_TEX   = "Textures/ui_hd/pc/pc_shell_bg.png"
local COIN_TEX    = "Textures/ui_hd/pc/pc_coin_pile.png"
local NOODLE_TEX  = "Textures/ui_hd/pc/pc_prop_noodle.png"
local COLA_TEX    = "Textures/ui_hd/pc/pc_prop_cola.png"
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
-- 1. 底层无字一体氛围底板（376×608 整窗无缝融合，自带磨砂玻璃外框与底部键盘）
-- ============================================================================
local PcShellBackdrop = UI.Widget:Extend("PcShellBackdrop")
function PcShellBackdrop:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function PcShellBackdrop:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, 16)
    nvgFillColor(nvg, nvgRGBA(8, 12, 24, 245))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, SHELL_TEX, l.x, l.y, l.w, l.h, 0.98, "cover")
    -- 内层柔和极微玻璃暗罩确保所有文字对比度
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 14, l.y + 18, l.w - 28, l.h - 62, 10)
    nvgFillColor(nvg, nvgRGBA(8, 13, 28, 118))
    nvgFill(nvg)
    nvgRestore(nvg)
end

-- ============================================================================
-- 2. 柔边磨砂玻璃面板（克制细边 12%-24% 透明，杜绝廉价工程粗亮框）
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
    local r = 8

    local topCol = nvgRGBA(18, 28, 52, 168)
    local botCol = nvgRGBA(10, 16, 32, 196)
    local rimCol = nvgRGBA(120, 178, 255, 42)
    local rimW = 1.0

    if self._tone == "hero" then
        topCol = nvgRGBA(24, 34, 58, 182)
        botCol = nvgRGBA(13, 18, 34, 210)
        rimCol = nvgRGBA(255, 210, 115, 78)
    elseif self._tone == "btn_blue" then
        topCol = nvgRGBA(32, 54, 92, 198)
        botCol = nvgRGBA(18, 30, 56, 216)
        rimCol = nvgRGBA(110, 190, 255, 86)
    elseif self._tone == "btn_teal" then
        topCol = nvgRGBA(24, 62, 78, 198)
        botCol = nvgRGBA(14, 36, 48, 216)
        rimCol = nvgRGBA(92, 224, 212, 82)
    elseif self._tone == "btn_red" then
        topCol = nvgRGBA(78, 26, 36, 196)
        botCol = nvgRGBA(46, 14, 22, 218)
        rimCol = nvgRGBA(246, 102, 118, 92)
    elseif self._selected then
        topCol = nvgRGBA(36, 54, 88, 210)
        botCol = nvgRGBA(18, 28, 52, 225)
        rimCol = nvgRGBA(255, 208, 92, 215)
        rimW = 1.4
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h, topCol, botCol))
    nvgFill(nvg)

    -- 顶部 1px 玻璃漫反光
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, y + 0.9)
    nvgLineTo(nvg, x + w - r, y + 0.9)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(240, 248, 255, self._selected and 85 or 36))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, rimW)
    nvgStrokeColor(nvg, rimCol)
    nvgStroke(nvg)
end

-- ============================================================================
-- 3. 鎏金主视觉高光按钮（「去出金 »」 / 「▶ 启动游戏」）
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
    local r = 9

    if not self._disabled then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 3, y - 2, w + 6, h + 5, r + 3)
        nvgFillColor(nvg, nvgRGBA(255, 190, 56, 48))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    if self._disabled then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(44, 52, 72, 220), nvgRGBA(26, 32, 46, 235)))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(255, 226, 118, 255), nvgRGBA(224, 154, 34, 255)))
    end
    nvgFill(nvg)

    if not self._disabled then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 1.5, w - 4, h * 0.42, r - 2)
        nvgFillColor(nvg, nvgRGBA(255, 250, 225, 86))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, r)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, self._disabled and nvgRGBA(120, 140, 175, 95) or nvgRGBA(255, 245, 185, 235))
    nvgStroke(nvg)
end

-- ============================================================================
-- 4. 多开实机缩略图窗签背景（带游戏实景缩略图 + 选中亮金柔光边）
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
end
function ThumbTabBg:SetState(tex, sel)
    self._tex = tex or SCENE_TEX.gold
    self._sel = not not sel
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
    UITheme.DrawImageFit(nvg, self._tex, x + 1, y + 1, w - 2, h - 2, self._sel and 0.96 or 0.62, "cover")
    -- 底部渐隐保证短游戏名对比度
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - 22, w, 22)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h - 22, x, y + h,
        nvgRGBA(8, 12, 24, 0), nvgRGBA(8, 12, 24, 232)))
    nvgFill(nvg)
    nvgRestore(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.7, y + 0.7, w - 1.4, h - 1.4, r)
    nvgStrokeWidth(nvg, self._sel and 1.6 or 1.0)
    nvgStrokeColor(nvg, self._sel and nvgRGBA(255, 212, 92, 245) or nvgRGBA(120, 175, 245, 75))
    nvgStroke(nvg)
end

-- ============================================================================
-- 5. 破框透明件矢量直出控件
-- ============================================================================
local PropArtWidget = UI.Widget:Extend("PcPropArtWidget")
function PropArtWidget:Init(props)
    props = props or {}
    local src = props.src or ""
    props.src = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self._src = src
    self._alpha = 1.0
end
function PropArtWidget:SetSource(src, alpha)
    self._src = src or ""
    if alpha then self._alpha = alpha end
end
function PropArtWidget:Render(nvg)
    if not self._src or self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, self._alpha, "contain")
end

-- ============================================================================
-- 6. 极简向量小图标（目录 / QQ / 音乐 / 吧台）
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
    elseif k == "bar" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + w * 0.20, y + h * 0.30, w * 0.60, h * 0.46, 3)
        nvgFillColor(nvg, nvgRGBA(88, 212, 255, 235))
        nvgFill(nvg)
    end
end

-- ============================================================================
-- 7. 桌面图标选框底色（含快捷方式小箭头）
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
    self._locked = false
end
function DesktopIconBg:SetStateFlags(sel, run, locked)
    self._selected = not not sel
    self._running = not not run
    self._locked = not not locked
end
function DesktopIconBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h

    if self._selected then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 1, w - 4, h - 2, 6)
        nvgFillColor(nvg, nvgRGBA(58, 155, 245, 72))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(255, 210, 92, 210))
        nvgStroke(nvg)
    elseif self._running then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 1, w - 4, h - 2, 6)
        nvgFillColor(nvg, nvgRGBA(40, 180, 125, 42))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(88, 240, 165, 145))
        nvgStroke(nvg)
    end

    if not self._locked then
        local bx, by = x + w * 0.5 - 24, y + 38
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, by, 10, 10, 2)
        nvgFillColor(nvg, nvgRGBA(242, 246, 255, 232))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, bx + 2.5, by + 7.5)
        nvgLineTo(nvg, bx + 7.5, by + 2.5)
        nvgLineTo(nvg, bx + 4, by + 2.5)
        nvgMoveTo(nvg, bx + 7.5, by + 2.5)
        nvgLineTo(nvg, bx + 7.5, by + 6)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(24, 92, 195, 245))
        nvgStroke(nvg)
    end
end

-- ============================================================================
-- 8. NanoVG 实机游戏画面监视器（大图高清晰 + 计费悬浮条 + 困倦暗角）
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
    local rx, ry, rr = x + w - 38, y + 48, 22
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
    nvgText(nvg, x + w - 10, y + 32, string.format("巅峰推塔中 · 剩 %d分交单", leftM), nil)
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
    local win, activeIdx = Work.GetActiveWindow(s)
    local act = (win and win.key) or (s and s.p1 and s.p1.activity) or "gold"
    local seatId = (s and s.p1 and s.p1.seat) or "hall"
    local cash = (s and s.cash) or 0
    local en = (s and s.p1 and s.p1.st and s.p1.st.en) or 80

    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)

    UITheme.DrawImageFit(nvg, SCENE_TEX[act] or SCENE_TEX.gold, l.x, l.y, l.w, l.h, 1.0, "cover")
    if seatId == "hall" then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillColor(nvg, nvgRGBA(255, 196, 108, 14))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, 32)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + 32,
        nvgRGBA(6, 10, 22, 188), nvgRGBA(6, 10, 22, 0)))
    nvgFill(nvg)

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

    -- LIVE 状态与机位余额悬浮条
    local blink = sin(self.t * 4.5) > -0.2
    nvgBeginPath(nvg)
    nvgCircle(nvg, l.x + 12, l.y + 13, 3.4)
    nvgFillColor(nvg, blink and nvgRGBA(255, 84, 96, 245) or nvgRGBA(110, 40, 50, 180))
    nvgFill(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 10)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(240, 248, 255, 242))
    local clk = s and Clock.FormatTime(s.minute or 0) or "18:00"
    local winsCnt = s and Work.CountWindows(s) or 0
    local _, fpsTxt = Work.WindowEfficiency(s)
    local tagStr = (winsCnt > 0) and string.format(" · 窗%d/%d · %s", activeIdx or 1, winsCnt, fpsTxt) or " · 实机画面"
    nvgText(nvg, l.x + 19, l.y + 13, "LIVE " .. clk .. tagStr, nil)

    local lowCash = cash < 15
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + l.w - 114, l.y + 5, 108, 17, 4)
    nvgFillColor(nvg, nvgRGBA(8, 13, 25, 200))
    nvgFill(nvg)
    nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
    nvgFontSize(nvg, 9.5)
    nvgFillColor(nvg, lowCash and nvgRGBA(255, 102, 108, 245) or nvgRGBA(135, 232, 185, 240))
    local seatNo = (s and s.p1 and s.p1.seatNo) or 38
    nvgText(nvg, l.x + l.w - 10, l.y + 13.5, string.format("%d号机 · 余¥%.0f", seatNo, cash), nil)

    nvgRestore(nvg)
end

-- ============================================================================
-- Modal 主体状态与整套大版面 UI 构建（376×608 严锁高度，0 跳变）
-- ============================================================================
local stateRef = nil
local actionsRef = {}
local overlay_ = nil
local isOpen_ = false
local viewMode_ = "desktop"   -- "desktop" | "live"
local subView_ = "explorer"   -- "explorer" | "qq"
local selectedKey_ = "gold"
local selectedQqId_ = "teacher"

local liveView_ = nil
local desktopView_ = nil
local liveCanvas_ = nil

local refs = {
    winTabs = {},
    addWinBtn = nil,
    addWinBox = nil,
    addWinLbl = nil,
    folderTabBtn = nil,
    folderTabBox = nil,

    railGameBtn = nil,
    railQqBtn = nil,
    railQqDot = nil,
    railBgmBtn = nil,
    railBgmLbl = nil,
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
    startBtnLbl = nil,

    liveClientIcon = nil,
    liveClientTitle = nil,
    liveHeroImg = nil,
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

    hideActionLbl = nil,
    stopActionBtn = nil,
    stopActionLbl = nil,
    noodleProp = nil,
    colaProp = nil,
}

local function setVis(w, vis)
    if not w then return end
    w:SetVisible(vis)
    w:SetStyle({ display = vis and "flex" or "none" })
end

function PcDesktopModal.Build(getStateFn, actions)
    stateRef = getStateFn
    actionsRef = actions or {}

    -- A. 顶部多开实机缩略图切换条 (height = 56 FIXED)
    local topBarKids = {}
    for wIdx = 1, 4 do
        local thumbBg = ThumbTabBg {}
        local tLbl = UI.Label {
            text = "窗口" .. wIdx, fontSize = 9.5, fontWeight = "bold", color = UITheme.C.white,
            width = "100%", height = 14, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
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
            paddingHorizontal = 4, paddingBottom = 3, flexDirection = "column", justifyContent = "flex-end",
            borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
            children = { thumbBg, tLbl, closeTiny },
            onClick = function()
                if actionsRef.onSwitchWindow then actionsRef.onSwitchWindow(wIdx) end
                viewMode_ = "live"
                PcDesktopModal.Refresh()
            end,
        }
        refs.winTabs[wIdx] = { panel = tabCard, bg = thumbBg, lbl = tLbl }
        topBarKids[#topBarKids + 1] = tabCard
    end

    refs.addWinBox = SoftGlassBox { tone = "slate" }
    refs.addWinLbl = UI.Label {
        text = "+ 新建", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.addWinBtn = UI.Panel {
        flexGrow = 0.9, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 54,
        justifyContent = "center", alignItems = "center", paddingHorizontal = 4,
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
        width = 64, height = 54, flexShrink = 0, paddingVertical = 5, paddingHorizontal = 3, gap = 2,
        flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.folderTabBox,
            PcMiniIcon { kind = "folder", width = 22, height = 18 },
            UI.Label { text = "游戏文件夹", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", textAlign = "center", whiteSpace = "nowrap" },
        },
        onClick = function()
            Audio.Play("wb_click")
            viewMode_ = "desktop"
            subView_ = "explorer"
            PcDesktopModal.Refresh()
        end,
    }
    topBarKids[#topBarKids + 1] = refs.folderTabBtn

    local topStrip = UI.Row {
        width = "100%", height = 56, flexShrink = 0, gap = 5, alignItems = "center",
        children = topBarKids,
    }

    -- B. LIVE 运行全套主视图 (height = 422 FIXED)
    refs.liveClientIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/game_dungeon.png", width = 18, height = 18 }
    refs.liveClientTitle = UI.Label {
        text = "《三角行动：摸金》", fontSize = 13, fontWeight = "bold", color = UITheme.C.white,
        height = 18, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local liveTopBar = UI.Row {
        width = "100%", height = 24, flexShrink = 0, paddingHorizontal = 4, gap = 6, alignItems = "center",
        children = {
            refs.liveClientIcon,
            refs.liveClientTitle,
            UI.Panel {
                width = 24, height = 22, justifyContent = "center", alignItems = "center",
                borderRadius = 6, backgroundColor = { 30, 44, 72, 185 },
                children = { UI.Label { text = "×", fontSize = 13, color = UITheme.C.text } },
                onClick = function() Audio.Play("wb_click"); PcDesktopModal.Close() end,
            },
        },
    }

    liveCanvas_ = PcGameCanvas { width = "100%", height = 176, getState = stateRef }
    local gameScreenBox = UI.Panel {
        width = "100%", height = 176, flexShrink = 0, borderRadius = 8, overflow = "hidden",
        children = { liveCanvas_ },
    }

    -- 金币堆 + 大字产出 + 汇价 + 鎏金「出金 »」按钮 (height = 94)
    refs.liveHeroImg = PropArtWidget { src = COIN_TEX, width = 62, height = 62, flexShrink = 0 }
    refs.liveYieldLbl = UI.Label {
        text = "+6.4万哈夫摸金币", fontSize = 14.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", height = 20, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveEstValLbl = UI.Label {
        text = "库存 6.4万 · ≈¥9.2", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text,
        width = "100%", height = 16, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveRateLbl = UI.Label {
        text = "汇价 ¥1.42/万 · 摸金热潮↑", fontSize = 10.5, color = UITheme.C.green,
        width = "100%", height = 15, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveEffSubLbl = UI.Label {
        text = "效72% · 多开100% · 裸装跑刀", fontSize = 9, color = UITheme.C.textSub,
        width = "100%", height = 14, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.cashOutBg = GoldGlowBtnBg {}
    refs.cashOutLbl = UI.Label {
        text = "出金 »", fontSize = 12.5, fontWeight = "bold", color = { 46, 22, 4, 255 },
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.cashOutBtn = UI.Panel {
        width = 74, height = 38, flexShrink = 0, justifyContent = "center", alignItems = "center",
        paddingHorizontal = 3, borderWidth = 0, backgroundColor = UITheme.C.transparent,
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
        width = "100%", height = 94, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 6, gap = 6,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "hero" },
            refs.liveHeroImg,
            UI.Column {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, gap = 1, justifyContent = "center",
                children = { refs.liveYieldLbl, refs.liveEstValLbl, refs.liveRateLbl, refs.liveEffSubLbl },
            },
            refs.cashOutBtn,
        },
    }

    -- 实时战绩卡 (height = 110)
    refs.liveLogHeadLbl = UI.Label {
        text = "实时战绩", fontSize = 12, fontWeight = "bold", color = UITheme.C.text,
        height = 17, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap",
    }
    refs.liveEnvBadgeLbl = UI.Label {
        text = "深夜 · 网吧人多", fontSize = 10, color = UITheme.C.cyan,
        height = 16, whiteSpace = "nowrap",
    }
    refs.fixLagBtn = UITheme.Button {
        text = "⚠ 老机卡顿·清内存", variant = "gold", width = 106, height = 18, fontSize = 8.5,
        paddingHorizontal = 4, paddingBottom = 1,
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
        text = "", fontSize = 9.5, height = 15, color = UITheme.C.amber,
        width = "100%", flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local liveLogCard = UI.Panel {
        width = "100%", height = 110, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 8, gap = 3,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "slate" },
            UI.Row {
                width = "100%", height = 18, flexShrink = 0, alignItems = "center", gap = 6,
                children = { refs.liveLogHeadLbl, refs.liveEnvBadgeLbl, refs.fixLagBtn },
            },
            refs.liveLogLbls[1],
            refs.liveLogLbls[2],
            refs.liveLogLbls[3],
            refs.ambientChatterLbl,
        },
    }

    liveView_ = UI.Column {
        width = "100%", height = 422, flexShrink = 0, gap = 6,
        children = { liveTopBar, gameScreenBox, currencyHeroCard, liveLogCard },
    }

    -- C. 游戏文件夹 / 企鹅 QQ 桌面视图 (height = 422 FIXED)
    refs.railGameBtn = UI.Panel {
        width = 48, height = 50, gap = 2, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 6, backgroundColor = { 58, 155, 245, 58 },
        children = {
            PcMiniIcon { kind = "folder", width = 22, height = 20 },
            UI.Label { text = "游戏", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
        },
        onClick = function() Audio.Play("wb_click"); subView_ = "explorer"; PcDesktopModal.Refresh() end,
    }
    refs.railQqDot = UITheme.RedDot { right = 4, top = 2 }
    refs.railQqBtn = UI.Panel {
        width = 48, height = 50, gap = 2, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 6, overflow = "visible",
        children = {
            PcMiniIcon { kind = "qq", width = 22, height = 20 },
            UI.Label { text = "企鹅QQ", fontSize = 9.5, color = UITheme.C.white, whiteSpace = "nowrap" },
            refs.railQqDot,
        },
        onClick = function() Audio.Play("wb_click"); subView_ = "qq"; PcDesktopModal.Refresh() end,
    }
    refs.railBgmLbl = UI.Label { text = "听歌", fontSize = 9.5, color = UITheme.C.white, whiteSpace = "nowrap" }
    refs.railBgmBtn = UI.Panel {
        width = 48, height = 50, gap = 2, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 6,
        children = {
            PcMiniIcon { kind = "bgm", width = 22, height = 20 },
            refs.railBgmLbl,
        },
        onClick = function() if actionsRef.onToggleBgm then actionsRef.onToggleBgm() end; PcDesktopModal.Refresh() end,
    }
    refs.cleanTrashBtn = UITheme.Button {
        text = "清桌面", variant = "green", width = 48, height = 42, fontSize = 9, paddingHorizontal = 2,
        onClick = function() if actionsRef.onCleanTrash then actionsRef.onCleanTrash() end; PcDesktopModal.Refresh() end,
    }

    local desktopRail = UI.Column {
        width = 50, height = 234, flexShrink = 0, justifyContent = "space-between", alignItems = "center",
        children = { refs.railGameBtn, refs.railQqBtn, refs.railBgmBtn, refs.cleanTrashBtn },
    }

    -- 3×2 游戏 .exe 大图标网格
    local exeRows = {}
    for rowIdx = 1, 2 do
        local rowKids = {}
        for colIdx = 1, 3 do
            local idx = (rowIdx - 1) * 3 + colIdx
            local gKey = Games.ORDER[idx]
            local g = Games.Get(gKey)
            local iconBg = DesktopIconBg {}
            local icon = UITheme.HDImage { src = "Textures/" .. g.icon, width = 50, height = 50 }
            local nameLbl = UI.Label {
                text = g.short .. ".exe", fontSize = 9.5, fontWeight = "bold",
                color = UITheme.C.white, width = "100%", height = 14, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
            }
            local cell = UI.Panel {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 84,
                paddingHorizontal = 2, paddingVertical = 2, gap = 2,
                flexDirection = "column", alignItems = "center", justifyContent = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { iconBg, icon, nameLbl },
                onClick = function() Audio.Play("wb_click"); selectedKey_ = gKey; PcDesktopModal.Refresh() end,
            }
            refs.gameCells[idx] = { key = gKey, panel = cell, bg = iconBg, icon = icon, name = nameLbl }
            rowKids[#rowKids + 1] = cell
        end
        exeRows[#exeRows + 1] = UI.Row { width = "100%", height = 84, gap = 4, children = rowKids }
    end

    refs.explorerWin = UI.Panel {
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 234, padding = 8, gap = 6,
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
            width = "100%", height = 42, paddingHorizontal = 5, paddingVertical = 4, gap = 2,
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
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 234, padding = 8, gap = 6,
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
                    UI.Column { width = 90, height = "100%", gap = 4, children = qqLeftNodes },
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

    -- 底部策略与启动控台 (height = 182)
    refs.deckGameTitle = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, height = 18, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.deckRateTag = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.cyan, height = 16, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.deckSkillLbl = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.green, height = 16, whiteSpace = "nowrap" }

    local modeCardKids = {}
    for mIdx = 1, 3 do
        local mBox = SoftGlassBox { tone = "slate" }
        local mTitle = UI.Label { text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", height = 15, whiteSpace = "nowrap", overflow = "hidden" }
        local mTag = UI.Label { text = "", fontSize = 9, fontWeight = "bold", color = UITheme.C.gold, width = "100%", height = 14, whiteSpace = "nowrap", overflow = "hidden" }
        local cardPanel = UI.Panel {
            flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 52,
            paddingHorizontal = 5, paddingVertical = 4, gap = 3, flexDirection = "column", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { mBox, mTitle, mTag },
            onClick = function() if actionsRef.onSetMode then actionsRef.onSetMode(selectedKey_, mIdx) end; PcDesktopModal.Refresh() end,
        }
        refs.modeCards[mIdx] = { panel = cardPanel, bg = mBox, title = mTitle, tag = mTag }
        modeCardKids[#modeCardKids + 1] = cardPanel
    end

    refs.selModeDesc = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 15, flexShrink = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.practiceName = UI.Label { text = "", fontSize = 10, color = UITheme.C.text, flexGrow = 1, flexShrink = 1, minWidth = 0, height = 15, whiteSpace = "nowrap", overflow = "hidden" }
    refs.practiceBtn = UITheme.Button {
        text = "练习 30分", variant = "cyan", width = 82, height = 24, fontSize = 10, paddingHorizontal = 4,
        onClick = function() if actionsRef.onPractice then actionsRef.onPractice(selectedKey_) end; PcDesktopModal.Refresh() end,
    }

    refs.startBtnBg = GoldGlowBtnBg {}
    refs.startBtnLbl = UI.Label { text = "▶ 启动游戏", fontSize = 13, fontWeight = "bold", color = { 46, 22, 4, 255 }, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.startBtn = UI.Panel {
        width = "100%", height = 38, flexShrink = 0, justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.startBtnBg, refs.startBtnLbl },
        onClick = function()
            local fn = actionsRef.onOpenWindow or actionsRef.onStartWork
            if fn then
                local ok = fn(selectedKey_)
                if ok then viewMode_ = "live"; PcDesktopModal.Refresh() end
            end
        end,
    }

    local strategyCard = UI.Panel {
        width = "100%", height = 182, flexShrink = 0, padding = 8, gap = 6,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            SoftGlassBox { tone = "slate" },
            UI.Row { width = "100%", height = 18, flexShrink = 0, gap = 6, alignItems = "center", children = { refs.deckGameTitle, refs.deckRateTag, refs.deckSkillLbl } },
            UI.Row { width = "100%", height = 52, flexShrink = 0, gap = 5, children = modeCardKids },
            refs.selModeDesc,
            UI.Row {
                width = "100%", height = 30, flexShrink = 0, paddingHorizontal = 6, gap = 6, alignItems = "center",
                borderRadius = 6, backgroundColor = { 16, 26, 48, 195 },
                children = { refs.practiceName, refs.practiceBtn },
            },
            refs.startBtn,
        },
    }

    desktopView_ = UI.Column {
        width = "100%", height = 422, flexShrink = 0, gap = 6,
        children = {
            UI.Row { width = "100%", height = 234, flexShrink = 0, gap = 6, alignItems = "center", children = { desktopRail, refs.explorerWin, refs.qqWin } },
            strategyCard,
        },
    }

    -- D. 底部三键动作区 (height = 44, overflow = "visible" 以承接苏晚晴破框探出头像)
    local btnBar = UI.Panel {
        width = 110, height = 42, flexShrink = 0, paddingLeft = 46, paddingRight = 5,
        justifyContent = "center", alignItems = "flex-start", flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = {
            SoftGlassBox { tone = "btn_blue" },
            PropArtWidget { src = SQ_BUST_TEX, position = "absolute", left = 1, bottom = 0, width = 46, height = 50 },
            UI.Label { text = "呼苏晚晴", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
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
        text = "切到后台挂机", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.white,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    local btnHide = UI.Panel {
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 42, paddingHorizontal = 4,
        justifyContent = "center", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { SoftGlassBox { tone = "btn_teal" }, refs.hideActionLbl },
        onClick = function() Audio.Play("wb_click"); PcDesktopModal.Close() end,
    }

    refs.stopActionLbl = UI.Label {
        text = "收工下机", fontSize = 11.5, fontWeight = "bold", color = { 255, 224, 224, 255 },
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.stopActionBtn = UI.Panel {
        width = 82, height = 42, flexShrink = 0, paddingHorizontal = 4,
        justifyContent = "center", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { SoftGlassBox { tone = "btn_red" }, refs.stopActionLbl },
        onClick = function()
            if actionsRef.onCloseWindow then actionsRef.onCloseWindow()
            elseif actionsRef.onStopWork then actionsRef.onStopWork() end
            local s2 = stateRef and stateRef()
            if not s2 or #(s2.p1.windows or {}) == 0 then viewMode_ = "desktop" end
            PcDesktopModal.Refresh()
        end,
    }

    local bottomRow = UI.Row {
        width = "100%", height = 44, flexShrink = 0, gap = 6, alignItems = "center", overflow = "visible",
        children = { btnBar, btnHide, refs.stopActionBtn },
    }

    -- 桌边破框实体：置放于底部机械键盘两侧桌沿，永不遮挡实时战绩与按钮文字
    refs.noodleProp = PropArtWidget {
        src = NOODLE_TEX, position = "absolute", left = -4, bottom = 2, width = 46, height = 46, zIndex = 20,
    }
    refs.colaProp = PropArtWidget {
        src = COLA_TEX, position = "absolute", right = -3, bottom = 2, width = 32, height = 48, zIndex = 20,
    }

    local dpr = (graphics and graphics.GetDPR and graphics:GetDPR()) or 1
    local vw = (graphics and graphics.GetWidth and (graphics:GetWidth() / max(1, dpr))) or 390
    local rigW = min(378, floor(vw - 8))
    local hPad = (rigW >= 370) and 18 or 15

    local card = UI.Panel {
        id = "pc_physical_rig", width = rigW, height = 608, flexShrink = 0,
        paddingLeft = hPad, paddingRight = hPad, paddingTop = 26, paddingBottom = 48, gap = 6,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        onClick = function() end,
        children = {
            PcShellBackdrop {},
            topStrip,
            liveView_,
            desktopView_,
            bottomRow,
            refs.noodleProp,
            refs.colaProp,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0,
        zIndex = 55, backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function() Audio.Play("wb_click"); PcDesktopModal.Close() end,
        children = { card },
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
    subView_ = "explorer"
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    PcDesktopModal.Refresh()
end

function PcDesktopModal.OpenQQ()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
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
    return isOpen_ and viewMode_ == "live" and s and s.phase == 1 and (s.p1.activity ~= nil)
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

    if viewMode_ == "live" and not hasAnyWork then
        viewMode_ = "desktop"
    end

    local isLive = (viewMode_ == "live")
    setVis(liveView_, isLive)
    setVis(desktopView_, not isLive)
    setVis(refs.stopActionBtn, hasAnyWork)
    if hasAnyWork then
        refs.stopActionLbl:SetText((#wins > 1) and "关闭此窗" or "收工下机")
    end

    -- 顶部缩略图多开窗签同步
    for i = 1, 4 do
        local tab = refs.winTabs[i]
        local w = wins[i]
        if w then
            setVis(tab.panel, true)
            local wg = Games.Get(w.key)
            local isSelTab = isLive and (i == actIdx)
            tab.bg:SetState(SCENE_TEX[wg.key] or SCENE_TEX.gold, isSelTab)
            tab.lbl:SetText(w.label or wg.short)
            tab.lbl:SetFontColor(isSelTab and UITheme.C.gold or UITheme.C.white)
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

    if not isLive then
        local showQq = (subView_ == "qq")
        setVis(refs.explorerWin, not showQq)
        setVis(refs.qqWin, showQq)
        refs.railGameBtn:SetStyle({ backgroundColor = (not showQq) and { 58, 155, 245, 72 } or UITheme.C.transparent })
        refs.railQqBtn:SetStyle({ backgroundColor = showQq and { 58, 155, 245, 72 } or UITheme.C.transparent })
        if refs.railQqDot then refs.railQqDot:SetVisible(p1.qqUnread == true) end

        local bgmOn = p1.bgmPlaying == true
        refs.railBgmBtn:SetStyle({ backgroundColor = bgmOn and { 36, 148, 92, 72 } or UITheme.C.transparent })
        refs.railBgmLbl:SetText(bgmOn and "听歌中" or "听歌")
        refs.railBgmLbl:SetFontColor(bgmOn and UITheme.C.green or UITheme.C.white)

        local trash = p1.deskTrash or 0
        refs.cleanTrashBtn:SetVisible(trash > 0)
        if trash > 0 then refs.cleanTrashBtn:SetLabel("清(" .. trash .. ")") end

        if showQq then
            local repliedMap = p1.qqReplied or {}
            local curMsg = Npcs.QQ_MESSAGES[1]
            for _, qr in ipairs(refs.qqRows) do
                local isSel = (qr.id == selectedQqId_)
                qr.panel:SetStyle({ backgroundColor = isSel and { 44, 84, 142, 225 } or { 18, 28, 48, 175 } })
                qr.name:SetFontColor(isSel and UITheme.C.gold or UITheme.C.text)
                qr.dot:SetVisible(repliedMap[qr.id] == nil)
            end
            for _, m in ipairs(Npcs.QQ_MESSAGES or {}) do
                if m.id == selectedQqId_ then curMsg = m; break end
            end
            if curMsg then
                local already = repliedMap[curMsg.id] ~= nil
                refs.qqHeaderLbl:SetText(string.format("%s (%s · %s)", curMsg.sender, curMsg.time, already and "已回复" or "未读"))
                refs.qqBodyLbl:SetText(curMsg.body)
                for rIdx = 1, 2 do
                    local rep = curMsg.replies and curMsg.replies[rIdx]
                    local btn = refs.qqReplyBtns[rIdx]
                    if rep then
                        btn:SetVisible(true)
                        btn:SetLabel(already and ("✓ " .. rep.label) or rep.label)
                        btn:SetBtnDisabled(already)
                    else
                        btn:SetVisible(false)
                    end
                end
            end
        else
            for _, cell in ipairs(refs.gameCells) do
                local g = Games.Get(cell.key)
                local locked = s.chapter < (g.minCh or 0)
                local isSel = (cell.key == selectedKey_)
                local runCnt = Work.CountWindows(s, cell.key)
                cell.bg:SetStateFlags(isSel, (runCnt > 0) or (p1.activity == cell.key), locked)
                cell.icon:SetSource("Textures/" .. g.icon, locked and 0.42 or 1.0)
                if locked then
                    cell.name:SetText(g.short .. "(Ch" .. g.minCh .. ")")
                    cell.name:SetFontColor(UITheme.C.textDim)
                elseif runCnt > 0 then
                    cell.name:SetText((runCnt > 1) and ("●" .. g.short .. "×" .. runCnt) or ("●" .. g.short))
                    cell.name:SetFontColor(UITheme.C.green)
                else
                    cell.name:SetText(g.short .. ".exe")
                    cell.name:SetFontColor(isSel and UITheme.C.gold or UITheme.C.white)
                end
            end
        end

        local g = Games.Get(selectedKey_)
        local locked = s.chapter < (g.minCh or 0)
        refs.deckGameTitle:SetText(g.name)
        if g.currencyKey then
            refs.deckRateTag:SetText(string.format("%s ¥%.2f/万(%s)", g.currencyShort, Market.GetPrice(s, g.currencyKey), Market.GetTrend(s, g.currencyKey)))
        else
            refs.deckRateTag:SetText("[" .. (g.multiLabel or "限单开") .. "]")
        end
        refs.deckSkillLbl:SetText(string.format("熟练 %d/100", floor(p1.skill[selectedKey_] or 5)))

        local modes = g.modes or {}
        local curMode = (p1.workMode and p1.workMode[selectedKey_]) or 1
        for i = 1, 3 do
            local mc = refs.modeCards[i]
            local m = modes[i]
            if m then
                setVis(mc.panel, true)
                local selM = (curMode == i)
                mc.bg:SetTone("slate", selM and not locked)
                mc.title:SetText((selM and "●" or "○") .. m.name)
                mc.title:SetFontColor(selM and UITheme.C.gold or UITheme.C.text)
                mc.tag:SetText(m.tag or "")
            else
                setVis(mc.panel, false)
            end
        end
        local selMObj = modes[curMode] or modes[1]
        refs.selModeDesc:SetText((selMObj and selMObj.desc) or g.desc)

        local pr = g.practice
        if pr then
            local costTxt = (pr.cost or 0) > 0 and ("¥" .. pr.cost) or "免费"
            refs.practiceName:SetText(string.format("练习：%s (%s · 精%d 技+%d)", pr.name, costTxt, pr.en or 0, pr.skillGain or 0))
            refs.practiceBtn:SetBtnDisabled(locked or p1.st.en < 15 or s.cash < (pr.cost or 0))
        end

        local canOpen, blockReason = Work.CanOpenWindow(s, selectedKey_)
        local disStart = locked or not canOpen
        refs.startBtnBg:SetDisabled(disStart)
        if locked then
            refs.startBtnLbl:SetText("第 " .. tostring(g.minCh) .. " 章解锁")
            refs.startBtnLbl:SetFontColor(UITheme.C.textDim)
        elseif not canOpen then
            refs.startBtnLbl:SetText(blockReason or "当前无法多开")
            refs.startBtnLbl:SetFontColor(UITheme.C.textDim)
        elseif #wins > 0 then
            refs.startBtnLbl:SetText(string.format("▶ 新建第 %d 个窗口 · %s", #wins + 1, g.short))
            refs.startBtnLbl:SetFontColor({ 46, 22, 4, 255 })
        else
            refs.startBtnLbl:SetText("▶ 启动 " .. g.short .. ".exe")
            refs.startBtnLbl:SetFontColor({ 46, 22, 4, 255 })
        end
        refs.hideActionLbl:SetText(hasAnyWork and "切到后台挂机" or "离开电脑")
    else
        local actKey = (actWin and actWin.key) or p1.activity or selectedKey_
        local actG = Games.Get(actKey)
        local curWm = (actWin and actWin.mode) or (p1.workMode and p1.workMode[actG.key]) or 1
        local modeCfg = (actG.modes and actG.modes[curWm])
        local effPct = floor(Needs.Efficiency(s) * 100 + 0.5)
        local winEff, _ = Work.WindowEfficiency(s)
        local winEffPct = floor(winEff * 100 + 0.5)

        refs.liveClientIcon:SetSource("Textures/" .. actG.icon, 1.0)
        local winTag = (#wins > 0) and string.format("[窗%d/%d] ", actIdx or 1, #wins) or ""
        refs.liveClientTitle:SetText(winTag .. actG.name)

        local winGold = actWin and actWin.sessionGold or p1.sessionGold or 0
        local winCash = actWin and actWin.sessionCash or p1.sessionCash or 0
        local modeName = (actWin and actWin.modeName) or (modeCfg and modeCfg.name) or actG.short
        refs.liveEffSubLbl:SetText(string.format("效%d%% · 多开%d%% · %s", effPct, winEffPct, modeName))

        if actG.key == "gold" or actG.key == "raid" or actG.key == "private" then
            local cName = actG.currencyName or "游戏币"
            local cBal = Market.GetWallet(s, actG.key)
            local cPrice = Market.GetPrice(s, actG.key)
            local cTrend = Market.GetTrend(s, actG.key)
            local cVal = cBal * cPrice
            refs.liveHeroImg:SetSource(COIN_TEX, 1.0)
            refs.liveYieldLbl:SetText(string.format("+%.1f万 %s", winGold, cName))
            refs.liveYieldLbl:SetFontColor(UITheme.C.gold)
            refs.liveEstValLbl:SetText(string.format("库存 %.1f万 · ≈¥%.1f", cBal, cVal))
            refs.liveRateLbl:SetText(string.format("汇价 ¥%.2f/万 · %s", cPrice, cTrend))
            refs.liveRateLbl:SetFontColor(UITheme.C.green)
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("出金 »")
            refs.cashOutLbl:SetFontColor({ 46, 22, 4, 255 })
        elseif actG.key == "account" and actWin and actWin.accountId then
            local prog, tgt = 0, 14
            for _, cand in ipairs(p1.accounts or {}) do
                if cand.id == actWin.accountId then prog, tgt = cand.progress, cand.target; break end
            end
            refs.liveHeroImg:SetSource("Textures/ui_hd/icons/cash.png", 1.0)
            refs.liveYieldLbl:SetText(string.format("养号进度 %d/%d", prog, tgt))
            refs.liveYieldLbl:SetFontColor(UITheme.C.green)
            refs.liveEstValLbl:SetText(string.format("本窗收益 +¥%.0f", winCash))
            refs.liveRateLbl:SetText(string.format("成号直入现金 · 熟练 %d/100", floor(p1.skill[actG.key] or 5)))
            refs.liveRateLbl:SetFontColor(UITheme.C.cyan)
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("切游戏")
            refs.cashOutLbl:SetFontColor({ 46, 22, 4, 255 })
        else
            refs.liveHeroImg:SetSource("Textures/ui_hd/icons/cash.png", 1.0)
            refs.liveYieldLbl:SetText(string.format("本窗 +¥%.0f", winCash))
            refs.liveYieldLbl:SetFontColor(UITheme.C.green)
            refs.liveEstValLbl:SetText("现金直结 · 实时到账")
            refs.liveRateLbl:SetText(string.format("当前熟练度 %d/100", floor(p1.skill[actG.key] or 5)))
            refs.liveRateLbl:SetFontColor(UITheme.C.cyan)
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("切游戏")
            refs.cashOutLbl:SetFontColor({ 46, 22, 4, 255 })
        end

        local lag = (p1.hallLagActive == true)
        setVis(refs.fixLagBtn, lag)
        setVis(refs.liveEnvBadgeLbl, not lag)
        if not lag then
            refs.liveEnvBadgeLbl:SetText(Clock.IsNight(s.minute) and "深夜 · 网吧人多" or "白天 · 机房凉爽")
        end

        local logs = (actWin and actWin.sessionLogs) or p1.sessionLogs or {}
        for i = 1, 3 do
            refs.liveLogLbls[i]:SetText(logs[i] or (i == 1 and "正在同步当前窗口实时战况..." or ""))
        end

        local chatList = Npcs.CAFE_CHATTER or {}
        local chatIdx = (floor((s.minute or 0) / 15) % max(1, #chatList)) + 1
        refs.ambientChatterLbl:SetText("💬 " .. (chatList[chatIdx] or ""))
        refs.hideActionLbl:SetText("切到后台挂机")
    end
end

return PcDesktopModal
