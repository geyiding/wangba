-- ============================================================================
-- CafeMystery: 二阶段网吧奇案探查（线索搜证 + 3选1指认 -> 爽感解谜闭环）
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local CafeMystery = {}

CafeMystery.CASES = {
    {
        id = "m_cable",
        title = "B区显卡失窃案",
        icon = "gear/gear_gpu_pro.png",
        rewardCash = 680,
        rewardRep = 0.08,
        rewardAuth = 6,
        clues = {
            "02:18 B区19号机突断电",
            "机箱旁落着一把螺丝刀",
            "走廊监控见人拎黑袋狂奔",
        },
        suspects = {
            { name = "17号·黄毛", seat = "B区17号", portrait = "portraits/patron_02.png", note = "通宵打排位没离开过" },
            { name = "19号·鸭舌帽", seat = "B区19号", portrait = "portraits/patron_05.png", note = "兜里露半截显卡防尘塞" },
            { name = "22号·程序哥", seat = "B区22号", portrait = "portraits/patron_09.png", note = "自带笔记本写代码" },
        },
        culpritIdx = 2,
    },
    {
        id = "m_ddos",
        title = "机房恶意拔线案",
        icon = "icons/complaint.png",
        rewardCash = 850,
        rewardRep = 0.10,
        rewardAuth = 8,
        clues = {
            "21:40 全场延迟突飙999ms",
            "机房锁口刷过老旧副卡",
            "水池旁掉了一张对门传单",
        },
        suspects = {
            { name = "水军阿鬼", seat = "大厅06号", portrait = "portraits/patron_03.png", note = "鞋底沾着对门刚印传单" },
            { name = "外卖小周", seat = "门口取餐", portrait = "portraits/patron_07.png", note = "放下猪脚饭就走了" },
            { name = "青年小博", seat = "包厢02号", portrait = "portraits/patron_11.png", note = "正喊卡顿想退机费" },
        },
        culpritIdx = 1,
    },
    {
        id = "m_snack",
        title = "水吧能量饮失踪案",
        icon = "icons/item_redbull.png",
        rewardCash = 520,
        rewardRep = 0.06,
        rewardAuth = 5,
        clues = {
            "冰柜凌晨少了8罐能量饮",
            "吧台边留着半截辣条纸",
            "7号座底藏满压扁空罐",
        },
        suspects = {
            { name = "包夜阿豪", seat = "大厅04号", portrait = "portraits/patron_12.png", note = "点了一整碗卵蛋炒饭" },
            { name = "夜勤保洁", seat = "清洁间", portrait = "portraits/patron_14.png", note = "推车里只有拖把垃圾袋" },
            { name = "逃单黄衫男", seat = "大厅07号", portrait = "portraits/patron_04.png", note = "嘴角油光刚拎着鼓包出门" },
        },
        culpritIdx = 3,
    },
    {
        id = "m_escape",
        title = "连开三机逃单案",
        icon = "icons/mat_keycard.png",
        rewardCash = 740,
        rewardRep = 0.08,
        rewardAuth = 7,
        clues = {
            "副卡连占3台高配未结账",
            "耳机架挂着金色钥匙扣",
            "收银小票写着假手机号",
        },
        suspects = {
            { name = "白衣青年", seat = "电竞08号", portrait = "portraits/patron_08.png", note = "用实名会员卡刷的机" },
            { name = "金扣花臂男", seat = "电竞12号", portrait = "portraits/patron_06.png", note = "腰间正好晃着金色钥匙扣" },
            { name = "直播妹小桃", seat = "直播间", portrait = "portraits/patron_15.png", note = "刚刚续费包周卡" },
        },
        culpritIdx = 2,
    },
    {
        id = "m_headset",
        title = "调包假外设案",
        icon = "gear/gear_keyboard.png",
        rewardCash = 920,
        rewardRep = 0.10,
        rewardAuth = 8,
        clues = {
            "31号机鼠标重量不对劲",
            "桌底塞着拆封山寨纸盒",
            "嫌疑人背着黑色双肩包",
        },
        suspects = {
            { name = "黑包拆家客", seat = "电竞31号", portrait = "portraits/patron_10.png", note = "刚合上黑色双肩包拉链" },
            { name = "开黑老白", seat = "五连01号", portrait = "portraits/patron_16.png", note = "全程只带了自己手腕带" },
            { name = "挂机搬砖哥", seat = "大厅11号", portrait = "portraits/patron_13.png", note = "三开搬砖手指没离键盘" },
        },
        culpritIdx = 1,
    },
    {
        id = "m_review",
        title = "恶意水军差评案",
        icon = "icons/notice.png",
        rewardCash = 1100,
        rewardRep = 0.12,
        rewardAuth = 10,
        clues = {
            "同分钟刷出10条一星黑评",
            "配图全是从网上盗的老图",
            "发帖机IP就在对门巷口",
        },
        suspects = {
            { name = "熟客老马", seat = "大厅09号", portrait = "portraits/patron_18.png", note = "刚在平台发了五星夸奖" },
            { name = "新客小陈", seat = "包厢03号", portrait = "portraits/patron_19.png", note = "手机没电正找充电宝" },
            { name = "黑公关阿强", seat = "门口长椅", portrait = "portraits/patron_17.png", note = "手里攥着三部连发黑评手机" },
        },
        culpritIdx = 3,
    },
}

function CafeMystery.Generate(s, rng)
    if not s or not s.p2 then return nil end
    if s.p2.mystery and not s.p2.mystery.solved and not s.p2.mystery.failed then
        return s.p2.mystery
    end
    if (s.p2.mysteryDay or 0) == (s.day or 1) then
        return nil
    end

    local pool = CafeMystery.CASES
    s.p2.mysteryHistory = s.p2.mysteryHistory or {}
    local seen = {}
    for _, id in ipairs(s.p2.mysteryHistory) do seen[id] = true end
    local candidates = {}
    for i, tpl in ipairs(pool) do
        if not seen[tpl.id] then candidates[#candidates + 1] = i end
    end
    -- 案件池全部看过后开启下一轮，但不在同一天重复上一案。
    if #candidates == 0 then
        local lastId = s.p2.mysteryHistory[#s.p2.mysteryHistory]
        for i, tpl in ipairs(pool) do
            if tpl.id ~= lastId or #pool == 1 then candidates[#candidates + 1] = i end
        end
        s.p2.mysteryHistory = {}
    end
    local pickedPos = 1
    if rng and rng.Int then pickedPos = rng:Int(1, #candidates) end
    local idx = candidates[pickedPos] or 1
    local tpl = pool[idx] or pool[1]
    local m = {
        id = tpl.id,
        title = tpl.title,
        icon = tpl.icon,
        rewardCash = tpl.rewardCash,
        rewardRep = tpl.rewardRep,
        rewardAuth = tpl.rewardAuth,
        clues = State.DeepCopy(tpl.clues or {}),
        suspects = State.DeepCopy(tpl.suspects or {}),
        culpritIdx = tpl.culpritIdx,
        revealedCount = 1,
        solved = false,
        failed = false,
        accusedIdx = nil,
    }
    s.p2.mysteryDay = s.day or 1
    s.p2.mystery = m
    s.p2.mysteryHistory[#s.p2.mysteryHistory + 1] = m.id
    s.p2.mysterySeenCount = #s.p2.mysteryHistory
    State.AddLog(s, "今日奇案出现：「" .. m.title .. "」")
    State.Bump(s)
    return m
end

function CafeMystery.RevealClue(s)
    local m = s and s.p2 and s.p2.mystery
    if not m or m.solved or m.failed then return false end
    if (m.revealedCount or 1) < #(m.clues or {}) then
        m.revealedCount = (m.revealedCount or 1) + 1
        Audio.Play("wb_click")
        State.Toast("调取新监控线索 (" .. m.revealedCount .. "/" .. #m.clues .. ")")
        State.Bump(s)
        return true
    end
    return false
end

function CafeMystery.Accuse(s, idx)
    local p2 = s and s.p2
    local m = p2 and p2.mystery
    if not m or m.solved or m.failed then return nil end
    m.accusedIdx = idx
    if idx == m.culpritIdx then
        m.solved = true
        State.AddCompanyCash(s, (m.rewardCash or 600))
        p2.daily.revOther = (p2.daily.revOther or 0) + (m.rewardCash or 600)
        p2.reputation = math.min(5.0, (p2.reputation or 3.0) + (m.rewardRep or 0.08))
        p2.authority = math.min(100, (p2.authority or 15) + (m.rewardAuth or 6))
        p2.mysterySolvedCount = (p2.mysterySolvedCount or 0) + 1
        Audio.Play("wb_bigdrop")
        State.TriggerCashFx(m.rewardCash or 600, "破案追赃 +¥" .. (m.rewardCash or 600), "company")
        State.Toast(string.format("破案！追赃 +¥%d · 威望+%d", m.rewardCash or 600, m.rewardAuth or 6))
        State.AddLog(s, "侦破「" .. m.title .. "」追回¥" .. (m.rewardCash or 600))
        State.Bump(s)
        return { ok = true, win = true, cash = m.rewardCash, rep = m.rewardRep, auth = m.rewardAuth }
    else
        m.failed = true
        local culprit = m.suspects and m.suspects[m.culpritIdx]
        local comp = math.min(math.max(0, State.GetCompanyCash(s) or 0), 120)
        State.ChargeCompanyCash(s, comp)
        p2.mysteryDay = s.day or 1
        p2.reputation = math.max(1.0, (p2.reputation or 3.0) - 0.04)
        Audio.Play("wb_alert")
        State.Toast("指认出错，真凶是「" .. (culprit and culprit.name or "他") .. "」")
        State.Bump(s)
        return { ok = true, win = false, culpritName = culprit and culprit.name or "嫌疑人", comp = comp }
    end
end

function CafeMystery.Clear(s)
    if s and s.p2 then
        s.p2.mystery = nil
        State.Bump(s)
    end
end

return CafeMystery
