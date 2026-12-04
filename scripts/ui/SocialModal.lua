-- ============================================================================
-- SocialModal: 邻桌交友系统（严格遵循 Skill 3.2 网格+底详情 与 铁律4 图片最大化）
--   * 上部 3 列全幅大立绘好友卡片（立绘铺满 ≥72% 卡面，无裸几何内框）
--   * 下部统一固定高详情互动卡：选中好友资料 + 搭话 / 请客散烟 / 组队(+18%) / 借还急用钱
-- ============================================================================
local UI = require("urhox-libs/UI")
local Npcs = require("config/Npcs")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local SocialModal = {}

local stateRef = nil
local actionsRef = {}
local overlay_ = nil
local isOpen_ = false
local selectedId_ = "ajie"

local refs = {
    squadBanner = nil,
    cards = {},
    detTitle = nil,
    detStatus = nil,
    detAct = nil,
    detDesc = nil,
    btnChat = nil,
    btnTreat = nil,
    btnSquad = nil,
    btnBorrow = nil,
}

-- 立绘直出背景控件（在切角卡面内铺满上部 134px，绝不用裸线方框缩小头像）
local BuddyPortraitBg = UI.Widget:Extend("BuddyPortraitBg")
function BuddyPortraitBg:Init(props)
    props = props or {}
    local src = props.src or ""
    props.src = nil
    props.position = "absolute"
    props.left = 2
    props.right = 2
    props.top = 2
    props.height = 136
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
end
function BuddyPortraitBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    UITheme.DrawImageRounded(nvg, self._src, l.x, l.y, l.w, l.h, 9, 0.98, "cover")
    -- 底部渐隐衔接好感条与名字
    nvgBeginPath(nvg)
    nvgRoundedRectVarying(nvg, l.x, l.y + l.h - 40, l.w, 40, 0, 0, 9, 9)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y + l.h - 40, l.x, l.y + l.h,
        nvgRGBA(12, 16, 28, 0), nvgRGBA(12, 16, 28, 238)))
    nvgFill(nvg)
    nvgRestore(nvg)
end

local BuddyBar = UI.Widget:Extend("BuddyTrustBar")
function BuddyBar:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._ratio = 0.15
end
function BuddyBar:SetRatio(r)
    self._ratio = math.max(0, math.min(1, r or 0))
end
function BuddyBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 2 then return end
    local r = l.h * 0.5
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
    nvgFillColor(nvg, nvgRGBA(8, 12, 26, 220))
    nvgFill(nvg)
    local fw = math.max(0, l.w * self._ratio)
    if fw > 1 then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, math.min(l.w, math.max(l.h, fw)), l.h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + fw, l.y,
            nvgRGBA(42, 165, 225, 255), nvgRGBA(96, 240, 175, 255)))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(80, 210, 255, 165))
    nvgStroke(nvg)
    nvgRestore(nvg)
end

function SocialModal.Build(getStateFn, actions)
    stateRef = getStateFn
    actionsRef = actions or {}

    refs.squadBanner = UI.Label {
        text = "当前：单排中", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.cyan,
        height = 16, flexGrow = 1, flexShrink = 1, minWidth = 0, textAlign = "right",
        whiteSpace = "nowrap", overflow = "hidden",
    }

    local gridCols = {}
    for _, bid in ipairs(Npcs.BUDDY_ORDER or {}) do
        local cfg = Npcs.BUDDIES[bid]
        local bg = UITheme.NineSlice { preset = "cell" }
        local badgeBg = UITheme.NineSlice { preset = "pill", accent = "cyan" }
        local badgeLbl = UI.Label {
            text = "情18", fontSize = 8.5, fontWeight = "bold", color = UITheme.C.green,
            width = "100%", textAlign = "center", whiteSpace = "nowrap",
        }
        local topBadge = UI.Panel {
            position = "absolute", right = 4, top = 4, width = 44, height = 17,
            justifyContent = "center", alignItems = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { badgeBg, badgeLbl },
        }
        local nameLbl = UI.Label {
            text = cfg.name, fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold,
            height = 16, whiteSpace = "nowrap",
        }
        local roleLbl = UI.Label {
            text = cfg.role, fontSize = 8.5, color = UITheme.C.textSub,
            height = 14, flexGrow = 1, flexShrink = 1, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden",
        }
        local bar = BuddyBar { width = "100%", height = 6 }

        local cardPanel = UI.Panel {
            flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 178,
            paddingHorizontal = 6, paddingBottom = 6, gap = 3,
            flexDirection = "column", justifyContent = "flex-end",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                bg,
                BuddyPortraitBg { src = cfg.portrait },
                topBadge,
                UI.Row { width = "100%", height = 16, alignItems = "center", gap = 3, children = { nameLbl, roleLbl } },
                bar,
            },
            onClick = function()
                Audio.Play("wb_click")
                selectedId_ = bid
                SocialModal.Refresh()
            end,
        }
        refs.cards[bid] = { bg = bg, badgeBg = badgeBg, badgeLbl = badgeLbl, bar = bar }
        gridCols[#gridCols + 1] = cardPanel
    end

    refs.detTitle = UI.Label {
        text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold,
        height = 17, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.detStatus = UI.Label {
        text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.green,
        height = 17, whiteSpace = "nowrap",
    }
    refs.detAct = UI.Label {
        text = "", fontSize = 9.5, color = UITheme.C.cyan,
        width = "100%", height = 15, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.detDesc = UI.Label {
        text = "", fontSize = 9.5, color = UITheme.C.textSub,
        width = "100%", height = 28, whiteSpace = "normal",
    }

    refs.btnChat = UITheme.Button {
        text = "搭话+4", variant = "cyan", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0,
        height = 30, fontSize = 10, paddingHorizontal = 2,
        onClick = function()
            if actionsRef.onOpenBuddyChat then
                actionsRef.onOpenBuddyChat(selectedId_)
            elseif actionsRef.onInteractBuddy then
                actionsRef.onInteractBuddy(selectedId_, "chat")
            end
            SocialModal.Refresh()
        end,
    }
    refs.btnTreat = UITheme.Button {
        text = "请客+12", variant = "gold", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0,
        height = 30, fontSize = 10, paddingHorizontal = 2,
        onClick = function()
            if actionsRef.onInteractBuddy then actionsRef.onInteractBuddy(selectedId_, "treat") end
            SocialModal.Refresh()
        end,
    }
    refs.btnSquad = UITheme.Button {
        text = "组队+18%", variant = "green", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0,
        height = 30, fontSize = 10, paddingHorizontal = 2,
        onClick = function()
            if actionsRef.onInteractBuddy then actionsRef.onInteractBuddy(selectedId_, "squad") end
            SocialModal.Refresh()
        end,
    }
    refs.btnBorrow = UITheme.Button {
        text = "借¥150", variant = "slate", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0,
        height = 30, fontSize = 10, paddingHorizontal = 2,
        onClick = function()
            if actionsRef.onInteractBuddy then actionsRef.onInteractBuddy(selectedId_, "borrow") end
            SocialModal.Refresh()
        end,
    }

    local detailBox = UI.Panel {
        width = "100%", height = 128, flexShrink = 0, paddingHorizontal = 4, paddingVertical = 4, gap = 4,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
            UI.Row { width = "100%", height = 17, flexShrink = 0, alignItems = "center", gap = 4, children = { refs.detTitle, refs.detStatus } },
            refs.detAct,
            refs.detDesc,
            UI.Row {
                width = "100%", height = 32, flexShrink = 0, paddingHorizontal = 2, gap = 4, alignItems = "center",
                children = { refs.btnChat, refs.btnTreat, refs.btnSquad, refs.btnBorrow },
            },
        },
    }

    local card = UI.Panel {
        width = 354, padding = 9, gap = 6,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row {
                width = "100%", height = 24, flexShrink = 0, alignItems = "center", gap = 6,
                children = {
                    UI.Label { text = "邻桌交友", fontSize = 13, fontWeight = "bold", color = UITheme.C.text, flexShrink = 0, whiteSpace = "nowrap" },
                    refs.squadBanner,
                    UITheme.Button {
                        text = "×", variant = "slate", width = 26, height = 22, fontSize = 13, paddingHorizontal = 0,
                        onClick = function()
                            Audio.Play("wb_click")
                            SocialModal.Close()
                        end,
                    },
                },
            },
            UI.Row { width = "100%", height = 178, flexShrink = 0, paddingHorizontal = 2, gap = 5, children = gridCols },
            detailBox,
            UI.Label {
                text = "点立绘选熟人 · 专精对应游戏才触发组队加成 · 混熟可借急用钱",
                fontSize = 9.5, height = 16, color = UITheme.C.textDim, width = "100%", textAlign = "center",
                whiteSpace = "nowrap", overflow = "hidden",
            },
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0,
        zIndex = 60,
        backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, paddingVertical = 6,
        onClick = function()
            Audio.Play("wb_click")
            SocialModal.Close()
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function SocialModal.Open()
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    SocialModal.Refresh()
end

function SocialModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
end

function SocialModal.IsOpen()
    return isOpen_
end

function SocialModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    local p1 = s.p1

    if (p1.buddySlicesLeft or 0) > 0 and p1.activeBuddy and Npcs.BUDDIES[p1.activeBuddy] then
        local bCfg = Npcs.BUDDIES[p1.activeBuddy]
        refs.squadBanner:SetText(string.format("组队:%s·%s(%d分/+¥%.0f)", bCfg.name, bCfg.specialtyShort or "", p1.buddySlicesLeft * 30, p1.buddyBonusEarned or 0))
        refs.squadBanner:SetFontColor(UITheme.C.green)
    else
        refs.squadBanner:SetText("当前：单排中")
        refs.squadBanner:SetFontColor(UITheme.C.cyan)
    end

    for _, bid in ipairs(Npcs.BUDDY_ORDER or {}) do
        local bd = (p1.buddies and p1.buddies[bid]) or { trust = 5 }
        local cr = refs.cards[bid]
        local trust = math.floor(bd.trust or 5)
        local isSel = (bid == selectedId_)
        local isSquad = (p1.activeBuddy == bid and (p1.buddySlicesLeft or 0) > 0)

        cr.bg:SetPreset(isSel and "cell_sel" or "cell")
        cr.bar:SetRatio(trust / 100)
        if isSquad then
            cr.badgeLbl:SetText("组队中")
            cr.badgeLbl:SetFontColor(UITheme.C.gold)
        else
            cr.badgeLbl:SetText("情" .. trust)
            cr.badgeLbl:SetFontColor(UITheme.C.green)
        end
    end

    local cfg = Npcs.BUDDIES[selectedId_] or Npcs.BUDDIES.ajie
    local bd = (p1.buddies and p1.buddies[cfg.id]) or { trust = 5, chattedDay = 0, treatedDay = 0, debt = 0 }
    local trust = math.floor(bd.trust or 5)
    local isSquad = (p1.activeBuddy == cfg.id and (p1.buddySlicesLeft or 0) > 0)
    local bonusPct = math.floor((cfg.squadBonus or 0.22) * 100 + 0.5)

    refs.detTitle:SetText(cfg.name .. " · " .. cfg.seatLabel)
    refs.detStatus:SetText(isSquad and string.format("好感 %d · 组队剩%d分(+%d%%)", trust, p1.buddySlicesLeft * 30, bonusPct) or string.format("好感 %d/100", trust))
    refs.detStatus:SetFontColor(isSquad and UITheme.C.gold or UITheme.C.green)
    refs.detAct:SetText("★ 专精组队：" .. (cfg.specialtyLabel or cfg.activity))

    local debtStr = ((bd.debt or 0) > 0) and string.format("（待还 ¥%d）", bd.debt)
        or string.format("（组队需情%d · 借¥%d需情%d）", cfg.squadMinTrust, cfg.borrowMax, cfg.borrowMinTrust)
    refs.detDesc:SetText(cfg.desc .. debtStr)

    local chatDone = (bd.chattedDay == s.day)
    refs.btnChat:SetLabel(chatDone and "已搭话" or "搭话+4")
    refs.btnChat:SetVariant(chatDone and "slate" or "cyan")
    refs.btnChat:SetBtnDisabled(chatDone)

    local treatDone = (bd.treatedDay == s.day)
    refs.btnTreat:SetLabel(treatDone and "已请客" or ("请¥" .. cfg.treatCost .. "(+8)"))
    refs.btnTreat:SetVariant(treatDone and "slate" or "gold")
    refs.btnTreat:SetBtnDisabled(treatDone or s.cash < cfg.treatCost)

    local canSquad = trust >= (cfg.squadMinTrust or 45)
    refs.btnSquad:SetLabel(isSquad and "组队中" or (canSquad and ("组队+" .. bonusPct .. "%") or ("组队需情" .. cfg.squadMinTrust)))
    refs.btnSquad:SetVariant(isSquad and "gold" or (canSquad and "green" or "slate"))
    refs.btnSquad:SetBtnDisabled(not canSquad or isSquad)

    if (bd.debt or 0) > 0 then
        local canPay = s.cash >= bd.debt
        refs.btnBorrow:SetLabel("还¥" .. bd.debt)
        refs.btnBorrow:SetVariant(canPay and "cyan" or "slate")
        refs.btnBorrow:SetBtnDisabled(not canPay)
    else
        local canBorrow = trust >= (cfg.borrowMinTrust or 65)
        refs.btnBorrow:SetLabel(canBorrow and ("借¥" .. cfg.borrowMax) or ("借需" .. cfg.borrowMinTrust))
        refs.btnBorrow:SetVariant(canBorrow and "cyan" or "slate")
        refs.btnBorrow:SetBtnDisabled(not canBorrow)
    end
end

return SocialModal
