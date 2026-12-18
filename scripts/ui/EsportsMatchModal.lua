-- ============================================================================
-- EsportsMatchModal: Ch8「城市联赛战队直播赛」（3选战术 + 全自动三局播报夺冠）
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local SaveService = require("core/SaveService")
local P2Data = require("config/Phase2Data")
local Expansion = require("phase2/Expansion")
local Audio = require("core/AudioService")

local EsportsMatchModal = {}

local overlay_ = nil
local isOpen_ = false
local onDirtyCb_ = nil

local stage_ = "prep" -- "prep" | "playing" | "done"
local selTactic_ = 1
local matchData_ = nil
local shownRounds_ = 0
local tickAccum_ = 0

local refs = {
    titleLbl = nil,
    cupLbl = nil,
    probLbl = nil,
    prepView = nil,
    liveView = nil,
    tacticBtns = {},
    startBtn = nil,
    scoreLbl = nil,
    roundPills = {},
    doneBtn = nil,
}

local function notifyDirty()
    if onDirtyCb_ then onDirtyCb_() end
end

function EsportsMatchModal.Build(onDirty)
    onDirtyCb_ = onDirty

    refs.cupLbl = UI.Label { text = "城市赛冠军 0/3", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, width = "100%" }
    refs.probLbl = UI.Label { text = "预估胜率 55%", fontSize = 11, color = UITheme.C.cyan, width = "100%" }

    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 36, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function()
            if stage_ == "playing" then return end
            Audio.Play("wb_click")
            EsportsMatchModal.Close()
        end,
    }

    refs.titleLbl = UI.Label { text = "城市联赛", fontSize = 16, fontWeight = "bold", color = UITheme.C.white }
    local heroStage = UI.Panel {
        width = "100%", height = 140, padding = 8, gap = 8,
        flexDirection = "row", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "hero" },
            UITheme.HDImage { src = "portraits/avatar_p2.png", width = 124, height = 124 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", justifyContent = "space-between",
                children = {
                    UI.Row {
                        width = "100%", alignItems = "center", justifyContent = "space-between",
                        children = {
                            refs.titleLbl,
                            closeBtn,
                        },
                    },
                    UI.Column {
                        width = "100%", gap = 4,
                        children = {
                            UI.Label { text = "极速电竞战队", fontSize = 12, color = UITheme.C.textSub },
                            refs.cupLbl,
                            refs.probLbl,
                        },
                    },
                },
            },
        },
    }

    local tacticRow = {}
    for i, t in ipairs(P2Data.TEAM_TACTICS or {}) do
        local idx = i
        local bg = UITheme.NineSlice { preset = i == 1 and "cell_sel" or "cell" }
        local cardBtn = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 128, padding = 6, gap = 4,
            flexDirection = "column", alignItems = "center", justifyContent = "space-between",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            onClick = function()
                Audio.Play("wb_click")
                selTactic_ = idx
                EsportsMatchModal.Refresh()
            end,
            children = {
                bg,
                UITheme.HDImage { src = t.icon, width = 48, height = 48 },
                UI.Label { text = t.name, fontSize = 12, fontWeight = "bold", color = UITheme.C.white, width = "100%", textAlign = "center" },
                UI.Label { text = string.format("胜率+%d%%", math.floor((t.winBonus or 0.06) * 100)), fontSize = 11, color = UITheme.C.green },
                UI.Label { text = t.desc, fontSize = 10, color = UITheme.C.textSub, width = "100%", textAlign = "center" },
            },
        }
        refs.tacticBtns[i] = { panel = cardBtn, bg = bg, cfg = t }
        tacticRow[#tacticRow + 1] = cardBtn
    end

    refs.startBtn = UITheme.Button {
        text = "出战 ¥1500", variant = "gold", width = "100%", height = 38, fontSize = 13,
        onClick = function()
            local s = GameEngine.state
            if not s then return end
            local tac = (P2Data.TEAM_TACTICS or {})[selTactic_]
            local md = Expansion.PrepareTournamentMatch(s, tac and tac.id or "steady", GameEngine.rng)
            if not md then return end
            matchData_ = md
            stage_ = "playing"
            shownRounds_ = 1
            tickAccum_ = 0
            Audio.Play("wb_click")
            notifyDirty()
            EsportsMatchModal.Refresh()
        end,
    }
    refs.prepView = UI.Column {
        width = "100%", gap = 10,
        children = {
            UI.Row { width = "100%", gap = 6, children = tacticRow },
            refs.startBtn,
        },
    }

    refs.scoreLbl = UI.Label { text = "比分 0 : 0", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center" }
    local pillRows = {}
    for r = 1, 3 do
        local lbl = UI.Label { text = "第" .. r .. "局 准备中...", fontSize = 11, color = UITheme.C.text, width = "100%" }
        refs.roundPills[r] = lbl
        pillRows[#pillRows + 1] = UI.Panel {
            width = "100%", height = 30, paddingHorizontal = 10, justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "pill" }, lbl },
        }
    end
    refs.doneBtn = UITheme.Button {
        text = "战况播报中", variant = "gold", width = "100%", height = 36, fontSize = 13,
        onClick = function()
            if stage_ ~= "done" then return end
            local s = GameEngine.state
            if s and matchData_ then
                Expansion.CommitTournamentResult(s, matchData_, SaveService and SaveService.prefs)
                if SaveService and SaveService.SavePrefs then SaveService.SavePrefs() end
            end
            notifyDirty()
            EsportsMatchModal.Close()
        end,
    }
    refs.liveView = UI.Column {
        width = "100%", gap = 8,
        children = {
            refs.scoreLbl,
            UI.Column { width = "100%", gap = 6, children = pillRows },
            refs.doneBtn,
        },
    }

    local card = UI.Panel {
        width = 344, padding = 8, gap = 8, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            heroStage,
            refs.prepView,
            refs.liveView,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0, zIndex = 65,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, paddingVertical = 4,
        onClick = function()
            if stage_ ~= "playing" then
                Audio.Play("wb_click")
                EsportsMatchModal.Close()
            end
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function EsportsMatchModal.Tick(dt)
    if not isOpen_ or stage_ ~= "playing" or not matchData_ then return end
    tickAccum_ = tickAccum_ + (dt or 0)
    if tickAccum_ >= 0.85 then
        tickAccum_ = 0
        if shownRounds_ < 3 then
            shownRounds_ = shownRounds_ + 1
            Audio.Play("wb_click")
            EsportsMatchModal.Refresh()
        end
        if shownRounds_ >= 3 then
            stage_ = "done"
            EsportsMatchModal.Refresh()
        end
    end
end

function EsportsMatchModal.Refresh()
    local s = GameEngine.state
    if not s or s.phase ~= 2 or not overlay_ then return end
    local ex = s.p2.expansion or {}
    local tier = Expansion.GetTournamentTier(s)
    if refs.titleLbl then refs.titleLbl:SetText(tier.name or "城市联赛") end
    if (ex.teamWins or 0) < 3 then
        refs.cupLbl:SetText(string.format("城市赛冠军 %d/3", math.floor(ex.teamWins or 0)))
    else
        refs.cupLbl:SetText(string.format("超级赛 %d胜 · 连胜%d(最高%d)",
            math.floor(ex.superWins or 0), math.floor(ex.superStreak or 0), math.floor(ex.bestSuperStreak or 0)))
    end

    local tac = (P2Data.TEAM_TACTICS or {})[selTactic_] or { id = "steady", winBonus = 0.06 }
    local estProb = Expansion.EstimateTournamentWinProb(s, tac.id)
    local est = math.floor(estProb * 100 + 0.5)
    refs.probLbl:SetText(string.format("预估胜率 %d%% · 每日限1场", est))

    refs.prepView:SetVisible(stage_ == "prep")
    refs.liveView:SetVisible(stage_ ~= "prep")

    if stage_ == "prep" then
        for i, tb in ipairs(refs.tacticBtns) do
            tb.bg:SetPreset(i == selTactic_ and "cell_sel" or "cell")
        end
        local canToday = Expansion.CanPlayTournamentToday(s)
        local canStart = ex.esportsTeam and canToday and (s.cash or 0) >= (tier.fee or 1500)
        refs.startBtn:SetBtnDisabled(not canStart)
        if not ex.esportsTeam then
            refs.startBtn:SetLabel("需先建战队")
        elseif not canToday then
            refs.startBtn:SetLabel("今日已赛·明日再战")
        else
            refs.startBtn:SetLabel(string.format("出战 %s", UITheme.FormatCash(tier.fee or 1500)))
        end
    elseif matchData_ then
        local curR = matchData_.rounds[math.max(1, math.min(3, shownRounds_))]
        local scoreTxt = (stage_ == "done") and matchData_.finalScore or (curR and curR.scoreText or "0 : 0")
        refs.scoreLbl:SetText(stage_ == "done" and ((matchData_.won and "夺冠! " or "惜败 ") .. scoreTxt) or ("实时比分 " .. scoreTxt))
        for r = 1, 3 do
            local rd = matchData_.rounds[r]
            if r <= shownRounds_ and rd then
                refs.roundPills[r]:SetText(string.format("第%d局 %s %s", r, rd.win and "[胜]" or "[负]", rd.log))
                refs.roundPills[r]:SetFontColor(rd.win and UITheme.C.green or UITheme.C.red)
            else
                refs.roundPills[r]:SetText("第" .. r .. "局 激战中...")
                refs.roundPills[r]:SetFontColor(UITheme.C.muted)
            end
        end
        if stage_ == "done" then
            refs.doneBtn:SetBtnDisabled(false)
            refs.doneBtn:SetLabel(matchData_.won and ("领奖 +¥" .. matchData_.prize) or ("领分红 +¥" .. matchData_.prize))
        else
            refs.doneBtn:SetBtnDisabled(true)
            refs.doneBtn:SetLabel("三局自动播报中")
        end
    end
end

function EsportsMatchModal.Open()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    stage_ = "prep"
    matchData_ = nil
    shownRounds_ = 0
    tickAccum_ = 0
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    EsportsMatchModal.Refresh()
end

function EsportsMatchModal.Close()
    if matchData_ and not matchData_.committed then
        local s = GameEngine.state
        if s then
            Expansion.CommitTournamentResult(s, matchData_, SaveService and SaveService.prefs)
            notifyDirty()
        end
    end
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
end

function EsportsMatchModal.IsOpen()
    return isOpen_
end

return EsportsMatchModal
