dofile("work/tests.lua")
local T=AncientTome
local count=0
local function check(ok,label) count=count+1;assert(ok,label) end
local function load(name) assert(loadfile("outputs/AncientTome/"..name))("AncientTome",T) end
local clock=100
GetServerTime=function()return clock end
GetBuildInfo=function()return "1.60.1","71309","date",16001 end
InCombatLockdown=function()return false end
local jobs={}
C_Timer={NewTimer=function(_,fn)local job={fn=fn};function job:Cancel()self.cancelled=true end;jobs[#jobs+1]=job;return job end}
local function drain()
 local iterations=0
 while #jobs>0 do local j=table.remove(jobs,1);if not j.cancelled then j.fn() end;iterations=iterations+1;assert(iterations<10000,"unbounded job") end
end
local secret=setmetatable({},{__tostring=function()error("secret formatted")end})
issecretvalue=function(x)return x==secret end
canaccesstable=function()return true end
C_QuestLog={IsOnQuest=function(id)return id==900001 end,IsQuestFlaggedCompleted=function(id)return id==900002 end}
C_AddOns={GetAddOnMetadata=function(_,key)if key=="X-Flavor"then return "Forever"end end}
C_Map={GetMapInfo=function(id)if id==999001 then return{name="Fixture map",mapID=id}end end,GetAreaInfo=function(id)return "Fixture area "..id end}
load("Core/Compat.lua");load("Core/Persistence.lua");load("Core/Diagnostics.lua");load("Core/Registry.lua");load("Core/Logic.lua")
T.Persistence:Initialize({});T.Diagnostics:Initialize()
check(T.db.notes.left=="a new note" and T.db.version==3,"legacy notes survive migration")
check(T.db.bookmark==4,"legacy bookmark survives migration")
check(T.account.version==3,"account schema")
check(not T.Compat:IsSafe(secret),"secret rejected")
check(not T.Compat:IsSafe({a={b=secret}}),"nested secret rejected")
SecretProbe=function()return secret,"public"end
local a,b=T.Compat:Call("SecretProbe");check(a==nil and b=="public","multiple return holes preserved")
check(T.Compat:Plain(secret)=="Unavailable while restricted","no secret formatting")
check(T.Compat:Call("DoesNotExist")==nil,"missing API safe")
BrokenProbe=function()error("test failure")end
check(T.Compat:Call("BrokenProbe")==nil,"API errors contained")
T.Registry:RegisterModule({id="broken",init=function()error("fixture init failure")end})
T.Registry:RegisterModule({id="independent"})
load("Data/QuestieDB.lua")
load("Data/Factions.lua")
T.Registry:Initialize()
check(T.Registry.modules.broken.status=="failed" and T.Registry.modules.independent.status=="ready-unverified","module initialization isolated")
check(not T.QuestieProvider.ready(),"absent QuestieDB graceful")
local rows={
 Quest={[900001]={name="Fixture quest",questLevel=10,requiredLevel=8,startedBy={{900003}},finishedBy={{900004}},objectivesText={"Test-only objective"},objectives={{{900003}},nil,{{900005}}},preQuestGroup={900002},preQuestSingle=nil,childQuests={900006},nextQuestInChain=900007,zoneOrSort=900008,sourceItemId=900005},[900002]={name="Earlier fixture quest",questLevel=5}},
 Npc={[900003]={name="Fixture creature",minLevel=10,maxLevel=12,spawns={[900008]={{0,0},{-1,-1},{50,60}}},questStarts={900001}},[900004]={name="Fixture finisher"}},
 Item={[900005]={name="Fixture item",itemLevel=10,requiredLevel=8,npcDrops={900003},vendors={900004},questRewards={900001}}},Object={}}
LibQuestieDB={RequireContract=function(v)return v==1 end,ModeIndicator={GetStatus=function()return{mode="baked"}end},Support={Get=function()return{private={areaIdToUiMapId="return {[900008]=999001}",dungeons={[900009]={"Fixture dungeon",nil,900008,{{900008,0,0}}}}}}end}}
for kind,data in pairs(rows)do
 LibQuestieDB[kind]={Get=function(id,field)return data[id]and data[id][field]end,Exists=function(id)return data[id]~=nil end,GetAllIds=function()local ids={};for id in pairs(data)do ids[#ids+1]=id end;table.sort(ids);return ids end}
end
check(T.QuestieProvider.ready(),"baked flavor selected by TOC metadata")
C_AddOns.GetAddOnMetadata=function()return "Vanilla"end
check(not T.QuestieProvider.ready(),"non-Forever provider rejected")
C_AddOns.GetAddOnMetadata=function()return "Forever"end
local q=T.Registry:Get("quest:900001")
check(q.title=="Fixture quest" and q.provenance=="static","quest entity normalized")
local function edge(e,key,relation)for _,r in ipairs(e.relations)do if r.key==key and (not relation or r.relation==relation)then return true end end end
check(edge(q,"npc:900003","Begins with"),"quest to giver")
check(edge(q,"quest:900002","Requires all (completed)"),"prerequisite relationship")
check(edge(q,"quest:900007","Superseded by"),"scalar nextQuestInChain uses actual semantics")
check(edge(q,"item:900005","Needed item"),"quest objective item")
local n=T.Registry:Get("npc:900003")
check(#n.locations==2 and n.locations[1].x==0,"zero coordinates retained; instance sentinel excluded")
check(not n.health,"placeholder health never shown")
check(T.QuestieProvider.MapForArea(900008)==999001,"AreaID converted to validated UiMapID")
local d=T.Registry:Get("dungeon:900009");check(d.title=="Fixture dungeon","documented dungeon support table read")
local item=T.Registry:Get("item:900005");check(edge(item,"npc:900003")and edge(item,"quest:900001"),"item acquisition graph")
local result,meta
T.Logic:Search("fixture",{},function(r,m)result,meta=r,m end);check(result==nil,"search asynchronous")
drain();check(#result>=5 and meta.done,"universal search across entity types")
T.Logic:Search("900001",{kind="quest",status="active"},function(r)result=r end);drain();check(#result==1,"quest status filter")
T.Logic:Search("",{kind="quest",minLevel=8,maxLevel=15},function(r)result=r end);drain();check(#result==1,"context level filter")
local obsolete=false
T.Logic:Search("fixture",{},function()obsolete=true end);T.Logic:Cancel();drain();check(not obsolete,"obsolete query cancelled")
local related
T.QuestieProvider.Related("quest",900001,function(r)related=r end);drain();check(#related==1 and related[1].relation=="Rewards","reverse reward relationship")
T.QuestieProvider.Related("npc",900003,function(r)related=r end);drain();check(#related==1 and related[1].relation=="May drop","reverse creature loot")
T.Registry:SetEnabled("reference",false);check(T.Registry:Get("quest:900001")==nil,"disabled provider cache cleared")
T.Registry:SetEnabled("reference",true);check(T.Registry:Get("quest:900001")~=nil,"provider reenabled")
InCombatLockdown=function()return true end
local during=false;T.Logic:Search("fixture",{},function()during=true end);drain();check(not during and T.Logic.waiting~=nil,"search pauses in combat")
InCombatLockdown=function()return false end;T.Logic:Resume();drain();check(during,"search resumes without polling")
for i=1,90 do T.Logic:Navigate({mode="entity",key="item:"..i})end
check(#T.Logic.back==60,"history bounded")
T.Logic:History(-1);check(T.Logic.current.key=="item:89","back navigation")
T.Logic:History(1);check(T.Logic.current.key=="item:90","forward navigation")
check(T.Persistence:Bookmark("item:900005"),"entity bookmark added")
check(not T.Persistence:Bookmark("item:900005"),"entity bookmark toggled")
local total,missing,partial=T.Logic:MaterialCost({{id=1,quantity=2},{id=2,quantity=3}},function(id)if id==1 then return 50 end end)
check(total==nil and missing==1 and partial==100,"unknown ingredient prices never treated as zero")
total=T.Logic:MaterialCost({{id=1,quantity=2}},function()return 50 end);check(total==100,"material cost units")
for i=1,220 do clock=i;T.Persistence:Journal("test","Test-only journal",tostring(i))end
check(#T.db.journal==200,"journal bounded")
for i=1,120 do T.Diagnostics:Record("fixture","test","failure")end
check(#T.account.diagnostics==100,"diagnostics bounded")
check(T.account.runtime.interface==16001,"runtime diagnostics captured")
print("COMPENDIUM CORE PASSED: "..count.." assertions; test fixtures only, no game compatibility claim.")
T.TestDrain=drain
