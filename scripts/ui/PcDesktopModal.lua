-- ============================================================================
-- PcDesktopModal: 超写实网吧机位桌 + 三档硬件分级横屏显示器 + 克制中性毛玻璃控台
--   * 1. 分机区写实硬件与桌面环境分级：
--        - 大厅(¥4/h)：宽黑塑料 60Hz 老机 + 物理OSD键 + 老机桌景
--        - 电竞区(¥7/h)：窄微框 144Hz + RGB底灯 + V型金属架 + RGB键盘桌景
--        - 包厢(¥12/h)：超薄钛金 240Hz OLED + 香槟金背光 + 豪华桌景
--   * 2. 显示器内 100% 纯粹真实电脑画面（锁屏 / Windows桌面 / 游戏窗+任务栏）
--   * 3. 屏外极简统一中性半透磨砂条，合二为一产出进度卡 + 全场唯一暖金主钮 + 完整露出键盘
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
local State = require("core/State")
local AdService = require("core/AdService")
local GameEngine = require("core/GameEngine")
local MiniPlayEngine = require("phase1/MiniPlayEngine")
local PcMiniPlayStage = require("ui/PcMiniPlayStage")
local PcLiveEventPopup = require("ui/PcLiveEventPopup")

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

local SPR_TEX = {
    gold_hero   = "Textures/ui_hd/pc/sprites/spr_gold_hero.png",
    gold_mob    = "Textures/ui_hd/pc/sprites/spr_gold_mob.png",
    priv_hero   = "Textures/ui_hd/pc/sprites/spr_priv_hero.png",
    priv_boss   = "Textures/ui_hd/pc/sprites/spr_priv_boss.png",
    boost_hero  = "Textures/ui_hd/pc/sprites/spr_boost_hero.png",
    boost_enemy = "Textures/ui_hd/pc/sprites/spr_boost_enemy.png",
    acc_hero1   = "Textures/ui_hd/pc/sprites/spr_acc_hero1.png",
    acc_hero2   = "Textures/ui_hd/pc/sprites/spr_acc_hero2.png",
    acc_mob     = "Textures/ui_hd/pc/sprites/spr_acc_mob.png",
    raid_enemy  = "Textures/ui_hd/pc/sprites/spr_raid_enemy.png",
    raid_loot   = "Textures/ui_hd/pc/sprites/spr_raid_loot.png",
    comp_host   = "Textures/ui_hd/pc/sprites/spr_comp_host.png",
    comp_rocket = "Textures/ui_hd/pc/sprites/spr_comp_rocket.png",
}

local DESK_BG_BY_SEAT = {
    hall    = "Textures/ui_hd/pc/pc_desk_hall.jpg",
    esports = "Textures/ui_hd/pc/pc_desk_esports.jpg",
    booth   = "Textures/ui_hd/pc/pc_desk_booth.jpg",
}

local WIN_WALLPAPER_TEX = "Textures/ui_hd/pc/pc_wallpaper.png"
local COIN_TEX          = "Textures/ui_hd/pc/pc_coin_pile.png"
local SQ_BUST_TEX       = "Textures/ui_hd/pc/pc_suwanqing_bust.png"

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
-- 1. 分机区第一人称网吧桌面环境底图
-- ============================================================================
local PcDeskBackdrop = UI.Widget:Extend("PcDeskBackdrop")
function PcDeskBackdrop:Init(props)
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
function PcDeskBackdrop:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local s = self.getState and self.getState()
    local seatId = (s and s.p1 and s.p1.seat) or "hall"
    local bgTex = DESK_BG_BY_SEAT[seatId] or DESK_BG_BY_SEAT.hall

    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, l.h)
    nvgFillColor(nvg, nvgRGBA(7, 9, 16, 255))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, bgTex, l.x, l.y, l.w, l.h, 1.0, "cover")

    -- 仅在上方壁面极轻压暗衬托显示器，底端桌面与机械键盘保持通透明亮
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y, l.w, l.h * 0.62)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + l.h * 0.62,
        nvgRGBA(6, 9, 16, 54), nvgRGBA(6, 9, 16, 0)))
    nvgFill(nvg)
    nvgRestore(nvg)
end

-- ============================================================================
-- 2. 超写实物理横屏显示器壳体 + 支架（大厅 / 电竞 / 包厢三档工艺外观）
-- ============================================================================
local PhysicalMonitorFrame = UI.Widget:Extend("PcPhysicalMonitorFrame")
function PhysicalMonitorFrame:Init(props)
    props = props or {}
    local getState = props.getState
    local getViewMode = props.getViewMode
    props.getState = nil
    props.getViewMode = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.getState = getState
    self.getViewMode = getViewMode
end
function PhysicalMonitorFrame:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 20 or l.h <= 30 then return end
    local s = self.getState and self.getState()
    local seatId = (s and s.p1 and s.p1.seat) or "hall"
    local vm = self.getViewMode and self.getViewMode() or "boot"
    local online = (s and s.p1 and s.p1.pcOnline) == true

    local x, y, w, h = l.x, l.y, l.w, l.h
    local sx, sy, sw, sh = x + 8, y + 7, w - 16, h - 25

    nvgSave(nvg)

    if seatId == "booth" then
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 14, y - 10, w + 28, h + 20, 22)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, 14, 24,
            nvgRGBA(255, 206, 118, 56), nvgRGBA(72, 180, 255, 0)))
        nvgFill(nvg)
        additiveEnd(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 3, w - 4, h - 2, 10)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x + 4, y + 3, w - 8, h - 6, 8, 12,
            nvgRGBA(2, 4, 10, 200), nvgRGBA(2, 4, 10, 0)))
        nvgFill(nvg)

        local bx, by, bw, bh = sx - 3.5, sy - 3.5, sw + 7, sh + 17.5
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, by, bw, bh, 7)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, bx, by, bx + bw, by + bh,
            nvgRGBA(78, 82, 96, 255), nvgRGBA(36, 38, 46, 255)))
        nvgFill(nvg)

        local cy = sy + sh
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 1, cy, bw - 2, 13, 3)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, bx, cy, bx + bw, cy,
            nvgRGBA(145, 118, 72, 245), nvgRGBA(218, 186, 124, 250)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 0.5, by + 0.5, bw - 1, bh - 1, 7)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(246, 224, 168, 165))
        nvgStroke(nvg)

        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 8)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(42, 30, 12, 235))
        nvgText(nvg, x + w * 0.5, cy + 6.8, "OLED PRO 240Hz")

        nvgBeginPath(nvg)
        nvgCircle(nvg, bx + bw - 12, cy + 6.8, 2.2)
        nvgFillColor(nvg, online and nvgRGBA(248, 252, 255, 245) or nvgRGBA(255, 178, 76, 235))
        nvgFill(nvg)

    elseif seatId == "esports" then
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 10, y - 6, w + 20, h + 14, 18)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, 10, 18,
            nvgRGBA(72, 212, 255, 52), nvgRGBA(180, 72, 255, 0)))
        nvgFill(nvg)
        additiveEnd(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 3, w - 4, h - 2, 9)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x + 3, y + 2, w - 6, h - 4, 8, 12,
            nvgRGBA(2, 5, 14, 195), nvgRGBA(2, 5, 14, 0)))
        nvgFill(nvg)

        local bx, by, bw, bh = sx - 4.5, sy - 4, sw + 9, sh + 19
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx, by, bw, bh, 6)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, bx, by, bx, by + bh,
            nvgRGBA(36, 44, 62, 255), nvgRGBA(18, 22, 34, 255)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 0.5, by + 0.5, bw - 1, bh - 1, 6)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(92, 186, 248, 145))
        nvgStroke(nvg)

        local cy = sy + sh + 12.2
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 16, cy, bw - 32, 2.2, 1.1)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, bx + 16, cy, bx + bw - 16, cy,
            nvgRGBA(68, 232, 255, 235), nvgRGBA(218, 86, 255, 235)))
        nvgFill(nvg)

        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 8)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(130, 228, 255, 230))
        nvgText(nvg, x + w * 0.5, sy + sh + 6.5, "ESPORTS 144Hz")

        nvgBeginPath(nvg)
        nvgCircle(nvg, bx + bw - 12, sy + sh + 7, 2.3)
        nvgFillColor(nvg, online and nvgRGBA(76, 228, 255, 250) or nvgRGBA(255, 152, 64, 235))
        nvgFill(nvg)

    else
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y + 3, w, h, 8)
        nvgFillColor(nvg, nvgRGBA(4, 6, 12, 175))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, 6)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(56, 60, 68, 255), nvgRGBA(32, 34, 40, 255)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx - 2, sy - 2, sw + 4, sh + 4, 3)
        nvgStrokeWidth(nvg, 1.5)
        nvgStrokeColor(nvg, nvgRGBA(18, 20, 24, 235))
        nvgStroke(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, 6)
        nvgStrokeWidth(nvg, 1.0)
        nvgStrokeColor(nvg, nvgRGBA(98, 104, 118, 130))
        nvgStroke(nvg)

        local chinY = sy + sh + 9
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgFontSize(nvg, 8.2)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(168, 174, 186, 210))
        nvgText(nvg, x + w * 0.5, chinY, "JSD-24  60Hz")

        for bi = 1, 4 do
            local bx = x + w - 58 + (bi - 1) * 9
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, bx, chinY - 2, 5.5, 4, 1)
            nvgFillColor(nvg, nvgRGBA(82, 86, 94, 245))
            nvgFill(nvg)
        end
        nvgBeginPath(nvg)
        nvgCircle(nvg, x + w - 14, chinY, 2.8)
        nvgFillColor(nvg, (online and vm ~= "boot") and nvgRGBA(78, 232, 118, 250) or nvgRGBA(255, 148, 48, 245))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, sy, sw, sh, 2.5)
    nvgFillColor(nvg, nvgRGBA(6, 8, 14, 255))
    nvgFill(nvg)

    nvgRestore(nvg)
end

local PhysicalMonitorStand = UI.Widget:Extend("PcPhysicalMonitorStand")
function PhysicalMonitorStand:Init(props)
    props = props or {}
    local getState = props.getState
    props.getState = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.getState = getState
end
function PhysicalMonitorStand:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 40 or l.h <= 10 then return end
    local s = self.getState and self.getState()
    local seatId = (s and s.p1 and s.p1.seat) or "hall"
    local cx = l.x + l.w * 0.5
    local y, h = l.y, l.h

    nvgSave(nvg)
    if seatId == "booth" then
        nvgBeginPath(nvg)
        nvgEllipse(nvg, cx, y + h - 4, 68, 6)
        nvgFillColor(nvg, nvgRGBA(2, 4, 10, 175))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - 13, y - 3)
        nvgLineTo(nvg, cx + 13, y - 3)
        nvgLineTo(nvg, cx + 18, y + h - 9)
        nvgLineTo(nvg, cx - 18, y + h - 9)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx - 18, y, cx + 18, y,
            nvgRGBA(118, 114, 108, 255), nvgRGBA(214, 194, 152, 255)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - 58, y + h - 10, 116, 7.5, 3.2)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx - 58, y + h - 10, cx + 58, y + h - 2,
            nvgRGBA(146, 138, 126, 255), nvgRGBA(224, 198, 146, 255)))
        nvgFill(nvg)
    elseif seatId == "esports" then
        nvgBeginPath(nvg)
        nvgEllipse(nvg, cx, y + h - 3, 80, 5.5)
        nvgFillColor(nvg, nvgRGBA(2, 6, 16, 185))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx - 11, y + h - 14)
        nvgLineTo(nvg, cx - 72, y + h - 3)
        nvgLineTo(nvg, cx - 58, y + h - 2)
        nvgLineTo(nvg, cx, y + h - 8)
        nvgLineTo(nvg, cx + 58, y + h - 2)
        nvgLineTo(nvg, cx + 72, y + h - 3)
        nvgLineTo(nvg, cx + 11, y + h - 14)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx - 72, y + h - 14, cx + 72, y + h,
            nvgRGBA(68, 80, 104, 255), nvgRGBA(30, 36, 48, 255)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - 12, y - 3, 24, h - 8, 2)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx - 12, y, cx + 12, y,
            nvgRGBA(52, 62, 82, 255), nvgRGBA(24, 30, 44, 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, cx - 1.5, y + 3, 3, h - 19)
        nvgFillColor(nvg, nvgRGBA(82, 226, 255, 220))
        nvgFill(nvg)
    else
        nvgBeginPath(nvg)
        nvgEllipse(nvg, cx, y + h - 3, 66, 6.5)
        nvgFillColor(nvg, nvgRGBA(4, 5, 8, 175))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgEllipse(nvg, cx, y + h - 7, 60, 7.5)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, y + h - 14, cx, y + h,
            nvgRGBA(60, 64, 72, 255), nvgRGBA(28, 30, 36, 255)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - 17, y - 2, 34, h - 8, 3)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, cx - 17, y, cx + 17, y,
            nvgRGBA(42, 46, 52, 255), nvgRGBA(66, 70, 78, 255)))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

local MonitorScreenBg = UI.Widget:Extend("PcMonitorScreenBg")
function MonitorScreenBg:Init(props)
    props = props or {}
    local getViewMode = props.getViewMode
    props.getViewMode = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.getViewMode = getViewMode
end
function MonitorScreenBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local vm = self.getViewMode and self.getViewMode() or "boot"
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    if vm == "boot" then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + l.h,
            nvgRGBA(14, 18, 28, 255), nvgRGBA(7, 10, 16, 255)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, l.x + l.w * 0.5, l.y + l.h * 0.45, l.w * 0.46)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, l.x + l.w * 0.5, l.y + l.h * 0.45, 6, l.w * 0.46,
            nvgRGBA(46, 98, 175, 38), nvgRGBA(8, 12, 22, 0)))
        nvgFill(nvg)
    elseif vm == "desktop" then
        UITheme.DrawImageFit(nvg, WIN_WALLPAPER_TEX, l.x, l.y, l.w, l.h, 0.96, "cover")
    else
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillColor(nvg, nvgRGBA(12, 16, 26, 255))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

local WindowsTaskbarWidget = UI.Widget:Extend("PcWindowsTaskbar")
function WindowsTaskbarWidget:Init(props)
    props = props or {}
    local getState = props.getState
    local getViewMode = props.getViewMode
    props.getState = nil
    props.getViewMode = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self.getState = getState
    self.getViewMode = getViewMode
end
function WindowsTaskbarWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 20 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local s = self.getState and self.getState()
    local vm = self.getViewMode and self.getViewMode() or "desktop"
    local actWin = s and Work.GetActiveWindow(s)
    local actG = actWin and Games.Get(actWin.key)
    local clk = s and Clock.FormatTime(s.minute or 0) or "18:30"

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(12, 18, 30, 242))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x, y + 0.5)
    nvgLineTo(nvg, x + w, y + 0.5)
    nvgStrokeWidth(nvg, 0.8)
    nvgStrokeColor(nvg, nvgRGBA(110, 175, 255, 65))
    nvgStroke(nvg)

    local sx, sy = x + 8, y + (h - 10) * 0.5
    nvgBeginPath(nvg)
    nvgRect(nvg, sx, sy, 4.5, 4.5)
    nvgRect(nvg, sx + 5.5, sy, 4.5, 4.5)
    nvgRect(nvg, sx, sy + 5.5, 4.5, 4.5)
    nvgRect(nvg, sx + 5.5, sy + 5.5, 4.5, 4.5)
    nvgFillColor(nvg, nvgRGBA(92, 198, 255, 240))
    nvgFill(nvg)

    local tabX = sx + 17
    local tabLabel = (vm == "live" and actG) and (actG.name or actG.short) or "资源管理器 · 游戏合集"
    local tabW = min(132, w - 106)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, tabX, y + 2.5, tabW, h - 5, 3)
    nvgFillColor(nvg, vm == "live" and nvgRGBA(44, 82, 136, 215) or nvgRGBA(32, 46, 74, 195))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, tabX + 4, y + h - 2, tabW - 8, 1.5)
    nvgFillColor(nvg, vm == "live" and nvgRGBA(98, 218, 255, 245) or nvgRGBA(255, 206, 92, 225))
    nvgFill(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 8.8)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(236, 244, 255, 240))
    nvgIntersectScissor(nvg, tabX + 4, y, tabW - 8, h)
    nvgText(nvg, tabX + 6, y + h * 0.5, tabLabel)
    nvgRestore(nvg)

    nvgSave(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 8.8)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(224, 236, 255, 232))
    nvgText(nvg, x + w - 8, y + h * 0.5, clk)

    local tx = x + w - 46
    for i = 1, 3 do
        local bh = 2 + i * 2
        nvgBeginPath(nvg)
        nvgRect(nvg, tx + (i - 1) * 3, y + h * 0.5 + 4 - bh, 2, bh)
        nvgFillColor(nvg, nvgRGBA(160, 224, 255, 220))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

-- ============================================================================
-- 3. 克制统一中性磨砂玻璃原语（告别彩框套框，视觉焦点只给暖金主动作与游戏画面）
-- ============================================================================
local NeutralGlassBar = UI.Widget:Extend("PcNeutralGlassBar")
function NeutralGlassBar:Init(props)
    props = props or {}
    local radius = props.radius or 11
    local selected = props.selected == true
    local alert = props.alert == true
    local warm = props.warm == true
    props.radius = nil
    props.selected = nil
    props.alert = nil
    props.warm = nil
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._r = radius
    self._selected = selected
    self._alert = alert
    self._warm = warm
end
function NeutralGlassBar:SetVisualState(sel, alert)
    if sel ~= nil then self._selected = not not sel end
    if alert ~= nil then self._alert = not not alert end
end
function NeutralGlassBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local x, y, w, h, r = l.x, l.y, l.w, l.h, self._r

    nvgSave(nvg)
    -- 极柔和环境投影
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y + 2, w, h, r)
    nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, r, 10,
        nvgRGBA(3, 5, 10, 128), nvgRGBA(3, 5, 10, 0)))
    nvgFill(nvg)

    -- 温润透亮烟灰磨砂玻璃
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    if self._alert then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(112, 74, 50, 198), nvgRGBA(70, 44, 32, 214)))
    elseif self._selected then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(96, 84, 60, 194), nvgRGBA(56, 50, 40, 210)))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(78, 76, 84, 174), nvgRGBA(48, 48, 56, 192)))
    end
    nvgFill(nvg)

    -- 上半 45% 极柔玻璃通透反光
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 1, y + 1, math.max(0, w - 2), h * 0.45, math.max(2, r - 1))
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h * 0.45,
        nvgRGBA(255, 255, 255, 18), nvgRGBA(255, 255, 255, 0)))
    nvgFill(nvg)

    -- 产出主卡左侧金币柔和暖背光
    if self._warm then
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, x + 30, y + h * 0.5, 28)
        nvgFillPaint(nvg, nvgRadialGradient(nvg, x + 30, y + h * 0.5, 3, 28,
            nvgRGBA(255, 196, 68, 56), nvgRGBA(255, 175, 40, 0)))
        nvgFill(nvg)
        additiveEnd(nvg)
    end

    -- 顶部 1px 清晰玻璃高光线
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x + r, y + 0.8)
    nvgLineTo(nvg, x + w - r, y + 0.8)
    nvgStrokeWidth(nvg, 0.9)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, self._selected and 155 or 136))
    nvgStroke(nvg)

    -- 四周清晰磨砂玻璃描边（常温柔白透明，仅选中/告警泛暖金/琥珀）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, self._selected and 1.35 or 1.0)
    if self._alert then
        nvgStrokeColor(nvg, nvgRGBA(252, 184, 102, 225))
    elseif self._selected then
        nvgStrokeColor(nvg, nvgRGBA(248, 206, 98, 238))
    else
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 96))
    end
    nvgStroke(nvg)
    nvgRestore(nvg)
end

local function makeHairDivider(h)
    return UI.Panel {
        width = 1, height = h or 18, flexShrink = 0,
        borderWidth = 0, backgroundColor = { 255, 255, 255, 68 },
    }
end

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
    local r = 8

    if not self._disabled then
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 4, y - 3, w + 8, h + 6, r + 3)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, x, y, w, h, r, 8,
            nvgRGBA(246, 194, 68, 42), nvgRGBA(246, 172, 32, 0)))
        nvgFill(nvg)
        additiveEnd(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    if self._disabled then
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(76, 76, 84, 180), nvgRGBA(50, 52, 60, 200)))
    else
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
            nvgRGBA(250, 214, 108, 255), nvgRGBA(224, 158, 42, 255)))
    end
    nvgFill(nvg)

    if not self._disabled then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 1.2, w - 4, h * 0.42, r - 2)
        nvgFillColor(nvg, nvgRGBA(255, 252, 236, 78))
        nvgFill(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, self._disabled and nvgRGBA(255, 255, 255, 52) or nvgRGBA(255, 244, 198, 220))
    nvgStroke(nvg)
end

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
    local r = 6

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(18, 22, 30, 220))
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, self._tex, x + 1, y + 1, w - 2, h - 2, self._sel and 0.96 or 0.62, "cover")
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - 13, w, 13)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h - 13, x, y + h,
        nvgRGBA(10, 12, 18, 0), nvgRGBA(10, 12, 18, 220)))
    nvgFill(nvg)
    nvgRestore(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.6, y + 0.6, w - 1.2, h - 1.2, r)
    nvgStrokeWidth(nvg, self._sel and 1.3 or 0.8)
    nvgStrokeColor(nvg, self._sel and nvgRGBA(255, 214, 96, 235) or nvgRGBA(255, 255, 255, 68))
    nvgStroke(nvg)
end

local CycleBar = UI.Widget:Extend("PcCycleBar")
function CycleBar:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._ratio = 0
    self._col = { 255, 198, 72 }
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
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 34))
    nvgFill(nvg)
    local fw = l.w * self._ratio
    if fw >= 1.5 then
        local c = self._col
        local dw = math.min(l.w, math.max(l.h, fw))
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, dw, l.h, rad)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + dw, l.y,
            nvgRGBA(math.floor(c[1] * 0.82), math.floor(c[2] * 0.68), math.floor(c[3] * 0.55), 255),
            nvgRGBA(c[1], c[2], c[3], 255)))
        nvgFill(nvg)
    end
end

local PropArtWidget = UI.Widget:Extend("PcPropArtWidget")
function PropArtWidget:Init(props)
    props = props or {}
    local src = props.src or ""
    local r = props.radius or 0
    props.src = nil
    props.radius = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self._src = src
    self._alpha = 1.0
    self._r = r
end
function PropArtWidget:SetSource(src, alpha)
    self._src = src or ""
    if alpha then self._alpha = alpha end
end
function PropArtWidget:Render(nvg)
    if not self._src or self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    if self._r > 0 then
        UITheme.DrawImageRounded(nvg, self._src, l.x, l.y, l.w, l.h, self._r, self._alpha, "cover")
    else
        UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, self._alpha, "contain")
    end
end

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
    elseif k == "log" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 2, w - 4, h - 4, 2.5)
        nvgFillColor(nvg, nvgRGBA(224, 186, 128, 42))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(232, 202, 146, 230))
        nvgStroke(nvg)
        for i = 1, 3 do
            local ly = y + 5 + (i - 1) * 3.5
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, x + 5, ly)
            nvgLineTo(nvg, x + w - (i == 3 and 8 or 5), ly)
            nvgStroke(nvg)
        end
    elseif k == "monitor" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + w * 0.28, y + h * 0.20)
        nvgLineTo(nvg, x + w * 0.80, y + h * 0.50)
        nvgLineTo(nvg, x + w * 0.28, y + h * 0.80)
        nvgClosePath(nvg)
        nvgFillColor(nvg, nvgRGBA(238, 214, 174, 240))
        nvgFill(nvg)
    elseif k == "power" then
        local r = min(w, h) * 0.36
        nvgBeginPath(nvg)
        nvgArc(nvg, cx, cy + 0.5, r, -0.9, pi + 0.9, NVG_CW or 2)
        nvgStrokeWidth(nvg, 1.6)
        nvgStrokeColor(nvg, nvgRGBA(246, 124, 108, 245))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx, cy - r - 1)
        nvgLineTo(nvg, cx, cy + 1)
        nvgStroke(nvg)
    elseif k == "bolt" then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx + w * 0.08, y + 2)
        nvgLineTo(nvg, cx - w * 0.26, cy + 1)
        nvgLineTo(nvg, cx - w * 0.02, cy + 1)
        nvgLineTo(nvg, cx - w * 0.10, y + h - 2)
        nvgLineTo(nvg, cx + w * 0.26, cy - 1)
        nvgLineTo(nvg, cx + w * 0.02, cy - 1)
        nvgClosePath(nvg)
        nvgFillColor(nvg, nvgRGBA(126, 236, 178, 245))
        nvgFill(nvg)
    end
end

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
    local pad = 1.5
    local rx, ry, rw, rh = x + pad, y + pad, w - pad * 2, h - pad * 2
    local r = 6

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

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx + 3, ry + rh - 12, 9, 9, 1.5)
    nvgFillColor(nvg, nvgRGBA(244, 248, 255, 225))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, rx + 5.2, ry + rh - 5.2)
    nvgLineTo(nvg, rx + 9.6, ry + rh - 9.6)
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, nvgRGBA(24, 96, 210, 245))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, rx + 0.6, ry + 0.6, rw - 1.2, rh - 1.2, r)
    if self._selected then
        nvgStrokeWidth(nvg, 2.0)
        nvgStrokeColor(nvg, nvgRGBA(255, 214, 96, 250))
    elseif self._running then
        nvgStrokeWidth(nvg, 1.6)
        nvgStrokeColor(nvg, nvgRGBA(88, 244, 172, 240))
    else
        nvgStrokeWidth(nvg, 0.9)
        nvgStrokeColor(nvg, nvgRGBA(160, 200, 245, 118))
    end
    nvgStroke(nvg)
end

-- ============================================================================
-- 4. NanoVG 实机游戏画面监视器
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
    nvgRoundedRect(nvg, bx0 - 4, by0 - 2, barW + 8, 20, 5)
    nvgFillColor(nvg, nvgRGBA(8, 12, 24, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(120, 175, 245, 95))
    nvgStroke(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, bx0 - 15, by0 + 8, 7)
    nvgFillColor(nvg, nvgRGBA(215, 42, 62, 235))
    nvgFill(nvg)

    nvgBeginPath(nvg)
    nvgCircle(nvg, bx0 + barW + 15, by0 + 8, 7)
    nvgFillColor(nvg, nvgRGBA(32, 135, 245, 235))
    nvgFill(nvg)

    local keys = { "Q", "W", "E", "R", "A", "S" }
    local cols = {
        { 255, 175, 55 }, { 80, 215, 255 }, { 255, 96, 175 },
        { 185, 115, 255 }, { 96, 235, 155 }, { 255, 215, 85 },
    }
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    for i = 1, 6 do
        local sx = bx0 + (i - 1) * 24 + 3
        local col = cols[i]
        local cd = (t * (0.4 + i * 0.13)) % 1.0
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, sx, by0 + 1, 18, 14, 2.5)
        nvgFillColor(nvg, nvgRGBA(col[1], col[2], col[3], 150))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRect(nvg, sx, by0 + 1, 18, 14 * cd)
        nvgFillColor(nvg, nvgRGBA(6, 10, 22, 155))
        nvgFill(nvg)
        nvgFontSize(nvg, 8.5)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(248, 252, 255, 240))
        nvgText(nvg, sx + 9, by0 + 8, keys[i], nil)
    end
end

local function drawGameSprite(nvg, key, cx, cy, size, opts)
    opts = opts or {}
    local shadowY = opts.shadowY or (cy + size * 0.41)
    if opts.shadow ~= false then
        nvgBeginPath(nvg)
        nvgEllipse(nvg, cx, shadowY, size * 0.28, max(3, size * 0.08))
        nvgFillColor(nvg, nvgRGBA(0, 0, 0, opts.shadowAlpha or 145))
        nvgFill(nvg)
    end
    if opts.auraCol then
        additiveBegin(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, size * 0.36)
        nvgFillColor(nvg, nvgRGBA(opts.auraCol[1], opts.auraCol[2], opts.auraCol[3], opts.auraCol[4] or 70))
        nvgFill(nvg)
        additiveEnd(nvg)
    end
    nvgSave(nvg)
    nvgTranslate(nvg, cx, cy)
    if opts.rot and opts.rot ~= 0 then
        nvgRotate(nvg, opts.rot)
    end
    local sx = opts.sx or 1.0
    local sy = opts.sy or 1.0
    if sx ~= 1.0 or sy ~= 1.0 then
        nvgScale(nvg, sx, sy)
    end
    UITheme.DrawImageFit(nvg, SPR_TEX[key], -size * 0.5, -size * 0.5, size, size, opts.alpha or 1.0, "contain")
    nvgRestore(nvg)
end

local function drawUnitHpBar(nvg, cx, topY, bw, ratio, fillCol)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - bw * 0.5, topY, bw, 4, 2)
    nvgFillColor(nvg, nvgRGBA(8, 10, 18, 210))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, cx - bw * 0.5 + 0.5, topY + 0.5, max(2, (bw - 1) * max(0.06, min(1, ratio))), 3, 1.5)
    nvgFillColor(nvg, nvgRGBA(fillCol[1], fillCol[2], fillCol[3], 245))
    nvgFill(nvg)
end

local function drawSlashArc(nvg, cx, cy, r, phase, col)
    if phase >= 0.65 then return end
    local a1 = -1.0 + phase * 1.45
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgArc(nvg, cx, cy, r + phase * 14, a1, a1 + 1.45, NVG_CW or 2)
    nvgStrokeWidth(nvg, 4.2)
    nvgStrokeColor(nvg, nvgRGBA(col[1], col[2], col[3], floor(220 * (1 - phase))))
    nvgStroke(nvg)
    additiveEnd(nvg)
end

local function overlayGoldDungeon(nvg, x, y, w, h, t, s, win)
    local p1 = s and s.p1
    local dual = p1 and p1.dualOpen
    local wm = (win and win.mode) or (p1 and p1.workMode and p1.workMode.gold) or 1
    local tt = t * ((wm == 2) and 1.35 or ((wm == 3) and 1.55 or 1.0))

    for m = 1, 2 do
        local cycle = (tt * 0.45 + m * 0.44) % 1.0
        local mx = x + w * (0.83 - cycle * 0.25)
        local my = y + h * (0.48 + (m - 1) * 0.14) - abs(sin(tt * 5.2 + m)) * 4
        local sz = (m == 1) and 54 or 64
        local hitShake = (cycle > 0.55) and sin(tt * 38 + m) * 2.5 or 0
        drawGameSprite(nvg, "gold_mob", mx + hitShake, my, sz, {
            rot = (cycle > 0.55) and 0.09 or 0,
            auraCol = (cycle > 0.55) and { 255, 110, 95, 85 } or { 155, 70, 235, 55 },
        })
        drawUnitHpBar(nvg, mx, my - sz * 0.48, 30, 1 - cycle * 0.85, { 255, 78, 88 })
    end

    for c = 1, (dual and 2 or 1) do
        local slash = (tt * 2.1 + c * 0.45) % 1.0
        local lunge = (slash < 0.35) and sin(slash / 0.35 * pi) * 14 or 0
        local hx = x + w * (c == 1 and 0.30 or 0.18) + lunge
        local hy = y + h * (c == 1 and 0.54 or 0.62) - abs(sin(tt * 4 + c)) * 3
        local sz = (c == 1) and 68 or 58
        drawGameSprite(nvg, "gold_hero", hx, hy, sz, {
            rot = (slash < 0.35) and 0.08 or sin(tt * 2 + c) * 0.03,
            sx = 1 + abs(sin(tt * 3)) * 0.04,
            auraCol = (c == 1) and { 255, 68, 72, 68 } or { 255, 196, 72, 60 },
        })
        drawSlashArc(nvg, hx + 22, hy - 4, 24, slash, { 255, 195, 68 })
    end

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 13)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    local dmgY = y + h * 0.28 - ((tt * 24) % 16)
    nvgFillColor(nvg, nvgRGBA(255, 200, 62, 245))
    nvgText(nvg, x + w * 0.66, dmgY, "-18427", nil)
    drawSkillHotbar(nvg, x, y, w, h, tt)
end

local function overlayRaidFps(nvg, x, y, w, h, t, s, win)
    local p1 = s and s.p1
    local tier = (win and win.raidTier) or (p1 and p1.raidTier) or 1
    local prog = (t * 0.35) % 1.0

    local ex = x + w * 0.69 + sin(t * 1.9) * 6
    local ey = y + h * 0.51 + cos(t * 2.8) * 3
    drawGameSprite(nvg, "raid_enemy", ex, ey, 68, {
        rot = sin(t * 2.2) * 0.04,
        auraCol = (prog > 0.72) and { 255, 92, 80, 90 } or { 255, 155, 64, 48 },
    })
    drawUnitHpBar(nvg, ex, ey - 33, 34, 1 - prog * 0.78, { 255, 95, 86 })

    local lootPulse = 0.5 + 0.5 * sin(t * 4.2)
    local lx = x + w * 0.26
    local ly = y + h * 0.54 - sin(t * 3.1) * 5
    drawGameSprite(nvg, "raid_loot", lx, ly, 42 + lootPulse * 4, {
        shadow = false,
        rot = sin(t * 2.4) * 0.08,
        auraCol = { 255, 68, 86, floor(80 + lootPulse * 65) },
    })

    local rx, ry, rr = x + w - 32, y + 30, 18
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

    local cx, cy = ex - 6 + sin(t * 4.0) * 6, ey - 8 + cos(t * 3.1) * 4
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, 12)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(255, 86, 92, 175))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, 2.2)
    nvgFillColor(nvg, nvgRGBA(255, 95, 95, 250))
    nvgFill(nvg)
    additiveEnd(nvg)

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 12, y + h - 26, 150, 18, 4)
    nvgFillColor(nvg, nvgRGBA(8, 20, 18, 215))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 14, y + h - 13, 146 * prog, 3, 1.5)
    nvgFillColor(nvg, nvgRGBA(255, 206, 72, 235))
    nvgFill(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 9.5)
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(165, 248, 195, 240))
    local tNames = { "裸跑刀", "四级半装", "六套满改" }
    nvgText(nvg, x + 16, y + h - 20, "开箱搜刮中 · " .. (tNames[tier] or "裸跑刀"), nil)

    local ab = s and State.EnsureAdBuffs(s)
    if ab and (ab.raidDoubleRounds or 0) > 0 then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 96, y + 8, 82, 20, 5)
        nvgFillColor(nvg, nvgRGBA(215, 42, 62, 225))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1)
        nvgStrokeColor(nvg, nvgRGBA(255, 210, 72, 240))
        nvgStroke(nvg)
        nvgFontSize(nvg, 9.5)
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFillColor(nvg, nvgRGBA(255, 232, 130, 255))
        nvgText(nvg, x + 137, y + 18, "爆率×2·剩" .. ab.raidDoubleRounds .. "轮", nil)
    end
end

local function overlayMobaArena(nvg, x, y, w, h, t, s, win)
    local p1 = s and s.p1
    local p1x, p1y = x + w * 0.30 + sin(t * 2.8) * 10, y + h * 0.53 + cos(t * 2.3) * 6
    local p2x, p2y = x + w * 0.70 + cos(t * 2.6) * 8, y + h * 0.45 + sin(t * 2.1) * 6

    local shot = (t * 2.4) % 1.0
    additiveBegin(nvg)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, p1x + 18, p1y - 4)
    nvgLineTo(nvg, p1x + 18 + (p2x - p1x - 22) * shot, p1y - 4 + (p2y - p1y) * shot)
    nvgStrokeWidth(nvg, 3.0)
    nvgStrokeColor(nvg, nvgRGBA(72, 225, 255, 210))
    nvgStroke(nvg)
    additiveEnd(nvg)

    drawGameSprite(nvg, "boost_hero", p1x, p1y, 64, {
        rot = sin(t * 3.1) * 0.05,
        auraCol = { 72, 210, 255, 72 },
    })
    drawGameSprite(nvg, "boost_enemy", p2x + (shot > 0.85 and 3 or 0), p2y, 60, {
        rot = -sin(t * 2.9) * 0.05,
        auraCol = { 215, 72, 255, 70 },
    })
    drawUnitHpBar(nvg, p2x, p2y - 31, 32, 1 - shot * 0.65, { 255, 92, 118 })

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 11)
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_TOP or 8))
    nvgFillColor(nvg, nvgRGBA(255, 224, 110, 245))
    local leftM = floor(((win and win.boostLeft) or (p1 and p1.boostLeft) or 4) * 30)
    nvgText(nvg, x + w - 10, y + 10, string.format("巅峰推塔中 · 剩 %d分交单", leftM), nil)
    drawSkillHotbar(nvg, x, y, w, h, t)
end

local function overlayCompanionVoice(nvg, x, y, w, h, t)
    local hx = x + w * 0.65
    local hy = y + h * 0.58 - abs(sin(t * 2.5)) * 3
    drawGameSprite(nvg, "comp_host", hx, hy, 96, {
        shadow = false,
        rot = sin(t * 1.8) * 0.03,
        auraCol = { 255, 115, 205, 65 },
    })

    for r = 1, 2 do
        local fly = (t * 0.52 + (r - 1) * 0.48) % 1.0
        local rx = x + w * (0.14 + fly * 0.34)
        local ry = y + h * (0.64 - fly * 0.42)
        drawGameSprite(nvg, "comp_rocket", rx, ry, 34, {
            shadow = false,
            alpha = (fly < 0.85) and 1.0 or (1.0 - (fly - 0.85) / 0.15),
            auraCol = { 255, 205, 88, 72 },
        })
    end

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
    local slash = (t * 2.3) % 1.0
    local lunge = (slash < 0.35) and sin(slash / 0.35 * pi) * 16 or 0
    local hx, hy = x + w * 0.31 + lunge, y + h * 0.54 - abs(sin(t * 3.8)) * 3
    local bx, by = x + w * 0.70 + (slash < 0.4 and 4 or 0), y + h * 0.50

    drawGameSprite(nvg, "priv_boss", bx, by, 72, {
        rot = (slash < 0.4) and 0.07 or sin(t * 2) * 0.03,
        auraCol = { 255, 92, 36, 75 },
    })
    drawUnitHpBar(nvg, bx, by - 36, 38, 1 - slash * 0.5, { 255, 128, 42 })

    drawGameSprite(nvg, "priv_hero", hx, hy, 74, {
        rot = (slash < 0.35) and 0.09 or 0,
        auraCol = { 255, 204, 68, 80 },
    })
    drawSlashArc(nvg, hx + 24, hy - 6, 26, slash, { 255, 212, 62 })

    local dmgY = y + h * 0.25 - ((t * 24) % 14)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 14)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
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
    local openCnt = (p1 and p1.multiOpen) and min(5, max(3, p1.multiOpen)) or 5
    local bossX, bossY = x + w * 0.77, y + h * 0.49 - abs(sin(t * 3.1)) * 3
    drawGameSprite(nvg, "acc_mob", bossX, bossY, 64, {
        rot = sin(t * 4.5) * 0.05,
        auraCol = { 72, 235, 165, 70 },
    })
    drawUnitHpBar(nvg, bossX, bossY - 32, 34, 0.25 + 0.65 * abs(cos(t * 0.8)), { 96, 235, 165 })

    local slots = {
        { 0.16, 0.45 }, { 0.29, 0.39 }, { 0.23, 0.60 }, { 0.39, 0.55 }, { 0.48, 0.44 },
    }
    for i = 1, openCnt do
        local sp = slots[i]
        local key = (i % 2 == 1) and "acc_hero1" or "acc_hero2"
        local hx = x + w * sp[1] + sin(t * 3.2 + i) * 4
        local hy = y + h * sp[2] - abs(sin(t * 4.1 + i * 0.9)) * 3
        drawGameSprite(nvg, key, hx, hy, 44, {
            auraCol = (i % 2 == 1) and { 72, 210, 255, 55 } or { 255, 195, 68, 55 },
        })
    end
    drawSlashArc(nvg, bossX - 20, bossY - 4, 22, (t * 1.9) % 1.0, { 96, 225, 255 })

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

    -- 统一左上角交互入口角标：点击显示器画面直入该游戏的无脑盲盒手操舞台
    local px, py, pw, ph = l.x + 8, l.y + 8, 82, 20
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, px, py, pw, ph, 6)
    nvgFillColor(nvg, nvgRGBA(12, 22, 42, 218))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.1)
    nvgStrokeColor(nvg, nvgRGBA(255, 210, 84, 235))
    nvgStroke(nvg)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgFontSize(nvg, 10)
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFillColor(nvg, nvgRGBA(255, 224, 104, 255))
    nvgText(nvg, px + pw * 0.5, py + ph * 0.5, MiniPlayEngine.GetEntryTag(act), nil)

    if en < 28 then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillPaint(nvg, nvgBoxGradient(nvg, l.x + 26, l.y + 20, l.w - 52, l.h - 40, 14, 42,
            nvgRGBA(4, 6, 14, 0), nvgRGBA(4, 6, 14, 140)))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

-- ============================================================================
-- Modal 主体状态与极简清爽版面引用
-- ============================================================================
local stateRef = nil
local actionsRef = {}
local overlay_ = nil
local isOpen_ = false
local viewMode_ = "boot"   -- "boot" | "desktop" | "live"
local subView_ = "explorer"   -- "explorer" | "qq"
local selectedKey_ = "gold"
local selectedQqId_ = "teacher"

local screenBootView_ = nil
local screenDesktopView_ = nil
local screenLiveView_ = nil
local consoleBootView_ = nil
local consoleOnlineWrap_ = nil
local consoleDesktopPanel_ = nil
local consoleLivePanel_ = nil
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
    addWinLbl = nil,
    folderTabBtn = nil,
    folderTabLbl = nil,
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
    featDesc = nil,
    practiceBtn = nil,
    practiceBtnLbl = nil,
    startBtn = nil,
    startBtnBg = nil,
    startBtnIcon = nil,
    startBtnLbl = nil,

    liveClientIcon = nil,
    liveClientTitle = nil,
    liveClockLbl = nil,
    liveSeatCashLbl = nil,
    liveHeroImg = nil,
    liveYieldLbl = nil,
    liveEstValLbl = nil,
    liveCyclePctLbl = nil,
    liveCycleBar = nil,
    cashOutBtn = nil,
    cashOutBg = nil,
    cashOutLbl = nil,
    liveEnvBadgeLbl = nil,
    liveCleanDeskBtn = nil,
    liveCleanDeskBg = nil,
    liveCleanDeskLbl = nil,
    fixLagBtn = nil,
    fixLagBg = nil,
    fixLagLbl = nil,
    liveLogLbls = {},
    ambientChatterLbl = nil,

    deckMultiTag = nil,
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
    local paths = { WIN_WALLPAPER_TEX, COIN_TEX, SQ_BUST_TEX }
    for _, p in pairs(DESK_BG_BY_SEAT) do paths[#paths + 1] = p end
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

    -- =======================================================================
    -- A. 屏上单条一体化温润磨砂状态栏 (height = 32)
    -- =======================================================================
    refs.topSeatLbl = UI.Label {
        text = "大厅·38号 00:00", fontSize = 12, fontWeight = "normal", color = UITheme.C.white,
        height = 17, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.topCardLbl = UI.Label {
        text = "卡¥0", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold,
        height = 17, whiteSpace = "nowrap", flexShrink = 0,
    }
    refs.topCashLbl = UI.Label {
        text = "¥68", fontSize = 12.5, fontWeight = "normal", color = UITheme.C.white,
        height = 17, whiteSpace = "nowrap", flexShrink = 0,
    }
    refs.topEnLbl = UI.Label {
        text = "精68", fontSize = 12, fontWeight = "normal", color = UITheme.C.green,
        height = 17, whiteSpace = "nowrap", flexShrink = 0,
    }

    local closePlainBtn = UI.Panel {
        width = 22, height = 22, flexShrink = 0, justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UI.Label { text = "×", fontSize = 15, fontWeight = "normal", color = UITheme.C.textSub } },
        onClick = function() Audio.Play("wb_click"); PcDesktopModal.Close() end,
    }

    local topStatusBar = UI.Panel {
        width = "94%", height = 32, flexShrink = 0, paddingHorizontal = 11, gap = 8,
        flexDirection = "row", alignItems = "center", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            NeutralGlassBar { radius = 12 },
            UI.Row {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 20, gap = 6, alignItems = "center",
                children = {
                    UI.Panel { width = 6, height = 6, borderRadius = 3, backgroundColor = UITheme.C.green, flexShrink = 0 },
                    refs.topSeatLbl,
                    refs.topCardLbl,
                },
            },
            makeHairDivider(14),
            UI.Row {
                height = 20, gap = 6, flexShrink = 0, alignItems = "center",
                children = {
                    UITheme.HDImage { src = "Textures/ui_hd/icons/cash.png", width = 12, height = 12 },
                    refs.topCashLbl,
                    refs.topEnLbl,
                    closePlainBtn,
                },
            },
        },
    }

    -- =======================================================================
    -- B. 物理横屏显示器壳体 + 支架（232 + 36 = 268px，内屏 207px 纯净PC世界）
    -- =======================================================================
    refs.bootZoneTitleLbl = UI.Label { text = "极速网吧 · 大厅 38号机", fontSize = 13, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" }
    refs.bootPriceBigLbl = UI.Label { text = "¥4 / 小时", fontSize = 26, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.bootCardBalLbl = UI.Label { text = "上网卡余额：¥0.0", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    local lockChip = UI.Panel {
        paddingHorizontal = 12, paddingVertical = 4, borderRadius = 12,
        backgroundColor = { 24, 30, 44, 200 },
        children = {
            UI.Label { text = "计费锁屏待机 · 请在下方选区后刷卡开机", fontSize = 10, fontWeight = "bold", color = UITheme.C.textSub, whiteSpace = "nowrap" },
        },
    }
    screenBootView_ = UI.Column {
        width = "100%", height = "100%", padding = 10, gap = 6,
        justifyContent = "center", alignItems = "center",
        children = { refs.bootZoneTitleLbl, refs.bootPriceBigLbl, refs.bootCardBalLbl, lockChip },
    }

    refs.railGameBtn = UI.Panel {
        width = 48, height = 39, gap = 1, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 5, backgroundColor = { 58, 155, 245, 76 },
        children = {
            PcMiniIcon { kind = "folder", width = 16, height = 14 },
            UI.Label { text = "游戏", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
        },
        onClick = function() Audio.Play("wb_click"); subView_ = "explorer"; PcDesktopModal.Refresh() end,
    }
    refs.railQqDot = UITheme.RedDot { right = 3, top = 1, size = 9 }
    refs.railQqBtn = UI.Panel {
        width = 48, height = 39, gap = 1, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 5, overflow = "visible",
        children = {
            PcMiniIcon { kind = "qq", width = 16, height = 14 },
            UI.Label { text = "企鹅QQ", fontSize = 8.5, color = UITheme.C.white, whiteSpace = "nowrap" },
            refs.railQqDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            if actionsRef.onOpenQQ then actionsRef.onOpenQQ() else subView_ = "qq"; PcDesktopModal.Refresh() end
        end,
    }
    refs.railBrowserDot = UITheme.RedDot { right = 3, top = 1, size = 9 }
    refs.railBrowserDot:SetVisible(false)
    refs.railBrowserBtn = UI.Panel {
        width = 48, height = 39, gap = 1, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 5, backgroundColor = { 24, 52, 78, 145 }, overflow = "visible",
        children = {
            UITheme.HDImage { src = "Textures/ui_hd/icons/market.png", width = 15, height = 15 },
            UI.Label { text = "闲鱼", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" },
            refs.railBrowserDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            if actionsRef.onOpenBrowser then actionsRef.onOpenBrowser("xianyu") end
        end,
    }
    refs.railTiebaDot = UITheme.RedDot { right = 3, top = 1, size = 9 }
    refs.railTiebaDot:SetVisible(false)
    refs.railTiebaLbl = UI.Label { text = "贴吧", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.railTiebaBtn = UI.Panel {
        width = 48, height = 39, gap = 1, flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 5, backgroundColor = { 54, 42, 18, 145 }, overflow = "visible",
        children = {
            UITheme.HDImage { src = "Textures/ui_hd/icons/notice.png", width = 15, height = 15 },
            refs.railTiebaLbl,
            refs.railTiebaDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            if actionsRef.onOpenBrowser then actionsRef.onOpenBrowser("tieba") end
        end,
    }
    local desktopRail = UI.Column {
        width = 48, height = 177, flexShrink = 0, justifyContent = "space-between", alignItems = "center",
        children = { refs.railGameBtn, refs.railQqBtn, refs.railBrowserBtn, refs.railTiebaBtn },
    }

    refs.cleanTrashBtn = UITheme.Button {
        text = "桌干净", variant = "slate", width = 52, height = 17, fontSize = 8, paddingHorizontal = 2, paddingBottom = 1, flexShrink = 0,
        onClick = function() if actionsRef.onCleanTrash then actionsRef.onCleanTrash() end; PcDesktopModal.Refresh() end,
    }

    local exeRows = {}
    for rowIdx = 1, 2 do
        local rowKids = {}
        for colIdx = 1, 3 do
            local idx = (rowIdx - 1) * 3 + colIdx
            local gKey = Games.ORDER[idx]
            local iconBg = DesktopIconBg {}
            local tagIcon = UITheme.VectorIcon { kind = "flame", width = 9, height = 9, flexShrink = 0 }
            tagIcon:SetVisible(false)
            local tagL = UI.Label { text = "", fontSize = 8, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" }
            local tagBadge = UI.Panel {
                position = "absolute", left = 4, top = 4, height = 14, paddingHorizontal = 4, gap = 2,
                flexDirection = "row", justifyContent = "center", alignItems = "center", borderRadius = 3,
                backgroundColor = { 8, 12, 24, 215 },
                children = { tagIcon, tagL },
            }
            local runDot = UI.Panel {
                position = "absolute", right = 4, top = 4, height = 14, paddingHorizontal = 4,
                justifyContent = "center", alignItems = "center", borderRadius = 3,
                backgroundColor = { 16, 130, 82, 235 },
                children = { UI.Label { id = "run_lbl_" .. idx, text = "运行", fontSize = 8, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" } },
            }
            local runLbl = runDot:FindById("run_lbl_" .. idx)
            runDot:SetVisible(false)

            local cell = UI.Panel {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 71,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { iconBg, tagBadge, runDot },
                onClick = function() Audio.Play("wb_click"); selectedKey_ = gKey; PcDesktopModal.Refresh() end,
            }
            refs.gameCells[idx] = { key = gKey, panel = cell, bg = iconBg, tagIcon = tagIcon, tagL = tagL, runDot = runDot, runLbl = runLbl }
            rowKids[#rowKids + 1] = cell
        end
        exeRows[#exeRows + 1] = UI.Row { width = "100%", height = 71, gap = 4, children = rowKids }
    end

    refs.explorerWin = UI.Panel {
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 177, padding = 5, gap = 4,
        flexDirection = "column", borderRadius = 6, backgroundColor = { 12, 18, 32, 206 },
        children = {
            UI.Row {
                width = "100%", height = 18, flexShrink = 0, alignItems = "center", gap = 4,
                children = {
                    PcMiniIcon { kind = "folder", width = 12, height = 12 },
                    UI.Label { text = "此电脑 > 搬砖合集", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" },
                    refs.cleanTrashBtn,
                },
            },
            exeRows[1],
            exeRows[2],
        },
    }

    local qqLeftNodes = {}
    for _, msg in ipairs(Npcs.QQ_MESSAGES or {}) do
        local nameL = UI.Label { text = msg.sender, fontSize = 8.5, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local uDot = UI.Panel { width = 5, height = 5, borderRadius = 3, backgroundColor = UITheme.C.red }
        local rowP = UI.Panel {
            width = "100%", height = 28, paddingHorizontal = 4, justifyContent = "center", borderRadius = 4, backgroundColor = { 20, 32, 54, 180 },
            children = { UI.Row { width = "100%", alignItems = "center", gap = 3, children = { nameL, uDot } } },
            onClick = function() Audio.Play("wb_click"); selectedQqId_ = msg.id; PcDesktopModal.Refresh() end,
        }
        refs.qqRows[#refs.qqRows + 1] = { id = msg.id, panel = rowP, name = nameL, dot = uDot }
        qqLeftNodes[#qqLeftNodes + 1] = rowP
    end
    refs.qqHeaderLbl = UI.Label { text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", height = 14, whiteSpace = "nowrap", overflow = "hidden" }
    refs.qqBodyLbl = UI.Label { text = "", fontSize = 9, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.25 }
    for rIdx = 1, 2 do
        refs.qqReplyBtns[rIdx] = UITheme.Button {
            text = "", variant = "cyan", width = "100%", height = 22, fontSize = 9, paddingHorizontal = 4,
            onClick = function() if actionsRef.onReplyQq then actionsRef.onReplyQq(selectedQqId_, rIdx) end; PcDesktopModal.Refresh() end,
        }
    end
    refs.qqWin = UI.Panel {
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 177, padding = 5, gap = 4,
        flexDirection = "column", borderRadius = 6, backgroundColor = { 14, 22, 38, 226 },
        children = {
            UI.Row {
                width = "100%", height = 18, alignItems = "center", gap = 5,
                children = {
                    PcMiniIcon { kind = "qq", width = 12, height = 12 },
                    UI.Label { text = "企鹅 2014", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1 },
                    UI.Panel {
                        width = 18, height = 18, justifyContent = "center", alignItems = "center", borderRadius = 4, backgroundColor = { 30, 44, 72, 185 },
                        children = { UI.Label { text = "×", fontSize = 10.5, color = UITheme.C.text } },
                        onClick = function() Audio.Play("wb_click"); subView_ = "explorer"; PcDesktopModal.Refresh() end,
                    },
                },
            },
            UI.Row {
                width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 5,
                children = {
                    UI.Column { width = 82, height = "100%", gap = 3, children = qqLeftNodes },
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = "100%", gap = 3,
                        children = {
                            refs.qqHeaderLbl,
                            UI.Panel { flexGrow = 1, flexShrink = 1, minHeight = 0, width = "100%", padding = 5, borderRadius = 5, backgroundColor = { 16, 26, 48, 210 }, children = { refs.qqBodyLbl } },
                            UI.Column { width = "100%", height = 46, flexShrink = 0, gap = 2, children = refs.qqReplyBtns },
                        },
                    },
                },
            },
        },
    }

    screenDesktopView_ = UI.Column {
        width = "100%", height = "100%", justifyContent = "space-between",
        children = {
            UI.Row {
                width = "100%", height = 185, padding = 4, gap = 5, alignItems = "center",
                children = { desktopRail, refs.explorerWin, refs.qqWin },
            },
            WindowsTaskbarWidget { width = "100%", height = 22, flexShrink = 0, getState = stateRef, getViewMode = function() return viewMode_ end },
        },
    }

    refs.liveClientIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/game_dungeon.png", width = 14, height = 14 }
    refs.liveClientTitle = UI.Label {
        text = "《毒奶粉·搬砖记》", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.white,
        height = 15, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveClockLbl = UI.Label {
        text = "LIVE 18:31 · 60 FPS", fontSize = 9, fontWeight = "bold", color = UITheme.C.textSub,
        height = 13, whiteSpace = "nowrap",
    }
    refs.liveSeatCashLbl = UI.Label {
        text = "窗1/1", fontSize = 9, fontWeight = "bold", color = UITheme.C.green,
        height = 13, whiteSpace = "nowrap",
    }
    local winMinBtn = UI.Panel {
        width = 18, height = 16, justifyContent = "center", alignItems = "center", borderRadius = 3,
        backgroundColor = { 42, 54, 78, 175 },
        children = { UI.Label { text = "—", fontSize = 9, fontWeight = "bold", color = UITheme.C.white } },
        onClick = function() Audio.Play("wb_click"); viewMode_ = "desktop"; subView_ = "explorer"; PcDesktopModal.Refresh() end,
    }
    local winCloseBtn = UI.Panel {
        width = 18, height = 16, justifyContent = "center", alignItems = "center", borderRadius = 3,
        backgroundColor = { 178, 44, 56, 215 },
        children = { UI.Label { text = "×", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.white } },
        onClick = function()
            local s2 = stateRef and stateRef()
            local _, aIdx = s2 and Work.GetActiveWindow(s2)
            if actionsRef.onCloseWindow and aIdx then actionsRef.onCloseWindow(aIdx) end
            if not s2 or #(s2.p1.windows or {}) == 0 then viewMode_ = "desktop" end
            PcDesktopModal.Refresh()
        end,
    }
    local winTitleBar = UI.Row {
        width = "100%", height = 21, flexShrink = 0, paddingHorizontal = 6, gap = 5, alignItems = "center",
        backgroundColor = { 18, 25, 40, 248 },
        children = {
            refs.liveClientIcon,
            refs.liveClientTitle,
            UI.Panel { width = 5, height = 5, borderRadius = 2.5, backgroundColor = UITheme.C.red, flexShrink = 0 },
            refs.liveClockLbl,
            refs.liveSeatCashLbl,
            winMinBtn,
            winCloseBtn,
        },
    }
    liveCanvas_ = PcGameCanvas {
        width = "100%", height = 164, getState = stateRef, pointerEvents = "auto",
        onClick = function()
            Audio.Play("wb_click")
            PcDesktopModal.OpenMiniPlay()
        end,
    }
    screenLiveView_ = UI.Column {
        width = "100%", height = "100%",
        children = {
            winTitleBar,
            liveCanvas_,
            WindowsTaskbarWidget { width = "100%", height = 22, flexShrink = 0, getState = stateRef, getViewMode = function() return viewMode_ end },
        },
    }

    local monitorBody = UI.Panel {
        id = "pc_monitor_body", width = "94%", height = 230, flexShrink = 0,
        paddingLeft = 8, paddingRight = 8, paddingTop = 6, paddingBottom = 17,
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        onClick = function() end,
        children = {
            PhysicalMonitorFrame { getState = stateRef, getViewMode = function() return viewMode_ end },
            UI.Panel {
                width = "100%", height = "100%", overflow = "hidden",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    MonitorScreenBg { getViewMode = function() return viewMode_ end },
                    screenBootView_,
                    screenDesktopView_,
                    screenLiveView_,
                },
            },
        },
    }

    local monitorStand = PhysicalMonitorStand { width = "94%", height = 34, flexShrink = 0, getState = stateRef }

    -- =======================================================================
    -- C. 屏外温润烟灰磨砂桌面控制台（总高 218px，疏朗大字号 + 露出完整机械键盘）
    -- =======================================================================
    -- C1. 未开机控台 (consoleBootView_, height = 218)
    local zoneBtns = {}
    for idx, zKey in ipairs(Seats.ORDER or { "hall", "esports", "booth" }) do
        local stCfg = Seats.Get(zKey)
        local bg = NeutralGlassBar { radius = 9 }
        local zNameL = UI.Label { text = stCfg.name, fontSize = 12.5, fontWeight = "normal", color = UITheme.C.white, whiteSpace = "nowrap" }
        local zPriceL = UI.Label { text = "¥" .. stCfg.price .. "/h", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
        local zHintL = UI.Label { text = (zKey == "booth" and "旗舰·+心情" or (stCfg.dualAllowed and "稳帧·免清" or "老机·便宜")), fontSize = 10, fontWeight = "normal", color = UITheme.C.textSub, whiteSpace = "nowrap" }
        local cardP = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 66, padding = 4, gap = 2,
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
    refs.bootZoneDescLbl = UI.Label { text = "", fontSize = 11, fontWeight = "normal", color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
    refs.bootActionBg = GoldGlowBtnBg {}
    refs.bootActionLbl = UI.Label { text = "刷卡上机 · 开机", fontSize = 14, fontWeight = "bold", color = UITheme.C.darkText, whiteSpace = "nowrap" }
    refs.bootActionBtn = UI.Panel {
        width = "100%", height = 40, flexShrink = 0, justifyContent = "center", alignItems = "center",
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
    refs.bootGoRechargeBtn = UI.Panel {
        flexGrow = 1.35, flexBasis = 0, height = 32, justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { NeutralGlassBar { radius = 8 }, UI.Label { text = "去前台充值 ›", fontSize = 12, fontWeight = "normal", color = UITheme.C.white, whiteSpace = "nowrap" } },
        onClick = function()
            Audio.Play("wb_click")
            PcDesktopModal.Close()
            if actionsRef.onOpenReception then actionsRef.onOpenReception(2) end
        end,
    }
    local leaveBootBtn = UI.Panel {
        flexGrow = 0.9, flexBasis = 0, height = 32, justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { NeutralGlassBar { radius = 8 }, UI.Label { text = "离开机位 ›", fontSize = 12, fontWeight = "normal", color = UITheme.C.textSub, whiteSpace = "nowrap" } },
        onClick = function() Audio.Play("wb_click"); PcDesktopModal.Close() end,
    }
    consoleBootView_ = UI.Panel {
        width = "100%", height = 218, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 9,
        flexDirection = "column", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            NeutralGlassBar { radius = 12 },
            UI.Row { width = "100%", height = 66, gap = 7, flexShrink = 0, children = zoneBtns },
            refs.bootZoneDescLbl,
            refs.bootActionBtn,
            UI.Row { width = "100%", height = 32, gap = 8, flexShrink = 0, children = { refs.bootGoRechargeBtn, leaveBootBtn } },
        },
    }

    -- C2. 条 1：一体化单条多开与分类切换栏 (topStrip, height = 38)
    local topBarKids = {}
    for wIdx = 1, 4 do
        local thumbBg = ThumbTabBg {}
        local tLbl = UI.Label {
            text = "窗" .. wIdx, fontSize = 9.5, fontWeight = "normal", color = UITheme.C.white,
            width = "100%", height = 12, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        }
        local closeTiny = UI.Panel {
            position = "absolute", right = 2, top = 2, width = 12, height = 12,
            justifyContent = "center", alignItems = "center", borderRadius = 6,
            backgroundColor = { 10, 14, 24, 195 },
            children = { UI.Label { text = "×", fontSize = 8, color = UITheme.C.text } },
            onClick = function()
                if actionsRef.onCloseWindow then actionsRef.onCloseWindow(wIdx) end
                local s2 = stateRef and stateRef()
                if not s2 or #(s2.p1.windows or {}) == 0 then viewMode_ = "desktop" end
                PcDesktopModal.Refresh()
            end,
        }
        local tabCard = UI.Panel {
            flexGrow = 1.05, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 28,
            paddingHorizontal = 3, paddingBottom = 1, flexDirection = "column", justifyContent = "flex-end",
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

    topBarKids[#topBarKids + 1] = makeHairDivider(18)

    refs.addWinLbl = UI.Label { text = "+ 新建", fontSize = 12, fontWeight = "normal", color = UITheme.C.white, whiteSpace = "nowrap" }
    refs.addWinBtn = UI.Panel {
        flexGrow = 0.85, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 28,
        justifyContent = "center", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.addWinLbl },
        onClick = function()
            Audio.Play("wb_click")
            viewMode_ = "desktop"
            subView_ = "explorer"
            PcDesktopModal.Refresh()
        end,
    }
    topBarKids[#topBarKids + 1] = refs.addWinBtn

    topBarKids[#topBarKids + 1] = makeHairDivider(18)

    refs.folderTabLbl = UI.Label { text = "游戏", fontSize = 12, fontWeight = "normal", color = UITheme.C.white, whiteSpace = "nowrap" }
    refs.folderTabBtn = UI.Panel {
        flexGrow = 0.80, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 28, gap = 4,
        flexDirection = "row", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { PcMiniIcon { kind = "folder", width = 13, height = 12 }, refs.folderTabLbl },
        onClick = function()
            Audio.Play("wb_click")
            viewMode_ = "desktop"
            subView_ = "explorer"
            PcDesktopModal.Refresh()
        end,
    }
    topBarKids[#topBarKids + 1] = refs.folderTabBtn

    topBarKids[#topBarKids + 1] = makeHairDivider(18)

    refs.browserTabDot = UITheme.RedDot { right = 0, top = 2, size = 8 }
    refs.browserTabDot:SetVisible(false)
    refs.browserTabBtn = UI.Panel {
        flexGrow = 1.05, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 28, gap = 4,
        flexDirection = "row", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = {
            UITheme.HDImage { src = "Textures/ui_hd/icons/market.png", width = 13, height = 13 },
            UI.Label { text = "闲鱼贴吧", fontSize = 11.5, fontWeight = "normal", color = UITheme.C.white, whiteSpace = "nowrap" },
            refs.browserTabDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            if actionsRef.onOpenBrowser then actionsRef.onOpenBrowser("xianyu") end
        end,
    }
    topBarKids[#topBarKids + 1] = refs.browserTabBtn

    local topStrip = UI.Panel {
        width = "100%", height = 38, flexShrink = 0, paddingHorizontal = 7, gap = 4,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = {
            NeutralGlassBar { radius = 11 },
            table.unpack(topBarKids),
        },
    }

    -- C3. 中部业务区 · 桌面选游戏简洁卡 (consoleDesktopPanel_, height = 120)
    refs.deckGameTitle = UI.Label { text = "", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, height = 18, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.deckRateTag = UI.Label { text = "", fontSize = 11, fontWeight = "normal", color = UITheme.C.white, height = 16, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.deckMultiTag = UI.Label { text = "", fontSize = 10.5, fontWeight = "normal", color = UITheme.C.amber, height = 16, whiteSpace = "nowrap", flexShrink = 0 }
    refs.deckSkillLbl = UI.Label { text = "", fontSize = 11, fontWeight = "normal", color = UITheme.C.green, height = 16, whiteSpace = "nowrap", flexShrink = 0 }
    refs.featDesc = UI.Label { text = "", fontSize = 11, fontWeight = "normal", color = UITheme.C.textSub, width = "100%", height = 16, whiteSpace = "nowrap", overflow = "hidden" }

    local skillBarFill = UI.Panel { width = "10%", height = "100%", borderRadius = 3, backgroundColor = UITheme.C.gold }
    refs.skillBar = UI.Panel {
        width = 76, height = 6.5, flexShrink = 0, borderRadius = 3.2,
        backgroundColor = { 255, 255, 255, 38 }, overflow = "hidden",
        children = { skillBarFill },
    }
    refs._skillBarFill = skillBarFill
    refs.skillScalingLbl = UI.Label { text = "", fontSize = 10.5, fontWeight = "normal", color = UITheme.C.cyan, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 16, whiteSpace = "nowrap", overflow = "hidden" }

    refs.practiceBtnLbl = UI.Label { text = "练习", fontSize = 10.5, fontWeight = "normal", color = UITheme.C.white, whiteSpace = "nowrap" }
    local practiceBtnBg = NeutralGlassBar { radius = 7 }
    refs.practiceBtn = UI.Panel {
        width = 74, height = 22, flexShrink = 0, justifyContent = "center", alignItems = "center", paddingHorizontal = 5,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { practiceBtnBg, refs.practiceBtnLbl },
        onClick = function() if actionsRef.onPractice then actionsRef.onPractice(selectedKey_) end; PcDesktopModal.Refresh() end,
    }
    refs._practiceBtnBg = practiceBtnBg

    refs.raidAdLbl = UI.Label { text = "广告·爆率×2", fontSize = 10, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs._raidAdBg = NeutralGlassBar { radius = 7, warm = true }
    refs.raidAdBtn = UI.Panel {
        width = 76, height = 22, flexShrink = 0, justifyContent = "center", alignItems = "center", paddingHorizontal = 4,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs._raidAdBg, refs.raidAdLbl },
        onClick = function()
            local sNow = stateRef and stateRef()
            local ab = sNow and State.EnsureAdBuffs(sNow)
            if ab and (ab.raidDoubleRounds or 0) > 0 then
                State.Toast("爆率×2 生效中（剩" .. ab.raidDoubleRounds .. "轮）")
                return
            end
            AdService.ShowRewardAd("raid_drop_2x", "八宝粥大红爆率×2（6轮）", function()
                GameEngine.ActivateRaidDoubleAd()
                PcDesktopModal.Refresh()
                if actionsRef.onAction then actionsRef.onAction() end
            end)
        end,
    }

    refs.startBtnBg = GoldGlowBtnBg {}
    refs.startBtnIcon = UITheme.VectorIcon { kind = "play", width = 13, height = 13, flexShrink = 0 }
    refs.startBtnLbl = UI.Label { text = "启动游戏", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.darkText, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.startBtn = UI.Panel {
        width = "100%", height = 34, flexShrink = 0, flexDirection = "row", gap = 5, justifyContent = "center", alignItems = "center",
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

    consoleDesktopPanel_ = UI.Panel {
        width = "100%", height = 120, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 7,
        flexDirection = "column", justifyContent = "space-between", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            NeutralGlassBar { radius = 12 },
            UI.Row { id = "pc_deck_title_row", width = "100%", height = 18, flexShrink = 0, gap = 5, alignItems = "center", children = { refs.deckGameTitle, refs.deckRateTag, refs.deckMultiTag, refs.deckSkillLbl } },
            refs.featDesc,
            UI.Row { id = "pc_deck_skill_row", width = "100%", height = 22, flexShrink = 0, gap = 5, alignItems = "center", children = { refs.skillBar, refs.skillScalingLbl, refs.raidAdBtn, refs.practiceBtn } },
            refs.startBtn,
        },
    }

    -- C4. 中部业务区 · 「产出 + 进度条」合二为一主卡 (62px) + 去标题疏朗战绩条 (52px) = 120px
    refs.liveHeroImg = PropArtWidget { src = COIN_TEX, width = 42, height = 42, flexShrink = 0 }
    refs.liveYieldLbl = UI.Label {
        text = "+6.4万", fontSize = 20, fontWeight = "bold", color = UITheme.C.gold,
        height = 24, flexShrink = 0, whiteSpace = "nowrap",
    }
    refs.liveEstValLbl = UI.Label {
        text = "无色金币 · 估值¥9.2", fontSize = 12, fontWeight = "normal", color = UITheme.C.white,
        height = 18, flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.liveCycleBar = CycleBar { flexGrow = 1, flexBasis = 0, minWidth = 0, height = 6.5 }
    refs.liveCyclePctLbl = UI.Label {
        text = "55%", fontSize = 11.5, fontWeight = "normal", color = UITheme.C.white,
        height = 16, flexShrink = 0, whiteSpace = "nowrap",
    }
    refs.cashOutBg = GoldGlowBtnBg {}
    refs.cashOutLbl = UI.Label {
        text = "去出金 »", fontSize = 13, fontWeight = "bold", color = UITheme.C.darkText,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.cashOutBtn = UI.Panel {
        width = 78, height = 36, flexShrink = 0, justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.cashOutBg, refs.cashOutLbl },
        onClick = function()
            Audio.Play("wb_click")
            local s2 = stateRef and stateRef()
            local aw = s2 and Work.GetActiveWindow(s2)
            local actKey = (aw and aw.key) or (s2 and s2.p1 and s2.p1.activity) or selectedKey_
            local curKey = (actKey == "gold" or actKey == "raid" or actKey == "private") and actKey or nil
            if curKey then
                if actionsRef.onOpenMarket then actionsRef.onOpenMarket(curKey) end
            else
                viewMode_ = "desktop"
                subView_ = "explorer"
                PcDesktopModal.Refresh()
            end
        end,
    }
    local currencyHeroCard = UI.Panel {
        width = "100%", height = 62, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 6, gap = 8,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            NeutralGlassBar { radius = 12, warm = true },
            refs.liveHeroImg,
            UI.Column {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 46, justifyContent = "space-between",
                children = {
                    UI.Row { width = "100%", height = 24, gap = 6, alignItems = "center", children = { refs.liveYieldLbl, refs.liveEstValLbl } },
                    UI.Row { width = "100%", height = 16, gap = 7, alignItems = "center", children = { refs.liveCycleBar, refs.liveCyclePctLbl } },
                },
            },
            refs.cashOutBtn,
        },
    }

    -- 条 3：极简结构化战绩与清理条 (52px，常规字重 11px 清晰易读)
    refs.liveCleanDeskBg = NeutralGlassBar { radius = 7 }
    refs.liveCleanDeskLbl = UI.Label { text = "桌面净", fontSize = 11, fontWeight = "normal", color = UITheme.C.white, whiteSpace = "nowrap" }
    refs.liveCleanDeskBtn = UI.Panel {
        width = 54, height = 30, flexShrink = 0, justifyContent = "center", alignItems = "center", paddingHorizontal = 3,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.liveCleanDeskBg, refs.liveCleanDeskLbl },
        onClick = function()
            if actionsRef.onCleanTrash then actionsRef.onCleanTrash() end
            PcDesktopModal.Refresh()
        end,
    }

    refs.fixLagBg = NeutralGlassBar { radius = 7 }
    refs.fixLagLbl = UI.Label { text = "清内存", fontSize = 11, fontWeight = "normal", color = UITheme.C.white, whiteSpace = "nowrap" }
    refs.fixLagBtn = UI.Panel {
        width = 58, height = 30, flexShrink = 0, justifyContent = "center", alignItems = "center", paddingHorizontal = 3,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.fixLagBg, refs.fixLagLbl },
        onClick = function()
            if actionsRef.onFixHallLag then actionsRef.onFixHallLag() end
            PcDesktopModal.Refresh()
        end,
    }

    refs.liveEnvBadgeLbl = UI.Label {
        text = "高配稳帧", fontSize = 10.5, fontWeight = "normal", color = UITheme.C.cyan,
        height = 16, whiteSpace = "nowrap", flexShrink = 0,
    }

    refs.liveLogLbls[1] = UI.Label {
        text = "", fontSize = 11, fontWeight = "normal", color = UITheme.C.white, height = 16,
        width = "100%", flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.ambientChatterLbl = UI.Label {
        text = "", fontSize = 11, fontWeight = "normal", color = UITheme.C.textSub, height = 16,
        width = "100%", flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }

    refs.liveRaidAdBg = NeutralGlassBar { radius = 7, warm = true }
    refs.liveRaidAdLbl = UI.Label { text = "爆率×2", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.liveRaidAdBtn = UI.Panel {
        width = 58, height = 30, flexShrink = 0, justifyContent = "center", alignItems = "center", paddingHorizontal = 3,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.liveRaidAdBg, refs.liveRaidAdLbl },
        onClick = function()
            local sNow = stateRef and stateRef()
            local ab = sNow and State.EnsureAdBuffs(sNow)
            if ab and (ab.raidDoubleRounds or 0) > 0 then
                State.Toast("爆率×2 生效中（剩" .. ab.raidDoubleRounds .. "轮）")
                return
            end
            AdService.ShowRewardAd("raid_drop_2x", "八宝粥大红爆率×2（6轮）", function()
                GameEngine.ActivateRaidDoubleAd()
                PcDesktopModal.Refresh()
                if actionsRef.onAction then actionsRef.onAction() end
            end)
        end,
    }

    local liveLogCard = UI.Panel {
        width = "100%", height = 52, flexShrink = 0, paddingHorizontal = 10, paddingVertical = 6, gap = 7,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            NeutralGlassBar { radius = 11 },
            PcMiniIcon { kind = "log", width = 18, height = 18, flexShrink = 0 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, gap = 2, justifyContent = "center",
                children = { refs.liveLogLbls[1], refs.ambientChatterLbl },
            },
            UI.Row {
                height = 30, gap = 4, flexShrink = 0, alignItems = "center",
                children = { refs.liveRaidAdBtn, refs.liveCleanDeskBtn, refs.liveEnvBadgeLbl, refs.fixLagBtn },
            },
        },
    }

    consoleLivePanel_ = UI.Column {
        width = "100%", height = 120, flexShrink = 0, justifyContent = "space-between",
        children = { currencyHeroCard, liveLogCard },
    }

    -- C5. 条 4：统一中性磨砂底部三键 (height = 44，常规清晰字体 12.5px)
    local btnBar = UI.Panel {
        flexGrow = 1.08, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 44, paddingLeft = 44, paddingRight = 6,
        flexDirection = "row", justifyContent = "space-between", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
        children = {
            NeutralGlassBar { radius = 11 },
            PropArtWidget { src = SQ_BUST_TEX, radius = 8, position = "absolute", left = 4, top = 5, width = 34, height = 34 },
            UI.Label { text = "呼苏晚晴", fontSize = 12.5, fontWeight = "normal", color = UITheme.C.white, whiteSpace = "nowrap" },
            UI.Label { text = "›", fontSize = 13, color = UITheme.C.textSub, whiteSpace = "nowrap" },
        },
        onClick = function()
            Audio.Play("wb_click")
            PcDesktopModal.Close()
            if actionsRef.onOpenReception then actionsRef.onOpenReception(1)
            elseif actionsRef.onOpenBar then actionsRef.onOpenBar() end
        end,
    }

    refs.hideActionLbl = UI.Label {
        text = "后台挂机 ›", fontSize = 12.5, fontWeight = "normal", color = UITheme.C.white,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    local btnHide = UI.Panel {
        flexGrow = 1.05, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 44, paddingHorizontal = 6, gap = 5,
        flexDirection = "row", justifyContent = "center", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { NeutralGlassBar { radius = 11 }, PcMiniIcon { kind = "monitor", width = 12, height = 12 }, refs.hideActionLbl },
        onClick = function() Audio.Play("wb_click"); PcDesktopModal.Close() end,
    }

    refs.stopActionLbl = UI.Label {
        text = "结账下机 ›", fontSize = 12.5, fontWeight = "normal", color = UITheme.C.white,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.stopActionBtn = UI.Panel {
        flexGrow = 1.0, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 44, paddingHorizontal = 6, gap = 5,
        flexDirection = "row", justifyContent = "center", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { NeutralGlassBar { radius = 11 }, PcMiniIcon { kind = "power", width = 13, height = 13 }, refs.stopActionLbl },
        onClick = function()
            if actionsRef.onCheckoutPc then actionsRef.onCheckoutPc()
            elseif actionsRef.onStopWork then actionsRef.onStopWork() end
            viewMode_ = "boot"
            PcDesktopModal.Refresh()
        end,
    }

    local bottomRow = UI.Row {
        width = "100%", height = 44, flexShrink = 0, gap = 7, alignItems = "center", overflow = "visible",
        children = { btnBar, btnHide, refs.stopActionBtn },
    }

    consoleOnlineWrap_ = UI.Column {
        width = "100%", height = 218, flexShrink = 0, justifyContent = "space-between",
        children = { topStrip, consoleDesktopPanel_, consoleLivePanel_, bottomRow },
    }

    local deskConsole = UI.Panel {
        id = "pc_desk_console", width = "94%", height = 218, flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        onClick = function() end,
        children = { consoleBootView_, consoleOnlineWrap_ },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 74,
        zIndex = 55, backgroundColor = UITheme.C.transparent,
        flexDirection = "column", justifyContent = "flex-start", alignItems = "center",
        paddingTop = 5, gap = 0,
        onClick = function() end,
        children = {
            PcDeskBackdrop { getState = stateRef },
            topStatusBar,
            UI.Panel { width = "100%", height = 4, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent, pointerEvents = "none" },
            monitorBody,
            monitorStand,
            UI.Panel { width = "100%", height = 6, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent, pointerEvents = "none" },
            deskConsole,
            PcMiniPlayStage.Build(stateRef, function()
                PcDesktopModal.Refresh()
                if actionsRef and actionsRef.onAction then actionsRef.onAction() end
            end),
            PcLiveEventPopup.Build(stateRef, function()
                PcDesktopModal.Refresh()
                if actionsRef and actionsRef.onAction then actionsRef.onAction() end
            end),
        },
    }
    overlay_:SetVisible(false)
    setVis(screenDesktopView_, false)
    setVis(screenLiveView_, false)
    setVis(consoleOnlineWrap_, false)
    setVis(consoleLivePanel_, false)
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
    if PcMiniPlayStage.IsOpen() then PcMiniPlayStage.Close() end
    if PcLiveEventPopup.IsOpen() then PcLiveEventPopup.Close() end
    if overlay_ then overlay_:SetVisible(false) end
end

function PcDesktopModal.OpenMiniPlay(gameKey)
    local s = stateRef and stateRef()
    local actWin = s and Work.GetActiveWindow(s)
    local gk = gameKey or (actWin and actWin.key) or (s and s.p1 and s.p1.activity) or selectedKey_ or "gold"
    local okPlay, reason = MiniPlayEngine.CanPlay(s, gk)
    if not okPlay then
        State.Toast(reason or "当前暂不可进场手操")
        return false
    end
    PcMiniPlayStage.Open(gk)
    PcDesktopModal.Refresh()
    return true
end

function PcDesktopModal.HasMiniPlayOpen()
    return isOpen_ and PcMiniPlayStage.IsOpen()
end

function PcDesktopModal.CloseMiniPlay()
    PcMiniPlayStage.Close()
end

function PcDesktopModal.OpenInlineLiveEvent(ev)
    if not ev then return end
    local s = stateRef and stateRef()
    if s and s.p1 and s.p1.pcOnline and (#(s.p1.windows or {}) > 0 or s.p1.activity ~= nil) then
        viewMode_ = "live"
    end
    PcLiveEventPopup.Open(ev)
    PcDesktopModal.Refresh()
end

function PcDesktopModal.HasInlineLiveEvent()
    return isOpen_ and PcLiveEventPopup.IsOpen()
end

function PcDesktopModal.CloseInlineLiveEvent()
    PcLiveEventPopup.Close()
end

function PcDesktopModal.IsOpen()
    return isOpen_
end

function PcDesktopModal.GetMonitorTier()
    local s = stateRef and stateRef()
    return (s and s.p1 and s.p1.seat) or "hall"
end

function PcDesktopModal.GetViewMode()
    return viewMode_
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
    if isOpen_ then
        PcMiniPlayStage.Tick(dt)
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

    local seatCfg = Seats.Get(p1.seat or "hall")
    local seatName = (seatCfg and seatCfg.name) or "大厅"
    local seatNo = p1.seatNo or 38
    local sessMins = math.floor(p1.pcSessionMinutes or 0)
    local cardBal = p1.cardBalance or 0
    if p1.pcOnline then
        refs.topSeatLbl:SetText(string.format("%s·%d号 %02d:%02d", seatName, seatNo, math.floor(sessMins / 60), sessMins % 60))
    else
        refs.topSeatLbl:SetText(string.format("%s·%d号 待机", seatName, seatNo))
    end
    refs.topCardLbl:SetText(string.format("卡¥%.0f", cardBal))
    refs.topCardLbl:SetFontColor(cardBal < 4 and UITheme.C.red or UITheme.C.gold)
    refs.topCashLbl:SetText(string.format("¥%.0f", s.cash or 0))
    local enVal = floor((p1.st and p1.st.en) or 0)
    refs.topEnLbl:SetText(string.format("精%d", enVal))
    refs.topEnLbl:SetFontColor(enVal < 25 and UITheme.C.red or UITheme.C.green)

    if not p1.pcOnline then
        viewMode_ = "boot"
    elseif viewMode_ == "boot" then
        viewMode_ = hasAnyWork and "live" or "desktop"
    elseif viewMode_ == "live" and not hasAnyWork then
        viewMode_ = "desktop"
    end

    local isBoot = (viewMode_ == "boot")
    local isLive = (viewMode_ == "live")
    setVis(screenBootView_, isBoot)
    setVis(screenDesktopView_, (not isBoot) and (not isLive))
    setVis(screenLiveView_, (not isBoot) and isLive)
    setVis(consoleBootView_, isBoot)
    setVis(consoleOnlineWrap_, not isBoot)
    setVis(consoleDesktopPanel_, (not isBoot) and (not isLive))
    setVis(consoleLivePanel_, (not isBoot) and isLive)

    if isBoot then
        for _, zc in ipairs(refs.bootZoneCards) do
            local isSelZ = (zc.key == (p1.seat or "hall"))
            zc.bg:SetVisualState(isSelZ, false)
            zc.nameL:SetFontColor(isSelZ and UITheme.C.gold or UITheme.C.white)
        end
        refs.bootZoneTitleLbl:SetText(string.format("极速网吧 · %s %d号机", seatName, seatNo))
        refs.bootPriceBigLbl:SetText(string.format("¥%d / 小时", seatCfg and seatCfg.price or 4))
        refs.bootZoneDescLbl:SetText((seatCfg and seatCfg.desc) or "")
        refs.bootCardBalLbl:SetText(string.format("上网卡余额：¥%.1f（扣卡 · 现金¥%.0f留吃喝）", cardBal, s.cash or 0))
        refs.bootCardBalLbl:SetFontColor(cardBal >= 1 and UITheme.C.green or UITheme.C.red)
        local canBoot = (cardBal >= 1 or (p1.nightPass and Clock.IsOvernightWindow(s.minute)))
        refs.bootActionBg:SetDisabled(not canBoot)
        refs.bootActionLbl:SetText(canBoot and string.format("刷卡上机 · %s开机", seatName) or "上网卡余额不足，点下方充卡 ›")
        refs.bootActionLbl:SetFontColor(canBoot and UITheme.C.darkText or UITheme.C.textSub)
        return
    end

    setVis(refs.stopActionBtn, true)
    refs.stopActionLbl:SetText("结账下机 ›")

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
        else
            setVis(tab.panel, false)
        end
    end
    local maxW = Games.MAX_WINDOWS or 4
    if #wins >= maxW then
        refs.addWinLbl:SetText("已满")
        refs.addWinLbl:SetFontColor(UITheme.C.textDim)
    else
        refs.addWinLbl:SetText("+ 新建")
        refs.addWinLbl:SetFontColor(UITheme.C.white)
    end
    refs.folderTabLbl:SetFontColor((not isLive) and UITheme.C.gold or UITheme.C.white)
    if refs.browserTabDot then refs.browserTabDot:SetVisible(false) end
    if refs.railBrowserDot then refs.railBrowserDot:SetVisible(false) end
    if refs.railTiebaDot then refs.railTiebaDot:SetVisible(false) end

    if not isLive then
        setVis(refs.explorerWin, true)
        setVis(refs.qqWin, false)
        refs.railGameBtn:SetStyle({ backgroundColor = { 58, 155, 245, 76 } })
        refs.railQqBtn:SetStyle({ backgroundColor = UITheme.C.transparent })
        local hasQqAlert = (actionsRef.hasQqAlert and actionsRef.hasQqAlert()) or false
        if refs.railQqDot then refs.railQqDot:SetVisible(hasQqAlert) end

        local postLive = PrivateBoss.HasActivePost(s)
        refs.railTiebaBtn:SetStyle({ backgroundColor = postLive and { 28, 132, 168, 150 } or { 54, 42, 18, 145 } })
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
            refs.deckRateTag:SetText(string.format("%s¥%.2f · %.2fx", g.currencyShort, Market.GetPrice(s, g.currencyKey), selHeat.boomMul or 1.0))
        elseif selectedKey_ == "boost" then
            local remMin = Work.GetBoostOrderRemainingMin(s)
            if boostOrd and remMin then
                local prefix = (boostOrd.tier == "gamble") and "包赔单" or ((boostOrd.tier == "whale") and "大老板" or "限时单")
                refs.deckRateTag:SetText(string.format("%s 剩%d分", prefix, remMin))
            else
                refs.deckRateTag:SetText(string.format("今日单价 %.2fx", selHeat.boomMul or 1.0))
            end
        else
            refs.deckRateTag:SetText(string.format("今日 %.2fx · 现金", selHeat.boomMul or 1.0))
        end
        if selectedKey_ == "boost" then
            if boostOrd and boostOrd.tier == "gamble" then
                refs.deckMultiTag:SetText("输赔押金"); refs.deckMultiTag:SetFontColor(UITheme.C.red)
            elseif boostOrd and boostOrd.tier == "whale" then
                refs.deckMultiTag:SetText("大老板"); refs.deckMultiTag:SetFontColor(UITheme.C.gold)
            elseif boostOrd then
                refs.deckMultiTag:SetText("限时单"); refs.deckMultiTag:SetFontColor(UITheme.C.amber)
            else
                refs.deckMultiTag:SetText("QQ派单"); refs.deckMultiTag:SetFontColor(UITheme.C.amber)
            end
        else
            refs.deckMultiTag:SetText(g.exclusive and "独占" or (g.multiMode == "multi" and ("≤" .. (g.maxSame or 2) .. "窗") or "单开"))
            refs.deckMultiTag:SetFontColor(g.exclusive and UITheme.C.red or UITheme.C.amber)
        end

        refs.deckSkillLbl:SetText(string.format("熟%d", skVal))
        refs.featDesc:SetText(string.format("★ %s · %s", g.featureTag or g.tag or "", g.featureSummary or g.desc or ""))

        if refs._skillBarFill then
            refs._skillBarFill:SetStyle({ width = tostring(math.max(4, skVal)) .. "%" })
        end
        local ab = State.EnsureAdBuffs(s)
        local r2x = ab and (ab.raidDoubleRounds or 0) or 0
        if refs.raidAdBtn then
            setVis(refs.raidAdBtn, selectedKey_ == "raid")
            if selectedKey_ == "raid" and refs.raidAdLbl then
                refs.raidAdLbl:SetText(r2x > 0 and ("×2·剩" .. r2x .. "轮") or "广告·爆率×2")
                refs.raidAdLbl:SetFontColor(r2x > 0 and UITheme.C.cyan or UITheme.C.gold)
                if refs._raidAdBg then refs._raidAdBg:SetVisualState(false, r2x > 0) end
            end
        end
        if selectedKey_ == "boost" then
            local ord = boostOrd
            if ord then
                local winPct = floor(Work.CalcBoostWinRate(s, ord, false) * 100 + 0.5)
                refs.skillScalingLbl:SetText(string.format("押¥%d 赚¥%d · 胜%d%%", ord.deposit, ord.reward, winPct))
                refs.skillScalingLbl:SetFontColor(ord.tier == "gamble" and UITheme.C.red or UITheme.C.white)
            else
                refs.skillScalingLbl:SetText("去企鹅QQ盯飞姐派单")
                refs.skillScalingLbl:SetFontColor(UITheme.C.textSub)
            end
        else
            refs.skillScalingLbl:SetFontColor({ 205, 226, 250, 235 })
            if selectedKey_ == "raid" then
                local mulNow = 0.42 + (skVal / 100) * 1.38
                local redPct = (3.2 + skVal * 0.025) * (r2x > 0 and 2.0 or 1.0)
                refs.skillScalingLbl:SetText(string.format("倍率 %.2fx · 大红 %.1f%%", mulNow, redPct))
                if r2x > 0 then refs.skillScalingLbl:SetFontColor(UITheme.C.gold) end
            elseif selectedKey_ == "gold" then
                refs.skillScalingLbl:SetText(string.format("熟练+%d%% · 60分/轮", floor(skVal * 0.65)))
            elseif selectedKey_ == "account" then
                local accCost = Work.GetAccountBuyCost(s)
                refs.skillScalingLbl:SetText(string.format("号组 %d/2 · ¥%d · 90分", p1.accountTeams or 0, accCost))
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
            local prDis = (p1.st.en < 15 or s.cash < (pr.cost or 0))
            local costTxt = (pr.cost or 0) > 0 and ("¥" .. pr.cost) or ("+" .. (pr.skillGain or 0) .. "熟")
            refs.practiceBtnLbl:SetText("练习 " .. costTxt)
            refs.practiceBtnLbl:SetFontColor(prDis and UITheme.C.textDim or UITheme.C.white)
            if refs._practiceBtnBg then refs._practiceBtnBg:SetVisualState(false, false) end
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
            refs.startBtnIcon:SetKind((ord and ord.tier == "gamble") and "shield" or "bolt")
            refs.startBtnLbl:SetText((ord and ord.tier == "gamble") and string.format("强切接包赔 · 押¥%d", ord.deposit) or string.format("强切抢单 · 赚¥%d", (ord and ord.reward) or 68))
            refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetFontColor(UITheme.C.darkText)
        elseif not canOpen then
            refs.startBtnIcon:SetVisible(false)
            refs.startBtnLbl:SetText(blockReason or "当前无法多开")
            refs.startBtnLbl:SetFontColor(UITheme.C.textDim)
        elseif selectedKey_ == "boost" and boostOrd then
            local ord = boostOrd
            refs.startBtnIcon:SetKind(ord.tier == "gamble" and "shield" or (ord.tier == "whale" and "diamond" or "flame"))
            refs.startBtnLbl:SetText(ord.tier == "gamble" and string.format("接包赔 · 押¥%d赚¥%d", ord.deposit, ord.reward) or string.format("抢单 · 赚¥%d", ord.reward))
            refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetFontColor(UITheme.C.darkText)
        elseif selectedKey_ == "account" and Work.CountWindows(s, "account") >= (p1.accountTeams or 0) then
            refs.startBtnIcon:SetKind("play"); refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetText(string.format("买号开刷 · ¥%d", Work.GetAccountBuyCost(s)))
            refs.startBtnLbl:SetFontColor(UITheme.C.darkText)
        elseif selectedKey_ == "private" and (p1.privateInvest or 0) == 0 then
            refs.startBtnIcon:SetKind("play"); refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetText("赞助进服 · ¥800")
            refs.startBtnLbl:SetFontColor(UITheme.C.darkText)
        elseif #wins > 0 then
            refs.startBtnIcon:SetKind("play"); refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetText(string.format("新建窗%d · %s", #wins + 1, g.short))
            refs.startBtnLbl:SetFontColor(UITheme.C.darkText)
        else
            refs.startBtnIcon:SetKind("play"); refs.startBtnIcon:SetVisible(true)
            refs.startBtnLbl:SetText("启动 " .. g.short)
            refs.startBtnLbl:SetFontColor(UITheme.C.darkText)
        end
        refs.hideActionLbl:SetText(hasAnyWork and "后台挂机 ›" or "离开电脑 ›")
    else
        local actKey = (actWin and actWin.key) or p1.activity or selectedKey_
        local actG = Games.Get(actKey)
        local _, fpsTxt = Work.WindowEfficiency(s)

        refs.liveClientIcon:SetSource("Textures/" .. actG.icon, 1.0)
        refs.liveClientTitle:SetText(actG.name)

        refs.liveClockLbl:SetText(string.format("LIVE %s · %s", Clock.FormatTime(s.minute or 0), fpsTxt or "60 FPS"))
        refs.liveSeatCashLbl:SetText((#wins > 0) and string.format("窗%d/%d", actIdx or 1, #wins) or "运行中")
        refs.liveSeatCashLbl:SetFontColor(UITheme.C.green)

        local winGold = actWin and actWin.sessionGold or p1.sessionGold or 0
        local winCash = actWin and actWin.sessionCash or p1.sessionCash or 0
        if actWin then
            local _, _, ratio = Work.GetWindowProgress(actWin)
            local pct = floor(ratio * 100 + 0.5)
            refs.liveCyclePctLbl:SetText(string.format("%d%%", pct))
            refs.liveCycleBar:SetProgress(ratio, { 255, 200, 74 })
        else
            refs.liveCyclePctLbl:SetText("0%")
            refs.liveCycleBar:SetProgress(0, { 255, 200, 74 })
        end

        if actG.key == "gold" or actG.key == "raid" or actG.key == "private" then
            local cName = actG.currencyName or "游戏币"
            local cBal = Market.GetWallet(s, actG.key)
            local cPrice = Market.GetPrice(s, actG.key)
            local cVal = cBal * cPrice
            local sameCount, sameSumGold = 0, 0
            for _, w in ipairs(wins) do
                if w.key == actG.key then
                    sameCount = sameCount + 1
                    sameSumGold = sameSumGold + (w.sessionGold or 0)
                end
            end
            refs.liveHeroImg:SetSource(COIN_TEX, 1.0)
            if sameCount >= 2 then
                refs.liveYieldLbl:SetText(string.format("+%.1f万", sameSumGold))
                refs.liveEstValLbl:SetText(string.format("%d窗合计 · 估¥%.1f", sameCount, cVal))
            else
                refs.liveYieldLbl:SetText(string.format("+%.1f万", winGold))
                refs.liveEstValLbl:SetText(string.format("%s · 估¥%.1f", cName, cVal))
            end
            refs.liveYieldLbl:SetFontColor(UITheme.C.gold)
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("去出金 »")
            refs.cashOutLbl:SetFontColor(UITheme.C.darkText)
        elseif actG.key == "boost" then
            local bTier = (actWin and actWin.boostTier) or p1.boostTier or "normal"
            local bDep = (actWin and actWin.boostDeposit) or p1.boostDeposit or 35
            local bRew = (actWin and actWin.boostReward) or p1.boostReward or 68
            refs.liveHeroImg:SetSource("Textures/ui_hd/icons/cash.png", 1.0)
            refs.liveYieldLbl:SetText(string.format("+¥%d", bRew))
            refs.liveYieldLbl:SetFontColor(UITheme.C.gold)
            refs.liveEstValLbl:SetText(string.format("%s · 押¥%d", bTier == "gamble" and "包赔单" or "急单", bDep))
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("切游戏 »")
            refs.cashOutLbl:SetFontColor(UITheme.C.darkText)
        else
            refs.liveHeroImg:SetSource("Textures/ui_hd/icons/cash.png", 1.0)
            refs.liveYieldLbl:SetText(string.format("+¥%.0f", winCash))
            refs.liveYieldLbl:SetFontColor(UITheme.C.gold)
            refs.liveEstValLbl:SetText(string.format("%s · 熟%d", actG.short, floor(p1.skill[actG.key] or 5)))
            refs.cashOutBg:SetDisabled(false)
            refs.cashOutLbl:SetText("切游戏 »")
            refs.cashOutLbl:SetFontColor(UITheme.C.darkText)
        end

        local trash = p1.deskTrash or 0
        local abLive = State.EnsureAdBuffs(s)
        local r2xLive = abLive and (abLive.raidDoubleRounds or 0) or 0
        if refs.liveRaidAdBtn then
            local isRaid = (actG and actG.key == "raid")
            setVis(refs.liveRaidAdBtn, isRaid)
            if isRaid and refs.liveRaidAdLbl then
                refs.liveRaidAdLbl:SetText(r2xLive > 0 and ("×2·" .. r2xLive .. "轮") or "爆率×2")
                refs.liveRaidAdLbl:SetFontColor(r2xLive > 0 and UITheme.C.cyan or UITheme.C.gold)
                if refs.liveRaidAdBg then refs.liveRaidAdBg:SetVisualState(false, r2xLive > 0) end
            end
        end
        if refs.liveCleanDeskBg and refs.liveCleanDeskLbl then
            refs.liveCleanDeskBg:SetVisualState(false, trash > 0)
            refs.liveCleanDeskLbl:SetText(trash > 0 and ("清桌(" .. trash .. ")") or "桌面净")
            refs.liveCleanDeskLbl:SetFontColor(trash > 0 and UITheme.C.gold or UITheme.C.white)
        end

        local lagProne = (seatCfg and seatCfg.lagProne == true)
        local lag = lagProne and (p1.hallLagActive == true)
        setVis(refs.fixLagBtn, lagProne)
        setVis(refs.liveEnvBadgeLbl, not lagProne)
        if lagProne and refs.fixLagBg and refs.fixLagLbl then
            refs.fixLagBg:SetVisualState(false, lag)
            refs.fixLagLbl:SetText(lag and "卡顿清理" or "清内存")
            refs.fixLagLbl:SetFontColor(lag and { 255, 226, 175, 255 } or UITheme.C.white)
        else
            refs.liveEnvBadgeLbl:SetText("高配稳帧")
        end

        local function formatShortLog(line)
            if type(line) ~= "string" or line == "" then return "" end
            local sClean = line:gsub("（[^）]*强退作废[^）]*）", "")
            sClean = sClean:gsub("^%[邻桌%]%s*", "邻桌·")
            return UITheme.Utf8Trunc(sClean, 16)
        end
        local logs = (actWin and actWin.sessionLogs) or p1.sessionLogs or {}
        if refs.liveLogLbls[1] then
            refs.liveLogLbls[1]:SetText(logs[1] and formatShortLog(logs[1]) or "正在同步实时战况...")
        end
        if logs[2] and logs[2] ~= "" then
            refs.ambientChatterLbl:SetText(formatShortLog(logs[2]))
        else
            local chatList = Npcs.CAFE_CHATTER or {}
            local chatIdx = (floor((s.minute or 0) / 15) % max(1, #chatList)) + 1
            refs.ambientChatterLbl:SetText(formatShortLog(chatList[chatIdx] or ""))
        end
        refs.hideActionLbl:SetText("后台挂机 ›")
    end
end

return PcDesktopModal
