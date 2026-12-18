dofile("work/auction-tooltip-tests.lua")
local T=AncientTome
local D,L,Q=T.DungeonLoot,T.Logic,T.QuestieProvider
local count=0
local function check(ok,label) count=count+1;assert(ok,label) end
local function event(name,...) T.eventFrame.scripts.OnEvent(T.eventFrame,name,...) end

-- A deterministic timer queue lets the real scan yield, pause and time out.
local clock,timers,combat=0,{},false
GetTime=function()return clock end
GetServerTime=function()return 1800000000+math.floor(clock)end
InCombatLockdown=function()return combat end
C_Timer.NewTimer=function(delay,fn)
    local job={at=clock+delay,fn=fn,Cancel=function(self)self.cancelled=true end}
    timers[#timers+1]=job
    return job
end
local function advance()
    local i=1
    for j=2,#timers do if timers[j].at<timers[i].at then i=j end end
    local task=table.remove(timers,i)
    if not task.cancelled then clock=task.at;task.fn() end
end
local function drain()
    local n=0
    while #timers>0 do n=n+1;assert(n<5000,"dungeon scan never ended");advance() end
end

local function provider(data)
    return {Exists=function(id)return data[id]~=nil end,
        Get=function(id,key)return data[id] and data[id][key] end,
        GetAllIds=function()
            local ids={}
            for id in pairs(data)do ids[#ids+1]=id end
            table.sort(ids)
            return ids
        end}
end
local rfc,mines,wing,outside=2437,1581,900101,1637
local names={[rfc]="Ragefire Chasm",[mines]="The Deadmines"}
local oldList,oldName,oldGet=Q.list,Q.name,Q.get
Q.list=function(kind)
    if kind=="dungeon" then return {rfc,mines} end
    if kind=="area" then return {} end
    return oldList(kind)
end
Q.name=function(kind,id)
    if kind=="dungeon" then return names[id] end
    return oldName(kind,id)
end
Q.get=function(kind,id)
    if kind=="dungeon" then return names[id] and {title=names[id]} end
    return oldGet(kind,id)
end
Q.AreaGroup=function(id)
    if id==rfc then return {[rfc]=true,[wing]=true} end
    return {[id]=true}
end

-- NPC and object IDs intentionally overlap. An entrance's outdoor zone and
-- the earlier quest leading to the instance should not contribute loot.
LibQuestieDB.Npc=provider({
    [31]={name="Ember Sentinel",spawns={[rfc]={{-1,-1}}}},
    [32]={name="Wing Keeper",spawns={[wing]={{35,44}}}},
    [33]={name="Outdoor Merchant",spawns={[outside]={{18,51}}}},
    [34]={name="Mine Foreman",spawns={[mines]={{-1,-1}}}},
    [35]={name="Hidden Watcher",zoneID=rfc},
})
LibQuestieDB.Object=provider({
    [31]={name="Street Chest",spawns={[outside]={{11,21}}}},
    [33]={name="Inner Coffer",spawns={[wing]={{-1,-1}}}},
})
LibQuestieDB.Quest=provider({
    [41]={name="The Last Ember",zoneOrSort=rfc,preQuestGroup={42},startedBy={{33}},requiredRaces=178},
    [42]={name="The Long Road",zoneOrSort=outside},
    [43]={name="Beyond the Gates",zoneOrSort=outside,objectives={{{32}}},requiredRaces=77},
    [44]={name="Outdoor Errand",zoneOrSort=outside,startedBy={{31}}},
    [45]={name="In the Mines",zoneOrSort=mines},
    [46]={name="A Burning Secret",triggerEnd={"Ritual",{[wing]={{-1,-1}}}}},
    [47]={name="Recover the Seal",objectives={nil,nil,{{124}}}},
    [48]={name="Deliver Supplies",objectives={nil,nil,{{125}}}},
})
local items,qualities={},{}
local secret={}
local oldSecret=issecretvalue
issecretvalue=function(value)return value==secret or oldSecret(value)end
local function add(id,name,quality,record)
    record.name=name;qualities[id]=quality
    record.requiredLevel=60;record.itemLevel=70;record.class=record.class or 4
    items[id]=record
end
add(101,"Bright Circlet",3,{npcDrops={31,31,32,33}})
add(102,"Green Trinket",2,{npcDrops={31},questRewards={41}})
add(103,"Epic Plans",4,{objectDrops={33},class=9})
add(104,"Fabled Pendant",5,{questRewards={41,41}})
add(105,"Outside Crown",4,{npcDrops={33},objectDrops={31},questRewards={44}})
add(106,"Earlier Trinket",4,{questRewards={42}})
add(107,"Vendor Tome",4,{vendors={31}})
add(108,"Reward and Drop",3,{npcDrops={31},objectDrops={33},questRewards={41,43}})
add(109,"Objective Ring",3,{questRewards={43}})
add(110,"Delayed Cloak",4,{npcDrops={31}})
add(111,"Failure Cloak",nil,{npcDrops={31}})
add(112,"Timeout Cloak",nil,{npcDrops={31}})
add(113,"Cached Quality",3,{npcDrops={32}})
add(114,"Unknown Quality",nil,{objectDrops={33}})
add(115,"Other Instance",4,{npcDrops={34},questRewards={45}})
add(116,"Reported Blade",3,{})
add(117,"Outside Report",3,{})
add(118,"Reported Green",2,{})
add(120,"Zone Only",3,{npcDrops={35}})
add(121,"Restricted",secret,{npcDrops={31}})
add(122,"Poor Boots",0,{npcDrops={31}})
add(123,"Plain Boots",1,{npcDrops={31}})
add(124,"Quest seal",1,{npcDrops={32},class=12})
add(125,"Common supplies",1,{npcDrops={31},class=7})
add(126,"Event Reward",3,{questRewards={46}})
add(127,"Objective Reward",3,{questRewards={47}})
add(128,"Errand Reward",3,{questRewards={48}})
for id=10001,10305 do add(id,"Mine Trophy "..id,3,{npcDrops={34}}) end
LibQuestieDB.Item=provider(items)
-- 119 exists only in the client and the reported NPC loot list.
local clientOnly={[119]={name="Uncatalogued Idol",class=4,quality=4}}
T.ReportedDrops={[31]={101,116,118,119},[33]={117}}
T.Factions:Set("quest","all")
T.Registry:Invalidate()
local calls,requests,ready,lookedUp=0,{},{},{}
UnitLevel=function()return 10 end
C_QuestLog.IsQuestFlaggedCompleted=function(id)return id==41 end
C_PlayerInfo.CanUseItem=function()return false end
C_Item.GetItemInfo=function(id)
    calls=calls+1
    lookedUp[id]=true
    local item=items[id] or clientOnly[id]
    if not item or (id==110 and not ready[id]) or id==111 or id==112 then return end
    local quality=qualities[id] or item.quality
    if id==113 then quality=nil end
    return item.name,"item:"..id,quality,70,60,"Armor","Plate",1,"INVTYPE_HEAD",1234,9,item.class
end
C_Item.GetItemQualityByID=function(id)
    lookedUp[id]=true
    if id==110 and not ready[id] then return end
    local item=items[id] or clientOnly[id]
    return qualities[id] or (item and item.quality)
end
C_Item.RequestLoadItemDataByID=function(id)
    requests[id]=(requests[id] or 0)+1
    if id==110 then
        C_Timer.NewTimer(.04,function()ready[id]=true;event("ITEM_DATA_LOAD_RESULT",id,true)end)
    elseif id==111 then event("ITEM_DATA_LOAD_RESULT",id,false) end
end

local function rows()return T:KnowledgeRows(L.current)end
local function action(label)
    for _,r in ipairs(rows()) do
        if r.action and r.title:lower():find(label,1,true) then return r.action end
    end
end
local k=T.knowledge
local function visible(query)
    if query then
        k.search:SetText(query)
        k.search.scripts.OnEnterPressed(k.search)
    end
    local found={}
    for _,r in ipairs(rows()) do
        local id=r.key and tonumber(r.key:match("^item:(%d+)$"))
        if id then found[id]=(found[id] or "")..r.title.." "..r.body end
    end
    return found
end
local function contains(s,fragment)return s and s:lower():find(fragment:lower(),1,true)end
local function rendered(fragment)
    for _,b in ipairs(k.buttons) do
        if b.shown and contains(b.caption:GetText(),fragment) then return b end
    end
end

L:Navigate({mode="chapter",chapter="atlas"})
local open=action("dungeon loot")
check(open,"Atlas includes the dungeon loot directory")
open()
check(L.current.mode=="dungeons","directory opens from Atlas")
L:Navigate({mode="entity",key="dungeon:2437"})
check(action("loot"),"a dungeon entry links to its loot")
L:Navigate({mode="dungeonloot",area=mines})
check(#timers>0,"opening a dungeon yields to the UI")
advance()
local before=calls
L:Navigate({mode="index"});drain()
check(L.current.mode=="index" and calls==before,"navigation stops a pending scan")
T:CompendiumCommand("loot","RFC")
check(L.current.mode=="dungeons" and L.current.query=="RFC","slash shortcut opens a searchable directory")
local choose=action("ragefire chasm")
check(choose and not action("deadmines"),"abbreviation narrows the dungeon list")
combat=true
choose();drain()
check(L.current.mode=="dungeonloot" and L.current.area==rfc,"choosing a dungeon opens its loot page")
check(calls==before and not requests[110],"combat pauses item lookups")
combat=false;event("PLAYER_REGEN_ENABLED");drain()
local job=D.job
check(job and job.done and job.area==rfc,"scan resumes after combat and completes")
local found={}
for _,item in ipairs(job.items) do
    assert(not found[item.id],"duplicate item in the dungeon result")
    found[item.id]=item
end
check(found[101] and found[101].quality==3 and found[101].title=="Bright Circlet","rare threshold includes gear above the player's level")
check(#found[101].drops==2 and #found[101].rewards==0,"duplicate and outside NPCs removed")
check(found[103] and found[103].quality==4 and found[103].drops[1].kind=="object"
    and found[103].drops[1].id==33,"epic non-equipment chest drop in a dungeon wing")
check(found[104] and found[104].quality==5 and #found[104].rewards==1
    and found[104].rewards[1].kind=="quest" and found[104].rewards[1].id==41,"legendary quest reward counted once")
check(found[109] and found[109].rewards[1].title=="Beyond the Gates","objective-only destination quests contribute rewards")
check(found[126] and found[127] and not found[128],"quest events and quest-item objectives count but generic materials do not")
check(found[108] and #found[108].drops==2 and #found[108].rewards==2,"all source types merge into one result")
check(not found[102] and not found[122] and not found[123],"poor, common and uncommon loot excluded")
check(not found[105] and not found[106] and not found[107] and not found[115],"outdoor, prerequisite-only, vendor and other dungeon items excluded")
check(not lookedUp[105] and not lookedUp[115] and not lookedUp[10001],"client lookups limited to the selected dungeon")
check(found[110] and requests[110]==1,"delayed item resolved through ITEM_DATA_LOAD_RESULT")
check(found[113],"client quality fallback works")
check(found[116] and #found[116].drops==1 and found[116].drops[1].id==31,"supplemental loot linked to the dungeon NPC")
check(not found[117] and not found[118],"supplemental drops use the same location and quality tests")
check(found[119] and found[119].title==clientOnly[119].name and found[119].quality==4,"reported item absent from the reference uses client data")
check(found[120] and found[120].drops[1].id==35,"NPC zone membership survives missing spawn coordinates")
check(not found[111] and not found[112] and not found[114] and not found[121],"failed, timed-out, unknown and restricted qualities excluded")
check(job.missing==4,"missing count includes unresolved IDs exactly once and excludes known lower-quality items")
check(requests[112] and requests[112]<5,"missing response has bounded requests")

local all=visible()
check(contains(all[101],"rare") and contains(all[101],"Ember Sentinel"),"visible item row includes quality and NPC source")
check(contains(all[103],"Inner Coffer") and contains(all[104],"The Last Ember"),"chest and quest names shown on their item rows")
check(all[119] and T.Registry:Get("item:119").title==clientOnly[119].name,"client-only item has a readable detail destination")
check(contains(all[119],"*") and not contains(all[101],"*"),"only supplemental drops are marked")
T.Registry:Invalidate()
combat=true
local pausedRows,pausedTitle=T:KnowledgeRows({mode="entity",key="item:119",lootArea=rfc})
combat=false
check(pausedTitle==clientOnly[119].name and pausedRows[1].key=="npc:31","client-only item retains its source when live reads are paused")
check(k.lootFilters[1].shown and k.lootFilters[1].mark.shown and not k.kind.shown,"dungeon filters replace catalog controls")
k.lootFilters[2].scripts.OnClick()
local drops=visible()
check(L.current.source=="drops" and k.lootFilters[2].mark.shown and not k.lootFilters[1].mark.shown,"Drops tab selected")
check(drops[101] and drops[103] and drops[108] and not drops[104],"drops-only mode retains mixed-source items")
k.lootFilters[3].scripts.OnClick()
local rewards=visible()
check(L.current.source=="rewards" and k.lootFilters[3].mark.shown and not k.lootFilters[2].mark.shown,"Rewards tab selected")
check(rewards[104] and rewards[108] and rewards[109] and not rewards[101],"quest-only mode retains mixed-source items")
check(not next(visible("Inner Coffer")),"hidden drop sources do not leak into reward search")
visible("108")
local both=rendered("Reward and Drop")
check(both and both.lootIcon.shown,"matching loot row renders an icon")
both.scripts.OnEnter()
check(GameTooltip.link=="item:108","hover opens the item's tooltip")
both.scripts.OnClick()
check(L.current.mode=="entity" and L.current.key=="item:108" and L.current.lootArea==rfc and not k.lootFilters[3].shown,
    "item detail retains its dungeon and hides loot filters")
local sources={}
for _,r in ipairs(rows()) do
    if r.key then assert(not sources[r.key],"duplicate source on item page "..r.key) end
    if r.key then sources[r.key]=(sources[r.key] or "")..r.body end
end
check(contains(sources["npc:31"],"Ember Sentinel") and contains(sources["object:33"],"Inner Coffer")
    and contains(sources["quest:41"],"The Last Ember") and contains(sources["quest:43"],"Beyond the Gates"),
    "detail includes every source including those hidden by the selected tab")
L:History(-1)
check(L.current.mode=="dungeonloot" and L.current.area==rfc and L.current.source=="rewards"
    and k.search:GetText()=="108" and rendered("Reward and Drop"),"Back restores dungeon, source selection and search")
k.lootFilters[1].scripts.OnClick()
local query=visible("bRiGhT")
check(query[101] and not query[103],"item name search ignores case")
query=visible("109")
check(query[109] and not query[101],"item ID search")
query=visible("Inner Coffer")
check(query[103] and query[108] and not query[109],"search by source name")
check(not next(visible("no matching trophy")),"unmatched filter leaves no stale items")
check(not T.db.knowledge.last.items,"catalog is not copied into saved navigation")
local index=D.index
action("recheck item quality")()
drain()
check(D.index==index and D.job.done and D.job.missing==4,"retry reuses the source index and reports remaining unknown qualities")

L:Navigate({mode="dungeonloot",area=mines});drain()
check(D.job and D.job.area==mines and D.job.done,"new dungeon replaces the previous result")
local large=visible()
check(#D.job.items>300 and large[10001] and large[10305] and not large[101],"all dungeon items available beyond generic search limit")
k.next.scripts.OnClick()
local second=rendered("Mine Trophy")
check(T.leaf==2 and second,"a large loot table can be paged")
local selected=second.caption:GetText()
second.scripts.OnClick()
L:History(-1)
check(L.current.area==mines and T.leaf==2 and rendered(selected),"Back returns to the same leaf of a long loot table")
T.Registry:SetEnabled("reference",false)
check(not D.job and not D.index,"disabling the reference releases the catalog")
L:Navigate({mode="dungeons"})
local guidance=false
for _,r in ipairs(rows())do
    if contains(r.title.." "..r.body,"QuestieDB") then guidance=true end
end
check(guidance,"missing reference library explained")
T.Registry:SetEnabled("reference",true)
print("DUNGEON LOOT PASSED: "..count.." assertions; simulated quest, item and book APIs.")
