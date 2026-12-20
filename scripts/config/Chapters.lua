-- ============================================================================
-- Chapters: 双阶段里程碑与 4 大结局分支配置（去除英文章节编号，全纯中文双阶段自由体验）
-- ============================================================================
local Chapters = {}

Chapters.LIST = {
    [0] = {
        id = 0, phase = 1, code = "搬砖篇", title = "落地南城",
        goalText = "攒钱认购网吧股份，30%进二阶段",
        subGoals = {
            { id = "c0_id",   label = "前台核验开卡",   check = function(s) return s.p1 and s.p1.idVerified == true end },
            { id = "c0_pc",   label = "刷卡上机开一单", check = function(s) return s.p1 and ((s.p1.totalEarnedP1 or 0) >= 30 or s.p1.pcOnline == true) end },
        },
        nextChapter = 1,
    },
    [1] = {
        id = 1, phase = 1, code = "搬砖篇", title = "站稳脚跟",
        goalText = "多开接单攒本金，认购极速网吧股份",
        subGoals = {
            { id = "c1_seat", label = "体验电竞/包厢座", check = function(s) return s.p1 and s.p1.seat ~= "hall" end },
            { id = "c1_pot",  label = "累计流水破 ¥600", check = function(s) return s.p1 and (s.p1.totalEarnedP1 or 0) >= 600 end },
            { id = "c1_sk",   label = "任一游戏熟≥25",  check = function(s)
                local sk = s.p1 and s.p1.skill or {}
                for _, v in pairs(sk) do if (v or 0) >= 25 then return true end end
                return false
            end },
        },
        nextChapter = 2,
    },
    [2] = {
        id = 2, phase = 1, code = "搬砖篇", title = "积累资本",
        goalText = "攒钱配主机或组团队，备战大额盘股",
        subGoals = {
            { id = "c2_rig",  label = "自配主力机(¥2600)", check = function(s) return s.p1 and s.p1.customRig == true end },
            { id = "c2_crew", label = "结识并招满2名老友", check = function(s) return s.p1 and s.p1.crew and #(s.p1.crew.members or {}) >= 2 end },
            { id = "c2_fame", label = "名气达到 25+",      check = function(s) return ((s.p1 and s.p1.st and s.p1.st.fm) or (s.p1 and s.p1.crew and s.p1.crew.rep) or 0) >= 25 end },
        },
        nextChapter = 3,
    },
    [3] = {
        id = 3, phase = 1, code = "搬砖篇", title = "小工作室",
        goalText = "扩建工作室并攒资，谈老王股份转让",
        subGoals = {
            { id = "c3_stu",  label = "开启包厢小工作室", check = function(s) return s.studio and s.studio.unlocked == true end },
            { id = "c3_tr",   label = "老王好感≥40稳谈价", check = function(s) return s.npcs and s.npcs.laowang and (s.npcs.laowang.trust or 0) >= 40 end },
            { id = "c3_sh",   label = "持有首批网吧股份", check = function(s) return s.pandian and (s.pandian.sharePct or 0) > 0 end },
        },
        nextChapter = 4,
    },
    [4] = {
        id = 4, phase = 1, code = "可盘店", title = "盘店谈判",
        goalText = "10%免网费，达 30% 接管进二阶段",
        subGoals = {
            { id = "c4_10",   label = "核心股东(持股≥10%)", check = function(s) return s.pandian and (s.pandian.sharePct or 0) >= 10 end },
            { id = "c4_30",   label = "管理员接管(≥30%)",   check = function(s) return s.pandian and (s.pandian.sharePct or 0) >= 30 end },
            { id = "c4_sq",   label = "苏晚晴好感≥50",     check = function(s) return s.p1 and s.p1.suwanqing and (s.p1.suwanqing.trust or 0) >= 50 end },
        },
        nextChapter = 5,
    },
    [5] = {
        id = 5, phase = 2, code = "老板篇", title = "站稳脚跟",
        goalText = "升级硬件并拉升口碑，步入正轨",
        subGoals = {
            { id = "c5_upg",  label = "完成硬件升级≥3次", check = function(s) return s.p2 and (s.p2.upgradesDone or 0) >= 3 end },
            { id = "c5_rep",  label = "店铺口碑≥3.6★",    check = function(s) return s.p2 and (s.p2.reputation or 0) >= 3.6 end },
        },
        nextChapter = 6,
    },
    [6] = {
        id = 6, phase = 2, code = "老板篇", title = "控股扩张",
        goalText = "升至Lv.4并达4.2★，迎战星耀馆",
        subGoals = {
            { id = "c6_lv",   label = "网吧升至 Lv.4",    check = function(s) return s.p2 and (s.p2.level or 1) >= 4 end },
            { id = "c6_rep",  label = "店铺口碑≥4.2★",    check = function(s) return s.p2 and (s.p2.reputation or 0) >= 4.2 end },
        },
        nextChapter = 7,
    },
    [7] = {
        id = 7, phase = 2, code = "老板篇", title = "决战星耀",
        goalText = "反制对门商战并收购星耀馆",
        subGoals = {
            { id = "c7_war",  label = "击退星耀商战≥2次", check = function(s) return s.p2 and s.p2.competitor and (s.p2.competitor.countered or 0) >= 2 end },
            { id = "c7_rep",  label = "店铺口碑≥4.4★",    check = function(s) return s.p2 and (s.p2.reputation or 0) >= 4.4 end },
        },
        nextChapter = 8,
    },
    [8] = {
        id = 8, phase = 2, code = "老板篇", title = "电竞王朝",
        goalText = "养职业战队夺全球总冠军",
        subGoals = {
            { id = "c8_br",   label = "建职业俱乐部或扩店", check = function(s) local ex = s.p2 and s.p2.expansion; return ex ~= nil and (ex.esportsTeam == true or (ex.branches or 1) >= 2) end },
            { id = "c8_wc",   label = "夺全球总决赛冠军",   check = function(s) local c = s.p2 and s.p2.expansion and s.p2.expansion.club; return c ~= nil and c.cupsWon ~= nil and c.cupsWon.worlds == true end },
        },
        nextChapter = nil,
    },
}

Chapters.ENDINGS = {
    chain = {
        id = "chain",
        title = "连锁大老板",
        subtitle = "五城联动，极速网咖遍地开花",
        badge = "荣耀结局 · 连锁帝国",
        desc = "兜里 ¥68 起步，坐拥 5 家连锁网咖",
    },
    keeper = {
        id = "keeper",
        title = "全城口碑第一守店人",
        subtitle = "灯火不灭的港湾，养活一群老友",
        badge = "温情结局 · 守店人",
        desc = "精耕老店，打磨口碑 4.8★ 标杆",
    },
    esports = {
        id = "esports",
        title = "电竞战队老板",
        subtitle = "城市赛场杀出的黑马俱乐部",
        badge = "热血结局 · 电竞豪门",
        desc = "建战队捧回三座城市赛冠军奖杯",
    },
    bankrupt = {
        id = "bankrupt",
        title = "又回到挂壁",
        subtitle = "资金链断裂，重回深夜大厅",
        badge = "隐藏结局 · 东山再起",
        desc = "账破归零，摸清全城规矩再出发",
    },
}

function Chapters.Get(ch)
    return Chapters.LIST[ch] or Chapters.LIST[0]
end

function Chapters.GetSubGoalProgress(ch, s)
    local item = Chapters.Get(ch)
    local subs = (item and item.subGoals) or {}
    local done, total = 0, #subs
    local nextLabel = nil
    local out = {}
    for _, sg in ipairs(subs) do
        local ok = (s ~= nil and sg.check) and (sg.check(s) == true) or false
        if ok then done = done + 1 elseif not nextLabel then nextLabel = sg.label end
        out[#out + 1] = { id = sg.id, label = sg.label, done = ok }
    end
    return {
        done = done,
        total = total,
        nextLabel = nextLabel or ((item and item.goalText) or ""),
        items = out,
    }
end

function Chapters.GetGoalText(ch, s)
    local item = Chapters.Get(ch)
    if s and item and item.subGoals and #item.subGoals > 0 then
        local prog = Chapters.GetSubGoalProgress(ch, s)
        if prog.done < prog.total then
            return string.format("(%d/%d) %s", prog.done, prog.total, prog.nextLabel)
        end
    end
    if (ch == 0 or ch == 1) and s then
        local pd = s.pandian or {}
        local target = pd.managerTargetCost or pd.negotiatedDown or 52800
        return string.format("攒钱认购股份（约¥%.1f万进二阶段）", target / 10000)
    end
    return (item and item.goalText) or ""
end

return Chapters
