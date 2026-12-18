local _,T=...
local C,R,L=T.Compat,T.Registry,T.Logic
local D={}
T.DungeonLoot=D

-- The Forever support table also contains battlegrounds, transit areas and
-- other expansions. Keep an explicit directory of playable dungeon groups.
-- Dungeon titles and subzone membership come from the active provider.
local aliases={
    [16919]="hot hall of thanes", [2437]="rfc", [16611]="rol", [718]="wc",
    [1581]="dm vc deadmines", [209]="sfk", [717]="stocks stockades stormwind stockade",
    [719]="bfd", [16732]="esw wetlands", [16544]="dal", [721]="gnomer",
    [491]="rfk", [796]="sm graveyard library armory cathedral", [16550]="tdc",
    [722]="rfd", [16842]="ks kds", [1337]="ulda", [1176]="zf", [2100]="mara",
    [16620]="ap", [1477]="st sunken temple", [1584]="brd", [2557]="dm dme dmw dmn dire maul east west north",
    [16554]="bmh", [1583]="lbrs ubrs lower upper blackrock spire", [2017]="strat live undead gauntlet",
    [2057]="scholo", [16667]="st shapers terrace",
}
local wings={[10001]=2017,[10022]=2557,[10023]=2557,[10024]=2557,[10025]=2557,[10026]=2557,[10027]=2557}
-- Missing or outdoor-only locations in QuestieDB 1.1.11. See docs/SOURCES.md.
-- The client quality check applies to these encounters as usual.
local npcZones={
    [245999]=16544,[246003]=16544,[246008]=16544,[247032]=16544,
    [258905]=16550,[260243]=16550,[260468]=16550,[263886]=16550,[264172]=16550,[264177]=16550,
    [260322]=16732,
    [258966]=16842,[259281]=16842,[262716]=16842,[264773]=16842,
}
for _,id in ipairs({
    253201,253218,261809,261811,261812,261813,261974,261993,262081,262127,262297,272561,
    253214,253215,261749,261750,261752,261771,261773,261774,261779,261781,261783,261784,261785,
    261786,261898,261934,262164,262167,262168,262197,262301,262682,262684,262685,262687,262689,262696,262697,
}) do npcZones[id]=16667 end
-- Missing reward edges for the two factions' Shaper's Terrace quests.
local extraRewards={
    [95790]={279901,279931},[97049]={279932},[95926]={279908,279910,279912},
}

function D:Canonical(id)
    return wings[id] or (aliases[id] and id)
end

local function normalize(value)
    return (value or ""):lower():gsub("[^%w]","")
end
function D:Directory(query)
    local q=T.QuestieProvider
    local search,results=normalize(query),{}
    for _,id in ipairs(q.list("dungeon")) do
        if aliases[id] then
            local title=q.name("dungeon",id)
            if title and (search=="" or normalize(title):find(search,1,true) or tostring(id)==search
                or (" "..aliases[id].." "):find(" "..search.." ",1,true)) then
                results[#results+1]={id=id,title=title,code=aliases[id]:match("^%S+"):upper()}
            end
        end
    end
    table.sort(results,function(a,b)return a.title<b.title end)
    return results
end

local function list(t) return type(t)=="table" and t or {} end
local function valid(id) return type(id)=="number" and id>0 and id==math.floor(id) end
local function read(kind,id,key) return T.QuestieProvider.Read(kind,id,key) end

-- Build the reverse index once, on demand. Cache each source's dungeon
-- membership, including negative matches, rather than reading a spawn list
-- for every individual item on a creature's table.
local function beginIndex()
    local q=T.QuestieProvider
    local b={zones={},catalog={},npc={},object={},quest={},cursor=1,ids=q.list("item")}
    for _,zone in ipairs(q.list("dungeon")) do
        local area=D:Canonical(zone)
        if area then
            b.catalog[area]=b.catalog[area] or {}
            for child in pairs(q.AreaGroup(zone)) do b.zones[child]=area end
        end
    end
    return b
end

local function source(b,kind,id)
    if not valid(id) then return end
    local known=b[kind][id]
    if known~=nil then return known end
    local areas={}
    local function add(zone)
        local area=b.zones[zone]
        if area then areas[area]=true end
    end
    if kind=="quest" then
        -- Use the planner's actual destination rules, not all prerequisites.
        T.AreaPlanner:VisitDestinations(id,function(target,ref)
            if target=="area" then add(ref==16985 and 16667 or ref)
            else
                local match=source(b,target,ref)
                if match then for area in pairs(match.areas) do areas[area]=true end end
            end
        end)
    else
        for zone in pairs(list(read(kind,id,"spawns"))) do add(zone) end
        add(read(kind,id,"zoneID"))
        if kind=="npc" then add(npcZones[id]) end
    end
    if not next(areas) then b[kind][id]=false;return end
    local record={kind=kind,id=id,title=read(kind,id,"name") or (kind.." "..id),areas=areas}
    if kind=="quest" then record.faction=T.Factions:Quest(id) end
    b[kind][id]=record
    return record
end

local function attach(b,itemID,ref,reported)
    if not ref or not valid(itemID) then return end
    for area in pairs(ref.areas) do
        local catalog=b.catalog[area]
        local entry=catalog[itemID]
        if not entry then
            entry={id=itemID,drops={},rewards={},sources={}}
            catalog[itemID]=entry
        end
        -- One entry per item. Retain every relevant source, even when an
        -- item is both a quest reward and a drop or occurs in several wings.
        if not entry.sources[ref] then
            entry.sources[ref]=reported and "reported" or "reference"
            local group=ref.kind=="quest" and entry.rewards or entry.drops
            group[#group+1]=ref
        end
    end
end

local fields={{"npcDrops","npc"},{"objectDrops","object"},{"questRewards","quest"}}
local function indexBatch(job)
    local b=job.build
    if not b then b=beginIndex();job.build=b end
    local budget=1900
    while budget>0 and b.cursor<=#b.ids do
        local id=b.ids[b.cursor]
        b.cursor=b.cursor+1
        budget=budget-13
        for _,pair in ipairs(fields) do
            local refs=list(read("item",id,pair[1]))
            budget=budget-#refs
            for _,ref in ipairs(refs) do attach(b,id,source(b,pair[2],ref)) end
        end
    end
    if b.cursor<=#b.ids then
        job.progress="Reading item sources   "..(b.cursor-1).." / "..#b.ids
        return
    end
    job.progress="Checking player-reported drops..."
    local reports=T.ReportedDrops or {}
    while budget>0 do
        local npc,ids=next(reports,b.npcCursor)
        if not npc then
            for quest,rewards in pairs(extraRewards) do
                local ref=source(b,"quest",quest)
                for _,id in ipairs(rewards) do attach(b,id,ref) end
            end
            D.index=b.catalog
            job.build=nil
            return
        end
        b.npcCursor=npc
        local ref=source(b,"npc",npc)
        if ref then for _,id in ipairs(ids) do attach(b,id,ref,true) end end
        budget=budget-16-#ids
    end
end

local function order(a,b)
    if a.title==b.title then return a.id<b.id end
    return a.title<b.title
end
local function inspect(job,entry)
    local id=entry.id
    local name,link,quality,level,required,kind,subtype,stack,equip,icon
    if C:Has("C_Item.GetItemInfo") then
        name,link,quality,level,required,kind,subtype,stack,equip,icon=C:Call("C_Item.GetItemInfo",id)
    end
    if (type(quality)~="number" or quality<0) and C:Has("C_Item.GetItemQualityByID") then
        quality=C:Call("C_Item.GetItemQualityByID",id)
    end
    if type(quality)~="number" or quality<0 or quality>8 or quality~=math.floor(quality) then return false end
    if quality<3 then return true end
    entry.quality,entry.title=quality,name or read("item",id,"name") or ("Item "..id)
    entry.link,entry.icon,entry.required=link or ("item:"..id),icon,required
    entry.subtype=subtype and subtype~="" and subtype or kind
    table.sort(entry.drops,order);table.sort(entry.rewards,order)
    job.items[#job.items+1]=entry
    if #entry.drops>0 then job.drops=job.drops+1 end
    if #entry.rewards>0 then job.rewards=job.rewards+1 end
    return true
end

-- Only ask the client about the selected dungeon. Never interpret a failed
-- load as an item quality, and bound both pending requests and the wait.
local function qualityBatch(job)
    if not job.queue then
        job.queue={}
        for _,entry in pairs(D.index[job.area] or {}) do job.queue[#job.queue+1]=entry end
    end
    local budget=16
    for id,request in pairs(job.pending) do
        if budget==0 then break end
        if request.ready~=nil or job.tick>=request.deadline then
            job.pending[id]=nil;job.inflight=job.inflight-1
            if request.ready==false or not inspect(job,request.entry) then job.missing=job.missing+1 end
            budget=budget-1
        end
    end
    while budget>0 and job.inflight<40 and job.cursor<=#job.queue do
        local entry=job.queue[job.cursor]
        job.cursor=job.cursor+1
        if not inspect(job,entry) then
            job.pending[entry.id]={entry=entry,deadline=job.tick+180}
            job.inflight=job.inflight+1
            if C:Has("C_Item.RequestLoadItemDataByID") then C:Call("C_Item.RequestLoadItemDataByID",entry.id) end
        end
        budget=budget-1
    end
    job.progress="Checking item quality   "..(job.cursor-1-job.inflight).." / "..#job.queue
    if job.cursor>#job.queue and job.inflight==0 then
        table.sort(job.items,function(a,b)
            if a.quality~=b.quality then return a.quality>b.quality end
            return order(a,b)
        end)
        job.queue=nil;job.done=true
    end
end

function D:Loaded(id,success)
    local job=self.job
    if job and job.serial==L.serial and job.pending[id] then job.pending[id].ready=success end
end

function D:Reset()
    self.index,self.job=nil,nil
end

function D:Start(area)
    L:Cancel()
    local job={area=area,serial=L.serial,items={},pending={},cursor=1,tick=0,inflight=0,missing=0,drops=0,rewards=0}
    self.job=job
    if not C:Has("C_Timer.NewTimer") or not (C:Has("C_Item.GetItemInfo") or C:Has("C_Item.GetItemQualityByID")) then
        job.done=true;job.error="Item quality services are unavailable on this client.";return job
    end
    local function step()
        if job.serial~=L.serial or D.job~=job then return end
        if C:InCombat() then L.waiting=step;T:RenderKnowledge(true);return end
        job.tick=job.tick+1
        if not R:Enabled("atlas") or not R:Available(T.QuestieProvider) then
            D:Reset();T:RenderKnowledge(true);return
        end
        local ok=C:Guard("dungeon-loot",D.index and qualityBatch or indexBatch,job)
        if not ok then
            job.build=nil;job.done=true;job.error="The dungeon sources could not be read. See /tome diagnostics."
        end
        if job.done or job.tick%20==1 then T:RenderKnowledge(true) end
        if not job.done then L:Schedule(step) end
    end
    L:Schedule(step)
    return job
end
