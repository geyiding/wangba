-- 通过 Maker 的 --validate-test 运行，使用内存档。覆盖莉莉手绘本、旧邀约及所有回复分支。
local W=assert(_G.__WANGBA)
local G,Save,State=W.Girlfriend,W.SaveService,W.State
local Book=G.Book
local mem={}
Save.SetMocks({read=function(k) return mem[k] end,write=function(k,v) mem[k]=v;return true end},nil)
local function new()
    local s=W.GameEngine.StartNewGame("street")
    s.tutorialStep=0
    s.p1.hasEverBooted=true
    s.p1.st.en=95
    return s
end
local function check(ok,msg) V.assert(not not ok,msg) end
local function roundTrip(s)
    assert(Save.SaveLocal(s))
    return assert(Save.PeekLocal())
end

V.atFrame(10,function()
    local s=new()
    local gf=G.Ensure(s)
    local trust=gf.trust
    s.minute=18*60+59
    G.TickMinute(s)
    check(not Book.Pending(gf),"before first notice")
    s.minute=19*60
    G.TickMinute(s)
    check(Book.Pending(gf) and G.HasUnread(s) and State.runtime.pendingLilyNotice,"first notice")
    G.MarkRead(s)
    check(not G.HasUnread(s),"message read")
    assert(G.ReplyStory(s,1,1,2))
    local size=#gf.logs
    for day=1,5 do
        s.day=day
        for _,minute in ipairs({640,935,1235,1410}) do s.minute=minute; G.TickMinute(s) end
    end
    check(gf.trust==trust and not gf.activeReq and #gf.logs==size and not State.runtime.pendingLilyNotice,"no nag or expiry")
    check(not G.ReplyStory(s,1,1,1) and not G.ReplyStory(s,1,2,0),"reject replay and invalid choice")
    s=roundTrip(s)
    gf=G.Ensure(s)
    check(gf.sketchbook.current.path=="2" and not G.BeginStory(s,true),"pending reply survives disk serialization")
    check(G.ReplyStory(s,1,2,1) and gf.sketchbook.pages[1].day==5,"finish after loading")
    check(gf.trust==trust+3 and gf.totalDone==1 and State.AddDailyStat(s,"lilyDone",0)==1,"one award")
    check(not G.ReplyStory(s,1,2,1) and not G.BeginStory(s,true),"no repeat or same-day advance")
    check(G.Invite(s,nil) and gf.activeReq.byPlayer,"invite without a random notice")
    local first=gf.activeReq.id
    check(G.RespondRequest(s,false) and gf.trust==trust+3,"free cancellation")
    check(G.Invite(s,nil) and gf.activeReq.id~=first,"no repeat invitation")
    check(G.RespondRequest(s,true) and State.AddDailyStat(s,"lilyDone",0)==2 and G.CanSleepTogether(s),"companion daily and rest still reachable")
    check(not G.Invite(s,nil),"daily limit")
    G.OnSlept(s,"seat")
    size=#gf.logs
    for i=1,4 do G.OnSlept(s,"seat") end
    check(#gf.logs==size,"no repeating wake-up line")
end)

for route=1,2 do
    local s
    for n=1,16 do
        V.atFrame(15+(route-1)*20+n,function()
            if n==1 then s=new() end
            s.day=n
            local gf=G.Ensure(s)
            assert(G.BeginStory(s,false))
            local page,index,turn,options=Book.Pending(gf)
            check(page and index==n and turn==1 and #options==2,"open page "..route.."/"..n)
            if n==2 then
                local str=route==1 and "玻璃" or "头盔"
                check(gf.sketchbook.current.opening:find(str,1,true),"first page affects second")
            end
            if n==13 then
                check(options[2][1]==(route==1 and "两个人分一个蛋" or "那只歪耳机"),"private pages never displayed")
            end
            local choice=n==9 and 2 or route
            if n==8 or n==9 then
                local ok,reply=G.ReplyStory(s,n,1,3-choice)
                check(ok and reply.retry and gf.sketchbook.current.path=="" and gf.totalDone==n-1,"retry puzzle")
            end
            assert(G.ReplyStory(s,n,1,choice))
            check(not G.Invite(s,nil),"do not interrupt dialogue "..n)
            assert(G.ReplyStory(s,n,2,route))
            check(#gf.sketchbook.pages==n and not gf.sketchbook.current and gf.totalDone==n,"completed exactly once "..n)
            if n==16 then
                s=roundTrip(s)
                gf=G.Ensure(s)
                check(Book.Title(gf)==(route==1 and "灯还亮着" or "等天亮的人"),"title persisted")
                check(Book.Epilogue(gf):find(route==1 and "邻城" or "网吧",1,true),"ending follows player choice")
                local score=gf.trust
                for i=1,16 do
                    local transcript,title=Book.Transcript(gf,i)
                    check(title and #transcript>=7 and transcript[#transcript].from=="npc","archive "..i)
                end
                check(gf.totalDone==16 and gf.trust==score and not G.BeginStory(s,false),"no payout from archive")
                check(#gf.album>=8,"album milestone")
                s.day=17; s.minute=1150; G.TickMinute(s)
                check(not gf.activeReq,"quiet after last page")
                s.day=20; G.TickMinute(s)
                check(gf.activeReq and not gf.activeReq.byPlayer,"infrequent invitation after ending")
                print("QA_CHECK ending "..route.." "..Book.Epilogue(gf))
            end
        end)
    end
end

V.atFrame(55,function()
    local s=new()
    local gf=G.Ensure(s)
    gf.sketchbook=nil
    G.ForceSpawnRequest(s,"req_snack_walk")
    gf.sketchbook=nil
    s=roundTrip(s)
    gf=G.Ensure(s)
    check(gf.activeReq and not G.BeginStory(s,true),"legacy date has priority")
    check(G.RespondRequest(s,true) and G.BeginStory(s,false),"legacy date resolves then story starts")
    gf.brokenUp=true
    check(not G.ReplyStory(s,1,1,1) and not G.BeginStory(s,false),"breakup pauses book")
    gf.repair=29
    check(G.DoReconcile(s,"apology") and G.ReplyStory(s,1,1,1),"resume after reunion")
    local another=new()
    another.p1.sideStories={lily={["2"]={choice=1}}}
    assert(G.BeginStory(another,false))
    check(G.Ensure(another).sketchbook.current.opening:find("双排半糖",1,true),"references milk tea story")
    print("QA_CHECK Lily compatibility complete")
end)
