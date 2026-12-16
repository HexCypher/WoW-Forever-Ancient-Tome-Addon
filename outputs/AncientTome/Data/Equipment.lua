local _, T = ...
local C, R, L = T.Compat, T.Registry, T.Logic
local E = {}
T.Equipment = E

E.names = {"Head","Neck","Shoulders","Shirt","Chest","Waist","Legs","Feet","Wrists","Hands",
    "Ring 1","Ring 2","Trinket 1","Trinket 2","Back","Main hand","Off hand","Ranged","Tabard"}
local slots = {
    INVTYPE_HEAD={1}, INVTYPE_NECK={2}, INVTYPE_SHOULDER={3}, INVTYPE_BODY={4},
    INVTYPE_CHEST={5}, INVTYPE_ROBE={5}, INVTYPE_WAIST={6}, INVTYPE_LEGS={7},
    INVTYPE_FEET={8}, INVTYPE_WRIST={9}, INVTYPE_HAND={10}, INVTYPE_FINGER={11,12},
    INVTYPE_TRINKET={13,14}, INVTYPE_CLOAK={15}, INVTYPE_WEAPON={16,17},
    INVTYPE_WEAPONMAINHAND={16}, INVTYPE_WEAPONOFFHAND={17}, INVTYPE_2HWEAPON={16},
    INVTYPE_SHIELD={17}, INVTYPE_HOLDABLE={17}, INVTYPE_RANGED={18}, INVTYPE_RANGEDRIGHT={18},
    INVTYPE_THROWN={18}, INVTYPE_RELIC={18}, INVTYPE_TABARD={19},
}

local function dualWield()
    if C:Has("CanDualWield") then return C:Call("CanDualWield") end
end

function E:Slots(equip, dual)
    if equip == "INVTYPE_WEAPON" and not dual then return slots.INVTYPE_WEAPONMAINHAND end
    if equip == "INVTYPE_WEAPONOFFHAND" and dual == false then return {} end
    return slots[equip] or {}
end

local function equipped(slot)
    local link, readable = T.Live:EquippedLink(slot)
    if not readable then return {title="Unavailable"} end
    if not link then return {title="Empty",empty=true,stats={}} end
    local id = tonumber(link:match("item:(%d+)"))
    local name, _, _, level, _, _, _, _, equip = C:Call("C_Item.GetItemInfo", link)
    if not equip and C:Has("C_Item.GetItemInfoInstant") then
        local _, _, _, instant = C:Call("C_Item.GetItemInfoInstant", link)
        equip = instant
    end
    return {id=id, title=link:match("%[(.-)%]") or name or "Equipped item", level=level, equip=equip,
        link=link, stats=C:Has("C_Item.GetItemStats") and C:Call("C_Item.GetItemStats",link) or nil}
end

function E:Snapshot()
    local worn = {}
    for slot = 1, #self.names do worn[slot] = equipped(slot) end
    return worn
end

-- Numeric item bonuses only. An unreadable item is different from an empty
-- slot or an item whose readable stat table happens to be empty.
local function add(values, stats, sign)
    if type(stats) ~= "table" then return false end
    for key, value in pairs(stats) do
        if type(key) == "string" and type(value) == "number" then
            values[key] = (values[key] or 0) + sign * value
        end
    end
    return true
end

function E:Difference(item, slot, worn)
    local other
    if item.equip == "INVTYPE_2HWEAPON" and not worn[17].empty then other = 17 end
    if slot == 17 then
        if not worn[16].empty and not worn[16].equip then return nil end
        if worn[16].equip == "INVTYPE_2HWEAPON" then other = 16 end
    end
    local values = {}
    if add(values,item.stats,1) and add(values,worn[slot].stats,-1)
        and (not other or add(values,worn[other].stats,-1)) then return values,other end
    return nil,other
end

local short = {ITEM_MOD_STRENGTH_SHORT="Str", ITEM_MOD_AGILITY_SHORT="Agi", ITEM_MOD_STAMINA_SHORT="Sta",
    ITEM_MOD_INTELLECT_SHORT="Int", ITEM_MOD_SPIRIT_SHORT="Spi", ITEM_MOD_ATTACK_POWER_SHORT="AP",
    ITEM_MOD_SPELL_POWER_SHORT="Spell power", ITEM_MOD_DAMAGE_PER_SECOND_SHORT="DPS", ITEM_MOD_ARMOR_SHORT="Armor",
    RESISTANCE0_NAME="Armor", ITEM_MOD_CRIT_RATING_SHORT="Crit", ITEM_MOD_HIT_RATING_SHORT="Hit"}

function E:StatLines(stats, delta, full)
    if type(stats) ~= "table" then return nil end
    local keys, lines = {}, {}
    for key,value in pairs(stats) do
        if type(key)=="string" and type(value)=="number" and value~=0 then keys[#keys+1]=key end
    end
    table.sort(keys)
    for _,key in ipairs(keys) do
        local label = not full and short[key] or _G[key]
        if not C:IsSafe(label) or type(label)~="string" or label:find("%%") then
            label = key:gsub("^ITEM_MOD_",""):gsub("_SHORT$",""):gsub("_"," "):lower():gsub("^%l",string.upper)
        end
        local value = stats[key]
        local amount = string.format(delta and "%+g" or "%g",value)
        lines[#lines+1]={label, amount, value}
    end
    return lines
end

function E:Comparison(item)
    local rows, worn = {}, self:Snapshot()
    local function facts(stats, delta)
        local lines = self:StatLines(stats,delta,true)
        if not lines then rows[#rows+1]={"Stats unavailable","Wait for item details and check again."}
        elseif #lines == 0 then rows[#rows+1]={"Stats",delta and "No change" or "No numeric bonuses reported"}
        else for _,line in ipairs(lines) do rows[#rows+1]=line end end
    end
    rows[#rows+1]={"Item details",item.title.." / sources and other information",key=item.key}
    facts(item.stats,false)
    for _, slot in ipairs(self:Slots(item.equip,dualWield())) do
        local old = worn[slot]
        local changes, other = self:Difference(item,slot,worn)
        rows[#rows+1]={"Change / "..self.names[slot],old.title,key=old.id and "item:"..old.id}
        if other then
            rows[#rows+1]={"Also removes "..self.names[other],worn[other].title,key=worn[other].id and "item:"..worn[other].id}
        elseif item.level and old.level then
            rows[#rows+1]={"Item level difference",string.format("%+d",item.level-old.level)}
        end
        facts(changes,true)
    end
    rows[#rows+1]={"Reading the numbers","Base item versus your equipped links. Set bonuses, special effects and individual random rolls may change the outcome."}
    return rows
end

-- A future item can fail CanUseItem just because it is above the player's
-- level. Only treat that rejection as level-only with evidence in the tooltip.
local function red(color)
    return type(color)=="table" and type(color.r)=="number" and type(color.g)=="number"
        and type(color.b)=="number" and color.r>.8 and color.g<.35 and color.b<.35
end
local function requirements(link,required)
    if not link or not C:Has("C_TooltipInfo.GetHyperlink") then return end
    local tip = C:Call("C_TooltipInfo.GetHyperlink",link)
    if type(tip)~="table" or type(tip.lines)~="table" or #tip.lines<2 then return end
    local levelText = "Requires Level "..required
    if type(ITEM_MIN_LEVEL)=="string" then
        local ok, localized = pcall(string.format,ITEM_MIN_LEVEL,required)
        if ok then levelText=localized end
    end
    local levelOnly,restriction = false,nil
    for i=2,#tip.lines do
        local line=tip.lines[i]
        restriction=restriction or T.Factions:Restriction(line.leftText) or T.Factions:Restriction(line.rightText)
        if red(line.rightColor) then return false end
        if red(line.leftColor) then
            if line.leftText~=levelText then return false end
            levelOnly=true
        end
    end
    return true,levelOnly,restriction
end

local function eligibility(id,link,required,level,dual,equip)
    if C:Has("C_Item.IsEquippableItem") and C:Call("C_Item.IsEquippableItem",id)==false then return end
    local can
    if C:Has("C_PlayerInfo.CanUseItem") then can=C:Call("C_PlayerInfo.CanUseItem",id) end
    local future=required>level
    if can==false and not future then return end
    local clear,levelOnly,restriction=requirements(link,required)
    if clear==false then return end
    if equip=="INVTYPE_WEAPONOFFHAND" and dual==nil then return "check",restriction end
    if future then
        if can==true or levelOnly then return "soon",restriction end
        if can==false and clear then return end
        return "check",restriction
    end
    if can==true or (can==nil and not C:Has("C_PlayerInfo.CanUseItem") and clear and not levelOnly) then return "now",restriction end
    return "check",restriction
end

local function inspect(job,id)
    local name,link,_,ilvl,required,_,subtype,_,equip,icon,_,class = C:Call("C_Item.GetItemInfo",id)
    if type(name)~="string" or type(link)~="string" then return false end
    if class and class~=2 and class~=4 then return true end
    if type(required)~="number" or not equip then job.missing=job.missing+1;return true end
    required=math.max(1,required)
    if required<job.low or required>job.high then return true end
    local targets=E:Slots(equip,job.dual)
    if #targets==0 then return true end
    local status,restriction=eligibility(id,link,required,job.level,job.dual,equip)
    if status then
        local side,source=T.Factions:Gear(id,restriction)
        job.results[#job.results+1]={id=id,title=name,link=link,level=ilvl,required=required,subtype=subtype,
            equip=equip,icon=icon,slots=targets,status=status,faction=side,source=source}
    end
    return true
end

local function sortItems(a,b)
    if a.status~=b.status then
        if a.status=="now" or b.status=="now" then return a.status=="now" end
        return a.status=="soon"
    end
    if a.slots[1]~=b.slots[1] then return a.slots[1]<b.slots[1] end
    if a.required~=b.required then return a.required>b.required end
    if a.title~=b.title then return a.title<b.title end
    return a.id<b.id
end

-- Stage 1 reads the optional reference library in slices. Its required level
-- is a shortlist only. An absent requirement represents unrestricted gear.
local function shortlist(job)
    local q=T.QuestieProvider
    if not job.ids then job.ids=q.list("item") end
    for _=1,150 do
        local id=job.ids[job.cursor]
        if not id then job.indexed=true;return end
        job.cursor=job.cursor+1
        local class=q.Read("item",id,"class")
        if (class==2 or class==4) and not job.seen[id] then
            local required=math.max(1,tonumber((q.Read("item",id,"requiredLevel"))) or 1)
            if required>=job.low and required<=job.high then
                job.seen[id]=true
                job.queue[#job.queue+1]=id
            end
        end
    end
end

-- Keep item requests bounded, including when the server never answers.
-- Results are consumed on a timer so synchronous item events cannot re-enter
-- inspection or redraw the tome once per item.
local function batch(job)
    job.tick=job.tick+1
    if not job.indexed then shortlist(job) end
    local budget=16
    for id,request in pairs(job.pending) do
        if budget==0 then break end
        if request.ready~=nil or job.tick>=request.untilTick then
            job.pending[id]=nil
            job.inflight=job.inflight-1
            if request.ready==false or not inspect(job,id) then job.missing=job.missing+1 end
            budget=budget-1
        end
    end
    while budget>0 and job.inflight<48 and job.next<=#job.queue do
        local id=job.queue[job.next]
        job.next=job.next+1
        budget=budget-1
        if not inspect(job,id) then
            job.pending[id]={untilTick=job.tick+180}
            job.inflight=job.inflight+1
            if C:Has("C_Item.RequestLoadItemDataByID") then C:Call("C_Item.RequestLoadItemDataByID",id) end
        end
    end
    if job.indexed and job.next>#job.queue and job.inflight==0 then
        job.done=true
        table.sort(job.results,sortItems)
        job.ids,job.seen,job.queue=nil,nil,nil
    end
end

function E:Loaded(id,success)
    local job=self.job
    if job and job.serial==L.serial and job.pending[id] then job.pending[id].ready=success end
end

function E:Start()
    L:Cancel()
    self.previous={}
    self.job=nil
    if not R:Enabled("armory") then self.error="Enable the Armory chapter in the ledger.";return end
    if not R:Available(T.QuestieProvider) then self.error="Enable QuestieDB Forever and the reference module, then check again.";return end
    local level=C:Call("UnitLevel","player")
    if type(level)~="number" or level<1 then self.error="Character level unavailable. Try again after entering the world.";return end
    if not C:Has("C_Item.GetItemInfo") or not C:Has("C_Timer.NewTimer") then self.error="Item lookup is unavailable on this client.";return end
    self.error=nil
    local job={serial=L.serial,level=level,low=math.max(1,level-2),high=level+2,cursor=1,tick=0,
        results={},queue={},seen={},next=1,pending={},inflight=0,missing=0}
    self.job=job
    local function step()
        if job.serial~=L.serial or job~=self.job then return end
        if C:InCombat() then L.waiting=step;self:Paint();return end
        if not job.worn or job.dirty then job.worn=self:Snapshot();job.dual=dualWield();job.dirty=nil end
        local ok=C:Guard("armory-scan",batch,job)
        if not ok then
            job.done=true
            self.error="The item reference could not be read. Check the ledger diagnostics and retry."
        end
        if job.done or job.tick%15==0 or job.tick==1 then self:Paint() end
        if not job.done then L:Schedule(step) end
    end
    L:Schedule(step)
end
