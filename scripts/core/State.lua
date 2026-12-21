-- ============================================================================
-- State: 完整游戏状态模型、构造、迁移、进度评估与序列化
-- ============================================================================
local State = {}

State.VERSION = 2

local function clamp(v, lo, hi)
    lo = lo or 0
    hi = hi or 100
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end
State.Clamp = clamp

local function deepCopy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do
        out[k] = deepCopy(v)
    end
    return out
end
State.DeepCopy = deepCopy

function State.New(originCfg, ngPlusMeta)
    originCfg = originCfg or {
        id = "street",
        name = "精神小伙",
        cash = 68,
        st = { en = 68, fu = 45, mo = 58, he = 80, hy = 50, fm = 8 },
        skills = { gold = 10, raid = 5, boost = 5, companion = 5, private = 0, account = 5 },
        trustBonus = {},
        chronic = { cervical = 0, stomach = 0, insomnia = 0 },
    }
    ngPlusMeta = ngPlusMeta or {}
    local st0 = originCfg.st or {}
    local sk0 = originCfg.skills or {}
    local ch0 = originCfg.chronic or {}
    local tb0 = originCfg.trustBonus or {}

    local s = {
        version = State.VERSION,
        savedAt = 0,
        lastSavedAt = 0,
        saveSeq = 0,
        originId = originCfg.id or "street",
        playerName = originCfg.name or "精神小伙",
        ngPlusCount = ngPlusMeta.ngPlusCount or 0,
        ngPlusUnlocked = ngPlusMeta.ngPlusUnlocked or false,
        endingsUnlocked = deepCopy(ngPlusMeta.endingsUnlocked or {}),
        seenUpdateNoteId = ngPlusMeta.seenUpdateNoteId or "",
        redeemedCodes = deepCopy(ngPlusMeta.redeemedCodes or {}),

        phase = 1,            -- 1: 挂壁搬砖篇, 2: 网吧老板篇
        chapter = 0,          -- 0: 序章, 1..4: 一阶段, 5..8: 二阶段
        ended = false,
        endingId = nil,
        endlessMode = false,
        tutorialStep = 1,     -- 1: 选座, 2: 开工, 3: 吃喝/出金, 0: 完成
        day = 1,
        minute = 18 * 60,     -- Day 1 傍晚 18:00 落地南城
        speedMul = 1,         -- 1 | 2
        paused = false,
        cash = originCfg.cash or 68,
        uiVer = 1,

        p1 = {
            cardBalance = 0,        -- 网吧上网卡余额（仅用于刷卡上机/换区/包夜扣费）
            idVerified = false,     -- 前台苏晚晴实名身份证核验完成标志
            pcOnline = false,       -- 当前是否正在刷卡上机中
            pcSessionMinutes = 0,   -- 本次上机已持续分钟数
            pcSessionCost = 0,      -- 本次上机累计扣卡网费
            hasEverBooted = false,  -- 是否已完成过第一次上机开机
            companionFans = 0,      -- 《比心连麦》粉丝数量（0起号，养高后解锁高额打赏）
            fansFameTier = 0,       -- 每200粉丝触发一次名气里程碑
            boostDispatch = {       -- 全品类企聊派单群队列（第2天10点后起步，含秒抢肥单/拼手速急单/冷门无人抢单）
                active = nil,
                offers = {},
                drySpell = false,
                nextSpawnAt = 2 * 1440 + 10 * 60,
                seq = 0,
            },
            orderGroup = {          -- 企聊「极速搬砖派单群」群聊消息流与未读数
                messages = {},
                unread = false,
                unreadCount = 0,
                lastShoutAt = -999,
                seq = 0,
                seeded = false,
            },
            mustRest = false,       -- 精力耗尽必须休息回满标记
            seenLowHungerAlert = false, -- 首次饱腹<20精力双扣弹窗标记
            loan = {                -- 豹哥应急周转账本
                principal = 0,
                totalOwed = 0,
                dailyRate = 0.12,
                dueDay = 0,
                overdueDays = 0,
                borrowedCount = 0,
            },
            phoneLogs = {},         -- 手机绿泡泡分联系人真实时间线聊天记录 { npcId = { {from, text}, ... } }
            phoneShakeDay = 0,      -- 今日「网吧扩列」日次标记
            phoneBuffs = {          -- 手机人脉实质短效增益
                liuBoostSlices = 0,
                bossladySlices = 0,
                haogeSlices = 0,
                haogeRocketGiven = false,
                kshenSlices = 0,
                feijieBoostOrder = false,
                laozhaoDiscount = false,
                gearDiscount = false,
            },
            memLoad = 0,            -- 大厅老机内存压力 0..100
            cycleIndex = 1,         -- 当前第几个精力周期
            lastCycleSummary = nil, -- 上一精力周期结算快照
            crew = {                -- 网吧在场人物与订单中心（企聊接单交付 / 常驻小弟 / 发薪博弈）
                rep = st0.fm or 8,
                members = {},
                orderPool = {},
                acceptedOrders = {},
                pendingPayouts = {},
                visitors = {},
                lastDailyVisitDay = 0,
                lastPostCycle = 0,
                lastNpcOrderCycle = 0,
                orderSeq = 0,
                unreadOrder = false,
                treatBonus = {},
            },
            flips = {               -- 网吧二手捡漏货摊与个人货架
                offers = {},
                inventory = {},
                lastCycle = 0,
                seq = 0,
                profitTotal = 0,
            },
            tournament = {          -- 极速杯夜场水友赛
                active = nil,
                lastCycle = 0,
                titlesWon = 0,
            },
            talents = {             -- 技能养成（纯粹技能点升级 + 30项成就里程碑）
                pts = 0,
                levels = {},
                claimedMilestones = {},
                stats = {
                    roundsDone = 0,
                    ordersSelfDone = 0,
                    ordersCrewDone = 0,
                    memCleans = 0,
                    flipsBought = 0,
                    flipsSold = 0,
                    intelVerified = 0,
                    tournWins = 0,
                    bigReds = 0,
                    liveEvents = 0,
                    nightShiftsDone = 0,
                    nightShiftsGood = 0,
                    sniperWins = 0,
                    sniperProfit = 0,
                    auctionWins = 0,
                    auctionProfit = 0,
                },
            },
            nightShift = {          -- 极速网吧顶夜班网管记录与当前排班
                doneDay = 0,
                remindedDay = 0,
                totalDone = 0,
                sRankCount = 0,
                profitTotal = 0,
                active = nil,
            },
            idSniper = {            -- 新游抢注 · 靓号 / 热服短 ID / 初始号
                lastRefreshDay = 0,
                seq = 0,
                offers = {},
                holdings = {},
                unread = false,
                profitTotal = 0,
                snipedCount = 0,
                soldCount = 0,
            },
            auction = {             -- 拍卖行大宗倒爷（6种版本材料 + 风声 + 持仓）
                lastTickSlot = 0,
                lastPatchDay = 1,
                nextPatchDay = 3,
                items = {},
                holdings = {},
                rumors = {},
                unread = false,
                profitTotal = 0,
                profitableTrades = 0,
                notifiedPatchDay = 0,
            },
            peripherals = {},       -- 桌边外设槽位(仅限外设替换网吧配置，最多5槽: keyboard/mouse/headset/mic/cooler)
            privateBoss = {         -- 水吧论坛发帖引流 + 私人老板加企聊多轮谈单系统
                seq = 0,
                activePost = nil,
                postHistoryCount = 0,
                lastPostAt = 0,
                bosses = {},
            },
            browser = {             -- 电脑内置【咸鱼淘货 + 水吧论坛情报】浏览器状态
                offers = {},
                inventory = {},
                intel = {},
                lastRefreshCycle = 0,
                lastIntelDay = 0,
                seq = 0,
                unreadOffers = false,
                unreadIntel = false,
                profitTotal = 0,
                dealsClosed = 0,
                scamsDodged = 0,
                flipCoupon = false,
                activeDeskAlert = nil,
                deskEffSlices = 0,
                alertCdSlices = 0,
            },
            esports = {             -- 手机【电竞赛事】APP 状态
                selectedGame = "gold",
                cycleIndex = 1,
                bracket = nil,
                lastResult = nil,
                titlesWon = 0,
                totalPrize = 0,
                playedCount = 0,
            },
            npcDaily = {},          -- 每日绿泡泡联系人聊过/动作冷却标记
            gold = 0,
            wallets = {
                gold = 0,
                raid = 0,
                private = 0,
            },
            seenTips = {},
            skill = {
                gold = sk0.gold or 10,
                raid = sk0.raid or 5,
                boost = sk0.boost or 5,
                companion = sk0.companion or 5,
                private = sk0.private or 0,
                account = sk0.account or 5,
                tetris = sk0.tetris or 5,
                siege = sk0.siege or 5,
                miner = sk0.miner or 5,
                merge = sk0.merge or 5,
                match3 = sk0.match3 or 5,
                brick = sk0.brick or 5,
            },
            skillFameTier = {},
            st = {
                en = st0.en or 68,
                fu = st0.fu or 45,
                mo = st0.mo or 58,
                he = st0.he or 80,
                hy = st0.hy or 50,
                fm = st0.fm or 8,
            },
            chronic = {
                cervical = ch0.cervical or 0,
                stomach = ch0.stomach or 0,
                insomnia = ch0.insomnia or 0,
            },
            seat = "hall",
            dualOpen = false,
            activity = nil,         -- nil | "gold" | "raid" | "boost" | "companion" | "private" | "account"
            windows = {},           -- 多开窗口列表 { id, key, mode, label, sessionCash, sessionGold, sessionSlices, sessionLogs, ... }
            activeWinIdx = 0,       -- 当前置顶选中窗口下标
            nextWinId = 1,
            raidTier = 1,           -- 1: 裸跑(0), 2: 半装(15), 3: 满配(60)
            workMode = {
                gold = 1, raid = 1, boost = 1, companion = 1, private = 1, account = 1,
            },
            goldPotionSlices = 0,
            privateBonus = false,
            sessionCash = 0,
            sessionGold = 0,
            sessionSlices = 0,
            sessionLogs = {},
            activeBuddy = nil,
            buddySlicesLeft = 0,
            buddyBonusEarned = 0,
            accountTeams = 0,
            seatNo = 38,
            deskItems = {},         -- 桌边实物摆件（最多3件）：{ id, name, icon, hot }
            deskTrash = 0,          -- 桌面空罐/泡面桶垃圾数量 0..4
            bgmPlaying = false,     -- 电脑内云端歌单摸鱼听歌开关
            hallLagActive = false,  -- 大厅老机卡顿弹窗状态
            qqUnread = false,       -- 桌面企聊未读提醒
            qqReplied = {},         -- 已回复企聊消息 id
            lowBalWarnedDay = 0,
            dawnNotifiedDay = 0,
            suwanqing = {
                trust = 18,
                chattedDay = 0,
                giftedDay = 0,
                teaDay = 0,
                shelfDay = 0,
                posDay = 0,
                supperDay = 0,
                dailyActionDay = 0,
                dailyActions = 0,
                retainUnlocked = false,
            },
            buddies = {
                ajie   = { trust = 4, chattedDay = 0, treatedDay = 0, debt = 0 },
                dapeng = { trust = 3, chattedDay = 0, treatedDay = 0, debt = 0 },
                xiaoya = { trust = 2, chattedDay = 0, treatedDay = 0, debt = 0 },
            },
            boostLeft = 0,
            boostDeposit = 0,
            boostReward = 0,
            companionSlices = 0,
            tasks = {
                day = 1,
                dailyIds = {},
                dailyClaimed = {},
                dailyStats = {},
                chestClaimed = false,
                xp = 0,
                claimedTiers = {},
                shareDiscountPerPct = 0,
                effBonus = 0,
                totalDailyDone = 0,
            },
            privateInvest = 0,
            privateDays = 0,
            privateRugged = false,
            accounts = {},          -- 最多2个养成中账号 { id, progress, target, cost }
            strongDaysLeft = 0,     -- 在强哥工作室打短工剩余天数
            strongLearned = false,  -- 学到多开技巧
            sleeping = false,
            sleepKind = nil,
            sleepLeft = 0,
            nightPass = false,
            askedNight = false,
            pendingList = {},       -- { amount, dueDay, dueMin, frozen }
            bankFrozenDays = 0,
            phoneLostDays = 0,
            hasHome = false,
            rentDueDay = 0,
            gear = {},              -- 咸鱼二手外设: mouse=true, headset=true, chairPad=true, dualBox=true
            customRig = false,      -- A2: ¥2600 自配主力机（免大厅卡顿 +1 窗口 +30% 产出）
            bestDayIncome = 0,      -- A4: 历史单日最高净收益纪录
            idlePool = 0,           -- A3: 小弟+工作室实时挂机累积待收账池
            idleAccumSec = 0,       -- A3: 实时挂机秒级余数缓冲
            _hourlySamples = {},    -- A1: 近2小时实收流水滑窗样本 { t, v }
            bigRedBag = {},         -- B6: 摸出并可择时在交易行出售的大红物品背包
            banWaveDays = 0,
            regularBonus = false,   -- 老顾客身份
            ateAt = -999,
            continuousSitSlices = 0,
            totalSentMom = 0,
            dayJobDoneDay = 0,
            totalEarnedP1 = 0,
            lifetimeGoldSold = 0,
            scamCount = 0,
            banCount = 0,
            clinicCount = 0,
            clinicDay = 0,
            dailyLedger = {
                day = 1,
                income = 0,
                expense = 0,
                cardSpent = 0,
                inc = {},
                exp = {},
                gold = { gold = 0, raid = 0, private = 0 },
                bigReds = 0,
                bestSingle = 0,
            },
            lastDailySummary = nil,
            pendingDailySummary = false,
            assetHistory = {},      -- 每日盘店资产进度快照 { { day, assets, cash, delta }, ... }
            redbullDay = 0,         -- 能量饮上次购买日（每日限2瓶）
            redbullCount = 0,       -- 今日已购能量饮瓶数
            adBuffs = {
                needFreezeDays = 0,
                dailyBonusClaimedDay = 0,
                dailyBonusLastAmt = 0,
                dailyBonusLastPct = 0,
                feijieFavorDays = 0,
                energyCycleId = 1,
                doubleYieldMins = 0,
                airdropPity = 0,
                airdropSharesWon = 0,
                cornerAdDay = 0,
                doubleYieldClaimsToday = 0,
                premiumSellClaimsToday = 0,
                airdropClaimsToday = 0,
                lastCornerAdKey = "",
            },
        },

        studio = {
            unlocked = false,
            seats = 0,              -- VIP包厢连座机位数 (3..5)
            pcs = 0,                -- 兼容字段（镜像 seats）
            assignedIds = {},       -- 入驻包厢的高好感(>=82)小弟 id 列表
            workers = {},           -- 兼容旧档字段
            vaultCash = 0,          -- 待收菜现金箱
            vaultHours = 0,         -- 累计挂机未收小时 (上限24h)
            moraleBuffHours = 0,    -- 宵夜加餐 +20% 剩余小时
            spreadAccounts = false, -- 分散账号降封号风险
            dailyFeed = true,
            totalEarned = 0,
            lastReport = nil,
        },

        pandian = {
            unlocked = false,
            investigated = { ledger = false, pcs = false, xiaoliu = false, lease = false },
            askPrice = 1000000,
            minPrice = 700000,
            downPayment = 180000,
            negotiatedPrice = 1000000,
            negotiatedDown = 180000,
            pricePerShare = 6000, -- 1%交易价=网吧参考估值60%（本次接手股份按约60%折让，不拿估值当成交价）
            marketPricePerShare = 10000,
            valuationModel = 2,    -- 估值口径版本，用于安全升级旧存档
            managerTargetCost = 180000,
            bossTargetCost = 306000,
            sharePct = 0,
            totalInvested = 0,
            dividendDays = 0,
            dividendPeriodProfit = 0,
            payoutPlan = "normal",
            planLocked = false,
            totalDividends = 0,
            lastTickDay = 0,
            lastDividendDay = 0,
            lastDividendAmt = 0,
            valuationDrift = 0,
            lastValDay = 1,
            lastValDelta = 0,
            lastValPct = 0,
            debtLeft = 0,
            installmentRate = 0.15,
            bargained = false,
            completed = false,
            bossPromoted = false,
        },

        market = {
            goldPrice = 1.25,
            history = { 1.18, 1.22, 1.15, 1.20, 1.28, 1.24, 1.25 },
            trendLabel = "平稳震荡",
            prices = {
                gold = 1.25,
                raid = 1.42,
                private = 1.12,
            },
            histories = {
                gold = { 1.18, 1.22, 1.15, 1.20, 1.28, 1.24, 1.25 },
                raid = { 1.32, 1.38, 1.45, 1.36, 1.40, 1.48, 1.42 },
                private = { 1.05, 1.18, 1.26, 0.98, 1.10, 1.15, 1.12 },
            },
            trends = {
                gold = "平稳震荡",
                raid = "摸金热潮↑",
                private = "新区波动",
            },
            avgCost = {
                gold = 0,
                raid = 0,
                private = 0,
            },
            gameBooms = {
                gold      = { mul = 1.12, tier = "up",   label = "版本热图↑" },
                raid      = { mul = 1.00, tier = "flat", label = "平稳" },
                boost     = { mul = 1.05, tier = "flat", label = "平稳" },
                companion = { mul = 1.00, tier = "flat", label = "平稳" },
                private   = { mul = 0.96, tier = "flat", label = "平稳" },
                account   = { mul = 1.00, tier = "flat", label = "平稳" },
            },
            pendingForecast = {},
            shockDays = 0,
            shockText = "",
        },

        npcs = {
            mom      = { trust = 50 + (tb0.mom or 0),     met = true,  added = true,  requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            xiaoliu  = { trust = 20 + (tb0.xiaoliu or 0), met = true,  added = true,  requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            laowang  = { trust = 15 + (tb0.laowang or 0), met = true,  added = true,  requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            abiao    = { trust = 10 + (tb0.abiao or 0),   met = true,  added = true,  requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            baoge    = { trust = 10,                      met = false, added = false, requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            bosslady = { trust = 10 + (tb0.bosslady or 0),met = false, added = false, requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            haoge    = { trust = 10,                      met = false, added = false, requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            feijie   = { trust = 10,                      met = false, added = false, requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            kshen    = { trust = 10,                      met = false, added = false, requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            laoli    = { trust = 10 + (tb0.laoli or 0),   met = false, added = false, requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            laozhao  = { trust = 10,                      met = false, added = false, requestPending = false, lastCallDay = 0, unread = false, flags = {} },
            qiangge  = { trust = 5  + (tb0.qiangge or 0), met = false, added = false, requestPending = false, lastCallDay = 0, unread = false, flags = {} },
        },

        p2 = {
            cafeName = "极速网吧",
            cafeDay = 0,
            level = 1,
            xp = 0,
            xpNeed = 300,
            reputation = 3.2,
            companyCash = 0,        -- 二阶段网吧公司经营现金；个人现金仍使用顶层 cash
            ownerLoan = 0,
            pendingOperatingCost = 0,
            pendingExtIncome = 0,  -- 筹备期收到的营业外入账，延续到下一份日报
            financeMigrated = false,
            memberLiability = 0,
            memberTier = 1,        -- 1: 普通, 2: 银卡, 3: 金卡
            promoRecharge = false,
            licensed = false,
            policyBrickFriendly = false,
            policyAbiaoDesk = false,
            xiaoliuManager = false,
            suwanqingRetained = false,
            autoRestock = false,
            authority = 15,
            hardBoxOpenedDay = 0,
            hardBoxDayCount = 0,
            pendingBox = nil,
            mystery = nil,
            mysteryDay = 0,
            mysteryHistory = {},     -- 已展示案件 ID，避免短期内重复
            mysterySeenCount = 0,
            inheritedCrew = 0,
            ceremonyShown = false,
            stage = "prep",        -- "prep" | "running" | "report"
            minute = 9 * 60,       -- 营业日 09:00..24:00
            prices = {
                hall    = { day = 5,  night = 6,  overnight = 20 },
                esports = { day = 8,  night = 10, overnight = 32 },
                booth   = { day = 14, night = 16, overnight = 50 },
            },
            upgrades = {
                pc = 1,            -- 1: 老旧, 2: 主流, 3: 电竞, 4: 旗舰
                monitor = 1,       -- 1: 60Hz, 2: 144Hz, 3: 240Hz
                periph = 1,        -- 1: 杂牌, 2: 品牌, 3: 电竞
                chair = 1,         -- 1: 塑料, 2: 网椅, 3: 电竞椅
                ac = 1,            -- 1: 老化, 2: 新装
                net = 1,           -- 1: 100M, 2: 500M, 3: 千兆+加速
                diskless = 1,      -- 1: 传统硬盘, 2: 无盘还原系统
                expand = 1,        -- 1: 原店(28机), 2: 扩建隔壁铺面(52机)
            },
            _upgSchemaV2 = true,
            zones = {
                hall = true,
                esports = true,
                booth = true,
                fiveStack = false,
                stream = false,
                lounge = false,
                bar = false,
            },
            barStock = { drinks = 20, noodles = 15, meals = 5 },
            staff = {},            -- { id, name, role, wage, skill, morale }
            promoActive = nil,
            promoDays = 0,
            promoRechargeCd = 0,   -- 充100送30活动冷却天数（每次7天）
            competitor = {
                active = false,
                threat = 0,
                priceWarDays = 0,
                reviewAttackDays = 0,
                hotelOpen = false,
                countered = 0,
            },
            expansion = {
                branches = 1,
                esportsHotel = false,
                studioBranch = false,
                esportsTeam = false,
                teamWins = 0,
                empireUnlocked = false,
                brandLv = 0,
                teamTrainLv = 0,
                superWins = 0,
                superStreak = 0,
                bestSuperStreak = 0,
                lastTourneyDay = 0,
                club = {
                    formed = false,
                    roster = { top = "", jg = "", mid = "", adc = "", sup = "" },
                    rosterTier = { top = 1, jg = 1, mid = 1, adc = 1, sup = 1 },
                    roleTrain = { top = 0, jg = 0, mid = 0, adc = 0, sup = 0 },
                    roleTrainDay = { top = 0, jg = 0, mid = 0, adc = 0, sup = 0 },
                    recruitMode = "buddy",
                    synergy = 55,
                    form = 82,
                    scrimDay = 0,
                    rehabDay = 0,
                    leagueProgress = { netcafe = 1, city = 1, provincial = 1, national = 1, worlds = 1 },
                    facilities = { training = 0, coach = 0, analyst = 0, recovery = 0 },
                    cupsWon = {},
                    nationalTitles = 0,
                    worldTitles = 0,
                    totalWins = 0,
                    totalSeries = 0,
                    fans = 0,
                    lastHeadline = nil,
                },
            },
            reportHistory = {},
            adBuffs = {
                adDay = 0,
                influencerActive = false,
                influencerClaimsToday = 0,
                rivalCounterClaimsToday = 0,
                hwBoxClaimsToday = 0,
                lastP2AdKey = "",
            },
            daily = {
                revSeat = 0,
                revBar = 0,
                revRecharge = 0,
                revOther = 0,
                extIncome = 0,
                costRent = 0,
                costWage = 0,
                costRepair = 0,
                costUtil = 0,
                costStock = 0,
                costDebt = 0,
                guests = 0,
                walkedAway = 0,
                occNow = 0,
                occCap = 28,
                bubbles = {},      -- 场景气泡 { id, x, y, kind="coin"|"alert", amount, title, ttl }
                complaints = {},   -- 待处理投诉
                lastReport = nil,
                revDeltaPct = 0,
            },
            tasks = {},            -- 今日3个任务
            zoneOpen = { hall = true, esports = true, booth = true }, -- A6: 分区营业开关
            checkinDay = 0,
            checkinStreak = 0,
            checkinRealDate = "",  -- A5: 当日真实自然日签到防连刷 YYYY-MM-DD
            totalRevP2 = 0,
            totalGuestsP2 = 0,
            upgradesDone = 0,
            tournamentsWon = 0,
        },

        eventCooldowns = {},
        eventsSeenCount = 0,
        achievements = {},
        collection = { items = {}, claimedSets = {}, trophyUnlocked = false },
        story = { flags = {}, seenNodes = {}, seenChats = {}, momSeen = {}, lastMomDay = 0 },
        records = {             -- 排行榜/里程碑成绩记录
            phase2Day = 0,
            graduatedDay = 0,
            peakValuation = 0,
            bestSuperStreak = 0,
        },
        historyLog = {},           -- 最近 25 条大事件日志
        dailyLucky = {
            lastMorningDay = 0,
            trendId = "dnf_abyss",
            activeBuffs = {},
            scratchedDay = 0,
            scratchProgress = 0,
            scratchClaimed = false,
            scratchPrize = nil,
            pendingTicket = nil,
            todayDraw = nil,
            jackpotPool = 3000,
            scratchPity = 0,
            lotteryPity = 0,
            grandSharesWon = 0,
            history = {},
        },
    }
    return s
end

function State.Migrate(raw)
    if type(raw) ~= "table" then return nil end
    local s = State.New()
    local hasFinanceMarker = type(raw.p2) == "table" and raw.p2.financeMigrated == true
    local hasValuationModel = type(raw.pandian) == "table" and raw.pandian.valuationModel == 2
    local function merge(dst, src)
        for k, v in pairs(src) do
            if type(v) == "table" and type(dst[k]) == "table" then
                -- Preserve array-like tables cleanly
                if #v > 0 then
                    dst[k] = deepCopy(v)
                else
                    merge(dst[k], v)
                end
            else
                dst[k] = v
            end
        end
    end
    merge(s, raw)
    local base = s
    base.version = State.VERSION
    if base.p1 then
        if base.p1.sleepKind == "bath" then base.p1.sleepKind = "hotel" end
        base.p1.wallets = base.p1.wallets or { gold = 0, raid = 0, private = 0 }
        base.p1.seenTips = base.p1.seenTips or {}
        local wSum = (base.p1.wallets.gold or 0) + (base.p1.wallets.raid or 0) + (base.p1.wallets.private or 0)
        if (base.p1.gold or 0) > 0 and wSum <= 0 then
            base.p1.wallets.gold = base.p1.gold
        elseif wSum > 0 then
            base.p1.gold = wSum
        end
        base.p1.accountTeams = math.max(base.p1.accountTeams or 0, #(base.p1.accounts or {}))
        base.p1.buddyBonusEarned = base.p1.buddyBonusEarned or 0
        base.p1.cardBalance = base.p1.cardBalance or 0
        base.p1.pcSessionMinutes = base.p1.pcSessionMinutes or 0
        base.p1.pcSessionCost = base.p1.pcSessionCost or 0
        base.p1.companionFans = base.p1.companionFans or 0
        base.p1.fansFameTier = base.p1.fansFameTier or math.floor((base.p1.companionFans or 0) / 200)
        base.p1.skillFameTier = base.p1.skillFameTier or {}
        base.p1.skill = base.p1.skill or {}
        for _, skName in ipairs({ "gold", "raid", "boost", "companion", "private", "account", "tetris", "siege", "miner", "merge", "match3", "brick" }) do
            if base.p1.skill[skName] == nil then
                base.p1.skill[skName] = (skName == "gold" and 10) or (skName == "private" and 0) or 5
            end
        end
        base.p1.boostDispatch = base.p1.boostDispatch or {
            active = nil,
            offers = {},
            drySpell = false,
            nextSpawnAt = 2 * 1440 + 10 * 60,
            seq = 0,
        }
        base.p1.boostDispatch.offers = base.p1.boostDispatch.offers or {}
        if base.p1.boostDispatch.active and #base.p1.boostDispatch.offers == 0 then
            base.p1.boostDispatch.offers[1] = base.p1.boostDispatch.active
        end
        base.p1.boostDispatch.active = base.p1.boostDispatch.offers[1]
        base.p1.orderGroup = base.p1.orderGroup or {
            messages = {},
            unread = false,
            unreadCount = 0,
            lastShoutAt = -999,
            seq = 0,
            seeded = false,
        }
        local og = base.p1.orderGroup
        og.messages = og.messages or {}
        og.unread = (og.unread == true)
        og.unreadCount = og.unreadCount or 0
        og.lastShoutAt = og.lastShoutAt or -999
        og.seq = og.seq or 0
        og.seeded = (og.seeded == true)
        base.p1.mustRest = (base.p1.mustRest == true)
        base.p1.seenLowHungerAlert = (base.p1.seenLowHungerAlert == true)
        base.p1.assetHistory = base.p1.assetHistory or {}
        base.p1.loan = base.p1.loan or { principal = 0, totalOwed = 0, dailyRate = 0.12, dueDay = 0, overdueDays = 0, borrowedCount = 0 }
        base.p1.phoneLogs = base.p1.phoneLogs or {}
        base.p1.phoneShakeDay = base.p1.phoneShakeDay or 0
        base.p1.phoneBuffs = base.p1.phoneBuffs or {
            liuBoostSlices = 0, bossladySlices = 0, haogeSlices = 0,
            kshenSlices = 0, feijieBoostOrder = false, laozhaoDiscount = false, gearDiscount = false,
        }
        base.p1.phoneBuffs.haogeSlices = base.p1.phoneBuffs.haogeSlices or 0
        base.p1.phoneBuffs.haogeRocketGiven = (base.p1.phoneBuffs.haogeRocketGiven == true)
        base.p1.phoneBuffs.kshenSlices = base.p1.phoneBuffs.kshenSlices or 0
        base.p1.memLoad = base.p1.memLoad or 0
        base.p1.cycleIndex = base.p1.cycleIndex or 1
        base.p1.crew = base.p1.crew or { rep = 8, members = {}, orderPool = {}, acceptedOrders = {}, pendingPayouts = {}, visitors = {}, lastDailyVisitDay = 0, lastPostCycle = 0, lastNpcOrderCycle = 0, orderSeq = 0, treatBonus = {} }
        base.p1.crew.orderPool = {}
        base.p1.crew.acceptedOrders = base.p1.crew.acceptedOrders or {}
        base.p1.crew.visitors = base.p1.crew.visitors or {}
        base.p1.crew.lastDailyVisitDay = base.p1.crew.lastDailyVisitDay or 0
        base.p1.crew.unreadOrder = (base.p1.crew.unreadOrder == true)
        base.p1.st = base.p1.st or { en = 68, fu = 45, mo = 58, he = 80, hy = 50, fm = 8 }
        base.p1.st.fm = base.p1.st.fm or base.p1.crew.rep or 8
        base.p1.crew.rep = base.p1.st.fm
        base.p1.flips = base.p1.flips or { offers = {}, inventory = {}, lastCycle = 0, seq = 0, profitTotal = 0 }
        base.p1.tournament = base.p1.tournament or { active = nil, lastCycle = 0, titlesWon = 0 }
        base.p1.talents = base.p1.talents or { pts = 0, levels = {}, claimedMilestones = {}, stats = {} }
        base.p1.talents.pts = base.p1.talents.pts or 0
        base.p1.talents.levels = base.p1.talents.levels or {}
        base.p1.talents.claimedMilestones = base.p1.talents.claimedMilestones or {}
        base.p1.talents.stats = base.p1.talents.stats or {}
        for _, sk in ipairs({
            "roundsDone", "ordersSelfDone", "ordersCrewDone", "memCleans",
            "flipsBought", "flipsSold", "intelVerified", "tournWins", "bigReds", "liveEvents",
            "nightShiftsDone", "nightShiftsGood", "sniperWins", "sniperProfit", "auctionWins", "auctionProfit",
        }) do
            base.p1.talents.stats[sk] = base.p1.talents.stats[sk] or 0
        end
        base.p1.nightShift = base.p1.nightShift or {
            doneDay = 0, remindedDay = 0, totalDone = 0, sRankCount = 0, profitTotal = 0, active = nil,
        }
        base.p1.nightShift.doneDay = base.p1.nightShift.doneDay or 0
        base.p1.nightShift.remindedDay = base.p1.nightShift.remindedDay or 0
        base.p1.nightShift.totalDone = base.p1.nightShift.totalDone or 0
        base.p1.nightShift.sRankCount = base.p1.nightShift.sRankCount or 0
        base.p1.nightShift.profitTotal = base.p1.nightShift.profitTotal or 0

        base.p1.idSniper = base.p1.idSniper or {
            lastRefreshDay = 0, seq = 0, offers = {}, holdings = {}, unread = false,
            profitTotal = 0, snipedCount = 0, soldCount = 0,
        }
        base.p1.idSniper.offers = base.p1.idSniper.offers or {}
        base.p1.idSniper.holdings = base.p1.idSniper.holdings or {}
        base.p1.idSniper.profitTotal = base.p1.idSniper.profitTotal or 0
        base.p1.idSniper.snipedCount = base.p1.idSniper.snipedCount or 0
        base.p1.idSniper.soldCount = base.p1.idSniper.soldCount or 0

        base.p1.auction = base.p1.auction or {
            lastTickSlot = 0, lastPatchDay = 1, nextPatchDay = 3,
            items = {}, holdings = {}, rumors = {}, unread = false,
            profitTotal = 0, profitableTrades = 0, notifiedPatchDay = 0,
        }
        base.p1.auction.items = base.p1.auction.items or {}
        base.p1.auction.holdings = base.p1.auction.holdings or {}
        base.p1.auction.rumors = base.p1.auction.rumors or {}
        base.p1.auction.profitTotal = base.p1.auction.profitTotal or 0
        base.p1.auction.profitableTrades = base.p1.auction.profitableTrades or 0
        base.p1.peripherals = base.p1.peripherals or {}
        base.p1.privateBoss = base.p1.privateBoss or {
            seq = 0, activePost = nil, postHistoryCount = 0, lastPostAt = 0, bosses = {},
        }
        base.p1.privateBoss.bosses = base.p1.privateBoss.bosses or {}
        base.p1.browser = base.p1.browser or {
            offers = {}, inventory = {}, intel = {},
            lastRefreshCycle = 0, lastIntelDay = 0, seq = 0,
            unreadOffers = false, unreadIntel = false,
            profitTotal = 0, dealsClosed = 0, scamsDodged = 0,
            flipCoupon = false, activeDeskAlert = nil, deskEffSlices = 0, alertCdSlices = 0,
        }
        base.p1.browser.offers = base.p1.browser.offers or {}
        base.p1.browser.inventory = base.p1.browser.inventory or {}
        base.p1.browser.intel = base.p1.browser.intel or {}
        base.p1.browser.buyQuotaDay = base.p1.browser.buyQuotaDay or base.day or 1
        base.p1.browser.boughtToday = base.p1.browser.boughtToday or 0
        base.p1.browser.refreshToday = base.p1.browser.refreshToday or 0
        base.p1.esports = base.p1.esports or {
            selectedGame = "gold",
            cycleIndex = 1,
            bracket = nil,
            lastResult = nil,
            titlesWon = 0,
            totalPrize = 0,
            playedCount = 0,
        }
        if base.studio then
        base.studio.seats = base.studio.seats or base.studio.pcs or 0
        base.studio.pcs = base.studio.seats
        base.studio.assignedIds = base.studio.assignedIds or {}
        base.studio.workers = base.studio.workers or {}
        base.studio.vaultCash = base.studio.vaultCash or 0
        base.studio.vaultHours = base.studio.vaultHours or 0
        base.studio.moraleBuffHours = base.studio.moraleBuffHours or 0
    end
    if base.market then
            base.market.avgCost = base.market.avgCost or { gold = 0, raid = 0, private = 0 }
            base.market.gameBooms = base.market.gameBooms or {
                gold      = { mul = 1.12, tier = "up",   label = "版本热图↑" },
                raid      = { mul = 1.00, tier = "flat", label = "平稳" },
                boost     = { mul = 1.05, tier = "flat", label = "平稳" },
                companion = { mul = 1.00, tier = "flat", label = "平稳" },
                private   = { mul = 0.96, tier = "flat", label = "平稳" },
                account   = { mul = 1.00, tier = "flat", label = "平稳" },
            }
            base.market.pendingForecast = base.market.pendingForecast or {}
        end
        base.p1.npcDaily = base.p1.npcDaily or {}
        if base.npcs then
            for nid, st in pairs(base.npcs) do
                if st.added == nil then
                    st.added = (nid == "mom" or nid == "xiaoliu" or nid == "laowang" or nid == "abiao" or st.met == true)
                end
                if st.requestPending == nil then st.requestPending = false end
            end
        end
        if (base.day or 1) > 1 or (base.chapter or 0) > 0 then
            if raw.p1 and raw.p1.idVerified == nil then base.p1.idVerified = true end
            if raw.p1 and raw.p1.hasEverBooted == nil then base.p1.hasEverBooted = true end
            if raw.p1 and raw.p1.cardBalance == nil then base.p1.cardBalance = 20 end
            if raw.tutorialStep == nil then base.tutorialStep = 0 end
        end
        if not base.p1.dailyLedger then
            base.p1.dailyLedger = {
                day = base.day or 1, income = 0, expense = 0, cardSpent = 0,
                inc = {}, exp = {}, gold = { gold = 0, raid = 0, private = 0 }, bigReds = 0, bestSingle = 0,
            }
        else
            base.p1.dailyLedger.bestSingle = tonumber(base.p1.dailyLedger.bestSingle) or 0
        end
        base.p1.customRig = (base.p1.customRig == true)
        base.p1.bestDayIncome = tonumber(base.p1.bestDayIncome) or 0
        base.p1.idlePool = math.max(0, tonumber(base.p1.idlePool) or 0)
        base.p1.idleAccumSec = tonumber(base.p1.idleAccumSec) or 0
        if type(base.p1._hourlySamples) ~= "table" then base.p1._hourlySamples = {} end
        if type(base.p1.bigRedBag) ~= "table" then base.p1.bigRedBag = {} end
        if type(base.p1.tasks) ~= "table" then
            base.p1.tasks = {
                day = base.day or 1,
                dailyIds = {},
                dailyClaimed = {},
                dailyStats = {},
                chestClaimed = false,
                xp = 0,
                claimedTiers = {},
                shareDiscountPerPct = 0,
                effBonus = 0,
                totalDailyDone = 0,
            }
        else
            local tk = base.p1.tasks
            tk.day = math.max(1, math.floor(tonumber(tk.day) or (base.day or 1)))
            tk.dailyIds = tk.dailyIds or {}
            tk.dailyClaimed = tk.dailyClaimed or {}
            tk.dailyStats = tk.dailyStats or {}
            tk.chestClaimed = (tk.chestClaimed == true)
            tk.xp = math.max(0, math.floor(tonumber(tk.xp) or 0))
            tk.claimedTiers = tk.claimedTiers or {}
            tk.shareDiscountPerPct = math.max(0, tonumber(tk.shareDiscountPerPct) or 0)
            tk.effBonus = math.max(0, tonumber(tk.effBonus) or 0)
            tk.totalDailyDone = math.max(0, math.floor(tonumber(tk.totalDailyDone) or 0))
        end
        base.p1.clinicDay = math.max(0, math.floor(tonumber(base.p1.clinicDay) or 0))
        if type(base.p1.girlfriend) ~= "table" then
            base.p1.girlfriend = {
                trust = 55,
                brokenUp = false,
                frozenMood = nil,
                repair = 0,
                day = base.day or 1,
                todayDone = 0,
                todaySpawned = 0,
                todayReconcile = 0,
                todayChat = 0,
                firedSlots = {},
                activeReq = nil,
                unread = false,
                logs = {
                    { from = "npc", text = "刚买好双倍波波，记得早点下机" },
                    { from = "npc", img = "Textures/ui_hd/lily/selfie_01.jpg", cap = "双倍珍珠奶茶到账啦" },
                },
                album = { "selfie_01" },
                totalDone = 0,
                reqCursor = 0,
            }
        else
            local gf = base.p1.girlfriend
            gf.trust = math.max(0, math.min(100, tonumber(gf.trust) or 55))
            gf.brokenUp = (gf.brokenUp == true)
            gf.frozenMood = gf.brokenUp and math.floor(tonumber(gf.frozenMood) or (base.p1.st and base.p1.st.mo) or 50) or nil
            gf.repair = math.max(0, math.min(30, math.floor(tonumber(gf.repair) or 0)))
            gf.day = math.max(1, math.floor(tonumber(gf.day) or (base.day or 1)))
            gf.todayDone = math.max(0, math.floor(tonumber(gf.todayDone) or 0))
            gf.todaySpawned = math.max(0, math.floor(tonumber(gf.todaySpawned) or 0))
            gf.todayReconcile = math.max(0, math.floor(tonumber(gf.todayReconcile) or 0))
            gf.todayChat = math.max(0, math.floor(tonumber(gf.todayChat) or 0))
            gf.firedSlots = gf.firedSlots or {}
            gf.logs = gf.logs or {}
            gf.album = gf.album or { "selfie_01" }
            gf.totalDone = math.max(0, math.floor(tonumber(gf.totalDone) or 0))
            gf.reqCursor = math.max(0, math.floor(tonumber(gf.reqCursor) or 0))
        end
        if type(base.collection) ~= "table" then
            base.collection = { items = {}, claimedSets = {}, trophyUnlocked = false }
        else
            base.collection.items = base.collection.items or {}
            base.collection.claimedSets = base.collection.claimedSets or {}
            base.collection.trophyUnlocked = (base.collection.trophyUnlocked == true)
        end
        if type(base.story) ~= "table" then
            base.story = { flags = {}, seenNodes = {}, seenChats = {}, momSeen = {}, lastMomDay = 0 }
        else
            base.story.flags = base.story.flags or {}
            base.story.seenNodes = base.story.seenNodes or {}
            base.story.seenChats = base.story.seenChats or {}
            base.story.momSeen = base.story.momSeen or {}
            base.story.lastMomDay = tonumber(base.story.lastMomDay) or 0
        end
        base.lastSavedAt = tonumber(raw.lastSavedAt or base.lastSavedAt or 0) or 0
        base.p1.suwanqing = base.p1.suwanqing or {
            trust = 18, chattedDay = 0, giftedDay = 0, teaDay = 0,
            shelfDay = 0, posDay = 0, supperDay = 0, retainUnlocked = false,
        }
        base.p1.suwanqing.shelfDay = base.p1.suwanqing.shelfDay or 0
        base.p1.suwanqing.posDay = base.p1.suwanqing.posDay or 0
        base.p1.suwanqing.supperDay = base.p1.suwanqing.supperDay or 0
        base.p1.suwanqing.dailyActionDay = base.p1.suwanqing.dailyActionDay or 0
        base.p1.suwanqing.dailyActions = base.p1.suwanqing.dailyActions or 0
        base.p1.suwanqing.retainUnlocked = (base.p1.suwanqing.retainUnlocked == true)
        base.p1.redbullDay = math.max(0, math.floor(tonumber(base.p1.redbullDay) or 0))
        base.p1.redbullCount = math.max(0, math.floor(tonumber(base.p1.redbullCount) or 0))
        if type(base.p1.windows) == "table" and #base.p1.windows > 0 then
            local Games = require("config/Games")
            local wins = base.p1.windows
            local actIdx = math.max(1, math.min(#wins, math.floor(tonumber(base.p1.activeWinIdx) or 1)))
            local keepWin = wins[actIdx] or wins[1]
            local keepKey = keepWin and keepWin.key
            local keepG = keepKey and Games.Get(keepKey) or nil
            if keepWin and keepG then
                local isSingle = (keepG.exclusive == true) or (keepG.multiMode == "single") or (keepG.multiMode ~= "multi")
                local maxTotal = (base.p1.customRig == true) and ((Games.MAX_WINDOWS or 4) + 1) or (Games.MAX_WINDOWS or 4)
                local cap = isSingle and 1 or math.min(keepG.maxSame or 1, maxTotal)
                local kept = {}
                local keptSet = {}
                if isSingle then
                    kept[1] = keepWin
                    keptSet[keepWin] = true
                else
                    for _, w in ipairs(wins) do
                        if w and w.key == keepKey and #kept < cap then
                            kept[#kept + 1] = w
                            keptSet[w] = true
                        end
                    end
                    if #kept == 0 then
                        kept[1] = keepWin
                        keptSet[keepWin] = true
                    end
                end
                for _, w in ipairs(wins) do
                    if w and not keptSet[w] then
                        if w.key == "boost" and (w.boostLeft or 0) > 0 and (tonumber(w.boostDeposit) or 0) > 0 then
                            base.cash = (tonumber(base.cash) or 0) + math.floor(tonumber(w.boostDeposit) or 0)
                        end
                    end
                end
                local short = keepG.short or keepKey
                local newActIdx = 1
                for i, w in ipairs(kept) do
                    w.label = (i == 1) and short or (short .. "·" .. i)
                    if w == keepWin then newActIdx = i end
                end
                base.p1.windows = kept
                base.p1.activeWinIdx = newActIdx
                base.p1.activity = keepKey
            end
        end
    end
    if base.p2 then
        base.p2.suwanqingRetained = (base.p2.suwanqingRetained == true)
        base.p2.autoRestock = (base.p2.autoRestock == true)
        base.p2.authority = base.p2.authority or 15
        base.p2.hardBoxOpenedDay = base.p2.hardBoxOpenedDay or 0
        base.p2.hardBoxDayCount = base.p2.hardBoxDayCount or 0
        base.p2.mysteryHistory = base.p2.mysteryHistory or {}
        base.p2.mysterySeenCount = base.p2.mysterySeenCount or #base.p2.mysteryHistory
        base.p2.inheritedCrew = base.p2.inheritedCrew or 0
        base.p2.ceremonyShown = (base.p2.ceremonyShown == true)
            or (base._phase2CeremonyShown == true)
            or (base.phase == 2 and (base.p2.cafeDay or 0) > 1)
        base.p2.checkinRealDate = tostring(base.p2.checkinRealDate or "")
        if type(base.p2.competitor) ~= "table" then
            base.p2.competitor = {
                active = false, threat = 0, priceWarDays = 0,
                reviewAttackDays = 0, hotelOpen = false, countered = 0,
            }
        else
            local cp = base.p2.competitor
            cp.active = (cp.active == true)
            cp.threat = tonumber(cp.threat) or 0
            cp.priceWarDays = math.max(0, math.floor(tonumber(cp.priceWarDays) or 0))
            cp.reviewAttackDays = math.max(0, math.floor(tonumber(cp.reviewAttackDays) or 0))
            cp.hotelOpen = (cp.hotelOpen == true)
            cp.countered = tonumber(cp.countered) or 0
        end
        base.p2.reportHistory = base.p2.reportHistory or {}
        base.p2.overdraftDays = math.max(0, math.floor(tonumber(base.p2.overdraftDays) or 0))
        base.p2.promoRechargeCd = math.max(0, math.floor(tonumber(base.p2.promoRechargeCd) or 0))
        if type(base.p2.expansion) ~= "table" then
            base.p2.expansion = {
                branches = 1, esportsHotel = false, studioBranch = false, esportsTeam = false, teamWins = 0,
                empireUnlocked = false, brandLv = 0, teamTrainLv = 0, superWins = 0, superStreak = 0,
                bestSuperStreak = 0, lastTourneyDay = 0,
            }
        else
            local ex = base.p2.expansion
            ex.branches = math.max(1, math.floor(tonumber(ex.branches) or 1))
            ex.esportsHotel = (ex.esportsHotel == true)
            ex.studioBranch = (ex.studioBranch == true)
            ex.esportsTeam = (ex.esportsTeam == true)
            ex.teamWins = math.max(0, math.floor(tonumber(ex.teamWins) or 0))
            ex.empireUnlocked = (ex.empireUnlocked == true) or (ex.branches > 5)
            ex.brandLv = math.max(0, math.floor(tonumber(ex.brandLv) or 0))
            ex.teamTrainLv = math.max(0, math.floor(tonumber(ex.teamTrainLv) or 0))
            ex.superWins = math.max(0, math.floor(tonumber(ex.superWins) or 0))
            ex.superStreak = math.max(0, math.floor(tonumber(ex.superStreak) or 0))
            ex.bestSuperStreak = math.max(0, math.floor(tonumber(ex.bestSuperStreak) or 0))
            ex.lastTourneyDay = math.max(0, math.floor(tonumber(ex.lastTourneyDay) or 0))
            if type(ex.club) ~= "table" then
                ex.club = {
                    formed = (ex.esportsTeam == true),
                    roster = { top = "", jg = "", mid = "", adc = "", sup = "" },
                    rosterTier = { top = 1, jg = 1, mid = 1, adc = 1, sup = 1 },
                    roleTrain = { top = 0, jg = 0, mid = 0, adc = 0, sup = 0 },
                    roleTrainDay = { top = 0, jg = 0, mid = 0, adc = 0, sup = 0 },
                    recruitMode = "buddy",
                    synergy = 55,
                    form = 82,
                    scrimDay = 0,
                    rehabDay = 0,
                    leagueProgress = { netcafe = 1, city = 1, provincial = 1, national = 1, worlds = 1 },
                    facilities = { training = 0, coach = 0, analyst = 0, recovery = 0 },
                    cupsWon = {},
                    nationalTitles = 0,
                    worldTitles = 0,
                    totalWins = 0,
                    totalSeries = 0,
                    fans = 0,
                    lastHeadline = nil,
                }
            else
                local c = ex.club
                c.formed = (c.formed == true) or (ex.esportsTeam == true)
                if type(c.roster) ~= "table" then c.roster = { top = "", jg = "", mid = "", adc = "", sup = "" } end
                if type(c.rosterTier) ~= "table" then c.rosterTier = { top = 1, jg = 1, mid = 1, adc = 1, sup = 1 } end
                if type(c.roleTrain) ~= "table" then c.roleTrain = { top = 0, jg = 0, mid = 0, adc = 0, sup = 0 } end
                if type(c.roleTrainDay) ~= "table" then c.roleTrainDay = { top = 0, jg = 0, mid = 0, adc = 0, sup = 0 } end
                if c.recruitMode ~= "buddy" and c.recruitMode ~= "star" then c.recruitMode = "buddy" end
                c.synergy = math.max(0, math.min(100, math.floor(tonumber(c.synergy) or 55)))
                c.form = math.max(0, math.min(100, math.floor(tonumber(c.form) or 82)))
                c.scrimDay = math.max(0, math.floor(tonumber(c.scrimDay) or 0))
                c.rehabDay = math.max(0, math.floor(tonumber(c.rehabDay) or 0))
                if type(c.leagueProgress) ~= "table" then
                    c.leagueProgress = { netcafe = 1, city = 1, provincial = 1, national = 1, worlds = 1 }
                end
                if type(c.facilities) ~= "table" then c.facilities = { training = 0, coach = 0, analyst = 0, recovery = 0 } end
                if type(c.cupsWon) ~= "table" then c.cupsWon = {} end
                c.nationalTitles = math.max(0, math.floor(tonumber(c.nationalTitles) or 0))
                c.worldTitles = math.max(0, math.floor(tonumber(c.worldTitles) or 0))
                c.totalWins = math.max(0, math.floor(tonumber(c.totalWins) or 0))
                c.totalSeries = math.max(0, math.floor(tonumber(c.totalSeries) or 0))
                c.fans = math.max(0, math.floor(tonumber(c.fans) or 0))
            end
        end
        if type(base.p2.zoneOpen) ~= "table" then
            base.p2.zoneOpen = { hall = true, esports = true, booth = true }
        else
            if base.p2.zoneOpen.hall == nil then base.p2.zoneOpen.hall = true end
            if base.p2.zoneOpen.esports == nil then base.p2.zoneOpen.esports = true end
            if base.p2.zoneOpen.booth == nil then base.p2.zoneOpen.booth = true end
        end
        if base.p2.upgrades and raw.p2 and not raw.p2._upgSchemaV2 then
            local dl = tonumber(raw.p2.upgrades and raw.p2.upgrades.diskless) or 0
            local ex = tonumber(raw.p2.upgrades and raw.p2.upgrades.expand) or 0
            base.p2.upgrades.diskless = (dl >= 1) and 2 or 1
            base.p2.upgrades.expand = (ex >= 1) and 2 or 1
        end
        base.p2._upgSchemaV2 = true
        if type(base.p2.adBuffs) ~= "table" then
            base.p2.adBuffs = {
                adDay = 0,
                influencerActive = false,
                influencerClaimsToday = 0,
                rivalCounterClaimsToday = 0,
                hwBoxClaimsToday = 0,
                lastP2AdKey = "",
            }
        else
            local ab2 = base.p2.adBuffs
            ab2.adDay = math.max(0, math.floor(tonumber(ab2.adDay) or 0))
            ab2.influencerActive = (ab2.influencerActive == true)
            ab2.influencerClaimsToday = math.max(0, math.floor(tonumber(ab2.influencerClaimsToday) or 0))
            ab2.rivalCounterClaimsToday = math.max(0, math.floor(tonumber(ab2.rivalCounterClaimsToday) or 0))
            ab2.hwBoxClaimsToday = math.max(0, math.floor(tonumber(ab2.hwBoxClaimsToday) or 0))
            ab2.lastP2AdKey = type(ab2.lastP2AdKey) == "string" and ab2.lastP2AdKey or ""
        end
    end
    if base.phase == 2 and base.p2 then
        if not hasFinanceMarker and (type(raw.p2) ~= "table" or raw.p2.companyCash == nil) and raw.cash ~= nil then
            local legacyCash = tonumber(raw.cash) or 0
            if legacyCash > 0 then
                -- 旧档混合余额按75%公司周转、25%个人储蓄拆分，两者相加严格等于原余额，不凭空发钱。
                local company = math.floor(legacyCash * 0.75 + 0.5)
                base.p2.companyCash = company
                base.cash = legacyCash - company
            else
                -- 旧档透支继续留在公司账，保留经营破产风险。
                base.p2.companyCash = legacyCash
                base.cash = 0
            end
            base.p2.financeMigrated = true
        else
            base.p2.companyCash = tonumber(base.p2.companyCash) or 0
            base.cash = tonumber(base.cash) or 0
        end
    elseif base.p2 then
        base.p2.companyCash = tonumber(base.p2.companyCash) or 0
    end
    if base.pandian then
        local pd = base.pandian
        pd.investigated = pd.investigated or { ledger = false, pcs = false, xiaoliu = false, lease = false }
        pd.sharePct = math.max(0, math.min(100, math.floor(tonumber(pd.sharePct) or 0)))
        if base.phase == 2 and pd.sharePct == 0 then
            -- 兼容旧版盘店存档：已买断默认视为大股东或独资老板
            pd.sharePct = ((pd.debtLeft or 0) > 0) and 51 or 100
            pd.debtLeft = 0
            pd.completed = true
            pd.bossPromoted = true
        end
        if not hasValuationModel then
            -- 旧版50万基准 -> 新版100万基准：按旧版谈价比例折算挂牌估值，涨幅只保留60%且封顶30万，防止旧档复利滚过头。
            local oldRaw = raw.pandian or {}
            local oldAsk = math.max(500000, tonumber(oldRaw.askPrice) or 500000)
            local oldNeg = tonumber(oldRaw.negotiatedPrice) or oldAsk
            local oldDrift = math.max(0, oldAsk - 500000)
            local retainedDrift = math.min(300000, math.floor(oldDrift * 0.60 + 0.5))
            local negRatio = math.max(0, math.min(1, oldNeg / oldAsk))
            pd.askPrice = 1000000 + retainedDrift
            pd.negotiatedPrice = math.max(700000 + retainedDrift, math.floor(pd.askPrice * negRatio + 0.5))
            pd.minPrice = 700000
            pd.valuationDrift = retainedDrift
            pd.valuationModel = 2
        end
        pd.askPrice = 1000000 + math.max(0, math.min(300000, math.floor(tonumber(pd.valuationDrift) or 0)))
        pd.valuationDrift = math.max(0, math.min(300000, pd.askPrice - 1000000))
        pd.minPrice = 700000
        pd.negotiatedPrice = math.max(700000 + pd.valuationDrift, math.min(pd.askPrice, tonumber(pd.negotiatedPrice) or pd.askPrice))
        pd.marketPricePerShare = math.max(1, math.floor(pd.askPrice / 100))
        local negPerPct = math.floor(pd.negotiatedPrice / 100)
        local taskCut = math.max(0, tonumber(base.p1 and base.p1.tasks and base.p1.tasks.shareDiscountPerPct) or 0)
        local floorPrice = math.floor((1000000 - 300000) * 0.60 / 100)
        pd.pricePerShare = math.max(1, math.max(floorPrice, math.floor(negPerPct * 0.60 + 0.5)) - taskCut)
        pd.managerTargetCost = 30 * pd.pricePerShare
        pd.bossTargetCost = 51 * pd.pricePerShare
        pd.downPayment = tonumber(pd.downPayment) or pd.managerTargetCost
        pd.negotiatedDown = tonumber(pd.negotiatedDown) or pd.managerTargetCost
        pd.totalInvested = tonumber(pd.totalInvested) or (pd.sharePct * pd.pricePerShare)
        pd.dividendDays = math.max(0, math.floor(tonumber(pd.dividendDays) or 0))
        pd.dividendPeriodProfit = tonumber(pd.dividendPeriodProfit) or 0
        if pd.payoutPlan ~= "retain" and pd.payoutPlan ~= "growth" then pd.payoutPlan = "normal" end
        pd.planLocked = pd.planLocked == true
        base.p2.ownerLoan = math.max(0, math.floor(tonumber(base.p2.ownerLoan) or 0))
        base.p2.pendingOperatingCost = math.max(0, math.floor(tonumber(base.p2.pendingOperatingCost) or 0))
        base.p2.pendingExtIncome = math.max(0, math.floor(tonumber(base.p2.pendingExtIncome) or 0))
        pd.totalDividends = tonumber(pd.totalDividends) or 0
        pd.lastTickDay = math.floor(tonumber(pd.lastTickDay) or 0)
        pd.lastDividendDay = math.floor(tonumber(pd.lastDividendDay) or 0)
        pd.lastDividendAmt = tonumber(pd.lastDividendAmt) or 0
        pd.lastValDay = math.max(1, math.floor(tonumber(pd.lastValDay) or 1))
        pd.lastValDelta = math.max(0, math.floor(tonumber(pd.lastValDelta) or 0))
        pd.lastValPct = tonumber(pd.lastValPct) or 0
        pd.bossPromoted = (pd.bossPromoted == true) or (pd.sharePct > 50)
    end
    if base.studio then
        base.studio.seats = base.studio.seats or base.studio.pcs or 0
        base.studio.pcs = base.studio.seats
        base.studio.assignedIds = base.studio.assignedIds or {}
        base.studio.workers = base.studio.workers or {}
        base.studio.vaultCash = base.studio.vaultCash or 0
        base.studio.vaultHours = base.studio.vaultHours or 0
        base.studio.moraleBuffHours = base.studio.moraleBuffHours or 0
    end
    if base.market then
        base.market.prices = base.market.prices or { gold = base.market.goldPrice or 1.25, raid = 1.42, private = 1.12 }
        base.market.histories = base.market.histories or {
            gold = base.market.history or { 1.18, 1.22, 1.15, 1.20, 1.28, 1.24, 1.25 },
            raid = { 1.32, 1.38, 1.45, 1.36, 1.40, 1.48, 1.42 },
            private = { 1.05, 1.18, 1.26, 0.98, 1.10, 1.15, 1.12 },
        }
        base.market.trends = base.market.trends or {
            gold = base.market.trendLabel or "平稳震荡",
            raid = "摸金热潮↑",
            private = "新区波动",
        }
    end
    if type(base.records) ~= "table" then
        base.records = { phase2Day = 0, graduatedDay = 0, peakValuation = 0, bestSuperStreak = 0 }
    else
        base.records.phase2Day = math.max(0, math.floor(tonumber(base.records.phase2Day) or 0))
        base.records.graduatedDay = math.max(0, math.floor(tonumber(base.records.graduatedDay) or 0))
        base.records.peakValuation = math.max(0, math.floor(tonumber(base.records.peakValuation) or 0))
        base.records.bestSuperStreak = math.max(0, math.floor(tonumber(base.records.bestSuperStreak) or 0))
    end
    return base
end

function State.ProgressScore(s)
    if not s then return 0 end
    local score = (s.day or 1) * 100 + (s.chapter or 0) * 10000
    if s.phase == 2 then
        score = score + 200000 + (s.p2.cafeDay or 0) * 500 + (s.p2.level or 1) * 2000
        score = score + ((s.p2.expansion and s.p2.expansion.branches) or 1) * 25000
    end
    if s.phase == 2 then
        score = score + math.floor(math.max(0, State.TotalAssets(s))) + math.floor(math.max(0, State.GetCompanyCash(s)))
    else
        score = score + math.floor(math.max(0, s.cash or 0))
    end
    return score
end

function State.TotalAssets(s)
    if not s then return 0 end
    local pendingSum = 0
    for _, p in ipairs((s.p1 and s.p1.pendingList) or {}) do
        pendingSum = pendingSum + (p.amount or 0)
    end
    local goldVal = 0
    if s.p1 then
        local w = s.p1.wallets
        local prices = (s.market and s.market.prices) or {}
        local gp = (s.market and s.market.goldPrice) or 1.25
        if w then
            local wSum = (w.gold or 0) + (w.raid or 0) + (w.private or 0)
            goldVal = (w.gold or 0) * (prices.gold or gp)
                    + (w.raid or 0) * (prices.raid or 1.42)
                    + (w.private or 0) * (prices.private or 1.12)
            local legacyExtra = (s.p1.gold or 0) - wSum
            if legacyExtra > 0.001 then
                goldVal = goldVal + legacyExtra * (prices.gold or gp)
            end
        else
            goldVal = (s.p1.gold or 0) * gp
        end
    end
    local cardBal = (s.p1 and s.p1.cardBalance) or 0
    local loanOwed = (s.p1 and s.p1.loan and s.p1.loan.totalOwed) or 0
    local holdingsVal = 0
    if s.p1 and s.p1.idSniper and s.p1.idSniper.holdings then
        for _, h in ipairs(s.p1.idSniper.holdings) do
            holdingsVal = holdingsVal + (h.curVal or h.estVal or h.cost or 0)
        end
    end
    if s.p1 and s.p1.auction and s.p1.auction.holdings and s.p1.auction.items then
        for id, rec in pairs(s.p1.auction.holdings) do
            local qty = (type(rec) == "table" and rec.qty) or 0
            if qty > 0 then
                local it = s.p1.auction.items[id]
                local px = (it and it.price) or (type(rec) == "table" and rec.avgCost) or 0
                holdingsVal = holdingsVal + qty * px
            end
        end
    end
    if s.market and s.market.itemMarket and s.market.itemMarket.holdings then
        local im = s.market.itemMarket
        for id, rec in pairs(im.holdings) do
            local qty = (type(rec) == "table" and rec.qty) or 0
            if qty > 0 then
                local sr = im.series and im.series[id]
                local px = (sr and sr.price) or (type(rec) == "table" and rec.avgCost) or 0
                holdingsVal = holdingsVal + qty * px
            end
        end
    end
    local vaultVal = (s.studio and s.studio.vaultCash) or 0
    local bagVal = 0
    if s.p1 and s.p1.bigRedBag and #s.p1.bigRedBag > 0 then
        local okIM, ItemMarket = pcall(require, "phase1/ItemMarket")
        if okIM and ItemMarket and ItemMarket.GetBigRedBagValue then
            bagVal = ItemMarket.GetBigRedBagValue(s)
        else
            for _, it in ipairs(s.p1.bigRedBag) do
                bagVal = bagVal + (it.baseVal or 0)
            end
        end
    end
    local equityVal = 0
    if s.pandian and (s.pandian.sharePct or 0) > 0 then
        -- 个人资产按股权参考市值计量，而不是按老王让利后的买入成本计量。
        local pxPerPct = s.pandian.marketPricePerShare
            or math.floor((s.pandian.askPrice or s.pandian.negotiatedPrice or 1000000) / 100)
        equityVal = (s.pandian.sharePct or 0) * pxPerPct
    end
    return math.max(0, (s.cash or 0) + cardBal + pendingSum + goldVal + holdingsVal + bagVal + vaultVal + equityVal - loanOwed)
end

function State.RecordAssetSnapshot(s)
    if not s or not s.p1 then return end
    local hist = s.p1.assetHistory
    if type(hist) ~= "table" then
        hist = {}
        s.p1.assetHistory = hist
    end
    local d = math.max(1, math.floor(tonumber(s.day) or 1))
    local assets = math.floor(State.TotalAssets(s) + 0.5)
    local cash = math.floor((s.cash or 0) + 0.5)
    local prevAssets = assets
    local foundIdx = nil
    for i, item in ipairs(hist) do
        if item.day == d then
            foundIdx = i
            break
        end
    end
    if foundIdx then
        if foundIdx > 1 and hist[foundIdx - 1] then
            prevAssets = hist[foundIdx - 1].assets or assets
        end
        hist[foundIdx].assets = assets
        hist[foundIdx].cash = cash
        hist[foundIdx].delta = assets - prevAssets
    else
        if #hist > 0 then
            prevAssets = hist[#hist].assets or assets
        end
        hist[#hist + 1] = {
            day = d,
            assets = assets,
            cash = cash,
            delta = (#hist > 0) and (assets - prevAssets) or 0,
        }
        while #hist > 14 do
            table.remove(hist, 1)
        end
    end
end

function State.GetCash(s)
    if not s then return 0 end
    return s.phase == 2 and State.GetCompanyCash(s) or (tonumber(s.cash) or 0)
end

function State.GetCompanyCash(s)
    if not s or not s.p2 then return 0 end
    return tonumber(s.p2.companyCash) or 0
end

function State.CanSpendCompanyCash(s, amount)
    local cost = math.max(0, tonumber(amount) or 0)
    return State.GetCompanyCash(s) >= cost
end

function State.AddCompanyCash(s, amount)
    if not s or not s.p2 then return false end
    s.p2.companyCash = State.GetCompanyCash(s) + (tonumber(amount) or 0)
    return true
end

-- 营业外收入（赛事奖金、赞助红包、事件奖励等）：只进公司公账并单列在日报，
-- 不计入“营业额”和股权分红核算，避免混淆营业收入。
function State.AddCompanyExternalIncome(s, amount, label)
    if not s or not s.p2 then return false end
    local amt = math.floor(tonumber(amount) or 0)
    if amt <= 0 then return true end
    State.AddCompanyCash(s, amt)
    local p2 = s.p2
    if p2.stage == "running" and p2.daily then
        p2.daily.extIncome = (p2.daily.extIncome or 0) + amt
    elseif p2.stage == "report" and p2.daily and p2.daily.lastReport then
        p2.daily.lastReport.extIncome = (p2.daily.lastReport.extIncome or 0) + amt
    else
        p2.pendingExtIncome = (p2.pendingExtIncome or 0) + amt
    end
    return true
end

function State.SetCompanyCash(s, amount)
    if not s or not s.p2 then return false end
    s.p2.companyCash = tonumber(amount) or 0
    return true
end

function State.SpendCompanyCash(s, amount)
    if not s or not s.p2 then return false end
    local cost = math.max(0, tonumber(amount) or 0)
    if not State.CanSpendCompanyCash(s, cost) then return false end
    s.p2.companyCash = State.GetCompanyCash(s) - cost
    return true
end

-- 强制经营支出（工资、租金等）允许账面透支，供宽限期/破产系统处理。
function State.ChargeCompanyCash(s, amount)
    if not s or not s.p2 then return false end
    s.p2.companyCash = State.GetCompanyCash(s) - (tonumber(amount) or 0)
    return true
end

-- 接手网吧时由店内收银备用金建立公司公账（不扣老板个人资金），只初始化一次。
function State.InitializeCompanyCash(s, openingCash)
    if not s or not s.p2 or s.p2.financeMigrated == true then return 0 end
    -- 接手时由网吧原有收银备用金进入公司公账，不向玩家个人余额扣一次“创业费”。
    local capital = math.max(0, math.floor(tonumber(openingCash) or 0))
    s.p2.companyCash = capital
    s.p2.financeMigrated = true
    return capital
end

function State.GetHeldDeposits(s)
    if not s or not s.p1 then return 0 end
    local dep = 0
    for _, w in ipairs(s.p1.windows or {}) do
        if w.key == "boost" and (w.boostLeft or 0) > 0 and not w.managedByCrewOrder then
            dep = dep + math.max(0, tonumber(w.boostDeposit) or 0)
        end
    end
    local cr = s.p1.crew
    if cr and cr.acceptedOrders then
        for _, ao in ipairs(cr.acceptedOrders) do
            if ao.status == "waiting" or ao.status == "running" then
                dep = dep + math.max(0, tonumber(ao.deposit) or 0)
            end
        end
    end
    return math.floor(dep + 0.5)
end

function State.EnsureDailyLedger(s)
    if not s or not s.p1 then return nil end
    local l = s.p1.dailyLedger
    if not l then
        l = {
            day = s.day or 1,
            income = 0,
            expense = 0,
            cardSpent = 0,
            inc = {},
            exp = {},
            gold = { gold = 0, raid = 0, private = 0 },
            bigReds = 0,
        }
        s.p1.dailyLedger = l
    end
    l.inc = l.inc or {}
    l.exp = l.exp or {}
    l.gold = l.gold or { gold = 0, raid = 0, private = 0 }
    return l
end

local HOURLY_SAMPLE_SKIP_CATS = {
    invest = true, shares = true, studio = true, gear = true, rig = true, home = true, loan = true,
}

local function absMinutes(s)
    if not s then return 0 end
    return ((tonumber(s.day) or 1) - 1) * 1440 + (tonumber(s.minute) or 0)
end

local function trimHourlySamples(p1, nowMin)
    if not p1 then return {} end
    p1._hourlySamples = p1._hourlySamples or {}
    local list = p1._hourlySamples
    local cutoff = nowMin - 120
    local kept = {}
    for _, pt in ipairs(list) do
        if (pt.t or 0) >= cutoff and (pt.t or 0) <= nowMin + 5 then
            kept[#kept + 1] = pt
        end
    end
    while #kept > 80 do table.remove(kept, 1) end
    p1._hourlySamples = kept
    return kept
end

local function pushHourlySample(s, delta, cat)
    if not s or not s.p1 or s.phase ~= 1 then return end
    if cat and HOURLY_SAMPLE_SKIP_CATS[cat] then return end
    local v = tonumber(delta) or 0
    if v == 0 then return end
    local nowMin = absMinutes(s)
    local kept = trimHourlySamples(s.p1, nowMin)
    kept[#kept + 1] = { t = nowMin, v = v }
end

function State.RecordCardSpent(s, amt)
    local v = tonumber(amt) or 0
    if v <= 0 then return end
    local l = State.EnsureDailyLedger(s)
    if l then l.cardSpent = (l.cardSpent or 0) + v end
    pushHourlySample(s, -v, "seat")
end

function State.RecordIncome(s, amt, cat, fxLabel)
    local v = tonumber(amt) or 0
    if v <= 0 then return end
    if v >= 1 and s and s.phase == 1 and fxLabel ~= false then
        State.TriggerCashFx(v, fxLabel)
    end
    local l = State.EnsureDailyLedger(s)
    if not l then return end
    l.income = (l.income or 0) + v
    local k = cat or "other"
    l.inc[k] = (l.inc[k] or 0) + v
    if k ~= "loan" then
        l.bestSingle = math.max(l.bestSingle or 0, v)
        if s.phase == 1 then
            State.AddDailyStat(s, "earnedToday", v)
        end
    end
    pushHourlySample(s, v, k)
end

function State.RecordExpense(s, amt, cat)
    local v = tonumber(amt) or 0
    if v <= 0 then return end
    local l = State.EnsureDailyLedger(s)
    if not l then return end
    l.expense = (l.expense or 0) + v
    local k = cat or "other"
    l.exp[k] = (l.exp[k] or 0) + v
    pushHourlySample(s, -v, k)
end

function State.RecordGoldEarned(s, curKey, wan)
    local v = tonumber(wan) or 0
    if v <= 0 then return end
    local l = State.EnsureDailyLedger(s)
    if not l then return end
    local k = curKey or "gold"
    l.gold[k] = (l.gold[k] or 0) + v
end

function State.RecordBigRed(s)
    local l = State.EnsureDailyLedger(s)
    if l then l.bigReds = (l.bigReds or 0) + 1 end
end

function State.RolloverDailyLedger(s)
    local l = State.EnsureDailyLedger(s)
    if not l then return nil end
    local finishedDay = l.day or math.max(1, (s.day or 2) - 1)
    local incAmt = l.income or 0
    local isNewRecord = (incAmt > 0) and (incAmt > (s.p1.bestDayIncome or 0))
    if isNewRecord then
        s.p1.bestDayIncome = incAmt
    end
    local snap = {
        day = finishedDay,
        income = incAmt,
        expense = l.expense or 0,
        cardSpent = l.cardSpent or 0,
        net = incAmt - (l.expense or 0),
        inc = deepCopy(l.inc or {}),
        exp = deepCopy(l.exp or {}),
        gold = deepCopy(l.gold or { gold = 0, raid = 0, private = 0 }),
        bigReds = l.bigReds or 0,
        bestSingle = l.bestSingle or 0,
        isNewRecord = isNewRecord,
        cashEnd = s.cash or 0,
        cardEnd = (s.p1 and s.p1.cardBalance) or 0,
        assetsEnd = State.TotalAssets(s),
    }
    s.p1.lastDailySummary = snap
    s.p1.dailyLedger = {
        day = s.day or (finishedDay + 1),
        income = 0,
        expense = 0,
        cardSpent = 0,
        inc = {},
        exp = {},
        gold = { gold = 0, raid = 0, private = 0 },
        bigReds = 0,
        bestSingle = 0,
    }
    s.p1.pendingDailySummary = true
    return snap
end

function State.RolloverCycleLedger(s)
    local l = State.EnsureDailyLedger(s)
    if not l then return nil end
    local cyc = (s.p1 and s.p1.cycleIndex) or 1
    local snap = {
        cycle = cyc,
        day = s.day or 1,
        income = l.income or 0,
        expense = l.expense or 0,
        cardSpent = l.cardSpent or 0,
        net = (l.income or 0) - (l.expense or 0),
        inc = deepCopy(l.inc or {}),
        exp = deepCopy(l.exp or {}),
        gold = deepCopy(l.gold or { gold = 0, raid = 0, private = 0 }),
        bigReds = l.bigReds or 0,
        bestSingle = l.bestSingle or 0,
        cashEnd = s.cash or 0,
        cardEnd = (s.p1 and s.p1.cardBalance) or 0,
        assetsEnd = State.TotalAssets(s),
    }
    s.p1.lastCycleSummary = snap
    s.p1.lastDailySummary = snap
    s.p1.cycleIndex = cyc + 1
    s.p1.talents = s.p1.talents or { pts = 0, levels = {}, claimedMilestones = {}, stats = {} }
    s.p1.dailyLedger = {
        day = s.day or 1,
        income = 0,
        expense = 0,
        cardSpent = 0,
        inc = {},
        exp = {},
        gold = { gold = 0, raid = 0, private = 0 },
        bigReds = 0,
        bestSingle = 0,
    }
    s.p1.pendingDailySummary = false
    return snap
end

--- A1: 最近2小时真实净收入速度 (¥/h)
function State.GetRecentNetPerHour(s)
    if not s or not s.p1 then return 0 end
    local nowMin = absMinutes(s)
    local samples = trimHourlySamples(s.p1, nowMin)
    if #samples == 0 then return 0 end
    local net = 0
    local minT = nowMin
    for _, pt in ipairs(samples) do
        net = net + (pt.v or 0)
        if (pt.t or nowMin) < minT then minT = pt.t end
    end
    local hours = math.max(0.5, math.min(2.0, (nowMin - minT) / 60.0))
    return math.floor((net / hours) + 0.5)
end

-- 只提高熟练后的常规搬砖收入，不放大摸金大红或梦幻珍品。
function State.FarmingMultiplier(key, skill)
    if key ~= "gold" and key ~= "account" then return 1 end
    return 1 + math.min(1, math.max(0, ((skill or 0) - 20) / 70)) * 0.50
end

--- A1: 一阶段纯估算预期毛收益/净收益 (¥/h)，严格只读无副作用
function State.EstimateIncomePerHour(s, override)
    if not s or not s.p1 then return 0, 0 end
    override = override or {}
    local Seats = require("config/Seats")
    local Games = require("config/Games")
    local p1 = s.p1
    local st = p1.st or {}
    local en = st.en or 68
    local enMul = (en >= 80 and 1.05) or (en >= 60 and 1.00) or (en >= 45 and 0.92)
        or (en >= 30 and 0.86) or (en >= 15 and 0.80) or 0.60
    local sub = 0.85 + 0.15 * (0.55 * (st.fu or 50) + 0.45 * (st.mo or 50)) / 100.0
    local eff = enMul * sub
    if (st.he or 80) < 30 then eff = eff * 0.75 end
    if (st.hy or 50) < 25 then eff = eff * 0.92 end
    if (p1.chronic and p1.chronic.cervical or 0) >= 60 then eff = eff * 0.92 end

    local seatId = override.seat or p1.seat or "hall"
    local hasRig = (override.customRig ~= nil) and override.customRig or (p1.customRig == true)
    local seat = Seats.Get(seatId)
    local gear = deepCopy(p1.gear or {})
    if override.gearId then gear[override.gearId] = true end

    if seatId == "hall" and (not hasRig) and p1.hallLagActive then
        eff = eff * 0.78
    end
    if p1.phoneBuffs and (p1.phoneBuffs.liuBoostSlices or 0) > 0 then eff = eff * 1.08 end
    if gear.chairPad then eff = eff * 1.04 end
    local sp = (s.pandian and s.pandian.sharePct) or 0
    if sp >= 10 then
        eff = eff * 1.10
    elseif sp >= 1 then
        eff = eff * 1.05
    end
    eff = math.max(0.20, math.min(1.30, eff))

    local act = override.gameKey or p1.activity or (p1.windows and p1.windows[1] and p1.windows[1].key) or "gold"
    local g = Games.Get(act)
    local sk = (p1.skill and p1.skill[act]) or 10
    local skillFactor = 0.72 + sk / 145.0
    local canDual = (seat.dualAllowed == true) or hasRig
    local dualOn = (override.dualOpen ~= nil) and override.dualOpen or (p1.dualOpen == true)
    local dualMul = (dualOn and canDual) and 1.45 or 1.0
    local rigMul = hasRig and 1.30 or 1.0
    local gearMul = 1.0
    if gear.dualBox then gearMul = gearMul * 1.12 end
    if gear.mouse then gearMul = gearMul * (act == "raid" and 1.06 or 1.03) end
    if gear.headset then gearMul = gearMul * (act == "companion" and 1.08 or 1.03) end

    local mkt = s.market or {}
    local price = (mkt.prices and mkt.prices.gold) or mkt.goldPrice or 1.25
    local boom = (mkt.gameBooms and mkt.gameBooms[act] and mkt.gameBooms[act].mul) or 1.0
    local basePerH = (g and g.category == "arcade" and 19.0)
        or (act == "raid" and 16.5) or (act == "boost" and 18.0) or (act == "companion" and 15.0)
        or (act == "account" and 24.0) or (11.4 * price)
    local winCnt = math.max(1, (p1.windows and #p1.windows or 1))
    if override.seat and seat.dualAllowed and winCnt == 1 and (not g.exclusive) then
        -- 切电竞区/包厢可顺滑双开，保守折算+12%多开潜力
        gearMul = gearMul * 1.12
    end

    local gross = basePerH * skillFactor * (seat.eff or 1.0) * eff * dualMul * rigMul * gearMul * boom
        * State.FarmingMultiplier(act, sk)
    if override.includePassive then
        local studio = s.studio or {}
        local stRate = 0
        if studio.unlocked then
            local seats = override.studioSeats or studio.seats or 3
            local cnt = math.min(seats, #(studio.assignedIds or {}))
            stRate = cnt * 28.0
        end
        local crewCnt = (p1.crew and #(p1.crew.members or {}) or 0) + (override.addCrew or 0)
        gross = gross + stRate + crewCnt * 12.0
    end
    local seatPrice = (seat.price or 4) * require("phase1/Needs").GetSeatCostFactor(s)
    local gInt = math.floor(gross + 0.5)
    local netInt = math.floor((gross - seatPrice) + 0.5)
    return gInt, netInt
end

--- A1: 二阶段纯估算日均净利润 (¥/天)，严格只读无副作用
function State.EstimateP2DailyNet(s, override)
    if not s or not s.p2 then return 0 end
    override = override or {}
    local Phase2Data = require("config/Phase2Data")
    local p2 = s.p2
    local upg = deepCopy(p2.upgrades or {})
    if override.upgId and Phase2Data.UPGRADES then
        for _, u in ipairs(Phase2Data.UPGRADES) do
            if u.key == override.upgId then
                upg[u.key] = math.min(u.maxLv or 5, (upg[u.key] or 0) + 1)
                break
            end
        end
    end

    local expLv = upg.expand or 1
    local zones = p2.zones or {}
    local zOpen = deepCopy(p2.zoneOpen or { hall = true, esports = true, booth = true })
    if override.toggleZone then
        zOpen[override.toggleZone] = not (zOpen[override.toggleZone] ~= false)
    end

    local hallCap = zOpen.hall ~= false and ((expLv >= 2) and 34 or 20) or 0
    local espCap  = zOpen.esports ~= false and ((expLv >= 2) and 14 or 8) or 0
    local boothBase = ((expLv >= 2) and 4 or 0) + (zones.fiveStack and 5 or 0) + (zones.stream and 2 or 0)
    local boothCap = zOpen.booth ~= false and boothBase or 0
    local cap = hallCap + espCap + boothCap

    local pr = p2.prices or {}
    local hp = (pr.hall and ((pr.hall.day or 5) * 0.55 + (pr.hall.night or 6) * 0.45)) or 5.5
    local ep = (pr.esports and ((pr.esports.day or 8) * 0.55 + (pr.esports.night or 10) * 0.45)) or 9.0
    local bp = (pr.booth and ((pr.booth.day or 14) * 0.55 + (pr.booth.night or 16) * 0.45)) or 15.0
    local wAvgP = (cap > 0) and ((hallCap * hp + espCap * ep + boothCap * bp) / cap) or 0

    local hwScore = (upg.pc or 1) * 0.22 + (upg.monitor or 0) * 0.14 + (upg.chair or 0) * 0.12
        + (upg.ac or 0) * 0.12 + (upg.net or 0) * 0.14 + (upg.periph or 1) * 0.08
    local hasStaff = {}
    local hadAutoCash = false
    local wages = 0
    for _, st in ipairs(p2.staff or {}) do
        hasStaff[st.id] = true
        if st.id == "suwanqing_mgr" or st.id == "xiaoliu_mgr" or st.id == "clerk_a" then
            hadAutoCash = true
        end
        wages = wages + (st.wage or 120)
    end
    local hiredNew = false
    if override.hireId and (not hasStaff[override.hireId]) and Phase2Data.STAFF_CANDIDATES then
        for _, c in ipairs(Phase2Data.STAFF_CANDIDATES) do
            if c.id == override.hireId then
                hasStaff[c.id] = true
                hiredNew = true
                local isFreeRetain = (c.id == "suwanqing_mgr" and p2.suwanqingRetained)
                if not isFreeRetain then wages = wages + (c.wage or 120) end
                break
            end
        end
    end

    local ex = p2.expansion or {}
    if ex.esportsTeam or (ex.club and ex.club.formed) then
        -- GetDailyWage 会补全旧档阵容；预估时只允许写入临时副本。
        local snapshot = { esportsTeam = ex.esportsTeam, club = deepCopy(ex.club) }
        wages = wages + require("phase2/EsportsClub").GetDailyWage({ p2 = { expansion = snapshot } })
    end
    local rep = p2.reputation or 3.2
    local repMul = 0.55 + rep * 0.22
    local occ = math.max(0.25, math.min(0.88, 0.34 * repMul * (0.7 + hwScore * 0.35)))
    if hasStaff.xiaoliu_mgr then occ = math.min(0.88, occ * 1.05) end
    local seatedAvg = cap * occ
    local activeHours = 15

    local seatRev = seatedAvg * wAvgP * activeHours * (zones.lounge and 1.12 or 1.0)
    local barRate = (zones.bar and 0.45 or 0.25) + (hasStaff.barista_c and 0.12 or 0)
    -- 按日常进货后的毛利估算，不把水吧流水当利润。
    local barRev = 0
    local mix = {drinks = 0.5, noodles = 0.26, meals = 0.12 * (1 + (upg.kitchen or 0) * 0.14)}
    for _, good in ipairs(Phase2Data.BAR_GOODS) do
        local units = seatedAvg * barRate * mix[good.key] * activeHours
        barRev = barRev + units * (good.sell - good.cost * 0.90 / good.batch)
    end

    local autoCashBonus = 0
    if (hasStaff.suwanqing_mgr or hasStaff.xiaoliu_mgr or hasStaff.clerk_a) then
        if hadAutoCash or hiredNew then autoCashBonus = 180 end
    end

    local rent = 320 + (expLv >= 2 and 260 or 0)
    local failRate = ((upg.pc or 1) == 1) and 0.04 or 0.015
    if (upg.diskless or 1) >= 2 then failRate = failRate * 0.4 end
    if hasStaff.tech_b then failRate = failRate * 0.5 end
    local repair = math.floor(cap * failRate * 140)
    local util = math.floor(140 + seatedAvg * 6 + ((upg.ac or 1) >= 2 and 60 or 30))
    local estNet = seatRev + barRev + autoCashBonus - wages - rent - repair - util
    if estNet > 0 then
        estNet = estNet * (1 - require("phase1/PanDian").GetLaoWangCutRate(s))
        estNet = estNet - require("phase2/Finance").ManagerShare(s, estNet)
    end
    return math.floor(estNet + 0.5)
end

function State.EnsureAdBuffs(s)
    if not s or not s.p1 then return nil end
    local ab = s.p1.adBuffs
    if type(ab) ~= "table" then
        ab = {}
        s.p1.adBuffs = ab
    end
    ab.needFreezeDays = math.max(0, math.floor(ab.needFreezeDays or 0))
    ab.dailyBonusClaimedDay = math.max(0, math.floor(ab.dailyBonusClaimedDay or 0))
    ab.dailyBonusLastAmt = math.max(0, math.floor(ab.dailyBonusLastAmt or 0))
    ab.dailyBonusLastPct = math.max(0, math.floor(ab.dailyBonusLastPct or 0))
    ab.feijieFavorDays = math.max(0, math.floor(ab.feijieFavorDays or 0))
    ab.energyCycleId = math.max(1, math.floor(ab.energyCycleId or 1))
    ab.doubleYieldMins = math.max(0, math.floor(ab.doubleYieldMins or 0))
    ab.airdropPity = math.max(0, math.floor(ab.airdropPity or 0))
    ab.airdropSharesWon = math.max(0, math.floor(ab.airdropSharesWon or 0))
    ab.cornerAdDay = math.max(0, math.floor(ab.cornerAdDay or 0))
    ab.doubleYieldClaimsToday = math.max(0, math.floor(ab.doubleYieldClaimsToday or 0))
    ab.premiumSellClaimsToday = math.max(0, math.floor(ab.premiumSellClaimsToday or 0))
    ab.airdropClaimsToday = math.max(0, math.floor(ab.airdropClaimsToday or 0))
    ab.lastCornerAdKey = type(ab.lastCornerAdKey) == "string" and ab.lastCornerAdKey or ""
    return ab
end

function State.EnsureP2AdBuffs(s)
    if not s or not s.p2 then return nil end
    local ab2 = s.p2.adBuffs
    if type(ab2) ~= "table" then
        ab2 = {}
        s.p2.adBuffs = ab2
    end
    ab2.adDay = math.max(0, math.floor(tonumber(ab2.adDay) or 0))
    ab2.influencerActive = (ab2.influencerActive == true)
    ab2.influencerClaimsToday = math.max(0, math.floor(tonumber(ab2.influencerClaimsToday) or 0))
    ab2.rivalCounterClaimsToday = math.max(0, math.floor(tonumber(ab2.rivalCounterClaimsToday) or 0))
    ab2.hwBoxClaimsToday = math.max(0, math.floor(tonumber(ab2.hwBoxClaimsToday) or 0))
    ab2.lastP2AdKey = type(ab2.lastP2AdKey) == "string" and ab2.lastP2AdKey or ""
    return ab2
end

function State.Bump(s)
    if not s then return end
    if s.phase == 1 and s.p1 and s.p1.st and s.p1.girlfriend and s.p1.girlfriend.brokenUp then
        s.p1.st.mo = s.p1.girlfriend.frozenMood or 50
    end
    if s.phase == 1 and s.p1 and s.p1.st and s.p1.tasks then
        local tk = State.AddDailyStat(s, "_touch", 0) and s.p1.tasks or s.p1.tasks
        local curEn = tonumber(s.p1.st.en) or 0
        if s.p1.sleeping then
            tk.lastEn = curEn
        else
            if tk.lastEn ~= nil and curEn < tk.lastEn then
                tk.dailyStats.enSpent = (tk.dailyStats.enSpent or 0) + (tk.lastEn - curEn)
            end
            tk.lastEn = curEn
        end
    end
    s.uiVer = (s.uiVer or 0) + 1
end

function State.Serialize(s)
    return deepCopy(s)
end

function State.Deserialize(tbl)
    return State.Migrate(tbl)
end

-- 运行期瞬态界面消息容器（不存盘）
State.runtime = {
    floats = {},
    toast = { text = "", t = 0 },
    activeEvent = nil,     -- { id, title, portrait, body, choices, onResolve }
    chapterBanner = nil,   -- { title, subtitle, t }
    pendingOrderResult = nil,
    pendingRestPrompt = false,
    manualExhaustedGrace = false,
    pendingNightAsk = false,
    pendingLowHungerAlert = false,
    pendingLootCard = nil,
    pendingSurpriseCards = {},
    deferredLootCards = {},
    pendingLiveEvent = nil,
    pendingDeskAlert = nil,
    pendingGroupNotice = nil,
    clearGroupOrderPopup = false,
    pendingShiftNotice = nil,
    pendingSniperNotice = nil,
    pendingAuctionNotice = nil,
    pendingRedPacketInvite = nil,
    pendingRedPacketDrop = nil,
    clearRpDropPopup = false,
    pendingFeijiePrivNotice = nil,
    pendingEsportsNotice = nil,
    pendingOfflineReport = nil,
    pendingCornerAd = nil,
    p2NudgeCooldown = 4.0,
    p2NudgeIndex = 0,
    p2NudgeDay = 0,
    p2NudgeSeen = {},
    p2ElapsedSec = 0,
    p2DismissedUntil = {},
    p2MicroDay = 0,
    p2MicroCount = 0,
    p2MicroUsed = {},
    p2WasModalBlocked = false,
    activeP2Guide = nil,
    sceneFlash = nil,
    openBossMystery = false,
    cashFxQueue = {},
    logs = {},
}

function State.ClearRuntime()
    State.runtime.floats = {}
    State.runtime.toast = { text = "", t = 0 }
    State.runtime.activeEvent = nil
    State.runtime.chapterBanner = nil
    State.runtime.pendingOrderResult = nil
    State.runtime.pendingRestPrompt = false
    State.runtime.manualExhaustedGrace = false
    State.runtime.pendingNightAsk = false
    State.runtime.pendingLowHungerAlert = false
    State.runtime.pendingLootCard = nil
    State.runtime.pendingSurpriseCards = {}
    State.runtime.deferredLootCards = {}
    State.runtime.pendingLiveEvent = nil
    State.runtime.pendingDeskAlert = nil
    State.runtime.pendingGroupNotice = nil
    State.runtime.clearGroupOrderPopup = false
    State.runtime.pendingShiftNotice = nil
    State.runtime.pendingSniperNotice = nil
    State.runtime.pendingAuctionNotice = nil
    State.runtime.pendingRedPacketInvite = nil
    State.runtime.pendingRedPacketDrop = nil
    State.runtime.clearRpDropPopup = false
    State.runtime.pendingFeijiePrivNotice = nil
    State.runtime.pendingEsportsNotice = nil
    State.runtime.pendingLilyNotice = nil
    State.runtime.cornerAdCooldown = 45.0
    State.runtime.lastSleepScene = nil
    State.runtime.pendingCornerAd = nil
    State.runtime.pendingOfflineReport = nil
    State.runtime.p2NudgeCooldown = 4.0
    State.runtime.p2NudgeIndex = 0
    State.runtime.p2NudgeDay = 0
    State.runtime.p2NudgeSeen = {}
    State.runtime.p2ElapsedSec = 0
    State.runtime.p2DismissedUntil = {}
    State.runtime.p2MicroDay = 0
    State.runtime.p2MicroCount = 0
    State.runtime.p2MicroUsed = {}
    State.runtime.p2WasModalBlocked = false
    State.runtime.activeP2Guide = nil
    State.runtime.sceneFlash = nil
    State.runtime.openBossMystery = false
    State.runtime.cashFxQueue = {}
    State.runtime.logs = {}
end

function State.TriggerCashFx(amount, label, account)
    local amt = math.floor((tonumber(amount) or 0) + 0.5)
    if amt <= 0 then return end
    local q = State.runtime.cashFxQueue
    if #q >= 8 then table.remove(q, 1) end
    q[#q + 1] = {
        amount = amt,
        label = label or string.format("+¥%d 到账!", amt),
        account = account or "company", -- 二阶段默认公司账；个人到账需显式传 personal
    }
end

function State.PushSurpriseCard(card)
    if type(card) ~= "table" or not card.name then return end
    State.runtime.pendingSurpriseCards = State.runtime.pendingSurpriseCards or {}
    local q = State.runtime.pendingSurpriseCards
    if #q >= 8 then table.remove(q, 1) end
    q[#q + 1] = card
end

function State.Float(text, color)
    local fl = State.runtime.floats
    if #fl >= 6 then table.remove(fl, 1) end
    fl[#fl + 1] = { text = tostring(text), color = color or "amber", t = 0 }
end

function State.Toast(text)
    State.runtime.toast.text = tostring(text or "")
    State.runtime.toast.t = 2.4
end

function State.AddLog(s, text)
    if s and s.historyLog then
        table.insert(s.historyLog, 1, string.format("D%d %s", s.day or 1, tostring(text)))
        if #s.historyLog > 25 then table.remove(s.historyLog) end
    end
end

function State.GetFame(s)
    local raw = (s and s.p1 and s.p1.st and s.p1.st.fm)
        or (s and s.p1 and s.p1.crew and s.p1.crew.rep)
        or 8
    return clamp(math.floor(raw + 0.5), 0, 100)
end

function State.AddFame(s, delta)
    if not s or not s.p1 then return 8 end
    s.p1.st = s.p1.st or { en = 68, fu = 45, mo = 58, he = 80, hy = 50, fm = 8 }
    local d = delta or 0
    if d > 0 then
        local okDl, dl = pcall(require, "phase1/DailyLucky")
        local fMul = (okDl and dl and s.dailyLucky) and (dl.GetModifiers(s).fameMul or 1.0) or 1.0
        d = math.max(1, math.floor(d * fMul + 0.5))
    end
    local cur = (s.p1.st.fm ~= nil) and s.p1.st.fm or ((s.p1.crew and s.p1.crew.rep) or 8)
    local nextVal = clamp(math.floor(cur + d + 0.5), 0, 100)
    s.p1.st.fm = nextVal
    if s.p1.crew then s.p1.crew.rep = nextVal end
    return nextVal
end

function State.AddDailyStat(s, key, delta)
    if not s or not s.p1 or not key then return 0 end
    local curDay = math.max(1, math.floor(tonumber(s.day) or 1))
    local tk = s.p1.tasks
    if type(tk) ~= "table" then
        tk = {
            day = curDay,
            dailyIds = {},
            dailyClaimed = {},
            dailyStats = {},
            chestClaimed = false,
            xp = 0,
            claimedTiers = {},
            shareDiscountPerPct = 0,
            effBonus = 0,
            totalDailyDone = 0,
        }
        s.p1.tasks = tk
    end
    if (tk.day or 0) ~= curDay then
        tk.day = curDay
        tk.dailyIds = {}
        tk.dailyClaimed = {}
        tk.dailyStats = {}
        tk.chestClaimed = false
        tk.lastEn = (s.p1.st and tonumber(s.p1.st.en)) or nil
    end
    tk.dailyStats = tk.dailyStats or {}
    local d = tonumber(delta) or 0
    if d ~= 0 then
        tk.dailyStats[key] = (tk.dailyStats[key] or 0) + d
    end
    return tk.dailyStats[key] or 0
end

return State
