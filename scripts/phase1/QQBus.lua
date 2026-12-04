-- ============================================================================
-- QQBus: 全局 QQ 消息总线与「全 NPC 亲密度达标加好友」触发中枢
--   * 打手完工 / 催薪 / 复盘结果、私人老板与派单中介反馈、市场行情提醒、
--     老王/小刘/豹哥/苏晚晴任务反馈统一沉淀到 QQ 聊天时间线并点亮未读红点
--   * 任意 NPC / 苏晚晴 / 24 位网吧常客好感（亲密度）达到门槛即可发来 QQ 好友申请
-- ============================================================================
local State = require("core/State")
local Audio = require("core/AudioService")

local QQBus = {}

QQBus.FRIEND_TRUST_GATE = 25
QQBus.MAX_LOG = 12

function QQBus.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.phoneLogs = s.p1.phoneLogs or {}
    s.p1.patronFriends = s.p1.patronFriends or {}
    s.p1.qqUnreadCrew = s.p1.qqUnreadCrew or {}
    return s.p1
end

function QQBus.GetPatronState(s, patronId)
    local p1 = QQBus.Ensure(s)
    if not p1 or not patronId then return nil end
    local pf = p1.patronFriends[patronId]
    if not pf then
        pf = {
            added = false,
            requestPending = false,
            unread = false,
            chattedDay = 0,
            treatedDay = 0,
        }
        p1.patronFriends[patronId] = pf
    end
    return pf
end

function QQBus.AppendLog(s, logKey, from, text)
    local p1 = QQBus.Ensure(s)
    if not p1 or not logKey or not text then return end
    local logs = p1.phoneLogs[logKey]
    if not logs then
        logs = {}
        p1.phoneLogs[logKey] = logs
    end
    logs[#logs + 1] = { from = from or "npc", text = tostring(text) }
    while #logs > QQBus.MAX_LOG do table.remove(logs, 1) end
    return logs
end

function QQBus.PushNpc(s, npcId, text, opts)
    if not s or not s.p1 or not npcId or not text then return false end
    opts = opts or {}
    local st = s.npcs and s.npcs[npcId]
    if st and (st.added or opts.allowPending) then
        st.unread = true
    end
    QQBus.AppendLog(s, npcId, opts.from or "npc", text)
    if opts.toastShort then
        local who = opts.name or npcId
        State.Toast("QQ消息【" .. who .. "】：" .. opts.toastShort)
    end
    if opts.sound then Audio.Play("wb_phone") end
    return true
end

function QQBus.PushCrew(s, memberId, memberName, text, opts)
    local p1 = QQBus.Ensure(s)
    if not p1 or not memberId or not text then return false end
    opts = opts or {}
    QQBus.AppendLog(s, "crew_" .. tostring(memberId), opts.from or "npc", text)
    if not opts.silentUnread then
        p1.qqUnreadCrew[tostring(memberId)] = true
    end
    if opts.toastShort then
        State.Toast("QQ消息【" .. (memberName or tostring(memberId)) .. "】：" .. opts.toastShort)
    end
    if opts.sound then Audio.Play("wb_phone") end
    return true
end

function QQBus.PushPatron(s, patronId, patronName, text, opts)
    if not s or not s.p1 or not patronId or not text then return false end
    opts = opts or {}
    if patronId == "laoli" then
        return QQBus.PushNpc(s, "laoli", text, {
            from = opts.from, name = patronName or "老李", toastShort = opts.toastShort,
            sound = opts.sound, allowPending = opts.force,
        })
    end
    local pf = QQBus.GetPatronState(s, patronId)
    if not pf then return false end
    if not pf.added and not opts.force then return false end
    QQBus.AppendLog(s, "patron_" .. tostring(patronId), opts.from or "npc", text)
    if not opts.silentUnread then
        pf.unread = true
    end
    if opts.toastShort then
        State.Toast("QQ消息【" .. (patronName or tostring(patronId)) .. "】：" .. opts.toastShort)
    end
    if opts.sound then Audio.Play("wb_phone") end
    return true
end

function QQBus.MarkCrewRead(s, memberId)
    local p1 = QQBus.Ensure(s)
    if not p1 or not memberId then return end
    p1.qqUnreadCrew[tostring(memberId)] = false
end

function QQBus.IsCrewUnread(s, memberId)
    local p1 = s and s.p1
    return p1 ~= nil and p1.qqUnreadCrew ~= nil and p1.qqUnreadCrew[tostring(memberId)] == true
end

function QQBus.MarkPatronRead(s, patronId)
    local pf = (s and s.p1 and s.p1.patronFriends and patronId) and s.p1.patronFriends[patronId] or nil
    if pf then pf.unread = false end
end

function QQBus.HasAnyUnread(s)
    local p1 = s and s.p1
    if not p1 then return false end
    for _, v in pairs(p1.qqUnreadCrew or {}) do
        if v == true then return true end
    end
    for _, pf in pairs(p1.patronFriends or {}) do
        if pf.unread == true or (pf.requestPending == true and not pf.added) then
            return true
        end
    end
    return false
end

function QQBus.CheckPatronFriendUnlocks(s, CrewMod, NpcsMod)
    if not s or s.phase ~= 1 or not s.p1 then return 0, nil end
    if (s.tutorialStep or 0) > 0 and (s.day or 1) == 1 and not s.p1.hasEverBooted then
        return 0, nil
    end
    QQBus.Ensure(s)

    local unlocked = 0
    local firstName = nil

    -- 1) 网吧前台 苏晚晴（亲密度 >= 25）
    local sqTrust = (s.p1.suwanqing and s.p1.suwanqing.trust) or 0
    if sqTrust >= QQBus.FRIEND_TRUST_GATE then
        local pf = QQBus.GetPatronState(s, "suwanqing")
        if pf and not pf.added and not pf.requestPending then
            pf.requestPending = true
            pf.unread = true
            unlocked = unlocked + 1
            firstName = firstName or ((NpcsMod and NpcsMod.SUWANQING and NpcsMod.SUWANQING.name) or "苏晚晴")
        end
    end

    -- 2) 24 位网吧熟人/访客（亲密度 >= 25）
    if CrewMod and CrewMod.ROSTER then
        for _, p in ipairs(CrewMod.ROSTER) do
            if p.id == "laoli" then
                local tr = CrewMod.GetCandidateTrust(s, p)
                local st = s.npcs and s.npcs.laoli
                if tr >= QQBus.FRIEND_TRUST_GATE and st and not st.added and not st.requestPending then
                    st.requestPending = true
                    st.unread = true
                    unlocked = unlocked + 1
                    firstName = firstName or p.name
                end
            else
                local pf = QQBus.GetPatronState(s, p.id)
                local hired = CrewMod.GetMember(s, p.id) ~= nil
                if hired then
                    if pf then
                        pf.added = true
                        pf.requestPending = false
                    end
                elseif pf and not pf.added and not pf.requestPending then
                    local tr = CrewMod.GetCandidateTrust(s, p)
                    if tr >= QQBus.FRIEND_TRUST_GATE then
                        pf.requestPending = true
                        pf.unread = true
                        unlocked = unlocked + 1
                        firstName = firstName or p.name
                    end
                end
            end
        end
    end

    return unlocked, firstName
end

function QQBus.AcceptPatronFriend(s, patronId, CrewMod, NpcsMod)
    if not s or not s.p1 or not patronId then return false end
    if patronId == "laoli" then return false end
    local pf = QQBus.GetPatronState(s, patronId)
    if not pf then return false end
    if pf.added then return true end

    pf.added = true
    pf.requestPending = false
    pf.unread = false

    local name = patronId
    if patronId == "suwanqing" then
        name = (NpcsMod and NpcsMod.SUWANQING and NpcsMod.SUWANQING.name) or "苏晚晴"
        QQBus.AppendLog(s, "patron_suwanqing", "sys", "你已通过苏晚晴的好友验证，现在可以在线聊近况或请喝奶茶了")
        QQBus.AppendLog(s, "patron_suwanqing", "npc", "「刚忙完收银台就加上你了！半夜饿了困了直接在QQ喊我一声，泡面热茶都给你留着呢。」")
    elseif CrewMod then
        local p = CrewMod.GetRosterPerson and CrewMod.GetRosterPerson(patronId)
        if p then
            name = p.name
            QQBus.AppendLog(s, "patron_" .. p.id, "sys", string.format("你已添加【%s】为QQ好友（%s · %s）", p.name, p.seatLabel or "极速网吧", p.specialtyName or "专精搬砖"))
            QQBus.AppendLog(s, "patron_" .. p.id, "npc", string.format("「哈哈加上了！我是%s的%s，拿手《%s》，以后QQ上常联系，混极熟了咱直接组班子打高价单！」", p.seatLabel or "大厅", p.name, p.specialtyName or "代肝"))
        end
    end

    Audio.Play("wb_bigdrop")
    State.Toast("已添加【" .. name .. "】为QQ好友！")
    State.AddLog(s, "QQ通过熟人好友申请：" .. name)
    State.Bump(s)
    return true
end

function QQBus.GetPendingPatrons(s, CrewMod, NpcsMod)
    local out = {}
    if not s or not s.p1 or not s.p1.patronFriends then return out end
    local sqPf = s.p1.patronFriends.suwanqing
    if sqPf and sqPf.requestPending and not sqPf.added then
        local sqCfg = NpcsMod and NpcsMod.SUWANQING
        out[#out + 1] = {
            id = "suwanqing",
            name = (sqCfg and sqCfg.name) or "苏晚晴",
            role = (sqCfg and sqCfg.role) or "极速网吧前台",
            portrait = "ui_hd/portraits/npc_suwanqing.png",
            trust = (s.p1.suwanqing and s.p1.suwanqing.trust) or 18,
            requestFrom = "极速网吧前台收银处",
            requestMsg = "看你每天都在机位拼命搬砖挺照顾生意的，加个QQ方便有事喊我！",
            isSuWanqing = true,
        }
    end
    if CrewMod and CrewMod.ROSTER then
        for _, p in ipairs(CrewMod.ROSTER) do
            if p.id ~= "laoli" then
                local pf = s.p1.patronFriends[p.id]
                if pf and pf.requestPending and not pf.added and not CrewMod.GetMember(s, p.id) then
                    out[#out + 1] = {
                        id = p.id,
                        name = p.name,
                        role = (p.seatLabel or "网吧") .. " · " .. (p.specialtyName or "熟客"),
                        portrait = p.portrait,
                        trust = CrewMod.GetCandidateTrust(s, p),
                        requestFrom = (p.seatLabel or "极速网吧") .. "邻桌熟客",
                        requestMsg = string.format("跟你混熟啦！加个QQ以后常在QQ聊天攒好感，攒够就进你小队干单！"),
                        isSuWanqing = false,
                    }
                end
            end
        end
    end
    return out
end

function QQBus.GetAddedPatrons(s, CrewMod, NpcsMod)
    local out = {}
    if not s or not s.p1 or not s.p1.patronFriends then return out end
    local sqPf = s.p1.patronFriends.suwanqing
    if sqPf and sqPf.added then
        local sqCfg = NpcsMod and NpcsMod.SUWANQING
        out[#out + 1] = {
            id = "suwanqing",
            name = (sqCfg and sqCfg.name) or "苏晚晴",
            role = (sqCfg and sqCfg.role) or "极速网吧前台 · 吧台主管",
            portrait = "ui_hd/portraits/npc_suwanqing.png",
            trust = (s.p1.suwanqing and s.p1.suwanqing.trust) or 18,
            unread = sqPf.unread == true,
            isSuWanqing = true,
        }
    end
    if CrewMod and CrewMod.ROSTER then
        local peers = {}
        for _, p in ipairs(CrewMod.ROSTER) do
            if p.id ~= "laoli" and not CrewMod.GetMember(s, p.id) then
                local pf = s.p1.patronFriends[p.id]
                if pf and pf.added then
                    peers[#peers + 1] = {
                        id = p.id,
                        name = p.name,
                        role = (p.seatLabel or "网吧") .. " · " .. (p.specialtyName or "熟客"),
                        portrait = p.portrait,
                        trust = CrewMod.GetCandidateTrust(s, p),
                        unread = pf.unread == true,
                        isSuWanqing = false,
                        person = p,
                    }
                end
            end
        end
        table.sort(peers, function(a, b)
            if a.unread ~= b.unread then return a.unread end
            return (a.trust or 0) > (b.trust or 0)
        end)
        for _, item in ipairs(peers) do out[#out + 1] = item end
    end
    return out
end

return QQBus
