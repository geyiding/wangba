-- ============================================================================
-- RivalWarModal: Ch7「星耀连锁商战」（价格战反制 / 口碑压制 / 最终收购）
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local P2Data = require("config/Phase2Data")
local Competitor = require("phase2/Competitor")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")
local RegularsPanel = require("ui/RegularsPanel")

local RivalWarModal = {}

local overlay_ = nil
local isOpen_ = false
local onDirtyCb_ = nil

local refs = {
    threatLbl = nil,
    statusLbl = nil,
    cards = {},
}

local function notifyDirty()
    if onDirtyCb_ then onDirtyCb_() end
end

function RivalWarModal.Build(onDirty)
    onDirtyCb_ = onDirty

    refs.threatLbl = UI.Label { text = "威胁 45 · 击退 0/3", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, width = "100%" }
    refs.statusLbl = UI.Label { text = "价格战: 无 · 水军: 无", fontSize = 11, color = UITheme.C.cyan, width = "100%" }

    local closeBtn = UITheme.Button {
        id = "rivalCloseBtn",
        text = "×", variant = "slate", width = 36, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            if ModalNav.HasBack() then
                ModalNav.Back(function() RivalWarModal.Close() end)
            else
                RivalWarModal.Close()
            end
        end,
    }
    refs.closeBtn = closeBtn
    local backBtn = ModalNav.CreateBackButton(function() RivalWarModal.Close() end, { id = "rivalNavBack", always = true })

    refs.booking = RegularsPanel.Build(function() return GameEngine.state end, function()
        refs.booking.root:SetVisible(false)
        refs.war:SetVisible(true)
        RivalWarModal.Refresh()
    end, "星耀商战", RivalWarModal.Close)
    refs.bookingBtn = UITheme.Button {
        text = "熟客留座", variant = "cyan", width = "100%", height = 34, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            refs.war:SetVisible(false)
            refs.booking.open()
        end,
    }
    local heroStage = UI.Panel {
        width = "100%", height = 140, padding = 8, gap = 8,
        flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "hero" },
            UITheme.HDImage { src = "portraits/boss_03.png", width = 124, height = 124 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", justifyContent = "space-between",
                children = {
                    UI.Row {
                        width = "100%", alignItems = "center", justifyContent = "space-between",
                        children = {
                            UI.Label { text = "星耀商战", fontSize = 16, fontWeight = "bold", color = UITheme.C.white },
                            UI.Row { gap = 6, alignItems = "center", children = { backBtn, closeBtn } },
                        },
                    },
                    UI.Column {
                        width = "100%", gap = 4,
                        children = {
                            refs.threatLbl,
                            refs.statusLbl,
                        },
                    },
                    refs.bookingBtn,
                },
            },
        },
    }

    local rows = { {}, {} }
    for idx, act in ipairs(P2Data.RIVAL_ACTIONS or {}) do
        local rowIdx = (idx <= 2) and 1 or 2
        local btn = UITheme.Button {
            text = (idx == 4) and "全网收购" or ("出招 " .. UITheme.FormatCash(act.cost)),
            variant = (idx == 4) and "gold" or "cyan",
            width = "100%", height = 30, fontSize = 11,
            onClick = function()
                local s = GameEngine.state
                if s then Competitor.ExecuteAction(s, act.id) end
                notifyDirty(); RivalWarModal.Refresh()
            end,
        }
        local fxL = UI.Label { text = act.desc, fontSize = 10, color = UITheme.C.textSub, width = "100%", minHeight = 26, textAlign = "center", whiteSpace = "normal", overflow = "hidden" }
        refs.cards[idx] = { cfg = act, btn = btn, fxL = fxL }
        local rList = rows[rowIdx]
        rList[#rList + 1] = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 148, padding = 7, gap = 4,
            flexDirection = "column", alignItems = "center", justifyContent = "space-between",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UITheme.HDImage { src = act.icon, width = 52, height = 52 },
                UI.Label { text = act.name, fontSize = 12, fontWeight = "bold", color = UITheme.C.white, width = "100%", textAlign = "center" },
                fxL,
                btn,
            },
        }
    end

    refs.war = UI.Column {
        width = "100%", gap = 8, children = {
            heroStage,
            UI.Row { width = "100%", gap = 6, children = rows[1] },
            UI.Row { width = "100%", gap = 6, children = rows[2] },
        },
    }
    local card = UI.Panel {
        width = 344, padding = 8, gap = 8, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            refs.war, refs.booking.root,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0, zIndex = 65,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, paddingVertical = 4,
        onClick = function() Audio.Play("wb_click"); RivalWarModal.Close() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function RivalWarModal.Refresh()
    local s = GameEngine.state
    if not s or s.phase ~= 2 or not overlay_ then return end
    if refs.closeBtn then
        if ModalNav.HasBack() then
            refs.closeBtn:SetLabel("‹ 返回")
            refs.closeBtn:SetStyle({ width = 56, fontSize = 11 })
        else
            refs.closeBtn:SetLabel("×")
            refs.closeBtn:SetStyle({ width = 36, fontSize = 15 })
        end
    end
    if refs.booking.root:IsVisible() then refs.booking.refresh(s); return end
    local snap = Competitor.GetSnapshot(s)
    local comp = (s.p2 and s.p2.competitor) or {}
    local actedToday = ((comp.actionDay or 0) == (s.day or 1))
    local ajie = Competitor.Target(s, "ajie")
    local dapeng = Competitor.Target(s, "dapeng")
    refs.bookingBtn:SetLabel((ajie or dapeng) and "去留座 · 到店计击退" or "熟客留座")
    local lockedBeforeCh7 = ((s.chapter or 5) < 7) and (not snap.active) and (not snap.acquired)
    if snap.acquired then
        if refs.threatLbl then
            refs.threatLbl:SetText("✓ 已吞并 · 日分红 ¥2,200")
            refs.threatLbl:SetFontColor(UITheme.C.green)
        end
        if refs.statusLbl then refs.statusLbl:SetText("星耀馆已改为极速分店") end
    elseif lockedBeforeCh7 then
        if refs.threatLbl then
            refs.threatLbl:SetText("未开业 · 筹备中")
            refs.threatLbl:SetFontColor(UITheme.C.cyan)
        end
        if refs.statusLbl then
            refs.statusLbl:SetText(string.format("网吧Lv.%d/4且口碑%.1f/4.2★开启", math.floor((s.p2 and s.p2.level) or 1), (s.p2 and s.p2.reputation) or 3.0))
        end
    else
        if refs.threatLbl then
            refs.threatLbl:SetText(string.format("威胁 %d/100 · 击退 %d/3 次", snap.threat, snap.countered))
            refs.threatLbl:SetFontColor(snap.threat <= 25 and UITheme.C.green or UITheme.C.gold)
        end
        local pw = snap.priceWarDays > 0 and ("阿杰·低价" .. snap.priceWarDays .. "天") or "无价格战"
        local rv = snap.reviewAttackDays > 0 and ("大鹏·差评" .. snap.reviewAttackDays .. "天") or "无水军"
        if refs.statusLbl then refs.statusLbl:SetText(pw .. " · " .. rv) end
    end

    for _, card in ipairs(refs.cards) do
        local c = card.cfg
        if snap.acquired then
            card.btn:SetLabel("已吞并")
            card.btn:SetBtnDisabled(true)
        elseif lockedBeforeCh7 then
            card.btn:SetLabel("Lv.4&4.2★解锁")
            card.btn:SetBtnDisabled(true)
        elseif c.id == "acquire_rival" then
            local okThreat = snap.threat <= (c.reqThreatMax or 25)
            local okCounter = snap.countered >= (c.reqCounterMin or 3)
            local okCond = okThreat and okCounter
            card.btn:SetLabel(okCond and "收购 ¥6.8万" or (not okCounter and "需守客3次" or "威胁>25"))
            card.btn:SetBtnDisabled((not okCond) or State.GetCompanyCash(s) < c.cost)
        else
            card.btn:SetLabel(actedToday and "今日已出招" or ("出招 " .. UITheme.FormatCash(c.cost)))
            card.btn:SetBtnDisabled(actedToday or State.GetCompanyCash(s) < c.cost)
        end
    end
end

function RivalWarModal.Open(showBooking)
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    isOpen_ = true
    local booking = showBooking == true or (s.chapter < 7 and not s.p2.competitor.active) or s.p2.competitor.acquired
    refs.war:SetVisible(not booking)
    if booking then refs.booking.open() else refs.booking.root:SetVisible(false) end
    if overlay_ then overlay_:SetVisible(true) end
    RivalWarModal.Refresh()
end

function RivalWarModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    ModalNav.Clear()
end

function RivalWarModal.IsOpen()
    return isOpen_
end

return RivalWarModal
