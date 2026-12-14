-- ============================================================================
-- tests/test_manual_play_all6.lua:
--   全 6 款搬砖手操长循环 + 雕花 9-slice Chrome 回归验收：
--   1. RaidScavenge: 滚轮破译 -> 扫箱 -> 安全箱 -> 巡逻兵压枪 -> 撤离
--   2. DungeonLoot: 4房过图 -> 4+4 通关翻牌
--   3. PrivateBlade: 施毒+开天斩 -> 光柱点划扫捡 -> 传下层
--   4. MobaLane: 推一塔 -> 河道惩击抢主宰 -> 拆水晶胜利 + boost订单推进
--   5. FantasyTurn: 2波回合制捉鬼 -> 长安鉴宝4件开鉴
--   6. LivePkStage: 双人连麦才艺拉票 -> 接礼 -> 双倍冲刺火箭偷塔 -> PK胜利
--   7. 精力耗尽防软锁 & OnExit 保底结算
-- ============================================================================
local W = _G.__WANGBA or {}
local SaveService = W.SaveService or require("core/SaveService")
local GameEngine = W.GameEngine or require("core/GameEngine")
local Work = W.Work or require("phase1/Work")
local MiniPlayEngine = W.MiniPlayEngine or require("phase1/MiniPlayEngine")
local PcDesktopModal = W.PcDesktopModal or require("ui/PcDesktopModal")
local PcMiniPlayStage = W.PcMiniPlayStage or require("ui/PcMiniPlayStage")
local RaidScavenge = W.RaidScavenge or require("phase1/RaidScavenge")
local DungeonLoot = W.DungeonLoot or require("phase1/DungeonLoot")
local PrivateBlade = W.PrivateBlade or require("phase1/PrivateBlade")
local MobaLane = W.MobaLane or require("phase1/MobaLane")
local FantasyTurn = W.FantasyTurn or require("phase1/FantasyTurn")
local LivePkStage = W.LivePkStage or require("phase1/LivePkStage")
local ManualPlay = W.ManualPlay or require("phase1/ManualPlay")
local Needs = W.Needs or require("phase1/Needs")

local memFs = {}
SaveService.SetMocks({
    read = function(k) return memFs[k] end,
    write = function(k, v) memFs[k] = v; return true end,
}, nil)

local function tickSteps(fn, n, dt)
    for _ = 1, n do fn(dt) end
end

V.atFrame(3, function()
    GameEngine.StartNewGame("street")
    local s = GameEngine.state
    s.p1.st.en = 95
    s.cash = 1600
    s.p1.cardBalance = 200
    s.tutorialStep = 0
    if W.SyncScreens then W.SyncScreens() end
    GameEngine.BootPc("esports")

    -- 1. 八宝粥行动 (错1位即重来 + 搜刮安全箱 + 打地鼠巡逻 + 撤离)
    Work.OpenWindow(s, "raid")
    PcDesktopModal.Open("live")
    PcMiniPlayStage.Open("raid")
    V.assert("1.1 raid embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    RaidScavenge.TapScene()
    local rs = RaidScavenge.GetState()
    if rs.spot.phase == "crack" then
        -- 验证：仅锁错第 1 列即刻重置为 fail，无需强行按完 4 列
        local r1 = rs.spot.reels[1]
        r1.pos = (r1.targetIdx % 6)
        local ok1 = RaidScavenge.LockReel(1)
        V.assert("1.1b raid wrong digit immediate fail", ok1 == false and rs.spot.crackState == "fail")
        tickSteps(RaidScavenge.Tick, 20, 0.04)
        V.assert("1.1c raid auto-resets to roll", rs.spot.crackState == "roll")
        for _, r in ipairs(rs.spot.reels) do r.pos = r.targetIdx - 1 end
        for i = 1, 4 do RaidScavenge.LockReel(i) end
        tickSteps(RaidScavenge.Tick, 35, 0.04)
    end
    tickSteps(RaidScavenge.Tick, 360, 0.04)
    V.assert("1.2 raid revealed", rs.spot.phase == "reveal")
    local cX, cY = RaidScavenge.ItemCenter(rs.spot, rs.spot.items[1], 0, 0, 320, 264)
    RaidScavenge.TapCanvas(cX, cY, 0, 0, 320, 264)
    V.assert("1.3 safebox locked", #rs.safeBox >= 1)
    -- 触发巡逻兵打地鼠小游戏：点空地必打偏，点中敌兵 5 杀通关
    rs.threat = 75
    RaidScavenge.AdvanceNextSpot()
    V.assert("1.3b raid patrol whack-a-mole entered", rs.spot.phase == "patrol" and rs.patrol ~= nil)
    local missHit = RaidScavenge.TapCanvas(10, 10, 0, 0, 320, 264)
    V.assert("1.3c patrol empty tap misses", missHit == false and (rs.patrol.kills or 0) == 0)
    local pk = 0
    while rs.spot.phase == "patrol" and pk < 20 do
        pk = pk + 1
        local hitDone = false
        for _, sl in ipairs(rs.patrol.slots or {}) do
            if sl.active then
                local ex, ey = 320 * sl.rx, 264 * sl.ry - 8
                hitDone = RaidScavenge.TapCanvas(ex, ey, 0, 0, 320, 264)
                break
            end
        end
        if not hitDone then tickSteps(RaidScavenge.Tick, 10, 0.05) end
    end
    V.assert("1.3d patrol cleared to next spot", rs.spot.phase == "idle" and rs.patrol == nil)
    RaidScavenge.StartExtract()
    tickSteps(RaidScavenge.Tick, 160, 0.04)
    V.assert("1.4 raid extracted", rs.phase == "extracted")
    PcMiniPlayStage.Close()
    print("[PASS] 1. RaidScavenge passed")

    -- 2. 毒奶粉·搬砖记 (5房过图 + 4+4 翻牌)
    s.p1.st.en = 95
    Work.OpenWindow(s, "gold")
    PcMiniPlayStage.Open("gold")
    local ds = DungeonLoot.GetState()
    for r = 1, 5 do
        local g = 0
        while ds.phase == "combat" and g < 220 do
            g = g + 1; DungeonLoot.PrimaryAction(); tickSteps(DungeonLoot.Tick, 10, 0.05)
        end
        if r < 5 then DungeonLoot.EnterNextRoom() end
    end
    V.assert("2.1 dnf cards phase", ds.phase == "cards")
    DungeonLoot.FlipCard(1)
    DungeonLoot.FlipCard(5)
    V.assert("2.2 dnf cards done", ds.phase == "done")
    PcMiniPlayStage.Close()
    print("[PASS] 2. DungeonLoot passed")

    -- 3. 一刀999·贪玩
    s.p1.st.en = 95
    Work.OpenWindow(s, "private")
    PcMiniPlayStage.Open("private")
    local ps = PrivateBlade.GetState()
    PrivateBlade.CastSkill(4)
    V.assert("3.1 legend poison active", ps.poisonT > 0)
    local g = 0
    while ps.phase == "fight" and g < 240 do
        g = g + 1; PrivateBlade.PrimaryAction(); tickSteps(PrivateBlade.Tick, 12, 0.05)
    end
    V.assert("3.2 legend pillars phase", ps.phase == "loot" and #ps.beams >= 8)
    PrivateBlade.SweepAllLoot()
    V.assert("3.3 legend floor_choice", ps.phase == "floor_choice")
    PcMiniPlayStage.Close()
    print("[PASS] 3. PrivateBlade passed")

    -- 4. 农药峡谷 (MobaLane 4段: 一塔 -> 暴君 -> 主宰 -> 水晶 + boost订单推进)
    s.p1.st.en = 95
    Work.OpenWindow(s, "boost")
    local bw = MiniPlayEngine.FindActiveBoostWindow(s)
    local startSlices = (bw and bw.boostLeft) or 2
    PcMiniPlayStage.Open("boost")
    local ms = MobaLane.GetState()
    V.assert("4.1 moba embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    -- Clear stage 1 -> stage 2 (Tyrant) -> stage 3 (River Dragon)
    local mg = 0
    while ms.stageIdx < 3 and mg < 280 do
        mg = mg + 1; MobaLane.PrimaryAction(); tickSteps(MobaLane.Tick, 12, 0.05)
    end
    V.assert("4.2 moba reached dragon stage", ms.stageIdx == 3)
    -- Whittle Dragon below 35% and cast Smite
    for _, e in ipairs(ms.enemies) do
        if e.kind == "dragon" then e.hp = math.floor(e.maxHp * 0.25) end
    end
    ms.cds[4] = 0
    MobaLane.CastSkill(4)
    V.assert("4.3 moba smite stole dragon", ms.dragonStolen == true and ms.dragonBuff == true)
    -- Finish stage 3 & stage 4 Crystal
    mg = 0
    while ms.phase ~= "victory" and mg < 400 do
        mg = mg + 1; MobaLane.PrimaryAction(); tickSteps(MobaLane.Tick, 12, 0.05)
    end
    V.assert("4.4 moba crystal destroyed victory", ms.phase == "victory")
    if bw then
        V.assert("4.5 boost order advanced", (bw.boostLeft or 0) < startSlices or bw._done == true)
    end
    PcMiniPlayStage.Close()
    print("[PASS] 4. MobaLane passed")

    -- 5. 梦幻东游 (FantasyTurn 3波捉鬼 -> 长安4件鉴宝)
    s.p1.st.en = 95
    local cashBeforeMh = s.cash
    Work.OpenWindow(s, "account")
    PcMiniPlayStage.Open("account")
    local fs = FantasyTurn.GetState()
    V.assert("5.1 mhxy embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    local fg = 0
    while (fs.phase == "wave1" or fs.phase == "wave2" or fs.phase == "wave3" or fs.phase == "enemy_turn") and fg < 420 do
        fg = fg + 1
        if fs.phase == "enemy_turn" then
            tickSteps(FantasyTurn.Tick, 18, 0.05)
        else
            FantasyTurn.PrimaryAction()
            tickSteps(FantasyTurn.Tick, 18, 0.05)
        end
    end
    V.assert("5.2 mhxy reached forge", fs.phase == "forge")
    for k = 1, 4 do
        FantasyTurn.AppraiseSlot(k)
        tickSteps(FantasyTurn.Tick, 15, 0.05)
    end
    V.assert("5.3 mhxy forge done", fs.phase == "done")
    V.assert("5.4 mhxy cash gained", s.cash > cashBeforeMh)
    PcMiniPlayStage.Close()
    print("[PASS] 5. FantasyTurn passed")

    -- 6. 暖心连麦 (LivePkStage 3轮才艺表演 -> 16秒双倍冲刺火箭偷塔 -> PK结算)
    s.p1.st.en = 95
    local fansBefore = s.p1.companionFans or 0
    Work.OpenWindow(s, "companion")
    PcMiniPlayStage.Open("companion")
    local ls = LivePkStage.GetState()
    V.assert("6.1 companion embedded", PcMiniPlayStage.IsManualEmbedded() == true)
    LivePkStage.PickTalent(2)
    V.assert("6.2 companion mult raised & performCd active", ls.mult >= 2 and ls.performCd > 0 and LivePkStage.PickTalent(1) == false)
    tickSteps(LivePkStage.Tick, 55, 0.05)
    LivePkStage.PickTalent(3)
    tickSteps(LivePkStage.Tick, 55, 0.05)
    LivePkStage.PickTalent(1)
    V.assert("6.3 companion sprint_pk", ls.phase == "sprint_pk")
    local lg = 0
    while ls.phase == "sprint_pk" and lg < 400 do
        lg = lg + 1
        LivePkStage.HypeRocket()
        tickSteps(LivePkStage.Tick, 20, 0.05)
    end
    V.assert("6.4 companion pk done & won", ls.phase == "done" and ls.ourScore >= ls.rivalScore)
    V.assert("6.5 companion fans gained", (s.p1.companionFans or 0) > fansBefore)
    PcMiniPlayStage.Close()
    print("[PASS] 6. LivePkStage passed")

    -- 7. 精力见底缓冲机制 & 截图一未开机防穿透回归
    s.p1.st.en = 95
    Work.OpenWindow(s, "gold")
    PcMiniPlayStage.Open("gold")
    -- 先打入精力=2 后清完第 1 间房：应触发缓冲但不断电，允许打完本局
    s.p1.st.en = 2
    local d7 = DungeonLoot.GetState()
    local g7 = 0
    while d7.phase == "combat" and g7 < 220 do
        g7 = g7 + 1; DungeonLoot.PrimaryAction(); tickSteps(DungeonLoot.Tick, 10, 0.05)
    end
    DungeonLoot.EnterNextRoom()
    V.assert("7.1 grace keeps pcOnline mid-round", ManualPlay.IsExhaustedGrace() == true and s.p1.pcOnline == true)
    V.assert("7.2 slice step defers collapse while active", ManualPlay.IsInActiveRound() == true)
    Needs.StepSlice(s, GameEngine.rng)
    V.assert("7.3 deferred collapse keeps pcOnline until close", s.p1.pcOnline == true and s.p1.mustRest == false)
    V.assert("7.4 cannot start new content under grace", ManualPlay.CanStartNewContent(s, 2) == false)
    PcMiniPlayStage.Close()
    V.assert("7.5 close triggers collapse & powers off PC", s.p1.pcOnline == false and s.p1.mustRest == true and PcMiniPlayStage.IsManualEmbedded() == false)
    -- 睡眠回满精力但未开机：打开桌面面板必须停在开机锁屏，绝不能残留手操条
    s.p1.sleeping = false
    s.p1.mustRest = false
    s.p1.st.en = 95
    PcDesktopModal.Open("live")
    V.assert("7.6 unbooted PC blocks manual embed", s.p1.pcOnline == false and PcMiniPlayStage.IsManualEmbedded() == false)
    PcDesktopModal.Close()
    print("[PASS] 7. Grace buffer & lockscreen guard passed")

    V.finish()
end)
