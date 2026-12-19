-- ============================================================================
-- RedeemCodes: 兑换码纯数据配置（不区分大小写，防重复领）
-- ============================================================================
local RedeemCodes = {}

RedeemCodes.CODES = {
    WANGBA68 = {
        title = "老客开机补给",
        cash = 68,
        st = { en = 20, fu = 20, mo = 10 },
        desc = "获赠启动资金 ¥68 并恢复精力饱腹",
    },
    LAOWANG888 = {
        title = "老王的私房茶钱",
        cash = 888,
        reputation = 0.2,
        desc = "获赠资金 ¥888（老板篇额外提升口碑）",
    },
    BOSS2026 = {
        title = "开业大吉礼包",
        cash = 500,
        gold = 20,
        desc = "获赠 ¥500 与 20万游戏币储备",
    },
    XIAOLIU666 = {
        title = "小刘夜班加餐",
        cash = 188,
        st = { en = 30, hy = 20 },
        desc = "获赠 ¥188 并补满夜班精神状态",
    },
    WANGBA10W = {
        title = "网吧无限补给",
        cash = 100000,
        repeatable = true,
        desc = "获赠现金 ¥100,000（可无限领取）",
    },
}

function RedeemCodes.Normalize(code)
    if type(code) ~= "string" then return "" end
    return (code:gsub("%s+", ""):upper())
end

function RedeemCodes.Find(code)
    local k = RedeemCodes.Normalize(code)
    if k == "" then return nil, k end
    return RedeemCodes.CODES[k], k
end

return RedeemCodes
