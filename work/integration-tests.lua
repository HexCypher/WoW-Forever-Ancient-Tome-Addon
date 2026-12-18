dofile("work/compendium-tests.lua")
local T=AncientTome
local function load(name)assert(loadfile("outputs/AncientTome/"..name))("AncientTome",T)end
local count=0
local function check(ok,label)count=count+1;assert(ok,label)end
local methods=getmetatable(T.frame).__index
function methods:GetScript(name)return self.scripts[name]end
function methods:SetWidth(value)self.width=value end
function methods:SetHeight(value)self.height=value end
function methods:GetStringHeight()
 local lines=0;for part in self:GetText():gmatch("[^\n]+")do lines=lines+math.ceil(#part/38)end
 return math.max(1,lines)*16
end
GetInventoryItemLink=function(_,slot)if slot==1 then return "item:900005"end end
C_Item={GetItemInfo=function(id)return "Fixture item "..id,"item:"..id,2,15,10,"Armor","Cloth",1,"INVTYPE_HEAD",0,25 end,GetItemStats=function(link)return{ITEM_MOD_INTELLECT_SHORT=link=="item:900006"and 8 or 5}end}
C_Map.GetBestMapForUnit=function()return 999001 end
C_Map.GetPlayerMapPosition=function()return{x=0,y=0.5}end
C_Map.CanSetUserWaypointOnMap=function()return true end
CreateVector2D=function(x,y)return{x=x,y=y}end
local pinned
C_Map.SetUserWaypoint=function(point)pinned=point;return true end
C_SuperTrack={SetSuperTrackedUserWaypoint=function()end}
C_QuestLog.GetNumQuestLogEntries=function()return 1 end
C_QuestLog.GetInfo=function()return{questID=900001,title="Fixture live quest",level=10}end
C_QuestLog.GetQuestObjectives=function()return{{text="A fixture objective"}}end
IsInRaid=function()return false end
GetNumSubgroupMembers=function()return 0 end
UnitName=function()return "Fixture player"end
UnitClass=function()return "Mage"end
UnitGroupRolesAssigned=function()return "DAMAGER"end
UnitLevel=function()return 10 end
C_EncounterJournal={GetDungeonEntrancesForMap=function()return{}end,GetEncountersOnMap=function()return{}end}
load("Core/AreaPlanner.lua");load("Data/Live.lua");load("Data/Equipment.lua");load("Data/Bridges.lua");load("Chapters/Catalog.lua");load("Presentation/FactionPicker.lua");load("Presentation/Knowledge.lua");load("Presentation/Equipment.lua");load("Presentation/AccountNotes.lua");load("Core/Events.lua")
load("Data/DungeonLoot.lua");load("Presentation/DungeonLoot.lua")
T.Registry:Initialize();T:CollectInitial()
check(T.Live.equipment[1].id==900005,"equipment snapshot")
check(T.Live.quests[900001].title=="Fixture live quest","quest snapshot")
check(T.db.discoveries["map:999001"],"map discovery")
check(#T.Live.party==1,"solo public roster")
local ok,key=T.Live:RecordPlace("Fixture place");check(ok and key=="poi:999001_0_5000","personal coordinates preserve zero")
ok=T.Bridges:Waypoint(T.db.discoveries[key].locations[1],"Fixture");check(ok and pinned.position.x==0,"explicit waypoint bridge")
InCombatLockdown=function()return true end
check(not T.Bridges:Waypoint(T.db.discoveries[key].locations[1],"Fixture"),"waypoint blocked in combat")
InCombatLockdown=function()return false end
T:OpenKnowledge({mode="index"})
check(T.knowledgeMode and T.knowledge.shown and not T.pages.shown,"book overlay preserves artwork")
check(#T.Registry.chapterOrder==10,"all ten registered chapters")
for _,id in ipairs(T.Registry.chapterOrder)do
 T.Logic:Navigate({mode="chapter",chapter=id});check(#T.knowledgePages>0,"chapter "..id)
end
T.Logic:Navigate({mode="search",kind="quest",query="Fixture"});T.TestDrain()
check(#T.searchResults>0,"search renders real registry results")
T.Logic:Navigate({mode="entity",key="quest:900001"});T.TestDrain()
check(T.related and #T.related>0,"entity reverse rewards rendered")
local found=false
for _,page in ipairs(T.knowledgePages)do for _,r in ipairs(page)do if r.key=="item:900005"then found=true end end end
check(found,"clickable reward destination exists")
T:CompendiumCommand("annotate","Fixture margin");check(T.db.entryNotes["quest:900001"]=="Fixture margin","per-entry marginalia")
T.bookmarkButton.scripts.OnClick();check(T.db.bookmarks[#T.db.bookmarks]=="quest:900001","bookmark UI saves")
T:KnowledgeTurn(1);check(T.leaf==2,"long entries paginate")
T.Logic:Navigate({mode="compare",key="item:900006"})
local compare=T.Bridges:Compare(900006);local delta=false
for _,r in ipairs(compare)do if r[1]=="Intellect"and r[2]=="+3"then delta=true end end
check(delta,"comparison respects exact stat differences")
T:ShowFieldGuide();check(T.pages.shown and not T.knowledge.shown,"original guide remains accessible")
T:GoTo(6,true);check(T.left.noteScroll.shown and T.db.notes.left=="a new note","original notes preserved")
T:OpenKnowledge({mode="index"});T.Registry:SetEnabled("bestiary",false);T:RenderKnowledge(true)
check(not T.knowledge.tabs.bestiary.shown,"disabled chapter disappears")
T.Registry:SetEnabled("bestiary",true)
T:CompendiumCommand("filter","kind=quest min=8 max=15 status=active");T.TestDrain()
check(T.Logic.current.minLevel==8 and #T.searchResults==1,"slash contextual filters")
T:StartCompendium();check(T.eventFrame.events.PLAYER_REGEN_ENABLED,"event facility registered")
T.eventFrame.scripts.OnEvent(T.eventFrame,"QUEST_TURNED_IN",900001,10,20)
check(T.db.journal[#T.db.journal].target=="quest:900001","quest milestone event")
T.eventFrame.scripts.OnEvent(T.eventFrame,"ENCOUNTER_END",987654,"Fixture encounter",1,5,1)
check(T.db.discoveries["encounter:987654"].facts[1][2]=="Victory","encounter namespace and outcome")
T:OpenKnowledge({mode="diagnostics"})
check(#T.knowledgePages>0,"diagnostic report rendered")
print("COMPENDIUM INTEGRATION PASSED: "..count.." assertions; simulated APIs only.")
