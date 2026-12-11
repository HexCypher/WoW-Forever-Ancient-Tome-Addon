dofile("work/integration-tests.lua")
local T=AncientTome
UIParent:SetSize(1920,1080)
local count=0
local function check(ok,label)count=count+1;assert(ok,label)end
local function load(name)assert(loadfile("outputs/AncientTome/"..name))("AncientTome",T)end
local methods=getmetatable(T.frame).__index
function methods:RegisterForClicks(...)self.clicks={...}end
function methods:GetCenter()return self.centerX or 900,self.centerY or 450 end
function methods:StartMoving()self.moving=true end
function methods:StopMovingOrSizing()self.moving=false end
function methods:SetMinMaxValues(low,high)self.low,self.high=low,high end
function methods:SetOrientation()end
function methods:SetValueStep()end
function methods:SetObeyStepOnDrag()end
function methods:SetThumbTexture()end
function methods:SetValue(value)self.value=value;if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,value)end end
function methods:IsForbidden()return self.forbidden==true end
function methods:NumLines()return #(self.lines or {})end
function methods:AddLine(value)self.lines=self.lines or {};self.lines[#self.lines+1]=value end
function methods:GetLeftLine(index)
 if not self.lines or not self.lines[index]then return nil end
 return {GetText=function()return self.lines[index]end}
end
C_Timer.After=function(seconds,fn)C_Timer.NewTimer(seconds,fn)end
local processor
TooltipDataProcessor={AddTooltipPostCall=function(kind,fn)check(kind==0,"item-only modern hook");processor=fn end}
Enum={TooltipDataType={Item=0}}
load("Data/CraftingUses.lua");load("Presentation/Launcher.lua");load("Presentation/Options.lua");load("Presentation/ItemTooltips.lua")
T:StartCompendium()
local I,U=T.Launcher,T.ItemTooltips
local b=I.button
check(b and b.shown and b.width==44.8 and b.height==64,"floating icon created at login")
check(T.db.launcher.x==.90 and T.db.itemTooltip.enabled,"existing saves receive defaults")
check(processor~=nil and U.hooked,"modern item tooltip processor installed")
local savedNotes=T.db.notes.left
T.db.launcher={size=0/0,x=math.huge,y=-4,shown=false,locked=true}
T.db.itemTooltip={enabled=false,quests=false,crafting=true,vendor=false}
T.Persistence:Initialize(T.account)
check(T.db.launcher.size==64 and T.db.launcher.x==.9 and T.db.launcher.y==0,"invalid saved icon values normalized")
check(not T.db.launcher.shown and T.db.launcher.locked and not T.db.itemTooltip.enabled,"explicit settings survive migration")
check(T.db.notes.left==savedNotes,"migration preserves handwritten notes")
I:Reset();check(b.shown and not T.db.launcher.locked,"reset restores hidden icon")
T.db.launcher.locked=true;b.scripts.OnDragStart();check(not I.dragging,"drag lock enforced")
T.db.launcher.locked=false;b.scripts.OnDragStart();check(I.dragging and b.moving,"unlocked icon starts dragging")
b.centerX,b.centerY=1200,540;b.scripts.OnDragStop()
check(not I.dragging and T.db.launcher.x==.625 and T.db.launcher.y==.5,"drag saves normalized screen position")
local wasShown=T.frame:IsShown();b.scripts.OnClick(b,"LeftButton")
check(T.frame:IsShown()==wasShown,"drag release does not toggle book")
T.TestDrain();b.scripts.OnClick(b,"LeftButton");check(T.frame:IsShown()~=wasShown,"left click toggles book")
b.scripts.OnClick(b,"RightButton")
check(T.Logic.current.mode=="options" and T.options.shown,"right click opens parchment options")
local controls=T.options.controls
controls.size.scripts.OnValueChanged(controls.size,96)
check(T.db.launcher.size==96 and b.height==96,"size slider applies immediately")
controls.x.scripts.OnValueChanged(controls.x,25);controls.y.scripts.OnValueChanged(controls.y,75)
check(T.db.launcher.x==.25 and T.db.launcher.y==.75,"position sliders update saved coordinates")
controls.locked.scripts.OnClick();check(T.db.launcher.locked,"lock option toggles")
controls.shown.scripts.OnClick();check(not b.shown,"visibility option hides launcher")
T.options.reset.scripts.OnClick();check(b.shown and b.height==64,"options reset recovers launcher")
T.Logic:Navigate({mode="index"});check(not T.options.shown,"options controls hidden on other chapters")
T:CompendiumCommand("options","");check(T.options.shown,"slash fallback opens options")
UIParent:SetSize(800,600);T.db.launcher.x=1;T.db.launcher.y=0;I:Apply()
check(T.db.launcher.x<1 and T.db.launcher.y>0,"icon clamped after resolution change")
UIParent:SetSize(1920,1080)
T.db.itemTooltip={enabled=true,quests=true,crafting=true,vendor=true}
local sellPrice=200
C_Item.GetItemInfo=function(id)return "Fixture material","item:"..id,1,1,1,"Trade Goods","Material",20,"",1,sellPrice,7,8 end
local originalItemGet=LibQuestieDB.Item.Get
LibQuestieDB.Item.Get=function(id,name)
 if id==2677 then if name=="relatedQuests"then return{900001}end;if name=="class"then return 7 end end
 return originalItemGet(id,name)
end
local originalQuestGet=LibQuestieDB.Quest.Get
LibQuestieDB.Quest.Get=function(id,name)if id==900001 and name=="objectives"then return{nil,nil,{{2677,4}}}end;return originalQuestGet(id,name)end
local lines=U:Summary(2677)
check(lines[1]=="Tome uses: Quest item, Cooking","quest and cooking uses combined")
check(lines[2]=="Vendor sell: 2s each","short per-item vendor value")
check(U:Summary(900005)[1]=="Vendor sell: 2s each","quest reward alone not called quest use")
T.Registry:SetEnabled("reference",false);lines=U:Summary(2677)
check(lines[1]=="Tome uses: Cooking","crafting survives missing quest source")
T.Registry:SetEnabled("reference",true)
local uses=U:CraftingNames(2840)
check(#uses>=2,"multiple professions indexed for copper bars")
sellPrice=0;check(U:Summary(2677)[2]=="Vendor sell: No sell value","zero vendor value distinguished")
sellPrice=nil;check(#U:Summary(2677)==1,"uncached vendor price not invented")
sellPrice=12345;check(U:Money(sellPrice)=="1g 23s 45c each","mixed denominations")
check(U:Money(-1)==nil and U:Money(math.huge)==nil,"invalid prices omitted")
local secret=setmetatable({},{__tostring=function()error("formatted secret")end})
local originalSecret=issecretvalue
issecretvalue=function(v)return v==secret or originalSecret(v)end
sellPrice=secret;check(#U:Summary(2677)==1,"secret sell price never formatted")
GameTooltip.lines={"Native item line"};processor(GameTooltip,{id=2677})
check(#GameTooltip.lines==2,"annotations appended after native tooltip")
processor(GameTooltip,{id=2677});check(#GameTooltip.lines==2,"duplicate callback does not repeat lines")
GameTooltip.lines={"Native item rebuilt"};processor(GameTooltip,{id=2677})
check(#GameTooltip.lines==2,"rebuilt same-item tooltip receives annotations")
GameTooltip.lines={"Other item"};sellPrice=200;processor(GameTooltip,{id=900005})
check(#GameTooltip.lines==2 and GameTooltip.lines[2]=="Vendor sell: 2s each","reused tooltip has no stale cooking text")
GameTooltip.lines={"Restricted"};processor(GameTooltip,{id=secret});check(#GameTooltip.lines==1,"secret item ID skipped")
processor(GameTooltip,{id=2677,lines={secret}});check(#GameTooltip.lines==3,"public ID usable without examining secret tooltip lines")
GameTooltip.lines={"Native"};GameTooltip.forbidden=true;processor(GameTooltip,{id=2677})
check(#GameTooltip.lines==1,"forbidden tooltip untouched");GameTooltip.forbidden=false
local scan=CreateFrame("GameTooltip");scan.lines={"Scanner"};processor(scan,{id=2677});check(#scan.lines==1,"addon scan tooltips untouched")
ItemRefTooltip=CreateFrame("GameTooltip");ItemRefTooltip.lines={"Chat item"};processor(ItemRefTooltip,{id=2677})
check(#ItemRefTooltip.lines==3,"chat-link tooltips supported")
InCombatLockdown=function()return true end;GameTooltip.lines={"Native"};processor(GameTooltip,{id=2677})
check(#GameTooltip.lines==1,"combat restriction respected");InCombatLockdown=function()return false end
T.db.itemTooltip.quests=false;T.db.itemTooltip.vendor=false
check(U:Summary(2677)[1]=="Tome uses: Cooking"and #U:Summary(2677)==1,"individual annotation switches")
T.db.itemTooltip.enabled=false;check(#U:Summary(2677)==0,"master annotation switch")
T.db.itemTooltip.enabled=true
local recipe={key="recipe:999992",kind="recipe",id=999992,profession="Alchemy",ingredients={{id=999991}},relations={{relation="Alternative ingredient",key="item:999990"}}}
T.Persistence:Remember(recipe)
check(U:CraftingNames(999991)[1]=="Alchemy"and U:CraftingNames(999990)[1]=="Alchemy","observed and alternative reagents supplement static index")
recipe.ingredients={{id=999989}};recipe.relations={};T.Persistence:Remember(recipe)
check(#U:CraftingNames(999991)==0 and U:CraftingNames(999989)[1]=="Alchemy","recipe rescan removes stale uses")
U:ForgetRecipe(recipe.key);check(#U:CraftingNames(999989)==0,"eviction clears observed index")
print("LAUNCHER AND TOOLTIP PASSED: "..count.." assertions; simulated APIs only.")
