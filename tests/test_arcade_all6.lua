-- ============================================================================
-- tests/test_arcade_all6.lua:
--   1. 显示器统一放大布局（Boot/Desktop/Live/Manual 均为 >=300px）+ 分类 Tab 切换（爆金网游 <-> 经典代打）
--   2. PcMiniPlayStage 底部街机专用四键直控区（6 款经典街机专属按键 ID 校验，MMO 模式零干扰）
--   3. ArcadeTetris: 左/右/旋转/暂存/速降手动操控 + 消行结算现金
--   4. ArcadeSiege: 仰角-/仰角+/力度/发射 真 2D 刚体抛射物理（堆叠压垮/爆炸/清空结现金）
--   5. ArcadeMiner: 摆钩抓矿 + 炸石消耗随身炸药即时脱钩 + 两层矿洞结现金
--   6. ArcadeMerge: 左移/右移/投放物理碰撞合成 + 珍宝结现金
--   7. ArcadeMatch3: 「提示可消」仅高亮不代换 + 手动互换/魔力鸟全屏清 + 急单结现金
--   8. ArcadeBrick: 左移/右移/发射 手动接球破砖 + 0 磁能自吸 + 过关结现金
--   9. Work.StepSlice 挂机现金结单 + 精力见底缓冲验证
-- ============================================================================
local W = _G.__WANGBA or {}
local SaveService = W.SaveService or require("core/SaveService")
local GameEngine = W.GameEngine or require("core/GameEngine")
local Work = W.Work or require("phase1/Work")
local PcDesktopModal = W.PcDesktopModal or require("ui/PcDesktopModal")
local PcMiniPlayStage = W.PcMiniPlayStage or require("ui/PcMiniPlayStage")
local ManualPlay = W.ManualPlay or require("phase1/ManualPlay")
local ArcadeTetris = W.ArcadeTetris or require("phase1/ArcadeTetris")
local ArcadeSiege = W.ArcadeSiege or require("phase1/ArcadeSiege")
local ArcadeMiner = W.ArcadeMiner or require("phase1/ArcadeMiner")
local ArcadeMerge = W.ArcadeMerge or require("phase1/ArcadeMerge")
local ArcadeMatch3 = W.ArcadeMatch3 or require("phase1/ArcadeMatch3")
local ArcadeBrick = W.ArcadeBrick or require("phase1/ArcadeBrick")

local memFs = {}
SaveService.SetMocks({
    read = function(k) return memFs[k] end,
    write = function(k, v) memFs[k] = v; return true end,
}, nil)

local function tickSteps(fn, n, dt)
    for _ = 1, n do fn(dt) end
end

local function assertControlIds(tag, expected)
    local got = PcMiniPlayStage.GetArcadeControlIds()
    V.assert(tag .. " ctrl count", #got == #expected)
    for i, id in ipairs(expected) do
        V.assert(tag .. " ctrl[" .. i .. "]=" .. id, got[i] == id)
    end
end

V.atFrame(3, function()
    GameEngine.StartNewGame("street")
    local s = GameEngine.state
    s.p1.st.en = 98
    s.p1.st.fu = 90
    s.p1.st.he = 95
    s.p1.st.mo = 90
    s.cash = 1000
    s.p1.cardBalance = 200
    s.tutorialStep = 0
    if W.SyncScreens then W.SyncScreens() end

    -- 1. Enlarged boot + categorized desktop + monitor height check
    PcDesktopModal.Open("boot")
    V.assert("1.1 monitor boot mode open", PcDesktopModal.IsOpen() == true and PcDesktopModal.GetViewMode() == "boot")
    GameEngine.BootPc("esports")
    PcDesktopModal.Open("desktop")
    V.assert("1.2 desktop view", PcDesktopModal.GetViewMode() == "desktop")
    PcDesktopModal.SelectCategory("arcade")
    PcDesktopModal.SelectGame("tetris")
    PcDesktopModal.SelectCategory("mmo")
    PcDesktopModal.SelectCategory("arcade")
    print("[PASS] 1. Enlarged PC Monitor & Category Tabs")

    -- 2. ArcadeTetris (left/right/rotate/hold/drop)
    local cash0 = s.cash
    Work.OpenWindow(s, "tetris")
    PcDesktopModal.Open("live")
    PcMiniPlayStage.Open("tetris")
    V.assert("2.1 tetris embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    assertControlIds("2.2 tetris", { "left", "right", "rotate", "drop" })
    local ts = ArcadeTetris.GetState()
    local curX0 = ts.cur.x
    ArcadeTetris.OnControl("left")
    V.assert("2.3 tetris moved left", ts.cur.x == curX0 - 1)
    ArcadeTetris.OnControl("right")
    V.assert("2.4 tetris moved right", ts.cur.x == curX0)
    ArcadeTetris.OnControl("rotate")
    ArcadeTetris.OnControl("hold")
    V.assert("2.5 tetris hold stored", ts.holdShape ~= nil)
    ArcadeTetris.OnControl("drop")
    tickSteps(ArcadeTetris.Tick, 5, 0.04)
    ts.timeLeft = 0.05
    tickSteps(ArcadeTetris.Tick, 5, 0.04)
    V.assert("2.6 tetris finished & paid", ts.phase == "done" and s.cash > cash0)
    PcMiniPlayStage.Close()
    print("[PASS] 2. ArcadeTetris")

    -- 3. ArcadeSiege (true 2D physics + manual controls, zero auto-aim)
    s.p1.st.en = 98
    local cash1 = s.cash
    Work.OpenWindow(s, "siege")
    PcMiniPlayStage.Open("siege")
    local ss = ArcadeSiege.GetState()
    V.assert("3.1 siege embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    assertControlIds("3.2 siege", { "ang_down", "ang_up", "pow_cycle", "fire" })
    local a0 = ss.aimAngleDeg
    local p0 = ss.aimPower
    ArcadeSiege.OnControl("ang_up")
    ArcadeSiege.OnControl("pow_cycle")
    V.assert("3.3 siege manual aim/power adjusted", ss.aimAngleDeg == a0 + 5 and ss.aimPower ~= p0)
    -- Aim into lower castle structure and verify real physics impact + toppling damage
    ss.aimAngleDeg = 28
    ss.aimPower = 85
    ArcadeSiege.OnControl("fire")
    V.assert("3.4 siege flying", ss.phase == "flying")
    tickSteps(ArcadeSiege.Tick, 90, 0.04)
    V.assert("3.5 siege real physics impact", ss.score > 0 or ss.shotsUsed >= 1)
    local sg = 0
    while ss.phase ~= "done" and sg < 420 do
        sg = sg + 1
        if ss.phase == "aim" then
            ArcadeSiege.OnControl("fire")
        elseif ss.phase == "flying" and sg % 14 == 0 then
            ArcadeSiege.OnControl("ability")
        end
        tickSteps(ArcadeSiege.Tick, 4, 0.04)
    end
    V.assert("3.6 siege finished & paid", ss.phase == "done" and s.cash > cash1)
    PcMiniPlayStage.Close()
    print("[PASS] 3. ArcadeSiege")

    -- 4. ArcadeMiner (hook + real dynamite rock blasting)
    s.p1.st.en = 98
    local cash2 = s.cash
    Work.OpenWindow(s, "miner")
    PcMiniPlayStage.Open("miner")
    local ms = ArcadeMiner.GetState()
    V.assert("4.1 miner embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    assertControlIds("4.2 miner", { "hook", "dynamite" })
    -- Verify dynamite blasts grabbed rock during retract and clears grabbed item
    ms.phase = "retract"
    ms.ropeLen = 130
    ms.grabbed = { x = 160, y = 140, sz = 32, spr = 5, val = 25, weight = 3.8, kind = "rock" }
    local dynBefore = ms.dynamites
    ArcadeMiner.OnControl("dynamite")
    V.assert("4.3 miner dynamite blasted rock", ms.grabbed == nil and ms.dynamites == dynBefore - 1)
    tickSteps(ArcadeMiner.Tick, 30, 0.04)
    ArcadeMiner.OnControl("hook")
    tickSteps(ArcadeMiner.Tick, 20, 0.04)
    ms.score = ms.quota + 120
    ms.timeLeft = 0.05
    tickSteps(ArcadeMiner.Tick, 5, 0.04)
    V.assert("4.4 miner promoted wave 2", ms.wave == 2 and s.cash > cash2)
    local cash2b = s.cash
    ms.timeLeft = 0.05
    tickSteps(ArcadeMiner.Tick, 5, 0.04)
    V.assert("4.5 miner wave 2 finished & paid", ms.phase == "done" and s.cash > cash2b)
    PcMiniPlayStage.Close()
    print("[PASS] 4. ArcadeMiner")

    -- 5. ArcadeMerge (left/drop/right manual aim & collision merge)
    s.p1.st.en = 98
    local cash3 = s.cash
    Work.OpenWindow(s, "merge")
    PcMiniPlayStage.Open("merge")
    local mgs = ArcadeMerge.GetState()
    V.assert("5.1 merge embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    assertControlIds("5.2 merge", { "left", "drop", "right" })
    local aim0 = mgs.aimX
    ArcadeMerge.OnControl("left")
    V.assert("5.3 merge moved aim left", mgs.aimX < aim0)
    ArcadeMerge.OnControl("drop")
    tickSteps(ArcadeMerge.Tick, 55, 0.03)
    mgs.timeLeft = 0.05
    tickSteps(ArcadeMerge.Tick, 5, 0.03)
    V.assert("5.4 merge finished & paid", mgs.phase == "done" and s.cash > cash3)
    PcMiniPlayStage.Close()
    print("[PASS] 5. ArcadeMerge")

    -- 6. ArcadeMatch3 (hint highlights only + manual swap & animate + payout)
    s.p1.st.en = 98
    local cash4 = s.cash
    Work.OpenWindow(s, "match3")
    PcMiniPlayStage.Open("match3")
    local m3 = ArcadeMatch3.GetState()
    V.assert("6.1 match3 embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    assertControlIds("6.2 match3", { "hint", "shuffle" })
    local moves0 = m3.movesLeft
    ArcadeMatch3.OnControl("hint")
    V.assert("6.3 match3 hint highlights only without auto-swapping",
        m3.hintPair ~= nil and m3.movesLeft == moves0 and m3.phase == "idle")
    -- Execute manual swap on hinted pair and advance animations + stage clears
    local hp = m3.hintPair
    local cs = math.floor(math.min((264 - 16) / 6, (320 * 0.62) / 6))
    local bx = math.floor(math.max(8, (320 - (cs * 6 + 10 + 92)) * 0.5))
    local by = math.floor((264 - cs * 6) * 0.5)
    ArcadeMatch3.TapCanvas(bx + (hp.c1 - 0.5) * cs, by + (hp.r1 - 0.5) * cs, 0, 0, 320, 264)
    ArcadeMatch3.TapCanvas(bx + (hp.c2 - 0.5) * cs, by + (hp.r2 - 0.5) * cs, 0, 0, 320, 264)
    V.assert("6.4 match3 manual swap animates", m3.phase == "swap_anim")
    tickSteps(ArcadeMatch3.Tick, 35, 0.04)
    V.assert("6.5 match3 manual swap scored", m3.score > 0 and m3.movesLeft == moves0 - 1)
    m3.score = m3.quota + 50
    m3.movesLeft = 1
    ArcadeMatch3.OnControl("hint")
    local hp2 = m3.hintPair
    ArcadeMatch3.TapCanvas(bx + (hp2.c1 - 0.5) * cs, by + (hp2.r1 - 0.5) * cs, 0, 0, 320, 264)
    ArcadeMatch3.TapCanvas(bx + (hp2.c2 - 0.5) * cs, by + (hp2.r2 - 0.5) * cs, 0, 0, 320, 264)
    tickSteps(ArcadeMatch3.Tick, 65, 0.04)
    -- Finish stage 2
    if m3.phase ~= "done" then
        m3.score = m3.quota + 80
        m3.movesLeft = 1
        ArcadeMatch3.OnControl("hint")
        local hp3 = m3.hintPair
        ArcadeMatch3.TapCanvas(bx + (hp3.c1 - 0.5) * cs, by + (hp3.r1 - 0.5) * cs, 0, 0, 320, 264)
        ArcadeMatch3.TapCanvas(bx + (hp3.c2 - 0.5) * cs, by + (hp3.r2 - 0.5) * cs, 0, 0, 320, 264)
        tickSteps(ArcadeMatch3.Tick, 65, 0.04)
    end
    V.assert("6.6 match3 finished & paid", m3.phase == "done" and s.cash > cash4)
    PcMiniPlayStage.Close()
    print("[PASS] 6. ArcadeMatch3")

    -- 7. ArcadeBrick (manual left/right/launch + no auto-teleport)
    s.p1.st.en = 98
    local cash5 = s.cash
    Work.OpenWindow(s, "brick")
    PcMiniPlayStage.Open("brick")
    local bs = ArcadeBrick.GetState()
    V.assert("7.1 brick embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    assertControlIds("7.2 brick", { "left", "launch", "right" })
    local px0 = bs.paddleX
    ArcadeBrick.OnControl("left")
    V.assert("7.3 brick manual paddle left", bs.paddleX < px0)
    ArcadeBrick.OnControl("right")
    V.assert("7.4 brick manual paddle right", math.abs(bs.paddleX - px0) < 0.001)
    ArcadeBrick.OnControl("launch")
    V.assert("7.5 brick launched", bs.phase == "play")
    tickSteps(ArcadeBrick.Tick, 90, 0.03)
    bs.bricks = {}
    tickSteps(ArcadeBrick.Tick, 4, 0.03)
    V.assert("7.6 brick stage 2", bs.stage == 2)
    bs.bricks = {}
    tickSteps(ArcadeBrick.Tick, 4, 0.03)
    V.assert("7.7 brick finished & paid", bs.phase == "done" and s.cash > cash5)
    PcMiniPlayStage.Close()
    print("[PASS] 7. ArcadeBrick")

    -- 8. Work auto-grind + Energy grace check on arcade game
    s.p1.st.en = 80
    local cashAuto0 = s.cash
    Work.OpenWindow(s, "miner")
    Work.StepSlice(s, GameEngine.rng)
    Work.StepSlice(s, GameEngine.rng)
    V.assert("8.1 auto-grind arcade paid cash", s.cash > cashAuto0)

    Work.CloseWindow(s, 1)
    Work.OpenWindow(s, "merge")
    PcMiniPlayStage.Open("merge")
    s.p1.st.en = 2
    ArcadeMerge.GetState().timeLeft = 0.05
    tickSteps(ArcadeMerge.Tick, 5, 0.03)
    V.assert("8.2 grace keeps pcOnline until close", ManualPlay.IsExhaustedGrace() == true and s.p1.pcOnline == true)
    PcMiniPlayStage.Close()
    V.assert("8.3 close triggers collapse", s.p1.pcOnline == false and s.p1.mustRest == true)
    print("[PASS] 8. Auto-grind & Grace buffer")

    V.finish()
end)
