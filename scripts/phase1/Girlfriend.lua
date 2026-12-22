-- ============================================================================
-- 莉莉的聊天、手绘本和约会。连载消息不倒计时，读档后从上次选择接着聊。
--   * 分手状态：无惩罚，心情数值定格不再波动/加成，随时可消耗更高精力复合
-- ============================================================================
local State = require("core/State")
local Needs = require("phase1/Needs")
local QQBus = require("phase1/QQBus")
local Audio = require("core/AudioService")
local Data = require("config/GirlfriendData")

local Save = require("core/SaveService")
local Book = require("phase1/LilyBook")
local Girlfriend = { Book=Book }

local MAX_LOGS = 18
local CG_CYCLE = { "shopping", "dinner", "tease" }

local function trimLogs(gf)
    gf.logs = gf.logs or {}
    while #gf.logs > MAX_LOGS do
        table.remove(gf.logs, 1)
    end
end

local function pushLog(gf, entry)
    gf.logs = gf.logs or {}
    gf.logs[#gf.logs + 1] = entry
    trimLogs(gf)
end

local function unlockAlbum(gf, id)
    if not gf or not id then return end
    gf.album = gf.album or {}
    for _, v in ipairs(gf.album) do
        if v == id then return end
    end
    gf.album[#gf.album + 1] = id
end

local function triggerBreakup(s, gf)
    gf.trust = 0
    gf.brokenUp = true
    gf.frozenMood = math.floor(math.max(0, math.min(100, (s.p1 and s.p1.st and s.p1.st.mo) or 50)) + 0.5)
    if s.p1 and s.p1.st then
        s.p1.st.mo = gf.frozenMood
    end
    gf.repair = 0
    gf.activeReq = nil
    gf.unread = true
    pushLog(gf, { from = "npc", text = "总见不到你人，我们都冷静下吧" })
    pushLog(gf, { from = "npc", sticker = Data.STICKERS.sad })
    pushLog(gf, { from = "sys", text = "已和莉莉分手 · 心情数值已定格" })
    Audio.Play("wb_alert")
    State.Toast("和莉莉分手了，心情已定格")
    State.AddLog(s, "和莉莉分手了，专心回到单纯搬砖节奏")
end

function Girlfriend.Ensure(s)
    if not s or not s.p1 then return nil end
    local p1 = s.p1
    if type(p1.girlfriend) ~= "table" then
        p1.girlfriend = {
            trust = Data.INIT_TRUST,
            brokenUp = false,
            frozenMood = nil,
            repair = 0,
            day = s.day or 1,
            todayDone = 0,
            todaySpawned = 0,
            todayReconcile = 0,
            todayChat = 0,
            firedSlots = {},
            activeReq = nil,
            unread = false,
            logs = {},
            album = { "selfie_01" },
            totalDone = 0,
            reqCursor = 0,
        }
    end
    local gf = p1.girlfriend
    gf.trust = math.max(0, math.min(100, tonumber(gf.trust) or Data.INIT_TRUST))
    gf.brokenUp = (gf.brokenUp == true)
    if gf.brokenUp then
        gf.frozenMood = math.floor(math.max(0, math.min(100, tonumber(gf.frozenMood) or (p1.st and p1.st.mo) or 50)) + 0.5)
    else
        gf.frozenMood = nil
    end
    gf.repair = math.max(0, math.min(Data.RECONCILE_TARGET, math.floor(tonumber(gf.repair) or 0)))
    gf.day = math.max(1, math.floor(tonumber(gf.day) or (s.day or 1)))
    gf.todayDone = math.max(0, math.floor(tonumber(gf.todayDone) or 0))
    gf.todaySpawned = math.max(0, math.floor(tonumber(gf.todaySpawned) or 0))
    gf.todayReconcile = math.max(0, math.floor(tonumber(gf.todayReconcile) or 0))
    gf.todayChat = math.max(0, math.floor(tonumber(gf.todayChat) or 0))
    gf.firedSlots = gf.firedSlots or {}
    gf.logs = gf.logs or {}
    gf.album = gf.album or { "selfie_01" }
    gf.totalDone = math.max(0, math.floor(tonumber(gf.totalDone) or 0))
    gf.reqCursor = math.max(0, math.floor(tonumber(gf.reqCursor) or 0))
    Book.Ensure(gf)
    trimLogs(gf)
    return gf
end

function Girlfriend.IsMoodFrozen(s)
    return Needs.IsMoodFrozen(s)
end

function Girlfriend.GetMoodBonusMul(s)
    return Needs.GetMoodBonusMul(s)
end

function Girlfriend.GetBonusPct(s)
    local mul = Needs.GetMoodBonusMul(s)
    return math.max(0, math.floor((mul - 1.0) * 100 + 0.5))
end

function Girlfriend.HasUnread(s)
    local gf = s and s.p1 and s.p1.girlfriend
    if not gf then return false end
    return gf.unread == true or gf.activeReq ~= nil
end

function Girlfriend.MarkRead(s)
    local gf = Girlfriend.Ensure(s)
    if gf then gf.unread = false end
end

function Girlfriend.FindRequest(reqId)
    for _, req in ipairs(Data.REQUESTS) do
        if req.id == reqId then return req end
    end
    return nil
end

local function spawnNextRequest(s, gf, slotKey, rng)
    local byPlayer=slotKey=="date"
    local curDay = math.max(1, math.floor(s.day or 1))
    local curAbsMin = (curDay - 1) * 1440 + (s.minute or 0)
    local m = (s.minute or 0) % 1440
    local isNight = (m >= 19 * 60 or m < 5 * 60)
    local trust = gf.trust or 0

    local pool = {}
    for _, r in ipairs(Data.REQUESTS) do
        local okTrust = trust >= (r.minTrust or 0)
        local okTime = (not r.nightOnly) or isNight
        local suitable=(r.id~="req_home_dinner" or s.p1.hasHome)
            and (r.id~="req_morning_park" or m<12*60)
            and (r.id~="req_midnight_soup" or isNight)
        if okTrust and okTime and suitable and r.id~=gf.lastDate then
            pool[#pool + 1] = r
        end
    end
    if #pool == 0 then
        pool[1] = Data.REQUESTS[1]
    end

    local n = #pool
    gf.reqCursor = ((gf.reqCursor or 0) % n) + 1
    local offset = (rng and rng.Next) and math.floor(rng:Next() * 2) or 0
    local idx = ((gf.reqCursor - 1 + offset) % n) + 1
    local req = pool[idx] or pool[1]
    gf.lastDate=req.id
    gf.firedSlots[tostring(slotKey)] = true
    gf.todaySpawned = (gf.todaySpawned or 0) + 1
    gf.activeReq = {
        id = req.id, short = req.short, byPlayer=byPlayer,
        enCost = req.enCost, enGain = req.enGain or 0,
        trustGain = req.trustGain, trustLoss = req.trustLoss, moodGain = req.moodGain,
        expireAbsMin = curAbsMin + Data.EXPIRE_MINUTES,
    }
    gf.unread = not byPlayer
    if byPlayer then pushLog(gf,{from="me",text="今天想见你。咱俩去哪儿？"}) end
    pushLog(gf, { from = "npc", text = req.ask })
    local sf = req.selfieId and Data.SELFIES[req.selfieId] or nil
    if sf and not Girlfriend.HasAlbumItem(s,sf.id) then
        pushLog(gf, { from = "npc", img = sf.img, cap = sf.cap })
        unlockAlbum(gf, sf.id)
    end
    if not byPlayer then State.runtime.pendingLilyNotice = {title="莉莉约你见面",sub=req.short} end
    State.Bump(s)
    return req
end

function Girlfriend.OnNewDay(s, rng)
    local gf = Girlfriend.Ensure(s)
    if not gf then return end
    gf.day = math.max(1, math.floor(s.day or 1))
    gf.todayDone = 0
    gf.todaySpawned = 0
    if gf.activeReq and gf.activeReq.byPlayer then gf.activeReq=nil end
    gf.todayReconcile = 0
    gf.todayChat = 0
    gf.firedSlots = {}
end

function Girlfriend.BeginStory(s,notify)
    if not s or s.phase~=1 then return false end
    local gf=Girlfriend.Ensure(s)
    if not gf then return false end
    if gf.day~=s.day then Girlfriend.OnNewDay(s) end
    local page,lines=Book.Start(s,gf)
    if not page then return false end
    for _,line in ipairs(lines) do pushLog(gf,line) end
    if page.photo then unlockAlbum(gf,page.photo) end
    gf.unread=notify==true
    if notify then
        State.runtime.pendingLilyNotice={title=page.title,sub=gf.sketchbook.current.opening}
    end
    State.Bump(s)
    Save.MarkDirty(s)
    return true
end

function Girlfriend.ReplyStory(s,pageNo,turn,choice)
    local gf=Girlfriend.Ensure(s)
    if not gf then return false end
    if gf.day~=s.day then Girlfriend.OnNewDay(s) end
    local reply=Book.Reply(s,gf,pageNo,turn,choice)
    if not reply then return false end
    gf.unread=false
    State.runtime.pendingLilyNotice=nil
    pushLog(gf,{from="me",text=reply.mine})
    pushLog(gf,{from="npc",text=reply.answer})
    if reply.finished then
        local oldTrust,oldMood=gf.trust,s.p1.st.mo
        gf.trust=State.Clamp(oldTrust+3)
        s.p1.st.mo=State.Clamp(oldMood+8)
        gf.todayDone=gf.todayDone+1
        gf.totalDone=gf.totalDone+1
        QQBus.RecordPlayerContact(s,"gf:lily")
        State.AddDailyStat(s,"lilyDone",1)
        State.AddLog(s,"和莉莉画完了《"..reply.title.."》")
        local notice="这一页已存入手绘本"
        if pageNo==Book.count then
            notice="《"..Book.Title(gf).."》画完了"
        else
            local trustGain=math.floor(gf.trust-oldTrust)
            local moodGain=math.floor(s.p1.st.mo-oldMood)
            if trustGain>0 then notice=notice.." · 好感+"..trustGain end
            if moodGain>0 then notice=notice.." · 心情+"..moodGain end
        end
        State.Toast(notice)
    end
    State.Bump(s)
    Save.MarkDirty(s)
    Audio.Play(reply.retry and "wb_alert" or "wb_click")
    return true,reply
end

function Girlfriend.TickMinute(s, rng)
    if not s or s.phase ~= 1 or not s.p1 then return end
    if (s.tutorialStep or 0) > 0 or not s.p1.hasEverBooted then return end
    local gf = Girlfriend.Ensure(s)
    if not gf then return end

    if (gf.day or 1) ~= (s.day or 1) then
        Girlfriend.OnNewDay(s, rng)
    end

    local curAbsMin = (math.max(1, s.day or 1) - 1) * 1440 + (s.minute or 0)
    if gf.activeReq and s.p1.sleeping and (not gf.brokenUp) and (s.p1.sleepKind == "lily" or s.p1.sleepKind == "home") then
        gf.activeReq.expireAbsMin = (gf.activeReq.expireAbsMin or curAbsMin) + 1
    end
    if gf.activeReq and curAbsMin >= (gf.activeReq.expireAbsMin or 0) then
        Girlfriend.RespondRequest(s, false, rng, true)
        return
    end

    if gf.brokenUp or gf.activeReq or s.p1.sleeping or gf.sketchbook.current then return end
    local m = (s.minute or 0) % 1440
    local startAt=s.day==1 and 19*60 or 10*60+30
    if m<startAt then return end
    -- 一页没有读完就一直等，不催、不补发，也不在换日时扣好感。
    if Book.Available(s,gf) then
        Girlfriend.BeginStory(s,true)
    elseif #gf.sketchbook.pages>=Book.count and m>=18*60 and gf.todaySpawned==0
        and s.day>gf.sketchbook.lastDay and (s.day-gf.sketchbook.lastDay)%4==0 then
        spawnNextRequest(s,gf,"evening",rng)
    end
end

function Girlfriend.RespondRequest(s, accept, rng, isTimeout)
    local gf = Girlfriend.Ensure(s)
    if not gf or not gf.activeReq then return false end
    local reqState = gf.activeReq
    if not accept and reqState.byPlayer then
        gf.activeReq=nil
        gf.unread=false
        if not isTimeout then pushLog(gf,{from="me",text="今天先不出门啦，改天再约。"}) end
        State.Bump(s)
        Save.MarkDirty(s)
        return true,{accepted=false}
    end
    local req = Girlfriend.FindRequest(reqState.id) or Data.REQUESTS[1]

    if accept then
        local isSleepInv = (req and req.isSleepInvite == true)
        if isSleepInv then
            if s.p1 and s.p1.sleeping then
                Audio.Play("wb_alert")
                State.Toast("已经在休息了")
                return false
            end
            if s.p1 and s.p1.nightShift and s.p1.nightShift.active then
                Audio.Play("wb_alert")
                State.Toast("正在顶班值守，下班后再陪她休息")
                return false
            end
            if s.p1 and (s.p1.strongDaysLeft or 0) > 0 then
                Audio.Play("wb_alert")
                State.Toast("正在强哥工作室打工，期满后再陪她休息")
                return false
            end
            local tGain = reqState.trustGain or (req and req.trustGain) or 3
            local mGain = reqState.moodGain or (req and req.moodGain) or 4
            gf.trust = math.max(0, math.min(100, (gf.trust or 50) + tGain))
            if not gf.brokenUp and s.p1 and s.p1.st then
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + mGain)
            end
            gf.todayDone = (gf.todayDone or 0) + 1
            gf.totalDone = (gf.totalDone or 0) + 1
            gf.activeReq = nil
            gf.unread = false
            pushLog(gf, { from = "me", text = req.acceptMe or "这就收工回来陪你安心休息" })
            pushLog(gf, { from = "npc", text = req.replyHappy or "终于肯歇了，有你陪着最安心" })
            pushLog(gf, { from = "npc", sticker = Data.STICKERS.love })
            unlockAlbum(gf, "sleep")
            if QQBus and QQBus.RecordPlayerContact then
                QQBus.RecordPlayerContact(s, "gf:lily")
            end
            State.AddDailyStat(s, "lilyDone", 1)
            State.AddLog(s, "应莉莉之约收工回去休息")
            State.Bump(s)
            local sleepOpt = (s.p1 and s.p1.hasHome) and "home" or "lily"
            return true, {
                accepted = true,
                triggerSleep = sleepOpt,
                cg = nil,
                trustGain = tGain,
                moodGain = mGain,
            }
        end

        local enCost = (req and req.enCost ~= nil) and req.enCost or (reqState.enCost or 6)
        local enGain = (req and req.enGain ~= nil) and req.enGain or (reqState.enGain or 0)
        local curEn = (s.p1 and s.p1.st and s.p1.st.en) or 0
        if enCost > 0 and curEn < enCost then
            Audio.Play("wb_alert")
            State.Toast(string.format("精力不足%d点，先休息", enCost))
            return false
        end
        if s.p1 and s.p1.st then
            if enCost > 0 then
                s.p1.st.en = State.Clamp(curEn - enCost)
            elseif enGain > 0 then
                s.p1.st.en = State.Clamp(curEn + enGain)
            end
        end
        gf.trust = math.max(0, math.min(100, (gf.trust or 50) + (reqState.trustGain or req.trustGain or 5)))
        if not gf.brokenUp and s.p1.st then
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + (reqState.moodGain or req.moodGain or 15))
        end
        gf.todayDone = (gf.todayDone or 0) + 1
        gf.totalDone = (gf.totalDone or 0) + 1
        gf.activeReq = nil
        gf.unread = false

        pushLog(gf, { from = "me", text = req.acceptMe or "马上过来陪你" })
        pushLog(gf, { from = "npc", text = req.replyHappy or "有你在超开心！" })
        local goodSticker = (gf.todayDone % 2 == 1) and Data.STICKERS.love or Data.STICKERS.happy
        pushLog(gf, { from = "npc", sticker = goodSticker })

        local cgObj = nil
        if (gf.totalDone == 1 or gf.totalDone % 2 == 0) and req.cgId and Data.CGS[req.cgId] then
            cgObj = Data.CGS[req.cgId]
            unlockAlbum(gf, cgObj.id)
            pushLog(gf, { from = "npc", img = cgObj.img, cap = cgObj.cap, isCg = true })
        elseif gf.totalDone % 2 == 1 then
            local cycleKey = CG_CYCLE[((gf.totalDone - 1) % #CG_CYCLE) + 1]
            if not Girlfriend.HasAlbumItem(s, cycleKey) and Data.CGS[cycleKey] then
                cgObj = Data.CGS[cycleKey]
                unlockAlbum(gf, cgObj.id)
            end
        end

        if QQBus and QQBus.RecordPlayerContact then
            QQBus.RecordPlayerContact(s, "gf:lily")
        end
        State.AddDailyStat(s, "lilyDone", 1)
        Audio.Play("wb_cash")
        if enGain > 0 then
            State.Toast(string.format("回%d精 · 好感+%d · 搬砖+%d%%", enGain, reqState.trustGain or 5, Girlfriend.GetBonusPct(s)))
            State.AddLog(s, string.format("陪莉莉「%s」（+%d精）", req.short, enGain))
        elseif enCost <= 0 then
            State.Toast(string.format("好感+%d · 搬砖加成+%d%%", reqState.trustGain or 5, Girlfriend.GetBonusPct(s)))
            State.AddLog(s, string.format("陪莉莉「%s」（免精）", req.short))
        else
            State.Toast(string.format("好感+%d · 搬砖加成+%d%%", reqState.trustGain or 5, Girlfriend.GetBonusPct(s)))
            State.AddLog(s, string.format("陪莉莉「%s」（-%d精）", req.short, enCost))
        end
        State.Bump(s)
        return true, {
            accepted = true,
            cg = cgObj,
            trustGain = reqState.trustGain or req.trustGain or 5,
            moodGain = reqState.moodGain or req.moodGain or 15,
        }
    end

    -- 拒绝或超时：0 耗精、好感下降、发委屈/鼓腮表情包；归零触发体面分手（无惩罚）
    gf.activeReq = nil
    gf.unread = isTimeout == true
    local loss = reqState.trustLoss or req.trustLoss or 8
    gf.trust = math.max(0, (gf.trust or 50) - loss)
    if not gf.brokenUp and s.p1.st then
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 4)
    end
    pushLog(gf, { from = "me", text = isTimeout and "刚刚太忙没顾上看手机" or "先忙这单，晚点赔你" })
    pushLog(gf, { from = "npc", text = req.replySad or "哼，总让我一个人等…" })
    local sadKey = req.sadSticker or "pout"
    pushLog(gf, { from = "npc", sticker = Data.STICKERS[sadKey] or Data.STICKERS.pout })

    if gf.trust <= 0 then
        triggerBreakup(s, gf)
        State.Bump(s)
        return true, { accepted = false, brokeUp = true }
    end

    Audio.Play("wb_click")
    if not isTimeout then
        State.Toast("莉莉有点委屈 · 好感-" .. loss)
    end
    State.Bump(s)
    return true, { accepted = false, brokeUp = false }
end

-- 玩家主动约见保留原有消耗、休息与相册奖励，取消不扣好感。
function Girlfriend.Invite(s,rng)
    if not s or s.phase~=1 or s.p1.sleeping then return false end
    local gf=Girlfriend.Ensure(s)
    if not gf or gf.brokenUp then return false end
    if gf.day~=s.day then Girlfriend.OnNewDay(s) end
    if gf.activeReq or gf.sketchbook.current or Book.Available(s,gf) then return false end
    if gf.todayDone>=Data.DAILY_COMPANIONSHIP or gf.todaySpawned>=Data.DAILY_COMPANIONSHIP then return false end
    spawnNextRequest(s,gf,"date",rng)
    Save.MarkDirty(s)
    return true
end

function Girlfriend.DoReconcile(s, actionId, rng)
    local gf = Girlfriend.Ensure(s)
    if not gf or not gf.brokenUp then return false end
    if (gf.todayReconcile or 0) >= Data.RECONCILE_DAILY_LIMIT then
        State.Toast("今天挽回次数已用完")
        return false
    end
    local act = nil
    for _, r in ipairs(Data.RECONCILE) do
        if r.id == actionId then act = r; break end
    end
    if not act then return false end

    local curEn = (s.p1 and s.p1.st and s.p1.st.en) or 0
    if curEn < act.enCost then
        Audio.Play("wb_alert")
        State.Toast(string.format("需 %d 精力去挽回", act.enCost))
        return false
    end
    if (act.cashCost or 0) > 0 and (s.cash or 0) < act.cashCost then
        Audio.Play("wb_alert")
        State.Toast("现金不足 ¥" .. act.cashCost)
        return false
    end

    s.p1.st.en = State.Clamp(curEn - act.enCost)
    if (act.cashCost or 0) > 0 then
        s.cash = s.cash - act.cashCost
        State.RecordExpense(s, act.cashCost, "other")
    end
    gf.todayReconcile = (gf.todayReconcile or 0) + 1
    gf.repair = math.min(Data.RECONCILE_TARGET, (gf.repair or 0) + act.gain)
    pushLog(gf, { from = "me", text = act.me })
    pushLog(gf, { from = "npc", text = act.reply })
    pushLog(gf, { from = "npc", sticker = Data.STICKERS[act.sticker] or Data.STICKERS.pout })

    if gf.repair >= Data.RECONCILE_TARGET then
        gf.brokenUp = false
        gf.frozenMood = nil
        gf.repair = 0
        gf.trust = Data.RECONCILE_TRUST
        if s.p1 and s.p1.st then
            s.p1.st.mo = 82
        end
        unlockAlbum(gf, "reunion")
        pushLog(gf, { from = "sys", text = "与莉莉复合 · 心情加成已重启" })
        pushLog(gf, { from = "npc", img = Data.CGS.reunion.img, cap = Data.CGS.reunion.cap, isCg = true })
        Audio.Play("wb_bigdrop")
        State.Toast("和莉莉复合啦！心情已解冻")
        State.AddLog(s, "诚恳挽回成功，与莉莉重新牵手复合")
        State.Bump(s)
        return true, { reunited = true, cg = Data.CGS.reunion }
    end

    Audio.Play("wb_click")
    State.Toast(string.format("修复度 %d/%d", gf.repair, Data.RECONCILE_TARGET))
    State.Bump(s)
    return true, { reunited = false, repair = gf.repair }
end

function Girlfriend.HasAlbumItem(s, id)
    local gf = s and s.p1 and s.p1.girlfriend
    if not gf or not gf.album then return false end
    for _, v in ipairs(gf.album) do
        if v == id then return true end
    end
    return false
end

function Girlfriend.GetAlbumEntries(s)
    local out = {}
    for _, item in ipairs(Data.ALBUM_ORDER) do
        out[#out + 1] = {
            kind = item.kind,
            id = item.id,
            title = item.title,
            img = item.img,
            cap = item.cap,
            unlocked = Girlfriend.HasAlbumItem(s, item.id),
        }
    end
    return out
end

-- 辅助调试/测试：强制触发指定需求
function Girlfriend.ForceSpawnRequest(s, reqId)
    local gf = Girlfriend.Ensure(s)
    if not gf then return nil end
    local req = (reqId and Girlfriend.FindRequest(reqId)) or Data.REQUESTS[1]
    local curAbsMin = (math.max(1, s.day or 1) - 1) * 1440 + (s.minute or 0)
    gf.activeReq = {
        id = req.id,
        short = req.short,
        enCost = req.enCost,
        enGain = req.enGain or 0,
        trustGain = req.trustGain,
        trustLoss = req.trustLoss,
        moodGain = req.moodGain,
        expireAbsMin = curAbsMin + Data.EXPIRE_MINUTES,
    }
    gf.unread = true
    pushLog(gf, { from = "npc", text = req.ask })
    local sf = req.selfieId and Data.SELFIES[req.selfieId] or nil
    if sf then
        pushLog(gf, { from = "npc", img = sf.img, cap = sf.cap })
        unlockAlbum(gf, sf.id)
    end
    State.Bump(s)
    return req
end

function Girlfriend.CanSleepTogether(s)
    local gf = Girlfriend.Ensure(s)
    if not gf or gf.brokenUp then
        return false, "已分手", "复合后才可陪莉莉休息"
    end
    if (gf.trust or 0) < 60 then
        return false, "需好感60", "好感需达60才可一起休息"
    end
    if (gf.todayDone or 0) < 1 then
        return false, "先陪1次", "今天先陪她1次再约一起休息"
    end
    return true, nil, nil
end

function Girlfriend.OnSlept(s, optId)
    local gf = Girlfriend.Ensure(s)
    if not gf or gf.brokenUp then return nil end
    if optId == "lily" then
        gf.trust = math.min(100, (gf.trust or 55) + 3)
        unlockAlbum(gf, "sleep")
        if not gf.sharedEarbuds then
            gf.sharedEarbuds=true
            pushLog(gf,{from="npc",text="你睡着还把一只耳机递给我。里面根本没歌。"})
        end
        if QQBus and QQBus.RecordPlayerContact then
            QQBus.RecordPlayerContact(s, "gf:lily")
        end
        return "lily"
    elseif optId == "home" then
        gf.trust = math.min(100, (gf.trust or 55) + 2)
        if s.p1 and s.p1.st then
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 6)
        end
        unlockAlbum(gf, "sleep")
        if not gf.homeNote then
            gf.homeNote=true
            pushLog(gf,{from="npc",text="我把两双拖鞋画在门垫上了，认得哪双是你的吗？"})
        end
        return "home_lily"
    elseif optId=="seat" and not gf.seatNote then
        gf.seatNote=true
        pushLog(gf,{from="npc",text="你趴桌睡的那张速写，我偷偷把键盘印擦掉了。"})
        gf.unread=true
    end
    return nil
end

function Girlfriend.OnRentedRoom(s)
    local gf = Girlfriend.Ensure(s)
    if not gf or gf.brokenUp then return false end
    gf.trust = math.min(100, (gf.trust or 55) + 8)
    if s.p1 and s.p1.st then
        s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 10)
    end
    gf.unread = true
    pushLog(gf, { from = "npc", text = "钥匙有两把。你挑一把，我给另一把系根红绳。" })
    pushLog(gf, { from = "npc", sticker = Data.STICKERS.love })
    State.AddLog(s, "租下城中村单间，以后可免费和莉莉一起休息")
    return true
end

function Girlfriend.OnPhase2(s)
    local gf = Girlfriend.Ensure(s)
    if not gf or gf.brokenUp then return false end
    gf.unread = true
    local message="你真接下这家店了。我想画下你接钥匙的样子。"
    if gf.sketchbook.pages[2] then
        message="我想给《"..Book.Title(gf).."》再添一页。就画你接钥匙那只手。"
    end
    pushLog(gf,{from="npc",text=message})
    pushLog(gf, { from = "npc", sticker = Data.STICKERS.cheer or Data.STICKERS.happy })
    return true
end

return Girlfriend
