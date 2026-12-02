-- ============================================================================
-- UpdateNotes: 倒序更新日志与内容指纹未读判定（冷启动不自动弹窗）
-- ============================================================================
local M = {}

M.entries = {
    {
        date = "2026-12-01",
        title = "全章正式版与焕新彩绘界面上线",
        items = {
            "开放一阶段Ch1至Ch4工作室与盘店全部内容",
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
