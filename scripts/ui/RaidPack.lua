-- 复用搜刮画布的局部坐标、物资图集和九宫格。显示和命中共用同一套格位。
local Cargo = require("phase1/RaidCargo")
local Chrome = require("ui/ManualUiChrome")
local Sprite = require("ui/SpriteSheet")
local Theme = require("ui/UITheme")
local Audio = require("core/AudioService")
local P = {}
local floor, min, max = math.floor, math.min, math.max
local white, mint, gold = {222,236,250}, {123,246,192}, {255,218,126}

function P.Open(s)
    s.pack={tab="bag",page=1}
    s.findBanner=nil
end

local function layout(w,h)
    local left=(w-82)*0.5
    local r={bag={5,5,left,30},safe={10+left,5,left,30},close={w-65,5,60,30},
        next={w-66,h-38,61,33},upgrade={5,h-38,w-76,33}}
    local cw,ch=(w-14)/3,(h-104)/3
    for i=1,9 do
        r[i]={5+(i-1)%3*(cw+2),38+floor((i-1)/3)*(ch+2),cw,ch}
    end
    return r
end

local function listAndPages(c,p)
    local list=c[p.tab]
    local pages=max(1,math.ceil(#list/9))
    p.page=min(p.page,pages)
    return list,pages
end

function P.Tap(s,x,y,w,h)
    local p,c=s.pack,s.cargo
    local list,pages=listAndPages(c,p)
    local rects=layout(w,h)
    local function hit(k)
        local a=rects[k]
        return x>=a[1] and y>=a[2] and x<a[1]+a[3] and y<a[2]+a[4]
    end
    local confirm=p.confirm
    p.confirm,p.msg=nil,nil
    if hit("close") then s.pack=nil
    elseif hit("bag") or hit("safe") then
        p.tab,p.page=hit("bag") and "bag" or "safe",1
    elseif hit("next") then
        if pages==1 then return false end
        p.page=p.page%pages+1
    elseif hit("upgrade") then
        local spec,reason=Cargo.Next(c,p.tab)
        if reason then p.msg=reason
        elseif confirm==spec[1] then
            if Cargo.Upgrade(c,p.tab,confirm) then
                p.msg="扩容完成，永久生效"
                Audio.Play("wb_cash")
                return true
            end
        else p.confirm=spec[1] end
    else
        for i=1,9 do
            local item=list[(p.page-1)*9+i]
            if item and hit(i) then
                if p.tab=="safe" then
                    p.msg=Cargo.Unlock(c,item) and "已放回背包" or "背包放不下"
                else
                    p.msg=Cargo.Lock(c,item) and "已移入安全箱" or "先点安全箱腾出空格"
                end
                listAndPages(c,p)
                break
            end
        end
    end
    Audio.Play("wb_click")
    return true
end

function P.Draw(vg,s,x,y,w,h,arts,colors)
    local p,c=s.pack,s.cargo
    local list,pages=listAndPages(c,p)
    local rects=layout(w,h)
    local function label(txt,u,v,size,col)
        nvgFontFace(vg,Theme.fontFace or "sans")
        nvgFontSize(vg,size)
        nvgTextAlign(vg,NVG_ALIGN_CENTER+NVG_ALIGN_MIDDLE)
        nvgFillColor(vg,nvgRGBA(col[1],col[2],col[3],255))
        nvgText(vg,x+u,y+v,txt,nil)
    end
    local function button(k,txt,active)
        local a=rects[k]
        Chrome.DrawNineSlice(vg,active and "raid_btn_green" or "raid_btn_blue",x+a[1],y+a[2],a[3],a[4])
        label(txt,a[1]+a[3]/2,a[2]+a[4]/2,11,white)
    end
    button("bag","背包 "..Cargo.Used(c.bag).."/"..c.bagCap,p.tab=="bag")
    button("safe","安全箱 "..Cargo.Used(c.safe).."/"..c.safeCap,p.tab=="safe")
    button("close","返回")
    for i=1,9 do
        local a=rects[i]
        local it=list[(p.page-1)*9+i]
        Chrome.DrawNineSlice(vg,"raid_slot",x+a[1],y+a[2],a[3],a[4])
        if it then
            local art=arts[it.art]
            local size=min(a[4]-6,a[3]*0.32)
            local ix,iy=x+a[1]+3,y+a[2]+(a[4]-size)/2
            if it.tier=="red" then Theme.DrawImageFit(vg,it.icon,ix,iy,size,size,1,"contain")
            else Sprite.DrawGridIcon(vg,art.sheet,art.idx,3,3,ix,iy,size,size) end
            local cx=a[1]+(a[3]+size)/2
            label(Theme.Utf8Trunc(it.name,5),cx,a[2]+a[4]/2-6,9.5,colors[it.tier])
            label(it.size.."格 "..it.valText,cx,a[2]+a[4]/2+6,8.5,white)
        end
    end
    local spec,reason=Cargo.Next(c,p.tab)
    local tip=p.tab=="bag" and "点物品锁入安全箱 · 撤离才带走背包" or "点物品放回背包 · 失手只保留安全箱"
    if #list==0 then label(p.tab=="bag" and "搜到物资后自动装包" or "在背包中点选要保护的物资",w/2,h/2,12,white) end
    label(p.msg or (p.confirm and ("随身现金 ¥"..floor(c.owner.cash).." · 再点确认") or tip),w/2,h-50,10.5,p.msg and gold or mint)
    local text="已扩至最大容量"
    if spec then
        text=(p.confirm and "确认购买 " or "扩至"..spec[1].."格 ").."¥"..spec[3]
        if reason then text=text.." · "..reason end
    end
    button("upgrade",text,not reason)
    if pages>1 then button("next","翻页 "..p.page.."/"..pages) else label("1 / 1",w-36,h-22,11,white) end
end

return P
