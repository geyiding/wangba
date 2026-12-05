-- ============================================================================
-- Chapters: 双阶段里程碑与 4 大结局分支配置（去除英文章节编号，全纯中文双阶段自由体验）
-- ============================================================================
local Chapters = {}

Chapters.LIST = {
    [0] = {
        id = 0, phase = 1, code = "搬砖篇", title = "落地南城",
        goalText = "自由搬砖攒钱，冲 ¥80,000 盘店资金",
        nextChapter = 1,
    },
    [1] = {
        id = 1, phase = 1, code = "搬砖篇", title = "站稳脚跟",
        goalText = "多开接单攒本金，冲 ¥80,000 盘店",
        nextChapter = 2,
    },
    [2] = {
        id = 2, phase = 1, code = "搬砖篇", title = "积累资本",
        goalText = "攒钱在「出门」租房开小工作室",
        nextChapter = 3,
    },
    [3] = {
        id = 3, phase = 1, code = "搬砖篇", title = "小工作室",
        goalText = "添二手机攒首付，找老王谈盘店",
        nextChapter = 4,
    },
    [4] = {
        id = 4, phase = 1, code = "可盘店", title = "盘店谈判",
        goalText = "完成老王转让谈判签合同当老板",
        nextChapter = 5,
    },
    [5] = {
        id = 5, phase = 2, code = "老板篇", title = "接手店铺",
        goalText = "整顿证照设备，拉升口碑与硬件",
        nextChapter = 6,
    },
    [6] = {
        id = 6, phase = 2, code = "老板篇", title = "翻身做主",
        goalText = "买正版授权、扩分区并提档次",
        nextChapter = 7,
    },
    [7] = {
        id = 7, phase = 2, code = "老板篇", title = "应对商战",
        goalText = "稳住口碑与团队，反制对门商战",
        nextChapter = 8,
    },
    [8] = {
        id = 8, phase = 2, code = "老板篇", title = "商业版图",
        goalText = "冲击连锁、口碑王或电竞战队结局",
        nextChapter = nil,
    },
}

Chapters.ENDINGS = {
    chain = {
        id = "chain",
        title = "连锁大老板",
        subtitle = "五城联动，极速网咖遍地开花",
        badge = "荣耀结局 · 连锁帝国",
        desc = "从兜里 ¥68 的挂壁哥，到坐拥 5 家连锁网咖的传奇。",
    },
    keeper = {
        id = "keeper",
        title = "全城口碑第一守店人",
        subtitle = "灯火不灭的港湾，养活一群老友",
        badge = "温情结局 · 守店人",
        desc = "拒绝盲目扩张，把老店打磨成口碑 4.8★ 的全城标杆。",
    },
    esports = {
        id = "esports",
        title = "电竞战队老板",
        subtitle = "城市赛场杀出的黑马俱乐部",
        badge = "热血结局 · 电竞豪门",
        desc = "店里建起训练室，亲手带队捧回三座城市赛奖杯。",
    },
    bankrupt = {
        id = "bankrupt",
        title = "又回到挂壁",
        subtitle = "资金链断裂，重回深夜大厅",
        badge = "隐藏结局 · 东山再起",
        desc = "举债与价格战吞没积蓄，但这次你已摸清全城规矩。",
    },
}

function Chapters.Get(ch)
    return Chapters.LIST[ch] or Chapters.LIST[0]
end

return Chapters
