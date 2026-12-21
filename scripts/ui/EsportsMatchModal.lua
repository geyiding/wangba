-- ============================================================================
-- EsportsMatchModal v3: 极简高呼吸感职业电竞俱乐部 HQ（按 4 张获批概念图重构）
--   * Hub 公共顶栏（仅 赛事/阵容/基地 显示，进入 BP/直播/结算 自动隐藏腾出大舞台）
--     1. 极简顶栏：队徽 + 俱乐部名 + 战力 + ×
--     2. 单行 3 枚轻胶囊：默契 · 状态 · 版本
--     3. 干净 3 页签：赛事 | 阵容 | 基地
--   * Tab 1 赛事：◀ 联赛轮次 ▶ + 发光晋级节点 + C 位 VS 大队徽对决舞台 + 居中鎏金「开始对决」
--   * 独立赛前 BP 屏：1 行敌情 + 禁用 Ban 3 胶囊 + 战术 Pick 3 张大图标克制卡 + 返回/锁定出征
--   * 独立 LIVE 直播间 & FMVP 结算屏：人头比、经济拉锯条、时间轴、弹幕、主教练暂停、热搜舆情
--   * Tab 2 阵容：5 头像切人 + 单人无框大立绘聚焦（120×120）+ 双轨切换 + 特训/破境双钮
--   * Tab 3 基地：双卡日常备战（约训练赛/理疗休整）+ 2×2 设施大方格（0 段落说明）
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local SaveService = require("core/SaveService")
local P2Data = require("config/Phase2Data")
local EsportsClub = require("phase2/EsportsClub")
local AdService = require("core/AdService")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")

local EsportsMatchModal = {}

local OUR_CREST = "icons/cafe/crest_ours.png"
local DEFAULT_RIVAL_CREST = "icons/cafe/crest_rival_low.png"

local overlay_ = nil
local isOpen_ = false
local onDirtyCb_ = nil
local onChampionCb_ = nil

local activeTab_ = 1 -- 1: 赛事 | 2: 阵容 | 3: 基地
local stage_ = "prep" -- "prep" | "bp" | "live" | "result"
local selLeagueIdx_ = 1
local selRoleIdx_ = 3 -- 默认聚焦中单 K神
local selBanIdx_ = 1
local selTacticIdx_ = 1
local matchData_ = nil
local shownGames_ = 0
local tickAccum_ = 0
local pendingCeremony_ = nil

local STYLE_NAME = { rush = "快攻冲阵", steady = "稳健控龙", carry = "双核后期" }
local ROLE_NAME = { top = "上单", jg = "打野", mid = "中单", adc = "射手", sup = "辅助" }

local refs = {
    hubChrome = nil,
    powerLbl = nil,
    synPillLbl = nil,
    formPillLbl = nil,
    patchPillLbl = nil,
    tabBtns = {},
    tabViews = {},

    -- Tab 1: 赛事 VS 主舞台
    prevLgBtn = nil,
    nextLgBtn = nil,
    lgTitleLbl = nil,
    bracketDots = {},
    bracketLines = {},
    ourPowerLbl = nil,
    rivalCrest = nil,
    rivalNameLbl = nil,
    rivalPowerLbl = nil,
    boLbl = nil,
    stageMetaLbl = nil,
    startMatchBtn = nil,

    -- 独立赛前 BP 屏
    bpView = nil,
    bpRateLbl = nil,
    bpEnemyCrest = nil,
    bpEnemyLbl = nil,
    banBtns = {},
    tacticBtns = {},
    bpLockBtn = nil,

    -- 独立 LIVE 直播间
    liveView = nil,
    liveTagLbl = nil,
    liveScoreLbl = nil,
    liveKillLbl = nil,
    goldDiffLbl = nil,
    goldFillL = nil,
    goldFillR = nil,
    timelineLbls = {},
    danmakuLbl = nil,
    coachBox = nil,
    coachTitleLbl = nil,
    coachBtns = {},
    coachDetails = {},

    -- 独立结算屏
    resultView = nil,
    resTitleLbl = nil,
    resScoreLbl = nil,
    mvpIcon = nil,
    mvpTitleLbl = nil,
    mvpStatLbl = nil,
    hotLbl1 = nil,
    hotLbl2 = nil,
    sponsorRow = nil,
    sponsorTitle = nil,
    sponsorAmount = nil,
    sponsorBtn = nil,
    resBtn = nil,

    -- Tab 2: 阵容（单人聚焦大立绘 + 5 头像切人）
    roleCards = {},
    heroPortrait = nil,
    heroNameLbl = nil,
    heroTraitLbl = nil,
    heroPowerLbl = nil,
    heroWageLbl = nil,
    modeBuddyBtn = nil,
    modeStarBtn = nil,
    trainBtn = nil,
    upgBtn = nil,

    -- Tab 3: 基地（日常备战 + 2×2 设施格）
    scrimCard = nil,
    scrimSubLbl = nil,
    rehabCard = nil,
    rehabSubLbl = nil,
    facCards = {},
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function notifyDirty()
    if onDirtyCb_ then onDirtyCb_() end
end

local function shortPower(v)
    local n = math.floor(tonumber(v) or 0)
    if n >= 1000 then
        local hi = math.floor(n / 1000)
        local lo = n % 1000
        return string.format("%d,%03d", hi, lo)
    end
    return tostring(n)
end

local function finishMatchCommit()
    local s = GameEngine.state
    if s and matchData_ and not matchData_.committed then
        local ok, ceremony = EsportsClub.CommitMatch(s, matchData_, SaveService and SaveService.prefs)
        if not ok then return end
        SaveService.CheckpointLocal(s)
        if SaveService and SaveService.SavePrefs then SaveService.SavePrefs() end
        pendingCeremony_ = ceremony
    end
    local cer = pendingCeremony_
    pendingCeremony_ = nil
    matchData_ = nil
    stage_ = "prep"
    notifyDirty()
    if cer and onChampionCb_ then
        EsportsMatchModal.Close()
        onChampionCb_(cer)
    else
        EsportsMatchModal.Refresh()
    end
end

local function buildBracketBar()
    local kids = {}
    for i = 1, 4 do
        local dot = UI.Panel {
            width = (i == 4) and 18 or 14,
            height = (i == 4) and 18 or 14,
            borderRadius = 9,
            backgroundColor = UITheme.C.cyan,
            justifyContent = "center", alignItems = "center",
            flexShrink = 0,
            children = {
                UI.Label {
                    text = (i == 4) and "冠" or "",
                    fontSize = 8.5, fontWeight = "bold", color = { 24, 18, 6, 255 },
                    whiteSpace = "nowrap",
                },
            },
        }
        refs.bracketDots[i] = dot
        kids[#kids + 1] = dot
        if i < 4 then
            local line = UI.Panel {
                flexGrow = 1, flexBasis = 0, height = 3, borderRadius = 2,
                backgroundColor = { 76, 98, 132, 180 },
            }
            refs.bracketLines[i] = line
            kids[#kids + 1] = line
        end
    end
    return UI.Row {
        width = "76%", height = 20, alignSelf = "center",
        alignItems = "center", justifyContent = "center",
        children = kids,
    }
end

function EsportsMatchModal.Build(onDirty, onChampion)
    onDirtyCb_ = onDirty
    onChampionCb_ = onChampion

    local closeBtn = UITheme.Button {
        id = "clubCloseBtn",
        text = "×", variant = "slate", width = 28, height = 26, fontSize = 14, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            if stage_ == "live" then return end
            Audio.Play("wb_click")
            if ModalNav.HasBack() then
                ModalNav.Back(function() EsportsMatchModal.Close() end)
            else
                EsportsMatchModal.Close()
            end
        end,
    }
    refs.closeBtn = closeBtn
    local backBtn = ModalNav.CreateBackButton(function()
        if stage_ == "live" then return false end
        EsportsMatchModal.Close()
    end, { id = "clubNavBack", width = 52, height = 26, fontSize = 10.5, always = true })

    -- ===== Hub 公共顶栏（极简 3 行） =====
    refs.powerLbl = UI.Label { text = "战力 0", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    local headerRow = UI.Row {
        width = "100%", height = 34, gap = 8, alignItems = "center", flexShrink = 0,
        children = {
            UITheme.HDImage { src = OUR_CREST, width = 32, height = 32, flexShrink = 0 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1,
                children = {
                    UI.Label { text = "极速俱乐部", fontSize = 14, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
                    refs.powerLbl,
                },
            },
            backBtn,
            closeBtn,
        },
    }

    refs.synPillLbl = UI.Label { text = "默契 55%", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    refs.formPillLbl = UI.Label { text = "状态 良好", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.patchPillLbl = UI.Label { text = "v14.6", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    local statusStrip = UI.Row {
        width = "100%", height = 22, gap = 6, flexShrink = 0, alignItems = "center",
        children = {
            UI.Panel {
                flexGrow = 1, flexBasis = 0, height = 22, paddingHorizontal = 4, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, refs.synPillLbl },
            },
            UI.Panel {
                flexGrow = 1, flexBasis = 0, height = 22, paddingHorizontal = 4, justifyContent = "center", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, refs.formPillLbl },
            },
            UI.Panel {
                width = 72, height = 22, paddingHorizontal = 4, justifyContent = "center", alignItems = "center", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, refs.patchPillLbl },
            },
        },
    }

    local tabDefs = { "赛事", "阵容", "基地" }
    local tabKids = {}
    for i = 1, 3 do
        local idx = i
        local b = UITheme.Button {
            text = tabDefs[i], variant = (i == 1) and "gold" or "slate",
            flexGrow = 1, flexBasis = 0, height = 30, fontSize = 12, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                activeTab_ = idx
                EsportsMatchModal.Refresh()
            end,
        }
        refs.tabBtns[i] = b
        tabKids[i] = b
    end
    local tabBar = UI.Row { width = "100%", height = 30, gap = 6, flexShrink = 0, children = tabKids }

    refs.hubChrome = UI.Column {
        width = "100%", gap = 8, flexShrink = 0,
        children = { headerRow, statusStrip, tabBar },
    }

    -- ===== Tab 1: 赛事 VS 主舞台 =====
    refs.prevLgBtn = UITheme.Button {
        text = "◀", variant = "slate", width = 32, height = 26, fontSize = 11, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            local leagues = P2Data.PRO_LEAGUES or {}
            if #leagues == 0 then return end
            Audio.Play("wb_click")
            selLeagueIdx_ = ((selLeagueIdx_ - 2) % #leagues) + 1
            EsportsMatchModal.Refresh()
        end,
    }
    refs.nextLgBtn = UITheme.Button {
        text = "▶", variant = "slate", width = 32, height = 26, fontSize = 11, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            local leagues = P2Data.PRO_LEAGUES or {}
            if #leagues == 0 then return end
            Audio.Play("wb_click")
            selLeagueIdx_ = (selLeagueIdx_ % #leagues) + 1
            EsportsMatchModal.Refresh()
        end,
    }
    refs.lgTitleLbl = UI.Label {
        text = "银龙杯 · 总决赛", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    refs.ourPowerLbl = UI.Label { text = "0", fontSize = 17, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    refs.rivalCrest = UITheme.HDImage { src = DEFAULT_RIVAL_CREST, width = 88, height = 88, flexShrink = 0 }
    refs.rivalNameLbl = UI.Label { text = "强敌战队", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
    refs.rivalPowerLbl = UI.Label { text = "0", fontSize = 17, fontWeight = "bold", color = UITheme.C.amber, whiteSpace = "nowrap" }
    refs.boLbl = UI.Label { text = "BO5", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.stageMetaLbl = UI.Label { text = "胜率 50%  ·  奖金 ¥0", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", textAlign = "center", whiteSpace = "nowrap" }

    local vsPoster = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, paddingHorizontal = 10, paddingVertical = 14, gap = 12,
        flexDirection = "column", justifyContent = "space-between", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "hero" },
            UI.Column {
                width = "100%", gap = 8, alignItems = "center",
                children = {
                    UI.Row { width = "100%", alignItems = "center", gap = 6, children = { refs.prevLgBtn, refs.lgTitleLbl, refs.nextLgBtn } },
                    buildBracketBar(),
                },
            },
            UI.Row {
                width = "100%", alignItems = "center", justifyContent = "space-between", gap = 4,
                children = {
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, alignItems = "center", gap = 6,
                        children = {
                            UITheme.HDImage { src = OUR_CREST, width = 88, height = 88, flexShrink = 0 },
                            UI.Label { text = "极速俱乐部", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap" },
                            refs.ourPowerLbl,
                        },
                    },
                    UI.Column {
                        width = 56, alignItems = "center", justifyContent = "center", gap = 4, flexShrink = 0,
                        children = {
                            UITheme.HDImage { src = "ui_hd/icons/esports_trophy.png", width = 32, height = 32 },
                            UI.Label { text = "VS", fontSize = 22, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
                            UI.Panel {
                                height = 18, paddingHorizontal = 7, justifyContent = "center", alignItems = "center",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                children = { UITheme.NineSlice { preset = "pill" }, refs.boLbl },
                            },
                        },
                    },
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, alignItems = "center", gap = 6,
                        children = {
                            refs.rivalCrest,
                            refs.rivalNameLbl,
                            refs.rivalPowerLbl,
                        },
                    },
                },
            },
            refs.stageMetaLbl,
        },
    }

    refs.startMatchBtn = UITheme.Button {
        id = "clubStart", text = "开始对决", variant = "gold", width = 216, height = 40, fontSize = 14, alignSelf = "center",
        onClick = function()
            Audio.Play("wb_click")
            stage_ = "bp"
            EsportsMatchModal.Refresh()
        end,
    }

    refs.tabViews[1] = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, gap = 12, alignItems = "center",
        children = { vsPoster, refs.startMatchBtn },
    }

    -- ===== Tab 2: 阵容（单人聚焦大立绘 + 5 头像切人） =====
    local roleKids = {}
    for i, r in ipairs(P2Data.PRO_ROLES or {}) do
        local idx = i
        local bgNorm = UITheme.NineSlice { preset = "cell" }
        local bgSel = UITheme.NineSlice { preset = "cell_sel" }
        bgSel:SetVisible(i == selRoleIdx_)
        local pImg = UITheme.HeroBanner { src = "portraits/buddy_ajie.png", width = 42, height = 42, radius = 7, scrim = false, fit = "contain", flexShrink = 0 }
        local rLbl = UI.Label { text = r.short, fontSize = 9, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        refs.roleCards[i] = { roleId = r.id, bgNorm = bgNorm, bgSel = bgSel, img = pImg, lbl = rLbl }
        roleKids[i] = UI.Panel {
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 62, paddingVertical = 3, gap = 1,
            flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            onClick = function()
                Audio.Play("wb_click")
                selRoleIdx_ = idx
                EsportsMatchModal.Refresh()
            end,
            children = { bgNorm, bgSel, pImg, rLbl },
        }
    end

    refs.heroPortrait = UITheme.HeroBanner { src = "portraits/npc_kshen.png", width = 124, height = 124, radius = 14, scrim = false, fit = "contain", flexShrink = 0 }
    refs.heroNameLbl = UI.Label { text = "K神 · 全明星", fontSize = 15, fontWeight = "bold", color = UITheme.C.white, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.heroTraitLbl = UI.Label { text = "大心脏 · +100情怀", fontSize = 10, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.heroPowerLbl = UI.Label { text = "2,458", fontSize = 22, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    refs.heroWageLbl = UI.Label { text = "日薪 ¥1,402 · 特训 Lv.3", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }

    local heroShowcase = UI.Panel {
        width = "100%", flexGrow = 1, flexBasis = 0, paddingHorizontal = 12, paddingVertical = 14, gap = 14,
        flexDirection = "row", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.heroPortrait,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 7,
                children = {
                    refs.heroNameLbl,
                    UI.Panel {
                        height = 22, paddingHorizontal = 9, alignSelf = "flex-start", justifyContent = "center", alignItems = "center",
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = { UITheme.NineSlice { preset = "pill" }, refs.heroTraitLbl },
                    },
                    UI.Column {
                        gap = 1,
                        children = {
                            UI.Label { text = "当前战力", fontSize = 9.5, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                            refs.heroPowerLbl,
                        },
                    },
                    refs.heroWageLbl,
                },
            },
        },
    }

    refs.modeBuddyBtn = UITheme.Button {
        text = "老友破境", variant = "gold", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            local s = GameEngine.state
            if s then Audio.Play("wb_click"); EsportsClub.SetRecruitMode(s, "buddy"); EsportsMatchModal.Refresh() end
        end,
    }
    refs.modeStarBtn = UITheme.Button {
        text = "转会挖星", variant = "slate", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, paddingHorizontal = 4,
        onClick = function()
            local s = GameEngine.state
            if s then Audio.Play("wb_click"); EsportsClub.SetRecruitMode(s, "star"); EsportsMatchModal.Refresh() end
        end,
    }

    refs.trainBtn = UITheme.Button {
        text = "个人特训", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 40, fontSize = 12, paddingHorizontal = 4,
        onClick = function()
            local s = GameEngine.state
            local r = (P2Data.PRO_ROLES or {})[selRoleIdx_]
            if s and r and EsportsClub.TrainRole(s, r.id, SaveService and SaveService.prefs) then
                notifyDirty()
                EsportsMatchModal.Refresh()
            end
        end,
    }
    refs.upgBtn = UITheme.Button {
        text = "老友破境", variant = "gold", flexGrow = 1, flexBasis = 0, height = 40, fontSize = 12, paddingHorizontal = 4,
        onClick = function()
            local s = GameEngine.state
            local r = (P2Data.PRO_ROLES or {})[selRoleIdx_]
            if s and r and EsportsClub.UpgradeRoleTier(s, r.id, SaveService and SaveService.prefs) then
                notifyDirty()
                EsportsMatchModal.Refresh()
            end
        end,
    }

    refs.tabViews[2] = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, gap = 8, alignItems = "center",
        children = {
            UI.Row { width = "100%", gap = 5, flexShrink = 0, children = roleKids },
            heroShowcase,
            UI.Row { width = 224, gap = 6, flexShrink = 0, alignSelf = "center", children = { refs.modeBuddyBtn, refs.modeStarBtn } },
            UI.Row { width = "100%", gap = 10, flexShrink = 0, children = { refs.trainBtn, refs.upgBtn } },
        },
    }
    setVis(refs.tabViews[2], false)

    -- ===== Tab 3: 基地（日常备战 + 2×2 设施大方格） =====
    refs.scrimSubLbl = UI.Label { text = "+默契 ¥1.7万", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    refs.scrimCard = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 62, paddingHorizontal = 9, gap = 8,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function()
            local s = GameEngine.state
            if s and EsportsClub.RunScrim(s, SaveService and SaveService.prefs) then
                notifyDirty()
                EsportsMatchModal.Refresh()
            end
        end,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UITheme.HeroBanner { src = "icons/cafe/exp_train.jpg", width = 40, height = 40, radius = 8, scrim = false, fit = "cover", flexShrink = 0 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                children = {
                    UI.Label { text = "约训练赛", fontSize = 12, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
                    refs.scrimSubLbl,
                },
            },
        },
    }

    refs.rehabSubLbl = UI.Label { text = "+状态 ¥9,000", fontSize = 10, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.rehabCard = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 62, paddingHorizontal = 9, gap = 8,
        flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function()
            local s = GameEngine.state
            if s and EsportsClub.RunRehab(s, SaveService and SaveService.prefs) then
                notifyDirty()
                EsportsMatchModal.Refresh()
            end
        end,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UITheme.HeroBanner { src = "icons/cafe/lounge.jpg", width = 40, height = 40, radius = 8, scrim = false, fit = "cover", flexShrink = 0 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                children = {
                    UI.Label { text = "理疗休整", fontSize = 12, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
                    refs.rehabSubLbl,
                },
            },
        },
    }

    local facRow1, facRow2 = {}, {}
    for i, fac in ipairs(P2Data.CLUB_FACILITIES or {}) do
        local facId = fac.id
        local lvLbl = UI.Label { text = "Lv.0/5", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        local priceLbl = UI.Label { text = "¥4.0万", fontSize = 10, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
        local card = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = "100%", padding = 9, gap = 6,
            flexDirection = "column", alignItems = "center", justifyContent = "space-between",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            onClick = function()
                local s = GameEngine.state
                if s and EsportsClub.UpgradeFacility(s, facId, SaveService and SaveService.prefs) then
                    notifyDirty()
                    EsportsMatchModal.Refresh()
                end
            end,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UI.Row {
                    width = "100%", justifyContent = "flex-start",
                    children = {
                        UI.Panel {
                            height = 18, paddingHorizontal = 6, justifyContent = "center", alignItems = "center",
                            borderWidth = 0, backgroundColor = UITheme.C.transparent,
                            children = { UITheme.NineSlice { preset = "pill" }, lvLbl },
                        },
                    },
                },
                UITheme.HeroBanner { src = fac.icon, width = 56, height = 56, radius = 10, scrim = false, fit = "cover", flexShrink = 0 },
                UI.Label { text = fac.name, fontSize = 12, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" },
                UI.Panel {
                    height = 22, paddingHorizontal = 12, justifyContent = "center", alignItems = "center",
                    borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = { UITheme.NineSlice { preset = "pill" }, priceLbl },
                },
            },
        }
        refs.facCards[i] = { cfg = fac, card = card, lvLbl = lvLbl, priceLbl = priceLbl }
        if i <= 2 then facRow1[#facRow1 + 1] = card else facRow2[#facRow2 + 1] = card end
    end

    refs.tabViews[3] = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, gap = 8,
        children = {
            UI.Row { width = "100%", gap = 8, flexShrink = 0, children = { refs.scrimCard, refs.rehabCard } },
            UI.Row { width = "100%", flexGrow = 1, flexBasis = 0, gap = 8, children = facRow1 },
            UI.Row { width = "100%", flexGrow = 1, flexBasis = 0, gap = 8, children = facRow2 },
        },
    }
    setVis(refs.tabViews[3], false)

    -- ===== 独立 10 秒赛前 BP 屏（Concept 2） =====
    local bpCloseBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 26, fontSize = 14, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            stage_ = "prep"
            EsportsMatchModal.Refresh()
        end,
    }
    refs.bpRateLbl = UI.Label { text = "胜率 50%", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.bpEnemyCrest = UITheme.HDImage { src = DEFAULT_RIVAL_CREST, width = 24, height = 24, flexShrink = 0 }
    refs.bpEnemyLbl = UI.Label { text = "帝都皇朝 · 稳健控龙 · 王牌中单", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }

    refs.banNote = UI.Label { text = "", width = "100%", fontSize = 12, color = UITheme.C.textSub }
    local banKids = {}
    for i, bCfg in ipairs(P2Data.PRO_BANS or {}) do
        local idx = i
        local b = UITheme.Button {
            id = bCfg.id, text = bCfg.short or bCfg.name, variant = (i == 1) and "cyan" or "slate",
            flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 4,
            onClick = function()
                Audio.Play("wb_click")
                selBanIdx_ = idx
                EsportsMatchModal.Refresh()
            end,
        }
        refs.banBtns[i] = b
        banKids[i] = b
    end

    local tacKids = {}
    for i, t in ipairs(P2Data.TEAM_TACTICS or {}) do
        local idx = i
        local bgNorm = UITheme.NineSlice { preset = "cell" }
        local bgSel = UITheme.NineSlice { preset = "cell_sel" }
        bgSel:SetVisible(i == selTacticIdx_)
        local tagLbl = UI.Label { text = t.counterTip or "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
        local nameLbl = UI.Label { text = t.name, fontSize = 11.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" }
        local cardBtn = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 166, paddingHorizontal = 4, paddingVertical = 12, gap = 8,
            flexDirection = "column", alignItems = "center", justifyContent = "space-between",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            onClick = function()
                Audio.Play("wb_click")
                selTacticIdx_ = idx
                EsportsMatchModal.Refresh()
            end,
            children = {
                bgNorm, bgSel,
                UI.Panel {
                    height = 18, paddingHorizontal = 6, justifyContent = "center", alignItems = "center",
                    borderWidth = 0, backgroundColor = UITheme.C.transparent,
                    children = { UITheme.NineSlice { preset = "pill" }, tagLbl },
                },
                UITheme.HeroBanner { src = t.icon, width = 66, height = 66, radius = 10, scrim = false, fit = "cover", flexShrink = 0 },
                nameLbl,
            },
        }
        refs.tacticBtns[i] = { panel = cardBtn, bgNorm = bgNorm, bgSel = bgSel, cfg = t, tagLbl = tagLbl, nameLbl = nameLbl }
        tacKids[i] = cardBtn
    end

    local bpBackBtn = UITheme.Button {
        text = "返回", variant = "slate", width = 106, height = 40, fontSize = 13, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            stage_ = "prep"
            EsportsMatchModal.Refresh()
        end,
    }
    refs.bpLockBtn = UITheme.Button {
        id = "clubLock", text = "锁定出征", variant = "gold", flexGrow = 1, flexBasis = 0, height = 40, fontSize = 13.5,
        onClick = function()
            local s = GameEngine.state
            if not s or stage_ ~= "bp" then return end
            local lg = (P2Data.PRO_LEAGUES or {})[selLeagueIdx_]
            local ban = (P2Data.PRO_BANS or {})[selBanIdx_]
            local tac = (P2Data.TEAM_TACTICS or {})[selTacticIdx_]
            local md = EsportsClub.PrepareMatch(s, lg and lg.id or "netcafe", tac and tac.id or "steady", ban and ban.id or "ban_core", GameEngine.rng)
            if not md then return end
            matchData_ = md
            SaveService.CheckpointLocal(s)
            stage_ = "live"
            shownGames_ = 1
            tickAccum_ = 0
            Audio.Play("sfx_victory")
            notifyDirty()
            EsportsMatchModal.Refresh()
        end,
    }

    refs.bpView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, gap = 14, justifyContent = "space-between",
        children = {
            UI.Row {
                width = "100%", height = 32, gap = 8, alignItems = "center", flexShrink = 0,
                children = {
                    UI.Label { text = "赛前 BP", fontSize = 16, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap" },
                    UI.Panel {
                        height = 24, paddingHorizontal = 10, justifyContent = "center", alignItems = "center", flexShrink = 0,
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = { UITheme.NineSlice { preset = "pill" }, refs.bpRateLbl },
                    },
                    bpCloseBtn,
                },
            },
            UI.Panel {
                width = "100%", height = 38, paddingHorizontal = 10, gap = 8, flexShrink = 0,
                flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, refs.bpEnemyCrest, refs.bpEnemyLbl },
            },
            UI.Column {
                width = "100%", gap = 6, flexShrink = 0,
                children = {
                    refs.banNote,
                    UI.Row { width = "100%", gap = 8, children = banKids },
                },
            },
            UI.Column {
                width = "100%", gap = 6, flexGrow = 1, flexBasis = 0, justifyContent = "center",
                children = {
                    UI.Label { text = "战术 Pick（克制+9% / 版本+6%）", fontSize = 11, fontWeight = "bold", color = UITheme.C.textSub, whiteSpace = "nowrap" },
                    UI.Row { width = "100%", gap = 8, children = tacKids },
                },
            },
            UI.Row { width = "100%", gap = 10, flexShrink = 0, children = { bpBackBtn, refs.bpLockBtn } },
        },
    }
    setVis(refs.bpView, false)

    -- ===== 独立 LIVE 直播间（宽松全幅空间） =====
    refs.liveTagLbl = UI.Label { text = "● LIVE · BO3", fontSize = 11, fontWeight = "bold", color = UITheme.C.red, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.liveScoreLbl = UI.Label { text = "极速 0 : 0 强敌", fontSize = 21, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.liveKillLbl = UI.Label { text = "人头比 0 : 0", fontSize = 11, color = UITheme.C.textSub, whiteSpace = "nowrap" }
    refs.goldDiffLbl = UI.Label { text = "经济 +0.0k", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
    refs.goldFillL = UI.Panel { flexGrow = 1, flexBasis = 0, height = 10, backgroundColor = UITheme.C.cyan, borderRadius = 5 }
    refs.goldFillR = UI.Panel { flexGrow = 1, flexBasis = 0, height = 10, backgroundColor = UITheme.C.red, borderRadius = 5 }

    local tlKids = {}
    for i = 1, 3 do
        local lb = UI.Label { text = "赛场激战中...", fontSize = 13, color = UITheme.C.text, width = "100%", whiteSpace = "nowrap" }
        refs.timelineLbls[i] = lb
        tlKids[i] = UI.Panel {
            width = "100%", height = 34, paddingHorizontal = 10, justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "pill" }, lb },
        }
    end
    refs.danmakuLbl = UI.Label { text = "【弹幕】准备开打，兄弟们冲！", fontSize = 10.5, color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }

    refs.coachTitleLbl = UI.Label { text = "", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center" }
    local columns = {}
    for i = 1, 2 do
        refs.coachBtns[i] = UITheme.Button {
            id = "clubCall" .. i, text = "", variant = i == 1 and "cyan" or "slate",
            width = "100%", height = 42, fontSize = 13, paddingHorizontal = 3,
            onClick = function()
                if not isOpen_ or stage_ ~= "live" or not matchData_ or not matchData_.awaitingCoachCall
                    or tickAccum_ < 0.4 then return end
                local choice = matchData_.coachOptions[i]
                EsportsClub.ApplyCoachCall(GameEngine.state, matchData_, choice.id, GameEngine.rng)
                shownGames_ = #matchData_.games
                tickAccum_ = 0
                Audio.Play("wb_click")
                SaveService.CheckpointLocal(GameEngine.state)
                EsportsMatchModal.Refresh()
            end,
        }
        refs.coachDetails[i] = UI.Label { text = "", fontSize = 12, color = UITheme.C.text, width = "100%", textAlign = "center" }
        columns[i] = UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 5, children = { refs.coachBtns[i], refs.coachDetails[i] } }
    end
    refs.callRow = UI.Row { width = "100%", gap = 8, children = columns }
    refs.reviewBtn = UITheme.Button {
        id = "clubReview", text = "查看复盘", variant = "gold", width = 166, height = 42, alignSelf = "center",
        onClick = function()
            if not matchData_ or matchData_.awaitingCoachCall or tickAccum_ < 0.4 then return end
            Audio.Play("wb_click")
            stage_ = "result"
            EsportsMatchModal.Refresh()
        end,
    }
    refs.coachBox = UI.Panel {
        width = "100%", height = 114, padding = 10, gap = 8, flexDirection = "column", flexShrink = 0, justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell_sel" },
            refs.coachTitleLbl,
            refs.callRow, refs.reviewBtn,
        },
    }

    refs.liveView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, gap = 12, justifyContent = "space-between",
        children = {
            UI.Column { width = "100%", gap = 6, alignItems = "center", children = {
                UI.Row { width = "100%", alignItems = "center", children = {
                    UI.Panel { width = 32 }, UI.Panel { flexGrow = 1, flexBasis = 0, children = { refs.liveTagLbl } },
                    UITheme.Button { id = "clubLeave", text = "×", variant = "slate", width = 32, height = 30, paddingHorizontal = 0,
                        onClick = function() EsportsMatchModal.Close() end },
                } },
                refs.liveScoreLbl,
            } },
            UI.Column {
                width = "100%", gap = 6,
                children = {
                    UI.Row { width = "100%", justifyContent = "space-between", children = { refs.liveKillLbl, refs.goldDiffLbl } },
                    UI.Row { width = "100%", height = 10, gap = 2, children = { refs.goldFillL, refs.goldFillR } },
                },
            },
            UI.Column { width = "100%", gap = 8, flexGrow = 1, flexBasis = 0, justifyContent = "center", children = tlKids },
            UI.Panel {
                width = "100%", height = 28, paddingHorizontal = 10, justifyContent = "center", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, refs.danmakuLbl },
            },
            refs.coachBox,
        },
    }
    setVis(refs.liveView, false)

    -- ===== 独立 FMVP & 热搜结算屏 =====
    refs.resTitleLbl = UI.Label { text = "比赛结束", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.resScoreLbl = UI.Label { text = "极速 2 : 1 强敌", fontSize = 23, fontWeight = "bold", color = UITheme.C.white, width = "100%", textAlign = "center", whiteSpace = "nowrap" }
    refs.mvpIcon = UITheme.HeroBanner { src = "portraits/npc_kshen.png", width = 62, height = 62, radius = 10, scrim = false, fit = "contain", flexShrink = 0 }
    refs.mvpTitleLbl = UI.Label { text = "本场 MVP · K神", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.mvpStatLbl = UI.Label { text = "KDA 10/1/8 · 参团率 80%", fontSize = 10.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.hotLbl1 = UI.Label { text = "热搜#1：", fontSize = 10.5, color = UITheme.C.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.hotLbl2 = UI.Label { text = "热评：", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.sponsorTitle = UI.Label { text = "", fontSize = 13, color = UITheme.C.text, width = "100%" }
    refs.sponsorAmount = UI.Label { text = "", fontSize = 15, color = UITheme.C.gold, width = "100%" }
    -- 赛后赞助红包：看激励视频领取，收入只进网吧公司公账，每场比赛限领一次。
    refs.sponsorBtn = UITheme.Button {
        id = "clubSponsorPacket", text = "看广告领", variant = "gold",
        width = 124, height = 42, fontSize = 14, paddingHorizontal = 4,
        onClick = function()
            local s = GameEngine.state
            local md = matchData_
            if not s or not md or stage_ ~= "result" or md.committed or md.sponsorClaimed then return end
            local amount, title = EsportsClub.GetSponsorPreview(md)
            if not amount or amount <= 0 then return end
            Audio.Play("wb_click")
            AdService.ShowRewardAd(
                "p2_club_sponsor",
                string.format("%s：公司公账 +%s", title or "赞助红包", UITheme.FormatCash(amount)),
                function()
                    local cur = GameEngine.state
                    if not cur or matchData_ ~= md then return end
                    local okClaim = EsportsClub.ClaimSponsor(cur, md)
                    if okClaim then
                        SaveService.CheckpointLocal(cur)
                        if SaveService and SaveService.SavePrefs then SaveService.SavePrefs() end
                        EsportsMatchModal.Refresh()
                        notifyDirty()
                    end
                end,
                function()
                    if matchData_ == md then EsportsMatchModal.Refresh() end
                end
            )
        end,
    }
    refs.sponsorBtn:SetBtnDisabled(true)
    refs.sponsorRow = UI.Row {
        width = "100%", height = 54, flexShrink = 0, paddingHorizontal = 10, gap = 8, alignItems = "center",
        children = {
            UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3,
                children = { refs.sponsorTitle, refs.sponsorAmount } },
            refs.sponsorBtn,
        },
    }
    refs.resBtn = UITheme.Button {
        id = "clubClaim", text = "收下战果", variant = "gold", width = 236, height = 42, fontSize = 13.5, alignSelf = "center",
        onClick = function()
            Audio.Play("wb_click")
            finishMatchCommit()
        end,
    }
    refs.resultView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, gap = 14, justifyContent = "space-between", alignItems = "center",
        children = {
            UI.Column { width = "100%", gap = 6, alignItems = "center", children = { refs.resTitleLbl, refs.resScoreLbl } },
            UI.Panel {
                width = "100%", padding = 12, gap = 12, flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    refs.mvpIcon,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, children = { refs.mvpTitleLbl, refs.mvpStatLbl } },
                },
            },
            UI.Panel {
                width = "100%", paddingHorizontal = 12, paddingVertical = 10, gap = 6, flexDirection = "column",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "pill" }, refs.hotLbl1, refs.hotLbl2 },
            },
            refs.sponsorRow, refs.resBtn,
        },
    }
    setVis(refs.resultView, false)

    local card = UI.Panel {
        id = "clubCard", width = "92%", maxWidth = 372, height = 516, padding = 12, gap = 10, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            refs.hubChrome,
            refs.tabViews[1],
            refs.tabViews[2],
            refs.tabViews[3],
            refs.bpView,
            refs.liveView,
            refs.resultView,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0, zIndex = 65,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, paddingVertical = 4,
        onClick = function()
            if stage_ ~= "live" then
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
    if not isOpen_ or stage_ ~= "live" or not matchData_ then return end
    if tickAccum_ >= 0.4 then return end
    tickAccum_ = tickAccum_ + (dt or 0)
    if tickAccum_ >= 0.4 then
        for _, btn in ipairs(refs.coachBtns) do btn:SetBtnDisabled(false) end
        refs.reviewBtn:SetBtnDisabled(false)
    end
end

function EsportsMatchModal.ForceShowCoachPauseForPreview()
    if not matchData_ or not matchData_.awaitingCoachCall then return end
    shownGames_ = #matchData_.games
    stage_ = "live"
    EsportsMatchModal.Refresh()
end

function EsportsMatchModal.Refresh()
    local s = GameEngine.state
    if not s or s.phase ~= 2 or not overlay_ then return end
    local club = EsportsClub.Ensure(s)
    local formed = (club and club.formed == true)
    local teamPower = EsportsClub.GetTeamPower(s)
    local patch = EsportsClub.GetCurrentPatch(s)
    local fBand = EsportsClub.GetFormBand(club and club.form)

    local isHub = (stage_ == "prep")
    setVis(refs.hubChrome, isHub)
    setVis(refs.tabViews[1], isHub and activeTab_ == 1)
    if refs.closeBtn then
        if ModalNav.HasBack() then
            refs.closeBtn:SetLabel("‹ 返回")
            refs.closeBtn:SetStyle({ width = 56, fontSize = 11 })
        else
            refs.closeBtn:SetLabel("×")
            refs.closeBtn:SetStyle({ width = 28, fontSize = 14 })
        end
    end
    setVis(refs.tabViews[2], isHub and activeTab_ == 2)
    setVis(refs.tabViews[3], isHub and activeTab_ == 3)
    setVis(refs.bpView, stage_ == "bp")
    setVis(refs.liveView, stage_ == "live")
    setVis(refs.resultView, stage_ == "result")

    local leagues = P2Data.PRO_LEAGUES or {}
    if selLeagueIdx_ < 1 or selLeagueIdx_ > #leagues then selLeagueIdx_ = 1 end
    local lg = leagues[selLeagueIdx_]
    local banCfg = (P2Data.PRO_BANS or {})[selBanIdx_] or (P2Data.PRO_BANS or {})[1]
    local tacCfg = (P2Data.TEAM_TACTICS or {})[selTacticIdx_] or (P2Data.TEAM_TACTICS or {})[1]
    local prob, bpInfo = EsportsClub.EstimateWinProb(s, lg and lg.id or "netcafe", tacCfg.id, banCfg.id)
    local stCfg = bpInfo and bpInfo.stageCfg
    local stIdx = (bpInfo and bpInfo.stageIdx) or 1
    local stTotal = (bpInfo and bpInfo.totalStages) or 1
    local rivalCrestPath = (lg and lg.crest) or DEFAULT_RIVAL_CREST

    if isHub then
        refs.powerLbl:SetText(formed and ("战力 " .. shortPower(teamPower)) or "未建队")
        refs.synPillLbl:SetText(string.format("默契 %d%%", (club and club.synergy) or 55))
        refs.formPillLbl:SetText("状态 " .. fBand.label)
        refs.patchPillLbl:SetText(patch.ver)
        for i = 1, 3 do
            refs.tabBtns[i]:SetVariant(i == activeTab_ and "gold" or "slate")
        end

        if activeTab_ == 1 and lg and stCfg then
            local unlocked = EsportsClub.IsLeagueUnlocked(s, selLeagueIdx_)
            local wonCup = (club and club.cupsWon and club.cupsWon[lg.id] == true)
            local canToday = EsportsClub.CanPlayToday(s)
            refs.lgTitleLbl:SetText((wonCup and "✓ " or (unlocked and "" or "锁 ")) .. lg.short .. " · " .. stCfg.name)
            for i = 1, 4 do
                local dot = refs.bracketDots[i]
                if i <= stTotal then
                    dot:SetVisible(true)
                    local isDone = wonCup or (i < stIdx)
                    local isCur = (not wonCup) and (i == stIdx)
                    local isLast = (i == stTotal)
                    if isLast then
                        dot:SetStyle({ backgroundColor = (isDone or isCur) and UITheme.C.gold or { 78, 86, 108, 220 } })
                    else
                        dot:SetStyle({ backgroundColor = isDone and UITheme.C.cyan or (isCur and UITheme.C.gold or { 66, 78, 102, 220 }) })
                    end
                else
                    dot:SetVisible(false)
                end
                if i <= 3 then
                    local ln = refs.bracketLines[i]
                    ln:SetVisible(i < stTotal)
                    local filled = wonCup or (i < stIdx)
                    ln:SetStyle({ backgroundColor = filled and UITheme.C.cyan or { 68, 82, 110, 170 } })
                end
            end

            refs.ourPowerLbl:SetText(shortPower(teamPower))
            refs.rivalCrest:SetSource(rivalCrestPath)
            refs.rivalNameLbl:SetText(stCfg.rival)
            refs.rivalPowerLbl:SetText(shortPower(stCfg.recPower))
            refs.boLbl:SetText("BO" .. tostring(stCfg.bo or 3))
            local stPrize = EsportsClub.GetStagePrize(s, lg, stCfg)
            refs.stageMetaLbl:SetText(string.format("首局胜率 %d%%  ·  奖金 %s", math.floor(prob * 100 + 0.5), UITheme.FormatCash(stPrize)))

            local canStart = formed and unlocked and canToday
            refs.startMatchBtn:SetBtnDisabled(not canStart)
            if not formed then refs.startMatchBtn:SetLabel("需先组建俱乐部")
            elseif not unlocked then refs.startMatchBtn:SetLabel("先夺上一级冠军")
            elseif not canToday then refs.startMatchBtn:SetLabel("今日已赛 · 明日")
            else refs.startMatchBtn:SetLabel("开始对决") end

        elseif activeTab_ == 2 then
            local roster = EsportsClub.GetRosterList(s)
            for i, rc in ipairs(refs.roleCards) do
                local info = roster[i]
                if info then
                    rc.img:SetSource(info.icon)
                end
                local isSel = (i == selRoleIdx_)
                rc.bgNorm:SetVisible(not isSel)
                rc.bgSel:SetVisible(isSel)
                rc.lbl:SetFontColor(isSel and UITheme.C.gold or UITheme.C.cyan)
            end
            local curInfo = roster[selRoleIdx_] or roster[1]
            if curInfo then
                refs.heroPortrait:SetSource(curInfo.icon)
                refs.heroNameLbl:SetText(curInfo.displayName .. " · " .. curInfo.displayTier)
                local bTxt = curInfo.bondBonus > 0 and (" · +" .. tostring(curInfo.bondBonus) .. "情怀") or ""
                refs.heroTraitLbl:SetText(curInfo.trait .. bTxt)
                refs.heroPowerLbl:SetText(shortPower(curInfo.effectivePower))
                refs.heroWageLbl:SetText(string.format("日薪 ¥%d · 特训 Lv.%d/5", curInfo.wage, curInfo.trainLv))

                local tCost = EsportsClub.GetTrainCost(s, curInfo.role.id)
                local canTr = formed and EsportsClub.CanTrainRoleToday(s, curInfo.role.id) and State.GetCompanyCash(s) >= tCost
                refs.trainBtn:SetLabel(curInfo.trainLv >= 5 and "特训已满" or (curInfo.trainedToday and "今日已训" or ("特训 " .. UITheme.FormatCash(tCost))))
                refs.trainBtn:SetBtnDisabled(not canTr)

                local nextOpt = EsportsClub.GetNextUpgradeForRole(s, curInfo.role.id)
                if not formed then
                    refs.upgBtn:SetLabel("未建队")
                    refs.upgBtn:SetBtnDisabled(true)
                elseif not nextOpt then
                    refs.upgBtn:SetLabel("世界传奇")
                    refs.upgBtn:SetBtnDisabled(true)
                else
                    refs.upgBtn:SetLabel((nextOpt.isAwaken and "破境 " or "签约 ") .. UITheme.FormatCash(nextOpt.cost))
                    refs.upgBtn:SetBtnDisabled(State.GetCompanyCash(s) < (nextOpt.cost or 0))
                end
            end
            local isBuddyMode = ((club and club.recruitMode) ~= "star")
            refs.modeBuddyBtn:SetVariant(isBuddyMode and "gold" or "slate")
            refs.modeStarBtn:SetVariant((not isBuddyMode) and "gold" or "slate")

        elseif activeTab_ == 3 then
            local scrimCost = EsportsClub.GetScrimCost(s)
            refs.scrimSubLbl:SetText(EsportsClub.CanScrimToday(s) and ("+默契 " .. UITheme.FormatCash(scrimCost)) or "今日已完成")
            refs.scrimSubLbl:SetFontColor(EsportsClub.CanScrimToday(s) and UITheme.C.cyan or UITheme.C.muted)

            local rehabCost = EsportsClub.GetRehabCost(s)
            refs.rehabSubLbl:SetText(EsportsClub.CanRehabToday(s) and ("+状态 " .. UITheme.FormatCash(rehabCost)) or "今日已完成")
            refs.rehabSubLbl:SetFontColor(EsportsClub.CanRehabToday(s) and UITheme.C.green or UITheme.C.muted)

            for _, fc in ipairs(refs.facCards) do
                local fac = fc.cfg
                local lv = (club and club.facilities and club.facilities[fac.id]) or 0
                fc.lvLbl:SetText(string.format("Lv.%d/%d", lv, fac.maxLv or 5))
                if lv >= (fac.maxLv or 5) then
                    fc.priceLbl:SetText("已满级")
                    fc.priceLbl:SetFontColor(UITheme.C.green)
                else
                    local cost = fac.costs[lv + 1] or 0
                    fc.priceLbl:SetText(UITheme.FormatCash(cost))
                    fc.priceLbl:SetFontColor(State.GetCompanyCash(s) >= cost and UITheme.C.gold or UITheme.C.red)
                end
            end
        end

    elseif stage_ == "bp" and lg and stCfg then
        local relTxt = (bpInfo.tacRel == "counter" and " ▲克制") or ((bpInfo.tacRel == "countered" and " ▼被克") or (bpInfo.patchMatch and " ★版本" or ""))
        refs.bpRateLbl:SetText(string.format("首局 %d%%%s", math.floor(prob * 100 + 0.5), relTxt))
        refs.banNote:SetText(bpInfo.banNote)
        refs.banBtns[1]:SetLabel("封" .. ROLE_NAME[bpInfo.aceRole])
        refs.bpRateLbl:SetFontColor(bpInfo.tacRel == "counter" and UITheme.C.green or (bpInfo.tacRel == "countered" and UITheme.C.red or UITheme.C.gold))
        refs.bpEnemyCrest:SetSource(rivalCrestPath)
        refs.bpEnemyLbl:SetText(string.format("%s · %s · 王牌%s", stCfg.rival, STYLE_NAME[stCfg.style] or "稳健", ROLE_NAME[stCfg.aceRole] or "中单"))

        for i, b in ipairs(refs.banBtns) do
            b:SetVariant((i == selBanIdx_) and "cyan" or "slate")
        end
        for i, tb in ipairs(refs.tacticBtns) do
            local isSel = (i == selTacticIdx_)
            tb.bgNorm:SetVisible(not isSel)
            tb.bgSel:SetVisible(isSel)
            local isFav = (tb.cfg.id == patch.favorTactic)
            tb.nameLbl:SetText((isFav and "★" or "") .. tb.cfg.name)
            tb.nameLbl:SetFontColor(isFav and UITheme.C.gold or UITheme.C.white)
            if tb.cfg.beats == stCfg.style then
                tb.tagLbl:SetText("克制 +9%")
                tb.tagLbl:SetFontColor(UITheme.C.green)
            elseif tb.cfg.losesTo == stCfg.style then
                tb.tagLbl:SetText("被克 -7%")
                tb.tagLbl:SetFontColor(UITheme.C.red)
            else
                tb.tagLbl:SetText(isFav and "版本 +6%" or "均势体系")
                tb.tagLbl:SetFontColor(isFav and UITheme.C.gold or UITheme.C.cyan)
            end
        end
        local fee = EsportsClub.GetStageFee(lg, stIdx)
        local canGo = formed and EsportsClub.IsLeagueUnlocked(s, selLeagueIdx_) and EsportsClub.CanPlayToday(s) and State.GetCompanyCash(s) >= fee
        refs.bpLockBtn:SetLabel("锁定出征 " .. UITheme.FormatCash(fee))
        refs.bpLockBtn:SetBtnDisabled(not canGo)

    elseif stage_ == "live" and matchData_ then
        local curIdx = math.max(1, math.min(#matchData_.games, shownGames_))
        local g = matchData_.games[curIdx]
        if g then
            local decTxt = g.isDecider and " · 战歌决胜局!" or (" · 第" .. g.round .. "局")
            refs.liveTagLbl:SetText("● LIVE · " .. matchData_.stageName .. " BO" .. tostring(matchData_.bo) .. decTxt)
            refs.liveTagLbl:SetFontColor(g.isDecider and UITheme.C.gold or UITheme.C.red)
            refs.liveScoreLbl:SetText(string.format("极速 %s %s", g.scoreAfter or "0 : 0", matchData_.rivalName))
            refs.liveKillLbl:SetText("人头比 " .. (g.kills or "0 : 0"))
            refs.goldDiffLbl:SetText("经济 " .. (g.goldDiffText or "+0.0k"))
            refs.goldDiffLbl:SetFontColor((string.sub(g.goldDiffText or "+", 1, 1) == "+") and UITheme.C.green or UITheme.C.red)
            local ratio = g.goldRatio or 0.5
            refs.goldFillL:SetStyle({ flexGrow = math.max(0.15, ratio) })
            refs.goldFillR:SetStyle({ flexGrow = math.max(0.15, 1.0 - ratio) })
            for i = 1, 3 do
                refs.timelineLbls[i]:SetText((g.timeline and g.timeline[i]) or "激战中...")
            end
            refs.danmakuLbl:SetText(matchData_.awaitingCoachCall and ("【弹幕】" .. g.danmaku[(curIdx % 2) + 1])
                or (matchData_.won and "拿下系列赛！" or "比赛结束，回看战术得失"))
        end
        local showPause = matchData_.awaitingCoachCall
        setVis(refs.callRow, showPause)
        setVis(refs.reviewBtn, not showPause)
        if showPause then
            refs.coachTitleLbl:SetText(g.conceded and (g.pressure .. " · 再让风险高") or ("下局防范 · " .. g.pressure))
            for i, opt in ipairs(matchData_.coachOptions) do
                refs.coachBtns[i]:SetLabel(opt.label)
                refs.coachBtns[i]:SetBtnDisabled(tickAccum_ < 0.4)
                refs.coachDetails[i]:SetText(opt.detail)
            end
        else
            refs.coachTitleLbl:SetText(matchData_.hotComments[1])
            refs.reviewBtn:SetBtnDisabled(tickAccum_ < 0.4)
        end

    elseif stage_ == "result" and matchData_ then
        refs.resTitleLbl:SetText(matchData_.won and (matchData_.isFinal and ("★ 夺冠！" .. matchData_.trophyTitle) or ("✓ 晋级下一轮！")) or ("× 止步" .. matchData_.stageName .. "（轮次已重置）"))
        refs.resTitleLbl:SetFontColor(matchData_.won and UITheme.C.gold or UITheme.C.red)
        refs.resScoreLbl:SetText(string.format("极速 %s %s", matchData_.finalScore, matchData_.rivalName))
        local mvp = matchData_.mvp
        if mvp then
            refs.mvpIcon:SetSource(mvp.icon)
            refs.mvpTitleLbl:SetText(string.format("%s · %s(%s)", mvp.label, mvp.name, mvp.roleName))
            refs.mvpStatLbl:SetText(string.format("KDA %s · 参团%d%% · 奖金+%s", mvp.kda, mvp.kp, UITheme.FormatCash(matchData_.prize)))
        end
        local hc = matchData_.hotComments or {}
        refs.hotLbl1:SetText(hc[1] or "热搜：赛事圆满落幕")
        refs.hotLbl2:SetText(hc[2] or "热评：明天继续冲击更高荣誉！")
        local amount, title = EsportsClub.GetSponsorPreview(matchData_)
        setVis(refs.sponsorRow, amount ~= nil)
        if amount then
            local claimed = matchData_.sponsorClaimed == true
            local shownTitle = claimed and (matchData_.sponsorTitle or title) or title
            refs.sponsorTitle:SetText("赞助商 · " .. shownTitle .. (claimed and "（已领取）" or ""))
            refs.sponsorAmount:SetText((claimed and "公账已到账 +" or "公账 +") .. UITheme.FormatCash(claimed and (matchData_.sponsorAmount or amount) or amount))
            if claimed then
                refs.sponsorBtn:SetLabel("已领取")
                refs.sponsorBtn:SetBtnDisabled(true)
                refs.sponsorBtn:SetDisabledHint("本场赞助红包已领取")
            else
                refs.sponsorBtn:SetLabel("看广告领")
                refs.sponsorBtn:SetBtnDisabled(false)
                refs.sponsorBtn:SetDisabledHint("")
            end
        end
        if matchData_.won and matchData_.isFinal then
            refs.resBtn:SetLabel("开启夺冠庆典 ›")
        else
            refs.resBtn:SetLabel(matchData_.won and ("领晋级奖 +" .. UITheme.FormatCash(matchData_.prize)) or ("领分红 +" .. UITheme.FormatCash(matchData_.prize)))
        end
    end
end

function EsportsMatchModal.Open(tabIdx)
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    local club = EsportsClub.Ensure(s)
    local nextLg = EsportsClub.GetNextLeague(s)
    selLeagueIdx_ = (nextLg and nextLg.idx) or 1
    if tabIdx then activeTab_ = tabIdx end
    matchData_ = club.pendingMatch
    stage_ = matchData_ and "live" or "prep"
    pendingCeremony_ = nil
    shownGames_ = matchData_ and #matchData_.games or 0
    tickAccum_ = 0
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    EsportsMatchModal.Refresh()
end

function EsportsMatchModal.Close()
    if stage_ == "result" and matchData_ and not matchData_.committed then
        finishMatchCommit()
        if not isOpen_ then return end
    end
    matchData_ = nil
    pendingCeremony_ = nil
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    ModalNav.Clear()
end

function EsportsMatchModal.IsOpen()
    return isOpen_
end

function EsportsMatchModal.GetMatchDataForTest()
    return matchData_
end

function EsportsMatchModal.SetMatchForPreview(md, viewStage, gameIdx)
    matchData_ = md
    stage_ = viewStage or "live"
    shownGames_ = gameIdx or (md and #md.games) or 1
    tickAccum_ = 0
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    EsportsMatchModal.Refresh()
end

function EsportsMatchModal.SetViewForPreview(viewName, roleIdx)
    if roleIdx then selRoleIdx_ = roleIdx end
    if viewName == "bp" then
        stage_ = "bp"
    elseif viewName == "roster" then
        activeTab_ = 2
        stage_ = "prep"
    elseif viewName == "base" then
        activeTab_ = 3
        stage_ = "prep"
    else
        activeTab_ = 1
        stage_ = "prep"
    end
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    EsportsMatchModal.Refresh()
end

return EsportsMatchModal
