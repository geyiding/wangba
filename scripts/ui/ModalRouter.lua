-- ============================================================================
-- ModalRouter: 连接一/二阶段 HUD 入口与 ModalGrid / NarrativeModals / SystemModals
-- ============================================================================
local GameEngine = require("core/GameEngine")
local State = require("core/State")
local Seats = require("config/Seats")
local Items = require("config/Items")
local Games = require("config/Games")
local SleepCfg = require("config/Sleep")
local Npcs = require("config/Npcs")
local Chapters = require("config/Chapters")
local P2Data = require("config/Phase2Data")
local Needs = require("phase1/Needs")
local Work = require("phase1/Work")
local CafeSim = require("phase2/CafeSim")
local Expansion = require("phase2/Expansion")
local ModalGrid = require("ui/ModalGrid")
local NarrativeModals = require("ui/NarrativeModals")
local SystemModals = require("ui/SystemModals")
local PcDesktopModal = require("ui/PcDesktopModal")
local ReceptionModal = require("ui/ReceptionModal")
local SocialModal = require("ui/SocialModal")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local ModalRouter = {}

local onUiDirtyCb = nil
function ModalRouter.SetDirtyCallback(cb)
    onUiDirtyCb = cb
end
local function markDirty()
    if onUiDirtyCb then onUiDirtyCb() end
end

-- ---------------------------------------------------------------------------
-- 第一阶段面板
-- ---------------------------------------------------------------------------
function ModalRouter.OpenWork()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    PcDesktopModal.Open()
end

function ModalRouter.OpenReception(tabIdx)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    ReceptionModal.Open(tabIdx or 1)
end

function ModalRouter.OpenSocial()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    SocialModal.Open()
end

function ModalRouter.OpenBar(defaultTab)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    if defaultTab == nil or defaultTab == 1 then
        ReceptionModal.Open(1)
        return
    end
    ModalGrid.Open({
        title = "吃喝与外设",
        tabIdx = defaultTab or 1,
        tabs = {
            {
                label = "吧台",
                items = function()
                    local out = {}
                    for _, it in ipairs(Items.BAR) do
                        out[#out + 1] = {
                            kind = "bar", cfg = it, icon = it.icon, name = it.name,
                            num = "¥" .. tostring(it.price), fx = Needs.FormatFx(it.fx),
                            desc = it.desc, action = "买 ¥" .. tostring(it.price),
                            disabled = s.cash < it.price,
                        }
                    end
                    return out
                end,
            },
            {
                label = "便利店",
                items = function()
                    local out = {}
                    for _, it in ipairs(Items.STORE) do
                        out[#out + 1] = {
                            kind = "store", cfg = it, icon = it.icon, name = it.name,
                            num = "¥" .. tostring(it.price), fx = Needs.FormatFx(it.fx),
                            desc = it.desc, action = "跑腿买",
                            disabled = s.cash < it.price,
                        }
                    end
                    return out
                end,
            },
            {
                label = "闲鱼外设",
                items = function()
                    local out = {}
                    for _, g in ipairs(Items.GEAR) do
                        local owned = s.p1.gear[g.id]
                        local locked = s.chapter < (g.minCh or 1)
                        out[#out + 1] = {
                            kind = "gear", cfg = g, icon = g.icon, name = g.name,
                            num = owned and "已拥有" or ("¥" .. g.price),
                            fx = owned and "永久生效" or (locked and ("Ch" .. g.minCh .. "解锁") or "二手精品"),
                            desc = g.desc, action = owned and "已装备" or ("买 ¥" .. g.price),
                            disabled = owned or locked or s.cash < g.price,
                        }
                    end
                    return out
                end,
            },
        },
        onConfirm = function(_, sel)
            if sel.kind == "bar" then GameEngine.BuyItem(sel.cfg, false)
            elseif sel.kind == "store" then GameEngine.BuyItem(sel.cfg, true)
            elseif sel.kind == "gear" then Needs.BuyGear(s, sel.cfg) end
            markDirty()
            return true
        end,
    })
end

function ModalRouter.OpenSeat()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    ReceptionModal.Open(2)
end

function ModalRouter.OpenSleep()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    ReceptionModal.Open(3)
end

function ModalRouter.OpenOut()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    ModalGrid.Open({
        title = "出门办事",
        subtitle = "离座省钱打工、买日结或租城中村单间",
        items = function()
            local out = {
                { key = "store", icon = "ui_hd/icons/nav_shop.png", name = "楼下便利店", num = "省钱", fx = "离座20分", desc = "买便宜泡面、早点包子豆浆与红牛。", action = "进便利店" },
                { key = "gear",  icon = "ui_hd/icons/game_raid.png", name = "闲鱼外设", num = "淘货", fx = "永久增益", desc = "淘二手高刷鼠键、降噪耳机与护腰垫。", action = "逛闲鱼" },
                { key = "room",  icon = "ui_hd/icons/nav_sleep.png", name = "城中村单间", num = s.p1.hasHome and "已租" or "¥600", fx = "月租房/工作室", desc = "租下握手楼单间安顿下来，后续可改造为打金小工作室！", action = s.p1.hasHome and "进工作室" or "租下 ¥600", disabled = (not s.p1.hasHome and (s.cash < 600 or s.chapter < 2)) },
            }
            for _, dj in ipairs(Games.DAY_JOBS) do
                out[#out + 1] = {
                    key = "job_" .. dj.id, jobId = dj.id, icon = "ui_hd/icons/cash.png", name = dj.name,
                    num = "+¥" .. dj.pay, fx = dj.hours .. "小时日结", desc = dj.desc,
                    action = (s.p1.dayJobDoneDay == s.day) and "今日已接" or ("去干 +¥" .. dj.pay),
                    disabled = (s.p1.dayJobDoneDay == s.day),
                }
            end
            return out
        end,
        onConfirm = function(_, sel)
            if sel.key == "store" then ModalRouter.OpenBar(2); return true
            elseif sel.key == "gear" then ModalRouter.OpenBar(3); return true
            elseif sel.key == "room" then
                if s.p1.hasHome then ModalGrid.Close(); NarrativeModals.OpenStudio(); return false end
                Needs.RentRoom(s); markDirty(); return true
            elseif sel.jobId then
                Work.DoDayJob(s, sel.jobId, function(hrs) GameEngine.AdvanceMinutes(hrs * 60) end)
                markDirty()
                return false
            end
            return false
        end,
    })
end

function ModalRouter.OpenPhone()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    ModalGrid.Open({
        title = "手机联系人",
        subtitle = "维系老王、小刘、阿彪和老妈的关系，关键时刻能帮大忙",
        items = function()
            local out = {}
            for _, nid in ipairs(Npcs.ORDER) do
                local cfg = Npcs.Get(nid)
                local st = s.npcs[nid] or { trust = 10 }
                out[#out + 1] = {
                    id = nid, icon = cfg.portrait, name = cfg.name,
                    num = (st.unread and "新消息" or ("好感" .. math.floor(st.trust))),
                    fx = cfg.role, desc = cfg.desc,
                    action = (nid == "mom") and "给妈打¥200" or "联系聊聊",
                }
            end
            return out
        end,
        onConfirm = function(_, sel)
            local st = s.npcs[sel.id]
            if st then st.unread = false end
            if sel.id == "mom" then
                if s.cash >= 200 then
                    s.cash = s.cash - 200
                    s.p1.totalSentMom = (s.p1.totalSentMom or 0) + 200
                    st.trust = State.Clamp((st.trust or 50) + 15)
                    s.p1.st.mo = State.Clamp(s.p1.st.mo + 18)
                    Audio.Play("wb_cash")
                    State.Toast("给妈转了 ¥200，心情+18，家里安心了")
                else
                    st.trust = State.Clamp((st.trust or 50) + 2)
                    State.Toast("和妈视频报了平安，妈妈叮嘱记得好好吃饭")
                end
            elseif sel.id == "laowang" and s.chapter >= 4 then
                ModalGrid.Close(); NarrativeModals.OpenPanDian(); return false
            else
                st.trust = State.Clamp((st.trust or 10) + 3)
                State.Toast("跟" .. sel.name .. "寒暄了几句（好感+3）")
            end
            markDirty()
            return true
        end,
    })
end

function ModalRouter.OpenNightAsk()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    local seat = Seats.Get(s.p1.seat)
    local cost = math.floor(seat.night * (s.p1.regularBonus and 0.85 or 1.0))
    ModalGrid.Open({
        title = "23:00 包夜提醒",
        subtitle = "前台苏晚晴走过来敲敲桌子：现在包夜还是继续按小时算？",
        noClose = true,
        secText = "按小时算",
        items = {
            {
                icon = "ui_hd/portraits/npc_suwanqing.png", name = "包夜至8点",
                num = "¥" .. cost, fx = seat.name .. " · 省一截网费",
                desc = string.format("现在找晚晴办理 %s 包夜只需 ¥%d，到明早 08:00 前不再按小时扣费。", seat.name, cost),
                action = "包夜 ¥" .. cost, disabled = s.cash < cost,
            },
        },
        onSecondary = function() GameEngine.AnswerNight(false); markDirty(); return false end,
        onConfirm = function() GameEngine.AnswerNight(true); markDirty(); return false end,
    })
end

function ModalRouter.OpenStudioOrPanDian()
    local s = GameEngine.state
    if not s then return end
    if s.chapter >= 4 or s.pandian.unlocked then
        NarrativeModals.OpenPanDian()
    elseif s.studio.unlocked or s.chapter >= 3 then
        NarrativeModals.OpenStudio()
    else
        State.Toast("攒够 ¥4,500 或在「出门」租下城中村单间后解锁工作室")
    end
end

function ModalRouter.OpenChapterGoal()
    local s = GameEngine.state
    if not s then return end
    local ch = Chapters.Get(s.chapter)
    State.Toast(ch.code .. " " .. ch.title .. "：" .. ch.goalText)
end

-- ---------------------------------------------------------------------------
-- 第二阶段面板
-- ---------------------------------------------------------------------------
function ModalRouter.OpenManage(defaultTab)
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    ModalGrid.Open({
        title = "网吧经营管理",
        tabIdx = defaultTab or 1,
        tabs = {
            {
                label = "日常经营",
                items = {
                    { key = "price", icon = "ui_hd/icons/cash.png", name = "分时定价", num = "调价", fx = "大厅/电竞/包厢", desc = "按白天、晚上、包夜三档调节各区价格并查看遗产政策。", action = "调整价格" },
                    { key = "report", icon = "ui_hd/icons/market.png", name = "营业日报", num = "账本", fx = "流水与负债", desc = "查看昨日座费、水吧毛利、成本与会员余额负债。", action = "查看日报" },
                    { key = "toggle_biz", icon = "ui_hd/icons/nav_work.png", name = s.p2.stage == "prep" and "开门营业" or "营业状态", num = s.p2.stage == "prep" and "待开" or "营业中", fx = "推进一天", desc = "确认好价格、货架和人员后即可开门迎客。", action = s.p2.stage == "prep" and "立即营业" or "暂停/继续" },
                },
            },
            {
                label = "Ch8 扩张",
                items = function()
                    local out = {}
                    local ex = s.p2.expansion
                    for _, item in ipairs(P2Data.EXPANSIONS) do
                        local statusTxt = UITheme.FormatCash(item.cost)
                        local dis = (s.chapter < 7 and s.p2.level < 4) or (s.cash < item.cost)
                        if item.id == "branch" then
                            statusTxt = ex.branches .. "/5家"
                            if ex.branches >= 5 then dis = true end
                        elseif item.id == "hotel" and ex.esportsHotel then statusTxt = "已建成"; dis = true
                        elseif item.id == "studio_b" and ex.studioBranch then statusTxt = "已并网"; dis = true
                        elseif item.id == "team" and ex.esportsTeam then statusTxt = ex.teamWins .. "/3冠"; dis = true end
                        out[#out + 1] = {
                            key = "exp_" .. item.id, expId = item.id, icon = item.icon, name = item.name,
                            num = statusTxt, fx = "目标冲刺结局", desc = item.desc,
                            action = (item.id == "team" and ex.esportsTeam) and "已组建" or ("投入 " .. UITheme.FormatCash(item.cost)),
                            disabled = dis,
                        }
                    end
                    if ex.esportsTeam then
                        out[#out + 1] = {
                            key = "play_tourney", icon = "ui_hd/icons/achieve.png", name = "出征城市赛",
                            num = ex.teamWins .. "/3冠", fx = "夺3冠成战队老板", desc = "花 ¥1,500 参赛经费带队打城市赛！",
                            action = "出战 ¥1500", disabled = s.cash < 1500,
                        }
                    end
                    return out
                end,
            },
        },
        onConfirm = function(_, sel)
            if sel.key == "price" then ModalGrid.Close(); NarrativeModals.OpenPricing(); return false
            elseif sel.key == "report" then ModalGrid.Close(); NarrativeModals.OpenDailyReport(); return false
            elseif sel.key == "toggle_biz" then
                if s.p2.stage == "prep" then CafeSim.StartDay(s)
                elseif s.p2.stage == "running" then GameEngine.TogglePause()
                elseif s.p2.stage == "report" then s.p2.stage = "prep"; s.p2.minute = 9 * 60 end
                markDirty(); return false
            elseif sel.expId then
                Expansion.Buy(s, sel.expId); markDirty(); return true
            elseif sel.key == "play_tourney" then
                if s.cash >= 1500 then
                    s.cash = s.cash - 1500
                    Expansion.PlayTournament(s, GameEngine.rng)
                    markDirty()
                end
                return true
            end
            return false
        end,
    })
end

function ModalRouter.OpenUpgrade()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    ModalGrid.Open({
        title = "硬件与分区改造",
        tabs = {
            {
                label = "硬件升级",
                items = function()
                    local out = {}
                    for _, u in ipairs(P2Data.UPGRADES) do
                        local cur = s.p2.upgrades[u.key] or 0
                        local maxed = cur >= u.maxLv
                        local cost = maxed and 0 or (u.costs[cur + 1] or 99999)
                        out[#out + 1] = {
                            kind = "upg", key = u.key, icon = u.icon, name = u.name,
                            num = maxed and "满级" or UITheme.FormatCash(cost),
                            fx = "当前：" .. (u.labels[cur] or u.labels[1] or "基础"),
                            desc = u.desc, action = maxed and "已满级" or ("升级 " .. UITheme.FormatCash(cost)),
                            disabled = maxed or s.cash < cost,
                        }
                    end
                    return out
                end,
            },
            {
                label = "分区改造",
                items = function()
                    local out = {}
                    for _, z in ipairs(P2Data.ZONES) do
                        local built = s.p2.zones[z.key]
                        out[#out + 1] = {
                            kind = "zone", key = z.key, icon = z.icon, name = z.name,
                            num = built and "已建成" or UITheme.FormatCash(z.cost),
                            fx = z.capBonus > 0 and ("+" .. z.capBonus .. "座") or "高毛利/客流加成",
                            desc = z.desc, action = built and "已建成" or ("扩建 " .. UITheme.FormatCash(z.cost)),
                            disabled = built or s.cash < z.cost,
                        }
                    end
                    return out
                end,
            },
        },
        onConfirm = function(_, sel)
            if sel.kind == "upg" then CafeSim.BuyUpgrade(s, sel.key)
            else CafeSim.UnlockZone(s, sel.key) end
            markDirty()
            return true
        end,
    })
end

function ModalRouter.OpenStaff()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    ModalGrid.Open({
        title = "网管与员工管理",
        subtitle = function() return string.format("当前在岗 %d 人（日薪自动在打烊时扣除）", #s.p2.staff) end,
        items = function()
            local hiredMap = {}
            for _, st in ipairs(s.p2.staff) do hiredMap[st.id] = st end
            local out = {}
            for _, c in ipairs(P2Data.STAFF_CANDIDATES) do
                local hired = hiredMap[c.id] ~= nil
                out[#out + 1] = {
                    id = c.id, hired = hired, icon = c.icon, name = c.name,
                    num = hired and "在岗" or ("¥" .. c.wage .. "/日"),
                    fx = c.role .. " · 能力" .. c.skill,
                    desc = c.desc, action = hired and "解聘" or ("聘用(¥" .. (c.wage * 2) .. ")"),
                    disabled = (not hired) and (s.cash < c.wage * 2),
                }
            end
            return out
        end,
        onConfirm = function(_, sel)
            if sel.hired then CafeSim.FireStaff(s, sel.id) else CafeSim.HireStaff(s, sel.id) end
            markDirty()
            return true
        end,
    })
end

function ModalRouter.OpenMarketing()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    ModalGrid.Open({
        title = "宣传授权与运营活动",
        subtitle = function()
            return s.p2.licensed and ("正版授权生效中（剩" .. (s.p2.licenseDays or 0) .. "天）") or "尚未购置正版授权，留意版权巡查"
        end,
        items = function()
            local out = {}
            for _, m in ipairs(P2Data.MARKETING) do
                out[#out + 1] = {
                    id = m.id, icon = m.icon, name = m.name,
                    num = m.cost > 0 and UITheme.FormatCash(m.cost) or "吸储现金",
                    fx = "持续 " .. m.days .. " 天", desc = m.desc,
                    action = m.cost > 0 and ("投入 " .. UITheme.FormatCash(m.cost)) or "立刻开启",
                    disabled = m.cost > 0 and s.cash < m.cost,
                }
            end
            return out
        end,
        onConfirm = function(_, sel)
            CafeSim.RunMarketing(s, sel.id); markDirty(); return true
        end,
    })
end

function ModalRouter.OpenShop()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    ModalGrid.Open({
        title = "水吧批发进货",
        subtitle = "水吧是网吧毛利最高的部分，断货会少赚大笔外快",
        items = function()
            local out = {}
            for _, g in ipairs(P2Data.BAR_GOODS) do
                local stock = s.p2.barStock[g.key] or 0
                out[#out + 1] = {
                    key = g.key, icon = g.icon, name = g.name,
                    num = "存 " .. stock, fx = string.format("进¥%d/%d份 · 售¥%.1f", g.cost, g.batch, g.sell),
                    desc = g.desc, action = "补货 ¥" .. g.cost, disabled = s.cash < g.cost,
                }
            end
            return out
        end,
        onConfirm = function(_, sel)
            CafeSim.RestockBar(s, sel.key); markDirty(); return true
        end,
    })
end

function ModalRouter.OpenCheckin()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    ModalGrid.Open({
        title = "7日营业补给签到",
        subtitle = function()
            return (s.p2.checkinDay == s.day) and "今日已领取补给，明天继续" or "每日签到可领经营启动资金与口碑加成"
        end,
        items = function()
            local out = {}
            local curDay = (s.p2.checkinStreak or 0) % 7 + 1
            for _, rw in ipairs(P2Data.CHECKIN_REWARDS) do
                local isToday = (rw.day == curDay) and (s.p2.checkinDay ~= s.day)
                local claimed = (rw.day <= (s.p2.checkinStreak or 0)) and not isToday
                out[#out + 1] = {
                    icon = "ui_hd/icons/checkin.png", name = "第" .. rw.day .. "天",
                    num = claimed and "已领" or ("+¥" .. rw.cash),
                    fx = rw.label, desc = rw.rep and ("额外提升口碑 +" .. rw.rep .. "★") or "稳定补贴门店现金流",
                    action = isToday and "立即签到" or (claimed and "已领取" or "未到日期"),
                    disabled = not isToday,
                }
            end
            return out
        end,
        onConfirm = function()
            CafeSim.ClaimCheckin(s); markDirty(); return true
        end,
    })
end

function ModalRouter.OpenAchieve()
    local s = GameEngine.state
    if not s then return end
    ModalGrid.Open({
        title = "网吧成就陈列室",
        subtitle = "记录从大厅挂壁到网吧老板的每一步勋章",
        items = function()
            local out = {}
            for _, a in ipairs(P2Data.ACHIEVEMENTS) do
                local got = s.achievements[a.id]
                out[#out + 1] = {
                    icon = "ui_hd/icons/achieve.png", name = a.name,
                    num = got and "已达成" or "未解锁", fx = got and "荣耀印记" or "继续努力",
                    desc = a.desc, action = "知道了", disabled = not got,
                }
            end
            return out
        end,
        onConfirm = function() return false end,
    })
end

function ModalRouter.OpenComplaints()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    ModalGrid.Open({
        title = "待处理顾客投诉",
        emptyText = "当前店内气氛融洽，暂无未处理顾客投诉！",
        items = function()
            local out = {}
            for i, c in ipairs(s.p2.daily.complaints or {}) do
                out[#out + 1] = {
                    idx = i, icon = "ui_hd/icons/complaint.png", name = c.title,
                    num = "¥" .. (c.fixCost or 30), fx = "不处理打烊掉口碑",
                    desc = "客人对「" .. c.title .. "」表示不满，赔礼安抚并现场整改可转危为安。",
                    action = "赔礼处理",
                }
            end
            return out
        end,
        onConfirm = function(_, sel)
            CafeSim.ResolveComplaint(s, sel.idx); markDirty(); return true
        end,
    })
end

return ModalRouter
