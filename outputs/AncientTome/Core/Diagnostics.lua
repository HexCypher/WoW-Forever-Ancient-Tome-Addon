local _, T = ...
local D = { early = {}, session = {}, seen = {} }
T.Diagnostics = D

function D:Record(kind, owner, detail)
    local record = { at = T.Compat:Now(), kind = tostring(kind), owner = tostring(owner),
        detail = T.Compat:Plain(detail) }
    local records = T.account and T.account.diagnostics or self.early
    records[#records + 1] = record
    while #records > 100 do table.remove(records, 1) end
end

function D:Initialize()
    for _, row in ipairs(self.early) do T.account.diagnostics[#T.account.diagnostics + 1] = row end
    self.early = {}
    local version, build, date, interface = T.Compat:Call("GetBuildInfo")
    self.session = { version = version, build = build, interface = interface, lua = _VERSION,
        checkedAt = T.Compat:Now(), status = "pending-client-acceptance" }
    T.account.runtime = self.session
    if interface ~= 16001 then self:Record("client-mismatch", "runtime", interface) end
    if _VERSION ~= "Lua 5.1" then self:Record("runtime-version", "Lua", _VERSION) end
end

-- Error capture follows the MIT-licensed ForeverDevKit's read-only ScriptErrorsFrame approach.
-- No replacement of the global error handler and no modification of Blizzard error records.
function D:SnapshotErrors()
    local frame = ScriptErrorsFrame
    if not frame or not frame.GetCount or not frame.GetErrorData then return end
    local ok, total = pcall(frame.GetCount, frame)
    if not ok or not T.Compat:IsSafe(total) or type(total) ~= "number" then return end
    for i = math.max(1, total - 30), total do
        local success, data = pcall(frame.GetErrorData, frame, i)
        if success and T.Compat:IsSafe(data) and type(data) == "table" then
            local text = data.message or data.errorMessage or data.stack or "Lua error recorded by client"
            local stack = type(data.stack)=="string" and data.stack or ""
            if type(text) == "string" and (text:find("AncientTome", 1, true) or stack:find("AncientTome",1,true)) and not self.seen[text] then
                self.seen[text] = true
                self:Record("lua-error", "AncientTome", text)
            end
        end
    end
end

function D:Report()
    self:SnapshotErrors()
    local lines = { "Ancient Tome 0.3.0", "Client: " .. T.Compat:Plain(self.session.version)
        .. " / interface " .. T.Compat:Plain(self.session.interface) .. " / " .. T.Compat:Plain(_VERSION),
        "Compatibility: pending until each feature is exercised in this client." }
    for _, id in ipairs(T.Registry.moduleOrder) do
        local m = T.Registry.modules[id]
        lines[#lines + 1] = id .. ": " .. (m.status or "pending")
    end
    for _, row in ipairs(T.account.diagnostics) do
        lines[#lines + 1] = row.kind .. " / " .. row.owner .. " / " .. row.detail
    end
    return table.concat(lines, "\n")
end
