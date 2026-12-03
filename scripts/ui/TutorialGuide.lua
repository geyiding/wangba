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

-- 前台苏晚晴大型高清立绘舞台（人物居中偏上铺满，底部自然融入深蓝对话框）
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
    local c = math.min(10, h * 0.08)

    nvgSave(nvg)
    nvgBeginPath(nvg)
    UITheme.TechPath(nvg, x + 1, y + 1, w - 2, h - 2, c)
    nvgFillColor(nvg, nvgRGBA(12, 18, 34, 245))
    nvgFill(nvg)

    local img = UITheme.LoadHDImage(nvg, self._src)
    if img then
        nvgIntersectScissor(nvg, x + 2, y + 2, w - 4, h - 4)
        local imgW = math.max(h * 1.15, w * 0.72)
        local imgX = x + (w - imgW) * 0.5
        local pat = nvgImagePattern(nvg, imgX, y + 2, imgW, imgW, 0, img.handle, 1.0)
        nvgBeginPath(nvg)
        nvgRect(nvg, x + 2, y + 2, w - 4, h - 4)
        nvgFillPaint(nvg, pat)
        nvgFill(nvg)
    end

    -- 底部渐隐融合对话框
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h * 0.55, w, h * 0.45)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h * 0.55, x, y + h,
        nvgRGBA(10, 14, 28, 0), nvgRGBA(10, 14, 28, 242)))
    nvgFill(nvg)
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
                text = "🪪 递上身份证 · 确认已成年", variant = "gold",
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
    refs.step2Box = UI.Column {
        width = "100%", gap = 6,
        children = {
            UI.Row { width = "100%", height = 74, gap = 6, children = row1Kids },
            UI.Row { width = "100%", height = 74, gap = 6, children = row2Kids },
        },
    }

    -- Step 3：各区网费差异说明 + 前往开机
    refs.step3Box = UI.Column {
        width = "100%", gap = 8,
        children = {
            UI.Row {
                width = "100%", height = 74, gap = 6,
                children = {
                    makeZoneMiniCard("大厅普通区", "¥4/小时", "最实惠·可单机", UITheme.C.cyan),
                    makeZoneMiniCard("高刷电竞区", "¥7/小时", "高效率·支持双开", UITheme.C.neonPink),
                    makeZoneMiniCard("静音包厢区", "¥12/小时", "私密防盗·心情↑", UITheme.C.gold),
                },
            },
            UITheme.Button {
                text = "明白，去大厅选台机子开机！", variant = "gold",
                width = "100%", height = 42, fontSize = 14,
                onClick = function()
                    GameEngine.FinishOnboardingTalk()
                    TutorialGuide.Refresh(false)
                    if onChangedCb then onChangedCb() end
                end,
            },
        },
    }

    local card = UI.Panel {
        width = "92%", padding = 10, gap = 8,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            -- 上方超大苏晚晴立绘舞台
            UI.Panel {
                width = "100%", height = 196, flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell", accent = "magenta" },
                    SuHeroStage { width = "100%", height = "100%" },
                    UI.Row {
                        position = "absolute", left = 10, right = 10, bottom = 8,
                        alignItems = "center", justifyContent = "space-between",
                        children = {
                            UI.Column {
                                gap = 1,
                                children = {
                                    UI.Label { text = "苏晚晴 · 极速网吧前台", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
                                    refs.stepTag,
                                },
                            },
                            UI.Panel {
                                height = 26, paddingHorizontal = 10, justifyContent = "center", alignItems = "center",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                children = { UITheme.NineSlice { preset = "pill" }, refs.cashPill },
                            },
                        },
                    },
                },
            },
            -- 中部宽敞高对比对话框
            UI.Panel {
                width = "100%", minHeight = 96, padding = 12,
                flexDirection = "column", justifyContent = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "hud_panel" },
                    refs.dialogTxt,
                },
            },
            -- 下部交互选择区
            refs.step1Box,
            refs.step2Box,
            refs.step3Box,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, right = 0, bottom = 0, zIndex = 58,
        backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function() end,
        children = { card },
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
        refs.dialogTxt:SetText(
            "苏晚晴抬头看了你一眼，指了指收银台的读卡器：\n「欢迎来极速网吧！我们是正规禁烟网吧，先递身份证扫一下确认成年，才能给你开上网卡哟。」"
        )
    elseif st == 2 then
        refs.stepTag:SetText("前台登记 2/3 · 首充开卡")
        refs.dialogTxt:SetText(
            "苏晚晴把身份证递回给你，顺手亮出吧台优惠牌：\n「身份没问题！兜里一共带了 ¥" .. tostring(math.floor(s.cash or 68)) ..
            " 吧？记得留点买泡面的现金，充得越多网费送得越多，以后上网费都直接从这张卡里扣哦！」"
        )
        for _, tc in ipairs(refs.tierCards) do
            local canAfford = (s.cash or 0) >= tc.cfg.cost
            tc.card:SetStyle({ opacity = canAfford and 1.0 or 0.42 })
            tc.titleL:SetFontColor(canAfford and UITheme.C.gold or UITheme.C.textDim)
            tc.totalL:SetFontColor(canAfford and UITheme.C.green or UITheme.C.textDim)
        end
    elseif st == 3 then
        refs.stepTag:SetText("前台登记 3/3 · 选区与开机")
        refs.dialogTxt:SetText(
            string.format(
                "苏晚晴把充好的上网卡推到你面前（卡内 ¥%.0f，剩现金 ¥%.0f）：\n「大厅 ¥4/h 最实惠，电竞区和包厢贵一些但机器猛。待会点下方高亮的「开机」自己挑区刷卡上机就行！卡里没钱了随时回前台充。」",
                s.p1.cardBalance or 0, s.cash or 0
            )
        )
    end
end

return TutorialGuide
