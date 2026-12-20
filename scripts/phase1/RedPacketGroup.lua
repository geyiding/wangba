-- ============================================================================
-- RedPacketGroup: 大佬爆神装庆功红包群（企聊/绿泡泡真实手气红包体验）
--   * 状态机: "none" -> "invited" -> "active" (10-20轮) -> "dissolved" (周期结束)
--   * 玩家每包必中 ¥5~¥100，可点进看全员手气明细与「手气最佳」
--   * 周期切换（睡醒进入下个精力周期）自动解散并提示「该群聊已解散」
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")
local GameAlgoService = require("core/GameAlgoService")

local RedPacketGroup = {}

RedPacketGroup.MAX_MESSAGES = 26

local LEGACY_PAT = "boss_private_(%d+)%." .. "png"
local LEGACY_REP = "boss_%1." .. "png"

local function sanitizeAvatar(path)
    if type(path) ~= "string" then return path end
    return (string.gsub(path, LEGACY_PAT, LEGACY_REP))
end

local BOSS_POOL = {
    {
        name = "豪哥·红眼哥",
        avatar = "Textures/ui_hd/portraits/npc_haoge.png",
        drop = "+18 荒古遗尘太刀",
        groupName = "极速大佬·荒古庆功群",
        blessing = "荒古上18了，人人沾欧气！",
    },
    {
        name = "包厢王总",
        avatar = "Textures/ui_hd/portraits/boss_01.png",
        drop = "极品·非洲之心",
        groupName = "八宝粥包厢·爆红发财群",
        blessing = "一把摸出非洲之心，发包助兴",
    },
    {
        name = "榜一大哥",
        avatar = "Textures/ui_hd/portraits/boss_02.png",
        drop = "无级别千伤神剑",
        groupName = "梦幻鉴宝·千伤庆功群",
        blessing = "出了千伤无级别，见者有份！",
    },
    {
        name = "K神·护航队",
        avatar = "Textures/ui_hd/portraits/npc_kshen.png",
        drop = "满改六套+双大红",
        groupName = "绝密撤离·满载分红群",
        blessing = "千万撤离零损耗，给大伙发包",
    },
    {
        name = "沙巴克龙少",
        avatar = "Textures/ui_hd/portraits/patron_01.png",
        drop = "屠龙至尊金甲",
        groupName = "沙巴克攻城·庆功分宝群",
        blessing = "首爆屠龙甲，全群红包走起！",
    },
}

local PEERS = {
    { name = "阿杰",     avatar = "Textures/ui_hd/portraits/patron_02.png", badge = "网管" },
    { name = "小雅",     avatar = "Textures/ui_hd/portraits/patron_03.png", badge = "甜妹" },
    { name = "大鹏",     avatar = "Textures/ui_hd/portraits/patron_04.png", badge = "代肝" },
    { name = "眼镜哥",   avatar = "Textures/ui_hd/portraits/patron_09.png", badge = "脚本" },
    { name = "泡面侠",   avatar = "Textures/ui_hd/portraits/patron_05.png", badge = "夜猫" },
    { name = "连麦敏敏", avatar = "Textures/ui_hd/portraits/patron_06.png", badge = "主播" },
    { name = "老周",     avatar = "Textures/ui_hd/portraits/patron_07.png", badge = "老哥" },
    { name = "网瘾阿凯", avatar = "Textures/ui_hd/portraits/patron_08.png", badge = "冲分" },
    { name = "电竞阿飞", avatar = "Textures/ui_hd/portraits/patron_10.png", badge = "手速王" },
    { name = "通宵阿强", avatar = "Textures/ui_hd/portraits/patron_11.png", badge = "蹲包王" },
}

local THANKS_LINES = {
    "谢谢老板！沾沾欧气！",
    "老板大气！祝天天出大金！",
    "感谢金主爸爸，回血一口！",
    "太帅了老板，这波直接起飞！",
    "谢谢老板红包，顺手再出一件！",
    "手快有手慢无，多谢老板！",
}

local MY_THANKS_LINES = {
    "谢谢老板！祝老板天天爆红装！",
    "多谢金主大佬发包，沾沾欧气！",
    "老板威武，这波网费有着落了！",
}

local function fmtMin(minute)
    local m = math.floor(minute or 0) % 1440
    return string.format("%02d:%02d", math.floor(m / 60), m % 60)
end

local function absMinutes(s)
    return (s and s.day or 1) * 1440 + (s and s.minute or 0)
end

local function randInt(rng, lo, hi)
    if rng and rng.Int then return rng:Int(lo, hi) end
    return math.random(lo, hi)
end

local function pushMsg(rp, msg)
    rp.seq = (rp.seq or 0) + 1
    msg.seq = rp.seq
    rp.messages = rp.messages or {}
    rp.messages[#rp.messages + 1] = msg
    while #rp.messages > RedPacketGroup.MAX_MESSAGES do
        table.remove(rp.messages, 1)
    end
end

local function recomputeLuckiest(pkt)
    if not pkt or not pkt.claims then return end
    local bestAmt = -1
    local bestName = ""
    local sum = 0
    for _, c in ipairs(pkt.claims) do
        c.isBest = false
        sum = sum + (c.amount or 0)
        if (c.amount or 0) > bestAmt then
            bestAmt = c.amount or 0
            bestName = c.name or ""
        end
    end
    for _, c in ipairs(pkt.claims) do
        if (c.amount or 0) == bestAmt then
            c.isBest = true
            break
        end
    end
    pkt.totalAmount = sum
    pkt.luckiestName = bestName
    pkt.luckiestAmount = math.max(0, bestAmt)
end

local function finalizeExpiredPacket(pkt, minuteNow)
    if not pkt or pkt.status ~= "open" then return end
    pkt.status = "empty"
    if not pkt.claimedByPlayer and #pkt.claims < pkt.totalCount then
        local filler = PEERS[((pkt.round or 1) % #PEERS) + 1]
        table.insert(pkt.claims, {
            name = filler.name,
            avatar = filler.avatar,
            isMe = false,
            amount = pkt.playerAmount or 18,
            timeStr = fmtMin(minuteNow),
            isBest = false,
        })
    end
    recomputeLuckiest(pkt)
end

function RedPacketGroup.Ensure(s)
    local ab = State.EnsureAdBuffs(s)
    if not s or not s.p1 then return nil end
    local rp = s.p1.redPacketGroup
    if type(rp) ~= "table" then
        rp = {
            status = "none", -- "none" | "invited" | "active" | "dissolved"
            cycleId = ab and ab.energyCycleId or 1,
            invitedCycleId = 0,
            bossName = "豪哥·红眼哥",
            bossAvatar = "Textures/ui_hd/portraits/npc_haoge.png",
            bossDropItem = "+18 荒古遗尘太刀",
            groupName = "极速大佬·荒古庆功群",
            memberCount = 46,
            totalRounds = 0,
            sentRounds = 0,
            nextDropAt = 0,
            unread = false,
            seq = 0,
            pktSeq = 0,
            packets = {},
            messages = {},
        }
        s.p1.redPacketGroup = rp
    end
    rp.packets = rp.packets or {}
    rp.messages = rp.messages or {}
    rp.bossAvatar = sanitizeAvatar(rp.bossAvatar)
    for _, m in ipairs(rp.messages) do
        if m.avatar then m.avatar = sanitizeAvatar(m.avatar) end
    end
    for _, p in ipairs(rp.packets) do
        if p.bossAvatar then p.bossAvatar = sanitizeAvatar(p.bossAvatar) end
        if p.senderAvatar then p.senderAvatar = sanitizeAvatar(p.senderAvatar) end
    end
    return rp
end

function RedPacketGroup.GetPacket(s, packetId)
    local rp = RedPacketGroup.Ensure(s)
    if not rp then return nil end
    for _, p in ipairs(rp.packets) do
        if p.id == packetId then return p end
    end
    return nil
end

function RedPacketGroup.HasAlert(s)
    local rp = s and s.p1 and s.p1.redPacketGroup
    return rp ~= nil and rp.status == "active" and rp.unread == true
end

function RedPacketGroup.MarkRead(s)
    local rp = RedPacketGroup.Ensure(s)
    if rp then rp.unread = false end
end

function RedPacketGroup.TriggerInvite(s, rng, bossIdx)
    local rp = RedPacketGroup.Ensure(s)
    local ab = State.EnsureAdBuffs(s)
    if not rp or not ab then return nil end
    local h = ((s.day or 1) * 37 + (s.minute or 0) * 13 + (ab.energyCycleId or 1) * 7)
    local idx = bossIdx or ((h % #BOSS_POOL) + 1)
    local pick = BOSS_POOL[idx]
    rp.status = "invited"
    rp.invitedCycleId = ab.energyCycleId or 1
    rp.bossName = pick.name
    rp.bossAvatar = pick.avatar
    rp.bossDropItem = pick.drop
    rp.groupName = pick.groupName
    rp.blessing = pick.blessing
    rp.memberCount = 32 + (h % 56)
    State.runtime.pendingRedPacketInvite = {
        bossName = pick.name,
        bossAvatar = pick.avatar,
        bossDropItem = pick.drop,
        groupName = pick.groupName,
    }
    return State.runtime.pendingRedPacketInvite
end

function RedPacketGroup.DropPacket(s, rng, notifyCorner)
    local rp = RedPacketGroup.Ensure(s)
    if not rp or rp.status ~= "active" then return nil end
    if (rp.sentRounds or 0) >= (rp.totalRounds or 12) then return nil end

    rp.sentRounds = (rp.sentRounds or 0) + 1
    rp.pktSeq = (rp.pktSeq or 0) + 1
    local pid = rp.pktSeq
    local absMin = absMinutes(s)
    local timeStr = fmtMin(s.minute)
    local totalCount = randInt(rng, 6, 9)
    local playerAmt = randInt(rng, 5, 100)

    local claims = {}
    local startIdx = randInt(rng, 1, #PEERS)
    local peerClaimCount = math.min(totalCount - 1, 5)
    for i = 1, peerClaimCount do
        local peer = PEERS[((startIdx + i - 2) % #PEERS) + 1]
        claims[#claims + 1] = {
            name = peer.name,
            avatar = peer.avatar,
            isMe = false,
            amount = randInt(rng, 6, 92),
            timeStr = timeStr,
            isBest = false,
        }
    end
    local pkt = {
        id = pid,
        round = rp.sentRounds,
        bossName = rp.bossName,
        bossAvatar = rp.bossAvatar,
        blessing = (rp.sentRounds == 1) and (rp.blessing or "爆神装发红包沾欧气！")
            or string.format("第 %d 轮庆功红包！手快有！", rp.sentRounds),
        totalCount = totalCount,
        status = "open", -- "open" | "claimed" | "empty"
        claimedByPlayer = false,
        playerAmount = playerAmt,
        totalAmount = 0,
        luckiestName = "",
        luckiestAmount = 0,
        claims = claims,
        timeStr = timeStr,
        createdAt = absMin,
        expiresAt = absMin + 95,
    }
    -- 保留老包上限防止存档膨胀，同时将超时包收尾
    for _, old in ipairs(rp.packets) do
        if old.status == "open" and absMin >= (old.expiresAt or 0) then
            finalizeExpiredPacket(old, s.minute)
        end
    end
    rp.packets[#rp.packets + 1] = pkt
    while #rp.packets > 20 do
        table.remove(rp.packets, 1)
    end

    pushMsg(rp, {
        kind = "packet",
        from = "boss",
        sender = rp.bossName,
        avatar = rp.bossAvatar,
        roleBadge = "金主",
        packetId = pid,
        timeStr = timeStr,
    })

    -- 同群网吧老哥秒领捧场弹幕
    local reactCount = randInt(rng, 1, 2)
    for i = 1, reactCount do
        local peer = PEERS[((startIdx + i) % #PEERS) + 1]
        local line = THANKS_LINES[randInt(rng, 1, #THANKS_LINES)]
        pushMsg(rp, {
            kind = "text",
            from = "peer",
            sender = peer.name,
            avatar = peer.avatar,
            roleBadge = peer.badge,
            text = line,
            timeStr = timeStr,
        })
    end

    -- 本精力周期约22~44分钟发一轮
    rp.nextDropAt = absMin + randInt(rng, 22, 44)
    rp.unread = true

    if notifyCorner then
        State.runtime.pendingRedPacketDrop = {
            groupName = rp.groupName,
            bossName = rp.bossName,
            bossAvatar = rp.bossAvatar,
            round = rp.sentRounds,
            blessing = pkt.blessing,
            packetId = pid,
        }
    end
    return pkt
end

function RedPacketGroup.JoinAfterAd(s, rng)
    local rp = RedPacketGroup.Ensure(s)
    local ab = State.EnsureAdBuffs(s)
    if not rp or not ab then return nil end
    local dNow = s.day or 1
    if (ab.rpAdDay or 0) ~= dNow then
        ab.rpAdDay = dNow
        ab.rpAdCount = 0
    end
    if (ab.rpAdCount or 0) >= 3 then
        State.Toast("今日老板红包群进群次数已达 3/3 次上限")
        return nil
    end
    ab.rpAdCount = (ab.rpAdCount or 0) + 1

    rp.status = "active"
    rp.cycleId = ab.energyCycleId or 1
    rp.invitedCycleId = rp.cycleId
    rp.totalRounds = randInt(rng, 10, 20)
    rp.sentRounds = 0
    rp.packets = {}
    rp.messages = {}
    rp.unread = false

    local timeStr = fmtMin(s.minute)
    pushMsg(rp, {
        kind = "sys",
        text = string.format("你加入了「%s」（本周期共%d轮红包雨）", rp.groupName, rp.totalRounds),
        timeStr = timeStr,
    })
    pushMsg(rp, {
        kind = "text",
        from = "boss",
        sender = rp.bossName,
        avatar = rp.bossAvatar,
        roleBadge = "金主",
        text = string.format("兄弟们！刚爆出【%s】，本轮通宵狂发%d轮红包！", rp.bossDropItem or "神装", rp.totalRounds),
        timeStr = timeStr,
    })

    RedPacketGroup.DropPacket(s, rng, false)
    Audio.Play("wb_bigdrop")
    State.Toast("已进群！首轮大佬红包已发出")
    GameAlgoService.GlobalPoint(GameAlgoService.GLOBAL_POINTS.JOIN_GROUP)
    State.Bump(s)
    return rp
end

function RedPacketGroup.ClaimPacket(s, packetId, rng)
    local rp = RedPacketGroup.Ensure(s)
    local pkt = RedPacketGroup.GetPacket(s, packetId)
    if not rp or not pkt then
        return { ok = false, reason = "红包不存在" }
    end
    if pkt.claimedByPlayer then
        return { ok = true, already = true, amount = pkt.playerAmount or 0, packet = pkt }
    end
    if pkt.status == "empty" or rp.status == "dissolved" then
        finalizeExpiredPacket(pkt, s.minute)
        return { ok = false, reason = "手慢了，红包已领完或群已解散", packet = pkt }
    end

    local amt = math.max(5, math.min(100, math.floor(pkt.playerAmount or randInt(rng, 5, 100))))
    local timeStr = fmtMin(s.minute)
    pkt.claimedByPlayer = true
    pkt.status = "claimed"
    pkt.playerAmount = amt

    -- 补齐剩余群友占位，确保「共发多少个」与列表总数完全吻合
    local peerOffset = randInt(rng, 1, #PEERS)
    while #pkt.claims < math.max(1, (pkt.totalCount or 6) - 1) do
        local peer = PEERS[((peerOffset + #pkt.claims) % #PEERS) + 1]
        table.insert(pkt.claims, {
            name = peer.name,
            avatar = peer.avatar,
            isMe = false,
            amount = randInt(rng, 6, 94),
            timeStr = timeStr,
            isBest = false,
        })
    end
    table.insert(pkt.claims, 1, {
        name = "我（搬砖小伙）",
        avatar = "Textures/ui_hd/portraits/avatar_street.png",
        isMe = true,
        amount = amt,
        timeStr = timeStr,
        isBest = false,
    })
    recomputeLuckiest(pkt)

    s.cash = (s.cash or 0) + amt
    State.RecordIncome(s, amt, "other", "群红包")

    pushMsg(rp, {
        kind = "sys",
        text = string.format("你领取了 %s 的第%d轮红包（¥%d）", pkt.bossName or rp.bossName, pkt.round or 1, amt),
        timeStr = timeStr,
    })

    local hasOpen = false
    for _, other in ipairs(rp.packets) do
        if other.status == "open" then hasOpen = true; break end
    end
    rp.unread = hasOpen
    if not hasOpen then
        State.runtime.pendingRedPacketDrop = nil
        State.runtime.clearRpDropPopup = true
    end

    Audio.Play("wb_bigdrop")
    local myIsBest = false
    for _, cl in ipairs(pkt.claims or {}) do
        if cl.isMe and cl.isBest then myIsBest = true; break end
    end
    if myIsBest then
        State.PushSurpriseCard({
            header = "手气最佳红包",
            name = "手气最佳大红包",
            icon = "Textures/ui_hd/icons/cash.png",
            tier = "gold",
            estCash = amt,
            subText = "手气最佳已入零钱",
        })
    end
    State.Toast(string.format("抢到大佬红包 +¥%d！已入随身现金", amt))
    State.Bump(s)
    return { ok = true, amount = amt, packet = pkt }
end

function RedPacketGroup.HasOpenPacket(s)
    if not s or not s.p1 or not s.p1.redPacketGroup then return false end
    local rp = s.p1.redPacketGroup
    if rp.status ~= "active" then return false end
    for _, pkt in ipairs(rp.packets or {}) do
        if pkt.status == "open" then
            return true
        end
    end
    return false
end

function RedPacketGroup.SendThanks(s, rng)
    local rp = RedPacketGroup.Ensure(s)
    if not rp or rp.status ~= "active" then return false end
    local timeStr = fmtMin(s.minute)
    pushMsg(rp, {
        kind = "text",
        from = "me",
        sender = "我",
        avatar = "Textures/ui_hd/portraits/avatar_street.png",
        roleBadge = "我",
        text = MY_THANKS_LINES[randInt(rng, 1, #MY_THANKS_LINES)],
        timeStr = timeStr,
    })
    Audio.Play("wb_click")
    State.Bump(s)
    return true
end

function RedPacketGroup.DismissInvite(s)
    local rp = RedPacketGroup.Ensure(s)
    if not rp then return end
    if rp.status == "invited" then
        rp.status = "none"
        State.Bump(s)
    end
end

function RedPacketGroup.OnEnergyCycleEnd(s)
    local ab = State.EnsureAdBuffs(s)
    local rp = RedPacketGroup.Ensure(s)
    State.runtime.pendingRedPacketDrop = nil
    State.runtime.clearRpDropPopup = true
    if not ab or not rp then return end
    ab.energyCycleId = (ab.energyCycleId or 1) + 1
    if rp.status == "active" then
        for _, pkt in ipairs(rp.packets) do
            if pkt.status == "open" then
                finalizeExpiredPacket(pkt, s.minute)
            end
        end
        rp.status = "dissolved"
        rp.unread = false
        pushMsg(rp, {
            kind = "sys",
            text = "当前精力周期已结束，该红包群已自动解散",
            timeStr = fmtMin(s.minute),
        })
        State.Toast("大佬庆功红包群已随周期解散")
        State.Bump(s)
    elseif rp.status == "invited" then
        rp.status = "none"
    end
end

function RedPacketGroup.TickMinute(s, rng, isViewingGroup)
    if not s or s.phase ~= 1 or not s.p1 then return false end
    local rp = RedPacketGroup.Ensure(s)
    local ab = State.EnsureAdBuffs(s)
    if not rp or not ab then return false end

    local absMin = absMinutes(s)
    if rp.status == "active" then
        local expiredAny = false
        for _, pkt in ipairs(rp.packets) do
            if pkt.status == "open" and absMin >= (pkt.expiresAt or 0) then
                finalizeExpiredPacket(pkt, s.minute)
                expiredAny = true
            end
        end
        if expiredAny then
            local hasOpen = RedPacketGroup.HasOpenPacket(s)
            rp.unread = hasOpen
            if not hasOpen then
                State.runtime.pendingRedPacketDrop = nil
                State.runtime.clearRpDropPopup = true
            end
        end
        if (rp.sentRounds or 0) < (rp.totalRounds or 12) and absMin >= (rp.nextDropAt or 0) then
            local pkt = RedPacketGroup.DropPacket(s, rng, not isViewingGroup)
            return pkt ~= nil
        end
        return false
    end

    -- 当前精力周期尚未触发过邀请时，开机后每半点按稳定哈希偶遇大佬爆神装发红包雨（不干扰主随机流）
    if (rp.status == "none" or rp.status == "dissolved")
        and (rp.invitedCycleId or 0) < (ab.energyCycleId or 1)
        and s.p1.hasEverBooted
        and not s.p1.sleeping
        and (s.day or 1) >= 2
        and ((s.minute or 0) % 60 == 15) then
        local h = ((s.day or 1) * 131 + (s.minute or 0) * 17 + (ab.energyCycleId or 1) * 53) % 100
        if h < 22 then
            RedPacketGroup.TriggerInvite(s, rng)
            return true
        end
    end
    return false
end

return RedPacketGroup
