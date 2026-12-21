-- ============================================================================
-- SaveService: 双端存档（prefs.json + 30s 本地原子写 + 120s 云端 BatchSet + 启动比对与防覆盖）
-- ============================================================================
local State = require("core/State")

local SaveService = {}

local PREFS_FILE = "wangba_prefs.json"
local SAVE_FILE  = "wangba_save.json"

local CLOUD_HAS  = "wangba_has_save"
local CLOUD_META = "wangba_save_meta"
local CLOUD_DATA = "wangba_save_data"

local LOCAL_AUTO_INTERVAL = 30.0
local CLOUD_AUTO_INTERVAL = 120.0
local WATCHDOG_SECONDS    = 10.0
local MAX_CLOUD_BYTES     = 900 * 1024

SaveService.prefs = {
    bgmOn = true,
    sfxOn = true,
    vibrateOn = true,
    speedMul = 1,
    seenUpdateNoteId = "",
    ngPlusUnlocked = false,
    ngPlusCount = 0,
    endingsUnlocked = {},
    lbRecords = {
        bestPhase2Day = 0,
        bestGraduatedDay = 0,
        peakValuation = 0,
        bestWeekKey = "",
        bestWeekVal = 0,
    },
}

SaveService.status = {
    localText = "未保存",
    localFail = false,
    cloudText = "未连接",
    cloudFail = false,
    syncingStartup = false,
    needCloudDecision = false,
    cloudUnlocked = false,
    cloudBlocked = false,
    hasLocalSave = false,
    cloudPromptMsg = "",
    lastLocalAt = 0,
    lastCloudAt = 0,
    seq = 0,
}

local localTimer = 0
local cloudTimer = 0
local dirtyLocal_ = false
local dirtyCloud_ = false
local dirtyLocalCooldown_ = 0
local dirtyCloudDelay_ = 0
local watchdogReqId = 0
local watchdogs_ = {}
local onPrefsChangedCb = nil
local onSaveStatusCb = nil

-- 可选注入 FS / Cloud 桩用于单元测试
local fsOverride = nil
local cloudOverride = nil

function SaveService.SetMocks(fsMock, cloudMock)
    fsOverride = fsMock
    cloudOverride = cloudMock
end

function SaveService.SetCallbacks(onPrefs, onStatus)
    onPrefsChangedCb = onPrefs
    onSaveStatusCb = onStatus
end

local function notifyStatus()
    if onSaveStatusCb then onSaveStatusCb(SaveService.status) end
end

local function nowSec()
    if common and common.get_server_time then
        local t = common.get_server_time()
        if type(t) == "number" and t > 0 then return math.floor(t) end
    end
    return os.time()
end

function SaveService.FormatTime(sec)
    if not sec or sec <= 0 then return "未保存" end
    return os.date("!%m-%d %H:%M:%S", sec + 8 * 3600)
end

-- ---------------------------------------------------------------------------
-- 底层安全文件读写（原生 File / fileSystem 或测试注入桩）
-- ---------------------------------------------------------------------------
local function fsAvailable()
    if fsOverride then return true end
    return File ~= nil and fileSystem ~= nil
end

local function readText(path)
    if fsOverride then return fsOverride.read(path) end
    if not fsAvailable() then return nil end
    if not fileSystem:FileExists(path) then return nil end
    local f = File(path, FILE_READ)
    if not f or not f:IsOpen() then return nil end
    local txt = f:ReadString()
    f:Close()
    return txt
end

local function writeText(path, content)
    if fsOverride then return fsOverride.write(path, content) end
    if not fsAvailable() then return false end
    local f = File(path, FILE_WRITE)
    if not f or not f:IsOpen() then return false end
    f:WriteString(content)
    f:Close()
    return true
end

local function atomicWriteJson(path, tbl)
    local okEnc, jsonStr = pcall(cjson.encode, tbl)
    if not okEnc or type(jsonStr) ~= "string" then return false end
    if not fsAvailable() then return false end

    local tmpPath = path .. ".tmp"
    local bakPath = path .. ".bak"

    local oldTxt = readText(path)
    if oldTxt and oldTxt ~= "" then
        writeText(bakPath, oldTxt)
    end

    if writeText(tmpPath, jsonStr) then
        local verifyTxt = readText(tmpPath)
        if verifyTxt and verifyTxt ~= "" then
            local okDec, _ = pcall(cjson.decode, verifyTxt)
            if okDec and writeText(path, jsonStr) then
                if not fsOverride and fileSystem and fileSystem.Delete and fileSystem:FileExists(tmpPath) then
                    pcall(function() fileSystem:Delete(tmpPath) end)
                end
                return true
            end
        end
    end
    return writeText(path, jsonStr)
end

local function readJsonWithBak(path)
    local txt = readText(path)
    if txt and txt ~= "" then
        local ok, data = pcall(cjson.decode, txt)
        if ok and type(data) == "table" then return data end
    end
    local bak = readText(path .. ".bak")
    if bak and bak ~= "" then
        local ok, data = pcall(cjson.decode, bak)
        if ok and type(data) == "table" then return data end
    end
    return nil
end

local function clearFile(path)
    if fsOverride then
        if fsOverride.delete then
            fsOverride.delete(path)
        elseif fsOverride.write then
            fsOverride.write(path, "")
        end
        return true
    end
    if not fsAvailable() then return false end
    if fileSystem.Delete and fileSystem:FileExists(path) then
        pcall(function() fileSystem:Delete(path) end)
    end
    if fileSystem:FileExists(path) then
        writeText(path, "")
    end
    return true
end

-- ---------------------------------------------------------------------------
-- 独立偏好持久化（prefs.json）
-- ---------------------------------------------------------------------------
function SaveService.LoadPrefs()
    local txt = readText(PREFS_FILE)
    if txt and txt ~= "" then
        local ok, data = pcall(cjson.decode, txt)
        if ok and type(data) == "table" then
            for k, v in pairs(data) do
                SaveService.prefs[k] = v
            end
        end
    end
    if type(SaveService.prefs.lbRecords) ~= "table" then
        SaveService.prefs.lbRecords = {}
    end
    local lbr = SaveService.prefs.lbRecords
    lbr.bestPhase2Day = math.max(0, math.floor(tonumber(lbr.bestPhase2Day) or 0))
    lbr.bestGraduatedDay = math.max(0, math.floor(tonumber(lbr.bestGraduatedDay) or 0))
    lbr.peakValuation = math.max(0, math.floor(tonumber(lbr.peakValuation) or 0))
    lbr.bestWeekKey = tostring(lbr.bestWeekKey or "")
    lbr.bestWeekVal = math.max(0, math.floor(tonumber(lbr.bestWeekVal) or 0))
    if onPrefsChangedCb then onPrefsChangedCb(SaveService.prefs) end
    return SaveService.prefs
end

function SaveService.SavePrefs()
    local ok = atomicWriteJson(PREFS_FILE, SaveService.prefs)
    if onPrefsChangedCb then onPrefsChangedCb(SaveService.prefs) end
    return ok
end

-- ---------------------------------------------------------------------------
-- 云服务可用性 & 看门狗
-- ---------------------------------------------------------------------------
local function getCloud()
    if cloudOverride then return cloudOverride end
    return clientCloud
end

function SaveService.IsCloudAvailable()
    local cc = getCloud()
    if not cc then return false end
    local uid = cc.userId or 0
    return uid ~= 0 and uid ~= ""
end

local function startWatchdog(cb)
    watchdogReqId = watchdogReqId + 1
    watchdogs_[watchdogReqId] = { elapsed = 0, cb = cb }
    return watchdogReqId
end

local function clearWatchdog(reqId)
    local w = watchdogs_[reqId]
    if not w then return false end
    watchdogs_[reqId] = nil
    return true
end

function SaveService.Update(dt, gameState, canAutoSave)
    local cdt = math.min(math.max(dt or 0, 0), 0.05)
    local expired = nil
    for id, w in pairs(watchdogs_) do
        w.elapsed = w.elapsed + cdt
        if w.elapsed >= WATCHDOG_SECONDS then
            expired = expired or {}
            expired[#expired + 1] = { id = id, cb = w.cb }
        end
    end
    if expired then
        for _, item in ipairs(expired) do
            watchdogs_[item.id] = nil
            if item.cb then item.cb() end
        end
    end

    if dirtyLocalCooldown_ > 0 then dirtyLocalCooldown_ = math.max(0, dirtyLocalCooldown_ - cdt) end
    if dirtyCloudDelay_ > 0 then dirtyCloudDelay_ = math.max(0, dirtyCloudDelay_ - cdt) end

    if not canAutoSave or not gameState then return end
    if SaveService.status.syncingStartup or SaveService.status.needCloudDecision then return end

    if dirtyLocal_ and dirtyLocalCooldown_ <= 0 then
        dirtyLocal_ = false
        dirtyLocalCooldown_ = 2.0
        SaveService.SaveLocal(gameState)
    end

    if dirtyCloud_ and dirtyCloudDelay_ <= 0 then
        dirtyCloud_ = false
        if SaveService.IsCloudAvailable() and SaveService.status.cloudUnlocked and not SaveService.status.cloudBlocked then
            SaveService.SaveCloud(gameState, false)
        end
    end

    localTimer = localTimer + cdt
    if localTimer >= LOCAL_AUTO_INTERVAL then
        localTimer = 0
        dirtyLocal_ = false
        SaveService.SaveLocal(gameState)
    end

    cloudTimer = cloudTimer + cdt
    if cloudTimer >= CLOUD_AUTO_INTERVAL then
        cloudTimer = 0
        dirtyCloud_ = false
        if SaveService.IsCloudAvailable() and SaveService.status.cloudUnlocked and not SaveService.status.cloudBlocked then
            SaveService.SaveCloud(gameState, false)
        end
    end
end

-- 局间等不可回退的操作立即写本地，云端仍由 MarkDirty 合并上传。
function SaveService.CheckpointLocal(gameState)
    if not gameState then return end
    dirtyLocalCooldown_ = 0
    SaveService.MarkDirty(gameState)
end

function SaveService.MarkDirty(gameState, urgentCloud)
    if not gameState then return end
    dirtyLocal_ = true
    if urgentCloud or dirtyLocalCooldown_ <= 0 then
        dirtyLocalCooldown_ = 2.0
        dirtyLocal_ = not SaveService.SaveLocal(gameState)
    end
    dirtyCloud_ = true
    if urgentCloud then
        dirtyCloudDelay_ = 0
        if SaveService.IsCloudAvailable() and SaveService.status.cloudUnlocked and not SaveService.status.cloudBlocked then
            dirtyCloud_ = false
            SaveService.SaveCloud(gameState, false)
        end
    elseif dirtyCloudDelay_ <= 0 then
        dirtyCloudDelay_ = 5.0
    end
end

function SaveService.ResetTimers()
    localTimer = 0
    cloudTimer = 0
    dirtyLocal_ = false
    dirtyCloud_ = false
    dirtyLocalCooldown_ = 0
    dirtyCloudDelay_ = 0
end

-- ---------------------------------------------------------------------------
-- 本地主存档读写
-- ---------------------------------------------------------------------------
function SaveService.PeekLocal()
    local raw = readJsonWithBak(SAVE_FILE)
    if not raw then
        SaveService.status.hasLocalSave = false
        return nil
    end
    local migrated = State.Deserialize(raw)
    if migrated then
        SaveService.status.hasLocalSave = true
        SaveService.status.lastLocalAt = migrated.savedAt or 0
        if migrated.savedAt and migrated.savedAt > 0 then
            SaveService.status.localText = SaveService.FormatTime(migrated.savedAt)
        end
        SaveService.status.seq = math.max(SaveService.status.seq, migrated.saveSeq or 0)
    end
    return migrated
end

function SaveService.PeekLocalSummary()
    local loaded = SaveService.PeekLocal()
    if not loaded then return nil end
    return {
        day = loaded.day or 1,
        cash = loaded.cash or 0,
        companyCash = State.GetCompanyCash(loaded),
        cardBalance = (loaded.p1 and loaded.p1.cardBalance) or 0,
        phase = loaded.phase or 1,
        originId = loaded.originId or "street",
    }
end

function SaveService.SaveLocal(gameState, opts)
    opts = opts or {}
    if not gameState then return false end
    if not opts.keepTimestamp then
        gameState.savedAt = nowSec()
        gameState.lastSavedAt = gameState.savedAt
        SaveService.status.seq = SaveService.status.seq + 1
        gameState.saveSeq = SaveService.status.seq
    end
    if not gameState.lastSavedAt or gameState.lastSavedAt <= 0 then
        gameState.lastSavedAt = (gameState.savedAt and gameState.savedAt > 0) and gameState.savedAt or nowSec()
    end
    local payload = State.Serialize(gameState)
    local ok = atomicWriteJson(SAVE_FILE, payload)
    if ok then
        SaveService.status.localFail = false
        SaveService.status.hasLocalSave = true
        SaveService.status.lastLocalAt = gameState.savedAt
        SaveService.status.localText = SaveService.FormatTime(gameState.savedAt)
        localTimer = 0
    else
        SaveService.status.localFail = true
        SaveService.status.localText = "保存失败"
    end
    notifyStatus()
    return ok
end

-- ---------------------------------------------------------------------------
-- 领先对比: savedAt -> saveSeq -> progress
-- ---------------------------------------------------------------------------
local function makeMeta(gameState)
    return {
        savedAt = gameState.savedAt or 0,
        saveSeq = gameState.saveSeq or 0,
        progress = State.ProgressScore(gameState),
        version = State.VERSION,
        day = gameState.day or 1,
        phase = gameState.phase or 1,
        chapter = gameState.chapter or 0,
    }
end

function SaveService.CompareRecords(a, b)
    if not a and not b then return 0 end
    if a and not b then return 1 end
    if not a and b then return -1 end
    local ta, tb = a.savedAt or 0, b.savedAt or 0
    if ta ~= tb then return (ta > tb) and 1 or -1 end
    local sa, sb = a.saveSeq or 0, b.saveSeq or 0
    if sa ~= sb then return (sa > sb) and 1 or -1 end
    local pa, pb = a.progress or 0, b.progress or 0
    if pa ~= pb then return (pa > pb) and 1 or -1 end
    return 0
end

-- ---------------------------------------------------------------------------
-- 云端写入
-- ---------------------------------------------------------------------------
function SaveService.SaveCloud(gameState, isManual, cb)
    if not gameState then
        if cb then cb(false, "无存档数据") end
        return
    end
    if not SaveService.IsCloudAvailable() then
        SaveService.status.cloudFail = not isManual and SaveService.status.cloudFail or false
        SaveService.status.cloudText = "未连接云端"
        notifyStatus()
        if cb then cb(false, "未连接云端") end
        return
    end
    if SaveService.status.cloudBlocked and not isManual then
        if cb then cb(false, "云同步已锁定") end
        return
    end

    if isManual then
        SaveService.status.cloudText = "正在保存…"
        SaveService.status.cloudFail = false
        notifyStatus()
    end

    if not gameState.lastSavedAt or gameState.lastSavedAt <= 0 then
        gameState.lastSavedAt = (gameState.savedAt and gameState.savedAt > 0) and gameState.savedAt or nowSec()
    end
    local payload = State.Serialize(gameState)
    local okJson, jsonStr = pcall(cjson.encode, payload)
    if not okJson or #jsonStr > MAX_CLOUD_BYTES then
        SaveService.status.cloudFail = true
        SaveService.status.cloudText = "保存失败"
        notifyStatus()
        if cb then cb(false, "存档过大") end
        return
    end

    local meta = makeMeta(gameState)
    local cc = getCloud()
    local finished = false
    local reqId = startWatchdog(function()
        if finished then return end
        finished = true
        SaveService.status.cloudFail = true
        SaveService.status.cloudText = "保存失败"
        notifyStatus()
        if cb then cb(false, "超时") end
    end)

    cc:BatchSet()
        :SetInt(CLOUD_HAS, 1)
        :Set(CLOUD_META, meta)
        :Set(CLOUD_DATA, { savedAt = meta.savedAt, saveSeq = meta.saveSeq, json = jsonStr })
        :Save("网吧搬砖模拟器存档", {
            ok = function()
                clearWatchdog(reqId)
                if finished then return end
                finished = true
                SaveService.status.cloudFail = false
                SaveService.status.cloudUnlocked = true
                SaveService.status.cloudBlocked = false
                SaveService.status.lastCloudAt = meta.savedAt
                SaveService.status.cloudText = SaveService.FormatTime(meta.savedAt)
                cloudTimer = 0
                notifyStatus()
                if cb then cb(true) end
            end,
            error = function(code, reason)
                clearWatchdog(reqId)
                if finished then return end
                finished = true
                SaveService.status.cloudFail = true
                SaveService.status.cloudText = "保存失败"
                notifyStatus()
                if cb then cb(false, tostring(reason or code)) end
            end,
            timeout = function()
                clearWatchdog(reqId)
                if finished then return end
                finished = true
                SaveService.status.cloudFail = true
                SaveService.status.cloudText = "保存失败"
                notifyStatus()
                if cb then cb(false, "超时") end
            end,
        })
end

function SaveService.ManualSave(gameState, cb)
    local lok = SaveService.SaveLocal(gameState)
    if not SaveService.IsCloudAvailable() then
        SaveService.status.cloudText = "未连接云端"
        notifyStatus()
        if cb then cb(lok, false) end
        return
    end
    SaveService.SaveCloud(gameState, true, function(cok)
        if cb then cb(lok, cok) end
    end)
end

-- ---------------------------------------------------------------------------
-- 启动双端对齐 + 换设备云读取失败防覆盖
-- ---------------------------------------------------------------------------
local function decodeCloudRec(rec)
    if type(rec) ~= "table" then return nil end
    if type(rec.json) == "string" and rec.json ~= "" then
        local ok, tbl = pcall(cjson.decode, rec.json)
        if ok and type(tbl) == "table" then
            return State.Deserialize(tbl)
        end
    end
    if type(rec.payload) == "table" then
        return State.Deserialize(rec.payload)
    end
    return nil
end

function SaveService.StartupSync(onResult)
    local localSave = SaveService.PeekLocal()
    SaveService.status.needCloudDecision = false
    SaveService.status.cloudPromptMsg = ""

    local persistOk = (fileSystem and fileSystem.HasPersistentFS and fileSystem:HasPersistentFS())
    print(string.format("[SaveService] StartupSync: hasLocal=%s, persistentFS=%s, cloud=%s",
        tostring(localSave ~= nil), tostring(persistOk), tostring(SaveService.IsCloudAvailable())))

    if not SaveService.IsCloudAvailable() then
        SaveService.status.syncingStartup = false
        SaveService.status.cloudUnlocked = false
        SaveService.status.cloudText = "未连接云端"
        notifyStatus()
        if onResult then onResult({ ok = true, source = localSave and "local" or "none", state = localSave }) end
        return
    end

    SaveService.status.syncingStartup = true
    SaveService.status.cloudText = "同步中…"
    notifyStatus()

    local cc = getCloud()
    local done = false
    local function finish(res)
        if done then return end
        done = true
        SaveService.status.syncingStartup = false
        notifyStatus()
        if onResult then onResult(res) end
    end

    local function failSync(reason)
        if localSave then
            SaveService.status.cloudFail = true
            SaveService.status.cloudBlocked = true
            SaveService.status.cloudUnlocked = false
            SaveService.status.cloudText = "读取失败"
            finish({ ok = true, source = "local", state = localSave, cloudError = reason })
        else
            SaveService.status.cloudFail = true
            SaveService.status.cloudBlocked = true
            SaveService.status.cloudUnlocked = false
            SaveService.status.needCloudDecision = true
            SaveService.status.cloudText = "读取失败"
            SaveService.status.cloudPromptMsg = "云端读取超时，请重试以免覆盖旧档"
            finish({ ok = false, needDecision = true, reason = reason })
        end
    end

    local req1 = startWatchdog(function() failSync("timeout") end)
    cc:BatchGet():Key(CLOUD_HAS):Key(CLOUD_META):Fetch({
        ok = function(values, iscores)
            clearWatchdog(req1)
            if done then return end
            local hasInt = iscores and iscores[CLOUD_HAS] or 0
            local cloudMeta = values and values[CLOUD_META] or nil
            local metaValid = type(cloudMeta) == "table" and ((tonumber(cloudMeta.savedAt) or 0) > 0 or (tonumber(cloudMeta.saveSeq) or 0) > 0)
            local hasCloud = (hasInt == 1) or metaValid

            if not hasCloud then
                SaveService.status.cloudUnlocked = true
                SaveService.status.cloudBlocked = false
                SaveService.status.cloudFail = false
                SaveService.status.cloudText = localSave and "待上传" or "暂无云档"
                finish({ ok = true, source = localSave and "local" or "none", state = localSave })
                return
            end

            local localMeta = localSave and makeMeta(localSave) or nil
            if localSave and SaveService.CompareRecords(localMeta, cloudMeta) >= 0 then
                SaveService.status.cloudUnlocked = true
                SaveService.status.cloudBlocked = false
                SaveService.status.cloudFail = false
                SaveService.status.lastCloudAt = cloudMeta and cloudMeta.savedAt or 0
                SaveService.status.cloudText = SaveService.FormatTime(SaveService.status.lastCloudAt)
                finish({ ok = true, source = "local", state = localSave })
                return
            end

            -- 云端领先或本地无档：拉取完整存档体
            local req2 = startWatchdog(function() failSync("data_timeout") end)
            cc:BatchGet():Key(CLOUD_DATA):Fetch({
                ok = function(vals2)
                    clearWatchdog(req2)
                    if done then return end
                    local rec = vals2 and vals2[CLOUD_DATA]
                    local cloudState = decodeCloudRec(rec)
                    if not cloudState then
                        failSync("corrupt_cloud")
                        return
                    end
                    cloudState.savedAt = (rec.savedAt and rec.savedAt > 0) and rec.savedAt or (cloudState.savedAt or 0)
                    cloudState.saveSeq = math.max(cloudState.saveSeq or 0, rec.saveSeq or 0)
                    SaveService.status.seq = math.max(SaveService.status.seq, cloudState.saveSeq)
                    -- 关键铁律：云端回写本地保留原时间戳
                    SaveService.SaveLocal(cloudState, { keepTimestamp = true })
                    SaveService.status.cloudUnlocked = true
                    SaveService.status.cloudBlocked = false
                    SaveService.status.cloudFail = false
                    SaveService.status.lastCloudAt = cloudState.savedAt
                    SaveService.status.cloudText = SaveService.FormatTime(cloudState.savedAt)
                    finish({ ok = true, source = "cloud", state = cloudState })
                end,
                error = function(_, reason) clearWatchdog(req2); failSync(reason or "error") end,
                timeout = function() clearWatchdog(req2); failSync("timeout") end,
            })
        end,
        error = function(_, reason) clearWatchdog(req1); failSync(reason or "error") end,
        timeout = function() clearWatchdog(req1); failSync("timeout") end,
    })
end

function SaveService.ConfirmForceNewGame()
    SaveService.status.needCloudDecision = false
    SaveService.status.cloudBlocked = false
    SaveService.status.cloudUnlocked = true
    notifyStatus()
end

-- 彻底清空本地与云端主存档（保留独立音效/公告已读偏好 prefs.json）
function SaveService.ResetAllSaves(onDone)
    clearFile(SAVE_FILE)
    clearFile(SAVE_FILE .. ".bak")
    clearFile(SAVE_FILE .. ".tmp")
    SaveService.ResetTimers()

    SaveService.status.hasLocalSave = false
    SaveService.status.localFail = false
    SaveService.status.localText = "未保存"
    SaveService.status.lastLocalAt = 0
    SaveService.status.seq = 0
    SaveService.status.needCloudDecision = false
    SaveService.status.cloudBlocked = false
    SaveService.status.cloudUnlocked = true

    if not SaveService.IsCloudAvailable() then
        SaveService.status.cloudFail = false
        SaveService.status.cloudText = "未连接"
        notifyStatus()
        if onDone then onDone(true) end
        return
    end

    SaveService.status.cloudFail = false
    SaveService.status.cloudText = "暂无云档"
    SaveService.status.lastCloudAt = 0
    notifyStatus()

    local cc = getCloud()
    local finished = false
    local req = startWatchdog(function()
        if finished then return end
        finished = true
        if onDone then onDone(false, "超时") end
    end)
    cc:BatchSet()
        :SetInt(CLOUD_HAS, 0)
        :Set(CLOUD_META, {})
        :Set(CLOUD_DATA, {})
        :Save("清空网吧搬砖模拟器存档", {
            ok = function()
                clearWatchdog(req)
                if finished then return end
                finished = true
                SaveService.status.cloudText = "暂无云档"
                SaveService.status.lastCloudAt = 0
                notifyStatus()
                if onDone then onDone(true) end
            end,
            error = function(_, reason)
                clearWatchdog(req)
                if finished then return end
                finished = true
                if onDone then onDone(false, tostring(reason or "error")) end
            end,
            timeout = function()
                clearWatchdog(req)
                if finished then return end
                finished = true
                if onDone then onDone(false, "timeout") end
            end,
        })
end

function SaveService.FetchCloudForSettings(onDone)
    if not SaveService.IsCloudAvailable() then
        if onDone then onDone(false, nil, "未连接云端") end
        return
    end
    local cc = getCloud()
    local finished = false
    local req = startWatchdog(function()
        if finished then return end
        finished = true
        if onDone then onDone(false, nil, "读取超时") end
    end)
    cc:BatchGet():Key(CLOUD_META):Key(CLOUD_DATA):Fetch({
        ok = function(values)
            clearWatchdog(req)
            if finished then return end
            finished = true
            local rec = values and values[CLOUD_DATA]
            local cloudState = decodeCloudRec(rec)
            if not cloudState then
                if onDone then onDone(false, nil, "云端暂无可用存档") end
                return
            end
            cloudState.savedAt = (rec.savedAt and rec.savedAt > 0) and rec.savedAt or (cloudState.savedAt or 0)
            cloudState.saveSeq = math.max(cloudState.saveSeq or 0, rec.saveSeq or 0)
            SaveService.status.lastCloudAt = cloudState.savedAt
            SaveService.status.cloudText = SaveService.FormatTime(cloudState.savedAt)
            SaveService.status.cloudFail = false
            notifyStatus()
            if onDone then onDone(true, cloudState) end
        end,
        error = function(_, reason)
            clearWatchdog(req)
            if finished then return end
            finished = true
            SaveService.status.cloudFail = true
            SaveService.status.cloudText = "读取失败"
            notifyStatus()
            if onDone then onDone(false, nil, tostring(reason or "读取失败")) end
        end,
        timeout = function()
            clearWatchdog(req)
            if finished then return end
            finished = true
            SaveService.status.cloudFail = true
            SaveService.status.cloudText = "读取失败"
            notifyStatus()
            if onDone then onDone(false, nil, "读取超时") end
        end,
    })
end

function SaveService.SaveNow(gameState)
    if not gameState then return end
    dirtyLocal_ = false
    dirtyLocalCooldown_ = 2.0
    SaveService.SaveLocal(gameState)
    if dirtyCloud_ and SaveService.IsCloudAvailable() then
        dirtyCloud_ = false
        dirtyCloudDelay_ = 5.0
        SaveService.SaveCloud(gameState, false)
    end
end

return SaveService
