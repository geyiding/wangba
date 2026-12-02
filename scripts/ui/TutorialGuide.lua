-- ============================================================================
-- TutorialGuide: 开局自带老友「阿杰」渐进式新手教学 + 后期解锁分阶段提示
--   * 非阻断底部悬浮卡（zIndex=48），打开任意弹窗时自动让位隐藏
--   * Day 1 聚焦 5 步核心开局玩法；后期新章/工作室/盘店/老板篇解锁时再分别提示一次
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local Audio = require("core/AudioService")

local TutorialGuide = {}

local rootCard_ = nil
local refs = {}
local lastKey_ = nil

local AjiePortrait = UI.Widget:Extend("TutorialAjiePortrait")
function AjiePortrait:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath("Textures/ui_hd/portraits/buddy_ajie.png")
end
function AjiePortrait:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    UITheme.DrawNineSlice(nvg, "cell", l.x, l.y, l.w, l.h, nil, 1)
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x + 2, l.y + 2, l.w - 4, l.h - 4)
    UITheme.DrawImageFit(nvg, self._src, l.x + 2, l.y + 2, l.w - 4, l.h - 4, 1.0, "cover")
    nvgRestore(nvg)
end

local STEPS = {
    [1] = {
        tag = "新手向导 1/5",
        text = "点「大厅区·在座」或「开工」即可打开电脑赚钱！",
        btn = "下一步",
    },
    [2] = {
        tag = "新手向导 2/5",
        text = "各游戏掉不同币且汇价不同，挑高价进还能多开挂机！",
        btn = "下一步",
    },
    [3] = {
        tag = "新手向导 3/5",
        text = "状态太低接不了活！点「前台·苏晚晴」或「吧台」补给。",
        btn = "下一步",
    },
    [4] = {
        tag = "新手向导 4/5",
        text = "刷到币后在电脑点「去出金」变现，23点办包夜更省钱！",
        btn = "下一步",
    },
    [5] = {
        tag = "新手向导 5/5",
        text = "右「手机」联老妈熟人，「邻桌」找我组队效率+18%！",
        btn = "完成引导",
    },
}

local PROGRESSIVE_TIPS = {
    ch2_unlock = {
        tag = "Ch2 新玩法解锁",
        text = "解锁「代练/陪玩/传世/养号」，出门能买外设和租房啦！",
    },
    ch3_studio = {
        tag = "Ch3 小工作室开启",
        text = "右侧可进「工作室」，买二手机雇挂壁哥帮你自动打金！",
    },
    ch4_pandian = {
        tag = "Ch4 盘店机会",
        text = "老王在「手机」找你谈盘店，先做完4项尽调再压价！",
    },
    phase2_boss = {
        tag = "老板篇指引",
        text = "恭喜当老板！先看「管理」调价招人，营业点场景收金币！",
    },
}

local function getActiveTip(s)
    if not s or not s.p1 then return nil end
    if s.phase == 1 and (s.tutorialStep or 0) >= 1 and (s.tutorialStep or 0) <= 5 then
        local st = s.tutorialStep
        -- 当玩家实机推进关键状态时自动贴合下一步
        if st == 1 and (s.p1.activity ~= nil or #(s.p1.windows or {}) > 0) then
            s.tutorialStep = 2
            st = 2
        end
        if st == 2 and (s.p1.gold or 0) >= 0.5 then
            s.tutorialStep = 3
            st = 3
        end
        return "step_" .. st, STEPS[st], true, st
    end

    local seen = s.p1.seenTips or {}
    s.p1.seenTips = seen
    if s.phase == 2 and not seen.phase2_boss then
        return "phase2_boss", PROGRESSIVE_TIPS.phase2_boss, false, "phase2_boss"
    elseif s.phase == 1 and (s.chapter >= 4 or (s.pandian and s.pandian.unlocked)) and not seen.ch4_pandian then
        return "ch4_pandian", PROGRESSIVE_TIPS.ch4_pandian, false, "ch4_pandian"
    elseif s.phase == 1 and (s.chapter >= 3 or (s.studio and s.studio.unlocked)) and not seen.ch3_studio then
        return "ch3_studio", PROGRESSIVE_TIPS.ch3_studio, false, "ch3_studio"
    elseif s.phase == 1 and s.chapter >= 2 and not seen.ch2_unlock then
        return "ch2_unlock", PROGRESSIVE_TIPS.ch2_unlock, false, "ch2_unlock"
    end
    return nil
end

function TutorialGuide.Build(onChanged)
    refs.title = UI.Label {
        text = "阿杰 · 新手向导 1/5", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.skipBtn = UITheme.Button {
        text = "跳过", variant = "slate", accent = "cyan", width = 44, height = 20, fontSize = 9.5, paddingHorizontal = 2,
        onClick = function()
            Audio.Play("wb_click")
            local s = GameEngine.state
            if s then
                s.tutorialStep = 0
                if s.p1 then
                    s.p1.seenTips = s.p1.seenTips or {}
                    local key, _, isStep, payload = getActiveTip(s)
                    if key and not isStep and payload then s.p1.seenTips[payload] = true end
                end
                State.Bump(s)
            end
            TutorialGuide.Refresh(false)
            if onChanged then onChanged() end
        end,
    }
    refs.body = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.text, lineHeight = 1.25,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "normal",
    }
    refs.nextBtn = UITheme.Button {
        text = "下一步", variant = "cyan", width = 66, height = 24, fontSize = 10, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            local s = GameEngine.state
            if not s then return end
            local _, _, isStep, payload = getActiveTip(s)
            if isStep then
                if payload >= 5 then
                    s.tutorialStep = 0
                    State.Toast("新手向导完成！按自己节奏稳步攒钱搬砖吧")
                else
                    s.tutorialStep = payload + 1
                end
            elseif payload and s.p1 then
                s.p1.seenTips = s.p1.seenTips or {}
                s.p1.seenTips[payload] = true
            end
            State.Bump(s)
            TutorialGuide.Refresh(false)
            if onChanged then onChanged() end
        end,
    }

    rootCard_ = UI.Panel {
        position = "absolute", left = 10, right = 10, bottom = 122, height = 84,
        paddingHorizontal = 7, paddingVertical = 6, gap = 8,
        flexDirection = "row", alignItems = "center", zIndex = 48,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            AjiePortrait { width = 66, height = 68, flexShrink = 0 },
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = "100%", gap = 2, justifyContent = "space-between",
                children = {
                    UI.Row { width = "100%", height = 20, alignItems = "center", gap = 4, children = { refs.title, refs.skipBtn } },
                    UI.Row { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, alignItems = "center", gap = 6, children = { refs.body, refs.nextBtn } },
                },
            },
        },
    }
    rootCard_:SetVisible(false)
    return rootCard_
end

function TutorialGuide.IsVisible()
    return rootCard_ ~= nil and rootCard_:IsVisible()
end

function TutorialGuide.Refresh(anyModalOpen)
    if not rootCard_ then return end
    if GameEngine.mode ~= "playing" or anyModalOpen or State.runtime.activeEvent then
        rootCard_:SetVisible(false)
        return
    end
    local s = GameEngine.state
    local key, spec = getActiveTip(s)
    if not key or not spec then
        rootCard_:SetVisible(false)
        return
    end
    if lastKey_ ~= key then
        lastKey_ = key
        refs.title:SetText("阿杰 · " .. (spec.tag or "贴心提示"))
        refs.body:SetText(spec.text or "")
        refs.nextBtn:SetLabel(spec.btn or "知道了")
        refs.skipBtn:SetVisible(key:sub(1, 5) == "step_")
    end
    rootCard_:SetVisible(true)
end

return TutorialGuide
