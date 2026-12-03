-- ============================================================================
-- UpdateNotes: 倒序更新日志与内容指纹未读判定（冷启动不自动弹窗）
-- ============================================================================
local M = {}

M.entries = {
    {
        date = "2026-12-03",
        title = "贴吧发帖引私人老板 · 极速网吧 24 人大扩张",
        items = {
            "电脑桌面左侧「听歌」改为「贴吧」：发帖招单不再瞬间结算，每45分按「名气」周期性引流私人老板",
            "私人老板先发QQ好友申请，通过后在线询问接不接与三档报价/砍价，谈妥进入统一「订单」交付",
            "极速网吧人群大幅扩张至 24 位差异化顾客（包厢6+电竞8+大厅10），新增分区分页俯视图与全套新头像",
            "小队编制扩至 6 人，高信任私人老板将定期通过QQ回头复购高价私单",
        },
    },
    {
        date = "2026-12-03",
        title = "全品类QQ派单 · 名气联动与闲鱼贴吧上线",
        items = {
            "取消「接单大厅」刷单，全品类高价单统一回归企鹅QQ限时派发（需押金且会断单）",
            "新增「名气」属性，联动游戏熟练度、水友赛、连麦粉丝、技能树与QQ派单频次/大单权重",
            "修复网吧在场人员俯视图三区文字越界与详情底框留白，并统一全UI自绘裁剪隔离",
            "电脑新增【闲鱼贴吧】浏览器：挂机不断档淘二手外设提效、倒卖显卡整机、核实双波动情报",
        },
    },
    {
        date = "2026-12-02",
        title = "沉浸交互重构 · 多币种汇价与仿真手机上线",
        items = {
            "主场景新增「前台·苏晚晴」高亮铭牌，点击在座分区或电脑可直开多开桌面，点击高阶区带余额门槛提示",
            "新增开局老友「阿杰」5步渐进引导，并在二章/工作室/盘店/老板篇解锁时分阶段提醒",
            "三款产币游戏彻底拆分独立货币与每日汇价（阿拉德金币/哈夫摸金币/传世元宝），电脑内直接一键去出金",
            "实装仿真全面屏手机弹窗与全立绘最大化身份卡，优化23:00包夜提醒可关闭操作，补齐出门打工体力/饱腹/健康校验",
        },
    },
    {
        date = "2026-12-01",
        title = "全章正式版与焕新彩绘界面上线",
        items = {
            "开放第一阶段（搬砖积蓄 · 工作室与盘店）全部自由玩法",
            "新增二阶段老板经营、竞争对手与多店扩张玩法",
            "全新彩绘玻璃立体HUD、图标与人物立绘全面换装",
            "实装双端自动存档、总设置兑换码与程序化音效",
        },
    },
    {
        date = "2026-11-30",
        title = "第一阶段挂壁篇试玩Demo",
        items = {
            "实装等距像素风深夜网吧主场景与天气烟雾光效",
            "开放选座、打金跑刀代练、吧台点餐与出金过夜循环",
        },
    },
}

function M.Latest()
    return M.entries[1]
end

local function hashEntry(e)
    if not e then return "" end
    local raw = (e.date or "") .. "|" .. (e.title or "") .. "|" .. table.concat(e.items or {}, "|")
    local h = 5381
    for i = 1, #raw do
        h = (h * 33 + string.byte(raw, i)) % 2147483647
    end
    return (e.date or "") .. "#" .. tostring(h)
end

function M.LatestId()
    local e = M.Latest()
    if not e then return "" end
    return hashEntry(e)
end

function M.HasUnread(state, prefs)
    local lid = M.LatestId()
    if lid == "" then return false end
    local seen = (state and state.seenUpdateNoteId) or (prefs and prefs.seenUpdateNoteId) or ""
    return seen ~= lid
end

function M.MarkRead(state, prefs)
    local lid = M.LatestId()
    if lid == "" then return false end
    local changed = false
    if state and state.seenUpdateNoteId ~= lid then
        state.seenUpdateNoteId = lid
        changed = true
    end
    if prefs and prefs.seenUpdateNoteId ~= lid then
        prefs.seenUpdateNoteId = lid
        changed = true
    end
    return changed
end

return M
