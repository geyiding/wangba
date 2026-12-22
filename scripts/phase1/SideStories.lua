-- 企聊短篇。只持久化已完成的篇章和第一次选择，离场不扣费，重玩不重复发奖。
local State = require("core/State")
local Save = require("core/SaveService")
local Needs = require("phase1/Needs")
local Girlfriend = require("phase1/Girlfriend")
local QQBus = require("phase1/QQBus")
local Rng = require("core/Rng")
local M = {}

M.people = {
    {key="lily", name="莉莉", game="配料记忆", portrait="Textures/ui_hd/lily/selfie_01.jpg", color="light_pink",
        {
            title="留给你的半杯", intro="夜市快收摊了。我借了台封口机，今晚我请你喝。",
            ask="上回你说都行，最后珍珠全被你挑走了。这回谁先选？",
            options={"先放你的芋圆","我想多加珍珠"},
            reply={"那就一人一勺。看我放，按这个顺序再做一杯。","抓到你了！我只示范一遍，第二杯归你。"},
            ending={"我画了两颗芋圆，一颗戴你的耳机。明天来拿画。","你看杯底，最后三颗都给你留着。明天也别忘了来。"},
        },
        {
            title="招牌上的名字",
            intro={"两颗芋圆成了店标。吧台想试卖，取个名吧。","你留着那张杯套？我跟吧台谈好了，珍珠特调今天试卖。"},
            ask="菜单只剩一行。写咱们的暗号，还是老机号？",
            options={"叫双排半糖","写上 38 号机"},
            reply={"双排半糖，两杯起做！新配方要多记一步。","那 38 号机就当我们的老位子。来，试做第一杯。"},
            ending={"有人问单排能不能买。我说当然，另一杯可以请新朋友。","38 号机的客人想续杯。我偷偷在菜单背面写了你的名字。"},
        }},
    {key="suwanqing",name="苏晚晴",game="机位速点",portrait="Textures/ui_hd/portraits/npc_suwanqing.png",color="light_blue",
        {
            title="最后一排还亮着",intro="跳闸了。后排还有人在赶毕业设计，电脑撑不了几分钟。",
            ask="你帮我核对机号，我去接备用电。咱俩从哪头开始？",
            options={"从小号往上查","从大号往下查"},
            reply={"行，我守着第一排。按机号从小到大，一个都别漏。","后门那边交给你了。按机号倒着报，我记得住。"},
            ending={"文件存上了。他说等答辩过了，请咱们吃面。","最后一台也亮了。你还记得先敲门，没吓到那姑娘。"},
        },
        {
            title="交班本的空白页",intro={"还记得那个做毕设的学生吗？他真送来了两碗面。","昨晚后排的姑娘来还充电宝，还给咱们画了张机位图。"},
            ask="老王在找人顶班。跑完巡检，这页咱俩签字。",
            options={"我从前台出发","我从后门出发"},
            reply={"九台机器，按小号到大号查。面我先替你拌了。","九台机器，从大号倒着查。别把最后一台漏了。"},
            ending={"交班本上第一次有两个名字。以后我也敢准点下班了。","你连死角都查到了。店里的备用钥匙，往后你也拿一把。"},
        }},
    {key="feijie",name="飞姐",game="急单分拣",portrait="Textures/ui_hd/portraits/npc_feijie.png",color="light_green",
        {
            title="群里炸了锅",intro="两张单，十个人抢。居然有人把撤单也接了！",
            ask="我去回老板。你帮我分单，哪队接急单？",
            options={"阿飞队接急单","老周队接急单"},
            reply={"行，普通单给老周。撤单退回，别让人白忙。","好，普通单给阿飞。看到撤单就退回。"},
            ending={"阿飞刚回了个收到。他第一次没在群里催我结账。","老周居然把尾款分给了新人。这队没看错。"},
        },
        {
            title="零点换班",intro={"阿飞想带新人跑一晚，你上次派给他的单全打完了。","老周带着新人来值夜班了，说这回要自己带队。"},
            ask="两队中途得换一次班，我会提醒。前半场谁先接急单？",
            options={"阿飞先顶上","让老周先接"},
            reply={"先让阿飞接急单。过半就换老周，撤单一直退回。","先让老周接急单。过半换阿飞，撤单照旧。"},
            ending={"两队全交齐了。明天群里排班，我把你的名字写第一行。","老板问谁排的班。我说是当初抢不到单的你。"},
        }},
}

function M.Record(s,person,chapter)
    local rec = s.p1.sideStories and s.p1.sideStories[person.key]
    return rec and rec[tostring(chapter)]
end

function M.Locked(s,person,chapter)
    if person.key=="lily" and Girlfriend.Ensure(s).brokenUp then return "和好后开启" end
    if chapter==2 and not M.Record(s,person,2) then
        local first=M.Record(s,person,1)
        if not first then return "先完成上篇" end
        if first.day>=s.day then return "明天再来" end
    end
end

function M.Open(s,person,chapter)
    if M.Locked(s,person,chapter) then return nil end
    local ep=person[chapter]
    local first=M.Record(s,person,1)
    local line=ep.intro
    if type(line)=="table" then line=line[first.choice] end
    return { owner=s, person=person, chapter=chapter, ep=ep, line=line, phase="intro",
        replay=M.Record(s,person,chapter)~=nil, attempts=0 }
end

-- 从《大逃杀》Level41 的乱序速点缩至 6/9 个机位，前两步不能相邻。
local function seats(rng,n,reverse)
    local grid={}
    for i=1,n do grid[i]=i end
    for _=1,24 do
        for i=n,2,-1 do
            local j=rng:Int(1,i)
            grid[i],grid[j]=grid[j],grid[i]
        end
        local a,b=grid[1]-1,grid[2]-1
        if math.abs(a%3-b%3)+math.abs(math.floor(a/3)-math.floor(b/3))>1 then break end
    end
    local out={}
    for i,cell in ipairs(grid) do out[cell]=reverse and n+1-i or i end
    return out
end

function M.Start(run,seed)
    if run.phase~="ready" and run.phase~="failed" then return false end
    run.attempts=run.attempts+1
    local rng=Rng.New(seed+run.attempts*6173)
    local second=run.chapter==2
    local key=run.person.key
    run.pos,run.wrong,run.flash,run.elapsed,run.left=1,0,0,0.0,second and 18 or 15
    run.phase,run.lit,run.feedback,run.feedbackT="input",0,nil,0.0
    if key=="lily" then
        -- Level57 先亮灯再复现，首味取决于约定。相邻两步不重复，便于看清。
        run.phase,run.n="show",second and 5 or 4
        run.seq={run.choice}
        for i=2,run.n do run.seq[i]=(run.seq[i-1]-1+rng:Int(1,3))%4+1 end
    elseif key=="suwanqing" then
        run.n=second and 9 or 6
        run.grid=seats(rng,run.n,run.choice==2)
    else
        -- Level61 分拣，退单不受换班影响。每包都含三类订单。
        run.n=second and 8 or 6
        run.orders={1,2,3,1,2,3,1,2}
        for i=run.n,2,-1 do
            local j=rng:Int(1,i)
            run.orders[i],run.orders[j]=run.orders[j],run.orders[i]
        end
    end
    return true
end

function M.Urgent(run)
    return (run.chapter==2 and run.pos>run.n/2) and (3-run.choice) or run.choice
end

function M.Expected(run)
    if run.seq then return run.seq[run.pos] end
    if run.grid then return run.choice==1 and run.pos or run.n+1-run.pos end
    local order=run.orders[run.pos]
    if order==3 then return 3 end
    return order==1 and M.Urgent(run) or 3-M.Urgent(run)
end

function M.Tick(run,dt)
    if run.phase~="show" and run.phase~="input" then return false end
    local oldLit,oldTime=run.lit,math.ceil(run.left)
    local feedback=run.feedback
    run.elapsed=run.elapsed+dt
    if run.phase=="show" then
        local step=math.floor(run.elapsed/0.94)+1
        run.lit=run.elapsed%0.94>=0.16 and (run.seq[step] or 0) or 0
        if step>run.n then
            run.phase,run.lit,run.elapsed="input",0,0.0
            return true
        end
    else
        run.left=math.max(0,run.left-dt)
        run.feedbackT=run.feedbackT-dt
        if run.feedbackT<=0 then run.feedback=nil; run.flash=0 end
        if run.left<=0 then run.phase,run.line="failed","时间到了，换个节奏再来一次吧。"; return true end
    end
    return run.lit~=oldLit or math.ceil(run.left)~=oldTime or feedback~=run.feedback
end

function M.Press(run,idx)
    if run.phase~="input" or run.feedbackT>0.24 then return nil end
    local picked=idx
    if run.grid then picked=run.grid[idx] end
    local expected=M.Expected(run)
    if not picked or not expected then return nil end
    if run.grid and ((run.choice==1 and picked<expected) or (run.choice==2 and picked>expected)) then return nil end
    local ok=picked==expected
    run.flash,run.feedbackT=idx,0.39
    if ok then
        run.pos=run.pos+1
        run.feedback="对了"
        if run.pos>run.n then
            run.phase,run.line="ending",run.ep.ending[run.choice]
        end
    else
        run.wrong=run.wrong+1
        run.feedback="再看一眼"
        if run.wrong>=2 then
            run.phase,run.line="failed","两次没对上，咱们重新配合一次。"
        end
    end
    return ok
end

function M.Complete(s,run)
    if not run or run.owner~=s or run.phase~="ending" or run.done or s.phase~=1 then return false end
    local person,ch=run.person,run.chapter
    local k=person.key
    if M.Locked(s,person,ch) then return false end
    run.done=true
    if M.Record(s,person,ch) then run.reward="重温结束 · 首次记录已保留"; return false end
    local st=s.p1
    st.sideStories=st.sideStories or {}
    st.sideStories[k]=st.sideStories[k] or {}
    st.sideStories[k][tostring(ch)]={day=s.day,choice=run.choice}
    ---@type number
    local gain=ch==1 and 4 or 6
    if k=="lily" then
        local gf=Girlfriend.Ensure(s)
        local old=gf.trust
        gf.trust=State.Clamp(old+gain)
        gain=gf.trust-old
        gf.logs[#gf.logs+1]={from="npc",text=run.line}
        if #gf.logs>18 then table.remove(gf.logs,1) end
    else
        local who=k=="suwanqing" and st.suwanqing or s.npcs[k]
        local old=who.trust
        Needs.ApplyFx(s,{["trust_"..k]=gain})
        gain=who.trust-old
        QQBus.AppendLog(s,k=="feijie" and k or "patron_suwanqing","npc",run.line)
    end
    State.AddFame(s,ch)
    run.reward=string.format("好感 +%d  ·  名气 +%d",math.floor(gain),ch)
    State.AddLog(s,person.name.." · "..run.ep.title.."　"..run.reward)
    State.Bump(s)
    Save.MarkDirty(s)
    return true
end

return M
