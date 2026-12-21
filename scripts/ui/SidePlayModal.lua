-- ============================================================================
-- SidePlayModal: 电脑实况突发抉择 / 网吧二手捡漏砍价 / 极速杯夜场水友赛
--   * zIndex = 68，每项玩法皆含多阶段画面与自由度选择
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local LiveEvents = require("phase1/LiveEvents")
local ModalNav = require("ui/ModalNav")
local Audio = require("core/AudioService")

local SidePlayModal = {}

local stateRef = nil
local onActionCb = nil
local overlay_ = nil
local isOpen_ = false
local mode_ = "live_event" -- "live_event" | "flips" | "tournament"

local currentEvent_ = nil
local eventResult_ = nil
local flipTab_ = "offers" -- "offers" | "inv"
local flipInspectUid_ = nil

local SCENE_BY_GAME = {
    gold      = "Textures/ui_hd/pc/scene_gold.png",
    raid      = "Textures/ui_hd/pc/scene_raid.png",
    boost     = "Textures/ui_hd/pc/scene_boost.png",
    companion = "Textures/ui_hd/pc/scene_companion.png",
    private   = "Textures/ui_hd/pc/scene_private.png",
    account   = "Textures/ui_hd/pc/scene_account.png",
}

local PATRON_PORTRAITS = {
    "Textures/ui_hd/portraits/patron_01.png",
    "Textures/ui_hd/portraits/patron_02.png",
    "Textures/ui_hd/portraits/patron_03.png",
    "Textures/ui_hd/portraits/patron_04.png",
    "Textures/ui_hd/portraits/patron_05.png",
    "Textures/ui_hd/portraits/patron_06.png",
    "Textures/ui_hd/portraits/patron_07.png",
    "Textures/ui_hd/portraits/patron_08.png",
}

local function pickPatronAvatar(seed)
    local n = 0
    local s = tostring(seed or "0")
    for i = 1, #s do n = n + string.byte(s, i) * i end
    return PATRON_PORTRAITS[(n % #PATRON_PORTRAITS) + 1]
end

local refs = {
    titleIcon = nil,
    titleLbl = nil,
    liveBox = nil,
    flipsBox = nil,
    tournBox = nil,
    -- Live event
    evBanner = nil,
    evGameLbl = nil,
    evTitleLbl = nil,
    evBodyLbl = nil,
    evChoiceBox = nil,
    evResultBox = nil,
    evStamp = nil,
    evOutcomeLbl = nil,
    evFxLbl = nil,
    evBtns = {},
    -- Flips
    flipTabOffers = nil,
    flipTabInv = nil,
    flipListScroll = nil,
    flipDetailBox = nil,
    flipOffers = {},
    flipInvs = {},
    flipEmptyLbl = nil,
    detIcon = nil,
    detSellerAvatar = nil,
    detName = nil,
    detInfo = nil,
    detSellerMsg = nil,
    detInspectBtn = nil,
    detBuyBtn = nil,
    detCut25Btn = nil,
    detCut40Btn = nil,
    -- Tournament
    tournBanner = nil,
    tournSelectBox = nil,
    tournMatchBox = nil,
    tournInfoLbl = nil,
    tournOppAvatar = nil,
    tournRoundLbl = nil,
    tournOppLbl = nil,
    tournPrizeLbl = nil,
    tournLogLbl = nil,
    tournTacticsBox = nil,
    tournCashOutBtn = nil,
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function notifyDirty()
    if onActionCb then onActionCb() end
end

function SidePlayModal.Build(getStateFn, onAction)
    stateRef = getStateFn
    onActionCb = onAction

    refs.titleIcon = UITheme.HDImage { src = "Textures/ui_hd/icons/notice.png", width = 24, height = 24, flexShrink = 0 }
    refs.titleLbl = UI.Label {
        text = "实况突发事件", fontSize = 15.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 30, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function() Audio.Play("wb_click"); SidePlayModal.Close() end,
    }
    local backBtn = ModalNav.CreateBackButton(function()
        if mode_ == "live_event" and not eventResult_ then return false end
        SidePlayModal.Close()
    end, { id = "sideNavBack", width = 52, height = 26, fontSize = 10.5, always = true })

    -- -----------------------------------------------------------------------
    -- 1. Live Event Box (Choose -> Outcome Step)
    -- -----------------------------------------------------------------------
    refs.evBanner = UITheme.HeroBanner { src = "Textures/ui_hd/pc/scene_gold.png", width = "100%", height = 96, radius = 10, scrim = true, flexShrink = 0 }
    refs.evGameLbl = UI.Label { text = "", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap" }
    refs.evTitleLbl = UI.Label { text = "", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "normal" }
    refs.evBodyLbl = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.38 }
    local evChoiceNodes = {}
    for ci = 1, 3 do
        local b = UITheme.Button {
            text = "选项", variant = (ci == 1) and "gold" or ((ci == 2) and "cyan" or "slate"),
            width = "100%", height = 38, fontSize = 12,
            onClick = function()
                local s = stateRef and stateRef()
                if not s or not currentEvent_ then return end
                local res = LiveEvents.ResolveChoice(s, currentEvent_, ci)
                if res then
                    eventResult_ = res
                    notifyDirty()
                    SidePlayModal.Refresh()
                end
            end,
        }
        refs.evBtns[ci] = b
        evChoiceNodes[ci] = b
    end
    refs.evChoiceBox = UI.Column { width = "100%", gap = 6, children = evChoiceNodes }

    refs.evStamp = UITheme.ResultStamp { kind = "ok", width = 42, height = 42, flexShrink = 0 }
    refs.evOutcomeLbl = UI.Label { text = "", fontSize = 12, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.4 }
    refs.evFxLbl = UI.Label { text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.green, width = "100%", whiteSpace = "normal" }
    refs.evResultBox = UI.Column {
        width = "100%", gap = 8,
        children = {
            UI.Panel {
                width = "100%", padding = 10, gap = 8, flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    refs.evStamp,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 4, children = { refs.evOutcomeLbl, refs.evFxLbl } },
                },
            },
            UITheme.Button {
                text = "继续挂机", variant = "gold", width = "100%", height = 38, fontSize = 13,
                onClick = function() Audio.Play("wb_click"); SidePlayModal.Close() end,
            },
        },
    }
    refs.liveBox = UI.Column {
        width = "100%", gap = 7,
        children = {
            refs.evBanner,
            refs.evGameLbl,
            refs.evTitleLbl,
            UI.Panel {
                width = "100%", paddingHorizontal = 2, paddingVertical = 2, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { refs.evBodyLbl },
            },
            refs.evChoiceBox,
            refs.evResultBox,
        },
    }

    -- -----------------------------------------------------------------------
    -- 2. Second-Hand Flip Market (List -> Inspect + 3-tier Haggle Dialogue)
    -- -----------------------------------------------------------------------
    refs.flipTabOffers = UITheme.Button {
        text = "网吧急出", variant = "gold", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5,
        onClick = function() Audio.Play("wb_click"); flipInspectUid_ = nil; flipTab_ = "offers"; SidePlayModal.Refresh() end,
    }
    refs.flipTabInv = UITheme.Button {
        text = "我的货架", variant = "slate", flexGrow = 1, flexBasis = 0, height = 30, fontSize = 11.5,
        onClick = function() Audio.Play("wb_click"); flipInspectUid_ = nil; flipTab_ = "inv"; SidePlayModal.Refresh() end,
    }
    local flipListNodes = {}
    for fi = 1, 3 do
        local fIcon = UITheme.HDImage { src = "Textures/ui_hd/gear/gear_monitor.png", width = 40, height = 40, flexShrink = 0 }
        local fName = UI.Label { text = "", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local fPrice = UI.Label { text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.cyan, whiteSpace = "nowrap" }
        local fDesc = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local fBtn = UITheme.Button {
            text = "看货谈价", variant = "cyan", width = 68, height = 28, fontSize = 10.5, paddingHorizontal = 3, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local fl = LiveEvents.EnsureFlips(s)
                local off = fl and fl.offers[fi]
                if off then
                    Audio.Play("wb_click")
                    flipInspectUid_ = off.uid
                    SidePlayModal.Refresh()
                end
            end,
        }
        local fc = UI.Panel {
            width = "100%", height = 62, paddingHorizontal = 8, paddingVertical = 5, gap = 7,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                fIcon,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { fName, fPrice } },
                        fDesc,
                    },
                },
                fBtn,
            },
        }
        refs.flipOffers[fi] = { card = fc, fIcon = fIcon, fName = fName, fPrice = fPrice, fDesc = fDesc, fBtn = fBtn }
        flipListNodes[#flipListNodes + 1] = fc
    end
    for ii = 1, 4 do
        local iIcon = UITheme.HDImage { src = "Textures/ui_hd/gear/gear_monitor.png", width = 38, height = 38, flexShrink = 0 }
        local iName = UI.Label { text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.white, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
        local iVal = UI.Label { text = "", fontSize = 10.5, color = UITheme.C.green, whiteSpace = "nowrap" }
        local iMeta = UI.Label { text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local bXian = UITheme.Button {
            text = "咸鱼卖", variant = "gold", width = 52, height = 26, fontSize = 10, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local fl = LiveEvents.EnsureFlips(s)
                local it = fl and fl.inventory[ii]
                if it then LiveEvents.SellFlipItem(s, it.uid, "xianyu"); notifyDirty(); SidePlayModal.Refresh() end
            end,
        }
        local bFast = UITheme.Button {
            text = "熟人收", variant = "slate", width = 52, height = 26, fontSize = 10, paddingHorizontal = 2, flexShrink = 0,
            onClick = function()
                local s = stateRef and stateRef()
                local fl = LiveEvents.EnsureFlips(s)
                local it = fl and fl.inventory[ii]
                if it then LiveEvents.SellFlipItem(s, it.uid, "buddy"); notifyDirty(); SidePlayModal.Refresh() end
            end,
        }
        local ic = UI.Panel {
            width = "100%", height = 60, paddingHorizontal = 7, paddingVertical = 5, gap = 6,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell_sel" },
                iIcon,
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Row { width = "100%", paddingHorizontal = 2, gap = 4, alignItems = "center", children = { iName, iVal } },
                        iMeta,
                    },
                },
                bXian, bFast,
            },
        }
        refs.flipInvs[ii] = { card = ic, iIcon = iIcon, iName = iName, iVal = iVal, iMeta = iMeta }
        flipListNodes[#flipListNodes + 1] = ic
    end
    refs.flipEmptyLbl = UI.Label { text = "", fontSize = 11, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "normal" }
    flipListNodes[#flipListNodes + 1] = refs.flipEmptyLbl

    refs.flipListScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
        children = { UI.Column { width = "100%", gap = 6, children = flipListNodes } },
    }

    -- Flip inspect + haggle screen
    refs.detIcon = UITheme.HDImage { src = "Textures/ui_hd/gear/gear_monitor.png", width = 46, height = 46 }
    refs.detSellerAvatar = UITheme.HDImage { src = "Textures/ui_hd/portraits/patron_01.png", width = 34, height = 34 }
    refs.detName = UI.Label { text = "", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.detInfo = UI.Label { text = "", fontSize = 11, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.detSellerMsg = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.35 }
    refs.detInspectBtn = UITheme.Button {
        text = "花2精仔细验机", variant = "cyan", width = "100%", height = 32, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if s and flipInspectUid_ then LiveEvents.InspectFlip(s, flipInspectUid_); notifyDirty(); SidePlayModal.Refresh() end
        end,
    }
    refs.detBuyBtn = UITheme.Button {
        text = "成交拿下", variant = "gold", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function()
            local s = stateRef and stateRef()
            if s and flipInspectUid_ then
                local ok = LiveEvents.HaggleFlip(s, flipInspectUid_, "buy")
                if ok then flipInspectUid_ = nil; flipTab_ = "inv" end
                notifyDirty(); SidePlayModal.Refresh()
            end
        end,
    }
    refs.detCut25Btn = UITheme.Button {
        text = "砍价-25%", variant = "slate", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function()
            local s = stateRef and stateRef()
            if s and flipInspectUid_ then
                LiveEvents.HaggleFlip(s, flipInspectUid_, "cut25")
                notifyDirty(); SidePlayModal.Refresh()
            end
        end,
    }
    refs.detCut40Btn = UITheme.Button {
        text = "狠砍-40%", variant = "danger", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11.5, paddingHorizontal = 3,
        onClick = function()
            local s = stateRef and stateRef()
            if s and flipInspectUid_ then
                LiveEvents.HaggleFlip(s, flipInspectUid_, "cut40")
                notifyDirty(); SidePlayModal.Refresh()
            end
        end,
    }
    refs.flipDetailBox = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, gap = 8,
        children = {
            UI.Panel {
                width = "100%", padding = 10, gap = 7, flexDirection = "column",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    UI.Row {
                        width = "100%", gap = 8, alignItems = "center",
                        children = {
                            refs.detIcon,
                            UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 3, children = { refs.detName, refs.detInfo } },
                            refs.detSellerAvatar,
                        },
                    },
                    refs.detSellerMsg,
                },
            },
            refs.detInspectBtn,
            UI.Row { width = "100%", height = 34, gap = 5, paddingHorizontal = 2, children = { refs.detBuyBtn, refs.detCut25Btn, refs.detCut40Btn } },
            UITheme.Button {
                text = "‹ 返回货摊", variant = "slate", width = "100%", height = 32, fontSize = 11.5,
                onClick = function() Audio.Play("wb_click"); flipInspectUid_ = nil; SidePlayModal.Refresh() end,
            },
        },
    }
    refs.flipsBox = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6,
        children = {
            UI.Row { width = "100%", height = 30, gap = 6, paddingHorizontal = 2, children = { refs.flipTabOffers, refs.flipTabInv } },
            refs.flipListScroll,
            refs.flipDetailBox,
        },
    }

    -- -----------------------------------------------------------------------
    -- 3. Netcafe Night Tournament (Select Track -> 3-Round Tactical Duel -> Cash Out)
    -- -----------------------------------------------------------------------
    refs.tournBanner = UITheme.HeroBanner { src = "Textures/ui_hd/pc/scene_boost.png", width = "100%", height = 84, radius = 10, scrim = true, flexShrink = 0 }
    local trackNodes = {
        UI.Label { text = "每精力周期可报名 1 次，3轮夺冠最高赢 ¥210 + 口碑", fontSize = 11, color = UITheme.C.cyan, width = "100%", whiteSpace = "normal" },
    }
    for _, trk in ipairs(LiveEvents.TOURNAMENT_TRACKS) do
        local track = trk
        trackNodes[#trackNodes + 1] = UI.Panel {
            width = "100%", height = 54, paddingHorizontal = 8, paddingVertical = 5, gap = 8,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "cell" },
                UITheme.HDImage { src = track.icon, width = 38, height = 38, flexShrink = 0 },
                UI.Column {
                    flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                    children = {
                        UI.Label { text = track.name, fontSize = 12.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" },
                        UI.Label { text = string.format("报名 ¥%d · 冠军奖励 ¥%d", track.fee, track.prizes[3]), fontSize = 10.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" },
                    },
                },
                UITheme.Button {
                    text = "报名", variant = "gold", width = 64, height = 30, fontSize = 11.5, paddingHorizontal = 2, flexShrink = 0,
                    onClick = function()
                        local s = stateRef and stateRef()
                        if s and LiveEvents.StartTournament(s, track.key) then
                            notifyDirty(); SidePlayModal.Refresh()
                        end
                    end,
                },
            },
        }
    end
    refs.tournSelectBox = UI.Column { width = "100%", gap = 6, children = trackNodes }

    refs.tournOppAvatar = UITheme.HDImage { src = "Textures/ui_hd/portraits/patron_01.png", width = 40, height = 40 }
    refs.tournRoundLbl = UI.Label { text = "第 1/3 轮", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap" }
    refs.tournPrizeLbl = UI.Label { text = "已赢 ¥0", fontSize = 12, fontWeight = "bold", color = UITheme.C.green, whiteSpace = "nowrap" }
    refs.tournOppLbl = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.tournLogLbl = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.35 }
    refs.tournTacticsBox = UI.Row {
        width = "100%", height = 38, gap = 5, paddingHorizontal = 2, alignItems = "center",
        children = {
            UITheme.Button {
                text = "稳健运营", variant = "slate", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11, paddingHorizontal = 2,
                onClick = function()
                    local s = stateRef and stateRef()
                    if s then LiveEvents.PlayTournamentRound(s, "steady"); notifyDirty(); SidePlayModal.Refresh() end
                end,
            },
            UITheme.Button {
                text = "耗4精强压", variant = "gold", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11, paddingHorizontal = 2,
                onClick = function()
                    local s = stateRef and stateRef()
                    if s then LiveEvents.PlayTournamentRound(s, "focus"); notifyDirty(); SidePlayModal.Refresh() end
                end,
            },
            UITheme.Button {
                text = "激进抢节奏", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11, paddingHorizontal = 2,
                onClick = function()
                    local s = stateRef and stateRef()
                    if s then LiveEvents.PlayTournamentRound(s, "rush"); notifyDirty(); SidePlayModal.Refresh() end
                end,
            },
        },
    }
    refs.tournCashOutBtn = UITheme.Button {
        text = "领奖结算", variant = "green", width = "100%", height = 36, fontSize = 12,
        onClick = function()
            local s = stateRef and stateRef()
            if s and LiveEvents.CashOutTournament(s) then
                notifyDirty(); SidePlayModal.Refresh()
            end
        end,
    }
    refs.tournMatchBox = UI.Column {
        width = "100%", gap = 8,
        children = {
            UI.Panel {
                width = "100%", padding = 10, gap = 6, flexDirection = "column",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    UI.Row {
                        width = "100%", gap = 8, alignItems = "center",
                        children = {
                            refs.tournOppAvatar,
                            UI.Column {
                                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                                children = {
                                    UI.Row {
                                        width = "100%", gap = 5, alignItems = "center",
                                        children = {
                                            UITheme.HDImage { src = "Textures/ui_hd/icons/achieve.png", width = 18, height = 18, flexShrink = 0 },
                                            refs.tournRoundLbl,
                                            refs.tournPrizeLbl,
                                        },
                                    },
                                    refs.tournOppLbl,
                                },
                            },
                        },
                    },
                    refs.tournLogLbl,
                },
            },
            refs.tournTacticsBox,
            refs.tournCashOutBtn,
        },
    }
    refs.tournBox = UI.Column {
        width = "100%", gap = 8,
        children = { refs.tournBanner, refs.tournSelectBox, refs.tournMatchBox },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 358, height = 456, padding = 12, gap = 8,
        flexDirection = "column", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 30, paddingHorizontal = 2, alignItems = "center", gap = 6, children = { refs.titleIcon, refs.titleLbl, backBtn, closeBtn } },
            refs.liveBox,
            refs.flipsBox,
            refs.tournBox,
        },
    }
    refs.card = card

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 68, backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        onClick = function()
            if mode_ == "live_event" and not eventResult_ then return end
            Audio.Play("wb_click")
            SidePlayModal.Close()
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function SidePlayModal.OpenLiveEvent(ev)
    if not ev then return end
    currentEvent_ = ev
    eventResult_ = nil
    mode_ = "live_event"
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    SidePlayModal.Refresh()
end

function SidePlayModal.OpenFlipMarket()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    LiveEvents.RefreshFlips(s, nil, false)
    mode_ = "flips"
    flipTab_ = "offers"
    flipInspectUid_ = nil
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    SidePlayModal.Refresh()
end

function SidePlayModal.OpenTournament()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    mode_ = "tournament"
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    SidePlayModal.Refresh()
end

function SidePlayModal.Close()
    isOpen_ = false
    currentEvent_ = nil
    eventResult_ = nil
    flipInspectUid_ = nil
    if overlay_ then overlay_:SetVisible(false) end
    ModalNav.Clear()
end

function SidePlayModal.IsOpen()
    return isOpen_
end

function SidePlayModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end

    if refs.card then
        local flipH = flipInspectUid_ and 402 or 376
        refs.card:SetStyle({ height = (mode_ == "flips") and flipH or ((mode_ == "tournament") and 404 or 448) })
    end
    setVis(refs.liveBox, mode_ == "live_event")
    setVis(refs.flipsBox, mode_ == "flips")
    setVis(refs.tournBox, mode_ == "tournament")

    if mode_ == "live_event" and currentEvent_ then
        refs.titleIcon:SetSource("Textures/ui_hd/icons/notice.png")
        refs.titleLbl:SetText("实况突发抉择")
        refs.evBanner:SetSource(SCENE_BY_GAME[currentEvent_.gameKey] or "Textures/ui_hd/pc/pc_desk_esports.jpg")
        refs.evGameLbl:SetText(currentEvent_.gameName or "游戏实况")
        refs.evTitleLbl:SetText(currentEvent_.title or "")
        refs.evBodyLbl:SetText(currentEvent_.body or "")
        if eventResult_ then
            setVis(refs.evChoiceBox, false)
            setVis(refs.evResultBox, true)
            if refs.evStamp then refs.evStamp:SetKind("ok") end
            refs.evOutcomeLbl:SetText(eventResult_.outcome or "")
            refs.evFxLbl:SetText(eventResult_.fxText or "")
        else
            setVis(refs.evChoiceBox, true)
            setVis(refs.evResultBox, false)
            for ci = 1, 3 do
                local ch = currentEvent_.choices and currentEvent_.choices[ci]
                if ch then
                    setVis(refs.evBtns[ci], true)
                    refs.evBtns[ci]:SetLabel(ch.label)
                    local okCash = (s.cash or 0) >= (ch.cost or 0)
                    local okEn = (s.p1.st.en or 0) >= (ch.enCost or 0)
                    refs.evBtns[ci]:SetBtnDisabled((not okCash) or (not okEn))
                else
                    setVis(refs.evBtns[ci], false)
                end
            end
        end
    elseif mode_ == "flips" then
        refs.titleIcon:SetSource("Textures/ui_hd/phone_apps/app_xianyu.png")
        refs.titleLbl:SetText("网吧二手捡漏台")
        local fl = LiveEvents.EnsureFlips(s)
        local inDet = (flipInspectUid_ ~= nil)
        refs.flipTabOffers:SetVariant((not inDet and flipTab_ == "offers") and "gold" or "slate")
        refs.flipTabInv:SetVariant((not inDet and flipTab_ == "inv") and "gold" or "slate")
        refs.flipTabInv:SetLabel(string.format("我的货架(%d)", #(fl.inventory or {})))

        setVis(refs.flipListScroll, not inDet)
        setVis(refs.flipDetailBox, inDet)
        if inDet then
            local off = nil
            for _, o in ipairs(fl.offers or {}) do
                if o.uid == flipInspectUid_ then off = o; break end
            end
            if off then
                refs.detIcon:SetSource(off.icon or "ui_hd/gear/gear_monitor.png")
                refs.detSellerAvatar:SetSource(pickPatronAvatar(off.uid))
                refs.detName:SetText(off.name)
                refs.detInfo:SetText(string.format("当前要价 ¥%d · %s", off.curPrice or off.askPrice, off.inspected and ("品相:" .. off.qualityLabel) or "未验机(品相未知)"))
                refs.detSellerMsg:SetText("卖家：「" .. (off.sellerMsg or "") .. "」")
                local gone = (off.stage == "gone")
                refs.detInspectBtn:SetBtnDisabled(off.inspected or gone or (s.p1.st.en or 0) < 2)
                refs.detInspectBtn:SetLabel(off.inspected and "已完成验机" or "花2精仔细验机")
                refs.detBuyBtn:SetLabel("成交 ¥" .. (off.curPrice or off.askPrice))
                refs.detBuyBtn:SetBtnDisabled(gone or (s.cash or 0) < (off.curPrice or off.askPrice))
                refs.detCut25Btn:SetBtnDisabled(gone or off.stage == "counter")
                refs.detCut40Btn:SetBtnDisabled(gone or off.stage == "counter")
            else
                flipInspectUid_ = nil
                SidePlayModal.Refresh()
            end
        elseif flipTab_ == "offers" then
            local offers = fl.offers or {}
            for ii = 1, 4 do setVis(refs.flipInvs[ii].card, false) end
            for fi = 1, 3 do
                local fc = refs.flipOffers[fi]
                local off = offers[fi]
                if off then
                    setVis(fc.card, true)
                    fc.fIcon:SetSource(off.icon or "ui_hd/gear/gear_monitor.png")
                    fc.fName:SetText(off.name)
                    fc.fPrice:SetText("¥" .. (off.curPrice or off.askPrice))
                    fc.fDesc:SetText(off.inspected and ("已验：" .. off.qualityLabel) or off.desc)
                    fc.fBtn:SetLabel(off.stage == "gone" and "已撤摊" or "验货砍价")
                    fc.fBtn:SetBtnDisabled(off.stage == "gone")
                else
                    setVis(fc.card, false)
                end
            end
            setVis(refs.flipEmptyLbl, #offers == 0)
            refs.flipEmptyLbl:SetText("本期网吧急出货已收完，下个精力周期再刷新。")
        else
            for fi = 1, 3 do setVis(refs.flipOffers[fi].card, false) end
            local inv = fl.inventory or {}
            for ii = 1, 4 do
                local ic = refs.flipInvs[ii]
                local it = inv[ii]
                if it then
                    setVis(ic.card, true)
                    ic.iIcon:SetSource(it.icon or "ui_hd/gear/gear_monitor.png")
                    ic.iName:SetText(it.name)
                    ic.iVal:SetText("估¥" .. it.marketVal)
                    ic.iMeta:SetText(string.format("购入¥%d · %s", it.cost, it.qualityLabel))
                else
                    setVis(ic.card, false)
                end
            end
            setVis(refs.flipEmptyLbl, #inv == 0)
            refs.flipEmptyLbl:SetText("货架空空如也，先去「网吧急出」捡漏吧。")
        end
    elseif mode_ == "tournament" then
        refs.titleIcon:SetSource("Textures/ui_hd/icons/achieve.png")
        refs.titleLbl:SetText("极速杯夜场水友赛")
        local tr = s.p1.tournament or {}
        local act = tr.active
        setVis(refs.tournSelectBox, act == nil)
        setVis(refs.tournMatchBox, act ~= nil)
        if act then
            refs.tournBanner:SetSource(SCENE_BY_GAME[act.trackKey] or "Textures/ui_hd/pc/scene_boost.png")
            refs.tournOppAvatar:SetSource(pickPatronAvatar((act.trackKey or "") .. tostring(act.round or 1)))
            refs.tournRoundLbl:SetText(string.format("%s · 第%d/%d轮", act.trackName, act.round, act.maxRounds))
            refs.tournPrizeLbl:SetText(string.format("当前奖 ¥%d", act.currentPrize or 0))
            refs.tournOppLbl:SetText(act.status == "playing" and ("当前对手：" .. (act.oppName or "路人")) or (act.status == "champion" and "已夺得本届冠军！" or "本场已淘汰"))
            refs.tournLogLbl:SetText(act.logText or "")
            setVis(refs.tournTacticsBox, act.status == "playing")
            if act.status == "playing" then
                refs.tournCashOutBtn:SetLabel((act.currentPrize or 0) > 0 and ("见好就收领 ¥" .. act.currentPrize) or "弃权退赛")
                refs.tournCashOutBtn:SetVariant((act.currentPrize or 0) > 0 and "green" or "slate")
            else
                refs.tournCashOutBtn:SetLabel((act.currentPrize or 0) > 0 and ("领走奖金 +¥" .. act.currentPrize) or "结束离场")
                refs.tournCashOutBtn:SetVariant("gold")
            end
        else
            refs.tournBanner:SetSource("Textures/ui_hd/pc/scene_boost.png")
        end
    end
end

return SidePlayModal
