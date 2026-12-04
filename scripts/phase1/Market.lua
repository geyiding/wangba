-- ============================================================================
-- Market: 分游戏独立货币、实时汇价走势、易金阁 vs 阿彪线下收金与风控审核
-- ============================================================================
local State = require("core/State")
local Clock = require("core/Clock")
local Games = require("config/Games")
local Audio = require("core/AudioService")
local Skills = require("phase1/Skills")
local QQBus = require("phase1/QQBus")

local Market = {}

local DEFAULT_BOOMS = {
    gold      = { mul = 1.12, tier = "up",   label = "版本热图↑" },
    raid      = { mul = 1.00, tier = "flat", label = "平稳" },
    boost     = { mul = 1.05, tier = "flat", label = "平稳" },
    companion = { mul = 1.00, tier = "flat", label = "平稳" },
    private   = { mul = 0.96, tier = "flat", label = "平稳" },
    account   = { mul = 1.00, tier = "flat", label = "平稳" },
}

local function ensureMarketTables(s)
    if not s then return nil end
    s.market = s.market or {}
    local m = s.market
    m.prices = m.prices or {
        gold = m.goldPrice or 1.25,
        raid = 1.42,
        private = 1.12,
    }
    m.histories = m.histories or {
        gold = m.history or { 1.18, 1.22, 1.15, 1.20, 1.28, 1.24, m.prices.gold or 1.25 },
        raid = { 1.32, 1.38, 1.45, 1.36, 1.40, 1.48, m.prices.raid or 1.42 },
        private = { 1.05, 1.18, 1.26, 0.98, 1.10, 1.15, m.prices.private or 1.12 },
    }
    m.trends = m.trends or {
        gold = m.trendLabel or "平稳震荡",
        raid = "摸金热潮↑",
        private = "新区波动",
    }
    m.gameBooms = m.gameBooms or {}
    for _, gKey in ipairs(Games.ORDER or { "gold", "raid", "boost", "companion", "private", "account" }) do
        if not m.gameBooms[gKey] then
            local d = DEFAULT_BOOMS[gKey] or { mul = 1.0, tier = "flat", label = "平稳" }
            m.gameBooms[gKey] = { mul = d.mul, tier = d.tier, label = d.label }
        end
    end
    m.pendingForecast = m.pendingForecast or {}
    return m
end

function Market.SyncGold(s)
    local p1 = s and s.p1
    if not p1 then return 0 end
    p1.wallets = p1.wallets or { gold = 0, raid = 0, private = 0 }
    local w = p1.wallets
    w.gold = math.max(0, w.gold or 0)
    w.raid = math.max(0, w.raid or 0)
    w.private = math.max(0, w.private or 0)

    local sum = w.gold + w.raid + w.private
    local legacy = math.max(0, p1.gold or 0)
    local diff = legacy - sum
    if math.abs(diff) > 0.0005 then
        if diff > 0 then
            w.gold = w.gold + diff
        else
            local rem = -diff
            for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
                local take = math.min(w[k] or 0, rem)
                w[k] = math.max(0, (w[k] or 0) - take)
                rem = rem - take
                if rem <= 0.0005 then break end
            end
        end
    end
    local total = (w.gold or 0) + (w.raid or 0) + (w.private or 0)
    p1.gold = total
    return total
end

function Market.GetMeta(curKey)
    local map = Games.CURRENCY_META or {}
    return map[curKey] or map.gold or { key = "gold", name = "无色金币", short = "无色币", baseRate = 1.25 }
end

function Market.GetCurrencyName(curKey)
    return Market.GetMeta(curKey).name
end

function Market.GetPrice(s, curKey)
    local m = ensureMarketTables(s)
    if not m then return 1.25 end
    local k = curKey or "gold"
    return (m.prices and m.prices[k]) or m.goldPrice or 1.25
end

function Market.GetTrend(s, curKey)
    local m = ensureMarketTables(s)
    if not m then return "平稳震荡" end
    local k = curKey or "gold"
    return (m.trends and m.trends[k]) or m.trendLabel or "平稳震荡"
end

function Market.GetHistory(s, curKey)
    local m = ensureMarketTables(s)
    if not m then return { 1.25 } end
    local k = curKey or "gold"
    return (m.histories and m.histories[k]) or m.history or { 1.25 }
end

function Market.GetWallet(s, curKey)
    if not s or not s.p1 then return 0 end
    Market.SyncGold(s)
    if not curKey or curKey == "all" then
        return s.p1.gold or 0
    end
    return (s.p1.wallets and s.p1.wallets[curKey]) or 0
end

function Market.AddCurrency(s, curKey, delta)
    if not s or not s.p1 then return 0 end
    Market.SyncGold(s)
    local k = (Games.CURRENCY_META and Games.CURRENCY_META[curKey]) and curKey or "gold"
    local w = s.p1.wallets
    w[k] = math.max(0, (w[k] or 0) + (delta or 0))
    s.p1.gold = (w.gold or 0) + (w.raid or 0) + (w.private or 0)
    return w[k]
end

function Market.GetBestCurrency(s)
    local bestK, bestP = "gold", Market.GetPrice(s, "gold")
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        local p = Market.GetPrice(s, k)
        if p > bestP then
            bestK, bestP = k, p
        end
    end
    return bestK, bestP
end

function Market.SetPendingForecast(s, gameKey, dir)
    local m = ensureMarketTables(s)
    if not m or not gameKey then return false end
    m.pendingForecast[gameKey] = {
        dir = (dir == "down") and "down" or "up",
        source = "tieba",
    }
    return true
end

local function makeBoomEntry(tier, rng)
    local r = rng and rng:Next() or 0.5
    if tier == "hot" then
        local mul = math.floor((1.28 + r * 0.18) * 100 + 0.5) / 100
        return { mul = mul, tier = "hot", label = "新版本红利↑↑" }
    elseif tier == "up" then
        local mul = math.floor((1.12 + r * 0.12) * 100 + 0.5) / 100
        return { mul = mul, tier = "up", label = "单价走强↑" }
    elseif tier == "cold" then
        local mul = math.floor((0.72 + r * 0.13) * 100 + 0.5) / 100
        return { mul = mul, tier = "cold", label = "内卷贬值↓" }
    else
        local mul = math.floor((0.95 + r * 0.10) * 100 + 0.5) / 100
        return { mul = mul, tier = "flat", label = "平稳" }
    end
end

function Market.RollGameBooms(s, rng)
    local m = ensureMarketTables(s)
    if not m then return end
    local order = Games.ORDER or { "gold", "raid", "boost", "companion", "private", "account" }
    local fc = m.pendingForecast or {}
    local hasHotOrUp, hasCold = false, false

    for _, gKey in ipairs(order) do
        local fEntry = fc[gKey]
        local tier
        if fEntry then
            tier = (fEntry.dir == "down") and "cold" or "hot"
        else
            local roll = rng and rng:Next() or 0.5
            if roll < 0.20 then
                tier = "hot"
            elseif roll < 0.45 then
                tier = "up"
            elseif roll < 0.77 then
                tier = "flat"
            else
                tier = "cold"
            end
        end
        m.gameBooms[gKey] = makeBoomEntry(tier, rng)
        if tier == "hot" or tier == "up" then hasHotOrUp = true end
        if tier == "cold" then hasCold = true end
    end

    -- 保底每天至少有一款红利/走强与一款内卷贬值，驱动玩家轮换主攻游戏
    if not hasHotOrUp and #order > 0 then
        local pickIdx = rng and rng:Int(1, #order) or 1
        local pk = order[pickIdx]
        if not (fc[pk] and fc[pk].dir == "down") then
            m.gameBooms[pk] = makeBoomEntry("hot", rng)
        end
    end
    if not hasCold and #order > 1 then
        for _, gKey in ipairs(order) do
            if m.gameBooms[gKey] and m.gameBooms[gKey].tier == "flat" then
                m.gameBooms[gKey] = makeBoomEntry("cold", rng)
                hasCold = true
                break
            end
        end
        if not hasCold then
            local lastK = order[#order]
            if not (fc[lastK] and fc[lastK].dir == "up") then
                m.gameBooms[lastK] = makeBoomEntry("cold", rng)
            end
        end
    end
end

function Market.GetGameBoom(s, gameKey)
    local m = ensureMarketTables(s)
    if not m or not gameKey then return 1.0, "平稳", "flat" end
    local b = m.gameBooms and m.gameBooms[gameKey]
    if not b then return 1.0, "平稳", "flat" end
    return b.mul or 1.0, b.label or "平稳", b.tier or "flat"
end

function Market.GetGameHeatSummary(s, gameKey)
    local g = Games.Get(gameKey)
    local boomMul, boomLabel, boomTier = Market.GetGameBoom(s, gameKey)
    local curKey = g and g.currencyKey
    if curKey then
        local meta = Market.GetMeta(curKey)
        local baseRate = meta.baseRate or 1.25
        local curPrice = Market.GetPrice(s, curKey)
        local rateRatio = curPrice / math.max(0.1, baseRate)
        local combined = math.floor(boomMul * rateRatio * 100 + 0.5) / 100
        local pct = math.floor((combined - 1.0) * 100 + 0.5)
        if boomMul >= 1.12 and rateRatio >= 1.15 then
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = "双涨暴利", tone = "gold",
                detailText = string.format("单价%.2fx × 汇价¥%.2f = 综合+%d%%（双涨暴利）", boomMul, curPrice, pct),
            }
        elseif boomMul <= 0.86 and rateRatio <= 0.88 then
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = "双重冰点", tone = "red",
                detailText = string.format("单价%.2fx × 汇价¥%.2f = 综合%d%%（暂避）", boomMul, curPrice, pct),
            }
        elseif combined >= 1.25 or boomMul >= 1.25 then
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = string.format("红利+%d%%", math.max(10, pct)), tone = "gold",
                detailText = string.format("单价%.2fx · 汇价¥%.2f · 综合+%d%%", boomMul, curPrice, pct),
            }
        elseif combined >= 1.10 or boomMul >= 1.10 then
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = string.format("走强+%d%%", math.max(6, pct)), tone = "green",
                detailText = string.format("单价%.2fx · 汇价¥%.2f（%s）", boomMul, curPrice, boomLabel),
            }
        elseif combined <= 0.86 or boomMul <= 0.86 then
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = string.format("回落%d%%", math.min(-8, pct)), tone = "red",
                detailText = string.format("单价%.2fx · 汇价¥%.2f（%s）", boomMul, curPrice, boomLabel),
            }
        else
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = "平稳", tone = "cyan",
                detailText = string.format("单价%.2fx · 汇价¥%.2f（平稳）", boomMul, curPrice),
            }
        end
    else
        local pct = math.floor((boomMul - 1.0) * 100 + 0.5)
        if boomMul >= 1.25 then
            return {
                combinedMul = boomMul, boomMul = boomMul, rateRatio = 1.0,
                tag = string.format("红利+%d%%", pct), tone = "gold",
                detailText = string.format("今日单价 %.2fx（%s）", boomMul, boomLabel),
            }
        elseif boomMul >= 1.10 then
            return {
                combinedMul = boomMul, boomMul = boomMul, rateRatio = 1.0,
                tag = string.format("走强+%d%%", pct), tone = "green",
                detailText = string.format("今日单价 %.2fx（%s）", boomMul, boomLabel),
            }
        elseif boomMul <= 0.86 then
            return {
                combinedMul = boomMul, boomMul = boomMul, rateRatio = 1.0,
                tag = string.format("回落%d%%", pct), tone = "red",
                detailText = string.format("今日单价 %.2fx（%s）", boomMul, boomLabel),
            }
        else
            return {
                combinedMul = boomMul, boomMul = boomMul, rateRatio = 1.0,
                tag = "平稳", tone = "cyan",
                detailText = string.format("今日单价 %.2fx（平稳）", boomMul),
            }
        end
    end
end

function Market.RollDailyPrice(s, rng)
    local m = ensureMarketTables(s)
    local cycleMul = (Clock.GetCycle(s.day).goldMul or 1.0)
    local shockDown = false
    if m.shockDays and m.shockDays > 0 then
        m.shockDays = m.shockDays - 1
        if m.shockDays == 0 then shockDown = true end
    end

    local fc = m.pendingForecast or {}

    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        local meta = Market.GetMeta(k)
        local baseRate = meta.baseRate or 1.25
        local mean = baseRate * cycleMul
        local cur = (m.prices and m.prices[k]) or baseRate
        local pull = (mean - cur) * 0.22
        local vol = meta.vol or 0.42
        local noise = ((rng and rng:Next() or 0.5) - 0.5) * vol * 1.25

        -- 更强烈的波段浪潮（28%概率大浪，且联动贴吧验证情报）
        local fEntry = fc[meta.gameKey]
        if fEntry then
            local mag = 0.32 + (rng and rng:Next() or 0.5) * 0.16
            noise = (fEntry.dir == "down") and (-mag) or mag
        elseif rng and rng:Next() < 0.28 then
            if rng:Next() < 0.54 then
                noise = noise + (0.26 + rng:Next() * 0.20)
            else
                noise = noise - (0.22 + rng:Next() * 0.16)
            end
        end

        local lo = meta.rateMin or 0.50
        local hi = meta.rateMax or 2.80
        local nextP = math.max(lo, math.min(hi, cur + pull + noise))
        nextP = math.floor(nextP * 100 + 0.5) / 100
        m.prices[k] = nextP

        m.histories[k] = m.histories[k] or {}
        table.insert(m.histories[k], nextP)
        while #m.histories[k] > 7 do table.remove(m.histories[k], 1) end

        if (m.shockDays or 0) == 0 or shockDown then
            if nextP >= baseRate * 1.28 then
                m.trends[k] = "暴涨↑↑"
            elseif nextP > cur + 0.08 then
                m.trends[k] = "走强↑"
            elseif nextP <= baseRate * 0.76 then
                m.trends[k] = "大跌↓↓"
            elseif nextP < cur - 0.08 then
                m.trends[k] = "回落↓"
            else
                m.trends[k] = "震荡"
            end
        end
    end

    Market.RollGameBooms(s, rng)
    m.pendingForecast = {}

    m.goldPrice = m.prices.gold
    m.history = m.histories.gold
    m.trendLabel = m.trends.gold

    local hotKey, hotPrice = nil, 0
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        if m.trends[k] == "暴涨↑↑" and (m.prices[k] or 0) > hotPrice then
            hotKey = k; hotPrice = m.prices[k]
        end
    end
    if hotKey then
        QQBus.PushNpc(s, "abiao", string.format("「哥刚盯到盘口！今天%s暴涨到 ¥%.2f/万，手头有囤货趁高赶紧出！」", Market.GetCurrencyName(hotKey), hotPrice))
    end
end

function Market.AbiaoStats(s)
    local trust = (s.npcs.abiao and s.npcs.abiao.trust) or 10
    local rate = math.min(1.24, 1.08 + math.max(0, trust - 10) * 0.001 + Skills.AbiaoExtraRate(s))
    local scamProb = math.max(0.004, (0.06 - math.max(0, trust - 10) * 0.002) * Skills.AbiaoRiskMul(s))
    return rate, scamProb, trust >= 30
end

function Market.CalcValue(s, currencyKey)
    if not s or not s.p1 then return 0, 0 end
    Market.SyncGold(s)
    local w = s.p1.wallets
    if currencyKey and currencyKey ~= "all" and w[currencyKey] ~= nil then
        local wan = w[currencyKey] or 0
        return wan * Market.GetPrice(s, currencyKey), wan
    end
    local totalVal, totalWan = 0, 0
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        local wan = w[k] or 0
        totalWan = totalWan + wan
        totalVal = totalVal + wan * Market.GetPrice(s, k)
    end
    return totalVal, totalWan
end

function Market.GetAvgCost(s, curKey)
    local m = ensureMarketTables(s)
    m.avgCost = m.avgCost or { gold = 0, raid = 0, private = 0 }
    return m.avgCost[curKey or "gold"] or 0
end

function Market.BuyCurrency(s, curKey, wanAmount)
    if not s or not s.p1 then return false end
    local k = (Games.CURRENCY_META and Games.CURRENCY_META[curKey]) and curKey or "gold"
    local wan = tonumber(wanAmount) or 5
    if wan <= 0 then return false end
    local price = Market.GetPrice(s, k)
    local cost = math.max(1, math.floor(wan * price * Skills.BuyCurrencyMul(s) + 0.5))
    if (s.cash or 0) < cost then
        State.Toast("抄底需现金 ¥" .. cost)
        return false
    end
    local prevWan = Market.GetWallet(s, k)
    local prevAvg = Market.GetAvgCost(s, k)
    local oldCostSum = (prevAvg > 0 and prevWan > 0) and (prevWan * prevAvg) or (prevWan * price)
    local newTotalWan = prevWan + wan
    s.market.avgCost[k] = (oldCostSum + cost) / math.max(0.1, newTotalWan)

    s.cash = s.cash - cost
    State.RecordExpense(s, cost, "invest")
    Market.AddCurrency(s, k, wan)
    Audio.Play("wb_cash")
    State.Float(string.format("抄底 +%.0f万", wan), "cyan")
    State.Toast(string.format("¥%.2f买入%.0f万%s(-¥%d)", price, wan, Market.GetCurrencyName(k), cost))
    State.AddLog(s, string.format("汇价¥%.2f抄底买入 %.0f万%s（花¥%d）", price, wan, Market.GetCurrencyName(k), cost))
    State.Bump(s)
    return true
end

function Market.Sell(s, channel, rng, currencyKey)
    local p1 = s.p1
    Market.SyncGold(s)
    local sellAll = (not currencyKey or currencyKey == "all")
    local curName = sellAll and "全部游戏币" or Market.GetCurrencyName(currencyKey)
    local val, soldWan = Market.CalcValue(s, sellAll and "all" or currencyKey)

    if soldWan < 0.5 then
        State.Toast(string.format("%s 至少攒够 0.5 万才好出货", curName))
        return false
    end
    if channel == "plat" and (p1.phoneLostDays or 0) > 0 then
        State.Toast("昨天丢了手机，今天无法操作平台结算！")
        return false
    end

    local snapshot = { gold = p1.wallets.gold, raid = p1.wallets.raid, private = p1.wallets.private }
    if sellAll then
        p1.wallets.gold = 0
        p1.wallets.raid = 0
        p1.wallets.private = 0
        if s.market and s.market.avgCost then
            s.market.avgCost.gold = 0; s.market.avgCost.raid = 0; s.market.avgCost.private = 0
        end
    else
        p1.wallets[currencyKey] = 0
        if s.market and s.market.avgCost then
            s.market.avgCost[currencyKey] = 0
        end
    end
    p1.gold = (p1.wallets.gold or 0) + (p1.wallets.raid or 0) + (p1.wallets.private or 0)
    p1.lifetimeGoldSold = (p1.lifetimeGoldSold or 0) + soldWan

    if channel == "plat" then
        local net = val * Skills.PlatNetRate(s)
        local audit = rng and rng:Next() < 0.02
        local dueDay = math.floor(s.day + (audit and 3 or 1))
        table.insert(p1.pendingList, { amount = net, dueDay = dueDay, dueMin = 10 * 60 })
        Audio.Play("wb_click")
        if audit then
            State.Toast(string.format("易金阁出%s挂单 ¥%.1f（风控延至第%d天10点到账）", curName, net, dueDay))
        else
            State.Toast(string.format("易金阁售出 %.1f万%s，到账 ¥%.1f（明早10点）", soldWan, curName, net))
        end

    elseif channel == "offline_after" then
        local rate, scamProb = Market.AbiaoStats(s)
        if rng and rng:Next() < scamProb then
            p1.scamCount = (p1.scamCount or 0) + 1
            p1.st.mo = State.Clamp(p1.st.mo - 22)
            Audio.Play("wb_alert")
            State.Float("遭拉黑被骗!", "red")
            State.Toast("踩大坑了！对方收完" .. curName .. "直接删好友拉黑！")
            State.AddLog(s, "线下先货后款被骗走一批" .. curName)
        else
            local net = val * rate
            s.cash = s.cash + net
            p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + net
            State.RecordIncome(s, net, "sell")
            s.npcs.abiao.met = true
            s.npcs.abiao.trust = State.Clamp((s.npcs.abiao.trust or 10) + 6)
            Audio.Play("wb_cash")
            State.Float(string.format("+¥%.1f", net), "amber")
            State.Toast(string.format("阿彪秒收 %.1f万%s，现金 +¥%.1f（信誉+6）", soldWan, curName, net))
            if rng and rng:Next() < (0.03 * Skills.AbiaoRiskMul(s)) then
                p1.bankFrozenDays = 3
                State.Toast("糟了！这笔转款触发银行非柜面风控，冻结3天！")
                State.AddLog(s, "线下出金触发银行卡风控冻结3天")
            end
        end

    elseif channel == "offline_first" then
        local _, _, unlocked = Market.AbiaoStats(s)
        if not unlocked then
            State.Toast("阿彪信誉不足 30，不愿给你先款后货")
            p1.wallets = snapshot
            p1.gold = (snapshot.gold or 0) + (snapshot.raid or 0) + (snapshot.private or 0)
            p1.lifetimeGoldSold = math.max(0, (p1.lifetimeGoldSold or 0) - soldWan)
            return false
        end
        local net = val * 1.05
        s.cash = s.cash + net
        p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + net
        State.RecordIncome(s, net, "sell")
        s.npcs.abiao.trust = State.Clamp((s.npcs.abiao.trust or 10) + 3)
        Audio.Play("wb_cash")
        State.Float(string.format("+¥%.1f", net), "amber")
        State.Toast(string.format("阿彪先款秒收 %.1f万%s +¥%.1f！稳赚溢价", soldWan, curName, net))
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
            State.RecordIncome(s, p.amount, "sell")
            table.remove(p1.pendingList, i)
            Audio.Play("wb_cash")
            State.Float(string.format("易金阁+¥%.1f", p.amount), "amber")
            State.Toast(string.format("易金阁货款到账 +¥%.1f", p.amount))
            QQBus.PushNpc(s, "abiao", string.format("「易金阁托管的 ¥%.1f 货款刚打你账上啦！急用钱下次直接找哥走线下秒结。」", p.amount))
        end
    end
end

return Market
