-- ============================================================================
-- ArcadeTetris: 《经典方块 · 仓位码箱》纯净 2D 俄罗斯方块经典玩法
--   * 10x16 扁平霓虹格盘 + 7-Bag 公平随机 + 踢墙旋转 + 0.38s 落地缓冲锁死
--   * 6 色高清扁平光滑方块贴图（0 透视木箱）+ Hold 暂存盒 + Next 预览 + 虚影预判
--   * 底部街机四键直控（左 / 右 / 旋转 / 速降）+ 画布滑动操作（点击暂存盒可切换暂存）
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local Audio = require("core/AudioService")

local ArcadeTetris = {}

local floor, min, max, abs, sin = math.floor, math.min, math.max, math.abs, math.sin

local BG_TEX     = "Textures/ui_hd/pc/scene_tetris.png"
local BLOCK_SPR  = "Textures/ui_hd/pc/manual/arcade_tetris_blocks.png"
local VFX_BURST  = "Textures/ui_hd/pc/vfx/vfx_burst.png"

local COLS, ROWS = 10, 16
local TARGET_LINES = 8
local ROUND_SEC = 75.0
local STEP_EN_COST = 3
local LOCK_DELAY_MAX = 0.38

local SHAPES = {
    { id = 1, spr = 1, cells = { {0,1},{1,1},{2,1},{3,1} } }, -- I 青
    { id = 2, spr = 2, cells = { {0,0},{1,0},{0,1},{1,1} } }, -- O 金
    { id = 3, spr = 3, cells = { {1,0},{0,1},{1,1},{2,1} } }, -- T 紫
    { id = 4, spr = 4, cells = { {1,0},{2,0},{0,1},{1,1} } }, -- S 绿
    { id = 5, spr = 5, cells = { {0,0},{1,0},{1,1},{2,1} } }, -- Z 红
    { id = 6, spr = 6, cells = { {0,0},{0,1},{1,1},{2,1} } }, -- J 蓝
    { id = 7, spr = 2, cells = { {2,0},{0,1},{1,1},{2,1} } }, -- L 琥珀金
}

local SPR_COLORS = {
    [1] = { 56, 218, 255 },
    [2] = { 255, 208, 66 },
    [3] = { 205, 96, 255 },
    [4] = { 76, 232, 128 },
    [5] = { 255, 86, 102 },
    [6] = { 82, 146, 255 },
}

local S = {
    phase = "play", -- "play" | "done"
    board = {},
    bag = {},
    cur = nil,
    holdShape = nil,
    holdUsed = false,
    nextShape = nil,
    score = 0,
    lines = 0,
    multiClears = 0,
    bestCombo = 0,
    timeLeft = ROUND_SEC,
    fallAccum = 0,
    fallInterval = 0.58,
    lockTimer = 0,
    lockResets = 0,
    clearFlashRows = {},
    clearFlashT = 0,
    bannerT = 0,
    bannerText = "",
    settled = false,
    lastPayout = nil,
    vfxList = {},
    floatPool = nil,
    dragStartX = nil,
    dragStartY = nil,
    dragSteppedX = 0,
    dragDropped = false,
    holdRect = nil,
    boardRect = nil,
    onSettle = nil,
    onRefresh = nil,
    rng = nil,
    canAffordFn = nil,
    view = { x = 0, y = 0, w = 320, h = 264 },
}

local function notifyRefresh()
    if S.onRefresh then S.onRefresh() end
end

local function randInt(lo, hi)
    if S.rng and S.rng.Int then return S.rng:Int(lo, hi) end
    local r = (S.rng and S.rng.Next) and S.rng:Next() or math.random()
    return lo + floor(r * (hi - lo + 0.9999))
end

local function refillBag()
    S.bag = { 1, 2, 3, 4, 5, 6, 7 }
    for i = #S.bag, 2, -1 do
        local j = randInt(1, i)
        S.bag[i], S.bag[j] = S.bag[j], S.bag[i]
    end
end

local function pullShape()
    if #S.bag == 0 then refillBag() end
    local idx = table.remove(S.bag)
    return SHAPES[idx]
end

local function cloneCells(cells)
    local out = {}
    for i, c in ipairs(cells) do
        out[i] = { c[1], c[2] }
    end
    return out
end

local function spawnPieceFrom(shapeCfg)
    local cfg = shapeCfg or pullShape()
    return {
        id = cfg.id,
        spr = cfg.spr,
        cfg = cfg,
        cells = cloneCells(cfg.cells),
        x = 3,
        y = 0,
    }
end

local function fits(piece, nx, ny, testCells)
    local cells = testCells or piece.cells
    for _, c in ipairs(cells) do
        local gx = nx + c[1]
        local gy = ny + c[2]
        if gx < 0 or gx >= COLS or gy >= ROWS then return false end
        if gy >= 0 and S.board[gy + 1] and S.board[gy + 1][gx + 1] ~= 0 then
            return false
        end
    end
    return true
end

local function finishRound(reasonText)
    if S.phase == "done" then return end
    S.phase = "done"
    S.bannerText = reasonText or (S.lines >= TARGET_LINES and "码箱清盘! 满单交差" or "堆满收工 · 结算本局")
    S.bannerT = 2.6

    if not S.settled then
        S.settled = true
        local yMul = min(2.40, 0.50 + S.lines * 0.14 + S.multiClears * 0.22 + (S.lines >= TARGET_LINES and 0.40 or 0))
        if S.onSettle then
            local minTier = (S.bestCombo >= 3 and "gold") or (S.lines >= TARGET_LINES and "purple") or "blue"
            local _, drop = S.onSettle({
                chargeEn = STEP_EN_COST,
                yieldMul = yMul,
                minTier = minTier,
                isRoundEnd = true,
                fxX = 0.36,
                fxY = 0.50,
            })
            if drop then S.lastPayout = drop end
        end
    end
    notifyRefresh()
end

local function settleLineClear(clearedRows)
    local cnt = #clearedRows
    if cnt <= 0 then return end
    S.lines = S.lines + cnt
    if cnt >= 2 then S.multiClears = S.multiClears + 1 end
    S.bestCombo = max(S.bestCombo, cnt)

    local pts = (cnt == 1 and 100) or (cnt == 2 and 320) or (cnt == 3 and 680) or 1200
    S.score = S.score + pts
    S.fallInterval = max(0.32, 0.58 - S.lines * 0.025)

    local tags = { "消单行", "双消加码!", "三连消爆单!", "四连Tetris!! 暴赏" }
    S.bannerText = string.format("%s +%d", tags[min(4, cnt)], pts)
    S.bannerT = 1.65

    local bx, by = S.view.x + S.view.w * 0.34, S.view.y + S.view.h * 0.52
    if S.boardRect then
        bx = S.boardRect.x + S.boardRect.w * 0.5
        by = S.boardRect.y + (clearedRows[1] - 0.5) * S.boardRect.cell
    end
    local lineCashMap = { 7, 20, 46, 108 }
    local lineTierMap = { "blue", "purple", "gold", "red" }
    local paidAmt = pts
    if S.onSettle then
        local _, drop = S.onSettle({
            chargeEn = 0,
            directCash = lineCashMap[min(4, cnt)] or 7,
            tier = lineTierMap[min(4, cnt)] or "blue",
            fxLabel = tags[min(4, cnt)],
            fxX = 0.36,
            fxY = max(0.15, min(0.85, (clearedRows[1] - 0.5) / ROWS)),
        })
        if drop then
            S.lastPayout = drop
            paidAmt = floor((drop.amount or 0) + 0.5)
            S.bannerText = string.format("%s +¥%d", tags[min(4, cnt)], paidAmt)
        end
    end
    if S.floatPool then
        S.floatPool:Spawn(cnt >= 2 and "crit" or "heal", paidAmt, bx, by, {
            prefix = "",
            sign = true,
            suffix = "",
            height = cnt >= 2 and 24 or 20,
        })
    end
    S.vfxList[#S.vfxList + 1] = {
        x = bx, y = by, t = 0, dur = 0.42, sz = 54 + cnt * 14,
    }
    Audio.Play("sfx_line_clear", 1.0, 0.95 + cnt * 0.06)

    if S.lines >= TARGET_LINES then
        finishRound("达成消行目标 · 满单交差!")
    end
end

local function clearFullLines()
    local clearedRows = {}
    local writeRow = ROWS
    local newBoard = {}
    for r = 1, ROWS do
        newBoard[r] = {}
        for c = 1, COLS do newBoard[r][c] = 0 end
    end
    for r = ROWS, 1, -1 do
        local full = true
        for c = 1, COLS do
            if S.board[r][c] == 0 then full = false break end
        end
        if full then
            clearedRows[#clearedRows + 1] = r
        else
            for c = 1, COLS do newBoard[writeRow][c] = S.board[r][c] end
            writeRow = writeRow - 1
        end
    end
    S.board = newBoard
    if #clearedRows > 0 then
        settleLineClear(clearedRows)
    end
end

local function lockPiece()
    if not S.cur then return end
    for _, c in ipairs(S.cur.cells) do
        local gx = S.cur.x + c[1]
        local gy = S.cur.y + c[2]
        if gy >= 0 and gy < ROWS and gx >= 0 and gx < COLS then
            S.board[gy + 1][gx + 1] = S.cur.spr
        end
    end
    S.score = S.score + 20
    S.lockTimer = 0
    S.lockResets = 0
    S.holdUsed = false
    clearFullLines()
    if S.phase == "done" then return end

    S.cur = spawnPieceFrom(S.nextShape)
    S.nextShape = pullShape()
    if not fits(S.cur, S.cur.x, S.cur.y) then
        finishRound("堆顶封舱 · 结算本局")
    end
    notifyRefresh()
end

local function tryResetLockDelay()
    if S.cur and not fits(S.cur, S.cur.x, S.cur.y + 1) and S.lockResets < 4 then
        S.lockTimer = 0
        S.lockResets = S.lockResets + 1
    end
end

local function movePiece(dx)
    if S.phase ~= "play" or not S.cur then return false end
    if fits(S.cur, S.cur.x + dx, S.cur.y) then
        S.cur.x = S.cur.x + dx
        tryResetLockDelay()
        Audio.Play("wb_click")
        return true
    end
    return false
end

local function rotatePiece()
    if S.phase ~= "play" or not S.cur then return false end
    if S.cur.id == 2 then return true end
    local minX, maxX, minY, maxY = 99, -99, 99, -99
    for _, c in ipairs(S.cur.cells) do
        minX, maxX = min(minX, c[1]), max(maxX, c[1])
        minY, maxY = min(minY, c[2]), max(maxY, c[2])
    end
    local cx = (minX + maxX) * 0.5
    local cy = (minY + maxY) * 0.5
    local rot = {}
    for i, c in ipairs(S.cur.cells) do
        local rx = floor(-(c[2] - cy) + cx + 0.5)
        local ry = floor((c[1] - cx) + cy + 0.5)
        rot[i] = { rx, ry }
    end
    local kicks = { 0, -1, 1, -2, 2 }
    for _, kx in ipairs(kicks) do
        if fits(S.cur, S.cur.x + kx, S.cur.y, rot) then
            S.cur.cells = rot
            S.cur.x = S.cur.x + kx
            tryResetLockDelay()
            Audio.Play("wb_click")
            return true
        end
    end
    return false
end

local function hardDrop()
    if S.phase ~= "play" or not S.cur then return false end
    local moved = 0
    while fits(S.cur, S.cur.x, S.cur.y + 1) do
        S.cur.y = S.cur.y + 1
        moved = moved + 1
    end
    S.score = S.score + moved * 3
    lockPiece()
    Audio.Play("sfx_wood_drop")
    return true
end

local function holdCurrent()
    if S.phase ~= "play" or not S.cur or S.holdUsed then return false end
    S.holdUsed = true
    local curCfg = S.cur.cfg
    if S.holdShape then
        local swap = S.holdShape
        S.holdShape = curCfg
        S.cur = spawnPieceFrom(swap)
    else
        S.holdShape = curCfg
        S.cur = spawnPieceFrom(S.nextShape)
        S.nextShape = pullShape()
    end
    S.lockTimer = 0
    S.lockResets = 0
    Audio.Play("sfx_card_flip")
    notifyRefresh()
    return true
end

function ArcadeTetris.Reset()
    S.phase = "play"
    S.board = {}
    for r = 1, ROWS do
        S.board[r] = {}
        for c = 1, COLS do S.board[r][c] = 0 end
    end
    -- 预铺底 2 行随机半满货箱，开局 2~3 块即可触发首次消行正反馈
    local gaps = { { 4, 8 }, { 2, 7 } }
    for rowOffset = 1, 2 do
        local r = ROWS - rowOffset + 1
        local g = gaps[rowOffset]
        for c = 1, COLS do
            if c ~= g[1] and c ~= g[2] then
                S.board[r][c] = ((r + c) % 6) + 1
            end
        end
    end
    S.bag = {}
    refillBag()
    S.cur = spawnPieceFrom(SHAPES[1]) -- I型起手极易首行连消
    S.holdShape = nil
    S.holdUsed = false
    S.nextShape = pullShape()
    S.score = 0
    S.lines = 0
    S.multiClears = 0
    S.bestCombo = 0
    S.timeLeft = ROUND_SEC
    S.fallAccum = 0
    S.fallInterval = 0.58
    S.lockTimer = 0
    S.lockResets = 0
    S.bannerText = "底排留空2格 · 旋转滑落连消!"
    S.bannerT = 2.0
    S.settled = false
    S.lastPayout = nil
    S.vfxList = {}
    if not S.floatPool then
        S.floatPool = NumberFont.CreateFloatPool()
    else
        S.floatPool:Clear()
    end
    notifyRefresh()
end

function ArcadeTetris.SetCallbacks(onSettle, onRefresh, rng, canAffordFn)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAffordFn = canAffordFn
end

function ArcadeTetris.GetState()
    return S
end

function ArcadeTetris.GetHudStatus()
    if S.phase == "done" then
        return string.format("消%d行 · 战果%d分", S.lines, floor(S.score + 0.5)), "再来一局", "gold"
    end
    return string.format("消%d/%d行 · 余%ds", S.lines, TARGET_LINES, max(0, floor(S.timeLeft + 0.5))), "▼ 速降", "gold"
end

function ArcadeTetris.GetControls()
    if S.phase == "done" then
        return {
            { id = "restart", label = "再来一局", variant = "gold" },
        }
    end
    return {
        { id = "left",   label = "◀ 左",  variant = "slate" },
        { id = "right",  label = "▶ 右",  variant = "slate" },
        { id = "rotate", label = "旋转",   variant = "cyan" },
        { id = "drop",   label = "▼ 速降", variant = "gold" },
    }
end

function ArcadeTetris.OnControl(ctrlId)
    if S.phase == "done" and ctrlId == "restart" then
        if S.canAffordFn and not S.canAffordFn(STEP_EN_COST, true) then return false end
        ArcadeTetris.Reset()
        return true
    end
    if ctrlId == "left" then return movePiece(-1)
    elseif ctrlId == "right" then return movePiece(1)
    elseif ctrlId == "rotate" then return rotatePiece()
    elseif ctrlId == "drop" then return hardDrop()
    elseif ctrlId == "hold" then return holdCurrent()
    end
    return false
end

function ArcadeTetris.PrimaryAction()
    if S.phase == "done" then
        if S.canAffordFn and not S.canAffordFn(STEP_EN_COST, true) then return false end
        ArcadeTetris.Reset()
        return true
    end
    return hardDrop()
end

function ArcadeTetris.OnPointerDown(wx, wy, x, y, w, h)
    S.dragStartX = wx
    S.dragStartY = wy
    S.dragSteppedX = 0
    S.dragDropped = false
    return true
end

function ArcadeTetris.OnPointerMove(wx, wy, x, y, w, h)
    if S.phase ~= "play" or not S.dragStartX then return false end
    local dx = wx - S.dragStartX
    local dy = wy - S.dragStartY
    local stepW = 16
    local wantSteps = floor(dx / stepW)
    while wantSteps > S.dragSteppedX do
        movePiece(1)
        S.dragSteppedX = S.dragSteppedX + 1
    end
    while wantSteps < S.dragSteppedX do
        movePiece(-1)
        S.dragSteppedX = S.dragSteppedX - 1
    end
    if not S.dragDropped and dy >= 28 and abs(dx) < 26 then
        S.dragDropped = true
        hardDrop()
    end
    return true
end

function ArcadeTetris.OnPointerUp()
    S.dragStartX = nil
    S.dragStartY = nil
    S.dragDropped = false
    return true
end

function ArcadeTetris.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "done" then
        return ArcadeTetris.PrimaryAction()
    end
    if S.holdRect and wx >= S.holdRect.x and wx <= S.holdRect.x + S.holdRect.w
        and wy >= S.holdRect.y and wy <= S.holdRect.y + S.holdRect.h then
        return holdCurrent()
    end
    return rotatePiece()
end

function ArcadeTetris.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.bannerT > 0 then S.bannerT = max(0, S.bannerT - step) end
    if S.floatPool then S.floatPool:Update(step) end
    for i = #S.vfxList, 1, -1 do
        local vf = S.vfxList[i]
        vf.t = vf.t + step
        if vf.t >= vf.dur then table.remove(S.vfxList, i) end
    end

    if S.phase ~= "play" or not S.cur then return end
    S.timeLeft = max(0, S.timeLeft - step)
    if S.timeLeft <= 0 then
        finishRound("时间到 · 本局结算")
        return
    end

    local grounded = not fits(S.cur, S.cur.x, S.cur.y + 1)
    if grounded then
        S.lockTimer = S.lockTimer + step
        if S.lockTimer >= LOCK_DELAY_MAX then
            lockPiece()
        end
    else
        S.lockTimer = 0
        S.fallAccum = S.fallAccum + step
        if S.fallAccum >= S.fallInterval then
            S.fallAccum = S.fallAccum - S.fallInterval
            S.cur.y = S.cur.y + 1
        end
    end
end

local function drawFlatTile(nvg, sprIdx, dx, dy, sz, alpha)
    local rec = UITheme.LoadHDImage(nvg, BLOCK_SPR)
    if not rec or not rec.handle or rec.handle <= 0 or (rec.w or 0) <= 4 then
        local c = SPR_COLORS[sprIdx] or SPR_COLORS[1]
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, dx + 0.6, dy + 0.6, sz - 1.2, sz - 1.2, 2.5)
        nvgFillColor(nvg, nvgRGBA(c[1], c[2], c[3], floor(235 * (alpha or 1))))
        nvgFill(nvg)
        return
    end
    local cols, rows = 3, 2
    local col = (sprIdx - 1) % cols
    local row = floor((sprIdx - 1) / cols)
    -- raw_arcade_tetris_flat 实测紧边距 ox=0.05, oy=0.05, fw=0.90, fh=0.90
    local sx = (col + 0.052) / cols * rec.w
    local sy = (row + 0.052) / rows * rec.h
    local sw = (0.896 / cols) * rec.w
    local sh = (0.896 / rows) * rec.h
    local kx, ky = sz / sw, sz / sh
    local paint = nvgImagePattern(nvg, dx - sx * kx, dy - sy * ky, rec.w * kx, rec.h * ky, 0, rec.handle, alpha or 1.0)
    nvgBeginPath(nvg)
    nvgRect(nvg, dx, dy, sz, sz)
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
end

local function drawMiniShape(nvg, shapeCfg, cx, cy, cellSz)
    if not shapeCfg then return end
    local minX, maxX, minY, maxY = 99, -99, 99, -99
    for _, c in ipairs(shapeCfg.cells) do
        minX, maxX = min(minX, c[1]), max(maxX, c[1])
        minY, maxY = min(minY, c[2]), max(maxY, c[2])
    end
    local bw = (maxX - minX + 1) * cellSz
    local bh = (maxY - minY + 1) * cellSz
    local ox = cx - bw * 0.5 - minX * cellSz
    local oy = cy - bh * 0.5 - minY * cellSz
    for _, c in ipairs(shapeCfg.cells) do
        drawFlatTile(nvg, shapeCfg.spr, ox + c[1] * cellSz, oy + c[2] * cellSz, cellSz - 0.5, 1.0)
    end
end

function ArcadeTetris.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    UITheme.DrawImageFit(nvg, BG_TEX, x, y, w, h, 1.0, "cover")

    -- 1. 计算居中略偏左的纯平 10x16 棋盘与右侧简洁信息列
    local padY = 8
    local cell = max(10, floor((h - padY * 2) / ROWS))
    local boardW = cell * COLS
    local boardH = cell * ROWS
    local sideW = 94
    local gap = 12
    local totalW = boardW + gap + sideW
    local bx = floor(x + max(10, (w - totalW) * 0.5))
    local by = floor(y + (h - boardH) * 0.5)
    S.boardRect = { x = bx, y = by, w = boardW, h = boardH, cell = cell }

    -- 棋盘底板 + 统一浅青黑霓虹边（与 scene_tetris.png 融合一体，无重金属借皮边框）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx - 3, by - 3, boardW + 6, boardH + 6, 7)
    nvgFillColor(nvg, nvgRGBA(10, 16, 36, 224))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.5)
    nvgStrokeColor(nvg, nvgRGBA(72, 198, 255, 165))
    nvgStroke(nvg)

    -- 微弱网格线
    nvgBeginPath(nvg)
    for c = 1, COLS - 1 do
        nvgMoveTo(nvg, bx + c * cell, by)
        nvgLineTo(nvg, bx + c * cell, by + boardH)
    end
    for r = 1, ROWS - 1 do
        nvgMoveTo(nvg, bx, by + r * cell)
        nvgLineTo(nvg, bx + boardW, by + r * cell)
    end
    nvgStrokeWidth(nvg, 0.7)
    nvgStrokeColor(nvg, nvgRGBA(65, 105, 165, 52))
    nvgStroke(nvg)

    -- 已落稳方块
    for r = 1, ROWS do
        for c = 1, COLS do
            local spr = S.board[r] and S.board[r][c] or 0
            if spr > 0 then
                drawFlatTile(nvg, spr, bx + (c - 1) * cell + 0.3, by + (r - 1) * cell + 0.3, cell - 0.6, 1.0)
            end
        end
    end

    -- 落地虚影 + 当前下落方块
    if S.phase == "play" and S.cur then
        local gy = S.cur.y
        while fits(S.cur, S.cur.x, gy + 1) do
            gy = gy + 1
        end
        local gc = SPR_COLORS[S.cur.spr] or SPR_COLORS[1]
        for _, c in ipairs(S.cur.cells) do
            local cx = bx + (S.cur.x + c[1]) * cell
            local cy = by + (gy + c[2]) * cell
            nvgBeginPath(nvg)
            nvgRoundedRect(nvg, cx + 1.2, cy + 1.2, cell - 2.4, cell - 2.4, 2)
            nvgStrokeWidth(nvg, 1.3)
            nvgStrokeColor(nvg, nvgRGBA(gc[1], gc[2], gc[3], 130))
            nvgStroke(nvg)
        end
        for _, c in ipairs(S.cur.cells) do
            local cx = S.cur.x + c[1]
            local cy = S.cur.y + c[2]
            if cy >= 0 then
                drawFlatTile(nvg, S.cur.spr, bx + cx * cell + 0.3, by + cy * cell + 0.3, cell - 0.6, 1.0)
            end
        end
    end

    -- 2. 右侧简洁扁平数据区：暂存(可点)、下个预览、战绩卡片
    local sx = bx + boardW + gap
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))

    -- 暂存盒（可点击：保存画布相对坐标供 TapCanvas 1:1 命中）
    local holdH = 60
    S.holdRect = { x = sx - x, y = by - y, w = sideW, h = holdH }
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, by, sideW, holdH, 7)
    nvgFillColor(nvg, nvgRGBA(12, 20, 44, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, S.holdUsed and nvgRGBA(90, 110, 145, 110) or nvgRGBA(96, 212, 255, 150))
    nvgStroke(nvg)
    nvgFontSize(nvg, 10)
    nvgFillColor(nvg, nvgRGBA(145, 224, 255, 235))
    nvgText(nvg, sx + sideW * 0.5, by + 11, "暂存 (点换)", nil)
    if S.holdShape then
        drawMiniShape(nvg, S.holdShape, sx + sideW * 0.5, by + 37, 10)
    end

    -- 下个预览盒
    local nextY = by + holdH + 8
    local nextH = 62
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, nextY, sideW, nextH, 7)
    nvgFillColor(nvg, nvgRGBA(12, 20, 44, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(172, 118, 255, 150))
    nvgStroke(nvg)
    nvgFontSize(nvg, 10)
    nvgFillColor(nvg, nvgRGBA(218, 185, 255, 240))
    nvgText(nvg, sx + sideW * 0.5, nextY + 11, "下一个", nil)
    drawMiniShape(nvg, S.nextShape, sx + sideW * 0.5, nextY + 38, 10)

    -- 战绩小牌
    local infoY = nextY + nextH + 8
    local infoH = max(72, boardH - (holdH + nextH + 16))
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, sx, infoY, sideW, infoH, 7)
    nvgFillColor(nvg, nvgRGBA(12, 20, 44, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.2)
    nvgStrokeColor(nvg, nvgRGBA(72, 198, 255, 130))
    nvgStroke(nvg)

    nvgFontSize(nvg, 11.5)
    nvgFillColor(nvg, nvgRGBA(255, 222, 115, 255))
    nvgText(nvg, sx + sideW * 0.5, infoY + 18, string.format("消行 %d/%d", S.lines, TARGET_LINES), nil)
    nvgFontSize(nvg, 11)
    nvgFillColor(nvg, nvgRGBA(225, 242, 255, 245))
    nvgText(nvg, sx + sideW * 0.5, infoY + 40, string.format("%d 分", floor(S.score + 0.5)), nil)
    nvgFontSize(nvg, 10.5)
    nvgFillColor(nvg, nvgRGBA(135, 238, 205, 245))
    nvgText(nvg, sx + sideW * 0.5, infoY + 60, string.format("余 %d 秒", max(0, floor(S.timeLeft + 0.5))), nil)

    -- 消行爆闪
    for _, vf in ipairs(S.vfxList) do
        local f = max(1, min(6, 1 + floor((vf.t / vf.dur) * 6)))
        SpriteSheet.DrawGridIcon(nvg, VFX_BURST, f, 3, 2, vf.x - vf.sz * 0.5, vf.y - vf.sz * 0.5, vf.sz, vf.sz)
    end
    if S.floatPool then S.floatPool:Render(nvg) end

    if S.bannerT > 0 and S.bannerText ~= "" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 4, by + 10, boardW - 8, 22, 11)
        nvgFillColor(nvg, nvgRGBA(10, 18, 42, 230))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(105, 232, 255, 235))
        nvgStroke(nvg)
        nvgFontSize(nvg, 10.5)
        nvgFillColor(nvg, nvgRGBA(255, 236, 130, 255))
        nvgText(nvg, bx + boardW * 0.5, by + 21, S.bannerText, nil)
    end

    nvgRestore(nvg)
end

function ArcadeTetris.OnExit()
    if S.floatPool then S.floatPool:Clear() end
end

return ArcadeTetris
