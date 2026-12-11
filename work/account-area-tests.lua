dofile("work/launcher-tooltip-tests.lua")
local T=AncientTome
local count=0
local function check(ok,label)count=count+1;assert(ok,label)end
local function load(name)assert(loadfile("outputs/AncientTome/"..name))("AncientTome",T)end
local firstCharacter=T.db
local account={version=1,modules={quests=true},notes={left="Alt mage needs 10 linen cloth",right="Keep all boar meat"}}
T.Persistence:Initialize(account)
check(account.version==2 and account.modules.quests,"account schema migration preserves preferences")
check(account.notes.left=="Alt mage needs 10 linen cloth","existing shared text survives initialization")
T:CompendiumCommand("account","")
check(T.accountNotes:IsShown() and not T.knowledge.search.shown,"shared chapter has editable leaves, not search fields")
local edit=T.accountNotes.leaves[1].edit
edit:SetText("Alchemist: all herbs\nMage: 10 linen cloth");edit.scripts.OnTextChanged(edit,true)
check(account.notes.left==edit:GetText(),"user typing autosaves to account database")
check(firstCharacter.notes.left=="a new note","shared edits never overwrite personal notes")
check(not T:SetAccountNote("bad","discard") and not account.notes.bad,"unknown shared leaf rejected")
edit.focus=true;T:RenderKnowledge(true)
check(edit:HasFocus(),"redraw retains typing focus")
edit.scripts.OnCursorChanged(edit,0,-420,1,20)
check(T.accountNotes.leaves[1].scroll.scroll==184,"cursor follows long shared notes")
T:ShowCover();check(not edit:HasFocus() and not T.accountNotes.shown,"closing cover releases shared edit focus")
T:OpenKnowledge({mode="chapter",chapter="accountnotes"});edit.focus=true
T.Logic:Navigate({mode="index"})
check(not edit:HasFocus() and not T.accountNotes.shown,"navigating away hides editor and releases focus")
T:Initialize({notes={left="Second character private notes"}});T.Persistence:Initialize(account)
T:OpenKnowledge({mode="chapter",chapter="accountnotes"})
check(edit:GetText()=="Alchemist: all herbs\nMage: 10 linen cloth","a different character sees the same shared notes")
check(T.db.notes.left=="Second character private notes","second character personal notes stay independent")
local snapshot=account.notes.right
T.Persistence:Initialize(account)
check(account.notes.right==snapshot,"reload migration retains other shared page")
T.db=firstCharacter;T.Persistence:Initialize(account)

-- Synthetic coverage: outside pickups, alternate dungeon IDs, subzones,
-- objective-only matches, material false positives, ALL/ONE, signed IDs and cycles.
local data={Quest={
 [1]={name="Destination quest",zoneOrSort=100,requiredLevel=12,questLevel=15,startedBy={{20}},preQuestGroup={10,-11}},
 [2]={name="Alias quest",zoneOrSort=101,preQuestSingle={12,13}},
 [3]={name="Boss objective",objectives={{{21}}}},
 [4]={name="Quest-item objective",objectives={nil,nil,{{30}}}},
 [5]={name="Common cloth",objectives={nil,nil,{{31}}}},
 [6]={name="Giver alone does not count",startedBy={{21}},zoneOrSort=200},
 [7]={name="Subzone quest",zoneOrSort=102},
 [8]={name="Quest event",triggerEnd={"Event",{[100]={{-1,-1}}}}},
 [9]={name="Parent outside dungeon",zoneOrSort=200},
 [10]={name="Earlier ALL",zoneOrSort=200,preQuestGroup={11},exclusiveTo={13},startedBy={{20}}},
 [11]={name="Signed prerequisite",zoneOrSort=200,preQuestGroup={10}},
 [12]={name="First alternative",zoneOrSort=200},[13]={name="Second alternative",zoneOrSort=200},
 [14]={name="Escort followup",zoneOrSort=100,parentQuest=15},
 [15]={name="Keep this active",zoneOrSort=200},
 },Npc={[20]={name="Outside giver",spawns={[200]={{10,20}}}},[21]={name="Dungeon boss",spawns={[101]={{-1,-1}}}}},
 Item={[30]={name="Quest token",class=12,npcDrops={21}},[31]={name="Cloth",class=7,npcDrops={21}}},Object={}}
LibQuestieDB.Support.Get=function()return{private={areaIdToUiMapId="return {[100]=100,[101]=101,[102]=102,[200]=200}",
 dungeons={[100]={"Ragefire Chasm",{101},200,{{200,20,30}}}},subZoneToParentZone="return {[102]=100,[103]=104,[104]=103}"}}end
for kind,entries in pairs(data)do
 LibQuestieDB[kind]={Get=function(id,field)return entries[id] and entries[id][field]end,Exists=function(id)return entries[id]~=nil end,
 GetAllIds=function()local ids={};for id in pairs(entries)do ids[#ids+1]=id end;table.sort(ids);return ids end}
end
T.Registry.modules.reference=nil;T.Registry.providers.questiedb=nil
for _,entry in ipairs({{T.Registry.moduleOrder,"reference"},{T.Registry.providerOrder,"questiedb"}})do
 for i=#entry[1],1,-1 do if entry[1][i]==entry[2]then table.remove(entry[1],i)end end
end
load("Data/QuestieDB.lua");load("Core/AreaPlanner.lua")
local P=T.AreaPlanner
T.Registry:Invalidate()
local complete={[13]=true};local active={[11]=true,[15]=true}
C_QuestLog.IsQuestFlaggedCompleted=function(id)return complete[id] or false end
C_QuestLog.IsOnQuest=function(id)return active[id] or false end
C_Map.GetAreaInfo=function(id)return id==200 and "Outside region" or ("Area "..id)end
check(#P:Destinations("rFc")==1 and P:Destinations("rFc")[1].id==100,"destination abbreviation is case insensitive")
check(P:Destinations("ragefire")[1].kind=="dungeon","dungeon name matches without quest title match")
check(#P:Destinations("999999")==0,"unrecognized destination stays empty")
local group=T.QuestieProvider.AreaGroup(100)
check(group[100] and group[101] and group[102] and not group[200],"dungeon aliases and descendants exclude entrance region")
local result,err
P:Scan(100,function(p,e)result,err=p,e end)
check(result==nil,"destination scan yields instead of blocking UI")
T.TestDrain();check(result and not err,"destination scan completes")
local found,prep={},{}
for _,entry in ipairs(result.quests)do found[entry.id]=entry end
for _,entry in ipairs(result.preparation)do prep[entry.id]=entry end
check(#result.quests==7,"destination membership finds seven relevant quests")
check(found[1] and found[2] and found[7],"zone, alias and subzone quests included")
check(found[3] and found[4] and found[8],"boss, quest-item and event locations included")
check(not found[5] and not found[6] and not found[9],"generic materials, giver location and outdoor region do not imply destination")
check(found[1].pickup:find("Outside giver - Outside region",1,true),"remote pickup name and region retained")
check(#result.preparation==5 and prep[10] and prep[11] and prep[12] and prep[13] and prep[15],"recursive prerequisites include alternatives, active parent and no cycle duplicates")
check(P:RequirementMet(10,"all"),"positive ALL accepts a completed exclusive alternative")
check(not P:RequirementMet(-10,"all"),"negative ALL requires exact completion")
check(not P:RequirementMet(-11,"all"),"active quest does not satisfy a signed completion prerequisite")
check(P:RequirementMet(15,"active"),"parentQuest explicitly requires active log state")
check(P:RequirementsText(2):find("Complete one",1,true) and P:RequirementsText(2):find("[met]",1,true),"ANY requirement succeeds with one alternative complete")
check(P:RequirementsText(1):find("Complete all",1,true) and P:RequirementsText(1):find("[check]",1,true),"ALL requirement remains unmet with missing exact completion")
check(P:Summary(found[1]):find("above your level",1,true),"minimum-level warning uses current character")
local cancelled=false
P:Scan(100,function()cancelled=true end);T.Logic:Cancel();T.TestDrain()
check(not cancelled,"cancelled destination scan never publishes old results")
InCombatLockdown=function()return true end
local combatResult
P:Scan(100,function(p)combatResult=p end);T.TestDrain()
check(not combatResult and T.Logic.waiting,"destination scan pauses in combat")
InCombatLockdown=function()return false end;T.Logic:Resume();T.TestDrain()
check(combatResult and #combatResult.quests==7,"paused scan resumes on existing event")
T:CompendiumCommand("area","RFC")
check(T.Logic.current.mode=="areas" and T.knowledge.seek.caption.text=="Seek area >","area command opens contextual destination search")
T.knowledge.search:SetText("Outside");T.knowledge.search.scripts.OnEnterPressed()
check(T.Logic.current.mode=="areas" and T.Logic.current.query=="Outside","Enter searches destinations rather than quest names")
T.Logic:Navigate({mode="areaquests",area=100,title="Ragefire Chasm"});T.TestDrain()
check(T.areaPlan and #T.areaPlan.quests==7,"area route renders completed plan")
local route=T.Logic.current
local function rowsFor()return T:KnowledgeRows(route)end
local all=rowsFor();local linked=false;local filter
for _,row in ipairs(all)do if row.key=="quest:1"then linked=true end;if row.title=="Progress filter"then filter=row end end
check(linked,"plan quests link into existing detail pages")
filter.action();check(route.status=="Outstanding","progress filter cycles to outstanding")
local shown={};for _,row in ipairs(rowsFor())do if row.key then shown[row.key]=true end end
check(not shown["quest:13"] and shown["quest:1"],"outstanding filter removes completed prerequisites")
T:ShowCover();check(T.planRoute==nil,"closing cover releases plan job state")
T:OpenKnowledge(route);T.TestDrain();check(T.areaPlan and T.planRoute==T.Logic.current,"reopening rebuilds cancelled destination plan")
T.Registry:SetEnabled("reference",false)
local absent,missing
P:Scan(100,function(p,e)absent,missing=p,e end)
check(absent==nil and missing and #P:Destinations("")==0,"missing provider fails explicitly without fabricated records")
T:CompendiumCommand("account","");check(T.accountNotes:IsShown(),"shared notes remain usable without QuestieDB")
T.Registry:SetEnabled("reference",true)
local oldGet=LibQuestieDB.Quest.Get
LibQuestieDB.Quest.Get=function()error("test corrupt provider")end
P:Scan(100,function(p,e)absent,missing=p,e end);T.TestDrain()
check(absent==nil and missing:find("could not be read",1,true),"provider errors end lookup with an actionable message")
LibQuestieDB.Quest.Get=oldGet
print("ACCOUNT AND AREA PASSED: "..count.." assertions; simulated UI and client APIs.")
