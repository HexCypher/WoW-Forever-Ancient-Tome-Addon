dofile("work/account-area-tests.lua")
local T=AncientTome
local count=0
local function check(ok,label)count=count+1;assert(ok,label)end
local function load(name)assert(loadfile("outputs/AncientTome/"..name))("AncientTome",T)end
local now=1800000000
local clock,jobs=0,{}
GetServerTime=function()return now end
C_Timer.NewTimer=function(delay,fn)
 local job={at=clock+delay,fn=fn,Cancel=function(self)self.cancelled=true end};jobs[#jobs+1]=job;return job
end
local function advance(seconds)
 local target=clock+seconds;local iterations=0
 while true do
  local nextJob,nextIndex
  for i,j in ipairs(jobs)do if not j.cancelled and j.at<=target and (not nextJob or j.at<nextJob.at)then nextJob,nextIndex=j,i end end
  if not nextJob then break end
  table.remove(jobs,nextIndex);clock=nextJob.at;nextJob.fn();iterations=iterations+1;assert(iterations<1000,"unbounded auction polling")
 end
 clock=target
end
GetNormalizedRealmName=function()return "FixtureRealm"end
UnitFactionGroup=function()return "Horde"end
date=function(format,at)return format=="%m/%d %H:%M" and "01/15 12:00" or ("Fixture time "..at)end
local ready,available,hasFavorites,full=true,true,true,true
local browse={}
local requests,more,bids=0,0,0
local favorite=function(key)return key.itemID~=999 end
C_AuctionHouse={
 FavoritesAreAvailable=function()return available end,HasFavorites=function()return hasFavorites end,
 IsThrottledMessageSystemReady=function()return ready end,IsFavoriteItem=function(key)return favorite(key)end,
 SearchForFavorites=function()requests=requests+1 end,SearchForItemKeys=function()end,SendBrowseQuery=function()end,
 SendSearchQuery=function()end,QueryBids=function()bids=bids+1 end,
 RequestMoreBrowseResults=function()more=more+1 end,HasFullBrowseResults=function()return full end,
 GetBrowseResults=function()return browse end,GetItemKeyInfo=function(key)return{itemName="Item fixture "..key.itemID}end,
}
local hookCount=0
hooksecurefunc=function(owner,name,callback)
 hookCount=hookCount+1;local original=owner[name]
 owner[name]=function(...)local value=original(...);callback(...);return value end
end
load("Data/AuctionHistory.lua");load("Presentation/AuctionLedger.lua")
local A=T.AuctionHistory
T.Persistence:Initialize(T.account);A:Initialize()
local function event(name,...)A.frame.scripts.OnEvent(A.frame,name,...)end
local function row(id,price,quantity,level,suffix,pet)
 return{itemKey={itemID=id,itemLevel=level or 0,itemSuffix=suffix or 0,battlePetSpeciesID=pet or 0},minPrice=price,totalQuantity=quantity}
end
local function begin()
 now=now+20;event("AUCTION_HOUSE_SHOW");check(A:Start(),"scan starts when eligible");advance(.2)
end
local function finish(rows)
 browse=rows;full=true;event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED");advance(.2)
end
local function key(id,level,suffix,pet)return A:Key(row(id,1,1,level,suffix,pet).itemKey)end
check(not A:Start() and requests==0,"closed Auction House never queries")
event("AUCTION_HOUSE_SHOW");available=false
check(not A:Start(),"unloaded favorites are reported")
available=true;hasFavorites=false;check(not A:Start(),"empty favorites do not trigger scans");hasFavorites=true
InCombatLockdown=function()return true end;check(not A:Start(),"scan cannot begin in combat");InCombatLockdown=function()return false end
local hooks=hookCount;A:Initialize();check(hookCount==hooks,"initialization does not duplicate hooks")
ready=false;begin();check(requests==0 and A.active.phase=="waiting","throttled query waits for readiness")
advance(2);check(requests==0,"no throttle polling loop")
ready=true;event("AUCTION_HOUSE_THROTTLED_SYSTEM_READY");advance(.2)
check(requests==1 and A.active.phase=="initial","ready event sends one favorites query")
check(not A:Start() and requests==1,"double-click never duplicates the query")
full=false;browse={row(100,750,100),row(200,50000,1,15,5),row(300,0,0)}
event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check(not A:Store(A:Market()),"partial results never touch saved history")
advance(.2);check(more==1,"incomplete results request another page")
full=true;event("AUCTION_HOUSE_BROWSE_RESULTS_ADDED",{row(200,70000,1,16,5),row(400,0,4),row(999,1,1)})
advance(.2)
local market=A:Market();local shelf=A:Store(market)
check(not A.active and shelf and shelf.items[key(100)].samples[1].price==750,"completed scan saves favorite price")
check(shelf.items[key(200,15,5)] and shelf.items[key(200,16,5)],"item level and suffix variants stay separate")
check(not shelf.items[key(999)],"nonfavorite rows never enter history")
check(shelf.items[key(300)].samples[1].status=="unlisted" and not shelf.items[key(300)].samples[1].price,"empty listings are gaps, never zero prices")
check(shelf.items[key(400)].samples[1].status=="unknown" and not shelf.items[key(400)].samples[1].price,"unknown price is not a free item")
check(not A:Start(),"scan cooldown enforced")
local savedAccount=T.account
local savedText=T.account.notes.left
T.Persistence:Initialize(savedAccount)
check(A:Store(market).items[key(100)].samples[1].price==750 and T.account.notes.left==savedText,"migration preserves history and account notes")
begin();finish({row(100,900,50)})
check(#shelf.items[key(100)].samples==2 and shelf.items[key(100)].samples[1].price==750 and shelf.items[key(100)].samples[2].price==900,"same-hour rescans preserve both dated observations")
now=now+3600;begin();finish({row(100,1200,40)})
check(#shelf.items[key(100)].samples==3,"later hour appends history")
check(shelf.items[key(200,15,5)].samples[1].price==50000,"missing favorites never fabricated as out of stock")
local stats=A:Stats(A:Samples(shelf.items[key(100)],30))
check(stats.low==750 and stats.high==1200 and stats.mean==950 and stats.count==3,"range and mean use priced snapshots")
check(stats.change==60,"percentage change uses first and latest priced observations")
local originalDB=T.db
T:Initialize({notes={left="Other private page"}});T.Persistence:Initialize(savedAccount)
check(A:Store(market).items[key(100)].samples[3].price==1200,"another character shares account price history")
check(T.db.notes.left=="Other private page","price history leaves character notes alone")
T.db=originalDB
UnitFactionGroup=function()return "Alliance"end
check(A:Market()~=market and not A:Store(A:Market()),"factions have separate history")
GetNormalizedRealmName=function()return "OtherRealm"end
check(A:Market()=="OtherRealm / Alliance","realm included in market key")
UnitFactionGroup=function()return "Horde"end;GetNormalizedRealmName=function()return "FixtureRealm"end
local before=#shelf.items[key(100)].samples
begin();full=false;browse={row(100,9999,1)};event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
C_AuctionHouse.SendBrowseQuery({});advance(.2)
check(not A.active and #shelf.items[key(100)].samples==before,"another browse search cancels without storing partial results")
event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
begin();C_AuctionHouse.SendSearchQuery(row(100,1,1).itemKey);finish({row(100,7777,1)})
check(not A.active and shelf.items[key(100)].samples[#shelf.items[key(100)].samples].price==1200,"item search and stale completion cannot contaminate history")
begin();event("AUCTION_HOUSE_FAVORITES_UPDATED");finish({row(100,8888,1)})
check(shelf.items[key(100)].samples[#shelf.items[key(100)].samples].price==1200,"favorite mutation cancels the captured list")
begin();event("AUCTION_HOUSE_CLOSED");finish({row(100,9999,1)})
check(not A.active and not A.open,"closing the Auction House cancels")
begin();event("PLAYER_REGEN_DISABLED");finish({row(100,9999,1)})
check(not A.active and A.status:find("combat",1,true),"combat entry cancels without retrying automatically")
begin();T.Registry:SetEnabled("economy",false)
check(not A.active,"disabling the Coin module stops the scan immediately")
T.Registry:SetEnabled("economy",true);event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
begin();advance(31)
check(not A.active and A.status:find("timed out",1,true),"missing result terminates after bounded timeout")
check(not A:Start(),"unsettled previous request prevents ambiguous rescan")
event("AUCTION_HOUSE_CLOSED");event("AUCTION_HOUSE_SHOW")
begin();event("AUCTION_HOUSE_BROWSE_FAILURE")
check(not A.active and not A.browsePending,"server failure ends the scan and releases pending state")
begin();event("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED");event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check(not A.active,"dropped request never becomes a completed scan")
local secret={};local priorSecret=issecretvalue;issecretvalue=function(value)return value==secret or priorSecret(value)end
begin();finish({row(100,secret,1)})
check(not A.active and shelf.items[key(100)].samples[#shelf.items[key(100)].samples].price==1200,"restricted price rejects the response without leaking or storing it")
check(not A:Key({itemID=secret}) and not A:Key({itemID=-1}),"restricted and invalid item keys rejected")
check(A:Key({itemID=100,itemSuffix=-5})~=A:Key({itemID=100,itemSuffix=5}),"signed random suffixes remain distinct")
check(A:Key({itemID=82800,battlePetSpeciesID=1})~=A:Key({itemID=82800,battlePetSpeciesID=2}),"battle pet species remain distinct")
issecretvalue=priorSecret
local originalAF=AuctionHouseFrame
AuctionHouseSearchContext={AllFavorites=7}
AuctionHouseFrame={QueryAll=function(_,context)check(context==7,"native favorites context selected");C_AuctionHouse.SearchForFavorites({})end}
begin();finish({row(100,1250,20)})
check(shelf.items[key(100)].samples[#shelf.items[key(100)].samples].price==1250,"native QueryAll path confirms query issuance")
AuctionHouseFrame={QueryAll=function()end}
begin();check(not A.active and A.status:find("not ready",1,true),"native UI early return is not mistaken for a sent query")
AuctionHouseFrame=originalAF;AuctionHouseSearchContext=nil
local points={}
for i=1,260 do points[i]={at=now-(260-i)*3600,price=100+i,quantity=1,status="listed"}end
shelf.items[key(600)]={key=row(600,1,1).itemKey,name="Retention fixture",samples=points}
A:Record(market,{[key(600)]={key=row(600,1,1).itemKey,price=500,quantity=1,status="listed"}},now)
check(#shelf.items[key(600)].samples==240,"per-item history bounded to 240 samples")
shelf.items[key(601)]={key=row(601,1,1).itemKey,samples={{at=now-181*86400,price=1,status="listed"}}}
A:Record(market,{[key(601)]={key=row(601,1,1).itemKey,price=5,quantity=1,status="listed"}},now)
check(#shelf.items[key(601)].samples==1,"observations beyond retention removed when item is scanned")
local clean=A:Samples({samples={{at=now,price=0},{at=now+1,price=2},{at=now,price=25,status="unlisted"},{at=now,price=5,status="listed"}}},30)
check(#clean==2 and not clean[1].price and clean[2].price==5,"history reads exclude future/zero prices and normalize gaps")
local oldLimit=A.maxItems;A.maxItems=1
local total,warning=A:Record(market,{[key(700)]={key=row(700,1,1).itemKey,price=10,quantity=1,status="listed"}},now)
check(total==0 and warning and not shelf.items[key(700)],"storage cap reports skipped variants without erasing existing data")
A.maxItems=oldLimit
local oldMarkets=A.maxMarkets;A.maxMarkets=1
check(not A:Store("No room",true),"market cap preserves existing markets");A.maxMarkets=oldMarkets
local priorCount=#shelf.items[key(100)].samples
begin();local beforeTime=now;now=0;finish({row(100,99999,1)});now=beforeTime
check(#shelf.items[key(100)].samples==priorCount and shelf.items[key(100)].samples[priorCount].price==1250,"missing finish timestamp preserves old observations")
begin();GetNormalizedRealmName=function()return "ChangedRealm"end;finish({row(100,99999,1)})
check(not A:Store("ChangedRealm / Horde") and shelf.items[key(100)].samples[priorCount].price==1250,"market changes cancel rather than mixing prices")
GetNormalizedRealmName=function()return "FixtureRealm"end
A:Record("EmptyMarket",{},now)
check(not A:Store("EmptyMarket"),"empty result does not consume a market slot")
T:CompendiumCommand("auctions","")
check(T.Logic.current.mode=="auctions" and T.knowledge.seek.caption.text=="Find item >","auction command opens contextual item-history search")
T.knowledge.search:SetText("100");T.knowledge.search.scripts.OnEnterPressed()
check(T.Logic.current.mode=="auctions" and T.Logic.current.query=="100","ledger search stays inside recorded favorites")
local route={mode="auctionhistory",market=market,auctionKey=key(100),days=30}
local methods=getmetatable(T.frame).__index
function methods:CreateLine()return self:CreateTexture()end
function methods:SetThickness(value)self.thickness=value end
function methods:SetStartPoint(_,_,x,y)self.lineStart={x,y}end
function methods:SetEndPoint(_,_,x,y)self.lineEnd={x,y}end
T.Logic:Navigate(route)
local chart
for _,b in ipairs(T.knowledge.buttons)do if b.auctionChart and b.auctionChart:IsShown()then chart=b.auctionChart end end
check(chart and #chart.dots==4 and #chart.lines==3,"price history renders native chart from stored observations")
local parent=CreateFrame("Frame",nil,UIParent)
A:DrawChart(parent,{{at=now-30,price=100},{at=now-20,status="unlisted"},{at=now-10,price=200},{at=now,price=200}})
check(#parent.auctionChart.dots==3 and #parent.auctionChart.lines==1,"chart does not join across an unlisted observation")
A:DrawChart(parent,{{at=now,price=100}})
check(parent.auctionChart.dots[1].shown and not parent.auctionChart.dots[2].shown and not parent.auctionChart.lines[1].shown,"chart reuses and hides obsolete primitives for a single point")
A:DrawChart(parent,{{at=now,status="unlisted"}})
check(parent.auctionChart.hint.text:find("No priced",1,true) and not parent.auctionChart.dots[1].shown,"all-unlisted history never draws a fake zero-price chart")
T.Logic:Navigate({mode="index"})
check(not chart:IsShown(),"chart overlay disappears when leaving its history row")
T:CompendiumCommand("chapter","economy")
local found=false;for _,page in ipairs(T.knowledgePages)do for _,r in ipairs(page)do if r.title=="Favorites & price history"then found=true end end end
check(found,"Coin tab exposes the requested feature")
local keep=shelf.items[key(100)]
local rows=T:KnowledgeRows(route);local forget
for _,r in ipairs(rows)do if r.title=="Forget this item's history"then forget=r end end
forget.action();check(shelf.items[key(100)]==keep,"forget requires a second explicit click")
rows=T:KnowledgeRows(route)
for _,r in ipairs(rows)do if r.title=="Confirm: forget this item's history"then r.action()end end
check(not shelf.items[key(100)] and favorite(row(100,1,1).itemKey),"forget deletes only history, not native favorite")

-- Forever can hide all realm identifiers. Reproduce the failure at the same
-- entry point as the Scan favorites button and run the complete event sequence.
GetNormalizedRealmName=function()return "" end
GetRealmName=function()return "" end
GetRealmID=function()return 0 end
GetCurrentRegionName=function()return "US" end
GetCurrentRegion=function()return 1 end
Enum=Enum or {}
Enum.GameRule={PvPRuleset=213,RPRuleset=214,HardcoreRuleset=10}
local pvp,rp,hardcore=false,false,false
C_GameRules={IsGameRuleActive=function(rule)
 if rule==213 then return pvp elseif rule==214 then return rp elseif rule==10 then return hardcore end
end}
now=now+20
event("AUCTION_HOUSE_SHOW")
T:CompendiumCommand("auctions","")
local ledger=T:KnowledgeRows(T.Logic.current)
ledger[1].action()
check(A.active,"blank Forever realm names must not block Scan favorites")
advance(.2)
finish({row(801,202,9)})
local usMarket=A:Market()
check(usMarket=="US / PvE / Horde" and A:Store(usMarket).items[key(801)].samples[1].price==202,"blank-realm scan saves using region, ruleset and faction")
check(A:Store(market)==shelf and not shelf.items[key(801)],"existing named markets remain intact and separate")
local charOne=T.db
T:Initialize({});T.Persistence:Initialize(savedAccount)
check(A:Store(A:Market()).items[key(801)].samples[1].price==202,"alts in the same Forever market share history")
pvp=true
check(A:Market()=="US / PvP / Horde" and not A:Store(A:Market()),"PvP and PvE prices are independent")
rp=true
check(A:Market()=="US / RP-PvP / Horde","RP-PvP has a distinct market")
pvp=false
check(A:Market()=="US / RP / Horde","roleplay is a separate market")
hardcore=true
check(A:Market()=="US / Hardcore / Horde","Hardcore is isolated from the other rulesets")
rp=false;hardcore=false
GetCurrentRegionName=function()return "EU" end
check(A:Market()=="EU / PvE / Horde" and not A:Store(A:Market()),"different regions keep separate Forever prices")
GetCurrentRegionName=function()return "" end
check(A:Market()==usMarket,"numeric region fallback keeps US prices together")
UnitFactionGroup=function()return "Alliance"end
check(A:Market()=="US / PvE / Alliance","blank-realm fallback keeps factions separate")
UnitFactionGroup=function()return "Horde"end
begin();pvp=true;finish({row(801,1,2)})
check(not A.active and A:Store(usMarket).items[key(801)].samples[1].price==202 and not A:Store(A:Market()),"ruleset change cancels a running scan")
pvp=false
local savedRules=C_GameRules
C_GameRules=nil
begin();finish({row(802,800,4)})
local privateMarket=A:Market()
check(A:Store(privateMarket).items[key(802)] and not T.account.auctions.markets[privateMarket],"incomplete identity saves observations on this character alone")
local charTwo=T.db
T.db=charOne
check(not A:Store(A:Market()),"unidentified markets cannot merge across characters")
T.db=charTwo
C_GameRules=savedRules
local choices=A:MarketList()
local privateFound=false
for _,name in ipairs(choices)do if name==privateMarket then privateFound=true end end
check(privateFound and A:Market()==usMarket,"local history is still selectable when rules return")
A:Forget(privateMarket,key(802))
check(not A:Store(privateMarket) and A:Store(usMarket).items[key(801)],"forgetting a local history leaves shared prices in place")
local reopened=T:KnowledgeRows({mode="auctions",market=privateMarket})
check(reopened[3].body:find(usMarket,1,true),"a deleted local market returns the ledger to the current market")
GetCurrentRegion=function()return 0 end
check(A:Market()==privateMarket,"unavailable region cannot merge observations into a shared market")
GetCurrentRegion=function()return 1 end
local priorIsSecret=issecretvalue
issecretvalue=function(v)return v==secret or priorIsSecret(v)end
GetNormalizedRealmName=function()return secret end
GetRealmName=function()return "   " end
check(A:Market()==usMarket,"restricted or whitespace realm values fall back safely")
rp=secret
check(A:Market()==privateMarket,"restricted game rule cannot be treated as PvE")
rp=false
issecretvalue=priorIsSecret
GetNormalizedRealmName=nil
GetRealmName=function()return "Old Realm" end
check(A:Market()=="Old Realm / Horde","legacy realm fallback preserves the original key including spaces")
GetRealmName=nil
check(A:Market()==usMarket,"absent realm functions do not prevent a scan")
UnitFactionGroup=function()return nil end
local ok,reason=A:Start()
check(not ok and reason:find("faction",1,true) and not reason:find("realm",1,true),"unavailable faction has its own actionable message")
UnitFactionGroup=function()return "Horde"end
local previousTime=now;now=0
ok,reason=A:Start();now=previousTime
check(not ok and reason:find("time",1,true) and not reason:find("realm",1,true),"missing clock no longer reports an invalid realm")
T.db=charOne
print("AUCTION HISTORY PASSED: "..count.." assertions; simulated Auction House events and UI, not live-client validation.")
