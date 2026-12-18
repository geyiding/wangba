-- ============================================================================
-- GameAlgoService: GameGrowth SDK（urhox-libs/GameAlgo）统一封装
--   * 最早安全启动点初始化 SDK（不阻塞首屏；异常隔离，不阻断游戏）
--   * 激励视频统一走 GameAlgo.ShowRewardVideoAd（广告位登记 gap_ ID）
--   * 新用户流程里程碑 / 自定义业务事件 / 标准关卡起止封装
--   * 记录 play 会话（是否老玩家由接入前存档判断）
-- ============================================================================
local GameAlgo = require("urhox-libs.GameAlgo")

local GameAlgoService = {}

-- 广告位 ID：来自 gamegrowth ad-placements apply（key -> gap_ 稳定 ID）
GameAlgoService.AD_PLACEMENTS = {
    need_freeze      = "gap_16772aed14fa46178a69f7f5c0b6f66e",
    redpacket_group  = "gap_f0800ef3d5d642d59b11a8781293ab60",
    daily_bonus      = "gap_662b0ee252d84b338c487fe2e84cc481",
    feijie_favor     = "gap_36afe3302d4a41fcaa2bb2425a0987fb",
    double_yield     = "gap_510667534bfa475bb45bc82ba62accdd",
    warehouse_15x    = "gap_7a56a29f386843399338061d1bcca914",
    cafe_airdrop     = "gap_a04f959272764f7fa4c8b50d18d7772d",
    p2_influencer    = "gap_898c32987a8e4f01bd6af77fc0c68999",
    p2_rival_counter = "gap_315e14511cb148159383289145e0e7ec",
    p2_hw_box        = "gap_729b149deded454cb7d9f57eced6d1b7",
}

local GAME_KEY_ = "ga_live_1cd8b651d2b5d8f4529ceb91d5339eee7efce3f034195f3d"
local BASE_URL_ = "https://game-algo-sdk.dictapis.cn"
local APP_VERSION_DEFAULT_ = "1.0.3"
local EXPERIMENT_INTEGRATION_VERSION_ = 1

local initialized_ = false
local userId_ = nil

-- 里程碑类型与节点（必须与 Report Pack 顶层 milestones[].points 逐字一致）
GameAlgoService.MILESTONE_NEW_USER = "new_user"
GameAlgoService.MILESTONE_GLOBAL = "global"

-- 新用户关键流程节点（顺序即漏斗顺序）
GameAlgoService.POINTS = {
    ENTER_TITLE = "进入标题页",          -- 首次进入游戏标题界面
    START_NEW_GAME = "开始新游戏",        -- 点开始闯荡并完成开局初始化
    VERIFY_ID = "完成实名核验",           -- 前台核验身份证开卡
    BOOT_PC = "首次刷卡上机",             -- 第一次成功开机
    START_WORK = "开始第一次搬砖",        -- 第一次开始搬砖/接单
    FINISH_FIRST_ROUND = "完成首轮搬砖",  -- 第一次完成一轮搬砖结算
    FIRST_INCOME = "赚到第一笔现金",      -- 首次获得搬砖现金收入
    REACH_PHASE2 = "晋升网吧管理员",      -- 持股 >10% 进入二阶段
    BECOME_BOSS = "成为网吧老板",         -- 持股 >=50% 晋升老板
    FIRST_ENDING = "达成首个结局",        -- 首次触发结局
}

-- 全局（长期）里程碑节点
GameAlgoService.GLOBAL_POINTS = {
    FIRST_SHARE = "首次认购股份",         -- 第一次成功认购网吧股份
    JOIN_GROUP = "首次进大佬红包群",      -- 首次看广告加入老板红包群
    OPEN_STUDIO = "开启包厢工作室",       -- 解锁 VIP 包厢打金工作室
    PASS_CHAPTER_4 = "开启股份认购期",    -- 章节推进到可盘店（chapter 4）
    PASS_CHAPTER_8 = "开启商业版图扩张",  -- 二阶段章节 8
    OWN_100 = "百分百控股网吧",           -- 持股 100%
}

local function safeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        print("[GameAlgoService] error: " .. tostring(err))
    end
    return ok
end

local function resolveAppVersion()
    local ok, ver = pcall(function()
        if type(GetProjectVersion) == "function" then return GetProjectVersion() end
    end)
    if ok and type(ver) == "string" and ver ~= "" then return ver end
    return APP_VERSION_DEFAULT_
end

local function hasExistingProgress()
    -- 接入前已有真实游戏进度（存档存在且已推进到一定天数/章节）才判定老玩家；
    -- 自动建档、初始现金和新手赠品都不算进度。
    local ok, SaveService = pcall(require, "core/SaveService")
    if not ok or not SaveService then return nil end
    local ok2, loaded = pcall(SaveService.PeekLocal)
    if not ok2 or not loaded then return nil end -- 本地无档：无法判断，省略 isOldUser
    if (tonumber(loaded.day) or 1) > 1 or (tonumber(loaded.chapter) or 0) > 0 or (loaded.phase or 1) > 1 then
        return true
    end
    return false
end

function GameAlgoService.Init()
    if initialized_ then return true end
    initialized_ = true

    local ok = safeCall(function()
        local opts = {
            baseUrl = BASE_URL_,
            gameKey = GAME_KEY_,
            appVersion = resolveAppVersion(),
            experimentIntegrationVersion = EXPERIMENT_INTEGRATION_VERSION_,
            device = { runtime = "taptap_mini_game" },
        }
        local isOld = hasExistingProgress()
        if isOld ~= nil then
            opts.isOldUser = isOld
        end
        GameAlgo.Init(opts)
        print("[GameAlgoService] SDK init requested (isOldUser=" .. tostring(isOld) .. ")")
    end)
    if not ok then
        -- 初始化失败不阻断游戏；后续埋点调用会自行忽略
        print("[GameAlgoService] SDK init failed")
    end
    return ok
end

function GameAlgoService.IsEnabled()
    return initialized_ == true
end

-- 里程碑（专用 helper，自动去重）
function GameAlgoService.Milestone(milestoneType, milestonePoint, payload)
    if not initialized_ then return false end
    local ok, ret, err = pcall(GameAlgo.TrackMilestone, milestoneType, milestonePoint, payload)
    if not ok then return false end
    if ret then return true end
    if err ~= "duplicate milestone" then
        print("[GameAlgoService] milestone rejected: " .. tostring(milestoneType) .. "/" .. tostring(milestonePoint) .. " -> " .. tostring(err))
    end
    return false
end

function GameAlgoService.NewUserPoint(point, payload)
    return GameAlgoService.Milestone(GameAlgoService.MILESTONE_NEW_USER, point, payload)
end

function GameAlgoService.GlobalPoint(point, payload)
    return GameAlgoService.Milestone(GameAlgoService.MILESTONE_GLOBAL, point, payload)
end

-- 首次获得搬砖现金收入（本进程只尝试一次，SDK 侧再做跨会话持久去重）
local firstIncomeChecked_ = false
function GameAlgoService.MarkFirstIncome(amount)
    if firstIncomeChecked_ then return false end
    firstIncomeChecked_ = true
    return GameAlgoService.NewUserPoint(GameAlgoService.POINTS.FIRST_INCOME, { amount = tonumber(amount) or 0 })
end

-- 标准关卡/尝试起止：生成稳定尝试 ID（不依赖 os.time，headless 安全）
local attemptSeq_ = 0
local attemptRngSeeded_ = false
local function createAttemptId()
    if not attemptRngSeeded_ then
        attemptRngSeeded_ = true
        local okT, ts = pcall(function()
            if Time and type(Time.GetTimeSinceEpochMs) == "function" then return Time:GetTimeSinceEpochMs() end
            if Time and tonumber(Time.systemTime) then return math.floor(tonumber(Time.systemTime) * 1000) end
            return os.time()
        end)
        local addr = tonumber((tostring({}):match("0x(%x+)") or "0"), 16) or 0
        pcall(math.randomseed, ((okT and tonumber(ts)) or 0) + addr)
    end
    attemptSeq_ = attemptSeq_ + 1
    local function r4() return string.format("%04x", math.random(0, 65535)) end
    local tail = (tostring({}):match("(%x%x%x%x)$")) or "0000"
    return string.format("att_%s%s%s_%d", r4(), r4(), tail, attemptSeq_)
end

function GameAlgoService.LevelStart(levelId, levelNo, mode, extra)
    if not initialized_ then return nil end
    local attemptId = createAttemptId()
    local payload = {
        level_attempt_id = attemptId,
        level_id = levelId,
        mode = mode,
    }
    if levelNo ~= nil then payload.level_no = levelNo end
    if extra then
        for k, v in pairs(extra) do
            if payload[k] == nil then payload[k] = v end
        end
    end
    safeCall(GameAlgo.TrackLevelStart, payload)
    return attemptId
end

function GameAlgoService.LevelEnd(attemptId, levelId, levelNo, mode, result, extra)
    if not initialized_ or not attemptId then return false end
    local payload = {
        level_attempt_id = attemptId,
        level_id = levelId,
        mode = mode,
        result = result,
    }
    if levelNo ~= nil then payload.level_no = levelNo end
    if extra then
        for k, v in pairs(extra) do
            if payload[k] == nil then payload[k] = v end
        end
    end
    safeCall(GameAlgo.TrackLevelEnd, payload)
    return true
end

-- 自定义业务事件（扁平 payload）
function GameAlgoService.Event(name, payload)
    if not initialized_ then return false end
    local ok, ret = pcall(GameAlgo.TrackEvent, name, payload)
    return ok and ret == true
end

-- 激励视频广告：统一走官方封装；返回是否受理及请求错误
-- callback(result) 仅在宿主返回原始结果时触发；是否发奖只看 result.success == true
function GameAlgoService.ShowRewardVideoAd(placementKey, callback, payload)
    if not initialized_ then return false, "sdk not initialized" end
    local adId = GameAlgoService.AD_PLACEMENTS[placementKey]
    if not adId then return false, "unknown placement: " .. tostring(placementKey) end
    local ok, accepted, err = pcall(GameAlgo.ShowRewardVideoAd, adId, callback, payload)
    if not ok then
        print("[GameAlgoService] ShowRewardVideoAd error: " .. tostring(accepted))
        return false, tostring(accepted)
    end
    return accepted == true, err
end

function GameAlgoService.Flush(cb)
    if not initialized_ then return end
    safeCall(GameAlgo.Flush, cb)
end

function GameAlgoService.UserId()
    if userId_ then return userId_ end
    local ok, data = pcall(function() return GameAlgo.Snapshot() end)
    if ok and type(data) == "table" then
        local uid = data.userId or (data.identity and data.identity.userId)
        if uid then userId_ = uid end
    end
    return userId_
end

return GameAlgoService
