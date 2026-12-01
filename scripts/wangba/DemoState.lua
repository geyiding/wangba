-- ============================================================================
-- DemoState：定调 Demo 用的最小数据（只为了让 HUD 和反馈"活"起来，不是正式玩法）
-- 规则：数据只在这里改；改完版本号 +1，UI 只读并按版本号刷新缓存。
-- ============================================================================

local D = {}

D.ITEMS = {
    { name = "泡面",     price = 6,  fx = { fu = 30, mo = 2 },  desc = "红烧牛肉味，网吧标配" },
    { name = "加蛋泡面", price = 10, fx = { fu = 45, mo = 5 },  desc = "加肠加蛋，深夜顶配" },
    { name = "炒饭",     price = 15, fx = { fu = 60, he = 1 },  desc = "网管现炒，油有点多" },
    { name = "红牛",     price = 7,  fx = { en = 25, he = -2 }, desc = "续命，但伤身" },
    { name = "冰可乐",   price = 4,  fx = { mo = 4, fu = 5 },   desc = "快乐水" },
    { name = "香烟",     price = 16, fx = { mo = 12, he = -3 }, desc = "邻座会来借" },
}

D.STAT_KEYS = { "en", "fu", "mo", "he", "hy" }
D.STAT_NAME = { en = "精力", fu = "饱腹", mo = "心情", he = "健康", hy = "卫生" }
D.STAT_ICON = { en = "energy", fu = "food", mo = "mood", he = "health", hy = "clean" }

D.state = {
    day = 3,
    minute = 23 * 60 + 12,   -- 游戏内时间（分钟）
    cash = 68,
    goal = 80000,
    st = { en = 46, fu = 28, mo = 55, he = 72, hy = 31 },
    selected = 1,            -- 吧台选中项
    working = 0,             -- 开工剩余秒数（Demo 反馈用）
    workTick = 0,
    version = 1,             -- 数据版本号：变化时 +1，UI 比较版本号决定是否重算缓存
}

D.floats = {}                -- 场景飘字 { text, color, t }
D.toast = { text = "", t = 0 }

local clock = 0

function D.Clamp(v) return math.max(0, math.min(100, v)) end

function D.Float(text, color)
    D.floats[#D.floats + 1] = { text = text, color = color, t = 0 }
end

function D.Toast(text)
    D.toast.text = text
    D.toast.t = 1.8
end

function D.FxText(fx)
    local parts = {}
    for _, k in ipairs(D.STAT_KEYS) do
        local v = fx[k]
        if v then
            parts[#parts + 1] = D.STAT_NAME[k] .. (v > 0 and "+" or "") .. v
        end
    end
    return table.concat(parts, " ")
end

function D.CanBuy(i)
    local it = D.ITEMS[i]
    return it ~= nil and D.state.cash >= it.price
end

function D.Buy(i)
    local s = D.state
    local it = D.ITEMS[i]
    if not it or s.cash < it.price then return false end
    s.cash = s.cash - it.price
    for k, v in pairs(it.fx) do s.st[k] = D.Clamp(s.st[k] + v) end
    D.Float("-¥" .. it.price, "amber")
    D.Float(D.FxText(it.fx), "green")
    s.version = s.version + 1
    print("[Demo] 购买 " .. it.name .. " 现金=" .. s.cash)
    return true
end

function D.StartWork()
    D.state.working = 12
    D.state.workTick = 0
    D.Toast("开工：打金中")
end

--- 每帧推进（dt 已在调用方钳制）
function D.Update(dt)
    local s = D.state
    clock = clock + dt
    -- 1 秒现实时间 = 1 分钟游戏时间
    while clock >= 1 do
        clock = clock - 1
        s.minute = s.minute + 1
        if s.minute >= 24 * 60 then
            s.minute = 0
            s.day = s.day + 1
        end
        if s.minute % 10 == 0 then
            s.st.en = D.Clamp(s.st.en - 1)
            s.st.fu = D.Clamp(s.st.fu - 1)
        end
        s.version = s.version + 1
    end
    if s.working > 0 then
        s.working = s.working - dt
        s.workTick = s.workTick + dt
        if s.workTick >= 2 then
            s.workTick = s.workTick - 2
            local gold = 1.8 + math.random() * 0.9
            D.Float(string.format("+%.1f万金", gold), "amber")
        end
    end
    for i = #D.floats, 1, -1 do
        local f = D.floats[i]
        f.t = f.t + dt
        if f.t > 1.4 then table.remove(D.floats, i) end
    end
    if D.toast.t > 0 then D.toast.t = D.toast.t - dt end
end

return D
