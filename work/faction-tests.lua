dofile("work/equipment-tests.lua")
local T=AncientTome
local F,E,L,k=T.Factions,T.Equipment,T.Logic,T.knowledge
local count=0
local function check(ok,label)count=count+1;assert(ok,label)end
local jobs={}
C_Timer.NewTimer=function(_,fn)
    local task={fn=fn,Cancel=function(self)self.cancelled=true end}
    jobs[#jobs+1]=task;return task
end
local function drain()
    local n=0
    while #jobs>0 do
        local job=table.remove(jobs,1)
        if not job.cancelled then job.fn() end
        n=n+1;assert(n<600,"bounded scan")
    end
end
local function pick(choice)
    k.picker.button.scripts.OnClick()
    assert(k.picker.menu:IsShown(),"faction list opens")
    k.picker.choices[choice].scripts.OnClick()
    assert(not k.picker.menu.shown,"faction list closes")
    drain()
end
local chapters="ABCEPQT"
local texture=getmetatable(T.left.initial).__index
function texture:SetTexCoord(...)self.coords={...}end
for _,id in ipairs(T.Registry.chapterOrder) do
    local ch=T.Registry.chapters[id]
    L:Navigate({mode="chapter",chapter=id})
    local leaf=k.leaves[1]
    local cell=chapters:find(ch.title:sub(1,1),1,true)-1
    check(leaf.initial:IsShown() and leaf.title.text==ch.title:sub(2),"illuminated title "..id)
    check(leaf.initial.coords[1]==(cell%4)/4 and leaf.initial.coords[3]==math.floor(cell/4)/2,"capital coordinates "..id)
    check(leaf.initial.height==58 and leaf.title.width==233,"heading stays in opening space "..id)
end
L:Navigate({mode="index"})
check(not k.leaves[1].initial.shown and k.leaves[1].title.text=="The Compendium","no stale chapter ornament on index")
check(k.leaves[1].title.width==290 and not k.picker.button.shown,"ordinary header restores width and hides filter")
T:ChapterHeading(k.leaves[1],k,"Armory",false,false)
check(not k.leaves[1].initial.shown and k.leaves[1].title.text=="Armory","no ornament on continued pages")
T:ChapterHeading(k.leaves[1],k,"New chapter",false,true)
check(not k.leaves[1].initial.shown and k.leaves[1].title.text=="New chapter","unsupported initial keeps complete title")
check(F:Get("gear")=="all" and F:Get("quest")=="all","previous settings default to both factions")
local function records(data)
    return {Exists=function(id)return data[id]~=nil end,Get=function(id,key)return data[id] and data[id][key]end,
        GetAllIds=function()local ids={};for id in pairs(data)do ids[#ids+1]=id end;table.sort(ids);return ids end}
end
local quests={
    [1]={name="Route red",requiredRaces=8589934770,zoneOrSort=100,preQuestSingle={11,12,13}},
    [2]={name="Route blue",requiredRaces=4294967373,zoneOrSort=100,preQuestGroup={12}},
    [3]={name="Route shared",zoneOrSort=100,startedBy={{20,21}}},
    [4]={name="Single Horde race",requiredRaces=2},
    [5]={name="Single Alliance race",requiredRaces=4},
    [6]={name="Two factions",requiredRaces=3},
    [7]={name="Unknown race",requiredRaces=256},
    [8]={name="Giver only",startedBy={{20}}},
    [9]={name="Neutral giver",startedBy={{22}}},
    [11]={name="Horde parent",requiredRaces=8589934592},
    [12]={name="Alliance parent",requiredRaces=4294967296},
    [13]={name="Shared parent",requiredRaces=12884901888}
}
LibQuestieDB.Quest=records(quests)
LibQuestieDB.Npc=records({[20]={name="Red vendor",friendlyToFaction="H"},
    [21]={name="Blue vendor",friendlyToFaction="A"},[22]={name="Common vendor",friendlyToFaction="AH"}})
LibQuestieDB.Enum={factionRaceMasks={Horde=8589934770,Alliance=4294967373}}
T.Live.quests={}
T.Registry:Invalidate()
check(F:Quest(1)=="Horde" and F:Quest(2)=="Alliance","provider masks")
check(F:Quest(4)=="Horde" and F:Quest(5)=="Alliance","single race restrictions")
check(F:Quest(11)=="Horde" and F:Quest(12)=="Alliance","high Skyborne bits")
check(F:Quest(6)=="Shared" and F:Quest(13)=="Shared","cross-faction race masks")
check(F:Quest(3)=="Shared" and F:Quest(8)=="Horde" and F:Quest(9)=="Shared","giver friendliness fallback")
check(F:Quest(7)=="Unknown" and F:Quest(999)=="Unknown","unknown restrictions and missing quests")
check(not F:Matches("Horde","Shared") and F:Matches("HordeShared","Shared"),"strict versus inclusive")
check(not F:Matches("AllianceShared","Unknown") and F:Matches("all","Unknown"),"unknown coverage stays separate")

local items={
    [90]={name="Horde reward",questRewards={1}},
    [91]={name="Alliance reward",questRewards={2}},
    [92]={name="Either reward",questRewards={1,2}},
    [93]={name="Red shop",vendors={20}},
    [94]={name="Blue shop",vendors={21}},
    [95]={name="Both shops",vendors={20,21}},
    [96]={name="Loot",npcDrops={20},vendors={21}},
    [97]={name="Horde in the name"},
    [98]={name="Explicit tooltip",vendors={20}},
    [99]={name="Opposing sources",questRewards={1},vendors={21}}
}
for _,item in pairs(items) do item.class=4;item.requiredLevel=20 end
LibQuestieDB.Item=records(items)
check(F:Gear(90)=="Horde" and F:Gear(91)=="Alliance","gear from faction quests")
check(F:Gear(92)=="Shared" and F:Gear(95)=="Shared" and F:Gear(99)=="Shared","multiple sources")
check(F:Gear(93)=="Horde" and F:Gear(94)=="Alliance","faction vendors")
check(F:Gear(96)=="Shared","normal drop takes precedence over vendor affiliation")
check(F:Gear(97)=="Unknown","name is never used as proof")
check(F:Restriction("|cffff0000Horde Only|r")=="Horde","formatted restriction")
ITEM_REQ_ALLIANCE="Alliance uniquement"
check(F:Restriction(ITEM_REQ_ALLIANCE)=="Alliance","localized tooltip restriction")
UnitLevel=function()return 20 end
C_Item.GetItemInfo=function(id)
    if type(id)=="string" then return id,id,1,1,1,"Armor","Cloth",1,"INVTYPE_HEAD" end
    return items[id].name,"item:"..id,2,30,20,"Armor","Cloth",1,id==93 and "INVTYPE_HAND" or "INVTYPE_HEAD",1,0,4
end
C_Item.IsEquippableItem=function()return true end
C_Item.GetItemStats=function()return{ITEM_MOD_AGILITY_SHORT=4} end
C_PlayerInfo.CanUseItem=function()return true end
C_TooltipInfo.GetHyperlink=function(link)
    if link=="item:98" then return {lines={{},{rightText=ITEM_REQ_ALLIANCE}}} end
end
E:Open();drain()
check(k.picker.button:IsShown() and k.picker.kind=="gear","gear menu visible")
local job=E.job
check(job.done and #E.items==10,"both includes missing data")
pick("Horde")
check(E.job==job and #E.items==2 and E.items[1].faction=="Horde","gear filters existing results")
check(E.panel.slots[1].count.text=="1" and E.panel.slots[10].count.text=="1","per-slot counts use faction")
E.panel.slots[10].scripts.OnClick()
check(#E.items==1 and E.items[1].id==93,"combined slot and side")
pick("Alliance")
check(#E.items==0 and L.current.slot==10,"changing side preserves slot")
E.panel.slots[0].scripts.OnClick()
check(#E.items==3,"explicit tooltip overrides reward and vendor data")
local direct
for _,item in ipairs(E.items)do if item.id==98 then direct=item.source end end
check(direct=="Alliance only","visible restriction label")
pick("AllianceShared")
check(#E.items==7,"inclusive gear retains shared and excludes unknown")
E.panel.clear.scripts.OnClick()
check(#E.items==10 and F:Get("gear")=="all","clear filters also clears gear faction")
pick("Alliance")
L:Navigate({mode="chapter",chapter="quests"})
check(k.picker.kind=="quest" and F:Get("quest")=="all","independent quest picker")
pick("Horde")
k.search:SetText("Route");k.search.scripts.OnEnterPressed();drain()
check(L.current.kind=="quest" and #T.searchResults==1 and T.searchResults[1].key=="quest:1","chapter search respects Horde only")
pick("Alliance")
check(L.current.query=="Route" and #T.searchResults==1 and T.searchResults[1].key=="quest:2","switching sides reruns same query")
pick("HordeShared")
check(#T.searchResults==2,"inclusive quest filter")
L:Navigate({mode="areaquests",area=100,title="Ragefire Chasm",status="Outstanding"});drain()
check(#T.areaPlan.quests==2 and #T.areaPlan.preparation==2,"planner filters destinations and preceding steps")
for _,q in ipairs(T.areaPlan.quests) do
    if q.id==3 then check(q.pickup:find("Red vendor") and not q.pickup:find("Blue vendor"),"shared quest hides opposite giver") end
end
check(not T.AreaPlanner:RequirementsText(1,"HordeShared"):find("Alliance parent"),"alternative requirements hide excluded branches")
pick("Alliance")
check(#T.areaPlan.quests==1 and T.areaPlan.quests[1].id==2 and #T.areaPlan.preparation==1,"changed faction rebuilds planner")
check(L.current.status=="Outstanding" and F:Get("gear")=="Alliance","progress and gear setting preserved")
pick("all")
check(#T.areaPlan.quests==3 and #T.areaPlan.preparation==3,"both restores all quest chains")
for id=1001,1301 do quests[id]={name="Limit "..id,requiredRaces=1} end
quests[1302]={name="Limit Horde",requiredRaces=2}
L:Navigate({mode="search",query="Limit",kind="quest"})
pick("Horde")
check(#T.searchResults==1 and T.searchResults[1].key=="quest:1302","side applied before 300 results and cancels prior query")
local db=T.db
T.db={knowledge={}}
check(F:Get("quest")=="all" and F:Get("gear")=="all","another character has independent settings")
T.db=db
check(F:Get("quest")=="Horde" and F:Get("gear")=="Alliance","returning character remembers both filters")
print("FACTION AND INITIALS PASSED: "..count.." assertions; simulated UI, client and provider APIs.")
