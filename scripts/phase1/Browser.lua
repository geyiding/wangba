-- ============================================================================
-- Browser: 电脑内置【闲鱼数码倒卖 + 贴吧情报 + 桌边外设自用(仅外设) + 挂机轻抢修】
--   * 挂机时可直接打开，不暂停后台游戏窗口
--   * 数码二手：看线索 -> 花2精盘道验机 -> 小刀/狠砍 -> 拍下 -> 验机/清灰翻新 -> 选买家出货
--   * 仅「外设」类（键盘/鼠标/耳机/散热/声卡麦）可装上桌替换网吧配置，提高搬砖效率
--   * 硬件/数码整机（显卡/显示器/固态/掌机）不可上桌，专供倒卖赚差价
-- ============================================================================
local State = require("core/State")
local Games = require("config/Games")
local Market = require("phase1/Market")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")

local Browser = {}

Browser.MAX_INV = 12
Browser.REFRESH_COST = 5
Browser.REFURBISH_COST = 8

Browser.SLOT_ORDER = { "keyboard", "mouse", "headset", "cooler", "mic" }
Browser.SLOT_LABELS = {
    keyboard = "键盘位",
    mouse    = "鼠标位",
    headset  = "耳机位",
    cooler   = "散热位",
    mic      = "麦声卡",
}

Browser.CATALOG = {
    {
        id = "keyboard",
        name = "客制化红轴机械键盘",
        shortName = "红轴键盘",
        icon = "Textures/ui_hd/gear/gear_keyboard.png",
        isPeripheral = true,
        slot = "keyboard",
        askMin = 76, askMax = 106, baseVal = 126, minDay = 1,
        statKind = "eff", statVal = 0.04,
        specFmt = "全速搬砖效率 +%.1f%%",
        goodPitches = {
            "自用热插拔红轴，刚换新键帽，同城可验。",
            "打团退坑出键盘，大键无杂音，盒说全。",
        },
        goodClues = {
            "信用极好780 · 带半年购买记录截图",
            "实拍轴体清晰，退坑个人闲置",
        },
        flawPitches = {
            "九九新无拆修，急出不退不换，先拍先得！",
            "女生宿舍轻用，少两个不常用键帽不影响。",
        },
        flawClues = {
            "网吧淘汰批发货味很重，卖家催促直接付款",
            "底壳螺丝有拧花痕迹，疑进过可乐修过",
        },
    },
    {
        id = "mouse",
        name = "轻量化电竞游戏鼠标",
        shortName = "电竞鼠标",
        icon = "Textures/ui_hd/gear/gear_mouse.png",
        isPeripheral = true,
        slot = "mouse",
        askMin = 64, askMax = 94, baseVal = 114, minDay = 1,
        statKind = "raid_boost", statVal = 0.045,
        specFmt = "八宝粥撤离/农药胜率 +%.1f%%",
        goodPitches = {
            "换无线出了这只狗屁王，微动清脆不双击。",
            "仅用两个月，原装脚贴带接收器齐全。",
        },
        goodClues = {
            "芝麻信用760 · 附带实测点击无连点视频",
            "本地大学生出闲置，可走验机",
        },
        flawPitches = {
            "成色还行，偶尔左键微卡但不耽误日常。",
            "库存尾货清仓处理，低价包邮拿走。",
        },
        flawClues = {
            "主页同时挂着二十只同款战损鼠标",
            "侧裙磨损发亮，大概率微动已老化双击",
        },
    },
    {
        id = "headset",
        name = "头戴降噪电竞耳机",
        shortName = "降噪耳机",
        icon = "Textures/ui_hd/gear/gear_headset.png",
        isPeripheral = true,
        slot = "headset",
        askMin = 84, askMax = 118, baseVal = 142, minDay = 1,
        statKind = "mood", statVal = 0.35,
        specFmt = "隔绝网吧杂音 · 掉心情减%.0f%%",
        goodPitches = {
            "海绵刚换新，隔音扎实，网吧包夜神器。",
            "通宵开黑用过几次，麦清晰无电流声。",
        },
        goodClues = {
            "信用750 · 配全新未拆替换耳罩一对",
            "仅用三月，包装说明书都在",
        },
        flawPitches = {
            "听个响很稳，偶尔左耳线歪了会没声。",
            "刚从机位撤下来的，擦一擦就能直接用。",
        },
        flawClues = {
            "接口有胶带缠绕修补痕，疑接触不良",
            "头梁皮面掉渣严重，内部线材老旧",
        },
    },
    {
        id = "cooler",
        name = "双涡轮网吧散热底座",
        shortName = "散热底座",
        icon = "Textures/ui_hd/gear/gear_cooler.png",
        isPeripheral = true,
        slot = "cooler",
        askMin = 50, askMax = 76, baseVal = 92, minDay = 1,
        statKind = "lag", statVal = 0.28,
        specFmt = "机台降温 · 内存卡顿减缓%.0f%%",
        goodPitches = {
            "双风机涡轮风力足，多开挂机压温极稳。",
            "带USB扩展口，风速三档可调几乎静音。",
        },
        goodClues = {
            "实拍扇叶干净无积灰，信用740",
            "带原装供电线，跑满转速无异响",
        },
        flawPitches = {
            "能转能吹风，右边风扇有点嗡嗡声。",
            "搬家打包压到支架，不影响平放使用。",
        },
        flawClues = {
            "滤网积满厚烟灰，轴承估计快卡死",
            "只有一个风扇能转，风量缩水一半",
        },
    },
    {
        id = "mic",
        name = "主播电容麦声卡套",
        shortName = "声卡套麦",
        icon = "Textures/ui_hd/gear/gear_mic.png",
        isPeripheral = true,
        slot = "mic",
        askMin = 108, askMax = 152, baseVal = 184, minDay = 2,
        statKind = "comp", statVal = 0.18,
        specFmt = "比心连麦涨粉与打赏 +%.0f%%",
        goodPitches = {
            "播了俩月不干了整套出，声卡调试好插线即用。",
            "全套电容麦加防喷网，语音清晰没底噪。",
        },
        goodClues = {
            "带当时主播调音预设文件，信用770",
            "成色如新，支持连麦试音验货",
        },
        flawPitches = {
            "声卡全亮，但有时带点滋滋电流麦味。",
            "单麦体廉价甩，配不配线你自己想办法。",
        },
        flawClues = {
            "缺少原装OT线和供电口，旋钮松动",
            "主页全是杂牌拼装声卡翻新货",
        },
    },
    {
        id = "ssd",
        name = "1TB NVMe固态硬盘",
        shortName = "1T固态",
        icon = "Textures/ui_hd/gear/gear_ssd.png",
        isPeripheral = false,
        askMin = 142, askMax = 198, baseVal = 242, minDay = 2,
        statKind = "flip", statVal = 0,
        specFmt = "硬件配件仅支持倒卖 · 不可装网吧桌",
        goodPitches = {
            "装新机多出来一根，通电才400小时99%健康。",
            "台式机拆下来升级2T，读写满速无掉盘。",
        },
        goodClues = {
            "附带图吧工具箱通电截图，0E正常",
            "带原厂散热马甲，颗粒序列号可查",
        },
        flawPitches = {
            "不测通电，买到就是赚到，售出不退！",
            "认盘正常但拷大文件会降速，懂的来。",
        },
        flawClues = {
            "清零盘嫌疑大，标签被刮掉半截",
            "写入量恐已爆表，主控有掉盘暗病",
        },
    },
    {
        id = "monitor",
        name = "144Hz曲面电竞屏",
        shortName = "144Hz屏",
        icon = "Textures/ui_hd/gear/gear_monitor.png",
        isPeripheral = false,
        askMin = 205, askMax = 288, baseVal = 352, minDay = 2,
        statKind = "flip", statVal = 0,
        specFmt = "大件硬件仅支持倒卖 · 不可装网吧桌",
        goodPitches = {
            "换4K出了这台144Hz，无坏点无漏光同城自提。",
            "箱说泡沫都在，打八宝粥看视野顺滑得很。",
        },
        goodClues = {
            "纯色底图实拍无亮点，信用790",
            "卖家自用毕业清屋，价格留足捡漏空间",
        },
        flawPitches = {
            "屏幕有条几乎看不见的细竖线，当副屏用完美。",
            "亮机正常，角落有一小块压伤背光发白。",
        },
        flawClues = {
            "只发暗色游戏照片不敢拍纯白底",
            "底座非原装，疑为网吧批量淘汰屏",
        },
    },
    {
        id = "handheld",
        name = "便携游戏掌机九成新",
        shortName = "二手掌机",
        icon = "Textures/ui_hd/gear/gear_handheld.png",
        isPeripheral = false,
        askMin = 235, askMax = 335, baseVal = 408, minDay = 3,
        statKind = "flip", statVal = 0,
        specFmt = "数码整机仅支持倒卖 · 不可装网吧桌",
        goodPitches = {
            "吃灰半年没玩几次，摇杆不漂移贴好钢化膜。",
            "日版箱说全带收纳包，电池耐久度稳。",
        },
        goodClues = {
            "带系统检测校准界面实拍，三码合一",
            "信用785 · 上班族回血痛快出",
        },
        flawPitches = {
            "开机正常，就是风扇有时候转得很响而且电量掉得快。",
            "左摇杆轻微往上漂，会折腾买回去换个摇杆就行。",
        },
        flawClues = {
            "背面螺丝生锈，疑似拆修换过杂牌电池",
            "序列号被撕掉，充不进快充疑电源IC暗病",
        },
    },
    {
        id = "gpu",
        name = "RTX双风扇甜品显卡",
        shortName = "双风扇显卡",
        icon = "Textures/ui_hd/gear/gear_gpu.png",
        isPeripheral = false,
        askMin = 315, askMax = 455, baseVal = 552, minDay = 3,
        statKind = "flip", statVal = 0,
        specFmt = "主机显卡仅支持倒卖 · 不可装网吧桌",
        goodPitches = {
            "自用吃鸡卡没挖过矿，甜甜圈烤机不过68度。",
            "升级换下，SN码与原装盒完全对得上。",
        },
        goodClues = {
            "挡板螺丝带原厂防拆易碎贴，背板清爽",
            "信用800 · 附当天时间戳烤机图",
        },
        flawPitches = {
            "网吧倒闭收来的卡，亮机没问题，不包烤机。",
            "花屏偶尔闪一下重插就好，白菜价出了。",
        },
        flawClues = {
            "PCB背板发黄严重，显存有水洗焊油味",
            "卖家主页全在出同型号卡，99%矿场拆机",
        },
    },
}

local CATALOG_BY_ID = {}
for _, item in ipairs(Browser.CATALOG) do
    CATALOG_BY_ID[item.id] = item
end

local QUALITY_META = {
    mint  = { label = "九九新极品", short = "极品", mul = 1.04, eff = 1.00 },
    good  = { label = "九成新正常", short = "良品", mul = 0.90, eff = 0.80 },
    minor = { label = "积灰微瑕",   short = "微瑕", mul = 0.74, eff = 0.60 },
    flaw  = { label = "暗病返修货", short = "暗病", mul = 0.50, eff = 0.35 },
}

function Browser.GetCatalogItem(id)
    return CATALOG_BY_ID[id]
end

function Browser.Ensure(s)
    if not s or not s.p1 then return nil end
    local p1 = s.p1
    p1.peripherals = p1.peripherals or {}
    p1.browser = p1.browser or {
        offers = {},
        inventory = {},
        intel = {},
        lastRefreshCycle = 0,
        lastIntelDay = 0,
        seq = 0,
        unreadOffers = true,
        unreadIntel = true,
        profitTotal = 0,
        dealsClosed = 0,
        scamsDodged = 0,
        flipCoupon = false,
        activeDeskAlert = nil,
        deskEffSlices = 0,
        alertCdSlices = 0,
    }
    local br = p1.browser
    br.offers = br.offers or {}
    br.inventory = br.inventory or {}
    br.intel = br.intel or {}
    br.seq = br.seq or 0
    return br
end

local function nextUid(br)
    br.seq = (br.seq or 0) + 1
    return br.seq
end

-- ---------------------------------------------------------------------------
-- 桌边外设加成（仅限外设，绝不接机箱显卡/固态/显示器/掌机）
-- ---------------------------------------------------------------------------
function Browser.GetPeripheralBonuses(s)
    local out = {
        effBonus = 0,
        raidWinBonus = 0,
        boostWinBonus = 0,
        moodSaveMul = 1.0,
        lagSaveMul = 1.0,
        compBonus = 0,
        equippedCount = 0,
        summaryText = "未装外设（仅外设可装上桌提效）",
    }
    local p1 = s and s.p1
    if not p1 then return out end
    local per = p1.peripherals or {}
    local parts = {}
    for _, slot in ipairs(Browser.SLOT_ORDER) do
        local eq = per[slot]
        if eq and eq.isPeripheral then
            out.equippedCount = out.equippedCount + 1
            local qm = QUALITY_META[eq.quality or "good"] or QUALITY_META.good
            local sc = eq.effScale or qm.eff or 0.80
            local v = (eq.statVal or 0) * sc
            if eq.statKind == "eff" then
                out.effBonus = out.effBonus + v
                parts[#parts + 1] = string.format("效+%.1f%%", v * 100)
            elseif eq.statKind == "raid_boost" then
                out.raidWinBonus = out.raidWinBonus + v
                out.boostWinBonus = out.boostWinBonus + v
                out.effBonus = out.effBonus + 0.015 * sc
                parts[#parts + 1] = string.format("胜+%.1f%%", v * 100)
            elseif eq.statKind == "mood" then
                out.moodSaveMul = math.max(0.50, out.moodSaveMul - v)
                out.effBonus = out.effBonus + 0.015 * sc
                parts[#parts + 1] = string.format("护心%.0f%%", v * 100)
            elseif eq.statKind == "lag" then
                out.lagSaveMul = math.max(0.55, out.lagSaveMul - v)
                out.effBonus = out.effBonus + 0.02 * sc
                parts[#parts + 1] = string.format("减卡%.0f%%", v * 100)
            elseif eq.statKind == "comp" then
                out.compBonus = out.compBonus + v
                out.effBonus = out.effBonus + 0.015 * sc
                parts[#parts + 1] = string.format("麦+%.0f%%", v * 100)
            end
        end
    end
    local br = p1.browser
    if br and (br.deskEffSlices or 0) > 0 then
        out.effBonus = out.effBonus + 0.06
    end
    out.effBonus = math.min(0.18, out.effBonus)
    if #parts > 0 then
        out.summaryText = table.concat(parts, " · ")
    end
    return out
end

function Browser.GetItemSpecText(item)
    if not item then return "" end
    local cfg = CATALOG_BY_ID[item.id]
    if not cfg then return item.specText or "" end
    if not cfg.isPeripheral then
        return cfg.specFmt or "硬件数码件 · 专供倒卖赚差价"
    end
    local qm = QUALITY_META[item.quality or "good"] or QUALITY_META.good
    local sc = item.effScale or qm.eff or 0.80
    local valPct = (cfg.statVal or 0) * sc * 100
    return string.format(cfg.specFmt or "搬砖效率+%.1f%%", valPct)
end

function Browser.EquipPeripheral(s, uid)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    local idx, item = nil, nil
    for i, inv in ipairs(br.inventory) do
        if inv.uid == uid then idx = i; item = inv; break end
    end
    if not item then return false, "未找到该商品" end
    if not item.isPeripheral or not item.slot then
        State.Toast("仅外设可替换网吧配置，硬件请转卖")
        return false, "仅外设可替换网吧配置，硬件请转卖"
    end
    local slot = item.slot
    local prev = s.p1.peripherals[slot]
    table.remove(br.inventory, idx)
    if prev then
        br.inventory[#br.inventory + 1] = prev
    end
    s.p1.peripherals[slot] = item
    Audio.Play("wb_upgrade")
    State.Float("装上桌：" .. (item.shortName or item.name), "cyan")
    State.Toast(string.format("已将【%s】换到%s！（%s）",
        item.name, Browser.SLOT_LABELS[slot] or "桌面", Browser.GetItemSpecText(item)))
    State.Bump(s)
    return true, nil
end

function Browser.UnequipPeripheral(s, slot)
    local br = Browser.Ensure(s)
    if not br or not slot then return false, "无效槽位" end
    local eq = s.p1.peripherals[slot]
    if not eq then return false, "该槽位为空" end
    if #br.inventory >= Browser.MAX_INV then
        State.Toast("货架已满(12件)，请先出一件再卸下")
        return false, "货架已满"
    end
    s.p1.peripherals[slot] = nil
    br.inventory[#br.inventory + 1] = eq
    Audio.Play("wb_click")
    State.Toast("已卸下【" .. (eq.shortName or eq.name) .. "】放回货架")
    State.Bump(s)
    return true, nil
end

-- ---------------------------------------------------------------------------
-- 闲鱼二手市场：刷新 -> 盘道验机 -> 砍价 -> 拍下
-- ---------------------------------------------------------------------------
local function pickFrom(list, rng, fallback)
    if not list or #list == 0 then return fallback or "" end
    local idx = rng and rng:Int(1, #list) or 1
    return list[idx] or list[1] or fallback or ""
end

local function buildOffer(br, cfg, rng)
    local rQ = rng and rng:Next() or 0.45
    local quality
    if rQ < 0.28 then
        quality = "mint"
    elseif rQ < 0.62 then
        quality = "good"
    elseif rQ < 0.84 then
        quality = "minor"
    else
        quality = "flaw"
    end
    local qm = QUALITY_META[quality]
    local rAsk = rng and rng:Next() or 0.5
    local askBase = math.floor((cfg.askMin + (cfg.askMax - cfg.askMin) * rAsk) + 0.5)
    -- 偶尔刷到明显捡漏好价或虚高标价
    local ask = askBase
    if quality == "flaw" and rng and rng:Next() < 0.55 then
        ask = math.floor(askBase * 0.90 + 0.5)
    end
    local valNoise = 0.95 + (rng and rng:Next() or 0.5) * 0.12
    local marketVal = math.max(25, math.floor(cfg.baseVal * qm.mul * valNoise + 0.5))
    local isBad = (quality == "flaw" or quality == "minor")
    local pitch = isBad and pickFrom(cfg.flawPitches, rng) or pickFrom(cfg.goodPitches, rng)
    local clue = isBad and pickFrom(cfg.flawClues, rng) or pickFrom(cfg.goodClues, rng)
    local credit = isBad and (rng and rng:Int(620, 710) or 670) or (rng and rng:Int(745, 815) or 775)

    return {
        uid = nextUid(br),
        id = cfg.id,
        name = cfg.name,
        shortName = cfg.shortName,
        icon = cfg.icon,
        isPeripheral = cfg.isPeripheral,
        slot = cfg.slot,
        statKind = cfg.statKind,
        statVal = cfg.statVal,
        askPrice = ask,
        curPrice = ask,
        marketVal = marketVal,
        quality = quality,
        qualityLabel = qm.label,
        qualityShort = qm.short,
        effScale = qm.eff,
        credit = credit,
        pitch = pitch,
        clue = clue,
        probed = false,
        haggled = false,
        closed = false,
        refurbished = false,
        bids = nil,
    }
end

function Browser.RefreshOffers(s, rng, force, payCost)
    local br = Browser.Ensure(s)
    if not br then return nil, "数据异常" end
    local cyc = (s.p1 and s.p1.cycleIndex) or 1
    if (not force) and br.lastRefreshCycle == cyc and #br.offers > 0 then
        return br, nil
    end
    if payCost then
        if (s.cash or 0) < Browser.REFRESH_COST then
            State.Toast("刷新闲鱼推荐需要 ¥" .. Browser.REFRESH_COST)
            return nil, "现金不足"
        end
        s.cash = s.cash - Browser.REFRESH_COST
        State.RecordExpense(s, Browser.REFRESH_COST, "other")
    end

    br.lastRefreshCycle = cyc
    local day = s.day or 1
    local cands = {}
    for _, cfg in ipairs(Browser.CATALOG) do
        if day >= (cfg.minDay or 1) or (s.cash or 0) >= cfg.askMin then
            cands[#cands + 1] = cfg
        end
    end
    if #cands < 4 then cands = Browser.CATALOG end

    -- 保证最多不重复挑选6款（含外设与数码件搭配）
    local pool = {}
    for _, c in ipairs(cands) do pool[#pool + 1] = c end
    local offers = {}
    for i = 1, 6 do
        if #pool == 0 then
            for _, c in ipairs(cands) do pool[#pool + 1] = c end
        end
        local pickI = rng and rng:Int(1, #pool) or ((i - 1) % #pool + 1)
        local cfg = table.remove(pool, pickI)
        offers[#offers + 1] = buildOffer(br, cfg, rng)
    end
    br.offers = offers
    br.unreadOffers = true
    if payCost then
        Audio.Play("wb_click")
        State.Toast("闲鱼已刷出 6 条最新同城二手信息")
        State.Bump(s)
    end
    return br, nil
end

function Browser.ProbeOffer(s, uid)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, o in ipairs(br.offers) do
        if o.uid == uid then
            if o.closed then
                State.Toast("该卖家已下架或拉黑")
                return false, "已下架"
            end
            if o.probed then
                State.Toast("已盘道验明：" .. o.qualityLabel)
                return false, "已盘道"
            end
            if (s.p1.st.en or 0) < 2 then
                State.Toast("盘道验机需要 2 点精力")
                return false, "精力不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 2)
            o.probed = true
            o.pitch = string.format("盘道实测：%s，闲鱼行价约 ¥%d。", o.qualityLabel, o.marketVal)
            Audio.Play("wb_click")
            State.Toast(string.format("盘道完成：%s（估价 ¥%d）", o.qualityLabel, o.marketVal))
            State.Bump(s)
            return true, nil
        end
    end
    return false, "未找到货品"
end

function Browser.HaggleOffer(s, uid, mode, rng)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, o in ipairs(br.offers) do
        if o.uid == uid then
            if o.closed then
                State.Toast("该货已下架")
                return false, "已下架"
            end
            if o.haggled then
                State.Toast("这单已砍过价，再砍卖家就要拉黑了")
                return false, "已砍过价"
            end
            o.haggled = true
            local isHard = (mode == "cut32")
            local pct = isHard and 0.68 or 0.85
            local prob = isHard and 0.44 or 0.82
            if o.probed and (o.quality == "flaw" or o.quality == "minor") then
                prob = math.min(0.92, prob + 0.14)
            end
            if (rng and rng:Next() or 0.5) < prob then
                o.curPrice = math.max(15, math.floor((o.curPrice or o.askPrice) * pct + 0.5))
                o.pitch = isHard
                    and string.format("算你狠！底价 ¥%d 拿走吧！", o.curPrice)
                    or string.format("小刀一下成，¥%d 交个朋友！", o.curPrice)
                Audio.Play("wb_click")
                State.Toast(string.format("砍价成功！现价 ¥%d", o.curPrice))
                State.Bump(s)
                return true, "ok"
            else
                if isHard then
                    o.closed = true
                    o.pitch = "屠龙刀太狠，卖家已关闭链接并拉黑你！"
                    Audio.Play("wb_alert")
                    State.Toast("屠龙刀砍翻了，卖家直接拉黑关闭！")
                    State.Bump(s)
                    return false, "closed"
                else
                    o.pitch = "本来挂得就低了，¥" .. tostring(o.curPrice) .. " 一分不让。"
                    Audio.Play("wb_click")
                    State.Toast("卖家没松口，维持原价 ¥" .. tostring(o.curPrice))
                    State.Bump(s)
                    return false, "refused"
                end
            end
        end
    end
    return false, "未找到货品"
end

function Browser.GetOfferPayPrice(s, o)
    if not o then return 0, false end
    local br = Browser.Ensure(s)
    local raw = o.curPrice or o.askPrice or 50
    if br and br.flipCoupon then
        return math.max(10, math.floor(raw * 0.85 + 0.5)), true
    end
    return raw, false
end

function Browser.BuyOffer(s, uid)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    if #br.inventory >= Browser.MAX_INV then
        State.Toast("我的货架已满(12件)，请先出货或卸下")
        return false, "货架已满"
    end
    for i, o in ipairs(br.offers) do
        if o.uid == uid then
            if o.closed then
                State.Toast("该链接已关闭")
                return false, "已下架"
            end
            local price, usedCoupon = Browser.GetOfferPayPrice(s, o)
            if (s.cash or 0) < price then
                State.Toast("现金不足 ¥" .. tostring(price))
                return false, "现金不足"
            end
            s.cash = s.cash - price
            State.RecordExpense(s, price, "invest")
            if usedCoupon then br.flipCoupon = false end
            Skills.AddStat(s, "flipsBought", 1)
            table.remove(br.offers, i)

            local inv = {
                uid = nextUid(br),
                id = o.id,
                name = o.name,
                shortName = o.shortName,
                icon = o.icon,
                isPeripheral = o.isPeripheral,
                slot = o.slot,
                statKind = o.statKind,
                statVal = o.statVal,
                cost = price,
                marketVal = o.marketVal,
                quality = o.quality,
                qualityLabel = o.qualityLabel,
                qualityShort = o.qualityShort,
                effScale = o.effScale,
                inspected = o.probed,
                refurbished = false,
                bids = nil,
            }
            br.inventory[#br.inventory + 1] = inv
            Audio.Play("wb_cash")
            State.Float(string.format("-¥%d 收【%s】", price, inv.shortName), "cyan")
            State.Toast(string.format("¥%d 拍下【%s】%s，已入我的货架",
                price, inv.name, usedCoupon and "(用券85折)" or ""))
            State.AddLog(s, string.format("闲鱼 ¥%d 收下【%s】", price, inv.name))
            State.Bump(s)
            return true, inv
        end
    end
    return false, "未找到货品"
end

-- ---------------------------------------------------------------------------
-- 我的货架：验机 -> 清灰翻新 -> 生成买家出价 -> 成交出货
-- ---------------------------------------------------------------------------
function Browser.InspectInventory(s, uid)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, inv in ipairs(br.inventory) do
        if inv.uid == uid then
            if inv.inspected then
                State.Toast("已完成验机：" .. (inv.qualityLabel or ""))
                return false, "已验机"
            end
            if (s.p1.st.en or 0) < 1 then
                State.Toast("到手验机需要 1 点精力")
                return false, "精力不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 1)
            inv.inspected = true
            Audio.Play("wb_click")
            State.Toast(string.format("验机完毕：%s，行价约 ¥%d", inv.qualityLabel, inv.marketVal))
            State.Bump(s)
            return true, nil
        end
    end
    return false, "未找到货品"
end

function Browser.RefurbishItem(s, uid)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, inv in ipairs(br.inventory) do
        if inv.uid == uid then
            if not inv.inspected then
                State.Toast("请先验机摸清成色，再决定是否清灰翻新")
                return false, "未验机"
            end
            if inv.refurbished then
                State.Toast("这件已经精清灰翻新过了")
                return false, "已翻新"
            end
            if inv.quality == "mint" then
                State.Toast("已是九九新极品，无需再翻新")
                return false, "无需翻新"
            end
            if inv.quality == "flaw" then
                State.Toast("硬件暗病硬伤无法靠清灰修复，建议趁早止损出掉")
                return false, "暗病不可翻新"
            end
            if (s.p1.st.en or 0) < 3 then
                State.Toast("清灰换硅脂翻新需要 3 点精力")
                return false, "精力不足"
            end
            if (s.cash or 0) < Browser.REFURBISH_COST then
                State.Toast("翻新耗材（硅脂/清灰剂）需 ¥" .. Browser.REFURBISH_COST)
                return false, "现金不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 3)
            s.cash = s.cash - Browser.REFURBISH_COST
            State.RecordExpense(s, Browser.REFURBISH_COST, "other")

            local newQ = (inv.quality == "minor") and "good" or "mint"
            local qm = QUALITY_META[newQ]
            inv.quality = newQ
            inv.qualityLabel = qm.label
            inv.qualityShort = qm.short
            inv.effScale = qm.eff
            inv.cost = (inv.cost or 0) + Browser.REFURBISH_COST
            inv.marketVal = math.floor((inv.marketVal or 100) * 1.10 + 0.5)
            inv.refurbished = true
            inv.bids = nil

            Audio.Play("wb_upgrade")
            State.Float("翻新升档 ¥" .. inv.marketVal, "gold")
            State.Toast(string.format("清灰换硅脂成功！【%s】升为 %s（估价 ¥%d）", inv.shortName, inv.qualityLabel, inv.marketVal))
            State.Bump(s)
            return true, nil
        end
    end
    return false, "未找到货品"
end

function Browser.GenerateBids(s, uid, rng)
    local br = Browser.Ensure(s)
    if not br then return nil, "数据异常" end
    for _, inv in ipairs(br.inventory) do
        if inv.uid == uid then
            inv.inspected = true
            if inv.bids and #inv.bids >= 2 then
                return inv.bids, nil
            end
            local mv = inv.marketVal or 100
            local r1 = rng and rng:Next() or 0.5
            local r2 = rng and rng:Next() or 0.5
            local fastPrice = math.max(15, math.floor(mv * (0.88 + r1 * 0.06) + 0.5))
            local highProb = (inv.quality == "mint") and 0.60 or ((inv.quality == "good") and 0.45 or 0.25)
            local bid2
            if (rng and rng:Next() or 0.5) < highProb then
                local hp = math.max(fastPrice + 5, math.floor(mv * (1.02 + r2 * 0.09) + 0.5))
                bid2 = {
                    kind = "high",
                    buyer = "急用高价哥",
                    price = hp,
                    msg = string.format("正好急着装机用！¥%d 秒拍不废话。", hp),
                }
            else
                local lp = math.max(15, math.floor(mv * (0.76 + r2 * 0.08) + 0.5))
                bid2 = {
                    kind = "low",
                    buyer = "学生党刀客",
                    price = lp,
                    msg = string.format("学生党预算紧，¥%d 包邮行不行嘛？", lp),
                }
            end
            inv.bids = {
                {
                    kind = "fast",
                    buyer = "同城痛快哥",
                    price = fastPrice,
                    msg = string.format("本市面交秒收 ¥%d，当场确认收货。", fastPrice),
                },
                bid2,
            }
            Audio.Play("wb_click")
            State.Bump(s)
            return inv.bids, nil
        end
    end
    return nil, "未找到货品"
end

function Browser.AcceptBid(s, uid, bidIdx)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for i, inv in ipairs(br.inventory) do
        if inv.uid == uid then
            local bid = inv.bids and inv.bids[bidIdx or 1]
            if not bid then return false, "出价已失效" end
            local sellPrice = bid.price or inv.marketVal or 100
            local profit = sellPrice - (inv.cost or 0)
            s.cash = (s.cash or 0) + sellPrice
            s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + math.max(0, profit)
            State.RecordIncome(s, sellPrice, "other")
            br.profitTotal = (br.profitTotal or 0) + profit
            br.dealsClosed = (br.dealsClosed or 0) + 1
            Skills.AddStat(s, "flipsSold", 1)
            table.remove(br.inventory, i)

            if profit >= 0 then
                Audio.Play("wb_cash")
                State.Float(string.format("出货 +¥%d(净+%d)", sellPrice, profit), "gold")
                State.Toast(string.format("卖给%s得 ¥%d！净赚 ¥%d", bid.buyer, sellPrice, profit))
                State.AddLog(s, string.format("闲鱼卖出【%s】收¥%d（净赚¥%d）", inv.shortName, sellPrice, profit))
            else
                Audio.Play("wb_click")
                State.Float(string.format("止损 +¥%d(%d)", sellPrice, profit), "amber")
                State.Toast(string.format("止损出掉【%s】收 ¥%d（亏损 ¥%d）", inv.shortName, sellPrice, -profit))
                State.AddLog(s, string.format("闲鱼止损【%s】回款¥%d", inv.shortName, sellPrice))
            end
            State.Bump(s)
            return true, profit
        end
    end
    return false, "未找到货品"
end

-- ---------------------------------------------------------------------------
-- 贴吧情报：刷新每日3帖 -> 花2精查证发帖背景 -> 采纳联动次日暴涨/优惠券/口碑
-- ---------------------------------------------------------------------------
local MARKET_RUMOR_UP = {
    gold      = "【内部舅舅】听说下个版本要改深渊掉落，《毒奶粉》无色币明早大概率飙涨！",
    raid      = "【摸金情报】禁区明早刷新高爆率战区活动，《八宝粥》产币单价与金价齐飞！",
    boost     = "【冲星浪潮】赛季末最后三天，《农药峡谷》单价补贴和急单量全线上浮！",
    companion = "【周末连麦】平台明天搞语音嘉年华，《比心连麦》打赏单价直涨一波！",
    private   = "【跨服沙城】《一刀999》新合区在即，元宝需求井喷明早看涨！",
    account   = "【比武大会】《梦幻东游》明日开启群雄争霸，五开带队收益大涨！",
}

local MARKET_RUMOR_DOWN = {
    gold      = "【警告贴】工作室大批机房涌入《毒奶粉》，明早无色币恐大幅贬值缩水！",
    raid      = "【前线风声】《八宝粥》爆率暗改削弱风声传开，明天跑图单价可能大跌！",
    boost     = "【内卷预警】大批陪玩代练入驻《农药》，明天常规单价预计回落！",
    companion = "【冷清预警】近期连麦主播扎堆分流，《比心》明早收益恐走低！",
    private   = "【抛压预警】《一刀999》大行会集体清仓元宝，明早谨防双跌踩踏！",
    account   = "【改动风声】《梦幻东游》三界功绩收紧，明天五开收益预计小幅缩水！",
}

function Browser.RefreshIntel(s, rng, force)
    local br = Browser.Ensure(s)
    if not br then return nil end
    local day = s.day or 1
    if (not force) and br.lastIntelDay == day and #br.intel > 0 then
        return br.intel
    end
    br.lastIntelDay = day

    local order = Games.ORDER or { "gold", "raid", "boost", "companion", "private", "account" }
    local gIdx = rng and rng:Int(1, #order) or 1
    local targetGame = order[gIdx] or "gold"
    local dir = (rng and rng:Next() or 0.4) < 0.68 and "up" or "down"
    local marketIsTrue = (rng and rng:Next() or 0.3) < 0.72
    local flipIsTrue = (rng and rng:Next() or 0.3) < 0.76
    local orderIsTrue = (rng and rng:Next() or 0.3) < 0.78

    local marketBody = (dir == "up") and (MARKET_RUMOR_UP[targetGame] or MARKET_RUMOR_UP.gold)
        or (MARKET_RUMOR_DOWN[targetGame] or MARKET_RUMOR_DOWN.gold)
    local tgCfg = Games.Get(targetGame)

    br.intel = {
        {
            id = "intel_mkt_" .. day,
            board = "行情吧",
            kind = "market",
            title = string.format("%s · %s", tgCfg.short, dir == "up" and "明早看涨风声" or "明早看跌预警"),
            teaser = marketBody,
            targetGame = targetGame,
            dir = dir,
            isTrue = marketIsTrue,
            verified = false,
            adopted = false,
            verdictText = marketIsTrue
                and "查过发帖老哥历史战绩：前三次版本预测全中，实锤高可信！"
                or  "扒完主页发现是刚注册3天的小号，疑似狗庄发帖钓鱼接盘！",
        },
        {
            id = "intel_flip_" .. day,
            board = "图拉丁吧",
            kind = "flip",
            title = "同城数码捡漏口令与避雷贴",
            teaser = "兄弟整理了今日二手贩子翻车名单，还附带一张同城85折捡漏暗号券！",
            isTrue = flipIsTrue,
            verified = false,
            adopted = false,
            verdictText = flipIsTrue
                and "加精热帖！评论区十几个老哥实测券码可用，避雷清单全是真的。"
                or  "点进链接是引流刷单广告，评论区全在骂楼主骗点击！",
        },
        {
            id = "intel_ord_" .. day,
            board = "网吧瓜田",
            kind = "order",
            title = "邻街大老板组团悬赏帖",
            teaser = "极速网吧口碑贴正在热榜，回帖亮出战绩能攒口碑并吸引高价单！",
            isTrue = orderIsTrue,
            verified = false,
            adopted = false,
            verdictText = orderIsTrue
                and "极速网吧老水友顶帖实锤，晒战绩稳涨网吧口碑 +2！"
                or  "帖子早已被删封成水贴，过去回帖只会白浪费精力被喷。",
        },
    }
    br.unreadIntel = true
    return br.intel
end

function Browser.VerifyIntel(s, postId)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, post in ipairs(br.intel) do
        if post.id == postId then
            if post.verified then
                State.Toast("已查证过该贴：" .. (post.isTrue and "实锤可信" or "钓鱼假帖"))
                return false, "已查证"
            end
            if (s.p1.st.en or 0) < 2 then
                State.Toast("交叉核实帖子真伪需要 2 点精力")
                return false, "精力不足"
            end
            s.p1.st.en = State.Clamp((s.p1.st.en or 0) - 2)
            post.verified = true
            Skills.AddStat(s, "intelVerified", 1)
            Audio.Play("wb_click")
            State.Toast(post.isTrue and "查证结果：实锤可信，可放心采纳！" or "查证预警：狗庄钓鱼贴，千万别信！")
            State.Bump(s)
            return true, nil
        end
    end
    return false, "帖子不存在"
end

function Browser.AdoptIntel(s, postId)
    local br = Browser.Ensure(s)
    if not br then return false, "数据异常" end
    for _, post in ipairs(br.intel) do
        if post.id == postId then
            if post.adopted then
                State.Toast("该条情报已处置完毕")
                return false, "已处置"
            end
            post.adopted = true
            if post.isTrue then
                if post.kind == "market" then
                    Market.SetPendingForecast(s, post.targetGame, post.dir)
                    local g = Games.Get(post.targetGame)
                    Audio.Play("wb_upgrade")
                    State.Float("锁定明早风向!", "gold")
                    State.Toast(string.format("已采纳情报！明早 08:00 《%s》将按预期%s",
                        g.short, post.dir == "up" and "强势走高" or "明显回落"))
                    State.AddLog(s, string.format("贴吧锁定《%s》明早行情风向", g.short))
                elseif post.kind == "flip" then
                    br.flipCoupon = true
                    local revealed = 0
                    for _, o in ipairs(br.offers or {}) do
                        if o.quality == "flaw" and not o.probed then
                            o.probed = true
                            o.pitch = "【贴吧避雷曝光】实测为暗病返修货，谨慎出价！"
                            revealed = revealed + 1
                        end
                    end
                    Audio.Play("wb_upgrade")
                    State.Float("得闲鱼85折券!", "cyan")
                    State.Toast(string.format("领到闲鱼85折捡漏券%s！",
                        revealed > 0 and ("，并扒出" .. revealed .. "件暗病雷") or ""))
                else
                    s.p1.crew = s.p1.crew or { rep = 10 }
                    s.p1.crew.rep = math.min(100, (s.p1.crew.rep or 10) + 2)
                    s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 3)
                    Audio.Play("wb_cash")
                    State.Float("口碑+2 心情+3", "green")
                    State.Toast("贴吧亮战绩圈粉，网吧口碑 +2、心情 +3！")
                end
            else
                if post.verified then
                    br.scamsDodged = (br.scamsDodged or 0) + 1
                    s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 2)
                    Audio.Play("wb_click")
                    State.Float("举报钓鱼贴!", "green")
                    State.Toast("识破狗庄钓鱼贴并果断举报，避坑成功（心情+2）")
                else
                    local fine = math.min(math.floor(s.cash or 0), 10)
                    s.cash = (s.cash or 0) - fine
                    if fine > 0 then State.RecordExpense(s, fine, "other") end
                    s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 4)
                    Audio.Play("wb_alert")
                    State.Float("轻信假帖被坑!", "red")
                    State.Toast(fine > 0
                        and string.format("没查证就被假帖套路！交学费 -¥%d、心情 -4", fine)
                        or "轻信水贴白忙一场，心情 -4（下次先花2精查证）")
                end
            end
            State.Bump(s)
            return true, nil
        end
    end
    return false, "帖子不存在"
end

-- ---------------------------------------------------------------------------
-- 挂机桌面轻抢修微交互（3~5秒真实桌面任务管理器 / 防骗广告攻防）
-- ---------------------------------------------------------------------------
function Browser.TryTriggerDeskAlert(s, rng)
    local br = Browser.Ensure(s)
    if not br or not s.p1.pcOnline or s.p1.sleeping then return nil end
    if #(s.p1.windows or {}) == 0 then return nil end
    if State.runtime.pendingDeskAlert or State.runtime.pendingLiveEvent then return nil end
    if (br.alertCdSlices or 0) > 0 then
        br.alertCdSlices = br.alertCdSlices - 1
        return nil
    end
    if not rng or rng:Next() > 0.20 then return nil end

    br.alertCdSlices = 4
    local alert
    if rng:Next() < 0.58 then
        local rogueCpu = rng:Int(92, 99)
        local procs = {
            { id = "game",   name = "Game_Client.exe",  desc = "当前搬砖游戏主程序", cpu = rng:Int(16, 28), rogue = false },
            { id = "rogue",  name = "Miner_Update.exe", desc = "后台偷跑挖矿弹窗进程", cpu = rogueCpu,        rogue = true },
            { id = "qq",     name = "QQ_2014.exe",      desc = "企鹅聊天与派单客户端", cpu = rng:Int(3, 6),   rogue = false },
            { id = "audio",  name = "Audio_Svc.exe",    desc = "网抑云背景音乐服务",   cpu = rng:Int(2, 4),   rogue = false },
        }
        -- 随机打乱进程行顺序
        local swapIdx = rng:Int(1, 3)
        procs[2], procs[swapIdx] = procs[swapIdx], procs[2]
        alert = {
            kind = "taskmgr",
            title = "任务管理器 · 后台卡顿预警",
            subtitle = "有流氓进程狂吃CPU，揪出并结束它（误杀游戏扣10分）",
            procs = procs,
        }
    else
        alert = {
            kind = "scam_ad",
            title = "桌面右下角弹出高危回收广告",
            subtitle = "【官方认证】高价 ¥3.90/万秒收无色币与摸金币，点击即提现！",
            choices = {
                { id = "block", label = "识破举报拉黑", safe = true },
                { id = "click", label = "贪高价点进去", safe = false },
            },
        }
    end
    State.runtime.pendingDeskAlert = alert
    Audio.Play("wb_alert")
    return alert
end

function Browser.ResolveDeskAlert(s, alert, actionId)
    local br = Browser.Ensure(s)
    if not br or not alert then return nil end
    State.runtime.pendingDeskAlert = nil

    if alert.kind == "taskmgr" then
        local picked = nil
        for _, pr in ipairs(alert.procs or {}) do
            if pr.id == actionId then picked = pr; break end
        end
        if picked and picked.rogue then
            s.p1.memLoad = math.max(0, (s.p1.memLoad or 0) - 35)
            s.p1.hallLagActive = false
            br.deskEffSlices = math.max(br.deskEffSlices or 0, 2)
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 2)
            Audio.Play("wb_upgrade")
            State.Float("秒杀毒进程 +6%效!", "cyan")
            State.Toast("精准结束 Miner_Update.exe！内存释放，效率+6%持续1小时")
            State.Bump(s)
            return { ok = true, msg = "已结束流氓进程，后台搬砖恢复满速！" }
        elseif picked and picked.id == "game" then
            local aw = s.p1.windows and s.p1.windows[s.p1.activeWinIdx or 1]
            if aw and (aw.elapsedMin or 0) > 10 then
                aw.elapsedMin = math.max(0, aw.elapsedMin - 10)
            end
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 3)
            Audio.Play("wb_alert")
            State.Float("误杀游戏客户端!", "red")
            State.Toast("手滑结束了游戏进程！损失约10分钟本轮进度")
            State.Bump(s)
            return { ok = false, msg = "误杀了正在挂机的游戏进程！" }
        else
            Audio.Play("wb_click")
            State.Toast("那只是系统常规组件，流氓进程还在悄悄占内存")
            State.Bump(s)
            return { ok = false, msg = "未命中高占用挖矿进程" }
        end
    else
        if actionId == "block" then
            br.scamsDodged = (br.scamsDodged or 0) + 1
            s.p1.crew = s.p1.crew or { rep = 10 }
            s.p1.crew.rep = math.min(100, (s.p1.crew.rep or 10) + 1)
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 3)
            Audio.Play("wb_upgrade")
            State.Float("识破诈骗口碑+1!", "green")
            State.Toast("果断举报高仿回收诈骗弹窗！网吧口碑 +1、心情 +3")
            State.Bump(s)
            return { ok = true, msg = "已屏蔽高仿钓鱼弹窗" }
        else
            local fine = math.min(math.floor(s.cash or 0), 15)
            s.cash = (s.cash or 0) - fine
            if fine > 0 then State.RecordExpense(s, fine, "other") end
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 5)
            Audio.Play("wb_alert")
            State.Float("误点钓鱼险被骗!", "red")
            State.Toast(fine > 0
                and string.format("页面索要保证金！及时止损仍被套走 ¥%d", fine)
                or "好在没带够现金，受惊吓心情 -5（远离超高价野鸡回收）")
            State.Bump(s)
            return { ok = false, msg = "轻信野鸡高价回收弹窗被坑" }
        end
    end
end

function Browser.OnNewDay(s, rng)
    Browser.RefreshIntel(s, rng, true)
    Browser.RefreshOffers(s, rng, false, false)
end

function Browser.HasUnread(s)
    local br = Browser.Ensure(s)
    if not br then return false end
    return (br.unreadOffers == true) or (br.unreadIntel == true)
end

function Browser.MarkTabRead(s, tab)
    local br = Browser.Ensure(s)
    if not br then return end
    if tab == "xianyu" then
        br.unreadOffers = false
    elseif tab == "tieba" then
        br.unreadIntel = false
    end
end

return Browser
