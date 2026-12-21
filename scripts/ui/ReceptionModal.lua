-- ============================================================================
-- ReceptionModal: 极速网吧前台美女「苏晚晴」一站式对接中心（严格对齐概念图与铁律4/8）
--   * 顶部：苏晚晴全高半身立绘直接融于切角暗金玻璃舞台（无缩略小方框/无裸几何边框）+ 动态台词气泡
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
local Girlfriend = require("phase1/Girlfriend")
local NightShift = require("phase1/NightShift")
local ModalNav = require("ui/ModalNav")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local ReceptionModal = {}

local MAX_CELLS = 9
local CELL_SIZE = 104
local CELL_GAP = 6

local RECEPTION_ART = {
    -- 水吧点餐（8项）
    bar_noodle     = "Textures/ui_hd/reception/rcp_bar_noodle.png",
    bar_noodle_egg = "Textures/ui_hd/reception/rcp_bar_noodle_egg.png",
    bar_rice       = "Textures/ui_hd/reception/rcp_bar_rice.png",
    bar_pork       = "Textures/ui_hd/reception/rcp_bar_pork.png",
    bar_redbull    = "Textures/ui_hd/reception/rcp_bar_redbull.png",
    bar_cola       = "Textures/ui_hd/reception/rcp_bar_cola.png",
    bar_water      = "Textures/ui_hd/reception/rcp_bar_water.png",
    bar_feast      = "Textures/ui_hd/reception/rcp_bar_feast.png",
    -- 充卡 / 包夜（5项）
    r20            = "Textures/ui_hd/reception/rcp_recharge_20.png",
    r50            = "Textures/ui_hd/reception/rcp_recharge_50.png",
    r100           = "Textures/ui_hd/reception/rcp_recharge_100.png",
    r200           = "Textures/ui_hd/reception/rcp_recharge_200.png",
    night          = "Textures/ui_hd/reception/rcp_night_pass.png",
    -- 晚间休息（4项）
    seat           = "Textures/ui_hd/reception/rcp_sleep_seat.png",
    hostel         = "Textures/ui_hd/reception/rcp_sleep_hostel.png",
    hotel          = "Textures/ui_hd/reception/rcp_sleep_hotel.png",
    home           = "Textures/ui_hd/reception/rcp_sleep_home.png",
    lily           = "Textures/ui_hd/lily/selfie_08.jpg",
    home_lily      = "Textures/ui_hd/lily/cg_sleep.jpg",
    -- 晚晴 / 顶班（8项）
    sq_chat        = "Textures/ui_hd/reception/rcp_sq_chat.png",
    sq_gift        = "Textures/ui_hd/reception/rcp_sq_gift.png",
    sq_tea         = "Textures/ui_hd/reception/rcp_sq_tea.png",
    sq_shelf       = "Textures/ui_hd/reception/rcp_sq_shelf.png",
    sq_pos         = "Textures/ui_hd/reception/rcp_sq_pos.png",
    sq_supper      = "Textures/ui_hd/reception/rcp_sq_supper.png",
    night_shift    = "Textures/ui_hd/reception/rcp_night_shift.png",
    daily_lucky    = "Textures/ui_hd/reception/rcp_daily_lucky.png",
}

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
    nvgSave(nvg)
    local imgSize = math.max(54, h - 4)
    UITheme.DrawImageFit(nvg, "Textures/ui_hd/portraits/npc_suwanqing.png", x + 2, y + 2, imgSize, imgSize, 1.0, "contain")
    nvgRestore(nvg)
end

-- 1:1 满框圆角方格渲染器（不透明插画 edge-to-edge 铺满边框 + 选中金框发光 / 置灰压暗强区分）
local CellArtWidget = UI.Widget:Extend("ReceptionCellArt")
function CellArtWidget:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = ""
    self._selected = false
    self._disabled = false
end
function CellArtWidget:SetCell(src, selected, disabled)
    self._src = UITheme.ResolvePath(src or "")
    self._selected = not not selected
    self._disabled = not not disabled
end
function CellArtWidget:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    UITheme.DrawSquareCellArt(nvg, self._src, l.x, l.y, l.w, l.h, self._selected, self._disabled)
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
    UITheme.DrawTrustBar(nvg, l.x, l.y, l.w, l.h, self._ratio)
end

local function buildTabItems(s)
    local p1 = s.p1
    if curTab_ == 1 then
        local out = {}
        local sq = p1.suwanqing or { trust = 18 }
        local isVip = (sq.trust or 0) >= (Npcs.SUWANQING.vipTrust or 50)
        for _, it in ipairs(Items.BAR) do
            local price = Needs.GetBarPrice(s, it)
            local fxTxt = Needs.FormatFx(it.fx)
            local numTxt = isVip and ("折¥" .. price) or ("¥" .. price)
            local actTxt = "点单 ¥" .. tostring(price)
            local dis = s.cash < price
            if it.id == "bar_redbull" then
                local rem, cap = Needs.GetRedbullRemaining(s)
                fxTxt = fxTxt .. string.format(" · 今日余%d/%d", rem, cap)
                if rem <= 0 then
                    numTxt = "已限购"
                    actTxt = string.format("今日已上限(%d/%d)", cap, cap)
                    dis = true
                end
            end
            out[#out + 1] = {
                kind = "bar",
                cfg = it,
                icon = RECEPTION_ART[it.id] or it.icon,
                name = it.name,
                num = numTxt,
                fx = fxTxt,
                desc = it.desc .. "（买完自动摆上电脑桌边）",
                action = actTxt,
                disabled = dis,
            }
        end
        return out
    elseif curTab_ == 2 then
        local out = {}
        local tierFallback = { RECEPTION_ART.r20, RECEPTION_ART.r50, RECEPTION_ART.r100, RECEPTION_ART.r200 }
        for ti, t in ipairs(Games.RECHARGE_TIERS or {}) do
            out[#out + 1] = {
                kind = "recharge",
                tierId = t.id,
                icon = RECEPTION_ART[t.id] or tierFallback[ti] or RECEPTION_ART.r20,
                name = string.format("充%d送%d", t.cost, t.bonus),
                num = "得¥" .. t.total,
                fx = string.format("当前卡余 ¥%.1f · %s", p1.cardBalance or 0, t.tag),
                desc = string.format("付现金 ¥%d 为上网卡充值 ¥%d（含赠送 ¥%d）。%s", t.cost, t.total, t.bonus, t.desc),
                action = "现金充值 ¥" .. t.cost,
                disabled = s.cash < t.cost,
            }
        end
        local curSeat = Seats.Get(p1.seat)
        local nCost = Needs.GetNightCost(s, curSeat)
        local canNight = (p1.cardBalance or 0) >= nCost or (s.cash or 0) >= nCost
        out[#out + 1] = {
            kind = "night",
            icon = RECEPTION_ART.night,
            name = p1.nightPass and "包夜中" or "办理包夜",
            num = p1.nightPass and "生效" or ("¥" .. nCost),
            fx = curSeat.name .. " · 23:00-08:00 免时费",
            desc = "23:00-08:00 卡/现通用",
            action = p1.nightPass and "已办包夜" or ("包夜 ¥" .. nCost),
            disabled = p1.nightPass or (not canNight),
        }
        return out
    elseif curTab_ == 3 then
        local out = {}
        local gf = Girlfriend.Ensure(s)
        local dating = (gf ~= nil and not gf.brokenUp)
        for _, opt in ipairs(SleepCfg.OPTIONS) do
            if opt.id == "lily" then
                if dating and not p1.hasHome then
                    local okL, lockTagL, lockHintL = Girlfriend.CanSleepTogether(s)
                    local cost = opt.cost or 0
                    out[#out + 1] = {
                        kind = "sleep",
                        key = opt.id,
                        icon = RECEPTION_ART.lily or opt.icon,
                        cover = true,
                        name = opt.name,
                        num = okL and (cost > 0 and ("¥" .. cost) or "免费") or (lockTagL or "未解锁"),
                        fx = "回满·" .. (opt.hours or 10) .. "h陪伴·情+3",
                        desc = (not okL and lockHintL) and (lockHintL .. "。" .. opt.desc) or opt.desc,
                        action = (not okL) and (lockTagL or "暂未解锁") or "去找她",
                        disabled = (not okL) or (cost > 0 and s.cash < cost),
                    }
                end
            elseif opt.id == "home" and p1.hasHome and dating then
                out[#out + 1] = {
                    kind = "sleep",
                    key = opt.id,
                    icon = RECEPTION_ART.home_lily or RECEPTION_ART.home or opt.icon,
                    cover = true,
                    name = "回单间休息",
                    num = "免费",
                    fx = "回满·7h·心+18·情+2",
                    desc = "免费回出租屋和莉莉休息，解锁甜蜜过场。",
                    action = "去休息",
                    disabled = false,
                }
            else
                local locked = (opt.id == "home" and not p1.hasHome) or (s.chapter < (opt.minCh or 0))
                local num = opt.id == "home" and (p1.hasHome and "已租" or "未租") or (opt.cost > 0 and ("¥" .. opt.cost) or "免费")
                out[#out + 1] = {
                    kind = "sleep",
                    key = opt.id,
                    icon = RECEPTION_ART[opt.id] or opt.icon,
                    name = opt.name,
                    num = num,
                    fx = "精力回满(100) · " .. opt.hours .. "小时",
                    desc = opt.desc,
                    action = locked and "暂未解锁" or "去休息",
                    disabled = locked or (opt.cost > 0 and s.cash < opt.cost),
                }
            end
        end
        return out
    else
        local sq = p1.suwanqing or { trust = 18, chattedDay = 0, giftedDay = 0, teaDay = 0, shelfDay = 0, posDay = 0, supperDay = 0 }
        local chatDone = (sq.chattedDay == s.day)
        local giftDone = (sq.giftedDay == s.day)
        local teaDone = (sq.teaDay == s.day)
        local teaLocked = (sq.trust or 0) < (Npcs.SUWANQING.teaTrust or 35)
        local shelfDone = (sq.shelfDay == s.day)
        local posDone = (sq.posDay == s.day)
        local supperDone = (sq.supperDay == s.day)
        local okShift, shiftReason = NightShift.CanStart(s)
        local estPay = NightShift.PreviewPay(s)
        return {
            {
                kind = "sq_chat",
                icon = RECEPTION_ART.sq_chat,
                cover = true,
                name = "吧台斗嘴",
                num = chatDone and "已聊" or "+6情",
                fx = "好感+6 · 心情+5（35茶/50打折/65赠卡/75留任）",
                desc = "跟晚晴唠嗑打听门道（每日1次）",
                action = chatDone and "今天已聊" or "去搭话",
                disabled = chatDone,
            },
            {
                kind = "sq_gift",
                icon = RECEPTION_ART.sq_gift,
                name = "请喝奶茶",
                num = giftDone and "已请" or "¥12",
                fx = "好感+12 · 心情+7（每日1次）",
                desc = "带热杨枝甘露给站吧台的她",
                action = giftDone and "今天已请" or "请喝 ¥12",
                disabled = giftDone or s.cash < 12,
            },
            {
                kind = "sq_tea",
                icon = RECEPTION_ART.sq_tea,
                name = "红枣热茶",
                num = teaLocked and "需35" or (teaDone and "已饮" or "免费"),
                fx = "精力+12 · 健康+3 · 心情+5",
                desc = "晚晴留的熟客热茶，回精暖胃",
                action = teaLocked and "需好感35" or (teaDone and "今日已饮" or "喝热茶"),
                disabled = teaLocked or teaDone,
            },
            {
                kind = "sq_shelf",
                icon = RECEPTION_ART.sq_shelf,
                name = "帮理货架",
                num = shelfDone and "已理" or "+¥18",
                fx = "工钱+¥18 · 好感+7 · 耗15分/精力8",
                desc = "趁人少理齐饮料泡面赚零花（每日1次）",
                action = shelfDone and "今日已理" or "搭手理货",
                disabled = shelfDone or ((p1.st and p1.st.en) or 0) < 10,
            },
            {
                kind = "sq_pos",
                icon = RECEPTION_ART.sq_pos,
                name = "修收银机",
                num = posDone and "已修" or "+¥25",
                fx = "谢礼+¥25+ · 好感+8 · 耗15分/精力6",
                desc = "检修扫码枪和卡顿收银台（每日1次）",
                action = posDone and "今日已修" or "上手检修",
                disabled = posDone,
            },
            {
                kind = "sq_supper",
                icon = RECEPTION_ART.sq_supper,
                name = "捎热宵夜",
                num = supperDone and "已吃" or "¥28",
                fx = "饱腹+18 · 好感+14 · 心情+10",
                desc = "深夜拼热烤串猪脚饭分她一半",
                action = supperDone and "今日已吃" or "拼宵夜 ¥28",
                disabled = supperDone or s.cash < 28,
            },
            {
                kind = "night_shift",
                icon = RECEPTION_ART.night_shift,
                name = "顶夜班网管",
                num = okShift and ("¥" .. estPay .. "+") or "未开档",
                fx = okShift and string.format("21:00-03:00 · 底薪¥%d+行使特权", estPay) or (shiftReason or "条件未足"),
                desc = okShift
                    and "奇葩事件/行网管特权/免包夜+高薪"
                    or string.format("21:00-03:00开放（%s）", shiftReason or "好感未满"),
                action = okShift and ("顶夜班 ¥" .. estPay) or (shiftReason or "未满足"),
                disabled = not okShift,
            },
            {
                kind = "daily_lucky",
                icon = RECEPTION_ART.daily_lucky,
                name = "锦鲤幸运签",
                num = "08:30",
                fx = "赢1%网吧干股+全天强Buff",
                desc = "领明日3位幸运号 · 顺手刮早报",
                action = "进入摇号",
                disabled = false,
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

    -- 顶部苏晚晴大立绘舞台 (height = 144)：左侧无框直接展示高清透明立绘，右侧直接承接身份与气泡
    local heroStage = UI.Panel {
        width = "100%", height = 144, flexShrink = 0,
        paddingLeft = 144, paddingRight = 6, paddingVertical = 4, gap = 4,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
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
                paddingHorizontal = 2, paddingVertical = 4, justifyContent = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    refs.speechLbl,
                },
            },
        },
    }

    local tabNames = { "水吧点餐", "充卡/包夜", "晚间休息", "晚晴/顶班" }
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

    -- 3×3 严格 1:1 正方形满铺格子 (3行×104 + 2×6 = 324；单格只放满铺 1:1 插画，0行文字，详情在下方展示)
    local gridRows = {}
    for r = 1, 3 do
        local rowKids = {}
        for c = 1, 3 do
            local idx = (r - 1) * 3 + c
            local art = CellArtWidget {
                position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
            }
            local cellPanel = UI.Panel {
                width = CELL_SIZE, height = CELL_SIZE, flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { art },
                onClick = function()
                    if not refs.cells[idx]._empty then
                        Audio.Play("wb_click")
                        curSel_ = idx
                        ReceptionModal.Refresh()
                    end
                end,
            }
            refs.cells[idx] = { root = cellPanel, art = art, _empty = false }
            rowKids[#rowKids + 1] = cellPanel
        end
        gridRows[#gridRows + 1] = UI.Row {
            width = "100%", height = CELL_SIZE, flexShrink = 0, justifyContent = "center", gap = CELL_GAP, children = rowKids,
        }
    end
    local gridBox = UI.Column { width = "100%", height = CELL_SIZE * 3 + CELL_GAP * 2, flexShrink = 0, gap = CELL_GAP, children = gridRows }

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
        width = "100%", minHeight = 28, whiteSpace = "normal",
    }
    local detailBox = UI.Panel {
        width = "100%", height = 54, flexShrink = 0, paddingHorizontal = 4, paddingVertical = 3, gap = 3,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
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
            elseif sel.kind == "sq_shelf" and actionsRef.onInteractSq then
                actionsRef.onInteractSq("shelf")
            elseif sel.kind == "sq_pos" and actionsRef.onInteractSq then
                actionsRef.onInteractSq("pos")
            elseif sel.kind == "sq_supper" and actionsRef.onInteractSq then
                actionsRef.onInteractSq("supper")
            elseif sel.kind == "night_shift" then
                ModalNav.Navigate(function() ReceptionModal.Close() end,
                    function() ReceptionModal.Open(curTab_, curSel_) end,
                    function()
                        if actionsRef.onOpenNightShift then
                            actionsRef.onOpenNightShift()
                        end
                    end, "reception")
                return
            elseif sel.kind == "daily_lucky" then
                ModalNav.Navigate(function() ReceptionModal.Close() end,
                    function() ReceptionModal.Open(curTab_, curSel_) end,
                    function()
                        if actionsRef.onOpenDailyLucky then
                            actionsRef.onOpenDailyLucky()
                        end
                    end, "reception")
                return
            end
            ReceptionModal.Refresh()
        end,
    }

    local card = UI.Panel {
        width = 350, padding = 8, gap = 5,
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
        zIndex = 60,
        backgroundColor = UITheme.C.backdropDeep,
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

function ReceptionModal.Open(tabIdx, selIdx)
    local s = stateRef and stateRef()
    if not s or s.phase ~= 1 then return end
    curTab_ = math.max(1, math.min(4, math.floor(tabIdx or 1)))
    curSel_ = selIdx and math.max(1, math.floor(selIdx)) or 1
    isOpen_ = true
    if overlay_ then overlay_:SetVisible(true) end
    ReceptionModal.Refresh()
end

function ReceptionModal.OpenNightShiftEntry()
    ReceptionModal.Open(4, 7)
end

function ReceptionModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
    ModalNav.Clear()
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
    local isRetain = trust >= (Npcs.SUWANQING.retainTrust or 75)
    local isRech = trust >= (Npcs.SUWANQING.rechargeBonusTrust or 65)
    local isVip = trust >= (Npcs.SUWANQING.vipTrust or 50)
    local isTea = trust >= (Npcs.SUWANQING.teaTrust or 35)
    refs.trustLbl:SetText(string.format("好感 %d/100", trust))
    if isRetain then
        refs.vipLbl:SetText("✓ 二阶留任")
        refs.vipLbl:SetFontColor(UITheme.C.gold)
    elseif isRech then
        refs.vipLbl:SetText("✓ 充卡+15%")
        refs.vipLbl:SetFontColor(UITheme.C.green)
    elseif isVip then
        refs.vipLbl:SetText("✓ 吧台9折")
        refs.vipLbl:SetFontColor(UITheme.C.green)
    elseif isTea then
        refs.vipLbl:SetText("50打折·75留任")
        refs.vipLbl:SetFontColor(UITheme.C.cyan)
    else
        refs.vipLbl:SetText("35茶 · 75留任")
        refs.vipLbl:SetFontColor(UITheme.C.cyan)
    end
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
            c.art:SetVisible(true)
            local isSel = (i == curSel_)
            c.art:SetCell(it.icon, isSel, it.disabled)
        else
            -- 尾行透明占位对齐：保持 3 列固定正方形宽度，严禁合并删格把前面拉成宽扁条！
            c._empty = true
            c.root:SetVisible(true)
            c.art:SetVisible(false)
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
