local _, T = ...
local C, R, L = T.Compat, T.Registry, T.Logic
local ink, muted, gold = {0.24,0.14,0.08}, {0.43,0.29,0.16}, {0.82,0.65,0.36}
local font, display = "Fonts\\FRIZQT__.TTF", "Fonts\\MORPHEUS.TTF"
local function label(parent,text,x,y,w,size,color,face)
    local f=parent:CreateFontString(nil,"OVERLAY");f:SetFont(face or font,size or 14,"")
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);f:SetSize(w,40);f:SetJustifyH("LEFT");f:SetJustifyV("TOP")
    f:SetTextColor(unpack(color or ink));f:SetSpacing(3);f:SetText(text or "");return f
end
local function button(parent,text,x,y,w,fn,color,size)
    local b=CreateFrame("Button",nil,parent);b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y);b:SetSize(w,26)
    b.caption=label(b,text,0,4,w,size or 13,color);b.caption:SetHeight(25)
    b:SetScript("OnClick",function()C:Guard("book-action",fn)end)
    b:SetScript("OnEnter",function()b.caption:SetTextColor(0.65,0.31,0.09)end)
    b:SetScript("OnLeave",function()b.caption:SetTextColor(unpack(color or ink));GameTooltip:Hide()end)
    return b
end
local function text(value)
    if value==nil then return "Not recorded" end
    return C:Plain(value)
end
local function row(rows,title,body,key,action)
    local value=text(body)
    -- Split long prose into continued rows, rather than clipping a fixed-height leaf.
    local first=true
    repeat
        local cut=#value
        if cut>260 then cut=260;local space=value:sub(1,cut):match(".*() ");if space and space>120 then cut=space end end
        rows[#rows+1]={title=first and title or (title.." (continued)"),body=value:sub(1,cut),key=key,action=action,full=value}
        value=value:sub(cut+1):gsub("^%s+","");first=false
    until value==""
end
local function link(rows,title,key,detail)
    local entity=R:Get(key)
    row(rows,title, (entity and entity.title or key)..(detail and ("  -  "..detail) or ""),key)
end
local function search(kind,query,extras)
    local route={mode="search",kind=kind,query=query or ""}
    for k,v in pairs(extras or {})do route[k]=v end
    L:Navigate(route)
end

function T:EntityRows(entity, rows, route)
    local lootSources
    if entity.kind=="area" or entity.kind=="dungeon" then
        self.DungeonLoot:Link(rows,row,entity.id)
    elseif entity.kind=="item" and route.lootArea then
        lootSources=self.DungeonLoot:SourceRows(rows,row,route.lootArea,entity.id)
    end
    row(rows,"Source",(entity.provenance or "unknown").." / "..(entity.source or "Unknown"))
    row(rows,"Reference",entity.key)
    if (entity.kind=="area" or entity.kind=="dungeon") and self.AreaPlanner then
        row(rows,"Plan this destination","Gather quests and earlier chain steps for this area",nil,function()
            L:Navigate({mode="areaquests",area=entity.id,title=entity.title})
        end)
    end
    if entity.kind=="quest" then row(rows,"Your progress (live)",L:QuestStatus(entity.id)) end
    for _,fact in ipairs(entity.facts or {})do if fact[2]~=nil then row(rows,fact[1],fact[2])end end
    if entity.kind=="item" then
        if R:Enabled("armory") then
            local live=self.Live:Item(entity.id)
            if live then for _,fact in ipairs(live.facts)do row(rows,fact[1].." (live)",fact[2])end end
            row(rows,"Equipment", "Compare with your equipped items",nil,function()L:Navigate({mode="compare",key=entity.key})end)
            if live and live.level then row(rows,"Potential upgrades","Browse higher-level items; inspect slot and usability",nil,function()search("item","",{minLevel=live.level+1,equip=live.equip})end)end
        end
        if R:Enabled("economy")then
            local price,age=self.Bridges:Price(entity.id)
            row(rows,"Auctionator cached price",L:Money(price)..(age and (" / "..tostring(age).." days old")or " / age unavailable"))
        end
    elseif entity.kind=="recipe" and R:Enabled("economy") then
        local total,missing,partial=L:MaterialCost(entity.ingredients,function(id)return self.Bridges:Price(id)end)
        local choices=false;for _,ingredient in ipairs(entity.ingredients or {})do if ingredient.alternatives then choices=true end end
        row(rows,"Material estimate",L:Money(total).." / "..missing.." missing prices")
        if missing>0 then row(rows,"Known portion only",L:Money(partial))end
        if choices then row(rows,"Reagent choices","Estimate uses the first permitted option in each slot. It is not a cheapest-reagent calculation.")end
    elseif entity.kind=="journalboss" then
        local sections=self.Bridges:BossSections(entity.id)
        if #sections==0 then row(rows,"Mechanics","The client supplied no readable journal sections.")end
        for _,fact in ipairs(sections)do row(rows,fact[1],fact[2])end
    end
    if self.db.entryNotes[entity.key] then row(rows,"Your marginalia",self.db.entryNotes[entity.key])end
    for _,place in ipairs(entity.locations or {})do
        local detail=place.map and ("map:"..place.map) or ("area:"..tostring(place.area))
        if type(place.x)=="number" and type(place.y)=="number"then detail=detail..string.format("  %.1f, %.1f",place.x*100,place.y*100)end
        local position=place
        row(rows,"Location / click to mark",detail,nil,function()local _,message=self.Bridges:Waypoint(position,entity.title);self:Notice(message)end)
    end
    for _,edge in ipairs(entity.relations or {})do
        local duplicate=lootSources and lootSources[edge.key] and
            (edge.relation=="Dropped by" or edge.relation=="Found in object" or edge.relation=="Reward from")
        if not duplicate then link(rows,edge.relation,edge.key,edge.detail) end
    end
    if (entity.kind=="quest" or entity.kind=="npc")and R:Available(self.QuestieProvider)then
        if self.relatedKey~=entity.key then
            self.relatedKey=entity.key;self.related=nil;self.relatedLoading=false
        end
        if self.related then
            for _,edge in ipairs(self.related)do link(rows,edge.relation,edge.key)end
            if self.relatedTruncated then row(rows,"Source index","First 300 relationships shown; refine through item search.")end
        else
            row(rows,"Item references", C:InCombat()and "Lookup paused during combat."or "Reading reward and loot references...")
            if not self.relatedLoading then
                self.relatedLoading=true
                self.QuestieProvider.Related(entity.kind,entity.id,function(found,truncated)
                    self.related,self.relatedTruncated,self.relatedLoading=found,truncated,false
                    if L.current==route then self:RenderKnowledge(true)end
                end)
            end
        end
    end
    row(rows,"Party objective", self.db.goals[entity.key]and "Remove from your company's local plan"or "Add to your company's local plan",nil,function()
        self.db.goals[entity.key]=not self.db.goals[entity.key]or nil;R:Invalidate();self:RenderKnowledge(true)
    end)
    row(rows,"Marginalia","Use /tome annotate your text to inscribe a note on this entry. /tome annotate clear erases it.")
end

function T:KnowledgeRows(route)
    local rows,title={},"The Compendium"
    if route.mode=="equipment" then
        return {},"Usable Equipment"
    elseif route.mode=="options" then
        return {},"Tome Options"
    elseif route.mode=="dungeons" or route.mode=="dungeonloot" then
        return self.DungeonLoot:Rows(route,row)
    elseif (route.mode=="areas" or route.mode=="areaquests") and self.AreaPlanner then
        return self.AreaPlanner:Rows(route,row)
    elseif (route.mode=="auctions" or route.mode=="auctionhistory") and self.AuctionHistory then
        return self.AuctionHistory:Rows(route,row)
    elseif route.mode=="page" then
        local page=R.pages[route.page]
        if page and R:Enabled(page.module)then
            local ok,content,heading=C:Guard("page:"..route.page,page.render,route)
            if ok and C:IsSafe(content)and type(content)=="table"then return content,heading or title end
        end
        row(rows,"Unavailable leaf","This page is disabled or could not be read.")
    elseif route.mode=="index" then
        row(rows,"A living grimoire","Follow names, places and objects from one leaf to the next. Search above, or choose a chapter.")
        for i,id in ipairs(R.chapterOrder)do
            local ch=R.chapters[id]
            if R:Enabled(id)then row(rows,string.format("%02d  %s",i,ch.title),ch.intro,nil,function()L:Navigate({mode="chapter",chapter=id})end)end
        end
        row(rows,"Silken markers","Open your bookmarked entries",nil,function()L:Navigate({mode="bookmarks"})end)
        row(rows,"The field guide","Read the original guide and handwritten leaves",nil,function()self:ShowFieldGuide()end)
        row(rows,"The scribe's ledger","Sources, optional modules and diagnostic records",nil,function()L:Navigate({mode="settings"})end)
    elseif route.mode=="chapter" then
        local ch=R.chapters[route.chapter]
        if not ch then return {{title="Unknown chapter",body="Return to the index."}},title end
        title=ch.title
        if not R:Enabled(ch.id)then row(rows,"Sealed chapter","Enable this chapter in the scribe's ledger.");return rows,title end
        if ch.id=="accountnotes" then return {},title end
        row(rows,"Within these leaves",ch.intro)
        if ch.id=="atlas" then
            row(rows,"Dungeon loot","Browse Rare or better drops and quest rewards by dungeon",nil,function()
                L:Navigate({mode="dungeons"})
            end)
        elseif ch.id=="armory" then
            row(rows,"Check Usable Equipment","Find gear within two levels and compare every slot",nil,function()
                self.Equipment:Open()
            end)
        elseif ch.id=="economy" then
            row(rows,"Favorites & price history","Scan your Auction House favorites and browse their prices over time",nil,function()L:Navigate({mode="auctions"})end)
        end
        if ch.id=="quests" or ch.id=="atlas" or ch.id=="expeditions" then
            row(rows,"Area quest planner","Gather a zone or dungeon's quests, pickup locations and prerequisite chains",nil,function()L:Navigate({mode="areas"})end)
        end
        row(rows,"Browse the index","Find "..ch.title:lower().." entries",nil,function()search(ch.kind)end)
        if ch.id=="quests"then
            row(rows,"Current obligations","Your active quests",nil,function()search("quest","",{status="active"})end)
            row(rows,"Completed journeys","Quests recorded complete",nil,function()search("quest","",{status="completed"})end)
        elseif ch.id=="armory"or ch.id=="journal"then
            link(rows,"Your character","character:self")
        elseif ch.id=="atlas"then
            row(rows,"Travel journal","Your visited maps",nil,function()search("map","",{provenance="discovery"})end)
            row(rows,"Places remembered","Your marked places",nil,function()search("poi")end)
            row(rows,"Mark this place","Record your current position",nil,function()local ok,key=self.Live:RecordPlace("A place to remember");if ok then L:Navigate({mode="entity",key=key})else self:Notice(key)end end)
        elseif ch.id=="expeditions"then
            row(rows,"The client journal","Encounters discovered on your maps",nil,function()search("journalboss")end)
            row(rows,"Witnessed encounters","Your expedition records",nil,function()search("encounter")end)
            row(rows,"Read open journal loot","Capture only the currently visible journal's loot filters",nil,function()self:Notice(self.Bridges:CaptureJournalLoot().." loot references recorded.")end)
        elseif ch.id=="party"then link(rows,"Your company","party:current")
        end
        if ch.id=="journal"then
            row(rows,"Chronicle","Recent personal milestones",nil,function()L:Navigate({mode="chronicle"})end)
            row(rows,"Achievements","Achievements witnessed by the tome",nil,function()search("achievement")end)
        end
        row(rows,"Scope of these records",ch.limit)
        if ch.kind=="quest"or ch.kind=="npc"or ch.kind=="area"or ch.kind=="dungeon"or ch.kind=="item"then
            row(rows,"Reference library",R:Available(self.QuestieProvider)and "QuestieDB's Forever reference is available."or "QuestieDB's Forever edition is absent, disabled or not ready. Live and personal records remain available.")
        end
    elseif route.mode=="search" then
        title="The Name Index"
        if self.searchRoute~=route then
            self.searchRoute=route;self.searchResults=nil
            L:Search(route.query,route,function(results,meta)
                self.searchResults,self.searchMeta=results,meta
                if L.current==route then self:RenderKnowledge(true)end
            end)
        end
        row(rows,"Seeking",(route.query~=""and route.query or "All names").." / "..(route.kind or "all kinds").." / "..(route.provenance or "all sources"))
        if route.minLevel or route.maxLevel then row(rows,"Level range",tostring(route.minLevel or "any").." to "..tostring(route.maxLevel or "any"))end
        if not self.searchResults then row(rows,"Reading the index",C:InCombat()and "Paused during combat; resumes when you are safe."or "Searching the reference leaves...")
        else
            if self.searchMeta.truncated then row(rows,"Narrow your search","First 300 matches shown. Enter more of the name or choose a kind.")end
            if #self.searchResults==0 then row(rows,"No matching entries","Try another name or clear a filter. Some sources require their optional addon or a personal discovery.")end
            for _,result in ipairs(self.searchResults)do
                local faction=result.faction and " / "..result.faction or ""
                row(rows,result.kind.." / "..result.provenance..faction,result.title,result.key)
            end
        end
    elseif route.mode=="entity"or route.mode=="compare"then
        local entity=R:Get(route.key)
        if not entity and route.lootArea then entity=self.DungeonLoot:FallbackItem(route.lootArea,route.key) end
        if not entity then title="An Unwritten Leaf";row(rows,route.key or "Missing reference","This source is unavailable, or it has no record of this identifier.")
        else
            title=entity.title
            if route.mode=="compare"then for _,fact in ipairs(self.Bridges:Compare(entity.id))do row(rows,fact[1],fact[2],fact.key)end
            else self:EntityRows(entity,rows,route)end
        end
    elseif route.mode=="bookmarks"then
        title="Silken Markers"
        for _,key in ipairs(self.db.bookmarks)do link(rows,"Marked entry",key)end
        if #rows==0 then row(rows,"No marked entries","Use 'Mark entry' while reading an entry.")end
    elseif route.mode=="chronicle"then
        title="Your Chronicle"
        for i=#self.db.journal,1,-1 do local e=self.db.journal[i];row(rows,e.event,e.title,e.target)end
        if #rows==0 then row(rows,"The journey begins","Your new discoveries and milestones will be recorded here.")end
    elseif route.mode=="settings"then
        title="The Scribe's Ledger"
        row(rows,"Tome options","Floating icon, position, drag lock and item annotations",nil,function()L:Navigate({mode="options"})end)
        row(rows,"Client acceptance","Modules remain unverified until their functions have been observed in the actual Forever client.")
        for _,id in ipairs(R.moduleOrder)do
            local key=id
            row(rows,id,R:Enabled(id)and "Open / click to seal this module"or "Sealed / click to enable",nil,function()
                R:SetEnabled(key,not R:Enabled(key));self.searchRoute=nil;self.relatedKey=nil
                if R:Enabled(key)then self:CollectInitial()end
                self:RenderKnowledge(true)
            end)
        end
        row(rows,"Diagnostics","Read runtime, missing APIs and error records",nil,function()L:Navigate({mode="diagnostics"})end)
        row(rows,"Source inventory","QuestieDB 1.1.11 Forever is a separate optional dependency. Other addons are read only through optional API bridges. Full licenses and source pins are in the addon docs folder.")
    elseif route.mode=="diagnostics"then
        title="The Scribe's Findings"
        self.Diagnostics:SnapshotErrors()
        for line in self.Diagnostics:Report():gmatch("[^\n]+")do row(rows,"Record",line)end
    end
    return rows,title
end

function T:Notice(message)
    self.knowledge.notice:SetText(text(message));self.lastNotice=message
end

function T:CreateKnowledge()
    if self.knowledge then return end
    local k=CreateFrame("Frame",nil,self.open);k:SetAllPoints(self.open);k:SetFrameLevel(self.pages:GetFrameLevel()+2)
    self.knowledge=k;k.buttons={};k.leaves={};k.tabs={}
    for _,x in ipairs({140,570})do
        local title=label(k,"",x,157,290,25,ink,display);title:SetHeight(58)
        local folio=label(k,"",x,535,290,11,muted);folio:SetJustifyH("CENTER")
        k.leaves[#k.leaves+1]={title=title,folio=folio}
    end
    k.measure=label(k,"",0,0,290,13);k.measure:Hide();k.measure:SetHeight(0)
    k.search=CreateFrame("EditBox",nil,k);k.search:SetPoint("TOPLEFT",k,"TOPLEFT",145,-123);k.search:SetSize(205,24)
    k.search:SetFont(font,13,"");k.search:SetTextColor(unpack(ink));k.search:SetAutoFocus(false);k.search:SetMaxLetters(100)
    k.search:SetScript("OnEscapePressed",function(b)b:ClearFocus()end)
    local function submit()
        local query=k.search:GetText();k.search:ClearFocus()
        if L.current.mode=="equipment" then self.Equipment:Filter("query",query)
        elseif L.current.mode=="dungeons" or L.current.mode=="dungeonloot" then
            L.current.query=query;self.leaf=1;self:RenderKnowledge(true)
        elseif L.current.mode=="auctions" then L:Navigate({mode="auctions",query=query,market=L.current.market})
        elseif L.current.mode=="areas" or L.current.mode=="areaquests" then L:Navigate({mode="areas",query=query})
        else search(k.filterKind,query,{provenance=k.filterSource,status=k.filterStatus}) end
    end
    k.search:SetScript("OnEnterPressed",submit)
    k.seek=button(k,"Seek name >",355,120,100,submit,muted)
    local function cycle(values,current)for i,v in ipairs(values)do if v==current then return values[i+1]end end;return values[1]end
    k.kind=button(k,"Any kind",570,120,98,function()
        k.filterKind=cycle({"quest","npc","item","area","recipe","dungeon","map","poi","journalboss","achievement"},k.filterKind)
        k.kind.caption:SetText(k.filterKind or "Any kind");submit()
    end,muted,11)
    k.source=button(k,"Any source",673,120,96,function()
        k.filterSource=cycle({"static","live","discovery"},k.filterSource)
        k.source.caption:SetText(k.filterSource or "Any source");submit()
    end,muted,11)
    k.status=button(k,"Any quest",775,120,90,function()
        k.filterKind="quest";k.filterStatus=cycle({"active","completed","not recorded complete"},k.filterStatus);submit()
    end,muted,11)
    k.previous=button(k,"< Previous leaf",140,568,170,function()self:KnowledgeTurn(-1)end,gold)
    k.next=button(k,"Next leaf >",720,568,150,function()self:KnowledgeTurn(1)end,gold)
    button(k,"Index",140,594,80,function()L:Navigate({mode="index"})end,gold)
    button(k,"< Back",240,594,80,function()L:History(-1)end,gold)
    button(k,"Forward >",345,594,100,function()L:History(1)end,gold)
    button(k,"Marked entries",570,594,150,function()L:Navigate({mode="bookmarks"})end,gold)
    button(k,"Options",745,594,65,function()L:Navigate({mode="options"})end,gold)
    button(k,"Ledger",815,594,65,function()L:Navigate({mode="settings"})end,gold)
    k.notice=label(k,"",140,551,730,10,gold);k.notice:SetJustifyH("CENTER");k.notice:SetHeight(20)
    for i,id in ipairs(R.chapterOrder)do
        local ch=R.chapters[id]
        local b=button(k,ch.tab,924,145+(i-1)*39,78,function()L:Navigate({mode="chapter",chapter=id})end,gold,12)
        b:SetHeight(34);local bg=b:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(b);bg:SetColorTexture(.24,.12,.08,1)
        k.tabs[id]=b
    end
    self.guideSwitch=button(self.open,"Field guide",440,568,120,function()
        if self.knowledgeMode then self:ShowFieldGuide()else self:OpenKnowledge({mode="index"})end
    end,gold)
    self.bookmarkButton:SetScript("OnClick",function()
        if self.knowledgeMode then
            local key=L.current.key
            if key then self.Persistence:Bookmark(key);self:RenderKnowledge(true)else L:Navigate({mode="bookmarks"})end
        else self:Bookmark();self:Render()end
    end)
    if self.bookmarkRibbon then self.bookmarkRibbon:SetScript("OnClick",function()
        if self.knowledgeMode then L:Navigate({mode="bookmarks"})else self:GoTo(self.db.bookmark)end
    end)end
    local onHide=self.frame:GetScript("OnHide")
    self.frame:SetScript("OnHide",function(...)
        L:Cancel();self.relatedLoading=false;self.searchRoute=nil;self.planRoute=nil;k.search:ClearFocus()
        if self.CloseAccountNotes then self:CloseAccountNotes()end
        if onHide then onHide(...)end
    end)
    self.open:SetScript("OnMouseWheel",function(_,delta)
        if self.knowledgeMode then
            if self.accountNotes and self.accountNotes:IsShown() then return end
            self:KnowledgeTurn(delta<0 and 1 or -1)
        elseif not self.left.note:HasFocus()and not self.right.note:HasFocus()then self:GoTo(self.db.spread+(delta<0 and 1 or -1))end
    end)
end

function T:RenderKnowledge(refresh)
    if not self.knowledge or not self.knowledgeMode then return end
    local k,route=self.knowledge,L.current
    if self.visibleRoute~=route then
        self.visibleRoute=route;self.leaf=1;self.relatedKey=nil;self.relatedLoading=false;k.notice:SetText("")
        if route.mode=="dungeonloot" or route.mode=="dungeons" then self.leaf=route.lootLeaf or 1 end
        self.planRoute=nil
        if self.CloseAccountNotes then self:CloseAccountNotes()end
    end
    local areaMode=route.mode=="areas" or route.mode=="areaquests"
    local auctionMode=route.mode=="auctions" or route.mode=="auctionhistory"
    local equipmentMode=route.mode=="equipment"
    local shared=route.mode=="chapter" and route.chapter=="accountnotes" and R:Enabled("accountnotes")
    local lootMode=route.mode=="dungeons" or route.mode=="dungeonloot"
    k.seek.caption:SetText(route.mode=="dungeons" and "Dungeon >" or route.mode=="dungeonloot" and "Find loot >"
        or areaMode and "Seek area >" or (auctionMode or equipmentMode) and "Find item >" or "Seek name >")
    local filters=not (areaMode or shared or auctionMode or equipmentMode or lootMode)
    k.kind:SetShown(filters);k.source:SetShown(filters);k.status:SetShown(filters)
    k.search:SetShown(not shared and route.mode~="auctionhistory");k.seek:SetShown(not shared and route.mode~="auctionhistory")
    if not refresh or not k.search:HasFocus() then k.search:SetText(route.query or "") end
    local questChapter=route.mode=="chapter" and route.chapter=="quests"
    k.filterKind,k.filterSource,k.filterStatus=questChapter and "quest" or route.kind,route.provenance,route.status
    k.kind.caption:SetText(k.filterKind or "Any kind");k.source.caption:SetText(route.provenance or "Any source")
    k.status.caption:SetText(route.status=="not recorded complete"and "Incomplete"or route.status or "Any quest")
    local rows,title=self:KnowledgeRows(route)
    local pages,used={{}},0
    for _,r in ipairs(rows)do
        local heading=text(r.title)
        if r.titleColor then heading="|cff"..r.titleColor..heading.."|r" end
        local caption=heading.."\n"..r.body
        k.measure:SetWidth(r.loot and 252 or 290)
        k.measure:SetText(caption)
        local height=r.chart and 212 or math.min(280,math.max(37,k.measure:GetStringHeight()+14))
        if used+height>300 and #pages[#pages]>0 then pages[#pages+1]={};used=0 end
        r.height=height;r.caption=caption;r.y=222+used;used=used+height;pages[#pages][#pages[#pages]+1]=r
    end
    self.knowledgePages=pages;local spreads=math.max(1,math.ceil(#pages/2));self.leaf=math.min(self.leaf or 1,spreads)
    for _,b in ipairs(k.buttons)do b:Hide()end
    local cursor=0
    for side=1,2 do
        local pageIndex=(self.leaf-1)*2+side
        if side==1 then self:ChapterHeading(k.leaves[side],k,text(title),false,route.mode=="chapter" and self.leaf==1)
        else k.leaves[side].title:SetText(route.mode=="index" and "Contents" or "Continued") end
        k.leaves[side].folio:SetText(string.format("-  %02d  /  %02d  -",pageIndex,math.max(2,#pages)))
        for _,r in ipairs(pages[pageIndex]or {})do
            cursor=cursor+1
            local b=k.buttons[cursor]
            if not b then b=button(k,"",0,0,290,function()end);k.buttons[cursor]=b end
            local entry=r
            b:ClearAllPoints();b:SetPoint("TOPLEFT",k,"TOPLEFT",side==1 and 140 or 570,-r.y);b:SetSize(290,r.height)
            b.caption:ClearAllPoints();b.caption:SetPoint("TOPLEFT",b,"TOPLEFT",r.loot and 38 or 0,-4)
            b.caption:SetSize(r.loot and 252 or 290,r.height-4);b.caption:SetText(r.caption);b.caption:SetTextColor(unpack((r.key or r.action) and muted or ink))
            if r.loot then self.DungeonLoot:Icon(b,r.loot)
            elseif b.lootIcon then b.lootIcon:Hide() end
            if r.chart and self.AuctionHistory then self.AuctionHistory:DrawChart(b,r.chart)
            elseif b.auctionChart then b.auctionChart:Hide()end
            b:SetScript("OnClick",function()
                if lootMode then route.lootLeaf=self.leaf end
                if entry.key then L:Navigate({mode="entity",key=entry.key,lootArea=entry.loot and route.area})
                elseif entry.action then C:Guard("leaf-action",entry.action)end
            end)
            b:SetScript("OnEnter",function()
                if entry.key or entry.action then b.caption:SetTextColor(.65,.31,.09)end
                GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
                if entry.loot and GameTooltip.SetHyperlink and not C:InCombat()
                    and pcall(GameTooltip.SetHyperlink,GameTooltip,entry.loot.link) then
                    GameTooltip:Show();return
                end
                GameTooltip:SetText(text(entry.title),.9,.76,.47)
                GameTooltip:AddLine(entry.full,.9,.86,.77,true)
                if entry.key then GameTooltip:AddLine(entry.key.." / click to follow this reference",.8,.7,.5,true)end
                GameTooltip:Show()
            end)
            b:Show()
        end
    end
    k.previous:SetEnabled(self.leaf>1);k.previous:SetAlpha(self.leaf>1 and 1 or .3)
    k.next:SetEnabled(self.leaf<spreads);k.next:SetAlpha(self.leaf<spreads and 1 or .3)
    for id,b in pairs(k.tabs)do b:SetShown(R:Enabled(id))end
    local marked=false;for _,key in ipairs(self.db.bookmarks)do if key==route.key then marked=true end end
    self.bookmarkButton.caption:SetText(route.key and (marked and "Unmark entry"or "Mark entry")or "Marked entries")
    self.soundButton.caption:SetText(self.db.sound and "Sound: on"or "Sound: off")
    if route.mode=="options" and self.CreateOptions then
        self:CreateOptions();self.options:Show();self:SyncOptions()
        k.leaves[2].title:SetText("Item Annotations")
    elseif self.options then self.options:Hide()end
    if shared and self.SyncAccountNotes then self:SyncAccountNotes()
    elseif self.CloseAccountNotes then self:CloseAccountNotes()end
    self:SyncFactionPicker(k,button,label)
    self.DungeonLoot:Sync(k,button)
    if equipmentMode then self.Equipment:Show(k,button,label)
    elseif self.Equipment and self.Equipment.panel then self.Equipment.panel:Hide() end
end

function T:KnowledgeTurn(direction)
    if L.current.mode=="equipment" then self.Equipment:Turn(direction);return end
    local maximum=math.max(1,math.ceil(#(self.knowledgePages or {})/2))
    self.leaf=math.max(1,math.min(maximum,(self.leaf or 1)+direction));self:Play("turn");self:RenderKnowledge(true)
end

local originalRender,originalOpen,originalGo,originalCover=T.Render,T.OpenBook,T.GoTo,T.ShowCover
function T:ShowCover()
    L:Cancel();self.planRoute=nil;self.searchRoute=nil;self.relatedLoading=false
    if self.CloseAccountNotes then self:CloseAccountNotes()end
    if self.knowledge then self.knowledge.search:ClearFocus()end
    originalCover(self)
end
function T:Render()
    if self.knowledgeMode and self.knowledge then self:RenderKnowledge(true)else originalRender(self)end
end
function T:ShowFieldGuide()
    L:Cancel();self:FinishTurn();self.knowledgeMode=false;self.db.knowledge.mode="guide"
    self.planRoute=nil
    if self.CloseAccountNotes then self:CloseAccountNotes()end
    if self.knowledge then self.knowledge:Hide();self.guideSwitch.caption:SetText("Compendium")end
    self.pages:Show();self.previous:Show();self.next:Show();for _,b in ipairs(self.tabs)do b:Show()end
    originalOpen(self)
end
function T:OpenKnowledge(route)
    if not self.frame then self:CreateBook()end
    self:FinishTurn();self:CreateKnowledge();self.knowledgeMode=true;self.db.knowledge.mode="knowledge"
    self.pages:Hide();self.previous:Hide();self.next:Hide();for _,b in ipairs(self.tabs)do b:Hide()end
    self.knowledge:Show();self.guideSwitch.caption:SetText("Field guide")
    originalOpen(self)
    if route then L:Navigate(route)else self:RenderKnowledge()end
end
function T:OpenBook()
    if self.db.knowledge.mode=="guide"then self:CreateKnowledge();self:ShowFieldGuide()
    else self:OpenKnowledge(self.db.knowledge.last or {mode="index"})end
end
function T:GoTo(target,instant)
    if self.knowledgeMode then self:ShowFieldGuide()end
    originalGo(self,target,instant)
end
