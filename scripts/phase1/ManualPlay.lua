-- ============================================================================
-- ManualPlay: 「亲自上手」全局协调器
--   * 手操画在显示器屏幕里（不是弹窗）：被手操的窗口占满画面，其余窗口以缩略标签排在底部
--   * 挂机收益照算，手操是纯加成；每次搜刮结算额外扣 MANUAL_EN_COST 精力
--   * 现实挂机保护：MANUAL_IDLE_SEC 秒无操作自动切回挂机
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local ManualPlay = {}

local dailyLuckyMod_ = nil
local function getDailyLucky()
    if dailyLuckyMod_ == false then return nil end
    if not dailyLuckyMod_ then
        local ok, m = pcall(require, "phase1/DailyLucky")
        dailyLuckyMod_ = (ok and m) or false
    end
    return dailyLuckyMod_ or nil
end

ManualPlay.MANUAL_EN_COST = 2
ManualPlay.MANUAL_IDLE_SEC = 90

-- 全部 12 款游戏均有专属原作级手操玩法
ManualPlay.MODES = {
    raid = "raid",           -- 八宝粥行动（搜打撤）
    gold = "gold",           -- 毒奶粉（深渊过图）
    private = "private",     -- 一刀999（打宝砍教主）
    boost = "boost",         -- 农药峡谷（推塔抢龙）
    account = "account",     -- 梦幻东游（捉鬼鉴宝）
    companion = "companion", -- 暖心连麦（双人PK）
    tetris = "tetris",       -- 塔科夫仓管代整理（俄罗斯方块）
    siege = "siege",         -- 攻城弹弹堂（愤怒的小鸟）
    miner = "miner",         -- 怀旧矿洞（黄金矿工）
    merge = "merge",         -- 合大金砖（合成大西瓜）
    match3 = "match3",       -- 富婆代消（经典三消）
    brick = "brick",         -- 暗黑破壁（弹珠打砖块）
}

local activeKey_ = nil       -- 被手操的游戏 key（同时只手操一个窗口）
local idleT_ = 0.0
local closeHook_ = nil
local roundActiveFn_ = nil

function ManualPlay.SetCloseHook(fn)
    closeHook_ = fn
end

function ManualPlay.ForceCloseIfActive()
    if activeKey_ and closeHook_ then
        closeHook_()
    end
end

function ManualPlay.SetRoundActiveFn(fn)
    roundActiveFn_ = fn
end

function ManualPlay.IsInActiveRound()
    return activeKey_ ~= nil and roundActiveFn_ ~= nil and roundActiveFn_() == true
end

function ManualPlay.IsExhaustedGrace()
    return State.runtime and State.runtime.manualExhaustedGrace == true
end

function ManualPlay.ClearExhaustedGrace()
    if State.runtime then
        State.runtime.manualExhaustedGrace = false
        State.runtime.manualGraceSettled = false
    end
end

function ManualPlay.TriggerExhaustedGrace(s, silent)
    if s and s.p1 and s.p1.st then
        s.p1.st.en = 0
    end
    local was = State.runtime and State.runtime.manualExhaustedGrace == true
    if State.runtime then State.runtime.manualExhaustedGrace = true end
    if not was and not silent then
        Audio.Play("wb_alert")
        State.Toast("精力见底！打完手头这轮将自动下机休息")
    end
end

function ManualPlay.CanStartNewContent(s, cost)
    if ManualPlay.IsExhaustedGrace() then return false end
    if s and s.p1 and s.p1.mustRest then return false end
    return ManualPlay.CanAffordStep(s, cost)
end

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
        State.Toast("90 秒没操作，已切回自动挂机")
        ManualPlay.End()
        return true
    end
    return false
end

local function calcEffectiveNeed(s, cost)
    if cost == 0 then return 0 end
    local need = (cost ~= nil) and math.max(1, math.floor(cost / 1.5 + 0.5)) or ManualPlay.MANUAL_EN_COST
    if need <= 0 then return 0 end
    local dl = getDailyLucky()
    local dMods = (dl and s) and dl.GetModifiers(s) or nil
    if dMods and dMods.enCostMul and dMods.enCostMul < 1.0 then
        need = math.max(1, math.floor(need * dMods.enCostMul + 0.5))
    end
    return need
end

--- 每处/每段结算时扣精力；精力不够返回 false（调用方应提示或允许安全结算）
function ManualPlay.CanAffordStep(s, cost)
    local need = calcEffectiveNeed(s, cost)
    local en = s and s.p1 and s.p1.st and s.p1.st.en or 0
    return en >= need
end

function ManualPlay.CanAfford(s)
    return ManualPlay.CanAffordStep(s, ManualPlay.MANUAL_EN_COST)
end

function ManualPlay.ChargeEnergyStep(s, cost, silent, allowGrace)
    if cost == 0 then return true end
    local need = calcEffectiveNeed(s, cost)
    if need <= 0 then return true end
    if not s or not s.p1 or not s.p1.st then return false end
    local p1 = s.p1
    local prevEn = p1.st.en or 0
    if allowGrace then
        if prevEn > 0 then
            p1.st.en = State.Clamp(prevEn - need)
            if p1.st.en <= 0 then
                ManualPlay.TriggerExhaustedGrace(s, silent)
            end
            return true
        end
        if not (State.runtime and State.runtime.manualGraceSettled) then
            if State.runtime then State.runtime.manualGraceSettled = true end
            ManualPlay.TriggerExhaustedGrace(s, silent)
            return true
        end
        if not silent then
            Audio.Play("wb_alert")
            State.Toast("精力已见底，请先下机休息")
        end
        return false
    end
    if prevEn < need then
        if not silent then
            Audio.Play("wb_alert")
            State.Toast("精力不足，可先结算落袋")
        end
        return false
    end
    p1.st.en = State.Clamp(prevEn - need)
    return true
end

function ManualPlay.ChargeEnergy(s)
    return ManualPlay.ChargeEnergyStep(s, ManualPlay.MANUAL_EN_COST, false)
end

return ManualPlay
