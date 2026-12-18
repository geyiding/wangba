-- ============================================================================
-- LeaderboardService: UrhoX clientCloud 真实玩家云变量排行榜服务
--   * 4 张榜单：商业市值榜(降序) / 极速盘店榜(升序) / 传奇毕业榜(升序) / 本周冲刺榜(按北京时间ISO周轮换)
--   * 严格遵循 clientCloud 约束：32位有符号整数上限防溢出、GetUserNickname 拉真实昵称、
--     服务器时间计算周榜 Key、BatchSet 合并写入与 30s 节流、8s 超时看门狗与离线降级。
-- ============================================================================
local State = require("core/State")
local SaveService = require("core/SaveService")
local Expansion = require("phase2/Expansion")

local LeaderboardService = {}

local META_KEY = "wb_lb_v1_meta"
local SUBMIT_COOLDOWN_SEC = 30.0
local CACHE_TTL_SEC = 20.0
local WATCHDOG_TIMEOUT_SEC = 8.0
local MAX_SAFE_INT = 2000000000

LeaderboardService.BOARDS = {
    { id = "valuation",  title = "市值榜", key = "wb_lb_v1_val",     orderAsc = false, unit = "cash", rule = "按商业总市值降序" },
    { id = "p2_speed",   title = "盘店榜", key = "wb_lb_v1_p2day",   orderAsc = true,  unit = "day",  rule = "进二阶段最少天数" },
    { id = "grad_speed", title = "毕业榜", key = "wb_lb_v1_gradday", orderAsc = true,  unit = "day",  rule = "满毕业最少总天数" },
    { id = "weekly",     title = "本周榜", key = nil,                orderAsc = false, unit = "cash", rule = "每周一零点(京)重置" },
}

local cloudOverride = nil
local nicknameOverride = nil
local timeOverrideFn = nil

local elapsedClock_ = 0
local lastSubmitAt_ = -999
local lastSubmitted_ = { val = 0, p2Day = 0, gradDay = 0, weekKey = "", weekVal = 0 }
local cloudPeak_ = { synced = false, syncing = false, val = 0, p2Day = 0, gradDay = 0, weekKey = "", weekVal = 0 }
local boardCache_ = {}
local activeFetch_ = nil

function LeaderboardService.SetMocks(cloudMock, nicknameFn, timeFn)
    cloudOverride = cloudMock
    nicknameOverride = nicknameFn
    timeOverrideFn = timeFn
end

function LeaderboardService.ClearCache()
    boardCache_ = {}
    lastSubmitAt_ = -999
    lastSubmitted_ = { val = 0, p2Day = 0, gradDay = 0, weekKey = "", weekVal = 0 }
    cloudPeak_ = { synced = false, syncing = false, val = 0, p2Day = 0, gradDay = 0, weekKey = "", weekVal = 0 }
end

local function getCloud()
    if cloudOverride ~= nil then return cloudOverride end
    return clientCloud
end

function LeaderboardService.IsCloudAvailable()
    local cc = getCloud()
    if not cc then return false end
    local uid = cc.userId or 0
    return uid ~= 0 and uid ~= ""
end

function LeaderboardService.GetServerTimeSec()
    local t = 0
    if timeOverrideFn then
        t = timeOverrideFn()
    elseif common and common.get_server_time then
        t = common.get_server_time()
    end
    if type(t) ~= "number" or t <= 0 then return nil end
    return math.floor(t)
end

function LeaderboardService.GetServerWeekKey()
    local t = LeaderboardService.GetServerTimeSec()
    if not t then return nil end
    local bj = t + 8 * 3600
    local dt = os.date("!*t", bj)
    if not dt then return nil end
    local isoWday = (dt.wday == 1) and 7 or (dt.wday - 1)
    local thu = bj + (4 - isoWday) * 86400
    local thuDt = os.date("!*t", thu)
    if not thuDt then return nil end
    local isoWeek = math.floor((thuDt.yday - 1) / 7) + 1
    return string.format("%04dW%02d", thuDt.year, isoWeek)
end

function LeaderboardService.GetBoardConfig(boardId)
    for _, b in ipairs(LeaderboardService.BOARDS) do
        if b.id == boardId then return b end
    end
    return LeaderboardService.BOARDS[1]
end

function LeaderboardService.GetBoardKey(boardId)
    local cfg = LeaderboardService.GetBoardConfig(boardId)
    if cfg.id == "weekly" then
        local wk = LeaderboardService.GetServerWeekKey()
        if not wk then return nil, cfg, nil end
        return "wb_lb_v1_wk_" .. wk, cfg, wk
    end
    return cfg.key, cfg, nil
end

local function clampInt(v)
    local n = math.floor(tonumber(v) or 0)
    if n < 0 then return 0 end
    if n > MAX_SAFE_INT then return MAX_SAFE_INT end
    return n
end

local function ensurePrefsRecords()
    local prefs = SaveService and SaveService.prefs
    if not prefs then return nil end
    if type(prefs.lbRecords) ~= "table" then prefs.lbRecords = {} end
    local r = prefs.lbRecords
    r.bestPhase2Day = math.max(0, math.floor(tonumber(r.bestPhase2Day) or 0))
    r.bestGraduatedDay = math.max(0, math.floor(tonumber(r.bestGraduatedDay) or 0))
    r.peakValuation = math.max(0, math.floor(tonumber(r.peakValuation) or 0))
    r.bestWeekKey = tostring(r.bestWeekKey or "")
    r.bestWeekVal = math.max(0, math.floor(tonumber(r.bestWeekVal) or 0))
    return r
end

local function minPos(a, b)
    a = math.max(0, math.floor(tonumber(a) or 0))
    b = math.max(0, math.floor(tonumber(b) or 0))
    if a <= 0 then return b end
    if b <= 0 then return a end
    return math.min(a, b)
end

function LeaderboardService.ComputeScores(s)
    local prefs = SaveService and SaveService.prefs
    local lbr = ensurePrefsRecords()
    local prevVal = lbr and lbr.peakValuation or 0
    local prevP2 = lbr and lbr.bestPhase2Day or 0
    local prevGrad = lbr and lbr.bestGraduatedDay or 0
    local prevWk = lbr and lbr.bestWeekKey or ""
    local prevWkVal = lbr and lbr.bestWeekVal or 0

    local curVal = s and Expansion.SyncValuationRecord(s, prefs) or 0
    local peakVal = math.max(curVal, prevVal)
    if lbr and peakVal > lbr.peakValuation then lbr.peakValuation = peakVal end

    local rec = (s and s.records) or {}
    local curP2 = (rec.phase2Day or 0)
    if curP2 <= 0 and s and s.phase == 2 then
        curP2 = math.max(1, math.floor(tonumber(s.day) or 1))
        rec.phase2Day = curP2
    end
    local bestP2Day = minPos(curP2, prevP2)
    if lbr and bestP2Day > 0 then lbr.bestPhase2Day = bestP2Day end

    local bestGradDay = minPos(rec.graduatedDay or 0, prevGrad)
    if lbr and bestGradDay > 0 then lbr.bestGraduatedDay = bestGradDay end

    local wk = LeaderboardService.GetServerWeekKey()
    local weekVal = 0
    if wk then
        if lbr then
            if lbr.bestWeekKey ~= wk then
                lbr.bestWeekKey = wk
                lbr.bestWeekVal = curVal
            else
                lbr.bestWeekVal = math.max(lbr.bestWeekVal or 0, curVal)
            end
            weekVal = lbr.bestWeekVal
        else
            weekVal = curVal
        end
    end

    local lbrChanged = lbr and (
        lbr.peakValuation ~= prevVal or lbr.bestPhase2Day ~= prevP2
        or lbr.bestGraduatedDay ~= prevGrad or lbr.bestWeekKey ~= prevWk
        or lbr.bestWeekVal ~= prevWkVal
    ) or false

    local sharePct = math.max(0, math.min(100, math.floor((s and s.pandian and s.pandian.sharePct) or (s and s.phase == 2 and 100 or 0))))
    local branches = (s and s.phase == 2 and s.p2 and s.p2.expansion and (s.p2.expansion.branches or 1)) or 0
    local rep = (s and s.phase == 2 and s.p2 and s.p2.reputation) or 0
    local tierCode = s and select(1, Expansion.GetEmpireTier(s)) or "P1"

    local meta = {
        t = tierCode,
        ph = (s and s.phase) or 1,
        d = (s and s.day) or 1,
        sh = sharePct,
        br = branches,
        rep = math.floor(rep * 10 + 0.5),
        ng = (s and s.ngPlusCount) or 0,
    }
    return {
        val = clampInt(peakVal),
        curVal = clampInt(curVal),
        p2Day = clampInt(bestP2Day),
        gradDay = clampInt(bestGradDay),
        weekKey = wk,
        weekVal = clampInt(weekVal),
        meta = meta,
        lbrChanged = lbrChanged,
    }
end

function LeaderboardService.GetLocalScore(boardId, s)
    local sc = LeaderboardService.ComputeScores(s)
    if boardId == "p2_speed" then
        return sc.p2Day
    elseif boardId == "grad_speed" then
        return sc.gradDay
    elseif boardId == "weekly" then
        return sc.weekVal > 0 and sc.weekVal or sc.curVal
    else
        return sc.val
    end
end

function LeaderboardService.FormatScore(boardId, scoreVal)
    local n = math.floor(tonumber(scoreVal) or 0)
    if boardId == "p2_speed" or boardId == "grad_speed" then
        if n <= 0 then return "未达成" end
        return tostring(n) .. "天"
    end
    if n <= 0 then return "¥0" end
    if n >= 100000000 then
        return string.format("¥%.2f亿", n / 100000000)
    elseif n >= 10000 then
        return string.format("¥%.1f万", n / 10000)
    end
    return "¥" .. tostring(n)
end

function LeaderboardService.FormatMetaSub(meta)
    if type(meta) ~= "table" then return "南城玩家" end
    local ph = tonumber(meta.ph) or 1
    local t = tostring(meta.t or (ph == 2 and "P2" or "P1"))
    local parts = {}
    if t == "LEGEND" then parts[#parts + 1] = "传奇"
    elseif t == "SSS" or t == "SS" or t == "S" then parts[#parts + 1] = t .. "帝国"
    elseif ph == 2 then parts[#parts + 1] = "老板篇"
    else parts[#parts + 1] = "搬砖篇" end

    if ph == 2 then
        local sh = math.floor(tonumber(meta.sh) or 0)
        local br = math.floor(tonumber(meta.br) or 1)
        local rep = (tonumber(meta.rep) or 30) / 10
        parts[#parts + 1] = sh .. "%股"
        if br > 1 then parts[#parts + 1] = br .. "店" end
        if rep > 0 then parts[#parts + 1] = string.format("%.1f★", rep) end
    else
        local d = math.floor(tonumber(meta.d) or 1)
        parts[#parts + 1] = "第" .. d .. "天"
    end
    local ng = math.floor(tonumber(meta.ng) or 0)
    if ng > 0 then parts[#parts + 1] = ng .. "周目" end
    return table.concat(parts, " · ")
end

local function commitToCloud(sc, onDone)
    local cc = getCloud()
    local bs = cc:BatchSet()
    local wroteAny = false
    if sc.val > 0 and sc.val >= (cloudPeak_.val or 0) then
        bs:SetInt("wb_lb_v1_val", sc.val)
        bs:Set(META_KEY, sc.meta)
        wroteAny = true
    end
    if sc.p2Day > 0 and ((cloudPeak_.p2Day or 0) == 0 or sc.p2Day <= cloudPeak_.p2Day) then
        bs:SetInt("wb_lb_v1_p2day", sc.p2Day)
        wroteAny = true
    end
    if sc.gradDay > 0 and ((cloudPeak_.gradDay or 0) == 0 or sc.gradDay <= cloudPeak_.gradDay) then
        bs:SetInt("wb_lb_v1_gradday", sc.gradDay)
        wroteAny = true
    end
    if sc.weekKey and sc.weekVal > 0 and (sc.weekKey ~= cloudPeak_.weekKey or sc.weekVal >= (cloudPeak_.weekVal or 0)) then
        bs:SetInt("wb_lb_v1_wk_" .. sc.weekKey, sc.weekVal)
        wroteAny = true
    end
    if not wroteAny then
        if onDone then onDone(true, "cloud_higher") end
        return true
    end

    lastSubmitAt_ = elapsedClock_
    bs:Save("leaderboard sync", {
        ok = function()
            lastSubmitted_.val = math.max(lastSubmitted_.val, sc.val)
            cloudPeak_.val = math.max(cloudPeak_.val or 0, sc.val)
            if sc.p2Day > 0 then
                lastSubmitted_.p2Day = minPos(lastSubmitted_.p2Day, sc.p2Day)
                cloudPeak_.p2Day = minPos(cloudPeak_.p2Day or 0, sc.p2Day)
            end
            if sc.gradDay > 0 then
                lastSubmitted_.gradDay = minPos(lastSubmitted_.gradDay, sc.gradDay)
                cloudPeak_.gradDay = minPos(cloudPeak_.gradDay or 0, sc.gradDay)
            end
            if sc.weekKey then
                lastSubmitted_.weekKey = sc.weekKey
                lastSubmitted_.weekVal = math.max(lastSubmitted_.weekVal, sc.weekVal)
                cloudPeak_.weekKey = sc.weekKey
                cloudPeak_.weekVal = math.max(cloudPeak_.weekVal or 0, sc.weekVal)
            end
            boardCache_ = {}
            if onDone then onDone(true) end
        end,
        error = function(code, reason)
            if onDone then onDone(false, reason or tostring(code or "error")) end
        end,
        timeout = function()
            if onDone then onDone(false, "timeout") end
        end,
    })
    return true
end

function LeaderboardService.SubmitProgress(s, force, onDone)
    if not s then
        if onDone then onDone(false, "no_state") end
        return false
    end
    local sc = LeaderboardService.ComputeScores(s)
    if sc.lbrChanged and SaveService and SaveService.SavePrefs then
        SaveService.SavePrefs()
    end

    if not LeaderboardService.IsCloudAvailable() then
        if onDone then onDone(false, "offline") end
        return false
    end

    local improved = (sc.val > lastSubmitted_.val)
        or (sc.p2Day > 0 and (lastSubmitted_.p2Day == 0 or sc.p2Day < lastSubmitted_.p2Day))
        or (sc.gradDay > 0 and (lastSubmitted_.gradDay == 0 or sc.gradDay < lastSubmitted_.gradDay))
        or (sc.weekKey ~= nil and (sc.weekKey ~= lastSubmitted_.weekKey or sc.weekVal > lastSubmitted_.weekVal))

    if not force then
        if (elapsedClock_ - lastSubmitAt_) < SUBMIT_COOLDOWN_SEC and not improved then
            if onDone then onDone(true, "throttled") end
            return true
        end
        if not improved and (elapsedClock_ - lastSubmitAt_) < 300.0 then
            if onDone then onDone(true, "unchanged") end
            return true
        end
    end

    if not cloudPeak_.synced then
        if cloudPeak_.syncing then
            if onDone then onDone(true, "syncing_peak") end
            return true
        end
        cloudPeak_.syncing = true
        local cc = getCloud()
        local bg = cc:BatchGet():Key("wb_lb_v1_val"):Key("wb_lb_v1_p2day"):Key("wb_lb_v1_gradday")
        if sc.weekKey then bg:Key("wb_lb_v1_wk_" .. sc.weekKey) end
        bg:Fetch({
            ok = function(_, iscores)
                cloudPeak_.syncing = false
                cloudPeak_.synced = true
                local isc = iscores or {}
                cloudPeak_.val = math.max(cloudPeak_.val or 0, tonumber(isc.wb_lb_v1_val) or 0)
                cloudPeak_.p2Day = minPos(cloudPeak_.p2Day or 0, tonumber(isc.wb_lb_v1_p2day) or 0)
                cloudPeak_.gradDay = minPos(cloudPeak_.gradDay or 0, tonumber(isc.wb_lb_v1_gradday) or 0)
                if sc.weekKey then
                    cloudPeak_.weekKey = sc.weekKey
                    cloudPeak_.weekVal = math.max(cloudPeak_.weekVal or 0, tonumber(isc["wb_lb_v1_wk_" .. sc.weekKey]) or 0)
                end
                local lbr = ensurePrefsRecords()
                if lbr then
                    lbr.peakValuation = math.max(lbr.peakValuation, cloudPeak_.val)
                    if cloudPeak_.p2Day > 0 then lbr.bestPhase2Day = minPos(lbr.bestPhase2Day, cloudPeak_.p2Day) end
                    if cloudPeak_.gradDay > 0 then lbr.bestGraduatedDay = minPos(lbr.bestGraduatedDay, cloudPeak_.gradDay) end
                    if sc.weekKey and lbr.bestWeekKey == sc.weekKey then
                        lbr.bestWeekVal = math.max(lbr.bestWeekVal, cloudPeak_.weekVal)
                    end
                end
                commitToCloud(LeaderboardService.ComputeScores(s), onDone)
            end,
            error = function()
                cloudPeak_.syncing = false
                cloudPeak_.synced = true
                commitToCloud(sc, onDone)
            end,
            timeout = function()
                cloudPeak_.syncing = false
                cloudPeak_.synced = true
                commitToCloud(sc, onDone)
            end,
        })
        return true
    end

    return commitToCloud(sc, onDone)
end

local function defaultNickname(uid)
    local str = tostring(uid or "0")
    local tail = (#str > 4) and str:sub(-4) or str
    return "老板#" .. tail
end

local function fetchNicknames(userIds, cb)
    if #userIds == 0 then cb({}); return end
    local fn = nicknameOverride or (type(GetUserNickname) == "function" and GetUserNickname) or nil
    if not fn then
        cb({})
        return
    end
    local okCall = pcall(fn, {
        userIds = userIds,
        onSuccess = function(nicknames)
            local map = {}
            for _, info in ipairs(nicknames or {}) do
                if info and info.userId and info.nickname and info.nickname ~= "" then
                    map[info.userId] = info.nickname
                end
            end
            cb(map)
        end,
        onError = function()
            cb({})
        end,
    })
    if not okCall then cb({}) end
end

function LeaderboardService.FetchBoard(boardId, page, pageSize, forceRefresh, onDone, stateOpt)
    page = math.max(1, math.floor(tonumber(page) or 1))
    pageSize = math.max(1, math.min(20, math.floor(tonumber(pageSize) or 6)))
    local key, cfg, weekKey = LeaderboardService.GetBoardKey(boardId)
    local localScore = LeaderboardService.GetLocalScore(cfg.id, stateOpt)

    if not LeaderboardService.IsCloudAvailable() then
        local res = {
            ok = false, offline = true, boardId = cfg.id, weekKey = weekKey,
            page = page, pageSize = pageSize, total = 0,
            myRank = 0, myScore = localScore, entries = {},
            reason = "离线模式 · 联网登录后查看真实排行",
        }
        if onDone then onDone(res) end
        return res
    end

    if not key then
        local res = {
            ok = false, offline = true, noTime = true, boardId = cfg.id, weekKey = nil,
            page = page, pageSize = pageSize, total = 0,
            myRank = 0, myScore = localScore, entries = {},
            reason = "正在等待服务器校时，请稍后刷新",
        }
        if onDone then onDone(res) end
        return res
    end

    local cacheKey = key .. ":" .. page .. ":" .. pageSize
    local cached = boardCache_[cacheKey]
    if (not forceRefresh) and cached and (elapsedClock_ - cached.at) < CACHE_TTL_SEC then
        local copy = State.DeepCopy(cached.data)
        if copy.myScore == 0 and localScore > 0 then copy.myScore = localScore end
        if onDone then onDone(copy) end
        return copy
    end

    local cc = getCloud()
    local startIdx = (page - 1) * pageSize
    local seq = (activeFetch_ and activeFetch_.seq or 0) + 1
    local req = {
        seq = seq,
        elapsed = 0,
        done = false,
        gotList = false,
        gotRank = false,
        gotTotal = false,
        entries = nil,
        myRank = 0,
        myCloudScore = 0,
        total = 0,
        err = nil,
    }
    activeFetch_ = req

    local function finish(okFlag, errReason)
        if req.done then return end
        req.done = true
        if activeFetch_ and activeFetch_.seq == req.seq then activeFetch_ = nil end
        local list = req.entries or {}
        local myRank = req.myRank or 0
        local foundInPage = false
        for _, e in ipairs(list) do
            if e.isMe and e.rank > 0 then
                myRank = e.rank
                foundInPage = true
                break
            end
        end
        if cfg.orderAsc and (not foundInPage) and myRank > 0 and (req.total or 0) >= myRank then
            myRank = math.max(1, req.total - myRank + 1)
        end
        local result = {
            ok = okFlag,
            offline = false,
            boardId = cfg.id,
            weekKey = weekKey,
            page = page,
            pageSize = pageSize,
            total = math.max(req.total or 0, #list),
            myRank = myRank,
            myScore = (req.myCloudScore and req.myCloudScore > 0) and req.myCloudScore or localScore,
            entries = list,
            reason = errReason,
        }
        if okFlag then
            boardCache_[cacheKey] = { at = elapsedClock_, data = State.DeepCopy(result) }
        end
        if onDone then onDone(result) end
    end
    req.finish = finish

    local function tryComplete()
        if req.done then return end
        if req.gotList and req.gotRank and req.gotTotal then
            finish(true)
        end
    end

    local listEvents = {
        ok = function(rankList)
            if req.done then return end
            local out = {}
            local uids = {}
            local myUid = cc.userId
            for i, item in ipairs(rankList or {}) do
                local uid = item.userId or item.player or 0
                local scoreVal = (item.iscore and item.iscore[key]) or 0
                local meta = (item.score and item.score[META_KEY]) or nil
                out[#out + 1] = {
                    rank = startIdx + i,
                    userId = uid,
                    nickname = defaultNickname(uid),
                    score = math.floor(tonumber(scoreVal) or 0),
                    meta = meta,
                    sub = LeaderboardService.FormatMetaSub(meta),
                    isMe = (uid ~= 0 and uid == myUid),
                }
                if uid ~= 0 then uids[#uids + 1] = uid end
            end
            fetchNicknames(uids, function(nickMap)
                if req.done then return end
                for _, entry in ipairs(out) do
                    local nk = nickMap[entry.userId]
                    if nk and nk ~= "" then
                        entry.nickname = nk
                    end
                end
                req.entries = out
                req.gotList = true
                tryComplete()
            end)
        end,
        error = function(code, reason)
            if req.done then return end
            finish(false, reason or ("读取排行失败(" .. tostring(code or "") .. ")"))
        end,
        timeout = function()
            if req.done then return end
            finish(false, "排行榜请求超时，请重试")
        end,
    }

    if cfg.orderAsc then
        cc:GetRankList(key, startIdx, pageSize, true, listEvents, META_KEY)
    else
        cc:GetRankList(key, startIdx, pageSize, listEvents, META_KEY)
    end

    cc:GetUserRank(cc.userId, key, {
        ok = function(rank, scoreVal)
            if req.done then return end
            req.myRank = (type(rank) == "number" and rank > 0) and math.floor(rank) or 0
            req.myCloudScore = math.floor(tonumber(scoreVal) or 0)
            req.gotRank = true
            tryComplete()
        end,
        error = function()
            if req.done then return end
            req.gotRank = true
            tryComplete()
        end,
        timeout = function()
            if req.done then return end
            req.gotRank = true
            tryComplete()
        end,
    })

    cc:GetRankTotal(key, {
        ok = function(total)
            if req.done then return end
            req.total = math.max(0, math.floor(tonumber(total) or 0))
            req.gotTotal = true
            tryComplete()
        end,
        error = function()
            if req.done then return end
            req.gotTotal = true
            tryComplete()
        end,
        timeout = function()
            if req.done then return end
            req.gotTotal = true
            tryComplete()
        end,
    })
    return nil
end

function LeaderboardService.Tick(dt)
    local cdt = math.min(math.max(dt or 0, 0), 0.1)
    elapsedClock_ = elapsedClock_ + cdt
    if activeFetch_ and not activeFetch_.done then
        activeFetch_.elapsed = activeFetch_.elapsed + cdt
        if activeFetch_.elapsed >= WATCHDOG_TIMEOUT_SEC then
            if activeFetch_.finish then
                activeFetch_.finish(false, "网络超时，请点击刷新重试")
            end
        end
    end
end

return LeaderboardService
