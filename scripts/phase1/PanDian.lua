-- ============================================================================
-- PanDian: Ch4 盘店尽调、谈价与一阶段→二阶段无缝遗产继承转换
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local PanDian = {}

PanDian.INVESTIGATIONS = {
    { key = "ledger",  name = "核查三年账本", cost = 0,   discount = 9000,  downCut = 5000,
      finding = "把节日峰值当均值！水吧赚但上座率有水分。" },
    { key = "pcs",     name = "挨排开机验机", cost = 0,   discount = 14000, downCut = 8000,
      finding = "28台机有9台电源鼓包，接手就得大换！" },
    { key = "xiaoliu", name = "私下问小刘客流", cost = 50,  discount = 8000,  downCut = 4500,
      finding = "对门连锁下月考察租铺，但小刘愿留当店长！" },
    { key = "lease",   name = "查房东剩余租约", cost = 0,   discount = 7000,  downCut = 4000,
      finding = "租约剩3年，但带现成《网吧许可证》过户！" },
}

function PanDian.Investigate(s, key)
    local pd = s.pandian
    if pd.investigated[key] then
        State.Toast("这项尽调已经摸清了")
        return false
    end
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do
        if inv.key == key then
            if inv.cost > 0 and s.cash < inv.cost then
                State.Toast("请小刘喝奶茶买烟套话需要 ¥" .. inv.cost)
                return false
            end
            s.cash = s.cash - inv.cost
            pd.investigated[key] = true
            if key == "xiaoliu" then
                s.npcs.xiaoliu.trust = State.Clamp((s.npcs.xiaoliu.trust or 20) + 15)
            end
            Audio.Play("wb_click")
            State.Toast("发现关键底牌：" .. inv.name)
            State.Bump(s)
            return true, inv.finding
        end
    end
    return false
end

function PanDian.RecomputeTerms(s)
    local pd = s.pandian
    local price = pd.askPrice
    local down = pd.downPayment
    local doneCount = 0
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do
        if pd.investigated[inv.key] then
            price = price - inv.discount
            down = down - inv.downCut
            doneCount = doneCount + 1
        end
    end
    -- 全破 4 项底牌再折 ¥6,000
    if doneCount >= #PanDian.INVESTIGATIONS then
        price = price - 6000
        down = down - 3500
        pd.allCluesDone = true
    else
        pd.allCluesDone = false
    end
    local lwBonus = math.min(8000, math.floor((s.npcs.laowang.trust or 15) * 90))
    pd.negotiatedPrice = math.max(76000, price - lwBonus)
    pd.negotiatedDown = math.max(46000, down - math.floor(lwBonus * 0.6))
end

function PanDian.CompleteTransfer(s, mode)
    -- mode: "full" (一次性付清议价全款) | "installment" (首付 + 后续流水15%分期还)
    local pd = s.pandian
    PanDian.RecomputeTerms(s)

    local payNow, debt
    if mode == "full" then
        payNow = pd.negotiatedPrice
        debt = 0
    else
        payNow = pd.negotiatedDown
        debt = math.max(0, pd.negotiatedPrice - pd.negotiatedDown)
    end

    if s.cash < payNow then
        State.Toast(string.format("资金不足！当前方案需首付 ¥%s", tostring(payNow)))
        return false
    end

    s.cash = s.cash - payNow
    pd.debtLeft = debt
    pd.completed = true

    -- 一阶段→二阶段遗产继承（策划案 §4.6）
    local p2 = s.p2
    s.phase = 2
    s.chapter = 5
    p2.cafeDay = 1
    p2.stage = "prep"
    p2.minute = 9 * 60
    s.achievements.new_boss = true

    -- 1. 小刘留任与老王交接
    if (s.npcs.xiaoliu.trust or 0) >= 40 then
        p2.xiaoliuManager = true
        p2.staff[#p2.staff + 1] = {
            id = "xiaoliu_mgr", name = "小刘(店长)", role = "夜班店长", wage = 160, skill = 92, morale = 90,
        }
    end
    -- 1b. 苏晚晴满 75 好感自动留任二阶段前台主管（0日薪、自动补货与代收）
    local sqTrust = (s.p1.suwanqing and s.p1.suwanqing.trust) or 18
    if sqTrust >= 75 then
        p2.suwanqingRetained = true
        p2.autoRestock = true
        p2.staff[#p2.staff + 1] = {
            id = "suwanqing_mgr", name = "苏晚晴(主管)", role = "前台主管", wage = 0, skill = 96, morale = 98, retained = true,
        }
        p2.reputation = math.min(4.8, p2.reputation + 0.15)
    end
    -- 2. 挂壁经历解锁搬砖党之家路线
    if s.p1.regularBonus or (s.day >= 6) then
        p2.policyBrickFriendly = true
    end
    -- 3. 阿彪信誉达标开启收金点潜质
    if (s.npcs.abiao.trust or 0) >= 35 then
        p2.policyAbiaoDesk = true
    end
    -- 4. 工作室老伙计与高好感熟客继承（修复旧版 pcs 字段死判断）
    local crewCount = 0
    for _, bud in pairs((s.p1 and s.p1.buddies) or {}) do
        if (bud.trust or 0) >= 50 then
            crewCount = crewCount + 1
        end
    end
    if s.p1 and s.p1.crew and #(s.p1.crew.members or {}) > crewCount then
        crewCount = #(s.p1.crew.members or {})
    end
    p2.inheritedCrew = crewCount
    if crewCount > 0 then
        p2.reputation = math.min(4.8, p2.reputation + math.min(0.35, crewCount * 0.1))
        p2.xp = p2.xp + crewCount * 40
    end
    if s.studio and (s.studio.unlocked or (s.studio.seats or s.studio.pcs or 0) > 0) then
        p2.xp = p2.xp + 240
        p2.authority = (p2.authority or 15) + 12
        p2.expansion.studioDiscount = 0.25
    end
    -- 5. 一阶段外设继承进二阶段前台外设档位
    local gearCount = 0
    for _, owned in pairs((s.p1 and s.p1.gear) or {}) do
        if owned then gearCount = gearCount + 1 end
    end
    if gearCount >= 2 then
        p2.upgrades.periph = math.max(p2.upgrades.periph or 1, 2)
    end

    Audio.Play("wb_bigdrop")
    State.AddLog(s, string.format("签下转让合同！以 ¥%d（余债 ¥%d）盘下极速网吧", math.floor(payNow), math.floor(debt)))
    State.Toast("恭喜！正式盘下极速网吧，开启第二阶段·老板篇！")
    State.Bump(s)
    return true
end

return PanDian
