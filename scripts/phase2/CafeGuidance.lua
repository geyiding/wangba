-- 二阶段右下角只推送无需分析的明确动作；定价、用人、调查等策略入口留给玩家主动操作。
local CafeGuidance = {}
local State = require("core/State")
local CafeSim = require("phase2/CafeSim")
local P2Data = require("config/Phase2Data")

local function make(key, tag, title, sub, icon, yes, action, data, cooldown)
    return {
        key = key, kind = "hint", priority = 4,
        dedupeKey = "p2_guidance:" .. key,
        tag = tag, title = title, sub = sub, icon = icon,
        openLabel = yes, closeLabel = "暂不", duration = 18,
        action = action, data = data, cooldownAfter = cooldown or 16,
    }
end

local function findCheckinReward(streak)
    for _, rw in ipairs(P2Data.CHECKIN_REWARDS) do
        if rw.day == streak then return rw end
    end
    return P2Data.CHECKIN_REWARDS[1]
end

function CafeGuidance.Make(s, sequence, seen)
    if not s or s.phase ~= 2 or not s.p2 then return nil end
    local p2 = s.p2
    local offers = {}
    local function add(card)
        if card and not (seen and seen[card.key]) then offers[#offers + 1] = card end
    end

    if p2.stage == "prep" then
        local activeStaff = #(p2.staff or {})
        local baseNet = State.EstimateP2DailyNet(s)
        local bestGain = 0
        local bestCandidate
        for _, candidate in ipairs(P2Data.STAFF_CANDIDATES) do
            local alreadyHired = false
            for _, member in ipairs(p2.staff or {}) do
                if member.id == candidate.id then alreadyHired = true; break end
            end
            if not alreadyHired then
                local isFree = candidate.id == "suwanqing_mgr" and p2.suwanqingRetained
                local fee = isFree and 0 or candidate.wage * 2
                local nextNet = State.EstimateP2DailyNet(s, { hireId = candidate.id })
                local gain = nextNet - baseNet
                if (gain > bestGain or (isFree and not bestCandidate)) and (s.cash or 0) >= fee then
                    bestCandidate = candidate
                    bestGain = gain
                end
            end
        end
        if activeStaff == 0 and bestCandidate then
            local candidate = bestCandidate
            local isFree = candidate.id == "suwanqing_mgr" and p2.suwanqingRetained
            local fee = isFree and 0 or candidate.wage * 2
            local realWage = isFree and 0 or candidate.wage
            local expectedNet = State.EstimateP2DailyNet(s, { hireId = candidate.id })
            local title = isFree and ("留任" .. candidate.name .. "？") or ("聘用" .. candidate.name .. "？")
            local sub = isFree
                and string.format("0入职0日薪 · 日净¥%d→¥%d", baseNet, expectedNet)
                or string.format("入¥%d日¥%d · 净¥%d→¥%d", fee, realWage, baseNet, expectedNet)
            local yes = isFree and "免费上岗" or ("聘用 -¥" .. fee)
            add(make("first_staff", "首日上岗", title, sub, "Textures/ui_hd/icons/cafe/team.jpg", yes, "hire_staff", { id = candidate.id, fee = fee }))
        end
        add(make("open_shop", "开门提醒", "今天开门营业吗？", "确定即刻迎客，日薪打烊结算", "Textures/ui_hd/icons/cafe/open.jpg", "开门营业", "open_day"))
    elseif p2.stage == "report" then
        add(make("next_day", "日报结算", "确认收账开启新一天？", "今日日报已结，点确定进次日", "Textures/ui_hd/icons/cafe/report.jpg", "确认收账", "next_day"))
    elseif p2.stage == "running" then
        if CafeSim.CanClaimCheckinToday(s) then
            local streak = (p2.checkinStreak or 0) % 7 + 1
            local reward = findCheckinReward(streak)
            local repTxt = reward.rep and string.format(" 口碑+%.2f★", reward.rep) or ""
            add(make("checkin", "每日签到", "领取今日免费签到？",
                string.format("%s +¥%d%s", reward.label, reward.cash, repTxt),
                "Textures/ui_hd/icons/cafe/checkin.jpg", "领取 +¥" .. tostring(reward.cash), "checkin"))
        end

        local bubbles = (p2.daily and p2.daily.bubbles) or {}
        local coinIds, total = {}, 0
        for _, bubble in ipairs(bubbles) do
            if bubble.kind == "coin" then
                coinIds[#coinIds + 1] = bubble.id
                total = total + (bubble.amount or 0)
            end
        end
        if #coinIds > 0 then
            add(make("collect_cash", "前台收银", string.format("一键收银 ¥%d？", total),
                string.format("现有%d笔收银气泡，一次收齐", #coinIds),
                "Textures/ui_hd/icons/cafe/cashdesk.jpg", "收款 +¥" .. total, "collect_cash", coinIds))
        end

        local complaint = p2.daily and p2.daily.complaints and p2.daily.complaints[1]
        if complaint and CafeSim.CanStaffResolveNeed(s, complaint.need) then
            -- 员工会自动消除此类需求，不提示玩家重复付费处理。
        elseif complaint then
            local cost = math.min(math.max(0, s.cash or 0), complaint.fixCost or 30)
            local overdue = (p2.minute or 0) >= 23 * 60
            local title = overdue and "尽快安抚顾客投诉？" or "处理当前顾客投诉？"
            add(make("resolve_complaint", "投诉待处理", title,
                string.format("%s · 花¥%d 口碑+0.04★", complaint.title or "顾客不满", cost),
                "Textures/ui_hd/icons/cafe/complaint.jpg", "处理 -¥" .. cost,
                "resolve_complaint", { title = complaint.title, cost = cost }))
        end

        local autoStaff = CafeSim.CanAutoRestock(s)
        if autoStaff and p2.autoRestock then
            -- 低库存会在开门时自动补货；不重复提示玩家手动进货。
        else
            local short = false
            for _, good in ipairs(P2Data.BAR_GOODS) do
                if ((p2.barStock or {})[good.key] or 0) < 8 then short = true; break end
            end
            if short and (p2.minute or 0) < 23 * 60 then
                local canBuy, cost, count = CafeSim.RestockQuote(s)
                if canBuy then
                    add(make("restock", "水吧备货", "水吧补货 -¥" .. cost,
                        string.format("9折补齐%d类缺货商品，防断供", count),
                        "Textures/ui_hd/icons/cafe/restock.jpg", "补货 -¥" .. cost,
                        "restock", { canBuy = true }, 22))
                end
            end
        end
    end

    if #offers == 0 then return nil end
    local idx = ((math.max(1, math.floor(sequence or 1)) - 1) % #offers) + 1
    return offers[idx]
end

function CafeGuidance.Resolve(s, guide, rng)
    if not s or not s.p2 or not guide then return false end
    if guide.action == "hire_staff" and guide.data and s.p2.stage == "prep" then
        for _, candidate in ipairs(P2Data.STAFF_CANDIDATES) do
            if candidate.id == guide.data.id then
                return CafeSim.HireStaff(s, candidate.id)
            end
        end
        return false
    elseif guide.action == "open_day" and s.p2.stage == "prep" then
        CafeSim.StartDay(s)
        return true
    elseif guide.action == "next_day" and s.p2.stage == "report" then
        s.p2.stage = "prep"
        s.p2.minute = 9 * 60
        State.Bump(s)
        return true
    elseif guide.action == "checkin" and s.p2.stage == "running" then
        return CafeSim.ClaimCheckin(s)
    elseif guide.action == "collect_cash" and s.p2.stage == "running" then
        local wanted = {}
        for _, id in ipairs(guide.data or {}) do wanted[id] = true end
        local toCollect = {}
        for _, b in ipairs((s.p2.daily and s.p2.daily.bubbles) or {}) do
            if b.kind == "coin" and wanted[b.id] then
                toCollect[#toCollect + 1] = b.id
            end
        end
        local collected = false
        for _, id in ipairs(toCollect) do
            collected = CafeSim.CollectBubble(s, id, rng) or collected
        end
        if not collected then State.Toast("当前收银气泡已收完") end
        return collected
    elseif guide.action == "resolve_complaint" and guide.data and guide.data.title and s.p2.stage == "running" then
        local complaints = (s.p2.daily and s.p2.daily.complaints) or {}
        for index, complaint in ipairs(complaints) do
            if complaint.title == guide.data.title then
                return CafeSim.ResolveComplaint(s, index, complaint.title)
            end
        end
        State.Toast("该投诉已处理或已结束")
        return false
    elseif guide.action == "restock" and s.p2.stage == "running" then
        return CafeSim.RestockAll(s)
    end
    return false
end

return CafeGuidance
