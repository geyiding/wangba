-- ============================================================================
-- ManualPlay: 「亲自上手」全局协调器
--   * 手操画在显示器屏幕里（不是弹窗）：被手操的窗口占满画面，其余窗口以缩略标签排在底部
--   * 挂机收益照算，手操是纯加成；每次搜刮结算额外扣 MANUAL_EN_COST 精力
--   * 现实挂机保护：MANUAL_IDLE_SEC 秒无操作自动切回挂机
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local ManualPlay = {}

ManualPlay.MANUAL_EN_COST = 3
ManualPlay.MANUAL_IDLE_SEC = 90

-- 全部 6 款游戏均有专属原作级手操玩法
ManualPlay.MODES = {
    raid = "raid",           -- 八宝粥行动（搜打撤）
    gold = "gold",           -- 毒奶粉（深渊过图）
    private = "private",     -- 一刀999（打宝砍教主）
    boost = "boost",         -- 农药峡谷（推塔抢龙）
    account = "account",     -- 梦幻东游（捉鬼鉴宝）
    companion = "companion", -- 暖心连麦（双人PK）
}

local activeKey_ = nil       -- 被手操的游戏 key（同时只手操一个窗口）
local idleT_ = 0.0

function ManualPlay.HasMode(gameKey)
    return ManualPlay.MODES[gameKey] ~= nil
end

function ManualPlay.GetKey()
    return activeKey_
end

function ManualPlay.IsActive()
    return activeKey_ ~= nil
end

function ManualPlay.GetIdleLeft()
    if not activeKey_ then return 0 end
    return math.max(0, ManualPlay.MANUAL_IDLE_SEC - idleT_)
end

--- 手操被打开 / 切换到别的游戏时调用
function ManualPlay.Begin(gameKey)
    activeKey_ = gameKey
    idleT_ = 0.0
end

function ManualPlay.End()
    activeKey_ = nil
    idleT_ = 0.0
end

--- 任何一次真实操作（点击/拖动滚轮）都调用，重置现实挂机计时
function ManualPlay.NotifyAction()
    idleT_ = 0.0
end

--- 每帧推进；返回 true 表示到点自动切回挂机
function ManualPlay.Tick(dt)
    if not activeKey_ then return false end
    idleT_ = idleT_ + math.min(math.max(dt or 0, 0), 0.05)
    if idleT_ >= ManualPlay.MANUAL_IDLE_SEC then
        State.Toast("1 分钟没操作，已切回自动挂机")
        ManualPlay.End()
        return true
    end
    return false
end

--- 每处/每段结算时扣精力；精力不够返回 false（调用方应提示或允许安全结算）
function ManualPlay.CanAffordStep(s, cost)
    local need = cost or ManualPlay.MANUAL_EN_COST
    local en = s and s.p1 and s.p1.st and s.p1.st.en or 0
    return en >= need
end

function ManualPlay.CanAfford(s)
    return ManualPlay.CanAffordStep(s, ManualPlay.MANUAL_EN_COST)
end

function ManualPlay.ChargeEnergyStep(s, cost, silent)
    local need = cost or ManualPlay.MANUAL_EN_COST
    if need <= 0 then return true end
    if not s or not s.p1 or not s.p1.st then return false end
    local p1 = s.p1
    if (p1.st.en or 0) < need then
        if not silent then
            Audio.Play("wb_alert")
            State.Toast("精力不足，可先结算落袋")
        end
        return false
    end
    p1.st.en = State.Clamp(p1.st.en - need)
    return true
end

function ManualPlay.ChargeEnergy(s)
    return ManualPlay.ChargeEnergyStep(s, ManualPlay.MANUAL_EN_COST, false)
end

return ManualPlay
