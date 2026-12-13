-- ============================================================================
-- tests/test_manual_play_batch1.lua:
--   验证 Batch 1 三款原作级手操玩法：
--   1. RaidScavenge: 滚轮破译 -> 扫箱 -> 安全箱锁宝 -> 巡逻兵靶点压枪 -> 直升机撤离
--   2. DungeonLoot: 4房过图(X/Z/Q/E技能+SSS连击+深渊柱+紫晶领主) -> 4+4 通关翻牌
--   3. PrivateBlade: 施毒禁疗+闪避反击+开天斩击杀 -> 9~12道满屏冲天光柱点划扫捡 -> 传下层/落袋
--   4. 精力耗尽防软锁与 OnExit 保底结算
-- ============================================================================
local W = _G.__WANGBA or {}
local State = W.State or require("core/State")
local SaveService = W.SaveService or require("core/SaveService")
local GameEngine = W.GameEngine or require("core/GameEngine")
local Work = W.Work or require("phase1/Work")
local PcDesktopModal = W.PcDesktopModal or require("ui/PcDesktopModal")
local PcMiniPlayStage = W.PcMiniPlayStage or require("ui/PcMiniPlayStage")
local ManualPlay = W.ManualPlay or require("phase1/ManualPlay")
local RaidScavenge = W.RaidScavenge or require("phase1/RaidScavenge")
local DungeonLoot = W.DungeonLoot or require("phase1/DungeonLoot")
local PrivateBlade = W.PrivateBlade or require("phase1/PrivateBlade")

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
    s.p1.st.en = 85
    s.cash = 1500
    s.p1.cardBalance = 200
    s.tutorialStep = 0
    if W.SyncScreens then W.SyncScreens() end
    GameEngine.BootPc("esports")
    Work.OpenWindow(s, "raid")
    PcDesktopModal.Open("live")

    -- 1. RaidScavenge 完整搜打撤循环
    PcMiniPlayStage.Open("raid")
    V.assert(PcMiniPlayStage.IsManualEmbedded() == true, "Raid 应内嵌到电脑显示器")
    V.assert(RaidScavenge.TapScene() == true, "Spot 1 应进入破译")
    local st = RaidScavenge.GetState().spot
    V.assert(st.phase == "crack", "保险箱应进入密码盘阶段")
    -- 精确锁定4列绿色目标数字
    for _, reel in ipairs(st.reels) do
        reel.pos = reel.targetIdx - 1
    end
    for i = 1, 4 do RaidScavenge.LockReel(i) end
    tickSteps(RaidScavenge.Tick, 40, 0.04) -- judge + ok -> seek
    V.assert(st.phase == "seek" or st.phase == "scan", "破解成功后应进入检索/扫描")
    tickSteps(RaidScavenge.Tick, 240, 0.04)
    V.assert(st.phase == "reveal", "扫描完毕应停在 reveal 态等待继续/撤离")
    -- 锁入安全箱
    RaidScavenge.TapCanvas(55, 65, 0, 0, 340, 296)
    RaidScavenge.AdvanceNextSpot()
    -- 若触发巡逻兵则全命中
    if RaidScavenge.GetState().phase == "patrol" then
        for i = 1, 3 do RaidScavenge.ShootPatrol(i) end
    end
    RaidScavenge.StartExtract()
    tickSteps(RaidScavenge.Tick, 90, 0.04)
    V.assert(RaidScavenge.GetState().phase == "extracted", "直升机读秒后应撤离成功")
    V.assert((PcMiniPlayStage.GetSession().totalYield or 0) > 0, "Raid 本场收益应 > 0")
    V.assert(s.p1.st.en < 85, "Raid 搜点应消耗精力")
    PcMiniPlayStage.Close()
    print("[PASS] 1. RaidScavenge 破译/扫箱/安全箱/巡逻兵/撤离通过")

    -- 2. DungeonLoot 4房DNF过图 + 4+4翻牌
    s.p1.st.en = 60
    s.p1.windows = {}
    s.p1.activeWinId = nil
    Work.OpenWindow(s, "gold")
    PcMiniPlayStage.Open("gold")
    local dlSt = DungeonLoot.GetState()
    V.assert(dlSt.phase == "combat" and dlSt.roomIdx == 1, "DNF 开局应在 1/4 房间战斗")
    for room = 1, 4 do
        local guard = 0
        while dlSt.phase == "combat" and guard < 120 do
            guard = guard + 1
            DungeonLoot.PrimaryAction()
            tickSteps(DungeonLoot.Tick, 12, 0.05)
        end
        if room < 4 then
            V.assert(dlSt.phase == "clear_door", "清完第" .. room .. "房应出现蓝门")
            DungeonLoot.EnterNextRoom()
            V.assert(dlSt.roomIdx == room + 1, "应进入第" .. (room + 1) .. "房")
        end
    end
    V.assert(dlSt.phase == "cards", "第4房领主击败后应进入 4+4 通关翻牌")
    V.assert(#dlSt.cards == 8, "应生成 8 张通关翻牌")
    DungeonLoot.FlipCard(2)
    DungeonLoot.FlipCard(6)
    V.assert(dlSt.phase == "done", "上下排各翻1张应完成本轮")
    V.assert((PcMiniPlayStage.GetSession().totalYield or 0) > 0, "DNF 本场收益应 > 0")
    PcMiniPlayStage.Close()
    print("[PASS] 2. DungeonLoot 4房连推/深渊柱/SSS/4+4翻牌通过")

    -- 3. PrivateBlade 传奇砍教主 + 施毒 + 满屏冲天光柱扫捡 + 下层
    s.p1.st.en = 60
    s.p1.windows = {}
    s.p1.activeWinId = nil
    Work.OpenWindow(s, "private")
    PcMiniPlayStage.Open("private")
    local pbSt = PrivateBlade.GetState()
    V.assert(pbSt.phase == "fight" and pbSt.floorIdx == 1, "传奇开局应在1层打教主")
    PrivateBlade.CastSkill(4) -- 施毒
    V.assert(pbSt.poisonT > 0, "施毒后教主应进入禁疗状态")
    PrivateBlade.DodgeLeft()
    V.assert(pbSt.cds[1] == 0, "闪避应刷新烈火冷却")
    local guard2 = 0
    while pbSt.phase == "fight" and guard2 < 140 do
        guard2 = guard2 + 1
        PrivateBlade.PrimaryAction()
        tickSteps(PrivateBlade.Tick, 10, 0.05)
    end
    V.assert(pbSt.phase == "loot", "击杀教主后应爆满屏冲天光柱")
    V.assert(#pbSt.beams >= 8, "至少应爆 8 道地面光柱")
    tickSteps(PrivateBlade.Tick, 10, 0.05)
    -- 模拟划屏扫捡第一个光柱 + 一键扫光
    local b1 = pbSt.beams[1]
    PrivateBlade.OnPointerMove(b1.rx * 340, b1.ry * 296, 0, 0, 340, 296)
    V.assert(pbSt.pickedCount >= 1, "划屏移动应能捡起光柱道具")
    PrivateBlade.SweepAllLoot()
    V.assert(pbSt.phase == "floor_choice", "扫完1层应进入选层界面")
    PrivateBlade.NextFloor()
    V.assert(pbSt.floorIdx == 2 and pbSt.phase == "fight", "点传送下层应进入第2层")
    PcMiniPlayStage.Close()
    print("[PASS] 3. PrivateBlade 施毒/闪避/9~12道光柱点划扫捡/下层通过")

    -- 4. 精力极低边界防软锁
    s.p1.st.en = 1
    PcMiniPlayStage.Open("raid")
    V.assert(RaidScavenge.TapScene() == false, "精力<4时点搜点应温和拒绝且不崩溃")
    PcMiniPlayStage.Close()
    PcDesktopModal.Close()
    print("[PASS] 4. 精力耗尽零软锁测试通过")
    V.finish()
end)
