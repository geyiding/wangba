-- ============================================================================
-- GirlfriendView: 手机 企聊 女友「莉莉」专属聊天室 & 纯图收藏相册（3×2定高分页）
--   * 聊天流展示：文字气泡 + 点击放大自拍缩略图 + Q版萌系表情包 + 甜蜜CG留档
--   * 固定高度底栏，切换手绘本对话、往页回看、见面和复合。
--   * 严格复用 UITheme 正式贴图控件体系（NineSlice + UITheme.Button），零框中框
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local State = require("core/State")
local Audio = require("core/AudioService")
local Data = require("config/GirlfriendData")
local Girlfriend = require("phase1/Girlfriend")
local SweetSceneOverlay = require("ui/SweetSceneOverlay")

local GirlfriendView = {}

local MAX_CHAT_SLOTS = 14
local ALBUM_PAGE_SIZE = 6

local function setVis(w, vis)
    if not w then return end
    local show = not not vis
    if w.SetVisible then w:SetVisible(show) end
    if w.SetStyle then w:SetStyle({ display = show and "flex" or "none" }) end
end

-- 右侧我方蓝底气泡背景（独立自定义 NanoVG 绘制，避免纯色 block 判定）
local MeBubbleBg = UI.Widget:Extend("LilyMeBubbleBgV1")
function MeBubbleBg:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function MeBubbleBg:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 4 or l.h <= 4 then return end
    nvgSave(nvg)
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, l.x, l.y, l.w, l.h, 11)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, l.x, l.y, l.x, l.y + l.h,
        nvgRGBA(66, 158, 252, 255), nvgRGBA(36, 128, 240, 255)))
    nvgFill(nvg)
    nvgRestore(nvg)
end

-- 带右下角轻量放大角标的可点击图片画布
local PhotoImgWidget = UI.Widget:Extend("LilyPhotoImgWidgetV1")
function PhotoImgWidget:Init(props)
    props = props or {}
    self._src = props.src or ""
    self._zoomBadge = (props.zoomBadge ~= false)
    self._radius = props.radius or 10
    self._fit = props.fit or "cover"
    props.src = nil
    props.zoomBadge = nil
    props.radius = nil
    props.fit = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function PhotoImgWidget:SetSource(src, fit)
    self._src = src or ""
    if fit then self._fit = fit end
end
function PhotoImgWidget:Render(nvg)
    if not self._src or self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 6 or l.h <= 6 then return end
    UITheme.DrawImageRounded(nvg, self._src, l.x, l.y, l.w, l.h, self._radius, 1.0, self._fit)
    if self._zoomBadge then
        local cx = l.x + l.w - 13
        local cy = l.y + l.h - 13
        nvgSave(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, 9)
        nvgFillColor(nvg, nvgRGBA(18, 24, 38, 175))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx - 1, cy - 1, 3.8)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 240))
        nvgStrokeWidth(nvg, 1.3)
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, cx + 1.8, cy + 1.8)
        nvgLineTo(nvg, cx + 4.4, cy + 4.4)
        nvgStroke(nvg)
        nvgRestore(nvg)
    end
end

-- 相册九宫格单个方格（格内0文字，锁定态置灰并居中画精致小锁）
local AlbumCellWidget = UI.Widget:Extend("LilyAlbumCellWidgetV1")
function AlbumCellWidget:Init(props)
    props = props or {}
    self._src = ""
    self._unlocked = false
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end
function AlbumCellWidget:SetData(src, unlocked)
    self._src = src or ""
    self._unlocked = (unlocked == true)
end
function AlbumCellWidget:Render(nvg)
    if not self._src or self._src == "" then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local side = math.floor(math.min(l.w, l.h) * 0.88)
    local ix = l.x + (l.w - side) * 0.5
    local iy = l.y + (l.h - side) * 0.5
    UITheme.DrawImageRounded(nvg, self._src, ix, iy, side, side, 9, self._unlocked and 1.0 or 0.28, "cover")
    if not self._unlocked then
        local cx = l.x + l.w * 0.5
        local cy = l.y + l.h * 0.5
        nvgSave(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, 13)
        nvgFillColor(nvg, nvgRGBA(24, 32, 48, 196))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgArc(nvg, cx, cy - 2, 4.2, math.pi, 0, NVG_CW)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 230))
        nvgStrokeWidth(nvg, 1.5)
        nvgStroke(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - 5.5, cy - 1.5, 11, 8.5, 2)
        nvgFillColor(nvg, nvgRGBA(255, 255, 255, 230))
        nvgFill(nvg)
        nvgRestore(nvg)
    end
end

function GirlfriendView.Build(stateRef, callbacks)
    local cb = callbacks or {}
    local subTab_ = "chat" -- chat / album / book
    local bookPage_, transcript_ = 0,nil
    local shownPage_, shownTurn_ = 0,0
    local replyDelay_ = 0.0
    local Book = Girlfriend.Book
    local albumPage_ = 1
    local lastLogTail_ = nil
    local pendingScroll_ = 0

    local refs = {
        subLbl = nil,
        bonusLbl = nil,
        tabBtn = nil,
        chatScroll = nil,
        slots = {},
        albumView = nil,
        albumCells = {},
        albumInfoLbl = nil,
        albumPageLbl = nil,
        btnPrevPage = nil,
        btnNextPage = nil,
        dockHintLbl = nil,
        reqBtnRow = nil,
        btnAccept = nil,
        btnDecline = nil,
        storyRow = nil,
        storyBtns = {},
        bookRow = nil,
        prevLeaf = nil,
        nextLeaf = nil,
        idleBtnRow = nil,
        btnChat = nil,
        btnAlbum = nil,
        reconcileBtnRow = nil,
        reconcileBtns = {},
    }

    local function notifyAction()
        if cb.onAction then cb.onAction() end
    end

    local function refresh()
        local s = stateRef and stateRef()
        if not s or not s.p1 then return end
        local gf = Girlfriend.Ensure(s)
        if not gf then return end

        local isChat = subTab_=="chat"
        local reading = subTab_=="book"
        local volume = gf.sketchbook
        local page,number,turn,options = Book.Pending(gf)
        local speaking = isChat and page~=nil
        setVis(refs.chatScroll, isChat or reading)
        setVis(refs.albumView, subTab_=="album")
        if refs.tabBtn then
            refs.tabBtn:SetLabel(isChat and "相册" or "聊天")
        end

        if gf.brokenUp then
            refs.subLbl:SetText(string.format("分手 · 修复%d/30", gf.repair or 0))
            refs.subLbl:SetFontColor(UITheme.PL.amber)
            refs.bonusLbl:SetText("心情定格")
            refs.bonusLbl:SetFontColor(UITheme.PL.textDim)
        else
            refs.subLbl:SetText(string.format("好感%d · 恋爱中", math.floor(gf.trust or 55)))
            refs.subLbl:SetFontColor(UITheme.PL.pink)
            refs.bonusLbl:SetText(string.format("搬砖+%d%%", Girlfriend.GetBonusPct(s)))
            refs.bonusLbl:SetFontColor(UITheme.PL.pink)
        end

        if isChat or reading then
            local logs = (reading and transcript_) or gf.logs or {}
            local startIdx = math.max(1, #logs - MAX_CHAT_SLOTS + 1)
            for si = 1, MAX_CHAT_SLOTS do
                local slot = refs.slots[si]
                local msg = logs[startIdx + si - 1]
                if msg then
                    setVis(slot.row, true)
                    local isMe = (msg.from == "me")
                    local isSys = (msg.from == "sys")
                    slot._img = msg.img or msg.sticker or ""
                    slot._cap = msg.cap or ""
                    if isSys then
                        slot.row:SetStyle({ justifyContent = "center" })
                        setVis(slot.npcBox, false)
                        setVis(slot.meBox, false)
                        setVis(slot.photoBox, false)
                        setVis(slot.sysBox, true)
                        slot.sysLbl:SetText(msg.text or "")
                    elseif msg.img or msg.sticker then
                        slot.row:SetStyle({ justifyContent = "flex-start" })
                        setVis(slot.npcBox, false)
                        setVis(slot.meBox, false)
                        setVis(slot.sysBox, false)
                        setVis(slot.photoBox, true)
                        local isSt = (msg.sticker ~= nil)
                        local pw = isSt and 104 or (msg.isCg and 126 or 168)
                        local ph = isSt and 104 or (msg.isCg and 204 or 168)
                        slot.photoBox:SetStyle({ width = pw, height = ph })
                        slot.photoWidget:SetSource(slot._img, isSt and "contain" or "cover")
                    elseif isMe then
                        slot.row:SetStyle({ justifyContent = "flex-end" })
                        setVis(slot.npcBox, false)
                        setVis(slot.meBox, true)
                        setVis(slot.photoBox, false)
                        setVis(slot.sysBox, false)
                        slot.meLbl:SetText(msg.text or "")
                    else
                        slot.row:SetStyle({ justifyContent = "flex-start" })
                        setVis(slot.npcBox, true)
                        setVis(slot.meBox, false)
                        setVis(slot.photoBox, false)
                        setVis(slot.sysBox, false)
                        slot.npcLbl:SetText(msg.text or "")
                    end
                else
                    setVis(slot.row, false)
                end
            end
            local tail = logs[#logs]
            if tail ~= lastLogTail_ then
                lastLogTail_ = tail
                pendingScroll_ = 4
                if refs.chatScroll and refs.chatScroll.UpdateContentSize then refs.chatScroll:UpdateContentSize() end
                if reading then refs.chatScroll:ScrollToTop() else refs.chatScroll:ScrollToBottom() end
            end
        else
            local entries = Girlfriend.GetAlbumEntries(s)
            local totalPages = math.max(1, math.ceil(#entries / ALBUM_PAGE_SIZE))
            if albumPage_ < 1 then albumPage_ = 1 elseif albumPage_ > totalPages then albumPage_ = totalPages end
            local unlockedCount = 0
            for _, e in ipairs(entries) do
                if e.unlocked then unlockedCount = unlockedCount + 1 end
            end
            if refs.albumInfoLbl then
                refs.albumInfoLbl:SetText(string.format("已收藏 %d/%d", unlockedCount, #entries))
            end
            if refs.albumPageLbl then
                refs.albumPageLbl:SetText(string.format("%d/%d", albumPage_, totalPages))
            end
            if refs.btnPrevPage then
                refs.btnPrevPage:SetBtnDisabled(albumPage_ <= 1)
                refs.btnPrevPage:SetDisabledHint(albumPage_ <= 1 and "已经是第一页" or nil)
            end
            if refs.btnNextPage then
                refs.btnNextPage:SetBtnDisabled(albumPage_ >= totalPages)
                refs.btnNextPage:SetDisabledHint(albumPage_ >= totalPages and "已经是最后一页" or nil)
            end

            local offset = (albumPage_ - 1) * ALBUM_PAGE_SIZE
            for i = 1, ALBUM_PAGE_SIZE do
                local cell = refs.albumCells[i]
                local item = entries[offset + i]
                if item then
                    cell._item = item
                    cell.widget:SetData(item.img, item.unlocked)
                    cell.bg:SetVisible(true)
                    cell.widget:SetVisible(true)
                else
                    cell._item = nil
                    cell.widget:SetData("", false)
                    cell.bg:SetVisible(false)
                    cell.widget:SetVisible(false)
                end
            end
        end

        local hasReq = isChat and not gf.brokenUp and gf.activeReq~=nil
        local isBreak = isChat and gf.brokenUp
        local idle = not (hasReq or isBreak or speaking or reading)
        setVis(refs.reqBtnRow, hasReq)
        setVis(refs.idleBtnRow, idle)
        setVis(refs.reconcileBtnRow, isBreak)
        setVis(refs.storyRow,speaking)
        setVis(refs.bookRow,reading)

        if reading then
            refs.dockHintLbl:SetText(string.format("《%s》 · %d/%d",Book.Title(gf),bookPage_,#volume.pages))
            refs.dockHintLbl:SetFontColor(UITheme.PL.pink)
            refs.prevLeaf:SetBtnDisabled(bookPage_<=1)
            refs.nextLeaf:SetLabel(bookPage_>=#volume.pages and "回聊天" or "下一页")
        elseif speaking then
            shownPage_,shownTurn_=number,turn
            refs.dockHintLbl:SetText(string.format("%s · 第 %d 次回复",page.title,turn))
            refs.dockHintLbl:SetFontColor(UITheme.PL.pink)
            for i,btn in ipairs(refs.storyBtns) do btn:SetLabel(options[i][1]) end
        elseif hasReq then
            refs.btnDecline:SetLabel(gf.activeReq.byPlayer and "改天再约" or "先忙会")
            local req = gf.activeReq
            local reqDef = Girlfriend.FindRequest and Girlfriend.FindRequest(req.id) or nil
            local isSleepInv = (reqDef and reqDef.isSleepInvite == true)
            local enCost = (reqDef and reqDef.enCost ~= nil) and reqDef.enCost or (req.enCost or 6)
            local enGain = (reqDef and reqDef.enGain ~= nil) and reqDef.enGain or (req.enGain or 0)
            local shortTxt = req.short or "等你陪她"
            if refs.btnAccept then
                refs.btnAccept:SetLabel(isSleepInv and "去她那边休息" or "去找她")
            end
            if isSleepInv then
                local hrs = (s.p1 and s.p1.hasHome) and 7 or 10
                refs.dockHintLbl:SetText(string.format("免费休整%dh回满 · 休息至次日", hrs))
            elseif enCost <= 0 and enGain > 0 then
                refs.dockHintLbl:SetText(string.format("%s · 免精 回%d精", shortTxt, enGain))
            elseif enCost <= 0 then
                refs.dockHintLbl:SetText(string.format("%s · 免精", shortTxt))
            else
                refs.dockHintLbl:SetText(string.format("%s · 需%d精", shortTxt, enCost))
            end
            refs.dockHintLbl:SetFontColor(UITheme.PL.pink)
        elseif isBreak then
            local left = math.max(0, Data.RECONCILE_DAILY_LIMIT - (gf.todayReconcile or 0))
            refs.dockHintLbl:SetText(string.format("修复%d/30 · 今日余%d次 · 12~18精", gf.repair or 0, left))
            refs.dockHintLbl:SetFontColor(UITheme.PL.amber)
            local en = (s.p1.st and s.p1.st.en) or 0
            local cash = s.cash or 0
            for idx, rBtn in ipairs(refs.reconcileBtns) do
                local cfg = Data.RECONCILE[idx]
                local ok = left > 0 and en >= cfg.enCost and cash >= (cfg.cashCost or 0)
                rBtn:SetBtnDisabled(not ok)
                if not ok then
                    local hint = (left <= 0) and "今日挽回次数已用完"
                        or ((en < cfg.enCost) and string.format("需%d点精力", cfg.enCost)
                        or string.format("现金不足¥%d", cfg.cashCost or 0))
                    rBtn:SetDisabledHint(hint)
                else
                    rBtn:SetDisabledHint(nil)
                end
            end
        else
            local available=Book.Available(s,gf)
            local canDate=gf.todaySpawned<Data.DAILY_COMPANIONSHIP and gf.todayDone<Data.DAILY_COMPANIONSHIP
            local hint
            if not isChat then hint="照片存这里 · 对话收在手绘本"
            elseif available then hint="莉莉有新的一页想给你看"
            elseif #volume.pages>=Book.count then hint="手绘本已完结 · 随时可以翻看"
            else hint="今天这一页收好了，明天接着画" end
            refs.dockHintLbl:SetText(hint)
            refs.dockHintLbl:SetFontColor(UITheme.PL.textSub)
            refs.btnChat:SetLabel(not isChat and "回聊天" or available and "接着画" or "约她见面")
            refs.btnChat:SetBtnDisabled(isChat and not available and not canDate)
            refs.btnChat:SetDisabledHint("今天先歇歇，明天再约")
            refs.btnAlbum:SetLabel(string.format("%s %d/%d",#volume.pages>=2 and Book.Title(gf) or "手绘本",#volume.pages,Book.count))
            refs.btnAlbum:SetBtnDisabled(#volume.pages==0)
            refs.btnAlbum:SetDisabledHint("聊完第一页就能回看")
        end
    end

    local function readPage(index)
        local s=stateRef()
        local gf=Girlfriend.Ensure(s)
        if not gf then return end
        local logs=Book.Transcript(gf,index)
        if not logs then return end
        bookPage_,transcript_,subTab_=index,logs,"book"
        Audio.Play("wb_click")
        refresh()
    end

    -- 顶栏（固定 50px）
    local backBtn = UITheme.Button {
        variant = "light_slate", text = "返回", width = 50, height = 28, paddingHorizontal = 5, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            if subTab_ ~= "chat" then
                subTab_ = "chat"
                refresh()
            elseif cb.onBack then
                cb.onBack()
            end
        end,
    }
    local topAvatar = PhotoImgWidget { src = Data.AVATAR, width = 34, height = 34, radius = 17, zoomBadge = false, flexShrink = 0 }
    local nameLbl = UI.Label {
        text = Data.NAME, fontSize = 14, color = UITheme.PL.text, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.subLbl = UI.Label {
        text = "好感55 · 恋爱中", fontSize = 11, color = UITheme.PL.pink, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.bonusLbl = UI.Label {
        text = "搬砖+15%", fontSize = 11, color = UITheme.PL.pink, whiteSpace = "nowrap",
    }
    local bonusPill = UI.Panel {
        paddingHorizontal = 5, paddingVertical = 2, borderWidth = 0, backgroundColor = UITheme.C.transparent, flexShrink = 0,
        children = {
            UITheme.NineSlice { preset = "light_pill" },
            refs.bonusLbl,
        },
    }
    refs.tabBtn = UITheme.Button {
        id = "lilyAlbumTab", variant = "light_pink", text = "相册", width = 50, height = 28, paddingHorizontal = 5, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            subTab_ = (subTab_ == "chat") and "album" or "chat"
            refresh()
        end,
    }

    local headerBar = UI.Panel {
        width = "100%", height = 50, paddingHorizontal = 6, flexShrink = 0,
        flexDirection = "row", alignItems = "center", gap = 5,
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "light_card_pink" },
            backBtn,
            topAvatar,
            UI.Column {
                flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 1,
                children = { nameLbl, refs.subLbl },
            },
            bonusPill,
            refs.tabBtn,
        },
    }

    -- 聊天区池（14 个复槽）
    local slotNodes = {}
    for si = 1, MAX_CHAT_SLOTS do
        local slot = {}
        local npcLbl = UI.Label {
            text = "", fontSize = 12, color = UITheme.PL.text, width = "100%", whiteSpace = "normal", lineHeight = 1.32,
        }
        local npcBox = UI.Panel {
            width = "82%", maxWidth = "82%", flexShrink = 0, paddingHorizontal = 10, paddingVertical = 7,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "light_card" },
                npcLbl,
            },
        }
        local meLbl = UI.Label {
            text = "", fontSize = 12, color = UITheme.PL.white, width = "100%", whiteSpace = "normal", lineHeight = 1.32,
        }
        local meBox = UI.Panel {
            width = "82%", maxWidth = "82%", flexShrink = 0, paddingHorizontal = 10, paddingVertical = 7,
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                MeBubbleBg {},
                meLbl,
            },
        }
        local photoW = PhotoImgWidget { src = Data.AVATAR, width = "100%", height = "100%", radius = 10, zoomBadge = true }
        local photoBox = UI.Panel {
            width = 160, height = 160, padding = 3, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "light_card" },
                photoW,
            },
            onClick = function()
                if slot._img and slot._img ~= "" then
                    Audio.Play("wb_click")
                    SweetSceneOverlay.OpenPhoto(slot._img, slot._cap or "")
                end
            end,
        }
        local sysLbl = UI.Label {
            text = "", fontSize = 10.5, color = UITheme.PL.textSub, whiteSpace = "nowrap",
        }
        local sysBox = UI.Panel {
            paddingHorizontal = 10, paddingVertical = 3, flexShrink = 0, borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = {
                UITheme.NineSlice { preset = "light_pill" },
                sysLbl,
            },
        }
        local row = UI.Row {
            width = "100%", flexShrink = 0, justifyContent = "flex-start",
            children = { npcBox, meBox, photoBox, sysBox },
        }
        row:SetVisible(false)
        slot.row = row
        slot.npcBox = npcBox
        slot.npcLbl = npcLbl
        slot.meBox = meBox
        slot.meLbl = meLbl
        slot.photoBox = photoBox
        slot.photoWidget = photoW
        slot.sysBox = sysBox
        slot.sysLbl = sysLbl
        refs.slots[si] = slot
        slotNodes[si] = row
    end

    refs.chatScroll = UI.ScrollView {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0,
        scrollY = true, contentPadding = 6,
        children = {
            UI.Column { width = "100%", gap = 8, children = slotNodes },
        },
    }

    -- 相册视图（固定高 3×2 纯图网格 + 分页栏）
    local albumRows = {}
    for r = 1, 2 do
        local rowCells = {}
        for c = 1, 3 do
            local idx = (r - 1) * 3 + c
            local bg = UITheme.NineSlice { preset = "light_card" }
            local cw = AlbumCellWidget { width = "100%", height = "100%" }
            local cellObj = { widget = cw, bg = bg, _item = nil }
            local panel = UI.Panel {
                width = 92, height = 92, borderWidth = 0, backgroundColor = UITheme.C.transparent,
                justifyContent = "center", alignItems = "center",
                children = { bg, cw },
                onClick = function()
                    local it = cellObj._item
                    if not it then return end
                    Audio.Play("wb_click")
                    if not it.unlocked then
                        State.Toast("待解锁：" .. (it.title or "甜蜜回忆"))
                    elseif it.kind == "cg" then
                        SweetSceneOverlay.Play(it.img, it.title, it.cap, "相册重温")
                    else
                        SweetSceneOverlay.OpenPhoto(it.img, it.cap)
                    end
                end,
            }
            refs.albumCells[idx] = cellObj
            rowCells[c] = panel
        end
        albumRows[r] = UI.Row { width = "100%", justifyContent = "space-around", alignItems = "center", children = rowCells }
    end

    refs.albumInfoLbl = UI.Label {
        text = "已收藏 1/13", fontSize = 11.5, color = UITheme.PL.pink, whiteSpace = "nowrap",
    }
    refs.albumPageLbl = UI.Label {
        text = "1/3", fontSize = 12, color = UITheme.PL.text, whiteSpace = "nowrap",
    }
    refs.btnPrevPage = UITheme.Button {
        variant = "light_slate", text = "上页", width = 62, height = 30, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            albumPage_ = math.max(1, albumPage_ - 1)
            refresh()
        end,
    }
    refs.btnNextPage = UITheme.Button {
        variant = "light_slate", text = "下页", width = 62, height = 30, fontSize = 12,
        onClick = function()
            Audio.Play("wb_click")
            albumPage_ = albumPage_ + 1
            refresh()
        end,
    }

    refs.albumView = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0,
        paddingHorizontal = 4, paddingVertical = 6, justifyContent = "space-between",
        children = {
            UI.Row {
                width = "100%", justifyContent = "space-between", alignItems = "center", paddingHorizontal = 4,
                children = {
                    UI.Label { text = "独家甜蜜相册", fontSize = 12.5, color = UITheme.PL.text, whiteSpace = "nowrap" },
                    refs.albumInfoLbl,
                },
            },
            UI.Column { width = "100%", height = 200, justifyContent = "space-between", children = albumRows },
            UI.Row {
                width = "100%", justifyContent = "center", alignItems = "center", gap = 14,
                children = { refs.btnPrevPage, refs.albumPageLbl, refs.btnNextPage },
            },
        },
    }
    setVis(refs.albumView, false)

    -- 底部固定高操作坞（82px，零高度跳变）
    refs.dockHintLbl = UI.Label {
        text = "莉莉的手绘本", fontSize = 11.5, color = UITheme.PL.textSub,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnAccept = UITheme.Button {
        id = "lilyAccept", variant = "light_pink", text = "去找她", flexGrow = 1, flexBasis = 0, minWidth = 0, height = 36, fontSize = 13.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            local ok, res = Girlfriend.RespondRequest(s, true, cb.getRng and cb.getRng())
            if ok and res and res.triggerSleep and cb.onSleep then
                refresh()
                cb.onSleep(res.triggerSleep)
                return
            end
            if ok and res and res.cg then
                local rwd = string.format("好感+%d 心情+%d", res.trustGain or 5, res.moodGain or 15)
                SweetSceneOverlay.Play(res.cg.img, res.cg.title, res.cg.cap, rwd)
            end
            refresh()
            notifyAction()
        end,
    }
    refs.btnDecline = UITheme.Button {
        id = "lilyDecline", variant = "light_slate", text = "先忙会", flexGrow = 1, flexBasis = 0, minWidth = 0, height = 36, fontSize = 13.5,
        onClick = function()
            local s = stateRef and stateRef()
            if not s then return end
            Girlfriend.RespondRequest(s, false, cb.getRng and cb.getRng(), false)
            refresh()
            notifyAction()
        end,
    }
    refs.reqBtnRow = UI.Row {
        width = "100%", height = 36, gap = 8, flexShrink = 0,
        children = { refs.btnAccept, refs.btnDecline },
    }

    for i=1,2 do
        refs.storyBtns[i]=UITheme.Button {
            id="lilyReply"..i, text="", variant=i==1 and "light_pink" or "light_blue",
            flexGrow=1,flexBasis=0,minWidth=0,paddingHorizontal=3,height=38,fontSize=12.5,
            onClick=function()
                if subTab_~="chat" or replyDelay_>0 then return end
                local s=stateRef()
                local ok=Girlfriend.ReplyStory(s,shownPage_,shownTurn_,i)
                if ok then
                    replyDelay_=0.3
                    refresh()
                    notifyAction()
                end
            end,
        }
    end
    refs.storyRow=UI.Row{width="100%",height=38,gap=6,flexShrink=0,children=refs.storyBtns}
    refs.prevLeaf=UITheme.Button{id="lilyPrev",text="上一页",variant="light_slate",
        flexGrow=1,flexBasis=0,height=36,fontSize=13,onClick=function() readPage(bookPage_-1) end}
    refs.nextLeaf=UITheme.Button{id="lilyNext",text="下一页",variant="light_blue",
        flexGrow=1,flexBasis=0,height=36,fontSize=13,onClick=function()
            local gf=Girlfriend.Ensure(stateRef())
            if bookPage_<#gf.sketchbook.pages then readPage(bookPage_+1)
            else subTab_="chat"; refresh() end
        end}
    refs.bookRow=UI.Row{width="100%",height=36,gap=8,flexShrink=0,children={refs.prevLeaf,refs.nextLeaf}}
    refs.btnChat = UITheme.Button {
        id="lilyDate",variant="light_pink",text="约她见面",flexGrow=1,flexBasis=0,height=36,fontSize=13,
        onClick=function()
            if replyDelay_>0 then return end
            local s=stateRef()
            if not s then return end
            if subTab_=="chat" and not Girlfriend.BeginStory(s,false) then
                Girlfriend.Invite(s, cb.getRng and cb.getRng())
            end
            subTab_="chat"
            refresh()
            notifyAction()
        end,
    }
    refs.btnAlbum = UITheme.Button {
        id="lilyBook",variant="light_slate",text="手绘本",flexGrow=1,flexBasis=0,height=36,fontSize=13,
        onClick=function()
            if replyDelay_>0 then return end
            local gf=Girlfriend.Ensure(stateRef())
            if gf then readPage(#gf.sketchbook.pages) end
        end,
    }
    refs.idleBtnRow = UI.Row {
        width = "100%", height = 36, gap = 8, flexShrink = 0,
        children = { refs.btnChat, refs.btnAlbum },
    }

    local recVariants = { "light_pink", "light_blue", "light_green" }
    for idx, rCfg in ipairs(Data.RECONCILE) do
        local rBtn = UITheme.Button {
            variant = recVariants[idx] or "light_pink",
            text = rCfg.label,
            flexGrow = 1, flexBasis = 0, minWidth = 0, height = 36, fontSize = 13,
            onClick = function()
                local s = stateRef and stateRef()
                if not s then return end
                local ok, res = Girlfriend.DoReconcile(s, rCfg.id, cb.getRng and cb.getRng())
                if ok and res and res.reunited and res.cg then
                    SweetSceneOverlay.Play(res.cg.img, res.cg.title, res.cg.cap, "心情已解冻")
                end
                subTab_ = "chat"
                refresh()
                notifyAction()
            end,
        }
        refs.reconcileBtns[idx] = rBtn
    end
    refs.reconcileBtnRow = UI.Row {
        width = "100%", height = 36, gap = 6, flexShrink = 0,
        children = refs.reconcileBtns,
    }

    local bottomDock = UI.Panel {
        width = "100%", height = 82, paddingHorizontal = 10, paddingVertical = 8, flexShrink = 0,
        flexDirection = "column", justifyContent = "space-between",
        borderWidth = 0, backgroundColor = UITheme.C.transparent, overflow = "hidden",
        children = {
            UITheme.NineSlice { preset = "light_card" },
            refs.dockHintLbl,
            refs.storyRow,
            refs.bookRow,
            refs.reqBtnRow,
            refs.idleBtnRow,
            refs.reconcileBtnRow,
        },
    }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 6, paddingBottom = 2,
        children = {
            headerBar,
            refs.chatScroll,
            refs.albumView,
            bottomDock,
        },
    }

    return {
        view = view,
        refresh = refresh,
        openChat = function()
            Girlfriend.BeginStory(stateRef(),false)
            subTab_ = "chat"
            transcript_,replyDelay_=nil,0
            lastLogTail_ = nil
            pendingScroll_ = 4
            refresh()
        end,
        openAlbum = function()
            subTab_ = "album"
            refresh()
        end,
        tickLive = function(dt)
            replyDelay_=math.max(0,replyDelay_-(dt or 0))
            if subTab_ ~= "album" and pendingScroll_ > 0 and refs.chatScroll then
                pendingScroll_ = pendingScroll_ - 1
                if refs.chatScroll.UpdateContentSize then refs.chatScroll:UpdateContentSize() end
                if subTab_=="book" then refs.chatScroll:ScrollToTop() else refs.chatScroll:ScrollToBottom() end
            end
        end,
    }
end

return GirlfriendView
