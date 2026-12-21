-- ============================================================================
-- ModalGrid: 通用高清 3 列网格弹窗（零重建 / 切页签零抖动 / 主从纯图网格）
--   * 预创建最多 4 个分类页签 + 9 个 3×3 纯图格位 + 2 行固定高详情底座 + 横排底部动作按钮
--   * 上方格内 100% 纯图 0 行文字（图占格 >=85%），名称/价格/状态全部落在下方详情底座
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")
local ModalNav = require("ui/ModalNav")

local ModalGrid = {}

local MAX_TABS = 4
local MAX_CELLS = 9

-- 格位全幅大图控件（占格 ≥88%，100% 纯图零文字，状态以微标图形呈现）
local GridCellArt = UI.Widget:Extend("ModalGridCellArt")
function GridCellArt:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.right = 0
    props.top = 0
    props.bottom = 0
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = ""
    self._alpha = 1.0
    self._mode = "contain"
    self._collected = false
    self._locked = false
end
function GridCellArt:SetSource(src, alpha, fitMode, collected, locked)
    self._src = UITheme.ResolvePath(src or "")
    self._alpha = alpha or 1.0
    self._collected = (collected == true)
    self._locked = (locked == true)
    if fitMode then
        self._mode = fitMode
    else
        local lower = tostring(src):lower()
        self._mode = (lower:find("portraits/") ~= nil or lower:sub(-4) == ".jpg") and "cover" or "contain"
    end
end
function GridCellArt:Render(nvg)
    if not self._src or self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    if self._mode == "cover" then
        UITheme.DrawImageRounded(nvg, self._src, l.x + 1, l.y + 1, l.w - 2, l.h - 2, 8, self._alpha, "cover")
    else
        UITheme.DrawImageRounded(nvg, self._src, l.x + 1, l.y + 1, l.w - 2, l.h - 2, 8, self._alpha, "contain")
    end
    if self._collected then
        local bx, by = l.x + l.w - 11, l.y + 11
        nvgBeginPath(nvg)
        nvgCircle(nvg, bx, by, 7)
        nvgFillColor(nvg, nvgRGBA(24, 30, 48, 225))
        nvgFill(nvg)
        nvgStrokeColor(nvg, nvgRGBA(255, 210, 76, 235))
        nvgStrokeWidth(nvg, 1.2)
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, bx - 3.2, by + 0.2)
        nvgLineTo(nvg, bx - 0.6, by + 2.8)
        nvgLineTo(nvg, bx + 3.6, by - 2.4)
        nvgStrokeColor(nvg, nvgRGBA(255, 224, 102, 255))
        nvgStrokeWidth(nvg, 1.8)
        nvgStroke(nvg)
    elseif self._locked then
        local lx, ly = l.x + l.w - 12, l.y + l.h - 12
        nvgBeginPath(nvg)
        nvgCircle(nvg, lx, ly, 8)
        nvgFillColor(nvg, nvgRGBA(16, 22, 36, 220))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgArc(nvg, lx, ly - 1.8, 2.6, math.pi, 0, NVG_CW or 2)
        nvgStrokeColor(nvg, nvgRGBA(175, 190, 216, 235))
        nvgStrokeWidth(nvg, 1.3)
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, lx - 3.6, ly - 1.2, 7.2, 5.4, 1.2)
        nvgFillColor(nvg, nvgRGBA(175, 190, 216, 235))
        nvgFill(nvg)
    end
    nvgRestore(nvg)
end

local overlay
local refs = {}
local tabBtns = {}
local cells = {}
local curSpec = nil
local curTabIdx = 1
local curPage = 1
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
    if curSpec.panel then
        curSpec.refresh()
        return
    end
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
    local totalPages = math.max(1, math.ceil(#items / MAX_CELLS))
    if curPage > totalPages then curPage = totalPages end
    if curPage < 1 then curPage = 1 end
    local pageStart = (curPage - 1) * MAX_CELLS + 1
    local pageEnd = math.min(#items, pageStart + MAX_CELLS - 1)
    if curSel < pageStart or curSel > pageEnd then
        curSel = (pageEnd >= pageStart) and pageStart or 0
    end
    if #items == 0 then curSel = 0 end

    if refs.pagePrevBtn and refs.pageLbl and refs.pageNextBtn then
        local showPage = totalPages > 1
        refs.pagePrevBtn:SetVisible(showPage)
        refs.pageLbl:SetVisible(showPage)
        refs.pageNextBtn:SetVisible(showPage)
        if showPage then
            refs.pageLbl:SetText(string.format("%d/%d", curPage, totalPages))
            refs.pagePrevBtn:SetBtnDisabled(curPage <= 1)
            refs.pageNextBtn:SetBtnDisabled(curPage >= totalPages)
        end
    end

    for i = 1, MAX_CELLS do
        local absIdx = pageStart + i - 1
        local it = items[absIdx]
        local c = cells[i]
        if it then
            c._empty = false
            c._absIdx = absIdx
            c.root:SetVisible(true)
            c.bg:SetVisible(true)
            c.img:SetVisible(true)
            local isSel = (absIdx == curSel)
            local isLocked = (it.locked == true) or (it.disabled == true and not it.collected)
            local alpha = isLocked and 0.42 or 1.0
            c.bg:SetPreset(isSel and "cell_sel" or "cell", nil, isLocked and 0.65 or 1.0)
            c.img:SetSource("Textures/" .. (it.icon or "ui_hd/icons/nav_work.png"), alpha, it.fitMode, it.collected, isLocked)
        else
            -- 透明占位保持 3 等分网格列宽不变，绝不拉伸同行卡片
            c._empty = true
            c.root:SetVisible(true)
            c.bg:SetVisible(false)
            c.img:SetVisible(false)
        end
    end

    local sel = (curSel > 0) and items[curSel] or nil
    if sel then
        refs.detIcon:SetVisible(true)
        refs.detIcon:SetSource("Textures/" .. (sel.icon or "ui_hd/icons/nav_work.png"))
        refs.detTitle:SetText(sel.title or sel.name or "")
        local tagTxt = ""
        if sel.num and sel.num ~= "" and sel.fx and sel.fx ~= "" then
            tagTxt = sel.num .. " · " .. sel.fx
        elseif sel.fx and sel.fx ~= "" then
            tagTxt = sel.fx
        elseif sel.num and sel.num ~= "" then
            tagTxt = sel.num
        end
        refs.detTag:SetText(tagTxt)
        refs.detTag:SetFontColor(sel.numColor or UITheme.C.green)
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
    if refs.backBtn then refs.backBtn:SetVisible(ModalNav.HasBack()) end
end

function ModalGrid.Build()
    refs.title = UI.Label { text = "", fontSize = 18, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.pagePrevBtn = UITheme.Button {
        text = "‹", variant = "slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            if curPage > 1 then
                Audio.Play("wb_click")
                curPage = curPage - 1
                curSel = (curPage - 1) * MAX_CELLS + 1
                refreshModal()
            end
        end,
    }
    refs.pageLbl = UI.Label {
        text = "1/1", fontSize = 13, fontWeight = "bold", color = UITheme.C.textSub,
        whiteSpace = "nowrap", flexShrink = 0,
    }
    refs.pageNextBtn = UITheme.Button {
        text = "›", variant = "slate", width = 26, height = 26, fontSize = 14, paddingHorizontal = 0, flexShrink = 0,
        onClick = function()
            local totalP = math.max(1, math.ceil(#getActiveItems() / MAX_CELLS))
            if curPage < totalP then
                Audio.Play("wb_click")
                curPage = curPage + 1
                curSel = (curPage - 1) * MAX_CELLS + 1
                refreshModal()
            end
        end,
    }
    refs.pagePrevBtn:SetVisible(false)
    refs.pageLbl:SetVisible(false)
    refs.pageNextBtn:SetVisible(false)
    refs.closeBtn = UITheme.Button {
        text = "×", variant = "slate", accent = "cyan", width = 32, height = 32, fontSize = 16, paddingHorizontal = 0,
        onClick = function()
            Audio.Play("wb_click")
            ModalGrid.Close()
        end,
    }
    refs.backBtn = ModalNav.CreateBackButton(function() ModalGrid.Close() end, { id = "gridNavBack", always = true })

    local tabChildren = {}
    for i = 1, MAX_TABS do
        tabBtns[i] = UITheme.Button {
            text = "页签", flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 32, fontSize = 13, paddingBottom = 2,
            onClick = function()
                Audio.Play("wb_click")
                curTabIdx = i
                curPage = 1
                curSel = 1
                refreshModal()
            end,
        }
        tabChildren[i] = tabBtns[i]
    end
    refs.subNote = UI.Label {
        text = "", fontSize = 13, color = UITheme.C.cyan,
        width = "100%", textAlign = "left", whiteSpace = "nowrap", overflow = "hidden",
    }
    tabChildren[MAX_TABS + 1] = refs.subNote

    -- 3×3 网格格位（固定 300px 高度区，3行×96px + 2×6px，格内 100% 纯图零文字）
    local gridRows = {}
    for r = 1, 3 do
        local rowCols = {}
        for col = 1, 3 do
            local idx = (r - 1) * 3 + col
            local bg = UITheme.NineSlice { preset = "cell" }
            local img = GridCellArt {}
            local cObj = { _empty = false }
            local cell = UI.Panel {
                id = "gridCell" .. idx,
                flexGrow = 1, flexBasis = 0, flexShrink = 1, minWidth = 0, height = 96, padding = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
                transition = "scale 0.08s easeOut",
                children = { bg, img },
                onPointerDown = function(_, w) if not cObj._empty then w:SetStyle({ scale = 0.96 }) end end,
                onPointerUp = function(_, w) w:SetStyle({ scale = 1.0 }) end,
                onPointerLeave = function(_, w) w:SetStyle({ scale = 1.0 }) end,
                onClick = function()
                    if cObj._empty then return end
                    Audio.Play("wb_click")
                    curSel = cObj._absIdx or idx
                    refreshModal()
                end,
            }
            cObj.root = cell
            cObj.bg = bg
            cObj.img = img
            cells[idx] = cObj
            rowCols[col] = cell
        end
        gridRows[r] = UI.Row { width = "100%", height = 96, gap = 6, children = rowCols }
    end

    -- B1 固定高度两行详情区（首行图标+标题+短效，次行 100% 宽详情，全 ≥13px）
    refs.detIcon = UITheme.HDImage { src = "", width = 22, height = 22 }
    refs.detTitle = UI.Label { text = "", fontSize = 14, fontWeight = "bold", color = UITheme.C.gold, flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden" }
    refs.detTag = UI.Label { text = "", fontSize = 13, color = UITheme.C.green, whiteSpace = "nowrap", overflow = "hidden" }
    refs.detDesc = UI.Label { text = "", fontSize = 13, color = UITheme.C.textSub, lineHeight = 1.30, width = "100%", flexGrow = 1, whiteSpace = "normal", overflow = "hidden" }

    refs.secBtn = UITheme.Button {
        id = "gridSecBtn",
        text = "关闭", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 14,
        onClick = function()
            Audio.Play("wb_click")
            if curSpec and curSpec.onSecondary then
                local items = getActiveItems()
                local keep = curSpec.onSecondary(curSel, items[curSel], curTabIdx)
                if keep then
                    refreshModal()
                elseif not ModalGrid.IsOpen() then
                    return -- onSecondary 内部已完成跳转，勿再兜底关闭
                else
                    ModalGrid.Close()
                end
            else
                ModalGrid.Close()
            end
        end,
    }
    refs.okBtn = UITheme.Button {
        id = "gridOkBtn",
        text = "确定", variant = "gold", flexGrow = 1.6, flexBasis = 0, height = 38, fontSize = 14,
        onClick = function()
            local items = getActiveItems()
            local sel = (curSel > 0) and items[curSel] or nil
            if not sel or sel.disabled or not curSpec or not curSpec.onConfirm then return end
            local keep = curSpec.onConfirm(curSel, sel, curTabIdx)
            if keep then
                refreshModal()
            elseif not ModalGrid.IsOpen() then
                return -- onConfirm 内部已完成关闭/跳转（返回栈已记录），勿再兜底关闭
            else
                ModalGrid.Close()
            end
        end,
    }

    refs.gridBody = UI.Column { width = "100%", height = 300, gap = 6, flexShrink = 0, children = gridRows }
    refs.thirdRow = gridRows[3]
    refs.grid = UI.Panel {
                width = 348, height = 544, padding = 12, gap = 6,
                flexDirection = "column", flexShrink = 0,
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                onClick = function() end,
                children = {
                    UITheme.NineSlice { preset = "panel" },
                    UI.Row { width = "100%", height = 32, alignItems = "center", gap = 6, children = { refs.title, refs.backBtn, refs.pagePrevBtn, refs.pageLbl, refs.pageNextBtn, refs.closeBtn } },
                    (function()
                        refs.tabRow = UI.Row { width = "100%", height = 32, alignItems = "center", gap = 6, children = tabChildren }
                        return refs.tabRow
                    end)(),
                    refs.gridBody,
                    UI.Panel {
                        width = "100%", height = 96, paddingHorizontal = 4, paddingVertical = 4, gap = 4,
                        flexDirection = "column", flexShrink = 0,
                        borderWidth = 0, backgroundColor = UITheme.C.transparent,
                        children = {
                            UI.Panel { width = "100%", height = 1, backgroundColor = UITheme.C.divider, flexShrink = 0 },
                            UI.Row { width = "100%", height = 26, flexShrink = 0, alignItems = "center", gap = 6, children = { refs.detIcon, refs.detTitle, refs.detTag } },
                            refs.detDesc,
                        },
                    },
                    UI.Row { width = "100%", height = 38, gap = 10, children = { refs.secBtn, refs.okBtn } },
                },
    }
    overlay = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        backgroundColor = UITheme.C.backdropDeep, justifyContent = "center", alignItems = "center",
        zIndex = 60,
        onClick = function()
            if curSpec and not curSpec.noClose then ModalGrid.Close() end
        end,
        children = { refs.grid },
    }
    overlay:SetVisible(false)
    return overlay
end

function ModalGrid.Open(spec)
    if curSpec and curSpec.panel then curSpec.panel:SetVisible(false) end
    curSpec = spec
    curTabIdx = spec.tabIdx or 1
    curPage = spec.page or 1
    curSel = spec.sel or 1
    if overlay then
        refs.grid:SetVisible(not spec.panel)
        local compact = spec.compactRows == 2
        refs.thirdRow:SetVisible(not compact)
        refs.gridBody:SetStyle({ height = compact and 198 or 300 })
        refs.grid:SetStyle({ height = compact and 442 or 544 })
        if spec.panel then
            if not spec.panel.parent then overlay:AddChild(spec.panel) end
            spec.panel:SetVisible(true)
        end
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
    if curSpec and curSpec.panel then curSpec.panel:SetVisible(false) end
    curSpec = nil
    if overlay then overlay:SetVisible(false) end
    ModalNav.Clear()
end

function ModalGrid.IsOpen()
    return curSpec ~= nil and overlay ~= nil and overlay:IsVisible()
end

return ModalGrid
