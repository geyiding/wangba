-- 受控测试入口使用内存存档。在 Maker 的 --validate-test 下运行。
local W=assert(_G.__WANGBA)
local Engine,Work,R,Stage=W.GameEngine,W.Work,W.RaidScavenge,W.PcMiniPlayStage
local Cargo=W.Cargo or require("phase1/RaidCargo")
local Story=W.Stories or require("phase1/SideStories")
local Market=W.Market or require("phase1/Market")
local Rng=require("core/Rng")
local L=W.DailyLucky
local memory={}
W.SaveService.SetMocks({read=function(k) return memory[k] end,write=function(k,v) memory[k]=v;return true end},nil)
local function expect(ok,desc)
    V.assert(not not ok,desc)
end
local function fresh()
    if Stage.IsOpen() then Stage.Close() end
    W.PcDesktopModal.Close()
    Engine.rng=Rng.New(230526)
    local s=Engine.StartNewGame("street")
    s.tutorialStep,s.cash,s.p1.cardBalance,s.p1.st.en=0,4000,300,95
    W.SyncScreens()
    assert(Engine.BootPc("esports") and Work.OpenWindow(s,"raid"))
    W.PcDesktopModal.Open("live")
    Stage.Open("raid")
    return s,R.GetState()
end

local function reveal(rs)
    R.TapScene()
    for i,reel in ipairs(rs.spot.reels) do reel.pos=reel.targetIdx-1; R.LockReel(i) end
    for i=1,25 do R.Tick(0.05) end
    expect(rs.spot.phase=="seek","crack -> seek")
    local items=rs.spot.items
    for i,it in ipairs(items) do
        if i==8 then Cargo.Roll(rs.cargo,it,"red",Engine.rng)
        else Cargo.Roll(rs.cargo,it,"gray",Engine.rng) end
    end
    for i=1,360 do R.Tick(0.05) end
    expect(rs.spot.phase=="reveal" and #rs.cargo.bag==8,"8 items held before extraction")
    local function selectItem(i)
        local x,y=R.ItemCenter(rs.spot,items[i],0,0,320,264)
        assert(R.TapCanvas(x,y,0,0,320,264))
    end
    for i=2,5 do selectItem(i) end
    selectItem(8)
    local flagged=0
    for _,it in ipairs(items) do if it.secured then flagged=flagged+1 end end
    expect(Cargo.Used(rs.safeBox)==4 and items[8].secured and flagged==3 and #rs.safeBox==3,"two-cell red replaces two low items, old locks cleared")
    expect(#rs.cargo.bag==5 and rs.cargo.lost==0,"displaced goods returned to pack")
    return items
end

V.atFrame(12,function()
    local s,rs=fresh()
    local c=rs.cargo
    expect(c.bagCap==12 and c.safeCap==4,"default capacity")
    expect(not Cargo.Upgrade(c,"safe",6) and s.cash==4000,"locked upgrade")
    s.p1.skill.raid=60
    s.cash=0
    expect(not Cargo.Upgrade(c,"bag",16),"unaffordable upgrade")
    s.cash=4000
    expect(Cargo.Upgrade(c,"bag",16) and not Cargo.Upgrade(c,"bag",16) and s.cash==3840,"double tap protected")
    expect(Cargo.Upgrade(c,"bag",24) and Cargo.Upgrade(c,"safe",6) and Cargo.Upgrade(c,"safe",9),"all upgrades")
    expect(not Cargo.Upgrade(c,"safe",9) and s.cash==1620,"upgrade cost and cap")
    local loaded=Cargo.New(W.State.Migrate(W.State.DeepCopy(s)))
    expect(loaded.safeCap==9 and loaded.bagCap==24,"upgrade persistence")
    local old=W.State.DeepCopy(s)
    old.p1.raidGear=nil
    expect(Cargo.New(W.State.Migrate(old)).bagCap==12,"legacy save")
    Stage.Close()
end)
V.atFrame(18,function()
    local s,rs=fresh()
    local before=Market.GetWallet(s,"raid")
    local items=reveal(rs)
    expect(before==Market.GetWallet(s,"raid") and #s.p1.bigRedBag==0,"no early credit")
    local coins=0
    for i=1,7 do coins=coins+items[i].amount end
    expect(R.StartExtract() and not R.StartExtract(),"extract only once")
    for i=1,96 do R.Tick(0.05) end
    local real=Market.GetWallet(s,"raid")
    expect(math.abs(real-before-math.floor(coins*13.5+0.5)/10)<0.0001,"35% to ordinary goods only")
    expect(#s.p1.bigRedBag==1 and s.p1.bigRedBag[1].name==items[8].name and rs.cargo.result.kept==8,"red identity and bag")
    local e=s.p1.bigRedBag[1]
    Stage.Close()
    expect(#s.p1.bigRedBag==1 and real==Market.GetWallet(s,"raid"),"no second payment on close")
    local wallet=s.cash
    local ok=W.ItemMarket.SellBigRed(s,e.uid)
    expect(ok and s.cash>wallet and not W.ItemMarket.SellBigRed(s,e.uid),"sell exactly once")
end)
V.atFrame(24,function()
    local s,rs=fresh()
    local items=reveal(rs)
    rs.threat,rs.hp=80,12
    R.AdvanceNextSpot()
    expect(rs.phase=="patrol" and not R.StartExtract(),"patrol cannot be skipped")
    for i=1,150 do R.Tick(0.05) end
    expect(rs.phase=="failed" and #s.p1.bigRedBag==1 and rs.cargo.result.lost==5,"defeat only keeps insured loot")
    Stage.Close()
end)
V.atFrame(30,function()
    local s,rs=fresh()
    local items=reveal(rs)
    assert(Cargo.Unlock(rs.cargo,items[8]))
    Stage.SwitchToAuto()
    expect(rs.cargo.result.reds==0 and rs.cargo.result.kept==2 and rs.cargo.result.lost==6,"switch forfeits uninsured red")
    expect(#s.p1.bigRedBag==0 and not Cargo.Finish(rs.cargo,true),"no duplicate settle")
    W.PcDesktopModal.Close()
end)

V.atFrame(36,function()
    local s=Engine.StartNewGame("street")
    for _,person in ipairs(Story.people) do
        expect(Story.Open(s,person,2)==nil,"sequel locked")
        for ch=1,2 do
            local run=assert(Story.Open(s,person,ch))
            if ch==2 then expect(run.line==person[2].intro[2],"choice carried over") end
            run.choice,run.phase=2,"ready"
            Story.Start(run,2512)
            if run.phase=="show" then
                expect(Story.Press(run,2)==nil,"wait for demo")
                Story.Tick(run,6)
            end
            Story.Tick(run,24)
            expect(run.phase=="failed" and not Story.Record(s,person,ch),"timeout has no reward")
            assert(Story.Start(run,3012))
            if run.phase=="show" then Story.Tick(run,6) end
            local function answer(correct)
                local n=Story.Expected(run)
                if not correct then n=n%3+1 end
                if run.grid then
                    for index,v in ipairs(run.grid) do if v==n then n=index;break end end
                end
                local ok=Story.Press(run,n)
                Story.Tick(run,0.5)
                return ok
            end
            answer(false);answer(false)
            expect(run.phase=="failed","mistakes fail")
            assert(Story.Start(run,4012))
            if run.phase=="show" then Story.Tick(run,6) end
            for i=1,run.n do
                if person.key=="feijie" and ch==2 and i==5 then expect(Story.Urgent(run)==1,"shift changes") end
                assert(answer(true))
            end
            expect(Story.Complete(s,run),"first reward "..person.key..ch)
            local fame=W.State.GetFame(s)
            expect(not Story.Complete(s,run),"repeat claim rejected")
            local replay=assert(Story.Open(s,person,ch))
            replay.phase,replay.choice="ending",1
            expect(not Story.Complete(s,replay) and W.State.GetFame(s)==fame and Story.Record(s,person,ch).choice==2,"replay cannot change first result")
            if ch==1 then
                expect(Story.Open(s,person,2)==nil,"wait until next day")
                s.day=s.day+1
            end
        end
    end
    local loaded=W.State.Migrate(W.State.DeepCopy(s))
    for _,p in ipairs(Story.people) do expect(Story.Record(loaded,p,2).choice==2,"sequel saved") end
    s.p1.girlfriend.brokenUp=true
    expect(Story.Open(s,Story.people[1],1)==nil,"respect breakup")
end)

V.atFrame(44,function()
    local s=Engine.StartNewGame("street")
    local dl=L.Ensure(s)
    expect(L.GrandChance(0)==0.008 and L.GrandChance(38)<1 and L.GrandChance(39)==1,"pity boundary")
    local function miss(pool,expected)
        dl.jackpotPool=pool
        dl.todayDraw={matches=0,claimed=false,prize={title="测试",cash=1}}
        expect(L.ClaimDraw(s) and not L.ClaimDraw(s) and dl.jackpotPool==expected,"pool "..pool)
    end
    miss(3000,3400);miss(14950,15000);miss(22000,22000)
    dl.lotteryPity=39
    L.PickTicket(s,{1,2,3},Engine.rng)
    s.day=s.day+1
    L.OnMorning(s,Engine.rng)
    expect(dl.todayDraw.matches==3 and dl.todayDraw.prize.cash==22000,"old jackpot honored")
    expect(L.ClaimDraw(s) and dl.lotteryPity==0 and dl.jackpotPool==3000 and s.pandian.sharePct==1,"pity reset")
    print("QA_CHECK cargo, stories, lottery completed")
end)
