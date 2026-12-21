-- ============================================================================
-- P2GoalBlueprintModal: 第二阶段《极速帝国 · 冠军蓝图》总目标面板
--   * 对标一阶段《股份制蓝图》，把二阶段隐形目标彻底可视化
--   * Tab 1（五阶蓝图）：站稳脚跟 → 控股扩张 → 吞并星耀 → 独资建队 → 世界冠军
--   * Tab 2（结局与毕业）：3 大通关结局实时进度 + 10 项满毕业勾选清单 + 市值段位
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")
local P2Data = require("config/Phase2Data")
local Expansion = require("phase2/Expansion")
local EsportsClub = require("phase2/EsportsClub")
local ModalNav = require("ui/ModalNav")

local P2GoalBlueprintModal = {}

local overlay_ = nil
local isOpen_ = false
local activeTab_ = 1 -- 1: 五阶蓝图 | 2: 结局与毕业
local stateRef_ = nil
local callbacks_ = {}

local refs = {
    tierPill = nil,
    tierLbl = nil,
    tab1Btn = nil,
    tab2Btn = nil,
    tab1View = nil,
    tab2View = nil,
    sumTitleLbl = nil,
    sumSubLbl = nil,
    stageRows = {},
    ctaBtn = nil,
    endingCards = {},
    gradTitleLbl = nil,
    gradCells = {},
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function fmtWan(v)
    return UITheme.FormatCash(math.floor(tonumber(v) or 0))
end

local function computeRoadmap(s)
    local p2 = (s and s.p2) or {}
    local pd = (s and s.pandian) or {}
    local ex = p2.expansion or {}
    local comp = p2.competitor or {}
    local club = EsportsClub.Ensure(s)

    local upgDone = math.floor(tonumber(p2.upgradesDone) or 0)
    local rep = tonumber(p2.reputation) or 3.2
    local lv = math.floor(tonumber(p2.level) or 1)
    local sharePct = math.floor(tonumber(pd.sharePct) or 30)
    local countered = math.floor(tonumber(comp.countered) or 0)
    local acquired = (comp.acquired == true)
    local teamFormed = (ex.esportsTeam == true)
    local cupCnt = EsportsClub.GetCupCount(s)
    local hasNational = (club and club.cupsWon and club.cupsWon.national == true) or false
    local hasWorlds = (club and club.cupsWon and club.cupsWon.worlds == true) or false
    local natStage = (club and club.leagueProgress and club.leagueProgress.national) or 1

    local s1 = (upgDone >= 3 and rep >= 3.6)
    local s2 = (sharePct >= 51 and lv >= 4 and rep >= 4.2)
    local s3 = acquired
    local s4 = (sharePct >= 100 and teamFormed)
    local s5 = hasWorlds

    local stages = {
        {
            icon = "icons/cafe/nav_upg.jpg",
            name = "① 站稳脚跟",
            sub = string.format("升级%d/3 · 口碑%.1f/3.6★", math.min(3, upgDone), rep),
            compact = string.format("① 站稳：升%d/3 · %.1f/3.6★", math.min(3, upgDone), rep),
            done = s1,
            cta = "去升级硬件",
            action = "upgrade",
        },
        {
            icon = "icons/cafe/nav_biz.jpg",
            name = "② 控股扩张",
            sub = string.format("持股%d/51%% · Lv.%d/4 · %.1f★", sharePct, lv, rep),
            compact = string.format("② 扩张：股%d%% · Lv.%d/4", sharePct, lv),
            done = s2,
            cta = (sharePct < 51) and "买股晋升老板" or "去升级冲Lv.4",
            action = (sharePct < 51) and "shares" or "upgrade",
        },
        {
            icon = "icons/cafe/rival_v2.jpg",
            name = "③ 吞并星耀",
            sub = acquired and "已吞并 · 日分红¥2200" or string.format("击退%d/3 · 收购星耀馆", countered),
            compact = acquired and "③ 吞并：已收购星耀馆" or string.format("③ 吞并：击退%d/3 · 星耀馆", countered),
            done = s3,
            cta = "进入星耀商战",
            action = "rival",
        },
        {
            icon = "icons/cafe/exp_team.jpg",
            name = "④ 独资建队",
            sub = string.format("持股%d/100%% · 建俱乐部:%s", sharePct, teamFormed and "已建" or "待建"),
            compact = string.format("④ 独资：股%d%% · %s", sharePct, teamFormed and "已建队" or "待建队"),
            done = s4,
            cta = (sharePct < 100) and "冲刺100%独资" or "组建电竞俱乐部",
            action = (sharePct < 100) and "shares" or "expand",
        },
        {
            icon = "ui_hd/icons/esports_trophy.png",
            name = "⑤ 全国与世界冠",
            sub = hasWorlds and "双冠王朝！银龙+召唤师杯"
                or (hasNational and string.format("已夺银龙杯 · 奖杯%d/5冲世界", cupCnt)
                or string.format("奖杯%d/5 · 银龙杯%d/4轮", cupCnt, math.min(4, natStage))),
            compact = hasWorlds and "⑤ 冠军：双冠王朝达成"
                or (hasNational and "⑤ 冠军：已夺银龙冲世界"
                or string.format("⑤ 冠军：银龙%d/4 · 杯%d/5", math.min(4, natStage), cupCnt)),
            done = s5,
            cta = teamFormed and (hasNational and "冲刺召唤师杯 ›" or "出征银龙杯 ›") or "先建职业俱乐部",
            action = teamFormed and "club" or "expand",
        },
    }

    local activeIdx = 5
    local doneCount = 0
    for i = 1, 5 do
        if stages[i].done then
            doneCount = doneCount + 1
        elseif activeIdx == 5 and not stages[i].done then
            activeIdx = i
        end
    end
    for i = 1, 5 do
        if not stages[i].done then
            activeIdx = i
            break
        end
    end
    return stages, doneCount, activeIdx
end

local function computeGraduation(s)
    local p2 = (s and s.p2) or {}
    local pd = (s and s.pandian) or {}
    local ex = p2.expansion or {}
    local comp = p2.competitor or {}
    local club = EsportsClub.Ensure(s)

    local hwAll = true
    for _, u in ipairs(P2Data.UPGRADES or {}) do
        if ((p2.upgrades and p2.upgrades[u.key]) or 0) < (u.maxLv or 1) then hwAll = false; break end
    end
    local zoneAll = true
    for _, z in ipairs(P2Data.ZONES or {}) do
        if not (p2.zones and p2.zones[z.key]) then zoneAll = false; break end
    end
    local worldsOr3 = ((ex.teamWins or 0) >= 3) or (club and club.cupsWon and (club.cupsWon.national == true or club.cupsWon.worlds == true))

    return {
        { label = "100%独资", ok = ((pd.sharePct or 0) >= 100) },
        { label = "硬件全满级", ok = hwAll },
        { label = "分区全解锁", ok = zoneAll },
        { label = "吞并星耀馆", ok = (comp.acquired == true) },
        { label = string.format("分店%d/5家", math.min(5, ex.branches or 1)), ok = ((ex.branches or 1) >= 5) },
        { label = "电竞酒店", ok = (ex.esportsHotel == true) },
        { label = "训练基地", ok = (ex.studioBranch == true) },
        { label = "职业俱乐部", ok = (ex.esportsTeam == true) },
        { label = "银龙/世界冠", ok = worldsOr3 },
        { label = string.format("口碑%.2f/4.95", p2.reputation or 3.0), ok = ((p2.reputation or 0) >= 4.95) },
    }
end

function P2GoalBlueprintModal.Refresh()
    if not overlay_ then return end
    local s = stateRef_ and stateRef_()
    if not s or s.phase ~= 2 then return end

    local tierCode, tierName = Expansion.GetEmpireTier(s)
    local val = Expansion.CalcEmpireValuation(s)
    if refs.tierLbl then
        refs.tierLbl:SetText(tierName)
        refs.tierLbl:SetFontColor((tierCode == "LEGEND" or tierCode == "SSS" or tierCode == "SS" or tierCode == "S") and UITheme.C.gold or UITheme.C.cyan)
    end

    setVis(refs.tab1View, activeTab_ == 1)
    setVis(refs.tab2View, activeTab_ == 2)
    refs.tab1Btn:SetVariant(activeTab_ == 1 and "gold" or "slate")
    refs.tab2Btn:SetVariant(activeTab_ == 2 and "gold" or "slate")

    local stages, doneCount, activeIdx = computeRoadmap(s)
    if refs.sumTitleLbl then
        refs.sumTitleLbl:SetText(string.format("完成进度 %d/5 阶 · 估值 %s", doneCount, fmtWan(val)))
    end
    local actStage = stages[activeIdx] or stages[5]
    if refs.sumSubLbl then
        refs.sumSubLbl:SetText(string.format("当前目标：%s（%s）", actStage.name, actStage.sub))
    end

    for i = 1, 5 do
        local st = stages[i]
        local row = refs.stageRows[i]
        if row then
            local isCur = (i == activeIdx and not st.done)
            row.bgNorm:SetVisible(not isCur and not st.done)
            row.bgSel:SetVisible(isCur)
            row.bgDone:SetVisible(st.done)
            row.nameLbl:SetText(st.name)
            row.nameLbl:SetFontColor(st.done and UITheme.C.green or (isCur and UITheme.C.gold or UITheme.C.white))
            row.subLbl:SetText(st.sub)
            row.statLbl:SetText(st.done and "已达成" or (isCur and "进行中" or "待解锁"))
            row.statLbl:SetFontColor(st.done and UITheme.C.green or (isCur and UITheme.C.gold or UITheme.C.textDim))
        end
    end

    if refs.ctaBtn then
        refs.ctaBtn:SetLabel(actStage.cta)
        refs.ctaBtn._action = actStage.action
    end

    -- Tab 2: 3 大结局 + 10 项满毕业清单
    local p2 = s.p2 or {}
    local ex = p2.expansion or {}
    local br = math.floor(ex.branches or 1)
    local cupCnt = EsportsClub.GetCupCount(s)
    local rep = tonumber(p2.reputation) or 3.0
    local cDay = math.floor(p2.cafeDay or 1)
    local endData = {
        { title = "连锁大老板", prog = string.format("%d/5 家分店", math.min(5, br)), ok = (br >= 5) },
        { title = "电竞王朝老板", prog = string.format("奖杯 %d/5 座", cupCnt), ok = ((ex.teamWins or 0) >= 3 or cupCnt >= 4) },
        { title = "口碑守店人", prog = string.format("%.2f/4.75★ · %d/10天", rep, math.min(10, cDay)), ok = (br == 1 and rep >= 4.75 and cDay >= 10) },
    }
    for i = 1, 3 do
        local ec = refs.endingCards[i]
        local d = endData[i]
        if ec and d then
            ec.progLbl:SetText(d.prog)
            ec.statLbl:SetText(d.ok and "已达成" or "冲刺中")
            ec.statLbl:SetFontColor(d.ok and UITheme.C.green or UITheme.C.cyan)
        end
    end

    local grads = computeGraduation(s)
    local gDone = 0
    for i = 1, 10 do
        local g = grads[i]
        local cell = refs.gradCells[i]
        if g and cell then
            if g.ok then gDone = gDone + 1 end
            cell.lbl:SetText((g.ok and "✓ " or "○ ") .. g.label)
            cell.lbl:SetFontColor(g.ok and UITheme.C.green or UITheme.C.textSub)
            cell.bgSel:SetVisible(g.ok)
            cell.bgNorm:SetVisible(not g.ok)
        end
    end
    if refs.gradTitleLbl then
        refs.gradTitleLbl:SetText(string.format("满毕业清单（%d/10）· 解锁商业帝国", gDone))
    end
end

function P2GoalBlueprintModal.GetSummaryText(s)
    if not s or s.phase ~= 2 then return "目标", "查看蓝图" end
    local stages, doneCount, activeIdx = computeRoadmap(s)
    local cur = stages[activeIdx] or stages[5]
    return string.format("阶%d/5", math.min(5, doneCount + 1)), cur.compact or (cur.name .. "：" .. cur.sub)
end

function P2GoalBlueprintModal.Build(stateRef, callbacks)
    stateRef_ = stateRef
    callbacks_ = callbacks or {}

    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 26, fontSize = 14, paddingHorizontal = 0, flexShrink = 0,
        onClick = function() Audio.Play("wb_click"); P2GoalBlueprintModal.Close() end,
    }
    local backBtn = ModalNav.CreateBackButton(function() P2GoalBlueprintModal.Close() end, { id = "bpNavBack", width = 52, height = 24, fontSize = 10.5, always = true })
    refs.tierLbl = UI.Label { text = "南城老板", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    refs.tierPill = UI.Panel {
        height = 22, paddingHorizontal = 8, borderWidth = 0, flexShrink = 0,
        backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "pill" }, refs.tierLbl },
    }
    local headerRow = UI.Row {
        width = "100%", height = 28, gap = 6, alignItems = "center", flexShrink = 0,
        children = {
            UITheme.HDImage { src = "ui_hd/icons/esports_trophy.png", width = 22, height = 22, flexShrink = 0 },
            UI.Label {
                text = "极速帝国 · 冠军蓝图", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold,
                flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap",
            },
            refs.tierPill,
            backBtn,
            closeBtn,
        },
    }

    refs.tab1Btn = UITheme.Button {
        text = "五阶帝国蓝图", variant = "gold", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5,
        onClick = function() Audio.Play("wb_click"); activeTab_ = 1; P2GoalBlueprintModal.Refresh() end,
    }
    refs.tab2Btn = UITheme.Button {
        text = "结局与满毕业", variant = "slate", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5,
        onClick = function() Audio.Play("wb_click"); activeTab_ = 2; P2GoalBlueprintModal.Refresh() end,
    }
    local tabRow = UI.Row { width = "100%", gap = 6, flexShrink = 0, children = { refs.tab1Btn, refs.tab2Btn } }

    -- Tab 1: 五阶蓝图
    refs.sumTitleLbl = UI.Label { text = "完成进度 0/5 阶", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap" }
    refs.sumSubLbl = UI.Label { text = "当前目标：站稳脚跟", fontSize = 10, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    local sumBox = UI.Panel {
        width = "100%", paddingHorizontal = 10, paddingVertical = 7, gap = 8, flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UITheme.HeroBanner { src = "ui_hd/icons/esports_trophy.png", width = 32, height = 32, radius = 7, scrim = false, fit = "contain", flexShrink = 0 },
            UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { refs.sumTitleLbl, refs.sumSubLbl } },
        },
    }

    local rowIcons = {
        "icons/cafe/nav_upg.jpg",
        "icons/cafe/nav_biz.jpg",
        "icons/cafe/rival_v2.jpg",
        "icons/cafe/exp_team.jpg",
        "ui_hd/icons/esports_trophy.png",
    }
    local stageNodes = {}
    for i = 1, 5 do
        local bgNorm = UITheme.NineSlice { preset = "cell" }
        local bgSel = UITheme.NineSlice { preset = "cell_sel" }
        local bgDone = UITheme.NineSlice { preset = "cell" }
        bgSel:SetVisible(false)
        bgDone:SetVisible(false)
        local nameLbl = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.white, width = "100%", whiteSpace = "nowrap" }
        local subLbl = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local statLbl = UI.Label { text = "进行中", fontSize = 10, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap", flexShrink = 0 }
        refs.stageRows[i] = { bgNorm = bgNorm, bgSel = bgSel, bgDone = bgDone, nameLbl = nameLbl, subLbl = subLbl, statLbl = statLbl }
        stageNodes[i] = UI.Panel {
            width = "100%", height = 49, paddingHorizontal = 8, gap = 8, flexShrink = 0,
            flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                bgNorm, bgSel, bgDone,
                UITheme.HeroBanner { src = rowIcons[i], width = 34, height = 34, radius = 7, scrim = false, fit = "cover", flexShrink = 0 },
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { nameLbl, subLbl } },
                statLbl,
            },
        }
    end
    refs.tab1View = UI.Column {
        width = "100%", gap = 6, flexShrink = 0,
        children = { sumBox, stageNodes[1], stageNodes[2], stageNodes[3], stageNodes[4], stageNodes[5] },
    }

    -- Tab 2: 3 大结局 + 10 项满毕业
    local endNodes = {}
    local endTitles = { "连锁大老板", "电竞王朝老板", "口碑守店人" }
    local endIcons = { "icons/cafe/branch.jpg", "icons/cafe/exp_team.jpg", "icons/star.png" }
    for i = 1, 3 do
        local progLbl = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
        local statLbl = UI.Label { text = "冲刺中", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        refs.endingCards[i] = { progLbl = progLbl, statLbl = statLbl }
        endNodes[i] = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 74, paddingHorizontal = 4, paddingVertical = 5, gap = 2,
            flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UITheme.HeroBanner { src = endIcons[i], width = 22, height = 22, radius = 5, scrim = false, fit = "cover", flexShrink = 0 },
                UI.Label { text = endTitles[i], fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
                progLbl,
                statLbl,
            },
        }
    end
    local endRow = UI.Row { width = "100%", gap = 5, flexShrink = 0, children = endNodes }

    refs.gradTitleLbl = UI.Label { text = "满毕业清单（0/10）", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap" }
    local gradRows = {}
    for r = 1, 5 do
        local cols = {}
        for c = 1, 2 do
            local idx = (r - 1) * 2 + c
            local bgNorm = UITheme.NineSlice { preset = "cell" }
            local bgSel = UITheme.NineSlice { preset = "cell_sel" }
            bgSel:SetVisible(false)
            local lbl = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
            refs.gradCells[idx] = { bgNorm = bgNorm, bgSel = bgSel, lbl = lbl }
            cols[c] = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 34, paddingHorizontal = 8,
                justifyContent = "center", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { bgNorm, bgSel, lbl },
            }
        end
        gradRows[r] = UI.Row { width = "100%", gap = 5, flexShrink = 0, children = cols }
    end
    local tierHint = UI.Label {
        text = "帝国段位：S(150万) · SS(400万) · SSS(1000万)", fontSize = 9.5, color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.tab2View = UI.Column {
        width = "100%", gap = 6, flexShrink = 0,
        children = { endRow, refs.gradTitleLbl, gradRows[1], gradRows[2], gradRows[3], gradRows[4], gradRows[5], tierHint },
    }
    setVis(refs.tab2View, false)

    -- 底部操作行
    local lbBtn = UITheme.Button {
        text = "市值排行", variant = "slate", flexGrow = 0.85, flexBasis = 0, height = 36, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            ModalNav.Navigate(function() P2GoalBlueprintModal.Close() end,
                function() P2GoalBlueprintModal.Open(activeTab_) end,
                function()
                    if callbacks_.onOpenLeaderboard then callbacks_.onOpenLeaderboard() end
                end, "blueprint")
        end,
    }
    refs.ctaBtn = UITheme.Button {
        text = "去升级硬件", variant = "gold", flexGrow = 1.4, flexBasis = 0, height = 36, fontSize = 12.5,
        onClick = function()
            Audio.Play("wb_click")
            local act = refs.ctaBtn._action
            ModalNav.Navigate(function() P2GoalBlueprintModal.Close() end,
                function() P2GoalBlueprintModal.Open(activeTab_) end,
                function()
                    if act == "shares" and callbacks_.onOpenShares then callbacks_.onOpenShares()
                    elseif act == "upgrade" and callbacks_.onOpenUpgrade then callbacks_.onOpenUpgrade()
                    elseif act == "rival" and callbacks_.onOpenRival then callbacks_.onOpenRival()
                    elseif act == "expand" and callbacks_.onOpenExpand then callbacks_.onOpenExpand()
                    elseif act == "club" and callbacks_.onOpenClub then callbacks_.onOpenClub()
                    end
                end, "blueprint")
        end,
    }
    local footerRow = UI.Row { width = "100%", gap = 6, flexShrink = 0, children = { lbBtn, refs.ctaBtn } }

    local card = UI.Panel {
        width = "92%", padding = 12, gap = 8, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            headerRow, tabRow, refs.tab1View, refs.tab2View, footerRow,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0, zIndex = 68,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, paddingVertical = 4,
        onClick = function() Audio.Play("wb_click"); P2GoalBlueprintModal.Close() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function P2GoalBlueprintModal.Open(tabIdx)
    local s = stateRef_ and stateRef_()
    if not s or s.phase ~= 2 then return end
    activeTab_ = (tabIdx == 2) and 2 or 1
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    P2GoalBlueprintModal.Refresh()
end

function P2GoalBlueprintModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    ModalNav.Clear()
end

function P2GoalBlueprintModal.IsOpen()
    return isOpen_
end

return P2GoalBlueprintModal
