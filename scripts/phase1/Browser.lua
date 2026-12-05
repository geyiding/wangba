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
local AuctionFlip = require("phase1/AuctionFlip")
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
            "开机正常，就是风扇吵且掉电略快。",
            "左摇杆微漂移，会折腾买回去换一下。",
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
        unreadOffers = false,
        unreadIntel = false,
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
    br.unreadOffers = false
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
                State.Toast("硬件暗病无法清灰修好，趁早止损出掉")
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
    gold      = "【内部】下版拟改深渊掉落，无色币明早看涨！",
    raid      = "【情报】禁区明早开高爆战区，摸金币齐飞！",
    boost     = "【冲星】赛季末最后三天，《农药》急单大涨！",
    companion = "【活动】平台明搞语音嘉年华，《比心》涨薪！",
    private   = "【合区】《一刀999》新合区，元宝需求看涨！",
    account   = "【比武】《梦幻》明日群雄争霸，五开大涨！",
}

local MARKET_RUMOR_DOWN = {
    gold      = "【警告】大量工作室涌入，明早无色币恐跳水！",
    raid      = "【风声】《八宝粥》暗削爆率，明天单价恐跌！",
    boost     = "【内卷】大批代练涌入《农药》，明天恐降价！",
    companion = "【分流】连麦主播扎堆分流，《比心》明早走低！",
    private   = "【抛压】《一刀999》大行会清仓，谨防踩踏！",
    account   = "【改动】《梦幻》收紧功绩，明天五开恐微跌！",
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
                and "查过发帖人历史战绩：前三次全中，可信！"
                or  "扒完主页是3天新号，疑似狗庄钓鱼接盘！",
        },
        {
            id = "intel_flip_" .. day,
            board = "图拉丁吧",
            kind = "flip",
            title = "同城数码捡漏口令与避雷贴",
            teaser = "汇总今日二贩翻车名单，附同城85折券！",
            isTrue = flipIsTrue,
            verified = false,
            adopted = false,
            verdictText = flipIsTrue
                and "热帖！十几个水友实测券码可用，避雷保真。"
                or  "点进全是刷单引流广告，评论区一片骂声！",
        },
        {
            id = "intel_ord_" .. day,
            board = "网吧瓜田",
            kind = "order",
            title = "邻街大老板组团悬赏帖",
            teaser = "极速口碑贴热榜，回帖晒战绩攒口碑招大单！",
            isTrue = orderIsTrue,
            verified = false,
            adopted = false,
            verdictText = orderIsTrue
                and "老水友顶帖实锤，晒战绩稳涨口碑 +2！"
                or  "水贴早已被删封，回帖白耗精力还被喷。",
        },
    }
    br.unreadIntel = false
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
                    AuctionFlip.ApplyTiebaHint(s, post.targetGame, post.dir)
                    local g = Games.Get(post.targetGame)
                    Audio.Play("wb_upgrade")
                    State.Float("锁定明早风向!", "gold")
                    State.Toast(string.format("已采纳情报！明早 08:00 《%s》将按预期%s（拍卖行已同步实锤）",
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
-- 挂机桌面/手机右下角弹广告与系统异常多步真实交互（4大场景：高仿广告 / 任务管理器 / 网吧限时福利 / 手机推送短信）
-- ---------------------------------------------------------------------------
function Browser.TryTriggerDeskAlert(s, rng)
    local br = Browser.Ensure(s)
    if not br or not s.p1.pcOnline or s.p1.sleeping then return nil end
    -- 第一天刚开机留白，优先把首波弹窗舞台让给局内游戏事件
    if (s.day or 1) == 1 and (s.minute or 0) < (19 * 60 + 15) then return nil end
    if #(s.p1.windows or {}) == 0 then return nil end
    if State.runtime.pendingDeskAlert or State.runtime.pendingLiveEvent then return nil end
    if (br.alertCdSlices or 0) > 0 then
        br.alertCdSlices = br.alertCdSlices - 1
        return nil
    end
    if not rng or rng:Next() > 0.24 then return nil end

    br.alertCdSlices = 3
    local roll = rng:Next()
    local function kindFromRoll(v)
        if v < 0.34 then return "taskmgr"
        elseif v < 0.66 then return "scam_ad"
        elseif v < 0.84 then return "flash_deal"
        else return "phone_push" end
    end
    if br.lastDeskAlertKind and kindFromRoll(roll) == br.lastDeskAlertKind then
        roll = (roll + 0.36) % 1.0
    end
    local alert
    if roll < 0.34 then
        local rogueCpu = rng:Int(92, 99)
        local procs = {
            { id = "game",   name = "Game_Client.exe",  desc = "当前搬砖游戏主程序",     path = "C:\\Games\\DNF\\Client.exe",          signer = "正版数字签名",     memMb = rng:Int(980, 1420), cpu = rng:Int(16, 28), rogue = false },
            { id = "rogue",  name = "Miner_Update.exe", desc = "后台偷跑挖矿弹窗进程",   path = "C:\\Users\\Temp\\svch0st_miner.exe",   signer = "未知来源 · 高危", memMb = rng:Int(640, 1120), cpu = rogueCpu,          rogue = true },
            { id = "qq",     name = "QQ_2014.exe",      desc = "企鹅聊天与派单客户端",   path = "C:\\Program Files\\Tencent\\QQ.exe",   signer = "Tencent 验证签名", memMb = rng:Int(180, 260),  cpu = rng:Int(3, 6),   rogue = false },
            { id = "audio",  name = "Audio_Svc.exe",    desc = "网抑云背景音乐服务",     path = "C:\\Windows\\System32\\AudioSvc.exe",  signer = "Microsoft Windows", memMb = rng:Int(48, 92),    cpu = rng:Int(2, 4),   rogue = false },
        }
        local swapIdx = rng:Int(1, 3)
        procs[2], procs[swapIdx] = procs[swapIdx], procs[2]
        alert = {
            kind = "taskmgr",
            cornerTag = "电脑管家 · CPU警报",
            cornerTitle = string.format("CPU 占用飙至 %d%%！", rogueCpu),
            cornerSub = "疑有挖矿/弹窗进程，结束可享+6%效率",
            title = "Windows 任务管理器 · 异常排查",
            subtitle = "核对可疑进程路径与签名，再决定是否结束。",
            rogueCpu = rogueCpu,
            procs = procs,
        }
    elseif roll < 0.66 then
        local variant = (rng:Next() < 0.5) and "gold" or "box"
        local isLegit = (rng:Next() < 0.42)
        if variant == "gold" then
            if isLegit then
                alert = {
                    kind = "scam_ad",
                    variant = "gold",
                    isLegit = true,
                    badge = "渠道补贴",
                    headline = "合作补贴 ¥2.15/万 收币",
                    cornerTag = "活动推送 · 合作渠道",
                    cornerTitle = "合作老渠道 ¥2.15/万 补贴收币",
                    cornerSub = "官网核验通道 · 无押金零手续费 ›",
                    title = "极速合作渠道 · 限时补贴",
                    subtitle = "比平常高约 ¥0.30/万，名额有限",
                    fakeUrl = "https://pay.jisu-gold.cn/vip",
                    step1Headline = "老渠道冲量补贴 ¥2.15/万！",
                    step1Body = "合作老渠道月末冲量，核验直连无手续费。",
                    step1Btn = "立即查看渠道 ›",
                    step2Headline = "合作老渠道 · 零押金秒结",
                    step2Clue = "官网 .cn 域名 · 无手续费直达",
                    depositFee = 0,
                    rewardCash = 32,
                    realLucky = true,
                }
            else
                alert = {
                    kind = "scam_ad",
                    variant = "gold",
                    isLegit = false,
                    badge = "高价秒收",
                    headline = "¥3.90/万 无视行情秒收",
                    cornerTag = "广告弹窗 · 限时高价",
                    cornerTitle = "¥3.90/万 秒收无色/摸金币！",
                    cornerSub = "【渠道直收】免手续费秒到微信，名额仅剩3位 ›",
                    title = "极速秒收宝 · 官方高价回收",
                    subtitle = "点击一键估价，高于市场价 220% 直接兑现",
                    fakeUrl = "http://vip-gold888.xyz/cash",
                    step1Headline = "全场最高 ¥3.90/万 通道已开启！",
                    step1Body = "本店无视波动，¥3.90/万 秒打微信！",
                    step1Btn = "立即一键高价估价 ›",
                    step2Headline = "先交 ¥18 验资保证金",
                    step2Clue = "网址 vip-gold888.xyz · 异常押金不退",
                    depositFee = 18,
                    realLucky = false,
                }
            end
        else
            if isLegit then
                alert = {
                    kind = "scam_ad",
                    variant = "box",
                    isLegit = true,
                    badge = "联盟福利",
                    headline = "¥9.9 网吧外设福袋",
                    cornerTag = "网吧联盟 · 外设福袋",
                    cornerTitle = "¥9.9 抢网吧联盟外设回血福袋",
                    cornerSub = "正牌赞助清库存！网吧前台扫码可核销 ›",
                    title = "网吧联盟 · 赞助商福袋",
                    subtitle = "限时官方合作福袋，中奖返现可核销",
                    fakeUrl = "https://mall.wangba-union.cn/box",
                    step1Headline = "网吧联盟官方清仓！¥9.9 抽外设/返现券",
                    step1Body = "合作网吧专属，核验 .cn 官网领 ¥38 补贴。",
                    step1Btn = "拆开福袋看看 ›",
                    step2Headline = "核验通过 · 领 ¥9.9 补贴福袋",
                    step2Clue = "官网 .cn 域名 · 支持前台核销",
                    depositFee = 10,
                    rewardCash = 38,
                    realLucky = true,
                }
            else
                alert = {
                    kind = "scam_ad",
                    variant = "box",
                    isLegit = false,
                    badge = "限时盲盒",
                    headline = "¥1 抢旗舰显卡盲盒",
                    cornerTag = "弹窗推荐 · 外设盲盒",
                    cornerTitle = "1元抢旗舰显卡+红轴键盘！",
                    cornerSub = "网吧清仓补贴盲盒！拆中率高达98% ›",
                    title = "幸运外设清仓 · 限时特惠页",
                    subtitle = "限时倒计时清仓，人人有份先到先得",
                    fakeUrl = "http://ta0ba0-box99.top/win",
                    step1Headline = "网吧联盟清仓！一折抽高刷鼠标+红轴键盘",
                    step1Body = "滚播「刚中 4070 显卡」「中降噪耳机」，免费试拆！",
                    step1Btn = "免费试拆一次盲盒 ›",
                    step2Headline = "先交 ¥18 保价押金发货",
                    step2Clue = "网址 ta0ba0-box99.top · 不支持货到付款",
                    depositFee = 18,
                    realLucky = false,
                }
            end
        end
    elseif roll < 0.84 then
        alert = {
            kind = "flash_deal",
            cornerTag = "网吧内网 · 限时福利",
            cornerTitle = "极速吧台 5 分钟拼单特惠！",
            cornerSub = "¥6 热卤蛋泡面特惠 / ¥15 抢 ¥25 网费补贴券 ›",
            title = "极速网吧内网 · 限时福利社",
            subtitle = "苏晚晴内网群限量拼单，任选一项立即生效：",
            mealCost = 6,
            cardCost = 15,
            cardGain = 25,
        }
    else
        local isReal = (rng:Next() < 0.35)
        if isReal then
            alert = {
                kind = "phone_push",
                isReal = true,
                cornerTag = "手机短信 · 会员补贴",
                cornerTitle = "极速网吧会员满勤现金补贴",
                cornerSub = "您本周搬砖表现优异，可领取 ¥18 现金补贴 ›",
                title = "短信详情 · 极速网吧会员中心",
                subtitle = "发件人：极速网吧官方号（已认证蓝V）",
                senderNo = "极速网吧官方服务号",
                smsBody = "【极速网吧】获本周活跃补贴 ¥18，验证直转钱包。",
                step2Title = "核验无误 · 官方补贴直接到账",
                step2Note = "蓝V官方活动零门槛零押金，点击直接到账 ¥18 现金！",
                rewardCash = 18,
            }
        else
            alert = {
                kind = "phone_push",
                isReal = false,
                cornerTag = "手机短信 · 快递理赔",
                cornerTitle = "你的二手外设快递丢失理赔 ¥80",
                cornerSub = "【顺丰速运】包裹异常，点击链接填验证码领赔付 ›",
                title = "短信详情 · 包裹异常理赔通知",
                subtitle = "发件人：1069-0088-FAKE（境外未知通道）",
                senderNo = "1069-0088-FAKE（陌生个人号）",
                smsBody = "【快递理赔】包裹损毁赔 ¥80，点链填验证码领款！",
                step2Title = "高危页面索要「银行卡+短信验证码」",
                step2Note = "发件非官方客服，正规理赔绝不会索要 6 位验证码！",
                fineAmt = 16,
            }
        end
    end
    br.lastDeskAlertKind = alert and alert.kind or br.lastDeskAlertKind
    State.runtime.pendingDeskAlert = alert
    return alert
end

function Browser.ResolveDeskAlert(s, alert, actionId)
    local br = Browser.Ensure(s)
    if not br or not alert then return nil end
    State.runtime.pendingDeskAlert = nil

    if alert.kind == "taskmgr" then
        if actionId == "ignore" then
            s.p1.memLoad = math.min(100, (s.p1.memLoad or 0) + 12)
            s.p1.hallLagActive = true
            Audio.Play("wb_click")
            State.Toast("已忽略后台警告，主机负载略微上升")
            State.Bump(s)
            return {
                ok = false, badge = "暂未处理", title = "忽略后台挖矿弹窗",
                detail = "偷跑进程持续占内存，大厅机器可能掉帧。",
                fxText = "内存负载 +12% · 建议后续清内存",
            }
        end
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
            return {
                ok = true, badge = "清理成功", title = "精准击杀挖矿木马！",
                detail = string.format("已强行终结 %s（CPU %d%%），后台内存全面释放。", picked.name, picked.cpu or 95),
                fxText = "心情 +2 · 挂机效率 +6%（持续1小时）",
            }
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
            return {
                ok = false, badge = "操作失误", title = "误杀搬砖游戏主程序！",
                detail = "Game_Client.exe 被强行关闭重启，本轮刷图进度白白丢了一截。",
                fxText = "当前轮次进度 -10分钟 · 心情 -3",
            }
        else
            Audio.Play("wb_click")
            State.Toast("那是系统正常服务，流氓进程还在悄悄占内存")
            State.Bump(s)
            return {
                ok = false, badge = "未命中目标", title = "关闭了无害组件",
                detail = "系统服务会自动重启，挖矿程序尚未清除。",
                fxText = "效率无加成 · 下次可核对「数字签名」",
            }
        end
    elseif alert.kind == "flash_deal" then
        if actionId == "meal" then
            local cost = alert.mealCost or 6
            if (s.cash or 0) < cost then
                State.Toast("拼单热卤面需要现金 ¥" .. cost)
                return { ok = false, badge = "余额不足", title = "现金不够拼单", detail = "口袋现金不足以参加本次吧台拼单。", fxText = "无消耗" }
            end
            s.cash = s.cash - cost
            State.RecordExpense(s, cost, "food")
            s.p1.st.fu = State.Clamp((s.p1.st.fu or 50) + 34)
            s.p1.st.en = State.Clamp((s.p1.st.en or 60) + 6)
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 5)
            Audio.Play("wb_eat")
            State.Float("拼单泡面 饱腹+34!", "green")
            State.Bump(s)
            return {
                ok = true, badge = "拼单成功", title = "拿到吧台 ¥6 特惠热卤蛋面！",
                detail = "热泡面配卤蛋端到桌边，比正价省一半。",
                fxText = string.format("现金 -¥%d · 饱腹 +34 · 精力 +6 · 心情 +5", cost),
            }
        elseif actionId == "card" then
            local cost = alert.cardCost or 15
            local gain = alert.cardGain or 25
            if (s.cash or 0) < cost then
                State.Toast("抢网费补贴券需要现金 ¥" .. cost)
                return { ok = false, badge = "余额不足", title = "现金不够抢券", detail = "钱包现金不足以支付网费补贴团购。", fxText = "无消耗" }
            end
            s.cash = s.cash - cost
            State.RecordExpense(s, cost, "card")
            s.p1.cardBalance = (s.p1.cardBalance or 0) + gain
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 4)
            Audio.Play("wb_cash")
            State.Float(string.format("网费卡 +%d!", gain), "gold")
            State.Bump(s)
            return {
                ok = true, badge = "抢券成功", title = string.format("¥%d 拿下 ¥%d 上网卡补贴！", cost, gain),
                detail = "团购网费直接充进上机卡，净赚 ¥10。",
                fxText = string.format("现金 -¥%d · 网费卡 +¥%d · 心情 +4", cost, gain),
            }
        else
            Audio.Play("wb_click")
            State.Bump(s)
            return { ok = true, badge = "已跳过", title = "暂不参加拼单", detail = "专心盯着眼前机位继续肝图。", fxText = "钱包未扣费" }
        end
    elseif alert.kind == "phone_push" then
        if actionId == "claim_vip" and alert.isReal then
            local rew = alert.rewardCash or 18
            s.cash = (s.cash or 0) + rew
            s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + rew
            State.RecordIncome(s, rew, "other", string.format("+¥%d 会员补贴到账!", rew))
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 6)
            Audio.Play("wb_bigdrop")
            State.Float(string.format("+¥%d 补贴到账!", rew), "gold")
            State.Bump(s)
            return {
                ok = true, badge = "补贴到账", title = string.format("领到极速网吧现金补贴 +¥%d！", rew),
                detail = "蓝V官方通知无误，补贴现金已到账。",
                fxText = string.format("现金 +¥%d · 心情 +6", rew),
            }
        elseif actionId == "verify_pay" then
            local fine = math.min(math.floor(s.cash or 0), alert.fineAmt or 16)
            s.cash = (s.cash or 0) - fine
            if fine > 0 then State.RecordExpense(s, fine, "other") end
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 6)
            Audio.Play("wb_alert")
            State.Float("验证码被盗刷!", "red")
            State.Bump(s)
            return {
                ok = false, badge = "中招被骗", title = "验证码被钓鱼网站秒转走！",
                detail = "非官方理赔页，填完验证码钱被秒转走。",
                fxText = fine > 0 and string.format("现金 -¥%d · 心情 -6", fine) or "兜里没钱躲过扣款 · 心情 -6",
            }
        else
            br.scamsDodged = (br.scamsDodged or 0) + 1
            if not alert.isReal then
                s.p1.crew = s.p1.crew or { rep = 10 }
                s.p1.crew.rep = math.min(100, (s.p1.crew.rep or 10) + 1)
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 3)
                Audio.Play("wb_upgrade")
                State.Float("拦截短信诈骗!", "green")
                State.Bump(s)
                return {
                    ok = true, badge = "识破钓鱼", title = "拉黑虚假理赔短信！",
                    detail = "一眼识破 1069 野号，帮邻桌避了个坑。",
                    fxText = "口碑 +1 · 心情 +3 · 0 损失",
                }
            else
                Audio.Play("wb_click")
                State.Bump(s)
                return { ok = true, badge = "已忽略", title = "关闭了这条推送", detail = "错过了本次会员领钱通知。", fxText = "无资金变动" }
            end
        end
    else
        -- scam_ad（真假博弈：可能是正规活动，也可能是高危钓鱼）
        local isLegit = (alert.isLegit == true)
        if actionId == "dismiss" then
            if not isLegit then
                br.scamsDodged = (br.scamsDodged or 0) + 1
            end
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + (isLegit and 0 or 2))
            Audio.Play("wb_click")
            State.Toast(isLegit and "随手关闭了活动弹窗" or "随手关掉右下角可疑弹窗广告（心情 +2）")
            State.Bump(s)
            return {
                ok = true,
                badge = isLegit and "暂未参与" or "防骗避坑",
                title = isLegit and "错过了合作补贴弹窗" or "未点击可疑弹窗广告",
                detail = isLegit
                    and "刚才那个 .cn 合作活动其实能顺手赚一笔小补贴。"
                    or "天上不会掉离谱好价，随手关闭最为稳妥。",
                fxText = isLegit and "错过真福利" or "心情 +2 · 防骗避坑 +1",
            }
        elseif actionId == "block" then
            if isLegit then
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 2)
                Audio.Play("wb_click")
                State.Float("误报真福利!", "red")
                State.Toast("那是正规合作活动！误报错过补贴（心情 -2）")
                State.Bump(s)
                return {
                    ok = false, badge = "误报错失", title = "那是正规补贴活动！",
                    detail = string.format("核实 %s 为正规合作域名，白白错过了这波福利。", alert.fakeUrl or "合作通道"),
                    fxText = "错失福利 · 心情 -2",
                }
            end
            br.scamsDodged = (br.scamsDodged or 0) + 1
            s.p1.crew = s.p1.crew or { rep = 10 }
            s.p1.crew.rep = math.min(100, (s.p1.crew.rep or 10) + 1)
            s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 3)
            Audio.Play("wb_upgrade")
            State.Float("识破诈骗口碑+1!", "green")
            State.Toast("果断举报高仿钓鱼网页！网吧口碑 +1、心情 +3")
            State.Bump(s)
            return {
                ok = true, badge = "防骗成功", title = "识破「假域名+保证金」诈骗套路！",
                detail = string.format("你在付款前识破了 %s 的钓鱼套路，顺手举报封禁。", alert.fakeUrl or "可疑网站"),
                fxText = "网吧口碑 +1 · 心情 +3 · 保住本金",
            }
        else
            if isLegit or alert.realLucky then
                local rew = alert.rewardCash or 35
                s.cash = (s.cash or 0) + rew
                s.p1.totalEarnedP1 = (s.p1.totalEarnedP1 or 0) + rew
                State.RecordIncome(s, rew, "other", string.format("+¥%d 正规福利到账!", rew))
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) + 5)
                Audio.Play("wb_bigdrop")
                State.Float(string.format("真福利 +¥%d!", rew), "gold")
                State.Bump(s)
                return {
                    ok = true, badge = "真羊毛", title = string.format("正规福利到账 +¥%d！", rew),
                    detail = "正规域名无误，补贴现金转入钱包。",
                    fxText = string.format("现金 +¥%d · 心情 +5", rew),
                }
            else
                local fine = math.min(math.floor(s.cash or 0), alert.depositFee or 15)
                s.cash = (s.cash or 0) - fine
                if fine > 0 then State.RecordExpense(s, fine, "other") end
                s.p1.st.mo = State.Clamp((s.p1.st.mo or 50) - 5)
                Audio.Play("wb_alert")
                State.Float("误点钓鱼被骗!", "red")
                State.Bump(s)
                return {
                    ok = false, badge = "惨遭套路", title = fine > 0 and string.format("交完 ¥%d 保证金后页面直接 404！", fine) or "差点被假页面套走钱包！",
                    detail = fine > 0
                        and string.format("转 ¥%d 验资后客服失联，高价回收全是坑！", fine)
                        or "好在兜里现金不够没被划走，认准域名！",
                    fxText = fine > 0 and string.format("现金 -¥%d · 心情 -5", fine) or "虚惊一场 · 心情 -5",
                }
            end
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
