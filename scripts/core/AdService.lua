-- ============================================================================
-- AdService: 激励视频广告服务（视觉优先大图弹窗 + 一处集中替换 SDK）
--   * 弹窗严格图大字少：128x128 无框主角大图 + 1行短标题 + 1行短回报 + 双按钮
--   * 自接 SDK 时只需替换 ShowRewardAd 内的 TODO(SDK) 区块
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")
local State = require("core/State")

local AdService = {}

AdService.PLACEMENTS = {
    need_freeze     = { id = "ad_need_freeze",     art = "Textures/ui_hd/icons/nav_sleep.png",          title = "5天护体",   reward = "饱腹·心情·卫生不掉" },
    redpacket_group = { id = "ad_redpacket_group", art = "Textures/ui_hd/pc/pc_coin_pile.png",          title = "大佬红包群", reward = "10-20轮现金红包" },
    raid_drop_2x    = { id = "ad_raid_drop_2x",    art = "Textures/ui_hd/pc/sprites/spr_raid_loot.png", title = "装备赞助",  reward = "八宝粥产出+25% (4轮·日限3次)" },
    daily_bonus     = { id = "ad_daily_bonus",     art = "Textures/ui_hd/pc/pc_coin_pile.png",          title = "今日加班费", reward = "领当日收益50% (日限1次)" },
    feijie_favor    = { id = "ad_feijie_favor",    art = "Textures/ui_hd/portraits/npc_feijie.png",     title = "飞姐青睐",  reward = "5天肥单优先私发" },
    xianyu_quota    = { id = "ad_xianyu_quota",    art = "Textures/ui_hd/phone_apps/app_xianyu.png",    title = "咸鱼加购",  reward = "今日淘货上限 +1 次" },
}

local overlay_ = nil
local refs = {}
local inFlight_ = nil
local mockAutoComplete_ = false
local elapsed_ = 0
local TIMEOUT_SEC = 15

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

function AdService.SetMockAutoComplete(flag)
    mockAutoComplete_ = (flag == true)
end

function AdService.IsShowing()
    return inFlight_ ~= nil and overlay_ ~= nil and overlay_:IsVisible()
end

function AdService.IsInFlight()
    return inFlight_ ~= nil
end

function AdService.Cancel(notifyUser)
    local cur = inFlight_
    if not cur then
        if overlay_ then overlay_:SetVisible(false) end
        return
    end
    inFlight_ = nil
    if overlay_ then overlay_:SetVisible(false) end
    if notifyUser then State.Toast("已取消观看") end
    if type(cur.onCancel) == "function" then
        pcall(cur.onCancel)
    end
end

function AdService.CompleteMock()
    local cur = inFlight_
    if not cur then return end
    inFlight_ = nil
    if overlay_ then overlay_:SetVisible(false) end
    Audio.Play("wb_bigdrop")
    if type(cur.onReward) == "function" then
        cur.onReward(true)
    end
end

function AdService.Update(dt)
    if not inFlight_ then return end
    elapsed_ = elapsed_ + (dt or 0)
    if elapsed_ - (inFlight_.startedAt or 0) >= TIMEOUT_SEC then
        inFlight_ = nil
        if overlay_ then overlay_:SetVisible(false) end
        State.Toast("加载超时，请重试")
    end
end

-- ============================================================================
-- 统一激励视频入口（含防连点 + 15秒看门狗）
-- ============================================================================
function AdService.ShowRewardAd(placementKey, rewardDesc, onReward, onCancel)
    if inFlight_ then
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
    if rewardDesc and rewardDesc ~= "" and #rewardDesc <= 36 then
        shownReward = rewardDesc
    end

    if mockAutoComplete_ then
        if type(onReward) == "function" then onReward(true) end
        return true
    end

    -- ------------------------------------------------------------------------
    -- TODO(SDK): 接入真广告时，将下方代码替换为你的 SDK 回调即可：
    --   inFlight_ = { key = placementKey, startedAt = elapsed_, onCancel = onCancel }
    --   sdk:ShowRewardVideoAd(function(granted)
    --       inFlight_ = nil
    --       if granted then if onReward then onReward(true) end
    --       else State.Toast("未看完奖励未发"); if onCancel then onCancel() end end
    --   end)
    --   return true
    -- ------------------------------------------------------------------------
    inFlight_ = {
        key = placementKey,
        meta = meta,
        rewardDesc = shownReward,
        onReward = onReward,
        onCancel = onCancel,
        startedAt = elapsed_,
    }
    if not overlay_ then
        AdService.CompleteMock()
        return true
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
        text = "领取奖励", fontSize = 13, fontWeight = "normal", color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    local card = UI.Panel {
        width = "78%", maxWidth = 286, paddingHorizontal = 16, paddingVertical = 14, gap = 8,
        flexDirection = "column", alignItems = "center", borderWidth = 0, backgroundColor = UITheme.C.transparent,
        onClick = function() end,
        children = {
            UITheme.NineSlice { preset = "panel" },
            refs.heroStage,
            refs.titleLbl,
            refs.rewardLbl,
            UI.Row {
                width = "100%", height = 38, gap = 10, paddingTop = 4,
                children = {
                    UITheme.Button {
                        text = "取消", variant = "slate", flexGrow = 1, flexBasis = 0, height = 38, fontSize = 12.5,
                        onClick = function() Audio.Play("wb_click"); AdService.Cancel(true) end,
                    },
                    UITheme.Button {
                        text = "看广告领", variant = "gold", flexGrow = 1.4, flexBasis = 0, height = 38, fontSize = 13,
                        onClick = function() AdService.CompleteMock() end,
                    },
                },
            },
        },
    }

    overlay_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 95, backgroundColor = UITheme.C.backdropDeep,
        justifyContent = "center", alignItems = "center",
        onClick = function() Audio.Play("wb_click"); AdService.Cancel(true) end,
        children = { card },
    }
    overlay_:SetVisible(false)
    return overlay_
end

return AdService
