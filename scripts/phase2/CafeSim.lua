-- ============================================================================
-- CafeSim: 二阶段老板篇核心营业模拟（定价/客群/水吧/升级/员工/气泡/日报）
-- ============================================================================
local State = require("core/State")
local Season = require("core/GameSeason")
local Finance = require("phase2/Finance")
local Clock = require("core/Clock")
local Regulars = require("phase2/Regulars")
local P2Data = require("config/Phase2Data")
local CafeMystery = require("phase2/CafeMystery")
local EsportsClub = require("phase2/EsportsClub")
local PanDian = require("phase1/PanDian")
local SaveService = require("core/SaveService")
local Audio = require("core/AudioService")

local CafeSim = {}

local P2_HW_COL_MAP = {
    pc = "p2_4070", ram = "p2_ram", periph = "p2_ram",
    monitor = "p2_oled", diskless = "p2_nas", chair = "p2_chair_vip", net = "p2_router",
}
local P2_HW_ALL_KEYS = { "p2_4070", "p2_ram", "p2_oled", "p2_nas", "p2_chair_vip", "p2_router" }

local function recordP2HardwareCol(s, upgradeKey, val)
    local okCol, Collection = pcall(require, "phase1/Collection")
    if not okCol or not Collection or not Collection.Record then return nil end
    local pref = P2_HW_COL_MAP[upgradeKey] or "p2_4070"
    local items = s and s.collection and s.collection.items or {}
    local chosen = pref
    if items[chosen] and (items[chosen].count or 0) > 0 then
        for _, k in ipairs(P2_HW_ALL_KEYS) do
            if not (items[k] and (items[k].count or 0) > 0) then
                chosen = k
                break
            end
        end
    end
    return Collection.Record(s, chosen, val or 1500)
end

local CASH_BUBBLE_TOPICS = {
    { label = "充卡", toast = "熟客前台充卡 +¥%d" },
    { label = "包夜", toast = "包夜柜台结账 +¥%d" },
    { label = "包房", toast = "五连开黑买单 +¥%d" },
    { label = "加钟", toast = "机位续费加钟 +¥%d" },
    { label = "水吧", toast = "水吧点餐买单 +¥%d" },
}

-- 生成气泡坐标锚点（与下移后的像素网吧三大机位区对齐）
local BUBBLE_SPOTS = {
    { x = 0.28, y = 0.48 }, { x = 0.46, y = 0.45 }, { x = 0.62, y = 0.50 },
    { x = 0.36, y = 0.56 }, { x = 0.56, y = 0.58 }, { x = 0.70, y = 0.49 },
    { x = 0.42, y = 0.64 }, { x = 0.58, y = 0.66 }, { x = 0.38, y = 0.71 },
    { x = 0.48, y = 0.74 },
}

local COMPLAINT_TOPICS = {
    { title = "机器有点卡顿", fixCost = 40, repHit = 0.04, need = "pc" },
    { title = "大厅空气不流通", fixCost = 30, repHit = 0.03, need = "ac" },
    { title = "洗手间没纸了", fixCost = 10, repHit = 0.02, need = "clean" },
    { title = "隔壁嗓门太大", fixCost = 20, repHit = 0.03, need = "service" },
    { title = "键盘空格键发粘", fixCost = 35, repHit = 0.03, need = "periph" },
    { title = "冰柜饮料断货了", fixCost = 25, repHit = 0.03, need = "bar" },
    { title = "空调不够凉快", fixCost = 35, repHit = 0.04, need = "ac" },
}

function CafeSim.ZoneCapacities(s)
    local p2 = s and s.p2
    if not p2 then return 20, 8, 0, 28 end
    local expLv = (p2.upgrades and p2.upgrades.expand) or 1
    local zOpen = p2.zoneOpen or { hall = true, esports = true, booth = true }
    local hallBase = (expLv >= 2) and 34 or 20
    local espBase = (expLv >= 2) and 14 or 8
    local boothBase = ((expLv >= 2) and 4 or 0) + (p2.zones and p2.zones.fiveStack and 5 or 0) + (p2.zones and p2.zones.stream and 2 or 0)
    local hallCap = (zOpen.hall ~= false) and hallBase or 0
    local espCap = (zOpen.esports ~= false) and espBase or 0
    local boothCap = (zOpen.booth ~= false) and boothBase or 0
    return hallCap, espCap, boothCap, (hallCap + espCap + boothCap)
end

function CafeSim.Capacity(s)
    local p2 = s.p2
    local _, _, _, cap = CafeSim.ZoneCapacities(s)
    p2.daily.occCap = cap
    return cap
end

function CafeSim.SetZoneOpen(s, zoneKey, isOpen)
    local p2 = s and s.p2
    if not p2 then return false end
    p2.zoneOpen = p2.zoneOpen or { hall = true, esports = true, booth = true }
    if p2.zoneOpen[zoneKey] == nil then return false end
    local wantOn = (isOpen == true)
    if p2.zoneOpen[zoneKey] == wantOn then return true end
    local r = s.pandian.regulars
    if zoneKey == "hall" and not wantOn and r and r.id and r.doneDay ~= s.day then
        State.Toast("大厅已有留座，暂不能关闭")
        return false
    end
    local prev = p2.zoneOpen[zoneKey]
    p2.zoneOpen[zoneKey] = wantOn
    local _, _, _, nextCap = CafeSim.ZoneCapacities(s)
    if nextCap <= 0 then
        p2.zoneOpen[zoneKey] = prev
        CafeSim.Capacity(s)
        State.Toast("至少保留一个营业中的分区")
        return false
    end
    Audio.Play("wb_click")
    local zNames = { hall = "大厅区", esports = "电竞区", booth = "VIP包厢" }
    State.Toast(string.format("%s已%s（当前总座 %d）", zNames[zoneKey] or zoneKey, wantOn and "开启营业" or "暂停营业", nextCap))
    State.Bump(s)
    return true
end

function CafeSim.GenerateDailyTasks(s)
    local lv = math.max(1, math.floor(s.p2.level or 1))
    local curRep = s.p2.reputation or 3.2
    local targetRev = 1400 + lv * 550
    local targetGuests = 32 + lv * 8
    local repT = math.min(49, math.max(36, math.floor(curRep * 10 + 0.5) + 1))
    local revRwd = 180 + lv * 140
    local guestRwd = 150 + lv * 120
    local repRwd = 180 + lv * 140
    s.p2.tasks = {
        { id = "rev",    text = string.format("日收 ¥%d", targetRev), cur = 0, target = targetRev, reward = revRwd, done = false },
        { id = "guests", text = string.format("迎客 %d位", targetGuests), cur = 0, target = targetGuests, reward = guestRwd, done = false },
        { id = "rep",    text = string.format("口碑 ≥%.1f★", repT / 10), cur = math.floor(curRep * 10), target = repT, reward = repRwd, done = false },
    }
end

function CafeSim.UpdateTasks(s)
    local d = s.p2.daily
    local rev = (d.revSeat or 0) + (d.revBar or 0) + (d.revOther or 0)
    for _, t in ipairs(s.p2.tasks or {}) do
        if t.id == "rev" then t.cur = math.floor(rev)
        elseif t.id == "guests" then t.cur = d.guests or 0
        elseif t.id == "rep" then t.cur = math.floor((s.p2.reputation or 3.0) * 10)
        end
        if not t.done and t.cur >= t.target then
            t.done = true
            State.AddCompanyCash(s, t.reward)
            d.taskBonus = (d.taskBonus or 0) + t.reward
            s.p2.xp = (s.p2.xp or 0) + 45
            s.p2.reputation = math.min(5.0, (s.p2.reputation or 3.0) + 0.04)
            State.Toast(string.format("完成今日任务「%s」+¥%d · 口碑↑！", t.text, t.reward))
        end
    end
end

function CafeSim.AdjustPrice(s, zone, slot, delta)
    local z = s.p2.prices[zone]
    if not z or z[slot] == nil then return false end
    local minV = (slot == "overnight") and 10 or 2
    local maxV = (slot == "overnight") and 95 or 35
    z[slot] = math.max(minV, math.min(maxV, z[slot] + delta))
    Audio.Play("wb_click")
    State.Bump(s)
    return true
end

function CafeSim.GetWillingPrices(s)
    local p2 = s and s.p2
    if not p2 then
        return { hall = 6.5, esports = 14.0, booth = 22.5 }
    end
    local upg = p2.upgrades or {}
    local periphLv = upg.periph or 1
    local rep = p2.reputation or 3.0
    local halo = EsportsClub.GetCafeHalo(s)
    local pMul = (halo and halo.priceMul) or 1.0
    return {
        hall    = (4.8  + (upg.pc or 1) * 1.3 + periphLv * 0.45 + (rep - 3.0) * 1.2) * pMul,
        esports = (10.5 + (upg.pc or 1) * 1.8 + (upg.monitor or 0) * 1.2 + periphLv * 0.65 + (rep - 3.0) * 1.6) * pMul,
        booth   = (18.0 + (upg.pc or 1) * 2.2 + (upg.chair or 0) * 1.4 + periphLv * 0.90 + (rep - 3.0) * 2.0) * pMul,
    }
end

function CafeSim.GainXP(s, amount)
    local p2 = s.p2
    p2.xp = (p2.xp or 0) + amount
    while p2.xp >= (p2.xpNeed or 300) do
        p2.xp = p2.xp - (p2.xpNeed or 300)
        p2.level = (p2.level or 1) + 1
        p2.xpNeed = math.floor(300 * (1.28 ^ (p2.level - 1)))
        State.Toast("极速网吧升至 Lv." .. p2.level .. "！")
        Audio.Play("wb_upgrade")
    end
end

function CafeSim.BuyUpgrade(s, key)
    local p2 = s.p2
    for _, u in ipairs(P2Data.UPGRADES) do
        if u.key == key then
            local cur = p2.upgrades[key] or 0
            if cur >= u.maxLv then
                State.Toast("该项已升至最高档")
                return false
            end
            local cost = u.costs[cur + 1] or 99999
            if State.GetCompanyCash(s) < cost then
                State.Toast("资金不足 ¥" .. cost)
                return false
            end
            State.ChargeCompanyCash(s, cost)
            p2.upgrades[key] = cur + 1
            p2.upgradesDone = (p2.upgradesDone or 0) + 1
            p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.08)
            if P2_HW_COL_MAP[key] then
                recordP2HardwareCol(s, key, cost)
            end
            CafeSim.GainXP(s, 95)
            CafeSim.Capacity(s)
            State.runtime.sceneFlash = { t = 1.0, kind = "upgrade" }
            Audio.Play("wb_upgrade")
            State.Toast("升级成功：" .. (u.labels[cur + 1] or u.name) .. "！")
            State.AddLog(s, "升级" .. u.name .. "至" .. (u.labels[cur + 1] or "满级"))
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.UnlockZone(s, zoneKey)
    local p2 = s.p2
    if p2.zones[zoneKey] then
        State.Toast("该功能分区已建成")
        return false
    end
    for _, z in ipairs(P2Data.ZONES) do
        if z.key == zoneKey then
            if State.GetCompanyCash(s) < z.cost then
                State.Toast("扩建分区需要 ¥" .. z.cost)
                return false
            end
            State.ChargeCompanyCash(s, z.cost)
            p2.zones[zoneKey] = true
            p2.reputation = math.min(5.0, (p2.reputation or 3.0) + 0.12)
            CafeSim.GainXP(s, 140)
            CafeSim.Capacity(s)
            State.runtime.sceneFlash = { t = 1.0, kind = "upgrade" }
            Audio.Play("wb_upgrade")
            State.Toast("新分区落成：" .. z.name .. "！")
            State.AddLog(s, "新建分区：" .. z.name)
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.CanStaffResolveNeed(s, needKey)
    local p2 = s and s.p2
    if not p2 then return false end
    local has = {}
    for _, st in ipairs(p2.staff or {}) do has[st.id] = true end
    if needKey == "bar" then return CafeSim.CanAutoRestock(s) end
    if needKey == "pc" or needKey == "periph" or needKey == "ac" then return has.tech_b == true end
    if needKey == "service" then return CafeSim.HasAutoCashStaff(s) end
    if needKey == "clean" then return has.guard_d end
    return false
end

function CafeSim.AutoResolveStaffNeeds(s)
    local p2 = s and s.p2
    local complaints = p2 and p2.daily and p2.daily.complaints
    if not complaints then return 0 end
    local bubbles = p2.daily and p2.daily.bubbles
    local resolved = 0
    for i = #complaints, 1, -1 do
        local c = complaints[i]
        if CafeSim.CanStaffResolveNeed(s, c.need) then
            table.remove(complaints, i)
            if bubbles then
                for bi = #bubbles, 1, -1 do
                    if bubbles[bi].kind == "alert" and bubbles[bi].title == c.title then
                        table.remove(bubbles, bi)
                    end
                end
            end
            resolved = resolved + 1
        end
    end
    if resolved > 0 then
        p2.daily.autoResolvedNeeds = (p2.daily.autoResolvedNeeds or 0) + resolved
        State.AddLog(s, string.format("员工自动处理 %d 项店内需求", resolved))
    end
    return resolved
end

function CafeSim.GetStaffBenefits(s, candidateId)
    local p2 = s and s.p2
    local benefits = {
        suwanqing_mgr = { autoRestock = true, autoCash = 0.85, label = "可自动补货，代收85%，处理前台投诉" },
        xiaoliu_mgr = { trafficNight = 0.10, skimRisk = 0.008, autoRestock = true, autoCash = 0.85, label = "夜间客流+10%；漏单风险降至0.8%；自动补货并代收85%" },
        clerk_a = { autoCash = 0.85, label = "打烊自动代收85%收银气泡，减少手点气泡" },
        tech_b = { repair = 0.50, label = "旧机故障率降低50%，每日维修费更低" },
        barista_c = { bar = 0.12, autoRestock = true, label = "水吧销量提升；低库存自动补货" },
        guard_d = { complaint = 0.35, label = "夜间投诉生成概率降低65%" },
    }
    return benefits[candidateId] or {}
end

function CafeSim.GetOpenNeeds(s)
    local p2 = s and s.p2
    if not p2 then return {} end
    local needs = {}
    if p2.stage ~= "running" then return needs end
    for _, c in ipairs(p2.daily.complaints or {}) do
        if not CafeSim.CanStaffResolveNeed(s, c.need) then needs[#needs + 1] = c end
    end
    return needs
end

function CafeSim.HireStaff(s, candId)
    local p2 = s.p2
    for _, st in ipairs(p2.staff) do
        if st.id == candId then
            State.Toast("该员工已在岗")
            return false
        end
    end
    for _, c in ipairs(P2Data.STAFF_CANDIDATES) do
        if c.id == candId then
            local isFreeRetain = (c.id == "suwanqing_mgr" and p2.suwanqingRetained)
            local signFee = isFreeRetain and 0 or (c.wage * 2)
            local realWage = isFreeRetain and 0 or c.wage
            if State.GetCompanyCash(s) < signFee then
                State.Toast("入职签字费需 ¥" .. signFee)
                return false
            end
            State.ChargeCompanyCash(s, signFee)
            p2.staff[#p2.staff + 1] = {
                id = c.id, name = c.name, role = c.role, wage = realWage, skill = c.skill, morale = 85, retained = isFreeRetain,
            }
            if p2.stage == "running" then CafeSim.AutoResolveStaffNeeds(s) end
            Audio.Play("wb_upgrade")
            State.Toast(isFreeRetain and ("留任 " .. c.name .. "（0日薪）") or ("聘用 " .. c.name .. "（日薪 ¥" .. realWage .. "）"))
            State.AddLog(s, "聘用员工：" .. c.name)
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.FireStaff(s, candId)
    local p2 = s.p2
    for i, st in ipairs(p2.staff) do
        if st.id == candId then
            table.remove(p2.staff, i)
            if candId == "suwanqing_mgr" then
                p2.suwanqingRetained = false
            elseif candId == "xiaoliu_mgr" then
                p2.xiaoliuManager = false
            end
            if not CafeSim.CanAutoRestock(s) then p2.autoRestock = false end
            State.Toast("已解聘 " .. st.name)
            State.Bump(s)
            return true
        end
    end
    return false
end

local function recordOperatingCost(p2, cost)
    if p2.stage == "running" then
        p2.daily.prepaid = (p2.daily.prepaid or 0) + cost
    else
        p2.pendingOperatingCost = (p2.pendingOperatingCost or 0) + cost
    end
end

function CafeSim.RestockBar(s, goodKey)
    local p2 = s.p2
    for _, g in ipairs(P2Data.BAR_GOODS) do
        if g.key == goodKey then
            if State.GetCompanyCash(s) < g.cost then
                State.Toast("进货款不足 ¥" .. g.cost)
                return false
            end
            State.ChargeCompanyCash(s, g.cost)
            recordOperatingCost(p2, g.cost)
            p2.barStock[goodKey] = (p2.barStock[goodKey] or 0) + g.batch
            p2.daily.costStock = (p2.daily.costStock or 0) + g.cost
            Audio.Play("wb_click")
            State.Toast(string.format("补货 %s +%d 份（花 ¥%d）", g.name, g.batch, g.cost))
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.CanAutoRestock(s)
    local p2 = s and s.p2
    if not p2 then return false end
    if p2.suwanqingRetained or p2.xiaoliuManager then return true end
    for _, st in ipairs(p2.staff or {}) do
        if st.id == "suwanqing_mgr" or st.id == "xiaoliu_mgr" or st.id == "barista_c" then
            return true
        end
    end
    return false
end

function CafeSim.HasAutoCashStaff(s)
    local p2 = s and s.p2
    if not p2 then return false end
    if p2.suwanqingRetained or p2.xiaoliuManager then return true end
    for _, st in ipairs(p2.staff or {}) do
        if st.id == "suwanqing_mgr" or st.id == "xiaoliu_mgr" or st.id == "clerk_a" then
            return true
        end
    end
    return false
end

function CafeSim.ToggleAutoRestock(s)
    local p2 = s and s.p2
    if not p2 then return false end
    if not CafeSim.CanAutoRestock(s) then
        State.Toast("需聘用苏晚晴/小刘/水吧妹后解锁自动补货")
        return false
    end
    p2.autoRestock = not p2.autoRestock
    Audio.Play("wb_click")
    State.Toast(p2.autoRestock and "已开启水吧低库存自动补货" or "已关闭水吧自动补货")
    State.Bump(s)
    return true
end

local function collectRestockNeedList(p2)
    local needList = {}
    local stock = p2.barStock or {}
    for _, g in ipairs(P2Data.BAR_GOODS) do
        if (stock[g.key] or 0) < 30 then
            needList[#needList + 1] = g
        end
    end
    local rawCost = 0
    for _, g in ipairs(needList) do rawCost = rawCost + g.cost end
    local discCost = math.floor(rawCost * 0.90 + 0.5)
    return needList, discCost
end

function CafeSim.RestockQuote(s)
    local p2 = s and s.p2
    if not p2 then return false, 0, 0, false, {} end
    local needList, discCost = collectRestockNeedList(p2)
    return #needList > 0 and State.GetCompanyCash(s) >= discCost, discCost, #needList, #needList == 0, needList
end

function CafeSim.RestockAll(s, silent, reserve)
    local p2 = s and s.p2
    if not p2 then return false end
    local canAfford, discCost, needCount, full, needList = CafeSim.RestockQuote(s)
    if full then
        if not silent then State.Toast("水吧库存充足") end
        return false
    end
    if not canAfford or State.GetCompanyCash(s) - discCost < (reserve or 0) then
        if not silent then State.Toast("一键补齐批发款不足 ¥" .. discCost) end
        return false
    end
    State.ChargeCompanyCash(s, discCost)
    recordOperatingCost(p2, discCost)
    p2.barStock = p2.barStock or {}
    for _, g in ipairs(needList) do
        p2.barStock[g.key] = (p2.barStock[g.key] or 0) + g.batch
    end
    if p2.daily then p2.daily.costStock = (p2.daily.costStock or 0) + discCost end
    if not silent then
        Audio.Play("wb_cash")
        State.Toast(string.format("水吧一键9折补齐%d类货架（-¥%d）", needCount, discCost))
    end
    State.Bump(s)
    return true, discCost
end

function CafeSim.AddAuthority(s, delta)
    local p2 = s and s.p2
    if not p2 then return 0 end
    p2.authority = math.max(0, math.min(100, math.floor((p2.authority or 15) + (delta or 0) + 0.5)))
    return p2.authority
end

function CafeSim.GetBossTitle(s)
    local sharePct = (s and s.pandian and s.pandian.sharePct) or 0
    local a = (s and s.p2 and s.p2.authority) or 15
    if sharePct <= 50 then
        return (a >= 35) and "金牌管理员" or "网吧管理员"
    end
    if a >= 75 then return "电竞大亨"
    elseif a >= 50 then return "街区话事人"
    elseif a >= 25 then return "铁腕掌柜"
    else return "新晋老板" end
end

local function pickWeighted(pool, rng, band)
    local total = 0
    local adj = {}
    for i, it in ipairs(pool) do
        local w = it.w or 10
        if band == "high" then
            if it.tier == "rare" or it.tier == "good" then w = w * 1.6 elseif it.tier == "normal" then w = w * 0.55 end
        elseif band == "low" then
            if it.tier == "normal" then w = w * 1.5 elseif it.tier == "rare" then w = w * 0.4 end
        end
        adj[i] = w
        total = total + w
    end
    local r = (rng and rng:Next() or 0.5) * total
    local acc = 0
    for i, it in ipairs(pool) do
        acc = acc + adj[i]
        if r <= acc then return it end
    end
    return pool[1]
end

function CafeSim.InspectHardwareBatch(s, boxId, rng)
    local p2 = s and s.p2
    if not p2 then return nil, "未在老板阶段" end
    p2.boxInspect = p2.boxInspect or {}
    local dayNow = s.day or 1
    local cur = p2.boxInspect[boxId]
    if cur and cur.day == dayNow then
        State.Toast("今日已验货：" .. cur.label)
        return cur
    end
    local roll = rng and rng:Next() or 0.5
    local band, label
    if roll < 0.28 then
        band, label = "high", "成色偏优(出整机概率↑)"
    elseif roll < 0.78 then
        band, label = "mid", "常规批次(按均价核算)"
    else
        band, label = "low", "偏旧批次(多为散件)"
    end
    p2.boxInspect[boxId] = { day = dayNow, band = band, label = label }
    Audio.Play("wb_click")
    State.Toast("验货完毕：" .. label)
    State.Bump(s)
    return p2.boxInspect[boxId]
end

function CafeSim.OpenHardwareBox(s, boxId, rng)
    local p2 = s and s.p2
    if not p2 then return nil, "未在老板阶段" end
    if p2.pendingBox then
        State.Toast("请先处置当前已入库的硬件")
        return nil, "有待处理硬件"
    end
    if (p2.hardBoxOpenedDay or 0) ~= (s.day or 1) then
        p2.hardBoxOpenedDay = s.day or 1
        p2.hardBoxDayCount = 0
    end
    if (p2.hardBoxDayCount or 0) >= 3 then
        State.Toast("今日硬件批发已达 3 次上限，明日再来")
        return nil, "今日上限"
    end
    local box = nil
    for _, b in ipairs(P2Data.HARDWARE_BOXES or {}) do
        if b.id == boxId then box = b; break end
    end
    if not box then return nil, "无此批次" end
    if State.GetCompanyCash(s) < box.cost then
        State.Toast("采购资金不足 ¥" .. box.cost)
        return nil, "资金不足"
    end
    State.ChargeCompanyCash(s, box.cost)
    p2.hardBoxDayCount = (p2.hardBoxDayCount or 0) + 1
    local insp = p2.boxInspect and p2.boxInspect[boxId]
    local band = (insp and insp.day == (s.day or 1)) and insp.band or nil
    local drop = pickWeighted(box.pool, rng, band)
    p2.pendingBox = {
        boxId = box.id,
        boxName = box.name,
        cost = box.cost,
        name = drop.name,
        tier = drop.tier,
        sellCash = drop.sellCash,
        upgradeKey = drop.upgradeKey,
        upgradeName = drop.upgradeName,
        icon = drop.icon,
        desc = drop.desc,
    }
    if p2.boxInspect then p2.boxInspect[boxId] = nil end
    if drop.tier == "rare" then
        local colRes = recordP2HardwareCol(s, drop.upgradeKey, drop.sellCash)
        State.PushSurpriseCard({
            header = "捡漏稀缺硬件",
            name = drop.name,
            icon = drop.icon or "Textures/ui_hd/gear/gear_box_gpu.png",
            tier = "red",
            estCash = drop.sellCash,
            isNew = colRes and colRes.isNew or false,
            subText = "可直装机位或折现",
        })
    end
    Audio.Play(drop.tier == "rare" and "wb_bigdrop" or "wb_cash")
    State.Toast("批到「" .. drop.name .. "」！选装机或折现")
    State.Bump(s)
    return p2.pendingBox
end

function CafeSim.GrantFreeHardwareBox(s, boxId, rng)
    local p2 = s and s.p2
    if not p2 then return false, nil end
    local box = nil
    for _, b in ipairs(P2Data.HARDWARE_BOXES or {}) do
        if b.id == (boxId or "gpu_box") then box = b; break end
    end
    box = box or (P2Data.HARDWARE_BOXES and P2Data.HARDWARE_BOXES[1])
    if not box then return false, nil end

    local drop = pickWeighted(box.pool, rng, "high")
    if not drop then return false, nil end

    if p2.pendingBox == nil then
        p2.pendingBox = {
            boxId = box.id,
            boxName = box.name,
            cost = 0,
            isFreeAd = true,
            name = drop.name,
            tier = drop.tier,
            sellCash = drop.sellCash,
            upgradeKey = drop.upgradeKey,
            upgradeName = drop.upgradeName,
            icon = drop.icon,
            desc = drop.desc,
        }
        if drop.tier == "rare" then
            local colRes = recordP2HardwareCol(s, drop.upgradeKey, drop.sellCash)
            State.PushSurpriseCard({
                header = "免费领稀缺硬件",
                name = drop.name,
                icon = drop.icon or "Textures/ui_hd/gear/gear_box_gpu.png",
                tier = "red",
                estCash = drop.sellCash,
                isNew = colRes and colRes.isNew or false,
                subText = "可直装机位或高价折现",
            })
        end
        Audio.Play(drop.tier == "rare" and "wb_bigdrop" or "wb_cash")
        State.Toast("免费拆封「" .. drop.name .. "」！选装机或折现")
        State.AddLog(s, "批发商赠送高阶显卡批：开出【" .. drop.name .. "】")
        State.Bump(s)
        return true, { openedPending = true, drop = drop, box = p2.pendingBox }
    end

    local cashOut = drop.sellCash or 3350
    State.AddCompanyCash(s, cashOut)
    p2.daily = p2.daily or {}
    p2.daily.revOther = (p2.daily.revOther or 0) + cashOut
    Audio.Play("wb_cash")
    State.TriggerCashFx(cashOut, "免费显卡批直售 +¥" .. cashOut, "company")
    State.Toast(string.format("机房已有待处置硬件，免费「%s」已直接折现 +¥%d", drop.name, cashOut))
    State.AddLog(s, string.format("批发商赠送【%s】直接折现 +¥%d", drop.name, cashOut))
    State.Bump(s)
    return true, { openedPending = false, soldCash = cashOut, drop = drop }
end

function CafeSim.ResolveHardwareBox(s, mode)
    local p2 = s and s.p2
    local pb = p2 and p2.pendingBox
    if not pb then return false end
    if mode == "install" and pb.upgradeKey then
        local upgCfg = nil
        for _, u in ipairs(P2Data.UPGRADES) do
            if u.key == pb.upgradeKey then upgCfg = u; break end
        end
        local curLv = p2.upgrades[pb.upgradeKey] or 1
        if upgCfg and curLv < upgCfg.maxLv then
            p2.upgrades[pb.upgradeKey] = curLv + 1
            p2.upgradesDone = (p2.upgradesDone or 0) + 1
            p2.pendingBox = nil
            CafeSim.GainXP(s, 65)
            Audio.Play("wb_upgrade")
            State.Toast(string.format("装机成功！%s升至Lv.%d", pb.upgradeName or upgCfg.name, p2.upgrades[pb.upgradeKey]))
            State.AddLog(s, "批发直装升级：" .. (pb.upgradeName or upgCfg.name))
            State.Bump(s)
            return true, "installed"
        end
    end
    local cashOut = pb.sellCash or 800
    State.AddCompanyCash(s, cashOut)
    p2.daily.revOther = (p2.daily.revOther or 0) + cashOut
    p2.pendingBox = nil
    Audio.Play("wb_cash")
    State.TriggerCashFx(cashOut, "硬件折现 +¥" .. cashOut, "company")
    State.Toast(string.format("「%s」二手转出 +¥%d", pb.name, cashOut))
    State.Bump(s)
    return true, "sold"
end

function CafeSim.RunMarketing(s, campId)
    local p2 = s.p2
    for _, m in ipairs(P2Data.MARKETING) do
        if m.id == campId then
            if campId == "promo_recharge" and (p2.promoRechargeCd or 0) > 0 then
                State.Toast(string.format("会员充值活动冷却中，还需 %d 天后可再次开启", p2.promoRechargeCd))
                return false
            end
            if m.cost > 0 and State.GetCompanyCash(s) < m.cost then
                State.Toast("活动预算不足 ¥" .. m.cost)
                return false
            end
            State.ChargeCompanyCash(s, m.cost)
            recordOperatingCost(p2, m.cost)
            if campId == "license" then
                p2.licensed = true
                p2.licenseDays = (p2.licenseDays or 0) + m.days
                p2.reputation = math.min(5.0, p2.reputation + 0.12)
                State.Toast("购入15天正版网吧授权！")
            elseif campId == "promo_recharge" then
                p2.promoRecharge = true
                p2.promoRechargeCd = m.days or 7
                local bonusCash = 1200 + math.floor(p2.reputation * 300)
                State.AddCompanyCash(s, bonusCash)
                p2.daily.revRecharge = (p2.daily.revRecharge or 0) + bonusCash
                p2.memberLiability = (p2.memberLiability or 0) + math.floor(bonusCash * 0.30)
                State.Toast(string.format("预付充100送30！收现 +¥%d（新增负债 +¥%d，冷却%d天）", bonusCash, math.floor(bonusCash * 0.30), p2.promoRechargeCd))
            else
                p2.promoActive = campId
                p2.promoDays = m.days
                State.Toast("已开启营销：" .. m.name)
            end
            Audio.Play("wb_upgrade")
            State.AddLog(s, "启动运营活动：" .. m.name)
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.CanClaimCheckinToday(s, dateStr)
    local p2 = s and s.p2
    if not p2 then return false end
    local realDate = dateStr or (os and os.date and os.date("%Y-%m-%d") or "")
    if (realDate ~= "" and p2.checkinRealDate == realDate) or p2.checkinDay == s.day then
        return false
    end
    return true
end

function CafeSim.ClaimCheckin(s, dateStr)
    local p2 = s.p2
    local realDate = dateStr or (os and os.date and os.date("%Y-%m-%d") or "")
    if not CafeSim.CanClaimCheckinToday(s, realDate) then
        State.Toast("今日签到已领取，明天再来吧")
        return false
    end
    if realDate ~= "" then p2.checkinRealDate = realDate end
    p2.checkinDay = s.day
    p2.checkinStreak = (p2.checkinStreak or 0) % 7 + 1
    local rw = P2Data.CHECKIN_REWARDS[1]
    for _, item in ipairs(P2Data.CHECKIN_REWARDS) do
        if item.day == p2.checkinStreak then rw = item; break end
    end
    State.AddCompanyCash(s, rw.cash)
    if rw.rep then
        p2.reputation = math.min(5.0, p2.reputation + rw.rep)
    end
    Audio.Play("wb_cash")
    State.Float("+¥" .. rw.cash, "amber")
    State.Toast(string.format("第 %d 日签到：%s +¥%d", p2.checkinStreak, rw.label, rw.cash))
    State.Bump(s)
    return true
end

local function needsAutoStock(s, drinks, noodles, meals)
    local st = s.p2.barStock or {}
    return s.p2.autoRestock and CafeSim.CanAutoRestock(s)
        and ((st.drinks or 0) < (drinks or 12) or (st.noodles or 0) < (noodles or 12) or (st.meals or 0) < (meals or 8))
end

local function fixedCosts(s)
    local p2 = s.p2
    local rent = 320 + ((p2.upgrades.expand or 1) >= 2 and 260 or 0)
    local wages = EsportsClub.GetDailyWage(s)
    for _, st in ipairs(p2.staff) do wages = wages + (st.wage or 120) end
    return rent, wages
end

local function operatingReserve(s)
    local rent, wages = fixedCosts(s)
    return math.max(3000, 2 * (rent + wages))
end

function CafeSim.CashReserve(s)
    local stock = 0
    if needsAutoStock(s) then stock = select(2, CafeSim.RestockQuote(s)) end
    return operatingReserve(s) + stock
end

function CafeSim.StartDay(s)
    local p2 = s.p2
    if p2.stage == "running" and p2.daily.openDay == s.day then return end
    p2.stage = "running"
    p2.minute = 9 * 60
    p2.daily = {
        openDay = s.day,
        revSeat = 0, revBar = 0, revRecharge = 0, revOther = 0,
        extIncome = p2.pendingExtIncome or 0,
        prepaid = p2.pendingOperatingCost or 0,
        costRent = 0, costWage = 0, costRepair = 0, costUtil = 0, costStock = 0, costDebt = 0,
        guests = 0, walkedAway = 0, occNow = 0, occCap = CafeSim.Capacity(s),
        bubbles = {}, complaints = {}, lastReport = p2.daily.lastReport, revDeltaPct = p2.daily.revDeltaPct or 0,
    }
    p2.pendingOperatingCost = 0
    p2.pendingExtIncome = 0
    if needsAutoStock(s) then
        local ok, cost = CafeSim.RestockAll(s, true, operatingReserve(s))
        if ok and cost then
            State.AddLog(s, "自动补货水吧花¥" .. cost)
        end
    end
    CafeSim.GenerateDailyTasks(s)
    Audio.Play("wb_click")
    State.Toast(Season.Brief(s))
    State.Bump(s)
end

function CafeSim.CollectBubble(s, bubbleId, rng)
    local bs = s.p2.daily.bubbles or {}
    for i, b in ipairs(bs) do
        if b.id == bubbleId then
            table.remove(bs, i)
            if b.kind == "coin" then
                State.AddCompanyCash(s, b.amount)
                s.p2.daily.revOther = (s.p2.daily.revOther or 0) + b.amount
                Audio.Play("wb_cash")
                State.TriggerCashFx(b.amount, (b.label or "收银") .. " +¥" .. b.amount, "company")
                State.Float((b.label or "收银") .. " +¥" .. b.amount, "amber")
                local fmt = b.toastFmt or "柜台结账收银 +¥%d"
                State.Toast(string.format(fmt, b.amount))
                State.Bump(s)
                return true, "coin"
            elseif b.kind == "mystery" then
                local generated = false
                if not s.p2.mystery then
                    generated = CafeMystery.Generate(s, rng) ~= nil
                end
                State.runtime.openBossMystery = true
                Audio.Play("wb_phone")
                State.Toast(generated and "触发店内奇案！点开排查拿悬赏" or "今日奇案已经处理过了")
                State.Bump(s)
                return true, "mystery"
            elseif b.kind == "alert" then
                local cost = math.min(math.max(0, State.GetCompanyCash(s) or 0), b.fixCost or 20)
                if cost > 0 then State.ChargeCompanyCash(s, cost) end
                recordOperatingCost(s.p2, cost)
                local cs = s.p2.daily and s.p2.daily.complaints
                if cs then
                    for ci = #cs, 1, -1 do
                        if cs[ci].title == b.title then
                            table.remove(cs, ci)
                            break
                        end
                    end
                end
                s.p2.reputation = math.min(5.0, s.p2.reputation + 0.03)
                Audio.Play("wb_click")
                State.Toast("已妥善处理「" .. b.title .. "」，口碑小涨")
                State.Bump(s)
                return true, "alert"
            end
            State.Bump(s)
            return true
        end
    end
    return false
end

function CafeSim.ResolveComplaint(s, idx, expectedTitle)
    local cs = s.p2.daily.complaints or {}
    local c = cs[idx]
    if not c or (expectedTitle and c.title ~= expectedTitle) then return false end
    table.remove(cs, idx)
    local bs = s.p2.daily and s.p2.daily.bubbles
    if bs then
        for bi = #bs, 1, -1 do
            if bs[bi].kind == "alert" and bs[bi].title == c.title then
                table.remove(bs, bi)
                break
            end
        end
    end
    local cost = math.min(math.max(0, State.GetCompanyCash(s) or 0), c.fixCost or 30)
    State.ChargeCompanyCash(s, cost)
    recordOperatingCost(s.p2, cost)
    s.p2.reputation = math.min(5.0, s.p2.reputation + 0.04)
    Audio.Play("wb_click")
    State.Toast("赔礼安抚「" .. c.title .. "」(-¥" .. cost .. "，口碑+0.04★)")
    State.Bump(s)
    return true
end

-- 到期和打烊走同一收银流程。先摘掉气泡，再入账，手点过的不会再结。
function CafeSim.SettleBubble(s, index)
    local d = s.p2.daily
    local b = table.remove(d.bubbles, index)
    if b and b.kind == "coin" and CafeSim.HasAutoCashStaff(s) then
        local amount = math.floor((b.amount or 0) * 0.85)
        State.AddCompanyCash(s, amount)
        d.revOther = (d.revOther or 0) + amount
        d.autoCash = (d.autoCash or 0) + amount
        State.Bump(s)
    end
end

function CafeSim.StepHour(s, rng)
    local p2 = s.p2
    if p2.stage ~= "running" then return end
    if (p2.daily.lastHourMinute or p2.daily.lastBookingMinute or 0) >= p2.minute then return end
    p2.daily.lastHourMinute = p2.minute
    local cap = CafeSim.Capacity(s)
    local cycle = Clock.GetCycle(s.day)
    local hr = (p2.minute // 60) % 24
    local isNight = hr >= 18 or hr < 6
    local isOvernightHr = hr >= 23 or hr < 6
    local timeWeight = (hr >= 19 and hr <= 23) and 1.25 or ((hr >= 14 and hr < 19) and 0.95 or 0.72)
    local hasXiaoliu, hasGuard = false, false
    for _, st in ipairs(p2.staff or {}) do
        if st.id == "xiaoliu_mgr" then hasXiaoliu = true
        elseif st.id == "guard_d" then hasGuard = true end
    end
    if isNight and hasXiaoliu then timeWeight = timeWeight * 1.10 end

    -- 硬件与口碑吸引力
    local periphLv = (p2.upgrades and p2.upgrades.periph) or 1
    local hwScore = p2.upgrades.pc * 0.22 + p2.upgrades.monitor * 0.14 + p2.upgrades.chair * 0.12
        + p2.upgrades.ac * 0.12 + p2.upgrades.net * 0.14 + periphLv * 0.08 + (p2.licensed and 0.25 or 0)
    local repMul = 0.55 + (p2.reputation or 3.0) * 0.22
    local promoMul = (p2.promoActive == "promo_night") and 1.18 or 1.0
    local warPenalty = ((p2.competitor or {}).priceWarDays or 0) > 0 and 0.80 or 1.0
    local okDl, dl = pcall(require, "phase1/DailyLucky")
    local dMods = (okDl and dl and s.dailyLucky) and dl.GetModifiers(s) or nil
    local dailyTraffic = (dMods and dMods.p2TrafficMul) or 1.0
    local dailyRev = (dMods and dMods.p2RevMul) or 1.0
    local ab2 = State.EnsureP2AdBuffs(s)
    local adTrafficMul = (ab2 and ab2.influencerActive) and 1.75 or 1.0
    local adBarMul = (ab2 and ab2.influencerActive) and 1.50 or 1.0

    -- 定价心理接受度与 3 细分客群需求（价格敏感弹性 + 分区独立收入）
    local hallP = isNight and p2.prices.hall.night or p2.prices.hall.day
    local esP = isNight and p2.prices.esports.night or p2.prices.esports.day
    local boP = isNight and p2.prices.booth.night or p2.prices.booth.day
    if isOvernightHr then
        local ovH = math.max(0.65, math.min(1.45, ((p2.prices.hall.overnight or 20) / 20)))
        local ovE = math.max(0.65, math.min(1.45, ((p2.prices.esports.overnight or 32) / 32)))
        local ovB = math.max(0.65, math.min(1.45, ((p2.prices.booth.overnight or 50) / 50)))
        hallP, esP, boP = hallP * ovH, esP * ovE, boP * ovB
    end
    local hallCap, espCap, boothCap = CafeSim.ZoneCapacities(s)

    local halo = EsportsClub.GetCafeHalo(s)
    local haloTraffic = (halo and halo.trafficMul) or 1.0
    local baseDemand = cap * 0.44 * timeWeight * cycle.traffic * repMul * (0.7 + hwScore * 0.35) * promoMul * warPenalty * dailyTraffic * adTrafficMul * haloTraffic
    if isNight and p2.zones and p2.zones.lounge then baseDemand = baseDemand * 1.25 end
    if p2.policyBrickFriendly then baseDemand = baseDemand + 3 end

    local function calcAccept(p, maxW)
        if p <= maxW then
            return math.min(1.24, 1.0 + math.max(0, (maxW - p) * 0.045))
        end
        return math.max(0.18, 1.0 - (p - maxW) * 0.14)
    end
    local willing = CafeSim.GetWillingPrices(s)
    local maxWHall = willing.hall
    local maxWEsp  = willing.esports
    local maxWBo   = willing.booth

    local dHall = baseDemand * 0.56 * calcAccept(hallP, maxWHall)
    local dEsp  = baseDemand * 0.30 * calcAccept(esP, maxWEsp)
    local dBo   = baseDemand * 0.14 * calcAccept(boP, maxWBo)

    local held, group, arrivals, packageCash = Regulars.Step(s, hr, hallCap, rng)
    local sHall = math.min(hallCap - held, math.floor(dHall))
    local sEsp  = math.min(espCap, math.floor(dEsp))
    local sBo   = math.min(boothCap, math.floor(dBo))
    local demand = math.floor(dHall + dEsp + dBo + 0.5)
    -- 未接到的版本客不算走客，保留正常定价和包场优先级。
    local walked = math.max(0, demand - sHall - sEsp - sBo)
    local game = Season.Today(s)
    if game.zone == "hall" then
        sHall = sHall + Season.Fill(s, hallCap - held, sHall, calcAccept(hallP, maxWHall))
    else
        sEsp = sEsp + Season.Fill(s, espCap, sEsp, calcAccept(esP, maxWEsp))
    end
    local walkIns = sHall + sEsp + sBo
    local seated = walkIns + group
    local newGuests = arrivals + math.max(walkIns > 0 and 1 or 0, math.floor(walkIns * 0.35))
    p2.daily.occNow = seated
    p2.daily.guests = (p2.daily.guests or 0) + newGuests
    p2.daily.walkedAway = (p2.daily.walkedAway or 0) + walked
    s.p2.totalGuestsP2 = (s.p2.totalGuestsP2 or 0) + newGuests

    -- 分区座位营业额 + 员工低能力漏单风控 + 会员负债核销
    local revHall = sHall * hallP
    local revEsp  = sEsp * esP * (p2.zones.fiveStack and 1.10 or 1.0)
    local revBo   = sBo * boP
    p2.daily.zoneRev = p2.daily.zoneRev or { hall = 0, esports = 0, booth = 0 }
    p2.daily.zoneRev.hall = (p2.daily.zoneRev.hall or 0) + revHall + packageCash
    p2.daily.zoneRev.esports = (p2.daily.zoneRev.esports or 0) + revEsp
    p2.daily.zoneRev.booth = (p2.daily.zoneRev.booth or 0) + revBo

    local seatIncome = revHall + revEsp + revBo
    local hasWeakStaff = false
    for _, st in ipairs(p2.staff or {}) do
        if (st.skill or 80) < 75 then hasWeakStaff = true; break end
    end
    local skimChance = hasXiaoliu and 0.008 or 0.08
    if hasWeakStaff and seatIncome > 0 and rng and rng:Next() < skimChance then
        local skim = math.floor(seatIncome * 0.10)
        if skim > 0 then
            seatIncome = math.max(0, seatIncome - skim)
            State.AddLog(s, string.format("收银核算微差 -¥%d（建议升级熟手员工）", skim))
        end
    end
    local liabilityUsed = 0
    if (p2.memberLiability or 0) > 0 then
        liabilityUsed = math.min(p2.memberLiability, math.floor(seatIncome * 0.18))
        p2.memberLiability = p2.memberLiability - liabilityUsed
    end
    local cashSeat = math.max(0, seatIncome - liabilityUsed)
    local brandLv = math.max(0, math.floor((p2.expansion and p2.expansion.brandLv) or 0))
    local brandMul = (1.0 + brandLv * 0.04) * dailyRev
    -- 团体协议价不重复享受品牌倍率，也不抵扣散客的会员余额。
    cashSeat = math.floor(cashSeat * brandMul + 0.5) + packageCash
    State.AddCompanyCash(s, cashSeat)
    p2.daily.revSeat = (p2.daily.revSeat or 0) + cashSeat

    -- 水吧消耗（高毛利）
    local barRate = p2.zones.bar and 0.45 or 0.25
    for _, st in ipairs(p2.staff) do
        if st.id == "barista_c" then barRate = barRate + 0.12 end
    end
    barRate = barRate * adBarMul
    local barSales = 0
    local dNeed = math.floor(seated * barRate * 0.5)
    local nNeed = math.floor(seated * barRate * (isNight and 0.35 or 0.18))
    local kitchenMul = 1.0 + ((p2.upgrades and p2.upgrades.kitchen) or 0) * 0.14
    local mNeed = math.floor(seated * barRate * 0.12 * kitchenMul)
    -- 营业中只在本小时即将缺货时进一批，不到收摊盲目补满。
    if needsAutoStock(s, dNeed, nNeed, mNeed) then
        CafeSim.RestockAll(s, true, operatingReserve(s))
    end
    local dSold = math.min(p2.barStock.drinks or 0, dNeed)
    p2.barStock.drinks = (p2.barStock.drinks or 0) - dSold
    barSales = barSales + dSold * 5.5

    local nSold = math.min(p2.barStock.noodles or 0, nNeed)
    p2.barStock.noodles = (p2.barStock.noodles or 0) - nSold
    barSales = barSales + nSold * 8.5

    local mSold = math.min(p2.barStock.meals or 0, mNeed)
    p2.barStock.meals = (p2.barStock.meals or 0) - mSold
    barSales = math.floor((barSales + mSold * 16) * brandMul + 0.5)

    State.AddCompanyCash(s, barSales)
    p2.daily.revBar = (p2.daily.revBar or 0) + barSales

    -- 场景互动气泡生成（前台买单气泡 / 神秘奇案气泡 / 投诉气泡）
    local bs = p2.daily.bubbles
    if #bs < 4 and rng and rng:Next() < 0.72 then
        local sp = rng:Pick(BUBBLE_SPOTS)
        local r = rng:Next()
        local id = (s.day * 1000) + hr * 10 + (#bs + 1)
        local hasMysteryB = false
        for _, xb in ipairs(bs) do
            if xb.kind == "mystery" then hasMysteryB = true; break end
        end
        local baseAlertR = (p2.upgrades.pc <= 1 and 0.24 or 0.13) * (hasGuard and 0.35 or 1.0)
        if r < baseAlertR then
            local topic = rng:Pick(COMPLAINT_TOPICS)
            bs[#bs + 1] = { id = id, x = sp.x, y = sp.y, kind = "alert", title = topic.title, fixCost = topic.fixCost, ttl = 14 }
            p2.daily.complaints[#p2.daily.complaints + 1] = { title = topic.title, fixCost = topic.fixCost, repHit = topic.repHit, need = topic.need }
        elseif (not p2.mystery) and (not hasMysteryB) and r < 0.36 then
            bs[#bs + 1] = { id = id, x = sp.x, y = sp.y, kind = "mystery", label = "奇案", title = "奇案线索", ttl = 18 }
        else
            local tp = rng:Pick(CASH_BUBBLE_TOPICS)
            local payAmt = math.floor(18 + rng:Next() * 48)
            bs[#bs + 1] = { id = id, x = sp.x, y = sp.y, kind = "coin", label = tp.label, toastFmt = tp.toast, amount = payAmt, ttl = 16 }
        end
    end

    CafeSim.AutoResolveStaffNeeds(s)
    CafeSim.UpdateTasks(s)
    State.Bump(s)
end

function CafeSim.FinishDay(s, rng)
    local p2 = s.p2
    local d = p2.daily
    if p2.stage ~= "running" then return d.lastReport end

    for i = #(d.bubbles or {}), 1, -1 do CafeSim.SettleBubble(s, i) end
    local game, phase = Season.Today(s)
    local rushNote = string.format("%s%s · 加座%d小时", game.name, phase.name, d.rushHours or 0)
    if (d.autoCash or 0) > 0 then rushNote = rushNote .. " · 代收¥" .. d.autoCash end

    -- 扩张与政策被动收入
    local passive = 0
    local ex = p2.expansion or {}
    local brandLv = math.max(0, math.floor(ex.brandLv or 0))
    if p2.policyAbiaoDesk then passive = passive + 350 end
    if p2.competitor and p2.competitor.acquired then passive = passive + 2200 end
    local extraBr = math.max(0, (ex.branches or 1) - 1)
    if extraBr > 0 then
        local coreBr = math.min(4, extraBr)
        local empireBr = math.max(0, extraBr - 4)
        passive = passive + coreBr * (1950 + brandLv * 250) + empireBr * (2600 + brandLv * 250)
    end
    if ex.esportsHotel then passive = passive + 2400 end
    if ex.studioBranch then passive = passive + 1100 end
    local halo = EsportsClub.GetCafeHalo(s)
    if halo and (halo.sponsorDaily or 0) > 0 then
        passive = passive + halo.sponsorDaily
    end
    State.AddCompanyCash(s, passive)
    -- 任务奖金已在达标时入账，打烊再并入营收，避免奖金触发营业额任务。
    d.revOther = (d.revOther or 0) + passive + (d.taskBonus or 0)

    -- 每日固定支出：房租摊销 + 工资(含职业战队日薪) + 维修 + 水电 + 老王分成
    local rent, wages = fixedCosts(s)
    local failRate = (p2.upgrades.pc == 1) and 0.04 or 0.015
    if (p2.upgrades.diskless or 1) >= 2 then failRate = failRate * 0.4 end
    for _, st in ipairs(p2.staff) do
        if st.id == "tech_b" then failRate = failRate * 0.5 end
    end
    local repair = math.floor(CafeSim.Capacity(s) * failRate * 140)
    local util = math.floor(140 + (d.occNow or 10) * 6 + (p2.upgrades.ac >= 2 and 60 or 30))

    local totalCost = rent + wages + repair + util
    d.costRent, d.costWage, d.costRepair, d.costUtil = rent, wages, repair, util
    State.ChargeCompanyCash(s, totalCost)
    -- 进货、营销、客诉在操作时已扣款，日结只计入损益。
    totalCost = totalCost + (d.prepaid or d.costStock or 0)

    local grossRev = (d.revSeat or 0) + (d.revBar or 0) + (d.revOther or 0)
    local netProfit = grossRev - totalCost

    -- 未满 100% 股权时，老王按未持股比例与当前话语权抽成今日营业净利
    local ownerCut = 0
    local sharePct = (s.pandian and s.pandian.sharePct) or 100
    local cutRate = PanDian.GetLaoWangCutRate(s)
    if cutRate > 0 and netProfit > 0 then
        ownerCut = math.floor(netProfit * cutRate)
        State.ChargeCompanyCash(s, ownerCut)
    end
    d.costOwnerCut = ownerCut
    d.costDebt = ownerCut

    -- 口碑计算（硬件 + 未处理投诉 + 走客惩罚）
    local repDelta = 0.02
    if p2.licensed then repDelta = repDelta + 0.03 end
    if p2.zones.stream then repDelta = repDelta + 0.03 end
    if p2.promoActive == "promo_local" then repDelta = repDelta + 0.08 end
    if ((p2.competitor or {}).reviewAttackDays or 0) > 0 then
        local hasGuardDay = false
        for _, st in ipairs(p2.staff or {}) do if st.id == "guard_d" then hasGuardDay = true; break end end
        repDelta = repDelta - (hasGuardDay and 0.02 or 0.05)
    end
    for _, st in ipairs(p2.staff or {}) do
        if st.id == "xiaoliu_mgr" then repDelta = repDelta + 0.02; break end
    end
    local unresolved = #(d.complaints or {})
    if unresolved > 0 then repDelta = repDelta - unresolved * 0.03 end
    if (d.walkedAway or 0) > 15 then repDelta = repDelta - 0.04 end
    p2.reputation = math.max(1.0, math.min(5.0, math.floor((p2.reputation + repDelta) * 100 + 0.5) / 100))

    if p2.reputation >= 4.5 then s.achievements.clean_house = true end

    local prevRev = (d.lastReport and d.lastReport.grossRev) or grossRev
    local pct = (prevRev > 0) and math.floor(((grossRev - prevRev) / prevRev) * 100 + 0.5) or 12
    d.revDeltaPct = pct
    p2.totalRevP2 = (p2.totalRevP2 or 0) + grossRev
    CafeSim.GainXP(s, math.max(40, math.floor(grossRev / 35)))

    -- 周期buff递减
    if (p2.licenseDays or 0) > 0 then
        p2.licenseDays = p2.licenseDays - 1
        if p2.licenseDays <= 0 then p2.licensed = false end
    end
    if (p2.promoDays or 0) > 0 then
        p2.promoDays = p2.promoDays - 1
        if p2.promoDays <= 0 then p2.promoActive = nil end
    end
    if (p2.promoRechargeCd or 0) > 0 then
        p2.promoRechargeCd = p2.promoRechargeCd - 1
        if p2.promoRechargeCd <= 0 then p2.promoRecharge = false end
    end

    p2.stage = "report"
    p2.cafeDay = (p2.cafeDay or 1) + 1
    s.day = (s.day or 1) + 1
    local ab2End = State.EnsureP2AdBuffs(s)
    if ab2End then ab2End.influencerActive = false end

    -- 股份制每 5 天分红核算 + 每日网吧估值缓涨 + 每日早报刷新
    local managerPay = Finance.PayManager(s, netProfit - ownerCut)
    local retainedProfit = netProfit - ownerCut - managerPay
    local divPaid, divAmt = PanDian.OnDayPassed(s, retainedProfit, rng)
    PanDian.TickDailyValuation(s, rng)
    EsportsClub.OnDayPassed(s)
    local okDl2, dl2 = pcall(require, "phase1/DailyLucky")
    if okDl2 and dl2 then
        dl2.OnMorning(s, rng)
        State.runtime.pendingMorningNotice = { day = s.day or 1 }
    end
    State.RecordAssetSnapshot(s)

    d.lastReport = {
        rushNote = rushNote,
        regularNote = d.regularNote,
        cafeDay = p2.cafeDay - 1,
        grossRev = math.floor(grossRev),
        revSeat = math.floor(d.revSeat or 0),
        revBar = math.floor(d.revBar or 0),
        revRecharge = math.floor(d.revRecharge or 0),
        revOther = math.floor(d.revOther or 0),
        extIncome = math.floor(d.extIncome or 0),
        totalCost = math.floor(totalCost + ownerCut + managerPay),
        managerPay = managerPay,
        ownerCut = math.floor(ownerCut),
        netProfit = math.floor(retainedProfit),
        memberLiability = math.floor(p2.memberLiability or 0),
        debtLeft = math.floor(s.pandian.debtLeft or 0),
        sharePct = math.floor(sharePct),
        dividendPaid = math.floor(divPaid and (divAmt or 0) or 0),
        dividendDaysLeft = math.max(1, PanDian.DIVIDEND_CYCLE_DAYS - ((s.pandian and s.pandian.dividendDays) or 0)),
        guests = d.guests or 0,
        walkedAway = d.walkedAway or 0,
        rep = p2.reputation,
        repDelta = repDelta,
    }
    -- 保留最近 7 天日报，供日报弹窗翻页与迷你柱状图回看趋势
    p2.reportHistory = p2.reportHistory or {}
    table.insert(p2.reportHistory, d.lastReport)
    while #p2.reportHistory > 7 do table.remove(p2.reportHistory, 1) end

    -- 现金健康度：转负时给 2 天欠费宽限期并预警，避免玩家毫无防备直接进破产结局
    if State.GetCompanyCash(s) < 0 then
        p2.overdraftDays = (p2.overdraftDays or 0) + 1
        if p2.overdraftDays <= 2 then
            local left = 3 - p2.overdraftDays
            State.Toast(string.format("资金已透支 ¥%d！%s", math.floor(-State.GetCompanyCash(s)),
                left > 0 and ("还剩 " .. left .. " 个营业日筹钱，否则将被清退") or "明日再不还清将被清退"))
            State.AddLog(s, string.format("资金透支 ¥%d（宽限第%d天）", math.floor(-State.GetCompanyCash(s)), p2.overdraftDays))
            Audio.Play("wb_alert")
        end
    else
        if (p2.overdraftDays or 0) > 0 then
            State.Toast("欠费已还清，恢复正常经营")
            State.AddLog(s, "欠费结清，恢复宽限")
        end
        p2.overdraftDays = 0
    end
    -- 现金偏低（但仍为正）提前提示，让玩家有时间调整定价/裁员
    if State.GetCompanyCash(s) >= 0 and State.GetCompanyCash(s) < 300 and p2.cafeDay >= 2 then
        State.Toast(string.format("账面仅剩 ¥%d，注意控制成本", math.floor(State.GetCompanyCash(s))))
    end
    local Expansion = require("phase2/Expansion")
    if Expansion.CheckGraduation(s, SaveService and SaveService.prefs) then
        if SaveService and SaveService.SavePrefs then SaveService.SavePrefs() end
    end
    Audio.Play("wb_cash")
    State.Bump(s)
    return d.lastReport
end

return CafeSim
