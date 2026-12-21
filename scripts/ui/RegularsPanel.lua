local UI = require("urhox-libs/UI")
local Theme = require("ui/UITheme")
local Audio = require("core/AudioService")
local Save = require("core/SaveService")
local Regulars = require("phase2/Regulars")

local Panel = {}

function Panel.Build(stateRef, onBack, backText, close)
    local function label(size, color, bold)
        return UI.Label { text = "", fontSize = size, color = color, fontWeight = bold and "bold" or "normal",
            width = "100%", whiteSpace = "nowrap" }
    end
    local title = label(16, Theme.C.gold, true)
    local message = label(12, Theme.C.cyan)
    local hint = label(12, Theme.C.textSub)
    local history = label(12, Theme.C.white)
    local rows = {}
    local refresh
    local nights, confirm = 1, false
    local function changed(s)
        Audio.Play("wb_click")
        Save.MarkDirty(s, true)
        confirm = false
        refresh(s)
    end
    local function row(id)
        local name = label(14, Theme.C.white, true)
        local terms = label(12, Theme.C.gold)
        local odds = label(11.5, Theme.C.cyan)
        local btn = Theme.Button {
            text = "留座", variant = "cyan", width = 78, height = 40, fontSize = 12, paddingHorizontal = 2,
            onClick = function()
                local s = stateRef()
                if Regulars.Reserve(s, id, nights) then changed(s) else refresh(s) end
            end,
        }
        local state = label(12, Theme.C.gold, true)
        state:SetStyle({ textAlign = "center" })
        rows[id] = { name = name, terms = terms, odds = odds, btn = btn, state = state }
        return UI.Row {
            width = "100%", height = 104, alignItems = "center", paddingHorizontal = 7, gap = 7,
            children = {
                Theme.NineSlice { preset = "cell" },
                Theme.HDImage { src = "portraits/buddy_" .. id .. ".png", width = 82, height = 82 },
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 6, children = { name, terms, odds } },
                UI.Column { width = 78, children = { btn, state } },
            },
        }
    end
    local toggle = Theme.Button {
        text = "改订三晚", variant = "slate", flexGrow = 1, flexBasis = 0, height = 40, fontSize = 12,
        onClick = function()
            local s = stateRef()
            local status = Regulars.Status(s)
            if status.canCancel then
                if confirm and Regulars.Cancel(s) then nights = 1; changed(s); return end
                confirm = true
            elseif status.canBook and status.long then
                nights = nights == 1 and 3 or 1
            end
            Audio.Play("wb_click")
            refresh(s)
        end,
    }
    local back = Theme.Button {
        text = backText, variant = "slate", flexGrow = 1, flexBasis = 0, height = 40, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            if confirm then confirm = false; refresh(stateRef()) else onBack() end
        end,
    }
    local panel = UI.Column {
        width = "100%", gap = 10, visible = false,
        children = {
            UI.Row { width = "100%", alignItems = "center", children = {
                UI.Column { flexGrow = 1, flexBasis = 0, children = { title } },
                Theme.Button { text = "×", variant = "slate", width = 40, height = 36, fontSize = 16,
                    paddingHorizontal = 0, onClick = function() Audio.Play("wb_click"); close() end },
            } },
            message, row("ajie"), row("dapeng"), hint, history,
            UI.Row { width = "100%", gap = 8, children = { back, toggle } },
        },
    }
    refresh = function(s)
        local st = Regulars.Status(s)
        local trial = s.phase == 1
        local done = s.pandian.regulars.doneDay == s.day
        if not st.canCancel then confirm = false end
        title:SetText(trial and "试经营 · 大厅五连座" or "熟客留座 · 大厅五连座")
        local status = "19点前可改约 · 今起" .. nights .. "晚"
        if st.id then
            status = (st.id == "ajie" and "阿杰" or "大鹏") .. "已订 · 剩" .. st.nights .. "晚"
                .. (done and "（明晚继续）" or (st.locked and " · 已锁座" or " · 19点锁座"))
        elseif not st.open then status = "大厅暂停营业"
        elseif st.locked then status = "今晚已截止，明天再约" end
        message:SetText(confirm and "取消剩余全部晚次？" or status)
        local visit = not trial and not done and s.p2.daily.regularVisit
        for id, refs in pairs(rows) do
            local o = Regulars.Offer(s, id)
            local selected = st.id == id
            refs.name:SetText(id == "ajie" and "阿杰 · 搬砖队" or "大鹏 · 开黑队")
            refs.terms:SetText(string.format("%d至23点  %s¥%d", o.hour, trial and "提成" or "包价", trial and o.commission or o.total))
            refs.odds:SetText(selected and visit and ("已收¥" .. visit.revenue)
                or string.format("%s · %d%%到店", o.reason, o.chance))
            refs.btn:SetVisible(st.canBook)
            refs.state:SetVisible(not st.canBook)
            refs.state:SetText(selected and (visit and (visit.backup and "小刘补位" or "已入座")
                or (st.locked and not done and "待接待" or "已预订")) or "")
            refs.btn:SetLabel("订" .. nights .. "晚")
            refs.btn:SetBtnDisabled(not st.canBook)
        end
        local current = st.id and Regulars.Offer(s, st.id)
        local tip = "19点起留座，到店消费才算留存"
        if trial then
            tip = st.deputy and "22点接待 · 多开或睡觉时小刘代班" or "22点接待 · 保持清醒且单开，或顶夜班"
        elseif current and current.attacked and not done then
            tip = "星耀抢客中：留座并到店才算击退"
        elseif st.id == "ajie" then tip = "19点到店，五台连坐四小时"
        elseif s.p2.xiaoliuManager then tip = "19点起留座，大鹏不到由小刘补位" end
        hint:SetText(tip)
        local nextStep = st.last or (st.long and "连订三晚，后两晚到店率加15点" or "持股20%可连订三晚，小刘好感40可代班")
        if current and current.attacked and not done then
            nextStep = current.defended and "反制生效，包场结束后计入击退"
                or (st.id == "ajie" and "夜宵会员礼可稳住阿杰" or "主播表演赛可稳住大鹏")
        end
        if visit then nextStep = visit.backup and "候补按每台每小时¥6结算" or "包场款按小时计入公账" end
        history:SetText(nextStep)
        back:SetLabel(confirm and "保留预约" or backText)
        toggle:SetLabel(st.id and (confirm and "确认取消" or "取消余约") or (nights == 1 and "改订三晚" or "改订一晚"))
        toggle:SetBtnDisabled(not st.canCancel and not (st.canBook and st.long))
    end
    return {
        root = panel, refresh = refresh,
        open = function() nights, confirm = 1, false; panel:SetVisible(true); refresh(stateRef()) end,
    }
end

return Panel
