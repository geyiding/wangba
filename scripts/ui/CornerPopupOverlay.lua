-- ============================================================================
-- CornerPopupOverlay: 电脑/手机右下角沉浸式角标弹窗（带优先级防撞队列 + 全局冷却）
--   * zIndex = 76，外层 pointerEvents = "box-none"，绝不阻塞主画面或挂机
--   * 同一时刻最多 1 张角标；不同来源通过 Enqueue 按优先级排队 + dedupeKey 去重
--   * 关闭/超时后强制 6 秒全局冷却，任意阻塞大弹窗打开期间暂停倒计时且不弹出新角标
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local CornerPopupOverlay = {}

local overlay_ = nil
local card_ = nil
local isOpen_ = false
local payload_ = nil
local timeLeft_ = 0
local duration_ = 22
local cooldown_ = 0
local queue_ = {}
local seqCounter_ = 0
local lastTimerPct_ = -1

CornerPopupOverlay.COOLDOWN_SEC = 6.0
CornerPopupOverlay.PRIORITY_BY_KIND = {
    sys     = 1,
    esports = 1,
    live    = 1,
    phone   = 2,
    sniper  = 2,
    shift   = 3,
    auction = 3,
    hint    = 4,
    staff   = 4,
    event   = 4,
    ad      = 4,
}

local refs = {
    tagPill = nil,
    tagLbl = nil,
    thumbWrap = nil,
    thumbImg = nil,
    titleLbl = nil,
    subLbl = nil,
    btnOpen = nil,
    btnClose = nil,
    timerFill = nil,
}

local KIND_STYLE = {
    ad = {
        defaultTag = "弹窗广告",
        defaultIcon = "Textures/ui_hd/alerts/alert_flash_deal.png",
        accent = "gold",
        tagBg = { 160, 108, 18, 235 },
        tagCol = UITheme.C.gold,
        openTxt = "打开",
        closeTxt = "关闭",
        openVar = "gold",
        fillCol = UITheme.C.gold,
    },
    sys = {
        defaultTag = "安全警报",
        defaultIcon = "Textures/ui_hd/alerts/alert_trojan_cpu.png",
        accent = "danger",
        tagBg = { 155, 36, 48, 235 },
        tagCol = UITheme.C.red,
        openTxt = "排查",
        closeTxt = "忽略",
        openVar = "danger",
        fillCol = UITheme.C.red,
    },
    phone = {
        defaultTag = "短信推送",
        defaultIcon = "Textures/ui_hd/phone_apps/app_qq.png",
        accent = "cyan",
        tagBg = { 24, 118, 128, 235 },
        tagCol = UITheme.C.cyan,
        openTxt = "查看",
        closeTxt = "关闭",
        openVar = "cyan",
        fillCol = UITheme.C.cyan,
    },
    live = {
        defaultTag = "实况突发",
        defaultIcon = "Textures/ui_hd/icons/cover_boost.png",
        accent = "gold",
        tagBg = { 112, 54, 168, 235 },
        tagCol = UITheme.C.gold,
        openTxt = "处理",
        closeTxt = "忽略",
        openVar = "gold",
        fillCol = UITheme.C.gold,
    },
    event = {
        defaultTag = "网吧动态",
        defaultIcon = "Textures/ui_hd/icons/notice.png",
        accent = "cyan",
        tagBg = { 26, 98, 152, 235 },
        tagCol = UITheme.C.cyan,
        openTxt = "看看",
        closeTxt = "算了",
        openVar = "cyan",
        fillCol = UITheme.C.cyan,
    },
    shift = {
        defaultTag = "吧台顶班 · 21:00起",
        defaultIcon = "Textures/ui_hd/icons/shift_badge.png",
        accent = "gold",
        tagBg = { 166, 96, 18, 235 },
        tagCol = UITheme.C.gold,
        openTxt = "去前台",
        closeTxt = "今晚不去",
        openVar = "gold",
        fillCol = UITheme.C.gold,
    },
    sniper = {
        defaultTag = "抢注风口 · 新游开服",
        defaultIcon = "Textures/ui_hd/phone_apps/app_sniper.png",
        accent = "cyan",
        tagBg = { 26, 108, 186, 235 },
        tagCol = UITheme.C.cyan,
        openTxt = "去抢注",
        closeTxt = "知道了",
        openVar = "cyan",
        fillCol = UITheme.C.cyan,
    },
    auction = {
        defaultTag = "拍卖行 · 版本异动",
        defaultIcon = "Textures/ui_hd/phone_apps/app_auction.png",
        accent = "gold",
        tagBg = { 142, 86, 24, 235 },
        tagCol = UITheme.C.gold,
        openTxt = "去盯盘",
        closeTxt = "略过",
        openVar = "gold",
        fillCol = UITheme.C.gold,
    },
    hint = {
        defaultTag = "经营提示",
        defaultIcon = "Textures/ui_hd/icons/nav_sheet/nav_0.png",
        accent = "cyan",
        tagBg = { 26, 98, 152, 235 },
        tagCol = UITheme.C.cyan,
        openTxt = "确定",
        closeTxt = "暂不",
        openVar = "cyan",
        fillCol = UITheme.C.cyan,
    },
    staff = {
        defaultTag = "员工汇报",
        defaultIcon = "Textures/ui_hd/portraits/npc_suwanqing.png",
        accent = "gold",
        tagBg = { 28, 92, 152, 240 },
        tagCol = UITheme.C.gold,
        openTxt = "执行",
        closeTxt = "暂不",
        openVar = "gold",
        fillCol = UITheme.C.cyan,
    },
    esports = {
        defaultTag = "电竞赛事 · 即将开打",
        defaultIcon = "Textures/ui_hd/phone_apps/app_esports.png",
        accent = "gold",
        tagBg = { 172, 114, 18, 240 },
        tagCol = UITheme.C.gold,
        openTxt = "前往参赛",
        closeTxt = "稍后",
        openVar = "gold",
        fillCol = UITheme.C.gold,
    },
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

function CornerPopupOverlay.Build()
    refs.tagLbl = UI.Label {
        text = "广告推荐 · 限时弹窗", fontSize = 9.5, fontWeight = "bold", color = UITheme.C.white,
        whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.tagPill = UI.Panel {
        flexGrow = 1, flexBasis = 0, minWidth = 0, height = 20, paddingHorizontal = 7,
        borderRadius = 4, backgroundColor = { 160, 108, 18, 235 },
        justifyContent = "center", alignItems = "flex-start",
        children = { refs.tagLbl },
    }
    local miniClose = UITheme.Button {
        text = "×", variant = "slate", width = 22, height = 20, fontSize = 12, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            CornerPopupOverlay.Dismiss(true)
        end,
    }

    refs.thumbImg = UITheme.HDImage { src = "Textures/ui_hd/icons/market.png", width = 38, height = 38 }
    refs.thumbWrap = UI.Panel {
        width = 40, height = 40, padding = 1, flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        justifyContent = "center", alignItems = "center",
        children = { refs.thumbImg },
    }

    refs.titleLbl = UI.Label {
        text = "热点提示", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.subLbl = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub,
        width = "100%", whiteSpace = "normal", lineHeight = 1.25, overflow = "hidden",
    }

    refs.btnOpen = UITheme.Button {
        text = "打开", variant = "gold", flexGrow = 1.38, flexBasis = 0, height = 30, fontSize = 11.5, fontWeight = "bold", paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            CornerPopupOverlay.OpenCurrent()
        end,
    }
    refs.btnClose = UITheme.Button {
        text = "关闭", variant = "slate", flexGrow = 0.62, flexBasis = 0, height = 30, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            CornerPopupOverlay.Dismiss(true)
        end,
    }

    refs.timerFill = UI.Panel {
        width = "100%", height = 3, borderRadius = 2, backgroundColor = UITheme.C.gold,
    }
    local timerTrack = UI.Panel {
        width = "100%", height = 3, borderRadius = 2, backgroundColor = { 24, 34, 58, 210 },
        children = { refs.timerFill },
    }

    refs.cardBg = UITheme.NineSlice { preset = "panel", accent = "gold" }
    card_ = UI.Panel {
        position = "absolute", right = 8, bottom = 78, width = 276,
        padding = 9, gap = 5, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            refs.cardBg,
            UI.Row { width = "100%", height = 20, gap = 5, alignItems = "center", children = { refs.tagPill, miniClose } },
            UI.Row {
                width = "100%", gap = 7, alignItems = "center",
                children = {
                    refs.thumbWrap,
                    UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2, children = { refs.titleLbl, refs.subLbl } },
                },
            },
            UI.Row { width = "100%", height = 30, gap = 6, children = { refs.btnOpen, refs.btnClose } },
            timerTrack,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 76, pointerEvents = "box-none", backgroundColor = UITheme.C.transparent,
        children = { card_ },
    }
    overlay_:SetVisible(false)
    return overlay_
end

local function presentPayload(payload)
    if not payload then return false end
    local ks = KIND_STYLE[payload.kind] or KIND_STYLE.ad
    payload_ = payload
    duration_ = math.max(6, tonumber(payload.duration) or 22)
    timeLeft_ = duration_
    isOpen_ = true
    lastTimerPct_ = 100

    if overlay_ then
        if card_ then
            card_:SetStyle({ bottom = tonumber(payload.bottomOffset) or 78 })
        end
        refs.tagPill:SetStyle({ backgroundColor = payload.tagBg or ks.tagBg })
        refs.tagLbl:SetText(payload.tag or ks.defaultTag)
        refs.titleLbl:SetText(payload.title or "突发动态")
        refs.titleLbl:SetFontColor(payload.titleCol or ks.tagCol)
        refs.subLbl:SetText(payload.sub or "")

        local iconSrc = (payload.icon and payload.icon ~= "") and payload.icon or ks.defaultIcon
        setVis(refs.thumbWrap, true)
        refs.thumbImg:SetSource(iconSrc)
        if refs.cardBg then
            refs.cardBg:SetPreset("panel", nil, 1.0, payload.accent or ks.accent)
        end

        refs.btnOpen:SetLabel(payload.openLabel or ks.openTxt)
        refs.btnOpen:SetVariant(payload.openVar or ks.openVar)
        refs.btnClose:SetLabel(payload.closeLabel or ks.closeTxt)
        refs.timerFill:SetStyle({ width = "100%", backgroundColor = payload.fillCol or ks.fillCol })

        overlay_:SetVisible(true)
        Audio.Play(payload.kind == "sys" and "wb_alert" or "wb_phone")
    end
    return true
end

local function normalizePayload(payload)
    local p = {}
    for k, v in pairs(payload) do p[k] = v end
    p.priority = tonumber(p.priority) or CornerPopupOverlay.PRIORITY_BY_KIND[p.kind] or 4
    p.dedupeKey = p.dedupeKey or ((p.kind or "ad") .. ":" .. (p.title or ""))
    seqCounter_ = seqCounter_ + 1
    p._seq = seqCounter_
    return p
end

local function insertQueueSorted(p)
    -- 同 dedupeKey 去重替换（不重复叠加同类角标）
    for i = #queue_, 1, -1 do
        if queue_[i].dedupeKey == p.dedupeKey then
            table.remove(queue_, i)
        end
    end
    local inserted = false
    for i = 1, #queue_ do
        local q = queue_[i]
        if p.priority < q.priority then
            table.insert(queue_, i, p)
            inserted = true
            break
        end
    end
    if not inserted then
        queue_[#queue_ + 1] = p
    end
    while #queue_ > 8 do
        table.remove(queue_)
    end
end

function CornerPopupOverlay.Enqueue(payload, isPausedNow)
    if not payload then return false end
    local p = normalizePayload(payload)
    if isPausedNow then
        insertQueueSorted(p)
        return true
    end
    -- 若当前正在展示同一 dedupeKey，直接原地刷新文本不重置队列顺序
    if isOpen_ and payload_ and payload_.dedupeKey == p.dedupeKey then
        return presentPayload(p)
    end
    if (not isOpen_) and cooldown_ <= 0 and #queue_ == 0 then
        return presentPayload(p)
    end
    insertQueueSorted(p)
    return true
end

function CornerPopupOverlay.Show(payload)
    if not payload then return false end
    local p = normalizePayload(payload)
    cooldown_ = 0
    return presentPayload(p)
end

function CornerPopupOverlay.ClearByKey(dedupeKey)
    if not dedupeKey then return end
    for i = #queue_, 1, -1 do
        if queue_[i].dedupeKey == dedupeKey then
            table.remove(queue_, i)
        end
    end
    if isOpen_ and payload_ and payload_.dedupeKey == dedupeKey then
        payload_ = nil
        isOpen_ = false
        timeLeft_ = 0
        cooldown_ = 0
        if overlay_ then overlay_:SetVisible(false) end
    end
end

function CornerPopupOverlay.ClearAll()
    queue_ = {}
    payload_ = nil
    isOpen_ = false
    timeLeft_ = 0
    cooldown_ = 0
    if overlay_ then overlay_:SetVisible(false) end
end

function CornerPopupOverlay.GetQueueSize()
    return #queue_
end

function CornerPopupOverlay.GetCurrentPayload()
    return payload_
end

function CornerPopupOverlay.GetCooldown()
    return cooldown_
end

function CornerPopupOverlay.Dismiss(runCallback)
    local p = payload_
    payload_ = nil
    isOpen_ = false
    timeLeft_ = 0
    cooldown_ = CornerPopupOverlay.COOLDOWN_SEC
    if overlay_ then overlay_:SetVisible(false) end
    if runCallback and p and p.onDismiss then
        p.onDismiss()
    end
end

function CornerPopupOverlay.OpenCurrent()
    local p = payload_
    payload_ = nil
    isOpen_ = false
    timeLeft_ = 0
    cooldown_ = CornerPopupOverlay.COOLDOWN_SEC
    if overlay_ then overlay_:SetVisible(false) end
    if p and p.onOpen then
        p.onOpen()
    end
end

function CornerPopupOverlay.IsOpen()
    return isOpen_
end

function CornerPopupOverlay.Update(dt, paused)
    local cdt = math.min(math.max(dt or 0, 0), 0.1)
    if paused then
        if overlay_ and isOpen_ then
            overlay_:SetVisible(false)
        end
        return
    end
    if overlay_ and isOpen_ then
        overlay_:SetVisible(true)
    end
    if not isOpen_ then
        if cooldown_ > 0 then
            cooldown_ = math.max(0, cooldown_ - cdt)
        end
        if cooldown_ <= 0 and #queue_ > 0 then
            local nextP = table.remove(queue_, 1)
            if nextP then
                presentPayload(nextP)
            end
        end
        return
    end
    timeLeft_ = timeLeft_ - cdt
    local pct = math.max(0, math.min(100, math.floor((timeLeft_ / math.max(1, duration_)) * 100 + 0.5)))
    if refs.timerFill and pct ~= lastTimerPct_ then
        lastTimerPct_ = pct
        refs.timerFill:SetStyle({ width = tostring(pct) .. "%" })
    end
    if timeLeft_ <= 0 then
        CornerPopupOverlay.Dismiss(true)
    end
end

return CornerPopupOverlay
