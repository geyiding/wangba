-- ============================================================================
-- ShortVideoView: 手机内置「短视频」沉浸式竖屏刷视频界面
--   * 全屏竖图 + Ken Burns 轻微推镜平移（类似 SleepCutsceneOverlay）
--   * 支持手指/鼠标上滑切换下一条、下滑看上一条、滚轮切换或点右侧「下条」
--   * 每天刷看不同短视频每条 +1 精力，每日上限回复 10 点精力
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local ShortVideo = require("phase1/ShortVideo")
local Audio = require("core/AudioService")

local ShortVideoView = {}

local TONE_COLORS = {
    amber  = { 244, 178, 56, 232 },
    pink   = { 236, 86, 146, 232 },
    cyan   = { 52, 188, 232, 232 },
    purple = { 164, 108, 242, 232 },
}

local function fmtCount(n)
    n = math.floor(tonumber(n) or 0)
    if n >= 10000 then
        return string.format("%.1f万", n / 10000)
    end
    return tostring(n)
end

local function clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

-- ---------------------------------------------------------------------------
-- 沉浸式竖屏播放器画布（支持拖拽上滑 / 滚轮 / Ken Burns 动态推镜）
-- ---------------------------------------------------------------------------
local ShortVideoCanvas = UI.Widget:Extend("ShortVideoCanvasV1")

function ShortVideoCanvas:Init(props)
    props = props or {}
    self._getEntry = props.getEntry
    self._getRuntime = props.getRuntime
    self._onSwipeStep = props.onSwipeStep
    props.getEntry = nil
    props.getRuntime = nil
    props.onSwipeStep = nil
    props.width = "100%"
    props.height = "100%"
    UI.Widget.Init(self, props)
    self._dragActive = false
    self._startY = 0
    self._dragY = 0
    self._wheelCd = 0
end

function ShortVideoCanvas:OnPointerDown(ev)
    UI.Widget.OnPointerDown(self, ev)
    if not ev then return end
    self._dragActive = true
    self._startY = ev.y or 0
    self._dragY = 0
    return true
end

function ShortVideoCanvas:OnPointerMove(ev)
    UI.Widget.OnPointerMove(self, ev)
    if not self._dragActive or not ev then return end
    local l = self:GetAbsoluteLayout()
    local maxDrag = l and (l.h * 0.85) or 460
    self._dragY = clamp((ev.y or self._startY) - self._startY, -maxDrag, maxDrag)
    return true
end

function ShortVideoCanvas:OnPointerUp(ev)
    UI.Widget.OnPointerUp(self, ev)
    if not self._dragActive then return end
    self._dragActive = false
    local dy = self._dragY or 0
    self._dragY = 0
    if dy <= -36 then
        if self._onSwipeStep then self._onSwipeStep(1) end
    elseif dy >= 36 then
        if self._onSwipeStep then self._onSwipeStep(-1) end
    end
    return true
end

function ShortVideoCanvas:OnPointerLeave(ev)
    UI.Widget.OnPointerLeave(self, ev)
    if self._dragActive then
        local dy = self._dragY or 0
        self._dragActive = false
        self._dragY = 0
        if dy <= -48 then
            if self._onSwipeStep then self._onSwipeStep(1) end
        elseif dy >= 48 then
            if self._onSwipeStep then self._onSwipeStep(-1) end
        end
    end
end

function ShortVideoCanvas:OnWheel(dx, dy)
    if (self._wheelCd or 0) > 0 then return true end
    if dy and math.abs(dy) >= 0.2 then
        self._wheelCd = 0.22
        if self._onSwipeStep then
            self._onSwipeStep(dy < 0 and 1 or -1)
        end
        return true
    end
end

local function drawKenBurnsFrame(nvg, entry, x, y, w, h, playT, slideOffY)
    if not entry or not entry.img then return end
    local img = UITheme.LoadHDImage(nvg, entry.img)
    if not img then
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y + slideOffY, w, h)
        nvgFillColor(nvg, nvgRGBA(16, 20, 32, 255))
        nvgFill(nvg)
        return
    end
    local kb = entry.kb or {}
    local cycle = 8.5
    local phase = (playT % (cycle * 2)) / cycle
    if phase > 1.0 then phase = 2.0 - phase end
    local smooth = phase * phase * (3 - 2 * phase)
    local z = (kb.z0 or 1.02) + ((kb.z1 or 1.11) - (kb.z0 or 1.02)) * smooth
    local px = (kb.px or 0.018) * (smooth - 0.5) * 2
    local py = (kb.py or 0.015) * (smooth - 0.5) * 2

    local scale = math.max(w / img.w, h / img.h) * z
    local dw, dh = img.w * scale, img.h * scale
    local dx = x + (w - dw) * 0.5 + w * px
    local dy = y + slideOffY + (h - dh) * 0.5 + h * py

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + slideOffY, w, h)
    nvgIntersectScissor(nvg, x, y + slideOffY, w, h)
    local pat = nvgImagePattern(nvg, dx, dy, dw, dh, 0, img.handle, 1.0)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + slideOffY, w, h)
    nvgFillPaint(nvg, pat)
    nvgFill(nvg)
    nvgRestore(nvg)
end

function ShortVideoCanvas:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 10 or l.h <= 10 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local rt = self._getRuntime and self._getRuntime() or {}
    local playT = rt.playT or 0
    local cur = self._getEntry and self._getEntry(0)
    local dragY = self._dragY or 0
    local animOff = rt.slideOffsetY or 0
    local offY = dragY + animOff * h

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, 22)
    nvgIntersectScissor(nvg, x, y, w, h)

    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(8, 10, 16, 255))
    nvgFill(nvg)

    -- 当前视频帧（带 Ken Burns 动态推镜）
    drawKenBurnsFrame(nvg, cur, x, y, w, h, playT, offY)

    -- 拖拽或滑切时同时绘制上下衔接帧
    if offY < -2 then
        local nxt = self._getEntry and self._getEntry(1)
        drawKenBurnsFrame(nvg, nxt, x, y, w, h, 0.2, offY + h)
    elseif offY > 2 then
        local prev = self._getEntry and self._getEntry(-1)
        drawKenBurnsFrame(nvg, prev, x, y, w, h, 0.2, offY - h)
    end

    -- 顶部与底部柔和渐变暗层，护住白色顶栏与文案清晰度
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, 72)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + 72,
        nvgRGBA(6, 8, 14, 178), nvgRGBA(6, 8, 14, 0)))
    nvgFill(nvg)

    local botH = 198
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - botH, w, botH)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h - botH, x, y + h,
        nvgRGBA(6, 8, 14, 0), nvgRGBA(6, 8, 14, 218)))
    nvgFill(nvg)

    -- 底部模拟视频进度条
    local prog = (playT % 8.5) / 8.5
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - 3, w, 3)
    nvgFillColor(nvg, nvgRGBA(255, 255, 255, 42))
    nvgFill(nvg)
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - 3, math.max(8, w * prog), 3)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + w, y,
        nvgRGBA(48, 224, 245, 235), nvgRGBA(255, 76, 152, 235)))
    nvgFill(nvg)

    -- 点赞心形轻闪动效
    if (rt.heartPopT or 0) > 0 then
        local p = clamp(rt.heartPopT / 0.55, 0, 1)
        local rad = 14 + (1 - p) * 26
        nvgBeginPath(nvg)
        nvgCircle(nvg, x + w * 0.5, y + h * 0.46, rad)
        nvgStrokeWidth(nvg, 2.5)
        nvgStrokeColor(nvg, nvgRGBA(255, 86, 142, math.floor(p * 210)))
        nvgStroke(nvg)
    end

    nvgRestore(nvg)
end

function ShortVideoView.Build(getStateFn, callbacks)
    callbacks = callbacks or {}
    local r = {}
    local rt = {
        playT = 0,
        slideOffsetY = 0,
        slideAnim = false,
        heartPopT = 0,
        claimedThisCard = false,
        showHotComment = false,
        gainFlashT = 0,
    }

    local function getEntry(offset)
        local s = getStateFn and getStateFn()
        if not s then return nil end
        return ShortVideo.GetEntryAt(s, offset or 0)
    end

    local function syncTexts()
        local s = getStateFn and getStateFn()
        if not s then return end
        local cur = ShortVideo.GetEntryAt(s, 0)
        local enToday, enCap = ShortVideo.GetDailyProgress(s)
        local stEn = math.floor((s.p1 and s.p1.st and s.p1.st.en) or 0)

        if rt.gainFlashT > 0 then
            r.topPillLbl:SetText(string.format("精力+1 · 今日%d/%d", enToday, enCap))
            r.topPillLbl:SetFontColor({ 126, 252, 168, 255 })
        elseif enToday >= enCap then
            r.topPillLbl:SetText(string.format("已领满 %d/%d · 精力%d", enToday, enCap, stEn))
            r.topPillLbl:SetFontColor(UITheme.C.gold)
        else
            r.topPillLbl:SetText(string.format("刷视频回精力 %d/%d", enToday, enCap))
            r.topPillLbl:SetFontColor({ 152, 236, 255, 255 })
        end

        if not cur then return end
        local liked = ShortVideo.IsLiked(s, cur.id)
        local likeDisp = (cur.baseLikes or 1000) + (liked and 1 or 0)
        r.likeBtn:SetLabel(liked and "已赞" or "点赞")
        r.likeBtn:SetVariant(liked and "gold" or "slate")
        r.likeCountLbl:SetText(fmtCount(likeDisp))
        r.cmtBtn:SetLabel(rt.showHotComment and "收起" or "热评")
        r.cmtCountLbl:SetText(fmtCount(cur.baseComments or 120))

        local col = TONE_COLORS[cur.catTone] or TONE_COLORS.cyan
        r.catPill:SetStyle({ backgroundColor = col })
        r.catLbl:SetText(cur.cat or "推荐")
        r.authorLbl:SetText(cur.author or "@热榜精选")
        r.titleLbl:SetText(cur.title or "")
        r.captionLbl:SetText(cur.caption or "")
        r.hotCommentLbl:SetText(cur.hotComment or "")
        r.hotCommentBox:SetVisible(rt.showHotComment)
        r.hotCommentBox:SetStyle({ display = rt.showHotComment and "flex" or "none" })
    end

    local function stepVideo(dir)
        local s = getStateFn and getStateFn()
        if not s then return end
        local cur = ShortVideo.GetEntryAt(s, 0)
        if cur and rt.playT >= 0.35 then
            local gained = ShortVideo.ClaimWatchEnergy(s, cur.id)
            if gained > 0 then
                rt.gainFlashT = 1.6
                if callbacks.onAction then callbacks.onAction() end
            end
        end
        ShortVideo.Advance(s, dir >= 0 and 1 or -1)
        rt.playT = 0
        rt.claimedThisCard = false
        rt.showHotComment = false
        rt.slideOffsetY = (dir >= 0) and 0.88 or -0.88
        rt.slideAnim = true
        Audio.Play("wb_click")
        syncTexts()
    end

    r.canvas = ShortVideoCanvas {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        getEntry = getEntry,
        getRuntime = function() return rt end,
        onSwipeStep = function(dir) stepVideo(dir) end,
    }

    local backBtn = UITheme.Button {
        text = "◀ 桌面", variant = "slate", width = 58, height = 26, fontSize = 10.5, paddingHorizontal = 4, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onHome then callbacks.onHome() end
        end,
    }
    r.topPillLbl = UI.Label {
        text = "刷视频回精力 0/10", fontSize = 10.5, fontWeight = "bold", color = { 152, 236, 255, 255 },
        whiteSpace = "nowrap", overflow = "hidden",
    }
    local topPill = UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, height = 26, paddingHorizontal = 8,
        borderRadius = 13, backgroundColor = { 10, 14, 24, 178 },
        justifyContent = "center", alignItems = "center", pointerEvents = "none",
        children = { r.topPillLbl },
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onClose then callbacks.onClose() end
        end,
    }
    local topBar = UI.Row {
        width = "100%", height = 30, paddingHorizontal = 6, paddingTop = 4, gap = 6,
        alignItems = "center", justifyContent = "space-between", flexShrink = 0,
        children = { backBtn, topPill, closeBtn },
    }

    r.likeBtn = UITheme.Button {
        text = "点赞", variant = "slate", width = 50, height = 28, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            local s = getStateFn and getStateFn()
            local cur = s and ShortVideo.GetEntryAt(s, 0)
            if not cur then return end
            local liked = ShortVideo.ToggleLike(s, cur.id)
            if liked then rt.heartPopT = 0.55 end
            Audio.Play("wb_click")
            syncTexts()
        end,
    }
    r.likeCountLbl = UI.Label {
        text = "1.8万", fontSize = 10, fontWeight = "bold", color = { 244, 248, 255, 235 },
        textAlign = "center", whiteSpace = "nowrap", pointerEvents = "none",
    }
    r.cmtBtn = UITheme.Button {
        text = "热评", variant = "slate", width = 50, height = 28, fontSize = 10.5, paddingHorizontal = 2,
        onClick = function()
            Audio.Play("wb_click")
            rt.showHotComment = not rt.showHotComment
            syncTexts()
        end,
    }
    r.cmtCountLbl = UI.Label {
        text = "940", fontSize = 10, fontWeight = "bold", color = { 244, 248, 255, 235 },
        textAlign = "center", whiteSpace = "nowrap", pointerEvents = "none",
    }
    local nextBtn = UITheme.Button {
        text = "下条", variant = "cyan", width = 50, height = 30, fontSize = 11, fontWeight = "bold", paddingHorizontal = 2,
        onClick = function() stepVideo(1) end,
    }
    local rightRail = UI.Column {
        position = "absolute", right = 8, bottom = 18, width = 52, gap = 4,
        alignItems = "center", justifyContent = "flex-end",
        children = {
            r.likeBtn, r.likeCountLbl,
            UI.Panel { height = 2, borderWidth = 0, backgroundColor = UITheme.C.transparent, pointerEvents = "none" },
            r.cmtBtn, r.cmtCountLbl,
            UI.Panel { height = 4, borderWidth = 0, backgroundColor = UITheme.C.transparent, pointerEvents = "none" },
            nextBtn,
        },
    }

    r.catLbl = UI.Label { text = "搞笑", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" }
    r.catPill = UI.Panel {
        height = 18, paddingHorizontal = 7, borderRadius = 9,
        backgroundColor = TONE_COLORS.amber, justifyContent = "center", alignItems = "center", flexShrink = 0,
        children = { r.catLbl },
    }
    r.authorLbl = UI.Label {
        text = "@热榜精选", fontSize = 12, fontWeight = "bold", color = { 255, 240, 186, 255 },
        flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    r.titleLbl = UI.Label {
        text = "", fontSize = 14.5, fontWeight = "bold", color = UITheme.C.white,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    r.captionLbl = UI.Label {
        text = "", fontSize = 12, color = { 232, 238, 248, 238 },
        width = "100%", whiteSpace = "normal", lineHeight = 1.28,
    }
    r.hotCommentLbl = UI.Label {
        text = "", fontSize = 11, color = { 255, 232, 168, 248 },
        width = "100%", whiteSpace = "normal", lineHeight = 1.25,
    }
    r.hotCommentBox = UI.Panel {
        width = "100%", paddingHorizontal = 8, paddingVertical = 4, borderRadius = 8,
        backgroundColor = { 12, 16, 28, 210 },
        children = { r.hotCommentLbl },
    }
    r.hotCommentBox:SetVisible(false)
    local swipeHintLbl = UI.Label {
        text = "上滑或点「下条」切换 · 每日上限+10精力",
        fontSize = 9.5, color = { 188, 204, 228, 195 }, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }

    local bottomCaption = UI.Column {
        position = "absolute", left = 10, right = 66, bottom = 14, gap = 4,
        alignItems = "flex-start", justifyContent = "flex-end", pointerEvents = "none",
        children = {
            UI.Row { width = "100%", gap = 6, alignItems = "center", children = { r.catPill, r.authorLbl } },
            r.titleLbl,
            r.captionLbl,
            r.hotCommentBox,
            swipeHintLbl,
        },
    }

    local view = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0,
        borderRadius = 22, overflow = "hidden", backgroundColor = { 8, 10, 16, 255 },
        flexDirection = "column",
        children = {
            r.canvas,
            topBar,
            bottomCaption,
            rightRail,
        },
    }

    local function onOpen()
        rt.playT = 0
        rt.slideOffsetY = 0
        rt.slideAnim = false
        rt.claimedThisCard = false
        rt.showHotComment = false
        rt.gainFlashT = 0
        local s = getStateFn and getStateFn()
        if s then ShortVideo.Ensure(s) end
        syncTexts()
    end

    local function tickLive(dt)
        local step = math.min(math.max(dt or 0, 0), 0.10)
        if r.canvas and (r.canvas._wheelCd or 0) > 0 then
            r.canvas._wheelCd = math.max(0, r.canvas._wheelCd - step)
        end
        rt.playT = rt.playT + step
        if rt.heartPopT > 0 then
            rt.heartPopT = math.max(0, rt.heartPopT - step)
        end
        if rt.gainFlashT > 0 then
            rt.gainFlashT = math.max(0, rt.gainFlashT - step)
            if rt.gainFlashT == 0 then syncTexts() end
        end
        if rt.slideAnim then
            local k = math.min(1, step * 11.5)
            rt.slideOffsetY = rt.slideOffsetY * (1 - k)
            if math.abs(rt.slideOffsetY) < 0.01 then
                rt.slideOffsetY = 0
                rt.slideAnim = false
            end
        end
        if not rt.claimedThisCard and rt.playT >= 1.5 then
            rt.claimedThisCard = true
            local s = getStateFn and getStateFn()
            local cur = s and ShortVideo.GetEntryAt(s, 0)
            if cur then
                local gained = ShortVideo.ClaimWatchEnergy(s, cur.id)
                if gained > 0 then
                    rt.gainFlashT = 1.6
                    Audio.Play("wb_click")
                    syncTexts()
                    if callbacks.onAction then callbacks.onAction() end
                end
            end
        end
    end

    return {
        view = view,
        refresh = syncTexts,
        tickLive = tickLive,
        onOpen = onOpen,
    }
end

return ShortVideoView
