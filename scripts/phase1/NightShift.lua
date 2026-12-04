-- ============================================================================
-- NightShift: 极速网吧「顶夜班网管」玩法
--   * 唯一入口：前台（苏晚晴）第4栏「晚晴/顶班」
--   * 时段：21:00 - 03:00（第2天起，需小刘/老王好感≥15 或 苏晚晴好感≥25，精力≥28）
--   * 流程：3轮随机网吧夜班突发巡场事件（技能深度检定）-> 推进5小时（自动免包夜）
--           -> 发放底薪 + S/A/B 绩效奖金 + 吧台副机挂机产币 + 老王/小刘/晚晴好感
-- ============================================================================
local State = require("core/State")
local Skills = require("phase1/Skills")
local Market = require("phase1/Market")
local Needs = require("phase1/Needs")
local Audio = require("core/AudioService")

local NightShift = {}

NightShift.DURATION_MIN = 300 -- 顶班 5 小时
NightShift.MIN_EN = 28

NightShift.EVENTS = {
    {
        id = "bsod_18",
        title = "18号机团战骤然蓝屏",
        portrait = "portraits/patron_03.png",
        desc = "包厢大哥打团战突然蓝屏重启，拍桌催你立刻救场，否则带队退游索赔！",
        choices = {
            {
                label = "进PE秒清驱动重连",
                skillTag = "极速手速流/多开控场",
                kind = "repair",
                baseProb = 0.62,
                scoreOk = 35, scoreFail = 8,
                tipOk = 15, enCost = 3,
                msgOk = "一分钟进PE卸掉冲突驱动并秒连战网，包厢大哥直呼专业，扫码塞了 ¥15 宵夜红包！",
                msgFail = "驱动回滚卡了半天进度条，错过了Boss时间点，大哥黑着脸勉强换机。",
            },
            {
                label = "麻利切VIP备用机+递冰可乐",
                skillTag = "网吧社牛话术/深度回血",
                kind = "calm",
                baseProb = 0.68,
                scoreOk = 30, scoreFail = 10,
                tipOk = 10, enCost = 2,
                msgOk = "果断给免扣半小时并带路换进旁边高配座，大哥消气赞你会做人，留了 ¥10 小费！",
                msgFail = "备用机刚巧没更新补丁，大哥还是抱怨耽误了二十分钟。",
            },
        },
    },
    {
        id = "minor_id",
        title = "精神小伙借身份证上机",
        portrait = "portraits/patron_06.png",
        desc = "门口溜进来两个稚气面孔的男生，拿着哥哥过期身份证想开包夜机器。",
        choices = {
            {
                label = "火眼金睛查验人脸与核销记录",
                skillTag = "江湖防坑眼光/精打细算",
                kind = "audit",
                baseProb = 0.65,
                scoreOk = 36, scoreFail = 6,
                tipOk = 0, enCost = 2,
                msgOk = "一眼识破证件照耳廓对不上，有理有据劝退！事后正好避开文化稽查，老王记你头功。",
                msgFail = "光线昏暗没看仔细，被老王查监控盯出来批评了一句，绩效扣分。",
            },
            {
                label = "搬出前台警报提示温和劝离",
                skillTag = "网吧社牛话术/深度回血",
                kind = "calm",
                baseProb = 0.62,
                scoreOk = 30, scoreFail = 10,
                tipOk = 0, enCost = 2,
                msgOk = "晓之以理把人稳稳劝出门外，没闹出动静也没留隐患。",
                msgFail = "俩小孩在门口磨叽半天才走，影响了大厅老客安静休息。",
            },
        },
    },
    {
        id = "drunk_rage",
        title = "酒后老哥怒砸机械键盘",
        portrait = "portraits/patron_07.png",
        desc = "大厅B区喝过酒的大汉排位五连跪，起身扬言要砸烂网吧键盘退钱！",
        choices = {
            {
                label = "递温水稳情绪·顺手帮调外设",
                skillTag = "网吧社牛话术/深度回血",
                kind = "calm",
                baseProb = 0.60,
                scoreOk = 36, scoreFail = 6,
                tipOk = 12, enCost = 3,
                msgOk = "一杯温水外加吹捧两句操作意识，老哥瞬间消火，下机还买单结了 ¥12 赔礼水费！",
                msgFail = "老哥上头听不进去劝，甩手拍歪了键盘支架，你忙着收拾残局。",
            },
            {
                label = "帮他看两把BP·稳住翻盘",
                skillTag = "巅峰带飞/极速手速",
                kind = "boost",
                baseProb = 0.58,
                scoreOk = 38, scoreFail = 5,
                tipOk = 20, enCost = 4,
                msgOk = "指点两波出装和抓人时机真翻盘了！老哥哈哈大笑当场微信转来 ¥20 感谢费！",
                msgFail = "队友实在带不动还是输了，好在把他的怒气转移到了游戏机制上。",
            },
        },
    },
    {
        id = "cashier_audit",
        title = "凌晨吧台交接账目差错",
        portrait = "portraits/npc_xiaoliu.png",
        desc = "小刘交班前把几笔美团团购券和会员充值混算在一起，收银流水差了 ¥80！",
        choices = {
            {
                label = "逐笔核对后台收银机小票",
                skillTag = "江湖防坑眼光/精打细算",
                kind = "audit",
                baseProb = 0.64,
                scoreOk = 35, scoreFail = 8,
                tipOk = 0, enCost = 3,
                msgOk = "十分钟理清两笔跨日退款挂账，帐实严丝合缝！老王明天看账本必定夸你细心。",
                msgFail = "困意上来漏了一行折扣单，还好晚晴姐早上有备忘记录兜住。",
            },
            {
                label = "调出网吧内网监控录屏对时",
                skillTag = "极速手速流/多开控场",
                kind = "repair",
                baseProb = 0.60,
                scoreOk = 32, scoreFail = 10,
                tipOk = 0, enCost = 3,
                msgOk = "快进定位扫码时间点，找出漏录的那张通宵券，彻底平账！",
                msgFail = "监控硬盘转得慢，拉进度条耗了不少精力才对上大半。",
            },
        },
    },
    {
        id = "booth_noodle",
        title = "包厢富哥加急送餐+兼看副机",
        portrait = "portraits/npc_haoge.png",
        desc = "VIP02 富哥点了两份加肠加蛋面，喊你送进包厢顺便帮他照看五分钟副本角色。",
        choices = {
            {
                label = "热汤稳送+顺手保住他角色不死",
                skillTag = "极速手速流/多开控场",
                kind = "repair",
                baseProb = 0.64,
                scoreOk = 34, scoreFail = 10,
                tipOk = 22, enCost = 3,
                msgOk = "端面稳稳当当，还顺手按出减伤保住他满血进下阶段！富哥高兴甩出 ¥22 小费。",
                msgFail = "汤洒了一点在托盘上，角色虽然活着但掉了个小药，富哥只口头谢了声。",
            },
            {
                label = "热情搭话拉近包厢熟客关系",
                skillTag = "网吧社牛话术/深度回血",
                kind = "calm",
                baseProb = 0.66,
                scoreOk = 32, scoreFail = 10,
                tipOk = 16, enCost = 2,
                msgOk = "两句懂行吹捧聊到点子上，富哥直接加了你微信以后包场优先叫你，留了 ¥16！",
                msgFail = "富哥正开麦指挥懒得寒暄，收下面条摆摆手让你出去了。",
            },
        },
    },
    {
        id = "lan_drop",
        title = "南侧机柜交换机突发掉线",
        portrait = "portraits/npc_laowang.png",
        desc = "大厅一排 6 台机同时掉线红叉，全排小哥齐刷刷转头大喊“网管断网啦！”",
        choices = {
            {
                label = "钻机柜重新打水晶头+切备用口",
                skillTag = "极速手速流/多开控场",
                kind = "repair",
                baseProb = 0.62,
                scoreOk = 38, scoreFail = 6,
                tipOk = 8, enCost = 4,
                msgOk = "两分钟换口重置路由，全排秒重连没掉分！角落老哥激动扔给你一罐红牛折现 ¥8。",
                msgFail = "线序插错试了两次才亮灯，有两台耽误了重连计时。",
            },
            {
                label = "第一时间广播安抚+送加时补偿",
                skillTag = "网吧社牛话术/深度回血",
                kind = "calm",
                baseProb = 0.65,
                scoreOk = 30, scoreFail = 10,
                tipOk = 0, enCost = 2,
                msgOk = "提前喊话送 15 分钟延时券并切热点应急，大家稳住情绪没一个闹退卡。",
                msgFail = "喊慢了半拍，最急的两个玩家已经在骂街了。",
            },
        },
    },
    {
        id = "dine_dash",
        title = "散客想趁换班溜走逃水吧账",
        portrait = "portraits/npc_suwanqing.png",
        desc = "A19 座客没结水吧挂账的红牛炒饭，拎起外套正往电梯口快步溜。",
        choices = {
            {
                label = "盯紧人脸拦截核实挂账单",
                skillTag = "江湖防坑眼光/精打细算",
                kind = "audit",
                baseProb = 0.64,
                scoreOk = 36, scoreFail = 8,
                tipOk = 10, enCost = 3,
                msgOk = "赶在门禁前客气拦下当面亮出挂账单，对方尴尬结账还多塞 ¥10 免得难堪！",
                msgFail = "等反应过来人已经拐进楼梯间，只能自认倒霉记在折损里。",
            },
            {
                label = "远程锁机弹账单提醒拦人",
                skillTag = "极速手速流/多开控场",
                kind = "repair",
                baseProb = 0.60,
                scoreOk = 32, scoreFail = 10,
                tipOk = 6, enCost = 2,
                msgOk = "前台锁屏警报一响，那哥们听到提示音乖乖回头补交账单。",
                msgFail = "他压根没下机直接拔腿跑，锁屏慢了一步。",
            },
        },
    },
    {
        id = "midnight_restock",
        title = "凌晨冰柜补货与到期清理",
        portrait = "portraits/npc_suwanqing.png",
        desc = "凌晨三点半冰柜可乐红牛见底，货架后面还有一批快临期商品要分拣。",
        choices = {
            {
                label = "先进先出分类摆齐+挑出临期折扣区",
                skillTag = "江湖防坑眼光/精打细算",
                kind = "audit",
                baseProb = 0.66,
                scoreOk = 34, scoreFail = 10,
                tipOk = 10, enCost = 3,
                msgOk = "冰柜码得像超市样板间，还顺手清理出两盒快到期赠品晚晴让你带走（折 ¥10）！",
                msgFail = "搬货磕翻一瓶可乐冒泡湿了地面，花了功夫拖地。",
            },
            {
                label = "速战速决补满高频饮料腾出看副机时间",
                skillTag = "极速手速流/多开控场",
                kind = "repair",
                baseProb = 0.64,
                scoreOk = 32, scoreFail = 12,
                tipOk = 0, enCost = 2,
                msgOk = "十分钟闪电网吧补货收工，副机刷金一分钟也没断！",
                msgFail = "摆得乱七八糟，早班苏晚晴接手肯定要重新理一遍。",
            },
        },
    },
}

local function getSkillBonusForChoice(s, kind)
    if not s then return 0, "" end
    if kind == "repair" then
        local b = Skills.NightShiftRepairBonus(s)
        local tag = b > 0 and string.format("手速/多开+%d%%", math.floor(b * 100 + 0.5)) or "手速/多开未点"
        return b, tag
    elseif kind == "calm" then
        local b = Skills.NightShiftCalmBonus(s)
        local tag = b > 0 and string.format("社牛/回血+%d%%", math.floor(b * 100 + 0.5)) or "社牛/回血未点"
        return b, tag
    elseif kind == "audit" then
        local b = Skills.NightShiftAuditBonus(s)
        local tag = b > 0 and string.format("防坑/精算+%d%%", math.floor(b * 100 + 0.5)) or "防坑/精算未点"
        return b, tag
    elseif kind == "boost" then
        local b = Skills.BoostWinBonus(s) + Skills.SniperSpeedBonus(s) * 0.5
        local tag = b > 0 and string.format("带飞/手速+%d%%", math.floor(b * 100 + 0.5)) or "带飞/手速未点"
        return b, tag
    end
    return 0, ""
end

function NightShift.Ensure(s)
    if not s or not s.p1 then return nil end
    s.p1.nightShift = s.p1.nightShift or {
        doneDay = 0,
        remindedDay = 0,
        totalDone = 0,
        sRankCount = 0,
        profitTotal = 0,
        active = nil,
    }
    return s.p1.nightShift
end

function NightShift.IsNightWindow(minute)
    local m = (minute or 0) % 1440
    return m >= 21 * 60 or m < 3 * 60
end

function NightShift.CanStart(s)
    if not s or s.phase ~= 1 or not s.p1 then return false, "阶段不符" end
    local ns = NightShift.Ensure(s)
    if (s.day or 1) < 2 then
        return false, "第2天起开放顶夜班网管"
    end
    local liuT = (s.npcs and s.npcs.xiaoliu and s.npcs.xiaoliu.trust) or 0
    local wangT = (s.npcs and s.npcs.laowang and s.npcs.laowang.trust) or 0
    local sqT = (s.p1.suwanqing and s.p1.suwanqing.trust) or 0
    if liuT < 15 and wangT < 15 and sqT < 25 then
        return false, "需小刘或老王好感≥15（或晚晴≥25）"
    end
    if not NightShift.IsNightWindow(s.minute) then
        return false, "仅每晚 21:00-03:00 招夜班顶班"
    end
    if (ns.doneDay or 0) == (s.day or 1) then
        return false, "今晚已经顶过一次夜班了"
    end
    if ((s.p1.st and s.p1.st.en) or 0) < NightShift.MIN_EN then
        return false, "精力不足 " .. NightShift.MIN_EN .. "，扛不住5小时夜班"
    end
    if s.p1.mustRest then
        return false, "精力已见底，先休息回血再接班"
    end
    return true, nil
end

function NightShift.PreviewPay(s)
    local wangT = (s and s.npcs and s.npcs.laowang and s.npcs.laowang.trust) or 15
    local liuT = (s and s.npcs and s.npcs.xiaoliu and s.npcs.xiaoliu.trust) or 20
    local base = math.floor(75 + math.min(40, (wangT + liuT) * 0.35))
    local mul = s and Skills.NightShiftPayMul(s) or 1.0
    return math.floor(base * mul + 0.5)
end

function NightShift.GetChoiceWinRate(s, choice)
    if not choice then return 0.65, "" end
    local skBonus, tag = getSkillBonusForChoice(s, choice.kind)
    local fmBonus = math.min(0.08, (State.GetFame(s) or 8) * 0.0008)
    local prob = math.min(0.95, math.max(0.35, (choice.baseProb or 0.62) + skBonus + fmBonus))
    return prob, tag
end

function NightShift.Start(s, rng)
    local ok, reason = NightShift.CanStart(s)
    if not ok then
        State.Toast(reason or "暂不满足顶夜班条件")
        return nil, reason
    end
    local ns = NightShift.Ensure(s)
    local pool = {}
    for i = 1, #NightShift.EVENTS do pool[i] = NightShift.EVENTS[i] end
    local picked = {}
    for round = 1, 3 do
        local idx = (rng and rng:Int(1, #pool)) or ((round % #pool) + 1)
        picked[#picked + 1] = pool[idx]
        table.remove(pool, idx)
    end
    local act = {
        round = 1,
        maxRounds = 3,
        events = picked,
        score = 0,
        tips = 0,
        goodCount = 0,
        lastStep = nil,
        finished = false,
        summary = nil,
    }
    ns.active = act
    -- 上夜班期间直接享受吧台免包夜待遇，并自动阻止 23 点包夜询问弹出
    s.p1.nightPass = true
    s.p1.askedNight = true
    Audio.Play("wb_click")
    State.Bump(s)
    return act, nil
end

function NightShift.ResolveRound(s, choiceIdx, rng)
    local ns = NightShift.Ensure(s)
    local act = ns and ns.active
    if not act or act.finished then return nil end
    local ev = act.events[act.round]
    if not ev then return nil end
    local ch = ev.choices[choiceIdx] or ev.choices[1]
    local prob, tag = NightShift.GetChoiceWinRate(s, ch)
    local roll = rng and rng:Next() or 0.5
    local success = roll <= prob

    local scoreGain = success and (ch.scoreOk or 34) or (ch.scoreFail or 8)
    local tipGain = success and (ch.tipOk or 0) or 0
    local enCost = ch.enCost or 2

    s.p1.st.en = State.Clamp((s.p1.st.en or 0) - enCost)
    act.score = (act.score or 0) + scoreGain
    act.tips = (act.tips or 0) + tipGain
    if success then act.goodCount = (act.goodCount or 0) + 1 end

    act.lastStep = {
        round = act.round,
        ok = success,
        tag = tag,
        probPct = math.floor(prob * 100 + 0.5),
        msg = success and ch.msgOk or ch.msgFail,
        scoreGain = scoreGain,
        tipGain = tipGain,
    }

    if act.round >= act.maxRounds then
        act.finished = true
    else
        act.round = act.round + 1
    end
    Audio.Play(success and "wb_cash" or "wb_click")
    State.Bump(s)
    return act.lastStep
end

local function bestGoldCurrencyForSidePc(s)
    local sk = (s and s.p1 and s.p1.skill) or {}
    local gScore = sk.gold or 10
    local rScore = sk.raid or 5
    local pScore = sk.private or 0
    if rScore >= gScore and rScore >= pScore then
        return "raid", "八宝粥摸金币", 10.5 + rScore * 0.18
    elseif pScore > gScore and pScore > rScore then
        return "private", "一刀元宝", 11.5 + pScore * 0.20
    else
        return "gold", "毒奶粉无色币", 11.0 + gScore * 0.18
    end
end

function NightShift.Finish(s, advanceMinutesFn, rng)
    local ns = NightShift.Ensure(s)
    local act = ns and ns.active
    if not act then return nil end

    -- 记录当日完成（注：若推进过午夜到次日，doneDay 记开班那天的日序号或当晚日标，防同夜重复接）
    ns.doneDay = s.day or 1
    ns.totalDone = (ns.totalDone or 0) + 1

    local score = act.score or 0
    local grade, bonus = "B", 0
    if score >= 95 then
        grade, bonus = "S", 50
        ns.sRankCount = (ns.sRankCount or 0) + 1
        Skills.AddStat(s, "nightShiftsGood", 1)
    elseif score >= 68 then
        grade, bonus = "A", 25
        Skills.AddStat(s, "nightShiftsGood", 1)
    end

    local basePay = NightShift.PreviewPay(s)
    local tips = act.tips or 0
    local cashTotal = basePay + bonus + tips

    -- 吧台副机挂机红利：2小时安全稳健打币
    local curKey, curName, baseWan = bestGoldCurrencyForSidePc(s)
    local macroMul = 1.0 + Skills.GetLevel(s, "macro_ops") * 0.08
    local jRand = 0.92 + ((rng and rng:Next() or 0.5) * 0.16)
    local sideWan = math.floor(baseWan * macroMul * jRand * 10 + 0.5) / 10
    Market.AddCurrency(s, curKey, sideWan)
    State.RecordGoldEarned(s, curKey, sideWan)

    -- 推进时间 5 小时（安全期间自动保持免包夜，且先设置好顶班标记避免23点弹出包夜框）
    s.p1.nightPass = true
    s.p1.askedNight = true
    if advanceMinutesFn then
        advanceMinutesFn(NightShift.DURATION_MIN)
    else
        s.minute = (s.minute or 0) + NightShift.DURATION_MIN
        while s.minute >= 1440 do
            s.minute = s.minute - 1440
            s.day = (s.day or 1) + 1
        end
    end

    -- 顶班完成后做一次当日完成标记对齐（防止凌晨2点接班推过0点时同夜立刻再接）
    ns.doneDay = s.day or 1

    -- 消耗精力与身体（受生活技能减免）
    local enDrain = math.max(12, math.floor(22 * Skills.EnDrainMul(s) + 0.5))
    local heDrain = math.max(1, math.floor(4 * Skills.LateNightHealthMul(s) + 0.5))
    Needs.ApplyFx(s, {
        en = -enDrain,
        fu = -15,
        he = -heDrain,
        mo = (grade == "S") and 4 or ((grade == "A") and 1 or -3),
        trust_xiaoliu = 3,
        trust_laowang = (grade == "S") and 4 or 2,
    })
    if s.p1.suwanqing then
        s.p1.suwanqing.trust = State.Clamp((s.p1.suwanqing.trust or 18) + 2, 0, 100)
    end

    s.cash = (s.cash or 0) + cashTotal
    s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + cashTotal
    ns.profitTotal = (ns.profitTotal or 0) + cashTotal
    State.RecordIncome(s, cashTotal, "shift", string.format("夜班+¥%d", cashTotal))
    Skills.AddStat(s, "nightShiftsDone", 1)
    State.AddFame(s, grade == "S" and 2 or 1)

    local summary = {
        grade = grade,
        score = score,
        basePay = basePay,
        bonus = bonus,
        tips = tips,
        cashTotal = cashTotal,
        curName = curName,
        sideWan = sideWan,
        enDrain = enDrain,
        heDrain = heDrain,
    }
    act.summary = summary
    Audio.Play("wb_bigdrop")
    State.Toast(string.format("夜班【%s级】结账 +¥%d · 副机收获 %s %.1f万！", grade, cashTotal, curName, sideWan))
    State.AddLog(s, string.format("前台顶夜班网管（%s级）赚¥%d + 副机%.1f万", grade, cashTotal, sideWan))
    State.Bump(s)
    return summary
end

function NightShift.ClearActive(s)
    local ns = NightShift.Ensure(s)
    if ns then ns.active = nil end
end

return NightShift
