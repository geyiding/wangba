-- ============================================================================
-- NightShiftModal: 极速网吧「顶夜班网管」3轮突发巡场 + 吧台副机挂机结算弹窗
--   * zIndex = 67，遵循 minigame-ui-spec：无框中框、透明无框人物头像、全宽清晰操作钮
--   * 唯一入口：前台（苏晚晴）第4栏「晚晴/顶班」第4格
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local NightShift = require("phase1/NightShift")
local CornerPopupOverlay = require("ui/CornerPopupOverlay")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")

local NightShiftModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false

local refs = {
    roundPillLbl = nil,
    tipsLbl = nil,
    eventBox = nil,
    evPortrait = nil,
    evTitle = nil,
    evDesc = nil,
    stepBox = nil,
    stepStamp = nil,
    stepMsg = nil,
    stepSub = nil,
    choiceBox = nil,
    choiceBtns = {},
    choiceTags = {},
    nextBtn = nil,
    sumBox = nil,
    sumStamp = nil,
    sumTitle = nil,
    sumMetrics = nil,
    sumSidePc = nil,
    doneBtn = nil,
    closeBtn = nil,
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function notifyDirty()
    if callbacksRef.onAction then callbacksRef.onAction() end
end

local function getRng()
    if callbacksRef.getRng then
        local r = callbacksRef.getRng()
        if r then return r end
    end
    return _G.__WANGBA and _G.__WANGBA.GameEngine and _G.__WANGBA.GameEngine.rng or nil
end

function NightShiftModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    callbacksRef = callbacks or {}

    local heroBanner = UITheme.HeroBanner {
        src = "Textures/ui_hd/pc/scene_nightshift.jpg",
        width = "100%", height = 88, radius = 10, scrim = true, flexShrink = 0,
    }

    refs.roundPillLbl = UI.Label {
        text = "夜班巡场 1/3", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold,
        whiteSpace = "nowrap",
    }
    refs.tipsLbl = UI.Label {
        text = "包夜免卡 · 吧台副机挂机中", fontSize = 10.5, color = UITheme.C.cyan,
        flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 26, height = 24, fontSize = 14, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            NightShiftModal.Close()
        end,
    }
    refs.backBtn = ModalNav.CreateBackButton(function() NightShiftModal.Close() end, { id = "shiftNavBack", width = 52, height = 24, fontSize = 10.5, always = true })

    local topStatusRow = UI.Row {
        width = "100%", height = 26, alignItems = "center", gap = 6, flexShrink = 0,
        children = {
            UI.Panel {
                height = 24, paddingHorizontal = 10, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill", accent = "gold" }, refs.roundPillLbl },
            },
            refs.tipsLbl,
            refs.backBtn,
            refs.closeBtn,
        },
    }

    -- 巡场事件主体（无外加头像框/无内套框，透明头像直浮卡片上）
    refs.evPortrait = UITheme.HDImage {
        src = "Textures/ui_hd/portraits/npc_xiaoliu.png",
        width = 68, height = 68, flexShrink = 0,
    }
    refs.evTitle = UI.Label {
        text = "突发状况", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.evDesc = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.text,
        width = "100%", whiteSpace = "normal", lineHeight = 1.32,
    }

    for ci = 1, 3 do
        local isGoldBtn = (ci == 1)
        local isFavorBtn = (ci == 2)
        local cLbl = UI.Label {
            text = "应对方式", fontSize = 11, fontWeight = "bold",
            color = isGoldBtn and UITheme.ButtonTextColor("gold") or UITheme.C.white,
            flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
            pointerEvents = "none",
        }
        local tagLbl = UI.Label {
            text = "特权 · 0%", fontSize = 9.5, fontWeight = "bold",
            color = isGoldBtn and { 88, 42, 6, 245 } or (isFavorBtn and UITheme.C.cyan or UITheme.C.gold),
            flexShrink = 0, whiteSpace = "nowrap", pointerEvents = "none",
        }
        local bg = UITheme.NineSlice { preset = isGoldBtn and "btn_gold" or "btn_slate" }
        local rowBtn = UI.Panel {
            width = "100%", height = 40, paddingHorizontal = 10, paddingVertical = 4, gap = 6,
            flexDirection = "row", alignItems = "center", justifyContent = "space-between",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            transition = "scale 0.1s easeOut",
            children = { bg, cLbl, tagLbl },
            onPointerDown = function(_, w) bg._pressed = true; w:SetStyle({ scale = 0.96 }) end,
            onPointerUp = function(_, w) bg._pressed = false; w:SetStyle({ scale = 1.0 }) end,
            onPointerLeave = function(_, w) bg._pressed = false; w:SetStyle({ scale = 1.0 }) end,
            onClick = function()
                local s = stateRef and stateRef()
                if not s then return end
                NightShift.ResolveRound(s, ci, getRng())
                notifyDirty()
                NightShiftModal.Refresh()
            end,
        }
        refs.choiceBtns[ci] = { root = rowBtn, bg = bg, lbl = cLbl, tag = tagLbl }
    end

    refs.choiceBox = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = { refs.choiceBtns[1].root, refs.choiceBtns[2].root, refs.choiceBtns[3].root },
    }

    -- 单轮结果回执区
    refs.stepStamp = UITheme.ResultStamp { kind = "ok", width = 42, height = 42, flexShrink = 0 }
    refs.stepSub = UI.Label {
        text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.stepMsg = UI.Label {
        text = "", fontSize = 11, color = UITheme.C.text,
        width = "100%", whiteSpace = "normal", lineHeight = 1.38,
    }
    refs.nextBtn = UITheme.Button {
        text = "继续下一班巡场", variant = "gold", width = "100%", height = 38, fontSize = 12.5,
        onClick = function()
            local s = stateRef and stateRef()
            local ns = NightShift.Ensure(s)
            local act = ns and ns.active
            if not s or not act then return end
            Audio.Play("wb_click")
            if act.finished then
                NightShift.Finish(s, function(mins)
                    if callbacksRef.advanceMinutes then
                        callbacksRef.advanceMinutes(mins)
                    else
                        local ge = _G.__WANGBA and _G.__WANGBA.GameEngine
                        if ge and ge.AdvanceMinutes then ge.AdvanceMinutes(mins) end
                    end
                end, getRng())
                notifyDirty()
            else
                act.lastStep = nil
            end
            NightShiftModal.Refresh()
        end,
    }
    refs.stepBox = UI.Column {
        width = "100%", gap = 8, flexShrink = 0,
        children = {
            UI.Row {
                width = "100%", gap = 10, alignItems = "center", paddingHorizontal = 4, paddingVertical = 4,
                children = {
                    refs.stepStamp,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3, children = { refs.stepSub, refs.stepMsg } },
                },
            },
            refs.nextBtn,
        },
    }

    refs.eventBox = UI.Column {
        width = "100%", gap = 8, flexShrink = 0,
        children = {
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            UI.Row {
                width = "100%", gap = 10, alignItems = "center", paddingVertical = 2,
                children = {
                    refs.evPortrait,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, children = { refs.evTitle, refs.evDesc } },
                },
            },
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            refs.choiceBox,
            refs.stepBox,
        },
    }

    -- 3轮完结下班总账区
    refs.sumStamp = UITheme.ResultStamp { kind = "ok", width = 50, height = 50, flexShrink = 0 }
    refs.sumTitle = UI.Label {
        text = "夜班圆满收工 · S级评分", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.sumMetrics = UI.Label {
        text = "", fontSize = 11.5, color = UITheme.C.text,
        width = "100%", whiteSpace = "normal", lineHeight = 1.42,
    }
    refs.sumSidePc = UI.Label {
        text = "", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", whiteSpace = "normal", lineHeight = 1.35,
    }
    refs.doneBtn = UITheme.Button {
        text = "领薪下班（天亮了）", variant = "gold", width = "100%", height = 40, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            NightShiftModal.Close()
        end,
    }
    refs.sumBox = UI.Column {
        width = "100%", gap = 10, flexShrink = 0,
        children = {
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            UI.Row {
                width = "100%", gap = 12, alignItems = "center", paddingVertical = 4,
                children = {
                    refs.sumStamp,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, children = { refs.sumTitle, refs.sumMetrics } },
                },
            },
            refs.sumSidePc,
            refs.doneBtn,
        },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 352, padding = 12, gap = 8,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "gold" },
            heroBanner,
            topStatusRow,
            refs.eventBox,
            refs.sumBox,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, right = 0, bottom = 0,
        zIndex = 67,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center", padding = 10,
        onClick = function()
            local s = stateRef and stateRef()
            local ns = NightShift.Ensure(s)
            if ns and ns.active and ns.active.summary then
                NightShiftModal.Close()
            end
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function NightShiftModal.Open()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return false end
    CornerPopupOverlay.ClearByKey("night_shift")
    local ns = NightShift.Ensure(s)
    if not ns.active then
        local act = NightShift.Start(s, getRng())
        if not act then return false end
    end
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    notifyDirty()
    NightShiftModal.Refresh()
    return true
end

function NightShiftModal.Close()
    local s = stateRef and stateRef()
    local ns = s and NightShift.Ensure(s)
    if ns and ns.active and ns.active.summary then
        NightShift.ClearActive(s)
    end
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    notifyDirty()
    ModalNav.Clear()
end

function NightShiftModal.IsOpen()
    return isOpen_
end

function NightShiftModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s then return end
    local ns = NightShift.Ensure(s)
    local act = ns and ns.active
    if not act then
        NightShiftModal.Close()
        return
    end

    if act.summary then
        local sm = act.summary
        setVis(refs.eventBox, false)
        setVis(refs.sumBox, true)
        refs.roundPillLbl:SetText("夜班完结 · 已免包夜")
        refs.tipsLbl:SetText(string.format("威望 %d · +¥%d", sm.authority or 0, sm.cashTotal or 0))
        refs.sumStamp:SetKind((sm.grade == "B") and "amber" or "ok")
        refs.sumTitle:SetText(string.format("【%s】%s级 · +¥%d", sm.authorityTitle or "夜班长", sm.grade or "A", sm.cashTotal or 0))
        refs.sumMetrics:SetText(string.format(
            "底薪 ¥%d + 绩效 ¥%d + 小费 ¥%d\n解压心情 +%d · 精力 -%d · 健康 -%d",
            sm.basePay or 0, sm.bonus or 0, sm.tips or 0, sm.moodGain or 4, sm.enDrain or 20, sm.heDrain or 3))
        refs.sumSidePc:SetText(string.format(
            "吧台副机：%s +%.1f万 · 好感/威望提升",
            sm.curName or "无色币", sm.sideWan or 0))
        return
    end

    setVis(refs.eventBox, true)
    setVis(refs.sumBox, false)
    local showRound = act.lastStep and act.lastStep.round or act.round or 1
    refs.roundPillLbl:SetText(string.format("夜班巡场 %d/%d", showRound, act.maxRounds or 3))
    refs.tipsLbl:SetText(string.format("威望 %d · 小费 ¥%d", act.authority or 0, act.tips or 0))

    local ev = act.events[showRound] or act.events[1]
    if ev then
        refs.evPortrait:SetSource("Textures/ui_hd/" .. (ev.portrait or "portraits/npc_xiaoliu.png"))
        refs.evTitle:SetText(ev.title or "")
        refs.evDesc:SetText(ev.desc or "")
    end

    if act.lastStep then
        local ls = act.lastStep
        setVis(refs.choiceBox, false)
        setVis(refs.stepBox, true)
        refs.stepStamp:SetKind(ls.ok and "ok" or "fail")
        refs.stepSub:SetText(string.format("%s·%s（%d%%）· 威望+%d%s",
            ls.powerTag or "特权", ls.ok and "爽" or "稳",
            ls.probPct or 70, ls.authAdd or 20,
            (ls.tipGain or 0) > 0 and (" · +¥" .. ls.tipGain) or ""))
        refs.stepSub:SetFontColor(ls.ok and UITheme.C.green or UITheme.C.amber)
        refs.stepMsg:SetText(ls.msg or "")
        refs.nextBtn:SetLabel(act.finished and "5小时班次结束 · 领薪下班 ›" or ("进入第 " .. tostring(act.round) .. "/3 轮巡场 ›"))
    else
        setVis(refs.choiceBox, true)
        setVis(refs.stepBox, false)
        for ci = 1, 3 do
            local ch = ev and ev.choices and ev.choices[ci]
            local btnObj = refs.choiceBtns[ci]
            if ch and btnObj then
                setVis(btnObj.root, true)
                local prob = NightShift.GetChoiceWinRate(s, ch)
                btnObj.lbl:SetText(ch.label or "行使特权")
                btnObj.tag:SetText(string.format("%s · %d%%", ch.powerTag or "特权", math.floor(prob * 100 + 0.5)))
            elseif btnObj then
                setVis(btnObj.root, false)
            end
        end
    end
end

return NightShiftModal
