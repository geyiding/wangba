-- ============================================================================
-- MarketDeskApp: 统一游戏交易大厅 + 我购买的（全虚拟涨跌资产一站式交易）
--   * 四大资产分类：游戏币(3) / 装备(24档3页) / 材料(AuctionFlip) / 靓号(IdSniper)
--   * 我购买的(N)：统一汇总 4 类持仓估值与浮动盈亏，并按品类弹出对应买卖按键
--   * 遵循 minigame-ui-spec：网格内严格 0 字纯图、无框大主图+光晕、零框中框、零Emoji
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local GameEngine = require("core/GameEngine")
local Games = require("config/Games")
local Market = require("phase1/Market")
local ItemMarket = require("phase1/ItemMarket")
local AuctionFlip = require("phase1/AuctionFlip")
local IdSniper = require("phase1/IdSniper")
local Skills = require("phase1/Skills")
local Audio = require("core/AudioService")
local W = require("ui/MarketDeskWidgets")

local MarketDeskApp = {}

local setVis = W.setVis
local fmtShort = W.fmtShort
local fmtFull = W.fmtFull

local SNIPER_HYPE_MULTS = {
    hot  = { 1.00, 1.45, 1.95, 2.35, 2.05, 1.72 },
    warm = { 1.00, 1.18, 1.38, 1.48, 1.36, 1.24 },
    cold = { 1.00, 0.82, 0.68, 0.56, 0.48, 0.42 },
}

local function sniperCatGlow(cat)
    if cat == "short" then return W.RARITY_GLOW.blue end
    if cat == "lucky" then return W.RARITY_GLOW.orange end
    return W.RARITY_GLOW.common
end

local function matGameGlow(gameKey)
    if gameKey == "gold" then return W.RARITY_GLOW.blue end
    if gameKey == "raid" then return W.RARITY_GLOW.common end
    if gameKey == "account" then return W.RARITY_GLOW.orange end
    if gameKey == "private" then return W.RARITY_GLOW.mythic end
    return W.RARITY_GLOW.purple
end

function MarketDeskApp.Build(getStateFn, callbacks)
    callbacks = callbacks or {}
    local topTab = "hall"     -- "hall" | "owned"
    local hallSub = "coin"    -- "coin" | "item" | "mat" | "sniper"
    local curCoinKey = "gold"
    local curItemId = ItemMarket.ITEMS[1].id
    local curMatId = AuctionFlip.CATALOG[1].id
    local curSniperUid = nil
    local itemPage = 1
    local ownedPage = 1
    local coinBuyQty = 5
    local ownedSel = { kind = "coin", id = "gold" }
    local coinOfflineOpen = false

    local refs = {
        coinTiles = {}, itemTiles = {}, itemTierBtns = {},
        matTiles = {}, sniperTiles = {}, ownedTiles = {},
    }
    local itemSlotIds = {}
    local matSlotIds = {}
    local sniperSlotUids = {}
    local ownedSlotEntries = {}
    local refresh

    -- 一级带图主标签：[交易大厅] | [我购买的(N)]
    refs.btnTabHall = W.makeIconTabButton {
        text = "交易大厅", icon = W.HALL_BADGE, iconSize = 18,
        flexGrow = 1, flexBasis = 0, height = 32, fontSize = 11.5, variant = "gold",
        onClick = function()
            Audio.Play("wb_click")
            topTab = "hall"
            refresh()
        end,
    }
    refs.btnTabOwned = W.makeIconTabButton {
        text = "我的资产", icon = W.VAULT_ICON, iconSize = 18,
        flexGrow = 1, flexBasis = 0, height = 32, fontSize = 11.5, variant = "slate",
        onClick = function()
            Audio.Play("wb_click")
            topTab = "owned"
            coinOfflineOpen = false
            refresh()
        end,
    }

    -- -----------------------------------------------------------------------
    -- 交易大厅 · 单行氛围横幅 + 4类资产页签 + 对应纯图展台网格
    -- -----------------------------------------------------------------------
    refs.hallBanner = W.HallBannerWidget { width = "100%", height = 32, flexShrink = 0 }

    refs.btnSubCoin = W.makeIconTabButton {
        text = "游戏币", icon = W.COIN_ICONS.gold, iconSize = 14, gap = 3,
        flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10, variant = "gold", paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); hallSub = "coin"; refresh() end,
    }
    refs.btnSubItem = W.makeIconTabButton {
        text = "装备", icon = W.SWORD_ICON, iconSize = 14, gap = 3,
        flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10, variant = "slate", paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); hallSub = "item"; refresh() end,
    }
    refs.btnSubMat = W.makeIconTabButton {
        text = "材料", icon = W.MAT_ICON, iconSize = 14, gap = 3,
        flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10, variant = "slate", paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); hallSub = "mat"; refresh() end,
    }
    refs.btnSubSniper = W.makeIconTabButton {
        text = "靓号", icon = W.SNIPER_ICON, iconSize = 14, gap = 3,
        flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10, variant = "slate", paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); hallSub = "sniper"; refresh() end,
    }
    refs.hallSubRow = UI.Row {
        width = "100%", height = 28, gap = 4, flexShrink = 0,
        children = { refs.btnSubCoin, refs.btnSubItem, refs.btnSubMat, refs.btnSubSniper },
    }

    -- 1) 3 列纯图游戏币展台（0 文字）
    local coinMeta = {
        { key = "gold",    label = "无色金币" },
        { key = "raid",    label = "摸金哈夫币" },
        { key = "private", label = "私服元宝" },
    }
    local coinTileNodes = {}
    for idx, cm in ipairs(coinMeta) do
        local tile = W.makeShowcaseTile(function()
            Audio.Play("wb_click")
            curCoinKey = cm.key
            refresh()
        end)
        refs.coinTiles[idx] = { key = cm.key, tile = tile }
        coinTileNodes[idx] = tile
    end
    refs.hallCoinGrid = UI.Row {
        width = "100%", height = 90, gap = 8, flexShrink = 0,
        children = coinTileNodes,
    }

    -- 2) 4 列 × 2 行纯图装备展示网格（8 格预创建，支持 3 档 24 件装备，0 文字）
    local itemRows = {}
    for r = 1, 2 do
        local rowTiles = {}
        for c = 1, 4 do
            local idx = (r - 1) * 4 + c
            local tile = W.makeShowcaseTile(function()
                local slotId = itemSlotIds[idx]
                if not slotId then return end
                Audio.Play("wb_click")
                curItemId = slotId
                refresh()
            end)
            refs.itemTiles[idx] = tile
            rowTiles[c] = tile
        end
        itemRows[r] = UI.Row { width = "100%", height = 65, gap = 6, children = rowTiles }
    end
    refs.hallItemGrid = UI.Column {
        width = "100%", height = 136, gap = 6, flexShrink = 0,
        children = itemRows,
    }

    local tierMeta = {
        { page = 1, label = "平价 ¥18~480" },
        { page = 2, label = "进阶 ¥720~6.8k" },
        { page = 3, label = "神装 ¥9.8k~8.8万" },
    }
    local tierBtnNodes = {}
    for idx, tm in ipairs(tierMeta) do
        local tb = UITheme.Button {
            text = tm.label, flexGrow = 1, flexBasis = 0, height = 24, fontSize = 9.5,
            variant = (idx == 1) and "gold" or "slate", paddingHorizontal = 2,
            onClick = function()
                Audio.Play("wb_click")
                itemPage = tm.page
                local firstCfg = ItemMarket.ITEMS[(itemPage - 1) * 8 + 1]
                if firstCfg then curItemId = firstCfg.id end
                refresh()
            end,
        }
        refs.itemTierBtns[idx] = tb
        tierBtnNodes[idx] = tb
    end
    refs.itemTierBar = UI.Row {
        width = "100%", height = 24, gap = 5, flexShrink = 0,
        children = tierBtnNodes,
    }

    -- 3) 3 列 × 2 行纯图材料展示网格（6 种大宗材料，0 文字）
    local matRows = {}
    for r = 1, 2 do
        local rowTiles = {}
        for c = 1, 3 do
            local idx = (r - 1) * 3 + c
            local tile = W.makeShowcaseTile(function()
                local mId = matSlotIds[idx]
                if not mId then return end
                Audio.Play("wb_click")
                curMatId = mId
                refresh()
            end)
            refs.matTiles[idx] = tile
            rowTiles[c] = tile
        end
        matRows[r] = UI.Row { width = "100%", height = 65, gap = 8, children = rowTiles }
    end
    refs.hallMatGrid = UI.Column {
        width = "100%", height = 136, gap = 6, flexShrink = 0,
        children = matRows,
    }

    -- 4) 3 列 × 2 行纯图靓号展示网格（6 个每日开服抢注目标，0 文字）
    local sniperRows = {}
    for r = 1, 2 do
        local rowTiles = {}
        for c = 1, 3 do
            local idx = (r - 1) * 3 + c
            local tile = W.makeShowcaseTile(function()
                local uid = sniperSlotUids[idx]
                if not uid then return end
                Audio.Play("wb_click")
                curSniperUid = uid
                refresh()
            end)
            refs.sniperTiles[idx] = tile
            rowTiles[c] = tile
        end
        sniperRows[r] = UI.Row { width = "100%", height = 65, gap = 8, children = rowTiles }
    end
    refs.hallSniperGrid = UI.Column {
        width = "100%", height = 136, gap = 6, flexShrink = 0,
        children = sniperRows,
    }

    refs.hallTopBox = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = {
            refs.hallBanner,
            refs.hallSubRow,
            refs.hallCoinGrid,
            refs.hallItemGrid,
            refs.itemTierBar,
            refs.hallMatGrid,
            refs.hallSniperGrid,
        },
    }

    -- -----------------------------------------------------------------------
    -- 我购买的 · 金库头 + 4×2 统一持仓纯图库 + 翻页条（汇总 4 类资产）
    -- -----------------------------------------------------------------------
    refs.ownedHeader = W.OwnedVaultHeader { width = "100%", height = 44, flexShrink = 0 }

    local ownedRows = {}
    for r = 1, 2 do
        local rowTiles = {}
        for c = 1, 4 do
            local idx = (r - 1) * 4 + c
            local tile = W.makeShowcaseTile(function()
                local meta = ownedSlotEntries[idx]
                if not meta then return end
                Audio.Play("wb_click")
                ownedSel = { kind = meta.kind, id = meta.id }
                coinOfflineOpen = false
                refresh()
            end)
            refs.ownedTiles[idx] = tile
            rowTiles[c] = tile
        end
        ownedRows[r] = UI.Row { width = "100%", height = 62, gap = 6, children = rowTiles }
    end
    refs.ownedGridBox = UI.Column {
        width = "100%", height = 130, gap = 6, flexShrink = 0,
        children = ownedRows,
    }

    refs.btnOwnedPrev = UITheme.Button {
        text = "◀ 上页", width = 62, height = 22, fontSize = 9.5, variant = "slate", paddingHorizontal = 2,
        onClick = function()
            if ownedPage > 1 then
                Audio.Play("wb_click")
                ownedPage = ownedPage - 1
                refresh()
            end
        end,
    }
    refs.lblOwnedPage = UI.Label {
        text = "第 1 / 1 页", flexGrow = 1, flexBasis = 0, fontSize = 10, color = UITheme.C.textSub,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnOwnedNext = UITheme.Button {
        text = "下页 ▶", width = 62, height = 22, fontSize = 9.5, variant = "slate", paddingHorizontal = 2,
        onClick = function()
            Audio.Play("wb_click")
            ownedPage = ownedPage + 1
            refresh()
        end,
    }
    refs.ownedPagerBar = UI.Row {
        width = "100%", height = 22, gap = 6, alignItems = "center", flexShrink = 0,
        children = { refs.btnOwnedPrev, refs.lblOwnedPage, refs.btnOwnedNext },
    }

    refs.ownedTopBox = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = {
            refs.ownedHeader,
            refs.ownedGridBox,
            refs.ownedPagerBar,
        },
    }

    refs.ownedEmptyImg = UITheme.HDImage {
        src = W.VAULT_ICON, width = 128, height = 128, fit = "contain", flexShrink = 0,
    }
    refs.ownedEmptyLbl = UI.Label {
        text = "暂无持仓，快去交易大厅选购吧", fontSize = 11.5, color = UITheme.C.textSub,
        width = "100%", height = 20, textAlign = "center", whiteSpace = "nowrap",
    }
    refs.ownedEmptyBtn = UITheme.Button {
        text = "去交易大厅", width = "66%", alignSelf = "center", height = 38, fontSize = 12.5, variant = "gold",
        onClick = function() Audio.Play("wb_click"); topTab = "hall"; refresh() end,
    }
    refs.ownedEmptyBox = UI.Column {
        width = "100%", height = 320, flexShrink = 0,
        justifyContent = "center", alignItems = "center", gap = 12,
        children = { refs.ownedEmptyImg, refs.ownedEmptyLbl, refs.ownedEmptyBtn },
    }

    -- -----------------------------------------------------------------------
    -- 中央共用主舞台 + 平滑波动曲线图
    -- -----------------------------------------------------------------------
    refs.curve = W.HeroCurveWidget { width = "100%", height = 176, flexShrink = 0 }

    -- -----------------------------------------------------------------------
    -- 交易回调辅助
    -- -----------------------------------------------------------------------
    local function clampCoinQty(v)
        return math.max(1, math.min(500, math.floor(tonumber(v) or 5)))
    end

    local function afterCoinTrade(ok, res, isBuy)
        if ok and res then
            if isBuy then
                refs.curve:ShowTradeStamp(string.format("买入%.1f万 @¥%.2f", res.wan or 0, res.price or 0), "gold")
            elseif res.hadAvg then
                local sign = res.pnl >= 0 and "+" or "-"
                refs.curve:ShowTradeStamp(
                    string.format("兑现+¥%.1f (%s¥%.1f)", res.net or 0, sign, math.abs(res.pnl or 0)),
                    res.pnl >= 0 and "up" or "dn"
                )
            else
                refs.curve:ShowTradeStamp(string.format("兑现 +¥%.1f", res.net or 0), "gold")
            end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end
    end

    local function afterItemTrade(ok, res, isBuy)
        if ok and res then
            if isBuy then
                refs.curve:ShowTradeStamp(string.format("买入1件 %s", fmtShort(res.price, true)), "gold")
            else
                local sign = res.pnl >= 0 and "+" or "-"
                refs.curve:ShowTradeStamp(
                    string.format("出手+¥%.0f (%s¥%.0f)", res.net or 0, sign, math.abs(res.pnl or 0)),
                    res.pnl >= 0 and "up" or "dn"
                )
            end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end
    end

    local function calcMaxBuyWan(s, coinK)
        local cash = s.cash or 0
        if cash < 0.5 then return 0 end
        local _, unitCost = Market.GetSpotBuyQuote(s, coinK, 1)
        local est = math.floor((cash / math.max(0.1, unitCost)) * 10) / 10
        local _, _, rem = Market.GetDailyBuyQuota(s)
        est = math.min(est, rem)
        for _ = 1, 3 do
            if est < 0.5 then return 0 end
            local c = Market.GetSpotBuyQuote(s, coinK, est)
            if c <= cash + 1e-6 then break end
            est = math.floor((est - 0.5) * 10) / 10
        end
        return math.max(0, est)
    end

    -- -----------------------------------------------------------------------
    -- 下半操作区 A：交易大厅操作区（按 4 类切换对应按键）
    -- -----------------------------------------------------------------------
    -- A1. 游戏币
    refs.btnStepM5 = UITheme.Button {
        text = "-5万", width = 44, flexShrink = 0, height = 28, fontSize = 10.5, variant = "slate", paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); coinBuyQty = clampCoinQty(coinBuyQty - 5); refresh() end,
    }
    refs.btnStepM1 = UITheme.Button {
        text = "-1万", width = 42, flexShrink = 0, height = 28, fontSize = 10.5, variant = "slate", paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); coinBuyQty = clampCoinQty(coinBuyQty - 1); refresh() end,
    }
    refs.lblCoinQty = UI.Label {
        text = "数量 5万", flexGrow = 1, flexBasis = 0, fontSize = 11, fontWeight = "bold", color = UITheme.C.gold,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnStepP1 = UITheme.Button {
        text = "+1万", width = 42, flexShrink = 0, height = 28, fontSize = 10.5, variant = "slate", paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); coinBuyQty = clampCoinQty(coinBuyQty + 1); refresh() end,
    }
    refs.btnStepP5 = UITheme.Button {
        text = "+5万", width = 44, flexShrink = 0, height = 28, fontSize = 10.5, variant = "slate", paddingHorizontal = 2,
        onClick = function() Audio.Play("wb_click"); coinBuyQty = clampCoinQty(coinBuyQty + 5); refresh() end,
    }
    refs.btnHallCoinBuyQty = UITheme.Button {
        text = "买入5万", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11, variant = "danger", paddingHorizontal = 3,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local ok, res = Market.SpotBuy(s, curCoinKey, coinBuyQty)
            afterCoinTrade(ok, res, true)
        end,
    }
    refs.btnHallCoinHalf = UITheme.Button {
        text = "买半仓", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11, variant = "danger", paddingHorizontal = 3,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local wan = math.max(0.5, math.floor((calcMaxBuyWan(s, curCoinKey) * 0.5) * 10) / 10)
            local ok, res = Market.SpotBuy(s, curCoinKey, wan)
            afterCoinTrade(ok, res, true)
        end,
    }
    refs.btnHallCoinFull = UITheme.Button {
        text = "全款买", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 11, variant = "gold", paddingHorizontal = 3,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local wan = calcMaxBuyWan(s, curCoinKey)
            if wan < 0.5 then wan = 0.5 end
            local ok, res = Market.SpotBuy(s, curCoinKey, wan)
            afterCoinTrade(ok, res, true)
        end,
    }
    refs.btnHallGoOwned = UITheme.Button {
        text = "去持仓", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "cyan", paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            topTab = "owned"
            ownedSel = { kind = "coin", id = curCoinKey }
            coinOfflineOpen = false
            refresh()
        end,
    }
    refs.btnHallGoOffline = UITheme.Button {
        text = "线下出", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "slate", paddingHorizontal = 4,
        onClick = function()
            Audio.Play("wb_click")
            topTab = "owned"
            ownedSel = { kind = "coin", id = curCoinKey }
            coinOfflineOpen = true
            refresh()
        end,
    }
    refs.hallCoinFooter = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.hallCoinCtrl = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = {
            UI.Row {
                width = "100%", height = 28, gap = 4, alignItems = "center",
                children = { refs.btnStepM5, refs.btnStepM1, refs.lblCoinQty, refs.btnStepP1, refs.btnStepP5 },
            },
            UI.Row { width = "100%", height = 34, gap = 6, children = { refs.btnHallCoinBuyQty, refs.btnHallCoinHalf, refs.btnHallCoinFull } },
            UI.Row { width = "100%", height = 28, gap = 6, children = { refs.btnHallGoOwned, refs.btnHallGoOffline } },
            refs.hallCoinFooter,
        },
    }

    -- A2. 装备道具（严格按 1 件购买）
    refs.hallItemInfo = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnHallItemBuy1 = UITheme.Button {
        text = "购买1件", width = "84%", alignSelf = "center", height = 36, fontSize = 12, variant = "gold",
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local ok, res = ItemMarket.Buy(s, curItemId, 1)
            afterItemTrade(ok, res, true)
        end,
    }
    refs.hallItemFooter = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.hallItemCtrl = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = { refs.hallItemInfo, refs.btnHallItemBuy1, refs.hallItemFooter },
    }

    -- A3. 大宗材料（AuctionFlip 整合）
    refs.hallMatInfo = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnMatBuy1 = UITheme.Button {
        text = "买1份", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, variant = "danger", paddingHorizontal = 2,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local ok, cnt = AuctionFlip.Buy(s, curMatId, 1, GameEngine.rng)
            if ok then refs.curve:ShowTradeStamp(string.format("扫货×%d", cnt or 1), "gold") end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.btnMatBuy5 = UITheme.Button {
        text = "买5份", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, variant = "danger", paddingHorizontal = 2,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local ok, cnt = AuctionFlip.Buy(s, curMatId, 5, GameEngine.rng)
            if ok then refs.curve:ShowTradeStamp(string.format("扫货×%d", cnt or 5), "gold") end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.btnMatBuy10 = UITheme.Button {
        text = "买10份", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, variant = "gold", paddingHorizontal = 2,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local ok, cnt = AuctionFlip.Buy(s, curMatId, 10, GameEngine.rng)
            if ok then refs.curve:ShowTradeStamp(string.format("扫货×%d", cnt or 10), "gold") end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.btnMatInspect = UITheme.Button {
        text = "验盘 2精", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "cyan", paddingHorizontal = 3,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            AuctionFlip.InspectRumor(s, curMatId, GameEngine.rng)
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.btnMatGoOwned = UITheme.Button {
        text = "去持仓卖", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "slate", paddingHorizontal = 3,
        onClick = function()
            Audio.Play("wb_click")
            topTab = "owned"
            ownedSel = { kind = "mat", id = curMatId }
            refresh()
        end,
    }
    refs.hallMatFooter = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.hallMatCtrl = UI.Column {
        width = "100%", gap = 4, flexShrink = 0,
        children = {
            refs.hallMatInfo,
            UI.Row { width = "100%", height = 34, gap = 6, children = { refs.btnMatBuy1, refs.btnMatBuy5, refs.btnMatBuy10 } },
            UI.Row { width = "100%", height = 28, gap = 6, children = { refs.btnMatInspect, refs.btnMatGoOwned } },
            refs.hallMatFooter,
        },
    }

    -- A4. 抢注靓号（IdSniper 整合）
    refs.hallSniperInfo = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnSniperProbe = UITheme.Button {
        text = "查热度 2精", flexGrow = 1, flexBasis = 0, height = 34, fontSize = 10.5, variant = "cyan", paddingHorizontal = 3,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s or not curSniperUid then return end
            IdSniper.ProbeOffer(s, curSniperUid, GameEngine.rng)
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.btnSniperGo = UITheme.Button {
        text = "卡点抢注", flexGrow = 1.6, flexBasis = 0, height = 34, fontSize = 11.5, variant = "gold", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s or not curSniperUid then return end
            local ok, got = IdSniper.AttemptSnipe(s, curSniperUid, GameEngine.rng)
            if ok then
                refs.curve:ShowTradeStamp(got and "秒抢到手!" or "被脚本抢先", got and "gold" or "dn")
            end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.btnSniperGoOwned = UITheme.Button {
        text = "去持仓卖号", width = "66%", alignSelf = "center", height = 28, fontSize = 10.5, variant = "slate", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            Audio.Play("wb_click")
            topTab = "owned"
            local sn = s and IdSniper.Ensure(s)
            if sn and sn.holdings and sn.holdings[1] then
                ownedSel = { kind = "sniper", id = sn.holdings[1].uid }
            end
            refresh()
        end,
    }
    refs.hallSniperFooter = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.hallSniperCtrl = UI.Column {
        width = "100%", gap = 4, flexShrink = 0,
        children = {
            refs.hallSniperInfo,
            UI.Row { width = "100%", height = 34, gap = 6, children = { refs.btnSniperProbe, refs.btnSniperGo } },
            refs.btnSniperGoOwned,
            refs.hallSniperFooter,
        },
    }

    refs.hallBottomBox = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = { refs.hallCoinCtrl, refs.hallItemCtrl, refs.hallMatCtrl, refs.hallSniperCtrl },
    }

    -- -----------------------------------------------------------------------
    -- 下半操作区 B：我购买的统一出手区（按 4 种持仓品类自动切按钮）
    -- -----------------------------------------------------------------------
    -- B1. 游戏币
    refs.ownedCoinInfo = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnOwnedSellStep = UITheme.Button {
        text = "出5万", flexGrow = 1, flexBasis = 0, height = 32, fontSize = 10.5, variant = "green", paddingHorizontal = 2,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local bal = Market.GetWallet(s, ownedSel.id)
            local wan = (bal >= 5) and 5 or ((bal >= 1) and 1 or bal)
            local ok, res = Market.SpotSell(s, ownedSel.id, wan)
            afterCoinTrade(ok, res, false)
        end,
    }
    refs.btnOwnedSellHalf = UITheme.Button {
        text = "出半", flexGrow = 1, flexBasis = 0, height = 32, fontSize = 10.5, variant = "green", paddingHorizontal = 2,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local bal = Market.GetWallet(s, ownedSel.id)
            local wan = math.max(0.5, math.floor((bal * 0.5) * 10) / 10)
            local ok, res = Market.SpotSell(s, ownedSel.id, wan)
            afterCoinTrade(ok, res, false)
        end,
    }
    refs.btnOwnedSellAll = UITheme.Button {
        text = "全出", flexGrow = 1, flexBasis = 0, height = 32, fontSize = 10.5, variant = "cyan", paddingHorizontal = 2,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local bal = Market.GetWallet(s, ownedSel.id)
            local ok, res = Market.SpotSell(s, ownedSel.id, bal)
            afterCoinTrade(ok, res, false)
        end,
    }
    refs.btnOwnedPlat = UITheme.Button {
        text = "易金阁", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "cyan", paddingHorizontal = 2,
        onClick = function()
            if GameEngine.SellGold("plat", ownedSel.id) then refresh(); if callbacks.onAction then callbacks.onAction() end end
        end,
    }
    refs.btnOwnedAfter = UITheme.Button {
        text = "先货", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "gold", paddingHorizontal = 2,
        onClick = function()
            if GameEngine.SellGold("offline_after", ownedSel.id) then refresh(); if callbacks.onAction then callbacks.onAction() end end
        end,
    }
    refs.btnOwnedFirst = UITheme.Button {
        text = "先款", flexGrow = 1, flexBasis = 0, height = 28, fontSize = 10.5, variant = "magenta", paddingHorizontal = 2,
        onClick = function()
            if GameEngine.SellGold("offline_first", ownedSel.id) then refresh(); if callbacks.onAction then callbacks.onAction() end end
        end,
    }
    refs.ownedCoinFooter = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.ownedCoinCtrl = UI.Column {
        width = "100%", gap = 4, flexShrink = 0,
        children = {
            refs.ownedCoinInfo,
            UI.Row { width = "100%", height = 32, gap = 6, children = { refs.btnOwnedSellStep, refs.btnOwnedSellHalf, refs.btnOwnedSellAll } },
            UI.Row { width = "100%", height = 28, gap = 5, children = { refs.btnOwnedPlat, refs.btnOwnedAfter, refs.btnOwnedFirst } },
            refs.ownedCoinFooter,
        },
    }

    -- B2. 装备道具（严格逐件买卖）
    refs.ownedItemInfo = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnOwnedItemSell1 = UITheme.Button {
        text = "出手1件", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11.5, variant = "gold", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local ok, res = ItemMarket.Sell(s, ownedSel.id, 1)
            afterItemTrade(ok, res, false)
        end,
    }
    refs.btnOwnedItemBuy1 = UITheme.Button {
        text = "再买1件", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11.5, variant = "danger", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local ok, res = ItemMarket.Buy(s, ownedSel.id, 1)
            afterItemTrade(ok, res, true)
        end,
    }
    refs.ownedItemFooter = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.ownedItemCtrl = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = {
            refs.ownedItemInfo,
            UI.Row { width = "100%", height = 36, gap = 6, children = { refs.btnOwnedItemSell1, refs.btnOwnedItemBuy1 } },
            refs.ownedItemFooter,
        },
    }

    -- B3. 大宗材料出手（抛半 / 全抛 / 加5份）
    refs.ownedMatInfo = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnOwnedMatHalf = UITheme.Button {
        text = "抛半", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11, variant = "green", paddingHorizontal = 3,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local ok, prof = AuctionFlip.Sell(s, ownedSel.id, "half", GameEngine.rng)
            if ok then refs.curve:ShowTradeStamp(string.format("抛半 %s¥%d", prof >= 0 and "+" or "-", math.abs(prof or 0)), prof >= 0 and "up" or "dn") end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.btnOwnedMatAll = UITheme.Button {
        text = "全抛", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11, variant = "gold", paddingHorizontal = 3,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            local ok, prof = AuctionFlip.Sell(s, ownedSel.id, "all", GameEngine.rng)
            if ok then refs.curve:ShowTradeStamp(string.format("全抛 %s¥%d", prof >= 0 and "+" or "-", math.abs(prof or 0)), prof >= 0 and "up" or "dn") end
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.btnOwnedMatBuy5 = UITheme.Button {
        text = "加5份", flexGrow = 0.85, flexBasis = 0, height = 36, fontSize = 10.5, variant = "danger", paddingHorizontal = 3,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            AuctionFlip.Buy(s, ownedSel.id, 5, GameEngine.rng)
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.ownedMatFooter = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.ownedMatCtrl = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = {
            refs.ownedMatInfo,
            UI.Row { width = "100%", height = 36, gap = 6, children = { refs.btnOwnedMatHalf, refs.btnOwnedMatAll, refs.btnOwnedMatBuy5 } },
            refs.ownedMatFooter,
        },
    }

    -- B4. 已抢靓号操作（镀金 / 卖号）
    refs.ownedSniperInfo = UI.Label {
        text = "", fontSize = 10.5, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.btnOwnedSniperPolish = UITheme.Button {
        text = "镀金 ¥10", flexGrow = 1, flexBasis = 0, height = 36, fontSize = 11, variant = "cyan", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            IdSniper.PolishAccount(s, ownedSel.id)
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.btnOwnedSniperSell = UITheme.Button {
        text = "卖号", flexGrow = 1.3, flexBasis = 0, height = 36, fontSize = 11.5, variant = "gold", paddingHorizontal = 4,
        onClick = function()
            local s = getStateFn and getStateFn()
            if not s then return end
            IdSniper.SellHolding(s, ownedSel.id, GameEngine.rng)
            refresh()
            if callbacks.onAction then callbacks.onAction() end
        end,
    }
    refs.ownedSniperFooter = UI.Label {
        text = "", fontSize = 10, color = UITheme.C.textSub, width = "100%", height = 16,
        textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.ownedSniperCtrl = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = {
            refs.ownedSniperInfo,
            UI.Row { width = "100%", height = 36, gap = 6, children = { refs.btnOwnedSniperPolish, refs.btnOwnedSniperSell } },
            refs.ownedSniperFooter,
        },
    }

    refs.ownedBottomBox = UI.Column {
        width = "100%", gap = 5, flexShrink = 0,
        children = { refs.ownedCoinCtrl, refs.ownedItemCtrl, refs.ownedMatCtrl, refs.ownedSniperCtrl },
    }

    local view = UI.Column {
        width = "100%", flexGrow = 1, flexBasis = 0, minHeight = 0, gap = 5,
        children = {
            UI.Row { width = "100%", height = 32, gap = 6, flexShrink = 0, children = { refs.btnTabHall, refs.btnTabOwned } },
            refs.hallTopBox,
            refs.ownedTopBox,
            refs.ownedEmptyBox,
            refs.curve,
            refs.hallBottomBox,
            refs.ownedBottomBox,
        },
    }

    -- -----------------------------------------------------------------------
    -- 统一 4 类持仓聚合与曲线填充
    -- -----------------------------------------------------------------------
    local function buildOwnedAssets(s)
        local list = {}
        -- 1. 游戏币
        for _, ck in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
            local bal = Market.GetWallet(s, ck)
            if bal >= 0.05 then
                local net = Market.GetSpotSellQuote(s, ck, bal)
                local bought = Market.GetBoughtWan(s, ck)
                local avg = Market.GetAvgCost(s, ck)
                local _, unitNet = Market.GetSpotSellQuote(s, ck, bal)
                local pnl = (bought > 0.05 and avg > 0) and ((unitNet - avg) * bal) or 0
                local chg = Market.GetLiveChangePct(s, ck)
                list[#list + 1] = {
                    kind = "coin", id = ck,
                    icon = W.COIN_ICONS[ck] or W.COIN_ICONS.gold,
                    glowCol = W.COIN_GLOW[ck] or W.COL_GOLD,
                    trendDir = (chg > 0.05) and 1 or ((chg < -0.05) and -1 or 0),
                    pipCount = (bal >= 50) and 3 or ((bal >= 10) and 2 or 1),
                    val = net, pnl = pnl, hasCost = (bought > 0.05 and avg > 0),
                }
            end
        end
        -- 2. 24 档装备道具
        for _, h in ipairs(ItemMarket.GetHeldList(s)) do
            local cfg = ItemMarket.GetMeta(h.id)
            local chg = ItemMarket.GetChangePct(s, h.id)
            list[#list + 1] = {
                kind = "item", id = h.id,
                icon = cfg.icon,
                glowCol = W.RARITY_GLOW[cfg.rarity or "gold"] or W.COL_GOLD,
                trendDir = (chg > 0.05) and 1 or ((chg < -0.05) and -1 or 0),
                pipCount = math.min(3, h.qty or 1),
                val = h.redeemCash or 0, pnl = h.pnl or 0, hasCost = true,
            }
        end
        -- 3. 大宗材料（AuctionFlip）
        local au = AuctionFlip.Ensure(s)
        local taxRate = Skills.AuctionTaxRate(s)
        for _, cfg in ipairs(AuctionFlip.CATALOG) do
            local qty, avg = AuctionFlip.GetHolding(s, cfg.id)
            if qty > 0 then
                local stItem = au.items[cfg.id]
                local px = (stItem and stItem.price) or cfg.basePrice
                local prevP = (stItem and stItem.prevPrice) or px
                local netEst = math.max(1, math.floor(px * qty * (1 - taxRate) + 0.5))
                local pnl = netEst - math.floor(avg * qty + 0.5)
                list[#list + 1] = {
                    kind = "mat", id = cfg.id,
                    icon = cfg.icon,
                    glowCol = matGameGlow(cfg.gameKey),
                    trendDir = (px > prevP) and 1 or ((px < prevP) and -1 or 0),
                    pipCount = (qty >= 10) and 3 or ((qty >= 3) and 2 or 1),
                    val = netEst, pnl = pnl, hasCost = (avg > 0),
                }
            end
        end
        -- 4. 已抢靓号（IdSniper）
        local sn = IdSniper.Ensure(s)
        for _, h in ipairs(sn and sn.holdings or {}) do
            local netBase = IdSniper.CalcSellBreakdown(s, h)
            local pnl = netBase - (h.cost or 0)
            list[#list + 1] = {
                kind = "sniper", id = h.uid,
                icon = h.icon or W.SNIPER_ICON,
                glowCol = sniperCatGlow(h.cat),
                trendDir = (pnl > 0) and 1 or ((pnl < 0) and -1 or 0),
                pipCount = h.polished and 2 or 1,
                val = netBase, pnl = pnl, hasCost = true,
            }
        end
        return list
    end

    local function applyCoinCurve(s, coinK)
        local meta = Market.GetMeta(coinK)
        local price = Market.GetPrice(s, coinK)
        local sr = Market.GetLiveSeries(s, coinK)
        local chgPct = Market.GetLiveChangePct(s, coinK)
        local news = Market.GetLiveNews(s)
        local bal = Market.GetWallet(s, coinK)
        local bought = Market.GetBoughtWan(s, coinK)
        local avg = Market.GetAvgCost(s, coinK)
        refs.curve:SetData({
            category = "coin", activeId = coinK,
            icon = W.COIN_ICONS[coinK] or W.COIN_ICONS.gold,
            glowCol = W.COIN_GLOW[coinK] or W.COL_GOLD,
            title = meta.name,
            tag = string.format("1元≈%.2f万", 1.0 / math.max(0.10, price)),
            price = price, unitLabel = "/万", chgPct = chgPct,
            high = (sr and sr.high) or price, low = (sr and sr.low) or price,
            avgCost = avg, showCost = (bought > 0.05 and avg > 0 and bal >= 0.05),
            heldTxt = string.format("持%.1f万", bal),
            points = (sr and sr.points) or {},
            news = news and {
                text = news.text, targetId = news.curKey, dir = news.dir,
                prefix = news.curKey and Market.GetMeta(news.curKey).short or "",
            } or nil,
        })
    end

    local function applyItemCurve(s, itemId)
        local cfg = ItemMarket.GetMeta(itemId)
        local px = ItemMarket.GetPrice(s, cfg.id)
        local sr = ItemMarket.GetSeries(s, cfg.id)
        local chgPct = ItemMarket.GetChangePct(s, cfg.id)
        local news = ItemMarket.GetNews(s)
        local qty, avg = ItemMarket.GetHolding(s, cfg.id)
        refs.curve:SetData({
            category = "item", activeId = cfg.id,
            icon = cfg.icon, glowCol = W.RARITY_GLOW[cfg.rarity or "gold"] or W.COL_GOLD,
            title = cfg.name, tag = cfg.tag,
            price = px, unitLabel = "/件", chgPct = chgPct,
            high = (sr and sr.high) or px, low = (sr and sr.low) or px,
            avgCost = avg, showCost = (qty > 0 and avg > 0),
            heldTxt = string.format("已持 %d 件", qty),
            points = (sr and sr.points) or {},
            news = news and {
                text = news.text, targetId = news.itemId, dir = news.dir,
                prefix = news.itemId and ItemMarket.GetMeta(news.itemId).short or "",
            } or nil,
        })
    end

    local function applyMatCurve(s, matId)
        local au = AuctionFlip.Ensure(s)
        local cfg = AuctionFlip.CATALOG[1]
        for _, it in ipairs(AuctionFlip.CATALOG) do
            if it.id == matId then cfg = it; break end
        end
        local stItem = au.items[cfg.id]
        local px = (stItem and stItem.price) or cfg.basePrice
        local prevP = (stItem and stItem.prevPrice) or px
        local pts = {}
        for _, v in ipairs((stItem and stItem.history) or { px, px }) do pts[#pts + 1] = v end
        while #pts < 4 do table.insert(pts, 1, pts[1] or px) end
        local hi, lo = pts[1], pts[1]
        for _, v in ipairs(pts) do
            if v > hi then hi = v end
            if v < lo then lo = v end
        end
        local chgPct = (prevP > 0) and ((px - prevP) / prevP * 100) or 0
        local qty, avg = AuctionFlip.GetHolding(s, cfg.id)
        local rum = au.rumors and au.rumors[cfg.id]
        local tagTxt = cfg.gameShort
        local rumDir = "flat"
        local rumText = cfg.desc or "版本更新前吸筹，更新日逢高抛售"
        if rum then
            rumText = rum.text or rumText
            if rum.verified and not rum.verifyFailed then
                local realUp = (rum.isTrue and rum.dir == "up") or ((not rum.isTrue) and rum.dir == "down")
                tagTxt = (rum.verifiedBy == "tieba") and "贴吧实锤" or (realUp and "看穿·真涨" or "看穿·诱盘")
                rumDir = realUp and "up" or "down"
            elseif rum.verified then
                tagTxt = "未看穿"
            else
                tagTxt = "有风声待验"
                rumDir = rum.dir or "flat"
            end
        end
        refs.curve:SetData({
            category = "mat", activeId = cfg.id,
            icon = cfg.icon, glowCol = matGameGlow(cfg.gameKey),
            title = cfg.name, tag = tagTxt,
            price = px, unitLabel = "/份", chgPct = chgPct,
            high = hi, low = lo, avgCost = avg, showCost = (qty > 0 and avg > 0),
            heldTxt = string.format("持 %d 份", qty),
            points = pts,
            news = { text = rumText, targetId = cfg.id, dir = rumDir },
        })
    end

    local function applySniperOfferCurve(s, uid)
        local sn = IdSniper.Ensure(s)
        local offers = sn and sn.offers or {}
        local o = offers[1]
        for _, item in ipairs(offers) do
            if item.uid == uid then o = item; break end
        end
        if not o then return end
        local winProb = IdSniper.CalcOfferWinRate(s, o)
        local pts = {}
        if o.probed and not o.probeFailed then
            local mults = SNIPER_HYPE_MULTS[o.hype] or SNIPER_HYPE_MULTS.warm
            for i, m in ipairs(mults) do
                pts[i] = math.max(10, math.floor(o.cost * m + 0.5))
            end
        else
            pts = {
                o.cost,
                math.floor(o.cost * 1.14 + 0.5),
                math.floor(o.cost * 1.32 + 0.5),
                math.max(o.cost + 8, o.estVal or math.floor(o.cost * 1.6)),
                math.floor((o.estVal or o.cost) * 0.92 + 0.5),
                math.floor((o.estVal or o.cost) * 0.84 + 0.5),
            }
        end
        local chgEst = (o.cost > 0) and (((pts[#pts] - o.cost) / o.cost) * 100) or 0
        local pCol = (winProb >= 0.70 and W.COL_GOLD) or (winProb >= 0.55 and W.COL_DN or W.COL_UP)
        local newsDir = (o.probed and not o.probeFailed) and ((o.hype == "hot" and "up") or (o.hype == "cold" and "down") or "flat") or "flat"
        refs.curve:SetData({
            category = "sniper", activeId = o.uid,
            icon = o.icon, glowCol = sniperCatGlow(o.cat),
            title = o.title, tag = o.catLabel,
            price = o.cost, unitLabel = "/抢", chgPct = chgEst,
            pillText = string.format("胜率%d%%", math.floor(winProb * 100 + 0.5)),
            pillCol = pCol,
            rightTopTxt = "估" .. fmtShort(o.estVal or o.cost, true),
            heldTxt = o.sniped and "今日已处理" or "待卡点抢注",
            points = pts,
            news = {
                text = (o.probed and o.probeNote) or (o.surfaceHint or "开服热度待侦察"),
                targetId = o.uid, dir = newsDir,
            },
        })
    end

    local function applySniperOwnedCurve(s, h)
        local cost = math.max(10, h.cost or 25)
        local curV = math.max(10, h.curVal or cost)
        local pts = { cost }
        local days = math.max(1, h.ageDays or 1)
        if days <= 1 then
            pts = { cost, math.floor((cost + curV) * 0.5), curV }
        else
            for d = 2, days do
                local t = (d - 1) / days
                pts[#pts + 1] = math.floor(cost + (curV - cost) * t + 0.5)
            end
            pts[#pts + 1] = curV
        end
        local netBase = IdSniper.CalcSellBreakdown(s, h)
        local chgPct = ((curV - cost) / cost) * 100
        refs.curve:SetData({
            category = "sniper", activeId = h.uid,
            icon = h.icon or W.SNIPER_ICON, glowCol = sniperCatGlow(h.cat),
            title = h.title, tag = h.catLabel or "开服靓号",
            price = netBase, unitLabel = "/实收", chgPct = chgPct,
            rightTopTxt = string.format("第%d天 · 成本¥%d", days, math.floor(cost)),
            avgCost = cost, showCost = true,
            heldTxt = h.polished and "已镀金" or "可镀金+值",
            points = pts,
            news = {
                text = h.hypeLabel or "热度酝酿中（第2~3天黄金窗口）",
                targetId = h.uid,
                dir = (chgPct > 5 and "up") or ((chgPct < -5 and "down") or "flat"),
            },
        })
    end

    -- -----------------------------------------------------------------------
    -- 全量属性刷新（0 控件重建）
    -- -----------------------------------------------------------------------
    refresh = function()
        local s = getStateFn and getStateFn()
        if not s then return end
        Market.SyncGold(s)

        local ownedList = buildOwnedAssets(s)
        local isHall = (topTab == "hall")
        refs.btnTabHall:SetVariant(isHall and "gold" or "slate")
        refs.btnTabOwned:SetVariant((not isHall) and "gold" or "slate")
        refs.btnTabOwned:SetLabel(#ownedList > 0 and string.format("我的资产(%d)", #ownedList) or "我的资产")

        setVis(refs.hallTopBox, isHall)
        setVis(refs.hallBottomBox, isHall)

        if isHall then
            setVis(refs.ownedTopBox, false)
            setVis(refs.ownedEmptyBox, false)
            setVis(refs.ownedBottomBox, false)
            setVis(refs.curve, true)

            local nextTime = (Market.GetNextSessionText and Market.GetNextSessionText(s)) or "下次调价 20:00"
            refs.hallBanner:SetMeta("现金 " .. UITheme.FormatCash(s.cash or 0), nextTime)

            local isCoin   = (hallSub == "coin")
            local isItem   = (hallSub == "item")
            local isMat    = (hallSub == "mat")
            local isSniper = (hallSub == "sniper")

            refs.btnSubCoin:SetVariant(isCoin and "gold" or "slate")
            refs.btnSubItem:SetVariant(isItem and "gold" or "slate")
            refs.btnSubMat:SetVariant(isMat and "gold" or "slate")
            refs.btnSubSniper:SetVariant(isSniper and "gold" or "slate")

            setVis(refs.hallCoinGrid, isCoin);     setVis(refs.hallCoinCtrl, isCoin)
            setVis(refs.hallItemGrid, isItem);     setVis(refs.itemTierBar, isItem); setVis(refs.hallItemCtrl, isItem)
            setVis(refs.hallMatGrid, isMat);       setVis(refs.hallMatCtrl, isMat)
            setVis(refs.hallSniperGrid, isSniper); setVis(refs.hallSniperCtrl, isSniper)

            if isCoin then
                for _, t in ipairs(refs.coinTiles) do
                    local bal = Market.GetWallet(s, t.key)
                    local tc = Market.GetLiveChangePct(s, t.key)
                    t.tile._art:SetData({
                        icon = W.COIN_ICONS[t.key] or W.COIN_ICONS.gold,
                        glowCol = W.COIN_GLOW[t.key] or W.COL_GOLD,
                        selected = (t.key == curCoinKey),
                        trendDir = (tc > 0.05) and 1 or ((tc < -0.05) and -1 or 0),
                        pipCount = (bal >= 50) and 3 or ((bal >= 10) and 2 or ((bal >= 0.05) and 1 or 0)),
                    })
                end
                applyCoinCurve(s, curCoinKey)

                local bal = Market.GetWallet(s, curCoinKey)
                local stats = Market.GetLiveStats(s)
                local cash = s.cash or 0
                local qCost = Market.GetSpotBuyQuote(s, curCoinKey, coinBuyQty)
                refs.lblCoinQty:SetText(string.format("数量 %d万 (%s)", coinBuyQty, fmtShort(qCost, false)))

                local remQuota = stats.buyRemWan or 0
                local minCost = Market.GetSpotBuyQuote(s, curCoinKey, 0.5)
                local canBuyMin = (cash + 1e-6 >= minCost) and (remQuota >= 0.5)
                local canBuyQty = (cash + 1e-6 >= qCost) and (remQuota >= coinBuyQty)
                refs.btnHallCoinBuyQty:SetLabel(string.format("买入%d万", coinBuyQty))
                refs.btnHallCoinBuyQty:SetBtnDisabled(not canBuyQty)
                refs.btnHallCoinHalf:SetBtnDisabled(not canBuyMin)
                refs.btnHallCoinFull:SetBtnDisabled(not canBuyMin)
                refs.btnHallGoOwned:SetBtnDisabled(bal < 0.05)
                refs.btnHallGoOffline:SetBtnDisabled(bal < 0.05)

                local spreadPct = string.format("%.1f%%", (stats.spreadRate or 0.03) * 100)
                refs.hallCoinFooter:SetText(string.format("额度 %.0f/%.0f万 · 点差%s · 08/20调价",
                    stats.boughtTodayWan or 0, stats.buyCapWan or 150, spreadPct))
            elseif isItem then
                local totalItemPages = math.max(1, math.ceil(#ItemMarket.ITEMS / 8))
                itemPage = math.max(1, math.min(totalItemPages, itemPage))
                for pIdx, tb in ipairs(refs.itemTierBtns) do
                    tb:SetVariant((pIdx == itemPage) and "gold" or "slate")
                end
                local startIdx = (itemPage - 1) * 8 + 1
                itemSlotIds = {}
                for slotIdx = 1, 8 do
                    local tile = refs.itemTiles[slotIdx]
                    local cfg = ItemMarket.ITEMS[startIdx + slotIdx - 1]
                    if cfg then
                        itemSlotIds[slotIdx] = cfg.id
                        local qty = ItemMarket.GetHolding(s, cfg.id)
                        local tc = ItemMarket.GetChangePct(s, cfg.id)
                        tile._art:SetData({
                            icon = cfg.icon,
                            glowCol = W.RARITY_GLOW[cfg.rarity or "gold"] or W.COL_GOLD,
                            selected = (cfg.id == curItemId),
                            trendDir = (tc > 0.05) and 1 or ((tc < -0.05) and -1 or 0),
                            pipCount = math.min(3, qty or 0),
                        })
                    else
                        tile._art:SetData({ empty = true })
                    end
                end
                applyItemCurve(s, curItemId)

                local cfg = ItemMarket.GetMeta(curItemId)
                local qty, avg = ItemMarket.GetHolding(s, cfg.id)
                local stats = ItemMarket.GetStats(s)
                local cash = s.cash or 0
                local c1 = ItemMarket.GetBuyQuote(s, cfg.id, 1)
                local _, s1 = ItemMarket.GetSellQuote(s, cfg.id, 1)
                local avgTxt = (qty > 0 and avg > 0) and ("均" .. fmtShort(avg, true) .. " · ") or ""
                refs.hallItemInfo:SetText(string.format("%s · 实兑%s · %s单件购买",
                    cfg.name, fmtShort(s1, true), avgTxt))

                local canBuy1 = (stats.bagRem or 0) >= 1 and (stats.buyRemQty or 0) >= 1 and (cash + 1e-6 >= c1)
                refs.btnHallItemBuy1:SetLabel(string.format("购买1件 %s", fmtShort(c1, true)))
                refs.btnHallItemBuy1:SetBtnDisabled(not canBuy1)

                local spreadPct = string.format("%.1f%%", (stats.spreadRate or 0.04) * 100)
                refs.hallItemFooter:SetText(string.format("仓库 %d/%d件 · 限购%d/%d · 佣金%s · 08/20调价",
                    stats.bagUsed or 0, stats.bagCap or 12,
                    stats.boughtTodayQty or 0, stats.buyCapQty or 20, spreadPct))
            elseif isMat then
                local au = AuctionFlip.Ensure(s)
                matSlotIds = {}
                for idx = 1, 6 do
                    local cfg = AuctionFlip.CATALOG[idx]
                    local tile = refs.matTiles[idx]
                    if cfg then
                        matSlotIds[idx] = cfg.id
                        local stItem = au.items[cfg.id]
                        local px = (stItem and stItem.price) or cfg.basePrice
                        local prevP = (stItem and stItem.prevPrice) or px
                        local qty = AuctionFlip.GetHolding(s, cfg.id)
                        local rum = au.rumors and au.rumors[cfg.id]
                        local bCol = rum and ((rum.verified and not rum.verifyFailed) and W.COL_CYAN or W.COL_GOLD) or nil
                        tile._art:SetData({
                            icon = cfg.icon,
                            glowCol = matGameGlow(cfg.gameKey),
                            selected = (cfg.id == curMatId),
                            trendDir = (px > prevP) and 1 or ((px < prevP) and -1 or 0),
                            pipCount = (qty >= 10) and 3 or ((qty >= 3) and 2 or ((qty >= 1) and 1 or 0)),
                            badgeDotCol = bCol,
                        })
                    else
                        tile._art:SetData({ empty = true })
                    end
                end
                applyMatCurve(s, curMatId)

                local selCfg = AuctionFlip.CATALOG[1]
                for _, it in ipairs(AuctionFlip.CATALOG) do
                    if it.id == curMatId then selCfg = it; break end
                end
                local stSel = au.items[selCfg.id]
                local px = (stSel and stSel.price) or selCfg.basePrice
                local qty, avg = AuctionFlip.GetHolding(s, selCfg.id)
                local rum = au.rumors and au.rumors[selCfg.id]
                local usedCap, maxCap = AuctionFlip.GetCapacity(s)
                local cash = s.cash or 0
                local room = maxCap - usedCap
                local avgTxt = (qty > 0 and avg > 0) and string.format(" · 均¥%.0f", avg) or ""
                refs.hallMatInfo:SetText(string.format("%s · 持%d份%s", selCfg.name, qty, avgTxt))

                refs.btnMatBuy1:SetLabel("买1份 ¥" .. math.floor(px))
                refs.btnMatBuy1:SetBtnDisabled(room < 1 or cash < px)
                refs.btnMatBuy5:SetLabel("买5份 ¥" .. math.floor(px * 5))
                refs.btnMatBuy5:SetBtnDisabled(room < 1 or cash < px)
                refs.btnMatBuy10:SetLabel("买10份")
                refs.btnMatBuy10:SetBtnDisabled(room < 1 or cash < px)
                refs.btnMatInspect:SetBtnDisabled((not rum) or rum.verified or (((s.p1.st and s.p1.st.en) or 0) < 2))
                refs.btnMatGoOwned:SetBtnDisabled(qty <= 0)

                local taxPct = math.floor((Skills.AuctionTaxRate(s) or 0.06) * 100 + 0.5)
                refs.hallMatFooter:SetText(string.format("材料仓 %d/%d · 下次版本第%d天 · 税%d%%",
                    usedCap, maxCap, au.nextPatchDay or 3, taxPct))
            else
                -- 抢注靓号（IdSniper 整合）
                local sn = IdSniper.Ensure(s)
                local offers = sn and sn.offers or {}
                local activeOffer = nil
                for _, o in ipairs(offers) do
                    if o.uid == curSniperUid then activeOffer = o; break end
                end
                if not activeOffer then
                    activeOffer = offers[1]
                    curSniperUid = activeOffer and activeOffer.uid or nil
                end

                sniperSlotUids = {}
                for idx = 1, 6 do
                    local tile = refs.sniperTiles[idx]
                    local o = offers[idx]
                    if o then
                        sniperSlotUids[idx] = o.uid
                        local bCol = o.probed and (
                            (not o.probeFailed)
                            and ((o.hype == "hot" and W.COL_GOLD) or (o.hype == "warm" and W.COL_DN) or W.COL_UP)
                            or W.COL_FLAT
                        ) or nil
                        tile._art:SetData({
                            icon = o.icon,
                            glowCol = sniperCatGlow(o.cat),
                            selected = (o.uid == curSniperUid),
                            trendDir = (o.probed and not o.probeFailed) and ((o.hype == "hot" and 1) or (o.hype == "cold" and -1) or 0) or 0,
                            pipCount = o.sniped and 1 or 0,
                            dimmed = (o.sniped == true),
                            badgeDotCol = bCol,
                        })
                    else
                        tile._art:SetData({ empty = true })
                    end
                end
                if curSniperUid then
                    applySniperOfferCurve(s, curSniperUid)
                end

                local heldN = #(sn and sn.holdings or {})
                local enNow = (s.p1.st and s.p1.st.en) or 0
                if activeOffer then
                    local winProb, rateNote = IdSniper.CalcOfferWinRate(s, activeOffer)
                    refs.hallSniperInfo:SetText(string.format("胜率%d%% (%s)", math.floor(winProb * 100 + 0.5), rateNote))
                    refs.btnSniperProbe:SetBtnDisabled(activeOffer.probed or enNow < 2)
                    refs.btnSniperGo:SetLabel(activeOffer.sniped and "已处理" or string.format("卡点抢 ¥%d", activeOffer.cost))
                    refs.btnSniperGo:SetBtnDisabled(activeOffer.sniped or heldN >= IdSniper.MAX_HOLDINGS or (s.cash or 0) < activeOffer.cost or enNow < 4)
                else
                    refs.hallSniperInfo:SetText("今日开服抢注席位刷新中")
                    refs.btnSniperProbe:SetBtnDisabled(true)
                    refs.btnSniperGo:SetBtnDisabled(true)
                end
                refs.btnSniperGoOwned:SetBtnDisabled(heldN <= 0)
                refs.hallSniperFooter:SetText(string.format("号库 %d/%d · 抢注耗4精 · 囤2~3天更肥",
                    heldN, IdSniper.MAX_HOLDINGS))
            end
        else
            -- 我购买的：金库头 + 4×2 统一持仓网格 + 翻页条 + 4 类对应按键
            local totalVal, totalPnl, hasPnl = 0, 0, false
            for _, it in ipairs(ownedList) do
                totalVal = totalVal + (it.val or 0)
                if it.hasCost then
                    totalPnl = totalPnl + (it.pnl or 0)
                    hasPnl = true
                end
            end
            local pnlTxt, pnlCol = "--", W.COL_FLAT
            if hasPnl then
                local sgn = totalPnl >= 0 and "+" or "-"
                pnlTxt = sgn .. fmtShort(math.abs(totalPnl), math.abs(totalPnl) >= 10)
                pnlCol = (totalPnl >= 0.05) and W.COL_UP or ((totalPnl <= -0.05) and W.COL_DN or W.COL_FLAT)
            end
            refs.ownedHeader:SetCols({
                { k = "持仓估值", v = fmtFull(totalVal, totalVal >= 10), c = W.COL_GOLD },
                { k = "浮动盈亏", v = pnlTxt, c = pnlCol },
                { k = "可用现金", v = UITheme.FormatCash(s.cash or 0), c = W.COL_GOLD },
            })

            local hasAny = (#ownedList > 0)
            setVis(refs.ownedTopBox, true)
            setVis(refs.ownedGridBox, hasAny)
            setVis(refs.ownedPagerBar, hasAny)
            setVis(refs.ownedEmptyBox, not hasAny)
            setVis(refs.curve, hasAny)
            setVis(refs.ownedBottomBox, hasAny)

            if not hasAny then
                return
            end

            local totalOwnedPages = math.max(1, math.ceil(#ownedList / 8))
            local foundIdx = nil
            for idx, it in ipairs(ownedList) do
                if it.kind == ownedSel.kind and it.id == ownedSel.id then
                    foundIdx = idx
                    break
                end
            end
            if not foundIdx then
                ownedSel = { kind = ownedList[1].kind, id = ownedList[1].id }
                ownedPage = 1
            elseif ownedPage > totalOwnedPages then
                ownedPage = totalOwnedPages
            end

            refs.lblOwnedPage:SetText(string.format("第 %d / %d 页 (%d项)", ownedPage, totalOwnedPages, #ownedList))
            refs.btnOwnedPrev:SetBtnDisabled(ownedPage <= 1)
            refs.btnOwnedNext:SetBtnDisabled(ownedPage >= totalOwnedPages)

            ownedSlotEntries = {}
            local startO = (ownedPage - 1) * 8 + 1
            for idx = 1, 8 do
                local tile = refs.ownedTiles[idx]
                local item = ownedList[startO + idx - 1]
                if item then
                    ownedSlotEntries[idx] = { kind = item.kind, id = item.id }
                    tile._art:SetData({
                        icon = item.icon,
                        glowCol = item.glowCol,
                        selected = (item.kind == ownedSel.kind and item.id == ownedSel.id),
                        trendDir = item.trendDir,
                        pipCount = item.pipCount,
                    })
                else
                    tile._art:SetData({ empty = true })
                end
            end

            local sk = ownedSel.kind
            setVis(refs.ownedCoinCtrl,   sk == "coin")
            setVis(refs.ownedItemCtrl,   sk == "item")
            setVis(refs.ownedMatCtrl,    sk == "mat")
            setVis(refs.ownedSniperCtrl, sk == "sniper")

            if sk == "coin" then
                local ck = ownedSel.id
                applyCoinCurve(s, ck)
                local bal = Market.GetWallet(s, ck)
                local price = Market.GetPrice(s, ck)
                local bought = Market.GetBoughtWan(s, ck)
                local avg = Market.GetAvgCost(s, ck)
                local stats = Market.GetLiveStats(s)
                local stepWan = (bal >= 5) and 5 or ((bal >= 1) and 1 or math.max(0.5, bal))
                local stepCash = Market.GetSpotSellQuote(s, ck, stepWan)
                local halfWan = math.max(0.5, math.floor((bal * 0.5) * 10) / 10)
                local halfCash = Market.GetSpotSellQuote(s, ck, halfWan)
                local allCash = Market.GetSpotSellQuote(s, ck, bal)

                local costStr = (bought > 0.05 and avg > 0) and string.format("成本¥%.2f", avg) or "手打自产"
                refs.ownedCoinInfo:SetText(string.format("持%.1f万 · %s · 现兑%s", bal, costStr, fmtFull(allCash, false)))

                local stepStr = (stepWan >= 1) and string.format("出%.0f万 %s", stepWan, fmtShort(stepCash, false))
                    or string.format("出半万 %s", fmtShort(stepCash, false))
                refs.btnOwnedSellStep:SetLabel(stepStr)
                refs.btnOwnedSellHalf:SetLabel("出半 " .. fmtShort(halfCash, false))
                refs.btnOwnedSellAll:SetLabel("全出 " .. fmtShort(allCash, false))

                local farmedBal = Market.GetFarmedWan(s, ck)
                local boughtBal = math.max(0, bal - farmedBal)
                local boughtRate = 1.0 - Market.GetSpotSpread(s) * 0.6
                local rate, scam, firstOk = Market.AbiaoStats(s)
                local platVal = bal * price * (Skills.PlatNetRate(s) or 0.92)
                local afterVal = (farmedBal * rate + boughtBal * boughtRate) * price
                local firstVal = (farmedBal * 1.05 + boughtBal * boughtRate) * price
                refs.btnOwnedPlat:SetLabel("易金阁 " .. fmtShort(platVal, false))
                refs.btnOwnedAfter:SetLabel("先货 " .. fmtShort(afterVal, false))
                refs.btnOwnedFirst:SetLabel(firstOk and ("先款 " .. fmtShort(firstVal, false)) or "需名30")
                refs.btnOwnedPlat:SetBtnDisabled((s.p1 and (s.p1.phoneLostDays or 0) > 0))
                refs.btnOwnedFirst:SetBtnDisabled(not firstOk)

                local spreadPct = string.format("%.1f%%", (stats.spreadRate or 0.03) * 100)
                refs.ownedCoinFooter:SetText(string.format("手打阿彪+%.0f%%(险%.1f%%) · 点差%s",
                    (rate - 1) * 100, scam * 100, spreadPct))
            elseif sk == "item" then
                local itemId = ownedSel.id
                applyItemCurve(s, itemId)
                local cfg = ItemMarket.GetMeta(itemId)
                local qty, avg = ItemMarket.GetHolding(s, itemId)
                local s1, unitSell = ItemMarket.GetSellQuote(s, itemId, 1)
                local c1 = ItemMarket.GetBuyQuote(s, itemId, 1)
                local stats = ItemMarket.GetStats(s)
                local totalAll = ItemMarket.GetSellQuote(s, itemId, qty)
                local pnlOne = (avg > 0) and (unitSell - avg) or 0
                local pSign = pnlOne >= 0 and "+" or "-"
                refs.ownedItemInfo:SetText(string.format("%s×%d · 均%s · 单件%s%s",
                    cfg.short, qty, fmtShort(avg, true), pSign, fmtShort(math.abs(pnlOne), true)))

                refs.btnOwnedItemSell1:SetLabel("出手1件 " .. fmtShort(s1, true))
                refs.btnOwnedItemSell1:SetBtnDisabled(qty < 1)
                local canBuy1 = (stats.bagRem or 0) >= 1 and (stats.buyRemQty or 0) >= 1 and ((s.cash or 0) + 1e-6 >= c1)
                refs.btnOwnedItemBuy1:SetLabel("再买1件 " .. fmtShort(c1, true))
                refs.btnOwnedItemBuy1:SetBtnDisabled(not canBuy1)

                refs.ownedItemFooter:SetText(string.format("全部实兑 %s · 逐件买卖 · 08/20调价",
                    fmtFull(totalAll, true)))
            elseif sk == "mat" then
                local matId = ownedSel.id
                applyMatCurve(s, matId)
                local au = AuctionFlip.Ensure(s)
                local cfg = AuctionFlip.CATALOG[1]
                for _, it in ipairs(AuctionFlip.CATALOG) do
                    if it.id == matId then cfg = it; break end
                end
                local stItem = au.items[cfg.id]
                local px = (stItem and stItem.price) or cfg.basePrice
                local qty, avg = AuctionFlip.GetHolding(s, cfg.id)
                local taxRate = Skills.AuctionTaxRate(s) or 0.06
                local halfQ = math.max(1, math.floor(qty * 0.5 + 0.5))
                local halfCash = math.max(1, math.floor(px * halfQ * (1 - taxRate) + 0.5))
                local allCash = math.max(1, math.floor(px * qty * (1 - taxRate) + 0.5))
                local estPnl = allCash - math.floor(avg * qty + 0.5)
                local usedCap, maxCap = AuctionFlip.GetCapacity(s)

                refs.ownedMatInfo:SetText(string.format("%s×%d · 均¥%.0f · 估盈%s¥%d",
                    cfg.short, qty, avg, estPnl >= 0 and "+" or "-", math.abs(estPnl)))
                refs.btnOwnedMatHalf:SetLabel("抛半 " .. fmtShort(halfCash, true))
                refs.btnOwnedMatAll:SetLabel("全抛 " .. fmtShort(allCash, true))
                refs.btnOwnedMatBuy5:SetBtnDisabled((maxCap - usedCap) < 1 or (s.cash or 0) < px)
                refs.ownedMatFooter:SetText(string.format("扣税%d%% · 满5份有行会溢价 · 仓%d/%d",
                    math.floor(taxRate * 100 + 0.5), usedCap, maxCap))
            else
                -- 已抢靓号详情出手
                local sn = IdSniper.Ensure(s)
                local h = nil
                for _, it in ipairs(sn and sn.holdings or {}) do
                    if it.uid == ownedSel.id then h = it; break end
                end
                if not h then return end
                applySniperOwnedCurve(s, h)
                local netBase, tax, freeTax = IdSniper.CalcSellBreakdown(s, h)
                local pnl = netBase - (h.cost or 0)
                local enNow = (s.p1.st and s.p1.st.en) or 0
                refs.ownedSniperInfo:SetText(string.format("第%d天 · 成本¥%d · 净盈%s¥%d",
                    h.ageDays or 1, math.floor(h.cost or 0), pnl >= 0 and "+" or "-", math.abs(pnl)))
                refs.btnOwnedSniperPolish:SetLabel(h.polished and "已镀金" or "镀金 ¥10")
                refs.btnOwnedSniperPolish:SetBtnDisabled(h.polished or (s.cash or 0) < 10 or enNow < 5)
                refs.btnOwnedSniperSell:SetLabel("卖号 " .. fmtShort(netBase, true))
                refs.ownedSniperFooter:SetText(string.format("%s · 第2~3天高价窗口",
                    freeTax and "老赵免税" or ("扣税¥" .. math.floor(tax or 0))))
            end
        end
    end

    local function setTopTab(tab, focusArg)
        topTab = (tab == "owned") and "owned" or "hall"
        if topTab == "owned" and focusArg then
            local kind = "coin"
            for _, it in ipairs(ItemMarket.ITEMS) do
                if it.id == focusArg then kind = "item"; break end
            end
            if kind == "coin" then
                for _, it in ipairs(AuctionFlip.CATALOG) do
                    if it.id == focusArg then kind = "mat"; break end
                end
            end
            if kind == "coin" then
                local s = getStateFn and getStateFn()
                local holdings = s and s.p1 and s.p1.idSniper and s.p1.idSniper.holdings or {}
                for _, h in ipairs(holdings) do
                    if h.uid == focusArg then kind = "sniper"; break end
                end
            end
            ownedSel = { kind = kind, id = focusArg }
            ownedPage = 1
        end
        refresh()
    end

    local function setHallSub(sub)
        if sub == "item" or sub == "items" then
            hallSub = "item"
        elseif sub == "mat" or sub == "auction" then
            hallSub = "mat"
        elseif sub == "sniper" then
            hallSub = "sniper"
        else
            hallSub = "coin"
        end
        refresh()
    end

    local function setCurrency(focusKey)
        local s = getStateFn and getStateFn()
        if focusKey and Games.CURRENCY_META[focusKey] then
            curCoinKey = focusKey
        elseif s then
            local maxKey, maxBal = nil, 0.49
            for _, k in ipairs(Games.CURRENCY_ORDER or { "gold", "raid", "private" }) do
                local b = Market.GetWallet(s, k)
                if b > maxBal then maxKey, maxBal = k, b end
            end
            curCoinKey = maxKey or Market.GetBestCurrency(s) or "gold"
        end
        refresh()
    end

    local function setItem(itemId)
        if itemId then
            local targetId = ItemMarket.GetMeta(itemId).id
            curItemId = targetId
            for idx, it in ipairs(ItemMarket.ITEMS) do
                if it.id == targetId then
                    itemPage = math.floor((idx - 1) / 8) + 1
                    break
                end
            end
        end
        refresh()
    end

    local function setMaterial(matId)
        if matId then
            for _, it in ipairs(AuctionFlip.CATALOG) do
                if it.id == matId then curMatId = matId; break end
            end
        end
        refresh()
    end

    local function setSniper(uid)
        if uid then curSniperUid = uid end
        refresh()
    end

    local function setMode(mode)
        if mode == "offline" then
            topTab = "owned"
            coinOfflineOpen = true
        end
        refresh()
    end

    local function tickLive(dt, sessionChanged)
        if sessionChanged then
            local s = getStateFn and getStateFn()
            local dir = 0
            if s then
                local useItem = (topTab == "hall" and hallSub == "item") or (topTab == "owned" and ownedSel.kind == "item")
                local pts
                if useItem then
                    local id = (topTab == "hall") and curItemId or ownedSel.id
                    local sr = ItemMarket.GetSeries(s, id)
                    pts = sr and sr.points
                elseif topTab == "hall" and hallSub == "coin" or (topTab == "owned" and ownedSel.kind == "coin") then
                    local ck = (topTab == "hall") and curCoinKey or ownedSel.id
                    local sr = Market.GetLiveSeries(s, ck)
                    pts = sr and sr.points
                end
                if pts and #pts >= 2 then
                    dir = (pts[#pts] >= pts[#pts - 1]) and 1 or -1
                end
            end
            refs.curve:TriggerTickFlash(dir)
        end
        refs.curve:StepAnim(dt or 0)
    end

    return {
        view = view,
        refresh = refresh,
        setTopTab = setTopTab,
        setHallSub = setHallSub,
        setCurrency = setCurrency,
        setItem = setItem,
        setMaterial = setMaterial,
        setSniper = setSniper,
        setMode = setMode,
        tickLive = tickLive,
    }
end

return MarketDeskApp
