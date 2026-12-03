-- ============================================================================
-- UpdateNotes: 倒序更新日志与内容指纹未读判定（冷启动不自动弹窗）
-- ============================================================================
local M = {}

M.entries = {
    {
        date = "2026-12-03",
        title = "极速浏览器 · 闲鱼贴吧与双波动行情上线",
        items = {
            "电脑新增【闲鱼贴吧】浏览器：挂机不暂停，边搬砖边淘二手数码、验机翻新赚外快",
            "二手外设（键盘/鼠标/耳机/散热/麦）可装上桌提效，硬件显卡整机专供倒卖",
            "新增贴吧情报核实与挂机桌面抢修（迷你任务管理器杀毒进程、防骗弹窗）",
            "6款游戏上线每日单价景气度 + 出金汇价双重波动，「双涨暴利」一目了然",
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
