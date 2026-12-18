local _, T = ...
local Q = { id = "questiedb", title = "QuestieDB Forever", provenance = "static", module = "reference",
    kinds = { quest = true, npc = true, item = true, object = true, area = true, dungeon = true } }
T.QuestieProvider = Q
local names = { quest = "Quest", npc = "Npc", item = "Item", object = "Object" }
local areaMaps, areas, dungeons, parents

function Q.ready()
    local lib = _G.LibQuestieDB
    if type(lib) ~= "table" or type(lib.RequireContract) ~= "function" then return false end
    local ok = lib.RequireContract(1)
    if not ok or not lib.ModeIndicator or not lib.ModeIndicator.GetStatus then return false end
    local status = lib.ModeIndicator.GetStatus()
    local flavor = T.Compat:Call("C_AddOns.GetAddOnMetadata", "QuestieDB", "X-Flavor")
    return flavor == "Forever" or (status and status.mode == "source" and status.expansion == "Forever")
end

local function api(kind) return LibQuestieDB[names[kind]] end
local function get(kind, id, field) return api(kind).Get(id, field) end

local function support()
    if areas then return end
    areas, areaMaps, dungeons, parents = {}, {}, {}, {}
    local zone = LibQuestieDB.Support and LibQuestieDB.Support.Get("ZoneDB")
    if not zone then return end
    -- Parse only numeric table entries from the documented data strings; never execute source.
    local private = zone.private or {}
    for _, key in ipairs({ "areaIdToUiMapId", "areaIdToUiMapIdOverride" }) do
        local text = private[key]
        if type(text) == "string" then
            for area, map in text:gmatch("%[(%d+)%]%s*=%s*(%d+)") do areaMaps[tonumber(area)] = tonumber(map) end
        elseif type(text) == "table" then
            for area, map in pairs(text) do if type(area) == "number" and type(map) == "number" then areaMaps[area] = map end end
        end
    end
    for id in pairs(areaMaps) do if id > 0 then areas[#areas + 1] = id end end
    table.sort(areas)
    -- Dungeon membership is derived from the provider's owned Forever support data.
    local raw = zone.private and zone.private.dungeons
    if type(raw) == "table" then
        for id, row in pairs(raw) do if type(id) == "number" and type(row) == "table" then dungeons[id] = row end end
    end
    for _, key in ipairs({"subZoneToParentZone", "subZoneToParentZoneOverride"}) do
        local value = private[key]
        if type(value) == "string" then
            for child, parent in value:gmatch("%[(%d+)%]%s*=%s*(%d+)") do parents[tonumber(child)] = tonumber(parent) end
        elseif type(value) == "table" then
            for child, parent in pairs(value) do
                if type(child) == "number" and type(parent) == "number" then parents[child] = parent end
            end
        end
    end
end

-- Public provider access only; the planner does not copy or persist a second quest database.
function Q.Read(kind, id, field)
    local source = api(kind)
    if source and type(id) == "number" and source.Exists(id) then return source.Get(id, field) end
end

function Q.AreaGroup(id)
    support()
    local set = {[id] = true}
    local dungeon = dungeons[id]
    for _, alias in ipairs(dungeon and dungeon[2] or {}) do set[alias] = true end
    -- Follow descendants, never a dungeon's outdoor entrance region. Bound malformed cycles.
    for _ = 1, 16 do
        local changed = false
        for child, parent in pairs(parents) do
            if set[parent] and not set[child] and not dungeons[child] then set[child] = true; changed = true end
        end
        if not changed then break end
    end
    return set
end

function Q.MapForArea(area)
    support()
    local map = areaMaps[area]
    -- Mapping data can contain historical routing aliases; require the current client to recognize it.
    if map and map > 0 and T.Compat:Call("C_Map.GetMapInfo", map) then return map end
end

function Q.DungeonRegion(id)
    support()
    local row=dungeons[id]
    return row and row[3] and Q.name("area",row[3])
end

function Q.list(kind)
    if kind == "area" then support(); return areas end
    if kind == "dungeon" then support(); local ids = {}; for id in pairs(dungeons) do ids[#ids + 1] = id end; table.sort(ids); return ids end
    local entity = api(kind)
    return entity and entity.GetAllIds() or {}
end

function Q.name(kind, id)
    if kind == "area" then return T.Compat:Call("C_Map.GetAreaInfo", id) or ("Area " .. id) end
    if kind == "dungeon" then support(); return dungeons[id] and dungeons[id][1] end
    return get(kind, id, "name")
end

local function links(entity, relation, kind, values, pair)
    for _, value in ipairs(type(values) == "table" and values or {}) do
        local id = pair and type(value) == "table" and value[1] or value
        if type(id) == "number" and id > 0 then T.Registry:Link(entity, relation, kind, id) end
    end
end

local function spawns(entity, values)
    local count = 0
    for area, points in pairs(type(values) == "table" and values or {}) do
        T.Registry:Link(entity, "Found in", "area", area)
        for _, point in ipairs(points) do
            if type(point) == "table" and type(point[1]) == "number" and type(point[2]) == "number"
                and point[1] >= 0 and point[1] <= 100 and point[2] >= 0 and point[2] <= 100 then
                count = count + 1
                if count <= 12 then
                    entity.locations = entity.locations or {}
                    entity.locations[#entity.locations + 1] = { area = area, x = point[1] / 100, y = point[2] / 100 }
                end
            end
        end
    end
end

function Q.get(kind, id)
    if kind == "area" then
        support(); if not areaMaps[id] then return nil end
        local e = { title = Q.name(kind, id), facts = {}, relations = {} }
        e.facts[#e.facts + 1] = { "Area ID", tostring(id) }
        local map = Q.MapForArea(id)
        if map then T.Registry:Link(e, "Client map", "map", map) end
        e.facts[#e.facts + 1] = { "Coordinates", "Creature and object entries link their recorded locations to this area." }
        return e
    elseif kind == "dungeon" then
        support(); local row = dungeons[id]; if not row then return nil end
        local e = { title = row[1], facts = {}, relations = {}, locations = {} }
        for _, loc in ipairs(row[4] or {}) do
            if loc[2] and loc[3] then e.locations[#e.locations + 1] = { area = loc[1], x = loc[2]/100, y = loc[3]/100 } end
        end
        if row[3] then T.Registry:Link(e, "Entrance region", "area", row[3]) end
        e.facts[1] = { "Expedition record", "Entrance data from the Forever provider. Boss mechanics are not included." }
        return e
    end
    if not api(kind).Exists(id) then return nil end
    local e = { title = get(kind,id,"name"), facts = {}, relations = {}, level = nil }
    local function fact(label, field)
        local value = get(kind,id,field)
        if value ~= nil and value ~= "" then e.facts[#e.facts + 1] = { label, T.Compat:Plain(value) } end
        return value
    end
    if kind == "quest" then
        e.facts[#e.facts+1]={"Faction",T.Factions:Quest(id)}
        e.level = fact("Quest level", "questLevel")
        fact("Minimum level", "requiredLevel")
        local text = get(kind,id,"objectivesText")
        if type(text) == "table" then for _, value in ipairs(text) do e.facts[#e.facts + 1] = { "Objective", value } end end
        for _, pair in ipairs({{"startedBy","Begins with"},{"finishedBy","Return to"}}) do
            local groups = get(kind,id,pair[1]) or {}
            links(e,pair[2],"npc",groups[1]);links(e,pair[2],"object",groups[2]);links(e,pair[2],"item",groups[3])
        end
        for _, pair in ipairs({{"preQuestGroup","Requires all"},{"preQuestSingle","Requires one"}}) do
            for _, prerequisite in ipairs(get(kind,id,pair[1]) or {}) do
                if type(prerequisite)=="number" and prerequisite~=0 then
                    T.Registry:Link(e,pair[2].." (completed)","quest",math.abs(prerequisite))
                end
            end
        end
        links(e,"Leads to", "quest",get(kind,id,"childQuests"))
        local supersedes = get(kind,id,"nextQuestInChain")
        if supersedes and supersedes > 0 then T.Registry:Link(e,"Superseded by","quest",supersedes) end
        links(e,"Mutually exclusive", "quest",get(kind,id,"exclusiveTo"))
        local objectives = get(kind,id,"objectives") or {}
        links(e,"Objective", "npc",objectives[1],true);links(e,"Objective", "object",objectives[2],true);links(e,"Needed item", "item",objectives[3],true)
        local area = get(kind,id,"zoneOrSort")
        if area and area > 0 then T.Registry:Link(e,"Region","area",area) end
        local sourceItem = get(kind,id,"sourceItemId")
        if sourceItem and sourceItem > 0 then T.Registry:Link(e,"Quest item","item",sourceItem) end
    elseif kind == "npc" then
        e.level = fact("Minimum level","minLevel");fact("Maximum level","maxLevel");fact("Occupation","subName")
        spawns(e,get(kind,id,"spawns"))
        links(e,"Offers quest","quest",get(kind,id,"questStarts"));links(e,"Receives quest","quest",get(kind,id,"questEnds"))
        e.facts[#e.facts+1] = { "Creature statistics", "Health and abilities are not supplied by this provider. No estimates are substituted." }
    elseif kind == "item" then
        e.level = fact("Item level","itemLevel");fact("Required level","requiredLevel")
        links(e,"Dropped by","npc",get(kind,id,"npcDrops"));links(e,"Found in object","object",get(kind,id,"objectDrops"))
        links(e,"Sold by","npc",get(kind,id,"vendors"));links(e,"Reward from","quest",get(kind,id,"questRewards"))
        links(e,"Related quest","quest",get(kind,id,"relatedQuests"))
        local quest = get(kind,id,"startQuest");if quest and quest > 0 then T.Registry:Link(e,"Begins quest","quest",quest) end
    elseif kind == "object" then
        spawns(e,get(kind,id,"spawns"))
        links(e,"Begins quest","quest",get(kind,id,"questStarts"));links(e,"Finishes quest","quest",get(kind,id,"questEnds"))
    end
    return e
end

T.Registry:RegisterModule({ id = "reference" })
T.Registry:RegisterProvider(Q)

-- Reverse relationships are computed on request, in finite batches. No duplicate item DB.
function Q.Related(kind, id, callback)
    if not Q.ready() or (kind ~= "quest" and kind ~= "npc") then callback({}); return end
    local ids = LibQuestieDB.Item.GetAllIds()
    local cursor, found = 1, {}
    local serial = T.Logic.serial
    local function has(values)
        for _, value in ipairs(type(values) == "table" and values or {}) do if value == id then return true end end
        return false
    end
    local function step()
        if serial ~= T.Logic.serial then return end
        if T.Compat:InCombat() then T.Logic.waiting = step; return end
        for _ = 1, 40 do
            local item = ids[cursor]
            cursor = cursor + 1
            if not item then callback(found); return end
            local fields = kind == "quest" and { {"questRewards","Rewards"} } or { {"npcDrops","May drop"}, {"vendors","Sells"} }
            for _, field in ipairs(fields) do
                if has(LibQuestieDB.Item.Get(item, field[1])) then
                    found[#found + 1] = { key = "item:" .. item, relation = field[2] }
                end
            end
            if #found >= 300 then callback(found, true); return end
        end
        T.Logic:Schedule(function() T.Compat:Guard("reverse-relations", step) end)
    end
    T.Logic:Schedule(function() T.Compat:Guard("reverse-relations", step) end)
end
