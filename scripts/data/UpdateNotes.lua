-- ============================================================================
-- UpdateNotes: 倒序更新日志与内容指纹未读判定（冷启动不自动弹窗）
-- ============================================================================
local M = {}

M.entries = {
    {
        date = "2026-12-05",
        title = "订单入手机 · 对话与红点全面净化",
        items = {
            "订单中心移入手机桌面，放大4×4图标排满机身",
            "QQ好友通过留页不跳转，对话改透明人物悬浮",
            "全面清理多余红点，仅有明确待办才提醒且点开即消",
            "设置去震动并内置重置游戏，新增两次红字清档确认",
        },
    },
    {
        date = "2026-12-04",
        title = "顶夜班 · 抢注靓号 · 拍卖倒爷",
        items = {
            "前台新增「顶夜班网管」，巡场考核赚外快还免包夜",
            "手机新增「抢注靓号」与「拍卖倒爷」两大淘金应用",
            "右下角提醒统一排队冷却，技能新增六项里程碑",
        },
    },
    {
        date = "2026-12-04",
        title = "QQ派单抢单群上线",
        items = {
            "全品类急单与肥单统一发往QQ置顶派单群卡片",
            "新增秒抢肥单、手速急单与冷门捡漏三档同行竞争",
            "群内支持实时倒计时与同行喊单抢单互动",
        },
    },
    {
        date = "2026-12-04",
        title = "旗舰手机桌面与每日壁纸",
        items = {
            "全面复刻真机锁屏时钟、毛玻璃组件与质感Dock栏",
            "内置40张高清氛围美女壁纸，每三个游戏日自动轮换",
        },
    },
    {
        date = "2026-12-04",
        title = "右下角弹窗攻防与随机事件",
        items = {
            "弹窗广告与安全警报先在右下角轻提醒，不挡主操作",
            "浏览电脑或逛街时支持识别假域名、排查木马与防坑",
        },
    },
    {
        date = "2026-12-04",
        title = "全事件QQ消息与网吧加好友",
        items = {
            "小弟发薪催单、行情到账与熬夜关心全部直发QQ",
            "前台晚晴与24位网吧常客好感达25即可加QQ好友",
        },
    },
    {
        date = "2026-12-04",
        title = "常驻底栏与飞币到账特效",
        items = {
            "电脑多开界面保留底部导航栏，看挂机切换更顺手",
            "新增现金飞币到账特效，小弟四维属性正式生效",
        },
    },
    {
        date = "2026-12-03",
        title = "贴吧引流私客与24位网吧常客",
        items = {
            "贴吧发帖按名气定期引来私人老板加QQ谈价接单",
            "网吧常客扩充至24人，支持包厢、电竞与大厅筛选翻页",
        },
    },
    {
        date = "2026-12-03",
        title = "名气体系与闲鱼贴吧浏览器",
        items = {
            "新增名气属性，联动订单刷新速度与大单触发几率",
            "上线闲鱼淘货与贴吧情报，挂机不断档即可倒卖外设",
        },
    },
    {
        date = "2026-12-02",
        title = "多币种独立汇价与阿杰引导",
        items = {
            "三款游戏拆分为独立游戏币，每日凌晨刷新市场汇价",
            "新增开局老友阿杰五步引导，明确前期搬砖起家路线",
        },
    },
    {
        date = "2026-12-01",
        title = "全章正式版与彩绘界面上线",
        items = {
            "开放搬砖积蓄、工作室、盘店及二阶段老板经营全章",
            "全界面升级彩绘立体风格，实装双端自动存档与兑换码",
        },
    },
    {
        date = "2026-11-30",
        title = "深夜网吧初版试玩上线",
        items = {
            "实装等距像素风深夜网吧场景、点餐包夜与搬砖循环",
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
