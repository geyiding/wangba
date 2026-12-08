-- ============================================================================
-- ShortVideo: 手机「短视频」核心玩法逻辑
--   * 上滑无限刷（播完一轮自动重洗序列），每刷看一条未领过的短视频 +1 精力
--   * 每日通过刷短视频回复精力上限为 10 点（跨天自动刷新额度）
-- ============================================================================
local State = require("core/State")
local ShortVideoData = require("data/ShortVideoData")

local ShortVideo = {}

ShortVideo.DAILY_EN_CAP = 10
ShortVideo.EN_PER_VIDEO = 1

local function buildShuffledOrder(count, rng)
    local arr = {}
    for i = 1, count do arr[i] = i end
    for i = count, 2, -1 do
        local j = rng and rng:Int(1, i) or (((i * 7 + 3) % i) + 1)
        arr[i], arr[j] = arr[j], arr[i]
    end
    return arr
end

function ShortVideo.Ensure(s, rng)
    if not s or not s.p1 then return nil end
    local p1 = s.p1
    local curDay = math.max(1, math.floor(s.day or 1))
    local n = #(ShortVideoData.LIST or {})
    if not p1.shortVideo then
        p1.shortVideo = {
            day = curDay,
            enToday = 0,
            watchedToday = {},
            liked = {},
            order = buildShuffledOrder(n, rng),
            cursor = 1,
            totalWatched = 0,
        }
    end
    local sv = p1.shortVideo
    sv.watchedToday = sv.watchedToday or {}
    sv.liked = sv.liked or {}
    if sv.day ~= curDay then
        sv.day = curDay
        sv.enToday = 0
        sv.watchedToday = {}
    end
    if not sv.order or #sv.order ~= n then
        sv.order = buildShuffledOrder(n, rng)
        sv.cursor = 1
    end
    sv.cursor = math.max(1, math.min(n, math.floor(sv.cursor or 1)))
    sv.enToday = math.max(0, math.floor(sv.enToday or 0))
    sv.totalWatched = math.max(0, math.floor(sv.totalWatched or 0))
    return sv
end

function ShortVideo.GetCount()
    return #(ShortVideoData.LIST or {})
end

function ShortVideo.GetEntryAt(s, offset, rng)
    local list = ShortVideoData.LIST or {}
    local n = #list
    if n == 0 then return nil end
    local sv = ShortVideo.Ensure(s, rng)
    local idx0 = ((sv and sv.cursor or 1) - 1 + (offset or 0)) % n
    if idx0 < 0 then idx0 = idx0 + n end
    local listIdx = (sv and sv.order and sv.order[idx0 + 1]) or (idx0 + 1)
    return list[listIdx] or list[1]
end

function ShortVideo.Advance(s, delta, rng)
    local sv = ShortVideo.Ensure(s, rng)
    local n = ShortVideo.GetCount()
    if not sv or n == 0 then return nil end
    local step = (tonumber(delta) or 1) >= 0 and 1 or -1
    local nxt = (sv.cursor or 1) + step
    if nxt > n then
        sv.order = buildShuffledOrder(n, rng)
        nxt = 1
    elseif nxt < 1 then
        nxt = n
    end
    sv.cursor = nxt
    return ShortVideo.GetEntryAt(s, 0, rng)
end

function ShortVideo.IsWatchedToday(s, videoId)
    local sv = ShortVideo.Ensure(s)
    return sv ~= nil and sv.watchedToday[videoId] == true
end

function ShortVideo.IsLiked(s, videoId)
    local sv = ShortVideo.Ensure(s)
    return sv ~= nil and sv.liked[videoId] == true
end

function ShortVideo.ToggleLike(s, videoId)
    local sv = ShortVideo.Ensure(s)
    if not sv or not videoId then return false end
    local nextLiked = not (sv.liked[videoId] == true)
    sv.liked[videoId] = nextLiked
    State.Bump(s)
    return nextLiked
end

function ShortVideo.GetDailyProgress(s)
    local sv = ShortVideo.Ensure(s)
    if not sv then return 0, ShortVideo.DAILY_EN_CAP end
    return sv.enToday or 0, ShortVideo.DAILY_EN_CAP
end

function ShortVideo.ClaimWatchEnergy(s, videoId)
    local sv = ShortVideo.Ensure(s)
    if not sv or not videoId then return 0, 0, false end
    if sv.watchedToday[videoId] then
        return 0, sv.enToday, true
    end
    sv.watchedToday[videoId] = true
    sv.totalWatched = (sv.totalWatched or 0) + 1
    State.AddDailyStat(s, "shortVideos", 1)
    if (sv.enToday or 0) < ShortVideo.DAILY_EN_CAP then
        local gain = math.min(ShortVideo.EN_PER_VIDEO, ShortVideo.DAILY_EN_CAP - sv.enToday)
        sv.enToday = sv.enToday + gain
        if s.p1 and s.p1.st then
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) + gain)
        end
        State.Bump(s)
        return gain, sv.enToday, false
    end
    State.Bump(s)
    return 0, sv.enToday, false
end

return ShortVideo
