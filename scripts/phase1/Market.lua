-- ============================================================================
-- Market: 易金阁 vs 阿彪线下收金、7 日金价走势、冻卡与风控审核
-- ============================================================================
local State = require("core/State")
local Clock = require("core/Clock")
local Audio = require("core/AudioService")

local Market = {}

function Market.RollDailyPrice(s, rng)
    local m = s.market
    local mean = 1.25 * (Clock.GetCycle(s.day).goldMul or 1.0)
    local cur = m.goldPrice or 1.25
    local pull = (mean - cur) * 0.35
    local noise = ((rng and rng:Next() or 0.5) - 0.5) * 0.28
    local nextP = math.max(0.60, math.min(2.25, cur + pull + noise))
    if m.shockDays and m.shockDays > 0 then
        m.shockDays = m.shockDays - 1
        if m.shockDays == 0 then m.trendLabel = "平稳震荡" end
    else
        if nextP > cur + 0.06 then m.trendLabel = "温和走强"
        elseif nextP < cur - 0.06 then m.trendLabel = "小幅回落"
        else m.trendLabel = "平稳震荡" end
    end
    m.goldPrice = math.floor(nextP * 100 + 0.5) / 100
    table.insert(m.history, m.goldPrice)
    while #m.history > 7 do table.remove(m.history, 1) end
end

function Market.AbiaoStats(s)
    local trust = (s.npcs.abiao and s.npcs.abiao.trust) or 10
    local rate = math.min(1.15, 1.08 + math.max(0, trust - 10) * 0.001)
    local scamProb = math.max(0.01, 0.06 - math.max(0, trust - 10) * 0.002)
    return rate, scamProb, trust >= 30
end

function Market.Sell(s, channel, rng)
    local p1 = s.p1
    if p1.gold < 0.5 then
        State.Toast("仓库里至少有 0.5 万金币才好出货")
        return false
    end
    if channel == "plat" and (p1.phoneLostDays or 0) > 0 then
        State.Toast("昨天丢了手机，今天无法操作平台结算！")
        return false
    end
    local val = p1.gold * (s.market.goldPrice or 1.25)
    local soldWan = p1.gold
    p1.gold = 0
    p1.lifetimeGoldSold = (p1.lifetimeGoldSold or 0) + soldWan

    if channel == "plat" then
        local net = val * 0.92
        local audit = rng and rng:Next() < 0.02
        local dueDay = math.floor(s.day + (audit and 3 or 1))
        table.insert(p1.pendingList, { amount = net, dueDay = dueDay, dueMin = 10 * 60 })
        Audio.Play("wb_click")
        if audit then
            State.Toast(string.format("易金阁挂单 ¥%.1f（触发风控审核，延后至第%d天10点到账）", net, dueDay))
        else
            State.Toast(string.format("易金阁挂单 ¥%.1f，明早 10:00 到账", net))
        end

    elseif channel == "offline_after" then
        local rate, scamProb = Market.AbiaoStats(s)
        if rng and rng:Next() < scamProb then
            p1.scamCount = (p1.scamCount or 0) + 1
            p1.st.mo = State.Clamp(p1.st.mo - 22)
            Audio.Play("wb_alert")
            State.Float("遭拉黑被骗!", "red")
            State.Toast("踩大坑了！对方收完游戏币直接删好友拉黑！")
            State.AddLog(s, "线下先货后款被骗走一批游戏币")
        else
            local net = val * rate
            s.cash = s.cash + net
            p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + net
            s.npcs.abiao.met = true
            s.npcs.abiao.trust = State.Clamp((s.npcs.abiao.trust or 10) + 6)
            Audio.Play("wb_cash")
            State.Float(string.format("+¥%.1f", net), "amber")
            State.Toast(string.format("阿彪秒结现金 +¥%.1f（信誉+6）", net))
            if rng and rng:Next() < 0.03 then
                p1.bankFrozenDays = 3
                State.Toast("糟了！这笔转款触发银行非柜面风控，冻结3天！")
                State.AddLog(s, "线下出金触发银行卡风控冻结3天")
            end
        end

    elseif channel == "offline_first" then
        local _, _, unlocked = Market.AbiaoStats(s)
        if not unlocked then
            State.Toast("阿彪信誉不足 30，不愿给你先款后货")
            p1.gold = soldWan
            return false
        end
        local net = val * 1.05
        s.cash = s.cash + net
        p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + net
        s.npcs.abiao.trust = State.Clamp((s.npcs.abiao.trust or 10) + 3)
        Audio.Play("wb_cash")
        State.Float(string.format("+¥%.1f", net), "amber")
        State.Toast(string.format("阿彪先款秒到 +¥%.1f！稳赚溢价", net))
        if rng and rng:Next() < 0.03 then
            p1.bankFrozenDays = 3
            State.Toast("注意：银行卡触发异常排查冻结 3 天！")
        end
    end

    State.Bump(s)
    return true
end

function Market.ProcessDuePayouts(s)
    local p1 = s.p1
    if (p1.bankFrozenDays or 0) > 0 then return end
    local nowTotal = s.day * 1440 + s.minute
    for i = #p1.pendingList, 1, -1 do
        local p = p1.pendingList[i]
        local dueTotal = (p.dueDay or s.day) * 1440 + (p.dueMin or 600)
        if nowTotal >= dueTotal then
            s.cash = s.cash + p.amount
            p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + p.amount
            table.remove(p1.pendingList, i)
            Audio.Play("wb_cash")
            State.Float(string.format("易金阁+¥%.1f", p.amount), "amber")
            State.Toast(string.format("易金阁货款到账 +¥%.1f", p.amount))
        end
    end
end

return Market
