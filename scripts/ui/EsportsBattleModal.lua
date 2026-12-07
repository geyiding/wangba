-- ============================================================================
-- EsportsBattleModal: 一阶段手机电竞赛事「仪式感对战演出与胜负反馈」弹窗
--   * zIndex = 74（置于 PhoneModal 之上、CornerPopup/LootDrop 之下）
--   * 100% 复用 UITheme 切角玻璃套件 + 游戏实景底图 + 双方立绘 + 实时占优拉锯条
--   * 3 阶段悬念推进（开局 -> 中盘拉锯/逆风 -> 决胜翻盘/碾压/惜败）
--   * 胜出：金色放射光芒 + 礼花粒子特效 + 显式名气提升 + 奖金反馈
--   * 落败：明确指明应提升哪款游戏熟练度与哪项技能 + 一键前往技能界面
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local Audio = require("core/AudioService")
local EsportsApp = require("phase1/EsportsApp")

local EsportsBattleModal = {}

local overlay_ = nil
local isOpen_ = false
local stateRef_ = nil
local callbacks_ = {}

local stage_ = "idle" -- "idle" | "fighting" | "result"
local plan_ = nil
local phaseIdx_ = 1
local phaseElapsed_ = 0
local totalTime_ = 0
local curAdv_ = 0.50
local targetAdv_ = 0.50
local confetti_ = {}

local ASSET_TROPHY = "Textures/ui_hd/icons/esports_trophy.png"
local ASSET_FAME   = "Textures/ui_hd/icons/stat_fm.png"
local ASSET_CASH   = "Textures/ui_hd/icons/cash.png"
local ASSET_BADGE_S = "Textures/ui_hd/icons/esports_badge_s.png"

local refs = {
    cupIcon = nil,
    titleLbl = nil,
    stateBadge = nil,
    stateBadgeLbl = nil,
    closeBtn = nil,
    arenaCanvas = nil,
    genreTagLbl = nil,
    phaseTagLbl = nil,
    myPortrait = nil,
    myNameLbl = nil,
    myStrLbl = nil,
    vsLabel = nil,
    vsSubLabel = nil,
    centerTrophy = nil,
    oppPortrait = nil,
    oppNameLbl = nil,
    oppStrLbl = nil,
    myAdvLbl = nil,
    momMidLbl = nil,
    oppAdvLbl = nil,
    momBar = nil,
    fightPanel = nil,
    stepPills = {},
    stepLabels = {},
    calloutLbl = nil,
    skipBtn = nil,
    resultPanel = nil,
    resBannerBg = nil,
    resTitleLbl = nil,
    resSubLbl = nil,
    rewardRow = nil,
    fameCard = nil,
    fameValLbl = nil,
    prizeCard = nil,
    prizeValLbl = nil,
    lossCard = nil,
    tip1Lbl = nil,
    tip2Lbl = nil,
    winBtnRow = nil,
    winConfirmBtn = nil,
    lossBtnRow = nil,
    goSkillsBtn = nil,
    lossConfirmBtn = nil,
}

local function setVis(w, vis)
    if not w then return end
    local show = not not vis
    if w.SetVisible then w:SetVisible(show) end
    if w.SetStyle then w:SetStyle({ display = show and "flex" or "none" }) end
end

local function clamp01(v)
    if v < 0 then return 0 elseif v > 1 then return 1 end
    return v
end

local function easeInOutQuad(t)
    t = clamp01(t)
    if t < 0.5 then
        return 2 * t * t
    end
    return 1 - ((-2 * t + 2) ^ 2) * 0.5
end

local function initConfetti()
    confetti_ = {}
    local cols = {
        { 252, 206, 86 },
        { 122, 212, 246 },
        { 116, 226, 158 },
        { 255, 138, 128 },
        { 255, 244, 198 },
    }
    for i = 1, 28 do
        local c = cols[((i - 1) % #cols) + 1]
        confetti_[i] = {
            x = (i * 0.037) % 1.0,
            y = ((i * 0.13) % 0.6) - 0.15,
            vx = ((i % 2 == 0) and 1 or -1) * (0.04 + (i % 5) * 0.015),
            vy = 0.24 + (i % 4) * 0.07,
            size = 3 + (i % 4),
            phase = i * 0.65,
            col = c,
        }
    end
end

-- ---------------------------------------------------------------------------
-- NanoVG 对战舞台（游戏实景底图 + 能量波对撞 + 胜利星芒礼花）
-- ---------------------------------------------------------------------------
local EsportsBattleArena = UI.Widget:Extend("EsportsBattleArena")

function EsportsBattleArena:Init(props)
    props = props or {}
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
end

function EsportsBattleArena:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = 10
    local gid = (plan_ and plan_.gameId) or "gold"
    local meta = EsportsApp.GAME_BATTLE_META[gid] or EsportsApp.GAME_BATTLE_META.gold
    local tCol = meta.themeCol or { 250, 196, 76 }

    nvgSave(nvg)
    -- 1. 圆角底图 + 压暗渐变遮罩
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(12, 16, 28, 248))
    nvgFill(nvg)

    local bgSrc = UITheme.ResolvePath(meta.bg)
    if bgSrc ~= "" then
        UITheme.DrawImageRounded(nvg, bgSrc, x, y, w, h, r, 0.88, "cover")
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + h,
        nvgRGBA(10, 14, 26, 138), nvgRGBA(8, 12, 22, 206)))
    nvgFill(nvg)

    -- 2. 战斗态光束交锋特效
    local cy = y + h * 0.50
    local lx = x + w * 0.21
    local rx = x + w * 0.79
    local clashX = x + w * (0.28 + 0.44 * curAdv_)
    local pulse = 0.65 + 0.35 * math.sin(totalTime_ * 12)

    if stage_ == "fighting" then
        -- 我方金青光束
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, lx, cy - 3)
        nvgLineTo(nvg, clashX, cy)
        nvgLineTo(nvg, lx, cy + 3)
        nvgClosePath(nvg)
        nvgFillColor(nvg, nvgRGBA(tCol[1], tCol[2], tCol[3], math.floor(170 * pulse)))
        nvgFill(nvg)

        -- 对手绯红光束
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, rx, cy - 3)
        nvgLineTo(nvg, clashX, cy)
        nvgLineTo(nvg, rx, cy + 3)
        nvgClosePath(nvg)
        nvgFillColor(nvg, nvgRGBA(246, 92, 108, math.floor(165 * pulse)))
        nvgFill(nvg)

        -- 交锋能量核（柔和光晕不压过 VS 文字）
        local orbR = 11 + 4 * math.sin(totalTime_ * 15)
        nvgBeginPath(nvg)
        nvgCircle(nvg, clashX, cy, orbR * 2.0)
        nvgFillColor(nvg, nvgRGBA(255, 224, 128, math.floor(48 * pulse)))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, clashX, cy, orbR * 0.52)
        nvgFillColor(nvg, nvgRGBA(255, 246, 200, 120))
        nvgFill(nvg)

        -- 6道放射火花
        for k = 1, 6 do
            local ang = totalTime_ * 6.5 + k * 1.047
            local d1 = orbR * 0.9
            local d2 = orbR * (1.9 + 0.5 * math.sin(totalTime_ * 18 + k))
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, clashX + math.cos(ang) * d1, cy + math.sin(ang) * d1)
            nvgLineTo(nvg, clashX + math.cos(ang) * d2, cy + math.sin(ang) * d2)
            nvgStrokeWidth(nvg, 1.6)
            nvgStrokeColor(nvg, nvgRGBA(255, 232, 146, 175))
            nvgStroke(nvg)
        end
    elseif stage_ == "result" and plan_ and plan_.won then
        -- 胜利：金色旋转星芒 + 彩色礼花飘洒
        local centerX, centerY = x + w * 0.5, y + h * 0.48
        nvgBeginPath(nvg)
        nvgCircle(nvg, centerX, centerY, 58)
        nvgFillColor(nvg, nvgRGBA(252, 206, 86, 54))
        nvgFill(nvg)

        for ray = 1, 10 do
            local ang = totalTime_ * 0.7 + ray * (math.pi * 2 / 10)
            local span = 0.11
            local rOut = 88
            nvgBeginPath(nvg)
            nvgMoveTo(nvg, centerX, centerY)
            nvgLineTo(nvg, centerX + math.cos(ang - span) * rOut, centerY + math.sin(ang - span) * rOut)
            nvgLineTo(nvg, centerX + math.cos(ang + span) * rOut, centerY + math.sin(ang + span) * rOut)
            nvgClosePath(nvg)
            nvgFillColor(nvg, nvgRGBA(255, 222, 118, 42))
            nvgFill(nvg)
        end

        for _, p in ipairs(confetti_) do
            local px = x + ((p.x + p.vx * totalTime_) % 1.0) * w
            local py = y + ((p.y + p.vy * totalTime_) % 1.0) * h
            local rot = p.phase + totalTime_ * 4
            local sw = p.size * (0.5 + 0.5 * math.abs(math.cos(rot)))
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, px, py, sw, p.size * 1.4, 1)
            nvgFillColor(nvg, nvgRGBA(p.col[1], p.col[2], p.col[3], 225))
            nvgFill(nvg)
        end
    elseif stage_ == "result" and plan_ and not plan_.won then
        -- 败北：冷静暗蓝氛围压暗
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x, y, w, h, r)
        nvgFillColor(nvg, nvgRGBA(16, 26, 48, 86))
        nvgFill(nvg)
    end

    -- 3. 干净科技边线（内层高光线，不叠 NineSlice）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.2)
    local bCol = (stage_ == "result" and plan_ and plan_.won) and { 252, 206, 86, 210 } or { 122, 212, 246, 120 }
    nvgStrokeColor(nvg, nvgRGBA(bCol[1], bCol[2], bCol[3], bCol[4]))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- NanoVG 圆角选手立绘（含占优发光 / 受压微暗提示）
-- ---------------------------------------------------------------------------
local ArenaFighterPortrait = UI.Widget:Extend("ArenaFighterPortrait")

function ArenaFighterPortrait:Init(props)
    props = props or {}
    local side = props.side or "left"
    props.side = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self._side = side
    self._src = UITheme.ResolvePath("Textures/ui_hd/portraits/avatar_p1.png")
end

function ArenaFighterPortrait:SetSource(src)
    self._src = UITheme.ResolvePath(src or "")
end

function ArenaFighterPortrait:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    local isLeft = (self._side == "left")
    local leading = (isLeft and curAdv_ >= 0.52) or ((not isLeft) and curAdv_ <= 0.48)
    if stage_ == "result" and plan_ then
        leading = (isLeft and plan_.won) or ((not isLeft) and (not plan_.won))
    end
    local dx = 0
    if stage_ == "fighting" then
        dx = isLeft and (leading and 2 or -1.5 * math.sin(totalTime_ * 24)) or (leading and -2 or 1.5 * math.sin(totalTime_ * 24))
    end

    local x, y, w, h = l.x + dx, l.y, l.w, l.h
    local r = 9
    nvgSave(nvg)
    if leading then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x - 3, y - 3, w + 6, h + 6, r + 2)
        nvgFillColor(nvg, isLeft and nvgRGBA(252, 206, 86, 68) or nvgRGBA(246, 102, 118, 62))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(16, 22, 34, 240))
    nvgFill(nvg)
    if self._src ~= "" then
        UITheme.DrawImageRounded(nvg, self._src, x, y, w, h, r, leading and 1.0 or 0.78, "cover")
    end
    local ringCol = isLeft and { 252, 206, 86, leading and 240 or 120 } or { 246, 104, 118, leading and 240 or 120 }
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, leading and 2.0 or 1.2)
    nvgStrokeColor(nvg, nvgRGBA(ringCol[1], ringCol[2], ringCol[3], ringCol[4]))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- NanoVG 态势优势拉锯条（清晰直观呈现当前谁占优）
-- ---------------------------------------------------------------------------
local EsportsMomentumBar = UI.Widget:Extend("EsportsMomentumBar")

function EsportsMomentumBar:Init(props)
    props = props or {}
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
end

function EsportsMomentumBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 6 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = h * 0.5
    local adv = clamp01(curAdv_)
    local splitX = x + w * adv

    nvgSave(nvg)
    -- 底槽
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(14, 18, 30, 235))
    nvgFill(nvg)

    -- 左侧：我方优势段（金青渐变）
    local leftW = math.max(r * 1.4, w * adv)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 1, y + 1, math.min(w - 2, leftW), h - 2, r - 1)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, splitX, y,
        nvgRGBA(68, 188, 242, 245), nvgRGBA(252, 206, 86, 250)))
    nvgFill(nvg)

    -- 右侧：对手压制段（紫红渐变）
    local rightW = math.max(0, (x + w - 1) - splitX)
    if rightW > 4 then
        nvgBeginPath(nvg)
        nvgRoundedRectVarying(nvg, splitX, y + 1, rightW, h - 2, 0, r - 1, r - 1, 0)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, splitX, y, x + w, y,
            nvgRGBA(246, 98, 114, 248), nvgRGBA(168, 42, 72, 245)))
        nvgFill(nvg)
    end

    -- 中央亮白发光分割针
    local nx = math.max(x + 6, math.min(x + w - 6, splitX))
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, nx - 2, y - 2, 4, h + 4, 2)
    nvgFillColor(nvg, nvgRGBA(255, 250, 224, 245))
    nvgFill(nvg)

    -- 顶部光泽线 + 外边框
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 72))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- 视图同步
-- ---------------------------------------------------------------------------
local function syncMomentumLabels()
    local myPct = math.floor(curAdv_ * 100 + 0.5)
    local oppPct = 100 - myPct
    if refs.myAdvLbl then
        refs.myAdvLbl:SetText(string.format("我方 %d%%", myPct))
        refs.myAdvLbl:SetFontColor(myPct >= 52 and UITheme.C.gold or UITheme.C.cyan)
    end
    if refs.oppAdvLbl then
        refs.oppAdvLbl:SetText(string.format("对手 %d%%", oppPct))
    end
    if refs.momMidLbl then
        if stage_ == "result" and plan_ then
            refs.momMidLbl:SetText(plan_.won and "我方胜出" or "对手胜出")
            refs.momMidLbl:SetFontColor(plan_.won and UITheme.C.gold or UITheme.C.red)
        elseif myPct >= 56 then
            refs.momMidLbl:SetText("我方占优")
            refs.momMidLbl:SetFontColor(UITheme.C.gold)
        elseif myPct <= 44 then
            refs.momMidLbl:SetText("对手压制")
            refs.momMidLbl:SetFontColor(UITheme.C.red)
        else
            refs.momMidLbl:SetText("势均力敌")
            refs.momMidLbl:SetFontColor(UITheme.C.textSub)
        end
    end
end

local function refreshUI()
    if not overlay_ or not plan_ then return end
    local cup = plan_.cup or EsportsApp.GetCup(plan_.gameId)
    local meta = EsportsApp.GAME_BATTLE_META[plan_.gameId] or EsportsApp.GAME_BATTLE_META.gold
    local myEntry = plan_.myEntry or {}
    local oppEntry = plan_.oppEntry or {}

    if refs.cupIcon then refs.cupIcon:SetSource(cup.icon) end
    if refs.titleLbl then
        refs.titleLbl:SetText(string.format("%s · %s", cup.name or "赛事", plan_.roundName or "淘汰赛"))
    end
    if refs.genreTagLbl then refs.genreTagLbl:SetText(meta.genreTag or "电竞对抗") end

    if refs.myPortrait then refs.myPortrait:SetSource(myEntry.portrait or "Textures/ui_hd/portraits/avatar_p1.png") end
    if refs.myNameLbl then refs.myNameLbl:SetText("我") end
    if refs.myStrLbl then refs.myStrLbl:SetText(string.format("战力 %d", math.floor(myEntry.strength or 20))) end

    if refs.oppPortrait then refs.oppPortrait:SetSource(oppEntry.portrait or "Textures/ui_hd/portraits/boss_01.png") end
    if refs.oppNameLbl then
        local oname = oppEntry.name or "对手"
        refs.oppNameLbl:SetText(oname)
    end
    if refs.oppStrLbl then
        refs.oppStrLbl:SetText(string.format("%s · 战力 %d", oppEntry.rank or "B", math.floor(oppEntry.strength or 30)))
    end

    syncMomentumLabels()

    if stage_ == "fighting" then
        setVis(refs.fightPanel, true)
        setVis(refs.resultPanel, false)
        setVis(refs.vsLabel, true)
        setVis(refs.vsSubLabel, true)
        setVis(refs.centerTrophy, false)

        if refs.stateBadge then refs.stateBadge:SetStyle({ backgroundColor = { 168, 42, 48, 235 } }) end
        if refs.stateBadgeLbl then
            refs.stateBadgeLbl:SetText("激战中")
            refs.stateBadgeLbl:SetFontColor(UITheme.C.white)
        end

        local ph = (plan_.phases and plan_.phases[phaseIdx_]) or {}
        if refs.phaseTagLbl then
            refs.phaseTagLbl:SetText(string.format("第%d/3阶段 · %s", phaseIdx_, ph.statusTag or "交锋"))
            refs.phaseTagLbl:SetFontColor(ph.isClimax and UITheme.C.gold or UITheme.C.cyan)
        end
        if refs.vsSubLabel then
            refs.vsSubLabel:SetText(ph.statusTag or "激战")
            refs.vsSubLabel:SetFontColor(ph.isClimax and UITheme.C.gold or UITheme.C.text)
        end
        if refs.calloutLbl then
            refs.calloutLbl:SetText(ph.callout or "双方火力全开对拼！")
        end

        for i = 1, 3 do
            local pill = refs.stepPills[i]
            local lbl = refs.stepLabels[i]
            if pill and lbl then
                if i < phaseIdx_ then
                    pill:SetStyle({ backgroundColor = { 34, 112, 148, 220 } })
                    lbl:SetFontColor(UITheme.C.cyan)
                elseif i == phaseIdx_ then
                    pill:SetStyle({ backgroundColor = { 188, 128, 22, 235 } })
                    lbl:SetFontColor(UITheme.C.white)
                else
                    pill:SetStyle({ backgroundColor = { 44, 52, 70, 200 } })
                    lbl:SetFontColor(UITheme.C.textDim)
                end
            end
        end
    else
        -- stage_ == "result"
        setVis(refs.fightPanel, false)
        setVis(refs.resultPanel, true)
        setVis(refs.vsLabel, false)
        setVis(refs.vsSubLabel, true)
        setVis(refs.centerTrophy, true)

        local won = (plan_.won == true)
        if refs.centerTrophy then
            refs.centerTrophy:SetSource(won and ASSET_TROPHY or ASSET_BADGE_S)
        end
        if refs.vsSubLabel then
            refs.vsSubLabel:SetText(won and (plan_.placement or "胜出") or (plan_.placement or "惜败"))
            refs.vsSubLabel:SetFontColor(won and UITheme.C.gold or UITheme.C.textSub)
        end
        if refs.phaseTagLbl then
            refs.phaseTagLbl:SetText(won and "胜利结算" or "赛后复盘")
            refs.phaseTagLbl:SetFontColor(won and UITheme.C.gold or UITheme.C.cyan)
        end
        if refs.stateBadge then
            refs.stateBadge:SetStyle({
                backgroundColor = won and { 176, 118, 22, 240 } or { 54, 72, 102, 235 },
            })
        end
        if refs.stateBadgeLbl then
            refs.stateBadgeLbl:SetText(won and "大捷" or "惜败")
            refs.stateBadgeLbl:SetFontColor(won and UITheme.C.white or UITheme.C.cyan)
        end

        if refs.resBannerBg then
            refs.resBannerBg:SetPreset(won and "cell_sel" or "cell")
        end
        if refs.resTitleLbl then
            if won then
                local head = (plan_.round == 3) and "总决赛夺冠！恭喜登顶！" or string.format("战局胜出 · %s！", plan_.placement or "晋级")
                refs.resTitleLbl:SetText(head)
                refs.resTitleLbl:SetFontColor(UITheme.C.gold)
            else
                refs.resTitleLbl:SetText(string.format("%s · 不敌【%s】", plan_.placement or "止步", oppEntry.name or "对手"))
                refs.resTitleLbl:SetFontColor(UITheme.C.white)
            end
        end
        if refs.resSubLbl then
            refs.resSubLbl:SetText(string.format("综合表现 %.1f : %.1f", plan_.myScore or 0, plan_.oppScore or 0))
        end

        local fameGain = plan_.fameGain or 0
        local prizeGain = plan_.prizeGain or 0
        setVis(refs.rewardRow, fameGain > 0 or prizeGain > 0)
        setVis(refs.fameCard, fameGain > 0)
        setVis(refs.prizeCard, prizeGain > 0)

        if fameGain > 0 and refs.fameValLbl then
            refs.fameValLbl:SetText(string.format("名气 +%d (%d->%d)", fameGain, plan_.fameBefore or 0, plan_.fameAfter or 0))
        end
        if prizeGain > 0 and refs.prizeValLbl then
            refs.prizeValLbl:SetText(string.format("+¥%d", math.floor(prizeGain)))
        end

        if won then
            setVis(refs.lossCard, false)
            setVis(refs.winBtnRow, true)
            setVis(refs.lossBtnRow, false)
            if refs.winConfirmBtn and refs.winConfirmBtn._label then
                refs.winConfirmBtn._label:SetText((plan_.round == 3) and "开心收下" or "继续征战")
            end
        else
            setVis(refs.lossCard, true)
            setVis(refs.winBtnRow, false)
            setVis(refs.lossBtnRow, true)
            local tips = plan_.tips or {}
            if refs.tip1Lbl then refs.tip1Lbl:SetText("1. " .. (tips[1] or "多上机练习提升本游熟练度")) end
            if refs.tip2Lbl then refs.tip2Lbl:SetText("2. " .. (tips[2] or "在【技能】面板升级手速战技")) end
        end
    end
end

local function enterResultStage()
    if not plan_ then return end
    local s = stateRef_ and stateRef_()
    if s and not plan_.committed then
        EsportsApp.CommitRoundBattle(s, plan_)
    end
    stage_ = "result"
    phaseIdx_ = 3
    curAdv_ = plan_.won and 0.88 or 0.16
    targetAdv_ = curAdv_
    initConfetti()
    refreshUI()
    if callbacks_.onDirty then callbacks_.onDirty() end
end

-- ---------------------------------------------------------------------------
-- 构建与公开 API
-- ---------------------------------------------------------------------------
function EsportsBattleModal.Build(stateRef, callbacks)
    stateRef_ = stateRef
    callbacks_ = callbacks or {}

    refs.cupIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/cover_gold.png", width = 22, height = 22, flexShrink = 0 }
    refs.titleLbl = UI.Label {
        text = "毒奶粉 · 8强赛", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.stateBadgeLbl = UI.Label {
        text = "激战中", fontSize = 10, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
    }
    refs.stateBadge = UI.Panel {
        height = 22, paddingHorizontal = 8, borderRadius = 11,
        backgroundColor = { 168, 42, 48, 235 },
        justifyContent = "center", alignItems = "center", flexShrink = 0,
        children = { refs.stateBadgeLbl },
    }
    refs.closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 24, fontSize = 14, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            if stage_ == "fighting" then
                EsportsBattleModal.Skip()
            else
                EsportsBattleModal.Close()
            end
        end,
    }
    local headerRow = UI.Row {
        width = "100%", height = 28, gap = 7, alignItems = "center", flexShrink = 0,
        children = { refs.cupIcon, refs.titleLbl, refs.stateBadge, refs.closeBtn },
    }

    -- 对战主舞台
    refs.arenaCanvas = EsportsBattleArena {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
    }
    refs.genreTagLbl = UI.Label {
        text = "横版连招竞速", fontSize = 10, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
    }
    local genrePill = UI.Panel {
        height = 20, paddingHorizontal = 8, borderRadius = 10,
        backgroundColor = { 14, 22, 38, 215 },
        justifyContent = "center", alignItems = "center",
        children = { refs.genreTagLbl },
    }
    refs.phaseTagLbl = UI.Label {
        text = "第1/3阶段 · 抢占先手", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap",
    }
    local phasePill = UI.Panel {
        height = 20, paddingHorizontal = 8, borderRadius = 10,
        backgroundColor = { 14, 22, 38, 215 },
        justifyContent = "center", alignItems = "center",
        children = { refs.phaseTagLbl },
    }

    refs.myPortrait = ArenaFighterPortrait { side = "left", width = 80, height = 80 }
    refs.myNameLbl = UI.Label {
        text = "我", fontSize = 12, fontWeight = "bold", color = UITheme.C.white,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.myStrLbl = UI.Label {
        text = "战力 42", fontSize = 10, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    local myCol = UI.Column {
        width = 92, alignItems = "center", gap = 3,
        children = { refs.myPortrait, refs.myNameLbl, refs.myStrLbl },
    }

    refs.vsLabel = UI.Label {
        text = "VS", fontSize = 22, fontWeight = "bold", color = UITheme.C.gold, textAlign = "center",
    }
    refs.centerTrophy = UITheme.HDImage { src = ASSET_TROPHY, width = 62, height = 62 }
    refs.centerTrophy:SetVisible(false)
    refs.vsSubLabel = UI.Label {
        text = "抢占先手", fontSize = 11, fontWeight = "bold", color = UITheme.C.white,
        textAlign = "center", whiteSpace = "nowrap",
    }
    local centerBadge = UI.Panel {
        paddingHorizontal = 8, paddingVertical = 2, borderRadius = 8,
        backgroundColor = { 12, 18, 32, 200 },
        children = { refs.vsSubLabel },
    }
    local centerCol = UI.Column {
        flexGrow = 1, flexBasis = 0, alignItems = "center", justifyContent = "center", gap = 4,
        children = { refs.vsLabel, refs.centerTrophy, centerBadge },
    }

    refs.oppPortrait = ArenaFighterPortrait { side = "right", width = 80, height = 80 }
    refs.oppNameLbl = UI.Label {
        text = "省一红眼·大旭", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.white,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.oppStrLbl = UI.Label {
        text = "S · 战力 84", fontSize = 10, fontWeight = "bold", color = UITheme.C.red,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    local oppCol = UI.Column {
        width = 96, alignItems = "center", gap = 3,
        children = { refs.oppPortrait, refs.oppNameLbl, refs.oppStrLbl },
    }

    local heroStage = UI.Panel {
        width = "100%", height = 174, flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.arenaCanvas,
            UI.Column {
                width = "100%", height = "100%", padding = 9, justifyContent = "space-between",
                children = {
                    UI.Row {
                        width = "100%", justifyContent = "space-between", alignItems = "center",
                        children = { genrePill, phasePill },
                    },
                    UI.Row {
                        width = "100%", flexGrow = 1, alignItems = "center", justifyContent = "space-between",
                        children = { myCol, centerCol, oppCol },
                    },
                },
            },
        },
    }

    -- 实时态势条
    refs.myAdvLbl = UI.Label { text = "我方 50%", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.momMidLbl = UI.Label { text = "势均力敌", fontSize = 11, fontWeight = "bold", color = UITheme.C.textSub, whiteSpace = "nowrap" }
    refs.oppAdvLbl = UI.Label { text = "对手 50%", fontSize = 11, fontWeight = "bold", color = UITheme.C.red, whiteSpace = "nowrap" }
    refs.momBar = EsportsMomentumBar { width = "100%", height = 18 }
    local momSection = UI.Column {
        width = "100%", gap = 4, flexShrink = 0,
        children = {
            UI.Row {
                width = "100%", justifyContent = "space-between", alignItems = "center",
                children = { refs.myAdvLbl, refs.momMidLbl, refs.oppAdvLbl },
            },
            refs.momBar,
        },
    }

    -- 战斗中：3阶段胶囊 + 实况解说 + 跳过按钮
    local stepNames = { "开局对拼", "中盘拉锯", "决胜一击" }
    local stepNodes = {}
    for i = 1, 3 do
        local sl = UI.Label { text = stepNames[i], fontSize = 10, fontWeight = "bold", color = UITheme.C.textDim, whiteSpace = "nowrap" }
        local sp = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 22, borderRadius = 6,
            backgroundColor = { 44, 52, 70, 200 },
            alignItems = "center", justifyContent = "center",
            children = { sl },
        }
        refs.stepPills[i] = sp
        refs.stepLabels[i] = sl
        stepNodes[i] = sp
    end
    refs.calloutLbl = UI.Label {
        text = "开局抢先手浮空，双方连招对拼", fontSize = 12.5, fontWeight = "bold",
        color = UITheme.C.white, width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    local calloutBox = UI.Panel {
        width = "100%", paddingHorizontal = 10, paddingVertical = 10, borderRadius = 8,
        borderWidth = 0, backgroundColor = { 18, 24, 38, 225 },
        children = { refs.calloutLbl },
    }
    refs.skipBtn = UITheme.Button {
        text = "跳过过场", variant = "slate", width = 124, height = 34, fontSize = 12.5,
        onClick = function()
            Audio.Play("wb_click")
            EsportsBattleModal.Skip()
        end,
    }
    refs.fightPanel = UI.Column {
        width = "100%", gap = 8, flexShrink = 0,
        children = {
            UI.Row { width = "100%", gap = 6, children = stepNodes },
            calloutBox,
            UI.Row { width = "100%", justifyContent = "center", children = { refs.skipBtn } },
        },
    }

    -- 结算态：横幅 + 名气/奖金行 + 提分建议卡 + 操作按钮
    refs.resBannerBg = UITheme.NineSlice { preset = "cell_sel" }
    refs.resTitleLbl = UI.Label {
        text = "拿下首战 · 晋级四强！", fontSize = 14.5, fontWeight = "bold",
        color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    refs.resSubLbl = UI.Label {
        text = "综合表现 71.2 : 66.8", fontSize = 11, color = UITheme.C.textSub,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    local resBanner = UI.Panel {
        width = "100%", paddingHorizontal = 10, paddingVertical = 8, gap = 3,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.resBannerBg, refs.resTitleLbl, refs.resSubLbl },
    }

    refs.fameValLbl = UI.Label {
        text = "名气 +2 (8->10)", fontSize = 12, fontWeight = "bold",
        color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.fameCard = UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, paddingHorizontal = 8, paddingVertical = 7,
        flexDirection = "row", alignItems = "center", gap = 6,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UITheme.HDImage { src = ASSET_FAME, width = 24, height = 24, flexShrink = 0 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1,
                children = {
                    UI.Label { text = "江湖名气提升", fontSize = 10, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                    refs.fameValLbl,
                },
            },
        },
    }

    refs.prizeValLbl = UI.Label {
        text = "+¥1,200", fontSize = 12, fontWeight = "bold",
        color = UITheme.C.green, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.prizeCard = UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, paddingHorizontal = 8, paddingVertical = 7,
        flexDirection = "row", alignItems = "center", gap = 6,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UITheme.HDImage { src = ASSET_CASH, width = 24, height = 24, flexShrink = 0 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1,
                children = {
                    UI.Label { text = "赛事奖金入账", fontSize = 10, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                    refs.prizeValLbl,
                },
            },
        },
    }

    refs.rewardRow = UI.Row {
        width = "100%", gap = 8, alignItems = "stretch", flexShrink = 0,
        children = { refs.fameCard, refs.prizeCard },
    }

    refs.tip1Lbl = UI.Label {
        text = "1. 多刷【毒奶粉】提熟练度(当前25)", fontSize = 11.5,
        color = UITheme.C.text, width = "100%", whiteSpace = "normal",
    }
    refs.tip2Lbl = UI.Label {
        text = "2. 技能点升【极速手速流】(当前Lv.0)", fontSize = 11.5,
        color = UITheme.C.cyan, width = "100%", whiteSpace = "normal",
    }
    refs.lossCard = UI.Panel {
        width = "100%", paddingHorizontal = 10, paddingVertical = 8, gap = 4, flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UI.Label { text = "提分建议 · 下届冲冠", fontSize = 12, fontWeight = "bold", color = UITheme.C.amber },
            refs.tip1Lbl,
            refs.tip2Lbl,
        },
    }

    refs.winConfirmBtn = UITheme.Button {
        text = "继续征战", variant = "gold", width = 190, height = 36, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            EsportsBattleModal.Close()
        end,
    }
    refs.winBtnRow = UI.Row {
        width = "100%", justifyContent = "center", paddingTop = 2,
        children = { refs.winConfirmBtn },
    }

    refs.goSkillsBtn = UITheme.Button {
        text = "去提技能", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12.5,
        onClick = function()
            Audio.Play("wb_click")
            EsportsBattleModal.Close()
            if callbacks_.onGoSkills then
                callbacks_.onGoSkills()
            end
        end,
    }
    refs.lossConfirmBtn = UITheme.Button {
        text = "返回赛程", variant = "gold", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12.5,
        onClick = function()
            Audio.Play("wb_click")
            EsportsBattleModal.Close()
        end,
    }
    refs.lossBtnRow = UI.Row {
        width = "100%", gap = 8, paddingTop = 2,
        children = { refs.goSkillsBtn, refs.lossConfirmBtn },
    }

    refs.resultPanel = UI.Column {
        width = "100%", gap = 7, flexShrink = 0,
        children = { resBanner, refs.rewardRow, refs.lossCard, refs.winBtnRow, refs.lossBtnRow },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 362, height = nil, maxHeight = "92%",
        paddingHorizontal = 12, paddingVertical = 11, gap = 8, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "gold" },
            headerRow,
            heroStage,
            momSection,
            refs.fightPanel,
            refs.resultPanel,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        pointerEvents = "auto", zIndex = 74,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function EsportsBattleModal.OpenBattle(s, rng)
    if not s then return false end
    local ok, planOrErr = EsportsApp.PrepareRoundBattle(s, rng)
    if not ok then
        if callbacks_.onDirty then callbacks_.onDirty() end
        return false, planOrErr
    end
    plan_ = planOrErr
    plan_.deferCashFx = true
    stage_ = "fighting"
    phaseIdx_ = 1
    phaseElapsed_ = 0
    totalTime_ = 0
    curAdv_ = 0.50
    targetAdv_ = (plan_.phases and plan_.phases[1] and plan_.phases[1].advEnd) or 0.55
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    Audio.Play("wb_click")
    refreshUI()
    if callbacks_.onDirty then callbacks_.onDirty() end
    return true, plan_
end

function EsportsBattleModal.Update(dt)
    if not isOpen_ or not plan_ then return end
    local cdt = math.min(math.max(dt or 0, 0), 0.1)
    totalTime_ = totalTime_ + cdt

    if stage_ == "fighting" then
        local phases = plan_.phases or {}
        local ph = phases[phaseIdx_]
        if not ph then
            enterResultStage()
            return
        end
        phaseElapsed_ = phaseElapsed_ + cdt
        local dur = math.max(0.2, ph.dur or 1.2)
        local t = clamp01(phaseElapsed_ / dur)
        local eased = easeInOutQuad(t)
        local baseAdv = (ph.advStart or 0.5) + ((ph.advEnd or 0.5) - (ph.advStart or 0.5)) * eased
        -- 细微交锋抖动让进度条更有对抗感
        local jitter = math.sin(totalTime_ * 14) * 0.015 * (1 - t * 0.6)
        curAdv_ = clamp01(baseAdv + jitter)
        syncMomentumLabels()

        if phaseElapsed_ >= dur then
            if phaseIdx_ < #phases then
                phaseIdx_ = phaseIdx_ + 1
                phaseElapsed_ = 0
                Audio.Play("wb_click")
                refreshUI()
            else
                enterResultStage()
            end
        end
    end
end

function EsportsBattleModal.Skip()
    if not isOpen_ or not plan_ then return end
    if stage_ == "fighting" then
        enterResultStage()
    end
end

function EsportsBattleModal.Close()
    if plan_ and not plan_.committed then
        local s = stateRef_ and stateRef_()
        if s then
            EsportsApp.CommitRoundBattle(s, plan_)
        end
    end
    local fxPrize = (plan_ and plan_.deferCashFx and (plan_.prizeGain or 0)) or 0
    local fxLabel = nil
    if fxPrize > 0 then
        local cup = plan_.cup or EsportsApp.GetCup(plan_.gameId)
        fxLabel = string.format("%s%s+¥%d", (cup and cup.name) or "赛事", plan_.placement or "", fxPrize)
    end
    local wasOpen = isOpen_
    isOpen_ = false
    stage_ = "idle"
    plan_ = nil
    if overlay_ then overlay_:SetVisible(false) end
    if fxPrize > 0 then
        State.TriggerCashFx(fxPrize, fxLabel)
    end
    if wasOpen and callbacks_.onDone then
        callbacks_.onDone()
    elseif wasOpen and callbacks_.onDirty then
        callbacks_.onDirty()
    end
end

function EsportsBattleModal.IsOpen()
    return isOpen_
end

function EsportsBattleModal.GetStage()
    return stage_
end

function EsportsBattleModal.GetPlan()
    return plan_
end

return EsportsBattleModal
