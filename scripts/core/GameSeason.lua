-- 共用游戏日历，换阶段、读档和打开面板都不消耗随机数。
local Season = {}
local games = {
    { key = "gold", name = "毒奶粉", zone = "hall", area = "大厅",
      gear = "chair", gearName = "座椅", staff = "clerk_a" },
    { key = "raid", name = "八宝粥", zone = "esports", area = "电竞区",
      gear = "monitor", gearName = "高刷屏", staff = "tech_b" },
    { key = "private", name = "一刀999", zone = "hall", area = "大厅",
      gear = "net", gearName = "专线", staff = "xiaoliu_mgr" },
}
local phases = {
    { name = "预热", drift = 0.045, tier = "up", seats = 1 },
    { name = "开服", drift = 0.09, tier = "hot", seats = 3 },
    { name = "增产", drift = -0.05, tier = "up", seats = 2 },
    { name = "退潮", drift = -0.09, tier = "cold", seats = 0 },
}

function Season.Today(s)
    local day = math.max(0, (s.day or 1) - 2)
    return games[(day // #phases) % #games + 1], phases[day % #phases + 1]
end

function Season.Match(s, key)
    if (s.day or 1) < 2 then return nil end
    local game, phase = Season.Today(s)
    if game.key == key then return phase end
end

function Season.StaffGame(id)
    for _, game in ipairs(games) do
        if game.staff == id then return game end
    end
end

function Season.Shift(s)
    local game, phase = Season.Today(s)
    local staff
    for _, st in ipairs(s.p2.staff or {}) do
        if st.id == game.staff then staff = st; break end
    end
    return game, phase, staff
end

-- 每晚 18–22 时只接空位。设备和熟手可互补，最高每小时四个额外座位。
function Season.Seats(phase, level, staff)
    if phase.seats == 0 then return 0 end
    local support = staff and ((staff.rushHours or 0) >= 5 and 2 or 1) or 0
    return math.min(4, phase.seats + 1, 1 + math.max(0, level - 1) + support)
end

function Season.Brief(s)
    local game, phase, staff = Season.Shift(s)
    local title = game.name .. phase.name .. " · "
    if phase.seats == 0 then
        local nextGame = Season.Today({ day = s.day + 1 })
        return title .. "明日" .. nextGame.name .. "预热"
    end
    if (s.p2.zoneOpen or {})[game.zone] == false then return title .. game.area .. "已暂停" end
    local count = Season.Seats(phase, s.p2.upgrades[game.gear] or 1, staff)
    return title .. "18-22点" .. game.area .. "+" .. count .. "座"
end

function Season.Fill(s, available, occupied, acceptance)
    local p2 = s.p2
    local hr = p2.minute // 60
    if hr < 18 or hr > 22 or available <= 0 then return 0 end
    local game, phase, staff = Season.Shift(s)
    local capacity = Season.Seats(phase, p2.upgrades[game.gear] or 1, staff)
    local extra = math.min(available - occupied, math.floor(capacity * math.min(1, acceptance)))
    if staff and phase.seats > 0 and occupied + extra > 0 then
        staff.rushHours = math.min(5, (staff.rushHours or 0) + 1)
    end
    if extra > 0 then
        local d = p2.daily
        d.rushHours = (d.rushHours or 0) + extra
    end
    return extra
end

return Season
