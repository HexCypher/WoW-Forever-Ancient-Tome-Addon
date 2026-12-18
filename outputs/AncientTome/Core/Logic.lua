local _, T = ...
local L = { serial = 0, back = {}, forward = {}, current = { mode = "index" } }
T.Logic = L

function L:Cancel()
    self.serial = self.serial + 1
    local loot=T.DungeonLoot
    if loot and loot.job and not loot.job.done then loot.job=nil end
    if self.timer and self.timer.Cancel then self.timer:Cancel() end
    self.timer, self.waiting = nil, nil
end

function L:Schedule(fn)
    if T.Compat:InCombat() then self.waiting = fn; return end
    if C_Timer and C_Timer.NewTimer then self.timer = C_Timer.NewTimer(0.01, fn)
    else T.Diagnostics:Record("missing-api", "C_Timer.NewTimer") end
end

function L:Resume()
    local job = self.waiting
    self.waiting = nil
    if job then self:Schedule(job) end
end

function L:Search(query, filters, callback)
    self:Cancel()
    local serial = self.serial
    filters = filters or {}
    query = tostring(query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local jobs, results, seen = {}, {}, {}
    local typedKind, typedID = T.Registry:Split(query)
    if typedKind then filters.kind, query = typedKind, tostring(typedID) end
    local faction=T.Factions:Get("quest")
    local reference=T.Registry:Available(T.QuestieProvider)
    for _, id in ipairs(T.Registry.providerOrder) do
        local provider = T.Registry.providers[id]
        if T.Registry:Available(provider) and (not filters.provenance or provider.provenance == filters.provenance) then
            local kinds = {}
            for kind in pairs(provider.kinds) do kinds[#kinds + 1] = kind end
            table.sort(kinds)
            for _, kind in ipairs(kinds) do
                if not filters.kind or filters.kind == kind then
                    jobs[#jobs + 1] = { p = provider, kind = kind, cursor = 1 }
                end
            end
        end
    end
    local jobIndex, examined = 1, 0
    local function finish(truncated)
        table.sort(results, function(a, b)
            if a.title == b.title then return a.key < b.key end
            return a.title:lower() < b.title:lower()
        end)
        T.Compat:Guard("search-complete", callback, results, { examined = examined, truncated = truncated, done = true })
    end
    local function step()
        if self.serial ~= serial then return end
        if T.Compat:InCombat() then self.waiting = step; return end
        local budget = 120
        while budget > 0 and jobIndex <= #jobs do
            local job = jobs[jobIndex]
            if not job.ids then
                local ok, ids = T.Compat:Guard("list:" .. job.p.id, job.p.list, job.kind)
                job.ids = ok and type(ids) == "table" and ids or {}
            end
            local id = job.ids[job.cursor]
            if not id then jobIndex = jobIndex + 1
            else
                job.cursor, budget, examined = job.cursor + 1, budget - 1, examined + 1
                local ok, title = T.Compat:Guard("name:" .. job.p.id, job.p.name, job.kind, id)
                local key = T.Registry:Key(job.kind, id)
                if ok and T.Compat:IsSafe(title) and type(title) == "string" and key and not seen[key]
                    and (query == "" or tostring(id) == query or title:lower():find(query, 1, true)) then
                    local matches,side = true,nil
                    if filters.status and job.kind == "quest" then matches = self:QuestStatus(id) == filters.status end
                    if matches and job.kind=="quest" then
                        if reference then
                            local success,value=T.Compat:Guard("quest-faction",T.Factions.Quest,T.Factions,id)
                            if success then side=value end
                        end
                        side=side or "Unknown"
                        matches=T.Factions:Matches(faction,side)
                    end
                    if matches and (filters.minLevel or filters.maxLevel) then
                        local entity = T.Registry:Get(key)
                        local level = entity and entity.level
                        matches = type(level) == "number" and (not filters.minLevel or level >= filters.minLevel)
                            and (not filters.maxLevel or level <= filters.maxLevel)
                    end
                    if matches then
                        seen[key] = true
                        results[#results + 1] = { key = key, title = title, provenance = job.p.provenance, kind = job.kind, faction = side }
                        if #results >= 300 then finish(true); return end
                    end
                end
            end
        end
        if jobIndex <= #jobs then self:Schedule(step) else finish(false) end
    end
    self:Schedule(step)
end

function L:QuestStatus(id)
    if T.Compat:InCombat() then return "unavailable" end
    local done = T.Compat:Call("C_QuestLog.IsQuestFlaggedCompleted", id)
    if done == true then return "completed" end
    local active = T.Compat:Call("C_QuestLog.IsOnQuest", id)
    if active == true then return "active" end
    if done == false and active == false then return "not recorded complete" end
    return "unavailable"
end

local function copy(route)
    local result = {}
    for key, value in pairs(route) do
        if type(value) ~= "function" then result[key] = value end
    end
    return result
end

function L:Navigate(route, noHistory)
    self:Cancel()
    if not noHistory then
        self.back[#self.back + 1] = copy(self.current)
        while #self.back > 60 do table.remove(self.back, 1) end
        self.forward = {}
    end
    self.current = copy(route)
    T.db.knowledge.last = copy(route)
    if T.RenderKnowledge then T:RenderKnowledge() end
end

function L:History(direction)
    local source = direction < 0 and self.back or self.forward
    local target = direction < 0 and self.forward or self.back
    if #source == 0 then return end
    target[#target + 1] = copy(self.current)
    self:Navigate(table.remove(source), true)
end

function L:Money(copper)
    if type(copper) ~= "number" or copper < 0 or copper ~= copper then return "Unknown" end
    copper = math.floor(copper)
    return string.format("%dg %ds %dc", math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

function L:MaterialCost(ingredients, price)
    local total, missing = 0, 0
    for _, row in ipairs(ingredients or {}) do
        local value = price(row.id)
        if type(value) ~= "number" or value < 0 then missing = missing + 1
        else total = total + value * row.quantity end
    end
    return missing == 0 and total or nil, missing, total
end
