-- CafeGuidance: 二阶段右下角内容引导（非广告），带节流与状态判断。
local CafeGuidance = {}

local CARDS = {
    { key = "prep_business", tag = "接班提示", title = "店铺准备就绪", sub = "先确认价格、分区和员工，再开门迎客。", action = "开门营业", route = "business", priority = 4 },
    { key = "pricing", tag = "经营窍门", title = "分时定价影响客流", sub = "大厅、电竞区和包厢可按白天/夜间分别调价。", action = "去调价格", route = "pricing", priority = 4 },
    { key = "staff", tag = "员工建议", title = "员工能替你分担店务", sub = "店长、维修员、吧台和保安有不同自动处理能力。", action = "看看员工", route = "staff", priority = 4 },
    { key = "complaints", tag = "店铺待办", title = "查看顾客需求", sub = "未及时处理的投诉会影响打烊口碑；对应员工可自动处理。", action = "查看需求", route = "complaints", priority = 3 },
    { key = "stock", tag = "水吧提示", title = "留意水吧库存", sub = "饮料、泡面和简餐售完后会损失营业收入。", action = "去补货", route = "shop", priority = 4 },
    { key = "upgrade", tag = "经营窍门", title = "硬件升级改善经营", sub = "主机、网络、空调和外设会影响客流、投诉或维修成本。", action = "看升级", route = "upgrade", priority = 4 },
    { key = "mystery", tag = "店内动态", title = "接手奇案调查", sub = "老板台有一桩待查案件，收集线索、确认嫌疑人，可追回现金并提升威望。", action = "开老板台", route = "mystery", priority = 3 },
    { key = "case_resolved", tag = "结案提醒", title = "奇案已经结案", sub = "结案数据已归档，今日不会再重复出现奇案。", action = "完成", route = "case_resolved", priority = 3 },
    { key = "report", tag = "经营复盘", title = "打烊后查看营业日报", sub = "日报会列出营收、工资、维修、水电和待处理投诉。", action = "看经营管理", route = "manage", priority = 4 },
    { key = "marketing", tag = "客流建议", title = "宣传活动可以拉客", sub = "活动有持续天数和成本，选与当前经营阶段匹配的方案。", action = "看宣传", route = "marketing", priority = 4 },
    { key = "shares", tag = "股权提示", title = "你的持股仍有分红", sub = "持股比例决定分红金额；继续增持可提升经营话语权。", action = "看持股", route = "shares", priority = 4 },
}

function CafeGuidance.Make(s, sequence)
    if not s or s.phase ~= 2 or not s.p2 then return nil end
    local p2 = s.p2
    if p2.mystery and (p2.mystery.solved or p2.mystery.failed) then
        local mysteryId = p2.mystery.id
        return {
            kind = "hint", priority = 3, dedupeKey = "p2_guidance:case_resolved:" .. tostring(mysteryId),
            tag = "结案提醒", title = "奇案已经结案", sub = "结案数据已归档，今日不会再重复出现奇案。",
            icon = "Textures/ui_hd/icons/cafe/mystery.jpg", openLabel = "完成", closeLabel = "知道了",
            duration = 22, route = "case_resolved", contentNudge = true, cooldownAfter = 26, mysteryId = mysteryId,
        }
    end
    local stage = p2.stage or "prep"
    local staffCount = #(p2.staff or {})
    local complaints = p2.daily and p2.daily.complaints or {}
    local stock = p2.barStock or {}
    local selectedCooldown = 30
    local candidates = {}
    local function add(key)
        for _, card in ipairs(CARDS) do
            if card.key == key then candidates[#candidates + 1] = card; return end
        end
    end
    if stage == "prep" then
        add("prep_business")
        add("pricing")
        if staffCount == 0 then add("staff") end
    elseif stage == "running" then
        local m = p2.mystery
        if m then
            if m.solved or m.failed then
                add("case_resolved")
                selectedCooldown = 28
            else
                add("mystery")
                selectedCooldown = 22
            end
        else
            if #complaints > 0 then add("complaints") end
            if (stock.drinks or 0) < 8 or (stock.noodles or 0) < 6 or (stock.meals or 0) < 4 then add("stock") end
            add("pricing")
        end
        add("staff")
        add("upgrade")
        add("report")
    else
        add("report")
        if #complaints > 0 then add("complaints") end
        add("staff")
        add("marketing")
        add("shares")
    end
    if #candidates == 0 then return nil end
    local idx = ((math.max(1, math.floor(sequence or 1)) - 1) % #candidates) + 1
    local src = candidates[idx]
    if not src then return nil end
    return {
        kind = "hint",
        priority = src.priority,
        dedupeKey = "p2_guidance:" .. src.key,
        tag = src.tag,
        title = src.title,
        sub = src.sub,
        icon = "Textures/ui_hd/icons/nav_sheet/nav_" .. ((idx - 1) % 9) .. ".png",
        openLabel = src.action,
        closeLabel = "自己研究",
        duration = 26,
        route = src.route,
        contentNudge = true,
        cooldownAfter = selectedCooldown,
        key = src.key,
    }
end

return CafeGuidance
