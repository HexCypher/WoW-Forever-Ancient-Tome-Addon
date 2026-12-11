local _, T = ...
local C, R = T.Compat, T.Registry
local B = {}; T.Bridges = B

function B:ForeverAddon(name)
    local interface = C:Call("C_AddOns.GetAddOnMetadata", name, "Interface")
    return type(interface) == "string" and interface:find("16001",1,true) ~= nil
end

function B:Price(id)
    if not R:Enabled("economy") or C:InCombat() or not self:ForeverAddon("Auctionator") then return nil end
    if not C:Has("Auctionator.API.v1.GetAuctionPriceByItemID") then return nil end
    local price = C:Call("Auctionator.API.v1.GetAuctionPriceByItemID", "AncientTome", id)
    local age
    if C:Has("Auctionator.API.v1.GetAuctionAgeByItemID") then age = C:Call("Auctionator.API.v1.GetAuctionAgeByItemID", "AncientTome", id) end
    if type(price) == "number" and price >= 0 then return price, age end
end

function B:Waypoint(location, title)
    if not R:Enabled("atlas") or C:InCombat() then return false, "Waypoints are unavailable while this chapter is disabled or you are in combat." end
    if location and C:IsSafe(location) and not location.map and location.area then
        location = { map=T.QuestieProvider.MapForArea(location.area),x=location.x,y=location.y }
    end
    if not C:IsSafe(location) or not location or not location.map or type(location.x) ~= "number" or type(location.y) ~= "number"
        or location.x < 0 or location.x > 1 or location.y < 0 or location.y > 1 then return false, "No verified map coordinates." end
    if not C:Call("C_Map.GetMapInfo", location.map) then return false, "This map is not available in the client." end
    if self:ForeverAddon("TomTom") and C:Has("TomTom.AddWaypoint") then
        local uid = C:Call("TomTom.AddWaypoint", TomTom, location.map, location.x, location.y, { title = title, persistent = false, minimap = true, world = true })
        if uid then return true, "Waypoint added to TomTom." end
    end
    if C:Call("C_Map.CanSetUserWaypointOnMap", location.map) then
        local point = { uiMapID = location.map, position = C:Call("CreateVector2D", location.x, location.y) }
        if point.position and C:Call("C_Map.SetUserWaypoint", point) then
            C:Call("C_SuperTrack.SetSuperTrackedUserWaypoint", true)
            return true, "Waypoint inscribed on your map."
        end
    end
    return false, "The client cannot place a waypoint on this map."
end

-- Read-only map journal access. Journal IDs never share the ENCOUNTER_END ID namespace.
function B:SurveyJournal()
    if C:InCombat() or not R:Enabled("expeditions") then return end
    local map = C:Call("C_Map.GetBestMapForUnit", "player")
    if not map then return end
    for _, row in ipairs(C:Call("C_EncounterJournal.GetDungeonEntrancesForMap", map) or {}) do
        if row.journalInstanceID and row.journalInstanceID > 0 then
            local id = row.journalInstanceID
            local e = { key="journalinstance:"..id,kind="journalinstance",id=id,title=row.name,source="Client map journal",facts={{"Description",row.description}},relations={} }
            R:Link(e,"Entrance in","map",map)
            if row.position then e.locations={{map=map,x=row.position.x,y=row.position.y}} end
            T.Persistence:Remember(e)
        end
    end
    for _, row in ipairs(C:Call("C_EncounterJournal.GetEncountersOnMap", map) or {}) do
        local name, description = C:Call("EJ_GetEncounterInfo", row.encounterID)
        if name then
            local e = { key="journalboss:"..row.encounterID,kind="journalboss",id=row.encounterID,title=name,source="Client map journal",facts={{"Description",description}},relations={},locations={{map=map,x=row.mapX,y=row.mapY}} }
            R:Link(e,"Encounter map","map",map); T.Persistence:Remember(e)
        end
    end
    R:Invalidate()
end

function B:BossSections(id)
    if C:InCombat() then return {} end
    local _, _, _, root = C:Call("EJ_GetEncounterInfo", id)
    local facts, pending, seen = {}, {root}, {}
    while #pending > 0 and #facts < 64 do
        local section = table.remove(pending)
        if section and section > 0 and not seen[section] then
            seen[section] = true
            local info = C:Call("C_EncounterJournal.GetSectionInfo", section)
            if info then
                if info.description and info.description ~= "" then facts[#facts+1]={info.title,info.description} end
                if info.siblingSectionID then pending[#pending+1]=info.siblingSectionID end
                if info.firstChildSectionID then pending[#pending+1]=info.firstChildSectionID end
            end
        end
    end
    return facts
end

function B:CaptureJournalLoot()
    if C:InCombat() or not R:Enabled("expeditions") then return 0 end
    if not EncounterJournal or not EncounterJournal:IsShown() then return 0 end
    local count, found = math.min(C:Call("EJ_GetNumLoot") or 0, 500), 0
    for i=1,count do
        local row = C:Call("C_EncounterJournal.GetLootInfoByIndex",i)
        if row and row.itemID and row.encounterID then
            local name = C:Call("EJ_GetEncounterInfo",row.encounterID)
            if name then
                local key = "journalboss:"..row.encounterID
                local e = T.db.discoveries[key] or {key=key,kind="journalboss",id=row.encounterID,title=name,facts={},relations={},source="Your open encounter journal"}
                R:Link(e,"Journal loot (current filters)","item",row.itemID)
                T.Persistence:Remember(e);found=found+1
            end
        end
    end
    R:Invalidate();return found
end

local equipSlots = { INVTYPE_HEAD={1},INVTYPE_NECK={2},INVTYPE_SHOULDER={3},INVTYPE_CHEST={5},INVTYPE_ROBE={5},INVTYPE_WAIST={6},INVTYPE_LEGS={7},INVTYPE_FEET={8},INVTYPE_WRIST={9},INVTYPE_HAND={10},INVTYPE_FINGER={11,12},INVTYPE_TRINKET={13,14},INVTYPE_CLOAK={15},INVTYPE_WEAPON={16,17},INVTYPE_2HWEAPON={16},INVTYPE_WEAPONMAINHAND={16},INVTYPE_WEAPONOFFHAND={17},INVTYPE_SHIELD={17},INVTYPE_HOLDABLE={17},INVTYPE_RANGED={18},INVTYPE_RANGEDRIGHT={18},INVTYPE_THROWN={18} }
function B:Compare(id)
    local candidate = T.Live:Item(id)
    local rows = {}
    if not candidate then return {{"Comparison","Item details are loading or unavailable."}} end
    for _, slot in ipairs(equipSlots[candidate.equip] or {}) do
        local equipped = T.Live.equipment[slot]
        if equipped then
            local old = T.Live:Item(equipped.id)
            -- Query the exact equipped link so enchants/random suffixes are retained.
            local stats = C:Call("C_Item.GetItemStats",equipped.link)
            rows[#rows+1]={"Compared with slot "..slot, old and old.title or equipped.link, key="item:"..equipped.id}
            if candidate.level and old and old.level then rows[#rows+1]={"Item level difference",string.format("%+d",candidate.level-old.level)} end
            local keys={}; for key in pairs(candidate.stats or {}) do keys[key]=true end;for key in pairs(stats or {}) do keys[key]=true end
            local sorted={};for key in pairs(keys)do sorted[#sorted+1]=key end;table.sort(sorted)
            for _,key in ipairs(sorted)do
                local delta=((candidate.stats or {})[key] or 0)-((stats or {})[key] or 0)
                if delta~=0 then rows[#rows+1]={_G[key] or key,string.format("%+g",delta)} end
            end
        else rows[#rows+1]={"Equipment slot "..slot,"Empty"} end
    end
    rows[#rows+1]={"Interpretation","Base candidate versus equipped item. These differences are not a class-weighted upgrade score; usability, set bonuses and unique effects require your judgment."}
    return rows
end
