-- ============================================================================
-- Studio: 极速网吧「VIP包厢打金工作室」（双层好感门槛 · 小弟进包厢挂机产菜 · 一键收菜）
--   * 定位：网吧内生态进阶副业——需先招募 >= 3 名小弟且其中 >= 3 人好感 >= 85，
--           向老王付押金 ¥12000 包下 VIP 联排包厢开启！自己腾出手去做高价值副业，
--           终极主线依然是攒钱入股极速网吧进入第二阶段！
-- ============================================================================
local State = require("core/State")
local Crew = require("phase1/Crew")
local Audio = require("core/AudioService")
local GameAlgoService = require("core/GameAlgoService")

local Studio = {}

Studio.MIN_CREW = 3
Studio.MIN_MEMBER_TRUST = 85
Studio.MIN_FAME = 50
Studio.BOOTH_DEPOSIT = 12000
Studio.SEAT_PRICE = 4200
Studio.PC_PRICE = Studio.SEAT_PRICE -- 兼容别名
Studio.MAX_SEATS = 5
Studio.MAX_PCS = Studio.MAX_SEATS   -- 兼容别名
Studio.FEED_COST_PER_SEAT = 10
Studio.VAULT_CAP_HOURS = 24

function Studio.Ensure(s)
    if not s then return nil end
    s.studio = s.studio or {
        unlocked = false,
        seats = 0,
        pcs = 0,
        assignedIds = {},
        workers = {},
        vaultCash = 0,
        vaultHours = 0,
        moraleBuffHours = 0,
        spreadAccounts = false,
        dailyFeed = true,
        totalEarned = 0,
        lastReport = nil,
    }
    local st = s.studio
    st.unlocked = (st.unlocked == true)
    st.seats = st.seats or st.pcs or 0
    if st.unlocked and st.seats < Studio.MIN_CREW then
        st.seats = Studio.MIN_CREW
    end
    st.seats = math.min(Studio.MAX_SEATS, math.max(0, st.seats))
    st.pcs = st.seats
    st.assignedIds = st.assignedIds or {}
    st.workers = st.workers or {}
    st.vaultCash = st.vaultCash or 0
    st.vaultHours = st.vaultHours or 0
    st.moraleBuffHours = st.moraleBuffHours or 0
    st.spreadAccounts = (st.spreadAccounts == true)
    st.totalEarned = st.totalEarned or 0
    return st
end

local function isAssigned(st, memberId)
    for _, id in ipairs(st.assignedIds or {}) do
        if id == memberId then return true end
    end
    return false
end

function Studio.GetEligibility(s)
    local st = Studio.Ensure(s)
    local members = s and s.p1 and Crew.GetMembers(s) or {}
    local eliteMembers = {}
    local memberRows = {}
    for _, m in ipairs(members) do
        local tr = math.floor(Crew.GetCandidateTrust(s, m.id) + 0.5)
        local okTr = (tr >= Studio.MIN_MEMBER_TRUST)
        local inB = st and isAssigned(st, m.id) or false
        if okTr then
            eliteMembers[#eliteMembers + 1] = m
        end
        memberRows[#memberRows + 1] = {
            member = m,
            trust = tr,
            trustOk = okTr,
            inBooth = inB,
        }
    end
    local crewCount = #members
    local eliteCount = #eliteMembers
    local fameVal = State.GetFame(s)
    local fameOk = fameVal >= Studio.MIN_FAME
    local cash = (s and s.cash) or 0
    local cashOk = cash >= Studio.BOOTH_DEPOSIT
    local canUnlock = (st ~= nil) and (not st.unlocked)
        and (crewCount >= Studio.MIN_CREW)
        and (eliteCount >= Studio.MIN_CREW)
        and fameOk
        and cashOk

    local reason
    if st and st.unlocked then
        reason = "包厢工作室已开启"
    elseif crewCount < Studio.MIN_CREW then
        reason = string.format("需先招募 %d 名小弟（当前 %d/%d）", Studio.MIN_CREW, crewCount, Studio.MIN_CREW)
    elseif eliteCount < Studio.MIN_CREW then
        reason = string.format("需 %d 名铁杆小弟好感≥%d（当前 %d/%d）", Studio.MIN_CREW, Studio.MIN_MEMBER_TRUST, eliteCount, Studio.MIN_CREW)
    elseif not fameOk then
        reason = string.format("包下VIP包厢需名气≥%d（当前 %d）", Studio.MIN_FAME, fameVal)
    elseif not cashOk then
        reason = string.format("向老王包VIP包厢需押金 ¥%d", Studio.BOOTH_DEPOSIT)
    else
        reason = "条件齐备！包下VIP包厢自动产币收菜"
    end

    return {
        crewCount = crewCount,
        needCrew = Studio.MIN_CREW,
        eliteCount = eliteCount,
        eliteMembers = eliteMembers,
        memberRows = memberRows,
        needTrust = Studio.MIN_MEMBER_TRUST,
        deposit = Studio.BOOTH_DEPOSIT,
        cashOk = cashOk,
        canUnlock = canUnlock,
        reason = reason,
    }
end

function Studio.UnlockBooth(s)
    local st = Studio.Ensure(s)
    if not st or not s.p1 then return false, "数据异常" end
    if st.unlocked then
        State.Toast("VIP包厢打金工作室已在运行中")
        return false, "已开启"
    end
    local elig = Studio.GetEligibility(s)
    if not elig.canUnlock then
        State.Toast(elig.reason or "暂未达到开包厢条件")
        return false, elig.reason
    end

    s.cash = s.cash - Studio.BOOTH_DEPOSIT
    State.RecordExpense(s, Studio.BOOTH_DEPOSIT, "invest")
    st.unlocked = true
    GameAlgoService.GlobalPoint(GameAlgoService.GLOBAL_POINTS.OPEN_STUDIO)
    st.seats = Studio.MIN_CREW
    st.pcs = st.seats
    st.assignedIds = {}
    for i = 1, math.min(st.seats, #elig.eliteMembers) do
        st.assignedIds[#st.assignedIds + 1] = elig.eliteMembers[i].id
    end
    s.achievements = s.achievements or {}
    s.achievements.studio_boss = true
    local okCol, Collection = pcall(require, "phase1/Collection")
    if okCol and Collection and Collection.Record then
        Collection.Record(s, "st_studio", Studio.BOOTH_DEPOSIT)
    end

    Audio.Play("wb_bigdrop")
    State.Float("包厢工作室开工!", "gold")
    State.Toast(string.format("花¥%d包下网吧VIP联排包厢！%d位铁杆兄弟已入驻挂机产菜！", Studio.BOOTH_DEPOSIT, #st.assignedIds))
    State.AddLog(s, string.format("包下网吧VIP包厢开启打金工作室（入驻%d人）", #st.assignedIds))
    State.Bump(s)
    return true, nil
end

function Studio.ToggleAssign(s, memberId)
    local st = Studio.Ensure(s)
    if not st or not st.unlocked then
        State.Toast("请先开启VIP包厢工作室")
        return false, "未解锁"
    end
    for i, id in ipairs(st.assignedIds) do
        if id == memberId then
            table.remove(st.assignedIds, i)
            Audio.Play("wb_click")
            State.Toast("已将小弟调出包厢席位")
            State.Bump(s)
            return true, "removed"
        end
    end
    if #st.assignedIds >= st.seats then
        State.Toast(string.format("包厢已满（%d/%d席），先扩席或腾出位置", #st.assignedIds, st.seats))
        return false, "席位已满"
    end
    local m = Crew.GetMember(s, memberId)
    if not m then
        State.Toast("该人员尚未入编小队")
        return false, "未招募"
    end
    local tr = Crew.GetCandidateTrust(s, memberId)
    if tr < Studio.MIN_MEMBER_TRUST then
        State.Toast(string.format("%s好感 %d < %d，够铁了才肯进包厢挂机！", m.name, math.floor(tr), Studio.MIN_MEMBER_TRUST))
        return false, "好感不足"
    end
    st.assignedIds[#st.assignedIds + 1] = memberId
    Audio.Play("wb_upgrade")
    State.Toast(string.format("%s 已进VIP包厢席位，开始自动挂机收菜！", m.name))
    State.Bump(s)
    return true, "assigned"
end

function Studio.ExpandSeat(s)
    local st = Studio.Ensure(s)
    if not st or not st.unlocked then
        State.Toast("需先招齐3名铁杆小弟并包下VIP包厢")
        return false
    end
    if st.seats >= Studio.MAX_SEATS then
        State.Toast("VIP包厢最多扩建至 " .. Studio.MAX_SEATS .. " 连座机位")
        return false
    end
    if (s.cash or 0) < Studio.SEAT_PRICE then
        State.Toast("加装包厢联排机位需要 ¥" .. tostring(Studio.SEAT_PRICE))
        return false
    end
    s.cash = s.cash - Studio.SEAT_PRICE
    State.RecordExpense(s, Studio.SEAT_PRICE, "invest")
    st.seats = st.seats + 1
    st.pcs = st.seats
    Audio.Play("wb_upgrade")
    State.Float("包厢扩容 " .. st.seats .. "/5席", "amber")
    State.Toast(string.format("包厢增开第 %d 个连座机位！", st.seats))
    State.AddLog(s, string.format("VIP包厢工作室扩席至 %d/5 座", st.seats))
    State.Bump(s)
    return true
end

Studio.BuyPC = Studio.ExpandSeat

function Studio.FeedWorkers(s)
    local st = Studio.Ensure(s)
    if not st or not st.unlocked then
        State.Toast("需先包下VIP包厢开启工作室")
        return false
    end
    local cnt = math.max(1, #(st.assignedIds or {}))
    if #(st.assignedIds or {}) == 0 then
        State.Toast("包厢里还没有小弟入驻挂机呢")
        return false
    end
    local cost = cnt * Studio.FEED_COST_PER_SEAT
    if (s.cash or 0) < cost then
        State.Toast("请包厢兄弟吃宵夜需 ¥" .. cost)
        return false
    end
    s.cash = s.cash - cost
    State.RecordExpense(s, cost, "social")
    for _, id in ipairs(st.assignedIds) do
        local m = Crew.GetMember(s, id)
        if m then
            m.morale = math.min(100, (m.morale or 75) + 22)
            m.stamina = math.min(m.maxStamina or 100, (m.stamina or 80) + 25)
            m.loyalty = math.min(100, (m.loyalty or 70) + 5)
        end
    end
    st.moraleBuffHours = 12
    Audio.Play("wb_eat")
    State.Toast("请包厢兄弟吃猪脚饭+能量饮！12小时产菜 +40%！")
    State.Bump(s)
    return true
end

function Studio.ToggleSpread(s)
    local st = Studio.Ensure(s)
    if not st then return false end
    if not st.spreadAccounts and (s.cash or 0) < 300 then
        State.Toast("买多套认证防封号池需要 ¥300")
        return false
    end
    if not st.spreadAccounts then
        s.cash = s.cash - 300
        State.RecordExpense(s, 300, "invest")
    end
    st.spreadAccounts = not st.spreadAccounts
    Audio.Play("wb_click")
    State.Toast(st.spreadAccounts and "包厢已启用「分散防封号池」：收益稳健" or "已关闭分散防封号池")
    State.Bump(s)
    return true
end

local function memberRate(s, st, m)
    if m.strike or m.activeOrder then return 0 end
    local gp = (s.market and s.market.goldPrice) or 1.25
    local avgTech = ((m.specScore or 80) + (m.tech or 80)) * 0.5
    local base = 26 + math.max(0, avgTech - 75) * 0.85
    return base * (0.85 + 0.0015 * math.min(100, m.morale or 80))
        * math.max(0.85, math.min(1.25, gp / 1.25)) * ((st.moraleBuffHours or 0) > 0 and 1.40 or 1)
end

function Studio.EstimateAway(s, m, minutes)
    local st = s.studio
    if not st or not st.unlocked or not isAssigned(st, m.id) then return 0 end
    local left = (Studio.VAULT_CAP_HOURS - (st.vaultHours or 0)) * 60 - (st.workMinutes or 0)
    return math.floor(memberRate(s, st, m) * math.max(0, math.min(minutes, left)) / 60 + 0.5)
end

function Studio.CalcHourlyRate(s)
    local st = Studio.Ensure(s)
    if not st or not st.unlocked or (st.seats or 0) <= 0 then return 0, 0 end
    local sum, activeCount = 0, 0

    for _, id in ipairs(st.assignedIds or {}) do
        if activeCount >= st.seats then break end
        local m = Crew.GetMember(s, id)
        if m and not m.strike and not m.activeOrder then
            activeCount = activeCount + 1
            sum = sum + memberRate(s, st, m)
        end
    end
    return sum, activeCount
end

-- Accumulate before crew progress: the minute that finishes a job is still away.
function Studio.TickMinute(s, rng)
    local st = s.studio
    if not st or not st.unlocked or (st.vaultHours or 0) >= Studio.VAULT_CAP_HOURS then return end
    local rate = Studio.CalcHourlyRate(s)
    if rate <= 0 then return end
    st.workMinutes = (st.workMinutes or 0) + 1
    st.workCredit = (st.workCredit or 0) + rate / 60
    if st.workMinutes >= 60 then
        Studio.TickHour(s, rng, st.workCredit)
        st.workMinutes, st.workCredit = 0, 0
    end
end

function Studio.TickHour(s, rng, earned)
    local st = Studio.Ensure(s)
    if not st or not st.unlocked or #(st.assignedIds or {}) == 0 then return 0 end
    if (st.vaultHours or 0) >= Studio.VAULT_CAP_HOURS then
        return 0
    end
    local rate = earned or Studio.CalcHourlyRate(s)
    if rate <= 0 then return 0 end

    local banWave = s.p1 and (s.p1.banWaveDays or 0) > 0
    local banProb = st.spreadAccounts and 0.015 or 0.055
    if banWave then banProb = banProb * 1.8 end
    if rng and rng:Next() < banProb then
        rate = rate * 0.55
    end

    -- A2: 低忠诚小弟可能摸鱼顺手（忠诚<45时8%概率缩水12%）
    local hasLowLoyalty = false
    for _, id in ipairs(st.assignedIds or {}) do
        local m = Crew.GetMember(s, id)
        if m and not m.strike and (m.loyalty or 70) < 45 then
            hasLowLoyalty = true
            break
        end
    end
    if hasLowLoyalty and rng and rng:Next() < 0.08 then
        rate = rate * 0.88
        State.AddLog(s, "包厢有人忠诚偏低摸鱼顺手，本小时产币缩水12%")
    end

    st.vaultCash = (st.vaultCash or 0) + rate
    st.vaultHours = math.min(Studio.VAULT_CAP_HOURS, (st.vaultHours or 0) + 1)
    if (st.moraleBuffHours or 0) > 0 then
        st.moraleBuffHours = st.moraleBuffHours - 1
    end
    return rate
end

function Studio.CollectVault(s)
    local st = Studio.Ensure(s)
    if not st or not st.unlocked then
        State.Toast("尚未开启包厢工作室")
        return false, 0
    end
    local got = math.floor((st.vaultCash or 0) + 0.5)
    if got <= 0 then
        State.Toast("包厢收菜箱还空着，小弟正在挂机产币中！")
        return false, 0
    end
    st.vaultCash = 0
    st.vaultHours = 0
    s.cash = (s.cash or 0) + got
    if s.p1 then
        s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + got
    end
    st.totalEarned = (st.totalEarned or 0) + got
    State.RecordIncome(s, got, "studio", "包厢收菜+¥" .. got)
    Audio.Play("wb_bigdrop")
    State.Float("包厢收菜 +¥" .. got, "gold")
    State.Toast(string.format("VIP包厢一键收菜 +¥%d！（离盘店买网吧更近一步）", got))
    State.AddLog(s, string.format("VIP包厢工作室收菜进账 ¥%d", got))
    State.Bump(s)
    return true, got
end

function Studio.SettleDaily(s, rng)
    local st = Studio.Ensure(s)
    if not st or not st.unlocked or #(st.assignedIds or {}) == 0 then return nil end

    local utility = (st.seats or 0) * 15
    local vaultNow = math.floor((st.vaultCash or 0) + 0.5)
    if utility > 0 then
        if (st.vaultCash or 0) >= utility then
            st.vaultCash = st.vaultCash - utility
        else
            local cashPay = math.min(math.floor(s.cash or 0), utility)
            if cashPay > 0 then
                s.cash = s.cash - cashPay
                State.RecordExpense(s, cashPay, "studio")
            end
        end
    end

    st.lastReport = {
        gross = vaultNow,
        wages = 0,
        utility = utility,
        net = math.max(0, vaultNow - utility),
        note = string.format("%d位小弟包厢挂机中（扣机费¥%d，记得去网吧收菜）", #(st.assignedIds or {}), utility),
    }
    return st.lastReport
end

function Studio.HasCollectAlert(s)
    local st = Studio.Ensure(s)
    if not st then return false end
    if st.unlocked then
        return (st.vaultCash or 0) >= 50
    end
    local elig = Studio.GetEligibility(s)
    return elig.canUnlock == true
end

return Studio
