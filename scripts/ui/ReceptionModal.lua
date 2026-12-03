-- ============================================================================
-- ReceptionModal: 极速网吧前台美女「苏晚晴」一站式对接中心（严格对齐概念图与铁律4/8）
--   * 顶部：苏晚晴全高半身立绘直接融于切角烟熏玻璃舞台（无缩略小方框/无裸几何边框）+ 动态台词气泡
--   * 中部：4 分类页签 + 3×3 近方形大图格子（主图占格 ≥60%，尾行透明占位对齐不拉扁条）
--   * 底部：固定高详情说明区（零跳变）+ 主操作按钮
-- ============================================================================
local UI = require("urhox-libs/UI")
local Seats = require("config/Seats")
local Items = require("config/Items")
local Games = require("config/Games")
local SleepCfg = require("config/Sleep")
local Npcs = require("config/Npcs")
local Needs = require("phase1/Needs")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local ReceptionModal = {}

local MAX_CELLS = 9

local stateRef = nil
local actionsRef = {}
local overlay_ = nil
local isOpen_ = false
local curTab_ = 1
local curSel_ = 1

local refs = {
    closeBtn = nil,
    trustLbl = nil,
    vipLbl = nil,
    trustBar = nil,
    speechLbl = nil,
    tabBtns = {},
    cells = {},
    detailTitle = nil,
    detailFx = nil,
    detailDesc = nil,
    actionBtn = nil,
}

-- 顶部苏晚晴大立绘舞台背景（切角内全高铺展 + 向右平滑融入暗玻，无裸线方框挤压）
local SuWanqingHeroBg = UI.Widget:Extend("SuWanqingHeroBg")
function SuWanqingHeroBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function SuWanqingHeroBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local c = math.min(8, h * 0.18)

    nvgSave(nvg)
    nvgBeginPath(nvg)
    UITheme.TechPath(nvg, x + 1, y + 1, w - 2, h - 2, c)
    local imgSize = h - 2
    local img = UITheme.LoadHDImage(nvg, "Textures/ui_hd/portraits/npc_suwanqing.png")
    if img then
        local pat = nvgImagePattern(nvg, x + 1, y + 1, imgSize, imgSize, 0, img.handle, 0.98)
        nvgFillPaint(nvg, pat)
        nvgFill(nvg)
    end

    -- 从立绘右半边平滑过渡到右侧深蓝玻璃背景
    local fadeX0 = x + imgSize * 0.62
    local fadeX1 = x + imgSize + 6
    nvgBeginPath(nvg)
    UITheme.TechPath(nvg, x + 1, y + 1, w - 2, h - 2, c)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, fadeX0, y, fadeX1, y,
        nvgRGBA(14, 19, 34, 0), nvgRGBA(14, 19, 34, 215)))
    nvgFill(nvg)

    -- 底部轻微压暗增强可读性
    nvgBeginPath(nvg)
    UITheme.TechPath(nvg, x + 1, y + 1, w - 2, h - 2, c)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h * 0.65, x, y + h,
        nvgRGBA(10, 14, 28, 0), nvgRGBA(10, 14, 28, 125)))
    nvgFill(nvg)
    nvgRestore(nvg)
end

-- 格子内大图渲染器（透明物品图按完整宽高居中放大铺满，立绘/场景按 cover 铺满，绝不二次压缩）
local CellArtWidget = UI.Widget:Extend("ReceptionCellArt")
function CellArtWidget:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = ""
    self._alpha = 1
    self._fit = "contain"
end
function CellArtWidget:SetArt(src, alpha, fit)
    self._src = UITheme.ResolvePath(src or "")
    self._alpha = alpha or 1
    self._fit = fit or "contain"
end
function CellArtWidget:Render(nvg)
    if self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, self._alpha, self._fit)
    nvgRestore(nvg)
end

-- 轻量平滑好感条
local TrustBar = UI.Widget:Extend("SqTrustBar")
function TrustBar:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._ratio = 0.2
end
function TrustBar:SetRatio(r)
    self._ratio = math.max(0, math.min(1, r or 0))
end
function TrustBar:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 2 then return end
    local r = l.h * 0.5
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, r)
    nvgFillColor(nvg, nvgRGBA(8, 12, 26, 220))
    nvgFill(nvg)
    local fw = math.max(0, l.w * self._ratio)
    if fw > 1 then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, l.x, l.y, math.max(l.h, fw), l.h, r)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x + fw, l.y,
            nvgRGBA(185, 58, 145, 255), nvgRGBA(255, 118, 206, 255)))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x + 0.5, l.y + 0.5, l.w - 1, l.h - 1, r)
    nvgStrokeWidth(nvg, 1)
    nvgStrokeColor(nvg, nvgRGBA(255, 120, 205, 165))
    nvgStroke(nvg)
end

local function buildTabItems(s)
    local p1 = s.p1
    if curTab_ == 1 then
        local out = {}
        local sq = p1.suwanqing or { trust = 18 }
        local isVip = (sq.trust or 0) >= (Npcs.SUWANQING.vipTrust or 50)
        for _, it in ipairs(Items.BAR) do
            local price = Needs.GetBarPrice(s, it)
            out[#out + 1] = {
                kind = "bar",
                cfg = it,
                icon = it.icon,
                name = it.name,
                num = isVip and ("折¥" .. price) or ("¥" .. price),
                fx = Needs.FormatFx(it.fx),
                desc = it.desc .. "（买完自动摆上电脑桌边）",
                action = "点单 ¥" .. tostring(price),
                disabled = s.cash < price,
            }
        end
        return out
    elseif curTab_ == 2 then
        local out = {}
        for _, t in ipairs(Games.RECHARGE_TIERS or {}) do
            out[#out + 1] = {
                kind = "recharge",
                tierId = t.id,
                icon = "icons/cash.png",
                name = string.format("充%d送%d", t.cost, t.bonus),
                num = "得¥" .. t.total,
                fx = string.format("当前卡余 ¥%.1f · %s", p1.cardBalance or 0, t.tag),
                desc = string.format("付现金 ¥%d 为上网卡充值 ¥%d（含赠送 ¥%d）。%s", t.cost, t.total, t.bonus, t.desc),
                action = "现金充值 ¥" .. t.cost,
                disabled = s.cash < t.cost,
            }
        end
        local curSeat = Seats.Get(p1.seat)
        local nCost = math.floor(curSeat.night * (p1.regularBonus and 0.85 or 1.0))
        out[#out + 1] = {
            kind = "night",
            icon = "icons/nav_sleep.png",
            name = p1.nightPass and "包夜中" or "刷卡包夜",
            num = p1.nightPass and "生效" or ("卡¥" .. nCost),
            fx = curSeat.name .. " · 23:00-08:00 免时费",
            desc = "刷上网卡办一张通宵包夜（23点至明早8点不扣卡费，优先用卡余额）。",
            action = p1.nightPass and "已办包夜" or ("刷卡包夜 ¥" .. nCost),
            disabled = p1.nightPass or (p1.cardBalance or 0) < nCost,
        }
        return out
    elseif curTab_ == 3 then
        local out = {}
        for _, opt in ipairs(SleepCfg.OPTIONS) do
            local locked = (opt.id == "home" and not p1.hasHome) or (s.chapter < (opt.minCh or 0))
            local num = opt.id == "home" and (p1.hasHome and "已租" or "未租") or (opt.cost > 0 and ("¥" .. opt.cost) or "免费")
            out[#out + 1] = {
                kind = "sleep",
                key = opt.id,
                icon = opt.icon,
                name = opt.name,
                num = num,
                fx = "精力+" .. opt.enGain .. " · " .. opt.hours .. "小时",
                desc = opt.desc,
                action = locked and "暂未解锁" or "去休息",
                disabled = locked or (opt.cost > 0 and s.cash < opt.cost),
            }
        end
        return out
    else
        local sq = p1.suwanqing or { trust = 18, chattedDay = 0, giftedDay = 0, teaDay = 0 }
        local chatDone = (sq.chattedDay == s.day)
        local giftDone = (sq.giftedDay == s.day)
        local teaDone = (sq.teaDay == s.day)
        local teaLocked = (sq.trust or 0) < (Npcs.SUWANQING.teaTrust or 35)
        return {
            {
                kind = "sq_chat",
                icon = "portraits/npc_suwanqing.png",
                cover = true,
                name = "吧台斗嘴",
                num = chatDone and "已聊" or "+6情",
                fx = "好感+6 · 心情+5（每日1次）",
                desc = "趴在前台跟晚晴姐贫几句嘴，顺便问问今天网吧有没有稽查和趣事。",
                action = chatDone and "今天已聊过" or "和晚晴搭话",
                disabled = chatDone,
            },
            {
                kind = "sq_gift",
                icon = "icons/item_cola.png",
                name = "请喝甜水",
                num = giftDone and "已请" or "¥12",
                fx = "好感+12 · 心情+7（50好感解锁吧台9折）",
                desc = "点一杯热杨枝甘露塞给她。她嘴上嫌你乱花钱，心里比谁都受用。",
                action = giftDone and "今天已请过" or "请喝 ¥12",
                disabled = giftDone or s.cash < 12,
            },
            {
                kind = "sq_tea",
                icon = "icons/item_noodle_egg.png",
                name = "红枣热茶",
                num = teaLocked and "需35" or (teaDone and "已饮" or "免费"),
                fx = "精力+12 · 健康+3 · 心情+5",
                desc = "熟客专属隐藏福利：晚晴半夜悄悄泡好的红枣枸杞热茶，帮你续命暖胃。",
                action = teaLocked and "需好感35" or (teaDone and "今日已饮" or "喝免费热茶"),
                disabled = teaLocked or teaDone,
            },
        }
    end
end

function ReceptionModal.Build(getStateFn, actions)
    stateRef = getStateFn
    actionsRef = actions or {}

    refs.closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 24, height = 22, fontSize = 13, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            ReceptionModal.Close()
        end,
    }

    refs.trustLbl = UI.Label {
        text = "好感 18/100", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.neonPink,
        height = 15, whiteSpace = "nowrap",
    }
    refs.vipLbl = UI.Label {
        text = "50享9折", fontSize = 9, color = UITheme.C.cyan,
        height = 15, flexGrow = 1, flexShrink = 1, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.trustBar = TrustBar { width = "100%", height = 7 }
    refs.speechLbl = UI.Label {
        text = "", fontSize = 9.5, color = UITheme.C.text, width = "100%",
        whiteSpace = "normal",
    }

    -- 顶部苏晚晴大立绘舞台 (height = 148)：左侧146px全高铺满高清立绘，右侧透明渐变承接身份与气泡
    local heroStage = UI.Panel {
        width = "100%", height = 148, flexShrink = 0,
        paddingLeft = 144, paddingRight = 6, paddingVertical = 6, gap = 4,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell", accent = "magenta" },
            SuWanqingHeroBg {},
            UI.Row {
                width = "100%", height = 22, flexShrink = 0, alignItems = "center", gap = 4,
                children = {
                    UI.Label { text = "苏晚晴", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
                    UI.Label { text = "傲娇御姐", fontSize = 9.5, color = UITheme.C.neonPink, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" },
                    refs.closeBtn,
                },
            },
            UI.Row {
                width = "100%", height = 16, flexShrink = 0, alignItems = "center", gap = 4,
                children = { refs.trustLbl, refs.vipLbl },
            },
            refs.trustBar,
            UI.Panel {
                width = "100%", flexGrow = 1, flexShrink = 1, minHeight = 0,
                paddingHorizontal = 7, paddingVertical = 4, justifyContent = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "hud_panel" },
                    refs.speechLbl,
                },
            },
        },
    }

    local tabNames = { "水吧点餐", "充卡/包夜", "过夜休息", "聊晚晴" }
    local tabKids = {}
    for i = 1, 4 do
        local btn = UITheme.Button {
            text = tabNames[i], variant = "slate", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0,
            height = 26, fontSize = 10, paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                curTab_ = i
                curSel_ = 1
                ReceptionModal.Refresh()
            end,
        }
        refs.tabBtns[i] = btn
        tabKids[#tabKids + 1] = btn
    end
    local tabRow = UI.Row { width = "100%", height = 28, flexShrink = 0, paddingHorizontal = 3, gap = 3, alignItems = "center", children = tabKids }

    -- 3×3 大图商品格子 (3行×92 + 2×4 + 2 ≈ 286；单格 ~108×92，主图 78×78 占比 >61%，无任何内框！)
    local gridRows = {}
    for r = 1, 3 do
        local rowKids = {}
        for c = 1, 3 do
            local idx = (r - 1) * 3 + c
            local bg = UITheme.NineSlice { preset = "cell" }
            local art = CellArtWidget {
                position = "absolute", left = 2, right = 2, top = 1, height = 78,
            }
            local nameL = UI.Label {
                text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.text,
                height = 15, flexGrow = 1, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
            }
            local numL = UI.Label {
                text = "", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.gold,
                height = 15, whiteSpace = "nowrap",
            }
            local footer = UI.Row {
                position = "absolute", left = 2, right = 2, bottom = 2, height = 18,
                paddingHorizontal = 4, gap = 2, alignItems = "center",
                backgroundColor = { 8, 12, 24, 200 }, borderRadius = 2,
                children = { nameL, numL },
            }
            local cellPanel = UI.Panel {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 92,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { bg, art, footer },
                onClick = function()
                    if not refs.cells[idx]._empty then
                        Audio.Play("wb_click")
                        curSel_ = idx
                        ReceptionModal.Refresh()
                    end
                end,
            }
            refs.cells[idx] = { root = cellPanel, bg = bg, art = art, footer = footer, name = nameL, num = numL, _empty = false }
            rowKids[#rowKids + 1] = cellPanel
        end
        gridRows[#gridRows + 1] = UI.Row { width = "100%", height = 92, flexShrink = 0, paddingHorizontal = 2, gap = 4, children = rowKids }
    end
    local gridBox = UI.Column { width = "100%", height = 286, flexShrink = 0, gap = 4, children = gridRows }

    refs.detailTitle = UI.Label {
        text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold,
        height = 16, flexShrink = 1, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.detailFx = UI.Label {
        text = "", fontSize = 9.5, color = UITheme.C.cyan,
        height = 16, flexGrow = 1, flexShrink = 1, minWidth = 0, textAlign = "right", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.detailDesc = UI.Label {
        text = "", fontSize = 9.5, color = UITheme.C.textSub,
        width = "100%", height = 28, whiteSpace = "normal",
    }
    local detailBox = UI.Panel {
        width = "100%", height = 54, flexShrink = 0, paddingHorizontal = 8, paddingVertical = 4, gap = 2,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "hud_panel" },
            UI.Row { width = "100%", height = 16, alignItems = "center", gap = 4, children = { refs.detailTitle, refs.detailFx } },
            refs.detailDesc,
        },
    }

    refs.actionBtn = UITheme.Button {
        text = "确定", variant = "gold", width = "100%", height = 32, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or s.phase ~= 1 then return end
            local items = buildTabItems(s)
            local sel = items[curSel_]
            if not sel or sel.disabled then return end
            if sel.kind == "bar" and actionsRef.onBuyBar then
                ReceptionModal.Close()
                actionsRef.onBuyBar(sel.cfg)
                return
            elseif sel.kind == "recharge" and actionsRef.onRecharge then
                actionsRef.onRecharge(sel.tierId)
            elseif sel.kind == "seat" and actionsRef.onSetSeat then
                actionsRef.onSetSeat(sel.key)
            elseif sel.kind == "night" and actionsRef.onBuyNight then
                actionsRef.onBuyNight()
            elseif sel.kind == "sleep" and actionsRef.onSleep then
                actionsRef.onSleep(sel.key)
                ReceptionModal.Close()
                return
            elseif sel.kind == "sq_chat" and actionsRef.onOpenSqChat then
                actionsRef.onOpenSqChat()
                return
            elseif sel.kind == "sq_chat" and actionsRef.onInteractSq then
                actionsRef.onInteractSq("chat")
            elseif sel.kind == "sq_gift" and actionsRef.onInteractSq then
                actionsRef.onInteractSq("gift")
            elseif sel.kind == "sq_tea" and actionsRef.onInteractSq then
                actionsRef.onInteractSq("tea")
            end
            ReceptionModal.Refresh()
        end,
    }

    local card = UI.Panel {
        width = 354, padding = 8, gap = 5,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            heroStage,
            tabRow,
            gridBox,
            detailBox,
            UI.Row { width = "100%", height = 34, flexShrink = 0, alignItems = "center", children = { refs.actionBtn } },
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", top = 0, left = 0, right = 0, bottom = 0,
        zIndex = 55,
        backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        paddingHorizontal = 4, paddingVertical = 4,
        onClick = function()
            Audio.Play("wb_click")
            ReceptionModal.Close()
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function ReceptionModal.Open(tabIdx)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    curTab_ = math.max(1, math.min(4, math.floor(tabIdx or 1)))
    curSel_ = 1
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    ReceptionModal.Refresh()
end

function ReceptionModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
end

function ReceptionModal.IsOpen()
    return isOpen_
end

function ReceptionModal.Refresh()
    if not isOpen_ then return end
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end

    local sq = s.p1.suwanqing or { trust = 18 }
    local trust = math.floor(sq.trust or 18)
    local isVip = trust >= (Npcs.SUWANQING.vipTrust or 50)
    refs.trustLbl:SetText(string.format("好感 %d/100", trust))
    refs.vipLbl:SetText(isVip and "✓ 吧台9折" or "50解锁9折")
    refs.vipLbl:SetFontColor(isVip and UITheme.C.green or UITheme.C.cyan)
    refs.trustBar:SetRatio(trust / 100)
    refs.speechLbl:SetText(Npcs.GetSuWanqingDialogue(s))

    for i = 1, 4 do
        refs.tabBtns[i]:SetVariant((i == curTab_) and "cyan" or "slate")
    end

    local items = buildTabItems(s)
    if curSel_ > #items then curSel_ = math.max(1, #items) end
    if #items == 0 then curSel_ = 0 end

    for i = 1, MAX_CELLS do
        local it = items[i]
        local c = refs.cells[i]
        if it then
            c._empty = false
            c.root:SetVisible(true)
            c.bg:SetVisible(true)
            c.art:SetVisible(true)
            c.footer:SetVisible(true)
            local isSel = (i == curSel_)
            c.bg:SetPreset(isSel and "cell_sel" or "cell", nil, it.disabled and 0.62 or 1.0)
            c.art:SetArt(it.icon, it.disabled and 0.50 or 1.0, it.cover and "cover" or "contain")
            c.name:SetText(UITheme.Utf8Trunc(it.name or "", 5))
            c.name:SetFontColor(it.disabled and UITheme.C.textDim or UITheme.C.text)
            c.num:SetText(it.num or "")
            c.num:SetFontColor(it.disabled and UITheme.C.textDim or UITheme.C.gold)
        else
            -- 尾行透明占位对齐：保持 3 列固定宽度，严禁合并删格把前面拉成宽扁条！
            c._empty = true
            c.root:SetVisible(true)
            c.bg:SetVisible(false)
            c.art:SetVisible(false)
            c.footer:SetVisible(false)
        end
    end

    local sel = (curSel_ > 0) and items[curSel_] or nil
    if sel then
        refs.detailTitle:SetText(sel.name or "")
        refs.detailFx:SetText(sel.fx or "")
        refs.detailDesc:SetText(sel.desc or "")
        refs.actionBtn:SetLabel(sel.action or "确定")
        refs.actionBtn:SetVariant(sel.disabled and "slate" or "gold")
        refs.actionBtn:SetBtnDisabled(not not sel.disabled)
    end
end

return ReceptionModal
