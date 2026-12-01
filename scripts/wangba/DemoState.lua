-- ============================================================================
-- DemoState：第一阶段（挂壁篇）Demo 的数据与规则
--   玩家是兜里没几个钱的精神小伙：选座 → 开工赚游戏币 → 吃喝维持状态 → 出金换现金 → 过夜
--   数值取自 docs/设计方案.md 第 3 节（简化版）。数据只在这里改，改完 version +1，UI 按版本号刷新缓存。
-- ============================================================================

local D = {}
local random, floor, max, min = math.random, math.floor, math.max, math.min

D.GOAL = 80000

D.SEATS = {
    hall    = { key = "hall",    name = "大厅",   price = 4,  night = 18, eff = 1.00, icon = "seat",    desc = "便宜但吵，烟味大" },
    esports = { key = "esports", name = "电竞区", price = 7,  night = 28, eff = 1.20, icon = "monitor", desc = "高刷屏，技术类游戏更顺" },
    booth   = { key = "booth",   name = "包厢",   price = 12, night = 45, eff = 1.15, icon = "btn_seat", desc = "安静，能躺着睡，东西不会丢" },
}
D.SEAT_ORDER = { "hall", "esports", "booth" }

D.GAMES = {
    gold  = { key = "gold",  name = "打金", icon = "btn_work",  screen = "dungeon", desc = "《勇者地牢》刷图攒金币，稳但慢" },
    raid  = { key = "raid",  name = "跑刀", icon = "trophy",  screen = "fps",     desc = "《禁区撤离》带装进场，撤出来就赚，死了就亏" },
    boost = { key = "boost", name = "代练", icon = "star",    screen = "moba",    desc = "《峡谷争锋》上分单，2 小时一单，押金 ¥20" },
}
D.GAME_ORDER = { "gold", "raid", "boost" }

D.ITEMS = {
    { name = "泡面",     icon = 1, price = 6,  fx = { fu = 30, mo = 2 },  desc = "红烧牛肉味，网吧标配" },
    { name = "加蛋泡面", icon = 2, price = 10, fx = { fu = 45, mo = 5 },  desc = "加肠加蛋，深夜顶配" },
    { name = "炒饭",     icon = 3, price = 15, fx = { fu = 60, he = 1 },  desc = "网管现炒，油有点多" },
    { name = "红牛",     icon = 4, price = 7,  fx = { en = 25, he = -2 }, desc = "续命，但伤身" },
    { name = "冰可乐",   icon = 5, price = 4,  fx = { mo = 4, fu = 5 },   desc = "快乐水" },
    { name = "香烟",     icon = 6, price = 16, fx = { mo = 12, he = -3 }, desc = "邻座会来借" },
}

D.STAT_KEYS = { "en", "fu", "mo", "he", "hy" }
D.STAT_NAME = { en = "精力", fu = "饱腹", mo = "心情", he = "健康", hy = "卫生" }
D.STAT_ICON = { en = "energy", fu = "food", mo = "mood", he = "health", hy = "clean" }

D.state = {
    name = "精神小伙",
    day = 3,
    minute = 22 * 60 + 30,
    cash = 68,
    gold = 0,                -- 游戏金币（万）
    goldPrice = 1.2,         -- ¥/万
    skill = 12,              -- 打金熟练度
    st = { en = 58, fu = 34, mo = 55, he = 78, hy = 40 },
    seat = "hall",
    activity = nil,          -- nil | "gold" | "raid" | "boost"
    boostLeft = 0,           -- 代练单剩余时间片
    sleeping = false,
    sleepLeft = 0,
    nightPass = false,       -- 今晚已包夜
    askedNight = false,
    pending = 0,             -- 平台待到账
    pendingLeft = 0,         -- 剩余时间片
    ateAt = -999,            -- 上次吃泡面的游戏分钟（桌上冒热气）
    version = 1,
}

D.floats = {}                -- 玩家头顶飘字 { text, color, t }
D.toast = { text = "", t = 0 }
D.ask = nil                  -- 需要弹窗询问的事件（"night"）

local clock = 0
local slice = 0              -- 30 分钟时间片计数

local function clamp(v) return max(0, min(100, v)) end

function D.Bump() D.state.version = D.state.version + 1 end

function D.Float(text, color)
    if #D.floats >= 6 then table.remove(D.floats, 1) end
    D.floats[#D.floats + 1] = { text = text, color = color, t = 0 }
end

function D.Toast(text)
    D.toast.text = text
    D.toast.t = 2.0
end

function D.FxText(fx)
    local parts = {}
    for _, k in ipairs(D.STAT_KEYS) do
        local v = fx[k]
        if v then parts[#parts + 1] = D.STAT_NAME[k] .. (v > 0 and "+" or "") .. v end
    end
    return table.concat(parts, " ")
end

--- 效率 = 精力/饱腹/心情加权，健康与卫生太低再打折
function D.Efficiency()
    local s = D.state.st
    local e = 0.35 + 0.65 * (0.45 * s.en + 0.3 * s.fu + 0.25 * s.mo) / 100
    if s.he < 30 then e = e * 0.75 end
    if s.hy < 25 then e = e * 0.92 end
    if s.en < 15 then e = e * 0.6 end
    return max(0.2, min(1, e))
end

--- 打金每小时预计收入（元）
function D.GoldPerHour()
    local seat = D.SEATS[D.state.seat]
    local wan = 2 * 6.5 * (0.6 + D.state.skill / 80) * seat.eff * D.Efficiency()
    return wan * D.state.goldPrice, wan
end

function D.Assets()
    local s = D.state
    return s.cash + s.pending + s.gold * s.goldPrice
end

-- ---------------------------------------------------------------------------
-- 玩家操作
-- ---------------------------------------------------------------------------
function D.SetSeat(key)
    local s = D.state
    if s.seat == key then return false end
    s.seat = key
    s.nightPass = false
    D.Toast("换到" .. D.SEATS[key].name .. "，¥" .. D.SEATS[key].price .. "/小时")
    D.Bump()
    return true
end

function D.StartGame(key)
    local s = D.state
    if s.sleeping then return false end
    if key == "boost" then
        if s.cash < 20 then D.Toast("押金不够 ¥20") return false end
        s.cash = s.cash - 20
        s.boostLeft = 4
    end
    s.activity = key
    D.Toast("开工：" .. D.GAMES[key].name)
    D.Bump()
    return true
end

function D.StopGame()
    local s = D.state
    if s.activity == "boost" and s.boostLeft > 0 then
        D.Toast("代练没打完，押金没了")
        s.boostLeft = 0
    end
    s.activity = nil
    D.Bump()
end

function D.Buy(i)
    local s = D.state
    local it = D.ITEMS[i]
    if not it or s.cash < it.price then D.Toast("钱不够") return false end
    s.cash = s.cash - it.price
    for k, v in pairs(it.fx) do s.st[k] = clamp(s.st[k] + v) end
    if it.icon <= 3 then s.ateAt = s.day * 1440 + s.minute end
    D.Float(D.FxText(it.fx), "green")
    D.Bump()
    return true
end

--- 出金。channel: "plat"（8% 手续费，6 小时后到账）| "offline"（溢价 8%，即时，12% 被骗）
function D.Sell(channel)
    local s = D.state
    if s.gold < 0.5 then D.Toast("仓库里没金币") return false end
    local value = s.gold * s.goldPrice
    s.gold = 0
    if channel == "plat" then
        s.pending = s.pending + value * 0.92
        s.pendingLeft = 12
        D.Toast(string.format("平台挂单 ¥%.1f，6 小时后到账", value * 0.92))
    elseif random() < 0.12 then
        s.st.mo = clamp(s.st.mo - 20)
        D.Toast("对方收了货就把你拉黑了")
        D.Float("被骗了", "red")
    else
        s.cash = s.cash + value * 1.08
        D.Float(string.format("+¥%.1f", value * 1.08), "amber")
    end
    D.Bump()
    return true
end

--- 过夜。kind: "seat"（座位上趴着）| "bath"（洗浴中心 ¥48）
function D.Sleep(kind)
    local s = D.state
    if kind == "bath" then
        if s.cash < 48 then D.Toast("钱不够 ¥48") return false end
        s.cash = s.cash - 48
        s.st.hy = 100
        s.st.mo = clamp(s.st.mo + 10)
    end
    s.activity = nil
    s.sleeping = true
    s.sleepKind = kind
    -- 睡到早上 8 点（至少 4 小时）
    local untilMin = 8 * 60
    local left = (untilMin - s.minute) % 1440
    if left < 240 then left = 240 end
    s.sleepLeft = left // 30
    D.Toast(kind == "bath" and "去洗浴中心睡一觉" or "趴在桌上睡着了")
    D.Bump()
    return true
end

function D.AnswerNight(yes)
    local s = D.state
    local seat = D.SEATS[s.seat]
    if yes then
        if s.cash < seat.night then D.Toast("钱不够包夜") else
            s.cash = s.cash - seat.night
            s.nightPass = true
            D.Toast("包夜 ¥" .. seat.night .. "，到早上 8 点")
        end
    end
    D.ask = nil
    D.Bump()
end

-- ---------------------------------------------------------------------------
-- 30 分钟时间片
-- ---------------------------------------------------------------------------
local function Slice()
    local s = D.state
    local seat = D.SEATS[s.seat]
    local night = s.minute >= 22 * 60 or s.minute < 6 * 60
    -- 网费（包夜期间免）
    if not (s.nightPass and night) and not (s.sleeping and s.sleepKind == "bath") then
        local fee = seat.price / 2
        if s.cash >= fee then s.cash = s.cash - fee
        else
            s.activity = nil
            D.Toast("余额不足，电脑下机了")
        end
    end
    -- 状态
    local st = s.st
    if s.sleeping then
        st.en = clamp(st.en + (s.sleepKind == "bath" and 6 or (s.seat == "booth" and 4.5 or 3)))
        st.fu = clamp(st.fu - 1)
    else
        local k = (s.activity == "boost") and 1.5 or 1
        st.en = clamp(st.en - 3 * k)
        st.fu = clamp(st.fu - (night and 3 or 2.5))
        st.hy = clamp(st.hy - 1)
        if s.seat == "hall" then st.mo = clamp(st.mo - 0.5) end
        if st.en < 20 or st.fu < 20 then st.he = clamp(st.he - 0.8) end
    end
    -- 产出
    if s.activity == "gold" then
        local _, wanH = D.GoldPerHour()
        local g = wanH / 2 * (0.85 + random() * 0.3)
        s.gold = s.gold + g
        s.skill = min(100, s.skill + 0.8 * (1 - s.skill / 130))
        D.Float(string.format("+%.1f万金", g), "amber")
    elseif s.activity == "raid" then
        if random() < 0.55 * (0.75 + 0.25 * D.Efficiency()) then
            local g = 15 + random() * 55
            if random() < 0.05 then g = g * 6; D.Toast("摸到大红！") end
            s.gold = s.gold + g / 10
            D.Float(string.format("撤离 +%.1f万", g / 10), "amber")
            st.mo = clamp(st.mo + 3)
        else
            D.Float("阵亡", "red")
            st.mo = clamp(st.mo - 4)
        end
    elseif s.activity == "boost" then
        s.boostLeft = s.boostLeft - 1
        if s.boostLeft <= 0 then
            if random() < 0.75 * (0.7 + 0.3 * D.Efficiency()) then
                s.cash = s.cash + 20 + 58
                D.Float("上分成功 +¥58", "amber")
                st.mo = clamp(st.mo + 6)
            else
                D.Float("掉星了 押金没了", "red")
                st.mo = clamp(st.mo - 12)
            end
            s.activity = nil
        end
    end
    -- 平台到账
    if s.pendingLeft > 0 then
        s.pendingLeft = s.pendingLeft - 1
        if s.pendingLeft == 0 and s.pending > 0 then
            s.cash = s.cash + s.pending
            D.Float(string.format("到账 +¥%.1f", s.pending), "amber")
            s.pending = 0
        end
    end
    if st.en <= 0 and not s.sleeping then
        D.Sleep("seat")
        D.Toast("眼前一黑，趴在键盘上睡着了")
    end
end

--- 每帧推进（dt 已钳制）。平时 1 秒 = 2 游戏分钟，睡觉时快进
function D.Update(dt)
    local s = D.state
    local speed = s.sleeping and 60 or 2
    if D.ask then speed = 0 end
    clock = clock + dt * speed
    while clock >= 1 do
        clock = clock - 1
        local before = s.minute
        s.minute = s.minute + 1
        if s.minute >= 1440 then
            s.minute = 0
            s.day = s.day + 1
            s.askedNight = false
        end
        if s.minute == 8 * 60 then
            s.nightPass = false
            s.goldPrice = max(0.6, min(2.0, s.goldPrice * (0.92 + random() * 0.16)))
        end
        if s.minute == 23 * 60 and not s.askedNight and not s.sleeping and not s.nightPass then
            s.askedNight = true
            D.ask = "night"
        end
        slice = slice + 1
        if slice >= 30 then
            slice = 0
            Slice()
            if s.sleeping then
                s.sleepLeft = s.sleepLeft - 1
                if s.sleepLeft <= 0 then
                    s.sleeping = false
                    D.Toast("醒了。精力 " .. floor(s.st.en))
                end
            end
        end
        D.Bump()
        if before ~= s.minute and D.ask then break end
    end
    for i = #D.floats, 1, -1 do
        local f = D.floats[i]
        f.t = f.t + dt
        if f.t > 1.4 then table.remove(D.floats, i) end
    end
    if D.toast.t > 0 then D.toast.t = D.toast.t - dt end
end

return D
