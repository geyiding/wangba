-- ============================================================================
-- Phase2TransitionOverlay: 一阶段 → 二阶段 高仪式感 3 幕交接过场
--   * 第 1 幕 (fade_in → act1_cg): 9:16 交钥匙 CG 全幅 Ken Burns 缓推镜 + 门廊辉光与粒子
--     区分「一步登顶 · 网吧新老板(≥51%)」与「钥匙交接 · 网吧管理员(30%..50%)」，1.2s 防误触
--   * 第 2 幕 (act2_handover): 背景柔暗 + 彩带爆发 + 交接资产清单卡（3指标 + 最多6项继承徽章）
--     0.45s 防误触后可点「推门接管网吧」
--   * 第 3 幕 (fade_out): 幕布闭合 0.25s 处无感切换 HudP1 → HudP2，再淡出揭幕并触发迎新汇报
-- ============================================================================
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")
local PanDian = require("phase1/PanDian")

local Phase2TransitionOverlay = {}

local CG_PATH = "image/phase2_transition_cg_20261219083712.jpg"

local function fmtCash(v)
    local n = math.floor(tonumber(v) or 0)
    if n < 0 then return "-¥" .. tostring(-n) end
    if n >= 10000 then return string.format("¥%.1f万", n / 10000) end
    return "¥" .. tostring(n)
end

local T_FADE_IN     = 0.55
local T_ACT1_LOCK   = 1.20
local T_ACT1_CHIME  = 0.42
local T_ACT2_LOCK   = 0.45
local T_FADE_OUT    = 0.55
local T_SWAP_AT     = 0.25

local MAX_AMBIENT   = 36
local MAX_BURST     = 40

local overlay_      = nil
local canvas_       = nil
local act1TopWrap_  = nil
local act1BotWrap_  = nil
local act2Wrap_     = nil

local isOpen_       = false
local stage_        = "idle" -- "idle" | "fade_in" | "act1_cg" | "act2_handover" | "fade_out"
local totalT_       = 0
local stageT_       = 0
local act1Age_      = 0
local chimePlayed_  = false
local swapped_      = false
local isBoss_       = false
local dimAlpha_     = 0
local curtainAlpha_ = 0

local onMidpointSwap_ = nil
local onFinish_       = nil

local ambient_ = {}
local burst_   = {}

local refs = {
    act1BadgeLbl  = nil,
    act1TitleLbl  = nil,
    act1SubLbl    = nil,
    act1HintLbl   = nil,
    act1NextBtn   = nil,
    act2TitleLbl  = nil,
    act2RoleLbl   = nil,
    metricVals    = {},
    metricSubs    = {},
    slotRows      = {},
    slots         = {},
    act2EnterBtn  = nil,
    financeNoteLbl = nil,
}

local function clamp01(v)
    if v < 0 then return 0 elseif v > 1 then return 1 end
    return v
end

local function smoothstep(v)
    local t = clamp01(v)
    return t * t * (3 - 2 * t)
end

local function setVis(w, vis)
    if not w then return end
    local show = not not vis
    if w.SetVisible then w:SetVisible(show) end
    if w.SetStyle then w:SetStyle({ display = show and "flex" or "none" }) end
end

local function initAmbientParticles()
    ambient_ = {}
    local colors = {
        { 255, 214, 107 }, -- 金
        { 92,  242, 255 }, -- 青
        { 255, 248, 232 }, -- 暖白
    }
    for i = 1, MAX_AMBIENT do
        local c = colors[(i % #colors) + 1]
        ambient_[i] = {
            nx = ((i * 73) % 100) / 100,
            ny = ((i * 41) % 100) / 100,
            spd = 0.025 + ((i * 17) % 10) * 0.0055,
            sway = 0.006 + (i % 5) * 0.0025,
            phase = i * 0.72,
            r = 1.2 + (i % 3) * 0.75,
            alpha = 0.25 + (i % 4) * 0.14,
            col = c,
        }
    end
end

local function spawnCelebrationBurst()
    burst_ = {}
    local palette = {
        { 255, 214, 107 },
        { 92,  242, 255 },
        { 255, 118, 178 },
        { 255, 248, 232 },
        { 118, 245, 176 },
    }
    for i = 1, MAX_BURST do
        local frac = (i - 1) / MAX_BURST
        local ang = -math.pi * (0.12 + frac * 0.76) + (((i * 29) % 11) - 5) * 0.03
        local spd = 110 + ((i * 53) % 170)
        burst_[i] = {
            x = 0.5 + (((i * 19) % 21) - 10) * 0.012,
            y = 0.48,
            vx = math.cos(ang) * spd,
            vy = math.sin(ang) * spd - 40,
            sz = (i % 2 == 0) and 4.2 or 3.0,
            col = palette[(i % #palette) + 1],
            life = 1.0 + (i % 4) * 0.22,
            t = 0,
        }
    end
end

local function collectLegacyItems(s)
    local p2 = (s and s.p2) or {}
    local items = {}
    local function push(icon, title, sub, highlight)
        if #items >= 6 then return end
        items[#items + 1] = {
            icon = icon,
            title = title,
            sub = sub,
            highlight = (highlight == true),
        }
    end

    if p2.suwanqingRetained then
        push("Textures/ui_hd/portraits/npc_suwanqing.png", "苏晚晴留任", "0薪主管·自动补货", true)
    end
    if p2.xiaoliuManager then
        push("Textures/ui_hd/portraits/npc_xiaoliu.png", "小刘任店长", "夜班值守·护店防漏", true)
    end
    if p2.lilyPartner then
        local gf = s.p1 and s.p1.girlfriend
        local gfTrust = (gf and tonumber(gf.trust)) or 0
        local lSub = (gfTrust >= 70) and "口碑+0.15·士气↑" or "甜蜜祝贺·口碑+0.08"
        push("Textures/ui_hd/lily/lily_avatar.png", "莉莉同行", lSub, true)
    end
    if p2.expansion and (tonumber(p2.expansion.studioDiscount) or 0) > 0 then
        push("Textures/ui_hd/icons/studio.png", "工作室底蕴", "扩建75折·威望+12", false)
    end
    local crewCount = math.floor(tonumber(p2.inheritedCrew) or 0)
    if crewCount > 0 then
        push("Textures/ui_hd/portraits/buddy_ajie.png", string.format("%d位老伙计", crewCount), "熟客捧场·口碑加成", false)
    end
    if p2.upgrades and (tonumber(p2.upgrades.periph) or 1) >= 2 then
        push("Textures/ui_hd/icons/cafe/nav_upg.jpg", "外设已升级", "继承Lv.2品牌外设", false)
    end
    if p2.policyBrickFriendly then
        push("Textures/ui_hd/icons/cafe/zone_hall.jpg", "搬砖党之家", "老客稳流·日客+3", false)
    end
    if p2.policyAbiaoDesk then
        push("Textures/ui_hd/portraits/npc_abiao.png", "阿彪渠道", "收金合作已打通", false)
    end

    if #items < 2 then
        push("Textures/ui_hd/icons/cafe/zone_hall.jpg", "28台主机就位", "大厅·电竞·包厢全开", false)
    end
    if #items < 2 then
        push("Textures/ui_hd/portraits/npc_laowang.png", "老王交出钥匙", "定价·升级·商战解锁", false)
    end
    return items
end

local function prewarmAssets()
    if not cache or not cache.GetResource then return end
    local list = {
        CG_PATH,
        "Textures/ui_hd/portraits/npc_suwanqing.png",
        "Textures/ui_hd/portraits/npc_xiaoliu.png",
        "Textures/ui_hd/portraits/npc_laowang.png",
        "Textures/ui_hd/lily/lily_avatar.png",
    }
    for _, p in ipairs(list) do
        pcall(function() cache:GetResource("Texture2D", p) end)
    end
end

local function enterAct2()
    if stage_ ~= "act1_cg" and stage_ ~= "fade_in" then return end
    stage_ = "act2_handover"
    stageT_ = 0
    spawnCelebrationBurst()
    Audio.Play("sfx_party_pop")
    Audio.Play("wb_bigdrop")
    setVis(act1TopWrap_, false)
    setVis(act1BotWrap_, false)
    setVis(act2Wrap_, true)
    if act2Wrap_ then act2Wrap_:SetStyle({ opacity = 0.0 }) end
    if refs.act2EnterBtn then
        refs.act2EnterBtn:SetBtnDisabled(true)
        refs.act2EnterBtn:SetStyle({ opacity = 0.72 })
    end
    print("[Phase2Transition] enter act2_handover")
end

local function beginFadeOut()
    if stage_ ~= "act2_handover" then return end
    stage_ = "fade_out"
    stageT_ = 0
    swapped_ = false
    Audio.Play("sfx_cheer")
    Audio.Vibrate("medium")
    print("[Phase2Transition] enter fade_out")
end

local function syncAct1Buttons()
    local unlocked = (act1Age_ >= T_ACT1_LOCK)
    if refs.act1NextBtn then
        refs.act1NextBtn:SetBtnDisabled(not unlocked)
        refs.act1NextBtn:SetStyle({ opacity = unlocked and 1.0 or 0.55 })
    end
    if refs.act1HintLbl then
        refs.act1HintLbl:SetText(unlocked and "点击按钮或画面继续" or "钥匙交接中...")
    end
end

-- ============================================================================
-- 全屏 NanoVG 背景与特效画布（仅用基础矩形/圆/渐变/贴图，不含手绘圆角边框）
-- ============================================================================
local CeremonyCanvas = UI.Widget:Extend("Phase2CeremonyCanvasV1")

function CeremonyCanvas:Init(props)
    props = props or {}
    props.position = "absolute"
    props.left = 0
    props.top = 0
    props.width = "100%"
    props.height = "100%"
    props.pointerEvents = "none"
    UI.Widget.Init(self, props)
end

function CeremonyCanvas:Render(nvg)
    if not isOpen_ then return end
    local l = self:GetAbsoluteLayout()
    if not l or l.w <= 8 or l.h <= 8 then return end
    local x, y, w, h = l.x, l.y, l.w, l.h

    nvgSave(nvg)

    -- 底层深色底
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    nvgFillColor(nvg, nvgRGBA(4, 7, 16, 255))
    nvgFill(nvg)

    -- 9:16 交钥匙 CG（Ken Burns 缓慢推进 + 垂直轻移）
    local img = UITheme.LoadHDImage(nvg, CG_PATH)
    if img and img.w > 0 and img.h > 0 then
        local kb = clamp01(totalT_ / 8.0)
        local zoom = 1.0 + 0.07 * kb
        local driftY = -8.0 + 14.0 * kb
        local scale = math.max(w / img.w, h / img.h) * zoom
        local dw, dh = img.w * scale, img.h * scale
        local dx = x + (w - dw) * 0.5
        local dy = y + (h - dh) * 0.5 + driftY
        local pat = nvgImagePattern(nvg, dx, dy, dw, dh, 0, img.handle, 1.0)
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillPaint(nvg, pat)
        nvgFill(nvg)
    end

    -- 门廊柔光（金色/青色呼吸径向光晕）
    local pulse = 0.72 + 0.28 * math.sin(totalT_ * 2.1)
    local gx, gy = x + w * 0.5, y + h * 0.36
    local gr = math.max(w, h) * 0.44
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, h)
    if isBoss_ then
        nvgFillPaint(nvg, nvgRadialGradient(nvg, gx, gy, 8, gr,
            nvgRGBA(255, 214, 107, math.floor(42 * pulse)),
            nvgRGBA(255, 180, 60, 0)))
    else
        nvgFillPaint(nvg, nvgRadialGradient(nvg, gx, gy, 8, gr,
            nvgRGBA(92, 242, 255, math.floor(38 * pulse)),
            nvgRGBA(60, 180, 255, 0)))
    end
    nvgFill(nvg)

    -- 顶部柔和暗幕（托起电影海报式第 1 幕标题区，不影响霓虹灯与门廊）
    local topScrimH = h * 0.36
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y, w, topScrimH)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y, x, y + topScrimH,
        nvgRGBA(4, 7, 16, 196),
        nvgRGBA(4, 7, 16, 0)))
    nvgFill(nvg)

    -- 底部紧凑渐隐暗幕（仅托起最底部按钮，完整露出手握钥匙与像素手柄吊坠）
    local scrimH = h * 0.24
    nvgBeginPath(nvg)
    nvgRect(nvg, x, y + h - scrimH, w, scrimH)
    nvgFillPaint(nvg, nvgLinearGradient(nvg, x, y + h - scrimH, x, y + h,
        nvgRGBA(4, 7, 16, 0),
        nvgRGBA(4, 7, 16, 212)))
    nvgFill(nvg)

    -- 上浮霓虹氛围微粒
    for i = 1, #ambient_ do
        local p = ambient_[i]
        local px = x + (p.nx + math.sin(totalT_ * 1.1 + p.phase) * p.sway) * w
        local py = y + p.ny * h
        local a = math.floor(255 * p.alpha * (1.0 - dimAlpha_ * 0.35))
        if a > 6 then
            nvgBeginPath(nvg)
            nvgCircle(nvg, px, py, p.r)
            nvgFillColor(nvg, nvgRGBA(p.col[1], p.col[2], p.col[3], a))
            nvgFill(nvg)
        end
    end

    -- 第 2 幕背景柔暗遮罩
    if dimAlpha_ > 0.01 then
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillColor(nvg, nvgRGBA(5, 9, 22, math.floor(255 * dimAlpha_)))
        nvgFill(nvg)
    end

    -- 庆祝彩带/星芒爆发粒子
    for i = 1, #burst_ do
        local b = burst_[i]
        if b.t < b.life then
            local a = math.floor(255 * (1.0 - b.t / b.life))
            if a > 8 then
                local bx = x + b.x * w
                local by = y + b.y * h
                nvgBeginPath(nvg)
                nvgCircle(nvg, bx, by, b.sz)
                nvgFillColor(nvg, nvgRGBA(b.col[1], b.col[2], b.col[3], a))
                nvgFill(nvg)
            end
        end
    end

    -- 入场/退场黑蓝幕布
    if curtainAlpha_ > 0.005 then
        nvgBeginPath(nvg)
        nvgRect(nvg, x, y, w, h)
        nvgFillColor(nvg, nvgRGBA(4, 7, 18, math.floor(255 * clamp01(curtainAlpha_))))
        nvgFill(nvg)
    end

    nvgRestore(nvg)
end

-- ============================================================================
-- Build & Public API
-- ============================================================================
function Phase2TransitionOverlay.Build()
    prewarmAssets()
    initAmbientParticles()

    canvas_ = CeremonyCanvas {}

    -- ----- 第 1 幕：电影海报式上下分体（中央完整露出门口与手持钥匙） -----
    refs.act1BadgeLbl = UI.Label {
        text = "第 1 天 · 持股 30%", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap",
    }
    local act1BadgePill = UI.Panel {
        paddingHorizontal = 12, paddingVertical = 4, borderWidth = 0,
        backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "pill" }, refs.act1BadgeLbl },
    }
    refs.act1TitleLbl = UI.Label {
        text = "钥匙交接 · 网吧管理员", fontSize = 22, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    refs.act1SubLbl = UI.Label {
        text = "接管日常经营，迈向独资老板", fontSize = 13, color = UITheme.C.white,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    act1TopWrap_ = UI.Panel {
        position = "absolute", left = 0, top = 74, width = "100%",
        paddingHorizontal = 20, gap = 6,
        flexDirection = "column", alignItems = "center", pointerEvents = "box-none",
        backgroundColor = UITheme.C.transparent, borderWidth = 0,
        children = { act1BadgePill, refs.act1TitleLbl, refs.act1SubLbl },
    }

    refs.act1NextBtn = UITheme.Button {
        text = "清点交接资产 ›", variant = "gold", width = "100%", height = 42, fontSize = 14.5,
        onClick = function()
            if act1Age_ < T_ACT1_LOCK then return end
            enterAct2()
        end,
    }
    refs.act1HintLbl = UI.Label {
        text = "钥匙交接中...", fontSize = 10.5, color = UITheme.C.cyan,
        width = "100%", textAlign = "center", whiteSpace = "nowrap",
    }
    act1BotWrap_ = UI.Panel {
        position = "absolute", left = 0, bottom = 18, width = "100%",
        paddingHorizontal = 36, gap = 5,
        flexDirection = "column", alignItems = "center", pointerEvents = "box-none",
        backgroundColor = UITheme.C.transparent, borderWidth = 0,
        children = { refs.act1NextBtn, refs.act1HintLbl },
    }

    -- ----- 第 2 幕：交接资产清单卡 -----
    refs.act2TitleLbl = UI.Label {
        text = "极速网吧 · 交接清单", fontSize = 16, fontWeight = "bold", color = UITheme.C.gold,
        flexGrow = 1, flexBasis = 0, minWidth = 0, whiteSpace = "nowrap", overflow = "hidden",
    }
    refs.act2RoleLbl = UI.Label {
        text = "管理员 30%", fontSize = 10.5, fontWeight = "bold", color = UITheme.C.cyan,
        whiteSpace = "nowrap",
    }
    local rolePill = UI.Panel {
        paddingHorizontal = 9, paddingVertical = 3, borderWidth = 0, flexShrink = 0,
        backgroundColor = UITheme.C.transparent,
        children = { UITheme.NineSlice { preset = "pill" }, refs.act2RoleLbl },
    }
    local headerRow = UI.Row {
        width = "100%", alignItems = "center", gap = 6,
        children = { refs.act2TitleLbl, rolePill },
    }

    -- 顶部 3 格核心交接指标
    local metricTiles = {}
    local metricDefaults = {
        { val = "第 1 天", sub = "上位耗时", col = UITheme.C.cyan },
        { val = "持股 30%", sub = "老王抽25%", col = UITheme.C.gold },
        { val = "★ 3.20", sub = "初始口碑", col = UITheme.C.green },
    }
    for i = 1, 3 do
        local def = metricDefaults[i]
        local vl = UI.Label {
            text = def.val, fontSize = 13, fontWeight = "bold", color = def.col,
            width = "100%", textAlign = "center", whiteSpace = "nowrap",
        }
        local sl = UI.Label {
            text = def.sub, fontSize = 9.5, color = UITheme.C.textSub,
            width = "100%", textAlign = "center", whiteSpace = "nowrap",
        }
        refs.metricVals[i] = vl
        refs.metricSubs[i] = sl
        metricTiles[i] = UI.Panel {
            flexGrow = 1, flexBasis = 0, height = 50, paddingHorizontal = 4, paddingVertical = 5,
            gap = 2, flexDirection = "column", alignItems = "center", justifyContent = "center",
            borderWidth = 0, backgroundColor = UITheme.C.transparent,
            children = { UITheme.NineSlice { preset = "cell" }, vl, sl },
        }
    end
    local metricRow = UI.Row {
        width = "100%", gap = 6, flexShrink = 0,
        children = metricTiles,
    }

    -- 2×3 继承资产徽章池（按实际解锁条目折叠空行）
    local slotRowNodes = {}
    for r = 1, 3 do
        local rowCards = {}
        for c = 1, 2 do
            local idx = (r - 1) * 2 + c
            local bgNormal = UITheme.NineSlice { preset = "cell" }
            local bgGold   = UITheme.NineSlice { preset = "cell_sel" }
            bgGold:SetVisible(false)
            local iconW = UITheme.HeroBanner {
                src = "Textures/ui_hd/portraits/npc_laowang.png",
                width = 36, height = 36, flexShrink = 0,
                radius = 7, scrim = false, fit = "contain",
            }
            local tLbl = UI.Label {
                text = "", fontSize = 11.5, fontWeight = "bold", color = UITheme.C.white,
                width = "100%", whiteSpace = "nowrap", overflow = "hidden",
            }
            local sLbl = UI.Label {
                text = "", fontSize = 9.5, color = UITheme.C.textSub,
                width = "100%", whiteSpace = "nowrap", overflow = "hidden",
            }
            local card = UI.Panel {
                flexGrow = 1, flexBasis = 0, minWidth = 0, height = 54,
                paddingHorizontal = 7, gap = 7,
                flexDirection = "row", alignItems = "center",
                borderWidth = 0, backgroundColor = UITheme.C.transparent,
                children = {
                    bgNormal, bgGold, iconW,
                    UI.Column {
                        flexGrow = 1, flexBasis = 0, minWidth = 0, gap = 2,
                        children = { tLbl, sLbl },
                    },
                },
            }
            refs.slots[idx] = {
                card = card,
                bgNormal = bgNormal,
                bgGold = bgGold,
                icon = iconW,
                title = tLbl,
                sub = sLbl,
            }
            rowCards[c] = card
        end
        local rowW = UI.Row {
            width = "100%", height = 54, gap = 6, flexShrink = 0,
            children = rowCards,
        }
        refs.slotRows[r] = rowW
        slotRowNodes[r] = rowW
    end

    local sectionLbl = UI.Label {
        text = "一阶段成果 · 自动继承", fontSize = 11, fontWeight = "bold", color = UITheme.C.cyan,
        width = "100%", whiteSpace = "nowrap",
    }
    refs.financeNoteLbl = UI.Label {
        text = "公账与个人分账核算 · 经营收支走公账", fontSize = 10, fontWeight = "bold", color = UITheme.C.gold,
        width = "100%", textAlign = "center", whiteSpace = "nowrap", overflow = "hidden",
    }

    refs.act2EnterBtn = UITheme.Button {
        text = "推门接管网吧", variant = "gold", width = "100%", height = 44, fontSize = 15,
        onClick = function()
            if stage_ == "act2_handover" and stageT_ < T_ACT2_LOCK then return end
            beginFadeOut()
        end,
    }

    local act2Card = UI.Panel {
        width = "92%", maxWidth = 360, padding = 14, gap = 10,
        flexDirection = "column", alignItems = "center",
        borderWidth = 0, backgroundColor = UITheme.C.transparent,
        children = {
            UITheme.NineSlice { preset = "panel" },
            headerRow,
            metricRow,
            refs.financeNoteLbl,
            sectionLbl,
            slotRowNodes[1],
            slotRowNodes[2],
            slotRowNodes[3],
            refs.act2EnterBtn,
        },
    }
    act2Wrap_ = UI.Panel {
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        justifyContent = "center", alignItems = "center", pointerEvents = "box-none",
        backgroundColor = UITheme.C.transparent, borderWidth = 0,
        children = { act2Card },
    }
    setVis(act2Wrap_, false)

    overlay_ = UI.Panel {
        id = "phase2_ceremony_overlay",
        position = "absolute", left = 0, top = 0, width = "100%", height = "100%",
        zIndex = 120, pointerEvents = "auto",
        backgroundColor = UITheme.C.transparent,
        onClick = function()
            if stage_ == "act1_cg" and act1Age_ >= T_ACT1_LOCK then
                enterAct2()
            end
        end,
        children = { canvas_, act1TopWrap_, act1BotWrap_, act2Wrap_ },
    }
    overlay_:SetVisible(false)
    return overlay_
end

function Phase2TransitionOverlay.Play(s, opts)
    if not overlay_ then
        if opts and opts.onMidpointSwap then opts.onMidpointSwap() end
        if opts and opts.onFinish then opts.onFinish() end
        return
    end
    opts = opts or {}
    onMidpointSwap_ = opts.onMidpointSwap
    onFinish_       = opts.onFinish

    local pd = (s and s.pandian) or {}
    local p2 = (s and s.p2) or {}
    local day = math.max(1, math.floor(tonumber(s and s.day) or 1))
    local pct = math.max(0, math.min(100, math.floor(tonumber(pd.sharePct) or 30)))
    local rep = tonumber(p2.reputation) or 3.2
    local cutRate = PanDian.GetLaoWangCutRate(s)
    local cutPct = math.floor(cutRate * 100 + 0.5)

    isBoss_ = (pct >= PanDian.BOSS_SHARE_MIN)

    -- 填充第 1 幕文案
    if refs.act1BadgeLbl then
        local txt = isBoss_
            and string.format("第 %d 天 · 控股 %d%%", day, pct)
            or string.format("第 %d 天 · 持股 %d%%", day, pct)
        refs.act1BadgeLbl:SetText(txt)
        refs.act1BadgeLbl:SetFontColor(isBoss_ and UITheme.C.gold or UITheme.C.cyan)
    end
    if refs.act1TitleLbl then
        refs.act1TitleLbl:SetText(isBoss_ and "一步登顶 · 网吧新老板" or "钥匙交接 · 网吧管理员")
    end
    if refs.act1SubLbl then
        refs.act1SubLbl:SetText(isBoss_ and "钥匙落掌，全店今后由你做主" or "接管日常经营，迈向独资老板")
    end
    -- 填充第 2 幕指标与继承资产池
    if refs.act2RoleLbl then
        refs.act2RoleLbl:SetText(isBoss_
            and string.format("网吧老板 %d%%", pct)
            or string.format("管理员 %d%%", pct))
        refs.act2RoleLbl:SetFontColor(isBoss_ and UITheme.C.gold or UITheme.C.cyan)
    end
    if refs.metricVals[1] then refs.metricVals[1]:SetText(string.format("第 %d 天", day)) end
    if refs.metricSubs[1] then refs.metricSubs[1]:SetText("上位耗时") end
    if refs.metricVals[2] then refs.metricVals[2]:SetText(string.format("持股 %d%%", pct)) end
    if refs.metricSubs[2] then
        refs.metricSubs[2]:SetText((pct >= 100) and "独资0抽成" or string.format("老王抽%d%%", cutPct))
    end
    if refs.metricVals[3] then refs.metricVals[3]:SetText(string.format("★ %.2f", rep)) end
    if refs.metricSubs[3] then refs.metricSubs[3]:SetText("初始口碑") end
    if refs.financeNoteLbl then
        local company = math.floor(tonumber(p2.companyCash) or 0)
        local personal = math.floor(tonumber(s.cash) or 0)
        refs.financeNoteLbl:SetText(string.format("公账 %s · 个人 %s · 两账独立", fmtCash(company), fmtCash(personal)))
    end

    local items = collectLegacyItems(s)
    for r = 1, 3 do
        local rowUsed = false
        for c = 1, 2 do
            local idx = (r - 1) * 2 + c
            local slot = refs.slots[idx]
            local it = items[idx]
            if it then
                rowUsed = true
                setVis(slot.card, true)
                slot.icon:SetSource(it.icon)
                slot.title:SetText(it.title)
                slot.sub:SetText(it.sub)
                slot.bgNormal:SetVisible(not it.highlight)
                slot.bgGold:SetVisible(it.highlight)
                slot.title:SetFontColor(it.highlight and UITheme.C.gold or UITheme.C.white)
            else
                setVis(slot.card, false)
            end
        end
        setVis(refs.slotRows[r], rowUsed)
    end

    -- 重置状态机
    isOpen_       = true
    stage_        = "fade_in"
    totalT_       = 0
    stageT_       = 0
    act1Age_      = 0
    chimePlayed_  = false
    swapped_      = false
    dimAlpha_     = 0
    curtainAlpha_ = 1.0
    burst_        = {}

    setVis(act1TopWrap_, true)
    setVis(act1BotWrap_, true)
    setVis(act2Wrap_, false)
    act1TopWrap_:SetStyle({ opacity = 0.0 })
    act1BotWrap_:SetStyle({ opacity = 0.0 })
    syncAct1Buttons()
    overlay_:SetVisible(true)

    Audio.Play("wb_riser")
    print(string.format("[Phase2Transition] start ceremony day=%d pct=%d boss=%s legacies=%d",
        day, pct, tostring(isBoss_), #items))
end

function Phase2TransitionOverlay.Update(dt)
    if not isOpen_ then return end
    local step = math.min(math.max(dt or 0, 0), 0.05)
    totalT_ = totalT_ + step
    stageT_ = stageT_ + step

    -- 更新氛围上浮粒子
    for i = 1, #ambient_ do
        local p = ambient_[i]
        p.ny = p.ny - p.spd * step
        if p.ny < -0.04 then
            p.ny = 1.04
        end
    end

    -- 更新爆发彩带粒子
    for i = 1, #burst_ do
        local b = burst_[i]
        if b.t < b.life then
            b.t = b.t + step
            b.x = b.x + (b.vx / 390) * step
            b.y = b.y + (b.vy / 680) * step
            b.vy = b.vy + 220 * step
        end
    end

    -- 第 1 幕延迟主音效
    if not chimePlayed_ and act1Age_ >= T_ACT1_CHIME then
        chimePlayed_ = true
        Audio.Play(isBoss_ and "wb_mythic" or "sfx_victory")
        Audio.Vibrate("long")
    end

    if stage_ == "fade_in" then
        act1Age_ = act1Age_ + step
        local p = smoothstep(stageT_ / T_FADE_IN)
        curtainAlpha_ = 1.0 - p
        if act1TopWrap_ then act1TopWrap_:SetStyle({ opacity = p }) end
        if act1BotWrap_ then act1BotWrap_:SetStyle({ opacity = p }) end
        syncAct1Buttons()
        if stageT_ >= T_FADE_IN then
            stage_ = "act1_cg"
            stageT_ = 0
            curtainAlpha_ = 0
            if act1TopWrap_ then act1TopWrap_:SetStyle({ opacity = 1.0 }) end
            if act1BotWrap_ then act1BotWrap_:SetStyle({ opacity = 1.0 }) end
        end
    elseif stage_ == "act1_cg" then
        act1Age_ = act1Age_ + step
        syncAct1Buttons()
    elseif stage_ == "act2_handover" then
        local p = smoothstep(stageT_ / 0.32)
        dimAlpha_ = 0.68 * p
        if act2Wrap_ then act2Wrap_:SetStyle({ opacity = p }) end
        local unlocked = (stageT_ >= T_ACT2_LOCK)
        if refs.act2EnterBtn then
            refs.act2EnterBtn:SetBtnDisabled(not unlocked)
            refs.act2EnterBtn:SetStyle({ opacity = unlocked and 1.0 or 0.72 })
        end
    elseif stage_ == "fade_out" then
        if stageT_ < T_SWAP_AT then
            local p = smoothstep(stageT_ / T_SWAP_AT)
            curtainAlpha_ = p
            if act2Wrap_ then act2Wrap_:SetStyle({ opacity = 1.0 - p }) end
        else
            if not swapped_ then
                swapped_ = true
                dimAlpha_ = 0
                setVis(act1TopWrap_, false)
                setVis(act1BotWrap_, false)
                setVis(act2Wrap_, false)
                if onMidpointSwap_ then
                    local cb = onMidpointSwap_
                    cb()
                end
            end
            local u = (stageT_ - T_SWAP_AT) / (T_FADE_OUT - T_SWAP_AT)
            curtainAlpha_ = 1.0 - smoothstep(u)
            if stageT_ >= T_FADE_OUT then
                isOpen_ = false
                stage_ = "idle"
                curtainAlpha_ = 0
                dimAlpha_ = 0
                if overlay_ then overlay_:SetVisible(false) end
                local done = onFinish_
                onMidpointSwap_ = nil
                onFinish_ = nil
                print("[Phase2Transition] ceremony finished")
                if done then done() end
            end
        end
    end
end

function Phase2TransitionOverlay.IsOpen()
    return isOpen_
end

function Phase2TransitionOverlay.GetStage()
    return stage_
end

function Phase2TransitionOverlay.AdvanceForTest()
    if not isOpen_ then return false end
    if stage_ == "fade_in" or stage_ == "act1_cg" then
        act1Age_ = math.max(act1Age_, T_ACT1_LOCK + 0.1)
        enterAct2()
        return true
    elseif stage_ == "act2_handover" then
        stageT_ = math.max(stageT_, T_ACT2_LOCK + 0.1)
        beginFadeOut()
        return true
    end
    return false
end

function Phase2TransitionOverlay.Close()
    isOpen_ = false
    stage_ = "idle"
    totalT_ = 0
    stageT_ = 0
    act1Age_ = 0
    chimePlayed_ = false
    swapped_ = false
    dimAlpha_ = 0
    curtainAlpha_ = 0
    burst_ = {}
    onMidpointSwap_ = nil
    onFinish_ = nil
    if overlay_ then overlay_:SetVisible(false) end
end

return Phase2TransitionOverlay
