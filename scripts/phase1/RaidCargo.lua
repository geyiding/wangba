-- 本局物品只存在于搜刮界面。撤离或失手时以唯一的物品引用结算，存档只保留扩容与落袋结果。
local State = require("core/State")
local Save = require("core/SaveService")
local Market = require("phase1/Market")
local ItemMarket = require("phase1/ItemMarket")
local Collection = require("phase1/Collection")
local Skills = require("phase1/Skills")
local Manual = require("phase1/ManualPlay")
local Mini = require("phase1/MiniPlayEngine")
local C = {}

local gear = {
    bag = { {12}, {16, 12, 160}, {24, 35, 580} },
    safe = { {4}, {6, 20, 360}, {9, 55, 1280} },
}
local redByArt = {
    diamond="非洲之心", gold="满改纯金条", ocean_tear="海洋之泪", medkit="复苏呼吸机",
    mandel_core="曼德尔超算核", watch="机械金表", ssd="军用加密盘", keycard="量子密钥",
    gpu="热成像仪", rifle="黑鹰匕首", doc="黑金印章", helmet="鎏金王冠",
}
local redDefs = {}
for _, def in ipairs(Collection.ITEMS) do
    if def.cat == "raid_red" then redDefs[def.name] = def end
end

local function level(s, key)
    local saved = s.p1.raidGear
    return math.min(3, math.max(1, math.floor(tonumber(saved and saved[key]) or 1)))
end

function C.New(s)
    return { owner=s, safe={}, bag={}, ground={}, lost=0, paid=0, result=nil,
        safeCap=gear.safe[level(s,"safe")][1], bagCap=gear.bag[level(s,"bag")][1] }
end

function C.Next(c,key)
    local s = c.owner
    local spec = gear[key][level(s,key)+1]
    if not spec then return nil, "已满级" end
    local skill = math.floor(s.p1.skill.raid or 5)
    if skill < spec[2] then return spec, "熟练需" .. spec[2] end
    if s.cash < spec[3] then return spec, "现金不足" end
    return spec, nil
end

function C.Upgrade(c,key,expected)
    local spec, reason = C.Next(c,key)
    if c.result or not spec or reason or spec[1] ~= expected then return false end
    local s = c.owner
    s.p1.raidGear = s.p1.raidGear or {}
    s.p1.raidGear[key] = level(s,key)+1
    c[key.."Cap"] = spec[1]
    if key=="bag" then C.Repack(c) end
    s.cash = s.cash - spec[3]
    State.RecordExpense(s,spec[3],"raid","摸金扩容")
    State.Bump(s)
    Save.MarkDirty(s)
    return true
end

function C.Used(items)
    local n = 0
    for _,it in ipairs(items) do n = n + it.size end
    return n
end

-- 最多 24 格。在容量内选总价值最高的组合，等价时优先保留原来的物品。
-- 记录选择链，避免按单格价格贪心时多扔一件大货，反而拒收更贵的小件。
local function selectItems(items,cap)
    local best={[0]={value=0}}
    local top=best[0]
    for _,it in ipairs(items) do
        local value=math.floor(it.worth*10+0.5)
        for room=cap,it.size,-1 do
            local prev=best[room-it.size]
            if prev and (not best[room] or best[room].value<prev.value+value) then
                local option={value=prev.value+value,item=it,prev=prev}
                best[room]=option
                if option.value>top.value then top=option end
            end
        end
    end
    local keep={}
    while top.item do
        keep[top.item]=true
        top=top.prev
    end
    return keep
end

-- 只补捡当前搜点的落地物资。离开后，地上剩余的件数仍计入遗失。
function C.Repack(c)
    if #c.ground==0 and C.Used(c.bag)<=c.bagCap then return end
    local items=c.bag
    c.lost=c.lost-#c.ground
    for _,it in ipairs(c.ground) do items[#items+1]=it end
    local keep=selectItems(items,c.bagCap)
    c.bag,c.ground={},{}
    for _,it in ipairs(items) do
        if keep[it] then
            it.place="bag"
            c.bag[#c.bag+1]=it
        else
            it.place="left"
            c.ground[#c.ground+1]=it
        end
    end
    c.lost=c.lost+#c.ground
end

local function remove(list,it)
    for i,v in ipairs(list) do
        if v==it then table.remove(list,i); return true end
    end
    return false
end

function C.Pick(c,it)
    if c.result or not it.revealed or it.place then return false end
    it.place,it.secured="bag",false
    c.bag[#c.bag+1]=it
    C.Repack(c)
    return it.place=="bag"
end

function C.Lock(c,it)
    if c.result or not it or not it.revealed or it.secured then return false end
    local candidates={table.unpack(c.safe)}
    candidates[#candidates+1]=it
    local keep=selectItems(candidates,c.safeCap)
    if not keep[it] then return false end
    if it.place=="left" then
        if not remove(c.ground,it) then return false end
        c.lost=c.lost-1
    elseif not remove(c.bag,it) then return false end
    for i=#c.safe,1,-1 do
        local old=c.safe[i]
        if not keep[old] then
            table.remove(c.safe,i)
            old.place,old.secured="bag",false
            c.bag[#c.bag+1]=old
        end
    end
    it.place,it.secured="safe",true
    c.safe[#c.safe+1]=it
    C.Repack(c)
    return true
end

function C.Unlock(c,it)
    if c.result or not it or not it.secured or C.Used(c.bag)+it.size>c.bagCap then return false end
    if not remove(c.safe,it) then return false end
    it.place,it.secured="bag",false
    c.bag[#c.bag+1]=it
    return true
end

function C.SecureBest(c)
    local best
    for _,it in ipairs(c.bag) do
        if (it.tier=="red" or it.tier=="gold" or it.tier=="purple") and (not best or it.worth>best.worth) then best=it end
    end
    if best then C.Lock(c,best) end
end

local share = { gray=0.11, blue=0.23, purple=0.55, gold=1.35 }
function C.Roll(c,it,tier,rng)
    it.size=it.gw*it.gh
    it.tier=tier
    local s=c.owner
    -- 仅使用原有掉落计算器取一份随熟练、行情与状态变化的价格，扫描时不入账。
    local unit=Mini.RollLoot(s,"raid",rng,true,"purple").amount
    if tier=="red" then
        local def=redDefs[redByArt[it.art] or "量子密钥"]
        it.name,it.icon,it.colId=def.name,def.icon,def.id
        it.baseVal=math.max(32,math.floor(unit*24+0.5))
        local price=ItemMarket.GetBigRedPrice(s,it)
        it.valText="约¥"..price
        it.worth=100000+price
    else
        it.amount=math.max(0.1,math.floor(unit*share[tier]*10+0.5)/10)
        it.valText=string.format("%.1f万",it.amount)
        it.worth=it.amount
    end
end

function C.Search(c,rng,cost)
    if c.result or not Manual.ChargeEnergyStep(c.owner,cost,false,true) then return nil end
    c.paid=c.paid+1
    return Mini.RollLoot(c.owner,"raid",rng,true).tier
end

function C.Finish(c,success)
    if not c or c.result or c.paid==0 then return nil end
    local s=c.owner
    local r={ gold=0.0, reds=0, kept=0, lost=c.lost+(success and 0 or #c.bag), insured=#c.safe, success=success }
    c.result=r
    local function take(list)
        for _,it in ipairs(list) do
            r.kept=r.kept+1
            if it.tier=="red" then
                ItemMarket.AddBigRed(s,it.name,it.icon,it.baseVal,it.colId)
                local col=Collection.Record(s,it.colId,it.baseVal)
                s.achievements.big_red=true
                Skills.AddStat(s,"bigReds",1)
                State.RecordBigRed(s)
                r.reds=r.reds+1
                r.name=it.name
                State.PushSurpriseCard({ header="摸金带出大红", name=it.name, tier="red", icon=it.icon,
                    estCash=ItemMarket.GetBigRedPrice(s,it), isNew=col and col.isNew, subText="已存入藏品袋" })
            else
                r.gold=r.gold+it.amount
            end
        end
    end
    take(c.safe)
    if success then take(c.bag) end
    r.gold=math.floor(r.gold*(success and 1.35 or 1)*10+0.5)/10
    if r.gold>0 then
        Market.AddCurrency(s,"raid",r.gold)
        State.RecordGoldEarned(s,"raid",r.gold)
        for _,win in ipairs(s.p1.windows or {}) do
            if win.key=="raid" then win.sessionGold=(win.sessionGold or 0)+r.gold; break end
        end
    end
    s.p1.skill.raid=math.min(100,(s.p1.skill.raid or 5)+c.paid*0.8)
    Skills.AddStat(s,"roundsDone",1)
    State.AddLog(s,string.format("%s · 带回%d件，大红%d件，摸金币+%.1f万",success and "撤离" or "安全箱保底",r.kept,r.reds,r.gold))
    State.Bump(s)
    Save.MarkDirty(s)
    return r
end

return C
