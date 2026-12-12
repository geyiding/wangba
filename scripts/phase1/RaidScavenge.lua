-- ============================================================================
-- RaidScavenge: 《八宝粥行动》亲自搜刮小游戏（三角洲式三段仪式）
--   场景里轮换出现可搜刮点（保险箱 / 弹药箱 / 倒地对手 / 医疗箱 / 航空箱）
--   点搜刮点 → ① 密码破译（3 位滚轮对齐）→ ② 转圈探索（指针扫格逐格点亮）
--   → ③ 开出物品 → 点「收下」直接结算 → 切下一个搜刮点
--   全部程序化绘制（NanoVG），不依赖外部美术。
-- ============================================================================
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local RaidScavenge = {}

local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi

-- ---------------------------------------------------------------------------
-- 搜刮点类型：轮换出现，各有收益等级与情绪
-- ---------------------------------------------------------------------------
---@class RaidSpotDef
---@field key string
---@field name string
---@field sub string
---@field tierBonus integer
---@field crack boolean
---@field color number[]

---@type RaidSpotDef[]
RaidScavenge.SPOTS = {
    { key = "safe",     name = "保险箱",   sub = "高价值 · 需破译",   tierBonus = 2, crack = true,  color = { 255, 196,  84 } },
    { key = "ammo",     name = "弹药箱",   sub = "常规物资",          tierBonus = 0, crack = false, color = { 150, 190, 130 } },
    { key = "downed",   name = "倒地对手", sub = "摸他一身好货",      tierBonus = 1, crack = false, color = { 232, 110, 110 } },
    { key = "medic",    name = "医疗箱",   sub = "搜急救物资",        tierBonus = 0, crack = false, color = { 120, 226, 210 } },
    { key = "cargo",    name = "航空箱",   sub = "军需大件",          tierBonus = 1, crack = true,  color = { 150, 170, 230 } },
    { key = "laptop",   name = "笔记本",   sub = "数据值钱",          tierBonus = 1, crack = false, color = { 190, 200, 220 } },
}

-- 各游戏标志物掉落池（tier: gray/blue/purple/gold/red），价值倍率沿用 TIER_META
RaidScavenge.LOOT = {
    red = {
        { name = "非洲之星", sub = "传世彩钻" },
        { name = "海洋之泪", sub = "深蓝宝石" },
    },
    gold = {
        { name = "满改纯金条", sub = "沉甸甸" },
        { name = "绝密军用表", sub = "军官遗物" },
        { name = "曼德尔砖",   sub = "超稀有" },
    },
    purple = {
        { name = "航天密钥卡", sub = "机密" },
        { name = "高配热成像", sub = "夜战利器" },
        { name = "黄金骷髅头", sub = "收藏级" },
    },
    blue = {
        { name = "军用对讲机", sub = "完好" },
        { name = "完好全息镜", sub = "配件" },
        { name = "防弹插板",   sub = "军规" },
    },
    gray = {
        { name = "生锈螺丝刀", sub = "杂物的味道" },
        { name = "空弹匣散件", sub = "不值钱" },
        { name = "皱巴巴绷带", sub = "勉强能用" },
    },
}

-- ---------------------------------------------------------------------------
-- 状态
-- ---------------------------------------------------------------------------
local function newSpotState(idx)
    ---@type RaidSpotDef
    local def = RaidScavenge.SPOTS[((idx - 1) % #RaidScavenge.SPOTS) + 1]
    return {
        idx = idx,
        def = def,
        phase = "idle",          -- idle | crack | spin | reveal | done
        -- 密码破译
        code = { 0, 0, 0 },
        wheel = { 0, 0, 0 },     -- 玩家当前滚轮值 0~9
        activeWheel = 1,
        -- 转圈探索
        spinAngle = 0,
        spinSpeed = 0,
        spinLit = {},
        spinT = 0,
        -- 结果
        dropTier = nil,
        dropItem = nil,
        revealT = 0,
        litPulse = 0,
    }
end

local S = {
    spot = nil,
    spotIdx = 0,
    lootTally = 0,
    session = nil,
    onSettle = nil,   -- function(tier, item, spotDef)
    onRefresh = nil,
}

function RaidScavenge.Reset()
    S.spotIdx = 0
    S.lootTally = 0
    S.spot = nil
    RaidScavenge.NextSpot()
end

function RaidScavenge.NextSpot()
    S.spotIdx = S.spotIdx + 1
    S.spot = newSpotState(S.spotIdx)
end

function RaidScavenge.GetState()
    return S
end

function RaidScavenge.SetCallbacks(onSettle, onRefresh)
    S.onSettle = onSettle
    S.onRefresh = onRefresh
end

-- ---------------------------------------------------------------------------
-- 交互
-- ---------------------------------------------------------------------------
--- 点击场景：idle 时进入破译/转圈
function RaidScavenge.TapScene()
    local st = S.spot
    if not st then return end
    if st.phase == "idle" then
        if st.def.crack then
            st.phase = "crack"
            local seed = (S.spotIdx * 7 + 3) % 10
            st.code = { seed, (seed + 3) % 10, (seed + 6) % 10 }
            st.wheel = { 0, 0, 0 }
            st.activeWheel = 1
            Audio.Play("wb_click")
        else
            st.phase = "spin"
            st.spinAngle = 0
            st.spinSpeed = 5.2
            st.spinLit = {}
            st.spinT = 0
            Audio.Play("wb_click")
        end
        RaidScavenge._refresh()
        return true
    end
    return false
end

--- 点击滚轮区域：点上半 = +1，点下半 = -1；返回是否命中
function RaidScavenge.TapWheel(wx, wy, x, y, w, h)
    local st = S.spot
    if not st or st.phase ~= "crack" then return false end
    local wheelW, wheelH = w * 0.16, h * 0.34
    local gap = w * 0.06
    local totalW = wheelW * 3 + gap * 2
    local startX = x + (w - totalW) * 0.5
    local cy = y + h * 0.5
    for i = 1, 3 do
        local wx0 = startX + (i - 1) * (wheelW + gap)
        local top = cy - wheelH * 0.5
        if wx >= wx0 and wx <= wx0 + wheelW and wy >= top and wy <= top + wheelH then
            st.activeWheel = i
            RaidScavenge.ScrollWheel((wy < cy) and 1 or -1)
            return true
        end
    end
    return false
end

--- 滚轮上下滑动调整当前位
function RaidScavenge.ScrollWheel(delta)
    local st = S.spot
    if not st or st.phase ~= "crack" then return false end
    local w = st.activeWheel
    st.wheel[w] = ((st.wheel[w] + delta) % 10 + 10) % 10
    Audio.Play("wb_click")
    if st.wheel[w] == st.code[w] then
        Audio.Play("wb_cash")
        -- 对上一位自动跳到下一位，减少操作
        if w < 3 then
            st.activeWheel = w + 1
        end
    end
    RaidScavenge._refresh()
    return true
end

function RaidScavenge.NextWheel()
    local st = S.spot
    if not st or st.phase ~= "crack" then return false end
    if st.activeWheel < 3 then
        st.activeWheel = st.activeWheel + 1
        RaidScavenge._refresh()
        return true
    end
    -- 三位都填完：尝试开锁
    return RaidScavenge.TryUnlock()
end

function RaidScavenge.TryUnlock()
    local st = S.spot
    if not st or st.phase ~= "crack" then return false end
    for i = 1, 3 do
        if st.wheel[i] ~= st.code[i] then
            Audio.Play("wb_alert")
            st.shakeT = 0.3
            RaidScavenge._refresh()
            return false
        end
    end
    Audio.Play("wb_bigdrop")
    st.phase = "spin"
    st.spinAngle = 0
    st.spinSpeed = 5.2
    st.spinLit = {}
    st.spinT = 0
    RaidScavenge._refresh()
    return true
end

--- 转圈探索中点击 = 停下指针定格当前格
function RaidScavenge.StopSpin()
    local st = S.spot
    if not st or st.phase ~= "spin" then return false end
    if st.spinSpeed > 0 then
        st.spinSpeed = 0
        st.stopT = 0
        Audio.Play("wb_click")
        RaidScavenge._refresh()
    end
    return true
end

function RaidScavenge._refresh()
    if S.onRefresh then S.onRefresh() end
end

-- ---------------------------------------------------------------------------
-- 更新
-- ---------------------------------------------------------------------------
function RaidScavenge.Tick(dt)
    local st = S.spot
    if not st then return end
    local step = min(0.05, max(0, dt or 0))
    st.litPulse = st.litPulse + step
    if st.shakeT and st.shakeT > 0 then st.shakeT = max(0, st.shakeT - step) end
    if st.revealT > 0 then st.revealT = max(0, st.revealT - step) end

    if st.phase == "spin" then
        if st.spinSpeed > 0 then
            st.spinT = st.spinT + step
            st.spinAngle = (st.spinAngle + st.spinSpeed * step) % (2 * pi)
            -- 指针扫过的格子点亮（营造「逐格探索」感）
            local segs = 8
            local seg = floor((st.spinAngle / (2 * pi)) * segs) + 1
            st.spinLit[seg] = true
            -- 自动探索完两圈后自动停下，避免玩家干等
            if st.spinT > 3.0 then
                st.spinSpeed = 0
                st.stopT = 0
            end
        else
            -- 已停下：定格 0.8s 后翻牌
            st.stopT = (st.stopT or 0) + step
            if st.stopT > 0.8 then
                RaidScavenge.Resolve()
            end
        end
    end
end

function RaidScavenge.Resolve()
    local st = S.spot
    if not st or st.phase ~= "spin" then return end
    local tier = S.onSettle and S.onSettle(st.def) or "gray"
    st.dropTier = tier
    local pool = RaidScavenge.LOOT[tier] or RaidScavenge.LOOT.gray
    st.dropItem = pool[((S.spotIdx * 3 + tier:len()) % #pool) + 1]
    st.phase = "reveal"
    st.revealT = 1.2
    Audio.Play(tier == "red" and "wb_mythic" or (tier == "gold" and "wb_bigdrop" or "wb_cash"))
    RaidScavenge._refresh()
end

--- 点「收下」：结算并切下一个搜刮点
function RaidScavenge.Collect()
    local st = S.spot
    if not st or st.phase ~= "reveal" then return false end
    st.phase = "done"
    Audio.Play("wb_click")
    RaidScavenge.NextSpot()
    RaidScavenge._refresh()
    return true
end

-- ---------------------------------------------------------------------------
-- 程序化绘制
-- ---------------------------------------------------------------------------
local function rgba(c, a)
    return nvgRGBA(c[1], c[2], c[3], a or 255)
end

--- 画一个保险箱 / 箱子 / 倒地对手
local function drawSpot(nvg, cx, cy, size, def, t, isHighlight)
    local pulse = 0.5 + 0.5 * sin(t * 2.4)
    local col = def.color
    local k = size / 64.0
    if def.key == "downed" then
        -- 倒地对手：躯干 + 四肢 + 头
        nvgBeginPath(nvg)
        nvgEllipse(nvg, cx, cy + 6 * k, 26 * k, 11 * k)
        nvgFillColor(nvg, rgba({ 70, 78, 92 }))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx - 20 * k, cy - 4 * k, 8 * k)
        nvgFillColor(nvg, rgba({ 196, 150, 118 }))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - 10 * k, cy - 2 * k, 12 * k, 5 * k, 2 * k)
        nvgRoundedRect(nvg, cx + 2 * k, cy - 2 * k, 12 * k, 5 * k, 2 * k)
        nvgFillColor(nvg, rgba({ 96, 104, 118 }))
        nvgFill(nvg)
        -- 身上掉落的背包高亮
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx + 10 * k, cy - 12 * k, 14 * k, 12 * k, 3 * k)
        nvgFillColor(nvg, rgba({ 120, 92, 60 }))
        nvgFill(nvg)
    else
        -- 箱子类：主体 + 盖 + 锁扣
        local bw, bh = 44 * k, 30 * k
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - bw / 2, cy - bh / 2, bw, bh, 4 * k)
        nvgFillColor(nvg, rgba({ 44, 50, 64 }))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - bw / 2, cy - bh / 2 - 8 * k, bw, 12 * k, 4 * k)
        nvgFillColor(nvg, rgba({ col[1] * 0.45, col[2] * 0.45, col[3] * 0.45 }))
        nvgFill(nvg)
        -- 锁扣
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy - bh / 2 + 2 * k, 4.5 * k)
        nvgFillColor(nvg, rgba(isHighlight and { 255, 230, 120 } or { 180, 190, 205 }))
        nvgFill(nvg)
        -- 高亮描边
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, cx - bw / 2, cy - bh / 2, bw, bh, 4 * k)
        nvgStrokeWidth(nvg, 1.6)
        nvgStrokeColor(nvg, rgba(col, isHighlight and (170 + pulse * 70) or 110))
        nvgStroke(nvg)
    end
end

--- 场景主绘制
function RaidScavenge.Render(nvg, x, y, w, h, t)
    local st = S.spot
    if not st then return end
    nvgSave(nvg)
    nvgIntersectScissor(nvg, x, y, w, h)

    -- 地面
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(22, 28, 38, 255))
    nvgFill(nvg)
    -- 等距地砖
    local tile = 28
    for i = 0, floor(w / tile) + 1 do
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x + i * tile, y)
        nvgLineTo(nvg, x + i * tile + h * 0.55, y + h)
        nvgStrokeWidth(nvg, 1)
        nvgStrokeColor(nvg, nvgRGBA(38, 48, 62, 140))
        nvgStroke(nvg)
    end
    for j = 0, floor(h / tile) + 1 do
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, x, y + j * tile)
        nvgLineTo(nvg, x + w, y + j * tile)
        nvgStrokeWidth(nvg, 1)
        nvgStrokeColor(nvg, nvgRGBA(38, 48, 62, 110))
        nvgStroke(nvg)
    end

    -- 暗角
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillPaint(nvg, nvgRadialGradient(nvg, x + w * 0.5, y + h * 0.5, h * 0.2, max(w, h) * 0.75,
        nvgRGBA(0, 0, 0, 0), nvgRGBA(4, 8, 16, 150)))
    nvgFill(nvg)

    local shakeX = (st.shakeT and st.shakeT > 0) and sin(t * 70) * 4 * (st.shakeT / 0.3) or 0
    local cx, cy = x + w * 0.5 + shakeX, y + h * 0.46
    local spotSize = min(w, h) * 0.42

    if st.phase == "idle" then
        drawSpot(nvg, cx, cy, spotSize, st.def, t, true)
        -- 提示光圈
        local r = spotSize * (0.62 + 0.06 * sin(t * 2.4))
        nvgBeginPath(nvg)
        nvgCircle(nvg, cx, cy, r)
        nvgStrokeWidth(nvg, 2)
        nvgStrokeColor(nvg, rgba(st.def.color, 110 + 70 * sin(t * 2.4)))
        nvgStroke(nvg)
        -- 名称
        nvgFontFace(nvg, UITheme.fontFace or "sans")
        nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))
        nvgFontSize(nvg, 13)
        nvgFillColor(nvg, nvgRGBA(240, 246, 255, 245))
        nvgText(nvg, cx, cy + spotSize * 0.62 + 14, st.def.name, nil)
        nvgFontSize(nvg, 10.5)
        nvgFillColor(nvg, nvgRGBA(150, 168, 190, 220))
        nvgText(nvg, cx, cy + spotSize * 0.62 + 30, st.def.sub, nil)
    elseif st.phase == "crack" then
        drawSpot(nvg, cx, cy - 20, spotSize * 0.7, st.def, t, false)
        RaidScavenge.RenderCrack(nvg, x, y, w, h, st, t)
    elseif st.phase == "spin" or st.phase == "reveal" then
        drawSpot(nvg, cx, cy - 4, spotSize * 0.55, st.def, t, false)
        RaidScavenge.RenderSpin(nvg, x, y, w, h, st, t)
    end

    nvgRestore(nvg)
end

--- 密码破译：3 个滚轮
function RaidScavenge.RenderCrack(nvg, x, y, w, h, st, t)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))

    local topY = y + h * 0.1
    nvgFontSize(nvg, 13)
    nvgFillColor(nvg, nvgRGBA(255, 220, 130, 255))
    nvgText(nvg, x + w * 0.5, topY, "点滚轮上下半格调数字", nil)
    nvgFontSize(nvg, 10.5)
    nvgFillColor(nvg, nvgRGBA(160, 180, 205, 220))
    nvgText(nvg, x + w * 0.5, topY + 17, "对齐 3 位密码 → 开锁", nil)

    local wheelW, wheelH = w * 0.16, h * 0.34
    local gap = w * 0.06
    local totalW = wheelW * 3 + gap * 2
    local startX = x + (w - totalW) * 0.5
    local cy = y + h * 0.5

    for i = 1, 3 do
        local wx = startX + (i - 1) * (wheelW + gap)
        local active = (st.activeWheel == i)
        local matched = (st.wheel[i] == st.code[i])
        local top = cy - wheelH * 0.5
        -- 面板
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, wx, cy - wheelH * 0.5, wheelW, wheelH, 8)
        nvgFillColor(nvg, nvgRGBA(12, 16, 26, 235))
        nvgFill(nvg)
        nvgBeginPath(nvg)
        nvgRoundedRect(nvg, wx, cy - wheelH * 0.5, wheelW, wheelH, 8)
        nvgStrokeWidth(nvg, active and 2.4 or 1.2)
        nvgStrokeColor(nvg, matched and nvgRGBA(110, 230, 150, 230)
            or (active and nvgRGBA(255, 210, 100, 230) or nvgRGBA(110, 130, 160, 120)))
        nvgStroke(nvg)

        -- 上下滚轮刻度（当前位上下各显示一个）
        local v = st.wheel[i]
        nvgFontSize(nvg, 10)
        nvgFillColor(nvg, nvgRGBA(120, 140, 165, 140))
        nvgText(nvg, wx + wheelW * 0.5, cy - wheelH * 0.3, tostring((v + 1) % 10), nil)
        nvgText(nvg, wx + wheelW * 0.5, cy + wheelH * 0.3, tostring((v + 9) % 10), nil)

        -- 上下可点区域箭头
        local arrowA = active and 235 or 120
        nvgFontSize(nvg, 9)
        nvgFillColor(nvg, nvgRGBA(255, 226, 150, arrowA))
        nvgText(nvg, wx + wheelW * 0.5, top + 7, "▲", nil)
        nvgText(nvg, wx + wheelW * 0.5, top + wheelH - 7, "▼", nil)

        -- 当前数字
        nvgFontSize(nvg, 26)
        nvgFillColor(nvg, matched and nvgRGBA(130, 240, 160, 255) or nvgRGBA(240, 246, 255, 255))
        nvgText(nvg, wx + wheelW * 0.5, cy, tostring(v), nil)

        -- 中线
        nvgBeginPath(nvg)
        nvgMoveTo(nvg, wx + 3, cy)
        nvgLineTo(nvg, wx + wheelW - 3, cy)
        nvgStrokeWidth(nvg, 1)
        nvgStrokeColor(nvg, nvgRGBA(255, 255, 255, 40))
        nvgStroke(nvg)
    end

    -- 确认提示
    local allOk = true
    for i = 1, 3 do
        if st.wheel[i] ~= st.code[i] then allOk = false; break end
    end
    nvgFontSize(nvg, 11)
    nvgFillColor(nvg, allOk and nvgRGBA(130, 240, 160, 240) or nvgRGBA(170, 186, 205, 200))
    nvgText(nvg, x + w * 0.5, y + h * 0.86,
        allOk and "密码正确！点「开锁」" or (st.activeWheel < 3 and "对齐后点「下一位」" or "点「开锁」验证"), nil)
end

--- 转圈探索：指针扫过 8 格
function RaidScavenge.RenderSpin(nvg, x, y, w, h, st, t)
    nvgFontFace(nvg, UITheme.fontFace or "sans")
    nvgTextAlign(nvg, (NVG_ALIGN_CENTER or 2) + (NVG_ALIGN_MIDDLE or 16))

    local cx, cy = x + w * 0.5, y + h * 0.52
    local R = min(w, h) * 0.3
    local segs = 8

    nvgFontSize(nvg, 12)
    nvgFillColor(nvg, nvgRGBA(180, 200, 225, 230))
    nvgText(nvg, cx, y + h * 0.1, st.spinSpeed > 0 and "转圈探索中 · 点击定格" or "探索完毕…", nil)

    -- 外圈
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, R + 10)
    nvgStrokeWidth(nvg, 2)
    nvgStrokeColor(nvg, nvgRGBA(110, 160, 220, 160))
    nvgStroke(nvg)

    for i = 1, segs do
        local a0 = (i - 1) / segs * 2 * pi - pi / 2
        local a1 = i / segs * 2 * pi - pi / 2
        local lit = st.spinLit[i]
        nvgBeginPath(nvg)
        nvgArc(nvg, cx, cy, R, a0 + 0.04, a1 - 0.04, NVG_CW or 2)
        nvgLineTo(nvg, cx + cos(a1 - 0.04) * (R * 0.62), cy + sin(a1 - 0.04) * (R * 0.62))
        nvgArc(nvg, cx, cy, R * 0.62, a1 - 0.04, a0 + 0.04, NVG_CCW or 1)
        nvgClosePath(nvg)
        nvgFillColor(nvg, lit and nvgRGBA(255, 206, 96, 95) or nvgRGBA(24, 34, 52, 220))
        nvgFill(nvg)
        nvgStrokeWidth(nvg, 1)
        nvgStrokeColor(nvg, lit and nvgRGBA(255, 220, 130, 200) or nvgRGBA(90, 120, 160, 90))
        nvgStroke(nvg)
    end

    -- 指针
    local pa = st.spinAngle - pi / 2
    nvgBeginPath(nvg)
    nvgMoveTo(nvg, cx + cos(pa) * (R * 0.2), cy + sin(pa) * (R * 0.2))
    nvgLineTo(nvg, cx + cos(pa) * (R + 14), cy + sin(pa) * (R + 14))
    nvgStrokeWidth(nvg, 3)
    nvgStrokeColor(nvg, nvgRGBA(255, 236, 140, 240))
    nvgStroke(nvg)
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, 5)
    nvgFillColor(nvg, nvgRGBA(255, 236, 140, 255))
    nvgFill(nvg)

    if st.phase == "reveal" and st.dropItem then
        local a = min(1, st.revealT / 0.5)
        local tierCol = RaidScavenge.TIER_COL[st.dropTier] or { 200, 210, 230 }
        nvgFontSize(nvg, 18)
        nvgFillColor(nvg, rgba(tierCol, floor(255 * a)))
        nvgText(nvg, cx, y + h * 0.84, st.dropItem.name, nil)
        nvgFontSize(nvg, 10.5)
        nvgFillColor(nvg, nvgRGBA(200, 214, 232, floor(220 * a)))
        nvgText(nvg, cx, y + h * 0.84 + 18, st.dropItem.sub or "", nil)
    end
end

RaidScavenge.TIER_COL = {
    gray   = { 170, 182, 200 },
    blue   = { 96, 190, 255 },
    purple = { 210, 130, 255 },
    gold   = { 255, 206, 84 },
    red    = { 255, 86, 96 },
}

return RaidScavenge
