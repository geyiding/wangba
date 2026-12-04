-- ============================================================================
-- InteractiveAlertModal: 桌面/手机弹窗打开后的真实多步交互与沉浸结果回执页
--   * 支持 4 大真实场景：
--     1) scam_ad (仿冒回收/盲盒弹窗: Step1 浏览器地址与诱惑 -> Step2 保证金红旗线索抉择 -> Step3 结果回执)
--     2) taskmgr (Windows 任务管理器: 点选进程查看路径/签名/内存占用 -> 强制结束/忽略 -> Step3 结果回执)
--     3) flash_deal (网吧内网限时拼单: 挑选热卤面 ¥6 / 网费补贴 ¥15->¥25 -> Step3 结果回执)
--     4) phone_push (手机短信推送: Step1 短信预览 -> Step2 核验陷阱/官方领奖 -> Step3 结果回执)
--   * zIndex = 69，定高防 360x667 裁剪，0 静态 nvgText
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
    titleLbl = nil,
    subLbl = nil,
    -- scam_ad
    scamBox = nil,
    scamUrlLbl = nil,
    scamHeadLbl = nil,
    scamBodyLbl = nil,
    scamCluePanel = nil,
    scamClueLbl = nil,
    scamBtnLeft = nil,
    scamBtnRight = nil,
    -- taskmgr
    procBox = nil,
    procCpuHdr = nil,
    procRows = {},
    procInspName = nil,
    procInspPath = nil,
    procInspMeta = nil,
    procKillBtn = nil,
    -- flash_deal
    dealBox = nil,
    dealBtnMeal = nil,
    dealBtnCard = nil,
    -- phone_push
    smsBox = nil,
    smsSenderLbl = nil,
    smsBodyLbl = nil,
    smsClueBox = nil,
    smsClueLbl = nil,
    smsBtnLeft = nil,
    smsBtnRight = nil,
    -- shared result
    resultBox = nil,
    resBadgePill = nil,
    resBadgeLbl = nil,
    resTitleLbl = nil,
    resDetailLbl = nil,
    resFxLbl = nil,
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
        badge = "处理完成",
        title = "已关闭本次弹窗",
        detail = "可继续查看当前电脑与手机动态。",
        fxText = "无额外变动",
    }
    step_ = "result"
    if callbacksRef.onAction then callbacksRef.onAction() end
    InteractiveAlertModal.Refresh()
end

function InteractiveAlertModal.Build(getStateFn, callbacks)
    stateRef = getStateFn
    callbacksRef = callbacks or {}

    refs.titleLbl = UI.Label {
        text = "弹窗交互", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local closeBtn = UITheme.Button {
        text = "×", variant = "slate", width = 28, height = 28, fontSize = 14, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            InteractiveAlertModal.Close()
        end,
    }
    refs.subLbl = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%",
        whiteSpace = "normal", lineHeight = 1.3,
    }

    -- -----------------------------------------------------------------------
    -- 1. 高仿诈骗/清仓弹窗 (scam_ad: Step 1 -> Step 2 -> Result)
    -- -----------------------------------------------------------------------
    refs.scamUrlLbl = UI.Label {
        text = "http://vip-gold888.xyz", fontSize = 10, fontWeight = "bold", color = UITheme.C.red,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    local urlBar = UI.Panel {
        width = "100%", height = 24, paddingHorizontal = 8,
        borderRadius = 5, backgroundColor = { 18, 22, 38, 235 },
        borderWidth = 1, borderColor = { 185, 62, 62, 165 },
        justifyContent = "center",
        children = { refs.scamUrlLbl },
    }
    refs.scamHeadLbl = UI.Label {
        text = "", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "normal", lineHeight = 1.3,
    }
    refs.scamBodyLbl = UI.Label {
        text = "", fontSize = 11, color = UITheme.C.text,
        width = "100%", whiteSpace = "normal", lineHeight = 1.38,
    }
    refs.scamClueLbl = UI.Label {
        text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.amber,
        width = "100%", whiteSpace = "normal", lineHeight = 1.32,
    }
    refs.scamCluePanel = UI.Panel {
        width = "100%", paddingHorizontal = 8, paddingVertical = 6,
        borderRadius = 6, backgroundColor = { 78, 32, 24, 195 },
        borderWidth = 1, borderColor = { 215, 92, 72, 165 },
        children = { refs.scamClueLbl },
    }
    refs.scamBtnLeft = UITheme.Button {
        text = "立即估价 ›", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 36, fontSize = 11.5, paddingHorizontal = 4,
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
        text = "识破举报", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            local res = Browser.ResolveDeskAlert(s, currentAlert_, "block")
            finishWithResult(res)
        end,
    }
    refs.scamBox = UI.Column {
        width = "100%", gap = 7,
        children = {
            urlBar,
            UI.Panel {
                width = "100%", padding = 9, gap = 5, flexDirection = "column",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "cell_sel" }, refs.scamHeadLbl, refs.scamBodyLbl },
            },
            refs.scamCluePanel,
            UI.Row { width = "100%", gap = 6, children = { refs.scamBtnLeft, refs.scamBtnRight } },
        },
    }

    -- -----------------------------------------------------------------------
    -- 2. 仿真 Windows 任务管理器 (taskmgr: 选中核对签名/路径 -> 结束进程 -> Result)
    -- -----------------------------------------------------------------------
    refs.procCpuHdr = UI.Label {
        text = "当前总 CPU 占用飙高！点选一行查看签名后处理：",
        fontSize = 10.5, fontWeight = "bold", color = UITheme.C.amber, width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    local procNodes = { refs.procCpuHdr }
    for i = 1, 4 do
        local bg = UITheme.NineSlice { preset = "cell" }
        local nameL = UI.Label { text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local descL = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
        local cpuL = UI.Label { text = "0%", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, width = 56, textAlign = "right", whiteSpace = "nowrap", flexShrink = 0 }
        local rowP = UI.Panel {
            width = "100%", height = 40, paddingHorizontal = 8, paddingVertical = 4, gap = 6,
            flexDirection = "row", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                bg,
                UI.Column { flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1, children = { nameL, descL } },
                cpuL,
            },
            onClick = function()
                local pr = currentAlert_ and currentAlert_.procs and currentAlert_.procs[i]
                if not pr then return end
                Audio.Play("wb_click")
                selectedProcId_ = pr.id
                InteractiveAlertModal.Refresh()
            end,
        }
        refs.procRows[i] = { panel = rowP, bg = bg, nameL = nameL, descL = descL, cpuL = cpuL }
        procNodes[#procNodes + 1] = rowP
    end

    refs.procInspName = UI.Label { text = "未选择进程", fontSize = 11, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.procInspPath = UI.Label { text = "", fontSize = 9.5, color = UITheme.C.textSub, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.procInspMeta = UI.Label { text = "", fontSize = 10, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    local inspCard = UI.Panel {
        width = "100%", paddingHorizontal = 8, paddingVertical = 6, gap = 2, flexDirection = "column",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "cell_sel" }, refs.procInspName, refs.procInspPath, refs.procInspMeta },
    }
    refs.procKillBtn = UITheme.Button {
        text = "强制结束选中进程", variant = "danger", flexGrow = 1.35, flexBasis = 0, height = 34, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ or not selectedProcId_ then return end
            local res = Browser.ResolveDeskAlert(s, currentAlert_, selectedProcId_)
            finishWithResult(res)
        end,
    }
    local procIgnoreBtn = UITheme.Button {
        text = "暂不处理", variant = "slate", flexGrow = 0.75, flexBasis = 0, height = 34, fontSize = 11, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            local res = Browser.ResolveDeskAlert(s, currentAlert_, "ignore")
            finishWithResult(res)
        end,
    }
    procNodes[#procNodes + 1] = inspCard
    procNodes[#procNodes + 1] = UI.Row { width = "100%", gap = 6, children = { refs.procKillBtn, procIgnoreBtn } }
    refs.procBox = UI.Column { width = "100%", gap = 5, children = procNodes }

    -- -----------------------------------------------------------------------
    -- 3. 极速网吧内网限时拼单福利 (flash_deal)
    -- -----------------------------------------------------------------------
    refs.dealBtnMeal = UITheme.Button {
        text = "¥6 拼热卤蛋泡面（饱+34 · 精+6）", variant = "green", width = "100%", height = 38, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            finishWithResult(Browser.ResolveDeskAlert(s, currentAlert_, "meal"))
        end,
    }
    refs.dealBtnCard = UITheme.Button {
        text = "¥15 抢 ¥25 上网卡补贴券", variant = "gold", width = "100%", height = 38, fontSize = 11.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            finishWithResult(Browser.ResolveDeskAlert(s, currentAlert_, "card"))
        end,
    }
    refs.dealBox = UI.Column {
        width = "100%", gap = 7,
        children = {
            refs.dealBtnMeal,
            refs.dealBtnCard,
            UITheme.Button {
                text = "专心刷图，暂不参与", variant = "slate", width = "100%", height = 32, fontSize = 11,
                onClick = function()
                    local s = stateRef and stateRef()
                    if not s or not currentAlert_ then return end
                    finishWithResult(Browser.ResolveDeskAlert(s, currentAlert_, "skip"))
                end,
            },
        },
    }

    -- -----------------------------------------------------------------------
    -- 4. 手机右下角推送短信 (phone_push: Step 1 预览 -> Step 2 核验/领奖 -> Result)
    -- -----------------------------------------------------------------------
    refs.smsSenderLbl = UI.Label { text = "", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan, width = "100%", whiteSpace = "nowrap", overflow = "hidden" }
    refs.smsBodyLbl = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.38 }
    refs.smsClueLbl = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "normal", lineHeight = 1.32 }
    refs.smsClueBox = UI.Panel {
        width = "100%", paddingHorizontal = 8, paddingVertical = 6,
        borderRadius = 6, backgroundColor = { 28, 42, 72, 210 },
        borderWidth = 1, borderColor = { 82, 160, 215, 165 },
        children = { refs.smsClueLbl },
    }
    refs.smsBtnLeft = UITheme.Button {
        text = "点进查看 ›", variant = "gold", flexGrow = 1.15, flexBasis = 0, height = 36, fontSize = 11.5, paddingHorizontal = 4,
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
        text = "拉黑短信", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11.5, paddingHorizontal = 4,
        onClick = function()
            local s = stateRef and stateRef()
            if not s or not currentAlert_ then return end
            finishWithResult(Browser.ResolveDeskAlert(s, currentAlert_, "report"))
        end,
    }
    refs.smsBox = UI.Column {
        width = "100%", gap = 7,
        children = {
            UI.Panel {
                width = "100%", padding = 9, gap = 5, flexDirection = "column",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = { UITheme.NineSlice { preset = "cell" }, refs.smsSenderLbl, refs.smsBodyLbl },
            },
            refs.smsClueBox,
            UI.Row { width = "100%", gap = 6, children = { refs.smsBtnLeft, refs.smsBtnRight } },
        },
    }

    -- -----------------------------------------------------------------------
    -- 5. 统一沉浸式结果回执页 (step_ == "result")
    -- -----------------------------------------------------------------------
    refs.resBadgeLbl = UI.Label { text = "处理完成", fontSize = 11, fontWeight = "bold", color = UITheme.C.white, whiteSpace = "nowrap" }
    refs.resBadgePill = UI.Panel {
        alignSelf = "flex-start", height = 22, paddingHorizontal = 10, borderRadius = 11,
        backgroundColor = { 28, 128, 86, 230 }, justifyContent = "center", alignItems = "center",
        children = { refs.resBadgeLbl },
    }
    refs.resTitleLbl = UI.Label { text = "", fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", whiteSpace = "normal", lineHeight = 1.3 }
    refs.resDetailLbl = UI.Label { text = "", fontSize = 11.5, color = UITheme.C.text, width = "100%", whiteSpace = "normal", lineHeight = 1.4 }
    refs.resFxLbl = UI.Label { text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.green, width = "100%", whiteSpace = "normal", lineHeight = 1.3 }
    refs.resultBox = UI.Column {
        width = "100%", gap = 8,
        children = {
            UI.Panel {
                width = "100%", padding = 10, gap = 6, flexDirection = "column",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell_sel" },
                    refs.resBadgePill,
                    refs.resTitleLbl,
                    refs.resDetailLbl,
                    refs.resFxLbl,
                },
            },
            UITheme.Button {
                text = "我知道了", variant = "gold", width = "100%", height = 38, fontSize = 13,
                onClick = function()
                    Audio.Play("wb_click")
                    InteractiveAlertModal.Close()
                end,
            },
        },
    }

    local card = UI.Panel {
        width = "92%", maxWidth = 356, padding = 11, gap = 7,
        flexDirection = "column", flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Row { width = "100%", height = 28, alignItems = "center", gap = 6, children = { refs.titleLbl, closeBtn } },
            refs.subLbl,
            refs.scamBox,
            refs.procBox,
            refs.dealBox,
            refs.smsBox,
            refs.resultBox,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 69, backgroundColor = UITheme.C.backdrop,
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

    refs.titleLbl:SetText(al.title or "桌面交互事件")
    refs.subLbl:SetText(isRes and "交互结算回执：" or (al.subtitle or ""))

    setVis(refs.resultBox, isRes)
    setVis(refs.scamBox, (not isRes) and (al.kind == "scam_ad"))
    setVis(refs.procBox, (not isRes) and (al.kind == "taskmgr"))
    setVis(refs.dealBox, (not isRes) and (al.kind == "flash_deal"))
    setVis(refs.smsBox, (not isRes) and (al.kind == "phone_push"))

    if isRes and resultData_ then
        local ok = resultData_.ok == true
        refs.resBadgeLbl:SetText(resultData_.badge or (ok and "处理成功" or "遭遇扣损"))
        refs.resBadgePill:SetStyle({ backgroundColor = ok and { 24, 128, 86, 235 } or { 162, 42, 48, 235 } })
        refs.resTitleLbl:SetText(resultData_.title or "")
        refs.resTitleLbl:SetFontColor(ok and UITheme.C.gold or UITheme.C.red)
        refs.resDetailLbl:SetText(resultData_.detail or "")
        refs.resFxLbl:SetText(resultData_.fxText or "")
        refs.resFxLbl:SetFontColor(ok and UITheme.C.green or UITheme.C.red)
        return
    end

    if al.kind == "scam_ad" then
        refs.scamUrlLbl:SetText("地址栏：" .. (al.fakeUrl or "http://vip-gold888.xyz"))
        if step_ == 1 then
            refs.scamHeadLbl:SetText(al.step1Headline or al.title or "")
            refs.scamBodyLbl:SetText(al.step1Body or al.subtitle or "")
            setVis(refs.scamCluePanel, false)
            refs.scamBtnLeft:SetLabel(al.step1Btn or "立即体验 ›")
            refs.scamBtnLeft:SetVariant("gold")
            refs.scamBtnRight:SetLabel("识破假网址·举报")
        else
            refs.scamHeadLbl:SetText(al.step2Headline or "需先缴验资保证金")
            refs.scamBodyLbl:SetText(string.format("对方页面弹出扫码框，要求先付 ¥%d 保证金才能解锁返现/领奖。", al.depositFee or 18))
            setVis(refs.scamCluePanel, true)
            refs.scamClueLbl:SetText(al.step2Clue or "红旗线索：正经平台不会要求先垫付保证金！")
            refs.scamBtnLeft:SetLabel(string.format("交 ¥%d 赌一把", al.depositFee or 18))
            refs.scamBtnLeft:SetVariant("danger")
            refs.scamBtnRight:SetLabel("识破套路·立即举报")
        end
    elseif al.kind == "taskmgr" then
        refs.procCpuHdr:SetText(string.format("总 CPU %d%%！点选进程核对数字签名后结束：", al.rogueCpu or 96))
        local selPr = nil
        for i = 1, 4 do
            local pr = al.procs and al.procs[i]
            local row = refs.procRows[i]
            if pr and row then
                setVis(row.panel, true)
                local isSel = (pr.id == selectedProcId_)
                if isSel then selPr = pr end
                row.bg:SetPreset(isSel and "cell_sel" or "cell")
                row.nameL:SetText(pr.name or "")
                row.descL:SetText(pr.desc or "")
                row.cpuL:SetText(string.format("%d%% CPU", pr.cpu or 0))
                row.cpuL:SetFontColor((pr.cpu or 0) >= 80 and UITheme.C.red or UITheme.C.cyan)
            elseif row then
                setVis(row.panel, false)
            end
        end
        if selPr then
            refs.procInspName:SetText("当前选中：" .. (selPr.name or ""))
            refs.procInspPath:SetText("路径：" .. (selPr.path or "未知路径"))
            refs.procInspMeta:SetText(string.format("数字签名：%s · 内存 %d MB", selPr.signer or "未知", selPr.memMb or 120))
            refs.procInspMeta:SetFontColor(selPr.rogue and UITheme.C.red or UITheme.C.green)
            refs.procKillBtn:SetLabel("结束 " .. (selPr.name or "选中进程"))
        end
    elseif al.kind == "flash_deal" then
        local s = stateRef and stateRef()
        local cash = (s and s.cash) or 0
        refs.dealBtnMeal:SetBtnDisabled(cash < (al.mealCost or 6))
        refs.dealBtnCard:SetBtnDisabled(cash < (al.cardCost or 15))
    elseif al.kind == "phone_push" then
        refs.smsSenderLbl:SetText("发件人：" .. (al.senderNo or "未知来信"))
        refs.smsBodyLbl:SetText(al.smsBody or "")
        if step_ == 1 then
            setVis(refs.smsClueBox, false)
            refs.smsBtnLeft:SetLabel("点进链接详情 ›")
            refs.smsBtnLeft:SetVariant("gold")
            refs.smsBtnRight:SetLabel("拉黑删除")
        else
            setVis(refs.smsClueBox, true)
            refs.smsClueLbl:SetText((al.step2Title or "") .. "\n" .. (al.step2Note or ""))
            if al.isReal then
                refs.smsBtnLeft:SetLabel(string.format("领取 ¥%d 现金补贴", al.rewardCash or 18))
                refs.smsBtnLeft:SetVariant("green")
                refs.smsBtnRight:SetLabel("暂不领取")
            else
                refs.smsBtnLeft:SetLabel("填验证码领 ¥80")
                refs.smsBtnLeft:SetVariant("danger")
                refs.smsBtnRight:SetLabel("识破钓鱼·拉黑")
            end
        end
    end
end

return InteractiveAlertModal
