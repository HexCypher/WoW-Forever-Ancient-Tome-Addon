local _, T = ...
local C, R, L, Q = T.Compat, T.Registry, T.Logic, T.QuestieProvider
local P = {}
T.AreaPlanner = P
local F=T.Factions
local aliases = {["ragefire chasm"]="rfc"}
local function read(kind, id, field) return Q.Read(kind, id, field) end
local function list(value) return type(value)=="table" and value or {} end
local function questName(id) return read("quest",id,"name") or ("Quest "..id) end

function P:Destinations(query)
    if not R:Available(Q) then return {} end
    query=(query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local found, seen = {}, {}
    for _,kind in ipairs({"dungeon","area"}) do
        for _,id in ipairs(Q.list(kind)) do
            if not seen[id] then
                seen[id]=true
                local name=Q.name(kind,id) or ("Area "..id)
                local initials=""
                for word in name:gmatch("%a+") do initials=initials..word:sub(1,1):lower() end
                if query=="" or name:lower():find(query,1,true) or query==tostring(id) or query==initials or query==aliases[name:lower()] then
                    found[#found+1]={id=id,title=name,kind=kind}
                end
            end
        end
    end
    table.sort(found,function(a,b)
        if a.kind~=b.kind then return a.kind=="dungeon" end
        return a.title==b.title and a.id<b.id or a.title<b.title
    end)
    return found
end

function P:Prerequisites(id)
    local groups={}
    for _,field in ipairs({"preQuestGroup","preQuestSingle"}) do
        local values={}
        for _,signed in ipairs(list(read("quest",id,field))) do
            if type(signed)=="number" and signed~=0 then values[#values+1]=signed end
        end
        if #values>0 then groups[#groups+1]={mode=field=="preQuestGroup" and "all" or "one",ids=values} end
    end
    local parent=read("quest",id,"parentQuest")
    if type(parent)=="number" and parent>0 then groups[#groups+1]={mode="active",ids={parent}} end
    return groups
end

function P:RequirementMet(signed, mode)
    local id=math.abs(signed)
    local status=L:QuestStatus(id)
    if mode=="active" then return status=="active" end
    if status=="completed" then return true end
    -- Questie's signed ALL entries require that exact completion. Positive ALL entries
    -- also permit a completed exclusive alternative. Neither sign means 'active'.
    if mode=="all" and signed>0 then
        for _,other in ipairs(list(read("quest",id,"exclusiveTo"))) do
            if L:QuestStatus(other)=="completed" then return true end
        end
    end
    return false
end

function P:RequirementsText(id,choice)
    local parts={}
    for _,group in ipairs(self:Prerequisites(id)) do
        local names,met,hidden={},0,false
        for _,signed in ipairs(group.ids) do
            if not choice or choice=="all" or F:Matches(choice,F:Quest(math.abs(signed))) then
                names[#names+1]=questName(math.abs(signed))
            else hidden=true end
            if self:RequirementMet(signed,group.mode) then met=met+1 end
        end
        if hidden then names[#names+1]="[filtered prerequisite]" end
        local fulfilled=(group.mode=="one" and met>0) or met==#group.ids
        parts[#parts+1]=(group.mode=="active" and "Keep active: " or ("Complete "..group.mode..": "))..
            table.concat(names,group.mode=="one" and " OR " or ", ")..(fulfilled and " [met]" or " [check]")
    end
    return table.concat(parts,"\n")
end

function P:Pickup(id,choice)
    local parts={}
    for group,kind in ipairs({"npc","object","item"}) do
        for _,giver in ipairs(list(list(read("quest",id,"startedBy"))[group])) do
            local side=kind=="npc" and choice and choice~="all" and F:Npc(giver)
            if not side or side=="Shared" or side=="Unknown" or F:Matches(choice,side) then
                local name=read(kind,giver,"name") or (kind..":"..giver)
                local regions={}
                if kind~="item" then
                    for area in pairs(list(read(kind,giver,"spawns"))) do regions[#regions+1]=Q.name("area",area) end
                    table.sort(regions)
                end
                parts[#parts+1]=name..(#regions>0 and (" - "..table.concat(regions,", ")) or "")
            end
        end
    end
    return #parts>0 and table.concat(parts,"; ") or "Pickup not recorded"
end

-- Both the planner and the Atlas use objectives and quest tags to locate a
-- quest. A giver's town or an earlier step alone is not a destination.
local objectiveKinds={"npc","object"}
local sourceFields={{"npcDrops","npc"},{"objectDrops","object"}}
function P:VisitDestinations(id,visit)
    local zone=read("quest",id,"zoneOrSort")
    if zone and visit("area",zone) then return "Recorded destination" end
    local objectives=list(read("quest",id,"objectives"))
    for n,kind in ipairs(objectiveKinds) do
        for _,objective in ipairs(list(objectives[n])) do
            if type(objective)=="table" and objective[1] and visit(kind,objective[1]) then return "Objective in this area" end
        end
    end
    for _,objective in ipairs(list(objectives[3])) do
        local item=type(objective)=="table" and objective[1]
        -- Ordinary materials can drop almost anywhere. Require a quest item.
        if item and read("item",item,"class")==12 then
            for _,source in ipairs(sourceFields) do
                for _,drop in ipairs(list(read("item",item,source[1]))) do
                    if visit(source[2],drop) then return "Quest item sourced here" end
                end
            end
        end
    end
    local trigger=list(read("quest",id,"triggerEnd"))
    for location in pairs(list(trigger[2])) do if visit("area",location) then return "Quest event in this area" end end
end

-- A destination scan has one cancellable owner, yields every 20 quests, and never
-- uses a giver's outdoor location as evidence that its objectives belong here.
function P:Scan(area, callback, choice)
    L:Cancel()
    if not R:Available(Q) then callback(nil,"QuestieDB Forever is unavailable.");return end
    local serial=L.serial
    local group=Q.AreaGroup(area)
    if area==16667 then group[16985]=true end -- Shaper's Terrace quest category
    local ids=Q.list("quest")
    local cursor, phase, queueCursor = 1, "quests", 1
    local plan={area=area,quests={},preparation={},examined=0,choice=choice or "all"}
    local targets, queued, queue, spawnCache = {}, {}, {}, {}
    local sides={}
    local function include(id)
        if not sides[id] then sides[id]=F:Quest(id) end
        return F:Matches(choice,sides[id])
    end
    local function inArea(kind,id)
        if kind=="area" then return group[id] end
        local key=kind..":"..id
        if spawnCache[key]~=nil then return spawnCache[key] end
        local hit=false
        for location in pairs(list(read(kind,id,"spawns"))) do if group[location] then hit=true;break end end
        spawnCache[key]=hit;return hit
    end
    local function enqueue(id)
        for _,requirements in ipairs(P:Prerequisites(id)) do
            for _,signed in ipairs(requirements.ids) do
                local nextID=math.abs(signed)
                if not queued[nextID] and include(nextID) then
                    queued[nextID]=true
                    if #queue<600 then queue[#queue+1]=nextID else plan.truncated=true end
                end
            end
        end
    end
    local function finish()
        local function byLevel(a,b)
            local al,bl=read("quest",a.id,"requiredLevel") or 0,read("quest",b.id,"requiredLevel") or 0
            return al==bl and a.id<b.id or al<bl
        end
        table.sort(plan.quests,byLevel);table.sort(plan.preparation,byLevel)
        callback(plan)
    end
    local step
    local function guarded()
        local ok=C:Guard("area-planner",step)
        if not ok and serial==L.serial then callback(nil,"The quest source could not be read. See /tome diagnostics.") end
    end
    step=function()
        if serial~=L.serial then return end
        if C:InCombat() then L.waiting=guarded;return end
        if not R:Available(Q) then callback(nil,"QuestieDB Forever is unavailable.");return end
        for _=1,20 do
            if phase=="quests" then
                local id=ids[cursor];cursor=cursor+1
                if id then
                    plan.examined=plan.examined+1
                    local reason=P:VisitDestinations(id,inArea)
                    if reason and include(id) then
                        if #plan.quests<600 then
                            targets[id]=true;plan.quests[#plan.quests+1]={id=id,reason=reason,pickup=P:Pickup(id,choice),faction=sides[id]};enqueue(id)
                        else plan.truncated=true end
                    end
                else phase="preparation" end
            else
                local id=queue[queueCursor];queueCursor=queueCursor+1
                if not id then finish();return end
                if not targets[id] then plan.preparation[#plan.preparation+1]={id=id,pickup=P:Pickup(id,choice),faction=sides[id]} end
                enqueue(id)
            end
        end
        L:Schedule(guarded)
    end
    L:Schedule(guarded)
end

function P:Summary(entry,choice)
    local id=entry.id
    local status=L:QuestStatus(id)
    if status=="not recorded complete" then status="Not in log" end
    local minimum=read("quest",id,"requiredLevel")
    local level=C:Call("UnitLevel","player")
    local result=(entry.faction or "Unknown").." / "..status.." / Min "..tostring(minimum or "?").." / Quest "..tostring(read("quest",id,"questLevel") or "?")
    if minimum and level and minimum>level then result=result.." (above your level)" end
    result=result.."\nPickup: "..entry.pickup
    local requirements=self:RequirementsText(id,choice)
    if requirements~="" then result=result.."\n"..requirements end
    if (read("quest",id,"requiredRaces") or 0)~=0 or (read("quest",id,"requiredClasses") or 0)~=0 then
        result=result.."\nRace/class restrictions apply."
    end
    return result
end

function P:Rows(route,row)
    local rows={}
    if not R:Available(Q) then
        row(rows,"Reference library unavailable","Enable QuestieDB Forever to browse destination quests. Shared notes work without it.")
        return rows,"Area Quest Planner"
    end
    if route.mode=="areas" then
        row(rows,"Choose a destination","Type a zone or dungeon name above and press Enter. Abbreviations such as RFC also work.")
        local found=self:Destinations(route.query)
        if #found==0 then row(rows,"No matching destinations","Try part of a zone name, its area ID, or another spelling.") end
        for i=1,math.min(#found,300) do
            local destination=found[i]
            row(rows,destination.title,destination.kind=="dungeon" and "Gather this dungeon's quests" or "Plan quests for this area",nil,function()
                L:Navigate({mode="areaquests",area=destination.id,title=destination.title})
            end)
        end
        if #found>300 then row(rows,"Narrow the index","First 300 destinations shown. Enter more of the name above.") end
        return rows,"Area Quest Planner"
    end
    if T.planRoute~=route then
        T.planRoute=route;T.areaPlan=nil;T.areaPlanError=nil
        self:Scan(route.area,function(plan,err)
            if L.current==route then T.areaPlan=plan;T.areaPlanError=err;T:RenderKnowledge(true) end
        end,F:Get("quest"))
    end
    local title=route.title or Q.name("dungeon",route.area) or Q.name("area",route.area)
    if T.DungeonLoot then T.DungeonLoot:Link(rows,row,route.area) end
    row(rows,"Choose another destination","Search by zone or dungeon name",nil,function()L:Navigate({mode="areas"})end)
    row(rows,"Progress filter",route.status or "All quests",nil,function()
        local nextStatus=({["All quests"]="Outstanding",Outstanding="Active",Active="Completed"})[route.status or "All quests"]
        route.status=nextStatus;T.leaf=1;T:RenderKnowledge(true)
    end)
    if not T.areaPlan then
        row(rows,T.areaPlanError and "Source unavailable" or "Reading destination quests",T.areaPlanError or (C:InCombat() and "Paused during combat." or "Checking quest destinations, objectives and prerequisite chains..."))
        if T.areaPlanError then row(rows,"Try again","Refresh this destination",nil,function()T.planRoute=nil;T:RenderKnowledge(true)end)end
        return rows,title
    end
    local plan=T.areaPlan
    row(rows,"Preparation overview",F.names[plan.choice].." / "..#plan.quests.." destination quests / "..#plan.preparation.." earlier chain steps. Race, class and other requirements still apply.")
    row(rows,"Refresh progress","Read this character's quest flags again",nil,function()T:RenderKnowledge(true)end)
    local function show(entry)
        local status=L:QuestStatus(entry.id)
        return not route.status or route.status=="All quests" or (route.status=="Outstanding" and status~="completed") or
            (route.status=="Active" and status=="active") or (route.status=="Completed" and status=="completed")
    end
    local visible=0
    for _,entry in ipairs(plan.quests) do
        if show(entry) then
            visible=visible+1;row(rows,questName(entry.id),self:Summary(entry,plan.choice),"quest:"..entry.id)
        end
    end
    if visible==0 then row(rows,"No destination quests shown","Change faction, progress or destination. QuestieDB may have incomplete coverage.")end
    if #plan.preparation>0 then
        row(rows,"Earlier chain steps","These can start outside the destination. Alternative branches are included; follow each quest's ALL / ONE requirements. Click a quest for its giver, objectives and linked rewards.")
        for _,entry in ipairs(plan.preparation) do
            if show(entry) then row(rows,questName(entry.id),self:Summary(entry,plan.choice),"quest:"..entry.id) end
        end
    end
    if plan.truncated then row(rows,"Large plan","Capped at 600 destination quests and 600 prerequisite references. This list is incomplete.")end
    row(rows,"Source coverage","QuestieDB Forever: destination tags, objective locations, quest-item sources and event locations. Unrecorded quests, server changes and generic material turn-ins may be absent. Repeatable quests can still be useful after completion.")
    return rows,title
end
