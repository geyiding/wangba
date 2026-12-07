-- ============================================================================
-- EsportsAppView: 一阶段手机【电竞赛事 APP】双页签高保真界面
--   * 页签 1【报名大厅】：周期徽章 + 4款热门网游切换 + 竞技场金杯大奖横幅 + 进度与战绩
--   * 页签 2【分组赛程】：死亡/天胡半区签位 + 正交阶梯淘汰连线图(NanoVG) + 选手侦察卡 + 立即出战
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local GameEngine = require("core/GameEngine")
local Audio = require("core/AudioService")
local EsportsApp = require("phase1/EsportsApp")

local EsportsAppView = {}

local ASSET_TROPHY  = "Textures/ui_hd/icons/esports_trophy.png"
local ASSET_BADGE_S = "Textures/ui_hd/icons/esports_badge_s.png"
local ASSET_BADGE_D = "Textures/ui_hd/icons/esports_badge_d.png"
local ASSET_ARENA   = "Textures/ui_hd/pc/esports_arena_bg.png"
local ASSET_APPICON = "Textures/ui_hd/phone_apps/app_esports.png"

local RANK_META = {
    S  = { tag = "S",  title = "魔王", bg = { 172, 34, 46, 240 },  fg = { 255, 238, 210 }, bar = { 246, 86, 78 },  crest = ASSET_BADGE_S },
    A  = { tag = "A",  title = "狠人", bg = { 132, 56, 178, 238 }, fg = { 255, 238, 255 }, bar = { 198, 114, 248 }, crest = ASSET_BADGE_S },
    B  = { tag = "B",  title = "熟手", bg = { 34, 112, 168, 238 }, fg = { 226, 246, 255 }, bar = { 82, 198, 246 },  crest = ASSET_BADGE_D },
    D  = { tag = "D",  title = "纯菜", bg = { 62, 82, 108, 238 },  fg = { 205, 220, 238 }, bar = { 116, 146, 182 }, crest = ASSET_BADGE_D },
    ME = { tag = "P1", title = "选手", bg = { 196, 136, 26, 245 }, fg = { 28, 20, 8 },    bar = { 252, 206, 76 },  crest = ASSET_TROPHY },
}

local DRAMA_STYLE = {
    ["死亡半区"] = { bg = { 156, 32, 42, 242 }, border = { 255, 118, 92, 240 }, fg = { 255, 232, 196 } },
    ["硬仗半区"] = { bg = { 148, 88, 22, 242 }, border = { 250, 186, 78, 235 }, fg = { 255, 238, 196 } },
    ["天胡上签"] = { bg = { 24, 116, 88, 242 }, border = { 96, 234, 172, 235 }, fg = { 230, 255, 242 } },
}

local function setVis(w, vis)
    if not w then return end
    local show = not not vis
    if w.SetVisible then w:SetVisible(show) end
    if w.SetStyle then w:SetStyle({ display = show and "flex" or "none" }) end
end

local function preloadAssets()
    if not cache then return end
    local paths = {
        ASSET_TROPHY, ASSET_BADGE_S, ASSET_BADGE_D, ASSET_ARENA, ASSET_APPICON,
        "Textures/ui_hd/icons/cover_gold.png",
        "Textures/ui_hd/icons/cover_boost.png",
        "Textures/ui_hd/icons/cover_raid.png",
        "Textures/ui_hd/icons/cover_private.png",
        "Textures/ui_hd/portraits/avatar_p1.png",
    }
    for _, p in ipairs(paths) do
        pcall(function() cache:GetResource("Texture2D", p) end)
    end
end

-- ---------------------------------------------------------------------------
-- NanoVG 圆角裁切肖像控件（无冗余外框，干净贴合概念图）
-- ---------------------------------------------------------------------------
local EsportsPortrait = UI.Widget:Extend("EsportsPortrait")

function EsportsPortrait:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/portraits/avatar_p1.png"
    local radius = props.radius or 7
    local ringCol = props.ringCol
    props.src = nil
    props.radius = nil
    props.ringCol = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._radius = radius
    self._ringCol = ringCol
end

function EsportsPortrait:SetSource(src)
    self._src = UITheme.ResolvePath(src or "")
end

function EsportsPortrait:SetRingColor(col)
    self._ringCol = col
end

function EsportsPortrait:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 2 or l.h <= 2 then return end
    local x, y, w, h, r = l.x, l.y, l.w, l.h, self._radius
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x, y, w, h, r)
    nvgFillColor(nvg, nvgRGBA(16, 22, 34, 240))
    nvgFill(nvg)
    if self._src and self._src ~= "" then
        UITheme.DrawImageRounded(nvg, self._src, x, y, w, h, r, 1.0, "cover")
    end
    local rc = self._ringCol or { 112, 152, 212, 155 }
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, x + 0.5, y + 0.5, w - 1, h - 1, r)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(rc[1], rc[2], rc[3], rc[4] or 200))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- NanoVG 12 格能量进度块条（对应概念图下方金色实力条）
-- ---------------------------------------------------------------------------
local EsportsPowerBar = UI.Widget:Extend("EsportsPowerBar")

function EsportsPowerBar:Init(props)
    props = props or {}
    local segments = props.segments or 12
    props.segments = nil
    props.pointerEvents = props.pointerEvents or "none"
    UI.Widget.Init(self, props)
    self._segments = segments
    self._value = 50
    self._col = { 252, 198, 72 }
end

function EsportsPowerBar:SetData(val, col)
    self._value = math.max(0, math.min(100, tonumber(val) or 0))
    if col then self._col = col end
end

function EsportsPowerBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 4 then return end
    local n = self._segments
    local gap = 2.5
    local cellW = math.max(3, (l.w - gap * (n - 1)) / n)
    local filled = math.max(1, math.floor((self._value / 100) * n + 0.5))
    local col = self._col or { 252, 198, 72 }

    nvgSave(nvg)
    for i = 1, n do
        local cx = l.x + (i - 1) * (cellW + gap)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx, l.y, cellW, l.h, 2)
        if i <= filled then
            nvgFillPaint(nvg, nvgLinearGradient(nvg, cx, l.y, cx, l.y + l.h,
                nvgRGBA(math.min(255, col[1] + 24), math.min(255, col[2] + 24), math.min(255, col[3] + 18), 255),
                nvgRGBA(math.max(0, col[1] - 34), math.max(0, col[2] - 34), math.max(0, col[3] - 24), 255)))
        else
            nvgFillColor(nvg, nvgRGBA(28, 38, 56, 200))
        end
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- NanoVG 正交阶梯晋级树连线层（读取真实槽位绝对坐标绘制 ─┐ / ─┘ 晋级发光金线）
-- ---------------------------------------------------------------------------
local EsportsBracketLines = UI.Widget:Extend("EsportsBracketLines")

function EsportsBracketLines:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._refs = nil
    self._bracket = nil
    self._half = 1
end

function EsportsBracketLines:Bind(refs, bracket, half)
    self._refs = refs
    self._bracket = bracket
    self._half = half or 1
end

local function drawOrthoConnector(nvg, x1, y1, xm, y2, x2, lit)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x1, y1)
    nvgLineTo(nvg, xm, y1)
    nvgLineTo(nvg, xm, y2)
    nvgLineTo(nvg, x2, y2)
    if lit then
        nvgStrokeWidth(nvg, 5.2)
        nvgStrokeColor(nvg, nvgRGBA(255, 198, 62, 68))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x1, y1)
        nvgLineTo(nvg, xm, y1)
        nvgLineTo(nvg, xm, y2)
        nvgLineTo(nvg, x2, y2)
        nvgStrokeWidth(nvg, 2.1)
        nvgStrokeColor(nvg, nvgRGBA(255, 224, 118, 250))
        nvgStroke(nvg)
    else
        nvgStrokeWidth(nvg, 1.5)
        nvgStrokeColor(nvg, nvgRGBA(102, 134, 176, 135))
        nvgStroke(nvg)
    end
end

local function drawHorizTrunk(nvg, x1, y, x2, lit)
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, x1, y)
    nvgLineTo(nvg, x2, y)
    if lit then
        nvgStrokeWidth(nvg, 5.2)
        nvgStrokeColor(nvg, nvgRGBA(255, 198, 62, 68))
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x1, y)
        nvgLineTo(nvg, x2, y)
        nvgStrokeWidth(nvg, 2.2)
        nvgStrokeColor(nvg, nvgRGBA(255, 224, 118, 250))
        nvgStroke(nvg)
    else
        nvgStrokeWidth(nvg, 1.5)
        nvgStrokeColor(nvg, nvgRGBA(102, 134, 176, 135))
        nvgStroke(nvg)
    end
end

function EsportsBracketLines:Render(nvg)
    local refs = self._refs
    local b = self._bracket
    if not refs or not b then return end
    local lq = {}
    for i = 1, 4 do
        local cw = refs.qfCards[i] and refs.qfCards[i].card
        lq[i] = cw and cw:GetAbsoluteLayout()
        if not lq[i] or lq[i].w <= 4 then return end
    end
    local ls = {}
    for i = 1, 2 do
        local cw = refs.sfCards[i] and refs.sfCards[i].card
        ls[i] = cw and cw:GetAbsoluteLayout()
        if not ls[i] or ls[i].w <= 4 then return end
    end
    local lf = refs.finalTarget and refs.finalTarget:GetAbsoluteLayout()
    if not lf or lf.w <= 4 then return end

    local baseIdx = (self._half == 2) and 4 or 0
    local qfBaseM = (self._half == 2) and 2 or 0
    local sfIdx   = (self._half == 2) and 2 or 1

    nvgSave(nvg)
    -- 1. 8强两对连到半决赛 2 槽
    for pair = 1, 2 do
        local aCard = lq[(pair - 1) * 2 + 1]
        local bCard = lq[(pair - 1) * 2 + 2]
        local sCard = ls[pair]
        local s1 = baseIdx + (pair - 1) * 2 + 1
        local s2 = s1 + 1
        local winSlot = b.qfWinners and b.qfWinners[qfBaseM + pair]
        local aRight = aCard.x + aCard.w
        local aMidY  = aCard.y + aCard.h * 0.5
        local bRight = bCard.x + bCard.w
        local bMidY  = bCard.y + bCard.h * 0.5
        local sLeft  = sCard.x
        local sMidY  = sCard.y + sCard.h * 0.5
        local midX   = aRight + (sLeft - aRight) * 0.5

        -- 先画暗线再叠加高亮金线，保证金色不被未晋级线盖住
        local litA = (winSlot == s1)
        local litB = (winSlot == s2)
        if not litA then drawOrthoConnector(nvg, aRight, aMidY, midX, sMidY, midX, false) end
        if not litB then drawOrthoConnector(nvg, bRight, bMidY, midX, sMidY, midX, false) end
        if litA then drawOrthoConnector(nvg, aRight, aMidY, midX, sMidY, midX, true) end
        if litB then drawOrthoConnector(nvg, bRight, bMidY, midX, sMidY, midX, true) end
        drawHorizTrunk(nvg, midX, sMidY, sLeft, winSlot ~= nil)
    end

    -- 2. 半决赛 2 槽合并连到决赛金杯
    local sfWinSlot = b.sfWinners and b.sfWinners[sfIdx]
    local qfW1 = b.qfWinners and b.qfWinners[qfBaseM + 1]
    local qfW2 = b.qfWinners and b.qfWinners[qfBaseM + 2]
    local litSF1 = (sfWinSlot ~= nil and sfWinSlot == qfW1)
    local litSF2 = (sfWinSlot ~= nil and sfWinSlot == qfW2)

    local sf1R, sf1Y = ls[1].x + ls[1].w, ls[1].y + ls[1].h * 0.5
    local sf2R, sf2Y = ls[2].x + ls[2].w, ls[2].y + ls[2].h * 0.5
    local fLeft, fY  = lf.x, lf.y + lf.h * 0.5
    local fMidX = sf1R + (fLeft - sf1R) * 0.48

    if not litSF1 then drawOrthoConnector(nvg, sf1R, sf1Y, fMidX, fY, fMidX, false) end
    if not litSF2 then drawOrthoConnector(nvg, sf2R, sf2Y, fMidX, fY, fMidX, false) end
    if litSF1 then drawOrthoConnector(nvg, sf1R, sf1Y, fMidX, fY, fMidX, true) end
    if litSF2 then drawOrthoConnector(nvg, sf2R, sf2Y, fMidX, fY, fMidX, true) end
    drawHorizTrunk(nvg, fMidX, fY, fLeft, sfWinSlot ~= nil)

    nvgRestore(nvg)
end

-- ---------------------------------------------------------------------------
-- Build: 创建可嵌入 PhoneModal 的【电竞赛事 APP】视图
-- ---------------------------------------------------------------------------
function EsportsAppView.Build(stateRef, callbacks)
    preloadAssets()
    callbacks = callbacks or {}

    local activeTab_ = "signup" -- "signup" | "bracket"
    local bracketHalf_ = 1      -- 1=上半区(玩家), 2=下半区
    local scoutSlotIdx_ = 3     -- 当前查看选手槽位 1..8
    local lastSyncedRound_ = nil

    local r = {
        tabBtnSignup = nil,
        tabBtnBracket = nil,
        topBadgePill = nil,
        topBadgeLbl = nil,

        tabSignupView = nil,
        gameBtns = {},

        heroCupTitle = nil,
        heroPrizeMain = nil,
        heroPrizeSub = nil,
        heroFeeLbl = nil,
        heroBtn = nil,

        stageNodes = {},
        statusMsgLbl = nil,
        myStrLbl = nil,
        myStrBar = nil,
        titlesCountLbl = nil,
        lastResultRow = nil,
        lastResultLbl = nil,

        tabBracketView = nil,
        emptyBox = nil,
        emptyGoBtn = nil,

        activeBracketBox = nil,
        halfBtn1 = nil,
        halfBtn2 = nil,
        roundBadgeLbl = nil,
        linesOverlay = nil,
        qfCards = {},
        sfCards = {},
        finalTarget = nil,
        finalCapLbl = nil,

        scoutPortrait = nil,
        scoutNameLbl = nil,
        scoutCrestImg = nil,
        scoutRankLbl = nil,
        scoutStrLbl = nil,
        scoutBar = nil,
        scoutQuipLbl = nil,
        fightBtn = nil,
    }

    local function notifyRefresh()
        if callbacks.onAction then callbacks.onAction() end
    end

    -- 顶部双页签 + 右侧角标
    r.tabBtnSignup = UITheme.Button {
        text = "报名大厅", variant = "gold", width = 82, height = 28, fontSize = 11.5, paddingHorizontal = 8,
        onClick = function()
            Audio.Play("wb_click")
            activeTab_ = "signup"
            notifyRefresh()
        end,
    }
    r.tabBtnBracket = UITheme.Button {
        text = "分组赛程", variant = "slate", width = 82, height = 28, fontSize = 11.5, paddingHorizontal = 8,
        onClick = function()
            Audio.Play("wb_click")
            activeTab_ = "bracket"
            notifyRefresh()
        end,
    }
    r.topBadgeLbl = UI.Label {
        text = "第1届 · 3天一届", fontSize = 10, fontWeight = "bold",
        color = { 255, 224, 134, 255 }, whiteSpace = "nowrap",
    }
    r.topBadgePill = UI.Panel {
        marginLeft = "auto", height = 26, paddingHorizontal = 9,
        borderRadius = 6, backgroundColor = { 24, 38, 62, 232 },
        borderWidth = 1.1, borderColor = { 248, 190, 72, 190 },
        justifyContent = "center", alignItems = "center",
        children = { r.topBadgeLbl },
    }
    local topSwitchRow = UI.Row {
        width = "100%", height = 30, gap = 6, alignItems = "center",
        flexShrink = 0, marginBottom = 6,
        children = { r.tabBtnSignup, r.tabBtnBracket, r.topBadgePill },
    }

    -- =======================================================================
    -- TAB 1：报名大厅
    -- =======================================================================
    local gameCards = {}
    for _, cup in ipairs(EsportsApp.CUPS) do
        local cupId = cup.id
        local bg = UITheme.NineSlice { preset = "cell" }
        local img = UITheme.HDImage { src = cup.icon, width = 44, height = 44 }
        local lbl = UI.Label {
            text = cup.name, fontSize = 10.5, fontWeight = "bold",
            color = UITheme.C.white, whiteSpace = "nowrap",
        }
        local card = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 72, paddingVertical = 4, paddingHorizontal = 2,
            alignItems = "center", justifyContent = "space-between",
            onClick = function()
                local s = stateRef()
                if not s then return end
                Audio.Play("wb_click")
                EsportsApp.SelectGame(s, cupId)
                notifyRefresh()
            end,
            children = { bg, img, lbl },
        }
        r.gameBtns[cupId] = { card = card, bg = bg, lbl = lbl }
        gameCards[#gameCards + 1] = card
    end
    local gameRow = UI.Row {
        width = "100%", height = 74, gap = 6, alignItems = "center", flexShrink = 0,
        children = gameCards,
    }

    -- 竞技场杯赛主视觉卡（HeroBanner + 92x92 金杯 + 大奖 + 报名CTA）
    r.heroCupTitle = UI.Label {
        text = "网吧争霸赛 · 第1届", fontSize = 11.5, fontWeight = "bold",
        color = { 255, 224, 134, 255 }, whiteSpace = "nowrap",
    }
    r.heroPrizeMain = UI.Label {
        text = "冠军 ¥1,200", fontSize = 20, fontWeight = "bold",
        color = { 255, 206, 68, 255 }, whiteSpace = "nowrap",
    }
    r.heroPrizeSub = UI.Label {
        text = "亚军 ¥500 / 四强 ¥200", fontSize = 10.5,
        color = { 222, 234, 252, 240 }, whiteSpace = "nowrap",
    }
    r.heroFeeLbl = UI.Label {
        text = "报名费 ¥50", fontSize = 10.5, fontWeight = "bold",
        color = { 255, 222, 132, 255 }, whiteSpace = "nowrap",
    }
    local feePill = UI.Panel {
        height = 28, paddingHorizontal = 8, borderRadius = 6,
        backgroundColor = { 18, 26, 44, 225 }, borderWidth = 1, borderColor = { 246, 188, 72, 160 },
        justifyContent = "center", alignItems = "center",
        children = { r.heroFeeLbl },
    }
    r.heroBtn = UITheme.Button {
        text = "立即报名", variant = "gold", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 12,
        onClick = function()
            local s = stateRef()
            if not s then return end
            local es = EsportsApp.Ensure(s)
            local b = es and es.bracket
            if b and (b.status == "registered" or b.status == "ready" or b.status == "playing") then
                Audio.Play("wb_click")
                activeTab_ = "bracket"
                notifyRefresh()
                return
            end
            local ok = EsportsApp.Register(s, es.selectedGame, GameEngine and GameEngine.rng)
            if ok then
                activeTab_ = "bracket"
                bracketHalf_ = 1
                scoutSlotIdx_ = (es.bracket and es.bracket.selectedSlot) or 4
                notifyRefresh()
            end
        end,
    }
    local heroBannerCard = UI.Panel {
        width = "100%", height = 148, marginTop = 7, flexShrink = 0,
        children = {
            UITheme.HeroBanner {
                src = ASSET_ARENA, radius = 10, scrim = true,
                position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
            },
            UI.Row {
                width = "100%", height = "100%", paddingHorizontal = 10, paddingVertical = 10,
                gap = 8, alignItems = "center",
                children = {
                    UITheme.HDImage { src = ASSET_TROPHY, width = 90, height = 90, flexShrink = 0 },
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3, justifyContent = "center",
                        children = {
                            r.heroCupTitle,
                            r.heroPrizeMain,
                            r.heroPrizeSub,
                            UI.Row {
                                width = "100%", gap = 6, marginTop = 4, alignItems = "center",
                                children = { feePill, r.heroBtn },
                            },
                        },
                    },
                },
            },
        },
    }

    -- 赛程三段进度 + 个人实力状态卡（严格零比例公式废话）
    local stageNames = { "8强赛", "半决赛", "总决赛" }
    local stageRowChildren = {}
    for i, sName in ipairs(stageNames) do
        local stLbl = UI.Label {
            text = sName, fontSize = 11, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
        }
        local stPill = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 26, borderRadius = 6,
            backgroundColor = { 24, 34, 52, 220 }, borderWidth = 1, borderColor = { 78, 108, 152, 160 },
            justifyContent = "center", alignItems = "center",
            children = { stLbl },
        }
        r.stageNodes[i] = { pill = stPill, lbl = stLbl }
        stageRowChildren[#stageRowChildren + 1] = stPill
        if i < 3 then
            stageRowChildren[#stageRowChildren + 1] = UI.Label {
                text = ">", fontSize = 11, fontWeight = "bold", color = { 248, 198, 78, 220 },
                flexShrink = 0,
            }
        end
    end

    r.statusMsgLbl = UI.Label {
        text = "每3天开赛，随时报名分配8强签位", fontSize = 11,
        color = { 174, 218, 255, 240 }, whiteSpace = "nowrap", overflow = "hidden",
    }
    r.myStrLbl = UI.Label {
        text = "当前项目战力 24", fontSize = 10.5, fontWeight = "bold",
        color = UITheme.C.gold, whiteSpace = "nowrap",
    }
    r.myStrBar = EsportsPowerBar { width = 94, height = 9, segments = 10, flexShrink = 0 }
    r.titlesCountLbl = UI.Label {
        text = "夺冠 0 次", fontSize = 10.5, fontWeight = "bold",
        color = UITheme.C.cyan, whiteSpace = "nowrap", marginLeft = "auto",
    }
    local progressCard = UI.Panel {
        width = "100%", height = 96, marginTop = 7, paddingHorizontal = 10, paddingVertical = 8,
        justifyContent = "space-between", flexShrink = 0,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "cyan" },
            UI.Row { width = "100%", gap = 6, alignItems = "center", children = stageRowChildren },
            r.statusMsgLbl,
            UI.Row {
                width = "100%", gap = 7, alignItems = "center",
                children = { r.myStrLbl, r.myStrBar, r.titlesCountLbl },
            },
        },
    }

    r.lastResultLbl = UI.Label {
        text = "上届战绩：暂未参赛，快来争夺冠军", fontSize = 11, fontWeight = "bold",
        color = { 236, 242, 252, 245 }, whiteSpace = "nowrap", overflow = "hidden",
    }
    r.lastResultRow = UI.Panel {
        width = "100%", height = 38, marginTop = 7, paddingHorizontal = 10, flexShrink = 0,
        flexDirection = "row", alignItems = "center", gap = 8,
        onClick = function()
            local s = stateRef()
            local es = s and EsportsApp.Ensure(s)
            if es and es.bracket then
                Audio.Play("wb_click")
                activeTab_ = "bracket"
                notifyRefresh()
            end
        end,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UITheme.HDImage { src = ASSET_TROPHY, width = 22, height = 22, flexShrink = 0 },
            r.lastResultLbl,
        },
    }

    r.tabSignupView = UI.Column {
        width = "100%", flexGrow = 1, flexShrink = 0,
        children = { gameRow, heroBannerCard, progressCard, r.lastResultRow },
    }

    -- =======================================================================
    -- TAB 2：分组赛程
    -- =======================================================================
    r.emptyGoBtn = UITheme.Button {
        text = "去报名", variant = "gold", width = 128, height = 34, fontSize = 13,
        onClick = function()
            Audio.Play("wb_click")
            activeTab_ = "signup"
            notifyRefresh()
        end,
    }
    r.emptyBox = UI.Panel {
        width = "100%", paddingVertical = 26, paddingHorizontal = 16,
        alignItems = "center", justifyContent = "center", gap = 10,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "gold" },
            UITheme.HDImage { src = ASSET_TROPHY, width = 96, height = 96 },
            UI.Label { text = "暂未报名本届赛事", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold },
            UI.Label { text = "前往报名大厅选游戏并分配8强签位", fontSize = 11, color = UITheme.C.textDim },
            r.emptyGoBtn,
        },
    }

    -- 半区切换栏 + 轮次状态标签
    r.halfBtn1 = UITheme.Button {
        text = "上半区", variant = "gold", width = 66, height = 24, fontSize = 10.5, paddingHorizontal = 6,
        onClick = function()
            Audio.Play("wb_click")
            bracketHalf_ = 1
            notifyRefresh()
        end,
    }
    r.halfBtn2 = UITheme.Button {
        text = "下半区", variant = "slate", width = 66, height = 24, fontSize = 10.5, paddingHorizontal = 6,
        onClick = function()
            Audio.Play("wb_click")
            bracketHalf_ = 2
            notifyRefresh()
        end,
    }
    r.roundBadgeLbl = UI.Label {
        text = "8强赛待开打", fontSize = 10.5, fontWeight = "bold",
        color = { 164, 224, 255, 255 }, whiteSpace = "nowrap", marginLeft = "auto",
    }
    local halfControlRow = UI.Row {
        width = "100%", height = 26, gap = 6, alignItems = "center", flexShrink = 0, marginBottom = 5,
        children = { r.halfBtn1, r.halfBtn2, r.roundBadgeLbl },
    }

    -- 赛程槽位卡片构造器（紧凑单框：头像 + 评级小徽标 + 3字标签）
    local function makeBracketSlotCard(w, h, onPickFn)
        local portrait = EsportsPortrait { width = 22, height = 22, radius = 5, flexShrink = 0 }
        local rankLbl = UI.Label {
            text = "S", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
        }
        local rankPill = UI.Panel {
            width = 16, height = 16, borderRadius = 4,
            backgroundColor = { 172, 34, 46, 240 },
            justifyContent = "center", alignItems = "center", flexShrink = 0,
            children = { rankLbl },
        }
        local nameLbl = UI.Label {
            text = "魔王", fontSize = 10.5, fontWeight = "bold",
            color = UITheme.C.white, whiteSpace = "nowrap", overflow = "hidden",
        }
        local card = UI.Panel {
            width = w, height = h, paddingHorizontal = 4, gap = 4,
            flexDirection = "row", alignItems = "center",
            borderRadius = 6, backgroundColor = { 18, 28, 44, 238 },
            borderWidth = 1.1, borderColor = { 78, 110, 152, 185 },
            onClick = onPickFn,
            children = { portrait, rankPill, nameLbl },
        }
        return { card = card, portrait = portrait, rankPill = rankPill, rankLbl = rankLbl, nameLbl = nameLbl }
    end

    for i = 1, 4 do
        local posInHalf = i
        r.qfCards[i] = makeBracketSlotCard(100, 29, function()
            local s = stateRef()
            local es = s and EsportsApp.Ensure(s)
            local b = es and es.bracket
            if not b then return end
            local slotIdx = ((bracketHalf_ == 2) and 4 or 0) + posInHalf
            if b.slots[slotIdx] then
                Audio.Play("wb_click")
                scoutSlotIdx_ = slotIdx
                notifyRefresh()
            end
        end)
    end
    for i = 1, 2 do
        local sfPos = i
        r.sfCards[i] = makeBracketSlotCard(92, 32, function()
            local s = stateRef()
            local es = s and EsportsApp.Ensure(s)
            local b = es and es.bracket
            if not b or not b.qfWinners then return end
            local qfIdx = ((bracketHalf_ == 2) and 2 or 0) + sfPos
            local winSlot = b.qfWinners[qfIdx]
            if winSlot and b.slots[winSlot] then
                Audio.Play("wb_click")
                scoutSlotIdx_ = winSlot
                notifyRefresh()
            end
        end)
    end

    r.finalCapLbl = UI.Label {
        text = "决赛", fontSize = 10.5, fontWeight = "bold",
        color = { 255, 224, 128, 255 }, whiteSpace = "nowrap",
    }
    local finalRibbon = UI.Panel {
        paddingHorizontal = 9, height = 20, borderRadius = 5,
        backgroundColor = { 162, 108, 18, 238 }, borderWidth = 1, borderColor = { 255, 214, 96, 220 },
        justifyContent = "center", alignItems = "center",
        children = { r.finalCapLbl },
    }
    r.finalTarget = UI.Column {
        width = 66, height = 74, alignItems = "center", justifyContent = "center", gap = 3,
        children = {
            UITheme.HDImage { src = ASSET_TROPHY, width = 46, height = 46 },
            finalRibbon,
        },
    }

    r.linesOverlay = EsportsBracketLines {}

    local bracketTreeBox = UI.Panel {
        width = "100%", height = 176, paddingHorizontal = 8, paddingVertical = 7,
        flexShrink = 0,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "cyan" },
            r.linesOverlay,
            -- 列标题
            UI.Row {
                width = "100%", height = 18, justifyContent = "space-between", alignItems = "center",
                children = {
                    UI.Panel {
                        width = 100, height = 18, borderRadius = 4, backgroundColor = { 24, 34, 52, 220 },
                        justifyContent = "center", alignItems = "center",
                        children = { UI.Label { text = "8强 4组", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold } },
                    },
                    UI.Panel {
                        width = 92, height = 18, borderRadius = 4, backgroundColor = { 24, 34, 52, 220 },
                        justifyContent = "center", alignItems = "center",
                        children = { UI.Label { text = "半决赛 2组", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold } },
                    },
                    UI.Panel {
                        width = 66, height = 18, borderRadius = 4, backgroundColor = { 24, 34, 52, 220 },
                        justifyContent = "center", alignItems = "center",
                        children = { UI.Label { text = "决赛", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold } },
                    },
                },
            },
            -- 三栏赛程实体节点（左右自然留出连线通道）
            UI.Row {
                width = "100%", height = 138, marginTop = 4,
                justifyContent = "space-between", alignItems = "center",
                children = {
                    UI.Column {
                        width = 100, height = 136, justifyContent = "space-between",
                        children = {
                            UI.Column { gap = 4, children = { r.qfCards[1].card, r.qfCards[2].card } },
                            UI.Column { gap = 4, children = { r.qfCards[3].card, r.qfCards[4].card } },
                        },
                    },
                    UI.Column {
                        width = 92, height = 136, justifyContent = "space-around", alignItems = "center",
                        children = { r.sfCards[1].card, r.sfCards[2].card },
                    },
                    UI.Column {
                        width = 66, height = 136, justifyContent = "center", alignItems = "center",
                        children = { r.finalTarget },
                    },
                },
            },
        },
    }

    -- 下方选手侦察卡（点任意选手可实时切换查看实力与节目效果评语）
    r.scoutPortrait = EsportsPortrait { width = 70, height = 84, radius = 8, flexShrink = 0 }
    r.scoutNameLbl = UI.Label {
        text = "省一红眼·大旭", fontSize = 13.5, fontWeight = "bold",
        color = UITheme.C.white, whiteSpace = "nowrap", overflow = "hidden",
    }
    r.scoutCrestImg = UITheme.HDImage { src = ASSET_BADGE_S, width = 18, height = 18, flexShrink = 0 }
    r.scoutRankLbl = UI.Label {
        text = "S 魔王 · 死组头号劲敌", fontSize = 10.5, fontWeight = "bold",
        color = { 255, 198, 128, 255 }, whiteSpace = "nowrap", overflow = "hidden",
    }
    r.scoutStrLbl = UI.Label {
        text = "战力 84 · 胜率极高", fontSize = 10, fontWeight = "bold",
        color = { 252, 224, 152, 255 }, whiteSpace = "nowrap",
    }
    r.scoutBar = EsportsPowerBar { width = "100%", height = 9, segments = 12 }
    r.scoutQuipLbl = UI.Label {
        text = "手速拉满，通宵连胜28场", fontSize = 10,
        color = { 206, 224, 248, 240 }, whiteSpace = "nowrap", overflow = "hidden",
    }
    r.fightBtn = UITheme.Button {
        text = "立即出战", variant = "gold", width = "100%", height = 31, fontSize = 12.5,
        marginTop = 6,
        onClick = function()
            local s = stateRef()
            if not s then return end
            local es = EsportsApp.Ensure(s)
            local b = es and es.bracket
            if not b then
                activeTab_ = "signup"
                notifyRefresh()
                return
            end
            if b.status == "registered" then
                Audio.Play("wb_click")
                State.Toast(string.format("距开赛还有 %d 分钟，再刷会游戏吧", EsportsApp.GetMinutesUntilStart(s)))
                return
            end
            if b.status == "done" then
                Audio.Play("wb_click")
                activeTab_ = "signup"
                notifyRefresh()
                return
            end
            if callbacks.onStartBattle then
                callbacks.onStartBattle(s)
                return
            end
            local ok = EsportsApp.PlayCurrentRound(s, GameEngine and GameEngine.rng)
            if ok and b.selectedSlot then
                scoutSlotIdx_ = b.selectedSlot
            end
            notifyRefresh()
        end,
    }

    local scoutCard = UI.Panel {
        width = "100%", marginTop = 6, paddingHorizontal = 10, paddingVertical = 9,
        flexShrink = 0,
        children = {
            UITheme.NineSlice { preset = "panel", accent = "gold" },
            UI.Row {
                width = "100%", gap = 9, alignItems = "center",
                children = {
                    r.scoutPortrait,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3,
                        children = {
                            r.scoutNameLbl,
                            UI.Row {
                                width = "100%", gap = 5, alignItems = "center",
                                children = { r.scoutCrestImg, r.scoutRankLbl },
                            },
                            r.scoutStrLbl,
                            r.scoutBar,
                            r.scoutQuipLbl,
                        },
                    },
                },
            },
            r.fightBtn,
        },
    }

    r.activeBracketBox = UI.Column {
        width = "100%", flexShrink = 0,
        children = { halfControlRow, bracketTreeBox, scoutCard },
    }

    r.tabBracketView = UI.Column {
        width = "100%", flexGrow = 1, flexShrink = 0,
        children = { r.emptyBox, r.activeBracketBox },
    }

    local root = UI.Column {
        width = "100%", flexGrow = 1,
        children = { topSwitchRow, r.tabSignupView, r.tabBracketView },
    }

    -- -----------------------------------------------------------------------
    -- 内部刷新逻辑
    -- -----------------------------------------------------------------------
    local function updateSlotWidget(slotWidget, participant, isWinner, isEliminated, isSelected)
        if not slotWidget then return end
        local card = slotWidget.card
        if not participant then
            slotWidget.portrait:SetSource("Textures/ui_hd/portraits/avatar_dropout.png")
            slotWidget.portrait:SetRingColor({ 86, 102, 128, 120 })
            slotWidget.rankPill:SetStyle({ backgroundColor = { 46, 56, 74, 210 } })
            slotWidget.rankLbl:SetText("?")
            slotWidget.rankLbl:SetFontColor(UITheme.C.textDim)
            slotWidget.nameLbl:SetText("待决出")
            slotWidget.nameLbl:SetFontColor(UITheme.C.textDim)
            card:SetStyle({
                backgroundColor = { 16, 22, 34, 195 },
                borderWidth = 1.0,
                borderColor = { 62, 82, 112, 140 },
            })
            return
        end

        local rm = RANK_META[participant.rank] or RANK_META.B
        slotWidget.portrait:SetSource(participant.portrait)
        slotWidget.rankPill:SetStyle({ backgroundColor = rm.bg })
        slotWidget.rankLbl:SetText(rm.tag)
        slotWidget.rankLbl:SetFontColor(rm.fg)
        slotWidget.nameLbl:SetText(participant.shortName or participant.name)

        if participant.isPlayer then
            slotWidget.nameLbl:SetFontColor({ 255, 226, 126, 255 })
            slotWidget.portrait:SetRingColor({ 252, 206, 76, 240 })
            card:SetStyle({
                backgroundColor = isEliminated and { 44, 34, 22, 205 } or { 78, 56, 18, 236 },
                borderWidth = isSelected and 2.0 or 1.4,
                borderColor = isSelected and { 98, 228, 255, 255 } or { 255, 208, 78, 245 },
            })
        else
            slotWidget.nameLbl:SetFontColor(isEliminated and { 126, 140, 162, 185 } or UITheme.C.white)
            slotWidget.portrait:SetRingColor(isWinner and { 252, 206, 76, 220 } or { 102, 140, 192, 160 })
            card:SetStyle({
                backgroundColor = isEliminated and { 14, 18, 28, 175 } or { 20, 32, 50, 238 },
                borderWidth = isSelected and 1.9 or 1.1,
                borderColor = isSelected and { 98, 228, 255, 255 }
                    or (isWinner and { 246, 192, 72, 210 } or { 78, 112, 156, 175 }),
            })
        end
    end

    local function refresh(sOverride)
        local s = sOverride or stateRef()
        if not s then return end
        local es = EsportsApp.Ensure(s)
        if not es then return end

        local b = es.bracket
        local isSignup = (activeTab_ == "signup")
        setVis(r.tabSignupView, isSignup)
        setVis(r.tabBracketView, not isSignup)

        if r.tabBtnSignup.SetVariant then r.tabBtnSignup:SetVariant(isSignup and "gold" or "slate") end
        if r.tabBtnBracket.SetVariant then r.tabBtnBracket:SetVariant((not isSignup) and "gold" or "slate") end

        if isSignup or (not b) then
            r.topBadgeLbl:SetText(string.format("第%d届 · %d天一届", es.cycleIndex or 1, EsportsApp.CYCLE_DAYS))
            r.topBadgePill:SetStyle({
                backgroundColor = { 24, 38, 62, 232 },
                borderColor = { 248, 190, 72, 190 },
            })
            r.topBadgeLbl:SetFontColor({ 255, 224, 134, 255 })
        else
            local ds = DRAMA_STYLE[b.drama or "硬仗半区"] or DRAMA_STYLE["硬仗半区"]
            r.topBadgeLbl:SetText(b.drama or "硬仗半区")
            r.topBadgePill:SetStyle({ backgroundColor = ds.bg, borderColor = ds.border })
            r.topBadgeLbl:SetFontColor(ds.fg)
        end

        -- 刷新 Tab 1
        local cup = EsportsApp.GetCup(es.selectedGame)
        for gid, item in pairs(r.gameBtns) do
            local sel = (gid == cup.id)
            item.bg:SetPreset(sel and "cell_sel" or "cell")
            item.lbl:SetFontColor(sel and UITheme.C.gold or UITheme.C.white)
        end

        r.heroCupTitle:SetText(string.format("%s · 第%d届", cup.cupName, es.cycleIndex or 1))
        r.heroPrizeMain:SetText(string.format("冠军 ¥%d", cup.prize1))
        r.heroPrizeSub:SetText(string.format("亚军 ¥%d / 四强 ¥%d", cup.prize2, cup.prize4))
        r.heroFeeLbl:SetText(string.format("报名费 ¥%d", cup.entryFee))

        local activeRound = 0
        if b and b.status ~= "idle" and b.status ~= "done" then
            activeRound = b.round or 1
            if b.status == "ready" or b.status == "playing" then
                r.heroBtn:SetLabel("前往出战")
                r.statusMsgLbl:SetText("比赛已开打！进分组赛程点击出战")
            else
                r.heroBtn:SetLabel("查看赛程")
                local minLeft = EsportsApp.GetMinutesUntilStart(s)
                r.statusMsgLbl:SetText(string.format("已报名，距开赛还有 %d 分钟", minLeft))
            end
        elseif b and b.status == "done" and b.cycleIndex == es.cycleIndex then
            activeRound = 3
            r.heroBtn:SetLabel("查看战报")
            local nextDay = EsportsApp.GetNextCycleDay(s.day)
            r.statusMsgLbl:SetText(string.format("本届已完赛，第%d天开启下届", nextDay))
        else
            r.heroBtn:SetLabel("立即报名")
            r.statusMsgLbl:SetText("每3天开赛，随时报名分配8强签位")
        end

        for i = 1, 3 do
            local st = r.stageNodes[i]
            local isCur = (activeRound == i)
            local isDone = (b and b.status == "done")
            st.pill:SetStyle({
                backgroundColor = isCur and { 156, 102, 20, 238 } or (isDone and { 28, 68, 52, 220 } or { 24, 34, 52, 220 }),
                borderColor = isCur and { 255, 212, 86, 240 } or (isDone and { 82, 218, 152, 180 } or { 78, 108, 152, 160 }),
            })
            st.lbl:SetFontColor(isCur and { 255, 234, 152, 255 } or UITheme.C.white)
        end

        local myStr = EsportsApp.GetPlayerStrength(s, cup.id)
        r.myStrLbl:SetText(string.format("当前项目战力 %d", myStr))
        r.myStrBar:SetData(myStr, { 252, 204, 74 })
        r.titlesCountLbl:SetText(string.format("夺冠 %d 次", es.titlesWon or 0))

        if es.lastResult then
            local lr = es.lastResult
            local moneyStr = lr.prize > 0 and string.format(" · +¥%d", lr.prize) or ""
            r.lastResultLbl:SetText(string.format("上届[%s]：%s%s", lr.gameName, lr.placement, moneyStr))
        else
            r.lastResultLbl:SetText("上届战绩：暂未参赛，快来争冠")
        end

        -- 刷新 Tab 2
        if not b then
            setVis(r.emptyBox, true)
            setVis(r.activeBracketBox, false)
            return
        end
        setVis(r.emptyBox, false)
        setVis(r.activeBracketBox, true)
        if b.round ~= lastSyncedRound_ then
            lastSyncedRound_ = b.round
            if b.selectedSlot then
                scoutSlotIdx_ = b.selectedSlot
            end
        end

        if r.halfBtn1.SetVariant then r.halfBtn1:SetVariant(bracketHalf_ == 1 and "gold" or "slate") end
        if r.halfBtn2.SetVariant then r.halfBtn2:SetVariant(bracketHalf_ == 2 and "gold" or "slate") end

        if b.status == "registered" then
            r.roundBadgeLbl:SetText(string.format("开赛倒计时 %d分", EsportsApp.GetMinutesUntilStart(s)))
            r.roundBadgeLbl:SetFontColor(UITheme.C.cyan)
        elseif b.status == "done" then
            r.roundBadgeLbl:SetText(string.format("本届结果：%s", b.placement or "完赛"))
            r.roundBadgeLbl:SetFontColor(UITheme.C.gold)
        elseif b.round == 1 then
            r.roundBadgeLbl:SetText("8强赛 · 耗12精")
            r.roundBadgeLbl:SetFontColor(UITheme.C.gold)
        elseif b.round == 2 then
            r.roundBadgeLbl:SetText("半决赛 · 耗14精")
            r.roundBadgeLbl:SetFontColor(UITheme.C.gold)
        else
            r.roundBadgeLbl:SetText("总决赛 · 耗16精")
            r.roundBadgeLbl:SetFontColor({ 255, 134, 112, 255 })
        end

        local baseSlot = (bracketHalf_ == 2) and 4 or 0
        local qfBaseM  = (bracketHalf_ == 2) and 2 or 0
        for i = 1, 4 do
            local sIdx = baseSlot + i
            local pairIdx = qfBaseM + math.ceil(i / 2)
            local qfWin = b.qfWinners and b.qfWinners[pairIdx]
            local isWin = (qfWin == sIdx)
            local isElim = (qfWin ~= nil and qfWin ~= sIdx)
            updateSlotWidget(r.qfCards[i], b.slots[sIdx], isWin, isElim, scoutSlotIdx_ == sIdx)
        end
        for i = 1, 2 do
            local qfIdx = qfBaseM + i
            local winSlot = b.qfWinners and b.qfWinners[qfIdx]
            local p = winSlot and b.slots[winSlot] or nil
            local sfIdx = (bracketHalf_ == 2) and 2 or 1
            local sfWin = b.sfWinners and b.sfWinners[sfIdx]
            local isWin = (winSlot ~= nil and sfWin == winSlot)
            local isElim = (winSlot ~= nil and sfWin ~= nil and sfWin ~= winSlot)
            updateSlotWidget(r.sfCards[i], p, isWin, isElim, winSlot ~= nil and scoutSlotIdx_ == winSlot)
        end

        if b.championSlot and b.slots[b.championSlot] then
            local ch = b.slots[b.championSlot]
            r.finalCapLbl:SetText(ch.isPlayer and "总冠军·我" or (ch.shortName .. "夺冠"))
        else
            r.finalCapLbl:SetText("决赛")
        end

        r.linesOverlay:Bind(r, b, bracketHalf_)

        -- 侦察卡显示选中选手
        local sp = b.slots[scoutSlotIdx_] or b.slots[b.playerSlot] or b.slots[1]
        if sp then
            if sp.isPlayer then
                sp.strength = EsportsApp.GetPlayerStrength(s, b.gameId)
            end
            local rm = RANK_META[sp.rank] or RANK_META.B
            r.scoutPortrait:SetSource(sp.portrait)
            r.scoutPortrait:SetRingColor(sp.isPlayer and { 252, 206, 76, 240 } or { rm.bar[1], rm.bar[2], rm.bar[3], 220 })
            r.scoutNameLbl:SetText(sp.name)
            r.scoutCrestImg:SetSource(rm.crest)
            r.scoutRankLbl:SetText(string.format("%s %s · %s", rm.tag, rm.title, sp.badge or ""))
            r.scoutRankLbl:SetFontColor(rm.bar)
            r.scoutStrLbl:SetText(string.format("战力 %d · %s", sp.strength or 20, EsportsApp.GetWinRateLabel(sp.strength)))
            r.scoutBar:SetData(sp.strength or 20, rm.bar)
            r.scoutQuipLbl:SetText(sp.quip or "")
        end

        if b.status == "registered" then
            r.fightBtn:SetLabel("等待开赛")
            if r.fightBtn.SetVariant then r.fightBtn:SetVariant("slate") end
        elseif b.status == "done" then
            r.fightBtn:SetLabel("下届再战")
            if r.fightBtn.SetVariant then r.fightBtn:SetVariant("cyan") end
        else
            r.fightBtn:SetLabel("立即出战")
            if r.fightBtn.SetVariant then r.fightBtn:SetVariant("gold") end
        end
    end

    local function setTab(tab)
        if tab == "bracket" or tab == "signup" then
            activeTab_ = tab
            if tab == "bracket" then
                local s = stateRef()
                local es = s and EsportsApp.Ensure(s)
                if es and es.bracket and es.bracket.selectedSlot then
                    scoutSlotIdx_ = es.bracket.selectedSlot
                end
            end
        end
    end

    local function getTab()
        return activeTab_
    end

    return {
        view = root,
        refresh = refresh,
        setTab = setTab,
        getTab = getTab,
    }
end

return EsportsAppView
