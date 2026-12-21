-- ============================================================================
-- LeaderboardModal: 南城真实玩家云端排行榜弹窗（4榜切换 + 6行定高分页 + 本人名次卡）
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local LeaderboardService = require("core/LeaderboardService")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")

local LeaderboardModal = {}

local PAGE_SIZE = 6
local overlay_ = nil
local isOpen_ = false
local getStateFn_ = nil
local activeBoardId_ = "valuation"
local curPage_ = 1
local isLoading_ = false
local isSyncing_ = false
local lastResult_ = nil

local refs = {
    tabBtns = {},
    ruleLbl = nil,
    totalLbl = nil,
    rows = {},
    stateBox = nil,
    stateTitleLbl = nil,
    stateSubLbl = nil,
    prevBtn = nil,
    pageLbl = nil,
    nextBtn = nil,
    myRankLbl = nil,
    myScoreLbl = nil,
    syncBtn = nil,
    refreshBtn = nil,
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function curState()
    if getStateFn_ then return getStateFn_() end
    return GameEngine.state
end

local function loadCurrentPage(forceRefresh)
    isLoading_ = true
    LeaderboardModal.Refresh()
    local reqBoard = activeBoardId_
    local reqPage = curPage_
    LeaderboardService.FetchBoard(reqBoard, reqPage, PAGE_SIZE, forceRefresh, function(res)
        if reqBoard ~= activeBoardId_ or reqPage ~= curPage_ then return end
        isLoading_ = false
        lastResult_ = res
        LeaderboardModal.Refresh()
    end, curState())
end

function LeaderboardModal.Build(getStateFn)
    getStateFn_ = getStateFn

    refs.refreshBtn = UITheme.Button {
        text = "刷新", variant = "slate", width = 48, height = 26, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            if isLoading_ then return end
            loadCurrentPage(true)
        end,
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 26, fontSize = 15, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            LeaderboardModal.Close()
        end,
    }
    local backBtn = ModalNav.CreateBackButton(function() LeaderboardModal.Close() end, { id = "lbNavBack", width = 52, height = 26, fontSize = 10.5, always = true })

    local header = UI.Row {
        width = "100%", height = 30, alignItems = "center", gap = 6,
        children = {
            UITheme.HDImage { src = "Textures/ui_hd/icons/esports_trophy.png", width = 24, height = 24, flexShrink = 0 },
            UI.Label {
                text = "南城商业排行", fontSize = 15.5, fontWeight = "bold", color = UITheme.C.gold,
                flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
            },
            backBtn,
            refs.refreshBtn,
            closeBtn,
        },
    }

    local tabChildren = {}
    for _, b in ipairs(LeaderboardService.BOARDS) do
        local bid = b.id
        local btn = UITheme.Button {
            text = b.title, variant = (bid == activeBoardId_) and "gold" or "slate",
            flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                if activeBoardId_ == bid then return end
                activeBoardId_ = bid
                curPage_ = 1
                lastResult_ = nil
                loadCurrentPage(false)
            end,
        }
        refs.tabBtns[bid] = btn
        tabChildren[#tabChildren + 1] = btn
    end
    local tabRow = UI.Row { width = "100%", height = 30, gap = 5, children = tabChildren }

    refs.ruleLbl = UI.Label {
        text = "按商业总市值降序", fontSize = 11, color = UITheme.C.cyan,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.totalLbl = UI.Label {
        text = "共 0 人", fontSize = 11, color = UITheme.C.textSub,
        flexShrink = 0, whiteSpace = "nowrap",
    }
    local subRow = UI.Row {
        width = "100%", height = 18, paddingHorizontal = 2, alignItems = "center", justifyContent = "space-between",
        children = { refs.ruleLbl, refs.totalLbl },
    }

    local rowWidgets = {}
    for i = 1, PAGE_SIZE do
        local bg = UITheme.NineSlice { preset = "cell" }
        local rankLbl = UI.Label {
            text = tostring(i), fontSize = 13, fontWeight = "bold", color = UITheme.C.textDim,
            width = 28, textAlign = "center", flexShrink = 0, whiteSpace = "nowrap",
        }
        local nameLbl = UI.Label {
            text = "--", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.text,
            width = "100%", whiteSpace = "nowrap", overflow = "hidden",
        }
        local subLbl = UI.Label {
            text = "", fontSize = 10.5, color = UITheme.C.textSub,
            width = "100%", whiteSpace = "nowrap", overflow = "hidden",
        }
        local scoreLbl = UI.Label {
            text = "--", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold,
            flexShrink = 0, textAlign = "right", whiteSpace = "nowrap",
        }
        local rowPanel = UI.Panel {
            width = "100%", height = 45, paddingHorizontal = 8, gap = 6,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                bg,
                rankLbl,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1,
                    children = { nameLbl, subLbl },
                },
                scoreLbl,
            },
        }
        refs.rows[i] = { panel = rowPanel, bg = bg, rankLbl = rankLbl, nameLbl = nameLbl, subLbl = subLbl, scoreLbl = scoreLbl }
        rowWidgets[i] = rowPanel
    end

    refs.stateTitleLbl = UI.Label {
        text = "加载排行中…", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.stateSubLbl = UI.Label {
        text = "正在连接云端排行服务", fontSize = 11.5, color = UITheme.C.textSub,
        width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    refs.stateBox = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        padding = 16, gap = 8, flexDirection = "column", justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UITheme.HDImage { src = "Textures/ui_hd/icons/esports_trophy.png", width = 44, height = 44, flexShrink = 0 },
            refs.stateTitleLbl,
            refs.stateSubLbl,
        },
    }

    local listBox = UI.Panel {
        width = "100%", height = 290, gap = 4, flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            rowWidgets[1], rowWidgets[2], rowWidgets[3], rowWidgets[4], rowWidgets[5], rowWidgets[6],
            refs.stateBox,
        },
    }

    refs.prevBtn = UITheme.Button {
        text = "‹ 上页", variant = "slate", width = 76, height = 28, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            if isLoading_ or curPage_ <= 1 then return end
            Audio.Play("wb_click")
            curPage_ = curPage_ - 1
            loadCurrentPage(false)
        end,
    }
    refs.pageLbl = UI.Label {
        text = "第 1 / 1 页", fontSize = 11.5, color = UITheme.C.textSub,
        flexGrow = 1, flexBasis = 0, textAlign = "center", whiteSpace = "nowrap",
    }
    refs.nextBtn = UITheme.Button {
        text = "下页 ›", variant = "slate", width = 76, height = 28, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            if isLoading_ then return end
            local total = (lastResult_ and lastResult_.total) or 0
            local maxP = math.max(1, math.ceil(total / PAGE_SIZE))
            if curPage_ >= maxP then return end
            Audio.Play("wb_click")
            curPage_ = curPage_ + 1
            loadCurrentPage(false)
        end,
    }
    local pageRow = UI.Row {
        width = "100%", height = 28, gap = 8, alignItems = "center",
        children = { refs.prevBtn, refs.pageLbl, refs.nextBtn },
    }

    refs.myRankLbl = UI.Label {
        text = "我的排名：未上榜", fontSize = 12, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.myScoreLbl = UI.Label {
        text = "当前成绩：¥0", fontSize = 11.5, color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.syncBtn = UITheme.Button {
        text = "同步", variant = "gold", width = 62, height = 34, fontSize = 12.5, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            if isSyncing_ then return end
            local s = curState()
            if not s then
                State.Toast("进入游戏后可同步个人成绩")
                return
            end
            isSyncing_ = true
            LeaderboardModal.Refresh()
            local okSent = LeaderboardService.SubmitProgress(s, true, function(ok, reason)
                isSyncing_ = false
                if ok then
                    State.Toast("成绩已同步到云端榜单！")
                    loadCurrentPage(true)
                else
                    if reason == "offline" then
                        State.Toast("本地模式暂未联网，最佳成绩已记入本地")
                    else
                        State.Toast("同步失败：" .. tostring(reason or "网络异常"))
                    end
                    LeaderboardModal.Refresh()
                end
            end)
            if not okSent then
                isSyncing_ = false
                LeaderboardModal.Refresh()
            end
        end,
    }
    local myBar = UI.Panel {
        width = "100%", height = 52, paddingHorizontal = 10, paddingVertical = 6, gap = 8,
        flexDirection = "row", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "hud_panel" },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                children = { refs.myRankLbl, refs.myScoreLbl },
            },
            refs.syncBtn,
        },
    }

    local card = UI.Panel {
        width = 348, padding = 10, gap = 7, flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            header,
            tabRow,
            subRow,
            listBox,
            pageRow,
            myBar,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0, zIndex = 72,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, paddingVertical = 4,
        onClick = function()
            Audio.Play("wb_click")
            LeaderboardModal.Close()
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function LeaderboardModal.Refresh()
    if not isOpen_ or not overlay_ then return end
    local cfg = LeaderboardService.GetBoardConfig(activeBoardId_)
    for _, b in ipairs(LeaderboardService.BOARDS) do
        local btn = refs.tabBtns[b.id]
        if btn then btn:SetVariant(b.id == activeBoardId_ and "gold" or "slate") end
    end

    local wk = (lastResult_ and lastResult_.weekKey) or LeaderboardService.GetServerWeekKey()
    if activeBoardId_ == "weekly" and wk then
        refs.ruleLbl:SetText("第" .. wk .. "周 · " .. cfg.rule)
    else
        refs.ruleLbl:SetText(cfg.rule)
    end

    local res = lastResult_
    local total = (res and res.total) or 0
    refs.totalLbl:SetText(string.format("共 %d 人", total))

    local entries = (res and res.entries) or {}
    if isLoading_ then
        for i = 1, PAGE_SIZE do setVis(refs.rows[i].panel, false) end
        refs.stateTitleLbl:SetText("正在拉取榜单…")
        refs.stateTitleLbl:SetFontColor(UITheme.C.cyan)
        refs.stateSubLbl:SetText("正在向 TapTap 云端查询真实排名")
        setVis(refs.stateBox, true)
    elseif res and res.offline then
        for i = 1, PAGE_SIZE do setVis(refs.rows[i].panel, false) end
        refs.stateTitleLbl:SetText("离线/本地模式")
        refs.stateTitleLbl:SetFontColor(UITheme.C.gold)
        refs.stateSubLbl:SetText(res.reason or "联网登录 TapTap 后查看真实玩家排行")
        setVis(refs.stateBox, true)
    elseif res and not res.ok then
        for i = 1, PAGE_SIZE do setVis(refs.rows[i].panel, false) end
        refs.stateTitleLbl:SetText("榜单读取失败")
        refs.stateTitleLbl:SetFontColor(UITheme.C.red)
        refs.stateSubLbl:SetText(res.reason or "请点右上角「刷新」重试")
        setVis(refs.stateBox, true)
    elseif #entries == 0 then
        for i = 1, PAGE_SIZE do setVis(refs.rows[i].panel, false) end
        refs.stateTitleLbl:SetText("暂无上榜玩家")
        refs.stateTitleLbl:SetFontColor(UITheme.C.gold)
        refs.stateSubLbl:SetText("点右下角「同步」抢先拿下榜首！")
        setVis(refs.stateBox, true)
    else
        setVis(refs.stateBox, false)
        for i = 1, PAGE_SIZE do
            local r = refs.rows[i]
            local ent = entries[i]
            if ent then
                setVis(r.panel, true)
                r.bg:SetPreset(ent.isMe and "cell_sel" or "cell")
                r.rankLbl:SetText(tostring(ent.rank or ((curPage_ - 1) * PAGE_SIZE + i)))
                local rk = ent.rank or i
                if rk == 1 then r.rankLbl:SetFontColor(UITheme.C.gold)
                elseif rk == 2 then r.rankLbl:SetFontColor(UITheme.C.cyan)
                elseif rk == 3 then r.rankLbl:SetFontColor(UITheme.C.amber)
                else r.rankLbl:SetFontColor(UITheme.C.textDim) end
                r.nameLbl:SetText((ent.isMe and "★ " or "") .. tostring(ent.nickname or "老板"))
                r.nameLbl:SetFontColor(ent.isMe and UITheme.C.gold or UITheme.C.text)
                r.subLbl:SetText(tostring(ent.sub or ""))
                r.scoreLbl:SetText(LeaderboardService.FormatScore(activeBoardId_, ent.score))
            else
                setVis(r.panel, false)
            end
        end
    end

    local maxP = math.max(1, math.ceil(total / PAGE_SIZE))
    refs.pageLbl:SetText(string.format("第 %d / %d 页", curPage_, maxP))
    refs.prevBtn:SetBtnDisabled(isLoading_ or curPage_ <= 1)
    refs.nextBtn:SetBtnDisabled(isLoading_ or curPage_ >= maxP)

    local s = curState()
    local localSc = LeaderboardService.GetLocalScore(activeBoardId_, s)
    local myRank = (res and res.myRank) or 0
    local showSc = (res and res.myScore and res.myScore > 0) and res.myScore or localSc
    if res and res.offline then
        refs.myRankLbl:SetText("我的排名：离线未连接")
    elseif myRank > 0 then
        refs.myRankLbl:SetText(string.format("我的排名：第 %d 名", myRank))
    else
        refs.myRankLbl:SetText("我的排名：暂未上榜")
    end
    refs.myScoreLbl:SetText("我的成绩：" .. LeaderboardService.FormatScore(activeBoardId_, showSc))
    refs.syncBtn:SetLabel(isSyncing_ and "同步中" or "同步")
    refs.syncBtn:SetBtnDisabled(isSyncing_ or s == nil)
end

function LeaderboardModal.Open(boardId)
    if boardId then activeBoardId_ = boardId end
    curPage_ = 1
    isOpen_ = true
    lastResult_ = nil
    if overlay_ then overlay_:SetVisible(true) end
    local s = curState()
    if s then
        LeaderboardService.SubmitProgress(s, false)
    end
    loadCurrentPage(false)
end

function LeaderboardModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    ModalNav.Clear()
end

function LeaderboardModal.IsOpen()
    return isOpen_
end

return LeaderboardModal
