-- ============================================================================
-- ModalGrid: 通用高清 3 列网格弹窗（零重建 / 切页签零抖动 / B1 两行固定详情区）
--   * 预创建最多 4 个分类页签 + 9 个 3×3 网格格位 + 2 行固定高详情条 + 横排底部动作按钮
--   * 格内只放：大图（占主体 ≥60%）+ 短名（≤6字）+ 单一核心数值/状态
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local ModalGrid = {}

local MAX_TABS = 4
local MAX_CELLS = 9

-- 格位全幅大图控件（占比 >65%，立绘类自动 cover 铺满，道具图标居中放大并带底渐隐承接文字）
local GridCellArt = UI.Widget:Extend("ModalGridCellArt")
function GridCellArt:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 2
    props.right = 2
    props.top = 2
    props.height = 70
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = ""
    self._alpha = 1.0
    self._mode = "contain"
end
function GridCellArt:SetSource(src, alpha, fitMode)
    self._src = UITheme.ResolvePath(src or "")
    self._alpha = alpha or 1.0
    if fitMode then
        self._mode = fitMode
    else
        self._mode = (tostring(src):find("portraits/") ~= nil) and "cover" or "contain"
    end
end
function GridCellArt:Render(nvg)
    if not self._src or self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, l.x, l.y, l.w, l.h)
    if self._mode == "cover" then
        UITheme.DrawImageFit(nvg, self._src, l.x, l.y, l.w, l.h, self._alpha, "cover")
    else
        UITheme.DrawImageFit(nvg, self._src, l.x + 6, l.y + 3, l.w - 12, l.h - 10, self._alpha, "contain")
    end
    nvgBeginPath(nvg)
    nvgRect(nvg, l.x, l.y + l.h - 22, l.w, 22)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y + l.h - 22, l.x, l.y + l.h,
        nvgRGBA(12, 16, 30, 0), nvgRGBA(12, 16, 30, 215)))
    nvgFill(nvg)
    nvgRestore(nvg)
end

local overlay
local refs = {}
local tabBtns = {}
local cells = {}
local curSpec = nil
local curTabIdx = 1
local curSel = 1

local function getActiveItems()
    if not curSpec then return {} end
    if curSpec.tabs and #curSpec.tabs > 0 then
        local tab = curSpec.tabs[curTabIdx] or curSpec.tabs[1]
        return tab and (type(tab.items) == "function" and tab.items() or tab.items) or {}
    end
    return type(curSpec.items) == "function" and curSpec.items() or (curSpec.items or {})
end

local function refreshModal()
    if not curSpec or not overlay then return end
    refs.title:SetText(curSpec.title or "")
    refs.closeBtn:SetVisible(not curSpec.noClose)

    -- 页签栏（无页签时展示副标题摘要条，保证固定高度 0 像素跳变）
    if curSpec.tabs and #curSpec.tabs > 0 then
        if refs.tabRow then refs.tabRow:SetStyle({ gap = (#curSpec.tabs == 4) and 4 or 6 }) end
        refs.subNote:SetVisible(false)
        for i = 1, MAX_TABS do
            local t = curSpec.tabs[i]
            if t then
                tabBtns[i]:SetVisible(true)
                tabBtns[i]:SetLabel(t.label)
                tabBtns[i]:SetVariant(i == curTabIdx and "cyan" or "slate")
            else
                tabBtns[i]:SetVisible(false)
            end
        end
    else
        for i = 1, MAX_TABS do tabBtns[i]:SetVisible(false) end
        refs.subNote:SetVisible(true)
        local subTxt = type(curSpec.subtitle) == "function" and curSpec.subtitle() or (curSpec.subtitle or "")
        refs.subNote:SetText(subTxt)
    end

    local items = getActiveItems()
    if curSel > #items then curSel = math.max(1, #items) end
    if #items == 0 then curSel = 0 end

    for i = 1, MAX_CELLS do
        local it = items[i]
        local c = cells[i]
        if it then
            c._empty = false
            c.root:SetVisible(true)
            c.bg:SetVisible(true)
            c.img:SetVisible(true)
            c.name:SetVisible(true)
            c.num:SetVisible(true)
            local isSel = (i == curSel)
            c.bg:SetPreset(isSel and "cell_sel" or "cell", nil, it.disabled and 0.65 or 1.0)
            c.img:SetSource("Textures/" .. (it.icon or "ui_hd/icons/nav_work.png"), it.disabled and 0.50 or 1.0, it.fitMode)
            c.name:SetText(UITheme.Utf8Trunc(it.name or "", 6))
            c.name:SetFontColor(it.disabled and UITheme.C.textDim or UITheme.C.text)
            c.num:SetText(it.num or "")
            c.num:SetFontColor(it.disabled and UITheme.C.textDim or (it.numColor or UITheme.C.gold))
        else
            -- 透明占位保持 3 等分网格列宽不变，绝不拉伸同行卡片
            c._empty = true
            c.root:SetVisible(true)
            c.bg:SetVisible(false)
            c.img:SetVisible(false)
            c.name:SetVisible(false)
            c.num:SetVisible(false)
        end
    end

    local sel = (curSel > 0) and items[curSel] or nil
    if sel then
        refs.detIcon:SetVisible(true)
        refs.detIcon:SetSource("Textures/" .. (sel.icon or "ui_hd/icons/nav_work.png"))
        refs.detTitle:SetText(sel.title or sel.name or "")
        refs.detTag:SetText(sel.fx or "")
        local bodyTxt = sel.desc or ""
        if sel.note and sel.note ~= "" then
            bodyTxt = bodyTxt .. "\n" .. sel.note
        end
        refs.detDesc:SetText(bodyTxt)
        refs.okBtn:SetLabel(sel.action or curSpec.okText or "确定")
        refs.okBtn:SetBtnDisabled(not not sel.disabled)
        refs.okBtn:SetVariant(sel.disabled and "slate" or "gold")
    else
        refs.detIcon:SetVisible(false)
        refs.detTitle:SetText("暂无可选项")
        refs.detTag:SetText("")
        refs.detDesc:SetText(curSpec.emptyText or "当前分类暂无项目")
        refs.okBtn:SetLabel("确定")
        refs.okBtn:SetBtnDisabled(true)
    end

    local secTxt = curSpec.secText or (curSpec.noClose and "算了" or "关闭")
    if sel and sel.secAction then secTxt = sel.secAction end
    refs.secBtn:SetLabel(secTxt)
end

function ModalGrid.Build()
    refs.title = UI.Label { text = "", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.closeBtn = UITheme.Button {
        text = "×", variant = "slate", accent = "cyan", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            ModalGrid.Close()
        end,
    }

    local tabChildren = {}
    for i = 1, MAX_TABS do
        tabBtns[i] = UITheme.Button {
            text = "页签", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 32, fontSize = 13, paddingBottom = 2,
            onClick = function()
                Audio.Play("wb_click")
                curTabIdx = i
                curSel = 1
                refreshModal()
            end,
        }
        tabChildren[i] = tabBtns[i]
    end
    refs.subNote = UI.Label {
        text = "", fontSize = 12, color = UITheme.C.cyan,
        width = "100%", textAlign = "left", whiteSpace = "nowrap", overflow = "hidden",
    }
    tabChildren[MAX_TABS + 1] = refs.subNote

    -- 3×3 网格格位（固定 300px 高度区，3行×96px + 2×6px）
    local gridRows = {}
    for r = 1, 3 do
        local rowCols = {}
        for col = 1, 3 do
            local idx = (r - 1) * 3 + col
            local bg = UITheme.NineSlice { preset = "cell" }
            local img = GridCellArt {}
            local name = UI.Label { text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.text, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
            local num = UI.Label { text = "", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.gold, width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden" }
            local cObj = { _empty = false }
            local cell = UI.Panel {
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 96, paddingHorizontal = 5, paddingBottom = 4, paddingTop = 2,
                flexDirection = "column", alignItems = "center", justifyContent = "flex-end", gap = 1,
                borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
                transition = "scale 0.08s easeOut",
                children = {
                    bg, img,
                    UI.Column { width = "100%", gap = 0, alignItems = "center", pointerEvents = "none", children = { name, num } },
                },
                onPointerDown = function(_, w) if not cObj._empty then w:SetStyle({ scale = 0.96 }) end end,
                onPointerUp = function(_, w) w:SetStyle({ scale = 1.0 }) end,
                onPointerLeave = function(_, w) w:SetStyle({ scale = 1.0 }) end,
                onClick = function()
                    if cObj._empty then return end
                    Audio.Play("wb_click")
                    curSel = idx
                    refreshModal()
                end,
            }
            cObj.root = cell
            cObj.bg = bg
            cObj.img = img
            cObj.name = name
            cObj.num = num
            cells[idx] = cObj
            rowCols[col] = cell
        end
        gridRows[r] = UI.Row { width = "100%", height = 96, gap = 6, children = rowCols }
    end

    -- B1 固定高度两行详情区（首行图标+标题+短效，次行 100% 宽 ScrollView）
    refs.detIcon = UITheme.HDImage { src = "", width = 26, height = 26 }
    refs.detTitle = UI.Label { text = "", fontSize = 13, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.detTag = UI.Label { text = "", fontSize = 11, color = UITheme.C.green, whiteSpace = "nowrap", overflow = "hidden" }
    refs.detDesc = UI.Label { text = "", fontSize = 12, color = UITheme.C.textSub, lineHeight = 1.32, width = "100%", whiteSpace = "normal" }

    refs.secBtn = UITheme.Button {
        text = "关闭", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 14,
        onClick = function()
            Audio.Play("wb_click")
            if curSpec and curSpec.onSecondary then
                local items = getActiveItems()
                local keep = curSpec.onSecondary(curSel, items[curSel], curTabIdx)
                if keep then refreshModal() else ModalGrid.Close() end
            else
                ModalGrid.Close()
            end
        end,
    }
    refs.okBtn = UITheme.Button {
        text = "确定", variant = "gold", flexGrow = 1.6, flexBasis = 0, height = 38, fontSize = 14,
        onClick = function()
            local items = getActiveItems()
            local sel = (curSel > 0) and items[curSel] or nil
            if not sel or sel.disabled or not curSpec or not curSpec.onConfirm then return end
            local keep = curSpec.onConfirm(curSel, sel, curTabIdx)
            if keep then
                refreshModal()
            else
                ModalGrid.Close()
            end
        end,
    }

    overlay = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdrop, justifyContent = "center", alignItems = "center",
        zIndex = 50,
        onClick = function()
            if curSpec and not curSpec.noClose then ModalGrid.Close() end
        end,
        children = {
            UI.Panel {
                width = 348, height = 538, padding = 12, gap = 6,
                flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    UI.Row { width = "100%", height = 32, alignItems = "center", gap = 8, children = { refs.title, refs.closeBtn } },
                    (function()
                        refs.tabRow = UI.Row { width = "100%", height = 32, alignItems = "center", gap = 6, children = tabChildren }
                        return refs.tabRow
                    end)(),
                    UI.Column { width = "100%", height = 300, gap = 6, flexShrink = 0, children = gridRows },
                    UI.Panel {
                        width = "100%", height = 88, paddingHorizontal = 8, paddingVertical = 6, gap = 4,
                        flexDirection = "column", flexShrink = 0,
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UITheme.NineSlice { preset = "cell" },
                            UI.Row { width = "100%", height = 26, alignItems = "center", gap = 6, children = { refs.detIcon, refs.detTitle, refs.detTag } },
                            UI.ScrollView { width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, scrollY = true, children = { refs.detDesc } },
                        },
                    },
                    UI.Row { width = "100%", height = 38, gap = 10, children = { refs.secBtn, refs.okBtn } },
                },
            },
        },
    }
    overlay:SetVisible(false)
    return overlay
end

function ModalGrid.Open(spec)
    curSpec = spec
    curTabIdx = spec.tabIdx or 1
    curSel = spec.sel or 1
    if overlay then
        refreshModal()
        overlay:SetVisible(true)
    end
end

function ModalGrid.Refresh()
    if curSpec and overlay and overlay:IsVisible() then
        refreshModal()
    end
end

function ModalGrid.Close()
    curSpec = nil
    if overlay then overlay:SetVisible(false) end
end

function ModalGrid.IsOpen()
    return curSpec ~= nil and overlay ~= nil and overlay:IsVisible()
end

return ModalGrid
