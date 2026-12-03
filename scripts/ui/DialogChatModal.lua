-- ============================================================================
-- DialogChatModal: 面对面沉浸对话互动弹窗（大型角色立绘 + 对话气泡 + 玩家回答选项）
--   * 取代单调的「一句飘字提示」，让前台苏晚晴与邻桌熟人拥有真实代入感交流
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local DialogChatModal = {}

local overlay_ = nil
local isOpen_ = false
local curSpec = nil
local replied_ = false

local refs = {
    portrait = nil,
    nameLbl = nil,
    roleLbl = nil,
    npcBubble = nil,
    meBubbleWrap = nil,
    meBubble = nil,
    replyBubbleWrap = nil,
    replyBubble = nil,
    outcomeLbl = nil,
    choiceBtns = {},
    choicesBox = nil,
    closeBtn = nil,
}

local DialogHero = UI.Widget:Extend("DialogChatHero")
function DialogHero:Init(props)
    props = props or {}
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = ""
end
function DialogHero:SetSource(src)
    self._src = UITheme.ResolvePath(src or "")
end
function DialogHero:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h
    local c = math.min(8, h * 0.14)
    nvgSave(nvg)
    nvgBeginPath(nvg)
    UITheme.TechPath(nvg, x + 1, y + 1, w - 2, h - 2, c)
    local img = self._src ~= "" and UITheme.LoadHDImage(nvg, self._src) or nil
    if img then
        local sz = math.max(h - 2, 132)
        local pat = nvgImagePattern(nvg, x + 1, y + 1, sz, sz, 0, img.handle, 0.98)
        nvgFillPaint(nvg, pat)
        nvgFill(nvg)
        local fx0 = x + sz * 0.72
        local fx1 = x + sz + 14
        nvgBeginPath(nvg)
        UITheme.TechPath(nvg, x + 1, y + 1, w - 2, h - 2, c)
        nvgFillPaint(nvg, nvgLinearGradient(nvg, fx0, y, fx1, y,
            nvgRGBA(12, 18, 34, 0), nvgRGBA(12, 18, 34, 200)))
        nvgFill(nvg)
    else
        nvgFillColor(nvg, nvgRGBA(16, 22, 42, 235))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

local function setVis(w, v)
    if not w then return end
    w:SetVisible(v)
    w:SetStyle({ display = v and "flex" or "none" })
end

function DialogChatModal.Build()
    refs.portrait = DialogHero { position = "absolute", left = 0, top = 0, width = "100%", height = "100%" }
    refs.nameLbl = UI.Label { text = "苏晚晴", fontSize = 15, fontWeight = "bold", color = UITheme.C.gold, whiteSpace = "nowrap" }
    refs.roleLbl = UI.Label { text = "极速网吧前台", fontSize = 11, color = UITheme.C.cyan, whiteSpace = "nowrap" }

    refs.npcBubble = UI.Label { text = "", fontSize = 12, color = UITheme.C.text, lineHeight = 1.4, width = "100%", whiteSpace = "normal" }
    refs.meBubble = UI.Label { text = "", fontSize = 11.5, color = { 220, 255, 232, 255 }, lineHeight = 1.38, width = "100%", whiteSpace = "normal" }
    refs.replyBubble = UI.Label { text = "", fontSize = 12, color = UITheme.C.text, lineHeight = 1.4, width = "100%", whiteSpace = "normal" }
    refs.outcomeLbl = UI.Label { text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.green, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }

    refs.meBubbleWrap = UI.Panel {
        width = "92%", alignSelf = "flex-end", padding = 9, borderRadius = 8,
        borderWidth = 0, backgroundColor = { 22, 88, 66, 232 },
        children = { refs.meBubble },
    }
    refs.replyBubbleWrap = UI.Panel {
        width = "92%", alignSelf = "flex-start", padding = 9, borderRadius = 8,
        borderWidth = 0, backgroundColor = { 24, 34, 58, 238 },
        children = { refs.replyBubble },
    }

    local choiceBtns = {}
    for i = 1, 3 do
        local idx = i
        choiceBtns[i] = UITheme.Button {
            text = "选项" .. i, variant = (i == 1) and "gold" or "cyan",
            width = "100%", height = 34, fontSize = 11.5, paddingHorizontal = 8,
            onClick = function()
                if replied_ or not curSpec or not curSpec.choices then return end
                local ch = curSpec.choices[idx]
                if not ch then return end
                replied_ = true
                Audio.Play("wb_click")
                refs.meBubble:SetText("你：「" .. (ch.text or "") .. "」")
                refs.replyBubble:SetText((curSpec.name or "对方") .. "：「" .. (ch.reply or "") .. "」")
                setVis(refs.meBubbleWrap, true)
                setVis(refs.replyBubbleWrap, true)
                setVis(refs.choicesBox, false)
                setVis(refs.closeBtn, true)

                local outcomeTxt = nil
                if curSpec.onChoose then
                    outcomeTxt = curSpec.onChoose(ch, idx)
                end
                if outcomeTxt and outcomeTxt ~= "" then
                    refs.outcomeLbl:SetText(outcomeTxt)
                    setVis(refs.outcomeLbl, true)
                end
            end,
        }
        refs.choiceBtns[i] = choiceBtns[i]
    end

    refs.choicesBox = UI.Column { width = "100%", gap = 6, children = choiceBtns }
    refs.closeBtn = UITheme.Button {
        text = "结束对话", variant = "gold", width = "100%", height = 38, fontSize = 13.5,
        onClick = function()
            Audio.Play("wb_click")
            DialogChatModal.Close()
        end,
    }

    local card = UI.Panel {
        width = 348, padding = 10, gap = 8,
        flexDirection = "column", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            UI.Panel {
                width = "100%", height = 148, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    UITheme.NineSlice { preset = "cell", accent = "cyan" },
                    refs.portrait,
                    UI.Column {
                        position = "absolute", left = 136, right = 8, top = 12, bottom = 10,
                        justifyContent = "center", gap = 4,
                        children = {
                            refs.nameLbl,
                            refs.roleLbl,
                            UI.Label { text = "面对面交谈中 · 选一句搭话", fontSize = 10, color = UITheme.C.textSub, whiteSpace = "nowrap" },
                        },
                    },
                    UI.Panel {
                        position = "absolute", right = 6, top = 6, width = 26, height = 24,
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.Button {
                                text = "×", variant = "slate", width = 26, height = 24, fontSize = 13, paddingHorizontal = 0,
                                onClick = function() Audio.Play("wb_click"); DialogChatModal.Close() end,
                            },
                        },
                    },
                },
            },
            UI.Panel {
                width = "92%", alignSelf = "flex-start", padding = 9, borderRadius = 8,
                borderWidth = 0, backgroundColor = { 24, 34, 58, 238 },
                children = { refs.npcBubble },
            },
            refs.meBubbleWrap,
            refs.replyBubbleWrap,
            refs.outcomeLbl,
            refs.choicesBox,
            refs.closeBtn,
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, right = 0, bottom = 0, zIndex = 62,
        backgroundColor = UITheme.C.backdrop,
        justifyContent = "center", alignItems = "center",
        onClick = function()
            if replied_ then DialogChatModal.Close() end
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    setVis(refs.meBubbleWrap, false)
    setVis(refs.replyBubbleWrap, false)
    setVis(refs.outcomeLbl, false)
    setVis(refs.closeBtn, false)
    return overlay_
end

function DialogChatModal.Open(spec)
    if not overlay_ or not spec then return end
    curSpec = spec
    replied_ = false
    isOpen_ = true

    local pPath = spec.portrait or "portraits/npc_suwanqing.png"
    if not pPath:find("ui_hd/") then pPath = "ui_hd/" .. pPath end
    refs.portrait:SetSource("Textures/" .. pPath)
    refs.nameLbl:SetText(spec.name or "苏晚晴")
    refs.roleLbl:SetText(spec.role or "")
    refs.npcBubble:SetText((spec.name or "对方") .. "：「" .. (spec.npcLine or "") .. "」")

    setVis(refs.meBubbleWrap, false)
    setVis(refs.replyBubbleWrap, false)
    setVis(refs.outcomeLbl, false)
    setVis(refs.closeBtn, false)
    setVis(refs.choicesBox, true)

    local chs = spec.choices or {}
    for i = 1, 3 do
        if chs[i] then
            refs.choiceBtns[i]:SetLabel(chs[i].text or ("选项" .. i))
            setVis(refs.choiceBtns[i], true)
        else
            setVis(refs.choiceBtns[i], false)
        end
    end

    overlay_:SetVisible(true)
end

function DialogChatModal.Close()
    isOpen_ = false
    if overlay_ then overlay_:SetVisible(false) end
end

function DialogChatModal.IsOpen()
    return isOpen_
end

return DialogChatModal
