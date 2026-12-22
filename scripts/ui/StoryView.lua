-- 企聊内的短篇与三种双人协作小游戏。面板常驻，只更新变化的数字、亮灯和反馈。
local UI = require("urhox-libs/UI")
local Theme = require("ui/UITheme")
local Story = require("phase1/SideStories")
local Audio = require("core/AudioService")
local PL = Theme.PL
local View = {}

local function txt(text,size,col,bold)
    return UI.Label{ text=text,fontSize=size,color=col or PL.text,fontWeight=bold and "bold" or "normal",
        width="100%",textAlign="center",whiteSpace="normal",lineHeight=1.35,pointerEvents="none" }
end

local function btn(id,text,variant,fn,h)
    return Theme.Button{id=id,text=text,variant=variant,onClick=fn,height=h or 42,
        flexBasis=0,flexGrow=1,paddingHorizontal=3,fontSize=13}
end

local function row(children,h)
    return UI.Row{width="100%",height=h or 42,gap=6,alignItems="center",children=children}
end

local function plate(children,opts)
    table.insert(children,1,Theme.NineSlice{preset=opts.bg and "light_card_sel" or "light_card"})
    return UI.Panel{width="100%",gap=opts.gap or 7,padding=opts.pad or 10,alignItems="center",children=children}
end

local function setButton(b,text,variant)
    if b._storyText~=text then b:SetLabel(text); b._storyText=text end
    if b._storyVariant~=variant then b:SetVariant(variant); b._storyVariant=variant end
end

function View.Build(getState,back,changed)
    local a={run=nil}
    local active,menu,refresh
    ---@type {desc: Label, [number]: any}[]
    local chapters={}
    local title=txt("网吧小剧场",17,PL.text,true)
    local sub=txt("完成上篇，次日解锁续篇",12,PL.textSub)
    local function home()
        a.run=nil
        refresh()
    end
    local function selectChapter(p,n)
        local s=getState()
        local reason=Story.Locked(s,p,n)
        if reason then sub:SetText(reason); Audio.Play("wb_alert"); return end
        a.run=Story.Open(s,p,n)
        Audio.Play("wb_phone")
        refresh()
    end
    local teasers={"半杯奶茶，谁先选料？","断电前，帮她保住毕设","两个队，都抢着接急单"}
    ---@type Widget[]
    local cards={title,sub}
    for i,p in ipairs(Story.people) do
        local p1=btn("story"..i.."a",p[1].title,p.color,function() selectChapter(p,1) end,36)
        local p2=btn("story"..i.."b",p[2].title,"light_slate",function() selectChapter(p,2) end,36)
        local name=txt(p.name.."   /   "..p.game,15,PL.text,true)
        local desc=txt("",12,PL.textSub)
        chapters[i]={p1,p2,desc=desc}
        local head=UI.Row{width="100%",height=60,alignItems="center",gap=10,children={
            Theme.HDImage{src=p.portrait,width=60,height=60,fit="contain"},
            UI.Panel{flexGrow=1,flexBasis=0,gap=4,children={name,desc}},
        }}
        cards[#cards+1]=plate({head,row({p1,p2},36)},{pad=8,gap=5})
    end
    cards[#cards+1]=row({btn("storyExit","回到企聊","light_slate",back,34)},34)
    menu=UI.Panel{width="100%",flexGrow=1,flexBasis=0,justifyContent="center",gap=8,children=cards}

    local portrait=Theme.HDImage{src=Story.people[1].portrait,width=100,height=100,fit="contain"}
    local heading=txt("",16,PL.text,true)
    local tag=txt("",12,PL.blue,true)
    local line=txt("",14,PL.text,true)
    local prompt=txt("",13,PL.textSub)
    local score=txt("",13,PL.green,true)
    local step=txt("",15,PL.blue,true)
    local feedback=txt("",12.5,PL.textSub)
    local function advance()
        local r=a.run
        if not r then return end
        if r.phase=="intro" then
            r.phase,r.line="choose",r.ep.ask
        elseif r.phase=="failed" or r.phase=="ready" then
            Story.Start(r,math.random(1,100000000))
        elseif r.phase=="ending" then
            home()
            return
        else return end
        Audio.Play("wb_click")
        refresh()
    end
    local function choose(i)
        local r=a.run
        if not r or r.phase~="choose" then return end
        r.choice,r.line,r.phase=i,r.ep.reply[i],"ready"
        Audio.Play("wb_click")
        refresh()
    end
    local function press(i)
        local r=a.run
        if not r then return end
        local ok=Story.Press(r,i)
        if ok==nil then return end
        Audio.Play(ok and "sfx_lock_latch" or "wb_alert")
        if r.phase=="ending" then
            Story.Complete(getState(),r)
            Audio.Play("sfx_victory")
            if changed then changed() end
        end
        refresh()
    end

    local grids,buttons={},{}
    local lastSeatRow
    local function board(key,rows,cols,h)
        local lines={}
        buttons[key]={}
        for j=1,rows do
            local cells={}
            for col=1,cols do
                local idx=(j-1)*cols+col
                local b=btn("story_"..key..idx,"","light_slate",function() press(idx) end,h)
                buttons[key][idx]=b
                cells[col]=b
            end
            lines[j]=row(cells,h)
        end
        if key=="suwanqing" then lastSeatRow=lines[3] end
        grids[key]=UI.Panel{width="100%",gap=6,children=lines}
    end
    board("lily",2,2,62)
    board("suwanqing",3,3,45)
    board("feijie",1,3,58)
    local act=btn("storyGo","接着聊","light_blue",advance)
    local nextRow=row({act})
    local choiceA=btn("storyA","选项一","light_blue",function() choose(1) end)
    local choiceB=btn("storyB","选项二","light_slate",function() choose(2) end)
    local choices=row({choiceA,choiceB})
    local message=plate({line,prompt},{pad=14,gap=10})
    local order=txt("",22,PL.text,true)
    local orderCard=plate({order},{pad=14,bg=PL.blueSoft})
    local game=UI.Panel{width="100%",gap=8,children={score,step,orderCard,grids.lily,grids.suwanqing,grids.feijie,feedback}}
    local hero=UI.Row{width="100%",height=100,gap=7,alignItems="center",children={
        portrait,UI.Panel{flexBasis=0,flexGrow=1,gap=8,children={tag,heading}},
    }}
    local quit=btn("storyBack","返回小剧场","light_slate",home,34)
    local quitRow=row({quit},34)
    active=UI.Panel{width="100%",flexBasis=0,flexGrow=1,justifyContent="center",gap=13,children={
        hero,message,game,choices,nextRow,quitRow,
    }}
    a.view=UI.Panel{width="100%",flexGrow=1,flexBasis=0,minHeight=0,paddingHorizontal=7,
        backgroundColor=PL.chatBg,children={menu,active}}
    local ingredients={"芋圆","珍珠","奶茶","椰果"}
    ---@type string[]
    local labels={"阿飞队","老周队","退回"}
    local slips={"加急 · 今晚交","普通 · 明晚交","已撤销"}
    local function paintGame(r)
        local k=r.person.key
        local showing=r.phase=="show"
        local used=r.pos-1
        score:SetText(showing and "先看示范，等亮灯结束" or string.format("进度 %d/%d    余 %d 秒    失误 %d/2",used,r.n,math.ceil(r.left),r.wrong))
        local wrong=r.feedback=="再看一眼"
        feedback:SetText(r.feedback or (showing and "记住亮起的配料顺序" or "错两次可免费重试"))
        feedback:SetFontColor(wrong and PL.red or PL.textSub)
        if k=="lily" then
            step:SetText(showing and (r.lit>0 and ("加入 "..ingredients[r.lit]) or "看这里") or ("轮到你了 · 第 "..r.pos.." 步"))
        elseif k=="suwanqing" then
            step:SetText((r.choice==1 and "从小到大" or "从大到小").." · 找 "..Story.Expected(r).." 号机")
        else
            local boss=Story.Urgent(r)
            step:SetText((r.chapter==2 and used>=4 and "换班了！" or "").."急单给"..labels[boss].." · 普通给"..labels[3-boss])
            order:SetText(slips[r.orders[r.pos]])
        end
        for i,b in ipairs(buttons[k]) do
            local value=(k=="lily" and ingredients[i]) or (k=="feijie" and labels[i]) or tostring(r.grid[i] or "")
            local variant="light_slate"
            if k=="suwanqing" and r.grid[i] then
                local done=(r.choice==1 and r.grid[i]<r.pos) or (r.choice==2 and r.grid[i]>r.n+1-r.pos)
                if done then value="已查"; variant="light_green" end
            elseif showing and r.lit==i then variant="light_pink"
            elseif k=="feijie" then variant=i==3 and "light_slate" or (i==1 and "light_blue" or "light_green") end
            if r.flash==i then variant=wrong and "danger" or "gold" end
            setButton(b,value,variant)
        end
    end

    refresh=function()
        local r=a.run
        local s=getState()
        menu:SetVisible(not r)
        active:SetVisible(r~=nil)
        if not r then
            sub:SetText("完成上篇，次日解锁续篇")
            for i,p in ipairs(Story.people) do
                local ch=chapters[i]
                local hint=Story.Locked(s,p,2)
                if hint=="先完成上篇" then hint=teasers[i] end
                local done=Story.Record(s,p,2)
                ch.desc:SetText(done and "两篇已完成 · 可重温" or (hint or "续篇已解锁"))
                for j=1,2 do
                    local clear=Story.Record(s,p,j)
                    local v=(clear or Story.Locked(s,p,j)) and "light_slate" or p.color
                    setButton(ch[j],(clear and "重温 · " or "")..p[j].title,v)
                end
            end
            return
        end
        local k,ph=r.person.key,r.phase
        local playing=ph=="show" or ph=="input"
        portrait:SetSource(r.person.portrait)
        heading:SetText(r.ep.title)
        tag:SetText(r.person.name.."  /  "..(r.chapter==1 and "上篇" or "续篇")..(r.replay and " · 重温" or ""))
        message:SetVisible(not playing)
        game:SetVisible(playing)
        choices:SetVisible(ph=="choose")
        nextRow:SetVisible(not playing and ph~="choose")
        quitRow:SetVisible(ph~="ending")
        if playing then
            for key,g in pairs(grids) do g:SetVisible(key==k) end
            if k=="suwanqing" then lastSeatRow:SetVisible(r.n==9) end
            orderCard:SetVisible(k=="feijie")
            paintGame(r)
            return
        end
        line:SetText(r.line)
        local tip=({intro=r.person.game.." · "..(r.replay and "重温不重复发奖" or "首次完成提升好感和名气"),
            choose="这次，你怎么回？", ready="限时挑战 · 失误两次可重试",failed="不扣精力，可以再试",ending=r.reward})[ph]
        prompt:SetText(tip or "")
        if ph=="choose" then
            setButton(choiceA,r.ep.options[1],r.person.color)
            setButton(choiceB,r.ep.options[2],"light_slate")
        else
            setButton(act,({intro="接着聊",ready="开始"..r.person.game,failed="再试一次",ending="回到小剧场"})[ph],r.person.color)
        end
    end
    a.open=home
    a.tick=function(dt)
        if a.run and Story.Tick(a.run,dt) then
            if a.run.phase=="failed" then Audio.Play("wb_alert"); refresh() else paintGame(a.run) end
        end
    end
    return a
end

return View
