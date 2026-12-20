-- ============================================================================
-- tests/test_empire_leaderboard.lua:
--   验证：
--   1. 红牛每日限购 2 瓶（次日刷新）
--   2. promo_recharge 充100送30 7 天冷却（FinishDay 逐日递减）
--   3. 城市/超级联赛每日限 1 场 + 3 冠后超级联赛无尽赛季 + 战队集训
--   4. 二阶段满毕业判定 + 自动解锁【商业帝国】+ 跨城无限分店 + 品牌超频 + 估值封顶
--   5. UrhoX clientCloud 云变量排行榜（离线降级 / 在线 BatchSet + 升序防0 + GetRankList + 真实昵称 + ISO周号）
--   6. UI 全开无报错烟测（TitleScreen / PhoneApps / HudP2 / ModalRouter / EsportsMatchModal / LeaderboardModal）
-- ============================================================================
local W = _G.__WANGBA or {}
local State = W.State or require("core/State")
local SaveService = W.SaveService or require("core/SaveService")
local GameEngine = W.GameEngine or require("core/GameEngine")
local Items = require("config/Items")
local P2Data = require("config/Phase2Data")
local Needs = require("phase1/Needs")
local PanDian = require("phase1/PanDian")
local CafeSim = W.CafeSim or require("phase2/CafeSim")
local Expansion = W.Expansion or require("phase2/Expansion")
local LeaderboardService = W.LeaderboardService or require("core/LeaderboardService")
local LeaderboardModal = W.LeaderboardModal or require("ui/LeaderboardModal")
local PhoneModal = W.PhoneModal or require("ui/PhoneModal")
local ModalRouter = W.ModalRouter or require("ui/ModalRouter")
local EsportsMatchModal = W.EsportsMatchModal or require("ui/EsportsMatchModal")
local ModalGrid = W.ModalGrid or require("ui/ModalGrid")
local TitleScreen = W.TitleScreen or require("ui/TitleScreen")
local HudP2 = W.HudP2 or require("ui/HudP2")

local memFs = {}
SaveService.SetMocks({
    read = function(k) return memFs[k] end,
    write = function(k, v) memFs[k] = v; return true end,
}, nil)

local function findItem(list, id)
    for _, it in ipairs(list or {}) do
        if it.id == id then return it end
    end
    return nil
end

V.atFrame(3, function()
    -- 1. 红牛每日限购 2 瓶
    GameEngine.StartNewGame("street")
    local s = GameEngine.state
    V.assert(s ~= nil and s.phase == 1, "开局应处于阶段1")
    s.cash = 500
    s.day = 3
    local rb = findItem(Items.BAR, "bar_redbull")
    V.assert(rb ~= nil, "应存在红牛商品")

    local rem0, cap0 = Needs.GetRedbullRemaining(s)
    V.assert(rem0 == 2 and cap0 == 2, "红牛初始每日上限应为2/2")

    local ok1 = Needs.BuyItem(s, rb, false, nil, true)
    local ok2 = Needs.BuyItem(s, rb, false, nil, true)
    V.assert(ok1 and ok2, "前2瓶红牛应购买成功")
    local remAfter2 = Needs.GetRedbullRemaining(s)
    V.assert(remAfter2 == 0, "买满2瓶后剩余应为0，实际=" .. tostring(remAfter2))

    local cashBefore3 = s.cash
    local ok3 = Needs.BuyItem(s, rb, false, nil, true)
    V.assert(not ok3 and s.cash == cashBefore3, "第3瓶红牛应被拦截且不扣钱")

    s.day = 4
    V.assert(Needs.GetRedbullRemaining(s) == 2, "次日红牛限购应重置为2")
    local ok4 = Needs.BuyItem(s, rb, false, nil, true)
    V.assert(ok4 and Needs.GetRedbullRemaining(s) == 1, "次日应可重新购买红牛")
    print("[PASS] 1. 红牛每日限购 2 瓶验证通过")
end)

V.atFrame(6, function()
    -- 2. promo_recharge 7 天冷却 & 3. 联赛每日限 1 场 + 超级联赛 + 战队集训
    local s = GameEngine.state
    s.cash = 800000
    local okBuy, info = PanDian.BuyShares(s, 30)
    V.assert(okBuy and info and info.enteredPhase2 and s.phase == 2, "认购30%应进入阶段2")
    V.assert((s.records and s.records.phase2Day or 0) == s.day, "进入阶段2应记录 phase2Day")

    -- promo_recharge 冷却测试
    local okPromo1 = CafeSim.RunMarketing(s, "promo_recharge")
    V.assert(okPromo1 and s.p2.promoRechargeCd == 7, "首次充100送30应成功并设7天冷却")
    local cashBeforePromo2 = State.GetCompanyCash(s)
    local okPromo2 = CafeSim.RunMarketing(s, "promo_recharge")
    V.assert(not okPromo2 and State.GetCompanyCash(s) == cashBeforePromo2, "冷却期间应拦截再次开启充100送30")

    for _ = 1, 7 do
        CafeSim.StartDay(s)
        CafeSim.FinishDay(s, GameEngine.rng)
    end
    V.assert((s.p2.promoRechargeCd or 0) == 0, "过7个营业日后冷却应归零")
    V.assert(CafeSim.RunMarketing(s, "promo_recharge"), "冷却归零后应可再次开启充100送30")

    -- 联赛每日限 1 场 + 超级联赛
    s.p2.level = 5
    s.p2.companyCash = 2000000
    V.assert(Expansion.Buy(s, "team", SaveService.prefs), "应可组建极速电竞战队")
    local m1 = Expansion.PrepareTournamentMatch(s, "steady", GameEngine.rng)
    V.assert(m1 ~= nil and not Expansion.CanPlayTournamentToday(s), "当日第1场应准备成功并锁定当日次数")
    local m2 = Expansion.PrepareTournamentMatch(s, "steady", GameEngine.rng)
    V.assert(m2 == nil, "同日第2场应被拦截")

    s.day = s.day + 1
    V.assert(Expansion.CanPlayTournamentToday(s), "次日应恢复出战次数")

    local ex = s.p2.expansion
    ex.teamWins = 3
    local tierProv = Expansion.GetTournamentTier(s)
    V.assert(tierProv.id == "provincial" and tierProv.isSuper and tierProv.fee == 5000, "3冠后应晋级省级冠军赛")
    local probBefore = Expansion.EstimateTournamentWinProb(s, "steady")
    V.assert(Expansion.TrainTeam(s, SaveService.prefs) and ex.teamTrainLv == 1, "3冠后应可开启战队集训")
    local probAfter = Expansion.EstimateTournamentWinProb(s, "steady")
    V.assert(probAfter > probBefore, "战队集训应提高超级联赛胜率")

    -- 超级赛连胜与失败清零连胜
    Expansion.CommitTournamentResult(s, { won = true, isSuper = true, tierName = "省级冠军赛", prize = 34000 }, SaveService.prefs)
    V.assert(ex.superWins == 1 and ex.superStreak == 1 and ex.bestSuperStreak == 1, "超级赛胜场与连胜应递增")
    ex.teamWins = 6
    V.assert(Expansion.GetTournamentTier(s).id == "national", "6胜应晋级全国总决赛")
    ex.teamWins = 10
    V.assert(Expansion.GetTournamentTier(s).id == "global", "10胜应晋级国际大师赛")
    Expansion.CommitTournamentResult(s, { won = false, isSuper = true, tierName = "国际大师赛", prize = 10000 }, SaveService.prefs)
    V.assert(ex.superStreak == 0 and ex.bestSuperStreak == 1, "超级赛惜败应清零当前连胜但保留历史最佳连胜")
    print("[PASS] 2&3. promo_recharge 冷却 + 联赛日限 + 超级联赛验证通过")
end)

V.atFrame(9, function()
    -- 4. 满毕业自动解锁商业帝国 + 跨城分店 + 品牌超频 + 市值封顶 + Migrate 兜底
    local s = GameEngine.state
    local p2 = s.p2
    local ex = p2.expansion
    for _, u in ipairs(P2Data.UPGRADES) do p2.upgrades[u.key] = u.maxLv end
    for _, z in ipairs(P2Data.ZONES) do p2.zones[z.key] = true end
    p2.competitor.acquired = true
    s.pandian.sharePct = 100
    ex.branches = 5
    ex.esportsHotel = true
    ex.studioBranch = true
    ex.esportsTeam = true
    ex.teamWins = math.max(ex.teamWins or 0, 3)
    p2.reputation = 5.0
    s.records.graduatedDay = 0
    ex.empireUnlocked = false

    local newlyGrad = Expansion.CheckGraduation(s, SaveService.prefs)
    V.assert(newlyGrad and Expansion.IsGraduated(s), "补齐全部毕业条件后应触发满毕业")
    V.assert(s.records.graduatedDay == s.day and ex.empireUnlocked and s.endlessMode, "满毕业应记录天数并解锁商业帝国")
    V.assert((SaveService.prefs.lbRecords.bestGraduatedDay or 0) > 0, "prefs.lbRecords 应同步最佳毕业天数")

    -- 跨城第 6/7 家分店（递增成本）
    local branchCfg
    for _, it in ipairs(P2Data.EXPANSIONS) do if it.id == "branch" then branchCfg = it end end
    local cost6 = Expansion.GetItemCost(s, branchCfg)
    s.p2.companyCash = 5000000
    V.assert(Expansion.Buy(s, "branch", SaveService.prefs) and ex.branches == 6, "应可买下第6家跨城分店")
    local cost7 = Expansion.GetItemCost(s, branchCfg)
    V.assert(cost7 > cost6, "第7家跨城分店成本应高于第6家")
    V.assert(Expansion.Buy(s, "branch", SaveService.prefs) and ex.branches == 7, "应可买下第7家跨城分店")

    -- 品牌超频精装 & 市值计算与 32 位安全上限
    local valBefore = Expansion.CalcEmpireValuation(s)
    V.assert(Expansion.UpgradeBrand(s, SaveService.prefs) and ex.brandLv == 1, "应可升级品牌超频精装")
    local valAfter = Expansion.CalcEmpireValuation(s)
    V.assert(valAfter > valBefore, "品牌超频应直接提升商业估值")

    local savedCash = s.p2.companyCash
    s.p2.companyCash = 1000000
    local tcS = Expansion.GetEmpireTier(s)
    s.p2.companyCash = 1000000000
    local valCap = Expansion.CalcEmpireValuation(s)
    local tcLeg = Expansion.GetEmpireTier(s)
    V.assert(valCap <= 2000000000, "估值必须封顶 <= 2,000,000,000 防止32位溢出，实际=" .. tostring(valCap))
    V.assert(tcLeg == "LEGEND" and (tcS == "S" or tcS == "SS" or tcS == "SSS" or tcS == "LEGEND"), "评级函数应正确分级")
    s.p2.companyCash = savedCash

    -- Migrate 兼容性测试
    local migrated = State.Migrate({ phase = 2, p2 = { upgrades = { pc = 2 } } })
    V.assert(migrated and migrated.p2.promoRechargeCd == 0 and migrated.p2.expansion.brandLv == 0 and migrated.records.phase2Day == 0,
        "State.Migrate 应对旧档补齐全部商业帝国与榜单字段")
    print("[PASS] 4. 满毕业解锁商业帝国 + 跨城分店 + 品牌超频 + Migrate 通过")
end)

V.atFrame(12, function()
    -- 5. LeaderboardService 离线 + Mock 云端读写验证
    local s = GameEngine.state
    LeaderboardService.ClearCache()

    -- 离线降级
    LeaderboardService.SetMocks(false, nil, nil)
    local offRes = nil
    LeaderboardService.FetchBoard("valuation", 1, 6, true, function(res) offRes = res end, s)
    V.assert(offRes and offRes.offline == true and #(offRes.entries or {}) == 0 and offRes.myScore > 0, "离线态应安全降级并计算本地成绩")

    -- Mock 在线云端
    local store = { iscores = {}, values = {} }
    local savedCount = 0
    local mockCloud = {
        userId = 9001,
        BatchSet = function(self)
            local ops = { s = {}, i = {} }
            local b = {}
            function b:Set(k, v) ops.s[k] = v; return b end
            function b:SetInt(k, v)
                V.assert(v == math.floor(v), "SetInt 必须只收整数: " .. tostring(k))
                V.assert(v >= 0 and v <= 2000000000, "SetInt 必须在安全范围内")
                ops.i[k] = v
                return b
            end
            function b:Save(_, ev)
                savedCount = savedCount + 1
                for k, v in pairs(ops.s) do store.values[k] = v end
                for k, v in pairs(ops.i) do store.iscores[k] = v end
                if ev and ev.ok then ev.ok() end
            end
            return b
        end,
        BatchGet = function(self)
            local ops = {}
            local b = {}
            function b:Key(k) ops[#ops + 1] = k; return b end
            function b:Fetch(ev)
                local out = {}
                for _, k in ipairs(ops) do out[k] = store.iscores[k] or 0 end
                if ev and ev.ok then ev.ok(nil, out) end
            end
            return b
        end,
        GetRankList = function(self, key, start, count, orderAsc, ev)
            if type(orderAsc) == "table" then ev = orderAsc; orderAsc = false end
            local list = {
                { userId = 9002, iscore = { [key] = 9800000 }, score = { wb_lb_v1_meta = { t = "SSS", ph = 2, sh = 100, br = 9, rep = 50, ng = 2 } } },
                { userId = 9001, iscore = { [key] = store.iscores[key] or 4500000 }, score = { wb_lb_v1_meta = store.values.wb_lb_v1_meta } },
                { userId = 9003, iscore = { [key] = 1800000 }, score = { wb_lb_v1_meta = { t = "P2", ph = 2, sh = 51, br = 2, rep = 43, ng = 0 } } },
            }
            local sliced = {}
            for idx = start + 1, math.min(#list, start + count) do
                sliced[#sliced + 1] = list[idx]
            end
            if ev and ev.ok then ev.ok(sliced) end
        end,
        GetUserRank = function(self, uid, key, ev)
            if ev and ev.ok then ev.ok(2, store.iscores[key] or 0) end
        end,
        GetRankTotal = function(self, key, ev)
            if ev and ev.ok then ev.ok(3) end
        end,
    }
    local mockNick = function(opts)
        local map = { [9001] = "测试老板", [9002] = "南城首富", [9003] = "通宵战神" }
        local res = {}
        for _, uid in ipairs(opts.userIds or {}) do
            res[#res + 1] = { userId = uid, nickname = map[uid] or "未知" }
        end
        if opts.onSuccess then opts.onSuccess(res) end
    end
    -- 2026-12-09 12:00:00 UTC -> 北京 2026-12-09 20:00:00 -> 2026W50
    local mockTime = function() return 1796817600 end

    LeaderboardService.SetMocks(mockCloud, mockNick, mockTime)
    V.assert(LeaderboardService.GetServerWeekKey() == "2026W50", "ISO 周号应为 2026W50，实际=" .. tostring(LeaderboardService.GetServerWeekKey()))

    local subOk = false
    LeaderboardService.SubmitProgress(s, true, function(ok) subOk = ok end)
    V.assert(subOk and savedCount == 1, "在线 SubmitProgress 应成功批量保存")
    V.assert((store.iscores.wb_lb_v1_val or 0) > 0, "市值榜分数应已写入")
    V.assert((store.iscores.wb_lb_v1_p2day or 0) > 0, "盘店速通榜天数应已写入")
    V.assert((store.iscores.wb_lb_v1_gradday or 0) > 0, "毕业速通榜天数应已写入")
    V.assert((store.iscores["wb_lb_v1_wk_2026W50"] or 0) > 0, "周榜应已写入 2026W50 键")
    V.assert(store.values.wb_lb_v1_meta and store.values.wb_lb_v1_meta.nickname == nil, "meta 中严禁写入玩家昵称")

    -- 校验未毕业新档不会向升序榜写入 0
    local freshS = State.New(nil, {})
    freshS.cash = 128
    SaveService.prefs.lbRecords = { bestPhase2Day = 0, bestGraduatedDay = 0, peakValuation = 0, bestWeekKey = "", bestWeekVal = 0 }
    store.iscores.wb_lb_v1_p2day = nil
    store.iscores.wb_lb_v1_gradday = nil
    LeaderboardService.SubmitProgress(freshS, true)
    V.assert(store.iscores.wb_lb_v1_p2day == nil and store.iscores.wb_lb_v1_gradday == nil, "未达成进度时绝不向升序榜写入0")

    -- 重新提交完整进度后拉榜验证昵称与排名
    LeaderboardService.SubmitProgress(s, true)
    local fetchRes = nil
    LeaderboardService.FetchBoard("valuation", 1, 6, true, function(res) fetchRes = res end, s)
    V.assert(fetchRes and fetchRes.ok and #fetchRes.entries == 3 and fetchRes.total == 3, "FetchBoard 应返回3条真实排行")
    V.assert(fetchRes.entries[1].nickname == "南城首富" and fetchRes.entries[2].isMe and fetchRes.entries[2].nickname == "测试老板",
        "GetUserNickname 昵称映射及本人高亮应准确")
    V.assert(fetchRes.myRank == 2, "myRank 应为 2")

    -- UI 无报错烟测
    TitleScreen.Refresh()
    LeaderboardModal.Open("valuation")
    LeaderboardModal.Open("p2_speed")
    LeaderboardModal.Open("grad_speed")
    LeaderboardModal.Open("weekly")
    LeaderboardModal.Close()

    HudP2.Refresh()
    ModalRouter.OpenManage(2)
    ModalGrid.Close()
    EsportsMatchModal.Open()
    EsportsMatchModal.Close()

    local p1State = State.New(nil, {})
    GameEngine.state = p1State
    PhoneModal.OpenHome()
    PhoneModal.Close()

    LeaderboardService.SetMocks(nil, nil, nil)
    LeaderboardService.ClearCache()
    print("[PASS] 5&6. 云变量排行榜与全 UI 烟测全部通过")
end)

V.atFrame(16, function()
    V.finish()
end)
