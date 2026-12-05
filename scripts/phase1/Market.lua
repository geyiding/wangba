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

    if m.live and m.live.series then
        m.live.day = s.day or 1
        m.live.pnlDay = 0
        m.live.tradesDay = 0
        for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
            local meta = Market.GetMeta(k)
            local lo = meta.rateMin or 0.48
            local hi = meta.rateMax or 2.85
            local sr = m.live.series[k]
            local nextP = m.prices[k] or meta.baseRate or 1.25
            if sr then
                local lastC = sr.candles and sr.candles[#sr.candles]
                local openP = (lastC and lastC.c) or nextP
                sr.open = nextP
                sr.high = math.max(sr.high or nextP, nextP)
                sr.low = math.min(sr.low or nextP, nextP)
                sr.candles = sr.candles or {}
                table.insert(sr.candles, {
                    o = openP,
                    c = nextP,
                    h = math.min(hi, math.max(openP, nextP)),
                    l = math.max(lo, math.min(openP, nextP)),
                    v = 24,
                })
                while #sr.candles > 28 do
                    table.remove(sr.candles, 1)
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

-- ---------------------------------------------------------------------------
-- 实时跳价盯盘（简易游戏币股市：OHLC 实时K线 / 盘口快讯 / T+0 买卖）
-- ---------------------------------------------------------------------------
local LIVE_TICK_INTERVAL = 1.6
local MAX_LIVE_CANDLES = 28

local LIVE_BETA = {
    gold = 0.048,
    raid = 0.068,
    private = 0.088,
}

local CATALYST_POOL = {
    { cur = "gold",    dir = "up",   mom = 0.80,  ticks = 5, text = "【急拉】大户扫货无色币，买盘涌入↑" },
    { cur = "gold",    dir = "up",   mom = 0.68,  ticks = 4, text = "【缺货】工作室断货，散户抢筹无色币↑" },
    { cur = "gold",    dir = "up",   mom = 0.90,  ticks = 6, text = "【传闻】合区在即，无色币持续翻红↑" },
    { cur = "gold",    dir = "down", mom = -0.78, ticks = 5, text = "【急跌】大工作室集中出货砸盘无色↓" },
    { cur = "gold",    dir = "down", mom = -0.66, ticks = 4, text = "【获利盘】无色高位回调，资金兑现↓" },
    { cur = "gold",    dir = "down", mom = -0.85, ticks = 5, text = "【利空】风控传闻发酵，无色短线抛压↓" },

    { cur = "raid",    dir = "up",   mom = 0.88,  ticks = 5, text = "【利好】团本开荒潮，摸金币紧俏拉升↑" },
    { cur = "raid",    dir = "up",   mom = 0.74,  ticks = 5, text = "【抄底】摸金币回踩支撑，买盘托底↑" },
    { cur = "raid",    dir = "up",   mom = 0.94,  ticks = 6, text = "【爆量】高玩连开大红，摸金币大涨↑" },
    { cur = "raid",    dir = "down", mom = -0.82, ticks = 5, text = "【砸盘】摸金币大单集中抛售跳水↓" },
    { cur = "raid",    dir = "down", mom = -0.70, ticks = 4, text = "【插针】摸金币大单撤单，短线回踩↓" },
    { cur = "raid",    dir = "down", mom = -0.88, ticks = 5, text = "【见顶】摸金币高位放量滞涨派发↓" },

    { cur = "private", dir = "up",   mom = 0.95,  ticks = 6, text = "【爆量】大佬冲榜狂收元宝，直线拉升↑" },
    { cur = "private", dir = "up",   mom = 0.78,  ticks = 4, text = "【扫盘】攻城战临近，元宝买盘激增↑" },
    { cur = "private", dir = "up",   mom = 0.86,  ticks = 5, text = "【反转】元宝超跌反弹，低位抢筹↑" },
    { cur = "private", dir = "down", mom = -0.92, ticks = 5, text = "【跳水】大老板清仓元宝，盘口急跌↓" },
    { cur = "private", dir = "down", mom = -0.74, ticks = 4, text = "【阴跌】新区开服分流，元宝买盘转冷↓" },
    { cur = "private", dir = "down", mom = -0.84, ticks = 5, text = "【出货】元宝主力连夜派发，短线承压↓" },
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
    local beta = LIVE_BETA[curKey] or 0.055
    local endP = clampPrice(curKey, currentPrice or meta.baseRate or 1.25)

    local count = 24
    local offsets = {
        -0.06, -0.02, 0.04, 0.01, -0.05, -0.08, -0.03, 0.02,
        0.07, 0.05, -0.01, -0.04, 0.03, 0.08, 0.06, 0.02,
        -0.03, -0.06, -0.02, 0.04, 0.07, 0.03, -0.01, 0.00,
    }
    local phaseShift = (curKey == "raid" and 5) or (curKey == "private" and 11) or 0
    local closes = {}
    local scale = beta * 2.1
    for i = 1, count do
        if i == count then
            closes[i] = endP
        else
            local idx = ((i + phaseShift - 1) % #offsets) + 1
            closes[i] = clampPrice(curKey, endP + offsets[idx] * scale * 14)
        end
    end

    local candles = {}
    local hiMax, loMin = endP, endP
    for i = 1, count do
        local o = (i == 1) and closes[1] or closes[i - 1]
        local c = closes[i]
        local wick = round2(beta * (0.25 + ((i * 7 + phaseShift) % 5) * 0.12))
        local h = clampPrice(curKey, math.max(o, c) + wick)
        local l = clampPrice(curKey, math.min(o, c) - wick * 0.85)
        if h > hiMax then hiMax = h end
        if l < loMin then loMin = l end
        local bodyPct = math.abs(c - o) / math.max(0.1, o)
        local vol = math.floor(14 + bodyPct * 420 + ((i * 13 + phaseShift) % 9) * 2)
        candles[i] = { o = o, h = h, l = l, c = c, v = vol }
    end

    return {
        open = closes[1],
        high = hiMax,
        low = loMin,
        mom = 0,
        momTicks = 0,
        candles = candles,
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
            nextNewsIn = 3,
            lastNewsIdx = 0,
            _seed = (s.day or 1) * 9173 + 421,
            news = {
                text = "盘口开盘，三币实时撮合",
                curKey = "gold",
                dir = "flat",
                seq = 1,
            },
            series = {},
        }
    end
    local live = m.live
    live.series = live.series or {}
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        if not live.series[k] or not live.series[k].candles or #live.series[k].candles == 0 then
            live.series[k] = seedSeries(k, m.prices[k])
        end
    end
    if not live.news then
        live.news = { text = "盘口开盘，三币实时撮合", curKey = "gold", dir = "flat", seq = 1 }
    end
    return live, m
end

function Market.GetSpotFeeRate(s)
    return math.max(0.005, 0.015 - Skills.GetLevel(s, "market_sense") * 0.002)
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
    return {
        speedMul = (live and live.speedMul) or 1,
        pnlDay = (live and live.pnlDay) or 0,
        tradesDay = (live and live.tradesDay) or 0,
        feeRate = Market.GetSpotFeeRate(s),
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

function Market.TickLive(s, dt, rng)
    local live, m = ensureLive(s)
    if not live or not m then return false, nil end

    local clampedDt = math.min(math.max(dt or 0, 0), 0.1)
    local mult = (live.speedMul == 2) and 1.88 or 1.0
    live.tickAcc = (live.tickAcc or 0) + clampedDt * mult
    if live.tickAcc < LIVE_TICK_INTERVAL then
        return false, nil
    end
    live.tickAcc = math.min(LIVE_TICK_INTERVAL * 0.9, live.tickAcc - LIVE_TICK_INTERVAL)

    local rand = makeLiveRandFn(live, rng)
    local spawnedNews = nil

    live.nextNewsIn = (live.nextNewsIn or 3) - 1
    if live.nextNewsIn <= 0 and #CATALYST_POOL > 0 then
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
            targetSr.mom = item.mom
            targetSr.momTicks = item.ticks
        end
        live.nextNewsIn = 5 + math.floor(rand() * 4)
    end

    local cycleMul = (s.day and Clock.GetCycle(s.day).goldMul) or 1.0
    for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
        local meta = Market.GetMeta(k)
        local baseRate = meta.baseRate or 1.25
        local mean = baseRate * cycleMul
        local lo = meta.rateMin or 0.48
        local hi = meta.rateMax or 2.85
        local beta = LIVE_BETA[k] or 0.055
        local sr = live.series[k]
        local prevP = m.prices[k] or baseRate

        local pull = (mean - prevP) * 0.045
        if prevP <= lo + 0.14 then
            pull = pull + beta * 0.65
        elseif prevP >= hi - 0.20 then
            pull = pull - beta * 0.65
        end

        local momDrift = 0
        if (sr.momTicks or 0) > 0 then
            momDrift = (sr.mom or 0) * beta * 0.85
            sr.mom = (sr.mom or 0) * 0.80
            sr.momTicks = sr.momTicks - 1
        elseif rand() < 0.10 then
            sr.mom = (rand() < 0.52) and (0.45 + rand() * 0.35) or (-(0.45 + rand() * 0.35))
            sr.momTicks = 2 + math.floor(rand() * 2)
        end

        local noise = (rand() - 0.5) * beta * 2.15
        local nextP = clampPrice(k, prevP + pull + momDrift + noise)
        local wickUp = beta * (0.12 + rand() * 0.55)
        local wickDn = beta * (0.12 + rand() * 0.55)
        local highP = clampPrice(k, math.max(prevP, nextP) + wickUp)
        local lowP = clampPrice(k, math.min(prevP, nextP) - wickDn)
        local moveRatio = math.abs(nextP - prevP) / math.max(0.1, prevP)
        local vol = math.floor(12 + moveRatio * 680 + math.abs(sr.mom or 0) * 18 + rand() * 14)

        table.insert(sr.candles, { o = prevP, h = highP, l = lowP, c = nextP, v = vol })
        while #sr.candles > MAX_LIVE_CANDLES do
            table.remove(sr.candles, 1)
        end

        local winHi, winLo = nextP, nextP
        for _, c in ipairs(sr.candles) do
            if c.h > winHi then winHi = c.h end
            if c.l < winLo then winLo = c.l end
        end
        sr.high = winHi
        sr.low = winLo

        m.prices[k] = nextP
        local delta = nextP - prevP
        if delta >= beta * 0.85 or nextP >= baseRate * 1.28 then
            m.trends[k] = "暴涨↑↑"
        elseif delta > 0.005 then
            m.trends[k] = "拉升↑"
        elseif delta <= -beta * 0.85 or nextP <= baseRate * 0.74 then
            m.trends[k] = "跳水↓↓"
        elseif delta < -0.005 then
            m.trends[k] = "回落↓"
        else
            m.trends[k] = "震荡"
        end
    end

    m.goldPrice = m.prices.gold
    m.trendLabel = m.trends.gold
    return true, spawnedNews
end

function Market.SpotBuy(s, curKey, wanAmount)
    if not s or not s.p1 then return false end
    local live = ensureLive(s)
    local k = (Games.CURRENCY_META and Games.CURRENCY_META[curKey]) and curKey or "gold"
    local wan = math.floor((tonumber(wanAmount) or 0) * 10 + 0.5) / 10
    if wan < 0.5 then
        State.Toast("至少买入 0.5 万游戏币")
        return false
    end
    local price = Market.GetPrice(s, k)
    local feeRate = Market.GetSpotFeeRate(s)
    local unitCost = price * (1 + feeRate * 0.5)
    local cost = math.max(0.5, math.ceil(wan * unitCost * 10) / 10)
    if (s.cash or 0) + 1e-6 < cost then
        State.Toast(string.format("买入需现金 ¥%.1f", cost))
        return false
    end

    local prevWan = Market.GetWallet(s, k)
    local prevAvg = Market.GetAvgCost(s, k)
    local oldCostSum = (prevAvg > 0 and prevWan > 0) and (prevWan * prevAvg) or (prevWan * price)
    local newTotalWan = prevWan + wan
    s.market.avgCost[k] = (oldCostSum + cost) / math.max(0.1, newTotalWan)

    s.cash = math.max(0, (s.cash or 0) - cost)
    State.RecordExpense(s, cost, "invest")
    Market.AddCurrency(s, k, wan)
    if live then live.tradesDay = (live.tradesDay or 0) + 1 end
    Audio.Play("wb_cash")
    State.Float(string.format("买入 +%.1f万", wan), "cyan")
    State.Toast(string.format("¥%.2f买入%.1f万%s(-¥%.1f)", price, wan, Market.GetCurrencyName(k), cost))
    State.Bump(s)
    return true, {
        curKey = k,
        wan = wan,
        price = price,
        cost = cost,
        avgCost = s.market.avgCost[k],
    }
end

function Market.SpotSell(s, curKey, wanAmount)
    if not s or not s.p1 then return false end
    local live = ensureLive(s)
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
        State.Toast("至少卖出 0.5 万")
        return false
    end

    local price = Market.GetPrice(s, k)
    local feeRate = Market.GetSpotFeeRate(s)
    local net = math.floor(wan * price * (1 - feeRate) * 10) / 10
    local avg = Market.GetAvgCost(s, k)
    local hadAvg = (avg > 0)
    local pnl = hadAvg and (math.floor((net - wan * avg) * 10 + 0.5) / 10) or 0
    local pnlPct = (hadAvg and avg > 0) and (((price * (1 - feeRate)) - avg) / avg * 100) or 0

    local w = s.p1.wallets
    w[k] = math.max(0, (w[k] or 0) - wan)
    if w[k] < 0.05 then
        w[k] = 0
        if s.market and s.market.avgCost then
            s.market.avgCost[k] = 0
        end
    end
    s.p1.gold = (w.gold or 0) + (w.raid or 0) + (w.private or 0)
    s.p1.lifetimeGoldSold = (s.p1.lifetimeGoldSold or 0) + wan

    s.cash = (s.cash or 0) + net
    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + net
    State.RecordIncome(s, net, "sell")
    if live then
        if hadAvg then
            live.pnlDay = math.floor(((live.pnlDay or 0) + pnl) * 10 + 0.5) / 10
        end
        live.tradesDay = (live.tradesDay or 0) + 1
    end

    if pnl >= 0 then
        Audio.Play("wb_cash")
        local fTxt = hadAvg and string.format("+¥%.1f(盈%.1f)", net, pnl) or string.format("+¥%.1f", net)
        State.Float(fTxt, "amber")
    else
        Audio.Play("wb_click")
        State.Float(string.format("+¥%.1f(损%.1f)", net, math.abs(pnl)), "red")
    end
    State.Toast(string.format("现价¥%.2f卖出%.1f万%s +¥%.1f", price, wan, Market.GetCurrencyName(k), net))
    State.Bump(s)
    return true, {
        curKey = k,
        wan = wan,
        price = price,
        net = net,
        pnl = pnl,
        pnlPct = pnlPct,
        hadAvg = hadAvg,
    }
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
