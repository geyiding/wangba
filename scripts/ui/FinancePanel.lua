local UI = require("urhox-libs/UI")
local T = require("ui/UITheme")
local Grid = require("ui/ModalGrid")
local ModalNav = require("ui/ModalNav")
local Engine = require("core/GameEngine")
local State = require("core/State")
local Audio = require("core/AudioService")
local Finance = require("phase2/Finance")
local PD = require("phase1/PanDian")

local Panel = {}
local plans = { "retain", "normal", "growth" }
local tabs = { "分红", "垫付", "收回" }
local amounts = { "¥1,000", "¥5,000", "全部" }
local refs = { tabs = {}, choices = {} }
local panel, dirty
local tab, choice, amount
local fmt = T.FormatCash

local function selectTab(i)
    tab, choice = i, 1
    if i == 1 then
        for n, key in ipairs(plans) do
            if Finance.Plan(Engine.state) == Finance.plans[key] then choice = n end
        end
    end
end

local function refresh()
    local s = Engine.state
    local pd = s.pandian
    local company = State.GetCompanyCash(s)
    local available, reserve = Finance.Available(s)
    local loan = s.p2.ownerLoan or 0
    local policy = tab == 1
    local repay = tab == 3
    refs.personal:SetText("个人  " .. fmt(s.cash))
    refs.company:SetText("公账  " .. fmt(company))
    for i, key in ipairs(plans) do
        refs.tabs[i]:SetVariant(i == tab and "cyan" or "slate")
        local btn = refs.choices[i]
        btn:SetLabel(policy and Finance.plans[key].name or amounts[i])
        btn:SetVariant(i == choice and "cyan" or "slate")
        btn:SetBtnDisabled(policy and pd.planLocked and i ~= choice)
    end
    local disabled, action
    if policy then
        local plan = Finance.plans[plans[choice]]
        local left = math.max(1, PD.DIVIDEND_CYCLE_DAYS - pd.dividendDays)
        local pay = Finance.Dividend(s, pd.dividendPeriodProfit, plan)
        local price = math.max(1, pd.pricePerShare)
        local qty = math.min(100 - pd.sharePct, math.floor((s.cash + pay) / price))
        refs.status:SetText(string.format("持股 %d%%  ·  %d 天后结算  ·  当前%s", pd.sharePct, left, Finance.Plan(s).name))
        refs.value:SetText("按当前利润可分  " .. fmt(pay))
        refs.effect:SetText("派息后公账 " .. fmt(company - pay) .. (pd.sharePct < 100 and ("  ·  个人可买 " .. qty .. "%") or ""))
        if pay < math.floor(math.max(0, pd.dividendPeriodProfit) * plan.percent * pd.sharePct / 10000) then
            refs.note:SetText("派息受限：需留 " .. fmt(reserve) .. " 周转")
        else
            refs.note:SetText(string.format("绩效30%%先提 · 余利%d%%派息", plan.percent))
        end
        disabled = pd.planLocked or plan == Finance.Plan(s)
        action = pd.planLocked and "本期已定" or (disabled and "当前方案" or "锁定本期")
    else
        local limit = math.max(0, math.floor(repay and math.min(loan, available) or s.cash))
        amount = math.min(limit, choice == 1 and 1000 or choice == 2 and 5000 or limit)
        local delta = repay and -amount or amount
        refs.status:SetText("未还垫款 " .. fmt(loan) .. "  ·  周转预留 " .. fmt(reserve))
        refs.value:SetText((repay and "收回  ¥" or "垫付  ¥") .. amount)
        refs.effect:SetText("转后个人 " .. fmt(s.cash - delta) .. "  ·  公账 " .. fmt(company + delta))
        disabled = amount == 0
        action = repay and "确认收回" or "确认垫付"
        local note = repay and "只归还个人垫款，不动周转金" or "个人转入公账周转，可原额收回"
        if disabled then
            note = repay and (loan == 0 and "目前没有未还垫款" or "公账需先留足周转金") or "个人余额不足"
        end
        refs.note:SetText(note)
    end
    if refs.guide then
        refs.guide:SetText(tab == 1 and "公账管经营 · 利润按方案分红 · 垫款可收回"
            or (tab == 2 and "垫付从个人转入公账，后续可在「收回」原额取回"
                or "只收回老板垫款；公司利润靠每5日分红发放"))
    end
    if refs.closeBtn then
        refs.closeBtn:SetLabel(ModalNav.HasBack() and "‹ 返回" or "关闭")
    end
    refs.ok:SetLabel(action)
    refs.ok:SetBtnDisabled(disabled)
end

local function confirm()
    local s = Engine.state
    if not Grid.IsOpen() or not panel:IsVisible() or s.phase ~= 2 then return end
    local ok
    if tab == 1 then
        ok = Finance.Select(s, plans[choice])
    else
        ok = Finance.Transfer(s, tab == 3, amount)
    end
    if ok then
        Audio.Play(tab == 1 and "wb_click" or "wb_cash")
        Grid.Close()
        dirty()
    else
        refresh()
    end
end

local function build()
    local function label(id, size, color)
        refs[id] = UI.Label { text = "", fontSize = size, color = color, textAlign = "center",
            flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap" }
        return refs[id]
    end
    local function row(h, children)
        return UI.Row { width = "100%", height = h, gap = 6, alignItems = "center", children = children }
    end
    local function button(id, text, cb, variant)
        return T.Button { id = "fin_" .. id, text = text, height = 40, fontSize = 16,
            flexBasis = 0, flexGrow = 1, paddingHorizontal = 3, variant = variant, onClick = cb }
    end
    for i, name in ipairs(tabs) do
        refs.tabs[i] = button("tab" .. i, name, function()
            if i ~= tab then selectTab(i); refresh(); Audio.Play("wb_click") end
        end)
        refs.choices[i] = button("pick" .. i, "", function()
            if i ~= choice then choice = i; refresh(); Audio.Play("wb_click") end
        end)
    end
    refs.ok = button("ok", "", confirm, "gold")
    refs.closeBtn = button("close", "关闭", function()
        Audio.Play("wb_click")
        if ModalNav.HasBack() then
            ModalNav.Back(function() Grid.Close() end)
        else
            Grid.Close()
        end
    end)
    return UI.Panel {
        id = "fin_panel", width = 348, height = 414, padding = 16, gap = 7,
        flexDirection = "column", backgroundColor = T.C.transparent, onClick = function() end,
        children = {
            T.NineSlice { preset = "panel" },
            row(36, {
                T.HDImage { src = "Textures/icons/cafe/cashdesk.jpg", width = 36, height = 36 },
                UI.Label { text = "股东资金", fontSize = 20, color = T.C.gold, fontWeight = "bold" },
            }),
            row(28, { label("personal", 17, T.C.gold), label("company", 17, T.C.cyan) }),
            row(20, { label("guide", 12, T.C.textSub) }),
            row(40, refs.tabs),
            row(24, { label("status", 15, T.C.textSub) }),
            row(40, refs.choices),
            row(34, { label("value", 21, T.C.green) }),
            row(23, { label("effect", 16, T.C.cyan) }),
            row(23, { label("note", 15, T.C.textSub) }),
            row(40, { refs.closeBtn, refs.ok }),
        },
    }
end

function Panel.Open(onDirty)
    dirty = onDirty
    panel = panel or build()
    selectTab(1)
    Grid.Open({ panel = panel, refresh = refresh })
end

return Panel
