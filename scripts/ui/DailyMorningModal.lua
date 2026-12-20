-- ============================================================================
-- DailyMorningModal: 极速早报 · 仿真银漆刮刮卡 · 前台锦鲤摇号弹窗
--   * Tab 1「早报刮刮卡」：今日风口异象 + 估值实时播报 + 仿真银漆手动刮开 + 飞屑金币
--   * Tab 2「锦鲤摇号」：三联鎏金滚筒开奖/自选明日签，特等奖直赠 1% 网吧干股 + 滚雪球头奖基金
--   * 严格定高 492px（双分辨率 360x667 / 390x844 零裁切、零跳变、零裸线方框）
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local Audio = require("core/AudioService")
local DailyLucky = require("phase1/DailyLucky")

local DailyMorningModal = {}

local floor, min, max, sqrt, sin, cos, pi = math.floor, math.min, math.max, math.sqrt, math.sin, math.cos, math.pi

local MASK_COLS, MASK_ROWS = 36, 14
local SCRATCH_GOAL = 0.58

local TEX_FOIL   = "Textures/ui_hd/daily/scratch_foil_coat.jpg"
local TEX_PRIZE  = "Textures/ui_hd/daily/scratch_prize_bg.jpg"
local TEX_BANNER = "Textures/ui_hd/daily/news_banner_bg.jpg"
local TEX_COIN   = "Textures/ui_hd/daily/icon_coin_scratch.png"
local TEX_NEWS   = "Textures/ui_hd/daily/icon_daily_news.png"
local TEX_SHARE  = "Textures/ui_hd/daily/icon_share_cert.png"

local stateRef_ = nil
local onActionCb_ = nil
local overlay_ = nil
local isOpen_ = false
local curTab_ = 1
local animT_ = 0

-- 刮刮卡实时物理态
local coat_ = {}
local coatJitter_ = {}
local scratchRatio_ = 0
local pointerDown_ = false
local pointerX_, pointerY_ = 0, 0
local lastScratchX_, lastScratchY_ = nil, nil
local lastAudioT_ = -1
local crumbs_ = {}
local confetti_ = {}
local revealBurstT_ = 0
local lastScratchSeedDay_ = -1

-- 摇号机滚筒实时态
local pickDigits_ = { 6, 8, 8 }
local drawSpinning_ = false
local drawSpinT_ = 0
local drawSpinDone_ = false
local reelLocked_ = { false, false, false }
local reelFlashT_ = { 0, 0, 0 }
local lastReelTickVal_ = { -1, -1, -1 }
local pickSpinT_ = 0

local refs = {
    titleLbl = nil,
    valLbl = nil,
    tab1Btn = nil,
    tab2Btn = nil,
    tab1Dot = nil,
    tab2Dot = nil,
    tab1Body = nil,
    tab2Body = nil,
    trendBgImg = nil,
    trendIcon = nil,
    trendTitle = nil,
    trendDesc = nil,
    valSubLbl = nil,
    buffPills = {},
    scratchProgLbl = nil,
    scratchActionBtn = nil,
    jackpotTitle = nil,
    jackpotSub = nil,
    drawStatusLbl = nil,
    lotteryBtnL = nil,
    lotteryBtnR = nil,
}

local function rebuildCoatingMask()
    coat_ = {}
    coatJitter_ = {}
    local n = MASK_COLS * MASK_ROWS
    for i = 1, n do
        coat_[i] = 1.0
        local h1 = ((i * 73 + 19) % 97) / 97.0 - 0.5
        local h2 = ((i * 137 + 41) % 89) / 89.0 - 0.5
        local h3 = ((i * 53 + 7) % 61) / 61.0
        coatJitter_[i] = { jx = h1 * 0.42, jy = h2 * 0.42, rMul = 1.28 + h3 * 0.34 }
    end
    scratchRatio_ = 0
    crumbs_ = {}
    revealBurstT_ = 0
end

local function spawnSilverCrumbs(px, py, count, isShatter)
    for i = 1, (count or 5) do
        local ang = (i / (count or 5)) * pi * 2 + ((animT_ * 17 + i) % 1.0)
        local spd = isShatter and (65 + (i % 6) * 28) or (28 + (i % 4) * 18)
        crumbs_[#crumbs_ + 1] = {
            x = px + cos(ang) * 4,
            y = py + sin(ang) * 4,
            vx = cos(ang) * spd,
            vy = sin(ang) * spd - (isShatter and 68 or 24),
            rot = i * 0.7,
            vr = ((i % 2 == 0) and 1 or -1) * (5 + (i % 4) * 2),
            w = isShatter and (4 + (i % 3) * 2) or (3 + (i % 3)),
            h = 2 + (i % 2) * 1.5,
            bright = (i % 2 == 0),
            t = 0,
            life = isShatter and 0.75 or 0.48,
        }
    end
    while #crumbs_ > 90 do
        table.remove(crumbs_, 1)
    end
end

local function spawnConfetti(cx, cy, cnt, isGrand)
    local palette = isGrand
        and { { 255, 214, 72 }, { 255, 92, 108 }, { 255, 240, 150 }, { 92, 232, 255 } }
        or  { { 255, 208, 76 }, { 96, 224, 175 }, { 122, 212, 246 }, { 255, 164, 96 } }
    for i = 1, (cnt or 22) do
        local ang = -pi * 0.5 + ((i / (cnt or 22)) - 0.5) * pi * 1.75
        local spd = (isGrand and 140 or 95) + (i % 5) * 26
        confetti_[#confetti_ + 1] = {
            x = cx + ((i % 5) - 2) * 6,
            y = cy + ((i % 3) - 1) * 4,
            vx = cos(ang) * spd,
            vy = sin(ang) * spd - 45,
            sz = (i % 2 == 0) and 4.5 or 3.5,
            col = palette[(i % #palette) + 1],
            t = 0,
            life = isGrand and 1.15 or 0.85,
        }
    end
    while #confetti_ > 110 do
        table.remove(confetti_, 1)
    end
end

local function completeScratchReveal(cx, cy)
    local s = stateRef_ and stateRef_()
    if not s then return end
    local dl = DailyLucky.Ensure(s)
    if dl and dl.scratchClaimed then return end
    for i = 1, #coat_ do coat_[i] = 0 end
    scratchRatio_ = 1.0
    revealBurstT_ = 0.85
    spawnSilverCrumbs(cx or 160, cy or 90, 26, true)
    local ok, prize = DailyLucky.ClaimScratch(s, nil)
    if ok and prize then
        spawnConfetti(cx or 160, cy or 90, prize.tier == "grand" and 36 or 22, prize.tier == "grand")
    end
    DailyMorningModal.Refresh()
    if onActionCb_ then onActionCb_() end
end

--- 按归一化卡片坐标 (0..1, 0..1) 刮开银漆，同步支撑实时手指拖动与自动化测试
function DailyMorningModal.ScratchAt(nx, ny, normRadius)
    local s = stateRef_ and stateRef_()
    if not s then return 0 end
    local dl = DailyLucky.Ensure(s)
    if dl and dl.scratchClaimed then return 1.0 end
    if #coat_ ~= MASK_COLS * MASK_ROWS then
        rebuildCoatingMask()
    end

    local r = normRadius or 0.115
    local radSq = r * r
    local clearedSum = 0
    local total = MASK_COLS * MASK_ROWS
    for row = 0, MASK_ROWS - 1 do
        local cy = (row + 0.5) / MASK_ROWS
        local dy = cy - ny
        for col = 0, MASK_COLS - 1 do
            local cx = (col + 0.5) / MASK_COLS
            local dx = cx - nx
            -- 长宽比约 2:1，保持圆形手感半径一致
            local dSq = (dx * dx) + (dy * dy * 0.28)
            local idx = row * MASK_COLS + col + 1
            if dSq < radSq then
                local strength = max(0, 1.0 - sqrt(dSq / radSq))
                coat_[idx] = max(0, (coat_[idx] or 1.0) - strength * 1.15)
            end
            clearedSum = clearedSum + (1.0 - (coat_[idx] or 1.0))
        end
    end
    scratchRatio_ = clearedSum / total
    DailyLucky.UpdateScratchProgress(s, scratchRatio_)

    if scratchRatio_ >= SCRATCH_GOAL then
        completeScratchReveal(160, 96)
    end
    return scratchRatio_
end

function DailyMorningModal.SimulateScratchStroke(x0, y0, x1, y1, steps)
    local n = max(2, floor(steps or 8))
    pointerDown_ = true
    for i = 0, n do
        local u = i / n
        local nx = x0 + (x1 - x0) * u
        local ny = y0 + (y1 - y0) * u
        DailyMorningModal.ScratchAt(nx, ny, 0.115)
        pointerX_ = nx * 320
        pointerY_ = ny * 202
        spawnSilverCrumbs(pointerX_, pointerY_, 4, false)
    end
end

-- ============================================================================
-- 仿真刮刮卡 NanoVG 画布（真实银漆微粒纹理 + 撕裂阴影边 + 银屑 + 硬币跟随）
-- ============================================================================
local ScratchCanvas = UI.Widget:Extend("DailyScratchCanvasV1")
function ScratchCanvas:Init(props)
    props = props or {}
    props.pointerEvents = "auto"
    UI.Widget.Init(self, props)
end

local function handleScratchDrag(self, wx, wy, spawnFx)
    local s = stateRef_ and stateRef_()
    local dl = s and DailyLucky.Ensure(s)
    if not dl or dl.scratchClaimed then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 12 then return end
    local nx = max(0.02, min(0.98, (wx - l.x) / l.w))
    local ny = max(0.04, min(0.96, (wy - l.y) / l.h))
    pointerX_, pointerY_ = wx - l.x, wy - l.y

    if lastScratchX_ and lastScratchY_ then
        local ddx, ddy = nx - lastScratchX_, ny - lastScratchY_
        local dist = sqrt(ddx * ddx + ddy * ddy)
        local steps = max(1, min(6, floor(dist / 0.04) + 1))
        for st = 1, steps do
            local u = st / steps
            DailyMorningModal.ScratchAt(lastScratchX_ + ddx * u, lastScratchY_ + ddy * u, 0.115)
        end
    else
        DailyMorningModal.ScratchAt(nx, ny, 0.115)
    end
    lastScratchX_, lastScratchY_ = nx, ny

    if spawnFx then
        spawnSilverCrumbs(pointerX_, pointerY_, 4, false)
        if animT_ - lastAudioT_ >= 0.09 then
            lastAudioT_ = animT_
            Audio.Play("wb_scratch")
        end
    end
    if refs.scratchProgLbl then
        refs.scratchProgLbl:SetText(string.format("已刮 %d%%", floor(scratchRatio_ * 100 + 0.5)))
    end
end

function ScratchCanvas:OnPointerDown(event)
    pointerDown_ = true
    lastScratchX_, lastScratchY_ = nil, nil
    if event then
        handleScratchDrag(self, event.x or 0, event.y or 0, true)
    end
end

function ScratchCanvas:OnPointerMove(event)
    if not pointerDown_ or not event then return end
    handleScratchDrag(self, event.x or 0, event.y or 0, true)
end

function ScratchCanvas:OnPointerUp()
    pointerDown_ = false
    lastScratchX_, lastScratchY_ = nil, nil
end

function ScratchCanvas:OnPointerLeave()
    pointerDown_ = false
    lastScratchX_, lastScratchY_ = nil, nil
end

function ScratchCanvas:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 12 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local s = stateRef_ and stateRef_()
    local dl = s and DailyLucky.Ensure(s)
    local prize = dl and dl.scratchPrize or {
        tier = "gold", title = "每日好运卡", short = "刮开领惊喜奖励", icon = TEX_SHARE,
    }
    local claimed = dl and dl.scratchClaimed == true

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    -- 外框使用正式九宫格皮肤（零裸几何线框）
    UITheme.DrawNineSlice(nvg, "cell_sel", x, y, w, h, nil, 1.0)
    local ix, iy, iw, ih = x + 6, y + 6, w - 12, h - 12
    nvgIntersectScissor(nvg, ix, iy, iw, ih)

    -- 1. 底层印金奖券纸与奖品信息
    UITheme.DrawImageFit(nvg, TEX_PRIZE, ix, iy, iw, ih, 1.0, "cover")
    local glowPulse = 0.72 + 0.28 * sin(animT_ * 3.2)
    local gCol = (prize.tier == "grand") and { 255, 86, 98 } or { 255, 206, 72 }
    nvgBeginPath(nvg)
    nvgCircle(nvg, ix + iw * 0.5, iy + ih * 0.5, min(iw, ih) * 0.48)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, ix + iw * 0.5, iy + ih * 0.5, 6, min(iw, ih) * 0.48,
        nvgRGBA(gCol[1], gCol[2], gCol[3], floor((claimed and 95 or 60) * glowPulse)),
        nvgRGBA(gCol[1], gCol[2], gCol[3], 0)))
    nvgFill(nvg)

    local iconSz = min(56, ih * 0.34)
    UITheme.DrawImageFit(nvg, prize.icon or TEX_SHARE, ix + (iw - iconSz) * 0.5, iy + 14, iconSz, iconSz, 1.0, "contain")

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFontSize(nvg, 16)
    nvgFillColor(nvg, (prize.tier == "grand") and nvgRGBA(178, 22, 34, 255) or nvgRGBA(68, 38, 12, 255))
    nvgText(nvg, ix + iw * 0.5, iy + ih * 0.57, prize.title or "幸运好礼", nil)

    nvgFontSize(nvg, 12)
    nvgFillColor(nvg, nvgRGBA(112, 66, 22, 255))
    nvgText(nvg, ix + iw * 0.5, iy + ih * 0.74, prize.short or "全天即时生效", nil)

    if claimed then
        nvgFontSize(nvg, 11)
        nvgFillColor(nvg, nvgRGBA(24, 128, 72, 255))
        nvgText(nvg, ix + iw * 0.5, iy + ih - 14, "✓ 今日已入账", nil)
    end

    -- 2. 仿真金属铂银涂层（世界坐标纹理映射 + 有机裂边投影 + 局部全息扫光）
    if not claimed then
        local foilRec = UITheme.LoadHDImage(nvg, TEX_FOIL)
        local cellW = iw / MASK_COLS
        local cellH = ih / MASK_ROWS
        local baseR = max(cellW, cellH) * 0.62

        -- 先绘制裂口边缘的微厚度暗影（半刮边界格合批路径，制造真实锡箔涂层厚度感）
        local hasShadowEdge = false
        nvgBeginPath(nvg)
        for row = 0, MASK_ROWS - 1 do
            for col = 0, MASK_COLS - 1 do
                local idx = row * MASK_COLS + col + 1
                local v = coat_[idx] or 1.0
                if v >= 0.45 and v < 0.96 then
                    local jt = coatJitter_[idx] or { jx = 0, jy = 0, rMul = 1.3 }
                    local cx = ix + (col + 0.5 + jt.jx) * cellW
                    local cy = iy + (row + 0.5 + jt.jy) * cellH
                    local rr = baseR * jt.rMul * 1.12
                    nvgCircle(nvg, cx + 1.5, cy + 1.8, rr)
                    hasShadowEdge = true
                end
            end
        end
        if hasShadowEdge then
            nvgFillColor(nvg, nvgRGBA(24, 28, 38, 138))
            nvgFill(nvg)
        end

        -- 绘制真实铂银涂层本体（单批路径共享同一屏幕坐标系 imagePattern，消除残点且保留撕裂锯齿边）
        local foilPaint
        if foilRec and foilRec.handle and foilRec.handle > 0 then
            foilPaint = nvgImagePattern(nvg, ix, iy, iw, ih, 0, foilRec.handle, 1.0)
        end
        local hasFoilCell = false
        nvgBeginPath(nvg)
        for row = 0, MASK_ROWS - 1 do
            for col = 0, MASK_COLS - 1 do
                local idx = row * MASK_COLS + col + 1
                local v = coat_[idx] or 1.0
                if v >= 0.45 then
                    local jt = coatJitter_[idx] or { jx = 0, jy = 0, rMul = 1.3 }
                    local cx = ix + (col + 0.5 + jt.jx) * cellW
                    local cy = iy + (row + 0.5 + jt.jy) * cellH
                    local rr = baseR * jt.rMul * 1.12
                    nvgCircle(nvg, cx, cy, rr)
                    hasFoilCell = true
                end
            end
        end
        if hasFoilCell then
            if foilPaint then
                nvgFillPaint(nvg, foilPaint)
            else
                nvgFillColor(nvg, nvgRGBA(182, 190, 204, 245))
            end
            nvgFill(nvg)
        end

        -- 涂层表面斜向银光反光带（随未刮开比例柔和消退）
        if scratchRatio_ < 0.72 then
            local intactAlpha = max(0, 1.0 - scratchRatio_ * 1.4)
            local sweepU = (animT_ * 0.45) % 1.4 - 0.2
            local sx0 = ix + iw * sweepU
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, sx0 - 26, iy)
            nvgLineTo(nvg, sx0 + 26, iy)
            nvgLineTo(nvg, sx0 - 18, iy + ih)
            nvgLineTo(nvg, sx0 - 70, iy + ih)
            nvgClosePath(nvg)
            nvgFillColor(nvg, nvgRGBA(255, 255, 255, floor(46 * intactAlpha)))
            nvgFill(nvg)
        end

        -- 压印提示字样（刮到 18% 后自动隐去不遮视）
        if scratchRatio_ < 0.18 then
            local hAlpha = floor(225 * (1.0 - scratchRatio_ / 0.18))
            nvgFontFace(nvg, UITheme.fontFace or "sans")
            nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
            nvgFontSize(nvg, 13.5)
            nvgFillColor(nvg, nvgRGBA(42, 48, 60, hAlpha))
            nvgText(nvg, ix + iw * 0.5 + 1, iy + ih * 0.5 + 1, "按住滑动刮开银漆", nil)
            nvgFillColor(nvg, nvgRGBA(248, 250, 255, hAlpha))
            nvgText(nvg, ix + iw * 0.5, iy + ih * 0.5, "按住滑动刮开银漆", nil)
        end
    end

    -- 3. 银漆碎屑物理粒子与金屑彩带
    for _, cb in ipairs(crumbs_) do
        local alpha = floor(235 * (1.0 - cb.t / cb.life))
        nvgSave(nvg)
        nvgTranslate(nvg, x + cb.x, y + cb.y)
        nvgRotate(nvg, cb.rot)
        nvgBeginPath(nvg)
        nvgRect(nvg, -cb.w * 0.5, -cb.h * 0.5, cb.w, cb.h)
        nvgFillColor(nvg, cb.bright and nvgRGBA(232, 238, 248, alpha) or nvgRGBA(118, 126, 140, alpha))
        nvgFill(nvg)
        nvgRestore(nvg)
    end
    for _, cf in ipairs(confetti_) do
        local alpha = floor(245 * (1.0 - cf.t / cf.life))
        nvgBeginPath(nvg)
        nvgCircle(nvg, x + cf.x, y + cf.y, cf.sz)
        nvgFillColor(nvg, nvgRGBA(cf.col[1], cf.col[2], cf.col[3], alpha))
        nvgFill(nvg)
    end

    -- 4. 手指刮动时硬币跟随特效
    if pointerDown_ and not claimed then
        local cSz = 38
        UITheme.DrawImageFit(nvg, TEX_COIN, x + pointerX_ - cSz * 0.35, y + pointerY_ - cSz * 0.65, cSz, cSz, 0.96, "contain")
    end

    -- 5. 刮开瞬间的金光爆发闪屏
    if revealBurstT_ > 0 then
        nvgBeginPath(nvg)
        nvgRect(nvg, ix, iy, iw, ih)
        nvgFillColor(nvg, nvgRGBA(255, 232, 128, floor(150 * (revealBurstT_ / 0.85))))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

-- ============================================================================
-- 锦鲤三联鎏金摇号机画布
-- ============================================================================
local LotteryCanvas = UI.Widget:Extend("DailyLotteryCanvasV1")
function LotteryCanvas:Init(props)
    props = props or {}
    props.pointerEvents = "auto"
    UI.Widget.Init(self, props)
end

local function reelGeometry(x, y, w, h)
    local rw = min(68, floor((w - 58) / 3))
    local rh = min(84, floor(h * 0.44))
    local gap = 12
    local totW = rw * 3 + gap * 2
    local sx = x + (w - totW) * 0.5
    local ry = y + floor((h - rh) * 0.48)
    return sx, ry, rw, rh, gap
end

function LotteryCanvas:OnPointerDown(event)
    if not event then return end
    local s = stateRef_ and stateRef_()
    local dl = s and DailyLucky.Ensure(s)
    if not dl then return end
    if dl.todayDraw and not dl.todayDraw.claimed then
        if not drawSpinning_ and not drawSpinDone_ then
            DailyMorningModal.SpinDraw()
        end
        return
    end
    local nextDay = (s.day or 1) + 1
    if dl.pendingTicket and dl.pendingTicket.forDay == nextDay then
        -- 允许在明天开奖前点号微调，自动解锁重选提示
    end
    local l = self:GetAbsoluteLayout()
    if not l then return end
    local sx, ry, rw, rh, gap = reelGeometry(l.x, l.y, l.w, l.h)
    local wx, wy = event.x or 0, event.y or 0
    for i = 1, 3 do
        local rx = sx + (i - 1) * (rw + gap)
        if wx >= rx - 4 and wx <= rx + rw + 4 then
            if wy >= ry - 32 and wy <= ry + rh * 0.5 then
                pickDigits_[i] = (pickDigits_[i] + 1) % 10
                Audio.Play("wb_reel_tick")
                DailyMorningModal.Refresh()
                return
            elseif wy > ry + rh * 0.5 and wy <= ry + rh + 32 then
                pickDigits_[i] = (pickDigits_[i] + 9) % 10
                Audio.Play("wb_reel_tick")
                DailyMorningModal.Refresh()
                return
            end
        end
    end
end

function LotteryCanvas:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 12 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local s = stateRef_ and stateRef_()
    local dl = s and DailyLucky.Ensure(s)
    local draw = dl and dl.todayDraw
    local isDrawMode = (draw ~= nil and (not draw.claimed or drawSpinning_ or drawSpinDone_))

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    UITheme.DrawNineSlice(nvg, "cell", x, y, w, h, nil, 1.0)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    nvgFontSize(nvg, 12.5)
    if isDrawMode and draw then
        local myD = draw.myDigits or { 0, 0, 0 }
        nvgFillColor(nvg, nvgRGBA(255, 224, 122, 255))
        nvgText(nvg, x + w * 0.5, y + 18, string.format("我的幸运签：%d - %d - %d", myD[1], myD[2], myD[3]), nil)
    else
        local nextDay = (s and s.day or 1) + 1
        local picked = dl and dl.pendingTicket and dl.pendingTicket.forDay == nextDay
        nvgFillColor(nvg, picked and nvgRGBA(116, 226, 158, 255) or nvgRGBA(122, 212, 246, 255))
        nvgText(nvg, x + w * 0.5, y + 18, picked and "明日08:30开奖·点击▲▼可改号" or "点▲▼自选 3 位明日幸运号", nil)
    end

    local sx, ry, rw, rh, gap = reelGeometry(x, y, w, h)
    for i = 1, 3 do
        local rx = sx + (i - 1) * (rw + gap)
        local targetDigit
        local spinningNow = false
        if isDrawMode and draw then
            targetDigit = draw.drawDigits[i] or 0
            if drawSpinning_ and not reelLocked_[i] then
                spinningNow = true
            elseif not drawSpinning_ and not drawSpinDone_ then
                -- 待启动摇号时展示滚动问号态
                targetDigit = floor((animT_ * 4 + i * 3) % 10)
            end
        else
            if pickSpinT_ > 0 then
                spinningNow = true
                targetDigit = floor((pickSpinT_ * (16 + i * 4)) % 10)
            else
                targetDigit = pickDigits_[i] or 0
            end
        end

        local matched = isDrawMode and draw and (reelLocked_[i] or drawSpinDone_) and ((draw.drawDigits[i] == draw.myDigits[i]))
        UITheme.DrawNineSlice(nvg, matched and "cell_sel" or "cell", rx, ry, rw, rh, nil, 1.0)

        -- 上下挑选箭头（选号模式）
        if not isDrawMode then
            nvgFontSize(nvg, 13)
            nvgFillColor(nvg, nvgRGBA(252, 206, 86, 230))
            nvgText(nvg, rx + rw * 0.5, ry - 11, "▲", nil)
            nvgText(nvg, rx + rw * 0.5, ry + rh + 12, "▼", nil)
        end

        -- 滚筒高光与滚动数字
        nvgSave(nvg)
        nvgIntersectScissor(nvg, rx + 5, ry + 5, rw - 10, rh - 10)
        if spinningNow or (isDrawMode and not drawSpinDone_ and not drawSpinning_) then
            local phase = (animT_ * (drawSpinning_ and (15 + i * 3) or 5)) % 1.0
            local baseD = drawSpinning_ and floor((drawSpinT_ * (15 + i * 3)) % 10) or targetDigit
            nvgFontSize(nvg, 32)
            for off = -1, 1 do
                local dShow = (baseD + off + 10) % 10
                local dy = (off - phase) * 36
                nvgFillColor(nvg, nvgRGBA(255, 224, 128, (off == 0) and 235 or 110))
                nvgText(nvg, rx + rw * 0.5, ry + rh * 0.5 + dy, tostring(dShow), nil)
            end
        else
            nvgFontSize(nvg, 38)
            local flash = (reelFlashT_[i] or 0) > 0
            nvgFillColor(nvg, matched and nvgRGBA(255, 220, 72, 255)
                or (flash and nvgRGBA(255, 255, 255, 255) or nvgRGBA(246, 245, 242, 255)))
            nvgText(nvg, rx + rw * 0.5, ry + rh * 0.5 + 1, tostring(targetDigit), nil)
        end
        -- 玻璃高光与中线刻度
        nvgBeginPath(nvg)
        nvgRect(nvg, rx + 6, ry + 5, rw - 12, rh * 0.28)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 24))
        nvgFill(nvg)
        nvgRestore(nvg)
    end

    -- 底部开奖状态条
    nvgFontSize(nvg, 13)
    if isDrawMode and draw then
        if drawSpinning_ then
            nvgFillColor(nvg, nvgRGBA(122, 212, 246, 255))
            nvgText(nvg, x + w * 0.5, y + h - 22, "锦鲤滚筒飞速摇号中…", nil)
        elseif drawSpinDone_ and draw.prize then
            nvgFillColor(nvg, nvgRGBA(252, 206, 86, 255))
            nvgText(nvg, x + w * 0.5, y + h - 24, draw.prize.title .. " · " .. draw.prize.short, nil)
        else
            nvgFillColor(nvg, nvgRGBA(255, 224, 120, 255))
            nvgText(nvg, x + w * 0.5, y + h - 22, "点击下方「启动摇号」揭晓今日大奖！", nil)
        end
    else
        nvgFillColor(nvg, nvgRGBA(212, 214, 222, 245))
        nvgText(nvg, x + w * 0.5, y + h - 22, string.format("当前选号：%d - %d - %d", pickDigits_[1], pickDigits_[2], pickDigits_[3]), nil)
    end

    for _, cf in ipairs(confetti_) do
        local alpha = floor(245 * (1.0 - cf.t / cf.life))
        nvgBeginPath(nvg)
        nvgCircle(nvg, x + cf.x, y + cf.y, cf.sz)
        nvgFillColor(nvg, nvgRGBA(cf.col[1], cf.col[2], cf.col[3], alpha))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

-- ============================================================================
-- 主弹窗装配（严格定高 492px，零框中框，零长文本）
-- ============================================================================
function DailyMorningModal.Build(getStateFn, onActionFn)
    stateRef_ = getStateFn
    onActionCb_ = onActionFn
    rebuildCoatingMask()
    pcall(function()
        if cache and cache.DownloadResources then
            cache:DownloadResources({
                TEX_FOIL, TEX_PRIZE, TEX_BANNER, TEX_COIN, TEX_NEWS, TEX_SHARE,
                "Textures/ui_hd/daily/icon_lucky_ticket.png",
                "Textures/ui_hd/daily/icon_buff_luck.png",
                "Textures/ui_hd/daily/icon_buff_gold.png",
                "Textures/ui_hd/daily/icon_buff_energy.png",
                "Textures/ui_hd/daily/icon_buff_fame.png",
                "Textures/ui_hd/daily/icon_jackpot_chest.png",
            })
        end
    end)

    refs.titleLbl = UI.Label {
        text = "极速早报 · 第1天", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexShrink = 0, whiteSpace = "nowrap",
    }
    refs.valLbl = UI.Label {
        text = "估值100万", fontSize = 11, color = UITheme.C.cyan,
        flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden",
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 26, fontSize = 14, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            DailyMorningModal.Close()
        end,
    }

    local dot1 = UITheme.RedDot { right = 6, top = 4 }
    local dot2 = UITheme.RedDot { right = 6, top = 4 }
    refs.tab1Dot = dot1
    refs.tab2Dot = dot2
    refs.tab1Btn = UITheme.Button {
        text = "早报刮刮卡", variant = "gold", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            curTab_ = 1
            DailyMorningModal.Refresh()
        end,
    }
    refs.tab2Btn = UITheme.Button {
        text = "锦鲤摇号", variant = "slate", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            curTab_ = 2
            DailyMorningModal.Refresh()
        end,
    }

    -- Tab 1 组件：今日风口头版卡 + Buff 胶囊 + 仿真刮刮卡
    refs.trendBgImg = UITheme.HDImage {
        src = TEX_BANNER, position = "absolute", left = 0, top = 0, width = "100%", height = "100%", fit = "cover",
    }
    refs.trendIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/cover_gold.png", width = 52, height = 52, flexShrink = 0 }
    refs.trendTitle = UI.Label {
        text = "深渊金光日", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", height = 22, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.trendDesc = UI.Label {
        text = "今日毒奶粉产出+45%", fontSize = 12, color = UITheme.C.white,
        width = "100%", height = 18, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.valSubLbl = UI.Label {
        text = "1%老股约¥6000", fontSize = 11, color = UITheme.C.cyan,
        width = "100%", height = 17, whiteSpace = "nowrap", overflow = "hidden",
    }
    local trendBanner = UI.Panel {
        width = "100%", height = 96, paddingHorizontal = 12, paddingVertical = 8, gap = 10,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
        children = {
            UITheme.NineSlice { preset = "cell" },
            refs.trendBgImg,
            UI.Panel {
                position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
                borderWidth = 0, backgroundColor = { 10, 14, 24, 174 }, pointerEvents = "none",
            },
            refs.trendIcon,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3, justifyContent = "center",
                children = { refs.trendTitle, refs.trendDesc, refs.valSubLbl },
            },
        },
    }

    refs.buffPills = {}
    local pillNodes = {}
    for i = 1, 3 do
        local lbl = UI.Label {
            text = "待刮卡", fontSize = 10.5, color = UITheme.C.textSub,
            width = "100%", height = 16, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        }
        local box = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 26, paddingHorizontal = 4,
            justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "pill" }, lbl },
        }
        refs.buffPills[i] = { box = box, lbl = lbl }
        pillNodes[i] = box
    end
    local buffRow = UI.Row { width = "100%", height = 26, gap = 6, flexShrink = 0, children = pillNodes }

    local scratchCanvas = ScratchCanvas { width = "100%", height = 202, flexShrink = 0 }
    refs.scratchProgLbl = UI.Label {
        text = "已刮 0%", fontSize = 12, color = UITheme.C.textSub,
        flexGrow = 1, flexBasis = 0, minWidth = 0, height = 20, whiteSpace = "nowrap",
    }
    refs.scratchActionBtn = UITheme.Button {
        text = "一键全刮", variant = "gold", width = 126, height = 36, fontSize = 12.5,
        onClick = function()
            local s = stateRef_ and stateRef_()
            local dl = s and DailyLucky.Ensure(s)
            if dl and dl.scratchClaimed then
                Audio.Play("wb_click")
                curTab_ = 2
                DailyMorningModal.Refresh()
            else
                completeScratchReveal(160, 96)
            end
        end,
    }
    local tab1Bottom = UI.Row {
        width = "100%", height = 37, gap = 8, alignItems = "center", flexShrink = 0,
        children = { refs.scratchProgLbl, refs.scratchActionBtn },
    }
    refs.tab1Body = UI.Column {
        width = "100%", height = 382, gap = 7, flexShrink = 0,
        children = { trendBanner, buffRow, scratchCanvas, tab1Bottom },
    }

    -- Tab 2 组件：头奖横幅 + 三联滚筒画布 + 奖级速览 + 底栏
    refs.jackpotTitle = UI.Label {
        text = "特等奖：1%干股+¥3000", fontSize = 14.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", height = 22, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.jackpotSub = UI.Label {
        text = "每日08:30摇号 · 未中滚入头奖基金", fontSize = 11.5, color = UITheme.C.white,
        width = "100%", height = 18, whiteSpace = "nowrap", overflow = "hidden",
    }
    local jackpotBanner = UI.Panel {
        width = "100%", height = 82, paddingHorizontal = 12, paddingVertical = 8, gap = 10,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UITheme.HDImage { src = TEX_BANNER, position = "absolute", left = 0, top = 0, width = "100%", height = "100%", fit = "cover" },
            UI.Panel {
                position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
                borderWidth = 0, backgroundColor = { 10, 14, 24, 174 }, pointerEvents = "none",
            },
            UITheme.HDImage { src = TEX_SHARE, width = 52, height = 52, flexShrink = 0 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, justifyContent = "center",
                children = { refs.jackpotTitle, refs.jackpotSub },
            },
        },
    }

    local lotteryCanvas = LotteryCanvas { width = "100%", height = 216, flexShrink = 0 }

    local legendItems = { "3中:1%股", "2中:Buff+金", "1中:免网费" }
    local legendNodes = {}
    for i, txt in ipairs(legendItems) do
        legendNodes[i] = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 26, justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "pill" },
                UI.Label { text = txt, fontSize = 10.5, color = UITheme.C.gold, width = "100%", height = 16, textAlign = "center", whiteSpace = "nowrap" },
            },
        }
    end
    local legendRow = UI.Row { width = "100%", height = 26, gap = 6, flexShrink = 0, children = legendNodes }

    refs.lotteryBtnL = UITheme.Button {
        text = "手气机选", variant = "slate", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12,
        onClick = function()
            local s = stateRef_ and stateRef_()
            local dl = s and DailyLucky.Ensure(s)
            if dl and dl.todayDraw and not dl.todayDraw.claimed then
                DailyMorningModal.SpinDraw()
                return
            end
            for i = 1, 3 do pickDigits_[i] = math.random(0, 9) end
            pickSpinT_ = 0.42
            Audio.Play("wb_reel_tick")
            DailyMorningModal.Refresh()
        end,
    }
    refs.lotteryBtnR = UITheme.Button {
        text = "免费领签", variant = "gold", flexGrow = 1.25, flexBasis = 0, height = 36, fontSize = 12.5,
        onClick = function()
            local s = stateRef_ and stateRef_()
            if not s then return end
            local dl = DailyLucky.Ensure(s)
            if dl and dl.todayDraw and not dl.todayDraw.claimed then
                DailyMorningModal.SpinDraw()
                return
            end
            DailyLucky.PickTicket(s, pickDigits_, nil)
            DailyMorningModal.Refresh()
            if onActionCb_ then onActionCb_() end
        end,
    }
    local tab2Bottom = UI.Row {
        width = "100%", height = 37, gap = 8, alignItems = "center", flexShrink = 0,
        children = { refs.lotteryBtnL, refs.lotteryBtnR },
    }
    refs.tab2Body = UI.Column {
        width = "100%", height = 382, gap = 7, flexShrink = 0, visible = false,
        children = { jackpotBanner, lotteryCanvas, legendRow, tab2Bottom },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 420, height = 494, padding = 12, gap = 7,
        flexDirection = "column", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "gold" },
            UI.Row {
                width = "100%", height = 32, gap = 6, alignItems = "center", flexShrink = 0,
                children = {
                    UITheme.HDImage { src = TEX_NEWS, width = 22, height = 22, flexShrink = 0 },
                    refs.titleLbl,
                    refs.valLbl,
                    closeBtn,
                },
            },
            UI.Row {
                width = "100%", height = 34, gap = 8, flexShrink = 0,
                children = {
                    UI.Panel {
                        flexGrow = 1, flexBasis = 0, height = 34, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = { refs.tab1Btn, dot1 },
                    },
                    UI.Panel {
                        flexGrow = 1, flexBasis = 0, height = 34, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = { refs.tab2Btn, dot2 },
                    },
                },
            },
            refs.tab1Body,
            refs.tab2Body,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 66, backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        onClick = function()
            Audio.Play("wb_click")
            DailyMorningModal.Close()
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function DailyMorningModal.SpinDraw()
    local s = stateRef_ and stateRef_()
    local dl = s and DailyLucky.Ensure(s)
    if not dl or not dl.todayDraw or dl.todayDraw.claimed then return false end
    if drawSpinning_ then return false end
    drawSpinning_ = true
    drawSpinDone_ = false
    drawSpinT_ = 0
    reelLocked_ = { false, false, false }
    reelFlashT_ = { 0, 0, 0 }
    lastReelTickVal_ = { -1, -1, -1 }
    DailyMorningModal.Refresh()
    return true
end

function DailyMorningModal.Open(tabIdx)
    local s = stateRef_ and stateRef_()
    if s then
        DailyLucky.OnMorning(s, nil)
        local dl = DailyLucky.Ensure(s)
        local curDay = max(1, floor(tonumber(s.day) or 1))
        if lastScratchSeedDay_ ~= curDay then
            lastScratchSeedDay_ = curDay
            rebuildCoatingMask()
        end
        if dl and dl.pendingTicket and dl.pendingTicket.digits then
            pickDigits_ = { dl.pendingTicket.digits[1] or 6, dl.pendingTicket.digits[2] or 8, dl.pendingTicket.digits[3] or 8 }
        end
        if dl and dl.todayDraw and not dl.todayDraw.claimed and not tabIdx then
            curTab_ = 2
        elseif tabIdx then
            curTab_ = (tabIdx == 2) and 2 or 1
        else
            curTab_ = 1
        end
    else
        curTab_ = (tabIdx == 2) and 2 or 1
    end
    drawSpinning_ = false
    drawSpinDone_ = false
    drawSpinT_ = 0
    pointerDown_ = false
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    DailyMorningModal.Refresh()
    return true
end

function DailyMorningModal.Close()
    local wasOpen = isOpen_
    isOpen_ = false
    pointerDown_ = false
    drawSpinning_ = false
    if overlay_ then overlay_:SetVisible(false) end
    if wasOpen and onActionCb_ then onActionCb_() end
end

function DailyMorningModal.IsOpen()
    return isOpen_
end

function DailyMorningModal.GetVisualState()
    return {
        open = isOpen_,
        tab = curTab_,
        scratchRatio = scratchRatio_,
        drawSpinning = drawSpinning_,
        drawSpinDone = drawSpinDone_,
        pickDigits = pickDigits_,
    }
end

function DailyMorningModal.Tick(dt)
    if not isOpen_ then return end
    local step = min(0.05, max(0, dt or 0))
    animT_ = animT_ + step

    if revealBurstT_ > 0 then revealBurstT_ = max(0, revealBurstT_ - step) end
    if pickSpinT_ > 0 then pickSpinT_ = max(0, pickSpinT_ - step) end
    for i = 1, 3 do
        if (reelFlashT_[i] or 0) > 0 then reelFlashT_[i] = max(0, reelFlashT_[i] - step) end
    end

    for i = #crumbs_, 1, -1 do
        local cb = crumbs_[i]
        cb.t = cb.t + step
        if cb.t >= cb.life then
            table.remove(crumbs_, i)
        else
            cb.x = cb.x + cb.vx * step
            cb.y = cb.y + cb.vy * step
            cb.vy = cb.vy + 220 * step
            cb.rot = cb.rot + cb.vr * step
        end
    end
    for i = #confetti_, 1, -1 do
        local cf = confetti_[i]
        cf.t = cf.t + step
        if cf.t >= cf.life then
            table.remove(confetti_, i)
        else
            cf.x = cf.x + cf.vx * step
            cf.y = cf.y + cf.vy * step
            cf.vy = cf.vy + 240 * step
        end
    end

    if drawSpinning_ then
        drawSpinT_ = drawSpinT_ + step
        local s = stateRef_ and stateRef_()
        local dl = s and DailyLucky.Ensure(s)
        local draw = dl and dl.todayDraw
        if not draw then
            drawSpinning_ = false
            return
        end
        local stopTimes = { 0.85, 1.55, 2.35 }
        for i = 1, 3 do
            if not reelLocked_[i] then
                local curV = floor((drawSpinT_ * (15 + i * 3)) % 10)
                if curV ~= lastReelTickVal_[i] then
                    lastReelTickVal_[i] = curV
                    if i == 3 or (i == 2 and reelLocked_[1]) or (i == 1) then
                        Audio.Play("wb_reel_tick")
                    end
                end
                if drawSpinT_ >= stopTimes[i] then
                    reelLocked_[i] = true
                    reelFlashT_[i] = 0.45
                    Audio.Play("wb_reel_lock")
                end
            end
        end
        if reelLocked_[1] and reelLocked_[2] and reelLocked_[3] then
            drawSpinning_ = false
            drawSpinDone_ = true
            local isGrand = (draw.matches or 0) >= 3
            spawnConfetti(180, 108, isGrand and 42 or 22, isGrand)
            DailyLucky.ClaimDraw(s)
            DailyMorningModal.Refresh()
            if onActionCb_ then onActionCb_() end
        end
    end
end

function DailyMorningModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef_ and stateRef_()
    if not s then return end
    local dl = DailyLucky.Ensure(s)
    local tr = DailyLucky.GetTrend(s)
    local pd = s.pandian or {}
    local askTotal = floor(pd.askPrice or pd.negotiatedPrice or 1000000)
    local negTotal = floor(pd.negotiatedPrice or askTotal)
    local pricePer = floor(pd.pricePerShare or floor(negTotal * 0.60 / 100))
    local dayNum = max(1, floor(tonumber(s.day) or 1))

    refs.titleLbl:SetText(string.format("极速早报 · 第%d天", dayNum))
    local dPct = tonumber(pd.lastValPct) or 0
    if dPct > 0 then
        refs.valLbl:SetText(string.format("估值%.1f万 ▲+%.1f%%", askTotal / 10000, dPct))
        refs.valLbl:SetFontColor(UITheme.C.amber)
    else
        refs.valLbl:SetText(string.format("估值%.1f万", askTotal / 10000))
        refs.valLbl:SetFontColor(UITheme.C.cyan)
    end

    local tab1Dot = not dl.scratchClaimed
    local nextDay = dayNum + 1
    local tab2Dot = (dl.todayDraw and not dl.todayDraw.claimed) or (not dl.pendingTicket or (dl.pendingTicket.forDay or 0) < nextDay)
    refs.tab1Dot:SetVisible(tab1Dot)
    refs.tab2Dot:SetVisible(tab2Dot)
    refs.tab1Btn:SetVariant((curTab_ == 1) and "gold" or "slate")
    refs.tab2Btn:SetVariant((curTab_ == 2) and "gold" or "slate")
    refs.tab1Body:SetVisible(curTab_ == 1)
    refs.tab2Body:SetVisible(curTab_ == 2)

    -- Tab 1 更新
    refs.trendIcon:SetSource(tr.icon or "Textures/ui_hd/icons/cover_gold.png", 1.0)
    refs.trendTitle:SetText("今日风口：" .. (tr.name or "深渊金光日"))
    refs.trendDesc:SetText(tr.desc or tr.short or "今日搬砖加成中")
    local myPct = floor(tonumber(pd.sharePct) or 0)
    local clubHead = (s.phase == 2 and s.p2 and s.p2.expansion and s.p2.expansion.club and s.p2.expansion.club.lastHeadline) or nil
    if clubHead and (dayNum - (tonumber(clubHead.day) or 0)) <= 2 and clubHead.title then
        refs.valSubLbl:SetText("【头版】" .. tostring(clubHead.title))
        refs.valSubLbl:SetFontColor(UITheme.C.gold)
    elseif (pd.lastValDelta or 0) > 0 then
        refs.valSubLbl:SetText(string.format("1%%老股¥%d(今涨+¥%d)·已持%d%%", pricePer, pd.lastValDelta or 0, myPct))
        refs.valSubLbl:SetFontColor(UITheme.C.cyan)
    else
        if negTotal < askTotal then
            refs.valSubLbl:SetText(string.format("1%%老股¥%d·谈后%.0f万·已持%d%%", pricePer, negTotal / 10000, myPct))
        else
            refs.valSubLbl:SetText(string.format("1%%老股¥%d·已持%d%%", pricePer, myPct))
        end
        refs.valSubLbl:SetFontColor(UITheme.C.cyan)
    end

    local activeLabels = DailyLucky.GetActiveBuffLabels(s)
    for i = 1, 3 do
        local info = activeLabels[i]
        local p = refs.buffPills[i]
        if info then
            p.lbl:SetText(info.name .. "✓")
            p.lbl:SetFontColor(i == 1 and UITheme.C.gold or UITheme.C.green)
        else
            p.lbl:SetText(dl.scratchClaimed and "空位" or "待刮解锁")
            p.lbl:SetFontColor(UITheme.C.textDim)
        end
    end

    if dl.scratchClaimed then
        refs.scratchProgLbl:SetText("今日刮刮卡已领奖 ✓")
        refs.scratchProgLbl:SetFontColor(UITheme.C.green)
        refs.scratchActionBtn:SetLabel("去锦鲤摇号")
        refs.scratchActionBtn:SetVariant("cyan")
    else
        refs.scratchProgLbl:SetText(string.format("已刮 %d%%", floor(scratchRatio_ * 100 + 0.5)))
        refs.scratchProgLbl:SetFontColor(UITheme.C.textSub)
        refs.scratchActionBtn:SetLabel("一键全刮")
        refs.scratchActionBtn:SetVariant("gold")
    end

    -- Tab 2 更新
    local poolCash = floor(dl.jackpotPool or 3000)
    refs.jackpotTitle:SetText(string.format("特奖: 1%%干股 + ¥%d", poolCash))
    refs.jackpotSub:SetText("每日08:30开奖 · 未中滚入下期基金")

    if dl.todayDraw and not dl.todayDraw.claimed then
        refs.lotteryBtnL:SetVisible(false)
        refs.lotteryBtnR:SetLabel(drawSpinning_ and "摇号中…" or "启动摇号")
        refs.lotteryBtnR:SetVariant(drawSpinning_ and "slate" or "gold")
        refs.lotteryBtnR:SetBtnDisabled(drawSpinning_)
    else
        refs.lotteryBtnL:SetVisible(true)
        refs.lotteryBtnL:SetBtnDisabled(false)
        local hasPicked = dl.pendingTicket and (dl.pendingTicket.forDay == nextDay)
        refs.lotteryBtnR:SetLabel(hasPicked and "更新号码" or "免费领签")
        refs.lotteryBtnR:SetVariant("gold")
        refs.lotteryBtnR:SetBtnDisabled(false)
    end
end

return DailyMorningModal
