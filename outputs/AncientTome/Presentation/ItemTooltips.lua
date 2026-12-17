local _,T=...
local C,R=T.Compat,T.Registry
local U={observed={},recipes={},marks=setmetatable({},{__mode="k"})};T.ItemTooltips=U

local function validID(id)
    return C:IsSafe(id) and type(id)=="number" and id>0 and id<math.huge and id==math.floor(id)
end
local function field(container,key)
    -- Read individual public identity fields without traversing tooltip text.
    if issecretvalue and issecretvalue(container) then return nil end
    if type(container)~="table" or (canaccesstable and not canaccesstable(container)) then return nil end
    local value=container[key]
    if C:IsSafe(value) then return value end
    return nil,true
end

function U:ForgetRecipe(key)
    for _,use in ipairs(self.recipes[key] or {})do
        local bucket=self.observed[use.id]
        if bucket then
            bucket[use.profession]=(bucket[use.profession]or 1)-1
            if bucket[use.profession]<=0 then bucket[use.profession]=nil end
            if not next(bucket)then self.observed[use.id]=nil end
        end
    end
    self.recipes[key]=nil
end

function U:ObserveRecipe(entity)
    if not entity or entity.kind~="recipe" or not C:IsSafe(entity) then return end
    self:ForgetRecipe(entity.key)
    local profession=type(entity.profession)=="string" and entity.profession~="" and entity.profession or "Crafting"
    local uses,seen={},{}
    local function add(id)
        if not validID(id)or seen[id]then return end
        seen[id]=true;self.observed[id]=self.observed[id]or {}
        self.observed[id][profession]=(self.observed[id][profession]or 0)+1
        uses[#uses+1]={id=id,profession=profession}
    end
    for _,ingredient in ipairs(entity.ingredients or {})do add(ingredient.id)end
    for _,edge in ipairs(entity.relations or {})do
        if edge.relation=="Ingredient"or edge.relation=="Alternative ingredient"then
            local kind,id=R:Split(edge.key);if kind=="item"then add(id)end
        end
    end
    self.recipes[entity.key]=uses
end

function U:CraftingNames(id)
    local names,seen={},{}
    local function add(name)if name and not seen[name]then names[#names+1]=name;seen[name]=true end end
    for _,profession in ipairs(T.CraftingUses.items[id] or {})do add(T.CraftingUses.professions[profession])end
    for name in pairs(self.observed[id]or {})do add(name)end
    table.sort(names)
    return names
end

local function dbRead(kind,id,name)
    local ok,value=C:Guard("tooltip-reference",LibQuestieDB[kind].Get,id,name)
    if ok and C:IsSafe(value)then return value end
end
function U:QuestUses(id)
    if not R:Available(T.QuestieProvider)then return false,false end
    local start=dbRead("Item",id,"startQuest")
    local begins=validID(start)
    -- A quest reward is an acquisition source, not a use. Confirm related quests'
    -- objectives/source items instead of flagging every quest-reward item.
    local needed=dbRead("Item",id,"class")==12
    for _,quest in ipairs(dbRead("Item",id,"relatedQuests")or {})do
        if needed then break end
        local objectives=dbRead("Quest",quest,"objectives")or {}
        for _,objective in ipairs(objectives[3]or {})do if objective[1]==id then needed=true;break end end
        for _,source in ipairs(dbRead("Quest",quest,"requiredSourceItems")or {})do if source==id then needed=true;break end end
        if dbRead("Quest",quest,"sourceItemId")==id then needed=true end
    end
    return needed,begins
end

function U:Money(copper,omitUnit)
    if type(copper)~="number" or copper~=copper or copper<0 or copper==math.huge then return nil end
    copper=math.floor(copper)
    if copper==0 then return "No sell value"end
    local values={}
    if copper>=10000 then values[#values+1]=math.floor(copper/10000).."g"end
    if math.floor(copper/100)%100>0 then values[#values+1]=(math.floor(copper/100)%100).."s"end
    if copper%100>0 then values[#values+1]=(copper%100).."c"end
    return table.concat(values," ")..(omitUnit and "" or " each")
end

local function ageText(seconds)
    if seconds<60 then return "just now" end
    if seconds<3600 then return math.floor(seconds/60).."m ago" end
    if seconds<86400 then return math.floor(seconds/3600).."h ago" end
    return math.floor(seconds/86400).."d ago"
end

function U:AuctionLine(id,level,data)
    local link,restricted=field(data,"hyperlink")
    if restricted then return end
    local guid=field(data,"guid")
    local sample,age=T.AuctionHistory:TooltipSample(id,level,link,guid)
    if not sample then return end
    local value=sample.price and self:Money(sample.price,true)
        or (sample.status=="unlisted" and "No listings" or "Price unavailable")
    return "Auction Ledger: "..value.." ("..ageText(age)..")"
end

function U:Summary(id,data)
    local settings=T.db.itemTooltip
    if not settings.enabled or not validID(id) or C:InCombat()then return {}end
    local _,_,_,level,_,_,_,_,_,_,sellPrice,classID=C:Call("C_Item.GetItemInfo",id)
    local parts={}
    if settings.quests then
        local needed,starts=self:QuestUses(id)
        if needed or classID==12 then parts[#parts+1]="Quest item"end
        if starts then parts[#parts+1]="Starts a quest"end
    end
    if settings.crafting then
        local professions=self:CraftingNames(id)
        for i=1,math.min(4,#professions)do parts[#parts+1]=professions[i]end
        if #professions>4 then parts[#parts+1]="+"..(#professions-4).." professions"end
    end
    local lines={}
    if #parts>0 then lines[#lines+1]="Tome uses: "..table.concat(parts,", ")end
    if settings.vendor then
        local value=self:Money(sellPrice)
        if value then lines[#lines+1]="Vendor sell: "..value end
    end
    if settings.auction and T.AuctionHistory then
        local ok,line=C:Guard("tooltip-auction",self.AuctionLine,self,id,level,data)
        if ok and line then lines[#lines+1]=line end
    end
    return lines
end

function U:OnItem(tooltip,data)
    if not T.db or not T.db.itemTooltip.enabled or C:InCombat()then return end
    -- Do not modify hidden scan tooltips belonging to other addons.
    if tooltip~=GameTooltip and tooltip~=ItemRefTooltip then return end
    if tooltip.IsForbidden and tooltip:IsForbidden()then return end
    local id=field(data,"id")
    if not validID(id)then return end
    local mark=self.marks[tooltip]
    if mark and mark.id==id and tooltip.GetLeftLine then
        local fs=tooltip:GetLeftLine(mark.line)
        local existing=fs and fs:GetText()
        if C:IsSafe(existing)and existing==mark.text then return end
    end
    local lines=self:Summary(id,data)
    if #lines==0 then return end
    for _,line in ipairs(lines)do tooltip:AddLine(C:Plain(line),.83,.72,.48,true)end
    local count=tooltip:NumLines()
    if C:IsSafe(count)then self.marks[tooltip]={id=id,line=count,text=C:Plain(lines[#lines])}end
    -- TooltipDataHandler calls Show after its post-callback, including on rebuild.
end

function U:Initialize()
    self.observed,self.recipes={},{}
    for _,entity in pairs(T.db.discoveries)do if entity.kind=="recipe"then self:ObserveRecipe(entity)end end
    if self.hooked then return end
    if not C:Has("TooltipDataProcessor.AddTooltipPostCall") or not Enum or not Enum.TooltipDataType then
        T.Diagnostics:Record("missing-api","TooltipDataProcessor.AddTooltipPostCall","Item annotation hook unavailable.");return
    end
    local ok=C:Guard("item-tooltip-hook",TooltipDataProcessor.AddTooltipPostCall,Enum.TooltipDataType.Item,function(tooltip,data)
        C:Guard("item-tooltip",self.OnItem,self,tooltip,data)
    end)
    self.hooked=ok
end
