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
        openLabel = yes, closeLabel = "暂不", duration = 22,
        action = action, data = data, cooldownAfter = cooldown or 28,
    }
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
        local candidateCost = 0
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
                if gain > candidateCost and (s.cash or 0) >= fee then
                    bestCandidate = candidate
                    candidateCost = gain
                end
            end
        end
        if activeStaff == 0 and bestCandidate then
            local candidate = bestCandidate
            local isFree = candidate.id == "suwanqing_mgr" and p2.suwanqingRetained
            local fee = isFree and 0 or candidate.wage * 2
            local expectedNet = State.EstimateP2DailyNet(s, { hireId = candidate.id })
            add(make("first_staff", "首日上岗", "聘用「" .. candidate.name .. "」吗？", string.format("将支付一次性¥%d，日薪¥%d；预计日净收益¥%d→¥%d。", fee, candidate.wage, baseNet, expectedNet), "Textures/ui_hd/icons/cafe/team.jpg", "聘用 -¥" .. fee, "hire_staff", { id = candidate.id, fee = fee }))
        end
        add(make("open_shop", "开门提醒", "今天开门营业吗？", "点确定就开始营业；员工工资会在打烊时结算。", "Textures/ui_hd/icons/cafe/open.jpg", "开门营业", "open_day"))
    elseif p2.stage == "report" then
        add(make("next_day", "日报结算", "确认收账，开始下一天？", "今天的日报已结算；点确定进入下一营业日。", "Textures/ui_hd/icons/cafe/report.jpg", "确认收账", "next_day"))
    elseif p2.stage == "running" then
        if CafeSim.CanClaimCheckinToday(s) then
            local streak = (p2.checkinStreak or 0) % 7 + 1
            local reward = P2Data.CHECKIN_REWARDS[streak] or P2Data.CHECKIN_REWARDS[1]
            add(make("checkin", "每日签到", "免费领取今日签到奖励？", reward.label .. " · 立即到账 +¥" .. tostring(reward.cash) .. (reward.rep and "，口碑+0.05★" or ""), "Textures/ui_hd/icons/cafe/checkin.jpg", "领取 +¥" .. tostring(reward.cash), "checkin"))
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
            add(make("collect_cash", "前台收银", "收下顾客已经付的账吗？", string.format("目前有 %d 笔收银气泡，合计 ¥%d；点确定一次收齐。", #coinIds, total), "Textures/ui_hd/icons/cafe/cashdesk.jpg", "一键收款 ¥" .. total, "collect_cash", coinIds))
        end

        local complaint = p2.daily and p2.daily.complaints and p2.daily.complaints[1]
        if complaint and CafeSim.CanStaffResolveNeed(s, complaint.need) then
            -- 员工会自动消除此类需求，不提示玩家重复付费处理。
        elseif complaint then
            local cost = math.min(math.max(0, s.cash or 0), complaint.fixCost or 30)
            local overdue = p2.minute >= 23 * 60
            local title = overdue and "投诉还没处理；要支付安抚费吗？" or "要现在处理这条投诉吗？"
            local outcome = overdue and "现在处理可避免打烊口碑损失。" or "处理后口碑+0.04★。"
            add(make("resolve_complaint", "投诉待处理", title,
                string.format("%s · 支付 ¥%d，%s", complaint.title or "顾客不满", cost, outcome),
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
            if short and p2.minute < 23 * 60 then
                local canBuy, cost, count, refillAll = CafeSim.RestockQuote(s)
                local text = canBuy and (refillAll
                    and string.format("今天水吧已补齐；如需备明天的货，一键购入 3 类货物需 ¥%d。", cost)
                    or string.format("今天水吧已补齐；如需备明天的货，一键补齐 %d 类商品需 ¥%d。", count, cost))
                    or string.format("补齐 %d 类货架需 ¥%d；当前现金不足，暂不能补货。", count, cost)
                add(make("restock", "明日备货", "要提前备好明天的水吧货吗？", text, "Textures/ui_hd/icons/cafe/restock.jpg", canBuy and ("备货 -¥" .. cost) or "资金不足", "restock", { canBuy = canBuy }, 36))
            end
        end
    end

    if #offers == 0 then return nil end
    local idx = ((math.max(1, math.floor(sequence or 1)) - 1) % #offers) + 1
    return offers[idx]
end

function CafeGuidance.Resolve(s, guide, rng)
    if not s or not guide then return false end
    if guide.action == "hire_staff" and guide.data and s.p2.stage == "prep" then
        for _, candidate in ipairs(P2Data.STAFF_CANDIDATES) do
            if candidate.id == guide.data.id then
                if (s.cash or 0) < (guide.data.fee or 0) then
                    State.Toast("现金不足，暂时不能聘用这位员工")
                    return false
                end
                return CafeSim.HireStaff(s, candidate.id)
            end
        end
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
        local collected = false
        for _, id in ipairs(guide.data or {}) do
            if id and id <= ((s.day or 1) * 10000 + (s.p2.minute or 0) * 10) then
                collected = CafeSim.CollectBubble(s, id, rng) or collected
            end
        end
        return collected
    elseif guide.action == "resolve_complaint" and guide.data and guide.data.cost and s.p2.stage == "running" then
        local complaints = s.p2.daily and s.p2.daily.complaints or {}
        for index, complaint in ipairs(complaints) do
            if complaint.title == guide.data.title then
                return CafeSim.ResolveComplaint(s, index, complaint.title)
            end
        end
        if (s.cash or 0) < guide.data.cost then return false end
        s.p2.daily = s.p2.daily or { complaints = {}, bubbles = {} }
        s.p2.daily.complaints = s.p2.daily.complaints or {}
        s.p2.daily.complaints[#s.p2.daily.complaints + 1] = {
            title = guide.data.title, fixCost = guide.data.cost, repHit = 0,
        }
        return CafeSim.ResolveComplaint(s, #s.p2.daily.complaints, guide.data.title)
    elseif guide.action == "restock" and guide.data and guide.data.canBuy and s.p2.stage == "running" then
        return CafeSim.RestockAll(s)
    end
    return false
end

return CafeGuidance
