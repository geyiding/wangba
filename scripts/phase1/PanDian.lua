-- ============================================================================
-- PanDian: Ch4 盘店尽调、谈价与一阶段→二阶段无缝遗产继承转换
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local PanDian = {}

PanDian.INVESTIGATIONS = {
    { key = "ledger",  name = "核查三年账本", cost = 0,   discount = 8000, downCut = 5000,
      finding = "账本里把节日充卡峰值当成日常均值，实际水吧利润高但上座率有水分！" },
    { key = "pcs",     name = "挨排开机验机", cost = 0,   discount = 12000, downCut = 8000,
      finding = "28 台机里有 9 台电源电容鼓包快报废了，接手就得大换血！" },
    { key = "xiaoliu", name = "私下问小刘客流", cost = 50,  discount = 7000, downCut = 4000,
      finding = "小刘悄悄透底：对门路口有家连锁电竞馆下个月可能来考察租铺，但老刘愿意留下当店长！" },
    { key = "lease",   name = "查房东剩余租约", cost = 0,   discount = 5000, downCut = 3000,
      finding = "房东合同只剩3年，好在门头带现成《网络文化经营许可证》过户，新开自己根本办不下来！" },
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
    for _, inv in ipairs(PanDian.INVESTIGATIONS) do
        if pd.investigated[inv.key] then
            price = price - inv.discount
            down = down - inv.downCut
        end
    end
    local lwBonus = math.min(8000, math.floor((s.npcs.laowang.trust or 15) * 90))
    pd.negotiatedPrice = math.max(78000, price - lwBonus)
    pd.negotiatedDown = math.max(48000, down - math.floor(lwBonus * 0.6))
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
    -- 2. 挂壁经历解锁搬砖党之家路线
    if s.p1.regularBonus or (s.day >= 6) then
        p2.policyBrickFriendly = true
    end
    -- 3. 阿彪信誉达标开启收金点潜质
    if (s.npcs.abiao.trust or 0) >= 35 then
        p2.policyAbiaoDesk = true
    end
    -- 4. 若在工作室雇过人，老机器经验加成
    if s.studio.pcs > 0 then
        p2.xp = p2.xp + 120
    end

    Audio.Play("wb_bigdrop")
    State.AddLog(s, string.format("签下转让合同！以 ¥%d（余债 ¥%d）盘下极速网吧", math.floor(payNow), math.floor(debt)))
    State.Toast("恭喜！正式盘下极速网吧，开启第二阶段·老板篇！")
    State.Bump(s)
    return true
end

return PanDian
