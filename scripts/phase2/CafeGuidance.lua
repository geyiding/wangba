-- ============================================================================
-- CafeGuidance: 二阶段员工汇报与一键执行决策引擎
--   * 全程直接执行「是/执行」或「暂不」，零菜单跳转链接
--   * 覆盖股份增持、尽调压价、分时调价、硬件升级、分区扩建、招聘、补货、营销、商战、扩张、赛事、日常运维与微事件
--   * 所有卡片在生成、展示期间与点击执行前均实时校验当前状态，绝不推送已完成/已调优/买不起的过期建议
-- ============================================================================
local State = require("core/State")
local CafeSim = require("phase2/CafeSim")
local Season = require("core/GameSeason")
local PanDian = require("phase1/PanDian")
local Competitor = require("phase2/Competitor")
local Expansion = require("phase2/Expansion")
local EsportsClub = require("phase2/EsportsClub")
local Regulars = require("phase2/Regulars")
local P2Data = require("config/Phase2Data")
local Audio = require("core/AudioService")

local CafeGuidance = {}

local UPGRADE_PRIORITY = { "pc", "net", "diskless", "ac", "monitor", "periph", "chair", "expand" }
local ZONE_PRIORITY = { "bar", "lounge", "fiveStack", "stream" }
local EXPANSION_PRIORITY = { "studio_b", "team", "hotel", "branch" }

local PORTRAITS = {
    suwanqing = "Textures/ui_hd/portraits/npc_suwanqing.png",
    xiaoliu   = "Textures/ui_hd/portraits/npc_xiaoliu.png",
    laowang   = "Textures/ui_hd/portraits/npc_laowang.png",
    abiao     = "Textures/ui_hd/portraits/npc_abiao.png",
    laozhang  = "Textures/ui_hd/icons/cafe/tech.jpg",
    xiaoqing  = "Textures/ui_hd/icons/cafe/bar.jpg",
    xiaochen  = "Textures/ui_hd/icons/nav_staff.png",
    dazhou    = "Textures/ui_hd/icons/game_raid.png",
}

local MICRO_EVENTS = {
    {
        id = "micro_five_stack",
        role = "ops",
        tag = "团建加单",
        title = "五连开黑包场加钟吗？",
        sub = "熟客队想包晚场5连座，立收+¥320，口碑+0.02★",
        yes = "接单 +¥320",
        cost = 0, gainCash = 320, rep = 0.02, auth = 1, xp = 18,
        toast = "已接五连包场加钟，收款 +¥320",
    },
    {
        id = "micro_clean_dust",
        role = "hardware",
        tag = "日常维保",
        title = "趁闲时安排全场清灰吗？",
        sub = "花¥180清理散热风道，口碑+0.04★，威望+2",
        yes = "清灰 -¥180",
        cost = 180, gainCash = 0, rep = 0.04, auth = 2, xp = 24,
        toast = "全场主机清灰完成，降温更顺畅！",
    },
    {
        id = "micro_iced_coffee",
        role = "bar",
        tag = "水吧推新",
        title = "试推夜场冰美式套餐？",
        sub = "投入¥120采购试饮原料，预计回款+¥260",
        yes = "试推 +¥140",
        cost = 120, gainCash = 260, rep = 0.02, auth = 1, xp = 16,
        toast = "冰美式套餐热卖，净赚 +¥140！",
    },
    {
        id = "micro_hot_tea",
        role = "finance",
        tag = "老客回馈",
        title = "给包夜老客送热茶吗？",
        sub = "花¥90备红枣枸杞茶，口碑+0.04★，威望+1",
        yes = "备茶 -¥90",
        cost = 90, gainCash = 0, rep = 0.04, auth = 1, xp = 14,
        toast = "老客喝着暖心热茶，纷纷点好评！",
    },
    {
        id = "micro_club_meet",
        role = "ops",
        tag = "本地合作",
        title = "接本地电竞社团团建？",
        sub = "花¥240布置活动横幅，回款+¥580，口碑+0.03★",
        yes = "接办 +¥340",
        cost = 240, gainCash = 580, rep = 0.03, auth = 2, xp = 26,
        toast = "电竞社团团建圆满收官，净赚 +¥340！",
    },
    {
        id = "micro_short_video",
        role = "finance",
        tag = "同城曝光",
        title = "请同城博主拍店内环境？",
        sub = "赞助¥220果盘饮料，口碑+0.05★，威望+2",
        yes = "合作 -¥220",
        cost = 220, gainCash = 0, rep = 0.05, auth = 2, xp = 22,
        toast = "同城探店视频点赞过千，人气看涨！",
    },
    {
        id = "micro_afternoon_cup",
        role = "ops",
        tag = "午后水友",
        title = "办一场午后店内水友赛？",
        sub = "花¥160出小礼品，收报名费+¥360，威望+2",
        yes = "办赛 +¥200",
        cost = 160, gainCash = 360, rep = 0.03, auth = 2, xp = 24,
        toast = "午后水友赛气氛炸裂，净赚 +¥200！",
    },
    {
        id = "micro_gear_demo",
        role = "hardware",
        tag = "厂商联展",
        title = "腾两排位摆外设试用？",
        sub = "厂商直付场地费+¥420，顺带提升玩家好感",
        yes = "同意 +¥420",
        cost = 0, gainCash = 420, rep = 0.02, auth = 2, xp = 18,
        toast = "外设试用展进场，收场地费 +¥420！",
    },
    {
        id = "micro_late_locker",
        role = "security",
        tag = "便民服务",
        title = "增设深夜外卖寄存小桌？",
        sub = "花¥110添置置物架，减少错拿投诉，口碑+0.03★",
        yes = "添置 -¥110",
        cost = 110, gainCash = 0, rep = 0.03, auth = 2, xp = 16,
        toast = "外卖寄存桌上线，客人取餐更省心！",
    },
    {
        id = "micro_lw_booking",
        role = "landlord",
        tag = "熟客引荐",
        title = "老王介绍一波通宵包座？",
        sub = "老王朋友团队包下半场，直收订金+¥480",
        yes = "收订 +¥480",
        cost = 0, gainCash = 480, rep = 0.02, auth = 1, xp = 20,
        toast = "接下老王引荐包座，收订金 +¥480！",
    },
}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function fmtMoney(v)
    local n = math.floor(math.max(0, tonumber(v) or 0) + 0.5)
    if n >= 10000 then
        local w = n / 10000
        if math.abs(w - math.floor(w + 0.5)) < 0.05 then
            return string.format("¥%d万", math.floor(w + 0.5))
        end
        return string.format("¥%.1f万", w)
    elseif n >= 1000 and (n % 100 == 0) then
        return string.format("¥%.1fk", n / 1000)
    end
    return "¥" .. tostring(n)
end

local function hasStaff(s, id)
    for _, member in ipairs((s and s.p2 and s.p2.staff) or {}) do
        if member.id == id then return true end
    end
    return false
end

local function pickReporter(s, roleKey)
    if roleKey == "finance" or roleKey == "shares" or roleKey == "expand" or roleKey == "marketing" then
        return "苏晚晴", PORTRAITS.suwanqing
    elseif roleKey == "hardware" then
        if hasStaff(s, "tech_b") then return "老张", PORTRAITS.laozhang end
        return "小刘", PORTRAITS.xiaoliu
    elseif roleKey == "bar" then
        if hasStaff(s, "barista_c") then return "小晴", PORTRAITS.xiaoqing end
        return "苏晚晴", PORTRAITS.suwanqing
    elseif roleKey == "security" or roleKey == "rival" then
        if hasStaff(s, "guard_d") then return "大周", PORTRAITS.dazhou end
        return "阿彪", PORTRAITS.abiao
    elseif roleKey == "landlord" then
        return "老王", PORTRAITS.laowang
    elseif roleKey == "ops" or roleKey == "pricing" or roleKey == "tourney" then
        if hasStaff(s, "clerk_a") and not hasStaff(s, "xiaoliu_mgr") then
            return "小陈", PORTRAITS.xiaochen
        end
        return "小刘", PORTRAITS.xiaoliu
    end
    return "苏晚晴", PORTRAITS.suwanqing
end

local function makeCard(opts)
    return {
        key = opts.key,
        dismissKey = opts.dismissKey or opts.key,
        tier = opts.tier or 2,
        kind = opts.kind or "staff",
        priority = opts.priority or (opts.tier == 1 and 2 or 4),
        dedupeKey = "p2_guidance:" .. opts.key,
        tag = opts.tag or "员工汇报",
        title = opts.title or "请老板决策",
        sub = opts.sub or "",
        icon = opts.icon or PORTRAITS.suwanqing,
        openLabel = opts.openLabel or "执行",
        closeLabel = opts.closeLabel or "暂不",
        duration = opts.duration or 20,
        action = opts.action,
        data = opts.data,
        cooldownAfter = opts.cooldownAfter or 5.5,
        dismissCooldown = opts.dismissCooldown or 55.0,
        accent = opts.accent,
        openVar = opts.openVar,
        tagBg = opts.tagBg,
        titleCol = opts.titleCol,
    }
end

local function isDismissed(dismissedUntil, dismissKey, nowSec)
    if not dismissedUntil or not dismissKey then return false end
    local v = dismissedUntil[dismissKey]
    if v == true then return true end
    if type(v) == "number" then
        return v > (nowSec or 0)
    end
    return false
end

local function findCheckinReward(streak)
    for _, rw in ipairs(P2Data.CHECKIN_REWARDS) do
        if rw.day == streak then return rw end
    end
    return P2Data.CHECKIN_REWARDS[1]
end

local function findUpgradeCfg(key)
    for _, u in ipairs(P2Data.UPGRADES) do
        if u.key == key then return u end
    end
    return nil
end

local function findZoneCfg(key)
    for _, z in ipairs(P2Data.ZONES) do
        if z.key == key then return z end
    end
    return nil
end

local function findExpansionCfg(id)
    for _, e in ipairs(P2Data.EXPANSIONS) do
        if e.id == id then return e end
    end
    return nil
end

local function findMicroEvent(id)
    for _, ev in ipairs(MICRO_EVENTS) do
        if ev.id == id then return ev end
    end
    return nil
end

local function computePriceSuggestion(s)
    local p2 = s and s.p2
    if not p2 or not p2.prices then return nil end
    local willing = CafeSim.GetWillingPrices(s)
    local hallCap, espCap, boothCap = CafeSim.ZoneCapacities(s)
    local specs = {
        { key = "hall",    name = "大厅", cap = hallCap,  maxW = willing.hall,    baseOv = 20, baseRef = 6.5 },
        { key = "esports", name = "电竞", cap = espCap,   maxW = willing.esports, baseOv = 32, baseRef = 13.5 },
        { key = "booth",   name = "包厢", cap = boothCap, maxW = willing.booth,   baseOv = 50, baseRef = 21.5 },
    }
    local best = nil
    for _, sp in ipairs(specs) do
        local zPrices = p2.prices[sp.key]
        if sp.cap > 0 and zPrices then
            local tDay = clamp(math.floor(sp.maxW - 0.3), 2, 35)
            local tNight = clamp(math.floor(sp.maxW + 0.3), 2, 35)
            for _, sl in ipairs({
                { slot = "day",   name = "白班", target = tDay },
                { slot = "night", name = "晚场", target = tNight },
            }) do
                local cur = math.floor(tonumber(zPrices[sl.slot]) or sl.target)
                local diff = sl.target - cur
                if diff >= 1 then
                    local delta = math.min(2, diff)
                    if not best or math.abs(diff) > best.absDiff then
                        best = {
                            zone = sp.key, zName = sp.name, slot = sl.slot, slotName = sl.name,
                            cur = cur, delta = delta, unit = "/时", absDiff = math.abs(diff),
                        }
                    end
                elseif diff <= -2 then
                    local delta = -math.min(2, -diff)
                    if not best or math.abs(diff) > best.absDiff then
                        best = {
                            zone = sp.key, zName = sp.name, slot = sl.slot, slotName = sl.name,
                            cur = cur, delta = delta, unit = "/时", absDiff = math.abs(diff),
                        }
                    end
                end
            end
        end
    end
    if best then return best end
    for _, sp in ipairs(specs) do
        local zPrices = p2.prices[sp.key]
        if sp.cap > 0 and zPrices then
            local scale = math.min(1.35, math.max(0.85, sp.maxW / sp.baseRef))
            local tOv = clamp(math.floor(sp.baseOv * scale + 0.5), 10, 95)
            local cur = math.floor(tonumber(zPrices.overnight) or tOv)
            local diff = tOv - cur
            if diff >= 3 then
                local delta = math.min(4, diff)
                return {
                    zone = sp.key, zName = sp.name, slot = "overnight", slotName = "包夜",
                    cur = cur, delta = delta, unit = "/晚", absDiff = math.abs(diff),
                }
            elseif diff <= -4 then
                local delta = -math.min(4, -diff)
                return {
                    zone = sp.key, zName = sp.name, slot = "overnight", slotName = "包夜",
                    cur = cur, delta = delta, unit = "/晚", absDiff = math.abs(diff),
                }
            end
        end
    end
    return nil
end

local function isHardwareBoxUpgradeable(s, pb)
    if not pb or not pb.upgradeKey then return false, nil end
    local cfg = findUpgradeCfg(pb.upgradeKey)
    if not cfg then return false, nil end
    local curLv = (s.p2.upgrades and s.p2.upgrades[pb.upgradeKey]) or 1
    return curLv < (cfg.maxLv or 1), cfg
end

local function syncMicroDay(s, rt)
    if not rt then return nil end
    local curDay = math.floor(tonumber(s.day) or 1)
    if rt.p2MicroDay ~= curDay then
        rt.p2MicroDay = curDay
        rt.p2MicroCount = 0
        rt.p2MicroUsed = {}
    end
    rt.p2MicroUsed = rt.p2MicroUsed or {}
    return rt
end

local function staffResolvesAnyOpenNeed(s, candId)
    local openNeeds = CafeSim.GetOpenNeeds(s) or {}
    if #openNeeds == 0 then return false end
    local covers = {
        tech_b        = { pc = true, periph = true, ac = true },
        barista_c     = { bar = true },
        suwanqing_mgr = { bar = true, service = true },
        xiaoliu_mgr   = { bar = true, service = true },
        clerk_a       = { service = true },
        guard_d       = { clean = true },
    }
    local map = covers[candId]
    if not map then return false end
    for _, need in ipairs(openNeeds) do
        if map[need.need] then return true end
    end
    return false
end

function CafeGuidance.Make(s, sequence, dismissedUntil, nowSec, rt)
    if not s or s.phase ~= 2 or not s.p2 then return nil end
    local p2 = s.p2
    local stage = p2.stage
    if stage ~= "prep" and stage ~= "running" and stage ~= "report" then
        return nil
    end

    local cash = math.floor(State.GetCompanyCash(s) or 0)
    local personalCash = math.floor(tonumber(s.cash) or 0)
    local tier1, tier2, tier3 = {}, {}, {}
    local function push(card)
        if not card then return end
        if isDismissed(dismissedUntil, card.dismissKey, nowSec) then return end
        if card.tier == 1 then
            tier1[#tier1 + 1] = card
        elseif card.tier == 3 then
            tier3[#tier3 + 1] = card
        else
            tier2[#tier2 + 1] = card
        end
    end

    -- 0. 接班首日即时迎新汇报（从高仪式感交接过场淡出后立即触发）
    if rt and rt.p2WelcomePending and stage == "prep" then
        local isBoss = ((s.pandian and s.pandian.sharePct) or 0) >= PanDian.BOSS_SHARE_MIN
        local wTag, wTitle, wSub, wIcon
        if p2.suwanqingRetained then
            wIcon = PORTRAITS.suwanqing
            wTag = "苏晚晴迎新 · 接班首日"
            wTitle = isBoss and "老板好！准备开门营业吗？" or "管理员就位！先开门迎客？"
            wSub = "已0薪留任并开自动补货，点确定即刻开门"
        elseif p2.xiaoliuManager then
            wIcon = PORTRAITS.xiaoliu
            wTag = "小刘报到 · 接班首日"
            wTitle = isBoss and "老板好！全场就绪开门吗？" or "接班成功！先开门迎客吗？"
            wSub = "我留任店长帮您盯场，点确定开第1天营业"
        else
            wIcon = PORTRAITS.laowang
            wTag = "老王交班 · 接班首日"
            wTitle = "钥匙已交！现在开门迎客？"
            wSub = "28台机子全通电就绪，点确定开首日营业"
        end
        return makeCard({
            key = "welcome_open_day",
            dismissKey = "welcome_open_day",
            tier = 1, priority = 1,
            tag = wTag,
            title = wTitle,
            sub = wSub,
            icon = wIcon,
            openLabel = "立即开门",
            closeLabel = "先看看店",
            action = "open_day",
            accent = "gold", openVar = "gold",
            cooldownAfter = 5.0, dismissCooldown = 9999,
        })
    end

    -- 1. 顾客实时投诉（running，仅在员工不能自动解决时）
    if stage == "running" then
        local complaint = p2.daily and p2.daily.complaints and p2.daily.complaints[1]
        if complaint and not CafeSim.CanStaffResolveNeed(s, complaint.need) then
            local name, icon = pickReporter(s, complaint.need == "clean" and "security" or "ops")
            local cost = math.min(math.max(0, cash), math.floor(complaint.fixCost or 30))
            local overdue = (p2.minute or 0) >= 23 * 60
            push(makeCard({
                key = "resolve_complaint",
                dismissKey = "resolve_complaint:" .. tostring(complaint.title or ""),
                tier = 1, priority = 2,
                tag = name .. "急报 · 顾客投诉",
                title = overdue and "立刻安抚这位投诉客？" or "赔礼安抚当前投诉客？",
                sub = string.format("「%s」· 花%s平息，口碑+0.04★", complaint.title or "顾客不满", fmtMoney(cost)),
                icon = icon,
                openLabel = "处理 -" .. fmtMoney(cost),
                action = "resolve_complaint",
                data = { title = complaint.title, cost = cost },
                accent = "danger", openVar = "danger",
                tagBg = { 155, 36, 48, 240 }, titleCol = { 255, 118, 128, 255 },
                cooldownAfter = 4.5, dismissCooldown = 30.0,
            }))
        end
    end

    -- 2. 商战反制与收购星耀馆（全阶段）
    local rivalSnap = Competitor.GetSnapshot(s)
    if rivalSnap.active and not rivalSnap.acquired then
        local name, icon = pickReporter(s, "rival")
        local compData = p2.competitor or {}
        local regStatus = Regulars.Status(s)
        local regBook = s.pandian and s.pandian.regulars
        local attackedId = nil
        local ajieTarget = Competitor.Target(s, "ajie")
        local dapengTarget = Competitor.Target(s, "dapeng")
        if ajieTarget then attackedId = "ajie" elseif dapengTarget then attackedId = "dapeng" end
        local reservedAttacked = attackedId and regBook and regBook.id == attackedId and regBook.doneDay ~= s.day
        if attackedId and not reservedAttacked and regStatus.canBook then
            local whose = attackedId == "ajie" and "阿杰" or "大鹏"
            local dealt = compData.protectedGroup == attackedId
            push(makeCard({
                key = "regular_hold_" .. attackedId,
                dismissKey = "regular_hold:" .. attackedId .. ":" .. tostring(s.day),
                tier = 1, priority = 2,
                tag = name .. "急报 · 熟客守座",
                title = "留座守住" .. whose .. "？",
                sub = dealt and "反制已稳住客源，今晚留座到店才计击退"
                    or "星耀正抢客！今晚留座到店才计击退",
                icon = icon,
                openLabel = "留座今晚",
                action = "reserve_regular",
                data = { id = attackedId, expectedDay = s.day, expectedCountered = rivalSnap.countered or 0 },
                accent = "danger", openVar = "gold",
                cooldownAfter = 5.5, dismissCooldown = 50.0,
            }))
        end
        if rivalSnap.threat <= 25 and rivalSnap.countered >= 3 and cash >= 69000 then
            push(makeCard({
                key = "rival_acquire",
                tier = 1, priority = 2,
                tag = name .. "汇报 · 商战收官",
                title = "直接收购对门星耀馆？",
                sub = "对门已被打服！花¥6.8万吞并，分店+1且日分红¥2200",
                icon = icon,
                openLabel = "收购 -¥6.8万",
                action = "rival_action",
                data = { id = "acquire_rival", cost = 68000 },
                accent = "gold", openVar = "gold",
                cooldownAfter = 6.0, dismissCooldown = 60.0,
            }))
        elseif (compData.actionDay or 0) ~= (s.day or 1) then
            if rivalSnap.priceWarDays > 0 and cash >= 800 then
                push(makeCard({
                    key = "rival_coupon",
                    tier = 1, priority = 2,
                    tag = name .. "急报 · 商战反制",
                    title = "发夜宵礼破1元价格战？",
                    sub = "花¥800压威胁，留座到店才计击退",
                    icon = icon,
                    openLabel = "反制 -¥800",
                    action = "rival_action",
                    data = { id = "member_coupon", cost = 800 },
                    accent = "danger", openVar = "gold",
                    tagBg = { 155, 42, 62, 240 },
                    cooldownAfter = 5.5, dismissCooldown = 45.0,
                }))
            elseif rivalSnap.reviewAttackDays > 0 and cash >= 1800 then
                push(makeCard({
                    key = "rival_show",
                    tier = 1, priority = 2,
                    tag = name .. "急报 · 口碑保卫",
                    title = "办主播赛压制恶意差评？",
                    sub = "花¥1800压威胁，留座到店才计击退",
                    icon = icon,
                    openLabel = "反击 -¥1.8k",
                    action = "rival_action",
                    data = { id = "esports_show", cost = 1800 },
                    accent = "danger", openVar = "gold",
                    tagBg = { 155, 42, 62, 240 },
                    cooldownAfter = 5.5, dismissCooldown = 45.0,
                }))
            elseif rivalSnap.threat >= 35 and cash >= 1200 then
                push(makeCard({
                    key = "rival_banner",
                    tier = 2, priority = 3,
                    tag = name .. "建议 · 商战压制",
                    title = "联合公示正版压制对门？",
                    sub = string.format("星耀当前威胁%d，花¥1200压低至%d并涨威望", math.floor(rivalSnap.threat), math.max(5, math.floor(rivalSnap.threat) - 15)),
                    icon = icon,
                    openLabel = "公示 -¥1.2k",
                    action = "rival_action",
                    data = { id = "license_banner", cost = 1200 },
                    cooldownAfter = 6.0, dismissCooldown = 60.0,
                }))
            end
        end
    end

    -- 3. 股份增持 / 晋升老板 / 独资买断（全阶段）
    local pd = PanDian.RecomputeTerms(s)
    local curShare = math.floor(pd.sharePct or 0)
    local px = math.floor(pd.pricePerShare or 6000)
    if curShare < 100 then
        local name, icon = pickReporter(s, "shares")
        if curShare < PanDian.BOSS_SHARE_MIN then
            local need = PanDian.BOSS_SHARE_MIN - curShare
            local cost = need * px
            if personalCash >= cost + 1000 then
                push(makeCard({
                    key = "buy_shares_boss",
                    dismissKey = "buy_shares",
                    tier = 1, priority = 2,
                    tag = name .. "汇报 · 晋升老板",
                    title = string.format("增持%d%%直接晋升老板？", need),
                    sub = string.format("个人现金充裕，花%s达51%%，老王抽成骤降", fmtMoney(cost)),
                    icon = icon,
                    openLabel = "升老板 -" .. fmtMoney(cost),
                    action = "buy_shares",
                    data = { pct = need, expectedShare = curShare, cost = cost },
                    accent = "gold", openVar = "gold",
                    cooldownAfter = 5.0, dismissCooldown = 45.0,
                }))
            else
                for _, cand in ipairs({ 10, 5, 1 }) do
                    local chunk = math.min(cand, 100 - curShare)
                    local cCost = chunk * px
                    if personalCash >= cCost + math.max(2000, math.floor(cCost * 0.25)) then
                        push(makeCard({
                            key = "buy_shares_" .. tostring(chunk),
                            dismissKey = "buy_shares",
                            tier = 2, priority = 3,
                            tag = name .. "汇报 · 股权增持",
                            title = string.format("再买%d%%网吧股份吗？", chunk),
                            sub = string.format("余钱充裕，花%s持股%d%%→%d%%多拿分红", fmtMoney(cCost), curShare, curShare + chunk),
                            icon = icon,
                            openLabel = "增持 -" .. fmtMoney(cCost),
                            action = "buy_shares",
                            data = { pct = chunk, expectedShare = curShare, cost = cCost },
                            accent = "gold", openVar = "gold",
                            cooldownAfter = 6.0, dismissCooldown = 60.0,
                        }))
                        break
                    end
                end
            end
        else
            local need = 100 - curShare
            local cost = need * px
            if personalCash >= cost + 1500 then
                push(makeCard({
                    key = "buy_shares_sole",
                    dismissKey = "buy_shares",
                    tier = 1, priority = 2,
                    tag = name .. "汇报 · 独资买断",
                    title = string.format("买断剩余%d%%独资控股？", need),
                    sub = string.format("花%s持股100%%，老王0抽成独享全部分红", fmtMoney(cost)),
                    icon = icon,
                    openLabel = "独资 -" .. fmtMoney(cost),
                    action = "buy_shares",
                    data = { pct = need, expectedShare = curShare, cost = cost },
                    accent = "gold", openVar = "gold",
                    cooldownAfter = 5.5, dismissCooldown = 60.0,
                }))
            else
                for _, cand in ipairs({ 10, 5, 1 }) do
                    local chunk = math.min(cand, 100 - curShare)
                    local cCost = chunk * px
                    if personalCash >= cCost + math.max(2000, math.floor(cCost * 0.25)) then
                        push(makeCard({
                            key = "buy_shares_" .. tostring(chunk),
                            dismissKey = "buy_shares",
                            tier = 2, priority = 3,
                            tag = name .. "汇报 · 股权增持",
                            title = string.format("再增持%d%%网吧股份吗？", chunk),
                            sub = string.format("余钱充裕，花%s持股%d%%→%d%%逼近独资", fmtMoney(cCost), curShare, curShare + chunk),
                            icon = icon,
                            openLabel = "增持 -" .. fmtMoney(cCost),
                            action = "buy_shares",
                            data = { pct = chunk, expectedShare = curShare, cost = cCost },
                            accent = "gold", openVar = "gold",
                            cooldownAfter = 6.0, dismissCooldown = 60.0,
                        }))
                        break
                    end
                end
            end
        end

        -- 4. 尽调压价（全阶段，仅当持股 < 100%）
        for _, inv in ipairs(PanDian.INVESTIGATIONS) do
            if not (pd.investigated and pd.investigated[inv.key]) and personalCash >= (inv.cost or 0) then
                local rName, rIcon = pickReporter(s, "ops")
                push(makeCard({
                    key = "investigate_" .. inv.key,
                    dismissKey = "investigate_pd",
                    tier = 2, priority = 3,
                    tag = rName .. "汇报 · 尽调压价",
                    title = string.format("先%s压低估值？", inv.name),
                    sub = string.format("可压低网吧估值%s，之后买股更划算", fmtMoney(inv.discount)),
                    icon = rIcon,
                    openLabel = (inv.cost or 0) > 0 and ("尽调 -¥" .. math.floor(inv.cost)) or "免费尽调",
                    action = "investigate_pd",
                    data = { key = inv.key, cost = inv.cost or 0 },
                    accent = "cyan", openVar = "cyan",
                    cooldownAfter = 5.5, dismissCooldown = 55.0,
                }))
                break
            end
        end
    end

    -- 5. 待处置硬件整批（全阶段）
    if p2.pendingBox then
        local pb = p2.pendingBox
        local canInstall = isHardwareBoxUpgradeable(s, pb)
        local rName, rIcon = pickReporter(s, "hardware")
        if canInstall then
            push(makeCard({
                key = "resolve_hw_box",
                tier = 1, priority = 2,
                tag = rName .. "汇报 · 硬件入库",
                title = string.format("直装待处理「%s」？", pb.name or "硬件"),
                sub = string.format("免费升1级%s，省下大笔升级预算", pb.upgradeName or "配置"),
                icon = rIcon,
                openLabel = "免费装机",
                action = "resolve_hw_box",
                data = { mode = "install", name = pb.name },
                accent = "gold", openVar = "gold",
                cooldownAfter = 5.0, dismissCooldown = 40.0,
            }))
        else
            local sellAmt = math.floor(pb.sellCash or 800)
            push(makeCard({
                key = "resolve_hw_box",
                tier = 1, priority = 2,
                tag = rName .. "汇报 · 硬件变现",
                title = string.format("转卖闲置「%s」？", pb.name or "硬件"),
                sub = string.format("对应档位已满，二手出掉立收+%s", fmtMoney(sellAmt)),
                icon = rIcon,
                openLabel = "变现 +" .. fmtMoney(sellAmt),
                action = "resolve_hw_box",
                data = { mode = "sell", name = pb.name },
                accent = "gold", openVar = "gold",
                cooldownAfter = 5.0, dismissCooldown = 40.0,
            }))
        end
    end

    -- 6. 每日免费签到（prep / running）
    if (stage == "prep" or stage == "running") and CafeSim.CanClaimCheckinToday(s) then
        local streak = (p2.checkinStreak or 0) % 7 + 1
        local rw = findCheckinReward(streak)
        local rName, rIcon = pickReporter(s, "finance")
        local repTxt = rw.rep and string.format("，口碑+%.2f★", rw.rep) or ""
        push(makeCard({
            key = "checkin",
            tier = 1, priority = 3,
            tag = rName .. "提醒 · 每日签到",
            title = "领取今日免费签到福利？",
            sub = string.format("%s，白拿+%s%s", rw.label, fmtMoney(rw.cash), repTxt),
            icon = rIcon,
            openLabel = "领取 +" .. fmtMoney(rw.cash),
            action = "checkin",
            accent = "gold", openVar = "gold",
            cooldownAfter = 4.5, dismissCooldown = 50.0,
        }))
    end

    -- 7. 前台收银气泡（running）
    if stage == "running" and not CafeSim.HasAutoCashStaff(s) then
        local coinIds, total = {}, 0
        for _, bubble in ipairs((p2.daily and p2.daily.bubbles) or {}) do
            if bubble.kind == "coin" then
                coinIds[#coinIds + 1] = bubble.id
                total = total + math.floor(tonumber(bubble.amount) or 0)
            end
        end
        if #coinIds > 0 then
            local rName, rIcon = pickReporter(s, "ops")
            push(makeCard({
                key = "collect_cash",
                tier = 1, priority = 3,
                tag = rName .. "汇报 · 前台收银",
                title = string.format("一键收齐%s营业款？", fmtMoney(total)),
                sub = string.format("柜台有%d笔待结账气泡，点一下全入账", #coinIds),
                icon = rIcon,
                openLabel = "收款 +" .. fmtMoney(total),
                action = "collect_cash",
                data = coinIds,
                accent = "gold", openVar = "gold",
                cooldownAfter = 4.5, dismissCooldown = 35.0,
            }))
        end
    end

    -- 8. 开启自动补货（prep / running）
    if (stage == "prep" or stage == "running") and CafeSim.CanAutoRestock(s) and not p2.autoRestock then
        local rName, rIcon = pickReporter(s, "bar")
        push(makeCard({
            key = "toggle_auto_restock",
            tier = 2, priority = 3,
            tag = rName .. "建议 · 省心运营",
            title = "开启水吧低库存自动补货？",
            sub = "营业中缺货也能9折补，留足周转金",
            icon = rIcon,
            openLabel = "开启自动",
            action = "toggle_auto_restock",
            accent = "cyan", openVar = "cyan",
            cooldownAfter = 5.0, dismissCooldown = 60.0,
        }))
    end

    -- 9. 水吧补货（prep / running）
    if (stage == "prep" or (stage == "running" and (p2.minute or 0) < 23 * 60))
        and not (CafeSim.CanAutoRestock(s) and p2.autoRestock) then
        local st = p2.barStock or {}
        local critical = (st.drinks or 0) < 5 or (st.noodles or 0) < 5 or (st.meals or 0) < 3
        local low = critical or (st.drinks or 0) < 10 or (st.noodles or 0) < 10 or (st.meals or 0) < 6
        if low then
            local canBuy, cost, count = CafeSim.RestockQuote(s)
            if canBuy then
                local rName, rIcon = pickReporter(s, "bar")
                push(makeCard({
                    key = "restock",
                    tier = critical and 1 or 2,
                    priority = critical and 2 or 3,
                    tag = rName .. "汇报 · 水吧补货",
                    title = critical and "水吧快断货，立刻补齐？" or "水吧库存偏低，9折补货？",
                    sub = string.format("共补%d类热销货架，合计%s防断供", math.floor(count), fmtMoney(cost)),
                    icon = rIcon,
                    openLabel = "补货 -" .. fmtMoney(cost),
                    action = "restock",
                    data = { cost = cost },
                    accent = critical and "danger" or "cyan",
                    openVar = critical and "gold" or "cyan",
                    cooldownAfter = 5.5, dismissCooldown = 45.0,
                }))
            end
        end
    end

    -- 10. 智能分时调价（全阶段，基于真实客群心理价）
    local priceSug = computePriceSuggestion(s)
    if priceSug then
        local rName, rIcon = pickReporter(s, "pricing")
        local isRaise = priceSug.delta > 0
        local nextVal = priceSug.cur + priceSug.delta
        local absD = math.abs(priceSug.delta)
        push(makeCard({
            key = string.format("price_%s_%s", priceSug.zone, priceSug.slot),
            dismissKey = string.format("price_%s_%s", priceSug.zone, priceSug.slot),
            tier = 2, priority = 3,
            tag = rName .. (isRaise and "建议 · 涨价增收" or "建议 · 降价稳客"),
            title = isRaise
                and string.format("%s%s偏低，涨¥%d？", priceSug.zName, priceSug.slotName, absD)
                or string.format("%s%s偏高，降¥%d？", priceSug.zName, priceSug.slotName, absD),
            sub = isRaise
                and string.format("现配置口碑撑得住，¥%d→¥%d%s多赚网费", priceSug.cur, nextVal, priceSug.unit)
                or string.format("定价超出心理价，¥%d→¥%d%s稳住上座率", priceSug.cur, nextVal, priceSug.unit),
            icon = rIcon,
            openLabel = isRaise
                and string.format("涨¥%d至¥%d", absD, nextVal)
                or string.format("降¥%d至¥%d", absD, nextVal),
            action = "adjust_price",
            data = {
                zone = priceSug.zone,
                slot = priceSug.slot,
                delta = priceSug.delta,
                expectedCur = priceSug.cur,
            },
            accent = isRaise and "gold" or "cyan",
            openVar = isRaise and "gold" or "cyan",
            cooldownAfter = 5.5, dismissCooldown = 50.0,
        }))
    end

    -- 11. 硬件升级（全阶段）
    for _, key in ipairs(UPGRADE_PRIORITY) do
        local u = findUpgradeCfg(key)
        if u then
            local curLv = (p2.upgrades and p2.upgrades[key]) or 0
            if curLv < (u.maxLv or 1) then
                local cost = math.floor((u.costs and u.costs[curLv + 1]) or 99999)
                local buf = math.max(1200, math.floor(cost * 0.12))
                if cash >= cost + buf then
                    local rName, rIcon = pickReporter(s, "hardware")
                    local nextLabel = (u.labels and u.labels[curLv + 1]) or ("Lv." .. (curLv + 1))
                    push(makeCard({
                        key = "upgrade_" .. key,
                        dismissKey = "buy_upgrade:" .. key,
                        tier = 2, priority = 3,
                        tag = rName .. "建议 · 硬件升级",
                        title = string.format("把%s升到%s？", u.name, nextLabel),
                        sub = string.format("预算充足，花%s立涨口碑与上座吸引力", fmtMoney(cost)),
                        icon = rIcon,
                        openLabel = "升级 -" .. fmtMoney(cost),
                        action = "buy_upgrade",
                        data = { key = key, expectedLv = curLv, cost = cost },
                        accent = "cyan", openVar = "cyan",
                        cooldownAfter = 5.5, dismissCooldown = 60.0,
                    }))
                    break
                end
            end
        end
    end

    -- 12. 功能分区扩建（全阶段）
    for _, key in ipairs(ZONE_PRIORITY) do
        local z = findZoneCfg(key)
        if z and not (p2.zones and p2.zones[key]) and cash >= (z.cost + 1500) then
            local rName, rIcon = pickReporter(s, "expand")
            local bonusTxt = (z.capBonus or 0) > 0
                and string.format("机位+%d，口碑+0.12★", math.floor(z.capBonus))
                or "大幅抬升客单价与夜间留存"
            push(makeCard({
                key = "zone_" .. key,
                dismissKey = "unlock_zone:" .. key,
                tier = 2, priority = 3,
                tag = rName .. "汇报 · 分区扩建",
                title = string.format("扩建「%s」吗？", z.name),
                sub = string.format("花%s落成，%s", fmtMoney(z.cost), bonusTxt),
                icon = rIcon,
                openLabel = "扩建 -" .. fmtMoney(z.cost),
                action = "unlock_zone",
                data = { key = key, cost = z.cost },
                accent = "gold", openVar = "gold",
                cooldownAfter = 6.0, dismissCooldown = 60.0,
            }))
            break
        end
    end

    -- 13. 员工招聘（全阶段，不限于首日0人）
    local baseNet = State.EstimateP2DailyNet(s)
    local bestCand, bestScore, bestIsFree, bestFee, bestNextNet = nil, -999999, false, 0, baseNet
    for _, c in ipairs(P2Data.STAFF_CANDIDATES) do
        if not hasStaff(s, c.id) then
            local isFree = (c.id == "suwanqing_mgr" and p2.suwanqingRetained == true)
            local fee = isFree and 0 or (c.wage * 2)
            local buf = isFree and 0 or math.max(1500, c.wage * 8)
            if cash >= fee + buf then
                local nextNet = State.EstimateP2DailyNet(s, { hireId = c.id })
                local gain = nextNet - baseNet
                local solvesNeed = staffResolvesAnyOpenNeed(s, c.id)
                local worthIt = isFree or (cash >= fee + CafeSim.CashReserve(s) + 2 * c.wage
                    and (gain > 0 or (solvesNeed and cash >= 12000)))
                if worthIt then
                    local score = (isFree and 100000 or 0) + (solvesNeed and 400 or 0) + gain
                    if score > bestScore then
                        bestScore = score
                        bestCand = c
                        bestIsFree = isFree
                        bestFee = fee
                        bestNextNet = nextNet
                    end
                end
            end
        end
    end
    if bestCand then
        local rName, rIcon = pickReporter(s, "finance")
        local subTxt = bestIsFree
            and string.format("0入职0日薪，日净%s→%s", fmtMoney(baseNet), fmtMoney(bestNextNet))
            or string.format("入职%s·日薪¥%d，省心自动管店提效", fmtMoney(bestFee), math.floor(bestCand.wage))
        push(makeCard({
            key = "hire_" .. bestCand.id,
            dismissKey = "hire_staff:" .. bestCand.id,
            tier = bestIsFree and 1 or 2,
            priority = bestIsFree and 2 or 3,
            tag = rName .. (bestIsFree and "报到 · 免费留任" or "建议 · 增配人手"),
            title = bestIsFree and ("让" .. bestCand.name .. "免费上岗？") or ("聘用" .. bestCand.name .. "？"),
            sub = subTxt,
            icon = rIcon,
            openLabel = bestIsFree and "免费上岗" or ("聘用 -" .. fmtMoney(bestFee)),
            action = "hire_staff",
            data = { id = bestCand.id, fee = bestFee },
            accent = bestIsFree and "gold" or "cyan",
            openVar = bestIsFree and "gold" or "cyan",
            cooldownAfter = 5.5, dismissCooldown = 65.0,
        }))
    end

    -- 14. 正版授权与营销推广（全阶段）
    if not p2.licensed and cash >= 3600 then
        local rName, rIcon = pickReporter(s, "marketing")
        push(makeCard({
            key = "mkt_license",
            dismissKey = "run_marketing:license",
            tier = 2, priority = 3,
            tag = rName .. "提醒 · 正版合规",
            title = "补办15天正版游戏授权？",
            sub = "花¥2800免版权罚款，口碑立涨+0.12★",
            icon = rIcon,
            openLabel = "办授权 -¥2.8k",
            action = "run_marketing",
            data = { id = "license", cost = 2800 },
            accent = "gold", openVar = "gold",
            cooldownAfter = 5.5, dismissCooldown = 55.0,
        }))
    elseif not p2.promoActive and cash >= 4200 and (p2.reputation or 3.0) < 4.8 then
        local rName, rIcon = pickReporter(s, "marketing")
        push(makeCard({
            key = "mkt_local",
            dismissKey = "run_marketing:promo",
            tier = 2, priority = 4,
            tag = rName .. "建议 · 营销拉客",
            title = "开同城电竞联赛推广吗？",
            sub = "花¥2200持续10天，口碑日+0.08★反制对门",
            icon = rIcon,
            openLabel = "推广 -¥2.2k",
            action = "run_marketing",
            data = { id = "promo_local", cost = 2200 },
            accent = "cyan", openVar = "cyan",
            cooldownAfter = 6.0, dismissCooldown = 60.0,
        }))
    elseif not p2.promoActive and cash >= 1600 then
        local rName, rIcon = pickReporter(s, "marketing")
        push(makeCard({
            key = "mkt_night",
            dismissKey = "run_marketing:promo",
            tier = 2, priority = 4,
            tag = rName .. "建议 · 夜场促销",
            title = "发通宵搬砖包夜券吗？",
            sub = "花¥800持续7天，夜间上座率+18%",
            icon = rIcon,
            openLabel = "启动 -¥800",
            action = "run_marketing",
            data = { id = "promo_night", cost = 800 },
            accent = "cyan", openVar = "cyan",
            cooldownAfter = 6.0, dismissCooldown = 60.0,
        }))
    elseif cash < 1200 and (p2.promoRechargeCd or 0) <= 0 then
        local rName, rIcon = pickReporter(s, "marketing")
        push(makeCard({
            key = "mkt_recharge",
            dismissKey = "run_marketing:recharge",
            tier = 2, priority = 3,
            tag = rName .. "急报 · 现金流",
            title = "开充100送30速回现？",
            sub = "公司公账偏紧，0成本立收会员充值周转",
            icon = rIcon,
            openLabel = "回笼资金",
            action = "run_marketing",
            data = { id = "promo_recharge", cost = 0 },
            accent = "gold", openVar = "gold",
            cooldownAfter = 5.5, dismissCooldown = 60.0,
        }))
    end

    -- 15. 职业电竞俱乐部（转会签约 / 基地设施 / 职业联赛）& 商业扩张
    local ex = p2.expansion or {}
    if ex.esportsTeam then
        local club = EsportsClub.Ensure(s)
        -- 15a. 职业联赛出征建议（点击直接进入赛前 BP 与实况直播间）
        if EsportsClub.CanPlayToday(s) then
            local nextLg = EsportsClub.GetNextLeague(s)
            if nextLg then
                local stCfg, stIdx = EsportsClub.GetCurrentStage(s, nextLg.id)
                local fee = EsportsClub.GetStageFee(nextLg, stIdx)
                local teamPow = EsportsClub.GetTeamPower(s)
                if teamPow >= math.floor(((stCfg and stCfg.recPower) or nextLg.recPower or 1850) * 0.80) and cash >= fee then
                    local rName, rIcon = pickReporter(s, "tourney")
                    push(makeCard({
                        key = "play_pro_league",
                        dismissKey = "play_pro_league:" .. nextLg.id,
                        tier = 2, priority = 3,
                        tag = rName .. "战报 · 职业联赛",
                        title = string.format("出征%s(%s)？", nextLg.short, (stCfg and stCfg.name) or "决赛"),
                        sub = string.format("BO%d战%s · 战力%d/%d，进BP指挥出征", (stCfg and stCfg.bo) or 3, (stCfg and stCfg.rival) or nextLg.rival, teamPow, (stCfg and stCfg.recPower) or nextLg.recPower),
                        icon = rIcon,
                        openLabel = "进场 BP ›",
                        action = "play_pro_league",
                        data = { leagueId = nextLg.id, fee = fee },
                        accent = "gold", openVar = "gold",
                        cooldownAfter = 6.0, dismissCooldown = 55.0,
                    }))
                end
            end
        end
        -- 15a2. 俱乐部理疗休整 / 约训练赛 / 个人特训建议
        if (club.form or 82) < 60 and EsportsClub.CanRehabToday(s) then
            local rCost = EsportsClub.GetRehabCost(s)
            if cash >= rCost + 8000 then
                local rName, rIcon = pickReporter(s, "tourney")
                push(makeCard({
                    key = "club_rehab",
                    dismissKey = "club_rehab",
                    tier = 2, priority = 3,
                    tag = rName .. "提醒 · 选手状态",
                    title = "安排全队护腕理疗？",
                    sub = string.format("当前状态%d偏低！花%s恢复状态防掉队", club.form or 0, fmtMoney(rCost)),
                    icon = rIcon,
                    openLabel = "理疗 -" .. fmtMoney(rCost),
                    action = "club_rehab",
                    data = { cost = rCost },
                    accent = "cyan", openVar = "cyan",
                    cooldownAfter = 6.0, dismissCooldown = 55.0,
                }))
            end
        elseif (club.synergy or 55) < 85 and (club.form or 82) >= 55 and EsportsClub.CanScrimToday(s) then
            local sCost = EsportsClub.GetScrimCost(s)
            if cash >= sCost + 12000 then
                local rName, rIcon = pickReporter(s, "tourney")
                push(makeCard({
                    key = "club_scrim",
                    dismissKey = "club_scrim",
                    tier = 2, priority = 4,
                    tag = rName .. "建议 · 战队磨合",
                    title = "今天约一场强队训练赛？",
                    sub = string.format("当前默契%d%%，花%s大幅提默契稳战力", club.synergy or 0, fmtMoney(sCost)),
                    icon = rIcon,
                    openLabel = "约训 -" .. fmtMoney(sCost),
                    action = "club_scrim",
                    data = { cost = sCost },
                    accent = "cyan", openVar = "cyan",
                    cooldownAfter = 6.0, dismissCooldown = 60.0,
                }))
            end
        end
        for _, r in ipairs(P2Data.PRO_ROLES or {}) do
            if EsportsClub.CanTrainRoleToday(s, r.id) then
                local tCost = EsportsClub.GetTrainCost(s, r.id)
                local rInfo = EsportsClub.GetRoleInfo(s, r.id)
                if tCost > 0 and cash >= tCost + 18000 then
                    local rName, rIcon = pickReporter(s, "tourney")
                    push(makeCard({
                        key = "train_pro_" .. r.id,
                        dismissKey = "train_pro_player:" .. r.id,
                        tier = 2, priority = 4,
                        tag = rName .. "汇报 · 个人特训",
                        title = string.format("给%s「%s」加练？", r.name, rInfo.displayName),
                        sub = string.format("花%s升至Lv.%d，基础战力+12%%且默契+2", fmtMoney(tCost), rInfo.trainLv + 1),
                        icon = rIcon,
                        openLabel = "特训 -" .. fmtMoney(tCost),
                        action = "train_pro_player",
                        data = { roleId = r.id, cost = tCost },
                        accent = "cyan", openVar = "cyan",
                        cooldownAfter = 6.0, dismissCooldown = 60.0,
                    }))
                    break
                end
            end
        end
        -- 15b. 签约更高阶职业选手 / 老友破境
        for _, r in ipairs(P2Data.PRO_ROLES or {}) do
            local nextP, curP = EsportsClub.GetNextUpgradeForRole(s, r.id)
            if nextP and cash >= (nextP.cost or 0) + 15000 then
                local rName, rIcon = pickReporter(s, "tourney")
                local curBase = (curP and (curP.basePower or curP.power)) or 0
                local delta = math.max(0, (nextP.power or 0) - curBase)
                local isAwk = (nextP.isAwaken == true)
                push(makeCard({
                    key = "sign_pro_" .. r.id,
                    dismissKey = "sign_pro_player:" .. r.id,
                    tier = 2, priority = 3,
                    tag = rName .. (isAwk and "汇报 · 老友破境" or "汇报 · 转会市场"),
                    title = isAwk and string.format("让%s「%s」破境？", r.name, nextP.name) or string.format("签下%s「%s」？", r.name, nextP.name),
                    sub = string.format("花%s，基础战力+%d%s", fmtMoney(nextP.cost), delta, isAwk and "且默契+4" or "（需磨合-12）"),
                    icon = rIcon,
                    openLabel = (isAwk and "破境 -" or "签约 -") .. fmtMoney(nextP.cost),
                    action = "sign_pro_player",
                    data = { roleId = r.id, playerId = nextP.id, tier = nextP.tier, cost = nextP.cost },
                    accent = "cyan", openVar = "gold",
                    cooldownAfter = 6.0, dismissCooldown = 60.0,
                }))
                break
            end
        end
        -- 15c. 升级俱乐部基地设施
        for _, fac in ipairs(P2Data.CLUB_FACILITIES or {}) do
            local lv = (club and club.facilities and club.facilities[fac.id]) or 0
            if lv < (fac.maxLv or 5) then
                local cost = fac.costs[lv + 1] or 0
                if cash >= cost + 12000 then
                    local nextPow = (fac.powers[lv + 1] or 0) - ((lv > 0 and fac.powers[lv]) or 0)
                    local rName, rIcon = pickReporter(s, "hardware")
                    push(makeCard({
                        key = "club_fac_" .. fac.id,
                        dismissKey = "upgrade_club_fac:" .. fac.id,
                        tier = 2, priority = 4,
                        tag = rName .. "汇报 · 俱乐部基地",
                        title = string.format("升级%s至Lv.%d？", fac.name, lv + 1),
                        sub = string.format("花%s，全队战力+%d冲世界冠军", fmtMoney(cost), nextPow),
                        icon = rIcon,
                        openLabel = "升级 -" .. fmtMoney(cost),
                        action = "upgrade_club_fac",
                        data = { facId = fac.id, expectedLv = lv, cost = cost },
                        accent = "cyan", openVar = "cyan",
                        cooldownAfter = 6.5, dismissCooldown = 65.0,
                    }))
                    break
                end
            end
        end
    end

    if curShare >= PanDian.BOSS_SHARE_MIN or cash >= 250000 then
        for _, expId in ipairs(EXPANSION_PRIORITY) do
            local item = findExpansionCfg(expId)
            if item then
                local eligible = false
                if expId == "studio_b" then eligible = not ex.studioBranch
                elseif expId == "team" then eligible = not ex.esportsTeam
                elseif expId == "hotel" then eligible = not ex.esportsHotel
                elseif expId == "branch" then eligible = (ex.branches or 1) < Expansion.MAX_EMPIRE_BRANCHES
                end
                if eligible then
                    local cost = Expansion.GetItemCost(s, item)
                    if cash >= cost + 5000 then
                        local rName, rIcon = pickReporter(s, "expand")
                        push(makeCard({
                            key = "exp_" .. expId,
                            dismissKey = "buy_expansion:" .. expId,
                            tier = 2, priority = 3,
                            tag = rName .. "汇报 · 版图扩张",
                            title = string.format("推进「%s」？", item.name),
                            sub = string.format("资金已备齐，花%s扩张帝国拉升日收", fmtMoney(cost)),
                            icon = rIcon,
                            openLabel = "扩张 -" .. fmtMoney(cost),
                            action = "buy_expansion",
                            data = { id = expId, cost = cost },
                            accent = "gold", openVar = "gold",
                            cooldownAfter = 6.5, dismissCooldown = 70.0,
                        }))
                        break
                    end
                end
            end
        end
    end

    if ((ex.branches or 1) >= 5 or ex.empireUnlocked) and (ex.brandLv or 0) < Expansion.MAX_BRAND_LV then
        local cost = Expansion.GetBrandUpgradeCost(s)
        if cash >= cost + 10000 then
            local rName, rIcon = pickReporter(s, "expand")
            local nextLv = math.floor(ex.brandLv or 0) + 1
            push(makeCard({
                key = "upgrade_brand",
                tier = 2, priority = 4,
                tag = rName .. "汇报 · 品牌精装",
                title = string.format("品牌精装升至Lv.%d？", nextLv),
                sub = string.format("花%s，全店营收+4%%且估值乘数+5%%", fmtMoney(cost)),
                icon = rIcon,
                openLabel = "精装 -" .. fmtMoney(cost),
                action = "upgrade_brand",
                data = { expectedLv = math.floor(ex.brandLv or 0), cost = cost },
                accent = "gold", openVar = "gold",
                cooldownAfter = 6.5, dismissCooldown = 75.0,
            }))
        end
    end

    if ex.esportsTeam and (ex.teamWins or 0) >= 3 and (ex.teamTrainLv or 0) < Expansion.MAX_TRAIN_LV then
        local cost = Expansion.GetTeamTrainCost(s)
        if cash >= cost + 10000 then
            local rName, rIcon = pickReporter(s, "tourney")
            local nextLv = math.floor(ex.teamTrainLv or 0) + 1
            push(makeCard({
                key = "train_team",
                tier = 2, priority = 4,
                tag = rName .. "汇报 · 战队集训",
                title = string.format("安排赛前集训Lv.%d？", nextLv),
                sub = string.format("花%s，超级联赛胜率再+3%%", fmtMoney(cost)),
                icon = rIcon,
                openLabel = "集训 -" .. fmtMoney(cost),
                action = "train_team",
                data = { expectedLv = math.floor(ex.teamTrainLv or 0), cost = cost },
                accent = "cyan", openVar = "cyan",
                cooldownAfter = 6.5, dismissCooldown = 75.0,
            }))
        end
    end

    -- 16. 营业推进（prep / report）
    if stage == "prep" then
        push(makeCard({
            key = "open_day",
            tier = 3, priority = 4,
            tag = "小刘提醒 · 开门营业",
            title = "今天准备开门迎客吗？",
            sub = Season.Brief(s),
            icon = "Textures/ui_hd/icons/cafe/open.jpg",
            openLabel = "开门营业",
            action = "open_day",
            accent = "gold", openVar = "gold",
            cooldownAfter = 5.0, dismissCooldown = 35.0,
        }))
    elseif stage == "report" then
        push(makeCard({
            key = "next_day",
            tier = 3, priority = 4,
            tag = "苏晚晴汇报 · 日报已结",
            title = "收好账目开启新一天？",
            sub = "昨日营收已结算完毕，点确定进次日筹备",
            icon = "Textures/ui_hd/icons/cafe/report.jpg",
            openLabel = "开启次日",
            action = "next_day",
            accent = "gold", openVar = "gold",
            cooldownAfter = 5.0, dismissCooldown = 35.0,
        }))
    end

    -- 17. 员工临场请示微事件（running，每天最多 2 次不重复）
    if stage == "running" then
        local mState = syncMicroDay(s, rt)
        local usedMap = (mState and mState.p2MicroUsed) or {}
        local usedCount = (mState and mState.p2MicroCount) or 0
        if usedCount < 2 then
            local availMicro = {}
            for _, ev in ipairs(MICRO_EVENTS) do
                if not usedMap[ev.id] and cash >= (ev.cost or 0) and not isDismissed(dismissedUntil, "micro:" .. ev.id, nowSec) then
                    availMicro[#availMicro + 1] = ev
                end
            end
            if #availMicro > 0 then
                local pickIdx = ((math.max(1, math.floor(sequence or 1)) + math.floor(s.day or 1) - 1) % #availMicro) + 1
                local ev = availMicro[pickIdx]
                local rName, rIcon = pickReporter(s, ev.role)
                push(makeCard({
                    key = "micro_" .. ev.id,
                    dismissKey = "micro:" .. ev.id,
                    tier = 3, priority = 4,
                    tag = rName .. "请示 · " .. ev.tag,
                    title = ev.title,
                    sub = ev.sub,
                    icon = rIcon,
                    openLabel = ev.yes,
                    action = "staff_micro_event",
                    data = { id = ev.id, cost = ev.cost or 0 },
                    accent = "cyan", openVar = "gold",
                    cooldownAfter = 6.5, dismissCooldown = 90.0,
                }))
            end
        end
    end

    local seq = math.max(1, math.floor(sequence or 1))
    if #tier1 > 0 then
        return tier1[((seq - 1) % #tier1) + 1]
    end
    if #tier2 > 0 then
        -- 在筹备/结算阶段，每 3 轮顺带插一次推进营业提醒，防止玩家只想推进天数
        if #tier3 > 0 and (stage == "prep" or stage == "report") and (seq % 3 == 0) then
            return tier3[1]
        end
        return tier2[((seq - 1) % #tier2) + 1]
    end
    if #tier3 > 0 then
        return tier3[((seq - 1) % #tier3) + 1]
    end
    return nil
end

function CafeGuidance.IsStillValid(s, guide)
    if not s or s.phase ~= 2 or not s.p2 or not guide then return false end
    local p2 = s.p2
    local d = guide.data or {}
    local cash = math.floor(State.GetCompanyCash(s) or 0)
    local personalCash = math.floor(tonumber(s.cash) or 0)
    local act = guide.action

    if act == "resolve_complaint" then
        if p2.stage ~= "running" or not d.title then return false end
        for _, c in ipairs((p2.daily and p2.daily.complaints) or {}) do
            if c.title == d.title then
                return not CafeSim.CanStaffResolveNeed(s, c.need)
            end
        end
        return false
    elseif act == "collect_cash" then
        if p2.stage ~= "running" then return false end
        local wanted = {}
        for _, id in ipairs(d) do wanted[id] = true end
        for _, b in ipairs((p2.daily and p2.daily.bubbles) or {}) do
            if b.kind == "coin" and wanted[b.id] then return true end
        end
        return false
    elseif act == "checkin" then
        return (p2.stage == "prep" or p2.stage == "running") and CafeSim.CanClaimCheckinToday(s)
    elseif act == "open_day" then
        return p2.stage == "prep"
    elseif act == "next_day" then
        return p2.stage == "report"
    elseif act == "buy_shares" then
        local pd = PanDian.RecomputeTerms(s)
        local cur = math.floor(pd.sharePct or 0)
        if cur >= 100 then return false end
        if d.expectedShare ~= nil and cur ~= d.expectedShare then return false end
        local pct = math.floor(d.pct or 1)
        return personalCash >= pct * math.floor(pd.pricePerShare or 6000)
    elseif act == "investigate_pd" then
        local pd = PanDian.RecomputeTerms(s)
        if (pd.sharePct or 0) >= 100 or not d.key then return false end
        if pd.investigated and pd.investigated[d.key] then return false end
        return personalCash >= math.floor(d.cost or 0)
    elseif act == "adjust_price" then
        if not d.zone or not d.slot or not p2.prices or not p2.prices[d.zone] then return false end
        local hallCap, espCap, boothCap = CafeSim.ZoneCapacities(s)
        local capMap = { hall = hallCap, esports = espCap, booth = boothCap }
        if (capMap[d.zone] or 0) <= 0 then return false end
        return math.floor(tonumber(p2.prices[d.zone][d.slot]) or -1) == d.expectedCur
    elseif act == "buy_upgrade" then
        local u = findUpgradeCfg(d.key)
        if not u then return false end
        local curLv = (p2.upgrades and p2.upgrades[d.key]) or 0
        if curLv ~= d.expectedLv or curLv >= (u.maxLv or 1) then return false end
        local cost = math.floor((u.costs and u.costs[curLv + 1]) or 99999)
        return cash >= cost
    elseif act == "unlock_zone" then
        local z = findZoneCfg(d.key)
        if not z or (p2.zones and p2.zones[d.key]) then return false end
        return cash >= math.floor(z.cost or 0)
    elseif act == "hire_staff" then
        if not d.id or hasStaff(s, d.id) then return false end
        local isFree = (d.id == "suwanqing_mgr" and p2.suwanqingRetained == true)
        if isFree then return true end
        for _, c in ipairs(P2Data.STAFF_CANDIDATES) do
            if c.id == d.id then
                return cash >= math.floor(c.wage * 2)
            end
        end
        return false
    elseif act == "toggle_auto_restock" then
        return CafeSim.CanAutoRestock(s) and not p2.autoRestock
    elseif act == "restock" then
        if (p2.stage ~= "prep" and p2.stage ~= "running") then return false end
        if CafeSim.CanAutoRestock(s) and p2.autoRestock then return false end
        local canBuy = CafeSim.RestockQuote(s)
        return canBuy
    elseif act == "run_marketing" then
        if d.id == "license" then return not p2.licensed and cash >= 2800
        elseif d.id == "promo_recharge" then return (p2.promoRechargeCd or 0) <= 0
        elseif d.id == "promo_night" then return not p2.promoActive and cash >= 800
        elseif d.id == "promo_local" then return not p2.promoActive and cash >= 2200
        end
        return false
    elseif act == "rival_action" then
        local snap = Competitor.GetSnapshot(s)
        if not snap.active or snap.acquired then return false end
        if d.id == "acquire_rival" then
            return snap.threat <= 25 and snap.countered >= 3 and cash >= 68000
        end
        if ((p2.competitor and p2.competitor.actionDay) or 0) == (s.day or 1) then return false end
        return cash >= math.floor(d.cost or 0)
    elseif act == "reserve_regular" then
        if d.expectedDay ~= s.day or not d.id then return false end
        local st = Regulars.Status(s)
        if not st.canBook then return false end
        return Competitor.Target(s, d.id)
    elseif act == "buy_expansion" then
        local ex = p2.expansion or {}
        local item = findExpansionCfg(d.id)
        if not item then return false end
        if d.id == "branch" and (ex.branches or 1) >= Expansion.MAX_EMPIRE_BRANCHES then return false end
        if d.id == "hotel" and ex.esportsHotel then return false end
        if d.id == "studio_b" and ex.studioBranch then return false end
        if d.id == "team" and ex.esportsTeam then return false end
        return cash >= math.floor(Expansion.GetItemCost(s, item))
    elseif act == "upgrade_brand" then
        local ex = p2.expansion or {}
        if not ((ex.branches or 1) >= 5 or ex.empireUnlocked) then return false end
        if math.floor(ex.brandLv or 0) ~= d.expectedLv then return false end
        if math.floor(ex.brandLv or 0) >= Expansion.MAX_BRAND_LV then return false end
        return cash >= math.floor(Expansion.GetBrandUpgradeCost(s))
    elseif act == "train_team" then
        local ex = p2.expansion or {}
        if not ex.esportsTeam or (ex.teamWins or 0) < 3 then return false end
        if math.floor(ex.teamTrainLv or 0) ~= d.expectedLv then return false end
        if math.floor(ex.teamTrainLv or 0) >= Expansion.MAX_TRAIN_LV then return false end
        return cash >= math.floor(Expansion.GetTeamTrainCost(s))
    elseif act == "play_pro_league" then
        return EsportsClub.CanPlayToday(s) and cash >= math.floor(d.fee or 2000)
    elseif act == "club_scrim" then
        return EsportsClub.CanScrimToday(s) and cash >= math.floor(EsportsClub.GetScrimCost(s))
    elseif act == "club_rehab" then
        return EsportsClub.CanRehabToday(s) and cash >= math.floor(EsportsClub.GetRehabCost(s))
    elseif act == "train_pro_player" then
        return EsportsClub.CanTrainRoleToday(s, d.roleId) and cash >= math.floor(EsportsClub.GetTrainCost(s, d.roleId))
    elseif act == "sign_pro_player" then
        local nextP = EsportsClub.GetNextUpgradeForRole(s, d.roleId)
        return nextP ~= nil and nextP.id == d.playerId and (not d.tier or nextP.tier == d.tier) and cash >= math.floor(nextP.cost or 0)
    elseif act == "upgrade_club_fac" then
        local club = EsportsClub.Ensure(s)
        local fac = EsportsClub.GetFacilityCfg(d.facId)
        if not club or not fac then return false end
        local lv = club.facilities[d.facId] or 0
        if lv ~= d.expectedLv or lv >= (fac.maxLv or 5) then return false end
        return cash >= math.floor(fac.costs[lv + 1] or 0)
    elseif act == "play_tourney" then
        local ex = p2.expansion or {}
        if not ex.esportsTeam or not Expansion.CanPlayTournamentToday(s) then return false end
        local tier = Expansion.GetTournamentTier(s)
        return cash >= math.floor(tier.fee or 1500)
    elseif act == "resolve_hw_box" then
        return p2.pendingBox ~= nil
    elseif act == "staff_micro_event" then
        if p2.stage ~= "running" then return false end
        local ev = findMicroEvent(d.id)
        if not ev then return false end
        return cash >= math.floor(ev.cost or 0)
    end
    return false
end

function CafeGuidance.Resolve(s, guide, rng, prefs, rt)
    if not CafeGuidance.IsStillValid(s, guide) then
        return false, nil
    end
    local p2 = s.p2
    local d = guide.data or {}
    local act = guide.action

    if act == "hire_staff" then
        return CafeSim.HireStaff(s, d.id), nil
    elseif act == "open_day" then
        CafeSim.StartDay(s)
        return true, nil
    elseif act == "next_day" then
        p2.stage = "prep"
        p2.minute = 9 * 60
        State.Bump(s)
        return true, nil
    elseif act == "checkin" then
        return CafeSim.ClaimCheckin(s), nil
    elseif act == "collect_cash" then
        local wanted = {}
        for _, id in ipairs(d) do wanted[id] = true end
        local toCollect = {}
        for _, b in ipairs((p2.daily and p2.daily.bubbles) or {}) do
            if b.kind == "coin" and wanted[b.id] then
                toCollect[#toCollect + 1] = b.id
            end
        end
        local collected = false
        for _, id in ipairs(toCollect) do
            collected = CafeSim.CollectBubble(s, id, rng) or collected
        end
        if not collected then State.Toast("当前收银气泡已收完") end
        return collected, nil
    elseif act == "resolve_complaint" then
        local complaints = (p2.daily and p2.daily.complaints) or {}
        for index, complaint in ipairs(complaints) do
            if complaint.title == d.title then
                return CafeSim.ResolveComplaint(s, index, complaint.title), nil
            end
        end
        State.Toast("该投诉已处理或已结束")
        return false, nil
    elseif act == "restock" then
        return CafeSim.RestockAll(s), nil
    elseif act == "toggle_auto_restock" then
        if p2.autoRestock then return false, nil end
        return CafeSim.ToggleAutoRestock(s), nil
    elseif act == "buy_shares" then
        local ok, info = PanDian.BuyShares(s, d.pct or 1)
        return ok, { submitLb = ok and info and (info.promotedBoss or (info.sharePct or 0) >= 100) or false, info = info }
    elseif act == "investigate_pd" then
        local ok = PanDian.Investigate(s, d.key)
        return ok, nil
    elseif act == "adjust_price" then
        local ok = CafeSim.AdjustPrice(s, d.zone, d.slot, d.delta or 0)
        if ok then
            local zNames = { hall = "大厅", esports = "电竞", booth = "包厢" }
            local sNames = { day = "白班", night = "晚场", overnight = "包夜" }
            local nv = p2.prices[d.zone][d.slot]
            State.Toast(string.format("采纳调价：%s%s调至¥%d", zNames[d.zone] or d.zone, sNames[d.slot] or d.slot, math.floor(nv)))
        end
        return ok, nil
    elseif act == "buy_upgrade" then
        return CafeSim.BuyUpgrade(s, d.key), nil
    elseif act == "unlock_zone" then
        return CafeSim.UnlockZone(s, d.key), nil
    elseif act == "run_marketing" then
        return CafeSim.RunMarketing(s, d.id), nil
    elseif act == "rival_action" then
        local ok = Competitor.ExecuteAction(s, d.id)
        return ok, { submitLb = ok and d.id == "acquire_rival" or false }
    elseif act == "reserve_regular" then
        local ok = Regulars.Reserve(s, d.id, 1)
        if ok then
            local offer = Regulars.Offer(s, d.id)
            State.Toast(string.format("%s留座成功：%d点到店才计击退", offer.name, offer.hour))
        end
        return ok, nil
    elseif act == "buy_expansion" then
        local ok = Expansion.Buy(s, d.id, prefs)
        return ok, { submitLb = ok }
    elseif act == "upgrade_brand" then
        local ok = Expansion.UpgradeBrand(s, prefs)
        return ok, { submitLb = ok }
    elseif act == "train_team" then
        local ok = Expansion.TrainTeam(s, prefs)
        return ok, { submitLb = ok }
    elseif act == "play_pro_league" then
        return true, { openClubMatch = true }
    elseif act == "club_scrim" then
        local ok = EsportsClub.RunScrim(s, prefs)
        return ok, nil
    elseif act == "club_rehab" then
        local ok = EsportsClub.RunRehab(s, prefs)
        return ok, nil
    elseif act == "train_pro_player" then
        local ok = EsportsClub.TrainRole(s, d.roleId, prefs)
        return ok, { submitLb = ok }
    elseif act == "sign_pro_player" then
        local ok = EsportsClub.SignPlayer(s, d.roleId, prefs)
        return ok, { submitLb = ok }
    elseif act == "upgrade_club_fac" then
        local ok = EsportsClub.UpgradeFacility(s, d.facId, prefs)
        return ok, { submitLb = ok }
    elseif act == "play_tourney" then
        local ok = Expansion.PlayTournament(s, rng, prefs)
        return ok, { submitLb = ok }
    elseif act == "resolve_hw_box" then
        return CafeSim.ResolveHardwareBox(s, d.mode or "install"), nil
    elseif act == "staff_micro_event" then
        local ev = findMicroEvent(d.id)
        if not ev then return false, nil end
        local cost = math.floor(ev.cost or 0)
        if State.GetCompanyCash(s) < cost then
            State.Toast("资金不足 " .. fmtMoney(cost))
            return false, nil
        end
        State.ChargeCompanyCash(s, cost)
        local gain = math.floor(ev.gainCash or 0)
        if gain > 0 then
            State.AddCompanyCash(s, gain)
            if p2.daily then
                p2.daily.revOther = (p2.daily.revOther or 0) + gain
            end
        end
        if ev.rep then
            p2.reputation = math.min(5.0, (p2.reputation or 3.0) + ev.rep)
        end
        if ev.auth then
            CafeSim.AddAuthority(s, ev.auth)
        end
        if ev.xp then
            CafeSim.GainXP(s, ev.xp)
        end
        local mState = syncMicroDay(s, rt)
        if mState then
            mState.p2MicroCount = (mState.p2MicroCount or 0) + 1
            mState.p2MicroUsed[ev.id] = true
        end
        local netCash = gain - cost
        if netCash > 0 then
            Audio.Play("wb_cash")
            State.TriggerCashFx(netCash, ev.tag .. " +" .. fmtMoney(netCash))
        else
            Audio.Play("wb_upgrade")
        end
        State.Toast(ev.toast or "已按员工建议处理完毕")
        State.AddLog(s, "采纳员工请示：" .. (ev.toast or ev.title))
        State.Bump(s)
        return true, nil
    end
    return false, nil
end

return CafeGuidance
