-- ============================================================================
-- BossOpsModal: 二阶段「老板控制台」（二手批发 / 奇案排查 / 主管水吧）
--   * 严格遵循 minigame-ui-spec：无框中框、纯NineSlice、大图视觉主导、短文案
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local P2Data = require("config/Phase2Data")
local CafeSim = require("phase2/CafeSim")
local CafeMystery = require("phase2/CafeMystery")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")

local BossOpsModal = {}

local overlay_ = nil
local isOpen_ = false
local curTab_ = 1
local onDirtyCb_ = nil

local refs = {
    heroArt = nil,
    bossTitleLbl = nil,
    subNote = nil,
    tabBtns = {},
    tabViews = {},
    -- Tab 1: 硬件礼盒
    boxPickView = nil,
    boxResultView = nil,
    boxQuotaLbl = nil,
    boxCards = {},
    resIcon = nil,
    resName = nil,
    resDesc = nil,
    resInstallBtn = nil,
    resSellBtn = nil,
    -- Tab 2: 奇案排查
    mysEmptyView = nil,
    mysActiveView = nil,
    mysTitle = nil,
    mysProg = nil,
    clueBtn = nil,
    clueLabels = {},
    suspectCards = {},
    -- Tab 3: 主管水吧
    mgrAvatar = nil,
    mgrTitle = nil,
    mgrSub = nil,
    stockCards = {},
    restockAllBtn = nil,
    autoToggleBtn = nil,
}

local function notifyDirty()
    if onDirtyCb_ then onDirtyCb_() end
end

local function makePill(textWidget, h)
    return UI.Panel {
        width = "100%", height = h or 26, paddingHorizontal = 10, justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "pill" }, textWidget },
    }
end

function BossOpsModal.Build(onDirty)
    onDirtyCb_ = onDirty

    refs.heroArt = UITheme.HDImage { src = "portraits/avatar_p2.png", width = 128, height = 128 }
    refs.bossTitleLbl = UI.Label { text = "新晋老板 · 威望 15", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, width = "100%" }
    refs.subNote = UI.Label { text = "批发降本 · 破案涨誉", fontSize = 11, color = UITheme.C.cyan, width = "100%" }

    local closeBtn = UITheme.Button {
        id = "bossCloseBtn",
        text = "×", variant = "slate", width = 36, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            if ModalNav.HasBack() then
                ModalNav.Back(function() BossOpsModal.Close() end)
            else
                BossOpsModal.Close()
            end
        end,
    }
    refs.closeBtn = closeBtn
    local backBtn = ModalNav.CreateBackButton(function() BossOpsModal.Close() end, { id = "bossNavBack", always = true })

    local heroStage = UI.Panel {
        width = "100%", height = 140, padding = 8, gap = 8,
        flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "hero" },
            refs.heroArt,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", justifyContent = "space-between",
                children = {
                    UI.Row {
                        width = "100%", alignItems = "center", justifyContent = "space-between",
                        children = {
                            UI.Label { text = "老板台", fontSize = 16, fontWeight = "bold", color = UITheme.C.white },
                            UI.Row { gap = 6, alignItems = "center", children = { backBtn, closeBtn } },
                        },
                    },
                    UI.Column {
                        width = "100%", gap = 4,
                        children = { refs.bossTitleLbl, refs.subNote },
                    },
                },
            },
        },
    }

    local tabNames = { "二手批发", "奇案排查", "主管水吧" }
    local tabRowChildren = {}
    for i = 1, 3 do
        local idx = i
        local b = UITheme.Button {
            text = tabNames[i], variant = (i == 1) and "gold" or "slate",
            flexGrow = 1, flexBasis = 0, height = 30, fontSize = 12,
            onClick = function()
                Audio.Play("wb_click")
                curTab_ = idx
                BossOpsModal.Refresh()
            end,
        }
        refs.tabBtns[i] = b
        tabRowChildren[#tabRowChildren + 1] = b
    end

    -- Tab 1: 二手批发
    refs.boxQuotaLbl = UI.Label { text = "今日余 3/3 次", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", textAlign = "center" }
    local boxCardRow = {}
    for i = 1, 2 do
        local bcfg = P2Data.HARDWARE_BOXES[i]
        local ico = UITheme.HDImage { src = bcfg.icon, width = 80, height = 80 }
        local costL = UI.Label { text = UITheme.FormatCash(bcfg.cost), fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center" }
        local hintL = UI.Label { text = (i == 1) and "先验成色再进货" or "高阶硬件先验批", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
        local inspectBtn = UITheme.Button {
            text = "验货", variant = "slate", width = 56, height = 30, fontSize = 11, paddingHorizontal = 4,
            onClick = function()
                local s = GameEngine.state
                if not s then return end
                CafeSim.InspectHardwareBatch(s, bcfg.id, GameEngine.rng)
                notifyDirty()
                BossOpsModal.Refresh()
            end,
        }
        local openBtn = UITheme.Button {
            text = (i == 1) and "批散件" or "批显卡", variant = (i == 2) and "gold" or "cyan",
            flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 4,
            onClick = function()
                local s = GameEngine.state
                if not s then return end
                CafeSim.OpenHardwareBox(s, bcfg.id, GameEngine.rng)
                notifyDirty()
                BossOpsModal.Refresh()
            end,
        }
        refs.boxCards[i] = { btn = openBtn, inspectBtn = inspectBtn, hintL = hintL, cfg = bcfg }
        boxCardRow[#boxCardRow + 1] = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 228, padding = 8, gap = 5,
            flexDirection = "column", alignItems = "center", justifyContent = "space-between",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Label { text = bcfg.name, fontSize = 13, fontWeight = "bold", color = UITheme.C.white, width = "100%", textAlign = "center" },
                ico,
                UI.Column { width = "100%", gap = 2, children = { costL, hintL } },
                UI.Row { width = "100%", gap = 4, children = { inspectBtn, openBtn } },
            },
        }
    end
    refs.boxPickView = UI.Column {
        width = "100%", gap = 8,
        children = {
            UI.Row { width = "100%", gap = 8, children = boxCardRow },
            makePill(refs.boxQuotaLbl, 26),
        },
    }

    refs.resIcon = UITheme.HDImage { src = "gear/gear_gpu_pro.png", width = 112, height = 112 }
    refs.resName = UI.Label { text = "成色独显套", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center" }
    refs.resDesc = UI.Label { text = "可装机或折现", fontSize = 12, color = UITheme.C.textSub, width = "100%", textAlign = "center" }
    refs.resInstallBtn = UITheme.Button {
        text = "装机升级", variant = "gold", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12,
        onClick = function()
            local s = GameEngine.state
            if s then CafeSim.ResolveHardwareBox(s, "install") end
            notifyDirty(); BossOpsModal.Refresh()
        end,
    }
    refs.resSellBtn = UITheme.Button {
        text = "折现", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12,
        onClick = function()
            local s = GameEngine.state
            if s then CafeSim.ResolveHardwareBox(s, "sell") end
            notifyDirty(); BossOpsModal.Refresh()
        end,
    }
    refs.boxResultView = UI.Panel {
        width = "100%", height = 262, padding = 10, gap = 8,
        flexDirection = "column", alignItems = "center", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            UI.Label { text = "清点入库", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan },
            refs.resIcon,
            UI.Column { width = "100%", gap = 3, children = { refs.resName, refs.resDesc } },
            UI.Row { width = "100%", gap = 8, children = { refs.resInstallBtn, refs.resSellBtn } },
        },
    }
    local tab1View = UI.Column { width = "100%", children = { refs.boxPickView, refs.boxResultView } }

    -- Tab 2: 奇案排查
    refs.mysteryGenBtn = UITheme.Button {
        text = "接手奇案", variant = "gold", width = 148, height = 34, fontSize = 12,
        onClick = function()
            local s = GameEngine.state
            if s then CafeMystery.Generate(s, GameEngine.rng) end
            notifyDirty(); BossOpsModal.Refresh()
        end,
    }

    refs.mysEmptyView = UI.Panel {
        width = "100%", height = 262, padding = 10, gap = 10,
        flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UITheme.HDImage { src = "gear/gear_box_vault.png", width = 108, height = 108 },
            UI.Label { text = "店内风平浪静", fontSize = 14, fontWeight = "bold", color = UITheme.C.white },
            UI.Label { text = "接手奇案拿公账奖励与威望", fontSize = 11, color = UITheme.C.textSub },
            refs.mysteryGenBtn,
        },
    }

    refs.mysTitle = UI.Label { text = "奇案", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0 }
    refs.mysProg = UI.Label { text = "线索 1/3", fontSize = 11, color = UITheme.C.cyan }
    refs.clueBtn = UITheme.Button {
        text = "查线索", variant = "cyan", width = 78, height = 26, fontSize = 11,
        onClick = function()
            local s = GameEngine.state
            if s then CafeMystery.RevealClue(s) end
            notifyDirty(); BossOpsModal.Refresh()
        end,
    }
    local clueWidgets = {}
    for i = 1, 3 do
        local lbl = UI.Label { text = "待调取", fontSize = 11, color = UITheme.C.text, width = "100%" }
        refs.clueLabels[i] = lbl
        clueWidgets[#clueWidgets + 1] = makePill(lbl, 24)
    end
    local susRow = {}
    for i = 1, 3 do
        local idx = i
        local av = UITheme.HDImage { src = "portraits/patron_02.png", width = 64, height = 64 }
        local nm = UI.Label { text = "嫌疑人", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
        local nt = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", minHeight = 26, textAlign = "center", whiteSpace = "normal", overflow = "hidden" }
        local pickBtn = UITheme.Button {
            text = "指认", variant = "gold", width = "100%", height = 26, fontSize = 11,
            onClick = function()
                local s = GameEngine.state
                if not s or not s.p2 or not s.p2.mystery then return end
                local m = s.p2.mystery
                if m.solved or m.failed then
                    CafeMystery.Clear(s)
                else
                    CafeMystery.Accuse(s, idx)
                end
                notifyDirty(); BossOpsModal.Refresh()
            end,
        }
        refs.suspectCards[i] = { av = av, nm = nm, nt = nt, btn = pickBtn }
        susRow[#susRow + 1] = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 156, padding = 6, gap = 4,
            flexDirection = "column", alignItems = "center", justifyContent = "space-between",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "cell" }, av, nm, nt, pickBtn },
        }
    end
    refs.mysActiveView = UI.Column {
        width = "100%", gap = 6,
        children = {
            UI.Row { width = "100%", alignItems = "center", gap = 6, children = { refs.mysTitle, refs.mysProg, refs.clueBtn } },
            UI.Column { width = "100%", gap = 4, children = clueWidgets },
            UI.Row { width = "100%", gap = 6, children = susRow },
        },
    }
    local tab2View = UI.Column { width = "100%", children = { refs.mysEmptyView, refs.mysActiveView } }

    -- Tab 3: 主管水吧
    refs.mgrAvatar = UITheme.HDImage { src = "portraits/npc_suwanqing.png", width = 76, height = 76 }
    refs.mgrTitle = UI.Label { text = "苏晚晴值守状态", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, width = "100%" }
    refs.mgrSub = UI.Label { text = "打烊自动代收 85% 气泡", fontSize = 11, color = UITheme.C.cyan, width = "100%" }
    local mgrCard = UI.Panel {
        width = "100%", height = 98, padding = 8, gap = 8,
        flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell" },
            refs.mgrAvatar,
            UI.Column {
                flexGrow = 1, flexBasis = 0, gap = 4,
                children = { refs.mgrTitle, refs.mgrSub },
            },
        },
    }
    local stockRow = {}
    for i, g in ipairs(P2Data.BAR_GOODS) do
        local ico = UITheme.HDImage { src = g.icon, width = 44, height = 44 }
        local nm = UI.Label { text = g.key == "drinks" and "冷饮" or (g.key == "noodles" and "泡面" or "简餐"), fontSize = 11, fontWeight = "bold", color = UITheme.C.white }
        local qty = UI.Label { text = "存 0", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold }
        refs.stockCards[i] = { key = g.key, qty = qty }
        stockRow[#stockRow + 1] = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 104, padding = 6, gap = 4,
            flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "cell" }, ico, nm, qty },
        }
    end
    refs.restockAllBtn = UITheme.Button {
        text = "9折补齐", variant = "gold", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12,
        onClick = function()
            local s = GameEngine.state
            if s then CafeSim.RestockAll(s) end
            notifyDirty(); BossOpsModal.Refresh()
        end,
    }
    refs.autoToggleBtn = UITheme.Button {
        text = "自动补货:关", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 12,
        onClick = function()
            local s = GameEngine.state
            if s then CafeSim.ToggleAutoRestock(s) end
            notifyDirty(); BossOpsModal.Refresh()
        end,
    }
    local tab3View = UI.Column {
        width = "100%", gap = 10,
        children = {
            mgrCard,
            UI.Row { width = "100%", gap = 6, children = stockRow },
            UI.Row { width = "100%", gap = 8, children = { refs.restockAllBtn, refs.autoToggleBtn } },
        },
    }

    refs.tabViews = { tab1View, tab2View, tab3View }

    local card = UI.Panel {
        width = 344, padding = 8, gap = 8, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            heroStage,
            UI.Row { width = "100%", gap = 6, children = tabRowChildren },
            tab1View, tab2View, tab3View,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0, zIndex = 65,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, paddingVertical = 4,
        onClick = function() Audio.Play("wb_click"); BossOpsModal.Close() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function BossOpsModal.Refresh()
    local s = GameEngine.state
    if not s or s.phase ~= 2 or not s.p2 or not overlay_ then return end
    local p2 = s.p2

    if refs.closeBtn then
        if ModalNav.HasBack() then
            refs.closeBtn:SetLabel("‹ 返回")
            refs.closeBtn:SetStyle({ width = 56, fontSize = 11 })
        else
            refs.closeBtn:SetLabel("×")
            refs.closeBtn:SetStyle({ width = 36, fontSize = 15 })
        end
    end
    refs.bossTitleLbl:SetText(string.format("%s · 威望 %d", CafeSim.GetBossTitle(s), math.floor(p2.authority or 15)))
    if curTab_ == 1 then
        refs.heroArt:SetSource("gear/gear_box_gpu.png")
        refs.subNote:SetText("二手批发直装省成本")
    elseif curTab_ == 2 then
        refs.heroArt:SetSource("gear/gear_box_vault.png")
        refs.subNote:SetText(string.format("累计破案 %d 起", math.floor(p2.mysterySolvedCount or 0)))
    else
        refs.heroArt:SetSource("portraits/npc_suwanqing.png")
        refs.subNote:SetText(p2.suwanqingRetained and "晚晴留任主管中" or "水吧管家中心")
    end

    for i = 1, 3 do
        refs.tabBtns[i]:SetVariant(i == curTab_ and "gold" or "slate")
        refs.tabViews[i]:SetVisible(i == curTab_)
    end

    -- Tab 1
    local pb = p2.pendingBox
    refs.boxPickView:SetVisible(pb == nil)
    refs.boxResultView:SetVisible(pb ~= nil)
    if pb then
        refs.resIcon:SetSource(pb.icon or "gear/gear_gpu_pro.png")
        refs.resName:SetText(pb.name or "硬件")
        refs.resDesc:SetText(pb.desc or "")
        local canUpg = false
        if pb.upgradeKey then
            for _, u in ipairs(P2Data.UPGRADES) do
                if u.key == pb.upgradeKey and (p2.upgrades[u.key] or 1) < u.maxLv then
                    canUpg = true
                    break
                end
            end
        end
        refs.resInstallBtn:SetBtnDisabled(not canUpg)
        refs.resInstallBtn:SetLabel(canUpg and ("装机:" .. (pb.upgradeName or "升级")) or "已满/仅售")
        refs.resSellBtn:SetLabel("折现 +¥" .. tostring(pb.sellCash or 800))
    else
        local used = ((p2.hardBoxOpenedDay or 0) == (s.day or 1)) and (p2.hardBoxDayCount or 0) or 0
        local left = math.max(0, 3 - used)
        refs.boxQuotaLbl:SetText(string.format("今日余 %d/3 次 · 公账 %s", left, UITheme.FormatCash(State.GetCompanyCash(s))))
        for i = 1, 2 do
            local bc = refs.boxCards[i]
            bc.btn:SetBtnDisabled(left <= 0 or State.GetCompanyCash(s) < bc.cfg.cost)
            local insp = p2.boxInspect and p2.boxInspect[bc.cfg.id]
            local isInsp = insp and insp.day == (s.day or 1)
            if bc.hintL then
                bc.hintL:SetText(isInsp and insp.label or ((i == 1) and "先验成色再进货" or "高阶硬件先验批"))
                bc.hintL:SetFontColor(isInsp and UITheme.C.gold or UITheme.C.textSub)
            end
            if bc.inspectBtn then
                bc.inspectBtn:SetLabel(isInsp and "已验" or "验货")
                bc.inspectBtn:SetBtnDisabled(isInsp or left <= 0)
            end
        end
    end

    -- Tab 2
    local m = p2.mystery
    local mysteryDoneToday = ((p2.mysteryDay or 0) == (s.day or 1))
    refs.mysEmptyView:SetVisible(m == nil)
    refs.mysActiveView:SetVisible(m ~= nil)
    if refs.mysteryGenBtn then
        refs.mysteryGenBtn:SetLabel(mysteryDoneToday and "今日奇案已结案" or "接手奇案")
        refs.mysteryGenBtn:SetBtnDisabled(mysteryDoneToday or m ~= nil)
    end
    if m then
        local rev = m.revealedCount or 1
        refs.mysTitle:SetText(m.title or "奇案")
        refs.mysProg:SetText(string.format("线索 %d/%d", rev, #(m.clues or {})))
        refs.clueBtn:SetBtnDisabled(m.solved or m.failed or rev >= #(m.clues or {}))
        for i = 1, 3 do
            local txt = (i <= rev and m.clues[i]) or "待查监控..."
            refs.clueLabels[i]:SetText(tostring(i) .. ". " .. txt)
            refs.clueLabels[i]:SetFontColor(i <= rev and UITheme.C.text or UITheme.C.muted)
        end
        for i = 1, 3 do
            local sc = refs.suspectCards[i]
            local sup = m.suspects and m.suspects[i]
            if sup then
                sc.av:SetSource(sup.portrait or "portraits/patron_02.png")
                sc.nm:SetText(sup.name)
                sc.nt:SetText(sup.note or sup.seat or "")
                if m.solved or m.failed then
                    sc.btn:SetLabel(i == m.culpritIdx and "真凶" or "结束")
                    sc.btn:SetVariant(i == m.culpritIdx and "gold" or "slate")
                else
                    sc.btn:SetLabel("指认")
                    sc.btn:SetVariant("gold")
                end
            end
        end
    end

    -- Tab 3
    local hasMgr = CafeSim.HasAutoCashStaff(s)
    local canAuto = CafeSim.CanAutoRestock(s)
    if p2.suwanqingRetained then
        refs.mgrTitle:SetText("苏晚晴 · 留任主管(0薪)")
        refs.mgrSub:SetText("9折补货 · 打烊自动收85%账")
    elseif hasMgr then
        refs.mgrTitle:SetText("前台班长值守中")
        refs.mgrSub:SetText("打烊自动代收 85% 营业气泡")
    else
        refs.mgrTitle:SetText("暂无前台主管")
        refs.mgrSub:SetText("在「员工」聘店长/水吧解锁托管")
    end
    for _, sc in ipairs(refs.stockCards) do
        sc.qty:SetText("存 " .. tostring(math.floor(p2.barStock[sc.key] or 0)))
    end
    local affordable, cost, _, full = CafeSim.RestockQuote(s)
    refs.restockAllBtn:SetLabel(full and "库存充足" or ("9折补齐 ¥" .. cost))
    refs.restockAllBtn:SetBtnDisabled(not affordable)
    refs.restockAllBtn:SetDisabledHint(full and "各类库存均不少于30份" or "公账余额不足")
    refs.autoToggleBtn:SetLabel(p2.autoRestock and "自动补货:开" or "自动补货:关")
    refs.autoToggleBtn:SetVariant(p2.autoRestock and "cyan" or "slate")
    refs.autoToggleBtn:SetBtnDisabled(not canAuto)
end

function BossOpsModal.Open(tabIdx)
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    curTab_ = math.max(1, math.min(3, math.floor(tabIdx or 1)))
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    BossOpsModal.Refresh()
end

function BossOpsModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    ModalNav.Clear()
end

function BossOpsModal.IsOpen()
    return isOpen_
end

return BossOpsModal
