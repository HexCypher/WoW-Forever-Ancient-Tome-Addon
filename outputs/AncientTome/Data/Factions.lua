local _, T = ...
local F = {
    choices={"all","Horde","Alliance","HordeShared","AllianceShared"},
    names={all="Both factions",Horde="Horde only",Alliance="Alliance only",
        HordeShared="Horde + shared",AllianceShared="Alliance + shared"}
}
T.Factions=F

-- These settings belong to the character. Choosing a quest side should not
-- silently change an Armory filter on this or another character.
function F:Get(kind)
    local value=T.db.knowledge[kind.."Faction"]
    return self.names[value] and value or "all"
end
function F:Set(kind,choice)
    T.db.knowledge[kind.."Faction"]=self.names[choice] and choice or "all"
end
function F:Matches(choice,side)
    if not choice or choice=="all" then return true end
    if side=="Horde" or side=="Alliance" then return choice==side or choice==side.."Shared" end
    return side=="Shared" and (choice=="HordeShared" or choice=="AllianceShared")
end

-- Forever has playable race bits above 31. A 32-bit bit.band loses them.
local function overlaps(a,b)
    while a>0 and b>0 do
        if a%2==1 and b%2==1 then return true end
        a,b=math.floor(a/2),math.floor(b/2)
    end
    return false
end

local function read(kind,id,key) return T.QuestieProvider.Read(kind,id,key) end
local function list(values) return type(values)=="table" and values or {} end
local function has(values) return type(values)=="table" and next(values)~=nil end
local friendly={A="Alliance",H="Horde",AH="Shared"}
function F:Npc(id)
    return friendly[read("npc",id,"friendlyToFaction")] or "Unknown"
end

-- An uncertain second source is not proof of exclusive access.
local function merge(a,b)
    if a==nil or a==b then return b end
    if a=="Shared" or b=="Shared" then return "Shared" end
    if a=="Unknown" or b=="Unknown" then return "Unknown" end
    return "Shared"
end

function F:Quest(id)
    if not LibQuestieDB or not LibQuestieDB.Quest then return "Unknown" end
    local mask=read("quest",id,"requiredRaces")
    if type(mask)=="number" and mask>0 then
        local masks=LibQuestieDB.Enum and LibQuestieDB.Enum.factionRaceMasks
        -- Fallback for older Forever providers without the public enum.
        local a=overlaps(mask,masks and masks.Alliance or 4294967373)
        local h=overlaps(mask,masks and masks.Horde or 8589934770)
        if a and h then return "Shared" end
        return a and "Alliance" or h and "Horde" or "Unknown"
    end
    if not read("quest",id,"name") then return "Unknown" end
    local givers=list(read("quest",id,"startedBy"))
    if not has(givers[2]) and not has(givers[3]) then
        local side
        for _,npc in ipairs(list(givers[1])) do side=merge(side,self:Npc(npc)) end
        if side then return side end
    end
    return "Shared"
end

-- Match the client's localized restriction lines, never item names or lore.
function F:Restriction(line)
    if type(line)~="string" then return end
    line=line:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):match("^%s*(.-)%s*$")
    if line==(ITEM_REQ_HORDE or "Horde Only") then return "Horde" end
    if line==(ITEM_REQ_ALLIANCE or "Alliance Only") then return "Alliance" end
end

function F:Gear(id,restriction)
    if restriction then return restriction,restriction.." only" end
    -- A normal drop is an alternative to faction-specific merchants or rewards.
    -- Its source NPC's friendliness does not restrict who may wear the item.
    for _,key in ipairs({"npcDrops","objectDrops","itemDrops"}) do
        if has(read("item",id,key)) then return "Shared","Shared drop" end
    end
    local side
    local quests,vendors=read("item",id,"questRewards"),read("item",id,"vendors")
    for _,quest in ipairs(list(quests)) do side=merge(side,self:Quest(quest)) end
    for _,npc in ipairs(list(vendors)) do side=merge(side,self:Npc(npc)) end
    if not side or side=="Unknown" then return "Unknown","Faction unknown" end
    if has(quests) and has(vendors) then return side,side.." sources" end
    return side,side..(has(quests) and " reward" or " vendor")
end
