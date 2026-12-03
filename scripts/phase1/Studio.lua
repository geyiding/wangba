-- ============================================================================
-- Studio: Ch3 个人打金小工作室（二手机购买 / 雇员管理 / 防封分散 / 每日结算）
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local Studio = {}

Studio.PC_PRICE = 2200
Studio.MAX_PCS = 5
Studio.WORKER_NAMES = { "挂壁哥老李", "熬夜小吴", "网吧阿强", "跑刀阿凯" }

function Studio.BuyPC(s)
    local st = s.studio
    if not st.unlocked then
        State.Toast("需先在「出门」租下城中村单间开启工作室")
        return false
    end
    if st.pcs >= Studio.MAX_PCS then
        State.Toast("单间最多只能摆 5 台二手机")
        return false
    end
    if s.cash < Studio.PC_PRICE then
        State.Toast("二手主机需要 ¥" .. tostring(Studio.PC_PRICE))
        return false
    end
    s.cash = s.cash - Studio.PC_PRICE
    State.RecordExpense(s, Studio.PC_PRICE, "invest")
    st.pcs = st.pcs + 1
    s.achievements.studio_boss = true
    Audio.Play("wb_upgrade")
    State.Float("工作室主机 " .. st.pcs .. "/5", "amber")
    State.Toast(string.format("购入第 %d 台二手主机！", st.pcs))
    State.AddLog(s, string.format("工作室购置第 %d 台二手机", st.pcs))
    State.Bump(s)
    return true
end

function Studio.HireWorker(s)
    local st = s.studio
    if not st.unlocked or st.pcs <= 0 then
        State.Toast("先买至少 1 台二手主机再招人")
        return false
    end
    if #st.workers >= st.pcs or #st.workers >= 4 then
        State.Toast("机器位不够了，多买一台机子再雇人")
        return false
    end
    local idx = #st.workers + 1
    local name = Studio.WORKER_NAMES[idx] or ("代打" .. idx)
    local w = {
        id = "w_" .. idx,
        name = name,
        mood = 72,
        energy = 80,
        loyalty = (idx == 1 and (s.npcs.laoli.trust or 10) >= 25) and 75 or 55,
        wage = 100,
    }
    st.workers[#st.workers + 1] = w
    Audio.Play("wb_upgrade")
    State.Toast("雇佣了 " .. name .. "（日薪 ¥100 + 泡面）")
    State.AddLog(s, "工作室雇佣：" .. name)
    State.Bump(s)
    return true
end

function Studio.FeedWorkers(s)
    local st = s.studio
    if #st.workers == 0 then
        State.Toast("还没雇员工呢")
        return false
    end
    local cost = #st.workers * 18
    if s.cash < cost then
        State.Toast("需要加餐费 ¥" .. cost)
        return false
    end
    s.cash = s.cash - cost
    State.RecordExpense(s, cost, "other")
    for _, w in ipairs(st.workers) do
        w.mood = math.min(100, w.mood + 22)
        w.energy = math.min(100, w.energy + 25)
        w.loyalty = math.min(100, w.loyalty + 6)
    end
    Audio.Play("wb_eat")
    State.Toast("请工作室兄弟们吃猪脚饭加餐！士气拉满")
    State.Bump(s)
    return true
end

function Studio.ToggleSpread(s)
    local st = s.studio
    if not st.spreadAccounts and s.cash < 300 then
        State.Toast("买多套认证小号池需要 ¥300")
        return false
    end
    if not st.spreadAccounts then
        s.cash = s.cash - 300
        State.RecordExpense(s, 300, "invest")
    end
    st.spreadAccounts = not st.spreadAccounts
    Audio.Play("wb_click")
    State.Toast(st.spreadAccounts and "已启用「分散号池」：防封率大幅提升" or "已关闭分散号池")
    State.Bump(s)
    return true
end

function Studio.SettleDaily(s, rng)
    local st = s.studio
    if not st.unlocked or st.pcs <= 0 or #st.workers == 0 then return nil end

    local activeCount = math.min(st.pcs, #st.workers)
    local gross = 0
    local notes = {}
    local banWave = s.p1.banWaveDays > 0
    local banProb = st.spreadAccounts and 0.04 or 0.16
    if banWave then banProb = banProb * 2.2 end

    for i = 1, activeCount do
        local w = st.workers[i]
        w.energy = math.max(15, w.energy - 22)
        w.mood = math.max(20, w.mood - 12)
        local eff = (0.55 + 0.45 * (w.mood + w.energy) / 200)
        local out = math.floor(185 * eff * (s.market.goldPrice or 1.25) / 1.25)
        if w.mood < 35 and rng:Next() < 0.28 then
            out = math.floor(out * 0.45)
            notes[#notes + 1] = w.name .. "偷懒刷视频"
        elseif w.loyalty < 45 and rng:Next() < 0.18 then
            local skim = math.floor(out * 0.35)
            out = out - skim
            notes[#notes + 1] = w.name .. "偷偷私卖金币"
        end
        if rng:Next() < banProb then
            out = math.floor(out * 0.3)
            notes[#notes + 1] = w.name .. "号被封了一批"
        end
        gross = gross + out
    end

    local wages = activeCount * 100
    local utility = st.pcs * 25 + (st.dailyFeed and activeCount * 12 or 0)
    local net = gross - wages - utility
    s.cash = math.max(0, s.cash + net)
    if net >= 0 then
        State.RecordIncome(s, net, "studio")
    else
        State.RecordExpense(s, -net, "studio")
    end
    st.totalEarned = (st.totalEarned or 0) + math.max(0, net)
    st.lastReport = {
        gross = gross, wages = wages, utility = utility, net = net,
        note = (#notes > 0) and table.concat(notes, "；") or "全员稳定产出，零异常",
    }
    return st.lastReport
end

return Studio
