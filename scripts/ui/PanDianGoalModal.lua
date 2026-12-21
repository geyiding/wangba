-- ============================================================================
-- PanDianGoalModal: 极速网吧股份认购与管理/老板晋升蓝图（一二阶段通用 · 实时可查）
--   * 展示当前网吧估值、每1%股价、持股进度条（标注10%核心股东/30%管理员/50%老板线）
--   * 展示每5天分红倒计时与预估分红、每日总资产成长折线图与四阶段里程碑
--   * 支持随时快捷认购 +1% / +5% / 冲刺里程碑股份，或进入尽调压低估值
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local PanDian = require("phase1/PanDian")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")
local RegularsPanel = require("ui/RegularsPanel")

local PanDianGoalModal = {}

local overlay_
local isOpen_ = false
local stateRef_ = nil
local callbacks_ = nil

local ASSET_HERO   = "Textures/ui_hd/pc/pandian_blueprint_hero.jpg"
local ASSET_SHOP   = "Textures/ui_hd/icons/nav_shop.png"
local ASSET_CASH   = "Textures/ui_hd/icons/cash.png"
local ASSET_STAFF  = "Textures/ui_hd/icons/nav_staff.png"
local ASSET_TROPHY = "Textures/ui_hd/icons/achieve.png"

local progSharePct_ = 0
local chartPoints_ = {}

local refs = {
    rolePill = nil,
    roleLbl = nil,
    heroTitleLbl = nil,
    heroSubLbl = nil,
    shareValLbl = nil,
    divNextLbl = nil,
    progBar = nil,
    gapLbl = nil,
    divMetaLbl = nil,
    todayDeltaLbl = nil,
    trendChart = nil,
    milestones = {},
    btnBuy1 = nil,
    btnBuy5 = nil,
    btnBuyMile = nil,
    btnInvestigate = nil,
}

local function clamp01(v)
    if v < 0 then return 0 elseif v > 1 then return 1 end
    return v
end

local function fmtWanShort(v)
    v = math.floor(tonumber(v) or 0)
    if v >= 10000 then
        local w = v / 10000
        if math.abs(w - math.floor(w + 0.5)) < 0.05 then
            return string.format("¥%.0f万", w)
        end
        return string.format("¥%.1f万", w)
    elseif v >= 1000 then
        return string.format("¥%.1fk", v / 1000)
    end
    return "¥" .. tostring(v)
end

-- ---------------------------------------------------------------------------
-- NanoVG 股权占比渐变进度条（带 10% 核心股东 / 30% 管理员 / 50% 老板刻度）
-- ---------------------------------------------------------------------------
local PanDianProgressBar = UI.Widget:Extend("PanDianProgressBar")
function PanDianProgressBar:Init(props)
    props = props or {}
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
end

function PanDianProgressBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 6 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local r = h * 0.5
    local p = clamp01((progSharePct_ or 0) / 100)

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(12, 18, 32, 235))
    nvgFill(nvg)

    local fw = math.max(p > 0.005 and math.max(h * 0.75, 10) or 0, w * p)
    if fw > 2 then
        local drawW = math.min(w - 2, fw)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 1, y + 1, drawW, h - 2, r - 1)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x + drawW, y,
            nvgRGBA(68, 198, 246, 245), nvgRGBA(252, 206, 86, 255)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, x + 2, y + 2, math.max(0, drawW - 4), (h - 2) * 0.42, r)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 78))
        nvgFill(nvg)
    end

    -- 10% (核心股东) / 30% (管理员进二阶段) / 50% (大老板) 刻度线
    for _, tick in ipairs({
        { pct = 0.10, col = { 104, 232, 255 } },
        { pct = 0.30, col = { 96, 240, 160 } },
        { pct = 0.50, col = { 255, 214, 92 } },
    }) do
        local tx = x + w * tick.pct
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, tx, y + 1)
        nvgLineTo(nvg, tx, y + h - 1)
        nvgStrokeWidth(nvg, 1.5)
        nvgStrokeColor(nvg, nvgRGBA(tick.col[1], tick.col[2], tick.col[3], 210))
        nvgStroke(nvg)
    end

    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.0)
    nvgStrokeColor(nvg, nvgRGBA(255, 224, 138, 92))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- NanoVG 每日净资产成长面积折线图
-- ---------------------------------------------------------------------------
local DailyAssetTrendChart = UI.Widget:Extend("DailyAssetTrendChart")
function DailyAssetTrendChart:Init(props)
    props = props or {}
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
end

function DailyAssetTrendChart:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 20 or l.h <= 20 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h

    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, 8)
    nvgFillColor(nvg, nvgRGBA(10, 15, 26, 210))
    nvgFill(nvg)

    local padL, padR, padT, padB = 10, 10, 10, 10
    local cw = math.max(10, w - padL - padR)
    local ch = math.max(10, h - padT - padB)
    for g = 1, 2 do
        local gy = y + padT + ch * (g / 3)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + padL, gy)
        nvgLineTo(nvg, x + padL + cw, gy)
        nvgStrokeWidth(nvg, 0.8)
        nvgStrokeColor(nvg, nvgRGBA(140, 175, 225, 32))
        nvgStroke(nvg)
    end

    local pts = chartPoints_ or {}
    local drawPts = {}
    if #pts == 0 then
        drawPts = { { day = 1, assets = 0 }, { day = 1, assets = 0 } }
    elseif #pts == 1 then
        drawPts = { { day = pts[1].day, assets = pts[1].assets }, pts[1] }
    else
        for i = 1, #pts do drawPts[i] = pts[i] end
    end

    local maxV, minV = 1, math.huge
    for _, pt in ipairs(drawPts) do
        local v = tonumber(pt.assets) or 0
        if v > maxV then maxV = v end
        if v < minV then minV = v end
    end
    if minV == math.huge then minV = 0 end
    minV = math.max(0, minV * 0.78)
    local span = math.max(200, maxV - minV)

    local coords = {}
    local n = #drawPts
    for i, pt in ipairs(drawPts) do
        local rx = (n > 1) and ((i - 1) / (n - 1)) or 0.5
        local px = x + padL + cw * rx
        local norm = clamp01(((tonumber(pt.assets) or 0) - minV) / span)
        local py = y + padT + ch * (1 - norm * 0.88 - 0.06)
        coords[i] = { x = px, y = py }
    end

    if #coords >= 2 then
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, coords[1].x, y + padT + ch)
        for i = 1, #coords do
            nvgLineTo(nvg, coords[i].x, coords[i].y)
        end
        nvgLineTo(nvg, coords[#coords].x, y + padT + ch)
        nvgClosePath(nvg)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + padT, x, y + padT + ch,
            nvgRGBA(72, 212, 255, 110), nvgRGBA(72, 212, 255, 8)))
        nvgFill(nvg)

        nvgBeginPath(nvg)
        nvgMoveTo(nvg, coords[1].x, coords[1].y)
        for i = 2, #coords do
            nvgLineTo(nvg, coords[i].x, coords[i].y)
        end
        nvgStrokeWidth(nvg, 2.2)
        nvgStrokeColor(nvg, nvgRGBA(106, 224, 255, 245))
        nvgStroke(nvg)
    end

    for i, c in ipairs(coords) do
        local isLast = (i == #coords)
        if isLast then
            nvgBeginPath(nvg)
            nvgCircle(nvg, c.x, c.y, 6.0)
            nvgFillColor(nvg, nvgRGBA(252, 206, 86, 85))
            nvgFill(nvg)
        end
        nvgBeginPath(nvg)
        nvgCircle(nvg, c.x, c.y, isLast and 3.6 or 2.6)
        nvgFillColor(nvg, isLast and nvgRGBA(252, 206, 86, 255) or nvgRGBA(164, 234, 255, 245))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- 数据刷新
-- ---------------------------------------------------------------------------
function PanDianGoalModal.Refresh()
    if not overlay_ then return end
    local s = stateRef_ and stateRef_()
    if not s or not s.pandian then return end

    State.RecordAssetSnapshot(s)
    PanDian.RecomputeTerms(s)

    local pd = s.pandian
    local sharePct = pd.sharePct or 0
    if refs.booking.root:IsVisible() then refs.booking.refresh(s); return end
    refs.trial:SetLabel((s.phase == 1 and sharePct >= 10) and "试经营" or "返回")
    local valTotal = math.floor(pd.negotiatedPrice or PanDian.BASE_VALUATION)
    local pricePer = math.floor(pd.pricePerShare or math.floor(valTotal / 100))
    local role = PanDian.GetRoleInfo(s)
    local estDiv, daysLeft = PanDian.EstimateNextDividend(s)
    local assets = math.floor(State.TotalAssets(s) + 0.5)

    progSharePct_ = sharePct

    if refs.rolePill and refs.roleLbl then
        if sharePct >= PanDian.BOSS_SHARE_MIN then
            refs.rolePill:SetStyle({ backgroundColor = { 166, 114, 18, 240 } })
        elseif sharePct >= PanDian.MANAGER_SHARE_MIN then
            refs.rolePill:SetStyle({ backgroundColor = { 34, 138, 86, 240 } })
        else
            refs.rolePill:SetStyle({ backgroundColor = { 28, 98, 152, 235 } })
        end
        refs.roleLbl:SetText(role.label)
    end

    if refs.heroTitleLbl then
        local askVal = math.floor(pd.askPrice or pd.negotiatedPrice or PanDian.BASE_VALUATION)
        local driftTag = ((pd.lastValDelta or 0) > 0) and string.format(" ▲+¥%d", pd.lastValDelta) or ""
        if valTotal < askVal then
            refs.heroTitleLbl:SetText(string.format("参考%s·谈后%s·1%%老股%s%s",
                fmtWanShort(askVal), fmtWanShort(valTotal), fmtWanShort(pricePer), driftTag))
        else
            refs.heroTitleLbl:SetText(string.format("参考%s·1%%老股%s%s",
                fmtWanShort(askVal), fmtWanShort(pricePer), driftTag))
        end
    end
    if refs.heroSubLbl then
        if sharePct >= 100 then
            refs.heroSubLbl:SetText("已100%独资！点击下方查看帝国与冠军蓝图")
        elseif sharePct >= PanDian.BOSS_SHARE_MIN then
            refs.heroSubLbl:SetText("老板权限：老王抽成骤降 · 冲100%独资退股")
        elseif sharePct >= PanDian.MANAGER_SHARE_MIN then
            refs.heroSubLbl:SetText("管理员特权已生效 · 持股>50%晋升网吧老板")
        elseif sharePct >= PanDian.PARTNER_SHARE_MIN then
            refs.heroSubLbl:SetText("准合伙人：免网费+效率10%+分红15% · 30%进P2")
        elseif sharePct >= PanDian.CORE_SHARE_MIN then
            refs.heroSubLbl:SetText("核心股东：网费包夜全免+效率10% · 30%进P2")
        elseif sharePct >= 1 then
            refs.heroSubLbl:SetText("小股东：网费8折+效率5% · 10%免网费/30%进P2")
        else
            refs.heroSubLbl:SetText("1%享8折 · 10%免网费 · 30%进二阶段")
        end
    end

    if refs.shareValLbl then
        refs.shareValLbl:SetText(string.format("%d%%", sharePct))
    end
    if refs.walletLbl then
        if s.phase == 2 then
            refs.walletLbl:SetText(string.format("个人现金 %s · 公司公账 %s", UITheme.FormatCash(s.cash or 0), UITheme.FormatCash(State.GetCompanyCash(s))))
        else
            refs.walletLbl:SetText(string.format("个人现金 %s · 入股仅扣个人资金", UITheme.FormatCash(s.cash or 0)))
        end
    end
    if refs.divNextLbl then
        if sharePct <= 0 then
            refs.divNextLbl:SetText("买1%即享5日分红")
            refs.divNextLbl:SetFontColor(UITheme.C.cyan)
        else
            refs.divNextLbl:SetText(string.format("%d天后分红 估+%s", daysLeft, fmtWanShort(estDiv)))
            refs.divNextLbl:SetFontColor(UITheme.C.green)
        end
    end

    if refs.gapLbl then
        if sharePct < PanDian.MANAGER_SHARE_MIN then
            local need = PanDian.MANAGER_SHARE_MIN - sharePct
            refs.gapLbl:SetText(string.format("差%d%%进二阶段当管理(%s)", need, fmtWanShort(need * pricePer)))
            refs.gapLbl:SetFontColor(UITheme.C.gold)
        elseif sharePct < PanDian.BOSS_SHARE_MIN then
            local need = PanDian.BOSS_SHARE_MIN - sharePct
            refs.gapLbl:SetText(string.format("差%d%%晋升网吧老板(%s)", need, fmtWanShort(need * pricePer)))
            refs.gapLbl:SetFontColor(UITheme.C.gold)
        elseif sharePct < 100 then
            local need = 100 - sharePct
            refs.gapLbl:SetText(string.format("差%d%%独资退老王(%s)", need, fmtWanShort(need * pricePer)))
            refs.gapLbl:SetFontColor(UITheme.C.cyan)
        else
            refs.gapLbl:SetText("已100%独资控股极速网吧")
            refs.gapLbl:SetFontColor(UITheme.C.green)
        end
    end

    if refs.divMetaLbl then
        if sharePct > 0 then
            refs.divMetaLbl:SetText(string.format("累分红 %s", fmtWanShort(pd.totalDividends or 0)))
        else
            refs.divMetaLbl:SetText(string.format("总资产 %s", fmtWanShort(assets)))
        end
    end

    local hist = (s.p1 and s.p1.assetHistory) or {}
    chartPoints_ = hist
    local todayDelta = (#hist > 0 and hist[#hist].delta) or 0
    if refs.todayDeltaLbl then
        local sign = todayDelta >= 0 and "+" or "-"
        refs.todayDeltaLbl:SetText(string.format("总资产 %s · 今日%s¥%d", fmtWanShort(assets), sign, math.abs(math.floor(todayDelta))))
        refs.todayDeltaLbl:SetFontColor(todayDelta >= 0 and UITheme.C.green or UITheme.C.red)
    end

    -- 4 阶段股权里程碑
    local mChecks = {
        sharePct >= PanDian.CORE_SHARE_MIN,
        sharePct >= PanDian.MANAGER_SHARE_MIN or (s.phase == 2),
        sharePct >= PanDian.BOSS_SHARE_MIN,
        sharePct >= 100,
    }
    for i = 1, 4 do
        local m = refs.milestones[i]
        if m then
            local ok = mChecks[i]
            m.card:SetStyle({
                backgroundColor = ok and { 52, 42, 16, 220 } or { 20, 26, 40, 210 },
            })
            m.statusLbl:SetText(ok and "已达成" or "待认购")
            m.statusLbl:SetFontColor(ok and UITheme.C.gold or UITheme.C.textDim)
        end
    end

    -- 3 枚认购快捷按钮
    local avail = math.max(0, 100 - sharePct)
    local cash = s.cash or 0
    local personalCash = math.floor(tonumber(s.cash) or 0)
    if refs.btnBuy1 then
        if avail <= 0 then
            refs.btnBuy1:SetLabel("已满股")
            refs.btnBuy1:SetBtnDisabled(true)
        else
            refs.btnBuy1:SetLabel("+1% " .. fmtWanShort(pricePer))
            refs.btnBuy1:SetBtnDisabled(cash < pricePer)
        end
    end
    if refs.btnBuy5 then
        local p5 = math.min(5, avail)
        if p5 <= 0 then
            refs.btnBuy5:SetLabel("已独资")
            refs.btnBuy5:SetBtnDisabled(true)
        else
            local c5 = p5 * pricePer
            refs.btnBuy5:SetLabel(string.format("+%d%% %s", p5, fmtWanShort(c5)))
            refs.btnBuy5:SetBtnDisabled(cash < c5)
        end
    end
    if refs.btnBuyMile then
        if avail <= 0 then
            refs.btnBuyMile:SetLabel("100%独资")
            refs.btnBuyMile:SetBtnDisabled(true)
        else
            local targetPct = 100
            local prefix = "全收"
            if sharePct < PanDian.MANAGER_SHARE_MIN then
                targetPct = PanDian.MANAGER_SHARE_MIN
                prefix = "冲管理"
            elseif sharePct < PanDian.BOSS_SHARE_MIN then
                targetPct = PanDian.BOSS_SHARE_MIN
                prefix = "升老板"
            end
            local need = math.max(1, targetPct - sharePct)
            local cMile = need * pricePer
            refs.btnBuyMile._buyPct = need
            refs.btnBuyMile:SetLabel(string.format("%s+%d%% %s", prefix, need, fmtWanShort(cMile)))
            refs.btnBuyMile:SetBtnDisabled(cash < cMile)
        end
    end
    if refs.btnInvestigate then
        if s.phase == 2 and sharePct >= 100 then
            refs.btnInvestigate:SetLabel("帝国与冠军蓝图 ›")
            refs.btnInvestigate:SetVariant("gold")
            refs.btnInvestigate._openEmpire = true
        else
            refs.btnInvestigate:SetLabel("尽调老王压低估值")
            refs.btnInvestigate:SetVariant("slate")
            refs.btnInvestigate._openEmpire = false
        end
    end
end

-- ---------------------------------------------------------------------------
-- Build & API
-- ---------------------------------------------------------------------------
function PanDianGoalModal.Build(stateRef, callbacks)
    stateRef_ = stateRef
    callbacks_ = callbacks or {}

    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 24, fontSize = 14, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            PanDianGoalModal.Close()
        end,
    }
    local backBtn = ModalNav.CreateBackButton(function() PanDianGoalModal.Close() end, { id = "pdGoalNavBack", width = 52, height = 24, fontSize = 10.5, always = true })
    refs.roleLbl = UI.Label {
        text = "普通上网客", fontSize = 10, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
    }
    refs.rolePill = UI.Panel {
        height = 22, paddingHorizontal = 8, borderRadius = 11,
        backgroundColor = { 28, 98, 152, 235 },
        justifyContent = "center", alignItems = "center", flexShrink = 0,
        children = { refs.roleLbl },
    }
    local headerRow = UI.Row {
        width = "100%", height = 26, gap = 7, alignItems = "center", flexShrink = 0,
        children = {
            UITheme.HDImage { src = ASSET_SHOP, width = 22, height = 22, flexShrink = 0 },
            UI.Label {
                text = "极速网吧股份制蓝图", fontSize = 14.5, fontWeight = "bold", color = UITheme.C.gold,
                flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap",
            },
            refs.rolePill,
            backBtn,
            closeBtn,
        },
    }

    -- 主视觉横幅
    refs.heroTitleLbl = UI.Label {
        text = "网吧估值 ¥100万 · 1%老股约¥6.0k", fontSize = 12, fontWeight = "bold",
        color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.heroSubLbl = UI.Label {
        text = "10%免网费 · 30%任管理(进P2) · >50%当老板", fontSize = 9.5,
        color = UITheme.C.white, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    local heroStage = UI.Panel {
        width = "100%", height = 88, flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.HeroBanner {
                position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
                src = ASSET_HERO, radius = 10, scrim = true,
            },
            UI.Column {
                position = "absolute", left = 0, bottom = 0, width = "100%",
                paddingHorizontal = 10, paddingVertical = 7, gap = 2,
                children = { refs.heroTitleLbl, refs.heroSubLbl },
            },
        },
    }

    -- 持股比例与 5 日分红卡
    refs.shareValLbl = UI.Label {
        text = "0%", fontSize = 16, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap",
    }
    refs.divNextLbl = UI.Label {
        text = "买1%即享5日分红", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap",
    }
    refs.walletLbl = UI.Label { text = "个人现金 ¥0 · 公司公账 ¥0", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.progBar = PanDianProgressBar { width = "100%", height = 16 }
    refs.gapLbl = UI.Label {
        text = "差30%进二阶段当管理", fontSize = 10.5, fontWeight = "bold",
        color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.divMetaLbl = UI.Label {
        text = "累分红 ¥0", fontSize = 10, color = UITheme.C.textSub, whiteSpace = "nowrap",
    }
    local progressCard = UI.Panel {
        width = "100%", paddingHorizontal = 10, paddingVertical = 7, gap = 4, flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UI.Row {
                width = "100%", alignItems = "center", justifyContent = "space-between",
                children = {
                    UI.Row {
                        gap = 5, alignItems = "center",
                        children = {
                            UI.Label { text = "我的持股", fontSize = 11, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                            refs.shareValLbl,
                        },
                    },
                    refs.divNextLbl,
                },
            },
            refs.walletLbl,
            refs.progBar,
            UI.Row {
                width = "100%", alignItems = "center", gap = 6,
                children = { refs.gapLbl, refs.divMetaLbl },
            },
        },
    }

    -- 每日总资产成长折线图
    refs.todayDeltaLbl = UI.Label {
        text = "总资产 ¥68 · 今日+¥0", fontSize = 10, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap",
    }
    refs.trendChart = DailyAssetTrendChart { width = "100%", height = 52 }
    local trendCard = UI.Column {
        width = "100%", paddingHorizontal = 10, paddingVertical = 6, gap = 3, flexShrink = 0,
        borderRadius = 8, backgroundColor = { 16, 22, 36, 225 },
        children = {
            UI.Row {
                width = "100%", justifyContent = "space-between", alignItems = "center",
                children = {
                    UI.Label { text = "身家成长 (含股权)", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
                    refs.todayDeltaLbl,
                },
            },
            refs.trendChart,
        },
    }

    -- 4 阶段股权里程碑
    local mDefs = {
        { title = "核心股东", amt = "10%免网", icon = ASSET_CASH },
        { title = "网吧管理", amt = "30%进P2", icon = ASSET_STAFF },
        { title = "网吧老板", amt = ">50%",   icon = ASSET_SHOP },
        { title = "独资控股", amt = "100%",   icon = ASSET_TROPHY },
    }
    local mNodes = {}
    for i, md in ipairs(mDefs) do
        local stLbl = UI.Label { text = "待认购", fontSize = 9, fontWeight = "bold", color = UITheme.C.textDim, whiteSpace = "nowrap" }
        local mCard = UI.Column {
            flexGrow = 1, flexBasis = 0, paddingVertical = 5, paddingHorizontal = 2,
            borderRadius = 8, backgroundColor = { 20, 26, 40, 210 },
            alignItems = "center", justifyContent = "space-between", gap = 2,
            children = {
                UITheme.HDImage { src = md.icon, width = 18, height = 18 },
                UI.Label { text = md.title, fontSize = 9.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
                UI.Label { text = md.amt, fontSize = 9, color = UITheme.C.cyan, whiteSpace = "nowrap" },
                stLbl,
            },
        }
        refs.milestones[i] = { card = mCard, statusLbl = stLbl }
        mNodes[i] = mCard
    end
    local mileRow = UI.Row {
        width = "100%", gap = 5, flexShrink = 0,
        children = mNodes,
    }

    -- 快捷认购按钮行 (+1% / +5% / 冲刺里程碑)
    local function doBuy(pct)
        if callbacks_.onBuyShares then
            local ok, info = callbacks_.onBuyShares(pct)
            if ok then
                if info and info.enteredPhase2 then
                    PanDianGoalModal.Close()
                else
                    PanDianGoalModal.Refresh()
                end
            end
        end
    end

    refs.btnBuy1 = UITheme.Button {
        text = "+1% ¥6.0k", variant = "cyan", flexGrow = 0.85, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 4,
        onClick = function() doBuy(1) end,
    }
    refs.btnBuy5 = UITheme.Button {
        text = "+5% ¥3.0万", variant = "slate", flexGrow = 0.95, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 4,
        onClick = function() doBuy(5) end,
    }
    refs.btnBuyMile = UITheme.Button {
        text = "冲管理+30%", variant = "gold", flexGrow = 1.25, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 4,
        onClick = function() doBuy(refs.btnBuyMile._buyPct or 11) end,
    }
    local buyRow = UI.Row {
        width = "100%", gap = 5, flexShrink = 0,
        children = { refs.btnBuy1, refs.btnBuy5, refs.btnBuyMile },
    }

    -- 尽调压价 & 返回
    refs.btnInvestigate = UITheme.Button {
        text = "尽调老王压低估值", variant = "slate", flexGrow = 1.4, flexBasis = 0, height = 32, fontSize = 11.5,
        onClick = function()
            Audio.Play("wb_click")
            ModalNav.Navigate(function() PanDianGoalModal.Close() end,
                function() PanDianGoalModal.Open() end,
                function()
                    if refs.btnInvestigate and refs.btnInvestigate._openEmpire then
                        if callbacks_.onOpenEmpireGoal then
                            callbacks_.onOpenEmpireGoal()
                        end
                    elseif callbacks_.onOpenPanDian then
                        callbacks_.onOpenPanDian()
                    end
                end, "pdgoal")
        end,
    }
    local closeFooterBtn = UITheme.Button {
        text = "返回", variant = "slate", flexGrow = 0.7, flexBasis = 0, height = 32, fontSize = 11.5,
        onClick = function()
            Audio.Play("wb_click")
            local s = stateRef_()
            if s.phase == 1 and s.pandian.sharePct >= 10 then
                refs.blueprint:SetVisible(false)
                refs.booking.open()
                return
            end
            PanDianGoalModal.Close()
        end,
    }
    local subRow = UI.Row {
        width = "100%", gap = 6, flexShrink = 0,
        children = { refs.btnInvestigate, closeFooterBtn },
    }

    refs.trial = closeFooterBtn
    refs.blueprint = UI.Column {
        width = "100%", gap = 6, children = { headerRow, heroStage, progressCard, trendCard, mileRow, buyRow, subRow },
    }
    refs.booking = RegularsPanel.Build(stateRef, function()
        refs.booking.root:SetVisible(false)
        refs.blueprint:SetVisible(true)
        PanDianGoalModal.Refresh()
    end, "返回股份", PanDianGoalModal.Close)
    local card = UI.Panel {
        width = "92%", maxWidth = 364, height = nil, maxHeight = "92%",
        paddingHorizontal = 11, paddingVertical = 10, gap = 6, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "gold" },
            refs.blueprint, refs.booking.root,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 68, backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center", pointerEvents = "auto",
        onClick = function()
            Audio.Play("wb_click")
            PanDianGoalModal.Close()
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function PanDianGoalModal.Open()
    local s = stateRef_ and stateRef_()
    if not s then return false end
    isOpen_ = true
    refs.booking.root:SetVisible(false)
    refs.blueprint:SetVisible(true)
    PanDianGoalModal.Refresh()
    if overlay_ then overlay_:SetVisible(true) end
    Audio.Play("wb_click")
    return true
end

function PanDianGoalModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    ModalNav.Clear()
end

function PanDianGoalModal.IsOpen()
    return isOpen_
end

return PanDianGoalModal
