local W=assert(_G.__WANGBA)
local C,L,Save,E = W.Cargo,W.DailyLucky,W.SaveService,W.GameEngine
local mem={}
Save.SetMocks({read=function(k)return mem[k] end, write=function(k,v)mem[k]=v;return true end},nil)
local function item(v,n,tag)
    return {tier="blue",size=n,worth=v,amount=v,revealed=true,name=tag}
end
V.atFrame(10,function()
    local s=E.StartNewGame("street")
    local c=C.New(s)
    c.bagCap=4
    local a,b,d,e=item(0.8,2,"large"),item(0.5,1,"cheap"),item(0.9,1,"stable"),item(0.7,1,"new")
    for _,x in ipairs({a,b,d,e}) do C.Pick(c,x) end
    V.assert(e.place=="bag" and b.place=="left" and a.place=="bag","keep the most valuable four slots without dropping two-slot item")
    print("QA_CHECK fit "..e.place.." old="..b.place)
    C.Lock(c,d)
    V.assert(C.Used(c.bag)==4 and c.lost==0 and #c.bag==3 and b.place=='bag' and d.secured,"repack after locking frees space")
    print("QA_CHECK freed used="..C.Used(c.bag).." lost="..c.lost)
    local bag=C.New(s)
    bag.bagCap=3
    local v1,v2,v3=item(1,1,"one"),item(1,2,"two"),item(3,2,"three")
    for _,x in ipairs({v1,v2,v3}) do C.Pick(bag,x) end
    V.assert(C.Used(bag.bag)==3 and v1.place=="bag" and v3.place=="bag","minimum loss on swap")
    V.assert(C.Upgrade(bag,"bag",16)==false,"skill gate")
    local full=C.New(s)
    for i=1,14 do C.Pick(full,item(i,1,"pack"..i)) end
    V.assert(#full.bag==12 and #full.ground==2 and full.lost==2,"full pack")
    s.p1.skill.raid,s.cash=20,500
    V.assert(C.Upgrade(full,"bag",16) and #full.bag==14 and full.lost==0,"upgrade fills from current spot")
    local safe=C.New(s)
    for _,v in ipairs({item(0.8,2),item(0.5,1),item(0.9,1),item(0.7,1)}) do
        assert(C.Pick(safe,v) and C.Lock(safe,v))
    end
    V.assert(#safe.safe==3 and C.Used(safe.safe)==4 and safe.bag[1].amount==0.5 and not safe.bag[1].secured,"safe picks cheapest replacement")
    local bad=item(0.2,1)
    V.assert(not C.Lock(safe,bad) and safe.lost==0,"no phantom items")
end)
V.atFrame(18,function()
    local s=E.StartNewGame("street")
    local dl=L.Ensure(s)
    dl.lotteryPity=39
    assert(L.PickTicket(s,{1,8,8},E.rng))
    s.day=s.day+1
    L.OnMorning(s,E.rng)
    assert(dl.todayDraw.matches==3)
    local prize=dl.todayDraw.prize.cash
    W.DailyMorningModal.Open(2)
    W.DailyMorningModal.SpinDraw()
    for i=1,6 do W.DailyMorningModal.Tick(0.05) end
    W.DailyMorningModal.Close()
    V.assert(not dl.todayDraw.claimed,"interrupted reveal not claimed")
    assert(Save.SaveLocal(s))
    local old=assert(Save.PeekLocal())
    old.day=old.day+1
    L.OnMorning(old,E.rng)
    local prev=old.dailyLucky.todayDraw
    print("QA_CHECK after rollover "..tostring(prev and prev.matches))
    V.assert(prev and prev.matches==3 and prev.prize.cash==prize,"unclaimed jackpot survives reload and new morning")
    V.assert(not L.PickTicket(old,{9,9,9},E.rng) and old.dailyLucky.pendingTicket==nil,"cannot overwrite outstanding ticket")
    local shares=old.pandian.sharePct
    local before=old.cash
    W.State.runtime.cashFxQueue={}
    V.assert(L.ClaimDraw(old) and not L.ClaimDraw(old) and old.pandian.sharePct==shares+1,"old jackpot can be paid once")
    V.assert(old.cash-before==prize and #W.State.runtime.cashFxQueue==1,"cash paid once")
end)

V.atFrame(24,function()
    local s=E.StartNewGame("street")
    local dl=L.Ensure(s)
    local wallet=s.cash
    dl.todayDraw={day=s.day,matches=0,prize={cash=38,title="小奖"}}
    W.State.runtime.cashFxQueue={}
    assert(L.ClaimDraw(s))
    local fx=W.State.runtime.cashFxQueue
    V.assert(#fx==1 and fx[1].amount==38 and s.cash==wallet+38,"cash animation matches one actual payment")
    V.assert(L.PickTicket(s,{5,2,0},E.rng),"next ticket available")
    s.day=s.day+1
    L.OnMorning(s,E.rng)
    V.assert(dl.todayDraw and dl.todayDraw.myDigits[2]==2 and not dl.todayDraw.claimed,"next draw after claiming old one")
end)
-- 用穷举的小背包对照单件与双格、四格混装；同一物资只出现在一个位置。
V.atFrame(29,function()
    local s=E.StartNewGame("street")
    local rng=require("core/Rng").New(2481)
    for sample=1,48 do
        local c=C.New(s)
        c.bagCap=rng:Int(4,12)
        local list={}
        for i=1,8 do
            local x=item(rng:Int(1,50)/10,2^rng:Int(0,2),i)
            list[i]=x
            C.Pick(c,x)
        end
        local best=0
        for mask=1,255 do
            local occupied,value=0,0
            for i,x in ipairs(list) do
                if mask & (1<<(i-1))~=0 then
                    occupied=occupied+x.size
                    value=value+x.worth
                end
            end
            if occupied<=c.bagCap then best=math.max(best,value) end
        end
        local value,seen=0,{}
        for _,x in ipairs(c.bag) do
            assert(not seen[x] and x.place=="bag")
            value=value+x.worth
            seen[x]=true
        end
        for _,x in ipairs(c.ground) do
            assert(not seen[x] and x.place=="left")
            seen[x]=true
        end
        V.assert(math.abs(best-value)<0.001 and C.Used(c.bag)<=c.bagCap and #c.bag+c.lost==8,"optimal carry "..sample)
    end
end)
