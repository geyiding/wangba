-- 莉莉的手绘本。聊天只保留最近的消息，完成的页根据当时的开场和两次选择重建。
local pages = require("config/LilyChapters")
local Data = require("config/GirlfriendData")
local Book = { count=#pages }

local function getPick(book)
    return function(index,turn)
        local entry=book.pages[index]
        return entry and tonumber(entry.path:sub(turn,turn))
    end
end

function Book.Ensure(gf)
    if type(gf.sketchbook)~="table" then gf.sketchbook={pages={}} end
    local book=gf.sketchbook
    if type(book.pages)~="table" then book.pages={} end
    book.lastDay=math.max(0,math.floor(tonumber(book.lastDay) or 0))
    return book
end

local function options(book,page,turn)
    if turn==1 and page.privateChoice and getPick(book)(6,2)==2 then
        return {page[1][1],page.privateChoice}
    end
    return page[turn]
end

function Book.Title(gf)
    local book=gf and gf.sketchbook
    if not book or not book.pages[2] then return "莉莉的手绘本" end
    return getPick(book)(2,2)==1 and "灯还亮着" or "等天亮的人"
end

function Book.Pending(gf)
    local book=gf and gf.sketchbook
    if not book or gf.brokenUp or gf.activeReq then return nil end
    local entry=book.current
    if not entry then return nil end
    local n=#book.pages+1
    local page=pages[n]
    if not page then return nil end
    local turn=#entry.path+1
    return page,n,turn,options(book,page,turn)
end

function Book.Available(s,gf)
    if not s or s.phase~=1 or not gf or gf.brokenUp or gf.activeReq or s.p1.sleeping then return false end
    local book=Book.Ensure(gf)
    return not book.current and #book.pages<#pages and book.lastDay<s.day
end

local function opening(page,entry,index)
    local lines={{from="sys",text=string.format("第 %d 页 · %s",index,page.title)}}
    local photo=page.photo and Data.SELFIES[page.photo]
    if photo then lines[#lines+1]={from="npc",img=photo.img,cap=photo.cap} end
    lines[#lines+1]={from="npc",text=entry.opening}
    lines[#lines+1]={from="npc",text=page.ask}
    return lines
end

function Book.Start(s,gf)
    if not Book.Available(s,gf) then return nil end
    local book=gf.sketchbook
    local n=#book.pages+1
    local page=pages[n]
    local first=page.open
    if type(first)=="function" then first=first(getPick(book),s) end
    book.current={opening=first,path=""}
    return page,opening(page,book.current,n)
end

-- pageNo 和 turn 来自玩家看到的那一条消息。旧按钮、连点和结算重入均不能推进下一步。
function Book.Reply(s,gf,pageNo,turn,choice)
    local page,n,t=Book.Pending(gf)
    if not page or n~=pageNo or t~=turn or (choice~=1 and choice~=2)
        or s.phase~=1 or s.p1.sleeping then return nil end
    local book=gf.sketchbook
    local entry=book.current
    local pair=options(book,page,t)[choice]
    local check=t==1 and page.check
    if check and choice~=check(getPick(book)) then
        return {mine=pair[1],answer=page.retry(getPick(book)),retry=true}
    end
    entry.path=entry.path..choice
    local reply={mine=pair[1],answer=pair[2]}
    if t==#page then
        entry.day=s.day
        book.pages[n]=entry
        book.current=nil
        book.lastDay=s.day
        reply.finished=true
        reply.title=page.title
    end
    return reply
end

function Book.Transcript(gf,index)
    local book=Book.Ensure(gf)
    local entry=book.pages[index]
    local page=pages[index]
    if not entry or not page then return nil end
    local lines=opening(page,entry,index)
    for i=1,#entry.path do
        local pair=options(book,page,i)[tonumber(entry.path:sub(i,i))]
        lines[#lines+1]={from="me",text=pair[1]}
        lines[#lines+1]={from="npc",text=pair[2]}
    end
    return lines,page.title
end

function Book.Epilogue(gf)
    if not gf or gf.brokenUp or not gf.sketchbook then return nil end
    local book=gf.sketchbook
    if not book.pages or not book.pages[16] then return nil end
    local pick=getPick(book)
    local title="《"..Book.Title(gf).."》"
    local gallery=pick(15,2)==1 and "在邻城开了展" or "挂满了网吧那面墙"
    local ending=pick(16,2)==1 and "下本你讲她画。" or "私藏版只签你俩的名。"
    return "莉莉的"..title..gallery.."。"..ending
end

return Book
