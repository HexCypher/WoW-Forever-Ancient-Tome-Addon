local _, T = ...
local A,C,L = T.AuctionHistory,T.Compat,T.Logic
local function stamp(at,short)
    if type(at)~="number" then return "Never scanned" end
    return C:Call("date",short and "%m/%d %H:%M" or "%Y-%m-%d %H:%M",at) or tostring(at)
end
local function price(sample)
    if not sample then return "No observation" end
    if sample.status=="unlisted" then return "No listings" end
    if not sample.price then return "Price unavailable" end
    return L:Money(sample.price)
end

function A:Rows(route,row)
    local rows={}
    if not T.Registry:Enabled("economy") then
        row(rows,"Coin chapter disabled","Enable economy in the Ledger to use favorite price history.");return rows,"Auction Ledger"
    end
    local markets,current=self:MarketList()
    local market=route.market or current or markets[1]
    if route.mode=="auctions" and market~=current and not self:Store(market) then
        market=current or markets[1]
    end
    local shelf=self:Store(market)
    if route.mode=="auctionhistory" then
        local entry=shelf and shelf.items[route.auctionKey]
        row(rows,"< Recorded favorites",market or "Unknown market",nil,function()L:Navigate({mode="auctions",market=market})end)
        if not entry then row(rows,"No saved history","Scan your starred Auction House favorites to begin recording prices.");return rows,"Price History" end
        local days=route.days or 30
        row(rows,"History range",days.." days / click to change",nil,function()
            route.days=({[7]=30,[30]=90,[90]=180})[days] or 7;T.leaf=1;T:RenderKnowledge(true)
        end)
        local samples=self:Samples(entry,days)
        local stats=self:Stats(samples)
        local newest=samples[#samples]
        row(rows,"Favorite-list price",price(newest)..(newest and (" / "..stamp(newest.at)) or "")..
            "\nLowest price shown by the native favorites list. Listed offers, not completed sales.")
        if stats.count>0 then
            local change=stats.change and string.format(" / %+.1f%% first to last",stats.change) or ""
            row(rows,"Observed range","Low "..L:Money(stats.low).." / High "..L:Money(stats.high)..
                "\nAverage "..L:Money(stats.mean).." / "..stats.count.." priced snapshots"..change)
        end
        if #samples>0 then
            rows[#rows+1]={title="Price over time",body="",full="Dated favorites-list prices. Gaps indicate unavailable prices; no price is inferred between scans.",chart=samples}
        else row(rows,"No observations in this range","Choose a longer range or scan at the Auction House.")end
        for i=#samples,1,-1 do
            local sample=samples[i]
            row(rows,stamp(sample.at),price(sample).." / Quantity listed: "..tostring(sample.quantity or "unknown"))
        end
        row(rows,"Keeping your records","Each completed scan saves a dated snapshot. Up to 240 snapshots per item are kept within the last 180 days. Unlisted items do not count as zero-priced offers.")
        row(rows,route.confirmForget and "Confirm: forget this item's history" or "Forget this item's history",
            route.confirmForget and "Click again to erase these saved observations. Auction House favorites are unchanged." or "Remove old history to free space; your starred favorite stays in the Auction House.",nil,function()
            if route.confirmForget then self:Forget(market,route.auctionKey);L:Navigate({mode="auctions",market=market})
            else route.confirmForget=true;T:RenderKnowledge(true)end
        end)
        return rows,entry.name or "Price History"
    end
    if self.active then
        row(rows,"Cancel scan","Stop this scan and keep previous history",nil,function()self:Stop("Scan cancelled. Previous history retained.")end)
    else
        row(rows,"Scan favorites",self.open and "Record the starred items in this character's Auction House favorites." or "Visit an auctioneer, then click here to record your starred favorites.",nil,function()
            -- New observations always belong to the character's current market.
            route.market=self:Market();T.leaf=1;self:Start()
        end)
    end
    row(rows,"Scan status",self.status or "No scan this session. Prices accumulate when you scan; nothing runs while you are away.")
    row(rows,"Market",(market or "Waiting for your faction")..(#markets>1 and " / click to change" or ""),nil,#markets>1 and function()
        for i,name in ipairs(markets)do if name==market then route.market=markets[i+1] or markets[1];break end end
        T.leaf=1;T:RenderKnowledge(true)
    end or nil)
    local scope=self:IsPrivate(market) and "Market details are incomplete. This history stays on this character."
        or "Characters in the same market share these prices. Older favorites stay in your records."
    row(rows,"Last scan",stamp(shelf and shelf.lastScan).."\n"..scope)
    local entries={};local query=(route.query or ""):lower()
    for id,entry in pairs(shelf and shelf.items or {})do
        if type(entry)=="table" and type(entry.key)=="table" then
            local name=entry.name or ("Item "..tostring(entry.key.itemID))
            if query=="" or name:lower():find(query,1,true) or tostring(entry.key.itemID)==query then entries[#entries+1]={id=id,entry=entry,name=name}end
        end
    end
    table.sort(entries,function(a,b)return a.name==b.name and a.id<b.id or a.name<b.name end)
    for _,value in ipairs(entries)do
        local entry=value.entry;local samples=self:Samples(entry,180);local last=samples[#samples]
        local variants={}
        if entry.key.itemLevel~=0 then variants[#variants+1]="level "..entry.key.itemLevel end
        if entry.key.itemSuffix~=0 then variants[#variants+1]="suffix "..entry.key.itemSuffix end
        if entry.key.battlePetSpeciesID~=0 then variants[#variants+1]="pet "..entry.key.battlePetSpeciesID end
        local id=value.id
        row(rows,value.name..(#variants>0 and (" ("..table.concat(variants,", ")..")") or ""),
            price(last).." / "..stamp(last and last.at).."\n"..#samples.." saved observations / click for history",nil,function()
                L:Navigate({mode="auctionhistory",market=market,auctionKey=id,days=30})
            end)
    end
    if #entries==0 then row(rows,"No matching price records","Star items in the Auction House, then use Scan favorites. You can search recorded item names above.")end
    return rows,"Auction Ledger"
end

-- A small ink chart shares the ordinary paginated book rows. Frames and lines
-- are reused, and there is no rendering loop or placeholder price data.
function A:DrawChart(parent,samples)
    local f=parent.auctionChart
    if not f then
        f=CreateFrame("Frame",nil,parent);f:SetPoint("TOPLEFT",parent,"TOPLEFT",0,-29);f:SetSize(286,171)
        parent.auctionChart=f;f.lines={};f.dots={}
        local function label(x,y,width)
            local t=f:CreateFontString(nil,"OVERLAY");t:SetFont("Fonts\\FRIZQT__.TTF",10,"")
            t:SetPoint("TOPLEFT",f,"TOPLEFT",x,-y);t:SetSize(width,18);t:SetJustifyH("LEFT");t:SetTextColor(.34,.20,.10)
            return t
        end
        f.high=label(0,0,285);f.low=label(0,132,285);f.first=label(10,151,90);f.last=label(194,151,90)
        f.hint=label(45,57,230)
        f.axis=f:CreateTexture(nil,"BACKGROUND");f.axis:SetPoint("TOPLEFT",f,"TOPLEFT",10,-131);f.axis:SetSize(274,1);f.axis:SetColorTexture(.4,.27,.13,.4)
    end
    for _,line in ipairs(f.lines)do line:Hide()end
    for _,dot in ipairs(f.dots)do dot:Hide()end
    f.hint:SetText("")
    local stats=self:Stats(samples)
    f.high:SetText(stats.high and ("High "..L:Money(stats.high)) or "No listed price")
    f.low:SetText(stats.low and ("Low "..L:Money(stats.low)) or "")
    f.first:SetText(samples[1] and stamp(samples[1].at,true) or "")
    f.last:SetText(samples[#samples] and stamp(samples[#samples].at,true) or "")
    local first,last=samples[1] and samples[1].at or 0,samples[#samples] and samples[#samples].at or 0
    local span=math.max(1,last-first)
    local prev,lineCount,dotCount=nil,0,0
    for _,sample in ipairs(samples)do
        if sample.price and stats.low then
            local x=10+(last==first and .5 or (sample.at-first)/span)*274
            local y=stats.high==stats.low and 76 or 124-(sample.price-stats.low)/(stats.high-stats.low)*98
            dotCount=dotCount+1;local dot=f.dots[dotCount]
            if not dot then dot=f:CreateTexture(nil,"OVERLAY");dot:SetSize(4,4);dot:SetColorTexture(.38,.16,.06,1);f.dots[dotCount]=dot end
            dot:ClearAllPoints();dot:SetPoint("TOPLEFT",f,"TOPLEFT",x-2,-y+2);dot:Show()
            if prev and type(f.CreateLine)=="function" then
                lineCount=lineCount+1;local line=f.lines[lineCount]
                if not line then line=f:CreateLine(nil,"ARTWORK");line:SetThickness(2);line:SetColorTexture(.46,.23,.08,.9);f.lines[lineCount]=line end
                line:SetStartPoint("TOPLEFT",f,prev.x,-prev.y);line:SetEndPoint("TOPLEFT",f,x,-y);line:Show()
            end
            prev={x=x,y=y}
        else prev=nil end
    end
    if stats.count==0 then f.hint:SetText("No priced observations in this range")end
    f:Show()
end
