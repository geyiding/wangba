-- ============================================================================
-- DemoState：主界面 Demo 的最小经营数据（只为让界面"活"起来，不是正式数值）
-- 规则：数据只在这里改，改完 version +1；UI 比较 version 决定是否重算显示用的字符串。
-- ============================================================================

local D = {}

D.state = {
    name = "极速网吧",
    level = 3,
    exp = 0.35,
    cash = 8250,
    star = 4.6,
    seatsUsed = 38,
    seatsTotal = 52,
    revenue = 8375,          -- 今日营业额
    revenueTrend = 12,       -- 较昨日 %
    day = 12,
    minute = 23 * 60 + 41,
    tasks = {
        { text = "营业额达到1万", cur = 0,  max = 1 },
        { text = "升级3台电脑",   cur = 1,  max = 3 },
        { text = "接待客人50人",  cur = 23, max = 50 },
    },
    version = 1,
}

D.floats = {}                -- 场景飘字 { text, color, x, y, t }（x,y 为背景图坐标）
D.toast = { text = "", t = 0 }

local clock = 0

function D.Bump()
    D.state.version = D.state.version + 1
end

function D.Float(text, color, x, y)
    D.floats[#D.floats + 1] = { text = text, color = color, x = x, y = y, t = 0 }
end

function D.Toast(text)
    D.toast.text = text
    D.toast.t = 1.8
end

--- 收取一个金币气泡
function D.Collect(value, x, y)
    local s = D.state
    s.cash = s.cash + value
    s.revenue = s.revenue + value
    local t3 = s.tasks[3]
    if t3.cur < t3.max then t3.cur = t3.cur + 1 end
    if s.revenue >= 10000 then s.tasks[1].cur = 1 end
    D.Float("+¥" .. value, "amber", x, y)
    D.Bump()
end

--- 每帧推进（dt 已钳制）
function D.Update(dt)
    local s = D.state
    clock = clock + dt
    while clock >= 1 do              -- 1 秒 = 1 游戏分钟
        clock = clock - 1
        s.minute = s.minute + 1
        if s.minute >= 24 * 60 then
            s.minute = 0
            s.day = s.day + 1
        end
        D.Bump()
    end
    for i = #D.floats, 1, -1 do
        local f = D.floats[i]
        f.t = f.t + dt
        if f.t > 1.2 then table.remove(D.floats, i) end
    end
    if D.toast.t > 0 then D.toast.t = D.toast.t - dt end
end

return D
