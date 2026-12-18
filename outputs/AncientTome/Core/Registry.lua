local _, T = ...
local R = { modules = {}, moduleOrder = {}, chapters = {}, chapterOrder = {}, providers = {}, providerOrder = {}, cache = {}, cacheOrder = {}, revision = 0 }
T.Registry = R
R.pages, R.capabilities = {}, {}

function R:RegisterPage(page)
    assert(page.id and type(page.render)=="function" and not self.pages[page.id], "Invalid or duplicate page")
    self.pages[page.id]=page
end

function R:RegisterCapability(capability)
    assert(capability.id and not self.capabilities[capability.id], "Duplicate capability")
    self.capabilities[capability.id]=capability
end

function R:Can(id)
    local capability=self.capabilities[id]
    if not capability or not self:Enabled(capability.module) then return false end
    local ok,ready=T.Compat:Guard("capability:"..id,capability.ready or function()return true end)
    return ok and ready==true
end

function R:Key(kind, id)
    if type(kind) ~= "string" or not kind:match("^[a-z]+$") then return nil end
    if type(id) == "number" and id > 0 and id == math.floor(id) then return kind .. ":" .. id end
    if type(id) == "string" and id:match("^[%w_%-]+$") then return kind .. ":" .. id end
end

function R:Split(key)
    if type(key) ~= "string" then return nil end
    local kind, id = key:match("^([a-z]+):([%w_%-]+)$")
    return kind, tonumber(id) or id
end

function R:RegisterModule(module)
    assert(type(module.id) == "string" and not self.modules[module.id], "Duplicate module")
    self.modules[module.id] = module
    self.moduleOrder[#self.moduleOrder + 1] = module.id
end

function R:Enabled(id)
    return not id or (self.modules[id] ~= nil and T.account.modules[id] ~= false and self.modules[id].status ~= "failed")
end

function R:Initialize()
    for _, id in ipairs(self.moduleOrder) do
        local module = self.modules[id]
        if T.account.modules[id] == false then module.status = "disabled"
        else
            local ok = T.Compat:Guard("init:" .. id, module.init or function() end, module)
            module.status = ok and "ready-unverified" or "failed"
        end
    end
end

function R:SetEnabled(id, enabled)
    local module = self.modules[id]
    if not module then return false end
    T.account.modules[id] = enabled == true
    module.status = enabled and "ready-unverified" or "disabled"
    if not enabled and module.shutdown then T.Compat:Guard("shutdown:"..id,module.shutdown,module) end
    if enabled and module.init then
        local ok = T.Compat:Guard("init:" .. id, module.init, module)
        if not ok then module.status = "failed" end
    end
    self:Invalidate()
    if T.Logic then T.Logic:Cancel() end
    if not enabled and (id=="reference" or id=="atlas") and T.DungeonLoot then T.DungeonLoot:Reset() end
    return true
end

function R:RegisterChapter(chapter)
    assert(chapter.id and not self.chapters[chapter.id], "Duplicate chapter")
    self.chapters[chapter.id] = chapter
    self.chapterOrder[#self.chapterOrder + 1] = chapter.id
end

function R:RegisterProvider(provider)
    assert(provider.id and not self.providers[provider.id], "Duplicate provider")
    self.providers[provider.id] = provider
    self.providerOrder[#self.providerOrder + 1] = provider.id
end

function R:Available(provider)
    if not self:Enabled(provider.module) then return false end
    local ok, value = T.Compat:Guard("provider:" .. provider.id, provider.ready or function() return true end)
    return ok and value == true
end

function R:Invalidate()
    self.cache, self.cacheOrder = {}, {}
    self.revision = self.revision + 1
end

function R:Get(key)
    local kind, id = self:Split(key)
    if not kind then return nil end
    local entity = self.cache[key]
    if entity and self:Enabled(entity.module) then return entity end
    -- Provider order expresses precedence. Static identity is enriched by current API facts later.
    for _, providerID in ipairs(self.providerOrder) do
        local p = self.providers[providerID]
        if p.kinds[kind] and self:Available(p) then
            local ok, found = T.Compat:Guard("read:" .. providerID, p.get, kind, id)
            if ok and type(found) == "table" and T.Compat:IsSafe(found) then
                found.key, found.kind, found.id = key, kind, id
                found.provider, found.module = providerID, p.module
                found.source = found.source or p.title
                found.provenance = found.provenance or p.provenance
                found.relations = found.relations or {}
                found.facts = found.facts or {}
                self.cache[key] = found
                self.cacheOrder[#self.cacheOrder + 1] = key
                while #self.cacheOrder > 256 do self.cache[table.remove(self.cacheOrder, 1)] = nil end
                return found
            end
        end
    end
end

function R:Link(entity, relation, kind, id, extra)
    local key = self:Key(kind, id)
    if not key then return end
    entity.relations = entity.relations or {}
    for _, edge in ipairs(entity.relations) do if edge.key == key and edge.relation == relation then return end end
    entity.relations[#entity.relations + 1] = { key = key, relation = relation, detail = extra }
end
