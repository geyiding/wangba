-- ============================================================================
-- MultiOpenModal: 多开数量选择弹窗
--   点击「启动」时若该游戏支持多开（multiMode == "multi"），弹出此窗让玩家选 1~N 开，
--   免去「开一个 → 再点一次 → 再点一次」的重复操作。单开/独占类游戏不弹。
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local Audio = require("core/AudioService")
local Work = require("phase1/Work")
local Games = require("config/Games")

local MultiOpenModal = {}

local overlay_ = nil
local isOpen_ = false
local onConfirmCb_ = nil

---@class MultiOpenRow
---@field panel table
---@field lbl table
---@field bg table
---@field count integer

---@type { title: table?, sub: table?, rows: MultiOpenRow[]? }
local refs = {
    title = nil,
    sub = nil,
    rows = nil,
}

-- 各游戏 maxSame 最大为 5（梦幻东游支持 1~5 开），行数按真实上限建，不用时隐藏
local MAX_CHOICES = 5

--- 计算当前可开的数量范围：返回 minOpen, maxOpen, g, blockReason
local function computeRange(s, key, extraOpts)
    local g = Games.Get(key)
    if not g then return nil end
    if g.multiMode ~= "multi" then return nil end

    local ok, reason = Work.CanOpenWindow(s, key, extraOpts)
    if not ok then return nil, nil, nil, reason end

    local cap = g.maxSame or 1
    local curSame = Work.CountWindows(s, key)
    local maxWin = Work.GetMaxWindows(s)
    local curTotal = Work.CountWindows(s)
    local bySame = cap - curSame
    local byTotal = maxWin - curTotal
    local maxOpen = math.min(bySame, byTotal)
    if maxOpen <= 0 then return nil, nil, nil, "窗口数已达上限" end
    return 1, maxOpen, g
end

local function buildOptionRow(idx, count, maxOpen, g)
    local lbl = UI.Label {
        text = "", fontSize = 14, fontWeight = "normal", color = UITheme.C.text,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
        pointerEvents = "none",
    }
    local bg = UITheme.NineSlice { preset = "cell" }
    local row
    local panel = UI.Panel {
        width = "100%", height = 42, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        alignItems = "center", justifyContent = "center",
        onClick = function()
            if row and row._disabled then
                Audio.Play("wb_click")
                State.Toast(row._hint or "现金不足")
                return
            end
            Audio.Play("wb_click")
            local cb = onConfirmCb_
            MultiOpenModal.Close()
            if cb then cb(count) end
        end,
        children = { bg, lbl },
    }
    row = { panel = panel, lbl = lbl, bg = bg, count = count, _disabled = false, _hint = nil }
    return row
end

function MultiOpenModal.Build()
    local rows = {}
    for i = 1, MAX_CHOICES do
        rows[i] = buildOptionRow(i, i, MAX_CHOICES, nil)
    end
    refs.rows = rows

    local listKids = {}
    for i = 1, MAX_CHOICES do listKids[i] = rows[i].panel end

    refs.title = UI.Label {
        text = "开几个窗口？", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
        pointerEvents = "none",
    }
    refs.sub = UI.Label {
        text = "", fontSize = 12, color = UITheme.C.textSub,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
        pointerEvents = "none",
    }

    local cancelBtn = UITheme.Button {
        text = "取消", variant = "slate", width = "100%", height = 38, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            MultiOpenModal.Close()
        end,
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 70, backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        children = {
            UI.Panel {
                width = "86%", maxWidth = 400, padding = 16, gap = 10,
                flexDirection = "column", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    refs.title,
                    refs.sub,
                    UI.Column {
                        width = "100%", gap = 6,
                        children = listKids,
                    },
                    cancelBtn,
                },
            },
        },
    }
    overlay_:SetVisible(false)
    return overlay_
end

--- 打开数量选择。onConfirm(count) 由调用方执行真正的开窗
--- 返回 false 表示不需要弹窗（单开类 / 当前不可开），调用方应直接走原逻辑
function MultiOpenModal.TryOpen(s, key, extraOpts, onConfirm)
    local minOpen, maxOpen, g = computeRange(s, key, extraOpts)
    if not minOpen or maxOpen <= 1 then
        return false
    end
    if not overlay_ then return false end

    onConfirmCb_ = onConfirm
    refs.title:SetText(string.format("《%s》开几个？", g.short or g.name or "游戏"))

    local isAccount = (key == "account")
    local owned = (s and s.p1 and s.p1.accountTeams) or 0
    local curTotal = Work.CountWindows(s, key)
    local rows = refs.rows
    local shown = math.min(maxOpen, MAX_CHOICES)
    for i = 1, MAX_CHOICES do
        local r = rows[i]
        if i <= shown then
            r.panel:SetVisible(true)
            r._disabled = false
            r._hint = nil
            local tag
            local isGold = (i == shown)
            if isAccount then
                local needNew = math.max(0, (curTotal + i) - owned)
                local batchCost = (needNew > 0) and select(1, Work.GetAccountBuyCost(s, needNew)) or 0
                if needNew == 0 then
                    tag = string.format("%d开 · 已购免费", i)
                else
                    tag = string.format("%d开 · %s%d号 ¥%d", i, owned > 0 and "补" or "买", needNew, batchCost)
                end
                if batchCost > (s and s.cash or 0) then
                    r._disabled = true
                    r._hint = string.format("%d开需 ¥%d，现金不足", i, batchCost)
                    isGold = false
                end
            else
                tag = (i == 1 and "单开 · 最稳")
                    or (i == shown and string.format("%d开 · 效率拉满", i))
                    or string.format("%d开", i)
            end
            r.lbl:SetText(tag)
            r.lbl:SetFontColor(r._disabled and UITheme.C.textDim or (isGold and UITheme.C.gold or UITheme.C.text))
        else
            r.panel:SetVisible(false)
        end
    end

    refs.sub:SetText(isAccount
        and string.format("已开 %d · 已有 %d 号 · 再开最多 %d 窗", curTotal, owned, maxOpen)
        or string.format("已开 %d 个 · 本次最多再开 %d 个", curTotal, maxOpen))

    isOpen_ = true
    overlay_:SetVisible(true)
    Audio.Play("wb_click")
    return true
end

function MultiOpenModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    onConfirmCb_ = nil
end

function MultiOpenModal.IsOpen()
    return isOpen_
end

return MultiOpenModal
