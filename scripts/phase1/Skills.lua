-- ============================================================================
-- Skills: 生活生存 / 搬砖技艺 / 人脉经营 三系可升级技能养成系统
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local Skills = {}

Skills.CATEGORIES = {
    { id = "life",   name = "生活生存" },
    { id = "work",   name = "搬砖技艺" },
    { id = "social", name = "人脉经营" },
}

Skills.DEFS = {
    -- ---------------- 生活生存 (life) ----------------
    {
        id = "iron_body",
        cat = "life",
        name = "熬夜养生术",
        maxLv = 5,
        costs = { 35, 80, 160, 280, 460 },
        pts = { 0, 2, 4, 7, 11 },
        desc = "调整呼吸节奏与坐姿，通宵搬砖掉精更慢、熬夜更抗造。",
        effFmt = function(lv)
            return string.format("耗精-%d%% · 熬夜伤-%d%%", lv * 4, lv * 10)
        end,
    },
    {
        id = "iron_stomach",
        cat = "life",
        name = "挂壁铁胃",
        maxLv = 5,
        costs = { 30, 70, 140, 250, 420 },
        pts = { 0, 2, 4, 7, 10 },
        desc = "消化吸收拉满，一碗泡面也能顶半宿，饥饿掉得慢。",
        effFmt = function(lv)
            return string.format("吃喝+%d%% · 饿得慢%d%%", lv * 8, lv * 5)
        end,
    },
    {
        id = "frugal_living",
        cat = "life",
        name = "精打细算",
        maxLv = 5,
        costs = { 40, 90, 180, 320, 500 },
        pts = { 0, 2, 4, 7, 11 },
        desc = "熟知吧台与闲鱼底价，日常开销打折，卫生维持更久。",
        effFmt = function(lv)
            return string.format("买东西-%d%% · 脏得慢%d%%", lv * 4, lv * 8)
        end,
    },
    {
        id = "fast_recovery",
        cat = "life",
        name = "深度回血术",
        maxLv = 5,
        costs = { 35, 75, 150, 270, 440 },
        pts = { 0, 2, 4, 7, 10 },
        desc = "沾枕头就进入深睡，醒后状态更好，隔绝大厅噪音烦躁。",
        effFmt = function(lv)
            return string.format("睡多回健+%d心+%d · 抗吵%d%%", lv * 3, lv * 4, lv * 12)
        end,
    },

    -- ---------------- 搬砖技艺 (work) ----------------
    {
        id = "apm_master",
        cat = "work",
        name = "极速手速流",
        maxLv = 5,
        costs = { 45, 100, 210, 360, 580 },
        pts = { 0, 2, 5, 8, 12 },
        desc = "拉满切屏清图手速，毒奶粉与八宝粥出货量稳步抬高，少卡机。",
        effFmt = function(lv)
            return string.format("刷金+%d%% · 卡顿慢%d%%", lv * 6, lv * 8)
        end,
    },
    {
        id = "macro_ops",
        cat = "work",
        name = "多开控场术",
        maxLv = 5,
        costs = { 50, 110, 220, 380, 620 },
        pts = { 0, 2, 5, 8, 12 },
        desc = "多窗切换行云流水，显著压低封号检测风险，熟练涨得更快。",
        effFmt = function(lv)
            return string.format("封号-%d%% · 涨熟+%d%%", lv * 10, lv * 12)
        end,
    },
    {
        id = "rank_carry",
        cat = "work",
        name = "巅峰带飞意识",
        maxLv = 5,
        costs = { 45, 105, 210, 360, 560 },
        pts = { 0, 2, 5, 8, 12 },
        desc = "抓机会与抗压心态拉满，农药急单与水友赛胜率、赏金双涨。",
        effFmt = function(lv)
            return string.format("胜率+%.1f%% · 单价+%d%%", lv * 2.5, lv * 5)
        end,
    },
    {
        id = "market_sense",
        cat = "work",
        name = "盘口嗅觉",
        maxLv = 5,
        costs = { 50, 120, 240, 400, 640 },
        pts = { 0, 3, 5, 9, 13 },
        desc = "洞悉平台与二手行价，压低易金阁抽水与抄底成本，砍价更稳。",
        effFmt = function(lv)
            return string.format("扣水-%d%% · 砍价+%d%%", lv * 1, lv * 4)
        end,
    },

    -- ---------------- 人脉经营 (social) ----------------
    {
        id = "sweet_talk",
        cat = "social",
        name = "网吧社牛话术",
        maxLv = 5,
        costs = { 35, 85, 170, 300, 480 },
        pts = { 0, 2, 4, 7, 11 },
        desc = "开口就能聊到点子上，QQ/邻桌涨好感更快，比心更容易吸粉。",
        effFmt = function(lv)
            return string.format("好感+%d%% · 涨粉+%d%%", lv * 15, lv * 8)
        end,
    },
    {
        id = "team_leader",
        cat = "social",
        name = "小队带队统筹",
        maxLv = 5,
        costs = { 55, 130, 260, 440, 700 },
        pts = { 0, 3, 6, 9, 14 },
        desc = "合理排班催进度，网吧小弟打单更稳更快，老板出价更高。",
        effFmt = function(lv)
            return string.format("小弟胜+%.1f%% 速+%d%% 价+%d%%", lv * 2.5, lv * 6, lv * 5)
        end,
    },
    {
        id = "boss_network",
        cat = "social",
        name = "大老板客源网",
        maxLv = 5,
        costs = { 50, 120, 250, 420, 660 },
        pts = { 0, 3, 6, 9, 13 },
        desc = "口碑传进阔佬圈，飞姐高价单与熟人肥单赏金层层加码。",
        effFmt = function(lv)
            return string.format("肥单/大老板价+%d%%", lv * 6)
        end,
    },
    {
        id = "abiao_shield",
        cat = "social",
        name = "江湖防坑眼光",
        maxLv = 5,
        costs = { 45, 105, 215, 370, 590 },
        pts = { 0, 2, 5, 8, 12 },
        desc = "练出火眼金睛避开黑商套路，线下出金更安全、溢价再抬一截。",
        effFmt = function(lv)
            return string.format("防骗防冻+%d%% · 收价+%.1f%%", lv * 15, lv * 1.5)
        end,
    },
}

local DEF_MAP = {}
for _, d in ipairs(Skills.DEFS) do
    DEF_MAP[d.id] = d
end

function Skills.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.talents = s.p1.talents or { pts = 2, levels = {} }
    local tl = s.p1.talents
    tl.pts = tl.pts or 0
    tl.levels = tl.levels or {}
    return tl
end

function Skills.GetDef(id)
    return DEF_MAP[id]
end

function Skills.GetByCategory(cat)
    local out = {}
    for _, d in ipairs(Skills.DEFS) do
        if not cat or d.cat == cat then
            out[#out + 1] = d
        end
    end
    return out
end

function Skills.GetLevel(s, id)
    local tl = Skills.Ensure(s)
    if not tl then return 0 end
    local d = DEF_MAP[id]
    local maxLv = (d and d.maxLv) or 5
    return math.max(0, math.min(maxLv, math.floor(tl.levels[id] or 0)))
end

function Skills.GetTotalLevel(s, cat)
    local cur, maxSum = 0, 0
    for _, d in ipairs(Skills.DEFS) do
        if not cat or d.cat == cat then
            cur = cur + Skills.GetLevel(s, d.id)
            maxSum = maxSum + (d.maxLv or 5)
        end
    end
    return cur, maxSum
end

function Skills.AddPoints(s, n)
    local tl = Skills.Ensure(s)
    local add = math.floor(tonumber(n) or 0)
    if not tl or add <= 0 then return 0 end
    tl.pts = (tl.pts or 0) + add
    return tl.pts
end

function Skills.GetUpgradeCost(s, id, useEnergy)
    local d = DEF_MAP[id]
    if not d then return 0, 0, 0 end
    local lv = Skills.GetLevel(s, id)
    local maxLv = d.maxLv or 5
    if lv >= maxLv then return 0, 0, 0 end
    local nextLv = lv + 1
    local baseCash = d.costs[nextLv] or 100
    local ptsCost = d.pts[nextLv] or 0
    local enCost = useEnergy and 6 or 0
    local cashCost = useEnergy and math.max(10, math.floor(baseCash * 0.65 + 0.5)) or baseCash
    return cashCost, ptsCost, enCost
end

function Skills.CanUpgrade(s, id, useEnergy)
    local d = DEF_MAP[id]
    local tl = Skills.Ensure(s)
    if not s or not s.p1 or not d or not tl then return false, "状态异常" end
    local lv = Skills.GetLevel(s, id)
    if lv >= (d.maxLv or 5) then
        return false, "已满级"
    end
    local cashCost, ptsCost, enCost = Skills.GetUpgradeCost(s, id, useEnergy)
    if (tl.pts or 0) < ptsCost then
        return false, "历练不足"
    end
    if (s.cash or 0) < cashCost then
        return false, "现金不足"
    end
    if enCost > 0 and ((s.p1.st and s.p1.st.en) or 0) <= enCost + 4 then
        return false, "精力过低"
    end
    return true, nil
end

function Skills.HasUpgradeable(s, cat)
    if not s or s.phase ~= 1 then return false end
    for _, d in ipairs(Skills.DEFS) do
        if (not cat or d.cat == cat) and Skills.CanUpgrade(s, d.id, false) then
            return true
        end
    end
    return false
end

function Skills.FormatEffect(def, lv)
    if not def or not def.effFmt then return "" end
    local n = math.max(0, math.min(def.maxLv or 5, math.floor(lv or 0)))
    if n == 0 then return "未习得（点击进修）" end
    return def.effFmt(n)
end

function Skills.Upgrade(s, id, useEnergy)
    local ok, reason = Skills.CanUpgrade(s, id, useEnergy)
    if not ok then
        State.Toast(reason or "暂不满足升级条件")
        return false
    end
    local d = DEF_MAP[id]
    local tl = Skills.Ensure(s)
    local cashCost, ptsCost, enCost = Skills.GetUpgradeCost(s, id, useEnergy)
    s.cash = (s.cash or 0) - cashCost
    State.RecordExpense(s, cashCost, "other")
    tl.pts = math.max(0, (tl.pts or 0) - ptsCost)
    if enCost > 0 and s.p1 and s.p1.st then
        s.p1.st.en = State.Clamp((s.p1.st.en or 0) - enCost)
    end
    local nextLv = Skills.GetLevel(s, id) + 1
    tl.levels[id] = nextLv
    Audio.Play("wb_bigdrop")
    State.Float(d.name .. " Lv." .. nextLv, "gold")
    State.Toast(string.format("%s 升至 Lv.%d！%s", d.name, nextLv, Skills.FormatEffect(d, nextLv)))
    State.AddLog(s, string.format("技能【%s】升至 Lv.%d（花¥%d）", d.name, nextLv, cashCost))
    State.Bump(s)
    return true
end

-- ============================================================================
-- 全系统实战加成读取接口
-- ============================================================================
function Skills.EnDrainMul(s)
    return math.max(0.75, 1.0 - Skills.GetLevel(s, "iron_body") * 0.04)
end

function Skills.LateNightHealthMul(s)
    return math.max(0.45, 1.0 - Skills.GetLevel(s, "iron_body") * 0.10)
end

function Skills.HungerDrainMul(s)
    return math.max(0.70, 1.0 - Skills.GetLevel(s, "iron_stomach") * 0.05)
end

function Skills.FoodFxMul(s)
    return 1.0 + Skills.GetLevel(s, "iron_stomach") * 0.08
end

function Skills.ShopPriceMul(s)
    return math.max(0.75, 1.0 - Skills.GetLevel(s, "frugal_living") * 0.04)
end

function Skills.HygieneDrainMul(s)
    return math.max(0.55, 1.0 - Skills.GetLevel(s, "frugal_living") * 0.08)
end

function Skills.RestBonus(s)
    local lv = Skills.GetLevel(s, "fast_recovery")
    return lv * 3, lv * 4
end

function Skills.HallNoiseMul(s)
    return math.max(0.35, 1.0 - Skills.GetLevel(s, "fast_recovery") * 0.12)
end

function Skills.WorkYieldMul(s)
    return 1.0 + Skills.GetLevel(s, "apm_master") * 0.06
end

function Skills.MemLoadMul(s)
    return math.max(0.55, 1.0 - Skills.GetLevel(s, "apm_master") * 0.08)
end

function Skills.BanRiskMul(s)
    return math.max(0.40, 1.0 - Skills.GetLevel(s, "macro_ops") * 0.10)
end

function Skills.ProfGainMul(s)
    return 1.0 + Skills.GetLevel(s, "macro_ops") * 0.12
end

function Skills.BoostWinBonus(s)
    return Skills.GetLevel(s, "rank_carry") * 0.025
end

function Skills.BoostPayMul(s)
    return 1.0 + Skills.GetLevel(s, "rank_carry") * 0.05
end

function Skills.TournWinBonus(s)
    return Skills.GetLevel(s, "rank_carry") * 0.025
end

function Skills.PlatNetRate(s)
    return math.min(0.97, 0.92 + Skills.GetLevel(s, "market_sense") * 0.01)
end

function Skills.BuyCurrencyMul(s)
    return math.max(0.88, 1.0 - Skills.GetLevel(s, "market_sense") * 0.015)
end

function Skills.HaggleBonus(s)
    return Skills.GetLevel(s, "market_sense") * 0.04
end

function Skills.TrustGainMul(s)
    return 1.0 + Skills.GetLevel(s, "sweet_talk") * 0.15
end

function Skills.FanGainMul(s)
    return 1.0 + Skills.GetLevel(s, "sweet_talk") * 0.08
end

function Skills.CrewWinBonus(s)
    return Skills.GetLevel(s, "team_leader") * 0.025
end

function Skills.CrewSpeedMul(s)
    return 1.0 + Skills.GetLevel(s, "team_leader") * 0.06
end

function Skills.CrewPayMul(s)
    return 1.0 + Skills.GetLevel(s, "team_leader") * 0.05
end

function Skills.BossOrderMul(s)
    return 1.0 + Skills.GetLevel(s, "boss_network") * 0.06
end

function Skills.AbiaoExtraRate(s)
    return Skills.GetLevel(s, "abiao_shield") * 0.015
end

function Skills.AbiaoRiskMul(s)
    return math.max(0.20, 1.0 - Skills.GetLevel(s, "abiao_shield") * 0.15)
end

return Skills
