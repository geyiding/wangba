-- ============================================================================
-- Needs: 一阶段角色 5 条生命状态、慢性病、买吃喝外设、过夜与诊所逻辑
-- ============================================================================
local State = require("core/State")
local Clock = require("core/Clock")
local Seats = require("config/Seats")
local Games = require("config/Games")
local SleepCfg = require("config/Sleep")
local Audio = require("core/AudioService")
local Skills = require("phase1/Skills")
local Browser = require("phase1/Browser")
local RedPacketGroup = require("phase1/RedPacketGroup")
local ManualPlay = require("phase1/ManualPlay")

local Needs = {}
local clamp = State.Clamp

local gfMod_ = nil
local function getGirlfriend()
    if gfMod_ == false then return nil end
    if not gfMod_ then
        local ok, m = pcall(require, "phase1/Girlfriend")
        gfMod_ = (ok and m) or false
    end
    return gfMod_ or nil
end

-- 拉长单日真实时长与精力耐用度（1.5x），单次产出与消耗同步除以 1.5，整体日产出 1.00x 持平
Needs.PACE_DURABILITY = 1.5
Needs.PACE_YIELD_MUL = 1.0 / Needs.PACE_DURABILITY

function Needs.IsMoodFrozen(s)
    local gf = s and s.p1 and s.p1.girlfriend
    return gf ~= nil and gf.brokenUp == true
end

function Needs.GetMoodBonusMul(s)
    if not s or not s.p1 or not s.p1.st then return 1.0 end
    if Needs.IsMoodFrozen(s) then return 1.0 end
    local mo = clamp(s.p1.st.mo or 50)
    local moBonus = (mo / 100.0) * 0.25
    local done = (s.p1.girlfriend and s.p1.girlfriend.todayDone) or 0
    local sweetAdd = (done >= 3 and 0.20) or (done >= 2 and 0.15) or (done >= 1 and 0.10) or 0
    return math.min(1.45, 1.0 + moBonus + sweetAdd)
end

function Needs.IsThreeStatFrozen(s)
    local ab = s and s.p1 and s.p1.adBuffs
    return ab ~= nil and (ab.needFreezeDays or 0) > 0
end

local function clearAllWork(p1)
    if not p1 then return end
    p1.activity = nil
    p1.windows = {}
    p1.activeWinIdx = 0
end

function Needs.EnergyTier(en)
    local v = en or 0
    if v >= 80 then
        return 1.05, "充沛"
    elseif v >= 60 then
        return 1.00, "正常"
    elseif v >= 45 then
        return 0.92, "微疲"
    elseif v >= 30 then
        return 0.86, "偏低"
    elseif v >= 15 then
        return 0.80, "疲惫"
    else
        return 0.60, "极困"
    end
end

function Needs.Efficiency(s)
    local p1 = s.p1
    local st = p1.st
    local enMul = Needs.EnergyTier(st.en or 0)
    local sub = 0.85 + 0.15 * ((st.fu or 50) / 100.0)
    local e = enMul * sub * Needs.GetMoodBonusMul(s)
    if (st.he or 80) < 30 then e = e * 0.75 end
    if (st.hy or 50) < 25 then e = e * 0.92 end
    if (p1.chronic and p1.chronic.cervical or 0) >= 60 then e = e * 0.92 end
    if p1.hallLagActive and (not p1.customRig) then e = e * 0.78 end
    if p1.phoneBuffs and (p1.phoneBuffs.liuBoostSlices or 0) > 0 then e = e * 1.08 end
    local pb = Browser.GetPeripheralBonuses(s)
    if (pb.effBonus or 0) > 0 then
        e = e * (1.0 + pb.effBonus)
    end
    if s and s.pandian then
        local sp = s.pandian.sharePct or 0
        if sp >= 10 then
            e = e * 1.10
        elseif sp >= 1 then
            e = e * 1.05
        end
    end
    local tEff = (p1.tasks and p1.tasks.effBonus) or 0
    if tEff > 0 then
        e = e * (1.0 + tEff)
    end
    return math.max(0.20, math.min(1.85, e))
end

function Needs.GetSeatCostFactor(s)
    local p1 = s and s.p1
    local reg = (p1 and p1.regularBonus) and 0.85 or 1.0
    local sp = (s and s.pandian and s.pandian.sharePct) or 0
    local share = (sp >= 10) and 0 or ((sp >= 1) and 0.80 or 1.0)
    local dl = (s and s.dailyLucky) and (pcall(require, "phase1/DailyLucky") and require("phase1/DailyLucky") or nil) or nil
    local dMods = dl and dl.GetModifiers(s) or nil
    local dailyMul = (dMods and dMods.freeNetFee) and 0 or ((dMods and dMods.netFeeMul) or 1.0)
    return reg * share * dailyMul
end

function Needs.SeatRateText(seat, factor)
    if factor == 0 then return "免网费" end
    local price = string.format("%.2f", seat.price * factor):gsub("0+$", ""):gsub("%.$", "")
    return "¥" .. price .. "/h"
end

function Needs.GetNightCost(s, seat)
    if not seat then return 0 end
    local raw = (seat.night or 18) * Needs.GetSeatCostFactor(s)
    if raw <= 0 then return 0 end
    return math.max(1, math.floor(raw))
end

function Needs.FormatFx(fx)
    local map = { en = "精力", fu = "饱腹", mo = "心情", he = "健康", hy = "卫生" }
    local parts = {}
    for _, k in ipairs({ "en", "fu", "mo", "he", "hy" }) do
        local v = fx[k]
        if v and v ~= 0 then
            parts[#parts + 1] = map[k] .. (v > 0 and "+" or "") .. tostring(v)
        end
    end
    return table.concat(parts, " ")
end

function Needs.ApplyFx(s, fx)
    if not fx then return end
    local st = s.p1.st
    local frozen = Needs.IsThreeStatFrozen(s)
    if fx.en then st.en = clamp(st.en + fx.en) end
    if fx.fu and (not frozen or fx.fu > 0) then st.fu = clamp(st.fu + fx.fu) end
    if (st.fu or 0) < 20 and s.p1 and (not s.p1.seenLowHungerAlert) and (not s.p1.sleeping) then
        s.p1.seenLowHungerAlert = true
        State.runtime.pendingLowHungerAlert = true
    end
    if fx.mo and (not frozen or fx.mo > 0) and (not Needs.IsMoodFrozen(s)) then st.mo = clamp(st.mo + fx.mo) end
    if fx.he then st.he = clamp(st.he + fx.he) end
    if fx.hy and (not frozen or fx.hy > 0) then st.hy = clamp(st.hy + fx.hy) end
    if fx.cash then s.cash = math.max(0, s.cash + fx.cash) end
    if fx.cardBalance then s.p1.cardBalance = math.max(0, (s.p1.cardBalance or 0) + fx.cardBalance) end
    if fx.gold and fx.gold ~= 0 then
        local okM, Market = pcall(require, "phase1/Market")
        if okM and Market and Market.AddCurrency then
            Market.AddCurrency(s, "gold", fx.gold)
        else
            s.p1.gold = math.max(0, (s.p1.gold or 0) + fx.gold)
        end
    end
    if fx.fame and fx.fame ~= 0 then
        State.AddFame(s, fx.fame)
    end
    if fx.cervical then s.p1.chronic.cervical = clamp(s.p1.chronic.cervical + fx.cervical) end
    if fx.stomach then s.p1.chronic.stomach = clamp(s.p1.chronic.stomach + fx.stomach) end
    if fx.insomnia then s.p1.chronic.insomnia = clamp(s.p1.chronic.insomnia + fx.insomnia) end
    if fx.resetSit then s.p1.continuousSitSlices = 0 end
    if fx.actStop then clearAllWork(s.p1) end
    if fx.dualOff then s.p1.dualOpen = false end
    if fx.regularBonus then s.p1.regularBonus = true end
    if fx.banWaveDays then s.p1.banWaveDays = math.max(s.p1.banWaveDays, fx.banWaveDays) end
    if fx.strongDays then s.p1.strongDaysLeft = math.max(s.p1.strongDaysLeft, fx.strongDays) end
    if fx.learnDual then s.p1.strongLearned = true end
    if fx.sentMom then s.p1.totalSentMom = (s.p1.totalSentMom or 0) + fx.sentMom end
    if fx.goldShock then
        s.market.goldPrice = math.max(0.60, math.min(2.20, s.market.goldPrice * fx.goldShock))
        s.market.prices = s.market.prices or { gold = s.market.goldPrice, raid = 1.42, private = 1.12 }
        s.market.prices.gold = s.market.goldPrice
        s.market.prices.raid = math.max(0.75, math.min(2.45, (s.market.prices.raid or 1.42) * fx.goldShock))
        s.market.prices.private = math.max(0.55, math.min(2.25, (s.market.prices.private or 1.12) * fx.goldShock))
        s.market.shockDays = fx.shockDays or 2
        s.market.trendLabel = fx.goldShock > 1 and "强势暴涨" or "抛压下跌"
        s.market.trends = s.market.trends or {}
        for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
            s.market.trends[k] = s.market.trendLabel
        end
    end
    for k, v in pairs(fx) do
        if type(k) == "string" and k:sub(1, 6) == "trust_" then
            local npcId = k:sub(7)
            if npcId == "suwanqing" and s.p1 and s.p1.suwanqing then
                local dv = (v > 0) and math.max(1, math.floor(v * Skills.TrustGainMul(s) + 0.5)) or v
                s.p1.suwanqing.trust = clamp((s.p1.suwanqing.trust or 18) + dv, 0, 100)
                if s.p1.suwanqing.trust >= 75 then
                    s.p1.suwanqing.retainUnlocked = true
                end
            elseif s.npcs[npcId] then
                local dv = (v > 0) and math.max(1, math.floor(v * Skills.TrustGainMul(s) + 0.5)) or v
                s.npcs[npcId].trust = clamp((s.npcs[npcId].trust or 0) + dv, 0, 100)
            end
        end
    end
end

function Needs.GetBarPrice(s, item)
    if not item then return 0 end
    local p1 = s and s.p1
    local sq = p1 and p1.suwanqing
    local base = item.price
    if sq and (sq.trust or 0) >= 50 then
        base = base * 0.9
    end
    return math.max(1, math.floor(base * Skills.ShopPriceMul(s) + 0.5))
end

function Needs.GetGearPrice(s, gear)
    if not gear then return 0 end
    local p = gear.price or 0
    local pb = s and s.p1 and s.p1.phoneBuffs
    if pb and pb.gearDiscount then
        p = p * 0.85
    end
    return math.max(1, math.floor(p * Skills.ShopPriceMul(s) + 0.5))
end

function Needs.FinishConsume(s, payload)
    if not s or not s.p1 or not payload then return false end
    local item = payload.item
    local fxCopy = State.DeepCopy(payload.fxCopy or {})
    local fMul = Skills.FoodFxMul(s)
    if (fxCopy.fu or 0) > 0 then fxCopy.fu = math.floor(fxCopy.fu * fMul + 0.5) end
    if (fxCopy.mo or 0) > 0 then fxCopy.mo = math.floor(fxCopy.mo * fMul + 0.5) end
    Needs.ApplyFx(s, fxCopy)
    if item and item.eat then
        s.p1.ateAt = s.day * 1440 + s.minute
        if item.id and item.id:find("noodle") then
            s.p1.chronic.stomach = clamp(s.p1.chronic.stomach + 1.2)
        end
    end
    if item then
        s.p1.deskItems = s.p1.deskItems or {}
        s.p1.deskItems[#s.p1.deskItems + 1] = {
            id = item.id,
            name = item.name,
            icon = item.icon,
            hot = item.eat and true or false,
        }
        while #s.p1.deskItems > 3 do table.remove(s.p1.deskItems, 1) end
        s.p1.deskTrash = math.min(4, (s.p1.deskTrash or 0) + 1)
    end
    if payload.isStore and payload.advanceMinutesFn then
        payload.advanceMinutesFn(20)
    end
    Audio.Play("wb_eat")
    State.AddDailyStat(s, "barConsumes", 1)
    State.Float(Needs.FormatFx(fxCopy), "green")
    State.Toast((item and ("享用了" .. item.name .. "：" .. Needs.FormatFx(fxCopy)) or "补给完成"))
    State.Bump(s)
    return true
end

Needs.REDBULL_DAILY_CAP = 2

Needs.NUTRITIONIST_THRESHOLD = 55

function Needs.GetRedbullRemaining(s)
    local cap = Needs.REDBULL_DAILY_CAP
    if not s or not s.p1 then return cap, cap end
    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    if (s.p1.redbullDay or 0) ~= curDay then
        return cap, cap
    end
    local used = math.max(0, math.floor(tonumber(s.p1.redbullCount) or 0))
    return math.max(0, cap - used), cap
end

function Needs.BuyItem(s, item, isStore, advanceMinutesFn, deferApply)
    if not item then return false, "无效商品" end
    -- 注：morningOnly 当前配合 C4 便利店早点摊位恢复时生效（Items.STORE 为空时不触发）
    if item.morningOnly and not Clock.IsMorningWindow(s.minute) then
        State.Toast("包子豆浆仅 06:00-10:00 出摊")
        return false, "非早点时段"
    end
    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    if item.id == "bar_redbull" then
        local rem = Needs.GetRedbullRemaining(s)
        if rem <= 0 then
            State.Toast("今日能量饮已喝满 2 瓶，多喝伤身，明天再买吧")
            return false, "今日能量饮上限"
        end
    end
    local price = isStore and item.price or Needs.GetBarPrice(s, item)
    if s.cash < price then
        State.Toast("现金不够 ¥" .. tostring(price))
        return false, "余额不足"
    end
    s.cash = s.cash - price
    State.RecordExpense(s, price, "food")
    if item.id == "bar_redbull" and s.p1 then
        if (s.p1.redbullDay or 0) ~= curDay then
            s.p1.redbullDay = curDay
            s.p1.redbullCount = 1
        else
            s.p1.redbullCount = (s.p1.redbullCount or 0) + 1
        end
    end
    local fxCopy = State.DeepCopy(item.fx or {})
    if item.lateMo and Clock.IsNight(s.minute) then
        fxCopy.mo = (fxCopy.mo or 0) + item.lateMo
    end
    local payload = { item = item, fxCopy = fxCopy, isStore = isStore, advanceMinutesFn = advanceMinutesFn }
    if deferApply then
        State.Bump(s)
        return true, payload
    end
    Needs.FinishConsume(s, payload)
    return true, payload
end

function Needs.BuyGear(s, gear)
    if not gear then return false end
    if s.p1.gear[gear.id] then
        State.Toast("已拥有该外设")
        return false
    end
    local price = Needs.GetGearPrice(s, gear)
    if s.cash < price then
        State.Toast("现金不足 ¥" .. price)
        return false
    end
    s.cash = s.cash - price
    State.RecordExpense(s, price, "gear")
    if s.p1.phoneBuffs and s.p1.phoneBuffs.gearDiscount then
        s.p1.phoneBuffs.gearDiscount = false
    end
    s.p1.gear[gear.id] = true
    Audio.Play("wb_upgrade")
    State.Float("装备：" .. gear.name, "amber")
    State.Toast("电脑城入手：" .. gear.name .. "（花费 ¥" .. price .. "）")
    State.AddLog(s, "南城电脑城购入外设：" .. gear.name)
    State.Bump(s)
    return true
end

Needs.CUSTOM_RIG_COST = 2600

function Needs.BuyCustomRig(s)
    if not s or not s.p1 then return false end
    if s.p1.customRig then
        State.Toast("已组装好自配主力机")
        return false
    end
    local cost = Needs.CUSTOM_RIG_COST
    if (s.cash or 0) < cost then
        State.Toast("组装主力机需现金 ¥" .. cost)
        return false
    end
    s.cash = s.cash - cost
    State.RecordExpense(s, cost, "rig")
    s.p1.customRig = true
    s.p1.hallLagActive = false
    local okCol, Collection = pcall(require, "phase1/Collection")
    if okCol and Collection and Collection.Record then Collection.Record(s, "st_custom_rig", Needs.CUSTOM_RIG_COST) end
    State.runtime.sceneFlash = { t = 1.0, kind = "rig" }
    Audio.Play("wb_upgrade")
    State.Float("自配主力机 +30%产出!", "gold")
    State.Toast("装好主力机！免卡/+1窗/+30%")
    State.AddLog(s, "花 ¥2600 组装自配主力机（大厅免卡顿，窗口+1，全产出+30%）")
    State.Bump(s)
    return true
end

function Needs.RentRoom(s)
    if s.p1.hasHome then
        State.Toast("已经租下城中村单间了")
        return false
    end
    if s.cash < 600 then
        State.Toast("需要首月房租 ¥600")
        return false
    end
    s.cash = s.cash - 600
    State.RecordExpense(s, 600, "invest")
    s.p1.hasHome = true
    s.p1.rentDueDay = s.day + 30
    Audio.Play("wb_upgrade")
    local gfMod = getGirlfriend()
    local withLily = gfMod and gfMod.OnRentedRoom and gfMod.OnRentedRoom(s)
    if withLily then
        State.Toast("租下单间！莉莉开心得发来消息")
    else
        State.Toast("租下城中村单间！解锁安心休息与免丢物")
        State.AddLog(s, "租下城中村单间（月租¥600）")
    end
    State.Bump(s)
    return true
end

function Needs.VisitClinic(s, advanceMinutesFn)
    if not s or not s.p1 then return false end
    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    if (s.p1.clinicDay or 0) == curDay then
        State.Toast("今天已在社区诊所理疗过，明天再来")
        return false
    end
    local cost = 28
    if (s.cash or 0) < cost then
        State.Toast("社区诊所理疗需要 ¥" .. cost)
        return false
    end
    s.cash = s.cash - cost
    State.RecordExpense(s, cost, "other")
    s.p1.clinicDay = curDay
    s.p1.clinicCount = (s.p1.clinicCount or 0) + 1
    ManualPlay.ClearExhaustedGrace()
    ManualPlay.ForceCloseIfActive()
    clearAllWork(s.p1)
    if s.p1.pcOnline then
        s.p1.pcOnline = false
        s.p1.pcSessionMinutes = 0
        s.p1.pcSessionCost = 0
        s.p1.nightPass = false
    end
    Needs.ApplyFx(s, { he = 22, hy = 15, mo = 10, cervical = -20, stomach = -20, insomnia = -20 })
    if advanceMinutesFn then advanceMinutesFn(60) end
    Audio.Play("wb_eat")
    State.Float("健康+22 卫生+15 劳损减轻", "green")
    State.Toast("社区诊所理疗完毕：健康+22 劳损-20")
    State.AddLog(s, "去社区诊所做线下理疗（-¥28），缓解久坐熬夜劳损")
    State.Bump(s)
    return true
end

function Needs.Sleep(s, optId, rng)
    if s.p1.sleeping then
        State.Toast("已经在休息了")
        return false
    end
    local opt = SleepCfg.Get(optId)
    if opt.id == "home" and not s.p1.hasHome then
        State.Toast("需先在「出门」租下城中村单间")
        return false
    end
    if opt.id == "lily" then
        local gfMod = getGirlfriend()
        local okL, _, hintL = gfMod and gfMod.CanSleepTogether and gfMod.CanSleepTogether(s)
        if not okL then
            State.Toast(hintL or "暂无法陪莉莉休息过夜")
            return false
        end
    end
    if opt.cost > 0 then
        if s.cash < opt.cost then
            State.Toast("余额不足 ¥" .. opt.cost)
            return false
        end
        s.cash = s.cash - opt.cost
        State.RecordExpense(s, opt.cost, "sleep")
    end
    ManualPlay.ClearExhaustedGrace()
    ManualPlay.ForceCloseIfActive()
    clearAllWork(s.p1)
    if s.p1.pcOnline and (opt.id ~= "seat" or not s.p1.nightPass) then
        s.p1.pcOnline = false
        s.p1.pcSessionMinutes = 0
        s.p1.pcSessionCost = 0
    end
    s.p1.sleeping = true
    s.p1.sleepKind = opt.id
    s.p1.sleepLeft = math.max(8, (opt.hours or 6) * 2)
    State.runtime.pendingRestPrompt = false

    -- 立即应用部分洗漱/舒适度反馈，余下精力在睡眠时间片恢复
    local st = s.p1.st
    if opt.hyDelta and opt.hyDelta ~= 0 then
        st.hy = (opt.hyDelta >= 100) and 100 or clamp(st.hy + opt.hyDelta)
    end
    if opt.moDelta and not Needs.IsMoodFrozen(s) then st.mo = clamp(st.mo + opt.moDelta) end
    if opt.fuDelta and opt.fuDelta ~= 0 then
        st.fu = (opt.fuDelta >= 100) and 100 or clamp(st.fu + opt.fuDelta)
    end
    if opt.heDelta then st.he = clamp(st.he + opt.heDelta) end

    -- 大厅/网吧趴着休息被偷检查
    if opt.id == "seat" then
        local seat = Seats.Get(s.p1.seat)
        if rng and rng:Next() < seat.theftProb then
            if rng:Next() < 0.45 and s.p1.phoneLostDays == 0 then
                s.p1.phoneLostDays = 1
                if not Needs.IsMoodFrozen(s) then st.mo = clamp(st.mo - 18) end
                State.Toast("趴桌睡着手机被顺走！（1天禁平台出金）")
                State.AddLog(s, "大厅趴着休息手机被顺走，一天无法平台结算")
            else
                local stolen = math.floor(math.min(s.cash, 15 + rng:Next() * 45))
                if stolen > 0 then
                    s.cash = s.cash - stolen
                    if not Needs.IsMoodFrozen(s) then st.mo = clamp(st.mo - 12) end
                    State.Toast(string.format("睡迷糊了被顺走 ¥%d！", stolen))
                    State.AddLog(s, string.format("趴着休息手机被顺走 ¥%d", stolen))
                end
            end
        end
    end

    local sceneId = opt.id
    local gfMod = getGirlfriend()
    if gfMod and gfMod.OnSlept then
        local ov = gfMod.OnSlept(s, opt.id)
        if ov then sceneId = ov end
    end
    State.runtime.lastSleepScene = sceneId

    Audio.Play("wb_click")
    State.Toast(opt.name .. "休息中…")
    State.Bump(s)
    return true
end

function Needs.StepSlice(s, rng)
    local p1 = s.p1
    local st = p1.st
    local seat = Seats.Get(p1.seat)
    local night = Clock.IsNight(s.minute)

    -- 1) 上网卡按半小时计费（仅当刷卡上机中且非离店睡眠、非包夜时段时扣卡；绝不扣现金）
    local offSiteSleep = p1.sleeping and (p1.sleepKind ~= "seat")
    if p1.pcOnline and not offSiteSleep and not (p1.nightPass and Clock.IsOvernightWindow(s.minute)) then
        local fee = (seat.price * Needs.GetSeatCostFactor(s)) * 0.5 * Needs.PACE_YIELD_MUL
        if fee <= 0 then
            -- 今日免网费特权或早报全免日生效
            p1.pcSessionCost = p1.pcSessionCost or 0
        elseif (p1.cardBalance or 0) >= fee then
            p1.cardBalance = math.max(0, (p1.cardBalance or 0) - fee)
            p1.pcSessionCost = (p1.pcSessionCost or 0) + fee
            State.RecordCardSpent(s, fee)
        else
            p1.cardBalance = 0
            ManualPlay.ClearExhaustedGrace()
            ManualPlay.ForceCloseIfActive()
            clearAllWork(p1)
            p1.pcOnline = false
            p1.pcSessionMinutes = 0
            p1.pcSessionCost = 0
            p1.nightPass = false
            Audio.Play("wb_alert")
            State.Toast("网卡余额不足，已下机，请回前台充值")
        end
    end

    if p1.phoneBuffs and (p1.phoneBuffs.liuBoostSlices or 0) > 0 then
        p1.phoneBuffs.liuBoostSlices = p1.phoneBuffs.liuBoostSlices - 1
    end
    if p1.browser and (p1.browser.deskEffSlices or 0) > 0 then
        p1.browser.deskEffSlices = p1.browser.deskEffSlices - 1
    end
    local pb = Browser.GetPeripheralBonuses(s)

    -- 2) 状态衰减或恢复
    local frozen = Needs.IsThreeStatFrozen(s)
    if p1.sleeping then
        local opt = SleepCfg.Get(p1.sleepKind)
        local totalSlices = math.max(8, (opt.hours or 6) * 2)
        local gain = (opt.enGain or 100) / totalSlices
        st.en = clamp(st.en + gain)
        if not frozen and not (opt and opt.fuDelta and opt.fuDelta >= 100) then
            st.fu = clamp(st.fu - 1.0)
        end
        p1.continuousSitSlices = 0
        p1.sleepLeft = p1.sleepLeft - 1
        if p1.sleepLeft <= 0 then
            st.en = 100
            if opt.fuDelta and opt.fuDelta >= 100 then st.fu = 100 end
            local exHe, exMo = Skills.RestBonus(s)
            if exHe > 0 then st.he = clamp(st.he + exHe) end
            if exMo > 0 and not Needs.IsMoodFrozen(s) then st.mo = clamp(st.mo + exMo) end
            p1.sleeping = false
            p1.sleepKind = nil
            p1.mustRest = false
            State.runtime.pendingRestPrompt = false
            RedPacketGroup.OnEnergyCycleEnd(s)
            State.Toast("休息结束，精力已满100")
        end
    else
        local mul = 0.75
        local wins = p1.windows or {}
        if #wins > 0 then
            local maxM = 0.85
            for _, w in ipairs(wins) do
                local g = Games.Get(w.key)
                local m = (g and g.drainEn) or 1.0
                local wm = w.mode or 1
                if w.key == "gold" and wm == 3 then m = m * 1.18 end
                if w.key == "boost" and wm == 3 then m = m * 1.15 end
                if w.key == "companion" and wm == 3 then m = m * 1.18 end
                if m > maxM then maxM = m end
            end
            mul = maxM + 0.08 * math.max(0, #wins - 1)
        elseif p1.activity then
            local g = Games.Get(p1.activity)
            mul = (g and g.drainEn) or 1.0
            local wm = (p1.workMode and p1.workMode[p1.activity]) or 1
            if p1.activity == "gold" and wm == 3 then mul = mul * 1.18 end
            if p1.activity == "boost" and wm == 3 then mul = mul * 1.15 end
            if p1.activity == "companion" and wm == 3 then mul = mul * 1.18 end
        end
        local okDl, dlMod = pcall(require, "phase1/DailyLucky")
        local dlMods = (okDl and dlMod and s.dailyLucky) and dlMod.GetModifiers(s) or nil
        local dlEnMul = (dlMods and dlMods.enCostMul) or 1.0
        local enDrain = 2.6 * mul * Skills.EnDrainMul(s) * Needs.PACE_YIELD_MUL * dlEnMul
        if (st.fu or 0) < 20 then
            enDrain = enDrain * 2.0
        end
        st.en = clamp(st.en - enDrain)
        if not frozen then
            st.fu = clamp(st.fu - (night and 2.8 or 2.4) * Skills.HungerDrainMul(s) * Needs.PACE_YIELD_MUL)
            st.hy = clamp(st.hy - ((p1.deskTrash or 0) >= 3 and 1.2 or 0.8) * Skills.HygieneDrainMul(s) * Needs.PACE_YIELD_MUL)
        end
        if (st.fu or 0) < 20 and (not p1.seenLowHungerAlert) and (not p1.sleeping) then
            p1.seenLowHungerAlert = true
            State.runtime.pendingLowHungerAlert = true
        end
        p1.continuousSitSlices = (p1.continuousSitSlices or 0) + 1

        if not Needs.IsMoodFrozen(s) then
            if not p1.gear.headset and seat.moodPerHour ~= 0 then
                local moDelta = seat.moodPerHour * 0.5 * Needs.PACE_YIELD_MUL
                if p1.bgmPlaying and moDelta < 0 then
                    moDelta = moDelta * 0.65
                end
                if moDelta < 0 then
                    moDelta = moDelta * Skills.HallNoiseMul(s) * (pb and pb.moodSaveMul or 1.0)
                end
                if not frozen or moDelta > 0 then
                    st.mo = clamp(st.mo + moDelta)
                end
            elseif seat.moodPerHour > 0 then
                st.mo = clamp(st.mo + seat.moodPerHour * 0.5 * Needs.PACE_YIELD_MUL)
            end
        end

        -- 专属营养师（买断）：清醒时三项任一低于阈值即自动送餐、不走读条；精力与能量饮不在此服务内
        local moodNeedFood = (not Needs.IsMoodFrozen(s)) and (st.mo < Needs.NUTRITIONIST_THRESHOLD)
        if p1.gear.nutritionist
            and (st.fu < Needs.NUTRITIONIST_THRESHOLD or moodNeedFood or st.hy < Needs.NUTRITIONIST_THRESHOLD) then
            local fu0, mo0, hy0 = st.fu, st.mo, st.hy
            Needs.ApplyFx(s, { fu = 100, mo = 100, hy = 100 })
            p1.ateAt = s.day * 1440 + s.minute
            Audio.Play("wb_eat")
            State.Float(string.format("营养师送餐 饱腹+%d 心情+%d 卫生+%d",
                math.floor(st.fu - fu0 + 0.5), math.floor(st.mo - mo0 + 0.5), math.floor(st.hy - hy0 + 0.5)), "green")
            State.Toast("专属营养师送来热乎营养餐，状态已回满")
        end

        if (p1.cardBalance or 0) < 6 and p1.pcOnline and (p1.lowBalWarnedDay or 0) < s.day and Needs.GetSeatCostFactor(s) > 0 then
            p1.lowBalWarnedDay = s.day
            State.Toast(string.format("%d号机余额不足 ¥6，请去前台充值", p1.seatNo or 38))
        elseif (s.minute or 0) >= 7 * 60 and (s.minute or 0) <= 7 * 60 + 35 and (p1.dawnNotifiedDay or 0) < s.day then
            p1.dawnNotifiedDay = s.day
            State.Toast("07:00 天亮了，拉开门帘太阳有点刺眼…")
        end

        if Clock.IsLateNight(s.minute) then
            st.he = clamp(st.he - 0.5 * Skills.LateNightHealthMul(s) * Needs.PACE_YIELD_MUL)
            p1.chronic.insomnia = clamp(p1.chronic.insomnia + 0.5 * Needs.PACE_YIELD_MUL)
        end
        if st.fu < 15 or st.en < 12 then
            st.he = clamp(st.he - 0.6 * Needs.PACE_YIELD_MUL)
        end
        local cervGain = p1.gear.chairPad and 0.25 or 0.45
        if p1.continuousSitSlices >= 8 then
            p1.chronic.cervical = clamp(p1.chronic.cervical + cervGain)
        end
    end

    -- 3) 发烧进诊所判定 (he < 20)
    if st.he < 20 and not p1.sleeping then
        local bill = math.min(s.cash, 65)
        s.cash = s.cash - bill
        State.RecordExpense(s, bill, "other")
        st.he = 52
        st.en = 55
        ManualPlay.ClearExhaustedGrace()
        ManualPlay.ForceCloseIfActive()
        clearAllWork(p1)
        p1.mustRest = false
        State.runtime.pendingRestPrompt = false
        p1.clinicCount = (p1.clinicCount or 0) + 1
        p1.sleeping = true
        p1.sleepKind = "hostel"
        p1.sleepLeft = 10
        Audio.Play("wb_alert")
        State.Toast(string.format("熬出高烧送进社区诊所！花去 ¥%.0f 输液休息", bill))
        State.AddLog(s, "健康过低进诊所输液")
        return
    end

    -- 4) 精力耗尽强制结账下机、按周期结算并弹窗选休息（若正在手操本轮中则先挂起缓冲，完结后结算下机）
    if st.en <= 0 and not p1.sleeping then
        if ManualPlay.IsInActiveRound() then
            ManualPlay.TriggerExhaustedGrace(s, false)
        else
            Needs.FinalizeExhaustedCollapse(s, rng)
        end
    end
end

function Needs.FinalizeExhaustedCollapse(s, rng)
    if not s or not s.p1 or not s.p1.st then return false end
    local p1 = s.p1
    local st = p1.st
    st.en = 0
    ManualPlay.ClearExhaustedGrace()
    ManualPlay.ForceCloseIfActive()
    clearAllWork(p1)
    if p1.pcOnline then
        p1.pcOnline = false
        p1.pcSessionMinutes = 0
        p1.pcSessionCost = 0
        p1.nightPass = false
    end
    State.RolloverCycleLedger(s)
    Browser.RefreshOffers(s, rng, false, false)
    p1.mustRest = true
    State.runtime.pendingRestPrompt = true
    Audio.Play("wb_alert")
    State.Toast("精力耗尽下机！请结算休息")
    return true
end

return Needs
