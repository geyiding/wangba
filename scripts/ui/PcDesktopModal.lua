-- ============================================================================
-- PcDesktopModal: 固定尺寸拟真电竞网吧电脑一体式模拟器（全氛围增强版）
--   * 全程严格锁定物理高度 512px（显示器276 + 支架与桌边摆件32 + 机械键盘桌面204），切换画面零跳变
--   * 五大网吧怀旧细节：计费条+呼网管 / 桌边吃喝摆件+收垃圾 / 桌面QQ与听歌 / 老机与高刷质感差 / 通宵光影+邻桌低语
--   * 支持差异化游戏多开（≤4窗）、顶部多窗页签切换、下方策略/日志控制栏自动同步
-- ============================================================================
local UI = require("urhox-libs/UI")
local Games = require("config/Games")
local Seats = require("config/Seats")
local Npcs = require("config/Npcs")
local Clock = require("core/Clock")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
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
-- 1. 实体电竞显示器外壳 + 240Hz/60Hz 机身下巴 + 呼吸灯
-- ============================================================================
local PcMonitorChassis = UI.Widget:Extend("PcMonitorChassis")

function PcMonitorChassis:Init(props)
    props = props or {}
    local getState = props.getState
    props.getState = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.t = 0
    self.getState = getState
end

function PcMonitorChassis:Tick(dt)
    self.t = self.t + (dt or 0.016)
end

function PcMonitorChassis:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local s = self.getState and self.getState()
    local seatId = s and s.p1 and s.p1.seat or "hall"
    local isHall = (seatId == "hall")

    -- 外围屏幕漫反射环境光（大厅老机偏暖白，电竞区/包厢冷青）
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x - 3, y - 3, w + 6, h + 4, 9)
    nvgStrokeWidth(nvg, 2.5)
    nvgStrokeColor(nvg, isHall and nvgRGBA(255, 200, 118, 34) or nvgRGBA(72, 205, 255, 44))
    nvgStroke(nvg)
    additiveEnd(nvg)

    -- 显示器磨砂黑金属机身外框
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, 7)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(34, 41, 56, 255), nvgRGBA(12, 15, 22, 255)))
    nvgFill(nvg)

    -- 外金属倒角高光线
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, 7)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(120, 148, 195, 135))
    nvgStroke(nvg)

    -- 内凹 LCD 屏幕沟槽边框
    local lcdX, lcdY, lcdW, lcdH = x + 5, y + 5, w - 10, h - 25
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, lcdX - 1, lcdY - 1, lcdW + 2, lcdH + 2, 3)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(4, 6, 10, 240))
    nvgStroke(nvg)

    -- 底部金属下巴与发丝金属光泽
    local chinY = y + h - 20
    nvgBeginPath(nvg)
    nvgRect(nvg, x + 2, chinY, w - 4, 18)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, chinY, x, chinY + 18,
        nvgRGBA(28, 34, 48, 255), nvgRGBA(14, 18, 26, 255)))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + 8, chinY)
    nvgLineTo(nvg, x + w - 8, chinY)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(95, 125, 175, 95))
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, isHall and nvgRGBA(205, 195, 175, 210) or nvgRGBA(168, 212, 248, 220))
    local brandStr = isHall and "38号机 · 经典60Hz普屏" or (seatId == "booth" and "包厢尊享 · 2K 240Hz" or "极速电竞 · 240Hz高刷")
    nvgText(nvg, x + w * 0.5 - 10, chinY + 9, brandStr, nil)

    local ledGlow = 0.65 + 0.35 * sin(self.t * 3.0)
    local ledX, ledY = x + w * 0.5 + 56, chinY + 9
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, ledX, ledY, 5)
    nvgFillColor(nvg, nvgRGBA(64, 245, 165, floor(95 * ledGlow)))
    nvgFill(nvg)
    additiveEnd(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, ledX, ledY, 2.2)
    nvgFillColor(nvg, nvgRGBA(110, 255, 185, 250))
    nvgFill(nvg)

    for b = 1, 4 do
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + w - 54 + b * 10, chinY + 7, 5, 3, 1)
        nvgFillColor(nvg, nvgRGBA(68, 80, 104, 220))
        nvgFill(nvg)
    end
end

-- ============================================================================
-- 2. 显示器支架 + 桌边真实吃喝实物摆件（红牛/泡面/可乐/热气）+ 空罐堆叠轮廓
-- ============================================================================
local PcStandWidget = UI.Widget:Extend("PcStandWidget")

function PcStandWidget:Init(props)
    props = props or {}
    local getState = props.getState
    props.getState = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.t = 0
    self.getState = getState
end

function PcStandWidget:Tick(dt)
    self.t = self.t + (dt or 0.016)
end

function PcStandWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 4 then return end
    local cx = l.x + l.w * 0.5
    local y0, y1 = l.y, l.y + l.h

    -- 底座阴影与金属梯形支架
    nvgBeginPath(nvg)
    nvgEllipse(nvg, cx, y1 - 2, 114, 4.5)
    nvgFillColor(nvg, nvgRGBA(0, 0, 0, 165))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgMoveTo(nvg, cx - 18, y0 + 10)
    nvgLineTo(nvg, cx + 18, y0 + 10)
    nvgLineTo(nvg, cx + 78, y1 - 1)
    nvgLineTo(nvg, cx - 78, y1 - 1)
    nvgClosePath(nvg)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, y0 + 10, cx, y1,
        nvgRGBA(46, 56, 76, 255), nvgRGBA(16, 20, 30, 255)))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(120, 155, 205, 130))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgMoveTo(nvg, cx - 60, y1 - 2)
    nvgLineTo(nvg, cx + 60, y1 - 2)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(72, 205, 255, 165))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgRect(nvg, cx - 20, y0, 40, 14)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, cx - 20, y0, cx + 20, y0,
        nvgRGBA(22, 27, 38, 255), nvgRGBA(58, 70, 94, 255)))
    nvgFill(nvg)

    local s = self.getState and self.getState()
    local p1 = s and s.p1
    if not p1 then return end

    -- 左侧桌边实物摆件（最多3件购买的吃喝/烟）
    local items = p1.deskItems or {}
    for idx = 1, min(3, #items) do
        local it = items[idx]
        local ix = l.x + 10 + (idx - 1) * 26
        local iy = y0 + 5
        -- 桌面物品微弱投影
        nvgBeginPath(nvg)
        nvgEllipse(nvg, ix + 11, y1 - 3, 10, 2.5)
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, 140))
        nvgFill(nvg)
        UITheme.DrawImageFit(nvg, it.icon or "icons/item_redbull.png", ix, iy, 22, 22, 1.0, "contain")
        if it.hot then
            for k = 1, 2 do
                local ph = (self.t * 0.7 + k * 0.45 + idx * 0.2) % 1.0
                local sx = ix + 8 + k * 4 + sin(self.t * 3 + k) * 1.8
                local sy = iy + 2 - ph * 8
                nvgBeginPath(nvg)
                nvgCircle(nvg, sx, sy, 1.4)
                nvgFillColor(nvg, nvgRGBA(240, 246, 255, floor(150 * (1 - ph))))
                nvgFill(nvg)
            end
        end
    end

    -- 右侧（紧挨清空按钮左边）若桌上有垃圾，绘制空易拉罐/烟灰点缀
    local trash = p1.deskTrash or 0
    if trash > 0 then
        local tx0 = l.x + l.w - 118
        for j = 1, min(3, trash) do
            local cxC = tx0 + (j - 1) * 10
            local cyC = y0 + 13
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, cxC, cyC, 7, 13, 1.5)
            nvgFillColor(nvg, (j == 2) and nvgRGBA(215, 58, 62, 220) or nvgRGBA(185, 198, 216, 210))
            nvgFill(nvg)
            nvgBeginPath(nvg)
            nvgRect(nvg, cxC + 1, cyC + 1, 5, 2)
            nvgFillColor(nvg, nvgRGBA(245, 248, 255, 180))
            nvgFill(nvg)
        end
    end
end

-- ============================================================================
-- 3. LCD 桌面壁纸与清晨阳光 / 困倦暗角 / 玻璃微反光层
-- ============================================================================
local PcScreenBackdrop = UI.Widget:Extend("PcScreenBackdrop")

function PcScreenBackdrop:Init(props)
    props = props or {}
    local getState = props.getState
    props.getState = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.getState = getState
end

function PcScreenBackdrop:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local s = self.getState and self.getState()
    local m = s and ((s.minute or 0) % 1440) or 1080
    local en = (s and s.p1 and s.p1.st and s.p1.st.en) or 80

    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)

    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, l.h)
    nvgFillColor(nvg, nvgRGBA(10, 18, 42, 255))
    nvgFill(nvg)

    UITheme.DrawImageFit(nvg, "Textures/ui_hd/pc/pc_wallpaper.png", l.x, l.y, l.w, l.h, 0.96, "cover")

    -- 清晨 05:30 - 08:30：门缝透进的微暖刺眼晨光渐变
    if m >= 330 and m <= 510 then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h * 0.45)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + l.h * 0.45,
            nvgRGBA(255, 198, 138, 38), nvgRGBA(255, 198, 138, 0)))
        nvgFill(nvg)
    end

    -- 斜角屏幕玻璃微光反射
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, l.x, l.y)
    nvgLineTo(nvg, l.x + l.w * 0.46, l.y)
    nvgLineTo(nvg, l.x + l.w * 0.14, l.y + l.h)
    nvgLineTo(nvg, l.x, l.y + l.h)
    nvgClosePath(nvg)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + l.w * 0.40, l.y + l.h * 0.7,
        nvgRGBA(210, 235, 255, 16), nvgRGBA(210, 235, 255, 0)))
    nvgFill(nvg)

    -- 精力低于 28 时的深夜困倦暗角
    if en < 28 then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, l.x + 28, l.y + 22, l.w - 56, l.h - 44, 16, 46,
            nvgRGBA(4, 6, 14, 0), nvgRGBA(4, 6, 14, 145)))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

-- ============================================================================
-- 4. Win10 桌面小图标矢量化绘制（游戏文件夹 / 企鹅QQ / 网抑云听歌 / 叫网管）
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
    local cx, cy = l.x + l.w * 0.5, l.y + l.h * 0.5
    local sc = min(l.w / 24, l.h / 22)
    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)
    nvgScale(nvg, sc, sc)
    if self._kind == "folder" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, -10, -8, 8, 4, 1)
        nvgFillColor(nvg, nvgRGBA(255, 196, 64, 245))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, -11, -5, 22, 14, 2)
        nvgFillColor(nvg, nvgRGBA(255, 212, 88, 245))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1)
        nvgStrokeColor(nvg, nvgRGBA(255, 244, 185, 210))
        nvgStroke(nvg)
    elseif self._kind == "qq" then
        -- 怀旧企鹅轮廓（黑身+白肚+红围巾）
        nvgBeginPath(nvg)
        nvgCircle(nvg, 0, -2, 7.2)
        nvgFillColor(nvg, nvgRGBA(28, 38, 56, 250))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgEllipse(nvg, 0, 4.5, 8.2, 6.2)
        nvgFillColor(nvg, nvgRGBA(24, 34, 52, 250))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgEllipse(nvg, 0, 5, 5.2, 4.5)
        nvgFillColor(nvg, nvgRGBA(244, 248, 255, 245))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, -5.5, 0.5, 11, 2.6, 1)
        nvgFillColor(nvg, nvgRGBA(235, 68, 72, 245))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, -2.5, -3.5, 1.3)
        nvgCircle(nvg, 2.5, -3.5, 1.3)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 250))
        nvgFill(nvg)
    elseif self._kind == "bgm" then
        -- 红底黑胶/音符图标
        nvgBeginPath(nvg)
        nvgCircle(nvg, 0, 0, 9.5)
        nvgFillColor(nvg, nvgRGBA(218, 48, 68, 245))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.1)
        nvgStrokeColor(nvg, nvgRGBA(255, 200, 210, 210))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, -2, 3, 2.6)
        nvgFillColor(nvg, nvgRGBA(255, 248, 252, 250))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, 0.2, 3); nvgLineTo(nvg, 0.2, -5); nvgLineTo(nvg, 5, -3.5)
        nvgStrokeWidth(nvg, 1.8)
        nvgStrokeColor(nvg, nvgRGBA(255, 248, 252, 250))
        nvgStroke(nvg)
    elseif self._kind == "bar" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, -8, -7, 16, 15, 3)
        nvgFillColor(nvg, nvgRGBA(255, 128, 74, 240))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.1)
        nvgStrokeColor(nvg, nvgRGBA(255, 224, 180, 225))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, -4, -2); nvgLineTo(nvg, 4, -2)
        nvgMoveTo(nvg, -4, 2); nvgLineTo(nvg, 4, 2)
        nvgStroke(nvg)
    end
    nvgRestore(nvg)
end

-- ============================================================================
-- 5. Windows 10 底部任务栏背景（开始徽标 + 音符状态 + 网络/时钟托盘）
-- ============================================================================
local PcTaskbarBg = UI.Widget:Extend("PcTaskbarBg")

function PcTaskbarBg:Init(props)
    props = props or {}
    local getState = props.getState
    props.getState = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.getState = getState
end

function PcTaskbarBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local s = self.getState and self.getState()
    local bgmOn = s and s.p1 and s.p1.bgmPlaying

    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(10, 15, 28, 240))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x, y + 0.5)
    nvgLineTo(nvg, x + w, y + 0.5)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(92, 165, 235, 120))
    nvgStroke(nvg)

    local sx, sy = x + 8, y + h * 0.5 - 4.5
    nvgFillColor(nvg, nvgRGBA(88, 200, 255, 240))
    for r = 0, 1 do
        for c = 0, 1 do
            nvgBeginPath(nvg)
            nvgRect(nvg, sx + c * 5, sy + r * 5, 4, 4)
            nvgFill(nvg)
        end
    end

    local rx = x + w - 6
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9)
    nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(225, 238, 255, 235))
    local clk = s and Clock.FormatTime(s.minute or 0) or "18:00"
    nvgText(nvg, rx, y + h * 0.5, clk, nil)

    nvgFontSize(nvg, 8.5)
    nvgFillColor(nvg, bgmOn and nvgRGBA(96, 245, 165, 240) or nvgRGBA(168, 194, 232, 210))
    nvgText(nvg, rx - 30, y + h * 0.5, bgmOn and "音" or "中", nil)

    local vx, vy = rx - 48, y + h * 0.5
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, vx - 3, vy - 2); nvgLineTo(nvg, vx - 1, vy - 2)
    nvgLineTo(nvg, vx + 2, vy - 4); nvgLineTo(nvg, vx + 2, vy + 4)
    nvgLineTo(nvg, vx - 1, vy + 2); nvgLineTo(nvg, vx - 3, vy + 2)
    nvgClosePath(nvg)
    nvgFillColor(nvg, bgmOn and nvgRGBA(96, 245, 165, 235) or nvgRGBA(185, 212, 245, 220))
    nvgFill(nvg)

    local wx = rx - 64
    for i = 1, 3 do
        nvgBeginPath(nvg)
        nvgRect(nvg, wx + (i - 1) * 3, vy + 3 - i * 2.3, 2, i * 2.3)
        nvgFillColor(nvg, nvgRGBA(88, 228, 175, 225))
        nvgFill(nvg)
    end
end

-- ============================================================================
-- 6. 下方电竞机械键盘实体桌面背景
-- ============================================================================
local PcDeskDeckBg = UI.Widget:Extend("PcDeskDeckBg")

function PcDeskDeckBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function PcDeskDeckBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 6 or l.h <= 6 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)

    UITheme.DrawImageFit(nvg, "Textures/ui_hd/pc/pc_desk_kbd.png", l.x, l.y, l.w, l.h, 0.92, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, l.h)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + l.h,
        nvgRGBA(10, 14, 28, 185), nvgRGBA(6, 9, 20, 224)))
    nvgFill(nvg)
    nvgRestore(nvg)

    UITheme.DrawGlass(nvg, "hud_panel", l.x, l.y, l.w, l.h, { opacity = 0.80 })
end

-- ============================================================================
-- 7. 资源管理器大图标选框底色（含左下角快捷方式小箭头）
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
        nvgRoundedRect(nvg, x + 2, y + 1, w - 4, h - 2, 3)
        nvgFillColor(nvg, nvgRGBA(58, 155, 245, 78))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(105, 205, 255, 220))
        nvgStroke(nvg)
    elseif self._running then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 1, w - 4, h - 2, 3)
        nvgFillColor(nvg, nvgRGBA(40, 180, 125, 42))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(88, 240, 165, 160))
        nvgStroke(nvg)
    end

    if not self._locked then
        local bx, by = x + w * 0.5 - 22, y + 36
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, by, 10, 10, 1.5)
        nvgFillColor(nvg, nvgRGBA(242, 246, 255, 238))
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
-- 8. NanoVG 实机游戏画面监视器（高清原画场景 + 计费悬浮条 + 困倦暗角 + 动态演出）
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
    local barW = 148
    local bx0 = x + (w - barW) * 0.5
    local by0 = y + h - 24

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx0 - 4, by0 - 2, barW + 8, 21, 4)
    nvgFillColor(nvg, nvgRGBA(8, 12, 24, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(120, 175, 245, 130))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, bx0 - 15, by0 + 8.5, 7.5)
    nvgFillColor(nvg, nvgRGBA(215, 42, 62, 235))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(255, 175, 125, 210))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, bx0 + barW + 15, by0 + 8.5, 7.5)
    nvgFillColor(nvg, nvgRGBA(32, 135, 245, 235))
    nvgFill(nvg)
    nvgStrokeColor(nvg, nvgRGBA(145, 220, 255, 210))
    nvgStroke(nvg)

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
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, by0 + 1, 18, 15, 2.5)
        nvgStrokeWidth(nvg, 1)
        nvgStrokeColor(nvg, nvgRGBA(225, 238, 255, 175))
        nvgStroke(nvg)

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
    nvgBeginPath(nvg)
    nvgArc(nvg, hx, hy - 20 * scale, 6 * scale, pi, pi * 2, NVG_CW or 2)
    nvgFillColor(nvg, nvgRGBA(235, 244, 255, 250))
    nvgFill(nvg)
    if slashPhase < 0.65 then
        local a1 = -1.0 + slashPhase * 1.45
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgArc(nvg, hx + 9 * scale, hy - 6 * scale, (24 + slashPhase * 14) * scale, a1, a1 + 1.45, NVG_CW or 2)
        nvgStrokeWidth(nvg, 5.5 * scale)
        nvgStrokeColor(nvg, nvgRGBA(255, 165, 48, floor(195 * (1 - slashPhase))))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgArc(nvg, hx + 9 * scale, hy - 6 * scale, (24 + slashPhase * 14) * scale, a1, a1 + 1.45, NVG_CW or 2)
        nvgStrokeWidth(nvg, 2.2 * scale)
        nvgStrokeColor(nvg, nvgRGBA(255, 245, 185, floor(250 * (1 - slashPhase))))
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
        local hit = cycle > 0.62
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, mx - 8, my - 11, 16, 18, 4)
        nvgFillColor(nvg, hit and nvgRGBA(255, 224, 145, 240) or nvgRGBA(145, 62, 130, 235))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.1)
        nvgStrokeColor(nvg, nvgRGBA(255, 115, 135, 210))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, mx - 10, my - 16, 20, 3)
        nvgFillColor(nvg, nvgRGBA(12, 14, 22, 220))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, mx - 10, my - 16, max(2, 20 * (1 - cycle * 0.85)), 3)
        nvgFillColor(nvg, nvgRGBA(255, 76, 86, 245))
        nvgFill(nvg)
    end

    local count = dual and 2 or 1
    for c = 1, count do
        local hx = x + w * (c == 1 and 0.31 or 0.21) + sin(tt * 4 + c) * 6
        local hy = y + h * (c == 1 and 0.63 or 0.70)
        drawHeroSilhouette(nvg, hx, hy, c == 1 and 1.05 or 0.92,
            c == 1 and { 62, 175, 245 } or { 245, 185, 64 }, (tt * 2.2 + c * 0.5) % 1.0)
    end

    for k = 1, 5 do
        local gp = (tt * 0.95 + k * 0.2) % 1.0
        local gx = x + w * (0.56 + k * 0.05) - gp * 48
        local gy = y + h * 0.64 - sin(gp * pi) * 28
        nvgBeginPath(nvg)
        nvgCircle(nvg, gx, gy, 3.8)
        nvgFillColor(nvg, nvgRGBA(255, 214, 68, floor(255 * (1 - gp * 0.5))))
        nvgFill(nvg)
    end
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 13)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    local dmgY = y + h * 0.34 - ((tt * 24) % 16)
    nvgFillColor(nvg, nvgRGBA(10, 8, 12, 220))
    nvgText(nvg, x + w * 0.64 + 1, dmgY + 1, "-18427", nil)
    nvgFillColor(nvg, nvgRGBA(255, 200, 62, 245))
    nvgText(nvg, x + w * 0.64, dmgY, "-18427", nil)

    drawSkillHotbar(nvg, x, y, w, h, tt)
end

local function overlayRaidFps(nvg, x, y, w, h, t, s, win)
    local p1 = s and s.p1
    local tier = (win and win.raidTier) or (p1 and p1.raidTier) or 1
    local swayX = sin(t * 2.0) * 10
    local swayY = cos(t * 3.1) * 4

    nvgStrokeWidth(nvg, 1.5)
    nvgStrokeColor(nvg, nvgRGBA(96, 245, 165, 165))
    local b = 18
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + 12, y + 32 + b); nvgLineTo(nvg, x + 12, y + 32); nvgLineTo(nvg, x + 12 + b, y + 32)
    nvgMoveTo(nvg, x + w - 12 - b, y + 32); nvgLineTo(nvg, x + w - 12, y + 32); nvgLineTo(nvg, x + w - 12, y + 32 + b)
    nvgMoveTo(nvg, x + 12, y + h - 16 - b); nvgLineTo(nvg, x + 12, y + h - 16); nvgLineTo(nvg, x + 12 + b, y + h - 16)
    nvgMoveTo(nvg, x + w - 12 - b, y + h - 16); nvgLineTo(nvg, x + w - 12, y + h - 16); nvgLineTo(nvg, x + w - 12, y + h - 16 - b)
    nvgStroke(nvg)

    local rx, ry, rr = x + w - 38, y + 48, 22
    nvgBeginPath(nvg)
    nvgCircle(nvg, rx, ry, rr)
    nvgFillColor(nvg, nvgRGBA(8, 28, 20, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, nvgRGBA(90, 240, 160, 195))
    nvgStroke(nvg)
    local ang = (t * 2.6) % (pi * 2)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, rx, ry)
    nvgLineTo(nvg, rx + cos(ang) * rr, ry + sin(ang) * rr)
    nvgStrokeWidth(nvg, 2)
    nvgStrokeColor(nvg, nvgRGBA(96, 255, 175, 240))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, rx - 8, ry - 5, 2.5)
    nvgFillColor(nvg, nvgRGBA(255, 92, 98, floor(150 + 105 * sin(t * 6))))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, rx + 9, ry + 7, 2.5)
    nvgFillColor(nvg, nvgRGBA(96, 245, 165, 245))
    nvgFill(nvg)

    local cx, cy = x + w * 0.45 + swayX, y + h * 0.49 + swayY
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, 13)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(255, 86, 92, 160))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, 2.2)
    nvgFillColor(nvg, nvgRGBA(255, 95, 95, 250))
    nvgFill(nvg)
    additiveEnd(nvg)

    local prog = (t * 0.35) % 1.0
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 12, y + h - 28, 146, 17, 3)
    nvgFillColor(nvg, nvgRGBA(8, 22, 18, 215))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 14, y + h - 16, 142 * prog, 3, 1)
    nvgFillColor(nvg, nvgRGBA(255, 206, 72, 235))
    nvgFill(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(165, 248, 195, 240))
    local tNames = { "裸跑刀", "四级半装", "六套满改" }
    nvgText(nvg, x + 16, y + h - 22, "开箱搜刮中 · 配装：" .. (tNames[tier] or "裸跑刀"), nil)
end

local function overlayMobaArena(nvg, x, y, w, h, t, s, win)
    local p1 = s and s.p1
    local mx, my, ms = x + 10, y + 32, 56
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, mx, my, ms, ms, 4)
    nvgFillColor(nvg, nvgRGBA(10, 20, 38, 220))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(80, 210, 255, 195))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, mx + 5, my + 5); nvgLineTo(nvg, mx + ms - 5, my + ms - 5)
    nvgStrokeColor(nvg, nvgRGBA(72, 185, 245, 130))
    nvgStroke(nvg)
    for i = 1, 3 do
        nvgBeginPath(nvg)
        nvgCircle(nvg, mx + 14 + i * 10 + sin(t * 2 + i) * 6, my + ms - 12 - i * 10 + cos(t * 1.6 + i) * 5, 2.5)
        nvgFillColor(nvg, nvgRGBA(80, 225, 255, 245))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, mx + ms - 12 - i * 9, my + 12 + i * 9, 2.5)
        nvgFillColor(nvg, nvgRGBA(255, 90, 105, 240))
        nvgFill(nvg)
    end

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
    local proj = (t * 1.7) % 1.0
    local bx = p1x + (p2x - p1x) * proj
    local by = p1y + (p2y - p1y) * proj - sin(proj * pi) * 16
    nvgBeginPath(nvg)
    nvgCircle(nvg, bx, by, 7)
    nvgFillColor(nvg, nvgRGBA(255, 224, 96, 245))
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
    local ax1, ay1 = x + w * 0.30, y + h * 0.42
    local ax2, ay2 = x + w * 0.70, y + h * 0.42
    local pulse1 = 1 + 0.16 * abs(sin(t * 6.2))
    local pulse2 = 1 + 0.14 * abs(cos(t * 5.0))

    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, ax1, ay1, 24 * pulse1)
    nvgStrokeWidth(nvg, 1.8)
    nvgStrokeColor(nvg, nvgRGBA(80, 225, 255, 175))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, ax2, ay2, 24 * pulse2)
    nvgStrokeColor(nvg, nvgRGBA(255, 96, 200, 185))
    nvgStroke(nvg)
    additiveEnd(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, ax1, ay1, 17)
    nvgFillColor(nvg, nvgRGBA(20, 82, 138, 228))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, ax2, ay2, 17)
    nvgFillColor(nvg, nvgRGBA(126, 28, 92, 228))
    nvgFill(nvg)

    local nBars = 20
    local totalW = w * 0.78
    local startX = x + (w - totalW) * 0.5
    local bw = totalW / nBars - 2.5
    for i = 1, nBars do
        local bh = 6 + 24 * abs(sin(t * 6.8 + i * 0.52) * cos(t * 2.3 - i * 0.31))
        local bx = startX + (i - 1) * (bw + 2.5)
        local by = y + h * 0.88 - bh
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, by, bw, bh, 2)
        nvgFillColor(nvg, (i % 2 == 0) and nvgRGBA(255, 105, 205, 215) or nvgRGBA(80, 225, 255, 215))
        nvgFill(nvg)
    end

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 11)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(215, 248, 255, 245))
    nvgText(nvg, ax1, ay1, "我方麦", nil)
    nvgFillColor(nvg, nvgRGBA(255, 220, 242, 245))
    nvgText(nvg, ax2, ay2, "大老板", nil)

    for k = 1, 3 do
        local lp = (t * 0.45 + k * 0.33) % 1.0
        local fx = x + w * (0.43 + (k - 1) * 0.055) + sin(t * 3 + k) * 4
        local fy = y + h * 0.56 - lp * 36
        nvgFillColor(nvg, nvgRGBA(8, 12, 24, floor(220 * (1 - lp))))
        nvgText(nvg, fx + 1, fy + 1, (k == 2) and "666!" or "打赏+¥", nil)
        nvgFillColor(nvg, nvgRGBA(255, 216, 88, floor(245 * (1 - lp))))
        nvgText(nvg, fx, fy, (k == 2) and "666!" or "打赏+¥", nil)
    end
end

local function overlayPrivateSabak(nvg, x, y, w, h, t)
    additiveBegin(nvg)
    for k = 1, 3 do
        local gx = x + w * (0.56 + (k - 1) * 0.12)
        local alpha = floor(95 + 85 * abs(sin(t * 3.2 + k)))
        nvgBeginPath(nvg)
        nvgRect(nvg, gx - 6, y + 26, 12, h * 0.56)
        nvgFillColor(nvg, nvgRGBA(255, 205, 68, alpha))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, gx - 2, y + 26, 4, h * 0.56)
        nvgFillColor(nvg, nvgRGBA(255, 248, 195, alpha))
        nvgFill(nvg)
    end
    additiveEnd(nvg)

    drawHeroSilhouette(nvg, x + w * 0.34, y + h * 0.62, 1.05, { 255, 192, 64 }, (t * 2.5) % 1.0)

    local dmgY = y + h * 0.28 - ((t * 24) % 14)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 14)
    nvgTextAlign(nvg, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(12, 6, 4, 235))
    nvgText(nvg, x + w * 0.68 + 1.2, dmgY + 1.2, "烈火暴击 99999!", nil)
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

    for i = 1, 5 do
        local hx = x + w * 0.22 + ((i - 1) % 2) * 28
        local hy = y + 46 + (i - 1) * 21 + sin(t * 4 + i) * 2
        nvgBeginPath(nvg)
        nvgCircle(nvg, hx, hy, 7)
        nvgFillColor(nvg, nvgRGBA(88, 238, 168, 240))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(225, 255, 240, 220))
        nvgStroke(nvg)
    end

    local spellPhase = (t * 1.25) % 1.0
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgEllipse(nvg, x + w * 0.66, y + h * 0.56, 36 * spellPhase + 10, 18 * spellPhase + 5)
    nvgStrokeWidth(nvg, 2.5)
    nvgStrokeColor(nvg, nvgRGBA(96, 245, 185, floor(240 * (1 - spellPhase))))
    nvgStroke(nvg)
    additiveEnd(nvg)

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

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 10.5)
    nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_TOP)
    local accStr = string.format("五开自动抓鬼 · %d/%d", acc and acc.progress or 0, acc and acc.target or 14)
    nvgFillColor(nvg, nvgRGBA(8, 12, 22, 235))
    nvgText(nvg, x + w - 9, y + 33, accStr, nil)
    nvgFillColor(nvg, nvgRGBA(205, 255, 225, 245))
    nvgText(nvg, x + w - 10, y + 32, accStr, nil)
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

    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, l.h)
    nvgFillColor(nvg, nvgRGBA(10, 14, 28, 255))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, SCENE_TEX[act] or SCENE_TEX.gold, l.x, l.y, l.w, l.h, 1.0, "cover")

    -- 大厅老机略带复古暖黄屏偏；电竞区/包厢清冷通透
    if seatId == "hall" then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillColor(nvg, nvgRGBA(255, 196, 108, 16))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, 32)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + 32,
        nvgRGBA(6, 10, 22, 190), nvgRGBA(6, 10, 22, 0)))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y + l.h - 34, l.w, 34)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y + l.h - 34, l.x, l.y + l.h,
        nvgRGBA(6, 10, 22, 0), nvgRGBA(6, 10, 22, 195)))
    nvgFill(nvg)

    if act == "gold" then
        overlayGoldDungeon(nvg, l.x, l.y, l.w, l.h, self.t, s, win)
    elseif act == "raid" then
        overlayRaidFps(nvg, l.x, l.y, l.w, l.h, self.t, s, win)
    elseif act == "boost" then
        overlayMobaArena(nvg, l.x, l.y, l.w, l.h, self.t, s, win)
    elseif act == "companion" then
        overlayCompanionVoice(nvg, l.x, l.y, l.w, l.h, self.t)
    elseif act == "private" then
        overlayPrivateSabak(nvg, l.x, l.y, l.w, l.h, self.t)
    elseif act == "account" then
        overlayAccountTeam(nvg, l.x, l.y, l.w, l.h, self.t, s, win)
    end

    -- 精力偏低时的屏幕四周困倦暗角
    if en < 28 then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, l.x + 26, l.y + 20, l.w - 52, l.h - 40, 14, 42,
            nvgRGBA(4, 6, 14, 0), nvgRGBA(4, 6, 14, 140)))
        nvgFill(nvg)
    end

    -- 左上角 LIVE 状态
    local blink = sin(self.t * 4.5) > -0.2
    nvgBeginPath(nvg)
    nvgCircle(nvg, l.x + 12, l.y + 13, 3.2)
    nvgFillColor(nvg, blink and nvgRGBA(255, 84, 96, 245) or nvgRGBA(110, 40, 50, 180))
    nvgFill(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    nvgFillColor(nvg, nvgRGBA(238, 246, 255, 240))
    local clk = s and Clock.FormatTime(s.minute or 0) or "18:00"
    local winsCnt = s and Work.CountWindows(s) or 0
    local _, fpsTxt = Work.WindowEfficiency(s)
    local tagStr = (winsCnt > 0) and string.format(" · 窗%d/%d · %s", activeIdx or 1, winsCnt, fpsTxt) or " · 客户端"
    nvgText(nvg, l.x + 19, l.y + 13, "LIVE " .. clk .. tagStr, nil)

    -- 右上角网吧计费桌面悬浮条
    local lowCash = cash < 15
    local pillCol = lowCash and (blink and nvgRGBA(255, 92, 98, 245) or nvgRGBA(255, 195, 72, 235))
        or nvgRGBA(145, 228, 255, 230)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + l.w - 114, l.y + 5, 108, 16, 3)
    nvgFillColor(nvg, nvgRGBA(8, 13, 25, 215))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, lowCash and nvgRGBA(255, 92, 98, 190) or nvgRGBA(76, 175, 245, 145))
    nvgStroke(nvg)
    nvgTextAlign(nvg, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
    nvgFontSize(nvg, 9)
    nvgFillColor(nvg, pillCol)
    local seatNo = (s and s.p1 and s.p1.seatNo) or 38
    nvgText(nvg, l.x + l.w - 10, l.y + 13, string.format("%d号机 · 余¥%.0f", seatNo, cash), nil)

    nvgRestore(nvg)
end

-- ============================================================================
-- Modal 主体状态与固定尺寸 UI 树构建
-- ============================================================================
local stateRef = nil
local actionsRef = {}
local overlay_ = nil
local isOpen_ = false
local viewMode_ = "desktop"   -- "desktop" | "live"
local subView_ = "explorer"   -- "explorer" | "qq"
local selectedKey_ = "gold"
local selectedQqId_ = "teacher"

local monitorChassis_ = nil
local standWidget_ = nil
local desktopView_ = nil
local liveView_ = nil
local liveCanvas_ = nil
local desktopDeck_ = nil
local liveDeck_ = nil

local refs = {
    idleHeader = nil,
    idleSeatTitle = nil,
    winTabRow = nil,
    winTabs = {},        -- [1..4]
    addWinBtn = nil,
    cleanTrashBtn = nil,

    railGameBtn = nil,
    railQqBtn = nil,
    railQqDot = nil,
    railBgmBtn = nil,
    railBgmLbl = nil,
    explorerWin = nil,
    qqWin = nil,
    qqRows = {},
    qqHeaderLbl = nil,
    qqBodyLbl = nil,
    qqReplyBtns = {},
    gameCells = {},      -- [1..6]

    deckGameTitle = nil,
    deckMultiTag = nil,
    deckSkillLbl = nil,
    modeCards = {},      -- [1..3]
    selModeDesc = nil,
    practiceName = nil,
    practiceBtn = nil,
    startBtn = nil,

    liveClientIcon = nil,
    liveClientTitle = nil,
    taskDeskTab = nil,
    taskDeskLine = nil,
    taskGameTab = nil,
    taskGameLbl = nil,
    taskGameLine = nil,

    liveYieldLbl = nil,
    liveModeLbl = nil,
    liveStatPills = {},  -- [1..5]
    liveLogStrategyLbl = nil,
    fixLagBtn = nil,
    liveLogLbls = {},    -- [1..2]
    ambientChatterLbl = nil,
    barActionBtn = nil,
    hideActionBtn = nil,
    stopActionBtn = nil,
}

local STAT_META = {
    { key = "en", label = "精力", color = UITheme.C.gold },
    { key = "fu", label = "饱腹", color = UITheme.C.amber },
    { key = "mo", label = "心情", color = UITheme.C.green },
    { key = "he", label = "健康", color = UITheme.C.neonPink },
    { key = "hy", label = "卫生", color = UITheme.C.cyan },
}

local function setVisibleDisplay(w, vis)
    if not w then return end
    w:SetVisible(vis)
    w:SetStyle({ display = vis and "flex" or "none" })
end

function PcDesktopModal.Build(getStateFn, actions)
    stateRef = getStateFn
    actionsRef = actions or {}

    -- A. 固定高度顶部多窗条 (height = 24)
    refs.idleSeatTitle = UI.Label {
        text = "38号机 · 计费客户端", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan,
        flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.idleHeader = UI.Row {
        width = "100%", height = 20, paddingHorizontal = 4, alignItems = "center", gap = 4,
        children = {
            refs.idleSeatTitle,
            UITheme.Button {
                text = "呼网管", variant = "cyan", width = 46, height = 18, fontSize = 8.5,
                paddingHorizontal = 3, paddingBottom = 1,
                onClick = function()
                    Audio.Play("wb_click")
                    PcDesktopModal.Close()
                    if actionsRef.onOpenReception then actionsRef.onOpenReception(1)
                    elseif actionsRef.onOpenBar then actionsRef.onOpenBar() end
                end,
            },
            UI.Panel {
                width = 18, height = 17, justifyContent = "center", alignItems = "center",
                backgroundColor = { 42, 54, 82, 190 }, borderRadius = 2,
                children = { UI.Label { text = "×", fontSize = 11, color = UITheme.C.text } },
                onClick = function()
                    Audio.Play("wb_click")
                    PcDesktopModal.Close()
                end,
            },
        },
    }

    local tabRowKids = {}
    for wIdx = 1, 4 do
        local tabLine = UI.Panel { width = "100%", height = 2, backgroundColor = UITheme.C.cyan }
        local tabIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/game_dungeon.png", width = 12, height = 12 }
        local tabLbl = UI.Label {
            text = "窗口" .. wIdx, fontSize = 9.5, fontWeight = "bold", color = UITheme.C.text,
            flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
        local tabPanel = UI.Panel {
            flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 20,
            paddingHorizontal = 4, flexDirection = "column", justifyContent = "space-between",
            backgroundColor = { 26, 40, 68, 200 }, borderRadius = 2,
            children = {
                tabLine,
                UI.Row {
                    width = "100%", flexGrow = 1, flexShrink = 1, minWidth = 0,
                    gap = 3, alignItems = "center", justifyContent = "center",
                    children = { tabIcon, tabLbl },
                },
            },
            onClick = function()
                if actionsRef.onSwitchWindow then actionsRef.onSwitchWindow(wIdx) end
                viewMode_ = "live"
                PcDesktopModal.Refresh()
            end,
        }
        refs.winTabs[wIdx] = { panel = tabPanel, line = tabLine, icon = tabIcon, lbl = tabLbl }
        tabRowKids[#tabRowKids + 1] = tabPanel
    end
    refs.addWinBtn = UITheme.Button {
        text = "+ 新建", variant = "cyan", width = 54, height = 20, fontSize = 9.5,
        paddingHorizontal = 4, paddingBottom = 1,
        onClick = function()
            Audio.Play("wb_click")
            viewMode_ = "desktop"
            subView_ = "explorer"
            PcDesktopModal.Refresh()
        end,
    }
    tabRowKids[#tabRowKids + 1] = refs.addWinBtn

    refs.winTabRow = UI.Row {
        width = "100%", height = 20, gap = 4, alignItems = "center",
        children = tabRowKids,
    }

    local topWinBar = UI.Row {
        id = "pc_top_win_bar", width = "100%", height = 24, flexShrink = 0,
        paddingHorizontal = 5, paddingVertical = 2, alignItems = "center",
        backgroundColor = { 8, 13, 25, 246 },
        borderBottomWidth = 1, borderColor = { 76, 172, 245, 135 },
        children = { refs.idleHeader, refs.winTabRow },
    }

    -- B. 真实 Win10 桌面侧边 4 快捷图标（游戏 / 企鹅QQ / 听歌 / 叫网管）+ 右侧 195px 固定窗体
    refs.railGameBtn = UI.Panel {
        width = 44, height = 45, gap = 1, flexDirection = "column", alignItems = "center", justifyContent = "center",
        backgroundColor = { 58, 155, 245, 68 }, borderWidth = 1, borderColor = { 105, 205, 255, 175 }, borderRadius = 3,
        children = {
            PcMiniIcon { kind = "folder", width = 22, height = 20 },
            UI.Label { text = "游戏", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
        },
        onClick = function()
            Audio.Play("wb_click")
            subView_ = "explorer"
            PcDesktopModal.Refresh()
        end,
    }

    refs.railQqDot = UITheme.RedDot { right = 4, top = 2 }
    refs.railQqBtn = UI.Panel {
        width = 44, height = 45, gap = 1, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderWidth = 1, borderColor = UITheme.C.transparent, borderRadius = 3, overflow = "visible",
        children = {
            PcMiniIcon { kind = "qq", width = 22, height = 20 },
            UI.Label { text = "企鹅QQ", fontSize = 8.5, color = UITheme.C.white, whiteSpace = "nowrap" },
            refs.railQqDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            subView_ = "qq"
            PcDesktopModal.Refresh()
        end,
    }

    refs.railBgmLbl = UI.Label { text = "听歌", fontSize = 8.5, color = UITheme.C.white, whiteSpace = "nowrap" }
    refs.railBgmBtn = UI.Panel {
        width = 44, height = 45, gap = 1, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderWidth = 1, borderColor = UITheme.C.transparent, borderRadius = 3,
        children = {
            PcMiniIcon { kind = "bgm", width = 22, height = 20 },
            refs.railBgmLbl,
        },
        onClick = function()
            if actionsRef.onToggleBgm then actionsRef.onToggleBgm() end
            PcDesktopModal.Refresh()
        end,
    }

    local railBarBtn = UI.Panel {
        width = 44, height = 45, gap = 1, flexDirection = "column", alignItems = "center", justifyContent = "center",
        children = {
            PcMiniIcon { kind = "bar", width = 22, height = 20 },
            UI.Label { text = "叫网管", fontSize = 8.5, color = UITheme.C.white, whiteSpace = "nowrap" },
        },
        onClick = function()
            PcDesktopModal.Close()
            if actionsRef.onOpenReception then actionsRef.onOpenReception(1)
            elseif actionsRef.onOpenBar then actionsRef.onOpenBar() end
        end,
    }

    local desktopRail = UI.Panel {
        width = 46, height = 195, flexShrink = 0, paddingVertical = 2,
        flexDirection = "column", alignItems = "center", justifyContent = "space-between",
        children = { refs.railGameBtn, refs.railQqBtn, refs.railBgmBtn, railBarBtn },
    }

    -- 资源管理器右侧 3×2 大图标 .exe 网格 (height = 70 × 2 + 4 + 8 = 152 <= 158)
    local exeRows = {}
    for rowIdx = 1, 2 do
        local rowKids = {}
        for colIdx = 1, 3 do
            local idx = (rowIdx - 1) * 3 + colIdx
            local gKey = Games.ORDER[idx]
            local g = Games.Get(gKey)
            local iconBg = DesktopIconBg {}
            local icon = UITheme.HDImage { src = "Textures/" .. g.icon, width = 44, height = 44 }
            local nameLbl = UI.Label {
                text = g.short .. ".exe", fontSize = 8.5, fontWeight = "bold",
                color = UITheme.C.white, width = "100%", height = 13, textAlign = "center",
                whiteSpace = "nowrap", overflow = "hidden",
            }
            local cell = UI.Panel {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 68,
                paddingHorizontal = 1, paddingVertical = 1, gap = 1,
                flexDirection = "column", alignItems = "center", justifyContent = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { iconBg, icon, nameLbl },
                onClick = function()
                    Audio.Play("wb_click")
                    selectedKey_ = gKey
                    PcDesktopModal.Refresh()
                end,
            }
            refs.gameCells[idx] = { key = gKey, panel = cell, bg = iconBg, icon = icon, name = nameLbl }
            rowKids[#rowKids + 1] = cell
        end
        exeRows[#exeRows + 1] = UI.Row { width = "100%", height = 68, paddingHorizontal = 2, gap = 3, children = rowKids }
    end

    local navTreeItems = {
        { lbl = "★ 快速访问", col = UITheme.C.textDim },
        { lbl = "  桌面", col = UITheme.C.textDim },
        { lbl = "▶ 游戏", col = UITheme.C.cyan, active = true },
        { lbl = "  下载", col = UITheme.C.textDim },
        { lbl = "  文档", col = UITheme.C.textDim },
    }
    local navTreeNodes = {}
    for _, item in ipairs(navTreeItems) do
        navTreeNodes[#navTreeNodes + 1] = UI.Panel {
            width = "100%", height = 18, paddingHorizontal = 4, justifyContent = "center",
            backgroundColor = item.active and { 42, 84, 138, 175 } or UITheme.C.transparent,
            borderRadius = 2,
            children = {
                UI.Label {
                    text = item.lbl, fontSize = 8.5, fontWeight = item.active and "bold" or "normal",
                    color = item.col, whiteSpace = "nowrap", overflow = "hidden",
                },
            },
        }
    end

    refs.explorerWin = UI.Panel {
        id = "pc_explorer_win", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 195,
        borderWidth = 1, borderColor = { 76, 138, 215, 200 }, borderRadius = 3,
        backgroundColor = { 14, 20, 34, 238 }, flexDirection = "column", overflow = "hidden",
        children = {
            UI.Row {
                width = "100%", height = 18, flexShrink = 0, paddingHorizontal = 6, gap = 5, alignItems = "center",
                backgroundColor = { 10, 15, 28, 250 },
                children = {
                    PcMiniIcon { kind = "folder", width = 13, height = 13 },
                    UI.Label { text = "游戏", fontSize = 9, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1 },
                    UI.Label { text = "—", fontSize = 9, color = UITheme.C.textDim, paddingHorizontal = 3 },
                    UI.Label { text = "□", fontSize = 9, color = UITheme.C.textDim, paddingHorizontal = 3 },
                    UI.Panel {
                        width = 18, height = 15, justifyContent = "center", alignItems = "center",
                        backgroundColor = { 185, 42, 54, 195 }, borderRadius = 2,
                        children = { UI.Label { text = "×", fontSize = 9.5, height = 13, color = UITheme.C.white } },
                        onClick = function()
                            local s = stateRef and stateRef()
                            if s and #(s.p1.windows or {}) > 0 then
                                viewMode_ = "live"
                                PcDesktopModal.Refresh()
                            else
                                PcDesktopModal.Close()
                            end
                        end,
                    },
                },
            },
            UI.Row {
                width = "100%", height = 17, flexShrink = 0, paddingHorizontal = 6, gap = 5, alignItems = "center",
                backgroundColor = { 20, 29, 48, 240 }, borderBottomWidth = 1, borderColor = { 62, 102, 158, 125 },
                children = {
                    UI.Label { text = "← → ↑", fontSize = 8.5, color = UITheme.C.textDim, whiteSpace = "nowrap" },
                    UI.Panel {
                        flexGrow = 1, flexShrink = 1, minWidth = 0, height = 12, paddingHorizontal = 5,
                        justifyContent = "center", backgroundColor = { 10, 16, 28, 220 },
                        borderWidth = 1, borderColor = { 68, 118, 178, 140 }, borderRadius = 2,
                        children = {
                            UI.Label { text = "此电脑 > 游戏 > 搬砖合集", fontSize = 8, color = UITheme.C.textSub, whiteSpace = "nowrap", overflow = "hidden" },
                        },
                    },
                    UI.Panel {
                        width = 34, height = 12, justifyContent = "center", alignItems = "center",
                        backgroundColor = { 10, 16, 28, 220 }, borderWidth = 1, borderColor = { 68, 118, 178, 120 }, borderRadius = 2,
                        children = { UI.Label { text = "搜索", fontSize = 8, color = UITheme.C.textDim } },
                    },
                },
            },
            UI.Row {
                width = "100%", flexGrow = 1, flexShrink = 1, minHeight = 0,
                children = {
                    UI.Panel {
                        width = 52, height = "100%", flexShrink = 0, padding = 3, gap = 2,
                        flexDirection = "column", backgroundColor = { 11, 16, 28, 245 },
                        borderRightWidth = 1, borderColor = { 56, 94, 148, 125 },
                        children = navTreeNodes,
                    },
                    UI.Panel {
                        flexGrow = 1, flexShrink = 1, minWidth = 0, height = "100%",
                        padding = 4, gap = 4, flexDirection = "column",
                        children = { exeRows[1], exeRows[2] },
                    },
                },
            },
        },
    }

    -- B2. 同尺寸暗色「企鹅QQ」摸鱼聊天窗口 (height = 195 FIXED)
    local qqLeftNodes = {}
    for _, msg in ipairs(Npcs.QQ_MESSAGES or {}) do
        local nameL = UI.Label {
            text = msg.sender, fontSize = 8, fontWeight = "bold", color = UITheme.C.text,
            flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
        local tagL = UI.Label {
            text = msg.tag, fontSize = 7.5, color = UITheme.C.textDim,
            width = "100%", whiteSpace = "nowrap", overflow = "hidden",
        }
        local uDot = UI.Panel { width = 5, height = 5, borderRadius = 3, backgroundColor = UITheme.C.red }
        local rowP = UI.Panel {
            width = "100%", height = 38, paddingHorizontal = 4, paddingVertical = 3, gap = 1,
            flexDirection = "column", justifyContent = "center", borderRadius = 2,
            backgroundColor = { 20, 32, 54, 180 },
            children = {
                UI.Row { width = "100%", alignItems = "center", gap = 2, children = { nameL, uDot } },
                tagL,
            },
            onClick = function()
                Audio.Play("wb_click")
                selectedQqId_ = msg.id
                PcDesktopModal.Refresh()
            end,
        }
        refs.qqRows[#refs.qqRows + 1] = { id = msg.id, panel = rowP, name = nameL, dot = uDot }
        qqLeftNodes[#qqLeftNodes + 1] = rowP
    end

    refs.qqHeaderLbl = UI.Label {
        text = "", fontSize = 9, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", height = 14, flexShrink = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.qqBodyLbl = UI.Label {
        text = "", fontSize = 8.5, color = UITheme.C.text,
        width = "100%", whiteSpace = "normal",
    }
    for rIdx = 1, 2 do
        refs.qqReplyBtns[rIdx] = UITheme.Button {
            text = "", variant = "cyan", width = "100%", height = 22, fontSize = 8.5,
            paddingHorizontal = 4, paddingBottom = 1,
            onClick = function()
                if actionsRef.onReplyQq then actionsRef.onReplyQq(selectedQqId_, rIdx) end
                PcDesktopModal.Refresh()
            end,
        }
    end

    refs.qqWin = UI.Panel {
        id = "pc_qq_win", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 195,
        borderWidth = 1, borderColor = { 80, 178, 255, 215 }, borderRadius = 3,
        backgroundColor = { 12, 18, 34, 242 }, flexDirection = "column", overflow = "hidden",
        children = {
            UI.Row {
                width = "100%", height = 19, flexShrink = 0, paddingHorizontal = 6, gap = 5, alignItems = "center",
                backgroundColor = { 14, 34, 68, 248 },
                children = {
                    PcMiniIcon { kind = "qq", width = 13, height = 13 },
                    UI.Label { text = "企鹅 2014 · 极速网吧上线中", fontSize = 9, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1 },
                    UI.Panel {
                        width = 18, height = 15, justifyContent = "center", alignItems = "center",
                        backgroundColor = { 185, 42, 54, 195 }, borderRadius = 2,
                        children = { UI.Label { text = "×", fontSize = 9.5, height = 13, color = UITheme.C.white } },
                        onClick = function()
                            Audio.Play("wb_click")
                            subView_ = "explorer"
                            PcDesktopModal.Refresh()
                        end,
                    },
                },
            },
            UI.Row {
                width = "100%", flexGrow = 1, flexShrink = 1, minHeight = 0,
                children = {
                    UI.Panel {
                        width = 84, height = "100%", flexShrink = 0, padding = 3, gap = 3,
                        flexDirection = "column", backgroundColor = { 10, 15, 28, 245 },
                        borderRightWidth = 1, borderColor = { 56, 94, 148, 125 },
                        children = qqLeftNodes,
                    },
                    UI.Panel {
                        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = "100%",
                        padding = 5, gap = 4, flexDirection = "column",
                        children = {
                            refs.qqHeaderLbl,
                            UI.Panel {
                                width = "100%", flexGrow = 1, flexShrink = 1, minHeight = 0,
                                padding = 5, borderRadius = 3, backgroundColor = { 22, 36, 62, 220 },
                                borderWidth = 1, borderColor = { 70, 132, 200, 110 },
                                children = { refs.qqBodyLbl },
                            },
                            UI.Column { width = "100%", height = 47, flexShrink = 0, gap = 3, children = refs.qqReplyBtns },
                        },
                    },
                },
            },
        },
    }

    desktopView_ = UI.Row {
        id = "pc_desktop_os_view", width = "100%", height = 203, flexShrink = 0,
        padding = 4, gap = 4, alignItems = "center",
        children = { desktopRail, refs.explorerWin, refs.qqWin },
    }

    -- C. 实机运行全屏游戏窗口视图 (height = 203 FIXED: 21 + 182 = 203)
    refs.liveClientIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/game_dungeon.png", width = 14, height = 14 }
    refs.liveClientTitle = UI.Label {
        text = "客户端运行中", fontSize = 10, fontWeight = "bold", color = UITheme.C.text,
        height = 15, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    liveCanvas_ = PcGameCanvas { width = "100%", height = 182, getState = stateRef }

    liveView_ = UI.Panel {
        id = "pc_live_client_view", width = "100%", height = 203, flexShrink = 0, flexDirection = "column",
        children = {
            UI.Row {
                width = "100%", height = 21, flexShrink = 0, paddingHorizontal = 7, gap = 5, alignItems = "center",
                backgroundColor = { 11, 16, 28, 248 },
                children = {
                    refs.liveClientIcon,
                    refs.liveClientTitle,
                    UI.Panel {
                        width = 22, height = 17, justifyContent = "center", alignItems = "center",
                        backgroundColor = { 34, 48, 76, 200 }, borderRadius = 2,
                        children = { UI.Label { text = "—", fontSize = 9.5, color = UITheme.C.text } },
                        onClick = function()
                            Audio.Play("wb_click")
                            viewMode_ = "desktop"
                            PcDesktopModal.Refresh()
                        end,
                    },
                    UI.Panel {
                        width = 22, height = 17, justifyContent = "center", alignItems = "center",
                        backgroundColor = { 195, 48, 58, 215 }, borderRadius = 2,
                        children = { UI.Label { text = "×", fontSize = 11.5, color = UITheme.C.white } },
                        onClick = function()
                            if actionsRef.onCloseWindow then
                                actionsRef.onCloseWindow()
                            elseif actionsRef.onStopWork then
                                actionsRef.onStopWork()
                            end
                            local s2 = stateRef and stateRef()
                            if not s2 or #(s2.p1.windows or {}) == 0 then
                                viewMode_ = "desktop"
                            end
                            PcDesktopModal.Refresh()
                        end,
                    },
                },
            },
            liveCanvas_,
        },
    }

    -- D. Windows 10 底部任务栏 (height = 24 FIXED)
    refs.taskDeskLine = UI.Panel { width = "100%", height = 2, backgroundColor = UITheme.C.cyan }
    refs.taskDeskTab = UI.Panel {
        width = 64, height = 24, paddingHorizontal = 4, justifyContent = "space-between", alignItems = "center",
        flexDirection = "column", backgroundColor = { 42, 74, 118, 120 },
        children = {
            UI.Panel { flexGrow = 1, justifyContent = "center", alignItems = "center", children = {
                UI.Label { text = "游戏文件夹", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.text },
            } },
            refs.taskDeskLine,
        },
        onClick = function()
            Audio.Play("wb_click")
            viewMode_ = "desktop"
            subView_ = "explorer"
            PcDesktopModal.Refresh()
        end,
    }

    refs.taskGameLbl = UI.Label {
        text = "游戏客户端", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.text,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.taskGameLine = UI.Panel { width = "100%", height = 2, backgroundColor = UITheme.C.green }
    refs.taskGameTab = UI.Panel {
        width = 92, height = 24, paddingHorizontal = 5, justifyContent = "space-between", alignItems = "center",
        flexDirection = "column", backgroundColor = { 34, 88, 72, 130 },
        children = {
            UI.Panel { flexGrow = 1, justifyContent = "center", alignItems = "center", children = { refs.taskGameLbl } },
            refs.taskGameLine,
        },
        onClick = function()
            Audio.Play("wb_click")
            viewMode_ = "live"
            PcDesktopModal.Refresh()
        end,
    }

    local taskbar = UI.Row {
        width = "100%", height = 24, flexShrink = 0, paddingLeft = 26, paddingRight = 82, gap = 4, alignItems = "center",
        children = {
            PcTaskbarBg { getState = stateRef },
            refs.taskDeskTab,
            refs.taskGameTab,
        },
    }

    -- E. 固定高度实体显示器 (276px) + 支架与桌边摆件区 (32px)
    monitorChassis_ = PcMonitorChassis { getState = stateRef }
    local lcdViewport = UI.Panel {
        width = "100%", height = 251, flexShrink = 0, flexDirection = "column", overflow = "hidden",
        borderRadius = 2, backgroundColor = { 8, 14, 32, 255 },
        children = {
            PcScreenBackdrop { getState = stateRef },
            topWinBar,
            desktopView_,
            liveView_,
            taskbar,
        },
    }

    local monitorUnit = UI.Panel {
        width = "100%", height = 276, flexShrink = 0,
        paddingLeft = 5, paddingRight = 5, paddingTop = 5, paddingBottom = 20,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { monitorChassis_, lcdViewport },
    }

    standWidget_ = PcStandWidget { position = "absolute", left = 0, top = 0, width = "100%", height = "100%", getState = stateRef }
    refs.cleanTrashBtn = UITheme.Button {
        text = "清桌面 +卫生", variant = "green", width = 76, height = 21, fontSize = 8.5,
        paddingHorizontal = 4, paddingBottom = 1,
        onClick = function()
            if actionsRef.onCleanTrash then actionsRef.onCleanTrash() end
            PcDesktopModal.Refresh()
        end,
    }
    local standUnit = UI.Row {
        width = "100%", height = 32, flexShrink = 0, paddingHorizontal = 6,
        alignItems = "center", justifyContent = "flex-end",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { standWidget_, refs.cleanTrashBtn },
    }

    -- F. 固定高度机械键盘桌面控制台 (204px = 上150px双态面板 + 5gap + 34底按钮 + 14padding = 203)
    refs.deckGameTitle = UI.Label {
        text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold,
        height = 15, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.deckMultiTag = UI.Label {
        text = "", fontSize = 9.5, color = UITheme.C.cyan,
        height = 15, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.deckSkillLbl = UI.Label {
        text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.green,
        height = 15, whiteSpace = "nowrap",
    }

    local modeCardKids = {}
    for mIdx = 1, 3 do
        local mBg = UITheme.NineSlice { preset = "cell" }
        local mTitle = UI.Label {
            text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.text,
            width = "100%", height = 14, whiteSpace = "nowrap", overflow = "hidden",
        }
        local mTag = UI.Label {
            text = "", fontSize = 9, fontWeight = "bold", color = UITheme.C.gold,
            width = "100%", height = 14, whiteSpace = "nowrap", overflow = "hidden",
        }
        local cardPanel = UI.Panel {
            flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 44,
            paddingHorizontal = 5, paddingVertical = 3, gap = 2,
            flexDirection = "column", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { mBg, mTitle, mTag },
            onClick = function()
                if actionsRef.onSetMode then actionsRef.onSetMode(selectedKey_, mIdx) end
                PcDesktopModal.Refresh()
            end,
        }
        refs.modeCards[mIdx] = { panel = cardPanel, bg = mBg, title = mTitle, tag = mTag }
        modeCardKids[#modeCardKids + 1] = cardPanel
    end

    refs.selModeDesc = UI.Label {
        text = "", fontSize = 9.5, color = UITheme.C.textSub,
        width = "100%", height = 14, flexShrink = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.practiceName = UI.Label {
        text = "", fontSize = 9, color = UITheme.C.text,
        flexGrow = 1, flexShrink = 1, minWidth = 0, height = 14, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.practiceBtn = UITheme.Button {
        text = "练习 30分", variant = "cyan", width = 76, height = 22, fontSize = 9.5,
        paddingHorizontal = 4,
        onClick = function()
            if actionsRef.onPractice then actionsRef.onPractice(selectedKey_) end
            PcDesktopModal.Refresh()
        end,
    }
    refs.startBtn = UITheme.Button {
        text = "▶ 开始干！", variant = "gold", width = "100%", height = 30, fontSize = 11.5,
        onClick = function()
            local fn = actionsRef.onOpenWindow or actionsRef.onStartWork
            if fn then
                local ok = fn(selectedKey_)
                if ok then
                    viewMode_ = "live"
                    PcDesktopModal.Refresh()
                end
            end
        end,
    }

    desktopDeck_ = UI.Panel {
        id = "pc_desktop_deck", width = "100%", height = 150, flexShrink = 0,
        gap = 4, flexDirection = "column",
        children = {
            UI.Row {
                width = "100%", height = 16, flexShrink = 0, paddingHorizontal = 2, gap = 5, alignItems = "center",
                children = { refs.deckGameTitle, refs.deckMultiTag, refs.deckSkillLbl },
            },
            UI.Row { width = "100%", height = 44, flexShrink = 0, gap = 4, children = modeCardKids },
            refs.selModeDesc,
            UI.Row {
                width = "100%", height = 28, flexShrink = 0, paddingHorizontal = 6, gap = 6,
                alignItems = "center", borderRadius = 3, backgroundColor = { 16, 26, 46, 210 },
                children = { refs.practiceName, refs.practiceBtn },
            },
            refs.startBtn,
        },
    }

    -- Live 状态下方自动联动区 (height = 150 FIXED)
    refs.liveYieldLbl = UI.Label {
        text = "", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold, height = 15, whiteSpace = "nowrap",
    }
    refs.liveModeLbl = UI.Label {
        text = "", fontSize = 9.5, color = UITheme.C.cyan, height = 15,
        flexGrow = 1, flexShrink = 1, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden",
    }

    local statPillRow = {}
    for i, meta in ipairs(STAT_META) do
        local nameL = UI.Label { text = meta.label, fontSize = 8, height = 11, color = UITheme.C.textDim }
        local valL = UI.Label { text = "80", fontSize = 10.5, height = 14, fontWeight = "bold", color = meta.color }
        local pill = UI.Panel {
            flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 30,
            paddingHorizontal = 3, paddingVertical = 2, gap = 0,
            flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "hud_panel" }, nameL, valL },
        }
        refs.liveStatPills[i] = { key = meta.key, val = valL, baseColor = meta.color }
        statPillRow[#statPillRow + 1] = pill
    end

    refs.liveLogStrategyLbl = UI.Label {
        text = "实时战况日志", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan,
        height = 15, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.fixLagBtn = UITheme.Button {
        text = "⚠ 老机卡顿·清内存", variant = "gold", width = 104, height = 17, fontSize = 8.5,
        paddingHorizontal = 4, paddingBottom = 1,
        onClick = function()
            if actionsRef.onFixHallLag then actionsRef.onFixHallLag() end
            PcDesktopModal.Refresh()
        end,
    }
    for i = 1, 2 do
        refs.liveLogLbls[i] = UI.Label {
            text = "", fontSize = 9.5, height = 14, color = (i == 1) and UITheme.C.text or UITheme.C.textSub,
            width = "100%", flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
    end
    refs.ambientChatterLbl = UI.Label {
        text = "", fontSize = 9, height = 14, color = UITheme.C.amber,
        width = "100%", flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }

    liveDeck_ = UI.Panel {
        id = "pc_live_deck", width = "100%", height = 150, flexShrink = 0,
        gap = 4, flexDirection = "column",
        children = {
            UI.Row {
                width = "100%", height = 15, flexShrink = 0, alignItems = "center", gap = 6,
                children = { refs.liveYieldLbl, refs.liveModeLbl },
            },
            UI.Row { width = "100%", height = 30, flexShrink = 0, paddingHorizontal = 3, gap = 3, children = statPillRow },
            UI.Panel {
                width = "100%", height = 97, flexShrink = 0, paddingHorizontal = 7, paddingVertical = 5, gap = 3,
                flexDirection = "column", borderWidth = 0, backgroundColor = { 6, 10, 22, 188 }, borderRadius = 3,
                children = {
                    UI.Row {
                        width = "100%", height = 17, flexShrink = 0, alignItems = "center", gap = 4,
                        children = { refs.liveLogStrategyLbl, refs.fixLagBtn },
                    },
                    refs.liveLogLbls[1],
                    refs.liveLogLbls[2],
                    refs.ambientChatterLbl,
                },
            },
        },
    }

    refs.barActionBtn = UITheme.Button {
        text = "呼苏晚晴/吧台", variant = "cyan", width = 94, flexShrink = 1, minWidth = 0,
        paddingHorizontal = 3, height = 32, fontSize = 10.5,
        onClick = function()
            PcDesktopModal.Close()
            if actionsRef.onOpenReception then actionsRef.onOpenReception(1)
            elseif actionsRef.onOpenBar then actionsRef.onOpenBar() end
        end,
    }
    refs.hideActionBtn = UITheme.Button {
        text = "切到后台挂机", variant = "green", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0,
        paddingHorizontal = 3, height = 32, fontSize = 10.5,
        onClick = function()
            Audio.Play("wb_click")
            PcDesktopModal.Close()
        end,
    }
    refs.stopActionBtn = UITheme.Button {
        text = "关闭此窗", variant = "danger", width = 76, flexShrink = 1, minWidth = 0,
        paddingHorizontal = 3, height = 32, fontSize = 10.5,
        onClick = function()
            if actionsRef.onCloseWindow then
                actionsRef.onCloseWindow()
            elseif actionsRef.onStopWork then
                actionsRef.onStopWork()
            end
            local s2 = stateRef and stateRef()
            if not s2 or #(s2.p1.windows or {}) == 0 then
                viewMode_ = "desktop"
            end
            PcDesktopModal.Refresh()
        end,
    }

    local deskDeck = UI.Panel {
        id = "pc_desk_deck", width = "100%", height = 204, flexShrink = 0,
        padding = 7, gap = 5, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            PcDeskDeckBg {},
            desktopDeck_,
            liveDeck_,
            UI.Row {
                id = "pc_desk_actions", width = "100%", height = 34, flexShrink = 0,
                paddingHorizontal = 2, gap = 5, alignItems = "center",
                children = { refs.barActionBtn, refs.hideActionBtn, refs.stopActionBtn },
            },
        },
    }

    local card = UI.Panel {
        id = "pc_physical_rig", width = 348, height = 512, flexShrink = 0,
        flexDirection = "column", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = { monitorUnit, standUnit, deskDeck },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0,
        zIndex = 55,
        backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 6, paddingVertical = 6,
        onClick = function()
            Audio.Play("wb_click")
            PcDesktopModal.Close()
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    setVisibleDisplay(liveView_, false)
    setVisibleDisplay(liveDeck_, false)
    setVisibleDisplay(refs.qqWin, false)
    setVisibleDisplay(refs.fixLagBtn, false)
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
    if isOpen_ then
        if monitorChassis_ then monitorChassis_:Tick(dt) end
        if standWidget_ then standWidget_:Tick(dt) end
        if viewMode_ == "live" and liveCanvas_ then liveCanvas_:Tick(dt) end
    end
end

function PcDesktopModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    local p1 = s.p1
    local seat = Seats.Get(p1.seat)
    local wins = p1.windows or {}
    local actWin, actIdx = Work.GetActiveWindow(s)
    local hasAnyWork = (#wins > 0) or (p1.activity ~= nil)

    if viewMode_ == "live" and not hasAnyWork then
        viewMode_ = "desktop"
    end

    local isLive = (viewMode_ == "live")
    setVisibleDisplay(desktopView_, not isLive)
    setVisibleDisplay(liveView_, isLive)
    setVisibleDisplay(desktopDeck_, not isLive)
    setVisibleDisplay(liveDeck_, isLive)
    setVisibleDisplay(refs.stopActionBtn, hasAnyWork)
    if hasAnyWork then
        refs.stopActionBtn:SetLabel((#wins > 1) and "关闭此窗" or "收工下机")
    end

    -- 桌边垃圾清理按钮
    local hasTrash = (p1.deskTrash or 0) > 0
    if refs.cleanTrashBtn then
        refs.cleanTrashBtn:SetVisible(hasTrash)
        if hasTrash then
            refs.cleanTrashBtn:SetLabel(string.format("清桌面(%d)", p1.deskTrash))
        end
    end

    -- 顶部栏在“计费机位条”与“多窗标签条”之间定高切换（24px固定不跳动）
    setVisibleDisplay(refs.idleHeader, #wins == 0)
    setVisibleDisplay(refs.winTabRow, #wins > 0)
    if #wins == 0 then
        refs.idleSeatTitle:SetText(string.format("%d号机 · %s ¥%d/h · 余¥%.0f",
            p1.seatNo or 38, seat.name or "大厅区", seat.price or 4, s.cash or 0))
    else
        for i = 1, 4 do
            local tab = refs.winTabs[i]
            local w = wins[i]
            if w then
                setVisibleDisplay(tab.panel, true)
                local wg = Games.Get(w.key)
                local isSelTab = isLive and (i == actIdx)
                tab.icon:SetSource("Textures/" .. wg.icon, 1.0)
                tab.lbl:SetText(w.label or wg.short)
                tab.lbl:SetFontColor(isSelTab and UITheme.C.gold or UITheme.C.textSub)
                tab.line:SetStyle({ backgroundColor = isSelTab and UITheme.C.gold or { 70, 140, 210, 100 } })
                tab.panel:SetStyle({
                    backgroundColor = isSelTab and { 42, 74, 128, 235 } or { 20, 30, 52, 185 },
                })
            else
                setVisibleDisplay(tab.panel, false)
            end
        end
        local maxW = Games.MAX_WINDOWS or 4
        if #wins >= maxW then
            refs.addWinBtn:SetLabel("满" .. #wins .. "/" .. maxW)
            refs.addWinBtn:SetVariant("slate")
            refs.addWinBtn:SetBtnDisabled(true)
        else
            refs.addWinBtn:SetLabel("+ 新建")
            refs.addWinBtn:SetVariant((not isLive) and "gold" or "cyan")
            refs.addWinBtn:SetBtnDisabled(false)
        end
    end

    -- 任务栏同步反馈
    refs.taskDeskTab:SetStyle({ backgroundColor = (not isLive) and { 54, 98, 156, 175 } or { 22, 32, 54, 110 } })
    refs.taskDeskLine:SetVisible(not isLive)
    if hasAnyWork then
        local actG = Games.Get((actWin and actWin.key) or p1.activity)
        setVisibleDisplay(refs.taskGameTab, true)
        refs.taskGameLbl:SetText((#wins > 1) and ("▶ 多开 " .. #wins .. "窗") or ("▶ " .. actG.short))
        refs.taskGameTab:SetStyle({ backgroundColor = isLive and { 36, 108, 86, 180 } or { 24, 52, 54, 130 } })
        refs.taskGameLine:SetVisible(isLive)
    else
        setVisibleDisplay(refs.taskGameTab, false)
    end

    if not isLive then
        local showQq = (subView_ == "qq")
        setVisibleDisplay(refs.explorerWin, not showQq)
        setVisibleDisplay(refs.qqWin, showQq)

        -- 左侧桌面图标高亮同步
        refs.railGameBtn:SetStyle({
            backgroundColor = (not showQq) and { 58, 155, 245, 72 } or UITheme.C.transparent,
            borderColor = (not showQq) and { 105, 205, 255, 180 } or UITheme.C.transparent,
        })
        refs.railQqBtn:SetStyle({
            backgroundColor = showQq and { 58, 155, 245, 72 } or UITheme.C.transparent,
            borderColor = showQq and { 105, 205, 255, 180 } or UITheme.C.transparent,
        })
        if refs.railQqDot then refs.railQqDot:SetVisible(p1.qqUnread == true) end

        local bgmOn = p1.bgmPlaying == true
        refs.railBgmBtn:SetStyle({
            backgroundColor = bgmOn and { 36, 148, 92, 72 } or UITheme.C.transparent,
            borderColor = bgmOn and { 96, 240, 160, 175 } or UITheme.C.transparent,
        })
        refs.railBgmLbl:SetText(bgmOn and "听歌中" or "听歌")
        refs.railBgmLbl:SetFontColor(bgmOn and UITheme.C.green or UITheme.C.white)

        if showQq then
            local repliedMap = p1.qqReplied or {}
            local curMsg = Npcs.QQ_MESSAGES[1]
            for _, qr in ipairs(refs.qqRows) do
                local isSel = (qr.id == selectedQqId_)
                local isRep = (repliedMap[qr.id] ~= nil)
                qr.panel:SetStyle({
                    backgroundColor = isSel and { 44, 84, 142, 225 } or { 18, 28, 48, 175 },
                })
                qr.name:SetFontColor(isSel and UITheme.C.gold or UITheme.C.text)
                qr.dot:SetVisible(not isRep)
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
                        btn:SetVariant(already and "slate" or (rIdx == 1 and "cyan" or "gold"))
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
                local isRunning = (runCnt > 0) or (p1.activity == cell.key)
                cell.bg:SetStateFlags(isSel, isRunning, locked)
                cell.icon:SetSource("Textures/" .. g.icon, locked and 0.42 or 1.0)
                if locked then
                    cell.name:SetText(g.short .. "(Ch" .. g.minCh .. ")")
                    cell.name:SetFontColor(UITheme.C.textDim)
                elseif runCnt > 0 then
                    cell.name:SetText((runCnt > 1) and ("●" .. g.short .. "×" .. runCnt) or ("●" .. g.short .. ".exe"))
                    cell.name:SetFontColor(UITheme.C.green)
                else
                    cell.name:SetText(g.short .. ".exe")
                    cell.name:SetFontColor(isSel and UITheme.C.cyan or UITheme.C.white)
                end
            end
        end

        local g = Games.Get(selectedKey_)
        local locked = s.chapter < (g.minCh or 0)
        local sk = floor(p1.skill[selectedKey_] or 5)
        refs.deckGameTitle:SetText(g.name)
        refs.deckMultiTag:SetText("[" .. (g.multiLabel or "限单开") .. "]")
        refs.deckSkillLbl:SetText(string.format("熟练 %d/100", sk))

        local modes = g.modes or {}
        local curMode = (p1.workMode and p1.workMode[selectedKey_]) or 1
        for i = 1, 3 do
            local mc = refs.modeCards[i]
            local m = modes[i]
            if m then
                setVisibleDisplay(mc.panel, true)
                local selM = (curMode == i)
                mc.bg:SetPreset(selM and "cell_sel" or "cell", nil, locked and 0.48 or 1.0)
                mc.title:SetText((selM and "● " or "○ ") .. m.name)
                mc.title:SetFontColor(selM and UITheme.C.gold or UITheme.C.text)
                mc.tag:SetText(m.tag or "")
            else
                setVisibleDisplay(mc.panel, false)
            end
        end
        local selMObj = modes[curMode] or modes[1]
        refs.selModeDesc:SetText((selMObj and selMObj.desc) or g.desc)

        local pr = g.practice
        if pr then
            local costTxt = (pr.cost or 0) > 0 and ("¥" .. pr.cost) or "免费"
            refs.practiceName:SetText(string.format("练习：%s (%s · 精力%d 心情+%d 技术+%d)",
                pr.name, costTxt, pr.en or 0, pr.mo or 0, pr.skillGain or 0))
            refs.practiceBtn:SetBtnDisabled(locked or p1.st.en < 15 or s.cash < (pr.cost or 0))
        end

        local canOpen, blockReason = Work.CanOpenWindow(s, selectedKey_)
        if locked then
            refs.startBtn:SetLabel("第 " .. tostring(g.minCh) .. " 章解锁")
            refs.startBtn:SetVariant("slate")
            refs.startBtn:SetBtnDisabled(true)
        elseif not canOpen then
            refs.startBtn:SetLabel(blockReason or "当前无法多开该游戏")
            refs.startBtn:SetVariant("slate")
            refs.startBtn:SetBtnDisabled(true)
        elseif #wins > 0 then
            refs.startBtn:SetLabel(string.format("▶ 新建第 %d 个窗口 · %s", #wins + 1, g.short))
            refs.startBtn:SetVariant("gold")
            refs.startBtn:SetBtnDisabled(false)
        else
            refs.startBtn:SetLabel("▶ 启动 " .. g.short .. ".exe")
            refs.startBtn:SetVariant("gold")
            refs.startBtn:SetBtnDisabled(false)
        end

        refs.hideActionBtn:SetLabel(hasAnyWork and "切到后台挂机" or "离开电脑桌面")
    else
        for _, pill in ipairs(refs.liveStatPills) do
            local v = floor(p1.st[pill.key] or 0)
            pill.val:SetText(tostring(v))
            pill.val:SetFontColor((v < 30) and UITheme.C.red or pill.baseColor)
        end

        local actKey = (actWin and actWin.key) or p1.activity or selectedKey_
        local actG = Games.Get(actKey)
        local curWm = (actWin and actWin.mode) or (p1.workMode and p1.workMode[actG.key]) or 1
        local modeCfg = (actG.modes and actG.modes[curWm])
        local effPct = floor(Needs.Efficiency(s) * 100 + 0.5)
        local winEff, fpsTxt = Work.WindowEfficiency(s)
        local winEffPct = floor(winEff * 100 + 0.5)

        refs.liveClientIcon:SetSource("Textures/" .. actG.icon, 1.0)
        local winTag = (#wins > 0) and string.format("[窗%d/%d] ", actIdx or 1, #wins) or ""
        refs.liveClientTitle:SetText(winTag .. actG.name .. " · 实机客户端")
        refs.liveModeLbl:SetText(string.format("效率%d%% · 多开%d%% · %s",
            effPct, winEffPct, (#wins > 1) and fpsTxt or ((modeCfg and modeCfg.name) or actG.short)))

        local winGold = actWin and actWin.sessionGold or p1.sessionGold or 0
        local winCash = actWin and actWin.sessionCash or p1.sessionCash or 0
        if actG.key == "gold" or actG.key == "raid" or actG.key == "private" then
            refs.liveYieldLbl:SetText(string.format("本窗 +%.1f万币", winGold))
            refs.liveYieldLbl:SetFontColor(UITheme.C.gold)
        elseif actG.key == "account" and actWin and actWin.accountId then
            local prog, tgt = 0, 14
            for _, cand in ipairs(p1.accounts or {}) do
                if cand.id == actWin.accountId then prog, tgt = cand.progress, cand.target; break end
            end
            refs.liveYieldLbl:SetText(string.format("养号 %d/%d · +¥%.0f", prog, tgt, winCash))
            refs.liveYieldLbl:SetFontColor(UITheme.C.green)
        else
            refs.liveYieldLbl:SetText(string.format("本窗 +¥%.0f", winCash))
            refs.liveYieldLbl:SetFontColor(UITheme.C.green)
        end

        refs.liveLogStrategyLbl:SetText("当前战况 · " .. ((actWin and actWin.modeName) or (modeCfg and modeCfg.name) or actG.short))
        setVisibleDisplay(refs.fixLagBtn, p1.hallLagActive == true)

        local logs = (actWin and actWin.sessionLogs) or p1.sessionLogs or {}
        for i = 1, 2 do
            refs.liveLogLbls[i]:SetText(logs[i] or (i == 1 and "正在同步当前窗口实时战况..." or ""))
        end

        local chatList = Npcs.CAFE_CHATTER or {}
        local chatIdx = (floor((s.minute or 0) / 15) % max(1, #chatList)) + 1
        refs.ambientChatterLbl:SetText("💬 " .. (chatList[chatIdx] or ""))
        refs.hideActionBtn:SetLabel("切到后台挂机")
    end
end

return PcDesktopModal
