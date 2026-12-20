-- ============================================================================
-- InteractiveAlertModal: 大图优先、超精简文字、强边界分离的多步交互弹窗
--   * zIndex = 69，使用深分离遮罩 backdropDeep + 高亮粗框 panel
--   * 保持全部对外接口：Build / Open / Close / IsOpen / GetStep / AdvanceStep2 / ResolveAction / Refresh
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Browser = require("phase1/Browser")
local Audio = require("core/AudioService")

local InteractiveAlertModal = {}

local stateRef = nil
local callbacksRef = {}
local overlay_ = nil
local isOpen_ = false
local currentAlert_ = nil
local step_ = 1 -- 1 | 2 | "result"
local selectedProcId_ = "rogue"
local resultData_ = nil

local refs = {
    cardFrame = nil,
    titleLbl = nil,
    -- scam_ad
    scamBox = nil,
    scamHero = nil,
    scamBadgePill = nil,
    scamBadgeLbl = nil,
    scamHeadline = nil,
    scamCluePill = nil,
    scamClueLbl = nil,
    scamBtnLeft = nil,
    scamBtnRight = nil,
    -- taskmgr
    procBox = nil,
    procHero = nil,
    procCpuBadge = nil,
    procRows = {},
    procKillBtn = nil,
    -- flash_deal
    dealBox = nil,
    dealHero = nil,
    dealBtnMeal = nil,
    dealBtnCard = nil,
    dealMealBg = nil,
    dealCardBg = nil,
    -- phone_push
    smsBox = nil,
    smsHero = nil,
    smsBadgePill = nil,
    smsBadgeLbl = nil,
    smsHeadline = nil,
    smsCluePill = nil,
    smsClueLbl = nil,
    smsBtnLeft = nil,
    smsBtnRight = nil,
    -- shared result
    resultBox = nil,
    resStamp = nil,
    resTitleLbl = nil,
    resFxLbl = nil,
    resDetailLbl = nil,
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

local function finishWithResult(res)
    resultData_ = res or {
        ok = true,
        badge = "已完成",
        title = "已处理",
        detail = "弹窗已关闭",
        fxText = "无变动",
    }
    step_ = "result"
    if callbacksRef.onAction then callbacksRef.onAction() end
    InteractiveAlertModal.Refresh()
end

local function shortUrlTag(raw)
    if type(raw) ~= "string" or raw == "" then return "网址 vip-gold888.xyz" end
    local clean = raw:gsub("^https?://", ""):gsub("/.*$", "")
    return "网址 " .. UITheme.Utf8Trunc(clean, 24)
end

function InteractiveAlertModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    callbacksRef = callbacks or {}
    if cache and cache.GetResource then
        for _, p in ipairs({
            "Textures/ui_hd/alerts/alert_scam_box.png",
            "Textures/ui_hd/alerts/alert_scam_gold.png",
            "Textures/ui_hd/alerts/alert_trojan_cpu.png",
            "Textures/ui_hd/alerts/alert_flash_deal.png",
        }) do
            pcall(function() cache:GetResource("Texture2D", p) end)
        end
    end

    refs.titleLbl = UI.Label {
        text = "弹窗提示", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 30, height = 30, fontSize = 15, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            InteractiveAlertModal.Close()
        end,
    }

    -- -----------------------------------------------------------------------
    -- 1. 高仿欺骗 / 外设清仓广告弹窗 (大图占一半 + 1句标题 + 1条假网址胶囊 + 2个超大按钮)
    -- -----------------------------------------------------------------------
    refs.scamHero = UITheme.HeroBanner {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        src = "Textures/ui_hd/alerts/alert_scam_box.png", radius = 12, scrim = true,
    }
    refs.scamBadgeLbl = UI.Label {
        text = "限时清仓", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
    }
    refs.scamBadgePill = UI.Panel {
        alignSelf = "flex-start", height = 22, paddingHorizontal = 9, borderRadius = 11,
        backgroundColor = { 186, 48, 52, 238 }, justifyContent = "center", alignItems = "center",
        children = { refs.scamBadgeLbl },
    }
    refs.scamHeadline = UI.Label {
        text = "¥1 抢显卡清仓箱？", fontSize = 17.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
        textStroke = { color = { 8, 6, 4, 240 }, width = 2 },
    }
    local scamBannerWrap = UI.Panel {
        width = "100%", height = 166, padding = 10,
        flexDirection = "column", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.scamHero, refs.scamBadgePill, refs.scamHeadline },
    }

    refs.scamClueLbl = UI.Label {
        text = "假链接 ta0ba0-box99.top", fontSize = 12, color = { 255, 226, 226, 255 },
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.scamCluePill = UI.Panel {
        width = "100%", height = 30, paddingHorizontal = 10, borderRadius = 15,
        backgroundColor = { 116, 28, 34, 235 }, borderWidth = 1, borderColor = { 246, 110, 114, 215 },
        justifyContent = "center", alignItems = "center",
        children = { refs.scamClueLbl },
    }
    refs.scamBtnLeft = UITheme.Button {
        text = "拆开", variant = "gold", flexGrow = 1, flexBasis = 0, height = 48, fontSize = 16.5, fontWeight = "bold",
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            if step_ == 1 then
                Audio.Play("wb_click")
                step_ = 2
                InteractiveAlertModal.Refresh()
            else
                local res = Browser.ResolveDeskAlert(s, currentAlert_, "pay")
                finishWithResult(res)
            end
        end,
    }
    refs.scamBtnRight = UITheme.Button {
        text = "举报", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 48, fontSize = 16.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            local res = Browser.ResolveDeskAlert(s, currentAlert_, "block")
            finishWithResult(res)
        end,
    }
    refs.scamBox = UI.Column {
        width = "100%", gap = 10,
        children = {
            scamBannerWrap,
            refs.scamCluePill,
            UI.Row { width = "100%", gap = 10, children = { refs.scamBtnLeft, refs.scamBtnRight } },
        },
    }

    -- -----------------------------------------------------------------------
    -- 2. 任务管理器 (过热异常插件横幅 + 4行干净进程条 + 强杀/忽略大按钮)
    -- -----------------------------------------------------------------------
    refs.procHero = UITheme.HeroBanner {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        src = "Textures/ui_hd/alerts/alert_trojan_cpu.png", radius = 12, scrim = true,
    }
    refs.procCpuBadge = UI.Label {
        text = "CPU 96%", fontSize = 12, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
    }
    local procHeroWrap = UI.Panel {
        width = "100%", height = 112, padding = 10,
        flexDirection = "column", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.procHero,
            UI.Row {
                width = "100%", justifyContent = "space-between", alignItems = "center",
                children = {
                    UI.Panel {
                        height = 22, paddingHorizontal = 9, borderRadius = 11,
                        backgroundColor = { 166, 36, 44, 240 }, justifyContent = "center",
                        children = { refs.procCpuBadge },
                    },
                    UI.Label { text = "点选可疑进程", fontSize = 11, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                },
            },
            UI.Label {
                text = "后台疑似挖矿插件", fontSize = 16.5, fontWeight = "bold", color = UITheme.C.gold,
                width = "100%", whiteSpace = "nowrap", overflow = "hidden",
                textStroke = { color = { 8, 6, 4, 240 }, width = 2 },
            },
        },
    }

    local procNodes = { procHeroWrap }
    for i = 1, 4 do
        local bg = UITheme.NineSlice { preset = "cell" }
        local dot = UI.Panel {
            width = 9, height = 9, borderRadius = 5, flexShrink = 0,
            backgroundColor = UITheme.C.green,
        }
        local nameL = UI.Label {
            text = "", fontSize = 12.5, fontWeight = "bold", color = UITheme.C.text,
            flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
        }
        local signL = UI.Label {
            text = "正版", fontSize = 11, color = UITheme.C.green, whiteSpace = "nowrap", flexShrink = 0,
        }
        local cpuL = UI.Label {
            text = "0%", fontSize = 13, fontWeight = "bold", color = UITheme.C.cyan,
            width = 46, textAlign = "right", whiteSpace = "nowrap", flexShrink = 0,
        }
        local rowP = UI.Panel {
            width = "100%", height = 38, paddingHorizontal = 10, gap = 7,
            flexDirection = "row", alignItems = "center", flexShrink = 0,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { bg, dot, nameL, signL, cpuL },
            onClick = function()
                local pr = currentAlert_ and currentAlert_.procs and currentAlert_.procs[i]
                if not pr then return end
                Audio.Play("wb_click")
                selectedProcId_ = pr.id
                InteractiveAlertModal.Refresh()
            end,
        }
        refs.procRows[i] = { panel = rowP, bg = bg, dot = dot, nameL = nameL, signL = signL, cpuL = cpuL }
        procNodes[#procNodes + 1] = rowP
    end
    refs.procKillBtn = UITheme.Button {
        text = "强杀", variant = "danger", flexGrow = 1, flexBasis = 0, height = 46, fontSize = 16, fontWeight = "bold",
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ or not selectedProcId_ then return end
            local res = Browser.ResolveDeskAlert(s, currentAlert_, selectedProcId_)
            finishWithResult(res)
        end,
    }
    local procIgnoreBtn = UITheme.Button {
        text = "忽略", variant = "slate", flexGrow = 1, flexBasis = 0, height = 46, fontSize = 16,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            local res = Browser.ResolveDeskAlert(s, currentAlert_, "ignore")
            finishWithResult(res)
        end,
    }
    procNodes[#procNodes + 1] = UI.Row { width = "100%", gap = 10, children = { refs.procKillBtn, procIgnoreBtn } }
    refs.procBox = UI.Column { width = "100%", gap = 7, children = procNodes }

    -- -----------------------------------------------------------------------
    -- 3. 吧台限时福利 (热卤面+金卡大图横幅 + 两张可直点大图标卡 + 跳过)
    -- -----------------------------------------------------------------------
    refs.dealHero = UITheme.HeroBanner {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        src = "Textures/ui_hd/alerts/alert_flash_deal.png", radius = 12, scrim = true,
    }
    local dealHeroWrap = UI.Panel {
        width = "100%", height = 138, padding = 10,
        flexDirection = "column", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.dealHero,
            UI.Panel {
                alignSelf = "flex-start", height = 22, paddingHorizontal = 9, borderRadius = 11,
                backgroundColor = { 176, 124, 24, 238 }, justifyContent = "center",
                children = { UI.Label { text = "吧台拼单", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" } },
            },
            UI.Label {
                text = "半价补给二选一", fontSize = 16.5, fontWeight = "bold", color = UITheme.C.gold,
                width = "100%", whiteSpace = "nowrap", overflow = "hidden",
                textStroke = { color = { 8, 6, 4, 240 }, width = 2 },
            },
        },
    }
    refs.dealMealBg = UITheme.NineSlice { preset = "cell_sel" }
    refs.dealBtnMeal = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 98, padding = 8, gap = 3,
        flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.dealMealBg,
            UITheme.HDImage { src = "Textures/ui_hd/icons/item_noodle_egg.png", width = 46, height = 46 },
            UI.Label { text = "¥6 热卤面", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
            UI.Label { text = "饱+34 精+6", fontSize = 11, color = UITheme.C.green, whiteSpace = "nowrap" },
        },
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            finishWithResult(Browser.ResolveDeskAlert(s, currentAlert_, "meal"))
        end,
    }
    refs.dealCardBg = UITheme.NineSlice { preset = "cell_sel" }
    refs.dealBtnCard = UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 98, padding = 8, gap = 3,
        flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            refs.dealCardBg,
            UITheme.HDImage { src = "Textures/ui_hd/icons/cash.png", width = 46, height = 46 },
            UI.Label { text = "¥15 得 ¥25", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
            UI.Label { text = "网费卡补贴", fontSize = 11, color = UITheme.C.cyan, whiteSpace = "nowrap" },
        },
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            finishWithResult(Browser.ResolveDeskAlert(s, currentAlert_, "card"))
        end,
    }
    refs.dealBox = UI.Column {
        width = "100%", gap = 9,
        children = {
            dealHeroWrap,
            UI.Row { width = "100%", gap = 8, children = { refs.dealBtnMeal, refs.dealBtnCard } },
            UITheme.Button {
                text = "跳过", variant = "slate", width = "52%", alignSelf = "center", height = 38, fontSize = 14,
                onClick = function()
                    local s = stateRef and stateRef()
                    if not s or not currentAlert_ then return end
                    finishWithResult(Browser.ResolveDeskAlert(s, currentAlert_, "skip"))
                end,
            },
        },
    }

    -- -----------------------------------------------------------------------
    -- 4. 手机推送短信 (大图立绘/钓饵横幅 + 1行来源线索 + 2个超大按钮)
    -- -----------------------------------------------------------------------
    refs.smsHero = UITheme.HeroBanner {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        src = "Textures/ui_hd/portraits/npc_suwanqing.png", radius = 12, scrim = true,
    }
    refs.smsBadgeLbl = UI.Label {
        text = "官方补贴", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap",
    }
    refs.smsBadgePill = UI.Panel {
        alignSelf = "flex-start", height = 22, paddingHorizontal = 9, borderRadius = 11,
        backgroundColor = { 32, 136, 92, 238 }, justifyContent = "center", alignItems = "center",
        children = { refs.smsBadgeLbl },
    }
    refs.smsHeadline = UI.Label {
        text = "会员现金补贴 ¥18", fontSize = 17, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
        textStroke = { color = { 8, 6, 4, 240 }, width = 2 },
    }
    local smsBannerWrap = UI.Panel {
        width = "100%", height = 152, padding = 10,
        flexDirection = "column", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { refs.smsHero, refs.smsBadgePill, refs.smsHeadline },
    }
    refs.smsClueLbl = UI.Label {
        text = "发件人：极速网吧官方号", fontSize = 12, color = UITheme.C.text,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.smsCluePill = UI.Panel {
        width = "100%", height = 30, paddingHorizontal = 10, borderRadius = 15,
        backgroundColor = { 44, 58, 86, 235 }, borderWidth = 1, borderColor = { 120, 178, 232, 195 },
        justifyContent = "center", alignItems = "center",
        children = { refs.smsClueLbl },
    }
    refs.smsBtnLeft = UITheme.Button {
        text = "查看", variant = "gold", flexGrow = 1, flexBasis = 0, height = 48, fontSize = 16.5, fontWeight = "bold",
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            if step_ == 1 then
                Audio.Play("wb_click")
                step_ = 2
                InteractiveAlertModal.Refresh()
            else
                local act = currentAlert_.isReal and "claim_vip" or "verify_pay"
                finishWithResult(Browser.ResolveDeskAlert(s, currentAlert_, act))
            end
        end,
    }
    refs.smsBtnRight = UITheme.Button {
        text = "拉黑", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 48, fontSize = 16.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            finishWithResult(Browser.ResolveDeskAlert(s, currentAlert_, "report"))
        end,
    }
    refs.smsBox = UI.Column {
        width = "100%", gap = 10,
        children = {
            smsBannerWrap,
            refs.smsCluePill,
            UI.Row { width = "100%", gap = 10, children = { refs.smsBtnLeft, refs.smsBtnRight } },
        },
    }

    -- -----------------------------------------------------------------------
    -- 5. 统一结果回执页 (大徽章图形 + 1句大标题 + 1行收益/损益 + 超大确定按钮)
    -- -----------------------------------------------------------------------
    refs.resStamp = UITheme.ResultStamp { width = "100%", height = 92, kind = "ok" }
    refs.resTitleLbl = UI.Label {
        text = "", fontSize = 17, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.resFxLbl = UI.Label {
        text = "", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.green,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.resDetailLbl = UI.Label {
        text = "", fontSize = 12, color = UITheme.C.textSub,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.resultBox = UI.Column {
        width = "100%", gap = 10, alignItems = "center",
        children = {
            refs.resStamp,
            refs.resTitleLbl,
            refs.resFxLbl,
            refs.resDetailLbl,
            UITheme.Button {
                text = "确定", variant = "gold", width = "100%", height = 46, fontSize = 16, fontWeight = "bold",
                onClick = function()
                    Audio.Play("wb_click")
                    InteractiveAlertModal.Close()
                end,
            },
        },
    }

    refs.cardFrame = UITheme.NineSlice { preset = "panel", accent = "gold" }
    local card = UI.Panel {
        width = "92%", maxWidth = 354, padding = 13, gap = 9,
        flexDirection = "column", flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            refs.cardFrame,
            UI.Row { width = "100%", height = 30, alignItems = "center", gap = 6, children = { refs.titleLbl, closeBtn } },
            refs.scamBox,
            refs.procBox,
            refs.dealBox,
            refs.smsBox,
            refs.resultBox,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 69, backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        onClick = function() end,
        children = { card },
    }
    overlay_:SetVisible(false)
    setVis(refs.scamBox, false)
    setVis(refs.procBox, false)
    setVis(refs.dealBox, false)
    setVis(refs.smsBox, false)
    setVis(refs.resultBox, false)
    return overlay_
end

function InteractiveAlertModal.Open(alert)
    if not alert or not overlay_ then return end
    currentAlert_ = alert
    isOpen_ = true
    step_ = 1
    resultData_ = nil
    if alert.kind == "taskmgr" and alert.procs and alert.procs[1] then
        selectedProcId_ = alert.procs[1].id
    end
    overlay_:SetVisible(true)
    InteractiveAlertModal.Refresh()
end

function InteractiveAlertModal.Close()
    local s = stateRef and stateRef()
    if s and currentAlert_ and step_ ~= "result" then
        if currentAlert_.kind == "scam_ad" then
            Browser.ResolveDeskAlert(s, currentAlert_, "dismiss")
        elseif currentAlert_.kind == "taskmgr" then
            Browser.ResolveDeskAlert(s, currentAlert_, "ignore")
        else
            Browser.ResolveDeskAlert(s, currentAlert_, "skip")
        end
        if callbacksRef.onAction then callbacksRef.onAction() end
    end
    isOpen_ = false
    currentAlert_ = nil
    resultData_ = nil
    if overlay_ then overlay_:SetVisible(false) end
end

function InteractiveAlertModal.IsOpen()
    return isOpen_
end

function InteractiveAlertModal.GetStep()
    return step_
end

function InteractiveAlertModal.AdvanceStep2()
    if isOpen_ and step_ == 1 then
        step_ = 2
        InteractiveAlertModal.Refresh()
    end
end

function InteractiveAlertModal.ResolveAction(actionId)
    local s = stateRef and stateRef()
    if not s or not currentAlert_ then return nil end
    local res = Browser.ResolveDeskAlert(s, currentAlert_, actionId)
    finishWithResult(res)
    return res
end

function InteractiveAlertModal.Refresh()
    if not isOpen_ or not currentAlert_ then return end
    local al = currentAlert_
    local isRes = (step_ == "result")

    local titleShort = "突发弹窗"
    if isRes then
        titleShort = (resultData_ and resultData_.badge) or "处理完成"
    elseif al.kind == "scam_ad" then
        titleShort = (al.variant == "gold") and "高价收币广告" or "限时清仓广告"
    elseif al.kind == "taskmgr" then
        titleShort = "任务管理器"
    elseif al.kind == "flash_deal" then
        titleShort = "吧台限时福利"
    elseif al.kind == "phone_push" then
        titleShort = al.isReal and "网吧会员短信" or "理赔通知短信"
    end
    refs.titleLbl:SetText(titleShort)

    setVis(refs.resultBox, isRes)
    setVis(refs.scamBox, (not isRes) and (al.kind == "scam_ad"))
    setVis(refs.procBox, (not isRes) and (al.kind == "taskmgr"))
    setVis(refs.dealBox, (not isRes) and (al.kind == "flash_deal"))
    setVis(refs.smsBox, (not isRes) and (al.kind == "phone_push"))

    if isRes and resultData_ then
        local ok = resultData_.ok == true
        refs.cardFrame:SetPreset("panel", nil, 1.0, ok and "green" or "danger")
        refs.resStamp:SetKind(ok and "ok" or "warn")
        refs.resTitleLbl:SetText(UITheme.Utf8Trunc(resultData_.title or "处理完成", 16))
        refs.resTitleLbl:SetFontColor(ok and UITheme.C.gold or UITheme.C.red)
        refs.resFxLbl:SetText(UITheme.Utf8Trunc(resultData_.fxText or "", 22))
        refs.resFxLbl:SetFontColor(ok and UITheme.C.green or UITheme.C.red)
        refs.resDetailLbl:SetText(UITheme.Utf8Trunc(resultData_.detail or "", 26))
        return
    end

    if al.kind == "scam_ad" then
        local isBox = (al.variant ~= "gold")
        local isLegit = (al.isLegit == true)
        refs.scamHero:SetSource(isBox and "Textures/ui_hd/alerts/alert_scam_box.png" or "Textures/ui_hd/alerts/alert_scam_gold.png")
        if step_ == 1 then
            refs.cardFrame:SetPreset("panel", nil, 1.0, "gold")
            refs.scamBadgePill:SetStyle({ backgroundColor = { 176, 110, 26, 238 } })
            refs.scamBadgeLbl:SetText(al.badge or (isBox and "限时清仓" or "高价秒收"))
            refs.scamHeadline:SetText(al.headline or (isBox and "¥1 抢旗舰显卡清仓箱" or "¥3.90/万 无视行情秒收"))
            refs.scamCluePill:SetStyle({ backgroundColor = { 40, 48, 68, 235 }, borderColor = { 130, 152, 196, 175 } })
            refs.scamClueLbl:SetText(shortUrlTag(al.fakeUrl))
            refs.scamBtnLeft:SetLabel(isBox and "拆开" or "估价")
            refs.scamBtnLeft:SetVariant("gold")
            refs.scamBtnRight:SetLabel("举报")
        else
            refs.cardFrame:SetPreset("panel", nil, 1.0, "gold")
            refs.scamBadgePill:SetStyle({ backgroundColor = { 54, 86, 146, 238 } })
            refs.scamBadgeLbl:SetText("确认详情")
            refs.scamHeadline:SetText(al.step2Headline or (isBox and "先交 ¥18 保价押金发货" or "先交 ¥18 验资保证金"))
            refs.scamCluePill:SetStyle({ backgroundColor = { 40, 48, 68, 235 }, borderColor = { 130, 152, 196, 185 } })
            refs.scamClueLbl:SetText(UITheme.Utf8Trunc(al.step2Clue or shortUrlTag(al.fakeUrl), 28))
            if isLegit and (al.depositFee or 0) <= 0 then
                refs.scamBtnLeft:SetLabel("领福利")
                refs.scamBtnLeft:SetVariant("green")
            elseif isLegit then
                refs.scamBtnLeft:SetLabel("参与")
                refs.scamBtnLeft:SetVariant("green")
            else
                refs.scamBtnLeft:SetLabel(string.format("交 ¥%d", al.depositFee or 18))
                refs.scamBtnLeft:SetVariant("gold")
            end
            refs.scamBtnRight:SetLabel("举报")
        end
    elseif al.kind == "taskmgr" then
        refs.cardFrame:SetPreset("panel", nil, 1.0, "danger")
        refs.procCpuBadge:SetText(string.format("CPU %d%%", al.rogueCpu or 96))
        for i = 1, 4 do
            local pr = al.procs and al.procs[i]
            local row = refs.procRows[i]
            if pr and row then
                setVis(row.panel, true)
                local isSel = (pr.id == selectedProcId_)
                row.bg:SetPreset(isSel and "cell_sel" or "cell")
                row.dot:SetStyle({ backgroundColor = pr.rogue and UITheme.C.red or UITheme.C.green })
                row.nameL:SetText(pr.name or "")
                row.signL:SetText(pr.rogue and "未知高危" or "正版签名")
                row.signL:SetFontColor(pr.rogue and UITheme.C.red or UITheme.C.green)
                row.cpuL:SetText(string.format("%d%%", pr.cpu or 0))
                row.cpuL:SetFontColor((pr.cpu or 0) >= 80 and UITheme.C.red or UITheme.C.cyan)
            elseif row then
                setVis(row.panel, false)
            end
        end
        refs.procKillBtn:SetLabel("强杀")
    elseif al.kind == "flash_deal" then
        refs.cardFrame:SetPreset("panel", nil, 1.0, "gold")
        local s = stateRef and stateRef()
        local cash = (s and s.cash) or 0
        refs.dealMealBg:SetPreset((cash >= (al.mealCost or 6)) and "cell_sel" or "cell", nil, (cash >= (al.mealCost or 6)) and 1.0 or 0.55)
        refs.dealCardBg:SetPreset((cash >= (al.cardCost or 15)) and "cell_sel" or "cell", nil, (cash >= (al.cardCost or 15)) and 1.0 or 0.55)
    elseif al.kind == "phone_push" then
        local isReal = (al.isReal == true)
        refs.cardFrame:SetPreset("panel", nil, 1.0, isReal and "green" or "danger")
        refs.smsHero:SetSource(isReal and "Textures/ui_hd/portraits/npc_suwanqing.png" or "Textures/ui_hd/alerts/alert_scam_gold.png")
        refs.smsBadgePill:SetStyle({ backgroundColor = isReal and { 32, 136, 92, 238 } or { 186, 44, 50, 240 } })
        refs.smsBadgeLbl:SetText(isReal and "蓝V官方" or "陌生境外号")
        refs.smsHeadline:SetText(isReal and string.format("会员补贴 ¥%d", al.rewardCash or 18) or "快递理赔 ¥80？")
        if step_ == 1 then
            refs.smsCluePill:SetStyle({ backgroundColor = { 44, 58, 86, 235 }, borderColor = { 120, 178, 232, 195 } })
            refs.smsClueLbl:SetText(isReal and "来源：极速网吧官方" or "来源：1069 陌生通道")
            refs.smsBtnLeft:SetLabel("查看")
            refs.smsBtnLeft:SetVariant("gold")
            refs.smsBtnRight:SetLabel("拉黑")
        else
            if isReal then
                refs.smsCluePill:SetStyle({ backgroundColor = { 28, 92, 66, 235 }, borderColor = { 116, 226, 158, 210 } })
                refs.smsClueLbl:SetText("官方零押金 · 直接到账")
                refs.smsBtnLeft:SetLabel(string.format("领 ¥%d", al.rewardCash or 18))
                refs.smsBtnLeft:SetVariant("green")
                refs.smsBtnRight:SetLabel("关闭")
            else
                refs.smsCluePill:SetStyle({ backgroundColor = { 116, 28, 34, 235 }, borderColor = { 246, 110, 114, 220 } })
                refs.smsClueLbl:SetText("索要 6 位付款验证码！")
                refs.smsBtnLeft:SetLabel("填验证码")
                refs.smsBtnLeft:SetVariant("danger")
                refs.smsBtnRight:SetLabel("拉黑")
            end
        end
    end
end

return InteractiveAlertModal
