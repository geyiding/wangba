-- ============================================================================
-- Market: 分游戏独立货币、实时汇价走势、易金阁 vs 阿彪线下收金与风控审核
-- ============================================================================
local State = require("core/State")
local Clock = require("core/Clock")
local Games = require("config/Games")
local Season = require("core/GameSeason")
local Audio = require("core/AudioService")
local Skills = require("phase1/Skills")
local QQBus = require("phase1/QQBus")

local Market = {}

Market.EN_COST = { buy = 5, sell = 2 }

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
    for _, gKey in ipairs(Games.ALL_ORDER or Games.ORDER or { "gold", "raid", "boost", "companion", "private", "account" }) do
        if not m.gameBooms[gKey] then
            local d = DEFAULT_BOOMS[gKey] or { mul = 1.0, tier = "flat", label = "平稳" }
            m.gameBooms[gKey] = { mul = d.mul, tier = d.tier, label = d.label }
        end
    end
    m.pendingForecast = m.pendingForecast or {}
    m.avgCost = m.avgCost or { gold = 0, raid = 0, private = 0 }
    m.boughtWan = m.boughtWan or { gold = 0, raid = 0, private = 0 }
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
    local m = s.market
    if m and m.boughtWan then
        for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
            m.boughtWan[k] = math.max(0, math.min(w[k] or 0, m.boughtWan[k] or 0))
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
    local order = Games.ALL_ORDER or Games.ORDER or { "gold", "raid", "boost", "companion", "private", "account" }
    local fc = m.pendingForecast or {}
    local hasHotOrUp, hasCold = false, false

    for _, gKey in ipairs(order) do
        local fEntry = fc[gKey]
        local phase = Season.Match(s, gKey)
        local tier
        if fEntry then
            tier = (fEntry.dir == "down") and "cold" or "hot"
        elseif phase then
            tier = phase.tier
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
        for i = 0, #order - 1 do
            pk = order[(pickIdx + i - 1) % #order + 1]
            if not fc[pk] and not Season.Match(s, pk) then
                m.gameBooms[pk] = makeBoomEntry("hot", rng)
                break
            end
        end
    end
    if not hasCold and #order > 1 then
        for _, gKey in ipairs(order) do
            if not fc[gKey] and not Season.Match(s, gKey) and m.gameBooms[gKey].tier == "flat" then
                m.gameBooms[gKey] = makeBoomEntry("cold", rng)
                hasCold = true
                break
            end
        end
        if not hasCold then
            for i = #order, 1, -1 do
                local key = order[i]
                if not fc[key] and not Season.Match(s, key) then
                    m.gameBooms[key] = makeBoomEntry("cold", rng)
                    break
                end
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
        local phase = Season.Match(s, gameKey)
        if phase then
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = string.format("%s%+d%%", phase.name, pct),
                tone = pct >= 25 and "gold" or pct >= 5 and "green" or pct <= -5 and "red" or "cyan",
                detailText = string.format("%s · 单价%.2fx · 汇价¥%.2f · 综合%+d%%", phase.name, boomMul, curPrice, pct),
            }
        end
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
        elseif combined >= 1.25 then
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = string.format("红利+%d%%", pct), tone = "gold",
                detailText = string.format("单价%.2fx · 汇价¥%.2f · 综合+%d%%", boomMul, curPrice, pct),
            }
        elseif combined >= 1.10 then
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = string.format("走强+%d%%", pct), tone = "green",
                detailText = string.format("单价%.2fx · 汇价¥%.2f · 综合%+d%%", boomMul, curPrice, pct),
            }
        elseif combined <= 0.90 then
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = string.format("回落%d%%", pct), tone = "red",
                detailText = string.format("单价%.2fx · 汇价¥%.2f · 综合%+d%%", boomMul, curPrice, pct),
            }
        else
            return {
                combinedMul = combined, boomMul = boomMul, rateRatio = rateRatio,
                tag = "平稳", tone = "cyan",
                detailText = string.format("单价%.2fx · 汇价¥%.2f · 综合%+d%%", boomMul, curPrice, pct),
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

        -- 更强烈的波段浪潮（28%概率大浪，且联动水吧论坛验证情报）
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

        -- 版本只改变买卖压力，保留意外波动和已采纳的论坛情报。
        local phase = Season.Match(s, meta.gameKey)
        if phase and not fEntry then noise = noise + baseRate * phase.drift end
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

    if m.live then
        local live = m.live
        live.day = s.day or 1
        live.pnlDay = 0
        live.tradesDay = 0
        live.boughtTodayWan = 0
        live.sessionSeq = (live.sessionSeq or 1) + 1
        if live.series then
            for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
                local meta = Market.GetMeta(k)
                local sr = live.series[k]
                local nextP = m.prices[k] or meta.baseRate or 1.25
                if sr then
                    sr.open = nextP
                    sr.points = sr.points or {}
                    table.insert(sr.points, nextP)
                    while #sr.points > 20 do
                        table.remove(sr.points, 1)
                    end
                    local hi, lo = nextP, nextP
                    for _, p in ipairs(sr.points) do
                        if p > hi then hi = p end
                        if p < lo then lo = p end
                    end
                    sr.high = hi
                    sr.low = lo
                end
            end
        end
    end

    local hotKey, hotPrice = nil, 0
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        if m.trends[k] == "暴涨↑↑" and (m.prices[k] or 0) > hotPrice then
            hotKey = k; hotPrice = m.prices[k]
        end
    end
    if hotKey then
        QQBus.PushNpc(s, "abiao", string.format("「%s涨到 ¥%.2f/万，有货趁高出！」", Market.GetCurrencyName(hotKey), hotPrice))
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

function Market.GetBoughtWan(s, curKey)
    local m = ensureMarketTables(s)
    if not m or not m.boughtWan then return 0 end
    Market.SyncGold(s)
    return m.boughtWan[curKey or "gold"] or 0
end

function Market.GetFarmedWan(s, curKey)
    local bal = Market.GetWallet(s, curKey)
    local bought = Market.GetBoughtWan(s, curKey)
    return math.max(0, bal - bought)
end

function Market.GetSpotSpread(s)
    return math.max(0.015, 0.030 - Skills.GetLevel(s, "market_sense") * 0.003)
end

function Market.GetSpotFeeRate(s)
    return Market.GetSpotSpread(s) * 0.6
end

function Market.GetOrderSlippage(wan)
    local w = tonumber(wan) or 0
    if w <= 50 then return 0 end
    return math.min(0.04, ((w - 50) / 50) * 0.005)
end

function Market.GetSpotBuyQuote(s, curKey, wanAmount)
    local k = (Games.CURRENCY_META and Games.CURRENCY_META[curKey]) and curKey or "gold"
    local wan = math.max(0, tonumber(wanAmount) or 0)
    local price = Market.GetPrice(s, k)
    local spread = Market.GetSpotSpread(s)
    local slip = Market.GetOrderSlippage(wan)
    local unitCost = price * (1 + spread * 0.4 + slip)
    local cost = (wan > 0) and math.max(0.5, math.ceil(wan * unitCost * 10) / 10) or 0
    return cost, unitCost, slip
end

function Market.GetSpotSellQuote(s, curKey, wanAmount)
    local k = (Games.CURRENCY_META and Games.CURRENCY_META[curKey]) and curKey or "gold"
    local wan = math.max(0, tonumber(wanAmount) or 0)
    local price = Market.GetPrice(s, k)
    local spread = Market.GetSpotSpread(s)
    local slip = Market.GetOrderSlippage(wan)
    local okDl, dl = pcall(require, "phase1/DailyLucky")
    local sellMul = (okDl and dl and s and s.dailyLucky) and (dl.GetModifiers(s).sellMul or 1.0) or 1.0
    local unitNet = price * (1 - spread * 0.6 - slip) * sellMul
    local net = (wan > 0) and (math.floor(wan * unitNet * 10) / 10) or 0
    return net, unitNet, slip
end

function Market.BuyCurrency(s, curKey, wanAmount)
    if not s or not s.p1 then return false end
    local m = ensureMarketTables(s)
    local k = (Games.CURRENCY_META and Games.CURRENCY_META[curKey]) and curKey or "gold"
    local wan = tonumber(wanAmount) or 5
    if wan <= 0 then return false end
    local price = Market.GetPrice(s, k)
    -- 盘口嗅觉减免 3% 交易费用，绝不低于现价防低价抄底无损套利
    local cost = math.max(1, math.ceil(wan * price * (1 + 0.03 * Skills.BuyCurrencyMul(s))))
    if (s.cash or 0) < cost then
        State.Toast("收币需现金 ¥" .. cost)
        return false
    end
    if ((s.p1 and s.p1.st and s.p1.st.en) or 0) < Market.EN_COST.buy then
        State.Toast("盯盘吃货需 5 精力，先去补状态")
        return false
    end
    s.p1.st.en = State.Clamp((s.p1.st.en or 0) - Market.EN_COST.buy)
    local prevWan = Market.GetWallet(s, k)
    local prevAvg = Market.GetAvgCost(s, k)
    local oldCostSum = (prevAvg > 0 and prevWan > 0) and (prevWan * prevAvg) or (prevWan * price)
    local newTotalWan = prevWan + wan

    s.cash = s.cash - cost
    State.RecordExpense(s, cost, "invest")
    Market.AddCurrency(s, k, wan)
    -- 必须在 AddCurrency 增仓之后再写入 boughtWan，否则 AddCurrency 内的 SyncGold 会按旧余额裁剪归零
    s.market.avgCost[k] = (oldCostSum + cost) / math.max(0.1, newTotalWan)
    m.boughtWan[k] = (m.boughtWan[k] or 0) + wan
    Audio.Play("wb_cash")
    State.AddDailyStat(s, "marketTrades", 1)
    State.Float(string.format("收币 +%.0f万", wan), "cyan")
    State.Toast(string.format("¥%.2f买入%.0f万%s(-¥%d)", price, wan, Market.GetCurrencyName(k), cost))
    State.AddLog(s, string.format("比例¥%.2f买入 %.0f万%s（花¥%d）", price, wan, Market.GetCurrencyName(k), cost))
    State.Bump(s)
    return true
end

function Market.Sell(s, channel, rng, currencyKey)
    local p1 = s.p1
    local m = ensureMarketTables(s)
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

    -- 区分手打搬砖币 vs 交易行倒买仓：阿彪只对手打币给线下溢价，严防买币转手重复套取阿彪溢价套利
    local farmedVal, boughtVal = 0, 0
    if sellAll then
        for _, ck in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
            local balK = p1.wallets[ck] or 0
            local bgtK = math.min(balK, (m.boughtWan and m.boughtWan[ck]) or 0)
            local frmK = math.max(0, balK - bgtK)
            local pK = Market.GetPrice(s, ck)
            farmedVal = farmedVal + frmK * pK
            boughtVal = boughtVal + bgtK * pK
        end
    else
        local balK = p1.wallets[currencyKey] or 0
        local bgtK = math.min(balK, (m.boughtWan and m.boughtWan[currencyKey]) or 0)
        local frmK = math.max(0, balK - bgtK)
        local pK = Market.GetPrice(s, currencyKey)
        farmedVal = frmK * pK
        boughtVal = bgtK * pK
    end

    local snapshot = { gold = p1.wallets.gold, raid = p1.wallets.raid, private = p1.wallets.private }
    local boughtSnapshot = {
        gold = (m.boughtWan and m.boughtWan.gold) or 0,
        raid = (m.boughtWan and m.boughtWan.raid) or 0,
        private = (m.boughtWan and m.boughtWan.private) or 0,
    }
    if sellAll then
        p1.wallets.gold = 0
        p1.wallets.raid = 0
        p1.wallets.private = 0
        if s.market and s.market.avgCost then
            s.market.avgCost.gold = 0; s.market.avgCost.raid = 0; s.market.avgCost.private = 0
        end
        if s.market and s.market.boughtWan then
            s.market.boughtWan.gold = 0; s.market.boughtWan.raid = 0; s.market.boughtWan.private = 0
        end
    else
        p1.wallets[currencyKey] = 0
        if s.market and s.market.avgCost then
            s.market.avgCost[currencyKey] = 0
        end
        if s.market and s.market.boughtWan then
            s.market.boughtWan[currencyKey] = 0
        end
    end
    p1.gold = (p1.wallets.gold or 0) + (p1.wallets.raid or 0) + (p1.wallets.private or 0)
    p1.lifetimeGoldSold = (p1.lifetimeGoldSold or 0) + soldWan

    local boughtSellRate = 1.0 - Market.GetSpotSpread(s) * 0.6
    local okDlS, dlS = pcall(require, "phase1/DailyLucky")
    local dailySellMul = (okDlS and dlS and s and s.dailyLucky) and (dlS.GetModifiers(s).sellMul or 1.0) or 1.0
    val = val * dailySellMul
    farmedVal = farmedVal * dailySellMul
    boughtVal = boughtVal * dailySellMul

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
            State.Float("遭拉黑损失!", "red")
            State.Toast("踩大坑了！对方收完" .. curName .. "直接删好友拉黑！")
            State.AddLog(s, "线下先货后款损失一批" .. curName)
        else
            local net = farmedVal * rate + boughtVal * boughtSellRate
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
            if m.boughtWan then m.boughtWan = boughtSnapshot end
            p1.gold = (snapshot.gold or 0) + (snapshot.raid or 0) + (snapshot.private or 0)
            p1.lifetimeGoldSold = math.max(0, (p1.lifetimeGoldSold or 0) - soldWan)
            return false
        end
        local net = farmedVal * 1.05 + boughtVal * boughtSellRate
        s.cash = s.cash + net
        p1.totalEarnedP1 = (p1.totalEarnedP1 or 0) + net
        State.RecordIncome(s, net, "sell")
        s.npcs.abiao.trust = State.Clamp((s.npcs.abiao.trust or 10) + 3)
        Audio.Play("wb_cash")
        State.Float(string.format("+¥%.1f", net), "amber")
        State.Toast(string.format("阿彪先款秒收 %.1f万%s +¥%.1f！", soldWan, curName, net))
        if rng and rng:Next() < 0.03 then
            p1.bankFrozenDays = 3
            State.Toast("注意：银行卡触发异常排查冻结 3 天！")
        end
    end

    if p1 and p1.st then
        p1.st.en = State.Clamp((p1.st.en or 0) - Market.EN_COST.sell)
    end
    State.AddDailyStat(s, "goldSales", 1)
    State.AddDailyStat(s, "marketTrades", 1)
    State.Bump(s)
    return true
end

-- ---------------------------------------------------------------------------
-- 实时比例交易行（每日08:00/20:00两次调价 · 20场平滑波动曲线 · 五重防套利封堵）
-- ---------------------------------------------------------------------------
local MAX_SESSION_POINTS = 20

local LIVE_BETA = {
    gold = 0.068,
    raid = 0.092,
    private = 0.115,
}

local CATALYST_POOL = {
    { cur = "gold",    dir = "up",   mom = 0.78,  ticks = 2, text = "【跨区】跨5大商扫货无色，收金比例上浮↑" },
    { cur = "gold",    dir = "up",   mom = 0.66,  ticks = 2, text = "【版本】新团本门槛刚需，无色全区紧俏↑" },
    { cur = "gold",    dir = "up",   mom = 0.86,  ticks = 2, text = "【合区】大区合服备战，硬通无色连续走高↑" },
    { cur = "gold",    dir = "down", mom = -0.76, ticks = 2, text = "【甩货】工作室集中清无色，比例走低↓" },
    { cur = "gold",    dir = "down", mom = -0.64, ticks = 2, text = "【严打】全服清查脚本产出，低价抛币↓" },
    { cur = "gold",    dir = "down", mom = -0.82, ticks = 2, text = "【冷清】玩家陆续下线，无色接盘转冷↓" },

    { cur = "raid",    dir = "up",   mom = 0.85,  ticks = 2, text = "【开荒】绝密图开荒耗资大，摸金币紧俏↑" },
    { cur = "raid",    dir = "up",   mom = 0.72,  ticks = 2, text = "【缺货】老板连开红装耗尽库存，收币涨价↑" },
    { cur = "raid",    dir = "up",   mom = 0.90,  ticks = 2, text = "【高爆】全服限时高爆活动，金价直线上窜↑" },
    { cur = "raid",    dir = "down", mom = -0.80, ticks = 2, text = "【产过】周末摸金车队爆仓，市价回调↓" },
    { cur = "raid",    dir = "down", mom = -0.68, ticks = 2, text = "【改版】掉率下调传闻发酵，商行压价收币↓" },
    { cur = "raid",    dir = "down", mom = -0.86, ticks = 2, text = "【抛压】大老板出坑退游清仓，比例急跌↓" },

    { cur = "private", dir = "up",   mom = 0.92,  ticks = 2, text = "【攻沙】今晚跨服沙城战，土豪高价抢元宝↑" },
    { cur = "private", dir = "up",   mom = 0.76,  ticks = 2, text = "【充值】新服战区开启，全服狂收元宝↑" },
    { cur = "private", dir = "up",   mom = 0.84,  ticks = 2, text = "【回收】区服物价回暖，元宝兑换走强↑" },
    { cur = "private", dir = "down", mom = -0.90, ticks = 2, text = "【滚服】新老区更替分流，元宝大幅贬值↓" },
    { cur = "private", dir = "down", mom = -0.72, ticks = 2, text = "【放水】官方福利多倍掉元宝，比价走低↓" },
    { cur = "private", dir = "down", mom = -0.82, ticks = 2, text = "【停收】多个大金商临时停收，比例跳水↓" },
}

local function round2(v)
    return math.floor(v * 100 + 0.5) / 100
end

local function clampPrice(curKey, val)
    local meta = Market.GetMeta(curKey)
    local lo = meta.rateMin or 0.48
    local hi = meta.rateMax or 2.85
    return round2(math.max(lo, math.min(hi, val)))
end

local function makeLiveRandFn(live, rng)
    return function()
        if rng and rng.Next then
            return rng:Next()
        end
        live._seed = ((live._seed or 13579) * 1103515245 + 12345) % 2147483648
        return (live._seed % 10000) / 10000
    end
end

local function seedSeries(curKey, currentPrice)
    local meta = Market.GetMeta(curKey)
    local beta = LIVE_BETA[curKey] or 0.08
    local endP = clampPrice(curKey, currentPrice or meta.baseRate or 1.25)

    local count = 14
    local offsets = {
        -0.06, -0.02, 0.03, 0.06, 0.02, -0.04, -0.07,
        -0.01, 0.05, 0.08, 0.03, -0.03, 0.02, 0.00,
    }
    local phaseShift = (curKey == "raid" and 5) or (curKey == "private" and 9) or 0
    local points = {}
    local scale = beta * 1.8
    local hiMax, loMin = endP, endP
    for i = 1, count do
        local p
        if i == count then
            p = endP
        else
            local idx = ((i + phaseShift - 1) % #offsets) + 1
            p = clampPrice(curKey, endP + offsets[idx] * scale * 11)
        end
        points[i] = p
        if p > hiMax then hiMax = p end
        if p < loMin then loMin = p end
    end

    return {
        open = points[1],
        high = hiMax,
        low = loMin,
        mom = 0,
        momTicks = 0,
        points = points,
    }
end

local function ensureLive(s)
    local m = ensureMarketTables(s)
    if not m then return nil, nil end
    if not m.live then
        m.live = {
            speedMul = 1,
            tickAcc = 0,
            day = s.day or 1,
            pnlDay = 0,
            tradesDay = 0,
            boughtTodayWan = 0,
            sessionSeq = 1,
            nextNewsIn = 1,
            lastNewsIdx = 0,
            _seed = (s.day or 1) * 9173 + 421,
            news = {
                text = "每日08:00与20:00随市价调整两次",
                curKey = "gold",
                dir = "flat",
                seq = 1,
            },
            series = {},
        }
    end
    local live = m.live
    live.boughtTodayWan = live.boughtTodayWan or 0
    live.sessionSeq = live.sessionSeq or 1
    live.series = live.series or {}
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        if not live.series[k] or not live.series[k].points or #live.series[k].points == 0 then
            live.series[k] = seedSeries(k, m.prices[k])
        end
    end
    if not live.news then
        live.news = { text = "每日08:00与20:00随市价调整两次", curKey = "gold", dir = "flat", seq = 1 }
    end
    return live, m
end

function Market.GetNextSessionText(s)
    local mMin = ((s and s.minute) or 0) % 1440
    return (mMin >= 480 and mMin < 1200) and "下次调价 20:00" or "下次调价 08:00"
end

function Market.GetSessionSeq(s)
    local live = ensureLive(s)
    return (live and live.sessionSeq) or 1
end

function Market.GetDailyBuyQuota(s)
    local live = ensureLive(s)
    local ch = (s and s.chapter) or 0
    local baseCap = (ch >= 3 and 600) or (ch >= 2 and 300) or 150
    local cap = baseCap + Skills.GetLevel(s, "frugal_living") * 50
    local used = (live and live.boughtTodayWan) or 0
    return used, cap, math.max(0, cap - used)
end

function Market.GetLiveSeries(s, curKey)
    local live = ensureLive(s)
    if not live then return nil end
    local k = (Games.CURRENCY_META and Games.CURRENCY_META[curKey]) and curKey or "gold"
    return live.series[k]
end

function Market.GetLiveNews(s)
    local live = ensureLive(s)
    return live and live.news or nil
end

function Market.GetLiveStats(s)
    local live = ensureLive(s)
    local used, cap, rem = Market.GetDailyBuyQuota(s)
    return {
        speedMul = (live and live.speedMul) or 1,
        pnlDay = (live and live.pnlDay) or 0,
        tradesDay = (live and live.tradesDay) or 0,
        boughtTodayWan = used,
        buyCapWan = cap,
        buyRemWan = rem,
        spreadRate = Market.GetSpotSpread(s),
        feeRate = Market.GetSpotFeeRate(s),
        sessionSeq = (live and live.sessionSeq) or 1,
    }
end

function Market.SetLiveSpeed(s, mul)
    local live = ensureLive(s)
    if not live then return 1 end
    live.speedMul = (mul == 2) and 2 or 1
    return live.speedMul
end

function Market.GetLiveChangePct(s, curKey)
    local sr = Market.GetLiveSeries(s, curKey)
    local price = Market.GetPrice(s, curKey)
    local openP = (sr and sr.open) or price
    if openP <= 0.01 then return 0 end
    return ((price - openP) / openP) * 100
end

local function appendLivePoint(sr, curKey, nextP, m)
    table.insert(sr.points, nextP)
    while #sr.points > MAX_SESSION_POINTS do
        table.remove(sr.points, 1)
    end
    local winHi, winLo = nextP, nextP
    for _, p in ipairs(sr.points) do
        if p > winHi then winHi = p end
        if p < winLo then winLo = p end
    end
    sr.high = winHi
    sr.low = winLo
    if m and m.prices then
        m.prices[curKey] = nextP
        if curKey == "gold" then m.goldPrice = nextP end
    end
end

-- 每日两次定时调价节点（08:00 早盘 / 20:00 晚盘）调用，避免读秒高频跳价刷复利
function Market.TickSession(s, slotTag, rng)
    local live, m = ensureLive(s)
    if not live or not m then return false, nil end

    local rand = makeLiveRandFn(live, rng)
    local spawnedNews = nil
    local instantShockKey, instantShockVal = nil, 0

    if #CATALYST_POOL > 0 and rand() < 0.72 then
        local idx = math.floor(rand() * #CATALYST_POOL) + 1
        if idx > #CATALYST_POOL then idx = #CATALYST_POOL end
        if #CATALYST_POOL > 1 and idx == (live.lastNewsIdx or 0) then
            idx = (idx % #CATALYST_POOL) + 1
        end
        live.lastNewsIdx = idx
        local item = CATALYST_POOL[idx]
        live.news = {
            text = item.text,
            curKey = item.cur,
            dir = item.dir,
            seq = ((live.news and live.news.seq) or 0) + 1,
        }
        spawnedNews = live.news
        local targetSr = live.series[item.cur]
        if targetSr then
            local betaT = LIVE_BETA[item.cur] or 0.08
            instantShockKey = item.cur
            instantShockVal = item.mom * betaT * 1.15
            local rollFollow = rand()
            if rollFollow < 0.55 then
                targetSr.mom = item.mom * 0.55
                targetSr.momTicks = 1
            elseif rollFollow < 0.78 then
                targetSr.mom = 0
                targetSr.momTicks = 0
            else
                targetSr.mom = -item.mom * 0.50
                targetSr.momTicks = 1
            end
        end
    end

    local cycleMul = (s.day and Clock.GetCycle(s.day).goldMul) or 1.0
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        local meta = Market.GetMeta(k)
        local baseRate = meta.baseRate or 1.25
        local mean = baseRate * cycleMul
        local lo = meta.rateMin or 0.48
        local hi = meta.rateMax or 2.85
        local beta = LIVE_BETA[k] or 0.08
        local sr = live.series[k]
        local prevP = m.prices[k] or baseRate

        local pull = (mean - prevP) * 0.16
        if prevP <= lo + 0.14 then
            pull = pull + beta * 0.72
        elseif prevP >= hi - 0.20 then
            pull = pull - beta * 0.72
        end

        local shock = (instantShockKey == k) and instantShockVal or 0
        local momDrift = 0
        if (sr.momTicks or 0) > 0 then
            momDrift = (sr.mom or 0) * beta * 0.85
            sr.mom = 0
            sr.momTicks = 0
        end

        local noise = (rand() - 0.5) * beta * 2.2
        local nextP = clampPrice(k, prevP + pull + shock + momDrift + noise)
        appendLivePoint(sr, k, nextP, m)

        local delta = nextP - prevP
        if delta >= beta * 0.85 or nextP >= baseRate * 1.28 then
            m.trends[k] = "暴涨↑↑"
        elseif delta > 0.005 then
            m.trends[k] = "上浮↑"
        elseif delta <= -beta * 0.85 or nextP <= baseRate * 0.74 then
            m.trends[k] = "急跌↓↓"
        elseif delta < -0.005 then
            m.trends[k] = "回落↓"
        else
            m.trends[k] = "平稳"
        end
    end

    live.sessionSeq = (live.sessionSeq or 1) + 1
    m.goldPrice = m.prices.gold
    m.trendLabel = m.trends.gold
    return true, spawnedNews
end

-- 兼容保留接口：已切换为游戏内 08:00 / 20:00 两次调价，实时壁钟帧不再高频跳价
function Market.TickLive(s, dt, rng)
    return false, nil
end

function Market.SpotBuy(s, curKey, wanAmount)
    if not s or not s.p1 then return false end
    local live, m = ensureLive(s)
    local k = (Games.CURRENCY_META and Games.CURRENCY_META[curKey]) and curKey or "gold"
    local wan = math.floor((tonumber(wanAmount) or 0) * 10 + 0.5) / 10
    if wan < 0.5 then
        State.Toast("至少买入 0.5 万游戏币")
        return false
    end

    local used, cap, rem = Market.GetDailyBuyQuota(s)
    if rem < 0.5 then
        State.Toast(string.format("今日行内收币限额已满(%d/%d万)", math.floor(used + 0.5), math.floor(cap)))
        return false
    end
    if wan > rem then
        wan = math.floor(rem * 10) / 10
        if wan < 0.5 then
            State.Toast("今日剩余收币额度不足 0.5 万")
            return false
        end
    end

    local price = Market.GetPrice(s, k)
    local cost, _, slip = Market.GetSpotBuyQuote(s, k, wan)
    if (s.cash or 0) + 1e-6 < cost then
        State.Toast(string.format("买入需现金 ¥%.1f", cost))
        return false
    end
    if ((s.p1 and s.p1.st and s.p1.st.en) or 0) < Market.EN_COST.buy then
        State.Toast("盯盘买入需 5 精力，先去补状态")
        return false
    end
    s.p1.st.en = State.Clamp((s.p1.st.en or 0) - Market.EN_COST.buy)

    local prevWan = Market.GetWallet(s, k)
    local prevAvg = Market.GetAvgCost(s, k)
    local oldCostSum = (prevAvg > 0 and prevWan > 0) and (prevWan * prevAvg) or (prevWan * price)
    local newTotalWan = prevWan + wan

    s.cash = math.max(0, (s.cash or 0) - cost)
    State.RecordExpense(s, cost, "invest")
    Market.AddCurrency(s, k, wan)
    -- 必须在 AddCurrency 增仓之后再写入 boughtWan，否则 SyncGold 会按旧钱包余额裁剪归零
    m.avgCost[k] = (oldCostSum + cost) / math.max(0.1, newTotalWan)
    m.boughtWan[k] = (m.boughtWan[k] or 0) + wan
    if live then
        live.tradesDay = (live.tradesDay or 0) + 1
        live.boughtTodayWan = math.floor(((live.boughtTodayWan or 0) + wan) * 10 + 0.5) / 10
        if wan >= 25 and live.series and live.series[k] then
            local impact = math.min(0.03, (wan / 100) * 0.02)
            if impact >= 0.01 then
                appendLivePoint(live.series[k], k, clampPrice(k, price + impact), m)
            end
        end
    end

    Audio.Play("wb_cash")
    State.AddDailyStat(s, "marketTrades", 1)
    State.Float(string.format("买入 +%.1f万", wan), "cyan")
    if slip > 0 then
        State.Toast(string.format("大单滑点+%.1f%% · 买入%.1f万%s(-¥%.1f)", slip * 100, wan, Market.GetCurrencyName(k), cost))
    else
        State.Toast(string.format("¥%.2f买入%.1f万%s(-¥%.1f)", price, wan, Market.GetCurrencyName(k), cost))
    end
    State.Bump(s)
    return true, {
        curKey = k,
        wan = wan,
        price = price,
        cost = cost,
        avgCost = m.avgCost[k],
        slip = slip,
    }
end

function Market.SpotSell(s, curKey, wanAmount)
    if not s or not s.p1 then return false end
    local live, m = ensureLive(s)
    Market.SyncGold(s)
    local k = (Games.CURRENCY_META and Games.CURRENCY_META[curKey]) and curKey or "gold"
    local bal = Market.GetWallet(s, k)
    if bal < 0.5 then
        State.Toast(Market.GetCurrencyName(k) .. "不足 0.5 万")
        return false
    end

    local reqWan = tonumber(wanAmount) or bal
    local wan = math.min(bal, reqWan)
    if bal - wan < 0.05 then
        wan = bal
    else
        wan = math.floor(wan * 10 + 0.5) / 10
    end
    if wan < 0.5 then
        State.Toast("至少出货 0.5 万")
        return false
    end

    local price = Market.GetPrice(s, k)
    local net, unitNet, slip = Market.GetSpotSellQuote(s, k, wan)
    local avg = Market.GetAvgCost(s, k)
    local prevBought = (m.boughtWan and m.boughtWan[k]) or 0
    local hadAvg = (avg > 0 and prevBought > 0.05)
    local pnl = hadAvg and (math.floor((net - wan * avg) * 10 + 0.5) / 10) or 0
    local pnlPct = (hadAvg and avg > 0) and ((unitNet - avg) / avg * 100) or 0

    local w = s.p1.wallets
    w[k] = math.max(0, (w[k] or 0) - wan)
    if m.boughtWan then
        m.boughtWan[k] = math.max(0, (m.boughtWan[k] or 0) - wan)
    end
    if w[k] < 0.05 then
        w[k] = 0
        if m.avgCost then m.avgCost[k] = 0 end
        if m.boughtWan then m.boughtWan[k] = 0 end
    elseif m.boughtWan and (m.boughtWan[k] or 0) < 0.05 then
        m.boughtWan[k] = 0
        if m.avgCost then m.avgCost[k] = 0 end
    end
    s.p1.gold = (w.gold or 0) + (w.raid or 0) + (w.private or 0)
    s.p1.lifetimeGoldSold = (s.p1.lifetimeGoldSold or 0) + wan

    local soldBought = math.min(wan, prevBought)
    local soldFarmed = math.max(0, wan - soldBought)
    local farmedIncome = (wan > 0) and (net * (soldFarmed / wan)) or 0
    local boughtGross = (wan > 0) and (net * (soldBought / wan)) or 0
    local boughtProfit = math.max(0, boughtGross - soldBought * (avg > 0 and avg or price))
    local recordAmt = math.floor((farmedIncome + boughtProfit) * 10 + 0.5) / 10

    s.cash = (s.cash or 0) + net
    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + recordAmt
    State.RecordIncome(s, recordAmt, "sell")
    if live then
        if hadAvg then
            live.pnlDay = math.floor(((live.pnlDay or 0) + pnl) * 10 + 0.5) / 10
        end
        live.tradesDay = (live.tradesDay or 0) + 1
        if wan >= 25 and live.series and live.series[k] then
            local impact = math.min(0.03, (wan / 100) * 0.02)
            if impact >= 0.01 then
                appendLivePoint(live.series[k], k, clampPrice(k, price - impact), m)
            end
        end
    end

    if pnl >= 0 then
        Audio.Play("wb_cash")
        local fTxt = hadAvg and string.format("+¥%.1f(盈%.1f)", net, pnl) or string.format("+¥%.1f", net)
        State.Float(fTxt, "amber")
    else
        Audio.Play("wb_click")
        State.Float(string.format("+¥%.1f(损%.1f)", net, math.abs(pnl)), "red")
    end
    if slip > 0 then
        State.Toast(string.format("大单滑点-%.1f%% · 兑出%.1f万%s +¥%.1f", slip * 100, wan, Market.GetCurrencyName(k), net))
    else
        State.Toast(string.format("现价¥%.2f兑出%.1f万%s +¥%.1f", price, wan, Market.GetCurrencyName(k), net))
    end
    if s.p1 and s.p1.st then
        s.p1.st.en = State.Clamp((s.p1.st.en or 0) - Market.EN_COST.sell)
    end
    State.AddDailyStat(s, "goldSales", 1)
    State.AddDailyStat(s, "marketTrades", 1)
    State.Bump(s)
    return true, {
        curKey = k,
        wan = wan,
        price = price,
        net = net,
        pnl = pnl,
        pnlPct = pnlPct,
        hadAvg = hadAvg,
        slip = slip,
    }
end

function Market.CalcSpotSellAll(s)
    if not s or not s.p1 then return 0, 0, 0 end
    Market.SyncGold(s)
    local m = ensureMarketTables(s)
    local totalNet, totalWan, earnedNet = 0, 0, 0
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        local bal = Market.GetWallet(s, k)
        if bal >= 0.5 then
            local net = Market.GetSpotSellQuote(s, k, bal)
            totalNet = totalNet + (net or 0)
            totalWan = totalWan + bal
            local bgt = math.min(bal, (m.boughtWan and m.boughtWan[k]) or 0)
            local frm = math.max(0, bal - bgt)
            if bal > 0 then
                earnedNet = earnedNet + (net or 0) * (frm / bal)
            end
        end
    end
    return totalNet, totalWan, earnedNet
end

function Market.SpotSellAll(s)
    if not s or not s.p1 then return false, 0, 0 end
    Market.SyncGold(s)
    local m = ensureMarketTables(s)
    local soldAny, soldKinds, totalCash, earnedCash = false, 0, 0, 0
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        local bal = Market.GetWallet(s, k)
        if bal >= 0.5 then
            local bgt = math.min(bal, (m.boughtWan and m.boughtWan[k]) or 0)
            local frm = math.max(0, bal - bgt)
            local ok, info = Market.SpotSell(s, k, bal)
            if ok then
                soldAny = true
                soldKinds = soldKinds + 1
                local n = (info and info.net) or 0
                totalCash = totalCash + n
                if bal > 0 then
                    earnedCash = earnedCash + n * (frm / bal)
                end
            end
        end
    end
    if not soldAny then
        State.Toast("各币种均不足 0.5 万，暂无法现价出金")
        return false, 0, 0
    end
    if soldKinds >= 2 then
        State.Toast(string.format("现价出金全部秒到 +¥%.1f", totalCash))
    end
    return true, totalCash, earnedCash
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
            QQBus.PushNpc(s, "abiao", string.format("「托管 ¥%.1f 到账！急用下次找我秒结。」", p.amount))
        end
    end
end

return Market
