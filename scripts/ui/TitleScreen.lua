-- ============================================================================
-- TitleScreen: 标题页（去身份选择 · 透底霓虹网吧舞台 + 新档开局三幕故事序幕 + 云同步防覆盖）
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local SaveService = require("core/SaveService")
local Audio = require("core/AudioService")
local UpdateNotes = require("data/UpdateNotes")
local GameEngine = require("core/GameEngine")

local TitleScreen = {}

local rootPanel
local refs = {}
local cloudGuardModal
local introModal
local callbacksRef = {}
local introPage_ = 1
local ngPendingStart_ = false

local INTRO_PAGES = {
    {
        stepTag = "序幕 1/3 · 尾款落空",
        placeTag = "18:00 · 南城街头",
        title = "兜里只剩最后 ¥68",
        body = "老板连夜跑路，只剩 ¥68 和一部二手智能机。",
    },
    {
        stepTag = "序幕 2/3 · 落脚网吧",
        placeTag = "巷口 · 极速网吧",
        title = "唯有通宵网吧能翻身",
        body = "日租房 ¥80 住不起，唯有极速网吧能靠电脑搬砖起家。",
    },
    {
        stepTag = "序幕 3/3 · 今晚开工",
        placeTag = "¥68 起点 · 起飞",
        title = "刷图接单，从今晚翻盘",
        body = "出金、护航、代练、组小弟——这 ¥68 就是全部本钱。",
    },
}

local function setVis(w, v)
    if not w then return end
    local show = not not v
    w:SetVisible(show)
    w:SetStyle({ display = show and "flex" or "none" })
end

-- 开局序幕主角立绘舞台（全出血 cover + 底部柔化 + 右下随身现金胶囊）
local IntroHeroStage = UI.Widget:Extend("TitleIntroHeroStage")
function IntroHeroStage:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath("Textures/ui_hd/portraits/avatar_street.png")
end
function IntroHeroStage:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local c = math.min(10, h * 0.10)

    nvgSave(nvg)
    nvgBeginPath(nvg)
    UITheme.TechPath(nvg, x + 1, y + 1, w - 2, h - 2, c)
    nvgFillColor(nvg, nvgRGBA(12, 18, 34, 240))
    nvgFill(nvg)

    nvgIntersectScissor(nvg, x + 2, y + 2, w - 4, h - 4)
    UITheme.DrawImageFit(nvg, self._src, x + 2, y + 2, w - 4, h - 4, 1.0, "cover")

    -- 底部渐隐融合文字卡片
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h * 0.48, w, h * 0.52)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h * 0.48, x, y + h,
        nvgRGBA(10, 14, 28, 0), nvgRGBA(10, 14, 28, 228)))
    nvgFill(nvg)
    nvgRestore(nvg)

    nvgBeginPath(nvg)
    UITheme.TechPath(nvg, x + 0.5, y + 0.5, w - 1, h - 1, c)
    nvgStrokeColor(nvg, nvgRGBA(110, 210, 255, 165))
    nvgStrokeWidth(nvg, 1.2)
    nvgStroke(nvg)
end

local function finishNewGame()
    TitleScreen.CloseIntroStory()
    if callbacksRef.onNewGame then
        callbacksRef.onNewGame("street")
    end
end

local function refreshIntroModal()
    if not introModal then return end
    local p = INTRO_PAGES[introPage_] or INTRO_PAGES[1]
    if refs.introStepLbl then refs.introStepLbl:SetText(p.stepTag) end
    if refs.introPlaceLbl then refs.introPlaceLbl:SetText(p.placeTag) end
    if refs.introTitleLbl then refs.introTitleLbl:SetText(p.title) end
    if refs.introBodyLbl then refs.introBodyLbl:SetText(p.body) end
    if refs.introDotsLbl then
        refs.introDotsLbl:SetText(string.format("第 %d / %d 幕", introPage_, #INTRO_PAGES))
    end
    setVis(refs.introPrevBtn, introPage_ > 1)
    if refs.introNextBtn then
        if introPage_ >= #INTRO_PAGES then
            refs.introNextBtn:SetLabel("推门进网吧（¥68）")
            refs.introNextBtn:SetVariant("gold")
        else
            refs.introNextBtn:SetLabel("继续 ›")
            refs.introNextBtn:SetVariant("cyan")
        end
    end
end

function TitleScreen.OpenIntroStory(pageIdx)
    introPage_ = math.max(1, math.min(#INTRO_PAGES, tonumber(pageIdx) or 1))
    if introModal then
        introModal:SetVisible(true)
        refreshIntroModal()
    end
end

function TitleScreen.CloseIntroStory()
    if introModal then
        introModal:SetVisible(false)
    end
end

function TitleScreen.Build(callbacks)
    callbacksRef = callbacks or {}
    if cache and cache.GetResource then
        pcall(function() cache:GetResource("Texture2D", "Textures/ui_hd/portraits/avatar_street.png") end)
    end

    -- 快捷音乐/音效/排行/设置顶栏（右侧留空避让平台胶囊）
    refs.bgmBtn = UITheme.Button {
        text = "音乐:开", variant = "slate", accent = "cyan", width = 74, height = 32, fontSize = 11.5, paddingHorizontal = 6,
        onClick = function()
            SaveService.prefs.bgmOn = not SaveService.prefs.bgmOn
            SaveService.SavePrefs()
            Audio.ApplyPrefs(SaveService.prefs)
            Audio.Play("wb_click")
            TitleScreen.Refresh()
        end,
    }
    refs.sfxBtn = UITheme.Button {
        text = "音效:开", variant = "slate", accent = "cyan", width = 74, height = 32, fontSize = 11.5, paddingHorizontal = 6,
        onClick = function()
            SaveService.prefs.sfxOn = not SaveService.prefs.sfxOn
            SaveService.SavePrefs()
            Audio.ApplyPrefs(SaveService.prefs)
            Audio.Play("wb_click")
            TitleScreen.Refresh()
        end,
    }
    refs.rankBtn = UI.Panel {
        width = 64, height = 32, paddingHorizontal = 6, gap = 3,
        flexDirection = "row", justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "btn_slate", accent = "gold" },
            UITheme.HDImage { src = "Textures/ui_hd/icons/esports_trophy.png", width = 18, height = 18, flexShrink = 0 },
            UI.Label { text = "排行", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
        },
        onClick = function()
            Audio.Play("wb_click")
            if callbacksRef.onOpenLeaderboard then callbacksRef.onOpenLeaderboard() end
        end,
    }
    refs.settingsDot = UITheme.RedDot { right = -3, top = -3 }
    refs.settingsBtn = UI.Panel {
        width = 34, height = 34, justifyContent = "center", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "visible",
        children = {
            UITheme.NineSlice { preset = "btn_slate", accent = "cyan" },
            UITheme.HDImage { src = "Textures/ui_hd/icons/settings.png", width = 22, height = 22 },
            refs.settingsDot,
        },
        onClick = function()
            Audio.Play("wb_click")
            if callbacksRef.onOpenSettings then callbacksRef.onOpenSettings() end
        end,
    }

    refs.syncLbl = UI.Label {
        text = "存档检测中…", fontSize = 12, color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    refs.continueBtn = UITheme.Button {
        text = "继续游戏", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 42, fontSize = 15,
        onClick = function()
            Audio.Play("wb_click")
            if callbacksRef.onContinue then callbacksRef.onContinue() end
        end,
    }
    refs.newGameBtn = UITheme.Button {
        text = "开始闯荡", variant = "gold", flexGrow = 1.2, flexBasis = 0, height = 42, fontSize = 15,
        onClick = function()
            Audio.Play("wb_click")
            if SaveService.status.hasLocalSave and callbacksRef.onRequestNewGame then
                callbacksRef.onRequestNewGame(function()
                    TitleScreen.Refresh()
                    TitleScreen.OpenIntroStory(1)
                end)
            else
                TitleScreen.OpenIntroStory(1)
            end
        end,
    }

    -- 启动云读取失败防覆盖弹窗（默认隐藏）
    refs.guardMsg = UI.Label {
        text = "云端存档读取失败，为防止新开局覆盖您的云端进度，请重试读取或手动确认开始新档。", -- @ui-gate: allow
        fontSize = 13, color = UITheme.C.text, lineHeight = 1.35, width = "100%", whiteSpace = "normal",
    }
    cloudGuardModal = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdrop, justifyContent = "center", alignItems = "center",
        zIndex = 60,
        children = {
            UI.Panel {
                width = "88%", maxWidth = 340, padding = 16, gap = 12,
                flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    UI.Label { text = "云存档读取失败", fontSize = 18, fontWeight = "bold", color = UITheme.C.red, width = "100%", textAlign = "center" },
                    refs.guardMsg,
                    UI.Row {
                        width = "100%", gap = 10,
                        children = {
                            UITheme.Button {
                                text = "开始新档", variant = "danger", flexGrow = 1, flexBasis = 0, height = 38,
                                onClick = function()
                                    local function doForce()
                                        SaveService.ConfirmForceNewGame()
                                        cloudGuardModal:SetVisible(false)
                                        TitleScreen.Refresh()
                                        TitleScreen.OpenIntroStory(1)
                                    end
                                    if callbacksRef.onRequestForceNewGame then
                                        callbacksRef.onRequestForceNewGame(doForce)
                                    else
                                        doForce()
                                    end
                                end,
                            },
                            UITheme.Button {
                                text = "重试读取", variant = "gold", flexGrow = 1.2, flexBasis = 0, height = 38,
                                onClick = function()
                                    cloudGuardModal:SetVisible(false)
                                    if callbacksRef.onRetryCloud then callbacksRef.onRetryCloud() end
                                end,
                            },
                        },
                    },
                },
            },
        },
    }
    cloudGuardModal:SetVisible(false)

    -- 新档三幕开局故事序幕弹窗（交代为何只剩68元、为何走进极速网吧）
    refs.introStepLbl = UI.Label {
        text = "序幕 1/3 · 尾款落空", fontSize = 12, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local skipBtn = UITheme.Button {
        text = "跳过", variant = "slate", width = 60, height = 28, fontSize = 11.5, paddingHorizontal = 4, flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            finishNewGame()
        end,
    }
    refs.introPlaceLbl = UI.Label {
        text = "傍晚 18:00 · 南城街头", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    local cashBadge = UI.Panel {
        paddingHorizontal = 8, height = 22, justifyContent = "center", alignItems = "center", flexShrink = 0,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "pill", accent = "gold" },
            UI.Label { text = "随身现金 ¥68", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" },
        },
    }
    local heroStage = UI.Panel {
        width = "100%", height = 124, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            IntroHeroStage { position = "absolute", left = 0, top = 0, width = "100%", height = "100%" },
            UI.Row {
                position = "absolute", left = 8, right = 8, bottom = 6, alignItems = "center", gap = 6,
                pointerEvents = "none",
                children = { refs.introPlaceLbl, cashBadge },
            },
        },
    }
    refs.introTitleLbl = UI.Label {
        text = "", fontSize = 14.5, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.introBodyLbl = UI.Label {
        text = "", fontSize = 12, color = UITheme.C.text, lineHeight = 1.48,
        width = "100%", whiteSpace = "normal",
    }
    refs.introDotsLbl = UI.Label {
        text = "第 1 / 3 幕", fontSize = 11, color = UITheme.C.textSub,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.introPrevBtn = UITheme.Button {
        text = "‹ 上一幕", variant = "slate", flexGrow = 0.72, flexBasis = 0, height = 40, fontSize = 13, paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            if introPage_ > 1 then
                introPage_ = introPage_ - 1
                refreshIntroModal()
            end
        end,
    }
    refs.introNextBtn = UITheme.Button {
        text = "继续 ›", variant = "cyan", flexGrow = 1.28, flexBasis = 0, height = 40, fontSize = 14, paddingHorizontal = 6,
        onClick = function()
            Audio.Play("wb_click")
            if introPage_ < #INTRO_PAGES then
                introPage_ = introPage_ + 1
                refreshIntroModal()
            else
                finishNewGame()
            end
        end,
    }

    introModal = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdrop, justifyContent = "center", alignItems = "center",
        zIndex = 65,
        onClick = function() end,
        children = {
            UI.Panel {
                width = "90%", maxWidth = 352, padding = 12, gap = 8,
                flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    UI.Row {
                        width = "100%", height = 30, paddingHorizontal = 2, gap = 6, alignItems = "center",
                        children = { refs.introStepLbl, skipBtn },
                    },
                    heroStage,
                    UI.Panel {
                        width = "100%", padding = 11, gap = 6, flexDirection = "column",
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "cell" },
                            refs.introTitleLbl,
                            refs.introBodyLbl,
                        },
                    },
                    refs.introDotsLbl,
                    UI.Row {
                        width = "100%", height = 40, gap = 8, paddingHorizontal = 2,
                        children = { refs.introPrevBtn, refs.introNextBtn },
                    },
                },
            },
        },
    }
    introModal:SetVisible(false)

    rootPanel = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        pointerEvents = "auto",
        children = {
            UI.SafeAreaView {
                nativeMenuInset = false, width = "100%", height = "100%",
                paddingHorizontal = 14, paddingTop = 8, paddingBottom = 14,
                flexDirection = "column", justifyContent = "space-between",
                children = {
                    -- 顶栏：左侧快捷声音开关 + 排行 + 设置红点（右侧留空避让胶囊）
                    UI.Row {
                        width = "100%", height = 38, alignItems = "center", gap = 6, paddingRight = 92,
                        overflow = "visible",
                        children = {
                            refs.bgmBtn,
                            refs.sfxBtn,
                            refs.rankBtn,
                            refs.settingsBtn,
                        },
                    },
                    -- 标题铭牌（通透展示，下方让出像素风深夜网吧主景）
                    UI.Panel {
                        width = "100%", paddingVertical = 11, paddingHorizontal = 14, gap = 4,
                        flexDirection = "column", alignItems = "center",
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "hud_panel" },
                            UI.Label {
                                text = "网吧搬砖模拟器", fontSize = 26, fontWeight = "bold", color = UITheme.C.gold,
                                width = "100%", textAlign = "center",
                                textStroke = { width = 2, color = "#101428" },
                            },
                            UI.Label {
                                text = "深夜南城 · 兜里68块起家的网吧逆袭路", fontSize = 12, color = UITheme.C.cyan,
                                width = "100%", textAlign = "center",
                            },
                        },
                    },
                    -- 中间留白透出网吧大厅实景动画
                    UI.Panel { flexGrow = 1, pointerEvents = "none", backgroundColor = UITheme.C.transparent },
                    -- 底部操作区
                    UI.Panel {
                        width = "100%", padding = 12, gap = 8, flexDirection = "column",
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "hud_panel" },
                            refs.syncLbl,
                            UI.Row {
                                width = "100%", gap = 10,
                                children = { refs.continueBtn, refs.newGameBtn },
                            },
                        },
                    },
                },
            },
            cloudGuardModal,
            introModal,
        },
    }

    TitleScreen.Refresh()
    return rootPanel
end

function TitleScreen.Refresh()
    if not rootPanel then return end
    local prefs = SaveService.prefs
    refs.bgmBtn:SetLabel(prefs.bgmOn and "音乐:开" or "音乐:关")
    refs.sfxBtn:SetLabel(prefs.sfxOn and "音效:开" or "音效:关")
    refs.settingsDot:SetVisible(UpdateNotes.HasUnread(GameEngine.state, prefs))

    local ng = prefs.ngPlusUnlocked
    local st = SaveService.status
    local canPlay = not st.syncingStartup and not st.needCloudDecision
    refs.continueBtn:SetVisible(st.hasLocalSave)
    refs.continueBtn:SetBtnDisabled(not canPlay)
    refs.newGameBtn:SetBtnDisabled(not canPlay)
    if st.hasLocalSave then
        local sum = SaveService.PeekLocalSummary()
        local contLbl = sum and string.format("▶ 继续(D%d ¥%.0f)", sum.day or 1, sum.cash or 0) or "▶ 继续上次进度"
        refs.continueBtn:SetLabel(contLbl)
        refs.continueBtn:SetVariant("gold")
        refs.newGameBtn:SetVariant("slate")
        refs.newGameBtn:SetLabel(ng and "开启二周目" or "重开新档")
    else
        refs.continueBtn:SetVariant("gold")
        refs.newGameBtn:SetVariant("gold")
        refs.newGameBtn:SetLabel(ng and "开启二周目" or "开始闯荡")
    end

    if st.syncingStartup then
        refs.syncLbl:SetText("正在同步云端存档，请稍候…")
        refs.syncLbl:SetFontColor(UITheme.C.cyan)
    elseif st.needCloudDecision then
        refs.syncLbl:SetText("云存档读取失败，请先确认处理弹窗")
        refs.syncLbl:SetFontColor(UITheme.C.red)
        cloudGuardModal:SetVisible(true)
    else
        cloudGuardModal:SetVisible(false)
        local txt = st.hasLocalSave and ("本地存档：" .. st.localText .. " · 云端：" .. st.cloudText) or ("新玩家就绪 · 云端：" .. st.cloudText)
        refs.syncLbl:SetText(txt)
        refs.syncLbl:SetFontColor(UITheme.C.textSub)
    end
end

function TitleScreen.SetVisible(vis)
    if rootPanel then rootPanel:SetVisible(vis) end
    if not vis then TitleScreen.CloseIntroStory() end
    if vis then TitleScreen.Refresh() end
end

return TitleScreen
