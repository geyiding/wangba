-- ============================================================================
-- AuctionFlip: 拍卖行大宗材料倒爷（囤货等版本更新 + 信息真伪博弈）
--   * 唯一入口：智能手机主屏「拍卖倒爷」App（3x2 纯图格 + 底部折线/买卖操作）
--   * 联动机制：
--       1. 水吧论坛查证过且采纳的「market」版本情报直接给对应材料打上【水吧论坛实锤】标记；
--       2. 技能「盘口嗅觉」降手续费(6%->1%)+提验盘率，「精打细算」扩仓位(30->80)，
--          「江湖防坑眼光」提验盘识伪率，「大老板客源网」触发整仓溢价。
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local AuctionFlip = {}

AuctionFlip.EN_COST = { rumor = 3, buy = 6, sell = 3 }

function AuctionFlip.GetBuyEnergyCost(qty)
    local q = math.max(1, math.floor(tonumber(qty) or 1))
    return 4 + math.ceil(q / 4) * 2
end

AuctionFlip.CATALOG = {
    {
        id = "mat_protect",
        name = "强化保护券",
        short = "保护券",
        gameKey = "gold",
        gameShort = "毒奶粉",
        icon = "Textures/ui_hd/icons/mat_protect.png",
        basePrice = 42, minPrice = 22, maxPrice = 96,
        desc = "高强刚需保底券，团本更新前易暴涨。",
    },
    {
        id = "mat_ticket",
        name = "深渊通行证",
        short = "深渊票",
        gameKey = "gold",
        gameShort = "毒奶粉",
        icon = "Textures/ui_hd/icons/mat_ticket.png",
        basePrice = 18, minPrice = 9, maxPrice = 44,
        desc = "热门大众消耗门票，走量极快适合低吸。",
    },
    {
        id = "mat_keycard",
        name = "航天密钥卡",
        short = "密钥卡",
        gameKey = "raid",
        gameShort = "八宝粥",
        icon = "Textures/ui_hd/icons/mat_keycard.png",
        basePrice = 56, minPrice = 28, maxPrice = 128,
        desc = "摸金高资门票，高爆活动期价格疯涨。",
    },
    {
        id = "mat_chest",
        name = "战令绝版箱",
        short = "绝版箱",
        gameKey = "boost",
        gameShort = "农药",
        icon = "Textures/ui_hd/icons/mat_chest.png",
        basePrice = 34, minPrice = 16, maxPrice = 80,
        desc = "赛季末限返宝箱，一旦复刻立即贬值。",
    },
    {
        id = "mat_banner",
        name = "攻沙聚义令",
        short = "聚义令",
        gameKey = "private",
        gameShort = "一刀999",
        icon = "Textures/ui_hd/icons/mat_banner.png",
        basePrice = 28, minPrice = 14, maxPrice = 68,
        desc = "攻城战刚需扫货，砸盘期果断止损。",
    },
    {
        id = "mat_scroll",
        name = "高阶魔兽诀",
        short = "高兽诀",
        gameKey = "account",
        gameShort = "梦幻",
        icon = "Textures/ui_hd/icons/mat_scroll.png",
        basePrice = 88, minPrice = 46, maxPrice = 195,
        desc = "高价硬通货，单价厚适合整仓吃货。",
    },
}

local CATALOG_MAP = {}
for _, it in ipairs(AuctionFlip.CATALOG) do
    CATALOG_MAP[it.id] = it
end

local RUMOR_UP_TEMPLATES = {
    "拆包流出：下轮恐上调需求，行会低位吸筹。",
    "前线爆料：新版高耗本将开，现货告急！",
}
local RUMOR_DOWN_TEMPLATES = {
    "内部风声：官方拟白送礼盒，大户悄悄出货。",
    "警告消息：新版掉率疑翻倍，谨防更新跳水。",
}

local function makeRumor(s, rng, item)
    local dir = ((rng and rng:Next() or 0.5) < 0.62) and "up" or "down"
    local isTrue = (rng and rng:Next() or 0.5) < 0.68
    local pool = (dir == "up") and RUMOR_UP_TEMPLATES or RUMOR_DOWN_TEMPLATES
    local txt = pool[((rng and rng:Int(1, #pool)) or 1)]
    return {
        itemId = item.id,
        dir = dir,
        isTrue = isTrue,
        verified = false,
        verifyFailed = false,
        verifiedBy = nil,
        text = txt,
    }
end

local function pushHist(hist, p)
    hist = hist or {}
    hist[#hist + 1] = p
    while #hist > 7 do table.remove(hist, 1) end
    return hist
end

function AuctionFlip.Ensure(s, rng)
    if not s or not s.p1 then return nil end
    s.p1.auction = s.p1.auction or {
        lastTickSlot = 0, lastPatchDay = 1, nextPatchDay = 3,
        items = {}, holdings = {}, rumors = {},
        unread = false, profitTotal = 0, profitableTrades = 0, notifiedPatchDay = 0,
    }
    local au = s.p1.auction
    au.items = au.items or {}
    au.holdings = au.holdings or {}
    au.rumors = au.rumors or {}

    local needInit = false
    for _, cfg in ipairs(AuctionFlip.CATALOG) do
        if not au.items[cfg.id] then
            needInit = true
            local p0 = math.floor(cfg.basePrice * (0.88 + (rng and rng:Next() or 0.5) * 0.24) + 0.5)
            au.items[cfg.id] = {
                id = cfg.id,
                price = p0,
                prevPrice = p0,
                history = { p0, p0, p0, p0, p0, p0, p0 },
                trend = "平稳盘整",
            }
        end
    end
    if needInit or (#au.rumors == 0 and next(au.rumors) == nil) then
        local idx1 = rng and rng:Int(1, #AuctionFlip.CATALOG) or 1
        local idx2 = ((idx1 + 2 - 1) % #AuctionFlip.CATALOG) + 1
        local it1 = AuctionFlip.CATALOG[idx1]
        local it2 = AuctionFlip.CATALOG[idx2]
        au.rumors[it1.id] = makeRumor(s, rng, it1)
        au.rumors[it2.id] = makeRumor(s, rng, it2)
    end
    return au
end

function AuctionFlip.GetCapacity(s)
    local au = AuctionFlip.Ensure(s)
    local used = 0
    if au and au.holdings then
        for _, rec in pairs(au.holdings) do
            used = used + ((type(rec) == "table" and rec.qty) or 0)
        end
    end
    return used, Skills.AuctionCapMax(s)
end

function AuctionFlip.GetHolding(s, itemId)
    local au = AuctionFlip.Ensure(s)
    local rec = au and au.holdings and au.holdings[itemId]
    if type(rec) ~= "table" then return 0, 0 end
    return rec.qty or 0, rec.avgCost or 0
end

function AuctionFlip.GetInspectRate(s, itemId)
    local cfg = CATALOG_MAP[itemId]
    local gSk = (cfg and s and s.p1 and s.p1.skill and s.p1.skill[cfg.gameKey]) or 5
    local profBonus = (gSk >= 25) and 0.15 or math.min(0.08, math.max(0, gSk - 5) * 0.004)
    return math.min(0.96, 0.55 + Skills.AuctionInspectBonus(s) + profBonus)
end

function AuctionFlip.ApplyTiebaHint(s, gameKey, dir)
    local au = AuctionFlip.Ensure(s)
    if not au or not gameKey then return 0 end
    local hit = 0
    for _, cfg in ipairs(AuctionFlip.CATALOG) do
        if cfg.gameKey == gameKey then
            au.rumors[cfg.id] = {
                itemId = cfg.id,
                dir = (dir == "down") and "down" or "up",
                isTrue = true,
                verified = true,
                verifyFailed = false,
                verifiedBy = "tieba",
                text = (dir == "down")
                    and "【实锤】多帖印证利空：防踩踏，慎囤货！"
                    or  "【实锤】双源确认：下次版本更新强看涨！",
            }
            hit = hit + 1
        end
    end
    if hit > 0 then
        State.Bump(s)
    end
    return hit
end

function AuctionFlip.HasAlert(s)
    if not s or not s.p1 or not s.p1.auction then return false end
    local au = s.p1.auction
    if au.unread ~= true then return false end
    local usedQty = AuctionFlip.GetCapacity(s)
    return (usedQty or 0) > 0
end

function AuctionFlip.InspectRumor(s, itemId, rng)
    local au = AuctionFlip.Ensure(s, rng)
    local rum = au and au.rumors and au.rumors[itemId]
    if not rum then
        State.Toast("近期无风声，按低吸高抛正常操作")
        return false, "无风声"
    end
    if rum.verified then
        State.Toast("该风声已验盘实锤，无需再花精力")
        return false, "已验盘"
    end
    if ((s.p1.st and s.p1.st.en) or 0) < AuctionFlip.EN_COST.rumor then
        State.Toast("打听版本风声需要 3 点精力")
        return false, "精力不足"
    end
    s.p1.st.en = State.Clamp((s.p1.st.en or 0) - AuctionFlip.EN_COST.rumor)
    local prob = AuctionFlip.GetInspectRate(s, itemId)
    local roll = rng and rng:Next() or 0.45
    rum.verified = true
    if roll <= prob then
        rum.verifyFailed = false
        Audio.Play("wb_click")
        local verdict = rum.isTrue
            and ("真消息：" .. (rum.dir == "up" and "版本确定大幅利好↑" or "确定利空跳水↓"))
            or  ("大户诱盘假消息！实盘反向走" .. (rum.dir == "up" and "低↓" or "高↑"))
        State.Toast("验盘看穿：" .. verdict)
    else
        rum.verifyFailed = true
        Audio.Play("wb_click")
        State.Toast("托单太深没看清（点防坑技能提验盘率）")
    end
    State.Bump(s)
    return true, nil
end

function AuctionFlip.Buy(s, itemId, qty, rng)
    local cfg = CATALOG_MAP[itemId]
    local au = AuctionFlip.Ensure(s, rng)
    if not cfg or not au then return false, "物品不存在" end
    local count = math.max(1, math.floor(tonumber(qty) or 1))
    local used, capMax = AuctionFlip.GetCapacity(s)
    local room = capMax - used
    if room <= 0 then
        State.Toast(string.format("拍卖仓库已满（%d/%d），点「精打细算」可扩容", used, capMax))
        return false, "仓满"
    end
    if count > room then count = room end

    local stItem = au.items[itemId]
    local px = (stItem and stItem.price) or cfg.basePrice
    local cost = px * count
    if (s.cash or 0) < cost then
        local maxAfford = math.floor((s.cash or 0) / math.max(1, px))
        if maxAfford <= 0 then
            State.Toast(string.format("现金不足买 1 份（需 ¥%d）", px))
            return false, "现金不足"
        end
        count = maxAfford
        cost = px * count
    end
    local buyEn = AuctionFlip.GetBuyEnergyCost(count)
    if ((s.p1.st and s.p1.st.en) or 0) < buyEn then
        State.Toast(string.format("扫货 %d 件需 %d 精力，先补状态", count, buyEn))
        return false, "精力不足"
    end
    s.p1.st.en = State.Clamp((s.p1.st.en or 0) - buyEn)

    s.cash = s.cash - cost
    State.RecordExpense(s, cost, "invest")
    local rec = au.holdings[itemId] or { qty = 0, avgCost = 0 }
    local prevTotal = (rec.qty or 0) * (rec.avgCost or 0)
    local newQty = (rec.qty or 0) + count
    rec.qty = newQty
    rec.avgCost = math.floor(((prevTotal + cost) / math.max(1, newQty)) * 10 + 0.5) / 10
    au.holdings[itemId] = rec

    Audio.Play("wb_click")
    State.AddDailyStat(s, "auctionTrades", 1)
    State.Float(string.format("吃货 %s ×%d", cfg.short, count), "cyan")
    State.Toast(string.format("¥%d 扫货【%s】×%d（单价 ¥%d，持仓 %d）", cost, cfg.name, count, px, newQty))
    State.Bump(s)
    return true, count
end

function AuctionFlip.Sell(s, itemId, qtyMode, rng)
    local cfg = CATALOG_MAP[itemId]
    local au = AuctionFlip.Ensure(s, rng)
    if not cfg or not au then return false, "物品不存在" end
    local rec = au.holdings[itemId]
    local held = (rec and rec.qty) or 0
    if held <= 0 then
        State.Toast("仓库里没有【" .. cfg.name .. "】可抛")
        return false, "无持仓"
    end
    local sellEn = (AuctionFlip.EN_COST and AuctionFlip.EN_COST.sell) or 2
    if ((s.p1 and s.p1.st and s.p1.st.en) or 0) < sellEn then
        State.Toast(string.format("拍卖出货需 %d 精力，先补状态", sellEn))
        return false, "精力不足"
    end

    local sellQty
    if qtyMode == "all" then
        sellQty = held
    elseif qtyMode == "half" then
        sellQty = math.max(1, math.floor(held * 0.5 + 0.5))
    else
        sellQty = math.min(held, math.max(1, math.floor(tonumber(qtyMode) or 1)))
    end

    local stItem = au.items[itemId]
    local px = (stItem and stItem.price) or cfg.basePrice
    local gross = px * sellQty
    local taxRate = Skills.AuctionTaxRate(s)
    local tax = math.floor(gross * taxRate + 0.5)

    -- 数量较大时（>=5件）受「大老板客源网」触发整仓扫货溢价
    local whaleBonus = 0
    if sellQty >= 5 then
        local wProb = math.min(0.40, 0.05 + Skills.AuctionWhaleBonus(s) + (State.GetFame(s) or 8) * 0.0015)
        if (rng and rng:Next() or 0.9) < wProb then
            whaleBonus = math.max(6, math.floor(gross * 0.10 + 0.5))
        end
    end

    local netCash = math.max(1, gross - tax + whaleBonus)
    local costBasis = math.floor(((rec.avgCost or px) * sellQty) + 0.5)
    local profit = netCash - costBasis

    rec.qty = held - sellQty
    if rec.qty <= 0 then
        au.holdings[itemId] = nil
    end

    State.AddDailyStat(s, "auctionTrades", 1)
    s.cash = (s.cash or 0) + netCash
    au.profitTotal = (au.profitTotal or 0) + profit
    if profit > 0 then
        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + profit
        au.profitableTrades = (au.profitableTrades or 0) + 1
        Skills.AddStat(s, "auctionWins", 1)
        Skills.AddStat(s, "auctionProfit", profit)
        State.RecordIncome(s, profit, "auction", string.format("拍卖净赚+¥%d", profit))
    end

    if whaleBonus > 0 then
        Audio.Play("wb_bigdrop")
        State.Float("行会吃货 +¥" .. netCash, "gold")
        State.Toast(string.format("大行会溢价+¥%d扫走【%s】×%d！实收 ¥%d（净%s¥%d）",
            whaleBonus, cfg.short, sellQty, netCash, profit >= 0 and "+" or "-", math.abs(profit)))
    elseif profit >= 0 then
        Audio.Play("wb_cash")
        State.Float(string.format("出货 +¥%d(净+%d)", netCash, profit), "gold")
        State.Toast(string.format("抛售【%s】×%d 得 ¥%d（扣税%d%% ¥%d · 净赚 ¥%d）",
            cfg.short, sellQty, netCash, math.floor(taxRate * 100 + 0.5), tax, profit))
    else
        Audio.Play("wb_click")
        State.Float(string.format("割肉 +¥%d(-%d)", netCash, -profit), "amber")
        State.Toast(string.format("止损抛售【%s】×%d 回款 ¥%d（净亏 ¥%d）", cfg.short, sellQty, netCash, -profit))
    end
    if s.p1 and s.p1.st then
        s.p1.st.en = State.Clamp((s.p1.st.en or 0) - AuctionFlip.EN_COST.sell)
    end
    State.AddLog(s, string.format("拍卖出货【%s】×%d 实收¥%d（净%s¥%d）", cfg.short, sellQty, netCash, profit >= 0 and "+" or "-", math.abs(profit)))
    State.Bump(s)
    return true, profit
end

function AuctionFlip.TickSlot(s, rng)
    local au = AuctionFlip.Ensure(s, rng)
    if not au then return false end
    local day = s.day or 1
    local slot = (day * 4) + math.floor(((s.minute or 0) % 1440) / 360)
    if au.lastTickSlot == slot then return false end
    au.lastTickSlot = slot

    local isPatchDay = (day >= (au.nextPatchDay or 3)) and (((s.minute or 0) % 1440) < 10 * 60) and ((au.lastPatchDay or 0) < day)
    local bigHeadline = nil

    for _, cfg in ipairs(AuctionFlip.CATALOG) do
        local stItem = au.items[cfg.id]
        local rum = au.rumors[cfg.id]
        local oldP = stItem.price or cfg.basePrice
        local newP

        if isPatchDay and rum then
            local actualUp = rum.isTrue and (rum.dir == "up") or ((not rum.isTrue) and (rum.dir == "down"))
            if actualUp then
                local mul = 1.32 + (rng and rng:Next() or 0.5) * 0.26
                newP = math.floor(oldP * mul + 0.5)
                stItem.trend = "版本暴涨↑↑"
                bigHeadline = string.format("%s 暴涨 +%d%%（¥%d）", cfg.short, math.floor((mul - 1) * 100), newP)
            else
                local mul = 0.62 + (rng and rng:Next() or 0.5) * 0.14
                newP = math.floor(oldP * mul + 0.5)
                stItem.trend = "利空跳水↓↓"
                if not bigHeadline then
                    bigHeadline = string.format("%s 跳水 -%d%%（¥%d）", cfg.short, math.floor((1 - mul) * 100), newP)
                end
            end
            au.rumors[cfg.id] = nil
        else
            -- 均值回归小波段：偏离基准太多时回拉，正常区间 ±14% 波动
            local ratio = oldP / cfg.basePrice
            local drift = (ratio > 1.35) and -0.06 or ((ratio < 0.78) and 0.06 or 0)
            local step = drift + (((rng and rng:Next() or 0.5) - 0.5) * 0.24)
            newP = math.floor(oldP * (1 + step) + 0.5)
            local pct = (newP - oldP) / math.max(1, oldP)
            stItem.trend = (pct >= 0.06 and "买盘走高↑") or ((pct <= -0.06 and "抛压走低↓") or "横盘震荡")
        end

        newP = math.max(cfg.minPrice, math.min(cfg.maxPrice, newP))
        stItem.prevPrice = oldP
        stItem.price = newP
        stItem.history = pushHist(stItem.history, newP)
    end

    if isPatchDay then
        au.lastPatchDay = day
        au.nextPatchDay = day + ((rng and rng:Int(2, 3)) or 2)
        -- 刷出下一轮 2 条新风声
        local i1 = rng and rng:Int(1, #AuctionFlip.CATALOG) or 1
        local i2 = ((i1 + 2 - 1) % #AuctionFlip.CATALOG) + 1
        local c1, c2 = AuctionFlip.CATALOG[i1], AuctionFlip.CATALOG[i2]
        au.rumors[c1.id] = makeRumor(s, rng, c1)
        au.rumors[c2.id] = makeRumor(s, rng, c2)
        local usedQty = AuctionFlip.GetCapacity(s)
        if (usedQty or 0) > 0 then
            au.unread = true
        end
    elseif next(au.rumors) == nil then
        local i1 = rng and rng:Int(1, #AuctionFlip.CATALOG) or 1
        local c1 = AuctionFlip.CATALOG[i1]
        au.rumors[c1.id] = makeRumor(s, rng, c1)
    end

    State.Bump(s)
    return isPatchDay, bigHeadline
end

return AuctionFlip
