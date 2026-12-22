-- 受控测试入口使用内存存档。在 Maker 的 --validate-test 下运行。
local W=assert(_G.__WANGBA)
local Engine,Work,R,Stage=W.GameEngine,W.Work,W.RaidScavenge,W.PcMiniPlayStage
local Cargo=W.Cargo or require("phase1/RaidCargo")
local Rng=require("core/Rng")
local memory={}
W.SaveService.SetMocks({read=function(k) return memory[k] end,write=function(k,v) memory[k]=v;return true end},nil)
-- 使用实际画布坐标注入触摸。需渲染模式，至少 112 帧。
local rs,s
local function tap(rx,ry)
    local v=rs.view
    local ui=W.UI or require("urhox-libs/UI")
    local function ev()
        return {x=(rx+v.x)*ui.GetScale(),y=(ry+v.y)*ui.GetScale(),pointerType="touch",pointerId=1,isPrimary=true}
    end
    ui.HandlePointerDown(ev())
    ui.HandlePointerUp(ev())
end
V.atFrame(12,function()
    Engine.rng=Rng.New(123456)
    s=Engine.StartNewGame("street")
    s.tutorialStep,s.p1.st.en,s.p1.cardBalance=0,95,200
    s.dailyLucky=nil
    W.SyncScreens()
    assert(Engine.BootPc("esports") and Work.OpenWindow(s,"raid"))
    Engine.rng=Rng.New(814601)
    W.PcDesktopModal.Open("live")
    Stage.Open("raid")
    rs=R.GetState()
    s.cash,s.p1.skill.raid=1200,35
end)
V.atFrame(36,function()
    local v=rs.view
    print("QA_CHECK view "..v.x.."/"..v.y.."/"..v.w.."/"..v.h)
    tap(v.w*0.8,v.h*0.55)
    V.assert(rs.pack~=nil,"inventory opens with real touch")
end)
V.atFrame(49,function()
    tap(90,rs.view.h-20)
    V.assert(rs.pack and rs.pack.confirm==16 and s.cash==1200,"prompt")
end)
V.atFrame(60,function()
    tap(90,rs.view.h-20)
    V.assert(rs.cargo.bagCap==16 and s.cash==1040,"upgrade applied")
end)
V.atFrame(70,function()
    tap(rs.view.w-37,18)
    V.assert(not rs.pack and rs.phase=="idle","closed without click-through")
    assert(R.BeginScan(rs.spot))
    Cargo.Roll(rs.cargo,rs.spot.items[8],"red",Engine.rng)
    for i=1,420 do R.Tick(0.05) end
end)
V.atFrame(87,function()
    local v=rs.view
    local mx,my=R.ItemCenter(rs.spot,rs.spot.items[8],0,0,v.w,v.h)
    tap(mx,my)
    V.assert(rs.spot.items[8].secured,"large red protected by real tap")
    W.PcDesktopModal.Close(true)
    V.assert(W.PcDesktopModal.IsOpen() and not rs.cargo.result,"accidental close does not forfeit loot")
end)
V.atFrame(100,function()
    local b=R.RevealButtonRects(0,0,rs.view.w,rs.view.h).extractBtn
    tap(b.x+b.w/2,b.y+b.h/2)
    V.assert(rs.phase=="extract","real extract button")
    for i=1,110 do R.Tick(0.05) end
    V.assert(rs.phase=="extracted" and rs.cargo.result.reds>=1,"extracted with red")
    print("QA_CHECK done "..rs.phase)
end)
