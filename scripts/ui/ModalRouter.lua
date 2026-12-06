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
local PhoneModal = require("ui/PhoneModal")
local CrewModal = require("ui/CrewModal")
local OrderModal = require("ui/OrderModal")
local SidePlayModal = require("ui/SidePlayModal")
local SkillModal = require("ui/SkillModal")
local BrowserModal = require("ui/BrowserModal")
local BossOpsModal = require("ui/BossOpsModal")
local RivalWarModal = require("ui/RivalWarModal")
local EsportsMatchModal = require("ui/EsportsMatchModal")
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
    if s.p1 and s.p1.mustRest and not s.p1.sleeping then
        NarrativeModals.OpenRestPrompt()
        return
    end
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
    CrewModal.Open("map")
end

function ModalRouter.OpenGear()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    ModalGrid.Open({
        title = "闲鱼二手外设",
        subtitle = "一次淘货永久加成（无阶段门槛，攒够钱就能买）",
        items = function()
            local out = {}
            for _, g in ipairs(Items.GEAR) do
                local owned = s.p1.gear[g.id]
                local price = Needs.GetGearPrice(s, g)
                local hasDisc = (not owned) and (s.p1.phoneBuffs and s.p1.phoneBuffs.gearDiscount)
                out[#out + 1] = {
                    kind = "gear", cfg = g, icon = g.icon, name = g.name,
                    num = owned and "已拥有" or (hasDisc and ("85折¥" .. price) or ("¥" .. price)),
                    fx = owned and "永久生效" or (hasDisc and "老李内部85折" or "永久增益"),
                    desc = g.desc, action = owned and "已装备" or ("买 ¥" .. price),
                    disabled = owned or s.cash < price,
                }
            end
            return out
        end,
        onConfirm = function(_, sel)
            if sel.kind == "gear" then Needs.BuyGear(s, sel.cfg) end
            markDirty()
            return true
        end,
    })
end

function ModalRouter.OpenBar(defaultTab)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    if defaultTab == 3 then
        ModalRouter.OpenGear()
        return
    end
    ReceptionModal.Open(1)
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
        subtitle = "二手捡漏砍价 · 夜场水友赛 · 外设淘货 · 日结零工",
        items = function()
            local out = {
                { key = "flips", icon = "ui_hd/phone_apps/app_xianyu.png", name = "手机闲鱼", num = "淘货/情报", fx = "倒卖+外设自用", desc = "手机淘二手外设提效或翻新倒卖", action = "打开闲鱼" },
                { key = "tourn", icon = "ui_hd/icons/achieve.png", name = "夜场水友赛", num = "¥25报名", fx = "3轮夺冠赢¥210", desc = "挑赛道选战术过3轮淘汰赛，随时领奖见好就收。", action = "报名参赛" },
                { key = "gear",  icon = "ui_hd/gear/gear_keyboard.png", name = "闲鱼外设", num = "淘货", fx = "永久增益", desc = "淘二手高刷鼠标、降噪耳机、护腰垫与多开盒子。", action = "逛闲鱼" },
                { key = "room",  icon = "ui_hd/icons/nav_sleep.png", name = "城中村单间", num = s.p1.hasHome and "已租" or "¥600", fx = "安家休息免丢物", desc = "花 ¥600 租下握手楼单间安顿下来，睡醒满卫生心情。", action = s.p1.hasHome and "已租单间" or "租下 ¥600", disabled = s.p1.hasHome or (s.cash < 600) },
            }
            for _, dj in ipairs(Games.DAY_JOBS) do
                local okJob, jobReason = Work.CheckDayJob(s, dj)
                local doneToday = (s.p1.dayJobDoneDay == s.day)
                local numTxt = doneToday and "今日已接" or (okJob and ("+¥" .. dj.pay) or "状态不足")
                local actTxt = doneToday and "今日已接" or (okJob and ("去干+¥" .. dj.pay) or "状态不足")
                out[#out + 1] = {
                    key = "job_" .. dj.id, jobId = dj.id, icon = "ui_hd/icons/cash.png", name = dj.name,
                    num = numTxt,
                    numColor = okJob and UITheme.C.gold or UITheme.C.red,
                    fx = dj.hours .. "小时 · " .. (jobReason or ("需精" .. dj.minEn .. "/饱" .. dj.minFu .. "/健" .. dj.minHe)),
                    desc = dj.desc,
                    action = actTxt,
                    disabled = (not okJob),
                }
            end
            return out
        end,
        onConfirm = function(_, sel)
            if sel.key == "flips" then ModalGrid.Close(); PhoneModal.OpenApp("xianyu"); return false
            elseif sel.key == "tourn" then ModalGrid.Close(); SidePlayModal.OpenTournament(); return false
            elseif sel.key == "gear" then ModalRouter.OpenGear(); return true
            elseif sel.key == "room" then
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

function ModalRouter.OpenCrew()
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    CrewModal.Open("map")
end

function ModalRouter.OpenOrders(tab)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    PhoneModal.OpenApp("orders", tab)
end

function ModalRouter.OpenSkills(cat)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    SkillModal.Open(cat)
end

function ModalRouter.OpenBrowser(tabId)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    PhoneModal.OpenApp(tabId == "tieba" and "tieba" or "xianyu", tabId)
end

function ModalRouter.OpenPhone(appId)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    if appId then
        PhoneModal.OpenApp(appId)
    else
        PhoneModal.OpenHome()
    end
end

function ModalRouter.OpenNightAsk()
    NarrativeModals.OpenNightAsk()
end

function ModalRouter.OpenStudioOrPanDian()
    local s = GameEngine.state
    if not s then return end
    if s.chapter >= 4 or s.pandian.unlocked then
        NarrativeModals.OpenPanDian()
    else
        CrewModal.Open("studio")
    end
end

function ModalRouter.OpenChapterGoal()
    local s = GameEngine.state
    if not s then return end
    local assets = State.TotalAssets(s)
    if s.phase == 1 then
        if s.chapter >= 4 or (s.pandian and s.pandian.unlocked) then
            State.Toast("可找老王尽调谈价盘店，开启老板篇！")
        else
            State.Toast(string.format("总资产 ¥%.0f / ¥80,000 即可盘店", assets))
        end
    else
        State.Toast("经营极速网吧，冲刺连锁或传奇战队！")
    end
end

-- ---------------------------------------------------------------------------
-- 第二阶段面板
-- ---------------------------------------------------------------------------
function ModalRouter.OpenBossOps(tabIdx)
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    BossOpsModal.Open(tabIdx or 1)
end

function ModalRouter.OpenRivalWar()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    RivalWarModal.Open()
end

function ModalRouter.OpenEsportsMatch()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    EsportsMatchModal.Open()
end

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
                    { key = "price", icon = "ui_hd/icons/cash.png", name = "分时定价", num = "调价", fx = "大厅/电竞/包厢", desc = "调节白天/晚间/包夜各区收费", action = "调整价格" },
                    { key = "report", icon = "ui_hd/icons/market.png", name = "营业日报", num = "账本", fx = "流水与负债", desc = "查看昨日座费、水吧毛利与负债", action = "查看日报" },
                    { key = "toggle_biz", icon = "ui_hd/icons/nav_work.png", name = s.p2.stage == "prep" and "开门营业" or "营业状态", num = s.p2.stage == "prep" and "待开" or "营业中", fx = "推进一天", desc = "确认价格、货架和人员后开门迎客", action = s.p2.stage == "prep" and "立即营业" or "暂停/继续" },
                    { key = "boss_ops", icon = "gear/gear_box_gpu.png", name = "老板控制台", num = "盲盒/奇案", fx = "硬件与探案", desc = "开硬件盲盒、破网吧奇案、一键补货", action = "打开老板台" },
                    { key = "rival_war", icon = "ui_hd/icons/game_moba.png", name = "星耀商战", num = "反制/收购", fx = "击退对门抢客", desc = "反制1元价格战、压水军、收购星耀馆", action = "进入商战" },
                },
            },
            {
                label = "商业扩张",
                items = function()
                    local out = {}
                    local ex = s.p2.expansion
                    for _, item in ipairs(P2Data.EXPANSIONS) do
                        local realCost = Expansion.GetItemCost(s, item)
                        local statusTxt = UITheme.FormatCash(realCost)
                        local dis = (s.p2.level < 4) or (s.cash < realCost)
                        if item.id == "branch" then
                            statusTxt = ex.branches .. "/5家"
                            if ex.branches >= 5 then dis = true end
                        elseif item.id == "hotel" and ex.esportsHotel then statusTxt = "已建成"; dis = true
                        elseif item.id == "studio_b" and ex.studioBranch then statusTxt = "已并网"; dis = true
                        elseif item.id == "team" and ex.esportsTeam then statusTxt = ex.teamWins .. "/3冠"; dis = true end
                        out[#out + 1] = {
                            key = "exp_" .. item.id, expId = item.id, icon = item.icon, name = item.name,
                            num = statusTxt, fx = "目标冲刺结局", desc = item.desc,
                            action = (item.id == "team" and ex.esportsTeam) and "已组建" or ("投入 " .. UITheme.FormatCash(realCost)),
                            disabled = dis,
                        }
                    end
                    if ex.esportsTeam then
                        out[#out + 1] = {
                            key = "play_tourney", icon = "ui_hd/icons/achieve.png", name = "出征城市赛",
                            num = ex.teamWins .. "/3冠", fx = "夺3冠成战队老板", desc = "选战术看三局自动直播打城市赛！",
                            action = "进赛场", disabled = s.cash < 1500,
                        }
                    end
                    return out
                end,
            },
        },
        onConfirm = function(_, sel)
            if sel.key == "price" then ModalGrid.Close(); NarrativeModals.OpenPricing(); return false
            elseif sel.key == "report" then ModalGrid.Close(); NarrativeModals.OpenDailyReport(); return false
            elseif sel.key == "boss_ops" then ModalGrid.Close(); BossOpsModal.Open(1); return false
            elseif sel.key == "rival_war" then ModalGrid.Close(); RivalWarModal.Open(); return false
            elseif sel.key == "toggle_biz" then
                if s.p2.stage == "prep" then CafeSim.StartDay(s)
                elseif s.p2.stage == "running" then GameEngine.TogglePause()
                elseif s.p2.stage == "report" then s.p2.stage = "prep"; s.p2.minute = 9 * 60 end
                markDirty(); return false
            elseif sel.expId then
                Expansion.Buy(s, sel.expId); markDirty(); return true
            elseif sel.key == "play_tourney" then
                ModalGrid.Close()
                EsportsMatchModal.Open()
                return false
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
                local isFree = (c.id == "suwanqing_mgr" and s.p2.suwanqingRetained)
                local fee = isFree and 0 or (c.wage * 2)
                out[#out + 1] = {
                    id = c.id, hired = hired, icon = c.icon, name = c.name,
                    num = hired and (isFree and "留任·0薪" or "在岗") or (isFree and "0日薪(留任)" or ("¥" .. c.wage .. "/日")),
                    fx = c.role .. " · 能力" .. c.skill,
                    desc = c.desc, action = hired and "解聘" or (isFree and "免费上岗" or ("聘用(¥" .. fee .. ")")),
                    disabled = (not hired) and (s.cash < fee),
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
        subtitle = "一键9折补齐更省心，水吧毛利高",
        items = function()
            local canAuto = CafeSim.CanAutoRestock(s)
            local out = {
                {
                    kind = "restock_all", icon = "ui_hd/icons/nav_shop.png", name = "一键9折补齐",
                    num = "9折省10%", fx = "自动补足缺货品类",
                    desc = "一键按批发价9折补齐库存不满30的货架",
                    action = "一键补齐", disabled = false,
                },
                {
                    kind = "toggle_auto", icon = "ui_hd/icons/settings.png", name = "自动补货开关",
                    num = s.p2.autoRestock and "已开启" or "未开启",
                    fx = canAuto and "开门前低库存自动补" or "需主管或水吧妹解锁",
                    desc = "营业前若水吧快见底自动9折补齐",
                    action = s.p2.autoRestock and "关闭自动" or "开启自动",
                    disabled = not canAuto,
                },
            }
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
            if sel.kind == "restock_all" then
                CafeSim.RestockAll(s)
            elseif sel.kind == "toggle_auto" then
                CafeSim.ToggleAutoRestock(s)
            else
                CafeSim.RestockBar(s, sel.key)
            end
            markDirty(); return true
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
