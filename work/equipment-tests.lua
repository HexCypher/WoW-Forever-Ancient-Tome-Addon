dofile("work/auction-history-tests.lua")
local T=AncientTome
local E,L=T.Equipment,T.Logic
local count=0
local function check(ok,label)count=count+1;assert(ok,label)end
local jobs={}
C_Timer.NewTimer=function(_,fn)
    local t={fn=fn,Cancel=function(self)self.cancelled=true end}
    jobs[#jobs+1]=t;return t
end
local function advance()
    local t=table.remove(jobs,1)
    if t and not t.cancelled then t.fn() end
end
local function drain()
    local turns=0
    while #jobs>0 do advance();turns=turns+1;assert(turns<500,"unbounded gear scan") end
end
local function event(...)T.eventFrame.scripts.OnEvent(T.eventFrame,...)end

local level,dual,combat=20,true,false
UnitLevel=function()return level end
CanDualWield=function()return dual end
InCombatLockdown=function()return combat end
local ids,db,known,asked,stats={},{},{},{},{}
local int,sta,agi="ITEM_MOD_INTELLECT_SHORT","ITEM_MOD_STAMINA_SHORT","ITEM_MOD_AGILITY_SHORT"
local function add(id,title,loc,req,values,class)
    db[id]={name=title,requiredLevel=req,class=class or 4,equip=loc,ilvl=100,usable=true}
    ids[#ids+1]=id;known[id]=true;stats["item:"..id]=values
end
add(10,"Sage's Crown","INVTYPE_HEAD",18,{[int]=7})
add(11,"Tomorrow's robe","INVTYPE_ROBE",21,{[int]=9})
add(12,"Future helm","INVTYPE_HEAD",22,{[int]=12})
add(13,"Too early","INVTYPE_HEAD",23,{})
add(14,"Too old","INVTYPE_HEAD",17,{})
add(15,"Wrong class","INVTYPE_HEAD",20,{})
add(16,"Trade goods","INVTYPE_HEAD",20,{},7)
add(17,"Bag","INVTYPE_BAG",19,{})
add(18,"False positive","INVTYPE_WRIST",20,{})
add(19,"Red class requirement","INVTYPE_CHEST",21,{})
add(20,"Two slots","INVTYPE_FINGER",19,{[int]=3})
add(21,"Charm","INVTYPE_TRINKET",20,{[sta]=2})
add(22,"Staff","INVTYPE_2HWEAPON",20,{[int]=8},2)
add(23,"Blade","INVTYPE_WEAPON",20,{[agi]=4},2)
add(24,"Shield","INVTYPE_SHIELD",20,{[sta]=3})
add(25,"Delayed","INVTYPE_RANGEDRIGHT",20,{[int]=7},2)
add(26,"Failed","INVTYPE_CHEST",20,{})
add(27,"Timed out","INVTYPE_HAND",20,{})
add(28,"Uncertain","INVTYPE_HEAD",20,{})
add(29,"No stats","INVTYPE_FEET",20,nil)
add(30,"Nothing","INVTYPE_NECK",20,{})
add(31,"Off hand only","INVTYPE_WEAPONOFFHAND",20,{[int]=9},2)
add(32,"Not equippable","INVTYPE_NECK",20,{})
add(33,"No level","INVTYPE_BODY",0,{})
add(34,"Requires skill","INVTYPE_WAIST",20,{})
db[12].usable=false;db[15].usable=false;db[18].override=30;db[19].usable=false;db[28].usable=nil
ids[#ids+1]=10
known[25],known[26],known[27]=false,false,false
local worn={[1]="item:110:enchant",[11]="item:111",[12]="item:112",[16]="item:116",[17]="item:117"}
stats["item:110:enchant"]={[int]=4,[sta]=2}
stats["item:111"]={[int]=3};stats["item:112"]={[agi]=5}
stats["item:116"]={[int]=2};stats["item:117"]={[int]=1,[sta]=3}
GetInventoryItemLink=function(_,slot)return worn[slot]end
LibQuestieDB.Item={GetAllIds=function()return ids end,Exists=function(id)return db[id]~=nil end,
    Get=function(id,key)return db[id][key] end}
local calls={}
C_Item={
    GetItemInfo=function(id)
        if type(id)=="string" then
            return "Worn "..id,id,2,12,7,"Armor","Cloth",1,id=="item:22" and "INVTYPE_2HWEAPON" or "INVTYPE_WEAPON"
        end
        calls[id]=(calls[id] or 0)+1
        local entry=db[id]
        if not entry or not known[id] then return end
        return entry.name,"item:"..id,2,entry.ilvl,entry.override or entry.requiredLevel,"Armor","Cloth",1,entry.equip,1,0,entry.class
    end,
    IsEquippableItem=function(id)return id~=32 end,
    GetItemStats=function(link)return stats[link] end,
    RequestLoadItemDataByID=function(id)
        asked[id]=(asked[id] or 0)+1
        if id==25 then
            C_Timer.NewTimer(0,function()known[id]=true;event("ITEM_DATA_LOAD_RESULT",id,true)end)
        elseif id==26 then event("ITEM_DATA_LOAD_RESULT",id,false) end
    end
}
C_PlayerInfo={CanUseItem=function(id)return db[id].usable end}
local red={r=1,g=.12,b=.12}
C_TooltipInfo={GetHyperlink=function(link)
    if link=="item:12" then return {lines={{},{leftText="Requires Level 22",leftColor=red}}} end
    if link=="item:19" then return {lines={{},{leftText="Requires Level 21",leftColor=red},{rightColor=red}}} end
    if link=="item:34" then return {lines={{},{leftText="Requires skill",leftColor=red}}} end
end}
T.Registry:Invalidate()
T:OpenKnowledge({mode="chapter",chapter="armory"})
local action
for _,page in ipairs(T.knowledgePages) do for _,r in ipairs(page) do
    if r.title=="Check Usable Equipment" then action=r.action end
end end
check(action,"the Armory has an actionable equipment check")
action()
check(E.job and not E.job.done and not next(calls),"work is deferred")
check(L.current.mode=="equipment" and E.panel:IsShown(),"check opens the book overlay")
T.knowledge.search:SetText("unsent")
drain()
check(E.job.done and E.job.low==18 and E.job.high==22,"inclusive two-level window")
check(T.knowledge.search:GetText()=="unsent","background updates leave search text alone")
local function find(id)
    for _,item in ipairs(E.items)do if item.id==id then return item end end
end
check(find(10) and find(10).level==100 and find(10).status=="now","uses required level, not item level")
check(find(11) and find(12) and find(12).status=="soon","future gear including level-only requirement")
check(not calls[13] and not calls[14] and not calls[16] and not calls[33],"source excludes wrong levels and classes")
check(not find(15) and not find(17) and not find(18) and not find(32),"client rejects class, slot, level and equippability")
check(not find(19) and not find(34),"wrong proficiency excluded even with level restriction")
check(calls[10]==1,"duplicate catalog ID checked once")
check(asked[25]==1 and find(25) and not find(26) and not find(27),"delayed data, failure and timeout")
check(E.job.missing==2 and asked[27]==1,"finite timeouts reported without request loops")
check(not find(28),"unknown eligibility is separated")
local panel=E.panel
check(panel.rows[1].item.id==10 and panel.rows[1].detail:GetText():find("+3 Int",1,true)
    and panel.rows[1].description:find("-2 Sta",1,true),"inline gains and losses use exact equipped variant")
check(panel.rows[1].description:find("7 Int",1,true),"inline item stats")
GameTooltip.SetHyperlink=function(self,link)self.link=link;self.lines={}end
panel.rows[1].scripts.OnEnter()
check(GameTooltip.link=="item:10" and GameTooltip.lines[1]:find("+3 Int",1,true),"native hover tooltip includes comparison")
panel.rows[1].scripts.OnLeave()
check(not GameTooltip.shown,"hover tooltip closes")
local seen={}
repeat
    for _,b in ipairs(panel.rows)do if b.item then check(not seen[b.item.id],"no duplicate on next leaf");seen[b.item.id]=true end end
    if not T.knowledge.next.enabled then break end
    T:KnowledgeTurn(1)
until false
for _,item in ipairs(E.items) do check(seen[item.id],"page turns cover every item") end
T:KnowledgeTurn(-1);check(T.knowledge.next.enabled,"previous returns to an earlier group")
panel.modes.check.scripts.OnClick()
check(#E.items==1 and find(28),"unverified filter")
panel.modes.now.scripts.OnClick()
check(find(10) and not find(12),"ready only filter")
panel.modes.soon.scripts.OnClick()
check(#E.items==2 and find(12),"soon only filter")
panel.clear.scripts.OnClick()
panel.slots[11].scripts.OnClick()
check(#E.items==1 and find(20) and panel.rows[1].description:find("No change"),"ring one unchanged")
panel.slots[12].scripts.OnClick()
check(panel.rows[1].description:find("-5 Agi",1,true) and panel.rows[1].description:find("+3 Int",1,true),"ring two deltas")
panel.slots[13].scripts.OnClick()
check(panel.rows[1].description:find("empty") and panel.rows[1].description:find("+2 Sta",1,true),"empty trinket slot")
panel.slots[8].scripts.OnClick()
check(panel.rows[1].description:find("Stats unavailable") and panel.rows[1].description:find("Change unavailable"),"missing stats never treated as zero")
panel.clear.scripts.OnClick()
T.knowledge.search:SetText("sTaFf");T.knowledge.search.scripts.OnEnterPressed()
check(#E.items==1 and panel.rows[1].description:find("Both hands") and panel.rows[1].description:find("+5 Int",1,true)
    and panel.rows[1].description:find("-3 Sta",1,true),"two handed item replaces both hands")
panel.rows[1].scripts.OnClick()
check(L.current.mode=="compare" and L.current.key=="item:22" and not panel.shown,"item click opens full comparison")
local comparison=T.Bridges:Compare(22)
check(comparison[1].key=="item:22" and comparison[4].key=="item:117","links to sources and displaced off hand")
L:History(-1)
check(#E.items==1 and find(22) and T.knowledge.search:GetText()=="sTaFf","back restores filter")
panel.clear.scripts.OnClick()
check(#find(23).slots==2 and #find(21).slots==2,"dual wield and trinket targets")
worn[16]="item:22";worn[17]=nil
event("PLAYER_EQUIPMENT_CHANGED",16,true);drain()
panel.slots[17].scripts.OnClick()
local delta,other=E:Difference({stats=stats["item:24"],equip="INVTYPE_SHIELD"},17,E.job.worn)
check(other==16 and delta[int]==-8 and delta[sta]==3,"off hand accounts for worn two hander")
worn[1]=nil;combat=true;event("PLAYER_EQUIPMENT_CHANGED",1,false);drain()
check(E.job.dirty,"equipment refresh deferred in combat")
combat=false;event("PLAYER_REGEN_ENABLED");drain()
check(E.job.worn[1].empty,"fresh equipment after combat")
dual=false;level=21;event("PLAYER_LEVEL_UP",21);drain();panel.clear.scripts.OnClick()
check(E.job.low==19 and E.job.high==23 and find(13) and not find(10),"level up refresh")
check(#find(23).slots==1 and not find(31) and find(24),"no dual wield leaves shields and main hand")
for _,loc in ipairs({"HEAD","NECK","SHOULDER","BODY","CHEST","WAIST","LEGS","FEET","WRIST","HAND",
    "FINGER","TRINKET","CLOAK","WEAPON","WEAPONMAINHAND","WEAPONOFFHAND","2HWEAPON","SHIELD","HOLDABLE",
    "RANGED","RANGEDRIGHT","THROWN","RELIC","TABARD","ROBE"})do
    check(#E:Slots("INVTYPE_"..loc,true)>0,"location "..loc)
end
local old=GetInventoryItemLink;GetInventoryItemLink=nil
check(not E:Snapshot()[1].stats,"missing inventory API never assumes empty")
ItemLocation={CreateFromEquipmentSlot=function(_,slot)return{slot=slot}end}
C_Item.DoesItemExist=function(loc)return worn[loc.slot]~=nil end
C_Item.GetItemLink=function(loc)return worn[loc.slot]end
check(E:Snapshot()[16].link=="item:22" and E:Snapshot()[1].empty,"modern inventory reader")
GetInventoryItemLink=old
local modern=C_Item.GetItemLink
C_Item.GetItemLink=function()return nil end
GetInventoryItemLink=function()return nil end
check(not E:Snapshot()[16].stats,"occupied slot with unavailable link cannot give a false gain")
C_Item.GetItemLink=modern;GetInventoryItemLink=old
local oldSecret=issecretvalue
issecretvalue=function(value)return value==stats["item:22"] or oldSecret(value)end
check(not E:Snapshot()[16].stats,"restricted stats cannot leak into the comparison")
issecretvalue=oldSecret
combat=true;panel.refresh.scripts.OnClick();drain()
check(not E.job.done and E.job.tick==0,"combat pause before data access")
combat=false;event("PLAYER_REGEN_ENABLED");drain()
check(E.job.done,"resume after combat")
T.Registry:SetEnabled("reference",false);T:RenderKnowledge()
check(not E.job and panel.message:GetText():find("QuestieDB"),"missing provider guidance")
T.Registry:SetEnabled("reference",true)
T.Registry:SetEnabled("armory",false);T:RenderKnowledge()
check(not E.job and panel.message:GetText():find("Armory"),"disabled Armory cannot scan")
T.Registry:SetEnabled("armory",true)
for i=1001,1350 do add(i,"Large "..i,"INVTYPE_HAND",21,{[int]=i}) end
T:CompendiumCommand("gear","")
advance()
check(not E.job.done and E.job.cursor<=151,"bounded batch")
local cancelled=E.job
L:Navigate({mode="index"});drain()
check(not cancelled.done and cancelled.tick==1 and not panel.shown,"leaving cancels work")
T:CompendiumCommand("gear","");drain()
panel.slots[10].scripts.OnClick()
check(#E.items==350 and find(1350),"no 300-item truncation")
level=1;panel.clear.scripts.OnClick();panel.refresh.scripts.OnClick();drain()
check(E.job.low==1 and find(33),"lower boundary includes unrestricted items")
check(not T.db.knowledge.last.results and not T.account.equipment,"no persisted gear catalog")
level=20;E:Open();advance()
local interrupted=E.job
T.frame:Hide();drain()
check(not interrupted.done and interrupted.tick==1,"closing the tome cancels the scan")
T:CompendiumCommand("gear","");drain()
check(T.frame:IsShown() and panel:IsShown() and E.job.done and find(10),"gear shortcut opens the closed tome")
print("EQUIPMENT PASSED: "..count.." assertions; simulated character, items and book controls.")
