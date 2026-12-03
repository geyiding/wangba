-- ============================================================================
-- TitleScreen: 标题页（出身选择网格 + 启动云同步防覆盖弹窗 + 快捷音画开关 + 设置入口）
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Origins = require("config/Origins")
local SaveService = require("core/SaveService")
local Audio = require("core/AudioService")
local UpdateNotes = require("data/UpdateNotes")
local GameEngine = require("core/GameEngine")

local TitleScreen = {}

local rootPanel
local refs = {}
local selectedOrigin = "street"
local originCards = {}
local cloudGuardModal

-- 出身卡全幅无缝肖像背景（立绘占比 >72%，底部柔化承接身份名与标签）
local OriginPortraitBg = UI.Widget:Extend("OriginPortraitBg")
function OriginPortraitBg:Init(props)
    props = props or {}
    local src = props.src or ""
    props.src = nil
    props.position = "absolute"
    props.left = 2
    props.right = 2
    props.top = 2
    props.height = 98
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
    self._alpha = 1.0
    self._locked = false
end
function OriginPortraitBg:SetSource(src, alpha, locked)
    self._src = UITheme.ResolvePath(src or "")
    self._alpha = alpha or 1.0
    self._locked = not not locked
end
function OriginPortraitBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, self._alpha, "cover")
    if self._locked then
        nvgBeginPath(nvg)
        nvgRect(nvg, l.x, l.y, l.w, l.h)
        nvgFillColor(nvg, nvgRGBA(8, 10, 22, 72))
        nvgFill(nvg)
    end
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y + l.h - 32, l.w, 32)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y + l.h - 32, l.x, l.y + l.h,
        nvgRGBA(12, 16, 30, 0), nvgRGBA(12, 16, 30, 238)))
    nvgFill(nvg)
    nvgRestore(nvg)
end

function TitleScreen.Build(callbacks)
    callbacks = callbacks or {}

    -- 快捷音乐/音效/设置顶栏（右下偏移避开右上角平台胶囊）
    refs.bgmBtn = UITheme.Button {
        text = "音乐:开", variant = "slate", accent = "cyan", width = 88, height = 32, fontSize = 12, paddingHorizontal = 14,
        onClick = function()
            SaveService.prefs.bgmOn = not SaveService.prefs.bgmOn
            SaveService.SavePrefs()
            Audio.ApplyPrefs(SaveService.prefs)
            Audio.Play("wb_click")
            TitleScreen.Refresh()
        end,
    }
    refs.sfxBtn = UITheme.Button {
        text = "音效:开", variant = "slate", accent = "cyan", width = 88, height = 32, fontSize = 12, paddingHorizontal = 14,
        onClick = function()
            SaveService.prefs.sfxOn = not SaveService.prefs.sfxOn
            SaveService.SavePrefs()
            Audio.ApplyPrefs(SaveService.prefs)
            Audio.Play("wb_click")
            TitleScreen.Refresh()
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
            if callbacks.onOpenSettings then callbacks.onOpenSettings() end
        end,
    }

    -- 2×2 出身选择卡片（全出血最大化立绘 >72% 卡面，仅底部叠印名牌与解锁标签）
    local gridChildren = {}
    for i, ori in ipairs(Origins.LIST) do
        local bg = UITheme.NineSlice { preset = (i == 1) and "cell_sel" or "cell" }
        local img = OriginPortraitBg { src = "Textures/" .. ori.portrait }
        local nameLbl = UI.Label {
            text = ori.name, fontSize = 13, fontWeight = "bold", color = UITheme.C.text,
            width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        }
        local tagLbl = UI.Label {
            text = ori.tag, fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold,
            width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
        }
        local card = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 126, paddingHorizontal = 6, paddingBottom = 5, paddingTop = 2,
            flexDirection = "column", alignItems = "center", justifyContent = "flex-end", gap = 1,
            borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
            children = {
                bg,
                img,
                UI.Column {
                    width = "100%", gap = 0, alignItems = "center", pointerEvents = "none",
                    children = { nameLbl, tagLbl },
                },
            },
            onClick = function()
                Audio.Play("wb_click")
                local unlocked = (not ori.ngOnly) or SaveService.prefs.ngPlusUnlocked
                if not unlocked then
                    refs.oriDetail:SetText("【二周目解锁】" .. ori.desc .. " (" .. ori.bonusText .. ")")
                else
                    selectedOrigin = ori.id
                    TitleScreen.Refresh()
                end
            end,
        }
        originCards[i] = { ori = ori, bg = bg, img = img, nameLbl = nameLbl, tagLbl = tagLbl, card = card }
        gridChildren[i] = card
    end

    refs.oriTitle = UI.Label {
        text = "开局身份：精神小伙", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.oriDetail = UI.Label {
        text = "", fontSize = 12, color = UITheme.C.textSub, lineHeight = 1.25,
        width = "100%", whiteSpace = "normal",
    }

    refs.syncLbl = UI.Label {
        text = "存档检测中…", fontSize = 12, color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    refs.continueBtn = UITheme.Button {
        text = "继续游戏", variant = "cyan", flexGrow = 1, flexBasis = 0, height = 40, fontSize = 15,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onContinue then callbacks.onContinue() end
        end,
    }
    refs.newGameBtn = UITheme.Button {
        text = "开始闯荡", variant = "gold", flexGrow = 1.2, flexBasis = 0, height = 40, fontSize = 15,
        onClick = function()
            Audio.Play("wb_click")
            if callbacks.onNewGame then callbacks.onNewGame(selectedOrigin) end
        end,
    }

    -- 启动云读取失败防覆盖弹窗（默认隐藏）
    refs.guardMsg = UI.Label {
        text = "云端存档读取失败，为防止新开局覆盖您的云端进度，请重试读取或手动确认开始新档。",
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
                                    SaveService.ConfirmForceNewGame()
                                    cloudGuardModal:SetVisible(false)
                                    TitleScreen.Refresh()
                                    if callbacks.onNewGame then callbacks.onNewGame(selectedOrigin) end
                                end,
                            },
                            UITheme.Button {
                                text = "重试读取", variant = "gold", flexGrow = 1.2, flexBasis = 0, height = 38,
                                onClick = function()
                                    cloudGuardModal:SetVisible(false)
                                    if callbacks.onRetryCloud then callbacks.onRetryCloud() end
                                end,
                            },
                        },
                    },
                },
            },
        },
    }
    cloudGuardModal:SetVisible(false)

    rootPanel = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        pointerEvents = "auto",
        children = {
            UI.SafeAreaView {
                nativeMenuInset = false, width = "100%", height = "100%",
                paddingHorizontal = 14, paddingTop = 8, paddingBottom = 14,
                flexDirection = "column", justifyContent = "space-between",
                children = {
                    -- 顶栏：左侧快捷声音开关 + 设置红点（右侧留空避让胶囊）
                    UI.Row {
                        width = "100%", height = 38, alignItems = "center", gap = 8, paddingRight = 92,
                        overflow = "visible",
                        children = {
                            refs.bgmBtn,
                            refs.sfxBtn,
                            refs.settingsBtn,
                        },
                    },
                    -- 标题铭牌
                    UI.Panel {
                        width = "100%", paddingVertical = 9, paddingHorizontal = 14, gap = 3,
                        flexDirection = "column", alignItems = "center",
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "hud_panel" },
                            UI.Label {
                                text = "网吧搬砖模拟器", fontSize = 24, fontWeight = "bold", color = UITheme.C.gold,
                                width = "100%", textAlign = "center",
                                textStroke = { width = 2, color = "#101428" },
                            },
                            UI.Label {
                                text = "兜里68块起家 · 从挂壁搬砖哥到网吧传奇老板", fontSize = 11.5, color = UITheme.C.cyan,
                                width = "100%", textAlign = "center",
                            },
                        },
                    },
                    -- 出身选择面板
                    UI.Panel {
                        width = "100%", padding = 10, gap = 6, flexDirection = "column",
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "hud_panel" },
                            refs.oriTitle,
                            UI.Column {
                                width = "100%", gap = 6,
                                children = {
                                    UI.Row { width = "100%", gap = 6, children = { gridChildren[1], gridChildren[2] } },
                                    UI.Row { width = "100%", gap = 6, children = { gridChildren[3], gridChildren[4] } },
                                },
                            },
                            UI.Panel {
                                width = "100%", height = 78, padding = 7, flexDirection = "column",
                                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                                children = {
                                    UITheme.NineSlice { preset = "cell" },
                                    UI.ScrollView {
                                        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true,
                                        children = { refs.oriDetail },
                                    },
                                },
                            },
                        },
                    },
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
    for _, c in ipairs(originCards) do
        local unlocked = (not c.ori.ngOnly) or ng
        local isSel = (c.ori.id == selectedOrigin)
        c.bg:SetPreset(isSel and "cell_sel" or "cell", nil, unlocked and 1.0 or 0.78)
        c.img:SetSource("Textures/" .. c.ori.portrait, unlocked and 1.0 or 0.80, not unlocked)
        c.nameLbl:SetFontColor(unlocked and UITheme.C.text or UITheme.C.textDim)
        c.tagLbl:SetText(unlocked and c.ori.tag or "二周目解锁")
        c.tagLbl:SetFontColor(isSel and UITheme.C.gold or (unlocked and UITheme.C.cyan or UITheme.C.textDim))
        if isSel then
            refs.oriTitle:SetText("开局身份：" .. c.ori.name .. "（¥" .. c.ori.cash .. "）")
            refs.oriDetail:SetText(c.ori.desc .. "\n" .. c.ori.bonusText)
        end
    end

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
    if vis then TitleScreen.Refresh() end
end

return TitleScreen
