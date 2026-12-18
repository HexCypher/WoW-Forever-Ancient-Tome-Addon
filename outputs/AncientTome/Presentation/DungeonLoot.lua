local _,T=...
local D,L,R,C=T.DungeonLoot,T.Logic,T.Registry,T.Compat
local qualities={[3]="Rare",[4]="Epic",[5]="Legendary",[6]="Artifact",[7]="Heirloom",[8]="WoW Token"}
-- Darker inks stay legible on the book's parchment.
local inks={[3]="13457c",[4]="63277e",[5]="99410a",[6]="76530f",[7]="14636b",[8]="14636b"}

local function open(area)
    L:Navigate({mode="dungeonloot",area=area})
end
function D:Link(rows,row,id)
    local area=self:Canonical(id)
    if area and R:Enabled("atlas") then
        row(rows,"Dungeon loot","See Rare or better drops and quest rewards",nil,function()open(area)end)
    end
end

local function sourceName(item,ref)
    local suffix=item.sources[ref]=="reported" and " *" or ""
    if ref.faction=="Horde" or ref.faction=="Alliance" then suffix=" ("..ref.faction..")" end
    return ref.title..suffix
end
-- A player-reported item can have a confirmed quality but no QuestieDB
-- record. Its source links are still available while the item cache loads.
function D:FallbackItem(area,key)
    local kind,id=R:Split(key)
    local item=kind=="item" and self.index and self.index[area] and self.index[area][id]
    if item and item.quality then
        return {key=key,id=id,title=item.title,kind=kind,source="Dungeon loot",provenance="live"}
    end
end
function D:SourceRows(rows,row,area,id)
    local item=self.index and self.index[area] and self.index[area][id]
    if not item then return end
    local shown={}
    local function show(ref)
        local label=ref.kind=="quest" and "Quest reward" or ref.kind=="object" and "Object drop" or "Creature drop"
        if item.sources[ref]=="reported" then label="Player-reported drop" end
        local key=ref.kind..":"..ref.id
        row(rows,label,sourceName(item,ref),key)
        shown[key]=true
    end
    for _,ref in ipairs(item.rewards) do show(ref) end
    for _,ref in ipairs(item.drops) do show(ref) end
    return shown
end

-- Show the matching source first when searching a large shared loot table.
local function summary(item,refs,query)
    if #refs==0 then return end
    local match
    if query~="" then
        for _,ref in ipairs(refs) do
            if ref.title:lower():find(query,1,true) then match=ref;break end
        end
    end
    local name=sourceName(item,match or refs[1])
    if #refs>1 then name=name.."  +"..(#refs-1) end
    return name,match
end

local function itemRow(rows,row,item,filter,query)
    local drop,dropMatch,reward,rewardMatch
    if filter~="rewards" then drop,dropMatch=summary(item,item.drops,query) end
    if filter~="drops" then reward,rewardMatch=summary(item,item.rewards,query) end
    if not drop and not reward then return end
    if query~="" and not (dropMatch or rewardMatch or tostring(item.id)==query
        or item.title:lower():find(query,1,true)) then return end
    local details=qualities[item.quality]
    if item.subtype then details=details.."  /  "..item.subtype end
    if item.required and item.required>0 then details=details.."  /  Lv "..item.required end
    if drop then details=details.."\nDrop   "..drop end
    if reward then details=details.."\nQuest   "..reward end
    local first=#rows+1
    row(rows,item.title,details,"item:"..item.id)
    for i=first,#rows do rows[i].loot=item;rows[i].titleColor=inks[item.quality] end
end

function D:Rows(route,row)
    local rows,title={},"Dungeon Loot"
    local q=T.QuestieProvider
    if not R:Enabled("atlas") then
        row(rows,"Sealed chapter","Enable Atlas in the scribe's ledger.")
    elseif not R:Available(q) then
        row(rows,"QuestieDB Forever required","Enable QuestieDB and the reference module, then reopen Dungeon loot.")
    elseif route.mode=="dungeons" then
        local locations=self:Directory(route.query)
        row(rows,"Choose a dungeon","Search by name or abbreviation, such as RFC. All wings are grouped together.")
        for _,dungeon in ipairs(locations) do
            local area=dungeon.id
            local region=q.DungeonRegion(area)
            row(rows,dungeon.title,dungeon.code.."   /   "..(region or "Open loot list"),nil,function()open(area)end)
        end
        if #locations==0 then row(rows,"No matching dungeon","Clear the search to see every dungeon.") end
    else
        local area=self:Canonical(route.area)
        title=area and q.name("dungeon",area)
        row(rows,"< All dungeons","Browse Rare or better drops and quest rewards",nil,function()L:Navigate({mode="dungeons"})end)
        if not title then return rows,"Dungeon Loot" end
        local job=self.job
        if not job or job.area~=area or (not job.done and job.serial~=L.serial) then job=self:Start(area) end
        local function retry() T.leaf=1;self:Start(area);T:RenderKnowledge(true) end
        if job.error then
            row(rows,"Click to retry",job.error,nil,retry)
        elseif not job.done then
            row(rows,"Reading the loot tables",C:InCombat() and "Paused during combat." or job.progress or "Gathering dungeon sources...")
        else
            if job.missing>0 then
                row(rows,"Click to recheck item quality",job.missing.." unverified items omitted.",nil,retry)
            end
            local start=#rows
            local query=(route.query or ""):lower():gsub("^%s+",""):gsub("%s+$","")
            for _,item in ipairs(job.items) do itemRow(rows,row,item,route.source,query) end
            if #rows==start then
                if #job.items==0 then row(rows,"No confirmed items","This source has no confirmed Rare or better items for this dungeon.")
                else row(rows,"No matches","Clear the search or choose All to include both sources.") end
            end
        end
    end
    return rows,title
end

function D:Icon(b,item)
    if not b.lootIcon then
        local icon=b:CreateTexture(nil,"ARTWORK")
        icon:SetSize(30,30);icon:SetPoint("TOPLEFT",b,"TOPLEFT",0,-4)
        icon:SetTexCoord(.07,.93,.07,.93)
        b.lootIcon=icon
    end
    b.lootIcon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    b.lootIcon:Show()
end

local tabs={{"All",nil,"items"},{"Drops","drops","drops"},{"Rewards","rewards","rewards"}}
function D:Sync(k,button)
    local route=L.current
    local show=route.mode=="dungeonloot" and R:Enabled("atlas") and R:Available(T.QuestieProvider)
    if not show then
        if k.lootFilters then for _,b in ipairs(k.lootFilters) do b:Hide() end end
        return
    end
    k.leaves[2].title:SetText(route.source=="drops" and "Dungeon Drops" or route.source=="rewards" and "Quest Rewards" or "Rare & Better")
    k.notice:SetText("Both factions   /   Search item, ID or source   /   Click an item for all sources   /   * Player-reported drop")
    if not k.lootFilters then
        k.lootFilters={}
        for i,tab in ipairs(tabs) do
            local filter=tab[2]
            local b=button(k,"",570+(i-1)*96,120,96,function()
                L.current.source=filter;T.leaf=1;T:RenderKnowledge(true)
            end,nil,12)
            b.caption:SetJustifyH("CENTER")
            b.mark=b:CreateTexture(nil,"ARTWORK")
            b.mark:SetAllPoints(b);b.mark:SetColorTexture(.50,.24,.06,.21)
            k.lootFilters[i]=b
        end
    end
    local job=self.job
    for i,b in ipairs(k.lootFilters) do
        local tab=tabs[i]
        local count=job and job.done and not job.error and (i==1 and #job.items or job[tab[3]])
        b:Show();b.mark:SetShown(route.source==tab[2])
        b.caption:SetText(tab[1]..(count and (" ("..count..")") or ""))
    end
end
