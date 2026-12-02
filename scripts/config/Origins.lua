-- ============================================================================
-- Origins: 开局出身配置（一周目默认精神小伙，二周目解锁额外出身）
-- ============================================================================
local Origins = {}

Origins.LIST = {
    {
        id = "street",
        name = "精神小伙",
        tag = "默认开局",
        portrait = "ui_hd/portraits/avatar_street.png",
        ngOnly = false,
        cash = 68,
        desc = "兜里仅 68 块，但年轻能熬敢拼，混网吧就像回家一样。",
        bonusText = "初始 ¥68 · 精力与健康均衡 · 适应夜班环境",
        st = { en = 68, fu = 45, mo = 58, he = 80, hy = 50 },
        skills = { gold = 10, raid = 5, boost = 5, companion = 5, private = 0, account = 5 },
        chronic = { cervical = 0, stomach = 0, insomnia = 0 },
        trustBonus = { xiaoliu = 5, laoli = 10 },
    },
    {
        id = "dropout",
        name = "休学大学生",
        tag = "二周目",
        portrait = "ui_hd/portraits/avatar_dropout.png",
        ngOnly = true,
        cash = 180,
        desc = "手速快、理解深，打代练和搜打撤天生占优，但体格子脆。",
        bonusText = "初始 ¥180 · 代练/跑刀熟练+15 · 健康与抗压略低",
        st = { en = 55, fu = 50, mo = 45, he = 65, hy = 70 },
        skills = { gold = 12, raid = 18, boost = 20, companion = 12, private = 0, account = 10 },
        chronic = { cervical = 5, stomach = 5, insomnia = 10 },
        trustBonus = { bosslady = 15, xiaoliu = 10 },
    },
    {
        id = "veteran",
        name = "退伍老兵",
        tag = "二周目",
        portrait = "ui_hd/portraits/avatar_veteran.png",
        ngOnly = true,
        cash = 320,
        desc = "作息规律、身板硬朗，二阶段镇得住闹事刺头与不良风气。",
        bonusText = "初始 ¥320 · 健康/卫生/抗压高 · 老板篇镇场加成",
        st = { en = 85, fu = 65, mo = 70, he = 95, hy = 85 },
        skills = { gold = 5, raid = 15, boost = 8, companion = 5, private = 0, account = 5 },
        chronic = { cervical = 0, stomach = 0, insomnia = 0 },
        trustBonus = { laowang = 15, mom = 15 },
    },
    {
        id = "coder",
        name = "前程序员",
        tag = "二周目",
        portrait = "ui_hd/portraits/avatar_coder.png",
        ngOnly = true,
        cash = 480,
        desc = "懂脚本逻辑、熟悉无盘系统，工作室与二阶段维修省大钱，颈椎老毛病。",
        bonusText = "初始 ¥480 · 打金/养号熟练+18 · 自带轻度颈椎问题",
        st = { en = 50, fu = 55, mo = 52, he = 68, hy = 65 },
        skills = { gold = 25, raid = 8, boost = 10, companion = 0, private = 0, account = 22 },
        chronic = { cervical = 25, stomach = 15, insomnia = 15 },
        trustBonus = { abiao = 15, qiangge = 10 },
    },
}

function Origins.Get(id)
    for _, o in ipairs(Origins.LIST) do
        if o.id == id then return o end
    end
    return Origins.LIST[1]
end

return Origins
