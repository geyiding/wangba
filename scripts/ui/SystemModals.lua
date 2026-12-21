-- ============================================================================
-- SystemModals: 总设置弹窗（音乐音效 + 双端存档时间 + 兑换码 + 更新公告红点 + 重置游戏 + 返回标题）
--               与 复用更新公告弹窗 / 两次红色警告确认弹窗
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local SaveService = require("core/SaveService")
local Audio = require("core/AudioService")
local UpdateNotes = require("data/UpdateNotes")
local GameVersion = require("data/GameVersion")
local GameEngine = require("core/GameEngine")
local State = require("core/State")

local SystemModals = {}

local settingsOverlay, notesOverlay, resetConfirmOverlay, confirmOverlay
local sRefs = {}
local nRefs = {}
local rRefs = {}
local cRefs = {}
local resetStep_ = 0
local resetOpts_ = nil
local onUpdatedCb = nil
local pendingCloudState = nil
local confirmOnYes_ = nil

-- ---------------------------------------------------------------------------
-- 1b) 通用确认弹窗（关闭未完成订单等场景，避免误操作直接造成损失）
-- ---------------------------------------------------------------------------
local function buildConfirmModal()
    cRefs.iconLbl = UITheme.VectorIcon {
        kind = "warn", width = 28, height = 28, color = UITheme.C.gold, alignSelf = "center",
    }
    cRefs.titleLbl = UI.Label {
        text = "", fontSize = 17, fontWeight = "bold",
        color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    cRefs.msgLbl = UI.Label {
        text = "", fontSize = 13, lineHeight = 1.5,
        color = UITheme.C.text, width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    cRefs.cancelBtn = UITheme.Button {
        text = "继续打完", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            SystemModals.CloseConfirm()
        end,
    }
    cRefs.confirmBtn = UITheme.Button {
        text = "确认关闭", variant = "danger", flexGrow = 1.1, flexBasis = 0, height = 38, fontSize = 13, fontWeight = "bold",
        onClick = function()
            Audio.Play("wb_click")
            local fn = confirmOnYes_
            SystemModals.CloseConfirm()
            if fn then fn() end
        end,
    }

    confirmOverlay = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdropDeep, justifyContent = "center", alignItems = "center",
        zIndex = 96,
        onClick = function() end,
        children = {
            UI.Panel {
                width = "86%", maxWidth = 330, padding = 18, gap = 10,
                flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    cRefs.iconLbl,
                    cRefs.titleLbl,
                    cRefs.msgLbl,
                    UI.Row { width = "100%", gap = 10, children = { cRefs.cancelBtn, cRefs.confirmBtn } },
                },
            },
        },
    }
    confirmOverlay:SetVisible(false)
    return confirmOverlay
end

--- 通用确认框。opts: { title, msg, yesText, noText, danger, onYes }
function SystemModals.OpenConfirm(opts)
    opts = opts or {}
    confirmOnYes_ = opts.onYes
    if cRefs.titleLbl then cRefs.titleLbl:SetText(opts.title or "确认操作") end
    if cRefs.msgLbl then cRefs.msgLbl:SetText(opts.msg or "") end
    if cRefs.confirmBtn then
        cRefs.confirmBtn:SetLabel(opts.yesText or "确认")
        cRefs.confirmBtn:SetVariant(opts.danger == false and "gold" or "danger")
    end
    if cRefs.cancelBtn then
        cRefs.cancelBtn:SetLabel(opts.noText or "取消")
    end
    if cRefs.titleLbl then
        cRefs.titleLbl:SetFontColor(opts.danger == false and UITheme.C.cyan or UITheme.C.gold)
    end
    if confirmOverlay then confirmOverlay:SetVisible(true) end
end

function SystemModals.CloseConfirm()
    confirmOnYes_ = nil
    if confirmOverlay then confirmOverlay:SetVisible(false) end
end

function SystemModals.IsConfirmOpen()
    return confirmOverlay ~= nil and confirmOverlay:IsVisible()
end

-- ---------------------------------------------------------------------------
-- 1) 更新公告弹窗（倒序、仅建一次、ScrollToTop 复位）
-- ---------------------------------------------------------------------------
local function buildNotesModal()
    nRefs.latestDate = UI.Label { text = "最新更新 · --", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, flexGrow = 1, flexBasis = 0, minWidth = 0 }
    nRefs.countBadge = UI.Label { text = "共 0 期", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }

    local cards = {}
    for idx, entry in ipairs(UpdateNotes.entries) do
        local isLatest = (idx == 1)
        local itemRows = {}
        for j, txt in ipairs(entry.items or {}) do
            itemRows[j] = UI.Row {
                width = "100%", minHeight = 18, alignItems = "flex-start", gap = 6,
                children = {
                    UI.Label { text = "•", fontSize = 10, color = isLatest and UITheme.C.gold or UITheme.C.cyan, flexShrink = 0 },
                    UI.Label {
                        text = txt, fontSize = 12, color = UITheme.C.text, lineHeight = 1.35,
                        flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, whiteSpace = "normal",
                    },
                },
            }
        end

        local headerChildren = {
            UI.Panel {
                paddingHorizontal = 8, paddingVertical = 2, borderWidth = 0, backgroundColor = UITheme.C.transparent, flexShrink = 0,
                children = {
                    UITheme.NineSlice { preset = "pill" },
                    UI.Label { text = entry.date, fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" },
                },
            },
            UI.Label {
                text = entry.title, fontSize = 12, fontWeight = "bold", color = UITheme.C.text,
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, maxLines = 1, whiteSpace = "nowrap", overflow = "hidden",
            },
        }
        if isLatest then
            headerChildren[#headerChildren + 1] = UI.Panel {
                paddingHorizontal = 8, paddingVertical = 2, borderWidth = 0, backgroundColor = UITheme.C.transparent, flexShrink = 0,
                children = {
                    UITheme.NineSlice { preset = "btn_gold" },
                    UI.Label { text = "最新", fontSize = 11, fontWeight = "bold", color = UITheme.ButtonTextColor("gold"), whiteSpace = "nowrap" },
                },
            }
        end

        local cardChildren = {
            UI.Row { width = "100%", minHeight = 24, alignItems = "center", gap = 6, children = headerChildren },
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider },
        }
        for _, r in ipairs(itemRows) do cardChildren[#cardChildren + 1] = r end
        cardChildren[#cardChildren + 1] = UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider }

        cards[idx] = UI.Panel {
            width = "100%", paddingHorizontal = 4, paddingVertical = 6, gap = 6, flexDirection = "column",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = cardChildren,
        }
    end

    if #UpdateNotes.entries > 0 then
        nRefs.latestDate:SetText("最新更新 · " .. UpdateNotes.entries[1].date)
        nRefs.countBadge:SetText("共 " .. #UpdateNotes.entries .. " 期")
    end

    nRefs.scroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 10, children = cards } },
    }

    notesOverlay = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdropDeep, justifyContent = "center", alignItems = "center",
        zIndex = 68,
        onClick = function() notesOverlay:SetVisible(false) end,
        children = {
            UI.Panel {
                width = 354, height = 470, padding = 12, gap = 8,
                flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    UI.Row {
                        width = "100%", height = 32, alignItems = "center", gap = 8,
                        children = {
                            UITheme.HDImage { src = "Textures/ui_hd/icons/notice.png", width = 22, height = 22, flexShrink = 0 },
                            UI.Label { text = "更新公告", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0 },
                            UITheme.Button { text = "×", variant = "slate", accent = "cyan", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0, onClick = function() notesOverlay:SetVisible(false) end },
                        },
                    },
                    UI.Row {
                        width = "100%", height = 24, alignItems = "center", gap = 8,
                        children = { nRefs.latestDate, nRefs.countBadge },
                    },
                    nRefs.scroll,
                    UITheme.Button {
                        text = "知道了", variant = "gold", width = "54%", minWidth = 148, alignSelf = "center", height = 38,
                        onClick = function() Audio.Play("wb_click"); notesOverlay:SetVisible(false) end,
                    },
                },
            },
        },
    }
    notesOverlay:SetVisible(false)
    return notesOverlay
end

-- ---------------------------------------------------------------------------
-- 1.5) 重开新档 / 重置游戏：强制 2 次红色警告文字确认弹窗（zIndex = 96）
-- ---------------------------------------------------------------------------
local function refreshResetConfirmView()
    if not resetConfirmOverlay then return end
    local opts = resetOpts_ or {}
    if resetStep_ == 1 then
        rRefs.titleLbl:SetText(opts.title1 or "警告：重置游戏 (1/2)")
        rRefs.msgLbl:SetText(opts.msg1 or "永久清除本地与云端存档且无法恢复！\n确认重开？")
        rRefs.cancelBtn:SetLabel("取消")
        rRefs.confirmBtn:SetLabel(opts.btn1 or "继续重置")
    elseif resetStep_ == 2 then
        rRefs.titleLbl:SetText(opts.title2 or "最后警告：确认清档 (2/2)")
        rRefs.msgLbl:SetText(opts.msg2 or "最后确认！点击后立即清空全部旧档，不可撤销！")
        rRefs.cancelBtn:SetLabel("取消保留")
        rRefs.confirmBtn:SetLabel(opts.btn2 or "彻底清空重开")
    end
end

local function advanceResetConfirm()
    Audio.Play("wb_click")
    if resetStep_ == 1 then
        resetStep_ = 2
        refreshResetConfirmView()
    elseif resetStep_ == 2 then
        local cb = resetOpts_ and resetOpts_.onConfirm
        resetStep_ = 0
        resetOpts_ = nil
        if resetConfirmOverlay then resetConfirmOverlay:SetVisible(false) end
        if cb then cb() end
    end
end

local function buildResetConfirmModal()
    rRefs.titleLbl = UI.Label {
        text = "警告：重置游戏 (1/2)", fontSize = 17, fontWeight = "bold",
        color = UITheme.C.red, width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    rRefs.msgLbl = UI.Label {
        text = "", fontSize = 13, fontWeight = "bold",
        color = UITheme.C.red, lineHeight = 1.45, width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    rRefs.cancelBtn = UITheme.Button {
        text = "取消", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            SystemModals.CloseResetConfirm()
        end,
    }
    rRefs.confirmBtn = UITheme.Button {
        text = "继续重置", variant = "danger", flexGrow = 1.2, flexBasis = 0, height = 38, fontSize = 13, fontWeight = "bold",
        onClick = advanceResetConfirm,
    }

    resetConfirmOverlay = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdropDeep, justifyContent = "center", alignItems = "center",
        zIndex = 96,
        onClick = function() end,
        children = {
            UI.Panel {
                width = "88%", maxWidth = 342, padding = 16, gap = 12,
                flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    rRefs.titleLbl,
                    UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.red },
                    rRefs.msgLbl,
                    UI.Row { width = "100%", gap = 10, children = { rRefs.cancelBtn, rRefs.confirmBtn } },
                },
            },
        },
    }
    resetConfirmOverlay:SetVisible(false)
    return resetConfirmOverlay
end

function SystemModals.OpenDoubleResetConfirm(opts)
    resetOpts_ = opts or {}
    resetStep_ = 1
    refreshResetConfirmView()
    if resetConfirmOverlay then resetConfirmOverlay:SetVisible(true) end
end

function SystemModals.CloseResetConfirm()
    resetStep_ = 0
    resetOpts_ = nil
    if resetConfirmOverlay then resetConfirmOverlay:SetVisible(false) end
end

function SystemModals.GetResetConfirmStep()
    return resetStep_
end

function SystemModals.IsResetConfirmOpen()
    return resetConfirmOverlay ~= nil and resetConfirmOverlay:IsVisible()
end

function SystemModals.ConfirmResetStep()
    advanceResetConfirm()
end

-- ---------------------------------------------------------------------------
-- 2) 总设置弹窗（5大标准分区）
-- ---------------------------------------------------------------------------
function SystemModals.BuildAll(onChanged)
    onUpdatedCb = onChanged
    local notesOv = buildNotesModal()
    local resetConfirmOv = buildResetConfirmModal()
    local confirmOv = buildConfirmModal()

    sRefs.togBgm = UI.Toggle {
        value = SaveService.prefs.bgmOn, label = "背景音乐", labelFontSize = 13,
        onChange = function(_, v)
            SaveService.prefs.bgmOn = v; SaveService.SavePrefs(); Audio.ApplyPrefs(SaveService.prefs)
        end,
    }
    sRefs.togSfx = UI.Toggle {
        value = SaveService.prefs.sfxOn, label = "游戏音效", labelFontSize = 13,
        onChange = function(_, v)
            SaveService.prefs.sfxOn = v; SaveService.SavePrefs(); Audio.ApplyPrefs(SaveService.prefs)
        end,
    }

    sRefs.localTimeLbl = UI.Label { text = "未保存", fontSize = 12, fontWeight = "bold", color = UITheme.C.text, flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right" }
    sRefs.cloudTimeLbl = UI.Label { text = "未连接", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "right" }

    sRefs.saveBtn = UITheme.Button {
        text = "保存游戏", variant = "gold", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 13,
        onClick = function()
            local s = GameEngine.state
            if not s then
                State.Toast("请先进入游戏后再手动存档")
                return
            end
            sRefs.saveBtn:SetBtnDisabled(true)
            sRefs.saveBtn:SetLabel("正在保存…")
            SaveService.ManualSave(s, function(lok, cok)
                sRefs.saveBtn:SetBtnDisabled(false)
                sRefs.saveBtn:SetLabel("保存游戏")
                SystemModals.Refresh()
                if lok or cok then State.Toast("存档操作已完成") end
            end)
        end,
    }
    sRefs.fetchBtn = UITheme.Button {
        text = "读取云档", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12,
        onClick = function()
            sRefs.fetchBtn:SetBtnDisabled(true)
            SaveService.FetchCloudForSettings(function(ok, cloudState, msg)
                sRefs.fetchBtn:SetBtnDisabled(false)
                if ok and cloudState then
                    pendingCloudState = cloudState
                    sRefs.applyBtn:SetBtnDisabled(false)
                    State.Toast("已拉取云端存档(D" .. tostring(cloudState.day) .. ")，可点应用")
                else
                    State.Toast(msg or "云端读取失败")
                end
                SystemModals.Refresh()
            end)
        end,
    }
    sRefs.applyBtn = UITheme.Button {
        text = "应用云档", variant = "green", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 12,
        onClick = function()
            if not pendingCloudState then
                State.Toast("请先点击「读取云档」")
                return
            end
            SaveService.SaveLocal(pendingCloudState, { keepTimestamp = true })
            GameEngine.LoadStateIntoPlay(pendingCloudState)
            pendingCloudState = nil
            sRefs.applyBtn:SetBtnDisabled(true)
            settingsOverlay:SetVisible(false)
            if onUpdatedCb then onUpdatedCb("playing") end
            State.Toast("已加载云端存档！")
        end,
    }
    sRefs.applyBtn:SetBtnDisabled(true)

    -- 兑换码
    sRefs.codeInput = UI.TextField {
        placeholder = "输入礼包兑换码", flexGrow = 1, flexBasis = 0, minWidth = 0, height = 34, fontSize = 13,
    }
    sRefs.codeFeedback = UI.Label { text = "输入有效礼包码点击兑换", fontSize = 11, color = UITheme.C.textSub, width = "100%" }
    local redeemBtn = UITheme.Button {
        text = "兑换", variant = "magenta", width = 72, height = 34, fontSize = 13,
        onClick = function()
            local val = sRefs.codeInput:GetValue()
            local ok, msg = GameEngine.RedeemCode(val)
            sRefs.codeFeedback:SetText(msg)
            sRefs.codeFeedback:SetFontColor(ok and UITheme.C.green or UITheme.C.red)
            if onUpdatedCb then onUpdatedCb() end
        end,
    }

    -- 更新公告入口 + 红点
    sRefs.notesDot = UITheme.RedDot { right = -4, top = -4 }
    local notesBtnWrap = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 36, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        overflow = "visible",
        children = {
            UITheme.Button {
                text = "更新公告", variant = "slate", accent = "cyan", width = "100%", height = 36, fontSize = 13,
                onClick = function()
                    Audio.Play("wb_click")
                    SystemModals.OpenUpdateNotes()
                end,
            },
            sRefs.notesDot,
        },
    }

    sRefs.returnTitleBtn = UITheme.Button {
        text = "返回标题", variant = "slate", accent = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            settingsOverlay:SetVisible(false)
            GameEngine.ReturnToTitle()
            if onUpdatedCb then onUpdatedCb("title") end
        end,
    }
    sRefs.resetGameBtn = UITheme.Button {
        text = "重置游戏", variant = "danger", width = "100%", height = 36, fontSize = 13.5, fontWeight = "bold",
        onClick = function()
            Audio.Play("wb_click")
            SystemModals.OpenDoubleResetConfirm({
                onConfirm = function()
                    pendingCloudState = nil
                    if sRefs.applyBtn then sRefs.applyBtn:SetBtnDisabled(true) end
                    SaveService.ResetAllSaves()
                    if settingsOverlay then settingsOverlay:SetVisible(false) end
                    if GameEngine.mode == "playing" then
                        GameEngine.ReturnToTitle(true)
                        if onUpdatedCb then onUpdatedCb("title") end
                    else
                        if onUpdatedCb then onUpdatedCb("reset") end
                    end
                    SystemModals.Refresh()
                    State.Toast("已清空全部旧档，可重新开始闯荡")
                end,
            })
        end,
    }

    settingsOverlay = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdropDeep, justifyContent = "center", alignItems = "center",
        zIndex = 66,
        onClick = function() settingsOverlay:SetVisible(false) end,
        children = {
            UI.Panel {
                width = "92%", maxWidth = 358, height = 516, padding = 12, gap = 8,
                flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    UI.Row {
                        width = "100%", height = 32, alignItems = "center", gap = 8,
                        children = {
                            UITheme.HDImage { src = "Textures/ui_hd/icons/settings.png", width = 22, height = 22, flexShrink = 0 },
                            UI.Label { text = "总设置", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0 },
                            UI.Label {
                                text = string.format("v%s · %s", GameVersion.VERSION, GameVersion.BUILD),
                                fontSize = 11, fontWeight = "bold", color = UITheme.C.textDim,
                                whiteSpace = "nowrap", flexShrink = 0,
                            },
                            UITheme.Button { text = "×", variant = "slate", accent = "cyan", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0, onClick = function() settingsOverlay:SetVisible(false) end },
                        },
                    },
                    UI.ScrollView {
                        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                        children = {
                            UI.Column {
                                width = "100%", gap = 8,
                                children = {
                                    -- 1. 声音偏好
                                    UI.Panel {
                                        width = "100%", paddingHorizontal = 4, paddingVertical = 4, gap = 6, flexDirection = "column",
                                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        children = {
                                            UI.Row {
                                                width = "100%", gap = 5, alignItems = "center",
                                                children = {
                                                    UITheme.HDImage { src = "Textures/ui_hd/icons/settings.png", width = 16, height = 16, flexShrink = 0 },
                                                    UI.Label { text = "声音设置", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan },
                                                },
                                            },
                                            UI.Row { width = "100%", justifyContent = "space-between", alignItems = "center", children = { sRefs.togBgm, sRefs.togSfx } },
                                        },
                                    },
                                    UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider },
                                    -- 2. 双端存档
                                    UI.Panel {
                                        width = "100%", paddingHorizontal = 4, paddingVertical = 4, gap = 5, flexDirection = "column",
                                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        children = {
                                            UI.Row {
                                                width = "100%", gap = 5, alignItems = "center",
                                                children = {
                                                    UITheme.HDImage { src = "Textures/ui_hd/icons/star.png", width = 16, height = 16, flexShrink = 0 },
                                                    UI.Label { text = "游戏存档", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan, flexGrow = 1, flexBasis = 0 },
                                                    UI.Label { text = "自动：本地30秒 · 云120秒", fontSize = 10, color = UITheme.C.textDim },
                                                },
                                            },
                                            UI.Row { width = "100%", children = { UI.Label { text = "本地存档：", fontSize = 12, color = UITheme.C.textSub }, sRefs.localTimeLbl } },
                                            UI.Row { width = "100%", children = { UI.Label { text = "云端存档：", fontSize = 12, color = UITheme.C.textSub }, sRefs.cloudTimeLbl } },
                                            UI.Row { width = "100%", gap = 6, children = { sRefs.saveBtn, sRefs.fetchBtn, sRefs.applyBtn } },
                                        },
                                    },
                                    UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider },
                                    -- 3. 兑换码
                                    UI.Panel {
                                        width = "100%", paddingHorizontal = 4, paddingVertical = 4, gap = 6, flexDirection = "column",
                                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                        children = {
                                            UI.Row {
                                                width = "100%", gap = 5, alignItems = "center",
                                                children = {
                                                    UITheme.HDImage { src = "Textures/ui_hd/icons/checkin.png", width = 16, height = 16, flexShrink = 0 },
                                                    UI.Label { text = "礼包兑换码", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan },
                                                },
                                            },
                                            UI.Row { width = "100%", gap = 6, alignItems = "center", children = { sRefs.codeInput, redeemBtn } },
                                            sRefs.codeFeedback,
                                        },
                                    },
                                    UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider },
                                    -- 4. 更新公告 & 返回标题 & 重置游戏
                                    UI.Row { width = "100%", gap = 10, overflow = "visible", children = { notesBtnWrap, sRefs.returnTitleBtn } },
                                    sRefs.resetGameBtn,
                                    UI.Label {
                                        text = string.format("当前版本：v%s（build %s）", GameVersion.VERSION, GameVersion.BUILD),
                                        fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
                                        width = "100%", whiteSpace = "normal", paddingTop = 2,
                                    },
                                    UI.Label {
                                        text = "游戏沟通欢迎入群852010189。如果觉得游戏还不错或者有问题需要反馈请帮忙游戏给个评价，我看到会第一时间回复和优化。", -- @ui-gate: allow
                                        fontSize = 11, fontWeight = "normal", color = UITheme.C.textDim,
                                        width = "100%", whiteSpace = "normal", lineHeight = 1.4, paddingTop = 4,
                                    },
                                },
                            },
                        },
                    },
                },
            },
        },
    }
    settingsOverlay:SetVisible(false)
    return { settingsOverlay, notesOv, resetConfirmOv, confirmOv }
end

function SystemModals.Refresh()
    if not settingsOverlay then return end
    local st = SaveService.status
    sRefs.localTimeLbl:SetText(st.localText or "未保存")
    sRefs.localTimeLbl:SetFontColor(st.localFail and UITheme.C.red or UITheme.C.text)
    sRefs.cloudTimeLbl:SetText(st.cloudText or "未连接")
    sRefs.cloudTimeLbl:SetFontColor(st.cloudFail and UITheme.C.red or UITheme.C.cyan)
    sRefs.notesDot:SetVisible(UpdateNotes.HasUnread(GameEngine.state, SaveService.prefs))
    local inPlay = (GameEngine.mode == "playing")
    sRefs.returnTitleBtn:SetVisible(inPlay)
    sRefs.returnTitleBtn:SetStyle({ display = inPlay and "flex" or "none" })
    sRefs.saveBtn:SetBtnDisabled(not inPlay)
end

function SystemModals.OpenSettings()
    SystemModals.Refresh()
    if settingsOverlay then settingsOverlay:SetVisible(true) end
    if onUpdatedCb then onUpdatedCb() end
end

function SystemModals.OpenUpdateNotes()
    if UpdateNotes.MarkRead(GameEngine.state, SaveService.prefs) then
        SaveService.SavePrefs()
        if GameEngine.state then SaveService.SaveLocal(GameEngine.state) end
    end
    SystemModals.Refresh()
    if onUpdatedCb then onUpdatedCb() end
    if nRefs.scroll and nRefs.scroll.ScrollToTop then
        pcall(function() nRefs.scroll:ScrollToTop() end)
    end
    if notesOverlay then notesOverlay:SetVisible(true) end
end

function SystemModals.IsOpen()
    local sOpen = settingsOverlay ~= nil and settingsOverlay:IsVisible()
    local nOpen = notesOverlay ~= nil and notesOverlay:IsVisible()
    local rOpen = resetConfirmOverlay ~= nil and resetConfirmOverlay:IsVisible()
    local cOpen = confirmOverlay ~= nil and confirmOverlay:IsVisible()
    return sOpen or nOpen or rOpen or cOpen
end

function SystemModals.CloseAll()
    if settingsOverlay then settingsOverlay:SetVisible(false) end
    if notesOverlay then notesOverlay:SetVisible(false) end
    SystemModals.CloseResetConfirm()
    SystemModals.CloseConfirm()
end

return SystemModals
