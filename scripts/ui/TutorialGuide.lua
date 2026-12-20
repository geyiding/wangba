-- ============================================================================
-- TutorialGuide: 极速网吧前台「苏晚晴」全真入店大立绘引导弹窗
--   * 彻底取消旧版朋友带玩与杂乱条幅，改由前台苏晚晴亲切大立绘+大对话框一步步指引：
--     Step 1: 递上身份证完成成年核验 ->
--     Step 2: 查看充得多送得多开卡活动，挑一档充值上网卡 ->
--     Step 3: 介绍大厅/电竞/包厢每小时单价与结账规律，结束对话 ->
--     Step 4: 关闭弹窗并使底部「开机」按键高亮闪烁，教玩家自己去开机上机！
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local Games = require("config/Games")
local State = require("core/State")
local Audio = require("core/AudioService")

local TutorialGuide = {}

local overlay_ = nil
local onChangedCb = nil
local refs = {
    stepTag = nil,
    cashPill = nil,
    dialogTxt = nil,
    step1Box = nil,
    step2Box = nil,
    step3Box = nil,
    tierCards = {},
}

local function setVis(w, v)
    if not w then return end
    w:SetVisible(v)
    w:SetStyle({ display = v and "flex" or "none" })
end

-- 前台苏晚晴透明半身立绘（无任何框体与底板，自由悬浮于对话框上方）
local SuHeroStage = UI.Widget:Extend("OnboardSuHeroStage")
function SuHeroStage:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath("Textures/ui_hd/portraits/npc_suwanqing.png")
end
function SuHeroStage:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 12 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    nvgSave(nvg)
    UITheme.DrawImageFit(nvg, self._src, x, y, w, h, 1.0, "contain")
    nvgRestore(nvg)
end

local function makeZoneMiniCard(name, price, desc, col)
    return UI.Panel {
        flexGrow = 1, flexBasis = 0, height = 74, padding = 6, gap = 2,
        flexDirection = "column", alignItems = "center", justifyContent = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "cell" },
            UI.Label { text = name, fontSize = 12, fontWeight = "bold", color = col, whiteSpace = "nowrap" },
            UI.Label { text = price, fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
            UI.Label { text = desc, fontSize = 9.5, color = UITheme.C.textSub, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" },
        },
    }
end

function TutorialGuide.Build(onChanged)
    onChangedCb = onChanged
    if cache and cache.GetResource then
        pcall(function() cache:GetResource("Texture2D", "Textures/ui_hd/portraits/npc_suwanqing.png") end)
    end

    refs.stepTag = UI.Label {
        text = "前台登记 1/3 · 实名核验", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.neonPink,
        whiteSpace = "nowrap",
    }
    refs.cashPill = UI.Label {
        text = "随身现金 ¥68", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold,
        whiteSpace = "nowrap",
    }

    -- 加大对话框与字体，带来强代入感对话体验
    refs.dialogTxt = UI.Label {
        text = "", fontSize = 13, color = UITheme.C.text, lineHeight = 1.46,
        width = "100%", whiteSpace = "normal",
    }

    -- Step 1：实名身份证核验
    refs.step1Box = UI.Column {
        width = "100%", gap = 8,
        children = {
            UITheme.Button {
                text = "扫身份证核验", variant = "gold",
                width = "100%", height = 42, fontSize = 14,
                onClick = function()
                    GameEngine.VerifyIdCard()
                    TutorialGuide.Refresh(false)
                    if onChangedCb then onChangedCb() end
                end,
            },
        },
    }

    -- Step 2：充得多送得多网费充值卡选择（2x2网格）
    local tiers = Games.RECHARGE_TIERS or {}
    local row1Kids, row2Kids = {}, {}
    for idx, t in ipairs(tiers) do
        local tierCfg = t
        local bg = UITheme.NineSlice { preset = (idx == 2) and "cell_sel" or "cell" }
        local titleL = UI.Label {
            text = string.format("充 ¥%d 送 ¥%d", t.cost, t.bonus),
            fontSize = 13.5, fontWeight = "bold", color = UITheme.C.gold,
            whiteSpace = "nowrap",
        }
        local totalL = UI.Label {
            text = string.format("实到卡费 ¥%d", t.total),
            fontSize = 11.5, fontWeight = "bold", color = UITheme.C.green,
            whiteSpace = "nowrap",
        }
        local tagL = UI.Label {
            text = t.desc, fontSize = 9.5, color = UITheme.C.textSub,
            width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        }
        local card = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 74, paddingHorizontal = 6, paddingVertical = 6, gap = 2,
            flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            onClick = function()
                if GameEngine.RechargeCard(tierCfg.id) then
                    TutorialGuide.Refresh(false)
                    if onChangedCb then onChangedCb() end
                end
            end,
            children = { bg, titleL, totalL, tagL },
        }
        refs.tierCards[idx] = { card = card, bg = bg, titleL = titleL, totalL = totalL, cfg = tierCfg }
        if idx <= 2 then row1Kids[#row1Kids + 1] = card else row2Kids[#row2Kids + 1] = card end
    end
    refs.skipRechargeBtn = UITheme.Button {
        text = "先不充值，直接去开机", variant = "ghost",
        width = "100%", height = 34, fontSize = 12,
        onClick = function()
            if (GameEngine.state and GameEngine.state.tutorialStep or 0) == 2 then
                GameEngine.state.tutorialStep = 3
            end
            TutorialGuide.Refresh(false)
            if onChangedCb then onChangedCb() end
        end,
    }
    refs.skipRechargeBtn:SetVisible(false)
    refs.step2Box = UI.Column {
        width = "100%", gap = 6,
        children = {
            UI.Row { width = "100%", height = 74, gap = 6, children = row1Kids },
            UI.Row { width = "100%", height = 74, gap = 6, children = row2Kids },
            refs.skipRechargeBtn,
        },
    }

    -- Step 3：各区网费差异说明 + 前往开机
    refs.step3Box = UI.Column {
        width = "100%", gap = 8,
        children = {
            UI.Row {
                width = "100%", height = 74, gap = 6,
                children = {
                    makeZoneMiniCard("大厅普通区", "¥4/小时", "最实惠·多开易卡", UITheme.C.cyan),
                    makeZoneMiniCard("高刷电竞区", "¥7/小时", "高配稳帧·免清内存", UITheme.C.neonPink),
                    makeZoneMiniCard("静音包厢区", "¥12/小时", "私密防盗·心情↑", UITheme.C.gold),
                },
            },
            UITheme.Button {
                text = "去挑区开机", variant = "gold",
                width = "100%", height = 42, fontSize = 14,
                onClick = function()
                    GameEngine.FinishOnboardingTalk()
                    TutorialGuide.Refresh(false)
                    if onChangedCb then onChangedCb() end
                end,
            },
        },
    }

    local heroPortrait = SuHeroStage {
        width = 232, height = 212, marginBottom = -16, flexShrink = 0,
    }

    local card = UI.Panel {
        width = "100%", paddingHorizontal = 14, paddingTop = 12, paddingBottom = 12, gap = 8,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            -- 顶部名称与阶段栏
            UI.Row {
                width = "100%", alignItems = "center", justifyContent = "space-between", gap = 8,
                children = {
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                        children = {
                            UI.Label { text = "苏晚晴 · 极速网吧前台", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap", overflow = "hidden" },
                            refs.stepTag,
                        },
                    },
                    UI.Panel {
                        height = 26, paddingHorizontal = 10, justifyContent = "center", alignItems = "center", flexShrink = 0,
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = { UITheme.NineSlice { preset = "pill" }, refs.cashPill },
                    },
                },
            },
            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider },
            -- 中部宽敞高对比对话框正文
            UI.Panel {
                width = "100%", minHeight = 46, paddingHorizontal = 2, paddingVertical = 4,
                flexDirection = "column", justifyContent = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    refs.dialogTxt,
                },
            },
            -- 下部交互选择区
            refs.step1Box,
            refs.step2Box,
            refs.step3Box,
        },
    }

    -- 经典 Galgame/AVG 对话构图：透明人物立绘悬浮在对话框上方，框体外无任何多余边框
    local stageWrap = UI.Column {
        width = "92%", maxWidth = 360, alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        onClick = function() end,
        children = {
            heroPortrait,
            card,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, right = 0, bottom = 0, zIndex = 62,
        backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center", paddingTop = 8, paddingBottom = 16,
        onClick = function() end,
        children = { stageWrap },
    }
    overlay_:SetVisible(false)
    setVis(refs.step2Box, false)
    setVis(refs.step3Box, false)
    return overlay_
end

function TutorialGuide.IsBlockingModalOpen()
    return overlay_ ~= nil and overlay_:IsVisible()
end

function TutorialGuide.IsVisible()
    return TutorialGuide.IsBlockingModalOpen()
end

function TutorialGuide.Refresh(otherModalOpen)
    if not overlay_ then return end
    if GameEngine.mode ~= "playing" or otherModalOpen or State.runtime.activeEvent then
        overlay_:SetVisible(false)
        return
    end
    local s = GameEngine.state
    if not s or s.phase ~= 1 then
        overlay_:SetVisible(false)
        return
    end
    local st = s.tutorialStep or 0
    if st < 1 or st > 3 then
        overlay_:SetVisible(false)
        return
    end

    overlay_:SetVisible(true)
    refs.cashPill:SetText(string.format("随身现金 ¥%.0f", s.cash or 0))

    setVis(refs.step1Box, st == 1)
    setVis(refs.step2Box, st == 2)
    setVis(refs.step3Box, st == 3)

    if st == 1 then
        refs.stepTag:SetText("前台登记 1/3 · 实名核验")
        refs.dialogTxt:SetText("「正规正规文明网吧，先刷身份证核验实名。」")
    elseif st == 2 then
        refs.stepTag:SetText("前台登记 2/3 · 首充开卡")
        refs.dialogTxt:SetText("「核验通过！选档首充开卡吧，多充多送。」")
        local affordable = 0
        for _, tc in ipairs(refs.tierCards) do
            local canAfford = (s.cash or 0) >= tc.cfg.cost
            if canAfford then affordable = affordable + 1 end
            tc.card:SetStyle({ opacity = canAfford and 1.0 or 0.42 })
            tc.titleL:SetFontColor(canAfford and UITheme.C.gold or UITheme.C.textDim)
            tc.totalL:SetFontColor(canAfford and UITheme.C.green or UITheme.C.textDim)
        end
        -- 四档全买不起时给出逃生口，避免全屏遮罩把新玩家锁死在教程里
        if refs.skipRechargeBtn then
            refs.skipRechargeBtn:SetVisible(affordable == 0)
        end
        if refs.dialogTxt and affordable == 0 then
            refs.dialogTxt:SetText("「现金不够充卡也没事，先去大厅开机赚点钱再说。」")
        end
    elseif st == 3 then
        refs.stepTag:SetText("前台登记 3/3 · 选区上机")
        refs.dialogTxt:SetText("「卡充好了！点「开机」上机，没钱回前台充。」")
    end
end

return TutorialGuide
