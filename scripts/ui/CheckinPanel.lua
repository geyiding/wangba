-- ============================================================================
-- CheckinPanel: 二阶段 7 日营业补给签到
--   * 顶部直接标明「今天第几天」与本轮进度，不再依赖同图绿勾判断状态
--   * 7 张日期卡分别呈现 已领 / 今日已签 / 今日可签 / 未到日期
--   * 领取沿用 CafeSim.ClaimCheckin（真实自然日锁 + 第7天后开启新一轮）
-- ============================================================================
local UI = require("urhox-libs/UI")
local T = require("ui/UITheme")
local Grid = require("ui/ModalGrid")
local ModalNav = require("ui/ModalNav")
local Engine = require("core/GameEngine")
local CafeSim = require("phase2/CafeSim")
local P2Data = require("config/Phase2Data")
local Audio = require("core/AudioService")

local Checkin = {}

---@class CheckinCard
---@field root Panel
---@field title Label
---@field chip Label
---@field amount Label
---@field name Label
---@field state Label

---@type CheckinCard[]
local days = {}
---@type table<string, Label>
local refs = {}
---@type Widget|nil
local panel
---@type Widget|nil
local summary
---@type function|nil
local dirty
---@type any
local claimBtn
---@type any
local closeBtn

---@type table<string, { bg: integer[], border: integer[], title: integer[], amount: integer[], name: integer[], hint: integer[], chip: string }>
local STYLES = {
    today = {
        bg = { 85, 69, 38, 248 }, border = { 252, 206, 86, 255 },
        title = { 255, 226, 134, 255 }, amount = { 252, 206, 86, 255 },
        name = { 246, 245, 242, 255 }, hint = { 252, 206, 86, 255 }, chip = "今日",
    },
    claimed = {
        bg = { 27, 39, 49, 235 }, border = { 116, 158, 144, 70 },
        title = { 189, 210, 214, 255 }, amount = { 138, 190, 168, 255 },
        name = { 172, 187, 201, 255 }, hint = { 138, 190, 168, 255 }, chip = "已领",
    },
    done = {
        bg = { 33, 66, 56, 248 }, border = { 116, 226, 158, 165 },
        title = { 205, 244, 218, 255 }, amount = { 116, 226, 158, 255 },
        name = { 212, 214, 222, 255 }, hint = { 116, 226, 158, 255 }, chip = "已签",
    },
    upcoming = {
        bg = { 22, 29, 44, 235 }, border = { 132, 155, 186, 46 },
        title = { 168, 180, 202, 255 }, amount = { 198, 209, 225, 255 },
        name = { 168, 178, 194, 255 }, hint = { 153, 165, 185, 255 }, chip = "",
    },
}

---@param day integer
---@return table
local function findReward(day)
    for _, rw in ipairs(P2Data.CHECKIN_REWARDS) do
        if rw.day == day then return rw end
    end
    return P2Data.CHECKIN_REWARDS[1]
end

---@param rw table
---@param state string
local function applyCardState(card, rw, state)
    local st = STYLES[state] or STYLES.upcoming
    local hint = state == "claimed" and "已领取"
        or (state == "done" and "今天已领"
            or (state == "today" and "可领取" or "未到日期"))
    card.root:SetStyle({ backgroundColor = st.bg, borderColor = st.border })
    card.title:SetText(string.format("第%d天", rw.day))
    card.title:SetFontColor(st.title)
    card.chip:SetText(st.chip)
    card.chip:SetFontColor(st.hint)
    card.amount:SetText(string.format("¥%d", rw.cash))
    card.amount:SetFontColor(st.amount)
    card.name:SetText(rw.label)
    card.name:SetFontColor(st.name)
    card.state:SetText(hint)
    card.state:SetFontColor(st.hint)
end

local function refresh()
    local s = Engine.state
    if not s or not s.p2 or not panel or not summary then return end
    local p2 = s.p2
    local streak = math.floor(tonumber(p2.checkinStreak) or 0)
    if streak < 0 then streak = 0 end
    streak = streak % 7
    -- 第7天已领完且跨入下一自然日时，streak=7 要展示新周期的第1天。
    local canClaim = CafeSim.CanClaimCheckinToday(s)
    local nextDay = streak % 7 + 1
    local todayDay, completed, displayStreak
    if canClaim then
        todayDay = nextDay
        completed = (streak >= 7) and 0 or streak
        displayStreak = completed
    else
        todayDay = (streak >= 1) and streak or 1
        completed = (streak >= 1) and streak or 0
        displayStreak = completed
    end
    local todayReward = findReward(todayDay)
    local nextReward = findReward(nextDay)

    local accent = canClaim and T.C.gold or T.C.green
    summary:SetStyle({
        backgroundColor = canClaim and { 82, 67, 39, 238 } or { 30, 62, 54, 238 },
        borderColor = canClaim and { 252, 206, 86, 135 } or { 116, 226, 158, 115 },
    })
    refs.badgeDay:SetText(string.format("第 %d 天", todayDay))
    refs.badgeDay:SetFontColor(accent)
    refs.badgeSub:SetText(canClaim and "今日可签到" or "今日已签到")
    refs.badgeSub:SetFontColor(accent)
    refs.progress:SetText(string.format("本轮进度  %d/7 天", completed))
    if canClaim then
        refs.rewardLine:SetText(string.format("今日奖励  +¥%d", todayReward.cash))
        refs.rewardLine:SetFontColor(T.C.gold)
        local extra = todayReward.rep and string.format(" · 口碑 +%.2f★", todayReward.rep) or ""
        refs.nextLine:SetText(todayReward.label .. extra)
        refs.nextLine:SetFontColor(T.C.textSub)
    else
        refs.rewardLine:SetText(string.format("今日已领  +¥%d", todayReward.cash))
        refs.rewardLine:SetFontColor(T.C.green)
        local nextTxt = displayStreak >= 7
            and string.format("明天开启新一轮 第1天 · %s", nextReward.label)
            or string.format("明天可签 第%d天 · %s", nextDay, nextReward.label)
        refs.nextLine:SetText(nextTxt)
        refs.nextLine:SetFontColor(T.C.textSub)
    end

    for day = 1, #P2Data.CHECKIN_REWARDS do
        local rw = P2Data.CHECKIN_REWARDS[day]
        local card = days[day]
        if card and rw then
            local state
            if canClaim then
                if rw.day == todayDay then
                    state = "today"
                elseif rw.day <= completed then
                    state = "claimed"
                else
                    state = "upcoming"
                end
            else
                if rw.day == todayDay then
                    state = "done"
                elseif rw.day < todayDay then
                    state = "claimed"
                else
                    state = "upcoming"
                end
            end
            applyCardState(card, rw, state)
        end
    end

    if claimBtn then
        claimBtn:SetLabel(canClaim and string.format("立即签到 · 领 ¥%d", todayReward.cash) or "今日已签到")
        claimBtn:SetVariant(canClaim and "gold" or "slate")
        claimBtn:SetBtnDisabled(not canClaim)
    end
    if closeBtn then
        closeBtn:SetLabel(ModalNav.HasBack() and "‹ 返回" or "关闭")
    end
end

---@param day integer
---@param rw table
---@return CheckinCard
local function makeCard(day, rw)
    local title = UI.Label {
        id = "ck_dayTitle" .. day, text = string.format("第%d天", day),
        fontSize = 12, fontWeight = "bold", color = T.C.text,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    local chip = UI.Label {
        id = "ck_dayChip" .. day, text = "",
        fontSize = 9.5, fontWeight = "bold", color = T.C.textSub,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    local amount = UI.Label {
        id = "ck_dayAmount" .. day, text = string.format("¥%d", rw.cash),
        fontSize = 16, fontWeight = "bold", color = T.C.text,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    local name = UI.Label {
        id = "ck_dayReward" .. day, text = rw.label,
        fontSize = 10.5, color = T.C.textSub,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    local state = UI.Label {
        id = "ck_dayState" .. day, text = "",
        fontSize = 10, color = T.C.textDim,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    local root = UI.Panel {
        id = "ck_day" .. day,
        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 92,
        paddingHorizontal = 5, paddingVertical = 6, gap = 1,
        flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderRadius = 10, borderWidth = 1,
        backgroundColor = STYLES.upcoming.bg, borderColor = STYLES.upcoming.border,
        overflow = "visible",
        children = {
            UI.Row {
                width = "100%", height = 16, flexShrink = 0, alignItems = "center",
                justifyContent = "center", gap = 3,
                children = { title, chip },
            },
            amount,
            name,
            state,
        },
    }
    return { root = root, title = title, chip = chip, amount = amount, name = name, state = state }
end

local function claim()
    local s = Engine.state
    if not s or not panel or not panel:IsVisible() or not Grid.IsOpen() then return end
    if not CafeSim.CanClaimCheckinToday(s) then
        refresh()
        return
    end
    local ok = CafeSim.ClaimCheckin(s)
    refresh()
    if ok and dirty then dirty() end
end

local function build()
    refs.title = UI.Label {
        id = "ck_title", text = "7日营业补给签到",
        fontSize = 18, fontWeight = "bold", color = T.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local topClose = T.Button {
        id = "ck_topClose", text = "×", variant = "slate", accent = "cyan",
        width = 32, height = 32, fontSize = 16, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            Grid.Close()
        end,
    }

    refs.badgeDay = UI.Label {
        id = "ck_badgeDay", text = "第 1 天", fontSize = 22, fontWeight = "bold", color = T.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.badgeSub = UI.Label {
        id = "ck_badgeSub", text = "今日可签到", fontSize = 10.5, fontWeight = "bold", color = T.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.progress = UI.Label {
        id = "ck_progress", text = "本轮进度  0/7 天", fontSize = 13, fontWeight = "bold", color = T.C.text,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.rewardLine = UI.Label {
        id = "ck_rewardLine", text = "今日奖励  +¥80", fontSize = 12.5, fontWeight = "bold", color = T.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.nextLine = UI.Label {
        id = "ck_nextLine", text = "开机礼包", fontSize = 11, color = T.C.textSub,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    summary = UI.Panel {
        id = "ck_summary", width = "100%", height = 82, flexShrink = 0,
        paddingHorizontal = 12, gap = 10, flexDirection = "row", alignItems = "center",
        borderRadius = 12, borderWidth = 1,
        backgroundColor = { 82, 67, 39, 238 }, borderColor = { 252, 206, 86, 135 },
        children = {
            UI.Column {
                width = 78, flexShrink = 0, alignItems = "center", justifyContent = "center", gap = 2,
                children = { refs.badgeDay, refs.badgeSub },
            },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3,
                children = { refs.progress, refs.rewardLine, refs.nextLine },
            },
        },
    }

    local gridRows = {}
    for r = 1, 3 do
        local cols = {}
        for col = 1, 3 do
            local idx = (r - 1) * 3 + col
            local rw = P2Data.CHECKIN_REWARDS[idx]
            if rw then
                local card = makeCard(idx, rw)
                days[idx] = card
                cols[col] = card.root
            else
                cols[col] = UI.Panel {
                    flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 92,
                    borderWidth = 0, backgroundColor = T.C.transparent, pointerEvents = "none",
                }
            end
        end
        gridRows[r] = UI.Row { width = "100%", height = 92, flexShrink = 0, gap = 6, children = cols }
    end
    local grid = UI.Column { width = "100%", height = 288, flexShrink = 0, gap = 6, children = gridRows }

    closeBtn = T.Button {
        id = "ck_closeBtn", text = "关闭", variant = "slate",
        width = 96, height = 40, fontSize = 15, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            if ModalNav.HasBack() then
                ModalNav.Back(function() Grid.Close() end)
            else
                Grid.Close()
            end
        end,
    }
    claimBtn = T.Button {
        id = "ck_claimBtn", text = "", variant = "gold",
        flexGrow = 1, flexBasis = 0, height = 40, fontSize = 15, paddingHorizontal = 4,
        onClick = claim,
    }

    return UI.Panel {
        id = "ck_panel", width = 348, height = 504, padding = 16, gap = 10,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = T.C.transparent,
        onClick = function() end,
        children = {
            T.NineSlice { preset = "panel" },
            UI.Row {
                width = "100%", height = 32, flexShrink = 0, alignItems = "center", gap = 6,
                children = { refs.title, topClose },
            },
            summary,
            grid,
            UI.Row {
                width = "100%", height = 40, flexShrink = 0, gap = 10, alignItems = "center",
                children = { closeBtn, claimBtn },
            },
        },
    }
end

---@param onDirty function|nil
function Checkin.Open(onDirty)
    dirty = onDirty
    panel = panel or build()
    Grid.Open({ panel = panel, refresh = refresh })
end

return Checkin
