local _, T = ...
local C = { missing = {} }
T.Compat = C

function C:IsSafe(value, depth, seen)
    if issecretvalue and issecretvalue(value) then return false end
    if type(value) ~= "table" then return true end
    if canaccesstable and not canaccesstable(value) then return false end
    depth = depth or 0
    if depth > 12 then return false end
    seen = seen or {}
    if seen[value] then return true end
    seen[value] = true
    for k, v in pairs(value) do
        if not self:IsSafe(k, depth + 1, seen) or not self:IsSafe(v, depth + 1, seen) then return false end
    end
    return true
end

function C:Resolve(path)
    local value = _G
    for part in string.gmatch(path, "[^.]+") do
        if type(value) ~= "table" then return nil end
        value = value[part]
    end
    return type(value) == "function" and value or nil
end

function C:Has(path) return self:Resolve(path) ~= nil end

local function packed(...) return { n = select("#", ...), ... } end

function C:Call(path, ...)
    local fn = self:Resolve(path)
    if not fn then
        if not self.missing[path] then
            self.missing[path] = true
            if T.Diagnostics then T.Diagnostics:Record("missing-api", path) end
        end
        return nil
    end
    local values = packed(pcall(fn, ...))
    if not values[1] then
        if T.Diagnostics then T.Diagnostics:Record("api-error", path, values[2]) end
        return nil
    end
    for i = 2, values.n do
        if not self:IsSafe(values[i]) then values[i] = nil end
    end
    return unpack(values, 2, values.n)
end

function C:InCombat()
    local result = self:Call("InCombatLockdown")
    return result == true
end

function C:Now()
    if type(GetServerTime) ~= "function" then return 0 end
    local ok, value = pcall(GetServerTime)
    if ok and self:IsSafe(value) and type(value) == "number" then return value end
    return 0
end

function C:Guard(owner, fn, ...)
    local results = packed(pcall(fn, ...))
    if not results[1] then
        if T.Diagnostics then T.Diagnostics:Record("callback-error", owner, results[2]) end
        return false
    end
    return true, unpack(results, 2, results.n)
end

function C:Register(frame, event)
    local ok, err = pcall(frame.RegisterEvent, frame, event)
    if not ok and T.Diagnostics then T.Diagnostics:Record("failed-event", event, err) end
    return ok
end

function C:Plain(value)
    if not self:IsSafe(value) then return "Unavailable while restricted" end
    local kind = type(value)
    if kind == "string" then return value:gsub("|", "||"):sub(1, 1600) end
    if kind == "number" then return tostring(value) end
    if kind == "boolean" then return value and "Yes" or "No" end
    return "Not recorded"
end
