-- ============================================================================
-- ModalRouter: 连接一/二阶段 HUD 入口与 ModalGrid / NarrativeModals / SystemModals
-- ============================================================================
local GameEngine = require("core/GameEngine")
local SaveService = require("core/SaveService")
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
local Collection = require("phase1/Collection")
local ItemMarket = require("phase1/ItemMarket")
local CafeSim = require("phase2/CafeSim")
local Season = require("core/GameSeason")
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
local TaskModal = require("ui/TaskModal")
local BrowserModal = require("ui/BrowserModal")
local BossOpsModal = require("ui/BossOpsModal")
local RivalWarModal = require("ui/RivalWarModal")
local EsportsMatchModal = require("ui/EsportsMatchModal")
local PanDianGoalModal = require("ui/PanDianGoalModal")
local ModalNav = require("ui/ModalNav")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local ModalRouter = {}

local onUiDirtyCb = nil
local onLeaderboardCb = nil
function ModalRouter.SetDirtyCallback(cb)
    onUiDirtyCb = cb
end
function ModalRouter.SetLeaderboardCallback(cb)
    onLeaderboardCb = cb
end
local function markDirty()
    if onUiDirtyCb then onUiDirtyCb() end
end

ModalRouter.TransferFinance = require("phase2/Finance").Transfer

function ModalRouter.OpenFinance()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    require("ui/FinancePanel").Open(markDirty)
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
        title = "南城电脑城",
        subtitle = "实体档口淘外设与自配主机，一次购入永久生效",
        items = function()
            local out = {}
            local baseH = State.EstimateIncomePerHour(s)
            for _, g in ipairs(Items.GEAR) do
                local owned = s.p1.gear[g.id]
                local price = Needs.GetGearPrice(s, g)
                local hasDisc = (not owned) and (s.p1.phoneBuffs and s.p1.phoneBuffs.gearDiscount)
                local nextH = owned and baseH or State.EstimateIncomePerHour(s, { gearId = g.id })
                local pct = (baseH > 0 and nextH > baseH) and math.floor((nextH - baseH) * 100 / baseH + 0.5) or 0
                local diffTxt = (not owned and nextH > baseH)
                    and string.format("¥%d/h→¥%d/h(+%d%%)", baseH, nextH, pct)
                    or (owned and "永久生效" or (hasDisc and "老李内部85折" or "永久增益"))
                out[#out + 1] = {
                    kind = "gear", cfg = g, icon = g.icon, name = g.name,
                    num = owned and "已拥有" or (hasDisc and ("85折¥" .. price) or ("¥" .. price)),
                    fx = (not owned and g.tag) or diffTxt,
                    desc = g.desc, action = owned and "已装备" or ("买 ¥" .. price),
                    disabled = owned or s.cash < price,
                }
            end
            local rigOwned = (s.p1.customRig == true)
            local rigCost = Needs.CUSTOM_RIG_COST or 2600
            local nextRigH = rigOwned and baseH or State.EstimateIncomePerHour(s, { customRig = true })
            local rigPct = (baseH > 0 and nextRigH > baseH) and math.floor((nextRigH - baseH) * 100 / baseH + 0.5) or 30
            out[#out + 1] = {
                kind = "custom_rig",
                icon = "gear/gear_box_gpu.png",
                name = "自配主力机",
                num = rigOwned and "已装机" or ("¥" .. rigCost),
                fx = rigOwned and "免卡顿 · +1窗 · +30%产出" or string.format("¥%d/h→¥%d/h(+%d%%)", baseH, nextRigH, rigPct),
                desc = "免大厅卡顿，最大窗口+1，全游戏搬砖产出+30%。",
                action = rigOwned and "已装机" or ("装机 ¥" .. rigCost),
                disabled = rigOwned or s.cash < rigCost,
            }
            return out
        end,
        onConfirm = function(_, sel)
            if sel.kind == "gear" then
                Needs.BuyGear(s, sel.cfg)
            elseif sel.kind == "custom_rig" then
                Needs.BuyCustomRig(s)
            end
            markDirty()
            return true
        end,
    })
end

function ModalRouter.OpenBar(defaultTab)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    if defaultTab == 3 then
        ModalNav.Push(function() ModalRouter.OpenBar(1) end, "bar")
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
        subtitle = "电脑城 · 线下赛事 · 租房安家 · 社区理疗 · 街头零工",
        items = function()
            local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
            local clinicDone = ((s.p1.clinicDay or 0) == curDay)
            local clinicOk = (not clinicDone) and ((s.cash or 0) >= 28)
            local gfOut = s.p1 and s.p1.girlfriend
            local dating = (gfOut ~= nil and not gfOut.brokenUp)
            local out = {
                { key = "gear",   icon = "ui_hd/icons/out_pc_market.png", name = "南城电脑城",   num = "外设/装机", fx = "永久硬件提效", desc = "去电脑城实体档口买外设、攒主力机。", action = "进电脑城" },
                { key = "tourn",  icon = "ui_hd/icons/out_tourney.png",   name = "夜场水友赛",   num = "¥25报名",   fx = "3轮夺冠赢¥210", desc = "线下电竞馆打3轮淘汰赛，随时领奖。", action = "报名参赛" },
                { key = "room",   icon = "ui_hd/icons/out_room.png",      name = "城中村租房",   num = s.p1.hasHome and "已租" or "¥600", fx = dating and "安家·可免费陪莉莉休息" or "安家休息免丢物", desc = dating and "花 ¥600 租下城中村单间，可和莉莉一起休息且免丢物。" or "花 ¥600 租下城中村单间，睡醒满状态。", action = s.p1.hasHome and "已租单间" or "租下 ¥600", disabled = s.p1.hasHome or (s.cash < 600) },
                { key = "clinic", icon = "ui_hd/icons/out_clinic.png",    name = "社区诊所理疗", num = clinicDone and "今日已去" or "¥28理疗", numColor = clinicOk and UITheme.C.green or UITheme.C.red, fx = "1小时 · 健+22卫+15心+10", desc = "线下理疗降颈椎胃病劳损，每日限 1 次。", action = clinicDone and "今日已去" or (clinicOk and "理疗 ¥28" or "余额不足"), disabled = (not clinicOk) },
            }
            for _, dj in ipairs(Games.DAY_JOBS) do
                local okJob, jobReason = Work.CheckDayJob(s, dj)
                local doneToday = (s.p1.dayJobDoneDay == s.day)
                local numTxt = doneToday and "今日已接" or (okJob and ("+¥" .. dj.pay) or "状态不足")
                local actTxt = doneToday and "今日已接" or (okJob and ("去干+¥" .. dj.pay) or "状态不足")
                local jobIcon = (dj.id == "express") and "ui_hd/icons/out_express.png" or "ui_hd/icons/out_flyer.png"
                out[#out + 1] = {
                    key = "job_" .. dj.id, jobId = dj.id, icon = jobIcon, name = dj.name,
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
            if sel.key == "tourn" then
                ModalNav.Navigate(function() ModalGrid.Close() end,
                    function() ModalRouter.OpenOut() end,
                    function() SidePlayModal.OpenTournament() end, "out")
                return false
            elseif sel.key == "gear" then
                ModalNav.Push(function() ModalRouter.OpenOut() end, "out")
                ModalRouter.OpenGear()
                return true
            elseif sel.key == "room" then
                Needs.RentRoom(s); markDirty(); return true
            elseif sel.key == "clinic" then
                Needs.VisitClinic(s, function(mins) GameEngine.AdvanceMinutes(mins) end)
                markDirty()
                return true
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

function ModalRouter.OpenTasks(tab)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    TaskModal.Open(tab)
end

function ModalRouter.JumpToTaskRoute(route)
    local s = GameEngine.state
    if not s or s.phase ~= 1 then return end
    if route == "work" then
        ModalRouter.OpenWork()
    elseif route == "market" then
        PhoneModal.OpenApp("market")
    elseif route == "orders" then
        ModalRouter.OpenOrders()
    elseif route == "bar" then
        ModalRouter.OpenBar(1)
    elseif route == "reception_chat" then
        ModalRouter.OpenReception(4)
    elseif route == "qq" then
        PhoneModal.Open()
    elseif route == "lily" then
        PhoneModal.Open("lily")
    elseif route == "shortvideo" then
        PhoneModal.OpenApp("shortvideo")
    elseif route == "crew" then
        ModalRouter.OpenCrew()
    elseif route == "out" then
        ModalRouter.OpenOut()
    elseif route == "xianyu" then
        PhoneModal.OpenApp("xianyu")
    elseif route == "tieba" then
        PhoneModal.OpenApp("tieba")
    elseif route == "auction" then
        PhoneModal.OpenApp("auction")
    elseif route == "sniper" then
        PhoneModal.OpenApp("sniper")
    elseif route == "nightshift" then
        ReceptionModal.OpenNightShiftEntry()
    elseif route == "skills" then
        ModalRouter.OpenSkills()
    elseif route == "pandian" then
        ModalRouter.OpenChapterGoal()
    end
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
    PanDianGoalModal.Open()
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
                    { key = "price", icon = "icons/cafe/price_v2.jpg", name = "分时定价", fx = "大厅/电竞/包厢", desc = Season.Brief(s), action = "调整价格" },
                    { key = "report", icon = "icons/cafe/report_v2.jpg", name = "营业日报", num = "账本", fx = "流水与负债", desc = "查看昨日营收、营业外入账与负债", action = "查看日报" },
                    { key = "toggle_biz", icon = "icons/cafe/open.jpg", name = s.p2.stage == "prep" and "开门营业" or "营业状态", num = s.p2.stage == "prep" and "待开" or "营业中", fx = "推进一天", desc = "确认价格、货架和人员后开门迎客", action = s.p2.stage == "prep" and "立即营业" or "暂停/继续" },
                    { key = "finance", icon = "icons/cafe/cashdesk.jpg", name = "股东资金", fx = "个人与公账", desc = "公账管经营 · 利润每5日按方案分红", action = "查看资金" },
                    { key = "boss_ops", icon = "icons/cafe/hud_boss.jpg", name = "老板控制台", num = "批发/奇案", fx = "硬件与探案", desc = "二手硬件批发、破网吧奇案、一键补货", action = "打开老板台" },
                    { key = "rival_war", icon = "icons/cafe/rival_v2.jpg", name = "熟客留座", num = "留座/商战", fx = "大厅五连座", desc = "安排晚间包场，守住星耀争抢的熟客", action = "安排留座" },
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
                        local nameTxt = item.name
                        local fxTxt = "目标冲刺结局"
                        local descTxt = item.desc
                        local actTxt = "投入 " .. UITheme.FormatCash(realCost)
                        local lvLocked = (s.p2.level or 1) < 4
                        local dis = lvLocked or State.GetCompanyCash(s) < realCost
                        if lvLocked then
                            statusTxt = string.format("需Lv.4(现Lv.%d)", math.floor(s.p2.level or 1))
                            actTxt = "Lv.4解锁"
                        end
                        if item.id == "branch" then
                            local br = ex.branches or 1
                            if br >= 5 then
                                nameTxt = "跨城连锁分店"
                                statusTxt = "已有" .. br .. "家"
                                fxTxt = "旗舰日收+¥" .. (2600 + (ex.brandLv or 0) * 250)
                                descTxt = string.format("商业帝国跨城扩店（上限%d家），大幅拉升估值", Expansion.MAX_EMPIRE_BRANCHES)
                                actTxt = (br >= Expansion.MAX_EMPIRE_BRANCHES) and "已达上限" or ("扩建 " .. UITheme.FormatCash(realCost))
                                if br >= Expansion.MAX_EMPIRE_BRANCHES then dis = true end
                            elseif not lvLocked then
                                statusTxt = br .. "/5家"
                            end
                        elseif item.id == "hotel" and ex.esportsHotel then statusTxt = "已建成"; actTxt = "已建成"; dis = true
                        elseif item.id == "studio_b" and ex.studioBranch then statusTxt = "已并网"; actTxt = "已并网"; dis = true
                        elseif item.id == "team" and ex.esportsTeam then
                            local okC, EsportsClub = pcall(require, "phase2/EsportsClub")
                            local cupCnt = (okC and EsportsClub and EsportsClub.GetCupCount(s)) or 0
                            statusTxt = string.format("奖杯 %d/5", cupCnt)
                            actTxt = "进俱乐部"
                            dis = false
                        end
                        out[#out + 1] = {
                            key = "exp_" .. item.id, expId = item.id, icon = item.icon, name = nameTxt,
                            num = statusTxt, fx = fxTxt, desc = descTxt,
                            action = actTxt,
                            disabled = dis,
                        }
                    end
                    if (ex.branches or 1) >= 5 or ex.empireUnlocked then
                        local bLv = math.max(0, math.floor(ex.brandLv or 0))
                        local bMaxed = bLv >= Expansion.MAX_BRAND_LV
                        local bCost = Expansion.GetBrandUpgradeCost(s)
                        out[#out + 1] = {
                            key = "brand_upg", icon = "icons/cafe/exp_brand.jpg", name = "品牌超频精装",
                            num = bMaxed and "满级" or ("Lv." .. bLv .. "/" .. Expansion.MAX_BRAND_LV),
                            fx = string.format("全营收+%d%% · 估值+%d%%", bLv * 4, bLv * 5),
                            desc = "升级连锁高端视觉超频，全店与分店营收大涨",
                            action = bMaxed and "已满级" or ("投入 " .. UITheme.FormatCash(bCost)),
                            disabled = bMaxed or State.GetCompanyCash(s) < bCost,
                        }
                    end
                    if ex.esportsTeam then
                        local Club = require("phase2/EsportsClub")
                        local pending = ex.club and ex.club.pendingMatch
                        local league = pending and Club.GetLeagueById(pending.leagueId) or Club.GetNextLeague(s)
                        local stage, idx = Club.GetCurrentStage(s, league.id)
                        local fee = Club.GetStageFee(league, idx)
                        local canToday = Expansion.CanPlayTournamentToday(s)
                        out[#out + 1] = {
                            key = "play_tourney", icon = "ui_hd/icons/achieve.png", name = league.short,
                            num = pending and (pending.pWins .. " : " .. pending.rWins) or (canToday and UITheme.FormatCash(fee) or "今日已赛"),
                            fx = stage.name .. " · BO" .. stage.bo .. " · " .. stage.rival,
                            desc = pending and "已付报名费，保留当前比分" or "赛前针对王牌，局间调整战术",
                            action = pending and (pending.awaitingCoachCall and "继续比赛" or "查看战果") or (canToday and "进赛场" or "明日再战"),
                            disabled = not pending and not canToday,
                        }
                        if (ex.teamWins or 0) >= 3 then
                            local trLv = math.max(0, math.floor(ex.teamTrainLv or 0))
                            local trMaxed = trLv >= Expansion.MAX_TRAIN_LV
                            local trCost = Expansion.GetTeamTrainCost(s)
                            out[#out + 1] = {
                                key = "team_train", icon = "icons/cafe/exp_train.jpg", name = "战队赛前集训",
                                num = trMaxed and "满级" or ("Lv." .. trLv .. "/" .. Expansion.MAX_TRAIN_LV),
                                fx = string.format("联赛胜率+%d%%", trLv * 3),
                                desc = "聘退役教练封闭特训，冲刺国家级国际大赛",
                                action = trMaxed and "已满级" or ("特训 " .. UITheme.FormatCash(trCost)),
                                disabled = trMaxed or State.GetCompanyCash(s) < trCost,
                            }
                        end
                    end
                    local _, tierName = Expansion.GetEmpireTier(s)
                    local val = Expansion.CalcEmpireValuation(s)
                    out[#out + 1] = {
                        key = "open_lb", icon = "ui_hd/icons/esports_trophy.png", name = "商业市值排行",
                        num = UITheme.FormatCash(val),
                        fx = tierName,
                        desc = "查看真实玩家市值、盘店、毕业与本周排行",
                        action = "看榜单",
                    }
                    return out
                end,
            },
        },
        onConfirm = function(_, sel, tabIdx)
            local restoreManage = function() ModalRouter.OpenManage(tabIdx or 1) end
            if sel.key == "price" then
                ModalNav.Navigate(function() ModalGrid.Close() end, restoreManage,
                    function() NarrativeModals.OpenPricing() end, "manage")
                return false
            elseif sel.key == "report" then
                ModalNav.Navigate(function() ModalGrid.Close() end, restoreManage,
                    function() NarrativeModals.OpenDailyReport() end, "manage")
                return false
            elseif sel.key == "finance" then
                ModalNav.Navigate(function() ModalGrid.Close() end, restoreManage,
                    function() ModalRouter.OpenFinance() end, "manage")
                return false
            elseif sel.key == "boss_ops" then
                ModalNav.Navigate(function() ModalGrid.Close() end, restoreManage,
                    function() BossOpsModal.Open(1) end, "manage")
                return false
            elseif sel.key == "rival_war" then
                ModalNav.Navigate(function() ModalGrid.Close() end, restoreManage,
                    function() RivalWarModal.Open(true) end, "manage")
                return false
            elseif sel.key == "toggle_biz" then
                if s.p2.stage == "prep" then CafeSim.StartDay(s)
                elseif s.p2.stage == "running" then GameEngine.TogglePause()
                elseif s.p2.stage == "report" then s.p2.stage = "prep"; s.p2.minute = 9 * 60 end
                markDirty(); return false
            elseif sel.expId == "team" and s.p2 and s.p2.expansion and s.p2.expansion.esportsTeam then
                ModalNav.Navigate(function() ModalGrid.Close() end, restoreManage,
                    function() EsportsMatchModal.Open() end, "manage")
                return false
            elseif sel.expId then
                Expansion.Buy(s, sel.expId, SaveService and SaveService.prefs)
                if SaveService and SaveService.SavePrefs then SaveService.SavePrefs() end
                markDirty(); return true
            elseif sel.key == "brand_upg" then
                Expansion.UpgradeBrand(s, SaveService and SaveService.prefs)
                if SaveService and SaveService.SavePrefs then SaveService.SavePrefs() end
                markDirty(); return true
            elseif sel.key == "team_train" then
                Expansion.TrainTeam(s, SaveService and SaveService.prefs)
                if SaveService and SaveService.SavePrefs then SaveService.SavePrefs() end
                markDirty(); return true
            elseif sel.key == "play_tourney" then
                ModalNav.Navigate(function() ModalGrid.Close() end, restoreManage,
                    function() EsportsMatchModal.Open() end, "manage")
                return false
            elseif sel.key == "open_lb" then
                ModalNav.Navigate(function() ModalGrid.Close() end, restoreManage,
                    function()
                        if onLeaderboardCb then onLeaderboardCb("valuation") end
                    end, "manage")
                return false
            end
            return false
        end,
    })
end

function ModalRouter.OpenUpgrade()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    local game, phase = Season.Today(s)
    local selection = 1
    for i, u in ipairs(P2Data.UPGRADES) do
        if u.key == game.gear and phase.seats > 0 then selection = i end
    end
    ModalGrid.Open({
        title = "硬件与分区改造",
        sel = selection,
        tabs = {
            {
                label = "硬件升级",
                items = function()
                    local out = {}
                    local baseNet = State.EstimateP2DailyNet(s)
                    for _, u in ipairs(P2Data.UPGRADES) do
                        local cur = s.p2.upgrades[u.key] or 0
                        local maxed = cur >= u.maxLv
                        local cost = maxed and 0 or (u.costs[cur + 1] or 99999)
                        local nextNet = maxed and baseNet or State.EstimateP2DailyNet(s, { upgId = u.key })
                        local diffFx = u.labels[cur] or u.labels[1] or "基础"
                        local estimate = not maxed and string.format("预计日净 ¥%d → ¥%d", baseNet, nextNet) or nil
                        local desc = u.desc
                        if u.key == game.gear and phase.seats > 0 then
                            local _, _, staff = Season.Shift(s)
                            local before = Season.Seats(phase, cur, staff)
                            local after = Season.Seats(phase, math.min(cur + 1, u.maxLv), staff)
                            local effect = before < after and string.format("晚间加座上限 %d→%d", before, after) or "加座上限已满"
                            if (s.p2.zoneOpen or {})[game.zone] == false then effect = game.area .. "已暂停" end
                            desc = game.name .. phase.name .. " · " .. effect .. "\n" .. u.desc
                        elseif estimate then
                            desc = estimate .. "\n" .. u.desc
                        end
                        out[#out + 1] = {
                            kind = "upg", key = u.key, icon = u.icon, name = u.name,
                            num = maxed and "满级" or UITheme.FormatCash(cost),
                            fx = diffFx,
                            desc = desc, action = maxed and "已满级" or ("升级 " .. UITheme.FormatCash(cost)),
                            disabled = maxed or State.GetCompanyCash(s) < cost,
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
                            disabled = built or State.GetCompanyCash(s) < z.cost,
                        }
                    end
                    return out
                end,
            },
            {
                label = "营业开关",
                items = function()
                    local out = {}
                    local zOpen = s.p2.zoneOpen or { hall = true, esports = true, booth = true }
                    local baseNet = State.EstimateP2DailyNet(s)
                    local zList = {
                        { key = "hall", name = "大厅经济区", icon = "icons/cafe/zone_hall.jpg", desc = "客流量大、单价低，适合薄利多销。" },
                        { key = "esports", name = "高刷电竞区", icon = "icons/cafe/zone_esports.jpg", desc = "中高配置客群主力，兼顾网费与水吧。" },
                        { key = "booth", name = "VIP 豪华包厢", icon = "icons/cafe/zone_booth.jpg", desc = "需扩建二档或建成特色包房后开放。" },
                    }
                    for _, z in ipairs(zList) do
                        local isOn = (zOpen[z.key] ~= false)
                        local nextNet = State.EstimateP2DailyNet(s, { toggleZone = z.key })
                        out[#out + 1] = {
                            kind = "zone_toggle", key = z.key, icon = z.icon, name = z.name,
                            num = isOn and "营业中" or "已暂停",
                            numColor = isOn and UITheme.C.green or UITheme.C.textDim,
                            fx = string.format("切换后日均 ¥%d→¥%d", baseNet, nextNet),
                            desc = z.desc,
                            action = isOn and "暂停该区" or "恢复营业",
                            nextOn = not isOn,
                        }
                    end
                    return out
                end,
            },
        },
        onConfirm = function(_, sel)
            if sel.kind == "upg" then CafeSim.BuyUpgrade(s, sel.key)
            elseif sel.kind == "zone_toggle" then CafeSim.SetZoneOpen(s, sel.key, sel.nextOn)
            else CafeSim.UnlockZone(s, sel.key) end
            markDirty()
            return true
        end,
    })
end

function ModalRouter.OpenStaff()
    local s = GameEngine.state
    if not s or s.phase ~= 2 then return end
    local game, phase = Season.Today(s)
    local selection = 1
    for i, c in ipairs(P2Data.STAFF_CANDIDATES) do
        if c.id == game.staff and phase.seats > 0 then selection = i end
    end
    ModalGrid.Open({
        title = "员工管理",
        sel = selection, compactRows = 2,
        subtitle = function() return string.format("在岗%d人 · %s", #s.p2.staff, Season.Brief(s)) end,
        items = function()
            local hiredMap = {}
            for _, st in ipairs(s.p2.staff) do hiredMap[st.id] = st end
            local baseNet = State.EstimateP2DailyNet(s)
            local out = {}
            for _, c in ipairs(P2Data.STAFF_CANDIDATES) do
                local hired = hiredMap[c.id] ~= nil
                local isFree = (c.id == "suwanqing_mgr" and s.p2.suwanqingRetained)
                local fee = isFree and 0 or (c.wage * 2)
                local nextNet = hired and baseNet or State.EstimateP2DailyNet(s, { hireId = c.id })
                local benefits = CafeSim.GetStaffBenefits(s, c.id)
                local needText = benefits.label or c.desc
                local specialty = Season.StaffGame(c.id)
                local detail = hired and "在岗" or string.format("预计日净 ¥%d → ¥%d", baseNet, nextNet)
                if specialty then
                    local hours = hired and (hiredMap[c.id].rushHours or 0) or 0
                    local rank = hours >= 5 and "熟手" or ("跟班 " .. hours .. "/5小时")
                    detail = specialty.name .. "晚班 · " .. (hired and rank or "可补" .. specialty.gearName .. "缺口")
                end
                out[#out + 1] = {
                    id = c.id, hired = hired, collected = hired, icon = c.icon, name = c.name,
                    num = hired and "在岗" or c.role,
                    fx = isFree and "免日薪" or ("¥" .. c.wage .. "/日"),
                    desc = detail .. "\n" .. needText,
                    action = hired and "解除雇用" or (isFree and "免费上岗" or ("聘用(¥" .. fee .. ")")),
                    disabled = (not hired) and State.GetCompanyCash(s) < fee,
                }
            end
            return out
        end,
        onConfirm = function(_, sel)
            if sel.hired then
                SystemModals.OpenConfirm({
                    title = "确认解除雇用",
                    msg = string.format("确定解聘「%s」吗？\n店务效果停止，跟班进度清空。", sel.name or "员工"),
                    yesText = "确认解除",
                    noText = "继续留用",
                    danger = true,
                    onYes = function()
                        CafeSim.FireStaff(s, sel.id)
                        markDirty()
                        ModalRouter.OpenStaff()
                    end,
                })
                return true
            end
            CafeSim.HireStaff(s, sel.id)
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
            local rechCd = math.max(0, math.floor((s.p2 and s.p2.promoRechargeCd) or 0))
            for _, m in ipairs(P2Data.MARKETING) do
                local isRech = (m.id == "promo_recharge")
                local inCd = isRech and rechCd > 0
                out[#out + 1] = {
                    id = m.id, icon = m.icon, name = m.name,
                    num = inCd and ("冷却" .. rechCd .. "天") or (m.cost > 0 and UITheme.FormatCash(m.cost) or "吸储现金"),
                    fx = "持续 " .. m.days .. " 天", desc = m.desc,
                    action = inCd and ("冷却中(" .. rechCd .. "天)") or (m.cost > 0 and ("投入 " .. UITheme.FormatCash(m.cost)) or "立刻开启"),
                    disabled = inCd or (m.cost > 0 and State.GetCompanyCash(s) < m.cost),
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
        compactRows = 2,
        subtitle = function()
            local stock = s.p2.barStock
            return string.format("冷饮 %d  ·  泡面 %d  ·  简餐 %d", stock.drinks or 0, stock.noodles or 0, stock.meals or 0)
        end,
        items = function()
            local canAuto = CafeSim.CanAutoRestock(s)
            local affordable, cost, count, full = CafeSim.RestockQuote(s)
            local out = {
                {
                    kind = "restock_all", icon = "icons/cafe/shop_restock.jpg", name = "一键9折补齐",
                    num = full and "库存充足" or (count .. "类待补"), fx = "批发价9折",
                    desc = full and "各类库存均不少于30份" or "库存不足30份的品类各补一箱",
                    action = full and "库存充足" or ("补货 ¥" .. cost), disabled = full or not affordable,
                },
                {
                    kind = "toggle_auto", icon = "icons/cafe/shop_auto.jpg", name = "自动补货开关",
                    num = s.p2.autoRestock and "已开启" or "未开启",
                    fx = canAuto and "开门及营业中自动补" or "需主管、店长或水吧妹",
                    desc = "缺货自动9折补，留足周转金",
                    action = s.p2.autoRestock and "关闭自动" or "开启自动",
                    disabled = not canAuto,
                },
            }
            for _, g in ipairs(P2Data.BAR_GOODS) do
                local stock = s.p2.barStock[g.key] or 0
                out[#out + 1] = {
                    key = g.key, icon = g.icon, name = g.name,
                    num = "存 " .. stock, fx = string.format("进¥%d/%d份 · 售¥%.1f", g.cost, g.batch, g.sell),
                    desc = g.desc, action = "补货 ¥" .. g.cost, disabled = State.GetCompanyCash(s) < g.cost,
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
            return (not CafeSim.CanClaimCheckinToday(s)) and "今日已领取补给，明天继续" or "每日签到可领经营启动资金与口碑加成"
        end,
        items = function()
            local out = {}
            local curDay = (s.p2.checkinStreak or 0) % 7 + 1
            local canClaim = CafeSim.CanClaimCheckinToday(s)
            for _, rw in ipairs(P2Data.CHECKIN_REWARDS) do
                local isToday = (rw.day == curDay) and canClaim
                local claimed = (rw.day <= (s.p2.checkinStreak or 0)) and not isToday
                out[#out + 1] = {
                    icon = "icons/cafe/hud_checkin.jpg", name = "第" .. rw.day .. "天",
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

function ModalRouter.OpenCollection(tabIdx)
    local s = GameEngine.state
    if not s then return end
    Collection.Ensure(s)
    local catNameMap = {}
    for _, c in ipairs(Collection.CATEGORIES or {}) do
        catNameMap[c.key] = c.name
    end
    ModalGrid.Open({
        title = "收藏图鉴",
        tabIdx = tabIdx or 1,
        emptyText = "大红袋空空如也，去《八宝粥》高配局摸金！",
        tabs = {
            {
                label = "图鉴集",
                items = function()
                    local stAll = Collection.GetStats(s)
                    local bonusPct = math.floor((Collection.GetYieldBonus(s) or 0) * 100 + 0.5)
                    local col = s.collection or { items = {} }
                    local found, unfound = {}, {}
                    for _, it in ipairs(Collection.ITEMS or {}) do
                        local rec = col.items and col.items[it.id]
                        local got = rec and (rec.count or 0) > 0
                        local iconRel = tostring(it.icon or "Textures/ui_hd/icons/achieve.png"):gsub("^Textures/", "")
                        local catName = catNameMap[it.cat] or "藏品"
                        local entry = {
                            icon = iconRel,
                            name = it.name,
                            collected = got,
                            locked = (not got),
                            num = got and ("已收×" .. (rec.count or 1)) or ("奖¥" .. (it.reward or 0)),
                            numColor = got and UITheme.C.gold or UITheme.C.textDim,
                            fx = string.format("%s %d/%d · +%d%%", catName, stAll.discovered, stAll.total, bonusPct),
                            desc = got and string.format("%s（最高估¥%d）", it.hint or "", rec.bestValue or 0) or (it.hint or ""),
                            action = "图鉴浏览",
                            disabled = true,
                        }
                        if got then found[#found + 1] = entry else unfound[#unfound + 1] = entry end
                    end
                    for _, u in ipairs(unfound) do found[#found + 1] = u end
                    return found
                end,
            },
            {
                label = "大红袋",
                items = function()
                    local out = {}
                    for _, br in ipairs((s.p1 and s.p1.bigRedBag) or {}) do
                        local px, mul = ItemMarket.GetBigRedPrice(s, br)
                        local pct = math.floor(mul * 100 + 0.5)
                        local arrow = (mul >= 1.08) and " ↑" or ((mul < 0.94) and " ↓" or "")
                        local iconRel = tostring(br.icon or "Textures/ui_hd/market/mkt_raid_heart.png"):gsub("^Textures/", "")
                        out[#out + 1] = {
                            uid = br.uid,
                            icon = iconRel,
                            name = br.name,
                            num = "¥" .. px .. arrow,
                            numColor = (mul >= 1.10) and UITheme.C.green or ((mul < 0.92) and UITheme.C.red or UITheme.C.gold),
                            fx = string.format("买入估¥%d · 现价%d%%", br.baseVal or 0, pct),
                            desc = "第" .. (br.foundDay or 1) .. "天摸出；随《八宝粥》行情波动，高溢价时抛售更赚。",
                            action = "行情抛售",
                            disabled = false,
                        }
                    end
                    return out
                end,
            },
        },
        onConfirm = function(_, sel, tIdx)
            if tIdx == 2 and sel and sel.uid then
                ItemMarket.SellBigRed(s, sel.uid)
                markDirty()
                return true
            end
            return false
        end,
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
                    idx = i, icon = "icons/cafe/hud_complaint.jpg", name = c.title,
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
