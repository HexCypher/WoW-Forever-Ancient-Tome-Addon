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

function A:Market()
    local realm=C:Call("GetNormalizedRealmName")
    if type(realm)~="string" or realm=="" then realm=C:Call("GetRealmName") end
    local faction=C:Call("UnitFactionGroup","player")
    if type(realm)~="string" or realm=="" or (faction~="Alliance" and faction~="Horde" and faction~="Neutral") then return end
    return realm.." / "..faction
end

function A:Store(market,create)
    local markets=T.account.auctions.markets
    if not market then return end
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
    if not market or now<=0 then return fail("The current realm, faction or server time is unavailable.")end
    if self.lastStart and now-self.lastStart<self.cooldown then return fail("Wait 15 seconds between favorites scans.")end
    if not self:Store(market) and count(T.account.auctions.markets)>=self.maxMarkets then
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

function A:Samples(entry,days,now)
    now=now or C:Now()
    local result={};local cutoff=now-(days or self.maxDays)*86400
    for _,sample in ipairs(type(entry.samples)=="table" and entry.samples or {})do
        if C:IsSafe(sample) and type(sample)=="table" and integer(sample.at,1,9007199254740991) and sample.at>=cutoff and sample.at<=now then
            local priced=sample.status~="unlisted" and sample.status~="unknown" and integer(sample.price,1,9007199254740991)
            if priced or sample.status=="unlisted" or sample.status=="unknown" then
                result[#result+1]={at=sample.at,price=priced and sample.price or nil,status=sample.status,
                    quantity=integer(sample.quantity,0,9007199254740991) and sample.quantity or nil}
            end
        end
    end
    table.sort(result,function(a,b)return a.at<b.at end)
    return result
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
    if shelf then shelf.items[id]=nil;if not next(shelf.items)then T.account.auctions.markets[market]=nil end end
end
