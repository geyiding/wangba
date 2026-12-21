-- 两阶段共用一排大厅机位。预约按游戏日保存，接管时不重签、不补发。
local State = require("core/State")
local Clock = require("core/Clock")
local Competitor = require("phase2/Competitor")

local Regulars = {}
local names = { ajie = "阿杰", dapeng = "大鹏" }
local seats = 5

local function book(s)
    s.pandian.regulars = s.pandian.regulars or { ajie = 0, dapeng = 0 }
    return s.pandian.regulars
end

local function deputy(s)
    return s.pandian.sharePct >= 20 and (s.npcs.xiaoliu.trust or 0) >= 40
end

local function hallOpen(s)
    return s.phase == 1 or not s.p2.zoneOpen or s.p2.zoneOpen.hall ~= false
end

function Regulars.Offer(s, id)
    local r = book(s)
    local trial = s.phase == 1
    local worker = id == "ajie"
    local visits = r[id] or 0
    local buddy = s.p1.buddies[id]
    local familiar = (buddy and buddy.trust or 0) >= 50
    local weekend = Clock.GetCycle(s.day).id == "weekend"
    local rate = worker and 6 or (weekend and 14 or 12)
    local hours = worker and 4 or 3
    local chance = worker and 100 or (weekend and 80 or 55)
    local reason = worker and "低价长坐" or (weekend and "周末加价" or "偏爱好外设")
    if not trial then
        if worker and s.p2.prices.hall.night > 6 then
            chance, reason = 75, "大厅夜价偏高"
        elseif not worker and (s.p2.upgrades.periph or 1) >= 2 then
            chance, reason = chance + 20, "外设合意"
        end
        if s.p2.suwanqingRetained then chance = chance + 10 end
    end
    local repeatBonus = r.id == id and r.series and r.nights < 3 and 15 or 0
    chance = math.min(100, chance + (familiar and 10 or 0) + visits * 8 + repeatBonus)
    local attacked, defended = Competitor.Target(s, id)
    if attacked then
        chance = defended and 100 or chance - 45
        reason = defended and "已稳住客源" or "星耀抢客"
    end
    return {
        id = id, name = names[id], hour = worker and 19 or 20,
        price = seats * rate, total = seats * hours * rate, reason = reason,
        chance = math.max(10, chance), attacked = attacked, defended = defended,
        visits = visits, commission = math.floor(seats * hours * rate / 4),
    }
end

function Regulars.Status(s)
    local r = book(s)
    local trial = s.phase == 1
    local minute = trial and s.minute or s.p2.minute
    local locked = minute >= 19 * 60 or r.doneDay == s.day
    local ready = (not trial or s.pandian.sharePct >= 10) and hallOpen(s)
        and (trial or s.p2.stage ~= "report")
    return {
        id = r.id, nights = r.nights or 0, last = r.last, deputy = trial and deputy(s),
        canBook = ready and not locked and not r.id,
        canCancel = not locked and r.id ~= nil,
        long = s.pandian.sharePct >= 20,
        locked = locked, open = hallOpen(s),
    }
end

function Regulars.Reserve(s, id, nights)
    local status = Regulars.Status(s)
    if not status.canBook or not names[id] then return false end
    if nights ~= 1 and not (nights == 3 and status.long) then return false end
    local r = book(s)
    r.id, r.nights, r.series = id, nights, nights == 3
    State.AddLog(s, string.format("大厅五连座留给%s，共%d晚", names[id], nights))
    State.Bump(s)
    return true
end

function Regulars.Cancel(s)
    if not Regulars.Status(s).canCancel then return false end
    local r = book(s)
    State.AddLog(s, "提前通知" .. names[r.id] .. "，已取消余下留座")
    r.id, r.nights = nil, 0
    State.Bump(s)
    return true
end

local function finish(s, offer, success, note)
    local r = book(s)
    r[offer.id] = math.max(0, math.min(5, offer.visits + (success and 1 or -1)))
    r.last, r.doneDay = note, s.day
    r.nights = r.nights - 1
    if r.nights <= 0 then r.id = nil end
    State.AddLog(s, note)
    if s.phase == 2 then s.p2.daily.regularNote = note end
end

local function arrived(offer, rng)
    return offer.chance >= 100 or (rng and rng:Next() or math.random()) * 100 < offer.chance
end

function Regulars.Trial(s, rng)
    local r = s.pandian.regulars
    if s.phase ~= 1 or s.minute ~= 22 * 60 or not r or not r.id or r.doneDay == s.day then return end
    local offer = Regulars.Offer(s, r.id)
    local p = s.p1
    local shift = p.nightShift and p.nightShift.active
    local busy = p.sleeping or #(p.windows or {}) > 1
    local cover = busy and not shift and deputy(s)
    local note, success
    if busy and not shift and not cover then
        note = offer.name .. (p.sleeping and "没等到接待，睡过头了" or "没等到接待，明晚少开一窗")
    elseif not arrived(offer, rng) then
        note = offer.name .. "没来，机位已放回大厅"
    else
        success = true
        local pay = offer.commission
        s.cash = s.cash + pay
        p.totalEarnedP1 = (p.totalEarnedP1 or 0) + pay
        note = (cover and "小刘代接" or "接待") .. offer.name .. "，提成¥" .. pay
        State.RecordIncome(s, pay, "shift", note)
    end
    finish(s, offer, success, note)
    State.Toast(note)
    State.Bump(s)
end

-- StepHour 以当前整点为本小时起点。大鹏晚到一小时，19点只留空，不算到店。
-- 返回：占用容量、实际在座、首次到店人数、当小时独立包价。
function Regulars.Step(s, hr, hallCap, rng)
    local r = s.pandian.regulars
    if hr < 19 or hr >= 23 or not r or not r.id or r.doneDay == s.day then return 0, 0, 0, 0 end
    local d = s.p2.daily
    local offer = Regulars.Offer(s, r.id)
    if hallCap < seats then
        finish(s, offer, false, offer.name .. "没坐上，大厅未开放")
        return 0, 0, 0, 0
    end
    if hr < offer.hour then return seats, 0, 0, 0 end
    local first = not d.regularVisit
    if first then
        if hr ~= offer.hour or not arrived(offer, rng) then
            local why = offer.attacked and "去了星耀" or "未到店"
            if r.id == "dapeng" and s.p2.xiaoliuManager then
                d.regularVisit = { backup = true, price = seats * 6, revenue = 0, why = why }
            else
                finish(s, offer, false, offer.name .. why .. "，已放回散座")
                return 0, 0, 0, 0
            end
        else
            d.regularVisit = { price = offer.price, revenue = 0, contested = offer.attacked }
        end
    end
    local visit = d.regularVisit
    visit.revenue = visit.revenue + visit.price
    if hr == 22 then
        local note = offer.name .. "包场¥" .. visit.revenue
        if visit.backup then
            note = offer.name .. visit.why .. "，小刘补位¥" .. visit.revenue
        elseif visit.contested and Competitor.HoldCustomer(s) then
            note = note .. "，击退星耀"
        else
            note = note .. (offer.visits >= 4 and "，已是常客" or "，熟客好感上升")
        end
        finish(s, offer, not visit.backup, note)
    end
    return seats, seats, first and seats or 0, visit.price
end

return Regulars
