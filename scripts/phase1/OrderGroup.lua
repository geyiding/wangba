-- ============================================================================
-- OrderGroup: 企鹅 QQ · 极速搬砖派单抢单群核心逻辑
--   * 三档真实同行抢单生态：
--       1) lightning (⚡秒抢肥单)：高溢价/大老板单，看群 7~11 秒、离线 22~26 分被 NPC 秒抢
--       2) race      (🔥拼手速单)：常规性价比急单，看群 16~25 秒、离线 30~42 分等玩家抢
--       3) cold      (冷门·没人抢)：低价/压价/高押高危单，绝不被 NPC 抢走，随时可捡漏
--   * 群内气泡 + 互动派单卡片状态流（open / claimed_me / snatched_npc / expired）
-- ============================================================================
local State = require("core/State")
local Clock = require("core/Clock")
local Games = require("config/Games")

local OrderGroup = {}

OrderGroup.MAX_MESSAGES = 14

local PEER_POOL = {
    { id = "ajie",    name = "阿杰",   badge = "LV.16",  avatar = "Textures/ui_hd/portraits/buddy_ajie.png" },
    { id = "laok",    name = "老K",    badge = "抢单王", avatar = "Textures/ui_hd/portraits/patron_01.png" },
    { id = "dapeng",  name = "大鹏",   badge = "LV.14",  avatar = "Textures/ui_hd/portraits/buddy_dapeng.png" },
    { id = "zimo",    name = "子墨",   badge = "LV.12",  avatar = "Textures/ui_hd/portraits/patron_02.png" },
    { id = "xiaoya",  name = "小雅",   badge = "陪玩姐", avatar = "Textures/ui_hd/portraits/buddy_xiaoya.png" },
    { id = "akai",    name = "阿凯",   badge = "LV.11",  avatar = "Textures/ui_hd/portraits/patron_04.png" },
    { id = "tiezhu",  name = "铁柱",   badge = "搬砖手", avatar = "Textures/ui_hd/portraits/patron_03.png" },
    { id = "yanjing", name = "眼镜哥", badge = "多开党", avatar = "Textures/ui_hd/portraits/patron_05.png" },
}

local SENDER_META = {
    feijie   = { name = "飞姐",   badge = "群主",   avatar = "Textures/ui_hd/portraits/npc_feijie.png" },
    kshen    = { name = "K神",    badge = "大神",   avatar = "Textures/ui_hd/portraits/npc_kshen.png" },
    bosslady = { name = "老板娘", badge = "老板娘", avatar = "Textures/ui_hd/portraits/boss_02.png" },
    haoge    = { name = "豪哥",   badge = "金主",   avatar = "Textures/ui_hd/portraits/npc_haoge.png" },
}

local GAME_COVERS = {
    gold      = "Textures/ui_hd/icons/cover_gold.png",
    boost     = "Textures/ui_hd/icons/cover_boost.png",
    raid      = "Textures/ui_hd/icons/cover_raid.png",
    companion = "Textures/ui_hd/icons/cover_companion.png",
    private   = "Textures/ui_hd/icons/cover_private.png",
    account   = "Textures/ui_hd/icons/cover_account.png",
}

local AVATAR_BY_NAME = {}
local BADGE_BY_NAME = {}
for _, p in ipairs(PEER_POOL) do
    AVATAR_BY_NAME[p.name] = p.avatar
    BADGE_BY_NAME[p.name] = p.badge
end
for k, m in pairs(SENDER_META) do
    AVATAR_BY_NAME[k] = m.avatar
    AVATAR_BY_NAME[m.name] = m.avatar
    AVATAR_BY_NAME[m.name .. "【群主】"] = m.avatar
    BADGE_BY_NAME[k] = m.badge
    BADGE_BY_NAME[m.name] = m.badge
    BADGE_BY_NAME[m.name .. "【群主】"] = m.badge
end

function OrderGroup.GetAvatar(nameOrId)
    if type(nameOrId) == "string" then
        if AVATAR_BY_NAME[nameOrId] then return AVATAR_BY_NAME[nameOrId] end
        for k, v in pairs(AVATAR_BY_NAME) do
            if nameOrId:find(k, 1, true) then return v end
        end
    end
    return "Textures/ui_hd/portraits/patron_06.png"
end

function OrderGroup.GetBadge(nameOrId)
    if type(nameOrId) == "string" then
        if BADGE_BY_NAME[nameOrId] then return BADGE_BY_NAME[nameOrId] end
        for k, v in pairs(BADGE_BY_NAME) do
            if nameOrId:find(k, 1, true) then return v end
        end
    end
    return "群友"
end

function OrderGroup.GetGameCover(gameKey)
    return GAME_COVERS[gameKey] or GAME_COVERS.boost
end

local SNATCH_SHOUTS = {
    "1！已接，谢老板！",
    "1！秒拿下，手慢无哈哈！",
    "1！这单我接了，这就上号！",
    "111 抢到了！兄弟们这波吃肉！",
}

local WATCH_CHATTER_LIGHTNING = {
    "卧槽这肥单别抢！让给我！",
    "手慢了别怪哥们扣1快啊！",
    "这单溢价这么高？马上打字抢！",
}

local WATCH_CHATTER_RACE = {
    "这单性价比还行，等我切个号先...",
    "有人接没？没人接我一会就扣1了",
    "卡了两秒没点进去，还在不？",
}

local COLD_CHATTER = {
    "这价打发要饭的呢？让给新人练手吧",
    "押金这么重/单价这么薄，我先歇会儿不抢了",
    "这苦力活谁爱干谁干，群里划水看戏",
}

local PLAYER_CLAIM_ENVY = {
    "靠！你这手速单身二十年吧？！",
    "刚点进来就没了，算你狠兄弟！",
    "666 又是秒没，键盘冒烟了吧？",
}

local function randInt(rng, lo, hi)
    if rng and rng.Int then
        return rng:Int(lo, hi)
    end
    return math.random(lo, hi)
end

local function pickFrom(list, rng)
    if not list or #list == 0 then return nil end
    return list[randInt(rng, 1, #list)]
end

local function pickPeerName(s, rng)
    local signedNames = {}
    local cr = s and s.p1 and s.p1.crew
    for _, m in ipairs((cr and cr.members) or {}) do
        if m.name then signedNames[m.name] = true end
    end
    local avail = {}
    for _, p in ipairs(PEER_POOL) do
        if not signedNames[p.name] then
            avail[#avail + 1] = p.name
        end
    end
    if #avail == 0 then
        for _, p in ipairs(PEER_POOL) do avail[#avail + 1] = p.name end
    end
    return pickFrom(avail, rng) or "阿杰"
end

function OrderGroup.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.orderGroup = s.p1.orderGroup or {
        messages = {},
        unread = false,
        unreadCount = 0,
        lastShoutAt = -999,
        seq = 0,
        seeded = false,
    }
    local og = s.p1.orderGroup
    og.messages = og.messages or {}
    og.unread = (og.unread == true)
    og.unreadCount = og.unreadCount or 0
    og.lastShoutAt = og.lastShoutAt or -999
    og.seq = og.seq or 0
    og.seeded = (og.seeded == true)
    return og
end

local function pushMsg(og, entry)
    og.seq = (og.seq or 0) + 1
    entry.msgId = og.seq
    if entry.kind ~= "sys" then
        if not entry.avatar then
            entry.avatar = (entry.from == "me") and "Textures/ui_hd/portraits/avatar_street.png" or OrderGroup.GetAvatar(entry.sender)
        end
        if not entry.roleBadge then
            entry.roleBadge = (entry.from == "me") and "我" or OrderGroup.GetBadge(entry.sender)
        end
    end
    og.messages[#og.messages + 1] = entry
    while #og.messages > OrderGroup.MAX_MESSAGES do
        table.remove(og.messages, 1)
    end
    return entry
end

function OrderGroup.EnsureSeeded(s)
    local og = OrderGroup.Ensure(s)
    if not og then return nil end
    if og.seeded then return og end
    og.seeded = true
    if #og.messages == 0 then
        pushMsg(og, {
            kind = "order",
            orderUid = -1,
            sender = "飞姐",
            roleBadge = "群主",
            avatar = "Textures/ui_hd/portraits/npc_feijie.png",
            timeStr = "17:42",
            status = "snatched_npc",
            snatchedBy = "老K",
            orderSnap = {
                uid = -1,
                gameKey = "boost",
                gameShort = "农药",
                cover = OrderGroup.GetGameCover("boost"),
                title = "大老板连胜保星单",
                tier = "whale",
                competeTier = "lightning",
                priceNote = "大老板+32%",
                deposit = 60,
                reward = 148,
                duration = 90,
                winPct = 82,
                snatchNpcName = "老K",
            },
        })
        pushMsg(og, {
            kind = "chat",
            from = "npc",
            sender = "老K",
            timeStr = "17:42",
            text = "1！已接，谢飞姐大单！",
        })
        pushMsg(og, {
            kind = "chat",
            from = "npc",
            sender = "铁柱",
            timeStr = "17:44",
            text = "老K手速太猛秒抢空了，新单随时丢群里！",
        })
    end
    return og
end

function OrderGroup.ClassifyOrder(s, ord, rng)
    if not ord then return ord end
    local absMin = ((s and s.day) or 1) * 1440 + ((s and s.minute) or 0)
    local isCold = (ord.cold == true)
        or ((ord.priceMul or 1.0) < 0.94)
        or (ord.tier == "gamble" and (ord.deposit or 0) >= 130)

    if isCold then
        ord.competeTier = "cold"
        ord.snatchNpcName = nil
        ord.snatchRealSecTotal = nil
        ord.snatchRealSecLeft = nil
        ord.snatchGameAt = nil
        ord.expireMin = math.max(ord.expireMin or 65, 70)
        ord.expiresAt = absMin + ord.expireMin
    elseif ord.tier == "whale" or (ord.priceMul or 1.0) >= 1.15 then
        ord.competeTier = "lightning"
        ord.snatchNpcName = pickPeerName(s, rng)
        local realSec = randInt(rng, 7, 11)
        ord.snatchRealSecTotal = realSec
        ord.snatchRealSecLeft = realSec
        ord.snatchGameAt = absMin + randInt(rng, 22, 26)
    else
        ord.competeTier = "race"
        ord.snatchNpcName = pickPeerName(s, rng)
        local realSec = randInt(rng, 16, 25)
        ord.snatchRealSecTotal = realSec
        ord.snatchRealSecLeft = realSec
        ord.snatchGameAt = absMin + randInt(rng, 30, 42)
    end
    ord.chatterTriggered = false
    return ord
end

function OrderGroup.OnOrderPosted(s, ord, rng)
    if not s or not s.p1 or not ord then return nil end
    local og = OrderGroup.EnsureSeeded(s)
    if not og then return nil end

    if not ord.competeTier then
        OrderGroup.ClassifyOrder(s, ord, rng)
    end

    local timeStr = Clock.FormatTime(s.minute or 0)
    local gCfg = Games.Get(ord.gameKey or "boost")
    local gameShort = ord.gameShort or (gCfg and gCfg.short) or ord.gameKey or "代练"
    local sMeta = SENDER_META[ord.senderId or "feijie"] or SENDER_META.feijie
    local senderLabel = sMeta.name

    local snap = {
        uid = ord.uid,
        gameKey = ord.gameKey or "boost",
        gameShort = gameShort,
        cover = OrderGroup.GetGameCover(ord.gameKey or "boost"),
        title = ord.title or "群内急单",
        tier = ord.tier or "normal",
        competeTier = ord.competeTier or "race",
        priceNote = ord.priceNote or "平价",
        deposit = ord.deposit or 30,
        reward = ord.reward or 68,
        duration = ord.duration or 60,
        winPct = ord.winPct or math.floor((ord.baseWinRate or 0.80) * 100 + 0.5),
        snatchNpcName = ord.snatchNpcName,
    }

    pushMsg(og, {
        kind = "order",
        orderUid = ord.uid,
        sender = senderLabel,
        roleBadge = sMeta.badge,
        avatar = sMeta.avatar,
        timeStr = timeStr,
        status = "open",
        orderSnap = snap,
    })

    if ord.competeTier == "cold" then
        local peer = pickPeerName(s, rng)
        pushMsg(og, {
            kind = "chat",
            from = "npc",
            sender = peer,
            timeStr = timeStr,
            text = pickFrom(COLD_CHATTER, rng) or "这单我先让了，你们随意",
        })
    else
        State.runtime.pendingGroupNotice = {
            uid = ord.uid,
            tier = ord.competeTier,
            sender = senderLabel,
            title = snap.title,
            gameShort = snap.gameShort,
            reward = snap.reward,
            deposit = snap.deposit,
        }
    end
    return og
end

local function updateOrderMsgStatus(og, orderUid, newStatus, snatchedBy)
    if not og or not og.messages then return end
    for i = #og.messages, 1, -1 do
        local m = og.messages[i]
        if m.kind == "order" and m.orderUid == orderUid then
            m.status = newStatus
            if snatchedBy then m.snatchedBy = snatchedBy end
            break
        end
    end
end

function OrderGroup.OnOrderClaimedByPlayer(s, ord, rng)
    if not s or not s.p1 or not ord then return end
    local og = OrderGroup.EnsureSeeded(s)
    if not og then return end
    local timeStr = Clock.FormatTime(s.minute or 0)

    updateOrderMsgStatus(og, ord.uid, "claimed_me")
    pushMsg(og, {
        kind = "chat",
        from = "me",
        sender = s.playerName or "我",
        timeStr = timeStr,
        text = "1！这单我接了！",
    })
    if ord.competeTier ~= "cold" then
        local peer = ord.snatchNpcName or pickPeerName(s, rng)
        pushMsg(og, {
            kind = "chat",
            from = "npc",
            sender = peer,
            timeStr = timeStr,
            text = pickFrom(PLAYER_CLAIM_ENVY, rng) or "靠，手速太快了吧！",
        })
    end
    if State.runtime.pendingGroupNotice and State.runtime.pendingGroupNotice.uid == ord.uid then
        State.runtime.pendingGroupNotice = nil
    end
    if OrderGroup.CountOpenOffers(s) == 0 then
        State.runtime.pendingGroupNotice = nil
        State.runtime.clearGroupOrderPopup = true
    end
end

function OrderGroup.SnatchByNpc(s, ord, rng)
    if not s or not s.p1 or not ord then return false end
    local bd = s.p1.boostDispatch
    if not bd or not bd.offers then return false end

    local removedIdx = nil
    for i, item in ipairs(bd.offers) do
        if item.uid == ord.uid then
            removedIdx = i
            break
        end
    end
    if not removedIdx then return false end

    table.remove(bd.offers, removedIdx)
    bd.active = bd.offers[1]

    local sid = ord.senderId or "feijie"
    if s.npcs and s.npcs[sid] then
        local still = false
        for _, rem in ipairs(bd.offers) do
            if (rem.senderId or "feijie") == sid then still = true; break end
        end
        if not still then s.npcs[sid].unread = false end
    end

    local og = OrderGroup.EnsureSeeded(s)
    local npcName = ord.snatchNpcName or pickPeerName(s, rng)
    local timeStr = Clock.FormatTime(s.minute or 0)
    updateOrderMsgStatus(og, ord.uid, "snatched_npc", npcName)
    pushMsg(og, {
        kind = "chat",
        from = "npc",
        sender = npcName,
        timeStr = timeStr,
        text = pickFrom(SNATCH_SHOUTS, rng) or "1！已接，谢老板！",
    })

    if State.runtime.pendingGroupNotice and State.runtime.pendingGroupNotice.uid == ord.uid then
        State.runtime.pendingGroupNotice = nil
    end
    if #bd.offers == 0 then
        State.runtime.pendingGroupNotice = nil
        State.runtime.clearGroupOrderPopup = true
    end

    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    if #bd.offers == 0 and (bd.nextSpawnAt or 0) <= absMin then
        bd.nextSpawnAt = absMin + randInt(rng, 130, 210)
    end

    State.Bump(s)
    return true
end

function OrderGroup.OnOrderExpired(s, ord)
    if not s or not s.p1 or not ord then return end
    local og = OrderGroup.EnsureSeeded(s)
    if not og then return end
    updateOrderMsgStatus(og, ord.uid, "expired")
    pushMsg(og, {
        kind = "sys",
        timeStr = Clock.FormatTime(s.minute or 0),
        text = string.format("【%s】超过时限无人问津，已自动流单", ord.title or "派单"),
    })
    if State.runtime.pendingGroupNotice and State.runtime.pendingGroupNotice.uid == ord.uid then
        State.runtime.pendingGroupNotice = nil
    end
    if OrderGroup.CountOpenOffers(s) == 0 then
        State.runtime.pendingGroupNotice = nil
        State.runtime.clearGroupOrderPopup = true
    end
end

function OrderGroup.TickReal(s, dt, isViewingGroup, rng)
    if not isViewingGroup or not s or s.phase ~= 1 or not s.p1 then return false end
    local bd = s.p1.boostDispatch
    if not bd or not bd.offers or #bd.offers == 0 then return false end
    local step = math.min(math.max(dt or 0, 0), 0.25)
    if step <= 0 then return false end

    local changed = false
    local og = OrderGroup.EnsureSeeded(s)
    local timeStr = Clock.FormatTime(s.minute or 0)

    for i = #bd.offers, 1, -1 do
        local o = bd.offers[i]
        if (not o.privateToPlayer) and (o.competeTier == "lightning" or o.competeTier == "race") then
            local left = (o.snatchRealSecLeft or o.snatchRealSecTotal or 18) - step
            o.snatchRealSecLeft = left
            local total = math.max(1, o.snatchRealSecTotal or 18)
            if left > 0 and left <= total * 0.58 and not o.chatterTriggered then
                o.chatterTriggered = true
                local peer = o.snatchNpcName or pickPeerName(s, rng)
                local pool = (o.competeTier == "lightning") and WATCH_CHATTER_LIGHTNING or WATCH_CHATTER_RACE
                pushMsg(og, {
                    kind = "chat",
                    from = "npc",
                    sender = peer,
                    timeStr = timeStr,
                    text = pickFrom(pool, rng) or "这单我也看着呢...",
                })
                changed = true
            elseif left <= 0 then
                if OrderGroup.SnatchByNpc(s, o, rng) then
                    changed = true
                end
            end
        end
    end
    return changed
end

function OrderGroup.TickMinute(s, rng)
    if not s or s.phase ~= 1 or not s.p1 then return false end
    local bd = s.p1.boostDispatch
    if not bd or not bd.offers or #bd.offers == 0 then return false end
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    local changed = false
    for i = #bd.offers, 1, -1 do
        local o = bd.offers[i]
        if (not o.privateToPlayer) and o.snatchGameAt and absMin >= o.snatchGameAt then
            if OrderGroup.SnatchByNpc(s, o, rng) then
                changed = true
            end
        end
    end
    return changed
end

function OrderGroup.ShoutInGroup(s, rng, spawnFn)
    if not s or s.phase ~= 1 or not s.p1 then return false, "状态异常" end
    local og = OrderGroup.EnsureSeeded(s)
    local absMin = (s.day or 1) * 1440 + (s.minute or 0)
    local cdLeft = (og.lastShoutAt or -999) + 60 - absMin
    if cdLeft > 0 then
        State.Toast(string.format("刚在群里喊过单啦，%d 分钟后再问吧", cdLeft))
        return false, "冷却中"
    end

    og.lastShoutAt = absMin
    local timeStr = Clock.FormatTime(s.minute or 0)
    pushMsg(og, {
        kind = "chat",
        from = "me",
        sender = s.playerName or "我",
        timeStr = timeStr,
        text = "各位老板有单甩我，通宵在线手稳不翻车！",
    })

    local bd = s.p1.boostDispatch or {}
    local hasOpen = #(bd.offers or {}) > 0
    if (s.day or 1) < 2 then
        pushMsg(og, {
            kind = "chat",
            from = "npc",
            sender = "飞姐【群主】",
            timeStr = timeStr,
            text = "第1天先练熟练度，第2天起群里甩急单！",
        })
        State.Toast("第2天起群里才会正式发急单")
    elseif hasOpen then
        pushMsg(og, {
            kind = "chat",
            from = "npc",
            sender = "飞姐【群主】",
            timeStr = timeStr,
            text = "群里正挂着单，点上方「扣1抢单」就行！",
        })
    else
        local roll = rng and rng:Next() or math.random()
        if bd.nextSpawnAt and bd.nextSpawnAt > absMin then
            local rem = bd.nextSpawnAt - absMin
            bd.nextSpawnAt = absMin + math.max(20, math.floor(rem * 0.55 + 0.5))
        end
        if spawnFn and roll < 0.65 then
            pushMsg(og, {
                kind = "chat",
                from = "npc",
                sender = "飞姐【群主】",
                timeStr = timeStr,
                text = "压了一手单甩群里了，手快有手慢无！",
            })
            spawnFn()
        else
            pushMsg(og, {
                kind = "chat",
                from = "npc",
                sender = "K神",
                timeStr = timeStr,
                text = "客户还在开黑，盯紧着有货马上发！",
            })
        end
    end
    State.Bump(s)
    return true
end

function OrderGroup.HasUnread(s)
    local og = s and s.p1 and s.p1.orderGroup
    if not og then return false end
    return og.unread == true or ((og.unreadCount or 0) > 0)
end

function OrderGroup.MarkRead(s)
    local og = OrderGroup.Ensure(s)
    if not og then return end
    og.unread = false
    og.unreadCount = 0
end

function OrderGroup.CountOpenOffers(s)
    local bd = s and s.p1 and s.p1.boostDispatch
    if not bd or not bd.offers then return 0 end
    return #bd.offers
end

function OrderGroup.GetLatestPreview(s)
    local og = OrderGroup.EnsureSeeded(s)
    if not og or not og.messages or #og.messages == 0 then
        return "群内实时派单 · 肥单拼手速"
    end
    local openCnt = OrderGroup.CountOpenOffers(s)
    if openCnt > 0 then
        local firstOrd = s.p1.boostDispatch and s.p1.boostDispatch.offers and s.p1.boostDispatch.offers[1]
        if firstOrd then
            local tag = firstOrd.competeTier == "lightning" and "手慢无" or (firstOrd.competeTier == "cold" and "冷门捡漏" or "急待抢")
            return string.format("%s · %s 赚¥%d (%d单)", tag, firstOrd.title or "急单", firstOrd.reward or 0, openCnt)
        end
    end
    local last = og.messages[#og.messages]
    if last.kind == "order" and last.orderSnap then
        return string.format("%s 发单：%s 赚¥%d", last.sender or "飞姐", last.orderSnap.title or "急单", last.orderSnap.reward or 0)
    elseif last.sender and last.text then
        return string.format("%s：%s", last.sender, last.text)
    end
    return last.text or "群内实时派单 · 肥单拼手速"
end

return OrderGroup
