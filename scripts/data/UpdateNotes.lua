-- ============================================================================
-- UpdateNotes: 倒序更新日志与内容指纹未读判定（冷启动不自动弹窗）
-- ============================================================================
local M = {}

M.entries = {
    {
        date = "2026-12-21",
        title = "早报好礼、职业联赛与股东经营",
        items = {
            "毒奶粉和梦幻东游越熟练，常规收入越高",
            "水吧营业中可自动补货，优先留足周转金",
            "自配主机免清内存，行情按综合收益标涨跌",
            "游戏开服带动币价和网吧晚间客流",
            "员工接客练成熟手，设备升级也能多接客",
            "前台自动代收过期收银气泡的85%",
            "每日刮卡可刮出网费卡、显卡和外设",
            "装机店分时收显卡，论坛可查急单",
            "赛前可针对王牌，局间按战况调整打法",
            "修复战队赛首局卡住，每局保存可续赛",
            "每日按盈利领绩效，每五天可调分红",
            "个人垫款可收回，公司预留周转金",
        },
    },
    {
        date = "2026-12-18",
        title = "全章稳定性打磨与体验优化",
        items = {
            "修复代练接单、红包群与结局触发异常",
            "优化平板横屏居中适配，修复层级遮挡",
            "完善二阶段员工、图鉴与数值结算体验",
        },
    },
    {
        date = "2026-12-17",
        title = "女友莉莉上线 · 陪伴休息与节奏优化",
        items = {
            "企聊置顶「特别关心·莉莉」：自拍、表情包与甜蜜CG",
            "过夜新增「陪莉莉休息」与租房「回单间休息」双人过场",
            "休息改版：酒店与青旅5h快速恢复，莉莉免费10h",
            "新增莉莉日常任务、2项里程碑、入主祝贺与结局后日谈",
            "单日时长与精力耐用度调至1.5倍，整体日产出保持持平",
        },
    },
    {
        date = "2026-12-08",
        title = "网吧任务引导与南城上位履历上线",
        items = {
            "底栏改版「任务」：含每日任务、满勤箱与30项里程碑",
            "新增6档南城上位履历：累计历练解锁剧情与干股",
            "技能养成专注三系加点，成就点数统一去任务领取",
        },
    },
    {
        date = "2026-12-05",
        title = "24位高辨识度常客 · 大图签约看板",
        items = {
            "新增大佬庆功红包群与多档日常助力福利",
            "新增贴心护体与效率增益体验",
            "新增每日总结加餐与飞姐优先私发肥单",
            "六款电脑小游戏实装透明角色与动画",
        },
    },
    {
        date = "2026-12-04",
        title = "顶夜班 · 抢注靓号 · 拍卖倒爷",
        items = {
            "前台新增「顶夜班网管」巡场赚外快免包夜",
            "手机新增「抢注靓号」与「拍卖倒爷」应用",
            "事件提醒统一冷却，新增六项技能里程碑",
        },
    },
    {
        date = "2026-12-04",
        title = "企聊派单抢单群上线",
        items = {
            "急单与肥单统一发往 企聊 置顶派单群",
            "新增肥单、急单、捡漏三档同行抢单竞争",
        },
    },
    {
        date = "2026-12-04",
        title = "旗舰手机桌面与每日壁纸",
        items = {
            "真机锁屏、毛玻璃组件与Dock栏，40张壁纸轮换",
        },
    },
    {
        date = "2026-12-04",
        title = "右下角弹窗攻防与随机事件",
        items = {
            "提醒弹窗右下角轻提醒，支持排查异常处理与假域名",
        },
    },
    {
        date = "2026-12-04",
        title = "全事件企聊消息与网吧加好友",
        items = {
            "发薪、行情与关心直发 企聊；好感25加好友",
        },
    },
    {
        date = "2026-12-04",
        title = "常驻底栏与飞币到账特效",
        items = {
            "电脑保留底栏切屏，实装飞币特效与小弟四维",
        },
    },
    {
        date = "2026-12-03",
        title = "水吧论坛引流私客与24位网吧常客",
        items = {
            "水吧论坛按名气引流私客，24位常客支持分区筛选",
        },
    },
    {
        date = "2026-12-03",
        title = "名气体系与咸鱼水吧浏览器",
        items = {
            "新增名气联动大单，上线咸鱼与水吧情报",
        },
    },
    {
        date = "2026-12-02",
        title = "多币种独立汇价与阿杰引导",
        items = {
            "三游戏独立币价凌晨刷新，新增阿杰开局引导",
        },
    },
    {
        date = "2026-12-01",
        title = "全章正式版与彩绘界面上线",
        items = {
            "开放搬砖到当老板全章、彩绘UI与双端存档",
        },
    },
    {
        date = "2026-11-30",
        title = "深夜网吧初版试玩上线",
        items = {
            "像素风深夜网吧、点餐包夜与搬砖循环上线",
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
    local sSeen = (state and type(state.seenUpdateNoteId) == "string" and state.seenUpdateNoteId ~= "") and state.seenUpdateNoteId or nil
    local pSeen = (prefs and type(prefs.seenUpdateNoteId) == "string" and prefs.seenUpdateNoteId ~= "") and prefs.seenUpdateNoteId or nil
    local seen = sSeen or pSeen or ""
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
