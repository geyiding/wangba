-- ============================================================================
-- Chapters: 双阶段里程碑与 4 大结局分支配置（去除英文章节编号，全纯中文双阶段自由体验）
-- ============================================================================
local Chapters = {}

Chapters.LIST = {
    [0] = {
        id = 0, phase = 1, code = "搬砖篇", title = "落地南城",
        goalText = "自由选择搬砖门路攒钱积蓄，向 ¥80,000 盘店资金冲刺",
        nextChapter = 1,
    },
    [1] = {
        id = 1, phase = 1, code = "搬砖篇", title = "站稳脚跟",
        goalText = "持续积累本金与熟练度，买号/多开/接单冲击 ¥80,000 盘店资金",
        nextChapter = 2,
    },
    [2] = {
        id = 2, phase = 1, code = "搬砖篇", title = "积累资本",
        goalText = "攒够资金可在「出门」租城中村单间并开启个人小工作室",
        nextChapter = 3,
    },
    [3] = {
        id = 3, phase = 1, code = "搬砖篇", title = "小工作室",
        goalText = "工作室购置二手机与稳步积蓄，凑齐首付即可向老王发起盘店谈判",
        nextChapter = 4,
    },
    [4] = {
        id = 4, phase = 1, code = "可盘店", title = "盘店谈判",
        goalText = "完成老王网吧尽职调查与转让谈判并签下合同，开启网吧老板篇！",
        nextChapter = 5,
    },
    [5] = {
        id = 5, phase = 2, code = "老板篇", title = "接手店铺",
        goalText = "完成证照与设备整顿、稳步提升店铺口碑与硬件等级",
        nextChapter = 6,
    },
    [6] = {
        id = 6, phase = 2, code = "老板篇", title = "翻身做主",
        goalText = "购买正版授权、解锁全新分区并提高店铺档次",
        nextChapter = 7,
    },
    [7] = {
        id = 7, phase = 2, code = "老板篇", title = "应对商战",
        goalText = "稳住团队与口碑，迎战并反制对门连锁电竞馆攻势",
        nextChapter = 8,
    },
    [8] = {
        id = 8, phase = 2, code = "老板篇", title = "商业版图",
        goalText = "冲击多店连锁、全城口碑第一守店人或电竞战队老板结局",
        nextChapter = nil,
    },
}

Chapters.ENDINGS = {
    chain = {
        id = "chain",
        title = "连锁大老板",
        subtitle = "五城联动，极速网咖遍地开花",
        badge = "荣耀结局 · 连锁帝国",
        desc = "从兜里 68 块的大厅挂壁哥，到坐拥 5 家直营连锁网咖与电竞酒店的行业传奇。曾经交不起网费的少年，如今成了整条街最大的金字招牌。",
    },
    keeper = {
        id = "keeper",
        title = "全城口碑第一守店人",
        subtitle = "一间灯火不灭的港湾，养活一群老友",
        badge = "温情结局 · 守店人",
        desc = "你没有盲目扩张，而是把这间老店打磨成口碑 4.8★ 的全城标杆。网管小刘成了独当一面的店长，搬砖老哥与学生常客把这里当成第二个家。",
    },
    esports = {
        id = "esports",
        title = "电竞战队老板",
        subtitle = "从城市赛场杀出的黑马俱乐部",
        badge = "热血结局 · 电竞豪门",
        desc = "你在网吧最深处建起标准战队训练室，亲手带队捧回三座城市赛奖杯。聚光灯下，那个曾经在包厢里搬砖攒钱的背影站在了领奖台中央。",
    },
    bankrupt = {
        id = "bankrupt",
        title = "又回到挂壁",
        subtitle = "资金链断裂，重新坐在深夜的大厅角落",
        badge = "隐藏结局 · 东山再起",
        desc = "过度举债与惨烈价格战吞没了所有积蓄。你把店铺抵债后，手里又只剩那一张网吧会员卡。不过这一次，你已经知道了这座城所有的规矩……",
    },
}

function Chapters.Get(ch)
    return Chapters.LIST[ch] or Chapters.LIST[0]
end

return Chapters
