dofile("work/faction-tests.lua")
local T=AncientTome
local A,U=T.AuctionHistory,T.ItemTooltips
local count=0
local function check(ok,label)count=count+1;assert(ok,label)end
local now,level,side,queries=1800000000,10,"Horde",0
GetServerTime=function()return now end
UnitFactionGroup=function()return side end
GetNormalizedRealmName=function()return "TooltipRealm" end
C_Item.GetItemInfo=function(id)return "Fixture","item:"..id,1,level,1,"Trade Goods","Leather",20,0,0,200,7 end
C_AuctionHouse.SearchForFavorites=function()queries=queries+1 end
C_AuctionHouse.SendSearchQuery=C_AuctionHouse.SearchForFavorites
A.open=false
T.db.itemTooltip={enabled=true,quests=false,crafting=false,vendor=true}
T.Persistence:Initialize(T.account)
check(T.db.itemTooltip.auction and not T.db.itemTooltip.quests,"default for old saves preserves other switches")
local function add(id,copper,age,ilvl,suffix,status,pet)
    local key,parts=A:Key({itemID=id,itemLevel=ilvl,itemSuffix=suffix,battlePetSpeciesID=pet})
    local saved=A:Record(A:Market(),{[key]={key=parts,price=copper,status=status or "listed",quantity=9}},now-age)
    assert(saved==1)
    return key
end
local function hover(id,link,guid,tooltip)
    tooltip=tooltip or GameTooltip
    tooltip.lines={"Original"}
    U:OnItem(tooltip,{id=id,hyperlink=link,guid=guid})
    return tooltip.lines[3],tooltip.lines
end
check(not hover(5082) and not A:Store(A:Market()),"untracked item has no line or new storage")
local key=add(5082,400,7200,10)
add(5082,25,120,10)
local text,lines=hover(5082,"|Hitem:5082::::::::|h[Fixture]|h")
check(text=="Auction Ledger: 25c (2m ago)" and lines[2]=="Vendor sell: 2s each","latest observed price next to separate vendor value")
U:OnItem(GameTooltip,{id=5082})
check(#GameTooltip.lines==3,"duplicate callback avoided")
check(hover(5082,"item:5082",nil,ItemRefTooltip)==text,"chat item link tooltip")
check(not hover(5083) and #GameTooltip.lines==2,"other item does not inherit the previous price")
add(5082,10203,0,10)
check(hover(5082)=="Auction Ledger: 1g 2s 3c (just now)","new completed scan replaces tooltip price")
now=now+3600
check(hover(5082)=="Auction Ledger: 1g 2s 3c (1h ago)","age updates without another auction visit")
now=now+86400*2
check(hover(5082)=="Auction Ledger: 1g 2s 3c (2d ago)","old scan marked in days")
add(5082,nil,0,10,0,"unlisted")
check(hover(5082)=="Auction Ledger: No listings (just now)","no stale price or fake zero on unlisted item")
add(5082,nil,0,10,0,"unknown")
check(hover(5082)=="Auction Ledger: Price unavailable (just now)","explicit gaps distinct from no listings")
add(5082,300,0,10)
local entry=A:Store(A:Market()).items[key]
entry.samples[#entry.samples+1]={price=0,at=now,status="listed"}
entry.samples[#entry.samples+1]={price=1,at=now+1,status="listed"}
check(hover(5082)=="Auction Ledger: 3s (just now)","invalid and future samples ignored")
add(912,1,181*86400,10)
check(not hover(912),"expired history hidden")
add(913,8,0,0)
check(hover(913)=="Auction Ledger: 8c (just now)","level independent key")
add(914,9,0,10,0,"listed",88)
check(not hover(914),"pet-specific entries cannot leak to common item")
add(915,10,0,10,-9);add(915,23,0,15,-9);add(915,24,0,10,7)
check(not hover(915),"never borrow a random suffix by ID")
check(hover(915,"|Hitem:915::::::-9:112:55|h[Example]|h")=="Auction Ledger: 10c (just now)","negative suffix from hyperlink")
check(hover(915,"item:915:21:1:2:3:4:7:123:40")=="Auction Ledger: 24c (just now)","enchant and gem fields ignored")
check(not hover(915,"item:916::::::-9:1"),"conflicting link ignored")
C_Item.GetDetailedItemLevelInfo=function()return 15 end
check(hover(915,"item:915::::::-9:112")=="Auction Ledger: 23c (just now)","actual link level wins over generic item level")
C_Item.GetDetailedItemLevelInfo=nil
level=16
check(not hover(915,"item:915::::::-9:112"),"wrong level hidden")
level=nil
check(not hover(915,"item:915::::::-9:112"),"ambiguous level hidden")
check(hover(5082)=="Auction Ledger: 3s (just now)","unambiguous base item while cache is cold")
level=10
local locations=0
C_Item.GetItemLocation=function(guid)locations=locations+1;return {guid=guid} end
C_AuctionHouse.GetItemKeyFromItem=function(loc)
    return {itemID=loc.guid=="wrong" and 5082 or 915,itemLevel=15,itemSuffix=-9}
end
check(hover(915,nil,"right")=="Auction Ledger: 23c (just now)","owned item uses exact native variant")
check(not hover(915,nil,"wrong"),"native key must agree with tooltip ID")
check(not hover(999123,nil,"untracked") and locations==2,"untracked items skip variant calls")
local original=issecretvalue
local restricted={}
issecretvalue=function(value)return value==restricted or original(value)end
check(not hover(5082,restricted) and #GameTooltip.lines==2,"restricted link preserves vendor and hides auction annotation")
check(hover(5082,"item:5082",restricted)=="Auction Ledger: 3s (just now)" and locations==2,"public link works without inspecting restricted GUID")
issecretvalue=original
side="Alliance"
check(not hover(5082),"no other faction's price")
add(5082,59,0,10)
check(hover(5082)=="Auction Ledger: 59c (just now)","current market isolated")
side="Horde"
check(hover(5082)=="Auction Ledger: 3s (just now)","return to original market")
A:Forget(A:Market(),key)
check(not hover(5082),"forget invalidates the hover index")
GetNormalizedRealmName=function()return "" end
GetRealmName=function()return "" end
GetCurrentRegionName=function()return "US" end
C_GameRules={IsGameRuleActive=function()return false end}
Enum.GameRule={PvPRuleset=1,RPRuleset=2,HardcoreRuleset=3}
add(5082,400,0,10)
check(hover(5082)=="Auction Ledger: 4s (just now)","blank realm uses same region and rules as ledger")
C_GameRules=nil
check(not hover(5082),"missing rules do not select shared prices")
add(5082,525,0,10)
check(hover(5082)=="Auction Ledger: 5s 25c (just now)","private fallback reads character ledger")
local old=T.db.privateAuctionMarkets
T.db.privateAuctionMarkets={}
check(not hover(5082),"other character cannot inherit private history")
T.db.privateAuctionMarkets=old
side=nil
check(not hover(5082),"no market when faction unavailable")
side="Horde"
T.Registry:SetEnabled("economy",false)
check(not hover(5082) and #GameTooltip.lines==2,"disabled Coin respects remaining annotations")
T.Registry:SetEnabled("economy",true)
T:OpenKnowledge({mode="options"})
local b=T.options.controls.auction
check(b and b.caption.text:find("[x]",1,true),"Auction Ledger setting in Item Annotations")
b.scripts.OnClick()
T.Persistence:Initialize(T.account)
check(not T.db.itemTooltip.auction and not hover(5082) and #GameTooltip.lines==2,"opt-out persists through migration")
b.scripts.OnClick()
T.db.itemTooltip.vendor=false
hover(5082)
check(GameTooltip.lines[2]=="Auction Ledger: 5s 25c (just now)" and #GameTooltip.lines==2,"auction price independent of vendor annotation")
T.db.itemTooltip.enabled=false
hover(5082)
check(#GameTooltip.lines==1,"master toggle respected")
T.db.itemTooltip.enabled=true
InCombatLockdown=function()return true end
hover(5082)
check(#GameTooltip.lines==1,"no tooltip changes during combat")
InCombatLockdown=function()return false end
check(queries==0 and not A.active,"hovering never starts an auction query")
print("AUCTION TOOLTIPS PASSED: "..count.." assertions; simulated item tooltips and saved observations.")
