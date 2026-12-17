local _, T = ...
local P = {}
T.Persistence = P

function P:Initialize(account)
    account = type(account) == "table" and account or {}
    account.version = 3
    for _, key in ipairs({ "modules", "diagnostics", "acceptance" }) do
        if type(account[key]) ~= "table" then account[key] = {} end
    end
    T.account = account
    account.notes = type(account.notes) == "table" and account.notes or {}
    for _, side in ipairs({"left", "right"}) do
        if type(account.notes[side]) ~= "string" then account.notes[side] = "" end
    end
    account.auctions = type(account.auctions)=="table" and account.auctions or {}
    account.auctions.markets = type(account.auctions.markets)=="table" and account.auctions.markets or {}
    account.auctions.version = 1
    local db = T.db -- The original Initialize has already preserved legacy fields.
    db.version = 3
    for _, key in ipairs({ "discoveries", "journal", "goals", "entryNotes", "bookmarks", "privateAuctionMarkets" }) do
        if type(db[key]) ~= "table" then db[key] = {} end
    end
    db.knowledge = type(db.knowledge) == "table" and db.knowledge or {}
    local function bounded(value, fallback, low, high)
        value=tonumber(value)
        if not value or value~=value or value==math.huge or value==-math.huge then return fallback end
        return math.max(low,math.min(high,value))
    end
    db.launcher=type(db.launcher)=="table" and db.launcher or {}
    local icon=db.launcher
    icon.size=bounded(icon.size,64,24,128)
    icon.x=bounded(icon.x,.90,0,1);icon.y=bounded(icon.y,.30,0,1)
    icon.shown=icon.shown~=false;icon.locked=icon.locked==true
    db.itemTooltip=type(db.itemTooltip)=="table" and db.itemTooltip or {}
    for _,key in ipairs({"enabled","quests","crafting","vendor","auction"}) do db.itemTooltip[key]=db.itemTooltip[key]~=false end
    self.count = 0
    for _ in pairs(db.discoveries) do self.count = self.count + 1 end
    return account
end

function P:Remember(entity)
    if not T.Compat:IsSafe(entity) or type(entity) ~= "table" or not entity.key then return end
    local discoveries = T.db.discoveries
    entity.observedAt = T.Compat:Now()
    entity.provenance = "discovery"
    if not discoveries[entity.key] then self.count = (self.count or 0) + 1 end
    discoveries[entity.key] = entity
    if T.ItemTooltips and entity.kind=="recipe" then T.ItemTooltips:ObserveRecipe(entity)end
    if self.count <= 1500 then return end
    local oldestKey, oldest = nil, math.huge
    for key, entry in pairs(discoveries) do
        if (entry.observedAt or 0) < oldest then oldestKey, oldest = key, entry.observedAt or 0 end
    end
    if oldestKey then
        if T.ItemTooltips then T.ItemTooltips:ForgetRecipe(oldestKey)end
        discoveries[oldestKey] = nil; self.count = self.count - 1
    end
end

function P:Journal(event, title, target)
    local list = T.db.journal
    local last = list[#list]
    local now = T.Compat:Now()
    if last and last.event == event and last.target == target and last.at == now then return end
    list[#list + 1] = { event = event, title = title, target = target, at = now }
    while #list > 200 do table.remove(list, 1) end
end

function P:Bookmark(key)
    local marks = T.db.bookmarks
    for i, value in ipairs(marks) do
        if value == key then table.remove(marks, i); return false end
    end
    if #marks >= 100 then table.remove(marks, 1) end
    marks[#marks + 1] = key
    return true
end
