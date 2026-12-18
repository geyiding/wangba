-- ============================================================================
-- ArcadeMatch3: 《宝石工坊 · 璀璨连消》经典 6x6 宝石三消玩法
--   * 点击或滑动互换相邻宝石（带 0.16s 平滑换位/回弹与重力下落动画）
--   * 四消生成横/竖条纹清行宝石，五消召唤彩虹魔力鸟清全屏同色
--   * 底部街机控制键仅提供「提示可消」（仅发光高亮，绝不代打）与「洗牌重排」
-- ============================================================================
local UITheme = require("ui/UITheme")
local SpriteSheet = require("ui/SpriteSheet")
local NumberFont = require("ui/NumberFont")
local Audio = require("core/AudioService")

local ArcadeMatch3 = {}

local floor, min, max, abs, sin = math.floor, math.min, math.max, math.abs, math.sin

local BG_TEX    = "Textures/ui_hd/pc/scene_match3.png"
local GEM_SPR   = "Textures/ui_hd/pc/manual/arcade_match3_gems.png"
local VFX_FIRE  = "Textures/ui_hd/pc/vfx/vfx_fire.png"
local VFX_BURST = "Textures/ui_hd/pc/vfx/vfx_burst.png"

local N = 6
local NUM_COLORS = 5
local BIRD_ID = 6
local MOVES_PER_STAGE = 14
local QUOTAS = { 900, 1650 }
local STEP_EN_COST = 3

local S = {
    phase = "idle", -- "idle" | "swap_anim" | "revert_anim" | "cascade" | "stage_clear" | "done"
    stage = 1,
    movesLeft = MOVES_PER_STAGE,
    score = 0,
    quota = QUOTAS[1],
    combo = 0,
    birdsUsed = 0,
    board = {},     -- board[r][c] = { color=1..6, stripe=nil|"row"|"col", fallDy=0 }
    sel = nil,
    dragStart = nil,
    swapInfo = nil, -- { r1, c1, r2, c2, t, dur }
    cascadeT = 0,
    stageWaitT = 0,
    hintPair = nil, -- { r1, c1, r2, c2 }
    hintT = 0,
    bannerT = 0,
    bannerText = "",
    settledStages = 0,
    lastPayout = nil,
    vfxList = {},
    floatPool = nil,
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

local function boardLayout(x, y, w, h)
    local padY = 8
    local cellSz = floor(min((h - padY * 2) / N, (w * 0.62) / N))
    cellSz = max(24, min(39, cellSz))
    local bw = cellSz * N
    local bh = cellSz * N
    local hudW = 92
    local gap = 10
    local startX = floor(x + max(8, (w - (bw + gap + hudW)) * 0.5))
    local by = floor(y + (h - bh) * 0.5)
    local hudX = startX + bw + gap
    return startX, by, bw, bh, cellSz, hudX, hudW
end

local function findMatches(board)
    local matched = {}
    local runs = {}
    -- Horizontal
    for r = 1, N do
        local c = 1
        while c <= N do
            local col = board[r][c] and board[r][c].color or 0
            local c2 = c + 1
            while c2 <= N and col >= 1 and col <= NUM_COLORS and board[r][c2] and board[r][c2].color == col do
                c2 = c2 + 1
            end
            local len = c2 - c
            if len >= 3 then
                local cells = {}
                for k = c, c2 - 1 do
                    matched[r .. ":" .. k] = { r = r, c = k }
                    cells[#cells + 1] = { r = r, c = k }
                end
                runs[#runs + 1] = { len = len, color = col, dir = "row", cells = cells }
            end
            c = c2
        end
    end
    -- Vertical
    for c = 1, N do
        local r = 1
        while r <= N do
            local col = board[r][c] and board[r][c].color or 0
            local r2 = r + 1
            while r2 <= N and col >= 1 and col <= NUM_COLORS and board[r2][c] and board[r2][c].color == col do
                r2 = r2 + 1
            end
            local len = r2 - r
            if len >= 3 then
                local cells = {}
                for k = r, r2 - 1 do
                    matched[k .. ":" .. c] = { r = k, c = c }
                    cells[#cells + 1] = { r = k, c = c }
                end
                runs[#runs + 1] = { len = len, color = col, dir = "col", cells = cells }
            end
            r = r2
        end
    end
    return matched, runs
end

local function fillInitialBoard()
    S.board = {}
    for r = 1, N do
        S.board[r] = {}
        for c = 1, N do
            local col = randInt(1, NUM_COLORS)
            while (c >= 3 and S.board[r][c - 1].color == col and S.board[r][c - 2].color == col)
                or (r >= 3 and S.board[r - 1][c].color == col and S.board[r - 2][c].color == col) do
                col = (col % NUM_COLORS) + 1
            end
            S.board[r][c] = { color = col, stripe = nil, fallDy = 0 }
        end
    end
end

local function findValidMove()
    local b = S.board
    local function swapTest(r1, c1, r2, c2)
        if not b[r1][c1] or not b[r2][c2] then return false end
        if b[r1][c1].color == BIRD_ID or b[r2][c2].color == BIRD_ID then return true end
        b[r1][c1], b[r2][c2] = b[r2][c2], b[r1][c1]
        local _, runs = findMatches(b)
        b[r1][c1], b[r2][c2] = b[r2][c2], b[r1][c1]
        return #runs > 0
    end
    for r = 1, N do
        for c = 1, N do
            if c < N and swapTest(r, c, r, c + 1) then return { r1 = r, c1 = c, r2 = r, c2 = c + 1 } end
            if r < N and swapTest(r, c, r + 1, c) then return { r1 = r, c1 = c, r2 = r + 1, c2 = c } end
        end
    end
    return nil
end

local function ensurePlayableBoard()
    if findValidMove() then return true end
    for _ = 1, 10 do
        fillInitialBoard()
        if findValidMove() then
            S.bannerText = "无棋可走 · 已自动重洗宝石盘"
            S.bannerT = 1.4
            return true
        end
    end
    return false
end

local function setupStage(stageNum)
    S.stage = stageNum
    S.phase = "idle"
    S.movesLeft = MOVES_PER_STAGE
    S.quota = QUOTAS[stageNum] or QUOTAS[#QUOTAS]
    S.combo = 0
    S.sel = nil
    S.swapInfo = nil
    S.hintPair = nil
    S.hintT = 0
    fillInitialBoard()
    -- 保证第2行起手就有魔力鸟方便测试五消高潮反馈（可自行选择配对任意宝石）
    if stageNum == 1 then
        S.board[3][3].color = BIRD_ID
    end
    ensurePlayableBoard()
    S.bannerText = (stageNum == 1) and "点或滑两枚相邻宝石消分 · 魔力鸟消同色!" or "终局急单! 14步冲击目标分!"
    S.bannerT = 2.0
    notifyRefresh()
end

function ArcadeMatch3.Reset()
    S.score = 0
    S.birdsUsed = 0
    S.settledStages = 0
    S.lastPayout = nil
    S.vfxList = {}
    if not S.floatPool then
        S.floatPool = NumberFont.CreateFloatPool()
    else
        S.floatPool:Clear()
    end
    setupStage(1)
end

function ArcadeMatch3.SetCallbacks(onSettle, onRefresh, rng, canAffordFn)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
    S.rng = rng
    S.canAffordFn = canAffordFn
end

function ArcadeMatch3.GetState()
    return S
end

function ArcadeMatch3.GetHudStatus()
    if S.phase == "done" then
        local txt = (S.lastPayout and S.lastPayout.text) or string.format("%d分", floor(S.score + 0.5))
        return string.format("总分%d · %s", floor(S.score + 0.5), txt), "再来一局", "gold"
    end
    return string.format("%d/2关·%d分·%d步", S.stage, floor(S.score + 0.5), S.movesLeft),
        "提示可消", "cyan"
end

function ArcadeMatch3.GetControls()
    if S.phase == "done" then
        return {
            { id = "restart", label = "再来一局", variant = "gold" },
        }
    end
    return {
        { id = "hint",    label = S.hintPair and "高亮提示中" or "提示可消", variant = "cyan" },
        { id = "shuffle", label = "洗牌重排", variant = "slate" },
    }
end

local function settleStageReward(won, isFinalEnd)
    S.settledStages = S.settledStages + 1
    local ratio = min(1.5, S.score / max(1, S.quota))
    local yMul = min(2.2, (0.45 + ratio * 0.52 + S.birdsUsed * 0.12) * (won and 1.25 or 0.90))
    if S.onSettle then
        local _, drop = S.onSettle({
            chargeEn = STEP_EN_COST,
            yieldMul = yMul,
            minTier = (won and S.birdsUsed >= 1 and "gold") or (won and "purple") or "blue",
            isRoundEnd = isFinalEnd == true,
            fxX = 0.36,
            fxY = 0.50,
        })
        if drop then S.lastPayout = drop end
    end
end

local function spawnGemVfx(r, c, kind)
    local bx, by, _, _, cellSz = boardLayout(S.view.x, S.view.y, S.view.w, S.view.h)
    local cx = bx + (c - 0.5) * cellSz
    local cy = by + (r - 0.5) * cellSz
    S.vfxList[#S.vfxList + 1] = {
        kind = kind or "burst",
        x = cx, y = cy, t = 0, dur = 0.36, sz = cellSz * 1.45,
    }
end

local function addFloat(pts, style, r, c)
    if not S.floatPool then return end
    local bx, by, _, _, cellSz = boardLayout(S.view.x, S.view.y, S.view.w, S.view.h)
    S.floatPool:Spawn(style or "crit", pts, bx + (c - 0.5) * cellSz, by + (r - 0.5) * cellSz, {
        prefix = "",
        sign = true,
        suffix = "",
        height = (style == "crit") and 24 or 20,
    })
end

local function collapseAndRefill()
    local bx, by, _, _, cellSz = boardLayout(S.view.x, S.view.y, S.view.w, S.view.h)
    local _ = bx, by
    for c = 1, N do
        local writeR = N
        for r = N, 1, -1 do
            if S.board[r][c] then
                if writeR ~= r then
                    local cell = S.board[r][c]
                    cell.fallDy = (cell.fallDy or 0) + (r - writeR) * cellSz
                    S.board[writeR][c] = cell
                    S.board[r][c] = nil
                end
                writeR = writeR - 1
            end
        end
        for r = writeR, 1, -1 do
            local distRows = (writeR - r + 2)
            S.board[r][c] = {
                color = randInt(1, NUM_COLORS),
                stripe = nil,
                fallDy = -distRows * cellSz,
            }
        end
    end
end

local function expandStripedClears(matched)
    local queue = {}
    for _, pos in pairs(matched) do queue[#queue + 1] = pos end
    local head = 1
    while head <= #queue do
        local p = queue[head]
        head = head + 1
        local g = S.board[p.r] and S.board[p.r][p.c]
        if g and g.stripe == "row" then
            for cc = 1, N do
                local key = p.r .. ":" .. cc
                if not matched[key] then
                    matched[key] = { r = p.r, c = cc }
                    queue[#queue + 1] = matched[key]
                end
            end
        elseif g and g.stripe == "col" then
            for rr = 1, N do
                local key = rr .. ":" .. p.c
                if not matched[key] then
                    matched[key] = { r = rr, c = p.c }
                    queue[#queue + 1] = matched[key]
                end
            end
        end
    end
end

local function resolveMatchedRuns(matched, runs, pivotR, pivotC)
    expandStripedClears(matched)
    local count = 0
    local centerR, centerC = pivotR or 3, pivotC or 3
    for _, pos in pairs(matched) do
        count = count + 1
        centerR, centerC = pos.r, pos.c
        spawnGemVfx(pos.r, pos.c, "burst")
        S.board[pos.r][pos.c] = nil
    end
    local maxRunLen = 3
    for _, run in ipairs(runs) do
        maxRunLen = max(maxRunLen, run.len or 3)
        local mid = run.cells[floor(#run.cells * 0.5) + 1] or run.cells[1]
        if run.len >= 5 then
            S.board[mid.r][mid.c] = { color = BIRD_ID, stripe = nil, fallDy = 0 }
            S.bannerText = "五连召出【魔力鸟】! 与任一宝石互换清全屏同色!"
            S.bannerT = 1.8
        elseif run.len == 4 then
            S.board[mid.r][mid.c] = { color = run.color, stripe = run.dir, fallDy = 0 }
            S.bannerText = (run.dir == "row") and "四消横扫宝石! 再消引爆整行!" or "四消纵贯宝石! 再消引爆整列!"
            S.bannerT = 1.45
        end
    end
    S.combo = S.combo + 1
    local pts = count * 35 * max(1, S.combo)
    S.score = S.score + pts
    local directCash = (maxRunLen >= 5 and 28) or (maxRunLen == 4 and 12) or max(2, floor(count * 0.9 * S.combo))
    local directTier = (maxRunLen >= 5 and "gold") or ((maxRunLen == 4 or S.combo >= 2) and "purple") or "blue"
    local shownAmt = directCash
    if S.onSettle then
        local bx, by, _, _, cellSz = boardLayout(S.view.x, S.view.y, S.view.w, S.view.h)
        local _, drop = S.onSettle({
            chargeEn = 0,
            directCash = directCash,
            tier = directTier,
            fxLabel = (maxRunLen >= 5 and "五消魔力鸟") or (maxRunLen == 4 and "四消爆行") or "宝石连消",
            fxX = (bx - S.view.x + (centerC - 0.5) * cellSz) / max(1, S.view.w),
            fxY = (by - S.view.y + (centerR - 0.5) * cellSz) / max(1, S.view.h),
        })
        if drop then S.lastPayout = drop; shownAmt = floor((drop.amount or 0) + 0.5) end
    end
    addFloat(shownAmt, S.combo >= 2 and "crit" or "heal", centerR, centerC)
    if S.combo >= 2 then
        Audio.Play("sfx_gem_sparkle", 1.0, min(1.38, 1.0 + (S.combo - 1) * 0.08))
    else
        Audio.Play("sfx_bubble_pop")
    end
    collapseAndRefill()
    S.phase = "cascade"
    S.cascadeT = 0.24
end

local function triggerMagicBird(birdR, birdC, targetColor)
    if targetColor < 1 or targetColor > NUM_COLORS then
        targetColor = randInt(1, NUM_COLORS)
    end
    S.birdsUsed = S.birdsUsed + 1
    S.board[birdR][birdC] = nil
    local cleared = 0
    for r = 1, N do
        for c = 1, N do
            if S.board[r][c] and S.board[r][c].color == targetColor then
                cleared = cleared + 1
                spawnGemVfx(r, c, "fire")
                S.board[r][c] = nil
            end
        end
    end
    local pts = (cleared + 1) * 70
    S.score = S.score + pts
    local birdCash = 34 + cleared * 2
    local shownAmt = birdCash
    if S.onSettle then
        local bx, by, _, _, cellSz = boardLayout(S.view.x, S.view.y, S.view.w, S.view.h)
        local _, drop = S.onSettle({
            chargeEn = 0,
            directCash = birdCash,
            tier = "red",
            fxLabel = "魔力鸟清屏",
            fxX = (bx - S.view.x + (birdC - 0.5) * cellSz) / max(1, S.view.w),
            fxY = (by - S.view.y + (birdR - 0.5) * cellSz) / max(1, S.view.h),
        })
        if drop then S.lastPayout = drop; shownAmt = floor((drop.amount or 0) + 0.5) end
    end
    addFloat(shownAmt, "crit", birdR, birdC)
    S.bannerText = string.format("魔力鸟全屏清 %d 枚! +¥%d", cleared, shownAmt)
    S.bannerT = 1.8
    Audio.Play("sfx_magic_cast")
    collapseAndRefill()
    S.phase = "cascade"
    S.cascadeT = 0.28
end

local function beginSwap(r1, c1, r2, c2)
    if S.phase ~= "idle" then return false end
    if S.movesLeft <= 0 then return false end
    if S.movesLeft == MOVES_PER_STAGE and S.canAffordFn and not S.canAffordFn(STEP_EN_COST, S.stage == 1) then
        return false
    end
    S.sel = nil
    S.hintPair = nil
    S.hintT = 0
    S.board[r1][c1], S.board[r2][c2] = S.board[r2][c2], S.board[r1][c1]
    S.swapInfo = { r1 = r1, c1 = c1, r2 = r2, c2 = c2, t = 0, dur = 0.16 }
    S.phase = "swap_anim"
    Audio.Play("sfx_bubble_pop", 0.65, 1.12)
    return true
end

function ArcadeMatch3.OnControl(ctrlId)
    if S.phase == "done" and ctrlId == "restart" then
        ArcadeMatch3.Reset()
        return true
    end
    if ctrlId == "hint" and S.phase == "idle" then
        local mv = findValidMove()
        if mv then
            S.hintPair = mv
            S.hintT = 3.2
            S.bannerText = "已为你标出可消的一对，请手动互换!"
            S.bannerT = 1.4
            Audio.Play("wb_click")
            notifyRefresh()
            return true
        end
        ensurePlayableBoard()
        return true
    elseif ctrlId == "shuffle" and S.phase == "idle" then
        fillInitialBoard()
        ensurePlayableBoard()
        S.sel = nil
        S.hintPair = nil
        S.bannerText = "棋盘已重新洗牌!"
        S.bannerT = 1.2
        Audio.Play("sfx_card_flip")
        notifyRefresh()
        return true
    end
    return false
end

function ArcadeMatch3.PrimaryAction()
    if S.phase == "done" then
        ArcadeMatch3.Reset()
        return true
    end
    return ArcadeMatch3.OnControl("hint")
end

local function hitGem(wx, wy, x, y, w, h)
    local bx, by, _, _, cellSz = boardLayout(x, y, w, h)
    local c = floor((wx - bx) / cellSz) + 1
    local r = floor((wy - by) / cellSz) + 1
    if r >= 1 and r <= N and c >= 1 and c <= N then
        return r, c
    end
    return nil, nil
end

function ArcadeMatch3.OnPointerDown(wx, wy, x, y, w, h)
    if S.phase == "done" then
        ArcadeMatch3.Reset()
        return true
    end
    if S.phase ~= "idle" then return false end
    local r, c = hitGem(wx, wy, x, y, w, h)
    if r and c then
        S.dragStart = { r = r, c = c, wx = wx, wy = wy }
        return true
    end
    return false
end

function ArcadeMatch3.OnPointerMove(wx, wy, x, y, w, h)
    if S.phase ~= "idle" or not S.dragStart then return false end
    local dx = wx - S.dragStart.wx
    local dy = wy - S.dragStart.wy
    if abs(dx) >= 12 or abs(dy) >= 12 then
        local r1, c1 = S.dragStart.r, S.dragStart.c
        local r2, c2 = r1, c1
        if abs(dx) > abs(dy) then
            c2 = c1 + (dx > 0 and 1 or -1)
        else
            r2 = r1 + (dy > 0 and 1 or -1)
        end
        S.dragStart = nil
        if r2 >= 1 and r2 <= N and c2 >= 1 and c2 <= N then
            beginSwap(r1, c1, r2, c2)
        end
        return true
    end
    return false
end

function ArcadeMatch3.OnPointerUp()
    S.dragStart = nil
    return true
end

function ArcadeMatch3.TapCanvas(wx, wy, x, y, w, h)
    if S.phase == "done" then
        ArcadeMatch3.Reset()
        return true
    end
    if S.phase ~= "idle" then return false end
    local r, c = hitGem(wx, wy, x, y, w, h)
    if not r then
        S.sel = nil
        return false
    end
    if not S.sel then
        S.sel = { r = r, c = c }
        Audio.Play("wb_click")
        return true
    end
    local dr = abs(r - S.sel.r)
    local dc = abs(c - S.sel.c)
    if dr + dc == 1 then
        return beginSwap(S.sel.r, S.sel.c, r, c)
    elseif dr + dc == 0 then
        S.sel = nil
    else
        S.sel = { r = r, c = c }
        Audio.Play("wb_click")
    end
    return true
end

function ArcadeMatch3.Tick(dt)
    local step = min(0.05, max(0, dt or 0))
    if S.bannerT > 0 then S.bannerT = max(0, S.bannerT - step) end
    if S.hintT > 0 then
        S.hintT = max(0, S.hintT - step)
        if S.hintT <= 0 then S.hintPair = nil; notifyRefresh() end
    end
    if S.floatPool then S.floatPool:Update(step) end
    for i = #S.vfxList, 1, -1 do
        local vf = S.vfxList[i]
        vf.t = vf.t + step
        if vf.t >= vf.dur then table.remove(S.vfxList, i) end
    end

    -- 宝石平滑下落补间
    for r = 1, N do
        for c = 1, N do
            local g = S.board[r] and S.board[r][c]
            if g and abs(g.fallDy or 0) > 0.3 then
                g.fallDy = g.fallDy * max(0, 1 - step * 15)
                if abs(g.fallDy) < 0.5 then g.fallDy = 0 end
            end
        end
    end

    if S.phase == "swap_anim" and S.swapInfo then
        S.swapInfo.t = S.swapInfo.t + step
        if S.swapInfo.t >= S.swapInfo.dur then
            local sw = S.swapInfo
            S.swapInfo = nil
            local g1 = S.board[sw.r1][sw.c1]
            local g2 = S.board[sw.r2][sw.c2]
            if g1 and g2 and (g1.color == BIRD_ID or g2.color == BIRD_ID) then
                S.movesLeft = max(0, S.movesLeft - 1)
                S.combo = 0
                if g1.color == BIRD_ID then
                    triggerMagicBird(sw.r1, sw.c1, g2.color)
                else
                    triggerMagicBird(sw.r2, sw.c2, g1.color)
                end
                notifyRefresh()
            else
                local matched, runs = findMatches(S.board)
                if #runs > 0 then
                    S.movesLeft = max(0, S.movesLeft - 1)
                    S.combo = 0
                    resolveMatchedRuns(matched, runs, sw.r2, sw.c2)
                    notifyRefresh()
                else
                    -- 无效互换平滑回弹，不扣步数
                    S.board[sw.r1][sw.c1], S.board[sw.r2][sw.c2] = S.board[sw.r2][sw.c2], S.board[sw.r1][sw.c1]
                    S.swapInfo = { r1 = sw.r2, c1 = sw.c2, r2 = sw.r1, c2 = sw.c1, t = 0, dur = 0.14 }
                    S.phase = "revert_anim"
                    S.bannerText = "未成三连 · 已弹回"
                    S.bannerT = 0.9
                end
            end
        end
    elseif S.phase == "revert_anim" and S.swapInfo then
        S.swapInfo.t = S.swapInfo.t + step
        if S.swapInfo.t >= S.swapInfo.dur then
            S.swapInfo = nil
            S.phase = "idle"
        end
    elseif S.phase == "cascade" then
        S.cascadeT = S.cascadeT - step
        if S.cascadeT <= 0 then
            local matched, runs = findMatches(S.board)
            if #runs > 0 then
                resolveMatchedRuns(matched, runs)
            else
                if S.score >= S.quota then
                    local isLast = (S.stage >= #QUOTAS)
                    settleStageReward(true, isLast)
                    if not isLast then
                        S.phase = "stage_clear"
                        S.stageWaitT = 1.05
                        S.bannerText = "第1关达标! 进入第2关急单!"
                        S.bannerT = 1.6
                    else
                        S.phase = "done"
                        S.bannerText = "两关全破 · 工坊满赏交差!"
                        S.bannerT = 2.6
                    end
                    notifyRefresh()
                elseif S.movesLeft <= 0 then
                    settleStageReward(false, true)
                    S.phase = "done"
                    S.bannerText = "步数用尽 · 结算本局"
                    S.bannerT = 2.6
                    notifyRefresh()
                else
                    S.phase = "idle"
                    ensurePlayableBoard()
                    notifyRefresh()
                end
            end
        end
    elseif S.phase == "stage_clear" then
        S.stageWaitT = S.stageWaitT - step
        if S.stageWaitT <= 0 then
            setupStage(S.stage + 1)
        end
    end
end

function ArcadeMatch3.Render(nvg, x, y, w, h, t)
    S.view.x, S.view.y, S.view.w, S.view.h = x, y, w, h
    local bx, by, bw, bh, cellSz, hudX, hudW = boardLayout(x, y, w, h)

    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)
    UITheme.DrawImageFit(nvg, BG_TEX, x, y, w, h, 1.0, "cover")

    -- 1. 统一直角柔角暗紫棋盘托底（与 scene_match3.png 丝绒紫金和谐融为一体）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, bx - 4, by - 4, bw + 8, bh + 8, 9)
    nvgFillColor(nvg, nvgRGBA(36, 18, 52, 210))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.4)
    nvgStrokeColor(nvg, nvgRGBA(232, 194, 118, 175))
    nvgStroke(nvg)

    -- 棋盘微弱交替格纹
    for r = 1, N do
        for c = 1, N do
            local gx = bx + (c - 1) * cellSz
            local gy = by + (r - 1) * cellSz
            if (r + c) % 2 == 0 then
                nvgBeginPath(nvg)
                nvgRoundedRect(nvg, gx + 1, gy + 1, cellSz - 2, cellSz - 2, 4)
                nvgFillColor(nvg, nvgRGBA(76, 40, 108, 95))
                nvgFill(nvg)
            end
        end
    end

    -- 计算当前动画换位插值偏移
    local animProg = 0
    if S.swapInfo and S.swapInfo.dur > 0 then
        animProg = min(1, S.swapInfo.t / S.swapInfo.dur)
    end

    -- 2. 渲染宝石（含交换平滑插值、下落插值与条纹标识）
    for r = 1, N do
        for c = 1, N do
            local g = S.board[r] and S.board[r][c]
            if g then
                local gx = bx + (c - 1) * cellSz
                local gy = by + (r - 1) * cellSz + (g.fallDy or 0)
                if S.swapInfo then
                    local sw = S.swapInfo
                    local inv = 1 - animProg
                    if r == sw.r1 and c == sw.c1 then
                        gx = gx + (sw.c2 - sw.c1) * cellSz * inv
                        gy = gy + (sw.r2 - sw.r1) * cellSz * inv
                    elseif r == sw.r2 and c == sw.c2 then
                        gx = gx + (sw.c1 - sw.c2) * cellSz * inv
                        gy = gy + (sw.r1 - sw.r2) * cellSz * inv
                    end
                end

                local pad = (g.color == BIRD_ID) and 1 or 2
                SpriteSheet.DrawGridIcon(nvg, GEM_SPR, g.color, 3, 2, gx + pad, gy + pad, cellSz - pad * 2, cellSz - pad * 2)

                -- 四消条纹光泽标识
                if g.stripe then
                    nvgBeginPath(nvg)
                    if g.stripe == "row" then
                        nvgRoundedRect(nvg, gx + 4, gy + cellSz * 0.5 - 2, cellSz - 8, 4, 2)
                    else
                        nvgRoundedRect(nvg, gx + cellSz * 0.5 - 2, gy + 4, 4, cellSz - 8, 2)
                    end
                    nvgFillColor(nvg, nvgRGBA(255, 248, 175, 225))
                    nvgFill(nvg)
                end

                -- 选中框
                if S.sel and S.sel.r == r and S.sel.c == c then
                    nvgBeginPath(nvg)
                    nvgRoundedRect(nvg, gx + 1, gy + 1, cellSz - 2, cellSz - 2, 6)
                    nvgStrokeWidth(nvg, 2.2)
                    nvgStrokeColor(nvg, nvgRGBA(255, 232, 105, 245))
                    nvgStroke(nvg)
                end

                -- 提示高亮脉冲框（仅提示，不代操作）
                if S.hintPair and ((r == S.hintPair.r1 and c == S.hintPair.c1) or (r == S.hintPair.r2 and c == S.hintPair.c2)) then
                    local a = floor(150 + 100 * abs(sin((t or 0) * 7)))
                    nvgBeginPath(nvg)
                    nvgRoundedRect(nvg, gx + 1.5, gy + 1.5, cellSz - 3, cellSz - 3, 6)
                    nvgStrokeWidth(nvg, 2.2)
                    nvgStrokeColor(nvg, nvgRGBA(110, 248, 255, a))
                    nvgStroke(nvg)
                end
            end
        end
    end

    -- 3. 右侧统一淡紫金边信息牌（0借用金属边框）
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, hudX, by - 4, hudW, bh + 8, 9)
    nvgFillColor(nvg, nvgRGBA(36, 18, 52, 205))
    nvgFill(nvg)
    nvgStrokeWidth(nvg, 1.3)
    nvgStrokeColor(nvg, nvgRGBA(232, 194, 118, 155))
    nvgStroke(nvg)

    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
    local hx = hudX + hudW * 0.5
    nvgFontSize(nvg, 11)
    nvgFillColor(nvg, nvgRGBA(245, 215, 145, 255))
    nvgText(nvg, hx, by + 16, string.format("第 %d / 2 关", S.stage), nil)

    nvgFontSize(nvg, 10.5)
    nvgFillColor(nvg, nvgRGBA(218, 202, 238, 235))
    nvgText(nvg, hx, by + 44, "目标得分", nil)
    nvgFontSize(nvg, 12.5)
    nvgFillColor(nvg, nvgRGBA(255, 235, 130, 255))
    nvgText(nvg, hx, by + 62, string.format("%d/%d", floor(S.score + 0.5), S.quota), nil)

    -- 进度小条
    local pct = min(1, S.score / max(1, S.quota))
    nvgBeginPath(nvg)
    nvgRoundedRect(nvg, hudX + 10, by + 76, hudW - 20, 6, 3)
    nvgFillColor(nvg, nvgRGBA(20, 10, 32, 220))
    nvgFill(nvg)
    if pct > 0.02 then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, hudX + 10, by + 76, (hudW - 20) * pct, 6, 3)
        nvgFillColor(nvg, nvgRGBA(255, 202, 82, 240))
        nvgFill(nvg)
    end

    nvgFontSize(nvg, 10.5)
    nvgFillColor(nvg, nvgRGBA(218, 202, 238, 235))
    nvgText(nvg, hx, by + 106, "剩余步数", nil)
    nvgFontSize(nvg, 16)
    nvgFillColor(nvg, S.movesLeft <= 4 and nvgRGBA(255, 115, 115, 255) or nvgRGBA(130, 242, 255, 255))
    nvgText(nvg, hx, by + 126, string.format("%d 步", S.movesLeft), nil)

    nvgFontSize(nvg, 9.5)
    nvgFillColor(nvg, nvgRGBA(240, 205, 255, 210))
    nvgText(nvg, hx, by + bh - 26, "四消=整行/列", nil)
    nvgText(nvg, hx, by + bh - 12, "五消=魔力鸟", nil)

    for _, vf in ipairs(S.vfxList) do
        local fi = max(0, min(15, floor((vf.t / vf.dur) * 15)))
        SpriteSheet.DrawAdditiveFrame(nvg, vf.kind == "fire" and VFX_FIRE or VFX_BURST, fi, 4, 4,
            vf.x - vf.sz * 0.5, vf.y - vf.sz * 0.5, vf.sz, vf.sz)
    end
    if S.floatPool then S.floatPool:Render(nvg) end

    if S.bannerT > 0 and S.bannerText ~= "" then
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, bx + 6, by + 6, bw - 12, 22, 11)
        nvgFillColor(nvg, nvgRGBA(36, 14, 54, 232))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1.2)
        nvgStrokeColor(nvg, nvgRGBA(255, 214, 98, 230))
        nvgStroke(nvg)
        nvgFontSize(nvg, 10.5)
        nvgFillColor(nvg, nvgRGBA(255, 238, 152, 255))
        nvgText(nvg, bx + bw * 0.5, by + 17, S.bannerText, nil)
    end

    nvgRestore(nvg)
end

function ArcadeMatch3.OnExit()
    if S.floatPool then S.floatPool:Clear() end
end

return ArcadeMatch3
