-- ============================================================================
-- HudP2: 第二阶段（网吧老板篇）高清彩绘玻璃 HUD（精准还原参考图布局）
--   * 顶栏：墨镜老板头像 + 等级 + 现金 + 星级（右侧留空 106px 避让平台胶囊）
--   * 左侧：今日任务玻璃卡 + 公告/投诉/日报快捷按钮；右侧：签到/成就/活动/设置
--   * 底部：营业时间/在座人数 + 参考图同款「营业额增长迷你柱图」卡 + 5格底栏
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local Clock = require("core/Clock")
local Chapters = require("config/Chapters")
local UpdateNotes = require("data/UpdateNotes")
local SaveService = require("core/SaveService")
local Expansion = require("phase2/Expansion")
local DailyLucky = require("phase1/DailyLucky")
local CornerAds = require("phase1/CornerAds")
local CafeSim = require("phase2/CafeSim")

local HudP2 = {}
local rootPanel
local refs = {}
local lastVer = -1
local taskRows = {}

-- 迷你营业额折线/柱状增长图（参考图右下角同款）
local RevMiniCard = UI.Widget:Extend("RevMiniCard")
function RevMiniCard:Init(props)
    props = props or {}
    UI.Widget.Init(self, props)
    self._revText = "¥0"
    self._deltaText = "+0%"
    self._deltaUp = true
    self._bars = { 0, 0, 0, 0, 0 }
end
function RevMiniCard:SetData(revTxt, deltaTxt, up)
    self._revText, self._deltaText, self._deltaUp = revTxt, deltaTxt, up
end
--- bars: 最近 5 天营收（旧→新），内部按最大值归一化成 4~22px
function RevMiniCard:SetBars(bars)
    if type(bars) ~= "table" then return end
    local mx = 0
    for i = 1, #bars do
        local v = tonumber(bars[i]) or 0
        if v > mx then mx = v end
    end
    ---@type number[]
    local out = { 0.0, 0.0, 0.0, 0.0, 0.0 }
    if mx > 0 then
        for i = 1, 5 do
            local v = tonumber(bars[i]) or 0
            out[i] = 4 + (math.max(0, v) / mx) * 18
        end
    else
        for i = 1, 5 do out[i] = 4.0 end
    end
    self._bars = out
end
function RevMiniCard:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    UITheme.DrawNineSlice(nvg, "hud_panel", l.x, l.y, l.w, l.h, nil, 1)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_LEFT or 1) + (NVG_ALIGN_TOP or 8))
    nvgFontSize(nvg, 11)
    nvgFillColor(nvg, nvgRGBA(244, 248, 255, 255))
    nvgText(nvg, l.x + 12, l.y + 8, "今日营业额")

    nvgFontSize(nvg, 17)
    nvgFillColor(nvg, nvgRGBA(255, 224, 102, 255))
    nvgText(nvg, l.x + 12, l.y + 22, self._revText)

    -- 右侧 5 根亮青蓝柱：高度来自最近 5 天真实营收
    local bx0 = l.x + 12
    local by0 = l.y + l.h - 9
    for i = 1, 5 do
        local h = self._bars[i] or 4
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx0 + (i - 1) * 7, by0 - h, 5, h, 1.5)
        nvgFillColor(nvg, nvgRGBA(80, 220, 255, 145 + i * 22))
        nvgFill(nvg)
    end
    nvgTextAlign(nvg, (NVG_ALIGN_RIGHT or 4) + (NVG_ALIGN_BOTTOM or 32))
    nvgFontSize(nvg, 12)
    local c = self._deltaUp and { 96, 240, 160 } or { 255, 96, 110 }
    nvgFillColor(nvg, nvgRGBA(c[1], c[2], c[3], 255))
    nvgText(nvg, l.x + l.w - 12, by0, self._deltaText)
    nvgRestore(nvg)
end

local function makeRightBtn(iconPath, labelText, hasDot, accent, onClickFn)
    local bg = UITheme.NineSlice { preset = "btn_slate", accent = accent or "cyan" }
    local dot = hasDot and UITheme.RedDot { right = -2, top = -2 } or nil
    local btn
    btn = UI.Panel {
        width = 48, height = 46, paddingVertical = 3, paddingHorizontal = 2,
        flexDirection = "column", alignItems = "center", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        overflow = "visible", transition = "scale 0.1s easeOut",
        children = {
            bg,
            UITheme.HDImage { src = iconPath, width = 23, height = 23 },
            UI.Label {
                text = labelText, fontSize = 10.5, fontWeight = "bold", color = UITheme.ButtonTextColor("slate"),
                width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
            },
            dot,
        },
        onPointerDown = function(_, w) bg._pressed = true; w:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(_, w) bg._pressed = false; w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(_, w) bg._pressed = false; w:SetStyle({ scale = 1.0 }) end,
        onClick = function() if onClickFn then onClickFn() end end,
    }
    return { btn = btn, dot = dot }
end

local function makeNavBtn(iconPath, text, isPrimary, accent, onClickFn)
    local bg = UITheme.NineSlice {
        preset = isPrimary and "nav_sel" or "btn_slate",
    }
    local lbl = UI.Label {
        text = text, fontSize = 12, fontWeight = isPrimary and "bold" or "normal",
        color = isPrimary and UITheme.C.gold or UITheme.C.white,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    local btn = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 60, paddingVertical = 4, paddingHorizontal = 2,
        flexDirection = "column", alignItems = "center", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        overflow = "visible", transition = "scale 0.1s easeOut",
        children = {
            bg,
            UITheme.HDImage { src = iconPath, width = 32, height = 32 },
            lbl,
        },
        onPointerDown = function(_, w) bg._pressed = true; w:SetStyle({ scale = 0.94 }) end,
        onPointerUp = function(_, w) bg._pressed = false; w:SetStyle({ scale = 1.0 }) end,
        onPointerLeave = function(_, w) bg._pressed = false; w:SetStyle({ scale = 1.0 }) end,
        onClick = function() if onClickFn then onClickFn() end end,
    }
    return { btn = btn, bg = bg, lbl = lbl }
end

function HudP2.Build(actions)
    actions = actions or {}

    refs.cafeName = UI.Label { text = "极速网吧", fontSize = 13, fontWeight = "bold", color = UITheme.C.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.lvLbl    = UI.Label { text = "Lv.1 · 管理员", fontSize = 10.5, color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.cashLbl  = UI.Label { text = "¥0", fontSize = 13, fontWeight = "bold", color = UITheme.C.green, flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden" }
    refs.starLbl  = UI.Label { text = "3.2", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden" }
    refs.shareLbl = UI.Label { text = "持股11% · 5日分红›", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.empireLbl = UI.Label { text = "估值 ¥0 · 排行›", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }

    for i = 1, 3 do
        local nameL = UI.Label { text = "今日任务", fontSize = 11, color = UITheme.C.textSub, flexGrow = 1, flexBasis = 0, minWidth = 0, height = 18, whiteSpace = "nowrap", overflow = "hidden" }
        local progL = UI.Label { text = "0/1", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, height = 18, whiteSpace = "nowrap" }
        taskRows[i] = {
            row = UI.Row { width = "100%", height = 18, alignItems = "center", gap = 4, overflow = "hidden", children = { nameL, progL } },
            nameL = nameL, progL = progL,
        }
    end

    local btnNotice = makeRightBtn("Textures/ui_hd/icons/cafe/bell.jpg", "公告", true, "cyan", actions.onNotice)
    refs.noticeDot = btnNotice.dot
    local btnComp   = makeRightBtn("Textures/ui_hd/icons/cafe/complaint.jpg", "投诉", true, "magenta", actions.onComplaints)
    local btnReport = makeRightBtn("Textures/ui_hd/icons/cafe/report.jpg", "日报", false, "gold", actions.onReport)
    refs.compDot = btnComp.dot

    local btnBossOps = makeRightBtn("Textures/ui_hd/icons/cafe/desk.jpg", "老板台", true, "gold", actions.onBossOps)
    local btnDaily   = makeRightBtn("Textures/ui_hd/icons/cafe/news.jpg", "早报", true, "gold", actions.onDaily)
    local btnRival   = makeRightBtn("Textures/ui_hd/icons/cafe/rival.jpg", "商战", true, "magenta", actions.onRivalWar)
    local btnCheckin = makeRightBtn("Textures/ui_hd/icons/cafe/checkin.jpg", "签到", true, "green", actions.onCheckin)
    local btnAchieve = makeRightBtn("Textures/ui_hd/icons/cafe/medal.jpg", "成就", false, "gold", actions.onAchieve)
    local btnExpand  = makeRightBtn("Textures/ui_hd/icons/cafe/branch.jpg", "扩张", false, "magenta", actions.onExpand)
    local btnSet     = makeRightBtn("Textures/ui_hd/icons/nav_sheet/nav_8.png", "设置", true, "cyan", actions.onSettings)
    refs.bossDot = btnBossOps.dot
    refs.dailyDot = btnDaily.dot
    refs.rivalDot = btnRival.dot
    refs.checkinDot = btnCheckin.dot
    refs.settingsDot = btnSet.dot

    refs.seatsLbl = UI.Label { text = "0/28", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan, flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden" }
    refs.dayLbl   = UI.Label { text = "营1天 09:00·1x", fontSize = 12, fontWeight = "bold", color = UITheme.C.text, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
    refs.stageBtn = UITheme.Button {
        text = "开门营业", variant = "gold", width = 138, height = 32, fontSize = 13,
        onClick = actions.onToggleBusiness,
    }
    refs.revCard = RevMiniCard { width = 148, height = 60, onClick = actions.onReport }

    local navBiz  = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_0.png", "经营", true, "gold", actions.onManage)
    local navUpg  = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_1.png", "升级", false, "cyan", actions.onUpgrade)
    local navStf  = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_2.png", "员工", false, "green", actions.onStaff)
    local navMkt  = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_3.png", "宣传", false, "magenta", actions.onMarketing)
    local navShop = makeNavBtn("Textures/ui_hd/icons/nav_sheet/nav_4.png", "商店", false, "gold", actions.onShop)

    refs.cashBox = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 32, paddingHorizontal = 8, gap = 4,
        flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "pill" },
            UITheme.HDImage { src = "Textures/ui_hd/icons/cafe/cashdesk.jpg", width = 18, height = 18 },
            refs.cashLbl,
        },
    }

    rootPanel = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        pointerEvents = "box-none",
        children = {
            UI.SafeAreaView {
                nativeMenuInset = false, width = "100%", height = "100%",
                paddingHorizontal = 6, paddingTop = 4, paddingBottom = 6,
                flexDirection = "column", pointerEvents = "box-none",
                children = {
                    -- 顶栏（右侧严格留出 106px 避让平台胶囊；仅放头像卡与现金胶囊防截断）
                    UI.Row {
                        width = "100%", height = 46, paddingRight = 104, alignItems = "center", gap = 6,
                        pointerEvents = "box-none",
                        children = {
                            UI.Panel {
                                width = 134, height = 44, padding = 4, gap = 6,
                                flexDirection = "row", alignItems = "center",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                onClick = actions.onShares,
                                children = {
                                    UITheme.NineSlice { preset = "hud_panel" },
                                    UITheme.HDImage { src = "Textures/ui_hd/portraits/avatar_p2.png", width = 34, height = 34 },
                                    UI.Column {
                                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1,
                                        children = { refs.cafeName, refs.lvLbl },
                                    },
                                },
                            },
                            refs.cashBox,
                        },
                    },

                    -- 中间主舞台
                    UI.Row {
                        width = "100%", flexGrow = 1, flexBasis = 0, paddingTop = 4,
                        pointerEvents = "box-none",
                        children = {
                            UI.Column {
                                width = 166, gap = 5, pointerEvents = "box-none",
                                children = {
                                    UI.Panel {
                                        width = 166, paddingHorizontal = 11, paddingVertical = 9, gap = 3,
                                        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        children = {
                                            UITheme.NineSlice { preset = "cell" },
                                            UI.Label { text = "今日任务", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, width = "100%" },
                                            taskRows[1].row, taskRows[2].row, taskRows[3].row,
                                        },
                                    },
                                    UI.Row {
                                        width = 166, gap = 6, pointerEvents = "box-none",
                                        children = {
                                            UI.Panel {
                                                flexGrow = 0.78, flexBasis = 0, height = 28, paddingHorizontal = 6, gap = 3,
                                                flexDirection = "row", alignItems = "center",
                                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                                children = {
                                                    UITheme.NineSlice { preset = "pill" },
                                                    UITheme.HDImage { src = "Textures/ui_hd/icons/star.png", width = 16, height = 16 },
                                                    refs.starLbl,
                                                },
                                            },
                                            UI.Panel {
                                                flexGrow = 1.22, flexBasis = 0, height = 28, paddingHorizontal = 6, gap = 3,
                                                flexDirection = "row", alignItems = "center",
                                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                                children = {
                                                    UITheme.NineSlice { preset = "pill" },
                                                    UITheme.HDImage { src = "Textures/ui_hd/icons/seat_cnt.png", width = 16, height = 16 },
                                                    refs.seatsLbl,
                                                },
                                            },
                                        },
                                    },
                                    UI.Panel {
                                        width = 166, height = 26, paddingHorizontal = 8, gap = 5,
                                        flexDirection = "row", alignItems = "center",
                                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        onClick = actions.onShares,
                                        children = {
                                            UITheme.NineSlice { preset = "pill", accent = "gold" },
                                            UITheme.HDImage { src = "Textures/ui_hd/icons/nav_sheet/nav_7.png", width = 15, height = 15 },
                                            refs.shareLbl,
                                        },
                                    },
                                    UI.Row {
                                        gap = 6, overflow = "visible", pointerEvents = "box-none",
                                        children = { btnNotice.btn, btnComp.btn, btnReport.btn },
                                    },
                                    UI.Panel {
                                        width = 166, height = 26, paddingHorizontal = 8, gap = 5,
                                        flexDirection = "row", alignItems = "center",
                                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        onClick = actions.onLeaderboard,
                                        children = {
                                            UITheme.NineSlice { preset = "pill", accent = "cyan" },
                                            UITheme.HDImage { src = "Textures/ui_hd/icons/cafe/trophy.jpg", width = 15, height = 15 },
                                            refs.empireLbl,
                                        },
                                    },
                                },
                            },
                            UI.Panel { flexGrow = 1, pointerEvents = "none", backgroundColor = UITheme.C.transparent },
                            UI.Column {
                                width = 48, gap = 4, alignItems = "center", overflow = "visible", pointerEvents = "box-none",
                                children = { btnBossOps.btn, btnDaily.btn, btnRival.btn, btnCheckin.btn, btnAchieve.btn, btnExpand.btn, btnSet.btn },
                            },
                        },
                    },

                    -- 底部信息与营业额增长卡
                    UI.Row {
                        width = "100%", height = 62, paddingBottom = 4, alignItems = "flex-end", justifyContent = "space-between",
                        pointerEvents = "box-none",
                        children = {
                            UI.Column {
                                gap = 4,
                                children = {
                                    UI.Panel {
                                        width = 138, height = 24, paddingHorizontal = 6, justifyContent = "center",
                                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        onClick = function()
                                            local s = GameEngine.state
                                            if s then GameEngine.SetSpeed(s.speedMul == 2 and 1 or 2) end
                                        end,
                                        children = { UITheme.NineSlice { preset = "pill" }, refs.dayLbl },
                                    },
                                    refs.stageBtn,
                                },
                            },
                            refs.revCard,
                        },
                    },

                    -- 底部 5 格导航
                    UI.Panel {
                        width = "100%", height = 68, padding = 5, gap = 6,
                        flexDirection = "row", alignItems = "center",
                        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
                        children = {
                            UITheme.NineSlice { preset = "dock" },
                            navBiz.btn, navUpg.btn, navStf.btn, navMkt.btn, navShop.btn,
                        },
                    },
                },
            },
        },
    }

    return rootPanel
end

function HudP2.Refresh()
    local s = GameEngine.state
    if not s or s.phase ~= 2 or not rootPanel then return end
    if lastVer == s.uiVer then return end
    lastVer = s.uiVer

    local p2 = s.p2
    local pd = s.pandian or {}
    local sharePct = pd.sharePct or 11
    local divDaysLeft = math.max(1, 5 - (pd.dividendDays or 0))
    refs.cafeName:SetText(p2.cafeName or "极速网吧")
    if sharePct >= 100 then
        refs.lvLbl:SetText(string.format("Lv.%d · 独资老板", math.floor(p2.level or 1)))
    elseif sharePct > 50 then
        refs.lvLbl:SetText(string.format("Lv.%d · 老板(%d%%)", math.floor(p2.level or 1), sharePct))
    else
        refs.lvLbl:SetText(string.format("Lv.%d · 管理(%d%%)", math.floor(p2.level or 1), sharePct))
    end
    if refs.shareLbl then
        if sharePct >= 100 then
            refs.shareLbl:SetText(string.format("独资100%% · %d日分红›", divDaysLeft))
        elseif sharePct > 50 then
            refs.shareLbl:SetText(string.format("老板%d%% · %d日分红›", sharePct, divDaysLeft))
        else
            refs.shareLbl:SetText(string.format("管理%d%% · %d日分红›", sharePct, divDaysLeft))
        end
    end
    refs.cashLbl:SetText(UITheme.FormatCash(s.cash))
    refs.starLbl:SetText(string.format("%.1f", p2.reputation or 3.0))
    if refs.empireLbl then
        local val = Expansion.CalcEmpireValuation(s)
        local tierCode = Expansion.GetEmpireTier(s)
        local prefix = (tierCode ~= "P2" and tierCode ~= "P1") and (tierCode .. "·") or "估值 "
        refs.empireLbl:SetText(string.format("%s%s · 排行›", prefix, UITheme.FormatCash(val)))
        refs.empireLbl:SetFontColor((tierCode ~= "P2" and tierCode ~= "P1") and UITheme.C.gold or UITheme.C.cyan)
    end

    local d = p2.daily
    local infOn = CornerAds.IsP2InfluencerActive(s)
    refs.seatsLbl:SetText(string.format(infOn and "%d/%d·爆" or "%d/%d", math.floor(d.occNow or 0), math.floor(d.occCap or 28)))
    refs.seatsLbl:SetFontColor(infOn and UITheme.C.gold or UITheme.C.cyan)

    for i = 1, 3 do
        local t = p2.tasks and p2.tasks[i]
        local row = taskRows[i]
        if t then
            row.nameL:SetText(UITheme.Utf8Trunc(t.text, 8))
            if t.done then
                row.progL:SetText("✓")
                row.progL:SetFontColor(UITheme.C.green)
            else
                row.progL:SetText(t.id == "rep" and string.format("%.1f/3.6", (t.cur or 0) / 10) or string.format("%d/%d", math.floor(t.cur or 0), math.floor(t.target or 1)))
                row.progL:SetFontColor(UITheme.C.cyan)
            end
        else
            row.nameL:SetText("准备开门营业")
            row.progL:SetText("--")
        end
    end

    refs.compDot:SetVisible(#(d.complaints or {}) > 0 or #(CafeSim.GetOpenNeeds(s) or {}) > 0)
    if refs.bossDot then refs.bossDot:SetVisible(p2.mystery ~= nil or p2.pendingBox ~= nil) end
    if refs.dailyDot then refs.dailyDot:SetVisible(DailyLucky.HasRedDot(s)) end
    local rc = p2.competitor or {}
    if refs.rivalDot then refs.rivalDot:SetVisible(rc.active and (not rc.acquired) and ((rc.priceWarDays or 0) > 0 or (rc.reviewAttackDays or 0) > 0)) end
    refs.checkinDot:SetVisible(CafeSim.CanClaimCheckinToday(s))
    if refs.settingsDot then refs.settingsDot:SetVisible(false) end
    if refs.noticeDot then refs.noticeDot:SetVisible(UpdateNotes.HasUnread(s, SaveService.prefs)) end

    refs.dayLbl:SetText(string.format("营%d天 %s·%dx", math.floor(p2.cafeDay or 1), Clock.FormatTime(p2.minute), math.floor(s.speedMul or 1)))
    if p2.stage == "prep" then
        refs.stageBtn:SetLabel("开门营业")
        refs.stageBtn:SetVariant("gold")
    elseif p2.stage == "running" then
        refs.stageBtn:SetLabel(s.paused and "继续营业" or "营业中(暂停)")
        refs.stageBtn:SetVariant("cyan")
    else
        refs.stageBtn:SetLabel("下一天")
        refs.stageBtn:SetVariant("gold")
    end

    local rev = (d.revSeat or 0) + (d.revBar or 0) + (d.revOther or 0)
    if rev == 0 and d.lastReport then rev = d.lastReport.grossRev or 0 end
    local pct = d.revDeltaPct or 12
    refs.revCard:SetData(UITheme.FormatCash(rev), (pct >= 0 and "+" or "") .. tostring(pct) .. "%", pct >= 0)
    -- 柱状图取最近 5 天已结算营收（旧→新），当天未结算时补上今日实时额
    local hist = p2.reportHistory or {}
    local bars = {}
    local startIdx = math.max(1, #hist - 4)
    for i = startIdx, #hist do
        bars[#bars + 1] = hist[i].grossRev or 0
    end
    if #bars < 5 and rev > 0 then bars[#bars + 1] = rev end
    while #bars < 5 do table.insert(bars, 1, 0) end
    if #bars > 5 then
        for i = 1, 5 do bars[i] = bars[#bars - 5 + i] end
    end
    refs.revCard:SetBars(bars)
end

function HudP2.GetCashTarget()
    if refs.cashBox and refs.cashBox.GetAbsoluteLayout then
        local l = refs.cashBox:GetAbsoluteLayout()
        if l and (l.w or 0) > 0 then
            return l.x + l.w * 0.5, l.y + l.h * 0.5
        end
    end
    return 216, 28
end

function HudP2.SetVisible(vis)
    if rootPanel then rootPanel:SetVisible(vis) end
    if vis then lastVer = -1; HudP2.Refresh() end
end

return HudP2
