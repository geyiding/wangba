-- ============================================================================
-- CornerAds: 右下角高价值激励广告弹窗调度与结算（全局 300 秒最小间隔）
--   1. 全游戏双倍爆金通道（6 游戏小时产出×2 · 大红爆率×2，睡觉暂停不浪费）
--   2. 神豪急收 · 仓库 1.5× 溢价秒出金（省心翻倍变现）
--   3. 极速网吧周年空投（动态现金 + 网费卡，累计 5 次保底送 1% 干股，封顶 5%）
-- ============================================================================
local State = require("core/State")
local Market = require("phase1/Market")
local Audio = require("core/AudioService")

local CornerAds = {}

CornerAds.AD_COOLDOWN_SEC = 300.0
CornerAds.FIRST_GRACE_SEC = 45.0
CornerAds.DOUBLE_YIELD_MINUTES = 360
CornerAds.PREMIUM_SELL_MIN_NET = 120
CornerAds.PREMIUM_SELL_MUL = 1.5
CornerAds.AIRDROP_PITY_TARGET = 5
CornerAds.AIRDROP_SHARE_MAX = 5

local function markDirty(s)
    local ok, ss = pcall(require, "core/SaveService")
    if ok and ss and ss.MarkDirty then
        ss.MarkDirty(s)
    end
end

function CornerAds.GetYieldMul(s)
    local ab = s and s.p1 and s.p1.adBuffs
    if ab and (ab.doubleYieldMins or 0) > 0 then
        return 2.0
    end
    return 1.0
end

function CornerAds.GetDropRateMul(s)
    local ab = s and s.p1 and s.p1.adBuffs
    if ab and (ab.doubleYieldMins or 0) > 0 then
        return 2.0
    end
    return 1.0
end

function CornerAds.GetDoubleRemainHours(s)
    local ab = s and s.p1 and s.p1.adBuffs
    local mins = (ab and ab.doubleYieldMins) or 0
    if mins <= 0 then return 0 end
    return math.floor((mins / 60.0) * 10 + 0.5) / 10
end

function CornerAds.SyncDayCounters(s)
    local ab = State.EnsureAdBuffs(s)
    if not ab then return nil end
    local dNow = math.max(1, math.floor(tonumber(s and s.day) or 1))
    if (ab.cornerAdDay or 0) ~= dNow then
        ab.cornerAdDay = dNow
        ab.doubleYieldClaimsToday = 0
        ab.premiumSellClaimsToday = 0
        ab.airdropClaimsToday = 0
    end
    return ab
end

function CornerAds.SyncP2DayCounters(s)
    local ab2 = State.EnsureP2AdBuffs(s)
    if not ab2 then return nil end
    local dNow = math.max(1, math.floor(tonumber(s and s.day) or 1))
    if (ab2.adDay or 0) ~= dNow then
        ab2.adDay = dNow
        ab2.influencerClaimsToday = 0
        ab2.rivalCounterClaimsToday = 0
        ab2.hwBoxClaimsToday = 0
    end
    return ab2
end

function CornerAds.IsP2InfluencerActive(s)
    local ab2 = s and s.p2 and s.p2.adBuffs
    return (ab2 and ab2.influencerActive == true) or false
end

function CornerAds.NotifyAdPopupShown()
    State.runtime.cornerAdCooldown = math.max(
        tonumber(State.runtime.cornerAdCooldown) or 0,
        CornerAds.AD_COOLDOWN_SEC
    )
end

function CornerAds.NotifyAdPopupClosed()
    State.runtime.cornerAdCooldown = math.max(
        tonumber(State.runtime.cornerAdCooldown) or 0,
        CornerAds.AD_COOLDOWN_SEC
    )
end

function CornerAds.PreviewAirdrop(s)
    local p1 = s and s.p1 or {}
    local ab = State.EnsureAdBuffs(s) or {}
    local ch = math.max(1, math.floor(tonumber(s and s.chapter) or 1))
    local day = math.max(1, math.floor(tonumber(s and s.day) or 1))
    local refInc = math.max(
        120,
        (p1.lastDailySummary and tonumber(p1.lastDailySummary.income)) or 0,
        (p1.dailyLedger and tonumber(p1.dailyLedger.income)) or 0,
        ch * 180 + day * 25
    )
    local cashAmt = math.max(80, math.min(6000, math.floor((refInc * 0.65) / 10 + 0.5) * 10))
    local cardAmt = math.max(40, math.min(150, 40 + math.floor((ch - 1) * 20 + (day - 1) * 3)))
    local pity = ab.airdropPity or 0
    local sharesWon = ab.airdropSharesWon or 0
    local sharesFull = (s and s.pandian and (s.pandian.sharePct or 0) >= 100)
        or (sharesWon >= CornerAds.AIRDROP_SHARE_MAX)
    local nextHitsShare = (not sharesFull) and ((pity + 1) >= CornerAds.AIRDROP_PITY_TARGET)
    return {
        cash = cashAmt,
        card = cardAmt,
        pity = pity,
        target = CornerAds.AIRDROP_PITY_TARGET,
        sharesWon = sharesWon,
        sharesFull = sharesFull,
        nextHitsShare = nextHitsShare,
    }
end

function CornerAds.BuildOffer(s, offerKey)
    if offerKey == "warehouse_15x" then
        local spotNet, _, earnedNet = Market.CalcSpotSellAll(s)
        local baseRmb = math.max(1, math.floor((earnedNet or spotNet) + 0.5))
        local extraRmb = math.max(10, math.floor(baseRmb * 0.5 + 0.5))
        local totalRmb = math.floor(spotNet + extraRmb + 0.5)
        return {
            placementKey = "warehouse_15x",
            dedupeKey = "corner_ad_warehouse_15x",
            quoteBase = baseRmb,
            tag = "神豪急收 · 1.5倍出金",
            icon = "Textures/ui_hd/pc/pc_coin_pile.png",
            title = string.format("神豪1.5倍收金（多赚¥%d）", extraRmb),
            sub = string.format("手打货额外+¥%d，全仓现结¥%d", extraRmb, totalRmb),
            detailDesc = string.format("手打库存1.5倍（溢价+¥%d · 共到账¥%d）", extraRmb, totalRmb),
            openLabel = "查看详情",
            closeLabel = "暂不出",
        }
    elseif offerKey == "double_yield" then
        return {
            placementKey = "double_yield",
            dedupeKey = "corner_ad_double_yield",
            tag = "网吧福利 · 双倍爆金",
            icon = "Textures/ui_hd/alerts/alert_flash_deal.jpg",
            title = "全游戏双倍爆金通道",
            sub = "6游戏小时全产出×2，大红爆率翻倍",
            detailDesc = "全游戏产出与爆率×2 · 持续6h（休眠暂停）",
            openLabel = "查看详情",
            closeLabel = "暂不领",
        }
    elseif offerKey == "cafe_airdrop" then
        local prev = CornerAds.PreviewAirdrop(s)
        local shareFlag = prev.nextHitsShare
        return {
            placementKey = "cafe_airdrop",
            dedupeKey = "corner_ad_airdrop",
            tag = shareFlag and "周年空投 · 本次必送干股" or "极速网吧 · 幸运空投",
            icon = shareFlag and "Textures/ui_hd/daily/icon_share_cert.png" or "Textures/ui_hd/daily/icon_lucky_ticket.png",
            title = shareFlag and "周年空投：必送1%网吧干股" or string.format("周年空投：领¥%d+网费", prev.cash),
            sub = shareFlag
                and string.format("另赠¥%d+网费¥%d，点看详情", prev.cash, prev.card)
                or string.format("另送网费¥%d · 干股进度 %d/5", prev.card, prev.pity),
            detailDesc = shareFlag
                and string.format("必送1%%干股 + ¥%d现金 + ¥%d网费", prev.cash, prev.card)
                or string.format("现金+¥%d 网费+¥%d · 干股%d/5", prev.cash, prev.card, prev.pity),
            openLabel = "查看详情",
            closeLabel = "下次领",
        }
    end
    return nil
end

function CornerAds.PickEligibleOffer(s)
    local ab = CornerAds.SyncDayCounters(s)
    if not s or not s.p1 or not ab then return nil end
    local p1 = s.p1
    local lastKey = ab.lastCornerAdKey or ""

    local _, _, earnedSpotNet = Market.CalcSpotSellAll(s)
    local canSell = (ab.premiumSellClaimsToday or 0) < 2
        and (earnedSpotNet or 0) >= CornerAds.PREMIUM_SELL_MIN_NET
    local canDouble = (ab.doubleYieldClaimsToday or 0) < 3
        and (ab.doubleYieldMins or 0) <= 0
        and p1.pcOnline == true
        and (#(p1.windows or {}) > 0 or p1.activity ~= nil)
    local canAirdrop = (ab.airdropClaimsToday or 0) < 3

    local cands = {}
    if canSell then cands[#cands + 1] = "warehouse_15x" end
    if canDouble then cands[#cands + 1] = "double_yield" end
    if canAirdrop then cands[#cands + 1] = "cafe_airdrop" end
    if #cands == 0 then return nil end

    local picked = cands[1]
    if #cands >= 2 and picked == lastKey then
        picked = cands[2]
    end
    return CornerAds.BuildOffer(s, picked)
end

function CornerAds.BuildP2Offer(s, offerKey)
    if not s or not s.p2 then return nil end
    if offerKey == "p2_influencer" then
        return {
            placementKey = "p2_influencer",
            dedupeKey = "corner_ad_p2_influencer",
            tag = "热搜探店 · 免费引流",
            icon = "Textures/ui_hd/icons/notice.png",
            title = "百万主播申请来店直播",
            sub = "今日客流×1.75 · 水吧×1.5 · 口碑+0.15★",
            detailDesc = "今日客流×1.75 · 水吧营收×1.5 · 口碑+0.15★",
            openLabel = "查看详情",
            closeLabel = "暂不接",
        }
    elseif offerKey == "p2_rival_counter" then
        local c = s.p2.competitor or {}
        local pw = (c.priceWarDays or 0) > 0
        local ra = (c.reviewAttackDays or 0) > 0
        local kindTxt = (pw and ra) and "价格战与差评" or (pw and "1元价格战" or "水军差评")
        return {
            placementKey = "p2_rival_counter",
            dedupeKey = "corner_ad_p2_rival_counter",
            tag = "商战急援 · 免费反制",
            icon = "Textures/ui_hd/icons/game_moba.png",
            title = "KOL助阵一键反打星耀馆",
            sub = string.format("清零%s · 威胁-15 · 击退+1", kindTxt),
            detailDesc = string.format("立即清零%s · 威胁-15 · 击退+1 · 口碑+0.06★", kindTxt),
            openLabel = "查看详情",
            closeLabel = "自己打",
        }
    elseif offerKey == "p2_hw_box" then
        local upgs = s.p2.upgrades or {}
        local hasUpg = (upgs.pc or 1) < 4 or (upgs.monitor or 1) < 3 or (upgs.periph or 1) < 3
        return {
            placementKey = "p2_hw_box",
            dedupeKey = "corner_ad_p2_hw_box",
            tag = "渠道清仓 · 免费送货",
            icon = "Textures/ui_hd/gear/gear_box_gpu.png",
            title = "批发商送一箱高阶显卡整批",
            sub = hasUpg and "价值¥4500 · 有机会直升主机/显示器" or "价值¥4500 · 验货后可高价折现",
            detailDesc = "免¥4500开高阶显卡整批（可直装升级或折现¥3350-¥6100）",
            openLabel = "查看详情",
            closeLabel = "暂不要",
        }
    end
    return nil
end

function CornerAds.PickEligibleP2Offer(s)
    local ab2 = CornerAds.SyncP2DayCounters(s)
    if not s or not s.p2 or not ab2 then return nil end
    local p2 = s.p2
    local c = p2.competitor or {}
    local lastKey = ab2.lastP2AdKey or ""

    local canRival = (not c.acquired)
        and ((c.priceWarDays or 0) > 0 or (c.reviewAttackDays or 0) > 0)
        and (ab2.rivalCounterClaimsToday or 0) < 2
    local canInfluencer = (not ab2.influencerActive)
        and (ab2.influencerClaimsToday or 0) < 2
    local canHwBox = (p2.pendingBox == nil)
        and (ab2.hwBoxClaimsToday or 0) < 2

    local cands = {}
    if canRival then cands[#cands + 1] = "p2_rival_counter" end
    if canInfluencer then cands[#cands + 1] = "p2_influencer" end
    if canHwBox then cands[#cands + 1] = "p2_hw_box" end
    if #cands == 0 then return nil end

    local picked = cands[1]
    if picked ~= "p2_rival_counter" and #cands >= 2 and picked == lastKey then
        picked = cands[2]
    end
    return CornerAds.BuildP2Offer(s, picked)
end

function CornerAds.Update(s, dt, rng, isBlocked)
    if not s then return false end
    local isP1 = (s.phase == 1 and s.p1 ~= nil)
    local isP2 = (s.phase == 2 and s.p2 ~= nil)
    if not isP1 and not isP2 then return false end

    if isP1 then
        local p1 = s.p1
        if (s.tutorialStep or 0) > 0 or not p1.hasEverBooted then return false end
        if p1.sleeping or p1.mustRest or (p1.strongDaysLeft or 0) > 0 then return false end
    else
        local stage = s.p2.stage or "prep"
        if stage ~= "running" and stage ~= "prep" then return false end
    end

    if isBlocked then
        return false
    end
    local cd = tonumber(State.runtime.cornerAdCooldown)
    if cd == nil then cd = CornerAds.FIRST_GRACE_SEC end
    local cdt = math.min(math.max(dt or 0, 0), 0.1)
    cd = cd - cdt
    if cd <= 1e-6 then cd = 0 end
    State.runtime.cornerAdCooldown = cd
    if cd > 0 or State.runtime.pendingCornerAd then
        return false
    end

    local offer = isP1 and CornerAds.PickEligibleOffer(s) or CornerAds.PickEligibleP2Offer(s)
    if not offer then
        State.runtime.cornerAdCooldown = 30.0
        return false
    end

    if isP1 then
        local ab = State.EnsureAdBuffs(s)
        if ab then ab.lastCornerAdKey = offer.placementKey end
    else
        local ab2 = State.EnsureP2AdBuffs(s)
        if ab2 then ab2.lastP2AdKey = offer.placementKey end
    end
    State.runtime.pendingCornerAd = offer
    State.runtime.cornerAdCooldown = CornerAds.AD_COOLDOWN_SEC
    return true
end

function CornerAds.ActivateDoubleYield(s)
    if not s or not s.p1 then return false end
    local ab = CornerAds.SyncDayCounters(s)
    if not ab then return false end
    ab.doubleYieldMins = CornerAds.DOUBLE_YIELD_MINUTES
    ab.doubleYieldClaimsToday = (ab.doubleYieldClaimsToday or 0) + 1
    markDirty(s)
    State.Bump(s)
    Audio.Play("wb_upgrade")
    State.Float("全游戏 2× 爆金(6h)", "amber")
    State.Toast("全游戏双倍爆金已开启（持续6游戏小时）")
    State.AddLog(s, "开启全游戏双倍爆金通道（6游戏小时）")
    return true
end

function CornerAds.ClaimPremiumSell(s, fallbackBase)
    if not s or not s.p1 then return false, nil end
    local ab = CornerAds.SyncDayCounters(s)
    if not ab then return false, nil end

    local curNet, _, curEarned = Market.CalcSpotSellAll(s)
    if curNet >= 1 and (curEarned or 0) >= 1 then
        local ok, baseCash, earnedCash = Market.SpotSellAll(s)
        if ok and (baseCash or 0) > 0 then
            local bonusBase = math.max(0, earnedCash or 0)
            local bonus = math.max(10, math.floor(bonusBase * 0.5 + 0.5))
            if bonusBase < (tonumber(fallbackBase) or 0) * 0.5 then
                local capConsolation = math.min(240, math.max(60, math.floor((tonumber(fallbackBase) or CornerAds.PREMIUM_SELL_MIN_NET) * 0.25 + 0.5)))
                bonus = math.max(bonus, capConsolation)
            end
            local total = math.floor(baseCash + bonus + 0.5)
            s.cash = (s.cash or 0) + bonus
            State.RecordIncome(s, bonus, "other", "神豪1.5倍溢价")
            ab.premiumSellClaimsToday = (ab.premiumSellClaimsToday or 0) + 1
            markDirty(s)
            State.Bump(s)
            Audio.Play("wb_bigdrop")
            State.Float(string.format("1.5×出金 +¥%d", total), "amber")
            State.Toast(string.format("神豪1.5×秒收完成：共入账 ¥%d（含溢价+¥%d）", total, bonus))
            State.AddLog(s, string.format("神豪1.5倍收金到账 ¥%d（含溢价+¥%d）", total, bonus))
            return true, { total = total, bonus = bonus, consolation = false }
        end
    end

    local consolation = math.min(240, math.max(60, math.floor((tonumber(fallbackBase) or CornerAds.PREMIUM_SELL_MIN_NET) * 0.25 + 0.5)))
    s.cash = (s.cash or 0) + consolation
    State.RecordIncome(s, consolation, "other", "神豪扫货补贴")
    ab.premiumSellClaimsToday = (ab.premiumSellClaimsToday or 0) + 1
    markDirty(s)
    State.Bump(s)
    Audio.Play("wb_bigdrop")
    State.Float(string.format("神豪补贴 +¥%d", consolation), "amber")
    State.Toast(string.format("仓库已先清空，神豪改发扫货补贴 +¥%d", consolation))
    State.AddLog(s, string.format("神豪改发扫货补贴 +¥%d", consolation))
    return true, { total = consolation, bonus = consolation, consolation = true }
end

function CornerAds.ClaimAirdrop(s)
    if not s or not s.p1 then return false, nil end
    local ab = CornerAds.SyncDayCounters(s)
    if not ab then return false, nil end
    local prev = CornerAds.PreviewAirdrop(s)

    s.cash = (s.cash or 0) + prev.cash
    State.RecordIncome(s, prev.cash, "other", "周年空投")
    s.p1.cardBalance = (s.p1.cardBalance or 0) + prev.card
    ab.airdropClaimsToday = (ab.airdropClaimsToday or 0) + 1
    ab.airdropPity = (ab.airdropPity or 0) + 1

    local grantedShare, enteredPhase2, extraCash = 0, false, 0
    if ab.airdropPity >= CornerAds.AIRDROP_PITY_TARGET then
        ab.airdropPity = 0
        local sharesFull = (s.pandian and (s.pandian.sharePct or 0) >= 100)
            or ((ab.airdropSharesWon or 0) >= CornerAds.AIRDROP_SHARE_MAX)
        if not sharesFull then
            local okPd, PanDian = pcall(require, "phase1/PanDian")
            if okPd and PanDian and PanDian.GrantFreeShares then
                local okSh, info = PanDian.GrantFreeShares(s, 1, "周年空投保底")
                if okSh and info and (info.granted or 0) > 0 then
                    grantedShare = info.granted
                    enteredPhase2 = (info.enteredPhase2 == true)
                    ab.airdropSharesWon = (ab.airdropSharesWon or 0) + grantedShare
                end
            end
        end
        if grantedShare <= 0 then
            extraCash = 1200
            s.cash = (s.cash or 0) + extraCash
            State.RecordIncome(s, extraCash, "other", "周年空投满股分红")
        end
    end

    markDirty(s)
    State.Bump(s)
    Audio.Play("wb_bigdrop")

    local totalCash = prev.cash + extraCash
    if grantedShare > 0 then
        State.Float(string.format("空投 1%%干股 +¥%d", prev.cash), "amber")
        State.Toast(string.format("保底触发！获极速网吧 %d%%干股 + ¥%d + 网费¥%d", grantedShare, prev.cash, prev.card))
        State.AddLog(s, string.format("周年空投获 %d%%干股、¥%d与网费¥%d", grantedShare, prev.cash, prev.card))
    else
        State.Float(string.format("空投 +¥%d +网费¥%d", totalCash, prev.card), "amber")
        State.Toast(string.format("周年空投到账：¥%d + 网费¥%d（干股%d/5）", totalCash, prev.card, ab.airdropPity))
        State.AddLog(s, string.format("领取周年空投 ¥%d + 网费¥%d（进度%d/5）", totalCash, prev.card, ab.airdropPity))
    end

    return true, {
        cash = totalCash,
        card = prev.card,
        share = grantedShare,
        pity = ab.airdropPity,
        enteredPhase2 = enteredPhase2,
    }
end

function CornerAds.ClaimP2Influencer(s)
    if not s or not s.p2 then return false end
    local ab2 = CornerAds.SyncP2DayCounters(s)
    if not ab2 then return false end
    local p2 = s.p2
    ab2.influencerActive = true
    ab2.influencerClaimsToday = (ab2.influencerClaimsToday or 0) + 1
    p2.reputation = math.min(5.0, math.floor(((p2.reputation or 3.0) + 0.15) * 100 + 0.5) / 100)
    p2.authority = math.min(100, (p2.authority or 15) + 2)
    if p2.reputation >= 4.5 then s.achievements.clean_house = true end
    local okCs, CafeSim = pcall(require, "phase2/CafeSim")
    if okCs and CafeSim and CafeSim.UpdateTasks then
        CafeSim.UpdateTasks(s)
    end
    markDirty(s)
    State.Bump(s)
    Audio.Play("wb_upgrade")
    State.Float("探店爆场 1.75× · 口碑+0.15★", "amber")
    State.Toast("百万主播进店直播！今日客流×1.75 · 水吧×1.5 · 口碑+0.15★")
    State.AddLog(s, "百万主播免费探店引流：今日客流×1.75、水吧×1.5、口碑+0.15★")
    return true
end

function CornerAds.ClaimP2RivalCounter(s)
    if not s or not s.p2 then return false end
    local ab2 = CornerAds.SyncP2DayCounters(s)
    if not ab2 then return false end
    local p2 = s.p2
    local c = p2.competitor or {}
    p2.competitor = c
    ab2.rivalCounterClaimsToday = (ab2.rivalCounterClaimsToday or 0) + 1

    if c.acquired then
        local bonus = 1200
        State.AddCompanyCash(s, bonus)
        p2.daily = p2.daily or {}
        p2.daily.revOther = (p2.daily.revOther or 0) + bonus
        markDirty(s)
        State.Bump(s)
        Audio.Play("wb_cash")
        State.TriggerCashFx(bonus, "商战宣发补贴 +¥" .. bonus, "company")
        State.Toast("星耀馆已被吞并，改发全城口碑推广金 +¥" .. bonus)
        State.AddLog(s, "KOL商战推广改发补贴金 +¥" .. bonus)
        return true, { acquiredFallback = true, cash = bonus }
    end

    c.active = true
    c.priceWarDays = 0
    c.reviewAttackDays = 0
    c.threat = math.max(5, (c.threat or 45) - 15)
    c.countered = (c.countered or 0) + 1
    if c.countered >= 2 then s.achievements.rival_win = true end
    p2.authority = math.min(100, (p2.authority or 15) + 5)
    p2.reputation = math.min(5.0, math.floor(((p2.reputation or 3.0) + 0.06) * 100 + 0.5) / 100)
    if p2.reputation >= 4.5 then s.achievements.clean_house = true end
    local okCs, CafeSim = pcall(require, "phase2/CafeSim")
    if okCs and CafeSim and CafeSim.UpdateTasks then
        CafeSim.UpdateTasks(s)
    end
    markDirty(s)
    State.Bump(s)
    Audio.Play("wb_bigdrop")
    State.Float("攻势清零 · 威胁-15", "amber")
    State.Toast(string.format("KOL联合反制成功！价格战/差评清零，星耀威胁降至 %d", math.floor(c.threat)))
    State.AddLog(s, string.format("商战神援反制星耀馆：清零负面攻势，威胁降至 %d（击退%d次）", math.floor(c.threat), c.countered))
    return true, { threat = c.threat, countered = c.countered }
end

function CornerAds.ClaimP2HardwareBox(s, rng)
    if not s or not s.p2 then return false, nil end
    local ab2 = CornerAds.SyncP2DayCounters(s)
    if not ab2 then return false, nil end
    local okCs, CafeSim = pcall(require, "phase2/CafeSim")
    if not okCs or not CafeSim or not CafeSim.GrantFreeHardwareBox then
        return false, nil
    end
    local ok, res = CafeSim.GrantFreeHardwareBox(s, "gpu_box", rng)
    if ok then
        ab2.hwBoxClaimsToday = (ab2.hwBoxClaimsToday or 0) + 1
        markDirty(s)
        State.Bump(s)
    end
    return ok, res
end

return CornerAds
