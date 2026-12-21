local Cafe = require("phase2/CafeSim")
local State = require("core/State")
local Engine = require("core/GameEngine")
local Rng = require("core/Rng")
local Data = require("config/Phase2Data")
-- Run with at least 61 validation frames. One ten-day save per frame.
local frame = 1
local function sample(mode, late)
    local net, pay, empty, manual, losses, expense = 0,0,0,0,0,0
    for seed=1001,1010 do
        frame = frame + 1
        V.atFrame(frame, function()
        local rng = Rng.New(seed)
        local s = State.New()
        local p = s.p2
        s.phase, s.day, s.pandian.sharePct, p.companyCash = 2, 31, late and 100 or 30, 12000
        if late then
            for _,u in ipairs(Data.UPGRADES) do p.upgrades[u.key]=u.maxLv end
            p.reputation, p.zones.bar, p.zones.fiveStack = 4.5,true,true
        end
        if mode ~= "solo" then
            Cafe.HireStaff(s, "suwanqing_mgr")
            p.autoRestock = true
        end
        for day=1,10 do
            local start, wallet = p.companyCash, s.cash
            Cafe.StartDay(s)
            for h=10,24 do
                p.minute=h*60
                if mode == "active" and (p.barStock.drinks < 12 or p.barStock.noodles < 12 or p.barStock.meals < 8) then
                    Cafe.RestockAll(s,true)
                    manual=manual+1
                end
                Cafe.StepHour(s,rng)
                if p.barStock.drinks==0 or p.barStock.noodles==0 or p.barStock.meals==0 then empty=empty+1 end
                local bs=p.daily.bubbles
                for i=#bs,1,-1 do
                    if mode=="active" and bs[i].kind=="coin" then
                        Cafe.CollectBubble(s,bs[i].id,rng)
                        manual=manual+1
                    else
                        bs[i].ttl=bs[i].ttl-6.8
                        if bs[i].ttl<=0 then Cafe.SettleBubble(s,i) end
                    end
                end
            end
            local report=Cafe.FinishDay(s,rng)
            V.assert(p.companyCash-start==report.netProfit-report.dividendPaid and
                s.cash-wallet==report.managerPay+report.dividendPaid,"cash reconciliation "..mode..seed..":"..day)
            net=net+report.netProfit
            pay=pay+s.cash-wallet
            expense=expense+p.daily.costStock
            if p.companyCash<0 then losses=losses+1 end
        end
        if seed == 1010 then
            V.assert(losses == 0, "no overdraft "..mode)
            print(string.format("[CafeBench] %s %s net=%.1f pay=%.1f empty=%.2f clicks=%.2f overdraft=%d stock=%.1f",
                late and "late" or "early",mode,net/100,pay/100,empty/100,manual/100,losses,expense/100))
        end
        end)
    end
end
for _,late in ipairs({false,true}) do
    for _,mode in ipairs({"solo","auto","active"}) do sample(mode,late) end
end
local s=Engine.StartNewGame("street")
s.phase,s.p2.companyCash=2,10000
Cafe.HireStaff(s,"clerk_a")
Cafe.StartDay(s)
s.p2.daily.bubbles={{id=88,kind="coin",amount=100,ttl=0.04}}
Engine.Update(5,false,false)
V.assert(s.p2.daily.autoCash==85 and not Cafe.CollectBubble(s,88),"real clock collection")
local Market=require("phase1/Market")
local Work=require("phase1/Work")
local t=State.New()
Market.RollGameBooms(t)
t.market.prices.gold=0.75
t.market.goldPrice=0.75
t.market.gameBooms.gold.mul=1.30
local heat=Market.GetGameHeatSummary(t,"gold")
V.assert(heat.combinedMul<1 and heat.tone=="red" and not heat.tag:find("+",1,true),"low exchange beats boom")
t.p1.customRig,t.p1.memLoad,t.p1.hallLagActive=true,99,true
Engine.state=t
t.pandian.sharePct=9
V.assert(not Engine.BootPc(),"9% still needs a card")
local vip=State.New()
vip.dailyLucky={activeBuffs={"vip_free_net"}}
Engine.state=vip
local gross,net=State.EstimateIncomePerHour(vip)
V.assert(gross==net and Engine.BootPc() and Work.OpenWindow(vip,"gold"),"temporary free access")
Engine.state=t
t.pandian.sharePct=10
V.assert(Engine.BootPc() and Work.OpenWindow(t,"gold"),"10% free with zero balance")
t.p1.memLoad,t.p1.hallLagActive=99,true
Work.StepSlice(t,Rng.New(17),false)
V.assert(not t.p1.hallLagActive and t.p1.memLoad==0,"custom rig")
V.assert(State.FarmingMultiplier("gold",20)==1 and State.FarmingMultiplier("gold",100)==1.5
    and State.FarmingMultiplier("raid",100)==1,"skill cap")
local shop=State.New()
shop.phase,shop.p2.companyCash=2,10000
local p=shop.p2
Cafe.HireStaff(shop,"barista_c")
Cafe.ToggleAutoRestock(shop)
p.companyCash=3000
p.barStock={drinks=0,noodles=0,meals=0}
Cafe.StartDay(shop)
V.assert(p.companyCash==3000 and p.daily.costStock==0,"automatic reserve")
p.companyCash=12000
p.minute=19*60
Cafe.StepHour(shop)
V.assert(p.daily.costStock==212 and p.daily.prepaid==212 and p.daily.revBar>0,"same-hour purchase before sale")
V.assert(#Cafe.GetOpenNeeds(shop)==0,"no hypothetical complaints")
Cafe.FireStaff(shop,"barista_c")
V.assert(not p.autoRestock and not Cafe.CanAutoRestock(shop),"last restocker")
p.daily.complaints={{need="service",title="test"}}
V.assert(#Cafe.GetOpenNeeds(shop)==1,"actual complaint")
Cafe.HireStaff(shop,"suwanqing_mgr")
V.assert(#p.daily.complaints==0,"manager on hire")
local report=Cafe.FinishDay(shop)
p.stage="prep"
local balance=p.companyCash
V.assert(Cafe.FinishDay(shop)==report and p.companyCash==balance,"no prep payout")
p.barStock={drinks=30,noodles=30,meals=30}
local canBuy,cost,count,full=Cafe.RestockQuote(shop)
V.assert(full and not canBuy and count==0 and cost==0 and not Cafe.RestockAll(shop,true)
    and p.companyCash==balance,"full stock never charged")
p.expansion={esportsTeam=false}
local withoutTeam=State.EstimateP2DailyNet(shop)
p.expansion.esportsTeam=true
V.assert(State.EstimateP2DailyNet(shop)<withoutTeam and p.expansion.club==nil,"legacy wage estimate is read-only")
