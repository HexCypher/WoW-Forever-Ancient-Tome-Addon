local _, Tome = ...

local function bounded(value, fallback, low, high)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return fallback end
    return math.max(low, math.min(high, value))
end

function Tome:Initialize(saved)
    local db = type(saved) == "table" and saved or {}
    db.version = 1
    db.spread = math.floor(bounded(db.spread, 1, 1, #self.chapters))
    db.bookmark = math.floor(bounded(db.bookmark, 1, 1, #self.chapters))
    db.scale = bounded(db.scale, 1, 0.65, 1.25)
    db.sound = db.sound ~= false
    db.notes = type(db.notes) == "table" and db.notes or {}
    for _, key in ipairs({ "left", "right" }) do
        if type(db.notes[key]) ~= "string" then db.notes[key] = "" end
    end
    if type(db.position) ~= "table" then db.position = {} end
    local anchors = { CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true,
        TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }
    if not anchors[db.position.point] then db.position.point = "CENTER" end
    if not anchors[db.position.relativePoint] then db.position.relativePoint = "CENTER" end
    db.position.x = bounded(db.position.x, 0, -10000, 10000)
    db.position.y = bounded(db.position.y, 0, -10000, 10000)
    self.db = db
    return db
end

function Tome:SetSpread(value)
    self.db.spread = math.floor(bounded(value, self.db.spread, 1, #self.chapters))
    return self.db.spread
end

function Tome:Turn(direction)
    return self:SetSpread(self.db.spread + direction)
end

function Tome:SetNote(side, value)
    if side == "left" or side == "right" then
        self.db.notes[side] = tostring(value or "")
    end
end

function Tome:Bookmark()
    self.db.bookmark = self.db.spread
end

function Tome:PageNumber(side)
    return (self.db.spread - 1) * 2 + (side == "right" and 2 or 1)
end

function Tome:Play(kind)
    if not self.db.sound or not PlaySound or not SOUNDKIT then return end
    local id = kind == "open" and SOUNDKIT.IG_SPELLBOOK_OPEN
        or kind == "close" and SOUNDKIT.IG_SPELLBOOK_CLOSE
        or SOUNDKIT.IG_ABILITY_PAGE_TURN
    if id then PlaySound(id, "SFX") end
end
