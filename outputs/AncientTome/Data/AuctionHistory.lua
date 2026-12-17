local _, T = ...
local C, R = T.Compat, T.Registry
local A = {maxMarkets=12,maxItems=250,maxSamples=240,maxDays=180,maxPages=30,cooldown=15}
T.AuctionHistory = A
local function integer(value,low,high)
    return C:IsSafe(value) and type(value)=="number" and value==value and value>=low and value<=high and value==math.floor(value)
end
local function count(values)local n=0;for _ in pairs(values)do n=n+1 end;return n end

function A:Key(value)
    if not C:IsSafe(value) or type(value)~="table" or not integer(value.itemID,1,2147483647) then return end
    local key={itemID=value.itemID,itemLevel=value.itemLevel or 0,itemSuffix=value.itemSuffix or 0,battlePetSpeciesID=value.battlePetSpeciesID or 0}
    if not integer(key.itemLevel,0,100000) or not integer(key.itemSuffix,-2147483648,2147483647)
        or not integer(key.battlePetSpeciesID,0,100000) then return end
    return string.format("%d:%d:%d:%d",key.itemID,key.itemLevel,key.itemSuffix,key.battlePetSpeciesID),key
end

-- Forever can return empty strings for both realm names and zero for GetRealmID.
-- UnitFullName's second result can be a surname, so it cannot identify a market.
local function nonblank(api)
    if not C:Has(api) then return end
    local value=C:Call(api)
    if type(value)=="string" then return value:match("^%s*(%S.-)%s*$") end
end

local regions={[1]="US",[2]="KR",[3]="EU",[4]="TW",[5]="CN"}
local function regionName()
    local name=nonblank("GetCurrentRegionName")
    if name then return name:upper() end
    if C:Has("GetCurrentRegion") then
        local id=C:Call("GetCurrentRegion")
        if integer(id,1,1000) then return regions[id] or ("Region "..id) end
    end
end

local function ruleset()
    local rules=Enum and Enum.GameRule
    if not rules or not C:Has("C_GameRules.IsGameRuleActive") then return end
    local function active(rule)
        if C:IsSafe(rule) and type(rule)=="number" then return C:Call("C_GameRules.IsGameRuleActive",rule) end
    end
    local hardcore=active(rules.HardcoreRuleset)
    if hardcore==nil and C:Has("C_GameRules.IsHardcoreActive") then hardcore=C:Call("C_GameRules.IsHardcoreActive") end
    if hardcore==true then return "Hardcore" end
    local pvp,rp=active(rules.PvPRuleset),active(rules.RPRuleset)
    -- A missing or restricted answer must never silently assign prices to PvE.
    if hardcore~=false or type(pvp)~="boolean" or type(rp)~="boolean" then return end
    if rp then return pvp and "RP-PvP" or "RP" end
    return pvp and "PvP" or "PvE"
end

local privatePrefix="This character only / "
function A:IsPrivate(market)
    return type(market)=="string" and market:sub(1,#privatePrefix)==privatePrefix
end

function A:Market()
    local faction=C:Call("UnitFactionGroup","player")
    if faction~="Alliance" and faction~="Horde" and faction~="Neutral" then return end
    local realm=nonblank("GetNormalizedRealmName") or nonblank("GetRealmName")
    if realm then return realm.." / "..faction end
    local region,mode=regionName(),ruleset()
    if region and mode then return region.." / "..mode.." / "..faction end
    -- Unidentified markets live in SavedVariablesPerCharacter, never a shared
    -- "unknown" market that could mix unrelated characters' price observations.
    return privatePrefix..faction
end

function A:MarketList()
    local current=self:Market()
    local names={}
    for name in pairs(T.account.auctions.markets)do names[#names+1]=name end
    for name in pairs(T.db.privateAuctionMarkets or {})do names[#names+1]=name end
    if current and not self:Store(current) then names[#names+1]=current end
    table.sort(names)
    return names,current
end

local function marketStorage(market)
    if A:IsPrivate(market) then return T.db.privateAuctionMarkets end
    return T.account.auctions.markets
end

function A:Store(market,create)
    if not market then return end
    local markets=marketStorage(market)
    local shelf=markets[market]
    if type(shelf)~="table" and create then
        if count(markets)>=self.maxMarkets then return end
        shelf={items={}};markets[market]=shelf
    end
    if type(shelf)=="table" then
        shelf.items=type(shelf.items)=="table" and shelf.items or {}
        return shelf
    end
end

function A:Refresh()
    local route=T.Logic.current
    if T.knowledgeMode and T.frame and T.frame:IsShown() and
        (route.mode=="auctions" or route.mode=="auctionhistory") then T:RenderKnowledge(true) end
end

function A:Stop(message)
    self.active=nil
    for _,name in ipairs({"timer","deadline"}) do
        if self[name] then self[name]:Cancel();self[name]=nil end
    end
    if message then self.status=message end
    self:Refresh()
end

function A:ValidSession()
    if not self.active then return false end
    if not self.open then self:Stop("Scan stopped: Auction House closed.");return false end
    if not R:Enabled("economy") then self:Stop("Scan stopped: Coin chapter disabled.");return false end
    if C:InCombat() then self:Stop("Scan stopped during combat. Scan again when you are ready.");return false end
    if self.active.market~=self:Market() then self:Stop("Scan stopped: market changed.");return false end
    return true
end

function A:Schedule()
    if not self.active or self.timer then return end
    local session=self.active
    self.timer=C_Timer.NewTimer(.1,function()
        self.timer=nil
        if self.active~=session then return end
        local ok=C:Guard("auction-scan",self.Process,self)
        if not ok then self:Stop("The scan could not be read. See /tome diagnostics.") end
    end)
end

function A:WatchQueries()
    if self.hooks then return true end
    if type(hooksecurefunc)~="function" or type(C_AuctionHouse)~="table" then return false end
    local hooks={"SearchForFavorites","SearchForItemKeys","SendBrowseQuery","SendSearchQuery","SendSellSearchQuery",
        "QueryBids","QueryOwnedAuctions","ReplicateItems","RefreshCommoditySearchResults","RefreshItemSearchResults"}
    for _,name in ipairs(hooks) do
        if type(C_AuctionHouse[name])=="function" then
            local query=name
            hooksecurefunc(C_AuctionHouse,query,function()
                if query=="SearchForFavorites" or query=="SearchForItemKeys" or query=="SendBrowseQuery" then self.browsePending=true end
                if self.issuing and query=="SearchForFavorites" then self.sent=true
                elseif self.active then self:Stop("Scan stopped because another Auction House search began. No partial prices saved.") end
            end)
        end
    end
    if type(C_AuctionHouse.RequestMoreBrowseResults)=="function" then
        hooksecurefunc(C_AuctionHouse,"RequestMoreBrowseResults",function()
            self.browsePending=true
            if self.active then self.active.morePending=true end
        end)
    end
    self.hooks=true;return true
end

function A:Initialize()
    self:WatchQueries()
    if self.frame then return end
    local frame=CreateFrame("Frame");self.frame=frame
    for _,event in ipairs({"AUCTION_HOUSE_SHOW","AUCTION_HOUSE_CLOSED","AUCTION_HOUSE_DISABLED",
        "AUCTION_HOUSE_FAVORITES_UPDATED","AUCTION_HOUSE_BROWSE_RESULTS_UPDATED","AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
        "AUCTION_HOUSE_BROWSE_FAILURE","AUCTION_HOUSE_THROTTLED_SYSTEM_READY","AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED",
        "PLAYER_REGEN_DISABLED","PLAYER_LOGOUT","ADDON_LOADED"}) do C:Register(frame,event)end
    frame:SetScript("OnEvent",function(_,event,...)
        if not C:IsSafe({...}) then
            if self.active then self:Stop("Scan stopped: restricted Auction House data.")end
            return
        end
        local ok=C:Guard("auction-event:"..event,self.OnEvent,self,event,...)
        if not ok then self:Stop("The scan could not be read. See /tome diagnostics.")end
    end)
end

function A:Start()
    local function fail(message)self.status=message;self:Refresh();return false,message end
    if self.active then return fail("A favorites scan is already running.")end
    if not R:Enabled("economy") then return fail("Enable the Coin chapter first.")end
    if not self.open then return fail("Visit an auctioneer and keep the Auction House open to scan.")end
    if C:InCombat() then return fail("Scan after leaving combat.")end
    for _,name in ipairs({"SearchForFavorites","GetBrowseResults","HasFullBrowseResults","RequestMoreBrowseResults",
        "FavoritesAreAvailable","HasFavorites","IsFavoriteItem","IsThrottledMessageSystemReady"}) do
        if not C:Has("C_AuctionHouse."..name) then return fail("This client does not expose the required favorites API.")end
    end
    if not C_Timer or type(C_Timer.NewTimer)~="function" or not self:WatchQueries() then
        return fail("The scan scheduler or query hooks are unavailable.")
    end
    if C:Call("C_AuctionHouse.FavoritesAreAvailable")~=true then return fail("Auction House favorites are not ready yet. Try again shortly.")end
    if C:Call("C_AuctionHouse.HasFavorites")~=true then return fail("Star items in the Auction House favorites list first.")end
    if self.browsePending then return fail("An Auction House search is still arriving. Wait, or close and reopen the Auction House.")end
    local market=self:Market();local now=C:Now()
    if not market then return fail("Your faction is unavailable. Reopen the Auction House after your character finishes loading.")end
    if not integer(now,1,9007199254740991) then return fail("Server time is unavailable. Try the scan again shortly.")end
    if self.lastStart and now-self.lastStart<self.cooldown then return fail("Wait 15 seconds between favorites scans.")end
    if not self:Store(market) and count(marketStorage(market))>=self.maxMarkets then
        return fail("History storage is full. Forget unused item histories in an old market to free it.")
    end
    self.lastStart=now
    self.active={market=market,startedAt=now,rows={},pages=0,phase="waiting",skipped=0}
    self.status="Waiting for the Auction House to accept a favorites scan..."
    local session=self.active
    self.deadline=C_Timer.NewTimer(30,function()
        if self.active==session then self:Stop("Scan timed out. No partial prices saved; wait for the Auction House or reopen it.")end
    end)
    self:Schedule();self:Refresh();return true
end

function A:Process()
    if not self:ValidSession() then return end
    local s=self.active
    if s.seenInitial and C:Call("C_AuctionHouse.HasFullBrowseResults")==true then self:Finish();return end
    if C:Call("C_AuctionHouse.IsThrottledMessageSystemReady")~=true then return end
    if s.phase=="waiting" then
        s.phase="initial";self.sent=false;self.issuing=true
        -- Use the native view when available so its search context and headers
        -- match the results. The hook confirms that QueryAll actually sent a query.
        local ok
        if AuctionHouseFrame and type(AuctionHouseFrame.QueryAll)=="function" and AuctionHouseSearchContext
            and AuctionHouseSearchContext.AllFavorites then
            ok=C:Guard("auction-favorites-query",AuctionHouseFrame.QueryAll,AuctionHouseFrame,AuctionHouseSearchContext.AllFavorites)
        else ok=C:Guard("auction-favorites-query",C_AuctionHouse.SearchForFavorites,{}) end
        self.issuing=false
        if not ok or not self.sent then self:Stop("Favorites search is not ready. Try again when the Auction House finishes loading.");return end
        self.status="Reading favorite prices...";self:Refresh()
    elseif s.seenInitial and not s.morePending then
        if s.pages>=self.maxPages then self:Stop("Favorites scan exceeded 30 result pages. No incomplete history was saved.");return end
        s.pages=s.pages+1;s.morePending=true
        local ok=C:Guard("auction-next-page",C_AuctionHouse.RequestMoreBrowseResults)
        if not ok then self:Stop("More auction results could not be requested. Try scanning again.")end
    end
end

function A:Collect(rows)
    local s=self.active
    if type(rows)~="table" then self:Stop("Auction results were unavailable. Previous history retained.");return end
    for _,value in ipairs(rows) do
        if C:IsSafe(value) and type(value)=="table" then
            local id,key=self:Key(value.itemKey)
            if id and C:Call("C_AuctionHouse.IsFavoriteItem",key)==true and integer(value.totalQuantity,0,9007199254740991) then
                local price=value.minPrice
                local status=value.totalQuantity==0 and "unlisted" or (integer(price,1,9007199254740991) and "listed" or "unknown")
                local info=C:Call("C_AuctionHouse.GetItemKeyInfo",key)
                local name=type(info)=="table" and type(info.itemName)=="string" and info.itemName or nil
                s.rows[id]={key=key,name=name,price=status=="listed" and price or nil,quantity=value.totalQuantity,status=status}
                if count(s.rows)>self.maxItems then self:Stop("More than 250 favorite variants returned. No partial scan saved.");return end
            else s.skipped=s.skipped+1 end
        else s.skipped=s.skipped+1 end
    end
end

function A:Record(market,rows,at)
    if not integer(at,1,9007199254740991) then return 0,"Server time unavailable; previous history retained."end
    if not next(rows) and not self:Store(market) then return 0 end
    local shelf=self:Store(market,true)
    if not shelf then return 0,"History storage is full." end
    local saved,skipped=0,0
    for id,value in pairs(rows) do
        local entry=shelf.items[id]
        if type(entry)~="table" then
            if count(shelf.items)<self.maxItems then entry={key=value.key,samples={}};shelf.items[id]=entry end
        end
        if type(entry)=="table" then
            entry.name=value.name or entry.name or ("Item "..value.key.itemID)
            entry.samples=type(entry.samples)=="table" and entry.samples or {}
            local kept={}
            for _,sample in ipairs(entry.samples) do
                if type(sample)=="table" and integer(sample.at,1,9007199254740991) and sample.at>=at-self.maxDays*86400
                    and sample.at<at then kept[#kept+1]=sample end
            end
            kept[#kept+1]={at=at,price=value.price,quantity=value.quantity,status=value.status}
            while #kept>self.maxSamples do table.remove(kept,1)end
            entry.samples=kept;entry.lastSeen=at;saved=saved+1
        else skipped=skipped+1 end
    end
    shelf.lastScan=at
    self.tooltipIndex=nil
    return saved,skipped>0 and (skipped.." new items skipped: history is limited to 250 variants per market.") or nil
end

function A:Finish()
    if not self:ValidSession() then return end
    local s=self.active
    local at=C:Now()
    if at<=0 or at<s.startedAt then self:Stop("Server time changed or became unavailable. Previous history retained.");return end
    local saved,extra=self:Record(s.market,s.rows,at)
    local message="Saved "..saved.." favorite price observations."
    if saved==0 then message="No readable favorite items were returned. Previous item history retained."end
    if s.skipped>0 then message=message.." "..s.skipped.." unreadable or non-favorite rows skipped."end
    if extra then message=message.." "..extra end
    self:Stop(message)
end

function A:OnEvent(event,...)
    if event=="ADDON_LOADED" then self:WatchQueries()
    elseif event=="AUCTION_HOUSE_SHOW" then self.open=true;self:Refresh()
    elseif event=="AUCTION_HOUSE_CLOSED" or event=="AUCTION_HOUSE_DISABLED" or event=="PLAYER_LOGOUT" then
        self.open=false;self.browsePending=false
        if self.active then self:Stop("Scan stopped: Auction House closed. Previous history retained.")else self:Refresh()end
    elseif event=="PLAYER_REGEN_DISABLED" then
        if self.active then self:Stop("Scan stopped during combat. Scan again when you are ready.")end
    elseif event=="AUCTION_HOUSE_FAVORITES_UPDATED" then
        if self.active then self:Stop("Favorites changed during the scan. Scan again to capture the updated list.")end
    elseif event=="AUCTION_HOUSE_BROWSE_FAILURE" then
        self.browsePending=false;if self.active then self:Stop("Auction House search failed. Previous history retained.")end
    elseif event=="AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        if self.active then self:Stop("Auction House request was dropped. Wait and scan again.")end
    elseif event=="AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then self:Schedule()
    elseif event=="AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event=="AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        self.browsePending=false
        if not self:ValidSession() or self.active.phase=="waiting" then return end
        if event=="AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
            self.active.rows={};self.active.seenInitial=true;self.active.morePending=false
            self:Collect(C:Call("C_AuctionHouse.GetBrowseResults"))
        elseif self.active.seenInitial then
            self.active.morePending=false;self:Collect((...))
        end
        self:Schedule()
    end
end

local function observation(sample,cutoff,now)
    if type(sample)~="table" or not C:IsSafe(sample) or not integer(sample.at,1,9007199254740991)
        or sample.at<cutoff or sample.at>now then return end
    local gap=sample.status=="unlisted" or sample.status=="unknown"
    if not gap and not integer(sample.price,1,9007199254740991) then return end
    return {at=sample.at,price=not gap and sample.price or nil,status=sample.status,
        quantity=integer(sample.quantity,0,9007199254740991) and sample.quantity or nil}
end

function A:Samples(entry,days,now)
    now=now or C:Now()
    local result={};local cutoff=now-(days or self.maxDays)*86400
    for _,sample in ipairs(type(entry.samples)=="table" and entry.samples or {})do
        local point=observation(sample,cutoff,now)
        if point then result[#result+1]=point end
    end
    table.sort(result,function(a,b)return a.at<b.at end)
    return result
end

-- Build once per market/scan. Ordinary hovers can skip all variant resolution
-- for items the player has never tracked. This index is never saved.
local function tooltipVariants(self,items,id)
    local index=self.tooltipIndex
    if not index or index.items~=items then
        index={items=items}
        for savedKey,entry in pairs(items) do
            if type(entry)=="table" then
                local key,parts=self:Key(entry.key)
                if key and key==savedKey then
                    local variants=index[parts.itemID] or {}
                    variants[#variants+1]=entry
                    index[parts.itemID]=variants
                end
            end
        end
        self.tooltipIndex=index
    end
    return index[id]
end

local function tooltipEntry(self,items,id,level,link,guid)
    local variants=tooltipVariants(self,items,id)
    if not variants then return end
    -- Owned items can supply the exact native key without an auction query.
    if type(guid)=="string" and guid~="" and C:Has("C_Item.GetItemLocation")
        and C:Has("C_AuctionHouse.GetItemKeyFromItem") then
        local location=C:Call("C_Item.GetItemLocation",guid)
        if location then
            local key,parts=self:Key(C:Call("C_AuctionHouse.GetItemKeyFromItem",location))
            if key then
                if parts.itemID==id then return items[key] end
                return
            end
        end
    end
    -- Merchant and chat links have no inventory location. The suffix follows
    -- the enchant and four gem fields. Preserve the sign on random variants.
    local suffix=0
    if type(link)=="string" and link~="" then
        local linked=link:match("item:(%d+)")
        if tonumber(linked)~=id then return end
        local raw=link:match("item:%d+:[^:|]*:[^:|]*:[^:|]*:[^:|]*:[^:|]*:([^:|]*)")
        if raw and raw~="" then suffix=tonumber(raw);if not suffix then return end end
        if C:Has("C_Item.GetDetailedItemLevelInfo") then
            local actual=C:Call("C_Item.GetDetailedItemLevelInfo",link)
            if integer(actual,1,100000) then level=actual end
        end
    end
    local match
    for _,entry in ipairs(variants) do
        local key=entry.key
        if (key.itemSuffix or 0)==suffix and (key.battlePetSpeciesID or 0)==0 then
            local itemLevel=key.itemLevel or 0
            if integer(level,1,100000) and itemLevel==level then return entry end
            if itemLevel==0 or not integer(level,1,100000) then
                if match then return end -- no evidence to choose between levels
                match=entry
            end
        end
    end
    return match
end

function A:TooltipSample(id,level,link,guid)
    if not R:Enabled("economy") or C:InCombat() then return end
    local shelf=self:Store(self:Market())
    if not shelf then return end
    local entry=tooltipEntry(self,shelf.items,id,level,link,guid)
    if not entry or type(entry.samples)~="table" then return end
    local now=C:Now()
    -- Record appends in time order. Do not sort a whole chart on mouseover
    -- or substitute an older price when the last scan found no listings.
    for i=#entry.samples,1,-1 do
        local point=observation(entry.samples[i],now-self.maxDays*86400,now)
        if point then return point,now-point.at end
    end
end

function A:Stats(samples)
    local stats={count=0,total=0}
    for _,sample in ipairs(samples)do
        if integer(sample.price,1,9007199254740991) then
            stats.count=stats.count+1;stats.total=stats.total+sample.price
            stats.low=math.min(stats.low or sample.price,sample.price);stats.high=math.max(stats.high or sample.price,sample.price)
            stats.first=stats.first or sample.price;stats.last=sample.price
        end
    end
    if stats.count>0 then stats.mean=math.floor(stats.total/stats.count+.5)end
    if stats.count>1 then stats.change=(stats.last-stats.first)/stats.first*100 end
    return stats
end

function A:Forget(market,id)
    local shelf=self:Store(market)
    if shelf then
        self.tooltipIndex=nil
        shelf.items[id]=nil
        if not next(shelf.items)then marketStorage(market)[market]=nil end
    end
end
