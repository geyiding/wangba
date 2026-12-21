-- ============================================================================
-- AdService: 激励视频广告服务（视觉优先大图弹窗 + 统一 SDK 入口）
--   * 弹窗：128x128 无框主角大图 + 1行短标题 + 1行短回报 + 双按钮
--   * 玩家点击「看广告领」后调用 sdk:ShowRewardVideoAd(callback)
--   * 仅以 result.success == true 发放奖励；提前关闭/加载失败/超时均不发奖并恢复按钮
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")
local State = require("core/State")
local GameAlgoService = require("core/GameAlgoService")

local AdService = {}

AdService.PLACEMENTS = {
    need_freeze     = { id = "ad_need_freeze",     art = "Textures/ui_hd/icons/nav_sleep.png",          title = "5天护体",   reward = "饱腹·心情·卫生不掉" },
    redpacket_group = { id = "ad_redpacket_group", art = "Textures/ui_hd/pc/pc_coin_pile.png",          title = "大佬红包群", reward = "10-20轮现金红包" },
    daily_bonus     = { id = "ad_daily_bonus",     art = "Textures/ui_hd/pc/pc_coin_pile.png",          title = "今日加班费", reward = "领当日收益50% (日限1次)" },
    feijie_favor    = { id = "ad_feijie_favor",    art = "Textures/ui_hd/portraits/npc_feijie.png",     title = "飞姐青睐",  reward = "5天肥单优先私发" },
    double_yield    = { id = "ad_double_yield",    art = "Textures/ui_hd/alerts/alert_flash_deal.jpg",  title = "双倍爆金通道", reward = "全游戏产出与大红爆率×2（6小时）" },
    warehouse_15x   = { id = "ad_warehouse_15x",   art = "Textures/ui_hd/pc/pc_coin_pile.png",          title = "神豪1.5倍收金", reward = "仓库存货按1.5倍现结秒到账" },
    cafe_airdrop    = { id = "ad_cafe_airdrop",    art = "Textures/ui_hd/daily/icon_share_cert.png",   title = "网吧周年空投", reward = "现金+网费，满5次必送1%干股" },
    p2_influencer    = { id = "ad_p2_influencer",    art = "Textures/ui_hd/icons/notice.png",         title = "网红探店爆场", reward = "今日客流×1.75 · 水吧×1.5 · 口碑+0.15★" },
    p2_rival_counter = { id = "ad_p2_rival_counter", art = "Textures/ui_hd/icons/game_moba.png",      title = "商战神援反制", reward = "清零价格战/水军差评 · 威胁-15 · 击退+1" },
    p2_hw_box        = { id = "ad_p2_hw_box",        art = "Textures/ui_hd/gear/gear_box_gpu.png",    title = "免费显卡整批", reward = "免¥4500开高阶硬件批（直装升级或折现）" },
    p2_club_sponsor  = { id = "ad_p2_club_sponsor",  art = "Textures/ui_hd/icons/esports_trophy.png", title = "赛事赞助红包", reward = "按赛果发公司公账赞助红包" },
}

---@type any
local overlay_ = nil
---@type table<string, any>
local refs = {}
---@type table|nil
local session_ = nil
local mockAutoComplete_ = false
local TIMEOUT_SEC = 20

-- 无框通透主视觉舞台（128x128 居中主图 + 柔金背光，绝不套小框）
local AdHeroStage = UI.Widget:Extend("AdHeroStageV1")
function AdHeroStage:Init(props)
    props = props or {}
    local src = props.src or "Textures/ui_hd/pc/pc_coin_pile.png"
    props.src = nil
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
    self._src = UITheme.ResolvePath(src)
end
function AdHeroStage:SetArt(src)
    if src and src ~= "" then
        self._src = UITheme.ResolvePath(src)
    end
end
function AdHeroStage:Render(nvg)
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 12 or l.h <= 12 then return end
    local cx, cy = l.x + l.w * 0.5, l.y + l.h * 0.5
    local rad = math.min(l.w, l.h) * 0.48
    local paint = nvgRadialGradient(nvg, cx, cy, rad * 0.12, rad, nvgRGBA(255, 206, 86, 115), nvgRGBA(255, 180, 48, 0))
    nvgBeginPath(nvg)
    nvgCircle(nvg, cx, cy, rad)
    nvgFillPaint(nvg, paint)
    nvgFill(nvg)
    UITheme.DrawImageFit(nvg, self._src, l.x + 6, l.y + 6, l.w - 12, l.h - 12, 1.0, "contain")
end

local function setConfirmBusy(busy)
    local isBusy = (busy == true)
    local btn = refs.confirmBtn
    if btn then
        if btn.SetBtnDisabled then btn:SetBtnDisabled(isBusy) end
        if btn.SetLabel then btn:SetLabel(isBusy and "广告加载中..." or "看广告领") end
    end
    local cBtn = refs.cancelBtn
    if cBtn and cBtn.SetBtnDisabled then
        cBtn:SetBtnDisabled(isBusy)
    end
end

function AdService.SetMockAutoComplete(flag)
    mockAutoComplete_ = (flag == true)
end

function AdService.IsShowing()
    return session_ ~= nil and overlay_ ~= nil and overlay_:IsVisible()
end

function AdService.IsInFlight()
    return session_ ~= nil
end

function AdService.Cancel(notifyUser)
    local cur = session_
    if not cur then
        if overlay_ then overlay_:SetVisible(false) end
        setConfirmBusy(false)
        return
    end
    cur.cancelled = true
    session_ = nil
    setConfirmBusy(false)
    if overlay_ then overlay_:SetVisible(false) end
    if notifyUser then State.Toast("已取消观看") end
    if type(cur.onCancel) == "function" then pcall(cur.onCancel) end
end

function AdService.Update(dt)
    local cur = session_
    if not cur or cur.phase ~= "requesting" then return end
    local cdt = math.min(math.max(dt or 0, 0), 0.05)
    cur.waited = (cur.waited or 0) + cdt
    if cur.waited >= TIMEOUT_SEC then
        if type(cur.onTimeout) == "function" then cur.onTimeout() end
    end
end

local function requestRewardAd(cur)
    if session_ ~= cur or cur.cancelled then return end
    if cur.phase == "requesting" then return end

    if mockAutoComplete_ then
        session_ = nil
        setConfirmBusy(false)
        if overlay_ then overlay_:SetVisible(false) end
        Audio.Play("wb_bigdrop")
        if type(cur.onReward) == "function" then cur.onReward(true) end
        return
    end

    local sdkLib = sdk
    if not sdkLib or type(sdkLib.ShowRewardVideoAd) ~= "function" then
        print("[AdService] sdk:ShowRewardVideoAd unavailable")
        State.Toast("当前环境暂不支持激励广告，请稍后重试")
        return
    end

    cur.phase = "requesting"
    cur.waited = 0
    setConfirmBusy(true)

    local done = false
    local callbackFired = false
    local function finish(result)
        if done then return end
        done = true
        if session_ ~= cur or cur.cancelled then return end
        cur.onTimeout = nil

        if result and result.success == true then
            session_ = nil
            setConfirmBusy(false)
            if overlay_ then overlay_:SetVisible(false) end
            Audio.Play("wb_bigdrop")
            if type(cur.onReward) == "function" then pcall(cur.onReward, true) end
            return
        end

        print("[AdService] reward ad failed key=" .. tostring(cur.key)
            .. " code=" .. tostring(result and result.code)
            .. " msg=" .. tostring(result and result.msg))
        cur.phase = "confirm"
        setConfirmBusy(false)
        if result and result.msg == "embed manual close" then
            State.Toast("需完整观看广告才能领取奖励")
        elseif result and result.msg == "广告响应超时，请稍后重试" then
            State.Toast(result.msg)
        else
            State.Toast("广告暂不可用，请稍后重试")
        end
    end

    cur.onTimeout = function()
        finish({ success = false, code = -1, msg = "广告响应超时，请稍后重试" })
    end

    -- 统一走 GameAlgo 官方广告封装（自动处理 ad_view 曝光上报）
    local accepted, requestError = GameAlgoService.ShowRewardVideoAd(cur.key, function(result)
        callbackFired = true
        finish(result)
    end)
    if requestError ~= nil then
        print("[AdService] GameAlgo.ShowRewardVideoAd error: " .. tostring(requestError))
    end
    if accepted == false and not callbackFired then
        finish({ success = false, code = -1, msg = "广告暂不可用，请稍后重试" })
    end
end

-- ============================================================================
-- 统一激励视频入口（含防连点 + 看门狗 + 一次性发奖）
-- ============================================================================
function AdService.ShowRewardAd(placementKey, rewardDesc, onReward, onCancel)
    if session_ then
        State.Toast("加载中，请稍候")
        return false
    end
    local meta = AdService.PLACEMENTS[placementKey] or {
        id = tostring(placementKey or "default"),
        art = "Textures/ui_hd/pc/pc_coin_pile.png",
        title = "激励福利",
        reward = tostring(rewardDesc or "领取专属奖励"),
    }
    local shownReward = meta.reward
    if rewardDesc and rewardDesc ~= "" and #rewardDesc <= 120 then
        shownReward = rewardDesc
    end

    if mockAutoComplete_ then
        if type(onReward) == "function" then onReward(true) end
        return true
    end

    session_ = {
        key = placementKey,
        meta = meta,
        rewardDesc = shownReward,
        onReward = onReward,
        onCancel = onCancel,
        phase = "confirm",
        waited = 0,
        cancelled = false,
    }
    setConfirmBusy(false)
    if not overlay_ then
        session_ = nil
        State.Toast("广告弹窗尚未就绪，请稍后重试")
        return false
    end
    if refs.heroStage then refs.heroStage:SetArt(meta.art) end
    if refs.titleLbl then refs.titleLbl:SetText(meta.title) end
    if refs.rewardLbl then refs.rewardLbl:SetText(shownReward) end
    overlay_:SetVisible(true)
    Audio.Play("wb_click")
    return true
end

function AdService.BuildOverlay()
    if overlay_ then return overlay_ end

    refs.heroStage = AdHeroStage { width = 128, height = 128, flexShrink = 0 }
    refs.titleLbl = UI.Label {
        text = "激励福利", fontSize = 19, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.rewardLbl = UI.Label {
        text = "领取奖励", fontSize = 12.5, fontWeight = "normal", color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "normal",
    }
    refs.cancelBtn = UITheme.Button {
        id = "adCancel",
        text = "取消", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 12.5,
        onClick = function()
            if session_ and session_.phase == "requesting" then return end
            Audio.Play("wb_click"); AdService.Cancel(true)
        end,
    }
    refs.confirmBtn = UITheme.Button {
        id = "adConfirm",
        text = "看广告领", variant = "gold", flexGrow = 1.4, flexBasis = 0, height = 38, fontSize = 13,
        onClick = function()
            local cur = session_
            if cur then requestRewardAd(cur) end
        end,
    }

    local card = UI.Panel {
        width = "88%", maxWidth = 340, paddingHorizontal = 16, paddingVertical = 14, gap = 8,
        flexDirection = "column", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            refs.heroStage,
            refs.titleLbl,
            refs.rewardLbl,
            UI.Row {
                width = "100%", height = 38, gap = 10, paddingTop = 4,
                children = { refs.cancelBtn, refs.confirmBtn },
            },
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 95, backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        onClick = function()
            if session_ and session_.phase == "requesting" then return end
            Audio.Play("wb_click"); AdService.Cancel(true)
        end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

return AdService
