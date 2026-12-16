local _, T = ...
local C, R = T.Compat, T.Registry
local Live = { items = {}, quests = {}, equipment = {}, party = {}, jobs = {}, dirty = {} }
T.Live = Live

function Live:Item(id)
    if C:InCombat() then return nil end
    local name, link, quality, level, required, itemType, subtype, stack, equip, icon, vendor = C:Call("C_Item.GetItemInfo", id)
    if not name then
        if not self.items[id] then self.items[id] = true; C:Call("C_Item.RequestLoadItemDataByID", id) end
        return nil
    end
    local e = { key = "item:" .. id, id = id, kind = "item", title = name, level = level, link = link,
        equip = equip, required = required, subtype = subtype, icon = icon, vendor = vendor, provenance = "live", source = "Client item cache", facts = {}, relations = {} }
    e.facts = { {"Item level", tostring(level)}, {"Required level", tostring(required)}, {"Type", (itemType or "Unknown") .. " / " .. (subtype or "Unknown")},
        {"Vendor sell value", T.Logic:Money(vendor)} }
    e.stats = link and C:Call("C_Item.GetItemStats", link) or nil
    return e
end

-- A missing or restricted inventory API must not turn into an empty slot.
function Live:EquippedLink(slot)
    local occupied
    if ItemLocation and ItemLocation.CreateFromEquipmentSlot and C:Has("C_Item.DoesItemExist") and C:Has("C_Item.GetItemLink") then
        local ok, location = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slot)
        if ok and location then
            local exists = C:Call("C_Item.DoesItemExist", location)
            if exists == false then return nil, true end
            if exists then
                occupied = true
                local link = C:Call("C_Item.GetItemLink", location)
                if type(link) == "string" then return link, true end
            end
        end
    end
    if type(GetInventoryItemLink) == "function" then
        local ok, link = pcall(GetInventoryItemLink, "player", slot)
        if ok and C:IsSafe(link) then
            if type(link) == "string" then return link, true end
            if link == nil and not occupied and not (C:Has("GetInventoryItemID") and C:Call("GetInventoryItemID","player",slot)) then return nil, true end
        end
    end
    return nil, false
end

function Live:Equipment()
    if not R:Enabled("armory") then return end
    if C:InCombat() then self.dirty.equipment = true; return end
    self.equipment = {}
    for slot = 1, 19 do
        local link = self:EquippedLink(slot)
        if type(link) == "string" then
            local id = tonumber(link:match("item:(%d+)"))
            if id then self.equipment[slot] = { id = id, link = link }; self:Item(id) end
        end
    end
    R:Invalidate()
end

function Live:Quests()
    if not R:Enabled("quests") then return end
    if C:InCombat() then self.dirty.quests = true; return end
    self.quests = {}
    local count = C:Call("C_QuestLog.GetNumQuestLogEntries") or 0
    for i = 1, count do
        local row = C:Call("C_QuestLog.GetInfo", i)
        if row and not row.isHeader and type(row.questID) == "number" and row.questID > 0 then
            local entity = { key = "quest:" .. row.questID, kind = "quest", id = row.questID, title = row.title,
                level = row.level, facts = {}, relations = {}, source = "Your quest log", provenance = "live" }
            for _, objective in ipairs(C:Call("C_QuestLog.GetQuestObjectives", row.questID) or {}) do
                entity.facts[#entity.facts + 1] = { "Objective", objective.text or "" }
            end
            self.quests[row.questID] = entity
        end
    end
    R:Invalidate()
end

function Live:Location()
    if not R:Enabled("atlas") then return end
    if C:InCombat() then self.dirty.location = true; return end
    local map = C:Call("C_Map.GetBestMapForUnit", "player")
    local info = map and C:Call("C_Map.GetMapInfo", map)
    if not info then return end
    local known = T.db.discoveries["map:" .. map]
    local entity = { key = "map:" .. map, id = map, kind = "map", title = info.name, facts = {}, relations = {}, source = "Your travels" }
    if info.parentMapID and info.parentMapID > 0 then R:Link(entity,"Part of","map",info.parentMapID) end
    T.Persistence:Remember(entity)
    if not known then T.Persistence:Journal("visited", "Visited " .. info.name, entity.key) end
    R:Invalidate()
end

function Live:RecordPlace(title)
    if not R:Enabled("atlas") then return false, "The Atlas chapter is disabled." end
    if C:InCombat() then return false, "Wait until you are out of combat." end
    local map = C:Call("C_Map.GetBestMapForUnit", "player")
    local position = map and C:Call("C_Map.GetPlayerMapPosition", map, "player")
    if not position or type(position.x) ~= "number" or type(position.y) ~= "number" then return false, "Position is unavailable here." end
    local id = tostring(map) .. "_" .. math.floor(position.x * 10000) .. "_" .. math.floor(position.y * 10000)
    local entity = { key = "poi:" .. id, kind = "poi", id = id, title = title ~= "" and title or "A place to remember",
        source = "Your field notes", facts = {}, relations = {}, locations = {{ map = map, x = position.x, y = position.y }} }
    R:Link(entity,"Located in","map",map)
    T.Persistence:Remember(entity);R:Invalidate()
    return true, entity.key
end

function Live:Profession()
    if not R:Enabled("professions") then return end
    if C:InCombat() then self.dirty.profession = true; return end
    if C:Call("C_TradeSkillUI.IsTradeSkillReady") ~= true then return end
    if C:Call("C_TradeSkillUI.IsTradeSkillLinked") or C:Call("C_TradeSkillUI.IsTradeSkillGuild") or C:Call("C_TradeSkillUI.IsNPCCrafting") then return end
    local ids = C:Call("C_TradeSkillUI.GetAllRecipeIDs") or {}
    local profession=C:Call("C_TradeSkillUI.GetBaseProfessionInfo")
    local professionName=profession and profession.professionName
    local serial = (self.professionSerial or 0) + 1
    self.professionSerial = serial
    local cursor = 1
    local function step()
        if self.professionSerial ~= serial or not R:Enabled("professions") then return end
        if C:InCombat() then self.dirty.profession = true; return end
        if C:Call("C_TradeSkillUI.IsTradeSkillReady") ~= true then return end
        for _ = 1, 30 do
            local id = ids[cursor]; cursor = cursor + 1
            if not id then self.jobs.profession = nil; R:Invalidate();return end
            local info = C:Call("C_TradeSkillUI.GetRecipeInfo", id)
            local schematic = info and C:Call("C_TradeSkillUI.GetRecipeSchematic", id, false)
            if info and info.name and not info.isDummyRecipe and schematic then
                local e = { key = "recipe:" .. id, kind = "recipe", id = id, title = info.name, facts = {}, relations = {},
                    ingredients = {}, profession=professionName, source = "Your profession window" }
                e.facts[1] = { "Learned", info.learned and "Yes" or "No" }
                local output = schematic.outputItemID
                if output and output > 0 then R:Link(e,"Creates","item",output) end
                for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
                    if slot.required ~= false and (slot.quantityRequired or 0) > 0 then
                        local options = slot.reagents or {}
                        local reagent = options[1]
                        if reagent and reagent.itemID then
                            e.ingredients[#e.ingredients + 1] = { id = reagent.itemID, quantity = slot.quantityRequired, alternatives = #options > 1 }
                            R:Link(e, "Ingredient", "item", reagent.itemID, "x" .. slot.quantityRequired .. (#options > 1 and " (one of several options)" or ""))
                            for optionIndex=2,#options do
                                if options[optionIndex].itemID then R:Link(e,"Alternative ingredient","item",options[optionIndex].itemID)end
                            end
                        end
                    end
                end
                T.Persistence:Remember(e)
            end
        end
        if C_Timer and C_Timer.NewTimer then self.jobs.profession = C_Timer.NewTimer(0.02, function() C:Guard("recipe-batch",step) end) end
    end
    C:Guard("recipes",step)
end

function Live:Party()
    if not R:Enabled("party") then return end
    if C:InCombat() then self.dirty.party = true; return end
    self.party = {}
    local raid = C:Call("IsInRaid")
    local count = raid and (C:Call("GetNumGroupMembers") or 0) or (C:Call("GetNumSubgroupMembers") or 0)
    for i = 0, math.min(count,40) do
        local unit = i == 0 and "player" or (raid and "raid" or "party") .. i
        if not (raid and i == 0) then
            local name = C:Call("UnitName",unit)
            local class = C:Call("UnitClass",unit)
            local role = C:Call("UnitGroupRolesAssigned",unit)
            if name then self.party[#self.party + 1] = { name = name, class = class, role = role } end
        end
    end
    R:Invalidate()
end

function Live:Queue(key, fn)
    if self.jobs[key] then return end
    if C_Timer and C_Timer.NewTimer then
        self.jobs[key] = C_Timer.NewTimer(0.25, function()
            self.jobs[key] = nil
            C:Guard("collect:" .. key, fn, self)
        end)
    end
end

function Live:Resume()
    local dirty = self.dirty;self.dirty = {}
    if dirty.equipment and R:Enabled("armory") then self:Equipment() end
    if dirty.quests and R:Enabled("quests") then self:Quests() end
    if dirty.location and R:Enabled("atlas") then self:Location() end
    if dirty.profession and R:Enabled("professions") then self:Profession() end
    if dirty.party and R:Enabled("party") then self:Party() end
end

local function ids(kind)
    local out, seen = {}, {}
    local function add(id) if not seen[id] then out[#out + 1] = id;seen[id] = true end end
    if kind == "item" then for _, row in pairs(Live.equipment) do add(row.id) end end
    if kind == "quest" then for id in pairs(Live.quests) do add(id) end end
    if kind == "character" then add("self") end
    if kind == "party" then add("current") end
    table.sort(out,function(a,b)return tostring(a)<tostring(b) end)
    return out
end

local liveProvider = { id = "client", title = "Current client", provenance = "live", kinds = { item=true,quest=true,map=true,character=true,party=true } }
function liveProvider.ready() return true end
function liveProvider.list(kind) return ids(kind) end
function liveProvider.get(kind,id)
    if kind == "item" then return Live:Item(id) end
    if kind == "quest" then return Live.quests[id] end
    if kind == "map" then
        local info = C:Call("C_Map.GetMapInfo",id)
        if info then return { title=info.name, facts={{"Map ID",tostring(id)}},relations={} } end
    end
    if kind == "character" and id == "self" then
        local e = { title=C:Call("UnitName","player") or "Your character", facts={},relations={} }
        local class=C:Call("UnitClass","player");local level=C:Call("UnitLevel","player")
        if class then e.facts[#e.facts+1]={"Class",class} end
        if level then e.facts[#e.facts+1]={"Level",tostring(level)} end
        for slot,row in pairs(Live.equipment) do R:Link(e,"Equipment slot "..slot,"item",row.id) end
        return e
    end
    if kind == "party" and id == "current" then
        local e={title="Your company",facts={},relations={}}
        for _,row in ipairs(Live.party) do e.facts[#e.facts+1]={row.name,(row.class or "Unknown class").." / "..(row.role or "Unassigned role")} end
        if #e.facts==0 then e.facts[1]={"Company","No public party information is available."} end
        for key in pairs(T.db.goals) do local k,v=R:Split(key);if k then R:Link(e,"Your shared-plan objective",k,v) end end
        e.facts[#e.facts+1]={"Group progress","Objectives are your local plan. Other players' quest progress and cooldowns are not inferred or transmitted."}
        return e
    end
end
function liveProvider.name(kind,id) local e=liveProvider.get(kind,id);return e and e.title end
R:RegisterProvider(liveProvider)

local discovered={id="discoveries",title="Your discoveries",provenance="discovery",kinds={recipe=true,map=true,poi=true,encounter=true,achievement=true,journalinstance=true,journalboss=true}}
function discovered.list(kind)
    local out={};for _,e in pairs(T.db.discoveries) do if e.kind==kind then out[#out+1]=e.id end end
    table.sort(out,function(a,b)return tostring(a)<tostring(b)end);return out
end
function discovered.get(kind,id) return T.db.discoveries[R:Key(kind,id)] end
function discovered.name(kind,id) local e=discovered.get(kind,id);return e and e.title end
R:RegisterProvider(discovered)
